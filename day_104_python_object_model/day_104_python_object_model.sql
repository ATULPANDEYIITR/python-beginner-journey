/*
 * PostgreSQL Object Model Demonstration
 *
 * Demonstrates relational representations of object-model concepts:
 * - Composite types
 * - Domains
 * - Tables and object identity
 * - Inheritance
 * - Encapsulation through controlled functions
 * - Constraints and validation
 * - JSONB attributes
 * - Functions and polymorphic operations
 * - Triggers
 * - Catalog-based introspection
 *
 * Run using:
 * psql -v ON_ERROR_STOP=1 -f python_object_model.sql
 */

BEGIN;

DROP SCHEMA IF EXISTS object_model_demo CASCADE;
CREATE SCHEMA object_model_demo;

SET search_path TO object_model_demo, public;

-- Positive finite monetary values.
CREATE DOMAIN positive_price AS NUMERIC(14, 2)
CHECK (
    VALUE > 0
    AND VALUE <> 'NaN'::NUMERIC
);

-- Valid product names.
CREATE DOMAIN valid_object_name AS VARCHAR(120)
CHECK (
    LENGTH(BTRIM(VALUE)) > 0
);

-- Composite type representing an object value.
CREATE TYPE entity_value AS (
    object_name valid_object_name,
    object_category VARCHAR(50)
);

-- Base entity table.
CREATE TABLE entities (
    entity_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    object_name valid_object_name NOT NULL,
    object_category VARCHAR(50) NOT NULL DEFAULT 'entity',
    attributes JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT entity_category_not_empty
        CHECK (LENGTH(BTRIM(object_category)) > 0),

    CONSTRAINT entity_attributes_object
        CHECK (JSONB_TYPEOF(attributes) = 'object')
);

-- Specialized product table.
CREATE TABLE products (
    entity_id BIGINT PRIMARY KEY
        REFERENCES entities(entity_id) ON DELETE CASCADE,

    price positive_price NOT NULL,
    currency CHAR(3) NOT NULL DEFAULT 'INR',

    CONSTRAINT currency_uppercase
        CHECK (currency ~ '^[A-Z]{3}$')
);

-- Specialized discounted product table.
CREATE TABLE discounted_products (
    entity_id BIGINT PRIMARY KEY
        REFERENCES products(entity_id) ON DELETE CASCADE,

    discount_percent NUMERIC(5, 2) NOT NULL,

    CONSTRAINT valid_discount
        CHECK (
            discount_percent >= 0
            AND discount_percent <= 100
        )
);

-- Index for category-based object retrieval.
CREATE INDEX entities_category_idx
ON entities(object_category);

-- Index for JSONB attribute lookup.
CREATE INDEX entities_attributes_idx
ON entities USING GIN(attributes);

-- Insert a base entity.
CREATE OR REPLACE FUNCTION create_entity(
    p_name TEXT,
    p_category TEXT DEFAULT 'entity',
    p_attributes JSONB DEFAULT '{}'::JSONB
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    new_id BIGINT;
BEGIN
    IF p_name IS NULL OR LENGTH(BTRIM(p_name)) = 0 THEN
        RAISE EXCEPTION 'Entity name cannot be empty.';
    END IF;

    IF p_category IS NULL OR LENGTH(BTRIM(p_category)) = 0 THEN
        RAISE EXCEPTION 'Entity category cannot be empty.';
    END IF;

    IF p_attributes IS NULL
       OR JSONB_TYPEOF(p_attributes) <> 'object' THEN
        RAISE EXCEPTION 'Attributes must be a JSON object.';
    END IF;

    INSERT INTO entities (
        object_name,
        object_category,
        attributes
    )
    VALUES (
        BTRIM(p_name),
        BTRIM(p_category),
        p_attributes
    )
    RETURNING entity_id INTO new_id;

    RETURN new_id;
END;
$$;

-- Create a product using the base entity and specialized table.
CREATE OR REPLACE FUNCTION create_product(
    p_name TEXT,
    p_price NUMERIC,
    p_attributes JSONB DEFAULT '{}'::JSONB
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    new_id BIGINT;
BEGIN
    IF p_price IS NULL OR p_price <= 0
       OR p_price = 'NaN'::NUMERIC THEN
        RAISE EXCEPTION 'Price must be positive and finite.';
    END IF;

    new_id := create_entity(
        p_name,
        'product',
        p_attributes
    );

    INSERT INTO products(entity_id, price)
    VALUES (new_id, p_price);

    RETURN new_id;
END;
$$;

-- Add a discount to an existing product.
CREATE OR REPLACE FUNCTION apply_discount(
    p_entity_id BIGINT,
    p_discount NUMERIC
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_discount IS NULL
       OR p_discount < 0
       OR p_discount > 100 THEN
        RAISE EXCEPTION 'Discount must be between 0 and 100.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM products
        WHERE entity_id = p_entity_id
    ) THEN
        RAISE EXCEPTION 'Product does not exist.';
    END IF;

    INSERT INTO discounted_products(
        entity_id,
        discount_percent
    )
    VALUES (
        p_entity_id,
        p_discount
    )
    ON CONFLICT (entity_id)
    DO UPDATE SET discount_percent = EXCLUDED.discount_percent;
END;
$$;

-- Calculate the effective product price.
CREATE OR REPLACE FUNCTION calculate_final_price(
    p_entity_id BIGINT
)
RETURNS NUMERIC(14, 2)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    result_price NUMERIC(14, 2);
BEGIN
    SELECT
        ROUND(
            p.price * (
                1 - COALESCE(d.discount_percent, 0) / 100
            ),
            2
        )
    INTO result_price
    FROM products p
    LEFT JOIN discounted_products d
        ON d.entity_id = p.entity_id
    WHERE p.entity_id = p_entity_id;

    IF result_price IS NULL THEN
        RAISE EXCEPTION 'Product does not exist.';
    END IF;

    RETURN result_price;
END;
$$;

-- Retrieve a unified object representation.
CREATE OR REPLACE VIEW object_details AS
SELECT
    e.entity_id,
    e.object_name,
    e.object_category,
    e.attributes,
    p.price,
    p.currency,
    d.discount_percent,
    CASE
        WHEN p.entity_id IS NOT NULL THEN
            ROUND(
                p.price * (
                    1 - COALESCE(d.discount_percent, 0) / 100
                ),
                2
            )
        ELSE NULL
    END AS final_price,
    e.created_at
FROM entities e
LEFT JOIN products p
    ON p.entity_id = e.entity_id
LEFT JOIN discounted_products d
    ON d.entity_id = p.entity_id;

-- Demonstration records.
DO $$
DECLARE
    laptop_id BIGINT;
    phone_id BIGINT;
    monitor_id BIGINT;
    laptop_total NUMERIC;
BEGIN
    laptop_id := create_product(
        'Laptop',
        75000,
        '{"brand": "Example", "memory_gb": 16}'::JSONB
    );

    phone_id := create_product(
        'Phone',
        30000,
        '{"brand": "Example", "memory_gb": 8}'::JSONB
    );

    monitor_id := create_product(
        'Monitor',
        20000,
        '{"resolution": "4K"}'::JSONB
    );

    PERFORM apply_discount(monitor_id, 10);

    laptop_total := calculate_final_price(laptop_id);

    RAISE NOTICE 'Laptop price: %', laptop_total;
    RAISE NOTICE 'Monitor discounted price: %',
        calculate_final_price(monitor_id);

    RAISE NOTICE 'Created products: %',
        (SELECT COUNT(*) FROM products);
END;
$$;

-- Query the object representation.
SELECT
    entity_id,
    object_name,
    object_category,
    price,
    discount_percent,
    final_price,
    attributes
FROM object_details
ORDER BY entity_id;

-- Demonstrate composite values.
SELECT ROW(
    'Example Entity'::valid_object_name,
    'entity'
)::entity_value AS composite_object;

-- Demonstrate object introspection.
SELECT
    table_name,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'object_model_demo'
  AND table_name IN (
      'entities',
      'products',
      'discounted_products'
  )
ORDER BY table_name, ordinal_position;

-- Demonstrate JSONB attribute lookup.
SELECT
    object_name,
    attributes ->> 'brand' AS brand
FROM entities
WHERE attributes ? 'brand';

COMMIT;
