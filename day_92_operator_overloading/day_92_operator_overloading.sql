-- ============================================================
-- OPERATOR OVERLOADING IN POSTGRESQL
-- Custom operators for two-dimensional mathematical vectors.
-- Demonstrates custom data types, functions, operators,
-- integrity constraints, indexes, triggers, and transactions.
-- ============================================================

BEGIN;

DROP SCHEMA IF EXISTS operator_lab CASCADE;
CREATE SCHEMA operator_lab;

SET search_path TO operator_lab, public;

-- ------------------------------------------------------------
-- 1. Custom composite data type
-- ------------------------------------------------------------

CREATE TYPE point2d AS (
    x NUMERIC,
    y NUMERIC
);

-- ------------------------------------------------------------
-- 2. Validation function
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION validate_point(p point2d)
RETURNS BOOLEAN
LANGUAGE SQL
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT
        (p).x IS NOT NULL
        AND (p).y IS NOT NULL
        AND abs((p).x) < 1000000000
        AND abs((p).y) < 1000000000;
$$;

-- ------------------------------------------------------------
-- 3. Functions implementing custom operators
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION point_add(a point2d, b point2d)
RETURNS point2d
LANGUAGE SQL
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT ROW(
        (a).x + (b).x,
        (a).y + (b).y
    )::point2d;
$$;

CREATE OR REPLACE FUNCTION point_subtract(a point2d, b point2d)
RETURNS point2d
LANGUAGE SQL
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT ROW(
        (a).x - (b).x,
        (a).y - (b).y
    )::point2d;
$$;

CREATE OR REPLACE FUNCTION point_scale(a point2d, factor NUMERIC)
RETURNS point2d
LANGUAGE SQL
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT ROW(
        (a).x * factor,
        (a).y * factor
    )::point2d;
$$;

CREATE OR REPLACE FUNCTION point_dot(a point2d, b point2d)
RETURNS NUMERIC
LANGUAGE SQL
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT (a).x * (b).x + (a).y * (b).y;
$$;

CREATE OR REPLACE FUNCTION point_equal(a point2d, b point2d)
RETURNS BOOLEAN
LANGUAGE SQL
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT
        (a).x = (b).x
        AND (a).y = (b).y;
$$;

CREATE OR REPLACE FUNCTION point_magnitude(a point2d)
RETURNS NUMERIC
LANGUAGE SQL
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT sqrt(
        (a).x * (a).x + (a).y * (a).y
    );
$$;

-- ------------------------------------------------------------
-- 4. Register custom PostgreSQL operators
-- ------------------------------------------------------------

CREATE OPERATOR + (
    LEFTARG = point2d,
    RIGHTARG = point2d,
    FUNCTION = point_add,
    COMMUTATOR = OPERATOR(operator_lab.+)
);

CREATE OPERATOR - (
    LEFTARG = point2d,
    RIGHTARG = point2d,
    FUNCTION = point_subtract
);

CREATE OPERATOR * (
    LEFTARG = point2d,
    RIGHTARG = NUMERIC,
    FUNCTION = point_scale
);

CREATE OPERATOR * (
    LEFTARG = point2d,
    RIGHTARG = point2d,
    FUNCTION = point_dot,
    COMMUTATOR = OPERATOR(operator_lab.*)
);

CREATE OPERATOR = (
    LEFTARG = point2d,
    RIGHTARG = point2d,
    FUNCTION = point_equal,
    COMMUTATOR = OPERATOR(operator_lab.=),
    NEGATOR = OPERATOR(operator_lab.<>),
    RESTRICT = eqsel,
    JOIN = eqjoinsel
);

CREATE OPERATOR <> (
    LEFTARG = point2d,
    RIGHTARG = point2d,
    FUNCTION = point_not_equal,
    COMMUTATOR = OPERATOR(operator_lab.<>),
    NEGATOR = OPERATOR(operator_lab.=),
    RESTRICT = neqsel,
    JOIN = neqjoinsel
);

-- Define the inequality implementation.
CREATE OR REPLACE FUNCTION point_not_equal(a point2d, b point2d)
RETURNS BOOLEAN
LANGUAGE SQL
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT NOT point_equal(a, b);
$$;

-- ------------------------------------------------------------
-- 5. Domain tables
-- ------------------------------------------------------------

CREATE TABLE vector_experiments (
    experiment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    experiment_name VARCHAR(150) NOT NULL UNIQUE,
    first_vector point2d NOT NULL,
    second_vector point2d NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_first_vector
        CHECK (validate_point(first_vector)),

    CONSTRAINT valid_second_vector
        CHECK (validate_point(second_vector))
);

CREATE TABLE calculation_results (
    result_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    experiment_id BIGINT NOT NULL
        REFERENCES vector_experiments(experiment_id)
        ON DELETE CASCADE,

    operation VARCHAR(30) NOT NULL
        CHECK (operation IN (
            'ADDITION',
            'SUBTRACTION',
            'SCALING',
            'DOT_PRODUCT'
        )),

    result_vector point2d,
    result_scalar NUMERIC,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT result_shape_valid CHECK (
        (
            operation IN ('ADDITION', 'SUBTRACTION', 'SCALING')
            AND result_vector IS NOT NULL
            AND result_scalar IS NULL
        )
        OR
        (
            operation = 'DOT_PRODUCT'
            AND result_vector IS NULL
            AND result_scalar IS NOT NULL
        )
    )
);

CREATE INDEX idx_experiments_created
    ON vector_experiments(created_at DESC);

CREATE INDEX idx_results_experiment
    ON calculation_results(experiment_id, operation);

-- ------------------------------------------------------------
-- 6. Trigger for result validation
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION enforce_result_validity()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.result_vector IS NOT NULL
       AND NOT validate_point(NEW.result_vector) THEN
        RAISE EXCEPTION 'Invalid result vector.';
    END IF;

    IF NEW.result_scalar IS NOT NULL
       AND abs(NEW.result_scalar) >= 1000000000 THEN
        RAISE EXCEPTION 'Scalar result exceeds permitted range.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_calculation_result
BEFORE INSERT OR UPDATE ON calculation_results
FOR EACH ROW
EXECUTE FUNCTION enforce_result_validity();

-- ------------------------------------------------------------
-- 7. Stored procedure for calculation processing
-- ------------------------------------------------------------

CREATE OR REPLACE PROCEDURE process_experiment(
    p_experiment_id BIGINT,
    p_scale NUMERIC DEFAULT 2
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_first point2d;
    v_second point2d;
BEGIN
    SELECT first_vector, second_vector
    INTO v_first, v_second
    FROM vector_experiments
    WHERE experiment_id = p_experiment_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Experiment % does not exist.',
            p_experiment_id;
    END IF;

    IF p_scale IS NULL
       OR abs(p_scale) > 1000000 THEN
        RAISE EXCEPTION 'Invalid scaling factor.';
    END IF;

    INSERT INTO calculation_results (
        experiment_id,
        operation,
        result_vector
    )
    VALUES
        (
            p_experiment_id,
            'ADDITION',
            v_first OPERATOR(operator_lab.+) v_second
        ),
        (
            p_experiment_id,
            'SUBTRACTION',
            v_first OPERATOR(operator_lab.-) v_second
        ),
        (
            p_experiment_id,
            'SCALING',
            v_first OPERATOR(operator_lab.*) p_scale
        );

    INSERT INTO calculation_results (
        experiment_id,
        operation,
        result_scalar
    )
    VALUES (
        p_experiment_id,
        'DOT_PRODUCT',
        v_first OPERATOR(operator_lab.*) v_second
    );
END;
$$;

-- ------------------------------------------------------------
-- 8. Reporting view
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW experiment_report AS
SELECT
    e.experiment_id,
    e.experiment_name,
    e.first_vector,
    e.second_vector,

    e.first_vector OPERATOR(operator_lab.+)
        e.second_vector AS addition_result,

    e.first_vector OPERATOR(operator_lab.-)
        e.second_vector AS subtraction_result,

    e.first_vector OPERATOR(operator_lab.*)
        e.second_vector AS dot_product,

    point_magnitude(e.first_vector) AS first_magnitude,
    point_magnitude(e.second_vector) AS second_magnitude,

    COUNT(r.result_id) AS processed_operations

FROM vector_experiments e
LEFT JOIN calculation_results r
    ON r.experiment_id = e.experiment_id

GROUP BY
    e.experiment_id,
    e.experiment_name,
    e.first_vector,
    e.second_vector;

-- ------------------------------------------------------------
-- 9. Sample records
-- ------------------------------------------------------------

INSERT INTO vector_experiments (
    experiment_name,
    first_vector,
    second_vector
)
VALUES
    (
        'Engineering Coordinates',
        ROW(3, 4)::point2d,
        ROW(1, 2)::point2d
    ),
    (
        'Financial Risk Dimensions',
        ROW(5, 12)::point2d,
        ROW(2, 3)::point2d
    ),
    (
        'Negative Coordinate Test',
        ROW(-3, 7)::point2d,
        ROW(4, -2)::point2d
    );

-- ------------------------------------------------------------
-- 10. Execute processing transaction
-- ------------------------------------------------------------

DO $$
DECLARE
    item RECORD;
BEGIN
    FOR item IN
        SELECT experiment_id
        FROM vector_experiments
    LOOP
        CALL process_experiment(item.experiment_id, 2);
    END LOOP;
END;
$$;

-- ------------------------------------------------------------
-- 11. Operator retrieval queries
-- ------------------------------------------------------------

SELECT
    experiment_name,
    addition_result,
    subtraction_result,
    dot_product
FROM experiment_report
ORDER BY experiment_id;

-- Direct custom operator execution.
SELECT
    ROW(3, 4)::point2d
        OPERATOR(operator_lab.+)
        ROW(1, 2)::point2d AS vector_addition,

    ROW(3, 4)::point2d
        OPERATOR(operator_lab.*)
        ROW(1, 2)::point2d AS dot_product,

    ROW(3, 4)::point2d
        OPERATOR(operator_lab.*)
        3::NUMERIC AS scalar_multiplication;

-- ------------------------------------------------------------
-- 12. Validation and aggregation
-- ------------------------------------------------------------

SELECT
    experiment_id,
    experiment_name,
    validate_point(first_vector) AS first_valid,
    validate_point(second_vector) AS second_valid
FROM vector_experiments;

SELECT
    operation,
    COUNT(*) AS operation_count,
    AVG(result_scalar) AS average_scalar_result
FROM calculation_results
GROUP BY operation
ORDER BY operation;

-- ------------------------------------------------------------
-- 13. Workflow processing and eligibility
-- ------------------------------------------------------------

SELECT
    e.experiment_name,
    COUNT(r.result_id) AS completed_operations,
    CASE
        WHEN COUNT(r.result_id) = 4 THEN 'COMPLETE'
        ELSE 'INCOMPLETE'
    END AS processing_status
FROM vector_experiments e
LEFT JOIN calculation_results r
    ON r.experiment_id = e.experiment_id
GROUP BY e.experiment_id, e.experiment_name
ORDER BY e.experiment_id;

-- ------------------------------------------------------------
-- 14. Failure handling using a savepoint
-- ------------------------------------------------------------

SAVEPOINT validation_test;

DO $$
BEGIN
    BEGIN
        INSERT INTO vector_experiments (
            experiment_name,
            first_vector,
            second_vector
        )
        VALUES (
            'Invalid Coordinate',
            ROW(100000000000, 2)::point2d,
            ROW(1, 1)::point2d
        );

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'Expected validation failure: %',
                SQLERRM;
    END;
END;
$$;

RELEASE SAVEPOINT validation_test;

-- ------------------------------------------------------------
-- 15. Transaction completion
-- ------------------------------------------------------------

COMMIT;
