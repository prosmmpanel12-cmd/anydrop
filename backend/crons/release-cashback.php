<?php
/**
 * POST /crons/release-cashback.php?key=...
 *
 * PENDING_FEATURES_PRIORITY item #23 (Manual Cashback Grants,
 * migration 96) — credits every pending order_cashback_grants row
 * whose release_at has passed into the customer's wallet, via
 * lib/cashback.php's release_due_cashback_grants(). That function
 * already handles one-grant-at-a-time failure isolation; this file is
 * just the scheduled entry point, same shape as every other file in
 * this directory.
 *
 * Idempotent / safe to call on any schedule — a grant is only ever
 * released once (status flips to 'released' inside the same operation
 * that credits the wallet), so re-running this immediately after a
 * successful run finds nothing left to do.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../lib/settings.php';
require_once __DIR__ . '/../lib/cashback.php';

require_cron_key();

header('Content-Type: text/plain; charset=utf-8');

$db = Database::get();
$result = release_due_cashback_grants($db);

echo "Released {$result['released']} cashback grant(s).\n";
if ($result['failed'] > 0) {
    echo "{$result['failed']} grant(s) failed and remain pending for the next run:\n";
    foreach ($result['errors'] as $err) {
        echo "  grant #{$err['grant_id']}: {$err['message']}\n";
    }
}
echo "Done.\n";
