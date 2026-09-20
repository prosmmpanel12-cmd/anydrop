# Handover — 2026-09-13 — Architecture docs merged + cart/item upsell added to priority list

## What this session did

Two explicit asks: (1) merge `docs/AnyDrop_Admin_Management_Plan.md`
and `docs/AnyDrop_Current_Admin_Gaps_India_Scale.md` into one worked
plan rather than leaving them as a flagged-but-untouched note (doc
143's earlier pass had only flagged their existence); (2) add a cart +
item-detail-page upsell/suggestion feature to the priority list. Also
checked the `docs/imp/` folder the app owner referenced.

No app/backend code was written this session — pure research +
priority-doc restructuring, same as the previous session.

## The `docs/imp/` folder — checked, kept separate on purpose

Three docs: `AnyDrop_Admin_PHP_and_V1_Dependencies.md`,
`AnyDrop_Scalable_Architecture_and_Migration_Plan.md`,
`AnyDrop_V1_V2_Migration_Options.md`. All three are about a **PHP V1 →
Node.js V2 backend migration strategy** — API versioning, gateway
routing, storage/cache/queue abstractions, sharding, whether the admin
panel should stay PHP (their answer: yes, keep it PHP) — a completely
different axis of work from the admin geographic-scope/RBAC docs. Did
**not** merge these into the same plan as the other two, since
conflating an infra-migration project with an admin-permissions
project would blur two genuinely separate initiatives. Flagging this
choice explicitly in case the app owner actually wants the `/imp` docs
worked into the priority list too as their own track — that wasn't
asked for this session, just noted as read.

## The merged admin architecture plan

New doc: **`docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md`**.

Both source docs (`AnyDrop_Admin_Management_Plan.md`,
`AnyDrop_Current_Admin_Gaps_India_Scale.md`) turned out to describe the
**same initiative** from two angles — one an architecture proposal, the
other a gap analysis against it — checked once against
`anydrop_project_v31.zip` and never re-verified since. Went through
every P0/P1/P2 item in the gaps doc's own final matrix and checked it
against current code rather than trusting either doc's age:

**Confirmed already done** (mostly by this week's Item #9 sessions,
some older): admin geographic scope + server-side enforcement (Item
#9), pricing/COD/payment-restriction hierarchical inheritance (all 3
verified to walk `service_areas.parent_id` to the root, more-specific
-wins), area merge/archive safety, and most of location-aware
analytics.

**2 concrete, still-open gaps sharp enough to promote into the
priority list as their own numbered items:**
- **Commission hierarchy doesn't walk the area tree** — verified
  `lib/commission.php` matches `area_id = ?` exactly, unlike the other
  3 hierarchical systems which all correctly walk `parent_id`. A real,
  specific inconsistency, not a documentation guess — and the smallest
  fix on the list since 3 working reference implementations already
  exist to copy the pattern from.
- **Controlled admin creation is missing** — verified `roles.php`'s
  `create_admin` handler has no check on which role/scope one admin
  can grant another. Any admin who can reach that page can create a
  brand-new Super Admin at platform-wide scope. Sharpest concrete
  finding in this whole review.

**1 more found during the same pass, previously untracked anywhere:**
`backend/scripts/seed-admin.php` is a live, web-accessible file gated
only by a hardcoded default key (`?key=SEED_ME`) — its own header
comment says to delete it after use, but nothing enforces that. Not in
`security.md`, not in the priority doc before this session. Added as a
new P0 item (item #5) since it's a real, live security exposure, not
a feature gap.

**Everything else from both source docs** (GST/tax architecture, a
formal state/city role-naming convention, admin 2FA, global-vs-local
settings separation, global search, bulk operations, city-launch
wizard) is catalogued in the merged plan doc with its current verified
status, but deliberately **not** broken into individual numbered
priority-list items — several are large sub-projects in their own
right (GST especially deserves its own dedicated planning pass, likely
with an accountant/tax consultant), and how far to pursue the rest is
a strategic scope call (how many states/cities, how soon) rather than
something to assume and start building. The merged plan doc ends with
its own recommended sequencing opinion for whichever of those the app
owner wants to pick up next.

## Cart + item-detail page upsell/suggestions — new priority item #17

Explicit app-owner ask: suggestions when viewing a restaurant's cart,
and "add this item" style suggestions on the item-detail page. Checked
code first:
- `CartBottomSheetFragment.kt` (142 lines) — only shows restaurant
  cards + Checkout buttons, no suggestion row anywhere.
- `ItemDetailBottomSheetFragment.kt` — has a genuine **add-ons**
  concept (extra toppings/customizations on the *same* item via
  `menu_item_addons`), which is a different feature from what's
  missing — suggesting *other, separate* menu items, the way
  Zomato/Swiggy show "frequently bought together" rows.
- `backend/api/v1/home/popular-items.php` already exists but is
  home-feed-wide (bestsellers/recommended across all restaurants), not
  scoped to one restaurant or aware of what's already in the cart.

Added as item #17 — likely needs a restaurant-scoped variant of
`popular-items.php`'s existing query (reusing the same
`is_bestseller`/`is_recommended` flags, not new schema) plus new UI
rows on both the cart card and the item-detail sheet.

## Priority doc renumbering

Net change: 3 items inserted into P0/P1 (#5 seed-admin, #10 commission
fix, #11 controlled admin creation) plus 1 more (#17 cart/item
upsell) — old 20-item list became 24. Renumbering was done in
carefully-scoped Python passes (exact-string-match, count-verified
before writing) rather than a blanket sed, specifically to avoid the
classic "renumber 9→10 and accidentally also turn an unrelated '19'
into '110'" class of bug. Also did a full pass afterward checking every
internal "item #N" cross-reference throughout the doc (there were
several — e.g. item #8's own text referencing "item #7" from before
the renumber) and corrected each one against the final numbering,
rather than leaving self-references stale. The old "two large planning
docs — flagging, not adding" closing section was rewritten to point at
the new merged plan doc instead of just re-stating that they exist.

## What changed

- **New:** `docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md`
- **Changed:** `PENDING_FEATURES_PRIORITY_2026-09-12.md` — 4 new items
  (#5, #10, #11, #17), full renumbering 1→24, closing section rewritten

No code changes this session.

## Next up

Priority order now has: #2 (verification pass, still the standing
top-of-P0 recommendation), #5 (seed-admin fix — cheap, isolated,
real security exposure), #10/#11 (commission fix + controlled admin
creation — both concrete and scoped), then the rest as before. The
app owner may want to jump straight to any of the newly-added items
(#5, #10, #11, #17) rather than the strict top-down order, same
open question as last session's new items.
