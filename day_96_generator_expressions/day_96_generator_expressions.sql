-- ============================================================
-- GENERATOR EXPRESSIONS
-- PostgreSQL implementation
--
-- PostgreSQL does not implement Python-style generator
-- expressions. SQL set-returning functions, recursive CTEs,
-- cursors, and query execution provide related capabilities.
--
-- This script demonstrates:
-- 1. Lazy row retrieval using cursors.
-- 2. Set-returning functions.
-- 3. Recursive sequence generation.
-- 4. Relational transformations.
-- 5. Filtering and aggregation.
-- 6. JSON record processing.
-- 7. Transactional processing.
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS generator_lab;

SET search_path TO generator_lab, public;

-- ------------------------------------------------------------
-- DOMAIN TABLES
-- ------------------------------------------------------------

CREATE TABLE IF NOT EXISTS employees (
    employee_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_name VARCHAR(120) NOT NULL,
    department VARCHAR(40) NOT NULL,
    salary NUMERIC(14, 2) NOT NULL CHECK (salary >= 0),
    employment_status VARCHAR(20) NOT NULL
        CHECK (employment_status IN ('ACTIVE', 'INACTIVE')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (employee_name, department)
);

CREATE TABLE IF NOT EXISTS transactions (
    transaction_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_id BIGINT REFERENCES employees(employee_id),
    amount NUMERIC(14, 2) NOT NULL CHECK (amount >= 0),
    transaction_status VARCHAR(20) NOT NULL
        CHECK (
            transaction_status IN (
                'APPROVED',
                'PENDING',
                'REJECTED'
            )
        ),
    transaction_date TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS processing_audit (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    operation VARCHAR(100) NOT NULL,
    records_processed BIGINT NOT NULL CHECK (records_processed >= 0),
    execution_time TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_employee_department_status
ON employees(department, employment_status);

CREATE INDEX IF NOT EXISTS idx_transaction_status_date
ON transactions(transaction_status, transaction_date);

CREATE INDEX IF NOT EXISTS idx_transaction_employee
ON transactions(employee_id);

-- ------------------------------------------------------------
-- SAMPLE DATA
-- ------------------------------------------------------------

INSERT INTO employees (
    employee_name,
    department,
    salary,
    employment_status
)
VALUES
    ('Aarav', 'ENGINEERING', 95000, 'ACTIVE'),
    ('Meera', 'FINANCE', 72000, 'ACTIVE'),
    ('Kabir', 'ENGINEERING', 110000, 'ACTIVE'),
    ('Anaya', 'OPERATIONS', 65000, 'ACTIVE'),
    ('Rohan', 'ENGINEERING', 125000, 'INACTIVE')
ON CONFLICT (employee_name, department) DO NOTHING;

INSERT INTO transactions (
    employee_id,
    amount,
    transaction_status
)
SELECT
    employee_id,
    CASE employee_name
        WHEN 'Aarav' THEN 500
        WHEN 'Meera' THEN 1200
        WHEN 'Kabir' THEN 800
        WHEN 'Anaya' THEN 2000
        ELSE 300
    END,
    CASE employee_name
        WHEN 'Meera' THEN 'PENDING'
        WHEN 'Anaya' THEN 'REJECTED'
        ELSE 'APPROVED'
    END
FROM employees
WHERE NOT EXISTS (
    SELECT 1
    FROM transactions
    WHERE transactions.employee_id = employees.employee_id
);

-- ------------------------------------------------------------
-- SET-RETURNING FUNCTION
--
-- Returns generated integer values as rows.
-- The caller can consume a bounded number of results.
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION generate_integer_sequence(
    start_value BIGINT,
    end_value BIGINT,
    increment_value BIGINT DEFAULT 1
)
RETURNS TABLE(generated_value BIGINT)
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    current_value BIGINT := start_value;
BEGIN
    IF increment_value = 0 THEN
        RAISE EXCEPTION 'Increment cannot be zero';
    END IF;

    IF start_value < end_value AND increment_value < 0 THEN
        RAISE EXCEPTION 'Increment direction is invalid';
    END IF;

    IF start_value > end_value AND increment_value > 0 THEN
        RAISE EXCEPTION 'Increment direction is invalid';
    END IF;

    WHILE
        (increment_value > 0 AND current_value <= end_value)
        OR
        (increment_value < 0 AND current_value >= end_value)
    LOOP
        generated_value := current_value;
        RETURN NEXT;

        -- Prevent overflow before calculating the next value.
        IF (
            increment_value > 0
            AND current_value >
                9223372036854775807 - increment_value
        ) OR (
            increment_value < 0
            AND current_value <
                (-9223372036854775807 - 1) - increment_value
        ) THEN
            EXIT;
        END IF;

        current_value := current_value + increment_value;
    END LOOP;
END;
$$;

-- ------------------------------------------------------------
-- LAZY-LIKE FILTERED ROW GENERATION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION active_employee_stream(
    minimum_salary NUMERIC DEFAULT 0
)
RETURNS TABLE (
    employee_id BIGINT,
    employee_name VARCHAR,
    department VARCHAR,
    salary NUMERIC
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF minimum_salary < 0 THEN
        RAISE EXCEPTION 'Minimum salary cannot be negative';
    END IF;

    RETURN QUERY
    SELECT
        e.employee_id,
        e.employee_name,
        e.department,
        e.salary
    FROM employees e
    WHERE e.employment_status = 'ACTIVE'
      AND e.salary >= minimum_salary
    ORDER BY e.employee_id;
END;
$$;

-- ------------------------------------------------------------
-- JSON RECORD GENERATION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION approved_transaction_stream()
RETURNS TABLE (
    transaction_id BIGINT,
    employee_name VARCHAR,
    amount NUMERIC
)
LANGUAGE sql
STABLE
AS $$
    SELECT
        t.transaction_id,
        e.employee_name,
        t.amount
    FROM transactions t
    LEFT JOIN employees e
        ON e.employee_id = t.employee_id
    WHERE t.transaction_status = 'APPROVED'
    ORDER BY t.transaction_id;
$$;

-- ------------------------------------------------------------
-- RECURSIVE CTE: FIBONACCI GENERATION
--
-- Recursive CTE evaluation produces successive rows.
-- A maximum limit prevents unbounded execution.
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION fibonacci_sequence(
    requested_count INTEGER
)
RETURNS TABLE (
    position INTEGER,
    fibonacci_value NUMERIC
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
    IF requested_count < 0 OR requested_count > 1000 THEN
        RAISE EXCEPTION
            'Count must be between 0 and 1000';
    END IF;

    RETURN QUERY
    WITH RECURSIVE sequence AS (
        SELECT
            0 AS position,
            0::NUMERIC AS first_value,
            1::NUMERIC AS second_value

        UNION ALL

        SELECT
            position + 1,
            second_value,
            first_value + second_value
        FROM sequence
        WHERE position + 1 < requested_count
    )
    SELECT
        sequence.position,
        sequence.first_value
    FROM sequence
    ORDER BY sequence.position;
END;
$$;

-- ------------------------------------------------------------
-- PIPELINE AGGREGATION FUNCTION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION department_salary_total(
    selected_department VARCHAR
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(SUM(salary), 0)
    FROM employees
    WHERE department = selected_department
      AND employment_status = 'ACTIVE';
$$;

-- ------------------------------------------------------------
-- PROCESSING AUDIT PROCEDURE
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE record_processing(
    operation_name VARCHAR,
    processed_count BIGINT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF operation_name IS NULL OR BTRIM(operation_name) = '' THEN
        RAISE EXCEPTION 'Operation name is required';
    END IF;

    IF processed_count < 0 THEN
        RAISE EXCEPTION 'Processed count cannot be negative';
    END IF;

    INSERT INTO processing_audit (
        operation,
        records_processed
    )
    VALUES (
        operation_name,
        processed_count
    );
END;
$$;

-- ------------------------------------------------------------
-- DATA VALIDATION TRIGGER
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.amount < 0 THEN
        RAISE EXCEPTION 'Negative transaction amount';
    END IF;

    IF NEW.transaction_status = 'APPROVED'
       AND NEW.amount = 0 THEN
        RAISE EXCEPTION
            'Zero-value transactions cannot be approved';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_transaction
ON transactions;

CREATE TRIGGER trg_validate_transaction
BEFORE INSERT OR UPDATE ON transactions
FOR EACH ROW
EXECUTE FUNCTION validate_transaction();

-- ------------------------------------------------------------
-- REPORTING VIEW
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW active_employee_report AS
SELECT
    department,
    COUNT(*) AS employee_count,
    AVG(salary) AS average_salary,
    SUM(salary) AS total_salary
FROM employees
WHERE employment_status = 'ACTIVE'
GROUP BY department;

-- ------------------------------------------------------------
-- QUERY 1: BASIC GENERATED SEQUENCE
-- ------------------------------------------------------------

SELECT *
FROM generate_integer_sequence(1, 10, 1);

-- ------------------------------------------------------------
-- QUERY 2: BOUNDED SEQUENCE RETRIEVAL
-- ------------------------------------------------------------

SELECT generated_value
FROM generate_integer_sequence(1, 1000000, 1)
LIMIT 10;

-- ------------------------------------------------------------
-- QUERY 3: FILTERED EMPLOYEE STREAM
-- ------------------------------------------------------------

SELECT *
FROM active_employee_stream(90000);

-- ------------------------------------------------------------
-- QUERY 4: TRANSACTION STREAM
-- ------------------------------------------------------------

SELECT *
FROM approved_transaction_stream();

-- ------------------------------------------------------------
-- QUERY 5: FIBONACCI SEQUENCE
-- ------------------------------------------------------------

SELECT *
FROM fibonacci_sequence(15);

-- ------------------------------------------------------------
-- QUERY 6: DEPARTMENT AGGREGATION
-- ------------------------------------------------------------

SELECT
    department,
    department_salary_total(department) AS payroll
FROM (
    SELECT DISTINCT department
    FROM employees
) departments
ORDER BY department;

-- ------------------------------------------------------------
-- QUERY 7: MULTI-STAGE RELATIONAL PIPELINE
--
-- The CTE stages represent logical transformations.
-- The query optimizer can inline eligible CTEs.
-- ------------------------------------------------------------

WITH active_employees AS (
    SELECT *
    FROM employees
    WHERE employment_status = 'ACTIVE'
),
high_earners AS (
    SELECT *
    FROM active_employees
    WHERE salary >= 80000
),
department_totals AS (
    SELECT
        department,
        COUNT(*) AS employee_count,
        SUM(salary) AS payroll
    FROM high_earners
    GROUP BY department
)
SELECT
    department,
    employee_count,
    payroll
FROM department_totals
ORDER BY payroll DESC;

-- ------------------------------------------------------------
-- QUERY 8: TRANSACTION AGGREGATION
-- ------------------------------------------------------------

SELECT
    transaction_status,
    COUNT(*) AS transaction_count,
    SUM(amount) AS total_amount,
    AVG(amount) AS average_amount
FROM transactions
GROUP BY transaction_status
ORDER BY transaction_status;

-- ------------------------------------------------------------
-- QUERY 9: REPORTING VIEW
-- ------------------------------------------------------------

SELECT *
FROM active_employee_report
ORDER BY total_salary DESC;

-- ------------------------------------------------------------
-- QUERY 10: VALIDATION REPORT
-- ------------------------------------------------------------

SELECT
    employee_id,
    employee_name,
    salary,
    CASE
        WHEN salary < 0 THEN 'INVALID_SALARY'
        WHEN employee_status NOT IN ('ACTIVE', 'INACTIVE')
            THEN 'INVALID_STATUS'
        ELSE 'VALID'
    END AS validation_status
FROM employees;

-- ------------------------------------------------------------
-- QUERY 11: JSON RECORD PROCESSING
-- ------------------------------------------------------------

WITH source_data AS (
    SELECT
        '[
            {"id": 1, "amount": 500, "status": "approved"},
            {"id": 2, "amount": 1200, "status": "pending"},
            {"id": 3, "amount": 800, "status": "approved"}
        ]'::JSONB AS payload
),
records AS (
    SELECT jsonb_array_elements(payload) AS record
    FROM source_data
),
filtered AS (
    SELECT
        (record ->> 'id')::BIGINT AS id,
        (record ->> 'amount')::NUMERIC AS amount,
        record ->> 'status' AS status
    FROM records
)
SELECT
    id,
    amount,
    status
FROM filtered
WHERE status = 'approved'
ORDER BY id;

-- ------------------------------------------------------------
-- QUERY 12: CURSOR-BASED ITERATIVE RETRIEVAL
--
-- A cursor allows bounded batches of records to be fetched
-- without constructing a complete application-side result.
-- ------------------------------------------------------------

DO $$
DECLARE
    employee_cursor REFCURSOR;
    employee_record RECORD;
    fetched_count INTEGER := 0;
BEGIN
    OPEN employee_cursor FOR
        SELECT employee_id, employee_name, salary
        FROM employees
        WHERE employment_status = 'ACTIVE'
        ORDER BY employee_id;

    LOOP
        FETCH NEXT FROM employee_cursor INTO employee_record;

        EXIT WHEN NOT FOUND;

        fetched_count := fetched_count + 1;

        RAISE NOTICE
            'Employee: %, salary: %',
            employee_record.employee_name,
            employee_record.salary;

        EXIT WHEN fetched_count >= 3;
    END LOOP;

    CLOSE employee_cursor;

    RAISE NOTICE 'Fetched records: %', fetched_count;
END;
$$;

-- ------------------------------------------------------------
-- QUERY 13: AUDIT PROCEDURE
-- ------------------------------------------------------------

CALL record_processing(
    'EMPLOYEE_STREAM_PROCESSING',
    4
);

-- ------------------------------------------------------------
-- QUERY 14: AUDIT RETRIEVAL
-- ------------------------------------------------------------

SELECT *
FROM processing_audit
ORDER BY execution_time DESC;

-- ------------------------------------------------------------
-- QUERY 15: TRANSACTIONAL WORKFLOW
--
-- Either all processing changes commit or none do.
-- ------------------------------------------------------------

SAVEPOINT before_processing;

INSERT INTO processing_audit (
    operation,
    records_processed
)
SELECT
    'APPROVED_TRANSACTION_AGGREGATION',
    COUNT(*)
FROM transactions
WHERE transaction_status = 'APPROVED';

RELEASE SAVEPOINT before_processing;

COMMIT;

-- ------------------------------------------------------------
-- PERFORMANCE AND EXECUTION INSPECTION
-- ------------------------------------------------------------

EXPLAIN
SELECT *
FROM employees
WHERE department = 'ENGINEERING'
  AND employment_status = 'ACTIVE';

EXPLAIN
SELECT *
FROM transactions
WHERE transaction_status = 'APPROVED'
ORDER BY transaction_date;

-- Reset schema selection.
RESET search_path;
