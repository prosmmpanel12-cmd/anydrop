package com.anydrop.rider.util

import android.content.Context
import com.anydrop.rider.network.OrderDetail
import com.google.gson.Gson

/**
 * Anydrop Rider — Deep Plan §27 (item #15): "Cache current delivery
 * details". Plain SharedPreferences + Gson, same "thin wrapper" shape
 * TokenManager already uses in this app — deliberately not a Room
 * database or any new persistence layer, since this only ever needs to
 * remember the single most recently viewed order's detail, not a
 * history or a queryable store.
 *
 * Used by RiderOrderDetailActivity: every successful load overwrites
 * the cache for that order id; a failed load (network error OR
 * genuinely offline) falls back to whatever was last cached for that
 * same order id, rather than showing a bare error screen for a
 * delivery the rider was already looking at moments ago. Deliberately
 * scoped to "last viewed order detail" only, not every order a rider
 * has ever seen — RiderOrderDetailActivity is the only current screen
 * this session's scope covers (Deep Plan §27's own wording: "cache
 * *current* delivery details", singular).
 *
 * Not a source of truth for order status — the same caution
 * RiderOrderDetailActivity's own kdoc already gives for
 * orders-current.php's minimal shape applies here even more: a cached
 * detail can be stale (order delivered/cancelled by the time it's
 * shown from cache). Callers must visibly mark a cache-served render
 * as such (see RiderOrderDetailActivity.render()'s own "from cache"
 * banner) so a rider never mistakes a stale offline view for a live
 * one.
 */
object DeliveryCache {

    private const val PREFS_NAME = "anydrop_rider_delivery_cache"
    private const val KEY_ORDER_ID = "cached_order_id"
    private const val KEY_ORDER_JSON = "cached_order_json"

    private val gson = Gson()

    fun save(context: Context, order: OrderDetail) {
        context.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putInt(KEY_ORDER_ID, order.id)
            .putString(KEY_ORDER_JSON, gson.toJson(order))
            .apply()
    }

    /** Returns the cached detail only if it matches the requested order
     *  id — a stale cache from a *different*, already-completed
     *  delivery must never be shown in place of the one the rider
     *  actually opened. Returns null on any mismatch, missing cache, or
     *  malformed JSON (defensive — this is best-effort convenience, not
     *  something that should ever crash the detail screen). */
    fun get(context: Context, orderId: Int): OrderDetail? {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (prefs.getInt(KEY_ORDER_ID, -1) != orderId) return null
        val json = prefs.getString(KEY_ORDER_JSON, null) ?: return null
        return try {
            gson.fromJson(json, OrderDetail::class.java)
        } catch (e: Exception) {
            null
        }
    }

    /** Called once an order leaves the active-delivery statuses this
     *  cache is meant for (delivered/cancelled) — same "don't let a
     *  finished delivery's stale data outlive its usefulness" reasoning
     *  as clearing any other short-lived cache. Safe to call even if
     *  nothing is cached. */
    fun clear(context: Context) {
        context.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .clear()
            .apply()
    }
}
