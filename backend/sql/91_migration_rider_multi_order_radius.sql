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
