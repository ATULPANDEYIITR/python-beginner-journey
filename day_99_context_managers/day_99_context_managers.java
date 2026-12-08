import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.locks.ReentrantLock;
import java.util.function.Consumer;
import java.util.stream.IntStream;


// ============================================================
// 1. DOMAIN EXCEPTIONS
// ============================================================

class ResourceException extends RuntimeException {
    public ResourceException(String message) {
        super(message);
    }
}

class TransactionException extends RuntimeException {
    public TransactionException(String message) {
        super(message);
    }
}


// ============================================================
// 2. RESOURCE DOMAIN MODEL
// ============================================================

enum ResourceState {
    NEW,
    OPEN,
    CLOSED
}

record OperationResult(
    String resource,
    String operation,
    boolean successful
) {}


// ============================================================
// 3. AUTO-CLOSEABLE RESOURCE
// ============================================================

final class EnterpriseConnection implements AutoCloseable {
    private final String name;
    private ResourceState state = ResourceState.NEW;
    private final List<String> operations = new ArrayList<>();

    EnterpriseConnection(String name) {
        if (name == null || name.isBlank()) {
            throw new IllegalArgumentException("Resource name is required");
        }

        this.name = name;
    }

    public void open() {
        if (state != ResourceState.NEW) {
            throw new ResourceException("Invalid resource state");
        }

        state = ResourceState.OPEN;
        System.out.println("OPEN: " + name);
    }

    public OperationResult execute(String operation) {
        if (state != ResourceState.OPEN) {
            throw new ResourceException("Resource is not open");
        }

        if (operation == null || operation.isBlank()) {
            throw new IllegalArgumentException("Operation is required");
        }

        operations.add(operation);

        return new OperationResult(name, operation, true);
    }

    @Override
    public void close() {
        if (state == ResourceState.CLOSED) {
            return;
        }

        state = ResourceState.CLOSED;
        System.out.println("CLOSE: " + name);
    }

    public ResourceState state() {
        return state;
    }

    public List<String> operations() {
        return Collections.unmodifiableList(operations);
    }
}


// ============================================================
// 4. EXECUTION SCOPE SERVICE
// ============================================================

@FunctionalInterface
interface ResourceTask<T> {
    T execute(EnterpriseConnection connection) throws Exception;
}

final class ResourceScopeService {

    public <T> T execute(
        EnterpriseConnection connection,
        ResourceTask<T> task
    ) throws Exception {

        Objects.requireNonNull(connection, "Connection is required");
        Objects.requireNonNull(task, "Task is required");

        connection.open();

        try {
            return task.execute(connection);
        } finally {
            connection.close();
        }
    }
}


// ============================================================
// 5. TRANSACTION SERVICE
// ============================================================

final class AccountLedger {
    private final Map<String, Long> balances = new HashMap<>();

    public synchronized void createAccount(String id, long balance) {
        if (id == null || id.isBlank() || balance < 0) {
            throw new IllegalArgumentException("Invalid account");
        }

        if (balances.containsKey(id)) {
            throw new IllegalArgumentException("Duplicate account");
        }

        balances.put(id, balance);
    }

    public synchronized long balance(String id) {
        Long value = balances.get(id);

        if (value == null) {
            throw new IllegalArgumentException("Unknown account: " + id);
        }

        return value;
    }

    synchronized Map<String, Long> snapshot() {
        return new HashMap<>(balances);
    }

    synchronized void restore(Map<String, Long> snapshot) {
        balances.clear();
        balances.putAll(snapshot);
    }

    synchronized void update(String id, long amount) {
        if (!balances.containsKey(id) || amount < 0) {
            throw new IllegalArgumentException("Invalid balance update");
        }

        balances.put(id, amount);
    }
}

final class LedgerTransaction implements AutoCloseable {
    private final AccountLedger ledger;
    private final Map<String, Long> original;
    private boolean committed;
    private boolean closed;

    LedgerTransaction(AccountLedger ledger) {
        this.ledger = Objects.requireNonNull(ledger);
        this.original = ledger.snapshot();
    }

    public void transfer(String source, String destination, long amount) {
        if (closed || committed) {
            throw new TransactionException("Transaction is inactive");
        }

        if (amount <= 0) {
            throw new IllegalArgumentException("Amount must be positive");
        }

        synchronized (ledger) {
            long sourceBalance = ledger.balance(source);
            long destinationBalance = ledger.balance(destination);

            if (sourceBalance < amount) {
                throw new TransactionException("Insufficient funds");
            }

            long updatedDestination = Math.addExact(
                destinationBalance,
                amount
            );

            ledger.update(source, sourceBalance - amount);
            ledger.update(destination, updatedDestination);
        }
    }

    public void commit() {
        if (closed || committed) {
            throw new TransactionException("Invalid commit");
        }

        committed = true;
    }

    @Override
    public void close() {
        if (closed) {
            return;
        }

        if (!committed) {
            ledger.restore(original);
        }

        closed = true;
    }
}


// ============================================================
// 6. EXECUTION POLICY
// ============================================================

record ExecutionPolicy(
    long maximumDurationMillis,
    Set<String> allowedOperations
) {
    ExecutionPolicy {
        if (maximumDurationMillis <= 0) {
            throw new IllegalArgumentException("Duration must be positive");
        }

        allowedOperations = Set.copyOf(allowedOperations);

        if (allowedOperations.isEmpty()) {
            throw new IllegalArgumentException("At least one operation is required");
        }
    }

    void authorize(String operation) {
        if (!allowedOperations.contains(operation)) {
            throw new SecurityException("Operation not authorized: " + operation);
        }
    }
}

final class PolicyScope implements AutoCloseable {
    private final ExecutionPolicy policy;
    private final long startNanos;
    private boolean closed;

    PolicyScope(ExecutionPolicy policy) {
        this.policy = Objects.requireNonNull(policy);
        this.startNanos = System.nanoTime();
    }

    public void check(String operation) {
        if (closed) {
            throw new ResourceException("Policy scope is closed");
        }

        policy.authorize(operation);

        long elapsedMillis =
            (System.nanoTime() - startNanos) / 1_000_000;

        if (elapsedMillis > policy.maximumDurationMillis()) {
            throw new ResourceException("Execution deadline exceeded");
        }
    }

    @Override
    public void close() {
        closed = true;
    }
}


// ============================================================
// 7. TEMPORARY FILE SCOPE
// ============================================================

final class TemporaryFileScope implements AutoCloseable {
    private final Path directory;
    private final Path file;

    TemporaryFileScope(String content) throws IOException {
        directory = Files.createTempDirectory("enterprise-scope-");
        file = directory.resolve("report.txt");

        try {
            Files.writeString(
                file,
                content,
                StandardCharsets.UTF_8
            );
        } catch (IOException error) {
            Files.deleteIfExists(directory);
            throw error;
        }
    }

    public Path file() {
        return file;
    }

    @Override
    public void close() throws IOException {
        Files.deleteIfExists(file);
        Files.deleteIfExists(directory);
    }
}


// ============================================================
// 8. NESTED RESOURCE MANAGEMENT
// ============================================================

final class ResourceRegistry {
    private final List<EnterpriseConnection> connections = new ArrayList<>();

    public void add(EnterpriseConnection connection) {
        connections.add(Objects.requireNonNull(connection));
    }

    public void closeAll() throws Exception {
        Exception firstFailure = null;

        for (int i = connections.size() - 1; i >= 0; i--) {
            try {
                connections.get(i).close();
            } catch (Exception error) {
                if (firstFailure == null) {
                    firstFailure = error;
                } else {
                    firstFailure.addSuppressed(error);
                }
            }
        }

        connections.clear();

        if (firstFailure != null) {
            throw firstFailure;
        }
    }
}


// ============================================================
// 9. CONCURRENT RESOURCE ACCESS
// ============================================================

final class ProtectedCounter {
    private final ReentrantLock lock = new ReentrantLock();
    private long value;

    public void increment() {
        lock.lock();

        try {
            value++;
        } finally {
            lock.unlock();
        }
    }

    public long value() {
        lock.lock();

        try {
            return value;
        } finally {
            lock.unlock();
        }
    }
}


// ============================================================
// 10. ASYNC-STYLE TASK RESULT HANDLING
// ============================================================

final class TaskExecutor {
    public <T> T execute(Callable<T> task) throws Exception {
        Objects.requireNonNull(task);

        try {
            return task.call();
        } catch (Exception error) {
            throw new ResourceException(
                "Managed task failed: " + error.getMessage()
            );
        }
    }
}


// ============================================================
// 11. VALIDATION AND TESTS
// ============================================================

public class ContextManagers {

    private static void require(boolean condition, String message) {
        if (!condition) {
            throw new AssertionError(message);
        }
    }

    private static void testConnectionScope() throws Exception {
        EnterpriseConnection connection =
            new EnterpriseConnection("production-database");

        ResourceScopeService service = new ResourceScopeService();

        OperationResult result = service.execute(
            connection,
            resource -> resource.execute("SELECT 1")
        );

        require(result.successful(), "Operation failed");
        require(
            connection.state() == ResourceState.CLOSED,
            "Connection was not closed"
        );
    }

    private static void testConnectionFailure() {
        EnterpriseConnection connection =
            new EnterpriseConnection("failure-database");

        ResourceScopeService service = new ResourceScopeService();

        try {
            service.execute(connection, resource -> {
                resource.execute("UPDATE account");
                throw new IOException("Simulated failure");
            });
        } catch (Exception expected) {
            require(
                connection.state() == ResourceState.CLOSED,
                "Connection leaked after failure"
            );
        }
    }

    private static void testTransactionCommit() {
        AccountLedger ledger = new AccountLedger();
        ledger.createAccount("A", 1000);
        ledger.createAccount("B", 500);

        try (LedgerTransaction transaction =
                 new LedgerTransaction(ledger)) {

            transaction.transfer("A", "B", 300);
            transaction.commit();
        }

        require(ledger.balance("A") == 700, "Source balance incorrect");
        require(ledger.balance("B") == 800, "Destination balance incorrect");
    }

    private static void testTransactionRollback() {
        AccountLedger ledger = new AccountLedger();
        ledger.createAccount("A", 1000);
        ledger.createAccount("B", 500);

        try (LedgerTransaction transaction =
                 new LedgerTransaction(ledger)) {

            transaction.transfer("A", "B", 300);
            throw new TransactionException("Simulated failure");

        } catch (TransactionException expected) {
            require(ledger.balance("A") == 1000, "Rollback failed");
            require(ledger.balance("B") == 500, "Rollback failed");
        }
    }

    private static void testInsufficientFunds() {
        AccountLedger ledger = new AccountLedger();
        ledger.createAccount("A", 100);
        ledger.createAccount("B", 500);

        boolean rejected = false;

        try (LedgerTransaction transaction =
                 new LedgerTransaction(ledger)) {

            transaction.transfer("A", "B", 200);

        } catch (TransactionException expected) {
            rejected = true;
        }

        require(rejected, "Insufficient funds were accepted");
        require(ledger.balance("A") == 100, "Rollback failed");
    }

    private static void testPolicyScope() {
        ExecutionPolicy policy = new ExecutionPolicy(
            5000,
            Set.of("READ", "WRITE")
        );

        try (PolicyScope scope = new PolicyScope(policy)) {
            scope.check("READ");

            boolean rejected = false;

            try {
                scope.check("DELETE");
            } catch (SecurityException expected) {
                rejected = true;
            }

            require(rejected, "Unauthorized operation accepted");
        }
    }

    private static void testTemporaryFile() throws IOException {
        Path path;

        try (TemporaryFileScope scope =
                 new TemporaryFileScope("Execution completed")) {

            path = scope.file();

            require(Files.exists(path), "Temporary file missing");

            require(
                Files.readString(path).equals("Execution completed"),
                "Temporary content incorrect"
            );
        }

        require(!Files.exists(path), "Temporary file was not deleted");
    }

    private static void testProtectedCounter() throws InterruptedException {
        ProtectedCounter counter = new ProtectedCounter();

        List<Thread> workers = IntStream.range(0, 5)
            .mapToObj(i -> new Thread(() ->
                IntStream.range(0, 1000)
                    .forEach(j -> counter.increment())
            ))
            .toList();

        workers.forEach(Thread::start);

        for (Thread worker : workers) {
            worker.join();
        }

        require(counter.value() == 5000, "Concurrent counter failed");
    }

    private static void testTaskExecutor() throws Exception {
        TaskExecutor executor = new TaskExecutor();

        int result = executor.execute(() -> 20 + 22);

        require(result == 42, "Task result incorrect");
    }

    private static void testNestedResources() throws Exception {
        ResourceRegistry registry = new ResourceRegistry();

        EnterpriseConnection first =
            new EnterpriseConnection("database");

        EnterpriseConnection second =
            new EnterpriseConnection("cache");

        first.open();
        second.open();

        registry.add(first);
        registry.add(second);

        registry.closeAll();

        require(first.state() == ResourceState.CLOSED, "First leaked");
        require(second.state() == ResourceState.CLOSED, "Second leaked");
    }

    public static void main(String[] args) throws Exception {
        Map<String, Runnable> tests = new HashMap<>();

        tests.put("Connection scope", () -> {
            try {
                testConnectionScope();
            } catch (Exception error) {
                throw new RuntimeException(error);
            }
        });

        tests.put("Connection failure cleanup", ContextManagers::testConnectionFailure);
        tests.put("Transaction commit", ContextManagers::testTransactionCommit);
        tests.put("Transaction rollback", ContextManagers::testTransactionRollback);
        tests.put("Insufficient funds", ContextManagers::testInsufficientFunds);
        tests.put("Execution policy", ContextManagers::testPolicyScope);

        tests.put("Temporary file", () -> {
            try {
                testTemporaryFile();
            } catch (IOException error) {
                throw new RuntimeException(error);
            }
        });

        tests.put("Concurrent counter", () -> {
            try {
                testProtectedCounter();
            } catch (InterruptedException error) {
                Thread.currentThread().interrupt();
                throw new RuntimeException(error);
            }
        });

        tests.put("Task execution", () -> {
            try {
                testTaskExecutor();
            } catch (Exception error) {
                throw new RuntimeException(error);
            }
        });

        tests.put("Nested resources", () -> {
            try {
                testNestedResources();
            } catch (Exception error) {
                throw new RuntimeException(error);
            }
        });

        AtomicInteger passed = new AtomicInteger();

        for (var entry : tests.entrySet()) {
            try {
                entry.getValue().run();
                passed.incrementAndGet();
                System.out.println("[PASS] " + entry.getKey());
            } catch (Exception error) {
                System.err.println(
                    "[FAIL] " + entry.getKey() + ": " + error.getMessage()
                );
                throw error;
            }
        }

        System.out.println(
            "\nCompleted: " + passed.get() + "/" +
            tests.size() + " tests passed"
        );
    }
}
