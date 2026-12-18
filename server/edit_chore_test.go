package server_test

import (
	"fmt"
	"net/http"
	"testing"
)

func (s *testServer) editChore(id int64, body any) chore {
	s.t.Helper()
	res := s.do(http.MethodPatch, fmt.Sprintf("/api/chores/%d", id), body)
	if res.Status != http.StatusOK {
		s.t.Fatalf("edit chore: status = %d, want 200; body %s", res.Status, res.Body)
	}
	return decode[chore](s.t, res)
}

func TestEditChoreChangesOnlyTheTitleWhenOnlyTheTitleIsSent(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Take out the bins", "notes": "Blue bin too"})

	edited := s.editChore(c.ID, map[string]any{"title": "  Take out the recycling  "})

	if edited.Title != "Take out the recycling" || edited.Notes != "Blue bin too" {
		t.Errorf("title, notes = %q, %q; want the new title and the old notes", edited.Title, edited.Notes)
	}
	if got := s.board().Columns[0].Chores[0]; got.Title != "Take out the recycling" || got.Notes != "Blue bin too" {
		t.Errorf("Board shows %q, %q", got.Title, got.Notes)
	}
}

func TestEditChoreChangesOnlyTheNotesWhenOnlyTheNotesAreSent(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Water the plants", "notes": "Not the cactus"})

	edited := s.editChore(c.ID, map[string]any{"notes": "Cactus too, once a month"})

	if edited.Title != "Water the plants" || edited.Notes != "Cactus too, once a month" {
		t.Errorf("title, notes = %q, %q; want the old title and the new notes", edited.Title, edited.Notes)
	}
}

func TestEditChoreClearsTheNotesWhenNullIsSent(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Water the plants", "notes": "Not the cactus"})

	edited := s.editChore(c.ID, map[string]any{"notes": nil})

	if edited.Title != "Water the plants" || edited.Notes != "" {
		t.Errorf("title, notes = %q, %q; want the old title and no notes", edited.Title, edited.Notes)
	}
	res := s.get("/api/board")
	assertMatchesFixture(t, res, "board_with_chores.json")
	if got := decode[board](t, res).Columns[0].Chores[0].Notes; got != "" {
		t.Errorf("Board shows notes %q, want none", got)
	}
}

func TestEditChoreRejectsAnEmptyTitle(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Water the plants"})

	for _, title := range []any{"", "   ", nil} {
		res := s.do(http.MethodPatch, fmt.Sprintf("/api/chores/%d", c.ID), map[string]any{"title": title, "notes": "Changed"})

		if res.Status != http.StatusBadRequest {
			t.Errorf("title %#v: status = %d, want 400", title, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
		if got := decode[errorBody](t, res).Error; got != "A Chore needs a title." {
			t.Errorf("title %#v: error = %q", title, got)
		}
	}
	if got := s.board().Columns[0].Chores[0]; got.Title != "Water the plants" || got.Notes != "" {
		t.Errorf("a rejected edit changed the Chore: %q, %q", got.Title, got.Notes)
	}
}

func TestEditChoreReturns404ForAnUnknownChore(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Water the plants"})

	for _, path := range []string{fmt.Sprintf("/api/chores/%d", c.ID+100), "/api/chores/plants"} {
		res := s.do(http.MethodPatch, path, map[string]any{"title": "Mow the lawn"})

		if res.Status != http.StatusNotFound {
			t.Errorf("%s: status = %d, want 404", path, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
	}
}

func TestEditChoreRejectsABodyThatIsNotAJSONObject(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Water the plants"})

	for _, body := range []any{[]string{"title"}, "title", nil} {
		res := s.do(http.MethodPatch, fmt.Sprintf("/api/chores/%d", c.ID), body)

		if res.Status != http.StatusBadRequest {
			t.Errorf("body %#v: status = %d, want 400", body, res.Status)
		}
	}
}

func TestEditChoreWithNoFieldsLeavesItAsItIs(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Water the plants", "notes": "Not the cactus"})

	edited := s.editChore(c.ID, map[string]any{})

	if edited != c {
		t.Errorf("edited = %+v, want %+v", edited, c)
	}
}

func TestEditsToDifferentFieldsBothTakeEffect(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Water the plants", "notes": "Not the cactus"})

	// Two Members opened the same Chore; one changed the title, the other the notes.
	s.editChore(c.ID, map[string]any{"title": "Water the house plants"})
	s.editChore(c.ID, map[string]any{"notes": "Cactus too"})

	got := s.board().Columns[0].Chores[0]
	if got.Title != "Water the house plants" || got.Notes != "Cactus too" {
		t.Errorf("title, notes = %q, %q; want both edits", got.Title, got.Notes)
	}
}

func TestTheLastEditToTheSameFieldWins(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Water the plants"})

	s.editChore(c.ID, map[string]any{"title": "Water the house plants"})
	s.editChore(c.ID, map[string]any{"title": "Water the garden"})

	if got := s.board().titles("todo"); len(got) != 1 || got[0] != "Water the garden" {
		t.Errorf("To do = %q, want [Water the garden]", got)
	}
}

func TestEditChoreResponseMatchesTheChoreFixture(t *testing.T) {
	s := newTestServer(t)
	c := s.createChore(map[string]any{"title": "Take out the bins"})

	res := s.do(http.MethodPatch, fmt.Sprintf("/api/chores/%d", c.ID), map[string]any{"notes": "Blue bin goes out on Tuesdays."})

	assertMatchesFixture(t, res, "chore.json")
}
