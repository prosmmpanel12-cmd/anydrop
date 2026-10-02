<?php
/**
 * ONE-TIME SCRIPT — bulk_force_deliver_ready_and_ofd_orders.php
 *
 * Run once (CLI: `php bulk_force_deliver_ready_and_ofd_orders.php`, or via
 * browser) to force every order currently sitting at 'ready' or
 * 'out_for_delivery' straight to 'delivered' — WITHOUT checking pickup_otp
 * or delivery_otp — while still running the exact same side-effects a real
 * delivery does:
 *   - status history rows for every status hop skipped
 *   - COD ledger + rider-cash-held entry (record_cod_order_ledger_entry,
 *     record_rider_cod_collected) for COD orders, payment_status -> paid
 *   - rider delivery earning (record_rider_delivery_earning)
 *   - settlement status initialised (initialize_order_settlement_status)
 *   - customer "delivered" notification + rider "earning posted" notification
 *
 * 'ready' orders (rider_id IS NULL) are first auto-assigned to whichever
 * approved, active rider currently has the fewest live orders (no COD-limit /
 * radius / multi-order-cap checks — this is a manual bulk-clear tool, not the
 * live dispatch engine). A rider_order_assignments row is inserted for that
 * pick so the order's history stays consistent with a normal acceptance.
 *
 * 'out_for_delivery' orders already have a rider — they're taken straight
 * to delivered.
 *
 * Idempotent: already-delivered orders are simply not selected. Safe to
 * re-run; the second run will find nothing left to do.
 *
 * PLACE THIS FILE IN: backend/scripts/bulk_force_deliver_ready_and_ofd_orders.php
 * (so its relative require_once paths below resolve correctly), then either
 *   php backend/scripts/bulk_force_deliver_ready_and_ofd_orders.php
 * or open it once in a browser, then DELETE the file afterwards.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../lib/orders.php';
require_once __DIR__ . '/../lib/notifications.php';
require_once __DIR__ . '/../lib/ledger.php';
require_once __DIR__ . '/../lib/rider_ledger.php';
require_once __DIR__ . '/../lib/rider_earnings.php';
require_once __DIR__ . '/../lib/settlement_status.php';

// Allow running from CLI or a plain browser hit. No auth required — this
// is an operator-run maintenance script, not a public API endpoint.
$isCli = (php_sapi_name() === 'cli');
function out(string $line): void
{
    global $isCli;
    echo $line . ($isCli ? PHP_EOL : "<br>\n");
}

$db = Database::get();

/**
 * Pick the approved, active rider with the fewest currently-live orders
 * (rider_assigned / picked_up / out_for_delivery). Ties broken by rider id.
 * Returns null if no eligible rider exists at all.
 */
function pick_least_busy_rider(PDO $db): ?int
{
    $stmt = $db->query(
        "SELECT r.id,
                (SELECT COUNT(*) FROM orders o
                  WHERE o.rider_id = r.id
                    AND o.status IN ('rider_assigned','picked_up','out_for_delivery')) AS active_count
         FROM riders r
         WHERE r.status = 'approved' AND r.is_active = 1 AND r.deleted_at IS NULL
         ORDER BY active_count ASC, r.id ASC
         LIMIT 1"
    );
    $row = $stmt->fetch();
    return $row ? (int) $row['id'] : null;
}

/**
 * Runs every side-effect a real delivery does, for one order + rider,
 * skipping OTP checks entirely. Assumes the order row passed in is the
 * CURRENT row (freshly fetched) and that $riderId is already correct
 * (either the order's existing rider_id for out_for_delivery orders, or
 * the newly-assigned one for ready orders).
 */
function force_deliver(PDO $db, array $order, int $riderId): array
{
    $orderId = (int) $order['id'];

    $db->beginTransaction();

    $isCod = $order['payment_method'] === 'cod';
    $upd = $db->prepare(
        "UPDATE orders
         SET status = 'delivered', delivered_at = NOW()"
        . ($isCod ? ", payment_status = 'paid'" : "")
        . " WHERE id = :id"
    );
    $upd->execute(['id' => $orderId]);

    insert_status_history($db, $orderId, 'delivered', 'rider', $riderId, 'bulk force-deliver script');

    if ($isCod) {
        record_cod_order_ledger_entry($db, $order);
        record_rider_cod_collected($db, $order);
    }

    $earningResult = record_rider_delivery_earning($db, $order);
    initialize_order_settlement_status($orderId);

    $db->commit();

    create_notification(
        'customer',
        (int) $order['customer_id'],
        'Order delivered',
        "Order {$order['order_code']} has been delivered. Enjoy!",
        'order',
        ['order_id' => $orderId, 'screen' => 'order_status']
    );

    create_notification(
        'rider',
        $riderId,
        'Earning posted',
        'You earned ₹' . number_format((float) $earningResult['amount'], 2) . " for order {$order['order_code']}.",
        'payout',
        ['order_id' => $orderId, 'screen' => 'earnings']
    );

    return $earningResult;
}

$deliveredCount = 0;
$skippedCount = 0;

// ---------- Part 1: out_for_delivery orders (already have a rider) ----------
$ofdStmt = $db->query("SELECT * FROM orders WHERE status = 'out_for_delivery'");
$ofdOrders = $ofdStmt->fetchAll();

out('Found ' . count($ofdOrders) . ' order(s) at out_for_delivery.');

foreach ($ofdOrders as $order) {
    $orderId = (int) $order['id'];
    $riderId = (int) $order['rider_id'];

    if ($riderId <= 0) {
        out("  SKIP order #$orderId — out_for_delivery but rider_id missing (data issue, needs manual check).");
        $skippedCount++;
        continue;
    }

    try {
        $earning = force_deliver($db, $order, $riderId);
        out("  Order #$orderId -> delivered (rider #$riderId, earning ₹" . number_format((float) $earning['amount'], 2) . ")");
        $deliveredCount++;
    } catch (Throwable $e) {
        if ($db->inTransaction()) {
            $db->rollBack();
        }
        out("  FAILED order #$orderId: " . $e->getMessage());
        $skippedCount++;
    }
}

// ---------- Part 2: ready orders (need a rider assigned first) ----------
$readyStmt = $db->query("SELECT * FROM orders WHERE status = 'ready'");
$readyOrders = $readyStmt->fetchAll();

out('Found ' . count($readyOrders) . ' order(s) at ready.');

foreach ($readyOrders as $order) {
    $orderId = (int) $order['id'];

    $riderId = pick_least_busy_rider($db);
    if ($riderId === null) {
        out("  SKIP order #$orderId — no approved/active rider available to assign.");
        $skippedCount++;
        continue;
    }

    try {
        $db->beginTransaction();

        $attemptStmt = $db->prepare('SELECT COALESCE(MAX(attempt_no), 0) AS n FROM rider_order_assignments WHERE order_id = :id');
        $attemptStmt->execute(['id' => $orderId]);
        $nextAttempt = (int) $attemptStmt->fetch()['n'] + 1;

        $insAssignment = $db->prepare(
            "INSERT INTO rider_order_assignments (order_id, rider_id, status, attempt_no, expires_at, responded_at)
             VALUES (:order_id, :rider_id, 'accepted', :attempt_no, NOW(), NOW())"
        );
        $insAssignment->execute(['order_id' => $orderId, 'rider_id' => $riderId, 'attempt_no' => $nextAttempt]);

        $updOrder = $db->prepare(
            "UPDATE orders SET rider_id = :rider_id, status = 'rider_assigned'
             WHERE id = :order_id AND status = 'ready' AND rider_id IS NULL"
        );
        $updOrder->execute(['order_id' => $orderId, 'rider_id' => $riderId]);

        if ($updOrder->rowCount() !== 1) {
            $db->rollBack();
            out("  SKIP order #$orderId — no longer 'ready' by the time we tried to assign it.");
            $skippedCount++;
            continue;
        }

        insert_status_history($db, $orderId, 'rider_assigned', 'rider', $riderId, 'bulk force-deliver script (auto-assigned)');
        insert_status_history($db, $orderId, 'picked_up', 'rider', $riderId, 'bulk force-deliver script');
        insert_status_history($db, $orderId, 'out_for_delivery', 'rider', $riderId, 'bulk force-deliver script');

        $db->commit();

        // Re-fetch the order now that rider_id/status changed, for force_deliver().
        $freshStmt = $db->prepare('SELECT * FROM orders WHERE id = :id LIMIT 1');
        $freshStmt->execute(['id' => $orderId]);
        $freshOrder = $freshStmt->fetch();

        $earning = force_deliver($db, $freshOrder, $riderId);
        out("  Order #$orderId -> assigned to rider #$riderId -> delivered (earning ₹" . number_format((float) $earning['amount'], 2) . ")");
        $deliveredCount++;
    } catch (Throwable $e) {
        if ($db->inTransaction()) {
            $db->rollBack();
        }
        out("  FAILED order #$orderId: " . $e->getMessage());
        $skippedCount++;
    }
}

out('');
out("DONE. Delivered: $deliveredCount, Skipped/Failed: $skippedCount");
