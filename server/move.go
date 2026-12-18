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
	// Position is the zero-based drop index in the target column as the
	// Board shows it, counted without the moved Chore (and, in Done, without
	// History Chores). Leaving it out means the top.
	Position *int `json:"position"`
}

// handleMoveChore moves a Chore to a place in a column (the top unless a
// position is given), which may be the column it is already in.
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
	// Take the Chore out of its column, then make room at the target. For a
	// move within one column the target index is in the list without it.
	if err := closeGapAt(tx, from, position); err != nil {
		writeError(w, http.StatusInternalServerError, "could not move the Chore")
		return
	}
	targetPosition, ok, err := s.storedPositionForDrop(tx, id, target, targetIndex)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not move the Chore")
		return
	}
	if !ok {
		writeError(w, http.StatusBadRequest, "That position is outside the column.")
		return
	}
	if err := makeRoomAt(tx, target, targetPosition); err != nil {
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
		target, targetPosition, movedIntoDoneAt, id)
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

// storedPositionForDrop turns a drop index on the Board into a stored
// position in column. The index counts the column's other Chores on the
// Board, from 0 (the top) to just past the last of them (the bottom); History
// Chores keep their stored places in Done but are not counted. ok is false
// when the index is outside that range. Call it after the Chore has left its
// old place, so the other Chores' positions are dense.
func (s *Server) storedPositionForDrop(tx *sql.Tx, id int64, column string, index int) (position int, ok bool, err error) {
	if index < 0 {
		return 0, false, nil
	}
	rows, err := tx.Query(`SELECT position FROM chores WHERE "column" = ? AND id != ? AND NOT `+inHistory+` ORDER BY position`,
		column, id, s.historyCutoff())
	if err != nil {
		return 0, false, err
	}
	defer rows.Close()
	var onBoard []int
	for rows.Next() {
		var p int
		if err := rows.Scan(&p); err != nil {
			return 0, false, err
		}
		onBoard = append(onBoard, p)
	}
	if err := rows.Err(); err != nil {
		return 0, false, err
	}
	switch {
	case index < len(onBoard):
		return onBoard[index], true, nil // just above the Chore now at index
	case index == len(onBoard) && index > 0:
		return onBoard[index-1] + 1, true, nil // just below the last one
	case index == 0:
		return 0, true, nil // an empty column on the Board
	}
	return 0, false, nil
}
