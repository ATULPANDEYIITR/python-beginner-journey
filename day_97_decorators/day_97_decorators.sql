/*
 * decorators.sql
 *
 * PostgreSQL relational model for a decorator execution platform.
 *
 * The database stores:
 * - Decorator definitions
 * - Decorator versions
 * - Execution pipelines
 * - Pipeline stages
 * - Execution records
 * - Execution events
 * - Retry policies
 * - Authorization policies
 * - Cache statistics
 *
 * Python decorators are executable Python objects.
 * This database stores their metadata, configuration,
 * execution history, and operational governance.
 *
 * Compatible with PostgreSQL 14+
 */

BEGIN;

CREATE SCHEMA IF NOT EXISTS decorator_lab;

SET search_path TO decorator_lab, public;


-- ==========================================================
-- 1. ENUM TYPES
-- ==========================================================

CREATE TYPE decorator_category AS ENUM (
    'LOGGING',
    'TIMING',
    'VALIDATION',
    'AUTHORIZATION',
    'RETRY',
    'CACHING',
    'AUDIT',
    'CUSTOM'
);

CREATE TYPE execution_status AS ENUM (
    'PENDING',
    'RUNNING',
    'SUCCEEDED',
    'FAILED',
    'CANCELLED'
);

CREATE TYPE pipeline_status AS ENUM (
    'ACTIVE',
    'DISABLED',
    'ARCHIVED'
);

CREATE TYPE event_level AS ENUM (
    'INFO',
    'WARNING',
    'ERROR',
    'CRITICAL'
);


-- ==========================================================
-- 2. USERS
-- ==========================================================

CREATE TABLE users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username VARCHAR(100) NOT NULL UNIQUE,
    email VARCHAR(255) NOT NULL UNIQUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_username
        CHECK (length(trim(username)) >= 3)
);


-- ==========================================================
-- 3. ROLES
-- ==========================================================

CREATE TABLE roles (
    role_id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    role_name VARCHAR(50) NOT NULL UNIQUE,
    description TEXT NOT NULL
);

CREATE TABLE user_roles (
    user_id BIGINT NOT NULL REFERENCES users(user_id),
    role_id SMALLINT NOT NULL REFERENCES roles(role_id),

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (user_id, role_id)
);


-- ==========================================================
-- 4. DECORATOR DEFINITIONS
-- ==========================================================

CREATE TABLE decorators (
    decorator_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    decorator_name VARCHAR(100) NOT NULL UNIQUE,

    category decorator_category NOT NULL,

    description TEXT NOT NULL,

    enabled BOOLEAN NOT NULL DEFAULT TRUE,

    created_by BIGINT REFERENCES users(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_decorator_name
        CHECK (length(trim(decorator_name)) > 0)
);


-- ==========================================================
-- 5. DECORATOR VERSIONS
-- ==========================================================

CREATE TABLE decorator_versions (
    version_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    decorator_id BIGINT NOT NULL
        REFERENCES decorators(decorator_id),

    version_number INTEGER NOT NULL,

    configuration JSONB NOT NULL DEFAULT '{}'::jsonb,

    maximum_execution_ms INTEGER NOT NULL DEFAULT 5000,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT positive_version
        CHECK (version_number > 0),

    CONSTRAINT positive_execution_limit
        CHECK (maximum_execution_ms > 0),

    CONSTRAINT valid_configuration
        CHECK (jsonb_typeof(configuration) = 'object'),

    UNIQUE (decorator_id, version_number)
);


-- ==========================================================
-- 6. EXECUTION POLICIES
-- ==========================================================

CREATE TABLE execution_policies (
    policy_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    policy_name VARCHAR(100) NOT NULL UNIQUE,

    maximum_attempts SMALLINT NOT NULL DEFAULT 1,

    retry_delay_ms INTEGER NOT NULL DEFAULT 100,

    exponential_backoff BOOLEAN NOT NULL DEFAULT FALSE,

    maximum_duration_ms INTEGER NOT NULL DEFAULT 30000,

    CONSTRAINT valid_attempt_count
        CHECK (maximum_attempts BETWEEN 1 AND 10),

    CONSTRAINT valid_retry_delay
        CHECK (retry_delay_ms BETWEEN 0 AND 30000),

    CONSTRAINT valid_duration
        CHECK (maximum_duration_ms > 0)
);


-- ==========================================================
-- 7. DECORATOR PIPELINES
-- ==========================================================

CREATE TABLE pipelines (
    pipeline_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    pipeline_name VARCHAR(120) NOT NULL UNIQUE,

    description TEXT NOT NULL,

    status pipeline_status NOT NULL DEFAULT 'ACTIVE',

    execution_policy_id BIGINT
        REFERENCES execution_policies(policy_id),

    created_by BIGINT REFERENCES users(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);


-- ==========================================================
-- 8. PIPELINE STAGES
-- ==========================================================

CREATE TABLE pipeline_stages (
    stage_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    pipeline_id BIGINT NOT NULL
        REFERENCES pipelines(pipeline_id)
        ON DELETE CASCADE,

    decorator_version_id BIGINT NOT NULL
        REFERENCES decorator_versions(version_id),

    stage_order INTEGER NOT NULL,

    enabled BOOLEAN NOT NULL DEFAULT TRUE,

    configuration_override JSONB NOT NULL DEFAULT '{}'::jsonb,

    CONSTRAINT valid_stage_order
        CHECK (stage_order > 0),

    CONSTRAINT valid_stage_override
        CHECK (
            jsonb_typeof(configuration_override) = 'object'
        ),

    UNIQUE (pipeline_id, stage_order)
);


-- ==========================================================
-- 9. EXECUTION RECORDS
-- ==========================================================

CREATE TABLE executions (
    execution_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    pipeline_id BIGINT NOT NULL
        REFERENCES pipelines(pipeline_id),

    initiated_by BIGINT REFERENCES users(user_id),

    status execution_status NOT NULL DEFAULT 'PENDING',

    attempt_number SMALLINT NOT NULL DEFAULT 1,

    input_digest CHAR(64),

    output_digest CHAR(64),

    started_at TIMESTAMPTZ,

    completed_at TIMESTAMPTZ,

    error_message TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_attempt_number
        CHECK (attempt_number BETWEEN 1 AND 10),

    CONSTRAINT valid_input_digest
        CHECK (
            input_digest IS NULL
            OR input_digest ~ '^[0-9a-f]{64}$'
        ),

    CONSTRAINT valid_output_digest
        CHECK (
            output_digest IS NULL
            OR output_digest ~ '^[0-9a-f]{64}$'
        ),

    CONSTRAINT valid_execution_timestamps
        CHECK (
            completed_at IS NULL
            OR started_at IS NULL
            OR completed_at >= started_at
        ),

    CONSTRAINT completed_execution_has_time
        CHECK (
            status NOT IN ('SUCCEEDED', 'FAILED', 'CANCELLED')
            OR completed_at IS NOT NULL
        )
);


-- ==========================================================
-- 10. EXECUTION EVENTS
-- ==========================================================

CREATE TABLE execution_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    execution_id BIGINT NOT NULL
        REFERENCES executions(execution_id)
        ON DELETE CASCADE,

    stage_id BIGINT REFERENCES pipeline_stages(stage_id),

    level event_level NOT NULL DEFAULT 'INFO',

    event_name VARCHAR(100) NOT NULL,

    event_message TEXT NOT NULL,

    occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);


-- ==========================================================
-- 11. CACHE STATISTICS
-- ==========================================================

CREATE TABLE decorator_cache_statistics (
    cache_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    decorator_id BIGINT NOT NULL
        REFERENCES decorators(decorator_id),

    cache_key_digest CHAR(64) NOT NULL,

    hit_count BIGINT NOT NULL DEFAULT 0,

    miss_count BIGINT NOT NULL DEFAULT 0,

    last_accessed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_cache_digest
        CHECK (cache_key_digest ~ '^[0-9a-f]{64}$'),

    CONSTRAINT nonnegative_cache_counts
        CHECK (hit_count >= 0 AND miss_count >= 0),

    UNIQUE (decorator_id, cache_key_digest)
);


-- ==========================================================
-- 12. INDEXES
-- ==========================================================

CREATE INDEX idx_decorators_category
    ON decorators(category);

CREATE INDEX idx_pipeline_stages_order
    ON pipeline_stages(pipeline_id, stage_order);

CREATE INDEX idx_executions_pipeline_created
    ON executions(pipeline_id, created_at DESC);

CREATE INDEX idx_executions_status
    ON executions(status, created_at DESC);

CREATE INDEX idx_execution_events_execution_time
    ON execution_events(execution_id, occurred_at DESC);

CREATE INDEX idx_decorator_versions_decorator
    ON decorator_versions(decorator_id, version_number DESC);


-- ==========================================================
-- 13. VALIDATE PIPELINE STAGES
-- ==========================================================

CREATE OR REPLACE FUNCTION validate_pipeline_stage()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    decorator_enabled BOOLEAN;
BEGIN
    SELECT d.enabled
    INTO decorator_enabled
    FROM decorator_versions dv
    JOIN decorators d
        ON d.decorator_id = dv.decorator_id
    WHERE dv.version_id = NEW.decorator_version_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Decorator version does not exist';
    END IF;

    IF NOT decorator_enabled THEN
        RAISE EXCEPTION 'Disabled decorators cannot enter pipelines';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pipelines p
        WHERE p.pipeline_id = NEW.pipeline_id
          AND p.status = 'ACTIVE'
    ) THEN
        RAISE EXCEPTION 'Pipeline must be active';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_pipeline_stage
BEFORE INSERT OR UPDATE ON pipeline_stages
FOR EACH ROW
EXECUTE FUNCTION validate_pipeline_stage();


-- ==========================================================
-- 14. VALIDATE EXECUTION STATE TRANSITIONS
-- ==========================================================

CREATE OR REPLACE FUNCTION validate_execution_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN

        IF OLD.status IN ('SUCCEEDED', 'FAILED', 'CANCELLED')
           AND NEW.status <> OLD.status THEN

            RAISE EXCEPTION
                'Terminal execution states cannot be changed';
        END IF;

        IF NEW.status = 'RUNNING'
           AND OLD.status <> 'PENDING' THEN

            RAISE EXCEPTION
                'Only pending executions can start';
        END IF;

        IF NEW.status IN ('SUCCEEDED', 'FAILED', 'CANCELLED')
           AND OLD.status <> 'RUNNING' THEN

            RAISE EXCEPTION
                'Only running executions can finish';
        END IF;
    END IF;

    IF NEW.status = 'RUNNING'
       AND NEW.started_at IS NULL THEN

        NEW.started_at := CURRENT_TIMESTAMP;
    END IF;

    IF NEW.status IN ('SUCCEEDED', 'FAILED', 'CANCELLED')
       AND NEW.completed_at IS NULL THEN

        NEW.completed_at := CURRENT_TIMESTAMP;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_execution_transition
BEFORE UPDATE ON executions
FOR EACH ROW
EXECUTE FUNCTION validate_execution_transition();


-- ==========================================================
-- 15. EXECUTION AUDIT TRIGGER
-- ==========================================================

CREATE OR REPLACE FUNCTION record_execution_status_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN

        INSERT INTO execution_events (
            execution_id,
            level,
            event_name,
            event_message
        )
        VALUES (
            NEW.execution_id,
            CASE
                WHEN NEW.status = 'FAILED' THEN 'ERROR'
                ELSE 'INFO'
            END,
            'STATUS_CHANGED',
            OLD.status::TEXT || ' -> ' || NEW.status::TEXT
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_execution_audit
AFTER UPDATE ON executions
FOR EACH ROW
EXECUTE FUNCTION record_execution_status_change();


-- ==========================================================
-- 16. EXECUTION START FUNCTION
-- ==========================================================

CREATE OR REPLACE FUNCTION start_execution(
    requested_pipeline_id BIGINT,
    requested_user_id BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    new_execution_id BIGINT;
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pipelines
        WHERE pipeline_id = requested_pipeline_id
          AND status = 'ACTIVE'
    ) THEN
        RAISE EXCEPTION 'Pipeline is not active';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pipeline_stages
        WHERE pipeline_id = requested_pipeline_id
          AND enabled = TRUE
    ) THEN
        RAISE EXCEPTION 'Pipeline contains no enabled stages';
    END IF;

    IF requested_user_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM users
           WHERE user_id = requested_user_id
             AND active = TRUE
       ) THEN
        RAISE EXCEPTION 'Initiating user is inactive or unknown';
    END IF;

    INSERT INTO executions (
        pipeline_id,
        initiated_by,
        status
    )
    VALUES (
        requested_pipeline_id,
        requested_user_id,
        'PENDING'
    )
    RETURNING execution_id INTO new_execution_id;

    RETURN new_execution_id;
END;
$$;


-- ==========================================================
-- 17. EXECUTION COMPLETION PROCEDURE
-- ==========================================================

CREATE OR REPLACE PROCEDURE complete_execution(
    requested_execution_id BIGINT,
    successful BOOLEAN,
    failure_message TEXT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    current_status execution_status;
BEGIN
    SELECT status
    INTO current_status
    FROM executions
    WHERE execution_id = requested_execution_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Execution not found';
    END IF;

    IF current_status <> 'RUNNING' THEN
        RAISE EXCEPTION 'Execution must be running';
    END IF;

    IF successful THEN
        UPDATE executions
        SET status = 'SUCCEEDED',
            error_message = NULL
        WHERE execution_id = requested_execution_id;
    ELSE
        UPDATE executions
        SET status = 'FAILED',
            error_message = COALESCE(
                failure_message,
                'Execution failed'
            )
        WHERE execution_id = requested_execution_id;
    END IF;
END;
$$;


-- ==========================================================
-- 18. CACHE HIT RATE VIEW
-- ==========================================================

CREATE VIEW decorator_cache_report AS
SELECT
    d.decorator_id,
    d.decorator_name,
    COALESCE(SUM(cs.hit_count), 0) AS total_hits,
    COALESCE(SUM(cs.miss_count), 0) AS total_misses,

    CASE
        WHEN COALESCE(
            SUM(cs.hit_count + cs.miss_count),
            0
        ) = 0 THEN 0

        ELSE ROUND(
            100.0 * SUM(cs.hit_count) /
            NULLIF(
                SUM(cs.hit_count + cs.miss_count),
                0
            ),
            2
        )
    END AS hit_percentage

FROM decorators d
LEFT JOIN decorator_cache_statistics cs
    ON cs.decorator_id = d.decorator_id

GROUP BY d.decorator_id, d.decorator_name;


-- ==========================================================
-- 19. EXECUTION REPORT VIEW
-- ==========================================================

CREATE VIEW execution_report AS
SELECT
    e.execution_id,
    p.pipeline_name,
    e.status,
    e.attempt_number,
    u.username AS initiated_by,
    e.started_at,
    e.completed_at,

    CASE
        WHEN e.started_at IS NOT NULL
         AND e.completed_at IS NOT NULL
        THEN EXTRACT(
            EPOCH FROM (e.completed_at - e.started_at)
        ) * 1000
        ELSE NULL
    END AS duration_ms,

    e.error_message

FROM executions e
JOIN pipelines p
    ON p.pipeline_id = e.pipeline_id
LEFT JOIN users u
    ON u.user_id = e.initiated_by;


-- ==========================================================
-- 20. SAMPLE DATA
-- ==========================================================

INSERT INTO roles (role_name, description)
VALUES
    ('administrator', 'Full system administration'),
    ('developer', 'Decorator and pipeline development'),
    ('auditor', 'Read-only execution auditing');

INSERT INTO users (username, email)
VALUES
    ('system_admin', 'admin@example.org'),
    ('python_developer', 'developer@example.org'),
    ('security_auditor', 'auditor@example.org');

INSERT INTO user_roles (user_id, role_id)
SELECT u.user_id, r.role_id
FROM users u
CROSS JOIN roles r
WHERE
    (u.username = 'system_admin'
        AND r.role_name = 'administrator')
    OR
    (u.username = 'python_developer'
        AND r.role_name = 'developer')
    OR
    (u.username = 'security_auditor'
        AND r.role_name = 'auditor');

INSERT INTO decorators (
    decorator_name,
    category,
    description,
    created_by
)
SELECT
    v.decorator_name,
    v.category::decorator_category,
    v.description,
    u.user_id
FROM (
    VALUES
        ('execution_logger', 'LOGGING',
         'Records function execution events'),

        ('execution_timer', 'TIMING',
         'Measures execution duration'),

        ('input_validator', 'VALIDATION',
         'Validates function arguments'),

        ('role_authorizer', 'AUTHORIZATION',
         'Enforces application role policies'),

        ('retry_handler', 'RETRY',
         'Retries selected failures'),

        ('result_cache', 'CACHING',
         'Caches function results'),

        ('audit_handler', 'AUDIT',
         'Records audit events')
) AS v(decorator_name, category, description)
CROSS JOIN users u
WHERE u.username = 'system_admin';

INSERT INTO decorator_versions (
    decorator_id,
    version_number,
    configuration,
    maximum_execution_ms
)
SELECT
    decorator_id,
    1,
    CASE category
        WHEN 'RETRY' THEN
            '{"attempts": 3, "delay_ms": 100}'::jsonb

        WHEN 'CACHING' THEN
            '{"maximum_entries": 256}'::jsonb

        WHEN 'AUTHORIZATION' THEN
            '{"required_role": "administrator"}'::jsonb

        ELSE '{}'::jsonb
    END,
    5000
FROM decorators;

INSERT INTO execution_policies (
    policy_name,
    maximum_attempts,
    retry_delay_ms,
    exponential_backoff,
    maximum_duration_ms
)
VALUES
    ('standard_policy', 3, 100, TRUE, 30000),
    ('strict_policy', 1, 0, FALSE, 5000);

INSERT INTO pipelines (
    pipeline_name,
    description,
    execution_policy_id,
    created_by
)
SELECT
    'repository_processing',
    'Validates and audits repository operations',
    ep.policy_id,
    u.user_id
FROM execution_policies ep
CROSS JOIN users u
WHERE ep.policy_name = 'standard_policy'
  AND u.username = 'system_admin';

INSERT INTO pipeline_stages (
    pipeline_id,
    decorator_version_id,
    stage_order
)
SELECT
    p.pipeline_id,
    dv.version_id,
    CASE d.decorator_name
        WHEN 'input_validator' THEN 1
        WHEN 'role_authorizer' THEN 2
        WHEN 'execution_logger' THEN 3
        WHEN 'execution_timer' THEN 4
        WHEN 'audit_handler' THEN 5
    END
FROM pipelines p
CROSS JOIN decorators d
JOIN decorator_versions dv
    ON dv.decorator_id = d.decorator_id
WHERE p.pipeline_name = 'repository_processing'
  AND d.decorator_name IN (
      'input_validator',
      'role_authorizer',
      'execution_logger',
      'execution_timer',
      'audit_handler'
  );


-- ==========================================================
-- 21. VALID EXECUTION
-- ==========================================================

DO $$
DECLARE
    new_id BIGINT;
BEGIN
    SELECT start_execution(
        p.pipeline_id,
        u.user_id
    )
    INTO new_id
    FROM pipelines p
    CROSS JOIN users u
    WHERE p.pipeline_name = 'repository_processing'
      AND u.username = 'system_admin';

    UPDATE executions
    SET status = 'RUNNING'
    WHERE execution_id = new_id;

    CALL complete_execution(new_id, TRUE);
END;
$$;


-- ==========================================================
-- 22. FAILED EXECUTION EXAMPLE
-- ==========================================================

DO $$
DECLARE
    new_id BIGINT;
BEGIN
    SELECT start_execution(
        p.pipeline_id,
        u.user_id
    )
    INTO new_id
    FROM pipelines p
    CROSS JOIN users u
    WHERE p.pipeline_name = 'repository_processing'
      AND u.username = 'python_developer';

    UPDATE executions
    SET status = 'RUNNING'
    WHERE execution_id = new_id;

    CALL complete_execution(
        new_id,
        FALSE,
        'Input validation failed'
    );
END;
$$;


-- ==========================================================
-- 23. CACHE SAMPLE RECORDS
-- ==========================================================

INSERT INTO decorator_cache_statistics (
    decorator_id,
    cache_key_digest,
    hit_count,
    miss_count
)
SELECT
    decorator_id,
    repeat('a', 64),
    90,
    10
FROM decorators
WHERE decorator_name = 'result_cache';


-- ==========================================================
-- 24. RETRIEVAL QUERIES
-- ==========================================================

-- Decorator definitions and versions.

SELECT
    d.decorator_name,
    d.category,
    dv.version_number,
    dv.configuration
FROM decorators d
JOIN decorator_versions dv
    ON dv.decorator_id = d.decorator_id
ORDER BY d.decorator_name, dv.version_number;


-- Pipeline execution stages.

SELECT
    p.pipeline_name,
    ps.stage_order,
    d.decorator_name,
    d.category
FROM pipeline_stages ps
JOIN pipelines p
    ON p.pipeline_id = ps.pipeline_id
JOIN decorator_versions dv
    ON dv.version_id = ps.decorator_version_id
JOIN decorators d
    ON d.decorator_id = dv.decorator_id
ORDER BY p.pipeline_name, ps.stage_order;


-- ==========================================================
-- 25. VALIDATION QUERIES
-- ==========================================================

-- Decorators disabled in the registry.

SELECT decorator_name
FROM decorators
WHERE enabled = FALSE;


-- Pipelines without active stages.

SELECT p.pipeline_name
FROM pipelines p
LEFT JOIN pipeline_stages ps
    ON ps.pipeline_id = p.pipeline_id
   AND ps.enabled = TRUE
WHERE p.status = 'ACTIVE'
GROUP BY p.pipeline_id, p.pipeline_name
HAVING COUNT(ps.stage_id) = 0;


-- Executions with recorded errors.

SELECT execution_id, pipeline_id, error_message
FROM executions
WHERE status = 'FAILED';


-- ==========================================================
-- 26. AGGREGATION AND REPORTING
-- ==========================================================

SELECT
    status,
    COUNT(*) AS execution_count
FROM executions
GROUP BY status
ORDER BY status;


SELECT *
FROM execution_report
ORDER BY created_at DESC;


SELECT *
FROM decorator_cache_report
ORDER BY hit_percentage DESC;


-- ==========================================================
-- 27. CTE-BASED PIPELINE ANALYSIS
-- ==========================================================

WITH stage_counts AS (
    SELECT
        pipeline_id,
        COUNT(*) FILTER (
            WHERE enabled = TRUE
        ) AS active_stages,
        COUNT(*) AS total_stages
    FROM pipeline_stages
    GROUP BY pipeline_id
),
execution_counts AS (
    SELECT
        pipeline_id,
        COUNT(*) AS total_executions,
        COUNT(*) FILTER (
            WHERE status = 'SUCCEEDED'
        ) AS successful_executions,
        COUNT(*) FILTER (
            WHERE status = 'FAILED'
        ) AS failed_executions
    FROM executions
    GROUP BY pipeline_id
)
SELECT
    p.pipeline_name,
    COALESCE(sc.active_stages, 0) AS active_stages,
    COALESCE(sc.total_stages, 0) AS total_stages,
    COALESCE(ec.total_executions, 0) AS total_executions,
    COALESCE(ec.successful_executions, 0) AS successful_executions,
    COALESCE(ec.failed_executions, 0) AS failed_executions
FROM pipelines p
LEFT JOIN stage_counts sc
    ON sc.pipeline_id = p.pipeline_id
LEFT JOIN execution_counts ec
    ON ec.pipeline_id = p.pipeline_id;


-- ==========================================================
-- 28. EVENT AUDIT RETRIEVAL
-- ==========================================================

SELECT
    e.execution_id,
    ev.level,
    ev.event_name,
    ev.event_message,
    ev.occurred_at
FROM execution_events ev
JOIN executions e
    ON e.execution_id = ev.execution_id
ORDER BY ev.occurred_at DESC;


-- ==========================================================
-- 29. TRANSACTIONAL CACHE UPDATE
-- ==========================================================

-- Demonstrates an atomic cache counter update.

DO $$
DECLARE
    target_cache_id BIGINT;
BEGIN
    SELECT cache_id
    INTO target_cache_id
    FROM decorator_cache_statistics
    WHERE cache_key_digest = repeat('a', 64)
    FOR UPDATE;

    IF FOUND THEN
        UPDATE decorator_cache_statistics
        SET hit_count = hit_count + 1,
            last_accessed_at = CURRENT_TIMESTAMP
        WHERE cache_id = target_cache_id;
    END IF;
END;
$$;


-- ==========================================================
-- 30. EXECUTION ELIGIBILITY
-- ==========================================================

CREATE OR REPLACE FUNCTION pipeline_is_executable(
    requested_pipeline_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
    SELECT
        EXISTS (
            SELECT 1
            FROM pipelines p
            WHERE p.pipeline_id = requested_pipeline_id
              AND p.status = 'ACTIVE'
        )
        AND EXISTS (
            SELECT 1
            FROM pipeline_stages ps
            JOIN decorator_versions dv
                ON dv.version_id = ps.decorator_version_id
            JOIN decorators d
                ON d.decorator_id = dv.decorator_id
            WHERE ps.pipeline_id = requested_pipeline_id
              AND ps.enabled = TRUE
              AND d.enabled = TRUE
        );
$$;

SELECT
    pipeline_name,
    pipeline_is_executable(pipeline_id) AS executable
FROM pipelines;


COMMIT;

-- Production considerations:
-- 1. Grant application roles only the required permissions.
-- 2. Store secrets outside decorator configurations.
-- 3. Avoid storing raw sensitive function arguments.
-- 4. Use digest values rather than confidential cache keys.
-- 5. Partition high-volume execution_events by time when justified.
-- 6. Keep execution state changes inside transactions.
-- 7. Monitor indexes and execution plans as data volume grows.
