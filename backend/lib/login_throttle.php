<?php
/**
 * Anydrop — Restaurant + Restaurant-Staff Login Rate Limiting
 *
 * Security-hardening item #3 (docs/security.md). Generalizes
 * lib/admin_login_throttle.php's two-layer design (per-account
 * lockout + per-IP throttle) to cover `restaurant-login.php` and
 * `restaurant-staff-login.php`, which had zero brute-force protection
 * before migration 88 — see that migration's header for why a shared
 * `login_attempts` table (keyed by `actor_type`) is used instead of a
 * third copy-pasted admin_login_attempts-style table.
 *
 * Deliberately generic over `$actorType` ('restaurant' |
 * 'restaurant_staff') and the table name, rather than two near-
 * identical file copies — the per-account lockout logic is otherwise
 * byte-for-byte the same regardless of which table it's running
 * against.
 *
 * Thresholds are constants, same reasoning as admin_login_throttle.php:
 * this is a security control, not an admin-configurable business rule.
 */

require_once __DIR__ . '/../config/database.php';

/** Per-account: consecutive failures before lockout. */
const LOGIN_THROTTLE_MAX_ACCOUNT_ATTEMPTS = 5;
/** Per-account: lockout duration once the threshold is hit. */
const LOGIN_THROTTLE_ACCOUNT_LOCKOUT_MINUTES = 15;
/** Per-IP: failed attempts (across any identifiers, same actor_type) allowed in the window below. */
const LOGIN_THROTTLE_MAX_IP_ATTEMPTS = 20;
/** Per-IP: rolling window the above threshold is measured over. */
const LOGIN_THROTTLE_IP_WINDOW_MINUTES = 15;

function login_throttle_client_ip(): string
{
    return (string) ($_SERVER['REMOTE_ADDR'] ?? 'unknown');
}

/**
 * True if this IP has thrown too many failed attempts against this
 * actor_type (any identifier) in the trailing window. Checked before
 * touching restaurants/restaurant_staff at all, so a spray attack
 * never even reaches a per-account check.
 */
function login_throttle_ip_is_throttled(string $actorType, string $ip): bool
{
    $db = Database::get();
    $stmt = $db->prepare(
        "SELECT COUNT(*) AS c FROM login_attempts
         WHERE actor_type = :actor_type AND ip_address = :ip AND was_successful = 0
           AND created_at > (NOW() - INTERVAL :mins MINUTE)"
    );
    $stmt->execute([
        'actor_type' => $actorType,
        'ip' => $ip,
        'mins' => LOGIN_THROTTLE_IP_WINDOW_MINUTES,
    ]);
    $row = $stmt->fetch();
    return ((int) ($row['c'] ?? 0)) >= LOGIN_THROTTLE_MAX_IP_ATTEMPTS;
}

/** Records one login attempt (success or failure) for IP-level throttling. */
function login_throttle_record_attempt(string $actorType, string $ip, string $identifier, bool $successful): void
{
    $db = Database::get();
    $stmt = $db->prepare(
        'INSERT INTO login_attempts (actor_type, ip_address, identifier, was_successful)
         VALUES (:actor_type, :ip, :identifier, :s)'
    );
    $stmt->execute([
        'actor_type' => $actorType,
        'ip' => $ip,
        'identifier' => $identifier,
        's' => $successful ? 1 : 0,
    ]);
}

/**
 * True if this specific account row (restaurant or restaurant_staff)
 * is currently locked out (locked_until is set and still in the
 * future). Same row shape assumption as admin_login_throttle.php's
 * equivalent — caller passes whatever associative row it already
 * fetched.
 */
function login_throttle_account_is_locked(array $account): bool
{
    return !empty($account['locked_until']) && strtotime((string) $account['locked_until']) > time();
}

/** Minutes remaining on an active lockout, rounded up, minimum 1. */
function login_throttle_lockout_minutes_remaining(array $account): int
{
    $seconds = strtotime((string) $account['locked_until']) - time();
    return max(1, (int) ceil($seconds / 60));
}

/**
 * Called on a failed password check for an account row that exists.
 * Increments the counter; once it reaches the threshold, sets
 * locked_until and resets the counter to 0 (so the next successful
 * login after the lockout expires starts counting fresh).
 *
 * $table must be 'restaurants' or 'restaurant_staff' — validated with
 * an allow-list (never interpolate a caller-controlled table name
 * into SQL otherwise).
 */
function login_throttle_register_failure(string $table, int $accountId): void
{
    if (!in_array($table, ['restaurants', 'restaurant_staff'], true)) {
        throw new InvalidArgumentException('Invalid login_throttle table: ' . $table);
    }

    $db = Database::get();
    $stmt = $db->prepare("SELECT failed_login_attempts FROM {$table} WHERE id = :id LIMIT 1");
    $stmt->execute(['id' => $accountId]);
    $row = $stmt->fetch();
    $attempts = ((int) ($row['failed_login_attempts'] ?? 0)) + 1;

    if ($attempts >= LOGIN_THROTTLE_MAX_ACCOUNT_ATTEMPTS) {
        $upd = $db->prepare(
            "UPDATE {$table} SET failed_login_attempts = 0,
                locked_until = (NOW() + INTERVAL :mins MINUTE)
             WHERE id = :id"
        );
        $upd->execute(['mins' => LOGIN_THROTTLE_ACCOUNT_LOCKOUT_MINUTES, 'id' => $accountId]);
    } else {
        $upd = $db->prepare("UPDATE {$table} SET failed_login_attempts = :a WHERE id = :id");
        $upd->execute(['a' => $attempts, 'id' => $accountId]);
    }
}

/** Called on a successful login: clears any counter/lockout state. */
function login_throttle_register_success(string $table, int $accountId): void
{
    if (!in_array($table, ['restaurants', 'restaurant_staff'], true)) {
        throw new InvalidArgumentException('Invalid login_throttle table: ' . $table);
    }

    $db = Database::get();
    $stmt = $db->prepare(
        "UPDATE {$table} SET failed_login_attempts = 0, locked_until = NULL WHERE id = :id"
    );
    $stmt->execute(['id' => $accountId]);
}
