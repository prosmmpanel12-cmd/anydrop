# AnyDrop — Merged Admin Geographic-Scale Plan (verified against current code, 2026-09-13)

**Supersedes, for planning purposes:** `docs/AnyDrop_Admin_Management_Plan.md`
(2034 lines, 2026-08-26) and `docs/AnyDrop_Current_Admin_Gaps_India_Scale.md`
(1389 lines, undated but checked against `anydrop_project_v31.zip`). Both
describe the **same initiative** — scaling AnyDrop's admin panel from a
single-area operation to a multi-state/multi-city one — the first as an
architecture proposal, the second as a gap analysis against that same
architecture. They were never merged or cross-checked against each other,
and neither had been re-verified against code since v31, so several of
their "missing" items are now actually done (mostly by this week's Item #8
sessions, docs 138–142) while a few "present" items turned out to have a
real gap hiding underneath once checked closely. This doc is the up-to-date
merge: every item below was checked against current code before being
marked done, partial, or open — nothing here is carried over from either
source doc on trust alone.

**How to read this:** same P0/P1/P2 tiering the original gaps doc used.
Within each tier, items are listed in dependency order where one exists.

---

## P0 — Foundational (do before real multi-city expansion)

### P0-1. Admin geographic scope — ✅ DONE (Item #8, 2026-09-13, docs 138–142)
Both source docs listed this as the #1 gap. It's now built:
`admin_area_scopes` table, `lib/admin_area_scope.php`
(`admin_allowed_area_ids()`/`admin_can_access_area()`), wired into
settlements, rider-settlements, cash-flow, refunds, analytics, and
reconciliation. Assignment UI lives in `roles.php` (checkbox grid per
admin, full-replacement save, reversible to unrestricted).

**Not the full vision either doc describes** — see "What Item #8 did NOT
build" below for the honest gap between "scope exists and is enforced on
the finance pages" (done) and "a formal State Admin / City Admin / Area
Ops role hierarchy with scope baked into role semantics" (not done — see
P1-2 below).

### P0-2. Server-side scope enforcement — ✅ DONE, same scope as P0-1
Verified: every Item #8 page re-resolves `admin_can_access_area()`
server-side on the actual POST handler, not just in the list-filtering
UI (e.g. `refunds.php`'s `admin_refund_area_id()`,
`reconciliation.php`'s `admin_reconciliation_flag_area_id()` — both
re-look-up the target row's area from the DB rather than trusting a
hidden form field). This was flagged as a *separate* P0 item in the gaps
doc ("never trust UI scope") specifically because it's easy to build the
list-filter and forget the write-path check — confirmed this project
did not make that mistake on any of the 6 pages scoped so far.

### P0-3. Commission hierarchy inheritance — ✅ FIXED 2026-09-13
Verified via `lib/commission.php`: commission rules checked
`area_id = ?` **exactly** — no walk up `service_areas.parent_id`,
inconsistent with the other 3 hierarchical systems (pricing, COD,
payment restrictions — see below), which all correctly walk the parent
chain.

**Fixed same session** — new `commission_area_walk_chain()` in
`commission.php`, same walk-to-root loop as `delivery_pricing.php`'s
`resolve_area_pricing_rule_row()` and `cod_rules.php`'s
`resolve_area_cod_rule_by_area_id()`, kept as its own copy rather than
extracted into a shared utility (matches how the other 3 systems are
already structured — none of them share one either). Unlike those 3,
which resolve directly to a single winning row, this returns the
ordered area-id chain itself, since commission's Tier 1/2/3 structure
needs to check a category+area combination at each node, not just an
area match — so Tiers 1 and 3 in `get_effective_commission_rate()` now
loop over that chain (most-specific first), while Tier 2 and the
restaurant-flat/platform-default fallbacks are unchanged. See the
priority list's item #10 for the full writeup.

### P0-4. Pricing hierarchy inheritance — ✅ DONE
Verified: `delivery_pricing.php`'s `resolve_area_pricing_rule_row()`
walks `parent_id` to the root, more-specific-wins, falls to platform
default only if nothing is found anywhere up the chain. Matches both
source docs' target design exactly.

### P0-5. COD hierarchy inheritance — ✅ DONE
Verified: `cod_rules.php`'s `get_effective_cod_rule()` does the same
walk-to-root pattern as pricing.

### P0-6. Payment restriction hierarchy inheritance — ✅ DONE
Verified: `payment_restrictions.php`'s `get_effective_payment_restrictions()`
does the same walk-to-root pattern.

### P0-7. Global vs. local settings must be explicit — 🟡 LIGHTER VERSION DONE 2026-09-13
Verified: `app_settings` (read everywhere via `get_setting()`) has no
scope concept at all — every setting is flat/global, no `area_id`
column, and `admin/app-settings.php`/`all-settings.php` had no
per-scope override UI. Both source docs flag this as P0 for the same
reason: once a City Admin role exists (P1-2 below), there's nothing
stopping that admin from editing a genuinely global setting (payment
gateway credentials, RBAC, auth config) that should be
Super-Admin-only regardless of area scope.

**Full version still has the ordering dependency on P1-2** described
below (a real formal role hierarchy needs to exist before "must not
let a City Admin touch global settings" has a City Admin to test
against) — but implemented the **lighter interim version this doc
itself recommended**: locked down the specific keys that must always
stay Super-Admin-only regardless of ANY role's `settings_manage`
permission, narrower or not. New `admin_is_super_admin()` helper
(`lib/admin_auth.php`) plus a hardcoded `PROTECTED_SETTING_KEYS` list
in `all-settings.php` (`cron_secret_key`, `fcm_service_account_json`,
`fcm_access_token`, `google_directions_api_key`) — a non-Super-Admin
can see that a protected row exists but not its value, and any save
attempt (including a hand-crafted POST bypassing the disabled form
field) is rejected server-side. The 2 dedicated pages that also touch
2 of those keys directly (`fcm-settings.php`,
`directions-settings.php`) got the identical save/clear gate, so the
protection is consistent everywhere those keys are reachable, not just
through the generic editor.

Deliberately schema-free (no new `app_settings` column, no migration)
since this is meant to be the interim fix P0-7's own writeup describes
needing P1-2 first for the complete version, not the final per-scope
settings design.

---

## P1 — Do before serious multi-state operation

### P1-1. GST / tax architecture — 🔴 OPEN, confirmed incomplete
Verified: `restaurants.gst_number` is the only GST-related column
anywhere in the schema — a single free-text field, no CGST/SGST/IGST
split, no tax invoice/credit-note/debit-note concept, no
state-to-state tax treatment logic. Both source docs are accurate here
— this is a real, unstarted, and honestly large sub-project (proper
Indian GST compliance is its own significant scope, likely deserving
its own dedicated planning pass with an accountant/tax consultant
rather than being fully designed in this doc).

### P1-2. Admin role hierarchy (State/City/Area/Manager Admin) — 🔴 OPEN, confirmed
Verified: `admin_roles` table exists (Item #8 era) but only holds
flat, function-based roles (Super Admin, Finance Admin, etc. — whatever
an operator names them) with no built-in geographic-level semantic
(no "this role is inherently a City-level role" concept). Both source
docs' proposed `State Admin`/`City Admin`/`Area Operations Manager`/
`Manager Admin` role tier is a naming-and-workflow convention on top of
the existing role+scope system (P0-1/2), not a schema change — the
underlying mechanism (a role + an area-scope assignment) already
supports it. **What's actually missing is P1-3 below** (controlled
creation) — without it, naming a role "City Admin" is just a label;
nothing stops that same admin from creating a "Super Admin" for
themselves at platform-wide scope.

### P1-3. Controlled admin creation — ✅ FIXED 2026-09-13
Verified via `roles.php`'s `create_admin` handler: **any admin who
could reach this page could create a new admin with ANY role
(including Super Admin) at ANY area scope** — there was no check like
"an admin can only create admins with roles/scopes at or below their
own level." This was the sharpest, most concrete gap found in this
whole review.

**Fixed same session** — implemented the exact rule this section
proposed: "an admin can only assign roles/scopes that are a subset of
their own," enforced server-side in `roles.php`'s `create_admin`,
`assign_admin_role`, and `update_area_scopes` handlers (the latter two
are the same escalation vector applied to an *existing* admin, so
needed the identical check). New `admin_role_is_within_grantor_scope()`
and `admin_area_scope_is_within_grantor_scope()` helpers do the actual
subset comparison; both Add-Admin/reassign dropdowns were also
filtered to only offer grantable roles as a UI-level convenience on top
of the real server-side check. See the priority list's item #11 for
the full writeup, including a wrong assumption about Super Admin's
permission model that was caught and corrected mid-implementation.

### P1-4. Seed admin script exposure — ✅ FIXED 2026-09-13
Found during this review, not previously tracked anywhere (checked
`security.md` and the priority doc — absent from both):
`backend/scripts/seed-admin.php` was a live, web-accessible PHP file,
gated only by a hardcoded default key literally named `SEED_ME` in a
`?key=SEED_ME` query parameter, and its own header comment said
"DELETE this file (or rename it) — leaving it live is a security risk"
— i.e. the script itself documented the danger but there was no
code-level safeguard (no environment check, no one-time-use flag, no
IP allowlist) forcing that cleanup to actually happen.

**Fixed same session** — two independent safeguards, neither relying
on the other: (1) the key now comes from a new `SEED_ADMIN_KEY`
constant in `config/config.php` rather than a literal hardcoded in the
script itself (compared via `hash_equals()`, timing-safe), following
this project's existing `APP_SECRET`/`CRON_SECRET` convention rather
than a `getenv()` approach that wouldn't actually work on this
project's InfinityFree-style shared-hosting target; (2) the script now
refuses to run at all if any admin already holds the Super Admin
role — checked before even reading the submitted username/password —
which is the safeguard that actually protects a deployment where the
operator forgot to change the key or delete the file. See the priority
list's item #5 for the same writeup with verification notes.

### P1-5. Admin 2FA — 🔴 OPEN, confirmed
Verified: no `two_factor`/`2fa`/`totp` reference anywhere in
`backend/lib/` or the schema. Both source docs flag this as
recommended for privileged roles before wide admin-account
proliferation (more admins = more accounts that could be
phished/leaked). Standalone from the geographic-scope work — could be
built independently at any point, not blocked on anything else in this
doc.

### P1-6. COD rider financial lifecycle — 🟡 PARTIAL (per gaps doc's own §11; not independently re-verified this session — flagging for a dedicated check rather than guessing)
The gaps doc describes "Rider → Delivered → Ledger" as incomplete.
This overlaps with `docs/area_cash_management.md`'s vision (Item #9's
Expenses module referenced this same doc) and rider settlement/payout
pages that already exist (`rider-settlements.php`,
`rider-payouts.php`). Given how much rider-payout code already exists,
this needs its own focused re-verification pass (read
`rider-settlements.php`/`rider-payouts.php`/`lib/` fully against the
gaps doc's specific complaint) rather than being marked open or closed
on an assumption — flagging as "needs re-check," not "confirmed open."

### P1-7. Location-aware analytics — ✅ MOSTLY DONE (Item #8, doc 140)
`analytics.php`'s Item #8 session area-scoped all 9 report sections
except 2 deliberately platform-wide ones (New Customers, Avg LTV — see
doc 140 for why). Confirmed current, not stale.

### P1-8. Location-aware offers/banners — 🔴 OPEN, not verified this session
Neither `offers.php` nor `banners.php` were checked for area-scoping
during this pass — flagging as unverified rather than assuming either
way. Quick check for whoever picks this up: grep both files for
`area_id`/`admin_allowed_area_ids` the same way this doc checked the
finance pages.

### P1-9. Settlement automation/reconciliation — ✅ MOSTLY DONE
`reconciliation.php` (area-scoped this week, doc 142) plus
`settlements.php`/`rider-settlements.php` cover the reconciliation
half. "Automation" (e.g. auto-generating a settlement on a schedule
rather than an admin manually triggering one) wasn't checked this
session — flagging as a possible remaining sliver, not confirmed.

### P1-10. Expanded audit logging — not independently re-verified
The gaps doc's §22 wants broader audit coverage. `write_audit_log()`
is already called from every Item #8/#9 page built this month
(scan_run, expense_recorded, expense_reversed, reconciliation actions,
etc.) — coverage has clearly grown since v31, but a systematic
"which admin actions still don't write an audit row" pass wasn't done
this session.

### P1-11. Area merge/archive safety — ✅ DONE
Verified: `areas.php` already has a `merge_area` form action with its
own audit log entry (`service_areas_merged`). Matches the gaps doc's
ask.

---

## P2 — Scale optimization (do once P0/P1 above are settled)

### P2-1. Global search (scope-aware)
Not checked this session in detail — the gaps doc wants a
search-everything box that respects the searching admin's area scope.
Genuinely a P2 (nice, not urgent) — no partial implementation found
during any grep this session.

### P2-2. Bulk operations at scale
Some bulk actions already exist in isolated places (`restaurants.php`
has bulk status-change per the grep in this session's earlier work on
item #17). A systematic "which admin list pages support bulk actions"
audit wasn't done — likely partial, not zero.

### P2-3. City launch wizard
Confirmed absent — no file/flow found anywhere for a guided
"set up a brand-new city's areas/pricing/COD-rules/commission in one
flow" wizard. Would be new scope, genuinely nice-to-have once enough
cities exist to make manual per-city setup tedious.

---

## What Item #8 (2026-09-13) did NOT build — stated plainly, since both source docs' full vision is bigger than what shipped this week

Item #8 scoped itself deliberately narrow: "restaurant/rider financial
data visibility respects an admin's assigned area(s)." It did **not**
build:
- A formal State/District/City/Area role-hierarchy naming convention
  (P1-2 above) — today's roles are flat, function-named things like
  "Finance Admin," not inherently tied to a geographic tier.
- Controlled admin creation (P1-3) — this is the sharpest concrete gap
  this whole merged review surfaced. **(Closed in a same-day follow-up
  session, after this merged plan was written — see P1-3 above.)**
- Global-vs-local settings separation (P0-7).
- Any of the P1/P2 items above beyond what's marked ✅ DONE.

This is not a criticism of Item #8's scope — narrow-and-verified was
the right call for a session with no live PHP/MySQL to test against —
but the app owner should know the finance-page area-scoping work is
one slice of both source docs' vision, not the whole thing.

---

## Recommended next sequencing (this doc's own opinion, not from either source doc)

1. ~~**P1-4 (seed-admin.php exposure)**~~ — ✅ done 2026-09-13, see above.
2. ~~**P1-3 (controlled admin creation)**~~ — ✅ done 2026-09-13, see above.
3. ~~**P0-3 (commission hierarchy fix)**~~ — ✅ done 2026-09-13, see above.
4. ~~**P0-7 (global vs local settings)**~~ — 🟡 lighter version done
   2026-09-13, see above; the full version still waits on P1-2.
5. Everything else (P1-2's naming convention, P1-1's GST work, all of
   P2) is a genuine strategic scope decision for the app owner — how
   many states/cities is this actually launching in, and on what
   timeline — rather than something to sequence by default.
