package server_test

import (
	"net/http"
	"testing"

	"github.com/a-mabe/choreban/server"
)

// The address `flutter run -d chrome --web-port 5050` serves the app from.
const devOrigin = "http://localhost:5050"

// fromOrigin sends a request as a browser page loaded from origin would.
func (s *testServer) fromOrigin(method, path, origin string, header map[string]string) *http.Response {
	s.t.Helper()
	req, err := http.NewRequest(method, s.URL+path, nil)
	if err != nil {
		s.t.Fatalf("build request: %v", err)
	}
	req.Header.Set("Origin", origin)
	for k, v := range header {
		req.Header.Set(k, v)
	}
	res, err := http.DefaultClient.Do(req)
	if err != nil {
		s.t.Fatalf("%s %s: %v", method, path, err)
	}
	res.Body.Close()
	return res
}

func withDevCORS(origin string) func(*server.Options) {
	return func(o *server.Options) { o.DevCORSOrigin = origin }
}

func TestCrossOriginRequestsAreNotAllowedByDefault(t *testing.T) {
	s := newTestServer(t)

	res := s.fromOrigin(http.MethodGet, "/api/board", devOrigin, nil)

	if got := res.Header.Get("Access-Control-Allow-Origin"); got != "" {
		t.Errorf("Access-Control-Allow-Origin = %q, want none", got)
	}
}

func TestDevCORSAllowsTheNamedOrigin(t *testing.T) {
	s := newTestServer(t, withDevCORS(devOrigin))

	res := s.fromOrigin(http.MethodGet, "/api/board", devOrigin, nil)

	if res.StatusCode != http.StatusOK {
		t.Fatalf("status = %d, want 200", res.StatusCode)
	}
	if got := res.Header.Get("Access-Control-Allow-Origin"); got != devOrigin {
		t.Errorf("Access-Control-Allow-Origin = %q, want %q", got, devOrigin)
	}
	if got := res.Header.Get("Vary"); got != "Origin" {
		t.Errorf("Vary = %q, want Origin", got)
	}
}

func TestDevCORSIgnoresOtherOrigins(t *testing.T) {
	s := newTestServer(t, withDevCORS(devOrigin))

	res := s.fromOrigin(http.MethodGet, "/api/board", "http://evil.example", nil)

	if got := res.Header.Get("Access-Control-Allow-Origin"); got != "" {
		t.Errorf("Access-Control-Allow-Origin = %q, want none", got)
	}
}

func TestDevCORSAnswersPreflightForEveryAPIMethod(t *testing.T) {
	s := newTestServer(t, withDevCORS(devOrigin))

	res := s.fromOrigin(http.MethodOptions, "/api/chores/1", devOrigin, map[string]string{
		"Access-Control-Request-Method":  "PATCH",
		"Access-Control-Request-Headers": "content-type",
	})

	if res.StatusCode != http.StatusNoContent {
		t.Fatalf("status = %d, want 204", res.StatusCode)
	}
	if got := res.Header.Get("Access-Control-Allow-Origin"); got != devOrigin {
		t.Errorf("Access-Control-Allow-Origin = %q, want %q", got, devOrigin)
	}
	if got := res.Header.Get("Access-Control-Allow-Methods"); got != "GET, POST, PATCH, DELETE" {
		t.Errorf("Access-Control-Allow-Methods = %q", got)
	}
	if got := res.Header.Get("Access-Control-Allow-Headers"); got != "Content-Type" {
		t.Errorf("Access-Control-Allow-Headers = %q", got)
	}
}

func TestDevCORSOnlyCoversTheAPI(t *testing.T) {
	s := newTestServer(t, withDevCORS(devOrigin))

	res := s.fromOrigin(http.MethodGet, "/", devOrigin, nil)

	if got := res.Header.Get("Access-Control-Allow-Origin"); got != "" {
		t.Errorf("Access-Control-Allow-Origin on the web build = %q, want none", got)
	}
}

func TestConfigDevCORS(t *testing.T) {
	cfg, err := server.LoadConfig(nil, noEnv)
	if err != nil {
		t.Fatal(err)
	}
	if cfg.DevCORSOrigin != "" {
		t.Errorf("default DevCORSOrigin = %q, want empty", cfg.DevCORSOrigin)
	}

	cfg, err = server.LoadConfig([]string{"-dev-cors", devOrigin}, noEnv)
	if err != nil {
		t.Fatal(err)
	}
	if cfg.DevCORSOrigin != devOrigin {
		t.Errorf("flag DevCORSOrigin = %q, want %q", cfg.DevCORSOrigin, devOrigin)
	}

	cfg, err = server.LoadConfig(nil, env(map[string]string{"CHOREBAN_DEV_CORS": devOrigin}))
	if err != nil {
		t.Fatal(err)
	}
	if cfg.DevCORSOrigin != devOrigin {
		t.Errorf("env DevCORSOrigin = %q, want %q", cfg.DevCORSOrigin, devOrigin)
	}
}
