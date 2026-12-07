"""
Advanced Decorators
Python 3.10+

Demonstrates:
- Decorator functions and decorator factories
- functools.wraps and signature preservation
- Parameterized decorators
- Stacked decorators and execution order
- Synchronous and asynchronous retry
- Thread-safe bounded memoization
- Execution timing and auditing
- Argument and return-value validation
- Class decorators
- Descriptor-based method instrumentation
- Exception handling and automated tests
"""

from __future__ import annotations

import asyncio
import functools
import inspect
import logging
import threading
import time
from collections import OrderedDict
from dataclasses import dataclass
from typing import Any, Callable, TypeVar, ParamSpec

P = ParamSpec("P")
R = TypeVar("R")

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)
logger = logging.getLogger("advanced_decorators")


class DecoratorError(Exception):
    pass


class ValidationError(DecoratorError):
    pass


class RetryExhaustedError(DecoratorError):
    pass


@dataclass(frozen=True)
class ExecutionRecord:
    function: str
    duration_seconds: float
    successful: bool


EXECUTION_HISTORY: list[ExecutionRecord] = []
HISTORY_LOCK = threading.Lock()


def timed(func: Callable[P, R]) -> Callable[P, R]:
    """Measure execution time while preserving function metadata."""

    if inspect.iscoroutinefunction(func):

        @functools.wraps(func)
        async def async_wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
            started = time.perf_counter()
            successful = False

            try:
                result = await func(*args, **kwargs)
                successful = True
                return result
            finally:
                duration = time.perf_counter() - started
                record_execution(func, duration, successful)

        return async_wrapper

    @functools.wraps(func)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        started = time.perf_counter()
        successful = False

        try:
            result = func(*args, **kwargs)
            successful = True
            return result
        finally:
            duration = time.perf_counter() - started
            record_execution(func, duration, successful)

    return wrapper


def record_execution(
    func: Callable[..., Any],
    duration: float,
    successful: bool
) -> None:
    record = ExecutionRecord(
        function=func.__qualname__,
        duration_seconds=duration,
        successful=successful
    )

    with HISTORY_LOCK:
        EXECUTION_HISTORY.append(record)

    logger.info(
        "%s duration=%.6fs successful=%s",
        record.function,
        record.duration_seconds,
        record.successful
    )


def retry(
    attempts: int = 3,
    delay: float = 0.1,
    exceptions: tuple[type[Exception], ...] = (Exception,),
    backoff: float = 2.0
):
    """Retry a synchronous or asynchronous function."""

    if attempts < 1:
        raise ValueError("attempts must be at least 1")

    if delay < 0 or backoff < 1:
        raise ValueError("Invalid retry timing configuration")

    if not exceptions or any(
        not isinstance(exc, type) or not issubclass(exc, Exception)
        for exc in exceptions
    ):
        raise ValueError("exceptions must contain exception classes")

    def decorator(func: Callable[..., Any]):
        if inspect.iscoroutinefunction(func):

            @functools.wraps(func)
            async def async_wrapper(*args, **kwargs):
                current_delay = delay

                for attempt in range(1, attempts + 1):
                    try:
                        return await func(*args, **kwargs)
                    except exceptions:
                        if attempt == attempts:
                            logger.exception(
                                "Async retry exhausted: %s",
                                func.__qualname__
                            )
                            raise

                        logger.warning(
                            "Retry %d/%d: %s",
                            attempt,
                            attempts,
                            func.__qualname__
                        )

                        await asyncio.sleep(current_delay)
                        current_delay *= backoff

            return async_wrapper

        @functools.wraps(func)
        def wrapper(*args, **kwargs):
            current_delay = delay

            for attempt in range(1, attempts + 1):
                try:
                    return func(*args, **kwargs)
                except exceptions:
                    if attempt == attempts:
                        logger.exception(
                            "Retry exhausted: %s",
                            func.__qualname__
                        )
                        raise

                    logger.warning(
                        "Retry %d/%d: %s",
                        attempt,
                        attempts,
                        func.__qualname__
                    )

                    time.sleep(current_delay)
                    current_delay *= backoff

            raise RetryExhaustedError(func.__qualname__)

        return wrapper

    return decorator


def memoize(maxsize: int = 128):
    """Thread-safe bounded LRU cache for hashable arguments."""

    if maxsize < 1:
        raise ValueError("maxsize must be positive")

    def decorator(func: Callable[P, R]) -> Callable[P, R]:
        if inspect.iscoroutinefunction(func):
            raise TypeError(
                "Use an asynchronous cache implementation for async functions"
            )

        cache: OrderedDict[tuple, R] = OrderedDict()
        lock = threading.RLock()

        @functools.wraps(func)
        def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
            try:
                key = (args, tuple(sorted(kwargs.items())))
                hash(key)
            except TypeError as exc:
                raise TypeError(
                    "memoize requires hashable arguments"
                ) from exc

            with lock:
                if key in cache:
                    cache.move_to_end(key)
                    return cache[key]

            result = func(*args, **kwargs)

            with lock:
                # A concurrent caller may have calculated the same key.
                if key not in cache:
                    cache[key] = result

                    if len(cache) > maxsize:
                        cache.popitem(last=False)
                else:
                    result = cache[key]

            return result

        def cache_info() -> dict[str, int]:
            with lock:
                return {
                    "size": len(cache),
                    "maximum_size": maxsize
                }

        def cache_clear() -> None:
            with lock:
                cache.clear()

        wrapper.cache_info = cache_info
        wrapper.cache_clear = cache_clear

        return wrapper

    return decorator


def validate_arguments(**rules: Callable[[Any], bool]):
    """Validate selected arguments using the function signature."""

    def decorator(func: Callable[P, R]) -> Callable[P, R]:
        signature = inspect.signature(func)

        unknown = set(rules) - set(signature.parameters)
        if unknown:
            raise ValueError(
                f"Unknown validation parameters: {sorted(unknown)}"
            )

        @functools.wraps(func)
        def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
            bound = signature.bind(*args, **kwargs)
            bound.apply_defaults()

            for name, validator in rules.items():
                if not validator(bound.arguments[name]):
                    raise ValidationError(
                        f"Invalid argument: {name}"
                    )

            return func(*args, **kwargs)

        return wrapper

    return decorator


def validate_return(validator: Callable[[Any], bool]):
    """Validate the result returned by a function."""

    def decorator(func: Callable[P, R]) -> Callable[P, R]:
        if inspect.iscoroutinefunction(func):

            @functools.wraps(func)
            async def async_wrapper(*args: P.args, **kwargs: P.kwargs):
                result = await func(*args, **kwargs)

                if not validator(result):
                    raise ValidationError(
                        f"Invalid return value from {func.__qualname__}"
                    )

                return result

            return async_wrapper

        @functools.wraps(func)
        def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
            result = func(*args, **kwargs)

            if not validator(result):
                raise ValidationError(
                    f"Invalid return value from {func.__qualname__}"
                )

            return result

        return wrapper

    return decorator


def audit(event_name: str):
    """Record a business event around a function invocation."""

    if not event_name.strip():
        raise ValueError("event_name cannot be empty")

    def decorator(func: Callable[P, R]) -> Callable[P, R]:
        @functools.wraps(func)
        def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
            logger.info("AUDIT START event=%s", event_name)

            try:
                result = func(*args, **kwargs)
                logger.info("AUDIT SUCCESS event=%s", event_name)
                return result
            except Exception:
                logger.exception("AUDIT FAILURE event=%s", event_name)
                raise

        return wrapper

    return decorator


def singleton(cls):
    """Thread-safe class decorator implementing singleton construction."""

    instances: dict[type, Any] = {}
    lock = threading.RLock()

    @functools.wraps(cls)
    def get_instance(*args, **kwargs):
        with lock:
            if cls not in instances:
                instances[cls] = cls(*args, **kwargs)

            return instances[cls]

    return get_instance


class InstrumentedMethod:
    """Descriptor that instruments instance methods."""

    def __init__(self, func: Callable):
        self.func = func
        functools.update_wrapper(self, func)

    def __get__(self, instance, owner=None):
        if instance is None:
            return self

        bound_method = self.func.__get__(instance, owner)
        return timed(bound_method)


def instrument_methods(cls):
    """Class decorator that instruments callable methods."""

    for name, attribute in list(vars(cls).items()):
        if (
            callable(attribute)
            and not name.startswith("__")
            and not isinstance(attribute, (staticmethod, classmethod))
        ):
            setattr(cls, name, InstrumentedMethod(attribute))

    return cls


# ---------------------------------------------------------
# Business workflow
# ---------------------------------------------------------

@singleton
class RepositoryService:
    def __init__(self, repository_name: str):
        self.repository_name = repository_name
        self.operations = 0

    def increment(self):
        self.operations += 1


@instrument_methods
class DeploymentService:

    def __init__(self):
        self.deployments = []

    def deploy(self, application: str, version: str) -> str:
        if not application or not version:
            raise ValidationError("Application and version are required")

        deployment = {
            "application": application,
            "version": version,
            "status": "DEPLOYED"
        }

        self.deployments.append(deployment)
        return deployment["status"]


@audit("financial-calculation")
@timed
@validate_arguments(
    principal=lambda x: isinstance(x, (int, float)) and x >= 0,
    rate=lambda x: isinstance(x, (int, float)) and 0 <= x <= 1,
    years=lambda x: isinstance(x, int) and 1 <= x <= 50
)
@validate_return(lambda x: isinstance(x, float) and x >= 0)
def calculate_compound_interest(
    principal: float,
    rate: float,
    years: int
) -> float:
    return float(principal * (1 + rate) ** years)


@memoize(maxsize=64)
def fibonacci(number: int) -> int:
    if not isinstance(number, int) or number < 0:
        raise ValueError("number must be a non-negative integer")

    if number <= 1:
        return number

    return fibonacci(number - 1) + fibonacci(number - 2)


async def unreliable_remote_operation():
    """Demonstrate asynchronous retry."""

    @retry(attempts=3, delay=0.01)
    async def operation():
        return "REMOTE_OPERATION_SUCCESS"

    return await operation()


# ---------------------------------------------------------
# Tests
# ---------------------------------------------------------

def run_tests() -> None:
    assert calculate_compound_interest(1000, 0.05, 2) == 1102.5

    try:
        calculate_compound_interest(-100, 0.05, 2)
        raise AssertionError("Invalid principal was accepted")
    except ValidationError:
        pass

    assert fibonacci(10) == 55
    assert fibonacci(10) == 55
    assert fibonacci.cache_info()["size"] > 0

    service_a = RepositoryService("production")
    service_b = RepositoryService("testing")

    assert service_a is service_b

    deployment = DeploymentService()
    assert deployment.deploy("payment-api", "2.1.0") == "DEPLOYED"

    try:
        deployment.deploy("", "2.1.0")
        raise AssertionError("Invalid deployment was accepted")
    except ValidationError:
        pass

    @retry(attempts=2, delay=0)
    def failing_operation():
        raise RuntimeError("Simulated failure")

    try:
        failing_operation()
        raise AssertionError("Expected failure")
    except RuntimeError:
        pass

    @retry(attempts=2, delay=0)
    async def async_operation():
        return "ASYNC_SUCCESS"

    assert asyncio.run(async_operation()) == "ASYNC_SUCCESS"

    print("All tests passed.")
    print("Memoization:", fibonacci.cache_info())
    print("Execution records:", len(EXECUTION_HISTORY))


def main() -> None:
    print("Compound interest:", calculate_compound_interest(10000, 0.08, 5))
    print("Fibonacci:", fibonacci(15))

    deployment = DeploymentService()
    print(
        "Deployment:",
        deployment.deploy("inventory-service", "3.4.0")
    )

    print("Async result:", asyncio.run(unreliable_remote_operation()))

    run_tests()


if __name__ == "__main__":
    main()
