package com.anydrop.food.ui.profile

import android.view.LayoutInflater
import android.view.ViewGroup
import androidx.recyclerview.widget.RecyclerView
import com.anydrop.food.databinding.ItemTicketMessageBinding
import com.anydrop.food.network.SupportTicketMessage

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 —
 * SupportTicketDetailActivity's message thread. `myRaiserType` lets
 * this label the caller's own messages "You" instead of a generic
 * "Customer"/"Restaurant"/"Rider" label — the raiser reading their own
 * ticket already knows which one they are.
 */
class TicketMessageAdapter(
    private val myRaiserType: String
) : RecyclerView.Adapter<TicketMessageAdapter.VH>() {

    private val items = mutableListOf<SupportTicketMessage>()

    fun submit(list: List<SupportTicketMessage>) {
        items.clear()
        items.addAll(list)
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val binding = ItemTicketMessageBinding.inflate(LayoutInflater.from(parent.context), parent, false)
        return VH(binding)
    }

    override fun onBindViewHolder(holder: VH, position: Int) = holder.bind(items[position])

    override fun getItemCount() = items.size

    inner class VH(private val binding: ItemTicketMessageBinding) : RecyclerView.ViewHolder(binding.root) {
        fun bind(m: SupportTicketMessage) {
            binding.senderLabel.text = when {
                m.senderType == myRaiserType -> "You"
                m.senderType == "admin" -> "Support Team"
                m.senderType == "system" -> "System"
                else -> m.senderType.replaceFirstChar { it.uppercase() }
            }
            binding.messageText.text = m.message
            binding.messageDate.text = formatDate(m.createdAt)
        }

        private fun formatDate(raw: String): String {
            return try {
                val input = java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ss", java.util.Locale.US)
                val output = java.text.SimpleDateFormat("d MMM, h:mm a", java.util.Locale.US)
                val date = input.parse(raw)
                if (date != null) output.format(date) else raw
            } catch (e: Exception) {
                raw
            }
        }
    }
}
