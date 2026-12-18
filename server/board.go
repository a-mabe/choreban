package server

import "net/http"

// column is one of the Board's three fixed columns, as the API and the
// chores table name it.
type column string

const (
	columnTodo  column = "todo"
	columnDoing column = "doing"
	columnDone  column = "done"
)

// boardColumns are the Board's three fixed columns, in display order.
var boardColumns = []column{columnTodo, columnDoing, columnDone}

type boardResponse struct {
	Columns []boardColumn `json:"columns"`
}

type boardColumn struct {
	Column column          `json:"column"`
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
	index := map[column]int{}
	for i, c := range boardColumns {
		board.Columns = append(board.Columns, boardColumn{Column: c, Chores: []choreResponse{}})
		index[c] = i
	}
	rows, err := s.db.Query(`SELECT `+choreColumns+` FROM chores WHERE NOT `+inHistory+` ORDER BY position`, s.historyCutoff())
	if err != nil {
		return board, err
	}
	defer rows.Close()
	for rows.Next() {
		c, err := s.scanChore(rows)
		if err != nil {
			return board, err
		}
		col := &board.Columns[index[c.Column]]
		col.Chores = append(col.Chores, c)
	}
	return board, rows.Err()
}
