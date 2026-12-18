package server_test

import (
	"fmt"
	"net/http"
	"testing"
	"time"
)

// historyAge is how long a Chore stays in Done before it is in the History.
const historyAge = 7 * 24 * time.Hour

func TestChoreLeavesTheBoardOnceSevenDaysInDoneHavePassed(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.move(dishes.ID, map[string]any{"column": "done"})

	s.Clock.Advance(historyAge - time.Second)
	if got := s.board().titles("done"); fmt.Sprint(got) != "[Dishes]" {
		t.Errorf("just before 7 days: Done = %v, want [Dishes]", got)
	}

	s.Clock.Advance(time.Second)
	if got := s.board().titles("done"); len(got) != 0 {
		t.Errorf("after 7 days: Done = %v, want empty", got)
	}
}

func TestMovingOutOfDoneAndBackRestartsTheSevenDays(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.move(dishes.ID, map[string]any{"column": "done"})
	s.Clock.Advance(6 * 24 * time.Hour)
	s.move(dishes.ID, map[string]any{"column": "doing"})
	s.move(dishes.ID, map[string]any{"column": "done"})

	s.Clock.Advance(2 * 24 * time.Hour)
	if got := s.board().titles("done"); fmt.Sprint(got) != "[Dishes]" {
		t.Errorf("8 days after the first move, 2 after the latest: Done = %v, want [Dishes]", got)
	}
	if got := s.history().titles(); len(got) != 0 {
		t.Errorf("History = %v, want empty", got)
	}

	s.Clock.Advance(5 * 24 * time.Hour)
	if got := s.board().titles("done"); len(got) != 0 {
		t.Errorf("7 days after the latest move: Done = %v, want empty", got)
	}
}

// history is the History as the API returns it.
type history struct {
	Chores []chore `json:"chores"`
}

func (s *testServer) history() history {
	s.t.Helper()
	res := s.get("/api/history")
	if res.Status != http.StatusOK {
		s.t.Fatalf("get history: status = %d; body %s", res.Status, res.Body)
	}
	return decode[history](s.t, res)
}

func (h history) titles() []string {
	titles := []string{}
	for _, c := range h.Chores {
		titles = append(titles, c.Title)
	}
	return titles
}

func TestHistoryListsChoresNewestFinishedFirst(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes", "notes": "And the pans"})
	bins := s.createChore(map[string]any{"title": "Bins"})
	plants := s.createChore(map[string]any{"title": "Plants"})
	s.move(bins.ID, map[string]any{"column": "done"})
	s.Clock.Advance(time.Hour)
	s.move(dishes.ID, map[string]any{"column": "done"})
	s.Clock.Advance(time.Hour)
	s.move(plants.ID, map[string]any{"column": "done"})
	// Reordering within Done keeps when each Chore moved into Done.
	s.move(bins.ID, map[string]any{"column": "done"})
	s.Clock.Advance(historyAge)

	h := s.history()

	if got, want := h.titles(), []string{"Plants", "Dishes", "Bins"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("History = %v, want %v", got, want)
	}
	if got := s.board().titles("done"); len(got) != 0 {
		t.Errorf("Done = %v, want empty", got)
	}
	d := h.Chores[1]
	if d.ID != dishes.ID || d.Notes != "And the pans" || d.Column != "done" || d.MovedIntoDoneAt != "2026-03-10T17:00:00Z" {
		t.Errorf("Dishes in the History = %+v, want its notes, column done and when it moved into Done", d)
	}
}

func TestHistoryLeavesOutChoresStillOnTheBoard(t *testing.T) {
	s := newTestServer(t)
	s.createChore(map[string]any{"title": "Dishes"})
	bins := s.createChore(map[string]any{"title": "Bins"})
	plants := s.createChore(map[string]any{"title": "Plants"})
	s.move(bins.ID, map[string]any{"column": "doing"})
	s.move(plants.ID, map[string]any{"column": "done"})
	s.Clock.Advance(historyAge - time.Second)

	if got := s.history().titles(); len(got) != 0 {
		t.Errorf("History = %v, want empty", got)
	}
}

func TestMovingAHistoryChoreIsAConflict(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.move(dishes.ID, map[string]any{"column": "done"})
	s.Clock.Advance(historyAge)

	for _, to := range []string{"todo", "doing", "done"} {
		res := s.do(http.MethodPost, fmt.Sprintf("/api/chores/%d/move", dishes.ID), map[string]any{"column": to})

		if res.Status != http.StatusConflict {
			t.Errorf("to %s: status = %d, want 409", to, res.Status)
			continue
		}
		if msg := decode[errorBody](t, res).Error; msg == "" {
			t.Errorf("to %s: error message is empty", to)
		}
	}
	h := s.history()
	if got := h.titles(); fmt.Sprint(got) != "[Dishes]" {
		t.Errorf("History = %v, want the Chore left there", got)
	}
	if len(h.Chores) == 1 && h.Chores[0].MovedIntoDoneAt != "2026-03-10T16:00:00Z" {
		got := h.Chores[0].MovedIntoDoneAt
		t.Errorf("movedIntoDoneAt = %q, want it unchanged", got)
	}
}

func TestDeletedHistoryChoreLeavesTheHistory(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	bins := s.createChore(map[string]any{"title": "Bins"})
	s.move(dishes.ID, map[string]any{"column": "done"})
	s.move(bins.ID, map[string]any{"column": "done"})
	s.Clock.Advance(historyAge)

	if res := s.deleteChore(dishes.ID); res.Status != http.StatusNoContent {
		t.Fatalf("delete: status = %d, want 204; body %s", res.Status, res.Body)
	}

	if got := s.history().titles(); fmt.Sprint(got) != "[Bins]" {
		t.Errorf("History = %v, want [Bins]", got)
	}
}

func TestHistoryMatchesFixture(t *testing.T) {
	s := newTestServer(t)
	hoover := s.createChore(map[string]any{"title": "Hoover the stairs"})
	bins := s.createChore(map[string]any{"title": "Take out the bins", "notes": "Blue bin goes out on Tuesdays.", "dueDate": "2026-03-03", "assigneeId": s.addMember("Sam").ID})
	s.move(hoover.ID, map[string]any{"column": "done"})
	s.move(bins.ID, map[string]any{"column": "done"})
	s.Clock.Advance(historyAge)

	assertMatchesFixture(t, s.get("/api/history"), "history.json")
}

func TestEmptyHistoryMatchesFixture(t *testing.T) {
	s := newTestServer(t)

	assertMatchesFixture(t, s.get("/api/history"), "history_empty.json")
}
