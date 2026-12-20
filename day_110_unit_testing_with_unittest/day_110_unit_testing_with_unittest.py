#!/usr/bin/env python3
"""Day 110: Unit testing with Python's standard-library unittest.

Run: python day_110_unit_testing_with_unittest.py
Or:  python -m unittest -v day_110_unit_testing_with_unittest

unittest discovers methods whose names begin with test. setUp creates
per-test fixtures, subTest labels parameter cases, and assertRaises checks
expected failures.
"""

import unittest


class ShoppingCart:
    """Small unit under test with explicit validation and state."""

    def __init__(self) -> None:
        self._items: dict[str, tuple[float, int]] = {}

    def add_item(self, name: str, unit_price: float, quantity: int = 1) -> None:
        if not name.strip():
            raise ValueError("item name cannot be empty")
        if isinstance(unit_price, bool) or unit_price < 0:
            raise ValueError("unit price cannot be negative")
        if isinstance(quantity, bool) or not isinstance(quantity, int) or quantity <= 0:
            raise ValueError("quantity must be a positive integer")

        current_price, current_quantity = self._items.get(name, (unit_price, 0))
        if current_price != unit_price:
            raise ValueError("an item cannot be added with a different unit price")
        self._items[name] = (unit_price, current_quantity + quantity)

    def remove_item(self, name: str) -> None:
        if name not in self._items:
            raise KeyError(name)
        del self._items[name]

    def item_count(self) -> int:
        return sum(quantity for _, quantity in self._items.values())

    def subtotal(self) -> float:
        return round(
            sum(price * quantity for price, quantity in self._items.values()), 2
        )


class ShoppingCartTests(unittest.TestCase):
    """Each test receives a fresh cart so tests remain independent."""

    def setUp(self) -> None:
        self.cart = ShoppingCart()
        self.cart.add_item("Notebook", 50.0, 2)

    def test_add_item_updates_count_and_subtotal(self) -> None:
        self.cart.add_item("Pen", 10.0, 3)
        self.assertEqual(self.cart.item_count(), 5)
        self.assertAlmostEqual(self.cart.subtotal(), 130.0)

    def test_same_item_combines_quantity(self) -> None:
        self.cart.add_item("Notebook", 50.0, 1)
        self.assertEqual(self.cart.item_count(), 3)
        self.assertEqual(self.cart.subtotal(), 150.0)

    def test_remove_item(self) -> None:
        self.cart.remove_item("Notebook")
        self.assertEqual(self.cart.item_count(), 0)
        self.assertEqual(self.cart.subtotal(), 0.0)

    def test_missing_item_raises_key_error(self) -> None:
        with self.assertRaises(KeyError):
            self.cart.remove_item("Unknown")

    def test_invalid_inputs(self) -> None:
        invalid_cases = [
            ("", 10.0, 1),
            ("Book", -1.0, 1),
            ("Book", 10.0, 0),
            ("Book", 10.0, True),
        ]
        for name, price, quantity in invalid_cases:
            with self.subTest(name=name, price=price, quantity=quantity):
                with self.assertRaises(ValueError):
                    self.cart.add_item(name, price, quantity)

    def test_price_cannot_change_for_existing_item(self) -> None:
        with self.assertRaises(ValueError):
            self.cart.add_item("Notebook", 55.0, 1)
        # A failed operation must not partially modify the cart.
        self.assertEqual(self.cart.item_count(), 2)
        self.assertEqual(self.cart.subtotal(), 100.0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
