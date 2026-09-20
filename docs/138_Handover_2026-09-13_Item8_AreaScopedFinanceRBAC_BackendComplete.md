# Handover — 2026-09-13 — Item #8, Area-Scoped Admin/Staff RBAC for Finance — backend + admin UI complete

## What this session did

Picked up Item #8 from `PENDING_FEATURES_PRIORITY_2026-09-12.md` (next
in priority order now that doc 137 closed Item #7). Scoped to that
item's own one-line description — "an area manager can only settle
restaurants/riders in their own assigned area" — not the full 63-section
`docs/area_cash_management.md` vision (expenses, drill-down reports,
cash-handover reconciliation, temporary/expiring access, high-risk-action
2FA, etc. are separate pending items or future work, explicitly not
re-scoped into this session).

No Android work involved — this is entirely the PHP admin panel.

## Backend — new

- **`backend/sql/92_migration_admin_area_scopes.sql`** — new
  `admin_area_scopes` table: plain `(admin_id, area_id)` grant rows
  (UNIQUE on the pair, not on `admin_id` alone — one admin can hold
  multiple area grants, doc §44 "Multi-Area Access"). Also seeds a new
  `admin_area_scope_manage` permission (migration 29's existing grid),
  granted to Super Admin automatically. Same idempotent
  CREATE-IF-NOT-EXISTS / INSERT IGNORE pattern as every other migration
  in this repo.
- **`backend/lib/admin_area_scope.php`** (new) — the resolver library,
  parallel in spirit to `lib/rider_cod_limit.php` but walking
  *downward* instead of upward: a scope grant on a `service_areas` node
  covers that node plus every descendant beneath it (a District-level
  grant covers every City/Village and Area under it), since a scope is
  a blanket subtree grant, not a single more-specific override the way
  a COD limit is. Key functions:
  - `admin_allowed_area_ids($db, $adminId)` — returns `null` for an
    unrestricted admin (zero scope rows — this is every existing admin
    today, so nothing about anyone's current access changes just from
    running this migration), or the full expanded id set for a scoped
    admin.
  - `admin_can_access_area($db, $adminId, ?$areaId)` — the actual yes/no
    check. `$areaId = null` (an unassigned restaurant/rider) is DENIED
    for a scoped admin — can't prove an unassigned row is in-scope, so
    it doesn't silently show up for them.
  - `admin_require_area_access($admin, $db, ?$areaId)` — 403-and-exit,
    same page shape as `admin_auth.php`'s `admin_require_permission()`
    so the two failure modes look identical to the admin.
  - `admin_area_scope_sql_filter($db, $adminId, $column)` — returns
    `[$sqlFragment, $params]` for filtering a list query; empty
    fragment for an unrestricted admin.

## Backend — changed

- **`admin/settlements.php`** — list mode now filters restaurants
  through `admin_area_scope_sql_filter()`; detail mode now calls
  `admin_require_area_access()` right after fetching the restaurant
  row (so `?restaurant_id=` typed directly by a scoped admin 403s
  outside their area); the `pay_now`/bank-details POST handler now
  re-resolves the posted `restaurant_id`'s `area_id` **from the DB**
  and checks it before doing anything, rather than trusting the hidden
  form field — this is the actual double-accept-style guard against
  "manipulating API parameters" the doc's Definition of Done calls out,
  not just a UI-level restriction. Added a one-line "🔒 area-scoped"
  notice on the list page when applicable.
- **`admin/rider-settlements.php`** — identical treatment, mirrored for
  riders (`service_area_id` instead of `restaurants.area_id`).
- **`admin/roles.php`** — new "Area scope" section: for any admin row,
  an "Edit scope" link (gated on the new `admin_area_scope_manage`
  permission, shown alongside the existing role/active-status
  controls) opens a checkbox grid of every `service_areas` node
  (breadcrumb-labeled via the existing `admin_area_breadcrumb_compact()`
  helper from `_bootstrap.php` — reused, not reinvented). Saving does a
  full-replacement (delete then re-insert), same shape
  `update_permissions` already uses for `admin_role_permissions`.
  Submitting zero checked areas is valid and explicitly means "make
  this admin unrestricted again" — reversible, not a dead end. The
  Admins table gained an "Area Scope" column showing "Unrestricted" or
  "🔒 N areas" (hover title lists them) plus the edit link.

## Explicitly NOT done this session

- **Area filter on `cash-flow.php`, `reconciliation.php`, `refunds.php`,
  `analytics.php`, or anywhere else** in doc §12's "Area Filter
  Everywhere" list — grepped, none of these had any area filtering
  before this session and none gained it now. Item #8's own
  description names restaurant/rider settlement specifically; the
  broader dashboard-area-filter sweep is real remaining scope, not
  silently dropped — flagging it explicitly so the next session doesn't
  assume it's covered.
- **Temporary/expiring area access** (doc §45) — no `access_start`/
  `access_end` columns on `admin_area_scopes`. A grant today is
  permanent until manually edited. Could be added as a later migration
  on the same table if the app owner wants it; didn't add speculative
  columns nobody asked for yet.
- **`riders.php`/`restaurants.php` list pages themselves** — these are
  general management pages (approve/edit/assign-area), not settlement
  pages; item #8's ask was specifically about settling. Not scoped in
  this session. Worth a follow-up decision: should a scoped Finance
  admin also be blocked from browsing every restaurant/rider on those
  general pages, or only from settling ones outside their area? Left
  for the app owner / next session rather than assumed either way.
- **Approval-vs-creation split for settlements** (doc §8's
  `PENDING_APPROVAL` flow, "Area Admin creates, Super Admin approves")
  — out of scope for this item; would be a real schema/workflow change
  to `restaurant_payments`/`rider_cod_ledger`'s settlement recording,
  not an area-scoping concern.

## Verification performed (and its limits)

Same sandbox ceiling as every prior session — no PHP CLI, no MySQL, no
Gradle, no device (confirmed again this session: `which php` finds
nothing).

- Manual brace/paren-balance check (`grep -o '{'`/`'}'`/`'('`/`')'`
  counts) on all new/changed files — all balanced:
  `admin/roles.php`, `admin/settlements.php`,
  `admin/rider-settlements.php`, `lib/admin_area_scope.php`,
  `sql/92_migration_admin_area_scopes.sql`.
- Grepped for existing functions named anything in
  `lib/admin_area_scope.php` before adding it — no collisions anywhere
  else in `lib/` or `admin/`.
- Confirmed both detail-mode SELECTs were updated to actually fetch the
  area column they now check (`restaurants.area_id`,
  `riders.service_area_id`) — cross-checked the exact `SELECT id, name,
  ...` strings in both files.
- Confirmed `admin/_layout_head.php` already exists and is directly
  editable in this checkout (unlike some other sessions' additions,
  which needed the `NAV_PATCH_INSTRUCTIONS.md` workaround) — did NOT
  add a new sidebar nav entry, since this feature lives inside the
  existing Roles & Admins page (`roles.php`) rather than as its own
  page, so no nav change was needed.
- Not build/device-verified. Before this is trusted live: run migration
  92, create a second admin, grant them a scope to one area's node,
  confirm (a) the Settlements/Rider Settlements list pages only show
  that area's restaurants/riders, (b) typing another area's
  `?restaurant_id=`/`?rider_id=` 403s, (c) POSTing a `pay_now`/
  settlement for an out-of-area id (via browser devtools, simulating a
  tampered request) is rejected server-side, and (d) clearing their
  scope back to zero areas restores full access — this is exactly
  `area_cash_management.md` §60's "Test 4 — Wrong Area Access" and
  the "no frontend-only authorization" Definition-of-Done line.

## Next up

Per `PENDING_FEATURES_PRIORITY_2026-09-12.md`'s own ordering, **Item #9
— Expenses module** is next (no way to record the platform's own
operating costs anywhere in the system today). Item #8 itself could
also be widened later (area-filter-everywhere, temporary access,
approval-split) if the app owner wants those specific pieces before
moving on — see "Explicitly NOT done" above for the exact remaining
list.

Also recommend, same as doc 137's own closing note: a real Gradle
build + device pass is still owed to Items #6/#7 (broadcast popup +
rider multi-order/browse) before piling more untested work on that
side — unrelated to this session's (Android-free) Item #8 work, but
still the oldest unpaid verification debt in this project.
