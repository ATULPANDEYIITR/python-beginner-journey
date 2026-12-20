-- Day 109: Introduction to testing with PostgreSQL.
-- Tests are executable checks. Each failed condition raises an exception.
-- A transaction keeps the demonstration data isolated from other work.

BEGIN;

CREATE TEMP TABLE score_test_data (
    test_id INTEGER PRIMARY KEY,
    score INTEGER NOT NULL CHECK (score BETWEEN 0 AND 100),
    expected_category TEXT NOT NULL
) ON COMMIT DROP;

INSERT INTO score_test_data VALUES
    (1, 59, 'needs improvement'),
    (2, 60, 'pass'),
    (3, 89, 'pass'),
    (4, 90, 'excellent'),
    (5, 100, 'excellent');

-- Arrange: insert known data.
-- Act: classify using SQL CASE.
-- Assert: compare actual and expected results.
DO $$
DECLARE
    failures INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO failures
    FROM (
        SELECT
            score,
            expected_category,
            CASE
                WHEN score >= 90 THEN 'excellent'
                WHEN score >= 60 THEN 'pass'
                ELSE 'needs improvement'
            END AS actual_category
        FROM score_test_data
    ) AS checks
    WHERE actual_category <> expected_category;

    IF failures <> 0 THEN
        RAISE EXCEPTION 'Boundary test failed: % mismatches', failures;
    END IF;

    RAISE NOTICE 'PASS: all score boundary cases';
END;
$$;

-- Negative test: invalid data must be rejected by a constraint.
DO $$
BEGIN
    BEGIN
        INSERT INTO score_test_data VALUES (6, 101, 'excellent');
        RAISE EXCEPTION 'Expected CHECK constraint to reject score 101';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS: invalid score rejected';
    END;
END;
$$;

SELECT
    test_id,
    score,
    expected_category,
    CASE
        WHEN score >= 90 THEN 'excellent'
        WHEN score >= 60 THEN 'pass'
        ELSE 'needs improvement'
    END AS actual_category
FROM score_test_data
ORDER BY test_id;

ROLLBACK;
