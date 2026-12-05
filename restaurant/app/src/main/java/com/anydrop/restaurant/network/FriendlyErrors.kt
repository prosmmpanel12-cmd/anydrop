package com.anydrop.restaurant.network

/** Maps backend error codes to concise, English user-facing messages. */
object FriendlyErrors {
    const val GENERIC = "Something went wrong. Please try again."
    const val NETWORK = "We couldn't connect to the server. Check your connection and try again."

    private val messages = buildMap<String, String> {
        fun add(message: String, vararg codes: String) { codes.forEach { put(it, message) } }
        add("Please check the information you entered.", "validation_error")
        add("We couldn't process that request. Please try again.", "invalid_json")
        add("Your session has expired. Please sign in again.", "unauthorized", "invalid_token", "token_expired")
        add("You don't have permission to do that.", "forbidden")
        add("We couldn't find that. It may have been removed.", "not_found", "order_not_found", "restaurant_not_found")
        add(GENERIC, "method_not_allowed", "server_error", "internal_server_error", "db_error", "database_connection_failed")
        add("Too many attempts. Please wait a few minutes and try again.", "rate_limited", "too_many_attempts", "signup_rate_limited")
        add("A code was recently sent. Enter that code or wait before requesting another.", "otp_request_cooldown", "resend_cooldown")
        add("That code isn't correct. Please try again.", "invalid_otp")
        add("That code has expired. Request a new code.", "otp_expired", "otp_not_found")
        add("Too many incorrect attempts. Request a new code.", "otp_max_attempts_exceeded")
        add("We couldn't send the email right now. Please try again shortly.", "email_delivery_unavailable")
        add("The email or password is incorrect.", "invalid_credentials", "invalid_password")
        add("An account already exists for this email. Sign in instead.", "email_already_registered")
        add("This phone number is already linked to another account.", "mobile_already_in_use")
        add("Too many attempts. Please try again later.", "account_locked")
        add("Your account is suspended. Please contact support.", "account_suspended")
        add("This staff account is disabled. Contact the restaurant owner.", "staff_disabled")
        add("Your order is below the minimum amount for this area.", "below_minimum_amount", "min_order_below_area_floor", "below_min_order_amount")
        add("This offer has reached its usage limit.", "coupon_usage_limit_reached", "offer_usage_limit_reached")
        add("That coupon isn't available. Check the code and try again.", "invalid_coupon", "coupon_not_found")
        add("This restaurant is unavailable right now.", "restaurant_unavailable")
        add("Your wallet balance is too low for this request.", "insufficient_balance", "wallet_insufficient_balance")
        add("The amount is invalid. Review it and try again.", "amount_mismatch", "invalid_amount")
        add("This order can no longer be cancelled.", "order_not_cancellable", "cancel_window_expired")
        add("This support ticket is closed.", "ticket_closed")
        add("Upload failed. Please try again.", "upload_failed")
        add("That file type isn't supported.", "unsupported_file_type")
        add("That file is too large. Choose a smaller file.", "file_too_large")
    }

    /** Unknown machine codes always become a safe, readable fallback. */
    fun message(code: String?, fallback: String = GENERIC): String =
        if (code.isNullOrBlank()) fallback else messages[code] ?: fallback
}
