# Handover — 2026-09-13 — Deep doc/code review: 7 new items added to priority list

## What this session did

App owner asked for two specific new features to be added to the
priority list, plus a deep re-read of the docs folder for other
smaller features that may have gotten buried. No code was written this
session — this was a research/documentation pass only, verifying every
claim against actual current code (not just trusting doc dates) before
adding anything to `PENDING_FEATURES_PRIORITY_2026-09-12.md`.

## The 2 explicitly requested items (added as #13, #14)

**#13 — Menu item unit/quantity type.** Confirmed via `01_schema.sql`:
`menu_items` has no `unit_type`/`unit_quantity` concept at all — every
item is implicitly "per piece." No partial version of this exists
anywhere to build on.

**#14 — Search history + Discover screen.** Confirmed via code:
`SearchResultsAdapter`/`SearchFiltersBottomSheet` exist and work, but
search is purely reactive (type → debounced query). Grepped the whole
customer app and backend for `search_history`/`SearchHistory` — zero
hits. Grepped for `Discover`/`discover` — zero hits. Both sub-features
(history storage, pre-search browse state) are genuinely absent, not
just hard to find.

## Also explicitly requested, found while investigating #14

**#15 — Restaurant menu screen category chip/scroll sync.** App owner
mentioned "category arrangement and filter inside restaurant... jese
home screen par hai smje scroll ke saath" — investigated
`RestaurantDetailActivity.kt` and found the chip row + tap-to-jump
direction (`buildCategoryTabs()`, `scrollContainer.smoothScrollTo`)
already exists and works. What's missing, confirmed by grepping for
`OnScrollChangeListener`/`NestedScrollView` scroll callbacks tied to
the chip row: **zero results** — manually scrolling the menu does not
highlight the corresponding chip. Only one direction of the two-way
sync exists.

## Also explicitly requested

**#16 — Admin category icon upload + icon picker.** Confirmed via
`backend/admin/categories.php`: `icon_url` is a plain
`<input type="text">` — the admin must already have a hosted image URL
to paste in. No upload button, no icon-picker library anywhere in the
admin panel.

## Found during the deep buried-features pass (not explicitly asked for)

Read through every doc in `docs/` not already reflected in the
priority list: `features.md` (506 lines), `bugs.md` (468 lines),
`Status.md`'s "Known Limitations" section, the standalone
`HANDOVER_2026-09-09_AddressReview_OtpTimer_BankConfirm.md`,
`security.md`, and skimmed `AnyDrop_Admin_Management_Plan.md` (2034
lines) / `AnyDrop_Current_Admin_Gaps_India_Scale.md` (1389 lines).

**Important finding: most of these docs are stale, not buried.**
Several items that read as "still open" in `bugs.md`/`Status.md` (both
dated 2026-08-09/10/14) turned out, on actually checking current code,
to already be resolved by later sessions:

| Doc claim | Checked | Actual status |
|---|---|---|
| `bugs.md` §3.1 — no admin approval workflow for restaurants | `admin/restaurants.php` | ✅ Already fully built (approve/reject, bulk actions, rejection reasons) |
| `bugs.md` §3.2 / `Status.md` — no write path for `discount_percent`/`is_bestseller`/`is_spicy`/`is_kids_choice` | `menu-items-create.php`/`menu-items-update.php` | ✅ Backend API already accepts and writes all 4 |
| `bugs.md` §6.4 — restaurant app has no `is_available` toggle | `MenuItemAdapter.kt`/`MenuFragment.kt` | ✅ Already built (`switchAvailable`) |
| `HANDOVER_2026-09-09...` — rider app bank-details OTP screen doesn't exist | `RequestPayoutActivity.kt` | ✅ Already fully built (OTP dialog, resend, cooldown, error handling) |

Only chasing these down (rather than trusting the doc text) is what
surfaced the one genuinely still-open item hiding underneath:

**#17 — Restaurant app menu editor missing bestseller/spicy/kids
-choice/discount toggles.** The backend half of `bugs.md` §3.2 /
`Status.md`'s complaint is resolved (API writes the fields fine) — but
the Android half was never revisited. Grepped
`restaurant/app/src/main/java`'s `MenuFragment.kt` (the only screen
calling the create/update menu-item endpoints) for any of the 4 field
names — found only `isAvailable`'s toggle. A restaurant owner still
cannot set any of these 4 fields through the app itself. This is a
real, currently-buried gap masquerading as an old, resolved one — the
kind of thing that's easy to miss if you trust a doc's "still open"
label without re-checking current code.

## Also flagged, not added as numbered items

**Two large architecture docs never referenced in the priority
list at all**: `AnyDrop_Admin_Management_Plan.md` and
`AnyDrop_Current_Admin_Gaps_India_Scale.md`. Both are big multi
-city/state admin architecture proposals (role hierarchy, config
inheritance, global search, city-launch wizard, etc.) — not discrete
single-screen features like everything else on the list, so breaking
them into individual P1/P2 items would have been a judgment call about
scope the app owner hasn't made yet (how many cities/states this is
actually scaling toward, how soon). Added a note at the end of the
priority doc flagging their existence and rough content so they're not
permanently invisible, without prioritizing them.

## What changed

**`PENDING_FEATURES_PRIORITY_2026-09-12.md`** only:
- Added items #13–17 (all P1 — real functional gaps, no safety risk).
- Renumbered the existing P2 block from #13–15 to #18–20 to keep
  numbering sequential.
- Added a closing section flagging the 2 unreferenced architecture
  docs.

No code changes this session — pure research + doc update.

## Next up

Back to the priority order: **Item #10 — Drill-down reports** is still
the next unstarted item above the newly-added #13–17 (all of which sit
below it in priority). The app owner may instead want to jump straight
to one of the newly-added items (#13–17) since those were the reason
for this session — worth explicitly asking which they'd like tackled
next rather than assuming the strict priority order applies to
freshly-requested work.
