// Package server is the Choreban HTTP server: the JSON API under /api and
// the Flutter web build at the root path, backed by one SQLite file.
package server

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"time"
)

// Clock tells the server the current time. Tests inject a fake one.
type Clock interface {
	Now() time.Time
}

// SystemClock is the real Clock.
type SystemClock struct{}

func (SystemClock) Now() time.Time { return time.Now() }

// Options are the server's dependencies.
type Options struct {
	DBPath   string         // path to the SQLite file; created if missing
	Location *time.Location // the Household timezone; nil means the machine's
	Clock    Clock          // source of the current time; nil means SystemClock
	WebDir   string         // directory holding the Flutter web build; empty serves a placeholder page

	// DevCORSOrigin, if set, lets a web page served from that one origin call
	// the API (for `flutter run -d chrome` during development). Empty: off.
	DevCORSOrigin string
}

// Server is the Choreban HTTP handler.
type Server struct {
	clock    Clock
	location *time.Location
	mux      *http.ServeMux
	handler  http.Handler
	db       *sql.DB
}

// New opens (creating or migrating) the database and builds the server.
func New(opts Options) (*Server, error) {
	web, err := webHandler(opts.WebDir)
	if err != nil {
		return nil, err
	}
	db, err := openDatabase(opts.DBPath)
	if err != nil {
		return nil, err
	}
	if opts.Clock == nil {
		opts.Clock = SystemClock{}
	}
	if opts.Location == nil {
		opts.Location = time.Local
	}
	s := &Server{clock: opts.Clock, location: opts.Location, mux: http.NewServeMux(), db: db}
	s.mux.HandleFunc("GET /api/health", s.handleHealth)
	s.mux.HandleFunc("GET /api/board", s.handleBoard)
	s.mux.HandleFunc("POST /api/chores", s.handleCreateChore)
	s.mux.HandleFunc("POST /api/chores/{id}/move", s.handleMoveChore)
	s.mux.HandleFunc("PATCH /api/chores/{id}", s.handleEditChore)
	s.mux.HandleFunc("DELETE /api/chores/{id}", s.handleDeleteChore)
	s.mux.HandleFunc("GET /api/history", s.handleHistory)
	s.mux.HandleFunc("POST /api/history/{id}/restore", s.handleRestoreChore)
	s.mux.HandleFunc("GET /api/members", s.handleListMembers)
	s.mux.HandleFunc("POST /api/members", s.handleAddMember)
	s.mux.HandleFunc("PATCH /api/members/{id}", s.handleRenameMember)
	s.mux.HandleFunc("DELETE /api/members/{id}", s.handleRemoveMember)
	s.mux.HandleFunc("/api", s.handleAPINotFound)
	s.mux.HandleFunc("/api/", s.handleAPINotFound)
	s.mux.Handle("/", web)
	s.handler = withDevCORS(opts.DevCORSOrigin, s.mux)
	return s, nil
}

func (s *Server) ServeHTTP(w http.ResponseWriter, r *http.Request) { s.handler.ServeHTTP(w, r) }

// Close releases the database.
func (s *Server) Close() error { return s.db.Close() }

func (s *Server) handleHealth(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
}

// handleAPINotFound answers every /api path no endpoint claims.
func (s *Server) handleAPINotFound(w http.ResponseWriter, r *http.Request) {
	writeError(w, http.StatusNotFound, "not found")
}

// writeError sends the API's error shape: {"error": message}.
func writeError(w http.ResponseWriter, status int, message string) {
	writeJSON(w, status, map[string]string{"error": message})
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}
