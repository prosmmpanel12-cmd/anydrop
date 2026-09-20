# Handover — 2026-09-13 — Support Ticket System complete (backend + all 3 apps); Broadcast Popup: backend + Customer + Restaurant done, Rider not started

## What this session did

Worked two items off `PENDING_FEATURES_PRIORITY_2026-09-12.md`, in
priority order:

### Item #3 remainder (small, closed first)
Wired `rate_limit_check_public()` into the three `home/*.php` endpoints
(`category-items`, `popular-items`, `offers-browse`) that had been
scoped alongside `search.php`/`restaurants/list.php` but never actually
wired. Item #3 (Security hardening) is now fully closed except the
Maps-key/cert-pinning/HMAC/Play-Integrity/root-detection batch the app
owner explicitly asked to defer to later, together.

### Item #5 — Support Ticket System — FULLY DONE
Backend: `lib/support.php` gained three helpers
(`list_tickets_for_raiser()`, `order_belongs_to_raiser()`,
`ticket_belongs_to_raiser()`) plus two endpoints per role — 6 files
total: `{customer,restaurant,rider}/support-tickets.php` (GET list /
POST raise) and `{customer,restaurant,rider}/support-ticket-detail.php`
(GET thread / POST reply).

Android, all three apps, each adapted to that app's own conventions:
- **Customer**: `SupportTicketsActivity` + `RaiseSupportTicketActivity`
  + `SupportTicketDetailActivity` under `ui.profile`, reachable from a
  new "Help & Support" row in `ProfileActivity`.
- **Restaurant**: same three screens under a new `ui.support` package,
  reachable from a new row in `AccountFragment`. No shared
  `ApiErrorParser` in this app — each screen carries its own local
  `serverErrorDetail()`, same pattern `OfferManagerActivity` already
  used.
- **Rider**: same three screens under `ui.support`, reachable from a
  new row in `AccountFragment`. This app has no `coordinatorlayout`
  dependency and no `ic_add` drawable, so `SupportTicketsActivity` uses
  a bottom-pinned `MaterialButton` instead of the other two apps'
  `FloatingActionButton`.

**Item #5 is fully closed.**

### Item #6 — Broadcast in-app popup — PARTIALLY DONE
Backend: new `fetch_latest_broadcast()` in `lib/notifications.php`,
reusing the existing `notifications` table (`type = 'promo'`, written
only by `admin/broadcast.php` — grep-confirmed no other call site uses
that type) rather than re-deriving targeting from
`notification_broadcasts` (that table is a send-time receipt, not
meant to be re-queried — see its own header comment). Three thin GET
endpoints: `{customer,restaurant,rider}/broadcast-latest.php`.

"Seen" tracking is local — each app's `TokenManager` gained
`getLastSeenBroadcastId()`/`setLastSeenBroadcastId()` (SharedPreferences,
default -1), not a new server-side table. The id is persisted the
moment the popup is shown, not on dismiss, so a process death mid-popup
can't cause a reshow.

**Done:**
- Backend (all 3 roles)
- Customer app: `dialog_broadcast_popup.xml` + `BroadcastPopupDialog.kt`
  under `ui.common`, wired into `HomeActivity.onCreate()`
- Restaurant app: same, wired into `MainActivity.onCreate()`

**NOT done — pick up here next session:**
- Rider app has none of this yet. Needed, mirroring the Customer/
  Restaurant work above:
  1. `TokenManager`: add `getLastSeenBroadcastId()`/
     `setLastSeenBroadcastId()` (copy the Customer/Restaurant
     implementation verbatim, same `-1` default).
  2. `Models.kt`: add `BroadcastPopup` + `BroadcastLatestResult` (copy
     verbatim from Customer/Restaurant — identical shape, all three
     backend endpoints return the same JSON).
  3. `ApiService.kt`: add `getLatestBroadcast()` hitting
     `rider/broadcast-latest.php`.
  4. `dialog_broadcast_popup.xml` + `BroadcastPopupDialog.kt` under
     `ui.common` — **check this app's own resource names first**
     (same lesson item #5 already surfaced for this app): color is
     `anydrop_green` not `anydrop_primary`; check whether
     `bg_icon_circle`/`bg_bookmark_circle`-equivalent and `ic_close`
     exist before assuming they do (they didn't have `ic_add` or
     `coordinatorlayout` when item #5 needed them — don't assume this
     time is different without checking).
  5. Wire into `RiderDashboardActivity` (or whichever Activity is this
     app's actual "once per app start" entry point — confirm by
     checking `onCreate()` runs once per process, same reasoning
     Customer/Restaurant's own comments give).
  6. Update `PENDING_FEATURES_PRIORITY_2026-09-12.md` item #6 to mark
     Rider done, matching how Customer/Restaurant are already recorded
     there.
  7. Re-verify everything (brace/paren balance, XML well-formedness,
     diff-against-original) before calling it done — same checks
     applied to every other file this session and the last.

## Verification performed (and its limits)
Same sandbox ceiling as every other session in this doc — no Gradle,
no device, no live DB (see item #2). What *was* done for every file
touched across both items:
- Brace/paren/bracket balance check on every new/touched Kotlin, PHP,
  and layout file
- XML well-formedness (`xml.etree.ElementTree`) on every new/touched
  layout and resource file
- Manual cross-check of every `binding.<id>` reference in each new
  Activity/Adapter/DialogFragment against the ids actually declared in
  its layout XML
- A full diff of every pre-existing file touched against its pre-edit
  version, to confirm every change is additive-only

None of this substitutes for an actual build or an on-device run —
resource-reference typos outside what the above catches, Gradle
dependency resolution, and runtime behavior are all still unverified.

## Next up in priority order (after finishing item #6)
Item #7 — Rider "see unaccepted/pending orders directly" + multi-order
assignment within a radius. Larger, two-part item; read its full scope
in the priority doc before starting.
