package server

import (
	"path/filepath"
	"testing"
)

// TestRestartKeepsExistingData checks that reopening an existing database
// migrates it without losing rows. It reaches into SQL only because no API
// endpoint writes data yet; replace it with an HTTP test (add a Member,
// restart, list Members) once the Members endpoints exist.
func TestRestartKeepsExistingData(t *testing.T) {
	path := filepath.Join(t.TempDir(), "choreban.db")
	db, err := openDatabase(path)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := db.Exec("INSERT INTO members (name) VALUES ('Sam')"); err != nil {
		t.Fatal(err)
	}
	db.Close()

	db, err = openDatabase(path)
	if err != nil {
		t.Fatalf("reopen: %v", err)
	}
	defer db.Close()
	var name string
	if err := db.QueryRow("SELECT name FROM members").Scan(&name); err != nil {
		t.Fatalf("read back: %v", err)
	}
	if name != "Sam" {
		t.Errorf("name = %q, want Sam", name)
	}
}
