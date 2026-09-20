package com.anydrop.rider.data

import android.content.Context

/** Thin wrapper around SharedPreferences for the rider auth token + basic profile.
 * Mirrors the Restaurant/Customer apps' TokenManager pattern. */
class TokenManager(context: Context) {

    private val prefs = context.getSharedPreferences("anydrop_rider_prefs", Context.MODE_PRIVATE)

    fun saveSession(token: String, riderId: Int, name: String?, status: String, rejectionReason: String? = null) {
        prefs.edit()
            .putString(KEY_TOKEN, token)
            .putInt(KEY_RIDER_ID, riderId)
            .putString(KEY_NAME, name)
            .putString(KEY_STATUS, status)
            .putString(KEY_REJECTION_REASON, rejectionReason)
            .apply()
    }

    fun getToken(): String? = prefs.getString(KEY_TOKEN, null)

    fun getRiderId(): Int = prefs.getInt(KEY_RIDER_ID, -1)

    fun getRiderName(): String? = prefs.getString(KEY_NAME, null)

    /** "pending" | "approved" | "rejected" | "suspended" — updated every
     * time ApplicationStatusActivity re-checks (see that screen's kdoc). */
    fun getStatus(): String? = prefs.getString(KEY_STATUS, null)

    fun getRejectionReason(): String? = prefs.getString(KEY_REJECTION_REASON, null)

    /** Updates status + rejection_reason in-place (called by ApplicationStatusActivity
     *  after a successful /rider/me refresh — no full re-login needed). */
    fun updateStatus(status: String, rejectionReason: String? = null) {
        prefs.edit()
            .putString(KEY_STATUS, status)
            .putString(KEY_REJECTION_REASON, rejectionReason)
            .apply()
    }

    /** Phase 3 (doc 83) — cached purely so RiderDashboardActivity has an
     *  immediate switch state to render before /rider/me's response comes
     *  back, not treated as a source of truth (the switch re-syncs from
     *  the network response the same way status/rejectionReason do). */
    fun getIsOnline(): Boolean = prefs.getBoolean(KEY_IS_ONLINE, false)

    fun setIsOnline(online: Boolean) {
        prefs.edit().putBoolean(KEY_IS_ONLINE, online).apply()
    }

    /** Deep-plan §22, migration 75 — cached purely so ApplicationStatusActivity
     *  can label its "Manage Documents" button on cold start without an
     *  extra network round trip, same "cached, not source of truth" stance
     *  getIsOnline()/setIsOnline() already take above. Refreshed whenever
     *  getMe() or getRiderDocuments() succeeds (see those call sites).
     *  Defaults to "not_submitted" — matches migration 75's own column
     *  default for a rider who has never fetched this yet. */
    fun getDocumentsStatus(): String = prefs.getString(KEY_DOCUMENTS_STATUS, null) ?: "not_submitted"

    fun updateDocumentsStatus(status: String) {
        prefs.edit().putString(KEY_DOCUMENTS_STATUS, status).apply()
    }

    fun isLoggedIn(): Boolean = !getToken().isNullOrEmpty()

    // PENDING_FEATURES_PRIORITY_2026-09-12.md item #6 — local dedup for
    // the in-app broadcast popup. See the Customer app's TokenManager
    // for the full rationale (local-only, not a server-side
    // broadcast_seen table).
    fun getLastSeenBroadcastId(): Int = prefs.getInt(KEY_LAST_SEEN_BROADCAST_ID, -1)

    fun setLastSeenBroadcastId(id: Int) {
        prefs.edit().putInt(KEY_LAST_SEEN_BROADCAST_ID, id).apply()
    }

    fun clear() {
        prefs.edit().clear().apply()
    }

    companion object {
        private const val KEY_TOKEN = "token"
        private const val KEY_RIDER_ID = "rider_id"
        private const val KEY_NAME = "name"
        private const val KEY_STATUS = "status"
        private const val KEY_REJECTION_REASON = "rejection_reason"
        private const val KEY_IS_ONLINE = "is_online"
        private const val KEY_DOCUMENTS_STATUS = "documents_status"
        private const val KEY_LAST_SEEN_BROADCAST_ID = "last_seen_broadcast_id"
    }
}
