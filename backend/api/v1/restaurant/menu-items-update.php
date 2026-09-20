<?php
/**
 * POST /api/v1/restaurant/menu-items-update.php?id={item_id}
 * Auth: Restaurant token (must own the item)
 * Request: any subset of { category_id, name, description, price, is_veg,
 *                           is_available, prep_time_minutes, image_url,
 *                           unit_type, unit_quantity,
 *                           available_from, available_until,
 *                           is_bestseller, is_spicy, is_kids_choice,
 *                           discount_percent }
 * Response: { "item": {...} }
 *
 * is_bestseller/is_spicy/is_kids_choice/discount_percent (2026-09-19,
 * item #22) — restaurant-settable now, same null-means-untouched
 * convention as every other field on this endpoint (no separate
 * "clear" semantics needed — a switch/field simply isn't sent if a
 * client wants to leave it alone). discount_percent is clamped 0-90
 * rather than validated as a hard error, same reasoning as
 * menu-items-create.php's own kdoc. This was previously the only thing
 * `crons/auto-update-bestseller-discount.php` wrote to these 4 columns,
 * as a random demo placeholder — that cron's per-item steps were
 * retired the same day this shipped, so these columns are now
 * exclusively restaurant-controlled.
 *
 * Partial update, same pattern as categories-update.php. Doubles as the
 * out-of-stock quick-toggle switch's write path (MenuFragment.
 * toggleItemAvailable() sends just { "is_available": bool }) and the
 * edit-item dialog's full-field save — same endpoint, different subsets
 * of the body populated.
 *
 * image_url: same upload-then-save split as menu-items-create.php — the
 * client uploads via menu-item-photo-upload.php first, then sends the
 * returned path here alongside whatever else is being edited.
 *
 * available_from/available_until (today.md §1, migration 62): sending
 * either key with an empty string ("") explicitly clears that column to
 * NULL — this is the one field pair on this endpoint where an empty
 * string is a meaningful "remove the restriction" value rather than
 * "leave unchanged," since the edit-item dialog needs a way to turn a
 * previously-set time window back off. `null` sent from the client
 * (rather than "") is treated as "field not touched," same convention
 * every other field on this endpoint already uses.
 *
 * unit_type/unit_quantity (2026-09-15, migration 94, item #17) —
 * display-only (see menu-items-create.php's kdoc). unit_type: an
 * unrecognized value is silently ignored (field left unchanged) rather
 * than erroring, same "cosmetic, don't block the save" stance as create.
 * unit_quantity: same empty-string-clears / null-means-untouched
 * convention as available_from/available_until above.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/permissions.php';
require_once __DIR__ . '/../../../lib/menu_item_tags.php';

header('Access-Control-Allow-Origin: *');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    respond_error('method_not_allowed', 405);
}

$owner = require_auth('restaurant');
require_restaurant_permission($owner, 'manage_menu');
$restaurantId = $owner['owner_id'];
$itemId = (int) ($_GET['id'] ?? 0);

$db = Database::get();
$stmt = $db->prepare('SELECT * FROM menu_items WHERE id = :id AND deleted_at IS NULL LIMIT 1');
$stmt->execute(['id' => $itemId]);
$item = $stmt->fetch();

if (!$item) {
    respond_error('not_found', 404);
}
if ((int) $item['restaurant_id'] !== (int) $restaurantId) {
    respond_error('forbidden', 403);
}

$body = get_json_body();
$fields = [];
$params = ['id' => $itemId];

if (array_key_exists('category_id', $body) && $body['category_id'] !== null) {
    $categoryId = (int) $body['category_id'];
    $catStmt = $db->prepare('SELECT id FROM menu_categories WHERE id = :id AND restaurant_id = :rid LIMIT 1');
    $catStmt->execute(['id' => $categoryId, 'rid' => $restaurantId]);
    if (!$catStmt->fetch()) {
        respond_error('invalid_category', 422, ['fields' => ['category_id']]);
    }
    $fields[] = 'category_id = :category_id';
    $params['category_id'] = $categoryId;
}
if (array_key_exists('name', $body) && $body['name'] !== null) {
    $name = trim((string) $body['name']);
    if ($name === '') {
        respond_error('validation_error', 422, ['fields' => ['name']]);
    }
    $fields[] = 'name = :name';
    $params['name'] = $name;
}
if (array_key_exists('description', $body)) {
    $fields[] = 'description = :description';
    $params['description'] = $body['description'] !== '' ? $body['description'] : null;
}
if (array_key_exists('price', $body) && $body['price'] !== null) {
    $price = (float) $body['price'];
    if ($price <= 0) {
        respond_error('validation_error', 422, ['fields' => ['price']]);
    }
    $fields[] = 'price = :price';
    $params['price'] = $price;
}
if (array_key_exists('is_veg', $body) && $body['is_veg'] !== null) {
    $fields[] = 'is_veg = :is_veg';
    $params['is_veg'] = $body['is_veg'] ? 1 : 0;
}
if (array_key_exists('is_available', $body) && $body['is_available'] !== null) {
    $fields[] = 'is_available = :is_available';
    $params['is_available'] = $body['is_available'] ? 1 : 0;
}
if (array_key_exists('prep_time_minutes', $body) && $body['prep_time_minutes'] !== null) {
    $fields[] = 'prep_time_minutes = :prep_time_minutes';
    $params['prep_time_minutes'] = (int) $body['prep_time_minutes'];
}
if (array_key_exists('unit_type', $body) && $body['unit_type'] !== null) {
    $validUnitTypes = ['piece', 'plate', 'bowl', 'dozen', 'gram', 'kg', 'ml', 'litre'];
    if (in_array($body['unit_type'], $validUnitTypes, true)) {
        $fields[] = 'unit_type = :unit_type';
        $params['unit_type'] = (string) $body['unit_type'];
    }
    // Unrecognized value: silently skipped, field left unchanged — same
    // "cosmetic, don't error the save" stance as menu-items-create.php.
}
if (array_key_exists('unit_quantity', $body)) {
    $fields[] = 'unit_quantity = :unit_quantity';
    $params['unit_quantity'] = $body['unit_quantity'] !== '' && $body['unit_quantity'] !== null
        ? mb_substr(trim((string) $body['unit_quantity']), 0, 20) : null;
}
if (array_key_exists('available_from', $body)) {
    $fields[] = 'available_from = :available_from';
    $params['available_from'] = $body['available_from'] !== '' && $body['available_from'] !== null
        ? (string) $body['available_from'] : null;
}
if (array_key_exists('available_until', $body)) {
    $fields[] = 'available_until = :available_until';
    $params['available_until'] = $body['available_until'] !== '' && $body['available_until'] !== null
        ? (string) $body['available_until'] : null;
}
if (array_key_exists('is_bestseller', $body) && $body['is_bestseller'] !== null) {
    $fields[] = 'is_bestseller = :is_bestseller';
    $params['is_bestseller'] = $body['is_bestseller'] ? 1 : 0;
}
if (array_key_exists('is_spicy', $body) && $body['is_spicy'] !== null) {
    $fields[] = 'is_spicy = :is_spicy';
    $params['is_spicy'] = $body['is_spicy'] ? 1 : 0;
}
if (array_key_exists('is_kids_choice', $body) && $body['is_kids_choice'] !== null) {
    $fields[] = 'is_kids_choice = :is_kids_choice';
    $params['is_kids_choice'] = $body['is_kids_choice'] ? 1 : 0;
}
if (array_key_exists('discount_percent', $body) && $body['discount_percent'] !== null) {
    $fields[] = 'discount_percent = :discount_percent';
    $params['discount_percent'] = max(0, min(90, (float) $body['discount_percent']));
}
if (array_key_exists('image_url', $body) && $body['image_url'] !== null) {
    // Same null-skip convention as every other field on this endpoint.
    // A true explicit-clear isn't reachable from this app today anyway —
    // ApiClient.kt's default (non-serializeNulls()) Gson instance omits
    // null fields from the JSON body entirely, same behavior
    // profile-update.php's kdoc already notes for logo_url/lat/lng.
    $fields[] = 'image_url = :image_url';
    $params['image_url'] = $body['image_url'] !== '' ? $body['image_url'] : null;
}

if (!empty($fields)) {
    $sql = 'UPDATE menu_items SET ' . implode(', ', $fields) . ' WHERE id = :id';
    $upd = $db->prepare($sql);
    $upd->execute($params);
}

// tags: only touched when the request body actually includes a `tags`
// key — the out-of-stock toggle call (just { "is_available": bool })
// and any other partial update must never wipe existing tags just
// because they didn't mention them. An explicit [] clears all tags.
if (array_key_exists('tags', $body) && is_array($body['tags'])) {
    set_menu_item_tags($itemId, array_map('strval', $body['tags']));
}

$fetch = $db->prepare('SELECT * FROM menu_items WHERE id = :id LIMIT 1');
$fetch->execute(['id' => $itemId]);
$row = $fetch->fetch();

respond_ok([
    'item' => [
        'id' => (int) $row['id'],
        'category_id' => (int) $row['category_id'],
        'name' => $row['name'],
        'description' => $row['description'],
        'price' => (float) $row['price'],
        'discount_percent' => (float) $row['discount_percent'],
        'is_veg' => (bool) $row['is_veg'],
        'image_url' => $row['image_url'],
        'is_available' => (bool) $row['is_available'],
        'is_recommended' => (bool) $row['is_recommended'],
        'is_bestseller' => (bool) $row['is_bestseller'],
        'is_spicy' => (bool) $row['is_spicy'],
        'is_kids_choice' => (bool) $row['is_kids_choice'],
        'prep_time_minutes' => (int) $row['prep_time_minutes'],
        'unit_type' => $row['unit_type'],
        'unit_quantity' => $row['unit_quantity'],
        'available_from' => $row['available_from'],
        'available_until' => $row['available_until'],
        'tags' => get_menu_item_tags($itemId),
    ],
]);
