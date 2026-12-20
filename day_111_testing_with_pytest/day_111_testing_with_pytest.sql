-- Day 111: Parameterised and fixture-driven database tests.
-- PostgreSQL temporary tables provide isolated test fixtures. The SQL below
-- checks normalisation rules and an injected response fixture without calling
-- an external API.

BEGIN;

CREATE TEMP TABLE username_cases (
    raw_value TEXT NOT NULL,
    expected_value TEXT NOT NULL
) ON COMMIT DROP;

INSERT INTO username_cases VALUES
    ('Asha', 'asha'),
    ('  RAVI  ', 'ravi'),
    ('Mira_21', 'mira_21');

DO $$
DECLARE
    mismatch_count INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO mismatch_count
    FROM username_cases
    WHERE lower(btrim(raw_value)) <> expected_value;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'Username parameter cases failed: %', mismatch_count;
    END IF;
    RAISE NOTICE 'PASS: all parameterised username cases';
END;
$$;

CREATE TEMP TABLE api_response_fixture (
    user_id INTEGER PRIMARY KEY CHECK (user_id > 0),
    display_name TEXT NOT NULL
        CHECK (length(btrim(display_name)) > 0)
) ON COMMIT DROP;

INSERT INTO api_response_fixture VALUES (7, 'Asha Pandey');

DO $$
DECLARE
    actual_name TEXT;
BEGIN
    SELECT display_name INTO actual_name
    FROM api_response_fixture WHERE user_id = 7;

    IF actual_name IS DISTINCT FROM 'Asha Pandey' THEN
        RAISE EXCEPTION 'Unexpected display name: %', actual_name;
    END IF;
    RAISE NOTICE 'PASS: fixture-backed API response';
END;
$$;

-- Negative fixture case: an empty name must be rejected.
DO $$
BEGIN
    BEGIN
        INSERT INTO api_response_fixture VALUES (8, '   ');
        RAISE EXCEPTION 'Expected non-empty name constraint';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS: invalid fixture rejected';
    END;
END;
$$;

SELECT user_id, display_name FROM api_response_fixture ORDER BY user_id;
ROLLBACK;
