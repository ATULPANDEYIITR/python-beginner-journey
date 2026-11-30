"""
SPECIAL METHODS
Python special methods and object behavior.

Demonstrates:
- Object construction and representation
- String conversion
- Equality and hashing
- Ordering and comparison
- Arithmetic operator overloading
- Container behavior
- Iteration and generators
- Context managers
- Callable objects
- Attribute access
- Serialization
- Validation and exception handling
"""

from __future__ import annotations

from dataclasses import dataclass, field
from functools import total_ordering
from typing import Any, Iterator
import json
import math


class SpecialMethodError(Exception):
    """Raised when a special-method operation violates domain rules."""


@total_ordering
@dataclass(frozen=True)
class Money:
    """Immutable monetary value with operator overloading."""

    amount: float
    currency: str = "INR"

    def __post_init__(self) -> None:
        if not math.isfinite(self.amount):
            raise ValueError("Amount must be finite.")
        if not self.currency or len(self.currency) != 3:
            raise ValueError("Currency must be a three-character code.")

    def __str__(self) -> str:
        return f"{self.currency} {self.amount:,.2f}"

    def __repr__(self) -> str:
        return f"Money(amount={self.amount!r}, currency={self.currency!r})"

    def __eq__(self, other: object) -> bool:
        if not isinstance(other, Money):
            return NotImplemented
        return self.amount == other.amount and self.currency == other.currency

    def __lt__(self, other: object) -> bool:
        if not isinstance(other, Money):
            return NotImplemented
        self._check_currency(other)
        return self.amount < other.amount

    def __hash__(self) -> int:
        return hash((self.amount, self.currency))

    def _check_currency(self, other: Money) -> None:
        if self.currency != other.currency:
            raise SpecialMethodError("Currency mismatch.")

    def __add__(self, other: object) -> Money:
        if not isinstance(other, Money):
            return NotImplemented
        self._check_currency(other)
        return Money(self.amount + other.amount, self.currency)

    def __sub__(self, other: object) -> Money:
        if not isinstance(other, Money):
            return NotImplemented
        self._check_currency(other)
        return Money(self.amount - other.amount, self.currency)

    def __mul__(self, factor: object) -> Money:
        if not isinstance(factor, (int, float)):
            return NotImplemented
        return Money(self.amount * factor, self.currency)

    def __rmul__(self, factor: object) -> Money:
        return self.__mul__(factor)

    def __neg__(self) -> Money:
        return Money(-self.amount, self.currency)

    def __abs__(self) -> Money:
        return Money(abs(self.amount), self.currency)

    def __bool__(self) -> bool:
        return self.amount != 0

    def __float__(self) -> float:
        return float(self.amount)


class Inventory:
    """A collection implementing Python container protocols."""

    def __init__(self, items: dict[str, int] | None = None):
        self._items = dict(items or {})
        self._validate()

    def _validate(self) -> None:
        for name, quantity in self._items.items():
            if not isinstance(name, str) or not name.strip():
                raise ValueError("Item names must be non-empty strings.")
            if not isinstance(quantity, int) or quantity < 0:
                raise ValueError("Quantities must be non-negative integers.")

    def __repr__(self) -> str:
        return f"Inventory({self._items!r})"

    def __str__(self) -> str:
        return ", ".join(
            f"{name}: {quantity}"
            for name, quantity in sorted(self._items.items())
        ) or "Empty inventory"

    def __len__(self) -> int:
        return sum(self._items.values())

    def __bool__(self) -> bool:
        return len(self) > 0

    def __contains__(self, item: object) -> bool:
        return item in self._items

    def __getitem__(self, item: str) -> int:
        return self._items[item]

    def __setitem__(self, item: str, quantity: int) -> None:
        if not isinstance(item, str) or not item.strip():
            raise ValueError("Invalid item name.")
        if not isinstance(quantity, int) or quantity < 0:
            raise ValueError("Quantity must be a non-negative integer.")
        self._items[item] = quantity

    def __delitem__(self, item: str) -> None:
        del self._items[item]

    def __iter__(self) -> Iterator[tuple[str, int]]:
        for item in sorted(self._items):
            yield item, self._items[item]

    def __add__(self, other: object) -> Inventory:
        if not isinstance(other, Inventory):
            return NotImplemented
        merged = self._items.copy()
        for item, quantity in other._items.items():
            merged[item] = merged.get(item, 0) + quantity
        return Inventory(merged)


class NumberSequence:
    """Demonstrates iteration, reversed iteration and indexing."""

    def __init__(self, values: list[int]):
        self._values = list(values)

    def __len__(self) -> int:
        return len(self._values)

    def __getitem__(self, index: int | slice) -> Any:
        return self._values[index]

    def __iter__(self) -> Iterator[int]:
        return iter(self._values)

    def __reversed__(self) -> Iterator[int]:
        return reversed(self._values)


class DiscountPolicy:
    """Callable object representing a reusable pricing policy."""

    def __init__(self, percentage: float):
        if not 0 <= percentage <= 100:
            raise ValueError("Discount must be between 0 and 100.")
        self.percentage = percentage

    def __call__(self, price: Money) -> Money:
        if not isinstance(price, Money):
            raise TypeError("Expected Money.")
        return price * (1 - self.percentage / 100)


class ManagedTransaction:
    """Context manager with explicit commit and rollback behavior."""

    def __init__(self, initial_balance: Money):
        self.balance = initial_balance
        self._original = initial_balance
        self.committed = False

    def __enter__(self) -> ManagedTransaction:
        return self

    def debit(self, amount: Money) -> None:
        if amount.currency != self.balance.currency:
            raise SpecialMethodError("Currency mismatch.")
        if amount.amount < 0:
            raise ValueError("Debit cannot be negative.")
        if amount.amount > self.balance.amount:
            raise SpecialMethodError("Insufficient balance.")
        self.balance = self.balance - amount

    def credit(self, amount: Money) -> None:
        if amount.currency != self.balance.currency:
            raise SpecialMethodError("Currency mismatch.")
        if amount.amount < 0:
            raise ValueError("Credit cannot be negative.")
        self.balance = self.balance + amount

    def commit(self) -> None:
        self.committed = True

    def __exit__(self, exc_type, exc_value, traceback) -> bool:
        if exc_type is not None or not self.committed:
            self.balance = self._original
        return False


class DynamicRecord:
    """Demonstrates attribute interception and controlled access."""

    def __init__(self, **attributes: Any):
        object.__setattr__(self, "_data", {})
        for key, value in attributes.items():
            setattr(self, key, value)

    def __getattr__(self, name: str) -> Any:
        data = object.__getattribute__(self, "_data")
        if name in data:
            return data[name]
        raise AttributeError(f"Unknown attribute: {name}")

    def __setattr__(self, name: str, value: Any) -> None:
        if name.startswith("_"):
            raise AttributeError("Private storage cannot be modified directly.")
        object.__getattribute__(self, "_data")[name] = value

    def __delattr__(self, name: str) -> None:
        data = object.__getattribute__(self, "_data")
        if name not in data:
            raise AttributeError(name)
        del data[name]

    def __repr__(self) -> str:
        return f"DynamicRecord({self._data!r})"


def run_tests() -> None:
    first = Money(1000)
    second = Money(500)

    assert first + second == Money(1500)
    assert first - second == Money(500)
    assert 2 * second == Money(1000)
    assert first > second
    assert bool(Money(0)) is False
    assert len({first, Money(1000)}) == 1

    inventory_a = Inventory({"Laptop": 5, "Mouse": 10})
    inventory_b = Inventory({"Laptop": 2, "Keyboard": 4})
    merged = inventory_a + inventory_b

    assert merged["Laptop"] == 7
    assert len(merged) == 21
    assert "Mouse" in merged

    sequence = NumberSequence([10, 20, 30])
    assert sequence[1] == 20
    assert list(reversed(sequence)) == [30, 20, 10]

    discount = DiscountPolicy(10)
    assert discount(Money(1000)) == Money(900)

    transaction = ManagedTransaction(Money(5000))
    with transaction as account:
        account.debit(Money(1000))
        account.credit(Money(250))
        account.commit()

    assert transaction.balance == Money(4250)

    failed = ManagedTransaction(Money(5000))
    try:
        with failed as account:
            account.debit(Money(1000))
            raise RuntimeError("Simulated transaction failure")
    except RuntimeError:
        pass

    assert failed.balance == Money(5000)

    record = DynamicRecord(name="Repository", version=1)
    record.version = 2
    assert record.version == 2

    print("All special-method tests passed.")


def demonstrate() -> None:
    print("\nSPECIAL METHODS DEMONSTRATION")

    amount = Money(1250.50)
    print("str:", str(amount))
    print("repr:", repr(amount))
    print("float:", float(amount))
    print("bool:", bool(amount))

    inventory = Inventory({"Laptop": 5, "Monitor": 3})
    print("Inventory:", inventory)
    print("Total units:", len(inventory))
    print("Contains Laptop:", "Laptop" in inventory)

    print("\nIteration:")
    for item, quantity in inventory:
        print(f"{item}: {quantity}")

    sequence = NumberSequence([1, 2, 3, 4])
    print("Reversed sequence:", list(reversed(sequence)))

    policy = DiscountPolicy(15)
    print("Discounted price:", policy(Money(2000)))

    record = DynamicRecord(owner="Engineering", status="Active")
    print("Dynamic record:", record)

    try:
        print(record.unknown)
    except AttributeError as error:
        print("Expected attribute error:", error)

    try:
        print(Money(100, "INR") + Money(50, "USD"))
    except SpecialMethodError as error:
        print("Expected currency error:", error)

    transaction = ManagedTransaction(Money(10000))
    with transaction as account:
        account.debit(Money(2500))
        account.credit(Money(500))
        account.commit()

    print("Committed balance:", transaction.balance)

    serialized = {
        "amount": amount.amount,
        "currency": amount.currency,
    }
    print("JSON:", json.dumps(serialized))


if __name__ == "__main__":
    run_tests()
    demonstrate()
