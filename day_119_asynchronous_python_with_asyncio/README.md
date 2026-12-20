# Day 119: Asynchronous Python with asyncio

## 1. Learning objective

Asynchronous programming is useful when a program spends time waiting for operations such as network communication, database access, file I/O, or timers.

Python's asyncio library provides an event loop and coroutine support. The async and await keywords allow a coroutine to pause while waiting, giving the event loop an opportunity to run another ready task.

Asynchronous programming is concurrency, not automatic CPU parallelism.

## 2. Coroutine basics

An async def function creates a coroutine function. Calling it returns a coroutine object. The coroutine must be awaited or scheduled as a task.

asyncio.run starts an event loop, runs the top-level coroutine, and shuts the loop down.

await marks a point where the current coroutine may suspend. It does not mean that the operation is guaranteed to run on another CPU core.

## 3. Running multiple operations

asyncio.gather waits for several awaitable operations and returns results in their input order.

Python 3.11 introduced asyncio.TaskGroup. A TaskGroup provides structured concurrency: the containing block waits for child tasks, and a failure cancels remaining tasks in the group before the error is reported.

The example uses asyncio.Semaphore to limit the number of simultaneously active tasks. This is useful when an API has a rate limit or a service should not receive too many requests at once.

## 4. Timeouts and cancellation

An operation that waits indefinitely can hold resources and prevent a workflow from finishing. Use timeouts around operations that may stall.

asyncio.wait_for applies a timeout and cancels the awaited operation when the limit is exceeded. Coroutines should allow cancellation to propagate and should clean up resources in finally blocks.

Cancellation is part of normal asynchronous control flow. Do not suppress CancelledError without a specific reason.

## 5. Python example

The demonstration simulates five I/O operations with asyncio.sleep. No actual network service is contacted.

Run:

    python day_119_asynchronous_python_with_asyncio.py

Python 3.11 or newer is required for TaskGroup and the modern timeout exception behaviour used here.

## 6. Other languages

### JavaScript

JavaScript uses Promises and async/await. Promise.all waits for a group of successful operations. Promise.allSettled records each success or failure. AbortController can signal cancellation to supported APIs.

### C++17

C++17 does not include language-level coroutine syntax. The example uses std::async and std::future as a standard-library asynchronous task pattern. wait_for can observe that a result is not ready, but it does not forcibly cancel an async task.

C++20 introduced language-level coroutine support. Libraries such as Boost.Asio provide established asynchronous I/O facilities.

### Java 17

CompletableFuture supports asynchronous execution and composition. allOf combines completion of several operations, and orTimeout provides a timeout boundary.

### PostgreSQL

The SQL example represents background work as jobs with pending, running, and completed states. An application worker claims jobs, performs I/O outside the database transaction, and records the result. SQL itself does not provide Python's coroutine event loop.

## 7. Run the examples

| Language | Command |
|---|---|
| Python | python day_119_asynchronous_python_with_asyncio.py |
| JavaScript | node day_119_asynchronous_python_with_asyncio.js |
| C++17 | g++ -std=c++17 -Wall -Wextra -pthread day_119_asynchronous_python_with_asyncio.cpp -o day119 |
| Java 17 | javac day_119_asynchronous_python_with_asyncio.java, then java Day119AsynchronousPythonWithAsyncio |
| PostgreSQL | psql -U postgres -d postgres -f day_119_asynchronous_python_with_asyncio.sql |

## 8. When to use asyncio

Use asyncio when the application performs many I/O-bound tasks and its libraries support asynchronous operations. Examples include web clients, asynchronous web servers, socket applications, and concurrent database clients.

Do not choose asyncio only because it sounds faster. A CPU-heavy function blocks the event loop unless it is moved to a process pool, worker thread, or another execution system.

## 9. Learning outcomes

After Day 119, you should be able to explain coroutines and the event loop, use async and await, run tasks concurrently, limit concurrency, apply timeouts, understand cancellation, and compare Python asyncio with Promise and future-based approaches.
