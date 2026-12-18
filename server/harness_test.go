package server_test

import (
	"bytes"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"sync"
	"testing"
	"time"

	"github.com/a-mabe/choreban/server"
)

// fakeClock is a server.Clock whose time only changes when a test says so.
type fakeClock struct {
	mu  sync.Mutex
	now time.Time
}

func (c *fakeClock) Now() time.Time {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.now
}

// Set moves the clock to t.
func (c *fakeClock) Set(t time.Time) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.now = t
}

// Advance moves the clock forward by d.
func (c *fakeClock) Advance(d time.Duration) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.now = c.now.Add(d)
}

// testServer is the real server running in-process, with a fresh SQLite
// file, a fake clock and a fixed Household timezone. Tests talk to it over HTTP.
type testServer struct {
	t        *testing.T
	URL      string
	Clock    *fakeClock
	Location *time.Location
	DBPath   string

	opts    server.Options
	srv     *server.Server
	httpSrv *httptest.Server
}

// testTimezone is the fixed Household timezone used by tests.
const testTimezone = "America/New_York"

// testStart is the fake clock's starting time: 2026-03-10 12:00 in testTimezone.
var testStart = time.Date(2026, 3, 10, 16, 0, 0, 0, time.UTC)

// newTestServer starts a server for one test. Options can be adjusted with
// configure (for example to set WebDir) before the server starts.
// The server and database are closed when the test ends.
func newTestServer(t *testing.T, configure ...func(*server.Options)) *testServer {
	t.Helper()
	loc, err := time.LoadLocation(testTimezone)
	if err != nil {
		t.Fatalf("load timezone: %v", err)
	}
	clock := &fakeClock{now: testStart}
	opts := server.Options{
		DBPath:   filepath.Join(t.TempDir(), "choreban.db"),
		Location: loc,
		Clock:    clock,
	}
	for _, c := range configure {
		c(&opts)
	}
	s := &testServer{t: t, Clock: clock, Location: loc, DBPath: opts.DBPath, opts: opts}
	s.start()
	t.Cleanup(s.stop)
	return s
}

// restart stops the server and starts a new one on the same database file,
// as when the home server is restarted. The URL changes; s.do follows it.
func (s *testServer) restart() {
	s.t.Helper()
	s.stop()
	s.start()
}

func (s *testServer) start() {
	s.t.Helper()
	srv, err := server.New(s.opts)
	if err != nil {
		s.t.Fatalf("start server: %v", err)
	}
	s.srv = srv
	s.httpSrv = httptest.NewServer(srv)
	s.URL = s.httpSrv.URL
}

func (s *testServer) stop() {
	if s.srv == nil {
		return
	}
	s.httpSrv.Close()
	if err := s.srv.Close(); err != nil {
		s.t.Errorf("close server: %v", err)
	}
	s.srv, s.httpSrv = nil, nil
}

// response is a finished HTTP response with its body read.
type response struct {
	Status int
	Header http.Header
	Body   []byte
}

// decode decodes the response body into a value of type T, failing the test
// if it isn't valid JSON for T.
func decode[T any](t *testing.T, r response) T {
	t.Helper()
	var v T
	if err := json.Unmarshal(r.Body, &v); err != nil {
		t.Fatalf("decode %T from %q: %v", v, r.Body, err)
	}
	return v
}

// do sends a request to the server. body, if not nil, is sent as JSON.
func (s *testServer) do(method, path string, body any) response {
	s.t.Helper()
	var reader io.Reader
	if body != nil {
		b, err := json.Marshal(body)
		if err != nil {
			s.t.Fatalf("encode body: %v", err)
		}
		reader = bytes.NewReader(b)
	}
	req, err := http.NewRequest(method, s.URL+path, reader)
	if err != nil {
		s.t.Fatalf("build request: %v", err)
	}
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	res, err := http.DefaultClient.Do(req)
	if err != nil {
		s.t.Fatalf("%s %s: %v", method, path, err)
	}
	defer res.Body.Close()
	b, err := io.ReadAll(res.Body)
	if err != nil {
		s.t.Fatalf("read body: %v", err)
	}
	return response{Status: res.StatusCode, Header: res.Header, Body: b}
}

func (s *testServer) get(path string) response {
	s.t.Helper()
	return s.do(http.MethodGet, path, nil)
}

// errorBody is the API's error response shape.
type errorBody struct {
	Error string `json:"error"`
}
