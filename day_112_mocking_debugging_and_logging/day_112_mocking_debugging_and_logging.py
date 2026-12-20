#!/usr/bin/env python3
"""Day 112: Mocking, debugging, and logging.

Run: python day_112_mocking_debugging_and_logging.py
Debug: python -m pdb day_112_mocking_debugging_and_logging.py

This example separates business logic from an external inventory dependency,
uses unittest.mock to control the dependency, and logs useful diagnostic
information without printing secrets or swallowing exceptions.
"""

from __future__ import annotations

import logging
from typing import Protocol
from unittest.mock import Mock, call


logger = logging.getLogger("inventory")


class InventoryRepository(Protocol):
    def available(self, sku: str) -> int:
        """Return the number of units available for a SKU."""


def reserve_stock(repository: InventoryRepository, sku: str, quantity: int) -> bool:
    """Reserve stock after validating the request and checking availability."""
    if not sku.strip():
        raise ValueError("SKU cannot be empty")
    if isinstance(quantity, bool) or not isinstance(quantity, int) or quantity <= 0:
        raise ValueError("quantity must be a positive integer")

    logger.debug("Checking stock for SKU %s", sku)
    available = repository.available(sku)

    if available < 0:
        raise RuntimeError("repository returned an invalid stock count")
    if available < quantity:
        logger.info("Insufficient stock for SKU %s", sku)
        return False

    logger.info("Reservation accepted for SKU %s: %d unit(s)", sku, quantity)
    return True


def configure_logging() -> None:
    """Configure readable logs; applications may configure this centrally."""
    logging.basicConfig(
        level=logging.DEBUG,
        format="%(levelname)s %(name)s %(message)s",
    )


def demonstrate_mocking() -> None:
    # Mock is a controllable stand-in for a slow or external dependency.
    repository = Mock(spec=InventoryRepository)
    repository.available.return_value = 8

    assert reserve_stock(repository, "BOOK-01", 3) is True
    repository.available.assert_called_once_with("BOOK-01")

    # Reset the call history and test insufficient inventory.
    repository.reset_mock()
    repository.available.return_value = 2
    assert reserve_stock(repository, "BOOK-01", 3) is False
    repository.available.assert_called_once_with("BOOK-01")

    # side_effect can simulate an unavailable database or service.
    repository.reset_mock()
    repository.available.side_effect = ConnectionError("test connection failure")
    try:
        reserve_stock(repository, "BOOK-01", 1)
    except ConnectionError as error:
        logger.warning("Expected dependency failure in demonstration: %s", error)
    else:
        raise AssertionError("Expected the fake repository to raise")

    # A mock can verify ordered interactions when call order matters.
    repository.reset_mock()
    repository.available.side_effect = None
    repository.available.return_value = 5
    reserve_stock(repository, "PEN-02", 2)
    assert repository.mock_calls == [call.available("PEN-02")]


def demonstrate_logging_and_error_context() -> None:
    logger.debug("Debug messages help inspect decisions during development.")
    try:
        reserve_stock(Mock(available=Mock(return_value=-1)), "BAD-COUNT", 1)
    except RuntimeError:
        logger.exception("Invalid repository data was detected")
    else:
        raise AssertionError("Invalid repository data should be rejected")


def main() -> None:
    configure_logging()
    logger.info("Starting Day 112 demonstration")
    demonstrate_mocking()
    demonstrate_logging_and_error_context()
    logger.info("All mock interaction checks passed")


if __name__ == "__main__":
    main()
