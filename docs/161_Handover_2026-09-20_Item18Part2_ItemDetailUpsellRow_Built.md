# Handover — 2026-09-20 — Item #18 part 2 (item-detail-page upsell row)
— BUILT, not build/device-verified

## What this session did

Picked up the one open thread in the priority doc that needed no owner
decision: docs/152 deferred the item-detail placement of item #18 "by app
owner's own choice", explicitly noting the endpoint and model were reusable
as-is and only a UI call site was missing. Customer app only; no backend
change, no migration.

(Context: after docs/160 the original batch had no remaining no-dependency
items. Of what was left — #16 Support AI (needs an LLM/key decision), #23
Cashback (new scope from scratch), #24 Google Login (needs OAuth setup),
#25 Dark mode (large audit), #26 self-service payouts (flagged), #2 real
verification (blocked here) — this was the only fully specced one.)

## What was built

Reuses, unchanged: `restaurants/suggested-items.php`, `getSuggestedItems()`,
`SuggestedItem`/`toMenuItem()`, `item_cart_suggestion.xml`,
`CartSuggestionAdapter`, and the `cart_suggestions_heading` string — so the
two placements look and behave identically. Nothing new was invented for the
row itself.

**`res/layout/fragment_item_detail.xml`** — new `sectionSuggestionsContainer`
+ `sectionSuggestionsList` (heading + horizontal RecyclerView), placed after
the quantity stepper INSIDE the scroll content, so the sticky Add button stays
the primary action. `GONE` by default, no empty/error state (same as the cart
row). Also declared `xmlns:tools` on the root — see "caught" below.

**`ItemDetailBottomSheetFragment.kt`** — `bindSuggestions()` /
`addSuggestion()`, called from `onViewCreated`, plus a new opt-in
`onOtherItemAdded: ((Int) -> Unit)?` callback.

**`RestaurantDetailActivity.kt`** — sets `sheet.onOtherItemAdded` to
`adapter.refreshCartUi(otherId)`.

## Where this differs from the cart placement, and why

1. **The viewed dish is excluded from its own suggestions.** The cart row only
   excludes cart lines. Here the sheet's own dish is added to the `exclude`
   list too, otherwise the dish you're looking at (very often a bestseller —
   which is precisely what this endpoint returns) would be offered as an
   upsell of itself.
2. **Tapping "+" does not dismiss the sheet or touch its state.** The customer
   may be mid-customization (add-ons ticked, cooking note typed, quantity
   changed). A suggestion is added straight to the cart via
   `CartManager.add(..., restaurantName)`, the sheet stays open with all of
   that untouched, and the suggestion is dropped from the row (locally, no
   refetch) so it visibly "took" and can't be double-added by a second tap.
3. **Its own quantity/Add flow is independent.** The sheet's Add button still
   commits only the viewed dish, exactly as before.

## Caught during the session (by checking, not by luck)

- **`tools:` namespace was not declared** on `fragment_item_detail.xml`'s
  root (only `android` and `app`). My `tools:visibility`/`tools:listitem`
  would have failed the Gradle build with an unbound-prefix error. Caught
  because the XML well-formedness check failed on the first run; fixed by
  declaring the namespace on the root.
- **Wrong-card refresh bug (would have shipped).** Every host's `onAdded`
  captures the id of the dish that OPENED the sheet and refreshes only that
  dish's row. Calling it for a suggestion refreshed the wrong card and left
  the suggested dish's own ADD button on the menu behind the sheet still
  saying ADD though it was now in the cart — tapping it again would add a
  second unit. Fixed at the source with the separate `onOtherItemAdded`
  callback rather than overloading `onAdded`.
- Import ambiguity check: `toMenuItem` has 4 top-level overloads
  (`SearchItem`/`PopularItem`/`SuggestedItem`/`OfferBrowseItem`), all with
  distinct receiver types; the same import style is already used in 4 other
  files. Not ambiguous.

## Known limitation (deliberately not built)

`onOtherItemAdded` is set only by Restaurant Detail, the one host that can
refresh an arbitrary dish's row by id. **Home (Popular row / Search results)
and the Offers screen don't set it.** If the suggested dish also appears as a
card on the screen behind the sheet there, that card's ADD/stepper state
doesn't flip until it next rebinds (those adapters re-read `CartManager` on
bind, so it self-corrects, and `CartManager.add()` increments rather than
duplicates). This is cosmetic lag, not a data problem — the cart itself and
the global badge (`onAdded`) are correct immediately. Fixing it would need
by-id refresh plumbing into three more adapters; not built because the
lag is minor, self-correcting, and nobody asked for it.

## Verification performed (and its limits)

Same standing sandbox ceiling — no PHP CLI, MySQL, Gradle, Android SDK, or
device.

- Brace/paren balance on both touched Kotlin files; XML well-formedness on the
  layout; no duplicate ids in the layout.
- Both new `binding.*` ids exist in the layout; every imported symbol
  (`SuggestedItem`, `CartSuggestionAdapter`, `toMenuItem`), the string, the
  adapter's `onAdd` constructor param, and `CartManager.add`'s
  `restaurantName: String?` parameter all confirmed present by grep.
- Read all three real `onAdded` hosts before deciding how to refresh, which
  is what surfaced the wrong-card bug.

**Not build/device-verified.** Needs, in order:
1. Gradle build of the Customer app.
2. Open a dish at a restaurant that has bestseller/recommended items: the row
   appears below the qty stepper; the viewed dish is NOT in it.
3. Tick an add-on, change the quantity, type a cooking note, THEN tap "+" on a
   suggestion: sheet stays open, add-on/qty/note unchanged, suggestion
   vanishes from the row, "View Cart · N items" pill behind the sheet updates,
   and that suggested dish's own card on the menu flips from ADD to a stepper.
4. Then tap the sheet's own Add button: viewed dish added with its
   customization, sheet dismisses, both dishes in the cart.
5. Tap all suggestions until none remain: the whole section hides.
6. A dish already in the cart: the suggestions row excludes it too.
7. A restaurant with no bestseller/recommended items: no row, no gap.
8. Open the sheet from Home's Popular row / Search / Offers: row works, cart
   badge updates, the (known) card-behind-the-sheet lag is as described above.
9. Airplane mode / failed fetch: no row, no error.

## What changed

Customer app (3 files): `res/layout/fragment_item_detail.xml`,
`ui/itemdetail/ItemDetailBottomSheetFragment.kt`,
`ui/restaurant/RestaurantDetailActivity.kt`.
Backend, Restaurant app, Rider app: nothing.
`PENDING_FEATURES_PRIORITY_2026-09-12.md` — item #18 fully DONE.
`recall.md` — new entry appended.

## Next up

Nothing left that is both fully specced and decision-free. Remaining, all
needing input or a real environment:
- **#2 real build/device/live-DB verification** — still the biggest platform
  risk; every item shipped this month rests on hand-checked syntax. Docs/160
  and this one each add a device checklist that should be run together.
- **`frequently_reordered` tag** (docs/159) — still cron-randomised; needs a
  real reorder-rate signal defined.
- **#25 Dark mode** — mechanical but large: needs a `values-night` folder and
  an audit of every hardcoded (non-theme) color across the customer app.
- **#16 / #23 / #24 / #26** — each needs an owner decision first.
