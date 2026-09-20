<?php
/**
 * Anydrop — Area-Scoped Admin/Staff RBAC for Finance (migration 92).
 *
 * Backs pending-features item #8 / docs/area_cash_management.md §16-17.
 * This is the "WHICH rows" half of admin authorization — orthogonal to
 * lib/admin_auth.php's admin_require_permission(), which is the
 * "WHICH actions" half. A page should normally check BOTH: e.g.
 * settlements.php still calls admin_require_permission($admin,
 * 'payouts_view') for "can this admin see settlements at all", then
 * this file's admin_require_area_access() for "...but only for THIS
 * restaurant's area".
 *
 * Unrestricted-by-default: an admin with zero admin_area_scopes rows
 * has full access to every area, exactly as every admin did before
 * this migration existed — same "don't silently reduce anyone's
 * access" rule migration 29 followed for the action-permission grid.
 * Only an admin who has been explicitly given one or more scope rows
 * (via the new section on admin/roles.php) becomes restricted.
 *
 * A scope row on a service_areas node covers that node AND every
 * descendant beneath it (a District-level grant covers every
 * City/Village and Area under that District) — same "more general
 * wins for everything below it" shape as service_areas itself, just
 * walked downward (find descendants) instead of upward (find the
 * nearest ancestor rule) the way lib/rider_cod_limit.php and
 * lib/cod_rules.php do. Downward is correct here because a scope is a
 * blanket grant over a whole subtree, not a single more-specific
 * override the way a COD limit or COD rule is.
 */

require_once __DIR__ . '/../config/database.php';

if (!function_exists('admin_scope_area_ids')) {
    /**
     * Raw, un-expanded area_id list this admin was directly granted
     * (the exact rows in admin_area_scopes) — empty array means
     * unrestricted. Callers wanting the full descendant-expanded set
     * for actual access checks should use admin_allowed_area_ids()
     * instead; this raw form exists for the admin/roles.php scope-
     * management UI, which needs to show/edit the exact granted rows,
     * not the expanded set.
     */
    function admin_scope_area_ids(PDO $db, int $adminId): array
    {
        $stmt = $db->prepare('SELECT area_id FROM admin_area_scopes WHERE admin_id = :id');
        $stmt->execute(['id' => $adminId]);
        return array_map('intval', array_column($stmt->fetchAll(), 'area_id'));
    }
}

if (!function_exists('admin_is_area_scoped')) {
    /** True if this admin has any scope grant at all (i.e. is restricted, not global). */
    function admin_is_area_scoped(PDO $db, int $adminId): bool
    {
        return count(admin_scope_area_ids($db, $adminId)) > 0;
    }
}

if (!function_exists('admin_allowed_area_ids')) {
    /**
     * Full set of service_areas ids this admin may access — every
     * granted node PLUS every descendant of each. Returns NULL (not an
     * array) to mean "unrestricted, every area" — callers must check
     * for null explicitly rather than treating null as "empty set",
     * since those mean opposite things (empty set would mean "can
     * access nothing", which is never this function's actual result:
     * an admin with a scope grant always has at least that node
     * itself).
     */
    function admin_allowed_area_ids(PDO $db, int $adminId): ?array
    {
        $granted = admin_scope_area_ids($db, $adminId);
        if (empty($granted)) {
            return null; // unrestricted
        }

        // Build a child-map once (same one-query-then-walk-in-memory
        // shape as rider_cod_limit.php's ancestor walk, just inverted:
        // parent_id -> [child ids]) so expanding N granted nodes to
        // their full subtrees costs one query total, not one per node.
        $childrenByParent = [];
        foreach ($db->query('SELECT id, parent_id FROM service_areas')->fetchAll() as $row) {
            $pid = $row['parent_id'] !== null ? (int) $row['parent_id'] : 0;
            $childrenByParent[$pid][] = (int) $row['id'];
        }

        $allowed = [];
        $queue = $granted;
        while (!empty($queue)) {
            $nodeId = array_pop($queue);
            if (isset($allowed[$nodeId])) {
                continue; // already expanded — avoids infinite loop on any bad cyclical data
            }
            $allowed[$nodeId] = true;
            foreach ($childrenByParent[$nodeId] ?? [] as $childId) {
                $queue[] = $childId;
            }
        }

        return array_keys($allowed);
    }
}

if (!function_exists('admin_can_access_area')) {
    /**
     * Can this admin access resources belonging to $areaId?
     *
     * $areaId = null (a restaurant/rider with no area assigned yet) is
     * DENIED for a scoped admin — an unassigned resource can't be
     * proven to be inside their granted subtree, and silently letting
     * scoped admins see every unassigned row would be an easy way to
     * end up with more access than intended (an unassigned restaurant
     * could just as easily belong to another admin's area once
     * someone gets around to assigning it). An unrestricted admin can
     * always access it, same as everything else.
     */
    function admin_can_access_area(PDO $db, int $adminId, ?int $areaId): bool
    {
        $allowed = admin_allowed_area_ids($db, $adminId);
        if ($allowed === null) {
            return true; // unrestricted
        }
        if ($areaId === null) {
            return false;
        }
        return in_array($areaId, $allowed, true);
    }
}

if (!function_exists('admin_require_area_access')) {
    /**
     * Call after admin_require_permission() once the target resource's
     * area_id is known (e.g. a specific restaurant/rider row already
     * fetched). Exits with a 403 page if this admin's scope doesn't
     * cover $areaId — same rendering/shape as admin_auth.php's
     * admin_require_permission() 403 page, deliberately, so a scope
     * failure and a permission failure look identical to the admin
     * (no signal about which specific check tripped beyond the message
     * text itself).
     */
    function admin_require_area_access(array $admin, PDO $db, ?int $areaId): void
    {
        if (admin_can_access_area($db, (int) $admin['id'], $areaId)) {
            return;
        }

        http_response_code(403);
        echo '<!DOCTYPE html><html><head><meta charset="UTF-8">'
            . '<title>403 — Not permitted</title>'
            . '<style>body{font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif;'
            . 'background:#f4f5f7;display:flex;align-items:center;justify-content:center;'
            . 'min-height:100vh;margin:0;color:#1a1a1a;}'
            . '.card{background:#fff;padding:32px;border-radius:12px;'
            . 'box-shadow:0 2px 12px rgba(0,0,0,0.08);max-width:380px;text-align:center;}'
            . 'a{color:#e6521f;}</style></head><body>'
            . '<div class="card"><h2>403 — Not permitted</h2>'
            . '<p>This restaurant/rider is outside the area(s) your admin account is scoped to.</p>'
            . '<p><a href="index.php">Back to dashboard</a></p></div></body></html>';
        exit;
    }
}

if (!function_exists('admin_area_scope_sql_filter')) {
    /**
     * Returns [$sqlFragment, $params] for filtering a list query by
     * this admin's allowed areas, e.g.:
     *   [$frag, $params] = admin_area_scope_sql_filter($db, $adminId, 'area_id');
     *   $sql = "SELECT ... WHERE deleted_at IS NULL $frag";
     *   $stmt = $db->prepare($sql); $stmt->execute($params);
     *
     * $sqlFragment is '' (no-op) for an unrestricted admin. For a
     * scoped admin it's " AND <column> IN (...)" using named
     * placeholders, which also correctly excludes NULL-area rows
     * (SQL's normal IN-with-NULL behavior — a NULL column never
     * matches an IN list), matching admin_can_access_area()'s same
     * "unassigned = denied for scoped admins" rule above.
     */
    function admin_area_scope_sql_filter(PDO $db, int $adminId, string $column): array
    {
        $allowed = admin_allowed_area_ids($db, $adminId);
        if ($allowed === null || empty($allowed)) {
            return ['', []];
        }

        $placeholders = [];
        $params = [];
        foreach (array_values($allowed) as $i => $areaId) {
            $key = "scope_area_$i";
            $placeholders[] = ":$key";
            $params[$key] = $areaId;
        }

        return [" AND $column IN (" . implode(',', $placeholders) . ")", $params];
    }
}
