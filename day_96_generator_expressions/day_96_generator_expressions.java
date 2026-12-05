import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Objects;
import java.util.Set;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Predicate;
import java.util.function.Function;
import java.util.stream.IntStream;
import java.util.stream.LongStream;
import java.util.stream.Stream;

/*
 * GENERATOR EXPRESSIONS: JAVA 17
 *
 * Java does not provide Python-style generator expressions.
 * Stream pipelines provide lazy intermediate processing.
 *
 * This enterprise-oriented implementation uses immutable records,
 * reusable pipeline factories, validation, and service classes.
 */

public class GeneratorExpressions {

    enum Department {
        ENGINEERING,
        FINANCE,
        OPERATIONS
    }

    enum EmploymentStatus {
        ACTIVE,
        INACTIVE
    }

    record Employee(
        int id,
        String name,
        Department department,
        double salary,
        EmploymentStatus status
    ) {
        Employee {
            if (id <= 0) {
                throw new IllegalArgumentException(
                    "Employee ID must be positive"
                );
            }

            if (name == null || name.isBlank()) {
                throw new IllegalArgumentException(
                    "Employee name is required"
                );
            }

            Objects.requireNonNull(department);
            Objects.requireNonNull(status);

            if (!Double.isFinite(salary) || salary < 0) {
                throw new IllegalArgumentException(
                    "Invalid salary"
                );
            }
        }
    }

    record Transaction(
        long id,
        double amount,
        String status
    ) {
        Transaction {
            if (id <= 0) {
                throw new IllegalArgumentException(
                    "Transaction ID must be positive"
                );
            }

            if (!Double.isFinite(amount) || amount < 0) {
                throw new IllegalArgumentException(
                    "Invalid transaction amount"
                );
            }

            if (status == null || status.isBlank()) {
                throw new IllegalArgumentException(
                    "Transaction status is required"
                );
            }
        }
    }

    static class EmployeeRepository {
        private final List<Employee> employees;

        EmployeeRepository(List<Employee> employees) {
            Objects.requireNonNull(employees);

            Set<Integer> identifiers = new HashSet<>();

            for (Employee employee : employees) {
                Objects.requireNonNull(employee);

                if (!identifiers.add(employee.id())) {
                    throw new IllegalArgumentException(
                        "Duplicate employee ID"
                    );
                }
            }

            this.employees = List.copyOf(employees);
        }

        Stream<Employee> stream() {
            return employees.stream();
        }

        Stream<Employee> activeEmployees() {
            return stream().filter(
                employee ->
                    employee.status() == EmploymentStatus.ACTIVE
            );
        }
    }

    static class EmployeeAnalyticsService {

        List<String> highEarners(EmployeeRepository repository) {
            return repository.activeEmployees()
                .filter(employee -> employee.salary() >= 90000)
                .sorted(
                    (first, second) ->
                        Double.compare(
                            second.salary(),
                            first.salary()
                        )
                )
                .map(employee ->
                    employee.name() + ": " + employee.salary()
                )
                .toList();
        }

        double departmentPayroll(
            EmployeeRepository repository,
            Department department
        ) {
            Objects.requireNonNull(department);

            return repository.activeEmployees()
                .filter(employee ->
                    employee.department() == department
                )
                .mapToDouble(Employee::salary)
                .sum();
        }

        java.util.Map<Department, Long> employeeCounts(
            EmployeeRepository repository
        ) {
            return repository.activeEmployees()
                .collect(
                    java.util.stream.Collectors.groupingBy(
                        Employee::department,
                        java.util.stream.Collectors.counting()
                    )
                );
        }
    }

    static class TransactionService {

        double approvedTotal(List<Transaction> transactions) {
            Objects.requireNonNull(transactions);

            return transactions.stream()
                .filter(transaction ->
                    transaction.status().equals("approved")
                )
                .mapToDouble(Transaction::amount)
                .sum();
        }

        List<Transaction> suspiciousTransactions(
            List<Transaction> transactions,
            double threshold
        ) {
            if (!Double.isFinite(threshold) || threshold < 0) {
                throw new IllegalArgumentException(
                    "Invalid threshold"
                );
            }

            return transactions.stream()
                .filter(transaction ->
                    transaction.status().equals("approved")
                    && transaction.amount() > threshold
                )
                .toList();
        }
    }

    static class LazySequence {

        private LazySequence() {
        }

        static Stream<Long> naturalNumbers(long start) {
            if (start < 0) {
                throw new IllegalArgumentException(
                    "Starting value cannot be negative"
                );
            }

            return Stream.iterate(
                start,
                value -> value + 1
            );
        }

        static Stream<Long> squares(long start) {
            return naturalNumbers(start)
                .map(value -> Math.multiplyExact(value, value));
        }

        static Stream<Long> fibonacci(int limit) {
            if (limit < 0) {
                throw new IllegalArgumentException(
                    "Limit cannot be negative"
                );
            }

            return Stream.iterate(
                new long[]{0, 1},
                pair -> new long[]{
                    pair[1],
                    Math.addExact(pair[0], pair[1])
                }
            )
            .limit(limit)
            .map(pair -> pair[0]);
        }
    }

    static class PipelineFactory {

        static <T, R> List<R> execute(
            List<T> source,
            Predicate<T> condition,
            Function<T, R> transform,
            long limit
        ) {
            Objects.requireNonNull(source);
            Objects.requireNonNull(condition);
            Objects.requireNonNull(transform);

            if (limit < 0) {
                throw new IllegalArgumentException(
                    "Limit cannot be negative"
                );
            }

            return source.stream()
                .filter(condition)
                .map(transform)
                .limit(limit)
                .toList();
        }
    }

    static void demonstrateBasicStreams() {
        List<Integer> squares = IntStream.rangeClosed(1, 10)
            .filter(number -> number % 2 == 0)
            .map(number -> number * number)
            .boxed()
            .toList();

        System.out.println("Even squares: " + squares);
    }

    static void demonstrateLaziness() {
        AtomicInteger evaluations = new AtomicInteger();

        Stream<Integer> pipeline = IntStream.rangeClosed(1, 10)
            .peek(value -> evaluations.incrementAndGet())
            .filter(value -> value % 2 == 0)
            .map(value -> value * value)
            .boxed();

        System.out.println(
            "Before terminal operation: " + evaluations.get()
        );

        List<Integer> results = pipeline.limit(3).toList();

        System.out.println("Results: " + results);

        System.out.println(
            "Evaluations: " + evaluations.get()
        );

        if (evaluations.get() != 6) {
            throw new IllegalStateException(
                "Unexpected lazy evaluation behavior"
            );
        }
    }

    static void demonstrateShortCircuiting() {
        boolean found = IntStream.rangeClosed(1, 1_000_000)
            .anyMatch(number -> number == 7);

        System.out.println("Seven found: " + found);

        long firstFive = LazySequence.naturalNumbers(1)
            .filter(number -> number % 2 == 0)
            .limit(5)
            .count();

        System.out.println("Bounded count: " + firstFive);
    }

    static void demonstrateNestedIteration() {
        List<List<Integer>> matrix = List.of(
            List.of(1, 2, 3),
            List.of(4, 5, 6),
            List.of(7, 8, 9)
        );

        List<Integer> flattened = matrix.stream()
            .flatMap(List::stream)
            .toList();

        System.out.println("Flattened: " + flattened);
    }

    static void demonstrateEmployeeAnalytics() {
        List<Employee> employees = List.of(
            new Employee(
                1, "Aarav", Department.ENGINEERING,
                95000, EmploymentStatus.ACTIVE
            ),
            new Employee(
                2, "Meera", Department.FINANCE,
                72000, EmploymentStatus.ACTIVE
            ),
            new Employee(
                3, "Kabir", Department.ENGINEERING,
                110000, EmploymentStatus.ACTIVE
            ),
            new Employee(
                4, "Anaya", Department.OPERATIONS,
                65000, EmploymentStatus.ACTIVE
            ),
            new Employee(
                5, "Rohan", Department.ENGINEERING,
                125000, EmploymentStatus.INACTIVE
            )
        );

        EmployeeRepository repository =
            new EmployeeRepository(employees);

        EmployeeAnalyticsService service =
            new EmployeeAnalyticsService();

        System.out.println(
            "High earners: " + service.highEarners(repository)
        );

        System.out.println(
            "Engineering payroll: "
            + service.departmentPayroll(
                repository,
                Department.ENGINEERING
            )
        );

        System.out.println(
            "Department counts: "
            + service.employeeCounts(repository)
        );
    }

    static void demonstrateTransactions() {
        List<Transaction> transactions = List.of(
            new Transaction(1, 500, "approved"),
            new Transaction(2, 1200, "pending"),
            new Transaction(3, 800, "approved"),
            new Transaction(4, 2000, "approved")
        );

        TransactionService service = new TransactionService();

        System.out.println(
            "Approved total: " +
            service.approvedTotal(transactions)
        );

        System.out.println(
            "High-value transactions: " +
            service.suspiciousTransactions(
                transactions,
                1000
            )
        );
    }

    static void demonstrateFibonacci() {
        System.out.println(
            "Fibonacci: " +
            LazySequence.fibonacci(12).toList()
        );
    }

    static void demonstrateReusableFactories() {
        List<Integer> source = List.of(
            1, 2, 3, 4, 5, 6, 7, 8, 9, 10
        );

        List<Integer> first = PipelineFactory.execute(
            source,
            number -> number % 2 == 0,
            number -> number * number,
            3
        );

        List<Integer> second = PipelineFactory.execute(
            source,
            number -> number > 5,
            number -> number * 10,
            10
        );

        System.out.println("First pipeline: " + first);
        System.out.println("Second pipeline: " + second);
    }

    static void demonstrateParallelProcessing() {
        long result = LongStream.rangeClosed(1, 1_000_000)
            .parallel()
            .filter(number -> number % 2 == 0)
            .map(number -> number * number)
            .sum();

        System.out.println("Parallel aggregate: " + result);
    }

    static void demonstrateFailures() {
        try {
            new Employee(
                0,
                "Invalid",
                Department.FINANCE,
                50000,
                EmploymentStatus.ACTIVE
            );
        } catch (IllegalArgumentException error) {
            System.out.println(
                "Validation failure: " + error.getMessage()
            );
        }

        try {
            LazySequence.naturalNumbers(-1);
        } catch (IllegalArgumentException error) {
            System.out.println(
                "Sequence failure: " + error.getMessage()
            );
        }
    }

    static void runAssertions() {
        List<Integer> values = IntStream.rangeClosed(1, 5)
            .map(number -> number * 2)
            .boxed()
            .toList();

        if (!values.equals(List.of(2, 4, 6, 8, 10))) {
            throw new AssertionError("Transformation failed");
        }

        long sum = IntStream.rangeClosed(1, 100).sum();

        if (sum != 5050) {
            throw new AssertionError("Aggregation failed");
        }

        if (
            LazySequence.fibonacci(7).toList()
                .equals(List.of(0L, 1L, 1L, 2L, 3L, 5L, 8L))
                == false
        ) {
            throw new AssertionError("Fibonacci failed");
        }

        System.out.println("All Java assertions passed.");
    }

    public static void main(String[] args) {
        System.out.println("\n1. BASIC STREAMS");
        demonstrateBasicStreams();

        System.out.println("\n2. LAZY EVALUATION");
        demonstrateLaziness();

        System.out.println("\n3. SHORT-CIRCUIT OPERATIONS");
        demonstrateShortCircuiting();

        System.out.println("\n4. NESTED ITERATION");
        demonstrateNestedIteration();

        System.out.println("\n5. ENTERPRISE EMPLOYEE ANALYTICS");
        demonstrateEmployeeAnalytics();

        System.out.println("\n6. TRANSACTION PROCESSING");
        demonstrateTransactions();

        System.out.println("\n7. FIBONACCI");
        demonstrateFibonacci();

        System.out.println("\n8. REUSABLE PIPELINES");
        demonstrateReusableFactories();

        System.out.println("\n9. PARALLEL PROCESSING");
        demonstrateParallelProcessing();

        System.out.println("\n10. FAILURE HANDLING");
        demonstrateFailures();

        System.out.println("\n11. ASSERTIONS");
        runAssertions();

        System.out.println("\nAll Java demonstrations completed.");
    }
}
