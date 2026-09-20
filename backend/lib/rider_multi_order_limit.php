<?php
/**
 * Anydrop — Area-wise Rider Multi-Order Assignment Radius
 * (PENDING_FEATURES_PRIORITY_2026-09-12.md item #7b, migration 91).
 *
 * Single source of truth for "how close must a rider's existing
 * active-order restaurant(s) be to a NEW order's restaurant for that
 * rider to be offered/allowed to accept a second concurrent order" —
 * used by `lib/dispatch.php`'s find_eligible_riders() (system-offered
 * candidates) and the browse-and-accept path in
 * `api/v1/rider/orders-accept.php` (item #7a), so the two enforcement
 * points can never drift apart. Same one-function-shared-by-both-
 * callers reasoning `rider_cod_limit.php`'s own header gives.
 *
 * Mirrors `rider_cod_limit.php`'s resolution shape exactly (same
 * table shape, same walk-to-root-most-specific-wins rule, same
 * "no area assigned -> platform default" fallback) — the app owner's
 * 2026-09-13 decision was explicitly to reuse that pattern here too.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/settings.php';

if (!function_exists('resolve_area_rider_multi_order_radius_by_area_id')) {
    /**
     * Given a KNOWN area_id (riders.service_area_id), walks up its
     * full parent chain (City/Village -> District -> State) via
     * service_areas and returns the first active
     * area_rider_multi_order_radius row's radius_meters found, or null
     * if nothing anywhere up the chain has one.
     */
    function resolve_area_rider_multi_order_radius_by_area_id(PDO $db, int $areaId): ?int
    {
        $areaNodes = [];
        foreach ($db->query('SELECT id, parent_id FROM service_areas')->fetchAll() as $row) {
            $areaNodes[(int) $row['id']] = $row['parent_id'] !== null ? (int) $row['parent_id'] : null;
        }

        $cursor = $areaId;
        $seen = [];
        while ($cursor !== null && !isset($seen[$cursor])) {
            $seen[$cursor] = true;
            $stmt = $db->prepare(
                'SELECT radius_meters FROM area_rider_multi_order_radius WHERE area_id = :a AND is_active = 1 LIMIT 1'
            );
            $stmt->execute(['a' => $cursor]);
            $row = $stmt->fetch();
            if ($row) {
                return (int) $row['radius_meters'];
            }
            $cursor = $areaNodes[$cursor] ?? null;
        }
        return null;
    }
}

if (!function_exists('get_effective_rider_multi_order_radius_meters')) {
    /**
     * Resolves the meter radius that applies to a rider whose
     * `service_area_id` is $riderAreaId (pass null for a rider with no
     * area assigned yet — falls straight to the platform default).
     *
     * @return array{radius_meters: int, area_id: ?int, source: string}
     */
    function get_effective_rider_multi_order_radius_meters(PDO $db, ?int $riderAreaId): array
    {
        $platformDefault = (int) get_setting('rider_multi_order_radius_meters', 500);

        if ($riderAreaId === null) {
            return ['radius_meters' => $platformDefault, 'area_id' => null, 'source' => 'platform_default'];
        }

        $override = resolve_area_rider_multi_order_radius_by_area_id($db, $riderAreaId);
        if ($override === null) {
            return ['radius_meters' => $platformDefault, 'area_id' => null, 'source' => 'platform_default'];
        }

        return ['radius_meters' => $override, 'area_id' => $riderAreaId, 'source' => 'area_rule'];
    }
}

if (!function_exists('get_rider_max_active_orders')) {
    /**
     * Flat platform-wide hard cap (app-owner decision 2026-09-13: 3,
     * not area-configurable — see migration 91's header for why this
     * one setting is a plain get_setting() call and not a resolver).
     */
    function get_rider_max_active_orders(): int
    {
        return (int) get_setting('rider_max_active_orders', 3);
    }
}
