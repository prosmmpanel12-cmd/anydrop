package com.anydrop.food.ui.login

import android.content.Intent
import android.os.Bundle
import android.os.CountDownTimer
import android.text.SpannableString
import android.text.Spanned
import android.text.method.LinkMovementMethod
import android.text.style.ClickableSpan
import android.view.View
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import com.anydrop.food.data.AppConfigCache
import com.anydrop.food.data.TokenManager
import com.anydrop.food.databinding.ActivityLoginBinding
import com.anydrop.food.network.ApiClient
import com.anydrop.food.network.ApiErrorParser
import com.anydrop.food.network.FriendlyErrors
import com.anydrop.food.network.RequestOtpBody
import com.anydrop.food.network.VerifyOtpBody
import com.anydrop.food.ui.common.BannerCarousel
import com.anydrop.food.ui.common.InAppNotifier
import com.anydrop.food.ui.home.HomeActivity
import com.anydrop.food.ui.webview.WebViewActivity
import kotlinx.coroutines.launch

class LoginActivity : AppCompatActivity() {

    companion object {
        // Doc 26 — HomeActivity's suspension observer passes this when it
        // force-navigates here after a mid-session `account_suspended`
        // 403; it's whatever the backend's `data.reason` held, or null.
        const val EXTRA_SUSPENSION_REASON = "extra_suspension_reason"
        private const val DEFAULT_OTP_TTL_MS = 10 * 60_000L
        private const val DEFAULT_OTP_COOLDOWN_MS = 60_000L
    }

    private lateinit var binding: ActivityLoginBinding
    private lateinit var tokenManager: TokenManager
    private val api by lazy { ApiClient.create(this) }
    private var currentEmail: String = ""

    // Mirrors the server-provided cooldown and is restored from local state
    // after process death. Cancelled in onDestroy() to avoid a late UI tick.
    private var resendOtpTimer: CountDownTimer? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityLoginBinding.inflate(layoutInflater)
        setContentView(binding.root)
        tokenManager = TokenManager(this)

        binding.btnSendOtp.setOnClickListener { onSendOtp() }
        binding.btnVerifyOtp.setOnClickListener { onVerifyOtp() }
        binding.btnResendOtp.setOnClickListener { onSendOtp(isResend = true) }
        binding.btnChangeEmail.setOnClickListener {
            tokenManager.clearPendingOtp()
            binding.otpInput.text?.clear()
            showEmailStep()
        }
        binding.btnGoogle.setOnClickListener {
            // POST /auth/customer/google is not implemented on the backend yet
            // (see docs/Status.md — "Pending"). Email OTP is the only working
            // login path for now.
            InAppNotifier.show(this, getString(com.anydrop.food.R.string.google_coming_soon), InAppNotifier.Type.INFO)
        }

        loadBanner()
        setupLegalLinks()
        restorePendingOtp()

        // Doc 26 — shown once, right after arriving here. Falls back to a
        // generic message since `suspension_reason` is a nullable column.
        if (intent.hasExtra(EXTRA_SUSPENSION_REASON)) {
            val reason = intent.getStringExtra(EXTRA_SUSPENSION_REASON)
            InAppNotifier.show(
                this,
                "Your account was suspended" + (reason?.let { ": $it" } ?: ". Contact support for details."),
                InAppNotifier.Type.ERROR
            )
        }
    }

    /**
     * Rotates through up to 8 bundled banner images (login_banner_1 ..
     * login_banner_8 in res/drawable) every ~2.8s with a crossfade + slow
     * zoom. Falls back to the single backend bannerImageUrl (cached from
     * splash) if no bundled images are found yet.
     */
    private fun loadBanner() {
        BannerCarousel.start(
            context = this,
            scope = lifecycleScope,
            viewA = binding.loginBannerImageA,
            viewB = binding.loginBannerImageB,
            fallbackUrl = AppConfigCache.splashConfig?.bannerImageUrl,
        )
    }

    private fun setupLegalLinks() {
        val config = AppConfigCache.splashConfig
        val terms = config?.termsUrl
        val privacy = config?.privacyUrl
        val content = config?.contentPolicyUrl

        val fullText = "By continuing, you agree to our Terms of Service, Privacy Policy and Content Policy"
        val spannable = SpannableString(fullText)

        fun linkify(label: String, url: String?) {
            if (url.isNullOrBlank()) return
            val start = fullText.indexOf(label)
            if (start == -1) return
            spannable.setSpan(object : ClickableSpan() {
                override fun onClick(widget: View) {
                    openLegalPage(url, label)
                }
            }, start, start + label.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }

        linkify("Terms of Service", terms)
        linkify("Privacy Policy", privacy)
        linkify("Content Policy", content)

        binding.legalLinksText.text = spannable
        binding.legalLinksText.movementMethod = LinkMovementMethod.getInstance()
    }

    private fun openLegalPage(url: String, title: String) {
        startActivity(
            Intent(this, WebViewActivity::class.java)
                .putExtra(WebViewActivity.EXTRA_URL, url)
                .putExtra(WebViewActivity.EXTRA_TITLE, title)
        )
    }

    private fun onSendOtp(isResend: Boolean = false) {
        val email = binding.emailInput.text?.toString()?.trim().orEmpty()
        if (!isResend) {
            if (email.isEmpty() || !android.util.Patterns.EMAIL_ADDRESS.matcher(email).matches()) {
                binding.emailLayout.error = getString(com.anydrop.food.R.string.error_email_invalid)
                return
            }
            binding.emailLayout.error = null
            if (email != currentEmail) tokenManager.clearPendingOtp()
            currentEmail = email
        }
        if (currentEmail.isBlank()) {
            showEmailStep(animated = false)
            return
        }

        setLoading(true)
        lifecycleScope.launch {
            try {
                val response = api.requestOtp(RequestOtpBody(currentEmail))
                setLoading(false)
                if (response.isSuccessful && response.body()?.success == true) {
                    val now = System.currentTimeMillis()
                    val data = response.body()?.data
                    val expiresAt = data?.expiresAtEpochMs?.takeIf { it > now } ?: now + DEFAULT_OTP_TTL_MS
                    val cooldownMs = (data?.cooldownSeconds ?: (DEFAULT_OTP_COOLDOWN_MS / 1_000L))
                        .coerceAtLeast(0L) * 1_000L
                    val resendAt = now + cooldownMs
                    tokenManager.savePendingOtp(currentEmail, expiresAt, resendAt)
                    showOtpStep(currentEmail, expiresAt, resendAt)
                    InAppNotifier.show(this@LoginActivity, getString(com.anydrop.food.R.string.otp_sent), InAppNotifier.Type.SUCCESS)
                } else {
                    val parsed = ApiErrorParser.parse(response)
                    if (parsed.code == "otp_request_cooldown") {
                        val now = System.currentTimeMillis()
                        val retrySeconds = ((parsed.data["retry_after_seconds"] as? Number)?.toLong() ?: 1L)
                            .coerceIn(1L, 300L)
                        val expiresAt = (parsed.data["otp_expires_at_epoch_ms"] as? Number)?.toLong()
                            ?.takeIf { it > now } ?: now + DEFAULT_OTP_TTL_MS
                        val resendAt = now + retrySeconds * 1_000L
                        if (expiresAt > now) {
                            tokenManager.savePendingOtp(currentEmail, expiresAt, resendAt)
                            showOtpStep(currentEmail, expiresAt, resendAt)
                            InAppNotifier.show(
                                this@LoginActivity,
                                getString(com.anydrop.food.R.string.otp_already_sent, retrySeconds),
                                InAppNotifier.Type.INFO
                            )
                        } else {
                            tokenManager.clearPendingOtp()
                            showEmailStep()
                            InAppNotifier.show(this@LoginActivity, FriendlyErrors.message("otp_expired"), InAppNotifier.Type.ERROR)
                        }
                    } else {
                        InAppNotifier.show(
                            this@LoginActivity,
                            FriendlyErrors.message(parsed.code, getString(com.anydrop.food.R.string.otp_send_failed)),
                            InAppNotifier.Type.ERROR
                        )
                    }
                }
            } catch (e: Exception) {
                setLoading(false)
                InAppNotifier.show(this@LoginActivity, FriendlyErrors.NETWORK, InAppNotifier.Type.ERROR)
            }
        }
    }

    private fun onVerifyOtp() {
        val otp = binding.otpInput.text?.toString()?.trim().orEmpty()
        if (otp.length < 4) {
            binding.otpLayout.error = getString(com.anydrop.food.R.string.error_otp_required)
            return
        }
        binding.otpLayout.error = null

        setLoading(true)
        lifecycleScope.launch {
            try {
                val response = api.verifyOtp(VerifyOtpBody(currentEmail, otp))
                setLoading(false)
                val body = response.body()
                if (response.isSuccessful && body?.success == true && body.data?.token != null) {
                    tokenManager.clearPendingOtp()
                    tokenManager.saveSession(
                        token = body.data.token,
                        customerId = body.data.customer?.id ?: 0,
                        email = currentEmail
                    )
                    registerFcmTokenAfterLogin()
                    InAppNotifier.show(this@LoginActivity, getString(com.anydrop.food.R.string.login_welcome), InAppNotifier.Type.SUCCESS)

                    val customer = body.data.customer
                    val needsProfile = customer?.name.isNullOrBlank() || customer?.mobile.isNullOrBlank()
                    val destination = if (needsProfile) CompleteProfileActivity::class.java else HomeActivity::class.java
                    startActivity(Intent(this@LoginActivity, destination))
                    finish()
                } else {
                    val parsed = ApiErrorParser.parse(response)
                    val errorCode = parsed.code ?: body?.error
                    if (errorCode == "otp_expired" || errorCode == "otp_not_found") {
                        tokenManager.clearPendingOtp()
                        showEmailStep()
                    }
                    InAppNotifier.show(
                        this@LoginActivity,
                        FriendlyErrors.message(errorCode, getString(com.anydrop.food.R.string.otp_verify_failed)),
                        InAppNotifier.Type.ERROR
                    )
                }
            } catch (e: Exception) {
                setLoading(false)
                InAppNotifier.show(this@LoginActivity, FriendlyErrors.NETWORK, InAppNotifier.Type.ERROR)
            }
        }
    }

    private fun restorePendingOtp() {
        val pending = tokenManager.getPendingOtp() ?: return
        val now = System.currentTimeMillis()
        if (!android.util.Patterns.EMAIL_ADDRESS.matcher(pending.email).matches() || pending.expiresAtEpochMs <= now) {
            tokenManager.clearPendingOtp()
            InAppNotifier.show(this, FriendlyErrors.message("otp_expired"), InAppNotifier.Type.INFO)
            return
        }
        currentEmail = pending.email
        showOtpStep(pending.email, pending.expiresAtEpochMs, pending.resendAtEpochMs, animated = false)
    }

    private fun showOtpStep(
        email: String,
        expiresAtEpochMs: Long,
        resendAtEpochMs: Long,
        animated: Boolean = true
    ) {
        currentEmail = email
        binding.emailInput.setText(email)
        binding.otpSubtitle.text = getString(com.anydrop.food.R.string.otp_subtitle, email)
        binding.loginSubtitle.setText(com.anydrop.food.R.string.otp_screen_intro)
        if (animated) animateStep(showOtp = true) else {
            binding.emailStepGroup.visibility = View.GONE
            binding.otpStepGroup.visibility = View.VISIBLE
        }
        if (expiresAtEpochMs <= System.currentTimeMillis()) {
            tokenManager.clearPendingOtp()
            showEmailStep()
            InAppNotifier.show(this, FriendlyErrors.message("otp_expired"), InAppNotifier.Type.INFO)
            return
        }
        startResendOtpCooldown((resendAtEpochMs - System.currentTimeMillis()).coerceAtLeast(0L))
    }

    private fun showEmailStep(animated: Boolean = true) {
        resendOtpTimer?.cancel()
        resendOtpTimer = null
        binding.btnResendOtp.isEnabled = true
        binding.btnResendOtp.setText(com.anydrop.food.R.string.btn_resend_otp)
        binding.loginSubtitle.setText(com.anydrop.food.R.string.login_subtitle)
        if (animated) animateStep(showOtp = false) else {
            binding.otpStepGroup.visibility = View.GONE
            binding.emailStepGroup.visibility = View.VISIBLE
        }
    }

    private fun animateStep(showOtp: Boolean) {
        val outgoing = if (showOtp) binding.emailStepGroup else binding.otpStepGroup
        val incoming = if (showOtp) binding.otpStepGroup else binding.emailStepGroup
        outgoing.animate().cancel()
        incoming.animate().cancel()
        incoming.visibility = View.VISIBLE
        incoming.alpha = 0f
        incoming.translationX = if (showOtp) 20f else -20f
        outgoing.animate()
            .alpha(0f)
            .translationX(if (showOtp) -20f else 20f)
            .setDuration(150L)
            .withEndAction {
                outgoing.visibility = View.GONE
                outgoing.alpha = 1f
                outgoing.translationX = 0f
            }
            .start()
        incoming.animate()
            .alpha(1f)
            .translationX(0f)
            .setStartDelay(50L)
            .setDuration(230L)
            .start()
    }

    /** Restores the exact remaining server-provided resend cooldown. */
    private fun startResendOtpCooldown(durationMs: Long) {
        resendOtpTimer?.cancel()
        if (durationMs <= 0L) {
            binding.btnResendOtp.isEnabled = true
            binding.btnResendOtp.setText(com.anydrop.food.R.string.btn_resend_otp)
            return
        }
        binding.btnResendOtp.isEnabled = false
        val initialSeconds = ((durationMs + 999L) / 1_000L).coerceAtLeast(1L)
        binding.btnResendOtp.text = getString(com.anydrop.food.R.string.otp_resend_countdown, initialSeconds)
        resendOtpTimer = object : CountDownTimer(durationMs, 1_000L) {
            override fun onTick(millisUntilFinished: Long) {
                val secondsLeft = (millisUntilFinished / 1_000L).coerceAtLeast(1L)
                binding.btnResendOtp.text = getString(com.anydrop.food.R.string.otp_resend_countdown, secondsLeft)
            }

            override fun onFinish() {
                binding.btnResendOtp.isEnabled = true
                binding.btnResendOtp.setText(com.anydrop.food.R.string.btn_resend_otp)
            }
        }.start()
    }

    override fun onDestroy() {
        super.onDestroy()
        resendOtpTimer?.cancel()
        resendOtpTimer = null
    }

    private fun setLoading(loading: Boolean) {
        binding.loginProgress.visibility = if (loading) View.VISIBLE else View.GONE
        binding.btnSendOtp.isEnabled = !loading
        binding.btnVerifyOtp.isEnabled = !loading
        binding.btnResendOtp.isEnabled = !loading && binding.btnResendOtp.text == getString(com.anydrop.food.R.string.btn_resend_otp)
    }

    /** Sends this device's current FCM token right after a successful
     * login — same reasoning as the Restaurant app's identically-named
     * method: CustomerFirebaseMessagingService.onNewToken() alone can't
     * cover a token minted before login (no customer_id to attach to
     * yet), so this fires once, right when one first becomes available.
     * Best-effort, no user-visible failure — see that method's kdoc. */
    private fun registerFcmTokenAfterLogin() {
        com.google.firebase.messaging.FirebaseMessaging.getInstance().token
            .addOnSuccessListener { token ->
                lifecycleScope.launch {
                    try {
                        api.updateFcmToken(com.anydrop.food.network.FcmTokenBody(token))
                    } catch (e: Exception) {
                        // Non-fatal — see kdoc above.
                    }
                }
            }
    }
}
