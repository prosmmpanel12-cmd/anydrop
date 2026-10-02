<?php
/**
 * Anydrop — Admin Web UI: Restaurant Payout Requests
 * (PENDING_FEATURES_PRIORITY item #26, migration 97).
 *
 * Lifecycle: requested -> approved -> completed
 *                       \-> rejected (from requested or approved only —
 *                           once completed, real money has moved via
 *                           record_settlement(), same as every other
 *                           payout flow in this codebase)
 *
 * FREEZE model (app-owner decision, 2026-09-22): the amount shown here
 * was fixed the moment the restaurant tapped Request — it does NOT
 * reflect the restaurant's current_due as of right now. If current_due
 * has moved since (new orders, refunds), that's the restaurant's NEXT
 * request, not this one. See lib/restaurant_payout.php's file kdoc for
 * the full reasoning.
 *
 * NO REAL PAYOUT GATEWAY, same manual model as admin/settlements.php
 * (whose exact record_settlement() write path Complete below reuses) —
 * the admin sends the actual bank/UPI transfer themselves, then records
 * the reference here.
 *
 * This is a SEPARATE screen from admin/settlements.php's own Pay Now
 * form — that one is admin-initiated with no request behind it; this
 * one reviews a RESTAURANT-INITIATED request. Both correctly call the
 * same record_settlement(), they are just two independent entry points
 * into it (same relationship rider-payouts.php has with rider-earnings.php's
 * manual Record Payout).
 *
 * No batch pay here (unlike rider-payouts.php) — restaurant settlements
 * have never had a multi-step processing stage to batch, per migration
 * 97's own note on why this table has no 'processing' status.
 *
 * Gated on `restaurant_payouts_view` (list) / `restaurant_payouts_manage`
 * (act) — migration 97's new permission pair.
 *
 * STATUS: 🟡 BUILT 2026-09-22 — NOT build/device-verified, same standing
 * sandbox limitation as every other admin page in this project. Needs
 * migration 97 run, then a live click-through: request a payout as a
 * restaurant (needs verified bank details on file + a negative
 * current_due) -> confirm a 'requested' row appears here with the
 * FROZEN amount -> Approve -> Complete (enter UTR) -> confirm
 * restaurant_payments + restaurant_due_ledger both get a
 * settlement_to_restaurant row via record_settlement() exactly as Pay
 * Now already does -> confirm current_due moved by the frozen amount,
 * not by whatever current_due happened to be at Complete time. Also
 * test: a restaurant already has a request_already_open error when
 * trying to request again with one still requested/approved; Reject
 * from both requested and approved states (no ledger change expected,
 * since request time never touched the ledger).
 */

require_once __DIR__ . '/_bootstrap.php';
require_once __DIR__ . '/../lib/restaurant_payout.php';

$admin = admin_require_login();
admin_require_permission($admin, 'restaurant_payouts_view');
$db = Database::get();

$canManage = admin_has_permission((int) $admin['id'], 'restaurant_payouts_manage');

const MAX_RESTAURANT_PAYOUT_SCREENSHOT_BYTES = 5 * 1024 * 1024; // 5 MB — same cap as settlements.php
const RESTAURANT_PAYOUT_SCREENSHOT_MIME = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];

/**
 * Same optional transfer-proof screenshot settlements.php's/
 * rider-payouts.php's own copies offer — duplicated rather than shared,
 * same "each admin page keeps its own copy" convention those two files'
 * kdocs already note for this exact function.
 */
function save_restaurant_payout_screenshot(array $file, ?string &$error): ?string {
    if (!isset($file['error']) || $file['error'] === UPLOAD_ERR_NO_FILE) {
        return null;
    }
    if ($file['error'] !== UPLOAD_ERR_OK) {
        $error = 'Screenshot upload failed.';
        return null;
    }
    if ($file['size'] > MAX_RESTAURANT_PAYOUT_SCREENSHOT_BYTES) {
        $error = 'Screenshot is too large (max 5 MB).';
        return null;
    }
    $finfo = finfo_open(FILEINFO_MIME_TYPE);
    $mime = finfo_file($finfo, $file['tmp_name']);
    finfo_close($finfo);
    if (!isset(RESTAURANT_PAYOUT_SCREENSHOT_MIME[$mime])) {
        $error = 'Unsupported file type — use JPG, PNG, or WEBP.';
        return null;
    }
    $ext = RESTAURANT_PAYOUT_SCREENSHOT_MIME[$mime];

    $uploadDir = __DIR__ . '/../uploads/restaurant_payout_screenshots';
    if (!is_dir($uploadDir)) {
        mkdir($uploadDir, 0755, true);
    }
    $filename = 'payout_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
    $destPath = $uploadDir . '/' . $filename;

    if (!move_uploaded_file($file['tmp_name'], $destPath)) {
        $error = 'Could not save the uploaded screenshot.';
        return null;
    }
    return 'uploads/restaurant_payout_screenshots/' . $filename;
}

$flash = null;
$flashType = 'success';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    admin_require_permission($admin, 'restaurant_payouts_manage');
    if (!admin_verify_csrf($_POST['csrf_token'] ?? '')) {
        $flash = 'Session expired — please try again.';
        $flashType = 'error';
    } else {
        $formAction = $_POST['form_action'] ?? '';
        $requestId = (int) ($_POST['request_id'] ?? 0);

        if ($formAction === 'approve') {
            $result = approve_restaurant_payout_request($db, $requestId, $admin['id']);
            $flash = $result['ok'] ? 'Payout request approved.' : 'Could not approve (it may have already been resolved).';
            $flashType = $result['ok'] ? 'success' : 'error';
        } elseif ($formAction === 'complete') {
            $utr = trim((string) ($_POST['utr_number'] ?? '')) ?: null;
            $remarks = trim((string) ($_POST['remarks'] ?? '')) ?: null;
            $screenshotError = null;
            $screenshotUrl = isset($_FILES['screenshot'])
                ? save_restaurant_payout_screenshot($_FILES['screenshot'], $screenshotError)
                : null;
            if ($screenshotError !== null) {
                $flash = $screenshotError;
                $flashType = 'error';
            } else {
                $result = complete_restaurant_payout_request($db, $requestId, $admin['id'], $utr, $screenshotUrl, $remarks);
                $flash = $result['ok'] ? 'Payout completed — ledger updated.' : ('Could not complete: ' . ($result['error'] ?? 'unknown'));
                $flashType = $result['ok'] ? 'success' : 'error';
            }
        } elseif ($formAction === 'reject') {
            $reason = trim($_POST['reject_reason'] ?? '');
            $result = reject_restaurant_payout_request($db, $requestId, $admin['id'], $reason);
            $flash = $result['ok'] ? 'Payout request rejected.' : ('Could not reject: ' . ($result['error'] ?? 'unknown'));
            $flashType = $result['ok'] ? 'success' : 'error';
        }
    }
}

$requests = admin_list_restaurant_payout_requests($db);

$statusLabels = [
    'requested' => 'Requested',
    'approved' => 'Approved',
    'completed' => 'Completed',
    'rejected' => 'Rejected',
];

$csrf = admin_csrf_token();
$pageTitle = 'Restaurant Payout Requests';
$activeNav = 'restaurant_payouts';
require __DIR__ . '/_layout_head.php';
?>

<div class="section">
<div class="card">
    <h2>Restaurant Payout Requests</h2>
    <p class="muted">
        Restaurants request payout of what's currently owed to them from
        the app. The amount shown below was <strong>frozen at the moment
        of the request</strong> — it will not change even if new orders
        settle or refunds land afterward; any difference shows up in
        that restaurant's next request. There is no payout gateway — send
        the transfer yourself, then record the reference here to
        Complete. Completing writes the exact same settlement/ledger
        entry as the "Pay Now" button on Settlements.
    </p>
    <?php if (empty($requests)): ?>
        <p class="muted">Nothing pending right now.</p>
    <?php else: ?>
    <div class="table-responsive">
    <table>
        <tr>
            <th>Restaurant</th><th>Amount (frozen)</th><th>Payout details</th><th>Status</th><th>Requested</th><?php if ($canManage): ?><th></th><?php endif; ?>
        </tr>
        <?php foreach ($requests as $p): ?>
        <tr>
            <td><?= admin_escape($p['restaurant_name'] ?: $p['restaurant_mobile']) ?></td>
            <td>₹<?= admin_escape((string) $p['amount']) ?></td>
            <td>
                <?= admin_escape($p['account_holder_name']) ?><br>
                <?php if (!empty($p['upi_id'])): ?>
                    <span class="muted"><?= admin_escape($p['upi_id']) ?></span>
                <?php else: ?>
                    <span class="muted"><?= admin_escape($p['bank_name'] ?? '') ?> · <?= admin_escape($p['account_number'] ?? '') ?> · <?= admin_escape($p['ifsc_code'] ?? '') ?></span>
                <?php endif; ?>
            </td>
            <td><span class="badge <?= $p['status'] === 'completed' ? 'active' : 'inactive' ?>"><?= admin_escape($statusLabels[$p['status']] ?? $p['status']) ?></span></td>
            <td><?= admin_escape($p['requested_at']) ?></td>
            <?php if ($canManage): ?>
            <td class="row-actions">
                <?php if ($p['status'] === 'requested'): ?>
                <form method="post" style="display:inline;">
                    <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                    <input type="hidden" name="form_action" value="approve">
                    <input type="hidden" name="request_id" value="<?= (int) $p['id'] ?>">
                    <button type="submit" class="btn btn-primary">Approve</button>
                </form>
                <form method="post" style="display:inline;" onsubmit="return promptRejectReason(this);">
                    <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                    <input type="hidden" name="form_action" value="reject">
                    <input type="hidden" name="request_id" value="<?= (int) $p['id'] ?>">
                    <input type="hidden" name="reject_reason" class="reject-reason-field">
                    <button type="submit" class="btn btn-outline danger">Reject</button>
                </form>
                <?php elseif ($p['status'] === 'approved'): ?>
                <button type="button" class="btn btn-primary" onclick="document.getElementById('completeModal<?= (int) $p['id'] ?>').style.display='flex';">Complete</button>
                <form method="post" style="display:inline;" onsubmit="return promptRejectReason(this);">
                    <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                    <input type="hidden" name="form_action" value="reject">
                    <input type="hidden" name="request_id" value="<?= (int) $p['id'] ?>">
                    <input type="hidden" name="reject_reason" class="reject-reason-field">
                    <button type="submit" class="btn btn-outline danger">Reject</button>
                </form>
                <div id="completeModal<?= (int) $p['id'] ?>" class="modal-overlay" style="display:none;">
                    <div class="modal-box">
                        <h3>Complete payout — ₹<?= admin_escape((string) $p['amount']) ?></h3>
                        <form method="post" enctype="multipart/form-data">
                            <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                            <input type="hidden" name="form_action" value="complete">
                            <input type="hidden" name="request_id" value="<?= (int) $p['id'] ?>">
                            <label>UTR / transfer reference</label>
                            <input type="text" name="utr_number" placeholder="UTR / reference">
                            <label>Screenshot (optional)</label>
                            <input type="file" name="screenshot" accept="image/*">
                            <label>Remarks (optional)</label>
                            <input type="text" name="remarks" placeholder="Remarks">
                            <div class="row-actions" style="margin-top:12px;">
                                <button type="button" class="btn btn-outline" onclick="document.getElementById('completeModal<?= (int) $p['id'] ?>').style.display='none';">Cancel</button>
                                <button type="submit" class="btn btn-primary" onclick="return confirm('Confirm the transfer actually landed in the restaurant\\'s account before completing — this writes the settlement/ledger entry.');">Confirm Complete</button>
                            </div>
                        </form>
                    </div>
                </div>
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

<style>
.modal-overlay { position: fixed; inset: 0; background: rgba(0,0,0,0.5); align-items: center; justify-content: center; z-index: 999; }
.modal-box { background: #fff; border-radius: 10px; padding: 20px; width: 340px; max-width: 90vw; }
.modal-box label { display: block; margin-top: 10px; font-size: 13px; font-weight: 600; }
.modal-box input[type="text"], .modal-box input[type="file"] { width: 100%; margin-top: 4px; }
</style>

<script>
function promptRejectReason(form) {
    var reason = prompt('Reason for rejecting this payout request:');
    if (!reason) { return false; }
    form.querySelector('.reject-reason-field').value = reason;
    return true;
}
</script>

<?php require __DIR__ . '/_layout_foot.php'; ?>
