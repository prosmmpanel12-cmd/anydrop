package com.anydrop.food.ui.profile

import android.os.Bundle
import android.view.View
import android.widget.ArrayAdapter
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import com.anydrop.food.databinding.ActivityRaiseSupportTicketBinding
import com.anydrop.food.network.ApiClient
import com.anydrop.food.network.ApiErrorParser
import com.anydrop.food.network.RaiseTicketBody
import com.anydrop.food.ui.common.InAppNotifier
import kotlinx.coroutines.launch

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 — "Raise a Ticket"
 * form, backed by the new customer/support-tickets.php (POST) built
 * this session. Reachable from SupportTicketsActivity's FAB.
 *
 * Category list/values below are a literal copy of the ENUM
 * backend/sql/52_migration_support_ticket_system.sql defines and
 * lib/support.php's create_ticket() validates against — kept as a
 * plain hardcoded list rather than fetched from the server since it's
 * a fixed schema ENUM, not app_settings-configurable data (same
 * "hardcode a genuinely fixed ENUM, don't over-engineer a fetch for
 * it" call this app already makes for payment_method's upi/cod choice
 * elsewhere).
 */
class RaiseSupportTicketActivity : AppCompatActivity() {

    private lateinit var binding: ActivityRaiseSupportTicketBinding
    private val api by lazy { ApiClient.create(this) }

    // value -> display label, in the same order as the migration's ENUM
    private val categories = listOf(
        "order_issue" to "Order issue",
        "missing_item" to "Missing item",
        "wrong_item" to "Wrong item",
        "food_quality" to "Food quality",
        "delivery_issue" to "Delivery issue",
        "payment_issue" to "Payment issue",
        "refund_issue" to "Refund issue",
        "account_issue" to "Account issue",
        "coupon_issue" to "Coupon issue",
        "general_issue" to "Something else"
    )
    private var selectedCategory: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityRaiseSupportTicketBinding.inflate(layoutInflater)
        setContentView(binding.root)

        binding.btnBack.setOnClickListener { finish() }

        val adapter = ArrayAdapter(this, android.R.layout.simple_list_item_1, categories.map { it.second })
        binding.categoryInput.setAdapter(adapter)
        binding.categoryInput.setOnItemClickListener { _, _, position, _ ->
            selectedCategory = categories[position].first
            binding.categoryLayout.error = null
        }

        binding.btnSubmitTicket.setOnClickListener { onSubmit() }
    }

    private fun onSubmit() {
        val description = binding.descriptionInput.text?.toString()?.trim().orEmpty()
        val subject = binding.subjectInput.text?.toString()?.trim().orEmpty()
        val orderIdText = binding.orderIdInput.text?.toString()?.trim().orEmpty()

        var hasError = false

        if (selectedCategory == null) {
            binding.categoryLayout.error = "Choose a category"
            hasError = true
        } else {
            binding.categoryLayout.error = null
        }

        if (description.isEmpty()) {
            binding.descriptionLayout.error = "Describe the issue"
            hasError = true
        } else {
            binding.descriptionLayout.error = null
        }

        val orderId = if (orderIdText.isNotEmpty()) orderIdText.toIntOrNull() else null
        if (orderIdText.isNotEmpty() && orderId == null) {
            binding.orderIdLayout.error = "Enter a valid order number"
            hasError = true
        } else {
            binding.orderIdLayout.error = null
        }

        if (hasError) return

        setLoading(true)
        lifecycleScope.launch {
            try {
                val response = api.raiseSupportTicket(
                    RaiseTicketBody(
                        category = selectedCategory!!,
                        description = description,
                        orderId = orderId,
                        subject = subject.ifEmpty { null }
                    )
                )
                setLoading(false)
                val body = response.body()
                if (response.isSuccessful && body?.success == true) {
                    InAppNotifier.show(
                        this@RaiseSupportTicketActivity,
                        "Ticket raised — ${body.data?.ticketCode ?: ""}",
                        InAppNotifier.Type.SUCCESS
                    )
                    finish()
                } else {
                    val err = ApiErrorParser.parse(response)
                    val message = when (err.code) {
                        "order_not_found" -> "That order number doesn't belong to you"
                        "invalid_category" -> "Choose a valid category"
                        "description_required" -> "Describe the issue"
                        else -> err.code ?: "Couldn't raise the ticket. Try again."
                    }
                    InAppNotifier.show(this@RaiseSupportTicketActivity, message, InAppNotifier.Type.ERROR)
                }
            } catch (e: Exception) {
                setLoading(false)
                InAppNotifier.show(
                    this@RaiseSupportTicketActivity,
                    "Couldn't reach the server. Is the backend running?",
                    InAppNotifier.Type.ERROR
                )
            }
        }
    }

    private fun setLoading(loading: Boolean) {
        binding.submitProgress.visibility = if (loading) View.VISIBLE else View.GONE
        binding.btnSubmitTicket.isEnabled = !loading
    }
}
