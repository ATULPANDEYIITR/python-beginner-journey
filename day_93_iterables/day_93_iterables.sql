-- =========================================================
-- ITERABLES IN PYTHON
-- PostgreSQL relational model for iterable data processing
-- =========================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS iterable_lab;

SET search_path TO iterable_lab, public;

-- ---------------------------------------------------------
-- 1. DOMAIN TYPES
-- ---------------------------------------------------------

CREATE TYPE processing_status AS ENUM (
    'received',
    'validated',
    'processed',
    'rejected'
);

CREATE TYPE iterable_kind AS ENUM (
    'list',
    'tuple',
    'set',
    'dictionary',
    'generator',
    'custom_iterable',
    'file_stream',
    'async_stream'
);

-- ---------------------------------------------------------
-- 2. ITERABLE SOURCES
-- ---------------------------------------------------------

CREATE TABLE iterable_sources (
    source_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_name VARCHAR(120) NOT NULL UNIQUE,
    iterable_type iterable_kind NOT NULL,
    description TEXT NOT NULL,
    is_reusable BOOLEAN NOT NULL DEFAULT TRUE,
    is_lazy BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------
-- 3. PROCESSING JOBS
-- ---------------------------------------------------------

CREATE TABLE processing_jobs (
    job_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_id BIGINT NOT NULL
        REFERENCES iterable_sources(source_id),
    job_name VARCHAR(150) NOT NULL,
    batch_size INTEGER NOT NULL DEFAULT 100,
    status processing_status NOT NULL DEFAULT 'received',
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_batch_size
        CHECK (batch_size BETWEEN 1 AND 10000),

    CONSTRAINT valid_job_dates
        CHECK (
            completed_at IS NULL
            OR started_at IS NULL
            OR completed_at >= started_at
        )
);

-- ---------------------------------------------------------
-- 4. ITERABLE RECORDS
-- ---------------------------------------------------------

CREATE TABLE iterable_records (
    record_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_id BIGINT NOT NULL
        REFERENCES iterable_sources(source_id),
    job_id BIGINT
        REFERENCES processing_jobs(job_id),
    external_id VARCHAR(100) NOT NULL,
    numeric_value NUMERIC(18, 4) NOT NULL,
    status processing_status NOT NULL DEFAULT 'received',
    payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT unique_source_record
        UNIQUE (source_id, external_id),

    CONSTRAINT finite_numeric_value
        CHECK (
            numeric_value NOT IN (
                'NaN'::NUMERIC,
                'Infinity'::NUMERIC,
                '-Infinity'::NUMERIC
            )
        )
);

-- ---------------------------------------------------------
-- 5. BATCH PROCESSING
-- ---------------------------------------------------------

CREATE TABLE processing_batches (
    batch_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_id BIGINT NOT NULL
        REFERENCES processing_jobs(job_id),
    batch_number INTEGER NOT NULL,
    expected_count INTEGER NOT NULL DEFAULT 0,
    processed_count INTEGER NOT NULL DEFAULT 0,
    failed_count INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT unique_job_batch
        UNIQUE (job_id, batch_number),

    CONSTRAINT valid_batch_counts
        CHECK (
            batch_number > 0
            AND expected_count >= 0
            AND processed_count >= 0
            AND failed_count >= 0
            AND processed_count + failed_count <= expected_count
        )
);

-- ---------------------------------------------------------
-- 6. ITERATION EVENTS
-- ---------------------------------------------------------

CREATE TABLE iteration_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    record_id BIGINT NOT NULL
        REFERENCES iterable_records(record_id),
    job_id BIGINT NOT NULL
        REFERENCES processing_jobs(job_id),
    event_type VARCHAR(50) NOT NULL,
    event_details JSONB NOT NULL DEFAULT '{}'::jsonb,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------
-- 7. PROCESSING AUDIT
-- ---------------------------------------------------------

CREATE TABLE processing_audit (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    record_id BIGINT NOT NULL
        REFERENCES iterable_records(record_id),
    old_status processing_status,
    new_status processing_status NOT NULL,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    database_user TEXT NOT NULL DEFAULT CURRENT_USER
);

-- ---------------------------------------------------------
-- 8. INDEXES
-- ---------------------------------------------------------

CREATE INDEX idx_records_source
    ON iterable_records(source_id);

CREATE INDEX idx_records_status
    ON iterable_records(status);

CREATE INDEX idx_records_job_status
    ON iterable_records(job_id, status);

CREATE INDEX idx_records_value
    ON iterable_records(numeric_value);

CREATE INDEX idx_events_job_time
    ON iteration_events(job_id, occurred_at DESC);

CREATE INDEX idx_payload_gin
    ON iterable_records USING GIN(payload);

CREATE INDEX idx_jobs_created
    ON processing_jobs(created_at DESC);

-- ---------------------------------------------------------
-- 9. AUDIT TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION audit_record_status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO processing_audit (
            record_id,
            old_status,
            new_status
        )
        VALUES (
            NEW.record_id,
            OLD.status,
            NEW.status
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_record_status_audit
AFTER UPDATE OF status
ON iterable_records
FOR EACH ROW
EXECUTE FUNCTION audit_record_status();

-- ---------------------------------------------------------
-- 10. VALIDATION TRIGGER
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_record_job()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    expected_source BIGINT;
BEGIN
    IF NEW.job_id IS NOT NULL THEN
        SELECT source_id
        INTO expected_source
        FROM processing_jobs
        WHERE job_id = NEW.job_id;

        IF expected_source IS NULL THEN
            RAISE EXCEPTION 'Processing job does not exist.';
        END IF;

        IF expected_source <> NEW.source_id THEN
            RAISE EXCEPTION
                'Record source must match processing job source.';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_record_job
BEFORE INSERT OR UPDATE OF job_id, source_id
ON iterable_records
FOR EACH ROW
EXECUTE FUNCTION validate_record_job();

-- ---------------------------------------------------------
-- 11. REGISTER A SOURCE
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION register_iterable_source(
    p_name VARCHAR,
    p_type iterable_kind,
    p_description TEXT,
    p_reusable BOOLEAN,
    p_lazy BOOLEAN
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    new_source_id BIGINT;
BEGIN
    IF p_name IS NULL OR LENGTH(TRIM(p_name)) = 0 THEN
        RAISE EXCEPTION 'Source name is required.';
    END IF;

    IF p_description IS NULL THEN
        RAISE EXCEPTION 'Description is required.';
    END IF;

    INSERT INTO iterable_sources (
        source_name,
        iterable_type,
        description,
        is_reusable,
        is_lazy
    )
    VALUES (
        p_name,
        p_type,
        p_description,
        p_reusable,
        p_lazy
    )
    RETURNING source_id INTO new_source_id;

    RETURN new_source_id;
END;
$$;

-- ---------------------------------------------------------
-- 12. CREATE PROCESSING JOB
-- ---------------------------------------------------------

CREATE OR REPLACE PROCEDURE create_processing_job(
    p_source_id BIGINT,
    p_job_name VARCHAR,
    p_batch_size INTEGER
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM iterable_sources
        WHERE source_id = p_source_id
    ) THEN
        RAISE EXCEPTION 'Unknown iterable source.';
    END IF;

    INSERT INTO processing_jobs (
        source_id,
        job_name,
        batch_size,
        status,
        started_at
    )
    VALUES (
        p_source_id,
        p_job_name,
        p_batch_size,
        'received',
        CURRENT_TIMESTAMP
    );
END;
$$;

-- ---------------------------------------------------------
-- 13. RECORD INGESTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION insert_iterable_record(
    p_source_id BIGINT,
    p_job_id BIGINT,
    p_external_id VARCHAR,
    p_value NUMERIC,
    p_payload JSONB
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    new_record_id BIGINT;
BEGIN
    IF p_external_id IS NULL OR LENGTH(TRIM(p_external_id)) = 0 THEN
        RAISE EXCEPTION 'External ID is required.';
    END IF;

    IF p_value IS NULL OR p_value IN (
        'NaN'::NUMERIC,
        'Infinity'::NUMERIC,
        '-Infinity'::NUMERIC
    ) THEN
        RAISE EXCEPTION 'Numeric value must be finite.';
    END IF;

    INSERT INTO iterable_records (
        source_id,
        job_id,
        external_id,
        numeric_value,
        payload
    )
    VALUES (
        p_source_id,
        p_job_id,
        p_external_id,
        p_value,
        COALESCE(p_payload, '{}'::jsonb)
    )
    RETURNING record_id INTO new_record_id;

    RETURN new_record_id;
END;
$$;

-- ---------------------------------------------------------
-- 14. PROCESS A RECORD
-- ---------------------------------------------------------

CREATE OR REPLACE PROCEDURE process_record(
    p_record_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    current_status processing_status;
    current_job BIGINT;
BEGIN
    SELECT status, job_id
    INTO current_status, current_job
    FROM iterable_records
    WHERE record_id = p_record_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Record does not exist.';
    END IF;

    IF current_status = 'processed' THEN
        RAISE EXCEPTION 'Record is already processed.';
    END IF;

    IF current_status = 'rejected' THEN
        RAISE EXCEPTION 'Rejected records cannot be processed.';
    END IF;

    UPDATE iterable_records
    SET status = 'validated'
    WHERE record_id = p_record_id;

    INSERT INTO iteration_events (
        record_id,
        job_id,
        event_type,
        event_details
    )
    VALUES (
        p_record_id,
        current_job,
        'validation',
        '{"result":"passed"}'::jsonb
    );

    UPDATE iterable_records
    SET status = 'processed'
    WHERE record_id = p_record_id;

    INSERT INTO iteration_events (
        record_id,
        job_id,
        event_type,
        event_details
    )
    VALUES (
        p_record_id,
        current_job,
        'processing',
        '{"result":"completed"}'::jsonb
    );
END;
$$;

-- ---------------------------------------------------------
-- 15. SET-ORIENTED BATCH PROCESSING
-- ---------------------------------------------------------

CREATE OR REPLACE PROCEDURE process_job_batch(
    p_job_id BIGINT,
    p_batch_number INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    affected_count INTEGER;
    expected_records INTEGER;
BEGIN
    IF p_batch_number <= 0 THEN
        RAISE EXCEPTION 'Batch number must be positive.';
    END IF;

    SELECT batch_size
    INTO expected_records
    FROM processing_jobs
    WHERE job_id = p_job_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Job does not exist.';
    END IF;

    INSERT INTO processing_batches (
        job_id,
        batch_number,
        expected_count
    )
    VALUES (
        p_job_id,
        p_batch_number,
        expected_records
    );

    WITH selected_records AS (
        SELECT record_id
        FROM iterable_records
        WHERE job_id = p_job_id
          AND status IN ('received', 'validated')
        ORDER BY record_id
        LIMIT expected_records
        FOR UPDATE
    ),
    updated_records AS (
        UPDATE iterable_records AS target
        SET status = 'processed'
        FROM selected_records AS selected
        WHERE target.record_id = selected.record_id
        RETURNING target.record_id
    )
    INSERT INTO iteration_events (
        record_id,
        job_id,
        event_type,
        event_details
    )
    SELECT
        record_id,
        p_job_id,
        'batch_processing',
        jsonb_build_object('batch_number', p_batch_number)
    FROM updated_records;

    GET DIAGNOSTICS affected_count = ROW_COUNT;

    UPDATE processing_batches
    SET
        processed_count = affected_count,
        expected_count = affected_count
    WHERE job_id = p_job_id
      AND batch_number = p_batch_number;
END;
$$;

-- ---------------------------------------------------------
-- 16. ITERABLE AGGREGATION FUNCTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION analyze_iterable_source(
    p_source_id BIGINT
)
RETURNS TABLE (
    record_count BIGINT,
    total_value NUMERIC,
    average_value NUMERIC,
    minimum_value NUMERIC,
    maximum_value NUMERIC
)
LANGUAGE sql
STABLE
AS $$
    SELECT
        COUNT(*),
        COALESCE(SUM(numeric_value), 0),
        COALESCE(AVG(numeric_value), 0),
        MIN(numeric_value),
        MAX(numeric_value)
    FROM iterable_records
    WHERE source_id = p_source_id
      AND status <> 'rejected';
$$;

-- ---------------------------------------------------------
-- 17. ELIGIBILITY DETERMINATION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION job_eligibility(
    p_job_id BIGINT
)
RETURNS TABLE (
    eligible BOOLEAN,
    pending_count BIGINT,
    rejected_count BIGINT,
    processed_count BIGINT
)
LANGUAGE sql
STABLE
AS $$
    SELECT
        COUNT(*) FILTER (
            WHERE status = 'received'
        ) = 0
        AND COUNT(*) FILTER (
            WHERE status = 'validated'
        ) = 0
        AND COUNT(*) > 0,

        COUNT(*) FILTER (
            WHERE status = 'received'
        ),

        COUNT(*) FILTER (
            WHERE status = 'rejected'
        ),

        COUNT(*) FILTER (
            WHERE status = 'processed'
        )
    FROM iterable_records
    WHERE job_id = p_job_id;
$$;

-- ---------------------------------------------------------
-- 18. REPORTING VIEW
-- ---------------------------------------------------------

CREATE OR REPLACE VIEW iterable_source_report AS
SELECT
    s.source_id,
    s.source_name,
    s.iterable_type,
    s.is_reusable,
    s.is_lazy,
    COUNT(r.record_id) AS total_records,
    COUNT(r.record_id) FILTER (
        WHERE r.status = 'processed'
    ) AS processed_records,
    COUNT(r.record_id) FILTER (
        WHERE r.status = 'rejected'
    ) AS rejected_records,
    COALESCE(SUM(r.numeric_value), 0) AS total_value,
    COALESCE(AVG(r.numeric_value), 0) AS average_value
FROM iterable_sources s
LEFT JOIN iterable_records r
    ON r.source_id = s.source_id
GROUP BY
    s.source_id,
    s.source_name,
    s.iterable_type,
    s.is_reusable,
    s.is_lazy;

-- ---------------------------------------------------------
-- 19. SAMPLE SOURCES
-- ---------------------------------------------------------

INSERT INTO iterable_sources (
    source_name,
    iterable_type,
    description,
    is_reusable,
    is_lazy
)
VALUES
(
    'Customer Numbers',
    'list',
    'Reusable in-memory numeric collection',
    TRUE,
    FALSE
),
(
    'Transaction Stream',
    'generator',
    'Lazy transaction record stream',
    FALSE,
    TRUE
),
(
    'Configuration Mapping',
    'dictionary',
    'Key-value configuration collection',
    TRUE,
    FALSE
),
(
    'Log File Stream',
    'file_stream',
    'Sequential log processing source',
    FALSE,
    TRUE
),
(
    'Custom Numeric Range',
    'custom_iterable',
    'User-defined iterable range',
    TRUE,
    TRUE
);

-- ---------------------------------------------------------
-- 20. SAMPLE JOBS
-- ---------------------------------------------------------

INSERT INTO processing_jobs (
    source_id,
    job_name,
    batch_size,
    status,
    started_at
)
SELECT
    source_id,
    'Sample Processing Job',
    100,
    'received',
    CURRENT_TIMESTAMP
FROM iterable_sources
WHERE source_name = 'Customer Numbers';

INSERT INTO processing_jobs (
    source_id,
    job_name,
    batch_size,
    status,
    started_at
)
SELECT
    source_id,
    'Generator Stream Job',
    50,
    'received',
    CURRENT_TIMESTAMP
FROM iterable_sources
WHERE source_name = 'Transaction Stream';

-- ---------------------------------------------------------
-- 21. SAMPLE RECORDS
-- ---------------------------------------------------------

INSERT INTO iterable_records (
    source_id,
    job_id,
    external_id,
    numeric_value,
    status,
    payload
)
SELECT
    s.source_id,
    j.job_id,
    sample.external_id,
    sample.numeric_value,
    sample.status,
    sample.payload
FROM iterable_sources s
JOIN processing_jobs j
    ON j.source_id = s.source_id
CROSS JOIN (
    VALUES
        ('REC-001', 100.00::NUMERIC, 'received'::processing_status,
         '{"category":"A"}'::jsonb),
        ('REC-002', 200.00::NUMERIC, 'validated'::processing_status,
         '{"category":"B"}'::jsonb),
        ('REC-003', 300.00::NUMERIC, 'processed'::processing_status,
         '{"category":"A"}'::jsonb),
        ('REC-004', 400.00::NUMERIC, 'rejected'::processing_status,
         '{"category":"C"}'::jsonb),
        ('REC-005', 500.00::NUMERIC, 'received'::processing_status,
         '{"category":"B"}'::jsonb)
) AS sample(
    external_id,
    numeric_value,
    status,
    payload
)
WHERE s.source_name = 'Customer Numbers'
  AND j.job_name = 'Sample Processing Job';

-- ---------------------------------------------------------
-- 22. TRANSACTIONAL WORKFLOW EXAMPLE
-- ---------------------------------------------------------

SAVEPOINT before_record_processing;

CALL process_record(
    (
        SELECT record_id
        FROM iterable_records
        WHERE external_id = 'REC-001'
    )
);

RELEASE SAVEPOINT before_record_processing;

-- ---------------------------------------------------------
-- 23. RETRIEVAL QUERIES
-- ---------------------------------------------------------

SELECT
    record_id,
    external_id,
    numeric_value,
    status
FROM iterable_records
ORDER BY record_id;

-- ---------------------------------------------------------
-- 24. VALIDATION QUERIES
-- ---------------------------------------------------------

SELECT
    external_id,
    numeric_value,
    status
FROM iterable_records
WHERE numeric_value < 0
   OR numeric_value IN (
       'NaN'::NUMERIC,
       'Infinity'::NUMERIC,
       '-Infinity'::NUMERIC
   );

-- Duplicate external IDs are prevented by a unique constraint.

-- ---------------------------------------------------------
-- 25. AGGREGATION QUERIES
-- ---------------------------------------------------------

SELECT
    source_id,
    COUNT(*) AS total_records,
    SUM(numeric_value) AS total_value,
    AVG(numeric_value) AS average_value,
    MIN(numeric_value) AS minimum_value,
    MAX(numeric_value) AS maximum_value
FROM iterable_records
GROUP BY source_id;

-- ---------------------------------------------------------
-- 26. EVALUATION QUERIES
-- ---------------------------------------------------------

SELECT *
FROM analyze_iterable_source(
    (
        SELECT source_id
        FROM iterable_sources
        WHERE source_name = 'Customer Numbers'
    )
);

SELECT *
FROM job_eligibility(
    (
        SELECT job_id
        FROM processing_jobs
        WHERE job_name = 'Sample Processing Job'
    )
);

-- ---------------------------------------------------------
-- 27. REPORTING QUERIES
-- ---------------------------------------------------------

SELECT *
FROM iterable_source_report
ORDER BY source_id;

SELECT
    status,
    COUNT(*) AS record_count,
    AVG(numeric_value) AS average_value
FROM iterable_records
GROUP BY status
ORDER BY status;

-- ---------------------------------------------------------
-- 28. JSONB ITERATION AND FILTERING
-- ---------------------------------------------------------

SELECT
    external_id,
    payload ->> 'category' AS category
FROM iterable_records
WHERE payload ? 'category'
ORDER BY external_id;

-- ---------------------------------------------------------
-- 29. AUDIT RETRIEVAL
-- ---------------------------------------------------------

SELECT
    record_id,
    old_status,
    new_status,
    changed_at,
    database_user
FROM processing_audit
ORDER BY changed_at;

-- ---------------------------------------------------------
-- 30. WORKFLOW FAILURE EXAMPLE
-- ---------------------------------------------------------

-- A duplicate record would violate unique_source_record.
-- An invalid batch size would violate valid_batch_size.
-- A record linked to another source's job would fail validation.
-- Reprocessing a completed record raises an exception.

COMMIT;
