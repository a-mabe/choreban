package server_test

import (
	"fmt"
	"net/http"
	"slices"
	"testing"
)

func (s *testServer) deleteChore(id int64) response {
	s.t.Helper()
	return s.do(http.MethodDelete, fmt.Sprintf("/api/chores/%d", id), nil)
}

func TestDeletedChoreLeavesTheBoard(t *testing.T) {
	s := newTestServer(t)
	s.createChore(map[string]any{"title": "Mop the floor"})
	bins := s.createChore(map[string]any{"title": "Take out the bins"})
	s.createChore(map[string]any{"title": "Water the plants"})

	res := s.deleteChore(bins.ID)

	if res.Status != http.StatusNoContent {
		t.Fatalf("status = %d, want 204; body %s", res.Status, res.Body)
	}
	if got, want := s.board().titles("todo"), []string{"Water the plants", "Mop the floor"}; !slices.Equal(got, want) {
		t.Errorf("To do = %q, want %q", got, want)
	}
}

func TestDeletingAnUnknownChoreIsNotFound(t *testing.T) {
	s := newTestServer(t)
	gone := s.createChore(map[string]any{"title": "Descale the kettle"})
	s.deleteChore(gone.ID)

	for _, path := range []string{fmt.Sprintf("/api/chores/%d", gone.ID), "/api/chores/9999", "/api/chores/kettle"} {
		res := s.do(http.MethodDelete, path, nil)
		if res.Status != http.StatusNotFound {
			t.Errorf("DELETE %s: status = %d, want 404", path, res.Status)
		}
		assertMatchesFixture(t, res, "error.json")
	}
}

func TestDeletingAChoreLeavesTheOthersAlone(t *testing.T) {
	s := newTestServer(t)
	s.createChore(map[string]any{"title": "Mop the floor"})
	gone := s.createChore(map[string]any{"title": "Take out the bins"})

	s.deleteChore(gone.ID)
	s.createChore(map[string]any{"title": "Water the plants"})

	if got, want := s.board().titles("todo"), []string{"Water the plants", "Mop the floor"}; !slices.Equal(got, want) {
		t.Errorf("To do = %q, want %q", got, want)
	}
}
