package server_test

import (
	"encoding/json"
	"fmt"
	"net/http"
	"testing"
	"time"
)

func (s *testServer) move(id int64, body map[string]any) chore {
	s.t.Helper()
	res := s.do(http.MethodPost, fmt.Sprintf("/api/chores/%d/move", id), body)
	if res.Status != http.StatusOK {
		s.t.Fatalf("move chore %d: status = %d, want 200; body %s", id, res.Status, res.Body)
	}
	return decode[chore](s.t, res)
}

func TestMovedChoreGoesToTheTopOfItsNewColumn(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	bins := s.createChore(map[string]any{"title": "Bins"})
	s.move(dishes.ID, map[string]any{"column": "doing"})

	moved := s.move(bins.ID, map[string]any{"column": "doing"})

	if moved.ID != bins.ID || moved.Column != "doing" {
		t.Errorf("moved Chore = %+v, want Bins in doing", moved)
	}
	b := s.board()
	if got, want := b.titles("doing"), []string{"Bins", "Dishes"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("Doing = %v, want %v", got, want)
	}
	if got := b.titles("todo"); len(got) != 0 {
		t.Errorf("To do = %v, want empty", got)
	}
}

func TestMoveToAnUnknownColumnIsRejected(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})

	for name, body := range map[string]any{
		"unknown column": map[string]any{"column": "finished"},
		"label not name": map[string]any{"column": "To do"},
		"missing column": map[string]any{},
		"not an object":  []string{"doing"},
	} {
		res := s.do(http.MethodPost, fmt.Sprintf("/api/chores/%d/move", dishes.ID), body)

		if res.Status != http.StatusBadRequest {
			t.Errorf("%s: status = %d, want 400", name, res.Status)
			continue
		}
		if msg := decode[errorBody](t, res).Error; msg == "" {
			t.Errorf("%s: error message is empty", name)
		}
	}
	if got := s.board().titles("todo"); fmt.Sprint(got) != "[Dishes]" {
		t.Errorf("To do = %v, want the Chore left where it was", got)
	}
}

func TestMovingAnUnknownChoreIsNotFound(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})

	for _, path := range []string{
		fmt.Sprintf("/api/chores/%d/move", dishes.ID+1),
		"/api/chores/dishes/move",
	} {
		res := s.do(http.MethodPost, path, map[string]any{"column": "doing"})

		if res.Status != http.StatusNotFound {
			t.Errorf("%s: status = %d, want 404", path, res.Status)
			continue
		}
		if msg := decode[errorBody](t, res).Error; msg == "" {
			t.Errorf("%s: error message is empty", path)
		}
	}
}

func TestChoresMoveBetweenAnyTwoColumnsBackwardsIncluded(t *testing.T) {
	columns := []string{"todo", "doing", "done"}
	for _, from := range columns {
		for _, to := range columns {
			t.Run(from+" to "+to, func(t *testing.T) {
				s := newTestServer(t)
				// Fill every column so the move has neighbours on both sides.
				for _, c := range columns {
					for _, title := range []string{c + " bottom", c + " middle", c + " top"} {
						ch := s.createChore(map[string]any{"title": title})
						if c != "todo" {
							s.move(ch.ID, map[string]any{"column": c})
						}
					}
				}
				var middle chore
				for _, col := range s.board().Columns {
					if col.Column == from {
						middle = col.Chores[1]
					}
				}

				moved := s.move(middle.ID, map[string]any{"column": to})

				if moved.Column != to {
					t.Errorf("moved Chore's column = %q, want %q", moved.Column, to)
				}
				b := s.board()
				for _, c := range columns {
					want := []string{c + " top", c + " bottom"}
					if c != from {
						want = []string{c + " top", c + " middle", c + " bottom"}
					}
					if c == to {
						want = append([]string{from + " middle"}, want...)
					}
					if got := b.titles(c); fmt.Sprint(got) != fmt.Sprint(want) {
						t.Errorf("%s = %v, want %v", c, got, want)
					}
				}
			})
		}
	}
}

func TestRepeatedMovesKeepEachColumnsOrder(t *testing.T) {
	s := newTestServer(t)
	a := s.createChore(map[string]any{"title": "A"})
	b := s.createChore(map[string]any{"title": "B"})
	c := s.createChore(map[string]any{"title": "C"})

	s.move(b.ID, map[string]any{"column": "doing"})
	s.move(a.ID, map[string]any{"column": "doing"})
	s.move(b.ID, map[string]any{"column": "todo"})
	s.move(c.ID, map[string]any{"column": "done"})
	s.move(a.ID, map[string]any{"column": "todo"})
	d := s.createChore(map[string]any{"title": "D"})
	s.move(d.ID, map[string]any{"column": "todo"})

	board := s.board()
	if got, want := board.titles("todo"), []string{"D", "A", "B"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("To do = %v, want %v", got, want)
	}
	if got := board.titles("doing"); len(got) != 0 {
		t.Errorf("Doing = %v, want empty", got)
	}
	if got, want := board.titles("done"), []string{"C"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("Done = %v, want %v", got, want)
	}
}

// boardChore finds the Chore with id on the Board.
func (b board) chore(t *testing.T, id int64) chore {
	t.Helper()
	for _, col := range b.Columns {
		for _, c := range col.Chores {
			if c.ID == id {
				return c
			}
		}
	}
	t.Fatalf("Chore %d is not on the Board", id)
	return chore{}
}

func TestMovingIntoDoneRecordsWhenFromTheServerClock(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.Clock.Advance(90 * time.Minute)

	moved := s.move(dishes.ID, map[string]any{"column": "done"})

	if moved.MovedIntoDoneAt != "2026-03-10T17:30:00Z" {
		t.Errorf("movedIntoDoneAt = %q, want the server clock's time in UTC", moved.MovedIntoDoneAt)
	}
	if got := s.board().chore(t, dishes.ID).MovedIntoDoneAt; got != "2026-03-10T17:30:00Z" {
		t.Errorf("Board movedIntoDoneAt = %q, want 2026-03-10T17:30:00Z", got)
	}
}

func TestChoresOutsideDoneHaveNoMovedIntoDoneAt(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	res := s.do(http.MethodPost, fmt.Sprintf("/api/chores/%d/move", dishes.ID), map[string]any{"column": "doing"})

	var body map[string]any
	if err := json.Unmarshal(res.Body, &body); err != nil {
		t.Fatal(err)
	}
	if v, ok := body["movedIntoDoneAt"]; !ok || v != nil {
		t.Errorf("movedIntoDoneAt = %v (present %v), want null", v, ok)
	}
}

func TestMovingOutOfDoneClearsMovedIntoDoneAt(t *testing.T) {
	for _, to := range []string{"todo", "doing"} {
		s := newTestServer(t)
		dishes := s.createChore(map[string]any{"title": "Dishes"})
		s.move(dishes.ID, map[string]any{"column": "done"})

		moved := s.move(dishes.ID, map[string]any{"column": to})

		if moved.MovedIntoDoneAt != "" {
			t.Errorf("to %s: movedIntoDoneAt = %q, want null", to, moved.MovedIntoDoneAt)
		}
		if got := s.board().chore(t, dishes.ID).MovedIntoDoneAt; got != "" {
			t.Errorf("to %s: Board movedIntoDoneAt = %q, want null", to, got)
		}
	}
}

func TestMovingBackIntoDoneRestartsMovedIntoDoneAt(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.move(dishes.ID, map[string]any{"column": "done"})
	s.Clock.Advance(3 * 24 * time.Hour)
	s.move(dishes.ID, map[string]any{"column": "doing"})
	s.Clock.Advance(time.Hour)

	moved := s.move(dishes.ID, map[string]any{"column": "done"})

	if moved.MovedIntoDoneAt != "2026-03-13T17:00:00Z" {
		t.Errorf("movedIntoDoneAt = %q, want the time of the latest move into Done", moved.MovedIntoDoneAt)
	}
}

func TestMovingWithinDoneKeepsMovedIntoDoneAt(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	bins := s.createChore(map[string]any{"title": "Bins"})
	s.move(dishes.ID, map[string]any{"column": "done"})
	s.Clock.Advance(time.Hour)
	s.move(bins.ID, map[string]any{"column": "done"})
	s.Clock.Advance(time.Hour)

	moved := s.move(dishes.ID, map[string]any{"column": "done"})

	if moved.MovedIntoDoneAt != "2026-03-10T16:00:00Z" {
		t.Errorf("movedIntoDoneAt = %q, want it unchanged: the Chore never left Done", moved.MovedIntoDoneAt)
	}
	if got, want := s.board().titles("done"), []string{"Dishes", "Bins"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("Done = %v, want %v", got, want)
	}
}

func TestChoreMovedIntoDoneMatchesFixture(t *testing.T) {
	s := newTestServer(t)
	hoover := s.createChore(map[string]any{"title": "Hoover the stairs"})

	res := s.do(http.MethodPost, fmt.Sprintf("/api/chores/%d/move", hoover.ID), map[string]any{"column": "done"})

	assertMatchesFixture(t, res, "chore_in_done.json")
}

func TestChoreMovedOutOfDoneMatchesFixture(t *testing.T) {
	s := newTestServer(t)
	bins := s.createChore(map[string]any{"title": "Take out the bins", "notes": "Blue bin"})
	s.move(bins.ID, map[string]any{"column": "done"})

	res := s.do(http.MethodPost, fmt.Sprintf("/api/chores/%d/move", bins.ID), map[string]any{"column": "todo"})

	assertMatchesFixture(t, res, "chore.json")
}
