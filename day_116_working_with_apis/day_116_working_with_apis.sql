-- Day 116: API contracts, JSON payloads, and request audit in PostgreSQL.
-- The database is not itself an HTTP client. This schema shows how an
-- application can validate and persist API request/response metadata safely.

BEGIN;

CREATE TEMP TABLE api_endpoint (
    endpoint_path TEXT PRIMARY KEY,
    allowed_method TEXT NOT NULL CHECK (allowed_method IN ('GET', 'POST')),
    success_status INTEGER NOT NULL CHECK (success_status BETWEEN 200 AND 299)
) ON COMMIT DROP;

INSERT INTO api_endpoint VALUES
    ('/health', 'GET', 200),
    ('/items/{id}', 'GET', 200),
    ('/echo', 'POST', 200);

CREATE TEMP TABLE api_request_audit (
    request_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    endpoint_path TEXT NOT NULL,
    http_method TEXT NOT NULL,
    response_status INTEGER NOT NULL CHECK (response_status BETWEEN 100 AND 599),
    request_payload JSONB,
    response_payload JSONB NOT NULL,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
) ON COMMIT DROP;

-- Use JSONB for structured payloads; do not store authentication secrets.
INSERT INTO api_request_audit (
    endpoint_path, http_method, response_status, request_payload, response_payload
)
VALUES (
    '/echo',
    'POST',
    200,
    '{"course":"Python","day":116}'::JSONB,
    '{"received":{"course":"Python","day":116}}'::JSONB
);

-- Validate a request contract before treating a response as successful.
DO $$
DECLARE
    method_name TEXT := 'POST';
    endpoint_name TEXT := '/echo';
    accepted_method TEXT;
BEGIN
    SELECT allowed_method INTO accepted_method
    FROM api_endpoint WHERE endpoint_path = endpoint_name;

    IF accepted_method IS NULL THEN
        RAISE EXCEPTION 'Unknown endpoint: %', endpoint_name;
    END IF;
    IF accepted_method <> method_name THEN
        RAISE EXCEPTION 'Method % is not allowed for %', method_name, endpoint_name;
    END IF;
    RAISE NOTICE 'PASS: API method and endpoint contract';
END;
$$;

SELECT
    request_id,
    endpoint_path,
    http_method,
    response_status,
    response_payload -> 'received' AS received_payload,
    recorded_at
FROM api_request_audit
ORDER BY request_id;

ROLLBACK;
