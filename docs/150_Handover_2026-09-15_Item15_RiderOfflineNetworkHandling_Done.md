# Handover — 2026-09-15 (session 2) — Item #15 (Rider app offline/
network handling, Deep Plan §27) — DONE

## What this session did

Continued straight down the priority list from doc 149 (this same
day's earlier session, dead payout widget fix) to the next item:
**item #15 — Rider app offline/network handling**, unchanged since
doc 148 first listed it as next-up.

Read Deep Plan §27 in full before starting (`docs/rider/Rider_Deep_Plan.md`)
rather than working from the priority doc's one-paragraph summary
alone — it has a named list of 4 required behaviors plus one explicit
critical rule that shapes how all 4 had to be built:

> Show network banner. Cache current delivery details. Keep navigation
> available using the external maps/navigation app if possible. Queue
> safe location pings for short periods only. Do not queue arbitrary
> order-state transitions without server confirmation.
>
> Critical rule: A rider may tap Confirm Pickup or Delivered offline,
> but the UI must clearly show Pending Sync and the backend must
> remain the final authority. For delivery completion, OTP
> verification should normally require an online server response.

("Keep navigation available using the external maps app" was already
satisfied — `RiderOrderDetailActivity`'s existing Navigate button opens
Google Maps/geo: intents, which work independent of this app's own
connectivity. Confirmed, not re-built.)

## Investigation before coding

- Grepped all 4 apps for any existing `ConnectivityManager`/
  `NetworkCapabilities` usage — none anywhere. This is genuinely new
  plumbing, same situation doc 148 flagged for
  RiderOrderDetailActivity's Navigate/Call intents.
- Read `location.php` in full before designing the queue — critical
  finding: the backend has **no client-suppliable timestamp field**.
  `LocationBody` has no timestamp, and the endpoint writes
  `riders.last_lat/last_lng/last_location_at` using the server's own
  `NOW()`. This meant a naive "queue everything, send it all when back
  online" design would silently corrupt the data — a burst of replayed
  stale pings would all land with the replay time, and item #4's
  `impossible_speed`/`large_jump` fraud checks
  (`lib/dispatch.php`/migration 89, built 2026-09-12) compare each new
  ping against the rider's previous stored position. A burst of
  positions with near-zero elapsed time between them is exactly what
  those checks are designed to flag — a rider who genuinely lost
  signal in a tunnel would come out the other side looking like a
  fraud case. This is why "short periods only" in the Deep Plan's own
  wording matters — it's not just about queue size, it's specifically
  about not feeding a stale-but-plausible-looking sequence into a
  system that has no way to know it's stale.
- Confirmed `RiderDashboardActivity` (dead code, unreachable, per doc
  137) has its own separate copies of `markPickedUp`/`deliverOrder` —
  touching `HomeFragment`'s versions doesn't risk a signature conflict
  there.

## What was built

**1. `NetworkMonitor` (new util)** —
`rider/.../util/NetworkMonitor.kt`. `isOnline()` for a synchronous
one-shot check (used right before an OTP-confirm call, to decide
instantly whether to even attempt it) and `observe()` for a live
`Flow<Boolean>` (used by the banner, which needs to react to changes,
not just check once). "Online" means the OS reports
`NET_CAPABILITY_INTERNET` + `NET_CAPABILITY_VALIDATED` — still just
what the OS believes, not a guarantee this app's own backend is
reachable; every network call still keeps its own try/catch.

**2. Network banner** — `RiderMainActivity` + `activity_rider_main.xml`.
Shell-level (visible across all 4 tabs, same reasoning the shared top
bar is shell-level), collected via `repeatOnLifecycle(STARTED)` so the
registered `ConnectivityManager.NetworkCallback` is torn down on stop,
not left running while backgrounded. Required adding
`androidx.lifecycle:lifecycle-runtime-ktx:2.7.0` as an explicit
dependency in `rider/app/build.gradle` — `repeatOnLifecycle` had no
prior usage anywhere in this module, so this couldn't be assumed
transitively present.

**3. Cached delivery details** — new `DeliveryCache` util
(`rider/.../util/DeliveryCache.kt`), plain SharedPreferences + Gson,
same "thin wrapper" shape `TokenManager` already establishes.
`RiderOrderDetailActivity` saves the detail on every successful load
and, on a failed load (offline or otherwise), falls back to the cached
copy **only if it matches the exact order id being viewed** — never
shows a different, stale delivery's data. A visible "Showing last
saved details — may be outdated" banner (new
`orderDetailCachedBanner` in `activity_order_detail.xml`) makes this
unambiguous to the rider. Cache is cleared only on a genuinely
server-confirmed delivery completion (inside
`HomeFragment.deliverOrder()`'s success branch) — deliberately not
guessed from a failed detail-screen load, since that can't reliably
tell "order finished" apart from "just offline right now."

**4. Queued location pings, bounded by age AND size** —
`RiderOrderPollingService`'s location loop. New `PendingLocation` data
class + a small in-memory `ArrayDeque` queue (`synchronized`, since
this service has exactly one writer — the location coroutine loop; no
need for a full concurrent-collection dependency for something this
small). `sendLocationPing()` now checks `NetworkMonitor.isOnline()`:
if offline, the reading is enqueued (bounded at 8 points,
`QUEUE_MAX_SIZE`); if online, any queued points younger than 90s
(`QUEUE_MAX_AGE_MS`) are flushed first (oldest first), then the
current tick's own fresh reading is sent. Anything older than 90s is
dropped, never sent — an honestly-stale position is treated as worse
than none, given the fraud-check interaction explained above. A
send that fails mid-flush re-queues that one point and stops draining
early (network likely dropped again).

**5. Pickup/Deliver offline UX — critical rule respected, no local
confirm added.** `HomeFragment.markPickedUp()`/`deliverOrder()` now
check `NetworkMonitor.isOnline()` **before** attempting the network
call — if offline, nothing is faked locally (no local
"Pending Sync" status flip, no optimistic UI — Deep Plan §27's own
critical rule is stricter than that for this codebase's current OTP
model: OTP verification genuinely needs the server) — the rider just
sees a clear, distinct "you're offline, this needs internet, it'll
retry" message instead of the previous generic `error_network` toast
(which read as "server rejected this" when actually nothing was even
attempted). New `onBlockedOffline` callback parameter on both
functions, kept separate from the existing `onInvalidOtp`/`onDone` so
an offline block can never get mislabeled as a wrong-OTP error in the
dialog's inline text — the dialog stays open with the same OTP still
entered, ready for an easy retry the moment connectivity returns.

**Note on scope vs. the Deep Plan's literal "Pending Sync" wording:**
the plan describes a rider being allowed to tap Confirm while offline
and see a "Pending Sync" state that resolves once the request actually
lands. This codebase's current OTP-based pickup/delivery flow has no
local queue for order-state-changing requests anywhere (checked — the
"do not queue arbitrary order-state transitions without server
confirmation" half of the critical rule is the load-bearing part), and
building a genuine offline-queued-then-synced OTP confirm would need
new local state (a "pending confirm" record, a background retry loop
distinct from the location queue, UI for showing/canceling a pending
action) — that's meaningfully more scope than this session's read of
"offline/network handling" as a single item, and risks quietly
weakening the "OTP verification should normally require an online
server response" rule if not designed carefully. What was built
instead is the safe, honest version: block the attempt with a clear
message, let the rider retry manually once online. Flagging this
explicitly rather than silently narrowing scope — if the app owner
wants the fuller "tap now, syncs when back online" UX specifically,
that's a real follow-up item, not done here.

## Verification performed (and its limits)

Same standing sandbox ceiling as every session this month — no PHP
CLI, no MySQL, no Gradle, no device.

- Comment-aware brace/paren/bracket balance check (Python, whole-file)
  on all 6 touched/new Kotlin files — clean.
- XML well-formedness check on both touched layouts and `strings.xml`
  — clean.
- Cross-checked every new `binding.<id>` reference against its
  layout's declared id — `offlineBanner` and `orderDetailCachedBanner`
  both match.
- Checked all 3 new string names for duplicates against the existing
  file — none.
- Confirmed the existing no-OTP `deliverOrder(order, otp = "")` call
  site still compiles against the new signature (positional/default
  args only, unaffected by the new trailing `onBlockedOffline`
  parameter).
- Balance-checked `rider/app/build.gradle` after the dependency
  addition.

**Not build/device-verified.** Needs, specific to this session: a real
Gradle build (new dependency, new files, new parameters — the biggest
single risk is a Kotlin compile error this sandbox's structural checks
can't catch), then a device pass covering airplane-mode toggling
mid-delivery (banner appears/disappears correctly, OTP confirm shows
the offline message and successfully retries once back online, a few
location pings genuinely queue and flush), and confirming
`RiderOrderDetailActivity`'s cached-banner path by force-killing
network access after a successful load. Recommended before this item's
Android work stacks up further alongside item #8's own two-session
Android backlog (doc 137's own recommendation) — same checkpoint
reasoning.

## What changed

- `rider/app/src/main/java/com/anydrop/rider/util/NetworkMonitor.kt` — new.
- `rider/app/src/main/java/com/anydrop/rider/util/DeliveryCache.kt` — new.
- `rider/app/src/main/java/com/anydrop/rider/ui/main/RiderMainActivity.kt`
  — network-banner collector.
- `rider/app/src/main/res/layout/activity_rider_main.xml` — banner layout.
- `rider/app/src/main/java/com/anydrop/rider/ui/home/HomeFragment.kt`
  — offline-blocked pickup/deliver handling.
- `rider/app/src/main/java/com/anydrop/rider/ui/orderdetail/RiderOrderDetailActivity.kt`
  — cache save/fallback + cached-banner rendering.
- `rider/app/src/main/res/layout/activity_order_detail.xml` — cached-banner layout.
- `rider/app/src/main/java/com/anydrop/rider/service/RiderOrderPollingService.kt`
  — bounded offline location queue.
- `rider/app/src/main/res/values/strings.xml` — 3 new strings.
- `rider/app/build.gradle` — added `lifecycle-runtime-ktx` dependency.
- `PENDING_FEATURES_PRIORITY_2026-09-12.md` — item #15 marked DONE
  with full detail.

## Next up

Item #16 (Support AI chat) explicitly needs an app-owner provider
decision (which LLM, API key storage) before any code can start — not
something to pick up and just build. **Item #17 — Menu item
unit/quantity type (pcs, gram, kg, plate, etc.)** is the next item on
the list that's actually actionable without a prior decision, per
`PENDING_FEATURES_PRIORITY_2026-09-12.md`'s own ordering.
