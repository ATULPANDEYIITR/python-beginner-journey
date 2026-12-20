-- Day 117: SQLite database schema and queries.
-- Run: sqlite3 day117.db < day_117_working_with_databases_and_sqlite.sql
-- This script uses SQLite SQL, not PostgreSQL-specific PL/pgSQL syntax.

PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS tasks;
DROP TABLE IF EXISTS projects;

CREATE TABLE projects (
    project_id INTEGER PRIMARY KEY,
    project_name TEXT NOT NULL UNIQUE
        CHECK (length(trim(project_name)) > 0)
);

CREATE TABLE tasks (
    task_id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL,
    title TEXT NOT NULL CHECK (length(trim(title)) > 0),
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'completed')),
    priority INTEGER NOT NULL DEFAULT 3 CHECK (priority BETWEEN 1 AND 5),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (project_id) REFERENCES projects(project_id)
);

CREATE INDEX idx_tasks_project_status
    ON tasks(project_id, status);

BEGIN TRANSACTION;

INSERT INTO projects (project_name)
VALUES ('Python learning journey');

INSERT INTO tasks (project_id, title, priority)
VALUES
    (1, 'Learn parameterised queries', 1),
    (1, 'Understand transactions', 2),
    (1, 'Inspect query plans', 3);

COMMIT;

-- Read with an explicit filter and stable ordering.
SELECT task_id, title, status, priority
FROM tasks
WHERE project_id = 1 AND status = 'pending'
ORDER BY priority, task_id;

-- Update one record and inspect the resulting state.
BEGIN TRANSACTION;
UPDATE tasks
SET status = 'completed'
WHERE task_id = 1;
COMMIT;

SELECT
    COUNT(*) AS total_tasks,
    SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) AS completed_tasks
FROM tasks;

-- Prepared statements should be used by application code for user input.
-- Never create SQL by concatenating untrusted strings.
