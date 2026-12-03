# Iterators in Python

## Technical Scope

An iterator is an object that provides sequential access to elements without requiring the consumer to know how those elements are stored or generated.

Python uses two related protocols:

- **Iterable:** An object capable of returning an iterator through `iter()`.
- **Iterator:** An object that produces values through `__next__()` and returns itself through `__iter__()`.

The iterator protocol provides a common mechanism for processing lists, tuples, dictionaries, files, generators, custom collections and dynamically produced data.

This learning implementation examines Python iterators in depth and compares their design with JavaScript, C++17, Java 17 and PostgreSQL.

## 1. Iterable and Iterator Fundamentals

### Iterable objects

An iterable represents a source of values.

Examples include:

- Lists
- Tuples
- Strings
- Dictionaries
- Sets
- Ranges
- Files
- Generator objects
- Custom iterable classes

An iterable normally implements `__iter__()`.

Calling `iter(iterable)` requests an iterator.

### Iterator objects

An iterator maintains the current position in a sequence or data source.

It implements two methods:

| Method | Responsibility |
|---|---|
| `__iter__()` | Returns the iterator itself |
| `__next__()` | Returns the next value |

When no values remain, `__next__()` raises `StopIteration`.

The `for` statement handles this termination condition automatically.

### Fundamental relationship

    Iterable
       |
       | iter()
       v
    Iterator
       |
       | next()
       v
    Value 1
       |
       | next()
       v
    Value 2
       |
       | next()
       v
    StopIteration

An iterable can usually create multiple independent iterators. An iterator is generally stateful and one-shot.

## 2. Iterator Protocol in Python

The Python iterator protocol is the foundation of sequential processing.

The Python implementation defines `NumberIterator`, which maintains:

- Current position
- Stop boundary
- Increment or decrement step

The implementation supports ascending and descending iteration.

The range follows an exclusive stop boundary, matching the behavior of Python's built-in `range()`.

A zero step is rejected because it would prevent progress.

The implementation also distinguishes between a reusable iterable and a consumed iterator.

For example, `NumberRange` creates a new `NumberIterator` whenever `iter()` is called. Two iterators obtained from the same `NumberRange` maintain independent positions.

This separation is useful when multiple consumers need to traverse the same logical dataset.

## 3. Custom Iterators and State Management

Custom iterators are useful when values are obtained through business rules rather than directly from a collection.

The transaction example implements a stateful iterator that processes financial transactions.

Its filtering rule is:

- Read the next transaction.
- Compare its amount against a minimum threshold.
- Return qualifying transactions.
- Continue scanning when a transaction does not qualify.
- Raise `StopIteration` when the source is exhausted.

The iterator does not need to construct a second filtered collection.

This approach is useful for:

- Financial transaction processing
- Log analysis
- Event streams
- Monitoring systems
- Data validation
- Large sequential datasets

A custom iterator must also consider ownership and lifetime. If it refers to a mutable collection, changes to that collection can affect the values it subsequently produces.

## 4. Generator Functions

A generator function uses `yield` to produce values incrementally.

Unlike a conventional function that returns a completed result, a generator preserves its execution state between iterations.

The Python implementation includes `square_generator()`.

Its behavior can be represented as:

    Generator creation
          |
          v
    Initial suspended state
          |
          | next()
          v
    Calculate and yield square
          |
          | next()
          v
    Resume execution
          |
          v
    Produce next square
          |
          v
    Generator exhaustion

Generator functions are particularly useful when:

- The complete dataset is not required simultaneously.
- Producing each value is computationally expensive.
- Input data is too large for convenient materialization.
- A pipeline should stop as soon as sufficient results are available.

A generator object is an iterator. It is generally exhausted after its values have been consumed.

## 5. Generator Expressions

Generator expressions provide a compact way to create generators.

They use parentheses around an expression and iteration clauses.

They differ from list comprehensions in an important way.

| Property | List comprehension | Generator expression |
|---|---|---|
| Evaluation | Eager | Lazy |
| Initial storage | Complete result collection | Generator state |
| Reusability | Usually reusable | Usually one-shot |
| Memory usage | Stores generated results | Produces values on demand |
| Access | Supports indexing | Sequential consumption |

Generator expressions are useful for transformations that do not require random access.

The Python implementation demonstrates generating squared values and filtering them during consumption.

## 6. Lazy Evaluation

Lazy evaluation means that values are produced only when requested.

The `lazy_pipeline()` function demonstrates this behavior.

Creating the generator does not immediately process every input.

Processing starts when the consumer calls `next()` or begins a loop.

A typical pipeline is:

    Source
      |
      v
    Filtering
      |
      v
    Transformation
      |
      v
    Consumer

The pipeline can stop early without evaluating the entire source.

This reduces unnecessary computation when only a limited number of results are required.

Lazy evaluation does not automatically guarantee low memory usage. A generator may still retain references to large objects, buffers or external resources.

## 7. Mapping and Filtering

Two common iterator operations are mapping and filtering.

**Mapping** transforms each input value into an output value.

**Filtering** retains values that satisfy a predicate.

The Python implementation provides separate `map_iterator()` and `filter_iterator()` functions.

The JavaScript implementation uses generator functions to provide equivalent operations through the language's generator protocol.

These operations can be composed without creating intermediate lists.

Example processing structure:

    Input values
        |
        v
    Filter even numbers
        |
        v
    Multiply by ten
        |
        v
    Output iterator

The separation of transformation and filtering improves testability and allows different processing stages to be reused.

## 8. Iterator Exhaustion

Iterator exhaustion occurs when no additional values are available.

Python represents this state using `StopIteration`.

Important characteristics:

- An iterator normally cannot be restarted.
- Repeated calls after exhaustion continue to raise `StopIteration`.
- A new iterator must be obtained from the original iterable when another traversal is required.
- A generator can also be explicitly closed.

Exhaustion must be distinguished from invalid input.

`StopIteration` indicates normal completion, while `ValueError`, `TypeError` and other exceptions generally represent errors.

The Python implementation tests exhaustion explicitly.

## 9. Generator Control

Python generators provide additional control mechanisms.

### `send()`

The `send()` method transmits a value into a suspended generator.

The value becomes the result of the current `yield` expression.

The generator must first be started before a non-`None` value can be sent.

### `throw()`

The `throw()` method raises an exception inside the suspended generator.

This supports controlled exception injection.

### `close()`

The `close()` method requests termination of a generator.

It raises `GeneratorExit` inside the generator and allows cleanup operations to execute.

These mechanisms support more advanced stateful processing than simple sequential iteration.

## 10. Infinite Iterators and itertools

Some iterators do not naturally terminate.

Examples include:

- Natural number sequences
- Repeating patterns
- Continuous event sources
- Streaming data

Python's `itertools` module provides efficient iterator-building functions.

The implementation demonstrates:

| Function | Purpose |
|---|---|
| `count()` | Produces an arithmetic sequence |
| `cycle()` | Repeats an iterable |
| `repeat()` | Repeats a value |
| `chain()` | Combines multiple iterables |
| `accumulate()` | Produces cumulative results |
| `combinations()` | Generates combinations |
| `islice()` | Consumes a bounded portion |
| `batched()` | Groups values into batches |

`batched()` is available in Python 3.12 and later.

An important operational rule is never to materialize an unbounded iterator directly with `list()`.

Use bounded consumption through `islice()` or another explicit termination condition.

## 11. File Iteration

File objects support iteration directly.

Each iteration normally returns the next line.

This enables processing large files without loading their complete contents into memory.

The Python implementation uses a context manager:

- Open the file.
- Read lines sequentially.
- Process each line.
- Close the file automatically.

The context manager also ensures cleanup when an exception occurs.

For production file processing, consider:

- Encoding
- File permissions
- Maximum line length
- Malformed records
- Disk errors
- Resource cleanup
- Input validation

## 12. Asynchronous Iterators

Asynchronous iteration is designed for operations that may need to wait for external events or asynchronous I/O.

Python uses two asynchronous iterator methods:

| Method | Responsibility |
|---|---|
| `__aiter__()` | Returns an asynchronous iterator |
| `__anext__()` | Asynchronously produces the next value |

An asynchronous iterator terminates by raising `StopAsyncIteration`.

The `async for` statement handles this termination automatically.

The implementation includes:

- A custom asynchronous number iterator
- An asynchronous generator
- An asynchronous execution entry point

Asynchronous iteration is useful for:

- Network responses
- Database streaming
- Message consumption
- Asynchronous file processing
- Event-driven applications

Asynchronous iteration does not automatically make CPU-intensive processing faster. Its principal advantage is managing operations that spend time waiting.

## 13. Python Implementation Architecture

The Python file progresses from fundamental iterator behavior to more advanced processing patterns.

| Component | Technical purpose |
|---|---|
| `NumberIterator` | Implements the iterator protocol |
| `NumberRange` | Provides reusable iteration |
| `square_generator()` | Demonstrates generator functions |
| Generator expression | Demonstrates lazy computation |
| `lazy_pipeline()` | Demonstrates deferred execution |
| `TransactionIterator` | Implements stateful filtering |
| `ValidatedIterator` | Enforces validation during consumption |
| `configurable_generator()` | Demonstrates generator communication |
| `AsyncNumberIterator` | Implements asynchronous iteration |
| `async_generator()` | Produces asynchronous values |
| `process_readings()` | Implements a domain-specific processing pipeline |

The program uses standard-library functionality and does not require external packages.

Assertions validate core iterator behavior, range boundaries, exhaustion and invalid configurations.

## 14. JavaScript Iterator Architecture

JavaScript implements iteration through two protocols.

### Synchronous iterator protocol

An iterable exposes `Symbol.iterator`.

The iterator's `next()` method returns an object containing:

- `value`
- `done`

When `done` becomes `true`, iteration is complete.

### Asynchronous iterator protocol

An asynchronous iterable exposes `Symbol.asyncIterator`.

Its `next()` method returns a Promise that resolves to an iterator result.

JavaScript provides `for...of` and `for await...of` for consuming these protocols.

The JavaScript implementation demonstrates:

- Custom numeric iterators
- Reusable iterable classes
- Generator functions
- Lazy mapping and filtering
- Infinite generators
- Iterator composition
- Async generators
- Event-driven asynchronous iteration
- Validation and performance measurement

The `EventQueue` example provides an asynchronous event-consumption mechanism.

Unlike a simple array iterator, this queue can wait for future events when no values are available.

The queue also supports explicit closure.

The implementation uses Node.js standard-library modules and requires no third-party packages.

## 15. C++17 Iterator Architecture

C++ uses iterator types that provide access to container elements and integrate with Standard Template Library algorithms.

Iterator categories describe the operations supported by an iterator.

| Category | Main capability |
|---|---|
| Input | Read values sequentially |
| Output | Write values sequentially |
| Forward | Read and advance with multipass support |
| Bidirectional | Move forward and backward |
| Random access | Jump directly between positions |

C++17 also provides contiguous storage in containers such as `std::vector`, although contiguous iterators became a separately formalized standard iterator category in C++20.

### Custom iterator design

The C++ implementation includes:

- `IntegerRange`
- `VectorInputIterator`
- `TransactionFilter`

`IntegerRange::Iterator` implements a forward iterator.

The transaction filter implements lazy filtering through iterator advancement.

It scans the underlying collection until a qualifying transaction is located.

### Iterator traits

`std::iterator_traits` provides type information about an iterator.

Important associated types include:

- `iterator_category`
- `value_type`
- `difference_type`
- `pointer`
- `reference`

These types allow generic algorithms to work with different iterator implementations.

### STL integration

The implementation demonstrates:

- `std::find`
- `std::sort`
- `std::count_if`
- `std::accumulate`
- `std::distance`
- Reverse iterators

### Iterator invalidation

C++ containers can invalidate iterators when their structure changes.

For `std::vector`, inserting elements may invalidate iterators when reallocation occurs. Erasing an element invalidates iterators at and after the erased position.

The implementation demonstrates using the iterator returned by `erase()` rather than continuing with an invalid iterator.

The C++ program uses only standard C++17 facilities.

## 16. Java 17 Iterator Architecture

Java defines the `Iterable` and `Iterator` interfaces.

An iterable provides an iterator through `iterator()`.

An iterator provides:

- `hasNext()`
- `next()`
- Optional `remove()`

Unlike Python, Java's conventional iterator checks whether a next element exists through `hasNext()` before calling `next()`.

Calling `next()` after exhaustion raises `NoSuchElementException`.

### Custom generic iterator

The Java implementation defines a generic `FilteringIterator<T>`.

It maintains:

- A source iterator
- A predicate
- A buffered next value
- A prepared-state flag
- An exhaustion-state flag

The buffering mechanism prevents repeated predicate evaluation when `hasNext()` is called multiple times before `next()`.

### ListIterator

`ListIterator` extends ordinary sequential iteration.

It supports:

- Forward traversal
- Backward traversal
- Element replacement
- Element insertion
- Element removal

These additional operations make it appropriate for controlled modification of lists.

### Spliterator

`Spliterator` supports sequential and parallel traversal.

Its main methods include:

- `tryAdvance()`
- `forEachRemaining()`
- `trySplit()`
- `estimateSize()`
- `characteristics()`

`trySplit()` divides an iterable source into partitions when supported.

This capability supports parallel stream processing.

### Streams

Java streams provide a higher-level processing abstraction.

The implementation demonstrates:

- Filtering
- Mapping
- Aggregation
- Counting
- Stream creation from an iterable

Streams are lazy with respect to intermediate operations. Terminal operations trigger execution.

The Java implementation uses Java 17 records for immutable transaction data and contains no third-party dependencies.

## 17. PostgreSQL Sequential Processing

PostgreSQL is a relational database system and does not implement Python's object-level iterator protocol.

It provides database mechanisms for consuming ordered result sets incrementally.

The SQL implementation demonstrates four important approaches.

### Database cursors

A cursor provides controlled access to query results.

The example:

1. Opens a cursor.
2. Fetches one row.
3. Processes the returned record.
4. Continues until no records remain.
5. Closes the cursor.

The cursor operates within a transaction.

Long-running cursors can retain resources and transaction snapshots, so their lifetime should be controlled.

### Set-returning functions

A set-returning function produces multiple rows as a query result.

The `get_records()` function validates its inputs and returns records matching a source identifier and minimum value.

This allows the function to be composed with ordinary SQL operations.

### Keyset pagination

Keyset pagination uses a previously observed ordering key to identify the next page.

The example uses:

- A last-seen record identifier
- A page-size limit
- An indexed ordering key

Compared with large `OFFSET` values, keyset pagination can avoid scanning and discarding an increasing number of preceding rows.

It requires a stable ordering strategy. A unique ordering key is preferable.

### Recursive CTEs

A recursive common table expression repeatedly evaluates a query until its termination condition is reached.

The example produces a bounded sequence of integers and their squares.

Recursive CTEs are useful for hierarchical traversal and bounded recursive computations.

## 18. Database Batch Processing

The SQL implementation models a realistic sequential processing workflow.

Its relational structure is:

    Data Sources
         |
         v
       Records
         |
         v
    Processing Runs
         |
         v
    Processing Events
         |
         v
    Reporting and Aggregation

The schema includes:

| Table | Responsibility |
|---|---|
| `data_sources` | Identifies originating systems |
| `records` | Stores sequentially processed data |
| `processing_runs` | Tracks processing executions |
| `processing_events` | Records individual processing events |

### Batch procedure

`process_record_batch()` performs controlled processing.

It:

- Validates the source identifier.
- Validates the batch size.
- Checks whether the source is active.
- Creates a processing-run record.
- Selects pending records in identifier order.
- Locks selected records.
- Updates processing states.
- Writes processing events.
- Updates run statistics.

The `FOR UPDATE SKIP LOCKED` mechanism allows multiple workers to claim different available records without waiting for rows already locked by other workers.

It is useful for concurrent work queues.

A production implementation should also define retry behavior, stale processing recovery and idempotency rules.

### Transaction integrity

Database transactions ensure that related changes can be committed or rolled back together.

The example uses transaction boundaries around batch processing and demonstrates a savepoint.

The state-transition trigger prevents selected invalid transitions from being performed through ordinary updates.

The database also uses:

- Primary keys
- Foreign keys
- Unique constraints
- Check constraints
- Partial indexes
- Composite indexes
- Reporting views

These mechanisms enforce integrity and improve query efficiency.

## 19. Important Differences Across Languages

The same broad idea of sequential consumption is implemented differently in each language.

| Feature | Python | JavaScript | C++17 | Java 17 | PostgreSQL |
|---|---|---|---|---|---|
| Main abstraction | Iterator | Iterator | Iterator | Iterator | Cursor and result set |
| Creation | `iter()` | `Symbol.iterator` | `begin()` | `iterator()` | `DECLARE` / `OPEN` |
| Next value | `next()` | `next()` | `++` and dereference | `next()` | `FETCH` |
| Completion | `StopIteration` | `done: true` | End iterator | `hasNext()` | No fetched row |
| Lazy generation | `yield` | `yield` | Custom iterator | Custom iterator | Query execution |
| Async iteration | Async iterator protocol | Async iterator protocol | External mechanisms | External mechanisms | Database-specific asynchronous clients |
| Filtering | Generator pipeline | Generator pipeline | Custom iterator | Predicate iterator | SQL query |

The protocols are conceptually related but are not interchangeable.

Their behavior depends on each language's execution model, type system, memory management and resource lifecycle.

## 20. Performance Considerations

Iterator-based processing can reduce memory consumption by avoiding unnecessary intermediate collections.

Its practical performance depends on the source, processing operations and consumer.

| Design | Performance consideration |
|---|---|
| List materialization | Stores the complete result |
| Generator | Produces values incrementally |
| Generator pipeline | Avoids many intermediate collections |
| Database cursor | Provides controlled row fetching |
| Keyset pagination | Supports efficient ordered traversal |
| C++ random-access iterator | Supports constant-time positional access for suitable containers |
| Java Spliterator | Enables partitioning when supported |

Important distinctions:

- Lazy evaluation does not mean zero memory usage.
- A generator can retain references to previously created objects.
- A database cursor can retain transaction resources.
- C++ iterator operations have category-dependent complexity.
- Java parallel streams do not guarantee faster execution.
- Asynchronous iteration primarily helps with waiting and I/O coordination.

Performance must be measured using representative datasets.

## 21. Security and Reliability

Iterator implementations can introduce operational and security concerns.

### Input validation

Validate:

- Numeric boundaries
- Iterator steps
- Batch sizes
- Record identifiers
- Data formats
- Predicate inputs
- External source availability

### Resource management

Use appropriate cleanup mechanisms:

- Python context managers
- Java try-with-resources for resource-owning iterators
- C++ RAII
- Explicit JavaScript iterator cleanup through `return()` where supported
- PostgreSQL cursor closure and transaction completion

### Concurrent processing

Shared mutable data can create race conditions.

Use suitable synchronization or transaction controls.

PostgreSQL's `SKIP LOCKED` helps coordinate concurrent workers, but it does not replace application-level recovery and idempotency mechanisms.

### Failure handling

Distinguish:

- Normal iterator exhaustion
- Invalid input
- Processing failures
- Resource failures
- Concurrent modification
- Database transaction failures
- Asynchronous cancellation

Failure handling should preserve data integrity and prevent accidental loss or duplicate processing.

## 22. Complexity Analysis

For a sequence containing `n` elements:

| Operation | Typical complexity |
|---|---|
| Sequential traversal | O(n) |
| Generator creation | O(1) initial setup, excluding captured state |
| Generator next operation | Depends on generation logic |
| List indexing | O(1) |
| Linear search | O(n) |
| Filtering an entire sequence | O(n) |
| Mapping an entire sequence | O(n) |
| Sorting | O(n log n) |
| C++ random-access distance | O(1) |
| C++ forward-iterator distance | O(n) |
| Keyset page retrieval | Depends on index and filtering selectivity |

Memory consumption depends on whether results are materialized or consumed incrementally.

## 23. Execution Requirements

| File | Runtime | Execution |
|---|---|---|
| Python | Python 3.12+ | `python iterators.py` |
| JavaScript | Node.js | `node iterators.js` |
| C++17 | C++17 compiler | `g++ -std=c++17 -O2 iterators.cpp -o iterators` |
| Java | Java 17 | `javac Main.java` followed by `java Main` |
| PostgreSQL | PostgreSQL | Execute the SQL script using `psql` |

The Python implementation uses `itertools.batched()`, which requires Python 3.12 or later.

The JavaScript implementation uses Node.js built-in modules.

The C++17 implementation uses the standard library.

The Java implementation uses Java 17 language features, including records.

The PostgreSQL implementation creates its own schema and sample data. Running it again drops and recreates that schema, so it should be executed only in an appropriate learning or test database.

## 24. Practical Applications

Iterator-based processing is applicable to:

- Large dataset traversal
- Streaming log analysis
- Financial transaction processing
- Event-driven systems
- Network response consumption
- File processing
- Database record retrieval
- Sensor monitoring
- Batch processing
- Data transformation pipelines
- Sequential validation
- Memory-efficient computation

The central design decision is whether the application needs a reusable collection, a stateful iterator, a lazy generator, an asynchronous stream or a database-managed sequence of results.

Choosing the appropriate abstraction determines how data is produced, consumed, validated and managed throughout its lifecycle. 
