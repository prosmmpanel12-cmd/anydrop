# Handover — 2026-09-13 — Item #14 (drill-down reports) core scope done, plus a real area-scope gap found and fixed on the way

## What this session did

Continued top-to-bottom down the priority list after item #12
(settings protection, doc 147) — resumed at **item #14, Drill-down
reports** (`accounte.md` item 10): dashboard totals had no click-
through to the transactions behind them.

## What was built

**`orders.php`** got a new `status=__completed__` value on its
existing Status filter dropdown — excludes the same four statuses
(`cancelled`, `rejected`, `failed`, `expired`) that `dashboard.php`'s
own "revenue"/"gross" definitions have always excluded, so a drilled-
into list can never disagree with the total that linked to it.

**`dashboard.php`** — "Orders today", "Platform revenue today", and
"Gross order value today" are now links into `orders.php` with a
matching `date_from`/`date_to` (server-side `date('Y-m-d')`, not a
browser-side "today", to stay consistent with the `CURDATE()` the
underlying queries already use) and, for the two money cards,
`status=__completed__`.

**`cash-flow.php`** — the period "Order Revenue" / "Commission Taken"
/ "Net to Restaurants" cards link into `orders.php` with
`status=delivered` (matching that section's own delivered-only
definition exactly) and whatever `from`/`to` filter is currently
active on the page (or no date params at all when it's showing "All
Time"). Only rendered as links if the viewing admin also holds
`orders_view` — `payouts_view` (which gates this whole page) doesn't
imply it, and linking somewhere that would just 403 them would be
worse than not linking at all.

**Dashboard's two payout widgets** ("Pending payout requests"/
"Pending payout amount") link to `settlements.php` — see the dead-
code finding below for why not something more specific.

**CSS:** new `.stat-link` class (`admin.css`) — a stat card that's
also an `<a>`, keeping the existing `.stat` hover-lift but with a
pointer cursor and no link-blue/underline, so it still reads as a KPI
tile first.

## A real gap found and fixed on the way (not originally this item's scope)

While wiring cash-flow.php's **area-scoped** totals (item #9's work)
into `orders.php`, checked whether `orders.php` itself respects area
scope at all — it didn't, at all. Every other finance-adjacent page
(`settlements.php`, `cash-flow.php`, `analytics.php`, `refunds.php`,
`reconciliation.php`) already restricts a scoped admin to their own
area(s) per item #9; `orders.php` was the one page in that family
never covered (it's explicitly absent from doc 138-140's "now scoped"
list). Left as-is, wiring a correctly-scoped cash-flow number into an
unscoped `orders.php` would have handed a scoped admin a drill-down
path into every order on the platform — worse than the pre-existing
gap, since it would have been reachable from a page that *looks*
properly scoped.

**Fixed:**
- `admin_allowed_area_ids()` (already existing, from item #9) now
  gates `orders.php`'s list query too — `r.area_id IN (...)`, the
  exact same pattern `analytics.php` already uses for its own admin-
  scope check, reusing the `restaurants r` join the list already had
  for its Restaurant column (no new join needed).
- New `admin_order_in_scope()` helper + a server-side re-check added to
  **all three** of `orders.php`'s POST actions (Force-Cancel, OTP-
  attempts-reset, Force-Deliver) — not just the list-level filter.
  Same "don't trust the UI already having filtered it" principle
  item #9's `settlements.php` Pay Now fix used: a scoped admin with
  `orders_manage` could otherwise have force-cancelled/force-
  delivered/OTP-reset an order outside their area by simply POSTing
  its `order_id` directly, list filtering never in the loop at all.
  Out-of-scope order and genuinely-nonexistent order both return the
  same "Order not found." message — doesn't leak that an out-of-scope
  order exists.
- Unrestricted admins (the default, zero `admin_area_scopes` rows —
  everyone today) are completely unaffected; only an admin who's
  actually been given a scope grant via `roles.php` sees any
  difference.

## A real, smaller, previously-unflagged bug found — NOT fixed (out of this item's scope)

`dashboard.php`'s "Pending payout requests" / "Pending payout amount"
widgets query `restaurant_payments WHERE status = 'pending'`. Traced
every INSERT into `restaurant_payments` in the codebase (there's
exactly one — `lib/ledger.php`'s `record_settlement()`) and it always
writes `status='verified'` directly, in the same INSERT statement, no
matter which direction. **No code path anywhere ever produces a
`'pending'` row.** Both widgets have therefore always rendered 0 /
₹0.00, silently, with nothing visibly broken. Documented in a code
comment at the query site rather than fixed — fixing it means deciding
*what* "pending payout request" should actually mean on this platform
(a real design question, e.g. should a restaurant be able to request
a payout, or is "pending" leftover from an earlier design), not a
one-line change. Linked to `settlements.php` (closest real page —
restaurants with an outstanding `current_due`) rather than to a
filtered list that would always come up empty.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — no PHP
CLI, no MySQL.

- Comment-aware brace/paren balance check (Python, whole-file, not
  just the diff) on all 3 touched PHP files (`orders.php`,
  `dashboard.php`, `cash-flow.php`) — all balanced, both before and
  after every edit.
- Grepped every existing call site of `admin_allowed_area_ids()` /
  `admin_has_permission()` used in this session's edits to confirm
  the exact function signatures and null/empty-array conventions
  before relying on them, rather than assuming from memory.
- Confirmed `restaurants` is already joined as `r` (non-`LEFT`, so
  never null) in `orders.php`'s existing `$fromSql`, so the new scope
  filter needed no new join.
- Traced every INSERT into `restaurant_payments` platform-wide (not
  just the obvious call sites) before writing the dead-code finding
  above, rather than assuming from the one file that seemed likely.
- Confirmed no existing function named `admin_order_in_scope` anywhere
  else in `backend/` before adding it.

**Not build/device-verified.** Needs, specific to this session:
create a test admin scoped to one area (via `roles.php`'s existing
area-scope grid from item #9), confirm `orders.php`'s list only shows
that area's orders, confirm a hand-crafted POST with an out-of-scope
`order_id` to any of the 3 write actions gets rejected as "Order not
found", and confirm an unrestricted admin sees no behavior change at
all. Also: click through from each of `dashboard.php`'s and
`cash-flow.php`'s new drill-down links and confirm the `orders.php`
list that opens matches the total's own number (same date range,
same status set).

## What changed

- `backend/admin/orders.php` — `status=__completed__` filter option;
  `admin_allowed_area_ids()`-based list scoping; new
  `admin_order_in_scope()` + server-side re-check on all 3 POST
  actions; header comment updated.
- `backend/admin/dashboard.php` — "Today" and "Payouts" section cards
  now link out; `$today` helper var; dead-code finding documented
  in-place.
- `backend/admin/cash-flow.php` — period revenue/commission/net cards
  now conditionally link out (gated on `orders_view`).
- `backend/admin/assets/admin.css` — new `.stat-link` class.
- `PENDING_FEATURES_PRIORITY_2026-09-12.md` — item #14 updated in
  place (no renumbering needed — no item was inserted, just this one
  filled in).

## Next up

Priority list resumes at **item #15 — Rider app offline/network
handling** (Deep Plan §27): no network-state banner, no cached
delivery details, no queued location pings for a rider who loses
signal mid-delivery.

Also still open from this item, for whenever it's worth picking back
up: `analytics.php`'s own 9 report sections aren't drilled down yet
(only dashboard.php and cash-flow.php were in this session's scope),
and the dead "Pending payout requests" widget needs an app-owner
decision on what it should actually mean before it can be fixed for
real.
