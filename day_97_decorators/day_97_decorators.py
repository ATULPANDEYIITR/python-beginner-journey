"""
decorators.py

Practical and advanced Python decorator implementations.

Topics:
- Functions as first-class objects
- Higher-order functions and closures
- Basic and parameterized decorators
- functools.wraps and metadata preservation
- Class-based decorators
- Multiple decorators and execution order
- Decorators with arguments
- Stateful decorators
- Caching and memoization
- Execution timing and logging
- Retry policies
- Validation and authorization
- Async decorators
- Decorator composition
- Unit-style assertions and edge cases

Python 3.10+
Standard library only.
"""

from __future__ import annotations

import asyncio
import functools
import inspect
import logging
import random
import time

from collections.abc import Callable
from dataclasses import dataclass
from typing import Any, TypeVar, ParamSpec


P = ParamSpec("P")
R = TypeVar("R")

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(message)s",
)
logger = logging.getLogger("decorator_system")


# ============================================================
# 1. FUNCTIONS AS FIRST-CLASS OBJECTS
# ============================================================

def greet(name: str) -> str:
    return f"Hello, {name}"


def execute_function(
    function: Callable[..., R],
    *args: Any,
    **kwargs: Any,
) -> R:
    """Accept another function and execute it."""
    if not callable(function):
        raise TypeError("Expected a callable object")

    return function(*args, **kwargs)


print("\n1. FIRST-CLASS FUNCTIONS")
print(execute_function(greet, "Python Developer"))


# ============================================================
# 2. BASIC FUNCTION DECORATOR
# ============================================================

def execution_logger(
    function: Callable[P, R],
) -> Callable[P, R]:
    """Wrap a function with execution logging."""

    @functools.wraps(function)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        logger.info("Calling %s", function.__name__)

        try:
            result = function(*args, **kwargs)
            logger.info("%s completed successfully", function.__name__)
            return result
        except Exception:
            logger.exception("%s failed", function.__name__)
            raise

    return wrapper


@execution_logger
def calculate_total(price: float, quantity: int) -> float:
    if price < 0 or quantity < 0:
        raise ValueError("Price and quantity must be non-negative")

    return price * quantity


print("\n2. BASIC DECORATOR")
print("Total:", calculate_total(125.50, 4))
print("Preserved name:", calculate_total.__name__)


# ============================================================
# 3. DECORATOR WITH ARGUMENTS
# ============================================================

def repeat(times: int) -> Callable[
    [Callable[P, R]],
    Callable[P, list[R]],
]:
    """Execute a function a fixed number of times."""

    if not isinstance(times, int) or isinstance(times, bool):
        raise TypeError("times must be an integer")

    if not 1 <= times <= 100:
        raise ValueError("times must be between 1 and 100")

    def decorator(function: Callable[P, R]) -> Callable[P, list[R]]:

        @functools.wraps(function)
        def wrapper(*args: P.args, **kwargs: P.kwargs) -> list[R]:
            return [
                function(*args, **kwargs)
                for _ in range(times)
            ]

        return wrapper

    return decorator


@repeat(3)
def generate_reference() -> str:
    return f"REF-{random.randint(1000, 9999)}"


print("\n3. PARAMETERIZED DECORATOR")
print(generate_reference())


# ============================================================
# 4. CLASS-BASED DECORATOR
# ============================================================

class CallCounter:
    """Callable decorator object maintaining execution state."""

    def __init__(self, function: Callable[..., Any]) -> None:
        self.function = function
        self.count = 0
        functools.update_wrapper(self, function)

    def __call__(self, *args: Any, **kwargs: Any) -> Any:
        self.count += 1
        return self.function(*args, **kwargs)


@CallCounter
def multiply(a: int, b: int) -> int:
    return a * b


print("\n4. CLASS-BASED DECORATOR")
print(multiply(5, 4))
print(multiply(3, 7))
print("Calls:", multiply.count)


# ============================================================
# 5. EXECUTION TIME DECORATOR
# ============================================================

def measure_time(
    function: Callable[P, R],
) -> Callable[P, R]:
    """Measure elapsed time using a monotonic clock."""

    @functools.wraps(function)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        start = time.perf_counter()

        try:
            return function(*args, **kwargs)
        finally:
            elapsed = time.perf_counter() - start
            logger.info(
                "%s executed in %.6f seconds",
                function.__name__,
                elapsed,
            )

    return wrapper


@measure_time
def expensive_calculation(limit: int) -> int:
    if limit < 0:
        raise ValueError("Limit cannot be negative")

    return sum(range(limit))


print("\n5. EXECUTION TIME")
print(expensive_calculation(100_000))


# ============================================================
# 6. MEMOIZATION DECORATOR
# ============================================================

def memoize(
    function: Callable[P, R],
) -> Callable[P, R]:
    """
    Cache results for hashable arguments.

    The cache is bounded to prevent unlimited memory growth.
    """

    cache: dict[Any, R] = {}
    max_entries = 256

    @functools.wraps(function)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        key = (args, tuple(sorted(kwargs.items())))

        try:
            hash(key)
        except TypeError as exc:
            raise TypeError(
                "Memoization requires hashable arguments"
            ) from exc

        if key in cache:
            return cache[key]

        result = function(*args, **kwargs)

        if len(cache) >= max_entries:
            cache.pop(next(iter(cache)))

        cache[key] = result
        return result

    wrapper.cache = cache  # type: ignore[attr-defined]
    wrapper.cache_clear = cache.clear  # type: ignore[attr-defined]

    return wrapper


@memoize
def fibonacci(number: int) -> int:
    if number < 0:
        raise ValueError("Number must be non-negative")

    if number > 1000:
        raise ValueError("Number exceeds the supported limit")

    if number < 2:
        return number

    return fibonacci(number - 1) + fibonacci(number - 2)


print("\n6. MEMOIZATION")
print("Fibonacci(35):", fibonacci(35))
print("Cached entries:", len(fibonacci.cache))


# ============================================================
# 7. RETRY DECORATOR
# ============================================================

def retry(
    attempts: int = 3,
    delay: float = 0.2,
    exceptions: tuple[type[Exception], ...] = (ConnectionError,),
) -> Callable[
    [Callable[P, R]],
    Callable[P, R],
]:
    """Retry selected failures with exponential backoff."""

    if not isinstance(attempts, int) or isinstance(attempts, bool):
        raise TypeError("attempts must be an integer")

    if attempts < 1 or attempts > 10:
        raise ValueError("attempts must be between 1 and 10")

    if delay < 0 or delay > 30:
        raise ValueError("delay must be between 0 and 30")

    if not exceptions or not all(
        isinstance(exc, type) and issubclass(exc, Exception)
        for exc in exceptions
    ):
        raise TypeError("exceptions must contain Exception classes")

    def decorator(function: Callable[P, R]) -> Callable[P, R]:

        @functools.wraps(function)
        def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
            for attempt in range(attempts):
                try:
                    return function(*args, **kwargs)
                except exceptions:
                    if attempt == attempts - 1:
                        raise

                    wait = min(delay * (2 ** attempt), 10)
                    logger.warning(
                        "Retrying %s after %.2f seconds",
                        function.__name__,
                        wait,
                    )
                    time.sleep(wait)

            raise RuntimeError("Unreachable retry state")

        return wrapper

    return decorator


connection_attempts = 0


@retry(attempts=3, delay=0.1)
def connect_to_service() -> str:
    global connection_attempts
    connection_attempts += 1

    if connection_attempts < 3:
        raise ConnectionError("Temporary connection failure")

    return "Connected"


print("\n7. RETRY POLICY")
print(connect_to_service())


# ============================================================
# 8. INPUT VALIDATION DECORATOR
# ============================================================

def validate_positive(
    function: Callable[P, R],
) -> Callable[P, R]:

    @functools.wraps(function)
    def wrapper(value: float, *args: Any, **kwargs: Any) -> R:
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            raise TypeError("Value must be numeric")

        if value <= 0:
            raise ValueError("Value must be positive")

        return function(value, *args, **kwargs)

    return wrapper


@validate_positive
def calculate_percentage(value: float) -> float:
    return value * 0.01


print("\n8. VALIDATION")
print(calculate_percentage(500))


# ============================================================
# 9. AUTHORIZATION DECORATOR
# ============================================================

@dataclass(frozen=True)
class User:
    username: str
    roles: frozenset[str]


def requires_role(
    required_role: str,
) -> Callable[
    [Callable[P, R]],
    Callable[..., R],
]:
    """Check the user supplied through the user keyword argument."""

    if not required_role.strip():
        raise ValueError("Role cannot be empty")

    def decorator(function: Callable[P, R]):

        @functools.wraps(function)
        def wrapper(
            *args: P.args,
            user: User | None = None,
            **kwargs: P.kwargs,
        ) -> R:
            if not isinstance(user, User):
                raise PermissionError("Authenticated user required")

            if required_role not in user.roles:
                raise PermissionError(
                    f"Role '{required_role}' is required"
                )

            return function(*args, **kwargs)

        return wrapper

    return decorator


@requires_role("administrator")
def delete_repository(repository_id: int) -> str:
    return f"Repository {repository_id} deleted"


admin = User(
    username="admin_user",
    roles=frozenset({"administrator", "developer"}),
)

print("\n9. AUTHORIZATION")
print(delete_repository(101, user=admin))


# ============================================================
# 10. DECORATOR ORDER AND COMPOSITION
# ============================================================

def uppercase(
    function: Callable[P, str],
) -> Callable[P, str]:

    @functools.wraps(function)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> str:
        return function(*args, **kwargs).upper()

    return wrapper


def add_prefix(
    function: Callable[P, str],
) -> Callable[P, str]:

    @functools.wraps(function)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> str:
        return "RESULT: " + function(*args, **kwargs)

    return wrapper


@add_prefix
@uppercase
def describe_status() -> str:
    return "operation completed"


print("\n10. DECORATOR COMPOSITION")
print(describe_status())


# ============================================================
# 11. ASYNCHRONOUS DECORATOR
# ============================================================

def async_execution_logger(function: Callable[P, Any]):

    if not inspect.iscoroutinefunction(function):
        raise TypeError("An asynchronous function is required")

    @functools.wraps(function)
    async def wrapper(*args: P.args, **kwargs: P.kwargs) -> Any:
        start = time.perf_counter()

        try:
            result = await function(*args, **kwargs)
            return result
        finally:
            elapsed = time.perf_counter() - start
            logger.info(
                "Async function %s completed in %.6f seconds",
                function.__name__,
                elapsed,
            )

    return wrapper


@async_execution_logger
async def fetch_repository(repository_id: int) -> dict[str, Any]:
    if repository_id <= 0:
        raise ValueError("Repository ID must be positive")

    await asyncio.sleep(0.05)

    return {
        "repository_id": repository_id,
        "status": "available",
    }


# ============================================================
# 12. DECORATOR THAT VALIDATES FUNCTION CONTRACTS
# ============================================================

def enforce_return_type(expected_type: type):

    def decorator(function: Callable[P, Any]):

        @functools.wraps(function)
        def wrapper(*args: P.args, **kwargs: P.kwargs) -> Any:
            result = function(*args, **kwargs)

            if not isinstance(result, expected_type):
                raise TypeError(
                    f"{function.__name__} must return "
                    f"{expected_type.__name__}"
                )

            return result

        return wrapper

    return decorator


@enforce_return_type(dict)
def repository_information() -> dict[str, str]:
    return {
        "name": "governance-engine",
        "status": "active",
    }


# ============================================================
# 13. SAFE DECORATOR APPLICATION
# ============================================================

def apply_decorator(
    function: Callable[..., Any],
    decorator: Callable[[Callable[..., Any]], Callable[..., Any]],
) -> Callable[..., Any]:
    """Apply a decorator dynamically after validating inputs."""

    if not callable(function) or not callable(decorator):
        raise TypeError("Both arguments must be callable")

    decorated = decorator(function)

    if not callable(decorated):
        raise TypeError("Decorator must return a callable")

    return decorated


# ============================================================
# 14. TESTING AND EDGE CASES
# ============================================================

def run_tests() -> None:
    assert greet("Developer") == "Hello, Developer"
    assert calculate_total(10, 3) == 30
    assert len(generate_reference()) == 3
    assert multiply(2, 3) == 6
    assert fibonacci(10) == 55
    assert calculate_percentage(100) == 1
    assert describe_status() == "RESULT: OPERATION COMPLETED"
    assert repository_information()["status"] == "active"

    try:
        calculate_total(-1, 5)
        raise AssertionError("Negative price should fail")
    except ValueError:
        pass

    try:
        calculate_percentage(0)
        raise AssertionError("Zero must fail")
    except ValueError:
        pass

    try:
        delete_repository(
            10,
            user=User("developer", frozenset({"developer"})),
        )
        raise AssertionError("Unauthorized access should fail")
    except PermissionError:
        pass

    try:
        repeat(0)
        raise AssertionError("Invalid repeat count should fail")
    except ValueError:
        pass

    print("\nAll synchronous tests passed.")


async def run_async_tests() -> None:
    result = await fetch_repository(101)

    assert result["repository_id"] == 101
    assert result["status"] == "available"

    print("All asynchronous tests passed.")


async def main() -> None:
    run_tests()
    await run_async_tests()

    print("\nAll decorator demonstrations completed.")


if __name__ == "__main__":
    asyncio.run(main())
