package com.anydrop.food.ui.profile

import android.os.Bundle
import android.view.View
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import androidx.recyclerview.widget.LinearLayoutManager
import com.anydrop.food.databinding.ActivitySupportTicketDetailBinding
import com.anydrop.food.network.ApiClient
import com.anydrop.food.network.ApiErrorParser
import com.anydrop.food.network.ReplyTicketBody
import com.anydrop.food.network.SupportTicketDetail
import com.anydrop.food.ui.common.InAppNotifier
import kotlinx.coroutines.launch

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 — ticket thread,
 * backed by the new customer/support-ticket-detail.php built this
 * session. Reachable by tapping a row in SupportTicketsActivity.
 *
 * The reply row is hidden (View.GONE, not just disabled) once the
 * ticket is resolved/closed, matching the backend's own
 * `ticket_closed` rejection for a reply attempt at that point
 * (support-ticket-detail.php's kdoc) — the closed-state message
 * explains why rather than leaving a dead input box on screen.
 */
class SupportTicketDetailActivity : AppCompatActivity() {

    companion object {
        const val EXTRA_TICKET_ID = "extra_ticket_id"
    }

    private lateinit var binding: ActivitySupportTicketDetailBinding
    private val api by lazy { ApiClient.create(this) }
    private lateinit var adapter: TicketMessageAdapter
    private var ticketId: Int = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivitySupportTicketDetailBinding.inflate(layoutInflater)
        setContentView(binding.root)

        ticketId = intent.getIntExtra(EXTRA_TICKET_ID, 0)
        if (ticketId <= 0) {
            finish()
            return
        }

        binding.btnBack.setOnClickListener { finish() }

        adapter = TicketMessageAdapter(myRaiserType = "customer")
        binding.messagesList.layoutManager = LinearLayoutManager(this)
        binding.messagesList.adapter = adapter

        binding.btnSendReply.setOnClickListener { onSendReply() }

        loadTicket()
    }

    private fun loadTicket() {
        lifecycleScope.launch {
            try {
                val ticket = api.getSupportTicketDetail(ticketId).body()?.data?.ticket
                if (ticket == null) {
                    InAppNotifier.show(this@SupportTicketDetailActivity, "Ticket not found", InAppNotifier.Type.ERROR)
                    finish()
                    return@launch
                }
                bindTicket(ticket)
            } catch (e: Exception) {
                InAppNotifier.show(
                    this@SupportTicketDetailActivity,
                    "Couldn't reach the server. Is the backend running?",
                    InAppNotifier.Type.ERROR
                )
            }
        }
    }

    private fun bindTicket(ticket: SupportTicketDetail) {
        binding.ticketCodeText.text = ticket.ticketCode
        val categoryLabel = ticket.category.replace('_', ' ').replaceFirstChar { it.uppercase() }
        val statusLabel = ticket.status.replace('_', ' ').replaceFirstChar { it.uppercase() }
        binding.ticketMetaText.text = "$categoryLabel · $statusLabel"

        adapter.submit(ticket.messages)
        binding.messagesList.scrollToPosition(maxOf(0, ticket.messages.size - 1))

        val isClosed = ticket.status == "resolved" || ticket.status == "closed"
        binding.replyRow.visibility = if (isClosed) View.GONE else View.VISIBLE
        binding.ticketClosedText.visibility = if (isClosed) View.VISIBLE else View.GONE
        if (isClosed) {
            binding.ticketClosedText.text = if (ticket.status == "resolved") {
                "This ticket is resolved. Raise a new ticket if the issue continues."
            } else {
                "This ticket is closed."
            }
        }
    }

    private fun onSendReply() {
        val message = binding.replyInput.text?.toString()?.trim().orEmpty()
        if (message.isEmpty()) {
            binding.replyLayout.error = "Type a message"
            return
        }
        binding.replyLayout.error = null

        binding.btnSendReply.isEnabled = false
        lifecycleScope.launch {
            try {
                val response = api.replySupportTicket(ReplyTicketBody(ticketId = ticketId, message = message))
                binding.btnSendReply.isEnabled = true
                val body = response.body()
                if (response.isSuccessful && body?.success == true) {
                    binding.replyInput.text?.clear()
                    loadTicket()
                } else {
                    val err = ApiErrorParser.parse(response)
                    val errMessage = when (err.code) {
                        "ticket_closed" -> "This ticket is already closed"
                        else -> err.code ?: "Couldn't send the reply. Try again."
                    }
                    InAppNotifier.show(this@SupportTicketDetailActivity, errMessage, InAppNotifier.Type.ERROR)
                }
            } catch (e: Exception) {
                binding.btnSendReply.isEnabled = true
                InAppNotifier.show(
                    this@SupportTicketDetailActivity,
                    "Couldn't reach the server. Is the backend running?",
                    InAppNotifier.Type.ERROR
                )
            }
        }
    }
}
