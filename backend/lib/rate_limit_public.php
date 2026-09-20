<?php
/**
 * Anydrop — Public browse-endpoint rate limiting (migration 90).
 *
 * For high-traffic read endpoints (search, restaurant listings) where
 * lib/rate_limit.php's log-a-row-per-attempt pattern would itself
 * become a scaling/abuse liability (see migration 90's own header for
 * why). This uses one fixed-window counter row per (ip, endpoint,
 * window), upserted in place, so a flood of requests costs one indexed
 * UPSERT each rather than an ever-growing table.
 *
 * Deliberately IP-only, not per-customer-account, matching every other
 * rate limiter already in this codebase (signup, admin login IP
 * throttle) — an account is free to create, so IP is the layer that
 * actually costs an abuser something. Both endpoints this is wired
 * into already require a customer token (require_auth('customer')),
 * so this is a second layer on top of that, not a replacement for it.
 *
 * Configurable via app_settings, seeded by migration 90:
 *   - public_rate_limit_max_requests    (default 60)
 *   - public_rate_limit_window_seconds  (default 60)
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/response.php';

/**
 * Checked before any real work in the calling endpoint. Sends a 429
 * and exits (same shape as every other rate limiter in this codebase)
 * if this IP has exceeded the configured per-window request count for
 * this specific $endpoint label — a request against 'search' never
 * counts against 'restaurants_list''s own budget or vice versa.
 */
function rate_limit_check_public(string $endpoint): void
{
    $maxPerWindow = (int) get_setting('public_rate_limit_max_requests', 60);
    $windowSeconds = (int) get_setting('public_rate_limit_window_seconds', 60);

    if ($maxPerWindow <= 0) {
        return; // 0 or negative = rate limiting disabled for this deployment
    }
    if ($windowSeconds <= 0) {
        $windowSeconds = 60; // guard against a bad setting value making every request its own window
    }

    $ip = $_SERVER['REMOTE_ADDR'] ?? 'unknown';
    $windowStartTs = intdiv(time(), $windowSeconds) * $windowSeconds;
    $windowStart = date('Y-m-d H:i:s', $windowStartTs);

    $db = Database::get();

    // Single upsert — this row already exists for every request in this
    // IP/endpoint/window after the first, so this is an indexed UPDATE
    // for the overwhelming majority of calls, not an INSERT.
    $upd = $db->prepare(
        'INSERT INTO public_rate_limit_buckets (ip_address, endpoint, window_start, request_count)
         VALUES (:ip, :endpoint, :window_start, 1)
         ON DUPLICATE KEY UPDATE request_count = request_count + 1'
    );
    $upd->execute(['ip' => $ip, 'endpoint' => $endpoint, 'window_start' => $windowStart]);

    $sel = $db->prepare(
        'SELECT request_count FROM public_rate_limit_buckets
         WHERE ip_address = :ip AND endpoint = :endpoint AND window_start = :window_start'
    );
    $sel->execute(['ip' => $ip, 'endpoint' => $endpoint, 'window_start' => $windowStart]);
    $row = $sel->fetch();
    $count = (int) ($row['request_count'] ?? 0);

    if ($count > $maxPerWindow) {
        $retryAfterSeconds = ($windowStartTs + $windowSeconds) - time();
        respond_error('rate_limited', 429, [
            'retry_after_seconds' => max(1, $retryAfterSeconds),
        ]);
    }
}
