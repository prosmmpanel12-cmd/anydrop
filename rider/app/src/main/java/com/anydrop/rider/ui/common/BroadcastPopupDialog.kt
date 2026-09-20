package com.anydrop.rider.ui.common

import android.app.Dialog
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.view.View
import androidx.fragment.app.DialogFragment
import coil.load
import com.anydrop.rider.databinding.DialogBroadcastPopupBinding
import com.anydrop.rider.network.BroadcastPopup
import com.google.android.material.dialog.MaterialAlertDialogBuilder

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #6 — in-app broadcast
 * popup, rider side. Same DialogFragment + MaterialAlertDialogBuilder
 * shape as the Customer/Restaurant apps' equivalent, cancelable (tap-
 * outside/back dismiss both fine here — see the Customer app's
 * equivalent for the full rationale).
 *
 * Caller (RiderDashboardActivity) is responsible for the actual
 * "should this show" decision (comparing [BroadcastPopup.id] against
 * TokenManager.getLastSeenBroadcastId()) and for persisting the new
 * "seen" id — this class only renders whatever it's given and reports
 * dismissal back, it holds no fetch/dedup logic itself.
 */
class BroadcastPopupDialog : DialogFragment() {

    private var broadcast: BroadcastPopup? = null

    companion object {
        fun newInstance(broadcast: BroadcastPopup): BroadcastPopupDialog {
            val f = BroadcastPopupDialog()
            f.broadcast = broadcast
            return f
        }
    }

    override fun onCreateDialog(savedInstanceState: Bundle?): Dialog {
        val binding = DialogBroadcastPopupBinding.inflate(layoutInflater)
        val item = broadcast

        if (item != null) {
            binding.popupTitle.text = item.title
            if (item.body.isNullOrBlank()) {
                binding.popupBody.visibility = View.GONE
            } else {
                binding.popupBody.text = item.body
            }

            val hasImage = !item.imageUrl.isNullOrBlank()
            binding.imageContainer.visibility = if (hasImage) View.VISIBLE else View.GONE
            binding.noImageHeaderRow.visibility = if (hasImage) View.GONE else View.VISIBLE
            if (hasImage) {
                binding.popupImage.load(item.imageUrl)
            }

            val validatedLink = item.linkUrl?.trim()?.takeIf {
                it.isNotEmpty() && (it.startsWith("http://") || it.startsWith("https://"))
            }
            if (validatedLink != null) {
                binding.btnLearnMore.visibility = View.VISIBLE
                binding.btnLearnMore.setOnClickListener {
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(validatedLink)))
                    dismiss()
                }
            } else {
                binding.btnLearnMore.visibility = View.GONE
            }

            binding.btnClose.setOnClickListener { dismiss() }
            binding.btnCloseNoImage.setOnClickListener { dismiss() }
        }

        return MaterialAlertDialogBuilder(requireContext())
            .setView(binding.root)
            .setCancelable(true)
            .create()
    }
}
