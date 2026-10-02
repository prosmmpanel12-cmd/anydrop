package com.anydrop.rider.network

import com.google.gson.annotations.SerializedName

/** Standard envelope every Anydrop API endpoint responds with. */
data class ApiResponse<T>(
    val success: Boolean,
    val data: T?,
    val error: String?
)

// ---- Auth (backend/api/v1/auth/rider-*.php, docs 79-82) ----

data class RequestOtpBody(val email: String)

data class RequestOtpResult(
    val message: String,
    @SerializedName("debug_otp") val debugOtp: String? = null
)

data class VerifyOtpBody(val email: String, val otp: String)

/**
 * Mirrors rider-verify-otp.php exactly. This single call does double duty:
 * - New email -> accountExists=false, app routes to SignupActivity.
 * - Existing rider -> accountExists=true, token+rider+status are already
 *   here — this IS login, no separate call needed.
 */
data class VerifyOtpResult(
    val verified: Boolean,
    val email: String,
    @SerializedName("account_exists") val accountExists: Boolean,
    val rider: RiderProfile? = null,
    val token: String? = null,
    val status: String? = null
)

data class SignupBody(
    val name: String,
    val email: String,
    val mobile: String,
    @SerializedName("service_area_id") val serviceAreaId: Int? = null,
    val latitude: Double? = null,
    val longitude: Double? = null,
    // Deliberately NOT sent from the signup form (app owner decision,
    // 2026-09-01) — vehicle_type/vehicle_number are collected later in
    // the post-approval "Complete Profile" step, not here. The backend
    // field exists and accepts these, they're just never populated from
    // this screen.
    @SerializedName("vehicle_type") val vehicleType: String? = null,
    @SerializedName("vehicle_number") val vehicleNumber: String? = null
)

data class SignupResult(
    val rider: RiderProfile,
    val status: String,
    @SerializedName("area_resolved") val areaResolved: Boolean = false,
    val area: ResolvedArea? = null,
    val token: String? = null
)

data class ResolvedArea(
    val id: Int,
    val name: String,
    val level: String
)

data class RiderProfile(
    val id: Int,
    val name: String,
    val email: String?,
    val mobile: String?,
    val status: String,
    @SerializedName("rejection_reason") val rejectionReason: String? = null
)

// ---- rider/me (backend/api/v1/rider/me.php) ----

/**
 * Response from GET /api/v1/rider/me — used by ApplicationStatusActivity's
 * Refresh button to re-check current status without forcing a full logout
 * + OTP re-login. Includes the service area name so the status screen
 * can show it as a confirmation of where the rider signed up.
 */
data class RiderMeResult(
    val rider: RiderMeProfile,
    val status: String
)

data class RiderMeProfile(
    val id: Int,
    val name: String,
    val email: String,
    val mobile: String?,
    val status: String,
    @SerializedName("rejection_reason") val rejectionReason: String? = null,
    @SerializedName("service_area_id") val serviceAreaId: Int? = null,
    @SerializedName("service_area_name") val serviceAreaName: String? = null,
    @SerializedName("created_at") val createdAt: String? = null,
    // Phase 3 (doc 83) additions — additive only, everything above is unchanged.
    @SerializedName("is_online") val isOnline: Boolean = false,
    @SerializedName("vehicle_type") val vehicleType: String? = null,
    @SerializedName("vehicle_number") val vehicleNumber: String? = null,
    // Migration 75 (deep-plan §22, Rider Documents) additions — additive only.
    @SerializedName("documents_status") val documentsStatus: String = "not_submitted",
    @SerializedName("documents_reject_reason") val documentsRejectReason: String? = null,
    @SerializedName("profile_photo_url") val profilePhotoUrl: String? = null,
    // Deep Plan Phase 4 (2026-09-09) — area-wise COD cash-hold limit.
    // codBlocked mirrors exactly what lib/dispatch.php's
    // find_eligible_riders() enforces server-side; the app only ever
    // reflects it, never re-derives it from codCashHeld/codLimit itself.
    @SerializedName("cod_cash_held") val codCashHeld: Double = 0.0,
    @SerializedName("cod_limit") val codLimit: Double = 0.0,
    @SerializedName("cod_blocked") val codBlocked: Boolean = false
)

// ---- Rider documents (deep-plan §22, migration 75) ----

/** Response from GET /api/v1/rider/documents-get.php. documentsStatus is
 *  one of "not_submitted" | "pending" | "verified" | "rejected" — see
 *  migration 75's own header for why this is a 4-state enum distinct
 *  from the rider's account-level `status`. hasIdDoc/hasVehicleDoc are
 *  presence flags, not URLs — see that endpoint's own kdoc for why the
 *  raw filenames are never sent to the client; SubmitDocumentsActivity
 *  fetches the actual bytes via documents-view.php when it needs to
 *  show a "here's what you submitted" preview. */
data class RiderDocumentsResult(
    @SerializedName("documents_status") val documentsStatus: String,
    @SerializedName("documents_reject_reason") val documentsRejectReason: String?,
    @SerializedName("has_id_doc") val hasIdDoc: Boolean,
    @SerializedName("has_vehicle_doc") val hasVehicleDoc: Boolean,
    @SerializedName("profile_photo_url") val profilePhotoUrl: String?,
    @SerializedName("vehicle_type") val vehicleType: String?,
    @SerializedName("vehicle_number") val vehicleNumber: String?
)

/** Response from POST /api/v1/rider/documents-upload.php (multipart —
 *  see ApiService.uploadRiderDocuments()'s own kdoc for the actual
 *  call shape; this is just the JSON body that comes back). */
data class RiderDocumentsUploadResult(
    @SerializedName("documents_status") val documentsStatus: String,
    @SerializedName("profile_photo_url") val profilePhotoUrl: String?
)

// ---- Phase 3: dashboard online toggle + location ping (doc 83) ----

data class OnlineStatusBody(val online: Boolean)

data class OnlineStatusResult(@SerializedName("is_online") val isOnline: Boolean)

/** orderId is optional — omit (null) for the plain online-toggle ping.
 *  Pass it during an active delivery (deep-plan §12-13, Phase 3 R4) so
 *  the backend also writes a `rider_locations` audit row on top of the
 *  usual `riders.last_lat/last_lng` cache update; see location.php's
 *  own kdoc for why a bad/foreign/stale orderId here is always a
 *  silent no-op server-side, never a client-visible error. */
data class LocationBody(
    val lat: Double,
    val lng: Double,
    @SerializedName("order_id") val orderId: Int? = null,
    @SerializedName("speed_kmh") val speedKmh: Double? = null
)

/** Generic {"ok": true} shape — used by endpoints with nothing else to return. */
data class OkResult(val ok: Boolean)

// ---- Phase 3 R3: assignment engine (doc 85) ----

data class OfferResult(val offer: Offer?)

data class Offer(
    @SerializedName("assignment_id") val assignmentId: Int,
    @SerializedName("order_id") val orderId: Int,
    @SerializedName("order_code") val orderCode: String,
    @SerializedName("restaurant_name") val restaurantName: String,
    @SerializedName("restaurant_address") val restaurantAddress: String?,
    @SerializedName("distance_km") val distanceKm: Double?,
    @SerializedName("payment_method") val paymentMethod: String,
    @SerializedName("grand_total") val grandTotal: Double,
    @SerializedName("item_count") val itemCount: Int,
    @SerializedName("expires_at") val expiresAt: String,
    @SerializedName("expires_in_seconds") val expiresInSeconds: Int,
    // App-owner ask, 2026-09-11 — what the rider would earn for THIS
    // delivery, shown before they accept/reject. Computed server-side
    // by calculate_rider_earning() (same function that fires at actual
    // delivery time), so this is always the real number, never a
    // client-side guess. Nullable only as a defensive default against
    // an older cached response shape — orders-available.php always
    // sends it now.
    @SerializedName("estimated_earning") val estimatedEarning: Double? = null
)

// PENDING_FEATURES_PRIORITY_2026-09-12.md item #7 (2026-09-13) — was
// `data class CurrentOrderResult(val order: CurrentOrder?)`, a single
// nullable order. Now that a rider can hold up to
// `rider_max_active_orders` concurrent orders (item #7b), orders-
// current.php returns a list instead — see that file's own kdoc.
data class CurrentOrdersResult(val orders: List<CurrentOrder> = emptyList())

data class CurrentOrder(
    val id: Int,
    @SerializedName("order_code") val orderCode: String,
    val status: String,
    @SerializedName("restaurant_name") val restaurantName: String,
    @SerializedName("restaurant_address") val restaurantAddress: String?,
    @SerializedName("delivery_address") val deliveryAddress: String?,
    @SerializedName("delivery_lat") val deliveryLat: Double?,
    @SerializedName("delivery_lng") val deliveryLng: Double?,
    @SerializedName("delivery_instructions") val deliveryInstructions: String?,
    @SerializedName("payment_method") val paymentMethod: String,
    @SerializedName("grand_total") val grandTotal: Double,
    @SerializedName("item_count") val itemCount: Int,
    @SerializedName("delivery_otp_required") val deliveryOtpRequired: Boolean,
    @SerializedName("accepted_at") val acceptedAt: String?
)

data class AcceptOrderResult(@SerializedName("order_id") val orderId: Int, val status: String)

data class RejectOrderBody(val reason: String? = null)

// PENDING_FEATURES_PRIORITY_2026-09-12.md item #7a (2026-09-13) —
// "browse and pick" list, backed by the new orders-available-list.php.
// Deliberately a separate model from Offer above, not a reuse of it:
// an Offer is tied to a specific assignment_id/expires_in_seconds (the
// system picked this rider for it, with a countdown to respond), while
// an AvailableOrderItem is just a ready order this rider is currently
// eligible for — no assignment row exists yet, no countdown, and
// accepting it goes through orders-accept.php's new browse-path branch
// (see that file's own kdoc) rather than the sequential-offer path.
data class OrdersAvailableListResult(val orders: List<AvailableOrderItem> = emptyList())

data class AvailableOrderItem(
    @SerializedName("order_id") val orderId: Int,
    @SerializedName("order_code") val orderCode: String,
    @SerializedName("restaurant_name") val restaurantName: String,
    @SerializedName("restaurant_address") val restaurantAddress: String?,
    @SerializedName("distance_km") val distanceKm: Double?,
    @SerializedName("payment_method") val paymentMethod: String,
    @SerializedName("grand_total") val grandTotal: Double,
    @SerializedName("item_count") val itemCount: Int,
    @SerializedName("estimated_earning") val estimatedEarning: Double? = null
)

// Rider Order Detail (deep-plan §9). Deliberately a separate model from
// CurrentOrder above, not an extension of it — CurrentOrder backs the
// dashboard's compact card and orders-current.php intentionally omits
// fields (restaurant lat/lng, phones, customer name, distance, cost
// breakdown) that this dedicated detail screen needs. Two backend
// endpoints, two models, matching each response shape exactly rather
// than forcing one bloated model to serve both screens.
data class OrderDetailResult(val order: OrderDetail?)

data class OrderDetail(
    val id: Int,
    @SerializedName("order_code") val orderCode: String,
    val status: String,
    @SerializedName("restaurant_name") val restaurantName: String,
    @SerializedName("restaurant_address") val restaurantAddress: String?,
    @SerializedName("restaurant_lat") val restaurantLat: Double?,
    @SerializedName("restaurant_lng") val restaurantLng: Double?,
    @SerializedName("restaurant_phone") val restaurantPhone: String?,
    @SerializedName("customer_name") val customerName: String?,
    @SerializedName("customer_phone") val customerPhone: String?,
    @SerializedName("delivery_address") val deliveryAddress: String?,
    @SerializedName("house_flat_no") val houseFlatNo: String?,
    val floor: String?,
    val landmark: String?,
    @SerializedName("receiver_name") val receiverName: String?,
    @SerializedName("receiver_phone") val receiverPhone: String?,
    @SerializedName("address_photo_url") val addressPhotoUrl: String?,
    @SerializedName("delivery_lat") val deliveryLat: Double?,
    @SerializedName("delivery_lng") val deliveryLng: Double?,
    @SerializedName("delivery_instructions") val deliveryInstructions: String?,
    @SerializedName("item_count") val itemCount: Int,
    @SerializedName("item_total") val itemTotal: Double,
    @SerializedName("delivery_charge") val deliveryCharge: Double,
    @SerializedName("grand_total") val grandTotal: Double,
    @SerializedName("payment_method") val paymentMethod: String,
    @SerializedName("cod_amount") val codAmount: Double?,
    @SerializedName("distance_km") val distanceKm: Double?,
    @SerializedName("delivery_otp_required") val deliveryOtpRequired: Boolean,
    @SerializedName("accepted_at") val acceptedAt: String?
)

// ---- Pickup / drop-off flow (this session — deep-plan §9-16) ----

data class PickupOrderResult(@SerializedName("order_id") val orderId: Int, val status: String)

/** Migration 83 (2026-09-11) — pickup_otp is always required (no
 *  "otp not applicable" case like delivery's, see that migration's own
 *  comment), so unlike DeliverOrderBody there's no legal empty-string path. */
data class PickupOrderBody(val otp: String)

/** otp is "" when the current order's deliveryOtpRequired is false —
 *  the backend ignores it entirely in that case (see orders-deliver.php kdoc). */
data class DeliverOrderBody(val otp: String)

/** Rider-chosen delivery/pickup OTP resend channel (2026-09-20 app-owner
 *  ask): "email" or "notification". Omit (send null) for the original
 *  both-at-once behavior — kept only for source compatibility, the app's
 *  own resend dialog always sends one of the two explicit values now. */
data class ResendOtpBody(val channel: String? = null)

data class DeliverOrderResult(
    @SerializedName("order_id") val orderId: Int,
    val status: String,
    // Nullable/defaulted: older cached responses or a mid-rollout server
    // without migration 73 applied yet still deserialize fine.
    @SerializedName("earning_amount") val earningAmount: Double? = null
)

// ---- Rider earnings (deep-plan §19-20, migration 73) ----

data class EarningsSummaryResult(
    @SerializedName("today_total") val todayTotal: Double,
    val balance: Double,
    @SerializedName("share_percent") val sharePercent: Double,
    // Deep-plan §17-18 — cash the rider is currently holding from COD
    // deliveries (owed TO the platform, opposite direction from
    // `balance`) and the admin-configurable ceiling before new COD
    // assignments get blocked server-side (dispatch.php). Kept as two
    // separate fields rather than a single "percent used" number so
    // EarningsActivity can show both the raw rupee amount and compute
    // its own warning threshold.
    @SerializedName("cod_cash_held") val codCashHeld: Double = 0.0,
    @SerializedName("cod_settlement_limit") val codSettlementLimit: Double = 2000.0,
    val recent: List<EarningsLedgerEntry>
)

// ---- Statement (Deep Plan Phase 3, docs/00_Deep_Plan_...2026-09-09.md) ----
// Backend: backend/api/v1/rider/statement.php.

data class RiderStatementSummary(
    @SerializedName("orders_delivered") val ordersDelivered: Int,
    @SerializedName("cod_collected") val codCollected: Double,
    @SerializedName("total_earnings") val totalEarnings: Double,
    @SerializedName("cod_cash_held_now") val codCashHeldNow: Double
)

data class RiderStatementOrder(
    @SerializedName("order_id") val orderId: Int,
    @SerializedName("order_code") val orderCode: String,
    @SerializedName("delivered_at") val deliveredAt: String,
    @SerializedName("payment_method") val paymentMethod: String,
    @SerializedName("cod_amount_collected") val codAmountCollected: Double,
    @SerializedName("delivery_earning") val deliveryEarning: Double,
    @SerializedName("running_cod_cash_held") val runningCodCashHeld: Double?
)

data class RiderStatementResult(
    val date: String,
    val summary: RiderStatementSummary,
    val orders: List<RiderStatementOrder>
)

// ---- Deposit history (Deep Plan Phase 6, backend: cod-deposit-history.php) ----
// `status` is one of "auto_verified" | "manual_review" | "manual_settlement" —
// see that endpoint's own kdoc for what distinguishes them. Lives inside
// StatementActivity as a second tab, not a separate screen.

data class RiderDepositHistoryItem(
    val id: Int,
    @SerializedName("created_at") val createdAt: String,
    val amount: Double,
    val status: String,
    val reference: String?,
    val note: String?
)

data class RiderDepositHistoryResult(
    val deposits: List<RiderDepositHistoryItem>
)

data class EarningsLedgerEntry(
    val id: Int,
    @SerializedName("entry_type") val entryType: String,
    val amount: Double,
    @SerializedName("order_id") val orderId: Int?,
    @SerializedName("order_code") val orderCode: String?,
    val note: String?,
    @SerializedName("created_at") val createdAt: String
)

// ---- Rider payout requests (deep-plan §21, migration 74) ----
// Field shapes deliberately mirror the customer app's wallet-withdrawal
// models (BankDetailsResult/SaveBankDetailsBody/WalletWithdrawal/
// RequestWithdrawalBody) — same backend design, same JSON shape.

data class RiderBankDetails(
    @SerializedName("account_holder_name") val accountHolderName: String,
    @SerializedName("bank_name") val bankName: String?,
    @SerializedName("account_number_masked") val accountNumberMasked: String?,
    @SerializedName("ifsc_code") val ifscCode: String?,
    @SerializedName("upi_id") val upiId: String?,
    @SerializedName("updated_at") val updatedAt: String?
)

data class RiderBankDetailsResult(
    @SerializedName("bank_details") val bankDetails: RiderBankDetails?
)

data class SaveRiderBankDetailsBody(
    @SerializedName("payout_method") val payoutMethod: String, // "bank" | "upi"
    @SerializedName("account_holder_name") val accountHolderName: String,
    @SerializedName("bank_name") val bankName: String? = null,
    @SerializedName("account_number") val accountNumber: String? = null,
    @SerializedName("ifsc_code") val ifscCode: String? = null,
    @SerializedName("upi_id") val upiId: String? = null,
    // App-owner ask, 2026-09-09: confirm-before-save via OTP (rider login
    // is OTP-based, so the confirm step is an OTP too, not a password —
    // see payout-bank-details-save.php's kdoc). Caller must first hit
    // requestPayoutBankDetailsOtp() to get one sent to the rider's own
    // registered email, then include it here.
    @SerializedName("otp") val otp: String
)

data class RequestPayoutBankDetailsOtpResult(
    val message: String? = null,
    @SerializedName("debug_otp") val debugOtp: String? = null
)

data class RiderPayoutRequest(
    val id: Int,
    val amount: Double,
    @SerializedName("payout_method") val payoutMethod: String, // "bank" | "upi"
    val status: String, // "requested" | "approved" | "processing" | "completed" | "rejected"
    @SerializedName("payout_reference") val payoutReference: String?,
    @SerializedName("reject_reason") val rejectReason: String?,
    @SerializedName("requested_at") val requestedAt: String,
    @SerializedName("approved_at") val approvedAt: String?,
    @SerializedName("processing_at") val processingAt: String?,
    @SerializedName("completed_at") val completedAt: String?,
    @SerializedName("rejected_at") val rejectedAt: String?
)

data class RiderPayoutHistoryResult(
    val requests: List<RiderPayoutRequest> = emptyList()
)

data class RequestRiderPayoutBody(
    val amount: Double,
    @SerializedName("payout_method") val payoutMethod: String,
    @SerializedName("account_holder_name") val accountHolderName: String,
    @SerializedName("bank_name") val bankName: String? = null,
    @SerializedName("account_number") val accountNumber: String? = null,
    @SerializedName("ifsc_code") val ifscCode: String? = null,
    @SerializedName("upi_id") val upiId: String? = null
)

data class RequestRiderPayoutResult(
    @SerializedName("request_id") val requestId: Int,
    val balance: Double
)

// ---- Service areas (backend/api/v1/system/service-areas.php) ----

data class ServiceArea(
    val id: Int,
    @SerializedName("parent_id") val parentId: Int?,
    val level: String,
    val name: String
)

data class ServiceAreasResult(
    val areas: List<ServiceArea>
)

// ---- FCM push token registration + notification bell (doc 99/100's
// backend, this session's Android side). Field-for-field mirror of the
// customer/restaurant apps' own FcmTokenBody/FcmTokenResult/
// NotificationItem/NotificationsResult/MarkReadResult/MarkAllReadResult
// (see e.g. customer/app/.../network/Models.kt) — same response
// envelope shape, just re-declared here since this is a separate
// Gradle module with no shared code module in this project. ----

data class FcmTokenBody(@SerializedName("fcm_token") val fcmToken: String)
data class FcmTokenResult(val ok: Boolean)

data class NotificationItem(
    val id: Int,
    val title: String,
    val body: String?,
    val type: String, // "order" | "promo" | "system" | "security" — matches schema ENUM
    @SerializedName("is_read") val isRead: Boolean,
    val data: Map<String, Any?>?, // deep-link payload, e.g. {screen: "dashboard"}
    @SerializedName("created_at") val createdAt: String
)

data class NotificationsResult(
    val items: List<NotificationItem>,
    @SerializedName("has_more") val hasMore: Boolean,
    @SerializedName("unread_count") val unreadCount: Int
)

data class MarkReadResult(val id: Int, @SerializedName("is_read") val isRead: Boolean)
data class MarkAllReadResult(@SerializedName("marked_read") val markedRead: Int)

// ---- Deep Plan Phase 5 — "Pay COD Amount" (backend/api/v1/rider/
// cod-deposit-*.php). Field-for-field mirror of the customer app's own
// UpiPaymentInitResult/UpiPaymentStatusResult/SubmitUtrBody/
// SubmitUtrResult (customer/app/.../network/Models.kt) — same
// PaymentService/UpipeProvider backend underneath, just reached from
// a rider-side endpoint with no order behind it. `txnId` is the one
// real addition: the customer flow keys everything off the order's
// own id (already known from the URL), but a deposit has no order, so
// initiate's response carries its own payment_transactions row id for
// the status-poll/UTR-submit calls to key off instead. ----

data class DepositInitBody(val amount: Double)

data class DepositInitResult(
    val method: String, // "upi_qr" or "unavailable"
    @SerializedName("txn_id") val txnId: Int = 0,
    @SerializedName("txn_ref") val txnRef: String? = null,
    @SerializedName("upi_link") val upiLink: String? = null,
    @SerializedName("upi_id") val upiId: String? = null,
    @SerializedName("payee_name") val payeeName: String? = null,
    val amount: Double? = null,
    @SerializedName("expires_in_sec") val expiresInSec: Int = 0,
    @SerializedName("utr_required") val utrRequired: Boolean = true,
    @SerializedName("utr_window_sec") val utrWindowSec: Int = 300,
    @SerializedName("poll_interval_sec") val pollIntervalSec: Int = 10,
    @SerializedName("is_test_mode") val isTestMode: Boolean = false,
    val instructions: List<String> = emptyList(),
    val message: String? = null // populated when method == "unavailable"
)

// GET .../cod-deposit-status.php — polled every pollIntervalSec.
// `status` is one of: not_found | initiated | utr_pending_window |
// utr_available | utr_submitted | success | failed | expired — same
// vocabulary as the customer UPI flow (doc 23 §4). NEVER trust a
// client-side "I paid" claim — this is purely a server-driven poll.
data class DepositStatusResult(
    val status: String,
    @SerializedName("utr_allowed_in_sec") val utrAllowedInSec: Int? = null,
    @SerializedName("reject_reason") val rejectReason: String? = null,
    @SerializedName("txn_ref") val txnRef: String? = null
)

data class DepositSubmitUtrBody(val utr: String)

// status: utr_submitted | utr_window_not_open | invalid_utr | utr_already_used
data class DepositSubmitUtrResult(val status: String)

// ---- Support Ticket System, Rider entry point (PENDING_FEATURES_
// PRIORITY_2026-09-12.md item #5). Same shape as the Customer/
// Restaurant apps' equivalent models — all three hit identically-shaped
// backend endpoints (customer/restaurant/rider support-tickets.php and
// support-ticket-detail.php). ----

data class SupportTicket(
    val id: Int,
    @SerializedName("ticket_code") val ticketCode: String,
    @SerializedName("order_id") val orderId: Int?,
    val category: String,
    val subject: String?,
    val status: String,
    val priority: String,
    @SerializedName("resolved_at") val resolvedAt: String?,
    @SerializedName("created_at") val createdAt: String,
    @SerializedName("updated_at") val updatedAt: String
)

data class SupportTicketListResult(
    val tickets: List<SupportTicket> = emptyList()
)

data class RaiseTicketBody(
    val category: String,
    val description: String,
    @SerializedName("order_id") val orderId: Int? = null,
    val subject: String? = null,
    @SerializedName("attachment_url") val attachmentUrl: String? = null
)

data class RaiseTicketResult(
    @SerializedName("ticket_id") val ticketId: Int,
    @SerializedName("ticket_code") val ticketCode: String
)

data class SupportTicketMessage(
    val id: Int,
    @SerializedName("ticket_id") val ticketId: Int,
    @SerializedName("sender_type") val senderType: String,
    @SerializedName("sender_id") val senderId: Int?,
    val message: String,
    @SerializedName("attachment_url") val attachmentUrl: String?,
    @SerializedName("created_at") val createdAt: String
)

data class SupportTicketDetail(
    val id: Int,
    @SerializedName("ticket_code") val ticketCode: String,
    @SerializedName("raiser_type") val raiserType: String,
    @SerializedName("raiser_id") val raiserId: Int,
    @SerializedName("order_id") val orderId: Int?,
    val category: String,
    val subject: String?,
    val status: String,
    val priority: String,
    @SerializedName("resolution_note") val resolutionNote: String?,
    @SerializedName("resolved_at") val resolvedAt: String?,
    @SerializedName("created_at") val createdAt: String,
    @SerializedName("updated_at") val updatedAt: String,
    val messages: List<SupportTicketMessage> = emptyList()
)

data class SupportTicketDetailResult(
    val ticket: SupportTicketDetail
)

data class ReplyTicketBody(
    @SerializedName("ticket_id") val ticketId: Int,
    val message: String,
    @SerializedName("attachment_url") val attachmentUrl: String? = null
)

data class ReplyTicketResult(val ok: Boolean)

// ---- In-app Broadcast Popup (PENDING_FEATURES_PRIORITY_2026-09-12.md
// item #6). Backed by rider/broadcast-latest.php — see the Customer
// app's Models.kt / broadcast-latest.php's kdoc for the full rationale
// (identical shape across all three roles' endpoints). ----

data class BroadcastPopup(
    val id: Int,
    val title: String,
    val body: String?,
    @SerializedName("image_url") val imageUrl: String?,
    @SerializedName("link_url") val linkUrl: String?,
    @SerializedName("created_at") val createdAt: String
)

data class BroadcastLatestResult(val broadcast: BroadcastPopup?)

