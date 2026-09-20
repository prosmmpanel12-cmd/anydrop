# Handover — 2026-09-15 — Item #14's flagged dead-code widget fixed;
new item #26 opened (restaurant self-service payout requests)

## What this session did

Picked up the one thing doc 148 (item #14, drill-down reports)
explicitly flagged but left unfixed: `dashboard.php`'s "Pending payout
requests" / "Pending payout amount" widgets always rendered 0 / ₹0.00,
because they queried `restaurant_payments WHERE status = 'pending'`
and nothing in the codebase ever inserts a row with that status —
`lib/ledger.php`'s `record_settlement()` is the only INSERT path and
always writes `status='verified'` directly.

Doc 148 called this "a real design question... not a one-line change."
Asked the app owner what the widget should mean; they had no strong
opinion and asked for a judgment call after actually checking the code
and docs — so that's what this session did before touching anything.

## Investigation

Traced every angle before deciding:

- `restaurant_payments`' own schema (`01_schema.sql`) already has a
  `pending`/`rejected`/`verified` status ENUM and a `payment_reference`
  column — clearly designed with a future request flow in mind, never
  built.
- Checked whether riders have anything equivalent — **they do, fully**:
  `rider_payout_requests` (migration 74) + `lib/rider_payout.php`
  (`request_rider_payout()`, `approve_rider_payout_request()`,
  `mark_rider_payout_request_processing()`,
  `complete_rider_payout_request()`, `reject_rider_payout_request()`)
  + a dedicated admin queue (`admin/rider-payouts.php`) + a rider-app
  screen (`RequestPayoutActivity.kt`). Full request → approve →
  process → complete lifecycle, self-service.
- Checked whether restaurants have the equivalent — **they don't, at
  all**: grepped for `api/v1/restaurant/payout` and any restaurant-app
  finance/payout screen — neither exists. `accounte.md`'s own spec
  (§68 Restaurant Account Page, its Settlements tab) never describes a
  restaurant-initiated request either — every existing document models
  restaurant payout as purely admin-initiated ("Pay Now").
- Checked whether the rider model could just be copied over — it
  can't, cleanly: rider requests debit a pre-earned
  `earnings_balance` up front (migration 74's own documented reasoning
  for why an up-front hold is the safe design there). Restaurants have
  no such balance — `current_due` (`lib/ledger.php`) is a running
  ledger figure that can move as new orders settle, not a withdrawable
  pool. An up-front snapshot-or-not question would need an app-owner
  decision before this could be built correctly, which makes it a real
  feature-scoping task, not a bug fix.

Conclusion: building the restaurant-side equivalent is legitimate,
sizeable, separate future scope — not something to invent silently
under a "fix this widget" task. Opened it as new item **#26** in
`PENDING_FEATURES_PRIORITY_2026-09-12.md` instead of building it
unasked.

## What was fixed

`dashboard.php`'s payout widget now reports the one thing "pending
payout" already, honestly means on this platform today: restaurants
admin currently owes money to and hasn't paid out yet.

- Query changed from the always-empty
  `restaurant_payments WHERE status = 'pending'` to
  `SELECT COUNT(*), SUM(-current_due) FROM restaurants WHERE
  deleted_at IS NULL AND current_due < 0` — using `lib/ledger.php`'s
  own documented sign convention (negative `current_due` = admin owes
  restaurant), the exact same column and sign `settlements.php`
  already sorts its own list by (`ORDER BY ABS(current_due) DESC`).
  Same page both widgets already linked to, so the number and the
  list it opens can never disagree — no separate query logic sitting
  next to `settlements.php`'s to drift out of sync with it over time.
- Relabeled to match what it now measures: "Pending payout requests" →
  "Restaurants awaiting payout" (with a one-line sub-caption:
  "admin owes them, not yet settled — click for the list"),
  "Pending payout amount" → "Total payout amount due". Variable names
  (`$pendingPayoutsCount`/`$pendingPayoutsAmount`) and the
  `settlements.php` link target left unchanged — only the query and
  the labels changed.
- Old code comment explaining the dead-code finding replaced with one
  explaining the fix and why the restaurant-equivalent-of-rider-flow
  idea was deliberately not built here (kept in-place for the next
  session, same as doc 148's own convention).

## What was NOT built (by design)

A real restaurant-initiated payout-request flow (new endpoint,
`restaurant_payout_requests` table, admin approval queue, restaurant
app screen) — flagged as item #26 instead, including the specific
open question (snapshot `current_due` at request time, like riders'
balance hold, vs. pay out whatever it is at approval time) that needs
an app-owner call before it can be coded correctly.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — no PHP
CLI, no MySQL.

- Comment-aware brace/paren/bracket balance check (Python, whole-file)
  on `backend/admin/dashboard.php` before and after the edit — clean.
- Confirmed the widget's `$pendingPayoutsCount`/`$pendingPayoutsAmount`
  variable names are unchanged, so nothing else on the page (the
  `!== null` gate, the `warn` class threshold) needed touching.
- Confirmed `restaurants.current_due` and `restaurants.deleted_at` are
  the exact columns/convention `settlements.php`'s own list query
  already uses, rather than assuming the column names.

**Not build/device-verified.** Needs: a restaurant with a real
negative `current_due` in a live DB, confirm the dashboard count/amount
match what `settlements.php`'s list shows for restaurants with
`current_due < 0`, and confirm the widget shows 0/₹0.00 cleanly (no
warn styling) when no restaurant is owed anything.

## What changed

- `backend/admin/dashboard.php` — payout widget query + labels + code
  comment.
- `PENDING_FEATURES_PRIORITY_2026-09-12.md` — item #14's dead-code
  section updated to reflect the fix; new item #26 added.

## Next up

Priority list still resumes at **item #15 — Rider app offline/network
handling** (Deep Plan §27), unchanged from doc 148. Item #26 (this
session's new finding) sits in P1 alongside the other real functional
gaps, but has no urgency signal of its own yet — pick up whenever the
app owner wants to answer its snapshot-vs-live open question.
