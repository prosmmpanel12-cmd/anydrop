package com.anydrop.food.ui.orderstatus

import android.animation.ValueAnimator
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import com.anydrop.food.databinding.ActivityTrackOrderBinding
import com.anydrop.food.network.ApiClient
import com.anydrop.food.network.OrderTrackResult
import com.anydrop.food.util.PolylineDecoder
import com.anydrop.food.util.RouteGeometry
import com.google.android.gms.maps.CameraUpdateFactory
import com.google.android.gms.maps.GoogleMap
import com.google.android.gms.maps.OnMapReadyCallback
import com.google.android.gms.maps.model.BitmapDescriptorFactory
import com.google.android.gms.maps.model.LatLng
import com.google.android.gms.maps.model.LatLngBounds
import com.google.android.gms.maps.model.Marker
import com.google.android.gms.maps.model.MarkerOptions
import com.google.android.gms.maps.model.Polyline
import com.google.android.gms.maps.model.PolylineOptions
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * 2026-09-21 (app-owner ask) — dedicated full-screen live tracking map,
 * split out of OrderStatusActivity's old inline "Track Live" card. That
 * screen now just has an entry-point card that starts this Activity with
 * [EXTRA_ORDER_ID]; this Activity is fully self-contained — its own 5s
 * status poll, its own route-recalc loop — so it works whether it was
 * opened from OrderStatusActivity, a notification tap, or (in principle)
 * a deep link later.
 *
 * Every map/marker/route-animation piece here (animated rider marker,
 * progress-trim route line, deviation-triggered recalc, admin-configurable
 * deviation/recalc numbers) is a straight move of what OrderStatusActivity
 * used to do inline — see that class's git history / this session's
 * handover doc for the original design rationale (plan docs 91, 127 §5,
 * deep-plan §14-15). Behavior is unchanged; only *where* it lives moved.
 *
 * Unlike the old inline card, this screen has no "hasn't tapped in yet"
 * gate — opening it at all is the user's request to see the map, so the
 * map loads immediately. If live data isn't available (no rider position
 * yet, or a terminal status), [noLiveDataText] explains why instead of
 * showing an empty map.
 */
class TrackOrderActivity : AppCompatActivity(), OnMapReadyCallback {

    companion object {
        const val EXTRA_ORDER_ID = "extra_order_id"
        const val EXTRA_ORDER_CODE = "extra_order_code"
        private const val POLL_INTERVAL_MS = 5000L
        private const val ROUTE_CHECK_INTERVAL_MS = 5_000L
        private const val DEVIATION_THRESHOLD_M_DEFAULT = 70.0
        private const val DEVIATION_SUSTAIN_MS_DEFAULT = 60_000L
        private const val MAX_RECALC_INTERVAL_MS_DEFAULT = 90_000L

        private val TERMINAL_STATUSES = setOf("delivered", "cancelled", "rejected", "refunded", "failed", "expired")
        private val MAP_ACTIVE_STATUSES = setOf("rider_assigned", "picked_up", "out_for_delivery")
    }

    private lateinit var binding: ActivityTrackOrderBinding
    private val api by lazy { ApiClient.create(this) }
    private var orderId: Int = 0
    private var polling = true

    private var googleMap: GoogleMap? = null
    private var mapReady = false
    private var restaurantMarker: Marker? = null
    private var deliveryMarker: Marker? = null
    private var riderMarker: Marker? = null
    private var riderMarkerAnimator: ValueAnimator? = null
    private var routePolyline: Polyline? = null
    private var routePoints: List<LatLng>? = null
    private var restaurantLatLng: LatLng? = null
    private var deliveryLatLng: LatLng? = null
    private var mapEverShown = false

    private var deviationThresholdM: Double = DEVIATION_THRESHOLD_M_DEFAULT
    private var deviationSustainMs: Long = DEVIATION_SUSTAIN_MS_DEFAULT
    private var maxRecalcIntervalMs: Long = MAX_RECALC_INTERVAL_MS_DEFAULT
    private var deviatedSinceElapsedMs: Long? = null
    private var lastRouteFetchElapsedMs: Long = 0L
    private var lastTrack: OrderTrackResult? = null
    private var riderMobile: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityTrackOrderBinding.inflate(layoutInflater)
        setContentView(binding.root)

        orderId = intent.getIntExtra(EXTRA_ORDER_ID, 0)
        if (orderId == 0) {
            finish()
            return
        }
        binding.orderCodeText.text = intent.getStringExtra(EXTRA_ORDER_CODE)?.let { "Order $it" } ?: "Order tracking"

        binding.btnBack.setOnClickListener { finish() }
        binding.btnCallRider.setOnClickListener {
            riderMobile?.let { number ->
                startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$number")))
            }
        }

        binding.trackingMapView.onCreate(savedInstanceState)
        binding.trackingMapView.getMapAsync(this)

        startPolling()
        startRouteRecalcLoop()
    }

    override fun onResume() {
        super.onResume()
        binding.trackingMapView.onResume()
    }

    override fun onPause() {
        super.onPause()
        binding.trackingMapView.onPause()
    }

    override fun onStart() {
        super.onStart()
        binding.trackingMapView.onStart()
    }

    override fun onStop() {
        super.onStop()
        binding.trackingMapView.onStop()
    }

    override fun onLowMemory() {
        super.onLowMemory()
        binding.trackingMapView.onLowMemory()
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        binding.trackingMapView.onSaveInstanceState(outState)
    }

    override fun onDestroy() {
        super.onDestroy()
        polling = false
        riderMarkerAnimator?.cancel()
        binding.trackingMapView.onDestroy()
    }

    override fun onMapReady(map: GoogleMap) {
        googleMap = map
        mapReady = true
        map.uiSettings.isZoomControlsEnabled = false
        map.uiSettings.isMyLocationButtonEnabled = false
        lastTrack?.let { updateMap(it) }
    }

    private fun startPolling() {
        lifecycleScope.launch {
            while (polling) {
                try {
                    val track = api.trackOrder(orderId).body()?.data
                    if (track != null) render(track)
                } catch (e: Exception) {
                    // Silent — next poll cycle retries; same convention as
                    // OrderStatusActivity's own poll loop.
                }
                if (!polling) break
                delay(POLL_INTERVAL_MS)
            }
        }
    }

    private fun render(track: OrderTrackResult) {
        lastTrack = track
        updateMap(track)

        binding.statusText.text = statusLabel(track.status)

        if (track.etaMinutes != null) {
            binding.etaText.visibility = View.VISIBLE
            binding.etaText.text = "ETA ~${track.etaMinutes} min"
        } else {
            binding.etaText.visibility = View.GONE
        }

        if (track.rider != null) {
            binding.riderRow.visibility = View.VISIBLE
            binding.riderNameText.text = track.rider.name ?: "Rider assigned"
            binding.riderMobileText.text = track.rider.mobile ?: ""
            riderMobile = track.rider.mobile
        } else {
            binding.riderRow.visibility = View.GONE
            riderMobile = null
        }

        binding.noLiveDataText.visibility = if (isMapDataAvailable(track)) View.GONE else View.VISIBLE

        if (track.status in TERMINAL_STATUSES) {
            polling = false
        }
    }

    private fun statusLabel(status: String): String = when (status) {
        "pending" -> "Order placed"
        "accepted" -> "Order accepted"
        "preparing" -> "Preparing your order"
        "ready" -> "Order ready"
        "rider_assigned" -> "Rider assigned"
        "picked_up" -> "Order picked up"
        "out_for_delivery" -> "Out for delivery"
        "delivered" -> "Delivered"
        "cancelled" -> "Cancelled"
        "rejected" -> "Rejected"
        else -> status
    }

    // ---- Live tracking map — extracted from OrderStatusActivity as-is ----

    private fun isMapDataAvailable(track: OrderTrackResult): Boolean {
        return track.status in MAP_ACTIVE_STATUSES && track.rider?.lat != null && track.rider.lng != null
    }

    private fun updateMap(track: OrderTrackResult) {
        if (!isMapDataAvailable(track)) return

        val map = googleMap
        if (!mapReady || map == null) return

        if (restaurantMarker == null && track.restaurant?.lat != null && track.restaurant.lng != null) {
            val pos = LatLng(track.restaurant.lat, track.restaurant.lng)
            restaurantLatLng = pos
            restaurantMarker = map.addMarker(
                MarkerOptions().position(pos).title(track.restaurant.name ?: "Restaurant")
                    .icon(BitmapDescriptorFactory.defaultMarker(BitmapDescriptorFactory.HUE_ORANGE))
            )
        }
        if (deliveryMarker == null && track.delivery?.lat != null && track.delivery.lng != null) {
            val pos = LatLng(track.delivery.lat, track.delivery.lng)
            deliveryLatLng = pos
            deliveryMarker = map.addMarker(
                MarkerOptions().position(pos).title("Delivery address")
                    .icon(BitmapDescriptorFactory.defaultMarker(BitmapDescriptorFactory.HUE_AZURE))
            )
        }

        val newPos = LatLng(track.rider!!.lat!!, track.rider.lng!!)
        val existing = riderMarker
        if (existing == null) {
            riderMarker = map.addMarker(
                MarkerOptions().position(newPos).title(track.rider.name ?: "Your rider")
                    .icon(BitmapDescriptorFactory.defaultMarker(BitmapDescriptorFactory.HUE_GREEN))
            )
            trimPolylineTo(newPos)
        } else {
            animateRiderMarker(existing, existing.position, newPos)
        }

        checkRouteDeviation(newPos)

        if (!mapEverShown) {
            mapEverShown = true
            refitCameraBounds()
        }
    }

    private fun animateRiderMarker(marker: Marker, from: LatLng, to: LatLng) {
        riderMarkerAnimator?.cancel()
        riderMarkerAnimator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = POLL_INTERVAL_MS
            addUpdateListener { anim ->
                val t = anim.animatedValue as Float
                val lat = from.latitude + (to.latitude - from.latitude) * t
                val lng = from.longitude + (to.longitude - from.longitude) * t
                val pos = LatLng(lat, lng)
                marker.position = pos
                trimPolylineTo(pos)
            }
            start()
        }
    }

    private fun trimPolylineTo(pos: LatLng) {
        val points = routePoints ?: return
        val polyline = routePolyline ?: return
        val nearest = RouteGeometry.nearestPointOnPath(points, pos) ?: return
        if (nearest.distanceMeters > deviationThresholdM) return
        polyline.points = RouteGeometry.trimToNearest(points, nearest)
    }

    private fun checkRouteDeviation(riderPos: LatLng) {
        val points = routePoints ?: return
        val nearest = RouteGeometry.nearestPointOnPath(points, riderPos) ?: return

        if (nearest.distanceMeters <= deviationThresholdM) {
            deviatedSinceElapsedMs = null
            return
        }

        val now = SystemClock.elapsedRealtime()
        val since = deviatedSinceElapsedMs
        if (since == null) {
            deviatedSinceElapsedMs = now
        } else if (now - since >= deviationSustainMs) {
            deviatedSinceElapsedMs = null
            lifecycleScope.launch { fetchAndDrawRoute() }
        }
    }

    private fun refitCameraBounds() {
        val map = googleMap ?: return
        val points = listOfNotNull(restaurantLatLng, deliveryLatLng, riderMarker?.position)
        if (points.isEmpty()) return
        if (points.size == 1) {
            map.moveCamera(CameraUpdateFactory.newLatLngZoom(points[0], 15f))
            return
        }
        val boundsBuilder = LatLngBounds.Builder()
        points.forEach { boundsBuilder.include(it) }
        try {
            map.moveCamera(CameraUpdateFactory.newLatLngBounds(boundsBuilder.build(), 120))
        } catch (e: Exception) {
            // newLatLngBounds can throw if the map hasn't laid out yet — harmless, next refit retries.
        }
    }

    private fun startRouteRecalcLoop() {
        lifecycleScope.launch {
            while (polling) {
                val track = lastTrack
                if (track != null && isMapDataAvailable(track) && mapReady) {
                    val elapsedSinceLastFetch = SystemClock.elapsedRealtime() - lastRouteFetchElapsedMs
                    if (elapsedSinceLastFetch >= maxRecalcIntervalMs) {
                        fetchAndDrawRoute()
                    }
                }
                delay(ROUTE_CHECK_INTERVAL_MS)
            }
        }
    }

    private suspend fun fetchAndDrawRoute() {
        val map = googleMap ?: return
        lastRouteFetchElapsedMs = SystemClock.elapsedRealtime()
        try {
            val result = api.getOrderRoute(orderId).body()?.data ?: return
            deviationThresholdM = result.deviationThresholdM
            deviationSustainMs = result.deviationSustainSeconds * 1000L
            maxRecalcIntervalMs = result.maxRecalcIntervalSeconds * 1000L
            deviatedSinceElapsedMs = null

            routePolyline?.remove()
            routePolyline = null
            routePoints = null
            if (!result.polyline.isNullOrBlank()) {
                val points = PolylineDecoder.decode(result.polyline)
                if (points.size >= 2) {
                    routePoints = points
                    routePolyline = map.addPolyline(
                        PolylineOptions().addAll(points).width(10f).color(getColorCompat(com.anydrop.food.R.color.anydrop_primary))
                    )
                }
            }
            refitCameraBounds()
        } catch (e: Exception) {
            // Network hiccup — previously-drawn route (if any) stays on screen untouched.
        }
    }

    private fun getColorCompat(colorRes: Int): Int =
        androidx.core.content.ContextCompat.getColor(this, colorRes)
}
