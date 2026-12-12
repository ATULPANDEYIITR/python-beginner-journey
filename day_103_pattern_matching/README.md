# Pattern Matching Using the Knuth-Morris-Pratt Algorithm

## 1. Problem Statement

Implement an efficient pattern-matching algorithm that identifies every occurrence of a given pattern within a source text.

The implementation must:

- Accept a source text and a search pattern.
- Find all occurrences of the pattern.
- Return zero-based starting positions.
- Support overlapping matches.
- Handle empty patterns.
- Handle patterns longer than the source text.
- Validate input before processing.

All five implementations use the Knuth-Morris-Pratt (KMP) algorithm.

## 2. Algorithm Overview

KMP performs substring searching without repeatedly comparing characters that have already been matched.

It uses an auxiliary array called LPS.

LPS means Longest Proper Prefix which is also Suffix.

For every pattern position, the LPS array records the length of the longest proper prefix that is also a suffix of the pattern portion ending at that position.

### Algorithm steps

1. Read the source text and pattern.
2. Validate that both contain ASCII characters.
3. Construct the LPS array.
4. Compare source text and pattern characters.
5. When characters match, advance both indexes.
6. When a mismatch occurs, use the LPS array to determine the next pattern position.
7. When a complete match is found, record its starting position.
8. Continue searching to identify overlapping matches.
9. Return all matching positions.

## 3. Example

Input:

    ABABDABACDABABCABAB
    ABABCABAB

Expected output:

    Match positions: [10]
    Total matches: 1

Another example:

    AAAAA
    AA

Expected output:

    Match positions: [0, 1, 2, 3]
    Total matches: 4

The second example demonstrates overlapping matches.

## 4. Implementation Details

### Python

- Uses Python lists for the LPS array.
- Uses functions to separate validation, preprocessing, and searching.
- Uses type annotations.
- Handles invalid input and memory errors.

Execution:

    python pattern_matching.py

### JavaScript

- Uses Node.js built-in readline functionality.
- Uses arrays for preprocessing and match storage.
- Uses strict mode.
- Handles asynchronous input and runtime errors.

Execution:

    node pattern_matching.js

### C++17

- Uses std::string for input.
- Uses std::vector for the LPS array and match positions.
- Uses size_t for indexing.
- Uses exceptions for input validation.

Compilation:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic pattern_matching.cpp -o pattern_matching

Execution:

    ./pattern_matching

Windows PowerShell execution:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic pattern_matching.cpp -o pattern_matching.exe
    .\pattern_matching.exe

### Java 17

- Uses BufferedReader for input.
- Uses primitive integer arrays for LPS preprocessing.
- Uses ArrayList for match positions.
- Separates preprocessing and matching into independent methods.

Compilation:

    javac Main.java

Execution:

    java Main

### PostgreSQL

- Implements KMP using PL/pgSQL.
- Defines a reusable immutable database function.
- Returns matching positions as an INTEGER array.
- Uses PostgreSQL exception handling for invalid input.
- Includes executable test queries.

Execution:

    psql -U postgres -d your_database -f pattern_matching.sql

The function can also be called directly:

    SELECT kmp_search('AAAAA', 'AA');

Expected result:

    {0,1,2,3}

## 5. Input Format

Every programming-language implementation expects exactly two input lines.

| Line | Description |
|---|---|
| 1 | Source text |
| 2 | Search pattern |

Example:

    HELLO WORLD
    WORLD

Expected output:

    Match positions: [6]
    Total matches: 1

Empty patterns are supported by providing an empty second line.

## 6. Validation and Edge Cases

| Test case | Input text | Pattern | Expected positions |
|---|---|---|---|
| Single occurrence | ABCDE | CD | [2] |
| Multiple occurrences | ABABABA | ABA | [0, 2, 4] |
| Overlapping matches | AAAAA | AA | [0, 1, 2, 3] |
| No occurrence | ABCDEF | XYZ | [] |
| Empty text | Empty | A | [] |
| Empty pattern | ABC | Empty | [0, 1, 2, 3] |
| Pattern longer than text | ABC | ABCDE | [] |
| Exact match | ABC | ABC | [0] |
| Repeated characters | AAAAAA | AAA | [0, 1, 2, 3] |
| Case sensitivity | Hello | hello | [] |

Additional validation:

- Reject non-ASCII input to maintain consistent indexing across implementations.
- Reject missing input lines.
- Reject additional input lines.
- Handle empty source text.
- Handle empty search patterns.
- Avoid unnecessary comparisons after mismatches.
- Preserve overlapping matches.

## 7. Complexity Analysis

Let:

- n = Length of source text.
- m = Length of search pattern.
- k = Number of matching occurrences.

| Operation | Time complexity |
|---|---|
| LPS preprocessing | O(m) |
| Pattern searching | O(n) |
| Total execution | O(n + m) |
| Match storage | O(k) |
| Auxiliary LPS storage | O(m) |

Overall time complexity:

    O(n + m)

Overall auxiliary space complexity:

    O(m + k)

The algorithm avoids the repeated comparisons associated with the naive substring-search approach.

## 8. Technical Considerations

### Overlapping matches

After finding a match, the algorithm uses the previous LPS value instead of restarting the search.

This ensures overlapping occurrences are detected.

### Case sensitivity

Matching is case-sensitive.

For example, ABC and abc are different patterns.

### Character encoding

All implementations enforce ASCII-only input.

This ensures that character positions are consistent across Python, JavaScript, C++17, Java 17, and PostgreSQL.

### Indexing

All returned positions use zero-based indexing.

The PostgreSQL implementation also converts its internal one-based string positions into zero-based result positions.

### Empty pattern

An empty pattern matches every boundary in the source text.

For a source text containing n characters, the result contains n + 1 positions.

### Performance

KMP is particularly useful when:

- Searching long strings.
- Searching patterns containing repeated prefixes.
- Processing text with frequent mismatches.
- Finding multiple overlapping occurrences.
- Avoiding repeated comparisons.

## 9. Security and Reliability

The implementations include:

- Input validation.
- ASCII character validation.
- Explicit handling of missing input.
- Explicit handling of invalid input.
- Safe array and index management.
- No external dependencies.
- No dynamic code execution.
- No file-system modification.
- No database data modification beyond creating or replacing the specified function.

The SQL function is declared IMMUTABLE and PARALLEL SAFE because it performs deterministic string processing without accessing external or mutable database state.

## 10. Final Comparison

| Language | Implementation | Primary data structure |
|---|---|---|
| Python 3 | KMP | List |
| JavaScript | KMP | Array |
| C++17 | KMP | std::vector |
| Java 17 | KMP | int[] and ArrayList |
| PostgreSQL | KMP | INTEGER[] |

All implementations solve the same pattern-matching problem using the same algorithmic approach while applying their respective language features and conventions.
