<?php
/**
 * GET /api/v1/search/search.php?q=&lat=&lng=
 * (Mapped from clean URL GET /search?q=&lat=&lng= per 02_API_Contract.md §2)
 * Auth: Customer token
 *
 * Searches restaurant names, cuisine tags, and menu item names.
 *
 * Response shape:
 *   data.restaurants  — restaurants ranked by relevance (name match > cuisine
 *                        match > dish match), each carrying `matched_dish`
 *                        when the match came from a menu item.
 *   data.items        — every menu item whose name matched the query, from
 *                        ANY restaurant (not just the top-ranked one), each
 *                        tagged with `restaurant_id` / `restaurant_name` so
 *                        the UI can show "from <Restaurant>" on the item card
 *                        and group "also available at" alternatives for the
 *                        same dish.
 *
 * This lets a search like "pizza" or a specific restaurant name surface
 * both that restaurant's own menu AND the same/similar dish from other
 * restaurants, each clearly tagged with its source restaurant.
 */

require_once __DIR__ . '/../../../config/database.php';
require_once __DIR__ . '/../../../lib/response.php';
require_once __DIR__ . '/../../../lib/auth.php';
require_once __DIR__ . '/../../../lib/favorites.php';
require_once __DIR__ . '/../../../lib/restaurant_status.php';
require_once __DIR__ . '/../../../lib/restaurant_closures.php';
require_once __DIR__ . '/../../../lib/offers.php';
require_once __DIR__ . '/../../../lib/menu_item_availability.php';
require_once __DIR__ . '/../../../lib/rate_limit_public.php';

header('Access-Control-Allow-Origin: *');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond_error('method_not_allowed', 405);
}

// Security-audit item #3 remainder (migration 90) — checked before any
// other work, same "cheap check first" placement as rider-signup.php's
// rate_limit_check_signup(). IP-keyed, independent of the customer-auth
// check below (second layer, not a substitute for it).
rate_limit_check_public('search');

$owner = require_auth('customer');
$savedRestaurants = get_saved_restaurant_ids((int) $owner['owner_id']);
$savedItems = get_saved_item_ids((int) $owner['owner_id']);

$q = trim((string) ($_GET['q'] ?? ''));
$lat = isset($_GET['lat']) ? (float) $_GET['lat'] : null;
$lng = isset($_GET['lng']) ? (float) $_GET['lng'] : null;

if ($q === '' || mb_strlen($q) < 2) {
    respond_ok(['restaurants' => [], 'items' => [], 'meta' => ['query' => $q]]);
}

$db = Database::get();
$like = '%' . $q . '%';

// 1) Restaurants matching by name or cuisine tags
$stmt = $db->prepare(
    "SELECT *, 'name' AS match_type, NULL AS matched_dish FROM restaurants
     WHERE status = 'approved' AND deleted_at IS NULL
       AND (name LIKE :q1 OR cuisine_tags LIKE :q2)"
);
$stmt->execute(['q1' => $like, 'q2' => $like]);
$byName = $stmt->fetchAll();

// 2) Restaurants matching via a menu item name (dish search, e.g. "biryani")
$stmt = $db->prepare(
    "SELECT DISTINCT r.*, 'dish' AS match_type,
        (SELECT mi2.name FROM menu_items mi2
         WHERE mi2.restaurant_id = r.id AND mi2.deleted_at IS NULL
           AND mi2.is_available = 1 AND mi2.name LIKE :q3
         LIMIT 1) AS matched_dish
     FROM restaurants r
     INNER JOIN menu_items mi ON mi.restaurant_id = r.id
     WHERE r.status = 'approved' AND r.deleted_at IS NULL
       AND mi.deleted_at IS NULL AND mi.is_available = 1
       AND mi.name LIKE :q"
);
$stmt->execute(['q' => $like, 'q3' => $like]);
$byDish = $stmt->fetchAll();

// Merge restaurants, name-matches take priority, no duplicate restaurants
$mergedRestaurants = [];
foreach ($byName as $r) {
    $mergedRestaurants[$r['id']] = $r;
}
foreach ($byDish as $r) {
    if (!isset($mergedRestaurants[$r['id']])) {
        $mergedRestaurants[$r['id']] = $r;
    }
}

$restaurantIds = array_map(fn($r) => (int) $r['id'], $mergedRestaurants);

// Fetch tags (Near & Fast / Pure Veg / Under ₹200 / Gold extra 10%) for all
// matched restaurants in one query, then group in PHP — avoids N+1 queries.
// Same pattern as restaurants/list.php. Missing this is what causes the
// Android client's Restaurant.tags to deserialize as null (Gson does not
// apply Kotlin default parameter values), crashing SearchResultsAdapter.
$tagsByRestaurant = [];
if (!empty($restaurantIds)) {
    $placeholders = implode(',', array_fill(0, count($restaurantIds), '?'));
    $tagStmt = $db->prepare(
        "SELECT rtm.restaurant_id, rt.name, rt.slug
         FROM restaurant_tag_map rtm
         INNER JOIN restaurant_tags rt ON rt.id = rtm.restaurant_tag_id
         WHERE rtm.restaurant_id IN ($placeholders)"
    );
    $tagStmt->execute(array_values($restaurantIds));
    foreach ($tagStmt->fetchAll() as $t) {
        $tagsByRestaurant[$t['restaurant_id']][] = ['name' => $t['name'], 'slug' => $t['slug']];
    }
}

// Gallery photos for the auto-advancing card carousel (§2.7) — same
// pattern as tags above, and same "missing this = null on the Android
// side" caveat noted in the comment above (RestaurantAdapter/
// SearchResultsAdapter both call `.orEmpty()` on it, so a missing key just
// silently falls back to the plain single-image card, no crash).
//
// Bug fix (mirrors restaurants/list.php's identical fix, same session,
// same app-owner report): read straight from `menu_items` instead of the
// never-synced `restaurant_gallery_photos` seed table, so the carousel
// always reflects whatever dish photos the owner currently has uploaded.
// See restaurants/list.php's comment on this same query for the full
// reasoning (no window function, MAX_GALLERY_PHOTOS cap in PHP, etc).
if (!defined('MAX_GALLERY_PHOTOS')) {
    define('MAX_GALLERY_PHOTOS', 6);
}
$galleryByRestaurant = [];
if (!empty($restaurantIds)) {
    $galleryStmt = $db->prepare(
        "SELECT restaurant_id, image_url, name AS dish_name, price
         FROM menu_items
         WHERE restaurant_id IN ($placeholders)
           AND deleted_at IS NULL
           AND is_available = 1
           AND image_url IS NOT NULL
           AND image_url <> ''
         ORDER BY restaurant_id, is_bestseller DESC, is_recommended DESC, updated_at DESC"
    );
    $galleryStmt->execute(array_values($restaurantIds));
    foreach ($galleryStmt->fetchAll() as $g) {
        $rid = $g['restaurant_id'];
        if (!isset($galleryByRestaurant[$rid])) {
            $galleryByRestaurant[$rid] = [];
        }
        if (count($galleryByRestaurant[$rid]) >= MAX_GALLERY_PHOTOS) {
            continue;
        }
        $galleryByRestaurant[$rid][] = [
            'image_url' => $g['image_url'],
            'dish_name' => $g['dish_name'],
            'price' => $g['price'] !== null ? (float) $g['price'] : null,
        ];
    }
}

$now = new DateTime();
$currentTime = $now->format('H:i:s');
$currentDow = (int) $now->format('N');
$currentDate = $now->format('Y-m-d');

// Scheduled closures (§3, today.md 2026-08-28, migration 58) — same
// batched IN(...) lookup as restaurants/list.php, folded into
// compute_restaurant_status() below so a restaurant on a scheduled
// holiday shows Closed here exactly the same way list.php already
// does (doc 60's "still open" gap — this closes it for the
// restaurant-results block; the items sub-block below is separate).
$closedByClosureSet = [];
if (!empty($restaurantIds)) {
    $closedByClosureSet = get_restaurants_with_active_closure($db, $restaurantIds, $currentDate, $currentDow);
}

$restaurantResults = [];
foreach ($mergedRestaurants as $r) {
    // Consolidated into compute_restaurant_status() (bugs.md §6.3
    // follow-up) — this file's own local compute_open_now() is gone;
    // restaurants/list.php and restaurants/menu.php use the same
    // function now, so all three surfaces can't drift apart.
    $statusFlags = compute_restaurant_status(
        $r,
        $currentTime,
        $currentDow,
        isset($closedByClosureSet[(int) $r['id']])
    );
    $isOpenNow = $statusFlags['is_open_now'];
    $isPaused = $statusFlags['is_paused'];

    $distanceKm = null;
    if ($lat !== null && $lng !== null && $r['latitude'] !== null && $r['longitude'] !== null) {
        $distanceKm = round(haversine_km($lat, $lng, (float) $r['latitude'], (float) $r['longitude']), 2);
    }

    $restaurantResults[] = [
        'id' => (int) $r['id'],
        'name' => $r['name'],
        'address' => $r['address'],
        'latitude' => $r['latitude'] !== null ? (float) $r['latitude'] : null,
        'longitude' => $r['longitude'] !== null ? (float) $r['longitude'] : null,
        'logo_url' => $r['logo_url'],
        'cover_url' => $r['cover_url'],
        'cuisine_tags' => $r['cuisine_tags'],
        'is_veg_only' => (bool) $r['is_veg_only'],
        'min_order_amount' => (float) $r['min_order_amount'],
        'rating_avg' => (float) $r['rating_avg'],
        'rating_count' => (int) ($r['rating_count'] ?? 0),
        'distance_km' => $distanceKm,
        'estimated_delivery_minutes' => $distanceKm !== null ? (int) round(15 + $distanceKm * 4) : null,
        'is_open_now' => $isOpenNow,
        'is_paused' => $isPaused,
        'offer_badge_text' => $r['offer_badge_text'] ?? null,
        'tags' => $tagsByRestaurant[$r['id']] ?? [],
        'gallery' => $galleryByRestaurant[$r['id']] ?? [],
        'match_type' => $r['match_type'],
        'matched_dish' => $r['matched_dish'],
        'is_saved' => isset($savedRestaurants[(int) $r['id']]),
    ];
}

usort($restaurantResults, function ($a, $b) {
    if ($a['match_type'] !== $b['match_type']) {
        return $a['match_type'] === 'name' ? -1 : 1;
    }
    if ($a['distance_km'] !== null && $b['distance_km'] !== null) {
        return $a['distance_km'] <=> $b['distance_km'];
    }
    return $b['rating_avg'] <=> $a['rating_avg'];
});

// ------------------------------------------------------------------
// 3) Items block — every available menu item matching the query BY
//    NAME, from any approved restaurant (not limited to the restaurants
//    matched above), each tagged with its restaurant so the app can show
//    "from <Restaurant Name>" and group same-named dishes as
//    "also available at" alternatives.
// ------------------------------------------------------------------
$itemStmt = $db->prepare(
    "SELECT mi.*, r.id AS r_id, r.name AS r_name, r.logo_url AS r_logo_url,
            r.rating_avg AS r_rating_avg, r.latitude AS r_lat, r.longitude AS r_lng,
            r.operational_status AS r_operational_status, r.opening_time AS r_opening_time,
            r.closing_time AS r_closing_time, r.working_days AS r_working_days,
            r.temp_closed_until AS r_temp_closed_until
     FROM menu_items mi
     INNER JOIN restaurants r ON r.id = mi.restaurant_id
     WHERE r.status = 'approved' AND r.deleted_at IS NULL
       AND mi.deleted_at IS NULL AND mi.is_available = 1
       AND mi.name LIKE :q
     ORDER BY mi.name ASC"
);
$itemStmt->execute(['q' => $like]);
$rawItems = $itemStmt->fetchAll();

// Offers Engine badge (app owner ask, 2026-08-25) — same per-restaurant
// caching pattern as home/popular-items.php's identical addition;
// category-scoped matching skipped here for the same reason (item-
// scoped/restaurant-wide offers still badge correctly).
$browsableOffersByRestaurant = [];
$comboIndexByRestaurant = [];
foreach ($rawItems as $it) {
    $rid = (int) $it['r_id'];
    if (!isset($browsableOffersByRestaurant[$rid])) {
        $browsableOffersByRestaurant[$rid] = get_browsable_offers_for_restaurant($db, $rid, (int) $owner['owner_id']);
        // docs/40 Step 6 — see index_combo_offers()'s own kdoc.
        $comboIndexByRestaurant[$rid] = index_combo_offers($db, $browsableOffersByRestaurant[$rid]);
    }
}

// Scheduled closures (§3, today.md 2026-08-28, migration 58) — same
// batched IN(...) lookup as the restaurant-results block above, keyed
// off the distinct restaurant ids actually present in $rawItems (not
// $restaurantIds — a cross-restaurant dish match can surface a
// restaurant that never matched by name/cuisine/dish directly above).
// Closes the other half of doc 60's "still open" gap for search.php.
$itemRestaurantIds = array_values(array_unique(array_map(fn($it) => (int) $it['r_id'], $rawItems)));
$closedByClosureSetForItems = [];
if (!empty($itemRestaurantIds)) {
    $closedByClosureSetForItems = get_restaurants_with_active_closure($db, $itemRestaurantIds, $currentDate, $currentDow);
}

$items = [];
foreach ($rawItems as $it) {
    // doc 68's own "Explicitly known, NOT fixed this session" follow-up:
    // the SQL above only filters `is_available = 1`, so an item outside
    // its `available_from`/`available_until` window (migration 62) still
    // reached this point and would have shown as a normal, orderable
    // result — checkout still blocked it via price_cart(), but the
    // search card itself lied. This endpoint never surfaces unavailable
    // items at all (unlike restaurants/menu.php's grey-out treatment),
    // so a currently-out-of-window item is simply excluded here too,
    // same as an is_available = 0 item already was by the SQL filter.
    if (!is_menu_item_available_now($it)) {
        continue;
    }

    $rArr = [
        'operational_status' => $it['r_operational_status'],
        'opening_time' => $it['r_opening_time'],
        'closing_time' => $it['r_closing_time'],
        'working_days' => $it['r_working_days'],
        'temp_closed_until' => $it['r_temp_closed_until'],
    ];
    $isOpenNow = compute_restaurant_status(
        $rArr,
        $currentTime,
        $currentDow,
        isset($closedByClosureSetForItems[(int) $it['r_id']])
    )['is_open_now'];

    $distanceKm = null;
    if ($lat !== null && $lng !== null && $it['r_lat'] !== null && $it['r_lng'] !== null) {
        $distanceKm = round(haversine_km($lat, $lng, (float) $it['r_lat'], (float) $it['r_lng']), 2);
    }

    $items[] = [
        'id' => (int) $it['id'],
        'name' => $it['name'],
        'description' => $it['description'],
        'price' => (float) $it['price'],
        'discount_percent' => (float) $it['discount_percent'],
        'is_veg' => (bool) $it['is_veg'],
        'image_url' => $it['image_url'],
        'is_recommended' => (bool) $it['is_recommended'],
        'is_bestseller' => (bool) $it['is_bestseller'],
        // migration 94, item #17 — see restaurants/menu.php's kdoc.
        'unit_type' => $it['unit_type'],
        'unit_quantity' => $it['unit_quantity'] ?? null,
        // The tag the UI shows on every item card, e.g. "from Burger King"
        'restaurant_id' => (int) $it['r_id'],
        'restaurant_name' => $it['r_name'],
        'restaurant_logo_url' => $it['r_logo_url'],
        'restaurant_rating' => (float) $it['r_rating_avg'],
        'restaurant_is_open_now' => $isOpenNow,
        'distance_km' => $distanceKm,
        // True when this item's restaurant is NOT one of the restaurants
        // that matched the query directly (i.e. it showed up only because
        // the dish name matched) — the app can label this group
        // "Also available at" to distinguish from the searched restaurant's
        // own menu.
        'is_cross_restaurant_match' => !in_array((int) $it['r_id'], $restaurantIds, true),
        'is_saved' => isset($savedItems[(int) $it['id']]),
        'offer_tag' => ($badgeOffer = pick_item_badge_offer($browsableOffersByRestaurant[(int) $it['r_id']], (int) $it['id'], null, $comboIndexByRestaurant[(int) $it['r_id']]['index']))
            ? offer_badge_label($badgeOffer, (int) $it['id'], $comboIndexByRestaurant[(int) $it['r_id']]['names']) : null,
    ];
}

// Rank items: same restaurant as the top restaurant match first, then by
// distance, then rating — so a restaurant-name search shows that
// restaurant's own items first, followed by the same dish elsewhere.
usort($items, function ($a, $b) {
    if ($a['is_cross_restaurant_match'] !== $b['is_cross_restaurant_match']) {
        return $a['is_cross_restaurant_match'] ? 1 : -1;
    }
    if ($a['distance_km'] !== null && $b['distance_km'] !== null) {
        return $a['distance_km'] <=> $b['distance_km'];
    }
    return $b['restaurant_rating'] <=> $a['restaurant_rating'];
});

respond_ok([
    'restaurants' => $restaurantResults,
    'items' => $items,
    'meta' => ['query' => $q, 'total_restaurants' => count($restaurantResults), 'total_items' => count($items)],
]);

function haversine_km(float $lat1, float $lon1, float $lat2, float $lon2): float
{
    $earthRadius = 6371;
    $dLat = deg2rad($lat2 - $lat1);
    $dLon = deg2rad($lon2 - $lon1);
    $a = sin($dLat / 2) * sin($dLat / 2)
        + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLon / 2) * sin($dLon / 2);
    $c = 2 * atan2(sqrt($a), sqrt(1 - $a));
    return $earthRadius * $c;
}
