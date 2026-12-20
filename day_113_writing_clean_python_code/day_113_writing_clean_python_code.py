#!/usr/bin/env python3
"""Day 113: Writing clean Python code.

Run: python day_113_writing_clean_python_code.py

The example demonstrates meaningful names, small functions, type hints,
dataclasses, validation, pure calculations, and separation of I/O from logic.
"""

from __future__ import annotations

from collections import defaultdict
from dataclasses import dataclass
from decimal import Decimal, InvalidOperation
from typing import Iterable


@dataclass(frozen=True)
class Expense:
    """One validated expense record."""

    description: str
    category: str
    amount: Decimal


def parse_expense(raw: dict[str, str]) -> Expense:
    """Convert untrusted text fields into a validated domain object."""
    description = raw.get("description", "").strip()
    category = raw.get("category", "").strip().lower()

    if not description:
        raise ValueError("description is required")
    if not category:
        raise ValueError("category is required")

    try:
        amount = Decimal(raw.get("amount", ""))
    except InvalidOperation as error:
        raise ValueError("amount must be a valid decimal number") from error

    if not amount.is_finite() or amount <= 0:
        raise ValueError("amount must be a finite positive value")

    return Expense(description, category, amount.quantize(Decimal("0.01")))


def total_expenses(expenses: Iterable[Expense]) -> Decimal:
    """Pure calculation: no printing, file access, or mutation."""
    return sum((expense.amount for expense in expenses), Decimal("0.00"))


def totals_by_category(expenses: Iterable[Expense]) -> dict[str, Decimal]:
    """Return independent category totals in a new dictionary."""
    totals: defaultdict[str, Decimal] = defaultdict(lambda: Decimal("0.00"))
    for expense in expenses:
        totals[expense.category] += expense.amount
    return dict(sorted(totals.items()))


def format_report(expenses: list[Expense]) -> str:
    """Format data for display; business calculations remain elsewhere."""
    lines = ["EXPENSE SUMMARY", "=" * 32]
    lines.append(f"Overall total: {total_expenses(expenses):.2f}")
    for category, amount in totals_by_category(expenses).items():
        lines.append(f"{category.title():<16} {amount:>10.2f}")
    return "\n".join(lines)


def main() -> None:
    raw_records = [
        {"description": "Train ticket", "category": "travel", "amount": "450.00"},
        {"description": "Notebook", "category": "office", "amount": "85.50"},
        {"description": "Taxi", "category": "travel", "amount": "220.00"},
    ]

    expenses = [parse_expense(record) for record in raw_records]
    print(format_report(expenses))

    # Small executable checks make the example self-verifying.
    assert total_expenses(expenses) == Decimal("755.50")
    assert totals_by_category(expenses)["travel"] == Decimal("670.00")

    try:
        parse_expense({"description": "Invalid", "category": "office", "amount": "-2"})
    except ValueError as error:
        print("\nInvalid record rejected:", error)
    else:
        raise AssertionError("Negative expense should be rejected")


if __name__ == "__main__":
    main()
