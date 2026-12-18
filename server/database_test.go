package server_test

import (
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/a-mabe/choreban/server"
)

func TestFirstStartCreatesDatabaseFile(t *testing.T) {
	dbPath := filepath.Join(t.TempDir(), "data", "choreban.db")

	s := newTestServer(t, func(o *server.Options) { o.DBPath = dbPath })

	if _, err := os.Stat(dbPath); err != nil {
		t.Fatalf("database file not created at %s: %v", dbPath, err)
	}
	if res := s.get("/api/health"); res.Status != http.StatusOK {
		t.Errorf("health status = %d, want 200", res.Status)
	}
}

func TestServerStartsAgainOnExistingDatabase(t *testing.T) {
	dbPath := filepath.Join(t.TempDir(), "choreban.db")
	opts := server.Options{DBPath: dbPath, Location: time.UTC, Clock: &fakeClock{now: testStart}}

	first, err := server.New(opts)
	if err != nil {
		t.Fatalf("first start: %v", err)
	}
	if err := first.Close(); err != nil {
		t.Fatalf("close: %v", err)
	}
	second, err := server.New(opts)
	if err != nil {
		t.Fatalf("second start: %v", err)
	}
	defer second.Close()

	rec := httptest.NewRecorder()
	second.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/api/health", nil))
	if rec.Code != http.StatusOK {
		t.Errorf("health after restart = %d, want 200", rec.Code)
	}
}

func TestStartFailsWhenDatabaseCannotBeCreated(t *testing.T) {
	notADir := filepath.Join(t.TempDir(), "file")
	if err := os.WriteFile(notADir, nil, 0o644); err != nil {
		t.Fatal(err)
	}

	_, err := server.New(server.Options{
		DBPath:   filepath.Join(notADir, "choreban.db"),
		Location: time.UTC,
		Clock:    &fakeClock{now: testStart},
	})

	if err == nil {
		t.Fatal("New succeeded, want an error")
	}
}
