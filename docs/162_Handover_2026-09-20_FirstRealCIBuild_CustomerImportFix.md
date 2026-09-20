# Handover — 2026-09-20 — First real CI build results + Customer app fix

## What this is

The app owner uploaded `logs_96101141534.zip` — GitHub Actions logs from
`.github/workflows/build-apks.yml` (jobs: Build Restaurant App / Build
Customer App / Build Rider App), run 2026-09-20 ~04:54 UTC. **This is the
first real Gradle build any of this month's work has had** — every prior
handover's "not build-verified" caveat was waiting on exactly this.

## Result

| App | Result |
|---|---|
| Restaurant | BUILD SUCCESSFUL (2m 1s) |
| Rider | BUILD SUCCESSFUL (1m 37s) |
| Customer | **BUILD FAILED** (2m 3s) — 1 Kotlin error |

The one error:
`customer/.../ui/cart/RestaurantCartAdapter.kt:132:48  Unresolved reference:
toMenuItem`

## Cause and fix

`toMenuItem()` is a top-level extension function in package
`com.anydrop.food.network` (`SuggestedItem.toMenuItem()`), so it must be
imported. `RestaurantCartAdapter.kt` — written 2026-09-16 in item #18's
cart-placement session — imported `SuggestedItem` but never `toMenuItem`, so
`item.toMenuItem()` did not resolve. **Fix: one added line,
`import com.anydrop.food.network.toMenuItem`.**

This is **not** from this session's item #20 / #18-part-2 work. It was a
latent 4-day-old bug in a file this session did not edit; it was invisible
until a real compiler ran. (Docs/152 listed "wrong function name" bugs it
caught by grep; it missed this class — a missing import for a symbol that
*does* exist — which structural checks (brace balance, XML validity, "does
the symbol exist somewhere") cannot see.)

Swept every file that calls `.toMenuItem()` (8 files): all now import it or
live in the `network` package.

## What this build does and does NOT prove about today's work

**Proven by this log** (Gradle got past these tasks before Kotlin failed):
- `mergeDebugResources` and `processDebugResources` PASSED. So the 3 new
  color selectors (`chip_bg/text/stroke_menu_tab.xml`) and both edited
  layouts (`activity_restaurant_detail.xml`, `fragment_item_detail.xml`,
  including the `xmlns:tools` fix) are valid and their `R.*` ids generated.

**NOT proven** — `compileDebugKotlin` failed, and Kotlin reports errors in
phases, so absence of other error lines is not evidence that the rest
compiles. `RestaurantDetailActivity.kt` and `ItemDetailBottomSheetFragment.kt`
may or may not have been fully analyzed before it stopped. The next build is
the real test of them. What was done to reduce the risk:
- Import-resolution sweep of both files: every symbol that needs an import
  has one (`Chip`, `children`, `launch`, `lifecycleScope`, `SuggestedItem`,
  `toMenuItem`, `CartSuggestionAdapter`, `ApiClient`, `CartManager`,
  `CartSyncManager`, `View`).
- The scroll listener is written in exactly the form `HomeActivity.kt:991`
  already uses (that file compiled).
- `chipStrokeWidth` has compiled precedent in 3 other files.
- **Still no compiled precedent** for `chipBackgroundColor = ...`,
  `chipStrokeColor = ...`, `isCheckedIconVisible = ...` (Kotlin property
  syntax over Material 1.11.0's `setChipBackgroundColor(ColorStateList)`,
  `setChipStrokeColor(ColorStateList)`, `setCheckedIconVisible(boolean)`).
  Believed correct — they are standard `Chip` accessors — but unproven. If the
  next build fails in `RestaurantDetailActivity.kt` on one of these, the
  fallback is the explicit setters (`setChipBackgroundColor(...)`, etc.).

## Lesson worth keeping

Every "verification performed" list this month (brace balance, XML
well-formedness, grep for symbol existence) passed, and a real compiler still
found a bug in 4 seconds. Those checks catch typos; they do not catch
scoping/import errors. The remaining month of unbuilt work should be treated
as **unverified until CI is green**, not "verified except device testing".

## What changed

`customer/.../ui/cart/RestaurantCartAdapter.kt` — +1 import line.
No other source change. `recall.md` appended.

## Next up

1. **Re-run the workflow** (push this fix). Expect Customer to either go green
   or surface the next compile error — send the new logs and it gets fixed the
   same way.
2. Only once all 3 are green: run the device checklists in docs/160 and
   docs/161.
3. Then the previously listed open items (dark mode #25, `frequently_reordered`
   signal, #16/#23/#24/#26 needing owner decisions).
