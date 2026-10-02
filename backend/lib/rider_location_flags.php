<?php
/**
 * Rider location fraud-flag decision — PENDING_FEATURES_PRIORITY item #4
 * (impossible-speed / large-jump detection), migration 89.
 *
 * Pure decision only: given the rider's previous stored position and a
 * new ping, returns 'impossible_speed', 'large_jump', or null. It never
 * writes, never throws to its caller's flow control, and never decides
 * what to DO about a flag — api/v1/rider/location.php stores the reason
 * on the rider_locations audit row and nothing else (no blocking, no
 * error to the rider, no notification).
 *
 * Both checks compare against the rider's previous ping (riders.last_lat
 * / last_lng / last_location_at — the always-on hot cache, updated by
 * every ping, not only order-attached ones). That baseline is only
 * meaningful if it is recent: a rider whose app was closed for an hour
 * and reopens across town has not teleported, so a previous ping older
 * than `rider_flag_baseline_max_age_sec` is ignored entirely.
 *
 * Order of checks matters when a ping trips both: impossible_speed is
 * reported first because it carries time context (distance AND how fast);
 * large_jump is the fallback net for a big straight-line distance that
 * the speed check would not catch (e.g. 7 km across a 5-minute gap is
 * only ~84 km/h but is still a suspicious jump for city delivery).
 *
 * Every threshold is an app_settings value (migration 89). A threshold
 * of 0 disables that specific check.
 */

require_once __DIR__ . '/geo.php';
require_once __DIR__ . '/settings.php';

/**
 * @param array|null $prev ['last_lat' => ?float, 'last_lng' => ?float,
 *                          'age_sec' => ?int seconds since last_location_at]
 *                         or null when there is no previous position.
 * @return string|null 'impossible_speed' | 'large_jump' | null
 */
function rider_location_flag_reason(?array $prev, float $lat, float $lng): ?string
{
    if ($prev === null
        || $prev['last_lat'] === null || $prev['last_lng'] === null
        || $prev['age_sec'] === null) {
        return null;
    }

    $ageSec = (int) $prev['age_sec'];
    $maxAgeSec = (int) get_setting('rider_flag_baseline_max_age_sec', 300);
    if ($ageSec < 0 || $ageSec > $maxAgeSec) {
        return null; // stale or nonsensical baseline — not comparable
    }

    $km = haversine_km((float) $prev['last_lat'], (float) $prev['last_lng'], $lat, $lng);

    $maxSpeedKmh = (float) get_setting('rider_flag_max_speed_kmh', 120);
    $minDistanceKm = (float) get_setting('rider_flag_min_distance_km', 0.25);
    if ($maxSpeedKmh > 0 && $km >= $minDistanceKm) {
        // Two pings in the same second would divide by zero; treat 0s as 1s.
        $hours = max($ageSec, 1) / 3600;
        if (($km / $hours) > $maxSpeedKmh) {
            return 'impossible_speed';
        }
    }

    $maxJumpKm = (float) get_setting('rider_flag_max_jump_km', 8);
    if ($maxJumpKm > 0 && $km > $maxJumpKm) {
        return 'large_jump';
    }

    return null;
}
