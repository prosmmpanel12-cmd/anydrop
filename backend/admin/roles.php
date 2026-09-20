<?php
/**
 * Anydrop — Admin Web UI: Roles & Permissions
 *
 * Implements docs/19_Admin_Panel_Full_Spec_And_Payment_Email_Architecture_
 * 2026-08-14.md §1's "checkbox grid the app owner described" — a named
 * role (Finance Admin, Restaurant Manager, ...) mapped to a subset of
 * admin_permissions, plus assigning admins onto roles / activating-
 * deactivating them. Reads/writes the schema from
 * backend/sql/29_migration_admin_rbac.sql.
 *
 * Gated on the `roles_manage` permission itself (not just "logged in")
 * — see backend/lib/admin_auth.php. Super Admin has every permission
 * including this one; a narrower role only reaches this page if the
 * app owner explicitly grants it `roles_manage`, which is the whole
 * point of the grid (nobody should be able to hand themselves more
 * permissions unless already granted that specific right).
 */

require_once __DIR__ . '/_bootstrap.php';
require_once __DIR__ . '/../lib/audit.php';
require_once __DIR__ . '/../lib/admin_area_scope.php';

$admin = admin_require_login();
admin_require_permission($admin, 'roles_manage');
$db = Database::get();
$canManageAreaScopes = admin_has_permission((int) $admin['id'], 'admin_area_scope_manage');

if (!function_exists('admin_permission_keys_for_role')) {
    /**
     * All permission keys granted to a role, read straight from
     * `admin_role_permissions`. Originally this special-cased
     * `is_system_role` (Super Admin) to return every row in
     * `admin_permissions` directly, on the assumption that Super Admin
     * "bypasses" the permission table the way `admin_has_permission()`
     * does — but checking `admin_has_permission()`'s actual
     * implementation (lib/admin_auth.php) shows that's wrong: Super
     * Admin has no bypass at all, it just genuinely holds a real row in
     * `admin_role_permissions` for every permission, seeded once by
     * migration 29 and kept current because every migration since that
     * adds a new permission also grants it to Super Admin (this
     * codebase's own consistent convention — checked across all 13
     * migrations that insert into `admin_role_permissions`). So the
     * plain join below already returns the correct "every permission"
     * answer for Super Admin without needing a special case, and does
     * so by reading the same source of truth `admin_has_permission()`
     * itself relies on, rather than a parallel assumption that could
     * silently drift out of sync with it.
     */
    function admin_permission_keys_for_role(PDO $db, int $roleId): array
    {
        $stmt = $db->prepare(
            'SELECT p.`key` FROM admin_role_permissions rp
             JOIN admin_permissions p ON p.id = rp.permission_id
             WHERE rp.role_id = :r'
        );
        $stmt->execute(['r' => $roleId]);
        return array_column($stmt->fetchAll(), 'key');
    }
}

if (!function_exists('admin_role_is_within_grantor_scope')) {
    /**
     * Item #11 (pending-features priority list; see
     * docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md,
     * item P1-3, for the full writeup of why this exists) — "an admin
     * can only assign roles/scopes that are a subset of their own."
     * Before this, ANY admin who could reach roles.php (gated only by
     * the single flat `roles_manage` permission) could create or
     * reassign another admin to Super Admin, or to any role holding
     * permissions the grantor doesn't themselves have — a privilege
     * -escalation path, not just a data-integrity gap.
     *
     * Returns null if $targetRoleId is an allowed grant, or an error
     * string explaining why not. A Super Admin grantor always passes —
     * checked via a direct `is_system_role` short-circuit below purely
     * as a cheap optimization; the general subset loop underneath it
     * would reach the identical answer on its own, since
     * admin_permission_keys_for_role() correctly returns "every
     * permission" for Super Admin from real DB rows (see that
     * function's own docblock). A non-Super-Admin grantor can only
     * grant a role whose full permission set is entirely contained in
     * their own — i.e. they can hand out a role no more powerful than
     * themselves, including handing out their own exact role, but
     * never something broader.
     */
    function admin_role_is_within_grantor_scope(PDO $db, int $grantorAdminId, int $targetRoleId): ?string
    {
        if (admin_has_permission($grantorAdminId, 'roles_manage') === false) {
            // Should be unreachable (the page itself already requires
            // roles_manage to load at all) — defensive only.
            return 'You do not have permission to manage roles.';
        }
        $grantorStmt = $db->prepare(
            'SELECT r.id, r.is_system_role FROM admins a JOIN admin_roles r ON r.id = a.role_id WHERE a.id = :id LIMIT 1'
        );
        $grantorStmt->execute(['id' => $grantorAdminId]);
        $grantor = $grantorStmt->fetch();
        if ($grantor && $grantor['is_system_role']) {
            return null; // Super Admin can grant anything.
        }

        $grantorRoleId = $grantor ? (int) $grantor['id'] : 0;
        $grantorKeys = $grantorRoleId > 0 ? array_flip(admin_permission_keys_for_role($db, $grantorRoleId)) : [];
        $targetKeys = admin_permission_keys_for_role($db, $targetRoleId);

        foreach ($targetKeys as $key) {
            if (!isset($grantorKeys[$key])) {
                return 'You can only assign a role whose permissions are a subset of your own — the selected role includes at least one permission ("' . $key . '") you don\'t have yourself.';
            }
        }
        return null;
    }
}

if (!function_exists('admin_area_scope_is_within_grantor_scope')) {
    /**
     * Same "subset of your own" rule as
     * admin_role_is_within_grantor_scope() above, applied to area
     * scope instead of permissions. An area-scoped admin should not be
     * able to create/reassign another admin to be UNRESTRICTED
     * (broader than themselves) or scoped to an area outside their own
     * granted subtree — either would let a scoped admin manufacture a
     * more-powerful account than their own.
     *
     * Returns null if allowed, or an error string. An unrestricted
     * grantor (admin_allowed_area_ids() returns null) always passes —
     * they can assign any area set, including none (unrestricted).
     */
    function admin_area_scope_is_within_grantor_scope(PDO $db, int $grantorAdminId, array $targetAreaIds): ?string
    {
        $grantorAreaIds = admin_allowed_area_ids($db, $grantorAdminId);
        if ($grantorAreaIds === null) {
            return null; // Unrestricted grantor can assign any scope.
        }
        if (empty($targetAreaIds)) {
            return 'You are area-scoped yourself, so you can\'t create or reassign an admin to be unrestricted (broader access than your own account).';
        }
        $grantorAreaSet = array_flip($grantorAreaIds);
        foreach ($targetAreaIds as $aid) {
            if (!isset($grantorAreaSet[$aid])) {
                return 'You can only assign areas within your own scope — one or more selected areas are outside it.';
            }
        }
        return null;
    }
}

$flash = null;
$flashType = 'success';

// ---------- POST actions ----------
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!admin_verify_csrf($_POST['csrf_token'] ?? '')) {
        $flash = 'Session expired — please try again.';
        $flashType = 'error';
    } else {
        $formAction = $_POST['form_action'] ?? '';

        if ($formAction === 'create_role') {
            $name = trim($_POST['role_name'] ?? '');
            if ($name === '') {
                $flash = 'Role name is required.';
                $flashType = 'error';
            } else {
                $exists = $db->prepare('SELECT id FROM admin_roles WHERE name = :n LIMIT 1');
                $exists->execute(['n' => $name]);
                if ($exists->fetch()) {
                    $flash = 'A role named "' . admin_escape($name) . '" already exists.';
                    $flashType = 'error';
                } else {
                    $ins = $db->prepare('INSERT INTO admin_roles (name, is_system_role) VALUES (:n, 0)');
                    $ins->execute(['n' => $name]);
                    write_audit_log('admin', $admin['id'], 'admin_role_created', ['role' => $name]);
                    $flash = 'Role "' . admin_escape($name) . '" created. Set its permissions below.';
                }
            }
        } elseif ($formAction === 'update_permissions') {
            $roleId = (int) ($_POST['role_id'] ?? 0);
            $roleStmt = $db->prepare('SELECT id, name, is_system_role FROM admin_roles WHERE id = :id LIMIT 1');
            $roleStmt->execute(['id' => $roleId]);
            $role = $roleStmt->fetch();

            if (!$role) {
                $flash = 'Role not found.';
                $flashType = 'error';
            } elseif ($role['is_system_role']) {
                $flash = 'Super Admin always has every permission and can\'t be edited.';
                $flashType = 'error';
            } else {
                $selectedKeys = $_POST['permissions'] ?? [];
                $allPerms = $db->query('SELECT id, `key` FROM admin_permissions')->fetchAll();
                $keyToId = array_column($allPerms, 'id', 'key');

                $db->beginTransaction();
                $db->prepare('DELETE FROM admin_role_permissions WHERE role_id = :r')->execute(['r' => $roleId]);
                $insPerm = $db->prepare('INSERT INTO admin_role_permissions (role_id, permission_id) VALUES (:r, :p)');
                foreach ($selectedKeys as $key) {
                    if (isset($keyToId[$key])) {
                        $insPerm->execute(['r' => $roleId, 'p' => $keyToId[$key]]);
                    }
                }
                $db->commit();

                write_audit_log('admin', $admin['id'], 'admin_role_permissions_updated', [
                    'role_id' => $roleId,
                    'permissions' => array_values($selectedKeys),
                ]);
                $flash = 'Permissions updated for "' . admin_escape($role['name']) . '".';
            }
        } elseif ($formAction === 'create_admin') {
            $newUsername = trim($_POST['new_username'] ?? '');
            $newName = trim($_POST['new_name'] ?? '');
            $newEmail = trim($_POST['new_email'] ?? '');
            $newPassword = $_POST['new_password'] ?? '';
            $newRoleId = (int) ($_POST['new_admin_role_id'] ?? 0);

            $roleCheck = $db->prepare('SELECT id, name FROM admin_roles WHERE id = :id LIMIT 1');
            $roleCheck->execute(['id' => $newRoleId]);
            $chosenRole = $roleCheck->fetch();

            if ($newUsername === '' || $newPassword === '') {
                $flash = 'Username and password are required.';
                $flashType = 'error';
            } elseif (strlen($newPassword) < 8) {
                $flash = 'Password must be at least 8 characters.';
                $flashType = 'error';
            } elseif (!$chosenRole) {
                $flash = 'Select a valid role.';
                $flashType = 'error';
            } elseif (($roleError = admin_role_is_within_grantor_scope($db, (int) $admin['id'], $newRoleId)) !== null) {
                // Item #11 — never trust the dropdown; a scoped-down
                // admin's own UI already hides roles above their level
                // (see the rendering section below), but this is the
                // server-side check that actually matters against a
                // hand-crafted POST.
                $flash = $roleError;
                $flashType = 'error';
            } else {
                $dupe = $db->prepare('SELECT id FROM admins WHERE username = :u LIMIT 1');
                $dupe->execute(['u' => $newUsername]);
                if ($dupe->fetch()) {
                    $flash = 'Username "' . admin_escape($newUsername) . '" is already taken.';
                    $flashType = 'error';
                } else {
                    $ins = $db->prepare(
                        'INSERT INTO admins (username, password_hash, role_id, name, email, is_active)
                         VALUES (:u, :p, :r, :n, :e, 1)'
                    );
                    $ins->execute([
                        'u' => $newUsername,
                        'p' => password_hash($newPassword, PASSWORD_BCRYPT),
                        'r' => $newRoleId,
                        'n' => $newName !== '' ? $newName : null,
                        'e' => $newEmail !== '' ? $newEmail : null,
                    ]);
                    write_audit_log('admin', $admin['id'], 'admin_created', [
                        'new_admin_username' => $newUsername,
                        'role_id' => $newRoleId,
                        'role_name' => $chosenRole['name'],
                    ]);
                    $flash = 'Admin "' . admin_escape($newUsername) . '" created with role "' . admin_escape($chosenRole['name']) . '".';
                }
            }
        } elseif ($formAction === 'assign_admin_role') {
            $targetAdminId = (int) ($_POST['admin_id'] ?? 0);
            $newRoleId = (int) ($_POST['new_role_id'] ?? 0);

            if ($targetAdminId === $admin['id']) {
                $flash = 'You can\'t change your own role from here (avoids accidentally locking yourself out).';
                $flashType = 'error';
            } else {
                $roleCheck = $db->prepare('SELECT id FROM admin_roles WHERE id = :id LIMIT 1');
                $roleCheck->execute(['id' => $newRoleId]);
                if (!$roleCheck->fetch()) {
                    $flash = 'Selected role not found.';
                    $flashType = 'error';
                } elseif (($roleError = admin_role_is_within_grantor_scope($db, (int) $admin['id'], $newRoleId)) !== null) {
                    // Item #11 — same subset rule as create_admin above,
                    // since reassigning an EXISTING admin to a more
                    // -powerful role is the identical escalation vector.
                    $flash = $roleError;
                    $flashType = 'error';
                } else {
                    $upd = $db->prepare('UPDATE admins SET role_id = :r WHERE id = :id');
                    $upd->execute(['r' => $newRoleId, 'id' => $targetAdminId]);
                    write_audit_log('admin', $admin['id'], 'admin_role_reassigned', [
                        'target_admin_id' => $targetAdminId,
                        'new_role_id' => $newRoleId,
                    ]);
                    $flash = 'Admin\'s role updated.';
                }
            }
        } elseif ($formAction === 'toggle_active') {
            $targetAdminId = (int) ($_POST['admin_id'] ?? 0);
            if ($targetAdminId === $admin['id']) {
                $flash = 'You can\'t deactivate your own account.';
                $flashType = 'error';
            } else {
                $upd = $db->prepare('UPDATE admins SET is_active = NOT is_active WHERE id = :id');
                $upd->execute(['id' => $targetAdminId]);
                write_audit_log('admin', $admin['id'], 'admin_active_toggled', ['target_admin_id' => $targetAdminId]);
                $flash = 'Admin status updated.';
            }
        } elseif ($formAction === 'update_area_scopes') {
            // Item #8 (PENDING_FEATURES_PRIORITY_2026-09-12.md) —
            // full-replacement save, same "delete this target's rows,
            // re-insert the submitted set" shape update_permissions
            // uses above for admin_role_permissions, just keyed on
            // admin_id instead of role_id. An empty submitted set is
            // valid and means "make this admin unrestricted again" —
            // deliberately not blocked, since area-scoping is meant to
            // be reversible the same way any other grant is.
            if (!$canManageAreaScopes) {
                $flash = 'You don\'t have permission to manage area scopes.';
                $flashType = 'error';
            } else {
                $targetAdminId = (int) ($_POST['scope_admin_id'] ?? 0);
                $targetCheck = $db->prepare('SELECT id, username FROM admins WHERE id = :id LIMIT 1');
                $targetCheck->execute(['id' => $targetAdminId]);
                $targetAdminRow = $targetCheck->fetch();

                if (!$targetAdminRow) {
                    $flash = 'Admin not found.';
                    $flashType = 'error';
                } else {
                    $submittedAreaIds = array_map('intval', $_POST['area_ids'] ?? []);
                    // Validate every submitted id is a real service_areas
                    // row — silently drop anything that isn't, rather
                    // than inserting an FK-violating row or trusting an
                    // unvalidated id straight from the form.
                    $validAreaIds = [];
                    if (!empty($submittedAreaIds)) {
                        $allAreaIdsRows = $db->query('SELECT id FROM service_areas')->fetchAll();
                        $allAreaIdSet = array_flip(array_map('intval', array_column($allAreaIdsRows, 'id')));
                        foreach ($submittedAreaIds as $aid) {
                            if (isset($allAreaIdSet[$aid])) {
                                $validAreaIds[] = $aid;
                            }
                        }
                    }

                    // Item #11 — same "subset of your own" rule as the
                    // role checks above, applied to area scope: an
                    // area-scoped admin (who somehow also holds
                    // admin_area_scope_manage) should not be able to
                    // grant another admin unrestricted access or access
                    // to an area outside their own granted subtree —
                    // either would let a scoped admin manufacture a
                    // more-powerful account than their own. Checked
                    // AFTER filtering to valid area ids above, so the
                    // subset check runs against what will actually be
                    // saved, not a possibly-bogus submitted id.
                    $scopeError = admin_area_scope_is_within_grantor_scope($db, (int) $admin['id'], $validAreaIds);
                    if ($scopeError !== null) {
                        $flash = $scopeError;
                        $flashType = 'error';
                    } else {
                        $db->beginTransaction();
                        $db->prepare('DELETE FROM admin_area_scopes WHERE admin_id = :a')->execute(['a' => $targetAdminId]);
                        $insScope = $db->prepare(
                            'INSERT INTO admin_area_scopes (admin_id, area_id, created_by_admin_id) VALUES (:a, :ar, :g)'
                        );
                        foreach ($validAreaIds as $aid) {
                            $insScope->execute(['a' => $targetAdminId, 'ar' => $aid, 'g' => $admin['id']]);
                        }
                        $db->commit();

                        write_audit_log('admin', $admin['id'], 'admin_area_scopes_updated', [
                            'target_admin_id' => $targetAdminId,
                            'target_admin_username' => $targetAdminRow['username'],
                            'area_ids' => $validAreaIds,
                        ]);
                        $flash = empty($validAreaIds)
                            ? 'Area scope cleared for "' . admin_escape($targetAdminRow['username']) . '" — they now have unrestricted access again.'
                            : 'Area scope updated for "' . admin_escape($targetAdminRow['username']) . '".';
                    }
                }
            }
        }
    }
}

// ---------- Data for rendering ----------
$roles = $db->query('SELECT id, name, is_system_role FROM admin_roles ORDER BY is_system_role DESC, name ASC')->fetchAll();

// Item #11 — the Add Admin / reassign-role dropdowns should only ever
// offer roles this admin is actually allowed to grant (defense in
// depth; the real enforcement is the server-side
// admin_role_is_within_grantor_scope() check on the POST handlers
// above, since a dropdown filter alone is trivially bypassed by a
// hand-crafted request — but there's no reason to show an option that
// would just get rejected anyway).
$grantableRoles = array_values(array_filter(
    $roles,
    fn($r) => admin_role_is_within_grantor_scope($db, (int) $admin['id'], (int) $r['id']) === null
));

$allPermissions = $db->query('SELECT id, `key`, module, action FROM admin_permissions ORDER BY module ASC, action ASC')->fetchAll();
$permissionsByModule = [];
foreach ($allPermissions as $p) {
    $permissionsByModule[$p['module']][] = $p;
}

$rolePermissionKeys = []; // role_id => [key => true]
$rpRows = $db->query(
    "SELECT rp.role_id, p.`key` FROM admin_role_permissions rp JOIN admin_permissions p ON p.id = rp.permission_id"
)->fetchAll();
foreach ($rpRows as $row) {
    $rolePermissionKeys[$row['role_id']][$row['key']] = true;
}

$editingRoleId = isset($_GET['edit_role']) ? (int) $_GET['edit_role'] : null;
$editingRole = null;
if ($editingRoleId) {
    foreach ($roles as $r) {
        if ((int) $r['id'] === $editingRoleId) {
            $editingRole = $r;
            break;
        }
    }
}

$admins = $db->query(
    'SELECT a.id, a.username, a.name, a.email, a.is_active, a.role_id, r.name AS role_name
     FROM admins a LEFT JOIN admin_roles r ON r.id = a.role_id
     ORDER BY a.username ASC'
)->fetchAll();

// ---------- Item #8 data: area scopes ----------
$areaNodeById = [];
foreach ($db->query('SELECT id, name, parent_id FROM service_areas')->fetchAll() as $row) {
    $areaNodeById[(int) $row['id']] = $row;
}
$areaOptions = $db->query('SELECT id, name, parent_id FROM service_areas ORDER BY name')->fetchAll();

$adminScopeAreaIds = []; // admin_id => [area_id, ...]
foreach ($db->query('SELECT admin_id, area_id FROM admin_area_scopes')->fetchAll() as $row) {
    $adminScopeAreaIds[(int) $row['admin_id']][] = (int) $row['area_id'];
}

$editingScopeAdminId = isset($_GET['edit_scope']) ? (int) $_GET['edit_scope'] : null;
$editingScopeAdmin = null;
if ($editingScopeAdminId) {
    foreach ($admins as $a) {
        if ((int) $a['id'] === $editingScopeAdminId) {
            $editingScopeAdmin = $a;
            break;
        }
    }
}

$csrf = admin_csrf_token();

$pageTitle = 'Roles & Permissions';
$activeNav = 'roles';
require __DIR__ . '/_layout_head.php';
?>
    <div class="section">
    <div class="card">
        <h2>Roles</h2>
        <div class="table-responsive">
        <table>
            <tr><th>Name</th><th>Type</th><th>Permissions</th><th></th></tr>
            <?php foreach ($roles as $r): ?>
                <tr>
                    <td><?= admin_escape($r['name']) ?></td>
                    <td><?= $r['is_system_role'] ? '<span class="badge system">System</span>' : 'Custom' ?></td>
                    <td><?= count($rolePermissionKeys[$r['id']] ?? []) ?> / <?= count($allPermissions) ?></td>
                    <td>
                        <?php if ($r['is_system_role']): ?>
                            <span class="muted">always full access</span>
                        <?php else: ?>
                            <a class="btn btn-outline" href="roles.php?edit_role=<?= (int) $r['id'] ?>">Edit permissions</a>
                        <?php endif; ?>
                    </td>
                </tr>
            <?php endforeach; ?>
        </table>
        </div>

        <form method="post" class="form-grid" style="margin-top:16px;">
            <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
            <input type="hidden" name="form_action" value="create_role">
            <input type="text" name="role_name" placeholder="New role name, e.g. Finance Admin" required>
            <button type="submit" class="btn btn-primary">Create role</button>
        </form>
    </div>
    </div>

    <?php if ($editingRole): ?>
    <div class="section">
    <div class="card">
        <h2>Edit permissions — <?= admin_escape($editingRole['name']) ?></h2>
        <form method="post">
            <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
            <input type="hidden" name="form_action" value="update_permissions">
            <input type="hidden" name="role_id" value="<?= (int) $editingRole['id'] ?>">
            <?php foreach ($permissionsByModule as $module => $perms): ?>
                <div class="module" style="margin-bottom:14px;">
                    <h3 class="section-title" style="margin-bottom:6px;"><?= admin_escape($module) ?></h3>
                    <div class="perm-grid" style="display:flex; flex-wrap:wrap; gap:10px 18px;">
                        <?php foreach ($perms as $p): ?>
                            <label style="font-size:13px; display:flex; align-items:center; gap:5px;">
                                <input type="checkbox" name="permissions[]" value="<?= admin_escape($p['key']) ?>"
                                    <?= isset($rolePermissionKeys[$editingRole['id']][$p['key']]) ? 'checked' : '' ?>>
                                <?= admin_escape($p['action']) ?>
                            </label>
                        <?php endforeach; ?>
                    </div>
                </div>
            <?php endforeach; ?>
            <button type="submit" class="btn btn-primary" style="margin-top:8px;">Save permissions</button>
        </form>
    </div>
    </div>
    <?php endif; ?>

    <?php if ($editingScopeAdmin): ?>
    <div class="section">
    <div class="card">
        <h2>Area scope — <?= admin_escape($editingScopeAdmin['username']) ?></h2>
        <p class="muted">
            Item #8 (area_cash_management.md §16-17). Check one or more areas
            to restrict this admin to only those areas' restaurants/riders on
            the Settlements and Rider Settlements pages — a checked area also
            covers every area/city/district beneath it. Leave everything
            unchecked to make this admin unrestricted (full access), which is
            also the default for any admin with no scope set.
        </p>
        <?php if (!$canManageAreaScopes): ?>
            <p class="muted">You don't have permission to change this (needs <code>admin_area_scope_manage</code>).</p>
        <?php else: ?>
        <form method="post">
            <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
            <input type="hidden" name="form_action" value="update_area_scopes">
            <input type="hidden" name="scope_admin_id" value="<?= (int) $editingScopeAdmin['id'] ?>">
            <div class="perm-grid" style="display:flex; flex-wrap:wrap; gap:10px 18px; max-height:320px; overflow-y:auto; margin-bottom:12px;">
                <?php foreach ($areaOptions as $a):
                    $checked = in_array((int) $a['id'], $adminScopeAreaIds[$editingScopeAdmin['id']] ?? [], true);
                ?>
                    <label style="font-size:13px; display:flex; align-items:center; gap:5px;">
                        <input type="checkbox" name="area_ids[]" value="<?= (int) $a['id'] ?>" <?= $checked ? 'checked' : '' ?>>
                        <?= admin_escape(admin_area_breadcrumb_compact($a, $areaNodeById)) ?>
                    </label>
                <?php endforeach; ?>
            </div>
            <button type="submit" class="btn btn-primary">Save area scope</button>
        </form>
        <?php endif; ?>
    </div>
    </div>
    <?php endif; ?>

    <div class="section">
    <div class="card">
        <h2>Add Admin</h2>
        <form method="post" class="form-grid">
            <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
            <input type="hidden" name="form_action" value="create_admin">
            <div>
                <label class="field-label">Username</label>
                <input type="text" name="new_username" required>
            </div>
            <div>
                <label class="field-label">Password</label>
                <input type="password" name="new_password" required minlength="8" placeholder="min 8 characters">
            </div>
            <div>
                <label class="field-label">Full name (optional)</label>
                <input type="text" name="new_name">
            </div>
            <div>
                <label class="field-label">Email (optional)</label>
                <input type="text" name="new_email">
            </div>
            <div>
                <label class="field-label">Role</label>
                <select name="new_admin_role_id" required>
                    <?php foreach ($grantableRoles as $r): ?>
                        <option value="<?= (int) $r['id'] ?>"><?= admin_escape($r['name']) ?></option>
                    <?php endforeach; ?>
                </select>
            </div>
            <button type="submit" class="btn btn-primary">Create admin</button>
        </form>
    </div>
    </div>

    <div class="section">
    <div class="card">
        <h2>Admins</h2>
        <div class="table-responsive">
        <table>
            <tr><th>Username</th><th>Email</th><th>Role</th><th>Area Scope</th><th>Status</th><th></th></tr>
            <?php foreach ($admins as $a): ?>
                <tr>
                    <td><?= admin_escape($a['username']) ?><?= $a['id'] === $admin['id'] ? ' <span class="muted">(you)</span>' : '' ?></td>
                    <td><?= admin_escape($a['email'] ?: '—') ?></td>
                    <td>
                        <?php if ($a['id'] === $admin['id']): ?>
                            <?= admin_escape($a['role_name'] ?: '—') ?>
                        <?php else: ?>
                            <form method="post" style="display:flex; gap:6px; align-items:center;">
                                <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                                <input type="hidden" name="form_action" value="assign_admin_role">
                                <input type="hidden" name="admin_id" value="<?= (int) $a['id'] ?>">
                                <select name="new_role_id" onchange="this.form.submit()" data-no-loading>
                                    <?php
                                        // Item #11 — offer only roles this admin can
                                        // legally grant, but always include the
                                        // target's CURRENT role too even if it isn't
                                        // one of those (e.g. a Super Admin granted it
                                        // previously) — otherwise the <select> would
                                        // silently default to a different option than
                                        // what's actually saved, which is confusing
                                        // and not what this admin asked for.
                                        $dropdownRoles = $grantableRoles;
                                        $currentRoleInList = false;
                                        foreach ($dropdownRoles as $gr) {
                                            if ((int) $gr['id'] === (int) $a['role_id']) {
                                                $currentRoleInList = true;
                                                break;
                                            }
                                        }
                                        if (!$currentRoleInList) {
                                            foreach ($roles as $r) {
                                                if ((int) $r['id'] === (int) $a['role_id']) {
                                                    $dropdownRoles[] = $r;
                                                    break;
                                                }
                                            }
                                        }
                                    ?>
                                    <?php foreach ($dropdownRoles as $r): ?>
                                        <option value="<?= (int) $r['id'] ?>" <?= (int) $r['id'] === (int) $a['role_id'] ? 'selected' : '' ?>>
                                            <?= admin_escape($r['name']) ?><?= (int) $r['id'] === (int) $a['role_id'] && !$currentRoleInList ? ' (current — you can\'t grant this, but it stays selected until changed)' : '' ?>
                                        </option>
                                    <?php endforeach; ?>
                                </select>
                            </form>
                        <?php endif; ?>
                    </td>
                    <td>
                        <?php $scopeIds = $adminScopeAreaIds[$a['id']] ?? []; ?>
                        <?php if (empty($scopeIds)): ?>
                            <span class="muted">Unrestricted</span>
                        <?php else: ?>
                            <span title="<?= admin_escape(implode(', ', array_map(
                                fn($id) => isset($areaNodeById[$id]) ? admin_area_breadcrumb_compact($areaNodeById[$id], $areaNodeById) : (string) $id,
                                $scopeIds
                            ))) ?>">🔒 <?= count($scopeIds) ?> area<?= count($scopeIds) === 1 ? '' : 's' ?></span>
                        <?php endif; ?>
                        <?php if ($canManageAreaScopes): ?>
                            <br><a class="btn btn-outline" style="margin-top:4px;" href="roles.php?edit_scope=<?= (int) $a['id'] ?>">Edit scope</a>
                        <?php endif; ?>
                    </td>
                    <td>
                        <span class="badge <?= $a['is_active'] ? 'active' : 'inactive' ?>"><?= $a['is_active'] ? 'Active' : 'Inactive' ?></span>
                    </td>
                    <td>
                        <?php if ($a['id'] !== $admin['id']): ?>
                            <form method="post">
                                <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                                <input type="hidden" name="form_action" value="toggle_active">
                                <input type="hidden" name="admin_id" value="<?= (int) $a['id'] ?>">
                                <button type="submit" class="btn btn-outline"
                                    data-confirm-title="<?= $a['is_active'] ? 'Deactivate' : 'Reactivate' ?> <?= admin_escape($a['username']) ?>?"
                                    data-confirm-text="<?= $a['is_active'] ? 'They will not be able to log in until reactivated.' : 'They will be able to log in again.' ?>"
                                    data-confirm-ok-label="<?= $a['is_active'] ? 'Deactivate' : 'Reactivate' ?>">
                                    <?= $a['is_active'] ? 'Deactivate' : 'Reactivate' ?>
                                </button>
                            </form>
                        <?php endif; ?>
                    </td>
                </tr>
            <?php endforeach; ?>
        </table>
        </div>
    </div>
    </div>
<?php require __DIR__ . '/_layout_foot.php'; ?>
