# Python Generators: Lazy Evaluation, Iteration and Streaming

## 1. Technical scope

A generator is an object that produces values on demand rather than constructing an entire result collection before processing begins.

Python generators are particularly useful for:

- Large datasets.
- File processing.
- Data transformation pipelines.
- Event processing.
- Database result consumption.
- Incremental calculations.
- Memory-constrained applications.
- Asynchronous data sources.

The five implementations examine generator-related concepts through different engineering approaches:

| Implementation | Engineering focus |
|---|---|
| Python | Native generators, suspension, delegation and asynchronous production |
| JavaScript | Iterator protocols, asynchronous generators and backpressure |
| C++17 | Explicit iterator state machines and pull-based production |
| Java 17 | Generator abstractions, immutable data and enterprise processing |
| PostgreSQL | Set-returning functions, cursors and resumable stream processing |

## 2. Understanding generators

A conventional function executes its statements and returns a result. A generator function uses `yield` to produce a value while preserving its execution state.

For example, a function that returns a list of integers must construct the collection before returning it. A generator can produce the same integers individually.

The central distinction is:

| Property | Ordinary function | Generator function |
|---|---|---|
| Execution | Runs until return | Suspends at yield |
| Output | Usually one return value | A sequence of yielded values |
| State | Ends after return | Preserved between yields |
| Memory | May retain a complete collection | Can retain only current processing state |
| Consumption | Receives a completed result | Produces values on demand |
| Completion | Return statement | StopIteration or equivalent termination |

A Python generator implements the iterator protocol through `__iter__()` and `__next__()`.

Calling a generator function does not immediately execute its complete body. It returns a generator object. Execution begins when the consumer requests the next value.

## 3. Generator execution lifecycle

A generator follows a suspended execution model.

    Generator function called
            |
            v
    Generator object created
            |
            v
    next() requests a value
            |
            v
    Generator executes
            |
            v
    yield returns one value
            |
            v
    Execution state is preserved
            |
            v
    Consumer requests another value
            |
            v
    Execution resumes
            |
            v
    return or exhaustion
            |
            v
    StopIteration

The generator retains local variables, the current instruction position and its execution context between yields.

This makes it possible to implement sequences without storing every result.

## 4. Python implementation

The Python program demonstrates the native generator model and its associated language features.

### Generator functions

A generator function contains at least one `yield` expression.

The `count_up_to()` function maintains a counter and yields each value individually.

Its memory requirement is constant with respect to the number of generated integers because it retains only the current counter and limit.

### Generator expressions

Generator expressions use compact expression syntax.

They are useful when the transformation is simple and does not require a separate named function.

Unlike list comprehensions, they do not immediately construct a complete result list.

A generator expression is also single-pass. Once its values have been consumed, it cannot be restarted.

### Infinite generators

The Fibonacci and prime-number generators demonstrate sequences without predetermined endpoints.

Infinite generators must be consumed through bounded operations.

The implementation uses `itertools.islice()` to retrieve a limited number of results.

Without a termination condition, converting an infinite generator directly into a list would not complete.

### Lazy pipelines

The transaction-processing example separates:

- Record validation.
- Transaction object creation.
- Filtering.
- Result consumption.

Each stage receives an iterable and produces an iterator.

The pipeline does not require an intermediate list between stages.

For a pipeline containing \(n\) input records, the processing time is generally \(O(n)\), excluding the cost of individual transformations.

The additional memory requirement is determined by the state retained by the pipeline rather than by the complete input size.

### `yield from`

The `yield from` expression delegates value production to another iterable.

It simplifies generator composition and allows one generator to combine multiple sources.

### Generator communication

The `send()` method transmits a value into a suspended generator.

This supports stateful processing, including:

- Running averages.
- Incremental calculations.
- Interactive processing.
- Cooperative workflows.

The generator must be started before sending a non-`None` value.

### Generator exceptions

Generators can be terminated or influenced through:

- `close()`
- `throw()`
- Normal exhaustion.
- Exceptions raised during execution.

A `finally` block is important for releasing resources when a generator is closed or exits unexpectedly.

### File streaming

The JSON Lines example reads records individually.

It does not load the entire file into memory.

Malformed records are logged and skipped. This is useful when processing files that contain independent records and occasional invalid entries.

The file is opened within the generator, so its lifetime is associated with iteration. Consumers should close partially consumed generators when deterministic cleanup is required.

### Asynchronous generators

An asynchronous generator combines `async def` with `yield`.

It is consumed using `async for`.

Asynchronous generators are useful when values originate from operations that may wait for external activity, such as network requests, database access or asynchronous file processing.

They differ from ordinary generators because consumers must use asynchronous iteration.

## 5. JavaScript implementation

JavaScript provides generator functions through `function*`.

The resulting generator objects implement the iterator protocol.

### Iterator protocol

A JavaScript iterator exposes a `next()` method.

The method returns an object containing:

| Field | Meaning |
|---|---|
| `value` | Produced value |
| `done` | Whether iteration has completed |

JavaScript generators also support `return()` and `throw()`.

These operations make generator lifecycle management explicit.

### Generator delegation

The `yield*` expression delegates iteration to another iterable or generator.

The combined stream demonstrates how independently defined sequences can be composed.

### Lazy map and filter

The implementation defines separate `mapGenerator()` and `filterGenerator()` functions.

These functions do not build complete arrays. They produce values as the consumer requests them.

The resulting architecture resembles functional data-processing pipelines.

### Asynchronous generators

An asynchronous generator uses `async function*`.

Its consumer uses `for await...of`.

The asynchronous number generator demonstrates nonblocking scheduling through `setImmediate()`.

The cancellation example checks an `AbortSignal` before producing additional values.

### Backpressure

Backpressure occurs when a producer can generate data faster than a downstream consumer can accept it.

The file-writing implementation checks the writable stream's return value.

When the internal buffer becomes full, the producer waits for the `drain` event.

This prevents unlimited buffering during high-volume processing.

### Resource management

The `finally` block in the managed resource generator executes when iteration finishes normally or the generator is explicitly closed.

This mechanism is important when a generator manages files, streams or other resources.

## 6. C++17 implementation

C++17 does not provide the native coroutine generator facility introduced in C++20.

The C++ implementation therefore uses explicit state management and standard iterator interfaces.

### Iterator state machine

The integer generator maintains:

- Current value.
- Upper boundary.
- Completion state.

Its iterator exposes dereferencing, increment and comparison operations.

This allows range-based iteration without creating an intermediate collection.

### Fibonacci generator

The Fibonacci implementation maintains two state variables.

Each increment computes the next sequence value.

The implementation checks for unsigned integer overflow before performing the addition.

This is important because integer arithmetic in C++ has defined but potentially undesirable wraparound behavior for unsigned types.

### Prime generation

The prime generator maintains discovered prime numbers and checks new candidates using previously discovered divisors.

The algorithm avoids checking divisors greater than the square root of the candidate.

The implementation uses a vector because discovered primes are required for subsequent calculations.

### Pull-based stream abstraction

The `PullStream` class exposes an optional result.

An empty `std::optional` indicates that the stream is exhausted.

This makes termination explicit without relying on sentinel values that might conflict with valid data.

### Memory and performance

The C++ implementation distinguishes between two strategies:

- Lazy production through iterator state.
- Materialized results through vectors.

The first avoids storing the complete generated sequence. The second is appropriate when repeated access or random indexing is required.

## 7. Java 17 implementation

Java does not provide a native `yield` statement for ordinary generator functions.

The Java implementation uses a custom functional interface.

The `Generator<T>` interface exposes a `next()` method returning `Optional<T>`.

### Optional-based termination

An `Optional` distinguishes between a produced value and exhaustion.

This avoids requiring special sentinel values.

### Iterable adapter

The adapter converts a generator into an `Iterable`.

It uses a buffered iterator to avoid requesting the same generated value more than once during repeated `hasNext()` calls.

The adapter also provides compatibility with Java's enhanced `for` loop and stream-processing APIs.

### Generic transformations

The `map()` and `filter()` methods use Java functional interfaces.

The resulting pipelines separate data production from transformation.

The `take()` operation provides bounded consumption of potentially infinite sources.

### Immutable domain records

The transaction model uses a Java record.

Its compact constructor validates the supplied data and normalizes the category.

This creates an immutable representation suitable for enterprise processing.

### Enterprise processing

The transaction stream applies a minimum amount requirement before returning a record.

The batch generator groups a source into bounded collections.

The implementation uses `List.copyOf()` so consumers cannot modify generated batches.

### Numeric limits

The Fibonacci generator uses `Math.addExact()`.

If the next value cannot fit into a Java `long`, the sequence terminates instead of silently producing an incorrect result.

## 8. PostgreSQL implementation

PostgreSQL does not implement Python's generator suspension model directly.

It provides related mechanisms for producing and consuming query results incrementally.

The SQL implementation demonstrates three relevant approaches.

### Set-returning functions

A PostgreSQL function can return multiple rows using `RETURNS SETOF` or `RETURNS TABLE`.

The `generate_numbers()` function uses `RETURN NEXT` to append individual results to its result set.

The Fibonacci function uses the same mechanism for a stateful numerical sequence.

A significant implementation distinction is that PL/pgSQL set-returning functions can materialize their results before returning them to the caller.

They should not automatically be treated as constant-memory replacements for Python generators.

### SQL filtering

The filtered record function selects source records satisfying a minimum amount.

Indexes support frequently used filtering and ordering operations.

The database can optimize relational operations without requiring application code to load the complete source table.

### Cursor-based processing

A cursor provides a mechanism for fetching bounded groups of rows.

The SQL script demonstrates fetching two records at a time.

This is useful when an application needs controlled consumption of a query result.

A cursor generally requires an appropriate transaction or session context.

### Checkpoint-based processing

The stream-processing model introduces persistent execution state.

Each job has:

- A unique identifier.
- A minimum processing threshold.
- A batch size.
- A processing status.
- A checkpoint.

The checkpoint records the last processed source identifier and the number of processed records.

This permits processing to resume from a stored position rather than restarting the complete operation.

### Idempotency

The `yielded_records` table has a composite primary key consisting of `job_id` and `record_id`.

This prevents a source record from being registered more than once for the same job.

The batch-processing procedure uses `ON CONFLICT DO NOTHING` to handle repeated processing attempts safely.

### Transaction handling

The batch procedure updates yielded records, checkpoints and execution logs within the same transaction.

If the operation fails and the transaction is rolled back, these changes are rolled back together.

This prevents a checkpoint from advancing independently of its corresponding record-processing operation.

## 9. Important distinctions

| Concept | Meaning |
|---|---|
| Iterable | An object capable of supplying an iterator |
| Iterator | An object that provides successive values |
| Generator function | A function that suspends execution when producing values |
| Generator object | The iterator created by calling a generator function |
| `yield` | Produces a value and suspends execution |
| `next()` | Requests the next value |
| `send()` | Sends a value into a suspended Python generator |
| `yield from` | Delegates production to another iterable |
| Lazy evaluation | Delays computation until a value is requested |
| Generator pipeline | Multiple lazy processing stages connected together |
| Asynchronous generator | Produces values through asynchronous iteration |
| Backpressure | Controls production when downstream consumption is slower |
| Checkpoint | Persisted information identifying processing progress |

## 10. Memory and computational complexity

The memory requirement of a generator depends on the state it retains, not simply on the number of values it produces.

For a generator that produces \(n\) integers while retaining one counter:

\[
T(n)=O(n)
\]

\[
S(n)=O(1)
\]

For a list containing all \(n\) integers:

\[
T(n)=O(n)
\]

\[
S(n)=O(n)
\]

These comparisons assume that the output itself is not retained by the generator consumer.

If the consumer converts a generator into a list, the resulting memory requirement becomes \(O(n)\).

| Operation | Typical time | Additional memory |
|---|---:|---:|
| Sequential integer generation | \(O(n)\) | \(O(1)\) |
| Generator filtering | \(O(n)\) | \(O(1)\) |
| Generator mapping | \(O(n)\) | \(O(1)\) |
| Bounded batching | \(O(n)\) | \(O(b)\) |
| Fibonacci generation | \(O(n)\) | \(O(1)\) |
| Incremental prime generation | Depends on candidate and discovered primes | \(O(p)\) |
| Materializing a generator | \(O(n)\) | \(O(n)\) |

Here, \(b\) represents the batch size and \(p\) represents the number of discovered primes.

## 11. Failure conditions and edge cases

Production generator implementations must consider more than successful iteration.

Important conditions include:

- Negative sequence limits.
- Invalid batch sizes.
- Infinite sequences consumed without bounds.
- Repeated consumption of exhausted generators.
- Invalid source records.
- Exceptions during transformation.
- Early termination.
- Resource cleanup.
- Integer overflow.
- Invalid asynchronous operations.
- Slow consumers and excessive buffering.
- Duplicate processing after interruption.
- Inconsistent checkpoints.

The implementations demonstrate validation and failure handling in their respective languages.

## 12. Security and production considerations

Generators are useful for processing large or untrusted inputs, but lazy execution does not automatically make an application secure.

Important controls include:

- Validate records before processing them.
- Restrict maximum sequence lengths and batch sizes.
- Avoid loading unbounded external input into memory.
- Validate numeric values for non-finite numbers.
- Close resources when iteration terminates early.
- Log failures without exposing sensitive record contents.
- Use parameterized SQL for application-supplied values.
- Apply database permissions according to processing responsibilities.
- Make repeated batch execution idempotent.
- Persist progress transactionally.
- Apply cancellation and timeout controls to long-running streams.

Generator pipelines should also avoid retaining references to already processed records unnecessarily.

## 13. Practical applications

| Application | Generator mechanism |
|---|---|
| Large CSV or JSONL files | Record-by-record iteration |
| Financial transaction processing | Lazy validation and filtering |
| Event-driven systems | Incremental event production |
| Data engineering | Composable transformation pipelines |
| Scientific computing | Incremental numerical sequences |
| Network applications | Asynchronous generators |
| File transfer | Backpressure-aware streaming |
| Database processing | Cursors and bounded fetching |
| Long-running batch jobs | Checkpointed processing |
| Monitoring systems | Incremental event consumption |

## 14. Limitations and design trade-offs

Generators are not always the appropriate data structure.

A list or another materialized collection is preferable when:

- Random access is required.
- The data must be traversed repeatedly.
- The complete result must be shared between multiple consumers.
- The output must be sorted before processing.
- The result is sufficiently small that materialization simplifies the implementation.

A generator is preferable when:

- Sequential consumption is sufficient.
- The input is large.
- Intermediate results need not be retained.
- Processing can stop after a limited number of values.
- The source can produce records incrementally.

A generator is generally single-pass. A second consumer should not assume that it can restart an already exhausted generator.

The language implementations also have different capabilities. Python provides native generators, JavaScript provides synchronous and asynchronous generator functions, C++17 requires explicit iterator or state-machine designs, and Java uses iterator abstractions and functional composition.

PostgreSQL provides set-returning functions and cursor-based consumption, but these mechanisms have different execution and resource-management semantics from Python generators.

## 15. Implementation execution

| Language or platform | File | Execution |
|---|---|---|
| Python | `generators.py` | `python generators.py` |
| JavaScript | `generators.js` | `node generators.js` |
| C++17 | `generators.cpp` | `g++ -std=c++17 -O2 -Wall -Wextra -pedantic generators.cpp -o generators` |
| Java 17 | `GeneratorsDemo.java` | `javac GeneratorsDemo.java` followed by `java GeneratorsDemo` |
| PostgreSQL | `generators.sql` | Execute using `psql` against a PostgreSQL database |

The Python, JavaScript, C++17 and Java 17 programs include executable demonstrations and validation tests. The PostgreSQL script creates the schema, sample data, processing functions, procedures, triggers, reporting views and cursor demonstrations within a transaction.
