-- ============================================================
-- Anydrop — Migration 87: Split the shared `otp_length` setting into
-- two independent keys (2026-09-12).
--
-- ROOT CAUSE THIS FIXES:
-- Migration 85 seeded a single app_settings row, `otp_length` = 4,
-- with the description "Digit-length of generated OTPs" — but that
-- one key was being read by TWO genuinely different OTP flows with
-- two different required lengths:
--   - Pickup/delivery OTP (api/v1/orders/create.php) — 4 digits,
--     matches 01_schema.sql's original seed and comment ("Length of
--     delivery OTP").
--   - Login OTP (customer/rider/restaurant-request-otp.php) and the
--     Rider bank-details OTP (payout-bank-details-request-otp.php) —
--     6 digits, hardcoded into the Android UI: Restaurant and Rider
--     apps' OtpVerifyActivity uses six auto-advancing digit boxes
--     (otpDigit1..otpDigit6) that block submission below 6 characters,
--     and the Rider bank-details OTP dialog's `inputBankOtp` field has
--     `maxLength="6"`.
-- Because get_setting() resolves one row per key, if migration 85 had
-- ever been run against a live DB, every login/bank-OTP endpoint would
-- have silently started sending 4-digit codes into 6-box UIs —
-- breaking login and bank-details verification outright. This was
-- caught before that migration ran anywhere live.
--
-- THE FIX: give login/bank OTPs their own key, `login_otp_length`,
-- seeded here at 6 (the value every Android screen that consumes it
-- is actually built for). `otp_length` keeps its original, single
-- meaning — pickup/delivery OTP — unchanged at 4.
--
-- SAFE / NON-DESTRUCTIVE: same `ON DUPLICATE KEY UPDATE key = key`
-- no-op pattern as migrations 72 and 85 — never overwrites a value an
-- admin already set, only fills a genuinely missing key. The
-- `otp_length` description UPDATE only corrects wording (the "flagged
-- for the app owner to confirm" note is now resolved), it does not
-- touch the seeded value.
-- ============================================================

INSERT INTO app_settings (`key`, `value`, description) VALUES
('login_otp_length', '6', 'Digit-length of login OTPs (customer/restaurant/rider email login) and the Rider app''s bank-details-change OTP. Kept separate from `otp_length` (pickup/delivery OTP, 4 digits) as of migration 87 — the two were previously sharing one key, which would have broken the Restaurant/Rider apps'' hardcoded 6-digit OTP entry screens had migration 85 ever run live.')
ON DUPLICATE KEY UPDATE `key` = `key`;

UPDATE app_settings
SET description = 'Digit-length of the pickup/delivery OTP shown to the customer and entered by the rider at handoff (api/v1/orders/create.php). Login OTPs now use their own separate `login_otp_length` key (migration 87) — this key''s earlier "4 vs 6, flagged for app owner" note is resolved, this key is pickup-OTP-only.'
WHERE `key` = 'otp_length';
