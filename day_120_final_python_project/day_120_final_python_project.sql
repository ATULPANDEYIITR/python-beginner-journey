-- Day 120: Final project - Learning Progress Tracker database.
-- SQLite dialect. Run:
-- sqlite3 learning_progress.db < day_120_final_python_project.sql

PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS learning_day (
    day_number INTEGER PRIMARY KEY CHECK (day_number BETWEEN 1 AND 120),
    topic TEXT NOT NULL CHECK (length(trim(topic)) > 0),
    status TEXT NOT NULL DEFAULT 'planned'
        CHECK (status IN ('planned', 'in_progress', 'completed')),
    notes TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS activity_log (
    activity_id INTEGER PRIMARY KEY,
    day_number INTEGER NOT NULL REFERENCES learning_day(day_number),
    action TEXT NOT NULL
        CHECK (action IN ('initialised', 'completed', 'note_added')),
    detail TEXT NOT NULL DEFAULT '',
    recorded_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_learning_day_status
    ON learning_day(status, day_number);

-- Idempotent seed: repeated runs do not reset a learner's status or notes.
INSERT OR IGNORE INTO learning_day (day_number, topic) VALUES
    (108, 'Method Resolution Order and Descriptors'),
    (109, 'Introduction to Testing'),
    (110, 'Unit Testing with unittest'),
    (111, 'Testing with pytest'),
    (112, 'Mocking, Debugging, and Logging'),
    (113, 'Writing Clean Python Code'),
    (114, 'Python Project Structure'),
    (115, 'Common Software Design Patterns'),
    (116, 'Working with APIs'),
    (117, 'Working with Databases and SQLite'),
    (118, 'Threads, Processes, and Concurrent Programming'),
    (119, 'Asynchronous Python with asyncio'),
    (120, 'Final Python Project');

-- Progress summary.
CREATE VIEW IF NOT EXISTS learning_progress_summary AS
SELECT
    COUNT(*) AS total_days,
    SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) AS completed_days,
    SUM(CASE WHEN status = 'in_progress' THEN 1 ELSE 0 END) AS in_progress_days,
    SUM(CASE WHEN status = 'planned' THEN 1 ELSE 0 END) AS planned_days,
    ROUND(
        100.0 * SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END)
        / NULLIF(COUNT(*), 0),
        2
    ) AS completion_percentage
FROM learning_day;

SELECT * FROM learning_progress_summary;

SELECT day_number, topic, status, notes
FROM learning_day
ORDER BY day_number;
