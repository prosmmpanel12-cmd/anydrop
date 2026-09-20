# Handover — 2026-09-19 — Item #28 (real, restaurant-controlled
"No packaging charges" tag) — DONE

## What this session did

Fourth piece of today's item #22 thread. After item #27 (real offers
feeding the customer-facing strip), the app owner asked to do the same
"make it real" treatment for the other tag the now-reduced demo cron
still randomly assigns: "No packaging charges".

Checked before writing anything (same discipline as items #22/#27):
`packing_charge` is populated purely from a single platform-wide
setting, `packing_charge_flat` (`lib/orders.php`'s `price_cart()`).
There is no per-restaurant packaging-fee concept anywhere in this
codebase — the fee, whatever it's set to, is identical for every
restaurant. A per-restaurant "No packaging charges" tag had nothing
real underneath it; it could never have legitimately varied
restaurant-to-restaurant without a real per-restaurant control existing
first. Surfaced this and offered two directions; app owner picked the
bigger one: let a restaurant decide whether IT absorbs the platform fee
instead of passing it to its own customers.

## What was built

**`backend/sql/95_migration_restaurant_packing_charge_waiver.sql`** —
new `restaurants.waives_packing_charge` (`TINYINT(1) NOT NULL DEFAULT
0`), idempotent conditional-ALTER pattern (same as migrations 48/49).
Defaults false for every existing row, so applying this migration
changes no restaurant's checkout total by itself — a restaurant has to
actively opt in.

**`backend/lib/orders.php`**, `price_cart()` — the `packing_charge`
computation now checks `$restaurant['waives_packing_charge']` (already
available — this function already does `SELECT * FROM restaurants` a
few lines earlier for the delivery-fee lat/lng lookup) and returns
`0.0` when true, `get_setting('packing_charge_flat', 0)` unchanged
otherwise. This is the ONE place `packing_charge` is computed in the
whole backend (confirmed by grep before editing) and feeds both the
`cart/validate.php` preview and real order placement, so this single
change is authoritative everywhere — no other file needed touching for
the actual checkout-affecting behavior.

**`backend/api/v1/restaurant/profile-update.php`** — new optional
`waives_packing_charge` field. Deliberately the simplest kind of field
handling on this endpoint (no floor check like `min_order_amount`, no
admin-review queue like `address`) — a restaurant can flip this
instantly, take-effect-immediately, same as `is_available`-style
toggles elsewhere in this codebase. The interesting part: toggling it
also syncs the restaurant's own row in `restaurant_tag_map` for the
`no_packaging_charges` tag id (`INSERT IGNORE` when turning on, `DELETE`
when turning off) — chosen deliberately over adding a new "is this tag
real or random" branch to every read site. Every place that currently
displays restaurant tags (`restaurants/list.php`, `restaurants/menu.php`,
`search/search.php`, `home/category-items.php` — grepped all 4 before
deciding this) already just JOINs `restaurant_tag_map` with no
awareness of how a mapping got there; keeping that the single source of
truth meant **none of those 4 files needed to change at all** — only
how the mapping gets written changed (a restaurant's own toggle now,
instead of a cron's random dice roll), not how anything reads it.
Migration-14-not-run-yet is handled the same defensive way the retired
cron itself used to check — the real `waives_packing_charge` column
still saves regardless; only the display-tag sync is skipped in that
case.

**`restaurant/.../network/Models.kt`** — `waivesPackingCharge` added to
both `RestaurantProfileDetail` (default `false`) and `ProfileUpdateBody`
(default `null` — but see note below, this screen always sends a real
value, never relies on the null-means-unchanged convention the way
`min_order_amount`'s blank-field case does).

**`restaurant/.../ui/account/EditProfileActivity.kt`** — new "Free
packaging for customers" switch, populated from
`profile.waivesPackingCharge` in `populate()`, always sent (not
optional) in `save()`'s `ProfileUpdateBody` construction — once the
screen has loaded, the switch always reflects a real current on/off
state, so there's no scenario where "leave unchanged" is the right
thing to send from this particular screen (unlike a text field that
might be left blank on purpose).

**`restaurant/.../res/layout/activity_edit_profile.xml`** — new switch
row + one-line explanatory caption, placed directly below the minimum
order amount field. Two new strings
(`label_waives_packing_charge`, `hint_waives_packing_charge`).

## What was deliberately NOT built

- **`frequently_reordered`** — the other tag the cron still randomly
  assigns. Not addressed this round; the app owner only asked about
  packaging. Whatever "real" signal that tag should eventually be
  derived from (actual reorder-rate data, most likely) is a separate,
  bigger question — flagged here for whenever it comes up, not started.
- **No commission/ledger change.** "Restaurant absorbs it" here means
  only that the customer's bill doesn't carry the packing-charge line
  item for that restaurant's orders — nothing about what the restaurant
  is paid or owed changed. Whether a restaurant that waives this fee
  should be compensated differently is a distinct ledger/commission
  question, out of scope for "make the tag real" and not something the
  app owner asked for.
- **No Customer app code changes.** Genuinely zero — the tag-rendering
  path in `RestaurantDetailActivity.kt` was already generic over
  whatever `restaurant.tags` contains; confirmed this by reading that
  code again before concluding no change was needed, rather than
  assuming.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session today — no PHP CLI, no
MySQL, no Gradle, no device.

- Grepped the entire backend for `packing_charge`/`packaging` before
  writing anything, to confirm there really was only one computation
  site and no hidden per-restaurant override already existed somewhere
  this session might have missed.
- Grepped all 4 real read sites of `restaurant_tag_map`/`restaurant_tags`
  (plus the seed script and the cron) to confirm the "zero read-site
  changes needed" claim above rather than asserting it from memory.
- Confirmed `price_cart()` already fetches the full `restaurants` row
  (`SELECT *`) before this session's edit, so `waives_packing_charge`
  is available the moment the migration runs, with no second query
  needed.
- Brace/paren balance check on all 3 touched PHP files (migration file
  has no braces to check beyond the SQL itself, eyeballed for
  correctness against migration 49's exact idempotent-ALTER shape).
- Brace/paren balance check on the touched Kotlin files
  (`Models.kt`, `EditProfileActivity.kt`).
- XML well-formedness check on the touched layout and strings files.
- Grepped the layout file and the Kotlin file to confirm
  `switchWaivesPackingCharge`'s id matches on both sides.
- Confirmed `text_primary`/`text_secondary` (not `anydrop_text_primary/
  secondary`, an assumption this session almost shipped before
  checking `colors.xml`) are this app's real color resource names.

**Not build/device-verified.** Needs, in order once a real environment
exists:
1. Run migration 95 against a real DB, confirm the idempotent guard
   behaves correctly re-run twice.
2. PHP lint (`php -l`) on `profile-update.php` and `lib/orders.php`.
3. A live click-through: toggle the new switch on for a restaurant,
   confirm `restaurant_tag_map` actually gets a new row (not just that
   the API call succeeds), confirm that restaurant's Customer-app
   detail page now shows the "No packaging charges" pill, then toggle
   it off and confirm the row is removed and the pill disappears.
4. Place a real test order against a restaurant with the toggle on,
   confirm `packing_charge` is genuinely `0.00` on that order's
   breakdown (both the `cart/validate.php` preview and the placed
   order), and confirm a restaurant with the toggle off still gets
   whatever `packing_charge_flat` is currently set to.
5. A real Android build for the Restaurant app to confirm
   `ActivityEditProfileBinding` picks up the new switch id without
   issue and the new row lays out sensibly under the minimum-order
   field.

## What changed

Backend (4 files, 1 new): new
`backend/sql/95_migration_restaurant_packing_charge_waiver.sql`,
`backend/lib/orders.php`,
`backend/api/v1/restaurant/profile-update.php` — `profile-get.php`
needed NO code change (its existing `SELECT *` picks up the new column
automatically).

Restaurant app (3 files): `network/Models.kt`,
`ui/account/EditProfileActivity.kt`,
`res/layout/activity_edit_profile.xml`,
`res/values/strings.xml` — 4 files total, corrected count.

Customer app: no files changed.

`PENDING_FEATURES_PRIORITY_2026-09-12.md` — new item #28, marked DONE.

## Next up

Per the priority doc's remaining order, **item #20 — Restaurant menu
screen two-way category chip/scroll sync** is still the only item left
in the original batch with no dependency on anything built across
today's four sessions.
