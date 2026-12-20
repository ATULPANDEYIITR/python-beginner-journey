#!/usr/bin/env python3
"""Day 114: Python project structure.

Preview: python day_114_python_project_structure.py
Create:  python day_114_python_project_structure.py --create
Target:  python day_114_python_project_structure.py --create --target my_app

The default is a dry run. Creation refuses to overwrite a non-empty directory.
The generated starter project separates application code, tests, docs, and
database migrations.
"""

from __future__ import annotations

import argparse
from pathlib import Path


FILES: dict[str, str] = {
    "src/sample_app/__init__.py": '"""Sample application package."""\n',
    "src/sample_app/main.py": (
        '"""Application entry point."""\n\n'
        'def main() -> None:\n'
        '    print("Sample application is ready.")\n\n'
        'if __name__ == "__main__":\n'
        '    main()\n'
    ),
    "tests/test_main.py": (
        "from sample_app.main import main\n\n"
        "def test_main_exists() -> None:\n"
        "    assert callable(main)\n"
    ),
    "docs/architecture.md": (
        "# Architecture\n\n"
        "Keep domain rules in the application package. Keep tests outside "
        "production code. Store schema changes as ordered migrations.\n"
    ),
    "migrations/001_initial.sql": (
        "CREATE TABLE IF NOT EXISTS application_status (\n"
        "    status_id INTEGER PRIMARY KEY,\n"
        "    status_name TEXT NOT NULL UNIQUE\n"
        ");\n"
    ),
    "pyproject.toml": (
        "[build-system]\n"
        'requires = ["setuptools>=68"]\n'
        'build-backend = "setuptools.build_meta"\n\n'
        "[project]\n"
        'name = "sample-app"\n'
        'version = "0.1.0"\n'
        'description = "A structured Python learning project"\n'
        'requires-python = ">=3.10"\n\n'
        "[tool.pytest.ini_options]\n"
        'testpaths = ["tests"]\n'
    ),
    ".gitignore": "__pycache__/\n.venv/\n.pytest_cache/\n*.py[cod]\n",
    "README.md": (
        "# Sample application\n\n"
        "Install in a virtual environment and run the entry point from the "
        "project root. See docs/ for design notes and migrations/ for schema "
        "history.\n"
    ),
}


def build_project(target: Path, create: bool) -> list[Path]:
    """Validate the target, then preview or create every required file."""
    target = target.resolve()

    if target.exists() and any(target.iterdir()):
        raise FileExistsError(
            f"Refusing to overwrite a non-empty directory: {target}"
        )

    planned_paths = [target / relative for relative in FILES]
    if not create:
        print("DRY RUN: no files were created.")
        for path in planned_paths:
            print("  ", path.relative_to(target))
        return planned_paths

    target.mkdir(parents=True, exist_ok=True)
    for relative_path, content in FILES.items():
        destination = target / relative_path
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(content, encoding="utf-8", newline="\n")

    return planned_paths


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--create", action="store_true", help="create the project")
    parser.add_argument("--target", type=Path, default=Path("sample_project"))
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    try:
        paths = build_project(args.target, args.create)
    except (OSError, FileExistsError) as error:
        raise SystemExit(f"Project creation failed: {error}") from error

    if args.create:
        print(f"Created {len(paths)} files under {args.target.resolve()}")
    else:
        print(f"{len(paths)} files would be created under {args.target.resolve()}")


if __name__ == "__main__":
    main()
