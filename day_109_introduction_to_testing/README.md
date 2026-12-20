# Day 109: Introduction to Testing

## 1. Learning objective

Software testing checks whether a program behaves as expected. A test provides known inputs, performs an operation, and compares the actual result with an expected result.

This day introduces the basic vocabulary and method used throughout the remaining testing lessons.

## 2. Core testing concepts

### Test case

A test case describes one situation to verify. It normally contains input data, an action, an expected result, and a clear pass or fail condition.

### Assertion

An assertion expresses an expectation. For example, a calculator test may assert that adding 2 and 3 produces 5. If the assertion fails, the test has found a defect or an incorrect expectation.

### Arrange, Act, Assert

A readable test can be divided into three stages:

1. Arrange the required inputs and objects.
2. Act by calling the function or operation being tested.
3. Assert that the observed result matches the expected result.

### Positive and negative tests

A positive test checks valid input and normal behaviour. A negative test checks that invalid input is rejected safely and predictably.

### Boundary-value analysis

Many defects occur at limits. The score example checks values immediately below and at the pass and excellence thresholds. It also checks the minimum and maximum allowed values.

## 3. Example problem

The implementations contain two small functions:

- calculate_average calculates the mean and rejects empty input.
- classify_score validates a score from 0 through 100 and returns a category.

The test suite checks normal values, empty data, invalid ranges, data types, and threshold boundaries.

## 4. Test results

A successful run should report all test cases as PASS and finish with:

    Summary: 5 passed, 0 failed

The exact number and wording differ slightly between language implementations.

A test runner should return a non-zero exit status when one or more tests fail. This makes it possible for build tools and continuous-integration systems to detect a failed test run.

## 5. Implementations

### Python

The Python file uses a small dependency-free runner so the mechanics are visible. The run_test function isolates one test, reports its exception, and records the result.

### JavaScript

The JavaScript file uses Node.js assert. Assertions throw errors when expectations are not met.

### C++17

The C++ file uses a vector of named test functions and exceptions to report failures. A production C++ project can use GoogleTest or Catch2.

### Java 17

The Java file provides a small self-contained harness. In larger projects, JUnit is the standard testing choice. The same checks would become methods annotated with @Test.

### PostgreSQL

The SQL script inserts test data into a temporary table, calculates expected categories, compares actual and expected values, and raises an exception when the checks fail.

## 6. Execution instructions

| Language | Run |
|---|---|
| Python | python day_109_introduction_to_testing.py |
| JavaScript | node day_109_introduction_to_testing.js |
| C++17 | g++ -std=c++17 -Wall -Wextra -pedantic day_109_introduction_to_testing.cpp -o day109 |
| Java 17 | javac day_109_introduction_to_testing.java, then java Day109IntroductionToTesting |
| PostgreSQL | psql -U postgres -d postgres -f day_109_introduction_to_testing.sql |

The SQL script uses temporary data and rolls back the transaction.

## 7. Types of tests to recognise

- Unit tests focus on a small function or component.
- Integration tests check whether components work together.
- End-to-end tests exercise a complete user workflow.
- Regression tests ensure that an earlier defect does not return.
- Performance tests measure response time, throughput, and resource use.
- Security tests check access control, input handling, and misuse cases.

The examples here are small unit-level checks. They do not replace integration, performance, or security testing.

## 8. Test quality and limitations

Good tests should be deterministic, independent, readable, and repeatable. They should not depend on execution order or hidden external state. Avoid tests that only repeat the implementation logic without checking user-visible behaviour.

A passing test suite does not prove that software is defect-free. It shows that the tested cases met their expectations. Test coverage is useful for locating untested code, but high coverage alone does not guarantee useful assertions.

## 9. Learning outcomes

After Day 109, you should be able to explain test cases and assertions, write positive and negative tests, apply boundary-value analysis, structure a test using Arrange-Act-Assert, and interpret a test summary.
