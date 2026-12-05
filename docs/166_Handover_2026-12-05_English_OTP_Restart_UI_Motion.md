# Handover 166 — English errors, OTP restart recovery, shared UI motion

Date: 2026-12-05
Branch: `codex/paytm-cashfree-checkout`
Status: **Implemented; Android CI/device verification pending.**

## Plan and changes

1. **Customer OTP request/verify flow** — persist only the pending email plus server expiry and resend timestamps. On restart, reopen OTP entry while the code is valid. A server cooldown response also opens OTP entry and starts the exact resend countdown. Expiry clears the pending state; “Use a different email” clears it explicitly. OTP values are never stored.
2. **OTP API** — successful sends return expiry/cooldown metadata. Cooldown applies only to an unused, unexpired OTP; if delivery fails, invalidate that row so a retry is not blocked by a code the customer never received.
3. **English server errors** — add a per-app English error map and a last-line notification guard in all three apps. Known codes receive actionable copy; unrecognized snake-case codes use a generic English message instead of leaking a server code.
4. **Dialogs and motion** — Customer and Rider receive branded rounded Material dialog overlays, dialog enter/exit motion, app screen transitions, and tactile Material button feedback. Restaurant already had these theme patterns and remains aligned. Customer banners keep their existing slide animation; Restaurant/Rider keep their designed toast cards.
5. **English UI copy** — remove the remaining Hindi suffix from the Restaurant free-delivery notice.
6. **Docs/CI** — update API contract, bug notes, status, and handover. APK build workflows now run for `codex/**` so this pushed branch can build all three apps.

## Files touched

- `backend/api/v1/auth/customer-request-otp.php`
- `customer/app/src/main/java/com/anydrop/food/data/TokenManager.kt`
- `customer/app/src/main/java/com/anydrop/food/network/Models.kt`
- `customer/app/src/main/java/com/anydrop/food/network/FriendlyErrors.kt`
- `customer/app/src/main/java/com/anydrop/food/ui/login/LoginActivity.kt`
- `customer/app/src/main/java/com/anydrop/food/ui/common/InAppNotifier.kt`
- Customer login layout, strings, API client, theme, motion/animation resources
- Restaurant/Rider `FriendlyErrors`, `InAppNotifier`, API client, theme/animation resources, and Restaurant strings
- `.github/workflows/build-apks.yml`, `.github/workflows/build-customer.yml`
- `docs/02_API_Contract.md`, `docs/bugs.md`, `docs/Status.md`, `HANDOVER.md`

## Checks and limitations

- Android SDK, Gradle, and an emulator/device build environment are unavailable in this workspace. No local APK build or device test was possible.
- After push, GitHub Actions should compile Customer, Restaurant, and Rider APKs on this branch.
- Verify on-device: successful OTP send; app force-stop/reopen resumes OTP entry; cooldown response resumes OTP entry and displays the remaining time; expired OTP returns to email entry; delivery failure allows retry; unknown server code never appears raw; dialog motion on all three apps.
- `done.md` intentionally remains unchanged because its rule requires a successful full test before marking work complete.

## Rollback

Revert this commit. The API metadata fields are additive; older clients ignore them. The cooldown logic change only stops stale or used OTP rows from imposing a new cooldown.
