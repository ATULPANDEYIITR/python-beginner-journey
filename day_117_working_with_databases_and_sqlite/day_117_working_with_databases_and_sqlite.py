#!/usr/bin/env python3
"""Day 117: Working with SQLite using Python's built-in sqlite3 module.

Run: python day_117_working_with_databases_and_sqlite.py

The example uses an in-memory database, parameterised SQL, constraints,
foreign keys, transactions, indexes, and explicit connection cleanup.
"""

from __future__ import annotations

import sqlite3


SCHEMA = """
CREATE TABLE projects (
    project_id INTEGER PRIMARY KEY,
    project_name TEXT NOT NULL UNIQUE CHECK (length(trim(project_name)) > 0)
);

CREATE TABLE tasks (
    task_id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(project_id),
    title TEXT NOT NULL CHECK (length(trim(title)) > 0),
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'completed')),
    priority INTEGER NOT NULL DEFAULT 3 CHECK (priority BETWEEN 1 AND 5),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_tasks_project_status ON tasks(project_id, status);
"""


def create_database() -> sqlite3.Connection:
    connection = sqlite3.connect(":memory:")
    connection.row_factory = sqlite3.Row
    connection.execute("PRAGMA foreign_keys = ON")
    connection.executescript(SCHEMA)
    return connection


def main() -> None:
    connection = create_database()
    try:
        with connection:
            project_cursor = connection.execute(
                "INSERT INTO projects (project_name) VALUES (?)",
                ("Python learning journey",),
            )
            project_id = project_cursor.lastrowid

            # Bind values through placeholders. Never build SQL by concatenating
            # untrusted user input into a query string.
            task_rows = [
                (project_id, "Learn parameterised queries", 1),
                (project_id, "Understand transactions", 2),
                (project_id, "Inspect query plans", 3),
            ]
            connection.executemany(
                "INSERT INTO tasks (project_id, title, priority) VALUES (?, ?, ?)",
                task_rows,
            )

        print("TASKS BEFORE UPDATE")
        rows = connection.execute(
            """
            SELECT task_id, title, status, priority
            FROM tasks
            WHERE project_id = ? AND status = ?
            ORDER BY priority, task_id
            """,
            (project_id, "pending"),
        ).fetchall()
        for row in rows:
            print(dict(row))

        with connection:
            connection.execute(
                "UPDATE tasks SET status = ? WHERE task_id = ?",
                ("completed", 1),
            )

        completed = connection.execute(
            "SELECT COUNT(*) FROM tasks WHERE status = ?",
            ("completed",),
        ).fetchone()[0]
        print("\nCompleted tasks:", completed)

        # A failed transaction rolls back all writes in its context.
        try:
            with connection:
                connection.execute(
                    "INSERT INTO tasks (project_id, title, priority) VALUES (?, ?, ?)",
                    (project_id, "This insert is valid", 2),
                )
                connection.execute(
                    "INSERT INTO tasks (project_id, title, priority) VALUES (?, ?, ?)",
                    (project_id, "", 2),
                )
        except sqlite3.IntegrityError as error:
            print("Transaction rolled back after constraint failure:", error)

        total = connection.execute("SELECT COUNT(*) FROM tasks").fetchone()[0]
        assert total == 3

        # This value is treated as data, even though it resembles SQL.
        suspicious_title = "Intro' OR 1=1 --"
        with connection:
            connection.execute(
                "INSERT INTO tasks (project_id, title) VALUES (?, ?)",
                (project_id, suspicious_title),
            )

        found = connection.execute(
            "SELECT COUNT(*) FROM tasks WHERE title = ?",
            (suspicious_title,),
        ).fetchone()[0]
        assert found == 1
        print("Parameterized query safely stored SQL-like text.")

        query_plan = connection.execute(
            "EXPLAIN QUERY PLAN SELECT * FROM tasks WHERE project_id = ? AND status = ?",
            (project_id, "pending"),
        ).fetchall()
        print("Query plan inspected:", len(query_plan), "step(s)")
        print("All Day 117 SQLite checks passed.")
    finally:
        connection.close()


if __name__ == "__main__":
    main()
