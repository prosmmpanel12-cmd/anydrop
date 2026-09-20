package com.anydrop.food.ui.home

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognizerIntent
import android.text.Editable
import android.text.TextWatcher
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.ContextCompat
import androidx.lifecycle.lifecycleScope
import androidx.recyclerview.widget.LinearLayoutManager
import coil.load
import com.anydrop.food.R
import com.anydrop.food.data.ActiveAddressManager
import com.anydrop.food.data.AppConfigCache
import com.anydrop.food.data.CartManager
import com.anydrop.food.data.CartSyncManager
import com.anydrop.food.data.SearchHistoryManager
import com.anydrop.food.data.VegModeManager
import com.anydrop.food.databinding.ActivityHomeBinding
import com.anydrop.food.network.ApiClient
import com.anydrop.food.ui.address.AddressEditorBottomSheet
import com.anydrop.food.ui.common.InAppNotifier
import com.anydrop.food.network.FoodCategory
import com.anydrop.food.network.PopularItem
import com.anydrop.food.network.PromoBanner
import com.anydrop.food.network.Restaurant
import com.anydrop.food.network.SearchItem
import com.anydrop.food.network.SessionEvents
import com.anydrop.food.notifications.DailyEngagementScheduler
import com.anydrop.food.notifications.NotificationHelper
import com.anydrop.food.ui.cart.CartBottomSheetFragment
import com.anydrop.food.ui.common.NotificationPermissionDialog
import com.anydrop.food.ui.login.LoginActivity
import com.anydrop.food.ui.itemdetail.ItemDetailBottomSheetFragment
import com.anydrop.food.ui.restaurant.RestaurantDetailActivity
import com.anydrop.food.ui.search.SearchFilters
import com.anydrop.food.ui.search.SearchFiltersBottomSheet
import com.anydrop.food.ui.search.SearchResultsAdapter
import com.anydrop.food.network.toMenuItem
import com.google.android.material.chip.Chip
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

/**
 * §1.6 — Home implements AddressEditorBottomSheet.LocationRequester so the
 * top-bar "Delivering to your location" bar has a working stop-gap: tap it
 * → opens the same structured address editor Checkout uses, pre-triggering
 * "Use current location" so the GPS fix + Geocoder line are already filled
 * in. Reuses Checkout's exact GPS/Geocoder pattern (last-known-location
 * first, single fresh update as fallback) — no new logic invented here.
 * Full map-based picker is still Phase 4 scope; this just replaces "does
 * nothing" with something useful in the meantime.
 */
class HomeActivity : AppCompatActivity(), AddressEditorBottomSheet.LocationRequester {

    // Home's Popular row / search results can also mutate the cart directly
    // — same "don't lose an unsynced change to a backgrounded app" reasoning
    // as RestaurantDetailActivity.onStop().
    override fun onStop() {
        super.onStop()
        CartSyncManager.syncNow(this)
    }

    private lateinit var binding: ActivityHomeBinding
    private val api by lazy { ApiClient.create(this) }

    private lateinit var restaurantAdapter: RestaurantAdapter
    private lateinit var searchAdapter: SearchResultsAdapter
    private lateinit var categoryAdapter: FoodCategoryAdapter
    private lateinit var promoBannerAdapter: PromoBannerAdapter
    private lateinit var popularItemsAdapter: PopularItemsAdapter

    // item #19 — Discover pre-search state's "Trending near you" row.
    // Separate PopularItemsAdapter instance from popularItemsAdapter above
    // (not shared) since both can be visible/bound independently — Home's
    // own Popular row stays exactly as it was, this is a second row living
    // inside discoverPanel with its own RecyclerView/adapter instance.
    private lateinit var discoverTrendingAdapter: PopularItemsAdapter
    private var discoverCategoriesCache: List<FoodCategory> = emptyList()
    private var discoverTrendingLoaded = false

    // Promo carousel auto-advance (§2.2, ~4s per slide). Cancelled in
    // onDestroy — this Handler is not lifecycle-aware on its own.
    private val promoAutoAdvanceHandler = Handler(Looper.getMainLooper())
    private var promoAutoAdvanceRunnable: Runnable? = null

    /** null = browsing all restaurants; a slug = "Pizza"/"Rolls" chip is active. */
    private var activeCategorySlug: String? = null
    /** null = no tag filter; one of near_fast / pure_veg / under_200 / open_now / rating_4. */
    private var activeFilter: String? = null

    // Bug 6.1 — GPS-off banner's "does the resolved/last-known area have
    // restaurants" signal. Deliberately reuses the SAME result set
    // loadRestaurants() already fetches for setServiceAreaUnavailable
    // (restaurants/list.php's plain, unfiltered response) rather than a
    // separately-invented availability check — see the consistency
    // requirement in docs/bugs.md §6.1. Only updated from an actual
    // unfiltered/uncategorised/un-veg'd plain Home load (same
    // isUnfilteredDefaultView gate setServiceAreaUnavailable uses), so a
    // category/filter chip being active doesn't wrongly flip this.
    // Starts optimistic (true) so the banner doesn't flash "unavailable"
    // before the first load has actually told us anything.
    private var lastAreaHasRestaurants: Boolean = true

    private val searchHandler = Handler(Looper.getMainLooper())
    private var searchRunnable: Runnable? = null

    // I3 (docs/features.md Phase I) — search filters state. Raw = the
    // latest search response after vegOnly (kept separate so toggling
    // filters re-applies against the full result set instead of an
    // already-filtered one). Sticky across searches on purpose — a chosen
    // "Under ₹200" filter carries over if the user tweaks their search
    // text, same as VegModeManager's site-wide toggle; only "Clear All"
    // inside the sheet resets it.
    private var searchFilters = SearchFilters()
    private var rawSearchRestaurants: List<Restaurant> = emptyList()
    private var rawSearchItems: List<SearchItem> = emptyList()
    private var currentQuery: String = ""

    /**
     * The single in-flight coroutine that's currently populating
     * `restaurantList` (whichever of loadRestaurants / loadCategoryItems /
     * runSearchOrReload triggered it). Every one of those functions cancels
     * this job before launching its own — without this, a slow "plain
     * restaurants" request that was already in flight when a filter chip
     * was tapped could finish AFTER the filtered request and overwrite the
     * filtered result with the unfiltered one, which is exactly the "filter
     * flashes then reverts" bug. Only the most recently launched request is
     * ever allowed to update the UI now.
     */
    private var contentLoadJob: Job? = null

    // §1.6 — set while a location fix is being resolved on behalf of the
    // location-bar-triggered AddressEditorBottomSheet; same pattern as
    // CheckoutActivity's pendingSheetForLocation.
    private var pendingSheetForLocation: AddressEditorBottomSheet? = null

    private val locationPermissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            if (granted) fetchCurrentLocation() else {
                InAppNotifier.show(this, "Location permission denied", InAppNotifier.Type.INFO)
                pendingSheetForLocation = null
            }
        }

    // Voice search entry point (§1.3 / §2.8) — stubbed to Android's built-in
    // RecognizerIntent so no backend/ML work is needed. Result text is dropped
    // straight into searchInput, which already drives search via its own
    // TextWatcher, so no separate search-trigger call is needed here.
    private val voiceSearchLauncher = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { result ->
        val text = result.data
            ?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
            ?.firstOrNull()
        if (!text.isNullOrBlank()) {
            binding.searchInput.setText(text)
            binding.searchInput.setSelection(text.length)
        }
    }

    // H6 — location bar now opens LocationPickerActivity (screenshot 12)
    // instead of jumping straight to AddressEditorBottomSheet. Re-resolves
    // the active address on any result (not just RESULT_OK) since the
    // picker's "Add Address" flow inside it can also change the active
    // address via its own AddressEditorBottomSheet.onSaved.
    //
    // recall.md item 18 (2026-08-22) — also reused as the auto-launched
    // destination for the "location off/unavailable AND zero saved
    // addresses" branch of resolveActiveAddressThenLoad()'s state
    // machine, so there's still only one location-picker launch site
    // wired to the "re-resolve on any result" behaviour, not a second
    // near-duplicate one.
    private val locationPickerLauncher = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { resolveActiveAddressThenLoad(forceRefresh = true) }

    // recall.md item 18 — guards the auto-launch below so a user who
    // backs out of the picker without picking anything isn't immediately
    // re-prompted by the very re-resolve their cancel just triggered
    // (locationPickerLauncher's callback always calls
    // resolveActiveAddressThenLoad(forceRefresh = true), which would
    // otherwise see "still zero saved addresses" and loop). Reset per
    // Home instance (a fresh Activity — e.g. relaunching the app — gets
    // one more prompt), not persisted across app opens, since forcing it
    // again next time the user genuinely has no address is exactly the
    // point of this state machine, not something to suppress forever
    // just because they dismissed it once before.
    private var hasAutoPromptedForMissingLocation = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityHomeBinding.inflate(layoutInflater)
        setContentView(binding.root)

        // Doc 26 — the interceptor in ApiClient already dropped the
        // token and emitted here the moment any authenticated call came
        // back 403 account_suspended; this is purely the "tell the user
        // and get them off screens that will now just keep 403ing" half.
        // Home is the one long-lived Activity every screen funnels
        // through (see loadPromoBanners()/onResume() above), so this is
        // the only place this needs to be observed.
        lifecycleScope.launch {
            SessionEvents.accountSuspended.collect { reason ->
                startActivity(
                    Intent(this@HomeActivity, LoginActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                        .putExtra(LoginActivity.EXTRA_SUSPENSION_REASON, reason)
                )
            }
        }

        // Cart-persistence restore (closes the "cart empties on app
        // restart" gap) — HomeActivity.onCreate only runs once per fresh
        // process (standard launch mode, only reachable post-login via
        // SplashActivity), so this is exactly "once per app start, once
        // logged in." Async: the synchronous updateCartBadge() call later
        // in this method covers the instant-open case (badge shows 0 for a
        // moment), and the onComplete callback here refreshes it again once
        // the server snapshot lands — same pattern the rest of Home uses
        // for its network-backed sections (categories/restaurants/etc.).
        CartSyncManager.restoreFromServer(this) { updateCartBadge() }

        // PENDING_FEATURES_PRIORITY_2026-09-12.md item #6 — in-app
        // broadcast popup. Same "once per app start" placement as the
        // cart-restore call above, for the same reason (onCreate only
        // runs once per fresh process). Fire-and-forget: a failed fetch
        // here is a missed promo, not a broken screen, so this
        // deliberately has no error UI/retry — matches this app's
        // general stance elsewhere that a promo/marketing surface
        // failing silently is preferable to interrupting the user.
        checkForBroadcastPopup()

        restaurantAdapter = RestaurantAdapter(
            lifecycleScope = lifecycleScope,
            onClick = { restaurant -> openRestaurant(restaurant) },
            isCarouselVisible = { cardRoot -> isViewWithinScrollBounds(cardRoot) }
        )
        searchAdapter = SearchResultsAdapter(
            lifecycleScope = lifecycleScope,
            onRestaurantClick = { restaurant -> openRestaurant(restaurant) },
            onDishClick = { item ->
                openItemDetailSheet(
                    item.restaurantId, item.restaurantName, item.toMenuItem(),
                    currentSaved = searchAdapter.currentSavedState(item.id),
                    onSaveStateChanged = { newState -> searchAdapter.setSavedState(item.id, newState) },
                    onCartLineChanged = { searchAdapter.refreshCartUi(item.id) }
                )
            },
            onCartChanged = { updateCartBadge() }
        )
        binding.restaurantList.layoutManager = LinearLayoutManager(this)
        binding.restaurantList.adapter = restaurantAdapter

        categoryAdapter = FoodCategoryAdapter { category -> onCategoryTapped(category) }
        binding.categoryList.layoutManager =
            LinearLayoutManager(this, LinearLayoutManager.HORIZONTAL, false)
        binding.categoryList.adapter = categoryAdapter

        promoBannerAdapter = PromoBannerAdapter { banner -> onPromoBannerTapped(banner) }
        binding.promoCarousel.adapter = promoBannerAdapter

        popularItemsAdapter = PopularItemsAdapter(
            lifecycleScope = lifecycleScope,
            onDishClick = { item ->
                openItemDetailSheet(
                    item.restaurantId, item.restaurantName, item.toMenuItem(),
                    currentSaved = popularItemsAdapter.currentSavedState(item.id),
                    onSaveStateChanged = { newState -> popularItemsAdapter.setSavedState(item.id, newState) },
                    onCartLineChanged = { popularItemsAdapter.refreshCartUi(item.id) }
                )
            },
            onCartChanged = { updateCartBadge() }
        )
        binding.popularItemsList.layoutManager =
            LinearLayoutManager(this, LinearLayoutManager.HORIZONTAL, false)
        binding.popularItemsList.adapter = popularItemsAdapter

        // item #19 — Discover panel's own "Trending near you" row, same
        // dish-tap/cart-add wiring as the Home Popular row above, just
        // reading/writing this adapter's own saved/cart state instead.
        discoverTrendingAdapter = PopularItemsAdapter(
            lifecycleScope = lifecycleScope,
            onDishClick = { item ->
                openItemDetailSheet(
                    item.restaurantId, item.restaurantName, item.toMenuItem(),
                    currentSaved = discoverTrendingAdapter.currentSavedState(item.id),
                    onSaveStateChanged = { newState -> discoverTrendingAdapter.setSavedState(item.id, newState) },
                    onCartLineChanged = { discoverTrendingAdapter.refreshCartUi(item.id) }
                )
            },
            onCartChanged = { updateCartBadge() }
        )
        binding.discoverTrendingList.layoutManager =
            LinearLayoutManager(this, LinearLayoutManager.HORIZONTAL, false)
        binding.discoverTrendingList.adapter = discoverTrendingAdapter

        setupExploreTiles()
        setupCollapsingHeader()

        binding.swipeRefresh.setOnRefreshListener { reloadCurrentView() }

        // §2.3 — "not available in your area yet" state's two recovery
        // actions. "Change Location" is the primary action (recall.md
        // item 6's explicit spec) — routes through the same
        // openLocationPicker() the GPS-off banner already uses, so a
        // customer in a genuinely unserved area has an actual way out
        // instead of only being able to re-check the same coordinates.
        // "Try again" stays as a secondary action for the case this
        // screen's own comment already covers (area launched / location
        // moved since last check) — re-running the same load can
        // legitimately recover without changing location at all.
        binding.btnServiceAreaChangeLocation.setOnClickListener { openLocationPicker() }
        binding.btnServiceAreaRetry.setOnClickListener { loadRestaurants() }

        binding.btnCart.setOnClickListener {
            // Bug fix (2026-08-10) — badge used to go stale after removing/
            // clearing items inside the sheet until Home's onResume() next
            // fired (a shown BottomSheetDialogFragment doesn't pause/resume
            // the host Activity). See CartBottomSheetFragment.onCartChanged kdoc.
            CartBottomSheetFragment().apply {
                onCartChanged = { updateCartBadge() }
            }.show(supportFragmentManager, "cart")
        }

        binding.btnProfile.setOnClickListener {
            startActivity(Intent(this, com.anydrop.food.ui.profile.ProfileActivity::class.java))
        }

        // Notification bell (Type 1, docs/Status.md 2026-08-20).
        binding.btnNotifications.setOnClickListener {
            startActivity(Intent(this, com.anydrop.food.ui.notifications.NotificationListActivity::class.java))
        }

        // §1.6 stop-gap superseded by H6 — location bar now opens the
        // Location Picker screen (saved addresses list + tap-to-activate +
        // current-location + add) instead of jumping straight to the
        // add/edit form. resolveActiveAddressThenLoad re-runs on return from
        // it via locationPickerLauncher above, which picks up whatever the
        // picker screen changed (activated a saved address, or added+saved
        // a new one through its own editor sheet).
        binding.deliveryLocationText.setOnClickListener { openLocationPicker() }

        // Bug 6.1 — banner body and its explicit "Change address" button
        // both open the same LocationPickerActivity destination
        // deliveryLocationText's tap already does (spec point 3 + 4) —
        // routed through openLocationPicker() so there's one launch site,
        // not a second flow.
        binding.gpsOffBanner.setOnClickListener { openLocationPicker() }
        binding.btnGpsOffChangeAddress.setOnClickListener { openLocationPicker() }

        setupSearch()
        setupDiscoverPanel()
        setupVoiceSearch()
        setupSearchFilters()
        setupVegToggle()
        setupFilterChips()
        loadCategories()
        applyActiveAddressUi(ActiveAddressManager.get(this))
        resolveActiveAddressThenLoad(forceRefresh = false)
        loadPopularItems()
        updateCartBadge()
        loadPromoBanners()
        updateNotificationBadge()

        // Custom animated bell popup first (screenshot reference), which
        // itself triggers the real POST_NOTIFICATIONS request on "Yes".
        // Shown once per app open, on Home.
        NotificationHelper.ensureChannels(this)
        NotificationPermissionDialog.showOnce(this)
        // Phase J — supersedes the old MealReminderScheduler (2 fixed
        // lunch/dinner slots, 2 hardcoded copy strings) with 5 daily slots
        // drawing from the 40-50 template pool, deduped via
        // EngagementNotificationHistory. See DailyEngagementScheduler's kdoc.
        DailyEngagementScheduler.scheduleDailyEngagement(this)
    }

    private var isFirstResume = true
    private var lastBannerLoadAtMs = 0L
    private val BANNER_REFRESH_THROTTLE_MS = 60_000L

    override fun onResume() {
        super.onResume()
        updateCartBadge()
        updateNotificationBadge()
        // Bug fix (2026-08-10, H2) — a restaurant bookmarked on another
        // screen (e.g. RestaurantDetailActivity reached from a cart card)
        // used to only show as saved here after Home's data fully reloaded.
        // Local-only, no network — see FavoritesManager.isSaved kdoc.
        restaurantAdapter.refreshSavedStates()
        searchAdapter.refreshSavedStates()
        // Bug 6.1 — the most common way GPS actually changes state is the
        // user leaving Home for system Location settings (from this same
        // banner or elsewhere) and coming back, so re-check on every
        // resume, not just on the loads below.
        updateGpsOffBanner()

        // Bug fix — if the active address got cleared while Home was still
        // sitting in the backstack (e.g. the user deleted it from Address
        // Book, or deleted their only address entirely), the cache is now
        // null but Home itself was never told to re-resolve, so the
        // location bar/restaurant list kept showing whatever was on screen
        // before — looked identical to "nothing happened." Skip the very
        // first resume, since onCreate already just did this exact resolve.
        if (!isFirstResume && ActiveAddressManager.get(this) == null) {
            applyActiveAddressUi(null)
            resolveActiveAddressThenLoad(forceRefresh = true)
        }
        // Bug fix (2026-08-23, app owner report): banners created/edited
        // in the admin panel weren't showing up for a customer whose app
        // was already open — loadPromoBanners() used to only ever run
        // once, from onCreate(). Home is a long-lived Activity (users
        // background/foreground it constantly rather than relaunching),
        // so re-check here too. Throttled (not every resume) since this
        // is a network call and app-switching can be rapid; 60s roughly
        // matches this endpoint's own Cache-Control: max-age=120 window.
        if (!isFirstResume && System.currentTimeMillis() - lastBannerLoadAtMs > BANNER_REFRESH_THROTTLE_MS) {
            loadPromoBanners()
        }
        isFirstResume = false
    }

    private fun openLocationPicker() {
        locationPickerLauncher.launch(
            Intent(this, com.anydrop.food.ui.address.LocationPickerActivity::class.java)
        )
    }

    // Bug 6.1 — Home GPS-off banner. Visibility is device-location-state +
    // active-address-type only (spec point 1); text is the dynamic part
    // (spec point 2). The "unavailable" text branch deliberately reuses
    // @string/service_area_unavailable_title — the exact same string
    // setServiceAreaUnavailable's screen shows below — rather than a new
    // string, so this banner and that screen can never disagree about the
    // same area. Same GPS+network provider check
    // LocationPickerActivity.fetchCurrentLocation() already does.
    private fun updateGpsOffBanner() {
        val active = ActiveAddressManager.get(this)
        // A saved (non-live) address doesn't need live GPS to keep
        // working — nothing to warn about.
        if (active != null && !active.isLiveLocation) {
            binding.gpsOffBanner.visibility = android.view.View.GONE
            return
        }
        val locationManager = getSystemService(LOCATION_SERVICE) as LocationManager
        val hasGps = locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)
        val hasNetwork = locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        if (hasGps || hasNetwork) {
            binding.gpsOffBanner.visibility = android.view.View.GONE
            return
        }
        binding.gpsOffBanner.visibility = android.view.View.VISIBLE
        binding.gpsOffBannerText.text = if (lastAreaHasRestaurants) {
            getString(R.string.gps_off_banner_soft)
        } else {
            getString(R.string.service_area_unavailable_title)
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        promoAutoAdvanceRunnable?.let { promoAutoAdvanceHandler.removeCallbacks(it) }
    }

    // ---- AddressEditorBottomSheet.LocationRequester (§1.6) ----
    // Identical pattern to CheckoutActivity: last-known-location first,
    // single fresh update as fallback, Geocoder for a readable address line.

    override fun requestLocationForAddressEditor(sheet: AddressEditorBottomSheet) {
        pendingSheetForLocation = sheet
        val fineGranted = ContextCompat.checkSelfPermission(
            this, Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        if (fineGranted) {
            fetchCurrentLocation()
        } else {
            locationPermissionLauncher.launch(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }

    private fun fetchCurrentLocation() {
        val locationManager = getSystemService(LOCATION_SERVICE) as LocationManager
        val hasGps = locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)
        val hasNetwork = locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        if (!hasGps && !hasNetwork) {
            InAppNotifier.show(this, "Turn on location services to use this", InAppNotifier.Type.INFO)
            pendingSheetForLocation = null
            return
        }

        val provider = if (hasGps) LocationManager.GPS_PROVIDER else LocationManager.NETWORK_PROVIDER
        try {
            val lastKnown = locationManager.getLastKnownLocation(provider)
            if (lastKnown != null) {
                onLocationResolved(lastKnown)
            } else {
                locationManager.requestSingleUpdate(provider, { location -> onLocationResolved(location) }, Looper.getMainLooper())
            }
        } catch (e: SecurityException) {
            InAppNotifier.show(this, "Location permission needed", InAppNotifier.Type.INFO)
            pendingSheetForLocation = null
        }
    }

    private fun onLocationResolved(location: Location) {
        val sheet = pendingSheetForLocation
        pendingSheetForLocation = null
        var addressLine: String? = null
        try {
            val geocoder = android.location.Geocoder(this, java.util.Locale.getDefault())
            @Suppress("DEPRECATION")
            val results = geocoder.getFromLocation(location.latitude, location.longitude, 1)
            addressLine = results?.firstOrNull()?.getAddressLine(0)
        } catch (e: Exception) {
            // Non-fatal — the sheet still gets lat/lng even without a readable address line.
        }
        if (sheet != null && sheet.isAdded) {
            sheet.applyResolvedLocation(location.latitude, location.longitude, addressLine)
            InAppNotifier.show(this, "Current location filled in — edit if needed", InAppNotifier.Type.SUCCESS)
        }
    }

    // ---- Active delivery address (part 9 handover) ----
    // Home has no cached address the first time it's ever opened on a
    // device, so this resolves one from the server (the account's
    // `is_default` address, same convention AddAddressBody's "first
    // address becomes default" comment already establishes) and caches it
    // via ActiveAddressManager for every subsequent open. A logged-in user
    // with zero saved addresses used to just get the pre-part-9 behaviour
    // (loadRestaurants() with no lat/lng, nothing filtered out) forever —
    // recall.md item 18 (2026-08-22) closes that gap: see the "zero saved
    // addresses" branch below.

    private fun applyActiveAddressUi(active: ActiveAddressManager.ActiveAddress?) {
        binding.deliveryLocationText.text = if (active != null) {
            "${active.label} — ${active.shortText}"
        } else {
            getString(R.string.delivery_location_placeholder)
        }
    }

    /**
     * recall.md item 18 — "Location off / not available" state machine,
     * Case B specifically (Case A — permission on, live GPS available —
     * was already covered by the existing "Use current location" picker
     * row + the GPS-off banner's re-check on resume; this function isn't
     * where that path lives). Case B:
     *
     *   1. A saved address exists (default, or first if none marked
     *      default) → use it. (Already existed before this change.)
     *   2. NO saved address exists at all → don't silently fall back to
     *      an unfiltered feed forever. Auto-open the same Location
     *      Picker / Add Address flow the "Change Location" bar already
     *      uses, Zomato-style, so the user isn't — per this item's own
     *      wording — "trapped on a blank Home screen merely because
     *      location permission is disabled." One prompt per Home
     *      instance (hasAutoPromptedForMissingLocation) — if they back
     *      out without picking anything, Home falls back to the
     *      unfiltered feed exactly as it always did, rather than nagging
     *      them again on every subsequent resolve.
     */
    private fun resolveActiveAddressThenLoad(forceRefresh: Boolean) {
        val cached = ActiveAddressManager.get(this)
        if (cached != null && !forceRefresh) {
            loadRestaurants()
            return
        }
        lifecycleScope.launch {
            var promptedThisCall = false
            try {
                val addresses = api.getAddresses().body()?.data?.addresses.orEmpty()
                val picked = addresses.firstOrNull { it.isDefault } ?: addresses.firstOrNull()
                if (picked != null) {
                    ActiveAddressManager.set(this@HomeActivity, picked)
                    applyActiveAddressUi(ActiveAddressManager.get(this@HomeActivity))
                } else if (!hasAutoPromptedForMissingLocation) {
                    // Confirmed zero saved addresses (not a network
                    // failure — that's the catch block below, which
                    // deliberately does NOT auto-prompt, since a
                    // transient fetch error isn't the same thing as
                    // "this account genuinely has no address").
                    hasAutoPromptedForMissingLocation = true
                    promptedThisCall = true
                    locationPickerLauncher.launch(
                        Intent(this@HomeActivity, com.anydrop.food.ui.address.LocationPickerActivity::class.java)
                    )
                }
            } catch (e: Exception) {
                // Non-fatal — Home still loads unfiltered below, same as
                // before this address concept existed.
            }
            // locationPickerLauncher's own callback already calls
            // resolveActiveAddressThenLoad(forceRefresh = true) once the
            // picker returns (picked something or backed out) — calling
            // loadRestaurants() here too, on the exact same pass that
            // just launched it, would show one unfiltered frame behind
            // the picker for no reason.
            if (!promptedThisCall) {
                loadRestaurants()
            }
        }
    }

    private fun openRestaurant(restaurant: Restaurant) {
        startActivity(
            Intent(this, RestaurantDetailActivity::class.java)
                .putExtra(RestaurantDetailActivity.EXTRA_RESTAURANT_ID, restaurant.id)
                .putExtra(RestaurantDetailActivity.EXTRA_RESTAURANT_NAME, restaurant.name)
                .putExtra(RestaurantDetailActivity.EXTRA_RESTAURANT_COVER_URL, restaurant.coverUrl)
                .putExtra(RestaurantDetailActivity.EXTRA_ETA_MINUTES, restaurant.etaMinutes ?: -1)
        )
    }

    private fun openRestaurantById(id: Int, name: String) {
        startActivity(
            Intent(this, RestaurantDetailActivity::class.java)
                .putExtra(RestaurantDetailActivity.EXTRA_RESTAURANT_ID, id)
                .putExtra(RestaurantDetailActivity.EXTRA_RESTAURANT_NAME, name)
        )
    }

    // Opens the dish-customization sheet (§2.6/1.9) for a dish tapped from
    // Home's Popular row or Search results — both pass a MenuItem built via
    // their own toMenuItem() converter, which carries no addons (those rows'
    // source models don't include them), so the sheet shows qty + cooking
    // request only for these two entry points. onAdded refreshes the cart
    // badge the same way every other cart mutation on this screen does.
    private fun openItemDetailSheet(
        restaurantId: Int,
        restaurantName: String,
        item: com.anydrop.food.network.MenuItem,
        currentSaved: Boolean,
        onSaveStateChanged: (Boolean) -> Unit,
        onCartLineChanged: () -> Unit
    ) {
        val sheet = ItemDetailBottomSheetFragment.newInstance(restaurantId, restaurantName, item, currentSaved)
        sheet.onAdded = {
            // Bug fix: this card's own stepper used to only find out about
            // a cart change via updateCartBadge() (Home's overall badge),
            // never itself — so it could show a different quantity than
            // what was just set inside the sheet.
            onCartLineChanged()
            updateCartBadge()
        }
        sheet.onSaveStateChanged = onSaveStateChanged
        sheet.show(supportFragmentManager, "item_detail")
    }

    /**
     * PENDING_FEATURES_PRIORITY_2026-09-12.md item #6 — fetches this
     * customer's newest broadcast and shows it if it's newer than
     * whatever TokenManager last recorded as seen. The "seen" id is
     * persisted the moment the dialog is shown (not on dismiss) so a
     * process death mid-popup can't cause it to reshow — same
     * "write-then-show" reasoning this app already applies to other
     * once-only local flags (e.g. TokenManager.setProfileComplete()'s
     * own call site).
     */
    private fun checkForBroadcastPopup() {
        lifecycleScope.launch {
            try {
                val broadcast = api.getLatestBroadcast().body()?.data?.broadcast ?: return@launch
                val tokenManager = com.anydrop.food.data.TokenManager(this@HomeActivity)
                if (broadcast.id > tokenManager.getLastSeenBroadcastId()) {
                    tokenManager.setLastSeenBroadcastId(broadcast.id)
                    com.anydrop.food.ui.common.BroadcastPopupDialog.newInstance(broadcast)
                        .show(supportFragmentManager, "broadcast_popup")
                }
            } catch (e: Exception) {
                // Silent — see this call site's own comment in onCreate().
            }
        }
    }

    private fun updateCartBadge() {
        val count = CartManager.totalItemCount()
        if (count > 0) {
            binding.cartBadge.text = if (count > 99) "99+" else count.toString()
            if (binding.cartBadge.visibility != android.view.View.VISIBLE) {
                binding.cartBadge.visibility = android.view.View.VISIBLE
                binding.cartBadge.scaleX = 0f
                binding.cartBadge.scaleY = 0f
                binding.cartBadge.animate().scaleX(1f).scaleY(1f).setDuration(200).start()
            }
        } else {
            binding.cartBadge.visibility = android.view.View.GONE
        }
    }

    /** Notification bell (Type 1, docs/Status.md 2026-08-20). Cart's badge
     * is local-only (CartManager); this one needs a network round-trip
     * since unread state lives server-side — fire-and-forget on every
     * onCreate/onResume, same cadence updateCartBadge() already runs at.
     * unread_only=1 + per_page=1 keeps the call cheap: only unread_count
     * from the response envelope is used, not the single item it returns. */
    private fun updateNotificationBadge() {
        lifecycleScope.launch {
            try {
                val result = api.getNotifications(page = 1, perPage = 1, unreadOnly = "1").body()?.data
                val count = result?.unreadCount ?: 0
                if (count > 0) {
                    binding.notificationBadge.text = if (count > 99) "99+" else count.toString()
                    if (binding.notificationBadge.visibility != android.view.View.VISIBLE) {
                        binding.notificationBadge.visibility = android.view.View.VISIBLE
                        binding.notificationBadge.scaleX = 0f
                        binding.notificationBadge.scaleY = 0f
                        binding.notificationBadge.animate().scaleX(1f).scaleY(1f).setDuration(200).start()
                    }
                } else {
                    binding.notificationBadge.visibility = android.view.View.GONE
                }
            } catch (e: Exception) {
                // Silent — same "don't interrupt Home load over a badge
                // count" reasoning as the rest of this screen's soft-fail
                // network calls (loadPromoBanners, etc.). Next resume retries.
            }
        }
    }

    // ---- Promo carousel (§2.2) ----

    /**
     * Preferred promo source: GET /home/promo-banners.php. Falls back to the
     * old single static banner (showPromoBanner(), splash-config home_promo_*
     * fields) if the list is empty or the request fails — that fallback path
     * is unchanged from before this carousel existed.
     *
     * lat/lng (from the currently active address, when one is resolved) are
     * passed through so the backend can resolve a service area and include
     * any admin-managed banners scoped to it (recall.md item 17) alongside
     * the platform-wide ones — omitted entirely when no address is active
     * yet, same as loadRestaurants()'s existing lat/lng-optional pattern.
     */
    private fun loadPromoBanners() {
        lastBannerLoadAtMs = System.currentTimeMillis()
        lifecycleScope.launch {
            try {
                val active = ActiveAddressManager.get(this@HomeActivity)
                val response = api.getPromoBanners(lat = active?.latitude, lng = active?.longitude)
                val banners: List<PromoBanner> = response.body()?.data?.banners ?: emptyList()
                if (banners.isEmpty()) {
                    showPromoBanner()
                    return@launch
                }
                binding.promoCarouselContainer.visibility = android.view.View.VISIBLE
                binding.promoBannerContainer.visibility = android.view.View.GONE
                promoBannerAdapter.submit(banners)
                // Dot indicators removed per request — the carousel still
                // auto-advances and is swipeable, it just no longer shows the
                // small dots under the banner.
                binding.promoCarouselDots.visibility = android.view.View.GONE
                if (banners.size > 1) startPromoAutoAdvance(banners.size)
            } catch (e: Exception) {
                // Non-fatal — fall back to the static single banner.
                showPromoBanner()
            }
        }
    }

    /** ~4s auto-advance, loops back to the first slide at the end. */
    private fun startPromoAutoAdvance(count: Int) {
        promoAutoAdvanceRunnable?.let { promoAutoAdvanceHandler.removeCallbacks(it) }
        val runnable = object : Runnable {
            override fun run() {
                val next = (binding.promoCarousel.currentItem + 1) % count
                binding.promoCarousel.setCurrentItem(next, true)
                promoAutoAdvanceHandler.postDelayed(this, 4000)
            }
        }
        promoAutoAdvanceRunnable = runnable
        promoAutoAdvanceHandler.postDelayed(runnable, 4000)
    }

    /** Tap-through per target_type: none (no-op) / restaurant / category / url. */
    private fun onPromoBannerTapped(banner: PromoBanner) {
        when (banner.targetType) {
            "restaurant" -> {
                val id = banner.targetValue?.toIntOrNull() ?: return
                openRestaurantById(id, "")
            }
            "category" -> {
                val slug = banner.targetValue ?: return
                clearSearchInputProgrammatically()
                activeCategorySlug = slug
                categoryAdapter.setSelected(slug)
                binding.sectionTitle.text = slug.replaceFirstChar { it.uppercase() }
                loadCategoryItems(FoodCategory(0, slug, slug, null))
            }
            "url" -> {
                val url = banner.targetValue
                if (!url.isNullOrBlank()) {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)))
                    } catch (e: Exception) {
                        InAppNotifier.show(this, "Couldn't open that link.", InAppNotifier.Type.ERROR)
                    }
                }
            }
            else -> { /* "none" — visual-only banner, no tap action. */ }
        }
    }

    /** Promo banner content is fully server-driven — same splash-config API used at startup. */
    private fun showPromoBanner() {
        val config = AppConfigCache.splashConfig
        if (config?.homePromoEnabled == true) {
            binding.promoBannerContainer.visibility = android.view.View.VISIBLE
            binding.promoBannerTitle.text = config.homePromoTitle.orEmpty()
            binding.promoBannerSubtitle.text = config.homePromoSubtitle.orEmpty()
            if (!config.homePromoImageUrl.isNullOrBlank()) {
                binding.promoBannerImage.load(config.homePromoImageUrl) { crossfade(true) }
            }
            InAppNotifier.show(
                this,
                config.homePromoTitle ?: "New offer available",
                InAppNotifier.Type.OFFER,
                imageUrl = config.homePromoImageUrl
            )
            NotificationHelper.showOfferNotification(
                this,
                title = config.homePromoTitle ?: "New offer on Anydrop",
                message = config.homePromoSubtitle ?: "Tap to see today's deals",
                imageUrl = config.homePromoImageUrl
            )
        } else {
            binding.promoBannerContainer.visibility = android.view.View.GONE
        }
    }

    // ---- Popular dishes near you (§2.4) ----

    /**
     * Curated cross-restaurant dish row, Home-default view only (hidden
     * during search / category-browse / same as the restaurant list itself
     * switching to searchAdapter in those modes — see setVisibility calls
     * at each of those call sites). Row + its title stay hidden if the
     * endpoint returns nothing, rather than showing an empty section.
     */
    private fun loadPopularItems() {
        lifecycleScope.launch {
            try {
                val response = api.getPopularItems()
                val vegOnly = VegModeManager.isVegOnly(this@HomeActivity)
                var items: List<PopularItem> = response.body()?.data?.items ?: emptyList()
                if (vegOnly) items = items.filter { it.isVeg }
                popularItemsAdapter.submit(items)
                setPopularItemsVisible(items.isNotEmpty() && isBrowsingDefaultHome())
            } catch (e: Exception) {
                // Non-fatal — row just stays hidden if it fails to load.
                setPopularItemsVisible(false)
            }
        }
    }

    private fun isBrowsingDefaultHome(): Boolean =
        currentQuery.length < 2 && activeCategorySlug == null && activeFilter == null

    private fun setPopularItemsVisible(visible: Boolean) {
        val v = if (visible) android.view.View.VISIBLE else android.view.View.GONE
        binding.popularItemsTitle.visibility = v
        binding.popularItemsList.visibility = v
    }

    // ---- Explore More tiles (§2.3) ----

    // §2.4 / H3 (bug-tracker Phase B item 3, 2026-08-10) — the earlier
    // scroll-collapse/expand animation for collapsibleFilters (filter chip
    // row) accumulated several stacked bug-fix patches across past sessions
    // (v6/v7 corrections, grace periods, separate expand/collapse
    // accumulator thresholds — see git history if that logic is ever needed
    // for reference), each fixing a glitch the previous fix introduced.
    // App owner's call: remove the animated collapse/expand behavior
    // entirely rather than patch it again — collapsibleFilters now just
    // stays permanently visible, same as categoryList above it. Simpler,
    // fewer moving parts, less risk.
    //   - btnBackToTop is unaffected — it's still driven by distance-from-
    //     top (isFarFromTop) below, independent of the filter row.
    private var collapsibleFiltersExpandedHeight = -1

    private val collapseTriggerPx by lazy { dpToPx(24) }
    private val expandTriggerPx by lazy { dpToPx(12) }
    private val nearTopThresholdPx by lazy { dpToPx(8) }

    // btnBackToTop's own state. Bug fix: this used to show as soon as
    // scrollY passed a tiny (~48dp) distance from the top, in EITHER scroll
    // direction — so it popped up after barely scrolling down. It should
    // only become eligible once the user is genuinely deep in the list, and
    // then only actually appear when they scroll back UP a little (the
    // Swiggy/Zomato pattern), not just from being far down.
    private var isFarFromTop = false
    private val deepScrollThresholdPx by lazy { resources.displayMetrics.heightPixels }
    private var backToTopLastY = 0
    private var backToTopDirectionAnchorY = 0
    private var backToTopLastDirection = 0 // -1 up, 1 down, 0 none yet

    // Restaurant-card carousel visibility check (bug fix — see class-level
    // RestaurantAdapter.isCarouselVisible kdoc for the root cause). Reuses
    // this same scroll listener rather than adding a second one, per the
    // handover's explicit instruction, but with its own throttle — the
    // header's direction-change gating is the wrong shape for this (the
    // carousel check needs to run on steady one-directional scrolling too,
    // just not on every single pixel of it).
    private var carouselCheckAnchorY = 0
    private val carouselCheckThrottlePx by lazy { dpToPx(40) }

    private fun dpToPx(dp: Int): Int =
        (dp * resources.displayMetrics.density).toInt()

    /**
     * True if [view] (a restaurantList card root) currently overlaps
     * homeNestedScroll's visible viewport. Used both at bind-time
     * (RestaurantAdapter.VH.bind(), since a card can already be on-screen
     * the moment it's bound — there's no recycling here to guarantee
     * otherwise) and from the scroll listener below.
     */
    private fun isViewWithinScrollBounds(view: android.view.View): Boolean {
        val scrollBounds = android.graphics.Rect()
        if (!binding.homeNestedScroll.getLocalVisibleRect(scrollBounds)) return false
        val scrollY = binding.homeNestedScroll.scrollY
        // getLocalVisibleRect is in homeNestedScroll's own coordinate
        // space (i.e. already scroll-adjusted to "what's currently on
        // screen" — top is always 0), so compare it directly against the
        // card's top/bottom measured relative to homeNestedScroll's
        // scrolled content, not raw window coordinates.
        val cardTop = getYRelativeToScrollContainer(view)
        if (cardTop == null) return false
        val cardBottom = cardTop + view.height
        val viewportTop = scrollY
        val viewportBottom = scrollY + scrollBounds.height()
        return cardBottom > viewportTop && cardTop < viewportBottom
    }

    private fun getYRelativeToScrollContainer(view: android.view.View): Int? {
        var y = 0
        var current: android.view.View = view
        while (true) {
            val parent = current.parent as? android.view.View ?: return null
            y += current.top
            if (parent.id == binding.homeNestedScroll.id) return y
            current = parent
        }
    }

    /**
     * Walks every currently-bound restaurantList row and starts/stops its
     * carousel based on real on-screen position — see
     * RestaurantAdapter.isCarouselVisible's kdoc for why this can't rely on
     * onAttachedToWindow/onDetachedFromWindow alone on this particular
     * screen. Throttled by the caller (only invoked once scrollY has moved
     * carouselCheckThrottlePx since the last check) rather than on every
     * scroll callback, per the same "don't re-run this on every pixel"
     * concern setupCollapsingHeader already solves for its own logic.
     */
    private fun updateCarouselVisibility() {
        val list = binding.restaurantList
        for (i in 0 until list.childCount) {
            val child = list.getChildAt(i) ?: continue
            val holder = list.getChildViewHolder(child) as? RestaurantAdapter.VH ?: continue
            holder.binding.restaurantCarousel.setVisibleToUser(isViewWithinScrollBounds(child))
        }
    }

    private fun setupCollapsingHeader() {
        val filters = binding.collapsibleFilters
        filters.post {
            if (collapsibleFiltersExpandedHeight <= 0) {
                collapsibleFiltersExpandedHeight = filters.height
                // Reserve that same height at the top of the scrollable
                // content (see filterOverlaySpacer's own layout comment) so
                // the overlay never covers/crops the promo banner below it.
                val spacer = binding.filterOverlaySpacer
                val params = spacer.layoutParams
                params.height = collapsibleFiltersExpandedHeight
                spacer.layoutParams = params
            }
        }

        binding.btnBackToTop.setOnClickListener {
            binding.homeNestedScroll.smoothScrollTo(0, 0)
        }

        binding.homeNestedScroll.setOnScrollChangeListener(
            androidx.core.widget.NestedScrollView.OnScrollChangeListener { _, _, scrollY, _, _ ->
                // Carousel visibility check runs regardless of header
                // measurement/animation state below — it's an independent
                // concern with its own throttle, not gated by the header's
                // direction-change logic. Steady one-directional scrolling
                // (e.g. a long fling down the list) must still re-check
                // periodically, which the header's gating wouldn't do once
                // direction stops changing.
                if (kotlin.math.abs(scrollY - carouselCheckAnchorY) >= carouselCheckThrottlePx) {
                    carouselCheckAnchorY = scrollY
                    updateCarouselVisibility()
                }

                // btnBackToTop — own direction/anchor tracking, independent of the header's
                // (below) so it keeps working even before the header is
                // measured. Only becomes eligible past deepScrollThresholdPx
                // (~one screen height — "kaafi scroll"), and only actually
                // shows on a real scroll-UP gesture past expandTriggerPx —
                // scrolling down further, even past the threshold, must NOT
                // show it. Once shown, resuming a real scroll-down hides it
                // again; reaching near-top always hides it too.
                val backDirection = when {
                    scrollY > backToTopLastY -> 1
                    scrollY < backToTopLastY -> -1
                    else -> backToTopLastDirection
                }
                if (backDirection != 0 && backDirection != backToTopLastDirection) {
                    backToTopDirectionAnchorY = backToTopLastY
                    backToTopLastDirection = backDirection
                }
                backToTopLastY = scrollY

                if (isFarFromTop && scrollY <= nearTopThresholdPx) {
                    isFarFromTop = false
                    animateBackToTop(visible = false)
                } else if (!isFarFromTop &&
                    scrollY > deepScrollThresholdPx &&
                    backDirection == -1 &&
                    (backToTopDirectionAnchorY - scrollY) >= expandTriggerPx
                ) {
                    isFarFromTop = true
                    animateBackToTop(visible = true)
                } else if (isFarFromTop &&
                    backDirection == 1 &&
                    (scrollY - backToTopDirectionAnchorY) >= collapseTriggerPx
                ) {
                    isFarFromTop = false
                    animateBackToTop(visible = false)
                }

                // collapsibleFilters no longer collapses/expands on scroll
                // (H3, 2026-08-10) — it just stays visible, so there's
                // nothing left to do here for the filter row.
            }
        )
    }

    /**
     * Slides down to appear, up to disappear. Driven by [isFarFromTop] from
     * the scroll listener above — no longer tied to collapsibleFilters'
     * own state (see isFarFromTop's field comment).
     */
    private fun animateBackToTop(visible: Boolean) {
        val fab = binding.btnBackToTop
        if (visible) {
            fab.visibility = android.view.View.VISIBLE
            fab.translationY = -fab.height.toFloat().coerceAtLeast(-dpToPx(48).toFloat())
            fab.animate().translationY(0f).setDuration(180L)
                .setInterpolator(android.view.animation.DecelerateInterpolator()).start()
        } else {
            fab.animate().translationY(-fab.height.toFloat().coerceAtLeast(-dpToPx(48).toFloat()))
                .setDuration(150L)
                .setInterpolator(android.view.animation.DecelerateInterpolator())
                .withEndAction { fab.visibility = android.view.View.GONE }
                .start()
        }
    }

    private fun setupExploreTiles() {
        val tiles = listOf(
            ExploreTile(
                id = "offers",
                title = getString(R.string.explore_offers),
                subtitle = getString(R.string.explore_offers_subtitle),
                iconRes = R.drawable.ic_offer_tag,
                isComingSoon = false
            ),
            ExploreTile(
                id = "top10",
                title = getString(R.string.explore_top10),
                subtitle = getString(R.string.explore_top10_subtitle),
                iconRes = R.drawable.ic_top_ranked,
                isComingSoon = false
            ),
            ExploreTile(
                id = "train",
                title = getString(R.string.explore_train),
                subtitle = getString(R.string.coming_soon),
                iconRes = R.drawable.ic_train,
                isComingSoon = true
            ),
            ExploreTile(
                id = "collections",
                title = getString(R.string.explore_collections),
                subtitle = getString(R.string.coming_soon),
                iconRes = R.drawable.ic_collections,
                isComingSoon = true
            )
        )
        binding.exploreTileList.layoutManager =
            LinearLayoutManager(this, LinearLayoutManager.HORIZONTAL, false)
        binding.exploreTileList.adapter = ExploreTileAdapter(tiles) { tile -> onExploreTileTapped(tile) }
    }

    private fun onExploreTileTapped(tile: ExploreTile) {
        when (tile.id) {
            "offers" -> {
                // Reuses the same restaurant-list flow as a filter chip tap —
                // clears search/category state, filters by offer_badge_text.
                clearSearchInputProgrammatically()
                activeCategorySlug = null
                categoryAdapter.setSelected(null)
                activeFilter = "has_offer"
                binding.sectionTitle.text = getString(R.string.explore_offers)
                binding.restaurantList.adapter = restaurantAdapter
                setPopularItemsVisible(false)
                loadRestaurants()
            }
            "top10" -> {
                clearSearchInputProgrammatically()
                activeCategorySlug = null
                categoryAdapter.setSelected(null)
                activeFilter = null
                binding.sectionTitle.text = getString(R.string.explore_top10)
                binding.restaurantList.adapter = restaurantAdapter
                setPopularItemsVisible(false)
                loadRestaurants(sort = "rating", perPage = 10)
            }
            else -> {
                // "Food on train" / "Collections" — visually present, no real
                // feature behind them yet per the spec's explicit scope call.
                InAppNotifier.show(this, getString(R.string.coming_soon), InAppNotifier.Type.INFO)
            }
        }
    }

    // ---- Category chip row (Pizza / Rolls / Burger...) ----

    private fun loadCategories() {
        lifecycleScope.launch {
            try {
                val response = api.getHomeCategories()
                val list: List<FoodCategory> = response.body()?.data ?: emptyList()
                // docs/33's own plan — synthetic "Offers" chip prepended
                // client-side (not a real category row from the backend).
                // slug="__offers__" is a sentinel onCategoryTapped() checks
                // for before its usual toggle-active-category logic.
                val withOffers = listOf(
                    FoodCategory(id = -1, name = getString(R.string.explore_offers), slug = "__offers__", iconUrl = null)
                ) + list
                categoryAdapter.submit(withOffers)
                // item #19 — cached for the Discover panel's cuisine-chip
                // section (renderDiscoverCuisineChips) so opening Discover
                // never needs its own network round trip; the "__offers__"
                // sentinel is filtered out there, not here, so the pinned
                // category row above is completely unaffected by this cache
                // existing.
                discoverCategoriesCache = list
                if (binding.discoverPanel.visibility == android.view.View.VISIBLE) {
                    renderDiscoverCuisineChips()
                }
            } catch (e: Exception) {
                // Non-fatal — the row just stays empty if categories fail to load.
            }
        }
    }

    private fun onCategoryTapped(category: FoodCategory) {
        // "Offers" chip (docs/33/34/35) — opens its own browse screen
        // instead of becoming the active category filter. Must come before
        // the toggle logic below so this chip never sets
        // activeCategorySlug and never calls loadCategoryItems().
        if (category.slug == "__offers__") {
            startActivity(Intent(this, com.anydrop.food.ui.offers.OfferScreenActivity::class.java))
            return
        }
        // Tapping the already-active category again clears it back to "All".
        activeCategorySlug = if (activeCategorySlug == category.slug) null else category.slug
        categoryAdapter.setSelected(activeCategorySlug)
        clearSearchInputProgrammatically()
        if (activeCategorySlug == null) {
            binding.sectionTitle.text = getString(R.string.restaurants_near_you)
            binding.restaurantList.adapter = restaurantAdapter
            loadRestaurants()
            setPopularItemsVisible(!popularItemsAdapter.isEmpty())
        } else {
            binding.sectionTitle.text = category.name
            loadCategoryItems(category)
            setPopularItemsVisible(false)
        }
    }

    private fun loadCategoryItems(category: FoodCategory) {
        contentLoadJob?.cancel()
        binding.swipeRefresh.isRefreshing = true
        contentLoadJob = lifecycleScope.launch {
            try {
                val vegOnly = VegModeManager.isVegOnly(this@HomeActivity)
                val response = api.getCategoryItems(
                    slug = category.slug,
                    vegOnly = if (vegOnly) "1" else null,
                    // Bug: category (e.g. "Thali") and a filter chip (e.g.
                    // "Under ₹200") looked like they combined — chip stayed
                    // highlighted with its × — but this call never sent
                    // `activeFilter` at all, so the chip was purely cosmetic
                    // once a category was active. Now forwarded to the
                    // backend the same way loadRestaurants() already does.
                    filter = activeFilter
                )
                binding.swipeRefresh.isRefreshing = false
                val items: List<SearchItem> = response.body()?.data?.items ?: emptyList()
                binding.restaurantList.adapter = searchAdapter
                searchAdapter.submit(emptyList(), items)
                setEmptyState(items.isEmpty(), getString(R.string.empty_search_results))
            } catch (e: kotlinx.coroutines.CancellationException) {
                // A newer request superseded this one — not a real error,
                // and the newer job is already updating the UI itself.
                throw e
            } catch (e: Exception) {
                binding.swipeRefresh.isRefreshing = false
                setEmptyState(true, getString(R.string.empty_search_results))
                InAppNotifier.show(this@HomeActivity, "Couldn't load items. Check your connection.", InAppNotifier.Type.ERROR)
            }
        }
    }

    // ---- Search ----

    /**
     * Clears the search box from code (category tap, promo-banner tap,
     * Explore tile tap) WITHOUT letting the debounced search TextWatcher
     * fire afterwards. This was the real root cause of "category filter
     * flashes correctly then reverts a moment later, only a manual pull-to-
     * refresh brings it back": `searchInput.setText("")` triggers
     * `afterTextChanged`, which schedules a `runSearchOrReload("")` 400ms
     * later. That callback has no idea a category/filter was just selected —
     * it unconditionally resets the section title, swaps back to
     * `restaurantAdapter`, and calls the plain `loadRestaurants()`, silently
     * overwriting the just-applied filtered view a moment after the tap.
     *
     * First attempt at this fix only cancelled the *previously pending*
     * `searchRunnable` — but `setText("")` still fires the watcher, which
     * immediately schedules a brand-new runnable 400ms out regardless, so
     * the revert still happened just delayed by one recreation. The actual
     * fix is `isProgrammaticSearchClear`: the watcher checks it first and
     * does nothing at all (no reschedule) while it's true.
     */
    private var isProgrammaticSearchClear = false

    private fun clearSearchInputProgrammatically() {
        searchRunnable?.let { searchHandler.removeCallbacks(it) }
        isProgrammaticSearchClear = true
        binding.searchInput.setText("")
        isProgrammaticSearchClear = false
        currentQuery = ""
        // I3 — every caller of this function is leaving search mode for
        // something else (category tap, offers tile, promo banner, etc.),
        // and isProgrammaticSearchClear suppresses the watcher that would
        // otherwise reach runSearchOrReload's own GONE branch — so hide the
        // filters pill here once, rather than at each of those call sites.
        binding.btnSearchFilters.visibility = android.view.View.GONE
        // item #19 — same reasoning: isProgrammaticSearchClear also
        // suppresses the TextWatcher branch that would otherwise reopen
        // Discover on this now-empty text, so hide it explicitly here too.
        hideDiscoverPanel()
    }

    private fun setupSearch() {
        binding.searchInput.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
            override fun afterTextChanged(s: Editable?) {
                if (isProgrammaticSearchClear) return
                val text = s?.toString()?.trim().orEmpty()
                currentQuery = text
                if (text.isNotEmpty() && activeCategorySlug != null) {
                    activeCategorySlug = null
                    categoryAdapter.setSelected(null)
                }
                // item #19 — Discover only makes sense pre-search (empty
                // query). The moment real text is typed, hide it and let
                // runSearchOrReload's own reactive-results path take over,
                // same as it always has; an empty box with focus regained
                // (e.g. backspacing everything out) brings Discover straight
                // back rather than falling through to the plain Home feed.
                if (text.isEmpty() && binding.searchInput.hasFocus()) {
                    showDiscoverPanel()
                } else {
                    hideDiscoverPanel()
                }
                searchRunnable?.let { searchHandler.removeCallbacks(it) }
                val runnable = Runnable { runSearchOrReload(text) }
                searchRunnable = runnable
                // Debounce so we don't hit the API on every keystroke.
                searchHandler.postDelayed(runnable, 400)
            }
        })
        binding.searchInput.setOnFocusChangeListener { _, hasFocus ->
            if (hasFocus && binding.searchInput.text?.toString()?.trim().isNullOrEmpty()) {
                showDiscoverPanel()
            } else if (!hasFocus && binding.searchInput.text?.toString()?.trim().isNullOrEmpty()) {
                // Losing focus with nothing typed (back button, tapping
                // elsewhere) — nothing was searched, so just dismiss back to
                // whatever Home was already showing underneath. A query that
                // WAS typed keeps Discover hidden regardless of focus, per
                // the TextWatcher branch above — this branch only covers the
                // "opened it, then backed out without typing" case.
                hideDiscoverPanel()
            }
        }
    }

    // ---- Discover pre-search state (item #19) ----

    /**
     * Shows the Discover overlay and (re)populates all three of its
     * sections. Cheap to call repeatedly — history/cuisine chips are pure
     * local-state renders, and trending dishes are fetched at most once per
     * Activity instance ([discoverTrendingLoaded]) since that row's content
     * doesn't change meaningfully within one Home session.
     */
    private fun showDiscoverPanel() {
        binding.discoverPanel.visibility = android.view.View.VISIBLE
        renderSearchHistoryChips()
        renderDiscoverCuisineChips()
        if (!discoverTrendingLoaded) {
            discoverTrendingLoaded = true
            loadDiscoverTrending()
        }
    }

    private fun hideDiscoverPanel() {
        binding.discoverPanel.visibility = android.view.View.GONE
    }

    /** Rebuilds the "Recent searches" chip row from [SearchHistoryManager].
     * Whole-section visibility follows "any history at all", per the
     * layout's own "hidden entirely when empty" comment. */
    private fun renderSearchHistoryChips() {
        val history = SearchHistoryManager.getHistory(this)
        if (history.isEmpty()) {
            binding.discoverHistorySection.visibility = android.view.View.GONE
            return
        }
        binding.discoverHistorySection.visibility = android.view.View.VISIBLE
        binding.searchHistoryChipGroup.removeAllViews()
        history.forEach { term ->
            val chip = Chip(this).apply {
                text = term
                isCheckable = false
                textSize = 12f
                isCloseIconVisible = true
                closeIconContentDescription = getString(R.string.discover_remove_search_term)
                setOnClickListener {
                    // Tapping the chip itself runs that search immediately —
                    // same as typing it and having the debounce fire, minus
                    // the wait. Sets the text via the real (non-programmatic)
                    // path so the existing TextWatcher drives everything
                    // (hides Discover, schedules runSearchOrReload) exactly
                    // as if the user had typed it themselves.
                    binding.searchInput.setText(term)
                    binding.searchInput.setSelection(term.length)
                }
                setOnCloseIconClickListener {
                    SearchHistoryManager.removeTerm(this@HomeActivity, term)
                    renderSearchHistoryChips()
                }
            }
            binding.searchHistoryChipGroup.addView(chip)
        }
    }

    private fun setupDiscoverPanel() {
        binding.btnClearSearchHistory.setOnClickListener {
            SearchHistoryManager.clear(this)
            renderSearchHistoryChips()
        }
    }

    /** Cuisine shortcuts reuse the exact same [FoodCategory] list the
     * pinned category row already loads (cached from [loadCategories]) —
     * no second network call, no second data source to keep in sync. */
    private fun renderDiscoverCuisineChips() {
        val categories = discoverCategoriesCache.filter { it.slug != "__offers__" }
        if (categories.isEmpty()) {
            binding.discoverCuisinesSection.visibility = android.view.View.GONE
            return
        }
        binding.discoverCuisinesSection.visibility = android.view.View.VISIBLE
        binding.discoverCuisineChipGroup.removeAllViews()
        categories.forEach { category ->
            val chip = Chip(this).apply {
                text = category.name
                isCheckable = false
                textSize = 12f
                setOnClickListener {
                    // clearSearchInputProgrammatically() already hides
                    // Discover itself (see its own item #19 comment) — no
                    // separate hideDiscoverPanel() call needed here.
                    clearSearchInputProgrammatically()
                    onCategoryTapped(category)
                }
            }
            binding.discoverCuisineChipGroup.addView(chip)
        }
    }

    /** "Trending near you" row — plain reuse of the same endpoint/adapter
     * shape as Home's own Popular row (see [loadPopularItems]), just into
     * [discoverTrendingAdapter]/[binding.discoverTrendingList] instead. */
    private fun loadDiscoverTrending() {
        lifecycleScope.launch {
            try {
                val response = api.getPopularItems()
                val vegOnly = VegModeManager.isVegOnly(this@HomeActivity)
                var items: List<PopularItem> = response.body()?.data?.items ?: emptyList()
                if (vegOnly) items = items.filter { it.isVeg }
                discoverTrendingAdapter.submit(items)
                binding.discoverTrendingSection.visibility =
                    if (items.isNotEmpty()) android.view.View.VISIBLE else android.view.View.GONE
            } catch (e: Exception) {
                // Non-fatal — same "row just stays hidden" behavior as
                // Home's own Popular row on failure.
                binding.discoverTrendingSection.visibility = android.view.View.GONE
            }
        }
    }

    private fun setupVoiceSearch() {
        binding.btnVoiceSearch.setOnClickListener {
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                )
                putExtra(RecognizerIntent.EXTRA_PROMPT, getString(R.string.voice_search_prompt))
            }
            try {
                voiceSearchLauncher.launch(intent)
            } catch (e: ActivityNotFoundException) {
                InAppNotifier.show(this, getString(R.string.voice_search_unavailable), InAppNotifier.Type.ERROR)
            }
        }
    }

    private fun runSearchOrReload(query: String) {
        if (query.length < 2) {
            binding.sectionTitle.text = getString(R.string.restaurants_near_you)
            binding.filterScroll.visibility = android.view.View.VISIBLE
            binding.categoryList.visibility = android.view.View.VISIBLE
            binding.btnSearchFilters.visibility = android.view.View.GONE
            binding.restaurantList.adapter = restaurantAdapter
            loadRestaurants()
            setPopularItemsVisible(!popularItemsAdapter.isEmpty())
            return
        }
        binding.sectionTitle.text = getString(R.string.search_results_for, query)
        binding.filterScroll.visibility = android.view.View.GONE
        binding.categoryList.visibility = android.view.View.GONE
        binding.restaurantList.adapter = searchAdapter
        setPopularItemsVisible(false)
        contentLoadJob?.cancel()
        binding.swipeRefresh.isRefreshing = true
        contentLoadJob = lifecycleScope.launch {
            try {
                // Search returns BOTH the matching restaurant(s) AND every
                // menu item whose name matches — each item tagged with its
                // own restaurant_id/restaurant_name, including dishes from
                // OTHER restaurants for the same query ("Also available at").
                // I3 — lat/lng now passed so search.php's distance_km comes
                // back populated (it was already accepting these params,
                // just never sent from here), which is what the "nearby"
                // filter option filters against.
                val activeAddress = ActiveAddressManager.get(this@HomeActivity)
                val response = api.search(
                    query = query,
                    lat = activeAddress?.latitude,
                    lng = activeAddress?.longitude
                )
                binding.swipeRefresh.isRefreshing = false
                val body = response.body()?.data
                val restaurants = body?.restaurants ?: emptyList()
                val items = body?.items ?: emptyList()

                val vegOnly = VegModeManager.isVegOnly(this@HomeActivity)
                rawSearchRestaurants = if (vegOnly) restaurants.filter { it.isVegOnly } else restaurants
                rawSearchItems = if (vegOnly) items.filter { it.isVeg } else items

                binding.btnSearchFilters.visibility =
                    if (rawSearchRestaurants.isEmpty() && rawSearchItems.isEmpty()) android.view.View.GONE
                    else android.view.View.VISIBLE

                // item #19 — recorded once a search actually completes (any
                // result count, including zero — a zero-result search is
                // still a term the user cared enough to type and may want to
                // retry/edit later), not on every debounced keystroke. This
                // is the one call site that reaches a genuine "the search
                // ran" moment, as opposed to setupSearch()'s TextWatcher
                // which fires on every character.
                SearchHistoryManager.addTerm(this@HomeActivity, query)

                applySearchFiltersAndSubmit()
            } catch (e: kotlinx.coroutines.CancellationException) {
                throw e
            } catch (e: Exception) {
                binding.swipeRefresh.isRefreshing = false
                setEmptyState(true, getString(R.string.empty_search_results))
                InAppNotifier.show(this@HomeActivity, "Search failed. Check your connection.", InAppNotifier.Type.ERROR)
            }
        }
    }

    /** I3 — applies [searchFilters] against the latest raw search response
     * and re-submits to [searchAdapter]. Called after a new search comes
     * back, and again from [setupSearchFilters]'s onApply once the sheet
     * closes, so toggling filters never needs a fresh network call. */
    private fun applySearchFiltersAndSubmit() {
        val cuisineTagsByRestaurantId = rawSearchRestaurants.associate { r ->
            r.id to r.cuisineTags.orEmpty().split(",").map { it.trim() }.filter { it.isNotBlank() }
        }
        val filteredRestaurants = rawSearchRestaurants.filter { searchFilters.matches(it) }
        val filteredItems = rawSearchItems.filter { item ->
            searchFilters.matches(item, cuisineTagsByRestaurantId[item.restaurantId].orEmpty())
        }
        searchAdapter.submit(filteredRestaurants, filteredItems)
        setEmptyState(searchAdapter.isEmpty(), getString(R.string.empty_search_results))
    }

    /** I3 — wires the "Filters" pill shown while browsing search results. */
    private fun setupSearchFilters() {
        binding.btnSearchFilters.setOnClickListener {
            val activeAddress = ActiveAddressManager.get(this@HomeActivity)
            val hasLocation = activeAddress?.latitude != null && activeAddress.longitude != null
            val sheet = SearchFiltersBottomSheet.newInstance(
                restaurants = rawSearchRestaurants,
                items = rawSearchItems,
                hasLocation = hasLocation,
                current = searchFilters
            )
            sheet.onApply = { newFilters ->
                searchFilters = newFilters
                applySearchFiltersAndSubmit()
            }
            sheet.show(supportFragmentManager, "search_filters")
        }
    }

    private fun reloadCurrentView() {
        when {
            currentQuery.length >= 2 -> runSearchOrReload(currentQuery)
            activeCategorySlug != null -> {
                val category = FoodCategory(0, binding.sectionTitle.text.toString(), activeCategorySlug!!, null)
                loadCategoryItems(category)
            }
            else -> loadRestaurants()
        }
    }

    // ---- Veg toggle (Zomato-style, default ON) ----

    private fun setupVegToggle() {
        applyVegToggleUi(VegModeManager.isVegOnly(this), animate = false)
        binding.vegToggleContainer.setOnClickListener {
            val newValue = !VegModeManager.isVegOnly(this)
            VegModeManager.setVegOnly(this, newValue)
            applyVegToggleUi(newValue, animate = true)
            reloadCurrentView()
            loadPopularItems()
            // item #19 — Discover's own Trending row is a separate adapter/
            // fetch from the Home Popular row above (see discoverTrendingAdapter's
            // own comment), so toggling veg mode while Discover happens to be
            // open (vegToggleContainer stays tappable above it — same row as
            // searchBarContainer, not inside the overlay) needs its own
            // refetch, same as loadPopularItems() does for the Home row.
            if (binding.discoverPanel.visibility == android.view.View.VISIBLE) {
                loadDiscoverTrending()
            }
        }
    }

    private fun applyVegToggleUi(vegOnly: Boolean, animate: Boolean) {
        binding.vegToggleTrack.setBackgroundResource(
            if (vegOnly) R.drawable.bg_veg_toggle_track_on else R.drawable.bg_veg_toggle_track_off
        )
        binding.vegToggleDot.setBackgroundResource(
            if (vegOnly) R.drawable.dot_veg_fill else R.drawable.dot_nonveg_fill
        )
        val trackWidthPx = (46 * resources.displayMetrics.density)
        val thumbWidthPx = (20 * resources.displayMetrics.density)
        val padding = (3 * resources.displayMetrics.density)
        val targetX = if (vegOnly) (trackWidthPx - thumbWidthPx - padding * 2) else 0f
        if (animate) {
            binding.vegToggleThumb.animate().translationX(targetX).setDuration(180).start()
        } else {
            binding.vegToggleThumb.translationX = targetX
        }
        binding.vegToggleLabel.setTextColor(
            getColor(if (vegOnly) R.color.veg_green else R.color.text_secondary)
        )
    }

    // ---- Filter chips (All / Near & Fast / Under ₹200 / Pure Veg / Open now / Rating) ----

    private fun setupFilterChips() {
        val chips = listOf(
            binding.chipAll to null,
            binding.chipNearFast to "near_fast",
            binding.chipUnder200 to "under_200",
            binding.chipPureVeg to "pure_veg",
            binding.chipOpenNow to "open_now",
            binding.chipRating to "rating_4"
        )

        // Bug 1.2: shows a close (×) icon on whichever chip is currently
        // active (skips "All" — nothing to clear there) so clearing a
        // filter is discoverable instead of only "tap All" working.
        fun applyChipSelectionUi() {
            chips.forEach { (c, filterValue) ->
                val isSelected = filterValue == activeFilter
                c.setBackgroundResource(
                    if (isSelected) R.drawable.bg_chip_selected else R.drawable.bg_chip_unselected
                )
                val showClose = isSelected && filterValue != null
                c.setCompoundDrawablesWithIntrinsicBounds(
                    0, 0, if (showClose) R.drawable.ic_close else 0, 0
                )
                c.compoundDrawablePadding =
                    if (showClose) (6 * resources.displayMetrics.density).toInt() else 0
            }
        }

        chips.forEach { (chip, filterValue) ->
            chip.setOnClickListener {
                // Cancel any debounced search callback still waiting to fire —
                // otherwise a stale search/reload from before the tap could
                // still land after this filter's request and stomp on it.
                searchRunnable?.let { searchHandler.removeCallbacks(it) }
                // Tapping the already-active filter chip again clears it back
                // to "All" — the close icon above visually signals this.
                activeFilter = if (activeFilter == filterValue) null else filterValue
                applyChipSelectionUi()
                // Bug: previously this always switched to restaurantAdapter
                // and called loadRestaurants(), even while a category chip
                // (e.g. "Thali") was active — the filter chip would show as
                // selected (with its × icon) but silently do nothing, since
                // loadCategoryItems() never received it and this call
                // replaced the category view outright the moment a filter
                // was tapped. A category and a filter chip can be active
                // together now — route to whichever request actually
                // applies both.
                val activeCategory = activeCategorySlug
                if (activeCategory != null) {
                    loadCategoryItems(FoodCategory(0, binding.sectionTitle.text.toString(), activeCategory, null))
                } else {
                    binding.restaurantList.adapter = restaurantAdapter
                    // Bug 1.8: hide the Popular row the instant a real filter is
                    // applied (not just next time loadPopularItems() happens to
                    // run) — reappears via the same check when "All" is tapped.
                    setPopularItemsVisible(isBrowsingDefaultHome() && !popularItemsAdapter.isEmpty())
                    loadRestaurants()
                }
            }
        }

        applyChipSelectionUi()
    }

    private fun loadRestaurants(sort: String? = null, perPage: Int? = null) {
        contentLoadJob?.cancel()
        binding.swipeRefresh.isRefreshing = true
        contentLoadJob = lifecycleScope.launch {
            try {
                val vegOnly = VegModeManager.isVegOnly(this@HomeActivity)
                // part 9 handover — this is the actual fix: send the active
                // address's lat/lng so restaurants/list.php's delivery-radius
                // filter (already live server-side since part 9) has
                // something to filter against. Null/null when no address is
                // resolved yet — matches the "don't hide behind an
                // unresolved fix" fallback the backend already relies on.
                val activeAddress = ActiveAddressManager.get(this@HomeActivity)
                val response = api.getRestaurants(
                    lat = activeAddress?.latitude,
                    lng = activeAddress?.longitude,
                    filter = activeFilter,
                    vegOnly = if (vegOnly) "1" else null,
                    sort = sort ?: "rating",
                    perPage = perPage
                )
                binding.swipeRefresh.isRefreshing = false
                val list: List<Restaurant> = response.body()?.data?.data ?: emptyList()
                restaurantAdapter.submit(list)
                // Initial-load visibility pass — the scroll listener only
                // fires on an actual scroll event, but restaurantList lays
                // out every row up front (the anti-pattern this whole fix
                // exists for), so the first screenful of cards is already
                // "on screen" the instant this data lands, before the user
                // has scrolled at all. Without this, those first cards'
                // binds already correctly deferred starting their timer
                // (see RestaurantAdapter.isCarouselVisible's default), but
                // nothing would ever tell them they're actually visible
                // until a scroll happened. Posted so it runs after this
                // submit()'s layout pass has actually measured the rows.
                binding.restaurantList.post { updateCarouselVisibility() }
                // §2.3 — an empty result on the plain, unfiltered/unsearched
                // Home feed (not a filter chip, not a category, not a veg-only
                // toggle narrowing things down) is treated as "this area isn't
                // served yet" rather than a generic empty state — a blank list
                // on first open reads as broken, not as "we haven't launched
                // here." A filtered/categorised/searched empty result still
                // uses the plain empty-state message below, since that's a
                // real "no matches" case, not an unserved area.
                val isUnfilteredDefaultView = isBrowsingDefaultHome() && !vegOnly
                if (list.isEmpty() && isUnfilteredDefaultView) {
                    setServiceAreaUnavailable(true)
                    setEmptyState(false, getString(R.string.empty_restaurants))
                    lastAreaHasRestaurants = false
                } else {
                    setServiceAreaUnavailable(false)
                    setEmptyState(list.isEmpty(), getString(R.string.empty_restaurants))
                    // Only a genuine unfiltered read tells us anything about
                    // the area itself — a filtered/categorised/searched
                    // empty result doesn't mean the area has no
                    // restaurants, so don't touch the flag for those.
                    if (isUnfilteredDefaultView) lastAreaHasRestaurants = true
                }
                updateGpsOffBanner()
            } catch (e: kotlinx.coroutines.CancellationException) {
                throw e
            } catch (e: Exception) {
                binding.swipeRefresh.isRefreshing = false
                setServiceAreaUnavailable(false)
                setEmptyState(true, getString(R.string.empty_restaurants))
                InAppNotifier.show(
                    this@HomeActivity,
                    "Couldn't load restaurants. Pull down to retry.",
                    InAppNotifier.Type.ERROR
                )
                updateGpsOffBanner()
            }
        }
    }

    private fun setEmptyState(isEmpty: Boolean, message: String) {
        binding.emptyState.visibility = if (isEmpty) android.view.View.VISIBLE else android.view.View.GONE
        binding.emptyStateText.text = message
    }

    // §2.3 — toggles the full-screen "not available in your area yet" state,
    // which replaces swipeRefresh's whole scrolling content (banner,
    // categories, filters, restaurant list) rather than layering inside it,
    // since a genuinely unserved area has nothing useful to browse at all.
    private fun setServiceAreaUnavailable(show: Boolean) {
        binding.serviceAreaUnavailable.visibility = if (show) android.view.View.VISIBLE else android.view.View.GONE
        binding.swipeRefresh.visibility = if (show) android.view.View.GONE else android.view.View.VISIBLE
    }
}
