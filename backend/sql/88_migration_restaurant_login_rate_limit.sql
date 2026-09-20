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
