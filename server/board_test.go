package server_test

import (
	"net/http"
	"testing"
)

func TestEmptyBoardHasThreeColumnsInOrder(t *testing.T) {
	s := newTestServer(t)

	res := s.get("/api/board")

	if res.Status != http.StatusOK {
		t.Fatalf("status = %d, want 200; body %q", res.Status, res.Body)
	}
	board := decode[struct {
		Columns []struct {
			Column string `json:"column"`
			Chores []any  `json:"chores"`
		} `json:"columns"`
	}](t, res)
	want := []string{"todo", "doing", "done"}
	if len(board.Columns) != len(want) {
		t.Fatalf("got %d columns, want %d: %s", len(board.Columns), len(want), res.Body)
	}
	for i, c := range board.Columns {
		if c.Column != want[i] {
			t.Errorf("column %d = %q, want %q", i, c.Column, want[i])
		}
		if c.Chores == nil || len(c.Chores) != 0 {
			t.Errorf("column %q chores = %v, want empty list", c.Column, c.Chores)
		}
	}
}

func TestEmptyBoardMatchesFixture(t *testing.T) {
	s := newTestServer(t)

	assertMatchesFixture(t, s.get("/api/board"), "board.json")
}
