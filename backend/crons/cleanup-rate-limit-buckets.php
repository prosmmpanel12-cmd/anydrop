<?php
/**
 * POST /crons/cleanup-rate-limit-buckets.php?key=...
 * Same shared-secret gate as every other crons/*.php endpoint
 * (docs/02_API_Contract.md §7, require_cron_key()).
 *
 * public_rate_limit_buckets (migration 90) keeps exactly one row per
 * (ip_address, endpoint, window_start) — bounded by live traffic, not
 * request volume, but a window that's fallen out of the check's own
 * lookback (windows are only ever read/written for the current window,
 * never an old one) has no further purpose and just accumulates.
 * Deletes anything more than 24 hours old, generous headroom over the
 * default 60-second window so this is safe even if
 * public_rate_limit_window_seconds is turned up much larger.
 *
 * Idempotent / safe to call on any schedule.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../lib/settings.php';

require_cron_key();

header('Content-Type: text/plain; charset=utf-8');

$db = Database::get();

$stmt = $db->prepare('DELETE FROM public_rate_limit_buckets WHERE window_start < (NOW() - INTERVAL 24 HOUR)');
$stmt->execute();
$deleted = $stmt->rowCount();

echo "Deleted $deleted public_rate_limit_buckets row(s) older than 24 hours.\n";
echo "Done.\n";
