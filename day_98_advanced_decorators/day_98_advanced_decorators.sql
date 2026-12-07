/*
 * ADVANCED DECORATORS
 * PostgreSQL 15+
 *
 * Relational model for configurable function-decorator pipelines.
 *
 * The database represents:
 * - Decorator definitions
 * - Decorator configuration
 * - Executable service definitions
 * - Ordered decorator assignments
 * - Service invocations
 * - Invocation-level decorator execution
 * - Validation and authorization decisions
 * - Retry attempts
 * - Timing and audit information
 * - Pipeline evaluation and reporting
 *
 * SQL stores decorator metadata and execution records.
 * Actual executable Python, JavaScript, Java and C++ functions
 * remain in their respective application runtimes.
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS decorator_lab;

SET search_path TO decorator_lab, public;

DROP VIEW IF EXISTS v_execution_report CASCADE;
DROP VIEW IF EXISTS v_pipeline_configuration CASCADE;
DROP FUNCTION IF EXISTS evaluate_pipeline(BIGINT, TEXT, INTEGER) CASCADE;
DROP FUNCTION IF EXISTS record_decorator_execution(
    BIGINT, BIGINT, TEXT, INTEGER, BOOLEAN, TEXT, NUMERIC
) CASCADE;
DROP FUNCTION IF EXISTS register_decorator(
    TEXT, TEXT, TEXT, JSONB, BOOLEAN
) CASCADE;
DROP FUNCTION IF EXISTS validate_pipeline(BIGINT) CASCADE;
DROP FUNCTION IF EXISTS update_invocation_timestamp() CASCADE;

DROP TABLE IF EXISTS decorator_executions CASCADE;
DROP TABLE IF EXISTS service_invocations CASCADE;
DROP TABLE IF EXISTS service_decorators CASCADE;
DROP TABLE IF EXISTS services CASCADE;
DROP TABLE IF EXISTS decorator_definitions CASCADE;
DROP TABLE IF EXISTS application_users CASCADE;

CREATE TABLE application_users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username VARCHAR(80) NOT NULL UNIQUE,
    role_name VARCHAR(40) NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_username
        CHECK (length(trim(username)) >= 3),

    CONSTRAINT valid_role
        CHECK (
            role_name IN (
                'administrator',
                'developer',
                'operator',
                'auditor'
            )
        )
);

CREATE TABLE decorator_definitions (
    decorator_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    decorator_name VARCHAR(100) NOT NULL UNIQUE,
    decorator_type VARCHAR(30) NOT NULL,
    description TEXT NOT NULL,
    default_configuration JSONB NOT NULL DEFAULT '{}',
    enabled BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_decorator_type
        CHECK (
            decorator_type IN (
                'VALIDATION',
                'AUTHORIZATION',
                'RETRY',
                'CACHE',
                'TIMING',
                'AUDIT',
                'RATE_LIMIT',
                'TRANSACTION'
            )
        ),

    CONSTRAINT valid_configuration
        CHECK (jsonb_typeof(default_configuration) = 'object')
);

CREATE TABLE services (
    service_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    service_name VARCHAR(120) NOT NULL UNIQUE,
    runtime VARCHAR(30) NOT NULL,
    service_version VARCHAR(30) NOT NULL,
    owner_user_id BIGINT NOT NULL
        REFERENCES application_users(user_id),
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_runtime
        CHECK (
            runtime IN (
                'PYTHON',
                'JAVASCRIPT',
                'CPP17',
                'JAVA17'
            )
        )
);

CREATE TABLE service_decorators (
    assignment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    service_id BIGINT NOT NULL
        REFERENCES services(service_id) ON DELETE CASCADE,
    decorator_id BIGINT NOT NULL
        REFERENCES decorator_definitions(decorator_id),
    execution_order INTEGER NOT NULL,
    configuration JSONB NOT NULL DEFAULT '{}',
    mandatory BOOLEAN NOT NULL DEFAULT TRUE,
    enabled BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT unique_service_execution_order
        UNIQUE(service_id, execution_order),

    CONSTRAINT valid_execution_order
        CHECK (execution_order > 0),

    CONSTRAINT valid_assignment_configuration
        CHECK (jsonb_typeof(configuration) = 'object')
);

CREATE TABLE service_invocations (
    invocation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    service_id BIGINT NOT NULL REFERENCES services(service_id),
    user_id BIGINT NOT NULL REFERENCES application_users(user_id),
    correlation_id UUID NOT NULL UNIQUE,
    input_payload JSONB NOT NULL DEFAULT '{}',
    output_payload JSONB,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    attempt_count INTEGER NOT NULL DEFAULT 0,
    started_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMPTZ,
    error_message TEXT,

    CONSTRAINT valid_invocation_status
        CHECK (
            status IN (
                'PENDING',
                'RUNNING',
                'SUCCESS',
                'FAILED',
                'REJECTED',
                'TIMEOUT'
            )
        ),

    CONSTRAINT nonnegative_attempts
        CHECK (attempt_count >= 0),

    CONSTRAINT valid_completion_time
        CHECK (
            completed_at IS NULL
            OR completed_at >= started_at
        ),

    CONSTRAINT valid_input_payload
        CHECK (jsonb_typeof(input_payload) = 'object')
);

CREATE TABLE decorator_executions (
    execution_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    invocation_id BIGINT NOT NULL
        REFERENCES service_invocations(invocation_id)
        ON DELETE CASCADE,
    assignment_id BIGINT NOT NULL
        REFERENCES service_decorators(assignment_id),
    execution_attempt INTEGER NOT NULL,
    execution_status VARCHAR(20) NOT NULL,
    duration_ms NUMERIC(14, 3) NOT NULL DEFAULT 0,
    execution_details JSONB NOT NULL DEFAULT '{}',
    error_message TEXT,
    executed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT unique_execution_attempt
        UNIQUE(
            invocation_id,
            assignment_id,
            execution_attempt
        ),

    CONSTRAINT valid_execution_attempt
        CHECK (execution_attempt > 0),

    CONSTRAINT valid_execution_status
        CHECK (
            execution_status IN (
                'SUCCESS',
                'FAILED',
                'SKIPPED',
                'REJECTED'
            )
        ),

    CONSTRAINT valid_duration
        CHECK (duration_ms >= 0),

    CONSTRAINT valid_execution_details
        CHECK (jsonb_typeof(execution_details) = 'object')
);

-- Indexes support service lookup and operational reporting.
CREATE INDEX idx_services_owner
    ON services(owner_user_id);

CREATE INDEX idx_service_decorators_service
    ON service_decorators(service_id, execution_order)
    WHERE enabled = TRUE;

CREATE INDEX idx_invocations_service_status
    ON service_invocations(service_id, status, started_at DESC);

CREATE INDEX idx_invocations_user
    ON service_invocations(user_id, started_at DESC);

CREATE INDEX idx_execution_invocation
    ON decorator_executions(invocation_id, executed_at);

CREATE INDEX idx_execution_status
    ON decorator_executions(execution_status, executed_at DESC);

CREATE INDEX idx_execution_details
    ON decorator_executions USING GIN(execution_details);

-- Update completion timestamp when an invocation changes state.
CREATE OR REPLACE FUNCTION update_invocation_timestamp()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status IN ('SUCCESS', 'FAILED', 'REJECTED', 'TIMEOUT')
       AND NEW.completed_at IS NULL THEN
        NEW.completed_at := CURRENT_TIMESTAMP;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_invocation_completion
BEFORE UPDATE OF status
ON service_invocations
FOR EACH ROW
EXECUTE FUNCTION update_invocation_timestamp();

-- Register decorator definitions with configuration validation.
CREATE OR REPLACE FUNCTION register_decorator(
    p_name TEXT,
    p_type TEXT,
    p_description TEXT,
    p_configuration JSONB,
    p_enabled BOOLEAN DEFAULT TRUE
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    new_id BIGINT;
BEGIN
    IF p_name IS NULL OR length(trim(p_name)) < 3 THEN
        RAISE EXCEPTION 'Decorator name is invalid';
    END IF;

    IF jsonb_typeof(p_configuration) <> 'object' THEN
        RAISE EXCEPTION 'Configuration must be a JSON object';
    END IF;

    INSERT INTO decorator_definitions (
        decorator_name,
        decorator_type,
        description,
        default_configuration,
        enabled
    )
    VALUES (
        p_name,
        upper(p_type),
        p_description,
        p_configuration,
        p_enabled
    )
    RETURNING decorator_id INTO new_id;

    RETURN new_id;
END;
$$;

-- Check pipeline completeness and configuration consistency.
CREATE OR REPLACE FUNCTION validate_pipeline(
    p_service_id BIGINT
)
RETURNS TABLE (
    assignment_id BIGINT,
    decorator_name VARCHAR,
    valid BOOLEAN,
    validation_message TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM services s
        WHERE s.service_id = p_service_id
          AND s.active = TRUE
    ) THEN
        RAISE EXCEPTION 'Active service not found: %', p_service_id;
    END IF;

    RETURN QUERY
    SELECT
        sd.assignment_id,
        dd.decorator_name,
        (
            sd.enabled
            AND dd.enabled
            AND CASE
                WHEN dd.decorator_type = 'RETRY'
                THEN COALESCE(
                    (sd.configuration ->> 'attempts')::INTEGER,
                    1
                ) BETWEEN 1 AND 10

                WHEN dd.decorator_type = 'RATE_LIMIT'
                THEN COALESCE(
                    (sd.configuration ->> 'requests_per_minute')::INTEGER,
                    0
                ) > 0

                WHEN dd.decorator_type = 'CACHE'
                THEN COALESCE(
                    (sd.configuration ->> 'maximum_entries')::INTEGER,
                    0
                ) > 0

                ELSE TRUE
            END
        ) AS valid,
        CASE
            WHEN NOT sd.enabled THEN 'Assignment disabled'
            WHEN NOT dd.enabled THEN 'Decorator disabled'
            WHEN dd.decorator_type = 'RETRY'
                 AND COALESCE(
                     (sd.configuration ->> 'attempts')::INTEGER,
                     1
                 ) NOT BETWEEN 1 AND 10
                THEN 'Invalid retry configuration'
            WHEN dd.decorator_type = 'RATE_LIMIT'
                 AND COALESCE(
                     (sd.configuration ->> 'requests_per_minute')::INTEGER,
                     0
                 ) <= 0
                THEN 'Invalid rate limit'
            WHEN dd.decorator_type = 'CACHE'
                 AND COALESCE(
                     (sd.configuration ->> 'maximum_entries')::INTEGER,
                     0
                 ) <= 0
                THEN 'Invalid cache capacity'
            ELSE 'Configuration valid'
        END::TEXT
    FROM service_decorators sd
    JOIN decorator_definitions dd
        ON dd.decorator_id = sd.decorator_id
    WHERE sd.service_id = p_service_id
    ORDER BY sd.execution_order;
END;
$$;

-- Record one decorator execution with referential validation.
CREATE OR REPLACE FUNCTION record_decorator_execution(
    p_invocation_id BIGINT,
    p_assignment_id BIGINT,
    p_status TEXT,
    p_attempt INTEGER,
    p_success BOOLEAN,
    p_error TEXT,
    p_duration NUMERIC
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    new_execution_id BIGINT;
    normalized_status TEXT;
BEGIN
    IF p_attempt < 1 OR p_duration < 0 THEN
        RAISE EXCEPTION 'Invalid execution parameters';
    END IF;

    IF p_status NOT IN (
        'SUCCESS', 'FAILED', 'SKIPPED', 'REJECTED'
    ) THEN
        RAISE EXCEPTION 'Invalid execution status';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM service_invocations si
        JOIN service_decorators sd
          ON sd.service_id = si.service_id
        WHERE si.invocation_id = p_invocation_id
          AND sd.assignment_id = p_assignment_id
    ) THEN
        RAISE EXCEPTION
            'Assignment does not belong to invocation service';
    END IF;

    normalized_status := upper(p_status);

    INSERT INTO decorator_executions (
        invocation_id,
        assignment_id,
        execution_attempt,
        execution_status,
        duration_ms,
        execution_details,
        error_message
    )
    VALUES (
        p_invocation_id,
        p_assignment_id,
        p_attempt,
        normalized_status,
        p_duration,
        jsonb_build_object('successful', p_success),
        p_error
    )
    RETURNING execution_id INTO new_execution_id;

    RETURN new_execution_id;
END;
$$;

-- Evaluate pipeline configuration and return ordered execution policy.
CREATE OR REPLACE FUNCTION evaluate_pipeline(
    p_service_id BIGINT,
    p_user_role TEXT,
    p_required_reviews INTEGER DEFAULT 0
)
RETURNS TABLE (
    execution_order INTEGER,
    decorator_name VARCHAR,
    decorator_type VARCHAR,
    configuration JSONB,
    eligible BOOLEAN,
    reason TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_required_reviews < 0 THEN
        RAISE EXCEPTION 'Required reviews cannot be negative';
    END IF;

    RETURN QUERY
    SELECT
        sd.execution_order,
        dd.decorator_name,
        dd.decorator_type,
        sd.configuration,
        (
            sd.enabled
            AND dd.enabled
            AND CASE
                WHEN dd.decorator_type = 'AUTHORIZATION'
                THEN p_user_role IN (
                    'administrator',
                    'operator'
                )
                ELSE TRUE
            END
        ) AS eligible,
        CASE
            WHEN NOT sd.enabled
                THEN 'Service assignment disabled'
            WHEN NOT dd.enabled
                THEN 'Decorator definition disabled'
            WHEN dd.decorator_type = 'AUTHORIZATION'
                 AND p_user_role NOT IN (
                     'administrator',
                     'operator'
                 )
                THEN 'Insufficient application role'
            WHEN dd.decorator_type = 'AUDIT'
                THEN 'Audit execution required'
            ELSE 'Eligible'
        END::TEXT
    FROM service_decorators sd
    JOIN decorator_definitions dd
        ON dd.decorator_id = sd.decorator_id
    WHERE sd.service_id = p_service_id
    ORDER BY sd.execution_order;
END;
$$;

-- View: effective ordered decorator pipeline.
CREATE OR REPLACE VIEW v_pipeline_configuration AS
SELECT
    s.service_name,
    s.runtime,
    s.service_version,
    sd.execution_order,
    dd.decorator_name,
    dd.decorator_type,
    sd.configuration,
    sd.mandatory,
    sd.enabled AS assignment_enabled,
    dd.enabled AS definition_enabled
FROM services s
JOIN service_decorators sd
    ON sd.service_id = s.service_id
JOIN decorator_definitions dd
    ON dd.decorator_id = sd.decorator_id;

-- View: execution and failure reporting.
CREATE OR REPLACE VIEW v_execution_report AS
SELECT
    si.invocation_id,
    si.correlation_id,
    s.service_name,
    au.username,
    si.status AS invocation_status,
    si.attempt_count,
    COUNT(de.execution_id) AS decorator_execution_count,
    COUNT(*) FILTER (
        WHERE de.execution_status = 'FAILED'
    ) AS failed_decorator_executions,
    ROUND(
        COALESCE(SUM(de.duration_ms), 0),
        3
    ) AS total_decorator_duration_ms,
    si.started_at,
    si.completed_at
FROM service_invocations si
JOIN services s
    ON s.service_id = si.service_id
JOIN application_users au
    ON au.user_id = si.user_id
LEFT JOIN decorator_executions de
    ON de.invocation_id = si.invocation_id
GROUP BY
    si.invocation_id,
    si.correlation_id,
    s.service_name,
    au.username,
    si.status,
    si.attempt_count,
    si.started_at,
    si.completed_at;

-- ---------------------------------------------------------
-- Sample data
-- ---------------------------------------------------------

INSERT INTO application_users (
    username, role_name
)
VALUES
    ('admin_user', 'administrator'),
    ('developer_user', 'developer'),
    ('release_operator', 'operator'),
    ('audit_user', 'auditor');

INSERT INTO decorator_definitions (
    decorator_name,
    decorator_type,
    description,
    default_configuration
)
VALUES
    (
        'input-validation',
        'VALIDATION',
        'Validates service arguments and business constraints',
        '{"strict": true}'
    ),
    (
        'role-authorization',
        'AUTHORIZATION',
        'Enforces application role permissions',
        '{"required_role": "operator"}'
    ),
    (
        'retry-policy',
        'RETRY',
        'Retries eligible transient failures',
        '{"attempts": 3, "delay_ms": 100, "backoff": 2}'
    ),
    (
        'bounded-cache',
        'CACHE',
        'Stores reusable results within a bounded cache',
        '{"maximum_entries": 128}'
    ),
    (
        'execution-timer',
        'TIMING',
        'Records execution duration',
        '{"unit": "milliseconds"}'
    ),
    (
        'audit-trail',
        'AUDIT',
        'Records service execution events',
        '{"record_success": true, "record_failure": true}'
    ),
    (
        'request-limiter',
        'RATE_LIMIT',
        'Limits requests within a time interval',
        '{"requests_per_minute": 60}'
    ),
    (
        'transaction-boundary',
        'TRANSACTION',
        'Controls transactional execution',
        '{"isolation": "READ COMMITTED"}'
    );

INSERT INTO services (
    service_name,
    runtime,
    service_version,
    owner_user_id
)
SELECT
    'payment-service',
    'PYTHON',
    '2.5.0',
    user_id
FROM application_users
WHERE username = 'admin_user';

INSERT INTO services (
    service_name,
    runtime,
    service_version,
    owner_user_id
)
SELECT
    'inventory-service',
    'JAVA17',
    '1.4.0',
    user_id
FROM application_users
WHERE username = 'developer_user';

INSERT INTO services (
    service_name,
    runtime,
    service_version,
    owner_user_id
)
SELECT
    'reporting-service',
    'JAVASCRIPT',
    '3.0.0',
    user_id
FROM application_users
WHERE username = 'release_operator';

-- Ordered execution: validation -> authorization -> retry
-- -> timing -> audit -> transaction.
INSERT INTO service_decorators (
    service_id,
    decorator_id,
    execution_order,
    configuration,
    mandatory
)
SELECT
    s.service_id,
    d.decorator_id,
    mapping.execution_order,
    mapping.configuration,
    mapping.mandatory
FROM services s
CROSS JOIN (
    VALUES
        ('input-validation', 1,
         '{"strict": true}'::JSONB, TRUE),
        ('role-authorization', 2,
         '{"required_role": "operator"}'::JSONB, TRUE),
        ('retry-policy', 3,
         '{"attempts": 3, "delay_ms": 100}'::JSONB, TRUE),
        ('execution-timer', 4,
         '{"unit": "milliseconds"}'::JSONB, TRUE),
        ('audit-trail', 5,
         '{"record_success": true}'::JSONB, TRUE),
        ('transaction-boundary', 6,
         '{"isolation": "READ COMMITTED"}'::JSONB, TRUE)
) AS mapping(
    decorator_name,
    execution_order,
    configuration,
    mandatory
)
JOIN decorator_definitions d
    ON d.decorator_name = mapping.decorator_name
WHERE s.service_name = 'payment-service';

-- Inventory service uses a separate configuration.
INSERT INTO service_decorators (
    service_id,
    decorator_id,
    execution_order,
    configuration
)
SELECT
    s.service_id,
    d.decorator_id,
    mapping.execution_order,
    mapping.configuration
FROM services s
CROSS JOIN (
    VALUES
        ('input-validation', 1, '{"strict": true}'::JSONB),
        ('bounded-cache', 2, '{"maximum_entries": 256}'::JSONB),
        ('execution-timer', 3, '{"unit": "milliseconds"}'::JSONB),
        ('audit-trail', 4, '{"record_success": true}'::JSONB)
) AS mapping(
    decorator_name,
    execution_order,
    configuration
)
JOIN decorator_definitions d
    ON d.decorator_name = mapping.decorator_name
WHERE s.service_name = 'inventory-service';

-- ---------------------------------------------------------
-- Invocation records
-- ---------------------------------------------------------

INSERT INTO service_invocations (
    service_id,
    user_id,
    correlation_id,
    input_payload,
    status,
    attempt_count,
    completed_at
)
SELECT
    s.service_id,
    u.user_id,
    '11111111-1111-4111-8111-111111111111',
    '{"application": "payment-api", "amount": 5000}',
    'SUCCESS',
    1,
    CURRENT_TIMESTAMP
FROM services s
CROSS JOIN application_users u
WHERE s.service_name = 'payment-service'
  AND u.username = 'release_operator';

INSERT INTO service_invocations (
    service_id,
    user_id,
    correlation_id,
    input_payload,
    status,
    attempt_count,
    error_message,
    completed_at
)
SELECT
    s.service_id,
    u.user_id,
    '22222222-2222-4222-8222-222222222222',
    '{"application": "payment-api", "amount": -500}',
    'REJECTED',
    0,
    'Input validation rejected negative amount',
    CURRENT_TIMESTAMP
FROM services s
CROSS JOIN application_users u
WHERE s.service_name = 'payment-service'
  AND u.username = 'developer_user';

INSERT INTO service_invocations (
    service_id,
    user_id,
    correlation_id,
    input_payload,
    status,
    attempt_count,
    error_message,
    completed_at
)
SELECT
    s.service_id,
    u.user_id,
    '33333333-3333-4333-8333-333333333333',
    '{"application": "payment-api"}',
    'FAILED',
    3,
    'Remote infrastructure unavailable after retries',
    CURRENT_TIMESTAMP
FROM services s
CROSS JOIN application_users u
WHERE s.service_name = 'payment-service'
  AND u.username = 'release_operator';

-- Record execution of the first successful invocation.
INSERT INTO decorator_executions (
    invocation_id,
    assignment_id,
    execution_attempt,
    execution_status,
    duration_ms,
    execution_details
)
SELECT
    si.invocation_id,
    sd.assignment_id,
    1,
    'SUCCESS',
    CASE dd.decorator_type
        WHEN 'VALIDATION' THEN 0.450
        WHEN 'AUTHORIZATION' THEN 0.120
        WHEN 'RETRY' THEN 2.400
        WHEN 'TIMING' THEN 0.030
        WHEN 'AUDIT' THEN 0.250
        WHEN 'TRANSACTION' THEN 1.800
        ELSE 0.100
    END,
    jsonb_build_object(
        'stage', dd.decorator_type,
        'result', 'accepted'
    )
FROM service_invocations si
JOIN services s
    ON s.service_id = si.service_id
JOIN service_decorators sd
    ON sd.service_id = s.service_id
JOIN decorator_definitions dd
    ON dd.decorator_id = sd.decorator_id
WHERE si.correlation_id =
    '11111111-1111-4111-8111-111111111111';

-- Record the failed retry sequence.
INSERT INTO decorator_executions (
    invocation_id,
    assignment_id,
    execution_attempt,
    execution_status,
    duration_ms,
    execution_details,
    error_message
)
SELECT
    si.invocation_id,
    sd.assignment_id,
    attempt_number,
    'FAILED',
    150.000,
    jsonb_build_object(
        'attempt', attempt_number,
        'failure_type', 'TRANSIENT_INFRASTRUCTURE'
    ),
    'Remote infrastructure unavailable'
FROM service_invocations si
JOIN services s
    ON s.service_id = si.service_id
JOIN service_decorators sd
    ON sd.service_id = s.service_id
JOIN decorator_definitions dd
    ON dd.decorator_id = sd.decorator_id
CROSS JOIN generate_series(1, 3) AS attempt_number
WHERE si.correlation_id =
    '33333333-3333-4333-8333-333333333333'
  AND dd.decorator_type = 'RETRY';

-- ---------------------------------------------------------
-- Transactional workflow example
-- ---------------------------------------------------------

DO $$
DECLARE
    invocation_id_value BIGINT;
    assignment_id_value BIGINT;
BEGIN
    SELECT invocation_id
    INTO invocation_id_value
    FROM service_invocations
    WHERE correlation_id =
        '11111111-1111-4111-8111-111111111111';

    SELECT sd.assignment_id
    INTO assignment_id_value
    FROM service_decorators sd
    JOIN services s
        ON s.service_id = sd.service_id
    JOIN decorator_definitions dd
        ON dd.decorator_id = sd.decorator_id
    WHERE s.service_name = 'payment-service'
      AND dd.decorator_type = 'AUDIT';

    IF invocation_id_value IS NULL
       OR assignment_id_value IS NULL THEN
        RAISE EXCEPTION 'Required execution records not found';
    END IF;

    PERFORM record_decorator_execution(
        invocation_id_value,
        assignment_id_value,
        'SUCCESS',
        2,
        TRUE,
        NULL,
        0.350
    );
END;
$$;

COMMIT;

-- ---------------------------------------------------------
-- Retrieval: complete service pipeline
-- ---------------------------------------------------------

SELECT *
FROM v_pipeline_configuration
WHERE service_name = 'payment-service'
ORDER BY execution_order;

-- Validation: verify each configured decorator.
SELECT *
FROM validate_pipeline(
    (SELECT service_id
     FROM services
     WHERE service_name = 'payment-service')
);

-- Evaluation: check the role-dependent pipeline.
SELECT *
FROM evaluate_pipeline(
    (SELECT service_id
     FROM services
     WHERE service_name = 'payment-service'),
    'operator',
    0
);

-- Invocation reporting.
SELECT *
FROM v_execution_report
ORDER BY started_at DESC;

-- Aggregation: execution performance by decorator.
SELECT
    dd.decorator_name,
    dd.decorator_type,
    COUNT(de.execution_id) AS total_executions,
    COUNT(*) FILTER (
        WHERE de.execution_status = 'FAILED'
    ) AS failures,
    ROUND(AVG(de.duration_ms), 3) AS average_duration_ms,
    ROUND(MAX(de.duration_ms), 3) AS maximum_duration_ms
FROM decorator_definitions dd
LEFT JOIN service_decorators sd
    ON sd.decorator_id = dd.decorator_id
LEFT JOIN decorator_executions de
    ON de.assignment_id = sd.assignment_id
GROUP BY
    dd.decorator_id,
    dd.decorator_name,
    dd.decorator_type
ORDER BY total_executions DESC;

-- Failure analysis.
SELECT
    s.service_name,
    dd.decorator_name,
    de.execution_attempt,
    de.error_message,
    de.executed_at
FROM decorator_executions de
JOIN service_invocations si
    ON si.invocation_id = de.invocation_id
JOIN services s
    ON s.service_id = si.service_id
JOIN service_decorators sd
    ON sd.assignment_id = de.assignment_id
JOIN decorator_definitions dd
    ON dd.decorator_id = sd.decorator_id
WHERE de.execution_status = 'FAILED'
ORDER BY de.executed_at DESC;

-- JSONB-based configuration inspection.
SELECT
    s.service_name,
    dd.decorator_name,
    sd.configuration ->> 'attempts' AS retry_attempts,
    sd.configuration ->> 'maximum_entries' AS cache_capacity
FROM services s
JOIN service_decorators sd
    ON sd.service_id = s.service_id
JOIN decorator_definitions dd
    ON dd.decorator_id = sd.decorator_id
WHERE dd.decorator_type IN ('RETRY', 'CACHE');

-- Count successful, failed and rejected invocations.
SELECT
    status,
    COUNT(*) AS invocation_count
FROM service_invocations
GROUP BY status
ORDER BY status;

-- CTE: calculate service-level failure rates.
WITH invocation_statistics AS (
    SELECT
        service_id,
        COUNT(*) AS total_invocations,
        COUNT(*) FILTER (
            WHERE status = 'FAILED'
        ) AS failed_invocations,
        COUNT(*) FILTER (
            WHERE status = 'SUCCESS'
        ) AS successful_invocations
    FROM service_invocations
    GROUP BY service_id
)
SELECT
    s.service_name,
    statistics.total_invocations,
    statistics.successful_invocations,
    statistics.failed_invocations,
    ROUND(
        100.0 * statistics.failed_invocations
        / NULLIF(statistics.total_invocations, 0),
        2
    ) AS failure_percentage
FROM invocation_statistics statistics
JOIN services s
    ON s.service_id = statistics.service_id;

-- Eligibility: identify services with a valid mandatory pipeline.
SELECT
    s.service_name,
    COUNT(sd.assignment_id) AS mandatory_decorators,
    COUNT(sd.assignment_id) FILTER (
        WHERE sd.enabled = FALSE OR dd.enabled = FALSE
    ) AS unavailable_decorators,
    (
        COUNT(sd.assignment_id) FILTER (
            WHERE sd.enabled = FALSE OR dd.enabled = FALSE
        ) = 0
    ) AS pipeline_available
FROM services s
JOIN service_decorators sd
    ON sd.service_id = s.service_id
JOIN decorator_definitions dd
    ON dd.decorator_id = sd.decorator_id
WHERE sd.mandatory = TRUE
GROUP BY s.service_id, s.service_name
ORDER BY s.service_name;

-- Demonstrate a failed validation configuration without
-- corrupting the permanent sample data.
BEGIN;

UPDATE service_decorators
SET configuration = '{"attempts": 25}'
WHERE assignment_id = (
    SELECT sd.assignment_id
    FROM service_decorators sd
    JOIN services s
        ON s.service_id = sd.service_id
    JOIN decorator_definitions dd
        ON dd.decorator_id = sd.decorator_id
    WHERE s.service_name = 'payment-service'
      AND dd.decorator_type = 'RETRY'
);

SELECT *
FROM validate_pipeline(
    (SELECT service_id
     FROM services
     WHERE service_name = 'payment-service')
);

ROLLBACK;

-- Final operational overview.
SELECT
    service_name,
    runtime,
    COUNT(*) AS decorator_count,
    COUNT(*) FILTER (
        WHERE assignment_enabled AND definition_enabled
    ) AS active_decorator_count
FROM v_pipeline_configuration
GROUP BY service_name, runtime
ORDER BY service_name;
