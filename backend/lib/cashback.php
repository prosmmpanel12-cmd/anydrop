<?php
/**
 * Manual Cashback Grants — PENDING_FEATURES_PRIORITY item #23,
 * migration 96. App-owner decision (2026-09-21): no automatic % rule.
 * An admin picks a ₹ amount and a release delay per grant; nothing here
 * computes a percentage or fires on its own for every order.
 *
 * Lifecycle: grant_cashback() creates a 'pending' row — no money moves
 * yet. release_due_cashback_grants() (called by
 * crons/release-cashback.php) finds every pending grant whose
 * release_at has passed and calls lib/wallet.php's credit_wallet(...,
 * 'cashback', ...) for each — that existing function is the only place
 * money actually enters a wallet; this file only decides WHEN. Before
 * release, reverse_cashback_grant() lets an admin cancel a grant made
 * in error — since no money has moved yet, reversal is just a status
 * flip, no wallet debit needed.
 *
 * Same "one function everyone calls" convention as lib/wallet.php/
 * lib/refunds.php: nothing outside this file writes to
 * order_cashback_grants directly.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/wallet.php';
require_once __DIR__ . '/audit.php';

if (!function_exists('grant_cashback')) {
    /**
     * Creates a pending grant. Does not touch the wallet — see class
     * kdoc. $releaseAt must be a DATETIME string (admin picks the
     * actual delay in the UI; this function has no built-in "+3 days"
     * default, per the app-owner's own "admin decides" answer covering
     * both the amount and the delay).
     */
    function grant_cashback(
        PDO $db,
        int $customerId,
        float $amount,
        string $reason,
        string $releaseAt,
        int $grantedByAdminId,
        ?int $orderId = null
    ): array {
        if ($amount <= 0) {
            throw new InvalidArgumentException('amount_must_be_positive');
        }
        if (trim($reason) === '') {
            throw new InvalidArgumentException('reason_required');
        }

        $ins = $db->prepare(
            'INSERT INTO order_cashback_grants
                (customer_id, order_id, amount, reason, release_at, granted_by_admin_id)
             VALUES
                (:cid, :oid, :amount, :reason, :release_at, :admin_id)'
        );
        $ins->execute([
            'cid' => $customerId,
            'oid' => $orderId,
            'amount' => $amount,
            'reason' => $reason,
            'release_at' => $releaseAt,
            'admin_id' => $grantedByAdminId,
        ]);
        $grantId = (int) $db->lastInsertId();

        write_audit_log('admin', $grantedByAdminId, 'cashback_granted', [
            'grant_id' => $grantId,
            'customer_id' => $customerId,
            'order_id' => $orderId,
            'amount' => $amount,
            'reason' => $reason,
            'release_at' => $releaseAt,
        ]);

        return ['ok' => true, 'grant_id' => $grantId];
    }
}

if (!function_exists('reverse_cashback_grant')) {
    /**
     * Cancels a still-pending grant before it releases. Refuses
     * (returns ok=false, does not throw — same "expected outcome, not
     * a bug" convention as debit_wallet()'s insufficient_balance) if
     * the grant has already released or was already reversed, since
     * either means there's nothing left to reverse.
     */
    function reverse_cashback_grant(PDO $db, int $grantId, int $adminId, string $reason): array
    {
        $stmt = $db->prepare('SELECT * FROM order_cashback_grants WHERE id = :id LIMIT 1');
        $stmt->execute(['id' => $grantId]);
        $grant = $stmt->fetch();

        if (!$grant) {
            return ['ok' => false, 'error' => 'not_found'];
        }
        if ($grant['status'] !== 'pending') {
            return ['ok' => false, 'error' => 'not_pending', 'status' => $grant['status']];
        }

        $db->prepare(
            "UPDATE order_cashback_grants
             SET status = 'reversed', reversed_by_admin_id = :admin_id, reversed_reason = :reason, reversed_at = NOW()
             WHERE id = :id"
        )->execute(['admin_id' => $adminId, 'reason' => $reason, 'id' => $grantId]);

        write_audit_log('admin', $adminId, 'cashback_grant_reversed', [
            'grant_id' => $grantId,
            'customer_id' => (int) $grant['customer_id'],
            'amount' => (float) $grant['amount'],
            'reason' => $reason,
        ]);

        return ['ok' => true];
    }
}

if (!function_exists('release_due_cashback_grants')) {
    /**
     * Called by crons/release-cashback.php. Credits every pending grant
     * whose release_at has passed, one at a time (each in its own
     * transaction via credit_wallet()'s own $ownTransaction handling —
     * see lib/wallet.php's kdoc) so one bad row can't roll back an
     * otherwise-successful batch. Returns counts, never throws for an
     * individual row's failure (logged into the returned array instead).
     */
    function release_due_cashback_grants(PDO $db): array
    {
        $stmt = $db->prepare(
            "SELECT * FROM order_cashback_grants WHERE status = 'pending' AND release_at <= NOW() ORDER BY id ASC"
        );
        $stmt->execute();
        $dueGrants = $stmt->fetchAll();

        $released = 0;
        $failed = 0;
        $errors = [];

        foreach ($dueGrants as $grant) {
            $grantId = (int) $grant['id'];
            try {
                $result = credit_wallet(
                    $db,
                    (int) $grant['customer_id'],
                    (float) $grant['amount'],
                    'cashback',
                    $grant['order_id'] !== null ? (int) $grant['order_id'] : null,
                    $grant['reason'],
                    'system'
                );

                $db->prepare(
                    "UPDATE order_cashback_grants SET status = 'released', released_txn_id = :txn_id, released_at = NOW() WHERE id = :id"
                )->execute(['txn_id' => $result['txn_id'], 'id' => $grantId]);

                $released++;
            } catch (Throwable $e) {
                $failed++;
                $errors[] = ['grant_id' => $grantId, 'message' => $e->getMessage()];
                // Left as 'pending' — the next cron run retries it rather
                // than silently dropping a grant on a transient failure
                // (e.g. a DB hiccup). A repeatedly-failing row is visible
                // to an admin on the cashback list forever, not lost.
            }
        }

        return ['released' => $released, 'failed' => $failed, 'errors' => $errors];
    }
}
