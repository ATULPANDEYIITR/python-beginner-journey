-- Day 113: Clean SQL through naming, constraints, and readable query stages.
-- PostgreSQL 15+. The schema validates records close to the data boundary.

BEGIN;

CREATE TEMP TABLE expense (
    expense_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    description TEXT NOT NULL CHECK (length(btrim(description)) > 0),
    category TEXT NOT NULL CHECK (length(btrim(category)) > 0),
    amount NUMERIC(12, 2) NOT NULL CHECK (amount > 0)
) ON COMMIT DROP;

INSERT INTO expense (description, category, amount) VALUES
    ('Train ticket', 'travel', 450.00),
    ('Notebook', 'office', 85.50),
    ('Taxi', 'travel', 220.00);

-- CTEs name each stage and make the query easier to review.
WITH category_totals AS (
    SELECT
        lower(btrim(category)) AS category,
        SUM(amount) AS category_total
    FROM expense
    GROUP BY lower(btrim(category))
),
overall_total AS (
    SELECT SUM(amount) AS total_amount
    FROM expense
)
SELECT
    category_totals.category,
    category_totals.category_total,
    overall_total.total_amount
FROM category_totals
CROSS JOIN overall_total
ORDER BY category_totals.category;

-- A failed insert is a validation outcome, not something to silently ignore.
DO $$
BEGIN
    BEGIN
        INSERT INTO expense (description, category, amount)
        VALUES ('Invalid', 'office', -2);
        RAISE EXCEPTION 'Expected positive-amount constraint to fail';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS: invalid amount rejected';
    END;
END;
$$;

ROLLBACK;
