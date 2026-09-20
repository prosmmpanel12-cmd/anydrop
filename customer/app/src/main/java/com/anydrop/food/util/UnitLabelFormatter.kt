package com.anydrop.food.util

/**
 * migration 94, item #17 (menu item unit/quantity type). One shared
 * formatter for every item-card surface in this app (MenuAdapter,
 * PopularItemsAdapter, SearchResultsAdapter, OfferBrowseAdapter,
 * SavedDishAdapter) rather than a copy pasted into each — unlike the
 * Restaurant app's own MenuItemAdapter.formatUnitLabel(), which has no
 * shared util module to live in and stays a private companion function
 * there (kept in sync with this file manually — 2 separate Android
 * modules, no code shared between them).
 */
object UnitLabelFormatter {

    private val UNIT_TYPE_SUFFIXES = mapOf(
        "gram" to "g",
        "kg" to "kg",
        "ml" to "ml",
        "litre" to "L"
    )

    /** "₹120 (500g)" style composed price+unit string for a menu-card
     *  price line. Returns just the bare price for the "piece with no
     *  quantity" case — every item from before this migration, and any
     *  new item left at the defaults — so the overwhelming majority of
     *  items render identically to before. */
    fun formatPriceWithUnit(price: Double, unitType: String, unitQuantity: String?): String {
        val basePrice = "₹${price.toInt()}"
        val unitLabel = formatUnitLabel(unitType, unitQuantity) ?: return basePrice
        return "$basePrice ($unitLabel)"
    }

    /** Bare unit label only ("500g", "1 Plate", "2") — null when there's
     *  nothing worth showing (plain "piece" with no quantity). Used
     *  anywhere that wants the unit on its own rather than composed
     *  with a price (e.g. a future cart-line "500g x 2" quantity
     *  display, not built this session — no cart-line UI currently
     *  shows anything beyond a plain integer quantity to extend). */
    fun formatUnitLabel(unitType: String, unitQuantity: String?): String? {
        val qty = unitQuantity?.trim().orEmpty()
        if (unitType == "piece") {
            return qty.ifBlank { null }
        }
        val suffix = UNIT_TYPE_SUFFIXES[unitType]
        val word = unitType.replaceFirstChar { it.uppercase() }
        return when {
            suffix != null -> if (qty.isBlank()) word else "$qty$suffix"
            qty.isBlank() -> word
            else -> "$qty $word"
        }
    }
}
