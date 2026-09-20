<?php
/**
 * GET  /api/v1/restaurant/support-ticket-detail.php?ticket_id=12 — full
 *      thread for one of this restaurant's own tickets
 * POST /api/v1/restaurant/support-ticket-detail.php — reply to one of
 *      this restaurant's own tickets
 * Auth: Restaurant token (owner or staff — see support-tickets.php's
 *   header for why a staff reply is still attributed to the restaurant)
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5. Same shape as
 * customer/support-ticket-detail.php — see that file's header for the
 * full request/response contract; only the raiser_type/owner id source
 * differs here.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/support.php';

header('Access-Control-Allow-Origin: *');

$owner = require_auth('restaurant');
$restaurantId = (int) $owner['owner_id'];
$db = Database::get();

if ($_SERVER['REQUEST_METHOD'] === 'GET') {
    $ticketId = (int) ($_GET['ticket_id'] ?? 0);
    if ($ticketId <= 0) {
        respond_error('validation_error', 422, ['fields' => ['ticket_id']]);
    }

    $ticket = fetch_ticket_with_messages($db, $ticketId);
    if (!$ticket || !ticket_belongs_to_raiser($ticket, 'restaurant', $restaurantId)) {
        respond_error('not_found', 404);
    }

    unset($ticket['assigned_admin_id'], $ticket['raiser_name']);
    respond_ok(['ticket' => $ticket]);
} elseif ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $body = get_json_body();
    require_fields($body, ['ticket_id', 'message']);

    $ticketId = (int) $body['ticket_id'];
    $ticket = fetch_ticket_with_messages($db, $ticketId);
    if (!$ticket || !ticket_belongs_to_raiser($ticket, 'restaurant', $restaurantId)) {
        respond_error('not_found', 404);
    }
    if (in_array($ticket['status'], ['resolved', 'closed'], true)) {
        respond_error('ticket_closed', 422);
    }

    $result = add_ticket_message(
        $db,
        $ticketId,
        'restaurant',
        $restaurantId,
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
