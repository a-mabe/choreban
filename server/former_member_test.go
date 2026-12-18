package server_test

import (
	"fmt"
	"net/http"
	"testing"
)

func (s *testServer) removeMember(id int64) response {
	s.t.Helper()
	return s.do(http.MethodDelete, fmt.Sprintf("/api/members/%d", id), nil)
}

func TestRemovedMemberIsNoLongerListed(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	alex := s.addMember("Alex")

	res := s.removeMember(sam.ID)

	if res.Status != http.StatusNoContent {
		t.Fatalf("status = %d, want 204; body %s", res.Status, res.Body)
	}
	if got := decode[membersBody](t, s.get("/api/members")).Members; len(got) != 1 || got[0] != alex {
		t.Errorf("members = %+v, want [%+v]", got, alex)
	}
}

func TestRemovingAnUnknownOrFormerMemberIsNotFound(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	s.removeMember(sam.ID)

	for _, path := range []string{fmt.Sprintf("/api/members/%d", sam.ID), "/api/members/999", "/api/members/abc"} {
		res := s.do(http.MethodDelete, path, nil)
		if res.Status != http.StatusNotFound {
			t.Errorf("DELETE %s: status = %d, want 404", path, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
	}
}

func TestRemovingAMemberUnassignsToDoAndDoingButNotDoneOrHistory(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	alex := s.addMember("Alex")
	old := s.createChore(map[string]any{"title": "Descale the kettle", "assigneeId": sam.ID})
	s.finish(old.ID)
	done := s.createChore(map[string]any{"title": "Mop the floor", "assigneeId": sam.ID})
	s.move(done.ID, map[string]any{"column": "done"})
	doing := s.createChore(map[string]any{"title": "Water the plants", "assigneeId": sam.ID})
	s.move(doing.ID, map[string]any{"column": "doing"})
	todo := s.createChore(map[string]any{"title": "Take out the bins", "assigneeId": sam.ID})
	alexs := s.createChore(map[string]any{"title": "Dishes", "assigneeId": alex.ID})

	s.removeMember(sam.ID)

	b := s.board()
	for _, id := range []int64{todo.ID, doing.ID} {
		if got := b.chore(t, id).Assignee; got != nil {
			t.Errorf("Chore %d assignee = %+v, want none", id, got)
		}
	}
	if got := b.chore(t, alexs.ID).Assignee; got == nil || *got != alex {
		t.Errorf("Alex's Chore assignee = %+v, want Alex", got)
	}
	if got := b.chore(t, done.ID).Assignee; got == nil || *got != sam {
		t.Errorf("Done Chore assignee = %+v, want Sam by name", got)
	}
	h := s.history()
	if len(h.Chores) != 1 || h.Chores[0].Assignee == nil || *h.Chores[0].Assignee != sam {
		t.Errorf("History = %+v, want the kettle still assigned to Sam", h.Chores)
	}
}

func TestAssigningAFormerMemberIsRejected(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	s.removeMember(sam.ID)
	c := s.createChore(map[string]any{"title": "Take out the bins"})

	created := s.do(http.MethodPost, "/api/chores", map[string]any{"title": "Dishes", "assigneeId": sam.ID})
	edited := s.do(http.MethodPatch, fmt.Sprintf("/api/chores/%d", c.ID), map[string]any{"assigneeId": sam.ID})

	for name, res := range map[string]response{"create": created, "edit": edited} {
		if res.Status != http.StatusBadRequest {
			t.Errorf("%s: status = %d, want 400", name, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
	}
	if got := s.board().titles("todo"); len(got) != 1 {
		t.Errorf("To do = %v, want only the bins", got)
	}
	if got := s.board().chore(t, c.ID).Assignee; got != nil {
		t.Errorf("bins assignee = %+v, want none", got)
	}
}

func TestRestoringAFormerMembersChoreClearsTheAssignee(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	c := s.createChore(map[string]any{"title": "Descale the kettle", "assigneeId": sam.ID})
	s.finish(c.ID)
	s.removeMember(sam.ID)

	res := s.restore(c.ID)

	if res.Status != http.StatusOK {
		t.Fatalf("status = %d, want 200; body %s", res.Status, res.Body)
	}
	if got := decode[chore](t, res).Assignee; got != nil {
		t.Errorf("restored assignee = %+v, want none", got)
	}
	if got := s.board().chore(t, c.ID).Assignee; got != nil {
		t.Errorf("Board assignee = %+v, want none", got)
	}
}

func TestRenamingAFormerMemberIsNotFound(t *testing.T) {
	s := newTestServer(t)
	sam := s.addMember("Sam")
	c := s.createChore(map[string]any{"title": "Mop the floor", "assigneeId": sam.ID})
	s.move(c.ID, map[string]any{"column": "done"})
	s.removeMember(sam.ID)

	res := s.do(http.MethodPatch, fmt.Sprintf("/api/members/%d", sam.ID), map[string]any{"name": "Samantha"})

	if res.Status != http.StatusNotFound {
		t.Errorf("status = %d, want 404", res.Status)
	}
	assertMatchesFixture(t, res, "error.json")
	if got := s.board().chore(t, c.ID).Assignee; got == nil || got.Name != "Sam" {
		t.Errorf("Done Chore assignee = %+v, want Sam unchanged", got)
	}
}
