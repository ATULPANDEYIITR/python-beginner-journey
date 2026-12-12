#!/usr/bin/env python3
"""
Pattern Matching using Knuth-Morris-Pratt (KMP) Algorithm.

Input:
    Line 1: Text
    Line 2: Pattern

Output:
    All zero-based starting positions of pattern occurrences.
"""

import sys
from typing import List


def validate_ascii(value: str, name: str) -> None:
    if not value.isascii():
        raise ValueError(f"{name} must contain ASCII characters only.")


def build_lps(pattern: str) -> List[int]:
    """Build the Longest Proper Prefix which is also Suffix array."""
    lps = [0] * len(pattern)
    length = 0
    index = 1

    while index < len(pattern):
        if pattern[index] == pattern[length]:
            length += 1
            lps[index] = length
            index += 1
        elif length > 0:
            length = lps[length - 1]
        else:
            lps[index] = 0
            index += 1

    return lps


def kmp_search(text: str, pattern: str) -> List[int]:
    """Return all zero-based occurrences of pattern in text."""
    validate_ascii(text, "Text")
    validate_ascii(pattern, "Pattern")

    if not pattern:
        return list(range(len(text) + 1))

    if len(pattern) > len(text):
        return []

    lps = build_lps(pattern)
    matches = []

    text_index = 0
    pattern_index = 0

    while text_index < len(text):
        if text[text_index] == pattern[pattern_index]:
            text_index += 1
            pattern_index += 1

            if pattern_index == len(pattern):
                matches.append(text_index - pattern_index)
                pattern_index = lps[pattern_index - 1]

        elif pattern_index > 0:
            pattern_index = lps[pattern_index - 1]
        else:
            text_index += 1

    return matches


def main() -> None:
    try:
        lines = sys.stdin.read().splitlines()

        if len(lines) != 2:
            raise ValueError(
                "Provide exactly two input lines: text and pattern."
            )

        text = lines[0]
        pattern = lines[1]

        matches = kmp_search(text, pattern)

        print("Match positions:", matches)
        print("Total matches:", len(matches))

    except ValueError as error:
        print(f"Input error: {error}", file=sys.stderr)
        sys.exit(1)
    except MemoryError:
        print("Error: Insufficient memory.", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
