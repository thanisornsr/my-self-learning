package main

import (
	"fmt"
	"net/http"
	"sort"
	"strconv"
	"sync"
	"time"
)

// metrics counts requests by path and status and keeps a latency histogram per
// path, and serves them in the Prometheus text format. It uses only the
// standard library, so the image stays small and has no dependencies to patch.
//
// The SLO in this project is computed from the load balancer's CloudWatch
// metrics, not from these. These are here for debugging and for the optional
// Grafana stretch unit.
type metrics struct {
	mu       sync.Mutex
	requests map[[2]string]uint64 // {path, status} -> count
	hist     map[string]*histogram
}

// Upper bounds of the latency buckets, in seconds.
var buckets = []float64{0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5}

type histogram struct {
	counts []uint64 // one per bucket; the +Inf bucket is count
	count  uint64
	sum    float64
}

func newMetrics() *metrics {
	return &metrics{requests: map[[2]string]uint64{}, hist: map[string]*histogram{}}
}

func (m *metrics) observe(path string, status int, d time.Duration) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.requests[[2]string{path, strconv.Itoa(status)}]++
	h := m.hist[path]
	if h == nil {
		h = &histogram{counts: make([]uint64, len(buckets))}
		m.hist[path] = h
	}
	s := d.Seconds()
	for i, b := range buckets {
		if s <= b {
			h.counts[i]++
		}
	}
	h.count++
	h.sum += s
}

// instrument records every request except scrapes of /metrics itself.
// Paths outside the known routes are grouped as "other", so random URLs
// can't create unlimited series.
func (m *metrics) instrument(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		rec := &statusRecorder{ResponseWriter: w, status: http.StatusOK}
		next.ServeHTTP(rec, r)
		path := r.URL.Path
		switch path {
		case "/metrics":
			return
		case "/", "/healthz", "/admin/fault":
		default:
			path = "other"
		}
		m.observe(path, rec.status, time.Since(start))
	})
}

func (m *metrics) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	m.mu.Lock()
	defer m.mu.Unlock()
	w.Header().Set("Content-Type", "text/plain; version=0.0.4")

	keys := make([][2]string, 0, len(m.requests))
	for k := range m.requests {
		keys = append(keys, k)
	}
	sort.Slice(keys, func(i, j int) bool { return keys[i][0]+keys[i][1] < keys[j][0]+keys[j][1] })
	fmt.Fprintln(w, "# TYPE http_requests_total counter")
	for _, k := range keys {
		fmt.Fprintf(w, "http_requests_total{path=%q,status=%q} %d\n", k[0], k[1], m.requests[k])
	}

	paths := make([]string, 0, len(m.hist))
	for p := range m.hist {
		paths = append(paths, p)
	}
	sort.Strings(paths)
	fmt.Fprintln(w, "# TYPE http_request_duration_seconds histogram")
	for _, p := range paths {
		h := m.hist[p]
		for i, b := range buckets {
			fmt.Fprintf(w, "http_request_duration_seconds_bucket{path=%q,le=%q} %d\n", p, strconv.FormatFloat(b, 'f', -1, 64), h.counts[i])
		}
		fmt.Fprintf(w, "http_request_duration_seconds_bucket{path=%q,le=\"+Inf\"} %d\n", p, h.count)
		fmt.Fprintf(w, "http_request_duration_seconds_sum{path=%q} %g\n", p, h.sum)
		fmt.Fprintf(w, "http_request_duration_seconds_count{path=%q} %d\n", p, h.count)
	}
}
