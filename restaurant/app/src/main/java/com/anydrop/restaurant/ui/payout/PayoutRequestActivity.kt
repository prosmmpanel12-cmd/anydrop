package com.anydrop.restaurant.ui.payout

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import com.anydrop.restaurant.R
import com.anydrop.restaurant.databinding.ActivityPayoutRequestBinding
import com.anydrop.restaurant.databinding.ItemPayoutRequestRowBinding
import com.anydrop.restaurant.network.ApiClient
import com.anydrop.restaurant.network.RestaurantPayoutRequestItem
import com.anydrop.restaurant.network.parseApiError
import com.anydrop.restaurant.ui.common.InAppNotifier
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Locale

/**
 * Restaurant Payout Request screen (PENDING_FEATURES_PRIORITY item #26,
 * migration 97). Launched from AccountFragment's "Payout Requests" row,
 * no extras. FREEZE model (app-owner decision, 2026-09-22): the
 * displayed "currently payable" figure is what WOULD be requested right
 * now — once Request Payout is tapped, backend/api/v1/restaurant/payout.php
 * snapshots that amount server-side and it never changes again for that
 * request, even if current_due moves afterward. There is no amount field
 * on this screen's request flow — unlike the rider app's payout form,
 * the restaurant never types an amount or bank details; both are derived
 * server-side (current_due snapshot + the restaurant's already-saved
 * restaurant_bank_details row).
 */
class PayoutRequestActivity : AppCompatActivity() {

    private lateinit var binding: ActivityPayoutRequestBinding
    private val api by lazy { ApiClient.create(this) }

    private val displayDateFormat = SimpleDateFormat("d MMM yyyy", Locale.getDefault())
    private val wireDateFormat = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityPayoutRequestBinding.inflate(layoutInflater)
        setContentView(binding.root)

        binding.btnBack.setOnClickListener { finish() }
        binding.swipeRefresh.setOnRefreshListener { loadStatus() }
        binding.btnRequestPayout.setOnClickListener { confirmAndRequestPayout() }

        loadStatus()
    }

    private fun loadStatus() {
        if (isFinishing) return
        lifecycleScope.launch {
            try {
                val response = api.getPayoutStatus()
                val result = response.body()?.data

                if (response.isSuccessful && result != null) {
                    val eligibility = result.eligibility
                    binding.payableAmountText.text = "₹${"%.2f".format(eligibility.payableAmount)}"

                    val hasOpen = eligibility.hasOpenRequest
                    binding.btnRequestPayout.isEnabled = !hasOpen && eligibility.payableAmount >= eligibility.minimumAmount
                    binding.payoutHintText.visibility = View.VISIBLE
                    binding.payoutHintText.text = when {
                        hasOpen -> getString(R.string.payout_request_error_already_open)
                        eligibility.payableAmount < eligibility.minimumAmount ->
                            "Minimum ₹${"%.0f".format(eligibility.minimumAmount)} to request a payout."
                        else -> ""
                    }
                    if (binding.payoutHintText.text.isBlank()) {
                        binding.payoutHintText.visibility = View.GONE
                    }

                    renderHistory(result.requests)
                } else {
                    InAppNotifier.show(this@PayoutRequestActivity, getString(R.string.payout_request_error_load), InAppNotifier.Type.ERROR)
                }
            } catch (e: Exception) {
                InAppNotifier.show(this@PayoutRequestActivity, getString(R.string.payout_request_error_load), InAppNotifier.Type.ERROR)
            } finally {
                binding.swipeRefresh.isRefreshing = false
            }
        }
    }

    private fun renderHistory(requests: List<RestaurantPayoutRequestItem>) {
        binding.historyContainer.removeAllViews()
        binding.emptyHistoryText.visibility = if (requests.isEmpty()) View.VISIBLE else View.GONE

        val inflater = LayoutInflater.from(this)
        for (item in requests) {
            val rowBinding = ItemPayoutRequestRowBinding.inflate(inflater, binding.historyContainer, false)
            rowBinding.rowAmount.text = "₹${"%.2f".format(item.amount)}"

            val (statusLabel, statusColor) = when (item.status) {
                "completed" -> "Completed" to R.color.success_fg
                "rejected" -> "Rejected" to R.color.error_fg
                "approved" -> "Approved" to R.color.anydrop_primary
                else -> "Requested" to R.color.text_secondary
            }
            rowBinding.rowStatus.text = statusLabel
            rowBinding.rowStatus.setTextColor(getColorCompat(statusColor))

            rowBinding.rowDate.text = "Requested ${formatDate(item.requestedAt)}"

            if (item.status == "rejected" && !item.rejectReason.isNullOrBlank()) {
                rowBinding.rowReason.visibility = View.VISIBLE
                rowBinding.rowReason.text = "Rejected: ${item.rejectReason}"
            } else {
                rowBinding.rowReason.visibility = View.GONE
            }

            binding.historyContainer.addView(rowBinding.root)
        }
    }

    private fun formatDate(raw: String?): String {
        if (raw == null) return "—"
        return try {
            displayDateFormat.format(wireDateFormat.parse(raw)!!)
        } catch (e: Exception) {
            raw
        }
    }

    private fun getColorCompat(colorRes: Int): Int =
        androidx.core.content.ContextCompat.getColor(this, colorRes)

    private fun confirmAndRequestPayout() {
        AlertDialog.Builder(this)
            .setTitle(R.string.payout_request_title)
            .setMessage(R.string.payout_request_freeze_note)
            .setPositiveButton(R.string.payout_request_button) { _, _ -> submitPayoutRequest() }
            .setNegativeButton(android.R.string.cancel, null)
            .show()
    }

    private fun submitPayoutRequest() {
        binding.btnRequestPayout.isEnabled = false
        lifecycleScope.launch {
            try {
                val response = api.requestPayout()
                val result = response.body()?.data

                if (response.isSuccessful && result != null) {
                    InAppNotifier.show(
                        this@PayoutRequestActivity,
                        getString(R.string.payout_request_success, "%.2f".format(result.amount)),
                        InAppNotifier.Type.SUCCESS
                    )
                    loadStatus()
                } else {
                    val parsed = parseApiError(response.errorBody())
                    val message = when (parsed.code) {
                        "nothing_due" -> getString(R.string.payout_request_error_nothing_due)
                        "below_minimum_amount" -> getString(R.string.payout_request_error_below_minimum)
                        "no_bank_details" -> getString(R.string.payout_request_error_no_bank_details)
                        "request_already_open" -> getString(R.string.payout_request_error_already_open)
                        else -> getString(R.string.payout_request_error_generic)
                    }
                    InAppNotifier.show(this@PayoutRequestActivity, message, InAppNotifier.Type.ERROR)
                    loadStatus() // re-sync button state/history regardless of outcome
                }
            } catch (e: Exception) {
                InAppNotifier.show(this@PayoutRequestActivity, getString(R.string.payout_request_error_generic), InAppNotifier.Type.ERROR)
                binding.btnRequestPayout.isEnabled = true
            }
        }
    }
}
