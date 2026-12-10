-- ============================================================
-- TYPE HINTS IN PYTHON
-- PostgreSQL 15+
--
-- Relational model for managing typed API contracts,
-- schema definitions, validation rules, type aliases,
-- generic parameters, static analysis findings and test runs.
--
-- Demonstrates:
--   Schemas
--   Relational integrity
--   Domains
--   ENUM types
--   JSONB
--   Arrays
--   Functions
--   Procedures
--   Triggers
--   Views
--   Recursive type references
--   CTEs
--   Transactions
--   Validation and reporting
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS python_typing;

SET search_path TO python_typing, public;

-- ------------------------------------------------------------
-- 1. Domain types
-- ------------------------------------------------------------

CREATE DOMAIN non_empty_text AS TEXT
CHECK (length(trim(VALUE)) > 0);

CREATE DOMAIN positive_integer AS INTEGER
CHECK (VALUE > 0);

CREATE TYPE annotation_category AS ENUM (
    'primitive',
    'collection',
    'union',
    'optional',
    'literal',
    'generic',
    'protocol',
    'typed_dict',
    'callable',
    'async',
    'alias',
    'annotated',
    'custom'
);

CREATE TYPE validation_status AS ENUM (
    'pending',
    'valid',
    'invalid',
    'warning'
);

CREATE TYPE analysis_status AS ENUM (
    'queued',
    'running',
    'completed',
    'failed'
);

CREATE TYPE finding_severity AS ENUM (
    'info',
    'low',
    'medium',
    'high',
    'critical'
);

-- ------------------------------------------------------------
-- 2. Projects
-- ------------------------------------------------------------

CREATE TABLE projects (
    project_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    project_name non_empty_text NOT NULL UNIQUE,

    python_version VARCHAR(20) NOT NULL
        CHECK (python_version ~ '^[0-9]+\.[0-9]+$'),

    strict_mode BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- 3. Modules
-- ------------------------------------------------------------

CREATE TABLE modules (
    module_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    project_id BIGINT NOT NULL
        REFERENCES projects(project_id)
        ON DELETE CASCADE,

    module_name non_empty_text NOT NULL,

    module_path non_empty_text NOT NULL,

    is_package BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT unique_project_module
        UNIQUE (project_id, module_name),

    CONSTRAINT unique_project_module_path
        UNIQUE (project_id, module_path)
);

CREATE INDEX idx_modules_project
    ON modules(project_id);

-- ------------------------------------------------------------
-- 4. Type definitions
-- ------------------------------------------------------------

CREATE TABLE type_definitions (
    type_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    project_id BIGINT NOT NULL
        REFERENCES projects(project_id)
        ON DELETE CASCADE,

    type_name non_empty_text NOT NULL,

    category annotation_category NOT NULL,

    definition JSONB NOT NULL DEFAULT '{}'::jsonb,

    description TEXT,

    is_builtin BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT unique_project_type
        UNIQUE (project_id, type_name),

    CONSTRAINT definition_must_be_object
        CHECK (jsonb_typeof(definition) = 'object')
);

CREATE INDEX idx_type_definitions_project_category
    ON type_definitions(project_id, category);

CREATE INDEX idx_type_definitions_definition
    ON type_definitions USING GIN(definition);

-- ------------------------------------------------------------
-- 5. Generic type parameters
-- ------------------------------------------------------------

CREATE TABLE generic_parameters (
    parameter_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    type_id BIGINT NOT NULL
        REFERENCES type_definitions(type_id)
        ON DELETE CASCADE,

    parameter_name non_empty_text NOT NULL,

    position INTEGER NOT NULL
        CHECK (position >= 0),

    variance VARCHAR(12) NOT NULL DEFAULT 'invariant'
        CHECK (
            variance IN (
                'invariant',
                'covariant',
                'contravariant'
            )
        ),

    bound_type_id BIGINT
        REFERENCES type_definitions(type_id)
        ON DELETE RESTRICT,

    UNIQUE (type_id, parameter_name),
    UNIQUE (type_id, position)
);

CREATE INDEX idx_generic_parameters_type
    ON generic_parameters(type_id);

-- ------------------------------------------------------------
-- 6. Module symbols
-- ------------------------------------------------------------

CREATE TABLE symbols (
    symbol_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    module_id BIGINT NOT NULL
        REFERENCES modules(module_id)
        ON DELETE CASCADE,

    symbol_name non_empty_text NOT NULL,

    symbol_kind VARCHAR(20) NOT NULL
        CHECK (
            symbol_kind IN (
                'variable',
                'function',
                'class',
                'parameter',
                'return',
                'constant',
                'property'
            )
        ),

    declared_type_id BIGINT
        REFERENCES type_definitions(type_id)
        ON DELETE RESTRICT,

    line_number positive_integer,

    is_public BOOLEAN NOT NULL DEFAULT TRUE,

    UNIQUE (module_id, symbol_name, symbol_kind)
);

CREATE INDEX idx_symbols_module
    ON symbols(module_id);

CREATE INDEX idx_symbols_declared_type
    ON symbols(declared_type_id);

-- ------------------------------------------------------------
-- 7. Function signatures
-- ------------------------------------------------------------

CREATE TABLE function_signatures (
    signature_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    symbol_id BIGINT NOT NULL UNIQUE
        REFERENCES symbols(symbol_id)
        ON DELETE CASCADE,

    return_type_id BIGINT
        REFERENCES type_definitions(type_id)
        ON DELETE RESTRICT,

    is_async BOOLEAN NOT NULL DEFAULT FALSE,

    is_generator BOOLEAN NOT NULL DEFAULT FALSE,

    has_overload BOOLEAN NOT NULL DEFAULT FALSE,

    documentation TEXT
);

CREATE TABLE function_parameters (
    function_parameter_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    signature_id BIGINT NOT NULL
        REFERENCES function_signatures(signature_id)
        ON DELETE CASCADE,

    parameter_name non_empty_text NOT NULL,

    position INTEGER NOT NULL
        CHECK (position >= 0),

    parameter_type_id BIGINT
        REFERENCES type_definitions(type_id)
        ON DELETE RESTRICT,

    parameter_kind VARCHAR(20) NOT NULL DEFAULT 'positional'
        CHECK (
            parameter_kind IN (
                'positional',
                'keyword',
                'positional_only',
                'keyword_only',
                'variadic',
                'variadic_keyword'
            )
        ),

    is_optional BOOLEAN NOT NULL DEFAULT FALSE,

    default_value JSONB,

    UNIQUE (signature_id, parameter_name),
    UNIQUE (signature_id, position)
);

CREATE INDEX idx_function_parameters_signature
    ON function_parameters(signature_id);

-- ------------------------------------------------------------
-- 8. Type relationships
-- ------------------------------------------------------------

CREATE TABLE type_relationships (
    relationship_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    source_type_id BIGINT NOT NULL
        REFERENCES type_definitions(type_id)
        ON DELETE CASCADE,

    target_type_id BIGINT NOT NULL
        REFERENCES type_definitions(type_id)
        ON DELETE RESTRICT,

    relationship_kind VARCHAR(20) NOT NULL
        CHECK (
            relationship_kind IN (
                'contains',
                'inherits',
                'implements',
                'union_member',
                'alias_of',
                'bound_to'
            )
        ),

    position INTEGER NOT NULL DEFAULT 0
        CHECK (position >= 0),

    CHECK (source_type_id <> target_type_id),

    UNIQUE (
        source_type_id,
        target_type_id,
        relationship_kind
    )
);

CREATE INDEX idx_type_relationship_source
    ON type_relationships(source_type_id);

CREATE INDEX idx_type_relationship_target
    ON type_relationships(target_type_id);

-- ------------------------------------------------------------
-- 9. Validation rules
-- ------------------------------------------------------------

CREATE TABLE validation_rules (
    rule_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    rule_code VARCHAR(50) NOT NULL UNIQUE,

    rule_name non_empty_text NOT NULL,

    category annotation_category,

    severity finding_severity NOT NULL DEFAULT 'medium',

    rule_definition JSONB NOT NULL DEFAULT '{}'::jsonb,

    enabled BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT rule_definition_object
        CHECK (jsonb_typeof(rule_definition) = 'object')
);

INSERT INTO validation_rules (
    rule_code,
    rule_name,
    category,
    severity,
    rule_definition
)
VALUES
(
    'PY001',
    'Public functions should declare return types',
    'primitive',
    'medium',
    '{"require_return_annotation": true}'::jsonb
),
(
    'PY002',
    'Collection types should declare element types',
    'collection',
    'high',
    '{"require_element_type": true}'::jsonb
),
(
    'PY003',
    'Optional values must represent nullable behavior',
    'optional',
    'high',
    '{"require_null_handling": true}'::jsonb
),
(
    'PY004',
    'Generic parameters must be declared',
    'generic',
    'medium',
    '{"require_type_parameters": true}'::jsonb
),
(
    'PY005',
    'Function parameters should have annotations',
    'primitive',
    'medium',
    '{"require_parameter_annotations": true}'::jsonb
),
(
    'PY006',
    'Async functions should expose appropriate return types',
    'async',
    'high',
    '{"require_awaitable_return": true}'::jsonb
),
(
    'PY007',
    'Type aliases should resolve to valid types',
    'alias',
    'high',
    '{"require_valid_target": true}'::jsonb
);

-- ------------------------------------------------------------
-- 10. Static analysis runs
-- ------------------------------------------------------------

CREATE TABLE analysis_runs (
    analysis_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    project_id BIGINT NOT NULL
        REFERENCES projects(project_id)
        ON DELETE CASCADE,

    status analysis_status NOT NULL DEFAULT 'queued',

    analyzer_name non_empty_text NOT NULL,

    strict_mode BOOLEAN NOT NULL DEFAULT FALSE,

    started_at TIMESTAMPTZ,

    completed_at TIMESTAMPTZ,

    error_message TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (
        completed_at IS NULL
        OR started_at IS NULL
        OR completed_at >= started_at
    )
);

CREATE INDEX idx_analysis_project_status
    ON analysis_runs(project_id, status);

CREATE INDEX idx_analysis_created
    ON analysis_runs(created_at DESC);

-- ------------------------------------------------------------
-- 11. Analysis findings
-- ------------------------------------------------------------

CREATE TABLE analysis_findings (
    finding_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    analysis_id BIGINT NOT NULL
        REFERENCES analysis_runs(analysis_id)
        ON DELETE CASCADE,

    symbol_id BIGINT
        REFERENCES symbols(symbol_id)
        ON DELETE SET NULL,

    rule_id BIGINT NOT NULL
        REFERENCES validation_rules(rule_id)
        ON DELETE RESTRICT,

    severity finding_severity NOT NULL,

    status validation_status NOT NULL DEFAULT 'pending',

    message non_empty_text NOT NULL,

    line_number positive_integer,

    suggested_type_id BIGINT
        REFERENCES type_definitions(type_id)
        ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_findings_analysis_severity
    ON analysis_findings(analysis_id, severity);

CREATE INDEX idx_findings_symbol
    ON analysis_findings(symbol_id);

CREATE INDEX idx_findings_status
    ON analysis_findings(status);

-- ------------------------------------------------------------
-- 12. Trigger: update timestamps
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION update_modified_timestamp()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_projects_updated
BEFORE UPDATE ON projects
FOR EACH ROW
EXECUTE FUNCTION update_modified_timestamp();

-- ------------------------------------------------------------
-- 13. Trigger: validate type relationships
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_type_relationship()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    source_project BIGINT;
    target_project BIGINT;
BEGIN
    SELECT project_id
    INTO source_project
    FROM type_definitions
    WHERE type_id = NEW.source_type_id;

    SELECT project_id
    INTO target_project
    FROM type_definitions
    WHERE type_id = NEW.target_type_id;

    IF source_project IS NULL OR target_project IS NULL THEN
        RAISE EXCEPTION 'Referenced type does not exist.';
    END IF;

    IF source_project <> target_project THEN
        RAISE EXCEPTION
            'Types from different projects cannot be linked.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_type_relationship
BEFORE INSERT OR UPDATE ON type_relationships
FOR EACH ROW
EXECUTE FUNCTION validate_type_relationship();

-- ------------------------------------------------------------
-- 14. Trigger: validate analysis state transitions
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_analysis_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status = 'completed' AND NEW.status <> 'completed' THEN
        RAISE EXCEPTION
            'Completed analysis cannot return to another state.';
    END IF;

    IF OLD.status = 'failed' AND NEW.status = 'running' THEN
        RAISE EXCEPTION
            'Failed analysis must be retried as a new run.';
    END IF;

    IF NEW.status = 'running' AND NEW.started_at IS NULL THEN
        NEW.started_at := CURRENT_TIMESTAMP;
    END IF;

    IF NEW.status IN ('completed', 'failed')
       AND NEW.completed_at IS NULL THEN
        NEW.completed_at := CURRENT_TIMESTAMP;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_analysis_state
BEFORE UPDATE ON analysis_runs
FOR EACH ROW
EXECUTE FUNCTION validate_analysis_transition();

-- ------------------------------------------------------------
-- 15. Function: validate a type definition
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_type_definition(
    p_type_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
DECLARE
    current_type type_definitions%ROWTYPE;
BEGIN
    SELECT *
    INTO current_type
    FROM type_definitions
    WHERE type_id = p_type_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Type definition % does not exist.', p_type_id;
    END IF;

    IF jsonb_typeof(current_type.definition) <> 'object' THEN
        RETURN FALSE;
    END IF;

    CASE current_type.category

        WHEN 'primitive' THEN
            RETURN current_type.definition ? 'python_type';

        WHEN 'collection' THEN
            RETURN current_type.definition ? 'element_type';

        WHEN 'union' THEN
            RETURN current_type.definition ? 'members'
                AND jsonb_typeof(
                    current_type.definition -> 'members'
                ) = 'array'
                AND jsonb_array_length(
                    current_type.definition -> 'members'
                ) > 0;

        WHEN 'optional' THEN
            RETURN current_type.definition ? 'inner_type';

        WHEN 'generic' THEN
            RETURN EXISTS (
                SELECT 1
                FROM generic_parameters
                WHERE type_id = p_type_id
            );

        WHEN 'literal' THEN
            RETURN current_type.definition ? 'values'
                AND jsonb_typeof(
                    current_type.definition -> 'values'
                ) = 'array';

        WHEN 'callable' THEN
            RETURN current_type.definition ? 'arguments'
                AND current_type.definition ? 'return_type';

        ELSE
            RETURN TRUE;

    END CASE;
END;
$$;

-- ------------------------------------------------------------
-- 16. Function: determine project typing quality
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION project_typing_score(
    p_project_id BIGINT
)
RETURNS NUMERIC(5,2)
LANGUAGE plpgsql
AS $$
DECLARE
    total_symbols BIGINT;
    annotated_symbols BIGINT;
BEGIN
    SELECT
        COUNT(*),
        COUNT(*) FILTER (
            WHERE declared_type_id IS NOT NULL
        )
    INTO total_symbols, annotated_symbols
    FROM symbols s
    JOIN modules m
        ON m.module_id = s.module_id
    WHERE m.project_id = p_project_id;

    IF total_symbols = 0 THEN
        RETURN 0;
    END IF;

    RETURN ROUND(
        annotated_symbols::NUMERIC
        / total_symbols::NUMERIC * 100,
        2
    );
END;
$$;

-- ------------------------------------------------------------
-- 17. Procedure: start an analysis run
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE start_analysis(
    p_project_id BIGINT,
    p_analyzer_name TEXT,
    p_strict_mode BOOLEAN,
    INOUT p_analysis_id BIGINT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM projects
        WHERE project_id = p_project_id
    ) THEN
        RAISE EXCEPTION 'Project does not exist.';
    END IF;

    IF trim(p_analyzer_name) = '' THEN
        RAISE EXCEPTION 'Analyzer name is required.';
    END IF;

    INSERT INTO analysis_runs (
        project_id,
        status,
        analyzer_name,
        strict_mode
    )
    VALUES (
        p_project_id,
        'running',
        p_analyzer_name,
        p_strict_mode
    )
    RETURNING analysis_id INTO p_analysis_id;
END;
$$;

-- ------------------------------------------------------------
-- 18. View: annotated symbol inventory
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW v_symbol_inventory AS
SELECT
    p.project_name,
    m.module_name,
    s.symbol_name,
    s.symbol_kind,
    td.type_name,
    td.category,
    s.line_number,
    CASE
        WHEN s.declared_type_id IS NULL THEN FALSE
        ELSE TRUE
    END AS is_annotated
FROM symbols s
JOIN modules m
    ON m.module_id = s.module_id
JOIN projects p
    ON p.project_id = m.project_id
LEFT JOIN type_definitions td
    ON td.type_id = s.declared_type_id;

-- ------------------------------------------------------------
-- 19. View: analysis quality report
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW v_analysis_quality AS
SELECT
    ar.analysis_id,
    p.project_name,
    ar.analyzer_name,
    ar.status,
    COUNT(af.finding_id) AS total_findings,
    COUNT(af.finding_id) FILTER (
        WHERE af.severity = 'critical'
    ) AS critical_findings,
    COUNT(af.finding_id) FILTER (
        WHERE af.severity = 'high'
    ) AS high_findings,
    COUNT(af.finding_id) FILTER (
        WHERE af.status = 'valid'
    ) AS resolved_findings
FROM analysis_runs ar
JOIN projects p
    ON p.project_id = ar.project_id
LEFT JOIN analysis_findings af
    ON af.analysis_id = ar.analysis_id
GROUP BY
    ar.analysis_id,
    p.project_name,
    ar.analyzer_name,
    ar.status;

-- ------------------------------------------------------------
-- 20. Sample project
-- ------------------------------------------------------------

INSERT INTO projects (
    project_name,
    python_version,
    strict_mode
)
VALUES (
    'repository-type-safety',
    '3.12',
    TRUE
);

INSERT INTO modules (
    project_id,
    module_name,
    module_path,
    is_package
)
SELECT
    project_id,
    'repository',
    'src/repository.py',
    FALSE
FROM projects
WHERE project_name = 'repository-type-safety';

-- ------------------------------------------------------------
-- 21. Built-in and custom type definitions
-- ------------------------------------------------------------

INSERT INTO type_definitions (
    project_id,
    type_name,
    category,
    definition,
    is_builtin
)
SELECT
    project_id,
    definitions.type_name,
    definitions.category::annotation_category,
    definitions.definition,
    definitions.is_builtin
FROM projects
CROSS JOIN (
    VALUES
    (
        'int',
        'primitive',
        '{"python_type":"int"}'::jsonb,
        TRUE
    ),
    (
        'str',
        'primitive',
        '{"python_type":"str"}'::jsonb,
        TRUE
    ),
    (
        'bool',
        'primitive',
        '{"python_type":"bool"}'::jsonb,
        TRUE
    ),
    (
        'float',
        'primitive',
        '{"python_type":"float"}'::jsonb,
        TRUE
    ),
    (
        'list[str]',
        'collection',
        '{"container":"list","element_type":"str"}'::jsonb,
        FALSE
    ),
    (
        'int | str',
        'union',
        '{"members":["int","str"]}'::jsonb,
        FALSE
    ),
    (
        'str | None',
        'optional',
        '{"inner_type":"str","nullable":true}'::jsonb,
        FALSE
    ),
    (
        'RepositoryId',
        'alias',
        '{"target":"int","semantic":"repository_identifier"}'::jsonb,
        FALSE
    ),
    (
        'Callable[[int,int],int]',
        'callable',
        '{"arguments":["int","int"],"return_type":"int"}'::jsonb,
        FALSE
    ),
    (
        'Annotated[int,Positive]',
        'annotated',
        '{"base_type":"int","metadata":"positive"}'::jsonb,
        FALSE
    )
) AS definitions(
    type_name,
    category,
    definition,
    is_builtin
)
WHERE project_name = 'repository-type-safety';

-- ------------------------------------------------------------
-- 22. Generic parameters
-- ------------------------------------------------------------

INSERT INTO generic_parameters (
    type_id,
    parameter_name,
    position,
    variance
)
SELECT
    type_id,
    'T',
    0,
    'invariant'
FROM type_definitions
WHERE type_name = 'list[str]'
AND project_id = (
    SELECT project_id
    FROM projects
    WHERE project_name = 'repository-type-safety'
);

-- ------------------------------------------------------------
-- 23. Symbols
-- ------------------------------------------------------------

INSERT INTO symbols (
    module_id,
    symbol_name,
    symbol_kind,
    declared_type_id,
    line_number,
    is_public
)
SELECT
    m.module_id,
    sample.symbol_name,
    sample.symbol_kind,
    td.type_id,
    sample.line_number,
    TRUE
FROM modules m
CROSS JOIN (
    VALUES
    ('repository_id', 'variable', 'RepositoryId', 10),
    ('repository_name', 'variable', 'str', 11),
    ('commit_count', 'function', 'int', 20),
    ('language_tags', 'variable', 'list[str]', 25),
    ('status', 'variable', 'str | None', 30)
) AS sample(
    symbol_name,
    symbol_kind,
    type_name,
    line_number
)
JOIN type_definitions td
    ON td.type_name = sample.type_name
    AND td.project_id = (
        SELECT project_id
        FROM projects
        WHERE project_name = 'repository-type-safety'
    )
WHERE m.module_name = 'repository';

-- ------------------------------------------------------------
-- 24. Function signatures
-- ------------------------------------------------------------

INSERT INTO function_signatures (
    symbol_id,
    return_type_id,
    is_async,
    documentation
)
SELECT
    s.symbol_id,
    td.type_id,
    FALSE,
    'Returns the number of repository commits.'
FROM symbols s
JOIN modules m
    ON m.module_id = s.module_id
JOIN type_definitions td
    ON td.type_name = 'int'
    AND td.project_id = (
        SELECT project_id
        FROM projects
        WHERE project_name = 'repository-type-safety'
    )
WHERE s.symbol_name = 'commit_count'
AND m.module_name = 'repository';

-- ------------------------------------------------------------
-- 25. Function parameters
-- ------------------------------------------------------------

INSERT INTO function_parameters (
    signature_id,
    parameter_name,
    position,
    parameter_type_id,
    parameter_kind,
    is_optional
)
SELECT
    fs.signature_id,
    'repository_id',
    0,
    td.type_id,
    'positional',
    FALSE
FROM function_signatures fs
JOIN symbols s
    ON s.symbol_id = fs.symbol_id
JOIN modules m
    ON m.module_id = s.module_id
JOIN type_definitions td
    ON td.type_name = 'int'
    AND td.project_id = (
        SELECT project_id
        FROM projects
        WHERE project_name = 'repository-type-safety'
    )
WHERE s.symbol_name = 'commit_count'
AND m.module_name = 'repository';

-- ------------------------------------------------------------
-- 26. Type relationships
-- ------------------------------------------------------------

INSERT INTO type_relationships (
    source_type_id,
    target_type_id,
    relationship_kind,
    position
)
SELECT
    source.type_id,
    target.type_id,
    'contains',
    0
FROM type_definitions source
JOIN type_definitions target
    ON target.type_name = 'str'
    AND target.project_id = source.project_id
WHERE source.type_name = 'list[str]'
AND source.project_id = (
    SELECT project_id
    FROM projects
    WHERE project_name = 'repository-type-safety'
);

-- ------------------------------------------------------------
-- 27. Static analysis run
-- ------------------------------------------------------------

CALL start_analysis(
    (
        SELECT project_id
        FROM projects
        WHERE project_name = 'repository-type-safety'
    ),
    'repository-type-checker',
    TRUE,
    NULL
);

-- ------------------------------------------------------------
-- 28. Analysis findings
-- ------------------------------------------------------------

INSERT INTO analysis_findings (
    analysis_id,
    symbol_id,
    rule_id,
    severity,
    status,
    message,
    line_number
)
SELECT
    ar.analysis_id,
    s.symbol_id,
    vr.rule_id,
    'medium',
    'valid',
    'Function return annotation is declared.',
    s.line_number
FROM analysis_runs ar
JOIN projects p
    ON p.project_id = ar.project_id
JOIN modules m
    ON m.project_id = p.project_id
JOIN symbols s
    ON s.module_id = m.module_id
JOIN validation_rules vr
    ON vr.rule_code = 'PY001'
WHERE p.project_name = 'repository-type-safety'
AND s.symbol_name = 'commit_count';

-- ------------------------------------------------------------
-- 29. Complete analysis
-- ------------------------------------------------------------

UPDATE analysis_runs
SET
    status = 'completed',
    completed_at = CURRENT_TIMESTAMP
WHERE analyzer_name = 'repository-type-checker'
AND status = 'running';

COMMIT;

-- ============================================================
-- 30. Retrieval queries
-- ============================================================

-- All project types.
SELECT
    type_name,
    category,
    definition
FROM type_definitions
WHERE project_id = (
    SELECT project_id
    FROM projects
    WHERE project_name = 'repository-type-safety'
)
ORDER BY category, type_name;

-- All function signatures and return types.
SELECT
    s.symbol_name,
    rt.type_name AS return_type,
    fs.is_async,
    fs.is_generator
FROM function_signatures fs
JOIN symbols s
    ON s.symbol_id = fs.symbol_id
LEFT JOIN type_definitions rt
    ON rt.type_id = fs.return_type_id;

-- Annotated symbol inventory.
SELECT *
FROM v_symbol_inventory
ORDER BY module_name, line_number;

-- ============================================================
-- 31. Validation queries
-- ============================================================

-- Identify types with incomplete definitions.
SELECT
    type_id,
    type_name,
    category
FROM type_definitions
WHERE NOT validate_type_definition(type_id);

-- Identify symbols without declared types.
SELECT
    module_name,
    symbol_name,
    symbol_kind,
    line_number
FROM v_symbol_inventory
WHERE NOT is_annotated;

-- Identify functions without return annotations.
SELECT
    s.symbol_name,
    m.module_name
FROM symbols s
JOIN modules m
    ON m.module_id = s.module_id
LEFT JOIN function_signatures fs
    ON fs.symbol_id = s.symbol_id
WHERE s.symbol_kind = 'function'
AND (
    fs.signature_id IS NULL
    OR fs.return_type_id IS NULL
);

-- ============================================================
-- 32. Aggregation and quality reporting
-- ============================================================

SELECT
    project_name,
    project_id,
    project_typing_score(project_id) AS typing_percentage
FROM projects;

SELECT
    category,
    COUNT(*) AS type_count
FROM type_definitions
GROUP BY category
ORDER BY type_count DESC;

SELECT
    *
FROM v_analysis_quality
ORDER BY analysis_id DESC;

-- ============================================================
-- 33. Recursive type relationship traversal
-- ============================================================

WITH RECURSIVE type_tree AS (
    SELECT
        source_type_id,
        target_type_id,
        relationship_kind,
        1 AS depth,
        ARRAY[source_type_id, target_type_id] AS visited
    FROM type_relationships
    WHERE relationship_kind = 'contains'

    UNION ALL

    SELECT
        tree.source_type_id,
        relationship.target_type_id,
        relationship.relationship_kind,
        tree.depth + 1,
        tree.visited || relationship.target_type_id
    FROM type_tree tree
    JOIN type_relationships relationship
        ON relationship.source_type_id = tree.target_type_id
    WHERE relationship.target_type_id <> ALL(tree.visited)
    AND tree.depth < 20
)
SELECT
    root.type_name AS root_type,
    child.type_name AS related_type,
    tree.relationship_kind,
    tree.depth
FROM type_tree tree
JOIN type_definitions root
    ON root.type_id = tree.source_type_id
JOIN type_definitions child
    ON child.type_id = tree.target_type_id
ORDER BY root_type, depth;

-- ============================================================
-- 34. Analysis evaluation
-- ============================================================

SELECT
    p.project_name,
    COUNT(DISTINCT s.symbol_id) AS total_symbols,
    COUNT(DISTINCT s.symbol_id) FILTER (
        WHERE s.declared_type_id IS NOT NULL
    ) AS annotated_symbols,
    COUNT(DISTINCT af.finding_id) AS findings
FROM projects p
LEFT JOIN modules m
    ON m.project_id = p.project_id
LEFT JOIN symbols s
    ON s.module_id = m.module_id
LEFT JOIN analysis_runs ar
    ON ar.project_id = p.project_id
LEFT JOIN analysis_findings af
    ON af.analysis_id = ar.analysis_id
GROUP BY p.project_id, p.project_name;

-- ============================================================
-- 35. Transactional failure demonstration
-- ============================================================

-- The following transaction intentionally fails and rolls back.
-- The project data remains unchanged.

BEGIN;

SAVEPOINT before_invalid_record;

DO $$
BEGIN
    BEGIN
        INSERT INTO projects (
            project_name,
            python_version
        )
        VALUES (
            'invalid-python-project',
            'not-a-version'
        );
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE
                'Invalid Python version rejected as expected.';
    END;
END;
$$;

ROLLBACK;

-- ============================================================
-- 36. Operational inspection
-- ============================================================

SELECT
    project_name,
    python_version,
    strict_mode,
    created_at,
    updated_at
FROM projects;

SELECT
    analysis_id,
    analyzer_name,
    status,
    started_at,
    completed_at,
    error_message
FROM analysis_runs
ORDER BY created_at DESC;

SELECT
    rule_code,
    rule_name,
    severity,
    enabled
FROM validation_rules
WHERE enabled = TRUE
ORDER BY rule_code;
