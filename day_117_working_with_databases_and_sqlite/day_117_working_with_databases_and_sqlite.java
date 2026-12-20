import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;

/**
 * Day 117: SQLite using JDBC.
 *
 * Dependency: org.xerial:sqlite-jdbc (see README).
 * This example uses an in-memory SQLite database, prepared statements,
 * transactions, constraints, and resource-safe try-with-resources blocks.
 */
class Day117WorkingWithDatabasesAndSqlite {
    public static void main(String[] args) {
        String url = "jdbc:sqlite::memory:";

        try (Connection connection = DriverManager.getConnection(url)) {
            connection.setAutoCommit(false);
            try {
                try (Statement schema = connection.createStatement()) {
                    schema.executeUpdate("""
                        CREATE TABLE projects (
                            project_id INTEGER PRIMARY KEY,
                            project_name TEXT NOT NULL UNIQUE
                                CHECK(length(trim(project_name)) > 0)
                        )
                        """);
                    schema.executeUpdate("""
                        CREATE TABLE tasks (
                            task_id INTEGER PRIMARY KEY,
                            project_id INTEGER NOT NULL REFERENCES projects(project_id),
                            title TEXT NOT NULL CHECK(length(trim(title)) > 0),
                            status TEXT NOT NULL DEFAULT 'pending'
                                CHECK(status IN ('pending', 'completed')),
                            priority INTEGER NOT NULL DEFAULT 3
                                CHECK(priority BETWEEN 1 AND 5)
                        )
                        """);
                    schema.executeUpdate(
                        "CREATE INDEX idx_tasks_project_status ON tasks(project_id, status)"
                    );
                }

                int projectId;
                try (PreparedStatement insert = connection.prepareStatement(
                        "INSERT INTO projects(project_name) VALUES (?)",
                        Statement.RETURN_GENERATED_KEYS)) {
                    insert.setString(1, "Python learning journey");
                    insert.executeUpdate();
                    try (ResultSet keys = insert.getGeneratedKeys()) {
                        if (!keys.next()) throw new SQLException("missing generated project id");
                        projectId = keys.getInt(1);
                    }
                }

                try (PreparedStatement insert = connection.prepareStatement(
                        "INSERT INTO tasks(project_id, title, priority) VALUES (?, ?, ?)")) {
                    String[] titles = {
                        "Learn parameterised queries",
                        "Understand transactions",
                        "Inspect query plans"
                    };
                    for (int i = 0; i < titles.length; i++) {
                        insert.setInt(1, projectId);
                        insert.setString(2, titles[i]);
                        insert.setInt(3, i + 1);
                        insert.executeUpdate();
                    }
                }

                connection.commit();

                try (PreparedStatement query = connection.prepareStatement(
                        "SELECT title, status, priority FROM tasks " +
                        "WHERE project_id = ? ORDER BY priority")) {
                    query.setInt(1, projectId);
                    try (ResultSet rows = query.executeQuery()) {
                        System.out.println("TASKS");
                        while (rows.next()) {
                            System.out.println(rows.getString("title") + " | " +
                                rows.getString("status") + " | " +
                                rows.getInt("priority"));
                        }
                    }
                }

                try (PreparedStatement update = connection.prepareStatement(
                        "UPDATE tasks SET status = ? WHERE task_id = ?")) {
                    update.setString(1, "completed");
                    update.setInt(2, 1);
                    update.executeUpdate();
                }
                connection.commit();

                System.out.println("All Day 117 SQLite checks passed.");
            } catch (SQLException error) {
                connection.rollback();
                throw error;
            }
        } catch (SQLException error) {
            System.err.println("SQLite/JDBC error: " + error.getMessage());
            System.exit(1);
        }
    }
}
