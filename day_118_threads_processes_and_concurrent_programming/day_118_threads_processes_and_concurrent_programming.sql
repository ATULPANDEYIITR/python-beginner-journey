-- Day 118: Concurrent database workers using a PostgreSQL job queue.
-- SQL does not create OS threads. This example demonstrates how multiple
-- independent worker transactions can safely claim different jobs.

BEGIN;

CREATE TEMP TABLE background_job (
    job_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    task_name TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'claimed', 'completed')),
    worker_name TEXT,
    claimed_at TIMESTAMPTZ
) ON COMMIT DROP;

INSERT INTO background_job (task_name) VALUES
    ('send report'), ('refresh cache'), ('rebuild index'), ('email summary');

-- In production, each worker runs this statement in its own transaction.
-- FOR UPDATE SKIP LOCKED lets workers skip rows already locked by another
-- claimant, preventing two workers from selecting the same pending job.
WITH next_jobs AS (
    SELECT job_id
    FROM background_job
    WHERE status = 'pending'
    ORDER BY job_id
    FOR UPDATE SKIP LOCKED
    LIMIT 2
)
UPDATE background_job AS job
SET status = 'claimed',
    worker_name = 'worker-A',
    claimed_at = CURRENT_TIMESTAMP
FROM next_jobs
WHERE job.job_id = next_jobs.job_id
RETURNING job.job_id, job.task_name, job.status, job.worker_name;

-- A second independent worker would run the same claim statement with
-- worker_name = 'worker-B'. It would receive different unlocked rows.

UPDATE background_job
SET status = 'completed'
WHERE worker_name = 'worker-A';

SELECT job_id, task_name, status, worker_name
FROM background_job
ORDER BY job_id;

ROLLBACK;
