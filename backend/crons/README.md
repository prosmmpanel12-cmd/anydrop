# Anydrop — crons/

Scripts here are meant to be **run repeatedly** — either pinged by a
free external scheduler (e.g. cron-job.org) since this hosting has no
real background worker, or triggered opportunistically from inside a
real request (see each file's own kdoc for which applies).

One-time, destructive, or manual/test-only scripts do **NOT** live
here — those stay in `../scripts/` (seed scripts, backfills you run
once after a specific migration, `reset-orders.php`, diagnostics).
The test is simple: would running this again in 5 minutes be safe and
useful, or would it re-do/undo something that should only happen once?
Safe+useful → `crons/`. Once → `scripts/`.

All endpoints here require `?key=<cron_secret_key>` (see
`lib/settings.php`'s `require_cron_key()`) — the value lives in the
`app_settings` table (`cron_secret_key` row), not hardcoded. **Change
it from the seeded `CHANGE_ME_SECRET` placeholder before relying on
any of these** — `require_cron_key()` refuses to run at all while it's
still the default, specifically so a forgotten default can't sit open.

## Files

| File | Suggested schedule | What it does |
|---|---|---|
| `dispatch-retry.php` | every 5 min | Retries a 'ready' order that had zero eligible riders; alerts restaurant+admin if still stuck. Backup only — the same retry already piggybacks on every rider's `orders-available.php` poll (`lib/dispatch.php`'s `retry_unassigned_orders()`), so this only matters when literally no rider is polling. |
| `check-due-limits.php` | every 15–30 min | Suspends a restaurant whose `current_due` has crossed `restaurant_due_limit`, with a notification. |
| `expire-old-otps.php` | daily | Prunes stale `email_otps` rows (used+expired outright, unused ones past 24h). |
| `cleanup-rider-locations.php` | daily | Deletes `rider_locations` rows older than 48h — pure audit table, nothing reads old rows. |
| `release-cashback.php` | every 15–30 min | Credits every pending `order_cashback_grants` row whose `release_at` has passed into the customer's wallet (migration 96, item #23). |
| `auto-update-bestseller-discount.php` | manual / on-demand | Demo-data refresher (bestseller/discount/spicy/kids/offers/tags) — moved here from `scripts/` since it's explicitly "safe to run repeatedly", not because it needs a fixed schedule. Gated by `?key=SEED_ME` (a separate, simpler gate than `require_cron_key()` — this one's a demo-data tool, not a production cron, see its own header). |
| `backfill-address-areas.php` | manual / on-demand | Re-resolves `customer_addresses.area_id` for rows that couldn't resolve last time (e.g. after adding new `service_areas`). Moved here for the same "safe to run repeatedly" reason as above — CLI-only (`--force` flag), no `?key=` gate needed since it's not a public URL trigger. |

## Adding a new one

1. `require_once __DIR__ . '/../config/database.php';` +
   `__DIR__ . '/../lib/settings.php';`
2. Call `require_cron_key();` before anything else (unless the file
   has its own explicit reason not to — see the two demo/manual tools
   above).
3. Keep it idempotent — assume it'll be hit more often than its
   "suggested schedule", not exactly on the dot.
4. Add a row to the table above.
