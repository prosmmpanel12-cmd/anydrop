package com.anydrop.restaurant.ui.common

import android.app.Activity
import android.view.Gravity
import android.widget.ImageView
import android.widget.TextView
import android.widget.Toast
import com.anydrop.restaurant.R

/**
 * Toast-based notifier for the Restaurant app, styled to match the app's
 * kit-driven design system (icon chip + rounded card, see
 * layout/toast_custom.xml — replaces the plain OS Toast bubble used
 * before 2026-08-31) rather than a full custom in-app banner like the
 * customer app has; this app is used by restaurant staff at a counter,
 * so a Toast is sufficient here.
 */
object InAppNotifier {

    // Final guard for call sites that pass a backend code directly.
    private val backendCodePattern = Regex("^[a-z][a-z0-9]*(?:_[a-z0-9]+)+$")

    private fun readableMessage(message: String): String {
        val code = message.trim()
        return if (backendCodePattern.matches(code)) com.anydrop.restaurant.network.FriendlyErrors.message(code) else message
    }
    enum class Type { SUCCESS, ERROR, INFO, WARNING }

    fun show(activity: Activity?, message: String, type: Type = Type.INFO) {
        if (activity == null || activity.isFinishing) return

        val view = activity.layoutInflater.inflate(R.layout.toast_custom, null)
        val chip = view.findViewById<android.widget.FrameLayout>(R.id.toastIconChip)
        val icon = view.findViewById<ImageView>(R.id.toastIcon)
        view.findViewById<TextView>(R.id.toastMessage).text = readableMessage(message)

        // 2026-08-31 monochrome brand update — the error/warning glyphs
        // (the "!" icon shown in create/login failure toasts) are now
        // black instead of red/amber, matching the rest of the app's
        // black & white theme. Chip backgrounds stay lightly tinted so
        // success/error/warning/info toasts remain visually distinct at
        // a glance, but the icon itself is monochrome across all types.
        val (iconRes, tintColor) = when (type) {
            Type.SUCCESS -> R.drawable.ic_check_circle to R.color.anydrop_primary
            Type.ERROR -> R.drawable.ic_error to R.color.anydrop_primary
            Type.WARNING -> R.drawable.ic_warning to R.color.anydrop_primary
            Type.INFO -> R.drawable.ic_info to R.color.anydrop_primary
        }
        val bgColor = when (type) {
            Type.SUCCESS -> R.color.success_bg
            Type.ERROR -> R.color.error_bg
            Type.WARNING -> R.color.warning_amber_bg
            Type.INFO -> R.color.info_bg
        }
        icon.setImageResource(iconRes)
        icon.setColorFilter(activity.getColor(tintColor))
        chip.backgroundTintList =
            android.content.res.ColorStateList.valueOf(activity.getColor(bgColor))

        Toast(activity).apply {
            duration = Toast.LENGTH_SHORT
            setView(view)
            setGravity(Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 0, 160)
        }.show()
    }
}
