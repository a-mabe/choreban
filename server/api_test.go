package server_test

import (
	"net/http"
	"testing"
)

func TestUnknownAPIPathsReturnJSON404(t *testing.T) {
	s := newTestServer(t)

	for _, path := range []string{"/api/nope", "/api/", "/api", "/api/health/extra"} {
		res := s.get(path)

		if res.Status != http.StatusNotFound {
			t.Errorf("GET %s: status = %d, want 404", path, res.Status)
			continue
		}
		if ct := res.Header.Get("Content-Type"); ct != "application/json" {
			t.Errorf("GET %s: Content-Type = %q, want application/json", path, ct)
		}
		if body := decode[errorBody](t, res); body.Error == "" {
			t.Errorf("GET %s: error message is empty", path)
		}
	}
}

func TestAPIHasNoAuthentication(t *testing.T) {
	s := newTestServer(t)

	// A request with no credentials of any kind is served (ADR 0002).
	res := s.get("/api/health")

	if res.Status != http.StatusOK {
		t.Fatalf("status = %d, want 200", res.Status)
	}
	if h := res.Header.Get("WWW-Authenticate"); h != "" {
		t.Errorf("WWW-Authenticate = %q, want none", h)
	}
}
