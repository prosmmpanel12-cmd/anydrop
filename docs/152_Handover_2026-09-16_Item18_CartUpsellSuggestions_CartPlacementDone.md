# Handover — 2026-09-16 — Item #18 (Cart upsell suggestions) — cart
placement DONE, item-detail placement deferred by app owner's choice

## What this session did

Continued from doc 151 (item #17) to **item #18 — Cart + item-detail
page upsell suggestions**. The priority doc itself named two possible
placements (cart, item-detail page) and suggested "likely one session
each or combined" — asked which to start with; the app owner's answer
was cart-only, since it's the higher-value spot (right before
checkout).

## Investigation before coding

Read `CartBottomSheetFragment.kt`, `RestaurantCartAdapter.kt`, and
`CartManager.kt` in full before writing anything. Key finding:
`RestaurantCart` (the in-memory cart model) only stores `restaurantId`
+ `restaurantName` — no menu-item catalog to draw suggestions from —
confirming the priority doc's own suspicion that a new backend endpoint
was genuinely needed, not something derivable from existing client
state.

Checked `ItemDetailBottomSheetFragment.kt`'s existing add-ons concept
too, to confirm it's a genuinely different feature (customizing the
*same* item via `menu_item_addons`) from what item #18 asks for
(suggesting *other* items) — the priority doc's own distinction, worth
verifying rather than assuming.

## What was built (cart placement only)

**Backend — new endpoint** `restaurants/suggested-items.php`, routed
as `restaurants/{id}/suggested-items` via a new `.htaccess` rule
matching the existing `restaurants/{id}/menu` path-style convention
exactly. Restaurant-scoped version of `home/popular-items.php`'s own
`is_bestseller`/`is_recommended` query. Takes:
- `exclude` — comma-separated menu_item ids already in that
  restaurant's cart. The client supplies this rather than the server
  deriving it, because this app's cart is local-state-only
  (`CartManager`) with no queryable server-side per-item cart table —
  confirmed by checking; `CartSyncManager` syncs to a JSON blob, not a
  relational table.
- `limit` — same min/max clamping convention every other listing
  endpoint in this codebase uses.

Also applies `is_menu_item_available_now()`'s time-window filter (same
as every other item-listing surface) and returns migration 94's
`unit_type`/`unit_quantity` fields for display consistency with
everything built in item #17's session.

**Two real bugs caught and fixed during writing, before shipping** —
both from assuming a plausible-sounding function name instead of
checking the codebase's actual one first:
- Used `respond_success()` initially — doesn't exist. The real
  function is `respond_ok()` (confirmed by checking
  `popular-items.php`'s own final line).
- Used `ApiClient.customerService()` initially — doesn't exist. The
  real method is `ApiClient.create()` (confirmed by checking
  `CartSyncManager.kt`'s own usage).

Both were caught by grepping this codebase's own working code for the
real name rather than trusting a first guess — flagging this
explicitly since it's exactly the kind of small, easy-to-miss error
that would have failed silently or thrown a fatal error at runtime if
shipped unchecked.

**Customer app (Android):**
- `Models.kt` — new `SuggestedItemsResult`/`SuggestedItem` +
  `toMenuItem()`, deliberately terser than `MenuItem` (no
  addons/variants — same "terser than MenuItem, defaults fill the
  rest" shape `OfferBrowseItem` already establishes), since tapping
  "+" on a suggestion goes straight to `CartManager.add()` and never
  opens the full item-detail sheet.
- `ApiService.kt` — new `getSuggestedItems()` call.
- New `item_cart_suggestion.xml` — compact 112dp-wide card (thumbnail,
  veg dot, name, price via `UnitLabelFormatter` for consistency with
  item #17's work, round "+" button reusing the existing
  `bg_circle_outline` drawable). Caught and fixed a second real
  mistake here too: initially referenced a `@color/surface_variant`
  that doesn't exist in this app's `colors.xml` — found by checking
  how other item thumbnails in this codebase handle a loading
  background (they don't set one at all, relying on Coil's own
  placeholder), so removed the invalid reference rather than inventing
  a new color.
- New `CartSuggestionAdapter.kt` — the horizontal row's adapter,
  one-tap-add (whole card or the "+" both call the same `onAdd`
  callback) — no qty stepper, no customization sheet, since this is a
  quick nudge inside an already-busy checkout flow, not a second
  item-detail experience.
- `item_restaurant_cart_section.xml` — new suggestions section
  (heading + horizontal RecyclerView) inserted between the cart's own
  line-item list and the total/checkout divider, matching the priority
  doc's own suggested placement. `GONE` by default, with no
  error/empty state — a restaurant with nothing to suggest, or a
  failed fetch, just means the row never appears; a checkout sheet is
  the wrong place to surface an error for a "nice to have" feature.
- `RestaurantCartAdapter.kt` — rewritten to accept a
  `LifecycleCoroutineScope` (borrowed from `CartBottomSheetFragment`,
  the same "adapter borrows the host's coroutine scope" pattern
  `SavedDishAdapter` already establishes in this codebase — this
  adapter has no lifecycle of its own to launch a coroutine against)
  and an `onSuggestionAdded` callback. Each ViewHolder fetches
  suggestions on bind and tracks its own request-token so a response
  from a stale fetch (this same recycled ViewHolder rebound to a
  *different* cart before the first restaurant's call returned — a
  normal RecyclerView recycling scenario) can't overwrite what's
  currently showing.
- `CartBottomSheetFragment.kt` — updated constructor call, added the
  `lifecycleScope` import (confirmed already available in this module
  without a new Gradle dependency — checked its use elsewhere in this
  exact module, e.g. `SplashActivity.kt`, unlike the Rider app's
  equivalent gap that needed a real dependency addition in item #15's
  session).

## What was deliberately NOT built

The item-detail-page placement (a similar row below add-ons/the
Add-to-cart button, scoped to the item being viewed's restaurant) —
explicitly deferred by the app owner's own choice, not a scope cut
made unilaterally. The new endpoint and Android model
(`SuggestedItem`/`toMenuItem()`) are already reusable as-is for that
placement — picking it up later should only need a new UI call site
inside `ItemDetailBottomSheetFragment.kt`, no new backend work.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — no PHP
CLI, no MySQL, no Gradle, no device.

- Comment-aware balance check on the new PHP endpoint and every
  touched/new Kotlin file (5 files) — clean.
- XML well-formedness on both touched/new layouts — clean.
- Cross-checked every new `binding.<id>` reference against its
  layout's declared id — all 7 new ids match both directions.
- Manually traced the `binding.root.tag` timing in
  `RestaurantCartAdapter`'s stale-response guard to confirm the tag is
  always set before a user could plausibly tap a rendered suggestion
  (the tag assignment happens synchronously right after launching the
  coroutine, before any suspension point yields control back — a
  suggestion can only render after the async response returns, by
  which point the tag is long since set).

**Not build/device-verified.** Needs: a real Gradle build (the two
caught-and-fixed wrong-function-name bugs above are exactly the kind
of thing a build catches instantly but this sandbox's structural
checks cannot), then in-app verification specifically that: suggestions
render for a restaurant with bestseller/recommended items, adding a
suggested item correctly triggers a refetch that excludes it from the
row afterward (this depends on the cart-line-change callback correctly
triggering a rebind of the restaurant-cart card, not just a refresh of
the totals — worth a specific look), and a restaurant with nothing to
suggest shows no row at all.

## What changed

Backend (3 files): new `suggested-items.php`, `.htaccess` (new route).

Customer app (7 files): `Models.kt`, `ApiService.kt`, new
`item_cart_suggestion.xml`, new `CartSuggestionAdapter.kt`,
`item_restaurant_cart_section.xml`, `RestaurantCartAdapter.kt`,
`CartBottomSheetFragment.kt`, `strings.xml` (8 files total).

`PENDING_FEATURES_PRIORITY_2026-09-12.md` — item #18 marked
cart-placement DONE, item-detail placement explicitly still open.

## Next up

**Item #19 — Customer app Search: history + Discover (Zomato-style)
pre-search state.** Next in priority order. Item #18's item-detail
placement remains available to pick up whenever the app owner wants
it — no prior decision needed, the backend/model groundwork is already
in place.
