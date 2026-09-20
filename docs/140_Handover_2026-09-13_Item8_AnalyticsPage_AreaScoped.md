# Handover — 2026-09-13 — Item #8 continued: Analytics page area-scoped

## What this session did

Continued Item #8 (docs 138, 139) onto **`admin/analytics.php`** — the
last of doc `area_cash_management.md` §12's named "Area Filter
Everywhere" surfaces that follows the same established pattern (see
doc 139 for why `reconciliation.php` was deliberately skipped instead —
unchanged this session, still an open design question, not scoped).

No new migration or lib changes — reuses `admin_allowed_area_ids()`
exactly as built in doc 138.

## Why this page was actually the easy one, once found

Despite being the biggest file touched so far (823 lines, 9 report
sections: Orders/Revenue/Restaurants/Items/Customers/Areas/Riders/
Payments/Coupons), this page turned out to need the smallest, most
surgical change of any Item #8 session — because it already had a
single shared `$extraWhere`/`$extraParams`/`$extraWhereSql` fragment
that every section's query ANDs onto, and every one of those queries
already joins `restaurants r` (for the page's own pre-existing
Restaurant/Category filters). Adding one more condition to that same
shared fragment — `r.area_id IN (...)` — automatically applied
correctly to all nine sections in one place, no per-section rewrite
needed.

One naming trap avoided: the page already had a local variable named
**`$scopedAreaIds`** — its own State/District/Area *report filter*,
resolved against `customer_addresses.area_id` (which area the
*delivery* went to), a genuinely different axis from Item #8's RBAC
scoping (which restaurant/rider's *home* area an admin account is
allowed to see at all). Used a distinctly-named
**`$adminScopedAreaIds`** for the RBAC value and separate SQL parameter
names (`admin_scope_N` vs. the pre-existing `area_scope_N`) so the two
never collide or get confused with each other, in the code or in a
future reader's head.

One more join-condition fix was needed alongside it: `$refundsFilterJoin`
decided whether to add the `orders`/`restaurants` join based on
`($scopedAreaIds !== null || $fRestaurantId > 0 || $fCategoryId > 0)` —
missing the new `$adminScopedAreaIds` case would have left a scoped
admin's Refunds figure referencing an unjoined `r.area_id` the moment
they hadn't also picked a report filter, a broken-query bug, not just
an under-scoping one. Added `$adminScopedAreaIds !== null` to that
condition.

## What stays deliberately unscoped, and why (both pre-existing, not new)

- **New Customers count** and **Avg LTV** — both were already
  deliberately account-wide before this session (a raw signup or a
  customer's lifetime spend isn't "for" any one restaurant), which the
  page's own pre-existing on-screen caveat already said for the
  State/District/Restaurant/Category filters. Extended that same
  caveat line to also mention RBAC scoping, so a scoped admin doesn't
  mistake a still-platform-wide number for "must be my area's number
  since I'm scoped."

## Also scoped this session

- **Restaurant filter dropdown** — was listing every restaurant on the
  platform regardless of the viewing admin's scope; now filtered
  through `admin_area_scope_sql_filter()`, same helper doc 138 built,
  so a scoped admin can't even select an out-of-area restaurant from
  the dropdown (harmless to leave unscoped — the underlying queries
  already filter — but confusing to always come back empty for a
  reason the admin can't see, so scoped it anyway for consistency).
- **State/District dropdown options** — deliberately left unscoped
  (still lists every State/District on the platform). Picking an
  out-of-scope one isn't a data leak (the `r.area_id IN (...)`
  condition still applies and the result set is simply empty) — a
  cosmetic dead-end, not a security gap. Left as-is rather than
  spending more time on it this session; flagging in case the app
  owner wants it cleaned up later.

## Verification performed (and its limits)

Same sandbox ceiling as every other Item #8 session — no PHP CLI, no
MySQL.

- Manual brace/paren-balance check — 49/49 braces, 483/483 parens,
  balanced.
- Traced `$extraWhereSql`'s construction order line-by-line to confirm
  the new `r.area_id IN (...)` condition is appended to `$extraWhere`
  **before** `$extraWhereSql` itself is built from it (an easy
  off-by-order bug — appending after would silently produce an
  unscoped page for every admin).
- Grepped every section between the `$extraWhereSql` build and the
  Export block for `{$extraWhereSql}`/`$extraParams` usage to confirm
  each of the 9 report sections actually consumes the shared fragment
  (rather than assuming from the file's own header comment) —
  Orders/Revenue/Refunds/Restaurants/Items(x3)/Returning-Customers/
  Areas/Riders/Payments/Coupons all do; only `$newCustomers` (by
  original design, unchanged) does not.
- Confirmed the CSV export path re-uses the same already-scoped PHP
  variables (`$orders`, `$revenue`, `$topRestaurants`, etc.) rather
  than re-querying unscoped — no separate export-path scoping bug to
  introduce.
- Not build/device-verified. Before trusting live: load this page as
  an unrestricted admin and confirm every number is unchanged from
  before this session (same "empty fragment = byte-identical query"
  contract every Item #8 page follows); then as a scoped admin and
  confirm every section (except New Customers/LTV, by design) narrows
  to just their area(s), and that picking a State/District/Restaurant
  outside their scope correctly returns an empty section rather than
  an SQL error.

## Where Item #8 stands now

Scoped: `settlements.php`, `rider-settlements.php`, `cash-flow.php`
(all 3 sections), `refunds.php`, `analytics.php` (all 9 sections except
the two deliberately-account-wide ones), plus the `roles.php`
scope-assignment UI and the `admin_area_scopes`/
`admin_area_scope_manage` backing migration (92).

Still open: `reconciliation.php` (genuine open design question, not
unstarted work — see doc 139), temporary/expiring area access,
approval-vs-creation split for settlements, and whether general
restaurant/rider management pages (not just financial ones) should
also respect scope.

## Next up

**Item #9 — Expenses module** is next in
`PENDING_FEATURES_PRIORITY_2026-09-12.md`'s priority order, unless the
app owner wants `reconciliation.php`'s open question resolved (one way
or the other) before moving on.
