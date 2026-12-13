/*
 * Namespaces and Scope in Detail
 * PostgreSQL implementation of namespace-aware lexical scope.
 *
 * Features:
 * - Independent namespaces.
 * - Nested lexical scopes.
 * - Variable declaration and shadowing.
 * - Parent-scope lookup.
 * - Assignment to nearest declaration.
 * - Namespace-qualified lookup.
 * - Visible-variable inspection.
 * - Constraints, validation and transactional operations.
 *
 * Run:
 *   psql -U postgres -d your_database -f namespaces_scope.sql
 */

CREATE SCHEMA IF NOT EXISTS scope_demo;

SET search_path TO scope_demo, pg_catalog;

-- ---------------------------------------------------------
-- 1. Namespace registry
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS namespaces (
    namespace_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    namespace_name TEXT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_namespace_name CHECK (
        namespace_name ~ '^[A-Za-z_][A-Za-z0-9_]*$'
    )
);

-- ---------------------------------------------------------
-- 2. Scope hierarchy
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS scopes (
    scope_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    namespace_id BIGINT NOT NULL
        REFERENCES namespaces(namespace_id)
        ON DELETE CASCADE,

    parent_scope_id BIGINT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT unique_scope_namespace
        UNIQUE (namespace_id, scope_id),

    CONSTRAINT valid_scope_parent
        FOREIGN KEY (namespace_id, parent_scope_id)
        REFERENCES scopes(namespace_id, scope_id),

    CONSTRAINT no_self_parent
        CHECK (
            parent_scope_id IS NULL
            OR parent_scope_id <> scope_id
        )
);

CREATE INDEX IF NOT EXISTS idx_scopes_parent
    ON scopes(namespace_id, parent_scope_id);

-- ---------------------------------------------------------
-- 3. Variable bindings
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS bindings (
    binding_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    namespace_id BIGINT NOT NULL,

    scope_id BIGINT NOT NULL,

    variable_name TEXT NOT NULL,

    variable_value TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_variable_name CHECK (
        variable_name ~ '^[A-Za-z_][A-Za-z0-9_]*$'
    ),

    CONSTRAINT unique_variable_per_scope
        UNIQUE (scope_id, variable_name),

    CONSTRAINT binding_scope_namespace_fk
        FOREIGN KEY (namespace_id, scope_id)
        REFERENCES scopes(namespace_id, scope_id)
        ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_bindings_namespace_variable
    ON bindings(namespace_id, variable_name);

-- ---------------------------------------------------------
-- 4. Automatic root-scope creation
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION create_namespace_root()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = scope_demo, pg_catalog
AS $$
BEGIN
    INSERT INTO scopes (
        namespace_id,
        parent_scope_id
    )
    VALUES (
        NEW.namespace_id,
        NULL
    );

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_create_namespace_root
ON namespaces;

CREATE TRIGGER trg_create_namespace_root
AFTER INSERT ON namespaces
FOR EACH ROW
EXECUTE FUNCTION create_namespace_root();

-- ---------------------------------------------------------
-- 5. Identifier validation
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_identifier(
    p_name TEXT
)
RETURNS VOID
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
    IF p_name IS NULL
       OR p_name !~ '^[A-Za-z_][A-Za-z0-9_]*$' THEN
        RAISE EXCEPTION 'Invalid identifier: %', p_name
            USING ERRCODE = '22023';
    END IF;
END;
$$;

-- ---------------------------------------------------------
-- 6. Create or select namespace
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION create_namespace(
    p_name TEXT
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = scope_demo, pg_catalog
AS $$
DECLARE
    v_namespace_id BIGINT;
BEGIN
    PERFORM validate_identifier(p_name);

    INSERT INTO namespaces(namespace_name)
    VALUES (p_name)
    ON CONFLICT (namespace_name)
    DO NOTHING;

    SELECT namespace_id
    INTO STRICT v_namespace_id
    FROM namespaces
    WHERE namespace_name = p_name;

    RETURN v_namespace_id;
END;
$$;

-- ---------------------------------------------------------
-- 7. Get namespace root scope
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION get_root_scope(
    p_namespace_id BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = scope_demo, pg_catalog
AS $$
DECLARE
    v_scope_id BIGINT;
BEGIN
    SELECT scope_id
    INTO v_scope_id
    FROM scopes
    WHERE namespace_id = p_namespace_id
      AND parent_scope_id IS NULL;

    IF v_scope_id IS NULL THEN
        RAISE EXCEPTION
            'Root scope not found for namespace %',
            p_namespace_id;
    END IF;

    RETURN v_scope_id;
END;
$$;

-- ---------------------------------------------------------
-- 8. Enter nested scope
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION enter_scope(
    p_namespace_id BIGINT,
    p_parent_scope_id BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = scope_demo, pg_catalog
AS $$
DECLARE
    v_scope_id BIGINT;
BEGIN
    PERFORM 1
    FROM scopes
    WHERE namespace_id = p_namespace_id
      AND scope_id = p_parent_scope_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Parent scope does not belong to namespace %',
            p_namespace_id;
    END IF;

    INSERT INTO scopes (
        namespace_id,
        parent_scope_id
    )
    VALUES (
        p_namespace_id,
        p_parent_scope_id
    )
    RETURNING scope_id INTO v_scope_id;

    RETURN v_scope_id;
END;
$$;

-- ---------------------------------------------------------
-- 9. Exit current scope
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION exit_scope(
    p_namespace_id BIGINT,
    p_scope_id BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = scope_demo, pg_catalog
AS $$
DECLARE
    v_parent_id BIGINT;
BEGIN
    SELECT parent_scope_id
    INTO v_parent_id
    FROM scopes
    WHERE namespace_id = p_namespace_id
      AND scope_id = p_scope_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Scope % does not exist', p_scope_id;
    END IF;

    IF v_parent_id IS NULL THEN
        RAISE EXCEPTION 'Cannot exit the root scope';
    END IF;

    RETURN v_parent_id;
END;
$$;

-- ---------------------------------------------------------
-- 10. Declare variable in current scope
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION declare_variable(
    p_namespace_id BIGINT,
    p_scope_id BIGINT,
    p_name TEXT,
    p_value TEXT
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = scope_demo, pg_catalog
AS $$
DECLARE
    v_binding_id BIGINT;
BEGIN
    PERFORM validate_identifier(p_name);

    IF p_value IS NULL THEN
        RAISE EXCEPTION 'Variable value cannot be NULL';
    END IF;

    PERFORM 1
    FROM scopes
    WHERE namespace_id = p_namespace_id
      AND scope_id = p_scope_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid scope for namespace';
    END IF;

    INSERT INTO bindings (
        namespace_id,
        scope_id,
        variable_name,
        variable_value
    )
    VALUES (
        p_namespace_id,
        p_scope_id,
        p_name,
        p_value
    )
    RETURNING binding_id INTO v_binding_id;

    RETURN v_binding_id;
END;
$$;

-- ---------------------------------------------------------
-- 11. Resolve variable in lexical scope chain
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION lookup_variable(
    p_namespace_id BIGINT,
    p_scope_id BIGINT,
    p_name TEXT
)
RETURNS TEXT
LANGUAGE plpgsql
SET search_path = scope_demo, pg_catalog
AS $$
DECLARE
    v_value TEXT;
BEGIN
    PERFORM validate_identifier(p_name);

    IF NOT EXISTS (
        SELECT 1
        FROM scopes
        WHERE namespace_id = p_namespace_id
          AND scope_id = p_scope_id
    ) THEN
        RAISE EXCEPTION 'Invalid scope for namespace';
    END IF;

    WITH RECURSIVE scope_chain AS (
        SELECT
            scope_id,
            parent_scope_id,
            0 AS depth
        FROM scopes
        WHERE namespace_id = p_namespace_id
          AND scope_id = p_scope_id

        UNION ALL

        SELECT
            parent.scope_id,
            parent.parent_scope_id,
            child.depth + 1
        FROM scopes parent
        JOIN scope_chain child
          ON parent.scope_id = child.parent_scope_id
         AND parent.namespace_id = p_namespace_id
    )
    SELECT b.variable_value
    INTO v_value
    FROM scope_chain sc
    JOIN bindings b
      ON b.scope_id = sc.scope_id
     AND b.namespace_id = p_namespace_id
    WHERE b.variable_name = p_name
    ORDER BY sc.depth
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Variable % not found', p_name;
    END IF;

    RETURN v_value;
END;
$$;

-- ---------------------------------------------------------
-- 12. Assign nearest existing variable
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION assign_variable(
    p_namespace_id BIGINT,
    p_scope_id BIGINT,
    p_name TEXT,
    p_value TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SET search_path = scope_demo, pg_catalog
AS $$
DECLARE
    v_binding_id BIGINT;
BEGIN
    PERFORM validate_identifier(p_name);

    IF p_value IS NULL THEN
        RAISE EXCEPTION 'Variable value cannot be NULL';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM scopes
        WHERE namespace_id = p_namespace_id
          AND scope_id = p_scope_id
    ) THEN
        RAISE EXCEPTION 'Invalid scope for namespace';
    END IF;

    WITH RECURSIVE scope_chain AS (
        SELECT
            scope_id,
            parent_scope_id,
            0 AS depth
        FROM scopes
        WHERE namespace_id = p_namespace_id
          AND scope_id = p_scope_id

        UNION ALL

        SELECT
            parent.scope_id,
            parent.parent_scope_id,
            child.depth + 1
        FROM scopes parent
        JOIN scope_chain child
          ON parent.scope_id = child.parent_scope_id
         AND parent.namespace_id = p_namespace_id
    )
    SELECT b.binding_id
    INTO v_binding_id
    FROM scope_chain sc
    JOIN bindings b
      ON b.scope_id = sc.scope_id
     AND b.namespace_id = p_namespace_id
    WHERE b.variable_name = p_name
    ORDER BY sc.depth
    LIMIT 1
    FOR UPDATE OF b;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Variable % is not declared', p_name;
    END IF;

    UPDATE bindings
    SET variable_value = p_value,
        updated_at = CURRENT_TIMESTAMP
    WHERE binding_id = v_binding_id;
END;
$$;

-- ---------------------------------------------------------
-- 13. Namespace-qualified lookup
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION qualified_lookup(
    p_namespace_name TEXT,
    p_variable_name TEXT
)
RETURNS TEXT
LANGUAGE plpgsql
SET search_path = scope_demo, pg_catalog
AS $$
DECLARE
    v_namespace_id BIGINT;
    v_root_id BIGINT;
BEGIN
    PERFORM validate_identifier(p_namespace_name);
    PERFORM validate_identifier(p_variable_name);

    SELECT namespace_id
    INTO v_namespace_id
    FROM namespaces
    WHERE namespace_name = p_namespace_name;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Namespace % does not exist',
            p_namespace_name;
    END IF;

    v_root_id := get_root_scope(v_namespace_id);

    RETURN lookup_variable(
        v_namespace_id,
        v_root_id,
        p_variable_name
    );
END;
$$;

-- ---------------------------------------------------------
-- 14. Display visible variables
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION show_visible_variables(
    p_namespace_id BIGINT,
    p_scope_id BIGINT
)
RETURNS TABLE (
    variable_name TEXT,
    variable_value TEXT,
    declaring_scope BIGINT,
    lexical_depth INTEGER
)
LANGUAGE plpgsql
STABLE
SET search_path = scope_demo, pg_catalog
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM scopes
        WHERE namespace_id = p_namespace_id
          AND scope_id = p_scope_id
    ) THEN
        RAISE EXCEPTION 'Invalid scope for namespace';
    END IF;

    RETURN QUERY
    WITH RECURSIVE scope_chain AS (
        SELECT
            scope_id,
            parent_scope_id,
            0 AS depth
        FROM scopes
        WHERE namespace_id = p_namespace_id
          AND scope_id = p_scope_id

        UNION ALL

        SELECT
            parent.scope_id,
            parent.parent_scope_id,
            child.depth + 1
        FROM scopes parent
        JOIN scope_chain child
          ON parent.scope_id = child.parent_scope_id
         AND parent.namespace_id = p_namespace_id
    ),
    ranked_bindings AS (
        SELECT
            b.variable_name,
            b.variable_value,
            b.scope_id,
            sc.depth,
            ROW_NUMBER() OVER (
                PARTITION BY b.variable_name
                ORDER BY sc.depth
            ) AS rank_number
        FROM scope_chain sc
        JOIN bindings b
          ON b.scope_id = sc.scope_id
         AND b.namespace_id = p_namespace_id
    )
    SELECT
        rb.variable_name,
        rb.variable_value,
        rb.scope_id,
        rb.depth::INTEGER
    FROM ranked_bindings rb
    WHERE rb.rank_number = 1
    ORDER BY rb.variable_name;
END;
$$;

-- ---------------------------------------------------------
-- 15. Demonstration and automated assertions
-- ---------------------------------------------------------

DO $$
DECLARE
    v_global BIGINT;
    v_root BIGINT;
    v_inner BIGINT;
    v_nested BIGINT;
    v_database BIGINT;
    v_database_root BIGINT;
    v_result TEXT;
BEGIN
    -- Create global namespace.
    v_global := create_namespace('global');
    v_root := get_root_scope(v_global);

    PERFORM declare_variable(
        v_global, v_root, 'language', 'Python'
    );

    PERFORM declare_variable(
        v_global, v_root, 'version', '3'
    );

    -- Create child scope and shadow language.
    v_inner := enter_scope(v_global, v_root);

    PERFORM declare_variable(
        v_global, v_inner, 'language', 'JavaScript'
    );

    v_result := lookup_variable(
        v_global, v_inner, 'language'
    );

    IF v_result <> 'JavaScript' THEN
        RAISE EXCEPTION 'Shadowing test failed';
    END IF;

    -- Parent variable remains visible.
    v_result := lookup_variable(
        v_global, v_inner, 'version'
    );

    IF v_result <> '3' THEN
        RAISE EXCEPTION 'Parent lookup test failed';
    END IF;

    -- Create another nested scope.
    v_nested := enter_scope(v_global, v_inner);

    PERFORM declare_variable(
        v_global, v_nested, 'language', 'C++'
    );

    v_result := lookup_variable(
        v_global, v_nested, 'language'
    );

    IF v_result <> 'C++' THEN
        RAISE EXCEPTION 'Nested shadowing test failed';
    END IF;

    -- Assignment updates the nearest declaration.
    PERFORM assign_variable(
        v_global, v_nested, 'version', '17'
    );

    v_result := lookup_variable(
        v_global, v_root, 'version'
    );

    IF v_result <> '17' THEN
        RAISE EXCEPTION 'Assignment resolution test failed';
    END IF;

    -- Return to parent scope.
    v_inner := exit_scope(v_global, v_nested);

    v_result := lookup_variable(
        v_global, v_inner, 'language'
    );

    IF v_result <> 'JavaScript' THEN
        RAISE EXCEPTION 'Parent restoration test failed';
    END IF;

    -- Return to root.
    v_root := exit_scope(v_global, v_inner);

    v_result := lookup_variable(
        v_global, v_root, 'language'
    );

    IF v_result <> 'Python' THEN
        RAISE EXCEPTION 'Root restoration test failed';
    END IF;

    -- Create an independent namespace.
    v_database := create_namespace('database');
    v_database_root := get_root_scope(v_database);

    PERFORM declare_variable(
        v_database, v_database_root, 'language', 'SQL'
    );

    v_result := lookup_variable(
        v_database, v_database_root, 'language'
    );

    IF v_result <> 'SQL' THEN
        RAISE EXCEPTION 'Namespace isolation test failed';
    END IF;

    -- Verify namespace-qualified lookup.
    v_result := qualified_lookup('global', 'language');

    IF v_result <> 'Python' THEN
        RAISE EXCEPTION 'Qualified lookup test failed';
    END IF;

    RAISE NOTICE 'All demonstration assertions passed.';
END;
$$;

-- ---------------------------------------------------------
-- 16. Display demonstration results
-- ---------------------------------------------------------

SELECT
    n.namespace_name,
    s.scope_id,
    s.parent_scope_id,
    b.variable_name,
    b.variable_value
FROM namespaces n
JOIN scopes s
    ON s.namespace_id = n.namespace_id
LEFT JOIN bindings b
    ON b.namespace_id = s.namespace_id
   AND b.scope_id = s.scope_id
ORDER BY
    n.namespace_name,
    s.scope_id,
    b.variable_name;

-- Display visible variables in the global root scope.
SELECT *
FROM show_visible_variables(
    (SELECT namespace_id
     FROM namespaces
     WHERE namespace_name = 'global'),
    get_root_scope(
        (SELECT namespace_id
         FROM namespaces
         WHERE namespace_name = 'global')
    )
);

-- Qualified namespace lookup.
SELECT qualified_lookup('global', 'language')
    AS global_language;

SELECT qualified_lookup('database', 'language')
    AS database_language;
