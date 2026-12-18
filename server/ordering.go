package server

import "database/sql"

// Column order is stored as dense integer positions: within a column the
// Chores hold positions 0, 1, 2, ... with 0 at the top and no gaps. Every
// change to a column's order goes through these helpers, inside the caller's
// transaction, so the positions stay dense. Positions never leave the server;
// the API only shows the order of the Chores in each column.
//
// History Chores keep their place in Done's order, so a stored position in
// Done can be larger than a Chore's index on the Board.

// makeRoomAt shifts every Chore at or below position in column down one
// place, freeing position for a Chore about to be put there.
func makeRoomAt(tx *sql.Tx, column string, position int) error {
	_, err := tx.Exec(`UPDATE chores SET position = position + 1 WHERE "column" = ? AND position >= ?`, column, position)
	return err
}

// closeGapAt shifts every Chore below position in column up one place, after
// the Chore that was at position has left it.
func closeGapAt(tx *sql.Tx, column string, position int) error {
	_, err := tx.Exec(`UPDATE chores SET position = position - 1 WHERE "column" = ? AND position > ?`, column, position)
	return err
}
