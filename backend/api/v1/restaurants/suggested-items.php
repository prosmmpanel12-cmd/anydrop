<?php
/**
 * GET /api/v1/restaurants/{id}/suggested-items?exclude=12,45,78&limit=6
 * (Path-style, mapped by .htaccess, same convention as
 * restaurants/{id}/menu -> restaurants/menu.php)
 * Auth: Customer token
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #18 (cart-only scope this
 * session — the item-detail-page placement was explicitly deferred, not
 * built here). Restaurant-scoped variant of home/popular-items.php's own
 * query (same is_bestseller/is_recommended flags, same ordering) — that
 * endpoint is home-feed-wide across all nearby restaurants, this one is
 * a single restaurant, for the cart sheet's "add more from this
 * restaurant" row (see RestaurantCartAdapter.kt / CartBottomSheetFragment.kt
 * on the customer app — no equivalent endpoint existed before this).
 *
 * `exclude` (optional, comma-separated menu_item ids) — the cart already
 * knows what's in it client-side (CartManager's in-memory RestaurantCart),
 * so rather than have the server re-derive "what's already in this
 * customer's cart for this restaurant" (which would mean either trusting
 * a server-side cart the app doesn't actually maintain, or querying
 * customer_carts — checked, that table doesn't exist; CartSyncManager
 * syncs to a JSON blob column on the customer row, not a queryable
 * per-item table), the client just tells this endpoint what to exclude.
 * Not a security-sensitive input — worst case a bad/missing exclude list
 * just shows an item the customer already has in cart, which is a mildly
 * redundant suggestion, not a data-exposure or pricing bug (this endpoint
 * returns the same public menu-item fields restaurants/menu.php already
 * would for the same item).
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/favorites.php';
require_once __DIR__ . '/../../../lib/menu_item_availability.php';
require_once __DIR__ . '/../../../lib/rate_limit_public.php';

header('Access-Control-Allow-Origin: *');
header('Cache-Control: max-age=60');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond_error('method_not_allowed', 405);
}

// Same "cheap check first" placement as popular-items.php/search.php.
rate_limit_check_public('restaurant_suggested_items');

$owner = require_auth('customer');

$restaurantId = (int) ($_GET['id'] ?? 0);
if ($restaurantId <= 0) {
    respond_error('validation_error', 422, ['fields' => ['id']]);
}

$limit = min(10, max(1, (int) ($_GET['limit'] ?? 6)));

// Same permissive int-list parsing as any other comma-separated filter
// param in this codebase (e.g. offers-browse.php's restaurant id list) —
// non-numeric junk is silently dropped rather than erroring the whole
// request, since worst case (see kdoc above) is just a redundant
// suggestion, not a correctness issue worth failing the request over.
$excludeIds = [];
if (isset($_GET['exclude']) && $_GET['exclude'] !== '') {
    foreach (explode(',', (string) $_GET['exclude']) as $raw) {
        $id = (int) trim($raw);
        if ($id > 0) {
            $excludeIds[] = $id;
        }
    }
}

$db = Database::get();

$restaurantCheck = $db->prepare(
    "SELECT id FROM restaurants WHERE id = :id AND status = 'approved' AND deleted_at IS NULL LIMIT 1"
);
$restaurantCheck->execute(['id' => $restaurantId]);
if ($restaurantCheck->fetch() === false) {
    // Deleted/unapproved restaurant — same "just show nothing" stance
    // popular-items.php takes for a restaurant with no bestseller/
    // recommended items at all, not an error (a stale cart pointing at
    // a since-removed restaurant is a checkout-time concern, not this
    // endpoint's).
    respond_ok(['items' => []]);
}

$sql = "SELECT * FROM menu_items
        WHERE restaurant_id = :rid AND deleted_at IS NULL AND is_available = 1
          AND (is_bestseller = 1 OR is_recommended = 1)";
$params = ['rid' => $restaurantId];
if (!empty($excludeIds)) {
    $placeholders = [];
    foreach ($excludeIds as $i => $id) {
        $key = "ex$i";
        $placeholders[] = ":$key";
        $params[$key] = $id;
    }
    $sql .= ' AND id NOT IN (' . implode(',', $placeholders) . ')';
}
$sql .= ' ORDER BY is_bestseller DESC, is_recommended DESC, id DESC';

$stmt = $db->prepare($sql);
$stmt->execute($params);
$rows = $stmt->fetchAll();

// Same is_menu_item_available_now() time-window filter every other
// item-listing surface applies (the SQL above only checked the raw
// is_available=1 toggle, not available_from/available_until) — a
// breakfast-only bestseller shouldn't show up as a suggestion at 9pm.
$rows = array_values(array_filter($rows, 'is_menu_item_available_now'));
$rows = array_slice($rows, 0, $limit);

$savedItems = get_saved_item_ids((int) $owner['owner_id']);

$items = array_map(function ($item) use ($savedItems) {
    return [
        'id' => (int) $item['id'],
        'name' => $item['name'],
        'description' => $item['description'],
        'price' => (float) $item['price'],
        'discount_percent' => (float) $item['discount_percent'],
        'is_veg' => (bool) $item['is_veg'],
        'image_url' => $item['image_url'],
        'is_recommended' => (bool) $item['is_recommended'],
        'is_bestseller' => (bool) $item['is_bestseller'],
        'prep_time_minutes' => (int) $item['prep_time_minutes'],
        // migration 94, item #17 — see restaurants/menu.php's kdoc.
        'unit_type' => $item['unit_type'],
        'unit_quantity' => $item['unit_quantity'] ?? null,
        'is_saved' => isset($savedItems[(int) $item['id']]),
    ];
}, $rows);

respond_ok(['items' => $items]);
