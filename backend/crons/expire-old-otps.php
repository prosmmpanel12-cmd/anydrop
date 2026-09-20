<?php
/**
 * POST /crons/expire-old-otps.php?key=...
 * (docs/02_API_Contract.md §7 — documented since the API contract was
 * first written, never actually built until now)
 *
 * email_otps (customer/rider/restaurant email login OTP, backend/sql/
 * 01_schema.sql §10) has no cleanup anywhere — every code ever issued
 * stays in the table forever, used or not, expired or not. This:
 *   1. Deletes rows that are both expired (expires_at < NOW()) AND
 *      already used (is_used = 1) — safe to remove outright, nothing
 *      ever needs to look at a spent, expired code again.
 *   2. For rows that expired but were NEVER used (a real customer/
 *      rider/restaurant who requested a code and never entered it) —
 *      does NOT delete these outright since email_otp_logs (migration
 *      67) may reference them for delivery-audit purposes; instead
 *      only clears attempts back to 0 is NOT done either, since a
 *      stale unused code past its own expires_at is already rejected
 *      by the verify endpoint's own expiry check regardless of this
 *      cron running — this step only prunes ones older than 24h so
 *      the table doesn't grow forever, past the point any audit trail
 *      value remains.
 *
 * Idempotent / safe to call on any schedule — every DELETE is scoped
 * to rows that are already unusable (expired), never anything a
 * pending verify attempt could still need.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../lib/settings.php';

require_cron_key();

header('Content-Type: text/plain; charset=utf-8');

$db = Database::get();

$usedStmt = $db->prepare('DELETE FROM email_otps WHERE is_used = 1 AND expires_at < NOW()');
$usedStmt->execute();
$usedDeleted = $usedStmt->rowCount();

$staleStmt = $db->prepare('DELETE FROM email_otps WHERE is_used = 0 AND expires_at < (NOW() - INTERVAL 24 HOUR)');
$staleStmt->execute();
$staleDeleted = $staleStmt->rowCount();

echo "Deleted $usedDeleted used+expired OTP row(s).\n";
echo "Deleted $staleDeleted unused OTP row(s) more than 24h past expiry.\n";
echo "Done.\n";
