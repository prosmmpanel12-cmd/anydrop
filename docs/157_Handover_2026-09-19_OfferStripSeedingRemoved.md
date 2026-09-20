# Handover — 2026-09-19 — Offer-strip demo seeding removed from the
cron (item #22 follow-up #2, same day as doc 156)

## What happened

Right after doc 156 (bestseller/spicy/kids-choice/discount controls
built, cron's per-item steps retired), the app owner asked what the
cron's remaining offer-seeding step actually did before deciding
whether to keep it. On inspection: it inserted fake "60% OFF up to
₹120"-style placeholder text — no real discount behind it — into
`restaurant_offers` for any restaurant with zero rows there, purely so
the Customer app's offer strip had something to show. No admin or
restaurant screen writes real content into that table; this cron was
the only thing that ever did.

**Decision:** remove the seeding rather than keep showing fake text
indefinitely. The strip stays empty until a real control exists — which
turned out to be the very next thing built, same day (see doc 158,
item #27: real `promo_offers` now feed the strip directly, making this
retirement's "empty until a real control exists" caveat resolved within
the same session rather than left open).

## What changed

`backend/crons/auto-update-bestseller-discount.php` rewritten again —
only the "Frequently reordered"/"No packaging charges" restaurant-tags
step remains (renumbered Step 1). Docblock rewritten to document both
retirements (per-item flags from doc 156, offer seeding from this doc).
Filename kept as-is (not renamed) so any existing external
pinger/bookmark hitting this URL doesn't break.

Confirmed this is unrelated to the actual working coupon-based offers
engine (`offers-create.php`/`-list.php`/`-update.php`, writes to the
separate `promo_offers` table) — untouched by this or any of today's
other changes.

`PENDING_FEATURES_PRIORITY_2026-09-12.md` item #22's write-up updated
with this follow-up. `recall.md` entry added same day.

## Verification performed

Brace/paren balance check on the rewritten cron file. No
build/device verification (standing sandbox ceiling, no PHP CLI here).

## Next up

Same day, immediately after this: item #27 (doc 158) — real restaurant
offers feed this same strip, with an animated ticker for multiple
offers.
