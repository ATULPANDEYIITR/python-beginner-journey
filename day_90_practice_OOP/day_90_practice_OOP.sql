-- ============================================================
-- OBJECT-ORIENTED PROGRAMMING PRACTICE
-- RELATIONAL IMPLEMENTATION: LIBRARY MANAGEMENT SYSTEM
-- PostgreSQL 15+
-- ============================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS oop_library;

SET search_path TO oop_library, public;

-- ============================================================
-- 1. ENUM TYPES
-- ============================================================

CREATE TYPE member_type AS ENUM (
    'STUDENT',
    'FACULTY'
);

CREATE TYPE book_category AS ENUM (
    'PROGRAMMING',
    'SCIENCE',
    'BUSINESS'
);

CREATE TYPE loan_status AS ENUM (
    'ACTIVE',
    'RETURNED'
);

CREATE TYPE notification_type AS ENUM (
    'BORROWED',
    'RETURNED',
    'OVERDUE'
);

-- ============================================================
-- 2. MEMBERS
-- Represents the persistent state of the Member abstraction.
-- ============================================================

CREATE TABLE members (
    member_id VARCHAR(30) PRIMARY KEY,
    member_name VARCHAR(120) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    member_type member_type NOT NULL,
    borrowing_limit INTEGER NOT NULL,
    loan_period_days INTEGER NOT NULL,
    fine_per_day NUMERIC(10, 2) NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_member_name
        CHECK (length(trim(member_name)) > 0),

    CONSTRAINT valid_member_email
        CHECK (email ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'),

    CONSTRAINT valid_borrowing_limit
        CHECK (borrowing_limit > 0),

    CONSTRAINT valid_loan_period
        CHECK (loan_period_days > 0),

    CONSTRAINT valid_fine
        CHECK (fine_per_day >= 0),

    -- Enforce member-specific policy values.
    CONSTRAINT member_policy_consistency
        CHECK (
            (member_type = 'STUDENT'
                AND borrowing_limit = 3
                AND loan_period_days = 14
                AND fine_per_day = 1.00)
            OR
            (member_type = 'FACULTY'
                AND borrowing_limit = 10
                AND loan_period_days = 30
                AND fine_per_day = 0.50)
        )
);

-- ============================================================
-- 3. BOOKS
-- Represents encapsulated inventory state.
-- ============================================================

CREATE TABLE books (
    book_id VARCHAR(30) PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    author VARCHAR(150) NOT NULL,
    category book_category NOT NULL,

    total_copies INTEGER NOT NULL,
    available_copies INTEGER NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_book_title
        CHECK (length(trim(title)) > 0),

    CONSTRAINT valid_book_author
        CHECK (length(trim(author)) > 0),

    CONSTRAINT valid_total_copies
        CHECK (total_copies >= 0),

    CONSTRAINT valid_available_copies
        CHECK (
            available_copies >= 0
            AND available_copies <= total_copies
        )
);

CREATE INDEX idx_books_title
    ON books (lower(title));

CREATE INDEX idx_books_author
    ON books (lower(author));

CREATE INDEX idx_books_category
    ON books (category);

-- ============================================================
-- 4. LOANS
-- Models composition between books and members.
-- ============================================================

CREATE TABLE loans (
    loan_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    book_id VARCHAR(30) NOT NULL
        REFERENCES books(book_id),

    member_id VARCHAR(30) NOT NULL
        REFERENCES members(member_id),

    borrowed_on DATE NOT NULL,
    due_on DATE NOT NULL,
    returned_on DATE,

    status loan_status NOT NULL DEFAULT 'ACTIVE',

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT valid_loan_dates
        CHECK (due_on >= borrowed_on),

    CONSTRAINT valid_return_date
        CHECK (
            returned_on IS NULL
            OR returned_on >= borrowed_on
        ),

    CONSTRAINT consistent_loan_state
        CHECK (
            (status = 'ACTIVE' AND returned_on IS NULL)
            OR
            (status = 'RETURNED' AND returned_on IS NOT NULL)
        )
);

-- Efficient active-loan lookups.
CREATE INDEX idx_loans_member_active
    ON loans (member_id)
    WHERE status = 'ACTIVE';

CREATE INDEX idx_loans_book_active
    ON loans (book_id)
    WHERE status = 'ACTIVE';

CREATE INDEX idx_loans_overdue
    ON loans (due_on)
    WHERE status = 'ACTIVE';

-- ============================================================
-- 5. REVIEW-STYLE AUDIT AND NOTIFICATION RECORDS
-- ============================================================

CREATE TABLE loan_notifications (
    notification_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    loan_id BIGINT NOT NULL
        REFERENCES loans(loan_id),

    event_type notification_type NOT NULL,

    message TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_notifications_loan
    ON loan_notifications (loan_id, created_at DESC);

-- ============================================================
-- 6. MEMBER POLICY FUNCTION
-- Database equivalent of polymorphic member behavior.
-- ============================================================

CREATE OR REPLACE FUNCTION calculate_member_fine(
    p_member_id VARCHAR,
    p_overdue_days INTEGER
)
RETURNS NUMERIC(10, 2)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_rate NUMERIC(10, 2);
BEGIN
    IF p_overdue_days IS NULL OR p_overdue_days < 0 THEN
        RAISE EXCEPTION 'Overdue days cannot be negative';
    END IF;

    SELECT fine_per_day
    INTO v_rate
    FROM members
    WHERE member_id = p_member_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member % not found', p_member_id;
    END IF;

    RETURN ROUND(v_rate * p_overdue_days, 2);
END;
$$;

-- ============================================================
-- 7. BORROWING VALIDATION TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION validate_loan_creation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_available INTEGER;
    v_limit INTEGER;
    v_period INTEGER;
    v_active_count INTEGER;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF OLD.status = 'RETURNED'
           AND NEW.status <> 'RETURNED' THEN
            RAISE EXCEPTION 'Returned loans cannot be reopened';
        END IF;

        IF OLD.book_id <> NEW.book_id
           OR OLD.member_id <> NEW.member_id
           OR OLD.borrowed_on <> NEW.borrowed_on
           OR OLD.due_on <> NEW.due_on THEN
            RAISE EXCEPTION 'Loan identity and original terms are immutable';
        END IF;

        RETURN NEW;
    END IF;

    IF NEW.status <> 'ACTIVE' OR NEW.returned_on IS NOT NULL THEN
        RAISE EXCEPTION 'New loans must begin in ACTIVE state';
    END IF;

    -- Lock member row to serialize borrowing-limit checks.
    SELECT borrowing_limit, loan_period_days
    INTO v_limit, v_period
    FROM members
    WHERE member_id = NEW.member_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member % not found', NEW.member_id;
    END IF;

    SELECT COUNT(*)
    INTO v_active_count
    FROM loans
    WHERE member_id = NEW.member_id
      AND status = 'ACTIVE';

    IF v_active_count >= v_limit THEN
        RAISE EXCEPTION 'Member borrowing limit exceeded';
    END IF;

    IF NEW.due_on <> NEW.borrowed_on + v_period THEN
        RAISE EXCEPTION 'Incorrect loan period for member';
    END IF;

    -- Lock book inventory to prevent concurrent over-borrowing.
    SELECT available_copies
    INTO v_available
    FROM books
    WHERE book_id = NEW.book_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Book % not found', NEW.book_id;
    END IF;

    IF v_available <= 0 THEN
        RAISE EXCEPTION 'No copies available';
    END IF;

    UPDATE books
    SET available_copies = available_copies - 1
    WHERE book_id = NEW.book_id;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_loan_creation
BEFORE INSERT OR UPDATE ON loans
FOR EACH ROW
EXECUTE FUNCTION validate_loan_creation();

-- ============================================================
-- 8. RETURN PROCESSING TRIGGER
-- ============================================================

CREATE OR REPLACE FUNCTION process_loan_return()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_member_email VARCHAR(255);
    v_book_title VARCHAR(255);
BEGIN
    IF OLD.status = 'RETURNED' AND NEW.status = 'RETURNED' THEN
        RETURN NEW;
    END IF;

    IF OLD.status = 'RETURNED' AND NEW.status <> 'RETURNED' THEN
        RAISE EXCEPTION 'Returned loan cannot change state';
    END IF;

    IF OLD.status = 'ACTIVE' AND NEW.status = 'RETURNED' THEN

        IF NEW.returned_on < OLD.borrowed_on THEN
            RAISE EXCEPTION 'Invalid return date';
        END IF;

        UPDATE books
        SET available_copies = available_copies + 1
        WHERE book_id = OLD.book_id
          AND available_copies < total_copies;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Inventory restoration failed';
        END IF;

        SELECT email
        INTO v_member_email
        FROM members
        WHERE member_id = OLD.member_id;

        SELECT title
        INTO v_book_title
        FROM books
        WHERE book_id = OLD.book_id;

        INSERT INTO loan_notifications (
            loan_id,
            event_type,
            message
        )
        VALUES (
            NEW.loan_id,
            'RETURNED',
            'Returned: ' || v_book_title ||
            ' by ' || v_member_email
        );

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_process_loan_return
AFTER UPDATE OF status ON loans
FOR EACH ROW
WHEN (
    OLD.status = 'ACTIVE'
    AND NEW.status = 'RETURNED'
)
EXECUTE FUNCTION process_loan_return();

-- ============================================================
-- 9. BORROWING PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE borrow_book(
    p_member_id VARCHAR,
    p_book_id VARCHAR,
    p_borrowed_on DATE
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_loan_period INTEGER;
    v_loan_id BIGINT;
    v_email VARCHAR(255);
    v_title VARCHAR(255);
BEGIN
    IF p_borrowed_on IS NULL THEN
        RAISE EXCEPTION 'Borrowing date is required';
    END IF;

    SELECT loan_period_days, email
    INTO v_loan_period, v_email
    FROM members
    WHERE member_id = p_member_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member not found';
    END IF;

    SELECT title
    INTO v_title
    FROM books
    WHERE book_id = p_book_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Book not found';
    END IF;

    INSERT INTO loans (
        book_id,
        member_id,
        borrowed_on,
        due_on
    )
    VALUES (
        p_book_id,
        p_member_id,
        p_borrowed_on,
        p_borrowed_on + v_loan_period
    )
    RETURNING loan_id INTO v_loan_id;

    INSERT INTO loan_notifications (
        loan_id,
        event_type,
        message
    )
    VALUES (
        v_loan_id,
        'BORROWED',
        'Borrowed ' || v_title || ' by ' || v_email
    );

    RAISE NOTICE 'Loan created: %', v_loan_id;
END;
$$;

-- ============================================================
-- 10. RETURN PROCEDURE
-- ============================================================

CREATE OR REPLACE PROCEDURE return_book(
    p_loan_id BIGINT,
    p_returned_on DATE
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status loan_status;
    v_borrowed_on DATE;
BEGIN
    IF p_returned_on IS NULL THEN
        RAISE EXCEPTION 'Return date is required';
    END IF;

    SELECT status, borrowed_on
    INTO v_status, v_borrowed_on
    FROM loans
    WHERE loan_id = p_loan_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Loan % not found', p_loan_id;
    END IF;

    IF v_status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'Loan is not active';
    END IF;

    IF p_returned_on < v_borrowed_on THEN
        RAISE EXCEPTION 'Return date precedes borrowing date';
    END IF;

    UPDATE loans
    SET status = 'RETURNED',
        returned_on = p_returned_on
    WHERE loan_id = p_loan_id;

    RAISE NOTICE 'Loan % returned successfully', p_loan_id;
END;
$$;

-- ============================================================
-- 11. OVERDUE LOANS VIEW
-- ============================================================

CREATE OR REPLACE VIEW overdue_loans AS
SELECT
    l.loan_id,
    l.book_id,
    b.title,
    l.member_id,
    m.member_name,
    m.email,
    l.borrowed_on,
    l.due_on,
    CURRENT_DATE - l.due_on AS overdue_days,
    calculate_member_fine(
        l.member_id,
        CURRENT_DATE - l.due_on
    ) AS current_fine
FROM loans l
JOIN books b
    ON b.book_id = l.book_id
JOIN members m
    ON m.member_id = l.member_id
WHERE l.status = 'ACTIVE'
  AND l.due_on < CURRENT_DATE;

-- ============================================================
-- 12. REPORTING VIEW
-- ============================================================

CREATE OR REPLACE VIEW library_statistics AS
SELECT
    (SELECT COUNT(*) FROM books) AS total_books,

    (SELECT COALESCE(SUM(total_copies), 0)
     FROM books) AS total_physical_copies,

    (SELECT COALESCE(SUM(available_copies), 0)
     FROM books) AS available_copies,

    (SELECT COUNT(*) FROM members) AS total_members,

    (SELECT COUNT(*) FROM loans) AS total_loans,

    (SELECT COUNT(*)
     FROM loans
     WHERE status = 'ACTIVE') AS active_loans,

    (SELECT COUNT(*)
     FROM loans
     WHERE status = 'RETURNED') AS returned_loans;

-- ============================================================
-- 13. SAMPLE MEMBERS
-- ============================================================

INSERT INTO members (
    member_id,
    member_name,
    email,
    member_type,
    borrowing_limit,
    loan_period_days,
    fine_per_day
)
VALUES
(
    'M001',
    'Aarav',
    'aarav@example.com',
    'STUDENT',
    3,
    14,
    1.00
),
(
    'M002',
    'Dr. Sharma',
    'sharma@example.com',
    'FACULTY',
    10,
    30,
    0.50
),
(
    'M003',
    'Priya',
    'priya@example.com',
    'STUDENT',
    3,
    14,
    1.00
);

-- ============================================================
-- 14. SAMPLE BOOKS
-- ============================================================

INSERT INTO books (
    book_id,
    title,
    author,
    category,
    total_copies,
    available_copies
)
VALUES
(
    'B001',
    'Python Programming',
    'Mark Lutz',
    'PROGRAMMING',
    5,
    5
),
(
    'B002',
    'Quantum Mechanics',
    'David Griffiths',
    'SCIENCE',
    3,
    3
),
(
    'B003',
    'Business Strategy',
    'Michael Porter',
    'BUSINESS',
    2,
    2
);

-- ============================================================
-- 15. VALID BORROWING WORKFLOW
-- ============================================================

CALL borrow_book(
    'M001',
    'B001',
    DATE '2026-11-30'
);

CALL borrow_book(
    'M002',
    'B002',
    DATE '2026-11-30'
);

-- ============================================================
-- 16. RETRIEVAL QUERIES
-- ============================================================

SELECT
    book_id,
    title,
    author,
    category,
    available_copies
FROM books
ORDER BY title;

SELECT
    member_id,
    member_name,
    member_type,
    borrowing_limit,
    loan_period_days,
    fine_per_day
FROM members
ORDER BY member_id;

SELECT
    loan_id,
    book_id,
    member_id,
    borrowed_on,
    due_on,
    status
FROM loans
ORDER BY loan_id;

-- ============================================================
-- 17. OBJECT-POLICY EVALUATION
-- ============================================================

SELECT
    member_id,
    member_name,
    member_type,
    calculate_member_fine(member_id, 5) AS five_day_fine
FROM members
ORDER BY member_id;

-- ============================================================
-- 18. VALIDATION AND AGGREGATION
-- ============================================================

SELECT
    member_id,
    member_name,
    borrowing_limit,
    COUNT(l.loan_id) FILTER (
        WHERE l.status = 'ACTIVE'
    ) AS active_loans,
    borrowing_limit - COUNT(l.loan_id) FILTER (
        WHERE l.status = 'ACTIVE'
    ) AS remaining_capacity
FROM members m
LEFT JOIN loans l
    ON l.member_id = m.member_id
GROUP BY
    member_id,
    member_name,
    borrowing_limit
ORDER BY member_id;

-- Category-level inventory.
SELECT
    category,
    COUNT(*) AS distinct_titles,
    SUM(total_copies) AS total_copies,
    SUM(available_copies) AS available_copies
FROM books
GROUP BY category
ORDER BY category;

-- ============================================================
-- 19. CTE: BORROWING ELIGIBILITY
-- ============================================================

WITH active_counts AS (
    SELECT
        member_id,
        COUNT(*) AS active_loans
    FROM loans
    WHERE status = 'ACTIVE'
    GROUP BY member_id
),
eligibility AS (
    SELECT
        m.member_id,
        m.member_name,
        m.borrowing_limit,
        COALESCE(a.active_loans, 0) AS active_loans,
        COALESCE(a.active_loans, 0) < m.borrowing_limit
            AS is_eligible
    FROM members m
    LEFT JOIN active_counts a
        ON a.member_id = m.member_id
)
SELECT *
FROM eligibility
ORDER BY member_id;

-- ============================================================
-- 20. TRANSACTION: RETURN AND FINE EVALUATION
-- ============================================================

DO $$
DECLARE
    v_loan_id BIGINT;
    v_member_id VARCHAR(30);
    v_due_date DATE;
    v_fine NUMERIC(10, 2);
    v_return_date DATE;
BEGIN
    SELECT loan_id, member_id, due_on
    INTO v_loan_id, v_member_id, v_due_date
    FROM loans
    WHERE status = 'ACTIVE'
      AND member_id = 'M001'
    ORDER BY loan_id
    LIMIT 1;

    IF FOUND THEN
        v_return_date := v_due_date + 5;

        v_fine := calculate_member_fine(
            v_member_id,
            v_return_date - v_due_date
        );

        CALL return_book(
            v_loan_id,
            v_return_date
        );

        RAISE NOTICE 'Calculated fine: %', v_fine;
    END IF;
END;
$$;

-- ============================================================
-- 21. FAILURE CASES
-- These statements are intentionally commented out.
-- Execute separately inside a transaction to test rejection.
-- ============================================================

-- Duplicate member:
-- INSERT INTO members VALUES (...);

-- Negative inventory:
-- UPDATE books SET available_copies = -1 WHERE book_id = 'B001';

-- Invalid borrowing policy:
-- INSERT INTO members VALUES (
--     'M004', 'Test', 'test@example.com',
--     'STUDENT', 10, 14, 1.00
-- );

-- Borrow unavailable book:
-- CALL borrow_book('M001', 'UNKNOWN', CURRENT_DATE);

-- Return an already returned loan:
-- CALL return_book(1, CURRENT_DATE);

-- ============================================================
-- 22. FINAL REPORTING
-- ============================================================

SELECT * FROM library_statistics;

SELECT
    member_type,
    COUNT(*) AS member_count,
    AVG(borrowing_limit) AS average_borrowing_limit,
    AVG(fine_per_day) AS average_daily_fine
FROM members
GROUP BY member_type
ORDER BY member_type;

SELECT
    loan_id,
    member_name,
    title,
    status,
    borrowed_on,
    due_on,
    returned_on
FROM loans l
JOIN members m USING (member_id)
JOIN books b USING (book_id)
ORDER BY loan_id;

SELECT
    notification_id,
    loan_id,
    event_type,
    message,
    created_at
FROM loan_notifications
ORDER BY notification_id;

COMMIT;
