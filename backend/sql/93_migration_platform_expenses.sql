-- ============================================================
-- Anydrop — Migration 93: Platform Expenses Module
--
-- Pending-features item #9 (PENDING_FEATURES_PRIORITY_2026-09-12.md) /
-- docs/accounte.md item 11 ("record the platform's own operating
-- expenses — server costs, marketing, salaries, whatever"). Every
-- other side of the ledger (restaurant dues via settlements,
-- rider payouts via rider-payouts/rider-settlements, platform revenue
-- via platform_ledger's 'platform_revenue' entries) is already
-- tracked; this is the one missing side — money the platform itself
-- spends, not money it moves between restaurants/riders/customers.
--
-- Deliberately its OWN table, not a new platform_ledger entry_type.
-- platform_ledger (migration 38) is specifically the UPI merchant
-- account's cash-flow trail — every existing entry_type there
-- corresponds to money actually moving through that account
-- (customer payment in, restaurant settlement in/out, refund out,
-- platform_revenue as a derived commission figure). An operating
-- expense (e.g. a server bill paid by card, salaries paid by bank
-- transfer from a DIFFERENT account) usually never touches that
-- specific merchant account at all, and needs its own fields
-- (category, vendor, receipt) that don't fit platform_ledger's
-- narrower shape — same reasoning refunds (migration 42b) and
-- wallet_withdrawals got their own tables instead of overloading
-- platform_ledger's 'manual_adjustment' catch-all.
--
-- Area-scoped from day one (item #8, migration 92's
-- admin_area_scopes/admin_allowed_area_ids()) since docs/
-- area_cash_management.md §12 "Area Filter Everywhere" explicitly
-- lists Expenses as one of the surfaces that should respect area
-- scope, and doc §30 "Area Admin Cash Management" describes
-- per-area expense tracking (an area's own cash closing). area_id is
-- NULLABLE — a platform-wide expense (e.g. head-office server bill)
-- isn't "for" any one area, same shape as restaurants.area_id being
-- nullable and admin_can_access_area() already treating NULL as
-- "denied for a scoped admin, visible to an unrestricted one".
--
-- Scope of this migration is deliberately just the recording/listing
-- half of docs/accounte.md's vision — no approval workflow (item 12,
-- "Advanced approval/security", explicitly the NEXT item after
-- Expenses in doc §84's priority list, not bundled in here) and no
-- area cash-closing reconciliation (area_cash_management.md §31,
-- future work, not this item's literal ask). created_by_admin_id +
-- an append-only table (no UPDATE/DELETE path in the admin UI, only
-- a 'reverse' pattern matching this codebase's "wrong entry -> add a
-- reversing row, never delete/overwrite" rule — recall.md rule 5)
-- covers everything actually asked for.
--
-- Same idempotent CREATE-IF-NOT-EXISTS / INSERT IGNORE pattern as
-- every other migration in this codebase — safe to run any number of
-- times, in any partial-prior-state.
-- ============================================================

CREATE TABLE IF NOT EXISTS expense_categories (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_expense_category_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT IGNORE INTO expense_categories (name) VALUES
    ('Server / Hosting'),
    ('Marketing'),
    ('Salaries'),
    ('Office / Rent'),
    ('Delivery Equipment'),
    ('Legal / Compliance'),
    ('Other');

CREATE TABLE IF NOT EXISTS platform_expenses (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    category_id BIGINT UNSIGNED NOT NULL,
    area_id BIGINT UNSIGNED NULL,          -- NULL = platform-wide, not tied to one area
    amount DECIMAL(12,2) NOT NULL,
    expense_date DATE NOT NULL,            -- when the expense was actually incurred/paid, not necessarily today
    vendor VARCHAR(150) NULL,
    payment_method ENUM('cash','bank_transfer','upi','card','other') NOT NULL DEFAULT 'other',
    reference VARCHAR(100) NULL,           -- invoice/UTR/cheque number, whatever proof-of-payment reference exists
    note VARCHAR(500) NULL,
    receipt_path VARCHAR(255) NULL,        -- optional uploaded receipt/invoice image or PDF, same upload dir pattern as settlement screenshots
    -- Append-only per recall.md rule 5 ("wrong entry -> reverse, never
    -- delete/overwrite") — a bad entry gets a reversing row referencing
    -- it via reversed_expense_id, never an UPDATE/DELETE. Not itself
    -- reversible a second time (no reversed_expense_id -> another
    -- reversed_expense_id chain needed — reversing a reversal would be
    -- functionally identical to just re-entering the original, so the
    -- admin UI only offers Reverse on non-reversal, non-already-reversed
    -- rows).
    reversed_expense_id BIGINT UNSIGNED NULL,
    created_by_admin_id BIGINT UNSIGNED NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_platform_expense_category FOREIGN KEY (category_id) REFERENCES expense_categories(id),
    CONSTRAINT fk_platform_expense_area FOREIGN KEY (area_id) REFERENCES service_areas(id),
    CONSTRAINT fk_platform_expense_reversed FOREIGN KEY (reversed_expense_id) REFERENCES platform_expenses(id),
    CONSTRAINT fk_platform_expense_admin FOREIGN KEY (created_by_admin_id) REFERENCES admins(id),
    INDEX idx_platform_expense_date (expense_date),
    INDEX idx_platform_expense_area (area_id),
    INDEX idx_platform_expense_category (category_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- RBAC: new permission pair (same view/manage split as refunds_view/refunds_manage in migration 42b) ----------
-- Separate from `payouts_view`/`payouts_manage` — an operating expense
-- is money leaving the platform for its own overhead, a distinct blast
-- radius from a restaurant/rider payout, so a narrower role could
-- plausibly get one without the other, same reasoning migration 42b's
-- header comment gives for refunds_view/refunds_manage.
INSERT IGNORE INTO admin_permissions (`key`, module, action) VALUES
    ('expenses_view', 'expenses', 'view'),
    ('expenses_manage', 'expenses', 'manage');

-- Grant both to every role that already holds `payouts_manage` (i.e.
-- today, just Super Admin) — same "don't silently reduce anyone's
-- access" principle every prior migration in this codebase follows.
INSERT IGNORE INTO admin_role_permissions (role_id, permission_id)
SELECT rp.role_id, np.id
FROM admin_role_permissions rp
JOIN admin_permissions existing ON existing.id = rp.permission_id AND existing.`key` = 'payouts_manage'
JOIN admin_permissions np ON np.`key` IN ('expenses_view', 'expenses_manage');

-- Confirm final state — uses SHOW, not information_schema (this
-- environment's DB user can't read information_schema).
SHOW TABLES LIKE 'platform_expenses';
SHOW TABLES LIKE 'expense_categories';
SELECT COUNT(*) AS expense_category_seed_count FROM expense_categories;
SELECT COUNT(*) AS expenses_permission_grants
FROM admin_role_permissions rp
JOIN admin_permissions p ON p.id = rp.permission_id
WHERE p.`key` IN ('expenses_view', 'expenses_manage');
