# Handover — 2026-09-13 — Item #7 Android side, IN PROGRESS (network layer + one backend fix done, screens not yet built)

## What this session did

Continued from doc 135, which closed Item #7's backend (7a browse-list
+ 7b multi-order radius/cap) and named "Android side" as next up. This
session is a **partial** slice of that Android work — stopped partway
through by request, handing off here rather than leaving it
half-applied with no record of what's safe to build on.

### Correction to doc 135 — important for whoever continues this

Doc 135 said the main remaining piece was `RiderDashboardActivity`
getting a browse-list screen and becoming multi-order-aware. **That's
stale.** A prior session (v24 Part 2, see `RiderMainActivity`'s own
kdoc) already replaced `RiderDashboardActivity` with a bottom-nav shell
— `RiderMainActivity` + per-tab Fragments, `HomeFragment` being the
Home tab. `RiderDashboardActivity` is left registered in the manifest
but is **dead code, unreachable from anywhere in the app** (confirmed:
`grep`'d every `RiderDashboardActivity::class` reference — only
`NotificationListActivity`'s deep-link routing still points at it,
itself likely an oversight from the same v24 migration, not touched
this session since it's outside Item #7's scope).

**`HomeFragment` is the screen that actually needs Item #7's multi-order
UI.** All Android work below targets `HomeFragment` and its layout
(`fragment_home.xml`); `RiderDashboardActivity` was only touched enough
to keep it compiling (see below), not reworked.

### A real backend gap doc 135 didn't flag

While wiring the Android side, found that `orders-current.php` (the
endpoint backing the dashboard's "current delivery" card) returns a
single nullable order (`ORDER BY o.id DESC LIMIT 1`) — a leftover from
before Item #7b, when a rider could only ever have one active order at
all. Now that `is_rider_eligible_for_multi_order()` lets a rider hold up
to `rider_max_active_orders` (3) concurrent orders, this endpoint
needed to become a list too, or the Android side would have nothing to
build the multi-order card list from. Fixed this session, in scope for
Item #7 rather than filed separately, since the Android work is blocked
without it.

## Backend — changed

- **`backend/api/v1/rider/orders-current.php`** — response shape
  changed from `{"order": null|{...}}` to `{"orders": [...]}` (always
  an array, empty when nothing active), `ORDER BY o.id ASC` (oldest-
  accepted first, so the Android card order doesn't reshuffle between
  polls). Field set per order is otherwise unchanged. No other backend
  file calls this endpoint's response shape directly (checked
  `admin/riders.php`'s own comment referencing "orders-current.php's
  own ORDER BY" — that's a comment on a *similar* query pattern in the
  admin rider list, not a caller of this endpoint, so it's unaffected
  and untouched).
- **`docs/02_API_Contract.md`** — added a line noting this shape change.

## Android — changed (network layer + one dead-code compile fix)

- **`network/Models.kt`**:
  - `CurrentOrderResult(val order: CurrentOrder?)` →
    `CurrentOrdersResult(val orders: List<CurrentOrder> = emptyList())`,
    matching the backend change above.
  - New `OrdersAvailableListResult(val orders: List<AvailableOrderItem>)`
    + `AvailableOrderItem` — the model for Item #7a's browse-list
    endpoint. Deliberately not a reuse of the existing `Offer` model:
    an `Offer` carries `assignment_id`/`expires_in_seconds` (the system
    picked this rider for it, with a response countdown); an
    `AvailableOrderItem` has neither — no assignment row exists until
    the rider actually taps Accept.
- **`network/ApiService.kt`**:
  - `getCurrentOrder()` return type updated to `CurrentOrdersResult`.
  - New `getOrdersAvailableList()` → `GET rider/orders-available-list.php`.
- **`service/RiderOrderPollingService.kt`** — `pollForOffer()` used to
  return early ("an active delivery means no offer will ever come
  back") the instant `getCurrentOrder()` returned a non-null order —
  true before Item #7b, false now: a rider under the active-order cap
  with all active-order restaurants inside the resolved multi-order
  radius can still be offered a genuinely new order. Removed the early
  return; `getAvailableOffer()` is now always checked. Kept
  `activeOrderIdForLocation` (drives the location-ping cadence) fed
  from `orders.firstOrNull()?.id` — which specific active order doesn't
  matter for that purpose, only whether one exists.
- **`ui/dashboard/RiderDashboardActivity.kt`** — dead code (see
  correction above), **not** reworked for multi-order. Patched with the
  minimum change to keep it compiling against the new
  `CurrentOrdersResult` shape: takes `.orders.firstOrNull()`, preserving
  its original single-card behavior exactly. Left registered in the
  manifest, still unreachable, same as before this session.
- **`res/layout/item_current_order.xml`** (new) — the RecyclerView row
  layout `HomeFragment`'s multi-order list will use: fragment_home.xml's
  old static `currentOrderCard` block (status pill, restaurant,
  address, meta, View Details / Mark Picked Up / Mark Delivered
  buttons), extracted unchanged visually, IDs de-prefixed
  (`currentOrderStatusPill` → `orderStatusPill`, etc.) since the old
  static view group these came from no longer exists once
  `fragment_home.xml` is updated to use this as a RecyclerView item.
  **`fragment_home.xml` itself has NOT been updated yet** — it still
  has the old static `currentOrderCard` LinearLayout as of this
  handover. This new file exists but has no inflater/adapter pointing
  at it yet.

## Explicitly NOT done this session — the actual remaining work

None of Item #7a's rider-facing screen exists yet. In priority order
for whoever continues:

1. **`HomeFragment.kt` rewrite** — replace the single `activeOrder:
   CurrentOrder?` field with a list, back a RecyclerView (bound to the
   new `item_current_order.xml`) instead of the static card, and update
   `pollDashboardState()` to call the now-list-shaped
   `getCurrentOrder()` and render 0..N cards instead of one. The
   pickup/deliver/view-detail handler functions
   (`markPickedUp`/`deliverOrder`/`showPickupOtpDialog`/
   `showDeliveryOtpDialog`) are already parameterized on a specific
   `CurrentOrder` — no change needed there, just wire an adapter's
   per-row callbacks to call them with that row's order instead of the
   single `activeOrder` field.
2. **`fragment_home.xml`** — swap the static `currentOrderCard`
   LinearLayout for a RecyclerView (`tools:listitem="@layout/item_current_order"`,
   matching the `activity_support_tickets.xml`/`ticketsList` pattern
   already used elsewhere in this app), add a "Browse Available Orders"
   button (visible while online, regardless of current active-order
   count — server-side eligibility is the real gate, this button is
   just the entry point).
3. **New `OrdersAvailableListActivity`** — the actual Item #7a browse
   screen. Follow `SupportTicketsActivity`/`activity_support_tickets.xml`'s
   shape closely (back-arrow header, `SwipeRefreshLayout` +
   `RecyclerView` + empty-state `TextView`, no FAB dependency in this
   app). New `item_available_order.xml` (restaurant name/address,
   distance, payment method, item count, estimated earning, an Accept
   button) + a small adapter. Accept calls the existing
   `api.acceptOrder(orderId)` (same endpoint the offer-accept path
   already uses — `orders-accept.php`'s new browse-path branch handles
   it server-side, no new endpoint needed for accept itself). On the
   409 error codes specific to this path
   (`cod_limit_reached`/`multi_order_limit_reached`/`out_of_range`,
   distinct from `offer_expired`), show an inline message and drop that
   row + refresh the list rather than treating it as a generic network
   error.
4. **Manifest registration** for `OrdersAvailableListActivity`.
5. **New strings** — button label ("Browse Available Orders" or
   similar), empty-state text, and the three new 409 error messages
   above (existing strings only cover `cod_limit`-adjacent errors on
   the deposit flow, not this one — check `strings.xml` before adding
   to avoid duplicates).

## Verification performed (and its limits)

Same sandbox ceiling as every prior session — no PHP CLI, no MySQL, no
Gradle, no device.
- `orders-current.php`: no PHP linter available; eyeballed brace/paren
  balance by inspection (small, single-function-body file — low risk)
  and cross-checked the query/field-mapping against the pre-edit
  version to confirm only the `LIMIT 1` → loop change and `order` →
  `orders` key rename actually happened, no other logic drift.
- Grepped every remaining reference to the old `CurrentOrderResult`/
  `.data?.order` (singular) shape across the whole rider module to
  confirm nothing else silently broke: `RiderOrderDetailActivity` uses
  a distinct `OrderDetailResult`/`OrderDetail` model from a different
  endpoint (`orders-detail.php`) — unaffected, confirmed by inspection.
  `HomeFragment` itself still reads `.data?.order` (singular) as of
  this handover — **this is the known, not-yet-fixed break**: it won't
  compile against the new `CurrentOrdersResult` type until step 1 above
  is done. Flagging this explicitly rather than leaving it implicit —
  **the rider app does not currently build** until `HomeFragment.kt` is
  updated to match the new model. This is a deliberate handoff point,
  not an oversight: the network layer and one dependent backend fix
  were finished and are stable to build on; the consuming UI code is
  the next, clearly-scoped step.
- Not build/device-verified, same standing limitation as everything
  else in this repo.

## Next up in priority order

**Finish Item #7's Android side** — start with `HomeFragment.kt` (the
break noted above makes this the mandatory next step, not just the
priority-order one), then `fragment_home.xml`, then the new
`OrdersAvailableListActivity` screen, per the numbered list above.
Doc 135's own "if deprioritized, item #8 is next" still holds once #7
is actually finished — but #7 is mid-flight and left in a
non-compiling state, so it should be finished before anything else is
picked up, regardless of priority order.
