import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Day 114: Java 17 project layout and safe scaffold generation.
 *
 * Preview: java Day114PythonProjectStructure
 * Create:  java Day114PythonProjectStructure --create [target-directory]
 *
 * The default mode is a dry run. Existing non-empty directories are not
 * modified, which prevents accidental replacement of a developer's files.
 */
class Day114PythonProjectStructure {
    static final Map<String, String> FILES = new LinkedHashMap<>();

    static {
        FILES.put("src/main/java/example/App.java",
            "package example;\npublic class App { public static void main(String[] args) { System.out.println(\"Application ready\"); } }\n");
        FILES.put("src/test/java/example/AppTest.java",
            "package example;\n// Add unit tests with JUnit 5 in this directory.\n");
        FILES.put("docs/architecture.md",
            "# Architecture\n\nKeep production code, tests, documentation, and migrations separate.\n");
        FILES.put("db/migrations/001_initial.sql",
            "CREATE TABLE IF NOT EXISTS application_status (status_id INTEGER PRIMARY KEY, status_name VARCHAR(100) NOT NULL UNIQUE);\n");
        FILES.put("pom.xml",
            "<project><modelVersion>4.0.0</modelVersion><groupId>example</groupId><artifactId>sample-app</artifactId><version>1.0.0</version></project>\n");
        FILES.put(".gitignore", "target/\n*.class\n.env\n");
        FILES.put("README.md", "# Sample Java application\n\nBuild with Maven and run the application entry point.\n");
    }

    static void buildProject(Path target, boolean create) throws IOException {
        if (Files.exists(target)) {
            if (!Files.isDirectory(target)) {
                throw new IOException("target exists and is not a directory");
            }
            try (var children = Files.list(target)) {
                if (children.findAny().isPresent()) {
                    throw new IOException("refusing to overwrite a non-empty directory");
                }
            }
        }

        if (!create) {
            System.out.println("DRY RUN: planned files");
            FILES.keySet().forEach(path -> System.out.println("  " + path));
            System.out.println(FILES.size() + " files would be created.");
            return;
        }

        Files.createDirectories(target);
        for (Map.Entry<String, String> file : FILES.entrySet()) {
            Path destination = target.resolve(file.getKey());
            Files.createDirectories(destination.getParent());
            Files.writeString(destination, file.getValue());
        }
        System.out.println("Created " + FILES.size() + " files under " + target.toAbsolutePath());
    }

    public static void main(String[] args) {
        try {
            boolean create = args.length > 0 && args[0].equals("--create");
            int targetIndex = create ? 1 : 0;
            Path target = args.length > targetIndex
                ? Path.of(args[targetIndex])
                : Path.of("sample_project");
            buildProject(target, create);
        } catch (Exception error) {
            System.err.println("Project creation failed: " + error.getMessage());
            System.exit(1);
        }
    }
}
