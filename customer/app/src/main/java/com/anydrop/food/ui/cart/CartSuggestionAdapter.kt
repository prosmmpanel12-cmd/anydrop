package com.anydrop.food.ui.cart

import android.view.LayoutInflater
import android.view.ViewGroup
import androidx.recyclerview.widget.RecyclerView
import coil.load
import com.anydrop.food.R
import com.anydrop.food.databinding.ItemCartSuggestionBinding
import com.anydrop.food.network.ApiClient
import com.anydrop.food.network.SuggestedItem
import com.anydrop.food.util.UnitLabelFormatter

/**
 * Item #18 (cart upsell, 2026-09-16) — the horizontal row inside each
 * restaurant's cart card (RestaurantCartAdapter/item_restaurant_cart_
 * section.xml). Deliberately one-tap-add only: tapping anywhere on the
 * card (the whole row, or just the "+" button — both call [onAdd])
 * adds a single unit straight to that restaurant's cart via
 * CartManager.add(), same as any other plain ADD button in the app. No
 * qty stepper, no customization sheet — this is a quick nudge inside an
 * already-busy checkout flow, not a second item-detail experience; a
 * customer who wants to customize an added suggestion can still tap
 * into it from the cart's own line-item list once it's added, same as
 * any other cart line.
 */
class CartSuggestionAdapter(
    private val onAdd: (SuggestedItem) -> Unit
) : RecyclerView.Adapter<CartSuggestionAdapter.VH>() {

    private val items = mutableListOf<SuggestedItem>()

    fun submit(newItems: List<SuggestedItem>) {
        items.clear()
        items.addAll(newItems)
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val binding = ItemCartSuggestionBinding.inflate(LayoutInflater.from(parent.context), parent, false)
        return VH(binding)
    }

    override fun onBindViewHolder(holder: VH, position: Int) = holder.bind(items[position])

    override fun getItemCount() = items.size

    inner class VH(private val binding: ItemCartSuggestionBinding) :
        RecyclerView.ViewHolder(binding.root) {

        fun bind(item: SuggestedItem) {
            binding.suggestionName.text = item.name
            binding.suggestionPrice.text = UnitLabelFormatter.formatPriceWithUnit(item.price, item.unitType, item.unitQuantity)
            binding.suggestionVegDot.setImageResource(
                if (item.isVeg) R.drawable.dot_veg_fill else R.drawable.dot_nonveg_fill
            )
            if (!item.imageUrl.isNullOrBlank()) {
                binding.suggestionImage.load(ApiClient.baseUrlForStaticFiles(binding.root.context) + item.imageUrl) {
                    placeholder(R.drawable.ic_restaurant)
                    error(R.drawable.ic_restaurant)
                    crossfade(true)
                }
            } else {
                binding.suggestionImage.setImageResource(R.drawable.ic_restaurant)
            }

            binding.root.setOnClickListener { onAdd(item) }
            binding.btnSuggestionAdd.setOnClickListener { onAdd(item) }
        }
    }
}
