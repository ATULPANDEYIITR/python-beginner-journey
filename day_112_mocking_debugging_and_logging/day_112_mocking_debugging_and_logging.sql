-- Day 112: Database-side logging and failure simulation.
-- PostgreSQL is used to demonstrate audit records and exception context.
-- Mocking external application dependencies is normally performed by the
-- application test framework; SQL can still create deterministic fixtures.

BEGIN;

CREATE TEMP TABLE inventory_fixture (
    sku TEXT PRIMARY KEY,
    available_quantity INTEGER NOT NULL CHECK (available_quantity >= 0)
) ON COMMIT DROP;

CREATE TEMP TABLE reservation_audit (
    audit_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sku TEXT NOT NULL,
    requested_quantity INTEGER NOT NULL,
    outcome TEXT NOT NULL,
    detail TEXT NOT NULL,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
) ON COMMIT DROP;

INSERT INTO inventory_fixture VALUES ('BOOK-01', 8), ('PEN-02', 2);

DO $$
DECLARE
    requested_sku TEXT := 'BOOK-01';
    requested_quantity INTEGER := 3;
    available_quantity INTEGER;
BEGIN
    SELECT available_quantity INTO available_quantity
    FROM inventory_fixture
    WHERE sku = requested_sku;

    IF available_quantity IS NULL THEN
        INSERT INTO reservation_audit
            (sku, requested_quantity, outcome, detail)
        VALUES (requested_sku, requested_quantity, 'REJECTED', 'unknown SKU');
        RAISE EXCEPTION 'Unknown SKU: %', requested_sku;
    END IF;

    IF available_quantity < requested_quantity THEN
        INSERT INTO reservation_audit
            (sku, requested_quantity, outcome, detail)
        VALUES (requested_sku, requested_quantity, 'REJECTED', 'insufficient stock');
    ELSE
        INSERT INTO reservation_audit
            (sku, requested_quantity, outcome, detail)
        VALUES (requested_sku, requested_quantity, 'ACCEPTED', 'fixture reservation');
    END IF;

    RAISE NOTICE 'Reservation decision recorded for %', requested_sku;
END;
$$;

-- Demonstrate a handled failure with context instead of silently ignoring it.
DO $$
BEGIN
    BEGIN
        INSERT INTO inventory_fixture VALUES ('INVALID', -1);
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'Expected failure: invalid stock rejected by CHECK';
    END;
END;
$$;

SELECT audit_id, sku, requested_quantity, outcome, detail, recorded_at
FROM reservation_audit
ORDER BY audit_id;

ROLLBACK;
