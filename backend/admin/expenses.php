<?php
/**
 * Anydrop — Admin Web UI: Platform Expenses (pending-features item #9;
 * docs/accounte.md item 11). Migration 93.
 *
 * Records the platform's own operating expenses — server costs,
 * marketing, salaries, office rent, etc. — the one side of the money
 * picture with no table anywhere before this session (every other
 * side: restaurant dues, rider payouts, platform revenue, refunds,
 * was already tracked). See lib/expenses.php's own header comment for
 * why this is a dedicated table rather than a new platform_ledger
 * entry_type.
 *
 * Append-only: no Edit action anywhere on this page. A mis-entered
 * expense is fixed with Reverse (writes an offsetting negative row,
 * see lib/expenses.php's reverse_expense()) — same "wrong entry ->
 * reverse, never delete/overwrite" rule (recall.md rule 5) every other
 * financial page in this admin panel already follows.
 *
 * Area-scoped per item #8 (migration 92 / lib/admin_area_scope.php):
 * the list, the total card, the Area dropdown in the Add form, and the
 * server-side check on Reverse all respect admin_allowed_area_ids() —
 * same shape as refunds.php/settlements.php/cash-flow.php/analytics.php's
 * own Item #8 sessions (docs 138-140).
 *
 * Gated on expenses_view (list) / expenses_manage (add/reverse/manage
 * categories) — new permission pair from migration 93, deliberately
 * separate from payouts_view/payouts_manage since an operating expense
 * is a distinct blast radius from a restaurant/rider payout (same
 * reasoning migration 42b gives for refunds_view/refunds_manage being
 * separate from payment_providers_manage).
 *
 * STATUS: 🆕 BUILT 2026-09-13 (Item #9) — NOT build/device-verified,
 * same standing sandbox limitation as every other page in this admin
 * panel this month (no PHP CLI/live DB here). Needs migration 93 run,
 * then a live click-through: record an expense, confirm it appears in
 * the list and the Total card moves; record a second one with an
 * area_id set as a scoped test admin, confirm an unrestricted admin
 * sees both while the scoped admin sees only their own; Reverse one,
 * confirm the reversal row appears and the Total nets back down;
 * attempt to Reverse the same expense twice, confirm the second
 * attempt is rejected; add a new expense category, confirm it appears
 * in the Add-expense dropdown immediately.
 */

require_once __DIR__ . '/_bootstrap.php';
require_once __DIR__ . '/../lib/expenses.php';
require_once __DIR__ . '/../lib/admin_area_scope.php';

$admin = admin_require_login();
admin_require_permission($admin, 'expenses_view');
$canManage = admin_has_permission((int) $admin['id'], 'expenses_manage');
$db = Database::get();

$scopedAreaIds = admin_allowed_area_ids($db, (int) $admin['id']);
$isAreaScoped = $scopedAreaIds !== null;

const MAX_RECEIPT_BYTES = 5 * 1024 * 1024; // 5 MB — same cap as settlements.php's screenshot upload
const RECEIPT_MIME = [
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'image/webp' => 'webp',
    'application/pdf' => 'pdf',
];

/**
 * Validates and saves an optional receipt/invoice upload. Mirrors
 * admin/settlements.php's save_settlement_screenshot() (size cap, real
 * -content MIME sniff via finfo, never trust the extension) but also
 * accepts a PDF, since an expense receipt is far more likely to be an
 * emailed invoice PDF than a screenshot.
 *
 * Returns the stored relative path, or null with $error set if
 * something's wrong. Returns null with $error left null when no file
 * was chosen — a receipt is optional, that is not itself a failure.
 */
function save_expense_receipt(array $file, ?string &$error): ?string
{
    if (!isset($file['error']) || $file['error'] === UPLOAD_ERR_NO_FILE) {
        return null;
    }
    if ($file['error'] !== UPLOAD_ERR_OK) {
        $error = 'Receipt upload failed.';
        return null;
    }
    if ($file['size'] > MAX_RECEIPT_BYTES) {
        $error = 'Receipt is too large (max 5 MB).';
        return null;
    }
    $finfo = finfo_open(FILEINFO_MIME_TYPE);
    $mime = finfo_file($finfo, $file['tmp_name']);
    finfo_close($finfo);
    if (!isset(RECEIPT_MIME[$mime])) {
        $error = 'Unsupported file type — use JPG, PNG, WEBP, or PDF.';
        return null;
    }
    $ext = RECEIPT_MIME[$mime];

    $uploadDir = __DIR__ . '/../uploads/expense_receipts';
    if (!is_dir($uploadDir)) {
        mkdir($uploadDir, 0755, true);
    }
    $filename = 'expense_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
    $destPath = $uploadDir . '/' . $filename;

    if (!move_uploaded_file($file['tmp_name'], $destPath)) {
        $error = 'Could not save the uploaded receipt.';
        return null;
    }
    return 'uploads/expense_receipts/' . $filename;
}

$flash = null;
$flashType = 'success';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    admin_require_permission($admin, 'expenses_manage');
    if (!admin_verify_csrf($_POST['csrf_token'] ?? '')) {
        $flash = 'Session expired — please try again.';
        $flashType = 'error';
    } else {
        $formAction = $_POST['form_action'] ?? '';

        if ($formAction === 'record_expense') {
            $postedAreaId = isset($_POST['area_id']) && (int) $_POST['area_id'] > 0 ? (int) $_POST['area_id'] : null;
            if (!admin_can_access_area($db, (int) $admin['id'], $postedAreaId)) {
                $flash = 'You cannot record an expense for an area outside your admin scope.';
                $flashType = 'error';
            } else {
                $uploadError = null;
                $receiptPath = isset($_FILES['receipt']) ? save_expense_receipt($_FILES['receipt'], $uploadError) : null;
                if ($uploadError !== null) {
                    $flash = $uploadError;
                    $flashType = 'error';
                } else {
                    $result = record_expense($db, [
                        'category_id' => $_POST['category_id'] ?? 0,
                        'area_id' => $postedAreaId,
                        'amount' => $_POST['amount'] ?? 0,
                        'expense_date' => $_POST['expense_date'] ?? '',
                        'vendor' => $_POST['vendor'] ?? null,
                        'payment_method' => $_POST['payment_method'] ?? 'other',
                        'reference' => $_POST['reference'] ?? null,
                        'note' => $_POST['note'] ?? null,
                        'receipt_path' => $receiptPath,
                    ], (int) $admin['id']);
                    $flash = $result['ok'] ? 'Expense recorded.' : $result['error'];
                    $flashType = $result['ok'] ? 'success' : 'error';
                }
            }
        } elseif ($formAction === 'reverse_expense') {
            $expenseId = (int) ($_POST['expense_id'] ?? 0);
            $targetAreaId = expense_area_id($db, $expenseId);
            if (!admin_can_access_area($db, (int) $admin['id'], $targetAreaId)) {
                $flash = 'This expense is outside the area(s) your admin account is scoped to.';
                $flashType = 'error';
            } else {
                $reason = trim($_POST['reverse_reason'] ?? '');
                $result = reverse_expense($db, $expenseId, (int) $admin['id'], $reason !== '' ? $reason : null);
                $flash = $result['ok'] ? 'Expense reversed.' : $result['error'];
                $flashType = $result['ok'] ? 'success' : 'error';
            }
        } elseif ($formAction === 'add_category') {
            $name = trim($_POST['new_category_name'] ?? '');
            $newId = create_expense_category($db, $name);
            $flash = $newId !== null ? 'Category added.' : 'Could not add category — it may already exist, or the name was blank.';
            $flashType = $newId !== null ? 'success' : 'error';
        } elseif ($formAction === 'toggle_category') {
            $categoryId = (int) ($_POST['category_id'] ?? 0);
            $active = ($_POST['set_active'] ?? '') === '1';
            set_expense_category_active($db, $categoryId, $active);
            $flash = $active ? 'Category re-enabled.' : 'Category disabled (existing expenses keep showing it).';
            $flashType = 'success';
        }
    }
}

// ---------- Filters (GET) ----------
$fCategoryId = isset($_GET['category_id']) ? (int) $_GET['category_id'] : 0;
$fAreaId = isset($_GET['area_id']) ? (int) $_GET['area_id'] : 0;
$fFrom = trim($_GET['from'] ?? '');
$fTo = trim($_GET['to'] ?? '');

$filters = [];
if ($fCategoryId > 0) {
    $filters['category_id'] = $fCategoryId;
}
if ($fAreaId > 0) {
    $filters['area_id'] = $fAreaId;
}
if ($fFrom !== '') {
    $filters['from'] = $fFrom;
}
if ($fTo !== '') {
    $filters['to'] = $fTo;
}

$expenses = list_expenses($db, $filters, $scopedAreaIds);
$totalExpenses = sum_expenses($db, $filters, $scopedAreaIds);

$categoriesForFilter = list_expense_categories($db, false); // include inactive so a filter on a since-disabled category still works
$categoriesForAdd = list_expense_categories($db, true);     // only active ones offered for NEW expenses

$areaOptions = $db->query('SELECT id, name, parent_id FROM service_areas ORDER BY name')->fetchAll();
$areaNodeById = [];
foreach ($areaOptions as $row) {
    $areaNodeById[(int) $row['id']] = $row;
}
// A scoped admin should only be offered their own allowed areas in the
// Add-expense / filter dropdowns — same "can't even select an
// out-of-area option" consistency choice analytics.php's Item #8
// session (doc 140) made for its Restaurant filter dropdown.
$areaOptionsForAdmin = $isAreaScoped
    ? array_values(array_filter($areaOptions, static fn($a) => in_array((int) $a['id'], $scopedAreaIds, true)))
    : $areaOptions;

$paymentMethodLabels = [
    'cash' => 'Cash',
    'bank_transfer' => 'Bank Transfer',
    'upi' => 'UPI',
    'card' => 'Card',
    'other' => 'Other',
];

$csrf = admin_csrf_token();
$pageTitle = 'Expenses';
$activeNav = 'expenses';
require __DIR__ . '/_layout_head.php';
?>

<div class="section">
<div class="card">
    <h2>Platform Expenses</h2>
    <p class="muted">
        Records the platform's own operating costs — server bills,
        marketing spend, salaries, office rent, and so on. This is
        separate from restaurant/rider payouts and refunds, which have
        their own pages. Entries here are permanent: a mistake is
        fixed with Reverse (which adds an offsetting entry), never
        edited or deleted, so the trail always stays intact.
    </p>
    <?php if ($isAreaScoped): ?>
        <p class="muted">🔒 Your admin account is area-scoped — only expenses tagged to your assigned area(s) are shown. Platform-wide expenses (no area) are not visible to a scoped admin.</p>
    <?php endif; ?>

    <div class="stat-cards" style="display:flex; gap:16px; flex-wrap:wrap; margin:16px 0;">
        <div class="stat-card" style="background:#f7f7f9; border-radius:10px; padding:14px 18px; min-width:180px;">
            <div class="muted" style="font-size:12px;">Total Expenses (filtered)</div>
            <div style="font-size:22px; font-weight:600;">₹<?= admin_escape(number_format($totalExpenses, 2)) ?></div>
        </div>
        <div class="stat-card" style="background:#f7f7f9; border-radius:10px; padding:14px 18px; min-width:180px;">
            <div class="muted" style="font-size:12px;">Entries (filtered)</div>
            <div style="font-size:22px; font-weight:600;"><?= count($expenses) ?></div>
        </div>
    </div>

    <form method="get" class="form-grid" style="margin-bottom:18px;">
        <div>
            <label class="field-label">Category</label>
            <select name="category_id">
                <option value="0">All categories</option>
                <?php foreach ($categoriesForFilter as $c): ?>
                    <option value="<?= (int) $c['id'] ?>" <?= $fCategoryId === (int) $c['id'] ? 'selected' : '' ?>>
                        <?= admin_escape($c['name']) ?><?= $c['is_active'] ? '' : ' (disabled)' ?>
                    </option>
                <?php endforeach; ?>
            </select>
        </div>
        <div>
            <label class="field-label">Area</label>
            <select name="area_id">
                <option value="0">All areas<?= $isAreaScoped ? ' (your scope)' : '' ?></option>
                <?php foreach ($areaOptionsForAdmin as $a): ?>
                    <option value="<?= (int) $a['id'] ?>" <?= $fAreaId === (int) $a['id'] ? 'selected' : '' ?>>
                        <?= admin_escape(admin_area_breadcrumb_compact($a, $areaNodeById)) ?>
                    </option>
                <?php endforeach; ?>
            </select>
        </div>
        <div>
            <label class="field-label">From</label>
            <input type="date" name="from" value="<?= admin_escape($fFrom) ?>">
        </div>
        <div>
            <label class="field-label">To</label>
            <input type="date" name="to" value="<?= admin_escape($fTo) ?>">
        </div>
        <div style="display:flex; align-items:flex-end;">
            <button type="submit" class="btn btn-outline">Filter</button>
        </div>
    </form>

    <?php if (empty($expenses)): ?>
        <p class="muted">No expenses recorded yet for this filter.</p>
    <?php else: ?>
    <div class="table-responsive">
    <table>
        <tr>
            <th>Date</th><th>Category</th><th>Area</th><th>Amount</th>
            <th>Vendor</th><th>Method</th><th>Reference</th><th>Note</th>
            <th>Receipt</th><th>Recorded by</th><?php if ($canManage): ?><th></th><?php endif; ?>
        </tr>
        <?php foreach ($expenses as $e):
            $isReversal = $e['reversed_expense_id'] !== null;
            $alreadyReversed = $e['reversed_by_id'] !== null;
            $amountNum = (float) $e['amount'];
        ?>
        <tr<?= $isReversal ? ' style="opacity:0.75;"' : '' ?>>
            <td><?= admin_escape($e['expense_date']) ?></td>
            <td><?= admin_escape($e['category_name']) ?></td>
            <td><?= admin_escape($e['area_name'] ?? 'Platform-wide') ?></td>
            <td style="<?= $amountNum < 0 ? 'color:#b3261e;' : '' ?>">
                ₹<?= admin_escape(number_format($amountNum, 2)) ?>
                <?php if ($isReversal): ?><span class="badge inactive" style="margin-left:6px;">Reversal</span><?php endif; ?>
                <?php if ($alreadyReversed): ?><span class="badge inactive" style="margin-left:6px;">Reversed</span><?php endif; ?>
            </td>
            <td><?= admin_escape($e['vendor'] ?? '—') ?></td>
            <td><?= admin_escape($paymentMethodLabels[$e['payment_method']] ?? $e['payment_method']) ?></td>
            <td><?= admin_escape($e['reference'] ?? '—') ?></td>
            <td><?= admin_escape($e['note'] ?? '—') ?></td>
            <td>
                <?php if (!empty($e['receipt_path'])): ?>
                    <a href="<?= admin_escape(admin_base_url()) ?>/<?= admin_escape($e['receipt_path']) ?>" target="_blank" rel="noopener">View</a>
                <?php else: ?>—<?php endif; ?>
            </td>
            <td><?= admin_escape($e['created_by_username'] ?? '—') ?></td>
            <?php if ($canManage): ?>
            <td class="row-actions">
                <?php if (!$isReversal && !$alreadyReversed): ?>
                <button type="button" class="btn btn-outline danger" data-open-dialog="reverse-<?= (int) $e['id'] ?>">Reverse</button>
                <?php endif; ?>
            </td>
            <?php endif; ?>
        </tr>
        <?php endforeach; ?>
    </table>
    </div>
    <?php endif; ?>
</div>
</div>

<?php if ($canManage): ?>
<div class="section">
<div class="card">
    <h2>Record New Expense</h2>
    <form method="post" enctype="multipart/form-data" class="form-grid">
        <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
        <input type="hidden" name="form_action" value="record_expense">
        <div>
            <label class="field-label" for="exp-category">Category</label>
            <select id="exp-category" name="category_id" required>
                <option value="">Select category</option>
                <?php foreach ($categoriesForAdd as $c): ?>
                    <option value="<?= (int) $c['id'] ?>"><?= admin_escape($c['name']) ?></option>
                <?php endforeach; ?>
            </select>
        </div>
        <div>
            <label class="field-label" for="exp-area">Area (optional — leave blank if platform-wide)</label>
            <select id="exp-area" name="area_id">
                <option value="">Platform-wide</option>
                <?php foreach ($areaOptionsForAdmin as $a): ?>
                    <option value="<?= (int) $a['id'] ?>"><?= admin_escape(admin_area_breadcrumb_compact($a, $areaNodeById)) ?></option>
                <?php endforeach; ?>
            </select>
        </div>
        <div>
            <label class="field-label" for="exp-amount">Amount (₹)</label>
            <input type="number" id="exp-amount" name="amount" min="0.01" step="0.01" required>
        </div>
        <div>
            <label class="field-label" for="exp-date">Expense date</label>
            <input type="date" id="exp-date" name="expense_date" required value="<?= admin_escape(date('Y-m-d')) ?>">
        </div>
        <div>
            <label class="field-label" for="exp-vendor">Vendor (optional)</label>
            <input type="text" id="exp-vendor" name="vendor" maxlength="150">
        </div>
        <div>
            <label class="field-label" for="exp-method">Payment method</label>
            <select id="exp-method" name="payment_method">
                <?php foreach ($paymentMethodLabels as $val => $label): ?>
                    <option value="<?= admin_escape($val) ?>" <?= $val === 'other' ? 'selected' : '' ?>><?= admin_escape($label) ?></option>
                <?php endforeach; ?>
            </select>
        </div>
        <div>
            <label class="field-label" for="exp-reference">Reference / Invoice no. (optional)</label>
            <input type="text" id="exp-reference" name="reference" maxlength="100">
        </div>
        <div>
            <label class="field-label" for="exp-receipt">Receipt (optional — JPG/PNG/WEBP/PDF, max 5 MB)</label>
            <input type="file" id="exp-receipt" name="receipt" accept="image/jpeg,image/png,image/webp,application/pdf">
        </div>
        <div style="grid-column:1 / -1;">
            <label class="field-label" for="exp-note">Note (optional)</label>
            <textarea id="exp-note" name="note" rows="2" maxlength="500"></textarea>
        </div>
        <div>
            <button type="submit" class="btn btn-primary">Record Expense</button>
        </div>
    </form>
</div>
</div>

<div class="section">
<div class="card">
    <h2>Expense Categories</h2>
    <div class="table-responsive">
    <table>
        <tr><th>Name</th><th>Status</th><th></th></tr>
        <?php foreach ($categoriesForFilter as $c): ?>
        <tr>
            <td><?= admin_escape($c['name']) ?></td>
            <td><span class="badge <?= $c['is_active'] ? 'active' : 'inactive' ?>"><?= $c['is_active'] ? 'Active' : 'Disabled' ?></span></td>
            <td>
                <form method="post" style="display:inline;">
                    <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                    <input type="hidden" name="form_action" value="toggle_category">
                    <input type="hidden" name="category_id" value="<?= (int) $c['id'] ?>">
                    <input type="hidden" name="set_active" value="<?= $c['is_active'] ? '0' : '1' ?>">
                    <button type="submit" class="btn btn-outline"><?= $c['is_active'] ? 'Disable' : 'Enable' ?></button>
                </form>
            </td>
        </tr>
        <?php endforeach; ?>
    </table>
    </div>

    <form method="post" style="margin-top:14px; display:flex; gap:10px; align-items:flex-end;">
        <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
        <input type="hidden" name="form_action" value="add_category">
        <div>
            <label class="field-label" for="new-cat-name">New category name</label>
            <input type="text" id="new-cat-name" name="new_category_name" maxlength="100" required>
        </div>
        <button type="submit" class="btn btn-outline">Add Category</button>
    </form>
</div>
</div>

<?php foreach ($expenses as $e):
    if ($e['reversed_expense_id'] !== null || $e['reversed_by_id'] !== null) {
        continue; // Reverse dialog only makes sense for a live, not-yet-reversed original
    }
    $eid = (int) $e['id'];
?>
<dialog class="modal" id="reverse-<?= $eid ?>">
    <form method="post">
        <div class="modal-body">
            <h3 class="modal-title">Reverse expense — <?= admin_escape($e['category_name']) ?>, ₹<?= admin_escape(number_format((float) $e['amount'], 2)) ?></h3>
            <p class="modal-text">This adds an offsetting entry dated today; the original stays in the list for the audit trail.</p>
            <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
            <input type="hidden" name="form_action" value="reverse_expense">
            <input type="hidden" name="expense_id" value="<?= $eid ?>">
            <label class="field-label" for="reverse-reason-<?= $eid ?>">Reason (optional)</label>
            <textarea id="reverse-reason-<?= $eid ?>" name="reverse_reason" rows="2"></textarea>
        </div>
        <div class="modal-actions">
            <button type="button" class="btn btn-outline" data-close-dialog>Cancel</button>
            <button type="submit" class="btn btn-outline danger">Reverse</button>
        </div>
    </form>
</dialog>
<?php endforeach; ?>
<?php endif; ?>

<?php require __DIR__ . '/_layout_foot.php'; ?>
