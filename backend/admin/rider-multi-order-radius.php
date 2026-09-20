<?php
/**
 * Anydrop — Admin Web UI: Area-wise Rider Multi-Order Assignment Radius
 *
 * PENDING_FEATURES_PRIORITY_2026-09-12.md item #7b. Schema:
 * backend/sql/91_migration_rider_multi_order_radius.sql. Enforcement:
 * backend/lib/rider_multi_order_limit.php (shared by
 * lib/dispatch.php's find_eligible_riders() and the browse-and-accept
 * path in api/v1/rider/orders-accept.php) — this page only manages the
 * area_rider_multi_order_radius table and the platform-wide
 * `rider_multi_order_radius_meters` / `rider_max_active_orders`
 * settings; it never evaluates the limit itself.
 *
 * Mirrors rider-cod-limits.php's shape closely on purpose — same
 * "one row per service_areas node, no row = platform default" pattern,
 * same page structure — since the app owner's 2026-09-13 decision was
 * explicitly to reuse that exact pattern for this setting's scope.
 * `rider_max_active_orders` (the hard cap) is NOT area-overridable
 * (app-owner decision: flat 3 for the whole platform) — it only gets a
 * platform-default field here, no per-area row.
 *
 * Gated on riders_view/riders_edit, same reasoning rider-cod-limits.php
 * gives (rider cash/logistics-handling policy, not area configuration).
 *
 * STATUS: 🟡 IMPLEMENTED 2026-09-13 — NOT build/device-verified (no PHP
 * CLI in the sandbox, same standing limitation as every other session).
 * Needs migration 91 run on the live DB, then a live click-through: set
 * an area radius, confirm a rider already on an order for one
 * restaurant becomes/stays eligible for a second only within that
 * radius, and stops being offered anything once at the
 * rider_max_active_orders cap.
 */

require_once __DIR__ . '/_bootstrap.php';
require_once __DIR__ . '/../lib/audit.php';
require_once __DIR__ . '/../lib/settings.php';
require_once __DIR__ . '/../lib/rider_multi_order_limit.php';

$admin = admin_require_login();
admin_require_permission($admin, 'riders_view');
$canEdit = admin_has_permission($admin['id'], 'riders_edit');
$db = Database::get();

$flash = null;
$flashType = 'success';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!admin_verify_csrf($_POST['csrf_token'] ?? '')) {
        $flash = 'Session expired — please try again.';
        $flashType = 'error';
    } elseif (!$canEdit) {
        $flash = 'You don\'t have permission to edit rider multi-order settings.';
        $flashType = 'error';
    } else {
        $formAction = $_POST['form_action'] ?? '';

        if ($formAction === 'update_defaults') {
            $radiusRaw = trim($_POST['rider_multi_order_radius_meters'] ?? '');
            $radius = $radiusRaw !== '' ? max(0, (int) $radiusRaw) : 500;
            set_setting('rider_multi_order_radius_meters', (string) $radius);

            $capRaw = trim($_POST['rider_max_active_orders'] ?? '');
            $cap = $capRaw !== '' ? max(1, (int) $capRaw) : 3;
            set_setting('rider_max_active_orders', (string) $cap);

            write_audit_log('admin', $admin['id'], 'rider_multi_order_platform_defaults_updated', [
                'radius_meters' => $radius,
                'max_active_orders' => $cap,
            ]);
            $flash = 'Platform-wide multi-order settings updated.';
        } elseif ($formAction === 'create_rule' || $formAction === 'update_rule') {
            $areaId = (int) ($_POST['area_id'] ?? 0);
            $radiusRaw = trim($_POST['radius_meters'] ?? '');
            $radius = $radiusRaw !== '' ? max(0, (int) $radiusRaw) : null;

            if ($areaId <= 0) {
                $flash = 'Choose an area.';
                $flashType = 'error';
            } elseif ($radius === null) {
                $flash = 'Enter a radius.';
                $flashType = 'error';
            } else {
                $existing = $db->prepare('SELECT id FROM area_rider_multi_order_radius WHERE area_id = :a LIMIT 1');
                $existing->execute(['a' => $areaId]);
                $existingRow = $existing->fetch();

                if ($existingRow) {
                    $upd = $db->prepare(
                        'UPDATE area_rider_multi_order_radius SET radius_meters = :r, is_active = 1 WHERE area_id = :a'
                    );
                    $upd->execute(['r' => $radius, 'a' => $areaId]);
                    write_audit_log('admin', $admin['id'], 'area_rider_multi_order_radius_updated', ['area_id' => $areaId, 'radius_meters' => $radius]);
                    $flash = 'Area multi-order radius updated.';
                } else {
                    $ins = $db->prepare(
                        'INSERT INTO area_rider_multi_order_radius (area_id, radius_meters, is_active) VALUES (:a, :r, 1)'
                    );
                    $ins->execute(['a' => $areaId, 'r' => $radius]);
                    write_audit_log('admin', $admin['id'], 'area_rider_multi_order_radius_created', ['area_id' => $areaId, 'radius_meters' => $radius]);
                    $flash = 'Area multi-order radius added.';
                }
            }
        } elseif ($formAction === 'toggle_active') {
            $ruleId = (int) ($_POST['rule_id'] ?? 0);
            $db->prepare('UPDATE area_rider_multi_order_radius SET is_active = 1 - is_active WHERE id = :id')->execute(['id' => $ruleId]);
            write_audit_log('admin', $admin['id'], 'area_rider_multi_order_radius_toggled', ['rule_id' => $ruleId]);
            $flash = 'Radius status updated.';
        } elseif ($formAction === 'delete_rule') {
            $ruleId = (int) ($_POST['rule_id'] ?? 0);
            $db->prepare('DELETE FROM area_rider_multi_order_radius WHERE id = :id')->execute(['id' => $ruleId]);
            write_audit_log('admin', $admin['id'], 'area_rider_multi_order_radius_deleted', ['rule_id' => $ruleId]);
            $flash = 'Radius deleted.';
        }
    }
}

// ---------- Data for rendering ----------

$allRules = $db->query(
    'SELECT r.*, sa.name AS area_name, sa.level AS area_level
     FROM area_rider_multi_order_radius r INNER JOIN service_areas sa ON sa.id = r.area_id
     ORDER BY sa.name'
)->fetchAll();

$areaOptions = $db->query(
    "SELECT id, name, level FROM service_areas WHERE level IN ('city_village','area') AND is_active = 1 ORDER BY name"
)->fetchAll();
$areaNodeById = [];
foreach ($db->query('SELECT id, name, parent_id FROM service_areas')->fetchAll() as $row) {
    $areaNodeById[(int) $row['id']] = $row;
}
$areaBreadcrumb = [];
foreach ($areaOptions as $a) {
    $areaBreadcrumb[$a['id']] = admin_area_breadcrumb_compact($areaNodeById[(int) $a['id']] ?? $a, $areaNodeById)
        . ' (' . ($a['level'] === 'area' ? 'Area' : 'City/Village') . ')';
}
$areasWithRules = array_column($allRules, 'area_id');

$platformRadiusDefault = (int) get_setting('rider_multi_order_radius_meters', 500);
$platformCapDefault = get_rider_max_active_orders();

$csrf = admin_csrf_token();
$pageTitle = 'Rider Multi-Order Radius';
$activeNav = 'rider_multi_order_radius';
require __DIR__ . '/_layout_head.php';
?>

<div class="section">
<div class="card">
    <h2>Platform-wide Multi-Order Settings</h2>
    <p class="muted">Applied to any rider whose service area has no radius override below, and to any rider with no service area assigned. A rider already carrying an active order is only offered/allowed to accept another if every one of their active orders' restaurants is within this radius of the new order's restaurant — and never beyond the hard cap on simultaneous active orders, which is platform-wide only (not area-configurable).</p>
    <form method="post">
        <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
        <input type="hidden" name="form_action" value="update_defaults">
        <div class="form-grid">
            <label>Radius (meters)
                <input type="number" name="rider_multi_order_radius_meters" min="0" step="1" value="<?= admin_escape((string) $platformRadiusDefault) ?>" <?= $canEdit ? '' : 'disabled' ?>>
            </label>
            <label>Hard cap — max active orders per rider
                <input type="number" name="rider_max_active_orders" min="1" step="1" value="<?= admin_escape((string) $platformCapDefault) ?>" <?= $canEdit ? '' : 'disabled' ?>>
            </label>
        </div>
        <?php if ($canEdit): ?>
            <button type="submit" class="btn btn-primary">Save Defaults</button>
        <?php endif; ?>
    </form>
</div>

<?php if ($canEdit): ?>
<div class="card">
    <h2>Add Area Override</h2>
    <?php
        $addableAreas = array_filter($areaOptions, fn($a) => !in_array((int) $a['id'], $areasWithRules, true));
    ?>
    <?php if (empty($addableAreas)): ?>
        <p class="muted">Every area with coordinates already has an override — edit one below, or <a href="areas.php">add more areas</a> first.</p>
    <?php else: ?>
    <form method="post">
        <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
        <input type="hidden" name="form_action" value="create_rule">
        <div class="form-grid">
            <label>Area
                <select name="area_id" required>
                    <option value="">— Choose area —</option>
                    <?php foreach ($addableAreas as $a): ?>
                        <option value="<?= (int) $a['id'] ?>"><?= admin_escape($areaBreadcrumb[$a['id']]) ?></option>
                    <?php endforeach; ?>
                </select>
            </label>
            <label>Radius (meters)
                <input type="number" name="radius_meters" min="0" step="1" required>
            </label>
        </div>
        <button type="submit" class="btn btn-primary">Add Override</button>
    </form>
    <?php endif; ?>
</div>
<?php endif; ?>

<div class="card">
    <h2>Area Overrides</h2>
    <?php if (empty($allRules)): ?>
        <p class="muted">No area-specific overrides yet — every rider follows the platform default above.</p>
    <?php else: ?>
    <div class="table-responsive">
    <table>
        <tr><th>Area</th><th>Radius</th><th>Status</th><th></th></tr>
        <?php foreach ($allRules as $r): ?>
        <tr>
            <td><?= admin_escape($areaBreadcrumb[$r['area_id']] ?? $r['area_name']) ?></td>
            <td><?= admin_escape((string) $r['radius_meters']) ?> m</td>
            <td><span class="badge <?= $r['is_active'] ? 'active' : 'inactive' ?>"><?= $r['is_active'] ? 'Active' : 'Inactive' ?></span></td>
            <td class="row-actions">
                <?php if ($canEdit): ?>
                    <form method="post" style="display:inline;">
                        <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                        <input type="hidden" name="form_action" value="toggle_active">
                        <input type="hidden" name="rule_id" value="<?= (int) $r['id'] ?>">
                        <button type="submit" class="btn btn-outline"><?= $r['is_active'] ? 'Deactivate' : 'Reactivate' ?></button>
                    </form>
                    <form method="post" style="display:inline;">
                        <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                        <input type="hidden" name="form_action" value="delete_rule">
                        <input type="hidden" name="rule_id" value="<?= (int) $r['id'] ?>">
                        <button type="submit" class="btn btn-outline danger"
                            data-confirm-title="Delete this override?"
                            data-confirm-text="This area will fall back to the platform-wide default."
                            data-confirm-ok-label="Delete">Delete</button>
                    </form>
                <?php endif; ?>
            </td>
        </tr>
        <?php endforeach; ?>
    </table>
    </div>
    <?php endif; ?>
</div>
</div>

<?php require __DIR__ . '/_layout_foot.php'; ?>
