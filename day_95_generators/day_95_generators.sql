-- =========================================================
-- PYTHON GENERATORS: POSTGRESQL STREAMING MODEL
--
-- Models lazy record production, generator execution,
-- batch consumption, resumable checkpoints, and stream
-- processing through PostgreSQL set-returning functions.
--
-- Compatible with PostgreSQL 14+.
-- =========================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS generator_lab;

SET search_path TO generator_lab, public;

-- ---------------------------------------------------------
-- 1. Source data
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS source_records (
    record_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category VARCHAR(80) NOT NULL,
    amount NUMERIC(14, 2) NOT NULL,
    payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_category
        CHECK (length(trim(category)) > 0),

    CONSTRAINT valid_amount
        CHECK (amount >= 0),

    CONSTRAINT valid_payload
        CHECK (jsonb_typeof(payload) = 'object')
);

CREATE INDEX IF NOT EXISTS idx_source_records_category
    ON source_records(category);

CREATE INDEX IF NOT EXISTS idx_source_records_created
    ON source_records(created_at, record_id);

-- ---------------------------------------------------------
-- 2. Stream execution metadata
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS stream_jobs (
    job_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_name VARCHAR(120) NOT NULL UNIQUE,
    minimum_amount NUMERIC(14, 2) NOT NULL DEFAULT 0,
    batch_size INTEGER NOT NULL DEFAULT 100,
    job_status VARCHAR(20) NOT NULL DEFAULT 'READY',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMPTZ,

    CONSTRAINT valid_minimum
        CHECK (minimum_amount >= 0),

    CONSTRAINT valid_batch_size
        CHECK (batch_size BETWEEN 1 AND 10000),

    CONSTRAINT valid_job_status
        CHECK (
            job_status IN (
                'READY',
                'RUNNING',
                'COMPLETED',
                'FAILED'
            )
        )
);

-- ---------------------------------------------------------
-- 3. Checkpoint management
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS stream_checkpoints (
    checkpoint_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_id BIGINT NOT NULL UNIQUE
        REFERENCES stream_jobs(job_id) ON DELETE CASCADE,

    last_record_id BIGINT NOT NULL DEFAULT 0,
    processed_count BIGINT NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_checkpoint
        CHECK (last_record_id >= 0 AND processed_count >= 0)
);

-- ---------------------------------------------------------
-- 4. Individual yielded records
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS yielded_records (
    job_id BIGINT NOT NULL
        REFERENCES stream_jobs(job_id) ON DELETE CASCADE,

    record_id BIGINT NOT NULL
        REFERENCES source_records(record_id),

    yielded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (job_id, record_id)
);

CREATE INDEX IF NOT EXISTS idx_yielded_records_time
    ON yielded_records(job_id, yielded_at);

-- ---------------------------------------------------------
-- 5. Execution log
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS stream_execution_log (
    log_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_id BIGINT NOT NULL
        REFERENCES stream_jobs(job_id) ON DELETE CASCADE,

    event_type VARCHAR(30) NOT NULL,
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    logged_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_event_type
        CHECK (
            event_type IN (
                'STARTED',
                'BATCH_PROCESSED',
                'COMPLETED',
                'FAILED'
            )
        )
);

-- ---------------------------------------------------------
-- 6. Sample data
-- ---------------------------------------------------------

INSERT INTO source_records(category, amount, payload)
VALUES
    ('Cloud', 1500.00, '{"department":"Engineering"}'),
    ('Software', 250.00, '{"department":"IT"}'),
    ('Security', 5000.00, '{"department":"Security"}'),
    ('Research', 1200.00, '{"department":"Research"}'),
    ('Cloud', 800.00, '{"department":"Engineering"}'),
    ('Security', 7500.00, '{"department":"Security"}'),
    ('Research', 350.00, '{"department":"Research"}'),
    ('Software', 2100.00, '{"department":"IT"}')
ON CONFLICT DO NOTHING;

INSERT INTO stream_jobs(
    job_name,
    minimum_amount,
    batch_size
)
VALUES
    ('high_value_transactions', 1000.00, 3),
    ('all_transactions', 0.00, 2)
ON CONFLICT (job_name) DO NOTHING;

INSERT INTO stream_checkpoints(job_id)
SELECT job_id
FROM stream_jobs
ON CONFLICT (job_id) DO NOTHING;

-- ---------------------------------------------------------
-- 7. Fundamental generator function
--
-- RETURN NEXT yields one row at a time.
-- RETURN QUERY appends a result set.
-- PostgreSQL may materialize PL/pgSQL set-returning
-- function output before returning it to the caller.
-- This is not identical to Python's suspension model.
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION generate_numbers(
    p_start INTEGER,
    p_finish INTEGER
)
RETURNS SETOF INTEGER
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    current_number INTEGER;
BEGIN
    IF p_start IS NULL OR p_finish IS NULL THEN
        RAISE EXCEPTION 'Start and finish cannot be NULL';
    END IF;

    IF p_finish < p_start THEN
        RAISE EXCEPTION 'Finish cannot be less than start';
    END IF;

    IF p_finish::BIGINT - p_start::BIGINT > 1000000 THEN
        RAISE EXCEPTION 'Maximum sequence size exceeded';
    END IF;

    FOR current_number IN p_start..p_finish
    LOOP
        RETURN NEXT current_number;
    END LOOP;

    RETURN;
END;
$$;

-- ---------------------------------------------------------
-- 8. Fibonacci sequence generator
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION generate_fibonacci(
    p_count INTEGER
)
RETURNS TABLE (
    sequence_position INTEGER,
    fibonacci_value NUMERIC
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    previous_value NUMERIC := 0;
    current_value NUMERIC := 1;
    next_value NUMERIC;
    position INTEGER;
BEGIN
    IF p_count IS NULL OR p_count < 0 OR p_count > 1000 THEN
        RAISE EXCEPTION 'Count must be between 0 and 1000';
    END IF;

    FOR position IN 1..p_count
    LOOP
        sequence_position := position;
        fibonacci_value := previous_value;

        RETURN NEXT;

        next_value := previous_value + current_value;
        previous_value := current_value;
        current_value := next_value;
    END LOOP;

    RETURN;
END;
$$;

-- ---------------------------------------------------------
-- 9. Lazy filtering function
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION generate_filtered_records(
    p_minimum NUMERIC
)
RETURNS SETOF source_records
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    source_row source_records%ROWTYPE;
BEGIN
    IF p_minimum IS NULL OR p_minimum < 0 THEN
        RAISE EXCEPTION 'Minimum amount must be non-negative';
    END IF;

    FOR source_row IN
        SELECT *
        FROM source_records
        WHERE amount >= p_minimum
        ORDER BY record_id
    LOOP
        RETURN NEXT source_row;
    END LOOP;

    RETURN;
END;
$$;

-- ---------------------------------------------------------
-- 10. Generator-based batching
--
-- A cursor permits consumers to fetch bounded portions
-- without requiring an application to collect all rows.
-- ---------------------------------------------------------

CREATE OR REPLACE PROCEDURE process_stream_batch(
    p_job_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    job_row stream_jobs%ROWTYPE;
    checkpoint_row stream_checkpoints%ROWTYPE;
    processed_ids BIGINT[];
    maximum_id BIGINT;
    processed_total BIGINT;
BEGIN
    SELECT *
    INTO job_row
    FROM stream_jobs
    WHERE job_id = p_job_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Stream job % does not exist', p_job_id;
    END IF;

    IF job_row.job_status = 'COMPLETED' THEN
        RAISE EXCEPTION 'Stream job is already completed';
    END IF;

    SELECT *
    INTO checkpoint_row
    FROM stream_checkpoints
    WHERE job_id = p_job_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Checkpoint is missing';
    END IF;

    UPDATE stream_jobs
    SET job_status = 'RUNNING'
    WHERE job_id = p_job_id;

    WITH next_batch AS (
        SELECT record_id
        FROM source_records
        WHERE record_id > checkpoint_row.last_record_id
          AND amount >= job_row.minimum_amount
        ORDER BY record_id
        LIMIT job_row.batch_size
    ),
    inserted AS (
        INSERT INTO yielded_records(job_id, record_id)
        SELECT p_job_id, record_id
        FROM next_batch
        ON CONFLICT (job_id, record_id) DO NOTHING
        RETURNING record_id
    )
    SELECT
        COALESCE(array_agg(record_id), ARRAY[]::BIGINT[]),
        COALESCE(MAX(record_id), checkpoint_row.last_record_id),
        COUNT(*)
    INTO processed_ids, maximum_id, processed_total
    FROM inserted;

    IF processed_total > 0 THEN
        UPDATE stream_checkpoints
        SET last_record_id = maximum_id,
            processed_count = processed_count + processed_total,
            updated_at = CURRENT_TIMESTAMP
        WHERE job_id = p_job_id;

        INSERT INTO stream_execution_log(
            job_id,
            event_type,
            details
        )
        VALUES (
            p_job_id,
            'BATCH_PROCESSED',
            jsonb_build_object(
                'record_ids', processed_ids,
                'count', processed_total,
                'last_record_id', maximum_id
            )
        );
    ELSE
        UPDATE stream_jobs
        SET job_status = 'COMPLETED',
            completed_at = CURRENT_TIMESTAMP
        WHERE job_id = p_job_id;

        INSERT INTO stream_execution_log(
            job_id,
            event_type,
            details
        )
        VALUES (
            p_job_id,
            'COMPLETED',
            jsonb_build_object('message', 'No more matching records')
        );
    END IF;
END;
$$;

-- ---------------------------------------------------------
-- 11. Job initialization
-- ---------------------------------------------------------

CREATE OR REPLACE PROCEDURE initialize_stream_job(
    p_job_id BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE stream_checkpoints
    SET last_record_id = 0,
        processed_count = 0,
        updated_at = CURRENT_TIMESTAMP
    WHERE job_id = p_job_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Checkpoint not found for job %', p_job_id;
    END IF;

    UPDATE stream_jobs
    SET job_status = 'READY',
        completed_at = NULL
    WHERE job_id = p_job_id;
END;
$$;

-- ---------------------------------------------------------
-- 12. Trigger: protect checkpoint progression
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_checkpoint_progress()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.last_record_id < OLD.last_record_id THEN
        RAISE EXCEPTION 'Checkpoint cannot move backwards';
    END IF;

    IF NEW.processed_count < OLD.processed_count THEN
        RAISE EXCEPTION 'Processed count cannot decrease';
    END IF;

    NEW.updated_at := CURRENT_TIMESTAMP;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_checkpoint_progress
ON stream_checkpoints;

CREATE TRIGGER trg_checkpoint_progress
BEFORE UPDATE ON stream_checkpoints
FOR EACH ROW
EXECUTE FUNCTION validate_checkpoint_progress();

-- ---------------------------------------------------------
-- 13. Trigger: execution log integrity
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_execution_event()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF jsonb_typeof(NEW.details) <> 'object' THEN
        RAISE EXCEPTION 'Execution details must be a JSON object';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_execution_event
ON stream_execution_log;

CREATE TRIGGER trg_execution_event
BEFORE INSERT ON stream_execution_log
FOR EACH ROW
EXECUTE FUNCTION validate_execution_event();

-- ---------------------------------------------------------
-- 14. Reporting view
-- ---------------------------------------------------------

CREATE OR REPLACE VIEW stream_job_report AS
SELECT
    job.job_id,
    job.job_name,
    job.job_status,
    job.minimum_amount,
    job.batch_size,
    checkpoint.last_record_id,
    checkpoint.processed_count,
    checkpoint.updated_at,
    job.created_at,
    job.completed_at
FROM stream_jobs job
JOIN stream_checkpoints checkpoint
    ON checkpoint.job_id = job.job_id;

-- ---------------------------------------------------------
-- 15. Retrieval queries
-- ---------------------------------------------------------

SELECT *
FROM generate_numbers(1, 10);

SELECT *
FROM generate_fibonacci(12);

SELECT
    record_id,
    category,
    amount
FROM generate_filtered_records(1000);

-- ---------------------------------------------------------
-- 16. Aggregation queries
-- ---------------------------------------------------------

SELECT
    category,
    COUNT(*) AS record_count,
    SUM(amount) AS total_amount,
    AVG(amount) AS average_amount
FROM source_records
GROUP BY category
ORDER BY total_amount DESC;

-- ---------------------------------------------------------
-- 17. Stream evaluation
-- ---------------------------------------------------------

SELECT
    job_name,
    job_status,
    processed_count,
    last_record_id,
    minimum_amount
FROM stream_job_report
ORDER BY job_id;

-- ---------------------------------------------------------
-- 18. Transactional batch execution
--
-- Each procedure call is atomic within its transaction.
-- A failed batch rolls back both yielded records and
-- checkpoint advancement.
-- ---------------------------------------------------------

CALL process_stream_batch(
    (SELECT job_id
     FROM stream_jobs
     WHERE job_name = 'high_value_transactions')
);

CALL process_stream_batch(
    (SELECT job_id
     FROM stream_jobs
     WHERE job_name = 'high_value_transactions')
);

-- ---------------------------------------------------------
-- 19. Workflow reporting
-- ---------------------------------------------------------

SELECT
    job.job_name,
    job.job_status,
    checkpoint.processed_count,
    COUNT(yielded.record_id) AS persisted_records,
    MAX(yielded.yielded_at) AS last_yield_time
FROM stream_jobs job
JOIN stream_checkpoints checkpoint
    ON checkpoint.job_id = job.job_id
LEFT JOIN yielded_records yielded
    ON yielded.job_id = job.job_id
GROUP BY
    job.job_id,
    job.job_name,
    job.job_status,
    checkpoint.processed_count
ORDER BY job.job_id;

-- ---------------------------------------------------------
-- 20. Validation and duplicate prevention
-- ---------------------------------------------------------

SELECT
    job_id,
    record_id,
    COUNT(*) AS occurrences
FROM yielded_records
GROUP BY job_id, record_id
HAVING COUNT(*) > 1;

SELECT
    job_id,
    event_type,
    logged_at,
    details
FROM stream_execution_log
ORDER BY log_id;

-- ---------------------------------------------------------
-- 21. Explicit cursor demonstration
--
-- FETCH retrieves a bounded number of rows at a time.
-- ---------------------------------------------------------

DO $$
DECLARE
    record_cursor REFCURSOR;
    fetched_count INTEGER;
    record_row RECORD;
BEGIN
    OPEN record_cursor FOR
        SELECT record_id, category, amount
        FROM generator_lab.source_records
        ORDER BY record_id;

    LOOP
        FETCH FORWARD 2 FROM record_cursor
        INTO record_row;

        EXIT WHEN NOT FOUND;

        RAISE NOTICE
            'Fetched record %, category %, amount %',
            record_row.record_id,
            record_row.category,
            record_row.amount;

        fetched_count := COALESCE(fetched_count, 0) + 1;
    END LOOP;

    CLOSE record_cursor;

    RAISE NOTICE 'Total fetched records: %', fetched_count;
END;
$$;

-- ---------------------------------------------------------
-- 22. Eligibility and processing status
-- ---------------------------------------------------------

SELECT
    job_name,
    CASE
        WHEN job_status = 'COMPLETED'
            THEN 'PROCESSING_FINISHED'
        WHEN job_status = 'RUNNING'
            THEN 'PROCESSING_ACTIVE'
        WHEN job_status = 'FAILED'
            THEN 'PROCESSING_FAILED'
        ELSE 'WAITING'
    END AS processing_state,
    processed_count,
    batch_size
FROM stream_job_report;

-- ---------------------------------------------------------
-- 23. Commit the demonstration
-- ---------------------------------------------------------

COMMIT;
