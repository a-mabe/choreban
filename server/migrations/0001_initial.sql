-- Members of the Household. Removing a Member marks them former; they are never deleted.
CREATE TABLE members (
    id     INTEGER PRIMARY KEY,
    name   TEXT    NOT NULL,
    former INTEGER NOT NULL DEFAULT 0 CHECK (former IN (0, 1))
);

-- Chores on the Board or in the History (History is derived: column 'done'
-- and moved_into_done_at at least 7 days ago).
CREATE TABLE chores (
    id                 INTEGER PRIMARY KEY,
    title              TEXT    NOT NULL,
    notes              TEXT,
    due_date           TEXT,    -- YYYY-MM-DD
    assignee_id        INTEGER REFERENCES members (id),
    "column"           TEXT    NOT NULL CHECK ("column" IN ('todo', 'doing', 'done')),
    position           INTEGER NOT NULL,
    created_at         TEXT    NOT NULL, -- RFC 3339 UTC
    moved_into_done_at TEXT              -- RFC 3339 UTC, set while in Done
);

CREATE INDEX chores_column_position ON chores ("column", position);
