package server

import "net/http"

// boardColumns are the Board's three fixed columns, in display order.
var boardColumns = []string{"todo", "doing", "done"}

type boardResponse struct {
	Columns []boardColumn `json:"columns"`
}

type boardColumn struct {
	Column string `json:"column"`
	Chores []any  `json:"chores"` // Chores arrive with the Chore endpoints (ticket #4)
}

func (s *Server) handleBoard(w http.ResponseWriter, r *http.Request) {
	board := boardResponse{Columns: []boardColumn{}}
	for _, c := range boardColumns {
		board.Columns = append(board.Columns, boardColumn{Column: c, Chores: []any{}})
	}
	writeJSON(w, http.StatusOK, board)
}
