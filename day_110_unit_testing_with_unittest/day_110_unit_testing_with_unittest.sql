-- Day 110: Unit-style database tests with PostgreSQL.
-- A temporary table isolates the fixture. DO blocks act as assertions.
-- Run the script using psql or pgAdmin.

BEGIN;

CREATE TEMP TABLE cart_item (
    item_name TEXT PRIMARY KEY,
    unit_price NUMERIC(10, 2) NOT NULL CHECK (unit_price >= 0),
    quantity INTEGER NOT NULL CHECK (quantity > 0)
) ON COMMIT DROP;

-- Fixture setup: a test cart starts with two notebooks.
INSERT INTO cart_item VALUES ('Notebook', 50.00, 2);

-- Unit test: adding a separate item changes count and subtotal.
INSERT INTO cart_item VALUES ('Pen', 10.00, 3);

DO $$
DECLARE
    actual_count INTEGER;
    actual_total NUMERIC(10, 2);
BEGIN
    SELECT SUM(quantity), SUM(unit_price * quantity)
    INTO actual_count, actual_total
    FROM cart_item;

    IF actual_count <> 5 THEN
        RAISE EXCEPTION 'Expected item count 5, got %', actual_count;
    END IF;
    IF actual_total <> 130.00 THEN
        RAISE EXCEPTION 'Expected subtotal 130.00, got %', actual_total;
    END IF;
    RAISE NOTICE 'PASS: cart count and subtotal';
END;
$$;

-- Test fixture update: same item combines quantities.
UPDATE cart_item
SET quantity = quantity + 1
WHERE item_name = 'Notebook';

DO $$
DECLARE
    actual_quantity INTEGER;
BEGIN
    SELECT quantity INTO actual_quantity
    FROM cart_item WHERE item_name = 'Notebook';

    IF actual_quantity <> 3 THEN
        RAISE EXCEPTION 'Expected notebook quantity 3, got %', actual_quantity;
    END IF;
    RAISE NOTICE 'PASS: repeated item quantity';
END;
$$;

-- Negative test: a zero quantity must violate the table constraint.
DO $$
BEGIN
    BEGIN
        INSERT INTO cart_item VALUES ('Pencil', 5.00, 0);
        RAISE EXCEPTION 'Expected quantity CHECK constraint to fail';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS: invalid quantity rejected';
    END;
END;
$$;

SELECT item_name, unit_price, quantity,
       unit_price * quantity AS line_total
FROM cart_item ORDER BY item_name;

ROLLBACK;
