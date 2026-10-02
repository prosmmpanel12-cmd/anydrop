-- Migration 96 — Manual Cashback Grants (PENDING_FEATURES_PRIORITY
-- item #23). App-owner decision (2026-09-21, confirmed explicitly, not
-- assumed): NO automatic % rule — an admin manually grants a specific
-- ₹ amount against a specific order (or as a standalone grant, e.g. an
-- offer/goodwill gesture not tied to any one order), and the amount is
-- credited to the customer's wallet a fixed delay after the grant is
-- made rather than immediately, so it lands only after the order's own
-- return/cancel window has closed. Admin picks the amount and the delay
-- per grant — this migration does not hardcode either.
--
-- This is a thin layer on top of the wallet system migration 43b
-- already built: crediting the actual money still goes through
-- lib/wallet.php's credit_wallet(..., 'cashback', ...), which already
-- exists, already notifies the customer, and already snapshots
-- balance_after on the wallet_transactions ledger. What was missing was
-- anywhere that DECIDES to grant cashback and anywhere that HOLDS a
-- grant until its release time — that's this table.
--
-- order_cashback_grants is deliberately its own table, not a new status
-- on wallet_transactions, because a grant needs to exist and be visible
-- to admins (in an editable/reversible 'pending' state) BEFORE any money
-- has moved — wallet_transactions is an append-only ledger of money that
-- has already moved (same reasoning refunds has its own `refunds` table
-- ahead of the wallet/ledger entry it eventually produces, migration 42).

CREATE TABLE IF NOT EXISTS order_cashback_grants (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    customer_id BIGINT UNSIGNED NOT NULL,
    -- Nullable — most grants will be tied to the order that prompted
    -- them, but "standalone" (e.g. a retention gesture with no specific
    -- order) is a real case an admin needs, not a modeling gap.
    order_id BIGINT UNSIGNED NULL,
    amount DECIMAL(10,2) NOT NULL,
    reason VARCHAR(255) NOT NULL,
    -- pending: created, money not moved yet, still editable via reverse+recreate.
    -- released: credit_wallet() has run — wallet_transactions.id in released_txn_id.
    -- reversed: admin cancelled it before release; no money ever moved.
    status ENUM('pending','released','reversed') NOT NULL DEFAULT 'pending',
    -- When this grant becomes eligible for release — set by the admin at
    -- grant time (e.g. "3 days from now"), not a fixed platform-wide
    -- constant, per the app-owner's own "admin decides" answer.
    release_at TIMESTAMP NOT NULL,
    released_txn_id BIGINT UNSIGNED NULL,
    granted_by_admin_id BIGINT UNSIGNED NOT NULL,
    reversed_by_admin_id BIGINT UNSIGNED NULL,
    reversed_reason VARCHAR(255) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    released_at TIMESTAMP NULL,
    reversed_at TIMESTAMP NULL,
    CONSTRAINT fk_cashbackgrant_customer FOREIGN KEY (customer_id) REFERENCES customers(id),
    CONSTRAINT fk_cashbackgrant_order FOREIGN KEY (order_id) REFERENCES orders(id),
    CONSTRAINT fk_cashbackgrant_txn FOREIGN KEY (released_txn_id) REFERENCES wallet_transactions(id),
    CONSTRAINT fk_cashbackgrant_granted_by FOREIGN KEY (granted_by_admin_id) REFERENCES admins(id),
    CONSTRAINT fk_cashbackgrant_reversed_by FOREIGN KEY (reversed_by_admin_id) REFERENCES admins(id),
    -- The release cron scans WHERE status = 'pending' AND release_at <= NOW() —
    -- this index serves that scan directly instead of a full table scan.
    INDEX idx_cashbackgrant_pending_release (status, release_at),
    INDEX idx_cashbackgrant_customer (customer_id, created_at),
    INDEX idx_cashbackgrant_order (order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- No new admin_permissions row — this reuses `wallets_manage`
-- (migration 43b), the same permission that already gates a manual
-- wallet balance adjustment. Granting cashback is exactly that kind of
-- action, just pre-scheduled instead of immediate; a separate
-- permission would only fragment the same blast radius across two keys
-- for no real access-control benefit.
