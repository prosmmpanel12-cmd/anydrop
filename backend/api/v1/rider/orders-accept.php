<?php
/**
 * POST /api/v1/rider/orders-accept.php?id={order_id}
 * Auth: Rider token
 * Response: { "order_id": ..., "status": "rider_assigned" }
 *
 * Phase 3 R3 (doc 83/85) — deep-plan §7 "Accept transaction". Race
 * safety comes from two conditional UPDATEs (WHERE clause encodes the
 * expected current state, affected-row-count tells us whether we won),
 * matching this codebase's existing transaction style elsewhere
 * (backend/api/v1/orders/payment-switch-cod.php) rather than introducing
 * SELECT...FOR UPDATE row locking, which nothing else here uses:
 *
 * 1. rider_order_assignments: offered -> accepted, only if still
 *    offered and not expired. Fails (0 rows) if expire_stale_offers()
 *    (run first) already expired it, or it was somehow already
 *    responded to.
 * 2. orders: ready -> rider_assigned + rider_id set, only if still
 *    'ready' and rider_id is still NULL. This is the actual
 *    double-accept guard the deep-plan asks for — even if two
 *    assignment rows somehow both said "offered" for the same order
 *    (shouldn't happen given the sequential model, but this makes it
 *    safe regardless), only one UPDATE can win this WHERE clause.
 *
 * If either UPDATE affects 0 rows, the whole thing is rolled back and
 * the rider gets `offer_expired` — the app's job is just to show that
 * and go back to polling, not retry automatically.
 *
 * Item #7a addendum (2026-09-13) — "browse and pick" path: a rider
 * calling this with no live `offered` assignment row for this order
 * (i.e. they picked it from orders-available-list.php rather than
 * responding to a system-offered one) is a NEW, equally valid way to
 * reach this endpoint, not an error. PENDING_FEATURES_PRIORITY_
 * 2026-09-12.md item #7 is explicit that the accept-transaction guard
 * above "should not change" and "holds even under the new browse and
 * pick model" — and it does: step 2's atomic orders UPDATE is exactly
 * as effective whether the rider arrived here via a system offer or a
 * browse-list tap. What differs is only what happens BEFORE that
 * guard: a browse-path caller has not yet had item #7b's multi-order
 * cap/radius or the COD cash-hold limit checked against them for this
 * order (a system-offered caller has — find_eligible_riders() already
 * filtered on all of that), so this endpoint re-checks all three here,
 * then records an `accepted` assignment row directly (skipping the
 * `offered` state, since there was never a live offer) purely for the
 * same bookkeeping every other assignment row provides.
 *
 * Idempotent replay (PENDING_FEATURES_PRIORITY_2026-09-12.md item #4 —
 * "Order accept ... should have idempotency too, since a retried
 * request from a flaky rider connection could otherwise double-fire a
 * state change"): a genuinely retried request here doesn't double-fire
 * anything (the conditional UPDATEs already make that structurally
 * impossible), but WITHOUT the check below it WOULD wrongly answer
 * `offer_expired` to a retry of a request that actually succeeded the
 * first time — the rider's connection drops right as the response
 * comes back, the app retries, and the assignment row is no longer
 * 'offered' (it's already 'accepted') so the first UPDATE loses. That's
 * not the same thing as a real lost race against another rider or an
 * actual timeout, and telling the rider "expired" when they in fact
 * have the order is actively misleading. So: before doing anything
 * else, check whether THIS rider already owns THIS order in exactly
 * the end-state this endpoint produces — if so, this is a replay, and
 * the original success response is returned again, no error, no
 * additional writes.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/orders.php';
require_once __DIR__ . '/../../../lib/notifications.php';
require_once __DIR__ . '/../../../lib/dispatch.php';
require_once __DIR__ . '/../../../lib/settings.php';
require_once __DIR__ . '/../../../lib/geo.php';
require_once __DIR__ . '/../../../lib/rider_cod_limit.php';
require_once __DIR__ . '/../../../lib/rider_multi_order_limit.php';

header('Access-Control-Allow-Origin: *');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    respond_error('method_not_allowed', 405);
}

$owner = require_auth('rider');
if (($owner['status'] ?? null) !== 'approved') {
    respond_error('not_approved', 403);
}
$riderId = (int) $owner['owner_id'];
$orderId = (int) ($_GET['id'] ?? 0);
if ($orderId <= 0) {
    respond_error('validation_error', 422, ['fields' => ['id']]);
}

$db = Database::get();

$replayCheck = $db->prepare('SELECT rider_id, status FROM orders WHERE id = :id LIMIT 1');
$replayCheck->execute(['id' => $orderId]);
$existingOrder = $replayCheck->fetch();
if ($existingOrder
    && $existingOrder['rider_id'] !== null
    && (int) $existingOrder['rider_id'] === $riderId
    && $existingOrder['status'] === 'rider_assigned'
) {
    respond_ok(['order_id' => $orderId, 'status' => 'rider_assigned']);
}

expire_stale_offers($db);

$db->beginTransaction();

// Does this rider already have a live system offer for this order? If
// so, this is the existing sequential-offer respond-to-offer flow. If
// not, treat this as item #7a's browse-and-accept path — see this
// file's header addendum for why that's a second valid way to reach
// this endpoint rather than an error.
$offeredCheck = $db->prepare(
    "SELECT id FROM rider_order_assignments
     WHERE order_id = :order_id AND rider_id = :rider_id AND status = 'offered' AND expires_at >= NOW()
     LIMIT 1"
);
$offeredCheck->execute(['order_id' => $orderId, 'rider_id' => $riderId]);
$offeredAssignment = $offeredCheck->fetch();

if ($offeredAssignment) {
    $updAssignment = $db->prepare(
        "UPDATE rider_order_assignments
         SET status = 'accepted', responded_at = NOW()
         WHERE id = :id AND status = 'offered' AND expires_at >= NOW()"
    );
    $updAssignment->execute(['id' => $offeredAssignment['id']]);

    if ($updAssignment->rowCount() !== 1) {
        $db->rollBack();
        respond_error('offer_expired', 409);
    }
} else {
    // Browse-and-accept path (item #7a) — re-check eligibility against
    // current state before attempting the accept. This is a business-
    // rule gate, not the race guard (that's the atomic orders UPDATE
    // below, unchanged) — a rider failing one of these checks just
    // gets told why, same 409-with-reason shape the offer-path already
    // uses for `offer_expired`.
    $orderRow = $db->prepare('SELECT restaurant_id, payment_method, status FROM orders WHERE id = :id LIMIT 1');
    $orderRow->execute(['id' => $orderId]);
    $orderData = $orderRow->fetch();
    if (!$orderData || $orderData['status'] !== 'ready') {
        $db->rollBack();
        respond_error('offer_expired', 409);
    }

    $riderRow = $db->prepare(
        'SELECT cod_cash_held, service_area_id, last_lat, last_lng FROM riders WHERE id = :id LIMIT 1'
    );
    $riderRow->execute(['id' => $riderId]);
    $riderData = $riderRow->fetch();
    $riderAreaId = $riderData['service_area_id'] !== null ? (int) $riderData['service_area_id'] : null;

    if ($orderData['payment_method'] === 'cod') {
        $codLimit = get_effective_rider_cod_limit($db, $riderAreaId)['limit'];
        if ((float) $riderData['cod_cash_held'] >= $codLimit) {
            $db->rollBack();
            respond_error('cod_limit_reached', 409);
        }
    }

    $restStmt = $db->prepare('SELECT latitude, longitude FROM restaurants WHERE id = :id LIMIT 1');
    $restStmt->execute(['id' => $orderData['restaurant_id']]);
    $restaurant = $restStmt->fetch() ?: ['latitude' => null, 'longitude' => null];

    if (!is_rider_eligible_for_multi_order($db, $riderId, $restaurant, $riderAreaId)) {
        $db->rollBack();
        respond_error('multi_order_limit_reached', 409);
    }

    $dispatchRadiusKm = (float) get_setting('rider_dispatch_radius_km', 8);
    if ($restaurant['latitude'] !== null && $riderData['last_lat'] !== null) {
        $distanceKm = haversine_km(
            (float) $restaurant['latitude'],
            (float) $restaurant['longitude'],
            (float) $riderData['last_lat'],
            (float) $riderData['last_lng']
        );
        if ($distanceKm > $dispatchRadiusKm) {
            $db->rollBack();
            respond_error('out_of_range', 409);
        }
    }

    $attemptStmt = $db->prepare('SELECT COALESCE(MAX(attempt_no), 0) AS n FROM rider_order_assignments WHERE order_id = :id');
    $attemptStmt->execute(['id' => $orderId]);
    $nextAttempt = (int) $attemptStmt->fetch()['n'] + 1;

    $insAssignment = $db->prepare(
        "INSERT INTO rider_order_assignments (order_id, rider_id, status, attempt_no, expires_at, responded_at)
         VALUES (:order_id, :rider_id, 'accepted', :attempt_no, NOW(), NOW())"
    );
    $insAssignment->execute(['order_id' => $orderId, 'rider_id' => $riderId, 'attempt_no' => $nextAttempt]);
}

$updOrder = $db->prepare(
    "UPDATE orders SET rider_id = :rider_id, status = 'rider_assigned'
     WHERE id = :order_id AND status = 'ready' AND rider_id IS NULL"
);
$updOrder->execute(['order_id' => $orderId, 'rider_id' => $riderId]);

if ($updOrder->rowCount() !== 1) {
    // Assignment row said this rider won the offer, but the order
    // itself was no longer in a winnable state (shouldn't happen under
    // the sequential single-offer model — defensive only). Roll back
    // rather than leave an 'accepted' assignment pointing at an order
    // that didn't actually get assigned.
    $db->rollBack();
    respond_error('offer_expired', 409);
}

insert_status_history($db, $orderId, 'rider_assigned', 'rider', $riderId);
$db->commit();

$orderStmt = $db->prepare('SELECT customer_id, order_code FROM orders WHERE id = :id LIMIT 1');
$orderStmt->execute(['id' => $orderId]);
$order = $orderStmt->fetch();
if ($order) {
    // 2026-09-20 (app-owner ask): this is now the single "Out for
    // delivery" moment the customer sees — the old separate "Order
    // picked up" notification from orders-pickup.php was trimmed (too
    // chatty), so this fires as soon as a rider accepts, covering both
    // events with one notification.
    create_notification(
        'customer',
        (int) $order['customer_id'],
        'Out for delivery',
        "Order {$order['order_code']} is out for delivery",
        'order',
        ['order_id' => $orderId, 'screen' => 'order_status']
    );
}

respond_ok(['order_id' => $orderId, 'status' => 'rider_assigned']);
