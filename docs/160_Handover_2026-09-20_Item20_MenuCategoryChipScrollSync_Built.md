# Handover — 2026-09-20 — Item #20 (Restaurant menu screen: two-way
category chip/scroll sync) — BUILT, not build/device-verified

## What this session did

Picked up item #20 per docs/159's "Next up" (and recall.md's NEXT SESSION
line) — the only item left in the original batch with no dependency on
anything built across 2026-09-19's sessions. Customer app only; no backend
change, no migration.

## What the priority doc said vs. what the code actually needed

The priority doc's premise was right: tap-to-jump existed
(`jumpToCategory()`), the reverse (scroll -> highlight chip) did not.
Reading the layout before writing anything turned up **two things the doc
didn't mention, either of which would have made a listener-only
implementation silently useless:**

1. **The chip row scrolls away.** `categoryTabsScroll` lives INSIDE the
   `NestedScrollView`, so once you're a few categories down the chip row is
   off-screen and a highlight on it is invisible. Zomato/Swiggy pin it.
   Fixed with a second, pinned copy of the row (below).
2. **"Checked" had no visible look.** `buildCategoryTabs()` did
   `setChipBackgroundColorResource(R.color.surface)` (a flat white),
   overriding Material's checked tint, and gave every chip the same
   `anydrop_primary` stroke. `isChecked = true` therefore changed
   essentially nothing on screen. Harmless for one-way tap-to-jump (the
   scroll itself is the feedback); fatal for scroll-to-highlight. Fixed with
   real checked-state ColorStateLists.

## What was built

**`res/color/chip_bg_menu_tab.xml`, `chip_text_menu_tab.xml`,
`chip_stroke_menu_tab.xml`** (new) — checked/unchecked selectors built only
from colors that already exist (`anydrop_primary_container`,
`anydrop_primary`, `surface`, `text_primary`, `chip_border_selected`,
`chip_border_unselected`) — same palette as the app's existing
`bg_chip_selected`/`bg_chip_unselected`. No new colors.

**`res/layout/activity_restaurant_detail.xml`** — new
`categoryTabsPinnedScroll` (`HorizontalScrollView`) + `categoryTabsPinnedGroup`
(`ChipGroup`), a sibling of the `NestedScrollView` declared after it (draws on
top; under the Menu FAB and View Cart button), anchored to the cover's bottom
edge, `visibility="gone"` by default. A *second* row rather than reparenting
the original, so nothing about the existing in-flow row or its callers had to
change shape.

**`RestaurantDetailActivity.kt`**
- `setActiveCategory(index, scrollChipIntoView)` — the ONE place the active
  chip changes. Chip tap, Menu-FAB popup pick, and the scroll listener all go
  through it, so both chip rows and `activeCategoryIndex` cannot disagree.
- `makeCategoryChip()` — shared by both rows; uses the new selectors;
  `isCheckedIconVisible = false` (the fill/stroke/text change carries the
  state, no tick icon shifting the chip's width around mid-scroll).
- `measureCategoryOffsets()` — caches every category header's Y in
  `scrollContainer` content coordinates once per menu (re)bind, so the scroll
  listener is a binary search over an `IntArray`, not a `findViewHolder…` per
  frame. Bails to an empty (inert) array if any header isn't laid out rather
  than leaving a half-measured one that would highlight the wrong chip.
- `onMenuScrolled(scrollY)` — shows/hides the pinned row once the in-flow row
  has fully scrolled off; picks the last header at-or-above the top of the
  visible menu (accounting for the pinned row's height when it's showing).
- `centerChipInRow()` — slides the chip row horizontally so the newly-active
  chip is on screen (otherwise scrolling to the 8th category highlights a chip
  off the right edge). Moves BOTH rows so the hidden one is already positioned
  when it swaps in.
- `isProgrammaticJump` + `jumpSettleRunnable` — a chip-tap smooth scroll
  produces many intermediate scrollY values; without a mute the highlight
  would flicker through every category it flies past. The mute re-arms on each
  scroll event during a jump and releases `JUMP_SETTLE_MS` (350ms) after the
  last one.
- `pinnedRowHeight()` — single accessor used by BOTH `jumpToCategory()` (to
  land a header just below the pinned row) and `onMenuScrolled()` (probe
  offset). The row starts `gone` (height 0), so it measures on demand and
  caches; if the two call sites used different numbers a tapped chip could
  resolve to its neighbour.
- Scroll listener registered ONCE in `onCreate` (not in `buildCategoryTabs()`,
  which runs on every filter change and would stack listeners).
- `jumpToCategory(headerPosition)` keeps its original signature; now also lands
  the header below the pinned row and arms the mute.

## Reasoning checked rather than assumed

- **Tap -> scroll -> listener arithmetic** (the risk that a tapped chip
  resolves to its neighbour): simulated the exact formulas for 5 categories,
  and again for two edge cases (first header barely below the in-flow row;
  headers only 40px apart). All resolved to the tapped category. It works
  because `probe = (hdr - pinnedH) + pinnedH + slop = hdr + slop`, so it holds
  for any pinned height as long as headers are >`CATEGORY_PROBE_SLOP_PX`
  (24px) apart — which a header row + one item always exceeds.
- I initially suspected an off-by-one there ("Bug C") and only dropped it
  after the simulation showed the math was already self-consistent.
- Re-tapping the active chip: Material toggles checked state before
  `OnClickListener` fires, but `setActiveCategory()` then forces every chip's
  `isChecked` to `(i == index)`, so a re-tap ends up checked, never
  unchecked.

## The "reorderable chips" question — NOT decided here

The priority doc asked to "confirm with app owner whether chip *order* should
also be reorderable by the restaurant, or whether the gap is purely the
scroll-sync behavior." **This session did not ask and did not build anything
for that.** Fact-finding only: chip order is `sort_order`-driven server-side
(per docs/Status.md's §2.1 entry), so a restaurant reordering categories
would presumably already flow through here. If the owner wants a
drag-to-reorder control in the Restaurant app, that's a separate item.

## Verification performed (and its limits)

Same standing sandbox ceiling as every recent session — no PHP CLI, MySQL,
Gradle, Android SDK, or device.

- Brace/paren/bracket balance on `RestaurantDetailActivity.kt` (136/136,
  307/307, 10/10).
- XML well-formedness on the layout and all 3 new color selectors.
- Every id/resource the Kotlin references exists (layout ids, the 3
  `R.color.chip_*_menu_tab`, and every color name inside those selectors).
- z-order / default-visibility of the pinned row confirmed from the layout.
- No leftover references to symbols removed during this session's own
  refactor (`pinnedRowHeightEstimatePx`, the dead `categoryIndex` param).
- Confirmed nothing else in the customer app references
  `categoryTabsScroll`/`categoryTabsGroup`.

**Not build/device-verified. Genuinely needs a real device for:**
1. Gradle build of the Customer app (in particular `Chip.chipBackgroundColor`
   / `chipStrokeColor` / `isCheckedIconVisible` as Kotlin property syntax
   against Material 1.11.0 — believed correct, not compiled).
2. Open a restaurant with 4+ categories; slowly drag the menu — highlight
   should advance chip-by-chip and the chip row should slide to keep the
   active chip on screen.
3. Confirm the pinned row appears exactly as the in-flow row leaves the top
   of the screen, with no gap/flash and no shadow over the cover image.
4. Tap a far-down chip: menu scrolls there, highlight goes straight to the
   tapped chip WITHOUT flickering through intermediate categories, and
   settles on it (the 350ms mute is a tuning guess).
5. Same via the floating Menu button's popup.
6. Apply a menu filter that removes a category — chips and highlight
   re-derive; no crash on the now-shorter offsets array.
7. Restaurant with 1 category — no chips, no pinned row, no FAB (unchanged
   behavior).
8. Rotate the device mid-menu.

**Known judgment calls worth a second look:** `CATEGORY_PROBE_SLOP_PX` (24)
and `JUMP_SETTLE_MS` (350) were chosen, not measured.

## What changed

Customer app (3 new files, 2 edited): `res/color/chip_bg_menu_tab.xml`,
`chip_text_menu_tab.xml`, `chip_stroke_menu_tab.xml`;
`res/layout/activity_restaurant_detail.xml`;
`ui/restaurant/RestaurantDetailActivity.kt`.

Backend, Restaurant app, Rider app: nothing.

`PENDING_FEATURES_PRIORITY_2026-09-12.md` — item #20 marked DONE.
`recall.md` — new entry appended.

## Next up

With #20 built, the original batch has no remaining "no dependency" items.
Remaining open threads, none started:
- **Item #18 part 2** — cart upsell placement on the *item-detail* page
  (deferred by app owner's choice in docs/152).
- **`frequently_reordered` tag** (docs/159) — still cron-randomised; needs a
  real reorder-rate signal.
- **Items #16 (Support AI chat), #23 (Cashback/reward engine), #24 (Google
  Login), #25 (Dark mode)** — larger; each needs an owner decision first.
- **Item #26** — restaurant self-service payout requests (flagged, unbuilt).
- **Item #2** — real build/device/live-DB verification. Still the biggest
  risk on the platform; every item above ships on hand-checked syntax only.
