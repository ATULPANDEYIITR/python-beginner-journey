-- ============================================================
-- DATACLASSES AND REPOSITORY GOVERNANCE
-- PostgreSQL 15+
--
-- Relational implementation of:
-- Repository -> Branches -> Commits -> Pull Requests
-- -> Reviews -> Review Comments -> Discussions
-- -> Status Checks -> Approval Policies
-- -> Branch Protection -> Merge Eligibility -> Merge
--
-- Dataclass concepts represented relationally:
-- Structured records, typed fields, defaults, constraints,
-- composition, immutable identifiers, and validation.
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS governance;

SET search_path TO governance, public;

-- ------------------------------------------------------------
-- ENUMERATED DOMAIN STATES
-- ------------------------------------------------------------

CREATE TYPE user_role AS ENUM (
    'contributor',
    'developer',
    'maintainer',
    'admin'
);

CREATE TYPE pr_state AS ENUM (
    'draft',
    'open',
    'closed',
    'merged'
);

CREATE TYPE review_state AS ENUM (
    'commented',
    'approved',
    'changes_requested',
    'dismissed'
);

CREATE TYPE check_state AS ENUM (
    'pending',
    'success',
    'failure',
    'cancelled'
);

CREATE TYPE merge_strategy AS ENUM (
    'merge_commit',
    'squash',
    'rebase'
);

-- ------------------------------------------------------------
-- USERS
-- ------------------------------------------------------------

CREATE TABLE repository_users (
    user_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    username VARCHAR(80) NOT NULL UNIQUE,
    role user_role NOT NULL DEFAULT 'contributor',
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT username_format
        CHECK (username ~ '^[A-Za-z0-9_-]{2,80}$')
);

-- ------------------------------------------------------------
-- REPOSITORIES
-- ------------------------------------------------------------

CREATE TABLE repositories (
    repository_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    repository_name VARCHAR(150) NOT NULL UNIQUE,
    owner_id UUID NOT NULL REFERENCES repository_users(user_id),
    visibility VARCHAR(10) NOT NULL DEFAULT 'private',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (visibility IN ('private', 'public', 'internal'))
);

-- ------------------------------------------------------------
-- BRANCHES
-- ------------------------------------------------------------

CREATE TABLE branches (
    branch_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    repository_id UUID NOT NULL
        REFERENCES repositories(repository_id) ON DELETE CASCADE,
    branch_name VARCHAR(200) NOT NULL,
    head_commit_id VARCHAR(64),
    protected BOOLEAN NOT NULL DEFAULT FALSE,
    deleted BOOLEAN NOT NULL DEFAULT FALSE,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (repository_id, branch_name),
    UNIQUE (branch_id, repository_id),

    CHECK (branch_name ~ '^[A-Za-z0-9][A-Za-z0-9._/-]*$'),
    CHECK (version >= 0)
);

-- ------------------------------------------------------------
-- COMMITS
-- ------------------------------------------------------------

CREATE TABLE commits (
    commit_id VARCHAR(64) PRIMARY KEY,
    repository_id UUID NOT NULL
        REFERENCES repositories(repository_id),
    author_id UUID NOT NULL
        REFERENCES repository_users(user_id),
    message TEXT NOT NULL,
    committed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (commit_id ~ '^[a-fA-F0-9]{7,64}$'),
    CHECK (LENGTH(TRIM(message)) > 0),

    UNIQUE (commit_id, repository_id)
);

CREATE TABLE commit_parents (
    commit_id VARCHAR(64) NOT NULL
        REFERENCES commits(commit_id) ON DELETE CASCADE,
    parent_commit_id VARCHAR(64) NOT NULL
        REFERENCES commits(commit_id),
    parent_position SMALLINT NOT NULL,

    PRIMARY KEY (commit_id, parent_position),
    CHECK (commit_id <> parent_commit_id),
    CHECK (parent_position >= 1)
);

CREATE TABLE commit_files (
    commit_id VARCHAR(64) NOT NULL
        REFERENCES commits(commit_id) ON DELETE CASCADE,
    file_path TEXT NOT NULL,

    PRIMARY KEY (commit_id, file_path),
    CHECK (LENGTH(TRIM(file_path)) > 0)
);

-- Branch head references are added after commits exist.
ALTER TABLE branches
    ADD CONSTRAINT branch_head_commit_fk
    FOREIGN KEY (head_commit_id)
    REFERENCES commits(commit_id);

-- ------------------------------------------------------------
-- BRANCH COMMITS
-- ------------------------------------------------------------

CREATE TABLE branch_commits (
    branch_id UUID NOT NULL REFERENCES branches(branch_id),
    commit_id VARCHAR(64) NOT NULL REFERENCES commits(commit_id),
    position BIGINT NOT NULL,
    added_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (branch_id, commit_id),
    UNIQUE (branch_id, position),
    CHECK (position > 0)
);

CREATE INDEX idx_branch_commits_position
    ON branch_commits(branch_id, position DESC);

-- ------------------------------------------------------------
-- PULL REQUESTS
-- ------------------------------------------------------------

CREATE TABLE pull_requests (
    pr_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    repository_id UUID NOT NULL
        REFERENCES repositories(repository_id),
    pr_number INTEGER NOT NULL,
    title VARCHAR(250) NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    author_id UUID NOT NULL
        REFERENCES repository_users(user_id),
    source_branch_id UUID NOT NULL,
    target_branch_id UUID NOT NULL,
    base_head_commit_id VARCHAR(64)
        REFERENCES commits(commit_id),
    state pr_state NOT NULL DEFAULT 'open',
    draft BOOLEAN NOT NULL DEFAULT FALSE,
    merge_commit_id VARCHAR(64)
        REFERENCES commits(commit_id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    merged_at TIMESTAMPTZ,

    UNIQUE (repository_id, pr_number),
    UNIQUE (pr_id, repository_id),

    FOREIGN KEY (source_branch_id, repository_id)
        REFERENCES branches(branch_id, repository_id),

    FOREIGN KEY (target_branch_id, repository_id)
        REFERENCES branches(branch_id, repository_id),

    CHECK (source_branch_id <> target_branch_id),
    CHECK (LENGTH(TRIM(title)) > 0),

    CHECK (
        (state = 'merged' AND merge_commit_id IS NOT NULL
            AND merged_at IS NOT NULL)
        OR
        (state <> 'merged' AND merge_commit_id IS NULL
            AND merged_at IS NULL)
    )
);

CREATE INDEX idx_pr_target_state
    ON pull_requests(target_branch_id, state);

CREATE INDEX idx_pr_author_created
    ON pull_requests(author_id, created_at DESC);

-- ------------------------------------------------------------
-- PROPOSED CHANGESET
-- ------------------------------------------------------------

CREATE TABLE pull_request_commits (
    pr_id UUID NOT NULL REFERENCES pull_requests(pr_id)
        ON DELETE CASCADE,
    commit_id VARCHAR(64) NOT NULL REFERENCES commits(commit_id),
    position INTEGER NOT NULL,

    PRIMARY KEY (pr_id, commit_id),
    UNIQUE (pr_id, position),
    CHECK (position > 0)
);

CREATE TABLE pull_request_changes (
    pr_id UUID NOT NULL REFERENCES pull_requests(pr_id)
        ON DELETE CASCADE,
    file_path TEXT NOT NULL,
    change_type VARCHAR(10) NOT NULL,

    PRIMARY KEY (pr_id, file_path),

    CHECK (change_type IN (
        'added',
        'modified',
        'deleted',
        'renamed'
    ))
);

-- ------------------------------------------------------------
-- CODE REVIEWS
-- ------------------------------------------------------------

CREATE TABLE reviews (
    review_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    pr_id UUID NOT NULL REFERENCES pull_requests(pr_id)
        ON DELETE CASCADE,
    reviewer_id UUID NOT NULL
        REFERENCES repository_users(user_id),
    state review_state NOT NULL,
    reviewed_commit_id VARCHAR(64) NOT NULL
        REFERENCES commits(commit_id),
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    dismissed_at TIMESTAMPTZ,
    dismissal_reason TEXT,

    UNIQUE (review_id, pr_id),

    CHECK (
        (state = 'dismissed' AND dismissed_at IS NOT NULL)
        OR
        (state <> 'dismissed' AND dismissed_at IS NULL)
    )
);

CREATE INDEX idx_reviews_pr_reviewer_time
    ON reviews(pr_id, reviewer_id, submitted_at DESC);

-- ------------------------------------------------------------
-- REVIEW COMMENTS AND DISCUSSIONS
-- ------------------------------------------------------------

CREATE TABLE review_discussions (
    discussion_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    pr_id UUID NOT NULL REFERENCES pull_requests(pr_id)
        ON DELETE CASCADE,
    resolved BOOLEAN NOT NULL DEFAULT FALSE,
    resolved_by UUID REFERENCES repository_users(user_id),
    resolved_at TIMESTAMPTZ,

    CHECK (
        (resolved = FALSE AND resolved_by IS NULL AND resolved_at IS NULL)
        OR
        (resolved = TRUE AND resolved_by IS NOT NULL AND resolved_at IS NOT NULL)
    )
);

CREATE TABLE review_comments (
    comment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    discussion_id UUID NOT NULL
        REFERENCES review_discussions(discussion_id)
        ON DELETE CASCADE,
    review_id UUID,
    reviewer_id UUID NOT NULL
        REFERENCES repository_users(user_id),
    file_path TEXT NOT NULL,
    line_number INTEGER NOT NULL,
    body TEXT NOT NULL,
    resolved BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    FOREIGN KEY (review_id)
        REFERENCES reviews(review_id),

    CHECK (line_number >= 1),
    CHECK (LENGTH(TRIM(body)) > 0)
);

CREATE INDEX idx_discussions_pr_resolved
    ON review_discussions(pr_id, resolved);

-- ------------------------------------------------------------
-- AUTOMATED STATUS CHECKS
-- ------------------------------------------------------------

CREATE TABLE status_checks (
    check_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    pr_id UUID NOT NULL REFERENCES pull_requests(pr_id)
        ON DELETE CASCADE,
    check_name VARCHAR(120) NOT NULL,
    commit_id VARCHAR(64) NOT NULL
        REFERENCES commits(commit_id),
    state check_state NOT NULL DEFAULT 'pending',
    details TEXT NOT NULL DEFAULT '',
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,

    CHECK (
        (state = 'pending' AND completed_at IS NULL)
        OR
        (state <> 'pending' AND completed_at IS NOT NULL)
    )
);

CREATE INDEX idx_checks_pr_name
    ON status_checks(pr_id, check_name, started_at DESC);

-- ------------------------------------------------------------
-- BRANCH PROTECTION AND APPROVAL POLICIES
-- ------------------------------------------------------------

CREATE TABLE branch_protection_policies (
    policy_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    branch_id UUID NOT NULL UNIQUE
        REFERENCES branches(branch_id) ON DELETE CASCADE,
    require_pull_request BOOLEAN NOT NULL DEFAULT TRUE,
    require_resolved_conversations BOOLEAN NOT NULL DEFAULT TRUE,
    require_linear_history BOOLEAN NOT NULL DEFAULT FALSE,
    allow_direct_push BOOLEAN NOT NULL DEFAULT FALSE,
    allow_force_push BOOLEAN NOT NULL DEFAULT FALSE,
    allow_deletion BOOLEAN NOT NULL DEFAULT FALSE,
    enforce_admins BOOLEAN NOT NULL DEFAULT TRUE,
    allow_admin_bypass BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE approval_requirements (
    requirement_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    policy_id UUID NOT NULL
        REFERENCES branch_protection_policies(policy_id)
        ON DELETE CASCADE,
    required_approvals INTEGER NOT NULL DEFAULT 1,
    reject_author_approval BOOLEAN NOT NULL DEFAULT TRUE,
    dismiss_stale_approvals BOOLEAN NOT NULL DEFAULT TRUE,

    UNIQUE (policy_id),
    CHECK (required_approvals >= 0)
);

CREATE TABLE required_status_checks (
    policy_id UUID NOT NULL
        REFERENCES branch_protection_policies(policy_id)
        ON DELETE CASCADE,
    check_name VARCHAR(120) NOT NULL,

    PRIMARY KEY (policy_id, check_name)
);

-- ------------------------------------------------------------
-- AUDIT LOG
-- ------------------------------------------------------------

CREATE TABLE governance_audit (
    audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor_id UUID REFERENCES repository_users(user_id),
    action VARCHAR(100) NOT NULL,
    entity_type VARCHAR(60) NOT NULL,
    entity_id TEXT NOT NULL,
    details JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_audit_entity
    ON governance_audit(entity_type, entity_id, created_at DESC);

-- ------------------------------------------------------------
-- COMMON AUDIT FUNCTION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION record_audit(
    p_actor UUID,
    p_action TEXT,
    p_entity_type TEXT,
    p_entity_id TEXT,
    p_details JSONB DEFAULT '{}'::JSONB
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO governance_audit(
        actor_id,
        action,
        entity_type,
        entity_id,
        details
    )
    VALUES (
        p_actor,
        p_action,
        p_entity_type,
        p_entity_id,
        COALESCE(p_details, '{}'::JSONB)
    );
END;
$$;

-- ------------------------------------------------------------
-- PULL REQUEST STATE TRANSITIONS
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_pr_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.state = 'merged' AND NEW.state <> 'merged' THEN
        RAISE EXCEPTION 'Merged Pull Requests are immutable';
    END IF;

    IF OLD.state = 'closed'
       AND NEW.state NOT IN ('closed', 'open') THEN
        RAISE EXCEPTION 'Invalid closed PR transition';
    END IF;

    IF OLD.state = 'draft'
       AND NEW.state NOT IN ('draft', 'open', 'closed') THEN
        RAISE EXCEPTION 'Invalid draft PR transition';
    END IF;

    IF OLD.state = 'open'
       AND NEW.state NOT IN ('open', 'closed', 'merged') THEN
        RAISE EXCEPTION 'Invalid open PR transition';
    END IF;

    IF NEW.state = 'merged'
       AND (
           NEW.merge_commit_id IS NULL
           OR NEW.merged_at IS NULL
       ) THEN
        RAISE EXCEPTION 'Merged PR requires merge commit and timestamp';
    END IF;

    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_pr_state_transition
BEFORE UPDATE ON pull_requests
FOR EACH ROW
EXECUTE FUNCTION validate_pr_transition();

-- ------------------------------------------------------------
-- REVIEW ELIGIBILITY VALIDATION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_review()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_author UUID;
    v_role user_role;
    v_active BOOLEAN;
    v_state pr_state;
BEGIN
    SELECT author_id, state
    INTO v_author, v_state
    FROM pull_requests
    WHERE pr_id = NEW.pr_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pull Request does not exist';
    END IF;

    IF v_state <> 'open' THEN
        RAISE EXCEPTION 'Only open PRs can receive reviews';
    END IF;

    SELECT role, active
    INTO v_role, v_active
    FROM repository_users
    WHERE user_id = NEW.reviewer_id;

    IF NOT FOUND OR NOT v_active THEN
        RAISE EXCEPTION 'Reviewer is missing or inactive';
    END IF;

    IF v_role NOT IN ('developer', 'maintainer', 'admin') THEN
        RAISE EXCEPTION 'Reviewer role is not eligible';
    END IF;

    IF v_author = NEW.reviewer_id THEN
        RAISE EXCEPTION 'Self-review is prohibited';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_review
BEFORE INSERT ON reviews
FOR EACH ROW
EXECUTE FUNCTION validate_review();

-- ------------------------------------------------------------
-- REVIEW DECISION REPORT
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW latest_reviewer_decisions AS
SELECT DISTINCT ON (r.pr_id, r.reviewer_id)
    r.pr_id,
    r.reviewer_id,
    r.state,
    r.reviewed_commit_id,
    r.submitted_at
FROM reviews r
WHERE r.dismissed_at IS NULL
ORDER BY
    r.pr_id,
    r.reviewer_id,
    r.submitted_at DESC;

-- ------------------------------------------------------------
-- MERGE ELIGIBILITY FUNCTION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION evaluate_merge_eligibility(
    p_pr UUID,
    p_actor UUID,
    p_strategy merge_strategy
)
RETURNS TABLE (
    eligible BOOLEAN,
    approval_count BIGINT,
    required_approval_count INTEGER,
    reasons TEXT[]
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_pr pull_requests%ROWTYPE;
    v_source branches%ROWTYPE;
    v_target branches%ROWTYPE;
    v_policy branch_protection_policies%ROWTYPE;
    v_requirement approval_requirements%ROWTYPE;
    v_actor_role user_role;
    v_actor_active BOOLEAN;
    v_approvals BIGINT := 0;
    v_changes_requested BOOLEAN := FALSE;
    v_unresolved BOOLEAN := FALSE;
    v_reasons TEXT[] := ARRAY[]::TEXT[];
    v_required INTEGER := 0;
    v_check TEXT;
BEGIN
    SELECT *
    INTO v_pr
    FROM pull_requests
    WHERE pr_id = p_pr;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pull Request not found';
    END IF;

    SELECT *
    INTO v_source
    FROM branches
    WHERE branch_id = v_pr.source_branch_id;

    SELECT *
    INTO v_target
    FROM branches
    WHERE branch_id = v_pr.target_branch_id;

    IF v_pr.state <> 'open' THEN
        v_reasons := array_append(v_reasons, 'PR is not open');
    END IF;

    IF v_pr.draft THEN
        v_reasons := array_append(v_reasons, 'PR is draft');
    END IF;

    IF v_source.deleted OR v_target.deleted THEN
        v_reasons := array_append(v_reasons, 'Branch is deleted');
    END IF;

    IF v_target.head_commit_id IS DISTINCT FROM
       v_pr.base_head_commit_id THEN
        v_reasons := array_append(
            v_reasons,
            'Target branch changed; synchronize base'
        );
    END IF;

    SELECT role, active
    INTO v_actor_role, v_actor_active
    FROM repository_users
    WHERE user_id = p_actor;

    IF NOT FOUND OR NOT v_actor_active THEN
        v_reasons := array_append(
            v_reasons,
            'Merge actor missing or inactive'
        );
    END IF;

    SELECT bp.*
    INTO v_policy
    FROM branch_protection_policies bp
    WHERE bp.branch_id = v_target.branch_id;

    IF NOT FOUND THEN
        RETURN QUERY SELECT
            cardinality(v_reasons) = 0,
            0::BIGINT,
            0,
            v_reasons;
        RETURN;
    END IF;

    IF v_actor_role = 'admin'
       AND v_policy.allow_admin_bypass THEN
        RETURN QUERY SELECT
            cardinality(v_reasons) = 0,
            0::BIGINT,
            0,
            v_reasons;
        RETURN;
    END IF;

    IF v_actor_role = 'admin'
       AND NOT v_policy.enforce_admins THEN
        RETURN QUERY SELECT
            cardinality(v_reasons) = 0,
            0::BIGINT,
            0,
            v_reasons;
        RETURN;
    END IF;

    IF v_actor_role NOT IN ('maintainer', 'admin') THEN
        v_reasons := array_append(
            v_reasons,
            'Merge permission denied'
        );
    END IF;

    IF p_strategy = 'merge_commit'
       AND v_policy.require_linear_history THEN
        v_reasons := array_append(
            v_reasons,
            'Linear history required'
        );
    END IF;

    SELECT *
    INTO v_requirement
    FROM approval_requirements ar
    WHERE ar.policy_id = v_policy.policy_id;

    IF FOUND THEN
        v_required := v_requirement.required_approvals;
    END IF;

    SELECT COUNT(*)
    INTO v_approvals
    FROM latest_reviewer_decisions lrd
    WHERE lrd.pr_id = p_pr
      AND lrd.state = 'approved'
      AND (
          NOT COALESCE(v_requirement.dismiss_stale_approvals, TRUE)
          OR lrd.reviewed_commit_id = v_source.head_commit_id
      )
      AND (
          NOT COALESCE(v_requirement.reject_author_approval, TRUE)
          OR lrd.reviewer_id <> v_pr.author_id
      );

    IF v_approvals < v_required THEN
        v_reasons := array_append(
            v_reasons,
            'Approval requirement not satisfied'
        );
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM latest_reviewer_decisions
        WHERE pr_id = p_pr
          AND state = 'changes_requested'
    )
    INTO v_changes_requested;

    IF v_changes_requested THEN
        v_reasons := array_append(
            v_reasons,
            'Changes requested by reviewer'
        );
    END IF;

    FOR v_check IN
        SELECT rsc.check_name
        FROM required_status_checks rsc
        WHERE rsc.policy_id = v_policy.policy_id
    LOOP
        IF NOT EXISTS (
            SELECT 1
            FROM status_checks sc
            WHERE sc.pr_id = p_pr
              AND sc.check_name = v_check
              AND sc.state = 'success'
              AND sc.commit_id = v_source.head_commit_id
        ) THEN
            v_reasons := array_append(
                v_reasons,
                'Required check missing, failed, or stale: ' || v_check
            );
        END IF;
    END LOOP;

    IF v_policy.require_resolved_conversations THEN
        SELECT EXISTS (
            SELECT 1
            FROM review_discussions rd
            WHERE rd.pr_id = p_pr
              AND rd.resolved = FALSE
        )
        INTO v_unresolved;

        IF v_unresolved THEN
            v_reasons := array_append(
                v_reasons,
                'Unresolved review conversations'
            );
        END IF;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pull_request_changes
        WHERE pr_id = p_pr
    ) THEN
        v_reasons := array_append(
            v_reasons,
            'Pull Request contains no changes'
        );
    END IF;

    RETURN QUERY SELECT
        cardinality(v_reasons) = 0,
        v_approvals,
        v_required,
        v_reasons;
END;
$$;

-- ------------------------------------------------------------
-- SAFE MERGE PROCEDURE
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE merge_pull_request(
    p_pr UUID,
    p_actor UUID,
    p_strategy merge_strategy,
    p_merge_commit VARCHAR(64)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_eligible BOOLEAN;
    v_reasons TEXT[];
    v_repository UUID;
    v_target UUID;
    v_source UUID;
    v_author UUID;
    v_state pr_state;
    v_commit_exists BOOLEAN;
BEGIN
    -- Lock the PR to prevent simultaneous merge operations.
    SELECT
        repository_id,
        target_branch_id,
        source_branch_id,
        author_id,
        state
    INTO
        v_repository,
        v_target,
        v_source,
        v_author,
        v_state
    FROM pull_requests
    WHERE pr_id = p_pr
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pull Request does not exist';
    END IF;

    -- Serialize merges affecting the same target branch.
    PERFORM 1
    FROM branches
    WHERE branch_id = v_target
    FOR UPDATE;

    SELECT eligible, reasons
    INTO v_eligible, v_reasons
    FROM evaluate_merge_eligibility(
        p_pr,
        p_actor,
        p_strategy
    );

    IF NOT v_eligible THEN
        RAISE EXCEPTION 'Merge rejected: %',
            array_to_string(v_reasons, '; ');
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM commits
        WHERE commit_id = p_merge_commit
          AND repository_id = v_repository
    )
    INTO v_commit_exists;

    IF NOT v_commit_exists THEN
        RAISE EXCEPTION 'Merge commit must exist in repository';
    END IF;

    UPDATE pull_requests
    SET
        state = 'merged',
        merge_commit_id = p_merge_commit,
        merged_at = NOW()
    WHERE pr_id = p_pr;

    UPDATE branches
    SET
        head_commit_id = p_merge_commit,
        version = version + 1
    WHERE branch_id = v_target;

    INSERT INTO branch_commits(
        branch_id,
        commit_id,
        position
    )
    SELECT
        v_target,
        p_merge_commit,
        COALESCE(MAX(position), 0) + 1
    FROM branch_commits
    WHERE branch_id = v_target;

    PERFORM record_audit(
        p_actor,
        'pull_request_merged',
        'pull_request',
        p_pr::TEXT,
        jsonb_build_object(
            'strategy', p_strategy,
            'merge_commit', p_merge_commit
        )
    );
END;
$$;

-- ------------------------------------------------------------
-- SEED DATA
-- ------------------------------------------------------------

INSERT INTO repository_users(
    user_id, username, role
)
VALUES
(
    '10000000-0000-4000-8000-000000000001',
    'alice',
    'contributor'
),
(
    '10000000-0000-4000-8000-000000000002',
    'bob',
    'developer'
),
(
    '10000000-0000-4000-8000-000000000003',
    'carol',
    'maintainer'
),
(
    '10000000-0000-4000-8000-000000000004',
    'david',
    'admin'
);

INSERT INTO repositories(
    repository_id,
    repository_name,
    owner_id,
    visibility
)
VALUES (
    '20000000-0000-4000-8000-000000000001',
    'enterprise-security-platform',
    '10000000-0000-4000-8000-000000000003',
    'private'
);

INSERT INTO commits(
    commit_id,
    repository_id,
    author_id,
    message
)
VALUES
(
    'a100001',
    '20000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000003',
    'Initialize repository'
),
(
    'b200001',
    '20000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000001',
    'Implement dataclass domain models'
),
(
    'c300001',
    '20000000-0000-4000-8000-000000000003',
    'Merge validated domain models'
);

INSERT INTO commit_files(commit_id, file_path)
VALUES
('a100001', 'README.md'),
('b200001', 'models.py'),
('b200001', 'validation.py'),
('c300001', 'models.py'),
('c300001', 'validation.py');

INSERT INTO branches(
    branch_id,
    repository_id,
    branch_name,
    head_commit_id
)
VALUES
(
    '30000000-0000-4000-8000-000000000001',
    '20000000-0000-4000-8000-000000000001',
    'main',
    'a100001'
),
(
    '30000000-0000-4000-8000-000000000002',
    '20000000-0000-4000-8000-000000000001',
    'feature/dataclass-models',
    'b200001'
);

INSERT INTO branch_commits(branch_id, commit_id, position)
VALUES
('30000000-0000-4000-8000-000000000001', 'a100001', 1),
('30000000-0000-4000-8000-000000000002', 'a100001', 1),
('30000000-0000-4000-8000-000000000002', 'b200001', 2);

UPDATE branches
SET protected = TRUE
WHERE branch_name = 'main';

INSERT INTO branch_protection_policies(
    policy_id,
    branch_id,
    require_pull_request,
    require_resolved_conversations,
    require_linear_history,
    allow_direct_push,
    allow_force_push,
    allow_deletion,
    enforce_admins,
    allow_admin_bypass
)
VALUES (
    '40000000-0000-4000-8000-000000000001',
    '30000000-0000-4000-8000-000000000001',
    TRUE,
    TRUE,
    TRUE,
    FALSE,
    FALSE,
    FALSE,
    TRUE,
    FALSE
);

INSERT INTO approval_requirements(
    policy_id,
    required_approvals,
    reject_author_approval,
    dismiss_stale_approvals
)
VALUES (
    '40000000-0000-4000-8000-000000000001',
    1,
    TRUE,
    TRUE
);

INSERT INTO required_status_checks(policy_id, check_name)
VALUES
(
    '40000000-0000-4000-8000-000000000001',
    'unit-tests'
),
(
    '40000000-0000-4000-8000-000000000001',
    'security-scan'
);

INSERT INTO pull_requests(
    pr_id,
    repository_id,
    pr_number,
    title,
    author_id,
    source_branch_id,
    target_branch_id,
    base_head_commit_id,
    state,
    draft
)
VALUES
(
    '50000000-0000-4000-8000-000000000001',
    '20000000-0000-4000-8000-000000000001',
    1,
    'Introduce validated dataclass models',
    '10000000-0000-4000-8000-000000000001',
    '30000000-0000-4000-8000-000000000002',
    '30000000-0000-4000-8000-000000000001',
    'a100001',
    'open',
    FALSE
);

INSERT INTO pull_request_commits(pr_id, commit_id, position)
VALUES
(
    '50000000-0000-4000-8000-000000000001',
    'b200001',
    1
);

INSERT INTO pull_request_changes(pr_id, file_path, change_type)
VALUES
(
    '50000000-0000-4000-8000-000000000001',
    'models.py',
    'added'
),
(
    '50000000-0000-4000-8000-000000000001',
    'validation.py',
    'added'
);

INSERT INTO reviews(
    review_id,
    pr_id,
    reviewer_id,
    state,
    reviewed_commit_id
)
VALUES (
    '60000000-0000-4000-8000-000000000001',
    '50000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002',
    'approved',
    'b200001'
);

INSERT INTO review_discussions(
    discussion_id,
    pr_id,
    resolved,
    resolved_by,
    resolved_at
)
VALUES (
    '70000000-0000-4000-8000-000000000001',
    '50000000-0000-4000-8000-000000000001',
    TRUE,
    '10000000-0000-4000-8000-000000000003',
    NOW()
);

INSERT INTO review_comments(
    discussion_id,
    reviewer_id,
    file_path,
    line_number,
    body,
    resolved
)
VALUES (
    '70000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002',
    'models.py',
    25,
    'Validate the model identifier.',
    TRUE
);

INSERT INTO status_checks(
    pr_id,
    check_name,
    commit_id,
    state,
    details,
    completed_at
)
VALUES
(
    '50000000-0000-4000-8000-000000000001',
    'unit-tests',
    'b200001',
    'success',
    'All unit tests passed',
    NOW()
),
(
    '50000000-0000-4000-8000-000000000001',
    'security-scan',
    'b200001',
    'success',
    'Security scan passed',
    NOW()
);

-- ------------------------------------------------------------
-- RETRIEVAL: OPEN PULL REQUESTS
-- ------------------------------------------------------------

SELECT
    pr.pr_number,
    pr.title,
    pr.state,
    source.branch_name AS source_branch,
    target.branch_name AS target_branch,
    author.username AS author,
    pr.draft
FROM pull_requests pr
JOIN branches source
    ON source.branch_id = pr.source_branch_id
JOIN branches target
    ON target.branch_id = pr.target_branch_id
JOIN repository_users author
    ON author.user_id = pr.author_id
WHERE pr.state IN ('open', 'draft')
ORDER BY pr.created_at DESC;

-- ------------------------------------------------------------
-- RETRIEVAL: PROPOSED FILE CHANGES
-- ------------------------------------------------------------

SELECT
    pr.pr_number,
    changes.file_path,
    changes.change_type
FROM pull_requests pr
JOIN pull_request_changes changes
    ON changes.pr_id = pr.pr_id
ORDER BY pr.pr_number, changes.file_path;

-- ------------------------------------------------------------
-- EVALUATION: REVIEW DECISIONS
-- ------------------------------------------------------------

SELECT
    pr.pr_number,
    reviewer.username,
    decisions.state,
    decisions.reviewed_commit_id,
    decisions.submitted_at
FROM latest_reviewer_decisions decisions
JOIN pull_requests pr
    ON pr.pr_id = decisions.pr_id
JOIN repository_users reviewer
    ON reviewer.user_id = decisions.reviewer_id
ORDER BY pr.pr_number, reviewer.username;

-- ------------------------------------------------------------
-- AGGREGATION: REVIEWER ACTIVITY
-- ------------------------------------------------------------

SELECT
    reviewer.username,
    COUNT(*) AS total_reviews,
    COUNT(*) FILTER (
        WHERE reviews.state = 'approved'
    ) AS approvals,
    COUNT(*) FILTER (
        WHERE reviews.state = 'changes_requested'
    ) AS change_requests
FROM reviews
JOIN repository_users reviewer
    ON reviewer.user_id = reviews.reviewer_id
GROUP BY reviewer.user_id, reviewer.username
ORDER BY total_reviews DESC;

-- ------------------------------------------------------------
-- VALIDATION: STATUS CHECKS
-- ------------------------------------------------------------

SELECT
    pr.pr_number,
    required.check_name,
    COALESCE(latest.state::TEXT, 'missing') AS check_state,
    latest.commit_id,
    source.head_commit_id AS current_source_head,
    CASE
        WHEN latest.state = 'success'
         AND latest.commit_id = source.head_commit_id
        THEN TRUE
        ELSE FALSE
    END AS check_valid
FROM pull_requests pr
JOIN branches source
    ON source.branch_id = pr.source_branch_id
JOIN branch_protection_policies policy
    ON policy.branch_id = pr.target_branch_id
JOIN required_status_checks required
    ON required.policy_id = policy.policy_id
LEFT JOIN LATERAL (
    SELECT sc.state, sc.commit_id
    FROM status_checks sc
    WHERE sc.pr_id = pr.pr_id
      AND sc.check_name = required.check_name
    ORDER BY sc.started_at DESC
    LIMIT 1
) latest ON TRUE;

-- ------------------------------------------------------------
-- ELIGIBILITY: PR #1
-- ------------------------------------------------------------

SELECT *
FROM evaluate_merge_eligibility(
    '50000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000003',
    'squash'
);

-- ------------------------------------------------------------
-- FAILURE CASE: INELIGIBLE REVIEWER
-- ------------------------------------------------------------

-- This transaction deliberately tests self-review protection.
-- The exception is caught so the remaining script can continue.

DO $$
BEGIN
    BEGIN
        INSERT INTO reviews(
            pr_id,
            reviewer_id,
            state,
            reviewed_commit_id
        )
        VALUES (
            '50000000-0000-4000-8000-000000000001',
            '10000000-0000-4000-8000-000000000001',
            'approved',
            'b200001'
        );

        RAISE EXCEPTION 'Self-review test should have failed';
    EXCEPTION
        WHEN raise_exception THEN
            RAISE NOTICE 'Expected reviewer validation failure: %',
                SQLERRM;
    END;
END;
$$;

-- ------------------------------------------------------------
-- WORKFLOW: MERGE TRANSACTION
-- ------------------------------------------------------------

-- The merge commit is pre-created to keep commit creation and
-- branch advancement inside the relational transaction.

BEGIN;

CALL merge_pull_request(
    '50000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000003',
    'squash',
    'c300001'
);

COMMIT;

-- ------------------------------------------------------------
-- REPORT: FINAL REPOSITORY STATE
-- ------------------------------------------------------------

SELECT
    repository.repository_name,
    branch.branch_name,
    branch.head_commit_id,
    branch.version,
    branch.protected,
    branch.deleted
FROM branches branch
JOIN repositories repository
    ON repository.repository_id = branch.repository_id
ORDER BY branch.branch_name;

SELECT
    pr.pr_number,
    pr.title,
    pr.state,
    pr.merge_commit_id,
    pr.merged_at
FROM pull_requests pr
ORDER BY pr.pr_number;

-- ------------------------------------------------------------
-- REPORT: AUDIT HISTORY
-- ------------------------------------------------------------

SELECT
    audit.created_at,
    actor.username,
    audit.action,
    audit.entity_type,
    audit.entity_id,
    audit.details
FROM governance_audit audit
LEFT JOIN repository_users actor
    ON actor.user_id = audit.actor_id
ORDER BY audit.created_at DESC;

COMMIT;
