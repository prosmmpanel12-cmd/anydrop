<?php
/**
 * Anydrop — One-Time Admin Seed Script
 *
 * Run this ONCE by visiting it in your browser:
 *   https://yourdomain.infinityfreeapp.com/scripts/seed-admin.php?key=YOUR_KEY&username=admin&password=YourStrongPassword
 *
 * Then DELETE this file (or rename it) — leaving it live is a security risk.
 *
 * Since migration 29 (admin RBAC, sql/29_migration_admin_rbac.sql):
 * `admins.role` (the old ENUM) is gone — this now assigns the seeded
 * admin the "Super Admin" role_id (every permission) instead. Requires
 * migration 29 to have been run first (else the Super Admin role row
 * won't exist yet and this script will report that clearly rather than
 * inserting a broken admins row).
 *
 * HARDENED 2026-09-13 (pending-features priority-list item #5; see
 * `docs/AnyDrop_Merged_Admin_Geographic_Scale_Plan_2026-09-13.md` item
 * P1-4 for the full writeup). Found during that review: this file was
 * a live, web-reachable, unauthenticated-in-practice admin-creation
 * backdoor — the key check compared against a hardcoded literal
 * ('SEED_ME') that was also the exact value documented in this file's
 * own usage comment above, so "the key" was effectively public
 * knowledge to anyone who ever read this file (which is meant to be
 * world-readable documentation, not a secret). Two independent
 * safeguards added, neither depending on the other:
 *
 * 1. The key now comes from config/config.php's SEED_ADMIN_KEY
 *    constant, not a hardcoded literal in this file — an operator who
 *    changes that one constant (same "change this before deploying"
 *    convention as APP_SECRET/CRON_SECRET) closes the "key is public
 *    because it's documented in the source" hole even if this file is
 *    never deleted.
 * 2. Independent of the key entirely: this script now refuses to run
 *    at all if ANY admin already holds the Super Admin role. This is
 *    the safeguard that actually matters if the operator forgets to
 *    change the key AND forgets to delete the file — it turns
 *    "always-live backdoor" into "only works on a genuinely empty
 *    install," which is what this script was only ever meant to be
 *    used for. A production deployment that already has its real
 *    Super Admin account (which every live deployment should, almost
 *    immediately after first setup) is safe from this script even in
 *    its worst-case leftover-and-unedited state.
 */

require_once __DIR__ . '/../config/database.php';

$seedKey = $_GET['key'] ?? '';
if (!hash_equals(SEED_ADMIN_KEY, $seedKey)) {
    http_response_code(403);
    echo 'Forbidden. Pass the correct ?key=... (set via SEED_ADMIN_KEY in config/config.php).';
    exit;
}

$db = Database::get();

// Safeguard #2 (see header comment) — independent of the key check
// above. Runs BEFORE even looking at username/password, so a stale,
// unedited copy of this script on a live server with a real admin
// team already in place cannot create a second, attacker-controlled
// Super Admin no matter what key is guessed.
$existingSuperAdmin = $db->query(
    "SELECT a.id FROM admins a
     JOIN admin_roles r ON r.id = a.role_id
     WHERE r.name = 'Super Admin'
     LIMIT 1"
)->fetch();
if ($existingSuperAdmin) {
    http_response_code(403);
    echo 'A Super Admin account already exists on this install. This script only runs on a genuinely empty install — delete this file (scripts/seed-admin.php) now; it should not still be reachable.';
    exit;
}

$username = $_GET['username'] ?? '';
$password = $_GET['password'] ?? '';

if (!$username || !$password) {
    echo 'Usage: seed-admin.php?key=YOUR_KEY&username=admin&password=YourStrongPassword';
    exit;
}

$check = $db->prepare('SELECT id FROM admins WHERE username = :u LIMIT 1');
$check->execute(['u' => $username]);
if ($check->fetch()) {
    echo "Admin '{$username}' already exists. Nothing done.";
    exit;
}

$roleStmt = $db->prepare("SELECT id FROM admin_roles WHERE name = 'Super Admin' LIMIT 1");
$roleStmt->execute();
$role = $roleStmt->fetch();

if (!$role) {
    http_response_code(500);
    echo 'Super Admin role not found — run backend/sql/29_migration_admin_rbac.sql first, then retry.';
    exit;
}

$hash = password_hash($password, PASSWORD_BCRYPT);
$stmt = $db->prepare('INSERT INTO admins (username, password_hash, role_id, is_active) VALUES (:u, :p, :r, 1)');
$stmt->execute(['u' => $username, 'p' => $hash, 'r' => (int) $role['id']]);

echo "Admin '{$username}' created successfully as Super Admin. DELETE THIS FILE NOW.";
