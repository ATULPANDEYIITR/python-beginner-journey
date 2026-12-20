#!/usr/bin/env python3
"""Day 111: Testing with pytest.

Install: python -m pip install pytest
Run:     python -m pytest -v day_111_testing_with_pytest.py

The module contains application functions and pytest-discovered tests.
It demonstrates fixtures, parameterisation, temporary paths, monkeypatch,
and readable failure assertions.
"""

from pathlib import Path
from typing import Callable

import pytest


def normalise_username(value: str) -> str:
    """Normalise a username and reject values that cannot identify a user."""
    if not isinstance(value, str):
        raise TypeError("username must be text")
    cleaned = value.strip().lower()
    if not cleaned:
        raise ValueError("username cannot be empty")
    if any(character.isspace() for character in cleaned):
        raise ValueError("username cannot contain internal whitespace")
    return cleaned


def load_greeting(path: Path) -> str:
    """Read a small UTF-8 greeting file and provide a helpful error."""
    try:
        return path.read_text(encoding="utf-8").strip()
    except FileNotFoundError as error:
        raise FileNotFoundError(f"greeting file not found: {path}") from error


def fetch_display_name(fetcher: Callable[[str], dict[str, str]], user_id: int) -> str:
    """Use an injected dependency so the function is easy to test."""
    if user_id <= 0:
        raise ValueError("user_id must be positive")
    response = fetcher(f"/users/{user_id}")
    name = response.get("name", "").strip()
    if not name:
        raise ValueError("response did not contain a display name")
    return name


@pytest.fixture
def sample_user() -> dict[str, object]:
    """A fresh fixture is provided to each test that requests it."""
    return {"id": 7, "name": "Asha", "active": True}


@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ("Asha", "asha"),
        ("  RAVI  ", "ravi"),
        ("Mira_21", "mira_21"),
    ],
)
def test_username_normalisation(raw: str, expected: str) -> None:
    assert normalise_username(raw) == expected


@pytest.mark.parametrize("invalid", ["", "   ", "two words"])
def test_username_rejects_invalid_values(invalid: str) -> None:
    with pytest.raises(ValueError):
        normalise_username(invalid)


def test_fixture_provides_sample_user(sample_user: dict[str, object]) -> None:
    assert sample_user["id"] == 7
    assert sample_user["active"] is True


def test_load_greeting_uses_temporary_file(tmp_path: Path) -> None:
    greeting_file = tmp_path / "greeting.txt"
    greeting_file.write_text("  Hello, pytest!  ", encoding="utf-8")
    assert load_greeting(greeting_file) == "Hello, pytest!"


def test_missing_file_has_context(tmp_path: Path) -> None:
    with pytest.raises(FileNotFoundError, match="greeting file not found"):
        load_greeting(tmp_path / "missing.txt")


def test_fetcher_is_replaced_without_network(monkeypatch: pytest.MonkeyPatch) -> None:
    calls: list[str] = []

    def fake_fetcher(path: str) -> dict[str, str]:
        calls.append(path)
        return {"name": " Asha Pandey "}

    # monkeypatch.setattr can replace a module or object attribute. Here the
    # dependency is injected directly, so a deterministic fake is sufficient.
    assert fetch_display_name(fake_fetcher, 7) == "Asha Pandey"
    assert calls == ["/users/7"]


def test_fetcher_rejects_missing_name() -> None:
    def empty_fetcher(_: str) -> dict[str, str]:
        return {"name": " "}

    with pytest.raises(ValueError, match="display name"):
        fetch_display_name(empty_fetcher, 7)
