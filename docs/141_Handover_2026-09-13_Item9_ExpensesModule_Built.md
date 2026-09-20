# Handover — 2026-09-13 — Item #9: Expenses module built

## What this session did

Built pending-features **Item #9 — Expenses module**
(`PENDING_FEATURES_PRIORITY_2026-09-12.md`; `docs/accounte.md` item 11:
"no way to record the platform's own operating expenses — server
costs, marketing, salaries, whatever — anywhere in the system").

This was a from-scratch build — grepped the whole codebase first (`grep
-i expense`) and confirmed nothing existed yet beyond the spec
mentions in `docs/accounte.md` and `docs/area_cash_management.md`.

## Files added

- **`backend/sql/93_migration_platform_expenses.sql`** — new
  migration. Two new tables (`expense_categories`, seeded with 7
  defaults; `platform_expenses`), plus new `expenses_view`/
  `expenses_manage` permissions granted to whoever already holds
  `payouts_manage` (same pattern migration 74 used for
  `rider_payouts_view`/`rider_payouts_manage`).
- **`backend/lib/expenses.php`** — all read/write logic:
  `list_expense_categories`, `create_expense_category`,
  `set_expense_category_active`, `record_expense`, `reverse_expense`,
  `list_expenses`, `expense_area_id`, `sum_expenses`.
- **`backend/admin/expenses.php`** — the admin page: filterable list +
  total card, Record New Expense form (with optional receipt upload),
  Reverse action (dialog, same shape as `refunds.php`'s dialogs), and
  a small Expense Categories manage panel (add / enable / disable).

## File changed

- **`backend/admin/_layout_head.php`** — added the `expenses` nav
  entry (Finance group, right after Cash Flow, before Reconciliation),
  and added `'expenses'` to the `$activeNav` docblock's list of valid
  values.

## Key design decisions

**Own table, not a new `platform_ledger` entry_type.** Read
`admin/cash-flow.php` and migration 38 first to check whether
`platform_ledger` (with its existing `manual_adjustment` catch-all
entry_type) was the right place. It isn't: `platform_ledger` is
specifically the UPI merchant account's cash trail — every existing
entry_type corresponds to money that actually moved through that one
account. An operating expense usually never touches it (a server bill
paid by card, salaries paid from a separate bank account) and needs
fields (category, vendor, receipt, payment method) that don't fit
`platform_ledger`'s shape. Same reasoning `refunds` (migration 42b) and
`wallet_withdrawals` already got their own tables instead of
overloading `platform_ledger`.

**Append-only, not editable.** No Edit action anywhere — matches
`recall.md` rule 5 ("wrong entry → reverse, never delete/overwrite"),
same shape refunds/settlements/ledger already use throughout this
codebase. `reverse_expense()` inserts a new row (negative amount,
`reversed_expense_id` pointing at the original) rather than touching
the original row. Guards against double-reversal two ways: refuses to
reverse a row that is itself a reversal (`reversed_expense_id IS NOT
NULL`), and refuses to reverse a row that something else already
reversed (checked via a `SELECT ... WHERE reversed_expense_id = :id`
lookup) — a single mistake can only ever produce one offsetting entry.

**Area-scoped from day one (Item #8 integration).**
`docs/area_cash_management.md` §12 ("Area Filter Everywhere")
explicitly lists Expenses as a surface that should respect admin area
scope, and §30 describes per-area expense tracking. `area_id` is
nullable (platform-wide expenses aren't "for" any one area, same shape
as `restaurants.area_id`). Every list/sum function takes
`$allowedAreaIds` using the exact same null=unrestricted /
array=restricted contract `admin_allowed_area_ids()` and
`admin_list_refunds()` already use — a caller passes
`admin_allowed_area_ids($db, $adminId)` straight through, no
re-deriving. A scoped admin viewing a platform-wide (NULL-area)
expense is denied, matching `admin_can_access_area()`'s existing
"unassigned = denied for scoped admins" rule everywhere else.
Consistent with analytics.php's Item #8 session (doc 140), the Add
-expense and filter Area dropdowns are pre-filtered to the admin's own
scope too, so a scoped admin can't even select an out-of-scope area.

**New permission pair, not reusing `payouts_view`/`payouts_manage`.**
An operating expense is a distinct blast radius from a
restaurant/rider payout — same reasoning migration 42b gives for
`refunds_view`/`refunds_manage` being separate from
`payment_providers_manage`. `roles.php`'s permission grid is fully
dynamic (groups by the `module` DB column), so no `roles.php` changes
were needed — the new keys just appear there automatically once
migration 93 runs.

**Receipt upload accepts PDF, unlike `settlements.php`'s screenshot
upload.** Copied `save_settlement_screenshot()`'s pattern (size cap,
real-content MIME sniff via `finfo`, never trust the extension) into a
new `save_expense_receipt()`, but added `application/pdf` to the
allowed MIME map — an expense receipt is far more likely to be an
emailed invoice PDF than a screenshot. Stored under
`uploads/expense_receipts/`, a new directory (created on first upload,
same `mkdir` pattern as every other upload path in this codebase).

## What's deliberately NOT in this build (future items, not this one)

- **Approval workflow** — `docs/accounte.md` §84 lists "Advanced
  approval/security" as item 12, explicitly *after* Expenses (item
  11) in the priority order. Not bundled in here; every expense
  recorded by an `expenses_manage` admin is final (subject only to
  Reverse).
- **Area cash-closing reconciliation** (`area_cash_management.md`
  §31 — Opening Cash / COD Received / Expenses / Bank Deposit /
  Closing Cash, with a mismatch-explanation requirement) — a
  materially bigger feature (ties into COD cash handling, not just
  expense recording) than this item's literal ask. Flagging for
  whoever picks up the area cash-management vision's remaining
  pieces, not started here.
- **Drill-down from dashboard totals to this list** — that's
  pending-features Item #10 (`accounte.md` item 10), separately
  scoped; not touched this session.
- **Recurring/scheduled expenses** — no such concept anywhere in the
  spec docs; not inferred or added speculatively.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — confirmed
again this session: no PHP CLI (`apt-get install php-cli` → 404 on
`archive.ubuntu.com`, same failure prior sessions logged), no
MySQL/MariaDB, no Docker.

- Manual brace/paren/bracket balance check (reused the Python checker
  prior sessions built) on all 3 new files — clean (0 diff on all
  three counts for each file).
- Manual `foreach(...): ... endforeach;` and `if(...): ... endif;`
  pair-count check on `admin/expenses.php` (the highest-risk file,
  alternate PHP template syntax) — 8/8 foreach pairs, 9/9 if pairs.
- Traced the nesting by hand around the two trickiest spots: the
  table's per-row `if ($canManage)` block wrapped inside the outer
  `if (empty($expenses)) ... else ... endif`, and the page-bottom
  `if ($canManage): ... endif;` wrapping the Add-expense form, the
  category-manage panel, and the per-row Reverse `<dialog>` loop —
  both confirmed to close correctly, no cross-wired endif.
- Confirmed `admin_area_breadcrumb_compact(array $area, array
  $areaById): string`'s actual signature in `_bootstrap.php` before
  calling it, rather than assuming from `roles.php`'s usage.
- Confirmed `payouts_manage` (used as this migration's "grant to
  whoever already has X" anchor permission) actually exists as a key
  (migration 29) and that migration 74 already used the identical
  grant-pattern successfully.
- Confirmed via grep that migration 93 is the correct next number (92
  is the current highest; the apparent "gap" at 89 is a pre-existing,
  unrelated numbering quirk between doc-numbers and migration-numbers,
  not something this session needs to fix).

**Not build/device-verified.** Before trusting live: run migration 93,
then click through — record an expense (with and without a receipt,
with and without an area), confirm it appears in the list and the
Total card updates; as a scoped test admin, confirm only in-scope
(and no platform-wide) expenses show; Reverse an entry, confirm the
offsetting row appears and the Total nets back down, and confirm a
second Reverse attempt on the same original is rejected; add a new
category and confirm it appears in the Add-expense dropdown
immediately; disable a category and confirm existing expenses still
show its name while it drops out of the Add-expense dropdown (but
stays selectable as a filter).

## Where Item #9 stands now

**Core recording/listing scope DONE.** Category management, area
-scoped recording, filtering, reversal, and receipt upload are all
built and wired into the nav. Approval workflow and area cash-closing
reconciliation are explicitly out of scope for this item (see above).

## Next up

**Item #10 — Drill-down reports** is next in
`PENDING_FEATURES_PRIORITY_2026-09-12.md`'s priority order: dashboard
totals (revenue, commission, payouts) currently have no way to click
through to the underlying transaction list. Alternatively, the app
owner may want the still-open `reconciliation.php` area-scoping
question (flagged since doc 139, genuinely undecided, not unstarted
work) resolved before moving further down the list — same option
noted at the end of doc 140.

**Recommended before either:** this is now the third consecutive
session's worth of admin-panel PHP shipped with zero real
verification (this session's Expenses module, plus Item #8's
settlements/rider-settlements/cash-flow/refunds/analytics scoping) —
worth a real PHP CLI + MySQL + live click-through pass sooner rather
than later, same standing recommendation Item #2 on the priority list
has been making since 2026-09-12.
