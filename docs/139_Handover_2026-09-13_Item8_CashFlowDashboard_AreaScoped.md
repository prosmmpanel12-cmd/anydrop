# Handover — 2026-09-13 — Item #8 continued: Cash Flow dashboard area-scoped

## What this session did

Continued Item #8 from doc 138 (which covered
`settlements.php`/`rider-settlements.php`/`roles.php`'s scope-assignment
UI). This session extends the same `admin_area_scopes` mechanism to
**`admin/cash-flow.php`** — the one dashboard doc
`area_cash_management.md` §12/§13 most explicitly asks for ("Area Filter
Everywhere", "Area Summary Dashboard") and the biggest remaining gap
flagged as open in doc 138.

No new migration needed — reuses migration 92's table and
`lib/admin_area_scope.php` exactly as built in doc 138, unchanged.

## Why this page needed more care than settlements.php did

`settlements.php`/`rider-settlements.php` filter a per-row LIST (each
row already has its own `area_id`/`service_area_id` to check).
`cash-flow.php` instead SUMs across every restaurant/rider/order/ledger
row on the platform into single dashboard numbers — there's no
per-row list to filter, every individual `SUM(...)` query needed its
own scoping:

- **Rider COD Cash (Section 1)** — the rider list query got the same
  `admin_area_scope_sql_filter()` helper doc 138 already built (single-
  table filter, no join needed, `riders.service_area_id`). The
  per-rider ledger aggregate (`rider_cod_ledger` totals) needed no
  query change — it's already looked up by rider id against the
  (now-scoped) `$riders` list, so an out-of-scope rider's ledger totals
  were never pulled into the page's running totals in the first place.
- **Restaurant Settlement Summary (Section 2)** — `restaurants.area_id`
  totals (`current_due` sums, the due-list quick-action table) used the
  same `admin_area_scope_sql_filter()` helper directly. `restaurant_
  payments` and `orders` have no `area_id` column of their own, so
  those two got a conditional `JOIN restaurants` (only added when the
  admin is actually scoped — an unrestricted admin's query is
  byte-for-byte the same as before this session) filtering on the
  joined row's `area_id`.
- **Platform Cash Flow (Section 3)** — `platform_ledger.restaurant_id`
  is nullable (`manual_adjustment` entries, etc.), so a scoped admin
  loses visibility into NULL-restaurant entries too — same "can't prove
  an unassigned row is in-scope" rule doc 138 established for
  restaurants/riders with no area assigned. Folded the area condition
  into the *same* `$plWhere`/`$plWhereSql` this page already built and
  shares between `$plTotalsStmt` and `$plEntriesStmt`, and made sure
  both queries actually alias the joined `restaurants` table
  identically (`r`) — `$plEntriesStmt` already joined it for
  `restaurant_name`; `$plTotalsStmt` didn't, so gained the same join
  rather than a second, differently-named one, to avoid the two
  queries silently drifting to different scoping logic.
- **Reconciliation check** — `plExpectedHeld` (sum of
  `restaurants.current_due < 0`) is compared against `plNetBalanceHeld`
  (Section 3's own now-scoped total). Scoped `plExpectedHeld` the same
  way via the Section 2 `$dueScopeSql` fragment, rather than leaving it
  whole-platform — comparing a scoped total against an unscoped one
  would have shown a permanent, meaningless "mismatch" flag for every
  area-scoped admin, which is worse than not showing reconciliation at
  all.
- **Platform-ledger restaurant filter dropdown** — scoped the same way
  as every other restaurant list on this page, so a scoped admin can't
  even select an out-of-area restaurant from that filter (harmless
  either way since the underlying query would just return zero rows,
  but consistent is simpler than "sometimes empty for a reason you
  can't see").
- **Quick-action POST handlers** (`rider_settle`, `restaurant_pay` —
  the "act without leaving this page" shortcuts doc 137/an earlier
  session added) got the identical DB-re-resolved area check doc 138
  added to `settlements.php`/`rider-settlements.php`'s own POST
  handlers — a scoped admin can't settle an out-of-area
  restaurant/rider from the quick-action buttons any more than from the
  full detail pages.

A one-line "🔒 area-scoped" notice was added near the top of the page,
matching the notice doc 138 added to the two settlement pages.

## Explicitly NOT done this session

- **`admin/reconciliation.php`** — deliberately left unscoped. This
  page runs whole-DB integrity checks across
  `orders`/`payment_transactions`/`refunds`/`wallet_transactions`/
  various `*_ledger` tables via `lib/reconciliation.php`'s
  `run_reconciliation_scan()` — a genuinely bigger change (touching
  that scan's internal per-flag-type queries, not a handful of SUMs on
  one page) and arguably a different *kind* of tool: a data-integrity
  mismatch is a platform-wide correctness question, not obviously
  something that should be sliced by area at all. Flagging as a real
  open decision for the app owner rather than guessing either way.
- **`admin/refunds.php`** — not scoped. Refunds are keyed off
  individual orders (which do have a restaurant, and therefore an
  area, one join away), so this WOULD follow the same pattern as
  `cash-flow.php`'s `orders`/`restaurant_payments` joins above if
  picked up next — just not done this session.
- **`admin/analytics.php`** — not scoped. Large existing page with its
  own filter set; same "would follow the established pattern, wasn't
  reached this session" status as refunds.php.
- **Whether `restaurants.php`/`riders.php`'s general management pages**
  (not just financial ones) should also respect scope — still an open
  app-owner decision, unchanged from doc 138.

## Verification performed (and its limits)

Same sandbox ceiling as doc 138 — no PHP CLI, no MySQL, no Gradle.

- Manual brace/paren-balance check on `admin/cash-flow.php` after every
  edit round — balanced (34/34 braces, 404/404 parens at the final
  pass).
- Grepped for the old unqualified `created_at` column references after
  introducing the `restaurant_payments`/`orders` joins — found and
  fixed two real ambiguous-column bugs this introduced (`restaurants`
  has its own `created_at`, so an unqualified reference became
  ambiguous the moment those joins were added): `$payWhere`'s and the
  revenue query's date-range conditions now explicitly qualify
  `rp.created_at`/`o.created_at`.
- Traced `$plTotalsStmt` and `$plEntriesStmt`'s join aliases end to end
  to confirm both reference the same `restaurants r` join and the same
  `$plWhereSql` fragment — an earlier draft this session used a
  differently-named alias (`pl_r`) in `$plTotalsStmt` only, which would
  have broken `$plEntriesStmt` (undefined alias) the moment a scoped
  admin loaded the page; caught and fixed by re-reading both queries
  side by side before finishing, not by an actual test run (no DB
  available here).
- Not build/device-verified. Before trusting live: with a real DB, load
  this page as an unrestricted admin first and confirm every figure is
  byte-identical to before this session's changes (the whole point of
  the "only add a WHERE/JOIN when `$scopedAreaIds !== null`" pattern
  throughout); then grant a test admin one area's scope and confirm
  every section's numbers shrink to just that area, the reconciliation
  check still shows OK (not a false mismatch), and the quick-action
  Settle/Pay Now buttons reject an out-of-area id the same way the
  detail pages already do.

## Update — same session, continued after this doc was first written

**`admin/refunds.php` is now also area-scoped**, following exactly the
pattern predicted above:

- `lib/refunds.php`'s `admin_list_refunds()` gained an optional third
  parameter, `?array $allowedAreaIds = null` (default preserves the
  function's exact old behavior for its one existing caller) — when
  non-null, it joins `orders -> restaurants` (refunds has no `area_id`
  of its own, same shape as `cash-flow.php`'s `restaurant_payments`/
  `orders` joins) and filters. An empty (but non-null) array — a scoped
  admin with zero granted areas, which shouldn't normally happen but
  is handled rather than assumed away — fails closed (`AND 1 = 0`)
  rather than silently showing everything.
- `admin/refunds.php` now resolves each POST's `refund_id` to its
  order's restaurant's `area_id` **from the DB** via a new
  `admin_refund_area_id()` helper (guarded with `function_exists()`,
  matching this codebase's convention for page-local functions) before
  allowing approve/processing/complete/complete_to_wallet/reject — same
  "re-resolve, don't trust the posted id" shape as every other
  Item #8 write path. Added the same one-line "🔒 area-scoped" notice
  as the other pages.

`admin/reconciliation.php` and `admin/analytics.php` remain explicitly
NOT scoped — same reasoning as above (reconciliation is arguably a
platform-wide integrity concern, not obviously an area concept at all;
analytics wasn't reached this session either way).

## Verification note for the refunds.php change

- Balance-checked both `admin/refunds.php` and `lib/refunds.php` after
  editing (braces and parens both matched).
- Grepped for every other caller of `admin_list_refunds()` before
  changing its signature — `admin/refunds.php` is the only caller, so
  the new optional parameter is safe.
- Re-read the POST handler's full if/elseif/else chain after inserting
  the new area-check branch to confirm the existing
  approve/processing/complete/reject branches are still nested inside
  the same `else` block as before or, not accidentally left dangling
  outside it.
- Not build/device-verified, same standing limitation as everything
  else in this project.

## Next up

**Item #9 — Expenses module** is next in
`PENDING_FEATURES_PRIORITY_2026-09-12.md`'s priority order. Item #8
itself still has two open pieces if the app owner wants them closed out
first instead: `reconciliation.php`/`analytics.php` area-filtering (the
former is a real open design question, not just unstarted work — see
above), and the still-undecided temporary-access/approval-split/
general-page-scope questions from doc 138.

