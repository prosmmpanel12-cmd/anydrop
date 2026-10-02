-- Migration 97 — Restaurant Self-Service Payout Requests
-- (PENDING_FEATURES_PRIORITY_2026-09-12.md item #26). App-owner decision
-- (2026-09-22, confirmed explicitly): FREEZE model — the amount is fixed
-- at request time to a snapshot of current_due, exactly like the rider
-- flow's up-front balance hold. If current_due moves between request and
-- approval (new orders settle, refunds land), this request's amount does
-- not change; the difference shows up in the restaurant's current_due
-- for their NEXT request.
--
-- Restaurants have no dedicated "earnings_balance" column the way riders
-- do (migration 74's header) — current_due is a running ledger figure
-- shared with every order/refund/settlement that touches it, so this
-- table does NOT debit current_due at request time the way
-- request_rider_payout() debits earnings_balance immediately. Instead:
--   - request time: amount = current_due snapshot (read-only, no write)
--   - approve time: no ledger write either — approval is not money
--     movement, same reasoning approve_rider_payout_request() uses
--   - complete time: the EXISTING record_settlement() (lib/ledger.php,
--     direction='admin_to_restaurant') is called with this request's
--     frozen amount — this is the same "Pay Now" write path
--     admin/settlements.php already uses and already is thoroughly
--     tested, not a new ledger writer. This table's own status just
--     tracks the request lifecycle around that call, same as
--     rider_payout_requests wraps rider earnings writes around ITS
--     lifecycle.
-- Net effect: current_due only ever moves at the SAME step it always
-- did (a completed settlement) — this table adds a request/approval
-- workflow in front of that step, it does not change what actually
-- moves current_due.
--
-- Restaurants already have verified bank details on file
-- (restaurant_bank_details, migration 38/59) — no new bank-detail flow,
-- account_holder_name/bank_name/account_number/ifsc_code/upi_id are
-- copied from there into the request as an immutable snapshot (same
-- reasoning rider_payout_requests copies rider_bank_details: a payout
-- reference should record what was actually paid to, even if the
-- restaurant edits its saved bank details later).

CREATE TABLE IF NOT EXISTS restaurant_payout_requests (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    restaurant_id BIGINT UNSIGNED NOT NULL,
    -- Frozen at request time — see header. Always positive (a request
    -- only makes sense when current_due is negative, i.e. admin owes
    -- the restaurant; the stored amount is the positive ₹ figure to pay,
    -- matching how record_settlement()'s own $amount parameter works).
    amount DECIMAL(10,2) NOT NULL,
    -- Snapshot of restaurants.current_due at the moment of request —
    -- kept for audit/debugging even though `amount` alone is what
    -- drives payment (current_due is negative; amount = -current_due
    -- capped by min-request-amount validation in lib/restaurant_payout.php).
    current_due_snapshot DECIMAL(10,2) NOT NULL,
    account_holder_name VARCHAR(100) NOT NULL,
    bank_name VARCHAR(100) NULL,
    account_number VARCHAR(30) NULL,
    ifsc_code VARCHAR(15) NULL,
    upi_id VARCHAR(100) NULL,
    -- Same 4-state lifecycle as rider_payout_requests, no 'processing'
    -- step — restaurant settlements have never had one (settlements.php's
    -- record_settlement() is a single-step "paid" action, not a 3-step
    -- approve/process/complete like riders' bank-transfer flow), so
    -- adding one here would be inventing a step this codebase's own
    -- restaurant-payout precedent doesn't have.
    status ENUM('requested','approved','completed','rejected') NOT NULL DEFAULT 'requested',
    -- Set by complete_restaurant_payout_request() — the restaurant_payments.id
    -- row record_settlement() created for this request, so a completed
    -- request can be traced straight to its settlement/ledger entry.
    settlement_payment_id BIGINT UNSIGNED NULL,
    reject_reason VARCHAR(255) NULL,
    requested_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    approved_at TIMESTAMP NULL,
    completed_at TIMESTAMP NULL,
    rejected_at TIMESTAMP NULL,
    admin_id BIGINT UNSIGNED NULL,
    CONSTRAINT fk_restpayout_restaurant FOREIGN KEY (restaurant_id) REFERENCES restaurants(id),
    CONSTRAINT fk_restpayout_settlement FOREIGN KEY (settlement_payment_id) REFERENCES restaurant_payments(id),
    CONSTRAINT fk_restpayout_admin FOREIGN KEY (admin_id) REFERENCES admins(id),
    INDEX idx_restpayout_restaurant (restaurant_id, requested_at),
    -- The admin queue's default view (requested/approved) needs this,
    -- same shape as rider_payout_requests' own admin-queue index.
    INDEX idx_restpayout_status (status, requested_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- A restaurant can only ever have ONE open (requested/approved) request
-- at a time — otherwise two simultaneous requests could both snapshot
-- the same current_due and both eventually get paid, double-paying the
-- restaurant. Enforced in lib/restaurant_payout.php's
-- request_restaurant_payout() at write time (a partial unique index
-- would be cleaner but this MySQL version's InnoDB doesn't support
-- filtered/partial unique indexes the way some other engines do — the
-- application-level check plus a row lock on the restaurant during the
-- request, same as request_rider_payout()'s FOR UPDATE pattern, is the
-- correct equivalent here).

INSERT INTO app_settings (`key`, `value`, description) VALUES
    ('restaurant_payout_min_amount', '500', 'Minimum ₹ a restaurant can request in a single self-service payout request. Migration 97.')
ON DUPLICATE KEY UPDATE `key` = `key`;

-- New admin permissions, separate from rider_payouts_view/manage
-- (migration 74) and from the existing payouts_view/manage that
-- admin/settlements.php uses for ADMIN-initiated Pay Now — this is a
-- third, restaurant-initiated flow and gets its own key pair so an
-- admin role can be scoped to exactly one of the three independently.
INSERT IGNORE INTO admin_permissions (`key`, module, action) VALUES
    ('restaurant_payouts_view', 'restaurant_payouts', 'view'),
    ('restaurant_payouts_manage', 'restaurant_payouts', 'manage');

-- Every existing admin who already has payouts_manage (i.e. already
-- manages restaurant settlements) gets this pair too by default — this
-- is the same population that already had authority over restaurant
-- money in the pre-existing Pay Now flow, so the new request-based flow
-- extends their existing scope rather than requiring every one of them
-- to be re-granted by hand. Roles that only had payouts_view (read-only)
-- get restaurant_payouts_view only, same split.
INSERT IGNORE INTO admin_role_permissions (role_id, permission_id)
SELECT DISTINCT arp.role_id, np.id
FROM admin_role_permissions arp
JOIN admin_permissions op ON op.id = arp.permission_id AND op.`key` = 'payouts_manage'
JOIN admin_permissions np ON np.`key` IN ('restaurant_payouts_view', 'restaurant_payouts_manage');

INSERT IGNORE INTO admin_role_permissions (role_id, permission_id)
SELECT DISTINCT arp.role_id, np.id
FROM admin_role_permissions arp
JOIN admin_permissions op ON op.id = arp.permission_id AND op.`key` = 'payouts_view'
JOIN admin_permissions np ON np.`key` = 'restaurant_payouts_view';
