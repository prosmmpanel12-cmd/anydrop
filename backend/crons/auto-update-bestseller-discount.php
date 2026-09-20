<?php
/**
 * Anydrop — Auto Demo Data Seeder (Restaurant Tags)
 *
 * RETIRED 2026-09-19 (item #22 decision, see
 * docs/156_Handover_2026-09-19_Item22_BestsellerSpicyKidsDiscountControls_Built.md
 * and docs/157_Handover_2026-09-19_OfferStripSeedingRemoved.md):
 * this script used to ALSO randomly set is_bestseller/discount_percent/
 * is_spicy/is_kids_choice on every menu item, every run, as a demo/test
 * placeholder — retired first, see doc 156. **Second retirement, same
 * day:** the app owner also asked to drop the "restaurant offers" strip
 * seeding (the fake "60% OFF up to ₹120"-style text this script used to
 * insert into `restaurant_offers` for any restaurant with zero rows
 * there) rather than keep showing placeholder text with no real discount
 * behind it. Real, working coupon-based offers already exist —
 * `offers-create.php`/`offers-list.php`/`offers-update.php` write to the
 * separate `promo_offers` table and are untouched by any of this;
 * `restaurant_offers` (the table this script used to seed) only ever
 * fed a cosmetic strip on the restaurant page with no admin/restaurant
 * control to write real content into it, so removing the seed just
 * means that strip now stays empty until a real control exists for it,
 * rather than showing fake demo text indefinitely.
 *
 * Unlike seed-test-data.php / seed-admin.php (one-time, refuses to run
 * twice), THIS script is still safe to run repeatedly for what remains.
 *
 * WHAT IT DOES NOW
 * ----------------
 * 1. "Frequently reordered" / "No packaging charges" restaurant tags (added
 *    2026-08-09, features.md §6) — reuses the existing generic
 *    restaurant_tags/restaurant_tag_map mechanism (migration 05), not a new
 *    boolean column. Full recompute of just these two tag ids on every run
 *    (old mappings for just these two tag ids cleared first) — this is
 *    restaurant-level, not per-item, and there's no restaurant-side manual
 *    control for these two tags yet, so recomputing them each run doesn't
 *    conflict with anything real (same reasoning doc 156 already applied
 *    when this script's per-item steps were retired). Still a demo/test
 *    placeholder in the same sense as the two retired features above —
 *    kept only because nothing has asked to remove it yet, not because
 *    it's meaningfully different from what was just removed.
 *
 * USAGE (run via browser, same convention as the other scripts/*.php):
 *   http://localhost:8080/anydrop/crons/auto-update-bestseller-discount.php?key=SEED_ME
 *
 * MOVED (2026-09-12) from scripts/ to crons/ — this codebase's
 * "repeatedly run / launch-safe" scripts live here now (see
 * crons/README.md), one-time/destructive/manual ones stay in scripts/.
 *
 * Optional tuning params (all optional, sensible defaults applied):
 *   &frequently_reordered_ratio=0.6   fraction of restaurants tagged "Frequently reordered" (default 0.6 = 60%)
 *   &no_packaging_ratio=0.5           fraction of restaurants tagged "No packaging charges" (default 0.5 = 50%)
 *
 * bestseller_top / discount_percent / discount_ratio / spicy_ratio /
 * kids_ratio / offer_count params were REMOVED along with the steps they
 * tuned — passing them is now silently ignored rather than erroring,
 * same "don't break an old bookmarked URL over a harmless leftover query
 * param" stance this codebase takes elsewhere.
 *
 * NOT RENAMED despite no longer touching bestseller/discount/offers at
 * all — keeping the filename stable avoids breaking whatever external
 * pinger/bookmark already hits this URL; the docblock is what tells the
 * real story now.
 *
 * This file is NOT deleted (unlike the one-time seed scripts) since it's
 * meant to be re-run — but it IS gated behind ?key=SEED_ME just like the
 * others, so don't leave it reachable on a public InfinityFree deploy
 * without at least changing that key.
 */

require_once __DIR__ . '/../config/database.php';

$seedKey = $_GET['key'] ?? '';
if ($seedKey !== 'SEED_ME') {
    http_response_code(403);
    echo 'Forbidden. Pass ?key=SEED_ME to run this script.';
    exit;
}

$freqReorderedRatio = max(0, min(1, (float) ($_GET['frequently_reordered_ratio'] ?? 0.6)));
$noPackagingRatio   = max(0, min(1, (float) ($_GET['no_packaging_ratio'] ?? 0.5)));

$db = Database::get();

header('Content-Type: text/plain');

$restaurants = $db->query("SELECT id, name FROM restaurants WHERE deleted_at IS NULL")->fetchAll();
if (!$restaurants) {
    echo "No restaurants found. Nothing to do.\n";
    exit;
}

$totalFreqReorderedTagged = 0;
$totalNoPackagingTagged   = 0;

// ---- Step 1 setup: look up the two restaurant_tags ids once (from
// 14_migration_restaurant_offers_and_tags.sql) and clear existing mappings
// for just these two tags across all restaurants, so this step is a full
// recompute each run. ----
$freqReorderedTagId = (int) ($db->query(
    "SELECT id FROM restaurant_tags WHERE slug = 'frequently_reordered' LIMIT 1"
)->fetchColumn() ?: 0);
$noPackagingTagId = (int) ($db->query(
    "SELECT id FROM restaurant_tags WHERE slug = 'no_packaging_charges' LIMIT 1"
)->fetchColumn() ?: 0);

if ($freqReorderedTagId > 0 && $noPackagingTagId > 0) {
    $db->prepare("DELETE FROM restaurant_tag_map WHERE restaurant_tag_id IN (?, ?)")
       ->execute([$freqReorderedTagId, $noPackagingTagId]);
} else {
    // Migration 14 hasn't run yet — skip Step 1 entirely rather than error.
    echo "Note: 'frequently_reordered'/'no_packaging_charges' restaurant_tags rows not found — "
       . "run 14_migration_restaurant_offers_and_tags.sql first. Skipping Step 1 (restaurant tags) this run.\n\n";
}

foreach ($restaurants as $restaurant) {
    $restaurantId = (int) $restaurant['id'];

    // ---- Step 1: "Frequently reordered" / "No packaging charges"
    // restaurant tags — demo placeholder only (see file header §1). ----
    $taggedFreqReordered = false;
    $taggedNoPackaging = false;
    if ($freqReorderedTagId > 0 && $noPackagingTagId > 0) {
        if (mt_rand() / mt_getrandmax() < $freqReorderedRatio) {
            $db->prepare(
                "INSERT IGNORE INTO restaurant_tag_map (restaurant_id, restaurant_tag_id) VALUES (?, ?)"
            )->execute([$restaurantId, $freqReorderedTagId]);
            $taggedFreqReordered = true;
            $totalFreqReorderedTagged++;
        }
        if (mt_rand() / mt_getrandmax() < $noPackagingRatio) {
            $db->prepare(
                "INSERT IGNORE INTO restaurant_tag_map (restaurant_id, restaurant_tag_id) VALUES (?, ?)"
            )->execute([$restaurantId, $noPackagingTagId]);
            $taggedNoPackaging = true;
            $totalNoPackagingTagged++;
        }
    }

    echo sprintf(
        "Restaurant #%d (%s): tags: %s%s%s.\n",
        $restaurantId,
        $restaurant['name'],
        $taggedFreqReordered ? 'Frequently reordered' : '(none)',
        $taggedFreqReordered && $taggedNoPackaging ? ' + ' : '',
        $taggedNoPackaging ? 'No packaging charges' : ($taggedFreqReordered ? '' : '')
    );
}

echo "\nDone. Total: $totalFreqReorderedTagged restaurant(s) tagged 'Frequently reordered', "
   . "$totalNoPackagingTagged restaurant(s) tagged 'No packaging charges', across "
   . count($restaurants) . " restaurant(s).\n";
echo "Re-run this any time — this step is a tag-recompute only. This script no longer touches "
   . "is_bestseller/discount_percent/is_spicy/is_kids_choice on any menu item (retired 2026-09-19 — "
   . "restaurants set those manually from the app) or restaurant_offers (retired 2026-09-19 — "
   . "that cosmetic strip stays empty until a real control exists for it).\n";
