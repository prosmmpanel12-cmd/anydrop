<?php
/**
 * Anydrop — Platform Expenses Module (pending-features item #9;
 * docs/accounte.md item 11). Migration 93.
 *
 * Records the platform's own operating expenses (server costs,
 * marketing, salaries, etc.) — the one side of the money picture that
 * had no table anywhere before this. Deliberately separate from
 * platform_ledger (see migration 93's own header comment for why) and
 * deliberately append-only: recall.md rule 5 ("wrong entry -> reverse,
 * never delete/overwrite") applies here exactly as it does to every
 * other financial table in this codebase. A mis-entered expense gets
 * a reversing row (negative-of-original, linked via
 * reversed_expense_id) rather than an UPDATE/DELETE — the original
 * stays visible for audit, and the two rows net to zero in any sum.
 *
 * Area-scoped per item #8 — every list function here takes an
 * $allowedAreaIds parameter (null = unrestricted, array = filter to
 * those ids) using the exact same contract as
 * lib/admin_area_scope.php's admin_allowed_area_ids() and
 * lib/refunds.php's admin_list_refunds() already use, so a caller can
 * pass admin_allowed_area_ids($db, $adminId) straight through without
 * re-deriving anything.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/audit.php';

if (!function_exists('list_expense_categories')) {
    /**
     * All expense categories, active-only by default. Used for both
     * the admin UI's dropdown and the manage-categories screen ($activeOnly
     * = false there, so a category with historical expenses attached
     * doesn't disappear from view just because it's since been retired).
     */
    function list_expense_categories(PDO $db, bool $activeOnly = true): array
    {
        $sql = 'SELECT id, name, is_active FROM expense_categories';
        if ($activeOnly) {
            $sql .= ' WHERE is_active = 1';
        }
        $sql .= ' ORDER BY name ASC';
        return $db->query($sql)->fetchAll();
    }
}

if (!function_exists('create_expense_category')) {
    /**
     * Adds a new category. Returns the new id, or null if a category
     * with that exact name already exists (UNIQUE constraint on
     * expense_categories.name) — caller should treat null as "already
     * exists" and re-check list_expense_categories() rather than
     * surface a raw SQL error to the admin.
     */
    function create_expense_category(PDO $db, string $name): ?int
    {
        $name = trim($name);
        if ($name === '') {
            return null;
        }
        try {
            $stmt = $db->prepare('INSERT INTO expense_categories (name) VALUES (:name)');
            $stmt->execute(['name' => $name]);
            return (int) $db->lastInsertId();
        } catch (PDOException $e) {
            return null; // duplicate name (or other constraint) — not fatal, caller shows a friendly message
        }
    }
}

if (!function_exists('set_expense_category_active')) {
    /** Toggle a category's active flag. Never deletes — a category with existing expense rows can't be removed, only hidden from the dropdown for new entries. */
    function set_expense_category_active(PDO $db, int $categoryId, bool $active): bool
    {
        $stmt = $db->prepare('UPDATE expense_categories SET is_active = :active WHERE id = :id');
        return $stmt->execute(['active' => $active ? 1 : 0, 'id' => $categoryId]);
    }
}

if (!function_exists('record_expense')) {
    /**
     * Records a new operating expense. $data keys: category_id (int,
     * required), area_id (int|null), amount (float, must be > 0),
     * expense_date ('Y-m-d', required), vendor (string|null),
     * payment_method (one of platform_expenses.payment_method's ENUM,
     * defaults to 'other' if omitted/invalid), reference (string|null),
     * note (string|null), receipt_path (string|null — already-saved
     * relative path, this function does not touch $_FILES itself, same
     * division of labour as admin/settlements.php's
     * save_settlement_screenshot() being called BEFORE record_settlement()).
     *
     * Returns ['ok' => true, 'id' => int] or ['ok' => false, 'error' => string].
     * A scoped admin creating an expense for an out-of-scope area_id
     * must be checked by the CALLER (admin_can_access_area()) before
     * this is invoked — this function itself has no admin context to
     * check against, same division of responsibility as
     * lib/refunds.php's functions.
     */
    function record_expense(PDO $db, array $data, int $adminId): array
    {
        $categoryId = (int) ($data['category_id'] ?? 0);
        $amount = (float) ($data['amount'] ?? 0);
        $expenseDate = trim((string) ($data['expense_date'] ?? ''));

        if ($categoryId <= 0) {
            return ['ok' => false, 'error' => 'Category is required.'];
        }
        if ($amount <= 0) {
            return ['ok' => false, 'error' => 'Amount must be greater than zero.'];
        }
        if ($expenseDate === '' || !preg_match('/^\d{4}-\d{2}-\d{2}$/', $expenseDate)) {
            return ['ok' => false, 'error' => 'A valid expense date is required.'];
        }

        $validMethods = ['cash', 'bank_transfer', 'upi', 'card', 'other'];
        $method = in_array($data['payment_method'] ?? '', $validMethods, true) ? $data['payment_method'] : 'other';

        $areaId = isset($data['area_id']) && (int) $data['area_id'] > 0 ? (int) $data['area_id'] : null;
        $vendor = isset($data['vendor']) && trim((string) $data['vendor']) !== '' ? trim((string) $data['vendor']) : null;
        $reference = isset($data['reference']) && trim((string) $data['reference']) !== '' ? trim((string) $data['reference']) : null;
        $note = isset($data['note']) && trim((string) $data['note']) !== '' ? trim((string) $data['note']) : null;
        $receiptPath = isset($data['receipt_path']) && $data['receipt_path'] !== '' ? (string) $data['receipt_path'] : null;

        $stmt = $db->prepare(
            'INSERT INTO platform_expenses
                (category_id, area_id, amount, expense_date, vendor, payment_method, reference, note, receipt_path, created_by_admin_id)
             VALUES
                (:category_id, :area_id, :amount, :expense_date, :vendor, :payment_method, :reference, :note, :receipt_path, :admin_id)'
        );
        $stmt->execute([
            'category_id' => $categoryId,
            'area_id' => $areaId,
            'amount' => $amount,
            'expense_date' => $expenseDate,
            'vendor' => $vendor,
            'payment_method' => $method,
            'reference' => $reference,
            'note' => $note,
            'receipt_path' => $receiptPath,
            'admin_id' => $adminId,
        ]);
        $id = (int) $db->lastInsertId();

        write_audit_log('admin', $adminId, 'expense_recorded', [
            'expense_id' => $id,
            'category_id' => $categoryId,
            'area_id' => $areaId,
            'amount' => $amount,
            'expense_date' => $expenseDate,
        ]);

        return ['ok' => true, 'id' => $id];
    }
}

if (!function_exists('reverse_expense')) {
    /**
     * Reverses a previously-recorded expense by inserting a new row
     * with the SAME category/area/date context but a negative amount
     * and reversed_expense_id pointing at the original — append-only,
     * per this file's own header comment. Refuses to reverse a row
     * that is itself already a reversal (reversed_expense_id IS NOT
     * NULL) or that has already been reversed by some other row, so a
     * single mistake can only ever produce exactly one offsetting
     * entry, never a chain.
     *
     * Returns ['ok' => true, 'id' => int] or ['ok' => false, 'error' => string].
     */
    function reverse_expense(PDO $db, int $expenseId, int $adminId, ?string $reason = null): array
    {
        $stmt = $db->prepare('SELECT * FROM platform_expenses WHERE id = :id');
        $stmt->execute(['id' => $expenseId]);
        $original = $stmt->fetch();
        if (!$original) {
            return ['ok' => false, 'error' => 'Expense not found.'];
        }
        if ($original['reversed_expense_id'] !== null) {
            return ['ok' => false, 'error' => 'This is already a reversal entry and cannot itself be reversed.'];
        }

        $alreadyReversedStmt = $db->prepare('SELECT id FROM platform_expenses WHERE reversed_expense_id = :id LIMIT 1');
        $alreadyReversedStmt->execute(['id' => $expenseId]);
        if ($alreadyReversedStmt->fetch()) {
            return ['ok' => false, 'error' => 'This expense has already been reversed.'];
        }

        $note = 'Reversal of expense #' . $expenseId . ($reason !== null && trim($reason) !== '' ? ' — ' . trim($reason) : '');

        $insert = $db->prepare(
            'INSERT INTO platform_expenses
                (category_id, area_id, amount, expense_date, vendor, payment_method, reference, note, reversed_expense_id, created_by_admin_id)
             VALUES
                (:category_id, :area_id, :amount, :expense_date, :vendor, :payment_method, :reference, :note, :reversed_id, :admin_id)'
        );
        $insert->execute([
            'category_id' => $original['category_id'],
            'area_id' => $original['area_id'],
            'amount' => -1 * (float) $original['amount'],
            'expense_date' => date('Y-m-d'),
            'vendor' => $original['vendor'],
            'payment_method' => $original['payment_method'],
            'reference' => $original['reference'],
            'note' => $note,
            'reversed_id' => $expenseId,
            'admin_id' => $adminId,
        ]);
        $id = (int) $db->lastInsertId();

        write_audit_log('admin', $adminId, 'expense_reversed', [
            'reversal_id' => $id,
            'original_expense_id' => $expenseId,
            'reason' => $reason,
        ]);

        return ['ok' => true, 'id' => $id];
    }
}

if (!function_exists('list_expenses')) {
    /**
     * Filterable expense list, newest first. $filters keys (all
     * optional): category_id, area_id, from (Y-m-d), to (Y-m-d).
     * $allowedAreaIds follows the same null=unrestricted /
     * array=restricted contract as admin_area_scope_sql_filter() and
     * admin_list_refunds() — a scoped admin's platform-wide (NULL
     * area_id) expenses are excluded, same "unassigned = denied for
     * scoped admins" rule admin_can_access_area() already applies
     * everywhere else, since a platform-wide expense can't be proven
     * to belong to any one admin's granted subtree.
     */
    function list_expenses(PDO $db, array $filters = [], ?array $allowedAreaIds = null): array
    {
        $where = [];
        $params = [];

        if (!empty($filters['category_id'])) {
            $where[] = 'e.category_id = :category_id';
            $params['category_id'] = (int) $filters['category_id'];
        }
        if (!empty($filters['area_id'])) {
            $where[] = 'e.area_id = :area_id';
            $params['area_id'] = (int) $filters['area_id'];
        }
        if (!empty($filters['from'])) {
            $where[] = 'e.expense_date >= :from_date';
            $params['from_date'] = $filters['from'];
        }
        if (!empty($filters['to'])) {
            $where[] = 'e.expense_date <= :to_date';
            $params['to_date'] = $filters['to'];
        }

        if ($allowedAreaIds !== null) {
            if (empty($allowedAreaIds)) {
                // Fail closed — same reasoning admin_list_refunds() uses
                // for a scoped admin with no granted areas at all.
                $where[] = '1 = 0';
            } else {
                $placeholders = [];
                foreach (array_values($allowedAreaIds) as $i => $aid) {
                    $key = "scope_area_$i";
                    $placeholders[] = ":$key";
                    $params[$key] = $aid;
                }
                $where[] = 'e.area_id IN (' . implode(',', $placeholders) . ')';
            }
        }

        $whereSql = $where ? ('WHERE ' . implode(' AND ', $where)) : '';

        $stmt = $db->prepare(
            "SELECT e.*, c.name AS category_name, sa.name AS area_name,
                    a.username AS created_by_username,
                    ro.id AS reversed_by_id
             FROM platform_expenses e
             JOIN expense_categories c ON c.id = e.category_id
             LEFT JOIN service_areas sa ON sa.id = e.area_id
             LEFT JOIN admins a ON a.id = e.created_by_admin_id
             LEFT JOIN platform_expenses ro ON ro.reversed_expense_id = e.id
             $whereSql
             ORDER BY e.expense_date DESC, e.id DESC"
        );
        $stmt->execute($params);
        return $stmt->fetchAll();
    }
}

if (!function_exists('expense_area_id')) {
    /**
     * Resolves a single expense row's area_id straight from the DB —
     * used by the admin page's POST handler to re-check area access
     * server-side before allowing a Reverse action, same "re-resolve,
     * don't trust the form" shape admin/refunds.php's
     * admin_refund_area_id() and every other Item #8 POST handler
     * already uses. Returns null both when the expense doesn't exist
     * and when it's genuinely platform-wide — caller treats both the
     * same way (admin_can_access_area() already denies null to a
     * scoped admin).
     */
    function expense_area_id(PDO $db, int $expenseId): ?int
    {
        $stmt = $db->prepare('SELECT area_id FROM platform_expenses WHERE id = :id LIMIT 1');
        $stmt->execute(['id' => $expenseId]);
        $row = $stmt->fetch();
        return $row && $row['area_id'] !== null ? (int) $row['area_id'] : null;
    }
}

if (!function_exists('sum_expenses')) {
    /**
     * Total of all NET expenses (originals + reversals combined —
     * reversals are negative, so a reversed expense contributes zero
     * to the sum) matching the same filters/scope as list_expenses().
     * Used for the admin page's top "Total Expenses" card so it always
     * agrees with what the list below it shows.
     */
    function sum_expenses(PDO $db, array $filters = [], ?array $allowedAreaIds = null): float
    {
        $rows = list_expenses($db, $filters, $allowedAreaIds);
        $total = 0.0;
        foreach ($rows as $r) {
            $total += (float) $r['amount'];
        }
        return $total;
    }
}
