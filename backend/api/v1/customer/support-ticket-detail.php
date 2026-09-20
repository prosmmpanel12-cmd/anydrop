<?php
/**
 * GET  /api/v1/customer/support-ticket-detail.php?ticket_id=12 — full
 *      thread for one of this customer's own tickets
 * POST /api/v1/customer/support-ticket-detail.php — reply to one of
 *      this customer's own tickets
 * Auth: Customer token
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5, companion to
 * support-tickets.php (list + raise). Split into its own file rather
 * than folded into support-tickets.php because this one needs the
 * ownership check below on every call — keeping it separate means that
 * check can't accidentally be skipped on a code path that didn't expect
 * a single-ticket id.
 *
 * GET Response: same ticket + messages shape fetch_ticket_with_messages()
 *   already returns for admin/support.php's own detail view, minus
 *   `assigned_admin_id` (an internal admin-side detail with nothing for
 *   a customer to act on) and `raiser_name` (redundant — the caller
 *   already knows who they are).
 *
 * POST Request: { "ticket_id": 12, "message": "...", "attachment_url"?: "..." }
 * POST Response (success): { "ok": true }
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
    $ticketId = (int) ($_GET['ticket_id'] ?? 0);
    if ($ticketId <= 0) {
        respond_error('validation_error', 422, ['fields' => ['ticket_id']]);
    }

    $ticket = fetch_ticket_with_messages($db, $ticketId);
    if (!$ticket || !ticket_belongs_to_raiser($ticket, 'customer', $customerId)) {
        // Same generic not_found for "doesn't exist" and "exists but
        // isn't yours" — doesn't confirm/deny another customer's ticket
        // id is even valid, same "don't leak existence" spirit as
        // require_auth()'s invalid_credentials handling elsewhere.
        respond_error('not_found', 404);
    }

    unset($ticket['assigned_admin_id'], $ticket['raiser_name']);
    respond_ok(['ticket' => $ticket]);
} elseif ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $body = get_json_body();
    require_fields($body, ['ticket_id', 'message']);

    $ticketId = (int) $body['ticket_id'];
    $ticket = fetch_ticket_with_messages($db, $ticketId);
    if (!$ticket || !ticket_belongs_to_raiser($ticket, 'customer', $customerId)) {
        respond_error('not_found', 404);
    }
    if (in_array($ticket['status'], ['resolved', 'closed'], true)) {
        // Matches update_ticket_status()'s own transition rules — a
        // resolved/closed ticket doesn't silently reopen just because
        // the raiser adds a message; they'd need a fresh ticket (or an
        // admin to reopen it), same as that function's own kdoc says.
        respond_error('ticket_closed', 422);
    }

    $result = add_ticket_message(
        $db,
        $ticketId,
        'customer',
        $customerId,
        (string) $body['message'],
        isset($body['attachment_url']) ? (string) $body['attachment_url'] : null
    );

    if (!$result['ok']) {
        respond_error($result['error'], 422);
    }

    respond_ok(['ok' => true]);
} else {
    respond_error('method_not_allowed', 405);
}
