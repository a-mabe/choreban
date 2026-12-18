package server

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strings"
	"time"
)

// choreResponse is a Chore as the API returns it.
type choreResponse struct {
	ID        int64  `json:"id"`
	Title     string `json:"title"`
	Notes     string `json:"notes"` // empty when the Chore has no notes
	Column    string `json:"column"`
	CreatedAt string `json:"createdAt"` // RFC 3339 UTC
	// MovedIntoDoneAt is when the Chore last moved into Done (RFC 3339 UTC),
	// or null while it is outside Done.
	MovedIntoDoneAt *string `json:"movedIntoDoneAt"`
	// DueDate is the day the Chore should be finished by (YYYY-MM-DD), or null.
	DueDate *string `json:"dueDate"`
	// Overdue is set by markOverdue, from the Household's today.
	Overdue bool `json:"overdue"`
}

// choreColumns are the columns of the chores table that scanChore reads, in order.
const choreColumns = `id, title, notes, "column", created_at, moved_into_done_at, due_date`

func scanChore(row interface{ Scan(...any) error }) (choreResponse, error) {
	var c choreResponse
	var notes, movedIntoDoneAt, dueDate sql.NullString
	err := row.Scan(&c.ID, &c.Title, &notes, &c.Column, &c.CreatedAt, &movedIntoDoneAt, &dueDate)
	c.Notes = notes.String
	if movedIntoDoneAt.Valid {
		c.MovedIntoDoneAt = &movedIntoDoneAt.String
	}
	if dueDate.Valid {
		c.DueDate = &dueDate.String
	}
	return c, err
}

type createChoreRequest struct {
	Title string `json:"title"`
	Notes string `json:"notes"`
	// DueDate is the raw JSON, checked by editDueDate; missing or null means none.
	DueDate json.RawMessage `json:"dueDate"`
}

func (s *Server) handleCreateChore(w http.ResponseWriter, r *http.Request) {
	var req createChoreRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "request body must be a JSON object")
		return
	}
	title := strings.TrimSpace(req.Title)
	if title == "" {
		writeError(w, http.StatusBadRequest, "A Chore needs a title.")
		return
	}
	dueDate, err := editDueDate(nil, req.DueDate)
	if err != nil {
		writeError(w, http.StatusBadRequest, err.Error())
		return
	}
	createdAt := s.clock.Now().UTC().Format(time.RFC3339)

	tx, err := s.db.Begin()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not create the Chore")
		return
	}
	defer tx.Rollback()
	if err := makeRoomAt(tx, "todo", 0); err != nil {
		writeError(w, http.StatusInternalServerError, "could not create the Chore")
		return
	}
	row := tx.QueryRow(`INSERT INTO chores (title, notes, due_date, "column", position, created_at)
		VALUES (?, NULLIF(?, ''), ?, 'todo', 0, ?) RETURNING `+choreColumns, title, req.Notes, dueDate, createdAt)
	c, err := scanChore(row)
	if err == nil {
		err = tx.Commit()
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not create the Chore")
		return
	}
	c.markOverdue(s.today())
	writeJSON(w, http.StatusCreated, c)
}
