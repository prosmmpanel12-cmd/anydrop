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
