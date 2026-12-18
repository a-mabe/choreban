package server

import (
	"database/sql"
	"errors"
	"net/http"
	"strconv"
)

// handleRestoreChore puts a History Chore back at the top of To do and
// clears its moved-into-Done-at, in one transaction.
func (s *Server) handleRestoreChore(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		writeError(w, http.StatusNotFound, "There's no such Chore.")
		return
	}

	tx, err := s.db.Begin()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not restore the Chore")
		return
	}
	defer tx.Rollback()

	var position int
	var historyChore sql.NullBool
	err = tx.QueryRow(`SELECT position, `+inHistory+` FROM chores WHERE id = ?`, s.historyCutoff(), id).
		Scan(&position, &historyChore)
	if errors.Is(err, sql.ErrNoRows) {
		writeError(w, http.StatusNotFound, "There's no such Chore.")
		return
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not restore the Chore")
		return
	}
	if !historyChore.Bool {
		writeError(w, http.StatusConflict, "That Chore isn't in the History, so there's nothing to restore.")
		return
	}
	// Take it out of Done's stored order (History Chores keep a place there)
	// and put it at the top of To do.
	err = closeGapAt(tx, "done", position)
	if err == nil {
		err = makeRoomAt(tx, "todo", 0)
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not restore the Chore")
		return
	}
	row := tx.QueryRow(`UPDATE chores SET "column" = 'todo', position = 0, moved_into_done_at = NULL WHERE id = ? RETURNING `+choreColumns, id)
	c, err := scanChore(row)
	if err == nil {
		err = tx.Commit()
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not restore the Chore")
		return
	}
	c.markOverdue(s.today())
	writeJSON(w, http.StatusOK, c)
}
