# Day 112: Mocking, Debugging, and Logging

## 1. Learning objective

Debugging helps locate the cause of a defect. Logging records useful runtime information. Mocking replaces a dependency with a controlled object so a test can exercise application logic without relying on a real database, network service, or third-party system.

These techniques work together but solve different problems.

## 2. Logging

A log record normally includes a severity, a message, a timestamp, and context.

Common Python logging levels are:

| Level | Typical use |
|---|---|
| DEBUG | Detailed development diagnostics |
| INFO | Normal application milestones |
| WARNING | Unexpected condition that does not stop the operation |
| ERROR | Operation failed |
| CRITICAL | Severe failure that may stop the application |

Use a module-level logger and configure handlers at the application entry point. Prefer parameterised logging, such as logger.info("Loaded %d records", count), instead of building strings unnecessarily.

Do not log passwords, tokens, full payment details, private keys, or sensitive personal data. Logs should support diagnosis without becoming a source of data leakage.

## 3. Debugging

A useful debugging sequence is:

1. Reproduce the issue with a small input.
2. Read the complete exception and traceback.
3. Identify the first application frame relevant to the defect.
4. Inspect local values and control flow.
5. Form one hypothesis and test it.
6. Add a regression test after fixing the issue.

Python includes the pdb debugger. Run:

    python -m pdb day_112_mocking_debugging_and_logging.py

Inside pdb, common commands include n (next), s (step into), p expression (print a value), l (list source), c (continue), and q (quit).

A breakpoint() call can also pause execution at a selected line. Remove temporary breakpoints before normal release runs.

## 4. Mocking and dependency injection

The reserve_stock function receives an InventoryRepository instead of constructing a database connection internally.

This design is called dependency injection. It separates business rules from the details of retrieving stock.

The Python example uses unittest.mock.Mock to:
- Return a known stock count.
- Verify the exact method and arguments used.
- Simulate insufficient stock.
- Raise a controlled connection failure through side_effect.
- Inspect the ordered call history.

Mocks are useful when interaction itself matters. A fake implementation is often simpler when the dependency has a small, stable interface.

## 5. Language comparisons

### JavaScript

The example injects a repository object and uses a fake that records calls. Node's inspector can be started with:

    node inspect day_112_mocking_debugging_and_logging.js

### C++17

The repository interface is a virtual class. The fake class implements the interface, returns deterministic values, and records requests. Larger projects can use GoogleMock.

### Java 17

An interface provides the dependency boundary. The example uses a fake implementation and java.util.logging. Mockito is commonly used for mocks in larger Java test suites.

### PostgreSQL

The SQL file writes reservation decisions to a temporary audit table, uses constraints to reject invalid state, and demonstrates a handled database exception. Application-level mocking is usually performed outside SQL.

## 6. Run the examples

| Language | Command |
|---|---|
| Python | python day_112_mocking_debugging_and_logging.py |
| JavaScript | node day_112_mocking_debugging_and_logging.js |
| C++17 | g++ -std=c++17 -Wall -Wextra -pedantic day_112_mocking_debugging_and_logging.cpp -o day112 |
| Java 17 | javac day_112_mocking_debugging_and_logging.java, then java Day112MockingDebuggingAndLogging |
| PostgreSQL | psql -U postgres -d postgres -f day_112_mocking_debugging_and_logging.sql |

## 7. Error handling practices

Catch an exception only when the code can recover, add useful context, or translate it into a meaningful application-level error. Do not write a broad except block that merely prints an error and continues with invalid state.

When logging an exception in Python, logger.exception records the traceback and should be called inside the exception handler.

## 8. Learning outcomes

After Day 112, you should be able to select an appropriate logging level, use a debugger to inspect program execution, replace a dependency with a mock or fake, verify interactions, simulate failures, and avoid exposing sensitive information in logs.
