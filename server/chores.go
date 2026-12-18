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
	// Assignee is null when the Chore has none.
	Assignee *assigneeResponse `json:"assignee"`
}

// choreColumns are the columns of the chores table that scanChore reads, in order.
const choreColumns = `id, title, notes, "column", created_at, moved_into_done_at` +
	`, assignee_id, (SELECT name FROM members WHERE members.id = chores.assignee_id)`

func scanChore(row interface{ Scan(...any) error }) (choreResponse, error) {
	var c choreResponse
	var notes, movedIntoDoneAt, assigneeName sql.NullString
	var assigneeID sql.NullInt64
	err := row.Scan(&c.ID, &c.Title, &notes, &c.Column, &c.CreatedAt, &movedIntoDoneAt,
		&assigneeID, &assigneeName)
	c.Notes = notes.String
	if movedIntoDoneAt.Valid {
		c.MovedIntoDoneAt = &movedIntoDoneAt.String
	}
	if assigneeID.Valid {
		c.Assignee = &assigneeResponse{ID: assigneeID.Int64, Name: assigneeName.String}
	}
	return c, err
}

type createChoreRequest struct {
	Title string `json:"title"`
	Notes string `json:"notes"`
	// AssigneeID is the Member to assign; null or left out means no Assignee.
	AssigneeID *int64 `json:"assigneeId"`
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
	createdAt := s.clock.Now().UTC().Format(time.RFC3339)

	tx, err := s.db.Begin()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not create the Chore")
		return
	}
	defer tx.Rollback()
	if req.AssigneeID != nil {
		ok, err := checkAssignable(tx, *req.AssigneeID)
		if err != nil {
			writeError(w, http.StatusInternalServerError, "could not create the Chore")
			return
		}
		if !ok {
			writeError(w, http.StatusBadRequest, errNoSuchAssignee)
			return
		}
	}
	if err := makeRoomAt(tx, "todo", 0); err != nil {
		writeError(w, http.StatusInternalServerError, "could not create the Chore")
		return
	}
	row := tx.QueryRow(`INSERT INTO chores (title, notes, "column", position, created_at, assignee_id)
		VALUES (?, NULLIF(?, ''), 'todo', 0, ?, ?) RETURNING `+choreColumns, title, req.Notes, createdAt, req.AssigneeID)
	c, err := scanChore(row)
	if err == nil {
		err = tx.Commit()
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not create the Chore")
		return
	}
	writeJSON(w, http.StatusCreated, c)
}
