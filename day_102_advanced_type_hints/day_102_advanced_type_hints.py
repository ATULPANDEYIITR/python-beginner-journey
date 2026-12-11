#!/usr/bin/env python3
"""
Advanced Type Hints
Python 3.11+

Demonstrates:
- Built-in and parameterized generic types
- TypeVar, Generic, ParamSpec, TypeVarTuple
- Protocol and structural subtyping
- TypedDict and Required/NotRequired
- Literal, Final, ClassVar, NewType
- Callable and callback contracts
- TypeGuard and TypeIs-compatible narrowing
- Self and recursive types
- Annotated metadata
- Overloads
- Generic repositories and dependency injection
- Async typing
- Runtime validation and serialization
- Reflection and introspection

Run:
    python advanced_type_hints.py
"""

from __future__ import annotations

import asyncio
import inspect
import json
import logging
from collections.abc import Callable, Iterable, Iterator, Mapping, Sequence
from dataclasses import dataclass, field, asdict
from datetime import UTC, datetime
from enum import Enum
from pathlib import Path
from typing import (
    Annotated,
    Any,
    ClassVar,
    Final,
    Generic,
    Literal,
    NewType,
    NotRequired,
    ParamSpec,
    Protocol,
    Required,
    TypeAlias,
    TypeGuard,
    TypeVar,
    TypeVarTuple,
    TypedDict,
    Unpack,
    get_args,
    get_origin,
    get_type_hints,
    overload,
    runtime_checkable,
    Self,
)

logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s %(message)s",
)
logger = logging.getLogger("advanced_types")

# ---------------------------------------------------------------------
# 1. Domain-specific types
# ---------------------------------------------------------------------

UserId = NewType("UserId", int)
RepositoryId = NewType("RepositoryId", int)
CommitHash = NewType("CommitHash", str)

Environment = Literal["development", "testing", "production"]
Severity = Literal["low", "medium", "high", "critical"]

JSONScalar: TypeAlias = str | int | float | bool | None
JSONValue: TypeAlias = (
    JSONScalar
    | list["JSONValue"]
    | dict[str, "JSONValue"]
)

MAX_IDENTIFIER_LENGTH: Final[int] = 128
DEFAULT_PAGE_SIZE: Final[int] = 25


class ReviewState(str, Enum):
    PENDING = "pending"
    APPROVED = "approved"
    CHANGES_REQUESTED = "changes_requested"
    DISMISSED = "dismissed"


@dataclass(frozen=True, slots=True)
class User:
    user_id: UserId
    username: str
    active: bool = True

    def __post_init__(self) -> None:
        if int(self.user_id) <= 0:
            raise ValueError("User ID must be positive")
        if not self.username.strip():
            raise ValueError("Username cannot be empty")


@dataclass(frozen=True, slots=True)
class Repository:
    repository_id: RepositoryId
    name: str
    owner: UserId
    environment: Environment

    def __post_init__(self) -> None:
        if int(self.repository_id) <= 0:
            raise ValueError("Repository ID must be positive")
        if not self.name.strip():
            raise ValueError("Repository name cannot be empty")


# ---------------------------------------------------------------------
# 2. TypedDict for partially populated external data
# ---------------------------------------------------------------------

class ReviewPayload(TypedDict):
    review_id: Required[int]
    reviewer_id: Required[int]
    state: Required[ReviewState]
    comment: NotRequired[str]
    submitted_at: NotRequired[str]


def validate_review_payload(
    payload: Mapping[str, object],
) -> TypeGuard[ReviewPayload]:
    """Validate untrusted mappings before treating them as ReviewPayload."""

    required = {"review_id", "reviewer_id", "state"}

    if not required.issubset(payload.keys()):
        return False

    if type(payload["review_id"]) is not int:
        return False

    if type(payload["reviewer_id"]) is not int:
        return False

    if payload["review_id"] <= 0 or payload["reviewer_id"] <= 0:
        return False

    if not isinstance(payload["state"], ReviewState):
        return False

    if "comment" in payload and not isinstance(payload["comment"], str):
        return False

    if "submitted_at" in payload and not isinstance(
        payload["submitted_at"], str
    ):
        return False

    return True


# ---------------------------------------------------------------------
# 3. Annotated metadata and validation
# ---------------------------------------------------------------------

@dataclass(frozen=True, slots=True)
class Range:
    minimum: int
    maximum: int

    def __post_init__(self) -> None:
        if self.minimum > self.maximum:
            raise ValueError("Invalid range")


@dataclass(frozen=True, slots=True)
class Description:
    text: str


PageSize = Annotated[
    int,
    Range(1, 100),
    Description("Maximum number of records returned by one page"),
]


def validate_page_size(value: object) -> PageSize:
    if type(value) is not int:
        raise TypeError("Page size must be an integer")

    if not 1 <= value <= 100:
        raise ValueError("Page size must be between 1 and 100")

    return value


def validate_annotated_value(
    value: object,
    annotation: object,
) -> bool:
    """Evaluate supported Annotated metadata without assuming a full validator."""

    origin = get_origin(annotation)

    if origin is not Annotated:
        return isinstance(value, annotation) if isinstance(annotation, type) else True

    base_type, *metadata = get_args(annotation)

    if not isinstance(base_type, type) or not isinstance(value, base_type):
        return False

    for item in metadata:
        if isinstance(item, Range):
            if not item.minimum <= value <= item.maximum:
                return False

    return True


# ---------------------------------------------------------------------
# 4. Generic functions and constrained TypeVar
# ---------------------------------------------------------------------

T = TypeVar("T")
K = TypeVar("K")
V = TypeVar("V")
Number = TypeVar("Number", int, float)


def first_or_none(items: Iterable[T]) -> T | None:
    return next(iter(items), None)


def unique_items(items: Iterable[T]) -> list[T]:
    """Preserve order while removing duplicates."""

    result: list[T] = []
    seen: set[T] = set()

    for item in items:
        if item not in seen:
            seen.add(item)
            result.append(item)

    return result


def calculate_average(values: Sequence[Number]) -> float:
    if not values:
        raise ValueError("Cannot calculate the average of an empty sequence")

    return sum(values) / len(values)


def invert_mapping(mapping: Mapping[K, V]) -> dict[V, list[K]]:
    result: dict[V, list[K]] = {}

    for key, value in mapping.items():
        result.setdefault(value, []).append(key)

    return result


# ---------------------------------------------------------------------
# 5. Generic classes and bounded TypeVar
# ---------------------------------------------------------------------

EntityT = TypeVar("EntityT", bound=object)


class InMemoryRepository(Generic[EntityT]):
    """A generic repository with indexed lookup."""

    def __init__(self) -> None:
        self._records: dict[int, EntityT] = {}

    def save(self, identifier: int, entity: EntityT) -> None:
        if identifier <= 0:
            raise ValueError("Identifier must be positive")

        self._records[identifier] = entity

    def get(self, identifier: int) -> EntityT | None:
        return self._records.get(identifier)

    def delete(self, identifier: int) -> bool:
        return self._records.pop(identifier, None) is not None

    def all(self) -> tuple[EntityT, ...]:
        return tuple(self._records.values())

    def __len__(self) -> int:
        return len(self._records)


# ---------------------------------------------------------------------
# 6. Protocol and structural subtyping
# ---------------------------------------------------------------------

@runtime_checkable
class Serializable(Protocol):
    def to_dict(self) -> dict[str, JSONValue]:
        ...


class Persistable(Protocol):
    @property
    def identifier(self) -> int:
        ...


@dataclass
class AuditEvent:
    event_id: int
    action: str
    actor: UserId
    timestamp: datetime = field(default_factory=lambda: datetime.now(UTC))

    @property
    def identifier(self) -> int:
        return self.event_id

    def to_dict(self) -> dict[str, JSONValue]:
        return {
            "event_id": self.event_id,
            "action": self.action,
            "actor": int(self.actor),
            "timestamp": self.timestamp.isoformat(),
        }


def serialize(item: Serializable) -> str:
    return json.dumps(item.to_dict(), sort_keys=True)


def persist(item: Persistable) -> int:
    if item.identifier <= 0:
        raise ValueError("Persistable identifiers must be positive")

    return item.identifier


# ---------------------------------------------------------------------
# 7. Callable, ParamSpec and decorators
# ---------------------------------------------------------------------

P = ParamSpec("P")
R = TypeVar("R")


def logged(
    function: Callable[P, R],
) -> Callable[P, R]:
    """Preserve a decorated function's static parameter and return contract."""

    def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        logger.info("Executing %s", function.__name__)
        return function(*args, **kwargs)

    return wrapper


@logged
def calculate_risk(score: float, threshold: float = 0.7) -> bool:
    if not 0.0 <= score <= 1.0:
        raise ValueError("Score must be between 0 and 1")

    return score >= threshold


Callback: TypeAlias = Callable[[AuditEvent], None]


class EventDispatcher:
    def __init__(self) -> None:
        self._subscribers: dict[str, list[Callback]] = {}

    def subscribe(self, event_name: str, callback: Callback) -> None:
        if not event_name.strip():
            raise ValueError("Event name cannot be empty")

        self._subscribers.setdefault(event_name, []).append(callback)

    def publish(self, event_name: str, event: AuditEvent) -> None:
        for callback in tuple(self._subscribers.get(event_name, ())):
            callback(event)


# ---------------------------------------------------------------------
# 8. Overloads and precise return contracts
# ---------------------------------------------------------------------

@overload
def normalize(value: str) -> str:
    ...


@overload
def normalize(value: list[str]) -> list[str]:
    ...


def normalize(value: str | list[str]) -> str | list[str]:
    if isinstance(value, str):
        return value.strip().lower()

    return [item.strip().lower() for item in value]


# ---------------------------------------------------------------------
# 9. Self and fluent interfaces
# ---------------------------------------------------------------------

@dataclass
class QueryBuilder:
    filters: dict[str, str] = field(default_factory=dict)
    limit_value: int = DEFAULT_PAGE_SIZE

    def where(self, key: str, value: str) -> Self:
        if not key.strip():
            raise ValueError("Filter key cannot be empty")

        self.filters[key] = value
        return self

    def limit(self, value: int) -> Self:
        self.limit_value = validate_page_size(value)
        return self

    def build(self) -> dict[str, JSONValue]:
        return {
            "filters": dict(self.filters),
            "limit": self.limit_value,
        }


# ---------------------------------------------------------------------
# 10. Variadic generics
# ---------------------------------------------------------------------

Ts = TypeVarTuple("Ts")


@dataclass(frozen=True)
class TypedTuple(Generic[Unpack[Ts]]):
    values: tuple[Unpack[Ts]]

    def as_tuple(self) -> tuple[Unpack[Ts]]:
        return self.values


# ---------------------------------------------------------------------
# 11. Recursive JSON validation
# ---------------------------------------------------------------------

def validate_json(
    value: object,
    depth: int = 0,
    max_depth: int = 32,
) -> TypeGuard[JSONValue]:
    if depth > max_depth:
        return False

    if value is None or type(value) in (str, int, float, bool):
        if isinstance(value, float):
            import math
            return math.isfinite(value)
        return True

    if isinstance(value, list):
        return all(
            validate_json(item, depth + 1, max_depth)
            for item in value
        )

    if isinstance(value, dict):
        return all(
            isinstance(key, str)
            and validate_json(item, depth + 1, max_depth)
            for key, item in value.items()
        )

    return False


# ---------------------------------------------------------------------
# 12. Async generic processing
# ---------------------------------------------------------------------

async def fetch_entity(
    repository: InMemoryRepository[T],
    identifier: int,
) -> T | None:
    await asyncio.sleep(0)
    return repository.get(identifier)


async def gather_entities(
    repository: InMemoryRepository[T],
    identifiers: Sequence[int],
) -> list[T | None]:
    tasks = [
        fetch_entity(repository, identifier)
        for identifier in identifiers
    ]

    return list(await asyncio.gather(*tasks))


# ---------------------------------------------------------------------
# 13. Reflection and annotation inspection
# ---------------------------------------------------------------------

def inspect_contracts(target: object) -> dict[str, str]:
    """Resolve annotations and return a readable contract description."""

    hints = get_type_hints(target, include_extras=True)

    return {
        name: str(annotation)
        for name, annotation in hints.items()
    }


def inspect_generic_type(annotation: object) -> dict[str, str]:
    origin = get_origin(annotation)
    arguments = get_args(annotation)

    return {
        "annotation": str(annotation),
        "origin": str(origin),
        "arguments": ", ".join(map(str, arguments)),
    }


# ---------------------------------------------------------------------
# 14. File handling with bounded input
# ---------------------------------------------------------------------

def save_json(
    path: Path,
    payload: JSONValue,
) -> None:
    if not validate_json(payload):
        raise TypeError("Payload is not valid JSON data")

    # Restrict output to the selected filename and avoid writing to a directory.
    if path.exists() and path.is_dir():
        raise IsADirectoryError(path)

    path.write_text(
        json.dumps(payload, indent=2, allow_nan=False),
        encoding="utf-8",
    )


def load_json(
    path: Path,
    max_bytes: int = 1_000_000,
) -> JSONValue:
    if max_bytes <= 0:
        raise ValueError("Maximum file size must be positive")

    if path.stat().st_size > max_bytes:
        raise ValueError("JSON file exceeds the permitted size")

    value: object = json.loads(path.read_text(encoding="utf-8"))

    if not validate_json(value):
        raise ValueError("File contains unsupported JSON values")

    return value


# ---------------------------------------------------------------------
# 15. Demonstration and executable assertions
# ---------------------------------------------------------------------

async def main() -> None:
    print("\nADVANCED TYPE HINTS")

    user = User(UserId(101), "reviewer_01")
    repository = Repository(
        RepositoryId(501),
        "secure-platform",
        user.user_id,
        "testing",
    )

    users = InMemoryRepository[User]()
    users.save(int(user.user_id), user)

    assert users.get(101) == user
    assert users.get(999) is None

    print("\n1. Generic repository")
    print(users.all())

    print("\n2. Protocol-based serialization")
    event = AuditEvent(1, "PULL_REQUEST_REVIEWED", user.user_id)
    print(serialize(event))
    assert persist(event) == 1
    assert isinstance(event, Serializable)

    print("\n3. TypedDict runtime validation")
    payload: dict[str, object] = {
        "review_id": 700,
        "reviewer_id": 101,
        "state": ReviewState.APPROVED,
        "comment": "Security checks passed",
    }

    assert validate_review_payload(payload)
    print(payload)

    invalid_payload: dict[str, object] = {
        "review_id": -1,
        "reviewer_id": 101,
        "state": ReviewState.APPROVED,
    }
    assert not validate_review_payload(invalid_payload)

    print("\n4. Annotated metadata")
    print(validate_annotated_value(25, PageSize))
    print(validate_page_size(25))

    print("\n5. Generic algorithms")
    assert first_or_none([10, 20, 30]) == 10
    assert first_or_none([]) is None
    assert unique_items([1, 2, 1, 3]) == [1, 2, 3]
    assert calculate_average([10, 20, 30]) == 20.0
    assert invert_mapping({"a": 1, "b": 1}) == {1: ["a", "b"]}

    print("\n6. ParamSpec decorator")
    print(calculate_risk(0.85))
    assert calculate_risk(0.85)

    print("\n7. Event-driven contracts")
    dispatcher = EventDispatcher()
    received: list[AuditEvent] = []

    dispatcher.subscribe("review", received.append)
    dispatcher.publish("review", event)

    assert len(received) == 1

    print("\n8. Overloads")
    assert normalize(" APPROVED ") == "approved"
    assert normalize([" OPEN ", " CLOSED "]) == ["open", "closed"]

    print("\n9. Self-based fluent builder")
    query = QueryBuilder().where("state", "open").limit(10)
    print(query.build())

    print("\n10. Variadic generic tuple")
    typed_tuple: TypedTuple[int, str, bool] = TypedTuple((1, "active", True))
    assert typed_tuple.as_tuple() == (1, "active", True)

    print("\n11. Recursive JSON validation")
    document: JSONValue = {
        "repository": repository.name,
        "enabled": True,
        "metrics": [1, 2, 3.5],
        "metadata": {"environment": repository.environment},
    }

    assert validate_json(document)
    assert not validate_json({"invalid": object()})

    print("\n12. Async generic lookup")
    results = await gather_entities(users, [101, 999])
    assert results == [user, None]
    print(results)

    print("\n13. Type reflection")
    print(inspect_contracts(calculate_risk))
    print(inspect_generic_type(list[str]))

    print("\n14. JSON file round trip")
    test_path = Path("advanced_types_output.json")

    try:
        save_json(test_path, document)
        restored = load_json(test_path)
        assert restored == document
        print("JSON round trip successful")
    finally:
        test_path.unlink(missing_ok=True)

    print("\nAll assertions passed.")


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except (ValueError, TypeError, OSError, json.JSONDecodeError) as exc:
        logger.error("Execution failed: %s", exc)
        raise
