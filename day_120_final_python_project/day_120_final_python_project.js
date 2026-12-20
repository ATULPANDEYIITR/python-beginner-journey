"use strict";

/*
 * Day 120: Final project - Learning Progress Tracker with SQLite.
 *
 * Dependency: npm install better-sqlite3
 * Run:
 *   node day_120_final_python_project.js init
 *   node day_120_final_python_project.js list
 *   node day_120_final_python_project.js complete 108
 *   node day_120_final_python_project.js note 108 "Reviewed descriptors"
 *   node day_120_final_python_project.js stats
 *   node day_120_final_python_project.js self-test
 */

const Database = require("better-sqlite3");
const fs = require("node:fs");

const SEED_DAYS = [
    [108, "Method Resolution Order and Descriptors"],
    [109, "Introduction to Testing"],
    [110, "Unit Testing with unittest"],
    [111, "Testing with pytest"],
    [112, "Mocking, Debugging, and Logging"],
    [113, "Writing Clean Python Code"],
    [114, "Python Project Structure"],
    [115, "Common Software Design Patterns"],
    [116, "Working with APIs"],
    [117, "Working with Databases and SQLite"],
    [118, "Threads, Processes, and Concurrent Programming"],
    [119, "Asynchronous Python with asyncio"],
    [120, "Final Python Project"]
];

class LearningTracker {
    constructor(databasePath) {
        this.db = new Database(databasePath);
        this.db.pragma("foreign_keys = ON");
        this.db.exec(`
            CREATE TABLE IF NOT EXISTS learning_day (
                day_number INTEGER PRIMARY KEY CHECK(day_number BETWEEN 1 AND 120),
                topic TEXT NOT NULL CHECK(length(trim(topic)) > 0),
                status TEXT NOT NULL DEFAULT 'planned'
                    CHECK(status IN ('planned','in_progress','completed')),
                notes TEXT NOT NULL DEFAULT '',
                created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
                updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
            );
            CREATE TABLE IF NOT EXISTS activity_log (
                activity_id INTEGER PRIMARY KEY,
                day_number INTEGER NOT NULL REFERENCES learning_day(day_number),
                action TEXT NOT NULL CHECK(action IN ('initialised','completed','note_added')),
                detail TEXT NOT NULL DEFAULT '',
                recorded_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
            );
            CREATE INDEX IF NOT EXISTS idx_learning_day_status
                ON learning_day(status, day_number);
        `);
        this.seed = this.db.prepare(
            "INSERT OR IGNORE INTO learning_day(day_number, topic) VALUES (?, ?)"
        );
        this.completeStatement = this.db.prepare(
            "UPDATE learning_day SET status='completed', updated_at=CURRENT_TIMESTAMP " +
            "WHERE day_number=?"
        );
        this.noteStatement = this.db.prepare(
            "UPDATE learning_day SET notes=CASE WHEN notes='' THEN ? " +
            "ELSE notes || char(10) || ? END, updated_at=CURRENT_TIMESTAMP " +
            "WHERE day_number=?"
        );
        this.logStatement = this.db.prepare(
            "INSERT INTO activity_log(day_number, action, detail) VALUES (?, ?, ?)"
        );
        this.initialize = this.db.transaction(() => {
            for (const row of SEED_DAYS) this.seed.run(...row);
        });
        this.complete = this.db.transaction(dayNumber => {
            const result = this.completeStatement.run(dayNumber);
            if (result.changes !== 1) throw new Error("day " + dayNumber + " does not exist");
            this.logStatement.run(dayNumber, "completed", "Marked completed from CLI");
        });
        this.addNote = this.db.transaction((dayNumber, note) => {
            const cleaned = String(note).trim();
            if (!cleaned) throw new TypeError("note cannot be empty");
            const result = this.noteStatement.run(cleaned, cleaned, dayNumber);
            if (result.changes !== 1) throw new Error("day " + dayNumber + " does not exist");
            this.logStatement.run(dayNumber, "note_added", cleaned);
        });
    }

    list(status = null) {
        if (status) {
            return this.db.prepare(
                "SELECT day_number, topic, status, notes FROM learning_day " +
                "WHERE status=? ORDER BY day_number"
            ).all(status);
        }
        return this.db.prepare(
            "SELECT day_number, topic, status, notes FROM learning_day ORDER BY day_number"
        ).all();
    }

    stats() {
        return this.db.prepare(
            "SELECT COUNT(*) AS total, " +
            "COALESCE(SUM(CASE WHEN status='completed' THEN 1 ELSE 0 END), 0) AS completed " +
            "FROM learning_day"
        ).get();
    }

    close() {
        this.db.close();
    }
}

function selfTest() {
    const tracker = new LearningTracker(":memory:");
    try {
        tracker.initialize();
        tracker.complete(108);
        tracker.addNote(108, "Reviewed MRO and descriptor examples.");
        const stats = tracker.stats();
        assertState(stats.total === 13, "expected 13 seeded days");
        assertState(stats.completed === 1, "expected one completed day");
        assertState(tracker.list("completed")[0].day_number === 108, "completed filter failed");

        try {
            tracker.complete(999);
            throw new Error("unknown day should fail");
        } catch (error) {
            if (!error.message.includes("does not exist")) throw error;
        }

        console.log("PASS: initialise, completion, notes, statistics, and validation");
        console.log("All Day 120 self-tests passed.");
    } finally {
        tracker.close();
    }
}

function assertState(condition, message) {
    if (!condition) throw new Error(message);
}

function main() {
    const [command, ...args] = process.argv.slice(2);
    if (command === "self-test") return selfTest();

    const tracker = new LearningTracker("learning_progress.db");
    try {
        tracker.initialize();
        switch (command) {
            case "init":
                console.log("Database initialised. Seeded Days 108-120.");
                break;
            case "list": {
                const rows = tracker.list(args[0] ?? null);
                for (const row of rows) {
                    console.log(
                        "Day " + String(row.day_number).padStart(3, "0") +
                        " | " + row.status.padEnd(11) + " | " + row.topic
                    );
                    if (row.notes) console.log("  Notes:", row.notes.replaceAll("\n", " / "));
                }
                break;
            }
            case "complete":
                tracker.complete(Number(args[0]));
                console.log("Day " + args[0] + " marked as completed.");
                break;
            case "note":
                tracker.addNote(Number(args[0]), args.slice(1).join(" "));
                console.log("Note added to Day " + args[0] + ".");
                break;
            case "stats": {
                const stats = tracker.stats();
                const percentage = stats.total ? stats.completed / stats.total * 100 : 0;
                console.log("Completed:", stats.completed + "/" + stats.total);
                console.log("Progress:", percentage.toFixed(2) + "%");
                break;
            }
            default:
                throw new Error("Use init, list, complete, note, stats, or self-test");
        }
    } finally {
        tracker.close();
    }
}

try {
    main();
} catch (error) {
    console.error("Tracker error:", error.message);
    process.exitCode = 1;
}
