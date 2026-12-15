/*
============================================================
PYTHON MEMORY MANAGEMENT SIMULATOR
PostgreSQL 14+

Demonstrates:
1. Logical heap allocation
2. Object references
3. Root references
4. Mark-and-sweep garbage collection
5. Memory accounting
6. Allocation constraints
7. Referential integrity

This is a database-backed memory model, not PostgreSQL's
physical memory manager or Python's actual garbage collector.

Execute the complete script in a dedicated database or schema.
============================================================
*/

BEGIN;

CREATE SCHEMA IF NOT EXISTS memory_management;

SET search_path TO memory_management, public;

-- ---------------------------------------------------------
-- 1. HEAP OBJECTS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS heap_objects (
    object_id VARCHAR(128) PRIMARY KEY,
    object_size BIGINT NOT NULL,
    allocated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_object_id
        CHECK (object_id ~ '^[A-Za-z0-9_-]+$'),

    CONSTRAINT valid_object_size
        CHECK (object_size > 0)
);

-- ---------------------------------------------------------
-- 2. ROOT REFERENCES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS memory_roots (
    object_id VARCHAR(128) PRIMARY KEY,

    CONSTRAINT fk_root_object
        FOREIGN KEY (object_id)
        REFERENCES heap_objects(object_id)
        ON DELETE CASCADE
);

-- ---------------------------------------------------------
-- 3. OBJECT REFERENCES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS object_references (
    source_id VARCHAR(128) NOT NULL,
    target_id VARCHAR(128) NOT NULL,

    PRIMARY KEY (source_id, target_id),

    CONSTRAINT fk_reference_source
        FOREIGN KEY (source_id)
        REFERENCES heap_objects(object_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_reference_target
        FOREIGN KEY (target_id)
        REFERENCES heap_objects(object_id)
        ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_object_references_target
    ON object_references(target_id);

-- ---------------------------------------------------------
-- 4. CONFIGURATION
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS memory_configuration (
    configuration_id INTEGER PRIMARY KEY DEFAULT 1,
    max_objects BIGINT NOT NULL,
    max_memory BIGINT NOT NULL,

    CONSTRAINT single_configuration
        CHECK (configuration_id = 1),

    CONSTRAINT valid_limits
        CHECK (max_objects > 0 AND max_memory > 0)
);

INSERT INTO memory_configuration (
    configuration_id,
    max_objects,
    max_memory
)
VALUES (1, 100000, 1000000000)
ON CONFLICT (configuration_id) DO NOTHING;

-- ---------------------------------------------------------
-- 5. STATISTICS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS memory_statistics (
    statistics_id INTEGER PRIMARY KEY DEFAULT 1,
    total_allocations BIGINT NOT NULL DEFAULT 0,
    total_collections BIGINT NOT NULL DEFAULT 0,
    total_reclaimed_bytes BIGINT NOT NULL DEFAULT 0,

    CONSTRAINT single_statistics
        CHECK (statistics_id = 1)
);

INSERT INTO memory_statistics (statistics_id)
VALUES (1)
ON CONFLICT (statistics_id) DO NOTHING;

-- ---------------------------------------------------------
-- 6. ALLOCATE OBJECT
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION allocate_object(
    p_object_id VARCHAR,
    p_size BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_object_count BIGINT;
    v_allocated BIGINT;
    v_max_objects BIGINT;
    v_max_memory BIGINT;
BEGIN
    IF p_object_id IS NULL
       OR p_object_id !~ '^[A-Za-z0-9_-]{1,128}$' THEN
        RAISE EXCEPTION 'Invalid object identifier';
    END IF;

    IF p_size IS NULL OR p_size <= 0 THEN
        RAISE EXCEPTION 'Allocation size must be positive';
    END IF;

    -- Serialize allocation operations.
    PERFORM 1
    FROM memory_configuration
    WHERE configuration_id = 1
    FOR UPDATE;

    SELECT max_objects, max_memory
    INTO v_max_objects, v_max_memory
    FROM memory_configuration
    WHERE configuration_id = 1;

    SELECT COUNT(*), COALESCE(SUM(object_size), 0)
    INTO v_object_count, v_allocated
    FROM heap_objects;

    IF v_object_count >= v_max_objects THEN
        RAISE EXCEPTION 'Maximum object count exceeded';
    END IF;

    IF p_size > v_max_memory - v_allocated THEN
        RAISE EXCEPTION 'Heap memory limit exceeded';
    END IF;

    INSERT INTO heap_objects(object_id, object_size)
    VALUES (p_object_id, p_size);

    UPDATE memory_statistics
    SET total_allocations = total_allocations + 1
    WHERE statistics_id = 1;

    RAISE NOTICE 'Allocated object %, size % bytes',
        p_object_id, p_size;
END;
$$;

-- ---------------------------------------------------------
-- 7. REGISTER ROOT
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION add_root(
    p_object_id VARCHAR
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM heap_objects
        WHERE object_id = p_object_id
    ) THEN
        RAISE EXCEPTION 'Unknown object: %', p_object_id;
    END IF;

    INSERT INTO memory_roots(object_id)
    VALUES (p_object_id)
    ON CONFLICT (object_id) DO NOTHING;

    RAISE NOTICE 'Root registered: %', p_object_id;
END;
$$;

-- ---------------------------------------------------------
-- 8. REMOVE ROOT
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION remove_root(
    p_object_id VARCHAR
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_deleted INTEGER;
BEGIN
    DELETE FROM memory_roots
    WHERE object_id = p_object_id;

    GET DIAGNOSTICS v_deleted = ROW_COUNT;

    IF v_deleted = 0 THEN
        RAISE EXCEPTION 'Object is not a registered root';
    END IF;

    RAISE NOTICE 'Root removed: %', p_object_id;
END;
$$;

-- ---------------------------------------------------------
-- 9. CREATE OBJECT REFERENCE
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION link_objects(
    p_source VARCHAR,
    p_target VARCHAR
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM heap_objects
        WHERE object_id = p_source
    ) THEN
        RAISE EXCEPTION 'Unknown source object: %', p_source;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM heap_objects
        WHERE object_id = p_target
    ) THEN
        RAISE EXCEPTION 'Unknown target object: %', p_target;
    END IF;

    INSERT INTO object_references(source_id, target_id)
    VALUES (p_source, p_target)
    ON CONFLICT DO NOTHING;

    RAISE NOTICE 'Reference created: % -> %',
        p_source, p_target;
END;
$$;

-- ---------------------------------------------------------
-- 10. REMOVE OBJECT REFERENCE
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION unlink_objects(
    p_source VARCHAR,
    p_target VARCHAR
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_deleted INTEGER;
BEGIN
    DELETE FROM object_references
    WHERE source_id = p_source
      AND target_id = p_target;

    GET DIAGNOSTICS v_deleted = ROW_COUNT;

    IF v_deleted = 0 THEN
        RAISE EXCEPTION 'Reference does not exist';
    END IF;

    RAISE NOTICE 'Reference removed: % -> %',
        p_source, p_target;
END;
$$;

-- ---------------------------------------------------------
-- 11. MARK-AND-SWEEP GARBAGE COLLECTION
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION collect_garbage()
RETURNS TABLE (
    collected_objects BIGINT,
    reclaimed_bytes BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_count BIGINT;
    v_reclaimed BIGINT;
BEGIN
    -- Serialize garbage collection with allocations.
    PERFORM 1
    FROM memory_configuration
    WHERE configuration_id = 1
    FOR UPDATE;

    -- Prevent concurrent modifications to the object graph.
    LOCK TABLE heap_objects IN SHARE ROW EXCLUSIVE MODE;
    LOCK TABLE memory_roots IN SHARE ROW EXCLUSIVE MODE;
    LOCK TABLE object_references IN SHARE ROW EXCLUSIVE MODE;

    -- Mark phase: Find all objects reachable from roots.
    CREATE TEMP TABLE IF NOT EXISTS gc_reachable (
        object_id VARCHAR(128) PRIMARY KEY
    ) ON COMMIT DROP;

    TRUNCATE TABLE gc_reachable;

    INSERT INTO gc_reachable(object_id)
    WITH RECURSIVE reachable(object_id) AS (
        SELECT object_id
        FROM memory_roots

        UNION

        SELECT r.target_id
        FROM object_references r
        INNER JOIN reachable previous
            ON r.source_id = previous.object_id
    )
    SELECT object_id
    FROM reachable;

    -- Calculate reclaimable memory.
    SELECT
        COUNT(*),
        COALESCE(SUM(h.object_size), 0)
    INTO v_count, v_reclaimed
    FROM heap_objects h
    LEFT JOIN gc_reachable g
        ON g.object_id = h.object_id
    WHERE g.object_id IS NULL;

    -- Sweep phase: Delete unreachable objects.
    DELETE FROM heap_objects h
    WHERE NOT EXISTS (
        SELECT 1
        FROM gc_reachable g
        WHERE g.object_id = h.object_id
    );

    UPDATE memory_statistics
    SET total_collections = total_collections + 1,
        total_reclaimed_bytes =
            total_reclaimed_bytes + v_reclaimed
    WHERE statistics_id = 1;

    DROP TABLE gc_reachable;

    collected_objects := v_count;
    reclaimed_bytes := v_reclaimed;

    RAISE NOTICE
        'GC completed: % objects removed, % bytes reclaimed',
        v_count, v_reclaimed;

    RETURN NEXT;
END;
$$;

-- ---------------------------------------------------------
-- 12. MEMORY STATISTICS
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION get_memory_statistics()
RETURNS TABLE (
    heap_objects BIGINT,
    root_references BIGINT,
    allocated_memory BIGINT,
    total_allocations BIGINT,
    total_collections BIGINT,
    total_reclaimed_bytes BIGINT
)
LANGUAGE SQL
STABLE
AS $$
    SELECT
        (SELECT COUNT(*) FROM heap_objects),
        (SELECT COUNT(*) FROM memory_roots),
        (SELECT COALESCE(SUM(object_size), 0) FROM heap_objects),
        s.total_allocations,
        s.total_collections,
        s.total_reclaimed_bytes
    FROM memory_statistics s
    WHERE s.statistics_id = 1;
$$;

-- ---------------------------------------------------------
-- 13. DEMONSTRATION
-- ---------------------------------------------------------

-- Create objects.
SELECT allocate_object('A', 100);
SELECT allocate_object('B', 200);
SELECT allocate_object('C', 300);
SELECT allocate_object('D', 400);
SELECT allocate_object('E', 500);

-- Register root.
SELECT add_root('A');

-- Create references.
SELECT link_objects('A', 'B');
SELECT link_objects('B', 'C');

-- Create an unreachable cycle.
SELECT link_objects('D', 'E');
SELECT link_objects('E', 'D');

-- Display initial statistics.
SELECT * FROM get_memory_statistics();

-- Expected:
-- A, B, C remain reachable.
-- D and E are unreachable despite referencing each other.

-- Execute garbage collection.
SELECT * FROM collect_garbage();

-- Display final statistics.
SELECT * FROM get_memory_statistics();

-- Display surviving objects.
SELECT object_id, object_size
FROM heap_objects
ORDER BY object_id;

-- ---------------------------------------------------------
-- 14. CLEANUP OPTION
-- ---------------------------------------------------------

-- Uncomment the following statements to remove all
-- simulator data without removing the functions or schema.

-- TRUNCATE TABLE object_references CASCADE;
-- TRUNCATE TABLE memory_roots CASCADE;
-- TRUNCATE TABLE heap_objects CASCADE;

COMMIT;
