<?php
/**
 * POST /api/v1/auth/restaurant/login
 * Request:  { "email": "...", "password": "..." }
 * Response: { "restaurant": {...}, "token": "..." }
 *
 * Security-hardening item #3: this endpoint had zero brute-force
 * protection (grepped before migration 88 — plain password_verify(),
 * no attempt counter, no lockout, no IP throttling, unlike
 * admin/login.php which migration 51 already covers). Now uses
 * lib/login_throttle.php's shared two-layer design — see migration
 * 88's header for why restaurant + restaurant_staff share one
 * login_attempts table.
 *
 * Same "don't leak whether the email exists" principle as
 * admin/login.php: unknown-email, wrong-password, and any other
 * credential failure all return the identical `invalid_credentials`
 * error. The one exception is `account_locked` / `too_many_attempts`
 * — by the time either of those fires, the attacker already knows
 * they're brute-forcing a real target, so naming the lockout doesn't
 * leak anything new.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/audit.php';
require_once __DIR__ . '/../../../lib/login_throttle.php';

header('Access-Control-Allow-Origin: *');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    respond_error('method_not_allowed', 405);
}

$body = get_json_body();
require_fields($body, ['email', 'password']);

$email = trim(strtolower($body['email']));
$password = $body['password'];
$ip = login_throttle_client_ip();

if (login_throttle_ip_is_throttled('restaurant', $ip)) {
    write_audit_log('restaurant', null, 'login_blocked_ip_throttle', ['email' => $email, 'ip' => $ip]);
    respond_error('too_many_attempts', 429);
}

$db = Database::get();
$stmt = $db->prepare('SELECT * FROM restaurants WHERE owner_email = :email LIMIT 1');
$stmt->execute(['email' => $email]);
$restaurant = $stmt->fetch();

if ($restaurant && login_throttle_account_is_locked($restaurant)) {
    $mins = login_throttle_lockout_minutes_remaining($restaurant);
    login_throttle_record_attempt('restaurant', $ip, $email, false);
    write_audit_log('restaurant', (int) $restaurant['id'], 'login_blocked_account_locked', ['email' => $email, 'ip' => $ip]);
    respond_error('account_locked', 403, ['retry_after_minutes' => $mins]);
}

if (!$restaurant || !password_verify($password, $restaurant['password_hash'])) {
    login_throttle_record_attempt('restaurant', $ip, $email, false);
    if ($restaurant) {
        login_throttle_register_failure('restaurants', (int) $restaurant['id']);
    }
    write_audit_log('restaurant', $restaurant['id'] ?? null, 'login_failed', ['email' => $email]);
    respond_error('invalid_credentials', 401);
}

login_throttle_register_success('restaurants', (int) $restaurant['id']);
login_throttle_record_attempt('restaurant', $ip, $email, true);

if ($restaurant['status'] === 'suspended') {
    respond_error('account_suspended', 403, ['reason' => $restaurant['rejection_reason'] ?? null]);
}

if ($restaurant['status'] === 'pending') {
    respond_error('pending_approval', 403);
}

if ($restaurant['status'] === 'rejected') {
    respond_error('account_suspended', 403, ['reason' => $restaurant['rejection_reason'] ?? null]);
}

$token = create_auth_token('restaurant', (int) $restaurant['id']);
write_audit_log('restaurant', (int) $restaurant['id'], 'login_success');

unset($restaurant['password_hash']);

respond_ok([
    'restaurant' => $restaurant,
    'token' => $token,
]);
