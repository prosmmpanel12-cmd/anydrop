package com.anydrop.food.ui.common

import android.content.Context
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.text.TextUtils
import android.util.AttributeSet
import android.view.Gravity
import android.view.animation.AnimationUtils
import android.widget.TextSwitcher
import android.widget.TextView
import androidx.core.content.ContextCompat
import com.anydrop.food.R

/**
 * Auto-cycling text carousel for the restaurant-detail "offer strip"
 * (features.md §6, "3 offers ⌄" row). Added 2026-09-19 alongside the
 * backend's get_offer_strip_for_restaurant() (menu.php) — that change
 * made restaurant.offers real, restaurant-created promo_offers content
 * instead of the old demo-cron text (see recall.md same date), so a
 * strip that only ever said a static "N offers" undersold what's
 * actually there now. This shows each offer's own title in turn, one
 * at a time, when there's more than one live offer.
 *
 * Deliberately its own small class rather than reusing
 * RestaurantBannerCarouselView's image-crossfade code: same "2+ =
 * auto-advance, else static" shape and the same INTERVAL_MS every
 * auto-advancing surface in this app already ticks at
 * (RestaurantBannerCarouselView, DishPhotoCarouselView) — kept
 * identical on purpose — but text needs a text-appropriate transition
 * rather than an image crossfade. Built on TextSwitcher (which already
 * provides the two-view swap/measure machinery an image carousel has
 * to hand-roll) with a short fade+upward-slide "ticker" pair
 * (offer_strip_text_in/out.xml) instead of TextSwitcher's default
 * plain fade, so it reads as "the next thing in a list" rather than a
 * generic cross-dissolve.
 *
 * Exactly 1 offer: static, no factory swap ever triggered, no timer —
 * same as a single restaurant banner.
 * 0 offers: caller (RestaurantDetailActivity) hides the whole
 * detailOffersStrip row before this view is ever shown — same as
 * today, unchanged.
 */
class OfferStripCarouselView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null
) : TextSwitcher(context, attrs) {

    private var texts: List<String> = emptyList()
    private var currentIndex = 0
    private var isRunning = false

    private val handler = Handler(Looper.getMainLooper())
    private val advanceRunnable = Runnable { advance() }

    companion object {
        private const val INTERVAL_MS = 4500L
    }

    init {
        setFactory {
            TextView(context).apply {
                textSize = 13f
                setTypeface(Typeface.DEFAULT_BOLD)
                setTextColor(ContextCompat.getColor(context, R.color.offer_fg))
                maxLines = 1
                ellipsize = TextUtils.TruncateAt.END
                gravity = Gravity.CENTER_VERTICAL
            }
        }
        inAnimation = AnimationUtils.loadAnimation(context, R.anim.offer_strip_text_in)
        outAnimation = AnimationUtils.loadAnimation(context, R.anim.offer_strip_text_out)
    }

    /**
     * [texts] = one display line per live offer, already formatted by
     * the caller (RestaurantDetailActivity currently passes
     * "{title} · {description}", same "title · mechanic" join
     * get_offer_strip_for_restaurant()'s own kdoc describes
     * server-side, kept consistent end to end). Empty list is a no-op —
     * same as RestaurantBannerCarouselView.setBanners(emptyList()),
     * the caller is expected to hide this view first, not rely on this
     * function to blank it.
     */
    fun setOfferTexts(texts: List<String>) {
        stop()
        this.texts = texts
        currentIndex = 0
        if (texts.isEmpty()) return
        // setCurrentText(), not setText() — avoids playing inAnimation
        // on the very first line, same "no animation on initial load"
        // rule RestaurantBannerCarouselView.loadImage(animate = false)
        // applies to a carousel's first frame.
        setCurrentText(texts[0])
        if (texts.size > 1 && isAttachedToWindow) start()
    }

    private fun advance() {
        if (texts.size < 2) return
        currentIndex = (currentIndex + 1) % texts.size
        setText(texts[currentIndex])
        handler.postDelayed(advanceRunnable, INTERVAL_MS)
    }

    fun start() {
        if (texts.size < 2) return
        if (isRunning) return
        isRunning = true
        handler.removeCallbacks(advanceRunnable)
        handler.postDelayed(advanceRunnable, INTERVAL_MS)
    }

    fun stop() {
        isRunning = false
        handler.removeCallbacks(advanceRunnable)
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        start()
    }

    override fun onDetachedFromWindow() {
        super.onDetachedFromWindow()
        stop()
    }
}
