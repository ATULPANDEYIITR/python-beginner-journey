#!/usr/bin/env python3
"""Day 119: Asynchronous Python with asyncio.

Requires Python 3.11+.
Run: python day_119_asynchronous_python_with_asyncio.py

The example demonstrates async/await, TaskGroup, a concurrency limit,
timeouts, and cancellation-friendly asynchronous I/O.
"""

from __future__ import annotations

import asyncio


async def fetch_item(item_id: int, semaphore: asyncio.Semaphore) -> dict[str, object]:
    """Simulate an I/O request without opening a network connection."""
    async with semaphore:
        await asyncio.sleep(0.02)
        return {
            "id": item_id,
            "name": f"item-{item_id}",
            "source": "local asynchronous fixture",
        }


async def fetch_batch(item_ids: list[int]) -> list[dict[str, object]]:
    # A semaphore limits how many operations are active at the same time.
    semaphore = asyncio.Semaphore(2)

    # TaskGroup waits for all child tasks. If one child fails, it cancels
    # remaining tasks and reports the failure as an ExceptionGroup.
    async with asyncio.TaskGroup() as group:
        tasks = [
            group.create_task(fetch_item(item_id, semaphore))
            for item_id in item_ids
        ]

    return [task.result() for task in tasks]


async def slow_operation() -> str:
    await asyncio.sleep(0.2)
    return "finished"


async def main_async() -> None:
    print("CONCURRENT ASYNC REQUESTS")
    items = await fetch_batch([1, 2, 3, 4, 5])
    for item in items:
        print(item)

    assert [item["id"] for item in items] == [1, 2, 3, 4, 5]

    print("\nTIMEOUT HANDLING")
    try:
        await asyncio.wait_for(slow_operation(), timeout=0.02)
    except TimeoutError:
        print("Slow operation timed out and was cancelled.")

    # asyncio.gather is another common way to await several operations.
    names = await asyncio.gather(
        asyncio.sleep(0, result="alpha"),
        asyncio.sleep(0, result="beta"),
    )
    assert names == ["alpha", "beta"]
    print("Gathered results:", names)
    print("All Day 119 asyncio checks passed.")


def main() -> None:
    asyncio.run(main_async())


if __name__ == "__main__":
    main()
