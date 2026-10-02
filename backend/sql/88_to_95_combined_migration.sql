-- ============================================================
-- Anydrop — Combined Migration: 88 to 95
-- Generated 2026-09-20 — runs migrations 88,90,91,92,93,94,95 in order.
-- (89 was never a SQL migration number — only a handover doc — skipped intentionally)
-- Safe to run on top of anydrop.sql as-is (idempotent patterns preserved).
-- ============================================================


-- ============================================================
-- FILE: 88_migration_restaurant_login_rate_limit.sql
-- ============================================================
-- ============================================================
-- Anydrop — Migration 88: Restaurant + Restaurant-Staff Login
-- Rate Limiting
--
-- Security-hardening item #3 (docs/security.md, "General server-side
-- rate limiting"). Grepped `backend/api/v1/auth/restaurant-login.php`
-- and `restaurant-staff-login.php` before writing this: both are
-- plain password_verify() checks with ZERO brute-force protection —
-- no attempt counter, no lockout, no IP throttling. Admin login had
-- this exact gap until migration 51 fixed it; these two endpoints
-- were missed at the time (restaurant/staff login didn't exist yet —
-- restaurant_staff itself only landed in migration 63, after 51).
--
-- Same two-layer design as migration 51, generalized to cover BOTH
-- endpoints from one shared IP-throttle table (rather than a second
-- copy-pasted admin_login_attempts-style table per actor type):
--   1. Per-account lockout — restaurants.failed_login_attempts /
--      locked_until, and the same two columns on restaurant_staff.
--      Independent per table since they're independent accounts with
--      independent credentials.
--   2. Per-IP throttling — one new `login_attempts` table with an
--      `actor_type` column ('restaurant' | 'restaurant_staff') so a
--      single spraying IP is throttled across BOTH login endpoints
--      together, not with two separate budgets an attacker could
--      split traffic across to double their effective attempt rate.
--
-- Deliberately NOT reusing `admin_login_attempts` itself — that table
-- has no actor_type column (admin is its only login surface) and
-- adding one there would be a schema change to a table three other
-- migrations already touch; a new table is the lower-risk move.
--
-- Same idempotent CONTINUE-HANDLER pattern as migrations 29/51 (this
-- environment's DB user can't read information_schema). Safe to run
-- any number of times, in any partial-prior state.
-- ============================================================

-- ---------- 1. Per-account lockout columns ----------

DELIMITER $$

DROP PROCEDURE IF EXISTS anydrop_migration_88_restaurants_failed_attempts $$
CREATE PROCEDURE anydrop_migration_88_restaurants_failed_attempts()
BEGIN
    DECLARE CONTINUE HANDLER FOR 1060 BEGIN END; -- ER_DUP_FIELDNAME
    ALTER TABLE restaurants ADD COLUMN failed_login_attempts SMALLINT UNSIGNED NOT NULL DEFAULT 0 AFTER password_hash;
END $$

DROP PROCEDURE IF EXISTS anydrop_migration_88_restaurants_locked_until $$
CREATE PROCEDURE anydrop_migration_88_restaurants_locked_until()
BEGIN
    DECLARE CONTINUE HANDLER FOR 1060 BEGIN END;
    ALTER TABLE restaurants ADD COLUMN locked_until TIMESTAMP NULL AFTER failed_login_attempts;
END $$

DROP PROCEDURE IF EXISTS anydrop_migration_88_staff_failed_attempts $$
CREATE PROCEDURE anydrop_migration_88_staff_failed_attempts()
BEGIN
    DECLARE CONTINUE HANDLER FOR 1060 BEGIN END;
    ALTER TABLE restaurant_staff ADD COLUMN failed_login_attempts SMALLINT UNSIGNED NOT NULL DEFAULT 0 AFTER password_hash;
END $$

DROP PROCEDURE IF EXISTS anydrop_migration_88_staff_locked_until $$
CREATE PROCEDURE anydrop_migration_88_staff_locked_until()
BEGIN
    DECLARE CONTINUE HANDLER FOR 1060 BEGIN END;
    ALTER TABLE restaurant_staff ADD COLUMN locked_until TIMESTAMP NULL AFTER failed_login_attempts;
END $$

DELIMITER ;

CALL anydrop_migration_88_restaurants_failed_attempts();
CALL anydrop_migration_88_restaurants_locked_until();
CALL anydrop_migration_88_staff_failed_attempts();
CALL anydrop_migration_88_staff_locked_until();

DROP PROCEDURE IF EXISTS anydrop_migration_88_restaurants_failed_attempts;
DROP PROCEDURE IF EXISTS anydrop_migration_88_restaurants_locked_until;
DROP PROCEDURE IF EXISTS anydrop_migration_88_staff_failed_attempts;
DROP PROCEDURE IF EXISTS anydrop_migration_88_staff_locked_until;

-- ---------- 2. Shared per-IP attempt log ----------
-- One row per attempt (success or failure), same convention as
-- admin_login_attempts — only failures count toward the throttle
-- threshold (enforced in application code, not here); success rows
-- are kept only so a correct login from a busy/shared IP still shows
-- up in the same trail for debugging.

CREATE TABLE IF NOT EXISTS login_attempts (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    actor_type ENUM('restaurant','restaurant_staff') NOT NULL,
    ip_address VARCHAR(45) NOT NULL,
    identifier VARCHAR(150) NOT NULL, -- email (restaurant) or username (restaurant_staff)
    was_successful TINYINT(1) NOT NULL DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_login_attempts_ip_time (ip_address, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Confirm final state — uses SHOW, not information_schema (this
-- environment's DB user can't read information_schema).
SHOW COLUMNS FROM restaurants;
SHOW COLUMNS FROM restaurant_staff;
SHOW COLUMNS FROM login_attempts;


-- ============================================================
-- FILE: 90_migration_public_rate_limit_buckets.sql
-- ============================================================
-- ============================================================
-- Anydrop — Migration 90: Public browse-endpoint rate limiting
-- (security-audit item #3 remainder, "General rate limiting on public
-- browse endpoints (search, restaurant listings)" — lower severity,
-- mostly scraping/DoS, but self-contained: no protocol decision needed
-- unlike HMAC signing or cert pinning).
--
-- WHY A NEW TABLE INSTEAD OF REUSING signup_attempts' PATTERN:
-- lib/rate_limit.php's signup limiter logs one row per attempt and
-- counts them with COUNT(*) over a rolling window — fine at
-- auth-endpoint volume (a real user signs up once), but wrong for
-- search/restaurants-list: a single legitimate session can fire dozens
-- of these calls, and a scraper flooding the endpoint would flood this
-- table right along with it, working against the very thing it exists
-- to cheaply reject.
--
-- Instead: ONE bucket row per (ip_address, endpoint, window_start),
-- incremented via INSERT ... ON DUPLICATE KEY UPDATE. Table size is
-- bounded by (unique IPs) x (endpoints) x (live windows), not by
-- request volume — a flood against one IP/endpoint/window still costs
-- a single indexed UPSERT per request, not a growing row count. Fixed
-- (not sliding) windows are a deliberate V1 simplification — same
-- "simple over sophisticated, no Redis/sliding window in this stack"
-- choice this codebase already makes everywhere else it rate-limits
-- (signup, admin login). A burst that straddles a window boundary can
-- momentarily allow closer to 2x the configured limit; acceptable for
-- an anti-scraping/DoS backstop, not a precise SLA.
--
-- Cleanup: backend/crons/cleanup-rate-limit-buckets.php (added this
-- session) deletes windows older than a day, same style as
-- cleanup-rider-locations.php.
-- ============================================================

CREATE TABLE IF NOT EXISTS public_rate_limit_buckets (
    ip_address VARCHAR(45) NOT NULL,
    endpoint VARCHAR(60) NOT NULL,
    window_start DATETIME NOT NULL,
    request_count INT UNSIGNED NOT NULL DEFAULT 1,
    PRIMARY KEY (ip_address, endpoint, window_start)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO app_settings (`key`, `value`, description) VALUES
('public_rate_limit_max_requests', '60', 'Rate limit for public browse endpoints (search, restaurant listings): max requests per IP per endpoint within one window (see public_rate_limit_window_seconds). 0 or negative disables this check entirely.'),
('public_rate_limit_window_seconds', '60', 'Fixed window size (seconds) for the public browse-endpoint rate limit above.')
ON DUPLICATE KEY UPDATE `key` = `key`;


-- ============================================================
-- FILE: 91_migration_rider_multi_order_radius.sql
-- ============================================================
-- ============================================================
-- Anydrop — Migration 91: Rider Multi-Order Assignment Radius +
-- Active-Order Cap (PENDING_FEATURES_PRIORITY_2026-09-12.md item #7b)
--
-- Today `lib/dispatch.php`'s find_eligible_riders() excludes a rider
-- from ANY new offer the moment they have one active order
-- (rider_assigned/picked_up/out_for_delivery) — zero exceptions,
-- regardless of distance. App-owner ask (2026-09-12): a rider already
-- on an active order should still be eligible for a SECOND order if
-- every one of their current active orders' restaurants is within a
-- configurable radius of the new order's restaurant.
--
-- Same "one row per service_areas node, no row = platform default"
-- shape as area_rider_cod_limits (migration 81) — deliberately reused
-- rather than invented fresh, per the app owner's own 2026-09-13
-- decision to follow that exact pattern for this setting's scope.
-- An area with no row here falls back to the platform-wide
-- `rider_multi_order_radius_meters` setting seeded below.
--
-- `rider_max_active_orders` is a flat platform-wide setting, not an
-- area override — the app owner's 2026-09-13 decision was a single
-- hard cap (3) for the whole platform, not an area-configurable one.
-- Kept as an app_settings row rather than hardcoded so it stays
-- admin-adjustable later without a code change, same reasoning
-- migration 72's header gives for rider_dispatch_radius_km etc.
--
-- Enforcement: backend/lib/rider_multi_order_limit.php (new, this
-- session) + backend/lib/dispatch.php (updated, this session).
-- Admin UI: backend/admin/rider-multi-order-radius.php (new, this
-- session) manages the override table; the platform defaults for both
-- settings are edited on the existing rider settings admin page.
--
-- Same idempotent CREATE-IF-NOT-EXISTS pattern as migration 81/35/30.
-- ============================================================

CREATE TABLE IF NOT EXISTS area_rider_multi_order_radius (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    area_id BIGINT UNSIGNED NOT NULL UNIQUE,   -- one override row per service_areas node
    radius_meters INT UNSIGNED NOT NULL,       -- max distance between a rider's active-order restaurant(s) and a new order's restaurant, for a rider whose service_area_id resolves into this node's chain
    is_active TINYINT(1) NOT NULL DEFAULT 1,   -- disable the override without deleting it (falls back to platform default)
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_area_rider_multi_order_radius_area FOREIGN KEY (area_id) REFERENCES service_areas(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO app_settings (`key`, `value`, description) VALUES
    ('rider_multi_order_radius_meters', '500', 'Platform-default max distance (meters) between a rider''s existing active-order restaurant(s) and a new order''s restaurant for that rider to be eligible for a second/third concurrent order. An area may override this via area_rider_multi_order_radius (migration 91); falls back to this value if the rider''s service area has no override. App-owner decision, 2026-09-13.'),
    ('rider_max_active_orders', '3', 'Hard cap on how many orders (rider_assigned/picked_up/out_for_delivery) a rider may carry at once, regardless of how close the restaurants are. Flat platform-wide value, not area-configurable — app-owner decision, 2026-09-13.')
ON DUPLICATE KEY UPDATE `key` = `key`;


-- ============================================================
-- FILE: 92_migration_admin_area_scopes.sql
-- ============================================================
-- ============================================================
-- Anydrop — Migration 92: Area-Scoped Admin/Staff RBAC for Finance
--
-- Pending-features item #8 (PENDING_FEATURES_PRIORITY_2026-09-12.md).
-- docs/area_cash_management.md §16-17's ask: an admin can be restricted
-- to seeing/settling only restaurants and riders in specific
-- service_areas — "Osian Admin can access Osian, cannot access
-- Jodhpur" — on top of the existing action-permission grid (migration
-- 29's admin_roles/admin_permissions), which today has no concept of
-- WHICH rows a permission applies to, only WHICH actions.
--
-- Deliberately scoped to the finance surfaces named in item #8's own
-- one-line description ("an area manager can only settle restaurants/
-- riders in their own assigned area") — settlements.php and
-- rider-settlements.php this session — not the full 63-section
-- area_cash_management.md vision (expenses, drill-down reports, cash
-- handover reconciliation, temporary/expiring access, etc. are
-- separate pending items or future work, not re-scoped in here).
--
-- Design: admin_area_scopes is a plain (admin_id, area_id) join table,
-- same "one row per grant" shape as admin_role_permissions. An admin
-- with ZERO rows here is UNRESTRICTED (today's behavior — every
-- existing admin keeps full access, nothing is silently narrowed by
-- running this migration, same "don't reduce anyone's access" rule
-- migration 29 itself followed). An admin with >=1 row is restricted to
-- those service_areas node(s) AND every descendant under them (a scope
-- row on a District covers every City/Village and Area beneath it) —
-- resolution lives in backend/lib/admin_area_scope.php, not here.
--
-- One admin can hold multiple area rows (doc §44 "Multi-Area Access") —
-- no UNIQUE(admin_id) constraint, only UNIQUE(admin_id, area_id) so the
-- same grant can't be double-inserted by an impatient double-click.
--
-- Same idempotent CREATE-IF-NOT-EXISTS / INSERT IGNORE pattern as every
-- other migration in this codebase (this environment's DB user can't
-- read information_schema) — safe to run any number of times, in any
-- partial-prior-state.
-- ============================================================

CREATE TABLE IF NOT EXISTS admin_area_scopes (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    admin_id BIGINT UNSIGNED NOT NULL,
    area_id BIGINT UNSIGNED NOT NULL,      -- service_areas node; scope covers this node + all descendants
    created_by_admin_id BIGINT UNSIGNED NULL,  -- who granted it (Super Admin), NULL only for a pre-existing row with no known grantor
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_admin_area_scope (admin_id, area_id),
    CONSTRAINT fk_admin_area_scopes_admin FOREIGN KEY (admin_id) REFERENCES admins(id) ON DELETE CASCADE,
    CONSTRAINT fk_admin_area_scopes_area FOREIGN KEY (area_id) REFERENCES service_areas(id) ON DELETE CASCADE,
    CONSTRAINT fk_admin_area_scopes_grantor FOREIGN KEY (created_by_admin_id) REFERENCES admins(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- New permission: manage area-scope grants ----------
-- Separate from `roles_manage` (which controls the permission grid
-- itself) — a role could plausibly manage WHO is scoped to WHICH area
-- without also being allowed to redefine what actions a role can take,
-- same "view vs manage vs a narrower specific action" split migration
-- 29 already uses throughout. Super Admin gets it automatically below,
-- same as every other permission a new migration adds.

INSERT IGNORE INTO admin_permissions (`key`, module, action) VALUES
    ('admin_area_scope_manage', 'admin_area_scope', 'manage');

INSERT IGNORE INTO admin_role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM admin_roles r
JOIN admin_permissions p ON p.`key` = 'admin_area_scope_manage'
WHERE r.name = 'Super Admin';

-- Confirm final state — uses SHOW, not information_schema.
SHOW TABLES LIKE 'admin_area_scopes';
SELECT COUNT(*) AS admin_area_scope_manage_grants
FROM admin_role_permissions rp
JOIN admin_permissions p ON p.id = rp.permission_id
WHERE p.`key` = 'admin_area_scope_manage';


-- ============================================================
-- FILE: 93_migration_platform_expenses.sql
-- ============================================================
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


-- ============================================================
-- FILE: 94_migration_menu_item_unit_type.sql
-- ============================================================
-- Migration 94 — Menu item unit/quantity type
-- PENDING_FEATURES_PRIORITY_2026-09-12.md item #17. Confirmed via
-- 01_schema.sql before writing this: every menu item is implicitly
-- sold "per piece" today — no unit_type column, no quantity-multiplier
-- concept anywhere in the ordering path (price_cart(), cart models on
-- all 3 apps). A restaurant selling by weight (sweets by the kg, rice
-- by the plate) had no way to represent that.
--
-- App owner's call on the enum set (2026-09-15): "sab option like
-- zomato swiggy" — Swiggy/Zomato don't publish their internal enum
-- (checked; their restaurant-partner unit-of-measure config isn't a
-- public API contract, just a POS-side setting), so this uses the
-- standard set actually seen across Indian food-ordering/POS
-- listings for the same purpose: piece (default — preserves every
-- existing item's current implicit meaning), plate, bowl, dozen, gram,
-- kg, ml, litre.
--
-- unit_quantity is a plain VARCHAR label, not a NUMERIC amount deliberately
-- — checked cart pricing (lib/orders.php's price_cart()) first: price is,
-- and stays, a flat per-listing price regardless of unit (a "500g" listing
-- and a "1kg" listing of the same dish are just two differently-priced
-- items, same as variants already work) — this column is DISPLAY-ONLY,
-- never a multiplier price_cart() reads. A free-text label ("500", "1",
-- "2 pcs") next to unit_type's fixed word ("gram", "kg", "piece") is
-- returned as two separate fields (never pre-composed server-side) —
-- every item-card endpoint (restaurants/menu.php, home/popular-items.php,
-- home/category-items.php, search/search.php) returns both raw, and the
-- 3 client apps compose the display string themselves.
ALTER TABLE menu_items
    ADD COLUMN unit_type ENUM('piece', 'plate', 'bowl', 'dozen', 'gram', 'kg', 'ml', 'litre')
        NOT NULL DEFAULT 'piece' AFTER prep_time_minutes,
    ADD COLUMN unit_quantity VARCHAR(20) NULL AFTER unit_type;

-- order_items — same "freeze at order time" reasoning item_name_snapshot/
-- unit_price/commission_percent already use on this exact table: a later
-- edit to a menu item's unit must never silently change what a past
-- order's receipt/history shows it was ordered as.
ALTER TABLE order_items
    ADD COLUMN unit_type VARCHAR(20) NULL AFTER item_name_snapshot,
    ADD COLUMN unit_quantity VARCHAR(20) NULL AFTER unit_type;


-- ============================================================
-- FILE: 95_migration_restaurant_packing_charge_waiver.sql
-- ============================================================
-- Migration 95 — Restaurant-controlled packing-charge waiver
-- PENDING_FEATURES_PRIORITY_2026-09-12.md item #28. App owner ask,
-- 2026-09-19: make the "No packaging charges" restaurant tag
-- (restaurant_tags slug 'no_packaging_charges', migration 14) real
-- instead of the random demo assignment auto-update-bestseller-
-- discount.php's now-retired Step 5/1 used to give it.
--
-- Checked before writing this: `packing_charge` (on `orders`, 01_schema.sql)
-- is populated purely from `packing_charge_flat`, a single PLATFORM-WIDE
-- setting (lib/orders.php's price_cart(): `get_setting('packing_charge_flat',
-- 0)`) — there was no per-restaurant packing-charge concept anywhere in
-- this codebase before this migration. A per-restaurant "No packaging
-- charges" badge had nothing real to attach to: the fee (whatever it is)
-- applies identically to every restaurant on the platform, so the tag
-- could never have legitimately varied restaurant-to-restaurant without
-- a real per-restaurant control existing first.
--
-- App owner's decision (2026-09-19, offered as the "bigger fix" of two
-- options): give restaurants their own real control — whether THIS
-- restaurant passes the platform's packing charge on to its own
-- customers, or absorbs it itself. `waives_packing_charge = 1` means
-- this restaurant's customers are never charged packing_charge on their
-- bill for this restaurant's orders (price_cart() zeroes it for that
-- order, see lib/orders.php's matching change), regardless of what
-- `packing_charge_flat` is currently set to platform-wide. Defaults to
-- 0 (today's unchanged behavior — packing_charge_flat applies as-is)
-- for every existing restaurant, so no restaurant's checkout total
-- changes the moment this migration runs; a restaurant has to actively
-- opt in via profile-update.php for anything to change.
--
-- Does NOT touch platform commission/ledger accounting — "restaurant
-- absorbs it" here means the customer's bill doesn't carry the line
-- item, nothing here changes what the restaurant is paid or owed.
-- Whether a restaurant that waives this fee should be compensated
-- differently is a separate ledger/commission question this migration
-- deliberately does not answer — out of scope for "make the tag real".
--
-- Idempotent conditional-ALTER pattern, same as migrations 48/49/etc.
SET @c1 := (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'restaurants' AND COLUMN_NAME = 'waives_packing_charge');
SET @sql1 := IF(@c1 = 0, 'ALTER TABLE restaurants ADD COLUMN waives_packing_charge TINYINT(1) NOT NULL DEFAULT 0 AFTER min_order_amount', 'SELECT 1');
PREPARE stmt1 FROM @sql1;
EXECUTE stmt1;
DEALLOCATE PREPARE stmt1;

