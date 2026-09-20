# Handover — 2026-09-16 — Item #19 (Customer app Search: history +
Discover pre-search state) — DONE

## What this session did

Continued from doc 152 (item #18, cart upsell suggestions) to
**item #19 — Search history + Discover (Zomato-style) pre-search
state**. Per the priority doc's own framing, this was scoped as one
session covering both sub-parts (history + Discover), since neither
needed a new backend endpoint.

## Investigation before coding

Read `HomeActivity.kt`'s full search implementation first (there is no
separate `SearchActivity` — search lives inline in Home, confirmed by
grepping `ui/search/` which only contains `SearchFiltersBottomSheet.kt`
and `SearchResultsAdapter.kt`, both reactive-results-only). Confirmed
the priority doc's own claim: no `search_history` table anywhere in the
backend, no local cache either — search was purely reactive
(`searchRunnable`, 400ms debounce straight into `runSearchOrReload`).

Checked `home/popular-items.php` (already exists, powers Home's own
"Popular dishes near you" row) to confirm it could be reused verbatim
for Discover's "Trending near you" section — it already accepts
`lat`/`lng`/`limit` and returns everything a dish card needs
(`PopularItem` model, `is_veg`, `offer_tag`, unit fields from item
#17). No new backend endpoint was needed for this item at all.

Checked `VegModeManager.kt`/`ActiveAddressManager.kt` for this
codebase's established "thin SharedPreferences cache" pattern before
building `SearchHistoryManager` — matched it exactly rather than
inventing a new local-storage shape.

Checked `SearchFiltersBottomSheet.kt`'s existing programmatic
`Chip(requireContext())` usage to confirm Material `ChipGroup`/`Chip`
(already a dependency, `material:1.11.0`) was the right widget for both
new chip rows, rather than reusing `item_food_category.xml`'s icon-card
layout (which is a different, heavier visual for the pinned category
row, not intended for a compact history/cuisine chip).

## What was built

**`SearchHistoryManager.kt`** (new,
`customer/app/src/main/java/com/anydrop/food/data/`) — SharedPreferences-
backed, most-recent-first list capped at 10 terms, stored as one
delimiter-joined string (`\u0001`-separated) rather than a
`StringSet`-backed pref, since `SharedPreferences` string sets don't
preserve insertion order and "most recent first" is the entire point of
this feature. `addTerm()` de-dupes a repeat search to the front instead
of showing two entries for the same term. `removeTerm()`/`clear()` back
the per-chip "×" and "Clear all" actions.

**`activity_home.xml`** — new `discoverPanel`
(`NestedScrollView`, initially `gone`), constrained top-to-bottom of
`searchBarContainer` down to the screen bottom, same "elevation +
matching background, don't resize what's underneath" overlay approach
`collapsibleFilters` already established in this same file. Three
sections inside, each independently hidden when it has nothing to show:
- **Recent searches** — heading + "Clear all" + a `ChipGroup`
  (`searchHistoryChipGroup`), populated at render time from
  `SearchHistoryManager.getHistory()`.
- **Popular cuisines** — heading + a `ChipGroup`
  (`discoverCuisineChipGroup`), populated from the same `FoodCategory`
  list `loadCategories()` already fetches for the pinned category row
  (cached into a new `discoverCategoriesCache` field — no second
  network call).
- **Trending near you** — heading + a horizontal `RecyclerView`
  (`discoverTrendingList`), reusing `item_popular_dish.xml` and a
  *second* `PopularItemsAdapter` instance (`discoverTrendingAdapter` —
  deliberately not shared with Home's own `popularItemsAdapter`, since
  both rows can be visible independently and each needs its own
  saved/cart-optimistic-state bookkeeping).

**`strings.xml`** — 5 new keys (`discover_recent_searches`,
`discover_clear_all`, `discover_trending_near_you`,
`discover_popular_cuisines`, `discover_remove_search_term`).

**`HomeActivity.kt`** — the wiring:
- `setupSearch()`'s `TextWatcher` now shows `discoverPanel` whenever the
  box is empty AND focused (covers both "just tapped in" and
  "backspaced everything out while still focused"), and hides it the
  instant real text exists — `runSearchOrReload`'s own reactive-results
  path is completely unchanged, Discover just sits in front of it while
  the query is empty. A new `setOnFocusChangeListener` on `searchInput`
  handles the two cases the `TextWatcher` alone can't: focus gained with
  an already-empty box (no text change event fires) and focus lost with
  nothing typed (dismiss back to whatever Home was already showing).
- `clearSearchInputProgrammatically()` (already the single place every
  "leaving search mode" call site routes through — category tap, promo
  banner, Explore tile) now also calls `hideDiscoverPanel()`, so every
  one of those existing call sites gets correct Discover-dismissal
  behavior for free, no new call sites needed.
- `showDiscoverPanel()` re-renders history + cuisine chips every time
  (cheap, pure local-state) and fetches Trending at most once per
  Activity instance (`discoverTrendingLoaded` flag) — matches this
  row's actual freshness needs, no reason to refetch on every focus.
- `renderSearchHistoryChips()` — tapping a chip sets `searchInput`'s
  text via the *real* (non-programmatic) path, so the existing
  `TextWatcher` drives the search exactly as if the user had typed it;
  the chip's own `×` (`isCloseIconVisible`/`setOnCloseIconClickListener`
  — confirmed available on Material 1.11.0's `Chip`) removes just that
  term and re-renders.
- `renderDiscoverCuisineChips()` — tapping a chip clears the search box
  (dismissing Discover as a side effect, per the point above) and calls
  the *existing* `onCategoryTapped()` — no new category-browsing logic,
  this is exactly the same path the pinned category row's own chips
  already use.
- `loadDiscoverTrending()` — near-identical to `loadPopularItems()`
  (same endpoint, same veg-mode filter), just targeting
  `discoverTrendingAdapter`/`binding.discoverTrendingList` instead.
- `runSearchOrReload()`'s success path now calls
  `SearchHistoryManager.addTerm()` once a search actually completes
  (any result count, including zero) — the one call site that
  represents "the search really ran," as opposed to the `TextWatcher`
  which fires on every keystroke.
- `setupVegToggle()`'s handler now also calls `loadDiscoverTrending()`
  when `discoverPanel` happens to be visible — `vegToggleContainer` sits
  in the same row as `searchBarContainer` (not inside the Discover
  overlay), so it stays tappable while Discover is open, and its
  existing behavior of refetching Home's Popular row on toggle needed a
  matching refetch for Discover's separate Trending row.
- `loadCategories()`'s success path now also caches the fetched list
  into `discoverCategoriesCache` (filtering out the synthetic
  `"__offers__"` sentinel happens in `renderDiscoverCuisineChips()`, not
  here, so the pinned category row's own use of the unfiltered list is
  completely unaffected) and re-renders the cuisine chips if Discover
  happens to already be open when categories finish loading.

## What was deliberately NOT built

- **Cross-device search-history sync** — the priority doc's own note:
  local SharedPreferences is correct v1 scope, a backend table is only
  needed if sync across devices is ever asked for. Not asked for.
- **Filters applied to the Discover view's results** — the priority doc
  flagged `SearchFiltersBottomSheet` as already reusable here "once a
  query lands." Discover's own three sections (history/cuisines/
  trending) don't have a "results list" of their own to filter — tapping
  any of them routes into the *existing* search/category-browse flow,
  which already has filters. Nothing new was needed for this to already
  work correctly.
- **A distinct "no history yet" placeholder graphic/copy** — the
  Recent Searches section is simply not rendered at all when history is
  empty (whole `discoverHistorySection` `GONE`), matching how
  `discoverCuisinesSection`/`discoverTrendingSection` already behave
  when their own data source is empty — consistent "hide the section,
  don't show an empty-state placeholder for a nice-to-have row" choice,
  same one this codebase already made for Home's own Popular row
  (`setPopularItemsVisible`).

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — no PHP CLI
(not touched this session — no backend files changed at all), no
MySQL, no Gradle, no device.

- Brace/paren/bracket balance check on both the new
  `SearchHistoryManager.kt` and the modified `HomeActivity.kt` — both
  clean.
- XML well-formedness (`xml.etree.ElementTree`) on both the modified
  `activity_home.xml` and `strings.xml` — both clean.
- Cross-checked every one of the 8 new view ids
  (`discoverPanel`, `discoverHistorySection`, `btnClearSearchHistory`,
  `searchHistoryChipGroup`, `discoverCuisinesSection`,
  `discoverCuisineChipGroup`, `discoverTrendingSection`,
  `discoverTrendingList`) against `binding.*` references in both
  directions (declared-but-unused, and used-but-undeclared) — all 8
  match both ways.
- Manually traced the interaction between `setupSearch()`'s
  `TextWatcher`, the new `setOnFocusChangeListener`, and
  `clearSearchInputProgrammatically()`'s `isProgrammaticSearchClear`
  guard to confirm Discover's show/hide never fights the pre-existing
  "category tap clears search without the watcher reverting it" fix
  (the block comment directly above `isProgrammaticSearchClear`) — the
  new `hideDiscoverPanel()` call added to
  `clearSearchInputProgrammatically()` runs unconditionally (not gated
  behind the watcher), so it can't be skipped by the same suppression
  that protects the filters-pill visibility line right above it.

**Not build/device-verified.** Needs, in order once a real Android
build environment exists:
1. A real Gradle build (confirms the `Chip.isCloseIconVisible`/
   `setOnCloseIconClickListener` calls compile against the actual
   Material 1.11.0 artifact, and that `ItemPopularDishBinding`-based
   `discoverTrendingAdapter` binds correctly inside the new
   `discoverTrendingList` RecyclerView).
2. Tap into the empty search box on a fresh install (no history yet) —
   confirm Discover opens showing only Popular Cuisines + Trending (no
   Recent Searches section at all).
3. Run a couple of searches, back out, re-open Discover — confirm
   Recent Searches now shows them most-recent-first, tapping one
   re-runs that exact search, the "×" removes just that one chip, and
   "Clear all" empties the whole row.
4. Type text into the box — confirm Discover disappears immediately and
   the normal reactive search results take over (unchanged existing
   behavior, but worth confirming Discover doesn't linger underneath).
5. Tap a Popular Cuisine chip — confirm it behaves identically to
   tapping the same category from the pinned row (search box clears,
   Discover closes, category results load).
6. Toggle Veg Mode while Discover is open — confirm the Trending row
   refetches and reflects the new filter, same as Home's own Popular
   row already does.
7. Confirm a restaurant/customer with nothing to show in Trending
   (unlikely in practice, since `popular-items.php` returns
   bestseller/recommended items platform-wide, but worth a check) hides
   that whole section rather than showing an empty list.

## What changed

Customer app (4 files): new `SearchHistoryManager.kt`,
`activity_home.xml`, `HomeActivity.kt`, `strings.xml`.

`PENDING_FEATURES_PRIORITY_2026-09-12.md` — item #19 marked DONE.

## Next up

Per the priority doc's remaining P1 order: **item #20 — Restaurant menu
screen two-way category chip/scroll sync** (tap-to-jump already exists,
scroll-to-highlight direction is the confirmed gap), or **item #21 —
Admin panel category icon upload/picker** (smallest/most isolated item
in the batch, admin-only, no Android changes), or **item #22 —
Restaurant app menu item bestseller/spicy/kids-choice/discount toggles
missing from the editor UI** (backend already accepts these fields,
purely an Android/`MenuFragment.kt` gap). None of these three depend on
each other — whichever the app owner wants picked next.
