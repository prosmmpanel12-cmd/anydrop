<?php
/**
 * POST /api/v1/rider/location.php
 * Auth: Rider token
 * Request: { "lat": <float>, "lng": <float>, "order_id": <int> (optional),
 *            "speed_kmh": <float> (optional) }
 * Response: { "ok": true }
 *
 * Phase 3 (R2.3, docs/rider/83_Plan_Phase3...) — writes
 * riders.last_lat/last_lng/last_location_at. Called by the app on
 * foreground + on a poll interval while the dashboard's online switch
 * is on (see that doc's "open question" re: interval — Android side
 * owns the actual timing, this endpoint just accepts whatever it's sent).
 *
 * Phase 3 R4 (deep-plan §12-13, this session) extends this same
 * endpoint rather than adding a second one: when the caller supplies
 * `order_id`, and that order both belongs to this rider AND is in an
 * active-delivery status, this endpoint ALSO inserts into
 * `rider_locations` (the audit/history table location.php's own kdoc
 * previously flagged as "a natural extension once R3 has an
 * active-delivery concept for it to attach to" — R3/R4 now do). Every
 * other call shape (no order_id, or an order_id that fails validation)
 * behaves exactly as before: only the `riders.last_lat/last_lng` hot
 * cache is touched, silently, no error surfaced for a stale/foreign/
 * completed order_id — the app may still be sending its last known
 * order_id for a brief window right after delivery completes, and
 * that's expected, not a client bug worth failing the ping over.
 *
 * order_id validation is deliberately silent-fail (not respond_error)
 * for exactly this reason: a location ping is best-effort telemetry,
 * never something the app needs to react to. The one thing this
 * endpoint must never do is let the client dictate an arbitrary
 * rider_id/order_id pair into rider_locations (deep-plan §13: "Never
 * trust the client to write arbitrary rider/order combinations") — so
 * order_id is only trusted after an explicit ownership+status check
 * against the DB, never taken at face value.
 *
 * 2026-09-21 (migration 89, PENDING_FEATURES_PRIORITY item #4): every
 * audit-table ping is also compared against the rider's previous stored
 * position (riders.last_lat/lng/last_location_at, read before this
 * request overwrites it) by lib/rider_location_flags.php. A ping implying
 * an impossible speed, or a very large straight-line jump, is stored
 * with rider_locations.is_flagged = 1 and a flag_reason. FLAG-ONLY: the
 * ping is recorded exactly as before, the response is unchanged, and
 * the rider is never told. A flagged row is kept 30 days by
 * crons/cleanup-rider-locations.php and shown in admin/rider-detail.php.
 * If migration 89 has not been run yet, a flagged insert falls back to
 * the plain insert so the ping itself is never lost.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/rider_location_flags.php';

header('Access-Control-Allow-Origin: *');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    respond_error('method_not_allowed', 405);
}

$owner = require_auth('rider');
$riderId = (int) $owner['owner_id'];

$body = get_json_body();
require_fields($body, ['lat', 'lng']);

if (!is_numeric($body['lat']) || !is_numeric($body['lng'])) {
    respond_error('validation_error', 422, ['fields' => ['lat', 'lng']]);
}

$lat = (float) $body['lat'];
$lng = (float) $body['lng'];

if ($lat < -90 || $lat > 90 || $lng < -180 || $lng > 180) {
    respond_error('validation_error', 422, ['fields' => ['lat', 'lng']]);
}

// speed_kmh is optional and purely informational (rider_locations.speed_kmh
// is nullable) — accept anything numeric, silently drop anything else
// rather than failing a best-effort telemetry ping over it.
$speedKmh = null;
if (isset($body['speed_kmh']) && is_numeric($body['speed_kmh'])) {
    $speedKmh = (float) $body['speed_kmh'];
}

$db = Database::get();

$orderId = isset($body['order_id']) ? (int) $body['order_id'] : 0;

// Previous stored position, read BEFORE the hot-cache UPDATE below
// overwrites it — the baseline for the fraud-flag checks (migration 89,
// see lib/rider_location_flags.php). Only needed when this ping may end
// up on the audit table, so skipped for plain idle pings. Best-effort:
// any failure just means "no baseline", never a failed ping.
$prevPosition = null;
if ($orderId > 0) {
    try {
        $prevStmt = $db->prepare(
            'SELECT last_lat, last_lng, TIMESTAMPDIFF(SECOND, last_location_at, NOW()) AS age_sec
             FROM riders WHERE id = :id LIMIT 1'
        );
        $prevStmt->execute(['id' => $riderId]);
        $prevRow = $prevStmt->fetch();
        if ($prevRow) {
            $prevPosition = [
                'last_lat' => $prevRow['last_lat'] !== null ? (float) $prevRow['last_lat'] : null,
                'last_lng' => $prevRow['last_lng'] !== null ? (float) $prevRow['last_lng'] : null,
                'age_sec'  => $prevRow['age_sec'] !== null ? (int) $prevRow['age_sec'] : null,
            ];
        }
    } catch (Throwable $e) {
        $prevPosition = null;
    }
}

$upd = $db->prepare(
    'UPDATE riders SET last_lat = :lat, last_lng = :lng, last_location_at = NOW() WHERE id = :id'
);
$upd->execute(['lat' => $lat, 'lng' => $lng, 'id' => $riderId]);

// Active-delivery audit trail — only when order_id is supplied AND
// checks out as this rider's own order in a status where a customer
// could plausibly be watching a live position. Anything else (missing,
// foreign, wrong status) is a silent no-op on this half of the write —
// see kdoc above for why that's intentional rather than an error.
if ($orderId > 0) {
    $activeStatuses = ['rider_assigned', 'picked_up', 'out_for_delivery'];
    $placeholders = implode(',', array_fill(0, count($activeStatuses), '?'));
    $chk = $db->prepare(
        "SELECT id FROM orders WHERE id = ? AND rider_id = ? AND status IN ($placeholders) LIMIT 1"
    );
    $chk->execute(array_merge([$orderId, $riderId], $activeStatuses));
    if ($chk->fetch()) {
        $insertParams = [
            'rider_id' => $riderId,
            'order_id' => $orderId,
            'lat' => $lat,
            'lng' => $lng,
            'speed_kmh' => $speedKmh,
        ];

        // Fraud flag (item #4 / migration 89). Flag-only: the ping is
        // recorded either way and the rider is never told. A failure in
        // the decision itself is treated as "not flagged".
        $flagReason = null;
        try {
            $flagReason = rider_location_flag_reason($prevPosition, $lat, $lng);
        } catch (Throwable $e) {
            $flagReason = null;
        }

        $inserted = false;
        if ($flagReason !== null) {
            // Only a flagged ping touches the migration-89 columns, so an
            // unflagged ping (nearly all of them) keeps working even if
            // this code is ever deployed before the migration is run.
            // If the columns are missing this throws; fall through to the
            // plain insert below rather than losing the ping itself.
            try {
                $insFlagged = $db->prepare(
                    'INSERT INTO rider_locations (rider_id, order_id, latitude, longitude, speed_kmh, is_flagged, flag_reason, recorded_at)
                     VALUES (:rider_id, :order_id, :lat, :lng, :speed_kmh, 1, :flag_reason, NOW())'
                );
                $insFlagged->execute($insertParams + ['flag_reason' => $flagReason]);
                $inserted = true;
            } catch (Throwable $e) {
                $inserted = false;
            }
        }

        if (!$inserted) {
            $ins = $db->prepare(
                'INSERT INTO rider_locations (rider_id, order_id, latitude, longitude, speed_kmh, recorded_at)
                 VALUES (:rider_id, :order_id, :lat, :lng, :speed_kmh, NOW())'
            );
            $ins->execute($insertParams);
        }
    }
}

respond_ok(['ok' => true]);
