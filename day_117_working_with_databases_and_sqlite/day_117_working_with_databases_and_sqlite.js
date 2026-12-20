"use strict";

/*
 * Day 117: SQLite with Node.js and better-sqlite3.
 *
 * Install once in this folder: npm install better-sqlite3
 * Run: node day_117_working_with_databases_and_sqlite.js
 *
 * Prepared statements bind values separately from SQL text. Transactions
 * commit as a unit and roll back if a constraint or operation fails.
 */

const Database = require("better-sqlite3");
const db = new Database(":memory:");

try {
    db.pragma("foreign_keys = ON");

    db.exec(`
        CREATE TABLE projects (
            project_id INTEGER PRIMARY KEY,
            project_name TEXT NOT NULL UNIQUE
                CHECK (length(trim(project_name)) > 0)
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
    `);

    const insertProject = db.prepare(
        "INSERT INTO projects (project_name) VALUES (?)"
    );
    const insertTask = db.prepare(
        "INSERT INTO tasks (project_id, title, priority) VALUES (?, ?, ?)"
    );

    const createInitialData = db.transaction(() => {
        const project = insertProject.run("Python learning journey");
        const projectId = Number(project.lastInsertRowid);
        insertTask.run(projectId, "Learn parameterised queries", 1);
        insertTask.run(projectId, "Understand transactions", 2);
        insertTask.run(projectId, "Inspect query plans", 3);
        return projectId;
    });

    const projectId = createInitialData();

    console.log("TASKS BEFORE UPDATE");
    const pendingTasks = db.prepare(
        "SELECT task_id, title, status, priority FROM tasks " +
        "WHERE project_id = ? AND status = ? ORDER BY priority, task_id"
    ).all(projectId, "pending");
    console.log(pendingTasks);

    db.prepare("UPDATE tasks SET status = ? WHERE task_id = ?")
        .run("completed", 1);

    const completed = db.prepare(
        "SELECT COUNT(*) AS count FROM tasks WHERE status = ?"
    ).get("completed").count;
    console.log("\nCompleted tasks:", completed);

    const invalidTransaction = db.transaction(() => {
        insertTask.run(projectId, "This insert will be rolled back", 2);
        insertTask.run(projectId, "", 2);
    });

    try {
        invalidTransaction();
    } catch (error) {
        console.log("Transaction rolled back:", error.message);
    }

    const count = db.prepare("SELECT COUNT(*) AS count FROM tasks").get().count;
    assertDatabaseState(count === 3, "failed transaction left partial data");

    const suspiciousTitle = "Intro' OR 1=1 --";
    insertTask.run(projectId, suspiciousTitle, 3);
    const safeCount = db.prepare("SELECT COUNT(*) AS count FROM tasks WHERE title = ?")
        .get(suspiciousTitle).count;
    assertDatabaseState(safeCount === 1, "parameterised input was not stored as data");

    const queryPlan = db.prepare(
        "EXPLAIN QUERY PLAN SELECT * FROM tasks WHERE project_id = ? AND status = ?"
    ).all(projectId, "pending");
    console.log("Query plan inspected:", queryPlan.length, "step(s)");
    console.log("All Day 117 SQLite checks passed.");
} finally {
    db.close();
}

function assertDatabaseState(condition, message) {
    if (!condition) throw new Error(message);
}
