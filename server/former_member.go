package server

import (
	"net/http"
	"strconv"
)

// handleRemoveMember makes a Member a Former Member. The record stays, so
// their name still shows on Chores in Done and in the History. Their To do
// and Doing Chores become unassigned in the same transaction.
func (s *Server) handleRemoveMember(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		writeError(w, http.StatusNotFound, "no such Member")
		return
	}
	tx, err := s.db.BeginTx(r.Context(), nil)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not remove the Member")
		return
	}
	defer tx.Rollback()
	result, err := tx.Exec(`UPDATE members SET former = 1 WHERE id = ? AND former = 0`, id)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not remove the Member")
		return
	}
	n, err := result.RowsAffected()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not remove the Member")
		return
	}
	if n == 0 {
		writeError(w, http.StatusNotFound, "no such Member")
		return
	}
	// Their unfinished Chores become unassigned; Done and History Chores keep
	// them as Assignee, as the record of who did the work.
	_, err = tx.Exec(`UPDATE chores SET assignee_id = NULL WHERE assignee_id = ? AND "column" IN ('todo', 'doing')`, id)
	if err == nil {
		err = tx.Commit()
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not remove the Member")
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
