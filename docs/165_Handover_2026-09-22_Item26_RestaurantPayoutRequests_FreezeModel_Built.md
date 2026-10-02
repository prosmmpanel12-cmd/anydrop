# Handover 165 — 2026-09-22

## Built: Item #26 — Restaurant Self-Service Payout Requests (migration 97)

App-owner decision (confirmed explicitly, 2026-09-22): **FREEZE model**,
same user-facing behavior as the rider payout flow — amount is fixed
the moment the restaurant requests it. If `current_due` moves between
request and approval/completion (new orders settle, refunds land),
this request's amount never changes; the difference shows up in the
restaurant's NEXT request.

Mechanically this could NOT be a straight copy of rider_payout.php's
design, because restaurants have no dedicated `earnings_balance` column
the way riders do — `restaurants.current_due` is a shared running
ledger figure touched by every order/refund/settlement. So instead of
debiting a balance at request time (what the rider flow does), this
flow only *reads* `current_due` to snapshot a `amount` at request time,
and defers all actual money movement to completion, where it calls the
EXISTING `lib/ledger.php` `record_settlement()` — the exact same write
path `admin/settlements.php`'s manual "Pay Now" button already uses.
Net effect: `current_due` only ever moves at the same step it always
did; this feature adds a request/approval workflow in front of that
step, it does not change what moves it.

Built, none run/tested (no PHP CLI/MySQL in sandbox, balance-checked
only, same standing limitation as every backend session):

- **`sql/97_migration_restaurant_payout_requests.sql`** — new
  `restaurant_payout_requests` table: restaurant_id, amount (frozen),
  current_due_snapshot (audit-only), bank details copied in as an
  immutable snapshot from `restaurant_bank_details`, 4-state lifecycle
  (requested → approved → completed, or rejected from either of the
  first two — no 'processing' step, since restaurant settlements have
  never had one), settlement_payment_id FK linking a completed request
  to the `restaurant_payments` row `record_settlement()` created for it.
  New `restaurant_payout_min_amount` app_setting (₹500 default). New
  `restaurant_payouts_view`/`restaurant_payouts_manage` admin permissions
  (separate from both `payouts_view`/`manage` used by admin-initiated
  settlements, and `rider_payouts_view`/`manage` used by the rider
  flow), auto-granted to every role that already holds the
  corresponding `payouts_*` permission.

- **`lib/restaurant_payout.php`** (new) —
  `get_restaurant_payout_eligibility()` (what the app screen needs:
  payable amount, minimum, whether an open request already exists),
  `request_restaurant_payout()` (creates the row, locks the restaurant
  row FOR UPDATE purely to make the open-request check atomic — does
  NOT write to `restaurant_due_ledger`), `approve_restaurant_payout_
  request()` (pure status flip), `complete_restaurant_payout_request()`
  (the only money-moving step — calls `record_settlement()` with the
  frozen amount), `reject_restaurant_payout_request()` (pure status
  flip — nothing to reverse since current_due was never touched at
  request time, unlike the rider flow's reject which must credit back
  an up-front hold).

- **`admin/restaurant-payouts.php`** (new) — admin queue mirroring
  `admin/rider-payouts.php`'s shape but simplified: no 'processing'
  step, no batch pay (restaurant settlements have never had either).
  Approve / Complete (UTR + optional screenshot, reusing settlements.php's
  screenshot-validation pattern) / Reject actions. Registered in
  `admin/_layout_head.php`'s nav under Finance.

- **`api/v1/restaurant/payout.php`** (new) — GET returns eligibility +
  history, POST takes an empty body (unlike the rider endpoint, amount
  and bank details are never supplied by the caller — both are derived
  server-side).

- **Restaurant Android app**: new `PayoutRequestActivity.kt` +
  `activity_payout_request.xml` + `item_payout_request_row.xml` (a
  "currently payable" card with a single Request Payout button — no
  amount/bank-detail form, since neither is user-supplied — plus a
  simple inflate-per-row history list, no RecyclerView needed for a
  realistically short list). New "Payout Requests" row in
  `AccountFragment`/`fragment_account.xml`, right after Statement
  (grouped with the other money-related rows). New `ApiService`
  endpoints + `Models.kt` classes (`RestaurantPayoutEligibility`,
  `RestaurantPayoutRequestItem`, `RestaurantPayoutStatusResult`,
  `RequestRestaurantPayoutResult`). Registered in `AndroidManifest.xml`.

**Verification done:** balance-checked (braces/parens/if-endif/foreach-
endforeach) on every new/touched PHP file — all clean.
`record_settlement()`'s signature and `restaurant_bank_details`/
`admin_permissions`/`admin_role_permissions` schemas were all re-read
directly from the live dump before writing the migration (caught and
fixed two mistakes before finalizing: the permissions table column is
`module` not `category`, and the grant inserts needed `INSERT IGNORE`
rather than `ON DUPLICATE KEY UPDATE` to match this codebase's own
established convention for that table). All Android layout IDs
cross-checked 1:1 against their Kotlin binding usage — no mismatches.

**Not built / explicitly out of scope:** no "processing" intermediate
status (restaurant settlements have never had one, so adding it here
would invent a step this codebase's own precedent doesn't support), no
batch pay (restaurant payouts aren't currently a volume problem the way
monthly rider pay was when that got built).

**Still pending before this can be considered done:** migration 97 run,
`php -l`, and a live click-through (request as a restaurant with
verified bank details + negative current_due → confirm the FROZEN
amount shows correctly → Approve → Complete → confirm
`restaurant_payments`/`restaurant_due_ledger` both get a
`settlement_to_restaurant` row exactly as Pay Now already produces →
confirm current_due moved by the frozen amount, not whatever
current_due happened to be at Complete time → also test the
`request_already_open` refusal and Reject from both states).

## Next priorities (unchanged)

- **#24** Google Sign-In — no code exists yet, needs a decision to start.
- **#16** Support AI chat — blocked on picking an AI provider.

Also still open: full item #3 security hardening (batched for once a
real Maps API key exists), and the standing "real environment" backlog
(every migration from 42b onward including 96/97 this week, `php -l`
across the whole touched-file history, a real Gradle build, full device
click-through).
