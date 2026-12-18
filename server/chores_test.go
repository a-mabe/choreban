package server_test

import (
	"fmt"
	"net/http"
	"testing"
	"time"
)

// chore is a Chore as the API returns it.
type chore struct {
	ID        int64  `json:"id"`
	Title     string `json:"title"`
	Notes     string `json:"notes"`
	Column    string `json:"column"`
	CreatedAt string `json:"createdAt"`
	// MovedIntoDoneAt is "" when the API sends null.
	MovedIntoDoneAt string `json:"movedIntoDoneAt"`
	// DueDate is "" when the API sends null.
	DueDate string `json:"dueDate"`
	Overdue bool   `json:"overdue"`
	// Assignee is nil when the API sends null.
	Assignee *member `json:"assignee"`
}

func (s *testServer) createChore(body map[string]any) chore {
	s.t.Helper()
	res := s.do(http.MethodPost, "/api/chores", body)
	if res.Status != http.StatusCreated {
		s.t.Fatalf("create chore: status = %d, want 201; body %s", res.Status, res.Body)
	}
	return decode[chore](s.t, res)
}

func TestCreateChoreReturnsIt(t *testing.T) {
	s := newTestServer(t)

	c := s.createChore(map[string]any{"title": "Take out the bins", "notes": "Blue bin too"})

	if c.ID == 0 {
		t.Errorf("id is zero")
	}
	if c.Title != "Take out the bins" || c.Notes != "Blue bin too" {
		t.Errorf("title, notes = %q, %q", c.Title, c.Notes)
	}
	if c.Column != "todo" {
		t.Errorf("column = %q, want todo", c.Column)
	}
	if c.CreatedAt != "2026-03-10T16:00:00Z" {
		t.Errorf("createdAt = %q, want the server clock's time in UTC", c.CreatedAt)
	}
}

// board is the Board as the API returns it.
type board struct {
	Columns []struct {
		Column string  `json:"column"`
		Chores []chore `json:"chores"`
	} `json:"columns"`
}

func (s *testServer) board() board {
	s.t.Helper()
	res := s.get("/api/board")
	if res.Status != http.StatusOK {
		s.t.Fatalf("get board: status = %d; body %s", res.Status, res.Body)
	}
	return decode[board](s.t, res)
}

// titles returns the titles of the Chores in column, in Board order.
func (b board) titles(column string) []string {
	titles := []string{}
	for _, c := range b.Columns {
		if c.Column == column {
			for _, ch := range c.Chores {
				titles = append(titles, ch.Title)
			}
		}
	}
	return titles
}

func TestNewChoreAppearsOnTheBoardInToDo(t *testing.T) {
	s := newTestServer(t)
	created := s.createChore(map[string]any{"title": "Water the plants", "notes": "Not the cactus"})

	b := s.board()

	if len(b.Columns) != 3 || len(b.Columns[0].Chores) != 1 {
		t.Fatalf("want one Chore in To do, got %+v", b)
	}
	if got := b.Columns[0].Chores[0]; got != created {
		t.Errorf("Board Chore = %+v, want %+v", got, created)
	}
	if len(b.Columns[1].Chores) != 0 || len(b.Columns[2].Chores) != 0 {
		t.Errorf("Doing and Done should be empty: %+v", b)
	}
}

func TestNewChoresAppearNewestFirstInToDo(t *testing.T) {
	s := newTestServer(t)
	s.createChore(map[string]any{"title": "First"})
	s.Clock.Advance(time.Minute)
	s.createChore(map[string]any{"title": "Second"})
	s.Clock.Advance(time.Minute)
	s.createChore(map[string]any{"title": "Third"})

	got := s.board().titles("todo")

	want := []string{"Third", "Second", "First"}
	if fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("To do = %v, want %v", got, want)
	}
}

func TestCreateChoreWithoutTitleIsRejectedAndNotSaved(t *testing.T) {
	s := newTestServer(t)

	for name, body := range map[string]any{
		"empty title":      map[string]any{"title": ""},
		"whitespace title": map[string]any{"title": " \t\n ", "notes": "something"},
		"missing title":    map[string]any{"notes": "something"},
		"not an object":    []string{"Dishes"},
	} {
		res := s.do(http.MethodPost, "/api/chores", body)

		if res.Status != http.StatusBadRequest {
			t.Errorf("%s: status = %d, want 400", name, res.Status)
			continue
		}
		if msg := decode[errorBody](t, res).Error; msg == "" {
			t.Errorf("%s: error message is empty", name)
		}
	}
	if got := s.board().titles("todo"); len(got) != 0 {
		t.Errorf("To do = %v, want nothing saved", got)
	}
}

func TestCreateChoreWithJustATitle(t *testing.T) {
	s := newTestServer(t)

	c := s.createChore(map[string]any{"title": "  Hoover the stairs  "})

	if c.Title != "Hoover the stairs" {
		t.Errorf("title = %q, want it without surrounding whitespace", c.Title)
	}
	if c.Notes != "" {
		t.Errorf("notes = %q, want empty", c.Notes)
	}
}

func TestCreatedChoreMatchesFixture(t *testing.T) {
	s := newTestServer(t)

	res := s.do(http.MethodPost, "/api/chores", map[string]any{"title": "Take out the bins", "notes": "Blue bin"})

	assertMatchesFixture(t, res, "chore.json")
}

func TestBoardWithChoresMatchesFixture(t *testing.T) {
	s := newTestServer(t)
	hoover := s.createChore(map[string]any{"title": "Hoover the stairs"})
	s.do(http.MethodPost, fmt.Sprintf("/api/chores/%d/move", hoover.ID), map[string]any{"column": "done"})
	sam := s.addMember("Sam")
	s.createChore(map[string]any{"title": "Take out the bins", "notes": "Blue bin", "assigneeId": sam.ID})
	s.createChore(map[string]any{"title": "Water the plants"})

	assertMatchesFixture(t, s.get("/api/board"), "board_with_chores.json")
}

func TestValidationErrorMatchesFixture(t *testing.T) {
	s := newTestServer(t)

	res := s.do(http.MethodPost, "/api/chores", map[string]any{"title": ""})

	assertMatchesFixture(t, res, "error.json")
}
