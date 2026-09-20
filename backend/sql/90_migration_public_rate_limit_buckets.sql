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
