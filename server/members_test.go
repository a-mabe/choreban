package server_test

import (
	"fmt"
	"net/http"
	"testing"
)

type member struct {
	ID   int64  `json:"id"`
	Name string `json:"name"`
}

type membersBody struct {
	Members []member `json:"members"`
}

func TestNewHouseholdHasNoMembers(t *testing.T) {
	s := newTestServer(t)

	res := s.get("/api/members")

	if res.Status != http.StatusOK {
		t.Fatalf("status = %d, want 200; body %q", res.Status, res.Body)
	}
	body := decode[membersBody](t, res)
	if body.Members == nil || len(body.Members) != 0 {
		t.Errorf("members = %v, want empty list; body %s", body.Members, res.Body)
	}
}

func TestAddedMembersAreListedInOrderAdded(t *testing.T) {
	s := newTestServer(t)

	res := s.do(http.MethodPost, "/api/members", map[string]any{"name": "Sam"})
	s.do(http.MethodPost, "/api/members", map[string]any{"name": "Alex"})

	if res.Status != http.StatusCreated {
		t.Fatalf("status = %d, want 201; body %q", res.Status, res.Body)
	}
	sam := decode[member](t, res)
	if sam.Name != "Sam" || sam.ID == 0 {
		t.Errorf("created = %+v, want Sam with an id", sam)
	}
	got := decode[membersBody](t, s.get("/api/members")).Members
	if len(got) != 2 || got[0] != sam || got[1].Name != "Alex" {
		t.Errorf("members = %+v, want [Sam Alex]", got)
	}
}

func TestAddedMemberNameIsTrimmed(t *testing.T) {
	s := newTestServer(t)

	res := s.do(http.MethodPost, "/api/members", map[string]any{"name": "  Sam \n"})

	if got := decode[member](t, res).Name; got != "Sam" {
		t.Errorf("name = %q, want %q", got, "Sam")
	}
}

func TestAddingMemberWithEmptyNameIsRejected(t *testing.T) {
	s := newTestServer(t)

	for _, name := range []string{"", "   ", "\t\n"} {
		res := s.do(http.MethodPost, "/api/members", map[string]any{"name": name})

		if res.Status != http.StatusBadRequest {
			t.Errorf("name %q: status = %d, want 400", name, res.Status)
		}
		if decode[errorBody](t, res).Error == "" {
			t.Errorf("name %q: error message is empty", name)
		}
	}
	if got := decode[membersBody](t, s.get("/api/members")).Members; len(got) != 0 {
		t.Errorf("members = %+v, want none added", got)
	}
}

func TestRenamingMemberChangesTheirName(t *testing.T) {
	s := newTestServer(t)
	sam := decode[member](t, s.do(http.MethodPost, "/api/members", map[string]any{"name": "Sam"}))

	res := s.do(http.MethodPatch, fmt.Sprintf("/api/members/%d", sam.ID), map[string]any{"name": " Samantha "})

	if res.Status != http.StatusOK {
		t.Fatalf("status = %d, want 200; body %q", res.Status, res.Body)
	}
	want := member{ID: sam.ID, Name: "Samantha"}
	if got := decode[member](t, res); got != want {
		t.Errorf("renamed = %+v, want %+v", got, want)
	}
	if got := decode[membersBody](t, s.get("/api/members")).Members; len(got) != 1 || got[0] != want {
		t.Errorf("members = %+v, want [%+v]", got, want)
	}
}

func TestRenamingMemberToEmptyNameIsRejected(t *testing.T) {
	s := newTestServer(t)
	sam := decode[member](t, s.do(http.MethodPost, "/api/members", map[string]any{"name": "Sam"}))

	res := s.do(http.MethodPatch, fmt.Sprintf("/api/members/%d", sam.ID), map[string]any{"name": "  "})

	if res.Status != http.StatusBadRequest {
		t.Fatalf("status = %d, want 400; body %q", res.Status, res.Body)
	}
	if decode[errorBody](t, res).Error == "" {
		t.Error("error message is empty")
	}
	if got := decode[membersBody](t, s.get("/api/members")).Members; len(got) != 1 || got[0] != sam {
		t.Errorf("members = %+v, want [%+v] unchanged", got, sam)
	}
}

func TestRenamingUnknownMemberReturns404(t *testing.T) {
	s := newTestServer(t)

	for _, path := range []string{"/api/members/999", "/api/members/abc"} {
		res := s.do(http.MethodPatch, path, map[string]any{"name": "Sam"})

		if res.Status != http.StatusNotFound {
			t.Errorf("PATCH %s: status = %d, want 404", path, res.Status)
		}
		if decode[errorBody](t, res).Error == "" {
			t.Errorf("PATCH %s: error message is empty", path)
		}
	}
}

func TestMembersSurviveARestart(t *testing.T) {
	s := newTestServer(t)
	sam := decode[member](t, s.do(http.MethodPost, "/api/members", map[string]any{"name": "Sam"}))

	s.restart()

	if got := decode[membersBody](t, s.get("/api/members")).Members; len(got) != 1 || got[0] != sam {
		t.Errorf("members after restart = %+v, want [%+v]", got, sam)
	}
}

func TestMembersResponsesMatchFixtures(t *testing.T) {
	s := newTestServer(t)
	added := s.do(http.MethodPost, "/api/members", map[string]any{"name": "Sam"})
	sam := decode[member](t, added)

	assertMatchesFixture(t, added, "member.json")
	assertMatchesFixture(t, s.do(http.MethodPatch, fmt.Sprintf("/api/members/%d", sam.ID), map[string]any{"name": "Samantha"}), "member.json")
	assertMatchesFixture(t, s.get("/api/members"), "members.json")
	assertMatchesFixture(t, s.do(http.MethodPost, "/api/members", map[string]any{"name": ""}), "error.json")
}
