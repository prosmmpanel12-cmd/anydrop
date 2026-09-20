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
