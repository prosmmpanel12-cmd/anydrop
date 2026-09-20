# Handover — 2026-09-13 — Item #7 backend (rider browse-list + multi-order radius), Android UI still open

## What this session did

Continued directly from doc 134, which closed Item #6 and named Item #7
as next up in priority order. Doc 134's own note flagged two open
questions for the app owner that should be resolved before writing any
code — asked them at the start of this session:
- **Hard cap on simultaneous active orders per rider:** app owner chose
  **3**.
- **Radius setting scope:** app owner chose **per-`service_areas`
  override** (reuse the `area_rider_cod_limits`/migration 81 pattern
  exactly, rather than a flat platform-only setting).

With both decided, built the backend for both halves of Item #7. The
Rider Android app (browse-list screen, multi-order-aware dashboard UI)
is **not started** — flagged in the priority doc as the main remaining
piece, same "split across sessions" shape doc 133/134 used for Item #6.

### Backend — added
- **`backend/sql/91_migration_rider_multi_order_radius.sql`** (new):
  `area_rider_multi_order_radius` table (one row per `service_areas`
  node, `radius_meters`, `is_active` — identical shape to migration
  81's `area_rider_cod_limits`) plus two `app_settings` seeds:
  `rider_multi_order_radius_meters` (500 default) and
  `rider_max_active_orders` (3, flat platform-wide — not area-
  overridable, per the app owner's decision that this cap is a single
  platform number, not a per-area one).
- **`backend/lib/rider_multi_order_limit.php`** (new): resolver mirrors
  `rider_cod_limit.php`'s exact shape — `resolve_area_rider_multi_
  order_radius_by_area_id()` walks the `service_areas` parent chain for
  an override, `get_effective_rider_multi_order_radius_meters()` falls
  back to the platform default, `get_rider_max_active_orders()` reads
  the flat cap setting.
- **`backend/lib/dispatch.php`** (edited):
  - New `get_rider_active_orders()` — every order a rider currently has
    `rider_assigned`/`picked_up`/`out_for_delivery`, with that order's
    restaurant coordinates.
  - New `is_rider_eligible_for_multi_order()` — the actual 7b rule:
    a rider with zero active orders always passes; otherwise checked
    against the flat cap first, then every active order's restaurant
    must be within the resolved radius of the new order's restaurant
    (any one out of range fails the whole check, per the app owner's
    "every one" wording in the original ask).
  - `find_eligible_riders()`'s SQL no longer has the flat `NOT EXISTS
    (active order)` exclusion — that check moved into the PHP loop via
    `is_rider_eligible_for_multi_order()`, run alongside the existing
    per-area COD-limit check, before the existing dispatch-radius
    check.
  - File header comment given a 2026-09-13 addendum explaining the
    behavior change without touching the existing "why this is safe"
    reasoning for the accept-transaction race guard, which doesn't
    change.
- **`backend/api/v1/rider/orders-available-list.php`** (new) — Item
  #7a's browse-list endpoint. Runs `expire_stale_offers()` +
  `retry_unassigned_orders()` same as the existing single-offer poll,
  then lists every `ready` order with no live `offered` assignment
  (same condition `retry_unassigned_orders()` uses to find stuck
  orders), pre-filtered per-rider to what they're actually eligible for
  (COD cash-hold limit, dispatch radius, the new multi-order cap/
  radius) so the list never shows an order the rider would just get
  rejected for on tapping Accept. Existing `orders-available.php`
  (single-offer poll) is completely untouched.
- **`backend/api/v1/rider/orders-accept.php`** (edited) — now supports
  two paths:
  1. **Existing sequential-offer path** (unchanged behavior): rider has
     a live `offered` assignment row for this order → same conditional
     UPDATE-to-`accepted` as before.
  2. **New browse-and-accept path** (Item #7a): no live offer for this
     rider on this order → re-checks COD limit, multi-order cap/
     radius, and dispatch radius against current state (a display-time
     filter already happened in the list endpoint, but state can move
     between list load and tap), then inserts a fresh
     `rider_order_assignments` row with `status='accepted'` directly
     (skipping `offered`, since there was never a live offer) for the
     same bookkeeping every other assignment row provides.
  Both paths converge on the exact same, unmodified second `UPDATE
  orders SET ... WHERE status='ready' AND rider_id IS NULL` — the real
  double-accept guard — so the race safety the priority doc asked to
  preserve is unchanged regardless of which path a rider took. New 409
  error codes on the browse path: `cod_limit_reached`,
  `multi_order_limit_reached`, `out_of_range` (distinct from
  `offer_expired`, which stays specific to the offer-path/order-already-
  taken cases).
- **`backend/admin/rider-multi-order-radius.php`** (new) + nav entry in
  `admin/_layout_head.php` (`rider_multi_order_radius` key, Operations
  group, gated on `riders_view`/`riders_edit` — same placement
  reasoning as Rider COD Limits) — manages the area override table plus
  both platform-default settings, structurally identical to
  `admin/rider-cod-limits.php`.
- **`docs/02_API_Contract.md`** — added the new
  `GET /rider/orders-available-list` entry and a note on
  `POST /rider/orders/{id}/accept`'s new browse-path behavior and error
  codes.
- **`PENDING_FEATURES_PRIORITY_2026-09-12.md`** — item #7 rewritten
  with the 2026-09-13 status, the two app-owner decisions recorded,
  what's done vs. still open under 7a/7b separately, and a **new,
  unrelated finding** logged under item #2 (see below).

### New finding logged, not fixed (out of scope for Item #7)
While reading `lib/dispatch.php`'s neighborhood for this task, found
that `crons/cleanup-rider-locations.php` references an `is_flagged`
column on `rider_locations` and cites a "Migration 89" — neither
actually exists anywhere in `backend/sql/`, and `01_schema.sql`'s
`rider_locations` table has no such column. This cron would error on a
real DB today. Logged under item #2 in the priority doc rather than
fixed here, since it's unrelated to Item #7 and likely belongs with
item #3's fraud-detection work (no code path setting `is_flagged = 1`
was found either, which would need deciding too).

## Verification performed (and its limits)

Same sandbox ceiling as every other session in this repo — no PHP CLI,
no MySQL, no Gradle, no device.
- Wrote a fresh brace/paren/bracket-balance checker (string/comment-
  aware, same approach prior sessions used) and ran it across every
  touched/new PHP file this session (`dispatch.php`,
  `rider_multi_order_limit.php`, `orders-available-list.php`,
  `orders-accept.php`, `rider-multi-order-radius.php`,
  `_layout_head.php`) — all clean.
- Ran the same checker against the new SQL migration — flagged one
  line, traced it to `''`-escaped apostrophes inside a description
  string (`rider''s`) confusing a checker with no SQL-quote-escaping
  awareness — the exact same false-positive pattern item #2's own
  write-up already documented for this style of check. Confirmed by
  eye: the migration's parens/quotes are actually balanced.
- Manually cross-checked every function this session's new code calls
  against its actual definition (`get_setting`/`set_setting` in
  `settings.php`, `haversine_km` in `geo.php`, `admin_area_breadcrumb_
  compact`/`admin_csrf_token`/`admin_verify_csrf`/`admin_escape`/
  `write_audit_log` in the admin helpers, `respond_ok`/`respond_error`
  confirmed to `exit` so the rollback-then-respond branches in
  `orders-accept.php` are safe) — no mismatched signatures found.
- Confirmed `orders-accept.php`'s two entry paths both still end at the
  identical, byte-for-byte-unchanged double-accept-guard UPDATE by
  diffing against the pre-edit file — only code added around it, that
  UPDATE itself was not touched.

None of this substitutes for a real build/DB run — resource-reference
typos outside what the checker catches, actual query correctness
against real data, and Gradle/runtime behavior are all still
unverified (item #2, still fully open).

## Next up in priority order

**Item #7, Android side** — this is now the natural next step rather
than moving to item #8: `RiderDashboardActivity` needs a browse-list
screen calling `orders-available-list.php`, and its single-order-card
"current order" UI needs to become multi-order-aware now that a rider
can legitimately hold up to 3 concurrent orders. Read this session's
backend changes (this doc + the updated priority doc's item #7 entry)
before starting, so the Android side matches the exact error codes and
response shapes above.

If Item #7's Android side is deprioritized for some reason, item #8
(Area-scoped admin/staff RBAC for finance) is next per the priority
doc's own ordering.
