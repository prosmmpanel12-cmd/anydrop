<?php
/**
 * POST /api/v1/rider/pickup-otp-resend.php?id={order_id}
 * Auth: Rider token (must be assigned to the order)
 * Request: { "channel": "email" | "notification" } — optional; omit (or
 *          send {}) to send both, same as before this change.
 * Response: { "message": "OTP resent" }
 *
 * App-owner ask, 2026-09-12: rider-side counterpart to
 * restaurant/pickup-otp-resend.php — a rider standing at the
 * restaurant who needs the pickup code re-sent (restaurant staff
 * forgot it / didn't see the notification) can trigger the resend
 * directly instead of asking the restaurant to do it themselves.
 * Exact same behavior as the restaurant-triggered version (does NOT
 * generate a new pickup_otp, just re-delivers the existing code to
 * the RESTAURANT via notification and/or email to owner_email — the
 * rider themselves is never shown pickup_otp by this endpoint or any
 * other, same as before), sharing the same pickup_otp_last_sent_at
 * cooldown column so a restaurant-triggered and rider-triggered resend
 * can't be used to bypass each other's 30s cooldown.
 *
 * 2026-09-20 (app-owner ask): rider can now pick which channel gets the
 * resend — "channel":"email" sends only the email, "notification" sends
 * only the in-app notification, anything else (or the field omitted)
 * keeps the original both-at-once behavior so existing callers don't
 * change shape.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/notifications.php';
require_once __DIR__ . '/../../../lib/email_otp/EmailOtpService.php';

header('Access-Control-Allow-Origin: *');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    respond_error('method_not_allowed', 405);
}

$owner = require_auth('rider');
$riderId = (int) $owner['owner_id'];
$orderId = (int) ($_GET['id'] ?? 0);
if ($orderId <= 0) {
    respond_error('validation_error', 422, ['fields' => ['id']]);
}

$body = get_json_body();
$channel = isset($body['channel']) ? (string) $body['channel'] : 'both';
$sendEmail = in_array($channel, ['email', 'both'], true);
$sendNotification = in_array($channel, ['notification', 'both'], true);

$db = Database::get();

$stmt = $db->prepare('SELECT * FROM orders WHERE id = :id LIMIT 1');
$stmt->execute(['id' => $orderId]);
$order = $stmt->fetch();

if (!$order) {
    respond_error('not_found', 404);
}
if ((int) $order['rider_id'] !== $riderId) {
    respond_error('forbidden', 403);
}
if ($order['status'] !== 'rider_assigned') {
    // Matches orders-detail.php's + restaurant/pickup-otp-resend.php's
    // own reveal condition — nothing to resend before pickup or after
    // it's already verified.
    respond_error('invalid_state', 409);
}

$cooldownSeconds = 30;
if ($order['pickup_otp_last_sent_at'] !== null) {
    $secondsSinceLast = time() - strtotime($order['pickup_otp_last_sent_at']);
    if ($secondsSinceLast < $cooldownSeconds) {
        respond_error('resend_cooldown', 429, [
            'retry_after_seconds' => $cooldownSeconds - $secondsSinceLast,
        ]);
    }
}

$restStmt = $db->prepare('SELECT owner_email, name FROM restaurants WHERE id = :id LIMIT 1');
$restStmt->execute(['id' => $order['restaurant_id']]);
$restaurant = $restStmt->fetch();

if ($sendEmail && (!$restaurant || empty($restaurant['owner_email']))) {
    respond_error('restaurant_email_missing', 500);
}

if ($sendNotification) {
    create_notification(
        'restaurant',
        (int) $order['restaurant_id'],
        'Pickup OTP resent',
        "Pickup code for order {$order['order_code']}: {$order['pickup_otp']}",
        'order',
        ['order_id' => $orderId, 'screen' => 'order_detail']
    );
}

$emailSent = false;
if ($sendEmail) {
    $expiryMinutes = 0; // pickup_otp has no separate expiry — valid for the order's own life.
    $deliveryResult = (new EmailOtpService($db))->send(
        $restaurant['owner_email'],
        $order['pickup_otp'],
        'rider_pickup_otp_resend',
        $expiryMinutes,
        "Pickup code for order {$order['order_code']}",
        'Your pickup code',
        "Share this code with the rider collecting order {$order['order_code']} from {$restaurant['name']} — they'll need it to confirm pickup."
    );
    $emailSent = $deliveryResult['success'];
}

$updStmt = $db->prepare('UPDATE orders SET pickup_otp_last_sent_at = NOW() WHERE id = :id');
$updStmt->execute(['id' => $orderId]);

respond_ok([
    'message' => 'OTP resent',
    'email_sent' => $emailSent,
]);
