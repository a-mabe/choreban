package server

import (
	"database/sql"
	"errors"
	"net/http"
	"strconv"
)

// handleDeleteChore deletes a Chore permanently, from the Board or the
// History; it does not go to the History. The rest of its column closes up.
func (s *Server) handleDeleteChore(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		writeError(w, http.StatusNotFound, "There's no such Chore.")
		return
	}
	tx, err := s.db.Begin()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not delete the Chore")
		return
	}
	defer tx.Rollback()

	var column string
	var position int
	err = tx.QueryRow(`DELETE FROM chores WHERE id = ? RETURNING "column", position`, id).Scan(&column, &position)
	if errors.Is(err, sql.ErrNoRows) {
		writeError(w, http.StatusNotFound, "There's no such Chore.")
		return
	}
	if err == nil {
		err = closeGapAt(tx, column, position)
	}
	if err == nil {
		err = tx.Commit()
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not delete the Chore")
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
