# Handover 163 — 2026-09-21

## This session's build: Migration 89 (rider location fraud flags)

PENDING_FEATURES_PRIORITY_2026-09-12.md item #4 was marked DONE on
2026-09-12 and named "migration 89" as its schema half. Audit this
session found that migration never actually existed:
`crons/cleanup-rider-locations.php` has referenced
`rider_locations.is_flagged` since it was written, but no
`89_*.sql` file was in `backend/sql/`, the column was in neither
`01_schema.sql` nor the live dump, and `api/v1/rider/location.php`
had zero detection code. The cron would have thrown
"Unknown column 'is_flagged'" on its very first live run.

Built, none run/tested (no PHP CLI/MySQL in sandbox — balance-checked
only, same as every other backend session):

- **`sql/89_migration_rider_location_flagging.sql`** — idempotent
  conditional-ALTER (matches migrations 48/49/95's pattern). Adds
  `rider_locations.is_flagged` (tinyint) + `flag_reason` (varchar32),
  a `(is_flagged, recorded_at)` index the cleanup cron's flagged-delete
  query needs, and 4 `app_settings` rows: `rider_flag_max_speed_kmh`
  (120), `rider_flag_min_distance_km` (0.25, jitter guard),
  `rider_flag_max_jump_km` (8), `rider_flag_baseline_max_age_sec` (300).
  Any threshold set to 0 disables that check.

- **`lib/rider_location_flags.php`** (new) — pure decision function
  `rider_location_flag_reason(?array $prev, float $lat, float $lng): ?string`.
  Returns `'impossible_speed'`, `'large_jump'`, or `null`. Compares
  against the rider's previous hot-cache position
  (`riders.last_lat/last_lng/last_location_at`), ignoring it entirely
  if older than `rider_flag_baseline_max_age_sec` (a reconnect after
  being offline is not a teleport). Verified by hand via a Python port
  of the exact formula against 9 edge cases (normal speed, GPS jitter,
  teleport, borderline speed+jump, stale baseline, no previous position,
  zero-age ping, negative age/clock skew, both checks disabled) — all
  passed. Never writes anything, never throws to the caller.

- **`api/v1/rider/location.php`** — now reads the previous position
  before overwriting the hot cache, calls the new lib function when an
  order-attached ping is about to be audit-logged, and if flagged,
  inserts with `is_flagged=1` + `flag_reason` instead of the old plain
  insert. Fail-safe both ways: the flag decision itself is wrapped in
  try/catch (any error → treated as not flagged), and the flagged
  INSERT is also try/catch'd — if migration 89 hasn't been run yet on a
  given environment, it silently falls through to the original
  unflagged INSERT rather than losing the ping. Flag-only: no blocking,
  no different response, rider is never told.

- **`admin/rider-detail.php`** — Location History table gained a Flag
  column (shown only when the migration-89 columns are actually
  queryable — same try/catch-and-fall-back approach as location.php,
  so this page doesn't break if it's deployed ahead of the migration),
  flagged rows get a light highlight, and a summary line above the
  table when at least one flagged ping is present in the shown 100.

- **`crons/cleanup-rider-locations.php`** — updated to keep flagged
  rows 30 days instead of the normal 48 hours (so evidence survives
  long enough for an admin to actually see it), kdoc updated to
  describe this as the current, accurate behavior rather than the
  aspirational one it was describing before.

**Deploy order:** migration 89, then these PHP files (location.php's
fallback means the file can technically go out first too, but
migration-then-code is the safer order as always).

**Still pending on this item:** live migration run, `php -l` on the
touched files, and a real device/rider test to confirm a genuine
speed/jump situation actually gets flagged and shows up on
rider-detail.php.

## Session audit finding: 3 items in PENDING_FEATURES doc marked DONE
were re-verified present in code this session (support tickets, area
RBAC, dark mode, offer strip, packaging waiver tag, etc.) — all
confirmed genuinely built. No corrections needed there.

## Catching up doc gaps from recent, previously-unrecorded sessions

The following was built across the last several chat sessions but
never got its own handover doc — recorded here so the next session (or
recall.md) has the full picture:

1. **Rider resend-OTP channel choice** (delivery + pickup OTP) —
   `backend/api/v1/rider/delivery-otp-resend.php` and
   `pickup-otp-resend.php` both now accept an optional
   `"channel": "email" | "notification"` in the POST body (omitted =
   both, unchanged old behavior). Android (`rider` app): new
   `ResendOtpBody` model, `ApiService.resendDeliveryOtp()` /
   `resendPickupOtp()` both take the body now, a shared
   `showResendChannelChooser()` (simple two-item
   `MaterialAlertDialogBuilder`) added to both `HomeFragment.kt` and
   `RiderDashboardActivity.kt`, wired to both the delivery and pickup
   OTP dialogs' new Resend buttons (`dialog_delivery_otp.xml` /
   `dialog_pickup_otp.xml` both gained a resend `MaterialButton`, the
   pickup one being entirely new — that dialog had no resend before).

2. **Bulk force-deliver script** —
   `backend/scripts/bulk_force_deliver_ready_and_ofd_orders.php`, a
   one-time operator script (not an API endpoint, no auth) that marks
   every `ready`/`out_for_delivery` order `delivered`, auto-assigning a
   rider (least-busy approved rider) for `ready` orders first. Runs the
   same ledger/COD/rider-earning/notification side effects a real
   delivery does, skips OTP checks. Idempotent. Meant to be deleted
   after use.

3. **Migrations 88–95 combined file** —
   `backend/sql/88_to_95_combined_migration.sql`, a concatenation of
   those 8 already-existing migration files for convenience running
   them together (89 was a gap at the time this was made — now filled
   by this session's real migration 89 above; that combined file
   should be treated as stale until it's regenerated to include the
   real 89).

4. **Restaurant "new order" alert dedup fix** — root cause found and
   fixed: `OrderPollingService.kt` was only ever fetching page 1 (20
   orders) of pending orders; a restaurant with 20+ pending orders
   accepting a few would shift pagination and cause a previously
   never-seen pending order to surface on page 1, wrongly alerted as
   "new". Fixed via `per_page=50` (backend's own cap) plus changing the
   known-IDs tracking from overwrite to a set union (an ID is never
   forgotten once seen, closing the same class of bug permanently
   rather than just this one trigger).

5. **Restaurant "still finding a rider" notification silenced** — new
   `silent_status_updates_v1` notification channel (`IMPORTANCE_LOW`,
   no sound/vibration). `OrderNotificationHelper.showBellNotification()`
   routes any bell item whose title starts with "Still finding a
   rider" into that channel instead of the normal one.

6. **Customer notification trimming** — customer-facing order-status
   notifications cut from 7 down to 5: kept Order accepted, Out for
   delivery, Order rejected, Order delivered, Payment received.
   Removed "Order ready" (orders-status.php) and "Order picked up"
   (rider/orders-pickup.php). "Rider on the way" renamed to "Out for
   delivery" and moved to fire at rider-accept time
   (rider/orders-accept.php) instead of pickup time, since pickup's own
   notification was removed.

7. **Dedicated full-screen Track Order map** — new
   `TrackOrderActivity.kt` + `activity_track_order.xml` (customer app).
   All map/route/rider-marker-animation/deviation-recalc logic that
   used to live inline in `OrderStatusActivity.kt` (as a reveal-on-tap
   card) was extracted wholesale into this new, self-contained
   Activity (own 5s poll, own route-recalc loop) — behavior unchanged,
   only relocated. `OrderStatusActivity`'s old inline map/MapView/
   OnMapReadyCallback code, fields, and lifecycle-forwarding methods
   were all removed; its "Track Live" card is now just an entry point
   that launches `TrackOrderActivity` with the order id + code.
   `OrderStatusActivity`'s layout was also wrapped in a `ScrollView`
   (closing a latent overflow risk the old kdoc had flagged but never
   fixed), rider card gained a direct call button, and the bottom
   Cancel/Back buttons got icons + a danger-outline/filled pairing.
   Registered in `AndroidManifest.xml`.

8. **Dark mode** (PENDING_FEATURES_PRIORITY item #25) — new
   `values-night/colors.xml` (customer app), all 27 colors given dark
   equivalents (verified 1:1 name match against the light file).
   `themes.xml` switched from `Theme.Material3.Light.NoActionBar` to
   `Theme.Material3.DayNight.NoActionBar` — the light-only lock existed
   specifically because DayNight was previously causing invisible input
   text; `colorSurface`/`colorOnSurface` are now set explicitly
   (previously implicit) since that's what `TextInputEditText`
   specifically reads first, closing the root cause rather than just
   avoiding it. New "Theme" row in `ProfileActivity` (Light/Dark/System,
   via `AppCompatDelegate.setDefaultNightMode()`, which persists and
   applies itself — no other wiring needed). Only 5 hardcoded (non-
   `@color`) hex colors exist anywhere in the app's layouts; all 5 are
   intentional overlay scrims / the splash screen's fixed background and
   were correctly left untouched.

**None of items 1–8 have a prior handover doc or a PENDING_FEATURES
line item** — they were ad hoc requests across several chat sessions.
Worth folding into `recall.md` / `PENDING_FEATURES_PRIORITY` proper the
next time either gets a real edit pass, so they don't get "rediscovered"
and redone.

## Next priorities (unchanged from before this session)

App-owner decisions still blocking, in priority order:
- **#23** Cashback/loyalty engine — no code exists yet, needs rules
  scoped (earn rate, expiry — `43b_migration_customer_wallet.sql`
  already has an admin-configurable cashback-expiry-window setting
  seeded, unused).
- **#24** Google Sign-In — no code exists yet.
- **#26** Restaurant self-service payout requests — no code exists yet;
  the open question from the doc is whether to freeze the money-model
  work here or let restaurants request payouts live.
- **#16** Support AI chat — blocked on picking an AI provider.

Also still open, no decision needed, just not started: full item #3
security hardening (Maps key restriction, SSL pinning, HMAC request
signing, Play Integrity, root detection) — deliberately batched for
once a real Maps API key exists. And the standing "real environment"
backlog: every migration from 42b onward, `php -l` across the whole
touched-file history, an actual Gradle build (CI now exists per doc 162
but green status on this session's + items 1–8's code is unconfirmed),
and a full device click-through.
