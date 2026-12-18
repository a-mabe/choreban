package server

import (
	"database/sql"
	"encoding/json"
	"errors"
	"net/http"
	"strconv"
	"strings"
)

// editValidationError is a problem with an edit the Member can fix. Its
// message is shown to them.
type editValidationError string

func (e editValidationError) Error() string { return string(e) }

// choreEdit turns one field of a PATCH /api/chores/{id} body into the value
// to store. raw is the field's JSON exactly as sent, so "null" means "clear
// it". tx lets a field check other data (for example, that an Assignee is a
// current Member). Return an editValidationError for input the Member can fix.
type choreEdit struct {
	field  string // JSON name in the request
	column string // column of the chores table the field writes
	value  func(tx *sql.Tx, raw json.RawMessage) (any, error)
}

// choreEdits are the fields PATCH /api/chores/{id} can change, checked in
// this order. A field left out of the request is left as it is; unknown
// fields are ignored. To make another field editable, add it here and give
// it a value function.
var choreEdits = []choreEdit{
	{field: "title", column: "title", value: withoutTx(editTitle)},
	{field: "notes", column: "notes", value: withoutTx(editNotes)},
	{field: "dueDate", column: "due_date", value: withoutTx(parseDueDate)},
	{field: "assigneeId", column: "assignee_id", value: editAssignee},
}

// withoutTx adapts a value function that needs only the sent JSON.
func withoutTx(value func(raw json.RawMessage) (any, error)) func(*sql.Tx, json.RawMessage) (any, error) {
	return func(_ *sql.Tx, raw json.RawMessage) (any, error) { return value(raw) }
}

func editTitle(raw json.RawMessage) (any, error) {
	var title *string
	if err := json.Unmarshal(raw, &title); err != nil {
		return nil, editValidationError("title must be a string")
	}
	if title == nil || strings.TrimSpace(*title) == "" {
		return nil, editValidationError("A Chore needs a title.")
	}
	return strings.TrimSpace(*title), nil
}

func editNotes(raw json.RawMessage) (any, error) {
	var notes *string
	if err := json.Unmarshal(raw, &notes); err != nil {
		return nil, editValidationError("notes must be a string or null")
	}
	if notes == nil || *notes == "" {
		return nil, nil // stored as NULL: no notes
	}
	return *notes, nil
}

func (s *Server) handleEditChore(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		writeError(w, http.StatusNotFound, "There's no such Chore.")
		return
	}
	var fields map[string]json.RawMessage
	if err := json.NewDecoder(r.Body).Decode(&fields); err != nil || fields == nil {
		writeError(w, http.StatusBadRequest, "request body must be a JSON object")
		return
	}

	tx, err := s.db.Begin()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not save the Chore")
		return
	}
	defer tx.Rollback()

	sets := []string{}
	args := []any{}
	for _, edit := range choreEdits {
		raw, sent := fields[edit.field]
		if !sent {
			continue
		}
		v, err := edit.value(tx, raw)
		var invalid editValidationError
		if errors.As(err, &invalid) {
			writeError(w, http.StatusBadRequest, invalid.Error())
			return
		}
		if err != nil {
			writeError(w, http.StatusInternalServerError, "could not save the Chore")
			return
		}
		sets = append(sets, `"`+edit.column+`" = ?`)
		args = append(args, v)
	}

	var row *sql.Row
	if len(sets) == 0 {
		row = tx.QueryRow(`SELECT `+choreColumns+` FROM chores WHERE id = ?`, id)
	} else {
		row = tx.QueryRow(`UPDATE chores SET `+strings.Join(sets, ", ")+` WHERE id = ? RETURNING `+choreColumns,
			append(args, id)...)
	}
	c, err := s.scanChore(row)
	if errors.Is(err, sql.ErrNoRows) {
		writeError(w, http.StatusNotFound, "There's no such Chore.")
		return
	}
	if err == nil {
		err = tx.Commit()
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not save the Chore")
		return
	}
	writeJSON(w, http.StatusOK, c)
}
