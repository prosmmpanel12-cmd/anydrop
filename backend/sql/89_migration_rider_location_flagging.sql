-- Migration 89 — rider_locations fraud-flag columns + tunable thresholds
-- PENDING_FEATURES_PRIORITY_2026-09-12.md item #4 (impossible-speed /
-- large-jump detection) and item #2's "New finding, 2026-09-13".
--
-- Why this file exists (2026-09-21 audit): item #4 was marked DONE on
-- 2026-09-12 and named "migration 89" as the schema half, and
-- crons/cleanup-rider-locations.php has been written against
-- `rider_locations.is_flagged` ever since — but no file numbered 89 was
-- ever in backend/sql/, `is_flagged` is not in 01_schema.sql or the live
-- dump, and api/v1/rider/location.php contained no detection code at all.
-- Net effect until now: that cron would fail with "Unknown column
-- 'is_flagged'" the first time it ran against a real DB, and the fraud
-- detection item #4 (and docs 135/150) describe did not exist in code.
-- This migration is the schema half; location.php now carries the
-- detection half (same change set).
--
-- What is stored: per-row, on the audit row location.php already writes
-- during an active delivery. `is_flagged` = 1 plus a short `flag_reason`
-- ('impossible_speed' or 'large_jump'). Flag-only — nothing is blocked,
-- rejected, or shown to the rider; the flag is evidence for an admin
-- reviewing rider-detail.php, and the cron keeps flagged rows 30 days
-- instead of 48 hours so that evidence survives long enough to be found.
--
-- Thresholds are app_settings, not constants (this codebase's rule for
-- business numbers). Setting either threshold to 0 disables that check.
--   rider_flag_max_speed_kmh        120   speed above this is impossible_speed
--   rider_flag_min_distance_km      0.25  speed check ignored below this
--                                          distance (GPS jitter guard —
--                                          50 m of drift in 1 s reads as
--                                          180 km/h otherwise)
--   rider_flag_max_jump_km          8     straight-line distance from the
--                                          previous ping above this is
--                                          large_jump, whatever the speed
--   rider_flag_baseline_max_age_sec 300   the previous ping is only a valid
--                                          baseline if it is at most this
--                                          old — a rider whose app was shut
--                                          for an hour and reopens across
--                                          town has not "teleported"
--
-- Idempotent conditional-ALTER pattern, same as migrations 48/49/95.

SET @c1 := (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'rider_locations' AND COLUMN_NAME = 'is_flagged');
SET @sql1 := IF(@c1 = 0, 'ALTER TABLE rider_locations ADD COLUMN is_flagged TINYINT(1) NOT NULL DEFAULT 0 AFTER speed_kmh', 'SELECT 1');
PREPARE stmt1 FROM @sql1; EXECUTE stmt1; DEALLOCATE PREPARE stmt1;

SET @c2 := (SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'rider_locations' AND COLUMN_NAME = 'flag_reason');
SET @sql2 := IF(@c2 = 0, 'ALTER TABLE rider_locations ADD COLUMN flag_reason VARCHAR(32) NULL DEFAULT NULL AFTER is_flagged', 'SELECT 1');
PREPARE stmt2 FROM @sql2; EXECUTE stmt2; DEALLOCATE PREPARE stmt2;

-- The cleanup cron deletes by (is_flagged, recorded_at) with no rider_id,
-- which idx_riderloc_rider_time (rider_id, recorded_at) cannot serve.
SET @c3 := (SELECT COUNT(*) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'rider_locations' AND INDEX_NAME = 'idx_riderloc_flag_time');
SET @sql3 := IF(@c3 = 0, 'ALTER TABLE rider_locations ADD KEY idx_riderloc_flag_time (is_flagged, recorded_at)', 'SELECT 1');
PREPARE stmt3 FROM @sql3; EXECUTE stmt3; DEALLOCATE PREPARE stmt3;

INSERT INTO app_settings (`key`, `value`, description) VALUES
    ('rider_flag_max_speed_kmh', '120', 'A rider location ping implying a speed above this (km/h) versus their previous ping is flagged impossible_speed on rider_locations. 0 disables the check. Flag-only, never blocks the ping. Migration 89.'),
    ('rider_flag_min_distance_km', '0.25', 'The impossible_speed check is skipped when the distance from the previous ping is below this (km) — guards against GPS jitter over a very short gap reading as a huge speed. Migration 89.'),
    ('rider_flag_max_jump_km', '8', 'A rider location ping more than this many km in a straight line from their previous ping is flagged large_jump, regardless of elapsed time. 0 disables the check. Migration 89.'),
    ('rider_flag_baseline_max_age_sec', '300', 'The previous ping only counts as a baseline for the two fraud checks if it is at most this many seconds old; an older one (rider was offline) is ignored so a normal reconnect is never flagged. Migration 89.')
ON DUPLICATE KEY UPDATE `key` = `key`;
