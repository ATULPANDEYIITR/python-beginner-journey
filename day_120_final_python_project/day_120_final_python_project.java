import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.List;

/**
 * Day 120: Final project - SQLite Learning Progress Tracker.
 *
 * Dependency: org.xerial:sqlite-jdbc.
 * Commands: init, list, complete DAY, note DAY TEXT, stats.
 */
class Day120FinalPythonProject {
    record DaySeed(int number, String topic) {}

    static final List<DaySeed> SEED_DAYS = List.of(
        new DaySeed(108, "Method Resolution Order and Descriptors"),
        new DaySeed(109, "Introduction to Testing"),
        new DaySeed(110, "Unit Testing with unittest"),
        new DaySeed(111, "Testing with pytest"),
        new DaySeed(112, "Mocking, Debugging, and Logging"),
        new DaySeed(113, "Writing Clean Python Code"),
        new DaySeed(114, "Python Project Structure"),
        new DaySeed(115, "Common Software Design Patterns"),
        new DaySeed(116, "Working with APIs"),
        new DaySeed(117, "Working with Databases and SQLite"),
        new DaySeed(118, "Threads, Processes, and Concurrent Programming"),
        new DaySeed(119, "Asynchronous Python with asyncio"),
        new DaySeed(120, "Final Python Project")
    );

    static void createSchema(Connection connection) throws SQLException {
        try (Statement statement = connection.createStatement()) {
            statement.execute("""
                CREATE TABLE IF NOT EXISTS learning_day (
                    day_number INTEGER PRIMARY KEY CHECK(day_number BETWEEN 1 AND 120),
                    topic TEXT NOT NULL CHECK(length(trim(topic)) > 0),
                    status TEXT NOT NULL DEFAULT 'planned'
                        CHECK(status IN ('planned','in_progress','completed')),
                    notes TEXT NOT NULL DEFAULT '',
                    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
                    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
                )
                """);
            statement.execute("""
                CREATE TABLE IF NOT EXISTS activity_log (
                    activity_id INTEGER PRIMARY KEY,
                    day_number INTEGER NOT NULL REFERENCES learning_day(day_number),
                    action TEXT NOT NULL CHECK(action IN ('initialised','completed','note_added')),
                    detail TEXT NOT NULL DEFAULT '',
                    recorded_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
                )
                """);
            statement.execute(
                "CREATE INDEX IF NOT EXISTS idx_learning_day_status " +
                "ON learning_day(status, day_number)"
            );
        }
    }

    static void seed(Connection connection) throws SQLException {
        try (PreparedStatement insert = connection.prepareStatement(
                "INSERT OR IGNORE INTO learning_day(day_number, topic) VALUES (?, ?)")) {
            for (DaySeed day : SEED_DAYS) {
                insert.setInt(1, day.number());
                insert.setString(2, day.topic());
                insert.executeUpdate();
            }
        }
    }

    static void markComplete(Connection connection, int day) throws SQLException {
        connection.setAutoCommit(false);
        try {
            int changed;
            try (PreparedStatement update = connection.prepareStatement(
                    "UPDATE learning_day SET status='completed', " +
                    "updated_at=CURRENT_TIMESTAMP WHERE day_number=?")) {
                update.setInt(1, day);
                changed = update.executeUpdate();
            }
            if (changed != 1) throw new IllegalArgumentException("day does not exist");

            try (PreparedStatement log = connection.prepareStatement(
                    "INSERT INTO activity_log(day_number, action, detail) " +
                    "VALUES (?, 'completed', 'Marked completed from CLI')")) {
                log.setInt(1, day);
                log.executeUpdate();
            }
            connection.commit();
        } catch (SQLException | RuntimeException error) {
            connection.rollback();
            throw error;
        } finally {
            connection.setAutoCommit(true);
        }
    }

    static void addNote(Connection connection, int day, String note) throws SQLException {
        if (note == null || note.isBlank()) {
            throw new IllegalArgumentException("note cannot be empty");
        }
        connection.setAutoCommit(false);
        try {
            int changed;
            try (PreparedStatement update = connection.prepareStatement(
                    "UPDATE learning_day SET notes=CASE WHEN notes='' THEN ? " +
                    "ELSE notes || char(10) || ? END, updated_at=CURRENT_TIMESTAMP " +
                    "WHERE day_number=?")) {
                update.setString(1, note.trim());
                update.setString(2, note.trim());
                update.setInt(3, day);
                changed = update.executeUpdate();
            }
            if (changed != 1) throw new IllegalArgumentException("day does not exist");

            try (PreparedStatement log = connection.prepareStatement(
                    "INSERT INTO activity_log(day_number, action, detail) " +
                    "VALUES (?, 'note_added', ?)")) {
                log.setInt(1, day);
                log.setString(2, note.trim());
                log.executeUpdate();
            }
            connection.commit();
        } catch (SQLException | RuntimeException error) {
            connection.rollback();
            throw error;
        } finally {
            connection.setAutoCommit(true);
        }
    }

    static void listDays(Connection connection) throws SQLException {
        try (Statement statement = connection.createStatement();
             ResultSet rows = statement.executeQuery(
                 "SELECT day_number, topic, status, notes " +
                 "FROM learning_day ORDER BY day_number")) {
            while (rows.next()) {
                System.out.printf(
                    "Day %03d | %-11s | %s%n",
                    rows.getInt("day_number"),
                    rows.getString("status"),
                    rows.getString("topic")
                );
                String notes = rows.getString("notes");
                if (!notes.isEmpty()) System.out.println("  Notes: " + notes);
            }
        }
    }

    static void printStats(Connection connection) throws SQLException {
        try (Statement statement = connection.createStatement();
             ResultSet rows = statement.executeQuery(
                 "SELECT COUNT(*) AS total, " +
                 "SUM(CASE WHEN status='completed' THEN 1 ELSE 0 END) AS completed " +
                 "FROM learning_day")) {
            rows.next();
            int total = rows.getInt("total");
            int completed = rows.getInt("completed");
            double percentage = total == 0 ? 0 : 100.0 * completed / total;
            System.out.println("Completed: " + completed + "/" + total);
            System.out.printf("Progress: %.2f%%%n", percentage);
        }
    }

    public static void main(String[] args) {
        String command = args.length > 0 ? args[0] : "list";
        try (Connection connection =
                 DriverManager.getConnection("jdbc:sqlite:learning_progress_java.db")) {
            createSchema(connection);
            seed(connection);

            switch (command) {
                case "init" -> System.out.println("Database initialised. Seeded Days 108-120.");
                case "list" -> listDays(connection);
                case "complete" -> {
                    if (args.length < 2) throw new IllegalArgumentException("provide day number");
                    markComplete(connection, Integer.parseInt(args[1]));
                    System.out.println("Day marked as completed.");
                }
                case "note" -> {
                    if (args.length < 3) throw new IllegalArgumentException("provide day and note");
                    addNote(connection, Integer.parseInt(args[1]),
                        String.join(" ", java.util.Arrays.copyOfRange(args, 2, args.length)));
                    System.out.println("Note added.");
                }
                case "stats" -> printStats(connection);
                default -> throw new IllegalArgumentException(
                    "use init, list, complete DAY, note DAY TEXT, or stats"
                );
            }
        } catch (Exception error) {
            System.err.println("Tracker error: " + error.getMessage());
            System.exit(1);
        }
    }
}
