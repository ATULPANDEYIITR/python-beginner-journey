#!/usr/bin/env python3
"""Day 108: Method Resolution Order (MRO) and descriptors.

Run with: python day_108_method_resolution_order_and_descriptors.py

The example demonstrates Python's C3 method-resolution order, cooperative
multiple inheritance through super(), and the descriptor protocol.
"""

from __future__ import annotations

from typing import Any


# ---------------------------------------------------------------------------
# Part 1: Multiple inheritance and the C3 method-resolution order
# ---------------------------------------------------------------------------

class WorkflowBase:
    """Root class in a cooperative method chain."""

    def execute(self) -> list[str]:
        return ["base execution"]


class AuditMixin(WorkflowBase):
    """Adds an audit step and delegates to the next class in the MRO."""

    def execute(self) -> list[str]:
        return ["audit"] + super().execute()


class ValidationMixin(WorkflowBase):
    """Adds input validation and delegates to the next class in the MRO."""

    def execute(self) -> list[str]:
        return ["validation"] + super().execute()


class DataPipeline(AuditMixin, ValidationMixin):
    """Combines two independent behaviours through cooperative inheritance."""

    def execute(self) -> list[str]:
        return ["pipeline"] + super().execute()


# The C3 linearization for DataPipeline is:
# DataPipeline -> AuditMixin -> ValidationMixin -> WorkflowBase -> object.
# Each class appears once, and super() means "next in this order", not
# "call my parent class directly".


# ---------------------------------------------------------------------------
# Part 2: A data descriptor
# ---------------------------------------------------------------------------

class PositiveNumber:
    """Descriptor that stores a positive numeric value on each instance.

    __set_name__ receives the owner class and attribute name when the class
    body is created. The descriptor uses a private instance-dictionary key
    so values belonging to different objects remain independent.
    """

    def __set_name__(self, owner: type, name: str) -> None:
        self.public_name = name
        self.storage_name = "_" + name

    def __get__(self, instance: object | None, owner: type | None = None) -> Any:
        # Access through the class returns the descriptor itself.
        if instance is None:
            return self
        return getattr(instance, self.storage_name, None)

    def __set__(self, instance: object, value: float) -> None:
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            raise TypeError(f"{self.public_name} must be a number")
        if value <= 0:
            raise ValueError(f"{self.public_name} must be greater than zero")
        setattr(instance, self.storage_name, value)


class Wallet:
    balance = PositiveNumber()

    def __init__(self, owner: str, balance: float) -> None:
        self.owner = owner
        self.balance = balance


def demonstrate_mro() -> None:
    print("METHOD RESOLUTION ORDER")
    print(" -> ".join(cls.__name__ for cls in DataPipeline.__mro__))

    pipeline = DataPipeline()
    steps = pipeline.execute()
    print("Cooperative execution:", " -> ".join(steps))

    assert DataPipeline.__mro__[:4] == (
        DataPipeline,
        AuditMixin,
        ValidationMixin,
        WorkflowBase,
    )
    assert steps == ["pipeline", "audit", "validation", "base execution"]


def demonstrate_descriptor() -> None:
    print("\nDESCRIPTOR PROTOCOL")
    wallet = Wallet("Asha", 2500)
    print(f"{wallet.owner}'s balance: {wallet.balance}")

    wallet.balance = 3200
    print("Updated balance:", wallet.balance)

    try:
        wallet.balance = -10
    except ValueError as error:
        print("Rejected invalid balance:", error)
    else:
        raise AssertionError("A negative balance should be rejected.")

    try:
        wallet.balance = "unknown"  # type: ignore[assignment]
    except TypeError as error:
        print("Rejected wrong data type:", error)
    else:
        raise AssertionError("A non-numeric balance should be rejected.")

    # A descriptor is a reusable class-level object, while its values are
    # stored separately on each Wallet instance.
    another_wallet = Wallet("Ravi", 700)
    assert wallet.balance == 3200
    assert another_wallet.balance == 700
    print("Independent instance values: PASS")


def main() -> None:
    demonstrate_mro()
    demonstrate_descriptor()
    print("\nAll Day 108 demonstrations passed.")


if __name__ == "__main__":
    main()
