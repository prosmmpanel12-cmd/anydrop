# Handover 164 — 2026-09-22

## Built: Item #23 — Manual Cashback Grants (migration 96)

App-owner decisions (confirmed explicitly, not assumed):
- No automatic % rule at all — admin manually decides amount per
  order/offer.
- Admin also decides the release delay per grant (not a fixed platform
  constant).
- Cashback does not land in the wallet immediately — it's held pending
  and released after the delay, so it lands after any return/cancel
  window has closed.

Built on top of the wallet system already in place from migration 43b
(`credit_wallet()`/`debit_wallet()` already accepted a `'cashback'`
reason, already fully wired as a payment method in checkout — nothing
there needed touching). What was missing was anywhere that decides to
grant cashback and anywhere that holds a grant until release time.

- **`sql/96_migration_manual_cashback_grants.sql`** — new
  `order_cashback_grants` table: customer_id, nullable order_id (a
  grant can be standalone, not tied to any one order), amount, reason,
  status enum (pending/released/reversed), release_at, released_txn_id
  (FK to wallet_transactions), granted_by_admin_id,
  reversed_by_admin_id/reversed_reason, timestamps. Index on
  (status, release_at) for the release cron's scan. Reuses the existing
  `wallets_manage` permission (migration 43b) rather than adding a new
  one.

- **`lib/cashback.php`** (new) — `grant_cashback()` (creates a pending
  row, no money moves), `reverse_cashback_grant()` (cancels a still-
  pending grant — just a status flip since nothing was credited yet),
  `release_due_cashback_grants()` (scans due pending grants, calls
  `credit_wallet()` for each, one at a time so one failure doesn't roll
  back the batch — a failed row stays pending and is retried next run).

- **`crons/release-cashback.php`** (new) — thin entry point calling
  `release_due_cashback_grants()`, registered in `crons/README.md`
  (suggested every 15–30 min). Idempotent — a grant only ever releases
  once.

- **`admin/orders.php`** — order detail modal gained a Cashback section
  (gated on `wallets_manage`, separately from the page's own
  `orders_manage` gate): lists existing grants for that order with
  status/release date and a Reverse button for pending ones, plus a
  Grant Cashback form (amount, release-in-days, reason). Grants fetched
  per-row alongside the existing per-row detail queries (`$lastLoc`
  etc.) — same "cheap at 20/page" approach this file already uses.

**Not built / explicitly out of scope per the app-owner's answers:**
any automatic earning rule, any customer-facing "cashback rate" display,
any admin cashback-history list page across all customers (only the
per-order view inside the existing orders page) — if a standalone
"all cashback grants" admin page is wanted later, `order_cashback_grants`
already has everything needed to build one without a schema change.

**Verification done:** balance-checked (braces/parens/if-endif/foreach-
endforeach) on all 3 touched/new PHP files — all clean.
`credit_wallet()`'s signature and return shape were re-read from
`lib/wallet.php` and confirmed to match the call in
`release_due_cashback_grants()` exactly (positional args, `txn_id` key
on the returned array). No PHP CLI/MySQL in sandbox, so nothing here has
actually been run — migration 96 + a live grant/reverse/release
click-through is still needed before this can be considered done.

## Next priorities (unchanged)

- **#24** Google Sign-In — no code exists yet, needs a decision to start.
- **#26** Restaurant self-service payout requests — no code exists yet;
  open question is whether to freeze the money-model work here or let
  restaurants request payouts live.
- **#16** Support AI chat — blocked on picking an AI provider.

Also still open: full item #3 security hardening (batched for once a
real Maps API key exists), and the standing "real environment" backlog
(every migration from 42b onward including this session's 96, `php -l`
across the whole touched-file history, a real Gradle build, full device
click-through — CI exists per doc 162 but green status on the last
several sessions' worth of code, this one included, is unconfirmed).
