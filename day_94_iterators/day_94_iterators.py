#!/usr/bin/env python3
"""
ITERATORS IN PYTHON

A self-contained implementation covering:
- Iterable objects and iterators
- __iter__() and __next__()
- Iterator protocol
- Custom iterators
- Stateful iteration
- Lazy evaluation
- Generator functions and expressions
- Generator pipelines
- Infinite iterators
- itertools
- Iterator exhaustion
- Reusable iterables versus one-shot iterators
- File iteration
- Dictionary and collection iteration
- Async iterators
- Validation, exceptions, testing and performance
"""

from __future__ import annotations

import asyncio
import itertools
import math
from dataclasses import dataclass
from typing import (
    Any,
    AsyncIterator,
    Callable,
    Generic,
    Iterable,
    Iterator,
    TypeVar,
)

T = TypeVar("T")
U = TypeVar("U")


# ============================================================
# 1. ITERABLES AND ITERATORS
# ============================================================

def demonstrate_basic_iteration() -> None:
    numbers = [10, 20, 30, 40]

    iterator = iter(numbers)

    print("\n1. BASIC ITERATION")

    print("First:", next(iterator))
    print("Second:", next(iterator))
    print("Remaining:", list(iterator))

    # An iterable can create a new iterator.
    print("New iteration:", list(numbers))


# ============================================================
# 2. ITERATOR PROTOCOL
# ============================================================

class NumberIterator:
    """Iterator implementing Python's iterator protocol."""

    def __init__(self, start: int, stop: int, step: int = 1):
        if not all(isinstance(x, int) for x in (start, stop, step)):
            raise TypeError("Bounds and step must be integers")

        if step == 0:
            raise ValueError("Step cannot be zero")

        self.current = start
        self.stop = stop
        self.step = step

    def __iter__(self) -> NumberIterator:
        return self

    def __next__(self) -> int:
        if self.step > 0 and self.current >= self.stop:
            raise StopIteration

        if self.step < 0 and self.current <= self.stop:
            raise StopIteration

        value = self.current
        self.current += self.step
        return value


def demonstrate_custom_iterator() -> None:
    print("\n2. CUSTOM ITERATOR")

    print(list(NumberIterator(1, 6)))
    print(list(NumberIterator(10, 0, -2)))


# ============================================================
# 3. REUSABLE ITERABLE
# ============================================================

class NumberRange:
    """
    Iterable container.

    Each call to iter() creates an independent iterator.
    """

    def __init__(self, start: int, stop: int):
        self.start = start
        self.stop = stop

    def __iter__(self) -> NumberIterator:
        return NumberIterator(self.start, self.stop)


def demonstrate_reusable_iterable() -> None:
    print("\n3. REUSABLE ITERABLE")

    numbers = NumberRange(1, 5)

    first = iter(numbers)
    second = iter(numbers)

    print(next(first))
    print(next(first))
    print(next(second))

    print("Complete iteration:", list(numbers))


# ============================================================
# 4. ITERATOR EXHAUSTION
# ============================================================

def demonstrate_exhaustion() -> None:
    print("\n4. ITERATOR EXHAUSTION")

    iterator = iter([1, 2])

    while True:
        try:
            print("Value:", next(iterator))
        except StopIteration:
            print("Iterator exhausted")
            break

    # Exhausted iterators normally remain exhausted.
    print("After exhaustion:", list(iterator))


# ============================================================
# 5. GENERATOR FUNCTIONS
# ============================================================

def square_generator(limit: int) -> Iterator[int]:
    """Yield squares without building an intermediate list."""

    if limit < 0:
        raise ValueError("Limit cannot be negative")

    for number in range(limit):
        yield number * number


def demonstrate_generators() -> None:
    print("\n5. GENERATOR FUNCTIONS")

    squares = square_generator(6)

    print("Generator type:", type(squares).__name__)
    print("Generated values:", list(squares))


# ============================================================
# 6. GENERATOR EXPRESSIONS
# ============================================================

def demonstrate_generator_expression() -> None:
    print("\n6. GENERATOR EXPRESSIONS")

    values = (number ** 2 for number in range(1, 8))

    print("Even squares:", list(
        value for value in values if value % 2 == 0
    ))


# ============================================================
# 7. LAZY EVALUATION
# ============================================================

def lazy_pipeline(numbers: Iterable[int]) -> Iterator[int]:
    for number in numbers:
        print(f"Processing {number}")
        if number % 2 == 0:
            yield number * number


def demonstrate_lazy_evaluation() -> None:
    print("\n7. LAZY EVALUATION")

    result = lazy_pipeline(range(1, 7))

    print("Pipeline created; processing starts during iteration.")

    print("First result:", next(result))
    print("Remaining results:", list(result))


# ============================================================
# 8. FILTERING AND MAPPING
# ============================================================

def map_iterator(
    function: Callable[[T], U],
    values: Iterable[T],
) -> Iterator[U]:
    for value in values:
        yield function(value)


def filter_iterator(
    predicate: Callable[[T], bool],
    values: Iterable[T],
) -> Iterator[T]:
    for value in values:
        if predicate(value):
            yield value


def demonstrate_map_filter() -> None:
    print("\n8. MAPPING AND FILTERING")

    numbers = range(1, 11)

    result = map_iterator(
        lambda x: x * 10,
        filter_iterator(lambda x: x % 2 == 0, numbers),
    )

    print(list(result))


# ============================================================
# 9. STATEFUL ITERATOR
# ============================================================

@dataclass
class Transaction:
    transaction_id: int
    amount: float
    category: str


class TransactionIterator:
    """Iterate through transactions exceeding a threshold."""

    def __init__(
        self,
        transactions: Iterable[Transaction],
        minimum_amount: float,
    ):
        if not math.isfinite(minimum_amount):
            raise ValueError("Threshold must be finite")

        self.transactions = iter(transactions)
        self.minimum_amount = minimum_amount

    def __iter__(self) -> TransactionIterator:
        return self

    def __next__(self) -> Transaction:
        for transaction in self.transactions:
            if transaction.amount >= self.minimum_amount:
                return transaction

        raise StopIteration


def demonstrate_stateful_iteration() -> None:
    print("\n9. STATEFUL ITERATOR")

    transactions = [
        Transaction(101, 250.0, "Software"),
        Transaction(102, 1200.0, "Infrastructure"),
        Transaction(103, 75.0, "Office"),
        Transaction(104, 3500.0, "Security"),
    ]

    for transaction in TransactionIterator(transactions, 500):
        print(transaction)


# ============================================================
# 10. ITERTOOLS
# ============================================================

def demonstrate_itertools() -> None:
    print("\n10. ITERTOOLS")

    print("Count:", list(itertools.islice(
        itertools.count(10, 2), 5
    )))

    print("Cycle:", list(itertools.islice(
        itertools.cycle(["A", "B", "C"]), 7
    )))

    print("Repeat:", list(itertools.repeat("Python", 3)))

    print("Chain:", list(itertools.chain(
        [1, 2], [3, 4], [5]
    )))

    print("Accumulate:", list(itertools.accumulate(
        [10, 20, 30, 40]
    )))

    print("Combinations:", list(itertools.combinations(
        [1, 2, 3], 2
    )))

    print("Batched:", list(itertools.batched(
        range(1, 11), 3
    )))


# ============================================================
# 11. INFINITE ITERATORS
# ============================================================

def demonstrate_infinite_iterator() -> None:
    print("\n11. INFINITE ITERATORS")

    natural_numbers = itertools.count(1)

    print("First ten natural numbers:",
          list(itertools.islice(natural_numbers, 10)))

    # Never convert an unbounded iterator directly into a list.


# ============================================================
# 12. ITERATOR WITH VALIDATION
# ============================================================

class ValidatedIterator(Generic[T]):
    """Validate values as they are consumed."""

    def __init__(
        self,
        values: Iterable[T],
        validator: Callable[[T], bool],
    ):
        if not callable(validator):
            raise TypeError("Validator must be callable")

        self._iterator = iter(values)
        self._validator = validator

    def __iter__(self) -> ValidatedIterator[T]:
        return self

    def __next__(self) -> T:
        value = next(self._iterator)

        if not self._validator(value):
            raise ValueError(f"Invalid iterator value: {value!r}")

        return value


def demonstrate_validation() -> None:
    print("\n12. VALIDATED ITERATOR")

    values = ValidatedIterator(
        [10, 20, 30, 40],
        lambda value: isinstance(value, int) and value > 0,
    )

    print(list(values))

    try:
        print(list(ValidatedIterator(
            [10, -5, 20],
            lambda value: value > 0,
        )))
    except ValueError as error:
        print("Validation failure:", error)


# ============================================================
# 13. ITERATOR WITH SEND AND THROW
# ============================================================

def configurable_generator() -> Iterator[int]:
    multiplier = 1

    while True:
        received = yield multiplier
        if received is not None:
            if not isinstance(received, int):
                raise TypeError("Multiplier must be an integer")
            multiplier = received


def demonstrate_generator_control() -> None:
    print("\n13. GENERATOR CONTROL")

    generator = configurable_generator()

    print(next(generator))
    print(generator.send(5))
    print(generator.send(10))
    generator.close()


# ============================================================
# 14. FILE ITERATION
# ============================================================

def demonstrate_file_iteration() -> None:
    print("\n14. FILE ITERATION")

    filename = "iterator_example.txt"

    with open(filename, "w", encoding="utf-8") as file:
        file.writelines([
            "Python iterators\n",
            "Lazy evaluation\n",
            "Generator functions\n",
        ])

    with open(filename, "r", encoding="utf-8") as file:
        for line_number, line in enumerate(file, start=1):
            print(line_number, line.strip())

    # The context manager closes the file even when iteration fails.


# ============================================================
# 15. ITERATING OVER DICTIONARIES
# ============================================================

def demonstrate_dictionary_iteration() -> None:
    print("\n15. DICTIONARY ITERATION")

    employees = {
        101: "Analyst",
        102: "Engineer",
        103: "Administrator",
    }

    print("Keys:", list(iter(employees)))
    print("Values:", list(iter(employees.values())))
    print("Items:", list(iter(employees.items())))


# ============================================================
# 16. ITERATOR PIPELINE
# ============================================================

@dataclass(frozen=True)
class SensorReading:
    sensor_id: str
    temperature: float


def process_readings(
    readings: Iterable[SensorReading],
) -> Iterator[tuple[str, float]]:
    for reading in readings:
        if not math.isfinite(reading.temperature):
            raise ValueError("Temperature must be finite")

        if reading.temperature >= 40:
            yield reading.sensor_id, reading.temperature


def demonstrate_pipeline() -> None:
    print("\n16. SENSOR PROCESSING PIPELINE")

    readings = [
        SensorReading("S01", 25.5),
        SensorReading("S02", 42.1),
        SensorReading("S03", 39.5),
        SensorReading("S04", 47.8),
    ]

    alerts = process_readings(readings)

    for alert in alerts:
        print("Temperature alert:", alert)


# ============================================================
# 17. ASYNCHRONOUS ITERATORS
# ============================================================

class AsyncNumberIterator:
    """Demonstrate the asynchronous iterator protocol."""

    def __init__(self, start: int, stop: int):
        if start > stop:
            raise ValueError("Start cannot exceed stop")

        self.current = start
        self.stop = stop

    def __aiter__(self) -> AsyncNumberIterator:
        return self

    async def __anext__(self) -> int:
        if self.current >= self.stop:
            raise StopAsyncIteration

        value = self.current
        self.current += 1

        await asyncio.sleep(0)
        return value


async def demonstrate_async_iterator() -> None:
    print("\n17. ASYNCHRONOUS ITERATION")

    async for value in AsyncNumberIterator(1, 5):
        print(value)


# ============================================================
# 18. ASYNC GENERATOR
# ============================================================

async def async_generator(limit: int) -> AsyncIterator[int]:
    for number in range(limit):
        await asyncio.sleep(0)
        yield number * 10


async def demonstrate_async_generator() -> None:
    print("\n18. ASYNC GENERATOR")

    results = []

    async for value in async_generator(5):
        results.append(value)

    print(results)


# ============================================================
# 19. TESTING AND ASSERTIONS
# ============================================================

def run_tests() -> None:
    print("\n19. TESTS")

    assert list(NumberIterator(0, 5)) == [0, 1, 2, 3, 4]

    assert list(NumberIterator(5, 0, -1)) == [
        5, 4, 3, 2, 1
    ]

    assert list(square_generator(4)) == [0, 1, 4, 9]

    assert list(NumberRange(2, 5)) == [2, 3, 4]

    iterator = iter([1])

    assert next(iterator) == 1

    try:
        next(iterator)
        raise AssertionError("Expected StopIteration")
    except StopIteration:
        pass

    try:
        NumberIterator(1, 10, 0)
        raise AssertionError("Expected ValueError")
    except ValueError:
        pass

    print("All synchronous tests passed.")


# ============================================================
# 20. PERFORMANCE MEASUREMENT
# ============================================================

def demonstrate_memory_efficiency() -> None:
    print("\n20. MEMORY-EFFICIENT ITERATION")

    import sys

    list_data = [number * 2 for number in range(10000)]

    generator_data = (
        number * 2 for number in range(10000)
    )

    print("List container bytes:", sys.getsizeof(list_data))
    print("Generator bytes:", sys.getsizeof(generator_data))

    # This comparison measures container size, not total memory
    # retained by every object or the full execution cost.


# ============================================================
# 21. MAIN EXECUTION
# ============================================================

async def main() -> None:
    demonstrations = [
        demonstrate_basic_iteration,
        demonstrate_custom_iterator,
        demonstrate_reusable_iterable,
        demonstrate_exhaustion,
        demonstrate_generators,
        demonstrate_generator_expression,
        demonstrate_lazy_evaluation,
        demonstrate_map_filter,
        demonstrate_stateful_iteration,
        demonstrate_itertools,
        demonstrate_infinite_iterator,
        demonstrate_validation,
        demonstrate_generator_control,
        demonstrate_file_iteration,
        demonstrate_dictionary_iteration,
        demonstrate_pipeline,
        run_tests,
        demonstrate_memory_efficiency,
    ]

    for demonstration in demonstrations:
        demonstration()

    await demonstrate_async_iterator()
    await demonstrate_async_generator()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\nExecution interrupted.")
    except (OSError, ValueError, TypeError) as error:
        print(f"Execution failed: {error}")
        raise
