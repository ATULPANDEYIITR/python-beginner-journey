"""
TYPE HINTS IN PYTHON
Python 3.12+

Demonstrates:
- Built-in and collection type annotations
- Function and variable annotations
- Optional and union types
- Type aliases
- Literal and Final
- TypedDict
- NamedTuple
- Dataclasses
- Enums
- Generics and TypeVar
- Protocols and structural subtyping
- Callable and ParamSpec
- Iterator, Iterable, Generator
- TypeGuard and TypeIs
- Overloads
- Self
- Annotated
- Runtime validation
- Recursive types
- Asynchronous type hints
- Static analysis concepts
- JSON validation and serialization
- Testing and error handling

Run:
    python type_hints.py

No external dependencies required.
"""

from __future__ import annotations

import asyncio
import json
import math
import re
from collections.abc import (
    Callable,
    Generator,
    Iterable,
    Iterator,
    Mapping,
    Sequence,
)
from dataclasses import dataclass, field
from enum import Enum
from functools import wraps
from pathlib import Path
from typing import (
    Annotated,
    Any,
    Final,
    Generic,
    Literal,
    NamedTuple,
    NewType,
    NotRequired,
    ParamSpec,
    Protocol,
    TypeAlias,
    TypeGuard,
    TypedDict,
    TypeVar,
    cast,
    get_type_hints,
    overload,
    runtime_checkable,
    Self,
)

# ---------------------------------------------------------
# 1. Basic type annotations
# ---------------------------------------------------------

application_name: str = "Repository Type Safety"
version: float = 1.0
maximum_retries: int = 3
is_production: bool = False

# Python type hints are not automatically enforced at runtime.


def calculate_average(values: Sequence[float]) -> float:
    if not values:
        raise ValueError("At least one value is required.")

    if not all(math.isfinite(value) for value in values):
        raise ValueError("Values must be finite numbers.")

    return sum(values) / len(values)


# ---------------------------------------------------------
# 2. Collection annotations
# ---------------------------------------------------------

repository_tags: list[str] = ["python", "typing", "quality"]

repository_scores: dict[str, float] = {
    "python": 95.5,
    "javascript": 91.0,
}

unique_languages: set[str] = {"Python", "JavaScript", "C++"}

coordinates: tuple[float, float] = (28.6139, 77.2090)

language_sequence: Sequence[str] = [
    "Python",
    "JavaScript",
    "Java",
]


# ---------------------------------------------------------
# 3. Union, Optional and Literal
# ---------------------------------------------------------

UserIdentifier: TypeAlias = int | str

DeploymentStatus: TypeAlias = Literal[
    "pending",
    "running",
    "completed",
    "failed",
]


def identify_user(user_id: UserIdentifier) -> str:
    return f"User identifier: {user_id}"


def find_repository(
    repository_id: int,
    description: str | None = None,
) -> dict[str, object]:
    if repository_id <= 0:
        raise ValueError("Repository ID must be positive.")

    return {
        "id": repository_id,
        "description": description,
    }


def validate_status(status: DeploymentStatus) -> bool:
    return status in {
        "pending",
        "running",
        "completed",
        "failed",
    }


# ---------------------------------------------------------
# 4. Type aliases and NewType
# ---------------------------------------------------------

RepositoryId = NewType("RepositoryId", int)
CommitHash = NewType("CommitHash", str)


def get_commit(
    repository_id: RepositoryId,
    commit_hash: CommitHash,
) -> str:
    return f"{repository_id}:{commit_hash}"


# NewType distinguishes logical types to static checkers.
# It does not create a new runtime class.


# ---------------------------------------------------------
# 5. Final and constants
# ---------------------------------------------------------

MAXIMUM_COMMIT_SIZE: Final[int] = 1000
DEFAULT_BRANCH: Final[str] = "main"


# ---------------------------------------------------------
# 6. TypedDict
# ---------------------------------------------------------

class RepositoryRecord(TypedDict):
    repository_id: int
    name: str
    language: str
    active: bool
    description: NotRequired[str]


def validate_repository_record(
    record: Mapping[str, object],
) -> RepositoryRecord:
    required = {
        "repository_id",
        "name",
        "language",
        "active",
    }

    if not required.issubset(record.keys()):
        raise ValueError("Missing required repository fields.")

    repository_id = record["repository_id"]
    name = record["name"]
    language = record["language"]
    active = record["active"]

    if type(repository_id) is not int or repository_id <= 0:
        raise ValueError("Invalid repository ID.")

    if not isinstance(name, str) or not name.strip():
        raise ValueError("Invalid repository name.")

    if not isinstance(language, str) or not language.strip():
        raise ValueError("Invalid programming language.")

    if not isinstance(active, bool):
        raise ValueError("Active must be a boolean.")

    result: RepositoryRecord = {
        "repository_id": repository_id,
        "name": name.strip(),
        "language": language.strip(),
        "active": active,
    }

    if "description" in record:
        description = record["description"]

        if not isinstance(description, str):
            raise ValueError("Description must be a string.")

        result["description"] = description

    return result


# ---------------------------------------------------------
# 7. NamedTuple
# ---------------------------------------------------------

class RepositoryStatistics(NamedTuple):
    total_commits: int
    accepted_commits: int
    rejected_commits: int


# ---------------------------------------------------------
# 8. Enum and dataclass
# ---------------------------------------------------------

class ReviewState(Enum):
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"


@dataclass(slots=True)
class Commit:
    commit_hash: CommitHash
    author: str
    message: str
    files_changed: int
    additions: int = 0
    deletions: int = 0

    def __post_init__(self) -> None:
        if not re.fullmatch(r"[a-f0-9]{7,40}", self.commit_hash):
            raise ValueError("Invalid commit hash.")

        if not self.author.strip():
            raise ValueError("Author is required.")

        if not self.message.strip():
            raise ValueError("Commit message is required.")

        if self.files_changed < 0:
            raise ValueError("Files changed cannot be negative.")

        if self.additions < 0 or self.deletions < 0:
            raise ValueError("Change counts cannot be negative.")


@dataclass(slots=True)
class Repository:
    repository_id: RepositoryId
    name: str
    language: str
    commits: list[Commit] = field(default_factory=list)

    def add_commit(self, commit: Commit) -> None:
        if any(
            existing.commit_hash == commit.commit_hash
            for existing in self.commits
        ):
            raise ValueError("Duplicate commit.")

        self.commits.append(commit)

    def total_changes(self) -> int:
        return sum(
            commit.additions + commit.deletions
            for commit in self.commits
        )

    def commit_count(self) -> int:
        return len(self.commits)


# ---------------------------------------------------------
# 9. Generic types
# ---------------------------------------------------------

T = TypeVar("T")
K = TypeVar("K")
V = TypeVar("V")


class RepositoryCache(Generic[K, V]):
    def __init__(self) -> None:
        self._records: dict[K, V] = {}

    def set(self, key: K, value: V) -> None:
        self._records[key] = value

    def get(self, key: K) -> V | None:
        return self._records.get(key)

    def delete(self, key: K) -> bool:
        return self._records.pop(key, None) is not None

    def values(self) -> list[V]:
        return list(self._records.values())


def first_item(items: Sequence[T]) -> T | None:
    return items[0] if items else None


def group_by(
    items: Iterable[T],
    key_function: Callable[[T], K],
) -> dict[K, list[T]]:
    result: dict[K, list[T]] = {}

    for item in items:
        key = key_function(item)
        result.setdefault(key, []).append(item)

    return result


# ---------------------------------------------------------
# 10. Protocol and structural subtyping
# ---------------------------------------------------------

@runtime_checkable
class RepositoryStorage(Protocol):
    def save(self, repository: Repository) -> None:
        ...

    def load(
        self,
        repository_id: RepositoryId,
    ) -> Repository | None:
        ...


class MemoryRepositoryStorage:
    def __init__(self) -> None:
        self._repositories: dict[RepositoryId, Repository] = {}

    def save(self, repository: Repository) -> None:
        self._repositories[repository.repository_id] = repository

    def load(
        self,
        repository_id: RepositoryId,
    ) -> Repository | None:
        return self._repositories.get(repository_id)


def persist_repository(
    storage: RepositoryStorage,
    repository: Repository,
) -> None:
    storage.save(repository)


# ---------------------------------------------------------
# 11. Callable
# ---------------------------------------------------------

def execute_operation(
    operation: Callable[[int, int], int],
    first: int,
    second: int,
) -> int:
    return operation(first, second)


def add(first: int, second: int) -> int:
    return first + second


def multiply(first: int, second: int) -> int:
    return first * second


# ---------------------------------------------------------
# 12. ParamSpec and decorators
# ---------------------------------------------------------

P = ParamSpec("P")
R = TypeVar("R")


def logged(
    function: Callable[P, R],
) -> Callable[P, R]:
    @wraps(function)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        print(f"Executing: {function.__name__}")
        return function(*args, **kwargs)

    return wrapper


@logged
def calculate_commit_count(
    commits: Sequence[Commit],
    minimum: int = 0,
) -> int:
    return sum(
        1 for commit in commits
        if commit.files_changed >= minimum
    )


# ---------------------------------------------------------
# 13. Iterable, Iterator and Generator
# ---------------------------------------------------------

def generate_commit_numbers(
    total: int,
) -> Generator[int, None, None]:
    if total < 0:
        raise ValueError("Total cannot be negative.")

    for number in range(1, total + 1):
        yield number


def filter_large_commits(
    commits: Iterable[Commit],
    minimum_changes: int,
) -> Iterator[Commit]:
    if minimum_changes < 0:
        raise ValueError("Minimum changes cannot be negative.")

    for commit in commits:
        if commit.additions + commit.deletions >= minimum_changes:
            yield commit


# ---------------------------------------------------------
# 14. Overloads
# ---------------------------------------------------------

@overload
def normalize_value(value: int) -> int:
    ...


@overload
def normalize_value(value: str) -> str:
    ...


def normalize_value(value: int | str) -> int | str:
    if isinstance(value, int):
        return abs(value)

    if isinstance(value, str):
        return value.strip().lower()

    raise TypeError("Unsupported value type.")


# ---------------------------------------------------------
# 15. TypeGuard
# ---------------------------------------------------------

def is_string_list(
    values: list[object],
) -> TypeGuard[list[str]]:
    return all(isinstance(value, str) for value in values)


def process_strings(values: list[object]) -> str:
    if not is_string_list(values):
        raise TypeError("All elements must be strings.")

    return ", ".join(values)


# ---------------------------------------------------------
# 16. Annotated types
# ---------------------------------------------------------

PositiveInteger = Annotated[int, "Must be greater than zero"]
NonEmptyString = Annotated[str, "Must not be empty"]


def create_repository(
    repository_id: PositiveInteger,
    name: NonEmptyString,
) -> Repository:
    if repository_id <= 0:
        raise ValueError("Repository ID must be positive.")

    if not name.strip():
        raise ValueError("Repository name cannot be empty.")

    return Repository(
        repository_id=RepositoryId(repository_id),
        name=name.strip(),
        language="Python",
    )


# Annotated metadata is descriptive.
# Explicit runtime validation remains necessary.


# ---------------------------------------------------------
# 17. Self
# ---------------------------------------------------------

@dataclass
class RepositoryBuilder:
    name: str = ""
    language: str = "Python"

    def set_name(self, name: str) -> Self:
        if not name.strip():
            raise ValueError("Name cannot be empty.")

        self.name = name.strip()
        return self

    def set_language(self, language: str) -> Self:
        if not language.strip():
            raise ValueError("Language cannot be empty.")

        self.language = language.strip()
        return self


# ---------------------------------------------------------
# 18. Runtime type inspection
# ---------------------------------------------------------

def inspect_function_annotations(
    function: Callable[..., Any],
) -> dict[str, Any]:
    return get_type_hints(function)


# ---------------------------------------------------------
# 19. JSON serialization and deserialization
# ---------------------------------------------------------

def serialize_repository(
    repository: Repository,
    destination: Path,
) -> None:
    payload = {
        "repository_id": int(repository.repository_id),
        "name": repository.name,
        "language": repository.language,
        "commits": [
            {
                "commit_hash": str(commit.commit_hash),
                "author": commit.author,
                "message": commit.message,
                "files_changed": commit.files_changed,
                "additions": commit.additions,
                "deletions": commit.deletions,
            }
            for commit in repository.commits
        ],
    }

    destination.parent.mkdir(parents=True, exist_ok=True)

    temporary = destination.with_suffix(
        destination.suffix + ".tmp"
    )

    try:
        temporary.write_text(
            json.dumps(payload, indent=2),
            encoding="utf-8",
        )
        temporary.replace(destination)
    except OSError:
        temporary.unlink(missing_ok=True)
        raise


def deserialize_repository(
    source: Path,
) -> Repository:
    try:
        payload = json.loads(source.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise ValueError("Unable to load repository JSON.") from error

    if not isinstance(payload, dict):
        raise ValueError("Repository JSON must be an object.")

    required = {"repository_id", "name", "language", "commits"}

    if not required.issubset(payload):
        raise ValueError("Repository JSON has missing fields.")

    if type(payload["repository_id"]) is not int:
        raise ValueError("Repository ID must be an integer.")

    if not isinstance(payload["name"], str):
        raise ValueError("Repository name must be a string.")

    if not isinstance(payload["language"], str):
        raise ValueError("Language must be a string.")

    if not isinstance(payload["commits"], list):
        raise ValueError("Commits must be a list.")

    repository = Repository(
        repository_id=RepositoryId(payload["repository_id"]),
        name=payload["name"],
        language=payload["language"],
    )

    for item in payload["commits"]:
        if not isinstance(item, dict):
            raise ValueError("Each commit must be an object.")

        required_commit_fields = {
            "commit_hash",
            "author",
            "message",
            "files_changed",
            "additions",
            "deletions",
        }

        if not required_commit_fields.issubset(item):
            raise ValueError("Commit has missing fields.")

        for field_name in (
            "files_changed",
            "additions",
            "deletions",
        ):
            if type(item[field_name]) is not int:
                raise ValueError(
                    f"{field_name} must be an integer."
                )

        repository.add_commit(
            Commit(
                commit_hash=CommitHash(item["commit_hash"]),
                author=item["author"],
                message=item["message"],
                files_changed=item["files_changed"],
                additions=item["additions"],
                deletions=item["deletions"],
            )
        )

    return repository


# ---------------------------------------------------------
# 20. Asynchronous type annotations
# ---------------------------------------------------------

async def fetch_repository(
    storage: RepositoryStorage,
    repository_id: RepositoryId,
) -> Repository | None:
    # Demonstration of an asynchronous service boundary.
    await asyncio.sleep(0)
    return storage.load(repository_id)


async def process_repositories(
    repositories: Sequence[Repository],
) -> list[str]:
    async def process(repository: Repository) -> str:
        await asyncio.sleep(0)
        return (
            f"{repository.name}: "
            f"{repository.commit_count()} commits"
        )

    return list(
        await asyncio.gather(
            *(process(repository) for repository in repositories)
        )
    )


# ---------------------------------------------------------
# 21. Type hint testing
# ---------------------------------------------------------

def run_tests() -> None:
    assert calculate_average([10.0, 20.0, 30.0]) == 20.0

    try:
        calculate_average([])
        raise AssertionError("Empty sequence was accepted.")
    except ValueError:
        pass

    assert normalize_value(-10) == 10
    assert normalize_value(" Python ") == "python"

    assert process_strings(["Python", "Java"]) == "Python, Java"

    assert execute_operation(add, 10, 20) == 30
    assert execute_operation(multiply, 5, 4) == 20

    assert list(generate_commit_numbers(3)) == [1, 2, 3]

    assert RepositoryCache[int, str]().get(1) is None

    record = validate_repository_record({
        "repository_id": 1,
        "name": "Type Hints",
        "language": "Python",
        "active": True,
    })

    assert record["active"] is True

    repository = create_repository(1, "Type Safety")
    assert repository.name == "Type Safety"

    assert isinstance(
        MemoryRepositoryStorage(),
        RepositoryStorage,
    )


# ---------------------------------------------------------
# 22. Complete demonstration
# ---------------------------------------------------------

async def main() -> None:
    run_tests()

    repository = Repository(
        repository_id=RepositoryId(101),
        name="python-type-hints",
        language="Python",
    )

    commits = [
        Commit(
            commit_hash=CommitHash("a123456"),
            author="Developer A",
            message="Add type annotations",
            files_changed=4,
            additions=120,
            deletions=10,
        ),
        Commit(
            commit_hash=CommitHash("b123456"),
            author="Developer B",
            message="Introduce generic repository cache",
            files_changed=3,
            additions=85,
            deletions=5,
        ),
        Commit(
            commit_hash=CommitHash("c123456"),
            author="Developer C",
            message="Add runtime validation",
            files_changed=2,
            additions=60,
            deletions=15,
        ),
    ]

    for commit in commits:
        repository.add_commit(commit)

    storage = MemoryRepositoryStorage()
    persist_repository(storage, repository)

    loaded = await fetch_repository(
        storage,
        RepositoryId(101),
    )

    if loaded is None:
        raise RuntimeError("Repository was not found.")

    print("\nTYPE HINTS DEMONSTRATION")
    print("=" * 45)

    print("Repository:", loaded.name)
    print("Language:", loaded.language)
    print("Commit count:", loaded.commit_count())
    print("Total changes:", loaded.total_changes())

    print(
        "Large commits:",
        [
            commit.commit_hash
            for commit in filter_large_commits(
                loaded.commits,
                100,
            )
        ],
    )

    print(
        "Grouped commits:",
        {
            author: len(author_commits)
            for author, author_commits in group_by(
                loaded.commits,
                lambda commit: commit.author,
            ).items()
        },
    )

    print(
        "Async processing:",
        await process_repositories([loaded]),
    )

    print(
        "Function annotations:",
        inspect_function_annotations(calculate_average),
    )

    output_file = Path("repository_type_hints.json")
    serialize_repository(loaded, output_file)

    restored = deserialize_repository(output_file)

    print("Restored repository:", restored.name)
    print("JSON file:", output_file.resolve())
    print("\nAll tests passed.")


if __name__ == "__main__":
    asyncio.run(main())
