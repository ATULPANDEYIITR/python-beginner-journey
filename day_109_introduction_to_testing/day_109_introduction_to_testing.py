#!/usr/bin/env python3
"""Day 109: Introduction to software testing.

Run: python day_109_introduction_to_testing.py

This dependency-free example introduces test cases, assertions, Arrange-Act-
Assert, boundary testing, negative testing, and a small test runner. Later
days use unittest and pytest for larger test suites.
"""

from collections.abc import Callable
from dataclasses import dataclass


# Production code: small functions with clear, testable behaviour.
def calculate_average(values: list[float]) -> float:
    """Return the arithmetic mean; an empty collection has no mean."""
    if not values:
        raise ValueError("values must not be empty")
    return sum(values) / len(values)


def classify_score(score: int) -> str:
    """Classify an integer score on a 0-100 scale."""
    if isinstance(score, bool) or not isinstance(score, int):
        raise TypeError("score must be an integer")
    if not 0 <= score <= 100:
        raise ValueError("score must be between 0 and 100")

    if score >= 90:
        return "excellent"
    if score >= 60:
        return "pass"
    return "needs improvement"


@dataclass
class TestResult:
    passed: int = 0
    failed: int = 0


def run_test(name: str, test: Callable[[], None], result: TestResult) -> None:
    """Run one test and record success or failure without hiding the error."""
    try:
        test()
    except Exception as error:  # a test runner must report unexpected failures
        result.failed += 1
        print(f"FAIL: {name}: {type(error).__name__}: {error}")
    else:
        result.passed += 1
        print(f"PASS: {name}")


def test_average_happy_path() -> None:
    # Arrange
    numbers = [10, 20, 30]
    # Act
    actual = calculate_average(numbers)
    # Assert
    assert actual == 20


def test_average_decimal_values() -> None:
    assert calculate_average([1.5, 2.5]) == 2.0


def test_average_empty_input() -> None:
    try:
        calculate_average([])
    except ValueError as error:
        assert "empty" in str(error)
    else:
        raise AssertionError("Expected ValueError for empty input")


def test_score_boundaries() -> None:
    # Boundary-value analysis checks just below, at, and above thresholds.
    assert classify_score(59) == "needs improvement"
    assert classify_score(60) == "pass"
    assert classify_score(89) == "pass"
    assert classify_score(90) == "excellent"
    assert classify_score(100) == "excellent"


def test_score_invalid_inputs() -> None:
    for invalid in (-1, 101):
        try:
            classify_score(invalid)
        except ValueError:
            pass
        else:
            raise AssertionError(f"Expected ValueError for {invalid}")

    try:
        classify_score(True)
    except TypeError:
        pass
    else:
        raise AssertionError("Boolean values must not be accepted as scores")


def main() -> None:
    tests = [
        ("average happy path", test_average_happy_path),
        ("average decimal values", test_average_decimal_values),
        ("empty average input", test_average_empty_input),
        ("score boundary values", test_score_boundaries),
        ("invalid score values", test_score_invalid_inputs),
    ]

    result = TestResult()
    print("INTRODUCTION TO TESTING")
    for name, test in tests:
        run_test(name, test, result)

    print(f"\nSummary: {result.passed} passed, {result.failed} failed")
    if result.failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
