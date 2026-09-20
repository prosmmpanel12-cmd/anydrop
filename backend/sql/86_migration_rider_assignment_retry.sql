-- ============================================================
-- Anydrop — Migration 86: Rider assignment retry interval
--
-- App-owner ask, 2026-09-12: if a 'ready' order had zero eligible
-- riders when it was first dispatched (everyone offline/out of
-- range/over their COD limit), retry it automatically every 5 minutes
-- instead of leaving it stuck until a brand-new order happens to
-- re-trigger dispatch for that restaurant. See lib/dispatch.php's
-- retry_unassigned_orders(), piggybacked on the rider app's own
-- orders-available.php poll (no cron/worker on this hosting — same
-- "opportunistic sweep" pattern expire_stale_offers() already uses).
--
-- Uses ON DUPLICATE KEY UPDATE `key` = `key` (deliberate no-op on
-- conflict) — same convention as migration 72's own settings INSERT —
-- so re-running this file never clobbers an admin's own later edit to
-- the value.
-- ============================================================

INSERT INTO app_settings (`key`, `value`, description)
VALUES
    ('rider_assignment_retry_seconds', '300', 'Seconds to wait before retrying dispatch on a ready order that had zero eligible riders, and before alerting the restaurant + admin that it is still unassigned.')
ON DUPLICATE KEY UPDATE `key` = `key`;
