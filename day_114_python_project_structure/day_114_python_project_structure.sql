-- Day 114: Describing project components in a relational catalogue.
-- The SQL analogue records what each project folder is responsible for.
-- Run on PostgreSQL 15+.

BEGIN;

CREATE TEMP TABLE project_component (
    component_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    relative_path TEXT NOT NULL UNIQUE,
    component_type TEXT NOT NULL CHECK (
        component_type IN ('application', 'test', 'documentation', 'migration', 'configuration')
    ),
    responsibility TEXT NOT NULL,
    owner_layer TEXT NOT NULL
) ON COMMIT DROP;

INSERT INTO project_component
    (relative_path, component_type, responsibility, owner_layer)
VALUES
    ('src/sample_app/', 'application', 'Domain rules and application entry point', 'application'),
    ('tests/', 'test', 'Automated unit and integration checks', 'quality'),
    ('docs/', 'documentation', 'Architecture and usage instructions', 'knowledge'),
    ('migrations/', 'migration', 'Versioned database schema changes', 'data'),
    ('pyproject.toml', 'configuration', 'Build metadata and tool configuration', 'tooling'),
    ('.gitignore', 'configuration', 'Exclude generated and sensitive local files', 'tooling');

-- A useful architecture review query: ensure every component has an owner.
SELECT component_type, COUNT(*) AS component_count
FROM project_component
GROUP BY component_type
ORDER BY component_type;

DO $$
DECLARE
    unowned_components INTEGER;
BEGIN
    SELECT COUNT(*) INTO unowned_components
    FROM project_component
    WHERE owner_layer IS NULL OR length(btrim(owner_layer)) = 0;

    IF unowned_components <> 0 THEN
        RAISE EXCEPTION 'Project contains components without an owner';
    END IF;
    RAISE NOTICE 'PASS: every project component has a responsibility';
END;
$$;

ROLLBACK;
