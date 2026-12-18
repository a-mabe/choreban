package server

import (
	"database/sql"
	"errors"
	"net/http"
	"strconv"
)

// handleRemoveMember makes a Member a Former Member. The record stays, so
// their name still shows on Chores in Done and in the History. Their To do
// and Doing Chores become unassigned in the same transaction.
func (s *Server) handleRemoveMember(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		writeError(w, http.StatusNotFound, errNoSuchMember)
		return
	}
	tx, err := s.db.Begin()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not remove the Member")
		return
	}
	defer tx.Rollback()
	var removed int64
	err = tx.QueryRow(`UPDATE members SET former = 1 WHERE id = ? AND former = 0 RETURNING id`, id).Scan(&removed)
	if errors.Is(err, sql.ErrNoRows) {
		writeError(w, http.StatusNotFound, errNoSuchMember)
		return
	}
	// Their unfinished Chores become unassigned; Done and History Chores keep
	// them as Assignee, as the record of who did the work.
	if err == nil {
		_, err = tx.Exec(`UPDATE chores SET assignee_id = NULL WHERE assignee_id = ? AND "column" IN (?, ?)`,
			id, columnTodo, columnDoing)
	}
	if err == nil {
		err = tx.Commit()
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not remove the Member")
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
