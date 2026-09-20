<?php
/**
 * GET /api/v1/customer/broadcast-latest.php — the newest broadcast
 * ('promo'-type notification) sent to this customer, if any.
 * Auth: Customer token
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #6 — backs the new
 * in-app broadcast popup. Thin wrapper, same division of responsibility
 * as every other endpoint in this codebase — see
 * lib/notifications.php's fetch_latest_broadcast() for why this reuses
 * the notifications table instead of a new broadcast-targeting query.
 *
 * Response: { "broadcast": null } if this customer has never received
 * one, otherwise { "broadcast": { id, title, body, image_url, link_url,
 * created_at } }. The client is responsible for comparing `id` against
 * whatever it last showed (locally, e.g. SharedPreferences) — this
 * endpoint has no concept of "seen".
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/notifications.php';

header('Access-Control-Allow-Origin: *');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond_error('method_not_allowed', 405);
}

$owner = require_auth('customer');
$customerId = (int) $owner['owner_id'];

$broadcast = fetch_latest_broadcast('customer', $customerId);

respond_ok(['broadcast' => $broadcast]);
