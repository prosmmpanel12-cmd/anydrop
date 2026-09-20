<?php
/**
 * Anydrop — Commission Rate Resolution (recall.md Phase C item 20-23,
 * migration 38).
 *
 * Single source of truth for "what commission % applies to this line
 * item", used by lib/orders.php's price_cart() (per-line, at order
 * time) and any future admin commission-preview UI, so pricing and
 * display can never drift apart — same "one function, two callers"
 * pattern as lib/cod_rules.php / lib/payment_restrictions.php.
 *
 * Priority, most specific first:
 *   1. commission_rules row matching (this category, this area OR any ancestor area)
 *   2. commission_rules row matching (this category, any area)
 *   3. commission_rules row matching (any category, this area OR any ancestor area)
 *   4. restaurants.commission_percent      — existing flat per-restaurant override
 *   5. app_settings.commission_default_percent — existing platform default
 *
 * "This area" = the RESTAURANT's own service_areas node
 * (restaurants.area_id), not the customer's delivery area — commission
 * is a platform/restaurant revenue-share question tied to where the
 * restaurant operates, not where a given order is being delivered.
 *
 * Item #10 (2026-09-13): Tiers 1 and 3 now walk up
 * service_areas.parent_id from the restaurant's own area to the root
 * (via commission_area_walk_chain() below) rather than matching only
 * the restaurant's exact area_id — a City-level commission rule now
 * flows down to that city's own Areas, matching how
 * area_pricing_rules/area_cod_rules/payment_restrictions already
 * behave. The restaurant's own Area node is still checked first (most
 * specific wins); a rule on an ancestor node only applies when the
 * restaurant's own node has none.
 *
 * A menu item can carry more than one food_category (many-to-many via
 * menu_item_categories) — when a line item's categories match more
 * than one rule at the SAME specificity level with different rates,
 * the HIGHEST rate wins (protects platform revenue; a judgement call,
 * not something the owner explicitly specified — flag for review if a
 * different tie-break is wanted, e.g. lowest, or requiring a single
 * category per item).
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/settings.php';

if (!function_exists('get_food_category_ids_for_menu_item')) {
    /** @return int[] */
    function get_food_category_ids_for_menu_item(PDO $db, int $menuItemId): array
    {
        $stmt = $db->prepare('SELECT food_category_id FROM menu_item_categories WHERE menu_item_id = :mid');
        $stmt->execute(['mid' => $menuItemId]);
        return array_map('intval', array_column($stmt->fetchAll(), 'food_category_id'));
    }
}

if (!function_exists('commission_area_walk_chain')) {
    /**
     * Item #10 (pending-features priority list, 2026-09-13; see
     * docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md,
     * item P0-3, for the full writeup). Before this, Tiers 1 and 3
     * below only ever checked `area_id = $restaurantAreaId` exactly —
     * a commission rule set on a City node never reached that city's
     * own Areas the way an area_pricing_rules/area_cod_rules/
     * payment_restrictions rule already does, via each of those files'
     * own near-identical "walk service_areas.parent_id to the root"
     * loop (delivery_pricing.php's resolve_area_pricing_rule_row(),
     * cod_rules.php's resolve_area_cod_rule_by_area_id(),
     * payment_restrictions.php's equivalent). This is that same walk,
     * written here rather than imported from one of those 3 files,
     * matching this codebase's own established convention of each
     * hierarchical-rule file keeping its own copy of the walk (the 3
     * existing ones don't share one either) — extracting a shared
     * utility now would mean touching 3 already-working files for a
     * single-file fix, out of scope for this item.
     *
     * Unlike the other 3 systems (which each resolve directly to a
     * single winning ROW), this returns the ordered chain of area ids
     * from $areaId up to the root, most-specific first — because
     * commission's Tier 1/2/3 structure needs to check a
     * category+area COMBINATION at each node before falling back to
     * area-only, so the row-selection logic has to stay in the caller
     * (get_effective_commission_rate() below), not be resolved here.
     *
     * @return int[] e.g. [areaId, itsParentId, itsGrandparentId, ...]
     */
    function commission_area_walk_chain(PDO $db, int $areaId): array
    {
        $areaNodes = [];
        foreach ($db->query('SELECT id, parent_id FROM service_areas')->fetchAll() as $row) {
            $areaNodes[(int) $row['id']] = $row['parent_id'] !== null ? (int) $row['parent_id'] : null;
        }

        $chain = [];
        $cursor = $areaId;
        $seen = [];
        while ($cursor !== null && !isset($seen[$cursor])) {
            $seen[$cursor] = true;
            $chain[] = $cursor;
            $cursor = $areaNodes[$cursor] ?? null;
        }
        return $chain;
    }
}

if (!function_exists('get_effective_commission_rate')) {
    /**
     * Resolves the commission percent for one line item.
     *
     * @param int[] $foodCategoryIds This line item's category ids (may be empty — an
     *   uncategorised item just skips straight to the restaurant-flat/platform-default tiers).
     * @param int|null $restaurantAreaId restaurants.area_id for the restaurant selling this item.
     * @param float|null $restaurantFlatPercent restaurants.commission_percent for this restaurant.
     * @return array{percent: float, source: string, rule_id: ?int}
     *   source is one of: 'category_area_rule' | 'category_rule' | 'area_rule' | 'restaurant_flat' | 'platform_default'
     */
    function get_effective_commission_rate(
        PDO $db,
        array $foodCategoryIds,
        ?int $restaurantAreaId,
        ?float $restaurantFlatPercent
    ): array {
        $platformDefault = (float) get_setting('commission_default_percent', 15);

        // Item #10 — the restaurant's own area PLUS every ancestor up to
        // the root (City → State → ... however deep service_areas goes),
        // most-specific first. A rule on any node in this chain now
        // reaches this restaurant, matching how area_pricing_rules/
        // area_cod_rules/payment_restrictions already behave. Empty
        // array (not just null) when $restaurantAreaId is null, so
        // Tiers 1 and 3 below can uniformly loop over "the chain"
        // without a separate null-check branch.
        $areaChain = $restaurantAreaId !== null ? commission_area_walk_chain($db, $restaurantAreaId) : [];

        // Tier 1 + 2: category-scoped rules (with or without an area match),
        // only relevant if this line item actually has categories.
        if (!empty($foodCategoryIds)) {
            $placeholders = implode(',', array_fill(0, count($foodCategoryIds), '?'));

            // Tier 1 — category AND area both match. Walks the area
            // chain most-specific-first, so a restaurant's own Area
            // node is checked before its City, before its State, etc.
            // — the first node (anywhere in the chain) with a matching
            // category rule wins; we do not keep searching the rest of
            // the chain once one node has a hit, even if a higher node
            // would technically also match, since a closer node is
            // more specific and previously-established behavior only
            // ever checked the restaurant's own exact area anyway (a
            // walk should only ever ADD coverage for an otherwise
            // -unconfigured node, not change which single winning
            // rule is picked once one is found).
            foreach ($areaChain as $chainAreaId) {
                $stmt = $db->prepare(
                    "SELECT id, commission_percent FROM commission_rules
                     WHERE is_active = 1 AND area_id = ? AND food_category_id IN ($placeholders)
                     ORDER BY commission_percent DESC LIMIT 1"
                );
                $stmt->execute(array_merge([$chainAreaId], $foodCategoryIds));
                $row = $stmt->fetch();
                if ($row) {
                    return ['percent' => (float) $row['commission_percent'], 'source' => 'category_area_rule', 'rule_id' => (int) $row['id']];
                }
            }

            // Tier 2 — category matches, any area (area_id IS NULL rows only —
            // an area-specific-but-different-area row must NOT apply here).
            $stmt = $db->prepare(
                "SELECT id, commission_percent FROM commission_rules
                 WHERE is_active = 1 AND area_id IS NULL AND food_category_id IN ($placeholders)
                 ORDER BY commission_percent DESC LIMIT 1"
            );
            $stmt->execute($foodCategoryIds);
            $row = $stmt->fetch();
            if ($row) {
                return ['percent' => (float) $row['commission_percent'], 'source' => 'category_rule', 'rule_id' => (int) $row['id']];
            }
        }

        // Tier 3 — area matches, any category (category_id IS NULL rows
        // only). Same most-specific-first area-chain walk as Tier 1.
        foreach ($areaChain as $chainAreaId) {
            $stmt = $db->prepare(
                'SELECT id, commission_percent FROM commission_rules
                 WHERE is_active = 1 AND food_category_id IS NULL AND area_id = :aid LIMIT 1'
            );
            $stmt->execute(['aid' => $chainAreaId]);
            $row = $stmt->fetch();
            if ($row) {
                return ['percent' => (float) $row['commission_percent'], 'source' => 'area_rule', 'rule_id' => (int) $row['id']];
            }
        }

        // Tier 4 — restaurant's own flat override (existing behaviour, unchanged).
        if ($restaurantFlatPercent !== null) {
            return ['percent' => $restaurantFlatPercent, 'source' => 'restaurant_flat', 'rule_id' => null];
        }

        // Tier 5 — platform default.
        return ['percent' => $platformDefault, 'source' => 'platform_default', 'rule_id' => null];
    }
}
