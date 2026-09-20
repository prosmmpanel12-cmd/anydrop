package com.anydrop.rider.util

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.flow.distinctUntilChanged

/**
 * Anydrop Rider — Network state monitor (Deep Plan §27, item #15:
 * "Rider app offline/network handling" — PENDING_FEATURES_PRIORITY_
 * 2026-09-12.md). No equivalent exists anywhere in this codebase today
 * (checked: no ConnectivityManager/NetworkCapabilities reference in
 * any of the 4 apps) — this is new plumbing, not ported from an
 * existing working screen, same situation doc 148 flagged for
 * RiderOrderDetailActivity's Navigate/Call intents.
 *
 * Deliberately a plain utility object, not a Service or ViewModel —
 * every caller so far (RiderMainActivity's banner,
 * RiderOrderPollingService's location queue) already has its own
 * lifecycle/coroutine scope to collect a Flow from, so there's nothing
 * this needs to own itself. `isOnline()` is a synchronous one-shot
 * check (used before an OTP-confirm network call, to decide instantly
 * whether to even attempt it — see HomeFragment's markPickedUp/
 * deliverOrder); `observe()` is the live Flow (used by the banner,
 * which needs to know the moment connectivity changes, not just at
 * one point in time).
 *
 * "Online" here means the OS reports an active network with internet
 * capability (NET_CAPABILITY_INTERNET + NET_CAPABILITY_VALIDATED) —
 * this is still just what the OS believes, not a guarantee this app's
 * own backend is actually reachable (a captive portal, VPN
 * misconfiguration, or the backend itself being down would all still
 * read as "online" here). Every network call in this app still has
 * its own try/catch for the actual request failing regardless of what
 * this class reports — this is purely for the UI signal Deep Plan §27
 * asks for ("show network banner"), not a replacement for handling a
 * request that fails despite the device being connected.
 */
object NetworkMonitor {

    fun isOnline(context: Context): Boolean {
        val cm = context.applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return true // can't determine — don't block the rider on a missing system service
        val network = cm.activeNetwork ?: return false
        val capabilities = cm.getNetworkCapabilities(network) ?: return false
        return capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
    }

    /**
     * Emits the current state immediately on collection, then again on
     * every change. `distinctUntilChanged()` so a banner collecting
     * this doesn't re-animate on capability changes that don't
     * actually flip the online/offline verdict (e.g. Wi-Fi signal
     * strength updates while already validated-online).
     */
    fun observe(context: Context): Flow<Boolean> = callbackFlow {
        val cm = context.applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        if (cm == null) {
            trySend(true)
            awaitClose { }
            return@callbackFlow
        }

        trySend(isOnline(context))

        val request = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .build()

        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                trySend(isOnline(context))
            }

            override fun onLost(network: Network) {
                trySend(isOnline(context))
            }

            override fun onCapabilitiesChanged(network: Network, networkCapabilities: NetworkCapabilities) {
                trySend(isOnline(context))
            }
        }

        cm.registerNetworkCallback(request, callback)

        awaitClose { cm.unregisterNetworkCallback(callback) }
    }.distinctUntilChanged()
}
