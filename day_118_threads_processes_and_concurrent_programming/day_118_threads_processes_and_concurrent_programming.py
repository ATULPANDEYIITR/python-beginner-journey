#!/usr/bin/env python3
"""Day 118: Threads, processes, and concurrent programming.

Run: python day_118_threads_processes_and_concurrent_programming.py

ThreadPoolExecutor is useful for I/O-bound work. ProcessPoolExecutor can use
multiple CPU processes for CPU-bound Python work. Module-level worker
functions and the main guard make the process example safe on Windows.
"""

from __future__ import annotations

from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor, as_completed
from threading import Lock
import time


print_lock = Lock()


def simulated_io_task(task_id: int) -> str:
    """Pretend to wait for an external service without using a real service."""
    time.sleep(0.02)
    with print_lock:
        print(f"Thread task {task_id} handled by {__import__('threading').current_thread().name}")
    return f"io-result-{task_id}"


def sum_squares(limit: int) -> int:
    """CPU work function defined at module level for process pickling."""
    return sum(number * number for number in range(1, limit + 1))


def run_thread_tasks() -> list[str]:
    with ThreadPoolExecutor(max_workers=3, thread_name_prefix="io-worker") as executor:
        futures = [executor.submit(simulated_io_task, task_id) for task_id in range(1, 5)]
        return [future.result() for future in as_completed(futures)]


def run_process_tasks() -> list[int]:
    limits = [10_000, 12_000, 14_000]
    with ProcessPoolExecutor(max_workers=2) as executor:
        return list(executor.map(sum_squares, limits))


def main() -> None:
    print("THREAD-BASED I/O TASKS")
    io_results = run_thread_tasks()
    print("Completed", len(io_results), "thread tasks")

    print("\nPROCESS-BASED CPU TASKS")
    cpu_results = run_process_tasks()
    print("Sum of squares:", cpu_results)

    expected = [
        sum_squares(10_000),
        sum_squares(12_000),
        sum_squares(14_000),
    ]
    assert cpu_results == expected
    print("All Day 118 concurrency checks passed.")


if __name__ == "__main__":
    main()
