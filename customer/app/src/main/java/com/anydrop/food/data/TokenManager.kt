package com.anydrop.food.data

import android.content.Context

/** Thin wrapper around SharedPreferences for the customer auth token + basic profile. */
class TokenManager(context: Context) {

    private val prefs = context.getSharedPreferences("anydrop_customer_prefs", Context.MODE_PRIVATE)

    fun saveSession(token: String, customerId: Int, email: String?) {
        prefs.edit()
            .putString(KEY_TOKEN, token)
            .putInt(KEY_CUSTOMER_ID, customerId)
            .putString(KEY_EMAIL, email)
            .apply()
    }

    fun getToken(): String? = prefs.getString(KEY_TOKEN, null)

    fun getEmail(): String? = prefs.getString(KEY_EMAIL, null)

    fun isLoggedIn(): Boolean = !getToken().isNullOrEmpty()

    data class PendingOtp(val email: String, val expiresAtEpochMs: Long, val resendAtEpochMs: Long)

    /** Keeps an unexpired email OTP flow recoverable after the app restarts. */
    fun savePendingOtp(email: String, expiresAtEpochMs: Long, resendAtEpochMs: Long) {
        prefs.edit()
            .putString(KEY_PENDING_OTP_EMAIL, email)
            .putLong(KEY_PENDING_OTP_EXPIRES_AT, expiresAtEpochMs)
            .putLong(KEY_PENDING_OTP_RESEND_AT, resendAtEpochMs)
            .apply()
    }

    fun getPendingOtp(): PendingOtp? {
        val email = prefs.getString(KEY_PENDING_OTP_EMAIL, null)?.takeIf { it.isNotBlank() } ?: return null
        val expiresAt = prefs.getLong(KEY_PENDING_OTP_EXPIRES_AT, 0L)
        val resendAt = prefs.getLong(KEY_PENDING_OTP_RESEND_AT, 0L)
        if (expiresAt <= 0L) return null
        return PendingOtp(email, expiresAt, resendAt)
    }

    fun clearPendingOtp() {
        prefs.edit()
            .remove(KEY_PENDING_OTP_EMAIL)
            .remove(KEY_PENDING_OTP_EXPIRES_AT)
            .remove(KEY_PENDING_OTP_RESEND_AT)
            .apply()
    }

    // Set once CompleteProfileActivity finishes successfully, so a
    // returning customer's next launch doesn't re-prompt them (see
    // LoginActivity.onVerifyOtp's null-check, which is the primary
    // signal — this local flag is just a fast-path cache of it).
    fun setProfileComplete(name: String, mobile: String) {
        prefs.edit()
            .putString(KEY_NAME, name)
            .putString(KEY_MOBILE, mobile)
            .apply()
    }

    fun getName(): String? = prefs.getString(KEY_NAME, null)

    fun getMobile(): String? = prefs.getString(KEY_MOBILE, null)

    // PENDING_FEATURES_PRIORITY_2026-09-12.md item #6 — local dedup for
    // the in-app broadcast popup. Deliberately local-only (not a
    // server-side `broadcast_seen` table, per that item's own note on
    // why): a popup reappearing once after a reinstall/new device is an
    // acceptable cost for not needing a new table + endpoint just to
    // track "did this exact device see this exact banner already."
    // -1 default so id 0 could never accidentally read as "already seen"
    // (ids are BIGINT UNSIGNED AUTO_INCREMENT starting at 1).
    fun getLastSeenBroadcastId(): Int = prefs.getInt(KEY_LAST_SEEN_BROADCAST_ID, -1)

    fun setLastSeenBroadcastId(id: Int) {
        prefs.edit().putInt(KEY_LAST_SEEN_BROADCAST_ID, id).apply()
    }

    fun clear() {
        prefs.edit().clear().apply()
    }

    companion object {
        private const val KEY_TOKEN = "token"
        private const val KEY_CUSTOMER_ID = "customer_id"
        private const val KEY_EMAIL = "email"
        private const val KEY_NAME = "name"
        private const val KEY_MOBILE = "mobile"
        private const val KEY_LAST_SEEN_BROADCAST_ID = "last_seen_broadcast_id"
        private const val KEY_PENDING_OTP_EMAIL = "pending_otp_email"
        private const val KEY_PENDING_OTP_EXPIRES_AT = "pending_otp_expires_at"
        private const val KEY_PENDING_OTP_RESEND_AT = "pending_otp_resend_at"
    }
}
