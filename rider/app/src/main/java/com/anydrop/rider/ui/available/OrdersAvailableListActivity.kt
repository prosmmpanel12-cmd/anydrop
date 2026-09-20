package com.anydrop.rider.ui.available

import android.os.Bundle
import android.view.View
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import androidx.recyclerview.widget.LinearLayoutManager
import com.anydrop.rider.R
import com.anydrop.rider.databinding.ActivityOrdersAvailableListBinding
import com.anydrop.rider.network.ApiClient
import com.anydrop.rider.network.AvailableOrderItem
import com.anydrop.rider.network.parseApiError
import com.anydrop.rider.ui.common.InAppNotifier
import kotlinx.coroutines.launch

/**
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #7a (2026-09-13) — the
 * "browse and pick" screen: every `ready` order this rider is
 * currently eligible for (backend already applies COD/radius/
 * multi-order-cap filtering — see orders-available-list.php's own
 * kdoc), shown as a list instead of the sequential single-offer poll
 * HomeFragment already has. Reached from HomeFragment's new
 * btnBrowseAvailableOrders.
 *
 * Accept reuses the existing api.acceptOrder(orderId) — the same
 * endpoint the sequential-offer path already calls — since
 * orders-accept.php's browse-path branch handles this case server-side
 * with no new endpoint needed. On the three 409 codes specific to this
 * path (cod_limit_reached / multi_order_limit_reached / out_of_range,
 * distinct from the sequential path's offer_expired) this shows an
 * inline message and drops just that row rather than treating it as a
 * generic network error — the rest of the list is still valid.
 */
class OrdersAvailableListActivity : AppCompatActivity() {

    private lateinit var binding: ActivityOrdersAvailableListBinding
    private val api by lazy { ApiClient.create(this) }
    private lateinit var adapter: AvailableOrderAdapter

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityOrdersAvailableListBinding.inflate(layoutInflater)
        setContentView(binding.root)

        binding.btnBack.setOnClickListener { finish() }

        adapter = AvailableOrderAdapter(onAccept = { order -> acceptOrder(order) })
        binding.ordersList.layoutManager = LinearLayoutManager(this)
        binding.ordersList.adapter = adapter

        binding.swipeRefresh.setOnRefreshListener { loadOrders() }
    }

    override fun onResume() {
        super.onResume()
        loadOrders()
    }

    private fun loadOrders() {
        lifecycleScope.launch {
            try {
                val response = api.getOrdersAvailableList()
                val orders = if (response.isSuccessful) {
                    response.body()?.data?.orders ?: emptyList()
                } else {
                    emptyList()
                }
                adapter.submit(orders)
                binding.ordersList.visibility = if (orders.isEmpty()) View.GONE else View.VISIBLE
                binding.emptyText.visibility = if (orders.isEmpty()) View.VISIBLE else View.GONE
            } catch (e: Exception) {
                InAppNotifier.show(this@OrdersAvailableListActivity, getString(R.string.error_network), InAppNotifier.Type.ERROR)
            } finally {
                binding.swipeRefresh.isRefreshing = false
            }
        }
    }

    private fun acceptOrder(order: AvailableOrderItem) {
        lifecycleScope.launch {
            try {
                val response = api.acceptOrder(order.orderId)
                if (response.isSuccessful && response.body()?.success == true) {
                    InAppNotifier.show(this@OrdersAvailableListActivity, getString(R.string.dashboard_offer_accepted), InAppNotifier.Type.SUCCESS)
                    finish()
                    return@launch
                }
                val parsed = parseApiError(response.errorBody())
                val message = when (parsed.code) {
                    "cod_limit_reached" -> getString(R.string.error_order_cod_limit_reached)
                    "multi_order_limit_reached" -> getString(R.string.error_order_multi_order_limit_reached)
                    "out_of_range" -> getString(R.string.error_order_out_of_range)
                    else -> getString(R.string.error_order_already_taken)
                }
                InAppNotifier.show(this@OrdersAvailableListActivity, message, InAppNotifier.Type.INFO)
                adapter.removeById(order.orderId)
                if (adapter.itemCount == 0) {
                    binding.ordersList.visibility = View.GONE
                    binding.emptyText.visibility = View.VISIBLE
                }
            } catch (e: Exception) {
                InAppNotifier.show(this@OrdersAvailableListActivity, getString(R.string.error_network), InAppNotifier.Type.ERROR)
            }
        }
    }
}
