package com.anydrop.food.ui.profile

import android.view.LayoutInflater
import android.view.ViewGroup
import androidx.core.content.ContextCompat
import androidx.recyclerview.widget.RecyclerView
import com.anydrop.food.R
import com.anydrop.food.databinding.ItemSupportTicketBinding
import com.anydrop.food.network.SupportTicket

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 —
 * SupportTicketsActivity's "My Tickets" list. Tapping a row opens
 * SupportTicketDetailActivity for that ticket's thread — set via
 * [onClick] rather than baked in here, same "adapter stays dumb, the
 * activity owns navigation" split every other adapter in this app
 * follows (e.g. WalletWithdrawalAdapter deliberately has none since
 * that screen's rows have nowhere to drill into; this one does).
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
                ?: categoryLabel(context, t.category)
            binding.ticketDate.text = formatDate(t.updatedAt)

            val (statusLabel, statusColorRes) = when (t.status) {
                "open" -> context.getString(R.string.ticket_status_open) to R.color.anydrop_primary
                "in_progress" -> context.getString(R.string.ticket_status_in_progress) to R.color.anydrop_primary
                "resolved" -> context.getString(R.string.ticket_status_resolved) to R.color.success_fg
                "closed" -> context.getString(R.string.ticket_status_closed) to R.color.text_secondary
                // Defensive fallback if the status ENUM grows server-side
                // before this screen's next update — same choice
                // WalletWithdrawalAdapter's status handling already made.
                else -> t.status.replaceFirstChar { it.uppercase() } to R.color.text_secondary
            }
            binding.ticketStatus.text = statusLabel
            binding.ticketStatus.backgroundTintList =
                ContextCompat.getColorStateList(context, statusColorRes)

            binding.root.setOnClickListener { onClick(t) }
        }

        private fun categoryLabel(context: android.content.Context, category: String): String {
            // No subject was given at raise time — fall back to a
            // human-readable category, same idea as every other
            // "optional label, else derive one" fallback in this app.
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
