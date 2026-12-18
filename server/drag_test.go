package server_test

import (
	"fmt"
	"net/http"
	"testing"
)

// moveTo moves a Chore to a position in a column and fails the test unless
// the server accepts it.
func (s *testServer) moveTo(id int64, column string, position int) chore {
	s.t.Helper()
	return s.move(id, map[string]any{"column": column, "position": position})
}

func TestDraggedChoreLandsAtTheDropPosition(t *testing.T) {
	s := newTestServer(t)
	for _, title := range []string{"Bins", "Hoover", "Dishes"} {
		c := s.createChore(map[string]any{"title": title})
		s.move(c.ID, map[string]any{"column": "doing"})
	}
	laundry := s.createChore(map[string]any{"title": "Laundry"})

	moved := s.moveTo(laundry.ID, "doing", 2)

	if moved.Column != "doing" {
		t.Errorf("moved Chore column = %q, want doing", moved.Column)
	}
	if got, want := s.board().titles("doing"), "[Dishes Hoover Laundry Bins]"; fmt.Sprint(got) != want {
		t.Errorf("Doing = %v, want %v", got, want)
	}
}

func TestChoreDraggedWithinItsColumnStaysWhereItWasDropped(t *testing.T) {
	s := newTestServer(t)
	var ids []int64
	for _, title := range []string{"Bins", "Hoover", "Dishes"} {
		ids = append(ids, s.createChore(map[string]any{"title": title}).ID)
	}
	// To do is now Dishes, Hoover, Bins.

	s.moveTo(ids[2], "todo", 2) // Dishes to the bottom
	if got, want := s.board().titles("todo"), "[Hoover Bins Dishes]"; fmt.Sprint(got) != want {
		t.Fatalf("after dragging down: To do = %v, want %v", got, want)
	}

	s.moveTo(ids[0], "todo", 0) // Bins to the top
	if got, want := s.board().titles("todo"), "[Bins Hoover Dishes]"; fmt.Sprint(got) != want {
		t.Errorf("after dragging up: To do = %v, want %v", got, want)
	}
}

func TestChoreCanBeDroppedAtTheEndOfAColumn(t *testing.T) {
	s := newTestServer(t)
	bins := s.createChore(map[string]any{"title": "Bins"})
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.move(bins.ID, map[string]any{"column": "done"})
	s.move(dishes.ID, map[string]any{"column": "done"})
	laundry := s.createChore(map[string]any{"title": "Laundry"})

	s.moveTo(laundry.ID, "done", 2)

	if got, want := s.board().titles("done"), "[Dishes Bins Laundry]"; fmt.Sprint(got) != want {
		t.Errorf("Done = %v, want %v", got, want)
	}
	if got := s.board().titles("todo"); len(got) != 0 {
		t.Errorf("To do = %v, want empty", got)
	}
}

func TestDropPositionOutsideTheColumnIsRejected(t *testing.T) {
	s := newTestServer(t)
	bins := s.createChore(map[string]any{"title": "Bins"})
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.move(bins.ID, map[string]any{"column": "doing"})
	// To do: Dishes. Doing: Bins.

	for name, body := range map[string]any{
		"past the end of another column": map[string]any{"column": "doing", "position": 2},
		"past the end of its own column": map[string]any{"column": "todo", "position": 1},
		"negative":                       map[string]any{"column": "doing", "position": -1},
		"not a number":                   map[string]any{"column": "doing", "position": "top"},
		"not a whole number":             map[string]any{"column": "doing", "position": 0.5},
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
	b := s.board()
	if got := b.titles("todo"); fmt.Sprint(got) != "[Dishes]" {
		t.Errorf("To do = %v, want the Chore left where it was", got)
	}
	if got := b.titles("doing"); fmt.Sprint(got) != "[Bins]" {
		t.Errorf("Doing = %v, want unchanged", got)
	}
}

func TestDropPositionOfNullMeansTheTop(t *testing.T) {
	s := newTestServer(t)
	bins := s.createChore(map[string]any{"title": "Bins"})
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.move(bins.ID, map[string]any{"column": "doing"})

	s.move(dishes.ID, map[string]any{"column": "doing", "position": nil})

	if got, want := s.board().titles("doing"), "[Dishes Bins]"; fmt.Sprint(got) != want {
		t.Errorf("Doing = %v, want %v", got, want)
	}
}

func TestDropPositionsStayExactAfterADelete(t *testing.T) {
	s := newTestServer(t)
	ids := map[string]int64{}
	for _, title := range []string{"Dusting", "Bins", "Hoover", "Dishes"} {
		ids[title] = s.createChore(map[string]any{"title": title}).ID
	}
	// To do: Dishes, Hoover, Bins, Dusting.
	if res := s.deleteChore(ids["Hoover"]); res.Status != http.StatusNoContent {
		t.Fatalf("delete: status = %d", res.Status)
	}
	laundry := s.createChore(map[string]any{"title": "Laundry"})
	s.move(laundry.ID, map[string]any{"column": "doing"})

	s.moveTo(laundry.ID, "todo", 2)

	if got, want := s.board().titles("todo"), "[Dishes Bins Laundry Dusting]"; fmt.Sprint(got) != want {
		t.Errorf("To do = %v, want %v", got, want)
	}
	s.moveTo(ids["Dishes"], "todo", 3)
	if got, want := s.board().titles("todo"), "[Bins Laundry Dusting Dishes]"; fmt.Sprint(got) != want {
		t.Errorf("after dragging to the bottom: To do = %v, want %v", got, want)
	}
}

func TestDroppedOrderIsTheSameForEveryoneAndKept(t *testing.T) {
	s := newTestServer(t)
	var ids []int64
	for _, title := range []string{"Bins", "Hoover", "Dishes"} {
		ids = append(ids, s.createChore(map[string]any{"title": title}).ID)
	}
	s.moveTo(ids[2], "todo", 1) // Dishes below Hoover

	want := "[Hoover Dishes Bins]"
	if got := s.board().titles("todo"); fmt.Sprint(got) != want {
		t.Fatalf("To do = %v, want %v", got, want)
	}
	s.restart()
	if got := s.board().titles("todo"); fmt.Sprint(got) != want {
		t.Errorf("after a restart: To do = %v, want %v", got, want)
	}
}
