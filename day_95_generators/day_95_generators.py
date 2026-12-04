#!/usr/bin/env python3
"""
Python Generators: Fundamentals, Lazy Evaluation, Pipelines and Advanced Usage.

Run:
    python generators.py

Uses only the Python standard library.
"""

from __future__ import annotations

import itertools
import json
import logging
import math
import tempfile
from collections.abc import Callable, Generator, Iterable, Iterator
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Any


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)
logger = logging.getLogger("generators")


# ---------------------------------------------------------
# 1. Generator fundamentals
# ---------------------------------------------------------

def count_up_to(limit: int) -> Iterator[int]:
    """Generate integers lazily."""
    if limit < 0:
        raise ValueError("Limit cannot be negative")

    number = 1
    while number <= limit:
        yield number
        number += 1


def square_numbers(numbers: Iterable[int]) -> Iterator[int]:
    """Generate squares without creating an intermediate list."""
    for number in numbers:
        yield number * number


def even_numbers(numbers: Iterable[int]) -> Iterator[int]:
    """Yield only even numbers."""
    for number in numbers:
        if number % 2 == 0:
            yield number


# ---------------------------------------------------------
# 2. Generator expressions
# ---------------------------------------------------------

def demonstrate_generator_expressions() -> dict[str, Any]:
    values = (number * 2 for number in range(1, 6))

    first = next(values)
    remaining = list(values)

    return {
        "first": first,
        "remaining": remaining
    }


# ---------------------------------------------------------
# 3. Infinite generators
# ---------------------------------------------------------

def fibonacci() -> Iterator[int]:
    """Generate the infinite Fibonacci sequence."""
    previous, current = 0, 1

    while True:
        yield previous
        previous, current = current, previous + current


def prime_numbers() -> Iterator[int]:
    """Generate prime numbers using incremental trial division."""
    primes: list[int] = []
    candidate = 2

    while True:
        is_prime = True

        for prime in primes:
            if prime * prime > candidate:
                break

            if candidate % prime == 0:
                is_prime = False
                break

        if is_prime:
            primes.append(candidate)
            yield candidate

        candidate += 1


# ---------------------------------------------------------
# 4. Generator pipeline
# ---------------------------------------------------------

def processing_pipeline(
    values: Iterable[int]
) -> Iterator[int]:
    """Compose multiple lazy processing stages."""
    pipeline = even_numbers(values)
    pipeline = square_numbers(pipeline)

    for value in pipeline:
        if value > 10:
            yield value


# ---------------------------------------------------------
# 5. Generator with send()
# ---------------------------------------------------------

def running_average() -> Generator[float, float | None, None]:
    """Receive values and yield the updated average."""
    total = 0.0
    count = 0

    while True:
        value = yield total / count if count else 0.0

        if value is None:
            continue

        if not isinstance(value, (int, float)):
            raise TypeError("Input must be numeric")

        if not math.isfinite(value):
            raise ValueError("Input must be finite")

        total += value
        count += 1


# ---------------------------------------------------------
# 6. Generator with exception handling
# ---------------------------------------------------------

def managed_generator() -> Generator[str, None, None]:
    """Demonstrate generator lifecycle and cleanup."""
    try:
        yield "Resource acquired"
        yield "Processing records"
        yield "Processing completed"
    finally:
        logger.info("Generator cleanup executed")


# ---------------------------------------------------------
# 7. Generator-based file processing
# ---------------------------------------------------------

def read_json_lines(path: Path) -> Iterator[dict[str, Any]]:
    """
    Read a JSON Lines file one record at a time.

    Invalid records are logged and skipped.
    """
    with path.open("r", encoding="utf-8") as file:
        for line_number, line in enumerate(file, start=1):
            if not line.strip():
                continue

            try:
                record = json.loads(line)

                if not isinstance(record, dict):
                    raise ValueError("Record must be a JSON object")

                yield record

            except (json.JSONDecodeError, ValueError) as error:
                logger.warning(
                    "Skipping line %d: %s",
                    line_number,
                    error
                )


# ---------------------------------------------------------
# 8. Generator-based data model
# ---------------------------------------------------------

@dataclass(frozen=True)
class Transaction:
    transaction_id: int
    amount: float
    category: str

    def __post_init__(self) -> None:
        if self.transaction_id <= 0:
            raise ValueError("Transaction ID must be positive")

        if not math.isfinite(self.amount) or self.amount < 0:
            raise ValueError("Amount must be finite and non-negative")

        if not self.category.strip():
            raise ValueError("Category cannot be empty")


def transaction_stream(
    records: Iterable[dict[str, Any]]
) -> Iterator[Transaction]:
    """Convert dictionaries into validated transactions."""
    for record in records:
        try:
            yield Transaction(
                transaction_id=int(record["transaction_id"]),
                amount=float(record["amount"]),
                category=str(record["category"])
            )
        except (KeyError, TypeError, ValueError, OverflowError) as error:
            logger.warning("Invalid transaction skipped: %s", error)


def high_value_transactions(
    transactions: Iterable[Transaction],
    minimum_amount: float
) -> Iterator[Transaction]:
    if not math.isfinite(minimum_amount) or minimum_amount < 0:
        raise ValueError("Minimum amount must be finite and non-negative")

    for transaction in transactions:
        if transaction.amount >= minimum_amount:
            yield transaction


# ---------------------------------------------------------
# 9. Generator-based batching
# ---------------------------------------------------------

def batches(
    iterable: Iterable[Any],
    batch_size: int
) -> Iterator[list[Any]]:
    """Split an iterable into bounded-size batches."""
    if batch_size <= 0:
        raise ValueError("Batch size must be positive")

    iterator = iter(iterable)

    while True:
        batch = list(itertools.islice(iterator, batch_size))

        if not batch:
            return

        yield batch


# ---------------------------------------------------------
# 10. Generator delegation using yield from
# ---------------------------------------------------------

def combined_stream() -> Iterator[int]:
    yield from count_up_to(3)
    yield from (10, 20, 30)


# ---------------------------------------------------------
# 11. Generator return values
# ---------------------------------------------------------

def generator_with_return() -> Generator[int, None, str]:
    yield 100
    yield 200
    return "Stream completed"


# ---------------------------------------------------------
# 12. Asynchronous generators
# ---------------------------------------------------------

async def async_number_stream(limit: int) -> Any:
    """Illustrate asynchronous iteration without external libraries."""
    import asyncio

    for number in range(1, limit + 1):
        await asyncio.sleep(0)
        yield number


# ---------------------------------------------------------
# 13. Demonstrations and validation
# ---------------------------------------------------------

def run_tests() -> None:
    assert list(count_up_to(5)) == [1, 2, 3, 4, 5]
    assert list(square_numbers([1, 2, 3])) == [1, 4, 9]
    assert list(even_numbers(range(1, 7))) == [2, 4, 6]

    assert demonstrate_generator_expressions() == {
        "first": 2,
        "remaining": [4, 6, 8, 10]
    }

    assert list(itertools.islice(fibonacci(), 7)) == [
        0, 1, 1, 2, 3, 5, 8
    ]

    assert list(itertools.islice(prime_numbers(), 6)) == [
        2, 3, 5, 7, 11, 13
    ]

    assert list(processing_pipeline(range(1, 8))) == [
        16, 36
    ]

    average = running_average()
    next(average)

    assert average.send(10) == 10
    assert average.send(20) == 15
    assert average.send(30) == 20
    average.close()

    assert list(batches(range(7), 3)) == [
        [0, 1, 2],
        [3, 4, 5],
        [6]
    ]

    assert list(combined_stream()) == [
        1, 2, 3, 10, 20, 30
    ]

    generator = generator_with_return()

    assert next(generator) == 100
    assert next(generator) == 200

    try:
        next(generator)
    except StopIteration as result:
        assert result.value == "Stream completed"
    else:
        raise AssertionError("Generator should have terminated")

    try:
        list(count_up_to(-1))
    except ValueError:
        pass
    else:
        raise AssertionError("Negative limit was accepted")

    try:
        list(batches(range(3), 0))
    except ValueError:
        pass
    else:
        raise AssertionError("Invalid batch size was accepted")

    try:
        Transaction(1, float("nan"), "Testing")
    except ValueError:
        pass
    else:
        raise AssertionError("Invalid transaction was accepted")

    print("All generator tests passed.")


def main() -> None:
    print("\n1. Basic generator:")
    print(list(count_up_to(5)))

    print("\n2. Generator expression:")
    print(demonstrate_generator_expressions())

    print("\n3. First eight Fibonacci numbers:")
    print(list(itertools.islice(fibonacci(), 8)))

    print("\n4. First eight prime numbers:")
    print(list(itertools.islice(prime_numbers(), 8)))

    print("\n5. Lazy processing pipeline:")
    print(list(processing_pipeline(range(1, 11))))

    print("\n6. Generator delegation:")
    print(list(combined_stream()))

    print("\n7. Generator batching:")
    print(list(batches(range(10), 4)))

    print("\n8. Generator lifecycle:")
    for message in managed_generator():
        print(message)

    print("\n9. Transaction processing:")

    records = [
        {"transaction_id": 1, "amount": 1500, "category": "Cloud"},
        {"transaction_id": 2, "amount": 250, "category": "Software"},
        {"transaction_id": 3, "amount": 5000, "category": "Security"},
        {"transaction_id": 4, "amount": 800, "category": "Research"},
        {"transaction_id": 5, "amount": 900, "category": "Cloud"},
    ]

    transactions = transaction_stream(records)
    filtered = high_value_transactions(transactions, 1000)

    for transaction in filtered:
        print(asdict(transaction))

    print("\n10. JSON Lines streaming:")

    with tempfile.TemporaryDirectory() as directory:
        file_path = Path(directory) / "records.jsonl"

        with file_path.open("w", encoding="utf-8") as file:
            for record in records:
                file.write(json.dumps(record) + "\n")

            file.write("{invalid json}\n")

        for record in read_json_lines(file_path):
            print(record)

    run_tests()


if __name__ == "__main__":
    main()
