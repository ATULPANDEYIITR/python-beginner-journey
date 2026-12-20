# Day 110: Unit Testing with unittest

## 1. Learning objective

The unittest module is included in Python's standard library. It provides a structured way to organise tests into classes and methods, create fresh test fixtures, group related checks, and report failures.

This lesson builds a small shopping cart and tests its behaviour in isolation.

## 2. unittest building blocks

### TestCase

A test class inherits from unittest.TestCase. Each method whose name begins with test is discovered and executed by the runner.

### setUp and tearDown

setUp runs before every test method and is a good place to create fresh objects or temporary test data. tearDown can release resources after a test. Tests should avoid sharing mutable state unless the shared state is deliberately managed.

### Assertions

Useful assertions include:

- assertEqual and assertNotEqual for equality.
- assertTrue and assertFalse for Boolean conditions.
- assertIn and assertNotIn for membership.
- assertIsNone and assertIsNotNone for None.
- assertRaises for expected exceptions.
- assertAlmostEqual for floating-point calculations.
- assertWarns for expected warnings.

Prefer these methods over bare print statements because unittest records failures with useful context.

### subTest

subTest runs related parameter cases while reporting which input failed. This is useful for validation tables and boundary cases.

## 3. Shopping cart example

The ShoppingCart class supports adding items, removing items, counting quantities, and calculating a subtotal.

The implementation checks item names, non-negative prices, positive integer quantities, and consistent prices for repeated items.

The tests verify:

1. Adding a new item.
2. Combining quantities for the same item.
3. Removing an item.
4. Rejecting unknown items.
5. Rejecting invalid names, prices, and quantities.
6. Preserving the cart when a write is rejected.

The last check is important: a failed operation should not leave the object in a partially modified state.

## 4. Run the Python tests

Run the file directly:

    python day_110_unit_testing_with_unittest.py

Run through unittest's module interface:

    python -m unittest -v day_110_unit_testing_with_unittest

The verbose runner prints each test method and its status.

## 5. Language equivalents

### JavaScript

Node.js provides the built-in node:test module and strict assertions. Run the file using:

    node --test day_110_unit_testing_with_unittest.js

### C++17

The C++ implementation provides a small fixture and test-function runner. For a larger C++ codebase, GoogleTest or Catch2 provide richer test discovery, fixtures, parameterised tests, and diagnostics.

### Java 17

The Java implementation is deliberately dependency-free. In a normal project, JUnit 5 is preferred. The equivalent structure uses @Test, @BeforeEach, assertEquals, assertThrows, and parameterised tests.

### PostgreSQL

The SQL implementation builds a temporary fixture, executes database operations, and uses PL/pgSQL blocks as assertions. CHECK constraints test invalid writes.

## 6. Test isolation and reliability

A test should be independent of the order in which it runs. The Python setUp method creates a new cart before every test. The SQL script wraps work in a transaction and rolls it back.

Database integration tests should use a dedicated test database or transaction isolation strategy. Never point destructive test scripts at production data.

## 7. Execution commands

| Language | Command |
|---|---|
| Python | python day_110_unit_testing_with_unittest.py |
| JavaScript | node --test day_110_unit_testing_with_unittest.js |
| C++17 | g++ -std=c++17 -Wall -Wextra -pedantic day_110_unit_testing_with_unittest.cpp -o day110 |
| Java 17 | javac day_110_unit_testing_with_unittest.java, then java Day110UnitTestingWithUnittest |
| PostgreSQL | psql -U postgres -d postgres -f day_110_unit_testing_with_unittest.sql |

## 8. Learning outcomes

After Day 110, you should be able to create TestCase classes, prepare isolated fixtures, use common assertion helpers, verify exceptions, run tests with unittest, and recognise equivalent testing facilities in other languages.
