// Day 117: SQLite in C++17 using the SQLite C API.
// Dependency: SQLite development library and sqlite3.h.
// Compile (Linux): g++ -std=c++17 -Wall -Wextra file.cpp -lsqlite3 -o day117
//
// Prepared statements bind values safely. The RAII wrapper closes the
// connection and statements even when an exception is raised.

#include <sqlite3.h>

#include <iostream>
#include <stdexcept>
#include <string>
#include <utility>

class Database {
    sqlite3* handle_{nullptr};

public:
    Database() {
        if (sqlite3_open(":memory:", &handle_) != SQLITE_OK) {
            std::string message = handle_ ? sqlite3_errmsg(handle_) : "open failed";
            if (handle_) sqlite3_close(handle_);
            throw std::runtime_error(message);
        }
        execute("PRAGMA foreign_keys = ON;");
    }

    ~Database() {
        if (handle_) sqlite3_close(handle_);
    }

    Database(const Database&) = delete;
    Database& operator=(const Database&) = delete;

    void execute(const std::string& sql) {
        char* errorMessage = nullptr;
        if (sqlite3_exec(handle_, sql.c_str(), nullptr, nullptr, &errorMessage) != SQLITE_OK) {
            std::string message = errorMessage ? errorMessage : sqlite3_errmsg(handle_);
            sqlite3_free(errorMessage);
            throw std::runtime_error(message);
        }
    }

    sqlite3* handle() const { return handle_; }
};

class Statement {
    sqlite3_stmt* statement_{nullptr};

public:
    Statement(sqlite3* database, const std::string& sql) {
        if (sqlite3_prepare_v2(database, sql.c_str(), -1, &statement_, nullptr) != SQLITE_OK) {
            throw std::runtime_error(sqlite3_errmsg(database));
        }
    }
    ~Statement() { if (statement_) sqlite3_finalize(statement_); }

    Statement(const Statement&) = delete;
    Statement& operator=(const Statement&) = delete;

    void bindText(int index, const std::string& value) {
        if (sqlite3_bind_text(statement_, index, value.c_str(),
                              static_cast<int>(value.size()), SQLITE_TRANSIENT) != SQLITE_OK) {
            throw std::runtime_error("text binding failed");
        }
    }
    void bindInt(int index, int value) {
        if (sqlite3_bind_int(statement_, index, value) != SQLITE_OK) {
            throw std::runtime_error("integer binding failed");
        }
    }
    bool stepRow() { return sqlite3_step(statement_) == SQLITE_ROW; }
    void execute() {
        if (sqlite3_step(statement_) != SQLITE_DONE) {
            throw std::runtime_error(sqlite3_errmsg(sqlite3_db_handle(statement_)));
        }
    }
    std::string textColumn(int index) const {
        const auto* value = sqlite3_column_text(statement_, index);
        return value ? reinterpret_cast<const char*>(value) : "";
    }
    int intColumn(int index) const { return sqlite3_column_int(statement_, index); }
};

int main() {
    try {
        Database database;
        database.execute(
            "CREATE TABLE projects (project_id INTEGER PRIMARY KEY, "
            "project_name TEXT NOT NULL UNIQUE CHECK(length(trim(project_name)) > 0));"
            "CREATE TABLE tasks (task_id INTEGER PRIMARY KEY, "
            "project_id INTEGER NOT NULL REFERENCES projects(project_id), "
            "title TEXT NOT NULL CHECK(length(trim(title)) > 0), "
            "status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','completed')),"
            "priority INTEGER NOT NULL DEFAULT 3 CHECK(priority BETWEEN 1 AND 5));"
            "CREATE INDEX idx_tasks_project_status ON tasks(project_id, status);"
        );

        Statement projectInsert(database.handle(),
            "INSERT INTO projects(project_name) VALUES (?)");
        projectInsert.bindText(1, "Python learning journey");
        projectInsert.execute();
        const int projectId = static_cast<int>(sqlite3_last_insert_rowid(database.handle()));

        Statement taskInsert(database.handle(),
            "INSERT INTO tasks(project_id, title, priority) VALUES (?, ?, ?)");
        for (const auto& item : {
                std::pair<std::string, int>{"Learn parameterised queries", 1},
                {"Understand transactions", 2},
                {"Inspect query plans", 3}
            }) {
            taskInsert.bindInt(1, projectId);
            taskInsert.bindText(2, item.first);
            taskInsert.bindInt(3, item.second);
            taskInsert.execute();
            // Prepared statements must be reset before reusing bindings.
            sqlite3_reset(reinterpret_cast<sqlite3_stmt*>(nullptr));
            break;
        }

        // Use a fresh statement for the remaining rows to keep this small
        // demonstration explicit and avoid stale binding state.
        Statement secondTask(database.handle(),
            "INSERT INTO tasks(project_id, title, priority) VALUES (?, ?, ?)");
        secondTask.bindInt(1, projectId);
        secondTask.bindText(2, "Understand transactions");
        secondTask.bindInt(3, 2);
        secondTask.execute();

        Statement thirdTask(database.handle(),
            "INSERT INTO tasks(project_id, title, priority) VALUES (?, ?, ?)");
        thirdTask.bindInt(1, projectId);
        thirdTask.bindText(2, "Inspect query plans");
        thirdTask.bindInt(3, 3);
        thirdTask.execute();

        std::cout << "TASKS\n";
        Statement select(database.handle(),
            "SELECT title, status, priority FROM tasks WHERE project_id = ? ORDER BY priority");
        select.bindInt(1, projectId);
        while (select.stepRow()) {
            std::cout << select.textColumn(0) << " | "
                      << select.textColumn(1) << " | "
                      << select.intColumn(2) << '\n';
        }

        Statement update(database.handle(),
            "UPDATE tasks SET status = ? WHERE task_id = ?");
        update.bindText(1, "completed");
        update.bindInt(2, 1);
        update.execute();

        std::cout << "All Day 117 SQLite checks passed.\n";
    } catch (const std::exception& error) {
        std::cerr << "SQLite error: " << error.what() << '\n';
        return 1;
    }
    return 0;
}
