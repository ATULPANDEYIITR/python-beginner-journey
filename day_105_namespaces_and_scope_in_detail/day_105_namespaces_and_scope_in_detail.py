#!/usr/bin/env python3
"""
Namespaces and Scope in Detail
Python 3 implementation of a namespace-aware lexical scope manager.

Features:
- Multiple independent namespaces.
- Nested lexical scopes.
- Variable declaration and shadowing.
- Lexical variable lookup.
- Assignment to the nearest existing declaration.
- Namespace-qualified lookup.
- Visible-variable inspection.
- Input validation and error handling.
"""

from __future__ import annotations

import re
import sys
from dataclasses import dataclass, field
from typing import Optional


IDENTIFIER = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


class ScopeError(Exception):
    """Raised when a scope operation is invalid."""


@dataclass
class Scope:
    scope_id: int
    parent: Optional["Scope"] = None
    variables: dict[str, str] = field(default_factory=dict)

    def resolve(self, name: str) -> Optional["Scope"]:
        """Find the nearest scope containing a variable."""
        current = self

        while current is not None:
            if name in current.variables:
                return current
            current = current.parent

        return None


class Namespace:
    """An independent namespace with its own lexical scope hierarchy."""

    def __init__(self, name: str, root_id: int):
        self.name = name
        self.root = Scope(root_id)
        self.current = self.root

    def enter(self, scope_id: int) -> None:
        self.current = Scope(scope_id, self.current)

    def exit(self) -> None:
        if self.current.parent is None:
            raise ScopeError("Cannot exit the root scope.")
        self.current = self.current.parent

    def declare(self, name: str, value: str) -> None:
        if name in self.current.variables:
            raise ScopeError(
                f"Variable '{name}' already declared in this scope."
            )

        self.current.variables[name] = value

    def assign(self, name: str, value: str) -> None:
        target = self.current.resolve(name)

        if target is None:
            raise ScopeError(f"Variable '{name}' is not declared.")

        target.variables[name] = value

    def lookup(self, name: str) -> str:
        target = self.current.resolve(name)

        if target is None:
            raise ScopeError(f"Variable '{name}' not found.")

        return target.variables[name]

    def visible_variables(self) -> dict[str, str]:
        """Return the nearest visible declaration of every variable."""
        result = {}
        current = self.current

        while current is not None:
            for name, value in current.variables.items():
                result.setdefault(name, value)
            current = current.parent

        return dict(sorted(result.items()))


class ScopeManager:
    """Manages namespaces and scope resolution."""

    def __init__(self):
        self.namespaces: dict[str, Namespace] = {}
        self.active_namespace: Optional[str] = None
        self.next_scope_id = 1

    @staticmethod
    def validate_identifier(name: str) -> None:
        if not IDENTIFIER.fullmatch(name):
            raise ScopeError(f"Invalid identifier: '{name}'.")

    def create_namespace(self, name: str) -> None:
        self.validate_identifier(name)

        if name not in self.namespaces:
            self.namespaces[name] = Namespace(
                name, self.next_scope_id
            )
            self.next_scope_id += 1

        self.active_namespace = name

    def active(self) -> Namespace:
        if self.active_namespace is None:
            raise ScopeError("Create or select a namespace first.")

        return self.namespaces[self.active_namespace]

    def enter_scope(self) -> None:
        namespace = self.active()
        namespace.enter(self.next_scope_id)
        self.next_scope_id += 1

    def exit_scope(self) -> None:
        self.active().exit()

    def declare(self, name: str, value: str) -> None:
        self.validate_identifier(name)
        self.active().declare(name, value)

    def assign(self, name: str, value: str) -> None:
        self.validate_identifier(name)
        self.active().assign(name, value)

    def lookup(self, reference: str) -> str:
        if "::" in reference:
            parts = reference.split("::")

            if len(parts) != 2:
                raise ScopeError("Invalid qualified variable reference.")

            namespace_name, variable_name = parts
            self.validate_identifier(namespace_name)
            self.validate_identifier(variable_name)

            namespace = self.namespaces.get(namespace_name)

            if namespace is None:
                raise ScopeError(
                    f"Namespace '{namespace_name}' does not exist."
                )

            target = namespace.root.resolve(variable_name)

            if target is None:
                raise ScopeError(
                    f"Variable '{reference}' not found."
                )

            return target.variables[variable_name]

        self.validate_identifier(reference)
        return self.active().lookup(reference)

    def show(self) -> None:
        namespace = self.active()
        print(
            f"Namespace: {namespace.name} | "
            f"Scope ID: {namespace.current.scope_id}"
        )

        variables = namespace.visible_variables()

        if not variables:
            print("(No visible variables)")
            return

        for name, value in variables.items():
            print(f"{name} = {value}")

    def execute(self, line: str) -> bool:
        parts = line.split()

        if not parts:
            return True

        command = parts[0].lower()

        try:
            if command == "namespace":
                if len(parts) != 2:
                    raise ScopeError("Usage: namespace NAME")

                self.create_namespace(parts[1])
                print(f"Active namespace: {parts[1]}")

            elif command == "enter":
                if len(parts) != 1:
                    raise ScopeError("Usage: enter")

                self.enter_scope()
                print(f"Entered scope {self.active().current.scope_id}")

            elif command == "exit":
                if len(parts) != 1:
                    raise ScopeError("Usage: exit")

                self.exit_scope()
                print(f"Returned to scope {self.active().current.scope_id}")

            elif command == "let":
                if len(parts) != 3:
                    raise ScopeError("Usage: let NAME VALUE")

                self.declare(parts[1], parts[2])
                print(f"Declared {parts[1]}")

            elif command == "set":
                if len(parts) != 3:
                    raise ScopeError("Usage: set NAME VALUE")

                self.assign(parts[1], parts[2])
                print(f"Updated {parts[1]}")

            elif command == "get":
                if len(parts) != 2:
                    raise ScopeError("Usage: get NAME or NAMESPACE::NAME")

                print(self.lookup(parts[1]))

            elif command == "show":
                if len(parts) != 1:
                    raise ScopeError("Usage: show")

                self.show()

            elif command == "help":
                print(
                    "Commands:\n"
                    "  namespace NAME\n"
                    "  enter\n"
                    "  exit\n"
                    "  let NAME VALUE\n"
                    "  set NAME VALUE\n"
                    "  get NAME\n"
                    "  get NAMESPACE::NAME\n"
                    "  show\n"
                    "  help\n"
                    "  quit"
                )

            elif command in {"quit", "exit!"}:
                return False

            else:
                raise ScopeError(f"Unknown command: {command}")

        except ScopeError as error:
            print(f"Error: {error}", file=sys.stderr)

        return True


def run_demo() -> None:
    """Demonstrate namespace isolation, lexical scope and shadowing."""
    manager = ScopeManager()

    manager.create_namespace("global")
    manager.declare("language", "Python")
    manager.declare("version", "3")

    manager.enter_scope()
    manager.declare("language", "JavaScript")

    assert manager.lookup("language") == "JavaScript"
    assert manager.lookup("version") == "3"

    manager.enter_scope()
    manager.declare("language", "C++")

    assert manager.lookup("language") == "C++"

    manager.exit_scope()
    assert manager.lookup("language") == "JavaScript"

    manager.exit_scope()
    assert manager.lookup("language") == "Python"

    manager.create_namespace("database")
    manager.declare("language", "SQL")

    assert manager.lookup("language") == "SQL"
    assert manager.lookup("global::language") == "Python"

    print("All demonstration assertions passed.")


def main() -> None:
    manager = ScopeManager()

    print("Namespace and Lexical Scope Manager")
    print("Type 'help' for available commands.")
    print("Type 'quit' to terminate.")

    while True:
        try:
            line = input("> ")
        except EOFError:
            break
        except KeyboardInterrupt:
            print()
            break

        if not manager.execute(line):
            break


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "--demo":
        run_demo()
    elif len(sys.argv) == 1:
        main()
    else:
        print("Usage: python namespaces_scope.py [--demo]", file=sys.stderr)
        sys.exit(2)
