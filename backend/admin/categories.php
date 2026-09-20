<?php
/**
 * Anydrop — Admin Web UI: Category Management
 *
 * Implements recall.md item 16 / docs/19_Admin_Panel_Full_Spec_And_Payment_
 * Email_Architecture_2026-08-14.md — Category Management section.
 *
 * Two DELIBERATELY SEPARATE lists on one page (tabs, not a merged table)
 * because they're different concepts that recall.md item 16 specifically
 * warns not to conflate:
 *
 *   Restaurant Types — business TYPE (Cafe/Bakery/Sweet Shop/Pharmacy/
 *   Grocery/Restaurant). One per restaurant (restaurants.
 *   restaurant_category_id, migration 32). Used for restaurant-side
 *   classification/filtering, not a Home-screen chip.
 *
 *   Food Categories — Home-screen food-type chips (Pizza/Burger/Biryani).
 *   Table already existed (migration 05) but was DB-seeded only with no
 *   admin UI — this page is what adds that UI on top of the existing
 *   food_categories/menu_item_categories schema, nothing new added to
 *   that table here.
 *
 * Neither of these is `menu_categories` (migration 22/28) — that's a
 * restaurant's own menu sections (Starters/Mains), restaurant-managed,
 * out of scope for this page.
 *
 * Delete is hard but guarded — a Restaurant Type can't be deleted while
 * any restaurant still has that restaurant_category_id, and a Food
 * Category can't be deleted while any menu item still carries it
 * (menu_item_categories). Deactivate (is_active) is the safe way to
 * retire either one without breaking a live FK reference, same
 * reasoning as areas.php's delete guard.
 *
 * Gated on `categories_view` to see this page, `categories_edit` to
 * create/edit/toggle, `categories_delete` to hard-delete — all three
 * keys already existed in migration 29's permission seed (unused until
 * now), so no new RBAC migration was needed for this page.
 *
 * STATUS: 🟡 IMPLEMENTED 2026-08-21 — TEST PENDING, same as every other
 * admin page built this cycle. Needs migration 32 run on the live DB and
 * a live click-through (add/edit/deactivate/delete-blocked/delete-empty,
 * both tabs) before this moves to ✅ DONE — do not mark it done without
 * that, per the project's own standing rule (see done.md).
 */

require_once __DIR__ . '/_bootstrap.php';
require_once __DIR__ . '/../lib/audit.php';

$admin = admin_require_login();
admin_require_permission($admin, 'categories_view');
$canEdit = admin_has_permission($admin['id'], 'categories_edit');
$canDelete = admin_has_permission($admin['id'], 'categories_delete');
$db = Database::get();

$tab = ($_GET['tab'] ?? '') === 'food' ? 'food' : 'restaurant';
$table = $tab === 'food' ? 'food_categories' : 'restaurant_categories';

function slugify(string $name): string
{
    $s = strtolower(trim($name));
    $s = preg_replace('/[^a-z0-9]+/', '-', $s);
    return trim($s, '-');
}

/**
 * Same "already absolute vs needs the base URL prefixed" check this
 * codebase already uses in a couple of other places (promo-banners.php's
 * server-side deep_link_to_target(), the customer app's Android-side
 * resolveImageUrl() in PromoBannerAdapter.kt) — kept local to this file
 * rather than factored into a shared admin lib function since, same as
 * save_category_icon_upload()'s own kdoc above, no shared upload/URL
 * helper file exists yet for admin pages to pull this from.
 */
function resolve_category_icon_url(?string $iconUrl): ?string
{
    if ($iconUrl === null || $iconUrl === '') {
        return null;
    }
    if (str_starts_with($iconUrl, 'http://') || str_starts_with($iconUrl, 'https://')) {
        return $iconUrl;
    }
    return admin_base_url() . '/' . $iconUrl;
}

const MAX_ICON_BYTES = 2 * 1024 * 1024; // 2 MB — icons are small, no reason to allow expenses.php's 5 MB receipt cap here
const ICON_MIME = [
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'image/webp' => 'webp',
    'image/svg+xml' => 'svg',
];

/**
 * Curated icon set (item #21's "fastest, no external dependency" option
 * — a bundled subset rather than pulling in a full icon-library
 * dependency for one small admin page). Each is a self-contained inline
 * SVG string, keyed by a stable slug used as both the <option> value in
 * the picker and the filename stem when copied into uploads/
 * category_icons/ (see save_picked_category_icon() below) — copying a
 * picked icon into the same uploads dir as an uploaded one means
 * rendering (both admin table and the customer app's icon_url column)
 * never needs to know or care which of the two ways an icon arrived.
 * Simple single-color line-art (currentColor-free, a fixed dark
 * fill) so they read clearly at the ~24px chip size food_categories
 * icons render at everywhere they're shown.
 */
const CURATED_CATEGORY_ICONS = [
    'pizza' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M12 2 2 20h20L12 2zm0 4.2L17.5 18h-11L12 6.2zM10 13a1.2 1.2 0 1 0 0 2.4 1.2 1.2 0 0 0 0-2.4zm4-2.5a1.1 1.1 0 1 0 0 2.2 1.1 1.1 0 0 0 0-2.2zm-2-3.3a1 1 0 1 0 0 2 1 1 0 0 0 0-2z"/></svg>',
    'burger' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M4 9.5C4 6.5 7.6 4 12 4s8 2.5 8 5.5H4zM3 12h18v1.5a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 13.5V12zm1 5h16a1 1 0 0 1 1 1v.5A2.5 2.5 0 0 1 18.5 21h-13A2.5 2.5 0 0 1 3 18.5V18a1 1 0 0 1 1-1z"/></svg>',
    'biryani' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M5 11a7 7 0 0 1 14 0v1H5v-1zm-1 3h16l-1.2 5.2a2 2 0 0 1-1.95 1.55H7.15a2 2 0 0 1-1.95-1.55L4 14zm7-11.8c.6.35.9.95.7 1.6-.15.5-.6.7-1 .9-.3.15-.5.3-.5.55 0 .3.3.45.55.6l-.5.9c-.6-.35-.9-.9-.75-1.55.15-.5.6-.7.95-.9.3-.15.5-.3.5-.55 0-.25-.2-.4-.45-.55l.5-1z"/></svg>',
    'cake' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M11 2h2v2.5h-2V2zm-5 8c0-1.4.9-2.5 2.2-3l.8-2h6l.8 2c1.3.5 2.2 1.6 2.2 3v1H6v-1zm-2 3h16v2H4v-2zm0 4h16v2.5A1.5 1.5 0 0 1 18.5 21h-13A1.5 1.5 0 0 1 4 19.5V17z"/></svg>',
    'drink' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M6 3h12l-1.4 15.2A2 2 0 0 1 14.6 20H9.4a2 2 0 0 1-1.99-1.8L6 3zm1.1 2 .3 3h9.2l.3-3H7.1zM11 11v6h2v-6h-2z"/></svg>',
    'noodles' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M4 11a8 8 0 0 1 16 0v1H4v-1zm-1 3h18l-1 6.2A2 2 0 0 1 18.03 22H5.97a2 2 0 0 1-1.97-1.8L3 14zm5-8.5c1 .6 1 1.7 0 2.3m4-2.3c1 .6 1 1.7 0 2.3m4-2.3c1 .6 1 1.7 0 2.3"/></svg>',
    'salad' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M4 13a8 8 0 0 1 16 0H4zm-1 2h18l-1.3 5.2A2 2 0 0 1 17.75 22H6.25a2 2 0 0 1-1.95-1.8L3 15zm9-13v3M8 3.5 9.5 6M16 3.5 14.5 6"/></svg>',
    'sweets' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M8 8h8v8H8V8zm-3 0 3 4-3 4V8zm14 0v8l-3-4 3-4zM8 5l4 3 4-3-2 3h-4L8 5zm0 14 4-3 4 3-2-3h-4l-2 3z"/></svg>',
    'coffee' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M4 8h13v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5V8zm13 1h2a2.5 2.5 0 0 1 0 5h-2V9zM6 19h10v2H6v-2z"/></svg>',
    'fries' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M6 10V4h2v6h1V5h2v5h2V4h2v6h1V6h2v10.5c0 .8-.5 1.5-1.3 1.7L16 21H8l-.7-2.8c-.8-.2-1.3-.9-1.3-1.7V10z"/></svg>',
    'sandwich' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M3 9 12 3l9 6H3zm0 2h18v2H3v-2zm1 4h16l-.8 4.2A2 2 0 0 1 17.24 21H6.76a2 2 0 0 1-1.96-1.8L4 15z"/></svg>',
    'seafood' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M13 5c4 0 7 3.5 7 7s-3 7-7 7c-2 0-3.7-.9-4.9-2.3L3 19l1.6-4.5L3 10l5.1 2.3C9.3 10.9 11 10 13 10c-1.1 0-2-.9-2-2s.9-2 2-2zm3.5 6.5a1 1 0 1 0 0 2 1 1 0 0 0 0-2z"/></svg>',
    'roll' => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#3a3a3a" d="M5 12c0-3.9 3.1-7 7-7s7 3.1 7 7-3.1 7-7 7-7-3.1-7-7zm2 0a5 5 0 1 0 10 0 5 5 0 0 0-10 0zm3 0a2 2 0 1 1 4 0 2 2 0 0 1-4 0z"/></svg>',
];

/**
 * Validates and saves an admin-uploaded category icon. Same shape as
 * expenses.php's save_expense_receipt() / banners.php's
 * save_banner_image() (size cap, real-content MIME sniff via finfo,
 * never trust the client-sent extension) — this is a third copy of that
 * pattern rather than a shared helper because each caller's allowed-MIME
 * set and byte cap genuinely differ (this one, uniquely, also accepts
 * SVG — food-category icons are commonly flat vector art, unlike a
 * banner photo or a receipt scan) and none of these pages share a
 * common upload-handling include file today; factoring one out is out
 * of scope for this item.
 *
 * SVG is intentionally accepted here despite being a text/markup format
 * finfo can't "sniff" as strictly as a binary image — finfo's
 * image/svg+xml detection is a plain XML-root-tag check, so a
 * malformed but harmless file could slip through as non-SVG and get
 * rejected (fails safe), never the other way around. This never
 * executes as a script (served as a static image asset, not included
 * as PHP), so the only real risk is a document-context XSS if the SVG
 * itself were ever rendered inline rather than via an <img> src — which
 * every render site below (this page's own table, and the customer
 * app's Coil/Glide image load) already does. If admin.js or a future
 * page start inlining these via innerHTML/dangerouslySetInnerHTML
 * instead of an <img> tag, this file's contents would need sanitizing
 * first.
 */
function save_category_icon_upload(array $file, ?string &$error): ?string
{
    if (!isset($file['error']) || $file['error'] === UPLOAD_ERR_NO_FILE) {
        return null;
    }
    if ($file['error'] !== UPLOAD_ERR_OK) {
        $error = 'Icon upload failed.';
        return null;
    }
    if ($file['size'] > MAX_ICON_BYTES) {
        $error = 'Icon file is too large (max 2 MB).';
        return null;
    }
    $finfo = finfo_open(FILEINFO_MIME_TYPE);
    $mime = finfo_file($finfo, $file['tmp_name']);
    finfo_close($finfo);
    if (!isset(ICON_MIME[$mime])) {
        $error = 'Unsupported file type — use JPG, PNG, WEBP, or SVG.';
        return null;
    }
    $ext = ICON_MIME[$mime];

    $uploadDir = __DIR__ . '/../uploads/category_icons';
    if (!is_dir($uploadDir)) {
        mkdir($uploadDir, 0755, true);
    }
    $filename = 'icon_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
    $destPath = $uploadDir . '/' . $filename;

    if (!move_uploaded_file($file['tmp_name'], $destPath)) {
        $error = 'Could not save the uploaded icon.';
        return null;
    }
    return 'uploads/category_icons/' . $filename;
}

/**
 * Writes a picked curated icon (see CURATED_CATEGORY_ICONS above) out to
 * the same uploads/category_icons/ directory an actual upload would use
 * — so the stored icon_url value is a plain relative path either way,
 * and every reader of that column (this page's own <img> tags, the
 * customer app's category chip icon load) needs exactly one code path,
 * not a second "is this a curated-icon slug or a real path" branch.
 * Writes a fresh timestamped file each time rather than a single shared
 * file per curated slug, deliberately — sharing one file across every
 * category that ever picked "pizza" would mean overwriting it (say, if
 * this constant's SVG markup is ever tweaked later) silently changes
 * every such category's already-saved icon, which is exactly the kind
 * of action-at-a-distance this project's own admin pages otherwise
 * avoid (see categories.php's own top-of-file note on why Restaurant
 * Types and Food Categories are kept as separate lists, not merged, for
 * the same "don't conflate two things that only look similar"
 * reasoning applied here to icon storage).
 */
function save_picked_category_icon(string $slug, ?string &$error): ?string
{
    if (!isset(CURATED_CATEGORY_ICONS[$slug])) {
        $error = 'Unknown icon selection.';
        return null;
    }
    $uploadDir = __DIR__ . '/../uploads/category_icons';
    if (!is_dir($uploadDir)) {
        mkdir($uploadDir, 0755, true);
    }
    $filename = 'icon_' . $slug . '_' . time() . '_' . bin2hex(random_bytes(4)) . '.svg';
    $destPath = $uploadDir . '/' . $filename;
    if (file_put_contents($destPath, CURATED_CATEGORY_ICONS[$slug]) === false) {
        $error = 'Could not save the picked icon.';
        return null;
    }
    return 'uploads/category_icons/' . $filename;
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
        $postTab = ($_POST['tab'] ?? '') === 'food' ? 'food' : 'restaurant';
        $postTable = $postTab === 'food' ? 'food_categories' : 'restaurant_categories';
        $label = $postTab === 'food' ? 'Food category' : 'Restaurant type';

        // item #21 — one shared resolution for all three icon input
        // methods the create/update forms now offer: a picked curated
        // icon, an uploaded file, or (still supported, unchanged) a
        // pasted URL. Scoped to only the two form actions that actually
        // carry these fields — toggle_active/delete_category submit no
        // icon input at all, so resolving this unconditionally would
        // mean a stray finfo/file-write for every status toggle, and
        // worse, could block a toggle/delete on an unrelated icon error.
        $iconError = null;
        $resolvedIconUrl = null;
        if ($formAction === 'create_category' || $formAction === 'update_category') {
            // Exactly one of the three inputs should actually be acted on
            // per submit, in this priority order — picked/uploaded are
            // both admin panel FILE-side actions the pasted-URL field has
            // no way to express, so either one always wins over whatever
            // (stale) text happens to still be sitting in the URL field
            // from a previous edit; an uploaded file, in turn, is a more
            // deliberate action than a curated pick, so it wins if a
            // browser somehow submitted both (shouldn't happen — the UI's
            // own JS keeps them mutually exclusive, see the inline
            // <script> at the bottom of this page — but resolving
            // deterministically server-side too costs nothing).
            $uploadedIconPath = save_category_icon_upload($_FILES['icon_file'] ?? [], $iconError);
            $pickedIconSlug = trim($_POST['icon_picked'] ?? '');
            if ($iconError === null && $uploadedIconPath !== null) {
                $resolvedIconUrl = $uploadedIconPath;
            } elseif ($iconError === null && $pickedIconSlug !== '') {
                $resolvedIconUrl = save_picked_category_icon($pickedIconSlug, $iconError);
            } else {
                $pastedUrl = trim($_POST['icon_url'] ?? '');
                $resolvedIconUrl = $pastedUrl !== '' ? $pastedUrl : null;
            }
        }

        if ($iconError !== null) {
            $flash = $iconError;
            $flashType = 'error';
        } elseif ($formAction === 'create_category') {
            if (!$canEdit) {
                $flash = 'You don\'t have permission to add categories.';
                $flashType = 'error';
            } else {
                $name = trim($_POST['name'] ?? '');
                $iconUrl = $resolvedIconUrl;
                $sortOrder = trim($_POST['sort_order'] ?? '') !== '' ? (int) $_POST['sort_order'] : 0;

                if ($name === '') {
                    $flash = 'Name is required.';
                    $flashType = 'error';
                } else {
                    $slug = slugify($name);
                    $dupStmt = $db->prepare("SELECT id FROM {$postTable} WHERE slug = :s LIMIT 1");
                    $dupStmt->execute(['s' => $slug]);
                    if ($dupStmt->fetch()) {
                        $flash = 'A category with that name (or a very similar one) already exists.';
                        $flashType = 'error';
                    } else {
                        $ins = $db->prepare(
                            "INSERT INTO {$postTable} (name, slug, icon_url, sort_order, is_active)
                             VALUES (:n, :s, :i, :so, 1)"
                        );
                        $ins->execute(['n' => $name, 's' => $slug, 'i' => $iconUrl, 'so' => $sortOrder]);
                        write_audit_log('admin', $admin['id'], 'category_created', [
                            'table' => $postTable, 'name' => $name,
                        ]);
                        $flash = "{$label} \"" . admin_escape($name) . '" created.';
                    }
                }
            }
        } elseif ($formAction === 'update_category') {
            if (!$canEdit) {
                $flash = 'You don\'t have permission to edit categories.';
                $flashType = 'error';
            } else {
                $catId = (int) ($_POST['category_id'] ?? 0);
                $name = trim($_POST['name'] ?? '');
                // Edit form: if none of the three icon inputs (upload,
                // pick, or pasted URL) actually produced a new value —
                // $resolvedIconUrl falls through to the pasted-URL field
                // above, which is empty-string-becomes-null on an untouched
                // edit — keep whatever icon this row already had, rather
                // than an admin who only meant to fix a typo in the Name
                // field silently wiping the icon out. A deliberate removal
                // (clearing the pasted-URL field on a row whose icon WAS a
                // pasted URL) still works, since that field being emptied
                // is indistinguishable from "never touched" either way —
                // same tradeoff this form already accepted before this
                // item, just now applied consistently across all three
                // input methods instead of only the URL field. An explicit
                // "Remove icon" checkbox (below) covers the case that
                // ambiguity can't: clearing an icon that came from an
                // upload or a curated pick, neither of which has a text
                // field to simply blank out.
                $removeIcon = ($_POST['remove_icon'] ?? '') === '1';
                $iconUrl = $resolvedIconUrl;
                if ($iconUrl === null && !$removeIcon) {
                    $existingStmt = $db->prepare("SELECT icon_url FROM {$postTable} WHERE id = :id");
                    $existingStmt->execute(['id' => $catId]);
                    $existingRow = $existingStmt->fetch();
                    $iconUrl = $existingRow ? $existingRow['icon_url'] : null;
                }
                $sortOrder = trim($_POST['sort_order'] ?? '') !== '' ? (int) $_POST['sort_order'] : 0;

                if ($name === '') {
                    $flash = 'Name is required.';
                    $flashType = 'error';
                } else {
                    $upd = $db->prepare(
                        "UPDATE {$postTable} SET name = :n, icon_url = :i, sort_order = :so WHERE id = :id"
                    );
                    $upd->execute(['n' => $name, 'i' => $iconUrl, 'so' => $sortOrder, 'id' => $catId]);
                    write_audit_log('admin', $admin['id'], 'category_updated', [
                        'table' => $postTable, 'category_id' => $catId, 'name' => $name,
                    ]);
                    $flash = "{$label} updated.";
                }
            }
        } elseif ($formAction === 'toggle_active') {
            if (!$canEdit) {
                $flash = 'You don\'t have permission to edit categories.';
                $flashType = 'error';
            } else {
                $catId = (int) ($_POST['category_id'] ?? 0);
                $db->prepare("UPDATE {$postTable} SET is_active = NOT is_active WHERE id = :id")
                    ->execute(['id' => $catId]);
                write_audit_log('admin', $admin['id'], 'category_active_toggled', [
                    'table' => $postTable, 'category_id' => $catId,
                ]);
                $flash = "{$label} status updated.";
            }
        } elseif ($formAction === 'delete_category') {
            if (!$canDelete) {
                $flash = 'You don\'t have permission to delete categories.';
                $flashType = 'error';
            } else {
                $catId = (int) ($_POST['category_id'] ?? 0);

                if ($postTab === 'food') {
                    $refStmt = $db->prepare('SELECT COUNT(*) AS c FROM menu_item_categories WHERE food_category_id = :id');
                } else {
                    $refStmt = $db->prepare('SELECT COUNT(*) AS c FROM restaurants WHERE restaurant_category_id = :id');
                }
                $refStmt->execute(['id' => $catId]);
                $refCount = (int) $refStmt->fetch()['c'];

                if ($refCount > 0) {
                    $what = $postTab === 'food' ? 'menu item(s)' : 'restaurant(s)';
                    $flash = "Can't delete — {$refCount} {$what} still use this category. Deactivate it instead, or reassign those first.";
                    $flashType = 'error';
                } else {
                    $db->prepare("DELETE FROM {$postTable} WHERE id = :id")->execute(['id' => $catId]);
                    write_audit_log('admin', $admin['id'], 'category_deleted', [
                        'table' => $postTable, 'category_id' => $catId,
                    ]);
                    $flash = "{$label} deleted.";
                }
            }
        }
    }
}

// ---------- Data for rendering ----------
$allCategories = $db->query("SELECT * FROM {$table} ORDER BY sort_order, name")->fetchAll();

// Usage counts, so the list shows why a delete might be blocked before the admin even tries.
$usageCounts = [];
if ($tab === 'food') {
    foreach ($db->query('SELECT food_category_id, COUNT(*) AS c FROM menu_item_categories GROUP BY food_category_id')->fetchAll() as $row) {
        $usageCounts[$row['food_category_id']] = (int) $row['c'];
    }
} else {
    foreach ($db->query('SELECT restaurant_category_id, COUNT(*) AS c FROM restaurants WHERE restaurant_category_id IS NOT NULL GROUP BY restaurant_category_id')->fetchAll() as $row) {
        $usageCounts[$row['restaurant_category_id']] = (int) $row['c'];
    }
}

$editingId = isset($_GET['edit_category']) ? (int) $_GET['edit_category'] : null;
$editingCategory = null;
if ($editingId) {
    foreach ($allCategories as $c) {
        if ((int) $c['id'] === $editingId) {
            $editingCategory = $c;
            break;
        }
    }
}

$csrf = admin_csrf_token();

$pageTitle = 'Categories';
$activeNav = 'categories';
require __DIR__ . '/_layout_head.php';
?>

<div class="section">
<div class="card">
    <div style="display:flex; gap:8px; margin-bottom:12px;">
        <a class="btn <?= $tab === 'restaurant' ? 'btn-primary' : 'btn-outline' ?>" href="?tab=restaurant">Restaurant Types</a>
        <a class="btn <?= $tab === 'food' ? 'btn-primary' : 'btn-outline' ?>" href="?tab=food">Food Categories</a>
    </div>
    <span class="info-hint">
        <button type="button" class="info-hint-btn" aria-label="More info">!</button>
        <span class="info-hint-body">
            <?php if ($tab === 'restaurant'): ?>
                Business type shown on a restaurant's profile/onboarding (Cafe, Bakery, Sweet Shop...). One per restaurant.
            <?php else: ?>
                Home-screen chips customers tap to browse by food type (Pizza, Burger, Biryani...). Restaurants tag menu items with these — they can't create new ones.
            <?php endif; ?>
        </span>
    </span>

    <?php if (empty($allCategories)): ?>
        <p class="muted">No categories yet — add one below to get started.</p>
    <?php else: ?>
    <div class="table-responsive">
    <table>
        <tr><th>Name</th><th>Icon</th><th>Order</th><th>In use</th><th>Status</th><th></th></tr>
        <?php foreach ($allCategories as $c): ?>
        <tr>
            <td><?= admin_escape($c['name']) ?></td>
            <td>
                <?php if (!empty($c['icon_url'])): ?>
                    <img src="<?= admin_escape(resolve_category_icon_url($c['icon_url'])) ?>" alt="" style="width:24px; height:24px; object-fit:contain;">
                <?php else: ?>
                    <span class="muted">none</span>
                <?php endif; ?>
            </td>
            <td><?= (int) $c['sort_order'] ?></td>
            <td><?= (int) ($usageCounts[$c['id']] ?? 0) ?></td>
            <td><span class="badge <?= $c['is_active'] ? 'active' : 'inactive' ?>"><?= $c['is_active'] ? 'Active' : 'Inactive' ?></span></td>
            <td class="row-actions">
                <?php if ($canEdit): ?>
                    <a class="btn btn-outline" href="?tab=<?= $tab ?>&edit_category=<?= (int) $c['id'] ?>">Edit</a>
                    <form method="post" style="display:inline;">
                        <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                        <input type="hidden" name="form_action" value="toggle_active">
                        <input type="hidden" name="tab" value="<?= $tab ?>">
                        <input type="hidden" name="category_id" value="<?= (int) $c['id'] ?>">
                        <button type="submit" class="btn btn-outline"><?= $c['is_active'] ? 'Deactivate' : 'Reactivate' ?></button>
                    </form>
                <?php endif; ?>
                <?php if ($canDelete): ?>
                    <form method="post" style="display:inline;">
                        <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
                        <input type="hidden" name="form_action" value="delete_category">
                        <input type="hidden" name="tab" value="<?= $tab ?>">
                        <input type="hidden" name="category_id" value="<?= (int) $c['id'] ?>">
                        <button type="submit" class="btn btn-outline danger"
                            data-confirm-title="Delete &quot;<?= admin_escape($c['name']) ?>&quot;?"
                            data-confirm-text="Only works if nothing is using this category."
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

<?php if ($canEdit): ?>
<div class="section">
<div class="card">
    <h2><?= $editingCategory ? 'Edit category' : 'Add category' ?></h2>
    <form method="post" class="form-grid" enctype="multipart/form-data" id="categoryForm">
        <input type="hidden" name="csrf_token" value="<?= admin_escape($csrf) ?>">
        <input type="hidden" name="form_action" value="<?= $editingCategory ? 'update_category' : 'create_category' ?>">
        <input type="hidden" name="tab" value="<?= $tab ?>">
        <?php if ($editingCategory): ?>
            <input type="hidden" name="category_id" value="<?= (int) $editingCategory['id'] ?>">
        <?php endif; ?>
        <div>
            <label class="field-label">Name</label>
            <input type="text" name="name" required value="<?= admin_escape($editingCategory['name'] ?? '') ?>"
                   placeholder="<?= $tab === 'restaurant' ? 'e.g. Bakery' : 'e.g. Biryani' ?>">
        </div>

        <div>
            <label class="field-label">Icon</label>

            <?php $existingIconUrl = resolve_category_icon_url($editingCategory['icon_url'] ?? null); ?>
            <?php if ($existingIconUrl): ?>
                <div id="currentIconPreview" style="display:flex; align-items:center; gap:8px; margin-bottom:10px;">
                    <img src="<?= admin_escape($existingIconUrl) ?>" alt="" style="width:32px; height:32px; object-fit:contain; border:1px solid var(--border, #ddd); border-radius:6px; padding:2px;">
                    <span class="muted" style="font-size:13px;">Current icon</span>
                    <label style="display:flex; align-items:center; gap:4px; font-size:13px; margin-left:8px;">
                        <input type="checkbox" name="remove_icon" value="1" id="removeIconCheckbox"> Remove
                    </label>
                </div>
            <?php endif; ?>

            <!-- item #21 — three ways to set an icon, kept mutually
                 exclusive by the small inline script at the bottom of this
                 page (picking one clears the other two's value so a stray
                 leftover from switching tabs never gets submitted
                 alongside the one actually intended — see PHP's own
                 upload > picked > pasted-URL priority order above, which
                 exists as a defensive second layer, not the primary
                 mechanism). -->
            <div class="icon-input-tabs" style="display:flex; gap:6px; margin-bottom:10px;">
                <button type="button" class="btn btn-outline icon-tab-btn active" data-tab="picker">Choose icon</button>
                <button type="button" class="btn btn-outline icon-tab-btn" data-tab="upload">Upload file</button>
                <button type="button" class="btn btn-outline icon-tab-btn" data-tab="url">Paste URL</button>
            </div>

            <div class="icon-tab-panel" data-panel="picker">
                <input type="hidden" name="icon_picked" id="iconPickedInput" value="">
                <div id="iconPickerGrid" style="display:flex; flex-wrap:wrap; gap:8px;">
                    <?php foreach (CURATED_CATEGORY_ICONS as $iconSlug => $iconSvg): ?>
                        <button type="button" class="icon-pick-option" data-slug="<?= admin_escape($iconSlug) ?>"
                            title="<?= admin_escape(ucfirst($iconSlug)) ?>"
                            style="width:40px; height:40px; padding:6px; border:2px solid var(--border, #ddd); border-radius:8px; background:#fff; cursor:pointer;">
                            <?= $iconSvg /* Trusted, PHP-constant SVG markup — never user input, see CURATED_CATEGORY_ICONS' own kdoc. */ ?>
                        </button>
                    <?php endforeach; ?>
                </div>
            </div>

            <div class="icon-tab-panel" data-panel="upload" style="display:none;">
                <input type="file" name="icon_file" id="iconFileInput" accept="image/jpeg,image/png,image/webp,image/svg+xml">
                <p class="muted" style="font-size:12px; margin-top:4px;">JPG, PNG, WEBP, or SVG — max 2 MB.</p>
            </div>

            <div class="icon-tab-panel" data-panel="url" style="display:none;">
                <input type="text" name="icon_url" id="iconUrlInput" value="<?= admin_escape($editingCategory['icon_url'] ?? '') ?>" placeholder="https://...">
            </div>
        </div>

        <div>
            <label class="field-label">Sort order</label>
            <input type="number" name="sort_order" value="<?= (int) ($editingCategory['sort_order'] ?? 0) ?>">
        </div>
        <button type="submit" class="btn btn-primary"><?= $editingCategory ? 'Save' : 'Add' ?></button>
        <?php if ($editingCategory): ?>
            <a href="?tab=<?= $tab ?>" class="btn btn-outline">Cancel</a>
        <?php endif; ?>
    </form>
</div>
</div>
<?php endif; ?>

<script>
(function () {
    // item #21 — keeps the three icon-input methods mutually exclusive
    // client-side (switching tabs clears the other two fields) and drives
    // the tab-button/panel visibility. Deliberately a small self-contained
    // IIFE local to this page rather than an addition to the shared
    // admin.js, same as banners.php's own crop-preview widget script at
    // the bottom of that file — this logic is specific to this one form
    // and has no reason to load on every other admin page.
    var form = document.getElementById('categoryForm');
    if (!form) return;

    var tabButtons = form.querySelectorAll('.icon-tab-btn');
    var panels = form.querySelectorAll('.icon-tab-panel');
    var pickedInput = document.getElementById('iconPickedInput');
    var fileInput = document.getElementById('iconFileInput');
    var urlInput = document.getElementById('iconUrlInput');
    var removeCheckbox = document.getElementById('removeIconCheckbox');

    function showTab(name) {
        tabButtons.forEach(function (btn) {
            btn.classList.toggle('active', btn.getAttribute('data-tab') === name);
        });
        panels.forEach(function (panel) {
            panel.style.display = panel.getAttribute('data-panel') === name ? '' : 'none';
        });
    }

    tabButtons.forEach(function (btn) {
        btn.addEventListener('click', function () {
            var tab = btn.getAttribute('data-tab');
            // Switching tabs means "I want to use this method instead" —
            // clear whichever of the other two fields might already hold a
            // value (most likely the URL field, since it's pre-filled on
            // edit) so a half-finished switch never accidentally submits
            // two icon sources at once.
            if (tab !== 'picker' && pickedInput) pickedInput.value = '';
            if (tab !== 'upload' && fileInput) fileInput.value = '';
            if (tab !== 'url' && urlInput) urlInput.value = '';
            showTab(tab);
        });
    });

    document.querySelectorAll('.icon-pick-option').forEach(function (btn) {
        btn.addEventListener('click', function () {
            document.querySelectorAll('.icon-pick-option').forEach(function (b) {
                b.style.borderColor = 'var(--border, #ddd)';
            });
            btn.style.borderColor = 'var(--primary, #e8500e)';
            if (pickedInput) pickedInput.value = btn.getAttribute('data-slug');
            if (removeCheckbox) removeCheckbox.checked = false;
        });
    });

    if (fileInput) {
        fileInput.addEventListener('change', function () {
            if (fileInput.value && removeCheckbox) removeCheckbox.checked = false;
        });
    }
    if (urlInput) {
        urlInput.addEventListener('input', function () {
            if (urlInput.value.trim() !== '' && removeCheckbox) removeCheckbox.checked = false;
        });
    }
})();
</script>

<?php require __DIR__ . '/_layout_foot.php'; ?>
