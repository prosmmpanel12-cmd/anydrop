<?php
/**
 * One-off diagnostic — open in the browser as
 * .../scripts/diagnose-dispatch.php?order_id=123
 * (or ?order_id=latest to auto-pick the most recent 'ready' order)
 *
 * Walks find_eligible_riders()'s exact conditions, one at a time, and
 * prints which one is eliminating riders — instead of just returning
 * an empty candidate list with no clue why. Read-only: no writes.
 *
 * Delete this file once the issue is found — it's a debug aid, not a
 * permanent part of the app.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../lib/geo.php';
require_once __DIR__ . '/../lib/settings.php';
require_once __DIR__ . '/../lib/rider_cod_limit.php';

header('Content-Type: text/plain; charset=utf-8');

$db = Database::get();

$orderIdParam = $_GET['order_id'] ?? null;
if ($orderIdParam === null) {
    echo "Usage: ?order_id=123  or  ?order_id=latest\n";
    exit;
}

if ($orderIdParam === 'latest') {
    $row = $db->query("SELECT id FROM orders WHERE status = 'ready' ORDER BY id DESC LIMIT 1")->fetch();
    if (!$row) {
        echo "No order with status='ready' found right now. Mark one 'Ready' from the restaurant app first, then re-run this.\n";
        exit;
    }
    $orderId = (int) $row['id'];
    echo "Using latest 'ready' order: #$orderId\n\n";
} else {
    $orderId = (int) $orderIdParam;
}

$orderStmt = $db->prepare('SELECT * FROM orders WHERE id = :id');
$orderStmt->execute(['id' => $orderId]);
$order = $orderStmt->fetch();

if (!$order) {
    echo "Order #$orderId not found.\n";
    exit;
}

echo "=== Order #{$order['id']} ({$order['order_code']}) ===\n";
echo "status: {$order['status']}\n";
echo "payment_method: {$order['payment_method']}\n";
echo "restaurant_id: {$order['restaurant_id']}\n\n";

if ($order['status'] !== 'ready') {
    echo "NOTE: this order is not 'ready' — dispatch_next_candidate() only fires for 'ready' orders. Nothing else below will explain a live issue unless you point this at a currently-ready order.\n\n";
}

// Existing assignment rows for this order, if any
$existing = $db->prepare('SELECT * FROM rider_order_assignments WHERE order_id = :id ORDER BY id');
$existing->execute(['id' => $orderId]);
$existingRows = $existing->fetchAll();
echo "=== Existing rider_order_assignments rows for this order: " . count($existingRows) . " ===\n";
foreach ($existingRows as $a) {
    echo "  #{$a['id']} rider={$a['rider_id']} status={$a['status']} attempt={$a['attempt_no']} expires_at={$a['expires_at']}\n";
}
if (empty($existingRows)) {
    echo "  (none — dispatch_next_candidate() never even created a first offer for this order. That itself is worth noting.)\n";
}
echo "\n";

// Restaurant coordinates
$restStmt = $db->prepare('SELECT id, name, latitude, longitude FROM restaurants WHERE id = :id');
$restStmt->execute(['id' => $order['restaurant_id']]);
$rest = $restStmt->fetch();

echo "=== Restaurant ===\n";
if (!$rest) {
    echo "  Restaurant #{$order['restaurant_id']} not found?!\n";
    exit;
}
echo "  {$rest['name']} — lat={$rest['latitude']} lng={$rest['longitude']}\n";
if ($rest['latitude'] === null || $rest['longitude'] === null) {
    echo "  ### ROOT CAUSE LIKELY HERE ###\n";
    echo "  Restaurant has no coordinates on file. find_eligible_riders() returns\n";
    echo "  an EMPTY list immediately in this case — no candidates are even looked\n";
    echo "  up. Fix: set this restaurant's latitude/longitude (admin panel restaurant\n";
    echo "  edit screen, or directly in the restaurants table) and try again.\n\n";
    exit;
}
echo "\n";

$freshnessSeconds = (int) get_setting('rider_location_freshness_seconds', 300);
$radiusKm = (float) get_setting('rider_dispatch_radius_km', 8);
$timeoutSeconds = (int) get_setting('rider_assignment_timeout_seconds', 180);
echo "=== Live dispatch settings ===\n";
echo "  rider_location_freshness_seconds = $freshnessSeconds\n";
echo "  rider_dispatch_radius_km = $radiusKm\n";
echo "  rider_assignment_timeout_seconds = $timeoutSeconds\n\n";

// Every rider, and which specific condition eliminates them (if any)
$riders = $db->query(
    "SELECT id, name, status, is_online, deleted_at, last_lat, last_lng, last_location_at, cod_cash_held, service_area_id
     FROM riders ORDER BY id"
)->fetchAll();

if (empty($riders)) {
    echo "### ROOT CAUSE LIKELY HERE ###\n";
    echo "There are NO rows in the riders table at all. Nothing can ever be dispatched.\n";
    exit;
}

echo "=== Every rider — condition-by-condition ===\n";
$anyFullyEligible = false;
foreach ($riders as $r) {
    echo "--- Rider #{$r['id']} ({$r['name']}) ---\n";

    if ($r['deleted_at'] !== null) {
        echo "  ELIMINATED: deleted_at is set (soft-deleted rider).\n\n";
        continue;
    }
    if ($r['status'] !== 'approved') {
        echo "  ELIMINATED: status = '{$r['status']}' (needs to be 'approved').\n\n";
        continue;
    }
    if ((int) $r['is_online'] !== 1) {
        echo "  ELIMINATED: is_online = {$r['is_online']} (rider must toggle Online in the app).\n\n";
        continue;
    }
    if ($r['last_lat'] === null || $r['last_lng'] === null) {
        echo "  ELIMINATED: last_lat/last_lng is NULL — app has never sent a location ping.\n\n";
        continue;
    }
    if ($r['last_location_at'] === null) {
        echo "  ELIMINATED: last_location_at is NULL.\n\n";
        continue;
    }
    $ageSeconds = time() - strtotime($r['last_location_at']);
    if ($ageSeconds > $freshnessSeconds) {
        echo "  ELIMINATED: last location is {$ageSeconds}s old, older than the {$freshnessSeconds}s freshness window.\n";
        echo "    last_location_at = {$r['last_location_at']} (server time now: " . date('Y-m-d H:i:s') . ")\n";
        echo "    ### If this is the only rider and it's failing here, check the phone/server clock —\n";
        echo "    ### a clock mismatch between the rider phone and this server is a common cause.\n\n";
        continue;
    }

    // Active-order block
    $activeStmt = $db->prepare(
        "SELECT id, order_code, status FROM orders WHERE rider_id = :rid AND status IN ('rider_assigned','picked_up','out_for_delivery')"
    );
    $activeStmt->execute(['rid' => $r['id']]);
    $active = $activeStmt->fetch();
    if ($active) {
        echo "  ELIMINATED: already has an active delivery — order #{$active['id']} ({$active['order_code']}), status={$active['status']}.\n\n";
        continue;
    }

    // Already has an assignment row for this specific order (any status)
    $alreadyStmt = $db->prepare('SELECT status FROM rider_order_assignments WHERE order_id = :oid AND rider_id = :rid');
    $alreadyStmt->execute(['oid' => $orderId, 'rid' => $r['id']]);
    $already = $alreadyStmt->fetch();
    if ($already) {
        echo "  ELIMINATED: already has a '{$already['status']}' assignment row for THIS order (won't be re-offered it).\n\n";
        continue;
    }

    // COD limit
    if ($order['payment_method'] === 'cod') {
        $riderAreaId = $r['service_area_id'] !== null ? (int) $r['service_area_id'] : null;
        $limit = get_effective_rider_cod_limit($db, $riderAreaId)['limit'];
        if ((float) $r['cod_cash_held'] >= $limit) {
            echo "  ELIMINATED: cod_cash_held (₹{$r['cod_cash_held']}) >= this rider's COD limit (₹$limit).\n";
            echo "    Rider needs to deposit cash to admin (Rider Settlements) before receiving more COD orders.\n\n";
            continue;
        }
    }

    // Distance/radius
    $distance = haversine_km((float) $rest['latitude'], (float) $rest['longitude'], (float) $r['last_lat'], (float) $r['last_lng']);
    if ($distance > $radiusKm) {
        echo "  ELIMINATED: {$distance}km from restaurant, outside the {$radiusKm}km dispatch radius.\n";
        echo "    rider last_lat/lng = {$r['last_lat']}, {$r['last_lng']} | restaurant = {$rest['latitude']}, {$rest['longitude']}\n\n";
        continue;
    }

    echo "  ELIGIBLE — distance {$distance}km. This rider SHOULD have been offered this order.\n\n";
    $anyFullyEligible = true;
}

echo "=== Summary ===\n";
if ($anyFullyEligible) {
    echo "At least one rider passes every condition above. If they still didn't get an offer,\n";
    echo "the issue is that dispatch_next_candidate() itself never ran or didn't run again after\n";
    echo "this rider came fully eligible — e.g. it only fires at the MOMENT the restaurant marks\n";
    echo "'ready' (api/v1/restaurant/orders-status.php). If the rider only came online/nearby\n";
    echo "AFTER that moment, nothing re-triggers dispatch for this order until it expires and\n";
    echo "sweeps to the next attempt, or a rider rejects. Check the 'Existing rider_order_assignments\n";
    echo "rows' section above — if it's empty, dispatch_next_candidate() ran and found zero\n";
    echo "candidates AT THE TIME 'ready' was set, even though someone is eligible now.\n";
} else {
    echo "No rider currently passes every condition — see the ELIMINATED reasons above for\n";
    echo "exactly which check is failing for each rider. That's the fix target.\n";
}
