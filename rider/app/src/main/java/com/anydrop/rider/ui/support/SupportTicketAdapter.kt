package com.anydrop.rider.ui.support

import android.view.LayoutInflater
import android.view.ViewGroup
import androidx.core.content.ContextCompat
import androidx.recyclerview.widget.RecyclerView
import com.anydrop.rider.R
import com.anydrop.rider.databinding.ItemSupportTicketBinding
import com.anydrop.rider.network.SupportTicket

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 —
 * SupportTicketsActivity's "My Tickets" list. Status pill uses the
 * same setTextColor + backgroundTintList pair-setting RiderPayoutAdapter
 * already does for bg_status_pill.xml (that drawable's own comment: tint
 * is applied programmatically, not baked into the shape).
 */
class SupportTicketAdapter(
    private val onClick: (SupportTicket) -> Unit
) : RecyclerView.Adapter<SupportTicketAdapter.VH>() {

    private val items = mutableListOf<SupportTicket>()

    fun submit(list: List<SupportTicket>) {
        items.clear()
        items.addAll(list)
        notifyDataSetChanged()
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): VH {
        val binding = ItemSupportTicketBinding.inflate(LayoutInflater.from(parent.context), parent, false)
        return VH(binding)
    }

    override fun onBindViewHolder(holder: VH, position: Int) = holder.bind(items[position])

    override fun getItemCount() = items.size

    inner class VH(private val binding: ItemSupportTicketBinding) : RecyclerView.ViewHolder(binding.root) {
        fun bind(t: SupportTicket) {
            val context = binding.root.context

            binding.ticketCode.text = t.ticketCode
            binding.ticketSubject.text = t.subject?.takeIf { it.isNotBlank() }
                ?: categoryLabel(t.category)
            binding.ticketDate.text = formatDate(t.updatedAt)

            val (statusLabel, bgRes, fgRes) = when (t.status) {
                "open" -> Triple(context.getString(R.string.ticket_status_open), R.color.info_bg, R.color.info_fg)
                "in_progress" -> Triple(context.getString(R.string.ticket_status_in_progress), R.color.warning_bg, R.color.warning_fg)
                "resolved" -> Triple(context.getString(R.string.ticket_status_resolved), R.color.success_bg, R.color.success_fg)
                "closed" -> Triple(context.getString(R.string.ticket_status_closed), R.color.status_suspended_bg, R.color.status_suspended_fg)
                else -> Triple(t.status.replaceFirstChar { it.uppercase() }, R.color.status_suspended_bg, R.color.status_suspended_fg)
            }
            binding.ticketStatus.text = statusLabel
            binding.ticketStatus.setTextColor(ContextCompat.getColor(context, fgRes))
            binding.ticketStatus.backgroundTintList = ContextCompat.getColorStateList(context, bgRes)

            binding.root.setOnClickListener { onClick(t) }
        }

        private fun categoryLabel(category: String): String {
            return category.replace('_', ' ').replaceFirstChar { it.uppercase() }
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
