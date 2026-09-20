<?php
/**
 * Anydrop — Rider Delivery Assignment Engine (Phase 3 R3, doc 83/85)
 *
 * Implements Rider_Deep_Plan.md sections 4-8: sequential single-candidate
 * offering (never broadcast an order to every online rider at once — see
 * section 6's state machine, which is explicitly "offer one -> reject/
 * timeout -> next", not a race). This avoids the double-accept race the
 * plan's section 7 warns about ("if another rider wins the order first,
 * return a clear conflict") by construction, not just by locking at
 * accept time — only one rider ever has an open offer for a given order.
 *
 * V1 simplifications, deliberate (plan section 4.2: "start simple, do
 * not build a machine-learning dispatch system"):
 * - Candidate ranking is plain distance-ascending. No freshness-penalty/
 *   active-work-penalty/fairness scoring yet — those are noted in the
 *   plan as later refinements, not needed to prove the flow end to end.
 * - "Service-area eligibility" (plan section 4.1, item 4) is implemented
 *   as a straight-line radius from the restaurant (rider_dispatch_radius_km
 *   setting) rather than matching the rider's signup service_area_id
 *   against the restaurant's area hierarchy. A rider's signup area and a
 *   specific restaurant's delivery area don't necessarily nest cleanly
 *   (deep-plan doesn't specify the matching rule), and a radius check is
 *   both simpler and consistent with how restaurants/list.php already
 *   filters restaurants for customers. Revisit if riders start getting
 *   offers clearly outside where they actually operate.
 * - No cron/worker (plan section 8 anticipates this — shared hosting).
 *   Expiry is opportunistic: expire_stale_offers() runs at the top of
 *   every rider-facing dispatch-adjacent endpoint call (orders-available,
 *   orders-accept, orders-reject), so a stale offer never lives past the
 *   next time *any* rider touches the API — worst case it lingers a few
 *   seconds longer than expires_at if the app is idle, not indefinitely.
 *
 * Item #7b addendum (2026-09-13): "a rider with any active order is
 * excluded outright" is no longer true. A rider may now be eligible for
 * a second/third order (up to `rider_max_active_orders`, app-owner
 * decision: 3) if every one of their current active orders' restaurants
 * is within `rider_multi_order_radius_meters` (area-overridable, see
 * rider_multi_order_limit.php) of the new order's restaurant. This does
 * NOT touch the double-accept race safety above — that guard is the
 * atomic `WHERE status='ready' AND rider_id IS NULL` UPDATE in
 * orders-accept.php, which holds regardless of how many riders a given
 * order gets offered to or how many orders any one rider is carrying.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/geo.php';
require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/notifications.php';
require_once __DIR__ . '/orders.php';
require_once __DIR__ . '/rider_cod_limit.php';
require_once __DIR__ . '/rider_multi_order_limit.php';

/**
 * Every order a rider currently has "in flight"
 * (rider_assigned/picked_up/out_for_delivery), with that order's
 * restaurant coordinates — the input the multi-order radius check
 * (item #7b) needs. Pulled into its own function since both
 * find_eligible_riders() (system-offered candidates) and
 * orders-accept.php's browse-and-accept path (item #7a) need the
 * exact same "is this rider currently over the radius/cap" answer for
 * the same reason `rider_multi_order_limit.php`'s header gives for
 * sharing its resolver.
 *
 * @return array<int, array{order_id:int, restaurant_id:int, latitude:?float, longitude:?float}>
 */
function get_rider_active_orders(PDO $db, int $riderId): array
{
    $stmt = $db->prepare(
        "SELECT o.id AS order_id, o.restaurant_id, r.latitude, r.longitude
         FROM orders o
         JOIN restaurants r ON r.id = o.restaurant_id
         WHERE o.rider_id = :rider_id
           AND o.status IN ('rider_assigned','picked_up','out_for_delivery')"
    );
    $stmt->execute(['rider_id' => $riderId]);
    return $stmt->fetchAll();
}

/**
 * Item #7b — "excluded UNLESS every one of the rider's current active
 * orders' restaurants is within `<setting>` meters of THIS order's
 * restaurant." Also enforces the flat `rider_max_active_orders` hard
 * cap (app-owner decision 2026-09-13: 3) before even looking at
 * distance — a rider already at the cap is never eligible for another
 * order regardless of how close it is.
 *
 * A rider with zero active orders always passes (nothing to compare
 * against) — this function only ever adds restrictions on TOP of a
 * rider's very first order, it never blocks it.
 *
 * @param array{latitude:?float, longitude:?float} $newRestaurant
 */
function is_rider_eligible_for_multi_order(
    PDO $db,
    int $riderId,
    array $newRestaurant,
    ?int $riderAreaId
): bool {
    $activeOrders = get_rider_active_orders($db, $riderId);
    if (empty($activeOrders)) {
        return true;
    }

    if (count($activeOrders) >= get_rider_max_active_orders()) {
        return false;
    }

    if ($newRestaurant['latitude'] === null || $newRestaurant['longitude'] === null) {
        // No coordinates to compare against — same "can't rank/can't
        // clear it" caution find_eligible_riders() already takes for a
        // restaurant with no coordinates at all.
        return false;
    }

    $radiusMeters = get_effective_rider_multi_order_radius_meters($db, $riderAreaId)['radius_meters'];
    $radiusKm = $radiusMeters / 1000;

    foreach ($activeOrders as $active) {
        if ($active['latitude'] === null || $active['longitude'] === null) {
            return false; // can't clear a radius check against an unknown point
        }
        $distance = haversine_km(
            (float) $newRestaurant['latitude'],
            (float) $newRestaurant['longitude'],
            (float) $active['latitude'],
            (float) $active['longitude']
        );
        if ($distance > $radiusKm) {
            return false; // this one active order alone breaks the "every one" rule
        }
    }

    return true;
}

/**
 * Finds eligible online riders for an order's restaurant, nearest first.
 * Excludes any rider who already has an offered/accepted/rejected/expired
 * assignment row for THIS order (so a sweep never re-offers the same
 * rider twice on the same order).
 *
 * As of item #7b, a rider with an active order is no longer excluded
 * outright — see is_rider_eligible_for_multi_order() above.
 *
 * @return array<int, array{rider_id:int, distance_km:float}>
 */
function find_eligible_riders(PDO $db, array $order): array
{
    $restStmt = $db->prepare('SELECT latitude, longitude FROM restaurants WHERE id = :id LIMIT 1');
    $restStmt->execute(['id' => $order['restaurant_id']]);
    $rest = $restStmt->fetch();
    if (!$rest || $rest['latitude'] === null || $rest['longitude'] === null) {
        // Restaurant has no coordinates on file — can't rank by distance,
        // can't dispatch. Same "nothing to do" outcome as no candidates.
        return [];
    }

    $freshnessSeconds = (int) get_setting('rider_location_freshness_seconds', 300);
    $radiusKm = (float) get_setting('rider_dispatch_radius_km', 8);
    $isCod = $order['payment_method'] === 'cod';

    $sql = "SELECT r.id, r.last_lat, r.last_lng, r.cod_cash_held, r.service_area_id
            FROM riders r
            WHERE r.status = 'approved'
              AND r.is_online = 1
              AND r.deleted_at IS NULL
              AND r.last_lat IS NOT NULL AND r.last_lng IS NOT NULL
              AND r.last_location_at IS NOT NULL
              AND r.last_location_at >= (NOW() - INTERVAL :freshness SECOND)
              AND NOT EXISTS (
                  SELECT 1 FROM rider_order_assignments a
                  WHERE a.order_id = :order_id AND a.rider_id = r.id
              )";
    $stmt = $db->prepare($sql);
    $stmt->execute(['freshness' => $freshnessSeconds, 'order_id' => $order['id']]);
    $rows = $stmt->fetchAll();

    // Deep Plan Phase 4 — the flat platform-wide COD limit is now only
    // the fallback; an area may have its own, stricter (or looser)
    // override (area_rider_cod_limits, migration 81). Cached per
    // area_id (keyed 0 for "no area assigned") within this one call so
    // a batch of candidates sharing an area only walks the parent
    // chain once, not once per rider.
    $codLimitCache = [];
    $resolveCodLimit = function (?int $riderAreaId) use ($db, &$codLimitCache): float {
        $cacheKey = $riderAreaId ?? 0;
        if (!array_key_exists($cacheKey, $codLimitCache)) {
            $codLimitCache[$cacheKey] = get_effective_rider_cod_limit($db, $riderAreaId)['limit'];
        }
        return $codLimitCache[$cacheKey];
    };

    $candidates = [];
    foreach ($rows as $row) {
        if ($isCod) {
            $riderAreaId = $row['service_area_id'] !== null ? (int) $row['service_area_id'] : null;
            if ((float) $row['cod_cash_held'] >= $resolveCodLimit($riderAreaId)) {
                continue; // deep-plan §4.1 item 8 — COD cash-held limit, area-wise as of Phase 4
            }
        }

        $riderAreaId = $row['service_area_id'] !== null ? (int) $row['service_area_id'] : null;
        if (!is_rider_eligible_for_multi_order($db, (int) $row['id'], $rest, $riderAreaId)) {
            continue; // item #7b — at the active-order cap, or an active order is out of radius
        }

        $distance = haversine_km(
            (float) $rest['latitude'],
            (float) $rest['longitude'],
            (float) $row['last_lat'],
            (float) $row['last_lng']
        );
        if ($distance > $radiusKm) {
            continue;
        }
        $candidates[] = ['rider_id' => (int) $row['id'], 'distance_km' => $distance];
    }

    usort($candidates, fn($a, $b) => $a['distance_km'] <=> $b['distance_km']);
    return $candidates;
}

/**
 * Creates one offer for the next eligible candidate on a 'ready' order
 * with no currently-open offer. No-op (returns false) if the order isn't
 * 'ready' anymore, already has an open offer, or has no eligible riders
 * left — in the last case, a system note is logged on the order so
 * admins can see it needs manual attention (deep-plan §6: "no candidate
 * -> UNASSIGNED / ADMIN ATTENTION"), but the order is left as-is rather
 * than force-failed; an admin or a newly-online rider may still resolve it.
 */
function dispatch_next_candidate(PDO $db, int $orderId): bool
{
    $orderStmt = $db->prepare('SELECT * FROM orders WHERE id = :id LIMIT 1');
    $orderStmt->execute(['id' => $orderId]);
    $order = $orderStmt->fetch();
    if (!$order || $order['status'] !== 'ready') {
        return false;
    }

    $openStmt = $db->prepare("SELECT 1 FROM rider_order_assignments WHERE order_id = :id AND status = 'offered' LIMIT 1");
    $openStmt->execute(['id' => $orderId]);
    if ($openStmt->fetch()) {
        return false; // already has a live offer out
    }

    $attemptStmt = $db->prepare('SELECT COALESCE(MAX(attempt_no), 0) AS n FROM rider_order_assignments WHERE order_id = :id');
    $attemptStmt->execute(['id' => $orderId]);
    $nextAttempt = (int) $attemptStmt->fetch()['n'] + 1;

    $candidates = find_eligible_riders($db, $order);
    if (empty($candidates)) {
        if ($nextAttempt > 1) {
            // Only log once things were tried and ran out, not on an
            // order's very first (successful) dispatch attempt.
            insert_status_history($db, $orderId, $order['status'], 'system', null, 'no_riders_available');
        }
        return false;
    }

    $riderId = $candidates[0]['rider_id'];
    $timeoutSeconds = (int) get_setting('rider_assignment_timeout_seconds', 180);

    $ins = $db->prepare(
        'INSERT INTO rider_order_assignments (order_id, rider_id, status, attempt_no, expires_at)
         VALUES (:order_id, :rider_id, "offered", :attempt_no, NOW() + INTERVAL :timeout SECOND)'
    );
    $ins->execute([
        'order_id' => $orderId,
        'rider_id' => $riderId,
        'attempt_no' => $nextAttempt,
        'timeout' => $timeoutSeconds,
    ]);

    create_notification(
        'rider',
        $riderId,
        'New delivery available',
        "Order {$order['order_code']} is ready for pickup",
        'order',
        ['order_id' => $orderId, 'screen' => 'order_offer']
    );

    return true;
}

/**
 * App-owner ask (2026-09-12): "agar rider online nahi hai to 5 min baad
 * wapis try karo, aur pending order ka restaurant+admin ko notification
 * bhejo" — a 'ready' order that had ZERO eligible riders at dispatch
 * time (see dispatch_next_candidate()'s empty-candidates branch above)
 * was otherwise stuck forever: nothing ever looked at it again unless a
 * NEW order came in for the same restaurant, or an admin noticed the
 * no_riders_available note in that order's status history by hand.
 *
 * This retries every such stuck order, same opportunistic-sweep pattern
 * as expire_stale_offers() — no cron/worker on this hosting (see file
 * header), so it piggybacks on the rider app's own poll instead of
 * needing a separate scheduled hit. Called right after
 * expire_stale_offers() at the top of orders-available.php, so it runs
 * on every rider's poll, which in practice means at least every few
 * seconds while any rider is online.
 *
 * "5 min baad" is measured from the LAST time this order was actually
 * attempted — either its most recent rider_order_assignments row, or
 * ready_at itself if it never got a single candidate on the very first
 * try. Re-checking on every poll but only ever acting once the retry
 * interval has actually elapsed keeps this cheap (one query when
 * nothing is due) and keeps it from hammering find_eligible_riders()
 * every few seconds for an order that just failed dispatch a moment ago.
 */
function retry_unassigned_orders(PDO $db): void
{
    $retrySeconds = (int) get_setting('rider_assignment_retry_seconds', 300);

    // Every 'ready' order that currently has no open ('offered') offer —
    // i.e. dispatch_next_candidate() ran and came up empty, or was never
    // called with a result. LEFT JOIN to the most recent assignment
    // attempt (if any) so orders that never got a single candidate are
    // included too (last_attempt_at NULL -> falls back to ready_at
    // below).
    $stmt = $db->prepare(
        "SELECT o.id, o.ready_at, MAX(a.offered_at) AS last_attempt_at
         FROM orders o
         LEFT JOIN rider_order_assignments a ON a.order_id = o.id
         WHERE o.status = 'ready'
           AND NOT EXISTS (
               SELECT 1 FROM rider_order_assignments a2
               WHERE a2.order_id = o.id AND a2.status = 'offered'
           )
         GROUP BY o.id, o.ready_at
         HAVING (last_attempt_at IS NULL AND o.ready_at <= NOW() - INTERVAL :retry1 SECOND)
             OR (last_attempt_at IS NOT NULL AND last_attempt_at <= NOW() - INTERVAL :retry2 SECOND)"
    );
    $stmt->execute(['retry1' => $retrySeconds, 'retry2' => $retrySeconds]);
    $stuckOrders = $stmt->fetchAll();

    foreach ($stuckOrders as $row) {
        $orderId = (int) $row['id'];

        // dispatch_next_candidate() does its own fresh eligibility check
        // and silently no-ops (still no candidates) or creates a new
        // offer (a rider came online/back in range since last attempt) —
        // either way it's safe to just call it again here.
        $dispatched = dispatch_next_candidate($db, $orderId);
        if ($dispatched) {
            continue; // found someone this time — no "still pending" alert needed
        }

        // Still nobody available after a retry — this is the point the
        // app owner wants restaurant + admin told, not on the very first
        // failed attempt (that's dispatch_next_candidate()'s own
        // no_riders_available note, which fires immediately and is
        // enough noise for one failed attempt on its own).
        $orderStmt = $db->prepare('SELECT order_code, restaurant_id FROM orders WHERE id = :id');
        $orderStmt->execute(['id' => $orderId]);
        $order = $orderStmt->fetch();
        if (!$order) {
            continue;
        }

        // Avoid re-alerting every single poll while still stuck — only
        // fire once per retry window by checking whether a
        // 'no_riders_available_retry' note already exists more recently
        // than this attempt's own window.
        $alreadyAlertedStmt = $db->prepare(
            "SELECT 1 FROM order_status_history
             WHERE order_id = :id AND note = 'no_riders_available_retry'
               AND created_at >= NOW() - INTERVAL :retry SECOND
             LIMIT 1"
        );
        $alreadyAlertedStmt->execute(['id' => $orderId, 'retry' => $retrySeconds]);
        if ($alreadyAlertedStmt->fetch()) {
            continue;
        }

        insert_status_history($db, $orderId, 'ready', 'system', null, 'no_riders_available_retry');

        create_notification(
            'restaurant',
            (int) $order['restaurant_id'],
            'Still finding a rider',
            "Order {$order['order_code']} is ready but no delivery partner has picked it up yet — we're still trying.",
            'order',
            ['order_id' => $orderId, 'screen' => 'order_detail']
        );

        // No admin id to target individually (recipient_type='admin' has
        // no per-admin routing built anywhere yet) — broadcast to every
        // admin row, same "notify everyone with the role" approach
        // admin/broadcast.php already uses for customers/restaurants.
        $adminIds = $db->query('SELECT id FROM admins')->fetchAll(PDO::FETCH_COLUMN);
        foreach ($adminIds as $adminId) {
            create_notification(
                'admin',
                (int) $adminId,
                'Order stuck — no rider available',
                "Order {$order['order_code']} has had no eligible rider for over "
                    . round($retrySeconds / 60) . " min.",
                'order',
                ['order_id' => $orderId, 'screen' => 'order_detail']
            );
        }
    }
}

/**
 * Opportunistic sweep — expires any offer past its expires_at and moves
 * its order on to the next candidate. Called at the top of every
 * rider-facing dispatch endpoint (see file header) instead of relying on
 * a cron/worker process. Cheap: the idx_assignment_expiry index makes
 * the SELECT a single index range scan, and this only does real work
 * when something has actually expired.
 *
 * Also fires the "Assignment expired" notification (Rider_Deep_Plan.md
 * §23, Assignment category) to the rider whose offer just timed out —
 * this is opportunistic too (fires whenever the next dispatch-adjacent
 * endpoint call happens to sweep it, same as the expiry itself), not a
 * real-time push the instant the timer hits zero.
 */
function expire_stale_offers(PDO $db): void
{
    $stmt = $db->query(
        "SELECT a.id, a.order_id, a.rider_id, o.order_code
         FROM rider_order_assignments a
         JOIN orders o ON o.id = a.order_id
         WHERE a.status = 'offered' AND a.expires_at < NOW()"
    );
    $expired = $stmt->fetchAll();
    if (empty($expired)) {
        return;
    }

    $upd = $db->prepare("UPDATE rider_order_assignments SET status = 'expired', responded_at = NOW() WHERE id = :id");
    foreach ($expired as $row) {
        $upd->execute(['id' => $row['id']]);
        create_notification(
            'rider',
            (int) $row['rider_id'],
            'Delivery offer expired',
            "The offer for order {$row['order_code']} timed out and went to another rider.",
            'order',
            ['order_id' => (int) $row['order_id'], 'screen' => 'order_offer']
        );
        dispatch_next_candidate($db, (int) $row['order_id']);
    }
}
