<?php
/**
 * GET /api/v1/rider/orders-available-list.php
 * Auth: Rider token
 * Response: { "orders": [ { order_id, order_code, restaurant_name,
 *             restaurant_address, distance_km, payment_method,
 *             grand_total, item_count, estimated_earning } ] }
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #7a. Distinct from
 * orders-available.php (the existing sequential single-offer poll,
 * which stays unchanged and keeps working exactly as it does today) —
 * this is the new "browse and pick" list the app owner asked for:
 * every `ready` order that currently has no live offer out, shown as a
 * list instead of the system picking one candidate at a time.
 *
 * "No live offer out" — same NOT EXISTS(...status='offered') condition
 * `retry_unassigned_orders()` (lib/dispatch.php) already uses to find
 * stuck orders — is deliberately narrower than "no accepted rider"
 * (which is just `status = 'ready'` on its own, since an order stops
 * being 'ready' the instant it's accepted): an order the system has
 * already offered to a specific rider a moment ago is left off this
 * list rather than shown to everyone at once, so this list and the
 * sequential-offer flow don't fight over the same order at the same
 * time. It reappears here the moment that offer expires or is
 * rejected, same as it would to the next sequential candidate.
 *
 * Each order in the list is pre-filtered to orders THIS rider is
 * actually eligible to accept — the same COD cash-hold, dispatch-
 * radius, and item #7b multi-order cap/radius checks
 * find_eligible_riders() applies for the sequential model — so the
 * list never shows an order this rider would just get an
 * `offer_expired`/rejection for on tapping Accept. This is a read-only
 * eligibility pre-filter for display only; the actual accept-time
 * safety (double-accept race, and this same eligibility re-checked
 * against then-current state) lives in orders-accept.php, not here.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/dispatch.php';
require_once __DIR__ . '/../../../lib/rider_earnings.php';
require_once __DIR__ . '/../../../lib/rider_cod_limit.php';
require_once __DIR__ . '/../../../lib/rider_multi_order_limit.php';

header('Access-Control-Allow-Origin: *');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond_error('method_not_allowed', 405);
}

$owner = require_auth('rider');
if (($owner['status'] ?? null) !== 'approved') {
    respond_error('not_approved', 403);
}
$riderId = (int) $owner['owner_id'];

$db = Database::get();
expire_stale_offers($db);
retry_unassigned_orders($db);

$riderStmt = $db->prepare(
    'SELECT last_lat, last_lng, cod_cash_held, service_area_id FROM riders WHERE id = :id LIMIT 1'
);
$riderStmt->execute(['id' => $riderId]);
$rider = $riderStmt->fetch();
if (!$rider) {
    respond_error('not_found', 404);
}
$riderAreaId = $rider['service_area_id'] !== null ? (int) $rider['service_area_id'] : null;

$dispatchRadiusKm = (float) get_setting('rider_dispatch_radius_km', 8);
$codLimit = get_effective_rider_cod_limit($db, $riderAreaId)['limit'];

$stmt = $db->query(
    "SELECT o.id AS order_id, o.order_code, o.payment_method, o.grand_total, o.delivery_charge, o.restaurant_id,
            r.name AS restaurant_name, r.address AS restaurant_address,
            r.latitude AS restaurant_lat, r.longitude AS restaurant_lng
     FROM orders o
     JOIN restaurants r ON r.id = o.restaurant_id
     WHERE o.status = 'ready'
       AND NOT EXISTS (
           SELECT 1 FROM rider_order_assignments a
           WHERE a.order_id = o.id AND a.status = 'offered'
       )
     ORDER BY o.ready_at ASC"
);
$rows = $stmt->fetchAll();

$orders = [];
foreach ($rows as $row) {
    if ($row['payment_method'] === 'cod' && (float) $rider['cod_cash_held'] >= $codLimit) {
        continue;
    }

    $restaurant = ['latitude' => $row['restaurant_lat'], 'longitude' => $row['restaurant_lng']];
    if (!is_rider_eligible_for_multi_order($db, $riderId, $restaurant, $riderAreaId)) {
        continue; // item #7b — at the active-order cap, or an active order is out of radius
    }

    $distanceKm = null;
    if ($rider['last_lat'] !== null && $row['restaurant_lat'] !== null) {
        $distanceKm = round(haversine_km(
            (float) $rider['last_lat'],
            (float) $rider['last_lng'],
            (float) $row['restaurant_lat'],
            (float) $row['restaurant_lng']
        ), 1);
        if ($distanceKm > $dispatchRadiusKm) {
            continue;
        }
    }

    $itemCountStmt = $db->prepare('SELECT COALESCE(SUM(quantity), 0) AS n FROM order_items WHERE order_id = :id');
    $itemCountStmt->execute(['id' => $row['order_id']]);
    $itemCount = (int) $itemCountStmt->fetch()['n'];

    $earningCalc = calculate_rider_earning((float) $row['delivery_charge']);

    $orders[] = [
        'order_id' => (int) $row['order_id'],
        'order_code' => $row['order_code'],
        'restaurant_name' => $row['restaurant_name'],
        'restaurant_address' => $row['restaurant_address'],
        'distance_km' => $distanceKm,
        'payment_method' => $row['payment_method'],
        'grand_total' => (float) $row['grand_total'],
        'item_count' => $itemCount,
        'estimated_earning' => $earningCalc['amount'],
    ];
}

respond_ok(['orders' => $orders]);
