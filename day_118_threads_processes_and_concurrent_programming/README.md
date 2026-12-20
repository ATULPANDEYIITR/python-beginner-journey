# Day 118: Threads, Processes, and Concurrent Programming

## 1. Learning objective

Concurrency allows multiple tasks to make progress during overlapping periods. Parallelism means tasks execute at the same time on different processing resources. A program can be concurrent without running every task simultaneously.

This lesson compares threads, processes, asynchronous operations, and database-level coordination.

## 2. Threads

A thread is an execution path inside a process. Threads share the process's memory and resources.

Threads are useful for I/O-bound work such as network requests, file operations, and waiting for remote services. Shared memory makes communication convenient, but it also creates risks such as race conditions and deadlocks.

Use locks, queues, immutable messages, or other synchronisation tools when data is shared between threads.

## 3. Processes

A process has its own address space and system resources. Processes provide stronger memory isolation and can run CPU-bound work in parallel across CPU cores.

Creating processes has more overhead than creating threads. Data sent to a worker may need to be serialised and copied.

### Python and the GIL

In standard GIL-enabled CPython builds, the Global Interpreter Lock limits simultaneous execution of Python bytecode by threads in one process. Threads can still be effective for I/O-bound work. Process pools can use multiple CPU cores for CPU-bound Python work. Python implementations and newer free-threaded builds may have different behaviour, so measure the runtime you use.

## 4. Futures and executors

An executor manages a group of workers. A future represents a result that may become available later.

Python provides ThreadPoolExecutor and ProcessPoolExecutor. Java provides ExecutorService and Future. C++17 provides std::thread, std::async, and std::future. Node.js provides Worker Threads for CPU-intensive JavaScript.

## 5. JavaScript concurrency

Node.js normally runs JavaScript callbacks on its event-loop thread. Asynchronous I/O lets the event loop continue while an operation is pending. Worker Threads create separate JavaScript execution contexts and are useful for CPU-heavy work.

Do not create one worker for every tiny operation. Worker creation and messaging have overhead.

## 6. Database concurrency

A database may receive work from many application threads or processes. Transactions, locks, isolation levels, and atomic updates coordinate those changes.

The SQL example uses a PostgreSQL task queue. FOR UPDATE SKIP LOCKED allows independent workers to claim different pending rows without waiting for rows already locked by another worker.

The SQL file illustrates database coordination. It does not create operating-system threads.

## 7. Run the examples

| Language | Command |
|---|---|
| Python | python day_118_threads_processes_and_concurrent_programming.py |
| JavaScript | node day_118_threads_processes_and_concurrent_programming.js |
| C++17 | g++ -std=c++17 -Wall -Wextra -pthread day_118_threads_processes_and_concurrent_programming.cpp -o day118 |
| Java 17 | javac day_118_threads_processes_and_concurrent_programming.java, then java Day118ThreadsProcessesAndConcurrentProgramming |
| PostgreSQL | psql -U postgres -d postgres -f day_118_threads_processes_and_concurrent_programming.sql |

Run Python process-pool programs from an importable script with a main guard. This is especially important on Windows, where worker processes start a fresh interpreter.

## 8. Common concurrency problems

- Race condition: output depends on timing of shared updates.
- Deadlock: tasks wait indefinitely for resources held by one another.
- Starvation: a task repeatedly fails to obtain a needed resource.
- Contention: workers spend too much time waiting for the same resource.
- Oversubscription: too many workers reduce performance through scheduling overhead.
- Lost update: one transaction overwrites another transaction's change.

Measure throughput and latency. More workers do not always mean a faster program.

## 9. Learning outcomes

After Day 118, you should be able to distinguish concurrency from parallelism, choose threads or processes for a workload, use a worker pool and future, identify shared-state risks, and explain how a database can coordinate multiple workers.
