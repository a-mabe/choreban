package server_test

import (
	"fmt"
	"net/http"
	"testing"
	"time"
)

func (s *testServer) restore(id int64) response {
	s.t.Helper()
	return s.do(http.MethodPost, fmt.Sprintf("/api/history/%d/restore", id), nil)
}

// finish moves the Chore into Done and lets 7 days pass, so it is in the History.
func (s *testServer) finish(id int64) {
	s.t.Helper()
	s.move(id, map[string]any{"column": "done"})
	s.Clock.Advance(historyAge)
}

func TestRestoredChoreGoesToTheTopOfToDo(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes", "notes": "And the pans"})
	s.finish(dishes.ID)
	s.createChore(map[string]any{"title": "Bins"})

	res := s.restore(dishes.ID)

	if res.Status != http.StatusOK {
		t.Fatalf("status = %d, want 200; body %s", res.Status, res.Body)
	}
	restored := decode[chore](t, res)
	if restored.ID != dishes.ID || restored.Title != "Dishes" || restored.Notes != "And the pans" || restored.Column != "todo" || restored.MovedIntoDoneAt != "" {
		t.Errorf("restored Chore = %+v, want Dishes in todo with no movedIntoDoneAt", restored)
	}
	if got, want := s.board().titles("todo"), []string{"Dishes", "Bins"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("To do = %v, want %v", got, want)
	}
	if got := s.history().titles(); len(got) != 0 {
		t.Errorf("History = %v, want empty", got)
	}
}

func TestRestoringAnUnknownChoreIsNotFound(t *testing.T) {
	s := newTestServer(t)
	gone := s.createChore(map[string]any{"title": "Descale the kettle"})
	s.finish(gone.ID)
	s.deleteChore(gone.ID)

	for _, path := range []string{fmt.Sprintf("/api/history/%d/restore", gone.ID), "/api/history/9999/restore", "/api/history/kettle/restore"} {
		res := s.do(http.MethodPost, path, nil)
		if res.Status != http.StatusNotFound {
			t.Errorf("POST %s: status = %d, want 404", path, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
	}
}

func TestRestoringAChoreNotInTheHistoryIsAConflict(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	bins := s.createChore(map[string]any{"title": "Bins"})
	plants := s.createChore(map[string]any{"title": "Plants"})
	s.move(bins.ID, map[string]any{"column": "doing"})
	s.move(plants.ID, map[string]any{"column": "done"})
	s.Clock.Advance(historyAge - time.Second) // Plants is still on the Board

	for _, c := range []chore{dishes, bins, plants} {
		res := s.restore(c.ID)
		if res.Status != http.StatusConflict {
			t.Errorf("%s: status = %d, want 409", c.Title, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
	}
	b := s.board()
	for col, want := range map[string]string{"todo": "[Dishes]", "doing": "[Bins]", "done": "[Plants]"} {
		if got := b.titles(col); fmt.Sprint(got) != want {
			t.Errorf("%s = %v, want %s", col, got, want)
		}
	}
}

func TestRestoringLeavesTheRestOfDoneAndTheHistoryInOrder(t *testing.T) {
	s := newTestServer(t)
	old := []chore{}
	for _, title := range []string{"Bins", "Dishes", "Plants"} {
		c := s.createChore(map[string]any{"title": title})
		s.move(c.ID, map[string]any{"column": "done"})
		s.Clock.Advance(time.Hour)
		old = append(old, c)
	}
	s.Clock.Advance(historyAge)
	for _, title := range []string{"Mop", "Kettle"} {
		c := s.createChore(map[string]any{"title": title})
		s.move(c.ID, map[string]any{"column": "done"})
	}

	s.restore(old[1].ID) // Dishes
	s.restore(old[2].ID) // Plants
	laundry := s.createChore(map[string]any{"title": "Laundry"})
	s.move(laundry.ID, map[string]any{"column": "done"})

	b := s.board()
	if got, want := b.titles("todo"), []string{"Plants", "Dishes"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("To do = %v, want %v", got, want)
	}
	if got, want := b.titles("done"), []string{"Laundry", "Kettle", "Mop"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("Done = %v, want %v", got, want)
	}
	if got, want := s.history().titles(), []string{"Bins"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("History = %v, want %v", got, want)
	}
}

func TestARestoredChoreStartsItsSevenDaysAgainWhenDone(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.finish(dishes.ID)
	s.restore(dishes.ID)

	moved := s.move(dishes.ID, map[string]any{"column": "done"})
	s.Clock.Advance(historyAge - time.Second)

	if moved.MovedIntoDoneAt != "2026-03-17T16:00:00Z" {
		t.Errorf("movedIntoDoneAt = %q, want the time of the new move", moved.MovedIntoDoneAt)
	}
	if got := s.board().titles("done"); fmt.Sprint(got) != "[Dishes]" {
		t.Errorf("Done = %v, want [Dishes]", got)
	}
}

func TestRestoredChoreMatchesFixture(t *testing.T) {
	s := newTestServer(t)
	bins := s.createChore(map[string]any{"title": "Take out the bins", "notes": "Blue bin goes out on Tuesdays."})
	s.finish(bins.ID)

	assertMatchesFixture(t, s.restore(bins.ID), "chore.json")
}

func TestDropPositionsInDoneStayExactAfterARestore(t *testing.T) {
	s := newTestServer(t)
	dishes := s.createChore(map[string]any{"title": "Dishes"})
	s.finish(dishes.ID) // Dishes is in the History, but keeps a place in Done's order
	bins := s.createChore(map[string]any{"title": "Bins"})
	s.moveTo(bins.ID, "done", 0)
	mop := s.createChore(map[string]any{"title": "Mop"})
	s.moveTo(mop.ID, "done", 1)
	s.restore(dishes.ID)
	plants := s.createChore(map[string]any{"title": "Plants"})

	s.moveTo(plants.ID, "done", 1)

	if got, want := s.board().titles("done"), []string{"Bins", "Plants", "Mop"}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("Done = %v, want %v", got, want)
	}
}

func TestARestoredChoreKeepsItsDueDateAndCanBeOverdue(t *testing.T) {
	s := newTestServer(t)
	bill := s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": "2026-03-12"})
	s.finish(bill.ID)

	restored := decode[chore](t, s.restore(bill.ID))

	if restored.DueDate != "2026-03-12" || !restored.Overdue {
		t.Errorf("restored dueDate %q, overdue %v; want 2026-03-12, Overdue", restored.DueDate, restored.Overdue)
	}
}

func TestARestoredChoreKeepsItsAssignee(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	bins := s.createChore(map[string]any{"title": "Take out the bins", "assigneeId": sam.ID})
	s.finish(bins.ID)

	restored := decode[chore](t, s.restore(bins.ID))

	if restored.Assignee == nil || *restored.Assignee != sam {
		t.Errorf("restored assignee = %+v, want Sam", restored.Assignee)
	}
	if got := s.board().chore(t, bins.ID); got.Assignee == nil || *got.Assignee != sam {
		t.Errorf("Board assignee = %+v, want Sam", got.Assignee)
	}
}
