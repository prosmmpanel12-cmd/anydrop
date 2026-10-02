package com.anydrop.food.ui.profile

import android.app.AlertDialog
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.LinearLayout
import androidx.appcompat.app.AppCompatActivity
import androidx.appcompat.app.AppCompatDelegate
import com.anydrop.food.R
import com.anydrop.food.data.CartManager
import com.anydrop.food.data.TokenManager
import com.anydrop.food.databinding.ActivityProfileBinding
import com.anydrop.food.databinding.ItemProfileMenuRowBinding
import com.anydrop.food.ui.login.LoginActivity

/**
 * Profile → entry point (step 12d, §2.7). Built LAST, only once every
 * sub-screen it references (AddressBookActivity, OrderHistoryActivity,
 * SavedActivity, FaqsActivity, RateUsDialog, FeedbackActivity) already
 * exists and compiles on its own — see docs/Status.md for why (a first
 * attempt at this file was reverted in an earlier session for skipping
 * that order).
 *
 * Account basics shows email only — TokenManager has no name/phone
 * locally and no `customer/me.php`-style endpoint exists.
 *
 * Icon reuse (no purpose-built icons exist for these rows yet, per
 * Status.md's part 6 note): Address Book → ic_location, Order History →
 * ic_restaurant, Saved → ic_bookmark_filled, Wallet → ic_bolt (item 26
 * §D.15), FAQs → ic_error, Rate Us → ic_star, Feedback → ic_mail,
 * Logout → ic_logout.
 */
class ProfileActivity : AppCompatActivity() {

    private lateinit var binding: ActivityProfileBinding

    private data class MenuRow(
        val iconRes: Int,
        val labelRes: Int,
        val onClick: () -> Unit
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityProfileBinding.inflate(layoutInflater)
        setContentView(binding.root)

        binding.btnBack.setOnClickListener { finish() }

        binding.profileEmail.text = TokenManager(this).getEmail()
            ?: getString(R.string.account_basics_title)

        val rows = listOf(
            MenuRow(R.drawable.ic_location, R.string.menu_address_book) {
                startActivity(Intent(this, AddressBookActivity::class.java))
            },
            MenuRow(R.drawable.ic_restaurant, R.string.menu_order_history) {
                startActivity(Intent(this, OrderHistoryActivity::class.java))
            },
            MenuRow(R.drawable.ic_bookmark_filled, R.string.menu_saved) {
                startActivity(Intent(this, SavedActivity::class.java))
            },
            // item 26 §D.15 — no purpose-built wallet icon exists yet
            // (same gap this file's own header comment already flags for
            // every other row); ic_bolt reused as a "quick pay" stand-in
            // since ic_star is already used two rows down for Rate Us and
            // reusing it here too would read as the same action twice.
            // Revisit if a dedicated ic_wallet drawable ever gets added.
            MenuRow(R.drawable.ic_bolt, R.string.menu_wallet) {
                startActivity(Intent(this, WalletActivity::class.java))
            },
            MenuRow(R.drawable.ic_error, R.string.menu_faqs) {
                startActivity(Intent(this, FaqsActivity::class.java))
            },
            // Item #25 (PENDING_FEATURES_PRIORITY doc) — dark mode.
            // AppCompatDelegate.setDefaultNightMode() persists the
            // choice itself (its own SharedPreferences, separate from
            // TokenManager) and applies instantly across every open
            // Activity, so there's nothing else to wire beyond this
            // row + the picker dialog below.
            MenuRow(R.drawable.ic_theme, R.string.menu_theme) {
                showThemePicker()
            },
            // PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 — no
            // dedicated support/help icon exists in this app's drawable
            // set yet (same gap this file's header comment already
            // flags); ic_phone reused as a "contact support" stand-in,
            // same "reuse an existing icon for now" call ic_bolt made
            // for Wallet above. Revisit if a dedicated icon is added.
            MenuRow(R.drawable.ic_phone, R.string.menu_support) {
                startActivity(Intent(this, SupportTicketsActivity::class.java))
            },
            MenuRow(R.drawable.ic_star, R.string.menu_rate_us) {
                RateUsDialog.show(this)
            },
            MenuRow(R.drawable.ic_mail, R.string.menu_feedback) {
                startActivity(Intent(this, FeedbackActivity::class.java))
            },
            MenuRow(R.drawable.ic_logout, R.string.menu_logout) {
                confirmLogout()
            }
        )

        rows.forEachIndexed { index, row ->
            val rowBinding = ItemProfileMenuRowBinding.inflate(
                layoutInflater, binding.profileMenuContainer, false
            )
            rowBinding.rowIcon.setImageResource(row.iconRes)
            rowBinding.rowLabel.setText(row.labelRes)
            rowBinding.root.setOnClickListener { row.onClick() }
            binding.profileMenuContainer.addView(rowBinding.root)

            if (index < rows.size - 1) {
                binding.profileMenuContainer.addView(dividerView())
            }
        }
    }

    private fun dividerView(): View {
        val heightPx = (1 * resources.displayMetrics.density).toInt().coerceAtLeast(1)
        val divider = View(this)
        divider.layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            heightPx
        )
        divider.setBackgroundColor(getColor(R.color.outline))
        return divider
    }

    private fun confirmLogout() {
        AlertDialog.Builder(this)
            .setTitle(R.string.logout_confirm_title)
            .setMessage(R.string.logout_confirm_message)
            .setPositiveButton(R.string.logout_confirm_positive) { _, _ -> doLogout() }
            .setNegativeButton(R.string.btn_cancel, null)
            .show()
    }

    /** Item #25 — three options map directly onto
     *  AppCompatDelegate's own night-mode constants; MODE_NIGHT_YES/NO
     *  are the explicit overrides, MODE_NIGHT_FOLLOW_SYSTEM restores
     *  following the device setting (this app's implicit default
     *  before this row existed, so picking it back is a genuine "reset"
     *  rather than a fourth option). Selecting one applies immediately —
     *  AppCompatDelegate recreates every open Activity on its own,
     *  no manual recreate() call needed here. */
    private fun showThemePicker() {
        val options = arrayOf(
            getString(R.string.theme_light),
            getString(R.string.theme_dark),
            getString(R.string.theme_system)
        )
        val modes = intArrayOf(
            AppCompatDelegate.MODE_NIGHT_NO,
            AppCompatDelegate.MODE_NIGHT_YES,
            AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM
        )
        val currentIndex = modes.indexOf(AppCompatDelegate.getDefaultNightMode())
            .let { if (it == -1) 2 else it } // unrecognized/default mode reads as "System default"

        AlertDialog.Builder(this)
            .setTitle(R.string.theme_dialog_title)
            .setSingleChoiceItems(options, currentIndex) { dialog, which ->
                AppCompatDelegate.setDefaultNightMode(modes[which])
                dialog.dismiss()
            }
            .setNegativeButton(R.string.btn_cancel, null)
            .show()
    }

    private fun doLogout() {
        TokenManager(this).clear()
        CartManager.clear()
        startActivity(Intent(this, LoginActivity::class.java))
        finish()
    }
}
