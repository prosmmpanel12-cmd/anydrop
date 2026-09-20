package com.anydrop.food.data

import android.content.Context

/**
 * Local search-term history for the Discover pre-search state (item #19,
 * `PENDING_FEATURES_PRIORITY_2026-09-12.md`). Same thin-SharedPreferences
 * pattern as [VegModeManager]/[ActiveAddressManager] — no backend table,
 * per the priority doc's own reasoning: history only needs to survive on
 * this device, cross-device sync was never asked for. If that ever
 * changes, this is the one place that would need to grow a server call.
 *
 * Stored as a single delimiter-joined string rather than a
 * StringSet-backed pref — `SharedPreferences.getStringSet()`/`putStringSet()`
 * do not preserve insertion order (backed by a `HashSet` under the hood on
 * many implementations), and "most recent first" ordering is the entire
 * point of a search-history list. A `\u0001`-joined single string with a
 * manual most-recent-first list keeps ordering fully under this class's
 * control.
 */
object SearchHistoryManager {

    private const val PREFS = "anydrop_prefs"
    private const val KEY_HISTORY = "search_history_terms"
    private const val DELIMITER = "\u0001"
    private const val MAX_TERMS = 10

    private var cached: MutableList<String>? = null

    private fun load(context: Context): MutableList<String> {
        cached?.let { return it }
        val prefs = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_HISTORY, null)
        val list = if (raw.isNullOrEmpty()) {
            mutableListOf()
        } else {
            raw.split(DELIMITER).filter { it.isNotBlank() }.toMutableList()
        }
        cached = list
        return list
    }

    private fun persist(context: Context, list: List<String>) {
        context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_HISTORY, list.joinToString(DELIMITER))
            .apply()
    }

    /** Most-recent-first list of past search terms, capped at [MAX_TERMS]. */
    fun getHistory(context: Context): List<String> = load(context).toList()

    /**
     * Records a completed search term — called once a search actually
     * returns results, not on every keystroke (the debounced live-typing
     * query in `HomeActivity.runSearchOrReload()` fires far more often than
     * a user would want remembered as a distinct history entry). A repeat
     * of an existing term moves it back to the front instead of duplicating
     * it, same "most recent wins" behavior every reference app (Zomato/
     * Swiggy/Google) uses for search history.
     */
    fun addTerm(context: Context, term: String) {
        val trimmed = term.trim()
        if (trimmed.isEmpty()) return
        val list = load(context)
        list.removeAll { it.equals(trimmed, ignoreCase = true) }
        list.add(0, trimmed)
        while (list.size > MAX_TERMS) {
            list.removeAt(list.size - 1)
        }
        persist(context, list)
    }

    /** Removes a single term (the "x" on an individual history chip). */
    fun removeTerm(context: Context, term: String) {
        val list = load(context)
        list.removeAll { it.equals(term, ignoreCase = true) }
        persist(context, list)
    }

    /** Clears all history ("Clear all" action above the history chips). */
    fun clear(context: Context) {
        cached = mutableListOf()
        persist(context, emptyList())
    }
}
