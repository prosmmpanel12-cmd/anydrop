<?php
/**
 * GET  /api/v1/rider/support-tickets.php  — list this rider's own tickets
 * POST /api/v1/rider/support-tickets.php  — raise a new ticket
 * Auth: Rider token
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 — rider-side entry
 * point, same thin-wrapper shape as customer/support-tickets.php. See
 * that file's header for the full request/response shape; this one
 * only differs in raiser_type/owner id source.
 *
 * Note on lib/support.php's own existing `delivery_issue` auto-notify:
 * create_ticket() already notifies the order's assigned rider when a
 * delivery_issue ticket comes in — that path fires regardless of who
 * raised it, so a rider raising a delivery_issue ticket about their
 * own order would notify themselves. Left as-is rather than special-
 * cased here: it's a harmless no-op notification, not a bug, and
 * changing create_ticket()'s shared logic for one raiser type risks
 * affecting the customer/restaurant call sites too.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/support.php';

header('Access-Control-Allow-Origin: *');

$owner = require_auth('rider');
$riderId = (int) $owner['owner_id'];
$db = Database::get();

if ($_SERVER['REQUEST_METHOD'] === 'GET') {
    $tickets = list_tickets_for_raiser($db, 'rider', $riderId, 50);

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
    if ($orderId !== null && !order_belongs_to_raiser($db, 'rider', $riderId, $orderId)) {
        respond_error('order_not_found', 422, ['fields' => ['order_id']]);
    }

    $result = create_ticket(
        $db,
        'rider',
        $riderId,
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
