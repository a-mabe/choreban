package server

import "net/http"

// boardColumns are the Board's three fixed columns, in display order.
var boardColumns = []string{"todo", "doing", "done"}

type boardResponse struct {
	Columns []boardColumn `json:"columns"`
}

type boardColumn struct {
	Column string          `json:"column"`
	Chores []choreResponse `json:"chores"`
}

func (s *Server) handleBoard(w http.ResponseWriter, r *http.Request) {
	board, err := s.loadBoard()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not load the Board")
		return
	}
	writeJSON(w, http.StatusOK, board)
}

// loadBoard reads every Chore on the Board, column by column, in each
// column's shared order. History Chores are left out.
func (s *Server) loadBoard() (boardResponse, error) {
	board := boardResponse{Columns: []boardColumn{}}
	index := map[string]int{}
	for i, c := range boardColumns {
		board.Columns = append(board.Columns, boardColumn{Column: c, Chores: []choreResponse{}})
		index[c] = i
	}
	rows, err := s.db.Query(`SELECT `+choreColumns+` FROM chores WHERE NOT `+inHistory+` ORDER BY position`, s.historyCutoff())
	if err != nil {
		return board, err
	}
	defer rows.Close()
	today := s.today()
	for rows.Next() {
		c, err := scanChore(rows)
		if err != nil {
			return board, err
		}
		c.markOverdue(today)
		col := &board.Columns[index[c.Column]]
		col.Chores = append(col.Chores, c)
	}
	return board, rows.Err()
}
