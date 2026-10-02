<?php
/**
 * GET  /api/v1/restaurant/payout.php  — eligibility + payout request history
 * POST /api/v1/restaurant/payout.php  — request a payout (no body needed)
 * Auth: Restaurant token
 *
 * GET Response: { "eligibility": { payable_amount, minimum_amount,
 *   has_open_request, open_request }, "requests": [ { id, amount,
 *   status, reject_reason, requested_at, approved_at, completed_at,
 *   rejected_at }, ... ] }
 *
 * POST Request: {} — no fields needed. Unlike the rider endpoint, the
 * amount and bank details are never supplied by the caller: the amount
 * is snapshotted server-side from current_due (the FREEZE model, see
 * lib/restaurant_payout.php's kdoc) and the bank details come from the
 * restaurant's already-saved restaurant_bank_details row. This mirrors
 * why the request screen only ever needs a single "Request Payout"
 * button, no form.
 * POST Response (success): { "request_id": 12, "amount": 3400.00 }
 * POST Response (failure): standard respond_error with a specific
 *   `error` string ('nothing_due' | 'below_minimum_amount' |
 *   'no_bank_details' | 'request_already_open') — see
 *   request_restaurant_payout()'s own kdoc.
 *
 * PENDING_FEATURES_PRIORITY item #26, migration 97. Thin wrapper around
 * lib/restaurant_payout.php — this endpoint implements no ledger/lock
 * logic of its own, same division of responsibility as rider/payout.php.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/restaurant_payout.php';

header('Access-Control-Allow-Origin: *');

$owner = require_auth('restaurant');
$restaurantId = (int) $owner['owner_id'];
$db = Database::get();

if ($_SERVER['REQUEST_METHOD'] === 'GET') {
    $eligibility = get_restaurant_payout_eligibility($db, $restaurantId);
    $requests = list_restaurant_payout_requests_for_restaurant($db, $restaurantId, 50);

    respond_ok([
        'eligibility' => $eligibility,
        'requests' => array_map(function ($p) {
            return [
                'id' => (int) $p['id'],
                'amount' => (float) $p['amount'],
                'status' => $p['status'],
                'reject_reason' => $p['reject_reason'],
                'requested_at' => $p['requested_at'],
                'approved_at' => $p['approved_at'],
                'completed_at' => $p['completed_at'],
                'rejected_at' => $p['rejected_at'],
            ];
        }, $requests),
    ]);
} elseif ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $result = request_restaurant_payout($db, $restaurantId);

    if (!$result['ok']) {
        $httpCode = in_array($result['error'], ['nothing_due', 'below_minimum_amount', 'no_bank_details', 'request_already_open'], true) ? 422 : 400;
        respond_error($result['error'], $httpCode, $result);
    }

    respond_ok([
        'request_id' => $result['request_id'],
        'amount' => $result['amount'],
    ]);
} else {
    respond_error('method_not_allowed', 405);
}
