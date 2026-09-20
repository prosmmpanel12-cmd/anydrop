# Handover — 2026-09-13 — Item #7 Android side, COMPLETE

## What this session did

Continued from doc 136, which left the rider app in a deliberately
non-compiling state: the network layer (`CurrentOrdersResult`,
`OrdersAvailableListResult`, `ApiService.kt`) and one backend fix
(`orders-current.php` → list shape) were done, but `HomeFragment.kt`
still read the old singular `.data?.order` shape and Item #7a's browse
screen didn't exist at all. This session finished both, per doc 136's
own numbered priority list.

**The rider app now compiles again** (balance/reference-checked only —
same sandbox ceiling as every prior session, no real Gradle build
available). This closes Item #7 end to end (7a browse-list + 7b
multi-order radius/cap, backend + Android).

## Android — changed

- **`HomeFragment.kt`** (the mandatory fix) — replaced the single
  `activeOrder: CurrentOrder?` field with `activeOrders: List<CurrentOrder>`,
  backed the card area with a RecyclerView instead of the static
  `currentOrderCard` block, and updated `pollDashboardState()` to read
  `getCurrentOrder().body()?.data?.orders` (list) instead of `.order`
  (singular). The existing `markPickedUp`/`deliverOrder`/
  `showPickupOtpDialog`/`showDeliveryOtpDialog` handler functions
  needed zero changes — they already took a specific `CurrentOrder`
  parameter, exactly as doc 136 flagged; only the call site moved from
  a single button's click listener to the new adapter's per-row
  callbacks. Added a `btnBrowseAvailableOrders` click handler launching
  the new `OrdersAvailableListActivity`.
- **New `CurrentOrderAdapter.kt`** (`ui/home/`) — binds
  `item_current_order.xml` (already existed from doc 136) for each
  active order. Per-row status pill / restaurant / address / meta text
  kept as the exact same inline string concatenation
  `HomeFragment`'s old `renderCurrentOrder()` used (no string-resource
  templates existed for those two lines anywhere in this codebase —
  didn't introduce new ones mid-port). Pickup/deliver buttons toggle
  visibility per-row based on that row's own `order.status`, same
  condition the old single-card version used.
- **`fragment_home.xml`** — replaced the static `currentOrderCard`
  LinearLayout with a non-scrolling `currentOrdersList` RecyclerView
  (`tools:listitem="@layout/item_current_order"`, same pattern
  `activity_support_tickets.xml`/`ticketsList` already uses elsewhere
  in this app) and added `btnBrowseAvailableOrders` below it — visible
  regardless of current active-order count, since server-side
  eligibility (COD limit / multi-order cap / dispatch radius) is the
  real gate and is already reflected in what the browse list itself
  shows.
- **New `OrdersAvailableListActivity.kt`** (`ui/available/`) — Item
  #7a's browse-and-pick screen. Follows `SupportTicketsActivity`'s
  shape (back-arrow header, `SwipeRefreshLayout` + `RecyclerView` +
  empty-state `TextView`) minus that screen's bottom action button,
  since Accept lives per-row here instead of being a single
  screen-level action. Calls the existing `api.acceptOrder(orderId)` —
  same endpoint the sequential-offer accept path already uses,
  confirmed against `orders-accept.php`'s browse-path branch (no new
  endpoint needed). On the three 409 codes specific to this path
  (`cod_limit_reached` / `multi_order_limit_reached` / `out_of_range`,
  confirmed by reading `orders-accept.php` directly — distinct from
  the sequential path's `offer_expired`), shows an inline
  `InAppNotifier` message and drops just that row via
  `adapter.removeById()` rather than a full list refresh; falls back
  to a generic "already taken" message for any other/unknown error
  code on accept.
- **New `AvailableOrderAdapter.kt`** (`ui/available/`) — binds the new
  `item_available_order.xml` per row (restaurant/address/distance/item
  count/payment method/estimated earning/Accept button). Reused the
  existing `dashboard_offer_earning_format` string ("You'll earn ₹X")
  for the earning line rather than inventing a new one, since the
  sequential-offer card already had it and the wording fits identically
  here.
- **New layouts**: `activity_orders_available_list.xml`,
  `item_available_order.xml`.
- **New strings**: `dashboard_browse_available_orders`,
  `available_orders_title`, `available_orders_empty`,
  `available_orders_accept`, `error_order_cod_limit_reached`,
  `error_order_multi_order_limit_reached`, `error_order_out_of_range`,
  `error_order_already_taken` — checked `strings.xml` first per doc
  136's own reminder; none of these existed under any name (the
  existing `cod_limit`-adjacent strings are all on the deposit flow,
  confirmed distinct).
- **`AndroidManifest.xml`** — registered `OrdersAvailableListActivity`
  (`exported="false"`, same as every other internal screen in this
  app), placed directly after `RaiseSupportTicketActivity`'s entry.

## Explicitly NOT touched this session

- `RiderDashboardActivity.kt` / `activity_rider_dashboard.xml` — still
  dead code (unreachable except via `NotificationListActivity`'s
  stale deep-link, per doc 136's own finding), still only
  compile-patched to `.orders.firstOrNull()` from doc 136, not
  reworked for multi-order. Left exactly as doc 136 left it — reworking
  dead code was never in scope.
- `orders-current.php` / `docs/02_API_Contract.md` — backend was
  already correct as of doc 136, untouched this session.

## Verification performed (and its limits)

Same sandbox ceiling as every prior session — no PHP CLI, no MySQL, no
Gradle, no device.

- Grepped every remaining reference to `currentOrderCard`/
  `currentOrderStatusPill`/`currentOrderRestaurant`/
  `currentOrderAddress`/`currentOrderMeta` across the whole rider
  module: the only hits outside doc-comments are in
  `RiderDashboardActivity.kt` and its own `activity_rider_dashboard.xml`
  — confirmed still self-consistent (that Activity has its own
  never-touched static layout with those exact IDs) and still dead
  code, unaffected by this session's `fragment_home.xml` change.
- Grepped every remaining reference to the old singular
  `.data?.order`/`CurrentOrderResult` shape: the only hit is
  `RiderOrderDetailActivity.kt`'s `response.body()?.data?.order`, which
  reads a distinct `OrderDetailResult.order` field from a distinct
  endpoint (`orders-detail.php`) — confirmed unrelated, not a
  leftover.
- Cross-checked every view ID `HomeFragment.kt`/`CurrentOrderAdapter.kt`
  reference in `fragment_home.xml`/`item_current_order.xml`, and every
  ID `OrdersAvailableListActivity.kt`/`AvailableOrderAdapter.kt`
  reference in the two new layout files — all present, no typos.
- Confirmed `orders-accept.php`'s three 409 codes
  (`cod_limit_reached`/`multi_order_limit_reached`/`out_of_range`) by
  reading the file directly rather than trusting doc 136's summary
  secondhand.
- Manual brace/paren-balance check on all new/changed Kotlin and XML
  files.
- Not build/device-verified — same standing limitation as everything
  else in this repo. This is the first time `CurrentOrderAdapter` and
  `AvailableOrderAdapter` exist and have never been exercised by a
  compiler; flagging as needing a real Gradle build + device pass
  before anything else in the rider app is layered on top.

## Next up

Per doc 135's own note (now that #7 is actually finished): **Item #8**
is next in the pending-features priority list — see
`PENDING_FEATURES_PRIORITY_2026-09-12.md` for its scope. Recommend a
real Gradle build + device test of Items #6/#7 together first (two
sessions' worth of untested Android work — broadcast popup, rider
multi-order UI, browse screen — have stacked up since the last
confirmed device pass), same checkpoint reasoning doc 106 used
earlier in the rider track.
