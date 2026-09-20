# Handover — 2026-09-13 — Item #5 (seed-admin.php) + Item #11 (controlled admin creation) fixed

## What this session did

Followed the merged plan's own recommended sequencing
(`docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md`) and
picked up its top 2 items: seed-admin.php's live exposure (P1-4 /
priority list item #5) and controlled admin creation (P1-3 / priority
list item #11). Both are now fixed, not just documented.

## Item #5 — `seed-admin.php` hardened

**Files changed:** `backend/config/config.php`,
`backend/scripts/seed-admin.php`.

Two independent safeguards, matching the original writeup's proposal
exactly:

1. New `SEED_ADMIN_KEY` constant in `config.php`, following the
   existing `APP_SECRET`/`CRON_SECRET` convention (a `define()`d
   constant the operator changes before deploying) rather than a
   `getenv()`-based key. Deliberately rejected the env-var approach:
   this project's hosting target is InfinityFree-style shared hosting
   (per the script's own usage comment), which generally has no
   environment-variable support — an env-var fix would've been a fix
   that doesn't actually work on the real deployment target. The key
   comparison itself now uses `hash_equals()` (timing-safe) instead of
   `!==`.
2. Independent of the key entirely: the script now queries for any
   existing Super Admin and refuses to run at all if one is found —
   checked before even reading the submitted username/password. This
   is the safeguard that actually matters if an operator forgets to
   change the key or delete the file; it turns "always-live backdoor"
   into "only works on a genuinely empty install."

Verified `admin_roles.name = 'Super Admin'` matches migration 29's
actual seed value exactly before relying on that string match.

## Item #11 — Controlled admin creation

**File changed:** `backend/admin/roles.php` only.

Implemented the exact rule proposed in the merged plan: **"an admin
can only assign roles/scopes that are a subset of their own."**

Three new functions:
- `admin_permission_keys_for_role()` — all permission keys held by a
  role, read from `admin_role_permissions`.
- `admin_role_is_within_grantor_scope()` — the subset check for roles.
  Returns null (allowed) or an error string.
- `admin_area_scope_is_within_grantor_scope()` — the same subset check
  for area scope, using `admin_allowed_area_ids()` from Item #8's own
  library.

Wired into three POST handlers:
- `create_admin` — can't create an admin with a broader role than your
  own.
- `assign_admin_role` — can't reassign an *existing* admin to a
  broader role either (the identical escalation vector, applied to a
  target other than a brand-new account).
- `update_area_scopes` — can't grant another admin unrestricted access
  or an out-of-your-scope area if you're area-scoped yourself.

UI-level tidiness on top of the real server-side checks: both the
Add-Admin role dropdown and the per-admin reassign-role dropdown now
only list roles `$grantableRoles` (computed once) says the current
admin can actually grant. The reassign dropdown has one extra wrinkle
worth knowing about: if a target admin's *current* role isn't
grantable by the viewing admin (e.g. a Super Admin granted it
earlier), that role still appears in the list — labeled as
current-but-not-grantable — so the `<select>` doesn't silently default
to some other value than what's actually saved when the page renders.

## A wrong assumption caught mid-implementation

First draft of `admin_permission_keys_for_role()` special-cased
`is_system_role` (Super Admin) to return every row in
`admin_permissions` directly, on the assumption that Super Admin
"bypasses" the permission table — mirroring what was believed to be
`admin_has_permission()`'s own behavior. Re-reading
`admin_has_permission()`'s actual implementation
(`lib/admin_auth.php`) before shipping showed this was wrong: **Super
Admin has no bypass at all** — it holds real rows in
`admin_role_permissions` for every permission, seeded once by
migration 29. Checked whether this remains reliably true going
forward: grepped every migration that inserts into
`admin_role_permissions` (13 total) and confirmed every single one
that adds a new permission also grants it to Super Admin via this
codebase's consistent "grant to whoever already has anchor-permission
X" pattern — so the plain join was always going to give the same
practical answer as the special case, but for the right reason.
Removed the incorrect special case and simplified the function to just
read the real table, which now shares the exact same source of truth
`admin_has_permission()` uses instead of a parallel assumption that
could have silently drifted out of sync with it later (e.g. if a
future migration ever failed to re-grant a new permission to Super
Admin, the old special-cased version would have incorrectly claimed
Super Admin had it anyway).

This is the same "read the actual function contract before calling it"
discipline that caught a similar bug in `reconciliation.php` earlier
this week (doc 142) — worth continuing to apply given how often
Super-Admin/permission-bypass assumptions show up across this
codebase's RBAC surface.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — no PHP
CLI, no MySQL (confirmed again).

- Comment-stripped brace/paren/bracket balance check on both changed
  files after every edit, not just once at the end — caught nothing
  wrong, but this is now standard practice for any multi-step edit to
  a file with this much nested `if/elseif/else` logic.
- `foreach(...): ... endforeach;` / `if(...): ... endif;` alternate
  -syntax pair-count check on `roles.php` (7/7, 8/8) — the file mixes
  both curly-brace PHP (in the POST handlers) and colon-syntax PHP (in
  the HTML-embedded rendering section), so both counting methods were
  needed to cover the whole file.
- Manually traced the indentation/nesting of the new
  `update_area_scopes` branch by hand after a first pass left it
  under-indented (cosmetic only, but fixed for readability before
  finishing).
- Confirmed `admin_has_permission()`'s exact signature
  (`(int $adminId, string $permissionKey): bool`) matched the call
  site before relying on it, rather than assuming from how it's used
  elsewhere.

**Not build/device-verified.** Needs, specific to this session's
changes: create a non-Super-Admin test role with a narrow permission
set, log in as an admin holding it, and confirm (a) the Add-Admin role
dropdown only offers roles at or below that level, (b) a hand-crafted
POST attempting to create/reassign an admin to a broader role is
rejected server-side even if the dropdown is bypassed, (c) an
area-scoped test admin with `admin_area_scope_manage` cannot grant
another admin an out-of-scope area or unrestricted access via a
hand-crafted POST, and (d) `seed-admin.php` correctly refuses to run
once any Super Admin exists, and correctly runs on a freshly-migrated,
admin-less database with the right `SEED_ADMIN_KEY`.

## What changed

- `backend/config/config.php` — new `SEED_ADMIN_KEY` constant
- `backend/scripts/seed-admin.php` — hardened with both safeguards
- `backend/admin/roles.php` — 3 new helper functions, wired into 3 POST
  handlers, 2 dropdowns filtered to grantable roles
- `PENDING_FEATURES_PRIORITY_2026-09-12.md` — items #5 and #11 marked
  fixed with implementation detail
- `docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md` —
  P1-3 and P1-4 marked fixed, sequencing section updated, "what Item
  #8 did not build" section annotated

No new files this session besides this handover doc.

## Next up

Per the merged plan's own sequencing, next is **P0-3 — commission
hierarchy inheritance fix**: `lib/commission.php` matches `area_id`
exactly instead of walking `service_areas.parent_id` the way
`delivery_pricing.php`/`cod_rules.php`/`payment_restrictions.php`
already do. Smallest fix in the whole merged plan — 3 working
reference implementations already exist in the codebase to copy the
exact walk-up-tree pattern from. This is priority list item #10.
