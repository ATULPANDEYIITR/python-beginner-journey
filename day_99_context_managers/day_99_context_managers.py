from __future__ import annotations

import logging
import tempfile
import threading
import time
from contextlib import contextmanager, ExitStack, closing, suppress
from dataclasses import dataclass, field
from enum import Enum
from pathlib import Path
from typing import Any, Iterator, Callable


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)
logger = logging.getLogger("context_managers")


# ============================================================
# 1. RESOURCE LIFECYCLE AND DOMAIN MODEL
# ============================================================

class ResourceState(Enum):
    NEW = "new"
    OPEN = "open"
    CLOSED = "closed"


class ResourceError(RuntimeError):
    pass


@dataclass
class ManagedResource:
    name: str
    state: ResourceState = ResourceState.NEW
    operations: list[str] = field(default_factory=list)

    def open(self) -> None:
        if self.state != ResourceState.NEW:
            raise ResourceError(f"{self.name} cannot be opened from {self.state.value}")
        self.state = ResourceState.OPEN
        self.operations.append("open")
        logger.info("%s opened", self.name)

    def execute(self, operation: str) -> str:
        if self.state != ResourceState.OPEN:
            raise ResourceError(f"{self.name} is not open")
        if not operation.strip():
            raise ValueError("Operation cannot be empty")
        self.operations.append(operation)
        return f"{self.name}: executed {operation}"

    def close(self) -> None:
        if self.state == ResourceState.CLOSED:
            return
        self.state = ResourceState.CLOSED
        self.operations.append("close")
        logger.info("%s closed", self.name)


# ============================================================
# 2. BASIC CLASS-BASED CONTEXT MANAGER
# ============================================================

class DatabaseSession:
    def __init__(self, database_name: str):
        if not database_name.strip():
            raise ValueError("Database name is required")
        self.database_name = database_name
        self.connected = False
        self.committed = False
        self.rolled_back = False
        self.queries: list[str] = []

    def __enter__(self) -> DatabaseSession:
        if self.connected:
            raise ResourceError("Session is already connected")
        self.connected = True
        logger.info("Connected to %s", self.database_name)
        return self

    def execute(self, query: str) -> None:
        if not self.connected:
            raise ResourceError("Database connection is unavailable")
        if not query.strip():
            raise ValueError("Query cannot be empty")
        self.queries.append(query)
        logger.info("Executed: %s", query)

    def __exit__(self, exc_type, exc_value, traceback) -> bool:
        try:
            if exc_type is None:
                self.committed = True
                logger.info("Transaction committed")
            else:
                self.rolled_back = True
                logger.error("Transaction rolled back: %s", exc_value)
        finally:
            self.connected = False
            logger.info("Disconnected from %s", self.database_name)

        # Never suppress application exceptions.
        return False


# ============================================================
# 3. FUNCTION-BASED CONTEXT MANAGER
# ============================================================

@contextmanager
def managed_resource(name: str) -> Iterator[ManagedResource]:
    resource = ManagedResource(name)
    resource.open()

    try:
        yield resource
    except Exception:
        logger.exception("Failure inside resource scope")
        raise
    finally:
        resource.close()


# ============================================================
# 4. FILE HANDLING AND AUTOMATIC CLEANUP
# ============================================================

@contextmanager
def temporary_report(content: str) -> Iterator[Path]:
    temporary_path: Path | None = None

    try:
        with tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            suffix=".report",
            delete=False
        ) as file:
            temporary_path = Path(file.name)
            file.write(content)
            file.flush()

        yield temporary_path

    finally:
        if temporary_path is not None:
            temporary_path.unlink(missing_ok=True)
            logger.info("Temporary report removed")


# ============================================================
# 5. REUSABLE TRANSACTION CONTEXT
# ============================================================

class Transaction:
    def __init__(self, store: dict[str, Any]):
        self.store = store
        self.original: dict[str, Any] = {}
        self.active = False
        self.committed = False

    def __enter__(self) -> Transaction:
        if self.active:
            raise ResourceError("Transaction is already active")

        self.original = self.store.copy()
        self.active = True
        return self

    def set(self, key: str, value: Any) -> None:
        if not self.active:
            raise ResourceError("Transaction is inactive")
        if not key:
            raise ValueError("Key cannot be empty")
        self.store[key] = value

    def delete(self, key: str) -> None:
        if not self.active:
            raise ResourceError("Transaction is inactive")
        self.store.pop(key, None)

    def __exit__(self, exc_type, exc_value, traceback) -> bool:
        if not self.active:
            return False

        try:
            if exc_type is None:
                self.committed = True
            else:
                self.store.clear()
                self.store.update(self.original)
        finally:
            self.active = False

        return False


# ============================================================
# 6. NESTED CONTEXT MANAGERS
# ============================================================

@contextmanager
def audit_scope(actor: str) -> Iterator[list[str]]:
    if not actor.strip():
        raise ValueError("Actor is required")

    events = [f"START:{actor}"]

    try:
        yield events
    except Exception as error:
        events.append(f"FAILED:{type(error).__name__}")
        raise
    finally:
        events.append("END")
        logger.info("Audit events: %s", events)


# ============================================================
# 7. LOCK MANAGEMENT AND THREAD SAFETY
# ============================================================

class SafeCounter:
    def __init__(self):
        self._value = 0
        self._lock = threading.Lock()

    def increment(self) -> None:
        with self._lock:
            self._value += 1

    @property
    def value(self) -> int:
        with self._lock:
            return self._value


# ============================================================
# 8. CONTEXT MANAGER WITH VALIDATION
# ============================================================

class ExecutionPolicy:
    def __init__(self, timeout_seconds: float = 5.0):
        if timeout_seconds <= 0:
            raise ValueError("Timeout must be positive")

        self.timeout_seconds = timeout_seconds
        self.started_at: float | None = None

    def __enter__(self) -> ExecutionPolicy:
        self.started_at = time.monotonic()
        return self

    def check_timeout(self) -> None:
        if self.started_at is None:
            raise ResourceError("Execution policy is inactive")

        elapsed = time.monotonic() - self.started_at

        if elapsed > self.timeout_seconds:
            raise TimeoutError("Execution time limit exceeded")

    def __exit__(self, exc_type, exc_value, traceback) -> bool:
        if self.started_at is not None:
            elapsed = time.monotonic() - self.started_at
            logger.info("Execution duration: %.6f seconds", elapsed)

        self.started_at = None
        return False


# ============================================================
# 9. DYNAMIC RESOURCE MANAGEMENT WITH EXITSTACK
# ============================================================

def process_multiple_resources(names: list[str]) -> list[str]:
    if len(names) != len(set(names)):
        raise ValueError("Resource names must be unique")

    results = []

    with ExitStack() as stack:
        resources = [
            stack.enter_context(managed_resource(name))
            for name in names
        ]

        for resource in resources:
            results.append(resource.execute("health_check"))

    return results


# ============================================================
# 10. CUSTOM SUPPRESSION AND RESOURCE CLOSING
# ============================================================

class CloseableConnection:
    def __init__(self):
        self.closed = False

    def close(self) -> None:
        self.closed = True

    def read(self) -> str:
        if self.closed:
            raise ResourceError("Connection is closed")
        return "Connection data"


# ============================================================
# 11. TESTING AND EXECUTABLE EXAMPLES
# ============================================================

def test_database_commit() -> None:
    with DatabaseSession("development") as session:
        session.execute("SELECT 1")

    assert session.committed
    assert not session.rolled_back
    assert not session.connected


def test_database_rollback() -> None:
    session = DatabaseSession("development")

    try:
        with session:
            session.execute("UPDATE accounts SET balance = 100")
            raise ValueError("Simulated transaction failure")
    except ValueError:
        pass

    assert session.rolled_back
    assert not session.connected


def test_resource_cleanup() -> None:
    resource = None

    with managed_resource("cache") as resource:
        assert resource.state == ResourceState.OPEN
        resource.execute("read")

    assert resource is not None
    assert resource.state == ResourceState.CLOSED


def test_transaction_rollback() -> None:
    store = {"balance": 1000, "status": "active"}

    try:
        with Transaction(store) as transaction:
            transaction.set("balance", 500)
            transaction.set("status", "pending")
            raise RuntimeError("Payment processing failed")
    except RuntimeError:
        pass

    assert store == {"balance": 1000, "status": "active"}


def test_transaction_commit() -> None:
    store = {"balance": 1000}

    with Transaction(store) as transaction:
        transaction.set("balance", 850)

    assert store["balance"] == 850


def test_temporary_file() -> None:
    temporary_path = None

    with temporary_report("Execution completed") as path:
        temporary_path = path
        assert path.exists()
        assert path.read_text(encoding="utf-8") == "Execution completed"

    assert temporary_path is not None
    assert not temporary_path.exists()


def test_thread_safety() -> None:
    counter = SafeCounter()

    workers = [
        threading.Thread(target=lambda: [counter.increment() for _ in range(1000)])
        for _ in range(5)
    ]

    for worker in workers:
        worker.start()

    for worker in workers:
        worker.join()

    assert counter.value == 5000


def test_suppression() -> None:
    with suppress(FileNotFoundError):
        Path("file_that_does_not_exist_12345.txt").unlink()


def test_closeable_resource() -> None:
    connection = CloseableConnection()

    with closing(connection):
        assert connection.read() == "Connection data"

    assert connection.closed


def test_nested_audit() -> None:
    with audit_scope("administrator") as events:
        with managed_resource("audit_database") as resource:
            resource.execute("insert_audit_record")

    assert events == [
        "START:administrator",
        "END"
    ]


def test_dynamic_resources() -> None:
    results = process_multiple_resources(["database", "cache", "storage"])
    assert len(results) == 3


def test_execution_policy() -> None:
    with ExecutionPolicy(timeout_seconds=2) as policy:
        policy.check_timeout()


def main() -> None:
    tests: list[Callable[[], None]] = [
        test_database_commit,
        test_database_rollback,
        test_resource_cleanup,
        test_transaction_rollback,
        test_transaction_commit,
        test_temporary_file,
        test_thread_safety,
        test_suppression,
        test_closeable_resource,
        test_nested_audit,
        test_dynamic_resources,
        test_execution_policy,
    ]

    passed = 0

    for test in tests:
        try:
            test()
            passed += 1
            print(f"PASS: {test.__name__}")
        except Exception as error:
            logger.exception("FAIL: %s", test.__name__)
            raise RuntimeError(f"Test failed: {test.__name__}") from error

    print(f"\nCompleted: {passed}/{len(tests)} tests passed")

    # Demonstrate a managed database transaction.
    with DatabaseSession("production_simulation") as database:
        database.execute("SELECT repository_status")
        database.execute("SELECT active_resources")

    print("All context manager demonstrations completed.")


if __name__ == "__main__":
    main()
