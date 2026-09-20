# Handover — 2026-09-15 (session 3) — Item #17 (Menu item
unit/quantity type) — DONE

## What this session did

Continued from doc 150 (item #15, rider offline handling) to the next
item: **item #17 — Menu item unit/quantity type**. This item needed an
app-owner decision on the exact enum set before coding (the priority
doc's own wording: "whatever set the app owner wants") — asked via a
tappable choice; the answer given was "sab option like zomato swiggy."

Checked whether Swiggy/Zomato publish an exact unit-of-measure enum
before assuming one — they don't; a restaurant-partner's
unit-of-measure config is a POS-side setting, not a documented public
API contract. Used the standard set actually seen across Indian
food-ordering/POS listings for the same purpose instead: `piece`
(default), `plate`, `bowl`, `dozen`, `gram`, `kg`, `ml`, `litre`.

## Investigation before coding

Read `price_cart()` (`lib/orders.php`) in full first — this was the
critical design question the priority doc itself flagged ("cart
pricing logic itself likely doesn't need to change... just the
label"). Confirmed: price stays a flat per-listing price regardless of
unit, same as how `menu_item_variants` already work (a "500g" version
and a "1kg" version of the same dish are just two separately-priced
items). This meant `unit_quantity` could safely be a free-text VARCHAR
label, not a numeric multiplier — nothing in checkout math needed to
change, only display.

Traced every place an item's fields reach a customer or a receipt
before touching code, since the priority doc's own scope note ("touches
all 3 Android apps' menu models plus the create/update API and
price_cart()'s cart-line rendering") undersold the actual surface area:

- **5 separate customer-facing item-card endpoints**, not the 1 the doc
  implied: `restaurants/menu.php` (the obvious one), plus
  `home/popular-items.php`, `home/category-items.php`,
  `search/search.php`, and — found only by grepping for every query
  touching `menu_items` — `home/offers-browse.php`. The first 4 use
  `mi.*`/`SELECT *`, so the new columns arrived "for free"; the 5th
  uses an explicit column list and needed its own two-line addition.
- **`customer/favorites.php`** (saved-dishes list) — also an item-card
  surface, also explicit columns, also missed by a narrower search.
- **`format_order()`** (`lib/orders.php`) — the single shared line-item
  formatter. Checked which endpoints call it before editing: it covers
  customer order detail/create/cancel/payment AND restaurant order
  detail/list/accept/reject/status all at once (11 call sites total).
  One edit here did the work of what would have been 11 separate
  patches if each endpoint formatted its own response.
- **Rider order endpoints** — checked and confirmed riders only ever
  see an aggregate item *count* (`SUM(quantity)`), never individual
  line items with names/units, so no rider-side change was needed at
  all — worth confirming explicitly rather than assuming.

## What was built

**Migration 94** — `menu_items.unit_type` (ENUM, NOT NULL DEFAULT
'piece') + `unit_quantity` (VARCHAR(20) NULL), plus matching
`order_items.unit_type`/`unit_quantity` (VARCHAR NULL) snapshot columns
using the exact same "freeze at order time" reasoning
`item_name_snapshot`/`unit_price` already establish on that table.

**Backend — restaurant-facing:**
- `menu-items-create.php` — validates against the 8-value allowlist,
  defaults to 'piece' for anything unrecognized or omitted (cosmetic
  field, never worth a validation error).
- `menu-items-update.php` — same partial-update pattern as every other
  field on this endpoint; `unit_quantity` follows the exact
  empty-string-clears / null-means-untouched convention
  `available_from`/`available_until` already use.
- `menu-items-list.php` — returns both fields for the edit dialog's
  prefill.

**Backend — customer-facing (all 6 endpoints touched for
consistency):** `restaurants/menu.php`, `home/popular-items.php`,
`home/category-items.php`, `search/search.php`,
`home/offers-browse.php`, `customer/favorites.php`.

**Backend — order pipeline:** `price_cart()` snapshots both fields per
line item; `orders/create.php`'s INSERT persists them;
`format_order()` returns them (covering all 11 call sites at once, see
above).

**Restaurant app (Android):**
- `dialog_add_menu_item.xml` — new unit-type dropdown (reused the
  exact `AutoCompleteTextView` + `Widget.Material3.TextInputLayout.
  OutlinedBox.ExposedDropdownMenu` pattern `dialog_add_offer.xml`
  already establishes — confirmed as existing precedent before adding
  a new UI pattern) + a quantity text field, side by side.
- `MenuFragment.kt` — dropdown populated from a fixed
  display-label/wire-value pair of lists (shared index, never
  re-sorted independently), prefilled on edit, read back and passed to
  both `createMenuItem`/`updateMenuItem` calls with the correct
  blank-handling per call (omit on create, explicit `""`-clears on
  update).
- `Models.kt` — `MenuItem`, `MenuItemCreateBody`, `MenuItemUpdateBody`
  all updated.
- `MenuItemAdapter.kt` + `item_menu_food.xml` — the restaurant's own
  menu list row now shows a small unit label (e.g. "500g", "2 Plate")
  when set, `GONE` for the plain-piece-no-quantity default so every
  pre-migration item renders identically to before. New
  `formatUnitLabel()` helper in this file's companion object.

**Customer app (Android):**
- `Models.kt` — `MenuItem`, `SearchItem`, `PopularItem`,
  `OfferBrowseItem`, `FavoriteItem` all gained the two fields (all
  defaulted so an older cached response without them still
  deserializes, matching every other optional field's own convention
  on these models); `SearchItem.toMenuItem()`/`PopularItem.
  toMenuItem()`/`OfferBrowseItem.toMenuItem()` all updated to carry
  the fields through.
- New `util/UnitLabelFormatter.kt` — one shared formatter
  (`formatPriceWithUnit()` for the common "₹120 (500g)" composed
  case, `formatUnitLabel()` for the bare label) rather than
  duplicating the same logic across 5 different adapter files. Note:
  this is a *separate* copy from the Restaurant app's own
  `MenuItemAdapter.formatUnitLabel()` — 2 different Android modules
  with no shared library between them, kept in sync manually. If a
  3rd unit-type value ever needs to be added to the enum, both copies
  need the same edit — flagging this now so it isn't discovered as a
  surprise later.
- `MenuAdapter.kt` (restaurant-detail menu screen),
  `PopularItemsAdapter.kt` (Home), `SearchResultsAdapter.kt` (Search),
  `OfferBrowseAdapter.kt` (Offers browse) — all 4 now show the
  composed "₹120 (500g)" price line via the shared formatter.
- `SavedDishAdapter.kt` (Saved dishes) — different display shape (a
  single format-string combining price + restaurant name, no room for
  a 3rd slot without changing the string for every existing caller),
  so the unit is appended to the restaurant-name segment instead:
  "from Restaurant · 500g" — no string-resource change needed, reads
  naturally, and the bare-price/no-unit case (the default) looks
  exactly like before.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — no PHP
CLI, no MySQL, no Gradle, no device.

- Comment-aware brace/paren/bracket balance check on every touched PHP
  file (10 files) and every touched/new Kotlin file (2 Restaurant app,
  8 Customer app) — all clean.
- XML well-formedness check on both touched layouts — clean. Found and
  fixed a missing `tools:` namespace declaration on
  `item_menu_food.xml` (needed it for a new `tools:text` preview
  attribute that wasn't there before — the file simply never used the
  `tools:` namespace until this change).
- Cross-checked every new `binding.<id>` reference against its
  layout's declared id (`inputItemUnitType`, `inputItemUnitQuantity`,
  `itemUnitText`) — all match both directions.
- Manually re-verified the migration SQL's paren-balance after the
  automated checker false-positived on a `--` line comment containing
  a stray apostrophe (not a real syntax issue — confirmed by eye).

**Not build/device-verified.** Needs: a real multi-module Gradle build
(3 Android apps + the shared migration all touched in one session is
the largest single change surface this session produced — the biggest
risk is a Kotlin compile error none of these structural checks can
catch), then an actual round trip: create a "500g" item in the
restaurant app, confirm it renders correctly across all 5 customer-app
surfaces (restaurant menu, Home popular, Home category, Search, Offers
browse) plus the saved-dishes list, place an order containing it,
confirm the snapshot survives correctly on the order-detail screen in
both the customer and restaurant apps. Recommended before more Android
work stacks up on top of this alongside item #8 and item #15's own
pending device passes.

## What changed

Backend (10 files): `94_migration_menu_item_unit_type.sql`,
`menu-items-create.php`, `menu-items-update.php`,
`menu-items-list.php`, `restaurants/menu.php`, `home/popular-items.php`,
`home/category-items.php`, `search/search.php`,
`home/offers-browse.php`, `customer/favorites.php`, `lib/orders.php`,
`orders/create.php` (12 files total, counting the migration).

Restaurant app (5 files): `dialog_add_menu_item.xml`,
`item_menu_food.xml`, `MenuFragment.kt`, `MenuItemAdapter.kt`,
`Models.kt`, `strings.xml` (6 files).

Customer app (7 files): `Models.kt`, `MenuAdapter.kt`,
`PopularItemsAdapter.kt`, `SearchResultsAdapter.kt`,
`OfferBrowseAdapter.kt`, `SavedDishAdapter.kt`, new
`util/UnitLabelFormatter.kt` (7 files).

`PENDING_FEATURES_PRIORITY_2026-09-12.md` — item #17 marked DONE with
full detail.

## Next up

**Item #18 — Cart + item-detail page "add more items" / upsell
suggestions from the same restaurant.** Next in priority order, no
prior decision needed to start investigating scope.
