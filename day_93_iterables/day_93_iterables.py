from __future__ import annotations

from collections import Counter, deque
from dataclasses import dataclass
from itertools import (
    chain,
    combinations,
    cycle,
    islice,
    pairwise,
    product,
    repeat,
    takewhile,
    zip_longest,
)
from typing import (
    Any,
    Callable,
    Generic,
    Iterable,
    Iterator,
    TypeVar,
)
from enum import Enum
import json
import logging
import math
import sys
import time

logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)

T = TypeVar("T")
U = TypeVar("U")

# ---------------------------------------------------------
# 1. ITERABLE FUNDAMENTALS
# ---------------------------------------------------------

def demonstrate_fundamentals() -> None:
    numbers = [10, 20, 30, 40]
    text = "PYTHON"
    coordinates = (12.5, 45.6)
    unique_values = {1, 2, 3}
    mapping = {"name": "Python", "version": 3.13}

    print("\n--- Iterable Fundamentals ---")

    for number in numbers:
        print(number, end=" ")

    print("\nCharacters:", list(text))
    print("Tuple:", list(coordinates))
    print("Set:", list(unique_values))
    print("Dictionary keys:", list(mapping))

    print("Membership:", 20 in numbers)

    iterator = iter(numbers)
    print("First item:", next(iterator))
    print("Second item:", next(iterator))

    try:
        while True:
            print("Next:", next(iterator))
    except StopIteration:
        print("Iterator exhausted.")


# ---------------------------------------------------------
# 2. CUSTOM ITERABLE
# ---------------------------------------------------------

class NumberRange:
    """Reusable iterable representing a numeric range."""

    def __init__(self, start: int, stop: int, step: int = 1):
        if step == 0:
            raise ValueError("Step cannot be zero.")

        if step > 0 and start > stop:
            raise ValueError("Positive step requires start <= stop.")

        if step < 0 and start < stop:
            raise ValueError("Negative step requires start >= stop.")

        self.start = start
        self.stop = stop
        self.step = step

    def __iter__(self) -> Iterator[int]:
        current = self.start

        if self.step > 0:
            while current < self.stop:
                yield current
                current += self.step
        else:
            while current > self.stop:
                yield current
                current += self.step


# ---------------------------------------------------------
# 3. CUSTOM ITERATOR
# ---------------------------------------------------------

class Countdown:
    """Stateful iterator implementing __iter__ and __next__."""

    def __init__(self, start: int):
        if start < 0:
            raise ValueError("Countdown must start at zero or above.")

        self.current = start

    def __iter__(self) -> Countdown:
        return self

    def __next__(self) -> int:
        if self.current < 0:
            raise StopIteration

        result = self.current
        self.current -= 1
        return result


# ---------------------------------------------------------
# 4. GENERATORS
# ---------------------------------------------------------

def fibonacci(limit: int) -> Iterator[int]:
    if limit < 0:
        raise ValueError("Limit cannot be negative.")

    previous, current = 0, 1

    for _ in range(limit):
        yield previous
        previous, current = current, previous + current


def read_batches(
    values: Iterable[T],
    batch_size: int
) -> Iterator[list[T]]:
    """Process an iterable using bounded-size batches."""

    if batch_size <= 0:
        raise ValueError("Batch size must be positive.")

    iterator = iter(values)

    while batch := list(islice(iterator, batch_size)):
        yield batch


def flatten(
    nested: Iterable[Iterable[T]]
) -> Iterator[T]:
    for group in nested:
        yield from group


def running_total(
    values: Iterable[float]
) -> Iterator[float]:
    total = 0.0

    for value in values:
        if not math.isfinite(value):
            raise ValueError("Values must be finite.")

        total += value
        yield total


# ---------------------------------------------------------
# 5. ITERABLE TRANSFORMATIONS
# ---------------------------------------------------------

def demonstrate_transformations() -> None:
    numbers = [1, 2, 3, 4, 5, 6]

    squares = [number ** 2 for number in numbers]
    even_numbers = (
        number for number in numbers if number % 2 == 0
    )

    transformed = map(lambda value: value * 10, numbers)
    filtered = filter(lambda value: value > 3, numbers)

    print("\n--- Transformations ---")
    print("List comprehension:", squares)
    print("Generator expression:", list(even_numbers))
    print("Map:", list(transformed))
    print("Filter:", list(filtered))

    print(
        "Dictionary comprehension:",
        {number: number ** 2 for number in numbers}
    )

    print(
        "Set comprehension:",
        {number % 3 for number in numbers}
    )


# ---------------------------------------------------------
# 6. ITERTOOLS OPERATIONS
# ---------------------------------------------------------

def demonstrate_itertools() -> None:
    print("\n--- Itertools ---")

    print("Chain:", list(chain([1, 2], [3, 4])))

    print("Combinations:", list(combinations([1, 2, 3], 2)))

    print("Cartesian product:", list(product([1, 2], ["A", "B"])))

    print("Repeated:", list(repeat("Python", 3)))

    print("Limited cycle:", list(islice(cycle([1, 2]), 5)))

    print(
        "Pairwise:",
        list(pairwise([10, 20, 30, 40]))
    )

    print(
        "Takewhile:",
        list(takewhile(lambda x: x < 5, [1, 2, 4, 6, 3]))
    )

    print(
        "Zip longest:",
        list(zip_longest([1, 2, 3], ["A", "B"], fillvalue=None))
    )


# ---------------------------------------------------------
# 7. LAZY ITERATION AND MEMORY MANAGEMENT
# ---------------------------------------------------------

def demonstrate_lazy_evaluation() -> None:
    print("\n--- Lazy Evaluation ---")

    values = (number * number for number in range(1_000_000))

    print("Generator created without materializing one million values.")

    first_ten = list(islice(values, 10))
    print("First ten squares:", first_ten)

    print("Generator remains partially consumable:")
    print(list(islice(values, 3)))


# ---------------------------------------------------------
# 8. ITERABLE VALIDATION
# ---------------------------------------------------------

def is_iterable(value: Any) -> bool:
    try:
        iter(value)
        return True
    except TypeError:
        return False


def require_iterable(value: Any, name: str = "value") -> Iterable[Any]:
    if isinstance(value, (str, bytes)):
        raise TypeError(f"{name} must not be a string or bytes.")

    try:
        iter(value)
    except TypeError as exc:
        raise TypeError(f"{name} must be iterable.") from exc

    return value


def safe_sum(values: Iterable[float]) -> float:
    require_iterable(values, "values")

    total = 0.0

    for value in values:
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            raise TypeError("All elements must be numeric.")

        if not math.isfinite(value):
            raise ValueError("All numeric elements must be finite.")

        total += value

    return total


# ---------------------------------------------------------
# 9. ITERABLE PIPELINE
# ---------------------------------------------------------

class ProcessingStatus(Enum):
    SUCCESS = "success"
    EMPTY = "empty"
    INVALID = "invalid"


@dataclass(frozen=True)
class ProcessingResult:
    status: ProcessingStatus
    count: int
    total: float
    average: float
    minimum: float | None
    maximum: float | None


def analyze_numbers(values: Iterable[float]) -> ProcessingResult:
    require_iterable(values, "values")

    count = 0
    total = 0.0
    minimum = math.inf
    maximum = -math.inf

    for value in values:
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            return ProcessingResult(
                ProcessingStatus.INVALID, count, total, 0.0, None, None
            )

        if not math.isfinite(value):
            return ProcessingResult(
                ProcessingStatus.INVALID, count, total, 0.0, None, None
            )

        count += 1
        total += value
        minimum = min(minimum, value)
        maximum = max(maximum, value)

    if count == 0:
        return ProcessingResult(
            ProcessingStatus.EMPTY, 0, 0.0, 0.0, None, None
        )

    return ProcessingResult(
        ProcessingStatus.SUCCESS,
        count,
        total,
        total / count,
        minimum,
        maximum
    )


# ---------------------------------------------------------
# 10. REUSABLE ITERABLE PIPELINE
# ---------------------------------------------------------

@dataclass
class IterablePipeline(Generic[T]):
    source: Iterable[T]

    def map(self, function: Callable[[T], U]) -> IterablePipeline[U]:
        return IterablePipeline(map(function, self.source))

    def filter(
        self,
        predicate: Callable[[T], bool]
    ) -> IterablePipeline[T]:
        return IterablePipeline(filter(predicate, self.source))

    def take(self, count: int) -> IterablePipeline[T]:
        if count < 0:
            raise ValueError("Count cannot be negative.")

        return IterablePipeline(islice(self.source, count))

    def collect(self) -> list[T]:
        return list(self.source)

    def count(self) -> int:
        return sum(1 for _ in self.source)

    def first(self, default: Any = None) -> Any:
        return next(iter(self.source), default)


# ---------------------------------------------------------
# 11. FILE ITERATION
# ---------------------------------------------------------

def process_log_file(path: str) -> Counter:
    """Read a log file one line at a time."""

    counts = Counter()

    try:
        with open(path, "r", encoding="utf-8") as file:
            for line in file:
                fields = line.strip().split()

                if not fields:
                    continue

                level = fields[0].upper()

                if level in {"INFO", "WARNING", "ERROR"}:
                    counts[level] += 1

    except FileNotFoundError:
        logging.warning("Log file does not exist: %s", path)
    except PermissionError:
        logging.error("Permission denied: %s", path)
    except OSError:
        logging.exception("Unable to process log file.")

    return counts


# ---------------------------------------------------------
# 12. STREAMING JSON ITERATION
# ---------------------------------------------------------

def process_json_records(records: Iterable[dict]) -> Iterator[dict]:
    """Validate records and emit normalized records lazily."""

    for index, record in enumerate(records):
        if not isinstance(record, dict):
            logging.warning("Skipping invalid record at index %d", index)
            continue

        identifier = record.get("id")
        value = record.get("value")

        if not isinstance(identifier, int) or isinstance(identifier, bool):
            continue

        if not isinstance(value, (int, float)) or isinstance(value, bool):
            continue

        if not math.isfinite(value):
            continue

        yield {
            "id": identifier,
            "value": float(value),
            "processed": True
        }


# ---------------------------------------------------------
# 13. GENERATOR CONTROL
# ---------------------------------------------------------

def controlled_generator() -> Iterator[int]:
    value = yield 0

    while value is not None:
        value = yield value * 2


def demonstrate_generator_control() -> None:
    generator = controlled_generator()

    print("\n--- Generator Control ---")
    print("Initial:", next(generator))
    print("Send 5:", generator.send(5))
    print("Send 8:", generator.send(8))

    generator.close()


# ---------------------------------------------------------
# 14. PERFORMANCE MEASUREMENT
# ---------------------------------------------------------

def benchmark_iterables(size: int = 100_000) -> None:
    if size <= 0:
        raise ValueError("Size must be positive.")

    print("\n--- Performance Measurement ---")

    start = time.perf_counter()
    materialized = [number * 2 for number in range(size)]
    list_duration = time.perf_counter() - start

    start = time.perf_counter()
    generated = (number * 2 for number in range(size))
    generated_total = sum(generated)
    generator_duration = time.perf_counter() - start

    print(f"List duration: {list_duration:.6f}s")
    print(f"Generator duration: {generator_duration:.6f}s")
    print("List memory estimate:", sys.getsizeof(materialized))
    print("Generator object size:", sys.getsizeof(
        (number * 2 for number in range(size))
    ))
    print("Generator result:", generated_total)


# ---------------------------------------------------------
# 15. TESTS AND EDGE CASES
# ---------------------------------------------------------

def run_tests() -> None:
    assert list(NumberRange(1, 6)) == [1, 2, 3, 4, 5]
    assert list(NumberRange(5, 0, -2)) == [5, 3, 1]
    assert list(Countdown(3)) == [3, 2, 1, 0]
    assert list(fibonacci(7)) == [0, 1, 1, 2, 3, 5, 8]

    assert list(flatten([[1, 2], [3], [4, 5]])) == [
        1, 2, 3, 4, 5
    ]

    assert list(read_batches(range(5), 2)) == [
        [0, 1], [2, 3], [4]
    ]

    assert safe_sum([1, 2, 3]) == 6.0

    result = analyze_numbers([10, 20, 30])

    assert result.status == ProcessingStatus.SUCCESS
    assert result.average == 20
    assert result.minimum == 10
    assert result.maximum == 30

    assert analyze_numbers([]).status == ProcessingStatus.EMPTY

    pipeline = (
        IterablePipeline(range(1, 11))
        .filter(lambda x: x % 2 == 0)
        .map(lambda x: x ** 2)
        .take(3)
    )

    assert pipeline.collect() == [4, 16, 36]

    records = [
        {"id": 1, "value": 10},
        {"id": 2, "value": 20},
        {"id": "invalid", "value": 30},
        {"id": 4, "value": float("nan")}
    ]

    assert len(list(process_json_records(records))) == 2

    try:
        NumberRange(1, 10, 0)
        raise AssertionError("Zero step should fail.")
    except ValueError:
        pass

    try:
        safe_sum([1, "invalid"])
        raise AssertionError("Invalid numeric input should fail.")
    except TypeError:
        pass

    try:
        safe_sum([1, float("inf")])
        raise AssertionError("Infinite input should fail.")
    except ValueError:
        pass

    print("\nAll tests passed.")


# ---------------------------------------------------------
# 16. MAIN EXECUTION
# ---------------------------------------------------------

def main() -> None:
    demonstrate_fundamentals()

    print("\n--- Custom Iterable ---")
    print(list(NumberRange(1, 11, 2)))

    print("\n--- Custom Iterator ---")
    print(list(Countdown(5)))

    print("\n--- Fibonacci Generator ---")
    print(list(fibonacci(10)))

    demonstrate_transformations()
    demonstrate_itertools()
    demonstrate_lazy_evaluation()

    print("\n--- Running Total ---")
    print(list(running_total([10, 20, 30, 40])))

    print("\n--- Iterable Analysis ---")
    print(analyze_numbers([12, 15, 18, 25, 30]))

    print("\n--- Pipeline ---")
    pipeline = (
        IterablePipeline(range(1, 21))
        .filter(lambda x: x % 2 == 0)
        .map(lambda x: x * x)
        .take(5)
    )
    print(pipeline.collect())

    print("\n--- JSON Record Processing ---")
    records = [
        {"id": 101, "value": 250},
        {"id": 102, "value": 350},
        {"id": 103, "value": 450}
    ]

    print(json.dumps(
        list(process_json_records(records)),
        indent=2
    ))

    demonstrate_generator_control()
    benchmark_iterables()
    run_tests()


if __name__ == "__main__":
    main()
