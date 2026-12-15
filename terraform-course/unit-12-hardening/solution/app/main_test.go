package main

import (
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func get(t *testing.T, h http.Handler, path string) *httptest.ResponseRecorder {
	t.Helper()
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, path, nil))
	return rec
}

func quiet() *slog.Logger { return slog.New(slog.NewJSONHandler(io.Discard, nil)) }

func TestRoutes(t *testing.T) {
	h := newHandler(config{environment: "dev", version: "abc123"}, newMetrics(), quiet(), func() float64 { return 0.5 })

	if rec := get(t, h, "/"); rec.Code != 200 || !strings.Contains(rec.Body.String(), `"version":"abc123"`) {
		t.Fatalf("GET / = %d %q", rec.Code, rec.Body.String())
	}
	if rec := get(t, h, "/healthz"); rec.Code != 200 {
		t.Fatalf("GET /healthz = %d", rec.Code)
	}
	if rec := get(t, h, "/nope"); rec.Code != 404 {
		t.Fatalf("GET /nope = %d, want 404", rec.Code)
	}
	body := get(t, h, "/metrics").Body.String()
	for _, want := range []string{
		`http_requests_total{path="/",status="200"} 1`,
		`http_requests_total{path="other",status="404"} 1`,
		`http_request_duration_seconds_count{path="/healthz"} 1`,
	} {
		if !strings.Contains(body, want) {
			t.Errorf("/metrics missing %q\n%s", want, body)
		}
	}
}

func TestFailRate(t *testing.T) {
	cases := []struct {
		rate float64
		rnd  float64
		want int
	}{
		{0, 0, 200},
		{0.1, 0.05, 500},
		{0.1, 0.5, 200},
		{1, 0.999, 500},
	}
	for _, c := range cases {
		h := newHandler(config{failRate: c.rate}, newMetrics(), quiet(), func() float64 { return c.rnd })
		if got := get(t, h, "/").Code; got != c.want {
			t.Errorf("rate %v rnd %v: status %d, want %d", c.rate, c.rnd, got, c.want)
		}
		// Health checks never fail on purpose, or ECS would replace the task
		// instead of letting the SLO alert fire.
		if got := get(t, h, "/healthz").Code; got != 200 {
			t.Errorf("rate %v: /healthz = %d", c.rate, got)
		}
	}
}

func TestExtraLatency(t *testing.T) {
	h := newHandler(config{extraLatency: 30 * time.Millisecond}, newMetrics(), quiet(), func() float64 { return 0 })
	start := time.Now()
	get(t, h, "/")
	if d := time.Since(start); d < 30*time.Millisecond {
		t.Fatalf("request took %v, want at least 30ms", d)
	}
}

func TestLoadConfig(t *testing.T) {
	env := func(m map[string]string) func(string) string { return func(k string) string { return m[k] } }

	c, err := loadConfig(env(map[string]string{}))
	if err != nil || c.port != "8080" || c.failRate != 0 {
		t.Fatalf("defaults: %+v, %v", c, err)
	}
	c, err = loadConfig(env(map[string]string{"FAIL_RATE": "0.25", "EXTRA_LATENCY_MS": "200"}))
	if err != nil || c.failRate != 0.25 || c.extraLatency != 200*time.Millisecond {
		t.Fatalf("set: %+v, %v", c, err)
	}
	for _, bad := range []map[string]string{{"FAIL_RATE": "2"}, {"FAIL_RATE": "x"}, {"EXTRA_LATENCY_MS": "-1"}} {
		if _, err := loadConfig(env(bad)); err == nil {
			t.Errorf("loadConfig(%v) accepted a bad value", bad)
		}
	}
}

func TestAdminFault(t *testing.T) {
	post := func(h http.Handler, auth, body string) int {
		req := httptest.NewRequest(http.MethodPost, "/admin/fault", strings.NewReader(body))
		if auth != "" {
			req.Header.Set("Authorization", auth)
		}
		rec := httptest.NewRecorder()
		h.ServeHTTP(rec, req)
		return rec.Code
	}

	// No token configured: the endpoint doesn't exist.
	off := newHandler(config{}, newMetrics(), quiet(), func() float64 { return 0 })
	if got := post(off, "Bearer x", `{"fail_rate":1}`); got != http.StatusNotFound && got != http.StatusMethodNotAllowed {
		t.Fatalf("without ADMIN_TOKEN: status %d, want 404 or 405", got)
	}

	h := newHandler(config{adminToken: "s3cret"}, newMetrics(), quiet(), func() float64 { return 0.5 })
	if got := post(h, "", `{"fail_rate":1}`); got != 401 {
		t.Fatalf("no token: %d, want 401", got)
	}
	if got := post(h, "Bearer wrong", `{"fail_rate":1}`); got != 401 {
		t.Fatalf("wrong token: %d, want 401", got)
	}
	if got := post(h, "Bearer s3cret", `{"fail_rate":2}`); got != 400 {
		t.Fatalf("fail_rate 2: %d, want 400", got)
	}
	if got := get(t, h, "/").Code; got != 200 {
		t.Fatalf("before fault: %d", got)
	}
	if got := post(h, "Bearer s3cret", `{"fail_rate":1}`); got != 200 {
		t.Fatalf("set fault: %d, want 200", got)
	}
	if got := get(t, h, "/").Code; got != 500 {
		t.Fatalf("after fail_rate 1: %d, want 500", got)
	}
	if got := post(h, "Bearer s3cret", `{"fail_rate":0}`); got != 200 {
		t.Fatalf("clear fault: %d", got)
	}
	if got := get(t, h, "/").Code; got != 200 {
		t.Fatalf("after clearing: %d, want 200", got)
	}
}
