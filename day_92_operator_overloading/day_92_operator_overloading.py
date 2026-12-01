#!/usr/bin/env python3
"""
Operator Overloading
Demonstrates custom arithmetic, comparison, formatting, iteration,
immutability, validation, and domain-specific operator behavior.
"""

from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal, InvalidOperation, ROUND_HALF_EVEN
from functools import total_ordering
from typing import Iterable, Iterator


class OperatorError(Exception):
    """Base exception for invalid operator operations."""


class CurrencyMismatchError(OperatorError):
    """Raised when monetary values use different currencies."""


class DimensionMismatchError(OperatorError):
    """Raised when vectors have incompatible dimensions."""


def decimal_value(value: int | float | str | Decimal) -> Decimal:
    if isinstance(value, bool):
        raise TypeError("Boolean values are not valid numeric amounts.")

    try:
        result = Decimal(str(value))
    except (InvalidOperation, ValueError) as exc:
        raise ValueError(f"Invalid numeric value: {value}") from exc

    if not result.is_finite():
        raise ValueError("Numeric values must be finite.")

    return result


@total_ordering
@dataclass(frozen=True)
class Money:
    """Immutable monetary value with currency-safe operators."""

    amount: Decimal
    currency: str = "INR"

    def __post_init__(self) -> None:
        object.__setattr__(self, "amount", decimal_value(self.amount))

        if not isinstance(self.currency, str) or len(self.currency) != 3:
            raise ValueError("Currency must be a three-letter code.")

        if not self.currency.isalpha() or not self.currency.isupper():
            raise ValueError("Currency must contain three uppercase letters.")

    def _check_currency(self, other: Money) -> None:
        if not isinstance(other, Money):
            raise TypeError("Operation requires another Money object.")

        if self.currency != other.currency:
            raise CurrencyMismatchError(
                f"Cannot combine {self.currency} and {other.currency}."
            )

    def __add__(self, other: Money) -> Money:
        self._check_currency(other)
        return Money(self.amount + other.amount, self.currency)

    def __sub__(self, other: Money) -> Money:
        self._check_currency(other)
        return Money(self.amount - other.amount, self.currency)

    def __mul__(self, factor: int | float | Decimal) -> Money:
        return Money(self.amount * decimal_value(factor), self.currency)

    def __rmul__(self, factor: int | float | Decimal) -> Money:
        return self * factor

    def __truediv__(self, divisor: int | float | Decimal) -> Money:
        divisor = decimal_value(divisor)

        if divisor == 0:
            raise ZeroDivisionError("Money cannot be divided by zero.")

        return Money(self.amount / divisor, self.currency)

    def __neg__(self) -> Money:
        return Money(-self.amount, self.currency)

    def __abs__(self) -> Money:
        return Money(abs(self.amount), self.currency)

    def __eq__(self, other: object) -> bool:
        if not isinstance(other, Money):
            return NotImplemented

        return (
            self.amount == other.amount
            and self.currency == other.currency
        )

    def __lt__(self, other: Money) -> bool:
        self._check_currency(other)
        return self.amount < other.amount

    def __str__(self) -> str:
        return f"{self.currency} {self.amount:,.2f}"

    def __repr__(self) -> str:
        return f"Money({self.amount!r}, {self.currency!r})"


@dataclass(frozen=True)
class Vector:
    """Immutable mathematical vector supporting overloaded operators."""

    values: tuple[float, ...]

    def __init__(self, values: Iterable[float]):
        normalized = tuple(float(value) for value in values)

        if not normalized:
            raise ValueError("A vector must contain at least one element.")

        if any(not __import__("math").isfinite(x) for x in normalized):
            raise ValueError("Vector elements must be finite.")

        object.__setattr__(self, "values", normalized)

    def _check_dimension(self, other: Vector) -> None:
        if not isinstance(other, Vector):
            raise TypeError("Expected another Vector.")

        if len(self.values) != len(other.values):
            raise DimensionMismatchError("Vector dimensions must match.")

    def __add__(self, other: Vector) -> Vector:
        self._check_dimension(other)
        return Vector(a + b for a, b in zip(self.values, other.values))

    def __sub__(self, other: Vector) -> Vector:
        self._check_dimension(other)
        return Vector(a - b for a, b in zip(self.values, other.values))

    def __mul__(self, other: float | Vector) -> Vector | float:
        if isinstance(other, Vector):
            self._check_dimension(other)
            return sum(a * b for a, b in zip(self.values, other.values))

        factor = float(other)

        if not __import__("math").isfinite(factor):
            raise ValueError("Scalar must be finite.")

        return Vector(value * factor for value in self.values)

    def __rmul__(self, factor: float) -> Vector:
        return self * factor

    def __truediv__(self, divisor: float) -> Vector:
        divisor = float(divisor)

        if not __import__("math").isfinite(divisor):
            raise ValueError("Divisor must be finite.")

        if divisor == 0:
            raise ZeroDivisionError("Vector division by zero.")

        return Vector(value / divisor for value in self.values)

    def __neg__(self) -> Vector:
        return Vector(-value for value in self.values)

    def __abs__(self) -> float:
        return sum(value ** 2 for value in self.values) ** 0.5

    def __iter__(self) -> Iterator[float]:
        return iter(self.values)

    def __len__(self) -> int:
        return len(self.values)

    def __getitem__(self, index: int) -> float:
        return self.values[index]

    def __str__(self) -> str:
        return "(" + ", ".join(f"{x:g}" for x in self.values) + ")"


def demonstrate_money() -> None:
    print("\n=== Monetary Operator Overloading ===")

    salary = Money("75000.50")
    allowance = Money("12500.25")
    deduction = Money("5000.00")

    gross = salary + allowance
    net = gross - deduction

    print("Salary:", salary)
    print("Allowance:", allowance)
    print("Gross:", gross)
    print("Deduction:", deduction)
    print("Net:", net)
    print("Three times net:", net * 3)
    print("Half net:", net / 2)
    print("Net exceeds salary:", net > salary)
    print("Negative net:", -net)

    try:
        print(net + Money("100", "USD"))
    except CurrencyMismatchError as exc:
        print("Expected currency error:", exc)


def demonstrate_vectors() -> None:
    print("\n=== Vector Operator Overloading ===")

    first = Vector([3, 4, 5])
    second = Vector([1, 2, 3])

    print("First vector:", first)
    print("Second vector:", second)
    print("Addition:", first + second)
    print("Subtraction:", first - second)
    print("Scalar multiplication:", first * 2)
    print("Reverse multiplication:", 3 * second)
    print("Division:", first / 2)
    print("Dot product:", first * second)
    print("Magnitude:", abs(first))
    print("Negation:", -first)
    print("First element:", first[0])
    print("Dimension:", len(first))

    try:
        print(first + Vector([1, 2]))
    except DimensionMismatchError as exc:
        print("Expected dimension error:", exc)


def run_assertions() -> None:
    assert Money("100") + Money("50") == Money("150")
    assert Money("100") - Money("40") == Money("60")
    assert Money("100") * 2 == Money("200")
    assert Money("100") / 2 == Money("50")
    assert Money("100") > Money("90")

    assert Vector([1, 2]) + Vector([3, 4]) == Vector([4, 6])
    assert Vector([1, 2]) * Vector([3, 4]) == 11
    assert Vector([2, 4]) / 2 == Vector([1, 2])
    assert abs(Vector([3, 4])) == 5

    try:
        Money("100") / 0
    except ZeroDivisionError:
        pass
    else:
        raise AssertionError("Division by zero was not detected.")

    try:
        Money("100", "INR") < Money("100", "USD")
    except CurrencyMismatchError:
        pass
    else:
        raise AssertionError("Currency mismatch was not detected.")

    try:
        Vector([1, 2]) + Vector([1])
    except DimensionMismatchError:
        pass
    else:
        raise AssertionError("Dimension mismatch was not detected.")

    print("\nAll assertions passed.")


def main() -> None:
    demonstrate_money()
    demonstrate_vectors()
    run_assertions()


if __name__ == "__main__":
    main()
