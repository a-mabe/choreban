package server

import (
	"database/sql"
	"encoding/json"
	"errors"
	"net/http"
	"slices"
	"strconv"
	"time"
)

type moveChoreRequest struct {
	Column string `json:"column"`
	// Position is the zero-based drop index in the target column, counted
	// without the moved Chore. Leaving it out means the top.
	Position *int `json:"position"`
}

// handleMoveChore moves a Chore to the top of a column, which may be the
// column it is already in.
func (s *Server) handleMoveChore(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		writeError(w, http.StatusNotFound, "There's no such Chore.")
		return
	}
	var req moveChoreRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "request body must be a JSON object")
		return
	}
	target := req.Column
	if !slices.Contains(boardColumns, target) {
		writeError(w, http.StatusBadRequest, `A Chore can only move to "todo", "doing" or "done".`)
		return
	}
	targetIndex := 0 // the top of the column
	if req.Position != nil {
		targetIndex = *req.Position
	}

	tx, err := s.db.Begin()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not move the Chore")
		return
	}
	defer tx.Rollback()

	var from string
	var position int
	var movedIntoDoneAt sql.NullString
	var historyChore sql.NullBool
	err = tx.QueryRow(`SELECT "column", position, moved_into_done_at, `+inHistory+` FROM chores WHERE id = ?`, s.historyCutoff(), id).
		Scan(&from, &position, &movedIntoDoneAt, &historyChore)
	if errors.Is(err, sql.ErrNoRows) {
		writeError(w, http.StatusNotFound, "There's no such Chore.")
		return
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not move the Chore")
		return
	}
	// A History Chore is not on the Board; restoring it is the way back.
	if historyChore.Bool {
		writeError(w, http.StatusConflict, "That Chore is in the History. Restore it to put it back on the Board.")
		return
	}
	if ok, err := dropIndexInRange(tx, id, target, targetIndex); err != nil {
		writeError(w, http.StatusInternalServerError, "could not move the Chore")
		return
	} else if !ok {
		writeError(w, http.StatusBadRequest, "That position is outside the column.")
		return
	}
	// Take the Chore out of its column, then make room at the target. For a
	// move within one column the target index is in the list without it.
	err = closeGapAt(tx, from, position)
	if err == nil {
		err = makeRoomAt(tx, target, targetIndex)
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not move the Chore")
		return
	}
	// moved-into-Done-at is set each time the Chore enters Done, kept while
	// it moves within Done, and cleared when it leaves.
	switch {
	case target != "done":
		movedIntoDoneAt = sql.NullString{}
	case from != "done":
		movedIntoDoneAt = sql.NullString{String: s.clock.Now().UTC().Format(time.RFC3339), Valid: true}
	}
	row := tx.QueryRow(`UPDATE chores SET "column" = ?, position = ?, moved_into_done_at = ? WHERE id = ? RETURNING `+choreColumns,
		target, targetIndex, movedIntoDoneAt, id)
	c, err := scanChore(row)
	if err == nil {
		err = tx.Commit()
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not move the Chore")
		return
	}
	c.markOverdue(s.today())
	writeJSON(w, http.StatusOK, c)
}

// dropIndexInRange reports whether index is a place the Chore can be dropped
// in column: from 0 (the top) to just past the last of the column's other
// Chores (the bottom).
func dropIndexInRange(tx *sql.Tx, id int64, column string, index int) (bool, error) {
	if index < 0 {
		return false, nil
	}
	var others int
	err := tx.QueryRow(`SELECT COUNT(*) FROM chores WHERE "column" = ? AND id != ?`, column, id).Scan(&others)
	return index <= others, err
}
