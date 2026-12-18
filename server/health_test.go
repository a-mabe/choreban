package server_test

import (
	"net/http"
	"testing"
)

func TestHealthReturnsOK(t *testing.T) {
	s := newTestServer(t)

	res := s.get("/api/health")

	if res.Status != http.StatusOK {
		t.Fatalf("status = %d, want 200; body %q", res.Status, res.Body)
	}
	body := decode[map[string]string](t, res)
	if body["status"] != "ok" {
		t.Errorf("body = %v, want status ok", body)
	}
}
