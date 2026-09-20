# Handover — 2026-09-12 (part 2): Public Browse-Endpoint Rate Limiting

## Session trigger
Continuing the security-audit pass. Item #4 (rider fraud controls) is done
(see part 1 handover). Of item #3's five remaining pieces, general rate
limiting on public browse endpoints (search, restaurant listings) was
flagged as the smallest, most self-contained — no protocol decision needed,
unlike HMAC signing or cert pinning — so picked it up next rather than
opening a fresh scoping conversation for the others.

## What's DONE this session

### New rate limiter, not a reuse of the existing signup one
`lib/rate_limit.php` (signup rate limiting) logs one row per attempt and
counts with `COUNT(*)` over a rolling window — fine at auth-endpoint volume,
wrong for `search`/`restaurants` list: a normal session calls these dozens
of times, and a scraper flooding the endpoint would flood that table right
along with it. Built a separate bucketed limiter instead:

- **Migration 90** — `public_rate_limit_buckets` table: one row per
  `(ip_address, endpoint, window_start)`, upserted with
  `INSERT ... ON DUPLICATE KEY UPDATE request_count = request_count + 1`.
  Table size is bounded by unique IPs × endpoints × live windows, not by
  request count. Fixed (not sliding) windows — same "simple over
  sophisticated" choice this codebase already makes for its other rate
  limiters; a request straddling a window boundary can momentarily allow
  close to 2x the configured limit, acceptable for an anti-scraping/DoS
  backstop.
- Two new `app_settings` (seeded, same convention as migration 85):
  `public_rate_limit_max_requests` (default 60) and
  `public_rate_limit_window_seconds` (default 60). Set the max to 0 or
  negative to disable entirely.
- **`backend/lib/rate_limit_public.php`** — `rate_limit_check_public(string
  $endpoint)`, called before any other work in each endpoint (same placement
  convention as `rider-signup.php`'s `rate_limit_check_signup()`). IP-only,
  matching every other limiter in this codebase (an account is free to
  create; IP is the layer that costs an abuser something) — this sits as a
  second layer on top of the customer-token auth both endpoints already
  require, not a replacement for it.
- Wired into `backend/api/v1/search/search.php` (`'search'`) and
  `backend/api/v1/restaurants/list.php` (`'restaurants_list'`) — separate
  budgets, one endpoint hitting its limit doesn't affect the other.
- Over-limit response: `429 rate_limited` with `retry_after_seconds` — same
  shape/code already reserved in `docs/02_API_Contract.md`'s error table.

### Cleanup cron
`backend/crons/cleanup-rate-limit-buckets.php` — deletes bucket rows older
than 24 hours (generous headroom over the default 60s window). Documented
in `docs/02_API_Contract.md` §7 alongside the existing pseudo-cron list.

### Small correction to last session's work
Migration 89's fraud-flagged `rider_locations` rows were about to get swept
by the existing `cleanup-rider-locations.php` cron's blanket 48-hour
deletion before an admin would realistically review them. Fixed:
unflagged rows still go at 48 hours, flagged rows now get 30 days.
`docs/02_API_Contract.md`'s cron description updated to match.

## Files changed
- `backend/sql/90_migration_public_rate_limit_buckets.sql` (new)
- `backend/lib/rate_limit_public.php` (new)
- `backend/crons/cleanup-rate-limit-buckets.php` (new)
- `backend/api/v1/search/search.php`
- `backend/api/v1/restaurants/list.php`
- `backend/crons/cleanup-rider-locations.php` (retention fix, see above)
- `docs/02_API_Contract.md` (cron list)

## What's NOT done / open follow-ups
- The external scheduler (cron-job.org or equivalent, per §7's own note)
  needs a new entry for `cleanup-rate-limit-buckets.php?key=...` — this is
  an ops/deploy step, not something committable from here.
- Default thresholds (60 requests / 60 seconds per IP) are a reasonable
  starting guess, not validated against this app's real traffic — worth
  tuning once there's production data to check false-positive rate
  (legitimate users on shared/carrier-grade-NAT IPs) against.
- Item #3's remaining four pieces (cert pinning, HMAC signing, Play
  Integrity/root detection, Maps API key restriction) are still open, each
  still needing its own scoping conversation as noted previously.
