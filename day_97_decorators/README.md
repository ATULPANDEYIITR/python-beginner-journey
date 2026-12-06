# Python Decorators: Design, Execution and Advanced Applications

## 1. Introduction

A decorator is a mechanism for extending or modifying the behavior of a function or class without directly changing its original implementation.

Python supports decorators through its first-class function model. Functions can be passed as arguments, returned from other functions, assigned to variables, and stored in data structures.

A decorator receives a callable object and returns another callable object. The returned object can execute additional operations before or after invoking the original function.

The central relationship is:

**Original function → Decorator → Wrapped function**

Decorators are widely applicable to logging, performance measurement, caching, validation, authorization, retry policies, transaction management, and application instrumentation.

## 2. Fundamental Concepts

### 2.1 First-class functions

Python treats functions as objects.

A function can be:

- Assigned to another variable.
- Passed as an argument.
- Returned from another function.
- Stored in a dictionary or list.
- Wrapped by another callable.

The Python implementation uses `execute_function()` to demonstrate passing a function as an argument.

This capability provides the foundation for decorators.

### 2.2 Higher-order functions

A higher-order function accepts another function as an argument or returns a function.

Decorators are a specialized application of higher-order functions.

A simplified execution relationship is:

    function definition
          |
          v
    decorator(function)
          |
          v
    wrapper function
          |
          v
    original function execution

The original function remains available through the wrapper's closure.

### 2.3 Closures

A closure is a function that retains access to variables from its enclosing scope.

Decorators use closures to retain references to:

- The original function.
- Configuration values.
- Execution counters.
- Cache dictionaries.
- Authorization requirements.
- Retry limits.

The parameterized `repeat()` decorator captures its execution count in an enclosing function.

This allows different decorated functions to maintain different configurations.

## 3. Basic Decorators

A basic decorator receives a function and returns a wrapper.

The wrapper normally accepts arbitrary positional and keyword arguments through `*args` and `**kwargs`.

It can execute additional logic before calling the original function.

The Python implementation uses `execution_logger()`.

Its responsibilities include:

1. Recording the function name.
2. Invoking the original function.
3. Recording successful execution.
4. Logging exceptions.
5. Re-raising failures rather than silently suppressing them.

This design separates operational logging from business logic.

### 3.1 The `@` syntax

Python provides decorator syntax:

`@execution_logger`

This is equivalent to applying the decorator to the function and assigning the returned callable to the function name.

Conceptually:

`calculate_total = execution_logger(calculate_total)`

The syntax is evaluated when the function definition is executed, not each time the function is called.

## 4. Metadata Preservation

A wrapper can accidentally replace the metadata of the original function.

Without metadata preservation, attributes such as the function name and documentation string may describe the wrapper instead of the original function.

Python provides `functools.wraps` for this purpose.

It preserves important metadata, including:

- `__name__`
- `__doc__`
- `__module__`
- `__annotations__`
- `__wrapped__`

The implementations use `functools.wraps` in their function-based decorators.

Metadata preservation improves debugging, documentation generation, introspection, and compatibility with other frameworks.

For more advanced inspection, Python provides `inspect.signature()` and `inspect.unwrap()`.

## 5. Parameterized Decorators

A parameterized decorator accepts configuration before receiving the target function.

Its structure contains three logical levels:

    configuration function
           |
           v
       decorator
           |
           v
        wrapper

The Python implementation includes:

- `repeat(times)`
- `retry(attempts, delay, exceptions)`
- `requires_role(required_role)`

The configuration function returns a decorator. The decorator returns the wrapper.

This separation permits the same implementation to be reused with different configuration values.

For example, different retry policies can specify different attempt limits and delays.

## 6. Class-Based Decorators

A class can implement decorator behavior through its callable interface.

Python recognizes an instance as callable when its class defines `__call__()`.

The `CallCounter` class demonstrates this approach.

It stores:

- The original function.
- The number of calls.
- The function metadata.

The decorated function becomes a callable object with persistent state.

Class-based decorators are useful when behavior requires more extensive state management than a simple closure.

Examples include:

- Execution counters.
- Stateful rate limiters.
- Cache managers.
- Instrumentation objects.
- Policy evaluators.

Stateful decorators require careful consideration when multiple threads or asynchronous tasks share the same instance.

## 7. Decorator Composition and Execution Order

Multiple decorators can be applied to one function.

Python applies them from the closest decorator outward.

For example:

    @first
    @second
    def operation():
        pass

The effective composition is:

`operation = first(second(operation))`

This order affects the final behavior.

A logging decorator placed outside an authorization decorator can record authorization failures. Reversing the order can prevent unauthorized calls from reaching the outer logging mechanism.

The `uppercase()` and `add_prefix()` implementations demonstrate how wrappers can transform results in sequence.

Decorator ordering should be intentional because wrappers can modify arguments, return values, exceptions, and execution timing.

## 8. Practical Decorator Applications

### 8.1 Logging and auditing

Logging decorators record function activity without placing logging statements throughout business logic.

They can record:

- Function names.
- Execution outcomes.
- Exception information.
- Execution duration.
- Correlation identifiers.

Logging should avoid passwords, authentication tokens, private records, and other sensitive arguments.

### 8.2 Execution timing

The `measure_time()` implementation uses `time.perf_counter()`.

This clock is suitable for measuring elapsed time because it is designed for performance measurement.

Wall-clock timestamps should not be used to calculate short execution durations because system clock adjustments can affect them.

The decorator records elapsed time even when the original function raises an exception.

### 8.3 Memoization and caching

Memoization stores the results of previous function calls.

The Python `memoize()` decorator uses a dictionary.

Its process is:

1. Construct a key from function arguments.
2. Check whether the key exists.
3. Return the cached result when available.
4. Execute the function when no result exists.
5. Store the result.
6. Evict an older entry when the configured limit is reached.

The implementation requires hashable arguments.

It also limits cache size to avoid unlimited memory growth.

Memoization is appropriate when results depend on function inputs and repeated calculations are expensive.

It is unsuitable for functions whose results depend on changing external state unless cache invalidation is explicitly managed.

Python's standard library also provides `functools.lru_cache`.

### 8.4 Retry policies

The retry decorator handles temporary failures.

The implementation supports:

- Configurable attempt counts.
- Selected exception types.
- Exponential delay.
- Maximum waiting intervals.
- Immediate propagation of unrelated exceptions.

Retry policies should be used carefully.

Repeating an operation that performs a financial transaction or modifies external state can cause duplicate effects.

Such operations should use idempotency controls or transactional safeguards.

### 8.5 Validation

The `validate_positive()` decorator checks function input before the original function executes.

It demonstrates separation between input validation and business calculations.

The implementation rejects:

- Negative values.
- Zero.
- Boolean values.
- Non-numeric values.

Validation requirements should reflect the actual business contract rather than being added indiscriminately.

### 8.6 Authorization

The `requires_role()` decorator checks whether a supplied user has the required role.

The implementation uses an immutable `User` dataclass and a `frozenset` for role membership.

This provides a clear separation between authorization policy and protected business operations.

The example is an application-level demonstration. A production application must obtain the authenticated identity and roles from a trusted authentication and authorization layer.

A caller must not be allowed to manufacture an arbitrary user object to bypass security checks.

## 9. Asynchronous Decorators

Python supports asynchronous functions through `async def` and `await`.

An asynchronous decorator must preserve asynchronous execution.

The `async_execution_logger()` implementation:

1. Checks whether the decorated function is asynchronous.
2. Defines an asynchronous wrapper.
3. Awaits the original function.
4. Records elapsed time.
5. Preserves exception propagation.

A synchronous wrapper around an asynchronous function can return a coroutine without actually executing it.

This distinction is important when developing asynchronous applications.

Asynchronous decorators are useful for:

- API request instrumentation.
- Database operation monitoring.
- Asynchronous retries.
- Request validation.
- Distributed service tracing.

Blocking operations such as `time.sleep()` should not be used inside asynchronous wrappers. An asynchronous retry implementation should use `asyncio.sleep()`.

## 10. Decorator Introspection

Python offers several facilities for examining decorated functions.

| Facility | Purpose |
|---|---|
| `functools.wraps` | Preserves original function metadata |
| `functools.update_wrapper` | Updates wrapper metadata |
| `inspect.signature` | Inspects function parameters |
| `inspect.unwrap` | Retrieves the underlying function |
| `inspect.iscoroutinefunction` | Identifies coroutine functions |
| `callable()` | Checks whether an object can be called |

These facilities improve maintainability and integration with frameworks.

Decorators that alter function signatures should document their behavior and preserve introspection information where possible.

## 11. JavaScript Implementation Perspective

JavaScript supports decorator-like behavior through higher-order functions.

A higher-order function can receive another function and return a replacement function.

The JavaScript implementation uses:

- Function wrappers.
- Closures.
- `Map` and `Set`.
- Promise-based asynchronous execution.
- Event-driven execution.
- Function composition.
- Validation and authorization wrappers.

JavaScript also has standardized decorator syntax for classes and class elements in modern environments. Its semantics differ from Python's function decorator model.

The supplied implementation uses ordinary higher-order functions to remain executable without experimental syntax or third-party dependencies.

### JavaScript-specific mechanisms

| Mechanism | Purpose |
|---|---|
| Higher-order functions | Wrap callable behavior |
| Closures | Preserve configuration and state |
| `Map` | Manage caches and registered handlers |
| Promises | Manage asynchronous operations |
| `EventEmitter` | Publish execution lifecycle events |
| `performance.now()` | Measure execution time |
| `assert` | Validate expected behavior |

The event-driven pipeline separates operation execution from lifecycle notifications.

This approach is useful for applications in which several independent components need to respond to execution events.

## 12. C++17 Implementation Perspective

C++17 does not provide Python-style decorator syntax.

Equivalent behavior can be constructed through callable objects, lambda expressions, templates, and higher-order functions.

The C++ implementation demonstrates:

- Generic callable wrappers.
- Template-based decoration.
- Stateful function objects.
- Exception propagation.
- Function composition.
- Memoization.
- Authorization policies.
- Execution timing.

### Callable wrappers

A lambda expression can capture the original callable and return a new callable.

This provides the central mechanism used by `make_logger()` and `make_timer()`.

### Templates

Templates allow decorators to operate on different callable types without requiring a single fixed function signature.

They also allow the compiler to specialize wrapper implementations.

### Function objects

The `CallCounter` class stores execution state and exposes behavior through `operator()`.

This is analogous to a class-based Python decorator implementing `__call__()`.

### Performance implications

Templates and inlineable lambda expressions can reduce abstraction overhead.

The actual cost depends on optimization, callable complexity, allocation behavior, and wrapper composition.

Memoization introduces storage and lookup costs but can reduce repeated computational work.

## 13. Java 17 Implementation Perspective

Java does not use Python's direct `@decorator` function syntax.

Equivalent functionality can be implemented using functional interfaces, lambda expressions, wrapper classes, annotations, and dynamic proxies.

The Java implementation separates decorator configuration from execution.

### Functional interfaces

The `Operation` interface represents an executable operation.

The `Decorator` interface accepts an operation and returns another operation.

This structure allows decorators to be composed without modifying the original business implementation.

### Runtime annotations

The `@Audited` annotation attaches metadata to a method.

The annotation itself does not automatically execute audit logic.

An interceptor or reflection-based mechanism must inspect the annotation and perform the corresponding operation.

### Dynamic proxies

The `AuditInvocationHandler` intercepts calls made through a proxy.

It can inspect annotations, record execution information, invoke the underlying implementation, and propagate failures.

Dynamic proxies operate through interfaces and are useful for enterprise service boundaries.

## 14. PostgreSQL Data Model

The PostgreSQL implementation models the operational lifecycle of decorator execution.

It does not attempt to store or execute Python function objects inside the database.

Instead, it records decorator definitions, configurations, pipeline composition, execution attempts, and audit events.

### Relational structure

    Users
      |
      +---- User Roles
      |
      +---- Decorators
                |
                +---- Decorator Versions
                |          |
                |          +---- Pipeline Stages
                |                       |
                |                       +---- Pipelines
                |                                  |
                |                                  +---- Executions
                |                                             |
                |                                             +---- Events
                |
                +---- Cache Statistics

    Execution Policies
          |
          +---- Pipelines

### Main tables

| Table | Responsibility |
|---|---|
| `users` | Stores system users |
| `roles` | Defines application roles |
| `user_roles` | Associates users with roles |
| `decorators` | Registers decorator definitions |
| `decorator_versions` | Stores versioned configurations |
| `execution_policies` | Defines retry and duration limits |
| `pipelines` | Stores execution pipelines |
| `pipeline_stages` | Defines decorator order |
| `executions` | Records execution attempts |
| `execution_events` | Stores execution audit events |
| `decorator_cache_statistics` | Stores cache performance metrics |

### Integrity controls

The database uses:

- Primary keys for record identity.
- Foreign keys for relational consistency.
- Unique constraints for decorator names and versions.
- Check constraints for valid numerical ranges.
- JSONB validation for configuration objects.
- Indexes for frequent retrieval operations.
- Triggers for execution-state enforcement.
- Functions for pipeline eligibility.
- Procedures for transactional execution completion.

### Execution states

The database supports:

`PENDING → RUNNING → SUCCEEDED`

Alternative terminal outcomes are:

`RUNNING → FAILED`

`RUNNING → CANCELLED`

Terminal execution states cannot be changed through ordinary updates.

The transition trigger enforces this restriction.

The completion procedure locks the relevant execution row before changing its state.

This prevents concurrent completion requests from independently processing the same execution record.

## 15. Decorator Execution Workflow

The implementations follow a common operational sequence.

    Function Definition
          |
          v
    Decorator Configuration
          |
          v
    Wrapper Construction
          |
          v
    Function Invocation
          |
          v
    Validation and Authorization
          |
          v
    Logging and Instrumentation
          |
          v
    Original Business Operation
          |
          v
    Result or Exception
          |
          v
    Audit and Performance Recording

The exact order depends on decorator composition.

Validation and authorization should normally execute before sensitive business operations.

Logging and auditing can surround these checks to capture failures.

Caching should only be applied where its consistency and invalidation behavior are understood.

## 16. Important Technical Distinctions

| Concept | Meaning |
|---|---|
| Decorator | A callable transformation that wraps another callable or class |
| Wrapper | The replacement callable returned by a decorator |
| Closure | A function retaining access to enclosing variables |
| Higher-order function | A function that accepts or returns another function |
| Memoization | Reusing results from earlier calls |
| Instrumentation | Recording execution behavior |
| Interceptor | A mechanism that intercepts an operation |
| Annotation | Metadata associated with program elements |
| Dynamic proxy | An object that forwards intercepted method calls |
| Composition | Combining multiple transformations into one execution pipeline |

Decorators are not the same as inheritance.

Inheritance extends or specializes class behavior through a class hierarchy. Decorators modify behavior through wrapping and composition.

Decorators are also distinct from metaclasses. Metaclasses customize class creation, whereas ordinary function decorators operate on an already-created function object.

## 17. Failure Handling and Edge Cases

The source implementations explicitly address several failure conditions.

| Failure | Handling |
|---|---|
| Non-callable decorator input | Reject invalid callable objects |
| Invalid retry configuration | Raise a validation exception |
| Negative calculation inputs | Reject before business execution |
| Missing authorization | Raise a permission error |
| Unhashable cache arguments | Reject unsupported cache keys |
| Excessive cache growth | Apply bounded eviction |
| Retry exhaustion | Propagate the final failure |
| Asynchronous function misuse | Require an asynchronous callable |
| Invalid pipeline stage | Reject through database constraints or triggers |
| Illegal execution transition | Reject through database trigger enforcement |

Other production concerns include:

- Thread safety of shared decorator state.
- Recursive decorator application.
- Cache invalidation.
- Duplicate external side effects.
- Logging sensitive information.
- Asynchronous task cancellation.
- Exception preservation.
- Wrapper signature changes.
- Reentrancy.
- Monitoring overhead.

## 18. Performance and Security Considerations

### Performance

Every wrapper adds some execution overhead.

The effect is generally small for ordinary business operations but may become relevant in high-frequency computational paths.

Useful practices include:

- Avoid unnecessary nested wrappers.
- Cache expensive deterministic calculations.
- Bound cache memory.
- Measure execution using monotonic clocks.
- Avoid blocking calls in asynchronous wrappers.
- Use appropriate indexes for execution history.
- Monitor event-table growth.

### Security

Decorators can provide useful enforcement boundaries, but they should not be treated as the entire security architecture.

Important controls include:

- Authenticate users through trusted mechanisms.
- Derive roles from trusted authorization data.
- Validate external input.
- Avoid exposing sensitive function arguments in logs.
- Protect database credentials.
- Restrict database permissions.
- Use transaction boundaries for state-changing operations.
- Prevent retries from duplicating non-idempotent actions.
- Audit privileged operations.

A decorator that performs authorization checks must not rely on an identity object supplied without verification by an untrusted caller.

## 19. Execution and Compilation

### Python

The Python file uses standard-library modules only.

Requirements:

- Python 3.10 or later.

Execution:

- Save the source as `decorators.py`.
- Run with `python decorators.py`.

### JavaScript

Requirements:

- Node.js 18 or later.

Execution:

- Save the source as `decorators.js`.
- Run with `node decorators.js`.

### C++17

Requirements:

- A C++17-compatible compiler.

Compilation:

- Compile using `g++ -std=c++17 -Wall -Wextra -Wpedantic -O2 decorators.cpp -o decorators`.

Execution:

- Run the resulting executable.

### Java 17

Requirements:

- JDK 17.

Compilation:

- Compile using `javac DecoratorApplication.java`.

Execution:

- Run using `java DecoratorApplication`.

### PostgreSQL

Requirements:

- PostgreSQL 14 or later.
- Permission to create the `decorator_lab` schema and its database objects.

Execution:

- Execute `decorators.sql` using a PostgreSQL client.
- Inspect the execution report, cache report, pipeline stages, and audit events.

The SQL script uses a transaction to ensure that schema creation and sample-data initialization are applied atomically.

## 20. Educational and Engineering Outcomes

The implementations demonstrate decorators as a reusable software design mechanism rather than a syntax feature alone.

The Python implementation focuses on closures, callable objects, metadata, asynchronous wrappers, caching, retries, and policy enforcement.

The JavaScript implementation demonstrates higher-order functions, Promises, event-driven pipelines, and function composition.

The C++17 implementation demonstrates generic callable wrappers, lambda captures, templates, and stateful function objects.

The Java 17 implementation demonstrates functional interfaces, annotations, reflection, and dynamic proxies.

The PostgreSQL implementation provides a relational operational model for decorator registration, configuration, execution, auditing, and performance reporting.

Together, these implementations establish how behavior can be separated from business logic, composed systematically, validated at execution boundaries, and monitored through application and database mechanisms.
