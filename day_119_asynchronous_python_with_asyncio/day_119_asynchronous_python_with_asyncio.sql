-- Day 119: Asynchronous work coordination represented as a database job queue.
-- A relational SQL statement is not an asyncio coroutine. An application
-- worker can poll/claim rows and process work outside the database session.

BEGIN;

CREATE TEMP TABLE async_job (
    job_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_name TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'running', 'completed', 'failed')),
    result JSONB,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMPTZ
) ON COMMIT DROP;

INSERT INTO async_job (job_name) VALUES
    ('fetch item 1'), ('fetch item 2'), ('fetch item 3');

-- Claim work quickly, commit, then let the application perform the slow
-- operation outside the transaction. Never hold row locks during network I/O.
WITH claimed AS (
    SELECT job_id
    FROM async_job
    WHERE status = 'pending'
    ORDER BY job_id
    FOR UPDATE SKIP LOCKED
    LIMIT 2
)
UPDATE async_job AS job
SET status = 'running'
FROM claimed
WHERE job.job_id = claimed.job_id
RETURNING job.job_id, job.job_name, job.status;

-- Simulated worker result delivery.
UPDATE async_job
SET status = 'completed',
    result = jsonb_build_object('message', 'processed'),
    completed_at = CURRENT_TIMESTAMP
WHERE status = 'running';

SELECT job_id, job_name, status, result, submitted_at, completed_at
FROM async_job
ORDER BY job_id;

ROLLBACK;
