-- Day 108: Relational analogue of method precedence and descriptors.
-- PostgreSQL 15+. SQL has no Python class MRO or descriptor protocol.
-- The tables below model ordered behaviour candidates and validated
-- attribute values so the underlying ideas can be studied relationally.

DROP TABLE IF EXISTS object_attribute;
DROP TABLE IF EXISTS method_candidate;

CREATE TABLE method_candidate (
    candidate_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    concrete_type TEXT NOT NULL,
    declaring_type TEXT NOT NULL,
    method_name TEXT NOT NULL,
    precedence_rank INTEGER NOT NULL CHECK (precedence_rank > 0),
    implementation_label TEXT NOT NULL,
    UNIQUE (concrete_type, method_name, precedence_rank)
);

INSERT INTO method_candidate
    (concrete_type, declaring_type, method_name, precedence_rank, implementation_label)
VALUES
    ('DataPipeline', 'DataPipeline', 'execute', 1, 'pipeline implementation'),
    ('DataPipeline', 'AuditMixin', 'execute', 2, 'audit implementation'),
    ('DataPipeline', 'ValidationMixin', 'execute', 3, 'validation implementation'),
    ('DataPipeline', 'WorkflowBase', 'execute', 4, 'base implementation');

-- The first candidate is analogous to the first matching method in a
-- deterministic resolution order. A real Python MRO is computed by C3.
SELECT concrete_type, method_name, declaring_type, implementation_label
FROM (
    SELECT mc.*,
           ROW_NUMBER() OVER (
               PARTITION BY concrete_type, method_name
               ORDER BY precedence_rank
           ) AS resolution_position
    FROM method_candidate AS mc
) AS resolved
WHERE resolution_position = 1;

CREATE TABLE object_attribute (
    object_id INTEGER NOT NULL,
    attribute_name TEXT NOT NULL,
    numeric_value NUMERIC NOT NULL,
    PRIMARY KEY (object_id, attribute_name),
    CHECK (numeric_value > 0)
);

INSERT INTO object_attribute (object_id, attribute_name, numeric_value)
VALUES (1, 'balance', 2500), (2, 'balance', 700);

-- Each object has its own value, while the table constraint enforces the
-- same invariant for every write, just as a data descriptor centralises
-- validation for every instance of a Python class.
SELECT object_id, attribute_name, numeric_value
FROM object_attribute
ORDER BY object_id;

-- Demonstrate database-level rejection without leaving the script failed.
DO $$
BEGIN
    BEGIN
        INSERT INTO object_attribute (object_id, attribute_name, numeric_value)
        VALUES (3, 'balance', -10);
        RAISE EXCEPTION 'Expected the positive-value CHECK to reject input.';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'Rejected invalid balance using CHECK constraint.';
    END;
END;
$$;

-- Key distinction:
-- * Python MRO chooses the next implementation in a class hierarchy.
-- * Python descriptors customise attribute access and assignment.
-- * SQL constraints/triggers enforce data rules at the database boundary;
--   they are an analogy, not an implementation of Python's object protocol.
