package com.anydrop.restaurant.ui.common

import android.animation.ValueAnimator
import android.content.Context
import android.provider.Settings
import android.view.View
import android.view.animation.AnimationUtils
import android.view.animation.DecelerateInterpolator
import android.widget.TextView
import androidx.recyclerview.widget.RecyclerView
import com.anydrop.restaurant.R

/**
 * Shared motion helpers (ui-ux-pro-max motion pass). Durations mirror
 * res/values/motion.xml so XML animations and code animations agree.
 *
 * Reduced motion: Android's equivalent of prefers-reduced-motion is the
 * "Remove animations" accessibility toggle, which sets the global animator
 * duration scale to 0. Every helper here checks [enabled] and falls back to
 * showing the final state immediately.
 */
object Motion {
    const val BASE_MS = 240L
    const val CHART_MS = 650L
    const val NUMBER_MS = 550L

    fun enabled(context: Context): Boolean =
        Settings.Global.getFloat(
            context.contentResolver,
            Settings.Global.ANIMATOR_DURATION_SCALE,
            1f
        ) != 0f
}

/**
 * Cascades the rows currently on screen. Call right after the FIRST fill of
 * a list (empty -> populated), not on every refresh: a live orders list that
 * re-animated every poll would feel broken.
 */
fun RecyclerView.playEntrance() {
    if (!Motion.enabled(context)) return
    layoutAnimation = AnimationUtils.loadLayoutAnimation(context, R.anim.layout_item_stagger)
    scheduleLayoutAnimation()
}

/** Reveals a view that was hidden behind a skeleton: fade + tiny rise. */
fun View.revealFromSkeleton() {
    animate().cancel()
    visibility = View.VISIBLE
    if (!Motion.enabled(context)) {
        alpha = 1f
        translationY = 0f
        return
    }
    alpha = 0f
    translationY = 8f * resources.displayMetrics.density
    animate()
        .alpha(1f)
        .translationY(0f)
        .setDuration(Motion.BASE_MS)
        .setInterpolator(DecelerateInterpolator())
        .start()
}

/** Plain fade-in for small pieces of UI (empty states, banners). */
fun View.fadeIn() {
    animate().cancel()
    if (!Motion.enabled(context)) {
        alpha = 1f
        visibility = View.VISIBLE
        return
    }
    alpha = 0f
    visibility = View.VISIBLE
    animate().alpha(1f).setDuration(Motion.BASE_MS).setInterpolator(DecelerateInterpolator()).start()
}

/**
 * Counts a stat up/down from whatever it last showed to [to]. A new call
 * cancels the previous run, so rapid range switches in Insights never leave
 * two animators fighting over one TextView.
 */
fun TextView.animateNumber(to: Double, format: (Double) -> String) {
    (getTag(R.id.tag_motion_animator) as? ValueAnimator)?.cancel()
    val from = (getTag(R.id.tag_motion_number) as? Double) ?: 0.0
    setTag(R.id.tag_motion_number, to)

    if (!Motion.enabled(context) || from == to) {
        text = format(to)
        return
    }
    val animator = ValueAnimator.ofFloat(0f, 1f).apply {
        duration = Motion.NUMBER_MS
        interpolator = DecelerateInterpolator(1.5f)
        addUpdateListener {
            val f = it.animatedValue as Float
            text = format(from + (to - from) * f)
        }
    }
    setTag(R.id.tag_motion_animator, animator)
    animator.start()
}
