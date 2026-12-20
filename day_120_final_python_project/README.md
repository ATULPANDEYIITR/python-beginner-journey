# Day 120: Final Python Project - Learning Progress Tracker

## 1. Project overview

The final project combines the ideas from the 120-day journey into a small command-line Learning Progress Tracker backed by SQLite.

The application stores learning-day topics, completion status, notes, timestamps, and an activity history. It demonstrates data modelling, input validation, prepared statements, transactions, command-line arguments, and reporting.

The Python implementation is the primary project. JavaScript, C++17, Java 17, and SQL provide equivalent learning exercises using SQLite.

## 2. Features

- Initialise a database and seed Days 108-120.
- List all available learning days.
- Filter days by status in the Python version.
- Mark a day as completed.
- Append a study note to a day.
- Display total days, completed days, and completion percentage.
- Record completion and note events in an activity log.
- Preserve existing user progress when the seed operation is run again.
- Reject invalid day numbers, empty topics, and invalid statuses through validation and database constraints.

The seed operation uses INSERT OR IGNORE. It does not overwrite an existing status or notes.

## 3. Database design

### learning_day

| Column | Purpose |
|---|---|
| day_number | Primary key from 1 through 120 |
| topic | Learning topic |
| status | planned, in_progress, or completed |
| notes | User's learning notes |
| created_at | Record creation timestamp |
| updated_at | Last update timestamp |

### activity_log

The activity log stores an event whenever a day is marked complete or a note is added. The foreign key links every activity to a learning day.

### Index

The index on status and day_number supports progress filters and ordered listing.

## 4. Run the Python application

Python includes sqlite3, so no external database package is required.

Initialise the database:

    python day_120_final_python_project.py init

List learning days:

    python day_120_final_python_project.py list

Mark Day 108 complete:

    python day_120_final_python_project.py complete 108

Add a note:

    python day_120_final_python_project.py note 108 "Reviewed MRO and descriptor examples"

Display progress:

    python day_120_final_python_project.py stats

Run the automated self-test:

    python day_120_final_python_project.py self-test

The default database file is learning_progress.db. It is created in the current working directory. The Python version also supports a custom database path using the --db option before the command.

Example:

    python day_120_final_python_project.py --db my_progress.db init

## 5. JavaScript implementation

Install the SQLite package:

    npm install better-sqlite3

Run:

    node day_120_final_python_project.js init
    node day_120_final_python_project.js list
    node day_120_final_python_project.js complete 108
    node day_120_final_python_project.js note 108 "Reviewed descriptors"
    node day_120_final_python_project.js stats
    node day_120_final_python_project.js self-test

The JavaScript application stores its database in learning_progress.db in the current working directory.

## 6. C++17 implementation

Install the SQLite development library and header file. Compile:

    g++ -std=c++17 -Wall -Wextra -pedantic day_120_final_python_project.cpp -lsqlite3 -o day120

Run:

    ./day120 init
    ./day120 list
    ./day120 complete 108
    ./day120 note 108 "Reviewed descriptors"
    ./day120 stats

On Windows, link the compiler to an installed SQLite library and adjust the executable extension.

## 7. Java 17 implementation

The Java implementation uses JDBC. Add the org.xerial:sqlite-jdbc driver to the project classpath before compiling and running.

The application commands are:

    java Day120FinalPythonProject init
    java Day120FinalPythonProject list
    java Day120FinalPythonProject complete 108
    java Day120FinalPythonProject note 108 "Reviewed descriptors"
    java Day120FinalPythonProject stats

The Java implementation stores its data in learning_progress_java.db.

## 8. SQL implementation

The SQL file uses SQLite syntax. Run:

    sqlite3 learning_progress.db < day_120_final_python_project.sql

The script creates the two tables, the index, inserts the final 13 topics without overwriting existing progress, creates a progress-summary view, and displays the seeded records.

## 9. Architecture and design decisions

The project separates the data-access operations from the command-line interface. The LearningTracker class owns the SQLite connection and exposes operations with clear inputs and outputs.

Transactions group the status update and activity-log insert. If either operation fails, the transaction is rolled back so the application does not record a completion without its corresponding activity entry.

Prepared statements bind values rather than placing user input directly into SQL strings. Constraints remain in the database as a second validation boundary.

## 10. Validation and testing

The Python self-test uses a temporary database. It verifies initialisation, completion, note storage, progress statistics, filtering, rejection of an unknown day, and rejection of an empty note.

For further testing, add cases for repeated completion, multiple notes, duplicate seed runs, an invalid status, a database file that cannot be opened, and interrupted writes.

## 11. Security and reliability

- Use parameterised statements for every user-supplied value.
- Keep database files out of public source control when they contain personal notes.
- Back up the database before destructive changes.
- Keep the activity log free of sensitive data.
- Preserve transactions around logically related updates.
- Validate day numbers before reporting success.
- Close database connections after commands finish.
- Do not treat a successful SQL statement as proof that the complete workflow succeeded.

## 12. Future enhancements

The tracker can be extended with a web interface, a REST API, export to CSV or JSON, weekly progress reports, reminders, topic search, Git commit links, a test suite, and support for all 120 days from the complete curriculum schedule.

A production version should also use database migrations, configuration management, structured logging, automated backups, and explicit error handling for concurrent updates.

## 13. Learning outcomes

After completing Day 120, you should be able to design a small end-to-end application, create a relational schema, implement CRUD operations, use transactions and prepared statements, build a command-line interface, report progress, and organise a project so that it can be extended and tested.

**You have completed the 120-day Python learning journey.**
