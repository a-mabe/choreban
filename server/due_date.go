package server

import (
	"encoding/json"
	"time"
)

// dueDateLayout is how a Due date is written in the API and stored: a day only.
const dueDateLayout = "2006-01-02"

// parseDueDate turns a Due date as sent (raw JSON) into the value to store:
// nil to clear it (null or not sent), or the day as YYYY-MM-DD. Creating and
// editing a Chore both use it.
func parseDueDate(raw json.RawMessage) (any, error) {
	if len(raw) == 0 {
		return nil, nil
	}
	var day *string
	if err := json.Unmarshal(raw, &day); err != nil {
		return nil, editValidationError("A Due date must be a day, like 2026-03-14.")
	}
	if day == nil {
		return nil, nil
	}
	if _, err := time.Parse(dueDateLayout, *day); err != nil {
		return nil, editValidationError("A Due date must be a day, like 2026-03-14.")
	}
	return *day, nil
}

// today is the current day in the Household timezone (YYYY-MM-DD), so every
// device agrees on which Chores are Overdue.
func (s *Server) today() string {
	return s.clock.Now().In(s.location).Format(dueDateLayout)
}

// isOverdue is the one rule for Overdue: a Chore in To do or Doing is Overdue
// once its Due date is before today. Chores in Done are never Overdue.
// scanChore applies it to every Chore the API returns.
func isOverdue(c choreResponse, today string) bool {
	return c.Column != columnDone && c.DueDate != nil && *c.DueDate < today
}
