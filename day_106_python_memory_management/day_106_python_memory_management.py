#!/usr/bin/env python3
"""
Python Memory Management Simulator

Demonstrates:
- Heap object allocation
- Object references and roots
- Reference graph management
- Mark-and-sweep garbage collection
- Memory usage statistics
- Unreachable object detection

Compatible with Python 3.10+.
"""

from __future__ import annotations

import argparse
import sys
from dataclasses import dataclass, field
from typing import Dict, Set


@dataclass
class HeapObject:
    object_id: str
    size: int
    references: Set[str] = field(default_factory=set)


class MemoryManager:
    def __init__(self, max_objects: int = 100_000,
                 max_memory: int = 1_000_000_000):
        if max_objects <= 0 or max_memory <= 0:
            raise ValueError("Memory limits must be positive.")

        self.heap: Dict[str, HeapObject] = {}
        self.roots: Set[str] = set()
        self.max_objects = max_objects
        self.max_memory = max_memory
        self.allocated_bytes = 0
        self.total_allocations = 0
        self.total_collections = 0

    @staticmethod
    def validate_id(object_id: str) -> None:
        if not object_id or len(object_id) > 128:
            raise ValueError("Invalid object identifier.")
        if not object_id.replace("_", "").replace("-", "").isalnum():
            raise ValueError("Object identifiers must be alphanumeric.")

    def allocate(self, object_id: str, size: int) -> None:
        self.validate_id(object_id)

        if object_id in self.heap:
            raise ValueError(f"Object already exists: {object_id}")

        if size <= 0 or size > self.max_memory:
            raise ValueError("Invalid allocation size.")

        if len(self.heap) >= self.max_objects:
            raise MemoryError("Maximum object count exceeded.")

        if self.allocated_bytes + size > self.max_memory:
            raise MemoryError("Heap memory limit exceeded.")

        self.heap[object_id] = HeapObject(object_id, size)
        self.allocated_bytes += size
        self.total_allocations += 1

        print(f"Allocated {object_id}: {size} bytes")

    def add_root(self, object_id: str) -> None:
        self._require_object(object_id)
        self.roots.add(object_id)
        print(f"Root registered: {object_id}")

    def remove_root(self, object_id: str) -> None:
        if object_id not in self.roots:
            raise ValueError("Object is not a registered root.")

        self.roots.remove(object_id)
        print(f"Root removed: {object_id}")

    def link(self, source: str, target: str) -> None:
        self._require_object(source)
        self._require_object(target)

        self.heap[source].references.add(target)
        print(f"Reference created: {source} -> {target}")

    def unlink(self, source: str, target: str) -> None:
        self._require_object(source)

        if target not in self.heap[source].references:
            raise ValueError("Reference does not exist.")

        self.heap[source].references.remove(target)
        print(f"Reference removed: {source} -> {target}")

    def _require_object(self, object_id: str) -> None:
        self.validate_id(object_id)
        if object_id not in self.heap:
            raise ValueError(f"Unknown object: {object_id}")

    def collect(self) -> list[str]:
        """
        Mark-and-sweep garbage collection.

        Mark: Traverse all objects reachable from roots.
        Sweep: Delete every unmarked object.
        """
        reachable: Set[str] = set()
        stack = list(self.roots)

        while stack:
            current = stack.pop()

            if current in reachable:
                continue

            reachable.add(current)
            stack.extend(self.heap[current].references - reachable)

        garbage = [
            object_id
            for object_id in self.heap
            if object_id not in reachable
        ]

        reclaimed = 0

        for object_id in garbage:
            obj = self.heap.pop(object_id)
            reclaimed += obj.size

        self.allocated_bytes -= reclaimed
        self.total_collections += 1

        print(
            f"GC completed: {len(garbage)} objects removed, "
            f"{reclaimed} bytes reclaimed."
        )

        if garbage:
            print("Collected:", ", ".join(garbage))

        return garbage

    def stats(self) -> None:
        print("\n--- Memory Statistics ---")
        print(f"Heap objects:       {len(self.heap)}")
        print(f"Root references:    {len(self.roots)}")
        print(f"Allocated memory:   {self.allocated_bytes} bytes")
        print(f"Total allocations:  {self.total_allocations}")
        print(f"GC executions:      {self.total_collections}")
        print(f"Maximum objects:    {self.max_objects}")
        print(f"Maximum memory:     {self.max_memory} bytes")
        print("-------------------------\n")


def run_command(manager: MemoryManager, parts: list[str]) -> bool:
    if not parts:
        return True

    command = parts[0].upper()

    try:
        if command == "ALLOC" and len(parts) == 3:
            manager.allocate(parts[1], int(parts[2]))

        elif command == "ROOT" and len(parts) == 2:
            manager.add_root(parts[1])

        elif command == "UNROOT" and len(parts) == 2:
            manager.remove_root(parts[1])

        elif command == "LINK" and len(parts) == 3:
            manager.link(parts[1], parts[2])

        elif command == "UNLINK" and len(parts) == 3:
            manager.unlink(parts[1], parts[2])

        elif command == "GC" and len(parts) == 1:
            manager.collect()

        elif command == "STATS" and len(parts) == 1:
            manager.stats()

        elif command == "QUIT" and len(parts) == 1:
            return False

        else:
            print("Invalid command or arguments.")

    except (ValueError, MemoryError) as error:
        print(f"Error: {error}")

    return True


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Memory Management Simulator"
    )
    parser.add_argument("--max-objects", type=int, default=100_000)
    parser.add_argument("--max-memory", type=int, default=1_000_000_000)
    args = parser.parse_args()

    try:
        manager = MemoryManager(args.max_objects, args.max_memory)
    except ValueError as error:
        parser.error(str(error))

    print("Python Memory Management Simulator")
    print("Commands: ALLOC, ROOT, UNROOT, LINK, UNLINK, GC, STATS, QUIT")
    print("Example: ALLOC A 100")

    while True:
        try:
            line = input("memory> ").strip()

            if not line:
                continue

            if not run_command(manager, line.split()):
                break

        except EOFError:
            break
        except KeyboardInterrupt:
            print("\nExiting.")
            break

    print("Memory manager terminated.")


if __name__ == "__main__":
    main()
