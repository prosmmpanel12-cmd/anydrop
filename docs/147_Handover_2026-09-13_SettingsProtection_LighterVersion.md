# Handover — 2026-09-13 — Item #12 (sensitive settings protection, lighter version) done

## What this session did

Continued down the merged plan's recommended sequencing — after Items
#5, #10, #11 (previous sessions), this session tackled **P0-7 —
global vs. local settings separation**. The merged plan doc itself
flagged a real ordering question here (the full version depends on a
formal admin-role hierarchy, item #9's naming-convention half, not yet
existing) and recommended a **lighter interim version** instead: lock
down specifically the always-Super-Admin-only settings now, without
waiting for the full role hierarchy. Implemented that lighter version.

## What was actually exposed, verified before fixing anything

Checked which `app_settings` rows are genuinely sensitive rather than
guessing from the doc's vague "payment gateway credentials, RBAC, auth
config" description (which turned out not to map directly onto real
keys — payment gateway credentials actually live in their own
`payment_providers` table, gated separately by
`payment_providers_manage`, not in `app_settings` at all):

- `cron_secret_key` — the shared-secret gate for every
  `backend/crons/*.php` endpoint (`lib/settings.php`'s
  `require_cron_key()`).
- `fcm_service_account_json` / `fcm_access_token` — a Google
  service-account private key credential, also directly editable via
  `fcm-settings.php`.
- `google_directions_api_key` — a live, billable Google API key, also
  directly editable via `directions-settings.php`.

All 4 were reachable through `all-settings.php`'s **generic catch-all
key/value editor**, gated only by the single flat `settings_manage`
permission that also gates 3 other, genuinely-harmless settings pages
(OTP max-attempts, FCM operational settings, base URL) — no
distinction at all between "tune this number" and "here's a live
credential."

## The fix

**New:** `admin_is_super_admin()` in `lib/admin_auth.php` — checks
`admin_roles.is_system_role` for the calling admin, cached per-request
the same way `admin_permission_keys()` already is. Also added
`admin_require_super_admin()` alongside it (a 403-page helper matching
`admin_require_permission()`'s shape) even though this session ended
up using the boolean form (`admin_is_super_admin()`) directly in every
call site instead, since each page needed to keep rendering (masked)
rather than hard-exit — the exiting version is there for a future page
that needs a hard gate instead.

**`all-settings.php`:** new `PROTECTED_SETTING_KEYS` constant (a
hardcoded PHP list, deliberately not a new `app_settings` column or
migration — this is meant to be the interim fix the merged plan
describes, not the final per-scope design). A protected row's value is
hidden entirely (`•••••••• (hidden — Super Admin only)`) from a
non-Super-Admin viewer instead of just disabled-but-visible, and the
save handler rejects any POST targeting a protected key from a
non-Super-Admin regardless of what the form showed.

**`fcm-settings.php` / `directions-settings.php`:** same
Super-Admin-only gate applied to their own save/clear actions
specifically (not every action on the page — `fcm-settings.php`'s
"send a test push" deliberately stays open to any `settings_manage`
admin, since that's an operational action using the existing
credential, not a credential change).

## A tooling false-positive caught and resolved during verification

The usual `foreach`/`if`-colon pair-count check flagged
`fcm-settings.php` as 6 `if(...):` vs 5 `endif;` — investigated by
hand rather than assuming the code was broken, and found the broad
regex (`if\s*\(.*?\)\s*:`) was also matching `elseif (...):`, which
correctly shares its `endif;` with the `if` that started the chain.
Re-ran with a tighter regex requiring `<?php if` specifically (not
`elseif`) and got a clean 5/5. Worth noting as a reminder that these
balance-check tools are heuristics to catch likely mistakes, not proof
of correctness by themselves — a mismatch is a prompt to read the
actual code, not a verdict on its own.

## Also updated

- `PENDING_FEATURES_PRIORITY_2026-09-12.md` — new numbered item #12
  for this fix (P0-7 had deliberately been left un-numbered in an
  earlier session, only described inside the merged plan doc, since
  the *full* version wasn't being built yet — now that a real
  interim fix shipped, it earned its own item number). Full
  renumbering 1→25 done with the same careful exact-string-match
  Python passes as every prior renumbering this week, plus a check for
  stale internal "item #N" cross-references afterward (found and fixed
  one: item #13's own text pointed at "Item #13, below" for Drill-down
  reports, which shifted to #14 with this insertion).
- `docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md` —
  P0-7 marked with the lighter-version status, sequencing section
  updated (all 4 of the plan's own recommended next steps are now
  done or partially done).

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — no PHP
CLI, no MySQL (confirmed again).

- Comment-stripped brace/paren/bracket balance check on all 4 changed
  PHP files — clean.
- Tighter regex-based `if`/`endif` pair check on `fcm-settings.php`
  after the broad version gave a false positive (see above) — 5/5.
- Confirmed `_bootstrap.php` already requires `lib/admin_auth.php`
  (so `admin_is_super_admin()` needed no new `require_once` in any of
  the 3 pages that call it) by checking directly rather than assuming.
- Traced exactly where `cron_secret_key` is exposed (grepped every
  `backend/admin/*.php` file, not just the ones expected) to confirm
  `all-settings.php` really is its only admin-panel exposure point,
  rather than assuming and potentially missing a second unprotected
  page.

**Not build/device-verified.** Needs, specific to this session's
change: log in as a non-Super-Admin test admin holding
`settings_manage`, confirm all-settings.php shows the 4 protected rows
as hidden/disabled, confirm a hand-crafted POST to save one of them is
rejected, and confirm every OTHER (non-protected) row still saves
normally for that same non-Super-Admin account. Same for
`fcm-settings.php` (confirm test-push still works while save/clear
don't) and `directions-settings.php`.

## What changed

- `backend/lib/admin_auth.php` — new `admin_is_super_admin()` and
  `admin_require_super_admin()`
- `backend/admin/all-settings.php` — `PROTECTED_SETTING_KEYS`,
  masked/disabled rendering, server-side save rejection
- `backend/admin/fcm-settings.php` — Super-Admin-only gate on
  save/clear
- `backend/admin/directions-settings.php` — Super-Admin-only gate on
  save/clear
- `PENDING_FEATURES_PRIORITY_2026-09-12.md` — new item #12, full
  renumbering, one stale cross-reference fixed
- `docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md` —
  P0-7 updated, sequencing section updated

## Next up

The merged plan's own explicit next-steps list is now fully worked
through (items 1-4 of its "Recommended next sequencing" section are
all done or partially done). What's left in that doc is explicitly
described as strategic scope decisions for the app owner — P1-2's
role-naming convention, P1-1's GST architecture (a genuinely large
sub-project deserving its own planning pass), P1-5's admin 2FA, and
all of P2 (global search, bulk operations, city-launch wizard) — none
of these have a "just do it" answer without the app owner weighing in
on scope/timeline first.

Outside the merged-plan track, the priority list's own top-to-bottom
order resumes at **item #14 — Drill-down reports**
(`accounte.md` item 10): dashboard totals currently have no
click-through to the underlying transaction list behind them.
