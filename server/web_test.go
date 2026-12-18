package server_test

import (
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/a-mabe/choreban/server"
)

// writeWebBuild creates a fake Flutter web build and returns its directory.
func writeWebBuild(t *testing.T, files map[string]string) string {
	t.Helper()
	dir := t.TempDir()
	for name, content := range files {
		path := filepath.Join(dir, filepath.FromSlash(name))
		if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(path, []byte(content), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	return dir
}

func withWebDir(dir string) func(*server.Options) {
	return func(o *server.Options) { o.WebDir = dir }
}

func TestRootServesWebBuild(t *testing.T) {
	dir := writeWebBuild(t, map[string]string{
		"index.html":   "<html>choreban web app</html>",
		"main.dart.js": "console.log('choreban')",
	})
	s := newTestServer(t, withWebDir(dir))

	index := s.get("/")
	if index.Status != http.StatusOK || string(index.Body) != "<html>choreban web app</html>" {
		t.Errorf("GET /: status %d, body %q; want the build's index.html", index.Status, index.Body)
	}
	js := s.get("/main.dart.js")
	if js.Status != http.StatusOK || string(js.Body) != "console.log('choreban')" {
		t.Errorf("GET /main.dart.js: status %d, body %q; want the build's file", js.Status, js.Body)
	}
}

func TestAPIPathsAreNeverServedByWebBuild(t *testing.T) {
	dir := writeWebBuild(t, map[string]string{
		"index.html": "<html>app</html>",
		"api/secret": "from the web build",
		"api/health": "from the web build",
	})
	s := newTestServer(t, withWebDir(dir))

	if res := s.get("/api/secret"); res.Status != http.StatusNotFound || strings.Contains(string(res.Body), "web build") {
		t.Errorf("GET /api/secret: status %d, body %q; want JSON 404", res.Status, res.Body)
	}
	if res := s.get("/api/health"); res.Status != http.StatusOK || strings.Contains(string(res.Body), "web build") {
		t.Errorf("GET /api/health: status %d, body %q; want the health endpoint", res.Status, res.Body)
	}
}

func TestRootServesPlaceholderWithoutWebBuild(t *testing.T) {
	s := newTestServer(t)

	res := s.get("/")

	if res.Status != http.StatusOK {
		t.Fatalf("status = %d, want 200", res.Status)
	}
	if ct := res.Header.Get("Content-Type"); !strings.HasPrefix(ct, "text/html") {
		t.Errorf("Content-Type = %q, want text/html", ct)
	}
}

func TestStartFailsWhenWebDirIsMissing(t *testing.T) {
	_, err := server.New(server.Options{
		DBPath:   filepath.Join(t.TempDir(), "choreban.db"),
		Location: time.UTC,
		Clock:    &fakeClock{now: testStart},
		WebDir:   filepath.Join(t.TempDir(), "no-such-build"),
	})

	if err == nil {
		t.Fatal("New succeeded, want an error")
	}
}
