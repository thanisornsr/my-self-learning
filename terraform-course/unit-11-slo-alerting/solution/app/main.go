// Command slo-service is a small HTTP service used to practise running,
// observing and breaking a service on AWS.
//
// Routes:
//
//	GET /         a JSON greeting; this is the request the SLO measures
//	GET /healthz  liveness for the load balancer: 200 while the process can serve
//	GET /metrics  request counters and a latency histogram in Prometheus text format
//
// Settings come from environment variables:
//
//	PORT              listen port (default 8080)
//	ENVIRONMENT       dev or prod, echoed in responses and logs
//	VERSION           image tag, echoed in responses and logs
//	FAIL_RATE         fraction of "/" requests that answer 500, 0 to 1 (default 0)
//	EXTRA_LATENCY_MS  delay added to every "/" request (default 0)
//
// FAIL_RATE and EXTRA_LATENCY_MS exist for game days: change them with
// Terraform, apply, and watch the SLO alerts fire.
package main

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"math/rand/v2"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"syscall"
	"time"
)

type config struct {
	port         string
	environment  string
	version      string
	failRate     float64
	extraLatency time.Duration
}

func loadConfig(getenv func(string) string) (config, error) {
	c := config{
		port:        getenv("PORT"),
		environment: getenv("ENVIRONMENT"),
		version:     getenv("VERSION"),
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

	mux.HandleFunc("GET /{$}", func(w http.ResponseWriter, r *http.Request) {
		if c.extraLatency > 0 {
			select {
			case <-time.After(c.extraLatency):
			case <-r.Context().Done():
				return
			}
		}
		if c.failRate > 0 && rnd() < c.failRate {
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
