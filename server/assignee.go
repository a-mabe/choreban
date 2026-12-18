package server

import (
	"database/sql"
	"encoding/json"
	"errors"
)

// assigneeResponse is a Chore's Assignee as the API returns it: their id and
// current name, so renaming a Member shows on every Chore assigned to them.
type assigneeResponse struct {
	ID   int64  `json:"id"`
	Name string `json:"name"`
}

// errNoSuchAssignee is the 400 message for an Assignee id that can't be
// assigned.
const errNoSuchAssignee = "There's no such Member to assign."

// checkAssignable reports whether Member id can be made an Assignee, using
// q (a transaction, so the check and the write see the same data). This is
// the one place that decides who can be assigned: current Members only, never
// a Former Member.
func checkAssignable(q interface {
	QueryRow(string, ...any) *sql.Row
}, id int64) (bool, error) {
	var one int
	err := q.QueryRow(`SELECT 1 FROM members WHERE id = ? AND former = 0`, id).Scan(&one)
	if errors.Is(err, sql.ErrNoRows) {
		return false, nil
	}
	return err == nil, err
}

// editAssignee is the choreEdits value function for "assigneeId": a Member
// id to assign, or null to clear the Assignee.
func editAssignee(tx *sql.Tx, raw json.RawMessage) (any, error) {
	var id *int64
	if err := json.Unmarshal(raw, &id); err != nil {
		return nil, editValidationError("assigneeId must be a Member id or null")
	}
	if id == nil {
		return nil, nil // stored as NULL: no Assignee
	}
	ok, err := checkAssignable(tx, *id)
	if err != nil {
		return nil, err
	}
	if !ok {
		return nil, editValidationError(errNoSuchAssignee)
	}
	return *id, nil
}
