// Command slo-service is a small HTTP service used to practise running,
// observing and breaking a service on AWS.
//
// Routes:
//
//	GET /         a JSON greeting; this is the request the SLO measures
//	GET /healthz  liveness for the load balancer: 200 while the process can serve
//	GET /metrics  request counters and a latency histogram in Prometheus text format
//	POST /admin/fault  change FAIL_RATE and EXTRA_LATENCY_MS at runtime (needs ADMIN_TOKEN)
//
// Settings come from environment variables:
//
//	PORT              listen port (default 8080)
//	ENVIRONMENT       dev or prod, echoed in responses and logs
//	VERSION           image tag, echoed in responses and logs
//	FAIL_RATE         fraction of "/" requests that answer 500, 0 to 1 (default 0)
//	EXTRA_LATENCY_MS  delay added to every "/" request (default 0)
//	ADMIN_TOKEN       bearer token for /admin/fault; unset disables the endpoint
//
// FAIL_RATE and EXTRA_LATENCY_MS exist for game days: change them with
// Terraform and apply, or with /admin/fault for a change that takes effect at
// once on the one task that receives the request.
package main

import (
	"context"
	"crypto/subtle"
	"encoding/json"
	"errors"
	"log/slog"
	"math/rand/v2"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"sync"
	"syscall"
	"time"
)

type config struct {
	port         string
	environment  string
	version      string
	failRate     float64
	extraLatency time.Duration
	adminToken   string
}

// faults holds the current fault settings. They start from the config and can
// be changed through /admin/fault while the process runs.
type faults struct {
	mu           sync.RWMutex
	failRate     float64
	extraLatency time.Duration
}

func (f *faults) get() (float64, time.Duration) {
	f.mu.RLock()
	defer f.mu.RUnlock()
	return f.failRate, f.extraLatency
}

func (f *faults) set(rate float64, latency time.Duration) {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.failRate, f.extraLatency = rate, latency
}

func loadConfig(getenv func(string) string) (config, error) {
	c := config{
		port:        getenv("PORT"),
		environment: getenv("ENVIRONMENT"),
		version:     getenv("VERSION"),
		adminToken:  getenv("ADMIN_TOKEN"),
	}
	if c.port == "" {
		c.port = "8080"
	}
	if s := getenv("FAIL_RATE"); s != "" {
		f, err := strconv.ParseFloat(s, 64)
		if err != nil || f < 0 || f > 1 {
			return c, errors.New("FAIL_RATE must be a number from 0 to 1")
		}
		c.failRate = f
	}
	if s := getenv("EXTRA_LATENCY_MS"); s != "" {
		ms, err := strconv.Atoi(s)
		if err != nil || ms < 0 {
			return c, errors.New("EXTRA_LATENCY_MS must be a whole number of milliseconds, 0 or more")
		}
		c.extraLatency = time.Duration(ms) * time.Millisecond
	}
	return c, nil
}

// newHandler builds the routes. rnd returns a number in [0, 1); tests pass a
// fixed one so fault injection is predictable.
func newHandler(c config, m *metrics, log *slog.Logger, rnd func() float64) http.Handler {
	mux := http.NewServeMux()
	f := &faults{failRate: c.failRate, extraLatency: c.extraLatency}

	mux.HandleFunc("GET /{$}", func(w http.ResponseWriter, r *http.Request) {
		failRate, extraLatency := f.get()
		if extraLatency > 0 {
			select {
			case <-time.After(extraLatency):
			case <-r.Context().Done():
				return
			}
		}
		if failRate > 0 && rnd() < failRate {
			http.Error(w, `{"error":"injected failure"}`, http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{
			"service":     "slo-service",
			"environment": c.environment,
			"version":     c.version,
		})
	})

	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		w.Write([]byte("ok\n"))
	})

	mux.Handle("GET /metrics", m)

	if c.adminToken != "" {
		mux.HandleFunc("POST /admin/fault", func(w http.ResponseWriter, r *http.Request) {
			want := "Bearer " + c.adminToken
			// Constant-time compare, so response timing doesn't leak the token.
			if subtle.ConstantTimeCompare([]byte(r.Header.Get("Authorization")), []byte(want)) != 1 {
				http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
				return
			}
			var body struct {
				FailRate       float64 `json:"fail_rate"`
				ExtraLatencyMS int     `json:"extra_latency_ms"`
			}
			if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil ||
				body.FailRate < 0 || body.FailRate > 1 || body.ExtraLatencyMS < 0 {
				http.Error(w, `{"error":"want {\"fail_rate\": 0..1, \"extra_latency_ms\": >= 0}"}`, http.StatusBadRequest)
				return
			}
			f.set(body.FailRate, time.Duration(body.ExtraLatencyMS)*time.Millisecond)
			log.Warn("faults changed", "fail_rate", body.FailRate, "extra_latency_ms", body.ExtraLatencyMS)
			w.Header().Set("Content-Type", "application/json")
			json.NewEncoder(w).Encode(body)
		})
	}

	return m.instrument(logRequests(log, mux))
}

// statusRecorder remembers the status code a handler wrote.
type statusRecorder struct {
	http.ResponseWriter
	status int
}

func (s *statusRecorder) WriteHeader(code int) {
	s.status = code
	s.ResponseWriter.WriteHeader(code)
}

// logRequests writes one JSON line per request, except load balancer health
// checks, which would otherwise be most of the log.
func logRequests(log *slog.Logger, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		rec := &statusRecorder{ResponseWriter: w, status: http.StatusOK}
		next.ServeHTTP(rec, r)
		if r.URL.Path == "/healthz" {
			return
		}
		log.Info("request",
			"method", r.Method,
			"path", r.URL.Path,
			"status", rec.status,
			"duration_ms", float64(time.Since(start).Microseconds())/1000,
		)
	})
}

func main() {
	log := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	c, err := loadConfig(os.Getenv)
	if err != nil {
		log.Error("bad configuration", "err", err)
		os.Exit(2)
	}
	log = log.With("environment", c.environment, "version", c.version)

	srv := &http.Server{
		Addr:              ":" + c.port,
		Handler:           newHandler(c, newMetrics(), log, rand.Float64),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       120 * time.Second,
	}

	// ECS sends SIGTERM when it stops a task, then SIGKILL after the container's
	// stopTimeout. Stop accepting new connections and let in-flight requests finish.
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, os.Interrupt)
	defer stop()

	go func() {
		log.Info("listening", "addr", srv.Addr, "fail_rate", c.failRate, "extra_latency_ms", c.extraLatency.Milliseconds())
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Error("server failed", "err", err)
			os.Exit(1)
		}
	}()

	<-ctx.Done()
	log.Info("shutting down")
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	if err := srv.Shutdown(shutdownCtx); err != nil {
		log.Error("shutdown did not finish cleanly", "err", err)
	}
}
