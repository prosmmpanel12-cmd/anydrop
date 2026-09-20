<?php
/**
 * GET  /api/v1/restaurant/support-tickets.php  — list this restaurant's own tickets
 * POST /api/v1/restaurant/support-tickets.php  — raise a new ticket
 * Auth: Restaurant token (owner or staff — see note below)
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #5 — restaurant-side
 * entry point, same thin-wrapper shape as customer/support-tickets.php.
 * See that file's header for the full request/response shape; this one
 * only differs in raiser_type/owner id source.
 *
 * Staff note: require_auth('restaurant') always returns the
 * restaurant's own id as owner_id even for a staff login (migration 63
 * — see auth.php's own header for why), so a raised-by-staff ticket is
 * still attributed to the restaurant as a whole (raiser_type =
 * 'restaurant', raiser_id = restaurant id) rather than to the
 * individual staff member — matches support_tickets' schema, which has
 * no staff-level raiser concept, and matches how every other
 * restaurant-side write in this codebase (menu edits, order actions)
 * already attributes to the restaurant, not the specific staff login.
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
    $tickets = list_tickets_for_raiser($db, 'restaurant', $restaurantId, 50);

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
    if ($orderId !== null && !order_belongs_to_raiser($db, 'restaurant', $restaurantId, $orderId)) {
        respond_error('order_not_found', 422, ['fields' => ['order_id']]);
    }

    $result = create_ticket(
        $db,
        'restaurant',
        $restaurantId,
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
