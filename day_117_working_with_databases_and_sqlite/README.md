# Day 117: Working with Databases and SQLite

## 1. Learning objective

SQLite is a lightweight relational database engine that stores a database in a file or in memory. It is useful for learning SQL, prototypes, desktop software, embedded systems, and applications that do not require a separate database server.

This day demonstrates table creation, constraints, relationships, CRUD operations, prepared statements, transactions, and indexes.

## 2. Database design

The example contains two tables:

- projects stores a project name.
- tasks stores work items belonging to a project.

The tasks table has a foreign key to projects, a status constraint, a positive priority range, and a creation timestamp.

A primary key identifies each row. A foreign key protects the relationship between tasks and projects. NOT NULL and CHECK constraints reject invalid records. A unique constraint prevents duplicate project names.

## 3. CRUD operations

CRUD means Create, Read, Update, and Delete.

| Operation | SQL | Example |
|---|---|---|
| Create | INSERT | Add a task |
| Read | SELECT | List pending tasks |
| Update | UPDATE | Mark a task completed |
| Delete | DELETE | Remove a task |

The language examples demonstrate create, read, and update operations. Deleting data should be deliberate because it may remove information needed for audit or history.

## 4. Parameterised queries

Do not construct SQL by concatenating user input. Use prepared statements with bound parameters.

Python uses question-mark placeholders with sqlite3. JavaScript's better-sqlite3 uses prepared statements. C++ uses sqlite3_prepare_v2 and binding functions. Java uses JDBC PreparedStatement.

Parameter binding keeps input separate from SQL syntax and protects against SQL injection for values.

## 5. Transactions

A transaction groups several changes into one logical unit. The changes are committed together or rolled back together.

The Python and Java examples show rollback behaviour or commit boundaries. SQLite supports ACID transactions. Keep transactions short to reduce lock contention, and handle failures explicitly.

## 6. Indexes and query plans

An index can speed up searches and joins when the query filters on indexed columns. The example creates an index on project_id and status.

Indexes consume storage and add work to INSERT, UPDATE, and DELETE operations. Use EXPLAIN QUERY PLAN to inspect how SQLite intends to execute a query rather than adding indexes without measuring.

## 7. Run the examples

### Python

Python includes sqlite3 in the standard library:

    python day_117_working_with_databases_and_sqlite.py

### JavaScript

Install the native SQLite package:

    npm install better-sqlite3
    node day_117_working_with_databases_and_sqlite.js

### C++17

Install SQLite development headers and library, then compile:

    g++ -std=c++17 -Wall -Wextra day_117_working_with_databases_and_sqlite.cpp -lsqlite3 -o day117

The program links to the SQLite C library.

### Java 17

Add the SQLite JDBC driver (org.xerial:sqlite-jdbc) to the project classpath. Then compile the source file and run the Day117WorkingWithDatabasesAndSqlite class. The driver is an external dependency; it is not bundled with the JDK.

### SQL

Install the SQLite command-line tool and run:

    sqlite3 day117.db < day_117_working_with_databases_and_sqlite.sql

The SQL file uses SQLite dialect features and is not a PostgreSQL script.

## 8. Security and reliability

- Bind user input through prepared statements.
- Enable and verify foreign-key enforcement.
- Use constraints to protect data rules.
- Keep transactions short.
- Back up database files before destructive migrations.
- Store database files with appropriate file-system permissions.
- Avoid storing credentials or sensitive fields in plain text.
- Handle busy/locked errors with a deliberate retry policy.
- Close connections and statements when finished.

SQLite is not automatically the right choice for every multi-user server. Database selection should consider concurrency, operational requirements, write volume, replication, and deployment needs.

## 9. Learning outcomes

After Day 117, you should be able to design a small relational schema, use SQLite from Python, write prepared queries, manage transactions, understand foreign keys and constraints, create an index, and inspect a query plan.
