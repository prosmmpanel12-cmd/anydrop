package com.anydrop.food.ui.restaurant

import android.Manifest
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Bundle
import android.os.Looper
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.ContextCompat
import androidx.core.view.children
import androidx.lifecycle.lifecycleScope
import androidx.recyclerview.widget.LinearLayoutManager
import coil.load
import com.google.android.material.chip.Chip
import com.anydrop.food.R
import com.anydrop.food.data.CartManager
import com.anydrop.food.data.FavoritesManager
import com.anydrop.food.databinding.ActivityRestaurantDetailBinding
import com.anydrop.food.network.ApiClient
import com.anydrop.food.network.RestaurantDetail
import com.anydrop.food.ui.cart.CartBottomSheetFragment
import com.anydrop.food.ui.common.InAppNotifier
import com.anydrop.food.ui.itemdetail.ItemDetailBottomSheetFragment
import kotlinx.coroutines.launch
import java.util.Locale

class RestaurantDetailActivity : AppCompatActivity() {

    // Cart items get added/removed from this screen's menu list — force an
    // immediate (non-debounced) sync on leaving, so "add item then switch
    // apps" isn't lost waiting on CartSyncManager's 1s debounce timer.
    override fun onStop() {
        super.onStop()
        com.anydrop.food.data.CartSyncManager.syncNow(this)
    }

    companion object {
        const val EXTRA_RESTAURANT_ID = "extra_restaurant_id"
        const val EXTRA_RESTAURANT_NAME = "extra_restaurant_name"
        const val EXTRA_RESTAURANT_COVER_URL = "extra_restaurant_cover_url"
        // ETA isn't part of the restaurants/menu.php restaurant block (ETA/distance are only
        // computed by the list endpoints against the customer's location), so Home still passes
        // it through as an extra when available; everything else self-fetches via getMenu().
        const val EXTRA_ETA_MINUTES = "extra_eta_minutes"

        // Item #20 — scroll-sync tuning.
        //
        // Pixels of slack added when deciding which category header is "at the
        // top". Without it a header sitting exactly on the boundary flickers
        // between two categories from sub-pixel rounding; with it, a category
        // becomes current as its header nears the top rather than only once
        // fully past.
        private const val CATEGORY_PROBE_SLOP_PX = 24

        // How long after the LAST scroll movement of a chip-tap/Menu-button
        // smooth scroll the scroll listener stays muted (see
        // isProgrammaticJump). Longer than a frame gap so the mute isn't
        // released mid-animation, short enough that a real user drag right
        // after the jump is picked up promptly.
        private const val JUMP_SETTLE_MS = 350L
    }

    private lateinit var binding: ActivityRestaurantDetailBinding
    private val api by lazy { ApiClient.create(this) }
    private var restaurantId: Int = 0
    private var restaurantName: String = ""
    private lateinit var adapter: MenuAdapter
    private var isSaved: Boolean = false
    // Category name -> its header row's adapter position, built once per
    // menu load in buildCategoryTabs(); reused by both the horizontal chip
    // tab bar and the floating Menu jump button's popup list (§2.5) so the
    // two "jump to category" entry points always stay in sync.
    private var categoryPositions: List<Pair<String, Int>> = emptyList()

    // Item #20 — two-way category chip/scroll sync.
    //
    // Y offset (in scrollContainer's own content coordinates, i.e. the same
    // space as scrollY) of each category's header row, parallel to
    // categoryPositions. Measured once after each menu (re)bind by
    // measureCategoryOffsets() instead of asking RecyclerView for a
    // ViewHolder on every scroll event — the scroll listener fires every
    // frame during a fling, so it must stay a cheap array lookup.
    private var categoryOffsets: IntArray = IntArray(0)

    // Index (into categoryPositions) of the category the chips currently
    // show as active. Single source of truth for BOTH chip rows (the
    // in-flow one and the pinned one) — everything that changes the active
    // chip goes through setActiveCategory().
    private var activeCategoryIndex: Int = 0

    // While a chip-tap / Menu-button jump's smooth scroll is animating, the
    // scroll listener would otherwise re-derive the "current" category from
    // every intermediate frame and make the highlight flicker through each
    // category it flies past. Set true when a jump starts; the listener
    // ignores scroll events until the scroll settles on the target.
    private var isProgrammaticJump: Boolean = false
    private val jumpSettleRunnable = Runnable { isProgrammaticJump = false }

    // features.md §1 — the veg-mode-filtered categories as fetched, kept
    // separately from whatever's currently bound to the adapter so
    // MenuFiltersBottomSheet's filter/sort can be applied and re-applied
    // (e.g. re-opening the sheet after Apply) without re-fetching.
    private var loadedCategories: List<com.anydrop.food.network.MenuCategory> = emptyList()
    private var restaurantIsVegOnly: Boolean = false
    private var activeFilters: MenuFilters = MenuFilters()

    // features.md §6 — resolved lazily, non-blocking (see resolveLocationThenLoad()).
    // Kept here so a resolved fix survives the silent re-fetch / rebind and isn't
    // re-requested on things like onResume().
    private var resolvedLat: Double? = null
    private var resolvedLng: Double? = null

    // Bug 3 — dish id to scroll-to-and-glow once the menu is loaded and
    // bound, from a shared item link. Cleared after the first successful
    // attempt so a later unrelated re-submit (filters, GPS re-fetch) never
    // re-triggers the scroll/glow.
    private var pendingHighlightItemId: Int? = null

    private val locationPermissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            if (granted) fetchCurrentLocation()
            // Denied: no toast here — the screen already rendered without
            // distance/ETA via the immediate no-lat/lng loadMenu() call, so
            // this is a silent no-op rather than an interruption.
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityRestaurantDetailBinding.inflate(layoutInflater)
        setContentView(binding.root)

        // Bug 3 — a shared dish link (anydrop://item?rid=..&iid=.., see
        // ItemDetailBottomSheetFragment.buildShareLink()) opens this
        // Activity via ACTION_VIEW instead of the normal "tap a
        // restaurant card" extras. pendingHighlightItemId is consumed once
        // the menu finishes loading (see applyFiltersAndSubmit()) to
        // scroll to + glow that dish.
        val deepLinkUri = intent.data?.takeIf { intent.action == android.content.Intent.ACTION_VIEW }
        if (deepLinkUri != null) {
            restaurantId = deepLinkUri.getQueryParameter("rid")?.toIntOrNull() ?: 0
            pendingHighlightItemId = deepLinkUri.getQueryParameter("iid")?.toIntOrNull()
        } else {
            restaurantId = intent.getIntExtra(EXTRA_RESTAURANT_ID, 0)
        }
        val name = intent.getStringExtra(EXTRA_RESTAURANT_NAME).orEmpty()
        restaurantName = name
        binding.detailRestaurantName.text = name
        val coverUrl = intent.getStringExtra(EXTRA_RESTAURANT_COVER_URL)
        if (!coverUrl.isNullOrBlank()) {
            // Immediate placeholder from the nav-intent extras, before the
            // full menu.php response (with the real banners list) has
            // loaded — same "show something instantly" intent as before
            // this was a carousel, just routed through setBanners() with
            // an empty banner list so it falls back to this single image.
            binding.bannerCarousel.setBanners(emptyList(), coverUrl)
        }

        binding.btnBack.setOnClickListener { finish() }

        adapter = MenuAdapter(
            restaurantId,
            restaurantName,
            lifecycleScope,
            onDishClick = { item ->
                val sheet = ItemDetailBottomSheetFragment.newInstance(
                    restaurantId, restaurantName, item, adapter.currentSavedState(item.id)
                )
                sheet.onAdded = {
                    // Bug fix: the card's own qty stepper used to only
                    // refresh via updateCartButton() (the floating "View
                    // Cart" pill), never itself — so it could show a
                    // different quantity than what the sheet had just set.
                    adapter.refreshCartUi(item.id)
                    updateCartButton()
                }
                sheet.onSaveStateChanged = { newState -> adapter.setSavedState(item.id, newState) }
                // Item #18 part 2 — a suggestion added from inside the sheet is a
                // DIFFERENT dish from `item`; refresh its own row on this menu so
                // its ADD button flips to a stepper (onAdded above only knows
                // about `item`).
                sheet.onOtherItemAdded = { otherId -> adapter.refreshCartUi(otherId) }
                sheet.show(supportFragmentManager, "item_detail")
            }
        ) { updateCartButton() }
        binding.menuList.layoutManager = LinearLayoutManager(this)
        binding.menuList.adapter = adapter

        // Item #20 — scroll-to-highlight. Registered once here (not in
        // buildCategoryTabs(), which runs on every menu load/filter change and
        // would stack a new listener each time). onMenuScrolled() itself
        // no-ops when there's <=1 category, so this is safe to leave attached.
        binding.scrollContainer.setOnScrollChangeListener(
            androidx.core.widget.NestedScrollView.OnScrollChangeListener { _, _, scrollY, _, _ ->
                // An in-flight chip-tap/Menu-button jump re-arms its own
                // release timer on every movement, so the mute lasts for the
                // whole animation and ends shortly after the last frame.
                if (isProgrammaticJump) {
                    binding.scrollContainer.removeCallbacks(jumpSettleRunnable)
                    binding.scrollContainer.postDelayed(jumpSettleRunnable, JUMP_SETTLE_MS)
                }
                onMenuScrolled(scrollY)
            }
        )

        binding.btnViewCart.setOnClickListener {
            // Bug fix (2026-08-10) — same stale-badge issue as Home's cart
            // button; see CartBottomSheetFragment.onCartChanged kdoc.
            CartBottomSheetFragment().apply {
                onCartChanged = { updateCartButton() }
            }.show(supportFragmentManager, "cart")
        }

        binding.detailBookmark.setOnClickListener {
            FavoritesManager.toggle(
                context = this,
                scope = lifecycleScope,
                favoriteType = "restaurant",
                favoriteId = restaurantId,
                currentlySaved = isSaved,
                onResult = { newState ->
                    isSaved = newState
                    binding.detailBookmark.setImageResource(
                        if (newState) R.drawable.ic_bookmark_filled else R.drawable.ic_bookmark_outline
                    )
                }
            )
        }

        // features.md §2 — no public per-restaurant deep link exists yet, so
        // this shares a plain-text summary via the system share sheet, same
        // approach as ItemDetailBottomSheetFragment's new share button.
        binding.detailShare.setOnClickListener {
            val shareText = getString(R.string.restaurant_share_text_format, restaurantName)
            val intent = android.content.Intent(android.content.Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(android.content.Intent.EXTRA_TEXT, shareText)
            }
            startActivity(android.content.Intent.createChooser(intent, getString(R.string.restaurant_share_chooser_title)))
        }

        binding.btnOpenFilters.setOnClickListener { openFiltersSheet() }

        // features.md §6 — menu loads immediately without lat/lng so the
        // screen renders fast; resolveLocationThenLoad() kicks off GPS
        // resolution in parallel and silently re-fetches once (if) it lands.
        loadMenu()
        resolveLocationThenLoad()
        updateCartButton()
    }

    override fun onResume() {
        super.onResume()
        updateCartButton()
    }

    private fun loadMenu() {
        lifecycleScope.launch {
            try {
                val response = api.getMenu(restaurantId, resolvedLat, resolvedLng)
                val restaurant = response.body()?.data?.restaurant
                if (restaurant != null) {
                    bindRestaurantDetail(restaurant)
                }
                var categories = response.body()?.data?.categories ?: emptyList()
                if (com.anydrop.food.data.VegModeManager.isVegOnly(this@RestaurantDetailActivity)) {
                    categories = categories
                        .map { it.copy(items = it.items.filter { item -> item.isVeg }) }
                        .filter { it.items.isNotEmpty() }
                }
                loadedCategories = categories
                restaurantIsVegOnly = restaurant?.isVegOnly ?: false
                // Any filters/sort chosen before this (re)load — e.g. pull-to-refresh isn't
                // wired on this screen today, but keeps behavior correct if that's ever added —
                // stay applied rather than silently resetting. applyFiltersAndSubmit() also
                // rebuilds the category tabs from the *filtered* list so the jump-to-category
                // positions never drift from what the adapter is actually showing.
                applyFiltersAndSubmit()
            } catch (e: Exception) {
                binding.menuEmptyState.visibility = android.view.View.VISIBLE
                InAppNotifier.show(this@RestaurantDetailActivity, "Couldn't load the menu.", InAppNotifier.Type.ERROR)
            }
        }
    }

    /**
     * features.md §6 — non-blocking GPS resolve, mirroring HomeActivity's
     * fetchCurrentLocation()/onLocationResolved() pattern (permission check,
     * last-known-location first, single-update fallback). Unlike Home's
     * address-editor flow this never blocks or shows a toast on failure —
     * the menu already loaded without lat/lng, so a missing/denied fix just
     * means the distance/ETA row and "N offers" strip stay hidden.
     */
    private fun resolveLocationThenLoad() {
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
        if (!hasGps && !hasNetwork) return // silent — see kdoc above

        val provider = if (hasGps) LocationManager.GPS_PROVIDER else LocationManager.NETWORK_PROVIDER
        try {
            val lastKnown = locationManager.getLastKnownLocation(provider)
            if (lastKnown != null) {
                onLocationResolved(lastKnown)
            } else {
                locationManager.requestSingleUpdate(provider, { location -> onLocationResolved(location) }, Looper.getMainLooper())
            }
        } catch (e: SecurityException) {
            // silent — see kdoc above
        }
    }

    private fun onLocationResolved(location: Location) {
        resolvedLat = location.latitude
        resolvedLng = location.longitude
        // Silent re-fetch: cheap (single GET), and applyFiltersAndSubmit()'s
        // resubmit is already idempotent, so re-binding a second time is
        // low-risk — same "just re-fetch, it's cheap" spirit as onStop()'s
        // cart sync.
        loadMenu()
    }

    /**
     * features.md §1 — opens the Filters and Sorting sheet with the current
     * menu (flattened across categories, veg-mode already applied upstream
     * in loadMenu()) and the currently active selection so re-opening the
     * sheet shows what's already applied.
     */
    private fun openFiltersSheet() {
        val flatItems = loadedCategories.flatMap { it.items }
        val sheet = MenuFiltersBottomSheet.newInstance(flatItems, restaurantIsVegOnly, activeFilters)
        sheet.onApply = { filters ->
            activeFilters = filters
            applyFiltersAndSubmit()
        }
        sheet.show(supportFragmentManager, "menu_filters")
    }

    /**
     * Applies [activeFilters] on top of [loadedCategories]: dietary/top-pick
     * chips filter items within each category (dropping categories left with
     * none), price sort re-orders items within each category rather than
     * flattening the list — keeps the existing category-header structure
     * intact instead of a bigger restructure for this pass. Also re-syncs
     * the category tab bar / jump button against whatever's actually shown,
     * so jumpToCategory() positions never drift from the adapter's rows.
     */
    private fun applyFiltersAndSubmit() {
        var result = loadedCategories.map { category ->
            category.copy(items = category.items.filter { activeFilters.matches(it) })
        }
        if (activeFilters.sortOption != MenuSortOption.NONE) {
            result = result.map { category ->
                val sortedItems = when (activeFilters.sortOption) {
                    MenuSortOption.PRICE_LOW_HIGH -> category.items.sortedBy { it.price }
                    MenuSortOption.PRICE_HIGH_LOW -> category.items.sortedByDescending { it.price }
                    MenuSortOption.NONE -> category.items
                }
                category.copy(items = sortedItems)
            }
        }
        result = result.filter { it.items.isNotEmpty() }

        adapter.submit(result)
        buildCategoryTabs(result)
        binding.menuEmptyState.visibility = if (result.isNotEmpty()) android.view.View.GONE else android.view.View.VISIBLE

        // Filters-pill visual state — highlight it while any non-default
        // filter/sort is active, same background-toggle convention used
        // everywhere else in this codebase (HomeActivity's chips, the sort
        // pills inside the sheet itself).
        binding.btnOpenFilters.setBackgroundResource(
            if (activeFilters.isDefault) R.drawable.bg_chip_unselected else R.drawable.bg_chip_selected
        )

        pendingHighlightItemId?.let { itemId ->
            scrollToItemAndGlow(itemId)
            pendingHighlightItemId = null
        }
    }

    /**
     * Bug 3 — the landing behavior for a shared dish link: scroll this
     * screen straight to the dish (same NestedScrollView-offset approach as
     * [jumpToCategory]) and give it a brief glow so it's obvious which one
     * the link pointed at, rather than just leaving the customer to spot it
     * in the full menu themselves.
     */
    private fun scrollToItemAndGlow(itemId: Int) {
        val position = adapter.findItemPosition(itemId) ?: return
        binding.menuList.post {
            val targetView = binding.menuList.findViewHolderForAdapterPosition(position)?.itemView
                ?: return@post
            val location = IntArray(2)
            targetView.getLocationInWindow(location)
            val scrollLocation = IntArray(2)
            binding.scrollContainer.getLocationInWindow(scrollLocation)
            val targetY = binding.scrollContainer.scrollY + (location[1] - scrollLocation[1])
            binding.scrollContainer.smoothScrollTo(0, targetY)

            targetView.postDelayed({ glow(targetView) }, 250)
        }
    }

    /** Warm-orange overlay that fades out over ~1.1s — a `foreground` on the
     * row so the dish's own background/text stay untouched underneath. */
    private fun glow(view: android.view.View) {
        val overlay = android.graphics.drawable.ColorDrawable(getColor(R.color.anydrop_primary_container))
        overlay.alpha = 220
        view.foreground = overlay
        android.animation.ObjectAnimator.ofInt(overlay, "alpha", 220, 0).apply {
            duration = 1100
            startDelay = 350
            addUpdateListener { view.invalidate() }
            addListener(object : android.animation.AnimatorListenerAdapter() {
                override fun onAnimationEnd(animation: android.animation.Animator) {
                    if (view.foreground == overlay) view.foreground = null
                }
            })
            start()
        }
    }

    /**
     * Horizontal tab bar (§2.1) built from the categories already in the menu response
     * (restaurant-owner-defined, already ordered by sort_order server-side — no backend
     * change needed). Tapping a chip jumps the scroll position to that category's header row.
     * Hidden when there's only one non-empty category, since there's nothing to jump between.
     *
     * Item #20: builds TWO identical chip rows — the in-flow one inside the scroll content
     * and a pinned copy that takes over once the in-flow one scrolls away — and keeps them
     * in lockstep via [setActiveCategory]. Scrolling the menu now also drives which chip is
     * highlighted (see [onMenuScrolled]), not just the reverse.
     */
    private fun buildCategoryTabs(categories: List<com.anydrop.food.network.MenuCategory>) {
        binding.categoryTabsGroup.removeAllViews()
        binding.categoryTabsPinnedGroup.removeAllViews()
        var rowPosition = 0
        val positions = mutableListOf<Pair<String, Int>>()
        categories.forEach { category ->
            if (category.items.isNotEmpty()) {
                positions.add(category.name to rowPosition)
                rowPosition += 1 + category.items.size
            }
        }
        categoryPositions = positions
        categoryOffsets = IntArray(0)
        activeCategoryIndex = 0

        if (positions.size <= 1) {
            binding.categoryTabsScroll.visibility = android.view.View.GONE
            binding.categoryTabsPinnedScroll.visibility = android.view.View.GONE
            binding.btnMenuJump.visibility = android.view.View.GONE
            return
        }

        binding.categoryTabsScroll.visibility = android.view.View.VISIBLE
        binding.btnMenuJump.visibility = android.view.View.VISIBLE
        binding.btnMenuJump.setOnClickListener { showCategoryJumpMenu() }
        positions.forEachIndexed { index, (name, _) ->
            binding.categoryTabsGroup.addView(makeCategoryChip(name, index))
            binding.categoryTabsPinnedGroup.addView(makeCategoryChip(name, index))
        }
        setActiveCategory(0, scrollChipIntoView = false)

        // Header rows only exist as laid-out views after the adapter's submit()
        // has been measured, so offsets can't be read synchronously here.
        // Posting to menuList runs after that layout pass (same reason
        // jumpToCategory() posts).
        binding.menuList.post { measureCategoryOffsets() }
    }

    /**
     * One category chip, used for both the in-flow and the pinned row. Styled
     * from state-list resources (chip_*_menu_tab) so the checked look is real —
     * the previous flat-color styling left "checked" visually indistinguishable
     * from unchecked, invisible for tap-to-jump but fatal for scroll-to-highlight.
     */
    private fun makeCategoryChip(name: String, index: Int): Chip {
        return Chip(this).apply {
            text = name
            isCheckable = true
            isClickable = true
            // Checked chips must stay checked when re-tapped (a category chip is
            // "you are here", not a toggle) — see the click handler below, which
            // drives state exclusively through setActiveCategory().
            isCheckedIconVisible = false
            textSize = 13f
            chipBackgroundColor = androidx.core.content.ContextCompat.getColorStateList(
                this@RestaurantDetailActivity, R.color.chip_bg_menu_tab
            )
            setTextColor(
                androidx.core.content.ContextCompat.getColorStateList(
                    this@RestaurantDetailActivity, R.color.chip_text_menu_tab
                )
            )
            chipStrokeColor = androidx.core.content.ContextCompat.getColorStateList(
                this@RestaurantDetailActivity, R.color.chip_stroke_menu_tab
            )
            chipStrokeWidth = 1.5f
            setOnClickListener {
                setActiveCategory(index, scrollChipIntoView = true)
                jumpToCategory(categoryPositions[index].second)
            }
        }
    }

    /**
     * The one place the active category chip changes — chip tap, Menu-button
     * pick, and the scroll listener all funnel through here, so both chip rows
     * and [activeCategoryIndex] can never disagree.
     *
     * [scrollChipIntoView]: also slide the chip row horizontally so the newly
     * active chip is on screen. Without this, scrolling the menu down to the
     * 8th category would highlight a chip that's off the right edge of the
     * screen where nobody can see it.
     */
    private fun setActiveCategory(index: Int, scrollChipIntoView: Boolean) {
        if (index !in categoryPositions.indices) return
        activeCategoryIndex = index
        listOf(binding.categoryTabsGroup, binding.categoryTabsPinnedGroup).forEach { group ->
            group.children.forEachIndexed { i, view ->
                (view as? Chip)?.isChecked = (i == index)
            }
        }
        if (scrollChipIntoView) {
            // Move BOTH rows, not just whichever is on screen: the in-flow row is
            // off-screen while the pinned one shows and vice versa, and the hidden
            // one must already be in the right place when it swaps in, otherwise
            // the highlighted chip would jump into view at the wrong scroll offset.
            centerChipInRow(binding.categoryTabsScroll, binding.categoryTabsGroup, index)
            centerChipInRow(binding.categoryTabsPinnedScroll, binding.categoryTabsPinnedGroup, index)
        }
    }

    /** Smooth-scrolls [row] horizontally so chip [index] of [group] sits centred. */
    private fun centerChipInRow(
        row: android.widget.HorizontalScrollView,
        group: com.google.android.material.chip.ChipGroup,
        index: Int
    ) {
        val chip = group.getChildAt(index) ?: return
        row.post {
            // chip.left is relative to the ChipGroup, which itself has a start
            // margin inside the HorizontalScrollView's content — account for it
            // so "centred" means centred on screen, not centred in the group.
            val groupOffset = (group.layoutParams as? android.view.ViewGroup.MarginLayoutParams)?.marginStart ?: 0
            val chipCenter = groupOffset + chip.left + chip.width / 2
            val target = (chipCenter - row.width / 2).coerceAtLeast(0)
            row.smoothScrollTo(target, 0)
        }
    }

    /**
     * Caches each category header's Y offset in [scrollContainer]'s content
     * coordinate space (the same space as its scrollY), so [onMenuScrolled]
     * can do a plain binary search on scroll instead of touching views.
     *
     * Reads real header ViewHolders — safe because menuList is
     * nestedScrollingEnabled=false inside a NestedScrollView, so it lays out
     * every row up front (see the same note on jumpToCategory()).
     */
    private fun measureCategoryOffsets() {
        if (categoryPositions.size <= 1) return
        val scrollLocation = IntArray(2)
        binding.scrollContainer.getLocationInWindow(scrollLocation)
        val offsets = IntArray(categoryPositions.size)
        val loc = IntArray(2)
        for ((i, pair) in categoryPositions.withIndex()) {
            val header = binding.menuList.findViewHolderForAdapterPosition(pair.second)?.itemView
            if (header == null) {
                // A header wasn't laid out yet (shouldn't happen given the
                // note above, but a silent half-measured array would make the
                // highlight land on the wrong chip). Bail out and leave the
                // listener inert; the next rebind re-measures.
                categoryOffsets = IntArray(0)
                return
            }
            header.getLocationInWindow(loc)
            offsets[i] = binding.scrollContainer.scrollY + (loc[1] - scrollLocation[1])
        }
        categoryOffsets = offsets
        // Fresh measurements may change which category is current (e.g. a
        // filter just removed the first category) — re-derive immediately.
        onMenuScrolled(binding.scrollContainer.scrollY)
    }

    /**
     * Scroll listener body. Two jobs:
     *
     * 1. Show the pinned chip row once the in-flow one has scrolled out of
     *    view, hide it again when it's back.
     * 2. Highlight the chip of whichever category header is the last one at or
     *    above the top of the visible menu area.
     */
    private fun onMenuScrolled(scrollY: Int) {
        if (categoryPositions.size <= 1) return

        // In-flow row's bottom edge, in scrollContainer content coordinates.
        // Once scrollY passes it, the in-flow row is fully off-screen.
        val inFlowBottom = binding.categoryTabsScroll.top + binding.categoryTabsScroll.height
        val shouldPin = scrollY >= inFlowBottom
        val pinned = binding.categoryTabsPinnedScroll
        val newVisibility = if (shouldPin) android.view.View.VISIBLE else android.view.View.GONE
        if (pinned.visibility != newVisibility) pinned.visibility = newVisibility

        // A chip-tap/Menu-button jump has already set the right chip; don't let
        // the in-between frames of its smooth scroll override it.
        if (isProgrammaticJump) return
        if (categoryOffsets.size != categoryPositions.size) return

        // The pinned row covers the top of the visible area once shown, so
        // "the header at the top" really means the header just below it.
        // Adding its height (only when pinned) makes a category count as
        // current the moment its header slides under the pinned row, rather
        // than one row too late.
        val probe = scrollY + (if (shouldPin) pinnedRowHeight() else 0) + CATEGORY_PROBE_SLOP_PX
        val index = currentCategoryIndexFor(probe)
        if (index != activeCategoryIndex) {
            setActiveCategory(index, scrollChipIntoView = true)
        }
    }

    /**
     * Index of the last category whose header offset is <= [probeY] (binary
     * search — offsets are ascending by construction). Falls back to 0 when
     * [probeY] is above the first header, e.g. while the restaurant info card
     * is still on screen.
     */
    private fun currentCategoryIndexFor(probeY: Int): Int {
        var lo = 0
        var hi = categoryOffsets.size - 1
        var answer = 0
        while (lo <= hi) {
            val mid = (lo + hi) ushr 1
            if (categoryOffsets[mid] <= probeY) {
                answer = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        return answer
    }

    /**
     * Popup list of every menu category, opened from the floating Menu
     * button (§2.5) — lets a customer jump straight to any category
     * without scrolling through the horizontal chip tab bar first, which
     * is the point of this button on a menu long enough to need it.
     * Selecting an entry reuses the same jumpToCategory() the chip tabs
     * use, and keeps the chip row's checked state in sync so both jump
     * entry points always agree on which category is "current".
     */
    private fun showCategoryJumpMenu() {
        val popup = android.widget.PopupMenu(this, binding.btnMenuJump)
        categoryPositions.forEachIndexed { index, (name, _) ->
            popup.menu.add(0, index, index, name)
        }
        popup.setOnMenuItemClickListener { menuItem ->
            val index = menuItem.itemId
            val (_, headerPosition) = categoryPositions[index]
            setActiveCategory(index, scrollChipIntoView = true)
            jumpToCategory(headerPosition)
            true
        }
        popup.show()
    }

    /**
     * Smooth-scrolls to a category header. While the scroll animates,
     * [onMenuScrolled] is muted (see [isProgrammaticJump]) so the highlight stays
     * on the chip the customer actually tapped instead of flickering through
     * every category the animation passes over. The caller has already set the
     * active chip via [setActiveCategory].
     */
    private fun jumpToCategory(headerPosition: Int) {
        // menuList has nestedScrollingEnabled=false inside a NestedScrollView, which makes it
        // lay out all its children up front (no internal scrolling of its own) — so the header
        // row's view is already available to look up and scroll the parent NestedScrollView to.
        binding.menuList.post {
            val targetView = binding.menuList.findViewHolderForAdapterPosition(headerPosition)?.itemView
            if (targetView != null) {
                val location = IntArray(2)
                targetView.getLocationInWindow(location)
                val scrollLocation = IntArray(2)
                binding.scrollContainer.getLocationInWindow(scrollLocation)
                var targetY = binding.scrollContainer.scrollY + (location[1] - scrollLocation[1])
                // Land the header just BELOW the pinned chip row rather than
                // hidden underneath it. Skipped for the first category: it
                // scrolls to where the in-flow row is still visible, so there's
                // no pinned row to clear.
                val inFlowBottom = binding.categoryTabsScroll.top + binding.categoryTabsScroll.height
                if (targetY >= inFlowBottom) targetY -= pinnedRowHeight()
                targetY = targetY.coerceAtLeast(0)

                // Mute the listener until the scroll settles. A fling/animation
                // reports many intermediate scrollY values; re-arming the timer
                // on each keeps the mute on for the whole animation and releases
                // it JUMP_SETTLE_MS after the last movement.
                isProgrammaticJump = true
                binding.scrollContainer.removeCallbacks(jumpSettleRunnable)
                binding.scrollContainer.smoothScrollTo(0, targetY)
                binding.scrollContainer.postDelayed(jumpSettleRunnable, JUMP_SETTLE_MS)
                // The jump chose this category explicitly; make sure the pinned
                // row is showing for it even before the first scroll event.
                if (targetY >= inFlowBottom) binding.categoryTabsPinnedScroll.visibility = android.view.View.VISIBLE
            }
        }
    }

    /**
     * The pinned chip row's height in px — the ONE value both [jumpToCategory]
     * (to land a header just below the row) and [onMenuScrolled] (to decide which
     * header is "at the top" once the row covers it) must agree on. If they used
     * different numbers, tapping a chip could land the header a few px off from
     * where the listener expects it and highlight the neighbouring category.
     *
     * The row starts GONE, so before its first showing it has no laid-out
     * height; measure it on demand (same width the real layout gives it) instead
     * of hard-coding a dp value that would drift if the chip size ever changes.
     * Cached after the first real measurement — chip size doesn't vary per menu.
     */
    private var pinnedRowHeightPx: Int = 0

    private fun pinnedRowHeight(): Int {
        val row = binding.categoryTabsPinnedScroll
        if (row.height > 0) {
            pinnedRowHeightPx = row.height
            return pinnedRowHeightPx
        }
        if (pinnedRowHeightPx > 0) return pinnedRowHeightPx
        row.measure(
            android.view.View.MeasureSpec.makeMeasureSpec(binding.scrollContainer.width, android.view.View.MeasureSpec.AT_MOST),
            android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED)
        )
        pinnedRowHeightPx = row.measuredHeight
        return pinnedRowHeightPx
    }

    private fun bindRestaurantDetail(restaurant: RestaurantDetail) {
        restaurantName = restaurant.name
        binding.detailRestaurantName.text = restaurant.name
        binding.detailCuisines.text = restaurant.cuisineTags ?: restaurant.address ?: ""

        // bugs.md §6.3 follow-up — same three-state text/color as
        // RestaurantAdapter's Home card badge (Open/Temporarily
        // unavailable/Closed), reused as-is rather than inventing new
        // copy, per the "three places must agree" requirement in bugs.md
        // §6.1. Unlike the Home card, the detail page isn't dimmed here —
        // the user already chose to open this restaurant; the label alone
        // is enough to warn them before they try to order.
        if (restaurant.isOpenNow) {
            binding.detailStatus.text = "Open"
            binding.detailStatus.setTextColor(getColor(R.color.success_fg))
        } else if (restaurant.isPaused) {
            binding.detailStatus.text = getString(R.string.restaurant_temporarily_unavailable)
            binding.detailStatus.setTextColor(getColor(R.color.paused_fg))
        } else {
            binding.detailStatus.text = "Closed"
            binding.detailStatus.setTextColor(getColor(R.color.error_fg))
        }

        binding.detailRating.text = String.format(Locale.getDefault(), "%.1f", restaurant.ratingAvg)

        // "By Xk+" ratings-count label (bug 1.1) — formats e.g. 1500 -> "By 1.5K+", 800 -> "By 800+"
        binding.detailRatingCount.text = if (restaurant.ratingCount > 0) {
            val count = restaurant.ratingCount
            val formatted = if (count >= 1000) {
                String.format(Locale.getDefault(), "%.1fK+", count / 1000.0)
            } else {
                "$count+"
            }
            "By $formatted"
        } else {
            ""
        }

        // features.md §6 — Pure Veg badge, driven directly off isVegOnly
        // (not the generic tags list — see detailTagsGroup filtering below).
        binding.detailPureVegRow.visibility =
            if (restaurant.isVegOnly) android.view.View.VISIBLE else android.view.View.GONE

        // features.md §6 — distance/address row. Hidden entirely while
        // distanceKm is null (no GPS fix yet / denied / older cached
        // response) rather than showing a bare address per the reference
        // screenshot's combined "2.7 km · Sardarpura" line.
        val distanceKm = restaurant.distanceKm
        if (distanceKm != null) {
            val locality = restaurant.address?.substringBefore(",")?.trim().orEmpty()
            binding.detailLocationText.text = getString(
                R.string.detail_distance_format,
                String.format(Locale.getDefault(), "%.1f", distanceKm),
                locality
            )
            binding.detailLocationRow.visibility = android.view.View.VISIBLE
        } else {
            binding.detailLocationRow.visibility = android.view.View.GONE
        }

        // features.md §I4 — ETA row. Shows "N mins · Schedule for later"
        // with no active pick, or "Today, h:mm a" once the customer has
        // picked a same-day slot for this restaurant (checked against
        // CartManager, since the pick lives on the cart — see
        // CartManager.getScheduledFor). Tapping the row always opens
        // ScheduleTimeSlotBottomSheet, whichever state it's in.
        val intentEta = intent.getIntExtra(EXTRA_ETA_MINUTES, -1).takeIf { it > 0 }
        val eta = restaurant.etaMinutes ?: intentEta
        if (eta != null) {
            renderEtaRowText(eta)
            binding.detailEtaRow.visibility = android.view.View.VISIBLE
        } else {
            binding.detailEtaRow.visibility = android.view.View.GONE
        }
        binding.detailEtaRow.setOnClickListener {
            val sheet = com.anydrop.food.ui.common.ScheduleTimeSlotBottomSheet.newInstance(
                openingTime = restaurant.openingTime,
                closingTime = restaurant.closingTime,
                currentSelection = CartManager.getScheduledFor(restaurant.id)
            )
            sheet.onSelected = { picked ->
                CartManager.setScheduledFor(restaurant.id, picked)
                renderEtaRowText(eta ?: 0)
                com.anydrop.food.data.CartSyncManager.scheduleSync(this)
            }
            sheet.show(supportFragmentManager, "schedule_time")
        }

        if (!restaurant.offerBadgeText.isNullOrBlank()) {
            binding.detailOfferBadge.text = restaurant.offerBadgeText
            binding.detailOfferBadge.visibility = android.view.View.VISIBLE
        } else {
            binding.detailOfferBadge.visibility = android.view.View.GONE
        }

        binding.detailTagsGroup.removeAllViews()
        // features.md §6 — "pure_veg" excluded here since it's already shown
        // by the dedicated badge above (detailPureVegRow); double-showing it
        // as a plain chip too would be redundant.
        val tags = restaurant.tags.orEmpty().filter { it.slug != "pure_veg" }
        if (tags.isNotEmpty()) {
            binding.detailTagsGroup.visibility = android.view.View.VISIBLE
            tags.forEach { tag ->
                // Checkmark-on-light-green-pill restyle (reference
                // screenshot 09) — every remaining tag here is one of the
                // "verified perk" style tags (frequently_reordered,
                // no_packaging_charges; pure_veg already filtered out
                // above), so all of them get the checkmark treatment
                // rather than picking per-slug. Reuses the same
                // ic_check_circle / success_fg / success_bg combo as the
                // "Highly reordered" pill on menu item cards
                // (item_menu_item.xml) instead of introducing new assets.
                val chip = Chip(this).apply {
                    text = tag.name
                    isClickable = false
                    isCheckable = false
                    textSize = 11f
                    chipMinHeight = 28f * resources.displayMetrics.density
                    setChipBackgroundColorResource(R.color.success_bg)
                    setTextColor(getColor(R.color.success_fg))
                    chipStrokeWidth = 0f
                    chipIcon = ContextCompat.getDrawable(this@RestaurantDetailActivity, R.drawable.ic_check_circle)
                    isChipIconVisible = true
                    chipIconTint = android.content.res.ColorStateList.valueOf(getColor(R.color.success_fg))
                    chipIconSize = 14f * resources.displayMetrics.density
                }
                binding.detailTagsGroup.addView(chip)
            }
        } else {
            binding.detailTagsGroup.visibility = android.view.View.GONE
        }

        // features.md §6 — offer strip, e.g. "3 offers ⌄". Opens
        // OffersBottomSheetFragment with the same offers list on tap.
        val offers = restaurant.offers.orEmpty()
        if (offers.isNotEmpty()) {
            binding.detailOffersDivider.visibility = android.view.View.VISIBLE
            binding.detailOffersStrip.visibility = android.view.View.VISIBLE
            binding.detailOffersCount.setOfferTexts(
                offers.map { o ->
                    // "{title} · {mechanic/description}" — same join
                    // get_offer_strip_for_restaurant()'s own kdoc uses
                    // server-side; description is only ever null for a
                    // pre-2026-09-19 cached response shape (defensive,
                    // not expected from a live backend anymore).
                    if (o.description.isNullOrBlank()) o.title else "${o.title} · ${o.description}"
                }
            )
            binding.detailOffersStrip.setOnClickListener {
                OffersBottomSheetFragment.newInstance(offers).show(supportFragmentManager, "offers")
            }
        } else {
            binding.detailOffersDivider.visibility = android.view.View.GONE
            binding.detailOffersStrip.visibility = android.view.View.GONE
        }

        isSaved = restaurant.isSaved
        binding.detailBookmark.setImageResource(
            if (isSaved) R.drawable.ic_bookmark_filled else R.drawable.ic_bookmark_outline
        )

        // Restaurant banners (app-owner feedback item #3, 2026-08-17) —
        // this is the real data (from menu.php, already ordered by
        // sort_order), superseding the intent-extra placeholder set in
        // onCreate(). setBanners() itself handles all three cases: 0
        // banners falls back to restaurant.coverUrl exactly as the old
        // single-ImageView code above did, 1 banner shows static (no
        // dots/timer — the app-owner's explicit ask), 2+ auto-advances.
        binding.bannerCarousel.setBanners(restaurant.banners.orEmpty(), restaurant.coverUrl)

        // Restaurant logo (Account tab logo-upload.php on the Restaurant
        // app) — small circular avatar next to the name, hidden entirely
        // when unset (see activity_restaurant_detail.xml's kdoc on
        // detailLogoCard for why no placeholder is shown here).
        if (!restaurant.logoUrl.isNullOrBlank()) {
            binding.detailLogoCard.visibility = android.view.View.VISIBLE
            binding.detailLogoImage.load(ApiClient.baseUrlForStaticFiles(this) + restaurant.logoUrl) {
                crossfade(true)
            }
        } else {
            binding.detailLogoCard.visibility = android.view.View.GONE
        }
    }

    /**
     * features.md §I4 — renders the ETA row's text: "N mins · Schedule for
     * later" while no same-day slot is picked (CartManager.getScheduledFor
     * is null), or "Today, h:mm a" once one is. [etaMinutesFallback] is
     * only used for the unscheduled state's "N mins" — pass whatever value
     * was already resolved in bindRestaurantDetail (0 is a safe fallback
     * since the row is hidden entirely when eta is genuinely unavailable).
     */
    private fun renderEtaRowText(etaMinutesFallback: Int) {
        val scheduledFor = CartManager.getScheduledFor(restaurantId)
        val timeText = com.anydrop.food.util.ScheduledTimeFormatter.formatTime(scheduledFor)
        binding.detailEta.text = if (timeText != null) {
            getString(R.string.detail_eta_scheduled_format, timeText)
        } else {
            getString(R.string.detail_eta_format, etaMinutesFallback)
        }
    }

    private fun updateCartButton() {
        val count = CartManager.getCart(restaurantId)?.totalItemCount() ?: 0
        if (count > 0) {
            binding.btnViewCart.visibility = android.view.View.VISIBLE
            binding.btnViewCart.text = "View Cart · $count item${if (count > 1) "s" else ""}"
        } else {
            binding.btnViewCart.visibility = android.view.View.GONE
        }
    }
}
