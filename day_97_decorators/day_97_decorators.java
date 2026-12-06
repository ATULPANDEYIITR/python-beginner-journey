/*
 * DecoratorApplication.java
 *
 * Java 17 implementation of decorator-style behavior.
 *
 * Java does not provide Python's direct function-decorator syntax.
 * Equivalent behavior can be implemented using:
 *
 * - Functional interfaces
 * - Higher-order functions
 * - Lambda expressions
 * - Wrapper classes
 * - Dynamic proxies
 * - Runtime annotations
 * - Interceptors
 * - Policy objects
 *
 * Compile:
 * javac DecoratorApplication.java
 *
 * Run:
 * java DecoratorApplication
 */

import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;
import java.lang.reflect.InvocationHandler;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.time.Duration;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.concurrent.Callable;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Function;
import java.util.function.Supplier;

// ============================================================
// 1. FUNCTIONAL DECORATOR INTERFACE
// ============================================================

public class DecoratorApplication {

    @FunctionalInterface
    interface Operation<T> {
        T execute() throws Exception;
    }

    @FunctionalInterface
    interface Decorator<T> {
        Operation<T> decorate(Operation<T> operation);
    }

    static <T> Operation<T> apply(
            Operation<T> operation,
            Decorator<T> decorator) {

        Objects.requireNonNull(operation);
        Objects.requireNonNull(decorator);

        return decorator.decorate(operation);
    }


    // ========================================================
    // 2. LOGGING DECORATOR
    // ========================================================

    static <T> Decorator<T> loggingDecorator() {
        return operation -> () -> {
            System.out.println("[LOG] Execution started");

            try {
                T result = operation.execute();

                System.out.println("[LOG] Execution completed");
                return result;

            } catch (Exception exception) {
                System.err.println(
                    "[ERROR] " + exception.getMessage()
                );

                throw exception;
            }
        };
    }


    // ========================================================
    // 3. PERFORMANCE DECORATOR
    // ========================================================

    static <T> Decorator<T> timingDecorator() {
        return operation -> () -> {
            long start = System.nanoTime();

            try {
                return operation.execute();
            } finally {
                long elapsed = System.nanoTime() - start;

                System.out.printf(
                    "[TIME] %.6f seconds%n",
                    elapsed / 1_000_000_000.0
                );
            }
        };
    }


    // ========================================================
    // 4. STATEFUL CALL COUNTER
    // ========================================================

    static final class CallCounter<T> {
        private final AtomicInteger count = new AtomicInteger();
        private final Operation<T> operation;

        CallCounter(Operation<T> operation) {
            this.operation = Objects.requireNonNull(operation);
        }

        T execute() throws Exception {
            count.incrementAndGet();
            return operation.execute();
        }

        int getCount() {
            return count.get();
        }
    }


    // ========================================================
    // 5. VALIDATION DECORATOR
    // ========================================================

    static Decorator<Double> positiveNumberDecorator() {
        return operation -> () -> {
            Double result = operation.execute();

            if (result == null ||
                !Double.isFinite(result) ||
                result <= 0) {

                throw new IllegalArgumentException(
                    "Result must be finite and positive"
                );
            }

            return result;
        };
    }


    // ========================================================
    // 6. RETRY DECORATOR
    // ========================================================

    static <T> Decorator<T> retryDecorator(
            int attempts,
            Duration delay) {

        if (attempts < 1 || attempts > 10) {
            throw new IllegalArgumentException(
                "Attempts must be between 1 and 10"
            );
        }

        Objects.requireNonNull(delay);

        if (delay.isNegative() ||
            delay.compareTo(Duration.ofSeconds(30)) > 0) {

            throw new IllegalArgumentException("Invalid delay");
        }

        return operation -> () -> {
            Exception lastException = null;

            for (int attempt = 0; attempt < attempts; attempt++) {
                try {
                    return operation.execute();

                } catch (Exception exception) {
                    lastException = exception;

                    if (attempt == attempts - 1) {
                        break;
                    }

                    long multiplier = 1L << attempt;

                    long waitMillis = Math.min(
                        delay.toMillis() * multiplier,
                        10000
                    );

                    Thread.sleep(waitMillis);
                }
            }

            throw new IllegalStateException(
                "Operation failed after retries",
                lastException
            );
        };
    }


    // ========================================================
    // 7. MEMOIZATION SERVICE
    // ========================================================

    static final class Memoizer<K, V> {
        private final Map<K, V> cache = new HashMap<>();
        private final int maximumEntries;

        Memoizer(int maximumEntries) {
            if (maximumEntries < 1) {
                throw new IllegalArgumentException(
                    "Maximum entries must be positive"
                );
            }

            this.maximumEntries = maximumEntries;
        }

        synchronized V compute(
                K key,
                Function<K, V> computation) {

            Objects.requireNonNull(key);
            Objects.requireNonNull(computation);

            if (cache.containsKey(key)) {
                return cache.get(key);
            }

            V result = computation.apply(key);

            if (cache.size() >= maximumEntries) {
                K oldest = cache.keySet()
                    .iterator()
                    .next();

                cache.remove(oldest);
            }

            cache.put(key, result);

            return result;
        }

        synchronized int size() {
            return cache.size();
        }

        synchronized void clear() {
            cache.clear();
        }
    }


    // ========================================================
    // 8. AUTHORIZATION POLICY
    // ========================================================

    enum Role {
        DEVELOPER,
        REVIEWER,
        ADMINISTRATOR
    }

    record User(
        String username,
        List<Role> roles
    ) {
        User {
            if (username == null || username.isBlank()) {
                throw new IllegalArgumentException(
                    "Username is required"
                );
            }

            roles = List.copyOf(roles);
        }

        boolean hasRole(Role role) {
            return roles.contains(role);
        }
    }

    static <T> Operation<T> authorize(
            User user,
            Role requiredRole,
            Operation<T> operation) {

        Objects.requireNonNull(user);
        Objects.requireNonNull(requiredRole);
        Objects.requireNonNull(operation);

        if (!user.hasRole(requiredRole)) {
            throw new SecurityException(
                "Required role: " + requiredRole
            );
        }

        return operation;
    }


    // ========================================================
    // 9. RUNTIME ANNOTATIONS
    // ========================================================

    @Retention(RetentionPolicy.RUNTIME)
    @Target(ElementType.METHOD)
    @interface Audited {
        String action();
    }

    interface RepositoryService {
        String deleteRepository(int id);
    }

    static final class RepositoryServiceImpl
            implements RepositoryService {

        @Override
        @Audited(action = "DELETE_REPOSITORY")
        public String deleteRepository(int id) {

            if (id <= 0) {
                throw new IllegalArgumentException(
                    "Repository ID must be positive"
                );
            }

            return "Repository " + id + " deleted";
        }
    }


    // ========================================================
    // 10. DYNAMIC PROXY DECORATOR
    // ========================================================

    static final class AuditInvocationHandler
            implements InvocationHandler {

        private final Object target;

        AuditInvocationHandler(Object target) {
            this.target = Objects.requireNonNull(target);
        }

        @Override
        public Object invoke(
                Object proxy,
                Method interfaceMethod,
                Object[] arguments) throws Throwable {

            Method implementationMethod = target.getClass()
                .getMethod(
                    interfaceMethod.getName(),
                    interfaceMethod.getParameterTypes()
                );

            Audited audited = implementationMethod
                .getAnnotation(Audited.class);

            if (audited != null) {
                System.out.println(
                    "[AUDIT] " + audited.action()
                );
            }

            long start = System.nanoTime();

            try {
                return interfaceMethod.invoke(target, arguments);
            } catch (java.lang.reflect.InvocationTargetException ex) {
                throw ex.getCause();
            } finally {
                System.out.printf(
                    "[PROXY TIME] %.6f seconds%n",
                    (System.nanoTime() - start) / 1_000_000_000.0
                );
            }
        }
    }


    // ========================================================
    // 11. DECORATOR COMPOSITION
    // ========================================================

    static <T> Operation<T> compose(
            Operation<T> operation,
            List<Decorator<T>> decorators) {

        Operation<T> result = operation;

        for (int i = decorators.size() - 1; i >= 0; i--) {
            result = decorators.get(i).decorate(result);
        }

        return result;
    }


    // ========================================================
    // 12. TESTING
    // ========================================================

    static void runTests() throws Exception {

        Operation<Integer> addition = () -> 10 + 20;

        Operation<Integer> decorated = apply(
            addition,
            loggingDecorator()
        );

        if (decorated.execute() != 30) {
            throw new AssertionError("Logging test failed");
        }

        Operation<Double> validOperation = apply(
            () -> 250.0,
            positiveNumberDecorator()
        );

        if (validOperation.execute() != 250.0) {
            throw new AssertionError("Validation test failed");
        }

        boolean rejected = false;

        try {
            apply(
                () -> -10.0,
                positiveNumberDecorator()
            ).execute();

        } catch (IllegalArgumentException exception) {
            rejected = true;
        }

        if (!rejected) {
            throw new AssertionError(
                "Invalid result was accepted"
            );
        }

        CallCounter<Integer> counter =
            new CallCounter<>(() -> 100);

        counter.execute();
        counter.execute();

        if (counter.getCount() != 2) {
            throw new AssertionError("Counter test failed");
        }

        Memoizer<Integer, Integer> memoizer =
            new Memoizer<>(100);

        int value = memoizer.compute(
            10,
            key -> key * key
        );

        if (value != 100) {
            throw new AssertionError("Memoization test failed");
        }

        User admin = new User(
            "administrator",
            List.of(Role.ADMINISTRATOR)
        );

        Operation<String> authorized = authorize(
            admin,
            Role.ADMINISTRATOR,
            () -> "approved"
        );

        if (!authorized.execute().equals("approved")) {
            throw new AssertionError("Authorization failed");
        }

        User developer = new User(
            "developer",
            List.of(Role.DEVELOPER)
        );

        rejected = false;

        try {
            authorize(
                developer,
                Role.ADMINISTRATOR,
                () -> "deleted"
            );
        } catch (SecurityException exception) {
            rejected = true;
        }

        if (!rejected) {
            throw new AssertionError(
                "Unauthorized user was accepted"
            );
        }

        System.out.println("All Java tests passed.");
    }


    // ========================================================
    // 13. APPLICATION ENTRY POINT
    // ========================================================

    public static void main(String[] args) {

        try {
            System.out.println("\n1. FUNCTION DECORATORS");

            Operation<Integer> calculation = compose(
                () -> 100 * 5,
                List.of(
                    loggingDecorator(),
                    timingDecorator()
                )
            );

            System.out.println(
                "Result: " + calculation.execute()
            );


            System.out.println("\n2. STATEFUL DECORATOR");

            CallCounter<String> counter =
                new CallCounter<>(() -> "Repository active");

            System.out.println(counter.execute());
            System.out.println(counter.execute());

            System.out.println(
                "Call count: " + counter.getCount()
            );


            System.out.println("\n3. RETRY DECORATOR");

            AtomicInteger attempts = new AtomicInteger();

            Operation<String> unstable = retryDecorator(
                3,
                Duration.ofMillis(50)
            ).decorate(() -> {
                if (attempts.incrementAndGet() < 3) {
                    throw new Exception("Temporary failure");
                }

                return "Operation succeeded";
            });

            System.out.println(unstable.execute());


            System.out.println("\n4. AUTHORIZATION");

            User admin = new User(
                "system-admin",
                List.of(Role.ADMINISTRATOR, Role.REVIEWER)
            );

            RepositoryService repository =
                (RepositoryService) Proxy.newProxyInstance(
                    RepositoryService.class.getClassLoader(),
                    new Class<?>[]{RepositoryService.class},
                    new AuditInvocationHandler(
                        new RepositoryServiceImpl()
                    )
                );

            Operation<String> deletion = authorize(
                admin,
                Role.ADMINISTRATOR,
                () -> repository.deleteRepository(101)
            );

            System.out.println(deletion.execute());


            System.out.println("\n5. MEMOIZATION");

            Memoizer<Integer, Long> fibonacci =
                new Memoizer<>(100);

            Function<Integer, Long> calculate = new Function<>() {
                @Override
                public Long apply(Integer number) {
                    if (number < 2) {
                        return number.longValue();
                    }

                    return fibonacci.compute(
                        number - 1,
                        this
                    ) + fibonacci.compute(
                        number - 2,
                        this
                    );
                }
            };

            System.out.println(
                "Fibonacci(30): " + fibonacci.compute(30, calculate)
            );


            System.out.println("\n6. TESTS");

            runTests();

        } catch (Exception exception) {
            System.err.println(
                "Application failure: " + exception.getMessage()
            );

            System.exit(1);
        }
    }
}
