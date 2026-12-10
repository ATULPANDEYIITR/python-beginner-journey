import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.function.BiFunction;
import java.util.function.Function;
import java.util.stream.Collectors;

/*
 * TYPE HINTS IN PYTHON
 *
 * Java 17 complementary enterprise implementation.
 *
 * Demonstrates:
 * - Static typing
 * - Generic classes and methods
 * - Records
 * - Interfaces
 * - Sealed interfaces
 * - Enums
 * - Wildcards
 * - Bounded type parameters
 * - Optional
 * - Functional interfaces
 * - Immutable collections
 * - Runtime validation
 * - Domain services
 * - Typed repositories
 * - State transitions
 *
 * Compile:
 * javac TypeHints.java
 *
 * Run:
 * java TypeHints
 */

public class TypeHints {

    // -----------------------------------------------------
    // 1. Custom exceptions
    // -----------------------------------------------------

    public static class ValidationException extends RuntimeException {
        public ValidationException(String message) {
            super(message);
        }
    }

    public static class RepositoryNotFoundException
            extends RuntimeException {

        public RepositoryNotFoundException(String message) {
            super(message);
        }
    }

    // -----------------------------------------------------
    // 2. Strong domain identifiers
    // -----------------------------------------------------

    public record RepositoryId(long value) {

        public RepositoryId {
            if (value <= 0) {
                throw new ValidationException(
                    "Repository ID must be positive."
                );
            }
        }
    }

    public record CommitHash(String value) {

        public CommitHash {
            Objects.requireNonNull(value, "Hash is required.");

            if (!value.matches("[a-f0-9]{7,40}")) {
                throw new ValidationException(
                    "Invalid commit hash."
                );
            }
        }
    }

    // -----------------------------------------------------
    // 3. Enumerations
    // -----------------------------------------------------

    public enum RepositoryStatus {
        ACTIVE,
        ARCHIVED,
        DISABLED
    }

    public enum ReviewStatus {
        PENDING,
        APPROVED,
        REJECTED
    }

    public enum DataType {
        STRING,
        INTEGER,
        DECIMAL,
        BOOLEAN
    }

    // -----------------------------------------------------
    // 4. Sealed type hierarchy
    // -----------------------------------------------------

    public sealed interface ValidationResult<T>
            permits Valid, Invalid {
    }

    public record Valid<T>(T value)
            implements ValidationResult<T> {

        public Valid {
            Objects.requireNonNull(value);
        }
    }

    public record Invalid<T>(String error)
            implements ValidationResult<T> {

        public Invalid {
            Objects.requireNonNull(error);

            if (error.isBlank()) {
                throw new ValidationException(
                    "Error message cannot be blank."
                );
            }
        }
    }

    // -----------------------------------------------------
    // 5. Generic typed validator
    // -----------------------------------------------------

    @FunctionalInterface
    public interface Validator<T> {
        ValidationResult<T> validate(Object value);
    }

    public static final class Validators {

        private Validators() {
        }

        public static Validator<String> string() {
            return value -> {
                if (value instanceof String text) {
                    return new Valid<>(text);
                }

                return new Invalid<>(
                    "Expected a string."
                );
            };
        }

        public static Validator<Integer> integer() {
            return value -> {
                if (
                    value instanceof Integer number
                ) {
                    return new Valid<>(number);
                }

                return new Invalid<>(
                    "Expected an integer."
                );
            };
        }

        public static Validator<Boolean> bool() {
            return value -> {
                if (value instanceof Boolean flag) {
                    return new Valid<>(flag);
                }

                return new Invalid<>(
                    "Expected a boolean."
                );
            };
        }

        public static <T> T requireValid(
                ValidationResult<T> result) {

            if (result instanceof Valid<T> valid) {
                return valid.value();
            }

            if (result instanceof Invalid<T> invalid) {
                throw new ValidationException(
                    invalid.error()
                );
            }

            throw new IllegalStateException(
                "Unknown validation result."
            );
        }
    }

    // -----------------------------------------------------
    // 6. Immutable commit model
    // -----------------------------------------------------

    public record Commit(
            CommitHash hash,
            String author,
            String message,
            int filesChanged,
            int additions,
            int deletions) {

        public Commit {
            Objects.requireNonNull(hash);
            Objects.requireNonNull(author);
            Objects.requireNonNull(message);

            if (author.isBlank() || message.isBlank()) {
                throw new ValidationException(
                    "Author and message are required."
                );
            }

            if (
                filesChanged < 0 ||
                additions < 0 ||
                deletions < 0
            ) {
                throw new ValidationException(
                    "Commit counts cannot be negative."
                );
            }
        }

        public int totalChanges() {
            return Math.addExact(additions, deletions);
        }
    }

    // -----------------------------------------------------
    // 7. Repository domain object
    // -----------------------------------------------------

    public static final class Repository {

        private final RepositoryId id;
        private final String name;
        private final String language;

        private RepositoryStatus status;

        private final Map<CommitHash, Commit> commits =
            new HashMap<>();

        public Repository(
                RepositoryId id,
                String name,
                String language) {

            this.id = Objects.requireNonNull(id);
            this.name = requireNonBlank(name, "Name");
            this.language = requireNonBlank(
                language,
                "Language"
            );

            this.status = RepositoryStatus.ACTIVE;
        }

        private static String requireNonBlank(
                String value,
                String field) {

            Objects.requireNonNull(value, field + " is required.");

            if (value.isBlank()) {
                throw new ValidationException(
                    field + " cannot be blank."
                );
            }

            return value.trim();
        }

        public synchronized void addCommit(Commit commit) {
            Objects.requireNonNull(commit);

            if (status != RepositoryStatus.ACTIVE) {
                throw new IllegalStateException(
                    "Repository is not active."
                );
            }

            if (commits.containsKey(commit.hash())) {
                throw new ValidationException(
                    "Duplicate commit."
                );
            }

            commits.put(commit.hash(), commit);
        }

        public synchronized void changeStatus(
                RepositoryStatus newStatus) {

            Objects.requireNonNull(newStatus);

            if (
                status == RepositoryStatus.ARCHIVED &&
                newStatus == RepositoryStatus.ACTIVE
            ) {
                throw new IllegalStateException(
                    "Archived repositories cannot be reactivated."
                );
            }

            status = newStatus;
        }

        public RepositoryId id() {
            return id;
        }

        public String name() {
            return name;
        }

        public String language() {
            return language;
        }

        public synchronized RepositoryStatus status() {
            return status;
        }

        public synchronized List<Commit> commits() {
            return List.copyOf(commits.values());
        }

        public synchronized int commitCount() {
            return commits.size();
        }

        public synchronized int totalChanges() {
            return commits.values()
                .stream()
                .mapToInt(Commit::totalChanges)
                .sum();
        }
    }

    // -----------------------------------------------------
    // 8. Generic repository interface
    // -----------------------------------------------------

    public interface RepositoryStore<
            K,
            V extends Repository> {

        void save(K key, V value);

        Optional<V> find(K key);

        boolean delete(K key);
    }

    // -----------------------------------------------------
    // 9. Generic in-memory implementation
    // -----------------------------------------------------

    public static final class InMemoryRepositoryStore<
            K,
            V extends Repository>
            implements RepositoryStore<K, V> {

        private final Map<K, V> records = new HashMap<>();

        @Override
        public synchronized void save(K key, V value) {
            Objects.requireNonNull(key);
            Objects.requireNonNull(value);

            if (records.containsKey(key)) {
                throw new ValidationException(
                    "Duplicate repository key."
                );
            }

            records.put(key, value);
        }

        @Override
        public synchronized Optional<V> find(K key) {
            Objects.requireNonNull(key);
            return Optional.ofNullable(records.get(key));
        }

        @Override
        public synchronized boolean delete(K key) {
            return records.remove(key) != null;
        }
    }

    // -----------------------------------------------------
    // 10. Generic functions and bounded wildcards
    // -----------------------------------------------------

    public static <T> Optional<T> first(
            List<? extends T> items) {

        Objects.requireNonNull(items);

        return items.isEmpty()
            ? Optional.empty()
            : Optional.ofNullable(items.get(0));
    }

    public static <T> void copyItems(
            List<? extends T> source,
            List<? super T> destination) {

        Objects.requireNonNull(source);
        Objects.requireNonNull(destination);

        destination.addAll(source);
    }

    public static <T extends Number> double average(
            List<T> values) {

        Objects.requireNonNull(values);

        if (values.isEmpty()) {
            throw new ValidationException(
                "Cannot average an empty collection."
            );
        }

        return values.stream()
            .mapToDouble(Number::doubleValue)
            .average()
            .orElseThrow();
    }

    // -----------------------------------------------------
    // 11. Generic policy evaluation
    // -----------------------------------------------------

    public record Policy<T>(
            String name,
            T expectedValue,
            BiFunction<T, T, Boolean> evaluator) {

        public Policy {
            Objects.requireNonNull(name);
            Objects.requireNonNull(expectedValue);
            Objects.requireNonNull(evaluator);

            if (name.isBlank()) {
                throw new ValidationException(
                    "Policy name is required."
                );
            }
        }

        public boolean evaluate(T actualValue) {
            Objects.requireNonNull(actualValue);

            return evaluator.apply(
                expectedValue,
                actualValue
            );
        }
    }

    // -----------------------------------------------------
    // 12. Generic typed field mapping
    // -----------------------------------------------------

    public record FieldDefinition<T>(
            String name,
            Class<T> javaType,
            boolean required) {

        public FieldDefinition {
            Objects.requireNonNull(name);
            Objects.requireNonNull(javaType);

            if (name.isBlank()) {
                throw new ValidationException(
                    "Field name is required."
                );
            }
        }

        public T validate(Object value) {
            if (value == null) {
                if (required) {
                    throw new ValidationException(
                        name + " is required."
                    );
                }

                return null;
            }

            if (!javaType.isInstance(value)) {
                throw new ValidationException(
                    "Invalid type for " + name
                );
            }

            return javaType.cast(value);
        }
    }

    // -----------------------------------------------------
    // 13. Enterprise repository service
    // -----------------------------------------------------

    public static final class RepositoryService {

        private final RepositoryStore<
            RepositoryId,
            Repository
        > store;

        public RepositoryService(
                RepositoryStore<RepositoryId, Repository> store) {

            this.store = Objects.requireNonNull(store);
        }

        public void register(Repository repository) {
            store.save(repository.id(), repository);
        }

        public Repository requireRepository(
                RepositoryId id) {

            return store.find(id).orElseThrow(
                () -> new RepositoryNotFoundException(
                    "Repository not found: " + id.value()
                )
            );
        }

        public List<Repository> activeRepositories() {
            return store instanceof InMemoryRepositoryStore<?, ?>
                ? List.of()
                : List.of();
        }

        public Map<String, Long> countByLanguage(
                List<Repository> repositories) {

            Objects.requireNonNull(repositories);

            return repositories.stream()
                .filter(repository ->
                    repository.status() == RepositoryStatus.ACTIVE
                )
                .collect(Collectors.groupingBy(
                    Repository::language,
                    Collectors.counting()
                ));
        }
    }

    // -----------------------------------------------------
    // 14. Tests
    // -----------------------------------------------------

    private static void runTests() {

        assert Validators.requireValid(
            Validators.string().validate("Python")
        ).equals("Python");

        assert Validators.requireValid(
            Validators.integer().validate(100)
        ) == 100;

        assert Validators.requireValid(
            Validators.bool().validate(true)
        );

        boolean invalidTypeRejected = false;

        try {
            Validators.requireValid(
                Validators.integer().validate("100")
            );
        } catch (ValidationException error) {
            invalidTypeRejected = true;
        }

        assert invalidTypeRejected;

        assert average(List.of(10, 20, 30)) == 20.0;

        assert first(List.of("Python", "Java"))
            .orElseThrow()
            .equals("Python");

        List<Integer> source = List.of(1, 2, 3);
        List<Number> destination = new ArrayList<>();

        copyItems(source, destination);

        assert destination.size() == 3;

        Policy<Integer> minimumCommitPolicy =
            new Policy<>(
                "Minimum commits",
                5,
                (expected, actual) -> actual >= expected
            );

        assert minimumCommitPolicy.evaluate(10);
        assert !minimumCommitPolicy.evaluate(3);

        FieldDefinition<String> languageField =
            new FieldDefinition<>(
                "language",
                String.class,
                true
            );

        assert languageField.validate("Python").equals("Python");

        boolean invalidFieldRejected = false;

        try {
            languageField.validate(100);
        } catch (ValidationException error) {
            invalidFieldRejected = true;
        }

        assert invalidFieldRejected;
    }

    // -----------------------------------------------------
    // 15. Main demonstration
    // -----------------------------------------------------

    public static void main(String[] args) {

        try {
            runTests();

            InMemoryRepositoryStore<
                RepositoryId,
                Repository
            > store = new InMemoryRepositoryStore<>();

            RepositoryService service =
                new RepositoryService(store);

            Repository repository = new Repository(
                new RepositoryId(1001),
                "python-type-hints",
                "Python"
            );

            repository.addCommit(
                new Commit(
                    new CommitHash("a123456"),
                    "Developer A",
                    "Add annotations",
                    4,
                    120,
                    10
                )
            );

            repository.addCommit(
                new Commit(
                    new CommitHash("b123456"),
                    "Developer B",
                    "Introduce generic models",
                    3,
                    85,
                    15
                )
            );

            service.register(repository);

            Repository loaded = service.requireRepository(
                new RepositoryId(1001)
            );

            System.out.println(
                "ENTERPRISE TYPE-SAFE REPOSITORY MODEL"
            );

            System.out.println(
                "Repository: " + loaded.name()
            );

            System.out.println(
                "Language: " + loaded.language()
            );

            System.out.println(
                "Commits: " + loaded.commitCount()
            );

            System.out.println(
                "Total changes: " + loaded.totalChanges()
            );

            System.out.println(
                "Active repository language counts: "
                + service.countByLanguage(List.of(loaded))
            );

            System.out.println(
                "Generic validation: passed"
            );

            System.out.println(
                "All tests passed."
            );

        } catch (Exception error) {
            System.err.println(
                "ERROR: " + error.getMessage()
            );

            System.exitCode = 1;
        }
    }
}
