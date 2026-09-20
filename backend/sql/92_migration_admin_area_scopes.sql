-- ============================================================
-- Anydrop — Migration 92: Area-Scoped Admin/Staff RBAC for Finance
--
-- Pending-features item #8 (PENDING_FEATURES_PRIORITY_2026-09-12.md).
-- docs/area_cash_management.md §16-17's ask: an admin can be restricted
-- to seeing/settling only restaurants and riders in specific
-- service_areas — "Osian Admin can access Osian, cannot access
-- Jodhpur" — on top of the existing action-permission grid (migration
-- 29's admin_roles/admin_permissions), which today has no concept of
-- WHICH rows a permission applies to, only WHICH actions.
--
-- Deliberately scoped to the finance surfaces named in item #8's own
-- one-line description ("an area manager can only settle restaurants/
-- riders in their own assigned area") — settlements.php and
-- rider-settlements.php this session — not the full 63-section
-- area_cash_management.md vision (expenses, drill-down reports, cash
-- handover reconciliation, temporary/expiring access, etc. are
-- separate pending items or future work, not re-scoped in here).
--
-- Design: admin_area_scopes is a plain (admin_id, area_id) join table,
-- same "one row per grant" shape as admin_role_permissions. An admin
-- with ZERO rows here is UNRESTRICTED (today's behavior — every
-- existing admin keeps full access, nothing is silently narrowed by
-- running this migration, same "don't reduce anyone's access" rule
-- migration 29 itself followed). An admin with >=1 row is restricted to
-- those service_areas node(s) AND every descendant under them (a scope
-- row on a District covers every City/Village and Area beneath it) —
-- resolution lives in backend/lib/admin_area_scope.php, not here.
--
-- One admin can hold multiple area rows (doc §44 "Multi-Area Access") —
-- no UNIQUE(admin_id) constraint, only UNIQUE(admin_id, area_id) so the
-- same grant can't be double-inserted by an impatient double-click.
--
-- Same idempotent CREATE-IF-NOT-EXISTS / INSERT IGNORE pattern as every
-- other migration in this codebase (this environment's DB user can't
-- read information_schema) — safe to run any number of times, in any
-- partial-prior-state.
-- ============================================================

CREATE TABLE IF NOT EXISTS admin_area_scopes (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    admin_id BIGINT UNSIGNED NOT NULL,
    area_id BIGINT UNSIGNED NOT NULL,      -- service_areas node; scope covers this node + all descendants
    created_by_admin_id BIGINT UNSIGNED NULL,  -- who granted it (Super Admin), NULL only for a pre-existing row with no known grantor
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_admin_area_scope (admin_id, area_id),
    CONSTRAINT fk_admin_area_scopes_admin FOREIGN KEY (admin_id) REFERENCES admins(id) ON DELETE CASCADE,
    CONSTRAINT fk_admin_area_scopes_area FOREIGN KEY (area_id) REFERENCES service_areas(id) ON DELETE CASCADE,
    CONSTRAINT fk_admin_area_scopes_grantor FOREIGN KEY (created_by_admin_id) REFERENCES admins(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- New permission: manage area-scope grants ----------
-- Separate from `roles_manage` (which controls the permission grid
-- itself) — a role could plausibly manage WHO is scoped to WHICH area
-- without also being allowed to redefine what actions a role can take,
-- same "view vs manage vs a narrower specific action" split migration
-- 29 already uses throughout. Super Admin gets it automatically below,
-- same as every other permission a new migration adds.

INSERT IGNORE INTO admin_permissions (`key`, module, action) VALUES
    ('admin_area_scope_manage', 'admin_area_scope', 'manage');

INSERT IGNORE INTO admin_role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM admin_roles r
JOIN admin_permissions p ON p.`key` = 'admin_area_scope_manage'
WHERE r.name = 'Super Admin';

-- Confirm final state — uses SHOW, not information_schema.
SHOW TABLES LIKE 'admin_area_scopes';
SELECT COUNT(*) AS admin_area_scope_manage_grants
FROM admin_role_permissions rp
JOIN admin_permissions p ON p.id = rp.permission_id
WHERE p.`key` = 'admin_area_scope_manage';
