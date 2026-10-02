<?php
/**
 * POST /api/v1/rider/delivery-otp-resend.php?id={order_id}
 * Auth: Rider token (must be assigned to the order)
 * Request: { "channel": "email" | "notification" } — optional; omit (or
 *          send {}) to send both, same as before this change.
 * Response: { "message": "OTP resent" }
 *
 * App-owner ask, 2026-09-12: rider-side counterpart to
 * customer/delivery-otp-resend.php — a rider standing at the
 * customer's door who needs the delivery code re-sent (customer
 * forgot it / didn't see the notification) shouldn't have to ask the
 * customer to dig through their own app; the rider can trigger the
 * same resend directly. Exact same behavior as the customer-triggered
 * version (does NOT generate a new delivery_otp, just re-delivers the
 * existing code to the CUSTOMER via notification and/or email — the
 * rider themselves is never shown delivery_otp by this endpoint or any
 * other, same as before), sharing the same delivery_otp_last_sent_at
 * cooldown column so a customer-triggered and rider-triggered resend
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
if ($order['delivery_otp'] === null) {
    respond_error('otp_not_applicable', 409);
}
if (!in_array($order['status'], ['rider_assigned', 'out_for_delivery'], true)) {
    // Matches orders/track.php's + customer/delivery-otp-resend.php's
    // own reveal condition — nothing to resend outside this window.
    respond_error('invalid_state', 409);
}

$cooldownSeconds = 30;
if ($order['delivery_otp_last_sent_at'] !== null) {
    $secondsSinceLast = time() - strtotime($order['delivery_otp_last_sent_at']);
    if ($secondsSinceLast < $cooldownSeconds) {
        respond_error('resend_cooldown', 429, [
            'retry_after_seconds' => $cooldownSeconds - $secondsSinceLast,
        ]);
    }
}

$custStmt = $db->prepare('SELECT email FROM customers WHERE id = :id LIMIT 1');
$custStmt->execute(['id' => $order['customer_id']]);
$email = $custStmt->fetchColumn();

if ($sendEmail && !$email) {
    respond_error('customer_email_missing', 500);
}

if ($sendNotification) {
    create_notification(
        'customer',
        (int) $order['customer_id'],
        'Delivery OTP resent',
        "Delivery code for order {$order['order_code']}: {$order['delivery_otp']}",
        'order',
        ['order_id' => $orderId, 'screen' => 'order_status']
    );
}

$emailSent = false;
if ($sendEmail) {
    $deliveryResult = (new EmailOtpService($db))->send(
        $email,
        $order['delivery_otp'],
        'rider_delivery_otp_resend',
        0,
        "Delivery code for order {$order['order_code']}",
        'Your delivery code',
        "Share this code with your rider when order {$order['order_code']} arrives — they'll need it to confirm delivery."
    );
    $emailSent = $deliveryResult['success'];
}

$updStmt = $db->prepare('UPDATE orders SET delivery_otp_last_sent_at = NOW() WHERE id = :id');
$updStmt->execute(['id' => $orderId]);

respond_ok([
    'message' => 'OTP resent',
    'email_sent' => $emailSent,
]);
