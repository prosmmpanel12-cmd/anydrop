package com.anydrop.rider.ui.home

import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.recyclerview.widget.RecyclerView
import com.anydrop.rider.R
import com.anydrop.rider.databinding.ItemCurrentOrderBinding
import com.anydrop.rider.network.CurrentOrder

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #7 (2026-09-13) —
 * HomeFragment's active-deliveries list. Binds `item_current_order.xml`
 * (fragment_home.xml's old single static `currentOrderCard` block,
 * extracted unchanged visually — see that layout's own header comment)
 * for each order returned by the now-list-shaped orders-current.php.
 *
 * Per-row callbacks mirror exactly what HomeFragment's single-card
 * click listeners used to do directly against its one `activeOrder`
 * field — the handler functions themselves
 * (markPickedUp/deliverOrder/showPickupOtpDialog/showDeliveryOtpDialog)
 * didn't change, only what supplies the `CurrentOrder` they act on.
 */
class CurrentOrderAdapter(
    private val onViewDetail: (CurrentOrder) -> Unit,
    private val onMarkPickedUp: (CurrentOrder) -> Unit,
    private val onMarkDelivered: (CurrentOrder) -> Unit
) : RecyclerView.Adapter<CurrentOrderAdapter.VH>() {

    private val items = mutableListOf<CurrentOrder>()

    fun submit(list: List<CurrentOrder>) {
        items.clear()
        items.addAll(list)
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val binding = ItemCurrentOrderBinding.inflate(LayoutInflater.from(parent.context), parent, false)
        return VH(binding)
    }

    override fun onBindViewHolder(holder: VH, position: Int) = holder.bind(items[position])

    override fun getItemCount() = items.size

    inner class VH(private val binding: ItemCurrentOrderBinding) : RecyclerView.ViewHolder(binding.root) {
        fun bind(order: CurrentOrder) {
            val context = binding.root.context

            binding.orderStatusPill.text = when (order.status) {
                "picked_up" -> context.getString(R.string.status_picked_up)
                "out_for_delivery" -> context.getString(R.string.status_out_for_delivery)
                else -> context.getString(R.string.status_rider_assigned)
            }
            binding.orderRestaurant.text = order.restaurantName
            // Same inline-format convention HomeFragment's old single-card
            // renderCurrentOrder() used (no string-resource templates for
            // these two lines anywhere in this codebase) — kept identical
            // here rather than introducing new string resources mid-port.
            binding.orderAddress.text = order.deliveryAddress?.let {
                "Deliver to: $it"
            } ?: order.restaurantAddress
            val paymentLabel = if (order.paymentMethod == "cod") "COD ₹${order.grandTotal.toInt()}" else "Paid"
            binding.orderMeta.text = "Order #${order.orderCode} • $paymentLabel"

            binding.btnViewOrderDetail.setOnClickListener { onViewDetail(order) }

            binding.btnMarkPickedUp.visibility =
                if (order.status == "rider_assigned") View.VISIBLE else View.GONE
            binding.btnMarkPickedUp.setOnClickListener { onMarkPickedUp(order) }

            binding.btnMarkDelivered.visibility =
                if (order.status == "out_for_delivery") View.VISIBLE else View.GONE
            binding.btnMarkDelivered.setOnClickListener { onMarkDelivered(order) }
        }
    }
}
