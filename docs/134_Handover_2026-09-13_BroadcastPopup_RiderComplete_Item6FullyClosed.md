# Handover — 2026-09-13 — Broadcast in-app popup: Rider app done, Item #6 fully closed

## What this session did

Continued directly from doc 133, which left Item #6 (Broadcast in-app
popup) partially done — backend and the Customer/Restaurant Android
apps complete, Rider Android not started. This session finished the
Rider side, following doc 133's own "pick up here next session" list
step by step.

### Rider Android — added
- **`TokenManager.kt`**: `getLastSeenBroadcastId()` /
  `setLastSeenBroadcastId()`, SharedPreferences-backed, `-1` default —
  copied verbatim from the Customer/Restaurant implementations.
- **`Models.kt`**: `BroadcastPopup` + `BroadcastLatestResult`, identical
  shape to the Customer/Restaurant versions (all three backend
  endpoints return the same JSON).
- **`ApiService.kt`**: `getLatestBroadcast()` hitting
  `rider/broadcast-latest.php` (backend endpoint already existed from
  doc 133 — all three role endpoints were built that session).
- **`dialog_broadcast_popup.xml` + `BroadcastPopupDialog.kt`** under
  `ui.common` — same DialogFragment + MaterialAlertDialogBuilder shape
  as the other two apps. Checked this app's own resource names first,
  per doc 133's explicit warning:
  - `bg_icon_circle` used (not `bg_bookmark_circle` — doesn't exist in
    this app, same fallback the Restaurant app already needed).
  - `anydrop_green` used for the button tint (not `anydrop_primary` —
    this app's brand color is named differently).
  - **New gap doc 133 didn't anticipate**: this app has no `ic_close`
    drawable at all (Customer and Restaurant both already had one from
    unrelated earlier work). Added a standard Material "X" vector
    (`ic_close.xml`), matching this app's existing vector-icon
    conventions (`?attr/colorControlNormal` tint placeholder, `24dp`
    viewport, overridden via `app:tint` at each use site same as
    `ic_back.xml`/`ic_error.xml` already do).
  - `broadcast_close` / `broadcast_learn_more` string entries were also
    missing (present in Customer/Restaurant's `strings.xml` already,
    not here) — added both.
- **Wiring**: `RiderDashboardActivity.onCreate()` gained
  `checkForBroadcastPopup()`, called at the end of `onCreate()` after
  the existing `refreshFromServer()`/`pollDashboardState()`/
  `refreshEarnings()`/`updateNotificationBadge()` calls. Confirmed this
  is the app's real once-per-process entry point the same way doc 133
  confirmed it for Customer/Restaurant: `onCreate()` returns early via
  `goToLogin()` on a logged-out launch, and otherwise runs once per
  process.
- **`PENDING_FEATURES_PRIORITY_2026-09-12.md`**: item #6 header updated
  from "BACKEND + CUSTOMER + RESTAURANT DONE ... RIDER STILL OPEN" to
  "FULLY DONE 2026-09-13 (Backend + Customer + Restaurant + Rider)",
  and the Rider bullet under the 2026-09-13 update section rewritten
  from "not started" to done, recording the `ic_close`/strings gap
  above the same way the doc already records other per-app resource
  differences.

**Item #6 is fully closed** — all three apps, all three roles.

## Verification performed (and its limits)

Same sandbox ceiling as every other session in this repo — no Gradle,
no device, no live DB. What was done for every file touched this
session:
- Brace/paren/bracket balance check (custom Python checker, string/
  comment-aware) on all five touched/new Kotlin files
  (`TokenManager.kt`, `Models.kt`, `ApiService.kt`,
  `BroadcastPopupDialog.kt`, `RiderDashboardActivity.kt`) — all clean.
- XML well-formedness (`xml.etree.ElementTree`) on all three touched/
  new XML files (`dialog_broadcast_popup.xml`, `ic_close.xml`,
  `strings.xml`) — all well-formed.
- Manual cross-check of every `binding.<id>` reference in
  `BroadcastPopupDialog.kt` against the ids declared in
  `dialog_broadcast_popup.xml` — `btnClose`, `btnCloseNoImage`,
  `btnLearnMore`, `imageContainer`, `noImageHeaderRow`, `popupBody`,
  `popupImage`, `popupTitle` all match exactly, nothing orphaned either
  direction.
- Full diff of every pre-existing file touched
  (`TokenManager.kt`, `Models.kt`, `ApiService.kt`,
  `RiderDashboardActivity.kt`, `strings.xml`,
  `PENDING_FEATURES_PRIORITY_2026-09-12.md`) against its pre-edit
  version — confirmed every code change is additive-only; the priority
  doc's diff is the intended status-text rewrite, not code.

None of this substitutes for an actual build or on-device run —
resource-reference typos outside what the above catches, Gradle
dependency resolution, and runtime behavior are all still unverified
(see item #2 in the priority doc, still fully open).

## Next up in priority order

Item #7 — Rider "see unaccepted/pending orders directly" +
multi-order assignment within a radius (with real race-condition
safety). Larger, two-part item; read its full scope in
`PENDING_FEATURES_PRIORITY_2026-09-12.md` before starting — it has two
open questions for the app owner flagged inline (radius-exclusion
distance-check granularity, and a hard cap on simultaneous active
orders per rider) that should probably be resolved before writing code,
not discovered midway through.
