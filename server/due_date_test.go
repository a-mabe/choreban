package server_test

import (
	"fmt"
	"net/http"
	"testing"
	"time"
)

func TestCreateChoreWithADueDate(t *testing.T) {
	s := newTestServer(t)

	c := s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": "2026-03-14"})

	if c.DueDate != "2026-03-14" {
		t.Errorf("dueDate = %q, want 2026-03-14", c.DueDate)
	}
	if got := s.board().Columns[0].Chores[0]; got.DueDate != "2026-03-14" || got.Overdue {
		t.Errorf("Board shows dueDate %q, overdue %v; want 2026-03-14, not Overdue", got.DueDate, got.Overdue)
	}
}

func TestAChoreIsNotOverdueOnItsDueDate(t *testing.T) {
	s := newTestServer(t) // 2026-03-10 12:00 in New York
	s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": "2026-03-10"})

	if got := s.board().Columns[0].Chores[0]; got.Overdue {
		t.Errorf("Overdue on its Due date, want not Overdue")
	}
}

func TestAChoreIsOverdueTheDayAfterItsDueDate(t *testing.T) {
	s := newTestServer(t)
	s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": "2026-03-09"})

	res := s.get("/api/board")

	if got := decode[board](t, res).Columns[0].Chores[0]; !got.Overdue {
		t.Errorf("not Overdue the day after its Due date, want Overdue")
	}
}

func TestOverdueStartsAtMidnightInTheHouseholdTimezone(t *testing.T) {
	s := newTestServer(t)
	s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": "2026-03-10"})

	// 23:59 on the Due date in New York, but already the next day in UTC.
	s.Clock.Set(time.Date(2026, 3, 11, 3, 59, 0, 0, time.UTC))
	if got := s.board().Columns[0].Chores[0]; got.Overdue {
		t.Errorf("at 23:59 on the Due date in the Household timezone: Overdue, want not Overdue")
	}

	// Midnight in New York.
	s.Clock.Set(time.Date(2026, 3, 11, 4, 0, 0, 0, time.UTC))
	if got := s.board().Columns[0].Chores[0]; !got.Overdue {
		t.Errorf("at midnight after the Due date in the Household timezone: not Overdue, want Overdue")
	}
}

func TestChoresInDoneAreNeverOverdue(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": "2026-03-01"})

	moved := s.move(c.ID, map[string]any{"column": "done"})

	if moved.Overdue {
		t.Errorf("move response: Overdue in Done")
	}
	if got := s.board().Columns[2].Chores[0]; got.Overdue {
		t.Errorf("Board: Overdue in Done")
	}
}

func TestAChoreInDoingCanBeOverdue(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": "2026-03-01"})

	res := s.do(http.MethodPost, fmt.Sprintf("/api/chores/%d/move", c.ID), map[string]any{"column": "doing"})

	assertMatchesFixture(t, res, "chore_overdue.json")
	if got := decode[chore](t, res); !got.Overdue {
		t.Errorf("move response: not Overdue in Doing")
	}
	if got := s.board().Columns[1].Chores[0]; !got.Overdue {
		t.Errorf("Board: not Overdue in Doing")
	}
}

func TestCreateResponseSaysWhetherTheChoreIsOverdue(t *testing.T) {
	s := newTestServer(t)

	c := s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": "2026-03-09"})

	if !c.Overdue {
		t.Errorf("created with a past Due date: not Overdue")
	}
}

func TestEditChoreSetsChangesAndClearsTheDueDate(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Pay the electric bill", "notes": "Online"})

	set := s.editChore(c.ID, map[string]any{"dueDate": "2026-03-09"})
	if set.DueDate != "2026-03-09" || !set.Overdue || set.Notes != "Online" {
		t.Errorf("after setting: dueDate %q, overdue %v, notes %q", set.DueDate, set.Overdue, set.Notes)
	}

	changed := s.editChore(c.ID, map[string]any{"dueDate": "2026-03-20"})
	if changed.DueDate != "2026-03-20" || changed.Overdue {
		t.Errorf("after changing: dueDate %q, overdue %v", changed.DueDate, changed.Overdue)
	}

	untouched := s.editChore(c.ID, map[string]any{"title": "Pay the gas bill"})
	if untouched.DueDate != "2026-03-20" {
		t.Errorf("an edit without dueDate changed it to %q", untouched.DueDate)
	}

	res := s.do(http.MethodPatch, fmt.Sprintf("/api/chores/%d", c.ID), map[string]any{"dueDate": nil})
	assertMatchesFixture(t, res, "chore.json")
	if cleared := decode[chore](t, res); cleared.DueDate != "" || cleared.Overdue {
		t.Errorf("after clearing: dueDate %q, overdue %v", cleared.DueDate, cleared.Overdue)
	}
	if got := s.board().Columns[0].Chores[0]; got.DueDate != "" {
		t.Errorf("Board shows dueDate %q after clearing", got.DueDate)
	}
}

var malformedDueDates = []any{"2026-3-9", "2026-02-30", "tomorrow", "2026-03-09T00:00:00Z", "", 20260309}

func TestEditChoreRejectsAMalformedDueDate(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": "2026-03-14"})

	for _, due := range malformedDueDates {
		res := s.do(http.MethodPatch, fmt.Sprintf("/api/chores/%d", c.ID), map[string]any{"dueDate": due, "title": "Changed"})

		if res.Status != http.StatusBadRequest {
			t.Errorf("dueDate %#v: status = %d, want 400", due, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
	}
	if got := s.board().Columns[0].Chores[0]; got.DueDate != "2026-03-14" || got.Title != "Pay the electric bill" {
		t.Errorf("a rejected edit changed the Chore: %q, %q", got.Title, got.DueDate)
	}
}

func TestCreateChoreRejectsAMalformedDueDate(t *testing.T) {
	s := newTestServer(t)

	for _, due := range malformedDueDates {
		res := s.do(http.MethodPost, "/api/chores", map[string]any{"title": "Pay the electric bill", "dueDate": due})

		if res.Status != http.StatusBadRequest {
			t.Errorf("dueDate %#v: status = %d, want 400", due, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
	}
	if got := s.board().titles("todo"); len(got) != 0 {
		t.Errorf("rejected Chores were saved: %v", got)
	}
}

func TestCreateChoreWithANullDueDateHasNone(t *testing.T) {
	s := newTestServer(t)

	c := s.createChore(map[string]any{"title": "Pay the electric bill", "dueDate": nil})

	if c.DueDate != "" {
		t.Errorf("dueDate = %q, want none", c.DueDate)
	}
}
