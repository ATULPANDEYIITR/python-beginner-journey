#!/usr/bin/env python3
"""Day 115: Common software design patterns.

Run: python day_115_common_software_design_patterns.py

The example demonstrates Strategy, Factory, Observer, and Adapter patterns.
Patterns are reusable design ideas, not rules that must be applied everywhere.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Callable, Protocol


# STRATEGY: interchangeable algorithms share one contract.
class DiscountStrategy(Protocol):
    def discount(self, amount: float) -> float:
        """Return the discount amount."""


class NoDiscount:
    def discount(self, amount: float) -> float:
        return 0.0


class MemberDiscount:
    def discount(self, amount: float) -> float:
        return amount * 0.10


class SeasonalDiscount:
    def discount(self, amount: float) -> float:
        return amount * 0.15


# FACTORY: centralise selection and construction of a related object.
def discount_factory(name: str) -> DiscountStrategy:
    strategies: dict[str, Callable[[], DiscountStrategy]] = {
        "none": NoDiscount,
        "member": MemberDiscount,
        "seasonal": SeasonalDiscount,
    }
    try:
        return strategies[name.lower()]()
    except KeyError as error:
        raise ValueError(f"unknown discount strategy: {name}") from error


@dataclass(frozen=True)
class Invoice:
    subtotal: float
    strategy: DiscountStrategy

    def total(self) -> float:
        if self.subtotal < 0:
            raise ValueError("subtotal cannot be negative")
        return round(self.subtotal - self.strategy.discount(self.subtotal), 2)


# OBSERVER: one event notifies multiple subscribers.
class EventBus:
    def __init__(self) -> None:
        self._subscribers: dict[str, list[Callable[[dict[str, str]], None]]] = {}

    def subscribe(
        self, event_name: str, callback: Callable[[dict[str, str]], None]
    ) -> None:
        self._subscribers.setdefault(event_name, []).append(callback)

    def publish(self, event_name: str, payload: dict[str, str]) -> None:
        for callback in self._subscribers.get(event_name, []):
            callback(payload)


# ADAPTER: translate a new interface to an existing legacy interface.
class LegacyNotifier:
    def send_sms(self, phone: str, text: str) -> None:
        print(f"LEGACY SMS to {phone}: {text}")


class NotificationAdapter:
    def __init__(self, legacy: LegacyNotifier) -> None:
        self._legacy = legacy

    def send(self, recipient: str, message: str) -> None:
        self._legacy.send_sms(recipient, message)


def main() -> None:
    invoice = Invoice(1000.0, discount_factory("member"))
    assert invoice.total() == 900.0
    print("STRATEGY + FACTORY: invoice total =", invoice.total())

    events = EventBus()
    received: list[str] = []
    events.subscribe("invoice.paid", lambda event: received.append("email:" + event["id"]))
    events.subscribe("invoice.paid", lambda event: received.append("audit:" + event["id"]))
    events.publish("invoice.paid", {"id": "INV-001"})
    assert received == ["email:INV-001", "audit:INV-001"]
    print("OBSERVER:", ", ".join(received))

    notifier = NotificationAdapter(LegacyNotifier())
    notifier.send("+910000000000", "Invoice INV-001 paid")
    print("All Day 115 demonstrations passed.")


if __name__ == "__main__":
    main()
