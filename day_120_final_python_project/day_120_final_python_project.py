#!/usr/bin/env python3
"""Day 120: Final project - Learning Progress Tracker.

Run:
  python day_120_final_python_project.py init
  python day_120_final_python_project.py list
  python day_120_final_python_project.py complete 108
  python day_120_final_python_project.py note 108 "Reviewed descriptors"
  python day_120_final_python_project.py stats
  python day_120_final_python_project.py self-test

The application uses SQLite, parameterised statements, constraints,
transactions, an activity log, and a command-line interface.
"""

from __future__ import annotations

import argparse
import sqlite3
import tempfile
from pathlib import Path


SEED_DAYS = [
    (108, "Method Resolution Order and Descriptors"),
    (109, "Introduction to Testing"),
    (110, "Unit Testing with unittest"),
    (111, "Testing with pytest"),
    (112, "Mocking, Debugging, and Logging"),
    (113, "Writing Clean Python Code"),
    (114, "Python Project Structure"),
    (115, "Common Software Design Patterns"),
    (116, "Working with APIs"),
    (117, "Working with Databases and SQLite"),
    (118, "Threads, Processes, and Concurrent Programming"),
    (119, "Asynchronous Python with asyncio"),
    (120, "Final Python Project"),
]

SCHEMA = """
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
    action TEXT NOT NULL CHECK (action IN ('initialised', 'completed', 'note_added')),
    detail TEXT NOT NULL DEFAULT '',
    recorded_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_learning_day_status
    ON learning_day(status, day_number);
"""


class LearningTracker:
    """SQLite-backed progress tracker with safe, transactional operations."""

    def __init__(self, database_path: str | Path) -> None:
        self.connection = sqlite3.connect(str(database_path))
        self.connection.row_factory = sqlite3.Row
        self.connection.execute("PRAGMA foreign_keys = ON")
        self.connection.executescript(SCHEMA)

    def close(self) -> None:
        self.connection.close()

    def initialize(self) -> None:
        """Seed the final 13 syllabus days without overwriting user progress."""
        with self.connection:
            self.connection.executemany(
                """
                INSERT OR IGNORE INTO learning_day (day_number, topic)
                VALUES (?, ?)
                """,
                SEED_DAYS,
            )

    def list_days(self, status: str | None = None) -> list[sqlite3.Row]:
        if status is None:
            query = (
                "SELECT day_number, topic, status, notes "
                "FROM learning_day ORDER BY day_number"
            )
            return self.connection.execute(query).fetchall()

        query = (
            "SELECT day_number, topic, status, notes "
            "FROM learning_day WHERE status = ? ORDER BY day_number"
        )
        return self.connection.execute(query, (status,)).fetchall()

    def mark_complete(self, day_number: int) -> None:
        with self.connection:
            cursor = self.connection.execute(
                """
                UPDATE learning_day
                SET status = 'completed', updated_at = CURRENT_TIMESTAMP
                WHERE day_number = ?
                """,
                (day_number,),
            )
            if cursor.rowcount != 1:
                raise KeyError(f"day {day_number} does not exist")
            self.connection.execute(
                """
                INSERT INTO activity_log (day_number, action, detail)
                VALUES (?, 'completed', ?)
                """,
                (day_number, "Marked as completed from the CLI"),
            )

    def add_note(self, day_number: int, note: str) -> None:
        cleaned_note = note.strip()
        if not cleaned_note:
            raise ValueError("note cannot be empty")

        with self.connection:
            cursor = self.connection.execute(
                """
                UPDATE learning_day
                SET notes = CASE
                    WHEN notes = '' THEN ?
                    ELSE notes || char(10) || ?
                END,
                updated_at = CURRENT_TIMESTAMP
                WHERE day_number = ?
                """,
                (cleaned_note, cleaned_note, day_number),
            )
            if cursor.rowcount != 1:
                raise KeyError(f"day {day_number} does not exist")
            self.connection.execute(
                """
                INSERT INTO activity_log (day_number, action, detail)
                VALUES (?, 'note_added', ?)
                """,
                (day_number, cleaned_note),
            )

    def statistics(self) -> tuple[int, int, float]:
        row = self.connection.execute(
            """
            SELECT
                COUNT(*) AS total_days,
                COALESCE(SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END), 0)
                    AS completed_days
            FROM learning_day
            """
        ).fetchone()
        total = int(row["total_days"])
        completed = int(row["completed_days"])
        percentage = (completed / total * 100.0) if total else 0.0
        return total, completed, percentage


def run_self_test() -> None:
    """Test the complete workflow in a temporary database."""
    with tempfile.TemporaryDirectory(prefix="learning-tracker-") as folder:
        database_path = Path(folder) / "test.db"
        tracker = LearningTracker(database_path)
        try:
            tracker.initialize()
            tracker.mark_complete(108)
            tracker.add_note(108, "Reviewed MRO and descriptor examples.")

            total, completed, percentage = tracker.statistics()
            assert total == 13
            assert completed == 1
            assert round(percentage, 2) == round(100 / 13, 2)
            assert tracker.list_days("completed")[0]["day_number"] == 108

            try:
                tracker.mark_complete(999)
            except KeyError:
                pass
            else:
                raise AssertionError("Unknown day should be rejected")

            try:
                tracker.add_note(109, "   ")
            except ValueError:
                pass
            else:
                raise AssertionError("Empty note should be rejected")
        finally:
            tracker.close()

    print("PASS: initialise, completion, notes, statistics, and validation")
    print("All Day 120 self-tests passed.")


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--db",
        default="learning_progress.db",
        help="SQLite database file (default: learning_progress.db)",
    )
    commands = parser.add_subparsers(dest="command", required=True)

    commands.add_parser("init", help="create tables and seed Days 108-120")
    list_parser = commands.add_parser("list", help="list learning days")
    list_parser.add_argument(
        "--status", choices=("planned", "in_progress", "completed")
    )

    complete_parser = commands.add_parser("complete", help="mark a day completed")
    complete_parser.add_argument("day_number", type=int)

    note_parser = commands.add_parser("note", help="append a note to a day")
    note_parser.add_argument("day_number", type=int)
    note_parser.add_argument("note_text")

    commands.add_parser("stats", help="display completion statistics")
    commands.add_parser("self-test", help="run automated checks with a temporary DB")
    return parser


def main() -> None:
    args = build_parser().parse_args()
    if args.command == "self-test":
        run_self_test()
        return

    tracker = LearningTracker(args.db)
    try:
        tracker.initialize()

        if args.command == "init":
            print(f"Database initialised: {Path(args.db).resolve()}")
            print("Seeded Days 108-120. Existing progress was preserved.")
        elif args.command == "list":
            rows = tracker.list_days(args.status)
            for row in rows:
                print(
                    f"Day {row['day_number']:03d} | "
                    f"{row['status']:<11} | {row['topic']}"
                )
                if row["notes"]:
                    print("  Notes:", row["notes"].replace("\n", " / "))
        elif args.command == "complete":
            tracker.mark_complete(args.day_number)
            print(f"Day {args.day_number} marked as completed.")
        elif args.command == "note":
            tracker.add_note(args.day_number, args.note_text)
            print(f"Note added to Day {args.day_number}.")
        elif args.command == "stats":
            total, completed, percentage = tracker.statistics()
            print(f"Completed: {completed}/{total}")
            print(f"Progress: {percentage:.2f}%")
    finally:
        tracker.close()


if __name__ == "__main__":
    main()
