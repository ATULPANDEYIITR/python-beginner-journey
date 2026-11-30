/*
SPECIAL METHODS: RELATIONAL MODEL AND EXECUTION REGISTRY

PostgreSQL 14+

Models:
- Programming languages
- Special method definitions
- Method categories
- Method signatures
- Object types
- Implementations
- Invocation records
- Validation rules
- Execution outcomes
- Performance measurements
- Method contracts
- Method compatibility

The database stores metadata about special methods and records
their simulated invocations. It does not execute arbitrary source
code or dynamically invoke programming-language methods.
*/

BEGIN;

CREATE SCHEMA IF NOT EXISTS special_methods;

SET search_path TO special_methods, public;

CREATE TABLE programming_languages (
    language_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    language_name VARCHAR(60) NOT NULL UNIQUE,
    version VARCHAR(30) NOT NULL,
    paradigm VARCHAR(100) NOT NULL,
    CHECK (length(trim(language_name)) > 0)
);

CREATE TABLE method_categories (
    category_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_name VARCHAR(80) NOT NULL UNIQUE,
    description TEXT NOT NULL
);

CREATE TABLE object_types (
    object_type_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    type_name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT NOT NULL
);

CREATE TABLE special_methods (
    method_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    language_id BIGINT NOT NULL
        REFERENCES programming_languages(language_id),
    category_id BIGINT NOT NULL
        REFERENCES method_categories(category_id),
    object_type_id BIGINT
        REFERENCES object_types(object_type_id),
    method_name VARCHAR(120) NOT NULL,
    signature TEXT NOT NULL,
    purpose TEXT NOT NULL,
    return_behavior VARCHAR(120),
    is_operator BOOLEAN NOT NULL DEFAULT FALSE,
    is_implicit BOOLEAN NOT NULL DEFAULT FALSE,
    introduced_version VARCHAR(30),
    UNIQUE(language_id, method_name, object_type_id),
    CHECK (length(trim(method_name)) > 0),
    CHECK (length(trim(signature)) > 0)
);

CREATE TABLE method_contracts (
    contract_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    method_id BIGINT NOT NULL
        REFERENCES special_methods(method_id) ON DELETE CASCADE,
    contract_name VARCHAR(100) NOT NULL,
    requirement TEXT NOT NULL,
    severity VARCHAR(15) NOT NULL DEFAULT 'ERROR',
    UNIQUE(method_id, contract_name),
    CHECK (severity IN ('INFO', 'WARNING', 'ERROR'))
);

CREATE TABLE implementations (
    implementation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    method_id BIGINT NOT NULL
        REFERENCES special_methods(method_id),
    implementation_name VARCHAR(120) NOT NULL,
    source_module VARCHAR(150) NOT NULL,
    implementation_status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    complexity VARCHAR(30),
    security_reviewed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(method_id, implementation_name),
    CHECK (
        implementation_status IN (
            'ACTIVE',
            'DEPRECATED',
            'DISABLED'
        )
    )
);

CREATE TABLE method_invocations (
    invocation_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    implementation_id BIGINT NOT NULL
        REFERENCES implementations(implementation_id),
    object_identifier VARCHAR(150) NOT NULL,
    invocation_context JSONB NOT NULL DEFAULT '{}'::jsonb,
    input_data JSONB NOT NULL DEFAULT '{}'::jsonb,
    output_data JSONB,
    execution_status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    execution_time_ms NUMERIC(12,3),
    error_message TEXT,
    invoked_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMPTZ,
    CHECK (
        execution_status IN (
            'PENDING',
            'SUCCESS',
            'FAILED',
            'REJECTED'
        )
    ),
    CHECK (
        execution_time_ms IS NULL OR execution_time_ms >= 0
    ),
    CHECK (
        completed_at IS NULL OR completed_at >= invoked_at
    )
);

CREATE TABLE invocation_events (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    invocation_id BIGINT NOT NULL
        REFERENCES method_invocations(invocation_id)
        ON DELETE CASCADE,
    event_type VARCHAR(40) NOT NULL,
    event_details JSONB NOT NULL DEFAULT '{}'::jsonb,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_methods_language_category
    ON special_methods(language_id, category_id);

CREATE INDEX idx_methods_name
    ON special_methods(method_name);

CREATE INDEX idx_implementations_status
    ON implementations(implementation_status, method_id);

CREATE INDEX idx_invocations_status_date
    ON method_invocations(execution_status, invoked_at DESC);

CREATE INDEX idx_invocations_context
    ON method_invocations USING GIN(invocation_context);

CREATE INDEX idx_invocations_input
    ON method_invocations USING GIN(input_data);

CREATE INDEX idx_events_invocation
    ON invocation_events(invocation_id, recorded_at);

-- Record state changes through a dedicated event trigger.

CREATE OR REPLACE FUNCTION validate_invocation_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.execution_status IN ('SUCCESS', 'FAILED', 'REJECTED')
       AND NEW.execution_status <> OLD.execution_status THEN
        RAISE EXCEPTION
            'Terminal invocation state cannot be changed.';
    END IF;

    IF NEW.execution_status = 'SUCCESS'
       AND NEW.error_message IS NOT NULL THEN
        RAISE EXCEPTION
            'Successful invocation cannot contain an error.';
    END IF;

    IF NEW.execution_status = 'FAILED'
       AND NEW.error_message IS NULL THEN
        RAISE EXCEPTION
            'Failed invocation requires an error message.';
    END IF;

    IF NEW.execution_status IN ('SUCCESS', 'FAILED', 'REJECTED')
       AND NEW.completed_at IS NULL THEN
        NEW.completed_at := CURRENT_TIMESTAMP;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_invocation_transition
BEFORE UPDATE ON method_invocations
FOR EACH ROW
EXECUTE FUNCTION validate_invocation_transition();

CREATE OR REPLACE FUNCTION record_invocation_event()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO invocation_events (
            invocation_id,
            event_type,
            event_details
        )
        VALUES (
            NEW.invocation_id,
            'CREATED',
            jsonb_build_object(
                'status', NEW.execution_status,
                'object', NEW.object_identifier
            )
        );

    ELSIF OLD.execution_status IS DISTINCT FROM
          NEW.execution_status THEN

        INSERT INTO invocation_events (
            invocation_id,
            event_type,
            event_details
        )
        VALUES (
            NEW.invocation_id,
            'STATUS_CHANGED',
            jsonb_build_object(
                'previous', OLD.execution_status,
                'current', NEW.execution_status
            )
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_record_invocation_event
AFTER INSERT OR UPDATE ON method_invocations
FOR EACH ROW
EXECUTE FUNCTION record_invocation_event();

CREATE OR REPLACE FUNCTION register_invocation(
    p_implementation_id BIGINT,
    p_object_identifier VARCHAR,
    p_input JSONB,
    p_context JSONB
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_status VARCHAR(20);
    v_invocation_id BIGINT;
BEGIN
    SELECT implementation_status
    INTO v_status
    FROM implementations
    WHERE implementation_id = p_implementation_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Implementation does not exist.';
    END IF;

    IF v_status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'Implementation is not active.';
    END IF;

    IF p_object_identifier IS NULL
       OR length(trim(p_object_identifier)) = 0 THEN
        RAISE EXCEPTION 'Object identifier is required.';
    END IF;

    INSERT INTO method_invocations (
        implementation_id,
        object_identifier,
        input_data,
        invocation_context
    )
    VALUES (
        p_implementation_id,
        p_object_identifier,
        COALESCE(p_input, '{}'::jsonb),
        COALESCE(p_context, '{}'::jsonb)
    )
    RETURNING invocation_id INTO v_invocation_id;

    RETURN v_invocation_id;
END;
$$;

CREATE OR REPLACE PROCEDURE complete_invocation(
    p_invocation_id BIGINT,
    p_output JSONB,
    p_execution_time NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE method_invocations
    SET execution_status = 'SUCCESS',
        output_data = p_output,
        execution_time_ms = p_execution_time
    WHERE invocation_id = p_invocation_id
      AND execution_status = 'PENDING';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invocation is missing or is not pending.';
    END IF;
END;
$$;

CREATE OR REPLACE PROCEDURE fail_invocation(
    p_invocation_id BIGINT,
    p_error TEXT,
    p_execution_time NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_error IS NULL OR length(trim(p_error)) = 0 THEN
        RAISE EXCEPTION 'Failure reason is required.';
    END IF;

    UPDATE method_invocations
    SET execution_status = 'FAILED',
        error_message = p_error,
        execution_time_ms = p_execution_time
    WHERE invocation_id = p_invocation_id
      AND execution_status = 'PENDING';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invocation is missing or is not pending.';
    END IF;
END;
$$;

-- Language records.

INSERT INTO programming_languages (
    language_name,
    version,
    paradigm
)
VALUES
    ('Python', '3.13', 'Multi-paradigm'),
    ('JavaScript', 'ES2024', 'Prototype-based'),
    ('C++', '17', 'Multi-paradigm'),
    ('Java', '17', 'Object-oriented'),
    ('PostgreSQL', '18', 'Relational and procedural');

-- Method categories.

INSERT INTO method_categories (
    category_name,
    description
)
VALUES
    ('Construction', 'Object initialization and creation'),
    ('Representation', 'Object string and debugging representation'),
    ('Comparison', 'Equality, hashing and ordering'),
    ('Arithmetic', 'Operator-based calculations'),
    ('Iteration', 'Sequential traversal protocols'),
    ('Container', 'Indexing and membership behavior'),
    ('Conversion', 'Type and value conversion'),
    ('Resource Management', 'Resource acquisition and release'),
    ('Callable', 'Object invocation behavior'),
    ('Attribute Access', 'Dynamic attribute management'),
    ('Serialization', 'Object serialization behavior'),
    ('Functional', 'Functional interfaces and callbacks');

-- Object types.

INSERT INTO object_types(type_name, description)
VALUES
    ('Money', 'Currency-aware immutable monetary value'),
    ('Inventory', 'Collection of named stock quantities'),
    ('Repository', 'Generic collection of domain records'),
    ('Resource', 'Managed resource with controlled lifetime'),
    ('Sequence', 'Ordered collection of elements'),
    ('DynamicRecord', 'Object supporting controlled dynamic properties');

-- Representative Python special methods.

INSERT INTO special_methods (
    language_id,
    category_id,
    object_type_id,
    method_name,
    signature,
    purpose,
    return_behavior,
    is_operator,
    is_implicit
)
SELECT
    l.language_id,
    c.category_id,
    o.object_type_id,
    v.method_name,
    v.signature,
    v.purpose,
    v.return_behavior,
    v.is_operator,
    v.is_implicit
FROM programming_languages l
CROSS JOIN (
    VALUES
    ('Construction', '__init__', 'self, amount, currency',
     'Initialize validated object state', 'None', FALSE, TRUE),
    ('Representation', '__str__', 'self',
     'Provide readable string representation', 'str', FALSE, TRUE),
    ('Representation', '__repr__', 'self',
     'Provide developer-oriented representation', 'str', FALSE, TRUE),
    ('Comparison', '__eq__', 'self, other',
     'Determine object equality', 'bool or NotImplemented', TRUE, TRUE),
    ('Comparison', '__hash__', 'self',
     'Generate hash value for hash-based collections', 'int', FALSE, TRUE),
    ('Comparison', '__lt__', 'self, other',
     'Implement less-than comparison', 'bool or NotImplemented', TRUE, TRUE),
    ('Arithmetic', '__add__', 'self, other',
     'Implement addition', 'object or NotImplemented', TRUE, TRUE),
    ('Arithmetic', '__mul__', 'self, factor',
     'Implement multiplication', 'object or NotImplemented', TRUE, TRUE),
    ('Container', '__len__', 'self',
     'Expose collection length', 'int', FALSE, TRUE),
    ('Container', '__getitem__', 'self, key',
     'Implement indexed access', 'object', TRUE, TRUE),
    ('Container', '__contains__', 'self, item',
     'Implement membership testing', 'bool', FALSE, TRUE),
    ('Iteration', '__iter__', 'self',
     'Return an iterator', 'iterator', FALSE, TRUE),
    ('Callable', '__call__', 'self, arguments',
     'Make an object callable', 'object', FALSE, TRUE),
    ('Resource Management', '__enter__', 'self',
     'Enter context manager', 'object', FALSE, TRUE),
    ('Resource Management', '__exit__', 'self, exc_type, exc, traceback',
     'Exit context manager', 'bool', FALSE, TRUE),
    ('Attribute Access', '__getattr__', 'self, name',
     'Handle missing attribute access', 'object', FALSE, TRUE),
    ('Conversion', '__float__', 'self',
     'Convert object to floating point', 'float', FALSE, TRUE)
) AS v(category_name, method_name, signature, purpose,
       return_behavior, is_operator, is_implicit)
JOIN method_categories c
    ON c.category_name = v.category_name
JOIN object_types o
    ON o.type_name = CASE
        WHEN v.category_name IN ('Arithmetic', 'Comparison', 'Conversion')
            THEN 'Money'
        WHEN v.category_name IN ('Container', 'Iteration')
            THEN 'Inventory'
        WHEN v.category_name = 'Callable'
            THEN 'Repository'
        WHEN v.category_name = 'Resource Management'
            THEN 'Resource'
        WHEN v.category_name = 'Attribute Access'
            THEN 'DynamicRecord'
        ELSE 'Money'
    END
WHERE l.language_name = 'Python';

-- Java conventions and protocol methods.

INSERT INTO special_methods (
    language_id,
    category_id,
    object_type_id,
    method_name,
    signature,
    purpose,
    return_behavior,
    is_operator,
    is_implicit
)
SELECT
    l.language_id,
    c.category_id,
    o.object_type_id,
    v.method_name,
    v.signature,
    v.purpose,
    v.return_behavior,
    FALSE,
    FALSE
FROM programming_languages l
CROSS JOIN (
    VALUES
    ('Representation', 'toString()', 'public String toString()',
     'Readable object representation', 'String'),
    ('Comparison', 'equals()', 'public boolean equals(Object obj)',
     'Logical object equality', 'boolean'),
    ('Comparison', 'hashCode()', 'public int hashCode()',
     'Hash-based collection compatibility', 'int'),
    ('Comparison', 'compareTo()', 'public int compareTo(Money other)',
     'Natural ordering', 'int'),
    ('Resource Management', 'close()', 'public void close()',
     'Deterministic resource release', 'void'),
    ('Iteration', 'iterator()', 'public Iterator iterator()',
     'Provide iteration protocol', 'Iterator'),
    ('Construction', 'record constructor', 'record Product(...)',
     'Construct validated immutable record', 'Product')
) AS v(category_name, method_name, signature, purpose, return_behavior)
JOIN method_categories c
    ON c.category_name = v.category_name
JOIN object_types o
    ON o.type_name = CASE
        WHEN v.category_name = 'Iteration' THEN 'Inventory'
        WHEN v.category_name = 'Resource Management' THEN 'Resource'
        WHEN v.category_name = 'Construction' THEN 'Money'
        ELSE 'Money'
    END
WHERE l.language_name = 'Java';

-- C++ overloaded operators.

INSERT INTO special_methods (
    language_id,
    category_id,
    object_type_id,
    method_name,
    signature,
    purpose,
    return_behavior,
    is_operator,
    is_implicit
)
SELECT
    l.language_id,
    c.category_id,
    o.object_type_id,
    v.method_name,
    v.signature,
    v.purpose,
    v.return_behavior,
    TRUE,
    FALSE
FROM programming_languages l
CROSS JOIN (
    VALUES
    ('Arithmetic', 'operator+', 'Money operator+(const Money&) const',
     'Add compatible monetary values', 'Money'),
    ('Arithmetic', 'operator-', 'Money operator-(const Money&) const',
     'Subtract compatible monetary values', 'Money'),
    ('Comparison', 'operator==', 'bool operator==(const Money&) const',
     'Compare monetary values', 'bool'),
    ('Comparison', 'operator<', 'bool operator<(const Money&) const',
     'Compare monetary ordering', 'bool'),
    ('Container', 'operator[]', 'int operator[](const string&) const',
     'Retrieve indexed inventory quantity', 'int'),
    ('Callable', 'operator()', 'Money operator()(const Money&) const',
     'Apply pricing policy', 'Money'),
    ('Representation', 'operator<<', 'ostream& operator<<(ostream&, const Money&)',
     'Provide stream insertion', 'ostream&')
) AS v(category_name, method_name, signature, purpose, return_behavior)
JOIN method_categories c
    ON c.category_name = v.category_name
JOIN object_types o
    ON o.type_name = CASE
        WHEN v.category_name = 'Container' THEN 'Inventory'
        ELSE 'Money'
    END
WHERE l.language_name = 'C++';

-- JavaScript well-known symbols.

INSERT INTO special_methods (
    language_id,
    category_id,
    object_type_id,
    method_name,
    signature,
    purpose,
    return_behavior,
    is_operator,
    is_implicit
)
SELECT
    l.language_id,
    c.category_id,
    o.object_type_id,
    v.method_name,
    v.signature,
    v.purpose,
    v.return_behavior,
    FALSE,
    TRUE
FROM programming_languages l
CROSS JOIN (
    VALUES
    ('Conversion', 'Symbol.toPrimitive',
     '[Symbol.toPrimitive](hint)',
     'Control primitive conversion', 'primitive'),
    ('Iteration', 'Symbol.iterator',
     '[Symbol.iterator]()',
     'Define synchronous iteration', 'iterator'),
    ('Iteration', 'Symbol.asyncIterator',
     '[Symbol.asyncIterator]()',
     'Define asynchronous iteration', 'async iterator'),
    ('Representation', 'Symbol.toStringTag',
     'get [Symbol.toStringTag]()',
     'Customize object type tag', 'string'),
    ('Comparison', 'Symbol.hasInstance',
     'static [Symbol.hasInstance](value)',
     'Customize instanceof evaluation', 'boolean'),
    ('Resource Management', 'Symbol.dispose',
     '[Symbol.dispose]()',
     'Define explicit resource disposal', 'undefined')
) AS v(category_name, method_name, signature, purpose, return_behavior)
JOIN method_categories c
    ON c.category_name = v.category_name
JOIN object_types o
    ON o.type_name = CASE
        WHEN v.category_name = 'Iteration' THEN 'Sequence'
        WHEN v.category_name = 'Resource Management' THEN 'Resource'
        ELSE 'Money'
    END
WHERE l.language_name = 'JavaScript';

-- Register representative implementations.

INSERT INTO implementations (
    method_id,
    implementation_name,
    source_module,
    implementation_status,
    complexity,
    security_reviewed
)
SELECT
    method_id,
    method_name || '_implementation',
    language_name || '.special_methods',
    'ACTIVE',
    CASE
        WHEN category_id IN (
            SELECT category_id
            FROM method_categories
            WHERE category_name IN ('Comparison', 'Conversion')
        ) THEN 'O(1)'
        ELSE 'O(n) or O(1)'
    END,
    TRUE
FROM special_methods sm
JOIN programming_languages pl
    ON pl.language_id = sm.language_id;

-- Add representative method contracts.

INSERT INTO method_contracts (
    method_id,
    contract_name,
    requirement,
    severity
)
SELECT
    method_id,
    'VALIDATED_INPUT',
    'Input values must satisfy the method domain constraints.',
    'ERROR'
FROM special_methods
WHERE method_name IN (
    '__add__',
    '__eq__',
    'operator+',
    'equals()',
    'Symbol.toPrimitive'
);

INSERT INTO method_contracts (
    method_id,
    contract_name,
    requirement,
    severity
)
SELECT
    method_id,
    'DETERMINISTIC_RESULT',
    'Equivalent inputs must produce consistent results.',
    'WARNING'
FROM special_methods
WHERE category_id IN (
    SELECT category_id
    FROM method_categories
    WHERE category_name IN ('Comparison', 'Conversion')
);

-- Register representative invocations.

DO $$
DECLARE
    v_python BIGINT;
    v_javascript BIGINT;
    v_cpp BIGINT;
    v_java BIGINT;
    v_id BIGINT;
BEGIN
    SELECT implementation_id INTO v_python
    FROM implementations i
    JOIN special_methods m USING (method_id)
    JOIN programming_languages l USING (language_id)
    WHERE l.language_name = 'Python'
      AND m.method_name = '__add__'
    LIMIT 1;

    SELECT implementation_id INTO v_javascript
    FROM implementations i
    JOIN special_methods m USING (method_id)
    JOIN programming_languages l USING (language_id)
    WHERE l.language_name = 'JavaScript'
      AND m.method_name = 'Symbol.toPrimitive'
    LIMIT 1;

    SELECT implementation_id INTO v_cpp
    FROM implementations i
    JOIN special_methods m USING (method_id)
    JOIN programming_languages l USING (language_id)
    WHERE l.language_name = 'C++'
      AND m.method_name = 'operator+'
    LIMIT 1;

    SELECT implementation_id INTO v_java
    FROM implementations i
    JOIN special_methods m USING (method_id)
    JOIN programming_languages l USING (language_id)
    WHERE l.language_name = 'Java'
      AND m.method_name = 'equals()'
    LIMIT 1;

    v_id := register_invocation(
        v_python,
        'money-001',
        '{"left": 1000, "right": 500}',
        '{"operation": "addition"}'
    );

    CALL complete_invocation(
        v_id,
        '{"amount": 1500, "currency": "INR"}',
        0.125
    );

    v_id := register_invocation(
        v_javascript,
        'money-002',
        '{"hint": "string"}',
        '{"operation": "primitive_conversion"}'
    );

    CALL complete_invocation(
        v_id,
        '{"value": "INR 1500.00"}',
        0.095
    );

    v_id := register_invocation(
        v_cpp,
        'money-003',
        '{"left": 1000, "right": 500}',
        '{"operation": "addition"}'
    );

    CALL complete_invocation(
        v_id,
        '{"amount": 1500}',
        0.070
    );

    v_id := register_invocation(
        v_java,
        'money-004',
        '{"left": 1000, "right": 1000}',
        '{"operation": "equality"}'
    );

    CALL complete_invocation(
        v_id,
        '{"equal": true}',
        0.110
    );

    -- Failure scenario: rejected currency mismatch.
    v_id := register_invocation(
        v_python,
        'money-005',
        '{"left_currency": "INR", "right_currency": "USD"}',
        '{"operation": "addition"}'
    );

    CALL fail_invocation(
        v_id,
        'Currency mismatch',
        0.080
    );
END;
$$;

-- Method catalog view.

CREATE OR REPLACE VIEW method_catalog AS
SELECT
    pl.language_name,
    pl.version,
    mc.category_name,
    ot.type_name,
    sm.method_name,
    sm.signature,
    sm.purpose,
    sm.return_behavior,
    sm.is_operator,
    sm.is_implicit
FROM special_methods sm
JOIN programming_languages pl
    ON pl.language_id = sm.language_id
JOIN method_categories mc
    ON mc.category_id = sm.category_id
LEFT JOIN object_types ot
    ON ot.object_type_id = sm.object_type_id;

-- Invocation reporting view.

CREATE OR REPLACE VIEW invocation_report AS
SELECT
    mi.invocation_id,
    pl.language_name,
    sm.method_name,
    i.implementation_name,
    mi.object_identifier,
    mi.execution_status,
    mi.execution_time_ms,
    mi.error_message,
    mi.invoked_at,
    mi.completed_at
FROM method_invocations mi
JOIN implementations i
    ON i.implementation_id = mi.implementation_id
JOIN special_methods sm
    ON sm.method_id = i.method_id
JOIN programming_languages pl
    ON pl.language_id = sm.language_id;

COMMIT;

-- RETRIEVAL: methods grouped by language.

SELECT
    language_name,
    method_name,
    category_name,
    signature
FROM method_catalog
ORDER BY language_name, category_name, method_name;

-- RETRIEVAL: methods that overload operators.

SELECT
    language_name,
    method_name,
    signature
FROM method_catalog
WHERE is_operator = TRUE
ORDER BY language_name, method_name;

-- VALIDATION: implementations that are inactive.

SELECT
    implementation_id,
    implementation_name,
    implementation_status
FROM implementations
WHERE implementation_status <> 'ACTIVE';

-- VALIDATION: methods without registered contracts.

SELECT
    sm.method_id,
    sm.method_name,
    pl.language_name
FROM special_methods sm
JOIN programming_languages pl USING (language_id)
LEFT JOIN method_contracts mc USING (method_id)
WHERE mc.contract_id IS NULL;

-- AGGREGATION: method distribution by language.

SELECT
    language_name,
    COUNT(*) AS method_count,
    COUNT(*) FILTER (
        WHERE is_operator
    ) AS operator_count,
    COUNT(*) FILTER (
        WHERE is_implicit
    ) AS implicit_method_count
FROM method_catalog
GROUP BY language_name
ORDER BY method_count DESC;

-- EVALUATION: success rate and average execution time.

SELECT
    language_name,
    method_name,
    COUNT(*) AS total_invocations,
    COUNT(*) FILTER (
        WHERE execution_status = 'SUCCESS'
    ) AS successful_invocations,
    COUNT(*) FILTER (
        WHERE execution_status = 'FAILED'
    ) AS failed_invocations,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE execution_status = 'SUCCESS'
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS success_percentage,
    ROUND(
        AVG(execution_time_ms),
        3
    ) AS average_execution_ms
FROM invocation_report
GROUP BY language_name, method_name
ORDER BY language_name, method_name;

-- REPORTING: failed executions.

SELECT
    invocation_id,
    language_name,
    method_name,
    object_identifier,
    error_message,
    invoked_at
FROM invocation_report
WHERE execution_status = 'FAILED'
ORDER BY invoked_at DESC;

-- WORKFLOW: event history for every invocation.

SELECT
    ie.invocation_id,
    ie.event_type,
    ie.event_details,
    ie.recorded_at
FROM invocation_events ie
ORDER BY ie.invocation_id, ie.recorded_at;

-- ELIGIBILITY: active implementations with contracts.

SELECT
    i.implementation_id,
    i.implementation_name,
    sm.method_name,
    pl.language_name,
    COUNT(mc.contract_id) AS contract_count,
    (
        i.implementation_status = 'ACTIVE'
        AND COUNT(mc.contract_id) > 0
        AND i.security_reviewed
    ) AS eligible_for_production
FROM implementations i
JOIN special_methods sm USING (method_id)
JOIN programming_languages pl USING (language_id)
LEFT JOIN method_contracts mc USING (method_id)
GROUP BY
    i.implementation_id,
    i.implementation_name,
    sm.method_name,
    pl.language_name,
    i.implementation_status,
    i.security_reviewed
ORDER BY pl.language_name, sm.method_name;

-- PERFORMANCE: slowest recorded invocations.

SELECT
    language_name,
    method_name,
    execution_time_ms,
    object_identifier
FROM invocation_report
WHERE execution_time_ms IS NOT NULL
ORDER BY execution_time_ms DESC
LIMIT 10;

-- VALIDATION: verify that terminal invocations have completion times.

SELECT COUNT(*) AS invalid_terminal_records
FROM method_invocations
WHERE execution_status IN ('SUCCESS', 'FAILED', 'REJECTED')
  AND completed_at IS NULL;
