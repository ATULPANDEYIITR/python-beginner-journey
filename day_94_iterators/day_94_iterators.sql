-- ============================================================
-- ITERATORS AND SEQUENTIAL DATA PROCESSING IN POSTGRESQL
--
-- PostgreSQL does not implement Python's iterator protocol.
-- The relational equivalents explored here are:
--   1. Cursors
--   2. Set-returning functions
--   3. Ordered keyset pagination
--   4. Recursive CTEs
--   5. Batch processing
--   6. Transaction-controlled iteration
-- ============================================================

-- ============================================================
-- 1. SCHEMA
-- ============================================================

DROP SCHEMA IF EXISTS iterator_lab CASCADE;

CREATE SCHEMA iterator_lab;

SET search_path TO iterator_lab, public;

-- ============================================================
-- 2. DOMAIN TABLES
-- ============================================================

CREATE TABLE data_sources (
    source_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_name VARCHAR(100) NOT NULL UNIQUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE records (
    record_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_id BIGINT NOT NULL
        REFERENCES data_sources(source_id),
    record_key VARCHAR(100) NOT NULL,
    numeric_value NUMERIC(14, 2) NOT NULL,
    category VARCHAR(50) NOT NULL,
    processing_status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT positive_record_value
        CHECK (numeric_value >= 0),

    CONSTRAINT valid_processing_status
        CHECK (
            processing_status IN (
                'PENDING',
                'PROCESSING',
                'COMPLETED',
                'REJECTED'
            )
        ),

    CONSTRAINT unique_source_record
        UNIQUE (source_id, record_key)
);

CREATE TABLE processing_runs (
    run_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_id BIGINT NOT NULL REFERENCES data_sources(source_id),
    started_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMPTZ,
    run_status VARCHAR(20) NOT NULL DEFAULT 'RUNNING',
    records_processed INTEGER NOT NULL DEFAULT 0,
    records_rejected INTEGER NOT NULL DEFAULT 0,

    CHECK (
        run_status IN ('RUNNING', 'COMPLETED', 'FAILED')
    ),

    CHECK (records_processed >= 0),
    CHECK (records_rejected >= 0),

    CHECK (
        completed_at IS NULL OR completed_at >= started_at
    )
);

CREATE TABLE processing_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id BIGINT NOT NULL REFERENCES processing_runs(run_id),
    record_id BIGINT REFERENCES records(record_id),
    event_type VARCHAR(30) NOT NULL,
    event_message TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================
-- 3. PERFORMANCE INDEXES
-- ============================================================

CREATE INDEX idx_records_pending
ON records(record_id)
WHERE processing_status = 'PENDING';

CREATE INDEX idx_records_source_status
ON records(source_id, processing_status, record_id);

CREATE INDEX idx_records_category_value
ON records(category, numeric_value DESC);

CREATE INDEX idx_events_run_created
ON processing_events(run_id, created_at);

CREATE INDEX idx_runs_source_started
ON processing_runs(source_id, started_at DESC);

-- ============================================================
-- 4. SAMPLE DATA
-- ============================================================

INSERT INTO data_sources (source_name)
VALUES
    ('FINANCE_SYSTEM'),
    ('SECURITY_SYSTEM'),
    ('RESEARCH_SYSTEM');

INSERT INTO records (
    source_id,
    record_key,
    numeric_value,
    category,
    processing_status
)
SELECT
    source_id,
    sample.record_key,
    sample.numeric_value,
    sample.category,
    sample.processing_status
FROM data_sources
CROSS JOIN (
    VALUES
        ('TXN-001', 250.00::NUMERIC, 'SOFTWARE', 'PENDING'),
        ('TXN-002', 1500.00, 'INFRASTRUCTURE', 'PENDING'),
        ('TXN-003', 75.00, 'OFFICE', 'COMPLETED'),
        ('TXN-004', 3500.00, 'SECURITY', 'PENDING'),
        ('TXN-005', 900.00, 'RESEARCH', 'REJECTED'),
        ('TXN-006', 2200.00, 'SECURITY', 'PENDING')
) AS sample(
    record_key,
    numeric_value,
    category,
    processing_status
)
WHERE data_sources.source_name = 'FINANCE_SYSTEM';

-- ============================================================
-- 5. BASIC RETRIEVAL
-- ============================================================

SELECT
    record_id,
    record_key,
    numeric_value,
    category,
    processing_status
FROM records
ORDER BY record_id;

-- ============================================================
-- 6. SET-RETURNING FUNCTION
--
-- Returns a query result as a sequence of rows.
-- Unlike a Python generator, the function is database-managed.
-- ============================================================

CREATE OR REPLACE FUNCTION get_records(
    p_source_id BIGINT,
    p_minimum_value NUMERIC DEFAULT 0
)
RETURNS TABLE (
    result_record_id BIGINT,
    result_record_key VARCHAR,
    result_numeric_value NUMERIC,
    result_category VARCHAR
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF p_source_id IS NULL OR p_source_id <= 0 THEN
        RAISE EXCEPTION 'Invalid source identifier';
    END IF;

    IF p_minimum_value IS NULL OR p_minimum_value < 0 THEN
        RAISE EXCEPTION 'Invalid minimum value';
    END IF;

    RETURN QUERY
    SELECT
        r.record_id,
        r.record_key,
        r.numeric_value,
        r.category
    FROM records AS r
    WHERE r.source_id = p_source_id
      AND r.numeric_value >= p_minimum_value
    ORDER BY r.record_id;
END;
$$;

SELECT *
FROM get_records(
    (
        SELECT source_id
        FROM data_sources
        WHERE source_name = 'FINANCE_SYSTEM'
    ),
    500
);

-- ============================================================
-- 7. CURSOR ITERATION
--
-- Cursors expose rows incrementally within a transaction.
-- ============================================================

BEGIN;

DO $$
DECLARE
    record_cursor REFCURSOR;
    current_record RECORD;
    fetched_count INTEGER := 0;
BEGIN
    OPEN record_cursor FOR
        SELECT record_id, record_key, numeric_value
        FROM records
        WHERE processing_status = 'PENDING'
        ORDER BY record_id;

    LOOP
        FETCH NEXT FROM record_cursor INTO current_record;

        EXIT WHEN NOT FOUND;

        fetched_count := fetched_count + 1;

        RAISE NOTICE
            'Fetched record: %, key: %, value: %',
            current_record.record_id,
            current_record.record_key,
            current_record.numeric_value;
    END LOOP;

    CLOSE record_cursor;

    RAISE NOTICE 'Total fetched: %', fetched_count;
END;
$$;

COMMIT;

-- ============================================================
-- 8. EXPLICIT BATCH PROCESSING
--
-- SKIP LOCKED allows multiple workers to process different
-- rows without waiting for rows already locked by another worker.
-- ============================================================

CREATE OR REPLACE PROCEDURE process_record_batch(
    p_source_id BIGINT,
    p_batch_size INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    current_record RECORD;
    selected_count INTEGER := 0;
    run_identifier BIGINT;
BEGIN
    IF p_source_id IS NULL OR p_source_id <= 0 THEN
        RAISE EXCEPTION 'Invalid source identifier';
    END IF;

    IF p_batch_size IS NULL OR p_batch_size < 1
       OR p_batch_size > 1000 THEN
        RAISE EXCEPTION 'Batch size must be between 1 and 1000';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM data_sources
        WHERE source_id = p_source_id
          AND active = TRUE
    ) THEN
        RAISE EXCEPTION 'Source is unavailable';
    END IF;

    INSERT INTO processing_runs (source_id)
    VALUES (p_source_id)
    RETURNING run_id INTO run_identifier;

    FOR current_record IN
        SELECT record_id, record_key, numeric_value
        FROM records
        WHERE source_id = p_source_id
          AND processing_status = 'PENDING'
        ORDER BY record_id
        LIMIT p_batch_size
        FOR UPDATE SKIP LOCKED
    LOOP
        UPDATE records
        SET processing_status = 'PROCESSING'
        WHERE record_id = current_record.record_id;

        INSERT INTO processing_events (
            run_id,
            record_id,
            event_type,
            event_message
        )
        VALUES (
            run_identifier,
            current_record.record_id,
            'PROCESSING_STARTED',
            'Record entered processing state'
        );

        -- Example processing rule.
        IF current_record.numeric_value >= 1000 THEN

            UPDATE records
            SET processing_status = 'COMPLETED'
            WHERE record_id = current_record.record_id;

            INSERT INTO processing_events (
                run_id,
                record_id,
                event_type,
                event_message
            )
            VALUES (
                run_identifier,
                current_record.record_id,
                'COMPLETED',
                'Record passed the value threshold'
            );

        ELSE

            UPDATE records
            SET processing_status = 'REJECTED'
            WHERE record_id = current_record.record_id;

            INSERT INTO processing_events (
                run_id,
                record_id,
                event_type,
                event_message
            )
            VALUES (
                run_identifier,
                current_record.record_id,
                'REJECTED',
                'Record did not meet the value threshold'
            );

        END IF;

        selected_count := selected_count + 1;
    END LOOP;

    UPDATE processing_runs
    SET
        completed_at = CURRENT_TIMESTAMP,
        run_status = 'COMPLETED',
        records_processed = selected_count,
        records_rejected = (
            SELECT COUNT(*)::INTEGER
            FROM processing_events
            WHERE run_id = run_identifier
              AND event_type = 'REJECTED'
        )
    WHERE run_id = run_identifier;

    RAISE NOTICE
        'Run %, records processed: %',
        run_identifier,
        selected_count;
END;
$$;

-- Execute within a transaction.
BEGIN;

CALL process_record_batch(
    (
        SELECT source_id
        FROM data_sources
        WHERE source_name = 'FINANCE_SYSTEM'
    ),
    3
);

COMMIT;

-- ============================================================
-- 9. KEYSET PAGINATION
--
-- Uses the last-seen primary key rather than OFFSET.
-- Useful for large ordered datasets.
-- ============================================================

CREATE OR REPLACE FUNCTION get_record_page(
    p_last_record_id BIGINT,
    p_page_size INTEGER
)
RETURNS TABLE (
    page_record_id BIGINT,
    page_record_key VARCHAR,
    page_numeric_value NUMERIC
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF p_last_record_id IS NULL OR p_last_record_id < 0 THEN
        RAISE EXCEPTION 'Invalid pagination cursor';
    END IF;

    IF p_page_size IS NULL OR p_page_size < 1
       OR p_page_size > 1000 THEN
        RAISE EXCEPTION 'Page size must be between 1 and 1000';
    END IF;

    RETURN QUERY
    SELECT
        r.record_id,
        r.record_key,
        r.numeric_value
    FROM records AS r
    WHERE r.record_id > p_last_record_id
    ORDER BY r.record_id
    LIMIT p_page_size;
END;
$$;

SELECT *
FROM get_record_page(0, 3);

-- Continue using the final record_id from the previous page.
SELECT *
FROM get_record_page(3, 3);

-- ============================================================
-- 10. RECURSIVE ITERATION
--
-- Recursive CTEs process a sequence of generated values.
-- ============================================================

WITH RECURSIVE number_sequence(number) AS (
    SELECT 1

    UNION ALL

    SELECT number + 1
    FROM number_sequence
    WHERE number < 10
)
SELECT
    number,
    number * number AS square
FROM number_sequence
ORDER BY number;

-- ============================================================
-- 11. VALIDATION QUERIES
-- ============================================================

-- Invalid business values.
SELECT *
FROM records
WHERE numeric_value < 0;

-- Records that remain pending.
SELECT *
FROM records
WHERE processing_status = 'PENDING'
ORDER BY record_id;

-- Duplicate business keys should be prevented by the unique constraint.
SELECT
    source_id,
    record_key,
    COUNT(*)
FROM records
GROUP BY source_id, record_key
HAVING COUNT(*) > 1;

-- ============================================================
-- 12. AGGREGATION
-- ============================================================

SELECT
    category,
    COUNT(*) AS record_count,
    SUM(numeric_value) AS total_value,
    AVG(numeric_value) AS average_value,
    MAX(numeric_value) AS maximum_value
FROM records
GROUP BY category
ORDER BY total_value DESC;

-- ============================================================
-- 13. REPORTING VIEW
-- ============================================================

CREATE OR REPLACE VIEW processing_summary AS
SELECT
    ds.source_name,
    COUNT(r.record_id) AS total_records,
    COUNT(*) FILTER (
        WHERE r.processing_status = 'PENDING'
    ) AS pending_records,
    COUNT(*) FILTER (
        WHERE r.processing_status = 'PROCESSING'
    ) AS processing_records,
    COUNT(*) FILTER (
        WHERE r.processing_status = 'COMPLETED'
    ) AS completed_records,
    COUNT(*) FILTER (
        WHERE r.processing_status = 'REJECTED'
    ) AS rejected_records,
    COALESCE(SUM(r.numeric_value), 0) AS total_value
FROM data_sources AS ds
LEFT JOIN records AS r
    ON r.source_id = ds.source_id
GROUP BY ds.source_id, ds.source_name;

SELECT *
FROM processing_summary
ORDER BY source_name;

-- ============================================================
-- 14. PROCESSING RUN REPORT
-- ============================================================

SELECT
    run_id,
    source_id,
    run_status,
    records_processed,
    records_rejected,
    started_at,
    completed_at
FROM processing_runs
ORDER BY run_id DESC;

-- ============================================================
-- 15. EVENT REPORT
-- ============================================================

SELECT
    pr.run_id,
    pe.event_type,
    COUNT(*) AS event_count
FROM processing_runs AS pr
JOIN processing_events AS pe
    ON pe.run_id = pr.run_id
GROUP BY pr.run_id, pe.event_type
ORDER BY pr.run_id, pe.event_type;

-- ============================================================
-- 16. BATCH ELIGIBILITY
-- ============================================================

SELECT
    record_id,
    record_key,
    numeric_value,
    CASE
        WHEN processing_status = 'COMPLETED'
            THEN 'ALREADY_PROCESSED'
        WHEN processing_status = 'PROCESSING'
            THEN 'CURRENTLY_PROCESSING'
        WHEN processing_status = 'REJECTED'
            THEN 'NOT_ELIGIBLE'
        WHEN numeric_value >= 1000
            THEN 'ELIGIBLE_FOR_COMPLETION'
        ELSE 'ELIGIBLE_FOR_REJECTION'
    END AS eligibility
FROM records
ORDER BY record_id;

-- ============================================================
-- 17. FAILURE HANDLING WITH SAVEPOINT
-- ============================================================

BEGIN;

SAVEPOINT before_test_update;

-- A valid state transition.
UPDATE records
SET processing_status = 'COMPLETED'
WHERE record_key = 'TXN-001'
  AND processing_status = 'PENDING';

-- Demonstrate rollback of the test update.
ROLLBACK TO SAVEPOINT before_test_update;

COMMIT;

-- ============================================================
-- 18. STATE INTEGRITY TRIGGER
--
-- Prevent completed or rejected records from returning to
-- PENDING through ordinary UPDATE statements.
-- ============================================================

CREATE OR REPLACE FUNCTION validate_record_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.processing_status IN ('COMPLETED', 'REJECTED')
       AND NEW.processing_status = 'PENDING' THEN

        RAISE EXCEPTION
            'Terminal records cannot return to PENDING';
    END IF;

    IF OLD.processing_status = 'COMPLETED'
       AND NEW.processing_status = 'REJECTED' THEN

        RAISE EXCEPTION
            'Completed records cannot be rejected';
    END IF;

    IF OLD.processing_status = 'REJECTED'
       AND NEW.processing_status = 'COMPLETED' THEN

        RAISE EXCEPTION
            'Rejected records cannot be completed';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER records_state_transition
BEFORE UPDATE OF processing_status
ON records
FOR EACH ROW
EXECUTE FUNCTION validate_record_transition();

-- ============================================================
-- 19. EXPLAIN ANALYZE
-- ============================================================

EXPLAIN ANALYZE
SELECT
    record_id,
    record_key,
    numeric_value
FROM records
WHERE processing_status = 'PENDING'
ORDER BY record_id
LIMIT 100;

-- ============================================================
-- 20. FINAL DATA RETRIEVAL
-- ============================================================

SELECT
    r.record_id,
    r.record_key,
    r.numeric_value,
    r.processing_status,
    ds.source_name
FROM records AS r
JOIN data_sources AS ds
    ON ds.source_id = r.source_id
ORDER BY r.record_id;

-- ============================================================
-- 21. OPERATIONAL CONSIDERATIONS
--
-- Cursors:
--   Maintain transaction state and may hold database resources.
--
-- Set-returning functions:
--   Provide composable relational results.
--
-- Keyset pagination:
--   Avoids increasingly expensive OFFSET scans when supported
--   by a suitable index and stable ordering key.
--
-- FOR UPDATE SKIP LOCKED:
--   Supports concurrent workers with disjoint locked rows.
--
-- Recursive CTEs:
--   Useful for bounded recursive sequences and hierarchies.
--
-- Transactions:
--   Ensure that row changes and corresponding audit events
--   commit or roll back together.
--
-- Production:
--   Define batch retry policies, monitoring, permissions,
--   transaction boundaries and retention controls.
-- ============================================================
