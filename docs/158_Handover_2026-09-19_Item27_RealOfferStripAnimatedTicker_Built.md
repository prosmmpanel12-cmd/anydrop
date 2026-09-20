# Handover — 2026-09-19 — Item #27 (real restaurant offers feed the
customer-facing offer strip, animated ticker for multiple offers) —
DONE

## What this session did

Third piece of work in today's item #22 thread. After the demo cron's
per-item flags (doc 156) and its fake offer-strip text (recall.md
entry) were both retired, the app owner asked for the natural
follow-up: make a restaurant's own real, created offers actually show
in that now-empty strip, with an animated cycle when there's more than
one.

## What was built

**`backend/lib/offers.php`**:
- New `get_offer_strip_for_restaurant(PDO $db, int $restaurantId, int
  $customerId): array`, placed right after
  `get_browsable_offers_for_restaurant()` (its closest sibling — same
  eligibility-checking shape, deliberately broader scope). Full
  reasoning is in its own kdoc; short version: pulls real
  `promo_offers` rows, checks date/time/customer eligibility (not
  min-order or usage limits — same "badge exists, checkout is
  authoritative" split the sibling function already documents),
  includes `free_delivery` and `coupon_based` offers unlike the sibling
  (a strip is marketing, not a per-item claim), and returns the exact
  same `{id, title, description}` shape the old `restaurant_offers`
  table query used to produce, so nothing downstream needed a shape
  change.
- Added a `free_delivery` case to `offer_badge_label()`'s switch.
  Checked every existing caller (`search.php`, `offers-browse.php`,
  `popular-items.php`, `menu.php`'s item badges, `coupons/list.php`) —
  none of them currently reach this function with a `free_delivery`
  offer in practice, so this is a pure addition, not a behavior change
  for any existing caller. Needed because the new strip function is the
  first caller that legitimately passes one through, and without a
  dedicated case the switch's `default` branch would've returned
  `$offer['title']` — duplicating the strip's own title half in its
  description half.

**`backend/api/v1/restaurants/menu.php`** — swapped the old
`restaurant_offers` table query for a single call to
`get_offer_strip_for_restaurant()`. The response-building `array_map`
that used to cast/reshape the raw DB row is now redundant (the new
function already returns the right shape) and was simplified away.

**`customer/.../ui/common/OfferStripCarouselView.kt`** — new class,
modeled directly on `RestaurantBannerCarouselView`'s lifecycle
(`onAttachedToWindow`/`onDetachedFromWindow` start/stop, same
`INTERVAL_MS = 4500L`, same "2+ = auto-advance, 1 = static, 0 = caller
hides the view" shape) but built on `TextSwitcher` instead of a raw
`ImageView` swap, since text needs a text-appropriate transition. Uses
two new animation resources
(`res/anim/offer_strip_text_in/out.xml` — fade + a short 10dp
upward slide, modeled on this app's existing `splash_text_in.xml`
pattern) instead of `TextSwitcher`'s plain default fade, so it reads as
a ticker rather than a generic cross-dissolve.

**`customer/.../res/layout/activity_restaurant_detail.xml`** — the old
plain `TextView` (id `detailOffersCount`) inside the `detailOffersStrip`
row is now an `OfferStripCarouselView` with the same id and the same
weighted slot; the icon/chevron either side and the outer row's
click-to-open-bottom-sheet behavior are untouched.

**`customer/.../ui/restaurant/RestaurantDetailActivity.kt`** — the
`binding.detailOffersCount.text = getString(R.string.
detail_offers_count_format, ...)` call (built a static "N offers"
string) is now `binding.detailOffersCount.setOfferTexts(offers.map {
"${it.title} · ${it.description}" })`. `detail_offers_count_format` is
left in `strings.xml`, marked unused rather than deleted, in case a
future revert needs it.

## What was deliberately NOT built

- **No change to `promo_offers`, `offers-create.php`, or any part of
  the real offers engine.** This item only changes what a restaurant's
  *existing* real offers feed into — nothing about how they're created
  or validated changed.
- **No change to `OffersBottomSheetFragment`** (the full-list view the
  strip opens on tap) — it already renders whatever's in
  `restaurant.offers`, and that list's shape didn't change, so it picks
  up real offers automatically with no edit needed. Not opened/read
  this session to double check its own rendering assumptions beyond
  the shape match — flagged under verification below.
- **No animation/limit on how many offers cycle.** If a restaurant has,
  say, 15 live offers, all 15 cycle through at 4.5s each (67.5s per
  full loop) — no cap was requested, and RestaurantBannerCarouselView
  has no such cap for banners either, so this matches existing
  precedent rather than inventing a new limit unasked.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session — no PHP CLI, no MySQL,
no Gradle, no device.

- Brace/paren balance check on `lib/offers.php` (whole file, after the
  addition) and `menu.php`.
- Brace/paren balance check on `OfferStripCarouselView.kt` and the
  touched section of `RestaurantDetailActivity.kt`.
- XML well-formedness check on the touched layout file and both new
  animation resource files.
- Grepped every existing caller of `offer_badge_label()` across the
  backend before adding the `free_delivery` case, to confirm none of
  them currently pass it a `free_delivery` row (so the addition is
  additive, not a behavior change for anything already shipped).
- Confirmed `R.color.offer_fg` (used by the new carousel view's factory
  TextView) actually exists in `colors.xml` rather than assuming it
  from the old TextView's XML attribute.
- Confirmed no other backend file still queries the `restaurant_offers`
  table for real (grepped all of `backend/` — only comment references
  remain in `menu.php`, `lib/offers.php`, and the cron; a schema
  reference in `scripts/reset-orders.php`'s own comment, not a live
  query). The table itself was NOT dropped — nothing in this session
  changes the schema, so a future feature could still repurpose it if
  wanted; it's just unused by any live code path now.

**Not build/device-verified.** Needs, in order once a real environment
exists:
1. PHP lint (`php -l`) on `menu.php` and `lib/offers.php`.
2. A live check: create 1 real offer on a restaurant via the Restaurant
   App's existing Offers tab, confirm it shows as a static strip line
   on that restaurant's Customer-app detail page; create a 2nd, confirm
   the strip now animates between both every ~4.5s with the intended
   fade+slide feel (this session never rendered the transition, only
   reasoned about it from the Animation XML).
3. Confirm a `coupon_based` offer's strip line reads sensibly (e.g.
   "Diwali Special · 50% OFF · Use code DIWALI50") and a `free_delivery`
   offer's does too (e.g. "Weekend Perk · Free Delivery").
4. Confirm `OffersBottomSheetFragment` (untouched this session) still
   renders the full list correctly now that the underlying data is real
   offers instead of demo text — it was never opened to check this
   session, only inferred safe from the unchanged `{id, title,
   description}` shape.
5. A real Android build to confirm `OfferStripCarouselView` resolves
   correctly as a custom view in the layout inflater and the
   view-binding-generated type for `detailOffersCount` picks up the new
   class without issue.

## What changed

Backend (2 files): `backend/lib/offers.php`,
`backend/api/v1/restaurants/menu.php`.

Customer app (5 files): new
`ui/common/OfferStripCarouselView.kt`, new
`res/anim/offer_strip_text_in.xml`, new
`res/anim/offer_strip_text_out.xml`,
`res/layout/activity_restaurant_detail.xml`,
`ui/restaurant/RestaurantDetailActivity.kt`,
`res/values/strings.xml` (marked one string unused) — 6 files total,
corrected count.

`PENDING_FEATURES_PRIORITY_2026-09-12.md` — new item #27, marked DONE.

## Next up

Per the priority doc's remaining order, **item #20 — Restaurant menu
screen two-way category chip/scroll sync** is still the only item left
in the original batch with no dependency on anything built across
today's sessions.
