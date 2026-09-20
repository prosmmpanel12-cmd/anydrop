<?php
/**
 * GET /api/v1/restaurant/broadcast-latest.php — the newest broadcast
 * ('promo'-type notification) sent to this restaurant, if any.
 * Auth: Restaurant token (owner or staff — same "attributed to the
 *   restaurant as a whole" reasoning support-tickets.php already
 *   documents applies here: fetch_latest_broadcast() is keyed by the
 *   restaurant's own id regardless of which login called it)
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #6. See the Customer
 * app's equivalent endpoint for the full response-shape/rationale —
 * identical here, only the raiser/owner id source differs.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/notifications.php';

header('Access-Control-Allow-Origin: *');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond_error('method_not_allowed', 405);
}

$owner = require_auth('restaurant');
$restaurantId = (int) $owner['owner_id'];

$broadcast = fetch_latest_broadcast('restaurant', $restaurantId);

respond_ok(['broadcast' => $broadcast]);
