<?php
/**
 * POST /crons/dispatch-retry.php?key=...
 *
 * App-owner ask (2026-09-12): back up the piggybacked retry with a real
 * external-pinger endpoint too, so a 'ready' order with zero eligible
 * riders still gets retried even during a stretch where literally no
 * rider has the app open to poll orders-available.php (that endpoint
 * already calls the SAME retry_unassigned_orders() on every rider poll
 * — see lib/dispatch.php's own kdoc — this is just the "nobody's
 * polling right now" safety net on top of it, not a second
 * implementation).
 *
 * Point an external scheduler (e.g. cron-job.org) at this URL every 5
 * minutes — matching rider_assignment_retry_seconds's own default, so
 * a stuck order is never more than one interval away from a fresh
 * eligibility check either way (piggybacked poll or this).
 *
 * Idempotent / safe to call anytime — retry_unassigned_orders() only
 * ever acts on an order once its own retry window has elapsed, so
 * calling this more often than the interval is harmless, just wasted
 * work.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../lib/settings.php';
require_once __DIR__ . '/../lib/dispatch.php';

require_cron_key();

header('Content-Type: text/plain; charset=utf-8');

$db = Database::get();
expire_stale_offers($db);
retry_unassigned_orders($db);

echo "OK — dispatch retry sweep complete at " . date('Y-m-d H:i:s') . "\n";
