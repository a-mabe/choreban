package server

import (
	"net/http"
	"time"
)

// historyAge is how long a Chore stays in Done, counted from its latest
// move into Done, before it leaves the Board and is in the History.
const historyAge = 7 * 24 * time.Hour

// inHistory is the one rule for the History, as a SQL condition on the
// chores table: the Chore is in Done and moved into Done at least historyAge
// ago. History is derived, never stored. The condition has one parameter;
// bind s.historyCutoff() to it. For example:
//
//	SELECT ... FROM chores WHERE `+inHistory+`            -- History Chores
//	SELECT ... FROM chores WHERE NOT `+inHistory+`        -- Board Chores
//	SELECT `+inHistory+` FROM chores WHERE id = ?          -- is this one?
//
// moved_into_done_at is stored as RFC 3339 UTC with whole seconds, so the
// strings compare in time order.
const inHistory = `("column" = 'done' AND moved_into_done_at <= ?)`

// historyCutoff is the parameter for inHistory: Chores that moved into Done
// at or before this time are in the History now, by the server clock.
func (s *Server) historyCutoff() string {
	return s.clock.Now().UTC().Add(-historyAge).Format(time.RFC3339)
}

type historyResponse struct {
	Chores []choreResponse `json:"chores"`
}

// handleHistory lists the History Chores, newest moved-into-Done-at first.
func (s *Server) handleHistory(w http.ResponseWriter, r *http.Request) {
	h := historyResponse{Chores: []choreResponse{}}
	rows, err := s.db.Query(`SELECT `+choreColumns+` FROM chores WHERE `+inHistory+` ORDER BY moved_into_done_at DESC, id DESC`, s.historyCutoff())
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not load the History")
		return
	}
	defer rows.Close()
	today := s.today()
	for rows.Next() {
		c, err := scanChore(rows)
		if err != nil {
			writeError(w, http.StatusInternalServerError, "could not load the History")
			return
		}
		c.markOverdue(today)
		h.Chores = append(h.Chores, c)
	}
	if err := rows.Err(); err != nil {
		writeError(w, http.StatusInternalServerError, "could not load the History")
		return
	}
	writeJSON(w, http.StatusOK, h)
}
