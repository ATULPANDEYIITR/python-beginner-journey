-- ============================================================
-- CONTEXT MANAGERS: POSTGRESQL RESOURCE LIFECYCLE MODEL
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS context_lab;

SET search_path TO context_lab, public;

-- ============================================================
-- 1. ENUMERATED DOMAIN STATES
-- ============================================================

CREATE TYPE resource_state AS ENUM (
    'NEW',
    'OPEN',
    'CLOSED',
    'FAILED'
);

CREATE TYPE scope_state AS ENUM (
    'ACTIVE',
    'COMMITTED',
    'ROLLED_BACK',
    'FAILED'
);

CREATE TYPE resource_type AS ENUM (
    'DATABASE',
    'FILE',
    'NETWORK',
    'LOCK',
    'TEMPORARY_STORAGE',
    'TRANSACTION'
);

CREATE TYPE event_type AS ENUM (
    'CREATED',
    'OPENED',
    'OPERATION',
    'COMMITTED',
    'ROLLED_BACK',
    'CLOSED',
    'FAILED'
);

-- ============================================================
-- 2. APPLICATION IDENTITIES
-- ============================================================

CREATE TABLE application_users (
    user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username VARCHAR(100) NOT NULL UNIQUE,
    role_name VARCHAR(50) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_username
        CHECK (length(trim(username)) >= 3)
);

INSERT INTO application_users (username, role_name)
VALUES
    ('administrator', 'ADMIN'),
    ('developer', 'DEVELOPER'),
    ('operator', 'OPERATOR'),
    ('auditor', 'AUDITOR');

-- ============================================================
-- 3. RESOURCE REGISTRY
-- ============================================================

CREATE TABLE managed_resources (
    resource_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    resource_name VARCHAR(150) NOT NULL,
    resource_kind resource_type NOT NULL,
    state resource_state NOT NULL DEFAULT 'NEW',
    owner_id BIGINT NOT NULL REFERENCES application_users(user_id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    opened_at TIMESTAMPTZ,
    closed_at TIMESTAMPTZ,

    CONSTRAINT unique_resource_name UNIQUE (resource_name),

    CONSTRAINT valid_resource_timestamps CHECK (
        (state = 'NEW' AND opened_at IS NULL AND closed_at IS NULL)
        OR
        (state = 'OPEN' AND opened_at IS NOT NULL AND closed_at IS NULL)
        OR
        (state IN ('CLOSED', 'FAILED') AND closed_at IS NOT NULL)
    )
);

CREATE INDEX idx_resources_owner
ON managed_resources(owner_id);

CREATE INDEX idx_resources_state
ON managed_resources(state);

CREATE INDEX idx_resources_type_state
ON managed_resources(resource_kind, state);

INSERT INTO managed_resources (
    resource_name,
    resource_kind,
    owner_id
)
SELECT 'production_database', 'DATABASE', user_id
FROM application_users WHERE username = 'administrator';

INSERT INTO managed_resources (
    resource_name,
    resource_kind,
    owner_id
)
SELECT 'temporary_report_storage', 'TEMPORARY_STORAGE', user_id
FROM application_users WHERE username = 'developer';

INSERT INTO managed_resources (
    resource_name,
    resource_kind,
    owner_id
)
SELECT 'application_network', 'NETWORK', user_id
FROM application_users WHERE username = 'operator';

-- ============================================================
-- 4. CONTEXT SCOPE
-- ============================================================

CREATE TABLE execution_scopes (
    scope_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    scope_name VARCHAR(150) NOT NULL,
    owner_id BIGINT NOT NULL REFERENCES application_users(user_id),
    state scope_state NOT NULL DEFAULT 'ACTIVE',
    started_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TIMESTAMPTZ,
    timeout_seconds INTEGER NOT NULL DEFAULT 300,
    error_message TEXT,

    CONSTRAINT valid_scope_timeout
        CHECK (timeout_seconds BETWEEN 1 AND 86400),

    CONSTRAINT valid_scope_completion CHECK (
        (state = 'ACTIVE' AND finished_at IS NULL)
        OR
        (state <> 'ACTIVE' AND finished_at IS NOT NULL)
    )
);

CREATE INDEX idx_scopes_owner_state
ON execution_scopes(owner_id, state);

CREATE INDEX idx_scopes_started_at
ON execution_scopes(started_at DESC);

-- ============================================================
-- 5. SCOPE RESOURCE ASSOCIATIONS
-- ============================================================

CREATE TABLE scope_resources (
    scope_id BIGINT NOT NULL
        REFERENCES execution_scopes(scope_id),

    resource_id BIGINT NOT NULL
        REFERENCES managed_resources(resource_id),

    acquired_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    released_at TIMESTAMPTZ,

    PRIMARY KEY (scope_id, resource_id),

    CONSTRAINT valid_resource_release
        CHECK (released_at IS NULL OR released_at >= acquired_at)
);

CREATE INDEX idx_scope_resources_resource
ON scope_resources(resource_id);

CREATE INDEX idx_active_scope_resources
ON scope_resources(resource_id)
WHERE released_at IS NULL;

-- ============================================================
-- 6. RESOURCE OPERATIONS
-- ============================================================

CREATE TABLE resource_operations (
    operation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    scope_id BIGINT NOT NULL,
    resource_id BIGINT NOT NULL,
    actor_id BIGINT NOT NULL REFERENCES application_users(user_id),
    operation_name VARCHAR(100) NOT NULL,
    operation_details JSONB NOT NULL DEFAULT '{}'::JSONB,
    succeeded BOOLEAN NOT NULL DEFAULT TRUE,
    executed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (scope_id, resource_id)
        REFERENCES scope_resources(scope_id, resource_id),

    CONSTRAINT valid_operation_name
        CHECK (length(trim(operation_name)) > 0)
);

CREATE INDEX idx_operations_scope_time
ON resource_operations(scope_id, executed_at DESC);

CREATE INDEX idx_operations_resource
ON resource_operations(resource_id, executed_at DESC);

CREATE INDEX idx_operations_details
ON resource_operations USING GIN(operation_details);

-- ============================================================
-- 7. AUDIT EVENTS
-- ============================================================

CREATE TABLE scope_audit_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    scope_id BIGINT REFERENCES execution_scopes(scope_id),
    resource_id BIGINT REFERENCES managed_resources(resource_id),
    actor_id BIGINT REFERENCES application_users(user_id),
    event event_type NOT NULL,
    description TEXT NOT NULL,
    event_time TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    metadata JSONB NOT NULL DEFAULT '{}'::JSONB
);

CREATE INDEX idx_audit_scope_time
ON scope_audit_events(scope_id, event_time DESC);

CREATE INDEX idx_audit_event_type
ON scope_audit_events(event);

-- ============================================================
-- 8. RESOURCE STATE VALIDATION
-- ============================================================

CREATE OR REPLACE FUNCTION validate_resource_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.state = OLD.state THEN
        RETURN NEW;
    END IF;

    IF OLD.state = 'NEW' AND NEW.state = 'OPEN' THEN
        NEW.opened_at := CURRENT_TIMESTAMP;

    ELSIF OLD.state = 'OPEN'
          AND NEW.state IN ('CLOSED', 'FAILED') THEN
        NEW.closed_at := CURRENT_TIMESTAMP;

    ELSE
        RAISE EXCEPTION
            'Invalid resource transition: % -> %',
            OLD.state,
            NEW.state;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_resource_transition
BEFORE UPDATE OF state ON managed_resources
FOR EACH ROW
EXECUTE FUNCTION validate_resource_transition();

-- ============================================================
-- 9. SCOPE STATE VALIDATION
-- ============================================================

CREATE OR REPLACE FUNCTION validate_scope_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.state = OLD.state THEN
        RETURN NEW;
    END IF;

    IF OLD.state <> 'ACTIVE' THEN
        RAISE EXCEPTION 'Completed scopes cannot be reopened';
    END IF;

    IF NEW.state NOT IN ('COMMITTED', 'ROLLED_BACK', 'FAILED') THEN
        RAISE EXCEPTION 'Invalid scope transition';
    END IF;

    NEW.finished_at := CURRENT_TIMESTAMP;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_scope_transition
BEFORE UPDATE OF state ON execution_scopes
FOR EACH ROW
EXECUTE FUNCTION validate_scope_transition();

-- ============================================================
-- 10. AUTOMATIC AUDIT GENERATION
-- ============================================================

CREATE OR REPLACE FUNCTION audit_resource_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    resolved_event event_type;
BEGIN
    IF NEW.state = 'OPEN' THEN
        resolved_event := 'OPENED';
    ELSIF NEW.state = 'CLOSED' THEN
        resolved_event := 'CLOSED';
    ELSIF NEW.state = 'FAILED' THEN
        resolved_event := 'FAILED';
    ELSE
        RETURN NEW;
    END IF;

    INSERT INTO scope_audit_events (
        resource_id,
        actor_id,
        event,
        description
    )
    VALUES (
        NEW.resource_id,
        NEW.owner_id,
        resolved_event,
        'Resource state changed to ' || NEW.state
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_resource_audit
AFTER UPDATE OF state ON managed_resources
FOR EACH ROW
WHEN (OLD.state IS DISTINCT FROM NEW.state)
EXECUTE FUNCTION audit_resource_change();

-- ============================================================
-- 11. RESOURCE ACQUISITION FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION acquire_resource(
    p_scope_id BIGINT,
    p_resource_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_scope_state scope_state;
    v_resource_state resource_state;
BEGIN
    SELECT state
    INTO v_scope_state
    FROM execution_scopes
    WHERE scope_id = p_scope_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Scope % does not exist', p_scope_id;
    END IF;

    IF v_scope_state <> 'ACTIVE' THEN
        RAISE EXCEPTION 'Scope is not active';
    END IF;

    SELECT state
    INTO v_resource_state
    FROM managed_resources
    WHERE resource_id = p_resource_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Resource % does not exist', p_resource_id;
    END IF;

    IF v_resource_state = 'NEW' THEN
        UPDATE managed_resources
        SET state = 'OPEN'
        WHERE resource_id = p_resource_id;

    ELSIF v_resource_state <> 'OPEN' THEN
        RAISE EXCEPTION 'Resource cannot be acquired from state %',
            v_resource_state;
    END IF;

    INSERT INTO scope_resources(scope_id, resource_id)
    VALUES (p_scope_id, p_resource_id);
END;
$$;

-- ============================================================
-- 12. RESOURCE RELEASE FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION release_resource(
    p_scope_id BIGINT,
    p_resource_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_updated INTEGER;
BEGIN
    UPDATE scope_resources
    SET released_at = CURRENT_TIMESTAMP
    WHERE scope_id = p_scope_id
      AND resource_id = p_resource_id
      AND released_at IS NULL;

    GET DIAGNOSTICS v_updated = ROW_COUNT;

    IF v_updated = 0 THEN
        RAISE EXCEPTION 'Resource is not actively acquired by this scope';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM scope_resources
        WHERE resource_id = p_resource_id
          AND released_at IS NULL
    ) THEN
        UPDATE managed_resources
        SET state = 'CLOSED'
        WHERE resource_id = p_resource_id
          AND state = 'OPEN';
    END IF;
END;
$$;

-- ============================================================
-- 13. SCOPE FINALIZATION PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE finalize_scope(
    p_scope_id BIGINT,
    p_final_state scope_state
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_scope_state scope_state;
    v_resource RECORD;
BEGIN
    IF p_final_state NOT IN ('COMMITTED', 'ROLLED_BACK', 'FAILED') THEN
        RAISE EXCEPTION 'Invalid final scope state';
    END IF;

    SELECT state
    INTO v_scope_state
    FROM execution_scopes
    WHERE scope_id = p_scope_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Scope does not exist';
    END IF;

    IF v_scope_state <> 'ACTIVE' THEN
        RAISE EXCEPTION 'Scope has already completed';
    END IF;

    -- Release resources in reverse acquisition order.
    FOR v_resource IN
        SELECT resource_id
        FROM scope_resources
        WHERE scope_id = p_scope_id
          AND released_at IS NULL
        ORDER BY acquired_at DESC, resource_id DESC
    LOOP
        PERFORM release_resource(p_scope_id, v_resource.resource_id);
    END LOOP;

    UPDATE execution_scopes
    SET state = p_final_state,
        error_message = CASE
            WHEN p_final_state = 'FAILED'
                THEN 'Scope terminated with an error'
            ELSE NULL
        END
    WHERE scope_id = p_scope_id;
END;
$$;

-- ============================================================
-- 14. CREATE EXECUTION SCOPES
-- ============================================================

INSERT INTO execution_scopes (
    scope_name,
    owner_id,
    timeout_seconds
)
SELECT
    'database_processing',
    user_id,
    120
FROM application_users
WHERE username = 'administrator';

INSERT INTO execution_scopes (
    scope_name,
    owner_id,
    timeout_seconds
)
SELECT
    'report_generation',
    user_id,
    300
FROM application_users
WHERE username = 'developer';

INSERT INTO execution_scopes (
    scope_name,
    owner_id,
    timeout_seconds
)
SELECT
    'failed_execution_simulation',
    user_id,
    30
FROM application_users
WHERE username = 'operator';

-- ============================================================
-- 15. VALID RESOURCE ACQUISITION
-- ============================================================

DO $$
DECLARE
    v_scope BIGINT;
    v_database BIGINT;
    v_storage BIGINT;
BEGIN
    SELECT scope_id INTO v_scope
    FROM execution_scopes
    WHERE scope_name = 'database_processing';

    SELECT resource_id INTO v_database
    FROM managed_resources
    WHERE resource_name = 'production_database';

    SELECT resource_id INTO v_storage
    FROM managed_resources
    WHERE resource_name = 'temporary_report_storage';

    PERFORM acquire_resource(v_scope, v_database);
    PERFORM acquire_resource(v_scope, v_storage);

    INSERT INTO resource_operations (
        scope_id,
        resource_id,
        actor_id,
        operation_name,
        operation_details
    )
    SELECT
        v_scope,
        v_database,
        owner_id,
        'SELECT',
        '{"query_type":"read","rows":25}'::JSONB
    FROM managed_resources
    WHERE resource_id = v_database;

    INSERT INTO resource_operations (
        scope_id,
        resource_id,
        actor_id,
        operation_name,
        operation_details
    )
    SELECT
        v_scope,
        v_storage,
        owner_id,
        'WRITE_REPORT',
        '{"format":"text","temporary":true}'::JSONB
    FROM managed_resources
    WHERE resource_id = v_storage;

    PERFORM finalize_scope(v_scope, 'COMMITTED');
END;
$$;

-- ============================================================
-- 16. ROLLBACK SCENARIO
-- ============================================================

DO $$
DECLARE
    v_scope BIGINT;
    v_resource BIGINT;
BEGIN
    SELECT scope_id INTO v_scope
    FROM execution_scopes
    WHERE scope_name = 'report_generation';

    SELECT resource_id INTO v_resource
    FROM managed_resources
    WHERE resource_name = 'temporary_report_storage';

    PERFORM acquire_resource(v_scope, v_resource);

    INSERT INTO resource_operations (
        scope_id,
        resource_id,
        actor_id,
        operation_name,
        succeeded
    )
    SELECT
        v_scope,
        v_resource,
        owner_id,
        'GENERATE_REPORT',
        TRUE
    FROM managed_resources
    WHERE resource_id = v_resource;

    PERFORM finalize_scope(v_scope, 'ROLLED_BACK');
END;
$$;

-- ============================================================
-- 17. FAILED EXECUTION SCENARIO
-- ============================================================

DO $$
DECLARE
    v_scope BIGINT;
    v_resource BIGINT;
BEGIN
    SELECT scope_id INTO v_scope
    FROM execution_scopes
    WHERE scope_name = 'failed_execution_simulation';

    SELECT resource_id INTO v_resource
    FROM managed_resources
    WHERE resource_name = 'application_network';

    PERFORM acquire_resource(v_scope, v_resource);

    INSERT INTO resource_operations (
        scope_id,
        resource_id,
        actor_id,
        operation_name,
        succeeded
    )
    SELECT
        v_scope,
        v_resource,
        owner_id,
        'NETWORK_REQUEST',
        FALSE
    FROM managed_resources
    WHERE resource_id = v_resource;

    PERFORM finalize_scope(v_scope, 'FAILED');
END;
$$;

-- ============================================================
-- 18. OPERATIONAL VIEWS
-- ============================================================

CREATE OR REPLACE VIEW active_execution_resources AS
SELECT
    s.scope_id,
    s.scope_name,
    s.state AS scope_state,
    r.resource_id,
    r.resource_name,
    r.resource_kind,
    sr.acquired_at
FROM execution_scopes s
JOIN scope_resources sr
    ON sr.scope_id = s.scope_id
JOIN managed_resources r
    ON r.resource_id = sr.resource_id
WHERE sr.released_at IS NULL;

CREATE OR REPLACE VIEW resource_lifecycle_report AS
SELECT
    r.resource_id,
    r.resource_name,
    r.resource_kind,
    r.state,
    r.created_at,
    r.opened_at,
    r.closed_at,
    COUNT(DISTINCT sr.scope_id) AS scope_count,
    COUNT(DISTINCT op.operation_id) AS operation_count
FROM managed_resources r
LEFT JOIN scope_resources sr
    ON sr.resource_id = r.resource_id
LEFT JOIN resource_operations op
    ON op.resource_id = r.resource_id
GROUP BY
    r.resource_id,
    r.resource_name,
    r.resource_kind,
    r.state,
    r.created_at,
    r.opened_at,
    r.closed_at;

CREATE OR REPLACE VIEW scope_execution_summary AS
SELECT
    s.scope_id,
    s.scope_name,
    s.state,
    s.started_at,
    s.finished_at,
    s.timeout_seconds,
    COUNT(DISTINCT sr.resource_id) AS resources_acquired,
    COUNT(DISTINCT op.operation_id) AS total_operations,
    COUNT(op.operation_id)
        FILTER (WHERE NOT op.succeeded) AS failed_operations
FROM execution_scopes s
LEFT JOIN scope_resources sr
    ON sr.scope_id = s.scope_id
LEFT JOIN resource_operations op
    ON op.scope_id = s.scope_id
GROUP BY
    s.scope_id,
    s.scope_name,
    s.state,
    s.started_at,
    s.finished_at,
    s.timeout_seconds;

-- ============================================================
-- 19. RETRIEVAL QUERIES
-- ============================================================

SELECT *
FROM managed_resources
ORDER BY resource_id;

SELECT *
FROM execution_scopes
ORDER BY started_at DESC;

SELECT *
FROM resource_operations
ORDER BY executed_at DESC;

SELECT *
FROM scope_audit_events
ORDER BY event_time DESC;

-- ============================================================
-- 20. ACTIVE RESOURCE VALIDATION
-- ============================================================

SELECT
    resource_id,
    resource_name,
    state
FROM managed_resources
WHERE state = 'OPEN';

SELECT
    s.scope_name,
    r.resource_name,
    sr.acquired_at
FROM active_execution_resources AS active
JOIN execution_scopes s
    ON s.scope_id = active.scope_id
JOIN managed_resources r
    ON r.resource_id = active.resource_id
JOIN scope_resources sr
    ON sr.scope_id = active.scope_id
   AND sr.resource_id = active.resource_id;

-- ============================================================
-- 21. AGGREGATION AND PERFORMANCE ANALYSIS
-- ============================================================

SELECT
    resource_kind,
    state,
    COUNT(*) AS resource_count
FROM managed_resources
GROUP BY resource_kind, state
ORDER BY resource_kind, state;

SELECT
    state,
    COUNT(*) AS scope_count,
    AVG(
        EXTRACT(EPOCH FROM (finished_at - started_at))
    ) AS average_duration_seconds
FROM execution_scopes
WHERE finished_at IS NOT NULL
GROUP BY state;

SELECT
    operation_name,
    COUNT(*) AS execution_count,
    COUNT(*) FILTER (WHERE succeeded) AS successful_count,
    COUNT(*) FILTER (WHERE NOT succeeded) AS failed_count
FROM resource_operations
GROUP BY operation_name
ORDER BY execution_count DESC;

-- ============================================================
-- 22. CTE-BASED RESOURCE UTILIZATION
-- ============================================================

WITH resource_usage AS (
    SELECT
        resource_id,
        COUNT(*) AS total_acquisitions,
        COUNT(*) FILTER (
            WHERE released_at IS NOT NULL
        ) AS completed_acquisitions,
        COUNT(*) FILTER (
            WHERE released_at IS NULL
        ) AS active_acquisitions
    FROM scope_resources
    GROUP BY resource_id
)
SELECT
    r.resource_name,
    COALESCE(u.total_acquisitions, 0) AS total_acquisitions,
    COALESCE(u.completed_acquisitions, 0) AS completed_acquisitions,
    COALESCE(u.active_acquisitions, 0) AS active_acquisitions
FROM managed_resources r
LEFT JOIN resource_usage u
    ON u.resource_id = r.resource_id
ORDER BY r.resource_name;

-- ============================================================
-- 23. SCOPE ELIGIBILITY AND TIMEOUT EVALUATION
-- ============================================================

SELECT
    scope_id,
    scope_name,
    state,
    CASE
        WHEN state <> 'ACTIVE' THEN 'COMPLETED'
        WHEN started_at + timeout_seconds * INTERVAL '1 second'
             < CURRENT_TIMESTAMP THEN 'TIMEOUT_EXCEEDED'
        ELSE 'WITHIN_LIMIT'
    END AS execution_eligibility
FROM execution_scopes;

-- ============================================================
-- 24. TRANSACTIONAL FAILURE DEMONSTRATION
-- ============================================================

DO $$
DECLARE
    v_scope BIGINT;
BEGIN
    SELECT scope_id INTO v_scope
    FROM execution_scopes
    WHERE scope_name = 'database_processing';

    BEGIN
        INSERT INTO resource_operations (
            scope_id,
            resource_id,
            actor_id,
            operation_name
        )
        VALUES (
            v_scope,
            -999,
            1,
            'INVALID_OPERATION'
        );
    EXCEPTION
        WHEN foreign_key_violation THEN
            RAISE NOTICE
                'Invalid operation rejected by foreign key enforcement';
    END;
END;
$$;

-- ============================================================
-- 25. RESOURCE LEAK DETECTION
-- ============================================================

SELECT
    r.resource_id,
    r.resource_name,
    s.scope_name,
    s.started_at,
    s.timeout_seconds,
    CURRENT_TIMESTAMP - s.started_at AS elapsed_duration
FROM scope_resources sr
JOIN execution_scopes s
    ON s.scope_id = sr.scope_id
JOIN managed_resources r
    ON r.resource_id = sr.resource_id
WHERE sr.released_at IS NULL
  AND s.state = 'ACTIVE';

-- ============================================================
-- 26. AUDIT REPORT
-- ============================================================

SELECT
    u.username,
    e.event,
    e.description,
    e.event_time,
    r.resource_name,
    s.scope_name
FROM scope_audit_events e
LEFT JOIN application_users u
    ON u.user_id = e.actor_id
LEFT JOIN managed_resources r
    ON r.resource_id = e.resource_id
LEFT JOIN execution_scopes s
    ON s.scope_id = e.scope_id
ORDER BY e.event_time DESC;

-- ============================================================
-- 27. DATABASE INTEGRITY CHECKS
-- ============================================================

SELECT
    r.resource_name,
    r.state,
    COUNT(*) FILTER (
        WHERE sr.released_at IS NULL
    ) AS unreleased_scope_count
FROM managed_resources r
LEFT JOIN scope_resources sr
    ON sr.resource_id = r.resource_id
GROUP BY r.resource_id, r.resource_name, r.state
HAVING
    (r.state = 'CLOSED' AND COUNT(*) FILTER (
        WHERE sr.released_at IS NULL
    ) > 0)
    OR
    (r.state = 'OPEN' AND COUNT(*) FILTER (
        WHERE sr.released_at IS NULL
    ) = 0);

-- ============================================================
-- 28. QUERY PLANNING
-- ============================================================

EXPLAIN
SELECT *
FROM resource_operations
WHERE scope_id = 1
ORDER BY executed_at DESC;

EXPLAIN
SELECT *
FROM managed_resources
WHERE state = 'OPEN'
  AND resource_kind = 'DATABASE';

COMMIT;
