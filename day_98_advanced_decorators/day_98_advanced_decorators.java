import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.HashSet;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Function;
import java.util.function.Predicate;

/*
 * Advanced Decorators
 * Java 17
 *
 * Enterprise service decoration using:
 * - Functional interfaces
 * - Generic decorators
 * - Immutable policy records
 * - Authorization
 * - Validation
 * - Retry
 * - Execution timing
 * - Audit
 * - Service composition
 * - Stateful decorators
 * - Thread-safe memoization
 */

public class AdvancedDecorators {

    static class DecoratorException extends RuntimeException {
        DecoratorException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends DecoratorException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    static class ValidationException extends DecoratorException {
        ValidationException(String message) {
            super(message);
        }
    }

    record UserContext(String userId, Set<String> roles) {
        UserContext {
            if (userId == null || userId.isBlank()) {
                throw new ValidationException("User ID is required");
            }

            roles = Set.copyOf(Objects.requireNonNull(roles));
        }

        boolean hasRole(String role) {
            return roles.contains(role);
        }
    }

    record DeploymentRequest(
        String application,
        String version,
        UserContext user
    ) {
        DeploymentRequest {
            if (application == null || application.isBlank()) {
                throw new ValidationException(
                    "Application is required"
                );
            }

            if (version == null || version.isBlank()) {
                throw new ValidationException(
                    "Version is required"
                );
            }

            Objects.requireNonNull(user);
        }
    }

    record DeploymentResult(
        String application,
        String version,
        String status,
        Instant timestamp
    ) {}

    record RetryPolicy(
        int maximumAttempts,
        Duration initialDelay
    ) {
        RetryPolicy {
            if (maximumAttempts < 1 || maximumAttempts > 10) {
                throw new ValidationException(
                    "Retry attempts must be between 1 and 10"
                );
            }

            Objects.requireNonNull(initialDelay);

            if (initialDelay.isNegative()) {
                throw new ValidationException(
                    "Retry delay cannot be negative"
                );
            }
        }
    }

    @FunctionalInterface
    interface Service<I, O> {
        O execute(I input);
    }

    @FunctionalInterface
    interface Decorator<I, O> {
        Service<I, O> decorate(Service<I, O> service);
    }

    static class Decorators {

        static <I, O> Service<I, O> compose(
            Service<I, O> service,
            List<Decorator<I, O>> decorators
        ) {
            Service<I, O> result = Objects.requireNonNull(service);

            for (int i = decorators.size() - 1; i >= 0; i--) {
                result = decorators.get(i).decorate(result);
            }

            return result;
        }

        static <I, O> Decorator<I, O> timed() {
            return next -> input -> {
                Instant start = Instant.now();

                try {
                    O result = next.execute(input);

                    System.out.println(
                        "[TIMING] " + Duration.between(
                            start, Instant.now()
                        ).toMillis() + " ms"
                    );

                    return result;
                } catch (RuntimeException exception) {
                    System.err.println(
                        "[TIMING] Failed after "
                        + Duration.between(
                            start, Instant.now()
                        ).toMillis() + " ms"
                    );

                    throw exception;
                }
            };
        }

        static <I, O> Decorator<I, O> audit(String event) {
            if (event == null || event.isBlank()) {
                throw new ValidationException(
                    "Audit event is required"
                );
            }

            return next -> input -> {
                System.out.println("[AUDIT START] " + event);

                try {
                    O result = next.execute(input);

                    System.out.println("[AUDIT SUCCESS] " + event);
                    return result;
                } catch (RuntimeException exception) {
                    System.err.println(
                        "[AUDIT FAILURE] " + event
                        + ": " + exception.getMessage()
                    );

                    throw exception;
                }
            };
        }

        static <I, O> Decorator<I, O> validate(
            Predicate<I> validator,
            String message
        ) {
            Objects.requireNonNull(validator);

            return next -> input -> {
                if (!validator.test(input)) {
                    throw new ValidationException(message);
                }

                return next.execute(input);
            };
        }

        static Decorator<DeploymentRequest, DeploymentResult>
        authorize(String requiredRole) {
            if (requiredRole == null || requiredRole.isBlank()) {
                throw new ValidationException(
                    "Required role is missing"
                );
            }

            return next -> request -> {
                if (!request.user().hasRole(requiredRole)) {
                    throw new AuthorizationException(
                        "Missing required role: " + requiredRole
                    );
                }

                return next.execute(request);
            };
        }

        static <I, O> Decorator<I, O> retry(RetryPolicy policy) {
            Objects.requireNonNull(policy);

            return next -> input -> {
                RuntimeException lastException = null;

                for (
                    int attempt = 1;
                    attempt <= policy.maximumAttempts();
                    attempt++
                ) {
                    try {
                        return next.execute(input);
                    } catch (RuntimeException exception) {
                        lastException = exception;

                        if (attempt == policy.maximumAttempts()) {
                            break;
                        }

                        long delay = policy.initialDelay().toMillis();

                        if (delay > 0) {
                            try {
                                Thread.sleep(delay);
                            } catch (InterruptedException interrupted) {
                                Thread.currentThread().interrupt();

                                throw new DecoratorException(
                                    "Retry interrupted"
                                );
                            }
                        }
                    }
                }

                throw new DecoratorException(
                    "Retry exhausted: "
                    + lastException.getMessage()
                );
            };
        }

        static <I, O> Decorator<I, O> memoize(
            Function<I, Object> keyFunction
        ) {
            Objects.requireNonNull(keyFunction);

            return next -> {
                ConcurrentHashMap<Object, O> cache =
                    new ConcurrentHashMap<>();

                return input -> {
                    Object key = Objects.requireNonNull(
                        keyFunction.apply(input)
                    );

                    // computeIfAbsent prevents duplicate calculations
                    // for the same key within this map operation.
                    return cache.computeIfAbsent(
                        key,
                        ignored -> Objects.requireNonNull(
                            next.execute(input)
                        )
                    );
                };
            };
        }
    }

    static class DeploymentService {

        private final AtomicInteger executionCount =
            new AtomicInteger();

        DeploymentResult deploy(DeploymentRequest request) {
            executionCount.incrementAndGet();

            if (request.application().equals("unstable-service")) {
                throw new DecoratorException(
                    "Deployment infrastructure unavailable"
                );
            }

            return new DeploymentResult(
                request.application(),
                request.version(),
                "DEPLOYED",
                Instant.now()
            );
        }

        int getExecutionCount() {
            return executionCount.get();
        }
    }

    static class DecoratorRegistry<I, O> {

        private final Map<String, Decorator<I, O>> registry =
            new ConcurrentHashMap<>();

        void register(String name, Decorator<I, O> decorator) {
            if (name == null || name.isBlank()) {
                throw new ValidationException(
                    "Decorator name is required"
                );
            }

            if (
                registry.putIfAbsent(
                    name,
                    Objects.requireNonNull(decorator)
                ) != null
            ) {
                throw new DecoratorException(
                    "Decorator already registered: " + name
                );
            }
        }

        Decorator<I, O> get(String name) {
            Decorator<I, O> decorator = registry.get(name);

            if (decorator == null) {
                throw new DecoratorException(
                    "Unknown decorator: " + name
                );
            }

            return decorator;
        }

        List<Decorator<I, O>> resolve(List<String> names) {
            return names.stream().map(this::get).toList();
        }
    }

    private static void runTests() {
        DeploymentService service = new DeploymentService();

        Service<DeploymentRequest, DeploymentResult> core =
            service::deploy;

        DecoratorRegistry<DeploymentRequest, DeploymentResult>
            registry = new DecoratorRegistry<>();

        registry.register("timed", Decorators.timed());
        registry.register("audit", Decorators.audit("DEPLOYMENT"));
        registry.register(
            "authorize",
            Decorators.authorize("release-manager")
        );
        registry.register(
            "validate",
            Decorators.validate(
                request -> request.application().length() <= 100,
                "Application name is too long"
            )
        );
        registry.register(
            "retry",
            Decorators.retry(
                new RetryPolicy(3, Duration.ZERO)
            )
        );

        Service<DeploymentRequest, DeploymentResult> pipeline =
            Decorators.compose(
                core,
                registry.resolve(
                    List.of(
                        "timed",
                        "audit",
                        "authorize",
                        "validate",
                        "retry"
                    )
                )
            );

        UserContext administrator = new UserContext(
            "employee-1001",
            Set.of("developer", "release-manager")
        );

        DeploymentRequest validRequest = new DeploymentRequest(
            "payment-service",
            "2.5.0",
            administrator
        );

        DeploymentResult result = pipeline.execute(validRequest);

        if (!result.status().equals("DEPLOYED")) {
            throw new AssertionError("Deployment failed");
        }

        UserContext developer = new UserContext(
            "employee-1002",
            Set.of("developer")
        );

        try {
            pipeline.execute(
                new DeploymentRequest(
                    "inventory-service",
                    "1.0",
                    developer
                )
            );

            throw new AssertionError(
                "Unauthorized request was accepted"
            );
        } catch (AuthorizationException expected) {
            System.out.println("Authorization test passed");
        }

        try {
            new DeploymentRequest("", "1.0", administrator);

            throw new AssertionError(
                "Invalid request was accepted"
            );
        } catch (ValidationException expected) {
            System.out.println("Validation test passed");
        }

        // Demonstrate thread-safe memoization.
        Service<DeploymentRequest, DeploymentResult> cached =
            Decorators.memoize(
                request -> request.application()
                    + ":" + request.version()
            ).decorate(core);

        DeploymentRequest cachedRequest =
            new DeploymentRequest(
                "reporting-service",
                "1.0",
                administrator
            );

        DeploymentResult first = cached.execute(cachedRequest);
        DeploymentResult second = cached.execute(cachedRequest);

        if (first != second) {
            throw new AssertionError(
                "Memoization did not reuse the result"
            );
        }

        try {
            registry.get("missing");
            throw new AssertionError(
                "Unknown decorator was accepted"
            );
        } catch (DecoratorException expected) {
            System.out.println("Registry test passed");
        }

        System.out.println("Deployment: " + result);
        System.out.println("Core executions: "
            + service.getExecutionCount());
        System.out.println("Java 17 tests passed");
    }

    public static void main(String[] args) {
        try {
            runTests();
        } catch (RuntimeException exception) {
            System.err.println(
                "Application failure: " + exception.getMessage()
            );

            System.exit(1);
        }
    }
}
