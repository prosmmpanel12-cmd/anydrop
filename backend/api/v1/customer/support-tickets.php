<?php
/**
 * GET  /api/v1/customer/support-tickets.php  — list this customer's own tickets
 * POST /api/v1/customer/support-tickets.php  — raise a new ticket
 * Auth: Customer token
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 — the customer-side
 * entry point to the support system. lib/support.php (migration 52) was
 * already fully generic (any $raiserType); this is a thin wrapper, same
 * division of responsibility every other endpoint in this codebase
 * follows (e.g. customer/wallet-withdrawal.php around
 * request_wallet_withdrawal()) — no ticket logic lives here, it only
 * validates input shape and calls the library.
 *
 * GET Response: { "tickets": [ { id, ticket_code, order_id, category,
 *   subject, status, priority, resolved_at, created_at, updated_at }, ... ] }
 *
 * POST Request: { "category": "order_issue", "description": "...",
 *   "order_id"?: 123, "subject"?: "...", "attachment_url"?: "..." }
 *   `attachment_url` is a plain string, same pattern as
 *   customer/addresses.php's photo_url — upload the file separately via
 *   whatever image-upload endpoint the app already uses, then pass the
 *   returned URL here; this endpoint does not itself accept multipart.
 * POST Response (success): { "ticket_id": 12, "ticket_code": "TKT-..." }
 * POST Response (failure): standard respond_error — 'invalid_category' |
 *   'description_required' | 'order_not_found' (order_id given but
 *   doesn't belong to this customer) — see create_ticket()'s own kdoc
 *   for the full error set.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/support.php';

header('Access-Control-Allow-Origin: *');

$owner = require_auth('customer');
$customerId = (int) $owner['owner_id'];
$db = Database::get();

if ($_SERVER['REQUEST_METHOD'] === 'GET') {
    $tickets = list_tickets_for_raiser($db, 'customer', $customerId, 50);

    respond_ok([
        'tickets' => array_map(function ($t) {
            return [
                'id' => (int) $t['id'],
                'ticket_code' => $t['ticket_code'],
                'order_id' => $t['order_id'] !== null ? (int) $t['order_id'] : null,
                'category' => $t['category'],
                'subject' => $t['subject'],
                'status' => $t['status'],
                'priority' => $t['priority'],
                'resolved_at' => $t['resolved_at'],
                'created_at' => $t['created_at'],
                'updated_at' => $t['updated_at'],
            ];
        }, $tickets),
    ]);
} elseif ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $body = get_json_body();
    require_fields($body, ['category', 'description']);

    $orderId = isset($body['order_id']) && $body['order_id'] !== '' ? (int) $body['order_id'] : null;
    if ($orderId !== null && !order_belongs_to_raiser($db, 'customer', $customerId, $orderId)) {
        respond_error('order_not_found', 422, ['fields' => ['order_id']]);
    }

    $result = create_ticket(
        $db,
        'customer',
        $customerId,
        (string) $body['category'],
        (string) $body['description'],
        $orderId,
        isset($body['subject']) ? (string) $body['subject'] : null,
        isset($body['attachment_url']) ? (string) $body['attachment_url'] : null
    );

    if (!$result['ok']) {
        respond_error($result['error'], 422);
    }

    respond_ok([
        'ticket_id' => $result['ticket_id'],
        'ticket_code' => $result['ticket_code'],
    ]);
} else {
    respond_error('method_not_allowed', 405);
}
