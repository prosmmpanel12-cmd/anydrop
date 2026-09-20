<?php
/**
 * POST /crons/cleanup-rider-locations.php?key=...
 * (docs/02_API_Contract.md §7 — documented since the API contract was
 * first written, never actually built until now)
 *
 * rider_locations (backend/sql/01_schema.sql §4) is written to on
 * every location ping during an active delivery (see
 * api/v1/rider/location.php) and is a pure audit/history table —
 * nothing currently reads rows older than "the current delivery" (live
 * tracking reads riders.last_lat/lng, the hot-cache columns, not this
 * table). Left alone it grows forever. Deletes anything older than 48
 * hours, per the doc's own spec.
 *
 * Idempotent / safe to call on any schedule.
 *
 * Migration 89 addendum (this session): a flagged row (is_flagged = 1,
 * written by the fraud checks in api/v1/rider/location.php) is kept
 * for 30 days instead of 48 hours — an admin reviewing rider-detail.php
 * days after a flag fired should still find the evidence there, not
 * find it already swept by the very next run of this cron. Unflagged
 * rows keep the original 48-hour retention.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../lib/settings.php';

require_cron_key();

header('Content-Type: text/plain; charset=utf-8');

$db = Database::get();

$stmt = $db->prepare(
    "DELETE FROM rider_locations WHERE is_flagged = 0 AND recorded_at < (NOW() - INTERVAL 48 HOUR)"
);
$stmt->execute();
$deleted = $stmt->rowCount();

$stmtFlagged = $db->prepare(
    "DELETE FROM rider_locations WHERE is_flagged = 1 AND recorded_at < (NOW() - INTERVAL 30 DAY)"
);
$stmtFlagged->execute();
$deletedFlagged = $stmtFlagged->rowCount();

echo "Deleted $deleted unflagged rider_locations row(s) older than 48 hours.\n";
echo "Deleted $deletedFlagged flagged rider_locations row(s) older than 30 days.\n";
echo "Done.\n";
