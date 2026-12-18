package server_test

import (
	"fmt"
	"net/http"
	"testing"
	"time"
)

// doneWithAHistoryChoreBetween sets up Done as Dishes, Old, Bins in stored
// order, where Old is in the History, so the Board's Done shows Dishes, Bins.
func doneWithAHistoryChoreBetween(s *testServer) (old, bins, dishes chore) {
	s.t.Helper()
	old = s.createChore(map[string]any{"title": "Old"})
	s.move(old.ID, map[string]any{"column": "done"})
	s.Clock.Advance(6 * 24 * time.Hour)
	bins = s.createChore(map[string]any{"title": "Bins"})
	s.move(bins.ID, map[string]any{"column": "done"})
	s.moveTo(old.ID, "done", 0) // Old above Bins
	s.Clock.Advance(24 * time.Hour)
	// Old is in the History now; Bins is not.
	dishes = s.createChore(map[string]any{"title": "Dishes"})
	s.move(dishes.ID, map[string]any{"column": "done"})
	if got, want := s.board().titles("done"), "[Dishes Bins]"; fmt.Sprint(got) != want {
		s.t.Fatalf("setup: Done = %v, want %v", got, want)
	}
	if got, want := s.history().titles(), "[Old]"; fmt.Sprint(got) != want {
		s.t.Fatalf("setup: History = %v, want %v", got, want)
	}
	return old, bins, dishes
}

func TestReorderInDoneCountsOnlyTheChoresOnTheBoard(t *testing.T) {
	s := newTestServer(t)
	_, bins, dishes := doneWithAHistoryChoreBetween(s)

	s.moveTo(dishes.ID, "done", 1) // below Bins, the last Chore on the Board

	if got, want := s.board().titles("done"), "[Bins Dishes]"; fmt.Sprint(got) != want {
		t.Fatalf("after dragging Dishes down: Done = %v, want %v", got, want)
	}

	s.moveTo(dishes.ID, "done", 0)
	if got, want := s.board().titles("done"), "[Dishes Bins]"; fmt.Sprint(got) != want {
		t.Errorf("after dragging Dishes back up: Done = %v, want %v", got, want)
	}
	s.moveTo(bins.ID, "done", 0)
	if got, want := s.board().titles("done"), "[Bins Dishes]"; fmt.Sprint(got) != want {
		t.Errorf("after dragging Bins up: Done = %v, want %v", got, want)
	}
	if got, want := s.history().titles(), "[Old]"; fmt.Sprint(got) != want {
		t.Errorf("History = %v, want %v", got, want)
	}
}

func TestChoreDroppedIntoDoneLandsAtItsBoardIndex(t *testing.T) {
	s := newTestServer(t)
	doneWithAHistoryChoreBetween(s)
	laundry := s.createChore(map[string]any{"title": "Laundry"})

	s.moveTo(laundry.ID, "done", 1)

	if got, want := s.board().titles("done"), "[Dishes Laundry Bins]"; fmt.Sprint(got) != want {
		t.Errorf("Done = %v, want %v", got, want)
	}
}

func TestDropPositionInDoneIsCheckedAgainstTheBoard(t *testing.T) {
	s := newTestServer(t)
	_, _, dishes := doneWithAHistoryChoreBetween(s)
	laundry := s.createChore(map[string]any{"title": "Laundry"})

	for name, c := range map[string]struct {
		id       int64
		position int
	}{
		"reorder past the end": {dishes.ID, 2},  // only Bins besides Dishes
		"move in past the end": {laundry.ID, 3}, // Dishes and Bins, so 0..2
	} {
		res := s.do(http.MethodPost, fmt.Sprintf("/api/chores/%d/move", c.id), map[string]any{"column": "done", "position": c.position})
		if res.Status != http.StatusBadRequest {
			t.Errorf("%s: status = %d, want 400; body %s", name, res.Status, res.Body)
		}
	}
	if got, want := s.board().titles("done"), "[Dishes Bins]"; fmt.Sprint(got) != want {
		t.Errorf("Done = %v, want unchanged %v", got, want)
	}
	if got, want := s.board().titles("todo"), "[Laundry]"; fmt.Sprint(got) != want {
		t.Errorf("To do = %v, want unchanged %v", got, want)
	}
}

func TestReorderingWithinDoneKeepsMovedIntoDoneAt(t *testing.T) {
	s := newTestServer(t)
	_, bins, dishes := doneWithAHistoryChoreBetween(s)
	s.Clock.Advance(time.Hour)

	moved := s.moveTo(dishes.ID, "done", 1)

	if moved.MovedIntoDoneAt != "2026-03-17T16:00:00Z" {
		t.Errorf("Dishes movedIntoDoneAt = %q, want 2026-03-17T16:00:00Z", moved.MovedIntoDoneAt)
	}
	if got := s.board().chore(t, bins.ID).MovedIntoDoneAt; got != "2026-03-16T16:00:00Z" {
		t.Errorf("Bins movedIntoDoneAt = %q, want unchanged 2026-03-16T16:00:00Z", got)
	}
}

// TestOrderHoldsUpThroughManyReorders drags Chores around each column many
// times and checks after every drag that the Board shows exactly the expected
// order: no Chore lost, none repeated.
func TestOrderHoldsUpThroughManyReorders(t *testing.T) {
	s := newTestServer(t)
	doneWithAHistoryChoreBetween(s)
	ids := map[string]int64{}
	want := map[string][]string{"todo": nil, "doing": nil, "done": {"Dishes", "Bins"}}
	for _, ch := range s.board().Columns {
		for _, c := range ch.Chores {
			ids[c.Title] = c.ID
		}
	}
	for i, title := range []string{"Hoover", "Dusting", "Laundry", "Windows", "Plants"} {
		ids[title] = s.createChore(map[string]any{"title": title}).ID
		want["todo"] = append([]string{title}, want["todo"]...)
		if i%2 == 0 {
			s.moveTo(ids[title], "doing", 0)
			want["todo"] = want["todo"][1:]
			want["doing"] = append([]string{title}, want["doing"]...)
		}
	}

	// A fixed walk of drags (column chosen by step, Chore and index by a
	// simple sequence) so a failure is reproducible.
	columns := []string{"todo", "doing", "done"}
	for step := range 60 {
		column := columns[step%3]
		list := want[column]
		k := step / 3
		from := (k*7 + 1) % len(list)
		to := (k*3 + 2) % len(list) // index in the list without the Chore
		title := list[from]

		s.moveTo(ids[title], column, to)

		rest := append(append([]string{}, list[:from]...), list[from+1:]...)
		want[column] = append(append(append([]string{}, rest[:to]...), title), rest[to:]...)
		b := s.board()
		for _, c := range columns {
			if got := b.titles(c); fmt.Sprint(got) != fmt.Sprint(want[c]) {
				t.Fatalf("step %d (%s to %s index %d): %s = %v, want %v", step, title, column, to, c, got, want[c])
			}
		}
	}
	if got, want := s.history().titles(), "[Old]"; fmt.Sprint(got) != want {
		t.Errorf("History = %v, want %v", got, want)
	}
}
