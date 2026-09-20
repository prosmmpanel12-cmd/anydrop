package com.anydrop.food.ui.profile

import android.content.Intent
import android.os.Bundle
import android.view.View
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import androidx.recyclerview.widget.LinearLayoutManager
import com.anydrop.food.databinding.ActivitySupportTicketsBinding
import com.anydrop.food.network.ApiClient
import com.anydrop.food.network.SupportTicket
import com.anydrop.food.ui.common.InAppNotifier
import kotlinx.coroutines.launch

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 — Customer app's
 * "My Tickets" entry point, backed by the new customer/support-tickets.php
 * (list) built this session. Reachable from ProfileActivity's menu (Help
 * & Support row). FAB opens RaiseSupportTicketActivity; tapping a row
 * opens SupportTicketDetailActivity for that ticket's thread — same
 * "list screen, FAB to add, tap a row to drill in" shape
 * OrderHistoryActivity/SavedActivity already use elsewhere in this app.
 *
 * Refreshes on every onResume() (not just first load) so returning from
 * either RaiseSupportTicketActivity (new ticket just created) or
 * SupportTicketDetailActivity (may have changed status) always shows
 * the current list, not a stale one from before the user navigated away.
 */
class SupportTicketsActivity : AppCompatActivity() {

    private lateinit var binding: ActivitySupportTicketsBinding
    private val api by lazy { ApiClient.create(this) }
    private lateinit var adapter: SupportTicketAdapter

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivitySupportTicketsBinding.inflate(layoutInflater)
        setContentView(binding.root)

        binding.btnBack.setOnClickListener { finish() }

        adapter = SupportTicketAdapter(onClick = { ticket -> openDetail(ticket) })
        binding.ticketsList.layoutManager = LinearLayoutManager(this)
        binding.ticketsList.adapter = adapter

        binding.swipeRefresh.setOnRefreshListener { loadTickets() }
        binding.btnRaiseTicket.setOnClickListener {
            startActivity(Intent(this, RaiseSupportTicketActivity::class.java))
        }
    }

    override fun onResume() {
        super.onResume()
        loadTickets()
    }

    private fun openDetail(ticket: SupportTicket) {
        val intent = Intent(this, SupportTicketDetailActivity::class.java)
        intent.putExtra(SupportTicketDetailActivity.EXTRA_TICKET_ID, ticket.id)
        startActivity(intent)
    }

    private fun loadTickets() {
        lifecycleScope.launch {
            try {
                val tickets = api.getSupportTickets().body()?.data?.tickets ?: emptyList()
                adapter.submit(tickets)
                binding.ticketsList.visibility = if (tickets.isEmpty()) View.GONE else View.VISIBLE
                binding.emptyText.visibility = if (tickets.isEmpty()) View.VISIBLE else View.GONE
            } catch (e: Exception) {
                InAppNotifier.show(
                    this@SupportTicketsActivity,
                    "Couldn't reach the server. Is the backend running?",
                    InAppNotifier.Type.ERROR
                )
            } finally {
                binding.swipeRefresh.isRefreshing = false
            }
        }
    }
}
