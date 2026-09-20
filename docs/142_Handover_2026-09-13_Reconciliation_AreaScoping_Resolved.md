# Handover — 2026-09-13 — reconciliation.php area-scoping resolved

## What this session did

Resolved the open design question flagged since doc 139: *"is a
data-integrity mismatch even an area-scoped concept?"* — by actually
reading every check `lib/reconciliation.php`'s `run_reconciliation_scan()`
performs, rather than guessing or leaving it unstarted.

## The answer

**Mostly yes, with 2 principled exceptions.** Of the 11 flag types the
scan produces:

- **9 are restaurant-attributable** — every order/refund/settlement
  -based check already resolves and stores a `restaurant_id` on its
  flag row (`reconciliation_flags.restaurant_id`, present since
  migration 66, just never read for scoping until now):
  `payment_confirmed_order_not_paid`, `paid_upi_order_missing_transaction`,
  `wallet_order_missing_debit`, `order_multiple_successful_transactions`,
  `refund_missing_ledger_entry`, `wallet_refund_missing_credit`,
  `wallet_refund_unexpected_ledger_entry`, `order_refunded_no_refund_record`,
  `settlement_missing_ledger_entry`. Every restaurant belongs to an
  area, so these flags do too.
- **2 are genuinely area-less by definition**, not by oversight:
  `wallet_balance_drift` (a customer's own wallet vs. their own
  transaction history — a customer isn't scoped to an area the way a
  restaurant is) and `platform_balance_mismatch` (literally a single
  whole-platform total across every restaurant's `current_due` — it
  cannot belong to one area since it's the SUM across all of them).

So the resolution isn't "area-scope everything" or "leave it
unscoped" — it's genuinely mixed, and now the code reflects that split
exactly.

## What changed

**`backend/admin/reconciliation.php`** only — no schema change needed
(`reconciliation_flags.restaurant_id` already existed; just wasn't
being joined against `service_areas`/`restaurants.area_id` before).

- Added `admin_allowed_area_ids()` / `admin_can_access_area()` calls,
  same Item #8 contract every other page this month uses.
- List query: a restaurant-linked flag is included only if that
  restaurant's `area_id` is in the admin's scope; the 2 platform-wide
  flag types are always included via an `OR f.flag_type IN (...)`
  clause, regardless of scope.
- Counts cards (Open Critical / Open Warning / Total Open): same
  condition applied, so the cards never disagree with the list below
  them.
- Resolve/Ignore POST handlers: re-resolve the flag's restaurant's
  `area_id` server-side before allowing the action (never trust the
  form) — same "re-resolve, don't trust the form" shape
  `refunds.php`'s `admin_refund_area_id()` already established.
- On-screen note for scoped admins, matching the wording pattern
  `refunds.php`/`analytics.php` already use.

## A real bug caught and fixed mid-session

First pass wrote the Resolve/Ignore area check as:

```php
admin_can_access_area($db, $adminId, admin_reconciliation_flag_area_id($db, $flagId))
```

where `admin_reconciliation_flag_area_id()` returns `null` for the 2
platform-wide flag types (they have no `restaurant_id` at all, so the
`JOIN restaurants` in that lookup returns no row). But
`admin_can_access_area()`'s own contract (see its kdoc in
`lib/admin_area_scope.php`) is that `null` means **denied for a scoped
admin** — that's the correct behavior for an *unassigned* restaurant,
but wrong here: a platform-wide flag isn't "unassigned," it genuinely
has no restaurant, and the whole point of this session's change is
that a scoped admin should still be able to act on those 2.

Caught this by re-reading `admin_can_access_area()`'s actual null
-handling instead of assuming, and fixed it by adding a separate
`admin_reconciliation_flag_is_platform_wide()` check that the POST
handler runs **first** — if true, the area check is skipped entirely;
only restaurant-linked flags go through
`admin_can_access_area()`/`admin_reconciliation_flag_area_id()` at
all. Both new helper functions are documented in the file explaining
this exact reasoning, so a future reader doesn't have to rediscover it.

This is exactly the kind of bug the "read the actual function
signature/contract before calling it" habit (already used earlier
this week for `admin_area_breadcrumb_compact()`) is meant to catch —
worth flagging in this handover since it would have been a real,
live-breaking regression (scoped admins silently unable to
resolve/ignore 2 entire flag types) if shipped as first-drafted.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — no PHP
CLI, no MySQL (confirmed again: `apt-get install php-cli` still 404s
on `archive.ubuntu.com`).

- Comment-stripped brace/paren/bracket balance check (wrote a small
  Python pass that excludes `/** */` and `//` comment lines before
  counting, since raw full-file counting flags false positives on
  parenthetical asides in doc-comment prose — confirmed this
  false-positive class against a known-good file, `refunds.php`,
  which balances at 0 with the raw counter; `reconciliation.php`'s
  raw counter showed a 1-paren "diff" that traced entirely to English
  prose in the header comment, not code) — final result: braces
  31/31, parens 171/171, brackets 80/80, all clean.
- `foreach(...): ... endforeach;` and `if(...): ... endif;` alternate
  -syntax pair-count check — 3/3 and 9/9.
- Manually traced the Resolve/Ignore POST handler logic against
  `admin_can_access_area()`'s actual documented null-handling (not
  assumed) — this is what caught the platform-wide-flag bug above.
- Confirmed `reconciliation_flags.restaurant_id` was already nullable
  and already populated correctly by 9 of the 11 checks in
  `lib/reconciliation.php` by reading that file's actual scan logic
  rather than the table schema alone.

**Not build/device-verified.** Needs, specific to this session's
change: as a scoped test admin, confirm only in-area
restaurant-linked flags show in the list and counts; confirm the 2
platform-wide flag types still show AND remain Resolve/Ignore-able for
that same scoped admin (this is the exact case the mid-session bug fix
addresses — worth double-checking live); confirm a hand-crafted POST
attempting to Resolve/Ignore an out-of-scope restaurant-linked flag is
still rejected server-side, not just hidden from the list.

## Where this leaves the finance-RBAC area-scoping work

With this, every admin finance page flagged across Item #8's sessions
(settlements, rider-settlements, cash-flow, refunds, analytics) plus
this standalone follow-up is now area-scoped, each with a documented,
reasoned answer for any page/flag-type that stays intentionally
unrestricted (New Customers/Avg LTV on analytics.php;
wallet_balance_drift/platform_balance_mismatch here) rather than
either blanket-scoping everything or leaving gaps unexamined.

## Next up

Back to `PENDING_FEATURES_PRIORITY_2026-09-12.md`'s priority order:
**Item #10 — Drill-down reports** (`accounte.md` item 10) — dashboard
totals (revenue, commission, payouts) currently have no way to click
through to the underlying transaction list.

**Recommended before either:** this is now four sessions running of
admin-panel PHP shipped with zero real build/device verification
(Item #8's five pages, this session's Expenses module, and this
reconciliation follow-up) — worth a real PHP CLI + MySQL + live
click-through pass sooner rather than later, same standing
recommendation Item #2 on the priority list has been making since
2026-09-12. The bug caught and fixed mid-session here (a scoped admin
silently unable to act on platform-wide flags) is a concrete example
of the kind of issue that a real test pass would catch immediately
but a code-only review can miss on a first draft.
