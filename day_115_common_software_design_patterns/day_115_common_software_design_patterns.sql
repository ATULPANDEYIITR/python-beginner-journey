-- Day 115: Relational representations of common design patterns.
-- SQL does not provide application-language class patterns, but tables can
-- persist strategy choices, observers/subscriptions, and events for processing.

BEGIN;

CREATE TEMP TABLE discount_strategy (
    strategy_code TEXT PRIMARY KEY,
    percentage NUMERIC(5, 2) NOT NULL CHECK (percentage BETWEEN 0 AND 100)
) ON COMMIT DROP;

INSERT INTO discount_strategy VALUES
    ('none', 0), ('member', 10), ('seasonal', 15);

CREATE TEMP TABLE invoice (
    invoice_id TEXT PRIMARY KEY,
    subtotal NUMERIC(12, 2) NOT NULL CHECK (subtotal >= 0),
    strategy_code TEXT NOT NULL REFERENCES discount_strategy(strategy_code)
) ON COMMIT DROP;

INSERT INTO invoice VALUES ('INV-001', 1000, 'member');

-- Strategy lookup: the invoice stores the selected policy key.
SELECT
    i.invoice_id,
    i.subtotal,
    s.strategy_code,
    s.percentage,
    round(i.subtotal * (1 - s.percentage / 100), 2) AS total_after_discount
FROM invoice AS i
JOIN discount_strategy AS s USING (strategy_code);

CREATE TEMP TABLE event_subscription (
    event_name TEXT NOT NULL,
    subscriber_name TEXT NOT NULL,
    PRIMARY KEY (event_name, subscriber_name)
) ON COMMIT DROP;

CREATE TEMP TABLE event_outbox (
    event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_name TEXT NOT NULL,
    payload JSONB NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
) ON COMMIT DROP;

INSERT INTO event_subscription VALUES
    ('invoice.paid', 'email-notification'),
    ('invoice.paid', 'audit-log');

INSERT INTO event_outbox (event_name, payload)
VALUES ('invoice.paid', '{"invoice_id":"INV-001"}'::JSONB);

-- An event processor can join the outbox to its subscribers.
SELECT e.event_id, e.event_name, s.subscriber_name, e.payload
FROM event_outbox AS e
JOIN event_subscription AS s USING (event_name)
ORDER BY s.subscriber_name;

ROLLBACK;
