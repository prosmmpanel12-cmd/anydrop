package com.anydrop.food.network

import okhttp3.MultipartBody
import retrofit2.Response
import retrofit2.http.Body
import retrofit2.http.GET
import retrofit2.http.HTTP
import retrofit2.http.Multipart
import retrofit2.http.POST
import retrofit2.http.PUT
import retrofit2.http.Part
import retrofit2.http.Query

interface ApiService {

    @GET("system/app-version.php")
    suspend fun getAppVersion(@Query("platform") platform: String = "customer"): Response<ApiResponse<AppVersionInfo>>

    @GET("system/splash-config.php")
    suspend fun getSplashConfig(): Response<ApiResponse<SplashConfig>>

    @POST("auth/customer-request-otp.php")
    suspend fun requestOtp(@Body body: RequestOtpBody): Response<ApiResponse<MessageOnly>>

    @POST("auth/customer-verify-otp.php")
    suspend fun verifyOtp(@Body body: VerifyOtpBody): Response<ApiResponse<AuthResult>>

    // One-time "tell us your name + number" step, called right after
    // verifyOtp when customer.name or customer.mobile comes back null.
    @POST("customer/complete-profile.php")
    suspend fun completeProfile(@Body body: CompleteProfileBody): Response<ApiResponse<CompleteProfileResult>>

    @GET("restaurants/list.php")
    suspend fun getRestaurants(
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null,
        @Query("filter") filter: String? = null,
        @Query("veg_only") vegOnly: String? = null,
        @Query("sort") sort: String? = "rating",
        @Query("page") page: Int = 1,
        @Query("per_page") perPage: Int? = null
    ): Response<ApiResponse<Paginated<Restaurant>>>

    // features.md §6 — lat/lng optional, drives restaurant.distance_km /
    // estimated_delivery_minutes in the response when present; menu.php
    // still returns the full menu without them (both default null).
    @GET("restaurants/menu.php")
    suspend fun getMenu(
        @Query("id") restaurantId: Int,
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null
    ): Response<ApiResponse<MenuResponse>>

    // Item #18 (cart upsell, 2026-09-16) — restaurant-scoped bestseller/
    // recommended items for the cart sheet's "add more from this
    // restaurant" row. [exclude] is a comma-joined string of menu_item
    // ids already in that restaurant's cart (see
    // RestaurantCartAdapter.kt) — same "client tells the server what to
    // filter" shape as every other client-composed filter param in this
    // service (e.g. restaurant ids on offers-browse.php).
    @GET("restaurants/suggested-items.php")
    suspend fun getSuggestedItems(
        @Query("id") restaurantId: Int,
        @Query("exclude") exclude: String? = null,
        @Query("limit") limit: Int = 6
    ): Response<ApiResponse<SuggestedItemsResult>>

    @GET("search/search.php")
    suspend fun search(
        @Query("q") query: String,
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null
    ): Response<ApiResponse<SearchResponse>>

    // ---- Home categories row (Pizza / Rolls / Burger...) ----

    @GET("home/categories.php")
    suspend fun getHomeCategories(): Response<ApiResponse<List<FoodCategory>>>

    @GET("home/category-items.php")
    suspend fun getCategoryItems(
        @Query("slug") slug: String,
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null,
        @Query("veg_only") vegOnly: String? = null,
        @Query("filter") filter: String? = null
    ): Response<ApiResponse<CategoryItemsResult>>

    // ---- Phase 3: Cart / Checkout ----

    @POST("cart/validate.php")
    suspend fun validateCart(@Body body: CartValidateBody): Response<ApiResponse<CartTotals>>

    // ---- H5: Checkout "View all offers & coupons" page ----

    @GET("coupons/list.php")
    suspend fun getCoupons(
        @Query("restaurant_id") restaurantId: Int,
        @Query("item_total") itemTotal: Double? = null
    ): Response<ApiResponse<CouponListResult>>

    @POST("orders/create.php")
    suspend fun createOrder(@Body body: CreateOrderBody): Response<ApiResponse<CreateOrderResult>>

    @GET("orders/detail.php")
    suspend fun getOrder(@Query("id") orderId: Int): Response<ApiResponse<OrderDetailResult>>

    @GET("orders/list.php")
    suspend fun getOrderHistory(
        @Query("page") page: Int = 1,
        @Query("per_page") perPage: Int = 15
    ): Response<ApiResponse<OrderHistoryResult>>

    @GET("orders/track.php")
    suspend fun trackOrder(@Query("id") orderId: Int): Response<ApiResponse<OrderTrackResult>>

    /** Phase 3 R5 follow-up (deep-plan §14-15) — route recalculation,
     * polled far less often than trackOrder() above (~30-45s vs ~5s);
     * see route.php's kdoc for the leg-selection logic. */
    @GET("orders/route.php")
    suspend fun getOrderRoute(@Query("id") orderId: Int): Response<ApiResponse<RouteResult>>

    // Plan doc 127 §4 / 128 — cancel-retention flow. orders/cancel.php
    // already accepted an optional `reason` in its body long before this
    // (defaults to "Cancelled by customer" server-side) — this signature
    // just finally sends one instead of always relying on that default.
    @POST("orders/cancel.php")
    suspend fun cancelOrder(
        @Query("id") orderId: Int,
        @Body body: CancelOrderBody = CancelOrderBody()
    ): Response<ApiResponse<OrderDetailResult>>

    // Plan doc 127 §4 / 128 — cancel-retention flow's "change delivery
    // address" option. Only legal while the order is still
    // pending/accepted and unpaid — see that endpoint's own kdoc for
    // the full gating.
    @POST("customer/order-change-address.php")
    suspend fun changeOrderAddress(
        @Query("id") orderId: Int,
        @Body body: ChangeOrderAddressBody
    ): Response<ApiResponse<OrderDetailResult>>

    // (Delivery OTP resend removed 2026-09-12 — customer/delivery-otp-
    // resend.php no longer exists; resend is rider-triggered only now.)

    // ---- Native UPI Payment Gateway (doc 23, 2026-08-23) ----
    // Hits the .php files directly, same convention as every other
    // endpoint in this interface (see the notification-bell comment
    // above) — the .htaccess clean-URL rewrites exist too, but the app
    // always talks to the .php file with its id/params as query args.

    @POST("orders/payment-upi-create.php")
    suspend fun createUpiPayment(@Query("id") orderId: Int): Response<ApiResponse<UpiPaymentInitResult>>

    @GET("orders/payment-upi-verify.php")
    suspend fun getUpiPaymentStatus(@Query("id") orderId: Int): Response<ApiResponse<UpiPaymentStatusResult>>

    @POST("orders/payment-upi-submit-utr.php")
    suspend fun submitUpiUtr(
        @Query("id") orderId: Int,
        @Body body: SubmitUtrBody
    ): Response<ApiResponse<SubmitUtrResult>>

    // Real backend for UpiPaymentActivity's "Cancel and pay by Cash on
    // Delivery instead" button — see payment-switch-cod.php's own
    // doc-comment for the full eligibility chain this runs server-side.
    @POST("orders/payment-switch-cod.php")
    suspend fun switchOrderToCod(@Query("id") orderId: Int): Response<ApiResponse<OrderDetailResult>>

    // ---- Cart server-persistence ----

    @GET("customer/cart-sync.php")
    suspend fun getCartSync(): Response<ApiResponse<CartSyncResult>>

    @POST("customer/cart-sync.php")
    suspend fun saveCartSync(@Body body: CartSyncBody): Response<ApiResponse<CartSyncSaveResult>>

    // ---- Phase 3: Addresses ----

    @GET("customer/addresses.php")
    suspend fun getAddresses(): Response<ApiResponse<AddressListResult>>

    // recall.md Phase B item 15 — which payment methods are allowed at
    // the selected delivery address's resolved area. Optional query
    // param, omit for the platform-wide default.
    @GET("customer/payment-methods.php")
    suspend fun getPaymentMethods(
        @Query("delivery_address_id") deliveryAddressId: Int? = null
    ): Response<ApiResponse<PaymentMethodsResult>>

    // Wired in 2026-08-23 (app owner report) — finer per-customer COD
    // rule check (min prepaid orders / max amount / daily cap), was
    // built server-side but never called from the app before this.
    // See CodEligibilityResult's kdoc.
    @GET("customer/cod-eligibility.php")
    suspend fun getCodEligibility(
        @Query("delivery_address_id") deliveryAddressId: Int? = null,
        @Query("order_amount") orderAmount: Double? = null
    ): Response<ApiResponse<CodEligibilityResult>>

    @POST("customer/addresses.php")
    suspend fun addAddress(@Body body: AddAddressBody): Response<ApiResponse<AddAddressResult>>

    @PUT("customer/addresses.php")
    suspend fun updateAddress(
        @Query("id") addressId: Int,
        @Body body: AddAddressBody
    ): Response<ApiResponse<UpdateAddressResult>>

    // H6 part 2 — door/building photo, map pin-drop screen. First (and
    // only, so far) multipart upload in the app — no existing base64/image
    // upload pattern was found in the backend to reuse (see
    // address-photo.php's kdoc), so this is a new plain multipart POST.
    @Multipart
    @POST("customer/address-photo.php")
    suspend fun uploadAddressPhoto(
        @Part photo: MultipartBody.Part
    ): Response<ApiResponse<AddressPhotoUploadResult>>

    @HTTP(method = "DELETE", path = "customer/addresses.php")
    suspend fun deleteAddress(@Query("id") addressId: Int): Response<ApiResponse<DeleteAddressResult>>

    // ---- Phase 3.6: Promo carousel ----

    @GET("home/promo-banners.php")
    suspend fun getPromoBanners(
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null
    ): Response<ApiResponse<PromoBannersResult>>

    // ---- Phase 3.6: Popular dishes near you ----

    @GET("home/popular-items.php")
    suspend fun getPopularItems(
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null,
        @Query("limit") limit: Int = 15
    ): Response<ApiResponse<PopularItemsResult>>

    // ---- docs/33/34: "Offers" category chip browse screen ----

    @GET("home/offers-browse.php")
    suspend fun getOffersBrowse(
        @Query("lat") lat: Double? = null,
        @Query("lng") lng: Double? = null
    ): Response<ApiResponse<OffersBrowseResult>>

    // ---- Phase 3.6: Favorites / bookmarks ----

    @GET("customer/favorites.php")
    suspend fun getFavorites(): Response<ApiResponse<FavoritesResult>>

    @POST("customer/favorites.php")
    suspend fun addFavorite(@Body body: ToggleFavoriteBody): Response<ApiResponse<ToggleFavoriteResult>>

    @HTTP(method = "DELETE", path = "customer/favorites.php", hasBody = true)
    suspend fun removeFavorite(@Body body: ToggleFavoriteBody): Response<ApiResponse<ToggleFavoriteResult>>

    // ---- Phase 3.6: Profile — FAQs, Feedback ----

    @GET("customer/faqs.php")
    suspend fun getFaqs(): Response<ApiResponse<FaqsResult>>

    @POST("customer/feedback.php")
    suspend fun submitFeedback(@Body body: SubmitFeedbackBody): Response<ApiResponse<SubmitFeedbackResult>>

    // ---- Rating system (Part 13) ----

    @GET("customer/reviews.php")
    suspend fun getReview(@Query("order_id") orderId: Int): Response<ApiResponse<GetReviewResult>>

    @POST("customer/reviews.php")
    suspend fun submitReview(@Body body: SubmitReviewBody): Response<ApiResponse<SubmitReviewResult>>

    // ---- Notification bell (Type 1 — system-generated, docs/Status.md
    // 2026-08-20). Called against notifications.php directly with the
    // action/id query params it expects, same convention as every other
    // endpoint here (the .htaccess pretty routes exist for direct-hit
    // completeness but the app talks to the .php file itself). ----

    @GET("customer/notifications.php")
    suspend fun getNotifications(
        @Query("page") page: Int = 1,
        @Query("per_page") perPage: Int = 20,
        @Query("unread_only") unreadOnly: String? = null
    ): Response<ApiResponse<NotificationsResult>>

    @POST("customer/notifications.php")
    suspend fun markNotificationRead(
        @Query("action") action: String = "read",
        @Query("id") id: Int
    ): Response<ApiResponse<MarkReadResult>>

    @POST("customer/notifications.php")
    suspend fun markAllNotificationsRead(
        @Query("action") action: String = "read-all"
    ): Response<ApiResponse<MarkAllReadResult>>

    // ---- item 26 §D.15 — Customer Wallet screen (Profile → Wallet).
    // Read-only, mirrors wallet.php's own kdoc: no top-up/withdraw POST
    // exists yet, v1 credits are all system/admin-triggered. ----

    @GET("customer/wallet.php")
    suspend fun getWallet(): Response<ApiResponse<WalletResult>>

    // ---- PENDING.md §37 — Wallet Withdrawal (migration 65, 2026-08-30).
    // Direct-hit .php filenames, same convention as every endpoint
    // above (the .htaccess pretty routes exist for completeness but
    // the app talks to the file itself). ----

    @GET("customer/wallet-bank-details-get.php")
    suspend fun getWalletBankDetails(): Response<ApiResponse<BankDetailsResult>>

    @POST("customer/wallet-bank-details-save.php")
    suspend fun saveWalletBankDetails(@Body body: SaveBankDetailsBody): Response<ApiResponse<BankDetailsResult>>

    @GET("customer/wallet-withdrawal.php")
    suspend fun getWalletWithdrawalHistory(): Response<ApiResponse<WalletWithdrawalHistoryResult>>

    @POST("customer/wallet-withdrawal.php")
    suspend fun requestWalletWithdrawal(@Body body: RequestWithdrawalBody): Response<ApiResponse<RequestWithdrawalResult>>

    // ---- FCM push token registration (this session) ----

    @POST("customer/fcm-token-update.php")
    suspend fun updateFcmToken(@Body body: FcmTokenBody): Response<ApiResponse<FcmTokenResult>>

    // ---- Support Ticket System, Customer entry point
    // (PENDING_FEATURES_PRIORITY_2026-09-12.md item #5) ----

    @GET("customer/support-tickets.php")
    suspend fun getSupportTickets(): Response<ApiResponse<SupportTicketListResult>>

    @POST("customer/support-tickets.php")
    suspend fun raiseSupportTicket(@Body body: RaiseTicketBody): Response<ApiResponse<RaiseTicketResult>>

    @GET("customer/support-ticket-detail.php")
    suspend fun getSupportTicketDetail(@Query("ticket_id") ticketId: Int): Response<ApiResponse<SupportTicketDetailResult>>

    @POST("customer/support-ticket-detail.php")
    suspend fun replySupportTicket(@Body body: ReplyTicketBody): Response<ApiResponse<ReplyTicketResult>>

    // ---- In-app Broadcast Popup (PENDING_FEATURES_PRIORITY_2026-09-12.md
    // item #6) ----

    @GET("customer/broadcast-latest.php")
    suspend fun getLatestBroadcast(): Response<ApiResponse<BroadcastLatestResult>>
}
