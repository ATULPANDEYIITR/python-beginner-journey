"""
GENERATOR EXPRESSIONS
Complete Python implementation demonstrating lazy evaluation,
generator expressions, iterator pipelines, memory efficiency,
file processing, exception handling, and generator behavior.
"""

from dataclasses import dataclass
from itertools import islice, count
from pathlib import Path
from tempfile import TemporaryDirectory
from typing import Callable, Iterable, Iterator, TypeVar
import json
import sys

T = TypeVar("T")
U = TypeVar("U")


@dataclass(frozen=True)
class Employee:
    employee_id: int
    name: str
    department: str
    salary: float
    active: bool = True


def validate_employees(employees: Iterable[Employee]) -> None:
    seen = set()

    for employee in employees:
        if employee.employee_id <= 0:
            raise ValueError("Employee ID must be positive")

        if employee.employee_id in seen:
            raise ValueError("Duplicate employee ID")

        if employee.salary < 0:
            raise ValueError("Salary cannot be negative")

        seen.add(employee.employee_id)


def basic_generator_expressions() -> None:
    numbers = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]

    # Parentheses create a lazy generator expression.
    squares = (number ** 2 for number in numbers)

    print("Generator type:", type(squares).__name__)
    print("First square:", next(squares))
    print("Remaining squares:", list(squares))

    # Filtering and transformation occur lazily.
    even_squares = (
        number ** 2
        for number in numbers
        if number % 2 == 0
    )

    print("Even squares:", list(even_squares))

    # Nested generator expressions.
    matrix = [
        [1, 2, 3],
        [4, 5, 6],
        [7, 8, 9]
    ]

    flattened = (value for row in matrix for value in row)
    print("Flattened matrix:", list(flattened))


def lazy_evaluation() -> None:
    evaluations = []

    def calculate(number: int) -> int:
        evaluations.append(number)
        return number * number

    expression = (calculate(number) for number in range(5))

    print("Before iteration:", evaluations)

    first = next(expression)
    print("First result:", first)
    print("After first iteration:", evaluations)

    remaining = list(expression)
    print("Remaining results:", remaining)
    print("Total evaluations:", len(evaluations))


def iterator_pipeline() -> list[int]:
    numbers = range(1, 101)

    # Each stage consumes values only when requested.
    pipeline = (
        number * number
        for number in numbers
        if number % 2 == 0
    )

    pipeline = (
        square
        for square in pipeline
        if square % 8 == 0
    )

    return list(islice(pipeline, 10))


def employee_analysis() -> None:
    employees = [
        Employee(1, "Aarav", "Engineering", 95000),
        Employee(2, "Meera", "Finance", 72000),
        Employee(3, "Kabir", "Engineering", 110000),
        Employee(4, "Anaya", "Operations", 65000),
        Employee(5, "Rohan", "Finance", 88000),
        Employee(6, "Isha", "Engineering", 125000, False),
    ]

    validate_employees(employees)

    high_paid = (
        employee
        for employee in employees
        if employee.active and employee.salary >= 90000
    )

    print("High-paid active employees:")

    for employee in high_paid:
        print(employee.name, employee.salary)

    # Independent generator expression for aggregation.
    engineering_salary = sum(
        employee.salary
        for employee in employees
        if employee.department == "Engineering"
        and employee.active
    )

    print("Engineering salary total:", engineering_salary)

    department_counts = {
        department: sum(
            1 for employee in employees
            if employee.department == department
            and employee.active
        )
        for department in {e.department for e in employees}
    }

    print("Department counts:", department_counts)


def memory_comparison() -> None:
    values = range(1_000_000)

    eager = [number * number for number in values]
    lazy = (number * number for number in values)

    print("List object size:", sys.getsizeof(eager))
    print("Generator object size:", sys.getsizeof(lazy))

    print("First five lazy values:", list(islice(lazy, 5)))

    del eager


def file_processing() -> None:
    with TemporaryDirectory() as directory:
        path = Path(directory) / "transactions.jsonl"

        records = [
            {"id": 1, "amount": 500, "status": "approved"},
            {"id": 2, "amount": 1200, "status": "pending"},
            {"id": 3, "amount": 800, "status": "approved"},
            {"id": 4, "amount": 2000, "status": "rejected"},
        ]

        with path.open("w", encoding="utf-8") as file:
            for record in records:
                file.write(json.dumps(record) + "\n")

        def read_records(file_path: Path) -> Iterator[dict]:
            with file_path.open("r", encoding="utf-8") as file:
                for line_number, line in enumerate(file, start=1):
                    try:
                        yield json.loads(line)
                    except json.JSONDecodeError as error:
                        raise ValueError(
                            f"Invalid JSON at line {line_number}"
                        ) from error

        approved_transactions = (
            record
            for record in read_records(path)
            if record.get("status") == "approved"
        )

        total = sum(
            record["amount"]
            for record in approved_transactions
        )

        print("Approved transaction total:", total)


def generator_function() -> Iterator[int]:
    """A generator function, distinct from a generator expression."""
    for number in range(1, 6):
        yield number * 10


def generator_comparison() -> None:
    expression = (number * 10 for number in range(1, 6))
    function_generator = generator_function()

    print("Expression:", list(expression))
    print("Function:", list(function_generator))


def infinite_sequence() -> None:
    # Infinite sources must be bounded during consumption.
    squares = (number ** 2 for number in count(start=1))

    print("First ten infinite sequence values:",
          list(islice(squares, 10)))


def safe_pipeline(
    values: Iterable[int],
    predicate: Callable[[int], bool],
    transform: Callable[[int], U]
) -> Iterator[U]:
    if not callable(predicate) or not callable(transform):
        raise TypeError("Pipeline operations must be callable")

    return (
        transform(value)
        for value in values
        if predicate(value)
    )


def error_handling() -> None:
    try:
        result = safe_pipeline(
            range(10),
            lambda value: value % 2 == 0,
            lambda value: 100 // value
        )

        print("Safe pipeline:", list(result))

    except ZeroDivisionError as error:
        print("Pipeline calculation failed:", error)

    try:
        validate_employees([
            Employee(1, "A", "IT", 50000),
            Employee(1, "B", "IT", 60000)
        ])
    except ValueError as error:
        print("Validation error:", error)


def generator_expression_scope() -> None:
    # The iterable is evaluated when the expression is created.
    source = [1, 2, 3]
    expression = (value for value in source)

    source.append(4)

    print("Source captured at creation:", list(expression))

    # A generator expression is single-use.
    expression = (number for number in range(3))

    print("First consumption:", list(expression))
    print("Second consumption:", list(expression))


def run_assertions() -> None:
    assert list(number * 2 for number in range(4)) == [0, 2, 4, 6]

    assert list(
        number for number in range(10)
        if number % 2 == 0
    ) == [0, 2, 4, 6, 8]

    assert sum(number for number in range(1, 101)) == 5050

    assert list(islice(
        (number for number in count()),
        5
    )) == [0, 1, 2, 3, 4]

    assert iterator_pipeline() == [
        16, 64, 144, 256, 400,
        576, 784, 1024, 1296, 1600
    ]

    print("All assertions passed.")


def main() -> None:
    print("\n1. BASIC GENERATOR EXPRESSIONS")
    basic_generator_expressions()

    print("\n2. LAZY EVALUATION")
    lazy_evaluation()

    print("\n3. ITERATOR PIPELINE")
    print(iterator_pipeline())

    print("\n4. EMPLOYEE ANALYSIS")
    employee_analysis()

    print("\n5. MEMORY COMPARISON")
    memory_comparison()

    print("\n6. FILE PROCESSING")
    file_processing()

    print("\n7. GENERATOR COMPARISON")
    generator_comparison()

    print("\n8. INFINITE GENERATION")
    infinite_sequence()

    print("\n9. ERROR HANDLING")
    error_handling()

    print("\n10. GENERATOR SCOPE AND REUSE")
    generator_expression_scope()

    print("\n11. VALIDATION")
    run_assertions()


if __name__ == "__main__":
    main()
