package com.anydrop.food.ui.cart

import android.view.LayoutInflater
import android.view.ViewGroup
import androidx.lifecycle.LifecycleCoroutineScope
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.anydrop.food.R
import com.anydrop.food.data.CartManager
import com.anydrop.food.data.RestaurantCart
import com.anydrop.food.databinding.ItemRestaurantCartSectionBinding
import com.anydrop.food.network.ApiClient
import com.anydrop.food.network.SuggestedItem
import com.anydrop.food.network.toMenuItem
import kotlinx.coroutines.launch

/**
 * One card per restaurant-cart inside the cart sheet — the Zomato/Swiggy-
 * style "multiple independent carts" view (see CartManager.kt kdoc). Each
 * card has its own item list (nested [CartItemAdapter]), its own subtotal,
 * a "clear" icon, and its own "Checkout" button.
 *
 * Item #18 (cart upsell, 2026-09-16) — [lifecycleScope] is injected from
 * CartBottomSheetFragment, same "adapter borrows the host's coroutine
 * scope" pattern SavedDishAdapter already establishes (this adapter has
 * no lifecycle of its own to launch a coroutine against). Each VH tracks
 * its own [requestToken] so a response from a stale fetch (this same
 * ViewHolder got recycled and rebound to a *different* cart before the
 * first restaurant's suggestions call returned — normal in a
 * RecyclerView) can't overwrite what's now showing for the new cart.
 */
class RestaurantCartAdapter(
    private val lifecycleScope: LifecycleCoroutineScope,
    private val onChanged: () -> Unit,
    private val onCheckout: (RestaurantCart) -> Unit,
    private val onClear: (RestaurantCart) -> Unit,
    private val onSuggestionAdded: () -> Unit
) : RecyclerView.Adapter<RestaurantCartAdapter.VH>() {

    private val carts = mutableListOf<RestaurantCart>()

    fun submit(newCarts: List<RestaurantCart>) {
        carts.clear()
        carts.addAll(newCarts)
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val binding = ItemRestaurantCartSectionBinding.inflate(LayoutInflater.from(parent.context), parent, false)
        return VH(binding)
    }

    override fun onBindViewHolder(holder: VH, position: Int) = holder.bind(carts[position])

    override fun getItemCount() = carts.size

    inner class VH(private val binding: ItemRestaurantCartSectionBinding) :
        RecyclerView.ViewHolder(binding.root) {

        private var requestToken = 0
        private val suggestionAdapter = CartSuggestionAdapter { item -> addSuggestion(item) }

        init {
            binding.sectionSuggestionsList.layoutManager =
                LinearLayoutManager(binding.root.context, LinearLayoutManager.HORIZONTAL, false)
            binding.sectionSuggestionsList.adapter = suggestionAdapter
        }

        fun bind(cart: RestaurantCart) {
            binding.sectionRestaurantName.text = cart.restaurantName.ifBlank {
                binding.root.context.getString(R.string.cart_other_restaurant_fallback_generic)
            }
            val count = cart.totalItemCount()
            binding.sectionItemCount.text = binding.root.context.resources.getQuantityString(
                R.plurals.cart_items_count, count, count
            )
            binding.sectionTotalText.text = "₹${cart.totalPrice().toInt()}"

            val lineAdapter = CartItemAdapter(cart.restaurantId) {
                onChanged()
                binding.sectionTotalText.text = "₹${(CartManager.getCart(cart.restaurantId)?.totalPrice() ?: 0.0).toInt()}"
                val newCount = CartManager.getCart(cart.restaurantId)?.totalItemCount() ?: 0
                binding.sectionItemCount.text = binding.root.context.resources.getQuantityString(
                    R.plurals.cart_items_count, newCount, newCount
                )
            }
            binding.sectionCartLineList.layoutManager = LinearLayoutManager(binding.root.context)
            binding.sectionCartLineList.adapter = lineAdapter
            lineAdapter.submit(cart.getLines())

            binding.btnClearSection.setOnClickListener { onClear(cart) }
            binding.btnSectionCheckout.setOnClickListener { onCheckout(cart) }

            loadSuggestions(cart)
        }

        private fun loadSuggestions(cart: RestaurantCart) {
            requestToken += 1
            val myToken = requestToken
            // Hidden until (if) a non-empty result actually comes back —
            // see item_restaurant_cart_section.xml's own kdoc for why
            // there's no error/empty state here.
            binding.sectionSuggestionsContainer.visibility = android.view.View.GONE
            val restaurantId = cart.restaurantId
            val excludeIds = cart.getLines().joinToString(",") { it.item.id.toString() }
            lifecycleScope.launch {
                try {
                    val api = ApiClient.create(binding.root.context)
                    val response = api.getSuggestedItems(restaurantId, exclude = excludeIds)
                    // Stale guard: this VH may have already been rebound
                    // to a different (or the same, updated) cart by the
                    // time this returns — only apply a result that's
                    // still the most recent request AND still for the
                    // same restaurant this VH is currently showing.
                    if (myToken != requestToken || binding.root.tag != restaurantId) return@launch
                    val items = if (response.isSuccessful) response.body()?.data?.items.orEmpty() else emptyList()
                    if (items.isNotEmpty()) {
                        suggestionAdapter.submit(items)
                        binding.sectionSuggestionsContainer.visibility = android.view.View.VISIBLE
                    }
                } catch (e: Exception) {
                    // Silent — a failed "nice to have" suggestions call
                    // should never surface an error inside the checkout
                    // sheet. The row just doesn't appear, same as a
                    // restaurant with no bestseller/recommended items.
                }
            }
            binding.root.tag = restaurantId
        }

        private fun addSuggestion(item: SuggestedItem) {
            val restaurantId = binding.root.tag as? Int ?: return
            CartManager.add(restaurantId, item.toMenuItem())
            com.anydrop.food.data.CartSyncManager.scheduleSync(binding.root.context)
            onSuggestionAdded()
        }
    }
}
