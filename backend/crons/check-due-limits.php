<?php
/**
 * POST /crons/check-due-limits.php?key=...
 * (docs/02_API_Contract.md §7 — documented since the API contract was
 * first written, never actually built until now)
 *
 * Scans restaurants where current_due has crossed restaurant_due_limit
 * and suspends them, with a warning notification — same idea
 * lib/orders.php's own inline check already enforces at order-creation
 * time (`current_due >= restaurant_due_limit` blocks new orders with
 * restaurant_unavailable), but that only ever stops NEW orders; nothing
 * proactively flips status='suspended' or tells the restaurant why.
 * This closes that gap on a schedule instead of only reactively.
 *
 * SIGN CONVENTION NOTE (see lib/ledger.php's 2026-09-12 header comment):
 * current_due is signed — negative = admin owes restaurant (the normal
 * state), positive = admin has genuinely overpaid them. A restaurant
 * never legitimately "owes" admin under this platform's cash model
 * (COD and online cash both land with admin first), so a due LIMIT
 * only makes sense against the positive/overpayment direction — this
 * mirrors the ledger fix's own reasoning, not lib/orders.php's existing
 * `current_due >= $dueLimit` check, which predates that fix and reads
 * oddly now that current_due is normally negative (0 >= a positive
 * dueLimit is never true for a restaurant in the normal negative
 * state, so that check has been effectively a no-op since the ledger
 * fix — flagging this here since fixing lib/orders.php's own check is
 * a separate, deliberate decision, not bundled into this cron).
 *
 * Idempotent — re-suspending an already-suspended restaurant just skips
 * it (WHERE status != 'suspended'), so safe to call on any schedule.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../lib/settings.php';
require_once __DIR__ . '/../lib/notifications.php';

require_cron_key();

header('Content-Type: text/plain; charset=utf-8');

$db = Database::get();
$dueLimit = (float) get_setting('restaurant_due_limit', 2000);

$stmt = $db->prepare(
    "SELECT id, name, current_due FROM restaurants
     WHERE deleted_at IS NULL AND status != 'suspended' AND current_due >= :limit"
);
$stmt->execute(['limit' => $dueLimit]);
$overLimit = $stmt->fetchAll();

if (empty($overLimit)) {
    echo "No restaurants over the due limit (₹" . number_format($dueLimit, 2) . "). Nothing to do.\n";
    exit;
}

foreach ($overLimit as $r) {
    $db->prepare("UPDATE restaurants SET status = 'suspended', rejection_reason = :r WHERE id = :id")
        ->execute([
            'r' => 'Auto-suspended: outstanding balance ₹' . number_format((float) $r['current_due'], 2)
                . ' reached the due limit (₹' . number_format($dueLimit, 2) . ')',
            'id' => $r['id'],
        ]);

    create_notification(
        'restaurant',
        (int) $r['id'],
        'Account suspended — balance limit reached',
        'Your outstanding balance (₹' . number_format((float) $r['current_due'], 2) . ') has reached the platform limit. '
            . 'Please settle with admin to be reactivated.',
        'system'
    );

    echo "Suspended restaurant #{$r['id']} ({$r['name']}) — current_due ₹"
        . number_format((float) $r['current_due'], 2) . "\n";
}

echo "\nDone. " . count($overLimit) . " restaurant(s) suspended.\n";
