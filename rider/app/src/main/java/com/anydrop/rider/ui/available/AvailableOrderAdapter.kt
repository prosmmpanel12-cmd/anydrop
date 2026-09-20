package com.anydrop.rider.ui.available

import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.recyclerview.widget.RecyclerView
import com.anydrop.rider.R
import com.anydrop.rider.databinding.ItemAvailableOrderBinding
import com.anydrop.rider.network.AvailableOrderItem

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #7a (2026-09-13) —
 * OrdersAvailableListActivity's list. Each row is a full order the
 * rider is already pre-filtered eligible for (see
 * orders-available-list.php's own kdoc); onAccept is the only action —
 * there's no reject/dismiss here, unlike the sequential single-offer
 * card, since browsing away is itself the "reject".
 */
class AvailableOrderAdapter(
    private val onAccept: (AvailableOrderItem) -> Unit
) : RecyclerView.Adapter<AvailableOrderAdapter.VH>() {

    private val items = mutableListOf<AvailableOrderItem>()

    fun submit(list: List<AvailableOrderItem>) {
        items.clear()
        items.addAll(list)
        notifyDataSetChanged()
    }

    /** Drops a single row (e.g. after a 409 on accept) without waiting
     *  for the next full refresh. */
    fun removeById(orderId: Int) {
        val index = items.indexOfFirst { it.orderId == orderId }
        if (index != -1) {
            items.removeAt(index)
            notifyItemRemoved(index)
        }
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val binding = ItemAvailableOrderBinding.inflate(LayoutInflater.from(parent.context), parent, false)
        return VH(binding)
    }

    override fun onBindViewHolder(holder: VH, position: Int) = holder.bind(items[position])

    override fun getItemCount() = items.size

    inner class VH(private val binding: ItemAvailableOrderBinding) : RecyclerView.ViewHolder(binding.root) {
        fun bind(order: AvailableOrderItem) {
            val context = binding.root.context

            binding.orderRestaurant.text = order.restaurantName
            binding.orderAddress.text = order.restaurantAddress

            val distancePart = order.distanceKm?.let { "${it} km \u2022 " } ?: ""
            val paymentPart = if (order.paymentMethod == "cod") {
                "COD \u20b9${order.grandTotal.toInt()}"
            } else {
                "Paid"
            }
            binding.orderMeta.text = "$distancePart${order.itemCount} items \u2022 $paymentPart"

            val earning = order.estimatedEarning
            if (earning != null) {
                binding.orderEarning.visibility = View.VISIBLE
                binding.orderEarning.text = context.getString(
                    R.string.dashboard_offer_earning_format, earning.toInt().toString()
                )
            } else {
                binding.orderEarning.visibility = View.GONE
            }

            binding.btnAccept.setOnClickListener { onAccept(order) }
        }
    }
}
