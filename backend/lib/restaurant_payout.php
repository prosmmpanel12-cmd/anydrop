<?php
/**
 * Anydrop — Restaurant Self-Service Payout Requests (PENDING_FEATURES_
 * PRIORITY item #26, migration 97). App-owner decision, 2026-09-22:
 * FREEZE model — amount is snapshotted at request time from
 * restaurants.current_due and never changes afterward, same
 * up-front-fixed-amount user experience as lib/rider_payout.php's
 * request_rider_payout(), even though the underlying mechanics differ
 * (see migration 97's own header for why current_due can't be debited
 * the way earnings_balance is).
 *
 * Three entry points that touch this table:
 *   - request_restaurant_payout(): creates the row. Never writes to
 *     restaurant_due_ledger — current_due is read, not moved.
 *   - approve_restaurant_payout_request(): pure status flip, not money
 *     movement (same reasoning approve_rider_payout_request() gives).
 *   - complete_restaurant_payout_request(): the ONLY place money
 *     actually moves — it calls lib/ledger.php's existing
 *     record_settlement() (direction='admin_to_restaurant'), the exact
 *     same write path admin/settlements.php's manual "Pay Now" already
 *     uses. This function does not reimplement that logic; it just
 *     supplies the frozen amount and records which request the
 *     resulting restaurant_payments row satisfies.
 *   - reject_restaurant_payout_request(): pure status flip — since
 *     current_due was never touched at request time, there is nothing
 *     to reverse (unlike reject_rider_payout_request(), which must
 *     credit back the up-front hold).
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/audit.php';
require_once __DIR__ . '/notifications.php';
require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/ledger.php';

if (!function_exists('restaurant_payout_min_amount')) {
    function restaurant_payout_min_amount(): float
    {
        return max(0.0, (float) get_setting('restaurant_payout_min_amount', 500));
    }
}

if (!function_exists('get_restaurant_payout_eligibility')) {
    /**
     * What the restaurant-app screen needs to decide whether to show
     * the "Request Payout" button at all and what to pre-fill: the
     * current_due-derived payable amount (0 if current_due isn't
     * negative — nothing owed), the minimum, and whether an open
     * (requested/approved) request already exists (only one at a time,
     * see migration 97's header).
     */
    function get_restaurant_payout_eligibility(PDO $db, int $restaurantId): array
    {
        $stmt = $db->prepare('SELECT current_due FROM restaurants WHERE id = :id LIMIT 1');
        $stmt->execute(['id' => $restaurantId]);
        $row = $stmt->fetch();
        $currentDue = $row !== false ? (float) $row['current_due'] : 0.0;
        $payable = $currentDue < 0 ? round(-$currentDue, 2) : 0.0;

        $openStmt = $db->prepare(
            "SELECT id, amount, status FROM restaurant_payout_requests
             WHERE restaurant_id = :rid AND status IN ('requested','approved') LIMIT 1"
        );
        $openStmt->execute(['rid' => $restaurantId]);
        $openRequest = $openStmt->fetch() ?: null;

        return [
            'payable_amount' => $payable,
            'minimum_amount' => restaurant_payout_min_amount(),
            'has_open_request' => $openRequest !== null,
            'open_request' => $openRequest !== null ? [
                'id' => (int) $openRequest['id'],
                'amount' => (float) $openRequest['amount'],
                'status' => $openRequest['status'],
            ] : null,
        ];
    }
}

if (!function_exists('request_restaurant_payout')) {
    /**
     * The only entry point that creates a restaurant_payout_requests
     * row. Locks the restaurant row (FOR UPDATE, same as
     * request_rider_payout()'s balance lock) purely to make the
     * open-request check + current_due read atomic against a
     * concurrent request from the same restaurant — it does NOT write
     * to restaurants or restaurant_due_ledger, since current_due is not
     * debited at request time (see class kdoc / migration 97 header).
     *
     * Bank details are read from restaurant_bank_details and copied in
     * as an immutable snapshot — same reasoning
     * request_rider_payout()'s caller copies rider_bank_details.
     * Returns ['ok' => false, 'error' => ...] for every ordinary
     * refusal case; never throws for one.
     */
    function request_restaurant_payout(PDO $db, int $restaurantId): array
    {
        $ownTransaction = !$db->inTransaction();
        if ($ownTransaction) {
            $db->beginTransaction();
        }

        try {
            $lockStmt = $db->prepare('SELECT current_due FROM restaurants WHERE id = :id FOR UPDATE');
            $lockStmt->execute(['id' => $restaurantId]);
            $restaurantRow = $lockStmt->fetch();
            $currentDue = $restaurantRow !== false ? (float) $restaurantRow['current_due'] : 0.0;

            $openStmt = $db->prepare(
                "SELECT id FROM restaurant_payout_requests
                 WHERE restaurant_id = :rid AND status IN ('requested','approved') LIMIT 1"
            );
            $openStmt->execute(['rid' => $restaurantId]);
            if ($openStmt->fetch()) {
                if ($ownTransaction) {
                    $db->rollBack();
                }
                return ['ok' => false, 'error' => 'request_already_open'];
            }

            $amount = round(-$currentDue, 2);
            if ($amount <= 0) {
                if ($ownTransaction) {
                    $db->rollBack();
                }
                return ['ok' => false, 'error' => 'nothing_due'];
            }
            $minAmount = restaurant_payout_min_amount();
            if ($minAmount > 0 && $amount < $minAmount) {
                if ($ownTransaction) {
                    $db->rollBack();
                }
                return ['ok' => false, 'error' => 'below_minimum_amount', 'minimum' => $minAmount, 'available' => $amount];
            }

            $bankStmt = $db->prepare('SELECT * FROM restaurant_bank_details WHERE restaurant_id = :rid LIMIT 1');
            $bankStmt->execute(['rid' => $restaurantId]);
            $bank = $bankStmt->fetch();
            if (!$bank) {
                if ($ownTransaction) {
                    $db->rollBack();
                }
                return ['ok' => false, 'error' => 'no_bank_details'];
            }

            $ins = $db->prepare(
                'INSERT INTO restaurant_payout_requests
                    (restaurant_id, amount, current_due_snapshot, account_holder_name, bank_name, account_number, ifsc_code, upi_id, status)
                 VALUES
                    (:rid, :amount, :due, :holder, :bank, :acc, :ifsc, :upi, \'requested\')'
            );
            $ins->execute([
                'rid' => $restaurantId,
                'amount' => $amount,
                'due' => $currentDue,
                'holder' => $bank['account_holder_name'],
                'bank' => $bank['bank_name'],
                'acc' => $bank['account_number'],
                'ifsc' => $bank['ifsc_code'],
                'upi' => $bank['upi_id'],
            ]);
            $requestId = (int) $db->lastInsertId();

            write_audit_log('restaurant', $restaurantId, 'restaurant_payout_requested', [
                'request_id' => $requestId,
                'amount' => $amount,
                'current_due_snapshot' => $currentDue,
            ]);

            if ($ownTransaction) {
                $db->commit();
            }
            return ['ok' => true, 'request_id' => $requestId, 'amount' => $amount];
        } catch (Throwable $e) {
            if ($ownTransaction) {
                $db->rollBack();
            }
            throw $e;
        }
    }
}

if (!function_exists('list_restaurant_payout_requests_for_restaurant')) {
    function list_restaurant_payout_requests_for_restaurant(PDO $db, int $restaurantId, int $limit = 50): array
    {
        $stmt = $db->prepare(
            'SELECT * FROM restaurant_payout_requests WHERE restaurant_id = :rid ORDER BY id DESC LIMIT :lim'
        );
        $stmt->bindValue(':rid', $restaurantId, PDO::PARAM_INT);
        $stmt->bindValue(':lim', $limit, PDO::PARAM_INT);
        $stmt->execute();
        return $stmt->fetchAll();
    }
}

if (!function_exists('admin_list_restaurant_payout_requests')) {
    /** @param string|null $statusFilter One status, or null for everything not yet terminal. */
    function admin_list_restaurant_payout_requests(PDO $db, ?string $statusFilter = null): array
    {
        if ($statusFilter !== null) {
            $stmt = $db->prepare(
                'SELECT p.*, r.name AS restaurant_name, r.owner_mobile AS restaurant_mobile
                 FROM restaurant_payout_requests p
                 JOIN restaurants r ON r.id = p.restaurant_id
                 WHERE p.status = :status
                 ORDER BY p.requested_at ASC'
            );
            $stmt->execute(['status' => $statusFilter]);
        } else {
            $stmt = $db->query(
                "SELECT p.*, r.name AS restaurant_name, r.owner_mobile AS restaurant_mobile
                 FROM restaurant_payout_requests p
                 JOIN restaurants r ON r.id = p.restaurant_id
                 WHERE p.status IN ('requested','approved')
                 ORDER BY p.requested_at ASC"
            );
        }
        return $stmt->fetchAll();
    }
}

if (!function_exists('approve_restaurant_payout_request')) {
    function approve_restaurant_payout_request(PDO $db, int $requestId, int $adminId): array
    {
        $stmt = $db->prepare("SELECT * FROM restaurant_payout_requests WHERE id = :id AND status = 'requested' LIMIT 1");
        $stmt->execute(['id' => $requestId]);
        $p = $stmt->fetch();
        if (!$p) {
            return ['ok' => false, 'error' => 'not_found_or_wrong_state'];
        }

        $upd = $db->prepare(
            "UPDATE restaurant_payout_requests SET status = 'approved', approved_at = NOW(), admin_id = :aid WHERE id = :id AND status = 'requested'"
        );
        $upd->execute(['aid' => $adminId, 'id' => $requestId]);
        if ($upd->rowCount() === 0) {
            return ['ok' => false, 'error' => 'not_found_or_wrong_state'];
        }

        write_audit_log('admin', $adminId, 'restaurant_payout_approved', [
            'request_id' => $requestId, 'restaurant_id' => (int) $p['restaurant_id'], 'amount' => (float) $p['amount'],
        ]);

        create_notification(
            'restaurant', (int) $p['restaurant_id'], 'Payout approved',
            'Your payout request of ₹' . $p['amount'] . ' has been approved and will be paid out shortly.',
            'payout', ['request_id' => $requestId, 'screen' => 'settlements']
        );

        return ['ok' => true];
    }
}

if (!function_exists('complete_restaurant_payout_request')) {
    /**
     * Only entry point that moves money. Calls lib/ledger.php's
     * existing record_settlement() with this request's FROZEN amount
     * (not a fresh current_due read — that's the entire point of the
     * freeze model) and direction='admin_to_restaurant', the exact same
     * write admin/settlements.php's manual Pay Now button already
     * performs. $utrNumber/$screenshotUrl/$remarks are passed straight
     * through to record_settlement(), same fields that flow already
     * captures.
     */
    function complete_restaurant_payout_request(
        PDO $db,
        int $requestId,
        int $adminId,
        ?string $utrNumber,
        ?string $screenshotUrl,
        ?string $remarks
    ): array {
        $stmt = $db->prepare("SELECT * FROM restaurant_payout_requests WHERE id = :id AND status = 'approved' LIMIT 1");
        $stmt->execute(['id' => $requestId]);
        $p = $stmt->fetch();
        if (!$p) {
            return ['ok' => false, 'error' => 'not_found_or_wrong_state'];
        }

        $ownTransaction = !$db->inTransaction();
        if ($ownTransaction) {
            $db->beginTransaction();
        }

        try {
            $paymentId = record_settlement(
                $db,
                (int) $p['restaurant_id'],
                'admin_to_restaurant',
                (float) $p['amount'],
                $adminId,
                $utrNumber,
                $screenshotUrl,
                $remarks !== null ? $remarks : ('Self-service payout request #' . $requestId),
                date('Y-m-d')
            );

            $upd = $db->prepare(
                "UPDATE restaurant_payout_requests SET status = 'completed', completed_at = NOW(), admin_id = :aid, settlement_payment_id = :pid WHERE id = :id AND status = 'approved'"
            );
            $upd->execute(['aid' => $adminId, 'pid' => $paymentId, 'id' => $requestId]);
            if ($upd->rowCount() === 0) {
                if ($ownTransaction) {
                    $db->rollBack();
                }
                return ['ok' => false, 'error' => 'not_found_or_wrong_state'];
            }

            write_audit_log('admin', $adminId, 'restaurant_payout_completed', [
                'request_id' => $requestId,
                'restaurant_id' => (int) $p['restaurant_id'],
                'amount' => (float) $p['amount'],
                'settlement_payment_id' => $paymentId,
            ]);

            // record_settlement() itself does not notify (settlements.php's
            // manual Pay Now flow has never sent one) — this is a genuinely
            // new notification path for money the restaurant explicitly
            // asked for, so it gets one, same reasoning the rider flow's
            // completion notification uses.
            create_notification(
                'restaurant', (int) $p['restaurant_id'], 'Payout completed',
                'Your payout of ₹' . $p['amount'] . ' has been sent.',
                'payout', ['request_id' => $requestId, 'screen' => 'settlements']
            );

            if ($ownTransaction) {
                $db->commit();
            }
            return ['ok' => true, 'settlement_payment_id' => $paymentId];
        } catch (Throwable $e) {
            if ($ownTransaction) {
                $db->rollBack();
            }
            throw $e;
        }
    }
}

if (!function_exists('reject_restaurant_payout_request')) {
    /**
     * Valid from 'requested' or 'approved' only — not 'completed'
     * (money has already moved by then). Unlike
     * reject_rider_payout_request(), there is no balance to credit
     * back: current_due was never touched at request time, so rejecting
     * simply leaves it exactly as it already was.
     */
    function reject_restaurant_payout_request(PDO $db, int $requestId, int $adminId, string $reason): array
    {
        if (trim($reason) === '') {
            return ['ok' => false, 'error' => 'reason_required'];
        }

        $stmt = $db->prepare("SELECT * FROM restaurant_payout_requests WHERE id = :id AND status IN ('requested','approved') LIMIT 1");
        $stmt->execute(['id' => $requestId]);
        $p = $stmt->fetch();
        if (!$p) {
            return ['ok' => false, 'error' => 'not_found_or_wrong_state'];
        }

        $upd = $db->prepare(
            "UPDATE restaurant_payout_requests SET status = 'rejected', rejected_at = NOW(), admin_id = :aid, reject_reason = :reason WHERE id = :id AND status IN ('requested','approved')"
        );
        $upd->execute(['aid' => $adminId, 'reason' => trim($reason), 'id' => $requestId]);
        if ($upd->rowCount() === 0) {
            return ['ok' => false, 'error' => 'not_found_or_wrong_state'];
        }

        write_audit_log('admin', $adminId, 'restaurant_payout_rejected', [
            'request_id' => $requestId, 'restaurant_id' => (int) $p['restaurant_id'], 'amount' => (float) $p['amount'], 'reason' => $reason,
        ]);

        create_notification(
            'restaurant', (int) $p['restaurant_id'], 'Payout rejected',
            'Your payout request of ₹' . $p['amount'] . ' was rejected: ' . trim($reason) . '. You can submit a new request any time.',
            'payout', ['request_id' => $requestId, 'screen' => 'settlements']
        );

        return ['ok' => true];
    }
}
