-- ================================================================
-- ADVANCED TYPE HINTS
-- PostgreSQL 15+
--
-- Database model:
--   Strongly typed identifiers
--   Domain constraints
--   Enumerated states
--   JSONB validation
--   Generic-style contract registry
--   Repository and entity relationships
--   Typed workflow records
--   Runtime validation functions
--   Approval and review policies
--   Branch protection
--   Merge eligibility
--   Audit logging
--
-- Execute using:
--   psql -v ON_ERROR_STOP=1 -d postgres -f advanced_types.sql
--
-- ================================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS advanced_types;

SET search_path TO advanced_types, public;

-- ================================================================
-- 1. Domain types
-- ================================================================

CREATE DOMAIN positive_identifier AS BIGINT
CHECK (VALUE > 0);

CREATE DOMAIN nonempty_text AS TEXT
CHECK (
    length(trim(VALUE)) > 0
    AND length(VALUE) <= 4000
);

CREATE DOMAIN commit_hash AS TEXT
CHECK (VALUE ~ '^[a-fA-F0-9]{40}$');

CREATE DOMAIN page_size AS INTEGER
CHECK (VALUE BETWEEN 1 AND 100);

CREATE TYPE environment_type AS ENUM (
    'development',
    'testing',
    'production'
);

CREATE TYPE review_state AS ENUM (
    'pending',
    'approved',
    'changes_requested',
    'dismissed'
);

CREATE TYPE check_state AS ENUM (
    'pending',
    'success',
    'failure'
);

CREATE TYPE pull_request_state AS ENUM (
    'draft',
    'open',
    'closed',
    'merged'
);

CREATE TYPE merge_strategy AS ENUM (
    'merge_commit',
    'squash',
    'rebase'
);

CREATE TYPE contract_kind AS ENUM (
    'scalar',
    'object',
    'array',
    'union',
    'record',
    'enumeration'
);

CREATE TYPE decision_code AS ENUM (
    'eligible',
    'invalid_state',
    'invalid_contract',
    'insufficient_approvals',
    'changes_requested',
    'stale_approval',
    'failed_checks',
    'pending_checks',
    'unresolved_discussions',
    'merge_conflict',
    'branch_protection',
    'reviewer_ineligible'
);

-- ================================================================
-- 2. Users and repositories
-- ================================================================

CREATE TABLE users (
    user_id positive_identifier PRIMARY KEY,
    username VARCHAR(128) NOT NULL UNIQUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE user_roles (
    user_id positive_identifier NOT NULL
        REFERENCES users(user_id) ON DELETE CASCADE,
    role_name VARCHAR(64) NOT NULL,
    PRIMARY KEY (user_id, role_name)
);

CREATE TABLE repositories (
    repository_id positive_identifier PRIMARY KEY,
    repository_name VARCHAR(128) NOT NULL,
    owner_id positive_identifier NOT NULL
        REFERENCES users(user_id),
    environment environment_type NOT NULL DEFAULT 'development',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (owner_id, repository_name)
);

-- ================================================================
-- 3. Branches and commits
-- ================================================================

CREATE TABLE branches (
    branch_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    repository_id positive_identifier NOT NULL
        REFERENCES repositories(repository_id) ON DELETE CASCADE,
    branch_name VARCHAR(255) NOT NULL,
    head_commit commit_hash,
    protected BOOLEAN NOT NULL DEFAULT FALSE,
    deleted BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (repository_id, branch_name)
);

CREATE TABLE commits (
    commit_hash commit_hash PRIMARY KEY,
    repository_id positive_identifier NOT NULL
        REFERENCES repositories(repository_id) ON DELETE CASCADE,
    author_id positive_identifier NOT NULL
        REFERENCES users(user_id),
    commit_message nonempty_text NOT NULL,
    parent_commit commit_hash
        REFERENCES commits(commit_hash),
    committed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (repository_id, commit_hash)
);

CREATE INDEX idx_commits_repository_date
ON commits(repository_id, committed_at DESC);

-- ================================================================
-- 4. Pull Requests
-- ================================================================

CREATE TABLE pull_requests (
    pull_request_id positive_identifier PRIMARY KEY,
    repository_id positive_identifier NOT NULL
        REFERENCES repositories(repository_id),
    source_branch_id BIGINT NOT NULL
        REFERENCES branches(branch_id),
    target_branch_id BIGINT NOT NULL
        REFERENCES branches(branch_id),
    author_id positive_identifier NOT NULL
        REFERENCES users(user_id),
    source_commit commit_hash NOT NULL
        REFERENCES commits(commit_hash),
    target_commit commit_hash NOT NULL
        REFERENCES commits(commit_hash),
    state pull_request_state NOT NULL DEFAULT 'draft',
    is_draft BOOLEAN NOT NULL DEFAULT TRUE,
    merge_conflict BOOLEAN NOT NULL DEFAULT FALSE,
    base_synchronized BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CHECK (source_branch_id <> target_branch_id),

    CHECK (
        (state = 'draft' AND is_draft = TRUE)
        OR state <> 'draft'
    )
);

CREATE INDEX idx_pull_requests_repository_state
ON pull_requests(repository_id, state, updated_at DESC);

CREATE INDEX idx_pull_requests_target_state
ON pull_requests(target_branch_id, state);

-- ================================================================
-- 5. Changesets
-- ================================================================

CREATE TABLE pull_request_changesets (
    changeset_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pull_request_id positive_identifier NOT NULL
        REFERENCES pull_requests(pull_request_id) ON DELETE CASCADE,
    commit_hash commit_hash NOT NULL
        REFERENCES commits(commit_hash),
    file_path TEXT NOT NULL,
    change_type VARCHAR(16) NOT NULL
        CHECK (change_type IN ('added', 'modified', 'deleted', 'renamed')),
    additions INTEGER NOT NULL DEFAULT 0 CHECK (additions >= 0),
    deletions INTEGER NOT NULL DEFAULT 0 CHECK (deletions >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (pull_request_id, commit_hash, file_path)
);

CREATE INDEX idx_changesets_pull_request
ON pull_request_changesets(pull_request_id, created_at);

-- ================================================================
-- 6. Review requests and reviewer assignments
-- ================================================================

CREATE TABLE review_requests (
    pull_request_id positive_identifier NOT NULL
        REFERENCES pull_requests(pull_request_id) ON DELETE CASCADE,
    reviewer_id positive_identifier NOT NULL
        REFERENCES users(user_id),
    requested_by positive_identifier NOT NULL
        REFERENCES users(user_id),
    requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    fulfilled_at TIMESTAMPTZ,
    PRIMARY KEY (pull_request_id, reviewer_id)
);

CREATE INDEX idx_review_requests_reviewer
ON review_requests(reviewer_id, requested_at DESC);

-- ================================================================
-- 7. Review decisions
-- ================================================================

CREATE TABLE reviews (
    review_id positive_identifier PRIMARY KEY,
    pull_request_id positive_identifier NOT NULL
        REFERENCES pull_requests(pull_request_id) ON DELETE CASCADE,
    reviewer_id positive_identifier NOT NULL
        REFERENCES users(user_id),
    state review_state NOT NULL,
    commit_hash commit_hash NOT NULL
        REFERENCES commits(commit_hash),
    comment TEXT NOT NULL DEFAULT '',
    dismissed BOOLEAN NOT NULL DEFAULT FALSE,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CHECK (length(comment) <= 4000)
);

CREATE INDEX idx_reviews_pull_request_state
ON reviews(pull_request_id, state, submitted_at DESC);

CREATE INDEX idx_reviews_reviewer
ON reviews(reviewer_id, submitted_at DESC);

-- ================================================================
-- 8. Inline comments and conversations
-- ================================================================

CREATE TABLE review_comments (
    comment_id positive_identifier PRIMARY KEY,
    review_id positive_identifier NOT NULL
        REFERENCES reviews(review_id) ON DELETE CASCADE,
    file_path TEXT NOT NULL,
    line_number INTEGER NOT NULL CHECK (line_number > 0),
    body nonempty_text NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE review_discussions (
    discussion_id positive_identifier PRIMARY KEY,
    pull_request_id positive_identifier NOT NULL
        REFERENCES pull_requests(pull_request_id) ON DELETE CASCADE,
    comment_id positive_identifier NOT NULL
        REFERENCES review_comments(comment_id),
    resolved BOOLEAN NOT NULL DEFAULT FALSE,
    resolved_by positive_identifier
        REFERENCES users(user_id),
    resolved_at TIMESTAMPTZ,

    CHECK (
        (resolved = FALSE AND resolved_by IS NULL AND resolved_at IS NULL)
        OR
        (resolved = TRUE AND resolved_by IS NOT NULL AND resolved_at IS NOT NULL)
    )
);

CREATE INDEX idx_discussions_open
ON review_discussions(pull_request_id)
WHERE resolved = FALSE;

-- ================================================================
-- 9. Status checks
-- ================================================================

CREATE TABLE status_checks (
    check_id positive_identifier PRIMARY KEY,
    pull_request_id positive_identifier NOT NULL
        REFERENCES pull_requests(pull_request_id) ON DELETE CASCADE,
    check_name VARCHAR(128) NOT NULL,
    state check_state NOT NULL,
    commit_hash commit_hash NOT NULL
        REFERENCES commits(commit_hash),
    started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    completed_at TIMESTAMPTZ,
    UNIQUE (pull_request_id, check_name, commit_hash),

    CHECK (
        completed_at IS NULL OR completed_at >= started_at
    )
);

CREATE INDEX idx_status_checks_pr_state
ON status_checks(pull_request_id, state);

-- ================================================================
-- 10. Branch protection policies
-- ================================================================

CREATE TABLE branch_protection_policies (
    policy_id positive_identifier PRIMARY KEY,
    repository_id positive_identifier NOT NULL
        REFERENCES repositories(repository_id) ON DELETE CASCADE,
    branch_pattern VARCHAR(255) NOT NULL,
    require_status_checks BOOLEAN NOT NULL DEFAULT TRUE,
    require_resolved_discussions BOOLEAN NOT NULL DEFAULT TRUE,
    prevent_direct_push BOOLEAN NOT NULL DEFAULT TRUE,
    prevent_force_push BOOLEAN NOT NULL DEFAULT TRUE,
    prevent_deletion BOOLEAN NOT NULL DEFAULT TRUE,
    require_linear_history BOOLEAN NOT NULL DEFAULT FALSE,
    allow_administrator_bypass BOOLEAN NOT NULL DEFAULT FALSE,
    allow_merge_commit BOOLEAN NOT NULL DEFAULT TRUE,
    allow_squash BOOLEAN NOT NULL DEFAULT TRUE,
    allow_rebase BOOLEAN NOT NULL DEFAULT TRUE,
    enabled BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (repository_id, branch_pattern)
);

CREATE TABLE approval_requirements (
    requirement_id positive_identifier PRIMARY KEY,
    policy_id positive_identifier NOT NULL UNIQUE
        REFERENCES branch_protection_policies(policy_id) ON DELETE CASCADE,
    required_approvals INTEGER NOT NULL DEFAULT 1
        CHECK (required_approvals BETWEEN 0 AND 20),
    require_latest_commit_approval BOOLEAN NOT NULL DEFAULT TRUE,
    prevent_author_approval BOOLEAN NOT NULL DEFAULT TRUE,
    prevent_self_approval BOOLEAN NOT NULL DEFAULT TRUE
);

-- ================================================================
-- 11. Type contract registry
-- ================================================================

CREATE TABLE type_contracts (
    contract_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    contract_name VARCHAR(128) NOT NULL UNIQUE,
    contract_version INTEGER NOT NULL CHECK (contract_version > 0),
    contract_kind contract_kind NOT NULL,
    definition JSONB NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CHECK (jsonb_typeof(definition) = 'object')
);

CREATE TABLE contract_fields (
    field_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    contract_id BIGINT NOT NULL
        REFERENCES type_contracts(contract_id) ON DELETE CASCADE,
    field_name VARCHAR(128) NOT NULL,
    field_type VARCHAR(64) NOT NULL,
    required BOOLEAN NOT NULL DEFAULT TRUE,
    nullable BOOLEAN NOT NULL DEFAULT FALSE,
    validation_rules JSONB NOT NULL DEFAULT '{}'::jsonb,
    UNIQUE (contract_id, field_name),

    CHECK (jsonb_typeof(validation_rules) = 'object')
);

CREATE INDEX idx_contract_fields_contract
ON contract_fields(contract_id);

-- ================================================================
-- 12. Runtime JSON type validation
-- ================================================================

CREATE OR REPLACE FUNCTION validate_json_value(
    p_value JSONB,
    p_expected_type TEXT
)
RETURNS BOOLEAN
LANGUAGE SQL
IMMUTABLE
STRICT
AS $$
    SELECT CASE p_expected_type
        WHEN 'string' THEN jsonb_typeof(p_value) = 'string'
        WHEN 'number' THEN jsonb_typeof(p_value) = 'number'
        WHEN 'boolean' THEN jsonb_typeof(p_value) = 'boolean'
        WHEN 'object' THEN jsonb_typeof(p_value) = 'object'
        WHEN 'array' THEN jsonb_typeof(p_value) = 'array'
        WHEN 'null' THEN jsonb_typeof(p_value) = 'null'
        WHEN 'integer' THEN
            jsonb_typeof(p_value) = 'number'
            AND (p_value #>> '{}') ~ '^-?[0-9]+$'
        WHEN 'positive_integer' THEN
            jsonb_typeof(p_value) = 'number'
            AND (p_value #>> '{}') ~ '^[1-9][0-9]*$'
        ELSE FALSE
    END;
$$;

CREATE OR REPLACE FUNCTION validate_contract(
    p_contract_name TEXT,
    p_payload JSONB
)
RETURNS TABLE (
    valid BOOLEAN,
    errors TEXT[]
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_contract_id BIGINT;
    v_field RECORD;
    v_value JSONB;
    v_errors TEXT[] := ARRAY[]::TEXT[];
BEGIN
    IF p_payload IS NULL OR jsonb_typeof(p_payload) <> 'object' THEN
        RETURN QUERY
        SELECT FALSE, ARRAY['Payload must be a JSON object'];
        RETURN;
    END IF;

    SELECT contract_id
    INTO v_contract_id
    FROM type_contracts
    WHERE contract_name = p_contract_name
      AND active = TRUE
    ORDER BY contract_version DESC
    LIMIT 1;

    IF v_contract_id IS NULL THEN
        RETURN QUERY
        SELECT FALSE, ARRAY['Active contract not found'];
        RETURN;
    END IF;

    FOR v_field IN
        SELECT *
        FROM contract_fields
        WHERE contract_id = v_contract_id
    LOOP
        v_value := p_payload -> v_field.field_name;

        IF NOT (p_payload ? v_field.field_name) THEN
            IF v_field.required THEN
                v_errors := array_append(
                    v_errors,
                    'Missing required field: ' || v_field.field_name
                );
            END IF;

            CONTINUE;
        END IF;

        IF jsonb_typeof(v_value) = 'null' THEN
            IF NOT v_field.nullable THEN
                v_errors := array_append(
                    v_errors,
                    'Null is not permitted: ' || v_field.field_name
                );
            END IF;

            CONTINUE;
        END IF;

        IF NOT validate_json_value(v_value, v_field.field_type) THEN
            v_errors := array_append(
                v_errors,
                'Invalid type for field: ' || v_field.field_name
            );
        END IF;

        IF v_field.validation_rules ? 'max_length'
           AND jsonb_typeof(v_value) = 'string'
           AND length(v_value #>> '{}') >
               (v_field.validation_rules ->> 'max_length')::INTEGER THEN

            v_errors := array_append(
                v_errors,
                'Maximum length exceeded: ' || v_field.field_name
            );
        END IF;

        IF v_field.validation_rules ? 'minimum'
           AND jsonb_typeof(v_value) = 'number'
           AND (v_value #>> '{}')::NUMERIC <
               (v_field.validation_rules ->> 'minimum')::NUMERIC THEN

            v_errors := array_append(
                v_errors,
                'Minimum value violated: ' || v_field.field_name
            );
        END IF;
    END LOOP;

    RETURN QUERY
    SELECT cardinality(v_errors) = 0, v_errors;
END;
$$;

-- ================================================================
-- 13. Contract validation audit
-- ================================================================

CREATE TABLE contract_validation_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    contract_name VARCHAR(128) NOT NULL,
    payload JSONB NOT NULL,
    is_valid BOOLEAN NOT NULL,
    errors TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_contract_validation_date
ON contract_validation_events(created_at DESC);

CREATE OR REPLACE FUNCTION validate_and_record_contract(
    p_contract_name TEXT,
    p_payload JSONB
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
DECLARE
    v_valid BOOLEAN;
    v_errors TEXT[];
BEGIN
    SELECT result.valid, result.errors
    INTO v_valid, v_errors
    FROM validate_contract(p_contract_name, p_payload) AS result;

    INSERT INTO contract_validation_events (
        contract_name,
        payload,
        is_valid,
        errors
    )
    VALUES (
        p_contract_name,
        p_payload,
        v_valid,
        v_errors
    );

    RETURN v_valid;
END;
$$;

-- ================================================================
-- 14. Approval evaluation
-- ================================================================

CREATE OR REPLACE FUNCTION evaluate_approvals(
    p_pull_request_id positive_identifier
)
RETURNS TABLE (
    approval_count BIGINT,
    required_count INTEGER,
    latest_commit_approved BOOLEAN,
    changes_requested BOOLEAN,
    eligible BOOLEAN
)
LANGUAGE SQL
STABLE
AS $$
    WITH pr AS (
        SELECT
            pull_request_id,
            author_id,
            source_commit
        FROM pull_requests
        WHERE pull_request_id = p_pull_request_id
    ),
    policy AS (
        SELECT
            ap.required_approvals,
            ap.require_latest_commit_approval,
            ap.prevent_author_approval,
            ap.prevent_self_approval
        FROM pull_requests p
        JOIN branch_protection_policies bp
          ON bp.repository_id = p.repository_id
         AND bp.enabled = TRUE
         AND bp.branch_pattern IN (
             '*',
             (SELECT branch_name FROM branches
              WHERE branch_id = p.target_branch_id)
         )
        JOIN approval_requirements ap
          ON ap.policy_id = bp.policy_id
        WHERE p.pull_request_id = p_pull_request_id
        ORDER BY
            CASE WHEN bp.branch_pattern = '*' THEN 1 ELSE 0 END
        LIMIT 1
    ),
    valid_approvals AS (
        SELECT DISTINCT r.reviewer_id
        FROM reviews r
        JOIN pr ON pr.pull_request_id = r.pull_request_id
        JOIN users u ON u.user_id = r.reviewer_id
        CROSS JOIN policy pol
        WHERE r.state = 'approved'
          AND r.dismissed = FALSE
          AND u.active = TRUE
          AND NOT (
              pol.prevent_author_approval
              AND r.reviewer_id = pr.author_id
          )
          AND NOT (
              pol.prevent_self_approval
              AND r.reviewer_id = pr.author_id
          )
    ),
    latest AS (
        SELECT EXISTS (
            SELECT 1
            FROM reviews r
            JOIN pr ON pr.pull_request_id = r.pull_request_id
            CROSS JOIN policy pol
            WHERE r.state = 'approved'
              AND r.dismissed = FALSE
              AND r.commit_hash = pr.source_commit
              AND NOT (
                  pol.prevent_author_approval
                  AND r.reviewer_id = pr.author_id
              )
        ) AS latest_approved
    ),
    changes AS (
        SELECT EXISTS (
            SELECT 1
            FROM reviews r
            WHERE r.pull_request_id = p_pull_request_id
              AND r.state = 'changes_requested'
              AND r.dismissed = FALSE
        ) AS has_changes
    )
    SELECT
        (SELECT count(*) FROM valid_approvals),
        (SELECT required_approvals FROM policy),
        latest.latest_approved,
        changes.has_changes,
        (
            (SELECT count(*) FROM valid_approvals) >=
            (SELECT required_approvals FROM policy)
            AND (
                NOT (SELECT require_latest_commit_approval FROM policy)
                OR latest.latest_approved
            )
            AND NOT changes.has_changes
        )
    FROM latest, changes;
$$;

-- ================================================================
-- 15. Branch protection evaluation
-- ================================================================

CREATE OR REPLACE FUNCTION evaluate_branch_protection(
    p_pull_request_id positive_identifier,
    p_strategy merge_strategy
)
RETURNS TABLE (
    allowed BOOLEAN,
    reason TEXT
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_repository_id positive_identifier;
    v_target_name TEXT;
    v_policy branch_protection_policies%ROWTYPE;
BEGIN
    SELECT p.repository_id, b.branch_name
    INTO v_repository_id, v_target_name
    FROM pull_requests p
    JOIN branches b ON b.branch_id = p.target_branch_id
    WHERE p.pull_request_id = p_pull_request_id;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'Pull Request not found';
        RETURN;
    END IF;

    SELECT bp.*
    INTO v_policy
    FROM branch_protection_policies bp
    WHERE bp.repository_id = v_repository_id
      AND bp.enabled = TRUE
      AND bp.branch_pattern IN ('*', v_target_name)
    ORDER BY
        CASE WHEN bp.branch_pattern = v_target_name THEN 0 ELSE 1 END
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'No active protection policy';
        RETURN;
    END IF;

    IF p_strategy = 'merge_commit'
       AND (
           NOT v_policy.allow_merge_commit
           OR v_policy.require_linear_history
       ) THEN
        RETURN QUERY SELECT FALSE, 'Merge commit is prohibited';
        RETURN;
    END IF;

    IF p_strategy = 'squash' AND NOT v_policy.allow_squash THEN
        RETURN QUERY SELECT FALSE, 'Squash merging is prohibited';
        RETURN;
    END IF;

    IF p_strategy = 'rebase' AND NOT v_policy.allow_rebase THEN
        RETURN QUERY SELECT FALSE, 'Rebase merging is prohibited';
        RETURN;
    END IF;

    RETURN QUERY SELECT TRUE, 'Branch policy satisfied';
END;
$$;

-- ================================================================
-- 16. Merge eligibility service
-- ================================================================

CREATE OR REPLACE FUNCTION evaluate_merge_eligibility(
    p_pull_request_id positive_identifier,
    p_strategy merge_strategy
)
RETURNS TABLE (
    eligible BOOLEAN,
    decision decision_code,
    reasons TEXT[]
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_pr pull_requests%ROWTYPE;
    v_approval RECORD;
    v_protection RECORD;
    v_check_failure BOOLEAN;
    v_check_pending BOOLEAN;
    v_discussion_failure BOOLEAN;
BEGIN
    SELECT *
    INTO v_pr
    FROM pull_requests
    WHERE pull_request_id = p_pull_request_id;

    IF NOT FOUND THEN
        RETURN QUERY
        SELECT FALSE,
               'invalid_state'::decision_code,
               ARRAY['Pull Request does not exist'];
        RETURN;
    END IF;

    IF v_pr.state <> 'open' OR v_pr.is_draft THEN
        RETURN QUERY
        SELECT FALSE,
               'invalid_state'::decision_code,
               ARRAY['Pull Request must be open and non-draft'];
        RETURN;
    END IF;

    IF v_pr.merge_conflict OR NOT v_pr.base_synchronized THEN
        RETURN QUERY
        SELECT FALSE,
               'merge_conflict'::decision_code,
               ARRAY['Merge conflict or unsynchronized source branch'];
        RETURN;
    END IF;

    SELECT *
    INTO v_protection
    FROM evaluate_branch_protection(
        p_pull_request_id,
        p_strategy
    );

    IF NOT v_protection.allowed THEN
        RETURN QUERY
        SELECT FALSE,
               'branch_protection'::decision_code,
               ARRAY[v_protection.reason];
        RETURN;
    END IF;

    SELECT *
    INTO v_approval
    FROM evaluate_approvals(p_pull_request_id);

    IF NOT FOUND OR v_approval.required_count IS NULL THEN
        RETURN QUERY
        SELECT FALSE,
               'branch_protection'::decision_code,
               ARRAY['Approval policy is not configured'];
        RETURN;
    END IF;

    IF v_approval.changes_requested THEN
        RETURN QUERY
        SELECT FALSE,
               'changes_requested'::decision_code,
               ARRAY['An active review requests changes'];
        RETURN;
    END IF;

    IF v_approval.approval_count < v_approval.required_count THEN
        RETURN QUERY
        SELECT FALSE,
               'insufficient_approvals'::decision_code,
               ARRAY['Required approvals are missing'];
        RETURN;
    END IF;

    IF NOT v_approval.latest_commit_approved THEN
        RETURN QUERY
        SELECT FALSE,
               'stale_approval'::decision_code,
               ARRAY['Latest source commit lacks approval'];
        RETURN;
    END IF;

    SELECT
        bool_or(sc.state = 'failure'),
        bool_or(sc.state = 'pending')
    INTO v_check_failure, v_check_pending
    FROM status_checks sc
    WHERE sc.pull_request_id = p_pull_request_id
      AND sc.commit_hash = v_pr.source_commit;

    IF COALESCE(v_check_failure, FALSE) THEN
        RETURN QUERY
        SELECT FALSE,
               'failed_checks'::decision_code,
               ARRAY['One or more status checks failed'];
        RETURN;
    END IF;

    IF COALESCE(v_check_pending, FALSE) THEN
        RETURN QUERY
        SELECT FALSE,
               'pending_checks'::decision_code,
               ARRAY['One or more status checks are pending'];
        RETURN;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM status_checks
        WHERE pull_request_id = p_pull_request_id
          AND commit_hash = v_pr.source_commit
    ) THEN
        RETURN QUERY
        SELECT FALSE,
               'pending_checks'::decision_code,
               ARRAY['No status checks exist for latest source commit'];
        RETURN;
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM review_discussions
        WHERE pull_request_id = p_pull_request_id
          AND resolved = FALSE
    )
    INTO v_discussion_failure;

    IF v_discussion_failure THEN
        RETURN QUERY
        SELECT FALSE,
               'unresolved_discussions'::decision_code,
               ARRAY['Unresolved discussions exist'];
        RETURN;
    END IF;

    RETURN QUERY
    SELECT TRUE,
           'eligible'::decision_code,
           ARRAY['All merge conditions satisfied'];
END;
$$;

-- ================================================================
-- 17. Workflow transition procedure
-- ================================================================

CREATE OR REPLACE PROCEDURE transition_pull_request(
    p_pull_request_id positive_identifier,
    p_new_state pull_request_state
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_current_state pull_request_state;
    v_valid BOOLEAN := FALSE;
BEGIN
    SELECT state
    INTO v_current_state
    FROM pull_requests
    WHERE pull_request_id = p_pull_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pull Request % does not exist',
            p_pull_request_id;
    END IF;

    v_valid := CASE v_current_state
        WHEN 'draft' THEN
            p_new_state IN ('open', 'closed')
        WHEN 'open' THEN
            p_new_state IN ('closed', 'merged')
        WHEN 'closed' THEN
            p_new_state = 'open'
        WHEN 'merged' THEN
            FALSE
    END;

    IF NOT v_valid THEN
        RAISE EXCEPTION 'Invalid Pull Request transition: % -> %',
            v_current_state,
            p_new_state;
    END IF;

    IF p_new_state = 'merged' THEN
        RAISE EXCEPTION
            'Use merge_pull_request to enforce merge eligibility';
    END IF;

    UPDATE pull_requests
    SET state = p_new_state,
        is_draft = (p_new_state = 'draft'),
        updated_at = now()
    WHERE pull_request_id = p_pull_request_id;
END;
$$;

-- ================================================================
-- 18. Merge procedure with locking and eligibility enforcement
-- ================================================================

CREATE OR REPLACE PROCEDURE merge_pull_request(
    p_pull_request_id positive_identifier,
    p_strategy merge_strategy,
    p_actor positive_identifier
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_decision RECORD;
    v_target_branch_id BIGINT;
    v_current_source_commit commit_hash;
BEGIN
    SELECT target_branch_id, source_commit
    INTO v_target_branch_id, v_current_source_commit
    FROM pull_requests
    WHERE pull_request_id = p_pull_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pull Request not found';
    END IF;

    PERFORM 1
    FROM branches
    WHERE branch_id = v_target_branch_id
    FOR UPDATE;

    IF NOT EXISTS (
        SELECT 1
        FROM users
        WHERE user_id = p_actor
          AND active = TRUE
    ) THEN
        RAISE EXCEPTION 'Merging actor is inactive or missing';
    END IF;

    SELECT *
    INTO v_decision
    FROM evaluate_merge_eligibility(
        p_pull_request_id,
        p_strategy
    );

    IF NOT v_decision.eligible THEN
        RAISE EXCEPTION 'Merge denied: %',
            array_to_string(v_decision.reasons, '; ');
    END IF;

    UPDATE pull_requests
    SET state = 'merged',
        is_draft = FALSE,
        updated_at = now()
    WHERE pull_request_id = p_pull_request_id
      AND state = 'open'
      AND source_commit = v_current_source_commit;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pull Request changed during merge';
    END IF;
END;
$$;

-- ================================================================
-- 19. Audit records
-- ================================================================

CREATE TABLE governance_audit (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pull_request_id positive_identifier
        REFERENCES pull_requests(pull_request_id),
    actor_id positive_identifier
        REFERENCES users(user_id),
    action VARCHAR(128) NOT NULL,
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CHECK (jsonb_typeof(details) = 'object')
);

CREATE INDEX idx_governance_audit_pr_date
ON governance_audit(pull_request_id, occurred_at DESC);

-- ================================================================
-- 20. Reporting views
-- ================================================================

CREATE OR REPLACE VIEW pull_request_review_summary AS
SELECT
    p.pull_request_id,
    p.repository_id,
    p.state,
    p.source_branch_id,
    p.target_branch_id,
    count(DISTINCT r.reviewer_id)
        FILTER (
            WHERE r.state = 'approved'
              AND NOT r.dismissed
        ) AS approved_reviewers,
    count(r.review_id)
        FILTER (
            WHERE r.state = 'changes_requested'
              AND NOT r.dismissed
        ) AS active_change_requests,
    count(DISTINCT d.discussion_id)
        FILTER (WHERE NOT d.resolved) AS unresolved_discussions,
    count(DISTINCT sc.check_id)
        FILTER (WHERE sc.state = 'success') AS successful_checks,
    count(DISTINCT sc.check_id)
        FILTER (WHERE sc.state = 'failure') AS failed_checks,
    count(DISTINCT sc.check_id)
        FILTER (WHERE sc.state = 'pending') AS pending_checks
FROM pull_requests p
LEFT JOIN reviews r
    ON r.pull_request_id = p.pull_request_id
LEFT JOIN review_discussions d
    ON d.pull_request_id = p.pull_request_id
LEFT JOIN status_checks sc
    ON sc.pull_request_id = p.pull_request_id
GROUP BY
    p.pull_request_id,
    p.repository_id,
    p.state,
    p.source_branch_id,
    p.target_branch_id;

CREATE OR REPLACE VIEW contract_registry_report AS
SELECT
    tc.contract_name,
    tc.contract_version,
    tc.contract_kind,
    tc.active,
    count(cf.field_id) AS field_count,
    count(cf.field_id)
        FILTER (WHERE cf.required) AS required_fields
FROM type_contracts tc
LEFT JOIN contract_fields cf
    ON cf.contract_id = tc.contract_id
GROUP BY
    tc.contract_id,
    tc.contract_name,
    tc.contract_version,
    tc.contract_kind,
    tc.active;

-- ================================================================
-- 21. Sample records
-- ================================================================

INSERT INTO users (user_id, username, active)
VALUES
    (101, 'repository_owner', TRUE),
    (102, 'security_reviewer', TRUE),
    (103, 'architecture_reviewer', TRUE),
    (104, 'inactive_reviewer', FALSE);

INSERT INTO user_roles (user_id, role_name)
VALUES
    (101, 'OWNER'),
    (101, 'ADMIN'),
    (102, 'REVIEWER'),
    (103, 'REVIEWER'),
    (104, 'REVIEWER');

INSERT INTO repositories (
    repository_id,
    repository_name,
    owner_id,
    environment
)
VALUES (
    501,
    'secure-platform',
    101,
    'testing'
);

INSERT INTO commits (
    commit_hash,
    repository_id,
    author_id,
    commit_message
)
VALUES
    (repeat('a', 40), 501, 101, 'Initial feature implementation'),
    (repeat('b', 40), 501, 101, 'Target branch baseline'),
    (repeat('c', 40), 501, 102, 'Updated authentication validation');

INSERT INTO branches (
    branch_id,
    repository_id,
    branch_name,
    head_commit,
    protected
)
VALUES
    (1, 501, 'feature/secure-auth', repeat('a', 40), FALSE),
    (2, 501, 'main', repeat('b', 40), TRUE);

INSERT INTO pull_requests (
    pull_request_id,
    repository_id,
    source_branch_id,
    target_branch_id,
    author_id,
    source_commit,
    target_commit,
    state,
    is_draft,
    merge_conflict,
    base_synchronized
)
VALUES
    (
        9001, 501, 1, 2, 101,
        repeat('a', 40), repeat('b', 40),
        'open', FALSE, FALSE, TRUE
    ),
    (
        9002, 501, 1, 2, 101,
        repeat('a', 40), repeat('b', 40),
        'draft', TRUE, FALSE, TRUE
    );

INSERT INTO pull_request_changesets (
    pull_request_id,
    commit_hash,
    file_path,
    change_type,
    additions,
    deletions
)
VALUES
    (9001, repeat('a', 40), 'src/auth.py', 'modified', 45, 12),
    (9001, repeat('a', 40), 'tests/test_auth.py', 'added', 60, 0);

INSERT INTO review_requests (
    pull_request_id,
    reviewer_id,
    requested_by
)
VALUES
    (9001, 102, 101),
    (9001, 103, 101);

INSERT INTO reviews (
    review_id,
    pull_request_id,
    reviewer_id,
    state,
    commit_hash,
    comment
)
VALUES
    (
        7001, 9001, 102,
        'approved', repeat('a', 40),
        'Security review completed'
    ),
    (
        7002, 9001, 103,
        'approved', repeat('a', 40),
        'Architecture review completed'
    );

INSERT INTO review_comments (
    comment_id,
    review_id,
    file_path,
    line_number,
    body
)
VALUES
    (
        8001, 7001, 'src/auth.py', 45,
        'Input validation is present'
    ),
    (
        8002, 7002, 'src/auth.py', 60,
        'Token expiration behavior verified'
    );

INSERT INTO review_discussions (
    discussion_id,
    pull_request_id,
    comment_id,
    resolved,
    resolved_by,
    resolved_at
)
VALUES
    (8101, 9001, 8001, TRUE, 102, now()),
    (8102, 9001, 8002, TRUE, 103, now());

INSERT INTO status_checks (
    check_id,
    pull_request_id,
    check_name,
    state,
    commit_hash,
    completed_at
)
VALUES
    (
        8201, 9001, 'unit-tests',
        'success', repeat('a', 40), now()
    ),
    (
        8202, 9001, 'security-scan',
        'success', repeat('a', 40), now()
    ),
    (
        8203, 9001, 'build',
        'success', repeat('a', 40), now()
    );

INSERT INTO branch_protection_policies (
    policy_id,
    repository_id,
    branch_pattern,
    require_status_checks,
    require_resolved_discussions,
    prevent_direct_push,
    prevent_force_push,
    prevent_deletion,
    require_linear_history,
    allow_administrator_bypass,
    allow_merge_commit,
    allow_squash,
    allow_rebase
)
VALUES (
    6001,
    501,
    'main',
    TRUE,
    TRUE,
    TRUE,
    TRUE,
    TRUE,
    TRUE,
    FALSE,
    FALSE,
    TRUE,
    TRUE
);

INSERT INTO approval_requirements (
    requirement_id,
    policy_id,
    required_approvals,
    require_latest_commit_approval,
    prevent_author_approval,
    prevent_self_approval
)
VALUES (
    6101,
    6001,
    2,
    TRUE,
    TRUE,
    TRUE
);

-- ================================================================
-- 22. Contract registry examples
-- ================================================================

INSERT INTO type_contracts (
    contract_name,
    contract_version,
    contract_kind,
    definition
)
VALUES
(
    'review_payload',
    1,
    'object',
    '{"description":"Review decision contract","additional_properties":false}'
),
(
    'repository_payload',
    1,
    'object',
    '{"description":"Repository metadata contract","additional_properties":false}'
);

INSERT INTO contract_fields (
    contract_id,
    field_name,
    field_type,
    required,
    nullable,
    validation_rules
)
SELECT
    contract_id,
    fields.field_name,
    fields.field_type,
    fields.required,
    fields.nullable,
    fields.validation_rules
FROM type_contracts
CROSS JOIN (
    VALUES
        ('review_id', 'positive_integer', TRUE, FALSE, '{}'::jsonb),
        ('reviewer_id', 'positive_integer', TRUE, FALSE, '{}'::jsonb),
        ('state', 'string', TRUE, FALSE, '{"max_length":32}'::jsonb),
        ('comment', 'string', FALSE, FALSE, '{"max_length":4000}'::jsonb)
) AS fields(
    field_name,
    field_type,
    required,
    nullable,
    validation_rules
)
WHERE contract_name = 'review_payload';

INSERT INTO contract_fields (
    contract_id,
    field_name,
    field_type,
    required,
    nullable,
    validation_rules
)
SELECT
    contract_id,
    fields.field_name,
    fields.field_type,
    fields.required,
    fields.nullable,
    fields.validation_rules
FROM type_contracts
CROSS JOIN (
    VALUES
        ('repository_id', 'positive_integer', TRUE, FALSE, '{}'::jsonb),
        ('repository_name', 'string', TRUE, FALSE, '{"max_length":128}'::jsonb),
        ('owner_id', 'positive_integer', TRUE, FALSE, '{}'::jsonb),
        ('active', 'boolean', TRUE, FALSE, '{}'::jsonb)
) AS fields(
    field_name,
    field_type,
    required,
    nullable,
    validation_rules
)
WHERE contract_name = 'repository_payload';

-- ================================================================
-- 23. SQL validation demonstrations
-- ================================================================

SELECT *
FROM validate_contract(
    'review_payload',
    '{
        "review_id": 7003,
        "reviewer_id": 102,
        "state": "approved",
        "comment": "Contract validation passed"
    }'::jsonb
);

SELECT *
FROM validate_contract(
    'review_payload',
    '{
        "review_id": -1,
        "reviewer_id": "invalid",
        "state": "approved"
    }'::jsonb
);

SELECT validate_and_record_contract(
    'repository_payload',
    '{
        "repository_id": 501,
        "repository_name": "secure-platform",
        "owner_id": 101,
        "active": true
    }'::jsonb
);

-- ================================================================
-- 24. Merge eligibility and reporting queries
-- ================================================================

SELECT *
FROM evaluate_approvals(9001);

SELECT *
FROM evaluate_branch_protection(
    9001,
    'squash'
);

SELECT *
FROM evaluate_merge_eligibility(
    9001,
    'squash'
);

SELECT *
FROM pull_request_review_summary
ORDER BY pull_request_id;

SELECT *
FROM contract_registry_report
ORDER BY contract_name;

-- Latest successful checks per Pull Request.
WITH ranked_checks AS (
    SELECT
        pull_request_id,
        check_name,
        state,
        commit_hash,
        completed_at,
        row_number() OVER (
            PARTITION BY pull_request_id, check_name
            ORDER BY completed_at DESC NULLS LAST
        ) AS position
    FROM status_checks
)
SELECT
    pull_request_id,
    check_name,
    state,
    commit_hash,
    completed_at
FROM ranked_checks
WHERE position = 1
ORDER BY pull_request_id, check_name;

-- ================================================================
-- 25. Failure-case data
-- ================================================================

INSERT INTO pull_requests (
    pull_request_id,
    repository_id,
    source_branch_id,
    target_branch_id,
    author_id,
    source_commit,
    target_commit,
    state,
    is_draft,
    merge_conflict,
    base_synchronized
)
VALUES (
    9003,
    501,
    1,
    2,
    101,
    repeat('a', 40),
    repeat('b', 40),
    'open',
    FALSE,
    FALSE,
    TRUE
);

INSERT INTO reviews (
    review_id,
    pull_request_id,
    reviewer_id,
    state,
    commit_hash,
    comment
)
VALUES (
    7003,
    9003,
    102,
    'changes_requested',
    repeat('a', 40),
    'Additional security changes are required'
);

INSERT INTO status_checks (
    check_id,
    pull_request_id,
    check_name,
    state,
    commit_hash
)
VALUES (
    8204,
    9003,
    'security-scan',
    'failure',
    repeat('a', 40)
);

SELECT *
FROM evaluate_merge_eligibility(
    9003,
    'squash'
);

-- ================================================================
-- 26. Transactional merge demonstration
-- ================================================================

-- The successful Pull Request is merged in a separate transaction.
-- Row locks prevent concurrent state changes during this operation.

COMMIT;

BEGIN;

CALL merge_pull_request(
    9001,
    'squash',
    101
);

INSERT INTO governance_audit (
    pull_request_id,
    actor_id,
    action,
    details
)
VALUES (
    9001,
    101,
    'PULL_REQUEST_MERGED',
    '{
        "strategy":"squash",
        "decision":"eligible",
        "repository":"secure-platform"
    }'::jsonb
);

COMMIT;

-- ================================================================
-- 27. Final database inspection
-- ================================================================

SELECT
    pull_request_id,
    state,
    is_draft,
    updated_at
FROM pull_requests
ORDER BY pull_request_id;

SELECT
    audit_id,
    pull_request_id,
    actor_id,
    action,
    occurred_at
FROM governance_audit
ORDER BY audit_id;

SELECT
    event_id,
    contract_name,
    is_valid,
    errors
FROM contract_validation_events
ORDER BY event_id;

-- ================================================================
-- END OF ADVANCED TYPE HINTS DATABASE IMPLEMENTATION
-- ================================================================
