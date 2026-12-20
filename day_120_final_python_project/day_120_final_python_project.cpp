// Day 120: Final project - SQLite Learning Progress Tracker.
// Dependency: SQLite development library.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -lsqlite3 -o day120
//
// Commands:
//   ./day120 init
//   ./day120 list
//   ./day120 complete 108
//   ./day120 note 108 "Reviewed descriptors"
//   ./day120 stats
//
// The example uses prepared statements, constraints, transactions, and an
// activity log. The database file is learning_progress_cpp.db.

#include <sqlite3.h>

#include <iomanip>
#include <iostream>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

struct DaySeed {
    int number;
    const char* topic;
};

const std::vector<DaySeed> seedDays{
    {108, "Method Resolution Order and Descriptors"},
    {109, "Introduction to Testing"},
    {110, "Unit Testing with unittest"},
    {111, "Testing with pytest"},
    {112, "Mocking, Debugging, and Logging"},
    {113, "Writing Clean Python Code"},
    {114, "Python Project Structure"},
    {115, "Common Software Design Patterns"},
    {116, "Working with APIs"},
    {117, "Working with Databases and SQLite"},
    {118, "Threads, Processes, and Concurrent Programming"},
    {119, "Asynchronous Python with asyncio"},
    {120, "Final Python Project"}
};

class Database {
    sqlite3* db_{nullptr};

public:
    explicit Database(const std::string& path) {
        if (sqlite3_open(path.c_str(), &db_) != SQLITE_OK) {
            std::string message = db_ ? sqlite3_errmsg(db_) : "database open failed";
            if (db_) sqlite3_close(db_);
            db_ = nullptr;
            throw std::runtime_error(message);
        }
        execute("PRAGMA foreign_keys = ON;");
    }
    ~Database() { if (db_) sqlite3_close(db_); }
    Database(const Database&) = delete;
    Database& operator=(const Database&) = delete;

    sqlite3* get() const { return db_; }

    void execute(const std::string& sql) {
        char* errorMessage = nullptr;
        if (sqlite3_exec(db_, sql.c_str(), nullptr, nullptr, &errorMessage) != SQLITE_OK) {
            std::string message = errorMessage ? errorMessage : sqlite3_errmsg(db_);
            sqlite3_free(errorMessage);
            throw std::runtime_error(message);
        }
    }
};

class Statement {
    sqlite3_stmt* statement_{nullptr};

public:
    Statement(sqlite3* db, const std::string& sql) {
        if (sqlite3_prepare_v2(db, sql.c_str(), -1, &statement_, nullptr) != SQLITE_OK) {
            throw std::runtime_error(sqlite3_errmsg(db));
        }
    }
    ~Statement() { if (statement_) sqlite3_finalize(statement_); }
    Statement(const Statement&) = delete;
    Statement& operator=(const Statement&) = delete;

    void bindInt(int index, int value) {
        if (sqlite3_bind_int(statement_, index, value) != SQLITE_OK) {
            throw std::runtime_error("integer binding failed");
        }
    }
    void bindText(int index, const std::string& value) {
        if (sqlite3_bind_text(statement_, index, value.c_str(),
                              static_cast<int>(value.size()), SQLITE_TRANSIENT) != SQLITE_OK) {
            throw std::runtime_error("text binding failed");
        }
    }
    bool next() {
        const int result = sqlite3_step(statement_);
        if (result == SQLITE_ROW) return true;
        if (result == SQLITE_DONE) return false;
        throw std::runtime_error(sqlite3_errmsg(sqlite3_db_handle(statement_)));
    }
    void run() {
        if (sqlite3_step(statement_) != SQLITE_DONE) {
            throw std::runtime_error(sqlite3_errmsg(sqlite3_db_handle(statement_)));
        }
    }
    int intColumn(int index) const { return sqlite3_column_int(statement_, index); }
    std::string textColumn(int index) const {
        const auto* value = sqlite3_column_text(statement_, index);
        return value ? reinterpret_cast<const char*>(value) : "";
    }
};

void initialize(Database& database) {
    database.execute(
        "CREATE TABLE IF NOT EXISTS learning_day ("
        "day_number INTEGER PRIMARY KEY CHECK(day_number BETWEEN 1 AND 120),"
        "topic TEXT NOT NULL CHECK(length(trim(topic)) > 0),"
        "status TEXT NOT NULL DEFAULT 'planned' "
        "CHECK(status IN ('planned','in_progress','completed')),"
        "notes TEXT NOT NULL DEFAULT '',"
        "created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,"
        "updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);"
        "CREATE TABLE IF NOT EXISTS activity_log ("
        "activity_id INTEGER PRIMARY KEY,"
        "day_number INTEGER NOT NULL REFERENCES learning_day(day_number),"
        "action TEXT NOT NULL CHECK(action IN ('initialised','completed','note_added')),"
        "detail TEXT NOT NULL DEFAULT '',"
        "recorded_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);"
        "CREATE INDEX IF NOT EXISTS idx_learning_day_status "
        "ON learning_day(status, day_number);"
    );

    database.execute("BEGIN;");
    try {
        for (const auto& day : seedDays) {
            Statement insert(database.get(),
                "INSERT OR IGNORE INTO learning_day(day_number, topic) VALUES (?, ?)");
            insert.bindInt(1, day.number);
            insert.bindText(2, day.topic);
            insert.run();
        }
        database.execute("COMMIT;");
    } catch (...) {
        database.execute("ROLLBACK;");
        throw;
    }
}

void markComplete(Database& database, int dayNumber) {
    database.execute("BEGIN;");
    try {
        Statement update(database.get(),
            "UPDATE learning_day SET status='completed', updated_at=CURRENT_TIMESTAMP "
            "WHERE day_number=?");
        update.bindInt(1, dayNumber);
        update.run();
        if (sqlite3_changes(database.get()) != 1) {
            throw std::runtime_error("day does not exist");
        }

        Statement log(database.get(),
            "INSERT INTO activity_log(day_number, action, detail) "
            "VALUES (?, 'completed', 'Marked completed from CLI')");
        log.bindInt(1, dayNumber);
        log.run();
        database.execute("COMMIT;");
    } catch (...) {
        database.execute("ROLLBACK;");
        throw;
    }
}

void addNote(Database& database, int dayNumber, const std::string& note) {
    if (note.empty()) throw std::invalid_argument("note cannot be empty");
    database.execute("BEGIN;");
    try {
        Statement update(database.get(),
            "UPDATE learning_day SET notes=CASE WHEN notes='' THEN ? "
            "ELSE notes || char(10) || ? END, updated_at=CURRENT_TIMESTAMP "
            "WHERE day_number=?");
        update.bindText(1, note);
        update.bindText(2, note);
        update.bindInt(3, dayNumber);
        update.run();
        if (sqlite3_changes(database.get()) != 1) {
            throw std::runtime_error("day does not exist");
        }

        Statement log(database.get(),
            "INSERT INTO activity_log(day_number, action, detail) "
            "VALUES (?, 'note_added', ?)");
        log.bindInt(1, dayNumber);
        log.bindText(2, note);
        log.run();
        database.execute("COMMIT;");
    } catch (...) {
        database.execute("ROLLBACK;");
        throw;
    }
}

void listDays(Database& database) {
    Statement query(database.get(),
        "SELECT day_number, topic, status, notes FROM learning_day ORDER BY day_number");
    while (query.next()) {
        std::cout << "Day " << std::setw(3) << std::setfill('0')
                  << query.intColumn(0) << " | "
                  << std::setw(11) << std::left << query.textColumn(2)
                  << " | " << query.textColumn(1) << '\n';
        if (!query.textColumn(3).empty()) {
            std::cout << "  Notes: " << query.textColumn(3) << '\n';
        }
    }
}

void printStats(Database& database) {
    Statement query(database.get(),
        "SELECT COUNT(*), SUM(CASE WHEN status='completed' THEN 1 ELSE 0 END) "
        "FROM learning_day");
    if (!query.next()) throw std::runtime_error("statistics query returned no row");
    const int total = query.intColumn(0);
    const int completed = query.intColumn(1);
    const double percentage = total ? 100.0 * completed / total : 0.0;
    std::cout << "Completed: " << completed << "/" << total << '\n'
              << "Progress: " << std::fixed << std::setprecision(2)
              << percentage << "%\n";
}

int main(int argc, char* argv[]) {
    try {
        const std::string command = argc > 1 ? argv[1] : "list";
        Database database("learning_progress_cpp.db");
        initialize(database);

        if (command == "init") {
            std::cout << "Database initialised. Seeded Days 108-120.\n";
        } else if (command == "list") {
            listDays(database);
        } else if (command == "complete" && argc >= 3) {
            markComplete(database, std::stoi(argv[2]));
            std::cout << "Day marked as completed.\n";
        } else if (command == "note" && argc >= 4) {
            std::ostringstream note;
            for (int index = 3; index < argc; ++index) {
                if (index > 3) note << ' ';
                note << argv[index];
            }
            addNote(database, std::stoi(argv[2]), note.str());
            std::cout << "Note added.\n";
        } else if (command == "stats") {
            printStats(database);
        } else {
            throw std::invalid_argument("use init, list, complete DAY, note DAY TEXT, or stats");
        }
    } catch (const std::exception& error) {
        std::cerr << "Tracker error: " << error.what() << '\n';
        return 1;
    }
    return 0;
}
