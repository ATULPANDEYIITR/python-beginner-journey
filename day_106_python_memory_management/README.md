# Python Memory Management

## 1. Overview

Python Memory Management is the process of allocating, tracking, organizing, and reclaiming memory used by application objects.

Python manages memory automatically through its memory management system. Developers generally do not manually allocate and release individual object memory locations.

The implementations in this project demonstrate a common memory-management model using a logical heap, object references, root references, and mark-and-sweep garbage collection.

The project provides five independent implementations:

1. Python 3
2. JavaScript (Node.js)
3. C++17
4. Java 17
5. PostgreSQL

All implementations solve the same underlying problem.

## 2. Problem Statement

Applications continuously create objects and establish references between them.

Some objects remain accessible through application roots, while others become unreachable.

An unreachable object occupies memory without contributing to the application's active object graph.

A memory management system must identify these objects and reclaim their allocated memory.

The simulator addresses the following requirements:

- Allocate objects with specified memory sizes.
- Assign unique object identifiers.
- Establish and remove object references.
- Register and remove root references.
- Identify reachable objects.
- Detect unreachable objects.
- Reclaim unreachable object memory.
- Maintain memory allocation statistics.
- Enforce maximum heap capacity.

## 3. Memory Management Concepts

### 3.1 Memory Allocation

Memory allocation reserves memory for newly created objects.

Each simulated object contains:

- Object identifier
- Allocated memory size
- References to other objects

The simulator maintains an allocated-memory counter.

### 3.2 Object References

An object can reference one or more other objects.

For example:

    A -> B -> C

Here, object A references B, and B references C.

If A is a registered root, all three objects remain reachable.

### 3.3 Root References

Roots represent references held by the active application environment.

Typical conceptual roots include:

- Global variables
- Active stack variables
- Runtime-managed references
- Other objects directly accessible to the application

The simulator explicitly registers roots using the ROOT command.

### 3.4 Garbage Collection

Garbage collection identifies objects that are no longer reachable.

The project implements mark-and-sweep garbage collection.

The algorithm has two phases.

**Mark phase**

Starting from registered roots, traverse the object reference graph.

Mark every reachable object.

**Sweep phase**

Examine all allocated objects.

Delete objects that were not marked during traversal.

Subtract their allocated sizes from the total memory counter.

### 3.5 Circular References

Circular references occur when objects reference one another.

Example:

    A -> B
    B -> A

A simple reference-counting approach can fail to reclaim these objects when no external references remain.

Mark-and-sweep handles this situation because neither object is reachable from an active root.

## 4. Implementation Architecture

All five implementations use the following logical architecture.

| Component | Responsibility |
|---|---|
| Heap | Stores allocated objects |
| HeapObject | Stores object metadata |
| Roots | Stores active root references |
| References | Tracks object relationships |
| Allocator | Creates new objects |
| Collector | Identifies unreachable objects |
| Statistics | Tracks memory consumption |

### Command Interface

All implementations support the following commands.

| Command | Description |
|---|---|
| ALLOC A 100 | Allocate object A using 100 bytes |
| ROOT A | Register A as a root |
| UNROOT A | Remove A from roots |
| LINK A B | Create a reference from A to B |
| UNLINK A B | Remove the reference |
| GC | Execute garbage collection |
| STATS | Display memory statistics |
| QUIT | Terminate the simulator |

Commands are case-sensitive in the C++ implementation. The other implementations normalize command names.

## 5. Python Implementation Details

The Python implementation uses:

- `dataclasses` for object representation.
- `dict` for heap storage.
- `set` for root and reference tracking.
- `list` as an iterative traversal stack.
- `argparse` for configurable memory limits.
- Exception handling for invalid operations.

Python provides automatic memory management through its runtime.

CPython primarily uses reference counting and supplements it with a cyclic garbage collector.

The simulator demonstrates a separate mark-and-sweep model to explain object reachability and circular-reference handling.

It does not replace or directly control Python's actual garbage collector.

### Python Execution

Save the implementation as:

    memory_management.py

Execute:

    python memory_management.py

Configure limits:

    python memory_management.py --max-objects 5000 --max-memory 5000000

No third-party packages are required.

## 6. JavaScript Implementation Details

The JavaScript implementation uses:

- `Map` for heap storage.
- `Set` for references and roots.
- Iterative graph traversal.
- Node.js readline for interactive input.
- Strict mode for safer JavaScript execution.

JavaScript engines automatically manage memory through garbage collection.

The simulator models object reachability independently of the JavaScript runtime.

### JavaScript Execution

Save as:

    memory_management.js

Execute:

    node memory_management.js

No external packages are required.

## 7. C++17 Implementation Details

The C++ implementation uses:

- `unordered_map` for heap storage.
- `unordered_set` for object references.
- `stack` for iterative traversal.
- `vector` for collected-object reporting.
- RAII through standard library containers.
- Exceptions for error handling.

C++ provides manual and automatic storage-management options.

The simulator uses standard library containers to manage its own internal resources safely.

It does not manually free native heap memory for individual simulated objects.

### C++17 Execution

Save as:

    memory_management.cpp

Compile:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic memory_management.cpp -o memory_management

Execute:

    ./memory_management

On Windows PowerShell:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic memory_management.cpp -o memory_management.exe

    .\memory_management.exe

## 8. Java 17 Implementation Details

The Java implementation uses:

- `HashMap` for heap objects.
- `HashSet` for references and roots.
- `ArrayDeque` for iterative traversal.
- `ArrayList` for garbage collection results.
- Java records are not required.
- Exception handling for invalid operations.
- Automatic resource management with try-with-resources.

Java uses automatic memory management through its JVM garbage collector.

The simulator represents a separate logical heap and does not invoke or replace JVM garbage collection.

### Java 17 Execution

Save as:

    MemoryManagement.java

Compile:

    javac MemoryManagement.java

Execute:

    java MemoryManagement

## 9. PostgreSQL Implementation Details

The SQL implementation uses relational tables to represent the memory model.

### Database Tables

**heap_objects**

Stores object identifiers and allocated sizes.

**memory_roots**

Stores active root references.

**object_references**

Stores directed relationships between objects.

**memory_configuration**

Stores maximum object and memory limits.

**memory_statistics**

Stores cumulative allocation and garbage collection statistics.

### Database Functions

| Function | Responsibility |
|---|---|
| allocate_object() | Allocate a logical object |
| add_root() | Register an object root |
| remove_root() | Remove an object root |
| link_objects() | Create an object reference |
| unlink_objects() | Remove an object reference |
| collect_garbage() | Execute mark-and-sweep |
| get_memory_statistics() | Return memory statistics |

The garbage collector uses a recursive common table expression to traverse reachable objects.

Foreign keys maintain referential integrity.

The allocation and collection functions use database locking to coordinate operations.

### PostgreSQL Execution

Save the SQL implementation as:

    memory_management.sql

Execute using PostgreSQL:

    psql -U postgres -d your_database -f memory_management.sql

The script creates a dedicated schema named `memory_management`.

Run it using a database role with permission to create schemas, tables, and functions.

The demonstration automatically allocates five objects, creates references, and executes garbage collection.

## 10. Example Execution

The following commands demonstrate the same scenario in the interactive implementations.

    ALLOC A 100
    ALLOC B 200
    ALLOC C 300
    ALLOC D 400
    ALLOC E 500

    ROOT A

    LINK A B
    LINK B C

    LINK D E
    LINK E D

    STATS

    GC

    STATS

### Expected Object Graph

Before garbage collection:

    A -> B -> C

    D -> E
    ^    |
    |____|

Object A is a root.

Objects B and C are reachable through A.

Objects D and E form an isolated circular reference.

### Expected Garbage Collection Result

| Object | Status | Reason |
|---|---|---|
| A | Retained | Registered root |
| B | Retained | Reachable from A |
| C | Retained | Reachable from B |
| D | Reclaimed | Unreachable |
| E | Reclaimed | Unreachable |

Expected memory accounting:

| Metric | Before GC | After GC |
|---|---:|---:|
| Objects | 5 | 3 |
| Allocated memory | 1500 bytes | 600 bytes |
| Reclaimed memory | 0 bytes | 900 bytes |

The simulator should report two collected objects.

## 11. Validation and Error Handling

The implementations validate:

- Object identifiers.
- Object identifier length.
- Allocation sizes.
- Duplicate allocations.
- Maximum object count.
- Maximum allocated memory.
- Root existence.
- Reference source existence.
- Reference target existence.
- Reference removal operations.
- Numeric input ranges.
- Invalid commands.

The implementations also handle:

- Empty heaps.
- Multiple roots.
- Self-references.
- Duplicate references.
- Circular references.
- Objects referenced by multiple parents.
- Repeated garbage collection.
- Objects that become unreachable after root removal.

The PostgreSQL implementation additionally uses primary keys, foreign keys, check constraints, and transactional execution.

## 12. Complexity Analysis

Let:

- V = Number of allocated objects.
- E = Number of object references.
- R = Number of registered roots.

| Operation | Average Time Complexity |
|---|---|
| Allocate object | O(1) |
| Register root | O(1) |
| Remove root | O(1) |
| Create reference | O(1) |
| Remove reference | O(1) |
| Memory statistics | O(V) |
| Mark phase | O(V + E) |
| Sweep phase | O(V) |
| Complete garbage collection | O(V + E) |

### Space Complexity

The heap requires O(V + E) storage.

The mark phase requires O(V) additional storage for reachable-object tracking and traversal.

The overall garbage collection space complexity is:

    O(V + E)

Hash-based implementations provide expected constant-time lookup and insertion, subject to hash distribution and implementation overhead.

## 13. Performance Considerations

The project uses iterative graph traversal instead of recursive traversal.

This avoids recursion-depth limitations for deeply connected object graphs.

Hash-based collections improve average lookup performance.

The garbage collector marks objects only once, preventing repeated processing of cyclic references.

Memory accounting is updated during allocation and reclamation.

The PostgreSQL implementation uses an index on reference targets and recursive graph traversal.

For production garbage collectors, further optimizations may include:

- Generational garbage collection.
- Incremental garbage collection.
- Concurrent garbage collection.
- Parallel marking.
- Memory compaction.
- Allocation arenas.
- Object pooling.
- Heap fragmentation monitoring.

## 14. Security and Reliability Considerations

The implementations apply several safeguards.

1. Object identifiers are restricted to a controlled character set.
2. Object sizes must be positive.
3. Configurable memory limits prevent excessive simulated allocation.
4. Duplicate allocations are rejected.
5. Invalid references are rejected.
6. Database relationships use foreign-key constraints.
7. Database allocation and collection operations use locking.
8. Iterative traversal avoids stack exhaustion from deep object graphs.

The configured memory limit applies to simulated object sizes, not actual process memory consumption.

## 15. Important Technical Distinctions

Python memory management should not be confused with this simulator's logical heap.

In CPython:

- Objects are allocated through Python's memory management infrastructure.
- Reference counting is the primary mechanism for reclaiming many objects.
- Cyclic garbage collection identifies unreachable reference cycles.
- The `gc` module exposes controls and diagnostic functionality for cyclic garbage collection.
- The `tracemalloc` module helps inspect Python memory allocations.
- The Python memory allocator uses specialized allocation strategies for small objects.

Other implementations also have their own memory management systems:

- JavaScript engines use runtime-specific garbage collectors.
- Java uses JVM-managed heap memory and garbage collection.
- C++ provides manual memory management, RAII, smart pointers, and standard containers.
- PostgreSQL manages its own server memory independently of application-level object graphs.

This project provides a common conceptual model for studying these different approaches.

## 16. Learning Outcomes

After completing this project, developers should understand:

1. How heap objects are represented.
2. How object references form directed graphs.
3. How root references determine object reachability.
4. Why circular references can create memory-management challenges.
5. How mark-and-sweep garbage collection works.
6. How memory allocation and reclamation are measured.
7. How different programming languages manage memory.
8. How database structures can represent memory-management algorithms.
9. How iterative traversal improves robustness.
10. How resource limits and validation improve reliability.

## 17. Project Summary

Python Memory Management is demonstrated through five independent implementations sharing a common logical object model.

The project covers allocation, references, roots, reachability, circular references, garbage collection, memory accounting, and validation.

The implementations are suitable for programming-language studies, algorithm development, memory-management experiments, and comparative software engineering exercises.
