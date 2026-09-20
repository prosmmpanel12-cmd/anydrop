# Anydrop — Pending Features, Priority Order

**Prepared:** 2026-09-12
**Method:** All 159 docs read; every claim cross-checked against actual code
(backend PHP, all 4 Android apps, SQL migrations) rather than trusted at face
value — `recall.md`, `PENDING.md`, and `docs/restorent/00_Status.md` all
contain stale entries for work that was actually completed later. Items below
are only the ones genuinely confirmed missing or incomplete in the code as it
stands today.

Reasoning for the order: live money and live orders are already flowing
through this platform, so anything that protects that money or that traffic
from abuse outranks anything that's a pure feature addition. Verification
work outranks new features too, since several recent sessions' worth of code
has never been run against a real PHP/MySQL/Android build. Cosmetic and
"someday" items sit at the bottom on purpose.

---

## P0 — Do before anything else (money/traffic safety, live already)

### 1. ~~`otp_length` mismatch~~ — DONE 2026-09-12 (corrected same session)
~~Login OTPs (`customer/restaurant/rider-request-otp.php`,
`payout-bank-details-request-otp.php`) default to 6 digits; pickup OTP
(`orders/create.php`) defaults to 4. Flagged in doc 131 (2026-09-12), never
resolved. Needs one decision (4 or 6) and one matching code change —
smallest item on this whole list, do it first.~~
**First attempt was wrong** — standardized both on 4 without checking
the Android apps first. The Restaurant and Rider apps' `OtpVerifyActivity`
uses six hardcoded, auto-advancing digit boxes (blocks submit below 6
characters), and the Rider bank-details OTP dialog has `maxLength="6"`
— a 4-digit OTP would have locked users out of login and bank-detail
verification entirely. Caught and reverted before being logged as final.

**Actual root cause:** login OTP and pickup OTP were sharing one
`app_settings` key (`otp_length`), with only the *code-level fallback*
differing (6 vs 4) — invisible today because no DB row exists yet, but
migration 85 seeds that shared key to `4`, which would break the
6-digit login/bank-OTP screens the moment that migration actually runs
against a live DB.

**Real fix:** split into two independent keys.
- `login_otp_length` (new, default 6) — now used by
  `customer-request-otp.php`, `rider-request-otp.php`,
  `restaurant-request-otp.php`, `payout-bank-details-request-otp.php`.
- `otp_length` (unchanged, default 4) — stays pickup/delivery-OTP-only,
  used only by `orders/create.php`, matching its original meaning in
  `01_schema.sql`.
- New migration `87_migration_login_otp_length_setting.sql` seeds
  `login_otp_length` = 6 and corrects migration 85's now-stale
  `otp_length` description (via `UPDATE`, not editing the shipped
  migration file).

**Not build/device-verified** — static read-through + grep confirming
the Android hardcoded-6 UI, no PHP CLI/MySQL in this sandbox to run it
for real. See item #2, next up.

### 2. Full build / device / live-DB verification pass — STATIC PASS DONE this session, real verification still blocked
Every session since roughly mid-August has shipped "not build-verified" —
this sandbox has never had PHP CLI, live MySQL, or an Android toolchain.
That means the entire Rider App, the Cash Flow/ledger fixes, wallet
withdrawal, rider payout batching, and everything from the last month of
work is running on hand-checked syntax only, never a real compile or a real
query. This is the single biggest risk on the whole platform right now —
recommend doing this before adding anything else below.
- Run every pending migration (through 86) against the real DB, in order.
- `php -l` every touched file, or just let a real request hit each endpoint.
- Real Gradle build for Customer, Restaurant, and Rider apps.
- Live click-through: place a COD order end-to-end, place a UPI order
  end-to-end, run a rider through accept → pickup → deliver, run a
  settlement, run a refund.
- Run `backfill-cod-payout-payable.php --dry-run` then for real (needed
  before trusting any restaurant's `current_due` figure).

**2026-09-12 — confirmed this sandbox genuinely cannot do any of the
above:** no PHP CLI, no MySQL/MariaDB/SQLite, no Docker, no network
(`apt-get install php-cli` → 403). Real compile, live DB, and Gradle
builds all remain fully blocked — that part of this item is not
closeable here, needs the app owner's real dev environment.

**What WAS done as the closest available substitute — a full static
structural pass:**
- Wrote a Python brace/paren/bracket/quote-balance checker (no PHP
  grammar awareness, just structural) and ran it across all 256
  backend `.php` files. 12 flagged; traced every one to its exact
  line. **All 12 were false positives** — literal apostrophes in
  visible HTML text (`restaurant's`, `doesn't`, `can't`, etc.) and one
  JS regex character class (`rider-map.php`'s `/[&<>"']/g`) that a
  checker with no PHP/HTML/JS mode-switching misreads as string
  delimiters. No real PHP structural bugs found.
- Ran the same balance check across all SQL migration files (93 total
  in `backend/sql/` — 86 plain-numbered plus 7 letter-suffixed
  variants: 11b, 11c, 12b, 42b, 43b, 66b, 76b) — clean, no unbalanced
  parens/quotes in any of them. (Correction: an earlier pass of this
  doc undercounted this as 87 by missing the letter-suffixed files.)
- **Real finding, not a false positive (now fixed):** migration
  numbers **42, 43, and 76 were each used by two different files**.
  Checked table-level overlap within each pair first — none found
  (each file in a pair alters/creates distinct tables), so this was a
  numbering/bookkeeping problem, not a data-corruption risk.
  **Fix applied:** for each pair, determined which file was actually
  assigned that number first (cross-checked against recall.md's own
  dated session log and file content — e.g. migration 42's paytm
  auto-verify/dedupe work is called out in recall.md as pre-existing
  and already using 41/42/43 before the same-day refund/wallet
  sessions independently reused 42/43; 76's rider-payout-batch file
  is dated 2026-09-09 vs. notification-type-account's 2026-09-05), and
  renamed the later file in each pair using this codebase's existing
  `<number><letter>_` convention (already used for 11b/11c/12b/66b):
  - `42_migration_refund_system.sql` → `42b_migration_refund_system.sql`
  - `43_migration_customer_wallet.sql` → `43b_migration_customer_wallet.sql`
  - `76_migration_rider_payout_batch.sql` → `76b_migration_rider_payout_batch.sql`

  Also updated: each renamed file's own header comment (`Migration
  42:` → `Migration 42b:`, etc.), and every prose cross-reference to
  the old number in the files that actually depend on that migration
  (`backend/admin/refunds.php`, `backend/lib/refunds.php`,
  `backend/lib/orders.php`, `backend/admin/customers.php`,
  `backend/api/v1/orders/create.php`, `backend/lib/wallet.php`,
  `backend/lib/reconciliation.php`, `backend/admin/rider-payouts.php`,
  `backend/lib/rider_payout.php`, plus the matching passages in
  `recall.md` and the relevant `docs/*.md` handover files) — checked
  each reference's content against the two candidate files before
  changing it, so mentions that actually belong to the untouched
  paytm/dedupe/notification-type migrations (e.g.
  `backend/lib/payment/UpipeProvider.php`, `backend/admin/
  rider-detail.php`, `docs/rider/99_Handover_2026-09-05_
  RiderNotifications_Backend_Partial.md`) were correctly left alone.

  **77 is intentionally left unfilled** — following this repo's own
  precedent (11b/11c/12b/66b already sit alongside gapless numbering
  rather than backfilling), no migration renumbers to 77 or shifts
  anything after it. Still open: **run `42b`, `43b`, and `76b` on a
  real DB in numeric-then-letter order** (i.e. after their same-number
  base migration, before the next plain number) to confirm no
  ordering-dependent breakage — not verifiable in this sandbox.

**Still fully open, needs a real environment:** every bullet in the
original scope above (real migration run, `php -l`, Gradle builds,
live click-through, the backfill script's dry-run then live run).

**New finding, 2026-09-13 (not fixed this session — found while reading
`lib/dispatch.php` for item #8, out of scope for that task):**
`crons/cleanup-rider-locations.php` references an `is_flagged` column
on `rider_locations` and cites "Migration 89" in its own doc-comment —
but no migration numbered 89 exists anywhere in `backend/sql/`, and
`is_flagged` isn't in `01_schema.sql`'s `rider_locations` definition
either. This cron would error (`Unknown column 'is_flagged'`) the
moment it's actually run against a real DB. Needs a real migration
adding the column (and deciding what actually sets `is_flagged = 1`,
since no code path doing that was found either) before this cron can
be trusted — likely belongs with item #3's fraud-detection work below,
not fixed here since it's unrelated to item #8.

### 3. Security hardening — IN PROGRESS, three gaps closed this session, rest batched for later
`docs/security.md` was explicitly "Not started" as a whole at the start of
this session; no longer accurate (see that doc's own updated status line).
Real user payments and real UPI credentials are already live, so this was
never a someday item.

**Done this session — restaurant + restaurant-staff login brute-force
protection:** grepped every login endpoint before starting; found
`restaurant-login.php` and `restaurant-staff-login.php` had **zero**
brute-force protection (plain `password_verify()`, no attempt counter,
no lockout, no IP throttle) — a real gap given these are the two
password-based logins protecting restaurant owner accounts (payout
bank details, order data) and staff accounts. Admin login already had
this (migration 51); these two were missed since restaurant_staff
didn't exist yet at the time.
- New migration `88_migration_restaurant_login_rate_limit.sql`: adds
  `failed_login_attempts` / `locked_until` to both `restaurants` and
  `restaurant_staff`, plus a new shared `login_attempts` table
  (`actor_type` ENUM so one spraying IP is throttled across both
  endpoints together, not with separate budgets to split traffic
  across).
- New `backend/lib/login_throttle.php`: generalizes
  `lib/admin_login_throttle.php`'s two-layer design (per-account
  lockout + per-IP rolling-window throttle) over `$actorType`/`$table`
  instead of one hardcoded table, with a table-name allow-list so
  nothing caller-controlled ever reaches raw SQL.
- Both endpoints now: check IP throttle first (before touching the
  DB), then per-account lockout, then password — same generic
  `invalid_credentials` for unknown-identifier/wrong-password (doesn't
  leak whether an email/username exists), distinct `account_locked` /
  `too_many_attempts` once brute-forcing is already evident.
- Balance-checked (braces/parens) on all 3 touched PHP files — no PHP
  CLI in this sandbox, so **not lint/build/live-DB verified.**

**Correction (2026-09-12, later same session):** the "payment/UTR
endpoints need rate limiting" note above was wrong. Traced
`PaymentService::submitUtr()`/`submitRiderDepositUtr()` and
`UpipeProvider::submitUtr()`/`tryAutoVerify()` before touching
anything: both UTR-submit endpoints are already scoped to the
caller's own transaction row (can't be used to guess at someone
else's), and `submitUtr()` already has a per-transaction
`utr_attempts` cap (migration 41), a 12-digit format check, a time-
window gate, and a UNIQUE constraint on `utr` — a stronger, more
correctly-scoped defense than IP/account rate limiting would add on
top (a fresh order gets a fresh attempt budget instead of penalizing
a shared IP). **No further work needed on these two endpoints.**
Same check on the OTP-request endpoints
(`customer/restaurant/rider-request-otp.php`) — all three already
have a per-email cooldown (`otp_request_cooldown_seconds`). The
actually-open general-rate-limiting gap is the plain public
data-browsing endpoints (`search.php`, `restaurants/list.php`,
`home/*.php`) — lower severity (no credentials/money at stake, just
scraping/DoS resistance), not yet started.

**Update 2026-09-12 (later same session):** general rate limiting on
public browse endpoints is ~~open~~ **done** — migration 90,
`lib/rate_limit_public.php`, wired into `search.php` and
`restaurants/list.php`. `home/*.php` (category-items, popular-items,
offers-browse) was scoped as search/listings' companion here but not
actually wired yet — same function is ready to reuse (`rate_limit_check_public('home_<name>')`),
just needs the three call sites added; small enough to fold into
whichever session revisits this area next, not urgent enough to justify
reopening this one for.

**Update 2026-09-12 (later still, same session):** the `home/*.php`
follow-up above is ~~open~~ **done.** Added the identical
`rate_limit_check_public('home_<name>')` call — same placement as
`search.php`/`restaurants/list.php` (before `require_auth('customer')`,
after the method check, second layer on top of the existing auth
requirement, not a replacement for it) — to all three endpoints, each
under its own label so one endpoint's traffic never eats another's
budget:
- `category-items.php` → `home_category_items`
- `popular-items.php` → `home_popular_items`
- `offers-browse.php` → `home_offers_browse`

`promo-banners.php` was not touched — it wasn't part of this doc's
original `home/*.php` scope (only category-items, popular-items, and
offers-browse were named), so left alone rather than silently expanding
scope; flag as an open question if the app owner wants it covered too.

Balance-checked (braces/parens) on all three touched files, diffed
against the pre-edit versions to confirm each change is isolated to the
`require_once` + rate-limit-check lines — **not lint/build/live-DB
verified**, same sandbox limitation as every other PHP change in this
doc (see item #2).

**Item #3 (Security hardening) is now fully closed except the
explicitly-batched Maps-key/cert-pinning/HMAC/Play-Integrity/
root-detection group, which stays deliberately deferred per the app
owner's own instruction to do those together, later.**

**Still open — app owner's explicit call (2026-09-12): batch these
together and do them last, once the real Maps key exists, rather than
picking them off one at a time** (`docs/security.md` updated to match):
- Google Maps API key restrictions in Cloud Console (package + SHA-1 +
  API restriction) — the literal blocker; do this first once the batch
  starts, everything else below can follow.
- SSL certificate pinning (customer + restaurant + rider apps) — without
  this, anyone can proxy and read/modify traffic with a fake root CA.
- HMAC request signing on backend endpoints.
- Play Integrity API check.
- Root/debugger/emulator detection (defense in depth).

### 4. Rider fraud/abuse controls (Deep Plan §26) — DONE 2026-09-12
OTP attempt-limits already worked. Closed out the rest this session:
- ~~Impossible-speed detection~~ — DONE. `speed_kmh` was stored but never
  validated; `api/v1/rider/location.php` now compares each ping against
  the rider's previous known position (`haversine_km()`, migration 89) and
  flags `impossible_speed` past a tunable km/h threshold.
- ~~Large coordinate-jump detection~~ — DONE, same migration 89 change,
  flags `large_jump` on straight-line distance alone, independent of
  elapsed time.
- ~~Stale-GPS detection~~ — already existed before this session
  (`backend/admin/rider-map.php`'s `STALE_MINUTES`), just hadn't been
  cross-checked against this list yet.
- **Idempotency, re-audited and corrected 2026-09-12:** the original note
  above ("only 4 endpoints have it") undercounted — `orders-accept.php`,
  `orders-pickup.php`, `orders-deliver.php` already had the *race-safety*
  half (conditional UPDATE + rowcount, so two different requests can never
  both succeed), which is a different guarantee from true idempotency (one
  real request, retried by a flaky connection, should get the same success
  back — not an error for an action that already happened). That second
  half was genuinely missing: a rider whose connection dropped right after
  a successful accept/pickup/deliver, then retried, would get
  `offer_expired` / `invalid_state` for something that had actually
  already succeeded. Fixed in all three — each now checks up front whether
  this rider already put this order in exactly the end-state the endpoint
  produces, and replays the original success response instead of erroring.
  `orders-reject.php` was re-checked too and needed no change — it was
  already written to treat "nothing left to reject" as success, not an
  error, which is the same idempotent shape.

### 5. `seed-admin.php` — live web-accessible admin-creation backdoor — FIXED 2026-09-13
Found 2026-09-13 during a deep-dive merge of `docs/AnyDrop_Admin_Management_Plan.md`
+ `docs/AnyDrop_Current_Admin_Gaps_India_Scale.md` (see
`docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md`, item
P1-4, for full detail) — not previously tracked in this doc or
`security.md`. `backend/scripts/seed-admin.php` was a live PHP file,
reachable over HTTP, gated only by a hardcoded default key literally
named `SEED_ME` in a `?key=SEED_ME` query parameter — a key that was
also spelled out in the file's own usage-example comment, so it was
effectively public to anyone who ever read the file.

**Fixed same day, both safeguards from the original writeup, done
together rather than either/or:**
1. The key now comes from a new `SEED_ADMIN_KEY` constant in
   `config/config.php` (same "define a constant, change it before
   deploying" convention as the existing `APP_SECRET`/`CRON_SECRET`) —
   compared with `hash_equals()`, not `!==` (timing-safe). A
   `getenv()`-based key was considered and rejected: this project's
   hosting target is InfinityFree-style shared hosting (per the
   script's own comment), which generally has no environment-variable
   support, so an env-var fix would've been a fix that doesn't actually
   work on the real deployment target.
2. **Independent of the key entirely** (the safeguard that actually
   matters if an operator forgets to change the key or forgets to
   delete the file): the script now refuses to run at all if any admin
   already holds the Super Admin role, checked before even looking at
   the submitted username/password. Turns "always-live backdoor" into
   "only works on a genuinely empty install," which is what this
   script was only ever meant to be used for.

Not build/device-verified (no PHP CLI/MySQL in this sandbox, confirmed
again) — manual comment-stripped brace/paren/bracket balance check on
both changed files came back clean (7/7 braces, 26/26 parens, 6/6
brackets on `seed-admin.php`), and the `admin_roles.name = 'Super
Admin'` string was checked against migration 29's actual seed value to
confirm an exact match, not just assumed.

---

## P1 — Real functional gaps, no safety risk but genuinely missing

### 6. Support Ticket System — Rider, Restaurant, Customer entry points — FULLY DONE 2026-09-12 (backend + all 3 Android apps)
**Correction to this doc's own earlier claim:** a previous pass here
mistakenly listed this as "already built" — it isn't, not fully. What
actually exists: the DB schema (`raiser_type` ENUM already includes
`customer`/`restaurant`/`rider`), the ticket/message library
(`lib/support.php` — `create_ticket()`, `add_ticket_message()`,
`update_ticket_status()`, etc.), and an admin-side view/reply page
(`admin/support.php`). **What does NOT exist: any way for a customer,
restaurant, or rider to actually raise a ticket.** No `api/v1/customer/
support-*.php`, `api/v1/restaurant/support-*.php`, or `api/v1/rider/
support-*.php` endpoint calls into `lib/support.php` — `admin/support.php`
is the only caller anywhere in the codebase. No support-ticket screen
exists in the Customer, Restaurant, or Rider Android app either
(confirmed — no matching file in any of the three). Net effect: nobody
outside the admin panel can currently create a ticket at all, which makes
the admin panel's queue permanently empty in practice.
**To close this:** backend needs one raise/list/reply endpoint set per
role (thin wrappers around the existing `lib/support.php` functions,
same pattern refunds/wallet-withdrawal already use), then a matching
"My Tickets" + "Raise a Ticket" screen in all three apps (Customer,
Restaurant, Rider). Per app-owner instruction (2026-09-12): build all
three apps' entry points together, not staggered.

**Backend done this session, all three roles built together per the
app-owner's own instruction above:**
- `lib/support.php` gained three small helpers (all additive — diffed
  against the pre-edit file to confirm nothing else moved):
  `list_tickets_for_raiser()` (summary rows, newest-active first, same
  `updated_at` ordering `admin/support.php`'s own queue already uses),
  `order_belongs_to_raiser()` (guards the optional `order_id` a raiser
  attaches — without it, any customer/restaurant/rider could link a
  ticket to an order that isn't theirs by guessing an id; column
  checked is a hardcoded lookup keyed by `$raiserType`, never built
  from request input, so no injection surface), and
  `ticket_belongs_to_raiser()` (ownership guard for the detail/reply
  endpoints below).
- Two new endpoints per role (6 files total), identical shape across
  Customer/Restaurant/Rider, only the `require_auth()` type and
  raiser id source differ:
  - `support-tickets.php` — `GET` lists the caller's own tickets,
    `POST` raises a new one (`category`, `description` required;
    `order_id`/`subject`/`attachment_url` optional). `attachment_url`
    is a plain string field, same convention `customer/addresses.php`
    already uses for `photo_url` — upload the file via whatever
    image-upload endpoint the app already has (e.g. the pattern
    `customer/address-photo.php` established), then pass the returned
    URL here; these new endpoints don't accept multipart themselves.
  - `support-ticket-detail.php` — `GET ?ticket_id=` returns the full
    thread (`fetch_ticket_with_messages()`, minus `assigned_admin_id`
    and `raiser_name` — internal-admin/redundant fields with nothing
    for a raiser to act on), `POST` appends a reply. Both reject with
    a generic `not_found` (not a distinguishable "wrong owner" error)
    if the ticket doesn't exist OR belongs to someone else — doesn't
    confirm/deny another party's ticket id is even valid, same
    don't-leak-existence spirit `require_auth()` already applies to
    login. A reply attempt on an already `resolved`/`closed` ticket is
    rejected (`ticket_closed`) rather than silently reopening it,
    matching `update_ticket_status()`'s own transition rules.
  - Restaurant staff note: `require_auth('restaurant')` always returns
    the restaurant's own id as `owner_id` even for a staff login
    (migration 63), so a ticket raised or replied to by staff is
    attributed to the restaurant as a whole, not the individual staff
    member — matches the schema (no staff-level raiser concept) and
    matches how every other restaurant-side write in this codebase
    already attributes to the restaurant.
  - Rider note: `lib/support.php`'s existing `delivery_issue`
    auto-notify (fires whenever a `delivery_issue` ticket's linked
    order has an assigned rider) still fires unchanged when a rider
    raises that ticket on their own order — a harmless self-
    notification, not special-cased, since touching that shared logic
    for one raiser type risks affecting the customer/restaurant call
    sites too.
- Balance-checked (braces/parens/brackets) on the modified library file
  and all 6 new endpoint files, and diffed the library file against its
  pre-edit version — clean. **Not lint/build/live-DB verified**, same
  sandbox limitation as every other PHP change in this doc (item #2):
  in particular, `order_belongs_to_raiser()`'s dynamic
  `{$column} = :rid` interpolation reads correctly by inspection but
  has not been run against a live DB.

**Still fully open:** the Android side — a "My Tickets" + "Raise a
Ticket" screen in all three apps (Customer, Restaurant, Rider), per the
app-owner's own instruction to build all three together rather than
staggered. Not started this session; needs a real Gradle/device
environment to build and verify regardless (see item #2), and is
larger scope than fit in the same pass as the backend above.

**Update 2026-09-12 (continued, same day): Android side done for all
three apps.** Same "My Tickets" list + "Raise a Ticket" form + thread/
reply detail screen shape in Customer, Restaurant, and Rider, each
adapted to that app's own conventions rather than copy-pasted verbatim:

- **Customer app:** `SupportTicketsActivity` (list + FAB), `RaiseSupportTicketActivity`
  (form, custom `Widget.Anydrop.TextInputLayout.ExposedDropdownMenu`
  style added to themes.xml for the category dropdown),
  `SupportTicketDetailActivity` (thread + reply), plus adapters/models/
  API entries/strings/manifest. Entry point: a new "Help & Support" row
  in `ProfileActivity` (reuses `ic_phone` — no dedicated support icon
  exists in this app's drawable set yet).
- **Restaurant app:** same three screens under a new `ui.support`
  package. This app has no shared `ApiErrorParser` the way Customer/
  Rider do, so `RaiseSupportTicketActivity`/`SupportTicketDetailActivity`
  each carry their own local `serverErrorDetail()` — same pattern
  `OfferManagerActivity` already established, not a new one. Entry
  point: a new "Help & Support" row in `AccountFragment`, right after
  Statement.
- **Rider app:** same three screens, adapted to this app's dark theme
  (`anydrop_green` instead of `anydrop_primary`) and its existing
  `bg_status_pill`/`success_bg`+`fg` color-pair convention for the
  status badge. This app has **no `androidx.coordinatorlayout`
  dependency and no `ic_add` drawable** — rather than adding a new
  dependency and icon for one button, `SupportTicketsActivity` uses a
  full-width `MaterialButton` pinned below the list instead of the
  other two apps' `FloatingActionButton` (see that layout's own header
  comment). Entry point: a new "Help & Support" row in `AccountFragment`,
  right after Documents.
- All three apps share the same category ENUM (hardcoded, literal copy
  of migration 52's list — not fetched, since it's a fixed schema ENUM
  not app-configurable data) and the same behavior: reply row hidden
  (not just disabled) once a ticket is resolved/closed, matching the
  backend's own `ticket_closed` rejection at that point.
- Verification performed (same sandbox limits as everywhere else in
  this doc — no Gradle/device available, see item #2): brace/paren
  balance on every new/touched Kotlin file, XML well-formedness
  (`xml.etree.ElementTree`) on every new/touched layout and resource
  file, manual cross-check of every `binding.<id>` reference in each
  new Activity/Adapter against the IDs declared in its corresponding
  layout XML, and a full diff of every pre-existing file this session
  touched (`Models.kt`, `ApiService.kt`, `AccountFragment.kt`/
  `ProfileActivity.kt`, `fragment_account.xml`, `AndroidManifest.xml`,
  `themes.xml`, `strings.xml`) against its pre-edit version to confirm
  every change is additive-only. **None of this substitutes for an
  actual Gradle build or running the app on a device** — layout
  rendering, resource-reference typos outside what the checks above
  catch, and runtime behavior are unverified.

**Item #6 is now fully closed: backend + Customer + Restaurant + Rider,
all built together per the app-owner's own instruction.**

### 7. Broadcast/Banner — in-app popup notification (image + link, cropping) — FULLY DONE 2026-09-13 (Backend + Customer + Restaurant + Rider)
**App-owner ask, 2026-09-12.** Today `admin/broadcast.php` already
supports `image_url` + `link_url` and pushes via FCM to Customer,
Restaurant, and Rider — but the result is a **system-tray notification**
only (`NotificationHelper.showOfferNotification`'s `BigPictureStyle`,
same in the Restaurant/Rider FCM services). There is no **in-app popup**
anywhere in any of the three apps — confirmed, no matching file
(`BroadcastPopup`/`PromoPopupDialog`/etc.) exists in Customer, Restaurant,
or Rider. This is new UI, not a fix to something broken.

**Scope, all three apps (Customer, Restaurant, Rider) — same component:**
- A full-screen or large-card dialog that appears once per app open (or
  once per broadcast id, whichever the app owner prefers — flag as an
  open question) when an active, not-yet-seen broadcast targets that
  app/area.
- **With image**: banner image fills the dialog, properly cropped/scaled
  to a fixed aspect ratio (e.g. `centerCrop` into a fixed-height
  `ImageView`, same idea as `BigPictureStyle` already does for the
  tray notification, but sized for a dialog instead of a notification
  drawer) — so an admin-uploaded image of any source dimensions never
  distorts or overflows the popup.
- **Without image**: same dialog shell, title + body text only, no
  broken/empty image area.
- **With link**: tapping the banner (or a "Learn more" button) opens
  `link_url` — reuse `NotificationHelper.openLinkOrHomeIntent`'s
  existing external-browser approach for consistency with the
  tray-notification tap behavior, rather than building a second link-
  handling path.
- **Without link**: banner is dismiss-only (X button / tap-outside),
  no dead tap target.
- Needs a "seen" flag per broadcast per device (e.g. local
  SharedPreferences keyed by `broadcast_id`, or a new
  `broadcast_seen` table server-side if cross-device dedup matters) so
  the same popup doesn't reappear every app open.
- Admin side: `broadcast.php`'s existing form already captures
  everything this needs (image, link, target, area) — no new admin
  fields required, this is purely a client-rendering addition, unless
  the app owner wants a way to mark a specific broadcast "popup" vs.
  "tray-only" (flag as an open question — today every broadcast could
  just always show as a popup on top of the existing tray notification).

**Update 2026-09-13: Backend done (all 3 apps) + Customer + Restaurant
Android done. Rider Android not started.**

- **Backend, all 3 roles:** rather than re-deriving "does an active
  broadcast target this recipient" from `notification_broadcasts` (that
  table's own header comment is explicit it's a send-time receipt, not
  meant to be re-queried later), this reuses the `notifications` table
  row `admin/broadcast.php`'s `create_notification()` call already
  writes per recipient at send time (`type = 'promo'`, `data_json`
  carrying `image_url`/`link` when present — grep-confirmed `'promo'`
  is written from that one call site only, so filtering on it can't
  accidentally surface something else as a popup). New
  `fetch_latest_broadcast()` in `lib/notifications.php` + one thin GET
  endpoint per role: `customer/broadcast-latest.php`,
  `restaurant/broadcast-latest.php`, `rider/broadcast-latest.php`.
  Returns the newest 'promo' notification for that recipient, or null.
  No new admin fields, no new table — the "seen" tracking below is the
  only new state, and it's local, not server-side.
- **"Seen" tracking:** local `SharedPreferences` via each app's existing
  `TokenManager` (`getLastSeenBroadcastId()`/`setLastSeenBroadcastId()`,
  default -1) rather than a new server-side `broadcast_seen` table —
  the doc's own listed option, chosen over the alternative since a
  popup reappearing once after a reinstall/new device is an acceptable
  cost for not needing a new table + endpoint. The id is persisted the
  moment the dialog is shown, not on dismiss, so a process death
  mid-popup can't cause a reshow.
- **Customer app, done:** `dialog_broadcast_popup.xml` +
  `BroadcastPopupDialog.kt` (DialogFragment, same shape
  `MaintenanceDialogFragment` already established in this app, but
  cancelable — missing a promo has no functional consequence, unlike a
  forced update/maintenance block). Image/no-image and link/no-link
  variants both handled; link tap reuses the same http/https validation
  `NotificationHelper.openLinkOrHomeIntent()` already applies (not that
  private method directly — it returns a `PendingIntent` for a
  notification tap, this dialog needs an immediate `startActivity()`).
  Wired into `HomeActivity.onCreate()` (fire-and-forget, no error UI —
  a missed promo isn't a broken screen).
- **Restaurant app, done:** identical dialog under
  `ui.common.BroadcastPopupDialog`, wired into `MainActivity.onCreate()`
  the same way, using this app's own `bg_icon_circle`/`ic_close`
  drawables.
- **Rider app, done 2026-09-13:** identical dialog under
  `ui.common.BroadcastPopupDialog`, wired into
  `RiderDashboardActivity.onCreate()` (this app's own once-per-process
  entry point, confirmed by the same `onCreate`-runs-once reasoning the
  other two apps' comments give). This app's own dark theme quirks from
  item #6 did apply again as flagged: no `bg_bookmark_circle` (used
  `bg_icon_circle`, matching the Restaurant app's own fallback) and, new
  this time, no `ic_close` at all anywhere in the app (Customer and
  Restaurant both already had one) — added a standard Material "X"
  vector `ic_close.xml`, and added `broadcast_close`/`broadcast_learn_more`
  to `strings.xml` (also missing here, unlike the other two apps).
  `anydrop_green` used in place of `anydrop_primary` for the button tint,
  same brand-color-naming difference item #6 already surfaced for this
  app.
- Known minor cosmetic gap (all three apps): the banner image's
  top corners are square, not clipped to the outer dialog card's
  rounded corners — no custom outline-clipping added for this v1,
  flagged in each layout's own header comment rather than silently
  left unmentioned.
- Verification performed on everything built so far (same sandbox
  limits as everywhere else in this doc — no Gradle/device available):
  brace/paren balance on every new/touched Kotlin file, XML
  well-formedness on every new/touched layout/resource file, and a full
  diff of every pre-existing file touched (`TokenManager.kt`,
  `HomeActivity.kt`/`MainActivity.kt`, `strings.xml`,
  `lib/notifications.php`) against its pre-edit version to confirm
  every change is additive-only. Not a substitute for an actual build
  or on-device run.
- Open questions from the original ask, still genuinely open (not
  resolved by the above): "once per app open" vs "once per broadcast
  id" — this implementation does the latter (shows once per distinct
  broadcast id, not once per session), which reads as the more useful
  interpretation of "once per app open (or once per broadcast id,
  whichever the app owner prefers)" but wasn't explicitly confirmed;
  and whether the app owner wants a way to mark a specific broadcast
  "popup" vs "tray-only" — today every broadcast with a 'promo' row
  always qualifies as a popup candidate, same as this doc's own
  original scope note anticipated.
**App-owner ask, 2026-09-12.** Today `admin/broadcast.php` already
supports `image_url` + `link_url` and pushes via FCM to Customer,
Restaurant, and Rider — but the result is a **system-tray notification**
only (`NotificationHelper.showOfferNotification`'s `BigPictureStyle`,
same in the Restaurant/Rider FCM services). There is no **in-app popup**
anywhere in any of the three apps — confirmed, no matching file
(`BroadcastPopup`/`PromoPopupDialog`/etc.) exists in Customer, Restaurant,
or Rider. This is new UI, not a fix to something broken.

**Scope, all three apps (Customer, Restaurant, Rider) — same component:**
- A full-screen or large-card dialog that appears once per app open (or
  once per broadcast id, whichever the app owner prefers — flag as an
  open question) when an active, not-yet-seen broadcast targets that
  app/area.
- **With image**: banner image fills the dialog, properly cropped/scaled
  to a fixed aspect ratio (e.g. `centerCrop` into a fixed-height
  `ImageView`, same idea as `BigPictureStyle` already does for the
  tray notification, but sized for a dialog instead of a notification
  drawer) — so an admin-uploaded image of any source dimensions never
  distorts or overflows the popup.
- **Without image**: same dialog shell, title + body text only, no
  broken/empty image area.
- **With link**: tapping the banner (or a "Learn more" button) opens
  `link_url` — reuse `NotificationHelper.openLinkOrHomeIntent`'s
  existing external-browser approach for consistency with the
  tray-notification tap behavior, rather than building a second link-
  handling path.
- **Without link**: banner is dismiss-only (X button / tap-outside),
  no dead tap target.
- Needs a "seen" flag per broadcast per device (e.g. local
  SharedPreferences keyed by `broadcast_id`, or a new
  `broadcast_seen` table server-side if cross-device dedup matters) so
  the same popup doesn't reappear every app open.
- Admin side: `broadcast.php`'s existing form already captures
  everything this needs (image, link, target, area) — no new admin
  fields required, this is purely a client-rendering addition, unless
  the app owner wants a way to mark a specific broadcast "popup" vs.
  "tray-only" (flag as an open question — today every broadcast could
  just always show as a popup on top of the existing tray notification).

### 8. Rider — see unaccepted/pending orders directly, and multi-order assignment within a radius (with real race-condition safety)
**App-owner ask, 2026-09-12.** Two related asks, best built together
since the second depends on the first.

**STATUS 2026-09-13 — COMPLETE (backend 7a+7b, Android — doc 137).
Not build/device-verified (no Gradle/device in sandbox, as always) —
see doc 137 for full detail.**
App owner decided the two open questions below before coding started:
hard cap = **3** simultaneous active orders per rider (flat, platform-
wide, not area-configurable); radius setting scope = **per-`service_areas`
override**, reusing the `area_rider_cod_limits`/migration 81 pattern
exactly as originally proposed.

**7a. Rider can see orders nobody has accepted yet.** Today's model
(`lib/dispatch.php`, "Sequential single-candidate offering") only ever
shows a rider **one** system-picked offer at a time
(`orders-available.php` returns a single `offer` object, not a list) —
a rider cannot browse or pick from a list of open orders. This needs a
new **"Available Orders" list endpoint + screen**: every `ready` order
that currently has no accepted rider (i.e. the same `NOT EXISTS
(...status='offered')`-style condition `retry_unassigned_orders()`
already uses to find stuck orders, but surfaced as a rider-facing list
instead of just an internal retry target), shown with distance/earning
same as today's single-offer card.
- **Backend DONE 2026-09-13:** `rider/orders-available-list.php` (new)
  — returns every such order, pre-filtered to ones this rider is
  actually eligible for (COD cash-hold limit, dispatch radius, 7b's
  multi-order cap/radius below). `orders-accept.php` extended to accept
  a browse-picked order (previously only accepted a system-offered
  one) — see that file's own header for the full detail. The existing
  single-offer poll (`orders-available.php`) is untouched.
- **Rider Android — NOT STARTED.** No browse-list screen exists yet;
  the endpoint above has no caller.

**7b. Multi-order assignment within a radius.** Today a rider with any
order in `rider_assigned`/`picked_up`/`out_for_delivery` is excluded
outright from `find_eligible_riders()`'s candidate query (`lib/
dispatch.php`, the `NOT EXISTS (... o.status IN (...))` clause) —
**zero exceptions today, regardless of distance.** The ask: if a rider
already has an active order, they should still be eligible for a
**second** order — from the same restaurant, or a different one in the
same area — **if the two pickup points are within 500m of each other**
(admin-configurable, area-wise, not hardcoded — same "per-`service_areas`
-node override row, falls back to a platform default in `app_settings`"
pattern `area_rider_cod_limits`/migration 81 already established for
the COD-limit setting). A rider should never be offered a second order
whose restaurant is far from their current one.
- **Backend DONE 2026-09-13:** migration 91 (`area_rider_multi_order_radius`
  table + `rider_multi_order_radius_meters`=500 default +
  `rider_max_active_orders`=3 flat platform cap), new
  `lib/rider_multi_order_limit.php` resolver (mirrors
  `rider_cod_limit.php`), `find_eligible_riders()` updated to use it
  instead of the flat exclusion, admin page
  `admin/rider-multi-order-radius.php` (+ nav entry) to manage area
  overrides and the two platform defaults.

**Race-condition safety — the part that needed the most care:**
- The existing accept-transaction pattern (`orders-accept.php`) is
  unchanged, per plan: two conditional `UPDATE`s inside one DB
  transaction, `WHERE status = 'ready' AND rider_id IS NULL` as the
  actual double-accept guard, row-count tells you if you won. Confirmed
  this holds identically whether the rider arrived via a system offer
  or a 7a browse-list pick — the new browse-path branch in
  `orders-accept.php` only adds eligibility checks (COD/radius/cap)
  *before* this same guard, it doesn't touch the guard itself.
- `find_eligible_riders()`'s exclusion clause is no longer a flat
  `NOT EXISTS (active order)` — it's now "excluded UNLESS every one of
  the rider's current active orders' restaurants is within
  `rider_multi_order_radius_meters` (area-resolved) of THIS order's
  restaurant," via the new `is_rider_eligible_for_multi_order()` /
  `get_rider_active_orders()` helpers in `lib/dispatch.php`, shared by
  both the system-offer path and the browse-accept path so the two can
  never enforce different rules.
- Hard cap resolved: **3** (app-owner decision, 2026-09-13) —
  `rider_max_active_orders` setting, checked before the radius
  comparison in `is_rider_eligible_for_multi_order()`.
- `RiderDashboardActivity`'s "current order" UI (single-order-card
  assumption throughout, per the rider app's existing screens) still
  needs to become multi-order-aware — **not done this session**, real
  Android UI work, once a rider can legitimately be carrying 2-3 at
  once. This is the main remaining piece of item #8.
- Pickup/delivery OTP, COD cash-hold limit checks, and earnings
  calculation are all already per-order (not per-rider-session), so
  those should keep working unchanged with multiple concurrent orders
  — still needs explicit verification once the Android side is built
  and this can be build/device-tested, not assumed.

**2026-09-13, later same day (doc 136) — Android work started.**
Important correction first: doc 135 said the main remaining piece was
`RiderDashboardActivity`. That's stale — a prior session (v24 Part 2)
already replaced that screen with the `RiderMainActivity` +
`HomeFragment` bottom-nav shell; `RiderDashboardActivity` is dead code,
still compiled but unreachable. **`HomeFragment` is the actual screen
that needs the multi-order UI**, not `RiderDashboardActivity`. Whoever
picks this up next should start from `HomeFragment`, not that class.

Also found a real backend gap doc 135 didn't flag: `orders-current.php`
only ever returned one active order (`LIMIT 1`) — can't work once a
rider legitimately holds up to 3. Fixed this session (see doc 136).

Done this session (doc 136): the backend fix above, plus the Android
network layer (`CurrentOrdersResult`/`AvailableOrderItem` models,
`ApiService.getOrdersAvailableList()`, `getCurrentOrder()` updated to
the list shape, `RiderOrderPollingService`'s stale "active order ⇒
never check for a new offer" assumption fixed, `RiderDashboardActivity`
patched just enough to keep compiling), and one new item layout
(`item_current_order.xml`).

**Still open, next up:** `HomeFragment.kt` itself (multi-order
RecyclerView adapter/rendering + a "Browse Available Orders" button +
updated poll logic), `fragment_home.xml` (swap the static card for the
RecyclerView), the new browse-list screen itself (`OrdersAvailableListActivity`
+ layout + adapter, wired to `orders-accept.php`'s browse path and its
`cod_limit_reached`/`multi_order_limit_reached`/`out_of_range` codes),
manifest registration, and new strings. See doc 136's own "Next up" for
the full breakdown.

**Not build/device-verified** — same standing sandbox limitation as
everything else on this list (no PHP CLI/MySQL/Gradle here). Structural
balance-check run on all touched/new PHP files this session — clean.

**2026-09-13, later same day (doc 137) — Android side finished, item
CLOSED.** Fixed the mandatory break doc 136 flagged: `HomeFragment.kt`
now reads `getCurrentOrder()`'s list shape, renders 0..3 active-order
cards via a new `CurrentOrderAdapter`/RecyclerView instead of the old
single static card, and gained a "Browse Available Orders" button.
Built the actual 7a browse screen — `OrdersAvailableListActivity` +
`AvailableOrderAdapter` + two new layouts, wired to
`orders-accept.php`'s browse path with inline handling of its three
409 codes (`cod_limit_reached`/`multi_order_limit_reached`/
`out_of_range` — drops just that row rather than a generic error).
Manifest registered, new strings added (checked for duplicates first,
per doc 136's own reminder — none existed). `RiderDashboardActivity`
deliberately left untouched (confirmed still dead code). See doc 137
for the full file list and verification notes.

**Recommended next step before picking up a new item:** a real Gradle
build + device pass covering both Item #7 (broadcast popup) and Item
#8 (this one) — two sessions of untested Android work have now
stacked up since the last confirmed device test, same checkpoint
reasoning used earlier in the rider track (doc 106).

### 9. Area-scoped admin/staff RBAC for finance — CORE SCOPE DONE 2026-09-13 (doc 138), rest of `area_cash_management.md`'s vision remains future work
`area_cash_management.md`'s whole design (an area manager can only settle
restaurants/riders in their own assigned area) has no backing table or
check anywhere — every admin today has full access to every restaurant and
rider's financials regardless of area. Matters as soon as more than one
person touches the admin panel.

**Backend + admin UI DONE 2026-09-13 (doc 138), scoped to this item's own
literal ask (restaurant/rider settlement), not the full 63-section design
doc.** Migration 92 (`admin_area_scopes` table + `admin_area_scope_manage`
permission), new `lib/admin_area_scope.php` resolver (unrestricted by
default — zero scope rows = full access, same as every admin today), wired
into `admin/settlements.php` and `admin/rider-settlements.php` (list
filtering, detail-mode 403, and a DB-re-resolved server-side check on the
settlement POST itself — not just a UI restriction). Area-scope assignment
UI added to `admin/roles.php` (checkbox grid per admin, full-replacement
save, reversible to zero = unrestricted).

**Explicitly still open** (see docs 138/139/140's "Explicitly NOT done"
for the full list): temporary/expiring area access
(doc §45); approval-vs-creation split for settlements (doc §8's
`PENDING_APPROVAL` flow); whether the general `restaurants.php`/
`riders.php` management pages (not just financial ones) should also
respect scope — left as an app-owner decision, not assumed either way.
`settlements.php`, `rider-settlements.php`, `cash-flow.php` (all 3
sections), `refunds.php`, `analytics.php` (all 9 report sections
except the two pages already treat as deliberately account-wide — New
Customers, Avg LTV), and `reconciliation.php` are now all scoped.

**`reconciliation.php`'s area-filter question — RESOLVED 2026-09-13
(doc 142).** Was flagged above as "a real open design question — is a
data-integrity mismatch even an area-scoped concept?" — answered by
reading every check in `lib/reconciliation.php`'s
`run_reconciliation_scan()`: 9 of 11 flag types already resolve and
store a `restaurant_id` (every restaurant belongs to an area, so these
scope cleanly); the other 2 (`wallet_balance_drift`,
`platform_balance_mismatch`) are genuinely area-less by definition, not
by oversight, and stay visible/actionable by every admin regardless of
scope. Doc 142 also has a real bug caught and fixed mid-session — a
naive area check would have wrongly blocked scoped admins from
resolving/ignoring those 2 platform-wide flag types — worth a read for
the reasoning.

**Not build/device-verified** — same standing sandbox limitation as
everything else on this list (no PHP CLI/MySQL here). Manual brace/paren
balance check run on all new/changed PHP + the migration — clean.

**This item is one slice of a bigger vision — see the new merged plan.**
`docs/AnyDrop_Admin_Management_Plan.md` and
`docs/AnyDrop_Current_Admin_Gaps_India_Scale.md` describe a fuller
multi-state/multi-city admin architecture (state/city role hierarchy,
controlled admin creation, global-vs-local settings, GST, 2FA, and
more) that this item's scope deliberately did not attempt. Both docs
were merged into one current, code-verified plan this session:
`docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md` — most
of what those 2 source docs called "missing" turned out to already be
done (mostly by this item), but 2 concrete, still-open gaps from that
merge are important enough to list as their own items below (#10, #11)
rather than staying buried in a planning doc.

### 10. Commission hierarchy inheritance doesn't walk the area tree (inconsistent with pricing/COD/payment-restrictions) — FIXED 2026-09-13
Found during the merged-plan review
(`AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md`, item
P0-3). Verified via `lib/commission.php`: commission rules matched
`area_id = ?` **exactly** — no walk up `service_areas.parent_id`,
unlike the other 3 hierarchical rule systems (pricing, COD, payment
restrictions), which all correctly walk the parent chain.

**Fixed same session.** Added `commission_area_walk_chain()` — same
"walk `service_areas.parent_id` to the root" loop as
`delivery_pricing.php`'s `resolve_area_pricing_rule_row()` and
`cod_rules.php`'s `resolve_area_cod_rule_by_area_id()`, written as its
own copy in `commission.php` rather than extracted into a shared
utility (matches this codebase's existing convention — none of the 3
prior systems share one either, and extracting one now would mean
touching 3 already-working files for a single-file fix). Returns the
ordered chain of area ids from the restaurant's own area up to the
root, rather than resolving directly to one winning row like the other
3 systems do — commission's Tier 1/2/3 structure needs to check a
category+area *combination* at each node before falling back to
area-only, so the row-selection logic had to stay in
`get_effective_commission_rate()` itself. Tiers 1 and 3 now loop over
that chain (most-specific first, first match wins) instead of a single
exact-match query; Tier 2 (category matches, any area) and Tiers 4/5
(restaurant flat, platform default) are unchanged.

Not build/device-verified (no PHP CLI/MySQL in this sandbox, confirmed
again) — `get_effective_commission_rate()`'s callers
(`lib/orders.php`, `admin/commission-rules.php`) were checked and
neither needed changes, since the function's signature and return
shape are unchanged. Comment-stripped brace/paren/bracket balance
check on `commission.php` came back clean (15/15 braces, 53/53 parens,
26/26 brackets).

### 11. Controlled admin creation — any admin can create a Super Admin at any scope — FIXED 2026-09-13
Found during the merged-plan review (item P1-3) — the sharpest,
most concrete gap that review surfaced. Verified via `roles.php`'s
`create_admin` POST handler: there was no check restricting which
role/scope combination one admin could grant another — an admin with
access to this one page could create a brand-new Super Admin account
with full platform-wide access, regardless of their own role or area
scope.

**Fixed same day** — "an admin can only assign roles/scopes that are a
subset of their own," enforced server-side, not left to a dropdown:
- New `admin_role_is_within_grantor_scope()` — an admin can only
  create/reassign another admin to a role whose full permission set is
  entirely contained in their own (a Super Admin grantor always
  passes; a narrower-role grantor can hand out their own role or
  weaker, never broader). Wired into both `create_admin` and
  `assign_admin_role` (reassigning an *existing* admin is the identical
  escalation vector, so both needed the same check).
- New `admin_area_scope_is_within_grantor_scope()` — an area-scoped
  admin (who might separately hold `admin_area_scope_manage`) can't
  grant another admin unrestricted access or an area outside their own
  granted subtree. Wired into `update_area_scopes`.
- Both dropdowns (Add Admin's role select, and the per-admin reassign
  -role select) now only list roles the current admin can actually
  grant, computed once as `$grantableRoles` — UI-level tidiness on top
  of the real server-side enforcement above, not a substitute for it.
  The reassign dropdown has one more wrinkle: if a target admin's
  *current* role isn't one the viewing admin could grant (e.g. a Super
  Admin granted it earlier), that current role still shows in the list
  (labeled as such) so the `<select>` doesn't silently jump to a
  different value than what's actually saved.

**A wrong assumption caught and corrected mid-implementation:** first
draft assumed Super Admin "bypasses" the permission table entirely
(mirroring what was believed to be `admin_has_permission()`'s
behavior) and special-cased it. Re-reading `admin_has_permission()`'s
actual implementation (`lib/admin_auth.php`) showed that's wrong —
Super Admin has no bypass, it holds real rows in
`admin_role_permissions` for every permission (seeded by migration 29,
kept current because every later permission-adding migration in this
codebase also grants to Super Admin — checked across all 13 migrations
that insert into that table). Removed the incorrect special case;
the plain `admin_role_permissions` join already returns the correct
answer for Super Admin without it, and now reads from the same source
of truth `admin_has_permission()` itself uses instead of a parallel
assumption that could've silently drifted out of sync with it.

Not build/device-verified (no PHP CLI/MySQL in this sandbox, confirmed
again) — manual comment-stripped brace/paren/bracket balance check
came back clean (71/71 braces, 293/293 parens, 158/158 brackets) after
every edit, plus a `foreach`/`if`-colon alternate-syntax pair count
(7/7, 8/8).

### 12. Sensitive settings (cron secret, FCM credential, Directions API key) editable by anyone with `settings_manage` — FIXED (lighter version) 2026-09-13
Found during the merged-plan review (item P0-7) — not previously
numbered on this list (the earlier merged-plan pass deliberately left
this un-numbered, flagged only in
`AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md`, since the
*full* version genuinely depends on a formal admin-role hierarchy
(item #9's naming-convention half) not yet existing). Verified:
`app_settings` has no scope concept at all, and `all-settings.php`'s
generic catch-all editor exposes every row in that table — including
real secrets that happen to sit in the same table as harmless
operational tuning — to anyone holding the single flat
`settings_manage` permission. Checked which rows are genuinely
sensitive rather than guessing: `cron_secret_key` (the shared-secret
gate for every `backend/crons/*.php` endpoint), `fcm_service_account_json`
/`fcm_access_token` (a Google service-account credential, also
editable via `fcm-settings.php`), and `google_directions_api_key`
(`directions-settings.php`).

**Fixed the lighter version the merged plan itself recommended** —
locking down specifically these always-Super-Admin-only keys now,
rather than waiting for the full role hierarchy: new
`admin_is_super_admin()` helper (`lib/admin_auth.php`); a hardcoded
`PROTECTED_SETTING_KEYS` list in `all-settings.php` (deliberately no
new DB column/migration — this is meant to be the interim fix); a
protected row's value is hidden entirely from a non-Super-Admin viewer
and any save attempt (including a hand-crafted POST bypassing a
disabled form field) is rejected server-side; `fcm-settings.php` and
`directions-settings.php` — the 2 dedicated pages that also touch 2 of
these keys directly — got the identical save/clear gate, so the
protection is consistent everywhere those keys are reachable, not just
through the generic editor. "Send a test push" on `fcm-settings.php`
deliberately stays open to any `settings_manage` admin — that's an
operational action using the existing credential, not a credential
change.

**Full version still open, correctly sequenced after item #9's naming
convention** — see `AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md`'s
P0-7 for the reasoning on why a true global-vs-local settings design
needs a real admin-role hierarchy to test against first.

Not build/device-verified (no PHP CLI/MySQL in this sandbox, confirmed
again) — comment-stripped brace/paren/bracket balance check came back
clean on all 4 changed files (`admin_auth.php`, `all-settings.php`,
`fcm-settings.php`, `directions-settings.php`).

### 13. Expenses module — CORE SCOPE DONE 2026-09-13 (doc 141)
`accounte.md` item 11 — no way to record the platform's own operating
expenses (server costs, marketing, salaries, whatever) anywhere in the
system. Every other side of the ledger (restaurant dues, rider payouts,
platform revenue) is tracked; this one isn't.

**Built 2026-09-13 (doc 141):** new `platform_expenses` +
`expense_categories` tables (migration 93, own tables rather than a
new `platform_ledger` entry_type — see doc 141 for why), new
`backend/admin/expenses.php` (list/filter, Record New Expense form
with optional receipt upload, Reverse action, category management),
new `expenses_view`/`expenses_manage` permissions, wired into the nav.
Area-scoped per Item #8 from day one (every list/sum function takes
the same `$allowedAreaIds` contract `admin_allowed_area_ids()` already
uses elsewhere). Append-only — a bad entry is fixed with Reverse
(offsetting row), never edited/deleted, matching recall.md rule 5.

**Explicitly still open** (see doc 141's "What's deliberately NOT in
this build" for the full list): approval workflow (`accounte.md` §84
item 12, intentionally the next item after Expenses, not bundled in
here); area cash-closing reconciliation
(`area_cash_management.md` §31 — Opening/Closing Cash with
mismatch-explanation, a materially bigger feature tied into COD cash
handling); drill-down from dashboard totals into this list (that's
Item #14, below); recurring/scheduled expenses (not in any spec doc).

**Not build/device-verified** — same standing sandbox limitation as
everything else on this list (no PHP CLI/MySQL here, confirmed again
this session). Manual brace/paren/bracket balance check plus a manual
foreach/if pair-count check on the new admin page — clean.

### 14. Drill-down reports — CORE SCOPE DONE 2026-09-13, rest is future polish
`accounte.md` item 10 — dashboard totals (revenue, commission, payouts) were
just numbers, no click-through to the underlying transaction list. Matters
most once order volume is large enough that "why is this number what it
is" becomes a real question.

**Done this session:** `dashboard.php`'s "Orders today" / "Platform revenue
today" / "Gross order value today" cards, and `cash-flow.php`'s period
"Order Revenue" / "Commission Taken" / "Net to Restaurants" cards, are now
links into `orders.php` with the exact matching date range + status filter
(a new `status=__completed__` value added to `orders.php`'s existing
Status dropdown, excluding the same four statuses the dashboard's own
revenue definition always has) — so a total and the list it opens can
never disagree about which orders are counted. Dashboard's two payout
widgets link to `settlements.php` (see the finding below for why not a
more specific filter).

**Real gap found and fixed in the process, not originally in this item's
scope:** `orders.php` had **no admin area-scope check at all** — every
other finance-adjacent page (settlements.php, cash-flow.php, analytics.php,
refunds.php, reconciliation.php, per item #9) already restricts a scoped
admin to their own area(s); this one didn't, so a scoped admin could see
(and, with `orders_manage`, force-cancel / force-deliver / reset-OTP)
every order platform-wide, not just their own area — and linking a
correctly-scoped cash-flow total straight into an unscoped orders.php
would have made that worse, not better. Fixed: `admin_allowed_area_ids()`
now gates the list query (`r.area_id IN (...)`, same pattern
analytics.php already uses) AND a server-side `admin_order_in_scope()`
re-check on all three POST actions (force-cancel, OTP-attempts-reset,
force-deliver) — not just the list-level filter, same "don't trust the UI
already having filtered it" principle item #9's settlements.php fix used.

**Dead-code widget — FIXED 2026-09-15.** `dashboard.php`'s "Pending
payout requests" / "Pending payout amount" widgets queried
`restaurant_payments WHERE status = 'pending'`, but nothing in the
codebase ever inserts a `restaurant_payments` row with that status —
`lib/ledger.php`'s `record_settlement()` is the only INSERT path and it
always writes `status='verified'` directly in the same statement. Both
widgets always rendered 0 / ₹0.00, silently.

App owner had no strong opinion on what it should mean and asked for a
judgment call after checking the code/docs. Traced the actual gap:
**riders already have a full self-service payout-request lifecycle**
(`rider_payout_requests` / `lib/rider_payout.php` — request → approve →
process → complete, with its own admin queue on `rider-payouts.php`),
but **restaurants have no equivalent anywhere** — no
`api/v1/restaurant/payout*.php` endpoint, no restaurant-app screen, and
`accounte.md`'s own spec never describes restaurant-initiated requests,
only admin-initiated "Pay Now" (which is what `settlements.php` /
`record_settlement()` already implement). Building the restaurant-side
equivalent of the rider flow would also need a different model, not a
copy — riders hold a pre-earned `earnings_balance` that a request debits
up front; restaurants only have `current_due`, a running ledger figure,
not a withdrawable pool. That's real new-feature scope (new endpoint +
restaurant app UI + admin approval queue), not a one-line fix, so it's
flagged below as its own future item (#26) rather than built silently
under this one.

**What WAS fixed:** the widget now reports the one thing "pending
payout" honestly means on this platform today — restaurants admin
already owes money to (`current_due < 0`, `lib/ledger.php`'s own sign
convention) that haven't been paid out yet via Settlements' Pay Now.
Relabeled to match ("Restaurants awaiting payout" / "Total payout
amount due") so the number and the label agree, and so it can never
disagree with `settlements.php` (same page it already links to, same
`current_due` column, same sign convention — no separate query logic to
drift out of sync). Balance-checked (`backend/admin/dashboard.php`) —
clean, no PHP CLI/MySQL in this sandbox to verify beyond that (same
standing limitation as every other change on this list).

**Still open (future polish, not urgent):** analytics.php's own report
totals (9 sections) aren't drilled down yet — only dashboard.php and
cash-flow.php were in this session's scope. CSV/PDF export of a drilled-
down list is a separate, larger ask (`accounte.md`'s own item 2, listed
separately). Not build/device-verified — same standing sandbox limitation
as everything else (comment-stripped brace/paren balance check on all 3
touched PHP files — clean).

### 15. Rider app offline/network handling (Deep Plan §27) — DONE 2026-09-15 (backend n/a — Android only)
No network-state banner, no cached delivery details for a dropped
connection, no queued location pings — the app currently just assumed
connectivity. A rider losing signal mid-delivery got no in-app signal
that anything was wrong.

**All 4 items from Deep Plan §27's own scope built this session:**

- **Network banner:** new `NetworkMonitor` util (no equivalent existed
  anywhere in this codebase — checked all 4 apps first, same
  "genuinely new plumbing" situation doc 148 flagged for
  RiderOrderDetailActivity's Navigate/Call intents). Wired into
  `RiderMainActivity` at the shell level (visible across all 4 tabs,
  same reasoning the shared top bar already uses) via
  `repeatOnLifecycle(STARTED)`, so the underlying
  `ConnectivityManager.NetworkCallback` is unregistered on stop, not
  left running while backgrounded. Needed adding
  `lifecycle-runtime-ktx` as an explicit dependency (only
  viewmodel-ktx/livedata-ktx existed before) — `repeatOnLifecycle` had
  no prior usage in this module to confirm it was already transitively
  available, so added it explicitly rather than assume.
- **Cached delivery details:** new `DeliveryCache` util (plain
  SharedPreferences + Gson, same "thin wrapper" shape `TokenManager`
  already uses — deliberately not Room, since this only ever needs the
  single most-recently-viewed order's detail). `RiderOrderDetailActivity`
  now saves on every successful load and falls back to the cached copy
  (matched by exact order id, never a different order's stale data) on
  a failed load — offline or otherwise — with a visible "Showing last
  saved details" banner so a rider can never mistake cached data for a
  live one. Cache is cleared the moment a delivery is genuinely
  server-confirmed complete (`HomeFragment.deliverOrder()`'s success
  branch), not guessed from a failed detail-screen load (which can't
  reliably distinguish "order finished" from "just offline").
- **Queued location pings, short periods only:** `RiderOrderPollingService`'s
  location loop now queues a ping (bounded: 90s max age, 8 points max)
  when `NetworkMonitor.isOnline()` is false, and flushes on the next
  online tick. Checked `location.php` before designing this: the
  backend has no client-suppliable timestamp (writes via server-side
  `NOW()` only), so a queue that let stale points accumulate and then
  replayed them in a burst would feed item #4's `impossible_speed`/
  `large_jump` fraud checks (`lib/dispatch.php`, migration 89) a
  sequence of positions with near-zero elapsed time between them —
  exactly the pattern those checks exist to catch, for a rider who did
  nothing wrong. Hence "short periods only" is enforced with a real age
  cutoff, not just a size cap — anything past 90s is dropped, not sent.
- **Pickup/Deliver stay online-required, per Deep Plan §27's own
  critical rule** ("a rider may tap Confirm Pickup/Delivered offline,
  but... the backend must remain the final authority... OTP
  verification should normally require an online server response") —
  this session did NOT add any local/offline confirm path. What changed:
  `HomeFragment.markPickedUp()`/`deliverOrder()` now check connectivity
  *before* attempting the call, and show a distinct "you're offline,
  will retry" message (new `onBlockedOffline` callback, separate from
  `onInvalidOtp`/`onDone` so an offline block never gets mislabeled as
  a wrong-OTP error in the dialog's inline text, and the dialog stays
  open with the same OTP still entered for an easy retry) instead of
  the generic `error_network` toast, which previously read as "the
  server rejected this" when actually nothing was even attempted.

**Verification performed (same standing sandbox limitation as every
session this month — no PHP CLI/MySQL/Gradle here):**
- Comment-aware brace/paren/bracket balance check on all 6 touched/new
  Kotlin files (`NetworkMonitor.kt`, `DeliveryCache.kt`,
  `RiderMainActivity.kt`, `HomeFragment.kt`,
  `RiderOrderDetailActivity.kt`, `RiderOrderPollingService.kt`) — clean.
- XML well-formedness on both touched layouts
  (`activity_rider_main.xml`, `activity_order_detail.xml`) and
  `strings.xml` — clean.
- Cross-checked every new `binding.<id>` reference
  (`offlineBanner`, `orderDetailCachedBanner`) against its layout's
  declared ID — matches both ways.
- Checked all string names added (`offline_banner_text`,
  `error_offline_action_blocked`, `order_detail_showing_cached`) for
  duplicates against the existing file — none.
- Confirmed the no-OTP `deliverOrder(order, otp = "")` call site (for
  orders that don't require delivery OTP) still compiles against the
  new signature — it only uses positional/default args, so the new
  `onBlockedOffline` parameter (defaults to null) doesn't affect it;
  that path only shows the offline toast with no dialog to keep open,
  which is correct since it never had a dialog to begin with.
- Confirmed `RiderDashboardActivity` (dead code per doc 137, still
  compiled but unreachable) has its own separate, untouched copies of
  `markPickedUp`/`deliverOrder` — no signature conflict, and out of
  scope to touch per that doc's own note.

**Not build/device-verified** — no Gradle/device in this sandbox, same
limitation as every Android change in this project. In particular:
`repeatOnLifecycle`'s actual teardown behavior, the `ConnectivityManager`
callback firing correctly across real airplane-mode/Wi-Fi-toggle
scenarios, and the location queue's flush-on-reconnect timing all need
a real device pass — recommended before this item's Android work stacks
up further, same checkpoint reasoning used earlier in this track (doc
106, and item #8's own recommendation after its two-session Android
stack-up).

### 16. Support AI chat
Customer app still only has a static FAQ page. This was explicitly
scoped as "build last" in `docs/features.md` — listed here for
completeness, not urgency. Needs a provider decision (which LLM,
API key storage in admin) before work can start.

### 17. Menu item unit/quantity type (pcs, gram, kg, plate, etc.) — DONE 2026-09-15
Confirmed via `menu_items` schema (`01_schema.sql`) — every item was
implicitly sold "per piece"; no `unit_type` column, no quantity-
multiplier concept anywhere in the ordering path. A restaurant selling
by weight (sweets by the kg, rice by the plate) had no way to
represent that.

App owner's call on the enum set (2026-09-15): "sab option like zomato
swiggy" — checked; Swiggy/Zomato don't publish their internal
unit-of-measure enum (it's a POS-side setting, not a public API
contract), so this uses the standard set actually seen across Indian
food-ordering/POS listings for the same purpose: `piece` (default —
preserves every existing item's current implicit meaning), `plate`,
`bowl`, `dozen`, `gram`, `kg`, `ml`, `litre`.

**Built, migration 94:**
- `menu_items.unit_type` (ENUM, NOT NULL DEFAULT 'piece') +
  `unit_quantity` (VARCHAR(20), nullable free-text label like "500").
  `unit_quantity` is deliberately NOT numeric — checked `price_cart()`
  first: price stays a flat per-listing price regardless of unit (a
  "500g" item and a "1kg" item of the same dish are just two
  differently-priced items, same as variants already work). Both
  fields are **display-only**, never read by any pricing math.
- `order_items.unit_type`/`unit_quantity` (VARCHAR, nullable) — same
  "freeze at order time" snapshot pattern `item_name_snapshot`/
  `unit_price` already use on this table, so a later menu edit can
  never silently change what a past order's receipt shows.
- Restaurant API: `menu-items-create.php`, `menu-items-update.php`
  (same empty-string-clears convention as `available_from`/
  `available_until`), `menu-items-list.php`.
- Every customer-facing item-card endpoint updated for consistency —
  `restaurants/menu.php`, `home/popular-items.php`,
  `home/category-items.php`, `search/search.php`,
  `home/offers-browse.php` (found while doing this pass — a 5th
  item-card surface not in the original 3-endpoint list, uses explicit
  column SELECTs rather than `mi.*` so needed its own two-line add),
  and `customer/favorites.php` (saved-dishes list, also explicit
  columns).
- `price_cart()` snapshots both fields per line; `orders/create.php`
  persists them into `order_items`; `format_order()` (the ONE shared
  formatter — covers customer order detail/create/cancel/payment AND
  restaurant order detail/list/accept/reject/status, all at once)
  returns them. Riders never see individual line items (only an
  aggregate item count), so no rider-side change was needed.
- Restaurant app: Add/Edit Menu Item dialog gets a unit-type dropdown
  (reused the exact `AutoCompleteTextView`/`ExposedDropdownMenu`
  pattern `dialog_add_offer.xml` already uses — no new UI pattern) +
  quantity text field; the menu list row shows a small unit label
  (e.g. "500g") when set, hidden for the plain-piece default so every
  existing item looks unchanged.
- Customer app: all 5 item-card adapters (`MenuAdapter`,
  `PopularItemsAdapter`, `SearchResultsAdapter`, `OfferBrowseAdapter`,
  `SavedDishAdapter`) show a composed "₹120 (500g)"-style price label
  (Zomato/Swiggy-style, same line as price rather than a second row).
  New shared `util/UnitLabelFormatter.kt` so the composition logic
  lives in one place instead of copy-pasted across 5 files.

**Verification performed (same standing sandbox limitation as every
session this month — no PHP CLI/MySQL/Gradle here):**
- Comment-aware brace/paren/bracket balance check on every touched PHP
  file (10 backend files + the migration) and every touched/new Kotlin
  file across all 3 Android apps (2 restaurant, 8 customer) — all
  clean.
- XML well-formedness check on both touched layouts
  (`dialog_add_menu_item.xml`, `item_menu_food.xml`) — clean; added
  the missing `tools:` namespace declaration to `item_menu_food.xml`
  (needed for the new `tools:text` preview attribute, wasn't declared
  before).
- Cross-checked every new `binding.<id>` reference
  (`inputItemUnitType`, `inputItemUnitQuantity`, `itemUnitText`)
  against its layout's declared id — all match.
- Manually re-verified the migration SQL's parens (the automated
  checker false-positives on `--` line comments containing stray
  apostrophes — not a real imbalance).

**Not build/device-verified** — no Gradle/device in this sandbox, same
limitation as every Android change in this project. A real build
across all 3 modules, then a full round-trip (create an item with a
unit in the restaurant app → confirm it displays correctly in all 5
customer-app item-card surfaces → place an order → confirm the
snapshot survives on the order-detail screen in both customer and
restaurant apps) is the recommended next check before this stacks up
alongside the other Android items awaiting a device pass (item #8,
item #15).

### 18. Cart + item-detail page — "add more items" / upsell suggestions from the same restaurant — FULLY DONE (cart 2026-09-16, item-detail 2026-09-20)
Confirmed via code: no upsell/cross-sell concept exists anywhere in
the ordering flow. `CartBottomSheetFragment.kt` (142 lines) showed only
the restaurant cards already in the cart plus their Checkout buttons —
no "add more from this restaurant" row. `ItemDetailBottomSheetFragment.kt`
already has a genuine **add-ons** concept (extra toppings/customizations
on the *same* item, via `menu_item_addons`) but that's a different
feature from what was missing here — suggesting *other, separate* menu
items to add to the order.

App owner's call (2026-09-16): cart placement first, item-detail-page
placement explicitly deferred to a future session — not built this
session.

**Built — cart placement:**
- New endpoint `restaurants/{id}/suggested-items` (backend file
  `restaurants/suggested-items.php`, routed via `.htaccess` matching
  the existing `restaurants/{id}/menu` path-style convention).
  Restaurant-scoped variant of `home/popular-items.php`'s own query
  (same `is_bestseller`/`is_recommended` flags, same ordering) —
  confirmed via code that no equivalent existed. Takes an `exclude`
  param (comma-separated menu_item ids already in that restaurant's
  cart) — the client tells the server what to filter, since the app's
  cart is local-state-only (`CartManager`, no queryable per-item
  server-side cart table to derive this from). Also applies
  `is_menu_item_available_now()`'s time-window filter, same as every
  other item-listing endpoint, and reuses migration 94's
  `unit_type`/`unit_quantity` fields for consistent display.
- Customer app: `RestaurantCartAdapter.kt` fetches suggestions per
  restaurant-cart card (borrows `CartBottomSheetFragment`'s
  `lifecycleScope`, same "adapter borrows the host's coroutine scope"
  pattern `SavedDishAdapter` already establishes) and shows a new
  horizontal row (`CartSuggestionAdapter.kt`, new
  `item_cart_suggestion.xml` compact card: thumbnail, veg dot, name,
  price, a round "+" button) below each restaurant's item list, above
  the total/checkout summary. One-tap-add only (no qty stepper, no
  customization sheet — this is a quick nudge inside an already-busy
  checkout flow) — tapping the card or the "+" both call
  `CartManager.add()` directly and refresh the cart sheet. Row is
  hidden entirely (no error/empty state) when a restaurant has no
  bestseller/recommended items left to suggest, or if the fetch fails
  — a checkout sheet is the wrong place to surface an error for a
  "nice to have" feature.

**Deliberately NOT built this session:** the item-detail-page placement
(a similar row below the add-ons section /Add-to-cart button, scoped to
the item being viewed's restaurant) — explicitly deferred by the app
owner's own choice when asked which to build first. The new
`suggested-items.php` endpoint and `SuggestedItem`/`toMenuItem()` model
already exist and can be reused as-is for that placement whenever it's
picked up — no backend work should be needed, just a new UI call site
in `ItemDetailBottomSheetFragment.kt`.

**Verification performed (same standing sandbox limitation as every
session this month — no PHP CLI/MySQL/Gradle here):**
- Comment-aware balance check on the new PHP endpoint and every
  touched/new Kotlin file — clean.
- XML well-formedness on both touched/new layouts — clean.
- Cross-checked every new `binding.<id>` reference against its
  layout's declared id (`sectionSuggestionsContainer`,
  `sectionSuggestionsList`, `suggestionImage`, `suggestionVegDot`,
  `suggestionName`, `suggestionPrice`, `btnSuggestionAdd`) — all match.
- Caught and fixed two assumed-wrong API names before they shipped: a
  non-existent `respond_success()` (real function is `respond_ok()`)
  and a non-existent `ApiClient.customerService()` (real method is
  `ApiClient.create()`) — both found by grepping this codebase's own
  existing usage rather than assuming a plausible-sounding name.
- Confirmed `lifecycleScope` is already available in the customer
  app's module (used successfully elsewhere, e.g. `SplashActivity.kt`)
  without needing a new `build.gradle` dependency, unlike the Rider
  app's equivalent gap fixed in item #15's session.

**Not build/device-verified.** Needs: a real Gradle build, then in-app
verification that suggestions actually appear for a restaurant with
bestseller/recommended items, that adding one correctly excludes it
from the row on the next fetch (cart's own line-item list changing
should trigger a rebind → refetch with the new `exclude` list — worth
specifically checking this refetches rather than showing a stale row),
and that a restaurant with no such items cleanly shows nothing.

**ITEM-DETAIL PLACEMENT BUILT 2026-09-20** — see
`docs/161_Handover_2026-09-20_Item18Part2_ItemDetailUpsellRow_Built.md`. Reuses
the cart row's endpoint/model/card/adapter unchanged. Differences from the cart
placement: the viewed dish is added to `exclude` (else it's suggested as an
upsell of itself); tapping "+" adds to the cart WITHOUT dismissing the sheet or
touching the customer's in-progress add-ons/qty/note, then drops that
suggestion from the row locally. Caught before shipping: host `onAdded`
callbacks refresh only the dish that OPENED the sheet, so a suggestion needed
its own opt-in `onOtherItemAdded(id)` callback (wired in Restaurant Detail) or
its ADD button behind the sheet would have stayed on ADD; and the layout's
`tools:` namespace wasn't declared (would have failed the Gradle build). Known
limitation: Home/Search/Offers hosts don't set the callback, so a suggested dish
that also appears as a card behind the sheet there is cosmetically stale until
its next rebind (self-correcting; cart data is correct).

### 19. Customer app — Search: history + Discover (Zomato-style) pre-search state — DONE 2026-09-16
Both sub-parts built in one session, Android-only (no backend/schema
changes — both data sources already existed). See
`docs/153_Handover_2026-09-16_Item19_SearchHistory_DiscoverPanel_Built.md`
for full detail. Short version:
- **Search history**: new `SearchHistoryManager.kt` (SharedPreferences,
  same thin-local-cache pattern as `VegModeManager`/`ActiveAddressManager`
  — no backend table, matches this item's own "local is simplest" note
  below). Most-recent-first, capped at 10, dedupes a repeat term to the
  front instead of showing it twice. Recorded once a search actually
  completes (`runSearchOrReload`'s success path), not on every debounced
  keystroke.
- **Discover panel**: new `discoverPanel` overlay in `activity_home.xml`
  (same "elevation + matching background overlay" approach
  `collapsibleFilters` already uses), shown the instant `searchInput`
  gains focus with an empty query, hidden the moment real text is typed
  or focus is lost with nothing typed. Three sections: Recent Searches
  (tappable + individually removable chips, "Clear all"), Popular
  Cuisines (reuses the same `FoodCategory` list the pinned category row
  already loads — no second network call), and Trending Near You (reuses
  `home/popular-items.php` + `PopularItemsAdapter` verbatim, per this
  item's own suggestion below — a second `PopularItemsAdapter` instance,
  not shared with Home's own Popular row, since both can be visible
  independently).

**Not build/device-verified** — same standing sandbox limitation (no
Android SDK here). Static checks only: brace/paren/bracket balance on
both touched/new Kotlin files, XML well-formedness on both touched
resource files, and all 8 new view ids cross-checked against their
`binding.*` references in both directions — all clean.

---

Confirmed via code: `SearchResultsAdapter`/`SearchFiltersBottomSheet`
exist and work, but only in *reactive* mode — typing in
`HomeActivity`'s search box triggers a debounced query
(`searchRunnable`, 400ms) straight into results. There is **no search
-history storage anywhere** (grepped the whole customer app and
backend — no `search_history` table, no local cache) and **no
"Discover" pre-search browsing state** — tapping into search with an
empty query shows nothing to browse, unlike Zomato/Swiggy's "trending
dishes near you" / curated collections shown before the user types
anything. Two sub-parts, can be scoped as one session or split:
- **Search history**: store the last N (e.g. 10) search terms per
  customer (local SharedPreferences is simplest — matches
  `ActiveAddressManager`'s existing local-storage pattern — a backend
  table is only needed if history should sync across devices, which
  hasn't been asked for). Show as tappable chips/rows above the
  keyboard when the search box is empty and focused.
- **Discover screen**: a curated pre-search view (popular dishes
  nearby, trending searches, cuisine shortcuts) shown the moment
  search opens, before any text is typed. Needs a decision on data
  source — could reuse `popular-items.php` (already exists, powers
  Home's Popular row) rather than building a new backend endpoint from
  scratch. Filters (`SearchFiltersBottomSheet`) already exist and can
  likely apply to the Discover view's results too once a query lands,
  no new filter UI needed.

### 20. Restaurant menu screen — two-way category chip/scroll sync — BUILT 2026-09-20 (not build/device-verified)
Confirmed via code: `RestaurantDetailActivity.buildCategoryTabs()`
already builds a horizontal category chip row, and tapping a chip
already jumps the menu scroll to that category
(`scrollContainer.smoothScrollTo`). What's missing is the **reverse
direction** — grepped for a scroll listener
(`OnScrollChangeListener`/`NestedScrollView` scroll callback) tied to
the chip row and found none: manually scrolling the menu list does
**not** auto-highlight the chip for whichever category is currently in
view, the one-way behavior every Zomato/Swiggy-style menu screen has
(tap-to-jump AND scroll-to-highlight both working together). Needs a
scroll listener on the menu's `NestedScrollView` that checks which
category header is nearest the top of the visible area and updates the
active chip in `categoryTabsGroup` accordingly — same
`categoryPositions: List<Pair<String, Int>>` already built for the
tap-to-jump direction can be reused/inverted for this. Also covers the
"category arrangement" ask — confirm with app owner whether chip
*order* should also be reorderable by the restaurant (today it's
whatever order `category_id` naturally returns in) or whether the gap
is purely the scroll-sync behavior.

**RESOLVED 2026-09-20** — see
`docs/160_Handover_2026-09-20_Item20_MenuCategoryChipScrollSync_Built.md`.
Short version: the reverse direction is built (scroll listener on
`scrollContainer` -> highlights the current category's chip, and slides the
chip row so that chip stays on screen), but reading the layout first showed
this doc's premise was incomplete in two ways that would have made a
listener alone invisible to the user: (1) the chip row lives INSIDE the
`NestedScrollView` and scrolls away, so a pinned duplicate row now takes
over once it has; (2) `isChecked` had no visible look (flat white
background forced over Material's checked tint, identical stroke on every
chip), so real checked-state color selectors were added. A chip-tap/Menu-FAB
jump temporarily mutes the listener so the highlight doesn't flicker through
every category the smooth-scroll passes. Customer app only, no backend.
**The "should restaurants be able to reorder chips" question above was NOT
asked or built** — chip order stays `sort_order`-driven server-side.

---

### 21. Admin panel — Category icon: file upload + icon picker (not just a URL text field) — DONE 2026-09-16
See `docs/154_Handover_2026-09-16_Item21_CategoryIconUpload_Picker_Built.md`
for full detail. Short version: `backend/admin/categories.php` now
offers three mutually-exclusive icon inputs (a 13-icon bundled curated
SVG picker, a real file upload — JPG/PNG/WEBP/SVG, 2MB cap, finfo-
sniffed, same pattern as `expenses.php`'s receipt upload — or the
original pasted-URL field, kept for backward compatibility), plus an
explicit "Remove icon" checkbox. Stored in the same `icon_url` column
either way (no schema change). **Found and fixed a real latent bug
while building this**: the customer app's `FoodCategoryAdapter.kt` was
passing `icon_url` straight to Coil with no base-URL resolution — worked
by accident only because every icon so far has been a pasted absolute
URL; a relative upload path (which this item introduces) would have
silently failed to load, the exact same bug class `PromoBannerAdapter.kt`
already had and was fixed for. Now fixed the same way.

---

### 22. Restaurant app — menu item bestseller/spicy/kids-choice/discount toggles missing from the actual editor screen — CORRECTED 2026-09-19, this doc's own "backend already accepts these" claim was WRONG
Found during a deep pass through `docs/bugs.md` §3.2 and
`docs/Status.md`'s "Known Limitations" — both flagged this as open
back in 2026-08-09/10. This doc previously said the backend half was
"already resolved" and only the Android UI was missing. **That was
wrong — checked while starting this item, before writing any code:**

- `menu-items-create.php`'s own docblock says outright:
  *"discount_percent/is_recommended/is_bestseller aren't settable
  here — MenuItemCreateBody doesn't expose them (no UI for them yet
  per MenuFragment's dialog); they default to their schema defaults
  (0/0/0)"* — confirmed in the actual INSERT (hardcodes 0/0/0) and the
  response body (hardcodes `false`/`false`/`0.0`).
- `menu-items-update.php` has no `is_bestseller`/`is_spicy`/
  `is_kids_choice`/`discount_percent` handling in its field-by-field
  `array_key_exists` block at all — grepped the whole file, not
  there. Sending any of those 4 keys today is silently ignored.
- `Models.kt`'s `MenuItemCreateBody`/`MenuItemUpdateBody` don't expose
  these fields either (only `MenuItem`, the *read* model, has
  `isBestseller`/`discountPercent` — and not even `isSpicy`/
  `isKidsChoice`, which aren't modeled on the Android side in any
  form). So neither backend nor Android has any settable path for
  these 4 fields — this was never just a missing-UI item.

**A second, more important problem, also found before coding:**
`crons/auto-update-bestseller-discount.php` is the ONLY thing that
currently writes these 4 columns, and its own docblock is explicit
that this is a **demo/test placeholder**, not a real feature — every
run resets all 4 columns to 0 for every item on a restaurant
(`UPDATE menu_items SET is_bestseller = 0, discount_percent = 0,
is_spicy = 0, is_kids_choice = 0 ... `) and then randomly reassigns
`is_spicy`/`is_kids_choice`/`discount_percent` (bestseller is at least
real-order-ranked when order history exists) to a random slice of
items. **If restaurant-side manual controls are added for these 4
fields as originally scoped, the very next time anyone runs this cron
— which is documented as safe/intended to re-run — it silently
overwrites every restaurant's manual choices with random demo data,
with no warning to the restaurant owner.** This is not a small
addendum to the "just add 4 UI controls" scope; it's a real design
conflict between an existing demo mechanism and the feature this item
asks for.

**Needs an app-owner decision before any code is written:**
1. Is this cron still needed going forward, or was it purely to
   unblock early visual testing before real per-item controls existed?
   If restaurant-side controls ship, the cron should very likely stop
   touching any item a restaurant has manually set (e.g. a new
   `is_bestseller_manual`/`discount_set_manually`-style flag per
   field, or simplest: retire the cron's spicy/kids/discount/bestseller
   steps entirely once real controls exist, keeping only its other
   steps — offers seeding, restaurant tags — which are additive/
   don't fight a manual control the same way).
2. Once that's settled, actual scope is: expose `is_bestseller`,
   `is_spicy`, `is_kids_choice` (3 switches) and `discount_percent`
   (numeric field, 0-90 to match the cron's own existing clamp) on
   both `menu-items-create.php`/`menu-items-update.php` (new
   `array_key_exists` blocks, same pattern every other field on
   `-update.php` already uses) and `MenuItemCreateBody`/
   `MenuItemUpdateBody` in `Models.kt`, then the 4 controls in
   `MenuFragment.kt`'s add/edit dialog the original scope described.
   `is_spicy`/`is_kids_choice` aren't on `MenuItem` (the read model)
   either yet — need adding there too so an edit can pre-fill them.

**RESOLVED 2026-09-19 — app owner's decision: retire the cron's
per-item steps now that real controls are shipping.** Built same
session. See
`docs/156_Handover_2026-09-19_Item22_BestsellerSpicyKidsDiscountControls_Built.md`
for full detail. Short version: `menu-items-create.php`/
`menu-items-update.php` now accept and persist all 4 fields (discount
clamped 0-90, matching the retired cron's own range);
`is_bestseller`/`is_spicy`/`is_kids_choice`/`discount_percent` added to
`Models.kt`'s create/update bodies (`is_spicy`/`is_kids_choice` also
added to the read `MenuItem` model, which didn't have them at all
before); `MenuFragment.kt`'s add/edit dialog gained 3 switches + 1
discount field, pre-filled on edit, sent on save.
`auto-update-bestseller-discount.php`'s Steps 1-4 (bestseller ranking,
discount, spicy, kids-choice — all previously fully-recomputed,
demo/random) were deleted entirely; Steps 5-6 (offer seeding,
restaurant tags — both additive/no conflict with any manual control)
were kept, renumbered 1-2, and the file's docblock rewritten to
document the retirement and why.

**Follow-up, same day:** the app owner also asked to drop the offer-strip
seeding step (former Step 5/1) — it inserted fake "60% OFF"-style text
with no real discount behind it into `restaurant_offers`, a table with
no restaurant/admin control to write real content into either. Removed
entirely rather than kept; the cosmetic strip on the restaurant page now
stays empty for every restaurant until a real control for it exists,
same as it will for `is_bestseller`/etc. before a restaurant sets them.
This is unrelated to the real, working coupon-based offers engine
(`offers-create.php` et al., writes to the separate `promo_offers`
table) — that was never touched by this cron and isn't affected. Only
the restaurant-tags step (Frequently reordered / No packaging charges)
remains in the file now.

---

### 26. Restaurant self-service payout requests (new — found 2026-09-15 while fixing dashboard's dead "Pending payout requests" widget)
Today a restaurant can only ever be paid via admin-initiated "Pay Now"
(`admin/settlements.php` → `lib/ledger.php`'s `record_settlement()`) —
there is no way for a restaurant to actively request payout of what
`current_due` shows admin owes them, unlike riders, who already have a
complete self-service request lifecycle (`rider_payout_requests` /
`lib/rider_payout.php`: request → approve → process → complete, with
its own admin queue on `admin/rider-payouts.php`). Confirmed via code:
no `api/v1/restaurant/payout*.php` endpoint exists, and no restaurant
app screen calls one. `accounte.md`'s own spec never describes this
either — Settlements is written as purely admin-initiated throughout.

**Not a copy of the rider flow** — the underlying data shape is
different. Rider requests debit a pre-earned `earnings_balance` up
front, at request time (migration 74's own documented reasoning for
why an up-front hold is the safe design). Restaurants have no
equivalent balance — `current_due` is a running ledger figure (can
move between request and approval as new orders settle), not a
withdrawable pool, so an up-front-hold model doesn't translate
directly. Needs an app-owner decision on the actual mechanics before
coding: does requesting freeze the `current_due` figure at
request-time (snapshot, like rider's balance hold), or does approval
just pay out whatever `current_due` is at approval time (live,
no snapshot)? Restaurants already have verified bank details on file
(`restaurant_bank_details`, migration 38/59) so no new bank-detail
flow is needed, only the request/approve/pay lifecycle itself.

Scope, once the mechanics question above is answered: one endpoint
(`api/v1/restaurant/payout.php`, GET history / POST request, same
shape as `rider/payout.php`), a `restaurant_payout_requests` table
(mirroring `rider_payout_requests`'s structure), an admin
approve/reject/complete queue (mirroring `admin/rider-payouts.php`),
and a restaurant-app screen to raise a request + see status.

---

## P2 — Nice-to-have, no dependency on anything above

### 23. Cashback / reward engine
No file, table, or logic found anywhere for this — would be new scope
from scratch, not a partial build.

### 24. Google Login (social sign-in)
No OAuth wiring found in any auth endpoint. Current auth is
email-OTP-only across all four apps; this would be additive, not a fix.

### 25. Dark mode (customer app)
No `values-night` resource folder exists. Standard Android
`values-night` + `AppCompatDelegate` approach — mechanical work, mainly
auditing every screen for hardcoded (non-theme) colors first.

---

## Already verified built (do NOT re-open these)

For reference — these all showed up as "pending" in one stale doc or
another but were confirmed present in actual code during this review:
Rider App (all phases), Rider Assignment Engine, Delivery + Pickup OTP,
Live Tracking, Rider Earnings/Statement, Restaurant Staff/RBAC, Temporary
Closure/Holiday Scheduling, Review Reporting/Moderation, Wallet Checkout,
Wallet Refund (incl. auto-refund-to-wallet on cancel), Wallet Withdrawal,
Settlement Screenshot upload, Finance Analytics page, Customer Refund
Requests, Payment/Refund Reconciliation page, Email OTP Provider
Failover, Full Offers Engine (incl. coupon-based apply-mode), Scheduled
Orders ("Schedule for later"), real Push Notifications on order status
change, Customer Complete-Profile flow, Customer app Offer display on
menu/cart, and the Restaurant app's Cancel-Retention flow's bottom sheet
(doc 129 called this "not yet built" but `CancelOrderOptionsBottomSheet.kt`
already exists and is wired).

**Note:** the Support Ticket System's *admin-side backend* (schema +
library + admin view/reply page) is also already built — only the
customer/restaurant/rider raise-a-ticket side is missing, which is why
it's listed as a P1 gap above (item 6) rather than here.

---

## Two large architecture docs — MERGED into one verified plan, 2026-09-13

`docs/AnyDrop_Admin_Management_Plan.md` (2034 lines) and
`docs/AnyDrop_Current_Admin_Gaps_India_Scale.md` (1389 lines) were
originally just flagged here as unreferenced planning docs. Per app
owner request, they were read in full a second time and merged into
one current, code-verified plan:
**`docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md`**.

Both source docs describe the same initiative (scaling the admin panel
to multi-state/multi-city) from two angles — one an architecture
proposal, the other a gap analysis against it — and neither had been
re-checked against code since `v31.zip`. The merge re-verified every
item in both against current code rather than trusting either doc's
age:
- **Most of what both docs called "missing" is now actually done** —
  pricing/COD/payment-restriction hierarchical inheritance, area-scoped
  admin RBAC (Item #9), area merge safety, and most of location-aware
  analytics were all confirmed built, mostly by this week's Item #9
  sessions.
- **2 concrete, still-open gaps were sharp enough to promote into this
  list as their own numbered items** rather than stay buried in a
  planning doc — commission hierarchy inheritance (item #10) and
  controlled admin creation (item #11). A third, `seed-admin.php`'s
  live exposure (item #5), was found during the same review and had
  never been tracked anywhere before.
- **Everything else from both docs** (GST/tax architecture, a formal
  state/city role-naming hierarchy, admin 2FA, global-vs-local settings
  separation, global search, bulk operations, city-launch wizard) is
  catalogued with its current verified status in the merged plan doc,
  but deliberately NOT broken into individual numbered items here —
  several are genuinely large sub-projects in their own right (GST
  especially), and how far to pursue the rest is a strategic scope call
  for the app owner (how many states/cities, how soon) rather than
  something to assume and start building. The merged plan doc ends with
  its own recommended sequencing opinion for whichever of those the app
  owner wants to pick up next.

---

### 27. Restaurant-created offers now feed the customer-facing offer strip, with an animated ticker for multiple offers — RESOLVED 2026-09-19 (item #22 follow-up)

App owner ask, same session as items #22's two follow-ups: once the
demo cron's fake offer-strip text was removed (leaving the strip
permanently empty), make a restaurant's own real, created offers show
up there instead — and if a restaurant has more than one live offer,
cycle through them with a proper animation rather than a static count.

**Backend** — new `get_offer_strip_for_restaurant()` in `lib/offers.php`,
called from `restaurants/menu.php` in place of the retired
`restaurant_offers` table query. Reads real `promo_offers` rows
(date/time/customer-eligibility checked, same as the existing
`get_browsable_offers_for_restaurant()` used for menu-item badges) —
but deliberately broader: `free_delivery` and `coupon_based` offers ARE
included here (browsable badges exclude both), since a strip is
marketing, not a per-item claim, so "free delivery today" and "use code
X" are both worth surfacing even though neither auto-applies. Response
shape kept identical (`{id, title, description}`) — `title` is the
restaurant's own free-text offer name, `description` is the mechanic
(`offer_badge_label()`, e.g. "50% OFF") plus a coupon code or
minimum-order note when relevant. Added a `free_delivery` case to
`offer_badge_label()`'s own switch (previously never reached — the
existing browsable-offers/coupons-list callers never passed it a
free_delivery row) so the strip doesn't show a duplicated
"title · title" line for one.

**Customer app** — new `OfferStripCarouselView` (`ui/common/`), built on
`TextSwitcher` with a short fade+upward-slide transition
(`offer_strip_text_in/out.xml`), same "2+ = auto-advance every 4.5s,
exactly 1 = static, 0 = hidden by the caller" shape and interval
`RestaurantBannerCarouselView`/`DishPhotoCarouselView` already use for
every other auto-advancing surface in this app. Replaces the old
static `detailOffersCount` TextView in `activity_restaurant_detail.xml`
(same id, same weighted slot) — `RestaurantDetailActivity.kt` now
passes it each offer's `"{title} · {description}"` line instead of a
"N offers" count string. Tapping the strip still opens
`OffersBottomSheetFragment` with the full list, unchanged.

Not build/device-verified (same standing sandbox ceiling — no
Gradle/Android SDK/PHP/MySQL here); see
`docs/158_Handover_2026-09-19_Item27_RealOfferStripAnimatedTicker_Built.md`
for the full verification-performed/not-performed breakdown.

---

### 28. "No packaging charges" restaurant tag made real (restaurant-controlled), replacing its random demo assignment — RESOLVED 2026-09-19

App owner ask, same day as item #27. Checked before building anything:
`packing_charge` (on `orders`) was purely a single PLATFORM-WIDE flat
setting (`lib/orders.php`'s `price_cart()`:
`get_setting('packing_charge_flat', 0)`) — there was no per-restaurant
packaging-charge concept anywhere in the codebase. The "No packaging
charges" tag (`restaurant_tags` slug `no_packaging_charges`, migration
14) therefore had nothing real to attach to; it could never have
legitimately varied restaurant-to-restaurant, since the fee (whatever
it is) applies identically to every restaurant on the platform.

App owner picked the bigger of two options offered: give restaurants a
real control — whether THIS restaurant absorbs the platform's packing
charge itself instead of passing it to its own customers.

**Migration 95** — `restaurants.waives_packing_charge` (`TINYINT(1)
NOT NULL DEFAULT 0`). Defaults false for every existing restaurant, so
no checkout total changes the moment this migration runs.

**`lib/orders.php`'s `price_cart()`** — `packing_charge` is now `0.0`
for any order whose restaurant has `waives_packing_charge = 1`,
`get_setting('packing_charge_flat', 0)` unchanged otherwise. Single
source of truth for both the `cart/validate.php` preview and real order
placement, per this function's own existing "one function, every
caller" contract — no separate change needed anywhere else.

**`restaurant/profile-update.php`** — new optional
`waives_packing_charge` field, plain boolean, no floor/review logic
needed. Toggling it also INSERTs/DELETEs the restaurant's own row in
`restaurant_tag_map` for the `no_packaging_charges` tag id, so every
existing read site (`restaurants/list.php`, `restaurants/menu.php`,
`search/search.php`, `home/category-items.php`) picks this up with
**zero code changes** — they already just JOIN `restaurant_tag_map`,
exactly as they did when a demo cron wrote that mapping; only how the
mapping gets written changed.

**Restaurant app** — new `waivesPackingCharge` field on
`RestaurantProfileDetail`/`ProfileUpdateBody` (`Models.kt`); new
"Free packaging for customers" switch in `EditProfileActivity`'s Edit
Profile screen (`activity_edit_profile.xml`), right below the minimum
order amount field.

**Customer app** — no changes needed at all. The existing
`detailTagsGroup` chip-rendering code in `RestaurantDetailActivity.kt`
already reads whatever `restaurant.tags` the backend returns; since
that's unchanged in shape, a restaurant toggling this on now makes the
real checkmark-pill tag appear/disappear on their own detail page with
no client-side work.

`frequently_reordered` (the other tag the now much-reduced cron still
randomly assigns) was explicitly NOT addressed this round — only asked
about packaging.

Not build/device-verified (same standing sandbox ceiling). See
`docs/159_Handover_2026-09-19_Item28_RealPackagingWaiverTag_Built.md`
for the full verification-performed/not-performed breakdown.
