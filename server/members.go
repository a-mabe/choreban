package server

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"
)

// Member is a person who belongs to the Household.
type Member struct {
	ID   int64  `json:"id"`
	Name string `json:"name"`
}

// errNoSuchMember is the 404 message for a Member id that isn't a current
// Member, in the same style as "There's no such Chore.".
const errNoSuchMember = "There's no such Member."

type membersResponse struct {
	Members []Member `json:"members"`
}

// memberRequest is the body of adding or renaming a Member.
type memberRequest struct {
	Name string `json:"name"`
}

// handleListMembers returns current Members (not Former Members), oldest first.
func (s *Server) handleListMembers(w http.ResponseWriter, r *http.Request) {
	rows, err := s.db.QueryContext(r.Context(), "SELECT id, name FROM members WHERE former = 0 ORDER BY id")
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not read Members")
		return
	}
	defer rows.Close()
	members := []Member{}
	for rows.Next() {
		var m Member
		if err := rows.Scan(&m.ID, &m.Name); err != nil {
			writeError(w, http.StatusInternalServerError, "could not read Members")
			return
		}
		members = append(members, m)
	}
	if err := rows.Err(); err != nil {
		writeError(w, http.StatusInternalServerError, "could not read Members")
		return
	}
	writeJSON(w, http.StatusOK, membersResponse{Members: members})
}

func (s *Server) handleAddMember(w http.ResponseWriter, r *http.Request) {
	name, ok := readMemberName(w, r)
	if !ok {
		return
	}
	result, err := s.db.ExecContext(r.Context(), "INSERT INTO members (name) VALUES (?)", name)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not add the Member")
		return
	}
	id, err := result.LastInsertId()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not add the Member")
		return
	}
	writeJSON(w, http.StatusCreated, Member{ID: id, Name: name})
}

// readMemberName decodes a memberRequest and returns its trimmed name. If the
// body is invalid or the name is empty, it writes a 400 and returns false.
func readMemberName(w http.ResponseWriter, r *http.Request) (string, bool) {
	var req memberRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "request body must be JSON with a name")
		return "", false
	}
	name := strings.TrimSpace(req.Name)
	if name == "" {
		writeError(w, http.StatusBadRequest, "Name can't be empty.")
		return "", false
	}
	return name, true
}

// handleRenameMember changes a Member's one stored name. Chores refer to
// Members by id, so the new name shows everywhere. A Former Member is not
// found, like an unknown id.
func (s *Server) handleRenameMember(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		writeError(w, http.StatusNotFound, errNoSuchMember)
		return
	}
	name, ok := readMemberName(w, r)
	if !ok {
		return
	}
	result, err := s.db.ExecContext(r.Context(), "UPDATE members SET name = ? WHERE id = ? AND former = 0", name, id)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not rename the Member")
		return
	}
	n, err := result.RowsAffected()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "could not rename the Member")
		return
	}
	if n == 0 {
		writeError(w, http.StatusNotFound, errNoSuchMember)
		return
	}
	writeJSON(w, http.StatusOK, Member{ID: id, Name: name})
}
