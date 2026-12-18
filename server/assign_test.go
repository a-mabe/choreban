package server_test

import (
	"fmt"
	"net/http"
	"testing"
)

func (s *testServer) addMember(name string) member {
	s.t.Helper()
	res := s.do(http.MethodPost, "/api/members", map[string]any{"name": name})
	if res.Status != http.StatusCreated {
		s.t.Fatalf("add member: status = %d, want 201; body %s", res.Status, res.Body)
	}
	return decode[member](s.t, res)
}

func TestCreatingAChoreWithAnAssigneeShowsThemOnTheBoard(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")

	c := s.createChore(map[string]any{"title": "Take out the bins", "assigneeId": sam.ID})

	want := member{ID: sam.ID, Name: "Sam"}
	if c.Assignee == nil || *c.Assignee != want {
		t.Errorf("created assignee = %+v, want %+v", c.Assignee, want)
	}
	if got := s.board().chore(t, c.ID).Assignee; got == nil || *got != want {
		t.Errorf("Board assignee = %+v, want %+v", got, want)
	}
}

func TestChoreWithAndWithoutAnAssigneeMatchFixtures(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")

	assertMatchesFixture(t, s.do(http.MethodPost, "/api/chores", map[string]any{"title": "Bins", "assigneeId": sam.ID}), "chore_with_assignee.json")
	assertMatchesFixture(t, s.do(http.MethodPost, "/api/chores", map[string]any{"title": "Plants", "assigneeId": nil}), "chore.json")
}

func TestCreatingAChoreWithAnUnknownAssigneeIsRejectedAndNotSaved(t *testing.T) {
	s := newTestServer(t)
	s.addMember("Sam")

	res := s.do(http.MethodPost, "/api/chores", map[string]any{"title": "Take out the bins", "assigneeId": 99})

	if res.Status != http.StatusBadRequest {
		t.Errorf("status = %d, want 400", res.Status)
	}
	assertMatchesFixture(t, res, "error.json")
	if got := s.board().titles("todo"); len(got) != 0 {
		t.Errorf("To do = %v, want nothing saved", got)
	}
}

func TestEditingAChoreAssignsChangesAndClearsTheAssignee(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	alex := s.addMember("Alex")
	c := s.createChore(map[string]any{"title": "Take out the bins", "notes": "Blue bin"})

	assigned := s.editChore(c.ID, map[string]any{"assigneeId": sam.ID})
	if assigned.Assignee == nil || *assigned.Assignee != sam {
		t.Errorf("after assigning: assignee = %+v, want Sam", assigned.Assignee)
	}

	changed := s.editChore(c.ID, map[string]any{"assigneeId": alex.ID})
	if changed.Assignee == nil || *changed.Assignee != alex {
		t.Errorf("after changing: assignee = %+v, want Alex", changed.Assignee)
	}

	cleared := s.editChore(c.ID, map[string]any{"assigneeId": nil})
	if cleared.Assignee != nil {
		t.Errorf("after clearing: assignee = %+v, want none", cleared.Assignee)
	}
	if got := s.board().chore(t, c.ID); got.Assignee != nil || got.Title != "Take out the bins" || got.Notes != "Blue bin" {
		t.Errorf("Board shows %+v, want no Assignee and the rest unchanged", got)
	}
}

func TestEditingOtherFieldsKeepsTheAssignee(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	c := s.createChore(map[string]any{"title": "Take out the bins", "assigneeId": sam.ID})

	edited := s.editChore(c.ID, map[string]any{"title": "Take out the recycling"})

	if edited.Assignee == nil || *edited.Assignee != sam {
		t.Errorf("assignee = %+v, want Sam kept", edited.Assignee)
	}
}

func TestAssigningAnUnknownMemberInAnEditIsRejectedAndChangesNothing(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	c := s.createChore(map[string]any{"title": "Take out the bins", "assigneeId": sam.ID})

	for _, id := range []any{99, "Sam", 1.5} {
		res := s.do(http.MethodPatch, fmt.Sprintf("/api/chores/%d", c.ID), map[string]any{"assigneeId": id, "title": "Changed"})

		if res.Status != http.StatusBadRequest {
			t.Errorf("assigneeId %#v: status = %d, want 400", id, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
	}
	if got := s.board().chore(t, c.ID); got.Assignee == nil || *got.Assignee != sam || got.Title != "Take out the bins" {
		t.Errorf("a rejected edit changed the Chore: %+v", got)
	}
}

func TestRenamingAMemberChangesTheNameOnEveryChoreAssignedToThem(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	alex := s.addMember("Alex")
	bins := s.createChore(map[string]any{"title": "Take out the bins", "assigneeId": sam.ID})
	hoover := s.createChore(map[string]any{"title": "Hoover the stairs", "assigneeId": sam.ID})
	s.move(hoover.ID, map[string]any{"column": "done"})
	plants := s.createChore(map[string]any{"title": "Water the plants", "assigneeId": alex.ID})

	s.do(http.MethodPatch, fmt.Sprintf("/api/members/%d", sam.ID), map[string]any{"name": "Samantha"})

	b := s.board()
	for _, id := range []int64{bins.ID, hoover.ID} {
		if got := b.chore(t, id).Assignee; got == nil || got.Name != "Samantha" {
			t.Errorf("chore %d: assignee = %+v, want Samantha", id, got)
		}
	}
	if got := b.chore(t, plants.ID).Assignee; got == nil || got.Name != "Alex" {
		t.Errorf("Alex's Chore: assignee = %+v, want Alex unchanged", got)
	}
}

func TestMovingAChoreKeepsItsAssignee(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	c := s.createChore(map[string]any{"title": "Take out the bins", "assigneeId": sam.ID})

	for _, column := range []string{"doing", "done", "todo", "done", "doing"} {
		moved := s.move(c.ID, map[string]any{"column": column})

		if moved.Assignee == nil || *moved.Assignee != sam {
			t.Errorf("move to %s: assignee = %+v, want Sam", column, moved.Assignee)
		}
		if got := s.board().chore(t, c.ID).Assignee; got == nil || *got != sam {
			t.Errorf("after move to %s: Board assignee = %+v, want Sam", column, got)
		}
	}
}
