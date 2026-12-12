/*
 * Pattern Matching using Knuth-Morris-Pratt (KMP) Algorithm.
 * PostgreSQL implementation.
 *
 * Input:
 *   p_text    - Source text.
 *   p_pattern - Pattern to locate.
 *
 * Output:
 *   Integer array containing all zero-based match positions.
 *
 * Empty pattern matches every boundary in the source text.
 */

CREATE OR REPLACE FUNCTION kmp_search(
    p_text TEXT,
    p_pattern TEXT
)
RETURNS INTEGER[]
LANGUAGE plpgsql
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
DECLARE
    text_length INTEGER;
    pattern_length INTEGER;

    lps INTEGER[];
    matches INTEGER[] := ARRAY[]::INTEGER[];

    text_index INTEGER := 1;
    pattern_index INTEGER := 1;

    prefix_length INTEGER := 0;
BEGIN
    -- Enforce consistent ASCII-based indexing.
    IF octet_length(p_text) <> char_length(p_text) THEN
        RAISE EXCEPTION 'Text must contain ASCII characters only.';
    END IF;

    IF octet_length(p_pattern) <> char_length(p_pattern) THEN
        RAISE EXCEPTION 'Pattern must contain ASCII characters only.';
    END IF;

    text_length := char_length(p_text);
    pattern_length := char_length(p_pattern);

    -- An empty pattern matches every boundary.
    IF pattern_length = 0 THEN
        FOR text_index IN 0..text_length LOOP
            matches := array_append(matches, text_index);
        END LOOP;

        RETURN matches;
    END IF;

    IF pattern_length > text_length THEN
        RETURN matches;
    END IF;

    -- Initialize the LPS array.
    lps := array_fill(0, ARRAY[pattern_length]);

    -- Construct the Longest Proper Prefix-Suffix array.
    text_index := 2;

    WHILE text_index <= pattern_length LOOP

        IF
            substring(p_pattern FROM text_index FOR 1) =
            substring(p_pattern FROM prefix_length + 1 FOR 1)
        THEN
            prefix_length := prefix_length + 1;
            lps[text_index] := prefix_length;
            text_index := text_index + 1;

        ELSIF prefix_length > 0 THEN
            prefix_length := lps[prefix_length];

        ELSE
            lps[text_index] := 0;
            text_index := text_index + 1;
        END IF;

    END LOOP;

    -- Perform KMP matching.
    text_index := 1;
    pattern_index := 1;

    WHILE text_index <= text_length LOOP

        IF
            substring(p_text FROM text_index FOR 1) =
            substring(p_pattern FROM pattern_index FOR 1)
        THEN
            text_index := text_index + 1;
            pattern_index := pattern_index + 1;

            IF pattern_index > pattern_length THEN
                matches := array_append(
                    matches,
                    text_index - pattern_index
                );

                pattern_index := lps[pattern_index - 1] + 1;
            END IF;

        ELSIF pattern_index > 1 THEN
            pattern_index := lps[pattern_index - 1] + 1;

        ELSE
            text_index := text_index + 1;
        END IF;

    END LOOP;

    RETURN matches;
END;
$$;

-- Example execution.
SELECT
    'ABABDABACDABABCABAB' AS source_text,
    'ABABCABAB' AS search_pattern,
    kmp_search(
        'ABABDABACDABABCABAB',
        'ABABCABAB'
    ) AS match_positions;

-- Additional validation examples.
SELECT
    kmp_search('AAAAA', 'AA') AS overlapping_matches,
    kmp_search('HELLO WORLD', 'XYZ') AS no_matches,
    kmp_search('ABC', '') AS empty_pattern_matches,
    kmp_search('ABC', 'ABCDEFG') AS pattern_longer_than_text;
