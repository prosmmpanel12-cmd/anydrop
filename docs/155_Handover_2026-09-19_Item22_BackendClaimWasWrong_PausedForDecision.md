# Handover — 2026-09-19 — Item #22 (Restaurant app menu item
bestseller/spicy/kids-choice/discount toggles) — PAUSED, needs an
app-owner decision before any code is written

## What this session did

Continued from doc 154 (item #21, category icon upload) to **item
#22** per the priority doc's "next up" note. Per this project's own
stated method ("every claim cross-checked against actual code rather
than trusted at face value"), read the actual create/update endpoints
and models before writing any UI code — and the priority doc's own
premise for this item turned out to be wrong.

## What the priority doc claimed vs. what the code actually does

The doc said the backend "already accepts and writes
`is_bestseller`/`is_spicy`/`is_kids_choice`/`discount_percent`" and
that only the Android UI control was missing. Checked all three
layers:

- **`backend/api/v1/restaurant/menu-items-create.php`** — its own
  docblock states outright: *"discount_percent/is_recommended/
  is_bestseller aren't settable here — MenuItemCreateBody doesn't
  expose them (no UI for them yet per MenuFragment's dialog); they
  default to their schema defaults (0/0/0)."* The `INSERT` hardcodes
  `0, ..., 0, 0` for these columns and the JSON response hardcodes
  `false`/`false`/`0.0`. `is_spicy`/`is_kids_choice` aren't referenced
  anywhere in this file.
- **`backend/api/v1/restaurant/menu-items-update.php`** — grepped the
  entire file for all 4 field names: zero matches in the
  `array_key_exists($body, ...)` block that handles every other
  editable field (`name`, `price`, `is_veg`, `is_available`, etc.).
  Sending any of these 4 keys in a PATCH body today does nothing.
- **`restaurant/.../network/Models.kt`** — `MenuItemCreateBody` and
  `MenuItemUpdateBody` (the *write* models) don't expose any of the 4
  fields. Only `MenuItem` (the *read* model) has `isBestseller`/
  `discountPercent` — and even that model has no `isSpicy`/
  `isKidsChoice` field in any form.

So this was never "backend done, Android UI missing" — there is no
settable path for these fields anywhere in the stack yet.

## The bigger problem found underneath that

`backend/crons/auto-update-bestseller-discount.php` is the only thing
that currently writes any of these 4 columns. Its own docblock
describes items 3 and 4 of what it does as an explicit **demo/test
placeholder**: "Discounts are a business/pricing decision... this
script's discount logic is explicitly a DEMO/TEST placeholder" and the
identical framing for spicy/kids-choice. The code backs this up — every
run does:

```php
$db->prepare("UPDATE menu_items SET is_bestseller = 0, discount_percent = 0, is_spicy = 0, is_kids_choice = 0
              WHERE restaurant_id = ? AND deleted_at IS NULL")
   ->execute([$restaurantId]);
```

...then randomly reassigns `is_spicy`/`is_kids_choice`/
`discount_percent` to a random slice of each restaurant's items
(bestseller is at least ranked off real order history when any
exists). The file's own header says it's "safe to re-run" and even
suggests wiring it up as a recurring pseudo-cron endpoint later — this
is not a one-time seed script that gets deleted after use, unlike
`seed-admin.php`/`seed-test-data.php`.

**The conflict:** if item #22 ships restaurant-side manual toggles for
these 4 fields exactly as originally scoped, the next time this cron
runs (which the codebase treats as routine, not exceptional), every
restaurant's manually-set bestseller/spicy/kids-choice/discount values
get silently overwritten with random demo data. A restaurant owner
would have no way to know their setting didn't "stick," and no error
would ever surface — this would look like a bug in the new feature, not
in the cron.

## Why this session stopped here instead of coding around it

Picking a fix unilaterally (e.g., just deleting the cron's per-item
steps, or inventing a "manually set" flag) is a real product decision
this project's own precedent (see item #26, restaurant self-service
payout requests) treats as something to surface rather than assume.
Two materially different directions are both reasonable:
- Keep the cron for restaurants that haven't set anything yet
  (useful default/demo behavior), and have it skip any item a
  restaurant has explicitly touched (needs a small schema/flag
  addition per touched field).
- Decide the cron's job is done now that real per-item data exists to
  ship a real control, and retire its bestseller/spicy/kids/discount
  steps entirely (its other steps — offer seeding, restaurant tags —
  are independent and additive, not part of this conflict).

## What changed

`PENDING_FEATURES_PRIORITY_2026-09-12.md` — item #22 rewritten with
the corrected finding and the decision needed before coding (no longer
says "DONE" or implies small scope).

`recall.md` — session entry added.

No code changed this session — nothing in `backend/` or either Android
app was touched, since writing the create/update field-handling now
would ship a feature the existing cron is documented to erase on its
next run.

## Next up

Once the app owner answers the cron question above, item #22's
corrected scope (in the priority doc) is: add the 4 fields to both
menu-item endpoints' write paths, add `isSpicy`/`isKidsChoice` to
`MenuItem` and all 4 fields to the create/update bodies in `Models.kt`,
then the 3 switches + 1 numeric field in `MenuFragment.kt`'s add/edit
dialog. If the app owner would rather leave this one for later, item
#20 (restaurant menu two-way category chip/scroll sync) is the only
other item in this batch with no dependency on anything else.
