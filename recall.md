# Anydrop — REAL PENDING FEATURES / NEXT BUILD RECALL

> Purpose: This is the **current recall file for Claude Code**.
> It separates genuinely pending product/architecture work from old historical
> "test pending" notes in `docs/Status.md` and `docs/restorent/00_Status.md`.
>
> **Important:** Do NOT reopen already completed Customer/Restaurant core work
> merely because an old status entry says "pending". If a feature is already
> implemented and the owner has device-tested it, treat the old status as stale.

---

## 0. Current Reality

Anydrop's Customer App + Restaurant App + core backend are already substantially
built and tested by the owner.

The remaining work is primarily:

1. Admin Panel + platform control system
2. Area-wise service/availability rules
3. Restaurant Offers Engine
4. Financial / settlement / ledger completion
5. Customer support + refund system
6. Restaurant analytics / remaining restaurant operational features
7. Staff / RBAC
8. Rider App + live delivery tracking
9. Production security / payment hardening
10. Selected customer UX edge cases and future growth features

Do not confuse these with historical test notes.

**2026-08-22 (session continuing item 15) — re-check pass:** Item 15
(section 4b) is still 🟡 built/not device-verified — no evidence found
that the owner has run its 7-step verification checklist yet, so its
status was left untouched (not reopened, not marked done). Re-reading
recall.md fresh for the next item surfaced that sections 5 and 6 (Phase
B items 16 and 17) had stale 🔴 PENDING lines even though the actual
source (`backend/admin/banners.php`, `promo-banners.php`,
`HomeActivity.kt`, `activity_home.xml`) shows both already built —
corrected in place, see sections 5, 6, and 33. **Phase B now has no
remaining Claude-actionable pending code** — item 19 (section 8) is
blocked on the owner setting up a real Google Maps API key/billing, not
on missing code. Next session should either (a) run device/build
verification for items 13–17 once a PHP CLI/DB/Android build
environment is available, or (b) move to Phase C ("Money" — item 20,
Platform ledger) if the owner wants forward progress before
verification happens.

**2026-08-22 (same day, continuing into Phase C) — items 20-23 built.**
Owner resolved section 13's open commission question: category- AND
area-specific overrides on top of a flat default (most-specific-wins),
built as `commission_rules` (migration 38) + `lib/commission.php`.
Full settlement chain built together per owner's explicit request:
`lib/ledger.php` (due ledger + platform ledger writers + the Pay Now
transaction), `admin/commission-rules.php`, `admin/settlements.php`
(per-restaurant ledger statement + bank details + Pay Now),
`admin/platform-ledger.php` (doc 19 §6b's Cash Flow report +
reconciliation check). `price_cart()`/`orders/create.php` now compute
and snapshot commission per line item instead of one flat order-level
number — a restaurant with no commission_rules configured sees
identical numbers to before, so this is additive, not a behaviour
change for anyone not using the new rules.

**Deliberately NOT wired** (see section 13's "NOT WIRED" list, and
each function's own kdoc in `lib/ledger.php`): automatic ledger entry
on COD-order-delivery. Genuinely blocked on another unbuilt piece —
there is no 'delivered' order-status transition anywhere in the
codebase yet (Rider App, Phase G, items 43-48). The UPI side (the
other half of this "NOT WIRED" note as of 2026-08-22) is wired as of
2026-08-23 — see item 24's update and `docs/23_Native_UPI_Payment_
Gateway_Architecture_2026-08-23.md`. Manual "Pay Now" settlement is
fully live today, independent of the remaining COD gap.

Next session: either device/build-verify everything 🟡 across Phase B
+ Phase C once a PHP CLI/DB/Android environment exists, or continue
forward — items 24 (Payment transaction architecture) or 25 (Refund
system) are the next genuinely-buildable Phase C items; 21/23's
"NOT WIRED" gap will resolve naturally once Phase G (Rider) or item 24
lands and someone remembers to call `record_cod_order_ledger_entry()`
/ `record_paid_order_ledger_entries()` from those new trigger points.

**2026-08-23 (follow-up session, picking up the item-15 handover) —
re-check pass + one real fix.** The old `NEXT_SESSION_PROMPT_item15.md`
handover was stale: items 15/16/17 were already resolved per this
section's own 2026-08-22 notes above, so per the file's own rule that
was left untouched rather than reopened. Followed recall.md's own
current next-session prompt (bottom of this file) instead, which
pointed at item 24's follow-up list. Did the one genuinely
Claude-actionable item on that list that doesn't need a live DB/build
env: item 24's follow-up #4, the fake "Cancel and pay by COD" button
in `UpiPaymentActivity.kt` (it only showed a toast and never touched
the backend). Built a real endpoint,
`backend/api/v1/orders/payment-switch-cod.php`, reusing
`orders/create.php`'s exact payment-restriction + COD-eligibility
function pair, and wired the Android button to call it with a real
confirm dialog. Full detail in doc 23 §A4b and item 24's update in
section 33 below. Everything else on that follow-up list (migrations
40/41 on real MySQL, Android Studio/ZXing compile check, full live
click-through) still needs the same PHP CLI/live-DB/Android-build
environment every session here has lacked — genuinely not buildable
further in this sandbox.

**2026-08-23 (same day, follow-up session #2) — item 25, Refund
System, built.** Re-verified the previous session's file claims
against actual `ls`/timestamps first (rule 34) before trusting them —
all confirmed genuine, nothing stale to correct. Confirmed the
sandbox's standing limitation is unchanged (still no `php`/`mysql`/
Android SDK, network still disabled) before doing anything further.
Owner chose to build item 25 (Refund System) in parallel rather than
wait on device/build verification for item 24. Built: migration 42b
(`refunds` table, admin-configurable `refund_expected_days` setting,
`refunds_view`/`refunds_manage` RBAC keys), `lib/refunds.php` (single
write-path, mirrors `lib/ledger.php`'s pattern — `create_refund_
request()` / `approve_refund()` / `mark_refund_processing()` /
`complete_refund()` / `reject_refund()`), `admin/refunds.php` (review
queue, same "admin does the manual transfer, this system tracks and
reconciles it" model as `payment-pending.php` — no gateway refund API
exists). Found and closed a real gap while wiring this in: neither
`orders/cancel.php` nor `restaurant/orders-reject.php` ever checked
`payment_status` before flipping an order to cancelled/rejected — a
UPI-paid order's money could get cancelled with zero record anything
was owed back. Both now auto-create a `requested` refund when
`payment_status === 'paid'`. `format_order()` now returns a `refund`
object inline on every order (recall.md section 19's required
Amount/Reason/Method/Expected date/Reference/Timeline fields) so no
new customer-facing endpoint was needed. Full detail in section 19
(updated above) and the NEXT SESSION PROMPT at the bottom. Caught one
real bug during a static self-review before finishing: `admin/refunds.php`
first draft assumed `admin_require_login()` returns a `'permissions'`
array — it doesn't (`admin_auth.php`'s actual pattern is
`admin_has_permission($adminId, $key)`, checked directly) — fixed
before ending the session. **Not device/build-verified** — same
standing sandbox limitation. Android/customer-app UI for viewing
refund status was NOT touched this session (backend-only, per the
owner's "build in parallel" framing) — flagged as the one remaining
customer-facing gap in the NEXT SESSION PROMPT.

**2026-08-23 (follow-up session #3) — item 25's flagged customer-app
gap closed: refund status now shows on OrderStatusActivity.** Re-ran
the standing environment check first — still no `php`/`mysql`/Android
SDK, network still disabled (confirmed with a live `curl` this time,
not just an assumption) — so A.1–A.4 (UPI gateway) and B.5–B.7
(Refund) verification checklists remain undoable in this sandbox, per
the NEXT SESSION PROMPT's own framing. Owner chose to build the
refund-status UI screen instead (the one remaining gap section 19 and
the NEXT SESSION PROMPT both flagged) rather than wait on device/build
verification. Verified the previous two sessions' file claims against
actual `ls`/timestamps and `format_order()`'s real `refund` shape in
`lib/orders.php` before writing any Kotlin — all confirmed genuine.
Built: `RefundInfo`/`RefundTimelineEntry` data classes in
`network/Models.kt` (mirrors `format_order()`'s `refund` object field-
for-field) + a `refund: RefundInfo?` field added to `Order`; a new
`refundCard` section in `activity_order_status.xml` (same
show/hide-on-null convention as `riderCard`/`otpCard`); render logic
in `OrderStatusActivity.kt` — `loadScheduledFor()` renamed
`loadOrderDetail()` and now also populates the refund card in the same
one-shot `GET /orders/{id}` call (no new endpoint, per doc 23/section
19's design), with status-colored label (info/success/error via
existing `info_fg`/`success_fg`/`error_fg` colors), amount, reason
(swaps to `reject_reason` when status is `rejected`), method, a
conditionally-shown expected-by date (SQL DATE format, hidden once
`refunded`/`rejected`), a conditionally-shown reference, and a
programmatic-TextView timeline list (server already trims it to only
passed stages via `array_filter`, so no placeholder rows needed).
Also wired `cancelOrder()`'s success path to re-fetch and re-render
the refund card immediately, since cancelling a paid order
auto-creates a `requested` refund server-side
(`orders/cancel.php`) — without this the card would only have
appeared on the *next* time the screen opens, not the same session.
New strings added to `strings.xml` (`refund_*` keys). **Not
device/build-verified** — same standing sandbox limitation; view-
binding IDs were hand-matched between the new XML and the Kotlin file
the same way UpiPaymentActivity's were (doc 23 §11 admits this same
gap), never compiler-checked. No live-DB/live-app data was available
to sanity-check real render output against, so this is a static
read-the-code-carefully build like every other session here, not a
click-through-tested one. Next session (once tooling exists, or if
the owner wants to keep building forward): add this file's Kotlin/XML
changes to A.2/A.4's "confirm it actually compiles" checklist item,
and B.6's live click-through should include *seeing this card render
correctly* at each refund lifecycle stage as an explicit new
sub-step.

**2026-08-23 (follow-up session #4) — item 26, Customer Wallet,
backend + admin built (checkout integration deliberately deferred).**
Re-checked the standing environment first (still no `php`/`mysql`/
Android SDK, live `curl` still failing) before starting. Owner chose
Wallet over Offers Engine / real-gateway prep. Read doc 19 §3's schema
sketch (`customer_wallets`/`wallet_transactions`) and §12's explicitly-
flagged-open "split payment vs wallet-only" question before designing
anything — resolved it the same way doc 23 §A5 and migration 42b both
already resolved their own "no partial" questions: wallet-only, no
split, consistent with the rest of this codebase's payment model.
Built: migration 43b, `lib/wallet.php` (mirrors `lib/refunds.php`'s
"one write-path" shape, `SELECT ... FOR UPDATE` row-locking so
concurrent credits/debits on the same wallet can't race off a stale
balance read), `api/v1/customer/wallet.php` (read-only balance +
history), and a wallet section added into the *existing*
`admin/customers.php` customer-detail modal (balance, last 5
transactions, admin credit/debit adjustment form) rather than a new
standalone admin page — that file's own header comment had already
flagged exactly this as the reason no wallet action existed there yet.
Caught and fixed one real gap during a self-review before finishing:
`admin/customers.php`'s header kdoc still said "No wallet-adjustment
action here yet" after the section was added — corrected to describe
what's actually there now. **Explicitly NOT built this session, each
a real remaining gap, not an oversight:** checkout integration
(`orders/create.php` doesn't accept `payment_method='wallet'` yet,
`debit_wallet_for_order()` exists in `lib/wallet.php` but has no
caller); `CheckoutActivity`'s wallet radio option / `PaymentMethodsResult
.walletAllowed`; the customer-app Wallet balance/history screen
(Profile menu row) — no Android/Kotlin touched this session, backend +
admin only; `lib/refunds.php`'s reserved `method='wallet'` refund-to-
wallet path (`complete_refund()` still only handles the manual-bank-
transfer method); and cashback granting/expiry (the
`wallet_cashback_expiry_days` setting is stored but nothing computes,
grants, or expires a cashback credit — no trigger point or scheduler
exists anywhere in this codebase to hook into yet). Full detail in
section 18 (updated above) and the NEXT SESSION PROMPT at the bottom.
**Not device/build-verified** — same standing sandbox limitation.

---

# 1. ADMIN PANEL — MAJOR PENDING MODULE

**Status: 🔴 GENUINELY PENDING / PARTIALLY STARTED**

The Admin Panel must become the central control plane of Anydrop.

Reference:
- `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md`
- `docs/21_Production_Feature_Gap_Plan.md`

Current admin implementation is much smaller than the documented full scope.
The next implementation phases should expand Admin into the following modules.

## 1.1 Admin Dashboard

Admin home should provide:

- Today's orders
- Revenue
- Active customers
- Active restaurants
- Online/active riders when Rider App exists
- Pending restaurant approvals
- Pending rider approvals
- Pending payouts
- Open support tickets
- Quick links to operational problems

Full analytics can remain a separate module.

**Reference:** `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Dashboard / Analytics sections.

---

# 2. AREA MANAGEMENT — CORE ADMIN CONTROL SYSTEM

**Status: ✅ DONE 2026-08-21 — verified live-tested by app owner, see done.md (includes a 2026-08-22 dropdown-breadcrumb bug fix, also verified)**

**⚠️ Live-DB lesson learned, applies project-wide, not just here:**
migration 30 used `CREATE TABLE IF NOT EXISTS service_areas`, then got
edited TWICE afterward to change the `level` ENUM's values (the
'area'->'village' rename, then the 'city'+'village'->'city_village'
merge). Once a DB has already run migration 30 once, `IF NOT EXISTS`
means those later file edits never reach that DB's actual table —
CREATE-IF-NOT-EXISTS is a no-op on an existing table, it doesn't apply
column changes. This is exactly what caused the live
`PDOException: ... Data truncated for column 'level'` the app owner hit
adding a City/Village node — the live table's ENUM was stuck on an
older set of values than what areas.php now sends it.
**`backend/sql/34_migration_fix_service_areas_level_enum.sql` is the
fix — run it once on any DB that hit this error.** Lesson for future
sessions: once a migration has plausibly already been run somewhere,
schema changes to that concept need a NEW numbered migration (ALTER),
never an edit to the original file's CREATE statement — same
convention this project already uses everywhere else (see how
migration 28 alters what migration 22 created, rather than editing 22).

`backend/sql/30_migration_service_areas.sql` + `backend/admin/areas.php`
now exist: the `service_areas` hierarchy table, additive `area_id` on
`restaurants`/`customer_addresses`, and a full admin CRUD screen
(add/edit/deactivate/delete/test-coordinates). Needs the migration run
on the live DB and a live click-through before this can move to ✅ DONE.

**2026-08-21 (later same day), per app owner:** the deepest hierarchy
level is called **Village**, not Area — so the chain is now
`State → District → City → Village` (e.g. Rajasthan → Jodhpur → Osian →
Village). Renamed in the still-unrun migration's `level` ENUM
(`'area'` → `'village'`) and in `backend/admin/areas.php` +
`backend/admin/restaurants.php` (labels, comparisons, the area-assign
dropdown). Safe to do as a straight rename since the migration has
never been run against the live DB yet. **Not** renamed: the
`service_areas` table name and the `area_id` FK columns — those refer
to the "service area" hierarchy concept as a whole, not specifically to
this leaf level, so they stay as-is.

**2026-08-21 (restructured again, same day), per app owner:** field
list is now `State → District → City/Village → Area (optional)`.
'city' and the 'village' rename above are merged into one level,
`city_village` (label "City/Village" — one node, urban or rural, no
separate levels for each). Below that, `area` is back — but now
genuinely **optional**: a City/Village node doesn't need an Area child
at all; add one only when a specific sub-locality needs its own rule
(see the chat's "10 areas in Jodhpur" explanation — most won't need
individual entries). Because Area is optional, whichever node ends up
deepest in a branch is the resolution-relevant one, so
`center_lat`/`center_lng`/`radius_km` can now be set on either
`city_village` or `area` (not restricted to one fixed level anymore) —
`areas.php`'s test-coordinates tool and `restaurants.php`'s area-assign
dropdown both updated to match on "has coordinates set" rather than a
specific level name.

**2026-08-21 (Fetch by Pincode confirmed working live by app owner) —
Add form reworked again, same day:** the Add form is no longer
"pick a parent, add one child." It's now a single form with **State,
District, City/Village (all required), Area (optional)** — submit
creates whichever of those don't already exist and reuses whichever do
(matched case-insensitively, correctly scoped so a same-named District
under a different State is never confused with it). "Fetch by Pincode"
now auto-fills State + District directly (those are reliable at
pincode level) and offers City/Village and Area as separate
click-to-fill suggestions per post-office name (since one pincode's
post offices can be either, per the chat explanation this session).
Each field also has a datalist of existing names for autocomplete/reuse
even without using Pincode. The Edit form is unchanged — it still edits
one existing node's own name/coordinates.

**2026-08-22 — Fetch by Pincode now also suggests center_lat/center_lng:**
`backend/admin/api/fetch-pincode.php` additionally geocodes the pincode
via OpenStreetMap's free Nominatim API (server-side proxy, same
CORS/key-hiding reasoning as the existing India Post call) and returns
`center_lat`/`center_lng`. `areas.php`'s Add form pre-fills the Center
latitude/longitude fields from this (still fully editable) alongside
the existing State/District auto-fill. **Important caveat, stated
explicitly to the app owner:** this is the PINCODE's centroid, not the
true center of whichever City/Village/Area actually gets created — a
pincode can span several villages — so treat it as a starting point
only and use the existing "test coordinates" tool to sanity-check
before relying on it for real area resolution. Geocoding failure never
blocks the rest of the pincode lookup (state/district/suggestions still
come back). Not yet live-tested (same sandbox-has-no-outbound-network
caveat as the original India Post integration) — needs a live check:
fetch a pincode, confirm lat/lng populate, confirm they're roughly in
the right place, confirm add-area still works if geocoding fails.

**2026-08-22 (same day) — separate "Get coordinates" button for a
specific Area/City-Village name, not just the pincode centroid:**
app owner's follow-up question — if Osian's pincode is entered but the
node being created is "Neora" (an Area *inside* Osian), the pincode-
centroid coordinate above is Osian's average point, not Neora's real
location, since one pincode commonly covers several distinct
localities. New endpoint `backend/admin/api/geocode-locality.php`
geocodes by NAME instead of pincode — proxies Nominatim's free-text
`search` endpoint with the fullest context available
(`name, city_village, district, state, India`) so a same-named place
elsewhere in India isn't matched by mistake. New "📍 Get coordinates
for this Area/City-Village name" button on the Add form (right under
the Area field) calls it — reads whichever of Area/City-Village is
currently filled in (Area takes priority, being more specific), fills
Center lat/lng, and shows Nominatim's own matched place name back to
the admin so they can sanity-check it's really the right place before
trusting it. Falls back cleanly with a clear message ("look it up on
Google Maps and enter manually") when OSM doesn't have that locality
mapped — rural India coverage in OSM is inconsistent, a miss is
expected sometimes, not a bug. Same 1-req/sec Nominatim usage-policy
constraint as the pincode geocoding — this is only ever a single
admin-initiated click, never call it in a loop.

**2026-08-22 (later same day) — same "Get coordinates" button added to
the Edit form, for already-created areas:** app owner asked for a way
to re-geocode an *existing* node's lat/lng by name, not just when
first adding one. The Edit form only has a single Name field (not
separate State/District/City-Village inputs like Add does), so a new
`area_ancestor_names_by_level()` helper walks the node's own
`parent_id` chain server-side to recover its District/State/
City-Village context, embedded as `data-*` attributes on a
"📍 Re-fetch coordinates by name" button next to the lat/lng fields.
Click fills the two input boxes only — same as Add, this never
auto-saves; the admin still has to hit Save, so a bad match can be
undone by just not saving / re-fetching again.

Not yet live-tested (either geocode button) — needs: a name Nominatim
can find (confirm accurate match + label), a name it can't find
(confirm the clean fallback message), Area-vs-City/Village priority on
Add picks the right field, and the Edit button's recovered ancestor
context is actually correct for a couple of real existing nodes.

Still genuinely pending after that: everything in section 3-5 below
(area-wise restaurant visibility, COD rules, banner targeting) and
restaurant onboarding not yet writing `restaurants.area_id` — this
session only built the control table + admin CRUD, not the
consumption side.

This must be implemented early because multiple other features depend on area
resolution.

Reference:
- `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — `Area Management`
- `docs/21_Production_Feature_Gap_Plan.md` — area-wise analytics/operations

## 2.1 Hierarchy

Admin should be able to create/manage:

```text
State
  ↓
District
  ↓
City
  ↓
Area
```

Example:

```text
Rajasthan
  └── Jodhpur
       └── Osian
            ├── Main Osian
            ├── Teliya Mohalla
            └── Other local areas
```

The documented v1 architecture uses one `service_areas` adjacency-list table
with `parent_id`, `level`, `is_active`, center latitude/longitude and radius.

Restaurants should have an `area_id`.
Customer saved addresses should resolve to an `area_id` server-side.

**2026-08-21 (same day) — duplicate-node bug reported and fixed:** app
owner added Osian (City/Village) once, then later added an Area
("Neora") under State=Rajasthan/District=Jodhpur/City-Village=Osian
again — and got a SECOND "Osian" row instead of the first one being
reused. Root cause: `find_or_create_area_node()` matches City/Village
scoped to its District's exact `parent_id` — so if the District typed
or pincode-fetched the second time didn't resolve to the exact same
existing District row (e.g. a trailing-space/spelling difference, or a
different pincode reporting a slightly different official District
name like "Jodhpur" vs "Jodhpur Rural"), a brand-new District gets
created too, and Osian gets created fresh under THAT one — two
legitimately-different rows that happen to share a name, not a
same-parent collision. **Fix shipped, two parts:**
1. A duplicate-detection banner at the top of the Hierarchy list
   (same level + same name, case-insensitive, regardless of parent) —
   shows each match's full breadcrumb path so it's obvious whether
   they're a true same-parent double-add or a different-parent split.
2. A **Merge duplicate nodes** tool (needs `areas_delete` permission) —
   pick "Duplicate" and "Keep" (same level required), submit: the
   duplicate's children, and any restaurants/customer_addresses/banners
   assigned to it, all get moved onto "Keep" (one transaction — no
   half-merged state), then the duplicate row is deleted.
This does NOT prevent every possible future duplicate (a genuinely
different District name is a legitimate difference, not a bug) — it
gives the admin a safe way to fix one after the fact, since the tool
can't know in advance which near-duplicates are "the same place" vs.
actually different.

**Also this session, same request:** any dropdown elsewhere where an
admin picks a service_areas node (`restaurants.php`'s area-assign,
`banners.php`'s area targeting) now shows the full breadcrumb —
"Neora, Osian, Jodhpur, Rajasthan" style, most-specific-first,
comma-separated — instead of just the bare node name, via a new shared
`admin_area_breadcrumb_compact()` helper in `_bootstrap.php` (loaded by
every admin page already). This is the same duplicate-distinguishing
problem as the merge tool above, just for assignment dropdowns instead
of the Hierarchy list — with two same-named nodes possible, "Osian"
alone in a dropdown was ambiguous; the full path isn't.

---

# 3. AREA-WISE RESTAURANT VISIBILITY

**Status: 🟡 BUILT 2026-08-22, NOT build/device-verified**

**2026-08-22 session note:** Most of the infrastructure this item needs
already existed unused — `lib/geo.php`'s `resolve_service_area()`,
`restaurants.area_id`/`customer_addresses.area_id` (migration 30),
`home/promo-banners.php` already consuming `resolve_service_area()` for
area-targeted banners (recall.md item 5 below is also actually already
built, despite its own status line), and `admin/restaurants.php`
already having the area-assign dropdown. The one real gap — this
endpoint itself never applying the area match — is now closed:
`backend/api/v1/restaurants/list.php` resolves the customer's lat/lng
to their nearest service area (same eligible-set rule as
promo-banners.php: nearest node + its parent when the nearest is
level='area') and excludes a restaurant whose `area_id` doesn't match,
UNLESS either side is unresolved (`area_id` still NULL, or customer has
no area match) — same "don't hide behind unresolved data" stance the
existing radius check already takes. Layered strictly on top of the
existing per-restaurant `delivery_radius_km` haversine check, never
replacing it, per the ⚠️ clarification below.

Also found: recall.md item 6 ("No Restaurant Available State") was
**already fully built** in `HomeActivity.kt`/`activity_home.xml`
(`setServiceAreaUnavailable()`) — full-screen state replacing all
scrolling content on an unfiltered empty Home, matching this doc's
"must NOT show" list exactly. Only gap found there: the screen's only
button was "Try again" (re-run same load), with no way to actually
change location — recall.md's own spec calls for "Change Location" as
the primary action. Added `btnServiceAreaChangeLocation` as a new
primary button (routes through the existing `openLocationPicker()`,
same as the GPS-off banner), kept "Try again" as a secondary action
for its own legitimate case (arriving in an area that got approved or
just launched since last check).

**Not build/device-verified** — no PHP CLI / Android SDK in this
sandbox, same standing limitation as every other session. Needs: a
live area-mismatch case (restaurant assigned to a different area than
the resolved customer, confirm it's excluded), an unassigned-restaurant
case (area_id NULL, confirm it's still shown), and the new Change
Location button end-to-end.

**Explicitly out of scope, noted not touched:** `search.php` has no
`delivery_radius_km` enforcement at all (unlike list.php) and
duplicates its own local `haversine_km()` instead of using
`lib/geo.php` — pre-existing gap, separate from this item.

Customer restaurant discovery must become area-aware while retaining sensible
GPS/radius validation.

Example:

```text
Customer location
      ↓
Resolve service area
      ↓
Osian
      ↓
Fetch active restaurants in Osian
      ↓
Apply restaurant delivery-radius / operational checks
```

Recommended v1 rule from the existing Admin spec:

> Keep both area matching AND restaurant delivery-radius checks rather than
> replacing radius filtering with area-only filtering.

This prevents accidental visibility changes at area boundaries.

## ⚠️ IMPORTANT CLARIFICATION (app owner, 2026-08-21) — do not get this wrong

There are **two different radii** in this system and they must never be
conflated:

1. `service_areas.radius_km` (migration 30, level='area' only) — used ONLY
   to resolve which service area a customer's GPS point / saved address
   falls into (recall.md item 2's "test coordinates" tool). Measured from
   the **area's own center point** (`center_lat`/`center_lng`).
2. `restaurants.delivery_radius_km` (already exists, `01_schema.sql`,
   default 5.0) — this is the ACTUAL delivery-eligibility radius, and it is
   measured from **that specific restaurant's own location**
   (`restaurants.latitude`/`longitude`) to the **customer's delivery
   address**, per restaurant, independently of the area boundary.

Example (owner's own words): if Osian's delivery radius is 5 km, that means
**5 km from the restaurant to the delivery location** — NOT 5 km from
Osian's area center. Two restaurants inside the same Osian service area can
sit at different points inside it and therefore have different actual
delivery-eligible zones, even with the same 5 km setting. **Never implement
this as "customer inside area X's center-radius circle ⇒ eligible for every
restaurant in area X."** The correct check per candidate restaurant is
always: `haversine_km(restaurant.lat, restaurant.lng, delivery.lat,
delivery.lng) <= restaurant.delivery_radius_km` (reuses `lib/geo.php`'s
`haversine_km()`, same helper areas.php's test-coordinates tool already
uses) — the service-area match from item 2 is an *additional* filter on top
of this, not a replacement for it.

Also pending: Admin needs a way to set a **default / max delivery radius
per city** (e.g. a city-level setting under Service Areas so a restaurant
onboarding in a small town can't be silently defaulted to the same 5 km
that makes sense in a bigger city) — this is a distinct, separate config
from both radii above and does not exist yet. It would live as a new
per-city field/setting, NOT by repurposing `service_areas.radius_km`
(which must stay dedicated to area-resolution only, per point 1 above).

**Reference:** `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Area Management.

---

# 4. AREA-WISE COD / PAYMENT / ORDER RULES

**Status: 🟡 BUILT 2026-08-22, NOT build/device-verified**

**2026-08-22 session note:** Full v1 scope built (app owner confirmed:
core + max COD amount + daily COD limit + new-customer restriction —
delivery fee/min order/general payment restrictions per area are
separate, still-pending items, not folded into this).

- `backend/sql/35_migration_area_cod_rules.sql` — new `area_cod_rules`
  table, one row per `service_areas` node (city_village or area level).
  Platform-wide fallback defaults added to `app_settings`
  (`default_cod_enabled`, `default_cod_min_prepaid_orders`,
  `default_cod_max_order_amount`, `default_cod_max_orders_per_day`,
  `default_cod_new_customer_blocked`) for any area with no rule row, or
  any customer whose location doesn't resolve to an area at all.
- `backend/lib/cod_rules.php` — `get_effective_cod_rule()` (resolves
  lat/lng → nearest service area → its rule or the platform default,
  same eligible-set walk as `resolve_service_area()`'s other callers)
  and `evaluate_cod_eligibility()` (the actual yes/no + reason, given a
  resolved rule + customer + optional order amount). Single shared
  function so enforcement and the pre-check below can never drift apart.
- `backend/api/v1/orders/create.php` — enforces the rule server-side,
  two passes: before `price_cart()` (enabled/count-based checks, fails
  fast) and after (amount cap, needs `grand_total`). The Customer App
  never evaluates this itself — server decision only, per the item's
  explicit requirement.
- `backend/api/v1/customer/cod-eligibility.php` — new pre-check endpoint
  so checkout UI can grey out COD with a reason before the customer
  even tries, instead of only finding out from a 422 on submit. Calls
  the same shared functions — not a second implementation of the rule.
- `backend/admin/cod-rules.php` — new admin page (platform defaults
  card + per-area rule table), reachable from a new "COD Rules" nav
  item. Gated on `areas_view`/`areas_edit` (no dedicated `cod_rules_*`
  permission key exists in migration 29's seed; reused the closest
  existing one rather than adding a migration just for RBAC seeding).

**Not build/device-verified** — no PHP CLI in this sandbox, same
standing limitation as every other session. Needs: migration 35 run on
the live DB, then a live click-through — set platform defaults, add an
area rule, place a COD order that should be blocked by each rule type
in turn (disabled, under min-prepaid-orders, over max-amount, over
daily limit, new-customer-blocked), confirm `orders/create.php`'s 422
and `cod-eligibility.php`'s pre-check agree with each other and with
what the admin page shows.

**Genuinely still pending after this:** area-specific delivery fee,
area-specific minimum order, area-specific general service
availability, area-specific broader payment restrictions (this session
only covered COD specifically, not payment methods generally).

**Update 2026-08-22 (later session):** delivery fee and minimum order
are no longer pending — see new section 4a below. Service availability
(item 10, area-wise restaurant visibility) was already built earlier
the same day. Broader payment-method restrictions beyond COD remain
genuinely unbuilt.

---

# 4b. AREA-WISE PAYMENT RESTRICTIONS (GENERAL) — Phase B item 15

**Status: 🟡 BUILT 2026-08-22, NOT build/device-verified**

Coarse "is this payment method allowed in this area at all" gate —
deliberately separate from section 4's `area_cod_rules` (fine-grained
COD-specific eligibility: min prepaid orders, max amount, daily cap,
new-customer block). Section 4's rules only ever run for a customer
whose method has already cleared this gate. Composes as: payment
method → this gate first → if 'cod', then also section 4's finer
checks.

**What was built:**
- `backend/sql/37_migration_area_payment_restrictions.sql` — new
  `area_payment_restrictions` table, one row per `service_areas` node
  (city_village or area level), `upi_allowed`/`cod_allowed` flags. A
  DB-level `CHECK` constraint blocks a row with both off (an area with
  no way to ever place an order is a misconfiguration, not a valid
  state) — form-level validation in the admin page gives a friendlier
  message before that constraint would even fire. New `app_settings`
  keys: `default_upi_allowed`, `default_cod_allowed` (platform-wide
  fallback for any area with no row, or an unresolved customer
  location).
- `backend/lib/payment_restrictions.php` — `get_effective_payment_restrictions()`
  (same nearest-area resolution + eligible-set walk as
  `get_effective_cod_rule()`) and `is_payment_method_allowed_in_area()`
  (yes/no + reason for one specific `payment_method` value). Single
  shared pair so enforcement and the pre-check endpoint can't drift
  apart, same reasoning as `cod_rules.php`.
- `backend/api/v1/orders/create.php` — new check inserted BEFORE the
  existing COD-specific check (section 4): a method that fails this
  general gate never reaches `evaluate_cod_eligibility()` at all.
  Returns `payment_method_not_allowed` (422) with a `reason`.
- `backend/api/v1/customer/payment-methods.php` — new pre-check
  endpoint (`GET ?delivery_address_id=`), same "let the UI grey things
  out before submit" pattern as `cod-eligibility.php`. Returns
  `{upi_allowed, cod_allowed}` for the resolved area.
- `backend/admin/payment-restrictions.php` — new admin page (platform
  defaults card + add/edit/toggle/delete per-area rule table), new
  "Payment Restrictions" nav item in `_layout_head.php`. Same
  `areas_view`/`areas_edit` permission gate as `cod-rules.php`/
  `pricing-rules.php` (no dedicated permission key exists for this
  either — reusing the closest existing one, same reasoning those two
  pages already used).
- Customer App: `PaymentMethodsResult` model +
  `ApiService.getPaymentMethods()`. `CheckoutActivity.kt` —
  `loadPaymentMethods()` fires whenever the selected delivery address
  changes (initial load, address switch, new address saved);
  `applyPaymentMethodRestrictions()` disables (greys out, doesn't hide)
  whichever radio the resolved area doesn't allow, auto-hops the
  selection to the other method if the currently-checked one just
  became unavailable, and appends "— Not available for this address"
  to the disabled option's label. `placeOrder()` has a defensive
  client-side re-check against the last-loaded restriction (avoids an
  avoidable round-trip), and the 422 path now maps
  `payment_method_not_allowed` to the same user-facing string as a
  fallback if that pre-check was stale/skipped. New string resource
  `payment_method_unavailable_here`.

**Deliberately NOT done:** wiring section 4's COD-specific
`cod-eligibility.php` pre-check into the app — it still isn't consumed
anywhere in `CheckoutActivity.kt`, same standing gap noted in section
4's own status. This session only wired the NEW general-gate endpoint,
since that's what item 15 asked for; the COD sub-rule UI wiring remains
a separate, still-open task if wanted later (the COD radio, once
enabled by this general gate, still has no UI indication of section 4's
finer per-customer eligibility — a customer under `min_prepaid_orders`
would currently only find out via the plain `orders/create.php` 422
with no special message for that code in `CheckoutActivity.kt` yet).

**Not build/device-verified** — no PHP CLI, live DB, or Android build
environment in this sandbox, same standing limitation as every other
session. Needs, in order: (1) migration 37 run on the live DB, (2)
Customer App rebuild, (3) set platform defaults + one area rule from
the new admin page (try saving both methods off, confirm the friendly
rejection message), (4) in the Customer App, pick a delivery address
resolving into a COD-blocked area and confirm the COD radio greys out
with the "Not available" label and auto-selects UPI, (5) attempt to
force-place a COD order there anyway (e.g. stale app state) and confirm
`orders/create.php` still rejects it with `payment_method_not_allowed`,
(6) confirm a UPI-blocked area behaves the same in reverse, (7) confirm
an address with no lat/lng, or a location outside every service area,
falls back to the platform defaults rather than blocking everything.

---

# 4a. AREA-WISE MINIMUM ORDER FLOOR + DISTANCE-BASED DELIVERY FEE

**Status: 🟡 BUILT 2026-08-22, NOT build/device-verified**

Phase B items 13/14. App owner's explicit v1 scope, confirmed this
session:

- **Minimum order** — the restaurant sets its OWN minimum order amount
  (Restaurant App → Edit Profile, new field). Admin can set a per-area
  FLOOR that restaurant's value can never go below — "floor, restaurant
  can go higher", explicitly NOT "admin's number always wins" (that
  would make the restaurant's own field pointless). No area floor
  configured → platform-wide default is the floor.
- **Delivery fee** — real distance (haversine, restaurant ↔ delivery
  address) × an admin-set ₹/km rate + a flat base fee, area-wise
  overridable, platform default otherwise. Rounded UP to the nearest
  ₹5, always — app owner's explicit rule: *"mera paisa minus nahi hona
  chahiye"* (16→20, 17→20, 18→20, 19→20, 20→20 — confirmed exact
  mapping in-session, ceiling not nearest-neighbor rounding).

**What was built:**
- `backend/sql/36_migration_area_pricing_rules.sql` — new
  `area_pricing_rules` table (one row per `service_areas` node,
  min_order_amount / delivery_rate_per_km / delivery_base_fee, each
  independently nullable = "use platform default"). New `app_settings`
  keys: `default_min_order_amount`, `default_delivery_rate_per_km`,
  `default_delivery_base_fee`.
- `backend/lib/delivery_pricing.php` — new shared lib:
  `ceil_to_nearest_5()` (the rounding rule above),
  `get_min_order_floor_for_area_id()` (walks a restaurant's own
  `area_id` up its parent chain, same pattern as
  `get_effective_cod_rule()`), `calculate_delivery_fee()` (resolves the
  rate/base from the DELIVERY ADDRESS's lat/lng — fee is about "cost to
  deliver into this area", not the restaurant's own area — falls back
  to the pre-existing flat `delivery_charge_flat` setting whenever
  either endpoint's lat/lng is missing, so nothing regresses for a
  caller that can't supply them).
- `backend/lib/orders.php` — `price_cart()` now takes optional
  `$deliveryLat`/`$deliveryLng` and uses `calculate_delivery_fee()`
  instead of always reading the flat setting; exposes
  `delivery_distance_km` alongside `delivery_charge` for display.
- `backend/api/v1/orders/create.php` — passes the order's resolved
  `addressLat`/`addressLng` through (already had them for other checks).
- `backend/api/v1/cart/validate.php` — now accepts an optional
  `delivery_address_id`, resolves that address's lat/lng (ownership
  checked), passes through — so the checkout preview's delivery charge
  matches what `orders/create.php` will actually charge instead of
  jumping at place-order time. Omitting it still works exactly as
  before (flat estimate).
- `backend/api/v1/restaurant/profile-update.php` — new
  `min_order_amount` field, rejected with `min_order_below_area_floor`
  (+ the actual floor value in the error's `data.area_floor`) if it's
  below the restaurant's resolved area floor. Never trusts the app —
  floor is recomputed server-side from `restaurants.area_id` every
  save.
- `backend/admin/pricing-rules.php` — new admin page (platform defaults
  card + add/edit/toggle/delete per-area rule table), new "Pricing
  Rules" nav item. Same `areas_view`/`areas_edit` permission gate as
  `cod-rules.php` (no dedicated permission key exists for this either).
- Restaurant App: `Models.kt` (`minOrderAmount` on both
  `RestaurantProfileDetail` and `ProfileUpdateBody`),
  `activity_edit_profile.xml` (new field, right after cuisine tags),
  `EditProfileActivity.kt` (populate on load, blank if unset rather
  than showing a misleading "0"; include in save only if the owner
  typed something; on a `min_order_below_area_floor` error, parses
  `data.area_floor` out of the error body and shows the actual number
  instead of a generic failure toast).

**Deliberately NOT done:** a delivery-fee preview/breakdown UI on
either app (Customer checkout showing "Delivery fee (2.3 km)" or
Restaurant App showing its area's current rate) — `delivery_distance_km`
is returned by the API for this but no screen consumes it yet. Same for
an admin-side "which restaurants are currently below today's area
floor" report, in case an admin lowers the platform default after
restaurants already saved higher values (not possible going forward
since floor is enforced on every save, but a historical edge case if
`min_order_amount` was set before this session).

**Not build/device-verified** — no PHP CLI, live DB, or Android build
environment in this sandbox, same standing limitation as every other
session. Needs, in order: (1) migration 36 run on the live DB, (2)
Restaurant App rebuild, (3) set platform defaults + one area rule from
the new admin page, (4) in the Restaurant App, try saving a
min_order_amount below that area's floor and confirm the exact floor
value shows in the error toast, then save one above it and confirm it
persists, (5) place (or `cart/validate.php` preview) an order between a
restaurant and delivery address with known real coordinates and hand-
verify the delivery charge equals `ceil_to_nearest_5(base + distance ×
rate)` for whichever rule (area or platform default) should apply.

---

This is an explicit product requirement and should NOT be hardcoded in the
Customer App.

Admin must be able to configure rules per service area.

### Example: Osian

Admin should be able to set:

```text
Area: Osian

COD: Enabled
Minimum prepaid orders before COD: 5
```

Meaning:

- A customer in Osian may have COD available only after the configured rule is satisfied.
- The exact business rule should be configurable from Admin.
- The Customer App only receives the server decision; it must not contain a
  hardcoded `if Osian => 5 orders` rule.

The system should support configurable conditions such as:

- COD enabled/disabled
- Minimum completed prepaid/online orders
- Minimum order amount
- Maximum COD order amount
- Maximum COD frequency / daily limit
- New-customer COD restriction
- Area-specific delivery fee
- Area-specific minimum order
- Area-specific service availability
- Area-specific payment restrictions

**Important:** exact final business rules should be stored in Admin-controlled
configuration, not Android constants.

---

# 5. AREA-WISE BANNERS / PROMOTIONS

**Status: 🟡 BUILT, NOT device/build-verified (2026-08-22 session re-check)**
> This status line was stale — it still read 🔴 PENDING even though
> section 17's own log shows the work landing across two 2026-08-22
> passes. Corrected after re-reading actual source, per section 34's
> "don't trust an old status line" rule: `backend/admin/banners.php`
> has a real area picker (`<select name="area_id">`, empty = all
> areas), `banners.area_id` (migration 33) has an FK into
> `service_areas`, and `backend/api/v1/home/promo-banners.php` resolves
> the customer's `lat`/`lng` via `resolve_service_area()` and filters
> `WHERE area_id IS NULL OR area_id IN (...)` before merging into the
> carousel. `ApiService.getPromoBanners(lat, lng)` in the Customer App
> already passes coordinates through (`ApiService.kt`), so this is
> wired end-to-end, not just backend-only. See section 17 for the full
> build log — that is now the canonical status for this feature;
> treat this section as the product-spec description, not the source
> of truth for status.
>
> **Still not build/device-verified** (no PHP CLI, live DB, or Android
> build environment in this sandbox): needs migration 33 run live, one
> banner saved scoped to a specific area vs one left platform-wide, and
> a device/emulator check that a customer resolved into that area sees
> the scoped banner while a customer elsewhere doesn't.

Admin must be able to target banners to specific service areas.

Example:

```text
Banner: Osian Independence Day Offer
Target Area: Osian
Active: Yes
```

Customer in Osian → sees it.
Customer outside Osian → does not receive it.

Platform-wide banners should use:

```text
area_id = NULL
```

Reference:
`docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Banner Manager.

---

# 6. NO RESTAURANT AVAILABLE STATE — IMPORTANT CUSTOMER UX

**Status: 🟡 BUILT, NOT device/build-verified (2026-08-22 session re-check)**
> Also stale at 🔴 PENDING. Source confirms this is built:
> `activity_home.xml`'s `serviceAreaUnavailable` block fully replaces
> `swipeRefresh` (banners, categories, filters, restaurant list all
> disappear together, not layered) with the icon/title/message + two
> buttons (`btnServiceAreaChangeLocation` → `openLocationPicker()`,
> `btnServiceAreaRetry` → `loadRestaurants()`), both wired in
> `HomeActivity.kt`. `HomeActivity.loadRestaurants()` flips it on only
> for a genuinely unfiltered empty result (`isUnfilteredDefaultView`),
> not for a filtered/searched/veg-only empty result, matching this
> section's "no restaurant in range" framing rather than a generic
> empty state. `backend/api/v1/restaurants/list.php` also returns
> `out_of_range_count` to support this distinction server-side.
>
> **Still not build/device-verified**: needs an Android build and a
> device/emulator test from an address with zero restaurants in range —
> confirm only the dedicated state renders (no banners/categories/list
> underneath), Change Location opens the picker, and Retry re-queries.

This needs a dedicated, deliberate Customer Home state.

### Rule

If the resolved customer location has **no eligible restaurant within the
configured service/delivery radius** (example: no restaurant within 5 km), do
NOT show an empty/broken normal Home feed.

Instead show ONLY:

```text
[ No Restaurant Available illustration / screenshot ]

No restaurants available in your area

We currently don't have restaurants delivering to this location.

[ Change Location ]
```

### Must NOT show in this state

- Food categories
- Promotional banners
- Restaurant lists
- Popular dishes based on unavailable restaurants
- Fake/empty recommendation sections

The screen should clearly communicate the reason and give the user one primary
recovery action:

> **Change Location**

The backend should determine whether the feed is serviceable; the client should
render the correct state.

---

# 7. LOCATION OFF / LOCATION NOT AVAILABLE — ZOMATO-STYLE FALLBACK

**Status: 🟡 Case B built 2026-08-22, NOT build/device-verified**

Location behavior must be designed as a proper state machine.

## Case A — Location permission ON + GPS available

```text
GPS
 ↓
Resolve location
 ↓
Resolve service area
 ↓
Load restaurants/feed
```

**Status: already covered before this session** — the explicit "Use
current location" row (Location Picker / AddressEditorBottomSheet) plus
the Bug 6.1 GPS-off banner (re-checked every `onResume`) already handle
this path when the user has a live-location active address. This
session did NOT add a silent auto-GPS-grab on every Home open (i.e.
Home does not override an already-resolved saved/default address with
a fresh live fix just because permission happens to be granted) — that
would fight the "use the saved/default address" behaviour Case B
already relies on and wasn't part of what this item asked for.

## Case B — Location permission OFF

Do NOT keep asking for GPS indefinitely.

Check saved addresses first.

### If saved address exists

Use the user's selected/default saved address as the active delivery location.

```text
Location OFF
   ↓
Saved address exists?
   ↓ YES
Use saved address
   ↓
Resolve service area
   ↓
Load feed
```

**Status: already existed** (`HomeActivity.resolveActiveAddressThenLoad()`
already picked the server's `is_default` address, or the first one, when
no cached active address existed).

### If NO saved address exists

Open the **Add Address / Location Picker flow**, using a Zomato-style UX.

```text
Location OFF
   ↓
No saved address
   ↓
Open Add Address / Location Picker
   ↓
User selects location / drops pin
   ↓
Address details
   ↓
Save address
   ↓
Use it as active location
```

**2026-08-22 — this branch is what was actually missing, and is what
got built this session.** Before this change, zero saved addresses
meant `resolveActiveAddressThenLoad()` silently fell back to an
unfiltered feed forever, with no prompt at all — the exact "trapped on
a blank Home screen" outcome this section explicitly warns against.

**What changed (`customer/app/src/main/java/com/anydrop/food/ui/home/HomeActivity.kt`):**
- `resolveActiveAddressThenLoad()` now auto-launches the existing
  `LocationPickerActivity` (same destination "Change Location"/the
  GPS-off banner already use — no second flow created, per section 8's
  "do not create multiple incompatible address/location flows" rule)
  the moment it confirms zero saved addresses (not on a network error
  fetching them — that falls back to the unfiltered feed exactly as
  before, since a transient fetch failure isn't the same thing as "this
  account genuinely has no address").
- Guarded by a new `hasAutoPromptedForMissingLocation` instance flag so
  a user who backs out of the picker without picking anything isn't
  immediately re-prompted by the very re-resolve their cancel triggers
  (the existing `locationPickerLauncher` callback always calls
  `resolveActiveAddressThenLoad(forceRefresh = true)`, which would
  otherwise see "still zero saved addresses" and loop forever). Once
  they dismiss it, Home falls back to the unfiltered feed for the rest
  of that Home instance — the flag resets on a fresh Activity (e.g.
  relaunching the app), so it isn't suppressed forever either.
- No new Activity, no new layout, no backend changes — this was purely
  wiring an existing, already-built flow (item 8's "core flow exists")
  into the one case that used to silently do nothing.

The user should not be trapped on a blank Home screen merely because location
permission is disabled.

**Not build/device-verified** — no Android build environment in this
sandbox, same standing limitation as every session touching the apps.
Needs: fresh install (or clear app data) with location permission
denied/GPS off and zero saved addresses → confirm the picker
auto-opens on Home's first load; back out without picking → confirm
Home falls back to the unfiltered feed and does NOT re-prompt on
subsequent resumes within that same app open; add an address via the
picker → confirm Home picks it up as the active address and the feed
filters by it; force-close and reopen the app → confirm the prompt can
fire again if still no address (not permanently suppressed).

**Reference:** `docs/features.md` — Feature 7, Zomato-style location picker + map pin-drop address flow.

---

# 8. ACTIVE ADDRESS + LOCATION PICKER

**Status: 🟡 CORE FLOW EXISTS / EDGE-CASE HARDENING REQUIRED**

The final UX should support:

- Current location
- Saved addresses
- Default/selected address
- Change location
- Add new address
- Map pin-drop
- Reverse geocoded address
- House/flat/floor details
- Receiver name/phone
- Address type
- Distance from current location
- Nearby location suggestions where available

The Home location bar should open the same central location-selection flow.

Do not create multiple incompatible address/location flows.

**Reference:** `docs/features.md` — Feature 7; `docs/12_Handover_H6_Map_PinDrop_Photo.md`.

---

# 9. RESTAURANT OFFERS ENGINE

**Status: 🔴 GENUINELY PENDING**

Current coupons are NOT the same thing as the complete Restaurant Offers Engine.

The pending feature is a restaurant-created promotion system where restaurants
can create structured offers from the Restaurant App, while the backend pricing
engine validates and calculates the final price.

### Required offer types include:

- Quantity deal
- Buy X for ₹Y
- Buy X Get Y
- Percentage discount
- Flat discount
- Free delivery
- Combo/bundle offers
- Happy-hour/time-window offers
- Item-specific offers
- Category-specific offers
- Start/end validity
- Daily limits
- Total usage limits
- Minimum order
- Maximum discount
- Offer stacking/exclusivity rules

Example:

```text
3 Samosa @ ₹50
Buy 2 Burgers for ₹199
Buy 2 Get 1 Free
20% OFF up to ₹100
FREE DELIVERY above ₹299
4 PM – 6 PM Happy Hour
```

The pricing engine must remain server-authoritative.

Do not calculate different totals independently in Customer App, Restaurant App
and Admin Panel.

**See also recall.md item 13's 2026-08-21 clarification:** commission must
support a per-food-category override (not one flat restaurant-level %) —
whatever pricing engine gets built here needs to compute commission per
line item, not per order, once that lands.

**Deep reference:** `docs/20_Offers_Pricing_UI_Polish_Notes.md` — Section 1 `Restaurant Offers System` and Section 2 `Free Delivery Offers`.

---

# 10. DELIVERY RESPONSIBILITY / SELF DELIVERY — REMOVED

**Status: ❌ DROPPED (2026-08-30)** — decided not to build. All
delivery stays Anydrop-only (platform-assigned riders), no restaurant
self-delivery mode. Do not re-add unless explicitly requested again.

---

# 11. RESTAURANT REVIEW REPLY + REPORT

**Status: 🟡 PENDING**

Customer review submission already exists.

Remaining:

- Restaurant can view reviews
- Restaurant can reply
- Customer can see restaurant reply
- Restaurant/admin can report suspicious/fake review
- Admin gets reported-review queue

The schema already reserves `reviews.restaurant_reply` and `reviews.is_reported`.

**Deep reference:** `docs/18_Restaurant_App_Full_Scope_And_Rating_System.md` — Tier 3 / Reviews.

---

# 12. RESTAURANT TEMPORARY CLOSURE / HOLIDAY

**Status: 🟡 BUILT 2026-08-28 (doc 60/61/62), NOT build/device-verified**

Existing Open/Close is not enough for:

```text
Closed today
Closed until tomorrow 10 AM
Holiday: 15 Aug
Closed for 3 days
Recurring weekly closure
```

All of the above are now built — `restaurant_closures` table
(date_range/weekly_recurring), `resume_at`/`temp_closed_until` on the
existing on-demand switch, 4 restaurant-facing endpoints, all three
customer-facing surfaces wired consistently, and a full
`ClosureScheduleActivity` on the Android side (see `PENDING.md` §6 for
the itemized checklist). Still open: `php -l` + a real Gradle
build/device pass, same standing container gap as everything else in
this project.

**Deep reference:** `docs/18_Restaurant_App_Full_Scope_And_Rating_System.md` — Tier 1 / Restaurant Management. `docs/60_...md`/`docs/61_...md`/`docs/62_...md`.

---

# 13. RESTAURANT FINANCE / SETTLEMENT

**Status: 🟡 BUILT 2026-08-22 (Phase C items 20-23), NOT build/device-verified**
> Corrected from 🔴 MAJOR PENDING per section 34's rule — re-check
> actual source before trusting an old status line. Migration 38 +
> `lib/commission.php` + `lib/ledger.php` +
> `backend/admin/{commission-rules,settlements,platform-ledger}.php`
> now cover everything below EXCEPT the two items marked "not wired"
> at the end of this list. See each file's own kdoc for exact scope.

Financial module now covers:

- Commission calculation — ✅ category+area rules (`commission_rules`
  table) with restaurant-flat/platform-default fallback, resolved
  per-order-line by `get_effective_commission_rate()`, per this
  section's own commission-clarification note below (now resolved).
- Current due — ✅ `restaurants.current_due`, signed (see doc 19 §6's
  correction: positive = restaurant owes admin, negative = admin owes
  restaurant), updated by `lib/ledger.php::write_due_ledger_entry()`.
- Append-only restaurant due ledger — ✅ `restaurant_due_ledger`
  (already existed in `01_schema.sql`, nothing wrote to it before this
  session) — now written to via `write_due_ledger_entry()`.
- Payment received ledger entries / settlement history — ✅
  `restaurant_payments` extended (direction, UTR, screenshot, remarks,
  payment_date, settled_by_admin_id) + `admin/settlements.php`'s
  "Settlement History" table.
- Bank details — ✅ `restaurant_bank_details` + admin-editable section
  on `admin/settlements.php`'s detail view (restaurant self-submission
  from the Restaurant App itself was NOT built — admin enters/edits on
  the restaurant's behalf for now).
- UTR/reference, settlement screenshot/receipt — ✅ columns exist and
  the Pay Now form captures UTR/remarks/date; screenshot upload itself
  isn't wired to actual file storage yet (`screenshot_url` column
  exists, form doesn't yet have a file input — small follow-up).
- Admin payment verification — ✅ every Pay Now write goes through
  `record_settlement()`, `status='verified'` since admin enters it
  directly (matches doc 19 §6 — no separate restaurant-self-report →
  admin-approve flow exists, by design, same as the doc specs it).
- Today/weekly/monthly earnings, GST/commission analytics breakdown —
  ✅ built — `admin/settlements.php`'s per-restaurant Payout Analytics
  card computes Total Orders/Cash Collected (COD)/Online Collected
  (UPI)/Commission/GST (on commission, `app_settings.gst_percent`)/Net
  Payable/Already Paid/Pending for a Today · This Week (-6d) · This
  Month (-29d) toggle, same rolling-window convention as
  `analytics.php`. See doc 47 handover. Not yet device-verified (no
  PHP CLI/live DB in this sandbox).
- Financial audit trail — ✅ every write in this session's new files
  goes through the existing `write_audit_log()`.
- Platform-wide cash ledger ("total kitna aaya, kaha kaha gaya") — ✅
  `platform_ledger` table + `admin/platform-ledger.php` (doc 19 §6b's
  Total In/Out/Net/Revenue + reconciliation check + full entry list).

**NOT WIRED (two items, both genuinely blocked on other unbuilt
pieces, not on anything in this section):**
1. `lib/ledger.php::record_cod_order_ledger_entry()` — ready, but not
   called anywhere. The codebase has no order status transition past
   `'ready'` yet (rider assignment/delivery is Phase G, recall.md
   items 43-48, not built) — writing a `commission_cod` entry at
   ORDER CREATION instead would be wrong (a placed COD order can still
   be rejected/cancelled before any cash changes hands).
2. `lib/ledger.php::record_paid_order_ledger_entries()` — 🟢 now wired,
   2026-08-23. Called from `PaymentService::promoteOrderIfNeeded()`
   (`lib/payment/PaymentService.php`) the moment an admin approves a
   UPI payment on `admin/payment-pending.php` (or a customer's next
   10-second poll observes an already-approved transaction) — see
   `docs/23_Native_UPI_Payment_Gateway_Architecture_2026-08-23.md`.
   Not device-verified yet (no PHP CLI/live DB in this sandbox).

Until those two land, every restaurant's ledger will show nothing
except manually-recorded Pay Now settlements — that part IS fully
live today, independent of both gaps above.

Do not implement this as a single mutable `due` number. ✅ Followed —
`current_due` is a cache kept in sync by ledger writes, never written
to directly by anything except `write_due_ledger_entry()`.

The existing architecture already points toward:

```text
restaurant_due_ledger        ✅ now written to (this session)
restaurant_payments          ✅ now written to (this session)
restaurant_bank_details      ✅ created + admin UI (this session)
platform_ledger              ✅ created + admin UI (this session)
```

## ⚠️ IMPORTANT CLARIFICATION (app owner, 2026-08-21) — commission is NOT one flat number

**RESOLVED 2026-08-22.** Owner's follow-up decision (2026-08-22): make
it **category-specific AND area-specific**, filter-style — a flat
default that admin can override for a specific category, a specific
area, or both together, "jese big apps karte hain". Built exactly as
`commission_rules` (migration 38): optional `food_category_id` +
optional `area_id` (at least one required), most-specific-wins
priority (category+area → category-only → area-only → restaurant's
existing flat `commission_percent` → platform default). Managed at
`admin/commission-rules.php`. `order_items.commission_percent` /
`commission_amount` now exist and are populated per-line by
`price_cart()` — the exact two gaps this note originally flagged.

One judgement call made without an explicit owner spec: a menu item
can carry more than one `food_categories` tag (many-to-many via
`menu_item_categories`) — when two matching rules tie at the same
specificity, `get_effective_commission_rate()` picks the **higher**
rate. Flag to the owner if a different tie-break (lowest, or requiring
single-category-per-item) is actually wanted.

**Deep references:**
- `docs/18_Restaurant_App_Full_Scope_And_Rating_System.md` — Tier 2 / Payments & Settlement
- `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Payout / Settlement System, §6b Platform Ledger
- `docs/01_Database_Schema.md` — Financial / Ledger Tables
- `backend/sql/38_migration_commission_rules_and_settlement.sql`,
  `backend/lib/commission.php`, `backend/lib/ledger.php` — this
  session's build

---

# 14. ADMIN ORDER CONTROL

**Status: 🟡 PENDING**

Admin should be able to:

- Search orders
- Filter by area
- Filter by restaurant
- Filter by customer
- Filter by payment method/status
- View complete order timeline
- View order status history
- Manually update order status where permitted
- Record admin actor in audit history

Reference:
`docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Order Control.

---

# 15. ADMIN RESTAURANT / CUSTOMER / RIDER MANAGEMENT

**Status: ✅ DONE 2026-08-21 (Restaurant + Customer halves) — verified live-tested by app owner, see done.md**

`backend/admin/restaurants.php` (search/filter/full status lifecycle/
area assignment/commission override/soft delete) and
`backend/admin/customers.php` (search/filter/view profile+addresses+
orders/suspend/soft delete) now exist. Needs a live click-through
before this can move to ✅ DONE — see done.md's 2026-08-21 entry for the
exact test checklist.

Still genuinely pending: everything Rider-side below (deferred to
Phase G per item 24), CSV export, wallet adjustment (blocked on item 18
not existing yet), and bulk actions.

Admin must eventually support:

### Restaurants

- Search/filter
- Approve
- Reject
- Suspend
- Reactivate
- View profile
- View documents
- View orders
- View ratings
- View commission/due
- Set/override allowed operational options
- Area assignment

### Customers

- Search
- View profile
- View orders
- View addresses
- Suspend/ban
- Soft delete
- Wallet adjustment once wallet exists

### Riders

- Approve/reject
- Suspend
- View documents
- View orders
- View live status
- View earnings
- Assign/unassign when rider system exists

**Deep reference:** `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Super Admin module sections.

---

# 16. ADMIN CATEGORY MANAGEMENT

**Status: ✅ DONE 2026-08-21 — verified live-tested by app owner, see done.md**

`backend/sql/32_migration_restaurant_categories.sql` + `backend/admin/
categories.php` now exist. Two tabs, kept deliberately separate per the
distinction this section already drew:

- **Restaurant Types** tab — new `restaurant_categories` table (Cafe/
  Bakery/Sweet Shop/Pharmacy/Grocery/Restaurant, seeded) + new additive
  `restaurants.restaurant_category_id` FK. Nothing yet actually sets
  this on existing restaurants or surfaces it in `restaurants.php`'s
  own list/filter UI — that's a small follow-up, not done here.
- **Food Categories** tab — CRUD on top of the *existing* `food_categories`
  table (migration 05), which until now was DB-seeded only with no admin
  UI. Schema itself unchanged.

Both: add/edit/deactivate/hard-delete (delete only when nothing
references the row — menu items for Food Categories, restaurants for
Restaurant Types — otherwise blocked with a count, same pattern as
areas.php's delete guard). No new RBAC migration needed — `categories_view`/
`categories_edit`/`categories_delete` were already seeded in migration 29,
just unused until now.

Needs migration 32 run on the live DB and a live click-through (both
tabs: add/edit/deactivate/delete-blocked/delete-empty) before this can
move to ✅ DONE.

Important distinction:

### `restaurant_categories`
Business type:

```text
Cafe
Bakery
Sweet Shop
Pharmacy
Grocery
Restaurant
```

### `food_categories`
Customer Home / food type:

```text
Pizza
Burger
Biryani
Rolls
Samosa
```

`food_categories` are **admin-managed only**.
Restaurants may select existing tags for their menu items but must NOT create
new Home categories.

Admin needs:

- Add category
- Edit category
- Deactivate category
- Icon/image management
- Ordering/priority if needed

**Deep reference:** `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Category Management.

---

# 17. ADMIN BANNER MANAGER

**Status: ✅ DONE 2026-08-21 — verified live-tested by app owner, see done.md**

`backend/sql/33_migration_banners.sql` (new `banners` table, exact
schema from doc 19 §5) + `backend/admin/banners.php` now exist:

- Add/edit banner with image upload (5 MB cap, jpg/png/webp, same
  validation as `backend/api/v1/restaurant/banner-upload.php`)
- Banner type (Home/Offer/Festival/Popup), deep link, priority
- Start/end date (validated start ≤ end)
- **Area targeting** — empty = platform-wide, or scoped to one
  City/Village or Area node (same "both levels assignable" reasoning as
  `restaurants.php`'s area-assign dropdown)
- Deactivate, and hard delete (also best-effort removes the image file
  from disk)

**Explicitly NOT this session's scope:** the actual customer-facing
banner-fetch endpoint that would filter `WHERE area_id IS NULL OR
area_id = :customer_area_id` — this page only manages the `banners`
table. Wiring that into the customer app depends on item 3 (address →
area resolution), which is also still pending. Until that exists,
banners created here aren't actually served to any app yet — this is
admin-side management only.

**2026-08-22 — customer-facing wiring done**, WITHOUT waiting on full
item 3 (which is still pending as a proper `customer_addresses.area_id`
column + resolution job). Instead, `home/promo-banners.php` now resolves
area on the fly per-request from whatever `lat`/`lng` the Customer App's
currently-active address already carries (`ActiveAddressManager`),
using the same `resolve_service_area()` nearest-within-radius rule
areas.php's "Test coordinates" tool uses (now pulled into
`lib/geo.php` as a shared helper) — no schema change needed for this
piece. `banners` rows (`area_id IS NULL` or matching the resolved node
or its immediate parent) are merged into the existing promo carousel
response alongside the legacy `promo_banners` rows; the Customer App's
`PromoBannerAdapter`/ViewPager2 carousel needed no changes since both
sources are mapped onto the same existing `PromoBanner` shape.
`banners.deep_link` (previously undefined free text) now has an actual
convention — `restaurant:<id>`, `category:<slug>`, or a full `https://`
URL — documented on the field in `banners.php` and implemented in
`deep_link_to_target()` inside `promo-banners.php`. Coupon deep-links
are NOT supported by this convention yet (flagged in the field's own
hint text) — the carousel's target_type contract only has
none/restaurant/category/url, adding a coupon type would need Kotlin-
side changes too, out of scope for this pass.

**2026-08-22 (later) — `customer_addresses.area_id` now actually
populated:** `backend/api/v1/customer/addresses.php` resolves and
stores `area_id` (nearest `resolve_service_area()` match, or NULL if
unresolved) on every address add/edit, using the address's own
lat/lng — no schema change needed since the column has existed since
migration 30. `backend/scripts/backfill-address-areas.php` (new,
`--force` flag re-resolves everything, default only fills existing
NULLs) backfills addresses saved before this change. `admin/
customers.php`'s address list now shows each saved address's resolved
area breadcrumb (or "area: unresolved"). **This is deliberately
additive, not a replacement** for the per-request on-the-fly resolves
in `list.php`/`promo-banners.php`/`cod_rules.php` — those resolve
whatever the customer's currently-ACTIVE location is (which may be
live GPS, not a saved address), so they keep working exactly as
before. The persisted column exists for admin/support/analytics
lookups against a specific saved address, not as the new source of
truth for live serviceability checks.

**Not yet run/verified:** the backfill script (no PHP CLI or live DB in
this sandbox, same standing limitation as every other session) — needs
running once on the live DB, then a spot-check of a few addresses with
known real-world locations against the breadcrumb `customers.php` now
shows for them. Also needs one live add/edit-address test to confirm
`area_id` gets set (and correctly NULL for a location with no
service_areas coverage yet).

Needs migration 33 run on the live DB and a live click-through (add
with image, edit, replace image, area-scoped vs platform-wide,
deactivate, delete) before this can move to ✅ DONE.

**2026-08-21 (same day), app owner request — crop preview added:** the
Add/Edit form now shows a draggable 3:1 crop-preview frame right under
the file picker as soon as an image is chosen — whatever's inside the
frame is what actually gets saved/shown, whatever's outside is cropped
away (dragging repositions which part that is). 3:1 was chosen to match
the customer app's existing home promo-banner slot
(`activity_home.xml`'s `promoBannerImage`, 120dp tall inside a
match_parent-wide container) since that's the closest real reference
point for what a platform banner will eventually render into — **not
confirmed against an exact design spec**, flag if the app owner has a
different target ratio in mind.

Implementation: pure client-side JS computes the crop rectangle (in the
original image's own pixel coordinates) as the admin drags; on submit,
`save_banner_image()` in banners.php uses GD (`imagecreatetruecolor` +
`imagecopyresampled`) to actually crop server-side before saving —
never trusts the browser's numbers blind, clamps them against the
real uploaded file's actual dimensions first. Falls back to saving the
untouched original if GD isn't available on the server, a specific
format has no GD decode function there (WebP GD support isn't
universal), or no crop rect was sent at all (e.g. editing without
replacing the image) — a banner without a perfect crop beats a failed
upload.

---

# 18. CUSTOMER WALLET

**Status: 🟡 BACKEND + ADMIN BUILT 2026-08-23, NOT device/build-
verified. Checkout/wallet-payment integration deliberately NOT
built — see below.** Migration 43b (`customer_wallets` +
`wallet_transactions` append-only ledger — same pattern as
`restaurant_due_ledger`/`refunds`, `balance_after` snapshotted per row
so the balance is always reconstructable, not just trusted), RBAC keys
(`wallets_view`/`wallets_manage`), `orders.payment_method` widened to
accept `'wallet'`, `notifications.type` widened to accept `'wallet'`.
`backend/lib/wallet.php` — single write-path (`credit_wallet()`,
`debit_wallet()`, both row-locking via `SELECT ... FOR UPDATE` so two
concurrent balance changes on the same wallet serialize instead of
racing off a stale read, same race class as bugs.md #1.3's coupon fix)
+ `get_wallet_balance()`/`list_wallet_transactions()` reads +
`debit_wallet_for_order()` — that last one is written but has **no
caller yet**, see below. `backend/api/v1/customer/wallet.php` — read-
only `GET` (balance + last 50 transactions), no customer-initiated
top-up in v1 (nothing in this section's own feature list asks for
one). `backend/admin/customers.php` — each customer's existing detail
modal now shows their wallet balance + last 5 transactions, and (gated
on `wallets_manage`) a credit/debit adjustment form (the "Admin
adjustment" feature) — reused that file's existing modal-per-row UI
rather than building a separate wallet-lookup screen from scratch,
since it already anticipated this ("nothing to adjust until that
table exists" — now it does).

**v1 scope decision, made explicit since doc 19 §12 flagged it as an
open, unresolved question:** wallet-as-full-payment-method only, no
split/hybrid payment — mirrors the same "doesn't model partial
payments" constraint this codebase already applies twice (doc 23 §A5
for UPI, migration 42b for refunds). A wallet order would need to be
covered entirely by wallet balance or not placed at all.

**Deliberately NOT built this session — checkout integration:**
`debit_wallet_for_order()` exists in `lib/wallet.php` but nothing
calls it. To actually let a customer pay with wallet at checkout, a
follow-up session needs: `orders/create.php` accepting `'wallet'` as
`$paymentMethod` and calling `debit_wallet_for_order()` inside the
same insert transaction (refusing the order on insufficient balance,
same shape as the existing COD-eligibility check); `PaymentMethodsResult`
gaining a `walletAllowed`/balance-check field so `CheckoutActivity`
can show/hide a wallet radio option; and a customer-app Wallet
balance/history screen (Profile → menu row, same data-driven list
`ProfileActivity.kt` already uses) that also doesn't exist yet — no
Android/Kotlin was touched this session, backend + admin only, same
"build in parallel, flag the UI gap" framing as item 25's first
session. **Also not built:** `lib/refunds.php`'s reserved
`method='wallet'` path (refund straight to wallet instead of manual
bank transfer) — `credit_wallet()` now exists and is what that hookup
would call, but `complete_refund()` still only handles
`manual_upi_bank_transfer`; wiring that is a small, well-scoped
follow-up once wallet is otherwise verified. **Cashback**: the
`wallet_cashback_expiry_days` setting is stored (migration 43b) but
nothing computes or grants cashback yet, and nothing expires a credit
— no cashback-granting trigger point or expiry job exists anywhere in
this codebase to hook into.

**Not device/build-verified** — same standing sandbox limitation (no
PHP CLI/live MySQL here). See the NEXT SESSION PROMPT at the bottom of
this file for the verification checklist.

**Deep reference:** `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Wallet; `docs/21_Production_Feature_Gap_Plan.md` — Customer Wallet.

---

# 19. REFUND SYSTEM

**Status: 🟡 BUILT 2026-08-23, NOT device/build-verified.** Migration
42 (`refunds` table + `refunds_view`/`refunds_manage` RBAC keys),
`backend/lib/refunds.php` (single write-path: `create_refund_request()`,
`approve_refund()`, `mark_refund_processing()`, `complete_refund()`,
`reject_refund()`), `backend/admin/refunds.php` (the review queue,
same "admin does the manual transfer, this system tracks it" model as
`admin/payment-pending.php` — there is no gateway refund API;
`UpipeProvider::refund()` already documents that). Wired into the two
real trigger points that previously left a UPI-paid order's money
unaccounted for on cancellation: `orders/cancel.php` and
`restaurant/orders-reject.php` now auto-create a `requested` refund
whenever `payment_status === 'paid'` at cancel/reject time.
`format_order()` (`lib/orders.php`) now returns a `refund` object
(amount/reason/status/method/reference/expected date/timeline) inline
on every order so the customer app doesn't need a separate endpoint.
**v1 scope decision, made explicit since nothing upstream pinned it
down:** full-refund-only (one `refunds` row per order,
`UNIQUE(order_id)`) — mirrors doc 23 §A5's "this design doesn't model
partial payments" on the payment side. `method` only ever writes
`manual_upi_bank_transfer` today; `wallet` is reserved in the ENUM for
when item 26 (Customer Wallet) lands, nothing writes it yet.
**Not wired:** a customer-initiated "request a refund" self-service
button — that needs Support/Ticket System (item 20, still 🔴) as a
guard against abuse first; v1 only auto-creates a refund from the two
trigger points above. **Not device/build-verified** — same standing
sandbox limitation (no PHP CLI/live MySQL here) as everything else in
this repo's recent sessions. See the NEXT SESSION PROMPT at the bottom
of this file for the exact verification checklist.

Required lifecycle:

```text
Refund Requested
      ↓
Under Review
      ↓
Approved
      ↓
Processing
      ↓
Refunded
```

Customer should see:

- Amount
- Reason
- Method
- Expected date
- Reference
- Timeline

Refunds must reconcile with payment transactions / platform ledger.

**Deep reference:** `docs/21_Production_Feature_Gap_Plan.md` — Customer Refund System and payment/reconciliation sections.

---

# 20. CUSTOMER SUPPORT / TICKETS

**Status: 🟡 ADMIN SIDE BUILT 2026-08-27 (doc 48) — app self-service side still 🔴 PENDING**

Migration 52 + `lib/support.php` + `admin/support.php`. Every item
below is ✅ on the admin side; app-side (Profile → Help & Support
creating a ticket itself) is NOT built in any app yet — see doc 48 for
the exact remaining scope.

Profile → Help & Support should support:

- Order issue — ✅ category enum value (admin-loggable today)
- Missing item — ✅
- Wrong item — ✅
- Food quality — ✅
- Delivery issue — ✅
- Payment issue — ✅
- Refund issue — ✅
- Account issue — ✅
- Coupon issue — ✅
- General issue — ✅

Ticket requirements:

- Ticket ID — ✅ `ticket_code` (e.g. `TKT-260827-A1B2C3`)
- Order association — ✅ optional `order_id`
- Conversation/chat — ✅ `support_ticket_messages`, admin reply UI
- Attachment/photo — ✅ one per message (JPG/PNG/WEBP, 5 MB cap, same
  finfo-sniff pattern as settlements.php's screenshot upload)
- Status — ✅ open/in_progress/resolved/closed with enforced transitions
- Admin assignment — ✅ assign-to-active-admin dropdown
- Resolution/closure — ✅ `resolution_note` required to mark Resolved

**Not built:** any Customer/Restaurant/Rider App screen that lets the
raiser create a ticket themselves, or view/reply to their own tickets
— today every ticket is staff-logged via `admin/support.php`'s "Log a
Ticket" form. `create_ticket()` in `lib/support.php` is already generic
across raiser type specifically so whichever app builds this first can
call straight into it.

**Deep reference:** `docs/21_Production_Feature_Gap_Plan.md` — Customer Support / Ticket System; `docs/48_Handover_2026-08-27_Support_Ticket_System_Admin_Side_Built.md`.

---

# 21. SUPPORT AI CHAT

**Status: 🔴 PENDING**

Future support layer:

```text
Customer
   ↓
AI Support Chat
   ↓
Anydrop backend proxy
   ↓
Gemini / Claude / GPT provider
```

AI must not directly receive unrestricted database credentials or private backend
secrets. The backend should expose only the data/tools required for support.

This should sit on top of the normal ticket/support architecture rather than
replacing it.

---

# 22. RESTAURANT ANALYTICS

**Status: 🔴 PENDING / INSIGHTS UI ≠ COMPLETE ANALYTICS**

Required reporting:

- Sales graph
- Peak hours
- Top-selling foods
- Repeat customers
- Order success/cancel rate
- Revenue report
- Export PDF/Excel
- Date filters
- Area filters where applicable

Raw order data already exists; this is a real reporting module, not just a
screen placeholder.

**Deep reference:** `docs/18_Restaurant_App_Full_Scope_And_Rating_System.md` — Tier 2 / Analytics; `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Analytics & Reports Module.

---

# 23. RESTAURANT STAFF / RBAC

**Status: 🔴 PENDING — SEPARATE PHASE**

Support multiple users per restaurant:

```text
Owner
Manager
Kitchen
Cashier
```

with permissions.

This requires a proper `restaurant_staff` model and an audit of all restaurant
endpoints because the current architecture assumes one authenticated owner /
restaurant relationship.

**Deep reference:** `docs/18_Restaurant_App_Full_Scope_And_Rating_System.md` — Tier 4 / Staff Management.

---

# 24. RIDER APP

**Status: 🔴 NOT STARTED / DEFERRED TO LAST PHASE**

Rider system should eventually include:

- Rider signup/onboarding
- Admin approval
- Document verification
- Online/offline status
- Order assignment
- Accept/reject delivery
- Pickup navigation
- Customer navigation
- Live GPS updates
- Delivery OTP
- Pickup confirmation
- Delivery completion
- Rider earnings
- Rider history
- Rider support
- Restaurant/customer contact options

Do not build isolated restaurant-side rider features before the actual Rider App
architecture exists.

**Deep references:**
- `docs/18_Restaurant_App_Full_Scope_And_Rating_System.md` — Rider App deferred to Phase K
- `docs/03_Live_Tracking.md` — full live tracking architecture
- `docs/01_Database_Schema.md` — rider/order/location tables

---

# 25. LIVE RIDER TRACKING

**Status: 🔴 PENDING — PART OF RIDER PHASE**

Planned architecture:

```text
Rider App
   ↓ GPS ping every few seconds
Backend
   ↓
riders.last_lat / last_lng
   ↓
Customer tracking screen
```

Additional pieces:

- Smooth marker animation
- Route line
- ETA
- Battery-aware ping intervals
- Foreground location service
- Rider offline handling
- Location history/audit retention

**Deep reference:** `docs/03_Live_Tracking.md`.

---

# 26. GOOGLE LOGIN

**Status: 🔴 VERIFY / COMPLETE ONLY IF REAL BACKEND FLOW EXISTS**

Customer Google login must not be considered complete if the UI only shows a
button or Coming Soon state.

Required:

```text
Google Sign-In
   ↓
ID token / credential
   ↓
Backend verification
   ↓
Customer account create/login
   ↓
Session
```

If the current backend still contains the old "not implemented" path, this
feature remains pending.

---

# 27. PAYMENT PROVIDER ARCHITECTURE

**Status: 🟡 ARCHITECTURE / 🔴 REAL PROVIDER INTEGRATION PENDING**

The system should use a provider interface so UPI/payment provider changes do
not require rewriting order processing.

Required concepts:

- Payment provider registry
- Provider priority
- Enable/disable
- Initiate
- Verify
- Refund
- Transaction records
- Provider transaction ID
- Raw response storage
- Payment status
- Admin test mode

UPIPE can remain a stub until real SDK/API credentials/source are available,
but the order flow should depend on `PaymentService`, not directly on a
provider implementation.

**Deep reference:** `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Payment Provider Architecture.

---

# 28. PAYMENT / REFUND RECONCILIATION

**Status: 🟡 BUILT 2026-08-30 (session 20, doc 76) — NOT device/live-DB
verified.**

```text
Order
Payment Transaction
Platform Ledger
Restaurant Due Ledger
Settlement
Refund
```

Built this session: migration 66, `backend/lib/reconciliation.php` (11
read-only checks — both directions of payment-confirmed-vs-order-paid,
double-successful-transaction, both directions of refund-vs-ledger and
refund-vs-wallet, wallet balance drift against its own transaction
history, settlement-vs-due-ledger linkage, and the platform-wide
balance check that `platform-ledger.php` already showed inline, now
also persisted here), and `backend/admin/reconciliation.php` (run scan
on demand, Resolve/Ignore each flag with a required note, fully
audit-logged). New `restaurant_due_ledger.restaurant_payment_id`
column closes a real gap found while building this — `platform_ledger`
has had this exact link since migration 38, `restaurant_due_ledger`
never did, so settlement reconciliation could previously only ever be
fuzzy amount/timestamp matching.

Doc-audit finding, same session: this codebase already has Paytm
auto-verify + `provider_bank_ref` dedupe (migrations
41/42-paytm/43-dedupe-providers, `UpipeProvider::tryAutoVerify()`,
`PaytmStatusClient.php`) that was never written up anywhere in
`recall.md` or `PENDING.md` before now. It answers most of "provider
transaction matching" and "duplicate transaction detection" already,
at the DB-constraint level, independent of this session's build.

Future provider webhooks should still update the authoritative
transaction state — that part of doc 21 §5.6's original diagram still
doesn't apply; there is no live gateway yet, only the manual/auto-
verify UPIPE stub (see doc 23 §9 for when a real gateway lands).

Do not mark a payment successful solely from a client-side success
callback — unchanged, still the rule, and now also a standing check
(`recon_check_paid_upi_order_missing_transaction`) instead of only a
one-time code-review concern.

Still open: migration 66 not run live (backfill query untested against
real timestamps), no PHP CLI in this sandbox to `php -l` the new
files, no live click-through of the scan/resolve/ignore flow, and no
scheduler/cron exists anywhere in this codebase yet to run the scan
automatically — it's admin-triggered only for now.

**Deep reference:** `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md`, `docs/21_Production_Feature_Gap_Plan.md`, `docs/76_Handover_2026-08-30_Payment_Refund_Reconciliation_Built.md`.

---

# 29. PRODUCTION SECURITY HARDENING

**Status: 🟡/🔴 PENDING — one gap closed 2026-09-12.**

**2026-09-12:** `restaurant-login.php` and `restaurant-staff-login.php`
had zero brute-force protection before this session (grepped both
files first to confirm — plain `password_verify()`, nothing else).
Fixed via migration 88 (`restaurants`/`restaurant_staff` gain
`failed_login_attempts`/`locked_until`, new shared `login_attempts`
table) and new `lib/login_throttle.php`, generalizing
`admin_login_throttle.php`'s existing per-account-lockout +
per-IP-throttle pattern (migration 51) over both tables. Not
lint/build/live-DB verified (no PHP CLI in this sandbox) — only
balance-checked and reasoned through by hand. See
`PENDING_FEATURES_PRIORITY_2026-09-12.md` item #3 for full detail and
what's still open (HMAC signing, SSL pinning, Play Integrity, rate
limiting on the rest of the API surface, root/debugger detection, Maps
key restriction).

Before real public scale, verify and harden:

- OTP rate limiting
- OTP abuse protection
- Order idempotency
- Coupon/discount race-condition protection
- Server-side price validation
- Restaurant operational-state validation
- Payment transaction safety
- Refund authorization
- Admin RBAC
- Audit logs
- Sensitive financial-data protection
- Backup strategy
- Restore testing
- Error logging
- Production secrets/configuration

Reference:
- `docs/security.md`
- `docs/21_Production_Feature_Gap_Plan.md`

---

# 30. EMAIL OTP PROVIDER SYSTEM

**Status: 🟡 ARCHITECTURE / IMPLEMENTATION VERIFY**

Planned provider registry:

```text
EmailOtpService
   ↓
Provider 1
Provider 2
Provider 3
...
```

Requirements:

- Provider priority
- Enable/disable
- Daily/monthly quota
- Automatic fallback
- Failure logging
- Test send button
- Usage dashboard

**Deep reference:** `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Email OTP architecture.

---

# 31. ADMIN ANALYTICS / REPORTS

**Status: 🔴 PENDING**

Admin reports should support:

- Date range
- State
- District
- City
- Area
- Restaurant
- Restaurant category
- Order status
- Payment method

Reports:

- Order analytics
- Revenue
- Commission
- Area analytics
- Restaurant performance
- Top restaurants
- Top selling items
- Customer analytics
- Rider analytics
- Payment analytics
- Coupon analytics

**Deep reference:** `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` — Analytics & Reports Module.

---

# 32. FEATURES THAT SHOULD NOT BE REOPENED AS PENDING

If the owner has already built and device-tested the latest build, do NOT reopen
these merely because old status/history documents contain older TODO entries:

- Customer core login/OTP
- Home/feed core
- Restaurant listing/detail
- Menu browsing
- Item customization/add-ons
- Cart
- Checkout core
- Coupons core
- Scheduled orders
- Order history
- Reorder core
- Address core
- Restaurant menu CRUD
- Restaurant order management
- Restaurant Open/Close
- Preparation-time selection
- New-order alert sound
- Restaurant coupon management
- Banner/photo upload work already present
- Notification bell work already present
- Ratings/review submission

Always prefer the **latest source code + latest owner-confirmed test result** over
old historical status entries.

---

# 33. RECOMMENDED BUILD ORDER

Do NOT randomly pick features.

## Phase A — Admin Foundation

1. Admin authentication/session
2. RBAC/permissions
3. Dashboard
4. Service Area Management
5. Restaurant/Customer management
6. Food category management
7. Restaurant category management
8. Banner manager

## Phase B — Area-Based Platform Rules

9. Customer address → area resolution — 🟡 done 2026-08-22 (persisted `area_id` column now populated; live consumers still resolve on the fly by design)
10. Area-wise restaurant visibility
11. Area-wise delivery radius rules
12. Area-wise COD rules
13. Area-wise minimum order — 🟡 built 2026-08-22, not device-verified (section 4a)
14. Area-wise delivery fee — 🟡 built 2026-08-22, not device-verified (section 4a)
15. Area-wise payment restrictions — 🟡 built 2026-08-22, not device-verified (section 4b)
16. Area-wise banner targeting — 🟡 built, not device-verified (section 5/17 — status line corrected 2026-08-22, was wrongly showing PENDING)
17. No-restaurant state — 🟡 built, not device-verified (section 6 — status line corrected 2026-08-22, was wrongly showing PENDING)
18. Location-off + saved-address fallback — 🟡 done 2026-08-22 (section 7, Case B — not device-verified)
19. Add-address/location-picker fallback — 🟡 core flow + map pin-drop wiring exist (section 8); genuinely blocked on the app owner setting up a real Google Maps API key/billing (`google_maps_key` in strings.xml is still a placeholder) — not Claude-buildable code work until that exists. Backend-proxied reverse geocoding (vs. current on-device Geocoder) is the one remaining code gap, but it needs the same server-side Maps key, so building it now would be untestable. **Phase B has no further Claude-actionable pending code item as of 2026-08-22** — everything left in Phase B is either (a) device/build verification only, or (b) blocked on the owner's Maps billing setup.

## Phase C — Money

20. Platform ledger — 🟡 built 2026-08-22, not device-verified (section 13 — `platform_ledger` table + `admin/platform-ledger.php`)
21. Restaurant due ledger completion — 🟡 built 2026-08-22, not device-verified (section 13 — `write_due_ledger_entry()`, Pay Now flow live; the two order-triggered auto-writers exist but aren't called anywhere yet, see section 13's "NOT WIRED" list)
22. Restaurant bank details — 🟡 backend complete 2026-08-29 (migration 59 adds verification workflow: pending/verified/rejected + admin remarks + who/when; new restaurant-side `bank-details-get.php`/`bank-details-save.php`, self-submission always resets to pending; `admin/settlements.php` admin-entry now auto-verified + new verify/reject actions — doc 63). Android: `Models.kt`/`ApiService.kt`/strings wired, screen (`BankDetailsActivity`) not yet built. Not device-verified (no PHP CLI/live DB/Android SDK in this sandbox).
23. Settlement/payout UI — 🟡 built (ledger statement + Pay Now + settlement history + screenshot upload, 2026-08-22/26), plus Today/Week/Month Payout Analytics card (Total Orders/Cash Collected/Online Collected/Commission/GST/Net Payable/Already Paid/Pending — doc 19 §6's full column list, doc 47) — not device-verified (no PHP CLI/live DB in this sandbox)
24. Payment transaction architecture — 🟡 built 2026-08-23, not device-verified (`docs/23_Native_UPI_Payment_Gateway_Architecture_2026-08-23.md` — migration 40, `lib/payment/PaymentService.php` + rewritten `UpipeProvider.php` (native UPI-QR, manual-admin verification, no external gateway call), 3 customer APIs under `api/v1/orders/payment-upi-*.php`, `admin/payment-gateways.php` + `admin/payment-pending.php`. `record_paid_order_ledger_entries()` is now actually called — see the item-21 update below.) **Update (same day, follow-up session):** the Android payment screen (`UpiPaymentActivity.kt`) and its "Cancel and pay by COD" button turned out to already be written (contradicting the doc's own §A4 note that customer-app UI wasn't built yet — doc corrected). That button was found to be fake (toast only, never touched the backend) and is now real: new `backend/api/v1/orders/payment-switch-cod.php` (`POST /orders/{id}/payment/switch-to-cod`), reusing `orders/create.php`'s exact payment-restriction + COD-eligibility function pair so the same rules apply. See doc 23's new §A4b for the full detail. Still 🟡 not device/build-verified.
25. Refund system — 🟡 built 2026-08-23, not device-verified (section 19 — migration 42b, `lib/refunds.php`, `admin/refunds.php`; wired into `orders/cancel.php` + `restaurant/orders-reject.php`'s payment_status='paid' gap)
26. Wallet — 🔴 pending
27. Reconciliation — 🟡 built 2026-08-30 (session 20, doc 76) — migration
    66 + `lib/reconciliation.php` (11 checks) + `admin/reconciliation.php`
    (scan + Resolve/Ignore queue, audit-logged); new
    `restaurant_due_ledger.restaurant_payment_id` link closes a real gap
    (`platform_ledger` had this since migration 38, due-ledger never did).
    `platform-ledger.php`'s existing inline balance check is now also one
    of the 11 persisted checks. Still no periodic/automated run (no
    cron/scheduler exists anywhere in this codebase) — admin-triggered
    only. Not device/live-DB verified. See section 28 and doc 76.

## Phase D — Offers

28. Restaurant Offers Engine — 🟡 backend + admin built 2026-08-24, NOT
    device/build-verified; Android (Restaurant App create/manage screen,
    Customer App offer display) NOT built yet. See docs/29 for full
    scope/handover.
29. Combo pricing — 🟡 built 2026-08-26, Steps 1-6 all done (see full
    log below), NOT device/build-verified.
    — the actual restaurant-facing creation endpoint — had never been
    touched by Steps 1-3 and still rejected `offer_type: "combo"`
    outright (not in `$validTypes`), with no insert path into
    `offer_combo_items` and no `format_offer()` combo_items output
    either; fixed all three (validation + `combo_items` array +
    ownership check + transactional dual-insert; `format_offer()` now
    takes an optional `$db` and returns `combo_items`), plus a small
    admin/offers.php label-map fix (`combo` was missing a display
    label). Swept the rest of backend/ for the same class of bug
    (string-concatenated SQL); found none. **Step 4 (2026-08-26):**
    Restaurant App create/edit dialog — `dialog_add_offer.xml` gained a
    Combo chip + repeatable item-picker builder (new
    `item_offer_combo_row.xml` row layout) + dedicated bundle-price
    field, with scope hidden entirely for this type; `Models.kt` gained
    `PromoOffer.comboItems`/`OfferCreateBody.comboItems`;
    `OfferManagerActivity.kt` wired add/validate/submit plus an
    edit/view read-only combo-items label (names resolved via a
    `getMenuItems()` lookup, since the backend only returns ids).
    **Step 5 (2026-08-26):** `admin/offers.php` — batched `IN()` query
    joins `offer_combo_items` to `menu_items` for display names (the
    lib's own `get_offer_combo_items()` returns ids only, by design —
    a matching helper, not a display one), Type column now lists each
    combo's items (`Name ×qty`) under the type label, with a
    "(no items on file)" fallback for a combo somehow saved with zero
    rows rather than rendering nothing. Deliberately did not add the
    bundle price to this table — no other offer type shows its
    mechanic value there either, so that's an existing-scope match,
    not a gap. **Step 6 (2026-08-26) — closes this item, Steps 1-6 all
    done:** found (not originally planned) that `pick_item_badge_offer()`'s
    scope-based matching had a real bug for combo, not just a missing
    feature — migration 50 forces a combo's `scope` to `'restaurant'`
    (unused for matching), which meant every one of the 4 browse-time
    badge endpoints (`restaurants/menu.php`, `home/popular-items.php`,
    `search/search.php`, `home/offers-browse.php`) would badge EVERY
    menu item in a restaurant with a live combo's tag, not just the
    combo's own items. Fixed at the root: new
    `index_combo_offers()` in `lib/offers.php` (batched per-restaurant
    item/name index), a new combo tier in `pick_item_badge_offer()`
    (checked before the restaurant-wide fallback, which now explicitly
    excludes `offer_type === 'combo'`), and a new `'combo'` case in
    `offer_badge_label()` that names the bundle's OTHER items + price
    (e.g. "Combo w/ Fries, Coke — ₹199", capped at 3 named items) —
    this IS the "item list + bundle price on the offer card" Step 6
    asked for, delivered through the existing generic `offer_tag`
    string field. All 4 endpoints updated to build+thread the index.
    Android needed zero changes — `offerTag` is a plain `String?`
    everywhere, already wired to an unconstrained pill (no `maxLines`/
    `ellipsize` on any of the 5 layouts using it, hand-checked). See
    docs/40 for full plan + step tracking; its own closing note has the
    still-outstanding device/build verification checklist.
30. Free delivery offers — 🟡 built as part of item 28 (offer_type='free_delivery')
31. Happy hours — 🟡 built as part of item 28 (start_time/end_time + weekdays on any offer type, not a separate mechanism)
32. Offer eligibility/stacking rules — 🟡 built as part of item 28 (doc 20 §13's "1 item/restaurant offer + 1 coupon + 1 delivery offer" rule, hardcoded not admin-configurable yet)
33. Central server-side pricing engine — 🟡 lib/offers.php + price_cart() integration built as part of item 28; still the same "not device-verified" status as every other pricing path in this codebase

## Phase E — Support / Trust

34. Support tickets
35. Order issue reporting
36. Review replies
37. Review reports
38. Optional AI support layer

## Phase F — Restaurant Operations

39. Temporary closure/holiday
40. Restaurant analytics
41. Staff/RBAC
42. GST/FSSAI/document management

## Phase G — Rider

43. Rider App
44. Admin rider approval
45. Assignment
46. Pickup/delivery workflow
47. Delivery OTP
48. Live tracking
49. Rider earnings
50. Rider analytics

## Phase H — Production Hardening

51. Security hardening
52. Payment webhook/reconciliation
53. Backup/restore
54. Load/performance checks
55. Full end-to-end production regression

---

# 34. RULE FOR CLAUDE CODE

Before starting any new task:

1. Read this `recall.md`.
2. Read the referenced deep `.md` document for that feature.
3. Inspect the current source code.
4. Determine whether the feature is actually missing, partially implemented,
   or already complete.
5. Do not trust an old `Status.md` TODO blindly.
6. Do not mark a feature "done" merely because a screen exists — verify the
   backend/data flow when the feature requires it.
7. Keep business rules in backend/Admin configuration wherever the requirement
   says "Admin controlled".
8. Never hardcode area-specific rules such as Osian/COD/minimum prepaid orders
   inside the Customer App.
9. For pricing, backend is the single source of truth.
10. After completing a feature, update the relevant deep reference document and
    this recall/status state so the same task does not return as "pending" in a
    future session.

---

# 35. DEEP REFERENCE INDEX

| Feature | Deep reference |
|---|---|
| Overall feature history | `docs/features.md` |
| Restaurant full scope | `docs/18_Restaurant_App_Full_Scope_And_Rating_System.md` |
| Admin + Area + Banner + Payment architecture | `docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_2026-08-14.md` |
| Restaurant Offers Engine | `docs/20_Offers_Pricing_UI_Polish_Notes.md` (product spec) + `docs/29_Handover_2026-08-24_Offers_Engine_Backend_Built.md` (what's actually built vs pending) |
| Production gaps | `docs/21_Production_Feature_Gap_Plan.md` |
| Live Rider Tracking | `docs/03_Live_Tracking.md` |
| Database / ledger architecture | `docs/01_Database_Schema.md` |
| Security | `docs/security.md` |
| Location picker / map pin-drop | `docs/features.md` + `docs/12_Handover_H6_Map_PinDrop_Photo.md` |
| Restaurant known issues | `docs/restorent/20_Known_Issues_And_UX_Fixes.md` |
| Current restaurant status history | `docs/restorent/00_Status.md` |
| Native UPI Payment Gateway | `docs/23_Native_UPI_Payment_Gateway_Architecture_2026-08-23.md` (incl. Addendum + §A5 anti-fraud hardening) |

---

## NEXT SESSION PROMPT — Native UPI Payment Gateway + Refund System + Customer Wallet (2026-08-23, updated same day → next)

Paste this at the start of the next session to pick up exactly where
this one left off:

> Three Phase C features are now built and all are 🟡 **NOT
> device/build-verified** — no PHP CLI, live MySQL, or Android
> Studio/emulator exists in this sandbox, same standing limitation
> every session here has had. Read
> `docs/23_Native_UPI_Payment_Gateway_Architecture_2026-08-23.md`
> (Addendum, §A4b, §A5) + recall.md item 24 for the UPI gateway,
> recall.md section 19 (item 25) for the Refund System, and recall.md
> section 18 (item 26) for the Customer Wallet, before touching any
> of them.
>
> **A. Native UPI Payment Gateway (item 24) — unchanged from last
> session, still needs:**
> 1. Run migrations 40 and 41 on a real DB, fix any SQL errors that
>    surface (ENUM widening + the two ALTER TABLEs haven't been
>    executed against real MySQL yet).
> 2. Open the project in real Android Studio, resolve the ZXing
>    Gradle dependency, and confirm `UpiPaymentActivity` actually
>    compiles against the generated `ActivityUpiPaymentBinding` (view
>    IDs were hand-matched between the XML and the Kotlin file but
>    never compiler-checked).
> 3. Full live click-through per doc 23 §11 / the Addendum: place a
>    UPI order → confirm the QR that renders is genuinely scannable
>    by a real UPI app → submit a UTR after the window opens → approve
>    it from `admin/payment-pending.php` (including a deliberate
>    amount-mismatch attempt, to confirm §A5's block actually fires)
>    → confirm the order flips to paid, the ledger entries land, and
>    the customer's poll reaches `success` and navigates to
>    `OrderStatusActivity`.
> 4. Live click-through the switch-to-COD flow too (doc 23 §A4b):
>    place a UPI order, tap "Cancel and pay by Cash on Delivery
>    instead," confirm the dialog, confirm the order flips to
>    `payment_method='cod'` and any outstanding `payment_transactions`
>    row is voided out of `admin/payment-pending.php`'s queue — then
>    separately confirm the rejection path by testing it against an
>    area/customer that fails the COD gate (area COD disabled, or a
>    new-customer COD block) and confirming the on-screen reason
>    matches `cod_rules.php`'s reason codes.
>
> **B. Refund System (item 25) — new this session, needs:**
> 5. Run migration 42b on a real DB (after 40/41 — it doesn't depend on
>    them, but keep migrations in numeric order), fix any SQL errors
>    that surface. Confirm the `refunds_view`/`refunds_manage` grant
>    to Super Admin actually landed (`admin_role_permissions` join in
>    the migration's last statement — the only part of this migration
>    with a join instead of a plain insert, worth eyeballing first).
> 6. Live click-through: place + pay a UPI order (needs A.3 done
>    first, or manually flip `payment_status='paid'` on a test row to
>    unblock this independently) → cancel it as the customer within
>    the cancel window → confirm a `requested` row appears in
>    `admin/refunds.php` → Approve → Mark Processing (enter a test
>    UTR) → Mark Refunded → confirm `orders.payment_status` flips to
>    `'refunded'`, `payment_transactions.status` flips to `'refunded'`,
>    and a `platform_ledger` `refund_out` row lands with the right
>    sign. Also test: Reject from the `requested` state, Reject from
>    the `approved` state, and the restaurant-reject trigger path
>    (`restaurant/orders-reject.php` on a pending-but-already-paid
>    order) separately from the customer-cancel trigger path.
> 7. Confirm `format_order()`'s new `refund` object actually appears
>    correctly in the order-status API response at each lifecycle
>    stage, AND — updated 2026-08-23 follow-up #3 — confirm
>    `OrderStatusActivity`'s new `refundCard` (see `renderRefund()`/
>    `renderRefundTimeline()`) actually renders it correctly on-device
>    at each stage: label+color (requested/under_review/approved/
>    processing all info-blue, refunded green, rejected red), amount,
>    reason vs. `reject_reason` swap, expected-by date hiding once
>    refunded/rejected, reference showing only once set, and the
>    timeline list growing one row at a time. Also confirm it appears
>    live (not just on next screen open) right after cancelling a paid
>    order — `cancelOrder()`'s success path now re-fetches and
>    re-renders it inline. This Kotlin/XML was never compiler-checked
>    (view-binding IDs hand-matched, same gap as `UpiPaymentActivity`)
>    — fold into A.2's Android Studio compile-check step.
>
> **C. Customer Wallet (item 26) — new this session, needs:**
> 8. Run migration 43b on a real DB (after 40/41/42 — doesn't depend on
>    them, keep numeric order), fix any SQL errors. Confirm the
>    `wallets_view`/`wallets_manage` grant to Super Admin landed (same
>    `admin_role_permissions` join pattern as migration 42b's grant —
>    this migration's is keyed off `refunds_manage` instead of
>    `payment_providers_manage`, worth eyeballing that join condition
>    specifically). Confirm the `orders.payment_method` and
>    `notifications.type` ENUM widenings applied cleanly against a DB
>    that already has real rows in both tables (pure ALTER, should be
>    safe, but this is the first migration in this repo widening an
>    ENUM on a table this central — worth extra care).
> 9. Live click-through on `admin/customers.php`'s new wallet section:
>    open a customer's detail modal → confirm balance shows ₹0.00 for
>    a fresh customer → submit a Credit adjustment (amount + required
>    note) → confirm the balance updates in the modal and a new
>    transaction row appears → submit a Debit larger than the current
>    balance → confirm it's refused with the insufficient-balance
>    message and the balance is unchanged (this is `debit_wallet()`'s
>    own guard, not a UI-side check — confirm the guard actually
>    fires against a real DB, not just that the PHP reads correctly).
> 10. Hit `GET /api/v1/customer/wallet` as an authenticated customer
>     (curl/Postman is enough, no Android app needed for this one) and
>     confirm the response balance matches what step 9 set, and the
>     transactions array matches admin/customers.php's view of the
>     same history.
> 11. Confirm `credit_wallet()`'s notification actually lands in
>     `notifications` with `type='wallet'` (the ENUM widening from
>     step 8) and shows up via the existing notification-bell endpoint
>     — first real test of a notification type added specifically for
>     this feature, not reused from an existing type.
>
> **D. Wallet checkout integration — NOT built this session, real
> follow-up work, not just verification:**
> 12. `orders/create.php` needs a `'wallet'` branch: validate balance
>     via `get_wallet_balance()` covers `$priced['grand_total']`
>     *before* opening the insert transaction (fail fast, same shape
>     as the existing COD-eligibility pre-check), then call
>     `debit_wallet_for_order()` (already written, unused) *inside*
>     the same transaction as the order insert so a debit can never
>     succeed against an order that then fails to insert, or vice
>     versa.
> 13. `PaymentMethodsResult` (customer app) needs a `walletAllowed`/
>     balance field so `CheckoutActivity` can show a wallet radio
>     option only when there's enough balance — mirrors how
>     `codAllowed`/`upiAllowed` already gate the existing two options.
> 14. A customer-app Wallet screen (Profile → menu row, `ProfileActivity
>     .kt`'s existing data-driven `MenuRow` list is the natural spot)
>     reading `GET /customer/wallet` — balance + history, no write
>     actions needed since there's still no customer-initiated top-up.
> 15. Once 12-14 are live: wire `lib/refunds.php`'s reserved
>     `method='wallet'` path — `complete_refund()` should offer a
>     "refund to wallet instead of bank transfer" option that calls
>     `credit_wallet()` (reason='refund', order_id set) instead of
>     writing a `platform_ledger` `refund_out` row, since money moving
>     into the customer's own wallet balance isn't leaving the
>     platform's account the way a real bank transfer does.
>
> **E. Only after A, B, C above (D is a separate, larger follow-up):**
> decide whether to build real-gateway support (Razorpay/Cashfree, doc
> 23 §9), Phase D's Offers Engine, or continue D above.

---

## FINAL REMINDER

**"Test pending" is not automatically "feature pending".**

The owner has already tested the current core builds. The actual remaining
product work should now be tracked from this file and the deep reference docs,
with Admin + Area Control as the central next phase.

**2026-08-23 (follow-up session #5, in progress) — item 26 §D, Wallet
checkout integration, PARTIALLY built: D.12 (orders/create.php wallet
branch) done, D.13/D.14/D.15 NOT done yet.** Re-confirmed the standing
sandbox limitation first (no php/mysql/Android SDK, network egress
403 on both live curl and apt-get install — confirmed fresh this
session, not assumed from prior notes). Owner explicitly chose to
continue Section D over verification or other Phase C/D work.

Built: `backend/api/v1/orders/create.php` now accepts
`payment_method: "wallet"` end to end —
- `in_array` validation widened to include 'wallet'.
- Area-wide payment-restriction gate (migration 37) deliberately left
  NOT gating wallet — commented in place explaining why (a wallet
  debit is the customer's own already-verified balance, not a new
  payment rail the area needs to vet; `area_payment_restrictions` has
  no wallet column so `is_payment_method_allowed_in_area()` already
  returns allowed=true for it by default — verified this is real
  behavior, not an assumption, by reading that function's body).
- New fail-fast pre-check after `price_cart()` succeeds, before the
  insert transaction opens: `get_wallet_balance()` vs
  `grand_total`, `wallet_insufficient_balance` 422 (with balance +
  required amounts) on failure — same shape/placement as the existing
  COD checks.
- Inside the same transaction as the order+items insert:
  `debit_wallet_for_order()` (already existed, unused until now) is
  called right after `insert_status_history('pending', ...)`. This is
  the authoritative row-locked check (its `SELECT ... FOR UPDATE`)
  that actually prevents two concurrent wallet orders from both
  passing the cheap pre-check off the same stale balance — the
  pre-check only avoids the common-case round trip. A debit failure
  here throws `RuntimeException('wallet_insufficient_balance_race')`,
  caught below and mapped to the same `wallet_insufficient_balance`
  422 code the pre-check uses (no second error code for the app to
  learn).
- On successful debit: `orders.payment_status` flipped straight to
  `'paid'` (a wallet order is paid the instant the debit succeeds —
  no separate admin-confirmation step the way UPI needs one), a
  second status-history row ("Paid via Anydrop Wallet"), and
  `record_paid_order_ledger_entries($db, [...])` called inline with a
  hand-built minimal order array (id/order_code/restaurant_id/
  grand_total/commission_amount/platform_fee — the only fields that
  function actually reads, confirmed by reading its body first rather
  than assumed) — same ledger call `PaymentService::
  promoteOrderIfNeeded()` already makes for a confirmed UPI payment,
  now reused for the wallet path so commission/settlement accounting
  doesn't silently skip wallet orders.
- `require_once` added for `lib/wallet.php` and `lib/ledger.php` at
  the top of the file (ledger.php wasn't previously required here —
  `record_paid_order_ledger_entries()` lives there).

**Read but NOT yet touched this session** (needed for D.13-D.15,
next up): `backend/api/v1/customer/payment-methods.php` +
`PaymentMethodsResult` (Models.kt) — need `wallet_allowed`/
`wallet_balance` fields; `CheckoutActivity.kt` +
`activity_checkout.xml` — need a third `radioWallet` option wired
into `applyPaymentMethodRestrictions()`/`placeOrder()`'s existing
cod/upi pattern; `ProfileActivity.kt`'s `MenuRow` list — natural spot
for a new Wallet screen entry (no `WalletActivity.kt` exists yet);
`backend/lib/refunds.php`'s `complete_refund()` / `admin/refunds.php`
— the reserved `method='wallet'` refund-to-wallet path (recall.md
item 15 in the NEXT SESSION PROMPT) still needs its own
`complete_refund_to_wallet()`-shaped function and an admin-UI button,
neither written yet. `OrderStatusActivity.kt`'s existing
`renderRefund()` already handles a `method === "wallet"` label
correctly (built in follow-up session #3, before this refund-to-
wallet backend path exists) — confirmed by re-reading it this
session, nothing further needed there once the backend path is wired.

**Not device/build-verified** — same standing sandbox limitation.
`orders/create.php`'s new wallet branch has not been run against a
real DB; the debit/insert/ledger-write ordering was checked by
careful static reading of `lib/wallet.php` and `lib/ledger.php`'s
actual function bodies (not assumed from their names), same
read-the-code-carefully discipline every other session here has used,
but a live click-through (place a wallet order against a real
`customer_wallets` balance, confirm the debit lands, confirm
`platform_ledger`/`restaurant_due_ledger` rows appear with the right
signs) still needs the same PHP CLI/live-DB environment noted in
every prior session's handover.

**NEXT SESSION should continue with D.13, D.14, D.15 in that order**
(payment-methods.php + PaymentMethodsResult wallet fields first, since
CheckoutActivity's radio option depends on knowing wallet_allowed/
wallet_balance before it can gate anything) — then fold in the item 15
refund-to-wallet wiring (E's admonition to finish D fully before E
still applies) once D itself is complete.

**2026-08-23 (follow-up session #6) — item 26 §D.13 done.** Re-ran the
standing environment check first (no `php`/`mysql`/Android SDK; live
`curl` to an external host returned `403 host_not_allowed` — confirmed
fresh, not assumed). Verified follow-up session #5's D.12 claim
against the actual file before trusting it (`grep` for
`debit_wallet_for_order`/`wallet_insufficient_balance` in
`orders/create.php` — all present exactly as described) before
building on top of it.

Built: `backend/api/v1/customer/payment-methods.php` now also returns
`wallet_allowed` + `wallet_balance` (calls `get_wallet_balance()` from
`lib/wallet.php`, newly `require_once`d there). Documented in-file why
`wallet_allowed` means something different from `upi_allowed`/
`cod_allowed` — wallet has no area-restriction concept
(`orders/create.php`'s own §D.12 comment already established this), so
the flag is really "does this customer have a positive balance worth
showing a radio for," not "is this rail enabled here." A zero-balance
wallet still exists (`get_or_create_wallet()` creates it lazily on
first touch) but `wallet_allowed` stays false until there's something
to spend. `customer/app/.../network/Models.kt`'s `PaymentMethodsResult`
now has matching `walletAllowed: Boolean = false` /
`walletBalance: Double = 0.0` fields (defaults false/0.0 so a stale
cached response or a bare `PaymentMethodsResult()` never shows a
wallet option it can't back up) — mirrors the existing
`upiAllowed`/`codAllowed` `@SerializedName` pattern exactly, ready for
`CheckoutActivity`'s `applyPaymentMethodRestrictions()` to consume in
D.14.

Also fixed one stale doc comment found while in `lib/wallet.php`:
`debit_wallet_for_order()`'s kdoc still said "NOT WIRED — no caller
yet" even though D.12 (previous session) already wired it into
`orders/create.php` — corrected to describe the real current caller
and confirm which check (this function's row-locked one, not
`orders/create.php`'s pre-check) is authoritative.

**Not device/build-verified** — same standing sandbox limitation; the
new PHP was read-checked against `lib/wallet.php`'s actual function
signature (not assumed), and the new Kotlin fields follow the
project's established Gson `@SerializedName` convention exactly, but
neither has been run/compiled.

**NEXT SESSION should continue with D.14** — wire `CheckoutActivity`'s
third `radioWallet` option into `applyPaymentMethodRestrictions()`/
`placeOrder()`'s existing cod/upi pattern (see that file's lines ~379–
398 and ~578 for the two spots the wallet branch needs to mirror), now
that `walletAllowed`/`walletBalance` exist on `PaymentMethodsResult`
for it to read. Then D.15 (Profile → Wallet screen), then fold in the
item 15 refund-to-wallet wiring once D is fully complete.

**2026-08-23 (follow-up session #7) — item 26 §D.14 done.** Re-ran the
standing environment check first — unchanged (no `php`/`mysql`/Android
SDK, network egress `403 host_not_allowed`). Owner said they'd test
later rather than requesting verification this session, so continued
straight to the next item per the file's own queue.

Built: `activity_checkout.xml` gets a third `radioWallet` RadioButton
in the existing `paymentGroup`, starting `visibility="gone"` (XML
comment explains why wallet is hide-when-unavailable rather than
disabled-with-reason like Cod/Upi — a zero-balance wallet isn't a
temporary area restriction the way cod/upi unavailability is, it's "no
balance to show"). `CheckoutActivity.kt`:
- `applyPaymentMethodRestrictions()` now also toggles `radioWallet`'s
  visibility off `paymentMethods.walletAllowed` and, when visible,
  sets its label to a new `pay_wallet_with_balance_format` string
  showing the live balance. If the radio was checked but the balance
  has since dropped to zero (e.g. address switch re-resolved a fresher
  `PaymentMethodsResult`), falls back to Cod-then-Upi rather than
  leaving a hidden radio checked with no fallback.
- New `lastKnownGrandTotal` field, captured in `renderBill()` — same
  "captured from renderBill(), otherwise discarded" shape as the
  existing `lastKnownItemTotal` (H5) — so `placeOrder()`'s wallet
  pre-check can compare the live grand total against
  `paymentMethods.walletBalance` without an extra round trip. Null
  (bill not loaded yet) just skips the amount comparison.
- `placeOrder()`'s `paymentMethod` resolution now checks `radioWallet`
  first (`when` block: wallet → upi → cod). Its defensive re-check
  (recall.md Phase B item 15's existing pattern) grew a wallet branch
  that's amount-aware, not just an allowed-flag check — `walletAllowed`
  alone only means "balance > 0", not "balance covers this order", so
  a mismatched grand total also blocks locally with the new
  `wallet_insufficient_balance_error` string. This stays a fast local
  rejection only — `orders/create.php`'s pre-check + row-locked
  `debit_wallet_for_order()` (§D.12) remain the real guard.
- New `"wallet_insufficient_balance"` branch added to the server-error
  `when` block in the failure path, mapped to the same
  `wallet_insufficient_balance_error` string, for the case where the
  local pre-check was stale (e.g. a second wallet debit landed
  elsewhere between `loadPaymentMethods()` resolving and the tap).
- Post-success navigation needed no change — the existing
  `if (paymentMethod == "upi") { ...UpiPaymentActivity... }` branch
  already falls through to `OrderStatusActivity` for any other
  `paymentMethod` value, which is correct for wallet: per §D.12 a
  wallet order is paid instantly on debit success, no polling/QR step
  needed the way UPI has.
- New strings: `pay_wallet`, `pay_wallet_with_balance_format`,
  `wallet_insufficient_balance_error` in `strings.xml`, next to the
  existing `pay_cod`/`pay_upi`/`payment_method_unavailable_here`.

**Not device/build-verified** — same standing sandbox limitation. XML
view-binding IDs (`radioWallet`) were hand-matched the same way
`UpiPaymentActivity`'s and `OrderStatusActivity`'s were in prior
sessions (doc 23 §11's admitted gap), never compiler-checked. No
live-DB data to sanity-check a real balance render against.

**NEXT SESSION should continue with D.15** — the customer-app Wallet
screen itself (Profile → menu row, per the NEXT SESSION PROMPT's own
D.14 line: `ProfileActivity.kt`'s existing data-driven `MenuRow` list
is the natural spot), reading `GET /customer/wallet` for balance +
history, no write actions needed. After D.15, D is complete and the
item 15 refund-to-wallet wiring (`complete_refund()` /
`admin/refunds.php`'s reserved `method='wallet'` path) is next, per
section E's existing note.

**2026-08-23 (follow-up session #8) — item 26 §D.15 done. Section D
(Wallet checkout integration) is now fully complete.** Re-confirmed
the standing sandbox limitation first (no `php`/`mysql`/Android SDK).
Owner said they'd test everything later rather than requesting
verification, so continued straight through the queue.

Built the customer-app Wallet screen:
- `ApiService.kt` — new `getWallet()` GET against
  `customer/wallet.php`, same convention as every other endpoint here.
- `Models.kt` — new `WalletTransaction`/`WalletResult` data classes,
  field-for-field mirror of `wallet.php`'s actual response shape
  (confirmed by reading that file first, not assumed) — same
  discipline as `RefundInfo`/`RefundTimelineEntry`'s prior mirroring
  of `format_order()`'s refund object. `type`/`reason` kept as raw
  String rather than a Kotlin enum since both ENUMs could grow
  server-side.
- `activity_wallet.xml` — new dedicated layout (not the shared
  `activity_simple_list.xml` `OrderHistoryActivity`/`FaqsActivity`
  reuse, since this screen needs a balance card above the list that
  the generic layout has no room for); header row + swipe-refresh +
  RecyclerView + empty-state below are otherwise the same shape as
  the shared layout, kept consistent on purpose.
- `item_wallet_transaction.xml` — one row per transaction, same
  CardView-row shape as `item_notification.xml`. Credit rows render
  success_fg/+prefix/up-arrow, debit rows error_fg/-prefix/down-arrow
  (`ic_arrow_up` rotated 180° — no separate down-arrow drawable exists
  in this project).
- `WalletTransactionAdapter.kt` — plain read-only list adapter, no
  click action (a transaction row has nowhere to drill into yet).
  Reason ENUM mapped to display strings with a defensive raw-string
  fallback; date reformatted with the same
  "YYYY-MM-DD HH:MM:SS" → "12 Jul, 8:42 PM" logic
  `OrderHistoryAdapter.formatOrderDate()` already uses (duplicated,
  not shared — that one's private to its own file).
- `WalletActivity.kt` — loads balance + transactions in one call, no
  pagination (the backend endpoint itself caps at 50 rows and has no
  `page` param yet, per `wallet.php`'s own kdoc — flagged in this
  file's kdoc as something to revisit if that ever changes).
- `ProfileActivity.kt` — new Wallet row inserted between Saved and
  FAQs, `ic_bolt` reused as the icon (no purpose-built wallet icon
  exists; `ic_star` was ruled out since it's already used two rows
  down for Rate Us). Header kdoc's icon-reuse list updated to match.
- `AndroidManifest.xml` — `WalletActivity` registered
  (`exported="false"`, same as every other internal screen).
- New strings: `wallet_title`, `wallet_balance_label`,
  `wallet_history_label`, `wallet_empty_history`,
  `wallet_load_failed`, `wallet_reason_*` (4 reason labels),
  `menu_wallet`.

**Not device/build-verified** — same standing sandbox limitation. All
view-binding IDs were hand-matched between each new XML file and its
Kotlin counterpart and cross-checked with `grep` this session (both
`activity_wallet.xml`↔`WalletActivity.kt` and
`item_wallet_transaction.xml`↔`WalletTransactionAdapter.kt` — every ID
referenced in Kotlin has a matching `android:id` in the XML, and vice
versa) but never compiler-checked, same gap as every prior session's
new screens.

**Section D (Wallet checkout integration, item 26) is now fully
built** — D.12 (orders/create.php wallet branch), D.13
(payment-methods.php + PaymentMethodsResult wallet fields), D.14
(CheckoutActivity radioWallet option), and D.15 (Wallet screen) are
all done. **NEXT SESSION should move to either:**
(a) device/build verification of everything in sections A–D once a
PHP CLI/live-MySQL/Android Studio environment exists — the full
checklist accumulated across this file's last several sessions is
long at this point and worth doing as one pass rather than piecemeal, or
(b) if the owner wants to keep building forward: item 15's
refund-to-wallet wiring (`lib/refunds.php`'s reserved `method='wallet'`
path — `complete_refund()` needs a `complete_refund_to_wallet()`-shaped
function calling `credit_wallet()` instead of writing a manual-transfer
`platform_ledger` row, plus an admin-UI button in `admin/refunds.php`;
`OrderStatusActivity.kt`'s `renderRefund()` already handles a
`method === "wallet"` label correctly, confirmed again this session,
nothing further needed there), per section E's original note — or
Phase D's Offers Engine / real-gateway support (Razorpay/Cashfree, doc
23 §9) as separate, larger next choices.

**2026-08-23 (follow-up session #9) — item 15's refund-to-wallet
wiring built. This closes out the entire Wallet + Refund cross-over
work list.** Re-confirmed the standing sandbox limitation first (no
`php`/`mysql`/Android SDK). Owner chose to keep building forward
rather than pause for verification.

Built:
- `lib/refunds.php` — new `complete_refund_to_wallet()`, mirroring
  `complete_refund()`'s shape but for the `method='wallet'` path:
  callable only from `status='approved'` (skips `processing` entirely
  — a wallet credit is instant, unlike an external bank/UPI transfer
  that needs a reference captured first while "in flight"). Calls
  `credit_wallet()` (reason='refund', order_id set) instead of
  `write_platform_ledger_entry()` — documented in the function's own
  kdoc why no ledger entry is correct here: the money never leaves the
  platform's account, it just moves from "owed to the customer in
  cash" to "sitting in their wallet balance," and `credit_wallet()`'s
  own `wallet_transactions` row is the complete record of that.
  `refund_reference` gets a synthetic `WALLET-CREDIT-{txn_id}` marker
  so the admin UI's existing reference column stays meaningful.
  Deliberately sends no notification of its own (`credit_wallet()`
  already sends "Wallet credited" — a second "Refund completed"
  message for the same money movement would be redundant).
- `approve_refund()` extended with an optional `$method` param (null
  = leave the row's existing method column untouched, so every
  existing caller keeps working unchanged) — approve time is the
  natural point for an admin to choose wallet vs. manual transfer,
  same moment they're already setting the expected-by date.
- `admin/refunds.php` — new Method column in the table; the Approve
  button's `promptApprove()` JS now also asks for a method choice
  (blank = default manual transfer); a new "Credit to Wallet" button
  appears only for `approved` rows where `method === 'wallet'`,
  calling the new `complete_to_wallet` form action ->
  `complete_refund_to_wallet()`. Header kdoc, intro paragraph, and the
  STATUS verification checklist all updated to describe both paths.
- Confirmed (re-read, not assumed) that `OrderStatusActivity.kt`'s
  `renderRefund()` already maps `method === "wallet"` to the
  `refund_method_wallet` string correctly — built two sessions ago,
  before this backend path existed, still correct now that it does.
  Nothing further needed on the customer-app side.

**Not device/build-verified** — same standing sandbox limitation.
`complete_refund_to_wallet()`'s transaction/locking behavior was
checked by carefully re-reading `credit_wallet()`'s actual body
(confirmed it acquires its own row lock and participates correctly in
an already-open transaction via `$db->inTransaction()`), same
read-the-code-carefully discipline as every other session here, but
never run against a real DB.

**This closes recall.md's item 15/item 25/item 26 cross-over list —
every follow-up flagged across sessions #4 through #9 for the
Wallet/Refund/UPI trio is now either built or explicitly listed as a
separate future item (real-gateway support, cashback granting/expiry,
Offers Engine).** NEXT SESSION should be either (a) the first full
device/build verification pass across sections A–D of the NEXT SESSION
PROMPT plus this session's wallet-refund path, now that the backlog of
buildable-without-tooling work here is genuinely exhausted, or (b) a
fresh forward-progress choice: Phase D's Offers Engine, real-gateway
prep (Razorpay/Cashfree, doc 23 §9), or cashback granting/expiry
(needs a scheduler/cron entry point that doesn't exist anywhere in
this codebase yet — flagged in `lib/wallet.php`'s own header comment
as blocked on that, not on wallet logic itself).

**2026-08-25 (session 9) — Offers Engine continued: coupon-stacking
toggle (migration 48) + Home/Search offer badges (partial) + cart item
photo, all built; session stopped mid-way at owner's request to
package up progress. Full detail in
docs/33_Handover_2026-08-25_Offer_Coupon_Toggle_And_Badges_Extended_Partial.md
— READ THAT FIRST before continuing this thread.** Short version: done
= migration 48 + full backend/model wiring for the coupon↔offer
stacking toggle, `offer_tag` added to home/popular-items.php and
search.php (data only, no UI pill yet), cart list now shows item
photos. Not done = the pills themselves on Home/Search, the new
"Offers" category chip + browse screen (no backend endpoint exists
yet either), and reading the now-ready `CartTotals` offer fields into
CheckoutActivity's UI (offer strip + B1G1 free-item row). See docs/33
for the exact next-session order.

**2026-08-27 (session 10) — Restaurant Insights tab built end-to-end,
closing PENDING.md item 3.** Picked after verifying by reading actual
code (not trusting old docs) that Review moderation + Support Ticket
System (admin side) were both already done — Restaurant Insights was
the confirmed remaining placeholder: `InsightsFragment.kt` was an
empty shell, no `restaurant/insights.php` existed anywhere.

Built:
- `backend/api/v1/restaurant/insights.php` (new) — `GET
  ?range=today|week|month`. Stat cards (total orders, total earnings,
  AOV, cancellation rate — all computed server-side, same
  delivered-only revenue rule `dashboard.php` uses), a 7-day orders
  bar-chart series (always trailing 7 days regardless of selected
  range — §6 doesn't scope the chart to the range tabs), top-5
  best-selling items by quantity sold (NOT filtered on
  `is_bestseller` — that's a separate manual badge, see the file's own
  header for why), repeat-customer count/percent (full order history,
  not range-limited). No new migration — every column already
  existed.
- `ui/insights/OrdersBarChartView.kt` (new) — small custom
  canvas-drawn bar chart. No charting library exists anywhere in this
  project (checked `build.gradle` first); hand-wrote instead of adding
  a dependency for one "simple bar chart" (plan doc's own word).
  Zero-order days render as a thin sliver, not a gap.
- `ui/insights/InsightsFragment.kt` — replaces the placeholder
  entirely. Same skeleton/load/error shape as `OrdersFragment.kt`, no
  ViewModel layer (matches the rest of this app).
- `fragment_insights.xml` rewritten — range toggle reuses the existing
  `MaterialButtonToggleGroup`/`ToggleButton.Pill` style (same one
  `dialog_category_icon_picker.xml` already uses), stat cards reuse
  `bg_stat_chip` (same drawable Orders tab's "Today" strip uses),
  top-5 list is a plain LinearLayout with rows inflated directly
  (capped at 5 by the backend query, so no RecyclerView needed).
- New: `skeleton_insights.xml` (matches §9.2's spec verbatim: 4 stat
  chips + chart-shaped rectangle, wrapped in the existing
  `ShimmerFrameLayout`), `item_insight_top_item.xml`,
  `divider_line.xml` (didn't exist yet, checked before assuming).
- `Models.kt`/`ApiService.kt` — `InsightsResult` + 4 supporting data
  classes, `getInsights()` Retrofit method.

**Cross-checked, not assumed:** orders/order_items/menu_items schema
read directly from `01_schema.sql` + every later `ALTER TABLE orders`
migration grepped for renamed/dropped columns; `require_auth()`'s
return shape read directly from `lib/auth.php`; every view ID in the
new Kotlin cross-checked against both new XML layouts via a script
diff (all matched); all 4 new/changed XML files parsed with
`xml.etree.ElementTree` for well-formedness; `insights.php`
brace/paren/bracket-balanced manually (94/94, 9/9, 30/30) — no PHP CLI
in this sandbox, same standing limitation as every prior session.

**Deliberately left out (flagged in doc 49, not forgotten):** Peak
hours (in PENDING.md's original wishlist but NOT in §6's actual UI
spec — needs its own design decision first), Export PDF/Excel (no
existing export pattern anywhere in the Restaurant App to extend).

**Not build/device-verified** — no PHP CLI, Android SDK/Gradle, live
DB, or device in this sandbox. Full verification checklist in
`docs/49_Handover_2026-08-27_Restaurant_Insights_Tab_Built.md`.

**This closes PENDING.md item 3.** NEXT SESSION recommended: Admin
Analytics remaining filters (State/District/Restaurant/Category) +
Rider/Payment/Coupon analytics + Export — the app owner's own framing
at the top of this session's thread, and a natural pick since it
extends already-built code (`backend/admin/analytics.php`, doc 44)
rather than starting from scratch. See doc 49's own "Recommended next
session" section for the full reasoning and the P1 alternatives if the
owner wants a different pick.

**2026-08-27 (session 11) — Admin Analytics remaining scope built,
closing PENDING.md item 2 on the written side. Full detail in
docs/50_Handover_2026-08-27_Admin_Analytics_Filters_Riders_Payments_Coupons_Export_Built.md
— this entry was missed from recall.md when it happened and is being
added retroactively during a later session's doc-audit.** Extended
`backend/admin/analytics.php` (doc 44's build) with State/District/
Restaurant/Category filters (all AND-combined with the pre-existing
Area filter via one shared `$extraWhereSql` reused across every
section), a new Riders section (delivered-order count/revenue/avg
delivery time per rider, off `orders.rider_id` — re-derived from
reading `01_schema.sql` directly that this column is real and
populated, overriding doc 44's older "no Rider App data" framing which
didn't hold up against the actual schema), a new Payments section
(UPI vs COD breakdown), a new Coupons section (usage/unique customers/
discount per code, off the order's own `discount_amount` snapshot),
and a CSV Export action gated on the pre-existing `reports_export`
permission (first export pattern in this codebase — grepped for
`Content-Disposition` first, found none).

**2026-08-27 (session 12) — Doc-audit corrections + Admin panel:
Settlements CSV export built. Full detail in
docs/51_Handover_2026-08-27_Doc_Audit_And_Settlements_Export_Built.md.**
App owner asked to check recall.md/Status.md's latest entries, then
find and pick genuinely-pending Admin panel work.

Doc-audit found PENDING.md item 4 ("Full Restaurant Offers Engine")
still marked `PENDING` with every checklist box unchecked, which was
wrong — cross-checked against actual code (`lib/offers.php`,
`OfferManagerActivity.kt`, `CheckoutActivity.kt`,
`OfferScreenActivity.kt`), confirmed built, matching Status.md's own
"Combo/Bundle Offer Type — Step 6 done ... closes docs/40's plan,
Steps 1-6 all done" entry. Also found item 1 (Admin Order Control)
had the same stale-PENDING problem despite `docs/42` confirming it
built. Both corrected to 🟡 BUILT — NOT verified.

Then, checking Admin panel side specifically for real remaining gaps:
item 17 (Restaurant Finance/Payout Analytics, `admin/settlements.php`)
had no CSV export (grepped for `Content-Disposition` first, found
none) — same gap `analytics.php` had before doc 50. Built it,
reusing doc 50's exact export pattern (`reports_export` permission,
`fputcsv`/`Content-Disposition`): Payout Analytics + Ledger Statement +
Settlement History, per-restaurant, `settlement_exported` audit log
entry. No new migration/permission.

**Not build/device-verified** — same standing sandbox limitation.
Full checklist in doc 51.

**NEXT SESSION:** with PENDING.md now accurate, remaining Admin-panel-
adjacent P1 items are broad/multi-piece rather than single next steps:
Payment/Refund Reconciliation (item 24), Email OTP Provider Failover
(item 25 — confirmed via grep this session that nothing exists for it
yet), Security Hardening audit (item 26). If a feature pick is wanted
instead: Restaurant Self Delivery (item 5) is next in PENDING.md's own
P1 list order.

**2026-08-27 (session 13) — Admin Customer-Feedback view built;
Customer Complete-Profile backend built (Android side NOT started).**
Full detail:
`docs/52_Handover_2026-08-27_Admin_Feedback_View_And_Customer_Complete_Profile_Built.md`.
Two owner asks: (1) admin screen for customer feedback — this had been
a TODO sitting in `api/v1/customer/feedback.php`'s own kdoc since
Phase 3.6 ("Reviewable directly in the `feedback` table, or a future
Admin Panel screen"), now closed via migration 55 (`feedback_view`
permission) + `admin/customer-feedback.php` (read-only list, star
filter chips, message search) + nav entry. Fully built. (2) ask name +
mobile from the customer right after email-OTP login — backend only
this session: `api/v1/customer/complete-profile.php` (auth'd, validates
name + 10-digit mobile, rejects duplicate mobile) + `.htaccess` route.
**Android side is untouched** — `CompleteProfileActivity` + layout +
model/ApiService wiring + the `LoginActivity.onVerifyOtp()` routing
change (send to the new screen instead of `HomeActivity` when
`customer.name`/`mobile` come back null) all still need building. Full
step-by-step left in doc 52 for whoever picks this up. New items
`PENDING.md` §11a (admin view, built) and §11b (customer complete-
profile, backend built/Android pending) track this.

**NEXT SESSION should finish PENDING.md item 11b's Android side
first** — it's a single self-contained screen plus one wiring change,
backend contract is already fixed. Not build/device-verified, same
standing sandbox limitation as everything else in this file.

**2026-08-28 — Full build + device verification pass confirmed, whole project.**
App owner ran a full build and on-device test across Restaurant App,
Customer App, and Admin Panel. Every "🟡 NOT build/device-verified" /
"not tested" caveat logged up through session 14 (docs/29-53) is now
resolved/superseded — do not reopen for verification reasons alone.
Also corrected this session (doc-audit): `PENDING.md` items 12
(Customer Wallet Checkout Integration) and 13 (Wallet Refund
Integration) were stale-marked PENDING despite being fully built back
on 2026-08-23 (see this file's own follow-up sessions #4-#9 above) —
now marked ✅ BUILT & VERIFIED.

Genuinely still-pending work (unchanged by this verification pass):
Rider App + dependent systems, Restaurant Self Delivery, Restaurant
Staff/RBAC, full Temp Closure/Holiday scheduling, Restaurant Bank
Details form, Cashback/Reward Engine, Support AI, Google Login backend
verification, Payment/Refund Reconciliation (production layer), Email
OTP Provider Failover, Security Hardening audit. See `PENDING.md` for
the full current list.

**2026-08-30 (session 17, doc 73) — Restaurant Staff Audit Trail
built; PENDING.md §7 (Restaurant Staff/RBAC) now fully closed.**
Migration 64 (no schema change — reuses the existing `audit_logs`
table, same call migration 59 made for bank-details verification).
New `write_staff_audit_log()` helper in `lib/permissions.php`, wired
into `staff-create.php`/`staff-update.php`/`staff-delete.php`
(logs staff_created/staff_role_changed/staff_activated/
staff_deactivated/staff_updated/staff_deleted — one action, one log
row, so a request changing both role and is_active produces two
rows). New owner-only `staff-audit-list.php` endpoint. Android: new
`StaffAuditLogActivity` + `StaffAuditLogAdapter` (read-only screen,
reuses the same shell as `StaffManagementActivity`/
`ClosureScheduleActivity`), reachable from a new "Staff Activity Log"
row in the Account tab (`AccountFragment.kt`, same
`canManageStaff()` guard as the Staff Management row above it). Not
build/device-verified — same standing sandbox constraint (no PHP
CLI/Android SDK here). Also earlier this session (before the audit
trail work): Self Delivery (item 5, never actually coded — only ever
a planned pending item) was permanently dropped from scope at the
app owner's request; removed from PENDING.md/today.md/
NEXT_SESSION_PROMPT.md's active tracking, historical session-log
mentions left as-is.

**NEXT SESSION:** Rider App (PENDING.md item 4) is now the largest
remaining untouched phase — see `NEXT_SESSION_PROMPT.md` for the full
current-priority list (Payment Reconciliation, Email OTP Failover,
Security Hardening, and a real machine-verification pass are the
other live candidates).

**2026-08-30 (session 18, doc 74) — Wallet Withdrawal + Prepaid-Cancel
Auto-Refund-to-Wallet: backend library foundation only, session ended
mid-work.** New app-owner request. (1) `lib/refunds.php`'s new
`auto_wallet_refund_on_cancel()` — wired into `orders/cancel.php`'s
customer-self-cancel-within-window path only; instantly credits the
Anydrop Wallet instead of landing in admin/refunds.php's manual queue.
Restaurant-reject/admin-force-cancel unchanged (still manual review).
(2) Wallet withdrawal: migration 65 (new `customer_bank_details` +
`wallet_withdrawals` tables, `wallet_transactions.reason`/
`platform_ledger.entry_type` ENUMs widened, new
`wallet_withdrawals_view`/`wallet_withdrawals_manage` permissions) and
new `lib/customer_wallet_withdrawal.php` (full validate/save/request/
approve/processing/complete/reject lifecycle, mirrors
`lib/refunds.php`'s shape). Security-critical design: wallet balance
is debited UP FRONT at request time via the existing row-locked
`debit_wallet()`, not at admin-approval time — closes a double-spend
window. **NONE of the withdrawal library is wired to an HTTP endpoint
yet** — no customer API routes, no admin review page, no Android work.
Also investigated a reported PHP syntax error on admin Refunds page —
full-project brace-balance check (170 files) + manual read found
nothing; needs the app owner's actual error text next session, not
another blind re-hunt. New `PENDING.md` §37 tracks the exact remaining
checklist. Full detail:
`docs/74_Handover_2026-08-30_Wallet_Withdrawal_And_AutoRefund_Backend_Partial.md`.

**NEXT SESSION: finish PENDING.md §37** (customer endpoints → admin
page → Android → run migration 65 → live test) before picking up
Rider App or anything else — see `NEXT_SESSION_PROMPT.md`.

**2026-08-30 (session 19, doc 75) — Wallet Withdrawal: customer
endpoints + admin page + Android all built. PENDING.md §37 now
code-complete on both halves — only migration-run + live/device
testing + the PHP syntax error remain.** Picked up exactly where
session 18 (doc 74) left off — the backend library foundation from
that session needed nothing changed, this session was purely the
"wire it up" layer doc 74 had explicitly deferred.

Backend: `api/v1/customer/wallet-bank-details-get.php` /
`wallet-bank-details-save.php` / `wallet-withdrawal.php` (GET history
/ POST request) — thin wrappers around `lib/customer_wallet_
withdrawal.php`, 3 new `.htaccess` routes. `admin/wallet-
withdrawals.php` — mirrors `admin/refunds.php`'s exact shape (list +
Approve/Mark Processing/Complete/Reject, CSRF), shows the admin FULL
unmasked payout details (same as `admin/settlements.php` does for
restaurant payouts) since they're the one sending the transfer; nav
entry added.

Android (customer app): new `WithdrawActivity` (bank/UPI form +
withdrawal history in one screen, reachable from a new "Withdraw"
button on `WalletActivity`'s balance card), new
`WalletWithdrawalAdapter` + `item_withdrawal.xml` + new
`bg_status_pill.xml` drawable (tinted per status at bind time — this
project had no existing status-chip drawable to reuse). 7 new
Retrofit models + 4 new `ApiService` methods, all field-for-field
mirrors of the actual PHP response shapes (confirmed by reading the
files, not assumed). Bank details pre-fill on load from the new GET
endpoint — account number deliberately NOT pre-filled (comes back
masked, same "never echo a full saved account number into an editable
field" principle the restaurant side already follows), only holder
name/bank name/IFSC/UPI ID are. Also fixed a real gap while wiring
this in: `WalletActivity` previously only called `loadWallet()` once
from `onCreate()`, so a customer returning from a withdrawal would see
a stale balance until a manual pull-to-refresh — moved the load into
`onResume()` instead.

Verification: recreated the project's brace-balance checker
(`check_php.py`) and ran it on all 9 backend files touched across
sessions 18+19 — all balanced. Wrote an equivalent Kotlin-aware
checker (`check_kt.py`) and ran it on all 5 new/edited Kotlin files —
all balanced. XML well-formedness checked on all 6 new/edited XML
files — all clean. **Not build/device-verified** — same standing
sandbox limitation (no PHP CLI/Android SDK/live DB here); the
view-binding class names Android code assumes
(`ActivityWithdrawBinding`, `ItemWithdrawalBinding`) follow this
project's existing naming convention but were not Gradle-confirmed.

**Genuinely still open:** migration 65 has not been run on any DB; the
reported PHP syntax error on the admin Refunds page is still
unresolved (needs the app owner's actual error text, not another
blind re-hunt — doc 74's full 170-file sweep already came up empty);
live end-to-end test of both halves; a real Android Studio/Gradle
build + device click-through. Full detail in doc 75.

**NEXT SESSION:** if the app owner can run things on a real machine —
get the PHP error text, run migration 65, live-test §37 end-to-end,
Gradle-build Android — that closes §37 out completely (moves to
`done.md` per the project's own completion rule). If no live
environment is available, there is no more Claude-actionable code
work left in §37; move to Rider App (item 18, largest remaining
phase) or another item from the standing priority list instead. See
`NEXT_SESSION_PROMPT.md`.

**2026-09-01 (session 20) — two small owner-requested UI/UX asks,
unrelated to §37/Rider App queue above (owner explicitly picked these
over continuing that queue this session).**

1. **Admin Service Area map picker — bonik.in reverse-geocode
   preview added.** `backend/admin/areas.php`'s existing "Choose on
   map" Leaflet dialog (`mapPickerDialog`, service_areas Add/Edit
   forms) now shows a live address preview under the coordinates line
   on every click/drag — calls `https://bonik.in/api/google/address?
   lat=..&lng=..` client-side (no new backend endpoint, no proxy — the
   owner supplied this exact API and confirmed it gives better
   addresses for this region than OSM's Nominatim, which this same
   dialog already falls back to for the actual geocode-by-name buttons
   elsewhere on this page). Guarded with a request-token counter so a
   fast click-then-drag sequence never lets a stale response overwrite
   a newer one, and resets on every dialog re-open. Purely additive —
   the existing lat/lng flow into `centerLatInput`/`editCenterLatInput`
   is completely unchanged, this only adds a read-only address label
   next to it. No PHP touched, no migration, JS-only change inside the
   existing `<script>` block. Not device/browser-tested this session
   (no outbound network in this sandbox, same standing limitation) —
   needs one real click-through: open "Choose on map" on either the
   Add or Edit area form, click a point, confirm the address renders
   under the coordinates line and updates on drag.

2. **Customer App Home screen — first pass of a UI refresh toward a
   white+orange reference style the owner supplied (mockup
   screenshots, not a spec doc).** Owner confirmed Home & Discovery as
   the flow to start with; other flows (Restaurant & Menu, Cart &
   Checkout, Orders & Tracking) intentionally NOT touched this
   session — pick up from there next time if the owner wants more
   screens redone. Changed, all in `customer/app/src/main/res/`:
   - `layout/activity_home.xml` — `topBar` background swapped from
     the solid `bg_topbar_gradient` drawable to plain `@color/surface`
     (white), location-pin icon tint changed to `@color/anydrop_primary`
     (was white-on-orange), location text/cart/bell/profile icons
     switched from white to `@color/text_primary` (dark-on-white now
     instead of white-on-orange). `bg_topbar_gradient.xml` itself was
     left in place, just no longer referenced by this screen — did not
     delete it in case another screen picks it up later.
   - `drawable/bg_cart_badge.xml` — simplified from a gold-fill +
     orange-stroke combo to a plain solid `@color/anydrop_primary`
     circle with a white stroke, matching the flat orange badge in the
     reference mockup instead of the old two-tone one.
   - `layout/item_restaurant.xml` + `drawable/bg_discount_badge_corner.xml`
     — the restaurant-card discount ribbon (`restaurantOfferBadge`,
     e.g. "50% OFF") moved from the bottom-end corner (2026-08-09's
     placement) back to the top-start corner, mirroring the drawable's
     rounded corners to match (`topLeftRadius`/`bottomRightRadius`
     swapped) — matches the reference mockup's top-left ribbon-style
     restaurant card badge. Deliberately did NOT touch the promo
     banner (`promoBannerContainer`/`promoCarousel`/`item_promo_banner.xml`)
     since those render real backend-supplied images with a dark
     scrim, not a flat color card like the mockup's promo banner — re-
     designing that would mean either losing the real-image rendering
     or a larger restructure than this session's scope, flagged here
     rather than silently changed.
   No view IDs were added, removed, or renamed on this screen — every
   change is a `background`/`android:tint`/`android:textColor`
   attribute value, so `HomeActivity.kt`'s existing view-binding
   references are untouched. **Not build/device-verified** — same
   standing sandbox limitation (no Android SDK here); needs a real
   build + a look at the actual rendered Home screen next to the
   reference mockups to confirm it reads as intended before deciding
   whether to carry the same white+orange treatment into the other
   three flows.

**NEXT SESSION (if continuing the UI refresh):** Restaurant & Menu is
the next flow in the owner's stated priority order (see this
session's UI note above) — apply the same white-top-bar /
flat-orange-badge treatment pattern to `activity_restaurant_detail.xml`
and its menu-item cards, after first getting the owner's confirmation
that this session's Home changes actually read correctly on-device.
Otherwise, standing priority list unchanged from session 19's note
above (§37 live testing, then Rider App).

---

**2026-09-09 (session — Deep Plan Phase 1) — Order Settlement Status Tracking built.**

Full deep plan written first: `docs/00_Deep_Plan_Statement_CODLimit_QRPay_CashFlow_2026-09-09.md`
(7 phases — Restaurant/Rider Statement screens, area-wise rider COD
hold limit + block, rider "Pay COD Amount" QR + auto-verify reusing
the existing UPIPE flow, rider deposit history, and a unified Admin
Cash Flow dashboard). Build order is sequential, one phase per
session, starting with the backend foundation.

**Phase 1 (this session) — DONE, not build/device-verified:**

- **Migration** `backend/sql/80_migration_order_settlement_tracking.sql`
  — `orders.settlement_eligible_at` / `settlement_status` (`not_applicable
  /pending/eligible/settled`), backfilled for existing delivered orders;
  new `restaurant_payment_orders` join table (payment_id ↔ order_id) so
  a Pay Now settlement becomes order-traceable — it never was before
  (migration 38's settlement schema settles a running balance, not
  specific orders).
- **`backend/lib/settlement_status.php`** (new) — `initialize_order_settlement_status()`
  (called from `orders-deliver.php` right after `record_rider_delivery_earning()`,
  sets eligible_at = delivered_at + 1 calendar day), `refresh_settlement_eligibility()`
  (lazy pending→eligible flip on read, no cron job — v1 scope),
  `mark_orders_settled()` (called from `lib/ledger.php`'s `record_settlement()`,
  only on the `admin_to_restaurant` direction — flips every currently-
  `eligible` order of that restaurant to `settled` and links it to the
  new payment row).
- **New endpoints:**
  - `GET /api/v1/restaurant/statement.php?date=` — day's orders +
    summary (total/settled/pending ₹), scoped by `created_at`.
  - `GET /api/v1/rider/statement.php?date=` — day's delivered orders +
    COD collected / earnings per order (pulled from the actual ledger
    rows, not re-derived) + running `cod_cash_held`, scoped by
    `delivered_at`.
- T+1 = calendar days (owner's plain "T+1 hai", no business-day
  qualifier — flagged in the deep plan doc as revisit-if-wrong).

**Not done yet (do not mark Phase 1 complete until):** no PHP CLI/DB
available in this sandbox to actually run the migration or hit the
endpoints — needs a real run against a DB with existing orders data,
plus a check that `record_settlement()`'s new `mark_orders_settled()`
call doesn't throw on a restaurant with zero eligible orders (guarded
with an early return on empty array, but untested).

**NEXT SESSION:** Phase 2 — Restaurant App Statement screen (Kotlin),
consuming `statement.php` above.

---

**2026-09-09 (session — Deep Plan Phase 2) — Restaurant App Statement screen built.**

Backend Phase 1 (previous session) was left unverified — this session
proceeded to Phase 2 anyway per the owner's "continue" instruction,
building against the `statement.php` contract as-designed. Still needs
a real DB/build pass to confirm both together.

**New:**
- `restaurant/app/.../ui/statement/StatementActivity.kt` +
  `StatementOrderAdapter.kt` — day-wise order list (date picker
  defaults to today), 4-stat summary card (total ₹, order count,
  settled ₹, pending ₹), per-row settlement badge (Settled / Ready to
  settle / Pending T+1, hidden for non-delivered orders).
- `layout/activity_statement.xml`, `layout/item_statement_order.xml`,
  `drawable/bg_badge_rounded.xml` (generic pill, tinted at runtime —
  same "one shape, tint per state" approach `bg_pill_open`/`bg_pill_closed`
  already use).
- `network/Models.kt` — `StatementResult`/`StatementSummary`/`StatementOrder`.
- `network/ApiService.kt` — `getStatement(date)`.
- Entry point: AccountFragment's new "Statement" row (placed right
  after Bank Details — money-related rows grouped together), visible
  to every restaurant (not an owner-only row).
- `AndroidManifest.xml` — activity registered.

**Not done yet:** no Android SDK in this sandbox — not build-verified,
not device-tested. Needs a real build + a device run against a live
backend with Phase 1's migration actually applied before either phase
is marked done per `done.md`'s rules.

**NEXT SESSION:** Phase 3 — Rider App Statement screen, consuming
`rider/statement.php` (already built in Phase 1).

---

**2026-09-09 (session — Deep Plan Phase 3) — Rider App Statement screen built.**

**New:**
- `rider/app/.../ui/statement/StatementActivity.kt` + `StatementOrderAdapter.kt`
  — day-wise delivered-order list (date picker defaults to today),
  summary card (orders delivered, earnings, COD collected, cash held
  now), per-row COD-collected + delivery-earning breakdown.
- `layout/activity_statement.xml`, `layout/item_statement_order.xml`.
- `network/Models.kt` — `RiderStatementResult`/`RiderStatementSummary`/
  `RiderStatementOrder`.
- `network/ApiService.kt` — `getRiderStatement(date)`.
- Entry point: EarningsFragment's new "View Statement" outlined button,
  placed right under "Request Payout".
- `AndroidManifest.xml` — activity registered.

Consumes `rider/statement.php` built in Phase 1 — no backend changes
this session.

**Not done yet:** no Android SDK in this sandbox — not build-verified,
not device-tested, same standing limitation as Phase 2.

**Deep Plan status after this session:** Phases 1-3 (backend + both
Statement screens) code-complete, none device-verified. Remaining:
Phase 4 (area-wise COD hold limit + block), Phase 5 (Pay COD QR +
auto-verify), Phase 6 (rider deposit history), Phase 7 (admin Cash
Flow dashboard).

**NEXT SESSION:** Phase 4 — area-wise rider COD cash-hold limit +
block enforcement (backend: new area-limit table/admin screen +
dispatch.php block, mirroring restaurant_due_limit's existing pattern;
rider app: persistent "limit reached" banner).

---

**2026-09-09 (session — Deep Plan Phase 4) — Area-wise Rider COD
Cash-Hold Limit + block enforcement built.**

Full detail: `docs/rider/122_Handover_2026-09-09_DeepPlan_Phase4_
AreaRiderCodLimit_Built.md`.

**New:**
- Migration 81 (`area_rider_cod_limits` — one row per service area,
  falls back to the existing platform-wide `rider_cod_settlement_limit`
  setting, same shape `area_cod_rules` migration 35 already
  established for the *separate* customer-COD-eligibility system —
  these two tables/concerns are not the same thing, see the handover
  doc's own "important distinction" note).
- `backend/lib/rider_cod_limit.php` (new) — `get_effective_rider_cod_
  limit()`, walking the area parent chain the same way `cod_rules.php`
  does for a known area_id.
- `backend/lib/dispatch.php`'s `find_eligible_riders()` — the old flat
  `$codLimit = get_setting('rider_cod_settlement_limit', 2000)` check
  is now per-candidate, area-aware, and memoized per area_id within one
  dispatch call.
- `backend/api/v1/rider/me.php` — additive `cod_cash_held`/`cod_limit`/
  `cod_blocked` fields.
- `backend/admin/rider-cod-limits.php` (new) — platform-default editor
  (the first admin UI `rider_cod_settlement_limit` has ever had) +
  per-area override CRUD, gated on `riders_view`/`riders_edit`, added
  to the Operations nav group.
- Rider App: `Models.kt` (additive fields), new
  `drawable/bg_banner_warning.xml` (reusing colors.xml's existing but
  previously-unused `warning_bg`/`warning_fg`), new
  `dashboard_cod_blocked_banner` string, `fragment_home.xml`'s new
  `codBlockedBanner` view, `HomeFragment.kt`'s new
  `renderCodBlockedBanner()` called from the existing
  `refreshFromServer()` — no new network call added, reuses the same
  `/rider/me` response the online-switch bootstrap already fetches.

**Not done yet:** no PHP CLI/MySQL/Android SDK in this sandbox — same
standing limitation as every prior session. Did brace/paren balance +
XML-parse checks as a substitute; migration 81 has not touched a real
DB, `dispatch.php`'s new per-candidate logic has not been exercised
against real rider rows, and the Android side has not compiled. Full
verification checklist is in the handover doc's own closing section —
do not mark Phase 4 done per `done.md`'s rules until that passes.
**Deliberately not touched:** `admin/riders.php`/`rider-settlements.php`
still display the flat platform number, not each rider's effective
area-aware limit — flagged as a worthwhile small follow-up, not part
of this phase's stated scope.

**NEXT SESSION:** Phase 5 — Rider App "Pay COD Amount" button (QR +
auto-verify, reusing the existing UPIPE flow) per the Deep Plan §5.
Two open questions still need the owner's answer first: full-amount-
only deposit vs. partial, and which endpoint path the deposit-initiate
call should live at.

---

## 2026-09-09 (same day) — Phase 5 started: backend + Android data
## layer complete, Android UI screen NOT built. Full detail in
## `docs/rider/123_Handover_2026-09-09_DeepPlan_Phase5_RiderCodDeposit_
## BackendComplete_AndroidPartial.md` — read that file first, this is
## just the short version.

**Owner answered:** partial deposits ARE allowed (not full-amount-only).
The second open question (endpoint path) was never asked — I picked
`backend/api/v1/rider/cod-deposit-{initiate,status,submit-utr}.php`
(matches every other rider endpoint's direct-filename convention, no
`.htaccess` route exists for rider endpoints at all). Flag to the owner
if they'd rather it live elsewhere before building more on top of it.

**Built (backend, believed correct, NOT run against a real DB):**
- `backend/sql/82_migration_rider_cod_deposit.sql` — `payment_
  transactions.order_id` now nullable, new `purpose` enum (
  'customer_order' default | 'rider_cod_deposit') + nullable `rider_id`
  FK; `rider_cod_ledger` gets a new nullable+unique `payment_
  transaction_id` FK for idempotency.
- `backend/lib/rider_ledger.php` — `write_rider_cod_ledger_entry()`/
  `record_rider_settlement()` both gained a backward-compatible
  optional `$paymentTransactionId` param; added `rider_cod_ledger_
  has_payment_transaction()` and `record_rider_cod_deposit_via_upi()`.
- `backend/lib/payment/PaymentService.php` — added `initiateRiderCod
  Deposit()`, `getRiderDepositClientStatus()`, `submitRiderDepositUtr()`,
  private `promoteRiderDepositIfNeeded()`. **Also fixed a real bug**
  while extending this: `adminPendingTransactions()`/`adminDecide()`
  used an inner-join-shaped assumption that every `payment_
  transactions` row has an `orders` row — a deposit row (order_id
  NULL) would have 404'd in `adminDecide()` and been invisible in the
  admin queue. Now `LEFT JOIN`, with `t.rider_id` etc. explicitly
  aliased in `adminDecide()`'s SELECT so `orders.rider_id` (an
  unrelated column — the delivery rider on that order) can't silently
  clobber the deposit's real rider_id in PDO's associative fetch. If
  you touch `adminDecide()` again, keep those aliases.
- Three new endpoints under `backend/api/v1/rider/`: `cod-deposit-
  initiate.php`, `cod-deposit-status.php`, `cod-deposit-submit-utr.php`.
- `backend/admin/payment-pending.php` — now shows rider-deposit rows
  (rider name + "COD Deposit" badge) in the same manual-review queue
  as customer orders; Approve/Reject unchanged, `adminDecide()` itself
  branches internally.

**Built (Android, data layer only — NO SCREEN YET, do not consider
this phase's Android side started in any user-visible sense):**
- `rider/app/build.gradle` — added ZXing (same version customer app
  uses for its own UPI QR).
- `network/Models.kt` — `DepositInitBody/Result`, `DepositStatusResult`,
  `DepositSubmitUtrBody/Result` — deliberately mirror the customer
  app's own UPI models field-for-field, same backend underneath.
- `network/ApiService.kt` — three matching Retrofit methods.

**NOT built — start here next session:**
1. `PayCodDepositActivity.kt` + layout — adapt customer app's
   `UpiPaymentActivity.kt`/`activity_upi_payment.xml` (both already
   read this session). No order-summary section needed (no order
   behind this transaction).
2. A NEW amount-entry step before calling `initiateCodDeposit()` —
   doesn't exist anywhere to copy, since the customer flow's amount is
   fixed by the order total but a COD deposit is partial-amount by
   owner decision. Plain EditText pre-filled with `cod_cash_held`,
   client-capped at that value.
3. "Pay COD Amount" button in `fragment_earnings.xml` next to the
   existing `btnViewStatement`, wired in `EarningsFragment.kt`.
4. New strings + `AndroidManifest.xml` activity registration.
5. Everything is unverified — no PHP CLI/MySQL/Android SDK in this
   sandbox, same standing limitation as every prior session. Full
   verification checklist is in the handover doc's closing section —
   don't mark Phase 5 done per `done.md`'s rules until that passes.

---

## 2026-09-09 (same day, continued) — Phase 5 Android UI found already
## built (PayCodDepositActivity.kt, its layout, EarningsFragment wiring,
## all strings) — only the AndroidManifest.xml registration was
## missing. Fixed that; did a full re-check instead of re-building from
## scratch.

**What was actually missing:** just `<activity
android:name=".ui.earnings.PayCodDepositActivity" android:exported="false" />`
in `rider/app/src/main/AndroidManifest.xml` — added, right after
`RiderOrderDetailActivity`'s entry.

**Verified this session (not previously checked):**
- `PayCodDepositActivity.kt` (329 lines) — two-state single-Activity
  screen (amount entry → QR/poll/UTR), models itself directly on the
  customer app's `UpiPaymentActivity.kt`, adds its own pre-initiate
  amount-entry step (client-capped at `EXTRA_COD_CASH_HELD`, server
  re-validates independently — this class's own kdoc is explicit that
  the client cap is UX only). Correctly treats the status poll as the
  ONLY source of truth for a completed deposit (never a client-side
  assumption) — same spoof-safety rule as the customer flow.
- `activity_pay_cod_deposit.xml` (327 lines) — every view id the
  Activity's Kotlin references (`btnBack`, `amountEntrySection`,
  `codHeldValueText`, `depositAmountLayout`/`depositAmountInput`,
  `btnDepositFullAmount`, `btnGetDepositQr`, `depositInitProgress`,
  `qrSection`, `testModeBanner`, `depositAmountText`, `qrImage`,
  `qrLoadingSpinner`, `expiryText`, `instructionsText`,
  `pollingSpinner`, `statusText`, `utrSection`/`utrInput`,
  `btnSubmitUtr`, `btnCancelDeposit`) is present and spelled exactly
  right — cross-checked id-by-id, no mismatches.
- `fragment_earnings.xml` — has `btnPayCodAmount` right next to the
  existing COD-cash-held card (`codCashHeldPill`/`Value`/`Bar`/
  `LimitNote`), visibility toggled by `renderCodCard()` (only shown
  once `held > 0`).
- `EarningsFragment.kt` — `btnPayCodAmount`'s click handler launches
  `PayCodDepositActivity` with `latestCodCashHeld` (updated every
  `renderCodCard()` call, so it's the freshest value this fragment has
  seen, even though the deposit screen re-validates it server-side
  regardless).
- `strings.xml` — every string both files reference (`cod_pay_amount_
  button`, `cod_deposit_*`, `upi_status_*`, `upi_expiry_format`,
  `upi_utr_invalid`, `upi_qr_content_description`) already exists with
  sensible copy.
- Re-ran XML well-formedness (`AndroidManifest.xml`,
  `activity_pay_cod_deposit.xml`, `fragment_earnings.xml`,
  `strings.xml`) and brace/paren balance on both `.kt` files — all
  clean.

**Phase 5 is now feature-complete end to end** (backend + Android UI),
still with the SAME standing caveat as every phase before it: nothing
has touched a real PHP runtime, MySQL instance, or been compiled by
the Android Gradle/SDK toolchain in this sandbox. Do not mark this
phase "done" per `done.md`'s rules until migration 82 has been run for
real and a live click-through (rider deposits partial amount → auto-
verify or manual UTR + admin approval → `cod_cash_held` decrements by
exactly the deposited amount → ledger idempotency holds on a repeat
poll) has actually been performed. The full checklist is in
`docs/rider/123_Handover_...md`'s closing section.

**NEXT SESSION:** either (a) get this into a real build/test
environment and run that checklist, or, if staying in this sandbox,
Phase 6 — Rider App Deposit Tracking History (new section, can live
inside the existing Statement screen — list of past deposits: date,
amount, status auto-verified/manual/pending, reference; pulls from
`rider_cod_ledger WHERE entry_type = 'settlement_to_admin'`). Phase 7
after that is the Admin Cash Flow overhaul, which explicitly wants
Phases 1-6 done first.

---

## 2026-09-10 — Phase 6 built: Rider Deposit Tracking History
## (backend + Android, "Deposits" tab inside StatementActivity). Full
## detail in `docs/rider/124_Handover_2026-09-10_DeepPlan_Phase6_
## RiderCodDepositHistory_Built_NotVerified.md` — read that file first,
## this is just the short version.

Re-checked the standing sandbox limitation first (still no `php`/
`mysql`/`adb`, `curl` still 403) before building anything.

**Built (backend, believed correct, NOT run against a real DB):**
- `backend/api/v1/rider/cod-deposit-history.php` (new) — reads
  `rider_cod_ledger WHERE entry_type = 'settlement_to_admin'` for the
  authed rider, LEFT JOINs `payment_transactions` on
  `payment_transaction_id` to classify each row: `payment_transaction_id
  IS NULL` (admin's manual "Record Settlement" button) →
  `manual_settlement`; set + `verified_by_admin_id IS NULL` →
  `auto_verified`; set + `verified_by_admin_id IS NOT NULL` →
  `manual_review`. Read-only, capped at last 200 rows, no writes, no
  existing file touched.

**Built (Android — full screen, not just data layer this time):**
- `network/Models.kt` / `network/ApiService.kt` — `RiderDepositHistoryItem`/
  `Result`, `getRiderDepositHistory()`.
- `ui/statement/DepositHistoryAdapter.kt` (new) +
  `res/layout/item_deposit_history.xml` (new) — status pill reuses the
  existing `bg_status_pill` drawable + bg/fg color-pair convention
  (`RiderPayoutAdapter`'s pattern), not a new drawable or raw fill
  color.
- `res/layout/activity_statement.xml` + `ui/statement/StatementActivity.kt`
  (both modified) — added an Orders/Deposits tab toggle inside the
  existing Statement screen (per the deep-plan's own "can live inside
  Statement screen" wording) rather than a new Activity. Tab switch
  swaps the shared `contentList`/`emptyState` between the two
  adapters, hides the date-picker + daily-summary card on the Deposits
  tab (that list isn't date-scoped), and lazy-loads deposit history
  once per screen open.
- `res/values/strings.xml` — 7 new strings for the tab labels, empty/
  error states, and the three status labels.

**Design note flagged to the owner** (full reasoning in the handover
doc): the deep-plan's example statuses included "pending", but a
`rider_cod_ledger` row is only ever written after a deposit is already
confirmed — there's no ledger row for an in-flight deposit to show a
"pending" state for. Current build shows only the three confirmed-
money statuses; an in-flight deposit is a `payment_transactions`
row the rider is polling on `PayCodDepositActivity` (Phase 5), a
different screen. Flagged as an open question rather than guessed at
silently.

**Static-only checks this session** (same standing sandbox limitation
as every phase before it — no live compile): brace/paren balance on
every touched `.kt`/`.php` file, XML well-formedness on every touched
layout/strings file, and every `binding.*` view-id reference manually
cross-checked against its XML — all clean, no mismatches found. **Not**
run against a real PHP/MySQL instance, **not** compiled by Android
Studio/Gradle, **not** click-through tested. Do not mark Phase 6 done
per `done.md`'s rules until that verification checklist (in the
handover doc's closing section) actually passes.

**NEXT SESSION:** either (a) get this into a real build/test
environment and run that checklist, and resolve the "pending" status
open question with the owner, or, staying in this sandbox, Phase 7 —
Admin Cash Flow Page Overhaul (deep-plan §7), which the deep-plan's
own Build Order Recap places last on purpose since it aggregates what
Phases 1-6 already write.

---

## 2026-09-10 (same day, continued) — Phase 7 built: Admin Cash Flow
## Dashboard (new `admin/cash-flow.php`). Full detail in
## `docs/rider/125_Handover_2026-09-10_DeepPlan_Phase7_
## AdminCashFlowDashboard_Built_NotVerified.md` — read that file first,
## this is just the short version. **The Deep Plan's Build Order Recap
## (Phases 1-7) is now fully built end-to-end — no phases remain in
## that plan.**

Re-checked the standing sandbox limitation first (still no `php`/
`mysql`/`adb`) before building anything.

**Built (read-only, no schema/lib changes):**
- `backend/admin/cash-flow.php` (new) — Rider COD Cash section
  (per-rider table: cash held, total collected, total deposited, last
  deposit, over-limit status, sourced from `riders.cod_cash_held` +
  one `GROUP BY rider_id` query over `rider_cod_ledger`) and a
  separately-visible Restaurant Settlement Summary section (payable/
  due totals from `SUM(restaurants.current_due)` split by sign — see
  design note below; paid/received-this-period from
  `restaurant_payments`, optional From/To filter). Gated on
  `payouts_view`, no POST handler — read-only.
- `backend/admin/_layout_head.php` — added a `cash_flow` nav entry
  (finance group, right after `platform_ledger`) and updated the
  `$activeNav` doc-comment enum list.

**Design decision flagged to the owner** (full reasoning in the
handover doc): the deep-plan's own §7 table said the two restaurant
totals should be "SUM `payout_payable` unsettled" / "SUM
`commission_cod` unsettled" — built instead from
`restaurants.current_due` directly (the already-authoritative signed
running balance `settlements.php` itself already sorts by) so this
page can never independently drift from what Settlements shows. If
the owner actually wants period-scoped accrual totals rather than a
running balance, that's a different, additive query — flagged as an
open question, not guessed at.

**Static-only checks this session** (same standing limitation as
every phase before it): brace/paren balance (6/6, 115/115) on
`cash-flow.php`, and every table/column name in its SQL manually
cross-checked against the actual schema/migration files
(`01_schema.sql`, migrations 38/53/82). **Not** run against a real
PHP/MySQL instance — no live query execution, no confirmation the
GROUP BY / JOIN shapes actually return what's expected. Do not mark
Phase 7 done per `done.md`'s rules until that verification checklist
(in the handover doc's closing section) actually passes.

**Also flagged, not fixed this session** (out of scope for a
read-only UI page): grepped and confirmed `record_cod_order_ledger_
entry()` and `record_rider_cod_collected()` **are** now called (from
`backend/admin/orders.php` and `backend/api/v1/rider/orders-
deliver.php`) — but the kdoc comments in `rider-settlements.php`,
`settlements.php`, and `platform-ledger.php` still describe these as
"not wired up yet" / "never called". Stale per recall.md's own rule;
left uncorrected only because fixing three unrelated file kdocs wasn't
this session's task — a quick, low-risk fix for whoever picks this up
next.

**NEXT SESSION:** the Deep Plan (`docs/00_Deep_Plan_Statement_
CODLimit_QRPay_CashFlow_2026-09-09.md`) has no phases left to build.
Either (a) get everything from Phases 1-7 into a real build/test
environment and work through each phase's still-open verification
checklist in order, resolving the open design questions flagged along
the way (T+1 calendar-vs-business days, Phase 6's "pending" status
wording, Phase 7's current_due-vs-raw-sum and created_at-vs-payment_
date questions) with the owner, or (b) staying in this sandbox: fix
the three stale kdocs flagged just above (small, Claude-actionable, no
DB needed), or pick up whatever the owner raises next — recall.md's
"Current Reality" list at the top of this file has other untouched
areas (Production security/payment hardening, selected customer UX
edge cases) if nothing else is raised.

---

## 2026-09-10 (same day, immediate follow-up) — owner asked to merge
## the two "cash flow" pages into one rather than have both. Full
## detail in `docs/rider/126_Handover_2026-09-10_CashFlowPages_
## Merged_NotVerified.md`.

Merged (not deleted) — `cash-flow.php` now has a third section,
**Platform Cash Flow (UPIPE Merchant Account)**, moved in verbatim
from the old standalone `platform-ledger.php` (same totals query,
same reconciliation check, same entries list — logic unchanged, only
relocated). `platform-ledger.php` is now a thin redirect (still
checks login/permission first) to `cash-flow.php`, kept as a file
only so an existing bookmark/link doesn't 404 — query params aren't
forwarded since the two pages' filter param shapes differ.
`_layout_head.php`'s nav now has a single "Cash Flow" entry instead of
two separate finance-group links.

Section 3 reuses the page's existing From/To filter (Section 2's
"Paid this cycle" range) instead of a second redundant date-filter
form, and keeps its own restaurant-dropdown filter
(`pl_restaurant_id`) since that's specific to `platform_ledger`
entries.

**Static-only checks** (same standing sandbox limitation as every
session before this): brace/paren balance on the updated
`cash-flow.php` (9/9, 207/207), manual read-through confirming every
opened `<div>`/`<form>` in the new section closes correctly, and a
grep confirming no other file hardcodes a link to
`platform-ledger.php` besides comments and the now-removed nav entry.
**Not** run against a real PHP/MySQL instance — same standing
limitation as everything else in Phases 1-7.

**NEXT SESSION:** same as the Phase 7 entry above — real-environment
verification is the only work left. No further build-order items
remain in the Deep Plan.

---

## 2026-09-12 — App owner produced `PENDING_FEATURES_PRIORITY_2026-09-12.md`
## after a full 159-doc + code cross-check; item #1 (`otp_length` 4-vs-6
## mismatch) fixed this session.

That doc itself is the authoritative "what's actually still open"
reference from here forward — it explicitly cross-checked every claim
in this file, `PENDING.md`, and `docs/Status.md` against real code and
found stale entries in all three, so treat its P0/P1/P2 ordering as
current truth over anything conflicting said earlier in this file.

**First fix attempt was wrong, caught by the app owner mid-session:**
standardized all five call sites (`customer/rider/restaurant-request-
otp.php`, `payout-bank-details-request-otp.php`, `orders/create.php`)
on `4`, on the assumption that the shared DB row already resolved to 4
with zero live impact. App owner pointed out login OTP is 6 digits and
the Restaurant/Rider apps error below 6. Checked the actual Android
code: `OtpVerifyActivity` in both apps uses six hardcoded
auto-advancing digit boxes (`otpDigit1..otpDigit6`) that block
submission below 6 characters, and the Rider bank-details OTP dialog's
`inputBankOtp` field has `maxLength="6"` — a 4-digit code would have
locked users out of both login and bank-details verification. Reverted
immediately.

**Actual root cause:** login OTP and pickup OTP were reading the SAME
`app_settings` key, `otp_length` — the code-level fallback differed
(6 vs 4) but that's invisible today only because no DB row exists yet
in production for that key; migration 85 seeds it to `4`, which would
break every login/bank-OTP screen the instant that migration actually
runs, since `get_setting()` resolves one value per key regardless of
who's asking.

**Real fix, this session:** split the key.
- `login_otp_length` (new key, default 6) — now read by
  `customer-request-otp.php`, `rider-request-otp.php`,
  `restaurant-request-otp.php`, `payout-bank-details-request-otp.php`.
- `otp_length` (unchanged, default 4) — stays pickup/delivery-only,
  read only by `orders/create.php`, matching `01_schema.sql`'s
  original intent ("Length of delivery OTP").
- New `backend/sql/87_migration_login_otp_length_setting.sql` seeds
  `login_otp_length` = 6 and corrects migration 85's now-stale
  `otp_length` description via `UPDATE` — migration 85's own INSERT is
  left untouched, no rewriting an already-shipped migration's history.

**Lesson for next session, noted here since it's this file's job to
carry that kind of thing forward:** a shared `app_settings` key with
different per-call-site PHP fallbacks is a landmine — it looks
harmless (nothing breaks) right up until someone actually seeds or
sets that key, at which point every reader of it changes at once.
Worth a quick grep (`get_setting('key_name'` across the whole repo)
before ever assuming two call sites of the same setting key are meant
to agree.

**Verification:** static read-through + grep-confirmed check of the
Android OTP-entry layouts/activities. No PHP CLI or MySQL in this
sandbox — migration 87 has not been run against a real DB.

---

## 2026-09-12 (continued) — item #2 attempted: static structural pass, real verification confirmed still blocked

Full detail in `docs/Status.md`'s matching entry. Short version: wrote
a Python brace/paren/bracket/quote-balance checker (structural only,
not real PHP grammar) and ran it across all 256 backend PHP files plus
all 87 SQL migrations. 12 PHP files flagged — every one traced to an
exact line and confirmed a false positive (apostrophes in HTML text,
one JS regex character class), not a real bug. SQL migrations came
back structurally clean, but surfaced one real non-false-positive
issue: **migration numbers 42, 43, and 76 are each double-used (two
files each), and 77 is skipped** — no table-level conflict within
either pair, so not a corruption risk, but a real numbering gap that
needs cleanup before an automated or manual by-number migration run.

This does not move the needle on the actual blocker: no PHP CLI,
MySQL, Docker, or network in this sandbox, confirmed directly this
session. Every real-environment step in item #2 (run migrations for
real, `php -l`, Gradle builds, live click-throughs) remains exactly as
open as before — this pass only ruled out gross structural breakage
and found one genuinely new bookkeeping issue.

**NEXT:** `PENDING_FEATURES_PRIORITY_2026-09-12.md` item #2 — full
build/device/live-DB verification pass. This is flagged in that doc as
the single biggest risk on the platform right now: every session since
roughly mid-August (Rider App, Cash Flow/ledger fixes, wallet
withdrawal, rider payout batching, and more) has shipped on
hand-checked syntax only, never a real compile or query. Scope: run
every pending migration through 86 against the real DB in order;
`php -l` (or a live request) against every touched file; a real Gradle
build for Customer, Restaurant, and Rider; a live click-through of a
COD order end-to-end, a UPI order end-to-end, and a rider through
accept→pickup→deliver→settlement→refund; and
`backfill-cod-payout-payable.php --dry-run` then for real. Item #3
(security hardening — SSL pinning, HMAC signing, rate limiting, Play
Integrity, root/debugger detection) and item #4 (rider fraud/abuse
controls — impossible-speed detection, coordinate-jump detection,
stale-GPS detection, idempotency on order-state endpoints) are next
after that, per the doc's stated ordering.

---

## 2026-09-16 — Item #19 (Customer app Search: history + Discover
## pre-search state) — DONE. Android-only, no backend changes. Full
## detail in `docs/153_Handover_2026-09-16_Item19_SearchHistory_
## DiscoverPanel_Built.md`.

New `SearchHistoryManager.kt` (SharedPreferences, same pattern as
`VegModeManager`) + a new `discoverPanel` overlay in `activity_home.xml`
shown on empty-focused search (Recent Searches chips, Popular Cuisines
chips reusing the existing category list, Trending Near You reusing
`home/popular-items.php`/`PopularItemsAdapter` verbatim — no new
backend endpoint needed for any of it). `PENDING_FEATURES_PRIORITY_
2026-09-12.md` item #19 marked DONE.

**Not build/device-verified** — same standing sandbox limitation (no
Android SDK here). Static checks only (brace/bracket balance, XML
well-formedness, 8-way binding-id cross-check) — see the handover doc's
own verification section for the full not-yet-done device checklist.

**NEXT SESSION:** item #20 (Restaurant menu two-way category
chip/scroll sync), #21 (Admin category icon upload/picker), or #22
(Restaurant app menu item bestseller/spicy/kids-choice/discount toggles)
— all independent, see `PENDING_FEATURES_PRIORITY_2026-09-12.md` for
full detail on each.

---

## 2026-09-16 — Item #21 (Admin panel category icon upload + picker) —
## DONE. Full detail in `docs/154_Handover_2026-09-16_Item21_
## CategoryIconUpload_Picker_Built.md`.

`backend/admin/categories.php` now offers three mutually-exclusive icon
inputs (13-icon bundled curated SVG picker, real file upload —
finfo-sniffed JPG/PNG/WEBP/SVG, 2MB cap, same pattern as `expenses.php`'s
receipt upload — or the original pasted-URL field), plus a "Remove icon"
checkbox. No schema change, same `icon_url` column either way.

**Found and fixed a real latent bug while building this**: customer
app's `FoodCategoryAdapter.kt` was passing `icon_url` straight to Coil
with no base-URL resolution — worked by accident only because every
category icon so far has been a pasted absolute URL. A relative upload
path (which this item introduces) would have silently failed to load —
same bug class `PromoBannerAdapter.kt` was already fixed for. Fixed the
same way. `PENDING_FEATURES_PRIORITY_2026-09-12.md` item #21 marked
DONE.

**Not build/device-verified** — same standing sandbox limitation (no
PHP/MySQL/Android SDK here). Static checks only (brace/bracket balance,
PHP tag-count cross-check, full manual read-through) — see the handover
doc's own verification section for the full not-yet-done live-check
list.

**NEXT SESSION:** item #20 (Restaurant menu two-way category
chip/scroll sync) or #22 (Restaurant app menu item bestseller/spicy/
kids-choice/discount toggles) — both independent, see
`PENDING_FEATURES_PRIORITY_2026-09-12.md` for full detail on each.

---

## 2026-09-19 — Item #22 investigation: this doc's own premise was wrong, paused for an app-owner decision (no code written)

Started item #22 (restaurant app bestseller/spicy/kids-choice/discount
toggles) per doc 154's "next up" note. `PENDING_FEATURES_PRIORITY_
2026-09-12.md` claimed the backend already accepted these 4 fields and
only the Android UI was missing — checked before coding, and that's
false: `menu-items-create.php`'s own docblock says these fields
"aren't settable here," the INSERT hardcodes 0/0/0, and
`menu-items-update.php` has no handling for any of the 4 keys at all.
Neither is modeled as settable in `Models.kt` either.

**Bigger finding:** `crons/auto-update-bestseller-discount.php` — the
only thing that writes these 4 columns today — is a documented demo/
test placeholder that resets all 4 to 0 and randomly reassigns them
on every run. Adding restaurant-side manual controls without touching
this cron means the next cron run silently wipes every restaurant's
manual choice. This is a real design conflict, not just missing UI —
needs an app-owner decision (keep the cron and exclude manually-set
items from it, or retire its per-item steps once real controls ship)
before any code is written. Full detail and the corrected item #22
write-up: `PENDING_FEATURES_PRIORITY_2026-09-12.md` item #22, and
`docs/155_Handover_2026-09-19_Item22_BackendClaimWasWrong_PausedForDecision.md`.

**NEXT SESSION (once the app owner answers the cron question):**
implement item #22 per the corrected scope in the priority doc, or —
if the app owner would rather skip it for now — move to item #20
(Restaurant menu two-way category chip/scroll sync), the only other
fully-independent item left in the batch.

---

## 2026-09-19 (continued, same day) — Item #22 built: bestseller/spicy/
## kids-choice/discount controls, cron conflict resolved

App owner's decision on doc 155's open question: **retire the demo
cron's per-item steps now that real controls are shipping.** Built
same session — full detail in `docs/156_Handover_2026-09-19_Item22_
BestsellerSpicyKidsDiscountControls_Built.md`.

Short version: `menu-items-create.php`/`menu-items-update.php` now
accept and persist `is_bestseller`/`is_spicy`/`is_kids_choice`/
`discount_percent` (discount clamped 0-90). `Models.kt` gained these on
the create/update bodies, plus `isSpicy`/`isKidsChoice` on the read
`MenuItem` model (didn't exist there at all before).
`MenuFragment.kt`'s add/edit dialog gained 3 switches + 1 discount
field, pre-filled on edit. `auto-update-bestseller-discount.php`'s
per-item steps (bestseller ranking, discount, spicy, kids-choice) were
deleted entirely; its offer-seeding and restaurant-tag steps were kept
(both additive, no conflict). `PENDING_FEATURES_PRIORITY_2026-09-12.md`
item #22 marked DONE.

**Not build/device-verified** — same standing sandbox limitation (no
PHP/MySQL/Android SDK/Gradle here). Static checks only (brace/bracket
balance, PHP tag-count cross-check, XML well-formedness, view-ID
cross-check against the layout, Gson-null-handling check) — see the
handover doc's own verification section for the full not-yet-done
live-check list.

**NEXT SESSION:** item #20 (Restaurant menu two-way category
chip/scroll sync) — the only item left in this batch with no
dependency on anything built so far.

---

## 2026-09-19 (continued, same day) — Offer-strip seeding also removed
## from the cron, per app owner's follow-up

After item #22's build, app owner asked what the cron's offer-seeding
step actually did — it inserted fake "60% OFF up to ₹120"-style
placeholder text (no real discount behind it) into `restaurant_offers`
for any restaurant with zero rows there, purely to make a cosmetic strip
on the restaurant page show something. Confirmed no admin/restaurant
screen writes real content into that table — this cron was the only
thing that ever did. Decision: remove the seeding rather than keep
showing fake text indefinitely; the strip now stays empty until a real
control exists for it. Confirmed this is unrelated to the actual
working coupon-based offers engine (`offers-create.php`/`-list.php`/
`-update.php`, writes to the separate `promo_offers` table) — untouched.

`auto-update-bestseller-discount.php` rewritten again — only the
"Frequently reordered"/"No packaging charges" restaurant-tags step
remains (renumbered Step 1). Docblock rewritten to document both
retirements. Filename kept as-is (not renamed) so any existing external
pinger/bookmark hitting this URL doesn't break.

`PENDING_FEATURES_PRIORITY_2026-09-12.md` item #22 write-up updated
with this follow-up.

**NEXT SESSION:** item #20 (Restaurant menu two-way category
chip/scroll sync) — the only item left in this batch with no
dependency on anything built so far.

---

## 2026-09-19 (continued, same day) — Item #27: real restaurant offers
## now feed the customer-facing offer strip, animated ticker for
## multiple offers

Third piece of today's item #22 thread. After the demo cron's fake
offer-strip text was retired (previous entry), app owner asked to make
a restaurant's own real, created offers show there instead, with a
proper animation cycling through them when there's more than one. Full
detail: `docs/158_Handover_2026-09-19_Item27_RealOfferStripAnimatedTicker_Built.md`
(and `docs/157_Handover_2026-09-19_OfferStripSeedingRemoved.md` for the
offer-seeding retirement this built on top of).

Short version: new `get_offer_strip_for_restaurant()` in
`lib/offers.php` reads real `promo_offers` (date/time/customer eligible,
including `free_delivery`/`coupon_based` unlike the item-badge path),
called from `menu.php` in place of the retired `restaurant_offers`
table query — same `{id, title, description}` response shape, zero
breaking changes downstream. Added a `free_delivery` case to
`offer_badge_label()` (previously unreached). Customer app: new
`OfferStripCarouselView` (TextSwitcher + fade/slide ticker animation,
same lifecycle/interval convention as `RestaurantBannerCarouselView`)
replaces the old static "N offers" TextView in
`activity_restaurant_detail.xml`; `RestaurantDetailActivity.kt` now
feeds it each offer's own title/description line.
`PENDING_FEATURES_PRIORITY_2026-09-12.md` — new item #27, marked DONE.

**Not build/device-verified** — same standing sandbox limitation.
`OffersBottomSheetFragment` (the full-list view the strip opens on tap)
was NOT opened/re-checked this session — untouched, shape-compatible,
but worth a real look next time something touches that fragment.

**NEXT SESSION:** item #20 (Restaurant menu two-way category
chip/scroll sync) — the only item left in the original batch with no
dependency on anything built across today's sessions.

---

## 2026-09-19 (continued, same day) — Item #28: "No packaging charges"
## tag made real (restaurant-controlled), replacing random cron
## assignment

Fourth piece of today's item #22 thread. Checked before building: the
platform's packing charge (`packing_charge_flat`) is a single
platform-wide setting, applied identically to every restaurant — no
per-restaurant packaging-fee concept existed anywhere, so the
`no_packaging_charges` tag had nothing real to attach to. App owner
picked the bigger of two offered options: a restaurant can now decide
whether it absorbs the platform's packing charge itself instead of
passing it to its own customers. Full detail:
`docs/159_Handover_2026-09-19_Item28_RealPackagingWaiverTag_Built.md`.

Short version: migration 95 adds `restaurants.waives_packing_charge`
(default 0, no restaurant's checkout changes on its own).
`lib/orders.php`'s `price_cart()` zeroes `packing_charge` when set —
the one, single computation site for this fee, confirmed by grep.
`profile-update.php` accepts the new field and, cleverly, keeps it in
sync by writing/removing the restaurant's own `restaurant_tag_map` row
for `no_packaging_charges` — meaning **zero changes needed** to any of
the 4 real tag-read sites (`list.php`, `menu.php`, `search.php`,
`category-items.php`), since they already just JOIN that table however
the mapping got there. Restaurant app: new switch in Edit Profile
("Free packaging for customers"). Customer app: **no changes at all** —
existing tag-chip rendering is already generic.
`PENDING_FEATURES_PRIORITY_2026-09-12.md` — new item #28, marked DONE.

`frequently_reordered` (the cron's other remaining random tag) was
explicitly NOT touched — only packaging was asked about this round.

**Not build/device-verified** — same standing sandbox limitation all
four of today's sessions have had (no PHP/MySQL/Android SDK/Gradle
here).

**NEXT SESSION:** item #20 (Restaurant menu two-way category
chip/scroll sync) — the only item left in the original batch with no
dependency on anything built across today's four sessions.

---

## 2026-09-20 — Item #20: Restaurant menu two-way category chip/scroll sync
## built (Customer app only)

Picked up per the "NEXT SESSION" line of the last four 2026-09-19 entries.
Full detail: `docs/160_Handover_2026-09-20_Item20_MenuCategoryChipScrollSync_Built.md`.

Reading `activity_restaurant_detail.xml` before coding surfaced two things
the priority doc didn't say, either of which would have made a listener-only
fix silently useless: the chip row sits INSIDE the `NestedScrollView` (so it
scrolls off-screen and a highlight on it is invisible), and `isChecked` had
no visible look at all (flat `surface` background forced over Material's
checked tint + identical stroke on every chip).

Short version: 3 new checked-state color selectors
(`chip_bg/text/stroke_menu_tab.xml`, built only from existing colors); a
pinned duplicate chip row in the layout (`categoryTabsPinnedScroll`,
gone by default, sibling drawn over the scroller); in
`RestaurantDetailActivity.kt` a single `setActiveCategory()` that every path
(chip tap, Menu-FAB pick, scroll) funnels through, a cached
`categoryOffsets` array + binary search so the scroll listener never touches
views per frame, `centerChipInRow()` to keep the active chip on screen, and
a mute (`isProgrammaticJump`, 350ms settle) so a tap-triggered smooth scroll
doesn't flicker the highlight through intermediate categories. Listener
registered once in `onCreate`. Tap->scroll->listener arithmetic was
simulated (incl. tiny-category and near-boundary edge cases), not just
eyeballed: a tapped chip always resolves to itself.

Chip *reorderability* (the priority doc's open question) was NOT asked and
NOT built; order stays `sort_order`-driven server-side.

**Not build/device-verified** — same standing sandbox limitation. In
particular `Chip.chipBackgroundColor`/`chipStrokeColor`/`isCheckedIconVisible`
as Kotlin property syntax against Material 1.11.0 is believed right but has
not been compiled; `CATEGORY_PROBE_SLOP_PX` (24) and `JUMP_SETTLE_MS` (350)
are chosen values, not measured ones.

**NEXT SESSION:** the original batch has no remaining no-dependency items.
Open threads, none started: item #18 part 2 (cart upsell on the item-detail
page, deferred by owner), the `frequently_reordered` tag (still
cron-randomised), #16/#23/#24/#25 (each needs an owner decision), #26, and —
still the biggest platform risk — #2, real build/device/live-DB
verification.

---

## 2026-09-20 (continued, same day) — Item #18 part 2: item-detail-page
## upsell row built (Customer app only)

After docs/160 the original batch had no no-dependency items left; this was
the only remaining thread that was fully specced and needed no owner decision
(docs/152 deferred it by the owner's own choice, noting endpoint + model were
reusable as-is). Full detail:
`docs/161_Handover_2026-09-20_Item18Part2_ItemDetailUpsellRow_Built.md`.

Short version: `fragment_item_detail.xml` gets the same "Add more from this
restaurant" row as the cart sheet (reusing `suggested-items.php`,
`CartSuggestionAdapter`, `item_cart_suggestion.xml` unchanged), below the qty
stepper inside the scroll content. Differs from the cart placement: excludes
the VIEWED dish too, and tapping "+" adds to the cart WITHOUT dismissing the
sheet or disturbing in-progress add-ons/qty/note, then drops the suggestion
from the row locally.

Two real bugs caught before shipping: (1) `tools:` namespace not declared on
that layout's root -> would have failed the build (caught by the XML
well-formedness check failing); (2) every host's `onAdded` refreshes only the
dish that opened the sheet, so a suggestion would have left its own ADD button
on the menu behind the sheet stuck on ADD -> added opt-in
`onOtherItemAdded(itemId)` on the fragment, wired in `RestaurantDetailActivity`
(the one host that can refresh an arbitrary row by id). Home/Search/Offers
don't set it: cosmetic lag on a card behind the sheet until its next rebind,
self-correcting, cart data correct.

**Not build/device-verified** — same standing sandbox limitation.

**NEXT SESSION:** nothing left that's both fully specced and decision-free.
Open: #2 (real build/device/live-DB verification — docs/160 + docs/161 each
carry a device checklist to run together), `frequently_reordered` tag, #25
dark mode (mechanical but large), and #16/#23/#24/#26 (each needs an owner
decision first).

---

## 2026-09-20 (continued) — FIRST REAL CI BUILD: Restaurant + Rider green,
## Customer had 1 error (fixed)

App owner uploaded GitHub Actions logs (`build-apks.yml`, run 04:54 UTC).
Restaurant: BUILD SUCCESSFUL. Rider: BUILD SUCCESSFUL. Customer: BUILD FAILED,
one error — `RestaurantCartAdapter.kt:132 Unresolved reference: toMenuItem`.
Cause: missing `import com.anydrop.food.network.toMenuItem` in a file written
2026-09-16 (item #18 cart placement), NOT in this session's edits. Fixed with
one import line; swept all 8 `.toMenuItem()` callers, all resolve. Full detail:
`docs/162_Handover_2026-09-20_FirstRealCIBuild_CustomerImportFix.md`.

Proven: resource merge/processing passed, so item #20's 3 color selectors and
both edited layouts are valid. NOT proven: any Kotlin (compile failed, and
Kotlin reports errors in phases, so no further errors != compiles). Still no
compiled precedent for `chipBackgroundColor`/`chipStrokeColor`/
`isCheckedIconVisible` property syntax in RestaurantDetailActivity — fallback
is the explicit setters if the next build rejects them.

Lesson: brace-balance / XML / "symbol exists somewhere" checks all passed and a
real compiler still found a bug in seconds — they catch typos, not import or
scoping errors. Treat unbuilt work as unverified until CI is green.

**NEXT SESSION:** push the fix, re-run CI, send the new logs. Device
checklists (docs/160, 161) only after all three apps are green.
- [stated] 2026-09-21 (doc 163): Audited PENDING_FEATURES_PRIORITY_2026-09-12.md against actual code — found item #4 (rider location fraud detection) was marked DONE but migration 89 never existed (crons/cleanup-rider-locations.php referenced a nonexistent `is_flagged` column since it was written; location.php had zero detection code). Built the real migration 89 (rider_locations.is_flagged/flag_reason + index + 4 app_settings thresholds), new lib/rider_location_flags.php (pure impossible_speed/large_jump decision, verified via Python port against 9 edge cases — all passed), wired into location.php (fail-safe: falls back to a plain insert if migration hasn't run yet), admin/rider-detail.php now shows flags (same fail-safe pattern), cleanup cron keeps flagged rows 30 days vs 48 hours for unflagged. None run/tested — no PHP CLI/MySQL in sandbox, balance-checked only. Also used this session to write up 8 previously-undocumented pieces of work from recent chat sessions that had no handover doc: rider resend-OTP channel choice (email/notification, both delivery+pickup), bulk_force_deliver_ready_and_ofd_orders.php one-time script, migrations 88-95 combined convenience file (now stale re: 89, needs regenerating), restaurant new-order-alert dedup fix (root cause: orders-list pagination only fetched page 1, fixed via per_page=50 + known-IDs union instead of overwrite), "still finding a rider" notification silenced (new silent_status_updates_v1 channel), customer notification trimming (7→5 statuses, Out for delivery now fires at rider-accept not pickup), new dedicated full-screen TrackOrderActivity (map extracted out of OrderStatusActivity's inline card), and dark mode (values-night/colors.xml, DayNight theme, Profile theme picker) — full detail in doc 163, all still gapped from PENDING_FEATURES_PRIORITY.md and recall.md proper. Next priorities unchanged: #23 cashback, #24 Google login, #26 restaurant payout — all need app-owner decisions before code can start; #16 support AI blocked on provider choice.
- [stated] 2026-09-22 (doc 164): Built item #23 (Manual Cashback Grants) per app-owner's explicit answers — no automatic % rule, admin manually sets amount AND release delay per grant/order, money credits to wallet only after that delay (past the return/cancel window). New migration 96 (order_cashback_grants table: customer_id, nullable order_id, amount, reason, status pending/released/reversed, release_at, released_txn_id FK to wallet_transactions, reuses wallets_manage permission). New lib/cashback.php (grant_cashback/reverse_cashback_grant/release_due_cashback_grants — latter calls lib/wallet.php's existing credit_wallet() one grant at a time so one failure doesn't roll back the batch). New crons/release-cashback.php, registered in crons/README.md. admin/orders.php order-detail modal gained a Cashback section (list + reverse for pending + grant form), gated on wallets_manage separately from the page's own orders_manage gate. Balance-checked clean, credit_wallet() signature/return shape re-verified against lib/wallet.php directly. None run — migration 96 + live click-through still needed. Next: #24 Google login and #26 restaurant payout both still need app-owner decisions before code starts; #16 support AI blocked on provider choice.
- [stated] 2026-09-22 (doc 165): Built item #26 (Restaurant Self-Service Payout Requests) per app-owner's explicit decision — FREEZE model, same as the rider payout flow (amount fixed at request time, doesn't change even if current_due moves before approval/completion). Mechanically different from the rider flow though: restaurants have no earnings_balance column, so request time only snapshots current_due into `amount` (no ledger write); actual money only moves at COMPLETE time via the existing lib/ledger.php record_settlement() (direction=admin_to_restaurant) — same write path admin/settlements.php's manual Pay Now already uses, not a new ledger writer. New migration 97 (restaurant_payout_requests table, new restaurant_payouts_view/manage permissions auto-granted to existing payouts_manage/view roles, restaurant_payout_min_amount setting). New lib/restaurant_payout.php (request/approve/complete/reject + eligibility check). New admin/restaurant-payouts.php (simpler than rider-payouts.php — no processing step, no batch pay, since restaurant settlements never had either). New backend/api/v1/restaurant/payout.php (POST takes empty body — amount/bank details are both server-derived, never user-supplied, unlike the rider endpoint). Restaurant Android app: new PayoutRequestActivity + layout + row item, new AccountFragment row after Statement, new ApiService/Models entries, manifest registered. Balance-checked clean; record_settlement() signature and restaurant_bank_details/admin_permissions/admin_role_permissions schemas re-verified directly against the live dump before writing the migration (caught two mistakes pre-finalization: admin_permissions' column is `module` not `category`, and admin_role_permissions grants needed INSERT IGNORE not ON DUPLICATE KEY UPDATE, matching this codebase's own convention). All Android layout IDs cross-checked against Kotlin usage — clean. None run — migration 97 + live click-through still needed. Next: #24 Google login still needs a decision to start; #16 support AI blocked on provider choice.
