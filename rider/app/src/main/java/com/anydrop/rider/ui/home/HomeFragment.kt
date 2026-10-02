package com.anydrop.rider.ui.home

import android.Manifest
import android.annotation.SuppressLint
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import androidx.fragment.app.Fragment
import androidx.lifecycle.lifecycleScope
import androidx.recyclerview.widget.LinearLayoutManager
import com.anydrop.rider.R
import com.anydrop.rider.data.TokenManager
import com.anydrop.rider.databinding.DialogDeliveryOtpBinding
import com.anydrop.rider.databinding.DialogPickupOtpBinding
import com.anydrop.rider.databinding.FragmentHomeBinding
import com.anydrop.rider.network.ApiClient
import com.anydrop.rider.network.CurrentOrder
import com.anydrop.rider.network.DeliverOrderBody
import com.anydrop.rider.network.LocationBody
import com.anydrop.rider.network.Offer
import com.anydrop.rider.network.OnlineStatusBody
import com.anydrop.rider.network.PickupOrderBody
import com.anydrop.rider.network.RejectOrderBody
import com.anydrop.rider.network.ResendOtpBody
import com.anydrop.rider.network.parseApiError
import com.anydrop.rider.ui.available.OrdersAvailableListActivity
import com.anydrop.rider.ui.common.InAppNotifier
import com.anydrop.rider.ui.main.RiderMainActivity
import com.anydrop.rider.ui.orderdetail.RiderOrderDetailActivity
import com.anydrop.rider.ui.pending.ApplicationStatusActivity
import com.anydrop.rider.service.RiderOrderPollingService
import com.anydrop.rider.util.NetworkMonitor
import com.anydrop.rider.util.DeliveryCache
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import com.google.android.gms.tasks.CancellationTokenSource
import kotlinx.coroutines.launch

/**
 * Bottom-nav shell (v24 Part 2) — Home tab. Ported from
 * RiderDashboardActivity (see git history / that class's own kdoc for
 * the full feature history: Phase 3 R3 assignment engine, R4
 * pickup/dropoff flow, the v24 background-polling bug fix). Logic is
 * unchanged; only the Activity-specific scaffolding changed:
 *
 * - onCreate/onResume/onPause → onViewCreated/onResume/onPause (a
 *   Fragment still gets onPause/onResume calls from its host Activity's
 *   own lifecycle, so the same poller start/stop-on-visibility shape
 *   carries over directly).
 * - `binding` is now the nullable `_binding`/`binding` pair Fragments
 *   need (cleared in onDestroyView) — see AccountFragment/restaurant
 *   app's own Fragments for the same pattern already used elsewhere in
 *   this project.
 * - `this` (Activity context) → `requireContext()`/`requireActivity()`
 *   where a Context/Activity was needed (ApiClient.create,
 *   InAppNotifier.show, permission checks, dialogs).
 * - `goToLogin()`/`goToStatusScreen()` — a Fragment can't finish() its
 *   host Activity's task the way the old Activity could; these now
 *   delegate to RiderMainActivity, which owns the actual navigation
 *   (see that class's own goToLogin/goToStatusScreen).
 * - Logout button and the documents-alert TextView/notification bell
 *   moved out of this fragment's layout into RiderMainActivity's shared
 *   top bar (fragment_home.xml no longer has btnLogout/btnDocumentsAlert/
 *   btnNotifications/notificationBadge/dashboardGreeting at all) — see
 *   RiderMainActivity's kdoc for why those specific four elements
 *   became shell-level instead of per-tab.
 *
 * Everything else — online/offline toggle, the assignment-engine
 * poller, offer accept/reject, pickup/deliver + OTP dialog — is
 * line-for-line the same as the Activity version.
 *
 * 2026-09-07 — Periodic location pings MOVED to RiderOrderPollingService.
 * This fragment used to run its own `locationPoller`/`locationPollRunnable`
 * Handler loop (30s idle / 7s with an active order), the exact same
 * "foreground-only, dies on backgrounding" gap RiderOrderPollingService
 * itself was built to fix for order-offer polling (see that class's own
 * kdoc) — a rider who locks their screen or switches apps mid-delivery
 * would stop updating their live location on the admin map / customer
 * tracking screen the instant onPause() fired, exactly the "rider ka
 * live tracking accuracy" gap flagged this session. RiderOrderPollingService
 * now runs the same adaptive-interval location loop itself, independent
 * of any Activity/Fragment lifecycle, so it keeps working whether this
 * screen is open, backgrounded, or the phone is locked. This fragment
 * keeps ONLY the one-shot `sendLocationThenGoOnline()` ping (needed
 * synchronously before the "go online" API call can succeed) — the
 * ongoing periodic pings are the service's job now, not this
 * fragment's, avoiding the two ever running redundantly in parallel
 * while this screen happens to be visible.
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #7 (2026-09-13) —
 * multi-order aware. orders-current.php now returns a list (up to
 * `rider_max_active_orders` concurrent deliveries) instead of a single
 * nullable order, so the old static `currentOrderCard` block is
 * replaced by a `currentOrdersList` RecyclerView bound to
 * `item_current_order.xml` via the new CurrentOrderAdapter. The
 * pickup/deliver/view-detail handlers below are unchanged in shape —
 * they already took a specific `CurrentOrder` — only the adapter's
 * per-row callbacks now supply that order instead of a single
 * `activeOrder` field. A "Browse Available Orders" button (visible
 * while online) opens the new OrdersAvailableListActivity, item #7a's
 * browse-and-pick screen.
 */
class HomeFragment : Fragment() {

    private var _binding: FragmentHomeBinding? = null
    private val binding get() = _binding!!

    private lateinit var tokenManager: TokenManager
    private val api by lazy { ApiClient.create(requireContext()) }
    private val fusedLocationClient by lazy { LocationServices.getFusedLocationProviderClient(requireContext()) }
    private lateinit var currentOrderAdapter: CurrentOrderAdapter

    private val locationPermissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            if (granted) {
                sendLocationThenGoOnline()
            } else {
                _binding?.onlineSwitch?.isChecked = false
                InAppNotifier.show(activity, getString(R.string.dashboard_location_permission_denied), InAppNotifier.Type.INFO)
            }
        }

    private var suppressSwitchListener = false

    private val dashboardPoller = Handler(Looper.getMainLooper())
    private val dashboardPollRunnable = object : Runnable {
        override fun run() {
            pollDashboardState()
            dashboardPoller.postDelayed(this, DASHBOARD_POLL_INTERVAL_MS)
        }
    }
    private val offerCountdown = Handler(Looper.getMainLooper())
    private var offerCountdownRunnable: Runnable? = null
    private var hasActiveOrder = false
    private var currentOffer: Offer? = null
    private var activeOrders: List<CurrentOrder> = emptyList()

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentHomeBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        tokenManager = TokenManager(requireContext())

        renderOnlineState(tokenManager.getIsOnline())

        binding.onlineSwitch.setOnCheckedChangeListener { _, checked ->
            if (suppressSwitchListener) return@setOnCheckedChangeListener
            if (checked) attemptGoOnline() else setOnlineStatus(false)
        }

        binding.btnAcceptOffer.setOnClickListener { currentOffer?.let { acceptOffer(it) } }
        binding.btnRejectOffer.setOnClickListener { currentOffer?.let { rejectOffer(it) } }

        binding.dashboardEarningsCard.setOnClickListener {
            (activity as? RiderMainActivity)?.goToEarningsTab()
        }

        currentOrderAdapter = CurrentOrderAdapter(
            onViewDetail = { order ->
                startActivity(
                    Intent(requireContext(), RiderOrderDetailActivity::class.java)
                        .putExtra(RiderOrderDetailActivity.EXTRA_ORDER_ID, order.id)
                )
            },
            onMarkPickedUp = { order -> showPickupOtpDialog(order) },
            onMarkDelivered = { order ->
                if (order.deliveryOtpRequired) {
                    showDeliveryOtpDialog(order)
                } else {
                    deliverOrder(order, otp = "")
                }
            }
        )
        binding.currentOrdersList.layoutManager = LinearLayoutManager(requireContext())
        binding.currentOrdersList.adapter = currentOrderAdapter

        binding.btnBrowseAvailableOrders.setOnClickListener {
            startActivity(Intent(requireContext(), OrdersAvailableListActivity::class.java))
        }

        refreshFromServer()
        pollDashboardState()
        refreshEarnings()
    }

    override fun onResume() {
        super.onResume()
        dashboardPoller.postDelayed(dashboardPollRunnable, DASHBOARD_POLL_INTERVAL_MS)
    }

    override fun onPause() {
        super.onPause()
        dashboardPoller.removeCallbacks(dashboardPollRunnable)
        offerCountdownRunnable?.let { offerCountdown.removeCallbacks(it) }
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    /** Bootstraps from /rider/me so the switch reflects the server's actual
     *  state (not just what was cached at last login/refresh), and catches
     *  the case where status changed since login (e.g. suspended). */
    private fun refreshFromServer() {
        lifecycleScope.launch {
            try {
                val response = api.getMe()
                if (response.isSuccessful && response.body()?.success == true) {
                    val result = response.body()?.data ?: return@launch
                    if (result.status != "approved") {
                        tokenManager.updateStatus(result.status, result.rider.rejectionReason)
                        (activity as? RiderMainActivity)?.goToStatusScreen()
                        return@launch
                    }
                    tokenManager.setIsOnline(result.rider.isOnline)
                    tokenManager.updateDocumentsStatus(result.rider.documentsStatus)
                    renderOnlineState(result.rider.isOnline)
                    (activity as? RiderMainActivity)?.renderDocumentsEntryPoint()
                    renderCodBlockedBanner(result.rider.codBlocked, result.rider.codLimit)
                    if (result.rider.isOnline) {
                        RiderOrderPollingService.start(requireContext())
                    }
                } else {
                    val parsed = parseApiError(response.errorBody())
                    if (parsed.code == "account_suspended") {
                        tokenManager.clear()
                        (activity as? RiderMainActivity)?.goToLogin()
                    }
                }
            } catch (e: Exception) {
                // Transient network failure — cached state already rendered.
            }
        }
    }

    /** Called on load and again right after a successful delivery — NOT
     *  on every 5s dashboardPoller tick, which would be a DB read for a
     *  figure that's static between deliveries. */
    private fun refreshEarnings() {
        lifecycleScope.launch {
            try {
                val response = api.getEarningsSummary()
                if (response.isSuccessful && response.body()?.success == true) {
                    val result = response.body()?.data ?: return@launch
                    _binding?.dashboardEarningsValue?.text = getString(
                        R.string.dashboard_earnings_amount_format, result.todayTotal
                    )
                }
            } catch (e: Exception) {
                // Transient network failure — leave the rendered state as-is.
            }
        }
    }

    private fun attemptGoOnline() {
        val granted = ContextCompat.checkSelfPermission(requireContext(), Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        if (granted) {
            sendLocationThenGoOnline()
        } else {
            locationPermissionLauncher.launch(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }

    @SuppressLint("MissingPermission")
    private fun sendLocationThenGoOnline() {
        setSwitchLoading(true)
        val cancellationSource = CancellationTokenSource()
        fusedLocationClient.getCurrentLocation(Priority.PRIORITY_BALANCED_POWER_ACCURACY, cancellationSource.token)
            .addOnSuccessListener { location ->
                if (location == null) {
                    setSwitchLoading(false)
                    setSwitchChecked(false)
                    InAppNotifier.show(activity, getString(R.string.dashboard_location_required), InAppNotifier.Type.INFO)
                    return@addOnSuccessListener
                }
                lifecycleScope.launch {
                    try {
                        api.updateLocation(LocationBody(location.latitude, location.longitude))
                    } catch (e: Exception) {
                        // Best-effort — status.php will reject with location_required
                        // below if this genuinely didn't land, and we surface that.
                    }
                    setOnlineStatus(true)
                }
            }
            .addOnFailureListener {
                setSwitchLoading(false)
                setSwitchChecked(false)
                InAppNotifier.show(activity, getString(R.string.dashboard_location_required), InAppNotifier.Type.INFO)
            }
    }

    private fun setOnlineStatus(online: Boolean) {
        setSwitchLoading(true)
        lifecycleScope.launch {
            try {
                val response = api.setOnlineStatus(OnlineStatusBody(online))
                setSwitchLoading(false)
                if (response.isSuccessful && response.body()?.success == true) {
                    val isOnline = response.body()?.data?.isOnline ?: online
                    tokenManager.setIsOnline(isOnline)
                    renderOnlineState(isOnline)
                    setSwitchChecked(isOnline)
                    InAppNotifier.show(
                        activity,
                        getString(if (isOnline) R.string.dashboard_went_online else R.string.dashboard_went_offline),
                        InAppNotifier.Type.SUCCESS
                    )
                    if (isOnline) {
                        pollDashboardState()
                        RiderOrderPollingService.start(requireContext())
                    } else {
                        clearOffer()
                        if (!hasActiveOrder) showNoActiveDelivery()
                        RiderOrderPollingService.stop(requireContext())
                    }
                } else {
                    val parsed = parseApiError(response.errorBody())
                    setSwitchChecked(false)
                    if (parsed.code == "location_required") {
                        InAppNotifier.show(activity, getString(R.string.dashboard_location_required), InAppNotifier.Type.INFO)
                    } else if (parsed.code == "account_suspended") {
                        tokenManager.clear()
                        (activity as? RiderMainActivity)?.goToLogin()
                    } else {
                        InAppNotifier.show(activity, getString(R.string.error_network), InAppNotifier.Type.ERROR)
                    }
                }
            } catch (e: Exception) {
                setSwitchLoading(false)
                setSwitchChecked(false)
                InAppNotifier.show(activity, getString(R.string.error_network), InAppNotifier.Type.ERROR)
            }
        }
    }

    private fun setSwitchChecked(checked: Boolean) {
        val b = _binding ?: return
        suppressSwitchListener = true
        b.onlineSwitch.isChecked = checked
        suppressSwitchListener = false
    }

    private fun renderOnlineState(online: Boolean) {
        setSwitchChecked(online)
        val b = _binding ?: return
        if (online) {
            b.onlineStatusTitle.text = getString(R.string.dashboard_online_title)
            b.onlineStatusSubtitle.text = getString(R.string.dashboard_online_subtitle)
        } else {
            b.onlineStatusTitle.text = getString(R.string.dashboard_offline_title)
            b.onlineStatusSubtitle.text = getString(R.string.dashboard_offline_subtitle)
        }
    }

    /** Deep Plan Phase 4 (2026-09-09) — shows/hides the persistent
     *  cash-hold-limit banner per /rider/me's cod_blocked flag. Purely
     *  a reflection of the server-side block lib/dispatch.php's
     *  find_eligible_riders() already enforces — this never decides
     *  eligibility itself, only reports it. */
    private fun renderCodBlockedBanner(codBlocked: Boolean, codLimit: Double) {
        val b = _binding ?: return
        b.codBlockedBanner.visibility = if (codBlocked) View.VISIBLE else View.GONE
        if (codBlocked) {
            b.codBlockedBannerText.text = getString(R.string.dashboard_cod_blocked_banner, codLimit)
        }
    }

    private fun setSwitchLoading(loading: Boolean) {
        val b = _binding ?: return
        b.onlineSwitch.isEnabled = !loading
        b.onlineSwitchProgress.visibility = if (loading) View.VISIBLE else View.GONE
    }

    /** Checks current-orders first (any active delivery always wins the
     *  card list), then falls back to checking for a new offer only if
     *  there's no active delivery at all. Skips entirely while offline.
     *  item #7: orders-current.php now returns a list (up to
     *  `rider_max_active_orders`), and a rider under that cap can still
     *  be offered a new order even while holding one — see
     *  RiderOrderPollingService's own kdoc for the matching change on
     *  the background-offer side. */
    private fun pollDashboardState() {
        if (!::tokenManager.isInitialized) return
        if (!tokenManager.getIsOnline() && !hasActiveOrder) return
        lifecycleScope.launch {
            try {
                val currentResponse = api.getCurrentOrder()
                val orders = if (currentResponse.isSuccessful) {
                    currentResponse.body()?.data?.orders ?: emptyList()
                } else {
                    emptyList()
                }
                if (orders.isNotEmpty()) {
                    hasActiveOrder = true
                    clearOffer()
                    renderCurrentOrders(orders)
                    return@launch
                }
                hasActiveOrder = false

                if (!tokenManager.getIsOnline()) {
                    showNoActiveDelivery()
                    return@launch
                }
                val offerResponse = api.getAvailableOffer()
                val offer = if (offerResponse.isSuccessful) offerResponse.body()?.data?.offer else null
                if (offer != null) {
                    renderOffer(offer)
                } else {
                    clearOffer()
                    showNoActiveDelivery()
                }
            } catch (e: Exception) {
                // Transient — next poll tries again, leave current UI as-is.
            }
        }
    }

    private fun renderCurrentOrders(orders: List<CurrentOrder>) {
        activeOrders = orders
        val b = _binding ?: return

        b.noActiveDeliveryCard.visibility = View.GONE
        b.offerCard.visibility = View.GONE
        b.currentOrdersList.visibility = View.VISIBLE
        currentOrderAdapter.submit(orders)
    }

    private fun renderOffer(offer: Offer) {
        currentOffer = offer
        val b = _binding ?: return
        b.noActiveDeliveryCard.visibility = View.GONE
        b.currentOrdersList.visibility = View.GONE
        b.offerCard.visibility = View.VISIBLE

        b.offerRestaurant.text = offer.restaurantName
        val distancePart = offer.distanceKm?.let { "${it} km • " } ?: ""
        val paymentPart = if (offer.paymentMethod == "cod") "COD ₹${offer.grandTotal.toInt()}" else "Paid"
        b.offerDetails.text = "$distancePart${offer.itemCount} items • $paymentPart"

        offerCountdownRunnable?.let { offerCountdown.removeCallbacks(it) }
        var remaining = offer.expiresInSeconds
        val runnable = object : Runnable {
            override fun run() {
                if (remaining <= 0 || currentOffer?.assignmentId != offer.assignmentId) {
                    if (currentOffer?.assignmentId == offer.assignmentId) {
                        clearOffer()
                        pollDashboardState()
                    }
                    return
                }
                _binding?.offerTimer?.text = String.format("0:%02d", remaining)
                remaining -= 1
                offerCountdown.postDelayed(this, 1000L)
            }
        }
        offerCountdownRunnable = runnable
        offerCountdown.post(runnable)
    }

    private fun clearOffer() {
        currentOffer = null
        offerCountdownRunnable?.let { offerCountdown.removeCallbacks(it) }
        _binding?.offerCard?.visibility = View.GONE
    }

    private fun showNoActiveDelivery() {
        activeOrders = emptyList()
        val b = _binding ?: return
        b.offerCard.visibility = View.GONE
        b.currentOrdersList.visibility = View.GONE
        b.noActiveDeliveryCard.visibility = View.VISIBLE
    }

    private fun acceptOffer(offer: Offer) {
        val b = _binding ?: return
        b.btnAcceptOffer.isEnabled = false
        b.btnRejectOffer.isEnabled = false
        lifecycleScope.launch {
            try {
                val response = api.acceptOrder(offer.orderId)
                if (response.isSuccessful && response.body()?.success == true) {
                    InAppNotifier.show(activity, getString(R.string.dashboard_offer_accepted), InAppNotifier.Type.SUCCESS)
                    clearOffer()
                    pollDashboardState()
                } else {
                    InAppNotifier.show(activity, getString(R.string.dashboard_offer_expired), InAppNotifier.Type.INFO)
                    clearOffer()
                    pollDashboardState()
                }
            } catch (e: Exception) {
                InAppNotifier.show(activity, getString(R.string.error_network), InAppNotifier.Type.ERROR)
            } finally {
                _binding?.btnAcceptOffer?.isEnabled = true
                _binding?.btnRejectOffer?.isEnabled = true
            }
        }
    }

    private fun rejectOffer(offer: Offer) {
        val b = _binding ?: return
        b.btnAcceptOffer.isEnabled = false
        b.btnRejectOffer.isEnabled = false
        lifecycleScope.launch {
            try {
                api.rejectOrder(offer.orderId, RejectOrderBody())
            } catch (e: Exception) {
                // Best-effort — clearing locally either way is correct.
            }
            clearOffer()
            pollDashboardState()
            _binding?.btnAcceptOffer?.isEnabled = true
            _binding?.btnRejectOffer?.isEnabled = true
        }
    }

    /** Calls orders-pickup.php with the entered OTP. Migration 83
     *  (2026-09-11): pickup now requires the restaurant-given code, same
     *  invalid_otp/otp_max_attempts_exceeded/invalid_state contract as
     *  deliverOrder() below — mirrors RiderDashboardActivity's copy
     *  one-for-one (see that class's kdoc for the onInvalidOtp/onDone
     *  split).
     *
     *  2026-09-15 (Deep Plan §27, item #15) — new onBlockedOffline
     *  parameter, separate from onInvalidOtp/onDone: an offline block is
     *  neither a wrong OTP (onInvalidOtp would mislabel the dialog's
     *  inline text as "OTP incorrect") nor a completed attempt
     *  (onDone dismisses the dialog at both call sites below — the
     *  rider should stay on this same dialog, same OTP still entered,
     *  and just tap Confirm again once back online). The critical rule
     *  from Deep Plan §27 still holds: this never fakes a success
     *  locally — it only skips firing a network call already known to
     *  have nothing to reach, and lets the rider retry the real
     *  server-verified confirm once connectivity returns. */
    private fun markPickedUp(
        order: CurrentOrder,
        otp: String,
        onInvalidOtp: ((attemptsRemaining: Int?) -> Unit)? = null,
        onDone: (() -> Unit)? = null,
        onBlockedOffline: (() -> Unit)? = null
    ) {
        if (!NetworkMonitor.isOnline(requireContext())) {
            InAppNotifier.show(activity, getString(R.string.error_offline_action_blocked), InAppNotifier.Type.WARNING)
            onBlockedOffline?.invoke()
            return
        }
        lifecycleScope.launch {
            try {
                val response = api.pickupOrder(order.id, PickupOrderBody(otp))
                if (response.isSuccessful && response.body()?.success == true) {
                    InAppNotifier.show(activity, getString(R.string.pickup_confirmed), InAppNotifier.Type.SUCCESS)
                    onDone?.invoke()
                    pollDashboardState()
                } else {
                    val parsed = parseApiError(response.errorBody())
                    when (parsed.code) {
                        "invalid_otp" -> {
                            // Keep the dialog open — onInvalidOtp shows the
                            // inline error and re-enables the Confirm button.
                            onInvalidOtp?.invoke(parsed.attemptsRemaining)
                            // Do NOT call onDone — dialog must stay visible.
                        }
                        "otp_max_attempts_exceeded" -> {
                            // Order stays rider_assigned server-side, same
                            // "never change status on a bad OTP" rule as
                            // delivery. No re-poll needed — card is correct.
                            InAppNotifier.show(activity, getString(R.string.error_pickup_otp_locked), InAppNotifier.Type.ERROR)
                            onDone?.invoke()
                        }
                        "invalid_state" -> {
                            // Order moved on via another path — silent re-poll
                            // to resync the card.
                            onDone?.invoke()
                            pollDashboardState()
                        }
                        else -> {
                            InAppNotifier.show(activity, getString(R.string.error_network), InAppNotifier.Type.ERROR)
                            onDone?.invoke()
                            pollDashboardState()
                        }
                    }
                }
            } catch (e: Exception) {
                InAppNotifier.show(activity, getString(R.string.error_network), InAppNotifier.Type.ERROR)
                onDone?.invoke()
                pollDashboardState()
            }
        }
    }

    /** Inflates dialog_pickup_otp.xml, shows the OTP entry dialog, and
     *  calls markPickedUp() on Confirm. Same three-outcome shape as
     *  showDeliveryOtpDialog() below — restyled in the same 2026-09-11
     *  UI polish pass as RiderDashboardActivity's copy (icon badge,
     *  centered title/subtitle, custom full-width buttons instead of
     *  AlertDialog's default title bar / OS text buttons). */
    private fun showPickupOtpDialog(order: CurrentOrder) {
        val dialogBinding = DialogPickupOtpBinding.inflate(layoutInflater)

        val dialog = com.google.android.material.dialog.MaterialAlertDialogBuilder(requireContext())
            .setView(dialogBinding.root)
            .setCancelable(true)
            .create()

        dialogBinding.btnPickupOtpCancel.setOnClickListener { dialog.dismiss() }

        val pickupResendButton = dialogBinding.btnPickupOtpResend
        pickupResendButton.setOnClickListener {
            pickupResendButton.isEnabled = false
            resendPickupOtp(order.id) {
                pickupResendButton.isEnabled = true
            }
        }

        val confirmButton = dialogBinding.btnPickupOtpConfirm
        confirmButton.setOnClickListener {
            val otp = dialogBinding.inputPickupOtp.text?.toString()?.trim() ?: ""
            if (otp.isEmpty()) {
                dialogBinding.pickupOtpError.text = getString(R.string.error_pickup_otp_empty)
                dialogBinding.pickupOtpError.visibility = View.VISIBLE
                return@setOnClickListener
            }

            confirmButton.isEnabled = false
            dialogBinding.pickupOtpError.visibility = View.GONE

            markPickedUp(
                order = order,
                otp = otp,
                onInvalidOtp = { attemptsRemaining ->
                    confirmButton.isEnabled = true
                    val msg = if (attemptsRemaining != null) {
                        getString(R.string.error_pickup_otp_invalid_format, attemptsRemaining)
                    } else {
                        getString(R.string.error_pickup_otp_invalid)
                    }
                    dialogBinding.pickupOtpError.text = msg
                    dialogBinding.pickupOtpError.visibility = View.VISIBLE
                },
                onDone = {
                    dialog.dismiss()
                },
                onBlockedOffline = {
                    // Dialog stays open, same OTP still entered — just
                    // let the rider tap Confirm again once back online.
                    confirmButton.isEnabled = true
                }
            )
        }

        dialog.show()
    }

    /** 2026-09-15 (Deep Plan §27, item #15) — same onBlockedOffline
     *  addition as markPickedUp() above, same reasoning. This function
     *  has two callers: showDeliveryOtpDialog() (OTP required — the
     *  dialog stays open on a block, same as pickup) and HomeFragment's
     *  onMarkDelivered handler for no-OTP orders (no dialog exists at
     *  all in that path — onBlockedOffline is null there, so only the
     *  toast fires, which is the only UI that path has to begin with). */
    private fun deliverOrder(
        order: CurrentOrder,
        otp: String,
        onInvalidOtp: ((attemptsRemaining: Int?) -> Unit)? = null,
        onDone: (() -> Unit)? = null,
        onBlockedOffline: (() -> Unit)? = null
    ) {
        if (!NetworkMonitor.isOnline(requireContext())) {
            InAppNotifier.show(activity, getString(R.string.error_offline_action_blocked), InAppNotifier.Type.WARNING)
            onBlockedOffline?.invoke()
            return
        }
        lifecycleScope.launch {
            try {
                val response = api.deliverOrder(order.id, DeliverOrderBody(otp))
                if (response.isSuccessful && response.body()?.success == true) {
                    InAppNotifier.show(activity, getString(R.string.delivery_confirmed), InAppNotifier.Type.SUCCESS)
                    // Deep Plan §27 (item #15) — this order is genuinely
                    // done now (server-confirmed, not just a guess from
                    // a failed detail load), so its cached detail has no
                    // further use. DeliveryCache only ever holds one
                    // order at a time (see its own kdoc), so clearing
                    // unconditionally here is correct rather than
                    // needing an order-id check.
                    DeliveryCache.clear(requireContext())
                    onDone?.invoke()
                    pollDashboardState()
                    refreshEarnings()
                } else {
                    val parsed = parseApiError(response.errorBody())
                    when (parsed.code) {
                        "invalid_otp" -> {
                            onInvalidOtp?.invoke(parsed.attemptsRemaining)
                        }
                        "otp_max_attempts_exceeded" -> {
                            InAppNotifier.show(activity, getString(R.string.error_delivery_otp_locked), InAppNotifier.Type.ERROR)
                            onDone?.invoke()
                        }
                        "invalid_state" -> {
                            onDone?.invoke()
                            pollDashboardState()
                        }
                        else -> {
                            InAppNotifier.show(activity, getString(R.string.error_network), InAppNotifier.Type.ERROR)
                            onDone?.invoke()
                            pollDashboardState()
                        }
                    }
                }
            } catch (e: Exception) {
                InAppNotifier.show(activity, getString(R.string.error_network), InAppNotifier.Type.ERROR)
                onDone?.invoke()
                pollDashboardState()
            }
        }
    }

    /** Shows a simple two-option chooser (Email / App notification) and
     *  invokes [onChosen] with "email" or "notification" once the rider
     *  picks one. Nothing fires if the rider dismisses without picking. */
    private fun showResendChannelChooser(onChosen: (channel: String) -> Unit) {
        val options = arrayOf(
            getString(R.string.resend_otp_channel_email),
            getString(R.string.resend_otp_channel_notification)
        )
        com.google.android.material.dialog.MaterialAlertDialogBuilder(requireContext())
            .setTitle(R.string.resend_otp_channel_title)
            .setItems(options) { _, which ->
                onChosen(if (which == 0) "email" else "notification")
            }
            .show()
    }

    /** Rider-triggered resend (backend/api/v1/rider/delivery-otp-resend.php)
     *  — re-sends the existing delivery_otp to the CUSTOMER via the
     *  rider-chosen channel (email or in-app notification); the rider is
     *  never shown the code itself by this call or any other. Shares the
     *  customer-side resend's 30s cooldown, surfaced here via
     *  resend_cooldown's retry_after_seconds. */
    private fun resendDeliveryOtp(orderId: Int, onFinished: () -> Unit) {
        showResendChannelChooser { channel ->
            if (!NetworkMonitor.isOnline(requireContext())) {
                InAppNotifier.show(activity, getString(R.string.error_offline_action_blocked), InAppNotifier.Type.WARNING)
                onFinished()
                return@showResendChannelChooser
            }
            lifecycleScope.launch {
                try {
                    val response = api.resendDeliveryOtp(orderId, ResendOtpBody(channel))
                    if (response.isSuccessful && response.body()?.success == true) {
                        InAppNotifier.show(activity, getString(R.string.msg_delivery_otp_resent), InAppNotifier.Type.SUCCESS)
                    } else {
                        val parsed = parseApiError(response.errorBody())
                        if (parsed.code == "resend_cooldown" && parsed.retryAfterSeconds != null) {
                            InAppNotifier.show(
                                activity,
                                getString(R.string.error_delivery_otp_resend_cooldown, parsed.retryAfterSeconds),
                                InAppNotifier.Type.WARNING
                            )
                        } else {
                            InAppNotifier.show(activity, getString(R.string.error_delivery_otp_resend_failed), InAppNotifier.Type.ERROR)
                        }
                    }
                } catch (e: Exception) {
                    InAppNotifier.show(activity, getString(R.string.error_delivery_otp_resend_failed), InAppNotifier.Type.ERROR)
                } finally {
                    onFinished()
                }
            }
        }
    }

    /** Rider-triggered resend (backend/api/v1/rider/pickup-otp-resend.php)
     *  — re-sends the existing pickup_otp to the RESTAURANT via the
     *  rider-chosen channel (email or in-app notification); the rider is
     *  never shown the code itself by this call or any other. Shares the
     *  restaurant-side resend's 30s cooldown. */
    private fun resendPickupOtp(orderId: Int, onFinished: () -> Unit) {
        showResendChannelChooser { channel ->
            if (!NetworkMonitor.isOnline(requireContext())) {
                InAppNotifier.show(activity, getString(R.string.error_offline_action_blocked), InAppNotifier.Type.WARNING)
                onFinished()
                return@showResendChannelChooser
            }
            lifecycleScope.launch {
                try {
                    val response = api.resendPickupOtp(orderId, ResendOtpBody(channel))
                    if (response.isSuccessful && response.body()?.success == true) {
                        InAppNotifier.show(activity, getString(R.string.msg_pickup_otp_resent), InAppNotifier.Type.SUCCESS)
                    } else {
                        val parsed = parseApiError(response.errorBody())
                        if (parsed.code == "resend_cooldown" && parsed.retryAfterSeconds != null) {
                            InAppNotifier.show(
                                activity,
                                getString(R.string.error_pickup_otp_resend_cooldown, parsed.retryAfterSeconds),
                                InAppNotifier.Type.WARNING
                            )
                        } else {
                            InAppNotifier.show(activity, getString(R.string.error_pickup_otp_resend_failed), InAppNotifier.Type.ERROR)
                        }
                    }
                } catch (e: Exception) {
                    InAppNotifier.show(activity, getString(R.string.error_pickup_otp_resend_failed), InAppNotifier.Type.ERROR)
                } finally {
                    onFinished()
                }
            }
        }
    }

    /** Inflates dialog_delivery_otp.xml, shows the OTP entry dialog, and
     *  calls deliverOrder() on Confirm. 2026-09-11 restyle: matches
     *  RiderDashboardActivity's copy — dialog_delivery_otp.xml now has
     *  its own real MaterialButtons (btnDeliveryOtpCancel/
     *  btnDeliveryOtpConfirm) built in, so this no longer relies on
     *  AlertDialog's default title bar / BUTTON_POSITIVE plumbing. */
    private fun showDeliveryOtpDialog(order: CurrentOrder) {
        val dialogBinding = DialogDeliveryOtpBinding.inflate(layoutInflater)

        val dialog = com.google.android.material.dialog.MaterialAlertDialogBuilder(requireContext())
            .setView(dialogBinding.root)
            .setCancelable(true)
            .create()

        dialogBinding.btnDeliveryOtpCancel.setOnClickListener { dialog.dismiss() }

        val resendButton = dialogBinding.btnDeliveryOtpResend
        resendButton.setOnClickListener {
            resendButton.isEnabled = false
            resendDeliveryOtp(order.id) {
                resendButton.isEnabled = true
            }
        }

        val confirmButton = dialogBinding.btnDeliveryOtpConfirm
        confirmButton.setOnClickListener {
            val otp = dialogBinding.inputDeliveryOtp.text?.toString()?.trim() ?: ""
            if (otp.isEmpty()) {
                dialogBinding.deliveryOtpError.text = getString(R.string.error_delivery_otp_empty)
                dialogBinding.deliveryOtpError.visibility = View.VISIBLE
                return@setOnClickListener
            }

            confirmButton.isEnabled = false
            dialogBinding.deliveryOtpError.visibility = View.GONE

            deliverOrder(
                order = order,
                otp = otp,
                onInvalidOtp = { attemptsRemaining ->
                    confirmButton.isEnabled = true
                    val msg = if (attemptsRemaining != null) {
                        getString(R.string.error_delivery_otp_invalid_format, attemptsRemaining)
                    } else {
                        getString(R.string.error_delivery_otp_invalid)
                    }
                    dialogBinding.deliveryOtpError.text = msg
                    dialogBinding.deliveryOtpError.visibility = View.VISIBLE
                },
                onDone = {
                    dialog.dismiss()
                },
                onBlockedOffline = {
                    confirmButton.isEnabled = true
                }
            )
        }

        dialog.show()
    }

    companion object {
        private const val DASHBOARD_POLL_INTERVAL_MS = 5_000L
    }
}
