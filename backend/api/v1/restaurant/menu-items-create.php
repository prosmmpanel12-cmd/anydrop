<?php
/**
 * POST /api/v1/restaurant/menu-items-create.php
 * Auth: Restaurant token
 * Request: { "category_id": int, "name": "...", "price": number,
 *            "description"?: string, "is_veg"?: bool,
 *            "prep_time_minutes"?: int,
 *            "unit_type"?: "piece"|"plate"|"bowl"|"dozen"|"gram"|"kg"|"ml"|"litre",
 *            "unit_quantity"?: string,
 *            "available_from"?: "HH:MM", "available_until"?: "HH:MM",
 *            "is_bestseller"?: bool, "is_spicy"?: bool,
 *            "is_kids_choice"?: bool, "discount_percent"?: number }
 * Response: { "item": {...} }
 *
 * unit_type/unit_quantity (2026-09-15, migration 94, item #17) —
 * DISPLAY-ONLY. unit_type defaults to 'piece' (the schema default,
 * matching every item created before this existed) if omitted or
 * unrecognized — never respond_error for a bad value here, since this
 * is cosmetic, not something worth blocking item creation over.
 * unit_quantity is a free-text label ("500", "1", "2 pcs") shown
 * alongside unit_type's fixed word — see lib/orders.php's price_cart()
 * kdoc for why this never touches pricing math.
 *
 * category_id must belong to the calling restaurant — checked explicitly
 * rather than trusted, same defense-in-depth as orders-status.php's
 * restaurant_id ownership check on orders.
 *
 * is_bestseller/is_spicy/is_kids_choice/discount_percent (2026-09-19,
 * item #22) — now restaurant-settable at creation, same as any other
 * optional field here; all 4 default to their schema defaults (0/0/0/0.0)
 * when omitted, matching every item created before this existed.
 * discount_percent is clamped to 0-90 (same range
 * auto-update-bestseller-discount.php's now-retired demo logic used),
 * not validated as a hard error, since an out-of-range value is a client
 * bug worth silently correcting rather than blocking item creation over.
 * `is_recommended` still has no restaurant-facing control — left as a
 * schema-default-only field, no UI or product decision for it exists yet.
 *
 * available_from/available_until (today.md §1, migration 62): optional
 * daily recurring time window (e.g. a breakfast item, 07:00-11:00).
 * Both null (the default, omitted entirely) means no restriction — see
 * lib/menu_item_availability.php's kdoc for the exact semantics,
 * including the overnight-wraparound case. Either can be sent alone
 * (a half-open window is treated as "no restriction" by that same
 * function, so no validation error here for that case) — a client
 * that wants a real window should always send both together.
 *
 * image_url (optional): the app-owner real-device-feedback item 4 photo
 * upload. menu-item-photo-upload.php uploads the file and returns this
 * path first; the client then sends it here as an ordinary string field,
 * same upload-then-save split as logo_url on profile-update.php. Not
 * validated as a real path (no ownership check needed — unlike
 * category_id, this can't be pointed at another restaurant's data, it's
 * just a relative file path).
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

$body = get_json_body();
require_fields($body, ['category_id', 'name', 'price']);

$categoryId = (int) $body['category_id'];
$name = trim((string) $body['name']);
$price = (float) $body['price'];
$description = isset($body['description']) && $body['description'] !== '' ? (string) $body['description'] : null;
$isVeg = array_key_exists('is_veg', $body) ? (bool) $body['is_veg'] : true;
$prepTimeMinutes = isset($body['prep_time_minutes']) && $body['prep_time_minutes'] !== null
    ? (int) $body['prep_time_minutes']
    : 15;
$imageUrl = isset($body['image_url']) && $body['image_url'] !== '' ? (string) $body['image_url'] : null;
// available_from/available_until: "HH:MM" or "HH:MM:SS" from the client,
// stored as-is (MySQL TIME accepts either). Empty string treated same as
// absent — null, no restriction — so a client that sends "" rather than
// omitting the key doesn't accidentally create a same-value (no-op)
// window that is_menu_item_available_now() would then treat as
// "always available" anyway, but storing null is the honest value.
$availableFrom = isset($body['available_from']) && $body['available_from'] !== '' ? (string) $body['available_from'] : null;
$availableUntil = isset($body['available_until']) && $body['available_until'] !== '' ? (string) $body['available_until'] : null;
// unit_type/unit_quantity (migration 94, item #17) — display-only, never
// read by price_cart(). Unrecognized/omitted unit_type silently falls
// back to the schema default ('piece') rather than erroring — cosmetic
// field, not worth blocking item creation for a bad enum value.
$validUnitTypes = ['piece', 'plate', 'bowl', 'dozen', 'gram', 'kg', 'ml', 'litre'];
$unitType = isset($body['unit_type']) && in_array($body['unit_type'], $validUnitTypes, true)
    ? (string) $body['unit_type']
    : 'piece';
$unitQuantity = isset($body['unit_quantity']) && trim((string) $body['unit_quantity']) !== ''
    ? mb_substr(trim((string) $body['unit_quantity']), 0, 20)
    : null;
// tags: food_category slugs (e.g. ["pizza", "onion", "capsicum"]) — same
// mechanism the Customer app's Home category chips already read from
// (menu_item_categories, see lib/menu_item_tags.php). Optional; unknown
// slugs are silently dropped rather than erroring.
$tags = isset($body['tags']) && is_array($body['tags']) ? array_map('strval', $body['tags']) : [];
// item #22 (2026-09-19) — restaurant-settable bestseller/spicy/
// kids-choice/discount. Same array_key_exists-then-cast pattern as
// is_veg above; discount_percent clamped 0-90 rather than validated as
// a hard error, matching the retired demo cron's own clamp range.
$isBestseller = array_key_exists('is_bestseller', $body) ? (bool) $body['is_bestseller'] : false;
$isSpicy = array_key_exists('is_spicy', $body) ? (bool) $body['is_spicy'] : false;
$isKidsChoice = array_key_exists('is_kids_choice', $body) ? (bool) $body['is_kids_choice'] : false;
$discountPercent = array_key_exists('discount_percent', $body) && $body['discount_percent'] !== null
    ? max(0, min(90, (float) $body['discount_percent']))
    : 0.0;

if ($name === '' || $price <= 0) {
    respond_error('validation_error', 422, ['fields' => ['name', 'price']]);
}

$db = Database::get();

$catStmt = $db->prepare('SELECT id FROM menu_categories WHERE id = :id AND restaurant_id = :rid LIMIT 1');
$catStmt->execute(['id' => $categoryId, 'rid' => $restaurantId]);
if (!$catStmt->fetch()) {
    respond_error('invalid_category', 422, ['fields' => ['category_id']]);
}

$insert = $db->prepare(
    'INSERT INTO menu_items
        (restaurant_id, category_id, name, description, price, discount_percent,
         is_veg, image_url, is_available, is_recommended, is_bestseller, is_spicy,
         is_kids_choice, prep_time_minutes,
         unit_type, unit_quantity, available_from, available_until)
     VALUES
        (:rid, :cid, :name, :description, :price, :discount_percent,
         :is_veg, :image_url, 1, 0, :is_bestseller, :is_spicy,
         :is_kids_choice, :prep_time_minutes,
         :unit_type, :unit_quantity, :available_from, :available_until)'
);
$insert->execute([
    'rid' => $restaurantId,
    'cid' => $categoryId,
    'name' => $name,
    'description' => $description,
    'price' => $price,
    'discount_percent' => $discountPercent,
    'is_veg' => $isVeg ? 1 : 0,
    'image_url' => $imageUrl,
    'is_bestseller' => $isBestseller ? 1 : 0,
    'is_spicy' => $isSpicy ? 1 : 0,
    'is_kids_choice' => $isKidsChoice ? 1 : 0,
    'prep_time_minutes' => $prepTimeMinutes,
    'unit_type' => $unitType,
    'unit_quantity' => $unitQuantity,
    'available_from' => $availableFrom,
    'available_until' => $availableUntil,
]);
$newId = (int) $db->lastInsertId();

if (!empty($tags)) {
    set_menu_item_tags($newId, $tags);
}

respond_ok([
    'item' => [
        'id' => $newId,
        'category_id' => $categoryId,
        'name' => $name,
        'description' => $description,
        'price' => $price,
        'discount_percent' => $discountPercent,
        'is_veg' => $isVeg,
        'image_url' => $imageUrl,
        'is_available' => true,
        'is_recommended' => false,
        'is_bestseller' => $isBestseller,
        'is_spicy' => $isSpicy,
        'is_kids_choice' => $isKidsChoice,
        'prep_time_minutes' => $prepTimeMinutes,
        'unit_type' => $unitType,
        'unit_quantity' => $unitQuantity,
        'available_from' => $availableFrom,
        'available_until' => $availableUntil,
        'tags' => get_menu_item_tags($newId),
    ],
], 201);
