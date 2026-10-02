-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Host: localhost
-- Generation Time: Sep 20, 2026 at 09:10 AM
-- Server version: 5.7.34
-- PHP Version: 8.2.6

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `anydrop`
--

DELIMITER $$
--
-- Procedures
--
CREATE DEFINER=`root`@`localhost` PROCEDURE `anydrop_migration_29_add_email` ()   BEGIN
    DECLARE CONTINUE HANDLER FOR 1060 BEGIN END;
    ALTER TABLE admins ADD COLUMN email VARCHAR(150) NULL AFTER name;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `anydrop_migration_29_add_email_unique` ()   BEGIN
    -- 1061 = ER_DUP_KEYNAME (index already exists on a re-run)
    DECLARE CONTINUE HANDLER FOR 1061 BEGIN END;
    ALTER TABLE admins ADD UNIQUE KEY uq_admins_email (email);
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `anydrop_migration_29_add_is_active` ()   BEGIN
    DECLARE CONTINUE HANDLER FOR 1060 BEGIN END;
    ALTER TABLE admins ADD COLUMN is_active TINYINT(1) NOT NULL DEFAULT 1 AFTER email;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `anydrop_migration_29_add_last_login` ()   BEGIN
    DECLARE CONTINUE HANDLER FOR 1060 BEGIN END;
    ALTER TABLE admins ADD COLUMN last_login_at TIMESTAMP NULL AFTER is_active;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `anydrop_migration_29_add_name` ()   BEGIN
    DECLARE CONTINUE HANDLER FOR 1060 BEGIN END;
    ALTER TABLE admins ADD COLUMN name VARCHAR(100) NULL AFTER role_id;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `anydrop_migration_29_add_role_id` ()   BEGIN
    DECLARE CONTINUE HANDLER FOR 1060 BEGIN END; -- ER_DUP_FIELDNAME
    ALTER TABLE admins ADD COLUMN role_id BIGINT UNSIGNED NULL AFTER role;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `anydrop_migration_47_fk_safe` ()   BEGIN
    DECLARE CONTINUE HANDLER FOR 1005, 1826, 1061
    BEGIN
        -- constraint already exists — nothing to do, keep going
    END;

    ALTER TABLE orders
        ADD CONSTRAINT fk_order_offer FOREIGN KEY (offer_id) REFERENCES promo_offers(id),
        ADD CONSTRAINT fk_order_free_delivery_offer FOREIGN KEY (free_delivery_offer_id) REFERENCES promo_offers(id);
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Table structure for table `admins`
--

CREATE TABLE `admins` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `username` varchar(50) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `role_id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(100) DEFAULT NULL,
  `email` varchar(150) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `last_login_at` timestamp NULL DEFAULT NULL,
  `failed_login_attempts` smallint(5) UNSIGNED NOT NULL DEFAULT '0',
  `locked_until` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `admins`
--

INSERT INTO `admins` (`id`, `username`, `password_hash`, `role_id`, `name`, `email`, `is_active`, `last_login_at`, `failed_login_attempts`, `locked_until`, `created_at`, `updated_at`) VALUES
(1, 'altaf', '$2y$10$zZatfplTaVXwEE7ZFS6voOQYTs/rbhPs9ARtEDvveE7Vgm.lS4H9.', 1, NULL, NULL, 1, '2026-09-12 03:36:30', 0, NULL, '2026-08-18 02:57:44', '2026-09-12 03:36:30'),
(2, 'Test', '$2y$10$nx.220Oa4xJ5dG5T1Hj4TONWG8R6c62IGZrNGkzGqg7hAtpJWCWLO', 2, 'Altaf', 'altafbhaiosian1@gmail.com', 0, '2026-08-21 03:55:55', 0, NULL, '2026-08-21 03:50:43', '2026-08-23 04:03:29');

-- --------------------------------------------------------

--
-- Table structure for table `admin_login_attempts`
--

CREATE TABLE `admin_login_attempts` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `ip_address` varchar(45) NOT NULL,
  `username` varchar(50) NOT NULL,
  `was_successful` tinyint(1) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `admin_login_attempts`
--

INSERT INTO `admin_login_attempts` (`id`, `ip_address`, `username`, `was_successful`, `created_at`) VALUES
(1, '127.0.0.1', 'Test', 0, '2026-08-27 03:29:57'),
(2, '127.0.0.1', 'admin', 0, '2026-08-27 03:30:01'),
(3, '127.0.0.1', 'altaf', 1, '2026-08-27 03:30:04'),
(4, '127.0.0.1', 'altaf', 1, '2026-08-27 05:21:46'),
(5, '127.0.0.1', 'altaf', 1, '2026-08-27 10:24:08'),
(6, '127.0.0.1', 'altaf', 1, '2026-08-30 06:19:01'),
(7, '127.0.0.1', 'altaf', 1, '2026-08-30 12:25:35'),
(8, '127.0.0.1', 'altaf', 1, '2026-08-30 13:32:52'),
(9, '127.0.0.1', 'altaf', 1, '2026-08-31 03:05:57'),
(10, '127.0.0.1', 'altaf', 1, '2026-08-31 09:16:50'),
(11, '127.0.0.1', 'altaf', 1, '2026-09-01 07:59:47'),
(12, '127.0.0.1', 'altaf', 1, '2026-09-01 15:03:18'),
(13, '127.0.0.1', 'admin', 0, '2026-09-04 03:50:25'),
(14, '127.0.0.1', 'altaf', 1, '2026-09-04 03:50:30'),
(15, '127.0.0.1', 'altaf', 1, '2026-09-06 07:31:22'),
(16, '127.0.0.1', 'altaf', 1, '2026-09-06 07:57:27'),
(17, '127.0.0.1', 'altaf', 1, '2026-09-07 15:44:42'),
(18, '127.0.0.1', 'altaf', 1, '2026-09-08 03:27:40'),
(19, '127.0.0.1', 'altaf', 1, '2026-09-11 10:18:43'),
(20, '127.0.0.1', 'altaf', 1, '2026-09-12 03:18:11'),
(21, '127.0.0.1', 'altaf', 1, '2026-09-12 03:36:30');

-- --------------------------------------------------------

--
-- Table structure for table `admin_permissions`
--

CREATE TABLE `admin_permissions` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `key` varchar(60) NOT NULL,
  `module` varchar(40) NOT NULL,
  `action` varchar(20) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `admin_permissions`
--

INSERT INTO `admin_permissions` (`id`, `key`, `module`, `action`) VALUES
(1, 'dashboard_view', 'dashboard', 'view'),
(2, 'restaurants_view', 'restaurants', 'view'),
(3, 'restaurants_edit', 'restaurants', 'edit'),
(4, 'restaurants_delete', 'restaurants', 'delete'),
(5, 'restaurants_approve', 'restaurants', 'approve'),
(6, 'restaurants_export', 'restaurants', 'export'),
(7, 'riders_view', 'riders', 'view'),
(8, 'riders_edit', 'riders', 'edit'),
(9, 'riders_delete', 'riders', 'delete'),
(10, 'riders_approve', 'riders', 'approve'),
(11, 'riders_export', 'riders', 'export'),
(12, 'customers_view', 'customers', 'view'),
(13, 'customers_edit', 'customers', 'edit'),
(14, 'customers_suspend', 'customers', 'suspend'),
(15, 'customers_delete', 'customers', 'delete'),
(16, 'customers_export', 'customers', 'export'),
(17, 'areas_view', 'areas', 'view'),
(18, 'areas_edit', 'areas', 'edit'),
(19, 'areas_delete', 'areas', 'delete'),
(20, 'categories_view', 'categories', 'view'),
(21, 'categories_edit', 'categories', 'edit'),
(22, 'categories_delete', 'categories', 'delete'),
(23, 'coupons_view', 'coupons', 'view'),
(24, 'coupons_edit', 'coupons', 'edit'),
(25, 'coupons_delete', 'coupons', 'delete'),
(26, 'coupons_export', 'coupons', 'export'),
(27, 'banners_view', 'banners', 'view'),
(28, 'banners_edit', 'banners', 'edit'),
(29, 'banners_delete', 'banners', 'delete'),
(30, 'payouts_view', 'payouts', 'view'),
(31, 'payouts_manage', 'payouts', 'manage'),
(32, 'payouts_export', 'payouts', 'export'),
(33, 'orders_view', 'orders', 'view'),
(34, 'orders_manage', 'orders', 'manage'),
(35, 'orders_export', 'orders', 'export'),
(36, 'reports_view', 'reports', 'view'),
(37, 'reports_export', 'reports', 'export'),
(38, 'notifications_send', 'notifications', 'send'),
(39, 'notifications_view', 'notifications', 'view'),
(40, 'settings_manage', 'settings', 'manage'),
(41, 'roles_manage', 'roles', 'manage'),
(42, 'audit_logs_view', 'audit_logs', 'view'),
(43, 'app_version_manage', 'app_version', 'manage'),
(44, 'cms_manage', 'cms', 'manage'),
(45, 'support_view', 'support', 'view'),
(46, 'support_manage', 'support', 'manage'),
(47, 'fraud_view', 'fraud', 'view'),
(48, 'fraud_manage', 'fraud', 'manage'),
(49, 'email_providers_manage', 'email_providers', 'manage'),
(50, 'payment_providers_manage', 'payment_providers', 'manage'),
(51, 'refunds_view', 'refunds', 'view'),
(52, 'refunds_manage', 'refunds', 'manage'),
(53, 'wallets_view', 'wallets', 'view'),
(54, 'wallets_manage', 'wallets', 'manage'),
(55, 'offers_view', 'offers', 'view'),
(56, 'offers_manage', 'offers', 'manage'),
(57, 'reviews_moderate', 'reviews', 'manage'),
(58, 'feedback_view', 'feedback', 'view'),
(60, 'wallet_withdrawals_view', 'wallet_withdrawals', 'view'),
(61, 'wallet_withdrawals_manage', 'wallet_withdrawals', 'manage'),
(62, 'reconciliation_view', 'reconciliation', 'view'),
(63, 'reconciliation_manage', 'reconciliation', 'manage'),
(64, 'rider_payouts_view', 'rider_payouts', 'view'),
(65, 'rider_payouts_manage', 'rider_payouts', 'manage'),
(66, 'rider_documents_view', 'rider_documents', 'view'),
(67, 'rider_documents_manage', 'rider_documents', 'manage');

-- --------------------------------------------------------

--
-- Table structure for table `admin_roles`
--

CREATE TABLE `admin_roles` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(50) NOT NULL,
  `is_system_role` tinyint(1) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `admin_roles`
--

INSERT INTO `admin_roles` (`id`, `name`, `is_system_role`, `created_at`) VALUES
(1, 'Super Admin', 1, '2026-08-21 03:44:06'),
(2, 'Restaurant Manager', 0, '2026-08-21 03:51:11'),
(3, 'Manger', 0, '2026-08-21 09:59:34');

-- --------------------------------------------------------

--
-- Table structure for table `admin_role_permissions`
--

CREATE TABLE `admin_role_permissions` (
  `role_id` bigint(20) UNSIGNED NOT NULL,
  `permission_id` bigint(20) UNSIGNED NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `admin_role_permissions`
--

INSERT INTO `admin_role_permissions` (`role_id`, `permission_id`) VALUES
(1, 1),
(1, 2),
(2, 2),
(3, 2),
(1, 3),
(3, 3),
(1, 4),
(3, 4),
(1, 5),
(2, 5),
(3, 5),
(1, 6),
(3, 6),
(1, 7),
(1, 8),
(1, 9),
(1, 10),
(1, 11),
(1, 12),
(1, 13),
(1, 14),
(1, 15),
(1, 16),
(1, 17),
(1, 18),
(1, 19),
(1, 20),
(1, 21),
(1, 22),
(1, 23),
(1, 24),
(1, 25),
(1, 26),
(1, 27),
(1, 28),
(1, 29),
(1, 30),
(1, 31),
(1, 32),
(1, 33),
(1, 34),
(1, 35),
(1, 36),
(1, 37),
(1, 38),
(1, 39),
(1, 40),
(1, 41),
(1, 42),
(1, 43),
(1, 44),
(1, 45),
(1, 46),
(1, 47),
(1, 48),
(1, 49),
(1, 50),
(1, 51),
(1, 52),
(1, 53),
(1, 54),
(1, 55),
(1, 56),
(1, 57),
(1, 58),
(1, 60),
(1, 61),
(1, 62),
(1, 63),
(1, 64),
(1, 65),
(1, 66),
(1, 67);

-- --------------------------------------------------------

--
-- Table structure for table `app_settings`
--

CREATE TABLE `app_settings` (
  `key` varchar(100) NOT NULL,
  `value` text NOT NULL,
  `description` varchar(255) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `app_settings`
--

INSERT INTO `app_settings` (`key`, `value`, `description`) VALUES
('commission_default_percent', '15', 'Default commission % charged to restaurants'),
('coupon_field_enabled', '1', 'Whether the coupon-code field shows on the customer checkout screen. 1 = shown, 0 = hidden.'),
('cron_secret_key', 'CHANGE_ME_SECRET', 'Shared secret required on /system/cron/* endpoints'),
('debug_otp_enabled', '0', 'DEV/STAGING ONLY — when \"1\", customer-request-otp.php returns debug_otp in its response so login can be tested without real SMTP. Must stay \"0\" on production (bugs.md #2.2).'),
('default_cod_allowed', '1', NULL),
('default_cod_enabled', '0', NULL),
('default_cod_max_orders_per_day', '', NULL),
('default_cod_max_order_amount', '', NULL),
('default_cod_min_prepaid_orders', '5', NULL),
('default_cod_new_customer_blocked', '1', NULL),
('default_delivery_base_fee', '0', NULL),
('default_delivery_radius_km', '5', 'Default radius (km) a restaurant is visible to customers within, used when a restaurant has not set its own delivery_radius_km'),
('default_delivery_rate_per_km', '0', NULL),
('default_min_order_amount', '1', NULL),
('default_upi_allowed', '1', NULL),
('delivery_charge_flat', '0', 'Flat delivery charge added to every order (until distance-based pricing is added)'),
('fcm_access_token', 'ya29.c.c0AZ4bNpZfsA8L9_slW5mSMhK9jAfNMxdgPJcC8-PxWJWVso02EP2rxwC7nRgahHjpPz3pCm6h08y-7JRij2Yc7WdFVWBMJRAbWxjTQ6MBE7qMSuheWK5G9d-t2FYhMmSFEy04jGysrNOo3PWFxKYq0hwuEP9A0ZokCY_L9vRT1BlbJ1qczgFwRkdswGGkCqMdFOtNR8zR9VGvDRqbiUMcYE_cumaPgKVVCp6Sf3OF9LtvWYqoI7VpbsXA6Z11L5wIakiGcnlNiLVc0xwUWM7oKUQBn_mvc3rNB2w-vl9WZ347xfoamS0AlILG-fB_lp_y7AgcPzbBm29Y4ZoA0mN58iKBQ9lOfFF96SqCsmLkK-3FfP3-BDaIqA88G385PeZlqranfB66g78-7VI3eUOkBByuug83nd5ec9mr934SkQIwS9nwIbz-rYuf_m_ms4V5fbpunxsr047kdQxWrMixalIcOmOBrUsUzdb-xf8twpfYRXcclvfXZn0JSz0Bcq1sUlbZOt0a_d5ItnVQ52J_15bu6zYnibjbph_FB8j6Bq-O5VUnXQUUw_31nVgkMequ51dsosv1Sg1-5re1OJ7WQMQmSX7o_34hk7k0jXk4Qjwta8lS7JgFzpjaxh-o8sBmoblBq_mJYaqQRr9jOiUBwsaex6u8fOxkhrjylz4M0BQk1OWB4fyo-pisv32XIe5k6j5vfZ5hSnZwfwZ8MMm6XsIS-s4Y6I2fm9tWtJ973c0xl1ej_YqFu75R36r6qqOiokdqIJrlMsQv-IcqpFQqteVFzVZqg2x6rFX8kkkxMg0wFe97Sh50tJaI9m91kkRiMn50uSe4M5V_k7RcjYl25ZjxmI7jfwi-u_zj3w1ou5FI19j-IRjjV8wtVb5ijdVZmzdnW5JMwf0V-mlSgtdZSbvM-YuRvUqqx4xWS1-FSvUyw7S9UBcn6rVlQ6u8l9ushaOdzIhj8e0jsmay0wkY3FrhwsB5Z9geY5cMzl1lmxUW0thyzcqJmZ9', NULL),
('fcm_access_token_expires_at', '1789187585', NULL),
('fcm_last_checked_at', '2026-09-12 09:27:16', NULL),
('fcm_last_message', 'Last push sent successfully.', NULL),
('fcm_last_status', 'ok', NULL),
('fcm_service_account_json', '{\r\n  \"type\": \"service_account\",\r\n  \"project_id\": \"anydrop-2d917\",\r\n  \"private_key_id\": \"b281540e6ffc56e8ef508c972eaacaf7a641bb91\",\r\n  \"private_key\": \"-----BEGIN PRIVATE KEY-----\\nMIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQDEb56pLhBMT9np\\nxof0YpovSduvaLIWPButiaHKttUnVCj2yOtpVi4QuM/LHNBl1Z5uTbHAFQgjp87q\\nH9uAop/AywurTFB5/DUc4a89Iz9y1jEVXwB0KvbjHBFT3A/iSo99pdWoBqJey5KE\\nAMnZb81r5uqJDaITki0AJK0Ar0N9WTM5lBbhGs8JBUXO2iOcXSdOCAy9/yiO7qyn\\nr47LMXo77uvq+KVY7/VJ87UY55P2ZD0P/9vUU15IvY2OXS2VjWDn9YK0w4W+dOte\\n9ZLlCL+qVTpvrTqF3pCSjAWNv93dT89C+iRxKn0kdFgk1tSQC0HzQcHIYP8xKVDL\\nAD8c49ARAgMBAAECggEADe58qjMCJOdk5ReXfNWhackrM32RY9JPhDdGqkHdTDTD\\n0vzc9VOPYNA6rIUWoqJL4jbQbHcRZLX6DtDDmJPwEJRV94gqDPy+J5Y5/3QIg/R8\\n9q8OMS7645CSCgiJd9sh4h9oz8noqiB1+7aymiE7yHNQHvhAjnLHjkMLogjMGI+i\\n9DlpKUFx2LcWGkeBHHhoXqyEzTWmq0oFTtjwTZ+HTpudlVX4DhiblxK6T8a1P0sO\\n3Q2ni3AJY9bmW9xCRjIXabyolIuA70VCFHbR/H1Gm23ZsyNK/CsNTiizVATYkhTa\\ne1bz4YxAD08pze3UQeEXD6YGN9kt3Q2lE405ccstgQKBgQD76SqPd6zj5aE3t6Ck\\nEcL15JUdC2Ru1U2d1aqavkR5IjWjdCSn5HdoCXsyPAsRLtCQTFY2sgfvACr18fOQ\\nU3ycWyWAO1lELvCVMWudvv4T1MF0lw/lBF2TVNsD3P2WHsH8SbEeGqssI97BH2lh\\nXEN+TFVCwqhYVWVFeVkYbFEbrQKBgQDHn+yJd9OH4T8brLn47vrc3RALzVjcCqpH\\nLACYCkqVsSLNCcykqqFvv3Y7WC2/sfg81z3hcE6xmoMMqe12WS2KLWoZUfmYpodY\\nugwGl1JSWYSCYH22eMyx1A10bqgH6eBoxhgorbuXvvmMm0ImHCIKHEoGaOTW+7zg\\ng1D0g2ASdQKBgDCqkgtXbnI0qZmvAvzPZZ/Fgj0zNzrmQHFuluAARBA22K/0PySk\\nUaEqu78vtF+kcKx/4uP8LuYwXRxYmtpWFqvKPAty68LtYpMgEg9Ol51TK/CPQoXW\\n+xD8grdTWTZISOepgOs08b68S0t5+wzRG0TqEEqueoFeNgte7yR1wJGdAoGAGFvW\\nZCvf/vuoVLst8kdPCzZaZ+ZFyovunUKsS+EtmriDs5tXglxj2Jv3VGR9KKAR13K4\\nVVL790YQabIujLtzCCJkiPRszYi8iUIih4ddfzj3J2WY0XRKHgTvI18BV/3c6UwK\\n1KPmeSzPjK3BU58pNCyhh8iy69zJ/mdnsH57caUCgYEAsn1/JvkVQqSzxUoXLvAr\\nLzC4kXwznwr2Z6xKDsJ7vuycQaI6FSg7hr4q/+yIe3mA62f1oMw7EMCnQnjvlFqE\\nbzoUR6s8j3JiXF0DmyQRFzjxX1Z+FjSZGk5fPbZLc+0ShueOA2HkDm5CtRSrjghd\\nh7w6ccTwLS+AFJokX73rRmY=\\n-----END PRIVATE KEY-----\\n\",\r\n  \"client_email\": \"firebase-adminsdk-fbsvc@anydrop-2d917.iam.gserviceaccount.com\",\r\n  \"client_id\": \"109043396237170141316\",\r\n  \"auth_uri\": \"https://accounts.google.com/o/oauth2/auth\",\r\n  \"token_uri\": \"https://oauth2.googleapis.com/token\",\r\n  \"auth_provider_x509_cert_url\": \"https://www.googleapis.com/oauth2/v1/certs\",\r\n  \"client_x509_cert_url\": \"https://www.googleapis.com/robot/v1/metadata/x509/firebase-adminsdk-fbsvc%40anydrop-2d917.iam.gserviceaccount.com\",\r\n  \"universe_domain\": \"googleapis.com\"\r\n}', NULL),
('google_directions_api_key', '', 'Google Directions API key, used for route-line/live-tracking distance+ETA calculations. Set via admin/directions-settings.php.'),
('gps_ping_interval_idle_sec', '30', 'Rider location ping interval while idle'),
('gps_ping_interval_moving_sec', '7', 'Rider location ping interval while moving'),
('gst_percent', '18', NULL),
('home_promo_enabled', '1', 'Set to 1 to show the promo banner on the Customer app Home screen, 0 to hide it'),
('home_promo_image_url', 'https://images.unsplash.com/photo-1550547660-d9450f859349?w=1200&q=80', 'Promo banner background image'),
('home_promo_subtitle', 'Up to 50% OFF on your first order', 'Promo banner subtitle shown on Home screen'),
('home_promo_title', 'Flash Sale', 'Promo banner title shown on Home screen'),
('latest_app_version_customer', '1', 'Newest available Customer app version code'),
('latest_app_version_name_customer', '0.1-phase2', 'Newest Customer app version display name'),
('latest_app_version_name_restaurant', '0.1', 'Newest Restaurant app version display name'),
('latest_app_version_name_rider', '0.1', 'Newest Rider app version display name'),
('latest_app_version_restaurant', '1', 'Newest available Restaurant app version code'),
('latest_app_version_rider', '1', 'Newest available Rider app version code'),
('legal_content_policy_url', 'https://your-domain.example.com/legal/content-policy.html', 'Content Policy page, opened in an in-app WebView'),
('legal_privacy_url', 'https://your-domain.example.com/legal/privacy.html', 'Privacy Policy page, opened in an in-app WebView'),
('legal_terms_url', 'https://your-domain.example.com/legal/terms.html', 'Terms of Service page, opened in an in-app WebView from the login screen'),
('maintenance_message_customer', 'We\'re currently doing scheduled maintenance. Please check back shortly.', 'Message shown to Customer app users while maintenance_mode_customer is on'),
('maintenance_message_restaurant', 'We\'re currently doing scheduled maintenance. Please check back shortly.', 'Message shown to Restaurant app users while maintenance_mode_restaurant is on'),
('maintenance_message_rider', 'We\'re currently doing scheduled maintenance. Please check back shortly.', 'Message shown to Rider app users while maintenance_mode_rider is on'),
('maintenance_mode', '0', 'Set to 1 to put the API in maintenance mode'),
('maintenance_mode_customer', '0', 'Set to 1 to show the Customer app a maintenance screen'),
('maintenance_mode_restaurant', '0', 'Set to 1 to show the Restaurant app a maintenance screen'),
('maintenance_mode_rider', '0', 'Set to 1 to show the Rider app a maintenance screen'),
('min_app_version_customer', '1', 'Minimum supported customer app version code'),
('min_app_version_restaurant', '1', 'Minimum supported Restaurant app version code'),
('min_app_version_rider', '1', 'Minimum supported Rider app version code'),
('order_cancel_window_minutes', '5', 'Minutes after placing an order a customer can still self-cancel (only in pending/accepted status)'),
('otp_expiry_minutes', '10', 'Minutes before an OTP expires'),
('otp_length', '6', 'Length of delivery OTP'),
('otp_max_attempts', '3', 'Max wrong OTP attempts before flagging for manual override'),
('otp_request_cooldown_seconds', '60', 'Minimum seconds a customer must wait between OTP requests for the same email (bugs.md #2.1).'),
('otp_required_for_cod', '0', 'Whether delivery OTP is required for cash-on-delivery orders'),
('packing_charge_flat', '0', 'Flat packing charge added to every order'),
('platform_fee_flat', '0', 'Flat platform fee added to every order'),
('rate_us_url', 'https://play.google.com/store/apps/details?id=com.qorix.customer', 'Profile screen Rate Us button target (Play Store listing once published)'),
('refund_expected_days', '5', NULL),
('restaurant_due_limit', '2000', 'Due amount above which a restaurant is auto-suspended'),
('rider_assignment_timeout_seconds', '180', 'Seconds an offered delivery stays open before it expires and moves to the next eligible rider. Raised from the original 40s default to 180s (3 min) per app-owner ask, 2026-09-11 — see migration 84.'),
('rider_cod_settlement_limit', '2000', 'Max COD cash (₹) a rider may hold before being flagged/blocked from further COD deliveries until they settle with admin.'),
('rider_dispatch_radius_km', '8', 'Max straight-line distance (km) from the restaurant a rider can be to receive an offer for it.'),
('rider_earning_minimum', '20', 'Minimum ₹ a rider earns for any single delivery, even if the share-of-delivery_charge calculation comes out lower.'),
('rider_earning_share_percent', '80', 'Percent of an order\'s delivery_charge the rider earns per delivery (0-100).'),
('rider_location_freshness_seconds', '300', 'A rider whose last_location_at is older than this is treated as stale and skipped for new offers, even if is_online=1 (deep-plan §4.1 \"recent location freshness\").'),
('rider_payout_min_amount', '100', 'Minimum ₹ a rider can request in a single self-service payout request.'),
('rider_route_deviation_sustain_seconds', '60', 'How long a rider must continuously deviate from the planned route before a route recalculation triggers.'),
('rider_route_deviation_threshold_m', '70', 'Meters a rider must be off the planned route before it counts as a deviation.'),
('rider_route_max_recalc_interval_seconds', '90', 'Minimum seconds between two automatic route recalculations for the same active delivery.'),
('signup_rate_limit_max_attempts', '5', 'Max signup attempts allowed from the same source within the rate-limit window below.'),
('signup_rate_limit_window_minutes', '60', 'Minutes the signup rate-limit window covers.'),
('splash_banner_image_url', 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=1200&q=80', 'Hero food banner shown on the Customer app splash + login screen. Replace with your own hosted image whenever ready — no app update needed.'),
('tax_percent', '0', 'Tax % applied on item_total for every order'),
('update_message_customer', 'A new version of Qorix is available with improvements and fixes.', 'Message shown in the Customer app update popup'),
('update_message_restaurant', 'A new version of Qorix Restaurant is available.', 'Message shown in the Restaurant app update popup'),
('update_message_rider', 'A new version of  anydrop delivery partner is available.', 'Message shown in the Rider app update popup'),
('update_url_customer', '', 'Direct APK / Play Store link for the Customer app (fill in once hosted)'),
('update_url_restaurant', '', 'Direct APK / Play Store link for the Restaurant app'),
('update_url_rider', '', 'Direct APK / Play Store link for the Rider app'),
('wallet_cashback_expiry_days', '0', NULL),
('wallet_withdrawal_min_amount', '100', NULL);

-- --------------------------------------------------------

--
-- Table structure for table `app_versions`
--

CREATE TABLE `app_versions` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `app_type` enum('customer','restaurant','rider') NOT NULL,
  `min_supported_version` int(11) NOT NULL DEFAULT '1',
  `latest_version` int(11) NOT NULL DEFAULT '1',
  `force_update` tinyint(1) NOT NULL DEFAULT '0',
  `changelog` text
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `area_cod_rules`
--

CREATE TABLE `area_cod_rules` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `area_id` bigint(20) UNSIGNED NOT NULL,
  `cod_enabled` tinyint(1) NOT NULL DEFAULT '1',
  `min_prepaid_orders` int(10) UNSIGNED NOT NULL DEFAULT '0',
  `max_cod_order_amount` decimal(10,2) DEFAULT NULL,
  `max_cod_orders_per_day` int(10) UNSIGNED DEFAULT NULL,
  `new_customer_cod_blocked` tinyint(1) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `area_payment_restrictions`
--

CREATE TABLE `area_payment_restrictions` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `area_id` bigint(20) UNSIGNED NOT NULL,
  `upi_allowed` tinyint(1) NOT NULL DEFAULT '1',
  `cod_allowed` tinyint(1) NOT NULL DEFAULT '1',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `area_payment_restrictions`
--

INSERT INTO `area_payment_restrictions` (`id`, `area_id`, `upi_allowed`, `cod_allowed`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 18, 1, 0, 1, '2026-08-23 03:17:50', '2026-08-23 03:17:50'),
(2, 21, 1, 0, 1, '2026-08-27 05:25:44', '2026-08-27 05:25:44'),
(3, 16, 1, 1, 1, '2026-09-11 10:20:39', '2026-09-11 10:20:39');

-- --------------------------------------------------------

--
-- Table structure for table `area_pricing_rules`
--

CREATE TABLE `area_pricing_rules` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `area_id` bigint(20) UNSIGNED NOT NULL,
  `min_order_amount` decimal(8,2) DEFAULT NULL,
  `delivery_rate_per_km` decimal(6,2) DEFAULT NULL,
  `delivery_base_fee` decimal(6,2) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `area_rider_cod_limits`
--

CREATE TABLE `area_rider_cod_limits` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `area_id` bigint(20) UNSIGNED NOT NULL,
  `cod_hold_limit` decimal(10,2) NOT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `audit_logs`
--

CREATE TABLE `audit_logs` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `actor_type` enum('customer','restaurant','rider','admin','system') NOT NULL,
  `actor_id` bigint(20) UNSIGNED DEFAULT NULL,
  `action` varchar(100) NOT NULL,
  `details_json` text,
  `ip_address` varchar(45) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `audit_logs`
--

INSERT INTO `audit_logs` (`id`, `actor_type`, `actor_id`, `action`, `details_json`, `ip_address`, `created_at`) VALUES
(1, 'restaurant', NULL, 'login_failed', '{\"email\":\"demo@qorix.test\"}', '127.0.0.1', '2026-08-02 16:39:14'),
(2, 'restaurant', NULL, 'login_failed', '{\"email\":\"demo@qorix.test\"}', '127.0.0.1', '2026-08-02 16:39:22'),
(3, 'restaurant', 1, 'login_success', '[]', '127.0.0.1', '2026-08-02 16:41:51'),
(4, 'customer', 1, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-02 16:43:26'),
(5, 'customer', 1, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-02 16:48:39'),
(6, 'customer', 2, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-03 02:28:50'),
(7, 'customer', 2, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-03 02:29:34'),
(8, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-03 02:47:02'),
(9, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-03 03:02:17'),
(10, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-03 03:34:22'),
(11, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-03 03:34:45'),
(12, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-03 04:45:02'),
(13, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-04 05:20:03'),
(14, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-04 05:23:13'),
(15, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-04 05:24:29'),
(16, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-04 05:28:55'),
(17, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-04 11:10:03'),
(18, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-05 02:51:09'),
(19, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-05 02:56:14'),
(20, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-05 03:32:24'),
(21, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-06 03:53:57'),
(22, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-06 05:39:53'),
(23, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-06 09:04:08'),
(24, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-06 12:24:56'),
(25, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 03:31:38'),
(26, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 03:37:12'),
(27, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 04:45:02'),
(28, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 05:14:01'),
(29, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 05:33:31'),
(30, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 05:44:07'),
(31, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 10:13:49'),
(32, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 12:15:49'),
(33, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 13:11:10'),
(34, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 17:53:45'),
(35, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-07 18:04:40'),
(36, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-09 04:32:58'),
(37, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-09 14:34:09'),
(38, 'customer', 4, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-09 14:39:03'),
(39, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-12 04:26:33'),
(40, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-12 07:05:48'),
(41, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-15 05:11:45'),
(42, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-15 16:35:40'),
(43, 'restaurant', NULL, 'login_failed', '{\"email\":\"altafkhanosian1@gmail.com\"}', '127.0.0.1', '2026-08-15 17:27:00'),
(44, 'restaurant', NULL, 'login_failed', '{\"email\":\"altafkhanosian1@gmail.com\"}', '127.0.0.1', '2026-08-15 17:27:08'),
(45, 'restaurant', NULL, 'login_failed', '{\"email\":\"altafkhanosian1@gmail.com\"}', '127.0.0.1', '2026-08-15 17:27:12'),
(46, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-15 17:27:45'),
(47, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-16 08:38:33'),
(48, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-16 09:40:58'),
(49, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-16 17:49:40'),
(50, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 03:44:25'),
(51, 'admin', 1, 'admin_created', '{\"new_admin_username\":\"Test\",\"role_id\":1,\"role_name\":\"Super Admin\"}', '127.0.0.1', '2026-08-21 03:50:43'),
(52, 'admin', 1, 'admin_role_created', '{\"role\":\"Restaurant Manager\"}', '127.0.0.1', '2026-08-21 03:51:11'),
(53, 'admin', 1, 'admin_role_permissions_updated', '{\"role_id\":2,\"permissions\":[\"restaurants_approve\"]}', '127.0.0.1', '2026-08-21 03:51:48'),
(54, 'admin', 1, 'admin_role_reassigned', '{\"target_admin_id\":2,\"new_role_id\":2}', '127.0.0.1', '2026-08-21 03:51:56'),
(55, 'admin', 2, 'admin_login', '{\"username\":\"Test\"}', '127.0.0.1', '2026-08-21 03:52:44'),
(56, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 03:53:06'),
(57, 'admin', 2, 'admin_login', '{\"username\":\"Test\"}', '127.0.0.1', '2026-08-21 03:53:45'),
(58, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 03:55:26'),
(59, 'admin', 1, 'admin_role_permissions_updated', '{\"role_id\":2,\"permissions\":[\"restaurants_approve\",\"restaurants_view\"]}', '127.0.0.1', '2026-08-21 03:55:40'),
(60, 'admin', 2, 'admin_login', '{\"username\":\"Test\"}', '127.0.0.1', '2026-08-21 03:55:55'),
(61, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 03:56:10'),
(62, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 04:19:56'),
(63, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-21 09:02:34'),
(64, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 09:33:50'),
(65, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 09:34:23'),
(66, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 09:34:31'),
(67, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 09:34:36'),
(68, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 09:40:34'),
(69, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 09:40:40'),
(70, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 09:42:26'),
(71, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 09:47:47'),
(72, 'admin', 1, 'admin_role_created', '{\"role\":\"Manger\"}', '127.0.0.1', '2026-08-21 09:59:34'),
(73, 'admin', 1, 'admin_role_permissions_updated', '{\"role_id\":3,\"permissions\":[\"restaurants_approve\",\"restaurants_delete\",\"restaurants_edit\",\"restaurants_export\",\"restaurants_view\"]}', '127.0.0.1', '2026-08-21 10:00:17'),
(74, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 10:08:27'),
(75, 'admin', 1, 'service_area_created', '{\"name\":\"Osian\",\"level\":\"state\",\"parent_id\":null}', '127.0.0.1', '2026-08-21 10:11:28'),
(76, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 11:14:36'),
(77, 'admin', 1, 'restaurant_area_assigned', '{\"restaurant_id\":24,\"area_id\":null}', '127.0.0.1', '2026-08-21 11:15:04'),
(78, 'admin', 1, 'service_area_deleted', '{\"area_id\":1}', '127.0.0.1', '2026-08-21 11:35:57'),
(79, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-21 11:40:16'),
(80, 'admin', 1, 'service_area_created', '{\"name\":\"Rajsthan\",\"level\":\"state\",\"parent_id\":null}', '127.0.0.1', '2026-08-21 11:50:53'),
(81, 'admin', 1, 'service_area_created', '{\"name\":\"Jodhpur\",\"level\":\"district\",\"parent_id\":2}', '127.0.0.1', '2026-08-21 11:51:00'),
(82, 'admin', 1, 'service_area_created', '{\"name\":\"Osian\",\"level\":\"city\",\"parent_id\":3}', '127.0.0.1', '2026-08-21 11:51:08'),
(83, 'admin', 1, 'service_area_created', '{\"name\":\"Osian\",\"level\":\"area\",\"parent_id\":4}', '127.0.0.1', '2026-08-21 11:51:23'),
(84, 'admin', 1, 'service_area_deleted', '{\"area_id\":5}', '127.0.0.1', '2026-08-21 11:53:22'),
(85, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-22 03:12:48'),
(86, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-22 03:21:41'),
(87, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-22 05:53:03'),
(88, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Osian\",\"area\":\"Neora\"}', '127.0.0.1', '2026-08-22 05:59:37'),
(89, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Baran Khurd\",\"area\":null}', '127.0.0.1', '2026-08-22 06:00:35'),
(90, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Bhikamkore\",\"area\":null}', '127.0.0.1', '2026-08-22 06:00:48'),
(91, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Teori\",\"area\":\"Tinwari\"}', '127.0.0.1', '2026-08-22 06:02:08'),
(92, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Mathania\",\"area\":null}', '127.0.0.1', '2026-08-22 06:02:38'),
(93, 'admin', 1, 'restaurant_area_assigned', '{\"restaurant_id\":24,\"area_id\":null}', '127.0.0.1', '2026-08-22 06:05:22'),
(94, 'admin', 1, 'restaurant_area_assigned', '{\"restaurant_id\":24,\"area_id\":7}', '127.0.0.1', '2026-08-22 06:05:38'),
(95, 'admin', 1, 'service_area_deleted', '{\"area_id\":4}', '127.0.0.1', '2026-08-22 06:12:56'),
(96, 'admin', 1, 'service_area_deleted', '{\"area_id\":3}', '127.0.0.1', '2026-08-22 06:12:59'),
(97, 'admin', 1, 'service_area_deleted', '{\"area_id\":2}', '127.0.0.1', '2026-08-22 06:13:02'),
(98, 'admin', 1, 'service_area_deleted', '{\"area_id\":12}', '127.0.0.1', '2026-08-22 06:13:05'),
(99, 'admin', 1, 'service_area_deleted', '{\"area_id\":11}', '127.0.0.1', '2026-08-22 06:13:10'),
(100, 'admin', 1, 'service_area_deleted', '{\"area_id\":8}', '127.0.0.1', '2026-08-22 06:13:13'),
(101, 'admin', 1, 'service_area_deleted', '{\"area_id\":13}', '127.0.0.1', '2026-08-22 06:13:33'),
(102, 'admin', 1, 'service_area_deleted', '{\"area_id\":10}', '127.0.0.1', '2026-08-22 06:13:36'),
(103, 'admin', 1, 'restaurant_area_assigned', '{\"restaurant_id\":24,\"area_id\":null}', '127.0.0.1', '2026-08-22 06:13:55'),
(104, 'admin', 1, 'service_area_deleted', '{\"area_id\":7}', '127.0.0.1', '2026-08-22 06:14:02'),
(105, 'admin', 1, 'service_area_deleted', '{\"area_id\":9}', '127.0.0.1', '2026-08-22 06:14:04'),
(106, 'admin', 1, 'service_area_deleted', '{\"area_id\":6}', '127.0.0.1', '2026-08-22 06:14:06'),
(107, 'admin', 1, 'service_area_deleted', '{\"area_id\":5}', '127.0.0.1', '2026-08-22 06:14:08'),
(108, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Osian\",\"area\":\"Neora\"}', '127.0.0.1', '2026-08-22 06:14:48'),
(109, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Osian\",\"area\":\"Bhikamkore\"}', '127.0.0.1', '2026-08-22 06:15:15'),
(110, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Teori\",\"area\":\"Tinwari\"}', '127.0.0.1', '2026-08-22 06:16:24'),
(111, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Teori\",\"area\":\"Indroka\"}', '127.0.0.1', '2026-08-22 06:17:02'),
(112, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Mathania\",\"area\":null}', '127.0.0.1', '2026-08-22 06:17:29'),
(113, 'admin', 1, 'restaurant_area_assigned', '{\"restaurant_id\":24,\"area_id\":16}', '127.0.0.1', '2026-08-22 06:18:31'),
(114, 'admin', 1, 'restaurant_area_assigned', '{\"restaurant_id\":24,\"area_id\":16}', '127.0.0.1', '2026-08-22 06:25:56'),
(115, 'admin', 1, 'banner_created', '{\"banner_id\":1,\"title\":null,\"type\":\"home\"}', '127.0.0.1', '2026-08-22 06:28:43'),
(116, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-22 06:38:01'),
(117, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-22 07:15:53'),
(118, 'admin', 1, 'service_area_created', '{\"state\":\"Rajasthan\",\"district\":\"Jodhpur\",\"city_village\":\"Osian\",\"area\":null}', '127.0.0.1', '2026-08-22 07:16:54'),
(119, 'admin', 1, 'service_area_updated', '{\"area_id\":14,\"name\":\"Rajasthan\"}', '127.0.0.1', '2026-08-22 07:26:30'),
(120, 'admin', 1, 'service_area_updated', '{\"area_id\":16,\"name\":\"Osian\"}', '127.0.0.1', '2026-08-22 07:26:43'),
(121, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-22 07:30:56'),
(122, 'admin', 1, 'restaurant_suspended', '{\"restaurant_id\":22,\"reason\":\"Nothing\"}', '127.0.0.1', '2026-08-22 07:32:03'),
(123, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-22 07:45:36'),
(124, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-22 08:25:11'),
(125, 'admin', 1, 'service_area_updated', '{\"area_id\":19,\"name\":\"Tinwari\"}', '127.0.0.1', '2026-08-22 08:26:01'),
(126, 'admin', 1, 'service_area_deleted', '{\"area_id\":20}', '127.0.0.1', '2026-08-22 08:26:08'),
(127, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-23 03:14:08'),
(128, 'admin', 1, 'cod_platform_defaults_updated', '{\"cod_enabled\":\"1\",\"min_prepaid_orders\":\"5\",\"max_cod_order_amount\":\"\",\"max_cod_orders_per_day\":\"\",\"new_customer_cod_blocked\":\"0\"}', '127.0.0.1', '2026-08-23 03:15:52'),
(129, 'admin', 1, 'pricing_platform_defaults_updated', '{\"default_min_order_amount\":\"0\",\"default_delivery_rate_per_km\":\"15\",\"default_delivery_base_fee\":\"0\"}', '127.0.0.1', '2026-08-23 03:17:18'),
(130, 'admin', 1, 'area_payment_restriction_created', '{\"area_id\":18}', '127.0.0.1', '2026-08-23 03:17:50'),
(131, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-23 03:48:21'),
(132, 'admin', 1, 'restaurant_suspended', '{\"restaurant_id\":24,\"reason\":\"Test\"}', '127.0.0.1', '2026-08-23 03:48:32'),
(133, 'admin', 1, 'restaurant_approved', '{\"restaurant_id\":24,\"from_status\":\"suspended\"}', '127.0.0.1', '2026-08-23 03:52:45'),
(134, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-23 03:52:49'),
(135, 'admin', 1, 'customer_suspended', '{\"customer_id\":3}', '127.0.0.1', '2026-08-23 03:55:48'),
(136, 'admin', 1, 'customer_reactivated', '{\"customer_id\":3}', '127.0.0.1', '2026-08-23 03:56:38'),
(137, 'admin', 1, 'cod_platform_defaults_updated', '{\"cod_enabled\":\"1\",\"min_prepaid_orders\":\"0\",\"max_cod_order_amount\":\"\",\"max_cod_orders_per_day\":\"\",\"new_customer_cod_blocked\":\"0\"}', '127.0.0.1', '2026-08-23 03:58:42'),
(138, 'admin', 1, 'cod_platform_defaults_updated', '{\"cod_enabled\":\"1\",\"min_prepaid_orders\":\"0\",\"max_cod_order_amount\":\"\",\"max_cod_orders_per_day\":\"\",\"new_customer_cod_blocked\":\"1\"}', '127.0.0.1', '2026-08-23 03:58:46'),
(139, 'admin', 1, 'cod_platform_defaults_updated', '{\"cod_enabled\":\"1\",\"min_prepaid_orders\":\"0\",\"max_cod_order_amount\":\"\",\"max_cod_orders_per_day\":\"\",\"new_customer_cod_blocked\":\"0\"}', '127.0.0.1', '2026-08-23 03:59:04'),
(140, 'admin', 1, 'banner_active_toggled', '{\"banner_id\":1}', '127.0.0.1', '2026-08-23 03:59:25'),
(141, 'admin', 1, 'banner_created', '{\"banner_id\":2,\"title\":null,\"type\":\"popup\"}', '127.0.0.1', '2026-08-23 04:00:22'),
(142, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-23 04:00:50'),
(143, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-23 04:01:20'),
(144, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-23 04:01:41'),
(145, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-23 04:02:08'),
(146, 'admin', 1, 'banner_active_toggled', '{\"banner_id\":1}', '127.0.0.1', '2026-08-23 04:02:24'),
(147, 'admin', 1, 'admin_active_toggled', '{\"target_admin_id\":2}', '127.0.0.1', '2026-08-23 04:03:29'),
(148, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-23 11:29:39'),
(149, 'admin', 1, 'payment_provider_updated', '{\"provider_id\":1,\"upi_id_set\":true,\"is_active\":1,\"is_test_mode\":1}', '127.0.0.1', '2026-08-23 11:45:29'),
(150, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-23 14:24:30'),
(151, 'admin', 1, 'payment_provider_updated', '{\"provider_id\":1,\"upi_id_set\":true,\"is_active\":1,\"is_test_mode\":1}', '127.0.0.1', '2026-08-23 14:24:53'),
(152, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-23 14:35:56'),
(153, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-23 15:07:23'),
(154, 'admin', 1, 'payment_provider_updated', '{\"provider_id\":1,\"upi_id_set\":true,\"is_active\":1,\"is_test_mode\":0}', '127.0.0.1', '2026-08-23 15:07:34'),
(155, 'admin', 1, 'area_pricing_rule_created', '{\"area_id\":16}', '127.0.0.1', '2026-08-23 15:13:38'),
(156, 'admin', 1, 'area_pricing_rule_deleted', '{\"rule_id\":1}', '127.0.0.1', '2026-08-23 15:13:51'),
(157, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":56,\"txn_ref\":\"AD0FD9B89C57C4\"}', '127.0.0.1', '2026-08-23 15:17:21'),
(158, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":57,\"txn_ref\":\"AD8540FCD09FF2\"}', '127.0.0.1', '2026-08-23 16:23:36'),
(159, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-24 03:49:04'),
(160, 'admin', 1, 'restaurant_suspended', '{\"restaurant_id\":24,\"reason\":\"Test\"}', '127.0.0.1', '2026-08-24 03:50:26'),
(161, 'admin', 1, 'restaurant_approved', '{\"restaurant_id\":24,\"from_status\":\"suspended\"}', '127.0.0.1', '2026-08-24 03:51:59'),
(162, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-24 03:52:02'),
(163, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-24 03:53:26'),
(164, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:01:37'),
(165, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:02:28'),
(166, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:02:48'),
(167, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:03:01'),
(168, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:03:38'),
(169, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:04:21'),
(170, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-24 04:28:45'),
(171, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:28:55'),
(172, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:29:22'),
(173, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:29:42'),
(174, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 04:30:18'),
(175, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-24 05:09:28'),
(176, 'admin', 1, 'service_area_updated', '{\"area_id\":16,\"name\":\"Osian\"}', '127.0.0.1', '2026-08-24 05:10:37'),
(177, 'admin', 1, 'service_area_updated', '{\"area_id\":15,\"name\":\"Jodhpur\"}', '127.0.0.1', '2026-08-24 05:11:11'),
(178, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":58,\"txn_ref\":\"AD470B2818F093\"}', '127.0.0.1', '2026-08-24 05:29:33'),
(179, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-24 05:30:52'),
(180, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 05:31:08'),
(181, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 05:31:36'),
(182, 'admin', 1, 'banner_updated', '{\"banner_id\":2}', '127.0.0.1', '2026-08-24 05:31:47'),
(183, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-24 11:49:11'),
(184, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":59,\"txn_ref\":\"AD64B4C4ADFF3E\"}', '127.0.0.1', '2026-08-25 15:42:00'),
(185, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":62,\"txn_ref\":\"AD35DCC96C3DAB\"}', '127.0.0.1', '2026-08-26 04:33:51'),
(186, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-26 06:45:24'),
(187, 'admin', 1, 'restaurant_area_assigned', '{\"restaurant_id\":24,\"area_id\":16}', '127.0.0.1', '2026-08-26 07:00:21'),
(188, 'admin', 1, 'restaurant_area_assigned', '{\"restaurant_id\":24,\"area_id\":16}', '127.0.0.1', '2026-08-26 07:02:44'),
(189, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-26 07:17:53'),
(190, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-26 07:21:56'),
(191, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-26 08:17:50'),
(192, 'admin', 2, 'admin_login_blocked_inactive', '{\"username\":\"Test\"}', '127.0.0.1', '2026-08-27 03:29:57'),
(193, 'admin', NULL, 'admin_login_failed_unknown_username', '{\"username\":\"admin\",\"ip\":\"127.0.0.1\"}', '127.0.0.1', '2026-08-27 03:30:01'),
(194, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-27 03:30:04'),
(195, 'admin', 1, 'payment_transaction_rejectd', '{\"txn_id\":1,\"order_id\":49,\"reason\":\"5\",\"amount_confirmed\":null}', '127.0.0.1', '2026-08-27 03:33:33'),
(196, 'admin', 1, 'payment_transaction_rejectd', '{\"txn_id\":3,\"order_id\":52,\"reason\":\"5\",\"amount_confirmed\":null}', '127.0.0.1', '2026-08-27 03:33:36'),
(197, 'admin', 1, 'analytics_exported', '{\"range\":\"7d\",\"from\":\"2026-08-21\",\"to\":\"2026-08-27\"}', '127.0.0.1', '2026-08-27 03:39:03'),
(198, 'admin', 1, 'commission_rule_created', '{\"food_category_id\":10,\"area_id\":16}', '127.0.0.1', '2026-08-27 03:40:54'),
(199, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-27 05:21:46'),
(200, 'admin', 1, 'area_payment_restriction_created', '{\"area_id\":21}', '127.0.0.1', '2026-08-27 05:25:44'),
(201, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-27 10:24:08'),
(202, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-30 06:19:01'),
(203, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":1,\"target_type\":\"all_customers\",\"recipient_count\":4}', '127.0.0.1', '2026-08-30 06:20:04'),
(204, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":2,\"target_type\":\"all_customers\",\"recipient_count\":4}', '127.0.0.1', '2026-08-30 06:26:08'),
(205, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-30 12:25:35'),
(206, 'admin', 1, 'email_provider_updated', '{\"provider_id\":3,\"driver_key\":\"mailersend\",\"is_active\":1,\"priority\":3,\"key_updated\":false}', '127.0.0.1', '2026-08-30 12:30:03'),
(207, 'admin', 1, 'email_provider_updated', '{\"provider_id\":1,\"driver_key\":\"resend\",\"is_active\":1,\"priority\":1,\"key_updated\":false}', '127.0.0.1', '2026-08-30 12:30:09'),
(208, 'admin', 1, 'email_provider_updated', '{\"provider_id\":2,\"driver_key\":\"brevo\",\"is_active\":1,\"priority\":2,\"key_updated\":false}', '127.0.0.1', '2026-08-30 12:30:14'),
(209, 'admin', 1, 'email_provider_updated', '{\"provider_id\":5,\"driver_key\":\"maileroo\",\"is_active\":1,\"priority\":5,\"key_updated\":false}', '127.0.0.1', '2026-08-30 12:30:28'),
(210, 'admin', 1, 'email_provider_updated', '{\"provider_id\":4,\"driver_key\":\"sendix\",\"is_active\":1,\"priority\":4,\"key_updated\":false}', '127.0.0.1', '2026-08-30 12:30:29'),
(211, 'admin', 1, 'email_provider_updated', '{\"provider_id\":4,\"driver_key\":\"sendix\",\"is_active\":1,\"priority\":4,\"key_updated\":false}', '127.0.0.1', '2026-08-30 12:30:35'),
(212, 'admin', 1, 'email_provider_updated', '{\"provider_id\":1,\"driver_key\":\"resend\",\"is_active\":1,\"priority\":1,\"key_updated\":true}', '127.0.0.1', '2026-08-30 12:31:37'),
(213, 'admin', 1, 'email_provider_usage_reset', '{\"provider_id\":1}', '127.0.0.1', '2026-08-30 12:31:55'),
(214, 'admin', 1, 'email_provider_updated', '{\"provider_id\":2,\"driver_key\":\"brevo\",\"is_active\":1,\"priority\":2,\"key_updated\":true}', '127.0.0.1', '2026-08-30 12:33:06'),
(215, 'admin', 1, 'email_provider_tested', '{\"provider_id\":2,\"success\":false,\"error_type\":\"rejected\"}', '127.0.0.1', '2026-08-30 12:33:12'),
(216, 'admin', 1, 'email_provider_tested', '{\"provider_id\":1,\"success\":false,\"error_type\":\"rejected\"}', '127.0.0.1', '2026-08-30 12:33:26'),
(217, 'admin', 1, 'email_provider_updated', '{\"provider_id\":1,\"driver_key\":\"resend\",\"is_active\":1,\"priority\":1,\"key_updated\":false}', '127.0.0.1', '2026-08-30 12:33:37'),
(218, 'admin', 1, 'email_provider_tested', '{\"provider_id\":1,\"success\":true,\"error_type\":null}', '127.0.0.1', '2026-08-30 12:33:44'),
(219, 'admin', 1, 'email_provider_updated', '{\"provider_id\":2,\"driver_key\":\"brevo\",\"is_active\":1,\"priority\":2,\"key_updated\":false}', '127.0.0.1', '2026-08-30 12:33:55'),
(220, 'admin', 1, 'email_provider_updated', '{\"provider_id\":5,\"driver_key\":\"maileroo\",\"is_active\":1,\"priority\":5,\"key_updated\":true}', '127.0.0.1', '2026-08-30 12:34:31'),
(221, 'admin', 1, 'email_provider_updated', '{\"provider_id\":3,\"driver_key\":\"mailersend\",\"is_active\":1,\"priority\":3,\"key_updated\":true}', '127.0.0.1', '2026-08-30 12:37:05'),
(222, 'admin', 1, 'email_provider_updated', '{\"provider_id\":4,\"driver_key\":\"sendix\",\"is_active\":1,\"priority\":4,\"key_updated\":true}', '127.0.0.1', '2026-08-30 12:38:43'),
(223, 'admin', 1, 'email_provider_updated', '{\"provider_id\":1,\"driver_key\":\"resend\",\"is_active\":1,\"priority\":1,\"key_updated\":false}', '127.0.0.1', '2026-08-30 12:38:52'),
(224, 'restaurant', 25, 'signup_submitted', '{\"email\":\"altafbhaiosian1@gmail.com\",\"area_resolved\":true,\"area_id\":16}', '127.0.0.1', '2026-08-30 12:43:33'),
(225, 'admin', 1, 'restaurant_approved', '{\"restaurant_id\":25}', '127.0.0.1', '2026-08-30 12:44:04'),
(226, 'restaurant', 25, 'login_success', '[]', '127.0.0.1', '2026-08-30 12:44:16'),
(227, 'customer', 5, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-30 12:46:07'),
(228, 'restaurant', 25, 'staff_created', '{\"target_staff_id\":1,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Altaf\",\"username\":\"altaf\",\"role\":\"manager\"}', '127.0.0.1', '2026-08-30 13:22:48'),
(229, 'restaurant', 25, 'staff_deactivated', '{\"target_staff_id\":1,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Altaf\",\"username\":\"altaf\"}', '127.0.0.1', '2026-08-30 13:22:54'),
(230, 'restaurant', 25, 'staff_activated', '{\"target_staff_id\":1,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Altaf\",\"username\":\"altaf\"}', '127.0.0.1', '2026-08-30 13:22:55'),
(231, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-30 13:24:33'),
(232, 'restaurant', 24, 'staff_created', '{\"target_staff_id\":2,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Altaf\",\"username\":\"djdjdjfj\",\"role\":\"manager\"}', '127.0.0.1', '2026-08-30 13:29:56'),
(233, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-30 13:32:52'),
(234, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":3,\"target_type\":\"all_customers\",\"recipient_count\":5}', '127.0.0.1', '2026-08-30 13:42:05'),
(235, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":4,\"target_type\":\"all_customers\",\"recipient_count\":5}', '127.0.0.1', '2026-08-30 13:57:13'),
(236, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":5,\"target_type\":\"all_customers\",\"recipient_count\":5}', '127.0.0.1', '2026-08-30 13:57:25'),
(237, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":6,\"target_type\":\"all_customers\",\"recipient_count\":5}', '127.0.0.1', '2026-08-30 13:57:34'),
(238, 'admin', 1, 'reconciliation_scan_run', '{\"checked\":1,\"new\":0,\"reopened\":0,\"total_open\":1}', '127.0.0.1', '2026-08-30 14:09:51'),
(239, 'admin', 1, 'refund_approved', '{\"refund_id\":1,\"order_id\":56,\"method\":\"wallet\"}', '127.0.0.1', '2026-08-30 14:10:25'),
(240, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-31 03:05:57'),
(241, 'admin', 1, 'fcm_service_account_updated', '{\"project_id\":\"anydrop-2d917\",\"client_email\":\"firebase-adminsdk-fbsvc@anydrop-2d917.iam.gserviceaccount.com\"}', '127.0.0.1', '2026-08-31 03:06:48'),
(242, 'admin', 1, 'app_settings_updated', '{\"app\":\"rider\"}', '127.0.0.1', '2026-08-31 03:07:36'),
(243, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":7,\"target_type\":\"all_customers\",\"recipient_count\":5}', '127.0.0.1', '2026-08-31 03:41:11'),
(244, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":8,\"target_type\":\"all_restaurants\",\"recipient_count\":23}', '127.0.0.1', '2026-08-31 03:41:30'),
(245, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-31 04:23:57'),
(246, 'restaurant', NULL, 'login_failed', '{\"email\":\"q\"}', '127.0.0.1', '2026-08-31 05:50:24'),
(247, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-31 05:52:39'),
(248, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":64,\"txn_ref\":\"ADD63DBCD08E55\"}', '127.0.0.1', '2026-08-31 05:55:56'),
(249, 'customer', 5, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-08-31 09:05:47'),
(250, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-31 09:07:04'),
(251, 'restaurant', 24, 'staff_updated', '{\"target_staff_id\":2,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Altaf\",\"username\":\"djdjdjfj\",\"fields_changed\":[\"name\",\"password\"]}', '127.0.0.1', '2026-08-31 09:08:46'),
(252, 'restaurant', NULL, 'login_failed', '{\"email\":\"djdjdjfj\"}', '127.0.0.1', '2026-08-31 09:09:00'),
(253, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-31 09:09:31'),
(254, 'restaurant', 24, 'staff_created', '{\"target_staff_id\":3,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Admin\",\"username\":\"admin\",\"role\":\"manager\"}', '127.0.0.1', '2026-08-31 09:10:30'),
(255, 'restaurant', 24, 'staff_created', '{\"target_staff_id\":4,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Djfjr\",\"username\":\"altat\",\"role\":\"manager\"}', '127.0.0.1', '2026-08-31 09:10:40'),
(256, 'restaurant', 24, 'staff_deleted', '{\"target_staff_id\":4,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Djfjr\",\"username\":\"altat\",\"role\":\"manager\"}', '127.0.0.1', '2026-08-31 09:10:48'),
(257, 'restaurant', 24, 'staff_updated', '{\"target_staff_id\":3,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Admin\",\"username\":\"admin\",\"fields_changed\":[\"name\",\"password\"]}', '127.0.0.1', '2026-08-31 09:11:12'),
(258, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-08-31 09:16:50'),
(259, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":9,\"target_type\":\"all_customers\",\"recipient_count\":5}', '127.0.0.1', '2026-08-31 09:17:08'),
(260, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":10,\"target_type\":\"area_customers\",\"recipient_count\":3}', '127.0.0.1', '2026-08-31 09:17:30'),
(261, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":11,\"target_type\":\"area_customers\",\"recipient_count\":3}', '127.0.0.1', '2026-08-31 09:17:54'),
(262, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":12,\"target_type\":\"area_customers\",\"recipient_count\":3}', '127.0.0.1', '2026-08-31 09:18:13'),
(263, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":13,\"target_type\":\"area_customers\",\"recipient_count\":0}', '127.0.0.1', '2026-08-31 09:18:41'),
(264, 'admin', 1, 'reconciliation_scan_run', '{\"checked\":1,\"new\":0,\"reopened\":0,\"total_open\":1}', '127.0.0.1', '2026-08-31 09:19:08'),
(265, 'admin', 1, 'wallet_credit', '{\"customer_id\":3,\"amount\":1,\"reason\":\"refund\",\"txn_id\":1}', '127.0.0.1', '2026-08-31 09:19:30'),
(266, 'admin', 1, 'refund_completed_to_wallet', '{\"refund_id\":1,\"order_id\":56,\"amount\":1,\"wallet_txn_id\":1}', '127.0.0.1', '2026-08-31 09:19:32'),
(267, 'admin', 1, 'refund_approved', '{\"refund_id\":2,\"order_id\":57,\"method\":\"manual_upi_bank_transfer\"}', '127.0.0.1', '2026-08-31 09:19:50'),
(268, 'admin', 1, 'refund_processing', '{\"refund_id\":2,\"order_id\":57,\"reference\":\"Test\"}', '127.0.0.1', '2026-08-31 09:19:59'),
(269, 'admin', 1, 'refund_completed', '{\"refund_id\":2,\"order_id\":57,\"amount\":1,\"reference\":\"Test\"}', '127.0.0.1', '2026-08-31 09:20:03'),
(270, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-08-31 14:12:25'),
(271, 'restaurant', 24, 'staff_deactivated', '{\"target_staff_id\":3,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Admin\",\"username\":\"admin\"}', '127.0.0.1', '2026-08-31 14:12:36'),
(272, 'restaurant', 24, 'staff_activated', '{\"target_staff_id\":3,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Admin\",\"username\":\"admin\"}', '127.0.0.1', '2026-08-31 14:12:36'),
(273, 'restaurant', 24, 'staff_updated', '{\"target_staff_id\":3,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Admin\",\"username\":\"admin\",\"fields_changed\":[\"name\",\"password\"]}', '127.0.0.1', '2026-08-31 14:12:44'),
(274, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 02:51:40'),
(275, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 02:51:49'),
(276, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 02:51:52'),
(277, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 02:51:53'),
(278, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 02:51:53'),
(279, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 02:52:45'),
(280, 'restaurant', NULL, 'login_failed', '{\"email\":\"qksksk@gmwil.com\"}', '127.0.0.1', '2026-09-01 02:53:00'),
(281, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 02:53:11'),
(282, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 02:54:44'),
(283, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:29:38'),
(284, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:29:42'),
(285, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:30:05'),
(286, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:30:08'),
(287, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:30:11'),
(288, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:31:06'),
(289, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:31:09'),
(290, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:31:12'),
(291, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:37:26'),
(292, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"manager\"}', '127.0.0.1', '2026-09-01 03:55:35'),
(293, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-09-01 03:56:32'),
(294, 'restaurant', 24, 'staff_role_changed', '{\"target_staff_id\":3,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Admin\",\"username\":\"admin\",\"old_role\":\"manager\",\"new_role\":\"kitchen\"}', '127.0.0.1', '2026-09-01 03:56:41'),
(295, 'restaurant', 24, 'staff_updated', '{\"target_staff_id\":3,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Admin\",\"username\":\"admin\",\"fields_changed\":[\"name\"]}', '127.0.0.1', '2026-09-01 03:56:41'),
(296, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"kitchen\"}', '127.0.0.1', '2026-09-01 03:56:56'),
(297, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-09-01 03:57:36'),
(298, 'restaurant', 24, 'staff_role_changed', '{\"target_staff_id\":3,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Admin\",\"username\":\"admin\",\"old_role\":\"kitchen\",\"new_role\":\"cashier\"}', '127.0.0.1', '2026-09-01 03:57:56'),
(299, 'restaurant', 24, 'staff_updated', '{\"target_staff_id\":3,\"acting_role\":\"owner\",\"acting_staff_id\":null,\"name\":\"Admin\",\"username\":\"admin\",\"fields_changed\":[\"name\"]}', '127.0.0.1', '2026-09-01 03:57:56'),
(300, 'restaurant', 24, 'staff_login_success', '{\"staff_id\":3,\"role\":\"cashier\"}', '127.0.0.1', '2026-09-01 03:58:52'),
(301, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-09-01 03:59:12'),
(302, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-01 07:59:47'),
(303, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-01 15:03:18'),
(304, 'rider', 1, 'signup_submitted', '{\"email\":\"altafkhanosian1@gmail.com\",\"area_resolved\":true,\"area_id\":16,\"area_source\":\"dropdown\"}', '127.0.0.1', '2026-09-04 03:50:00'),
(305, 'admin', NULL, 'admin_login_failed_unknown_username', '{\"username\":\"admin\",\"ip\":\"127.0.0.1\"}', '127.0.0.1', '2026-09-04 03:50:25'),
(306, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-04 03:50:30'),
(307, 'admin', 1, 'rider_approved', '{\"rider_id\":1,\"from_status\":\"pending\"}', '127.0.0.1', '2026-09-04 03:50:50'),
(308, 'rider', 1, 'login_success', '[]', '127.0.0.1', '2026-09-04 03:51:44'),
(309, 'rider', 1, 'login_success', '[]', '127.0.0.1', '2026-09-04 06:03:40'),
(310, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-06 07:31:22'),
(311, 'rider', 1, 'login_success', '[]', '127.0.0.1', '2026-09-06 07:32:06'),
(312, 'admin', 1, 'cod_platform_defaults_updated', '{\"cod_enabled\":\"0\",\"min_prepaid_orders\":\"5\",\"max_cod_order_amount\":\"\",\"max_cod_orders_per_day\":\"\",\"new_customer_cod_blocked\":\"1\"}', '127.0.0.1', '2026-09-06 07:39:41'),
(313, 'admin', 1, 'reconciliation_scan_run', '{\"checked\":1,\"new\":0,\"reopened\":0,\"total_open\":1}', '127.0.0.1', '2026-09-06 07:46:42'),
(314, 'restaurant', 24, 'login_success', '[]', '127.0.0.1', '2026-09-06 07:50:35'),
(315, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-09-06 07:51:18'),
(316, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":65,\"txn_ref\":\"AD1E09B4B30970\"}', '127.0.0.1', '2026-09-06 07:54:28'),
(317, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-06 07:57:27'),
(318, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-07 15:44:42'),
(319, 'customer', 3, 'login_success', '{\"method\":\"email_otp\"}', '127.0.0.1', '2026-09-07 15:46:26'),
(320, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-08 03:27:40'),
(321, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":20,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:53'),
(322, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":21,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(323, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":17,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(324, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":18,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(325, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":19,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(326, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":15,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(327, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":16,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(328, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":8,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(329, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":9,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(330, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":10,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(331, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":11,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(332, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":12,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(333, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":13,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(334, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":14,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(335, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":2,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(336, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":3,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(337, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":4,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(338, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":5,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(339, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":6,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(340, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":7,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(341, 'admin', 1, 'restaurant_area_auto_assigned', '{\"restaurant_id\":1,\"area_id\":16}', '127.0.0.1', '2026-09-08 03:35:54'),
(342, 'admin', 1, 'rider_documents_verified', '{\"rider_id\":1,\"reason\":null}', '127.0.0.1', '2026-09-08 03:40:54'),
(343, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":14,\"target_type\":\"area_restaurants\",\"recipient_count\":23}', '127.0.0.1', '2026-09-08 03:41:37'),
(344, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":15,\"target_type\":\"area_restaurants\",\"recipient_count\":23}', '127.0.0.1', '2026-09-08 03:42:18'),
(345, 'rider', 1, 'rider_bank_details_saved', '{\"rider_id\":1,\"has_bank\":false,\"has_upi\":true,\"account_number_last4\":null}', '127.0.0.1', '2026-09-11 03:57:21'),
(346, 'rider', 1, 'payout_bank_details_saved', '{\"rider_id\":1,\"payout_method\":\"upi\"}', '127.0.0.1', '2026-09-11 03:57:21'),
(347, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":67,\"txn_ref\":\"AD2C8133DDD41B\"}', '127.0.0.1', '2026-09-11 04:03:18'),
(348, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-11 10:18:43'),
(349, 'admin', 1, 'area_payment_restriction_created', '{\"area_id\":16}', '127.0.0.1', '2026-09-11 10:20:39'),
(350, 'admin', 1, 'broadcast.sent', '{\"broadcast_id\":16,\"target_type\":\"all_riders\",\"recipient_count\":1}', '127.0.0.1', '2026-09-11 10:21:51'),
(351, 'admin', 1, 'reconciliation_scan_run', '{\"checked\":1,\"new\":0,\"reopened\":0,\"total_open\":1}', '127.0.0.1', '2026-09-11 10:23:11'),
(352, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-12 03:18:12'),
(353, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":68,\"txn_ref\":\"ADDCA05A38C357\"}', '127.0.0.1', '2026-09-12 03:33:17'),
(354, 'restaurant', 24, 'address_change_submitted', '{\"restaurant_id\":24,\"pending_address\":\"PWF7+X59, Ramdevra, Osian, Rajasthan 342303, India\",\"pending_latitude\":26.724689999999999,\"pending_longitude\":72.913038330000006}', '127.0.0.1', '2026-09-12 03:35:38'),
(355, 'admin', 1, 'admin_login', '{\"username\":\"altaf\"}', '127.0.0.1', '2026-09-12 03:36:30'),
(356, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":69,\"txn_ref\":\"ADC9960E1DA4DF\"}', '127.0.0.1', '2026-09-12 03:43:41'),
(357, 'system', NULL, 'order_payment_confirmed', '{\"order_id\":70,\"txn_ref\":\"ADD9257E88E094\"}', '127.0.0.1', '2026-09-12 03:56:51'),
(358, 'system', NULL, 'refund_auto_completed_to_wallet', '{\"refund_id\":3,\"order_id\":70,\"amount\":1,\"wallet_txn_id\":3}', '127.0.0.1', '2026-09-12 03:57:16');

-- --------------------------------------------------------

--
-- Table structure for table `auth_tokens`
--

CREATE TABLE `auth_tokens` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `owner_type` enum('customer','restaurant','rider','admin') NOT NULL,
  `owner_id` bigint(20) UNSIGNED NOT NULL,
  `staff_id` bigint(20) UNSIGNED DEFAULT NULL,
  `token_hash` varchar(255) NOT NULL,
  `expires_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `auth_tokens`
--

INSERT INTO `auth_tokens` (`id`, `owner_type`, `owner_id`, `staff_id`, `token_hash`, `expires_at`, `created_at`) VALUES
(1, 'restaurant', 1, NULL, '42aa54454c0e683bf47e5b0147c42688b486bda2b192477b77a906b739741197', '2026-09-01 16:41:51', '2026-08-02 16:41:51'),
(2, 'customer', 1, NULL, 'a20774f2976f881f24fe4b357205cd099f1480d33d73fb0667305e9d59aa461a', '2026-09-01 16:43:26', '2026-08-02 16:43:26'),
(3, 'customer', 1, NULL, '68eb67f5cb577da1185d1befaae9362f6c09087cb5490788ffdcd9c97d1a1ae1', '2026-09-01 16:48:39', '2026-08-02 16:48:39'),
(4, 'customer', 2, NULL, 'e83df8441cacebd00e029d519c3a47fa283b0b368a254201fd3966f6ba351d30', '2026-09-02 02:28:50', '2026-08-03 02:28:50'),
(5, 'customer', 2, NULL, '6033796f20d0bb614858fd7d2e3d1cb90dce10602b5aa124b4009a5e616c6ae1', '2026-09-02 02:29:34', '2026-08-03 02:29:34'),
(6, 'customer', 3, NULL, '24537b0b8c2faf1a1669fbd9ba2175ee5ece5df4a418637fe0f3ada371217fb1', '2026-09-02 02:47:02', '2026-08-03 02:47:02'),
(7, 'customer', 3, NULL, 'aacd3fdf68eb96a651992b36dcd4cb4653b38e26bd4e0c16d81bfffed8392437', '2026-09-02 03:02:17', '2026-08-03 03:02:17'),
(8, 'customer', 3, NULL, '16ae8acd56c1790df8c7b16b9f78e3c8f5a4b0ac12a5e97a087994e686d031b0', '2026-09-02 03:34:22', '2026-08-03 03:34:22'),
(9, 'customer', 3, NULL, '2c60642a7b092a51efbe4be2946bda3bb1bd75f2855b0777552fc5fad95c51a5', '2026-09-02 03:34:45', '2026-08-03 03:34:45'),
(10, 'customer', 3, NULL, '8d13306f5adbbca20a8e403e50678123965e96572a1b8be58d1b5b506ebf4163', '2026-09-02 04:45:02', '2026-08-03 04:45:02'),
(11, 'customer', 3, NULL, '4867def1d67dc1e1f907f66372013af2073ed6e1f426fc8304fd442d83dc5014', '2026-09-03 05:20:03', '2026-08-04 05:20:03'),
(12, 'customer', 3, NULL, 'a5f7a0c27961b755998c6d4a3e69b5646baf31f30dcede952d802fe8eb907e6d', '2026-09-03 05:23:13', '2026-08-04 05:23:13'),
(13, 'customer', 3, NULL, '9b0fcdcdbe68b85c815a7f21f51faa183c95e9087d6e10c373c03b96ad77aae2', '2026-09-03 05:24:29', '2026-08-04 05:24:29'),
(14, 'customer', 3, NULL, 'd7c7eab3546a08f5feef0be9e729fc42cc4a28395aec885f11340e124b7bbe02', '2026-09-03 05:28:55', '2026-08-04 05:28:55'),
(15, 'customer', 3, NULL, 'ea59932e89efacc8998789800e6d6f41c31bd43668e3afc1177592ad90458ad7', '2026-09-03 11:10:03', '2026-08-04 11:10:03'),
(16, 'customer', 3, NULL, '14283543c58d71de4c57a857e3ff78fa8820a12f221f30d40cabf4ff35d6335e', '2026-09-04 02:51:09', '2026-08-05 02:51:09'),
(17, 'customer', 3, NULL, '96c36dc55f971fc9e70a70f6b8913ab9ef5b2e0a64118dddab54b5265d4dd401', '2026-09-04 02:56:14', '2026-08-05 02:56:14'),
(18, 'customer', 3, NULL, '1eb7240d6f77f3d9aac7d6a167614a28e4f250c4d42589ac22c74bc89e72af4b', '2026-09-04 03:32:24', '2026-08-05 03:32:24'),
(19, 'customer', 3, NULL, '165575599ca8c0a5d9a1d891b2c0337b2dda71f373776f787dd666c93c5eb515', '2026-09-05 03:53:57', '2026-08-06 03:53:57'),
(20, 'customer', 3, NULL, 'cf75261036752f41d82be9306bc94c23e4454f9aa51f12ed098c7609c76bd5e6', '2026-09-05 05:39:53', '2026-08-06 05:39:53'),
(21, 'customer', 3, NULL, '603f1a5de691c271f53e5aa9764ea0a69e9ce2d325dccf7121f2aec9869c518d', '2026-09-05 09:04:07', '2026-08-06 09:04:07'),
(22, 'customer', 3, NULL, 'badfcbc7e38945160b0096726497c8376d8a549296c8295d9a79c0698b0eed67', '2026-09-05 12:24:56', '2026-08-06 12:24:56'),
(23, 'customer', 3, NULL, 'd29b1f6ad14fbec9f8c951adb28adcddda3403822628262fa32e2238f3973d8b', '2026-09-06 03:31:38', '2026-08-07 03:31:38'),
(24, 'customer', 3, NULL, '1170aad0bfc38389eac4ed6a60cdda7a7f890b5b9536c4df9fee72b7fe4e6512', '2026-09-06 03:37:12', '2026-08-07 03:37:12'),
(25, 'customer', 3, NULL, '6e6512ddeef7423bda65a06151dc9b13f162993d0efcdcd0f868052688f32cd0', '2026-09-06 04:45:02', '2026-08-07 04:45:02'),
(26, 'customer', 3, NULL, 'f127ce59d57ed5261584a23469e89ce46f58787fde78b107113d4297d19d2a5a', '2026-09-06 05:14:01', '2026-08-07 05:14:01'),
(27, 'customer', 3, NULL, '3066c9d9578093f5384156e836824f1daa5cde03e8202ba84672aa31ba46ed6d', '2026-09-06 05:33:31', '2026-08-07 05:33:31'),
(28, 'customer', 3, NULL, 'fd99ea575d40337e38c8d323c63a0d861ceb147b5902624e91ec80f3590bf2a5', '2026-09-06 05:44:07', '2026-08-07 05:44:07'),
(29, 'customer', 3, NULL, 'f95eb2c6f8c77c4fa30e825ceab2e888da3c77d1825bd452b9e32192b06a2a4b', '2026-09-06 10:13:49', '2026-08-07 10:13:49'),
(30, 'customer', 3, NULL, 'a2ef3d92c6e0e7ebb5853e0e70ef34a74a043916928279f36b43c4c3754e0887', '2026-09-06 12:15:49', '2026-08-07 12:15:49'),
(31, 'customer', 3, NULL, '6cea233c3c983166ce1d50ba169a753eb4651908a8b132129d25791b9d2ba7ba', '2026-09-06 13:11:10', '2026-08-07 13:11:10'),
(32, 'customer', 3, NULL, '0be47554b2a2066c8b7d30ce81391722547213fbd120da503811611ec453983e', '2026-09-06 17:53:45', '2026-08-07 17:53:45'),
(33, 'customer', 3, NULL, '6cc93968959affbae5f5d94812e6e9825a7e0f102351449388a4ce5bc6c84b91', '2026-09-06 18:04:40', '2026-08-07 18:04:40'),
(34, 'customer', 3, NULL, '81e3fb656f2700c1aea4c889f0d75ac8d43dd4c333c7331c6acfb176f71034f0', '2026-09-08 04:32:58', '2026-08-09 04:32:58'),
(35, 'customer', 3, NULL, 'e268d224355385254ef75867e6eb136357b779c7b295aef7b8a1a938f09d3630', '2026-09-08 14:34:09', '2026-08-09 14:34:09'),
(36, 'customer', 4, NULL, '492b416c1b09efaac5794fb20a64dedb4649366a30f0c9bb8b9b3c3f9eeda324', '2026-09-08 14:39:03', '2026-08-09 14:39:03'),
(37, 'customer', 3, NULL, 'f5e5bacf65c25d38121afe5afeeea493ffb852e538d43c98382ab2bdfd11d85b', '2026-09-11 04:26:33', '2026-08-12 04:26:33'),
(38, 'customer', 3, NULL, 'c23b9a148ea1d1136c5992a03e7a445ee5c01fd5f91a05492716bc470b9bc4cc', '2026-09-11 07:05:48', '2026-08-12 07:05:48'),
(39, 'restaurant', 24, NULL, '3a39ffa47f34bff8d8641cc30b0e26449ced6afb4e6426167070e910e21bf1e7', '2026-09-14 05:11:45', '2026-08-15 05:11:45'),
(40, 'restaurant', 24, NULL, '33463e0f1c33ed69379a0b195c58b837e7349d3f01ffd161dfe893b9a62b0c93', '2026-09-14 16:35:40', '2026-08-15 16:35:40'),
(41, 'restaurant', 24, NULL, '7c018e14c7e83e9481e9f87256e9ea419498a299806ced68cbd53df584961b6b', '2026-09-14 17:27:45', '2026-08-15 17:27:45'),
(42, 'restaurant', 24, NULL, '297021d39be288fbd2be9faaf3b23b2989600b41b6d012ec3ac2c5d7a13db9b0', '2026-09-15 08:38:33', '2026-08-16 08:38:33'),
(43, 'restaurant', 24, NULL, '5bf8332e1499b8e5ad11f61e3aaeee02c82deeb8136fb31d43e16e345f6834a6', '2026-09-15 09:40:58', '2026-08-16 09:40:58'),
(44, 'restaurant', 24, NULL, '806ce1f873b92495b55c52ee1a854cdf99349723aacbae3dc9ab3508e280134c', '2026-09-15 17:49:40', '2026-08-16 17:49:40'),
(45, 'restaurant', 24, NULL, '1e21609e87f63e01ef65ca14d8e9861285eed1a82af4d8eea8c2c1887593f138', '2026-09-20 09:02:34', '2026-08-21 09:02:34'),
(46, 'restaurant', 24, NULL, '887471c42cbba0f468720325d35463d1e288dc4215a65bccd0c28df08fbffa3d', '2026-09-22 03:52:48', '2026-08-23 03:52:48'),
(47, 'restaurant', 24, NULL, '3283ec986afd3cb6dd0d4d5c9f8fa35b67d8835eac2c72bb7bfebd9119851081', '2026-09-23 03:52:02', '2026-08-24 03:52:02'),
(48, 'restaurant', 25, NULL, 'c0f9b8d1b65e6f2cc1d14903bd7f311f743bc7247b436388aa30c060f6f0897a', '2026-09-29 12:44:16', '2026-08-30 12:44:16'),
(49, 'customer', 5, NULL, 'be879d847ea8cfe68089ef6e7c7601da0a30d1aaf835f10bf3591ef6d067e411', '2026-09-29 12:46:07', '2026-08-30 12:46:07'),
(50, 'restaurant', 24, NULL, 'fa1f2afd6879295ddbedad4e6086f991b2ad20910168c8399708ca9ec977c6cf', '2026-09-29 13:24:33', '2026-08-30 13:24:33'),
(51, 'restaurant', 24, NULL, 'b6710c3dfea9af52e1b3af1bd79010112b927d2360428cedb94e80f6c4f2db90', '2026-09-30 04:23:57', '2026-08-31 04:23:57'),
(52, 'restaurant', 24, NULL, 'a7e6a28d78bba561a83e70928085211e28a95bb9b324a85888b2a1f87276ff9a', '2026-09-30 05:52:39', '2026-08-31 05:52:39'),
(53, 'customer', 5, NULL, '3c54137694d6d6f9af53a16d42e879397001548ceb69d9d00b76a00c50b4ebad', '2026-09-30 09:05:47', '2026-08-31 09:05:47'),
(54, 'restaurant', 24, NULL, '78e19d89b59fcbbf1931499a0aa8da7e580ce45aa2a990c27b75e91bbfe9ab16', '2026-09-30 09:07:04', '2026-08-31 09:07:04'),
(55, 'restaurant', 24, 2, '0beefb39d069171d45cf8cfacb786182b2003c3b86a7c0476cbabbbef793f30b', '2026-09-30 09:09:11', '2026-08-31 09:09:11'),
(56, 'restaurant', 24, 2, '93cf4ad93cb3f4a676d227a9aaf125adcb5e7ded9a21d65adfeb0c20dac0ae49', '2026-09-30 09:09:16', '2026-08-31 09:09:16'),
(57, 'restaurant', 24, 2, 'e95d0d1f8bb7d0d95c179b112487a16893abca6f66df07682c53d9c62af18ade', '2026-09-30 09:09:17', '2026-08-31 09:09:17'),
(58, 'restaurant', 24, 2, '0d247d16653c4d69099b2bbc03b2d3c74fa864bf96afad1ee563b5f5701a6f12', '2026-09-30 09:09:18', '2026-08-31 09:09:18'),
(59, 'restaurant', 24, 2, '41cd566c5068fa1f8e62eb68da28db27b4fe0dffba742b0246817aa9c83e0607', '2026-09-30 09:09:18', '2026-08-31 09:09:18'),
(60, 'restaurant', 24, 2, '741106af0611b6c82317b49ae6976bd68f17ced91988e1008b208d5ce46f4539', '2026-09-30 09:09:18', '2026-08-31 09:09:18'),
(61, 'restaurant', 24, NULL, '1cbd49b98dcb74e264449057465f0b71e6da9272f20a3927325ab6b6c86d3338', '2026-09-30 09:09:31', '2026-08-31 09:09:31'),
(62, 'restaurant', 24, 3, '4e22e31b5f10613b36853acd65a6e656a84a9c600c3a7bdbd479c0fec194f377', '2026-09-30 09:11:26', '2026-08-31 09:11:26'),
(63, 'restaurant', 24, NULL, 'f82856ec77b7236683c94c36a1208abdc261d72d70e5e9859bca1b90aaf4df0d', '2026-09-30 14:12:25', '2026-08-31 14:12:25'),
(64, 'restaurant', 24, 3, '7fe22adb10ed04a41485335de5f397e8af75796207640be0f57e26e579894cf4', '2026-09-30 14:12:57', '2026-08-31 14:12:57'),
(65, 'restaurant', 24, 3, '71da2873e7d864ae700d71ed95c17f14b1669d89d8099e9272e791b4ac1f8bb1', '2026-09-30 14:12:59', '2026-08-31 14:12:59'),
(66, 'restaurant', 24, 3, '4cdcee0426a847e1ee427ab3a5bcbcc0c233912a9e429bf0dfd63ba86eb442fa', '2026-09-30 14:13:06', '2026-08-31 14:13:06'),
(67, 'restaurant', 24, 3, 'dcb6dc39f735ada3e4565179eff894777b97d6b5fb9e1ed225484d09ffdf6123', '2026-09-30 14:13:10', '2026-08-31 14:13:10'),
(68, 'restaurant', 24, 3, '35409dd1f44e3e2609513726bd8d13a82b646c499c84d1fcb25fab44ccda39c4', '2026-09-30 14:13:14', '2026-08-31 14:13:14'),
(69, 'restaurant', 24, 3, '3eae848a1a451f4b4c28e73fa12d518a78d95224e3dfdf63480965e6b84f8dc7', '2026-09-30 14:13:21', '2026-08-31 14:13:21'),
(70, 'restaurant', 24, 3, 'a58afc31451317bf08b14a58371cb4b54f0876d655b51138a7bfd426d224af6c', '2026-09-30 14:16:58', '2026-08-31 14:16:58'),
(71, 'restaurant', 24, 3, '29f3c615d84127530555af922320e39c847ed52f15c8f2a799f3b36167db3bf7', '2026-09-30 14:17:00', '2026-08-31 14:17:00'),
(72, 'restaurant', 24, 3, 'fcc42d1f3eb2b3f49bc68ee6e413dc5ff47214e13999fbc2bc086b97b7c43fa5', '2026-09-30 14:17:00', '2026-08-31 14:17:00'),
(73, 'restaurant', 24, 3, 'daa0ebf37e02e02baad8cc19fd5326d7a85ed7accc27c03a9dd62883c85dd629', '2026-09-30 14:17:00', '2026-08-31 14:17:00'),
(74, 'restaurant', 24, 3, '9327f10cc44f9ec9a1010a5d0c862175eab87ad4905e62d2531032b954f4bf00', '2026-09-30 14:17:01', '2026-08-31 14:17:01'),
(75, 'restaurant', 24, 3, '4fdf69c81de9d8640e9ad19d2f93cffc53b977eaa482198ae6f041905830c70d', '2026-09-30 14:17:01', '2026-08-31 14:17:01'),
(76, 'restaurant', 24, 3, 'edd3d692bc404c21d2f4df5fbf8b06e6d27d684413a2291edf09116eac11eaa2', '2026-09-30 14:17:02', '2026-08-31 14:17:02'),
(77, 'restaurant', 24, 3, 'ff98fde1f8a671436c43e5cea2042dc2f374475d5dc75d2ea8662788dd5c7962', '2026-10-01 02:51:40', '2026-09-01 02:51:40'),
(78, 'restaurant', 24, 3, 'e5433b82d1544117d70ea5dbe498f2f194529fdb573a14613eec22d218a7e3eb', '2026-10-01 02:51:49', '2026-09-01 02:51:49'),
(79, 'restaurant', 24, 3, 'a37ef48279f4aed528b31c6153e93566fc7d1ef53b36c200956ee64228ce4ebd', '2026-10-01 02:51:52', '2026-09-01 02:51:52'),
(80, 'restaurant', 24, 3, '8fe41540a6c4f54f31e54b1e96637c93e131718c0cf833a52a8210bda37eeb96', '2026-10-01 02:51:52', '2026-09-01 02:51:52'),
(81, 'restaurant', 24, 3, '2196ebb3c67def677ad4f8d6592c70080645dfb3f03bef14895cba4fcff78104', '2026-10-01 02:51:53', '2026-09-01 02:51:53'),
(82, 'restaurant', 24, 3, '6bb87622795c93914ca861018b1ef652d95a88a46f84598918892a1171e7e291', '2026-10-01 02:52:45', '2026-09-01 02:52:45'),
(83, 'restaurant', 24, 3, '1fc3dcd4fcca007ce4c11d7e64b7b363e926600dcf27579f533a017b270e8dd7', '2026-10-01 02:53:11', '2026-09-01 02:53:11'),
(84, 'restaurant', 24, 3, '3cbe4e4ec8859d52ae75b797186a883a4e396556980853809b9cac5053a68f37', '2026-10-01 02:54:44', '2026-09-01 02:54:44'),
(85, 'restaurant', 24, 3, 'c6ce348d683fff5cbc999aded364bad34abc0a8f9d06621b77dc7ac9307906b0', '2026-10-01 03:29:38', '2026-09-01 03:29:38'),
(86, 'restaurant', 24, 3, 'cb97b8ffe356bbd9732074c6cf70090f6a5d11b596afdcc237e9b2c7a8117cca', '2026-10-01 03:29:42', '2026-09-01 03:29:42'),
(87, 'restaurant', 24, 3, '6f2ba808916faf95425bbd2ff39721a32c48f18180a60d53273ae7ca3cde5e92', '2026-10-01 03:30:05', '2026-09-01 03:30:05'),
(88, 'restaurant', 24, 3, 'fb83aa105e5ab2c96c9a9011d5eec58d45657cb307e2dd135d9af3292e39a5c6', '2026-10-01 03:30:08', '2026-09-01 03:30:08'),
(89, 'restaurant', 24, 3, '08beb45cabf81bd7e2d62400ad1fa236a186a68c7840f425b87fa8b2e1a7abda', '2026-10-01 03:30:11', '2026-09-01 03:30:11'),
(90, 'restaurant', 24, 3, '05681b056e9da2ada5d6890b4bbe127de61a3b8d48b28f2a7ab365fe6f8c42eb', '2026-10-01 03:31:06', '2026-09-01 03:31:06'),
(91, 'restaurant', 24, 3, 'd7ad2a9a45b48532185ab6ed3128ec67371bc0013f2fc3e95006f7f0003aae9d', '2026-10-01 03:31:09', '2026-09-01 03:31:09'),
(92, 'restaurant', 24, 3, '9aa365f8a874eb791987effbbdbac58d4d97ed3988129f0aa5a1ee1c2e3d8885', '2026-10-01 03:31:12', '2026-09-01 03:31:12'),
(93, 'restaurant', 24, 3, '42cfbf2a17bdb54baa9cc77400b180552f484f8996cf99e4854b7253cf4170ad', '2026-10-01 03:37:26', '2026-09-01 03:37:26'),
(94, 'restaurant', 24, 3, '08bbe21ed37774c06be79d7c8f49bea84a002f3f39dd34eaa79751f8ebc88528', '2026-10-01 03:55:35', '2026-09-01 03:55:35'),
(95, 'restaurant', 24, NULL, 'bdf7217dc58fb1774cf23feac09d4e3c9217fc8877c89edd1efe59775522dbf6', '2026-10-01 03:56:32', '2026-09-01 03:56:32'),
(96, 'restaurant', 24, 3, '3de2ff7811833d9df1b89ca3abe97c5072fc35b9aa8ddb4aabadca283d5f7e6e', '2026-10-01 03:56:56', '2026-09-01 03:56:56'),
(97, 'restaurant', 24, NULL, '5576838982a8fc2de0623e886df039ad98f876a25478b5a178ab69586a38a46d', '2026-10-01 03:57:36', '2026-09-01 03:57:36'),
(98, 'restaurant', 24, 3, '49c0997d0891882934f293834d582c5380c4cee8a1635a3d68bdc4b133c6bf6b', '2026-10-01 03:58:52', '2026-09-01 03:58:52'),
(99, 'restaurant', 24, NULL, '35f32fc0fd428d397218c68b87eaecd865b078e7fefd786ba7bc4ecf5d8cc15c', '2026-10-01 03:59:12', '2026-09-01 03:59:12'),
(100, 'rider', 1, NULL, 'a45dbf635e28adc0f1508ca6e9659da0952643244b7659164a003d4ffd4f0c2f', '2026-10-04 03:50:00', '2026-09-04 03:50:00'),
(101, 'rider', 1, NULL, '8f141a7d20d414c240136d085237fb64937ae3fd344db27a99734e88ba3fb658', '2026-10-04 03:51:44', '2026-09-04 03:51:44'),
(102, 'rider', 1, NULL, 'c38db3f3452c751c8a5c3173ff2790f468f511ca6665abfe9fb9d40c363bdf74', '2026-10-04 06:03:40', '2026-09-04 06:03:40'),
(103, 'rider', 1, NULL, '93c3e64d942d1771e2a1f4573971ff03c33da7f44c6217a15803f458e778210f', '2026-10-06 07:32:06', '2026-09-06 07:32:06'),
(104, 'restaurant', 24, NULL, 'a0f581b3aae359b1e9ab01e4f4028e537d827e4793d7c5936e489408bfb910b8', '2026-10-06 07:50:35', '2026-09-06 07:50:35'),
(105, 'customer', 3, NULL, '842e2111e6a27daf2e915e0a576f37e4a264dddfb627f76a631c5baf55e352e9', '2026-10-06 07:51:18', '2026-09-06 07:51:18'),
(106, 'customer', 3, NULL, '126ea7113165f05362cb63ecb5b25be3c60765876fd67d13ef241649a901c391', '2026-10-07 15:46:26', '2026-09-07 15:46:26');

-- --------------------------------------------------------

--
-- Table structure for table `banners`
--

CREATE TABLE `banners` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `title` varchar(150) DEFAULT NULL,
  `image_url` varchar(255) NOT NULL,
  `banner_type` enum('home','offer','festival','popup') NOT NULL DEFAULT 'home',
  `deep_link` varchar(255) DEFAULT NULL,
  `area_id` bigint(20) UNSIGNED DEFAULT NULL,
  `priority` int(11) NOT NULL DEFAULT '0',
  `start_date` date DEFAULT NULL,
  `end_date` date DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `banners`
--

INSERT INTO `banners` (`id`, `title`, `image_url`, `banner_type`, `deep_link`, `area_id`, `priority`, `start_date`, `end_date`, `is_active`, `created_at`, `updated_at`) VALUES
(1, NULL, 'uploads/admin_banners/banner_1787380122_a76ad80c.jpg', 'home', NULL, NULL, 0, '2026-08-22', '2026-08-23', 1, '2026-08-22 06:28:43', '2026-08-23 04:02:24'),
(2, 'Test', 'uploads/admin_banners/banner_1787457622_7a4be82f.jpg', 'popup', NULL, 16, 0, '2026-08-24', '2026-08-28', 1, '2026-08-23 04:00:22', '2026-08-24 05:31:47');

-- --------------------------------------------------------

--
-- Table structure for table `commission_rules`
--

CREATE TABLE `commission_rules` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `food_category_id` bigint(20) UNSIGNED DEFAULT NULL,
  `area_id` bigint(20) UNSIGNED DEFAULT NULL,
  `commission_percent` decimal(5,2) NOT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `commission_rules`
--

INSERT INTO `commission_rules` (`id`, `food_category_id`, `area_id`, `commission_percent`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 10, 16, 2.00, 1, '2026-08-27 03:40:54', '2026-08-27 03:40:54');

-- --------------------------------------------------------

--
-- Table structure for table `coupons`
--

CREATE TABLE `coupons` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `code` varchar(50) NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED DEFAULT NULL,
  `discount_type` enum('flat','percent') NOT NULL,
  `discount_value` decimal(8,2) NOT NULL,
  `min_order_amount` decimal(8,2) NOT NULL DEFAULT '0.00',
  `max_discount_amount` decimal(8,2) DEFAULT NULL,
  `valid_from` datetime DEFAULT NULL,
  `valid_until` datetime DEFAULT NULL,
  `usage_limit_total` int(11) DEFAULT NULL,
  `usage_limit_per_user` int(11) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `is_public` tinyint(1) NOT NULL DEFAULT '1',
  `is_archived` tinyint(1) NOT NULL DEFAULT '0',
  `archived_at` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `coupons`
--

INSERT INTO `coupons` (`id`, `code`, `restaurant_id`, `discount_type`, `discount_value`, `min_order_amount`, `max_discount_amount`, `valid_from`, `valid_until`, `usage_limit_total`, `usage_limit_per_user`, `is_active`, `is_public`, `is_archived`, `archived_at`) VALUES
(3, 'TEST50', NULL, 'flat', 50.00, 0.00, NULL, NULL, NULL, NULL, NULL, 1, 1, 0, NULL),
(4, 'SAVE20', NULL, 'percent', 20.00, 200.00, 100.00, NULL, NULL, NULL, NULL, 1, 1, 0, NULL),
(5, 'ONEUSE', NULL, 'flat', 30.00, 0.00, NULL, NULL, NULL, 5, 1, 1, 1, 0, NULL),
(6, 'OLDCODE', NULL, 'flat', 20.00, 0.00, NULL, NULL, '2026-01-01 00:00:00', NULL, NULL, 1, 1, 0, NULL),
(7, '1234', 24, 'percent', 10.00, 200.00, 30.00, '2026-08-18 16:53:30', NULL, 1, 1, 1, 0, 0, NULL),
(8, 'TEST', 24, 'percent', 50.00, 199.00, 200.00, '2026-08-19 17:21:25', NULL, 1, 1, 1, 1, 0, NULL);

-- --------------------------------------------------------

--
-- Table structure for table `coupon_usages`
--

CREATE TABLE `coupon_usages` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `coupon_id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED NOT NULL,
  `used_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `coupon_usages`
--

INSERT INTO `coupon_usages` (`id`, `coupon_id`, `customer_id`, `order_id`, `used_at`) VALUES
(1, 5, 3, 4, '2026-08-07 10:48:04'),
(2, 3, 3, 9, '2026-08-07 18:05:03'),
(3, 3, 4, 11, '2026-08-10 03:11:03'),
(4, 3, 4, 12, '2026-08-10 06:25:01'),
(5, 3, 4, 13, '2026-08-10 06:27:11'),
(6, 3, 4, 14, '2026-08-10 06:41:08'),
(7, 4, 3, 21, '2026-08-18 03:11:40'),
(8, 7, 3, 33, '2026-08-18 11:25:43');

-- --------------------------------------------------------

--
-- Table structure for table `customers`
--

CREATE TABLE `customers` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(100) DEFAULT NULL,
  `email` varchar(150) NOT NULL,
  `mobile` varchar(15) DEFAULT NULL,
  `login_type` enum('google','email') NOT NULL DEFAULT 'email',
  `fcm_token` varchar(255) DEFAULT NULL,
  `google_id` varchar(255) DEFAULT NULL,
  `profile_photo` varchar(255) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `suspension_reason` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted_at` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `customers`
--

INSERT INTO `customers` (`id`, `name`, `email`, `mobile`, `login_type`, `fcm_token`, `google_id`, `profile_photo`, `is_active`, `suspension_reason`, `created_at`, `updated_at`, `deleted_at`) VALUES
(1, NULL, 'you@example.com', NULL, 'email', NULL, NULL, NULL, 1, NULL, '2026-08-02 16:43:26', '2026-08-02 16:43:26', NULL),
(2, NULL, 'tumhara@email.com', NULL, 'email', NULL, NULL, NULL, 1, NULL, '2026-08-03 02:28:50', '2026-08-03 02:28:50', NULL),
(3, 'altaf', 'prosmmpanel12@gmail.com', '7240702342', 'email', 'e_11nOXcT_eOJXrZwCUNFC:APA91bF0T5VGnjQA-B926cclYLk3GjajO10tZECH360z1nNuZIVvT7600tEpwAfLrZ-QfRD6JWPvpJ4KJlMZZKzmRp37L7ItOPkyoi7pB5H42hDfN5Zp_pw', NULL, NULL, 1, NULL, '2026-08-03 02:47:02', '2026-09-06 07:51:27', NULL),
(4, NULL, 'prosmmpanel2@gmail.com', NULL, 'email', NULL, NULL, NULL, 1, NULL, '2026-08-09 14:39:03', '2026-08-09 14:39:03', NULL),
(5, 'altaf', 'altafkhanosian1@gmail.com', '7240702343', 'email', 'eEPJVJBzGdhanN2fo1uAZa:APA91bFDhF_pjtNdNQuwIQuj8-L_oIgWrH5cXBg9k79ZGerK722KRju3lDVN6MzVr8jzX0EfYXQ8bwkCiOYhOgS-ZjDMmAb1cdQlTINpr1Aufmt7NIJgrKs', NULL, NULL, 1, NULL, '2026-08-30 12:46:07', '2026-08-31 09:05:47', NULL);

-- --------------------------------------------------------

--
-- Table structure for table `customer_addresses`
--

CREATE TABLE `customer_addresses` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `label` varchar(50) DEFAULT NULL,
  `address_type` enum('home','work','other') NOT NULL DEFAULT 'home',
  `full_address` text NOT NULL,
  `house_flat_no` varchar(100) DEFAULT NULL,
  `floor` varchar(50) DEFAULT NULL,
  `landmark` varchar(150) DEFAULT NULL,
  `receiver_name` varchar(100) DEFAULT NULL,
  `receiver_phone` varchar(15) DEFAULT NULL,
  `photo_url` varchar(255) DEFAULT NULL,
  `latitude` decimal(10,8) DEFAULT NULL,
  `longitude` decimal(11,8) DEFAULT NULL,
  `area_id` bigint(20) UNSIGNED DEFAULT NULL,
  `is_default` tinyint(1) NOT NULL DEFAULT '0'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `customer_addresses`
--

INSERT INTO `customer_addresses` (`id`, `customer_id`, `label`, `address_type`, `full_address`, `house_flat_no`, `floor`, `landmark`, `receiver_name`, `receiver_phone`, `photo_url`, `latitude`, `longitude`, `area_id`, `is_default`) VALUES
(4, 4, 'Home', 'home', 'Test, Test, PWG7+48V, Ramdevra, Osian, Rajasthan 342303, India', 'Test', 'Test', NULL, 'Test', '7240702343', NULL, 26.72553667, 72.91310333, 16, 1),
(7, 5, 'Home', 'home', 'PWJ9+W6V, Osian, Rajasthan 342303, India', '0', '0', '0', 'Altat', '7240702343', NULL, 26.73246500, 72.91811000, 16, 1),
(8, 3, 'Home', 'home', 'Test, PWJ9+X49, Jodhpur, Osian, Rajasthan 342303, India', 'Test', NULL, NULL, 'Altaf', '7240702343', NULL, 26.73216176, 72.91792341, 16, 1);

-- --------------------------------------------------------

--
-- Table structure for table `customer_bank_details`
--

CREATE TABLE `customer_bank_details` (
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `account_holder_name` varchar(100) NOT NULL,
  `bank_name` varchar(100) DEFAULT NULL,
  `account_number` varchar(30) DEFAULT NULL,
  `ifsc_code` varchar(15) DEFAULT NULL,
  `upi_id` varchar(100) DEFAULT NULL,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `customer_cart_items`
--

CREATE TABLE `customer_cart_items` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `menu_item_id` bigint(20) UNSIGNED NOT NULL,
  `quantity` int(10) UNSIGNED NOT NULL,
  `addon_ids` text,
  `special_instructions` text,
  `coupon_code` varchar(50) DEFAULT NULL,
  `scheduled_for` datetime DEFAULT NULL,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `customer_cart_items`
--

INSERT INTO `customer_cart_items` (`id`, `customer_id`, `restaurant_id`, `menu_item_id`, `quantity`, `addon_ids`, `special_instructions`, `coupon_code`, `scheduled_for`, `updated_at`) VALUES
(1473, 4, 21, 73, 1, NULL, NULL, NULL, NULL, '2026-08-10 09:38:35');

-- --------------------------------------------------------

--
-- Table structure for table `customer_favorites`
--

CREATE TABLE `customer_favorites` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `favorite_type` enum('restaurant','menu_item') NOT NULL,
  `favorite_id` bigint(20) UNSIGNED NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `customer_favorites`
--

INSERT INTO `customer_favorites` (`id`, `customer_id`, `favorite_type`, `favorite_id`, `created_at`) VALUES
(14, 4, 'menu_item', 28, '2026-08-09 14:59:59'),
(18, 4, 'menu_item', 73, '2026-08-09 15:06:58'),
(19, 3, 'restaurant', 9, '2026-08-27 10:26:41');

-- --------------------------------------------------------

--
-- Table structure for table `customer_wallets`
--

CREATE TABLE `customer_wallets` (
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `balance` decimal(10,2) NOT NULL DEFAULT '0.00',
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `customer_wallets`
--

INSERT INTO `customer_wallets` (`customer_id`, `balance`, `updated_at`) VALUES
(1, 0.00, '2026-08-31 03:13:34'),
(2, 0.00, '2026-08-31 03:13:34'),
(3, 1.00, '2026-09-12 03:57:15'),
(4, 0.00, '2026-08-31 03:13:34'),
(5, 0.00, '2026-08-31 03:13:34');

-- --------------------------------------------------------

--
-- Table structure for table `email_otps`
--

CREATE TABLE `email_otps` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `email` varchar(150) NOT NULL,
  `otp_code` varchar(6) NOT NULL,
  `expires_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `is_used` tinyint(1) NOT NULL DEFAULT '0',
  `attempts` tinyint(4) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `email_otps`
--

INSERT INTO `email_otps` (`id`, `email`, `otp_code`, `expires_at`, `is_used`, `attempts`, `created_at`) VALUES
(1, 'you@example.com', '9879', '2026-08-02 16:43:26', 1, 0, '2026-08-02 16:39:33'),
(2, 'you@example.com', '1079', '2026-08-02 16:48:39', 1, 0, '2026-08-02 16:48:08'),
(3, 'prosmmpanel12@gmail.com', '3071', '2026-08-03 02:36:02', 0, 0, '2026-08-03 02:26:02'),
(4, 'prosmmpanel12@gmail.com', '5823', '2026-08-03 02:36:10', 0, 0, '2026-08-03 02:26:10'),
(5, 'tumhara@email.com', '1757', '2026-08-03 02:37:33', 0, 0, '2026-08-03 02:27:33'),
(6, 'tumhara@email.com', '3711', '2026-08-03 02:27:51', 0, 1, '2026-08-03 02:27:45'),
(7, 'tumhara@email.com', '8428', '2026-08-03 02:28:50', 1, 0, '2026-08-03 02:28:44'),
(8, 'tumhara@email.com', '8021', '2026-08-03 02:39:19', 0, 0, '2026-08-03 02:29:19'),
(9, 'tumhara@email.com', '0987', '2026-08-03 02:29:34', 1, 0, '2026-08-03 02:29:24'),
(10, 'prosmmpanel12@gmail.com', '7060', '2026-08-03 02:56:24', 0, 0, '2026-08-03 02:46:24'),
(11, 'prosmmpanel12@gmail.com', '1737', '2026-08-03 02:47:02', 1, 0, '2026-08-03 02:46:57'),
(12, 'prosmmpanel12@gmail.com', '8247', '2026-08-03 03:11:41', 0, 0, '2026-08-03 03:01:41'),
(13, 'prosmmpanel12@gmail.com', '6907', '2026-08-03 03:02:17', 1, 0, '2026-08-03 03:02:05'),
(14, 'prosmmpanel12@gmail.com', '1571', '2026-08-03 03:43:49', 0, 0, '2026-08-03 03:33:49'),
(15, 'prosmmpanel12@gmail.com', '5151', '2026-08-03 03:34:22', 1, 0, '2026-08-03 03:34:17'),
(16, 'prosmmpanel12@gmail.com', '9817', '2026-08-03 03:44:36', 0, 0, '2026-08-03 03:34:36'),
(17, 'prosmmpanel12@gmail.com', '1004', '2026-08-03 03:34:45', 1, 0, '2026-08-03 03:34:39'),
(18, 'prosmmpanel12@gmail.com', '7912', '2026-08-03 04:54:18', 0, 0, '2026-08-03 04:44:18'),
(19, 'prosmmpanel12@gmail.com', '9913', '2026-08-03 04:45:02', 1, 0, '2026-08-03 04:44:55'),
(20, 'prosmmpanel12@gmail.com', '4585', '2026-08-04 05:22:00', 0, 1, '2026-08-04 05:19:44'),
(21, 'prosmmpanel12@gmail.com', '5093', '2026-08-04 05:20:03', 1, 0, '2026-08-04 05:19:56'),
(22, 'prosmmpanel12@gmail.com', '9856', '2026-08-04 05:23:13', 1, 0, '2026-08-04 05:22:48'),
(23, 'prosmmpanel12@gmail.com', '9929', '2026-08-04 05:24:29', 1, 0, '2026-08-04 05:24:01'),
(24, 'prosmmpanel12@gmail.com', '7117', '2026-08-04 05:38:23', 0, 0, '2026-08-04 05:28:23'),
(25, 'prosmmpanel12@gmail.com', '1096', '2026-08-04 05:28:55', 1, 0, '2026-08-04 05:28:49'),
(26, 'prosmmpanel12@gmail.com', '1464', '2026-08-04 07:52:47', 0, 1, '2026-08-04 07:52:42'),
(27, 'prosmmpanel12@gmail.com', '5668', '2026-08-04 08:02:49', 0, 0, '2026-08-04 07:52:49'),
(28, 'prosmmpanel12@gmail.com', '1448', '2026-08-04 08:03:05', 0, 0, '2026-08-04 07:53:05'),
(29, 'tumhara-email@gmail.com', '8732', '2026-08-04 11:19:08', 0, 0, '2026-08-04 11:09:08'),
(30, 'prosmmpanel12@gmail.com', '0996', '2026-08-04 11:19:32', 0, 0, '2026-08-04 11:09:32'),
(31, 'prosmmpanel12@gmail.com', '0174', '2026-08-04 11:10:03', 1, 0, '2026-08-04 11:09:57'),
(32, 'prosmmpanel12@gmail.com', '1865', '2026-08-05 03:00:18', 0, 0, '2026-08-05 02:50:18'),
(33, 'prosmmpanel12@gmail.com', '4035', '2026-08-05 02:51:09', 1, 0, '2026-08-05 02:50:53'),
(34, 'prosmmpanel12@gmail.com', '9068', '2026-08-05 03:06:00', 0, 0, '2026-08-05 02:56:00'),
(35, 'prosmmpanel12@gmail.com', '6091', '2026-08-05 02:56:14', 1, 0, '2026-08-05 02:56:08'),
(36, 'prosmmpanel12@gmail.com', '5530', '2026-08-05 03:41:57', 0, 0, '2026-08-05 03:31:57'),
(37, 'prosmmpanel12@gmail.com', '6143', '2026-08-05 03:32:04', 0, 1, '2026-08-05 03:32:00'),
(38, 'prosmmpanel12@gmail.com', '2427', '2026-08-05 03:32:24', 1, 0, '2026-08-05 03:32:18'),
(39, 'prosmmpanel12@gmail.com', '1470', '2026-08-06 04:03:45', 0, 0, '2026-08-06 03:53:45'),
(40, 'prosmmpanel12@gmail.com', '3650', '2026-08-06 03:53:57', 1, 0, '2026-08-06 03:53:51'),
(41, 'prosmmpanel12@gmail.com', '4650', '2026-08-06 05:49:42', 0, 0, '2026-08-06 05:39:42'),
(42, 'prosmmpanel12@gmail.com', '8495', '2026-08-06 05:39:53', 1, 0, '2026-08-06 05:39:47'),
(43, 'prosmmpanel12@gmail.com', '5336', '2026-08-06 09:13:47', 0, 0, '2026-08-06 09:03:47'),
(44, 'prosmmpanel12@gmail.com', '6055', '2026-08-06 09:04:07', 1, 0, '2026-08-06 09:03:55'),
(45, 'prosmmpanel12@gmail.com', '9964', '2026-08-06 12:34:23', 0, 0, '2026-08-06 12:24:23'),
(46, 'prosmmpanel12@gmail.com', '8944', '2026-08-06 12:24:56', 1, 0, '2026-08-06 12:24:49'),
(47, 'prosmmpanel12@gmail.com', '1950', '2026-08-07 03:41:21', 0, 0, '2026-08-07 03:31:21'),
(48, 'prosmmpanel12@gmail.com', '8154', '2026-08-07 03:31:38', 1, 0, '2026-08-07 03:31:32'),
(49, 'prosmmpanel12@gmail.com', '4277', '2026-08-07 03:37:12', 1, 0, '2026-08-07 03:36:51'),
(50, 'prosmmpanel12@gmail.com', '7976', '2026-08-07 04:54:45', 0, 0, '2026-08-07 04:44:45'),
(51, 'prosmmpanel12@gmail.com', '2611', '2026-08-07 04:45:02', 1, 0, '2026-08-07 04:44:56'),
(52, 'prosmmpanel12@gmail.com', '7654', '2026-08-07 05:23:50', 0, 0, '2026-08-07 05:13:50'),
(53, 'prosmmpanel12@gmail.com', '4788', '2026-08-07 05:14:01', 1, 0, '2026-08-07 05:13:56'),
(54, 'prosmmpanel12@gmail.com', '6327', '2026-08-07 05:43:22', 0, 0, '2026-08-07 05:33:22'),
(55, 'prosmmpanel12@gmail.com', '1545', '2026-08-07 05:33:31', 1, 0, '2026-08-07 05:33:26'),
(56, 'prosmmpanel12@gmail.com', '5229', '2026-08-07 05:53:54', 0, 0, '2026-08-07 05:43:54'),
(57, 'prosmmpanel12@gmail.com', '1063', '2026-08-07 05:44:07', 1, 0, '2026-08-07 05:44:03'),
(58, 'prosmmpanel12@gmail.com', '7423', '2026-08-07 10:23:29', 0, 0, '2026-08-07 10:13:29'),
(59, 'prosmmpanel12@gmail.com', '3633', '2026-08-07 10:13:49', 1, 0, '2026-08-07 10:13:42'),
(60, 'prosmmpanel12@gmail.com', '2440', '2026-08-07 12:25:34', 0, 0, '2026-08-07 12:15:35'),
(61, 'prosmmpanel12@gmail.com', '4754', '2026-08-07 12:25:37', 0, 0, '2026-08-07 12:15:37'),
(62, 'prosmmpanel12@gmail.com', '3494', '2026-08-07 12:15:49', 1, 0, '2026-08-07 12:15:43'),
(63, 'prosmmpanel12@gmail.com', '9665', '2026-08-07 13:21:01', 0, 0, '2026-08-07 13:11:01'),
(64, 'prosmmpanel12@gmail.com', '7983', '2026-08-07 13:11:10', 1, 0, '2026-08-07 13:11:05'),
(65, 'prosmmpanel12@gmail.com', '4687', '2026-08-07 18:03:35', 0, 0, '2026-08-07 17:53:35'),
(66, 'prosmmpanel12@gmail.com', '3833', '2026-08-07 17:53:45', 1, 0, '2026-08-07 17:53:40'),
(67, 'prosmmpanel12@gmail.com', '7087', '2026-08-07 18:14:27', 0, 0, '2026-08-07 18:04:27'),
(68, 'prosmmpanel12@gmail.com', '5979', '2026-08-07 18:04:40', 1, 0, '2026-08-07 18:04:35'),
(69, 'prosmmpanel12@gmail.com', '3144', '2026-08-09 04:42:35', 0, 0, '2026-08-09 04:32:35'),
(70, 'prosmmpanel12@gmail.com', '1430', '2026-08-09 04:32:58', 1, 0, '2026-08-09 04:32:53'),
(71, 'prosmmpanel12@gmail.com', '4734', '2026-08-09 14:43:19', 0, 0, '2026-08-09 14:33:19'),
(72, 'prosmmpanel12@gmail.com', '8809', '2026-08-09 14:43:26', 0, 0, '2026-08-09 14:33:26'),
(73, 'prosmmpanel12@gmail.com', '2886', '2026-08-09 14:43:44', 0, 0, '2026-08-09 14:33:44'),
(74, 'prosmmpanel12@gmail.com', '1569', '2026-08-09 14:34:09', 1, 0, '2026-08-09 14:34:05'),
(75, 'prosmmpanel2@gmail.com', '4386', '2026-08-09 14:48:08', 0, 0, '2026-08-09 14:38:08'),
(76, 'prosmmpanel2@gmail.com', '7592', '2026-08-09 14:39:03', 1, 0, '2026-08-09 14:38:52'),
(77, 'prosmmpanel12@gmail.com', '7617', '2026-08-12 04:35:26', 0, 0, '2026-08-12 04:25:26'),
(78, 'prosmmpanel12@gmail.com', '8191', '2026-08-12 04:26:14', 0, 1, '2026-08-12 04:26:10'),
(79, 'prosmmpanel12@gmail.com', '6526', '2026-08-12 04:26:33', 1, 0, '2026-08-12 04:26:26'),
(80, 'prosmmpanel2@gmail.com', '2462', '2026-08-12 07:05:12', 0, 1, '2026-08-12 07:04:43'),
(81, 'prosmmpanel12@gmail.com', '5586', '2026-08-12 07:15:05', 0, 0, '2026-08-12 07:05:05'),
(82, 'prosmmpanel12@gmail.com', '9063', '2026-08-12 07:15:19', 0, 0, '2026-08-12 07:05:19'),
(83, 'prosmmpanel12@gmail.com', '8545', '2026-08-12 07:15:39', 0, 0, '2026-08-12 07:05:39'),
(84, 'prosmmpanel12@gmail.com', '7770', '2026-08-12 07:05:48', 1, 0, '2026-08-12 07:05:42'),
(85, 'prosmmpanel12@gmail.com', '4230', '2026-08-14 09:20:50', 0, 0, '2026-08-14 09:10:50'),
(86, 'prosmmpanel12@gmail.com', '7761', '2026-08-15 06:30:07', 0, 0, '2026-08-15 06:20:07'),
(87, 'altafkhanosian1@gmail.com', '9761', '2026-08-21 03:48:09', 0, 1, '2026-08-21 03:48:00'),
(88, 'altafbhaiosian1@gmail.com', '9254', '2026-08-30 12:50:54', 0, 0, '2026-08-30 12:40:54'),
(89, 'altafbhaiosian1@gmail.com', '431904', '2026-08-30 12:43:33', 1, 0, '2026-08-30 12:43:13'),
(90, 'altafkhanosian1@gmail.com', '609615', '2026-08-30 12:46:07', 1, 0, '2026-08-30 12:45:27'),
(91, 'altafkhanosian1@gmail.com', '281591', '2026-08-31 09:05:47', 1, 0, '2026-08-31 09:05:30'),
(92, 'altafkhanosian1@gmail.com', '970402', '2026-09-04 03:49:37', 1, 0, '2026-09-04 03:49:19'),
(93, 'altafkhanosian1@gmail.com', '923767', '2026-09-04 03:51:44', 1, 0, '2026-09-04 03:51:01'),
(94, 'altafkhanosian1@gmail.com', '289394', '2026-09-04 05:52:39', 0, 0, '2026-09-04 05:42:39'),
(95, 'prosmmpanel12@gmail.com', '738154', '2026-09-04 06:13:02', 0, 0, '2026-09-04 06:03:02'),
(96, 'altafkhanosian1@gmail.com', '561307', '2026-09-04 06:03:40', 1, 0, '2026-09-04 06:03:25'),
(97, 'altafkhanosian1@gmail.com', '962882', '2026-09-06 07:32:06', 1, 0, '2026-09-06 07:31:40'),
(98, 'prosmmpanel12@gmail.com', '526458', '2026-09-06 07:51:18', 1, 0, '2026-09-06 07:51:02'),
(99, 'prosmmpanel12@gmail.com', '553324', '2026-09-07 15:46:26', 1, 0, '2026-09-07 15:45:55'),
(100, 'altafkhanosian1@gmail.com', '068696', '2026-09-11 03:57:21', 1, 0, '2026-09-11 03:56:57');

-- --------------------------------------------------------

--
-- Table structure for table `email_otp_logs`
--

CREATE TABLE `email_otp_logs` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `provider_id` bigint(20) UNSIGNED DEFAULT NULL,
  `recipient_email` varchar(150) NOT NULL,
  `purpose` varchar(30) NOT NULL,
  `status` enum('sent','failed') NOT NULL,
  `error_reason` varchar(100) DEFAULT NULL,
  `provider_http_status` int(11) DEFAULT NULL,
  `provider_message_id` varchar(150) DEFAULT NULL,
  `attempt_number` tinyint(3) UNSIGNED NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `email_otp_logs`
--

INSERT INTO `email_otp_logs` (`id`, `provider_id`, `recipient_email`, `purpose`, `status`, `error_reason`, `provider_http_status`, `provider_message_id`, `attempt_number`, `created_at`) VALUES
(1, 2, 'altafbhaiosian1@gmail.com', 'admin_test', 'failed', 'rejected', 400, NULL, 1, '2026-08-30 12:33:12'),
(2, 1, 'altafbhaiosian1@gmail.com', 'admin_test', 'failed', 'rejected', 422, NULL, 1, '2026-08-30 12:33:25'),
(3, 1, 'altafbhaiosian1@gmail.com', 'admin_test', 'sent', NULL, 200, 'd975ff16-adaf-4139-85c3-3acd9eeb85e2', 1, '2026-08-30 12:33:44'),
(4, 1, 'altafbhaiosian1@gmail.com', 'restaurant_signup', 'sent', NULL, 200, 'b45d7fbb-156a-427d-8b42-08044e556636', 1, '2026-08-30 12:41:00'),
(5, 1, 'altafbhaiosian1@gmail.com', 'restaurant_signup', 'sent', NULL, 200, 'c157895b-36be-4c96-950a-792508d93a0f', 1, '2026-08-30 12:43:14'),
(6, 1, 'altafkhanosian1@gmail.com', 'customer_login', 'sent', NULL, 200, '4d1e0543-0af9-4e33-ab3d-e4b14d5144b7', 1, '2026-08-30 12:45:33'),
(7, 1, 'altafkhanosian1@gmail.com', 'customer_login', 'sent', NULL, 200, '1c00e1b6-1750-4c59-b579-bcc85447e5b7', 1, '2026-08-31 09:05:32'),
(8, 1, 'altafkhanosian1@gmail.com', 'rider_auth', 'sent', NULL, 200, 'b964aab9-7160-4ae4-90c1-2999f5f15951', 1, '2026-09-04 03:49:24'),
(9, 1, 'altafkhanosian1@gmail.com', 'rider_auth', 'sent', NULL, 200, 'aba0714d-01b4-4aac-b065-597b717f0878', 1, '2026-09-04 03:51:03'),
(10, 1, 'altafkhanosian1@gmail.com', 'rider_auth', 'sent', NULL, 200, '2601e98f-2fb2-4412-9a80-118faff29e9b', 1, '2026-09-04 05:42:41'),
(11, 1, 'prosmmpanel12@gmail.com', 'rider_auth', 'sent', NULL, 200, 'dcf0c999-6d67-4917-8c01-065e2e36955d', 1, '2026-09-04 06:03:04'),
(12, 1, 'altafkhanosian1@gmail.com', 'rider_auth', 'sent', NULL, 200, 'ebd0128f-07dc-4eb9-8ed1-168c630db5b3', 1, '2026-09-04 06:03:26'),
(13, 1, 'altafkhanosian1@gmail.com', 'rider_auth', 'sent', NULL, 200, '1e642fa0-a16b-4264-abd7-2ba0078ead6b', 1, '2026-09-06 07:31:44'),
(14, 1, 'prosmmpanel12@gmail.com', 'customer_login', 'sent', NULL, 200, '969a4319-3fcd-461f-acb5-f8dc81f57cea', 1, '2026-09-06 07:51:04'),
(15, 1, 'prosmmpanel12@gmail.com', 'customer_login', 'sent', NULL, 200, 'ed9d3ad5-19e2-4570-9583-eae5e3368f5d', 1, '2026-09-07 15:45:57'),
(16, 1, 'altafkhanosian1@gmail.com', 'rider_payout_confirm', 'sent', NULL, 200, 'ee51a465-3a6c-4a00-9b86-984001e9ffa8', 1, '2026-09-11 03:56:59');

-- --------------------------------------------------------

--
-- Table structure for table `email_otp_providers`
--

CREATE TABLE `email_otp_providers` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(50) NOT NULL,
  `driver_key` varchar(50) NOT NULL,
  `config_json` text NOT NULL,
  `priority` int(11) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '0',
  `daily_quota` int(11) DEFAULT NULL,
  `monthly_quota` int(11) DEFAULT NULL,
  `daily_used` int(11) NOT NULL DEFAULT '0',
  `monthly_used` int(11) NOT NULL DEFAULT '0',
  `quota_reset_date` date DEFAULT NULL,
  `last_success_at` datetime DEFAULT NULL,
  `last_failure_at` datetime DEFAULT NULL,
  `consecutive_failures` int(11) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `email_otp_providers`
--

INSERT INTO `email_otp_providers` (`id`, `name`, `driver_key`, `config_json`, `priority`, `is_active`, `daily_quota`, `monthly_quota`, `daily_used`, `monthly_used`, `quota_reset_date`, `last_success_at`, `last_failure_at`, `consecutive_failures`, `created_at`, `updated_at`) VALUES
(1, 'Resend', 'resend', '{\"api_key\":\"v1:KlPAQK\\/KAD1xbgnRiYRK0jGqWPIm3zvZ9E379NQm5e64pPjKW6GSZmVmyufco5YO0tGBojuN1V+Om7IUmH1csw==\",\"sender_email\":\"noreply@anydrop.in\",\"sender_name\":\"AnyDrop\"}', 1, 1, 100, NULL, 1, 13, '2026-09-11', '2026-09-11 09:26:59', '2026-08-30 18:03:25', 0, '2026-08-30 12:25:22', '2026-09-11 03:56:59'),
(2, 'Brevo', 'brevo', '{\"api_key\":\"v1:zxV8+xALTZtefNt\\/F4zr2+gHAmCSTHN+AX\\/Fpc3D0SIqHQeyhuOSouQhbkt8\\/DXHRNm4Xr9X4DXQ4akBhGrqBHDqz5IrccCay17Y01f6y+DNli+E06ZpHdrGhoxZNYlqjDS9uQZ8x1qRKg36wsEA1+7pQOvV\",\"sender_email\":\"noreply@anydrop.in\",\"sender_name\":\"AnyDrop\"}', 2, 1, NULL, NULL, 0, 0, '2026-09-11', NULL, '2026-08-30 18:03:12', 1, '2026-08-30 12:25:22', '2026-09-11 03:56:57'),
(3, 'MailerSend', 'mailersend', '{\"api_key\":\"v1:G8u\\/scKS8FlJjT\\/lSmn6YzQa6GcBqxdeZ7dddbdS6PBd6uIHJ8w3LiJl8XTEXMsIdHwRF65FeMPqUapj+PBfC7d7e2px0DbFOLa4GLE9reM3cfn1AlnEHT2bp+Gb3mW1fQ==\",\"sender_email\":\"noreply@anydrop.in\",\"sender_name\":\"AnyDrop\"}', 3, 1, NULL, NULL, 0, 0, '2026-09-11', NULL, NULL, 0, '2026-08-30 12:25:22', '2026-09-11 03:56:57'),
(4, 'Sendix', 'sendix', '{\"api_key\":\"v1:M3aJMdtlvrGQni5gG8Ov8GeDDKBZiPoy7RQ70f1NAh9+993G39Gvw+sMBCxJIxXfKnDdHxbJAJoj137RTJ7ohMrEzBYF\",\"sender_email\":\"noreply@anydrop.in\",\"sender_name\":\"AnyDrop\"}', 4, 1, NULL, NULL, 0, 0, '2026-09-11', NULL, NULL, 0, '2026-08-30 12:25:22', '2026-09-11 03:56:57'),
(5, 'Maileroo', 'maileroo', '{\"api_key\":\"v1:isqfTjkhgMWtuJ2\\/KmYjvb9uYRuV2GA6uuH6yF\\/ZXnm2zBBjrzSdnX1+iZiHL0K\\/FGZUSzNue\\/8DEIWnAc62yZS8GrGmKo8WM9fd99NT5xreSuDH89O4puvJ944=\",\"sender_email\":\"noreply@anydrop.in\",\"sender_name\":\"AnyDrop\"}', 5, 1, NULL, NULL, 0, 0, '2026-09-11', NULL, NULL, 0, '2026-08-30 12:25:22', '2026-09-11 03:56:57'),
(6, 'Mailjet', 'mailjet', '{\"api_key\":\"\",\"api_secret\":\"\",\"sender_email\":\"\",\"sender_name\":\"AnyDrop\"}', 6, 0, NULL, NULL, 0, 0, '2026-09-11', NULL, NULL, 0, '2026-08-30 12:25:22', '2026-09-11 03:56:57');

-- --------------------------------------------------------

--
-- Table structure for table `faqs`
--

CREATE TABLE `faqs` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `question` varchar(255) NOT NULL,
  `answer` text NOT NULL,
  `sort_order` smallint(6) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `faqs`
--

INSERT INTO `faqs` (`id`, `question`, `answer`, `sort_order`, `is_active`, `created_at`) VALUES
(1, 'How do I track my order?', 'Open the order from Order History or the home screen banner — you will see live status updates, and once a rider is assigned, their live location on the map.', 1, 1, '2026-08-06 03:52:51'),
(2, 'What payment methods are supported?', 'Qorix supports UPI and Cash on Delivery (COD). You choose the method at checkout.', 2, 1, '2026-08-06 03:52:51'),
(3, 'How do I cancel an order?', 'You can cancel from the order status screen while the order is still pending or just accepted. Once the restaurant starts preparing it, cancellation is no longer available.', 3, 1, '2026-08-06 03:52:51'),
(4, 'What is the delivery OTP for?', 'For UPI orders, a 4-digit OTP is generated once a rider is assigned. Share it with the rider only at the point of delivery to confirm the handover — never share it earlier.', 4, 1, '2026-08-06 03:52:51'),
(5, 'How do I add or change my delivery address?', 'Go to Profile → Address Book to add, edit, or set a default delivery address, or add one directly during checkout.', 5, 1, '2026-08-06 03:52:51');

-- --------------------------------------------------------

--
-- Table structure for table `feedback`
--

CREATE TABLE `feedback` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `message` text NOT NULL,
  `rating` tinyint(4) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `feedback`
--

INSERT INTO `feedback` (`id`, `customer_id`, `message`, `rating`, `created_at`) VALUES
(1, 3, 'Rated via Rate Us', 5, '2026-08-06 09:28:42'),
(2, 3, 'Twst', NULL, '2026-08-14 08:59:07'),
(3, 3, 'G', 5, '2026-08-18 03:04:03');

-- --------------------------------------------------------

--
-- Table structure for table `food_categories`
--

CREATE TABLE `food_categories` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(60) NOT NULL,
  `slug` varchar(60) NOT NULL,
  `icon_url` varchar(255) DEFAULT NULL,
  `sort_order` smallint(6) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `food_categories`
--

INSERT INTO `food_categories` (`id`, `name`, `slug`, `icon_url`, `sort_order`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 'Pizza', 'pizza', 'https://cdn-icons-png.flaticon.com/512/599/599995.png', 1, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16'),
(2, 'Rolls', 'rolls', 'https://cdn-icons-png.flaticon.com/512/2276/2276931.png', 2, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16'),
(3, 'Burger', 'burger', 'https://cdn-icons-png.flaticon.com/512/3075/3075929.png', 3, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16'),
(4, 'Biryani', 'biryani', 'https://cdn-icons-png.flaticon.com/512/2515/2515263.png', 4, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16'),
(5, 'Thali', 'thali', 'https://cdn-icons-png.flaticon.com/512/2276/2276941.png', 5, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16'),
(6, 'Chinese', 'chinese', 'https://cdn-icons-png.flaticon.com/512/857/857681.png', 6, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16'),
(7, 'Desserts', 'desserts', 'https://cdn-icons-png.flaticon.com/512/3081/3081967.png', 7, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16'),
(8, 'Sandwich', 'sandwich', 'https://cdn-icons-png.flaticon.com/512/1927/1927681.png', 8, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16'),
(9, 'South Indian', 'south-indian', 'https://cdn-icons-png.flaticon.com/512/2515/2515183.png', 9, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16'),
(10, 'Beverages', 'beverages', 'https://cdn-icons-png.flaticon.com/512/2405/2405479.png', 10, 1, '2026-08-05 02:47:16', '2026-08-05 02:47:16');

-- --------------------------------------------------------

--
-- Table structure for table `menu_categories`
--

CREATE TABLE `menu_categories` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(100) NOT NULL,
  `image_url` varchar(255) DEFAULT NULL,
  `icon_key` varchar(40) DEFAULT NULL,
  `sort_order` smallint(6) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `menu_categories`
--

INSERT INTO `menu_categories` (`id`, `restaurant_id`, `name`, `image_url`, `icon_key`, `sort_order`, `is_active`) VALUES
(1, 1, 'Starters', NULL, NULL, 1, 1),
(2, 1, 'Main Course', NULL, NULL, 2, 1),
(3, 2, 'Burgers', NULL, NULL, 1, 1),
(4, 3, 'Pizza', NULL, NULL, 1, 1),
(5, 4, 'Pizza', NULL, NULL, 1, 1),
(6, 5, 'Thali & Sabji', NULL, NULL, 1, 1),
(7, 6, 'Thali & Sweets', NULL, NULL, 1, 1),
(8, 7, 'Rolls', NULL, NULL, 1, 1),
(9, 8, 'Snacks', NULL, NULL, 1, 1),
(10, 9, 'Namkeen', NULL, NULL, 1, 1),
(11, 10, 'Pizza & Fast Food', NULL, NULL, 1, 1),
(12, 11, 'South Indian', NULL, NULL, 1, 1),
(13, 12, 'North Indian', NULL, NULL, 1, 1),
(14, 13, 'Chinese', NULL, NULL, 1, 1),
(15, 14, 'Desserts', NULL, NULL, 1, 1),
(16, 15, 'Biryani', NULL, NULL, 1, 1),
(17, 16, 'Beverages', NULL, NULL, 1, 1),
(18, 17, 'Starters', NULL, NULL, 1, 1),
(19, 17, 'Main Course', NULL, NULL, 2, 1),
(20, 17, 'Breads', NULL, NULL, 3, 1),
(21, 17, 'Desserts', NULL, NULL, 4, 1),
(22, 18, 'Pizzas', NULL, NULL, 1, 1),
(23, 18, 'Sides', NULL, NULL, 2, 1),
(24, 18, 'Beverages', NULL, NULL, 3, 1),
(25, 19, 'Soups', NULL, NULL, 1, 1),
(26, 19, 'Starters', NULL, NULL, 2, 1),
(27, 19, 'Main Course', NULL, NULL, 3, 1),
(28, 19, 'Rice & Noodles', NULL, NULL, 4, 1),
(29, 20, 'Burgers', NULL, NULL, 1, 1),
(30, 20, 'Sides', NULL, NULL, 2, 1),
(31, 20, 'Shakes', NULL, NULL, 3, 1),
(32, 21, 'Breakfast', NULL, NULL, 1, 1),
(33, 21, 'Rice Specials', NULL, NULL, 2, 1),
(34, 21, 'Curries', NULL, NULL, 3, 1),
(35, 24, 'Starters', NULL, NULL, 1, 0),
(36, 24, 'Main Course', 'uploads/category_photos/category_24_1787203090_7389f3d8.png', NULL, 0, 1),
(37, 24, 'Test', 'uploads/category_photos/category_24_1787217008_fb17aab3.png', NULL, 1, 1);

-- --------------------------------------------------------

--
-- Table structure for table `menu_items`
--

CREATE TABLE `menu_items` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `category_id` bigint(20) UNSIGNED DEFAULT NULL,
  `name` varchar(150) NOT NULL,
  `description` text,
  `price` decimal(8,2) NOT NULL,
  `discount_percent` decimal(5,2) NOT NULL DEFAULT '0.00',
  `is_veg` tinyint(1) NOT NULL DEFAULT '1',
  `image_url` varchar(255) DEFAULT NULL,
  `is_available` tinyint(1) NOT NULL DEFAULT '1',
  `is_recommended` tinyint(1) NOT NULL DEFAULT '0',
  `is_bestseller` tinyint(1) NOT NULL DEFAULT '0',
  `is_spicy` tinyint(1) NOT NULL DEFAULT '0',
  `is_kids_choice` tinyint(1) NOT NULL DEFAULT '0',
  `prep_time_minutes` smallint(6) NOT NULL DEFAULT '15',
  `available_from` time DEFAULT NULL,
  `available_until` time DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted_at` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `menu_items`
--

INSERT INTO `menu_items` (`id`, `restaurant_id`, `category_id`, `name`, `description`, `price`, `discount_percent`, `is_veg`, `image_url`, `is_available`, `is_recommended`, `is_bestseller`, `is_spicy`, `is_kids_choice`, `prep_time_minutes`, `available_from`, `available_until`, `created_at`, `updated_at`, `deleted_at`) VALUES
(1, 1, 1, 'Paneer Tikka', 'Char-grilled cottage cheese marinated in spices', 220.00, 0.00, 1, NULL, 1, 1, 1, 0, 0, 15, NULL, NULL, '2026-08-02 16:41:41', '2026-08-09 08:38:01', NULL),
(2, 1, 1, 'Chicken Seekh Kebab', 'Minced chicken skewers grilled in tandoor', 260.00, 0.00, 0, NULL, 1, 0, 1, 0, 1, 18, NULL, NULL, '2026-08-02 16:41:41', '2026-08-09 08:38:01', NULL),
(3, 1, 2, 'Butter Chicken', 'Classic creamy tomato-based curry', 320.00, 0.00, 0, NULL, 1, 1, 1, 0, 0, 20, NULL, NULL, '2026-08-02 16:41:41', '2026-08-09 08:38:01', NULL),
(4, 1, 2, 'Dal Makhani', 'Slow-cooked black lentils in butter and cream', 210.00, 0.00, 1, NULL, 1, 0, 0, 1, 0, 15, NULL, NULL, '2026-08-02 16:41:41', '2026-08-09 08:38:01', NULL),
(5, 2, 3, 'Whopper', 'Flame-grilled beef patty with fresh veggies', 229.00, 0.00, 0, 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(6, 2, 3, 'Veg Whopper', 'Flame-grilled veg patty with lettuce and mayo', 189.00, 0.00, 1, 'https://images.unsplash.com/photo-1571091718767-18b5b1457add?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 1, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(7, 2, 3, 'Crispy Veg Burger', 'Crunchy veg patty, cheese, tangy sauce', 129.00, 0.00, 1, 'https://images.unsplash.com/photo-1550547660-d9450f859349?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(8, 2, 3, 'Peri Peri Fries', 'Crispy fries tossed in peri-peri seasoning', 99.00, 0.00, 1, 'https://images.unsplash.com/photo-1573080496219-bb080dd4f877?auto=format&fit=crop&w=800&q=70', 1, 0, 0, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(9, 3, 4, 'Farmhouse Pizza', 'Loaded with onion, capsicum, tomato, mushroom', 249.00, 0.00, 1, 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(10, 3, 4, 'Mini Pizza Trio', 'Three mini pizzas with assorted toppings', 199.00, 0.00, 1, 'https://images.unsplash.com/photo-1548365328-9f547fb0953b?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(11, 4, 5, 'Cheese Burst Pizza', 'Extra cheese oozing from every slice', 299.00, 0.00, 1, 'https://images.unsplash.com/photo-1594007654729-407eedc4be65?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(12, 4, 5, 'Pepperoni Pizza', 'Classic pepperoni with mozzarella', 349.00, 0.00, 0, 'https://images.unsplash.com/photo-1628840042765-356cda07504e?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(13, 4, 5, 'Paneer Tikka Pizza', 'Spiced paneer tikka on a cheesy base', 279.00, 0.00, 1, 'https://images.unsplash.com/photo-1571407970349-bc81e7e96d47?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(14, 5, 6, 'Shahi Paneer Kebab', 'Char-grilled paneer chunks, tangy chutney', 136.00, 0.00, 1, 'https://images.unsplash.com/photo-1631452180519-c014fe946bc7?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(15, 5, 6, 'Deluxe Veg Thali', 'Roti, rice, dal, sabji, curd, salad', 179.00, 0.00, 1, 'https://images.unsplash.com/photo-1546833999-b9f581a1996d?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(16, 6, 7, 'Rajasthani Thali', 'Dal baati churma style full meal', 189.00, 0.00, 1, 'https://images.unsplash.com/photo-1601050690597-df0568f70950?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(17, 6, 7, 'Dhokla Chaat', 'Steamed gram-flour cake with chutneys', 89.00, 0.00, 1, 'https://images.unsplash.com/photo-1606491956689-2ea866880c84?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(18, 7, 8, 'Paneer Roll', 'Grilled paneer, onions, mint chutney in a wrap', 99.00, 0.00, 1, 'https://images.unsplash.com/photo-1626700051175-6818013e1d4f?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(19, 7, 8, 'Veg Kathi Roll', 'Spiced mixed veggies rolled in a paratha', 89.00, 0.00, 1, 'https://images.unsplash.com/photo-1600628421066-f6bda6a7b976?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(20, 7, 8, 'Cheese Corn Roll', 'Melted cheese and sweet corn wrap', 109.00, 0.00, 1, 'https://images.unsplash.com/photo-1621996346565-e3dbc353d2e5?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:20', '2026-08-09 08:38:01', NULL),
(21, 8, 9, 'Veg Seekh Kebab', 'Spiced veg skewers grilled to perfection', 149.00, 0.00, 1, 'https://images.unsplash.com/photo-1599487488170-d11ec9c172f0?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(22, 8, 9, 'Mixed Namkeen Platter', 'Assorted crispy fried snacks', 129.00, 0.00, 1, 'https://images.unsplash.com/photo-1606491956689-2ea866880c84?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(23, 9, 10, 'Samosa Kachori Combo', 'Crispy samosa and kachori with chutney', 79.00, 0.00, 1, 'https://images.unsplash.com/photo-1601050690597-df0568f70950?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(24, 10, 11, 'Veggie Delight Pizza', 'Bell peppers, onion, tomato, jalapeno', 189.00, 0.00, 1, 'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(25, 11, 12, 'Masala Dosa', 'Crispy dosa with spiced potato filling', 99.00, 0.00, 1, 'https://images.unsplash.com/photo-1589301760014-d929f3979dbc?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(26, 11, 12, 'Idli Sambar (4 pcs)', 'Steamed rice cakes with sambar and chutney', 79.00, 0.00, 1, 'https://images.unsplash.com/photo-1589301773859-3b5c7a1e8c7c?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(27, 11, 12, 'Rava Uttapam', 'Semolina pancake topped with veggies', 89.00, 0.00, 1, 'https://images.unsplash.com/photo-1630383249896-424e482df921?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(28, 12, 13, 'Dal Makhani', 'Slow-cooked black lentils in butter and cream', 210.00, 0.00, 1, 'https://images.unsplash.com/photo-1546833999-b9f581a1996d?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(29, 12, 13, 'Paneer Butter Masala', 'Cottage cheese in a rich tomato gravy', 249.00, 0.00, 1, 'https://images.unsplash.com/photo-1631452180519-c014fe946bc7?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(30, 13, 14, 'Veg Hakka Noodles', 'Wok-tossed noodles with fresh vegetables', 179.00, 0.00, 1, 'https://images.unsplash.com/photo-1585032226651-759b368d7246?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(31, 13, 14, 'Chilli Chicken', 'Crispy chicken tossed in spicy chilli sauce', 249.00, 0.00, 0, 'https://images.unsplash.com/photo-1626200926749-2a0ffcaa9c4d?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(32, 13, 14, 'Veg Manchurian', 'Fried veg balls in a tangy sauce', 189.00, 0.00, 1, 'https://images.unsplash.com/photo-1626200419199-391ae4be7a41?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(33, 14, 15, 'Chocolate Truffle Cake Slice', 'Rich chocolate layered cake', 129.00, 0.00, 1, 'https://images.unsplash.com/photo-1551024506-0bccd828d307?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(34, 14, 15, 'Tiramisu', 'Classic Italian coffee-flavoured dessert', 159.00, 0.00, 1, 'https://images.unsplash.com/photo-1571877227200-a0d98ea607e9?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(35, 14, 15, 'Red Velvet Pastry', 'Soft red velvet sponge with cream cheese', 119.00, 0.00, 1, 'https://images.unsplash.com/photo-1586985289906-406988974504?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:21', '2026-08-09 08:38:01', NULL),
(36, 15, 16, 'Chicken Dum Biryani', 'Slow-cooked basmati rice with spiced chicken', 259.00, 0.00, 0, 'https://images.unsplash.com/photo-1633945274405-b6c8069047b0?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:22', '2026-08-09 08:38:01', NULL),
(37, 15, 16, 'Veg Biryani', 'Fragrant basmati rice with mixed vegetables', 199.00, 0.00, 1, 'https://images.unsplash.com/photo-1589302168068-964664d93dc0?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:22', '2026-08-09 08:38:01', NULL),
(38, 15, 16, 'Mutton Biryani', 'Tender mutton pieces in aromatic rice', 299.00, 0.00, 0, 'https://images.unsplash.com/photo-1631515243349-e0cb75fb8d3a?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:22', '2026-08-09 08:38:01', NULL),
(39, 16, 17, 'Masala Chai', 'Classic spiced Indian tea', 29.00, 0.00, 1, 'https://images.unsplash.com/photo-1544787219-7f47ccb76574?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:22', '2026-08-09 08:38:01', NULL),
(40, 16, 17, 'Cold Coffee', 'Chilled coffee blended with ice cream', 89.00, 0.00, 1, 'https://images.unsplash.com/photo-1461023058943-07fcbe16d735?auto=format&fit=crop&w=800&q=70', 1, 1, 1, 1, 0, 20, NULL, NULL, '2026-08-05 02:49:22', '2026-08-09 08:38:01', NULL),
(41, 16, 17, 'Fresh Lime Soda', 'Refreshing lime soda, sweet or salted', 49.00, 0.00, 1, 'https://images.unsplash.com/photo-1621263764928-df1444c5e859?auto=format&fit=crop&w=800&q=70', 1, 0, 1, 0, 0, 20, NULL, NULL, '2026-08-05 02:49:22', '2026-08-09 08:38:01', NULL),
(42, 17, 18, 'Paneer Tikka', 'Char-grilled cottage cheese skewers', 189.00, 0.00, 1, NULL, 1, 0, 1, 1, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(43, 17, 18, 'Chicken Seekh Kebab', 'Minced chicken skewers with spices', 219.00, 0.00, 0, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(44, 17, 19, 'Dal Makhani', 'Slow-cooked black lentils in butter', 179.00, 0.00, 1, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(45, 17, 19, 'Butter Chicken', 'Classic tomato-butter chicken curry', 249.00, 0.00, 0, NULL, 1, 0, 0, 1, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(46, 17, 20, 'Butter Naan', 'Tandoor-baked leavened bread', 45.00, 20.00, 1, NULL, 1, 0, 0, 0, 1, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(47, 17, 20, 'Lachha Paratha', 'Layered whole-wheat flatbread', 40.00, 20.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(48, 17, 21, 'Gulab Jamun (2 pcs)', 'Milk-solid dumplings in sugar syrup', 79.00, 0.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-08 03:23:40', NULL),
(49, 17, 21, 'Rasmalai (2 pcs)', 'Cottage cheese discs in saffron milk', 89.00, 0.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(50, 18, 22, 'Margherita', 'Classic tomato, mozzarella, basil', 199.00, 0.00, 1, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(51, 18, 22, 'Chicken Pepperoni', 'Loaded with spicy pepperoni', 299.00, 0.00, 0, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(52, 18, 22, 'Farmhouse', 'Onion, capsicum, tomato, mushroom', 249.00, 0.00, 1, NULL, 1, 0, 1, 0, 1, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(53, 18, 23, 'Garlic Breadsticks', 'Baked with garlic butter', 129.00, 0.00, 1, NULL, 1, 0, 0, 1, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(54, 18, 23, 'Cheesy Wedges', 'Potato wedges with cheese dip', 149.00, 20.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(55, 18, 24, 'Coke (500ml)', 'Chilled soft drink', 60.00, 0.00, 1, NULL, 1, 0, 0, 1, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-09 08:38:01', NULL),
(56, 18, 24, 'Cold Coffee', 'Blended cold coffee with ice cream', 99.00, 0.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:40', '2026-08-08 03:23:40', NULL),
(57, 19, 25, 'Hot & Sour Soup', 'Spicy-tangy vegetable soup', 99.00, 0.00, 1, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(58, 19, 25, 'Manchow Soup', 'Vegetable soup with crispy noodles', 109.00, 0.00, 1, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(59, 19, 26, 'Veg Manchurian', 'Fried veg balls in tangy sauce', 159.00, 0.00, 1, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(60, 19, 26, 'Chilli Chicken', 'Wok-tossed chicken in chilli sauce', 219.00, 0.00, 0, NULL, 1, 0, 0, 1, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(61, 19, 27, 'Kung Pao Chicken', 'Diced chicken with peanuts and chilli', 249.00, 20.00, 0, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(62, 19, 27, 'Veg in Garlic Sauce', 'Mixed vegetables in garlic sauce', 179.00, 20.00, 1, NULL, 1, 0, 0, 1, 1, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(63, 19, 28, 'Veg Fried Rice', 'Wok-tossed rice with vegetables', 149.00, 0.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(64, 19, 28, 'Chicken Hakka Noodles', 'Stir-fried noodles with chicken', 189.00, 0.00, 0, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-08 03:23:41', NULL),
(65, 20, 29, 'Classic Veg Burger', 'Crispy veg patty with lettuce & mayo', 99.00, 0.00, 1, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(66, 20, 29, 'Grilled Chicken Burger', 'Grilled chicken patty, cheese, mayo', 159.00, 0.00, 0, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(67, 20, 29, 'Double Cheese Burger', 'Two beef-style patties, double cheese', 199.00, 0.00, 0, NULL, 1, 0, 1, 1, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(68, 20, 30, 'French Fries', 'Crispy salted potato fries', 89.00, 0.00, 1, NULL, 1, 0, 0, 1, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(69, 20, 30, 'Onion Rings', 'Crispy battered onion rings', 99.00, 20.00, 1, NULL, 1, 0, 0, 0, 1, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(70, 20, 31, 'Chocolate Shake', 'Thick chocolate milkshake', 119.00, 0.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(71, 20, 31, 'Strawberry Shake', 'Fresh strawberry milkshake', 119.00, 0.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-08 03:23:41', NULL),
(72, 21, 32, 'Masala Dosa', 'Crispy rice crepe with spiced potato', 99.00, 0.00, 1, NULL, 1, 0, 1, 1, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(73, 21, 32, 'Idli Sambar (4 pcs)', 'Steamed rice cakes with lentil sambar', 79.00, 0.00, 1, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(74, 21, 32, 'Medu Vada (2 pcs)', 'Crispy lentil doughnuts with chutney', 69.00, 0.00, 1, NULL, 1, 0, 1, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(75, 21, 33, 'Curd Rice', 'Comfort rice mixed with fresh curd', 89.00, 0.00, 1, NULL, 1, 0, 0, 1, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(76, 21, 33, 'Lemon Rice', 'Tangy tempered rice with peanuts', 89.00, 0.00, 1, NULL, 1, 0, 0, 0, 1, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(77, 21, 34, 'Sambar', 'Lentil and vegetable stew', 59.00, 20.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-09 08:38:01', NULL),
(78, 21, 34, 'Coconut Chutney', 'Fresh coconut chutney', 29.00, 0.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-08 03:23:41', '2026-08-08 03:23:41', NULL),
(79, 24, 35, 'Paneer Tikka', 'Char-grilled cottage cheese marinated in spices', 220.00, 0.00, 1, NULL, 1, 1, 1, 0, 0, 15, NULL, NULL, '2026-08-15 05:10:29', '2026-08-15 05:10:29', NULL),
(80, 24, 35, 'Chicken Seekh Kebab', 'Minced chicken skewers grilled in tandoor', 260.00, 0.00, 0, NULL, 1, 0, 1, 0, 0, 18, NULL, NULL, '2026-08-15 05:10:29', '2026-08-15 05:10:29', NULL),
(81, 24, 36, 'Butter Chicken', 'Classic creamy tomato-based curry', 1.00, 0.00, 0, 'uploads/restaurant_dish_photos/dish_24_1786902789_17f03c84.png', 1, 1, 1, 0, 0, 20, NULL, NULL, '2026-08-15 05:10:29', '2026-08-31 05:54:39', NULL),
(82, 24, 36, 'Dal Makhani', 'Slow-cooked black lentils in butter and cream', 210.00, 0.00, 1, 'uploads/restaurant_dish_photos/dish_24_1786902798_bce90a55.jpg', 0, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-15 05:10:29', '2026-08-31 05:54:12', NULL),
(83, 24, 37, 'Test', 'Teat', 200.00, 0.00, 1, NULL, 1, 0, 0, 0, 0, 15, NULL, NULL, '2026-08-16 08:40:37', '2026-08-20 09:09:41', NULL);

-- --------------------------------------------------------

--
-- Table structure for table `menu_item_addons`
--

CREATE TABLE `menu_item_addons` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `menu_item_id` bigint(20) UNSIGNED NOT NULL,
  `addon_group_id` bigint(20) UNSIGNED DEFAULT NULL,
  `name` varchar(50) NOT NULL,
  `price` decimal(8,2) NOT NULL DEFAULT '0.00',
  `is_active` tinyint(1) NOT NULL DEFAULT '1'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `menu_item_addons`
--

INSERT INTO `menu_item_addons` (`id`, `menu_item_id`, `addon_group_id`, `name`, `price`, `is_active`) VALUES
(1, 83, 1, 'Test', 100.00, 0),
(2, 83, 1, 'Test', 100.00, 1);

-- --------------------------------------------------------

--
-- Table structure for table `menu_item_addon_groups`
--

CREATE TABLE `menu_item_addon_groups` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `menu_item_id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(100) NOT NULL,
  `min_select` smallint(5) UNSIGNED NOT NULL DEFAULT '0',
  `max_select` smallint(5) UNSIGNED NOT NULL DEFAULT '1',
  `is_required` tinyint(1) NOT NULL DEFAULT '0',
  `sort_order` smallint(6) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `menu_item_addon_groups`
--

INSERT INTO `menu_item_addon_groups` (`id`, `menu_item_id`, `name`, `min_select`, `max_select`, `is_required`, `sort_order`, `is_active`) VALUES
(1, 83, 'Tes', 0, 1, 0, 0, 0);

-- --------------------------------------------------------

--
-- Table structure for table `menu_item_categories`
--

CREATE TABLE `menu_item_categories` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `menu_item_id` bigint(20) UNSIGNED NOT NULL,
  `food_category_id` bigint(20) UNSIGNED NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `menu_item_categories`
--

INSERT INTO `menu_item_categories` (`id`, `menu_item_id`, `food_category_id`) VALUES
(1, 5, 3),
(2, 6, 3),
(3, 7, 3),
(4, 8, 3),
(5, 9, 1),
(6, 10, 1),
(7, 11, 1),
(8, 12, 1),
(9, 13, 1),
(10, 14, 5),
(11, 15, 5),
(12, 16, 5),
(13, 17, 5),
(14, 18, 2),
(15, 19, 2),
(16, 20, 2),
(17, 21, 9),
(18, 22, 9),
(19, 23, 9),
(20, 24, 1),
(21, 25, 9),
(22, 26, 9),
(23, 27, 9),
(24, 28, 5),
(25, 29, 5),
(26, 30, 6),
(27, 31, 6),
(28, 32, 6),
(29, 33, 7),
(30, 34, 7),
(31, 35, 7),
(32, 36, 4),
(33, 37, 4),
(34, 38, 4),
(35, 39, 10),
(36, 40, 10),
(37, 41, 10),
(44, 81, 1),
(39, 82, 9);

-- --------------------------------------------------------

--
-- Table structure for table `menu_item_variants`
--

CREATE TABLE `menu_item_variants` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `menu_item_id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(50) NOT NULL,
  `price_delta` decimal(8,2) NOT NULL DEFAULT '0.00'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `notifications`
--

CREATE TABLE `notifications` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `recipient_type` enum('customer','restaurant','rider','admin') NOT NULL,
  `recipient_id` bigint(20) UNSIGNED NOT NULL,
  `title` varchar(150) NOT NULL,
  `body` text,
  `type` enum('order','promo','system','security','review','wallet','payout','account') NOT NULL DEFAULT 'system',
  `is_read` tinyint(1) NOT NULL DEFAULT '0',
  `data_json` text,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `notifications`
--

INSERT INTO `notifications` (`id`, `recipient_type`, `recipient_id`, `title`, `body`, `type`, `is_read`, `data_json`, `created_at`) VALUES
(1, 'restaurant', 24, 'New order received', 'Order QRX-AFN7QU — ₹366', 'order', 1, '{\"order_id\":36,\"screen\":\"order_detail\"}', '2026-08-20 09:13:48'),
(2, 'customer', 3, 'Order accepted', 'Your order QRX-AFN7QU was accepted — ready in about 10 min', 'order', 1, '{\"order_id\":36,\"screen\":\"order_status\"}', '2026-08-20 09:14:03'),
(3, 'customer', 3, 'Order ready', 'Your order QRX-AFN7QU is ready', 'order', 1, '{\"order_id\":36,\"screen\":\"order_status\"}', '2026-08-20 13:53:14'),
(4, 'restaurant', 24, 'New order received', 'Order QRX-GFYBC9 — ₹366', 'order', 1, '{\"order_id\":37,\"screen\":\"order_detail\"}', '2026-08-20 13:56:11'),
(5, 'customer', 3, 'Order accepted', 'Your order QRX-GFYBC9 was accepted — ready in about 15 min', 'order', 1, '{\"order_id\":37,\"screen\":\"order_status\"}', '2026-08-20 13:56:39'),
(6, 'customer', 3, 'Order ready', 'Your order QRX-GFYBC9 is ready', 'order', 1, '{\"order_id\":37,\"screen\":\"order_status\"}', '2026-08-20 14:24:06'),
(7, 'restaurant', 24, 'New order received', 'Order QRX-GCEMZU — ₹366', 'order', 1, '{\"order_id\":38,\"screen\":\"order_detail\"}', '2026-08-20 14:24:36'),
(8, 'customer', 3, 'Order accepted', 'Your order QRX-GCEMZU was accepted — ready in about 15 min', 'order', 1, '{\"order_id\":38,\"screen\":\"order_status\"}', '2026-08-20 14:24:49'),
(9, 'customer', 3, 'Order ready', 'Your order QRX-GCEMZU is ready', 'order', 1, '{\"order_id\":38,\"screen\":\"order_status\"}', '2026-08-20 14:25:43'),
(10, 'restaurant', 24, 'New order received', 'Order QRX-FB8AC8 — ₹587', 'order', 1, '{\"order_id\":39,\"screen\":\"order_detail\"}', '2026-08-20 15:42:18'),
(11, 'customer', 3, 'Order accepted', 'Your order QRX-FB8AC8 was accepted — ready in about 30 min', 'order', 1, '{\"order_id\":39,\"screen\":\"order_status\"}', '2026-08-20 15:42:32'),
(12, 'customer', 3, 'Order ready', 'Your order QRX-FB8AC8 is ready', 'order', 1, '{\"order_id\":39,\"screen\":\"order_status\"}', '2026-08-20 15:42:43'),
(13, 'restaurant', 24, 'New order received', 'Order QRX-GXDT5F — ₹366', 'order', 1, '{\"order_id\":40,\"screen\":\"order_detail\"}', '2026-08-21 02:59:25'),
(14, 'customer', 3, 'Order accepted', 'Your order QRX-GXDT5F was accepted — ready in about 15 min', 'order', 1, '{\"order_id\":40,\"screen\":\"order_status\"}', '2026-08-21 02:59:41'),
(15, 'customer', 3, 'Preparing your order', 'Your order QRX-GXDT5F is being prepared', 'order', 1, '{\"order_id\":40,\"screen\":\"order_status\"}', '2026-08-21 02:59:49'),
(16, 'customer', 3, 'Order ready', 'Your order QRX-GXDT5F is ready', 'order', 1, '{\"order_id\":40,\"screen\":\"order_status\"}', '2026-08-21 02:59:52'),
(17, 'restaurant', 24, 'New order received', 'Order QRX-9YSWUG — ₹366', 'order', 1, '{\"order_id\":41,\"screen\":\"order_detail\"}', '2026-08-21 03:11:28'),
(18, 'customer', 3, 'Order accepted', 'Your order QRX-9YSWUG was accepted — ready in about 10 min', 'order', 1, '{\"order_id\":41,\"screen\":\"order_status\"}', '2026-08-21 03:11:40'),
(19, 'customer', 3, 'Preparing your order', 'Your order QRX-9YSWUG is being prepared', 'order', 1, '{\"order_id\":41,\"screen\":\"order_status\"}', '2026-08-21 03:12:01'),
(20, 'customer', 3, 'Order ready', 'Your order QRX-9YSWUG is ready', 'order', 1, '{\"order_id\":41,\"screen\":\"order_status\"}', '2026-08-21 03:12:06'),
(21, 'restaurant', 24, 'New order received', 'Order QRX-WDBHAV — ₹587', 'order', 1, '{\"order_id\":42,\"screen\":\"order_detail\"}', '2026-08-21 09:05:35'),
(22, 'customer', 3, 'Order accepted', 'Your order QRX-WDBHAV was accepted — ready in about 30 min', 'order', 1, '{\"order_id\":42,\"screen\":\"order_status\"}', '2026-08-21 09:05:58'),
(23, 'customer', 3, 'Preparing your order', 'Your order QRX-WDBHAV is being prepared', 'order', 1, '{\"order_id\":42,\"screen\":\"order_status\"}', '2026-08-21 09:06:07'),
(24, 'customer', 3, 'Order ready', 'Your order QRX-WDBHAV is ready', 'order', 1, '{\"order_id\":42,\"screen\":\"order_status\"}', '2026-08-21 09:06:08'),
(25, 'restaurant', 24, 'New order received', 'Order QRX-JE4UNU — ₹366', 'order', 1, '{\"order_id\":43,\"screen\":\"order_detail\"}', '2026-08-21 10:03:41'),
(26, 'customer', 3, 'Order accepted', 'Your order QRX-JE4UNU was accepted — ready in about 10 min', 'order', 1, '{\"order_id\":43,\"screen\":\"order_status\"}', '2026-08-21 10:04:00'),
(27, 'customer', 3, 'Preparing your order', 'Your order QRX-JE4UNU is being prepared', 'order', 1, '{\"order_id\":43,\"screen\":\"order_status\"}', '2026-08-21 10:04:02'),
(28, 'customer', 3, 'Order ready', 'Your order QRX-JE4UNU is ready', 'order', 1, '{\"order_id\":43,\"screen\":\"order_status\"}', '2026-08-21 10:51:28'),
(29, 'restaurant', 24, 'New order received', 'Order QRX-9AT9SS — ₹366', 'order', 1, '{\"order_id\":44,\"screen\":\"order_detail\"}', '2026-08-22 04:53:40'),
(30, 'customer', 3, 'Order accepted', 'Your order QRX-9AT9SS was accepted — ready in about 30 min', 'order', 1, '{\"order_id\":44,\"screen\":\"order_status\"}', '2026-08-22 04:54:04'),
(31, 'customer', 3, 'Preparing your order', 'Your order QRX-9AT9SS is being prepared', 'order', 1, '{\"order_id\":44,\"screen\":\"order_status\"}', '2026-08-22 04:54:11'),
(32, 'customer', 3, 'Order ready', 'Your order QRX-9AT9SS is ready', 'order', 1, '{\"order_id\":44,\"screen\":\"order_status\"}', '2026-08-22 04:54:12'),
(33, 'restaurant', 24, 'New order received', 'Order QRX-48SLA2 — ₹682', 'order', 1, '{\"order_id\":45,\"screen\":\"order_detail\"}', '2026-08-23 03:59:10'),
(34, 'restaurant', 24, 'New order received', 'Order QRX-PRUPTG — ₹346', 'order', 1, '{\"order_id\":46,\"screen\":\"order_detail\"}', '2026-08-23 11:37:07'),
(35, 'customer', 3, 'Order accepted', 'Your order QRX-PRUPTG was accepted — ready in about 30 min', 'order', 1, '{\"order_id\":46,\"screen\":\"order_status\"}', '2026-08-23 11:43:03'),
(36, 'customer', 3, 'Order accepted', 'Your order QRX-48SLA2 was accepted — ready in about 30 min', 'order', 1, '{\"order_id\":45,\"screen\":\"order_status\"}', '2026-08-23 11:43:05'),
(37, 'customer', 3, 'Preparing your order', 'Your order QRX-PRUPTG is being prepared', 'order', 1, '{\"order_id\":46,\"screen\":\"order_status\"}', '2026-08-23 11:43:11'),
(38, 'customer', 3, 'Order ready', 'Your order QRX-PRUPTG is ready', 'order', 1, '{\"order_id\":46,\"screen\":\"order_status\"}', '2026-08-23 11:43:13'),
(39, 'customer', 3, 'Preparing your order', 'Your order QRX-48SLA2 is being prepared', 'order', 1, '{\"order_id\":45,\"screen\":\"order_status\"}', '2026-08-23 11:43:33'),
(40, 'customer', 3, 'Order ready', 'Your order QRX-48SLA2 is ready', 'order', 1, '{\"order_id\":45,\"screen\":\"order_status\"}', '2026-08-23 11:43:34'),
(41, 'restaurant', 24, 'New order received', 'Order QRX-2F82KM — ₹346', 'order', 1, '{\"order_id\":47,\"screen\":\"order_detail\"}', '2026-08-23 11:43:56'),
(42, 'restaurant', 24, 'New order received', 'Order QRX-KYRXVX — ₹567', 'order', 1, '{\"order_id\":48,\"screen\":\"order_detail\"}', '2026-08-23 11:44:28'),
(43, 'customer', 3, 'Order rejected', 'Your order QRX-KYRXVX was rejected: test', 'order', 1, '{\"order_id\":48,\"screen\":\"order_status\"}', '2026-08-23 11:44:42'),
(44, 'restaurant', 24, 'New order received', 'Order QRX-FTZYXG — ₹567', 'order', 1, '{\"order_id\":49,\"screen\":\"order_detail\"}', '2026-08-23 11:45:49'),
(45, 'customer', 3, 'Order rejected', 'Your order QRX-FTZYXG was rejected: t', 'order', 1, '{\"order_id\":49,\"screen\":\"order_status\"}', '2026-08-23 14:20:45'),
(46, 'restaurant', 24, 'New order received', 'Order QRX-B2BTTK — ₹346', 'order', 1, '{\"order_id\":50,\"screen\":\"order_detail\"}', '2026-08-23 14:21:00'),
(47, 'customer', 3, 'Order accepted', 'Your order QRX-B2BTTK was accepted — ready in about 30 min', 'order', 1, '{\"order_id\":50,\"screen\":\"order_status\"}', '2026-08-23 14:21:19'),
(48, 'customer', 3, 'Preparing your order', 'Your order QRX-B2BTTK is being prepared', 'order', 1, '{\"order_id\":50,\"screen\":\"order_status\"}', '2026-08-23 14:21:20'),
(49, 'customer', 3, 'Order ready', 'Your order QRX-B2BTTK is ready', 'order', 1, '{\"order_id\":50,\"screen\":\"order_status\"}', '2026-08-23 14:21:24'),
(50, 'customer', 3, 'Order accepted', 'Your order QRX-KEYXVA was accepted — ready in about 10 min', 'order', 1, '{\"order_id\":53,\"screen\":\"order_status\"}', '2026-08-23 15:04:50'),
(51, 'restaurant', 21, 'New order received', 'Order QRX-QUULMK — ₹119', 'order', 0, '{\"order_id\":54,\"screen\":\"order_detail\"}', '2026-08-23 15:09:49'),
(52, 'customer', 3, 'Order rejected', 'Your order QRX-QU4N66 was rejected: 1', 'order', 1, '{\"order_id\":51,\"screen\":\"order_status\"}', '2026-08-23 15:16:37'),
(53, 'customer', 3, 'Preparing your order', 'Your order QRX-KEYXVA is being prepared', 'order', 1, '{\"order_id\":53,\"screen\":\"order_status\"}', '2026-08-23 15:16:39'),
(54, 'customer', 3, 'Order ready', 'Your order QRX-KEYXVA is ready', 'order', 1, '{\"order_id\":53,\"screen\":\"order_status\"}', '2026-08-23 15:16:39'),
(55, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-BA4P4Q is confirmed.', 'order', 1, '{\"order_id\":56}', '2026-08-23 15:17:21'),
(56, 'restaurant', 24, 'New order received', 'Order QRX-BA4P4Q — ₹1', 'order', 1, '{\"order_id\":56,\"screen\":\"order_detail\"}', '2026-08-23 15:17:21'),
(57, 'customer', 3, 'Refund requested', 'A refund of ₹1.00 for order QRX-BA4P4Q has been requested and is under review.', 'order', 1, '{\"order_id\":56,\"refund_id\":1,\"screen\":\"order_status\"}', '2026-08-23 15:17:50'),
(58, 'customer', 3, 'Order rejected', 'Your order QRX-BA4P4Q was rejected: 1', 'order', 1, '{\"order_id\":56,\"screen\":\"order_status\"}', '2026-08-23 15:17:50'),
(59, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-FYGG48 is confirmed.', 'order', 1, '{\"order_id\":57}', '2026-08-23 16:23:36'),
(60, 'restaurant', 24, 'New order received', 'Order QRX-FYGG48 — ₹1', 'order', 1, '{\"order_id\":57,\"screen\":\"order_detail\"}', '2026-08-23 16:23:36'),
(61, 'customer', 3, 'Refund requested', 'A refund of ₹1.00 for order QRX-FYGG48 has been requested and is under review.', 'order', 1, '{\"order_id\":57,\"refund_id\":2,\"screen\":\"order_status\"}', '2026-08-24 03:43:40'),
(62, 'customer', 3, 'Order rejected', 'Your order QRX-FYGG48 was rejected: t', 'order', 1, '{\"order_id\":57,\"screen\":\"order_status\"}', '2026-08-24 03:43:40'),
(63, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-CC9J9K is confirmed.', 'order', 1, '{\"order_id\":58}', '2026-08-24 05:29:33'),
(64, 'restaurant', 24, 'New order received', 'Order QRX-CC9J9K — ₹1', 'order', 1, '{\"order_id\":58,\"screen\":\"order_detail\"}', '2026-08-24 05:29:33'),
(65, 'customer', 3, 'Order accepted', 'Your order QRX-CC9J9K was accepted — ready in about 30 min', 'order', 1, '{\"order_id\":58,\"screen\":\"order_status\"}', '2026-08-24 05:29:46'),
(66, 'customer', 3, 'Order ready', 'Your order QRX-CC9J9K is ready', 'order', 1, '{\"order_id\":58,\"screen\":\"order_status\"}', '2026-08-24 05:30:03'),
(67, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-VDLJSX is confirmed.', 'order', 1, '{\"order_id\":59}', '2026-08-25 15:42:00'),
(68, 'restaurant', 24, 'New order received', 'Order QRX-VDLJSX — ₹1', 'order', 1, '{\"order_id\":59,\"screen\":\"order_detail\"}', '2026-08-25 15:42:00'),
(69, 'customer', 3, 'Order accepted', 'Your order QRX-VDLJSX was accepted — ready in about 15 min', 'order', 1, '{\"order_id\":59,\"screen\":\"order_status\"}', '2026-08-26 04:23:39'),
(70, 'customer', 3, 'Order ready', 'Your order QRX-VDLJSX is ready', 'order', 1, '{\"order_id\":59,\"screen\":\"order_status\"}', '2026-08-26 04:23:45'),
(71, 'restaurant', 24, 'New order received', 'Order QRX-RR56QM — ₹2', 'order', 1, '{\"order_id\":60,\"screen\":\"order_detail\"}', '2026-08-26 04:30:33'),
(72, 'restaurant', 24, 'New order received', 'Order QRX-5NYUVT — ₹2', 'order', 1, '{\"order_id\":61,\"screen\":\"order_detail\"}', '2026-08-26 04:32:27'),
(73, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-ZAZM2D is confirmed.', 'order', 1, '{\"order_id\":62}', '2026-08-26 04:33:51'),
(74, 'restaurant', 24, 'New order received', 'Order QRX-ZAZM2D — ₹2', 'order', 1, '{\"order_id\":62,\"screen\":\"order_detail\"}', '2026-08-26 04:33:51'),
(75, 'customer', 3, 'Order accepted', 'Your order QRX-ZAZM2D was accepted — ready in about 30 min', 'order', 1, '{\"order_id\":62,\"screen\":\"order_status\"}', '2026-08-26 04:34:10'),
(76, 'customer', 3, 'Order ready', 'Your order QRX-ZAZM2D is ready', 'order', 1, '{\"order_id\":62,\"screen\":\"order_status\"}', '2026-08-26 04:34:21'),
(77, 'restaurant', 24, 'New order received', 'Order QRX-EGMMN4 — ₹1', 'order', 1, '{\"order_id\":63,\"screen\":\"order_detail\"}', '2026-08-26 07:02:37'),
(78, 'customer', 3, 'Order rejected', 'Your order QRX-EGMMN4 was rejected: t', 'order', 1, '{\"order_id\":63,\"screen\":\"order_status\"}', '2026-08-27 10:27:28'),
(79, 'customer', 1, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 06:20:04'),
(80, 'customer', 2, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 06:20:04'),
(81, 'customer', 3, 'Test', 'Test', 'promo', 1, NULL, '2026-08-30 06:20:04'),
(82, 'customer', 4, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 06:20:04'),
(83, 'customer', 1, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 06:26:08'),
(84, 'customer', 2, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 06:26:08'),
(85, 'customer', 3, 'Test', 'Test', 'promo', 1, NULL, '2026-08-30 06:26:08'),
(86, 'customer', 4, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 06:26:08'),
(87, 'customer', 1, 'T', '5', 'promo', 0, NULL, '2026-08-30 13:42:04'),
(88, 'customer', 2, 'T', '5', 'promo', 0, NULL, '2026-08-30 13:42:04'),
(89, 'customer', 3, 'T', '5', 'promo', 1, NULL, '2026-08-30 13:42:04'),
(90, 'customer', 4, 'T', '5', 'promo', 0, NULL, '2026-08-30 13:42:05'),
(91, 'customer', 5, 'T', '5', 'promo', 1, NULL, '2026-08-30 13:42:05'),
(92, 'customer', 1, 'T', '5', 'promo', 0, NULL, '2026-08-30 13:57:12'),
(93, 'customer', 2, 'T', '5', 'promo', 0, NULL, '2026-08-30 13:57:12'),
(94, 'customer', 3, 'T', '5', 'promo', 1, NULL, '2026-08-30 13:57:12'),
(95, 'customer', 4, 'T', '5', 'promo', 0, NULL, '2026-08-30 13:57:13'),
(96, 'customer', 5, 'T', '5', 'promo', 1, NULL, '2026-08-30 13:57:13'),
(97, 'customer', 1, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 13:57:24'),
(98, 'customer', 2, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 13:57:24'),
(99, 'customer', 3, 'Test', 'Test', 'promo', 1, NULL, '2026-08-30 13:57:24'),
(100, 'customer', 4, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 13:57:25'),
(101, 'customer', 5, 'Test', 'Test', 'promo', 1, NULL, '2026-08-30 13:57:25'),
(102, 'customer', 1, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 13:57:34'),
(103, 'customer', 2, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 13:57:34'),
(104, 'customer', 3, 'Test', 'Test', 'promo', 1, NULL, '2026-08-30 13:57:34'),
(105, 'customer', 4, 'Test', 'Test', 'promo', 0, NULL, '2026-08-30 13:57:34'),
(106, 'customer', 5, 'Test', 'Test', 'promo', 1, NULL, '2026-08-30 13:57:34'),
(107, 'customer', 3, 'Refund approved', 'Your refund request has been approved and is being processed.', 'order', 1, '{\"order_id\":56,\"refund_id\":1,\"screen\":\"order_status\"}', '2026-08-30 14:10:25'),
(108, 'customer', 1, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:10'),
(109, 'customer', 2, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:10'),
(110, 'customer', 3, 'Test', 'Test', 'promo', 1, NULL, '2026-08-31 03:41:10'),
(111, 'customer', 4, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:11'),
(112, 'customer', 5, 'Test', 'Test', 'promo', 1, NULL, '2026-08-31 03:41:11'),
(113, 'restaurant', 1, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(114, 'restaurant', 2, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(115, 'restaurant', 3, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(116, 'restaurant', 4, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(117, 'restaurant', 5, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(118, 'restaurant', 6, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(119, 'restaurant', 7, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(120, 'restaurant', 8, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(121, 'restaurant', 9, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(122, 'restaurant', 10, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(123, 'restaurant', 11, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(124, 'restaurant', 12, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(125, 'restaurant', 13, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(126, 'restaurant', 14, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(127, 'restaurant', 15, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(128, 'restaurant', 16, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(129, 'restaurant', 17, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(130, 'restaurant', 18, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(131, 'restaurant', 19, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(132, 'restaurant', 20, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(133, 'restaurant', 21, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(134, 'restaurant', 24, 'Test', 'Test', 'promo', 1, NULL, '2026-08-31 03:41:29'),
(135, 'restaurant', 25, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 03:41:29'),
(136, 'customer', 5, 'Payment received', 'Your UPI payment for order QRX-2AP6X3 is confirmed.', 'order', 1, '{\"order_id\":64}', '2026-08-31 05:55:54'),
(137, 'restaurant', 24, 'New order received', 'Order QRX-2AP6X3 — ₹1', 'order', 1, '{\"order_id\":64,\"screen\":\"order_detail\"}', '2026-08-31 05:55:56'),
(138, 'customer', 5, 'Order accepted', 'Your order QRX-2AP6X3 was accepted — ready in about 15 min', 'order', 1, '{\"order_id\":64,\"screen\":\"order_status\"}', '2026-08-31 05:56:25'),
(139, 'customer', 5, 'Order ready', 'Your order QRX-2AP6X3 is ready', 'order', 1, '{\"order_id\":64,\"screen\":\"order_status\"}', '2026-08-31 05:56:35'),
(140, 'customer', 1, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 09:17:06'),
(141, 'customer', 2, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 09:17:06'),
(142, 'customer', 3, 'Test', 'Test', 'promo', 1, NULL, '2026-08-31 09:17:06'),
(143, 'customer', 4, 'Test', 'Test', 'promo', 0, NULL, '2026-08-31 09:17:07'),
(144, 'customer', 5, 'Test', 'Test', 'promo', 1, NULL, '2026-08-31 09:17:07'),
(145, 'customer', 3, 'Rajsthan', 'Rajsthan', 'promo', 1, NULL, '2026-08-31 09:17:29'),
(146, 'customer', 4, 'Rajsthan', 'Rajsthan', 'promo', 0, NULL, '2026-08-31 09:17:30'),
(147, 'customer', 5, 'Rajsthan', 'Rajsthan', 'promo', 1, NULL, '2026-08-31 09:17:30'),
(148, 'customer', 3, 'Jodhpur', 'Jodhpur', 'promo', 1, NULL, '2026-08-31 09:17:53'),
(149, 'customer', 4, 'Jodhpur', 'Jodhpur', 'promo', 0, NULL, '2026-08-31 09:17:53'),
(150, 'customer', 5, 'Jodhpur', 'Jodhpur', 'promo', 1, NULL, '2026-08-31 09:17:53'),
(151, 'customer', 3, 'Osian', 'Osian', 'promo', 1, NULL, '2026-08-31 09:18:12'),
(152, 'customer', 4, 'Osian', 'Osian', 'promo', 0, NULL, '2026-08-31 09:18:12'),
(153, 'customer', 5, 'Osian', 'Osian', 'promo', 1, NULL, '2026-08-31 09:18:12'),
(154, 'customer', 3, 'Wallet credited', '₹1.00 added to your Anydrop Wallet (Refund for order QRX-BA4P4Q).', 'wallet', 1, '{\"txn_id\":1,\"screen\":\"wallet\"}', '2026-08-31 09:19:30'),
(155, 'customer', 3, 'Refund approved', 'Your refund request has been approved and is being processed.', 'order', 1, '{\"order_id\":57,\"refund_id\":2,\"screen\":\"order_status\"}', '2026-08-31 09:19:50'),
(156, 'customer', 3, 'Refund completed', 'Your refund of ₹1.00 for order QRX-FYGG48 has been sent.', 'order', 1, '{\"order_id\":57,\"refund_id\":2,\"screen\":\"order_status\"}', '2026-08-31 09:20:03'),
(157, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-TVQHFV is confirmed.', 'order', 1, '{\"order_id\":65}', '2026-09-06 07:54:27'),
(158, 'restaurant', 24, 'New order received', 'Order QRX-TVQHFV — ₹1', 'order', 1, '{\"order_id\":65,\"screen\":\"order_detail\"}', '2026-09-06 07:54:28'),
(159, 'customer', 3, 'Order accepted', 'Your order QRX-TVQHFV was accepted — ready in about 10 min', 'order', 1, '{\"order_id\":65,\"screen\":\"order_status\"}', '2026-09-06 07:54:34'),
(160, 'customer', 3, 'Order ready', 'Your order QRX-TVQHFV is ready', 'order', 1, '{\"order_id\":65,\"screen\":\"order_status\"}', '2026-09-06 07:54:52'),
(161, 'rider', 1, 'Documents verified', 'Your submitted documents have been verified.', 'account', 1, '{\"screen\":\"submit_documents\"}', '2026-09-08 03:40:54'),
(162, 'restaurant', 1, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(163, 'restaurant', 2, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(164, 'restaurant', 3, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(165, 'restaurant', 4, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(166, 'restaurant', 5, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(167, 'restaurant', 6, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(168, 'restaurant', 7, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(169, 'restaurant', 8, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(170, 'restaurant', 9, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(171, 'restaurant', 10, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(172, 'restaurant', 11, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(173, 'restaurant', 12, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(174, 'restaurant', 13, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(175, 'restaurant', 14, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(176, 'restaurant', 15, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(177, 'restaurant', 16, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(178, 'restaurant', 17, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(179, 'restaurant', 18, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(180, 'restaurant', 19, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(181, 'restaurant', 20, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(182, 'restaurant', 21, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:35'),
(183, 'restaurant', 24, 'Hii', 'Hii', 'promo', 1, NULL, '2026-09-08 03:41:35'),
(184, 'restaurant', 25, 'Hii', 'Hii', 'promo', 0, NULL, '2026-09-08 03:41:36'),
(185, 'restaurant', 1, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(186, 'restaurant', 2, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(187, 'restaurant', 3, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(188, 'restaurant', 4, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(189, 'restaurant', 5, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(190, 'restaurant', 6, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(191, 'restaurant', 7, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(192, 'restaurant', 8, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(193, 'restaurant', 9, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(194, 'restaurant', 10, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(195, 'restaurant', 11, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(196, 'restaurant', 12, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(197, 'restaurant', 13, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(198, 'restaurant', 14, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(199, 'restaurant', 15, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(200, 'restaurant', 16, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(201, 'restaurant', 17, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(202, 'restaurant', 18, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(203, 'restaurant', 19, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(204, 'restaurant', 20, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(205, 'restaurant', 21, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:17'),
(206, 'restaurant', 24, 'Tes', 'Test', 'promo', 1, NULL, '2026-09-08 03:42:17'),
(207, 'restaurant', 25, 'Tes', 'Test', 'promo', 0, NULL, '2026-09-08 03:42:18'),
(208, 'restaurant', 24, 'New order received', 'Order QRX-Z5D9ZS — ₹1', 'order', 1, '{\"order_id\":66,\"screen\":\"order_detail\"}', '2026-09-08 03:43:16'),
(209, 'customer', 3, 'Order accepted', 'Your order QRX-Z5D9ZS was accepted — ready in about 10 min', 'order', 1, '{\"order_id\":66,\"screen\":\"order_status\"}', '2026-09-08 03:43:22'),
(210, 'customer', 3, 'Order ready', 'Your order QRX-Z5D9ZS is ready', 'order', 1, '{\"order_id\":66,\"screen\":\"order_status\"}', '2026-09-08 03:43:25'),
(211, 'rider', 1, 'New delivery available', 'Order QRX-Z5D9ZS is ready for pickup', 'order', 1, '{\"order_id\":66,\"screen\":\"order_offer\"}', '2026-09-08 03:43:25'),
(212, 'customer', 3, 'Rider on the way', 'A delivery partner has picked up order QRX-Z5D9ZS', 'order', 1, '{\"order_id\":66,\"screen\":\"order_status\"}', '2026-09-08 03:43:38'),
(213, 'customer', 3, 'Order picked up', 'Order QRX-Z5D9ZS is on its way to you', 'order', 1, '{\"order_id\":66,\"screen\":\"order_status\"}', '2026-09-08 03:44:50'),
(214, 'customer', 3, 'Order delivered', 'Order QRX-Z5D9ZS has been delivered. Enjoy!', 'order', 1, '{\"order_id\":66,\"screen\":\"order_status\"}', '2026-09-08 03:44:58'),
(215, 'rider', 1, 'Earning posted', 'You earned ₹20.00 for order QRX-Z5D9ZS.', 'payout', 1, '{\"order_id\":66,\"screen\":\"earnings\"}', '2026-09-08 03:44:58'),
(216, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-ZUSBK2 is confirmed.', 'order', 1, '{\"order_id\":67}', '2026-09-11 04:03:15'),
(217, 'restaurant', 24, 'New order received', 'Order QRX-ZUSBK2 — ₹1', 'order', 1, '{\"order_id\":67,\"screen\":\"order_detail\"}', '2026-09-11 04:03:17'),
(218, 'customer', 3, 'Order accepted', 'Your order QRX-ZUSBK2 was accepted — ready in about 10 min', 'order', 1, '{\"order_id\":67,\"screen\":\"order_status\"}', '2026-09-11 04:03:36'),
(219, 'customer', 3, 'Order ready', 'Your order QRX-ZUSBK2 is ready', 'order', 1, '{\"order_id\":67,\"screen\":\"order_status\"}', '2026-09-11 04:03:58'),
(220, 'rider', 1, 'New delivery available', 'Order QRX-ZUSBK2 is ready for pickup', 'order', 1, '{\"order_id\":67,\"screen\":\"order_offer\"}', '2026-09-11 04:04:02'),
(221, 'customer', 3, 'Rider on the way', 'A delivery partner has picked up order QRX-ZUSBK2', 'order', 1, '{\"order_id\":67,\"screen\":\"order_status\"}', '2026-09-11 04:04:12'),
(222, 'customer', 3, 'Order picked up', 'Order QRX-ZUSBK2 is on its way to you', 'order', 1, '{\"order_id\":67,\"screen\":\"order_status\"}', '2026-09-11 04:06:33'),
(223, 'customer', 3, 'Order delivered', 'Order QRX-ZUSBK2 has been delivered. Enjoy!', 'order', 1, '{\"order_id\":67,\"screen\":\"order_status\"}', '2026-09-11 04:07:15'),
(224, 'rider', 1, 'Earning posted', 'You earned ₹20.00 for order QRX-ZUSBK2.', 'payout', 1, '{\"order_id\":67,\"screen\":\"earnings\"}', '2026-09-11 04:07:16'),
(225, 'rider', 1, 'Test', 'Test', 'promo', 1, NULL, '2026-09-11 10:21:50'),
(226, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-BGZM9S is confirmed.', 'order', 1, '{\"order_id\":68}', '2026-09-12 03:33:06'),
(227, 'restaurant', 24, 'New order received', 'Order QRX-BGZM9S — ₹1', 'order', 0, '{\"order_id\":68,\"screen\":\"order_detail\"}', '2026-09-12 03:33:13'),
(228, 'customer', 3, 'Order accepted', 'Your order QRX-BGZM9S was accepted — ready in about 15 min', 'order', 1, '{\"order_id\":68,\"screen\":\"order_status\"}', '2026-09-12 03:33:37'),
(229, 'customer', 3, 'Order ready', 'Your order QRX-BGZM9S is ready', 'order', 1, '{\"order_id\":68,\"screen\":\"order_status\"}', '2026-09-12 03:33:59'),
(230, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-LSCEJK is confirmed.', 'order', 1, '{\"order_id\":69}', '2026-09-12 03:43:31'),
(231, 'restaurant', 24, 'New order received', 'Order QRX-LSCEJK — ₹1', 'order', 0, '{\"order_id\":69,\"screen\":\"order_detail\"}', '2026-09-12 03:43:37'),
(232, 'customer', 3, 'Order accepted', 'Your order QRX-LSCEJK was accepted — ready in about 15 min', 'order', 1, '{\"order_id\":69,\"screen\":\"order_status\"}', '2026-09-12 03:44:06'),
(233, 'customer', 3, 'Order ready', 'Your order QRX-LSCEJK is ready', 'order', 1, '{\"order_id\":69,\"screen\":\"order_status\"}', '2026-09-12 03:44:21'),
(234, 'rider', 1, 'New delivery available', 'Order QRX-LSCEJK is ready for pickup', 'order', 1, '{\"order_id\":69,\"screen\":\"order_offer\"}', '2026-09-12 03:44:22'),
(235, 'customer', 3, 'Rider on the way', 'A delivery partner has picked up order QRX-LSCEJK', 'order', 1, '{\"order_id\":69,\"screen\":\"order_status\"}', '2026-09-12 03:44:49'),
(236, 'customer', 3, 'Order picked up', 'Order QRX-LSCEJK is on its way to you', 'order', 1, '{\"order_id\":69,\"screen\":\"order_status\"}', '2026-09-12 03:46:12'),
(237, 'customer', 3, 'Order delivered', 'Order QRX-LSCEJK has been delivered. Enjoy!', 'order', 1, '{\"order_id\":69,\"screen\":\"order_status\"}', '2026-09-12 03:46:40'),
(238, 'rider', 1, 'Earning posted', 'You earned ₹20.00 for order QRX-LSCEJK.', 'payout', 1, '{\"order_id\":69,\"screen\":\"earnings\"}', '2026-09-12 03:46:41'),
(239, 'customer', 3, 'Payment received', 'Your UPI payment for order QRX-JEBDCG is confirmed.', 'order', 1, '{\"order_id\":70}', '2026-09-12 03:56:50'),
(240, 'restaurant', 24, 'New order received', 'Order QRX-JEBDCG — ₹1', 'order', 0, '{\"order_id\":70,\"screen\":\"order_detail\"}', '2026-09-12 03:56:50'),
(241, 'customer', 3, 'Order accepted', 'Your order QRX-JEBDCG was accepted — ready in about 15 min', 'order', 1, '{\"order_id\":70,\"screen\":\"order_status\"}', '2026-09-12 03:57:01'),
(242, 'customer', 3, 'Wallet credited', '₹1.00 added to your Anydrop Wallet (Refund for cancelled order QRX-JEBDCG).', 'wallet', 1, '{\"txn_id\":3,\"screen\":\"wallet\"}', '2026-09-12 03:57:15');

-- --------------------------------------------------------

--
-- Table structure for table `notification_broadcasts`
--

CREATE TABLE `notification_broadcasts` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `admin_id` bigint(20) UNSIGNED NOT NULL,
  `title` varchar(150) NOT NULL,
  `body` text NOT NULL,
  `image_url` varchar(255) DEFAULT NULL,
  `link_url` varchar(255) DEFAULT NULL,
  `target_type` enum('all_customers','all_restaurants','all_riders','area_customers','area_restaurants','area_riders') NOT NULL,
  `target_area_id` bigint(20) UNSIGNED DEFAULT NULL,
  `recipient_count` int(10) UNSIGNED NOT NULL DEFAULT '0',
  `delivered_count` int(10) UNSIGNED NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `notification_broadcasts`
--

INSERT INTO `notification_broadcasts` (`id`, `admin_id`, `title`, `body`, `image_url`, `link_url`, `target_type`, `target_area_id`, `recipient_count`, `delivered_count`, `created_at`) VALUES
(1, 1, 'Test', 'Test', NULL, NULL, 'all_customers', NULL, 4, 0, '2026-08-30 06:20:04'),
(2, 1, 'Test', 'Test', NULL, NULL, 'all_customers', NULL, 4, 1, '2026-08-30 06:26:08'),
(3, 1, 'T', '5', NULL, NULL, 'all_customers', NULL, 5, 2, '2026-08-30 13:42:05'),
(4, 1, 'T', '5', NULL, NULL, 'all_customers', NULL, 5, 2, '2026-08-30 13:57:13'),
(5, 1, 'Test', 'Test', NULL, NULL, 'all_customers', NULL, 5, 2, '2026-08-30 13:57:25'),
(6, 1, 'Test', 'Test', NULL, NULL, 'all_customers', NULL, 5, 2, '2026-08-30 13:57:34'),
(7, 1, 'Test', 'Test', NULL, NULL, 'all_customers', NULL, 5, 2, '2026-08-31 03:41:11'),
(8, 1, 'Test', 'Test', NULL, NULL, 'all_restaurants', NULL, 23, 2, '2026-08-31 03:41:30'),
(9, 1, 'Test', 'Test', NULL, NULL, 'all_customers', NULL, 5, 2, '2026-08-31 09:17:08'),
(10, 1, 'Rajsthan', 'Rajsthan', NULL, NULL, 'area_customers', 14, 3, 2, '2026-08-31 09:17:30'),
(11, 1, 'Jodhpur', 'Jodhpur', NULL, NULL, 'area_customers', 15, 3, 2, '2026-08-31 09:17:54'),
(12, 1, 'Osian', 'Osian', NULL, NULL, 'area_customers', 16, 3, 2, '2026-08-31 09:18:13'),
(13, 1, 'Tinwari', 'Tinwari', NULL, NULL, 'area_customers', 19, 0, 0, '2026-08-31 09:18:41'),
(14, 1, 'Hii', 'Hii', NULL, NULL, 'area_restaurants', 15, 23, 2, '2026-09-08 03:41:37'),
(15, 1, 'Tes', 'Test', NULL, NULL, 'area_restaurants', 16, 23, 2, '2026-09-08 03:42:18'),
(16, 1, 'Test', 'Test', NULL, NULL, 'all_riders', NULL, 1, 1, '2026-09-11 10:21:51');

-- --------------------------------------------------------

--
-- Table structure for table `offer_combo_items`
--

CREATE TABLE `offer_combo_items` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `offer_id` bigint(20) UNSIGNED NOT NULL,
  `menu_item_id` bigint(20) UNSIGNED NOT NULL,
  `required_qty` int(10) UNSIGNED NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `offer_usages`
--

CREATE TABLE `offer_usages` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `offer_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `discount_amount` decimal(8,2) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `offer_usages`
--

INSERT INTO `offer_usages` (`id`, `offer_id`, `order_id`, `customer_id`, `discount_amount`, `created_at`) VALUES
(1, 3, 60, 3, 208.00, '2026-08-26 04:30:33'),
(2, 3, 61, 3, 208.00, '2026-08-26 04:32:27'),
(3, 3, 62, 3, 208.00, '2026-08-26 04:33:17');

-- --------------------------------------------------------

--
-- Table structure for table `orders`
--

CREATE TABLE `orders` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `order_code` varchar(20) NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `idempotency_key` varchar(64) DEFAULT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `rider_id` bigint(20) UNSIGNED DEFAULT NULL,
  `status` enum('pending','accepted','rejected','preparing','ready','rider_assigned','picked_up','out_for_delivery','delivered','cancelled','refunded','failed','expired') NOT NULL DEFAULT 'pending',
  `item_total` decimal(8,2) NOT NULL DEFAULT '0.00',
  `delivery_charge` decimal(8,2) NOT NULL DEFAULT '0.00',
  `platform_fee` decimal(8,2) NOT NULL DEFAULT '0.00',
  `packing_charge` decimal(8,2) NOT NULL DEFAULT '0.00',
  `tax_amount` decimal(8,2) NOT NULL DEFAULT '0.00',
  `discount_amount` decimal(8,2) NOT NULL DEFAULT '0.00',
  `grand_total` decimal(8,2) NOT NULL DEFAULT '0.00',
  `commission_amount` decimal(8,2) NOT NULL DEFAULT '0.00',
  `payment_method` enum('upi','cod','wallet') NOT NULL DEFAULT 'cod',
  `payment_status` enum('pending','paid','failed','refunded') NOT NULL DEFAULT 'pending',
  `delivery_address_id` bigint(20) UNSIGNED DEFAULT NULL,
  `delivery_instructions` text,
  `scheduled_for` datetime DEFAULT NULL,
  `coupon_id` bigint(20) UNSIGNED DEFAULT NULL,
  `offer_id` bigint(20) UNSIGNED DEFAULT NULL,
  `offer_discount_amount` decimal(8,2) NOT NULL DEFAULT '0.00',
  `free_delivery_offer_id` bigint(20) UNSIGNED DEFAULT NULL,
  `free_delivery_discount_amount` decimal(8,2) NOT NULL DEFAULT '0.00',
  `delivery_otp` varchar(6) DEFAULT NULL,
  `pickup_otp` varchar(6) DEFAULT NULL,
  `otp_verified_at` timestamp NULL DEFAULT NULL,
  `pickup_otp_verified_at` timestamp NULL DEFAULT NULL,
  `otp_attempts` tinyint(4) NOT NULL DEFAULT '0',
  `pickup_otp_attempts` tinyint(4) NOT NULL DEFAULT '0',
  `pickup_otp_last_sent_at` timestamp NULL DEFAULT NULL,
  `delivery_otp_last_sent_at` timestamp NULL DEFAULT NULL,
  `estimated_prep_minutes` smallint(6) DEFAULT NULL,
  `accepted_at` timestamp NULL DEFAULT NULL,
  `ready_at` timestamp NULL DEFAULT NULL,
  `picked_up_at` timestamp NULL DEFAULT NULL,
  `delivered_at` timestamp NULL DEFAULT NULL,
  `settlement_eligible_at` timestamp NULL DEFAULT NULL,
  `settlement_status` enum('not_applicable','pending','eligible','settled') NOT NULL DEFAULT 'not_applicable',
  `cancelled_at` timestamp NULL DEFAULT NULL,
  `cancellation_reason` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `orders`
--

INSERT INTO `orders` (`id`, `order_code`, `customer_id`, `idempotency_key`, `restaurant_id`, `rider_id`, `status`, `item_total`, `delivery_charge`, `platform_fee`, `packing_charge`, `tax_amount`, `discount_amount`, `grand_total`, `commission_amount`, `payment_method`, `payment_status`, `delivery_address_id`, `delivery_instructions`, `scheduled_for`, `coupon_id`, `offer_id`, `offer_discount_amount`, `free_delivery_offer_id`, `free_delivery_discount_amount`, `delivery_otp`, `pickup_otp`, `otp_verified_at`, `pickup_otp_verified_at`, `otp_attempts`, `pickup_otp_attempts`, `pickup_otp_last_sent_at`, `delivery_otp_last_sent_at`, `estimated_prep_minutes`, `accepted_at`, `ready_at`, `picked_up_at`, `delivered_at`, `settlement_eligible_at`, `settlement_status`, `cancelled_at`, `cancellation_reason`, `created_at`, `updated_at`) VALUES
(1, 'QRX-MG2YPJ', 3, NULL, 5, NULL, 'pending', 315.00, 25.00, 5.00, 0.00, 15.75, 0.00, 360.75, 47.25, 'upi', 'pending', NULL, 'Hji', NULL, NULL, NULL, 0.00, NULL, 0.00, '8755', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-05 02:55:37', '2026-08-05 02:55:37'),
(2, 'QRX-U73GXB', 3, NULL, 4, NULL, 'pending', 299.00, 25.00, 5.00, 0.00, 14.95, 0.00, 343.95, 44.85, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-06 09:06:15', '2026-08-06 09:06:15'),
(3, 'QRX-AAVLDM', 3, NULL, 14, NULL, 'cancelled', 248.00, 25.00, 5.00, 0.00, 12.40, 0.00, 290.40, 37.20, 'upi', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '4203', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-06 09:28:25', 'Cancelled by customer', '2026-08-06 09:28:22', '2026-08-06 09:28:25'),
(4, 'QRX-4FA3JY', 3, NULL, 14, NULL, 'pending', 129.00, 25.00, 5.00, 0.00, 4.95, 30.00, 133.95, 19.35, 'cod', 'pending', NULL, NULL, NULL, 5, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-07 10:48:04', '2026-08-07 10:48:04'),
(5, 'QRX-HNUKDU', 3, NULL, 11, NULL, 'pending', 99.00, 25.00, 5.00, 0.00, 4.95, 0.00, 133.95, 14.85, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-07 12:20:01', '2026-08-07 12:20:01'),
(6, 'QRX-8YLNCU', 3, NULL, 14, NULL, 'cancelled', 814.00, 25.00, 5.00, 0.00, 40.70, 0.00, 884.70, 122.10, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-07 13:13:55', 'Cancelled by customer', '2026-08-07 13:13:53', '2026-08-07 13:13:55'),
(7, 'QRX-EX7Z3X', 3, NULL, 14, NULL, 'cancelled', 318.00, 25.00, 5.00, 0.00, 15.90, 0.00, 363.90, 47.70, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-07 17:38:06', 'Cancelled by customer', '2026-08-07 17:38:03', '2026-08-07 17:38:06'),
(8, 'QRX-XEJVKB', 3, NULL, 11, NULL, 'pending', 178.00, 25.00, 5.00, 0.00, 8.90, 0.00, 216.90, 26.70, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-07 17:54:11', '2026-08-07 17:54:11'),
(9, 'QRX-76ZPZF', 3, NULL, 14, NULL, 'pending', 407.00, 25.00, 5.00, 0.00, 17.85, 50.00, 404.85, 61.05, 'cod', 'pending', NULL, NULL, NULL, 3, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-07 18:05:03', '2026-08-07 18:05:03'),
(10, 'QRX-5WZFF4', 3, NULL, 13, NULL, 'pending', 368.00, 25.00, 5.00, 0.00, 18.40, 0.00, 416.40, 55.20, 'upi', 'pending', NULL, 'Susndjdn', NULL, NULL, NULL, 0.00, NULL, 0.00, '4305', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-08 15:31:12', '2026-08-08 15:31:12'),
(11, 'QRX-MAR8Z8', 4, NULL, 11, NULL, 'pending', 237.00, 25.00, 5.00, 0.00, 9.35, 50.00, 226.35, 35.55, 'cod', 'pending', 4, NULL, NULL, 3, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-10 03:11:03', '2026-08-10 03:11:03'),
(12, 'QRX-SP6D3J', 4, NULL, 21, NULL, 'pending', 79.00, 25.00, 5.00, 0.00, 1.45, 50.00, 60.45, 11.85, 'cod', 'pending', 4, NULL, NULL, 3, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-10 06:25:01', '2026-08-10 06:25:01'),
(13, 'QRX-P4C6RW', 4, NULL, 16, NULL, 'pending', 203.00, 25.00, 5.00, 0.00, 7.65, 50.00, 190.65, 30.45, 'cod', 'pending', 4, NULL, NULL, 3, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-10 06:27:11', '2026-08-10 06:27:11'),
(14, 'QRX-DQQH7D', 4, NULL, 16, NULL, 'pending', 87.00, 25.00, 5.00, 0.00, 1.85, 50.00, 68.85, 13.05, 'cod', 'pending', 4, NULL, NULL, 3, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-10 06:41:08', '2026-08-10 06:41:08'),
(15, 'QRX-AS5HQQ', 3, NULL, 21, NULL, 'pending', 277.00, 25.00, 5.00, 0.00, 13.85, 0.00, 320.85, 41.55, 'cod', 'pending', NULL, NULL, '2026-08-13 11:00:00', NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-13 03:45:03', '2026-08-13 03:45:03'),
(16, 'QRX-Z9BLWG', 3, NULL, 7, NULL, 'cancelled', 208.00, 25.00, 5.00, 0.00, 10.40, 0.00, 248.40, 31.20, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-13 04:43:20', 'Cancelled by customer', '2026-08-13 04:43:17', '2026-08-13 04:43:20'),
(17, 'QRX-LL6P7X', 3, NULL, 16, NULL, 'pending', 89.00, 25.00, 5.00, 0.00, 4.45, 0.00, 123.45, 13.35, 'cod', 'pending', NULL, NULL, '2026-08-13 17:30:00', NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-13 04:44:45', '2026-08-13 04:44:45'),
(18, 'QRX-TTFTRZ', 3, NULL, 14, NULL, 'pending', 278.00, 25.00, 5.00, 0.00, 13.90, 0.00, 321.90, 41.70, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-14 02:18:32', '2026-08-14 02:18:32'),
(19, 'QRX-9U5X9B', 3, 'def7549f-7b7a-4a09-9673-caa142db1851', 10, NULL, 'pending', 567.00, 25.00, 5.00, 0.00, 28.35, 0.00, 625.35, 85.05, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-14 08:56:25', '2026-08-14 08:56:25'),
(20, 'QRX-USUDPV', 3, '85411268-273c-4692-95ca-62a7c390c1a8', 24, NULL, 'ready', 440.00, 25.00, 5.00, 0.00, 22.00, 0.00, 492.00, 66.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 20, '2026-08-16 08:43:30', '2026-08-16 08:43:57', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-16 08:43:06', '2026-08-16 08:43:57'),
(21, 'QRX-AW9VAP', 3, '97c5e3db-fb37-4dd5-b996-d9677f4cf27f', 24, NULL, 'ready', 530.00, 25.00, 5.00, 0.00, 21.50, 100.00, 481.50, 79.50, 'cod', 'pending', NULL, NULL, NULL, 4, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 15, '2026-08-18 03:12:06', '2026-08-18 03:12:09', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 03:11:40', '2026-08-18 03:12:09'),
(22, 'QRX-D6JGTW', 3, '73fe8aea-b88b-4371-a140-dd303cbe0c4f', 24, NULL, 'rejected', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'upi', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '1810', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-18 08:39:01', 'nothing', '2026-08-18 03:16:08', '2026-08-18 08:39:01'),
(23, 'QRX-AD55SV', 3, '67c5ef74-52c1-43e9-b726-0c3279fd69b4', 4, NULL, 'pending', 2691.00, 25.00, 5.00, 0.00, 134.55, 0.00, 2855.55, 403.65, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 07:27:27', '2026-08-18 07:27:27'),
(24, 'QRX-8GVTG9', 3, 'f264569e-fa31-4589-a790-5d53e5097f53', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'upi', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '5582', NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-08-18 08:40:21', '2026-08-18 08:40:22', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 08:40:08', '2026-08-18 08:40:22'),
(25, 'QRX-KRYTA7', 3, 'fa7c500a-5f1f-43d8-b52c-d5e60058ef69', 24, NULL, 'ready', 210.00, 25.00, 5.00, 0.00, 10.50, 0.00, 250.50, 31.50, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 15, '2026-08-18 09:02:09', '2026-08-18 09:02:10', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 08:40:37', '2026-08-18 09:02:10'),
(26, 'QRX-SG859X', 3, '8e098521-3611-4ae7-a59d-e48177ca3f45', 24, NULL, 'rejected', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-18 09:26:04', 'no', '2026-08-18 09:02:54', '2026-08-18 09:26:04'),
(27, 'QRX-HGU488', 3, 'd8ebbd33-79ac-438b-980a-fdad4e17a936', 24, NULL, 'ready', 210.00, 25.00, 5.00, 0.00, 10.50, 0.00, 250.50, 31.50, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-18 09:27:11', '2026-08-18 09:48:48', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 09:26:54', '2026-08-18 09:48:48'),
(28, 'QRX-D4CFL7', 3, 'a441f7d0-160d-4491-81da-819bb91d6f3d', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-08-18 09:48:40', '2026-08-18 09:48:54', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 09:43:08', '2026-08-18 09:48:54'),
(29, 'QRX-R8HPCV', 3, '2b3a3d1d-c5be-49e6-b164-113dc4828e1f', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-08-18 09:48:43', '2026-08-18 09:48:57', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 09:45:50', '2026-08-18 09:48:57'),
(30, 'QRX-M73DL8', 3, 'f5a6d18c-b191-4ec7-8efb-dba0e38dc8b5', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-18 10:09:22', '2026-08-18 10:09:24', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 09:58:48', '2026-08-18 10:09:24'),
(31, 'QRX-3VZ3S7', 3, '9941b496-abbe-4520-afb7-c140182033a7', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-18 10:09:20', '2026-08-18 10:09:25', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 10:07:59', '2026-08-18 10:09:25'),
(32, 'QRX-XKYPAH', 3, '42ae1c79-fafc-496a-87c8-294555103bf2', 24, NULL, 'rejected', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-18 10:09:15', 't', '2026-08-18 10:08:50', '2026-08-18 10:09:15'),
(33, 'QRX-ST5LVY', 3, '9e596563-c0e2-4c75-8259-b3c83230ebd4', 24, NULL, 'ready', 200.00, 25.00, 5.00, 0.00, 9.00, 20.00, 219.00, 30.00, 'cod', 'pending', NULL, NULL, NULL, 7, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-08-18 11:39:53', '2026-08-18 11:39:55', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 11:25:43', '2026-08-18 11:39:55'),
(34, 'QRX-62RWYD', 3, 'eae0a0a0-3a3a-4376-b8f0-5da18796b226', 24, NULL, 'ready', 620.00, 25.00, 5.00, 0.00, 31.00, 0.00, 681.00, 93.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-18 11:41:28', '2026-08-18 11:41:43', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-18 11:41:17', '2026-08-18 11:41:43'),
(35, 'QRX-8V7E7K', 3, 'a2c995fe-059d-46fb-9c64-61b89d30d0d9', 24, NULL, 'cancelled', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'upi', 'pending', NULL, NULL, '2026-08-19 18:00:00', NULL, NULL, 0.00, NULL, 0.00, '8302', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-19 11:52:46', 'Cancelled by customer', '2026-08-19 11:52:35', '2026-08-19 11:52:46'),
(36, 'QRX-AFN7QU', 3, '37d24784-222e-44fe-bd7f-b66b975ebce9', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-08-20 09:14:03', '2026-08-20 13:53:14', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-20 09:13:48', '2026-08-20 13:53:14'),
(37, 'QRX-GFYBC9', 3, '06bb13e5-1586-4c9c-8fd4-186ae4ee5732', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 15, '2026-08-20 13:56:39', '2026-08-20 14:24:06', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-20 13:56:11', '2026-08-20 14:24:06'),
(38, 'QRX-GCEMZU', 3, '9fa275ab-f907-4387-8b07-7ef9409d8bfa', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 15, '2026-08-20 14:24:49', '2026-08-20 14:25:43', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-20 14:24:36', '2026-08-20 14:25:43'),
(39, 'QRX-FB8AC8', 3, '7f79f727-6308-4209-a255-f462fba39867', 24, NULL, 'ready', 530.00, 25.00, 5.00, 0.00, 26.50, 0.00, 586.50, 79.50, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-20 15:42:32', '2026-08-20 15:42:43', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-20 15:42:18', '2026-08-20 15:42:43'),
(40, 'QRX-GXDT5F', 3, '2752409a-02df-4609-acd9-d61963b0da62', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 15, '2026-08-21 02:59:41', '2026-08-21 02:59:52', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-21 02:59:25', '2026-08-21 02:59:52'),
(41, 'QRX-9YSWUG', 3, '66b50b55-3aa7-4afe-b54b-4a2efb409742', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-08-21 03:11:40', '2026-08-21 03:12:06', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-21 03:11:28', '2026-08-21 03:12:06'),
(42, 'QRX-WDBHAV', 3, '565cd676-1061-4cab-851e-882823258a9d', 24, NULL, 'ready', 530.00, 25.00, 5.00, 0.00, 26.50, 0.00, 586.50, 79.50, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-21 09:05:58', '2026-08-21 09:06:08', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-21 09:05:35', '2026-08-21 09:06:08'),
(43, 'QRX-JE4UNU', 3, '6c196071-126b-4afe-b821-3f5c11580aca', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-08-21 10:04:00', '2026-08-21 10:51:28', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-21 10:03:41', '2026-08-21 10:51:28'),
(44, 'QRX-9AT9SS', 3, '07c54f46-b3d1-46da-9331-7922f77456bc', 24, NULL, 'ready', 320.00, 25.00, 5.00, 0.00, 16.00, 0.00, 366.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-22 04:54:04', '2026-08-22 04:54:12', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-22 04:53:40', '2026-08-22 04:54:12'),
(45, 'QRX-48SLA2', 3, 'bb9253c2-8387-425f-b75e-79f443b7a3af', 24, NULL, 'ready', 640.00, 5.00, 5.00, 0.00, 32.00, 0.00, 682.00, 96.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-23 11:43:05', '2026-08-23 11:43:34', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-23 03:59:10', '2026-08-23 11:43:34'),
(46, 'QRX-PRUPTG', 3, '40574d06-182a-4be8-b9de-ebbfcc53c615', 24, NULL, 'ready', 320.00, 5.00, 5.00, 0.00, 16.00, 0.00, 346.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-23 11:43:02', '2026-08-23 11:43:13', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-23 11:37:07', '2026-08-23 11:43:13'),
(47, 'QRX-2F82KM', 3, 'cfb1fe4f-4270-4e0f-a7a6-3183f49b9c12', 24, NULL, 'cancelled', 320.00, 5.00, 5.00, 0.00, 16.00, 0.00, 346.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-23 11:44:09', 'Cancelled by customer', '2026-08-23 11:43:56', '2026-08-23 11:44:09'),
(48, 'QRX-KYRXVX', 3, '4b67da57-9acc-4fe7-9fa2-aeff9d533599', 24, NULL, 'rejected', 530.00, 5.00, 5.00, 0.00, 26.50, 0.00, 566.50, 79.50, 'upi', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '1008', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-23 11:44:42', 'test', '2026-08-23 11:44:28', '2026-08-23 11:44:42'),
(49, 'QRX-FTZYXG', 3, 'cb0999c7-f3b6-42b9-ba39-af881c86e34a', 24, NULL, 'rejected', 530.00, 5.00, 5.00, 0.00, 26.50, 0.00, 566.50, 79.50, 'upi', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '3987', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-23 14:20:45', 't', '2026-08-23 11:45:49', '2026-08-23 14:20:45'),
(50, 'QRX-B2BTTK', 3, '6c5f5830-6d85-49b9-8ef4-e58f35976347', 24, NULL, 'ready', 320.00, 5.00, 5.00, 0.00, 16.00, 0.00, 346.00, 48.00, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-23 14:21:19', '2026-08-23 14:21:24', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-23 14:21:00', '2026-08-23 14:21:24'),
(51, 'QRX-QU4N66', 3, '2440bf25-14a7-40c4-b48e-527e6c2a286a', 24, NULL, 'rejected', 211.00, 5.00, 5.00, 0.00, 10.55, 0.00, 231.55, 31.65, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '4791', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-23 15:16:37', '1', '2026-08-23 14:28:08', '2026-08-23 15:16:37'),
(52, 'QRX-THLJFR', 3, '0696a590-7d1a-4568-958f-30f9eeae2fb5', 24, NULL, 'pending', 211.00, 5.00, 5.00, 0.00, 10.55, 0.00, 231.55, 31.65, 'upi', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '9339', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-23 14:31:21', '2026-08-23 14:31:21'),
(53, 'QRX-KEYXVA', 3, 'e47e9a15-62ad-4e8d-8480-6d8212cc946d', 24, NULL, 'ready', 211.00, 5.00, 5.00, 0.00, 10.55, 0.00, 231.55, 31.65, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '5471', NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-08-23 15:04:50', '2026-08-23 15:16:39', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-23 15:04:22', '2026-08-23 15:16:39'),
(54, 'QRX-QUULMK', 3, '0d7945a3-5d59-4a90-adb7-9a4d29b5bafb', 21, NULL, 'cancelled', 99.00, 10.00, 5.00, 0.00, 4.95, 0.00, 118.95, 14.85, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-23 15:09:52', 'Cancelled by customer', '2026-08-23 15:09:49', '2026-08-23 15:09:52'),
(55, 'QRX-T2K3UP', 3, 'a20996a2-8563-40ae-b18f-156c436f6bb3', 24, NULL, 'cancelled', 210.00, 5.00, 5.00, 0.00, 10.50, 0.00, 230.50, 31.50, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '9130', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-23 15:10:16', 'Cancelled by customer', '2026-08-23 15:10:06', '2026-08-23 15:10:16'),
(56, 'QRX-BA4P4Q', 3, '377984b2-4af0-4062-bf3d-445f1d41638a', 24, NULL, 'rejected', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'refunded', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '9395', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-23 15:17:50', '1', '2026-08-23 15:16:17', '2026-08-31 09:19:32'),
(57, 'QRX-FYGG48', 3, 'b9a7f0f2-404a-478d-a61f-f4fdce0335a7', 24, NULL, 'rejected', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'refunded', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '4195', NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-24 03:43:40', 't', '2026-08-23 16:23:11', '2026-08-31 09:20:03'),
(58, 'QRX-CC9J9K', 3, 'f6421908-46dd-43ae-801f-929c42b0528d', 24, NULL, 'ready', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'paid', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '6102', NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-24 05:29:46', '2026-08-24 05:30:03', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-24 05:28:57', '2026-08-24 05:30:03'),
(59, 'QRX-VDLJSX', 3, '61771d84-7bff-4cfd-9d99-291782fb021f', 24, NULL, 'ready', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'paid', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '5633', NULL, NULL, NULL, 0, 0, NULL, NULL, 15, '2026-08-26 04:23:39', '2026-08-26 04:23:45', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-25 15:41:16', '2026-08-26 04:23:45'),
(60, 'QRX-RR56QM', 3, 'e6010d63-36e5-463c-9fe2-900734ac02ac', 24, NULL, 'cancelled', 210.00, 0.00, 0.00, 0.00, 0.00, 0.00, 2.00, 31.50, 'cod', 'pending', NULL, NULL, NULL, NULL, 3, 208.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-26 04:30:36', 'Cancelled by customer', '2026-08-26 04:30:33', '2026-08-26 04:30:36'),
(61, 'QRX-5NYUVT', 3, '5518a765-62b2-433d-afdf-05db579f2c3c', 24, NULL, 'cancelled', 210.00, 0.00, 0.00, 0.00, 0.00, 0.00, 2.00, 31.50, 'cod', 'pending', NULL, NULL, NULL, NULL, 3, 208.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-26 04:32:29', 'Cancelled by customer', '2026-08-26 04:32:27', '2026-08-26 04:32:29'),
(62, 'QRX-ZAZM2D', 3, '669471b0-2f75-4878-bac7-53096ac3145b', 24, NULL, 'ready', 210.00, 0.00, 0.00, 0.00, 0.00, 0.00, 2.00, 31.50, 'upi', 'paid', NULL, NULL, NULL, NULL, 3, 208.00, NULL, 0.00, '1867', NULL, NULL, NULL, 0, 0, NULL, NULL, 30, '2026-08-26 04:34:10', '2026-08-26 04:34:21', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-26 04:33:17', '2026-08-26 04:34:21'),
(63, 'QRX-EGMMN4', 3, 'e966d61e-095c-418c-9c3c-fe9c8ea050f9', 24, NULL, 'rejected', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'cod', 'pending', NULL, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'not_applicable', '2026-08-27 10:27:28', 't', '2026-08-26 07:02:37', '2026-08-27 10:27:28'),
(64, 'QRX-2AP6X3', 5, 'c51ca159-d04f-4934-ac7b-33611935f793', 24, NULL, 'ready', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'paid', 7, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '530246', NULL, NULL, NULL, 0, 0, NULL, NULL, 15, '2026-08-31 05:56:25', '2026-08-31 05:56:35', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-08-31 05:55:09', '2026-08-31 05:56:35'),
(65, 'QRX-TVQHFV', 3, 'bbc428b2-25de-45c8-8640-56273efbfff1', 24, NULL, 'ready', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'paid', 8, 'Test', NULL, NULL, NULL, 0.00, NULL, 0.00, '625575', NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-09-06 07:54:34', '2026-09-06 07:54:52', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-09-06 07:53:46', '2026-09-06 07:54:52'),
(66, 'QRX-Z5D9ZS', 3, '6b35d109-b493-4549-946c-76f8b4d61062', 24, 1, 'delivered', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'wallet', 'paid', 8, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, NULL, NULL, NULL, NULL, 0, 0, NULL, NULL, 10, '2026-09-08 03:43:22', '2026-09-08 03:43:25', '2026-09-08 03:44:50', '2026-09-08 03:44:58', '2026-09-09 03:44:58', 'eligible', NULL, NULL, '2026-09-08 03:43:16', '2026-09-11 03:54:47'),
(67, 'QRX-ZUSBK2', 3, 'e11e96a2-8a41-47ba-b1e2-0e4e3386d044', 24, 1, 'delivered', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'paid', 8, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '655992', NULL, '2026-09-11 04:07:15', NULL, 1, 0, NULL, NULL, 10, '2026-09-11 04:03:36', '2026-09-11 04:03:58', '2026-09-11 04:06:33', '2026-09-11 04:07:15', '2026-09-12 04:07:15', 'pending', NULL, NULL, '2026-09-11 04:02:20', '2026-09-11 04:07:15'),
(68, 'QRX-BGZM9S', 3, 'b53d8b2d-e206-4aaf-9f87-4e82ace37cf7', 24, NULL, 'ready', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'paid', 8, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '329307', '873566', NULL, NULL, 0, 0, NULL, NULL, 15, '2026-09-12 03:33:37', '2026-09-12 03:33:59', NULL, NULL, NULL, 'not_applicable', NULL, NULL, '2026-09-12 03:32:34', '2026-09-12 03:33:59'),
(69, 'QRX-LSCEJK', 3, '92f1aa96-b256-49d8-a628-f86ba40198b7', 24, 1, 'delivered', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'paid', 8, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '378573', '685507', '2026-09-12 03:46:40', '2026-09-12 03:46:12', 0, 0, NULL, NULL, 15, '2026-09-12 03:44:06', '2026-09-12 03:44:21', '2026-09-12 03:46:12', '2026-09-12 03:46:40', '2026-09-13 03:46:40', 'pending', NULL, NULL, '2026-09-12 03:42:52', '2026-09-12 03:46:40'),
(70, 'QRX-JEBDCG', 3, '61a4305e-616f-4eab-af69-32ddf7327c6f', 24, NULL, 'cancelled', 1.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.00, 0.15, 'upi', 'refunded', 8, NULL, NULL, NULL, NULL, 0.00, NULL, 0.00, '533877', '988066', NULL, NULL, 0, 0, NULL, NULL, 15, '2026-09-12 03:57:01', NULL, NULL, NULL, NULL, 'not_applicable', '2026-09-12 03:57:15', 'Cancelled by customer', '2026-09-12 03:56:19', '2026-09-12 03:57:16');

-- --------------------------------------------------------

--
-- Table structure for table `order_items`
--

CREATE TABLE `order_items` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED NOT NULL,
  `menu_item_id` bigint(20) UNSIGNED DEFAULT NULL,
  `item_name_snapshot` varchar(150) NOT NULL,
  `variant_name` varchar(50) DEFAULT NULL,
  `quantity` smallint(6) NOT NULL DEFAULT '1',
  `unit_price` decimal(8,2) NOT NULL,
  `addons_json` text,
  `special_instructions` text,
  `subtotal` decimal(8,2) NOT NULL,
  `commission_percent` decimal(5,2) DEFAULT NULL,
  `commission_amount` decimal(8,2) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `order_items`
--

INSERT INTO `order_items` (`id`, `order_id`, `menu_item_id`, `item_name_snapshot`, `variant_name`, `quantity`, `unit_price`, `addons_json`, `special_instructions`, `subtotal`, `commission_percent`, `commission_amount`) VALUES
(1, 1, 15, 'Deluxe Veg Thali', NULL, 1, 179.00, '[]', NULL, 179.00, NULL, NULL),
(2, 1, 14, 'Shahi Paneer Kebab', NULL, 1, 136.00, '[]', NULL, 136.00, NULL, NULL),
(3, 2, 11, 'Cheese Burst Pizza', NULL, 1, 299.00, '[]', NULL, 299.00, NULL, NULL),
(4, 3, 33, 'Chocolate Truffle Cake Slice', NULL, 1, 129.00, '[]', NULL, 129.00, NULL, NULL),
(5, 3, 35, 'Red Velvet Pastry', NULL, 1, 119.00, '[]', NULL, 119.00, NULL, NULL),
(6, 4, 33, 'Chocolate Truffle Cake Slice', NULL, 1, 129.00, '[]', NULL, 129.00, NULL, NULL),
(7, 5, 25, 'Masala Dosa', NULL, 1, 99.00, '[]', NULL, 99.00, NULL, NULL),
(8, 6, 34, 'Tiramisu', NULL, 2, 159.00, '[]', NULL, 318.00, NULL, NULL),
(9, 6, 33, 'Chocolate Truffle Cake Slice', NULL, 2, 129.00, '[]', NULL, 258.00, NULL, NULL),
(10, 6, 35, 'Red Velvet Pastry', NULL, 2, 119.00, '[]', NULL, 238.00, NULL, NULL),
(11, 7, 34, 'Tiramisu', NULL, 2, 159.00, '[]', NULL, 318.00, NULL, NULL),
(12, 8, 26, 'Idli Sambar (4 pcs)', NULL, 1, 79.00, '[]', NULL, 79.00, NULL, NULL),
(13, 8, 25, 'Masala Dosa', NULL, 1, 99.00, '[]', NULL, 99.00, NULL, NULL),
(14, 9, 33, 'Chocolate Truffle Cake Slice', NULL, 1, 129.00, '[]', NULL, 129.00, NULL, NULL),
(15, 9, 35, 'Red Velvet Pastry', NULL, 1, 119.00, '[]', NULL, 119.00, NULL, NULL),
(16, 9, 34, 'Tiramisu', NULL, 1, 159.00, '[]', NULL, 159.00, NULL, NULL),
(17, 10, 32, 'Veg Manchurian', NULL, 1, 189.00, '[]', NULL, 189.00, NULL, NULL),
(18, 10, 30, 'Veg Hakka Noodles', NULL, 1, 179.00, '[]', NULL, 179.00, NULL, NULL),
(19, 11, 26, 'Idli Sambar (4 pcs)', NULL, 3, 79.00, '[]', NULL, 237.00, NULL, NULL),
(20, 12, 73, 'Idli Sambar (4 pcs)', NULL, 1, 79.00, '[]', NULL, 79.00, NULL, NULL),
(21, 13, 39, 'Masala Chai', NULL, 7, 29.00, '[]', NULL, 203.00, NULL, NULL),
(22, 14, 39, 'Masala Chai', NULL, 3, 29.00, '[]', NULL, 87.00, NULL, NULL),
(23, 15, 73, 'Idli Sambar (4 pcs)', NULL, 1, 79.00, '[]', NULL, 79.00, NULL, NULL),
(24, 15, 72, 'Masala Dosa', NULL, 2, 99.00, '[]', NULL, 198.00, NULL, NULL),
(25, 16, 20, 'Cheese Corn Roll', NULL, 1, 109.00, '[]', NULL, 109.00, NULL, NULL),
(26, 16, 18, 'Paneer Roll', NULL, 1, 99.00, '[]', NULL, 99.00, NULL, NULL),
(27, 17, 40, 'Cold Coffee', NULL, 1, 89.00, '[]', NULL, 89.00, NULL, NULL),
(28, 18, 35, 'Red Velvet Pastry', NULL, 1, 119.00, '[]', NULL, 119.00, NULL, NULL),
(29, 18, 34, 'Tiramisu', NULL, 1, 159.00, '[]', NULL, 159.00, NULL, NULL),
(30, 19, 24, 'Veggie Delight Pizza', NULL, 3, 189.00, '[]', NULL, 567.00, NULL, NULL),
(31, 20, 79, 'Paneer Tikka', NULL, 2, 220.00, '[]', NULL, 440.00, NULL, NULL),
(32, 21, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(33, 21, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, NULL, NULL),
(34, 22, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(35, 23, 11, 'Cheese Burst Pizza', NULL, 9, 299.00, '[]', NULL, 2691.00, NULL, NULL),
(36, 24, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(37, 25, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, NULL, NULL),
(38, 26, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(39, 27, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, NULL, NULL),
(40, 28, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(41, 29, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(42, 30, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(43, 31, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(44, 32, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(45, 33, 83, 'Test', NULL, 1, 200.00, '[]', NULL, 200.00, NULL, NULL),
(46, 34, 83, 'Test', NULL, 1, 200.00, '[]', NULL, 200.00, NULL, NULL),
(47, 34, 82, 'Dal Makhani', NULL, 2, 210.00, '[]', NULL, 420.00, NULL, NULL),
(48, 35, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(49, 36, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(50, 37, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(51, 38, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(52, 39, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(53, 39, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, NULL, NULL),
(54, 40, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(55, 41, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(56, 42, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(57, 42, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, NULL, NULL),
(58, 43, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(59, 44, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, NULL, NULL),
(60, 45, 81, 'Butter Chicken', NULL, 2, 320.00, '[]', NULL, 640.00, 15.00, 96.00),
(61, 46, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, 15.00, 48.00),
(62, 47, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, 15.00, 48.00),
(63, 48, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, 15.00, 48.00),
(64, 48, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, 15.00, 31.50),
(65, 49, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, 15.00, 48.00),
(66, 49, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, 15.00, 31.50),
(67, 50, 81, 'Butter Chicken', NULL, 1, 320.00, '[]', NULL, 320.00, 15.00, 48.00),
(68, 51, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(69, 51, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, 15.00, 31.50),
(70, 52, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(71, 52, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, 15.00, 31.50),
(72, 53, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(73, 53, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, 15.00, 31.50),
(74, 54, 72, 'Masala Dosa', NULL, 1, 99.00, '[]', NULL, 99.00, 15.00, 14.85),
(75, 55, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, 15.00, 31.50),
(76, 56, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(77, 57, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(78, 58, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(79, 59, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(80, 60, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, 15.00, 31.50),
(81, 61, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, 15.00, 31.50),
(82, 62, 82, 'Dal Makhani', NULL, 1, 210.00, '[]', NULL, 210.00, 15.00, 31.50),
(83, 63, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(84, 64, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(85, 65, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(86, 66, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(87, 67, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(88, 68, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(89, 69, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15),
(90, 70, 81, 'Butter Chicken', NULL, 1, 1.00, '[]', NULL, 1.00, 15.00, 0.15);

-- --------------------------------------------------------

--
-- Table structure for table `order_status_history`
--

CREATE TABLE `order_status_history` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED NOT NULL,
  `status` varchar(30) NOT NULL,
  `changed_by_type` enum('system','restaurant','rider','admin','customer') NOT NULL,
  `changed_by_id` bigint(20) UNSIGNED DEFAULT NULL,
  `note` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `order_status_history`
--

INSERT INTO `order_status_history` (`id`, `order_id`, `status`, `changed_by_type`, `changed_by_id`, `note`, `created_at`) VALUES
(1, 1, 'pending', 'customer', 3, 'Order placed', '2026-08-05 02:55:37'),
(2, 2, 'pending', 'customer', 3, 'Order placed', '2026-08-06 09:06:15'),
(3, 3, 'pending', 'customer', 3, 'Order placed', '2026-08-06 09:28:22'),
(4, 3, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-06 09:28:25'),
(5, 4, 'pending', 'customer', 3, 'Order placed', '2026-08-07 10:48:04'),
(6, 5, 'pending', 'customer', 3, 'Order placed', '2026-08-07 12:20:01'),
(7, 6, 'pending', 'customer', 3, 'Order placed', '2026-08-07 13:13:53'),
(8, 6, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-07 13:13:55'),
(9, 7, 'pending', 'customer', 3, 'Order placed', '2026-08-07 17:38:03'),
(10, 7, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-07 17:38:06'),
(11, 8, 'pending', 'customer', 3, 'Order placed', '2026-08-07 17:54:11'),
(12, 9, 'pending', 'customer', 3, 'Order placed', '2026-08-07 18:05:03'),
(13, 10, 'pending', 'customer', 3, 'Order placed', '2026-08-08 15:31:12'),
(14, 11, 'pending', 'customer', 4, 'Order placed', '2026-08-10 03:11:03'),
(15, 12, 'pending', 'customer', 4, 'Order placed', '2026-08-10 06:25:01'),
(16, 13, 'pending', 'customer', 4, 'Order placed', '2026-08-10 06:27:11'),
(17, 14, 'pending', 'customer', 4, 'Order placed', '2026-08-10 06:41:08'),
(18, 15, 'pending', 'customer', 3, 'Order placed', '2026-08-13 03:45:03'),
(19, 16, 'pending', 'customer', 3, 'Order placed', '2026-08-13 04:43:17'),
(20, 16, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-13 04:43:20'),
(21, 17, 'pending', 'customer', 3, 'Order placed', '2026-08-13 04:44:45'),
(22, 18, 'pending', 'customer', 3, 'Order placed', '2026-08-14 02:18:32'),
(23, 19, 'pending', 'customer', 3, 'Order placed', '2026-08-14 08:56:25'),
(24, 20, 'pending', 'customer', 3, 'Order placed', '2026-08-16 08:43:06'),
(25, 20, 'accepted', 'restaurant', 24, NULL, '2026-08-16 08:43:30'),
(26, 20, 'preparing', 'restaurant', 24, NULL, '2026-08-16 08:43:47'),
(27, 20, 'ready', 'restaurant', 24, NULL, '2026-08-16 08:43:57'),
(28, 21, 'pending', 'customer', 3, 'Order placed', '2026-08-18 03:11:40'),
(29, 21, 'accepted', 'restaurant', 24, NULL, '2026-08-18 03:12:06'),
(30, 21, 'preparing', 'restaurant', 24, NULL, '2026-08-18 03:12:08'),
(31, 21, 'ready', 'restaurant', 24, NULL, '2026-08-18 03:12:09'),
(32, 22, 'pending', 'customer', 3, 'Order placed', '2026-08-18 03:16:08'),
(33, 23, 'pending', 'customer', 3, 'Order placed', '2026-08-18 07:27:27'),
(34, 22, 'rejected', 'restaurant', 24, 'nothing', '2026-08-18 08:39:01'),
(35, 24, 'pending', 'customer', 3, 'Order placed', '2026-08-18 08:40:08'),
(36, 24, 'accepted', 'restaurant', 24, NULL, '2026-08-18 08:40:21'),
(37, 24, 'preparing', 'restaurant', 24, NULL, '2026-08-18 08:40:22'),
(38, 24, 'ready', 'restaurant', 24, NULL, '2026-08-18 08:40:22'),
(39, 25, 'pending', 'customer', 3, 'Order placed', '2026-08-18 08:40:37'),
(40, 25, 'accepted', 'restaurant', 24, NULL, '2026-08-18 09:02:09'),
(41, 25, 'preparing', 'restaurant', 24, NULL, '2026-08-18 09:02:10'),
(42, 25, 'ready', 'restaurant', 24, NULL, '2026-08-18 09:02:10'),
(43, 26, 'pending', 'customer', 3, 'Order placed', '2026-08-18 09:02:54'),
(44, 26, 'rejected', 'restaurant', 24, 'no', '2026-08-18 09:26:04'),
(45, 27, 'pending', 'customer', 3, 'Order placed', '2026-08-18 09:26:54'),
(46, 27, 'accepted', 'restaurant', 24, NULL, '2026-08-18 09:27:11'),
(47, 28, 'pending', 'customer', 3, 'Order placed', '2026-08-18 09:43:08'),
(48, 29, 'pending', 'customer', 3, 'Order placed', '2026-08-18 09:45:50'),
(49, 27, 'preparing', 'restaurant', 24, NULL, '2026-08-18 09:48:16'),
(50, 28, 'accepted', 'restaurant', 24, NULL, '2026-08-18 09:48:40'),
(51, 29, 'accepted', 'restaurant', 24, NULL, '2026-08-18 09:48:43'),
(52, 27, 'ready', 'restaurant', 24, NULL, '2026-08-18 09:48:49'),
(53, 28, 'preparing', 'restaurant', 24, NULL, '2026-08-18 09:48:54'),
(54, 28, 'ready', 'restaurant', 24, NULL, '2026-08-18 09:48:54'),
(55, 29, 'preparing', 'restaurant', 24, NULL, '2026-08-18 09:48:56'),
(56, 29, 'ready', 'restaurant', 24, NULL, '2026-08-18 09:48:57'),
(57, 30, 'pending', 'customer', 3, 'Order placed', '2026-08-18 09:58:48'),
(58, 31, 'pending', 'customer', 3, 'Order placed', '2026-08-18 10:07:59'),
(59, 32, 'pending', 'customer', 3, 'Order placed', '2026-08-18 10:08:50'),
(60, 32, 'rejected', 'restaurant', 24, 't', '2026-08-18 10:09:15'),
(61, 31, 'accepted', 'restaurant', 24, NULL, '2026-08-18 10:09:20'),
(62, 30, 'accepted', 'restaurant', 24, NULL, '2026-08-18 10:09:22'),
(63, 30, 'preparing', 'restaurant', 24, NULL, '2026-08-18 10:09:24'),
(64, 30, 'ready', 'restaurant', 24, NULL, '2026-08-18 10:09:24'),
(65, 31, 'preparing', 'restaurant', 24, NULL, '2026-08-18 10:09:25'),
(66, 31, 'ready', 'restaurant', 24, NULL, '2026-08-18 10:09:25'),
(67, 33, 'pending', 'customer', 3, 'Order placed', '2026-08-18 11:25:43'),
(68, 33, 'accepted', 'restaurant', 24, NULL, '2026-08-18 11:39:53'),
(69, 33, 'preparing', 'restaurant', 24, NULL, '2026-08-18 11:39:54'),
(70, 33, 'ready', 'restaurant', 24, NULL, '2026-08-18 11:39:55'),
(71, 34, 'pending', 'customer', 3, 'Order placed', '2026-08-18 11:41:17'),
(72, 34, 'accepted', 'restaurant', 24, NULL, '2026-08-18 11:41:28'),
(73, 34, 'preparing', 'restaurant', 24, NULL, '2026-08-18 11:41:35'),
(74, 34, 'ready', 'restaurant', 24, NULL, '2026-08-18 11:41:43'),
(75, 35, 'pending', 'customer', 3, 'Order placed', '2026-08-19 11:52:35'),
(76, 35, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-19 11:52:46'),
(77, 36, 'pending', 'customer', 3, 'Order placed', '2026-08-20 09:13:48'),
(78, 36, 'accepted', 'restaurant', 24, NULL, '2026-08-20 09:14:03'),
(79, 36, 'preparing', 'restaurant', 24, NULL, '2026-08-20 09:14:05'),
(80, 36, 'ready', 'restaurant', 24, NULL, '2026-08-20 13:53:14'),
(81, 37, 'pending', 'customer', 3, 'Order placed', '2026-08-20 13:56:11'),
(82, 37, 'accepted', 'restaurant', 24, NULL, '2026-08-20 13:56:39'),
(83, 37, 'preparing', 'restaurant', 24, NULL, '2026-08-20 14:23:44'),
(84, 37, 'ready', 'restaurant', 24, NULL, '2026-08-20 14:24:06'),
(85, 38, 'pending', 'customer', 3, 'Order placed', '2026-08-20 14:24:36'),
(86, 38, 'accepted', 'restaurant', 24, NULL, '2026-08-20 14:24:49'),
(87, 38, 'preparing', 'restaurant', 24, NULL, '2026-08-20 14:25:18'),
(88, 38, 'ready', 'restaurant', 24, NULL, '2026-08-20 14:25:43'),
(89, 39, 'pending', 'customer', 3, 'Order placed', '2026-08-20 15:42:18'),
(90, 39, 'accepted', 'restaurant', 24, NULL, '2026-08-20 15:42:32'),
(91, 39, 'preparing', 'restaurant', 24, NULL, '2026-08-20 15:42:42'),
(92, 39, 'ready', 'restaurant', 24, NULL, '2026-08-20 15:42:43'),
(93, 40, 'pending', 'customer', 3, 'Order placed', '2026-08-21 02:59:25'),
(94, 40, 'accepted', 'restaurant', 24, NULL, '2026-08-21 02:59:41'),
(95, 40, 'preparing', 'restaurant', 24, NULL, '2026-08-21 02:59:49'),
(96, 40, 'ready', 'restaurant', 24, NULL, '2026-08-21 02:59:52'),
(97, 41, 'pending', 'customer', 3, 'Order placed', '2026-08-21 03:11:28'),
(98, 41, 'accepted', 'restaurant', 24, NULL, '2026-08-21 03:11:40'),
(99, 41, 'preparing', 'restaurant', 24, NULL, '2026-08-21 03:12:01'),
(100, 41, 'ready', 'restaurant', 24, NULL, '2026-08-21 03:12:06'),
(101, 42, 'pending', 'customer', 3, 'Order placed', '2026-08-21 09:05:35'),
(102, 42, 'accepted', 'restaurant', 24, NULL, '2026-08-21 09:05:58'),
(103, 42, 'preparing', 'restaurant', 24, NULL, '2026-08-21 09:06:07'),
(104, 42, 'ready', 'restaurant', 24, NULL, '2026-08-21 09:06:08'),
(105, 43, 'pending', 'customer', 3, 'Order placed', '2026-08-21 10:03:41'),
(106, 43, 'accepted', 'restaurant', 24, NULL, '2026-08-21 10:04:00'),
(107, 43, 'preparing', 'restaurant', 24, NULL, '2026-08-21 10:04:02'),
(108, 43, 'ready', 'restaurant', 24, NULL, '2026-08-21 10:51:28'),
(109, 44, 'pending', 'customer', 3, 'Order placed', '2026-08-22 04:53:40'),
(110, 44, 'accepted', 'restaurant', 24, NULL, '2026-08-22 04:54:04'),
(111, 44, 'preparing', 'restaurant', 24, NULL, '2026-08-22 04:54:11'),
(112, 44, 'ready', 'restaurant', 24, NULL, '2026-08-22 04:54:12'),
(113, 45, 'pending', 'customer', 3, 'Order placed', '2026-08-23 03:59:10'),
(114, 46, 'pending', 'customer', 3, 'Order placed', '2026-08-23 11:37:07'),
(115, 46, 'accepted', 'restaurant', 24, NULL, '2026-08-23 11:43:02'),
(116, 45, 'accepted', 'restaurant', 24, NULL, '2026-08-23 11:43:05'),
(117, 46, 'preparing', 'restaurant', 24, NULL, '2026-08-23 11:43:11'),
(118, 46, 'ready', 'restaurant', 24, NULL, '2026-08-23 11:43:13'),
(119, 45, 'preparing', 'restaurant', 24, NULL, '2026-08-23 11:43:33'),
(120, 45, 'ready', 'restaurant', 24, NULL, '2026-08-23 11:43:34'),
(121, 47, 'pending', 'customer', 3, 'Order placed', '2026-08-23 11:43:56'),
(122, 47, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-23 11:44:09'),
(123, 48, 'pending', 'customer', 3, 'Order placed', '2026-08-23 11:44:28'),
(124, 48, 'rejected', 'restaurant', 24, 'test', '2026-08-23 11:44:42'),
(125, 49, 'pending', 'customer', 3, 'Order placed', '2026-08-23 11:45:49'),
(126, 49, 'rejected', 'restaurant', 24, 't', '2026-08-23 14:20:45'),
(127, 50, 'pending', 'customer', 3, 'Order placed', '2026-08-23 14:21:00'),
(128, 50, 'accepted', 'restaurant', 24, NULL, '2026-08-23 14:21:19'),
(129, 50, 'preparing', 'restaurant', 24, NULL, '2026-08-23 14:21:20'),
(130, 50, 'ready', 'restaurant', 24, NULL, '2026-08-23 14:21:24'),
(131, 51, 'pending', 'customer', 3, 'Order placed', '2026-08-23 14:28:08'),
(132, 51, 'pending', 'customer', 3, 'Switched payment method from UPI to Cash on Delivery', '2026-08-23 14:28:28'),
(133, 52, 'pending', 'customer', 3, 'Order placed', '2026-08-23 14:31:21'),
(134, 53, 'pending', 'customer', 3, 'Order placed', '2026-08-23 15:04:22'),
(135, 53, 'pending', 'customer', 3, 'Switched payment method from UPI to Cash on Delivery', '2026-08-23 15:04:33'),
(136, 53, 'accepted', 'restaurant', 24, NULL, '2026-08-23 15:04:50'),
(137, 54, 'pending', 'customer', 3, 'Order placed', '2026-08-23 15:09:49'),
(138, 54, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-23 15:09:52'),
(139, 55, 'pending', 'customer', 3, 'Order placed', '2026-08-23 15:10:06'),
(140, 55, 'pending', 'customer', 3, 'Switched payment method from UPI to Cash on Delivery', '2026-08-23 15:10:14'),
(141, 55, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-23 15:10:16'),
(142, 56, 'pending', 'customer', 3, 'Order placed', '2026-08-23 15:16:17'),
(143, 51, 'rejected', 'restaurant', 24, '1', '2026-08-23 15:16:37'),
(144, 53, 'preparing', 'restaurant', 24, NULL, '2026-08-23 15:16:39'),
(145, 53, 'ready', 'restaurant', 24, NULL, '2026-08-23 15:16:39'),
(146, 56, 'pending', 'system', NULL, 'UPI payment confirmed (txn AD0FD9B89C57C4)', '2026-08-23 15:17:21'),
(147, 56, 'rejected', 'restaurant', 24, '1', '2026-08-23 15:17:50'),
(148, 57, 'pending', 'customer', 3, 'Order placed', '2026-08-23 16:23:11'),
(149, 57, 'pending', 'system', NULL, 'UPI payment confirmed (txn AD8540FCD09FF2)', '2026-08-23 16:23:36'),
(150, 57, 'rejected', 'restaurant', 24, 't', '2026-08-24 03:43:40'),
(151, 58, 'pending', 'customer', 3, 'Order placed', '2026-08-24 05:28:57'),
(152, 58, 'pending', 'system', NULL, 'UPI payment confirmed (txn AD470B2818F093)', '2026-08-24 05:29:33'),
(153, 58, 'accepted', 'restaurant', 24, NULL, '2026-08-24 05:29:46'),
(154, 58, 'preparing', 'restaurant', 24, NULL, '2026-08-24 05:30:00'),
(155, 58, 'ready', 'restaurant', 24, NULL, '2026-08-24 05:30:03'),
(156, 59, 'pending', 'customer', 3, 'Order placed', '2026-08-25 15:41:16'),
(157, 59, 'pending', 'system', NULL, 'UPI payment confirmed (txn AD64B4C4ADFF3E)', '2026-08-25 15:42:00'),
(158, 59, 'accepted', 'restaurant', 24, NULL, '2026-08-26 04:23:39'),
(159, 59, 'preparing', 'restaurant', 24, NULL, '2026-08-26 04:23:41'),
(160, 59, 'ready', 'restaurant', 24, NULL, '2026-08-26 04:23:45'),
(161, 60, 'pending', 'customer', 3, 'Order placed', '2026-08-26 04:30:33'),
(162, 60, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-26 04:30:36'),
(163, 61, 'pending', 'customer', 3, 'Order placed', '2026-08-26 04:32:27'),
(164, 61, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-08-26 04:32:29'),
(165, 62, 'pending', 'customer', 3, 'Order placed', '2026-08-26 04:33:17'),
(166, 62, 'pending', 'system', NULL, 'UPI payment confirmed (txn AD35DCC96C3DAB)', '2026-08-26 04:33:51'),
(167, 62, 'accepted', 'restaurant', 24, NULL, '2026-08-26 04:34:10'),
(168, 62, 'preparing', 'restaurant', 24, NULL, '2026-08-26 04:34:18'),
(169, 62, 'ready', 'restaurant', 24, NULL, '2026-08-26 04:34:21'),
(170, 63, 'pending', 'customer', 3, 'Order placed', '2026-08-26 07:02:37'),
(171, 63, 'rejected', 'restaurant', 24, 't', '2026-08-27 10:27:28'),
(172, 64, 'pending', 'customer', 5, 'Order placed', '2026-08-31 05:55:09'),
(173, 64, 'pending', 'system', NULL, 'UPI payment confirmed (txn ADD63DBCD08E55)', '2026-08-31 05:55:54'),
(174, 64, 'accepted', 'restaurant', 24, NULL, '2026-08-31 05:56:25'),
(175, 64, 'preparing', 'restaurant', 24, NULL, '2026-08-31 05:56:29'),
(176, 64, 'ready', 'restaurant', 24, NULL, '2026-08-31 05:56:35'),
(177, 65, 'pending', 'customer', 3, 'Order placed', '2026-09-06 07:53:46'),
(178, 65, 'pending', 'system', NULL, 'UPI payment confirmed (txn AD1E09B4B30970)', '2026-09-06 07:54:27'),
(179, 65, 'accepted', 'restaurant', 24, NULL, '2026-09-06 07:54:34'),
(180, 65, 'preparing', 'restaurant', 24, NULL, '2026-09-06 07:54:48'),
(181, 65, 'ready', 'restaurant', 24, NULL, '2026-09-06 07:54:52'),
(182, 66, 'pending', 'customer', 3, 'Order placed', '2026-09-08 03:43:16'),
(183, 66, 'pending', 'system', NULL, 'Paid via Anydrop Wallet', '2026-09-08 03:43:16'),
(184, 66, 'accepted', 'restaurant', 24, NULL, '2026-09-08 03:43:22'),
(185, 66, 'preparing', 'restaurant', 24, NULL, '2026-09-08 03:43:24'),
(186, 66, 'ready', 'restaurant', 24, NULL, '2026-09-08 03:43:25'),
(187, 66, 'rider_assigned', 'rider', 1, NULL, '2026-09-08 03:43:38'),
(188, 66, 'picked_up', 'rider', 1, NULL, '2026-09-08 03:44:50'),
(189, 66, 'out_for_delivery', 'rider', 1, 'auto-advanced after pickup confirmation', '2026-09-08 03:44:50'),
(190, 66, 'delivered', 'rider', 1, NULL, '2026-09-08 03:44:58'),
(191, 67, 'pending', 'customer', 3, 'Order placed', '2026-09-11 04:02:20'),
(192, 67, 'pending', 'system', NULL, 'UPI payment confirmed (txn AD2C8133DDD41B)', '2026-09-11 04:03:15'),
(193, 67, 'accepted', 'restaurant', 24, NULL, '2026-09-11 04:03:36'),
(194, 67, 'preparing', 'restaurant', 24, NULL, '2026-09-11 04:03:50'),
(195, 67, 'ready', 'restaurant', 24, NULL, '2026-09-11 04:03:58'),
(196, 67, 'rider_assigned', 'rider', 1, NULL, '2026-09-11 04:04:12'),
(197, 67, 'picked_up', 'rider', 1, NULL, '2026-09-11 04:06:33'),
(198, 67, 'out_for_delivery', 'rider', 1, 'auto-advanced after pickup confirmation', '2026-09-11 04:06:33'),
(199, 67, 'delivered', 'rider', 1, NULL, '2026-09-11 04:07:15'),
(200, 68, 'pending', 'customer', 3, 'Order placed', '2026-09-12 03:32:34'),
(201, 68, 'pending', 'system', NULL, 'UPI payment confirmed (txn ADDCA05A38C357)', '2026-09-12 03:33:05'),
(202, 68, 'accepted', 'restaurant', 24, NULL, '2026-09-12 03:33:37'),
(203, 68, 'preparing', 'restaurant', 24, NULL, '2026-09-12 03:33:50'),
(204, 68, 'ready', 'restaurant', 24, NULL, '2026-09-12 03:33:59'),
(205, 69, 'pending', 'customer', 3, 'Order placed', '2026-09-12 03:42:52'),
(206, 69, 'pending', 'system', NULL, 'UPI payment confirmed (txn ADC9960E1DA4DF)', '2026-09-12 03:43:31'),
(207, 69, 'accepted', 'restaurant', 24, NULL, '2026-09-12 03:44:06'),
(208, 69, 'preparing', 'restaurant', 24, NULL, '2026-09-12 03:44:17'),
(209, 69, 'ready', 'restaurant', 24, NULL, '2026-09-12 03:44:21'),
(210, 69, 'rider_assigned', 'rider', 1, NULL, '2026-09-12 03:44:49'),
(211, 69, 'picked_up', 'rider', 1, NULL, '2026-09-12 03:46:12'),
(212, 69, 'out_for_delivery', 'rider', 1, 'auto-advanced after pickup confirmation', '2026-09-12 03:46:12'),
(213, 69, 'delivered', 'rider', 1, NULL, '2026-09-12 03:46:40'),
(214, 70, 'pending', 'customer', 3, 'Order placed', '2026-09-12 03:56:19'),
(215, 70, 'pending', 'system', NULL, 'UPI payment confirmed (txn ADD9257E88E094)', '2026-09-12 03:56:50'),
(216, 70, 'accepted', 'restaurant', 24, NULL, '2026-09-12 03:57:01'),
(217, 70, 'cancelled', 'customer', 3, 'Cancelled by customer', '2026-09-12 03:57:15');

-- --------------------------------------------------------

--
-- Table structure for table `payment_providers`
--

CREATE TABLE `payment_providers` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(50) NOT NULL,
  `driver_key` varchar(50) NOT NULL,
  `config_json` text NOT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `is_test_mode` tinyint(1) NOT NULL DEFAULT '1',
  `priority` int(11) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `payment_providers`
--

INSERT INTO `payment_providers` (`id`, `name`, `driver_key`, `config_json`, `is_active`, `is_test_mode`, `priority`, `created_at`, `updated_at`) VALUES
(1, 'UPIPE', 'upipe', '{\"upi_id\":\"paytmqr281005050101pghs872nn2tx@paytm\",\"payee_name\":\"Anydrop\",\"expiry_sec\":900,\"utr_window_sec\":300,\"utr_required\":true,\"mid\":\"GFPQLm46825279145187\",\"paytm_merchant_key\":\"\"}', 1, 0, 100, '2026-08-23 03:12:57', '2026-08-23 15:07:34');

-- --------------------------------------------------------

--
-- Table structure for table `payment_transactions`
--

CREATE TABLE `payment_transactions` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED DEFAULT NULL,
  `purpose` enum('customer_order','rider_cod_deposit') NOT NULL DEFAULT 'customer_order',
  `rider_id` bigint(20) UNSIGNED DEFAULT NULL,
  `provider_id` bigint(20) UNSIGNED NOT NULL,
  `provider_txn_id` varchar(100) DEFAULT NULL,
  `utr` varchar(12) DEFAULT NULL,
  `provider_bank_ref` varchar(64) DEFAULT NULL,
  `utr_attempts` tinyint(3) UNSIGNED NOT NULL DEFAULT '0',
  `amount` decimal(10,2) NOT NULL,
  `amount_confirmed` decimal(10,2) DEFAULT NULL,
  `expires_at` timestamp NULL DEFAULT NULL,
  `status` enum('initiated','utr_submitted','success','failed','refunded') NOT NULL DEFAULT 'initiated',
  `verified_by_admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `reject_reason` varchar(255) DEFAULT NULL,
  `raw_response_json` text,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `payment_transactions`
--

INSERT INTO `payment_transactions` (`id`, `order_id`, `purpose`, `rider_id`, `provider_id`, `provider_txn_id`, `utr`, `provider_bank_ref`, `utr_attempts`, `amount`, `amount_confirmed`, `expires_at`, `status`, `verified_by_admin_id`, `reject_reason`, `raw_response_json`, `created_at`, `updated_at`) VALUES
(1, 49, 'customer_order', NULL, 1, 'ADD3966FD5A5B2', NULL, NULL, 0, 566.50, NULL, '2026-08-23 12:00:49', 'failed', 1, '5', '{\"native\":true,\"note\":\"QR is rendered client-side from upi_link; no outbound call made to any gateway.\"}', '2026-08-23 11:45:49', '2026-08-27 03:33:33'),
(2, 51, 'customer_order', NULL, 1, 'AD38D201F52170', NULL, NULL, 0, 231.55, NULL, '2026-08-23 14:43:08', 'failed', NULL, 'switched_to_cod', '{\"native\":true,\"note\":\"QR is rendered client-side from upi_link; no outbound call made to any gateway.\"}', '2026-08-23 14:28:08', '2026-08-23 14:28:28'),
(3, 52, 'customer_order', NULL, 1, 'AD0DFBEF3404D7', NULL, NULL, 3, 231.55, NULL, '2026-08-23 14:46:22', 'failed', 1, '5', '{\"native\":true,\"note\":\"QR is rendered client-side from upi_link; no outbound call made to any gateway.\"}', '2026-08-23 14:31:22', '2026-08-27 03:33:36'),
(4, 53, 'customer_order', NULL, 1, 'ADE56B0A96F442', NULL, NULL, 1, 231.55, NULL, '2026-08-23 15:19:22', 'failed', NULL, 'switched_to_cod', '{\"native\":true,\"note\":\"QR is rendered client-side from upi_link; no outbound call made to any gateway.\"}', '2026-08-23 15:04:22', '2026-08-23 15:04:33'),
(5, 55, 'customer_order', NULL, 1, 'ADDD2FF2A86FE5', NULL, NULL, 0, 230.50, NULL, '2026-08-23 15:25:06', 'failed', NULL, 'switched_to_cod', '{\"native\":true,\"note\":\"QR is rendered client-side from upi_link; no outbound call made to any gateway.\"}', '2026-08-23 15:10:06', '2026-08-23 15:10:14'),
(6, 56, 'customer_order', NULL, 1, 'AD0FD9B89C57C4', NULL, '134288027491', 6, 1.00, 1.00, '2026-08-23 15:31:17', 'refunded', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260823110990000298387198047841421\",\"BANKTXNID\":\"134288027491\",\"ORDERID\":\"AD0FD9B89C57C4\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-08-23 20:47:10.0\",\"currentTxnCount\":\"2\"}}', '2026-08-23 15:16:17', '2026-08-31 09:19:32'),
(7, 57, 'customer_order', NULL, 1, 'AD8540FCD09FF2', NULL, '590292998292', 2, 1.00, 1.00, '2026-08-23 16:38:11', 'refunded', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260823110870000298403898839523782\",\"BANKTXNID\":\"590292998292\",\"ORDERID\":\"AD8540FCD09FF2\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-08-23 21:53:32.0\",\"currentTxnCount\":\"3\"}}', '2026-08-23 16:23:11', '2026-08-31 09:20:03'),
(8, 58, 'customer_order', NULL, 1, 'AD470B2818F093', NULL, '784917061289', 2, 1.00, 1.00, '2026-08-24 05:43:57', 'success', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260824111060000298601682376604101\",\"BANKTXNID\":\"784917061289\",\"ORDERID\":\"AD470B2818F093\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-08-24 10:59:27.0\",\"currentTxnCount\":\"1\"}}', '2026-08-24 05:28:57', '2026-08-24 05:29:33'),
(9, 59, 'customer_order', NULL, 1, 'AD64B4C4ADFF3E', NULL, '064688136528', 3, 1.00, 1.00, '2026-08-25 15:56:17', 'success', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260825110820000299118207780742341\",\"BANKTXNID\":\"064688136528\",\"ORDERID\":\"AD64B4C4ADFF3E\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-08-25 21:11:57.0\",\"currentTxnCount\":\"1\"}}', '2026-08-25 15:41:17', '2026-08-25 15:42:00'),
(10, 62, 'customer_order', NULL, 1, 'AD35DCC96C3DAB', NULL, '472298559853', 3, 2.00, 2.00, '2026-08-26 04:48:17', 'success', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260826111000000299312429868472475\",\"BANKTXNID\":\"472298559853\",\"ORDERID\":\"AD35DCC96C3DAB\",\"TXNAMOUNT\":\"2.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-08-26 10:03:43.0\",\"currentTxnCount\":\"1\"}}', '2026-08-26 04:33:17', '2026-08-26 04:33:51'),
(11, 64, 'customer_order', NULL, 1, 'ADD63DBCD08E55', NULL, '164312691564', 2, 1.00, 1.00, '2026-08-31 06:10:09', 'success', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260831111030000301144975400709772\",\"BANKTXNID\":\"164312691564\",\"ORDERID\":\"ADD63DBCD08E55\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-08-31 11:25:36.0\",\"currentTxnCount\":\"1\"}}', '2026-08-31 05:55:09', '2026-08-31 05:55:54'),
(12, 65, 'customer_order', NULL, 1, 'AD1E09B4B30970', NULL, '977827899499', 3, 1.00, 1.00, '2026-09-06 08:08:46', 'success', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260906111060000303349174150670111\",\"BANKTXNID\":\"977827899499\",\"ORDERID\":\"AD1E09B4B30970\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-09-06 13:24:18.0\",\"currentTxnCount\":\"2\"}}', '2026-09-06 07:53:46', '2026-09-06 07:54:27'),
(13, 67, 'customer_order', NULL, 1, 'AD2C8133DDD41B', NULL, '210112373307', 5, 1.00, 1.00, '2026-09-11 04:17:20', 'success', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260911110940000305102954189106614\",\"BANKTXNID\":\"210112373307\",\"ORDERID\":\"AD2C8133DDD41B\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-09-11 09:33:11.0\",\"currentTxnCount\":\"1\"}}', '2026-09-11 04:02:20', '2026-09-11 04:03:15'),
(14, 68, 'customer_order', NULL, 1, 'ADDCA05A38C357', NULL, '636157111616', 2, 1.00, 1.00, '2026-09-12 03:47:35', 'success', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260912110840000305457758741306192\",\"BANKTXNID\":\"636157111616\",\"ORDERID\":\"ADDCA05A38C357\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-09-12 09:03:03.0\",\"currentTxnCount\":\"1\"}}', '2026-09-12 03:32:35', '2026-09-12 03:33:05'),
(15, 69, 'customer_order', NULL, 1, 'ADC9960E1DA4DF', NULL, '388094520063', 3, 1.00, 1.00, '2026-09-12 03:57:52', 'success', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260912110850000305460324816190369\",\"BANKTXNID\":\"388094520063\",\"ORDERID\":\"ADC9960E1DA4DF\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-09-12 09:13:15.0\",\"currentTxnCount\":\"2\"}}', '2026-09-12 03:42:52', '2026-09-12 03:43:31'),
(16, 70, 'customer_order', NULL, 1, 'ADD9257E88E094', NULL, '166445961618', 2, 1.00, 1.00, '2026-09-12 04:11:20', 'refunded', NULL, NULL, '{\"native\":true,\"auto\":true,\"paytm\":{\"TXNID\":\"20260912110970000305463694818244677\",\"BANKTXNID\":\"166445961618\",\"ORDERID\":\"ADD9257E88E094\",\"TXNAMOUNT\":\"1.00\",\"STATUS\":\"TXN_SUCCESS\",\"TXNTYPE\":\"SALE\",\"GATEWAYNAME\":\"PPBL\",\"RESPCODE\":\"01\",\"RESPMSG\":\"Txn Success\",\"MID\":\"GFPQLm46825279145187\",\"PAYMENTMODE\":\"UPI\",\"REFUNDAMT\":\"0.0\",\"TXNDATE\":\"2026-09-12 09:26:39.0\",\"currentTxnCount\":\"3\"}}', '2026-09-12 03:56:20', '2026-09-12 03:57:16');

-- --------------------------------------------------------

--
-- Table structure for table `platform_ledger`
--

CREATE TABLE `platform_ledger` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `entry_type` enum('customer_payment_in','restaurant_settlement_in','restaurant_payout_out','refund_out','platform_revenue','manual_adjustment','wallet_withdrawal_out','rider_payout_out') NOT NULL,
  `amount` decimal(12,2) NOT NULL,
  `running_balance` decimal(12,2) NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED DEFAULT NULL,
  `order_id` bigint(20) UNSIGNED DEFAULT NULL,
  `restaurant_payment_id` bigint(20) UNSIGNED DEFAULT NULL,
  `note` varchar(255) DEFAULT NULL,
  `created_by` enum('system','admin') NOT NULL,
  `admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `platform_ledger`
--

INSERT INTO `platform_ledger` (`id`, `entry_type`, `amount`, `running_balance`, `restaurant_id`, `order_id`, `restaurant_payment_id`, `note`, `created_by`, `admin_id`, `created_at`) VALUES
(1, 'customer_payment_in', 1.00, 1.00, 24, 56, NULL, 'Order QRX-BA4P4Q paid online', 'system', NULL, '2026-08-23 15:17:21'),
(2, 'platform_revenue', 0.15, 1.00, 24, 56, NULL, 'Order QRX-BA4P4Q — commission + platform fee', 'system', NULL, '2026-08-23 15:17:21'),
(3, 'customer_payment_in', 1.00, 2.00, 24, 57, NULL, 'Order QRX-FYGG48 paid online', 'system', NULL, '2026-08-23 16:23:36'),
(4, 'platform_revenue', 0.15, 2.00, 24, 57, NULL, 'Order QRX-FYGG48 — commission + platform fee', 'system', NULL, '2026-08-23 16:23:36'),
(5, 'customer_payment_in', 1.00, 3.00, 24, 58, NULL, 'Order QRX-CC9J9K paid online', 'system', NULL, '2026-08-24 05:29:33'),
(6, 'platform_revenue', 0.15, 3.00, 24, 58, NULL, 'Order QRX-CC9J9K — commission + platform fee', 'system', NULL, '2026-08-24 05:29:33'),
(7, 'customer_payment_in', 1.00, 4.00, 24, 59, NULL, 'Order QRX-VDLJSX paid online', 'system', NULL, '2026-08-25 15:42:00'),
(8, 'platform_revenue', 0.15, 4.00, 24, 59, NULL, 'Order QRX-VDLJSX — commission + platform fee', 'system', NULL, '2026-08-25 15:42:00'),
(9, 'customer_payment_in', 2.00, 6.00, 24, 62, NULL, 'Order QRX-ZAZM2D paid online', 'system', NULL, '2026-08-26 04:33:51'),
(10, 'platform_revenue', 31.50, 6.00, 24, 62, NULL, 'Order QRX-ZAZM2D — commission + platform fee', 'system', NULL, '2026-08-26 04:33:51'),
(11, 'customer_payment_in', 1.00, 7.00, 24, 64, NULL, 'Order QRX-2AP6X3 paid online', 'system', NULL, '2026-08-31 05:55:54'),
(12, 'platform_revenue', 0.15, 7.00, 24, 64, NULL, 'Order QRX-2AP6X3 — commission + platform fee', 'system', NULL, '2026-08-31 05:55:54'),
(13, 'refund_out', -1.00, 6.00, 24, 57, NULL, 'Refund for order QRX-FYGG48 (ref Test)', 'admin', 1, '2026-08-31 09:20:03'),
(14, 'customer_payment_in', 1.00, 7.00, 24, 65, NULL, 'Order QRX-TVQHFV paid online', 'system', NULL, '2026-09-06 07:54:27'),
(15, 'platform_revenue', 0.15, 7.00, 24, 65, NULL, 'Order QRX-TVQHFV — commission + platform fee', 'system', NULL, '2026-09-06 07:54:27'),
(16, 'customer_payment_in', 1.00, 8.00, 24, 66, NULL, 'Order QRX-Z5D9ZS paid online', 'system', NULL, '2026-09-08 03:43:16'),
(17, 'platform_revenue', 0.15, 8.00, 24, 66, NULL, 'Order QRX-Z5D9ZS — commission + platform fee', 'system', NULL, '2026-09-08 03:43:16'),
(18, 'customer_payment_in', 1.00, 9.00, 24, 67, NULL, 'Order QRX-ZUSBK2 paid online', 'system', NULL, '2026-09-11 04:03:15'),
(19, 'platform_revenue', 0.15, 9.00, 24, 67, NULL, 'Order QRX-ZUSBK2 — commission + platform fee', 'system', NULL, '2026-09-11 04:03:15'),
(20, 'customer_payment_in', 1.00, 10.00, 24, 68, NULL, 'Order QRX-BGZM9S paid online', 'system', NULL, '2026-09-12 03:33:05'),
(21, 'platform_revenue', 0.15, 10.00, 24, 68, NULL, 'Order QRX-BGZM9S — commission + platform fee', 'system', NULL, '2026-09-12 03:33:05'),
(22, 'customer_payment_in', 1.00, 11.00, 24, 69, NULL, 'Order QRX-LSCEJK paid online', 'system', NULL, '2026-09-12 03:43:31'),
(23, 'platform_revenue', 0.15, 11.00, 24, 69, NULL, 'Order QRX-LSCEJK — commission + platform fee', 'system', NULL, '2026-09-12 03:43:31'),
(24, 'customer_payment_in', 1.00, 12.00, 24, 70, NULL, 'Order QRX-JEBDCG paid online', 'system', NULL, '2026-09-12 03:56:50'),
(25, 'platform_revenue', 0.15, 12.00, 24, 70, NULL, 'Order QRX-JEBDCG — commission + platform fee', 'system', NULL, '2026-09-12 03:56:50');

-- --------------------------------------------------------

--
-- Table structure for table `promo_banners`
--

CREATE TABLE `promo_banners` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `title` varchar(150) DEFAULT NULL,
  `subtitle` varchar(255) DEFAULT NULL,
  `image_url` varchar(255) NOT NULL,
  `target_type` enum('none','restaurant','category','url') NOT NULL DEFAULT 'none',
  `target_value` varchar(255) DEFAULT NULL,
  `sort_order` smallint(6) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `starts_at` timestamp NULL DEFAULT NULL,
  `ends_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `promo_banners`
--

INSERT INTO `promo_banners` (`id`, `title`, `subtitle`, `image_url`, `target_type`, `target_value`, `sort_order`, `is_active`, `starts_at`, `ends_at`, `created_at`, `updated_at`) VALUES
(1, 'Flat 50% OFF', 'On your first 3 orders', 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=800', 'none', NULL, 1, 1, NULL, NULL, '2026-08-06 03:52:51', '2026-08-06 03:52:51'),
(2, 'Free Delivery', 'On orders above ₹199', 'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=800', 'none', NULL, 2, 1, NULL, NULL, '2026-08-06 03:52:51', '2026-08-06 03:52:51'),
(3, 'Weekend Thali Fest', 'Explore Thali specials near you', 'https://images.unsplash.com/photo-1552566626-52f8b828add9?w=800', 'category', 'thali', 3, 1, NULL, NULL, '2026-08-06 03:52:51', '2026-08-06 03:52:51');

-- --------------------------------------------------------

--
-- Table structure for table `promo_offers`
--

CREATE TABLE `promo_offers` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `offer_type` enum('quantity_deal','buy_x_for_y','buy_x_get_y','percent_discount','flat_discount','free_delivery','combo') NOT NULL,
  `apply_mode` enum('default','coupon_based') NOT NULL DEFAULT 'default',
  `code` varchar(50) DEFAULT NULL,
  `is_public` tinyint(1) NOT NULL DEFAULT '1',
  `title` varchar(150) NOT NULL,
  `scope` enum('item','category','restaurant') NOT NULL DEFAULT 'restaurant',
  `menu_item_id` bigint(20) UNSIGNED DEFAULT NULL,
  `food_category_id` bigint(20) UNSIGNED DEFAULT NULL,
  `required_qty` int(10) UNSIGNED DEFAULT NULL,
  `get_qty` int(10) UNSIGNED DEFAULT NULL,
  `offer_price` decimal(8,2) DEFAULT NULL,
  `discount_percent` decimal(5,2) DEFAULT NULL,
  `discount_flat` decimal(8,2) DEFAULT NULL,
  `max_discount_amount` decimal(8,2) DEFAULT NULL,
  `min_order_amount` decimal(8,2) NOT NULL DEFAULT '0.00',
  `customer_eligibility` enum('all','new_customer','existing_customer') NOT NULL DEFAULT 'all',
  `start_date` date DEFAULT NULL,
  `end_date` date DEFAULT NULL,
  `start_time` time DEFAULT NULL,
  `end_time` time DEFAULT NULL,
  `weekdays` varchar(20) DEFAULT NULL,
  `daily_limit` int(10) UNSIGNED DEFAULT NULL,
  `total_limit` int(10) UNSIGNED DEFAULT NULL,
  `per_customer_limit` int(10) UNSIGNED DEFAULT NULL,
  `status` enum('active','paused','disabled') NOT NULL DEFAULT 'active',
  `allow_coupon_stacking` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted_at` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `promo_offers`
--

INSERT INTO `promo_offers` (`id`, `restaurant_id`, `offer_type`, `apply_mode`, `code`, `is_public`, `title`, `scope`, `menu_item_id`, `food_category_id`, `required_qty`, `get_qty`, `offer_price`, `discount_percent`, `discount_flat`, `max_discount_amount`, `min_order_amount`, `customer_eligibility`, `start_date`, `end_date`, `start_time`, `end_time`, `weekdays`, `daily_limit`, `total_limit`, `per_customer_limit`, `status`, `allow_coupon_stacking`, `created_at`, `updated_at`, `deleted_at`) VALUES
(1, 24, 'buy_x_get_y', 'default', NULL, 1, 'test', 'item', 81, NULL, 1, 1, NULL, NULL, NULL, NULL, 1.00, 'all', '2026-08-25', '2026-08-26', '08:25:00', '00:00:00', NULL, 1, 1, 1, 'active', 1, '2026-08-25 02:56:56', '2026-08-25 02:56:56', NULL),
(2, 24, 'quantity_deal', 'coupon_based', 'QWERT', 1, '1', 'item', 80, NULL, 5, NULL, 4.00, NULL, NULL, NULL, 41.00, 'all', '2026-08-26', '2026-08-27', '21:00:00', '00:00:00', NULL, 1, 1, 1, 'active', 1, '2026-08-26 04:26:35', '2026-08-26 04:26:35', NULL),
(3, 24, 'buy_x_for_y', 'coupon_based', 'ASDF', 1, 't', 'item', 82, NULL, 1, NULL, 2.00, NULL, NULL, NULL, 4.00, 'all', '2026-08-26', '2026-08-29', '08:00:00', '12:00:00', NULL, 50, 100, 5, 'active', 1, '2026-08-26 04:30:00', '2026-08-26 04:33:05', NULL);

-- --------------------------------------------------------

--
-- Table structure for table `reconciliation_flags`
--

CREATE TABLE `reconciliation_flags` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `flag_type` varchar(64) NOT NULL,
  `severity` enum('info','warning','critical') NOT NULL DEFAULT 'warning',
  `entity_type` varchar(32) NOT NULL,
  `entity_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED DEFAULT NULL,
  `restaurant_id` bigint(20) UNSIGNED DEFAULT NULL,
  `description` varchar(500) NOT NULL,
  `expected_value` varchar(255) DEFAULT NULL,
  `actual_value` varchar(255) DEFAULT NULL,
  `status` enum('open','resolved','ignored') NOT NULL DEFAULT 'open',
  `resolved_by_admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `resolved_at` timestamp NULL DEFAULT NULL,
  `resolution_note` varchar(500) DEFAULT NULL,
  `first_detected_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `last_seen_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `reconciliation_flags`
--

INSERT INTO `reconciliation_flags` (`id`, `flag_type`, `severity`, `entity_type`, `entity_id`, `order_id`, `restaurant_id`, `description`, `expected_value`, `actual_value`, `status`, `resolved_by_admin_id`, `resolved_at`, `resolution_note`, `first_detected_at`, `last_seen_at`) VALUES
(1, 'platform_balance_mismatch', 'critical', 'platform', 0, NULL, NULL, 'Platform Cash Flow\'s Net Balance Held (₹9.00) does not match -1×SUM(negative current_due) across all restaurants (₹0.00) — see Platform Cash Flow for the full entry list.', '0.00', '9.00', 'open', NULL, NULL, NULL, '2026-08-30 14:06:55', '2026-09-11 10:23:11');

-- --------------------------------------------------------

--
-- Table structure for table `refunds`
--

CREATE TABLE `refunds` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED NOT NULL,
  `payment_transaction_id` bigint(20) UNSIGNED DEFAULT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `reason` varchar(255) NOT NULL,
  `initiated_by` enum('customer','restaurant','admin','system') NOT NULL,
  `status` enum('requested','under_review','approved','processing','refunded','rejected') NOT NULL DEFAULT 'requested',
  `method` enum('manual_upi_bank_transfer','wallet') NOT NULL DEFAULT 'manual_upi_bank_transfer',
  `refund_reference` varchar(100) DEFAULT NULL,
  `reject_reason` varchar(255) DEFAULT NULL,
  `expected_by_date` date DEFAULT NULL,
  `requested_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `approved_at` timestamp NULL DEFAULT NULL,
  `processing_at` timestamp NULL DEFAULT NULL,
  `refunded_at` timestamp NULL DEFAULT NULL,
  `rejected_at` timestamp NULL DEFAULT NULL,
  `admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `refunds`
--

INSERT INTO `refunds` (`id`, `order_id`, `payment_transaction_id`, `customer_id`, `amount`, `reason`, `initiated_by`, `status`, `method`, `refund_reference`, `reject_reason`, `expected_by_date`, `requested_at`, `approved_at`, `processing_at`, `refunded_at`, `rejected_at`, `admin_id`, `created_at`, `updated_at`) VALUES
(1, 56, 6, 3, 1.00, 'Order rejected by restaurant: 1', 'restaurant', 'refunded', 'wallet', 'WALLET-CREDIT-1', NULL, '2026-08-15', '2026-08-23 15:17:50', '2026-08-30 14:10:25', NULL, '2026-08-31 09:19:32', NULL, 1, '2026-08-23 15:17:50', '2026-08-31 09:19:32'),
(2, 57, 7, 3, 1.00, 'Order rejected by restaurant: t', 'restaurant', 'refunded', 'manual_upi_bank_transfer', 'Test', NULL, '2026-09-06', '2026-08-24 03:43:40', '2026-08-31 09:19:50', '2026-08-31 09:19:59', '2026-08-31 09:20:03', NULL, 1, '2026-08-24 03:43:40', '2026-08-31 09:20:03'),
(3, 70, 16, 3, 1.00, 'Order cancelled by customer: Cancelled by customer', 'customer', 'refunded', 'wallet', 'WALLET-CREDIT-3', NULL, NULL, '2026-09-12 03:57:15', '2026-09-12 03:57:15', NULL, '2026-09-12 03:57:16', NULL, NULL, '2026-09-12 03:57:15', '2026-09-12 03:57:16');

-- --------------------------------------------------------

--
-- Table structure for table `restaurants`
--

CREATE TABLE `restaurants` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(150) NOT NULL,
  `owner_name` varchar(100) DEFAULT NULL,
  `owner_mobile` varchar(15) DEFAULT NULL,
  `owner_email` varchar(150) NOT NULL,
  `fcm_token` varchar(255) DEFAULT NULL,
  `password_hash` varchar(255) NOT NULL,
  `address` text,
  `pending_address` text,
  `pending_latitude` decimal(10,8) DEFAULT NULL,
  `pending_longitude` decimal(11,8) DEFAULT NULL,
  `address_review_status` enum('none','pending','rejected') NOT NULL DEFAULT 'none',
  `address_review_remarks` varchar(255) DEFAULT NULL,
  `address_reviewed_by_admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `address_reviewed_at` timestamp NULL DEFAULT NULL,
  `latitude` decimal(10,8) DEFAULT NULL,
  `longitude` decimal(11,8) DEFAULT NULL,
  `area_id` bigint(20) UNSIGNED DEFAULT NULL,
  `restaurant_category_id` bigint(20) UNSIGNED DEFAULT NULL,
  `logo_url` varchar(255) DEFAULT NULL,
  `cover_url` varchar(255) DEFAULT NULL,
  `cuisine_tags` varchar(255) DEFAULT NULL,
  `is_veg_only` tinyint(1) NOT NULL DEFAULT '0',
  `opening_time` time DEFAULT NULL,
  `closing_time` time DEFAULT NULL,
  `working_days` varchar(20) DEFAULT '1,2,3,4,5,6,7',
  `delivery_radius_km` decimal(4,1) DEFAULT '5.0',
  `min_order_amount` decimal(8,2) DEFAULT '1.00',
  `gst_number` varchar(20) DEFAULT NULL,
  `fssai_number` varchar(30) DEFAULT NULL,
  `upi_id` varchar(100) DEFAULT NULL,
  `description` text,
  `status` enum('pending','approved','rejected','suspended') NOT NULL DEFAULT 'pending',
  `rejection_reason` text,
  `operational_status` enum('open','closed','busy','vacation','temp_closed','admin_disabled') NOT NULL DEFAULT 'closed',
  `temp_closed_until` datetime DEFAULT NULL,
  `auto_accept_orders` tinyint(1) NOT NULL DEFAULT '0',
  `current_due` decimal(10,2) NOT NULL DEFAULT '0.00',
  `commission_percent` decimal(5,2) NOT NULL DEFAULT '15.00',
  `rating_avg` decimal(3,2) NOT NULL DEFAULT '0.00',
  `rating_count` int(10) UNSIGNED NOT NULL DEFAULT '0',
  `offer_badge_text` varchar(80) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted_at` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `restaurants`
--

INSERT INTO `restaurants` (`id`, `name`, `owner_name`, `owner_mobile`, `owner_email`, `fcm_token`, `password_hash`, `address`, `pending_address`, `pending_latitude`, `pending_longitude`, `address_review_status`, `address_review_remarks`, `address_reviewed_by_admin_id`, `address_reviewed_at`, `latitude`, `longitude`, `area_id`, `restaurant_category_id`, `logo_url`, `cover_url`, `cuisine_tags`, `is_veg_only`, `opening_time`, `closing_time`, `working_days`, `delivery_radius_km`, `min_order_amount`, `gst_number`, `fssai_number`, `upi_id`, `description`, `status`, `rejection_reason`, `operational_status`, `temp_closed_until`, `auto_accept_orders`, `current_due`, `commission_percent`, `rating_avg`, `rating_count`, `offer_badge_text`, `created_at`, `updated_at`, `deleted_at`) VALUES
(1, 'Demo Tandoori House', 'Demo Owner', '9999999999', 'demo@qorix.test', NULL, '$2y$10$UJX/Z2yqJco.6XypLtMKiO.dBzXz5v5f/Z3Or40UGAD8McAEkiR/i', 'Near New Bus Stand, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72291622, 72.90665640, 16, NULL, NULL, NULL, 'North Indian,Tandoori', 0, '10:00:00', '23:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 0.00, 334, NULL, '2026-08-02 16:41:41', '2026-09-08 03:35:54', NULL),
(2, 'Burger King', 'Demo Owner', '9000000001', 'burgerking@qorix.demo', NULL, '$2y$10$lxDO/7PfpkCOdwDeYTeGqu0fyahdDEMJJqg7u9AnbT3owAO5ClubS', 'Near Government Hospital, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72609658, 72.90274144, 16, NULL, 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=70', 'Burgers,American,Fast Food', 0, '10:00:00', '23:30:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.10, 267, '50% OFF select items', '2026-08-05 02:49:20', '2026-09-08 03:35:54', NULL),
(3, 'Rominus Pizza And More', 'Demo Owner', '9000000002', 'rominus@qorix.demo', NULL, '$2y$10$NhcbOkQn7XOgIGAOC8VMgueMKu3Ya7d5v5UYDAj5nZ3XvCJWpJ/8S', 'Near Sachiya Mata Mandir, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72031838, 72.90997586, 16, NULL, 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=800&q=70', 'Pizza,Italian', 0, '11:00:00', '23:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 3.80, 4934, '60% OFF select items', '2026-08-05 02:49:20', '2026-09-08 03:35:54', NULL),
(4, 'La Pino\'z Pizza', 'Demo Owner', '9000000003', 'lapinoz@qorix.demo', NULL, '$2y$10$fvQTiIh2ShoQyTJ4bZYoyuM2V9Gry3zD0S51Og8CayAN0ZQroJxii', 'Near Railway Station, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72294000, 72.90140523, 16, NULL, 'https://images.unsplash.com/photo-1594007654729-407eedc4be65?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1594007654729-407eedc4be65?auto=format&fit=crop&w=800&q=70', 'Pizza,Italian', 0, '11:00:00', '23:30:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.00, 4472, '₹120 OFF above ₹199', '2026-08-05 02:49:20', '2026-09-08 03:35:54', NULL),
(5, 'Shahi Sabji Wala — The Food Of Fables', 'Demo Owner', '9000000004', 'shahisabjiwala@qorix.demo', NULL, '$2y$10$xLBiM76N87OC9QmP3yWuueZ2wB1UxKM8ow.5aAq0F1Cb14xXw6VxW', 'Near Osian Fort, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72554450, 72.90564955, 16, NULL, 'https://images.unsplash.com/photo-1601050690597-df0568f70950?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1601050690597-df0568f70950?auto=format&fit=crop&w=800&q=70', 'North Indian,Thali', 1, '10:00:00', '22:30:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.10, 2555, 'Items at ₹136', '2026-08-05 02:49:20', '2026-09-08 03:35:54', NULL),
(6, 'Jantawala Sweets & Restaurant', 'Demo Owner', '9000000005', 'jantawala@qorix.demo', NULL, '$2y$10$KNU5ZJ.HVZTt7gDFqH/50.zHwYDjR6tSTvOlqh5tKkP66dme3JKYW', 'Near Mahavir Circle, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72457369, 72.90426414, 16, NULL, 'https://images.unsplash.com/photo-1631452180519-c014fe946bc7?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1631452180519-c014fe946bc7?auto=format&fit=crop&w=800&q=70', 'North Indian,Sweets,Thali', 1, '09:00:00', '22:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 3.80, 3962, '₹80 OFF above ₹149', '2026-08-05 02:49:20', '2026-09-08 03:35:54', NULL),
(7, 'The Roll \'A\' Wrap', 'Demo Owner', '9000000006', 'rollawrap@qorix.demo', NULL, '$2y$10$Or2Hdbr3qimVsgHzT1zLM.mHSigwafVTJTH10PwYk.SEZ3h5iuJTW', 'Near Kali Devi Mandir, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72669604, 72.90817027, 16, NULL, 'https://images.unsplash.com/photo-1626700051175-6818013e1d4f?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1626700051175-6818013e1d4f?auto=format&fit=crop&w=800&q=70', 'Rolls,Wraps,Fast Food', 1, '11:00:00', '23:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.10, 2345, '50% OFF on select items', '2026-08-05 02:49:20', '2026-09-08 03:35:54', NULL),
(8, 'Hot Wheels', 'Demo Owner', '9000000007', 'hotwheels@qorix.demo', NULL, '$2y$10$bulpIroDY5xSlCW8hKhEveFSaWKFNcVsKMKF1u.ksd5cRvHEOPA8O', 'Near Osian Bypass Road, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72921063, 72.90048973, 16, NULL, 'https://images.unsplash.com/photo-1599487488170-d11ec9c172f0?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1599487488170-d11ec9c172f0?auto=format&fit=crop&w=800&q=70', 'Snacks,Chaat,Fast Food', 1, '12:00:00', '23:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.10, 4441, 'Extra 10% OFF', '2026-08-05 02:49:21', '2026-09-08 03:35:54', NULL),
(9, 'New Lucky Namkeen', 'Demo Owner', '9000000008', 'newlucky@qorix.demo', NULL, '$2y$10$2/q7ACGcoQCPXYZSOPIj.uIPPmyW4TJd0jt4FDbGrqCNSVDBs7vRG', 'Near Government School, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72336973, 72.90945297, 16, NULL, 'https://images.unsplash.com/photo-1606491956689-2ea866880c84?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1606491956689-2ea866880c84?auto=format&fit=crop&w=800&q=70', 'Snacks,Namkeen,Sweets', 1, '09:00:00', '21:30:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.30, 568, NULL, '2026-08-05 02:49:21', '2026-09-08 03:35:54', NULL),
(10, 'Dilip Fast Food', 'Demo Owner', '9000000009', 'dilipfastfood@qorix.demo', NULL, '$2y$10$u6ZbA/SUDaxNj7xsVg9Zd.B4xsUO.spsMROKriZDsgTJ0FutBjKhC', 'Near Surya Mandir, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72176450, 72.90488090, 16, NULL, 'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=800&q=70', 'Pizza,Fast Food', 1, '11:00:00', '23:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 3.80, 3718, '50% OFF select items', '2026-08-05 02:49:21', '2026-09-08 03:35:54', NULL),
(11, 'Nandi', 'Demo Owner', '9000000010', 'nandi@qorix.demo', NULL, '$2y$10$o2qW6vivZVbJO/z5q0Ke5eM2RRb4DgLCgwx7v9adQyLwZE1Wi/ysO', 'Near Police Station, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72556685, 72.90284685, 16, NULL, 'https://images.unsplash.com/photo-1589301760014-d929f3979dbc?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1589301760014-d929f3979dbc?auto=format&fit=crop&w=800&q=70', 'South Indian,North Indian', 1, '08:00:00', '22:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.30, 2286, '₹40 OFF above ₹149', '2026-08-05 02:49:21', '2026-09-08 03:35:54', NULL),
(12, 'Pavitras', 'Demo Owner', '9000000011', 'pavitras@qorix.demo', NULL, '$2y$10$hLZJa4BOvaBLSTnVntLxp.fv9spfYJ0nl.X6cd4Hpc6gUX0CZLYUW', 'Near Sand Dunes Point, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.73033658, 72.91129946, 16, NULL, 'https://images.unsplash.com/photo-1601315379734-6c0e8b1d5bb2?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1601315379734-6c0e8b1d5bb2?auto=format&fit=crop&w=800&q=70', 'North Indian,Punjabi,Thali', 1, '10:00:00', '22:30:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.30, 4876, NULL, '2026-08-05 02:49:21', '2026-09-08 03:35:54', NULL),
(13, 'Chopstix Chinese Corner', 'Demo Owner', '9000000012', 'chopstix@qorix.demo', NULL, '$2y$10$EoRH6d9FqGeoxIYuvQqMZ.dxc6i3C.Zb7pShRSTSo//rSiIE7M8by', 'Near New Bus Stand, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72320811, 72.90649568, 16, NULL, 'https://images.unsplash.com/photo-1585032226651-759b368d7246?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1585032226651-759b368d7246?auto=format&fit=crop&w=800&q=70', 'Chinese,Asian', 0, '12:00:00', '23:30:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.00, 2923, '30% OFF above ₹249', '2026-08-05 02:49:21', '2026-09-08 03:35:54', NULL),
(14, 'Sweet Treats Dessert House', 'Demo Owner', '9000000013', 'sweettreats@qorix.demo', NULL, '$2y$10$M8Q5748UmBROMCWk1gbe4uvviHZ.JeDPPbQCov.87K90YFRg8fzIu', 'Near Government Hospital, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72658523, 72.90359333, 16, NULL, 'https://images.unsplash.com/photo-1551024506-0bccd828d307?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1551024506-0bccd828d307?auto=format&fit=crop&w=800&q=70', 'Desserts,Bakery,Cafe', 1, '10:00:00', '23:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.40, 4589, 'Flat ₹50 OFF above ₹199', '2026-08-05 02:49:21', '2026-09-08 03:35:54', NULL),
(15, 'Biryani Central', 'Demo Owner', '9000000014', 'biryanicentral@qorix.demo', NULL, '$2y$10$spPfClz6daDiabVRN5PS8.FYGhGBH9WkZc5uuwBnY24NolR0926ji', 'Near Sachiya Mata Mandir, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72001063, 72.90990955, 16, NULL, 'https://images.unsplash.com/photo-1633945274405-b6c8069047b0?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1633945274405-b6c8069047b0?auto=format&fit=crop&w=800&q=70', 'Biryani,Mughlai,North Indian', 0, '11:00:00', '23:30:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.20, 4375, '20% OFF above ₹299', '2026-08-05 02:49:22', '2026-09-08 03:35:54', NULL),
(16, 'Chai Point Beverages', 'Demo Owner', '9000000015', 'chaipoint@qorix.demo', NULL, '$2y$10$GLUcWeWG0/HaobwoUCFxneyNPLTE87Y1XNq/tua8Dwqf/kCrM6SB2', 'Near Railway Station, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72201676, 72.90125315, 16, NULL, 'https://images.unsplash.com/photo-1544787219-7f47ccb76574?auto=format&fit=crop&w=800&q=70', 'https://images.unsplash.com/photo-1544787219-7f47ccb76574?auto=format&fit=crop&w=800&q=70', 'Beverages,Cafe,Snacks', 1, '07:00:00', '23:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.00, 3107, NULL, '2026-08-05 02:49:22', '2026-09-08 03:35:54', NULL),
(17, 'Spice Junction', NULL, NULL, 'spicejunction@qorixtest.com', NULL, '$2b$12$W9UUoNOVs0Gy2Z/eT583d.D63kZlk5XbRPG2zwPMt1Nb1SHAdw0s6', 'Near Osian Fort, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72494198, 72.90639982, 16, NULL, NULL, NULL, 'North Indian,Mughlai', 0, '00:00:00', '23:59:59', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.30, 2100, NULL, '2026-08-08 03:23:40', '2026-09-08 03:35:54', NULL),
(18, 'Urban Pizza Co', NULL, NULL, 'urbanpizzaco@qorixtest.com', NULL, '$2b$12$W9UUoNOVs0Gy2Z/eT583d.D63kZlk5XbRPG2zwPMt1Nb1SHAdw0s6', 'Near Mahavir Circle, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72417730, 72.90392108, 16, NULL, NULL, NULL, 'Pizza,Italian,Fast Food', 0, '00:00:00', '23:59:59', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.10, 3400, NULL, '2026-08-08 03:23:40', '2026-09-08 03:35:54', NULL),
(19, 'Dragon Wok', NULL, NULL, 'dragonwok@qorixtest.com', NULL, '$2b$12$W9UUoNOVs0Gy2Z/eT583d.D63kZlk5XbRPG2zwPMt1Nb1SHAdw0s6', 'Near Kali Devi Mandir, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72559405, 72.90749784, 16, NULL, NULL, NULL, 'Chinese,Asian', 0, '00:00:00', '23:59:59', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.20, 1800, NULL, '2026-08-08 03:23:40', '2026-09-08 03:35:54', NULL),
(20, 'Burger Barn', NULL, NULL, 'burgerbarn@qorixtest.com', NULL, '$2b$12$W9UUoNOVs0Gy2Z/eT583d.D63kZlk5XbRPG2zwPMt1Nb1SHAdw0s6', 'Near Osian Bypass Road, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72789532, 72.90136108, 16, NULL, NULL, NULL, 'American,Burgers,Fast Food', 0, '00:00:00', '23:59:59', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.00, 2650, NULL, '2026-08-08 03:23:41', '2026-09-08 03:35:53', NULL),
(21, 'South Spice Express', NULL, NULL, 'southspice@qorixtest.com', NULL, '$2b$12$W9UUoNOVs0Gy2Z/eT583d.D63kZlk5XbRPG2zwPMt1Nb1SHAdw0s6', 'Near Government School, Osian, Jodhpur', NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72392252, 72.90878414, 16, NULL, NULL, NULL, 'South Indian', 1, '00:00:00', '23:59:59', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'open', NULL, 0, 0.00, 15.00, 4.50, 3900, NULL, '2026-08-08 03:23:41', '2026-09-08 03:35:54', NULL),
(22, 'Test Restaurant', 'Test Owner', '9999999999', 'test@anydrop.com', NULL, '$2b$12$t9Tyo/guan4zeTCEDWyo/e6rK0tZHk.rf9apAcVDbCh67MXHPFBUa', 'Test Address, QA City', NULL, NULL, NULL, 'none', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 0, '09:00:00', '23:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'suspended', 'Nothing', 'open', NULL, 0, 0.00, 15.00, 0.00, 0, NULL, '2026-08-14 10:39:34', '2026-08-23 15:16:05', NULL),
(24, 'Altaf Khan', 'Demo Owner', '9999999999', 'demo@anydrop.test', 'dLfO6Zs0SMOmZjNEvc-jwz:APA91bESJ-8FpW9ylQMhlvnD-shE_NnsRp7_TZJzcrWUiI0uUgalvko2c3LYNydzNZSoBfyUFEBd064350RLuPdvqBKa3YGVfgV81VfSed-D2vJNkEt7SiI', '$2y$10$MUEpfhUc9nlhJkoN.aQKmOq2qfqqd0WfA4NYaILjkNlUd/RQOUWyS', 'PWF7+X59, Ramdevra, Osian, Rajasthan 342303, India', 'PWF7+X59, Ramdevra, Osian, Rajasthan 342303, India', 26.72469000, 72.91303833, 'pending', NULL, NULL, NULL, 26.72469000, 72.91303833, 16, NULL, 'uploads/restaurant_logos/logo_24_1786961059_c90ddbff.jpg', NULL, 'altafkhan', 0, '08:00:00', '23:00:00', '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, 'Test', 'approved', NULL, 'open', NULL, 0, 20.15, 15.00, 4.50, 2, NULL, '2026-08-15 05:10:29', '2026-09-12 03:56:50', NULL),
(25, 'Technical Altaf', 'Altaf', '7240702343', 'altafbhaiosian1@gmail.com', 'fxg_R-uBSxi_qI1qYiLr5f:APA91bEJhLIhYOrmFIepzNyf3WMpxB2mhHTmZfgQGaCS6u6V2KmWxpvRlL9lVkbf6nA-_Nu4_KhDLGA0lHv84EJAg4yDveoqZJYnHG39dEfuNciyCRQKTtc', '$2y$10$S5d1lkNN9c/a47hNMTFbH.FdtMvmzIQI5LNuRewbKmxawDXReK85C', NULL, NULL, NULL, NULL, 'none', NULL, NULL, NULL, 26.72129990, 72.91660007, 16, NULL, NULL, NULL, NULL, 0, NULL, NULL, '1,2,3,4,5,6,7', 5.0, 1.00, NULL, NULL, NULL, NULL, 'approved', NULL, 'busy', NULL, 0, 0.00, 15.00, 0.00, 0, NULL, '2026-08-30 12:43:33', '2026-08-30 12:44:30', NULL);

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_bank_details`
--

CREATE TABLE `restaurant_bank_details` (
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `account_holder_name` varchar(100) NOT NULL,
  `bank_name` varchar(100) NOT NULL,
  `account_number` varchar(30) NOT NULL,
  `ifsc_code` varchar(15) NOT NULL,
  `upi_id` varchar(100) DEFAULT NULL,
  `verification_status` enum('pending','verified','rejected') NOT NULL DEFAULT 'pending',
  `admin_remarks` varchar(255) DEFAULT NULL,
  `verified_by_admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `verified_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_banners`
--

CREATE TABLE `restaurant_banners` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `image_url` varchar(255) NOT NULL,
  `sort_order` int(11) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `restaurant_banners`
--

INSERT INTO `restaurant_banners` (`id`, `restaurant_id`, `image_url`, `sort_order`, `created_at`) VALUES
(1, 24, 'uploads/restaurant_banners/banner_24_1786986966_5caca6e0.jpg', 0, '2026-08-17 17:16:06'),
(2, 24, 'uploads/restaurant_banners/banner_24_1786986974_26d557ee.jpg', 1, '2026-08-17 17:16:14');

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_categories`
--

CREATE TABLE `restaurant_categories` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(60) NOT NULL,
  `slug` varchar(60) NOT NULL,
  `icon_url` varchar(255) DEFAULT NULL,
  `sort_order` smallint(6) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `restaurant_categories`
--

INSERT INTO `restaurant_categories` (`id`, `name`, `slug`, `icon_url`, `sort_order`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 'Restaurant', 'restaurant', NULL, 1, 1, '2026-08-22 03:12:22', '2026-08-22 03:12:22'),
(2, 'Cafe', 'cafe', NULL, 2, 1, '2026-08-22 03:12:22', '2026-08-22 03:12:22'),
(3, 'Bakery', 'bakery', NULL, 3, 1, '2026-08-22 03:12:22', '2026-08-22 03:12:22'),
(4, 'Sweet Shop', 'sweet-shop', NULL, 4, 1, '2026-08-22 03:12:22', '2026-08-22 03:12:22'),
(5, 'Pharmacy', 'pharmacy', NULL, 5, 1, '2026-08-22 03:12:22', '2026-08-22 03:12:22'),
(6, 'Grocery', 'grocery', NULL, 6, 1, '2026-08-22 03:12:22', '2026-08-22 03:12:22');

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_closures`
--

CREATE TABLE `restaurant_closures` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `closure_type` enum('date_range','weekly_recurring') NOT NULL,
  `start_date` date DEFAULT NULL,
  `end_date` date DEFAULT NULL,
  `day_of_week` tinyint(3) UNSIGNED DEFAULT NULL,
  `reason` varchar(255) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_due_ledger`
--

CREATE TABLE `restaurant_due_ledger` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED DEFAULT NULL,
  `restaurant_payment_id` bigint(20) UNSIGNED DEFAULT NULL,
  `entry_type` enum('commission_cod','payout_payable','platform_fee','settlement_to_restaurant','settlement_from_restaurant','manual_adjustment') NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `running_balance` decimal(10,2) NOT NULL,
  `note` varchar(255) DEFAULT NULL,
  `created_by` enum('system','admin') NOT NULL DEFAULT 'system',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `restaurant_due_ledger`
--

INSERT INTO `restaurant_due_ledger` (`id`, `restaurant_id`, `order_id`, `restaurant_payment_id`, `entry_type`, `amount`, `running_balance`, `note`, `created_by`, `created_at`) VALUES
(1, 24, 56, NULL, 'payout_payable', -0.85, -0.85, 'Order QRX-BA4P4Q — online payout owed to restaurant', 'system', '2026-08-23 15:17:21'),
(2, 24, 57, NULL, 'payout_payable', -0.85, -1.70, 'Order QRX-FYGG48 — online payout owed to restaurant', 'system', '2026-08-23 16:23:36'),
(3, 24, 58, NULL, 'payout_payable', -0.85, -2.55, 'Order QRX-CC9J9K — online payout owed to restaurant', 'system', '2026-08-24 05:29:33'),
(4, 24, 59, NULL, 'payout_payable', -0.85, -3.40, 'Order QRX-VDLJSX — online payout owed to restaurant', 'system', '2026-08-25 15:42:00'),
(5, 24, 62, NULL, 'payout_payable', 29.50, 26.10, 'Order QRX-ZAZM2D — online payout owed to restaurant', 'system', '2026-08-26 04:33:51'),
(6, 24, 64, NULL, 'payout_payable', -0.85, 25.25, 'Order QRX-2AP6X3 — online payout owed to restaurant', 'system', '2026-08-31 05:55:54'),
(7, 24, 65, NULL, 'payout_payable', -0.85, 24.40, 'Order QRX-TVQHFV — online payout owed to restaurant', 'system', '2026-09-06 07:54:27'),
(8, 24, 66, NULL, 'payout_payable', -0.85, 23.55, 'Order QRX-Z5D9ZS — online payout owed to restaurant', 'system', '2026-09-08 03:43:16'),
(9, 24, 67, NULL, 'payout_payable', -0.85, 22.70, 'Order QRX-ZUSBK2 — online payout owed to restaurant', 'system', '2026-09-11 04:03:15'),
(10, 24, 68, NULL, 'payout_payable', -0.85, 21.85, 'Order QRX-BGZM9S — online payout owed to restaurant', 'system', '2026-09-12 03:33:06'),
(11, 24, 69, NULL, 'payout_payable', -0.85, 21.00, 'Order QRX-LSCEJK — online payout owed to restaurant', 'system', '2026-09-12 03:43:31'),
(12, 24, 70, NULL, 'payout_payable', -0.85, 20.15, 'Order QRX-JEBDCG — online payout owed to restaurant', 'system', '2026-09-12 03:56:50');

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_gallery_photos`
--

CREATE TABLE `restaurant_gallery_photos` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `image_url` varchar(255) NOT NULL,
  `dish_name` varchar(150) DEFAULT NULL,
  `price` decimal(8,2) DEFAULT NULL,
  `sort_order` smallint(6) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `restaurant_gallery_photos`
--

INSERT INTO `restaurant_gallery_photos` (`id`, `restaurant_id`, `image_url`, `dish_name`, `price`, `sort_order`, `created_at`) VALUES
(16, 17, 'https://images.unsplash.com/photo-1603894584373-5ac82b2ae398?w=800&q=80', 'Paneer Tikka', 189.00, 1, '2026-08-08 06:39:22'),
(17, 17, 'https://images.unsplash.com/photo-1588166524941-3bf61a9c41db?w=800&q=80', 'Butter Chicken', 249.00, 2, '2026-08-08 06:39:22'),
(18, 17, 'https://images.unsplash.com/photo-1626777553635-be6b4b2c9dd6?w=800&q=80', 'Dal Makhani', 179.00, 3, '2026-08-08 06:39:22'),
(19, 18, 'https://images.unsplash.com/photo-1574071318508-1cdbab80d002?w=800&q=80', 'Margherita', 199.00, 1, '2026-08-08 06:39:22'),
(20, 18, 'https://images.unsplash.com/photo-1628840042765-356cda07504e?w=800&q=80', 'Chicken Pepperoni', 299.00, 2, '2026-08-08 06:39:22'),
(21, 18, 'https://images.unsplash.com/photo-1594007654729-407eedc4be65?w=800&q=80', 'Farmhouse', 249.00, 3, '2026-08-08 06:39:22'),
(22, 19, 'https://images.unsplash.com/photo-1585032226651-759b368d7246?w=800&q=80', 'Chilli Chicken', 219.00, 1, '2026-08-08 06:39:22'),
(23, 19, 'https://images.unsplash.com/photo-1585238342024-78d387f4a707?w=800&q=80', 'Veg Fried Rice', 149.00, 2, '2026-08-08 06:39:22'),
(24, 19, 'https://images.unsplash.com/photo-1552611052-33e04de081de?w=800&q=80', 'Hot & Sour Soup', 99.00, 3, '2026-08-08 06:39:22'),
(25, 20, 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?w=800&q=80', 'Double Cheese Burger', 199.00, 1, '2026-08-08 06:39:22'),
(26, 20, 'https://images.unsplash.com/photo-1550547660-d9450f859349?w=800&q=80', 'Grilled Chicken Burger', 159.00, 2, '2026-08-08 06:39:22'),
(27, 20, 'https://images.unsplash.com/photo-1541592106381-b31e9677c0e5?w=800&q=80', 'French Fries', 89.00, 3, '2026-08-08 06:39:22'),
(28, 21, 'https://images.unsplash.com/photo-1668236543090-82eba5ee5976?w=800&q=80', 'Masala Dosa', 99.00, 1, '2026-08-08 06:39:22'),
(29, 21, 'https://images.unsplash.com/photo-1589301760014-d929f3979dbc?w=800&q=80', 'Idli Sambar', 79.00, 2, '2026-08-08 06:39:22'),
(30, 21, 'https://images.unsplash.com/photo-1626132647523-66b1c7f8f9e8?w=800&q=80', 'Medu Vada', 69.00, 3, '2026-08-08 06:39:22'),
(31, 2, 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=70', 'Whopper', 229.00, 1, '2026-08-08 07:10:25'),
(32, 2, 'https://images.unsplash.com/photo-1571091718767-18b5b1457add?auto=format&fit=crop&w=800&q=70', 'Veg Whopper', 189.00, 2, '2026-08-08 07:10:25'),
(33, 2, 'https://images.unsplash.com/photo-1550547660-d9450f859349?auto=format&fit=crop&w=800&q=70', 'Crispy Veg Burger', 129.00, 3, '2026-08-08 07:10:25'),
(34, 2, 'https://images.unsplash.com/photo-1573080496219-bb080dd4f877?auto=format&fit=crop&w=800&q=70', 'Peri Peri Fries', 99.00, 4, '2026-08-08 07:10:25'),
(35, 3, 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=800&q=70', 'Farmhouse Pizza', 249.00, 1, '2026-08-08 07:10:25'),
(36, 3, 'https://images.unsplash.com/photo-1548365328-9f547fb0953b?auto=format&fit=crop&w=800&q=70', 'Mini Pizza Trio', 199.00, 2, '2026-08-08 07:10:25'),
(37, 4, 'https://images.unsplash.com/photo-1594007654729-407eedc4be65?auto=format&fit=crop&w=800&q=70', 'Cheese Burst Pizza', 299.00, 1, '2026-08-08 07:10:25'),
(38, 4, 'https://images.unsplash.com/photo-1628840042765-356cda07504e?auto=format&fit=crop&w=800&q=70', 'Pepperoni Pizza', 349.00, 2, '2026-08-08 07:10:25'),
(39, 4, 'https://images.unsplash.com/photo-1571407970349-bc81e7e96d47?auto=format&fit=crop&w=800&q=70', 'Paneer Tikka Pizza', 279.00, 3, '2026-08-08 07:10:25'),
(40, 5, 'https://images.unsplash.com/photo-1631452180519-c014fe946bc7?auto=format&fit=crop&w=800&q=70', 'Shahi Paneer Kebab', 136.00, 1, '2026-08-08 07:10:25'),
(41, 5, 'https://images.unsplash.com/photo-1546833999-b9f581a1996d?auto=format&fit=crop&w=800&q=70', 'Deluxe Veg Thali', 179.00, 2, '2026-08-08 07:10:25'),
(42, 6, 'https://images.unsplash.com/photo-1601050690597-df0568f70950?auto=format&fit=crop&w=800&q=70', 'Rajasthani Thali', 189.00, 1, '2026-08-08 07:10:25'),
(43, 6, 'https://images.unsplash.com/photo-1606491956689-2ea866880c84?auto=format&fit=crop&w=800&q=70', 'Dhokla Chaat', 89.00, 2, '2026-08-08 07:10:25'),
(44, 7, 'https://images.unsplash.com/photo-1626700051175-6818013e1d4f?auto=format&fit=crop&w=800&q=70', 'Paneer Roll', 99.00, 1, '2026-08-08 07:10:25'),
(45, 7, 'https://images.unsplash.com/photo-1621996346565-e3dbc353d2e5?auto=format&fit=crop&w=800&q=70', 'Cheese Corn Roll', 109.00, 2, '2026-08-08 07:10:25'),
(46, 7, 'https://images.unsplash.com/photo-1600628421066-f6bda6a7b976?auto=format&fit=crop&w=800&q=70', 'Veg Kathi Roll', 89.00, 3, '2026-08-08 07:10:25'),
(47, 8, 'https://images.unsplash.com/photo-1599487488170-d11ec9c172f0?auto=format&fit=crop&w=800&q=70', 'Veg Seekh Kebab', 149.00, 1, '2026-08-08 07:10:25'),
(48, 8, 'https://images.unsplash.com/photo-1606491956689-2ea866880c84?auto=format&fit=crop&w=800&q=70', 'Mixed Namkeen Platter', 129.00, 2, '2026-08-08 07:10:25'),
(49, 9, 'https://images.unsplash.com/photo-1601050690597-df0568f70950?auto=format&fit=crop&w=800&q=70', 'Samosa Kachori Combo', 79.00, 1, '2026-08-08 07:10:25'),
(50, 10, 'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=800&q=70', 'Veggie Delight Pizza', 189.00, 1, '2026-08-08 07:10:25'),
(51, 11, 'https://images.unsplash.com/photo-1589301760014-d929f3979dbc?auto=format&fit=crop&w=800&q=70', 'Masala Dosa', 99.00, 1, '2026-08-08 07:10:25'),
(52, 11, 'https://images.unsplash.com/photo-1630383249896-424e482df921?auto=format&fit=crop&w=800&q=70', 'Rava Uttapam', 89.00, 2, '2026-08-08 07:10:25'),
(53, 11, 'https://images.unsplash.com/photo-1589301773859-3b5c7a1e8c7c?auto=format&fit=crop&w=800&q=70', 'Idli Sambar (4 pcs)', 79.00, 3, '2026-08-08 07:10:25'),
(54, 12, 'https://images.unsplash.com/photo-1546833999-b9f581a1996d?auto=format&fit=crop&w=800&q=70', 'Dal Makhani', 210.00, 1, '2026-08-08 07:10:25'),
(55, 12, 'https://images.unsplash.com/photo-1631452180519-c014fe946bc7?auto=format&fit=crop&w=800&q=70', 'Paneer Butter Masala', 249.00, 2, '2026-08-08 07:10:25'),
(56, 13, 'https://images.unsplash.com/photo-1585032226651-759b368d7246?auto=format&fit=crop&w=800&q=70', 'Veg Hakka Noodles', 179.00, 1, '2026-08-08 07:10:25'),
(57, 13, 'https://images.unsplash.com/photo-1626200926749-2a0ffcaa9c4d?auto=format&fit=crop&w=800&q=70', 'Chilli Chicken', 249.00, 2, '2026-08-08 07:10:25'),
(58, 13, 'https://images.unsplash.com/photo-1626200419199-391ae4be7a41?auto=format&fit=crop&w=800&q=70', 'Veg Manchurian', 189.00, 3, '2026-08-08 07:10:25'),
(59, 14, 'https://images.unsplash.com/photo-1551024506-0bccd828d307?auto=format&fit=crop&w=800&q=70', 'Chocolate Truffle Cake Slice', 129.00, 1, '2026-08-08 07:10:25'),
(60, 14, 'https://images.unsplash.com/photo-1571877227200-a0d98ea607e9?auto=format&fit=crop&w=800&q=70', 'Tiramisu', 159.00, 2, '2026-08-08 07:10:25'),
(61, 14, 'https://images.unsplash.com/photo-1586985289906-406988974504?auto=format&fit=crop&w=800&q=70', 'Red Velvet Pastry', 119.00, 3, '2026-08-08 07:10:25'),
(62, 15, 'https://images.unsplash.com/photo-1633945274405-b6c8069047b0?auto=format&fit=crop&w=800&q=70', 'Chicken Dum Biryani', 259.00, 1, '2026-08-08 07:10:25'),
(63, 15, 'https://images.unsplash.com/photo-1631515243349-e0cb75fb8d3a?auto=format&fit=crop&w=800&q=70', 'Mutton Biryani', 299.00, 2, '2026-08-08 07:10:25'),
(64, 15, 'https://images.unsplash.com/photo-1589302168068-964664d93dc0?auto=format&fit=crop&w=800&q=70', 'Veg Biryani', 199.00, 3, '2026-08-08 07:10:25'),
(65, 16, 'https://images.unsplash.com/photo-1544787219-7f47ccb76574?auto=format&fit=crop&w=800&q=70', 'Masala Chai', 29.00, 1, '2026-08-08 07:10:25'),
(66, 16, 'https://images.unsplash.com/photo-1461023058943-07fcbe16d735?auto=format&fit=crop&w=800&q=70', 'Cold Coffee', 89.00, 2, '2026-08-08 07:10:25'),
(67, 16, 'https://images.unsplash.com/photo-1621263764928-df1444c5e859?auto=format&fit=crop&w=800&q=70', 'Fresh Lime Soda', 49.00, 3, '2026-08-08 07:10:25');

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_offers`
--

CREATE TABLE `restaurant_offers` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `title` varchar(120) NOT NULL,
  `description` varchar(255) DEFAULT NULL,
  `sort_order` int(11) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `restaurant_offers`
--

INSERT INTO `restaurant_offers` (`id`, `restaurant_id`, `title`, `description`, `sort_order`, `is_active`, `created_at`) VALUES
(1, 1, 'Free delivery on orders above ₹149', NULL, 0, 1, '2026-08-09 08:38:01'),
(2, 1, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 1, 1, '2026-08-09 08:38:01'),
(3, 2, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 0, 1, '2026-08-09 08:38:01'),
(4, 2, 'Free delivery on orders above ₹149', NULL, 1, 1, '2026-08-09 08:38:01'),
(5, 3, 'Free delivery on orders above ₹149', NULL, 0, 1, '2026-08-09 08:38:01'),
(6, 3, '20% OFF on weekdays', 'Mon–Fri, 12 PM–4 PM', 1, 1, '2026-08-09 08:38:01'),
(7, 4, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 0, 1, '2026-08-09 08:38:01'),
(8, 4, 'Flat ₹50 OFF on your first order', 'Use code FIRST50', 1, 1, '2026-08-09 08:38:01'),
(9, 5, '20% OFF on weekdays', 'Mon–Fri, 12 PM–4 PM', 0, 1, '2026-08-09 08:38:01'),
(10, 5, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 1, 1, '2026-08-09 08:38:01'),
(11, 6, '20% OFF on weekdays', 'Mon–Fri, 12 PM–4 PM', 0, 1, '2026-08-09 08:38:01'),
(12, 6, 'Flat ₹50 OFF on your first order', 'Use code FIRST50', 1, 1, '2026-08-09 08:38:01'),
(13, 7, 'Free delivery on orders above ₹149', NULL, 0, 1, '2026-08-09 08:38:01'),
(14, 7, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 1, 1, '2026-08-09 08:38:01'),
(15, 8, 'Flat ₹50 OFF on your first order', 'Use code FIRST50', 0, 1, '2026-08-09 08:38:01'),
(16, 8, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 1, 1, '2026-08-09 08:38:01'),
(17, 9, '20% OFF on weekdays', 'Mon–Fri, 12 PM–4 PM', 0, 1, '2026-08-09 08:38:01'),
(18, 9, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 1, 1, '2026-08-09 08:38:01'),
(19, 10, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 0, 1, '2026-08-09 08:38:01'),
(20, 10, 'Free delivery on orders above ₹149', NULL, 1, 1, '2026-08-09 08:38:01'),
(21, 11, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 0, 1, '2026-08-09 08:38:01'),
(22, 11, 'Flat ₹50 OFF on your first order', 'Use code FIRST50', 1, 1, '2026-08-09 08:38:01'),
(23, 12, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 0, 1, '2026-08-09 08:38:01'),
(24, 12, 'Flat ₹50 OFF on your first order', 'Use code FIRST50', 1, 1, '2026-08-09 08:38:01'),
(25, 13, 'Free delivery on orders above ₹149', NULL, 0, 1, '2026-08-09 08:38:01'),
(26, 13, '20% OFF on weekdays', 'Mon–Fri, 12 PM–4 PM', 1, 1, '2026-08-09 08:38:01'),
(27, 14, '20% OFF on weekdays', 'Mon–Fri, 12 PM–4 PM', 0, 1, '2026-08-09 08:38:01'),
(28, 14, 'Free delivery on orders above ₹149', NULL, 1, 1, '2026-08-09 08:38:01'),
(29, 15, '20% OFF on weekdays', 'Mon–Fri, 12 PM–4 PM', 0, 1, '2026-08-09 08:38:01'),
(30, 15, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 1, 1, '2026-08-09 08:38:01'),
(31, 16, 'Free delivery on orders above ₹149', NULL, 0, 1, '2026-08-09 08:38:01'),
(32, 16, 'Flat ₹50 OFF on your first order', 'Use code FIRST50', 1, 1, '2026-08-09 08:38:01'),
(33, 17, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 0, 1, '2026-08-09 08:38:01'),
(34, 17, 'Flat ₹50 OFF on your first order', 'Use code FIRST50', 1, 1, '2026-08-09 08:38:01'),
(35, 18, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 0, 1, '2026-08-09 08:38:01'),
(36, 18, '20% OFF on weekdays', 'Mon–Fri, 12 PM–4 PM', 1, 1, '2026-08-09 08:38:01'),
(37, 19, 'Free delivery on orders above ₹149', NULL, 0, 1, '2026-08-09 08:38:01'),
(38, 19, '60% OFF up to ₹120', 'Use code WELCOME60 · valid on orders above ₹199', 1, 1, '2026-08-09 08:38:01'),
(39, 20, 'Free delivery on orders above ₹149', NULL, 0, 1, '2026-08-09 08:38:01'),
(40, 20, 'Flat ₹50 OFF on your first order', 'Use code FIRST50', 1, 1, '2026-08-09 08:38:01'),
(41, 21, 'Flat ₹50 OFF on your first order', 'Use code FIRST50', 0, 1, '2026-08-09 08:38:01'),
(42, 21, '20% OFF on weekdays', 'Mon–Fri, 12 PM–4 PM', 1, 1, '2026-08-09 08:38:01');

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_payments`
--

CREATE TABLE `restaurant_payments` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `payment_reference` varchar(100) DEFAULT NULL,
  `verified_by_admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `verified_at` timestamp NULL DEFAULT NULL,
  `status` enum('pending','verified','rejected') NOT NULL DEFAULT 'pending',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `direction` enum('admin_to_restaurant','restaurant_to_admin') NOT NULL DEFAULT 'admin_to_restaurant',
  `utr_number` varchar(30) DEFAULT NULL,
  `screenshot_url` varchar(255) DEFAULT NULL,
  `remarks` varchar(255) DEFAULT NULL,
  `payment_date` date DEFAULT NULL,
  `settled_by_admin_id` bigint(20) UNSIGNED DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_payment_orders`
--

CREATE TABLE `restaurant_payment_orders` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `payment_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_staff`
--

CREATE TABLE `restaurant_staff` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(100) NOT NULL,
  `username` varchar(50) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `role` enum('manager','kitchen','cashier') NOT NULL DEFAULT 'kitchen',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted_at` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `restaurant_staff`
--

INSERT INTO `restaurant_staff` (`id`, `restaurant_id`, `name`, `username`, `password_hash`, `role`, `is_active`, `created_at`, `updated_at`, `deleted_at`) VALUES
(1, 25, 'Altaf', 'altaf', '$2y$10$QK9DSt.BMLwOxgWvg/sVs.C9WgTO3LStkQdqFp42MKZJwEfpgrwkq', 'manager', 1, '2026-08-30 13:22:48', '2026-08-30 13:22:54', NULL),
(2, 24, 'Altaf', 'djdjdjfj', '$2y$10$oV1k/ckS1DZj0hUzgjQaH.DbBQ4T/ZnhepKa3XID0L6eE.zdjQCyq', 'manager', 1, '2026-08-30 13:29:56', '2026-08-31 09:08:46', NULL),
(3, 24, 'Admin', 'admin', '$2y$10$T9nM1CplDaOAmMW6xxbn6eR1oH6VYmSrP1PeHN5R0p4FZoR5/eH/q', 'cashier', 1, '2026-08-31 09:10:30', '2026-09-01 03:57:56', NULL),
(4, 24, 'Djfjr', 'altat', '$2y$10$mOHR8Migz7Jtegr9UxMyUOUBPPZQpXiojyLYP55Yf.DHmPrSrPmIy', 'manager', 1, '2026-08-31 09:10:40', '2026-08-31 09:10:48', '2026-08-31 09:10:48');

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_tags`
--

CREATE TABLE `restaurant_tags` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `name` varchar(60) NOT NULL,
  `slug` varchar(60) NOT NULL,
  `icon_url` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `restaurant_tags`
--

INSERT INTO `restaurant_tags` (`id`, `name`, `slug`, `icon_url`, `created_at`) VALUES
(1, 'Near & Fast', 'near_fast', NULL, '2026-08-05 02:47:17'),
(2, 'Pure Veg', 'pure_veg', NULL, '2026-08-05 02:47:17'),
(3, 'Under ₹200', 'under_200', NULL, '2026-08-05 02:47:17'),
(4, 'Extra 10% OFF (Gold)', 'gold_extra_10', NULL, '2026-08-05 02:47:17'),
(5, 'Frequently reordered', 'frequently_reordered', NULL, '2026-08-09 08:06:38'),
(6, 'No packaging charges', 'no_packaging_charges', NULL, '2026-08-09 08:06:38');

-- --------------------------------------------------------

--
-- Table structure for table `restaurant_tag_map`
--

CREATE TABLE `restaurant_tag_map` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_tag_id` bigint(20) UNSIGNED NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `restaurant_tag_map`
--

INSERT INTO `restaurant_tag_map` (`id`, `restaurant_id`, `restaurant_tag_id`) VALUES
(22, 1, 5),
(23, 1, 6),
(1, 2, 1),
(24, 2, 5),
(25, 3, 5),
(2, 4, 1),
(26, 4, 5),
(27, 4, 6),
(3, 5, 1),
(4, 5, 2),
(28, 5, 5),
(5, 6, 1),
(6, 6, 2),
(29, 6, 6),
(7, 7, 1),
(8, 7, 2),
(30, 7, 6),
(9, 8, 2),
(10, 8, 4),
(31, 8, 5),
(11, 9, 2),
(32, 9, 5),
(12, 10, 2),
(33, 10, 5),
(34, 10, 6),
(13, 11, 1),
(14, 11, 2),
(35, 11, 5),
(36, 11, 6),
(15, 12, 2),
(37, 12, 5),
(38, 12, 6),
(16, 13, 1),
(39, 13, 5),
(40, 13, 6),
(17, 14, 2),
(41, 14, 5),
(42, 14, 6),
(18, 15, 1),
(43, 15, 5),
(44, 15, 6),
(19, 16, 1),
(20, 16, 2),
(45, 17, 5),
(46, 17, 6),
(47, 20, 5),
(21, 21, 2),
(48, 21, 5),
(49, 21, 6);

-- --------------------------------------------------------

--
-- Table structure for table `reviews`
--

CREATE TABLE `reviews` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED NOT NULL,
  `rider_id` bigint(20) UNSIGNED DEFAULT NULL,
  `restaurant_rating` tinyint(4) DEFAULT NULL,
  `food_rating` tinyint(4) DEFAULT NULL,
  `delivery_rating` tinyint(4) DEFAULT NULL,
  `comment` text,
  `restaurant_reply` text,
  `is_reported` tinyint(1) NOT NULL DEFAULT '0',
  `moderation_status` enum('visible','hidden') NOT NULL DEFAULT 'visible',
  `hidden_reason` varchar(255) DEFAULT NULL,
  `moderated_by` bigint(20) UNSIGNED DEFAULT NULL,
  `moderated_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `reviews`
--

INSERT INTO `reviews` (`id`, `order_id`, `customer_id`, `restaurant_id`, `rider_id`, `restaurant_rating`, `food_rating`, `delivery_rating`, `comment`, `restaurant_reply`, `is_reported`, `moderation_status`, `hidden_reason`, `moderated_by`, `moderated_at`, `created_at`) VALUES
(1, 67, 3, 24, 1, 4, 5, 5, 'Good', NULL, 0, 'visible', NULL, NULL, NULL, '2026-09-11 04:07:56'),
(2, 69, 3, 24, 1, 5, 5, 5, NULL, NULL, 0, 'visible', NULL, NULL, NULL, '2026-09-12 03:46:51');

-- --------------------------------------------------------

--
-- Table structure for table `review_reports`
--

CREATE TABLE `review_reports` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `review_id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED DEFAULT NULL,
  `restaurant_id` bigint(20) UNSIGNED DEFAULT NULL,
  `reason` varchar(255) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `riders`
--

CREATE TABLE `riders` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `restaurant_id` bigint(20) UNSIGNED DEFAULT NULL,
  `name` varchar(100) NOT NULL,
  `email` varchar(150) DEFAULT NULL,
  `username` varchar(50) DEFAULT NULL,
  `password_hash` varchar(255) DEFAULT NULL,
  `mobile` varchar(15) DEFAULT NULL,
  `vehicle_type` varchar(30) DEFAULT NULL,
  `vehicle_number` varchar(20) DEFAULT NULL,
  `vehicle_doc_url` varchar(255) DEFAULT NULL,
  `id_doc_url` varchar(255) DEFAULT NULL,
  `profile_photo_url` varchar(255) DEFAULT NULL,
  `documents_status` enum('not_submitted','pending','verified','rejected') NOT NULL DEFAULT 'not_submitted',
  `documents_reject_reason` varchar(255) DEFAULT NULL,
  `documents_submitted_at` timestamp NULL DEFAULT NULL,
  `documents_verified_by_admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `documents_verified_at` timestamp NULL DEFAULT NULL,
  `service_area_id` bigint(20) UNSIGNED DEFAULT NULL,
  `latitude` decimal(10,8) DEFAULT NULL,
  `longitude` decimal(11,8) DEFAULT NULL,
  `is_online` tinyint(1) NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `status` enum('pending','approved','rejected','suspended') NOT NULL DEFAULT 'pending',
  `rejection_reason` varchar(255) DEFAULT NULL,
  `cod_cash_held` decimal(10,2) NOT NULL DEFAULT '0.00',
  `earnings_balance` decimal(10,2) NOT NULL DEFAULT '0.00',
  `last_lat` decimal(10,8) DEFAULT NULL,
  `last_lng` decimal(11,8) DEFAULT NULL,
  `last_location_at` timestamp NULL DEFAULT NULL,
  `fcm_token` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted_at` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `riders`
--

INSERT INTO `riders` (`id`, `restaurant_id`, `name`, `email`, `username`, `password_hash`, `mobile`, `vehicle_type`, `vehicle_number`, `vehicle_doc_url`, `id_doc_url`, `profile_photo_url`, `documents_status`, `documents_reject_reason`, `documents_submitted_at`, `documents_verified_by_admin_id`, `documents_verified_at`, `service_area_id`, `latitude`, `longitude`, `is_online`, `is_active`, `status`, `rejection_reason`, `cod_cash_held`, `earnings_balance`, `last_lat`, `last_lng`, `last_location_at`, `fcm_token`, `created_at`, `updated_at`, `deleted_at`) VALUES
(1, NULL, 'Altaf', 'altafkhanosian1@gmail.com', NULL, NULL, '7240702343', 'bike', 'RJ19TA2999', NULL, '2abc4570d8a928556b304cda7d5e3632.jpg', NULL, 'verified', NULL, '2026-09-08 03:39:48', 1, '2026-09-08 03:40:54', 16, NULL, NULL, 1, 1, 'approved', NULL, 0.00, 60.00, 26.72548670, 72.91281500, '2026-09-12 03:48:24', 'eULiLtYaS-iY8HaKOq0d7M:APA91bFfWADKwbSp0sZ8k3KOKKUyGO4QP8mZRiascwnbbU5YWm-jhwajIkJ5T_nsnVdrbwkub0_PZ5EilUB-HwJF06q2CQdun_8jE6ZLxuo0kSL3B07xqZE', '2026-09-04 03:50:00', '2026-09-12 03:48:24', NULL);

-- --------------------------------------------------------

--
-- Table structure for table `rider_bank_details`
--

CREATE TABLE `rider_bank_details` (
  `rider_id` bigint(20) UNSIGNED NOT NULL,
  `account_holder_name` varchar(100) NOT NULL,
  `bank_name` varchar(100) DEFAULT NULL,
  `account_number` varchar(30) DEFAULT NULL,
  `ifsc_code` varchar(15) DEFAULT NULL,
  `upi_id` varchar(100) DEFAULT NULL,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `rider_bank_details`
--

INSERT INTO `rider_bank_details` (`rider_id`, `account_holder_name`, `bank_name`, `account_number`, `ifsc_code`, `upi_id`, `updated_at`) VALUES
(1, 'altaf', NULL, NULL, NULL, '7240702343@pytes', '2026-09-11 03:57:21');

-- --------------------------------------------------------

--
-- Table structure for table `rider_cod_ledger`
--

CREATE TABLE `rider_cod_ledger` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `rider_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED DEFAULT NULL,
  `payment_transaction_id` bigint(20) UNSIGNED DEFAULT NULL,
  `entry_type` enum('cod_collected','settlement_to_admin','manual_adjustment') NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `running_balance` decimal(10,2) NOT NULL,
  `note` varchar(255) DEFAULT NULL,
  `created_by` enum('system','admin') NOT NULL DEFAULT 'system',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `rider_earnings_ledger`
--

CREATE TABLE `rider_earnings_ledger` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `rider_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED DEFAULT NULL,
  `entry_type` enum('delivery_earning','incentive','bonus','adjustment_credit','adjustment_debit','payout') NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `running_balance` decimal(10,2) NOT NULL,
  `note` varchar(255) DEFAULT NULL,
  `created_by` enum('system','admin') NOT NULL DEFAULT 'system',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `rider_earnings_ledger`
--

INSERT INTO `rider_earnings_ledger` (`id`, `rider_id`, `order_id`, `entry_type`, `amount`, `running_balance`, `note`, `created_by`, `created_at`) VALUES
(1, 1, 66, 'delivery_earning', 20.00, 20.00, 'Order QRX-Z5D9ZS delivered — 80% of ₹0.00 delivery charge (raised to configured minimum)', 'system', '2026-09-08 03:44:58'),
(2, 1, 67, 'delivery_earning', 20.00, 40.00, 'Order QRX-ZUSBK2 delivered — 80% of ₹0.00 delivery charge (raised to configured minimum)', 'system', '2026-09-11 04:07:15'),
(3, 1, 69, 'delivery_earning', 20.00, 60.00, 'Order QRX-LSCEJK delivered — 80% of ₹0.00 delivery charge (raised to configured minimum)', 'system', '2026-09-12 03:46:40');

-- --------------------------------------------------------

--
-- Table structure for table `rider_locations`
--

CREATE TABLE `rider_locations` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `rider_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED DEFAULT NULL,
  `latitude` decimal(10,8) NOT NULL,
  `longitude` decimal(11,8) NOT NULL,
  `speed_kmh` decimal(5,2) DEFAULT NULL,
  `recorded_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `rider_locations`
--

INSERT INTO `rider_locations` (`id`, `rider_id`, `order_id`, `latitude`, `longitude`, `speed_kmh`, `recorded_at`) VALUES
(1, 1, 66, 26.72561390, 72.91308640, 0.71, '2026-09-08 03:44:48'),
(2, 1, 66, 26.72561610, 72.91308540, 0.23, '2026-09-08 03:44:57'),
(3, 1, 67, 26.73602330, 72.87698330, 16.07, '2026-09-11 04:04:47'),
(4, 1, 67, 26.73606000, 72.87700000, 0.19, '2026-09-11 04:04:54'),
(5, 1, 67, 26.73605670, 72.87699170, 0.57, '2026-09-11 04:05:01'),
(6, 1, 67, 26.73605170, 72.87699330, 0.00, '2026-09-11 04:05:09'),
(7, 1, 67, 26.73605170, 72.87699330, 0.00, '2026-09-11 04:05:16'),
(8, 1, 67, 26.73605170, 72.87699330, 0.00, '2026-09-11 04:05:24'),
(9, 1, 67, 26.73607330, 72.87699170, 0.40, '2026-09-11 04:05:31'),
(10, 1, 67, 26.73605500, 72.87699670, 1.10, '2026-09-11 04:05:39'),
(11, 1, 67, 26.73604170, 72.87699330, 1.39, '2026-09-11 04:05:46'),
(12, 1, 67, 26.73605500, 72.87700500, 0.66, '2026-09-11 04:05:53'),
(13, 1, 67, 26.73605670, 72.87701500, 0.00, '2026-09-11 04:06:00'),
(14, 1, 67, 26.73605670, 72.87701500, 0.00, '2026-09-11 04:06:07'),
(15, 1, 67, 26.73605670, 72.87701500, 0.00, '2026-09-11 04:06:14'),
(16, 1, 67, 26.73605670, 72.87701500, 0.00, '2026-09-11 04:06:21'),
(17, 1, 67, 26.73605670, 72.87701500, 0.00, '2026-09-11 04:06:29'),
(18, 1, 67, 26.73608830, 72.87703000, 1.35, '2026-09-11 04:06:36'),
(19, 1, 67, 26.73608830, 72.87703000, NULL, '2026-09-11 04:06:59'),
(20, 1, 67, 26.73608830, 72.87703000, NULL, '2026-09-11 04:07:06'),
(21, 1, 69, 26.72553650, 72.91277000, 1.40, '2026-09-12 03:45:08'),
(22, 1, 69, 26.72550230, 72.91273870, 0.20, '2026-09-12 03:45:16'),
(23, 1, 69, 26.72545860, 72.91289930, 0.70, '2026-09-12 03:45:23'),
(24, 1, 69, 26.72547350, 72.91282690, 0.34, '2026-09-12 03:45:30'),
(25, 1, 69, 26.72548300, 72.91280890, 1.07, '2026-09-12 03:45:37'),
(26, 1, 69, 26.72550080, 72.91280990, 1.59, '2026-09-12 03:45:45'),
(27, 1, 69, 26.72548680, 72.91281500, 0.00, '2026-09-12 03:45:53'),
(28, 1, 69, 26.72548670, 72.91281500, 0.00, '2026-09-12 03:46:00'),
(29, 1, 69, 26.72548670, 72.91281500, NULL, '2026-09-12 03:46:24'),
(30, 1, 69, 26.72548670, 72.91281500, NULL, '2026-09-12 03:46:31');

-- --------------------------------------------------------

--
-- Table structure for table `rider_order_assignments`
--

CREATE TABLE `rider_order_assignments` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED NOT NULL,
  `rider_id` bigint(20) UNSIGNED NOT NULL,
  `status` enum('offered','accepted','rejected','expired','cancelled') NOT NULL DEFAULT 'offered',
  `attempt_no` smallint(5) UNSIGNED NOT NULL DEFAULT '1',
  `offered_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `expires_at` timestamp NOT NULL DEFAULT '0000-00-00 00:00:00',
  `responded_at` timestamp NULL DEFAULT NULL,
  `reject_reason` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `rider_order_assignments`
--

INSERT INTO `rider_order_assignments` (`id`, `order_id`, `rider_id`, `status`, `attempt_no`, `offered_at`, `expires_at`, `responded_at`, `reject_reason`, `created_at`, `updated_at`) VALUES
(1, 66, 1, 'accepted', 1, '2026-09-08 03:43:25', '2026-09-08 03:44:05', '2026-09-08 03:43:38', NULL, '2026-09-08 03:43:25', '2026-09-08 03:43:38'),
(2, 67, 1, 'accepted', 1, '2026-09-11 04:04:02', '2026-09-11 04:04:42', '2026-09-11 04:04:12', NULL, '2026-09-11 04:04:02', '2026-09-11 04:04:12'),
(3, 69, 1, 'accepted', 1, '2026-09-12 03:44:22', '2026-09-12 03:47:22', '2026-09-12 03:44:49', NULL, '2026-09-12 03:44:22', '2026-09-12 03:44:49');

-- --------------------------------------------------------

--
-- Table structure for table `rider_payout_requests`
--

CREATE TABLE `rider_payout_requests` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `rider_id` bigint(20) UNSIGNED NOT NULL,
  `earnings_debit_ledger_id` bigint(20) UNSIGNED NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `payout_method` enum('bank','upi') NOT NULL,
  `account_holder_name` varchar(100) NOT NULL,
  `bank_name` varchar(100) DEFAULT NULL,
  `account_number` varchar(30) DEFAULT NULL,
  `ifsc_code` varchar(15) DEFAULT NULL,
  `upi_id` varchar(100) DEFAULT NULL,
  `status` enum('requested','approved','processing','completed','rejected') NOT NULL DEFAULT 'requested',
  `payout_reference` varchar(100) DEFAULT NULL,
  `payout_screenshot_url` varchar(255) DEFAULT NULL,
  `payout_batch_id` varchar(40) DEFAULT NULL,
  `reject_reason` varchar(255) DEFAULT NULL,
  `requested_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `approved_at` timestamp NULL DEFAULT NULL,
  `processing_at` timestamp NULL DEFAULT NULL,
  `completed_at` timestamp NULL DEFAULT NULL,
  `rejected_at` timestamp NULL DEFAULT NULL,
  `admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `service_areas`
--

CREATE TABLE `service_areas` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `parent_id` bigint(20) UNSIGNED DEFAULT NULL,
  `level` enum('state','district','city_village','area') NOT NULL,
  `name` varchar(100) NOT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `center_lat` decimal(10,8) DEFAULT NULL,
  `center_lng` decimal(11,8) DEFAULT NULL,
  `radius_km` decimal(4,1) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `service_areas`
--

INSERT INTO `service_areas` (`id`, `parent_id`, `level`, `name`, `is_active`, `center_lat`, `center_lng`, `radius_km`, `created_at`, `updated_at`) VALUES
(14, NULL, 'state', 'Rajasthan', 1, NULL, NULL, NULL, '2026-08-22 06:14:48', '2026-08-22 06:14:48'),
(15, 14, 'district', 'Jodhpur', 1, NULL, NULL, NULL, '2026-08-22 06:14:48', '2026-08-22 06:14:48'),
(16, 15, 'city_village', 'Osian', 1, 26.72891670, 72.90488990, 5.0, '2026-08-22 06:14:48', '2026-08-24 05:10:37'),
(17, 16, 'area', 'Neora', 1, NULL, NULL, NULL, '2026-08-22 06:14:48', '2026-08-22 06:14:48'),
(18, 16, 'area', 'Bhikamkore', 1, NULL, NULL, NULL, '2026-08-22 06:15:15', '2026-08-22 06:15:15'),
(19, 15, 'city_village', 'Tinwari', 1, 26.55183110, 72.88401885, NULL, '2026-08-22 06:16:24', '2026-08-22 08:26:01'),
(21, 19, 'area', 'Indroka', 1, NULL, NULL, NULL, '2026-08-22 06:17:02', '2026-08-22 06:17:02'),
(22, 15, 'city_village', 'Mathania', 1, NULL, NULL, NULL, '2026-08-22 06:17:29', '2026-08-22 06:17:29');

-- --------------------------------------------------------

--
-- Table structure for table `signup_attempts`
--

CREATE TABLE `signup_attempts` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `endpoint` varchar(40) NOT NULL,
  `ip_address` varchar(45) NOT NULL,
  `email` varchar(150) DEFAULT NULL,
  `was_successful` tinyint(1) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `signup_attempts`
--

INSERT INTO `signup_attempts` (`id`, `endpoint`, `ip_address`, `email`, `was_successful`, `created_at`) VALUES
(1, 'rider_signup', '127.0.0.1', 'altafkhanosian1@gmail.com', 1, '2026-09-04 03:50:00');

-- --------------------------------------------------------

--
-- Table structure for table `support_tickets`
--

CREATE TABLE `support_tickets` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `ticket_code` varchar(20) NOT NULL,
  `raiser_type` enum('customer','restaurant','rider') NOT NULL,
  `raiser_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED DEFAULT NULL,
  `category` enum('order_issue','missing_item','wrong_item','food_quality','delivery_issue','payment_issue','refund_issue','account_issue','coupon_issue','general_issue') NOT NULL,
  `subject` varchar(150) DEFAULT NULL,
  `status` enum('open','in_progress','resolved','closed') NOT NULL DEFAULT 'open',
  `priority` enum('normal','urgent') NOT NULL DEFAULT 'normal',
  `assigned_admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `resolved_at` timestamp NULL DEFAULT NULL,
  `resolution_note` text,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `support_ticket_messages`
--

CREATE TABLE `support_ticket_messages` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `ticket_id` bigint(20) UNSIGNED NOT NULL,
  `sender_type` enum('customer','restaurant','rider','admin','system') NOT NULL,
  `sender_id` bigint(20) UNSIGNED DEFAULT NULL,
  `message` text NOT NULL,
  `attachment_url` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- --------------------------------------------------------

--
-- Table structure for table `wallet_transactions`
--

CREATE TABLE `wallet_transactions` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `order_id` bigint(20) UNSIGNED DEFAULT NULL,
  `type` enum('credit','debit') NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `reason` enum('refund','admin_adjustment','cashback','order_payment','withdrawal') NOT NULL,
  `note` varchar(255) DEFAULT NULL,
  `balance_after` decimal(10,2) NOT NULL,
  `created_by` enum('system','admin') NOT NULL,
  `admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Dumping data for table `wallet_transactions`
--

INSERT INTO `wallet_transactions` (`id`, `customer_id`, `order_id`, `type`, `amount`, `reason`, `note`, `balance_after`, `created_by`, `admin_id`, `created_at`) VALUES
(1, 3, 56, 'credit', 1.00, 'refund', 'Refund for order QRX-BA4P4Q', 1.00, 'admin', 1, '2026-08-31 09:19:30'),
(2, 3, 66, 'debit', 1.00, 'order_payment', NULL, 0.00, 'system', NULL, '2026-09-08 03:43:16'),
(3, 3, 70, 'credit', 1.00, 'refund', 'Refund for cancelled order QRX-JEBDCG', 1.00, 'system', NULL, '2026-09-12 03:57:15');

-- --------------------------------------------------------

--
-- Table structure for table `wallet_withdrawals`
--

CREATE TABLE `wallet_withdrawals` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `customer_id` bigint(20) UNSIGNED NOT NULL,
  `wallet_debit_txn_id` bigint(20) UNSIGNED NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `payout_method` enum('bank','upi') NOT NULL,
  `account_holder_name` varchar(100) NOT NULL,
  `bank_name` varchar(100) DEFAULT NULL,
  `account_number` varchar(30) DEFAULT NULL,
  `ifsc_code` varchar(15) DEFAULT NULL,
  `upi_id` varchar(100) DEFAULT NULL,
  `status` enum('requested','approved','processing','completed','rejected') NOT NULL DEFAULT 'requested',
  `payout_reference` varchar(100) DEFAULT NULL,
  `reject_reason` varchar(255) DEFAULT NULL,
  `requested_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `approved_at` timestamp NULL DEFAULT NULL,
  `processing_at` timestamp NULL DEFAULT NULL,
  `completed_at` timestamp NULL DEFAULT NULL,
  `rejected_at` timestamp NULL DEFAULT NULL,
  `admin_id` bigint(20) UNSIGNED DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

--
-- Indexes for dumped tables
--

--
-- Indexes for table `admins`
--
ALTER TABLE `admins`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `username` (`username`),
  ADD UNIQUE KEY `uq_admins_email` (`email`),
  ADD KEY `fk_admins_role` (`role_id`);

--
-- Indexes for table `admin_login_attempts`
--
ALTER TABLE `admin_login_attempts`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_alogin_ip_time` (`ip_address`,`created_at`);

--
-- Indexes for table `admin_permissions`
--
ALTER TABLE `admin_permissions`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `key` (`key`);

--
-- Indexes for table `admin_roles`
--
ALTER TABLE `admin_roles`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `name` (`name`);

--
-- Indexes for table `admin_role_permissions`
--
ALTER TABLE `admin_role_permissions`
  ADD PRIMARY KEY (`role_id`,`permission_id`),
  ADD KEY `fk_arp_perm` (`permission_id`);

--
-- Indexes for table `app_settings`
--
ALTER TABLE `app_settings`
  ADD PRIMARY KEY (`key`);

--
-- Indexes for table `app_versions`
--
ALTER TABLE `app_versions`
  ADD PRIMARY KEY (`id`);

--
-- Indexes for table `area_cod_rules`
--
ALTER TABLE `area_cod_rules`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `area_id` (`area_id`);

--
-- Indexes for table `area_payment_restrictions`
--
ALTER TABLE `area_payment_restrictions`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `area_id` (`area_id`);

--
-- Indexes for table `area_pricing_rules`
--
ALTER TABLE `area_pricing_rules`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `area_id` (`area_id`);

--
-- Indexes for table `area_rider_cod_limits`
--
ALTER TABLE `area_rider_cod_limits`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `area_id` (`area_id`);

--
-- Indexes for table `audit_logs`
--
ALTER TABLE `audit_logs`
  ADD PRIMARY KEY (`id`);

--
-- Indexes for table `auth_tokens`
--
ALTER TABLE `auth_tokens`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_token_hash` (`token_hash`),
  ADD KEY `idx_token_owner` (`owner_type`,`owner_id`);

--
-- Indexes for table `banners`
--
ALTER TABLE `banners`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_banner_active_priority` (`is_active`,`priority`),
  ADD KEY `idx_banner_area` (`area_id`);

--
-- Indexes for table `commission_rules`
--
ALTER TABLE `commission_rules`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_commission_rule_area` (`area_id`),
  ADD KEY `idx_commission_rule_lookup` (`food_category_id`,`area_id`,`is_active`);

--
-- Indexes for table `coupons`
--
ALTER TABLE `coupons`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`),
  ADD KEY `fk_coupon_restaurant` (`restaurant_id`);

--
-- Indexes for table `coupon_usages`
--
ALTER TABLE `coupon_usages`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_couponusage_coupon` (`coupon_id`),
  ADD KEY `fk_couponusage_customer` (`customer_id`),
  ADD KEY `fk_couponusage_order` (`order_id`);

--
-- Indexes for table `customers`
--
ALTER TABLE `customers`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `email` (`email`);

--
-- Indexes for table `customer_addresses`
--
ALTER TABLE `customer_addresses`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_address_customer` (`customer_id`),
  ADD KEY `fk_address_area` (`area_id`);

--
-- Indexes for table `customer_bank_details`
--
ALTER TABLE `customer_bank_details`
  ADD PRIMARY KEY (`customer_id`);

--
-- Indexes for table `customer_cart_items`
--
ALTER TABLE `customer_cart_items`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uniq_customer_cart_item` (`customer_id`,`restaurant_id`,`menu_item_id`),
  ADD KEY `fk_cartitem_restaurant` (`restaurant_id`),
  ADD KEY `fk_cartitem_menuitem` (`menu_item_id`),
  ADD KEY `idx_cartitem_customer` (`customer_id`);

--
-- Indexes for table `customer_favorites`
--
ALTER TABLE `customer_favorites`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_customer_favorite` (`customer_id`,`favorite_type`,`favorite_id`);

--
-- Indexes for table `customer_wallets`
--
ALTER TABLE `customer_wallets`
  ADD PRIMARY KEY (`customer_id`);

--
-- Indexes for table `email_otps`
--
ALTER TABLE `email_otps`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_otp_email` (`email`);

--
-- Indexes for table `email_otp_logs`
--
ALTER TABLE `email_otp_logs`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_otplog_provider` (`provider_id`),
  ADD KEY `idx_otplog_created` (`created_at`),
  ADD KEY `idx_otplog_status` (`status`);

--
-- Indexes for table `email_otp_providers`
--
ALTER TABLE `email_otp_providers`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `driver_key` (`driver_key`);

--
-- Indexes for table `faqs`
--
ALTER TABLE `faqs`
  ADD PRIMARY KEY (`id`);

--
-- Indexes for table `feedback`
--
ALTER TABLE `feedback`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_feedback_customer` (`customer_id`);

--
-- Indexes for table `food_categories`
--
ALTER TABLE `food_categories`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `slug` (`slug`);

--
-- Indexes for table `menu_categories`
--
ALTER TABLE `menu_categories`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_menucat_restaurant` (`restaurant_id`);

--
-- Indexes for table `menu_items`
--
ALTER TABLE `menu_items`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_menuitem_category` (`category_id`),
  ADD KEY `idx_menuitems_lookup` (`restaurant_id`,`category_id`,`is_available`);

--
-- Indexes for table `menu_item_addons`
--
ALTER TABLE `menu_item_addons`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_addon_item` (`menu_item_id`),
  ADD KEY `fk_addon_group` (`addon_group_id`);

--
-- Indexes for table `menu_item_addon_groups`
--
ALTER TABLE `menu_item_addon_groups`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_addongroup_item` (`menu_item_id`);

--
-- Indexes for table `menu_item_categories`
--
ALTER TABLE `menu_item_categories`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_item_category` (`menu_item_id`,`food_category_id`),
  ADD KEY `fk_mic_category` (`food_category_id`);

--
-- Indexes for table `menu_item_variants`
--
ALTER TABLE `menu_item_variants`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_variant_item` (`menu_item_id`);

--
-- Indexes for table `notifications`
--
ALTER TABLE `notifications`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_notif_recipient` (`recipient_type`,`recipient_id`,`is_read`);

--
-- Indexes for table `notification_broadcasts`
--
ALTER TABLE `notification_broadcasts`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_broadcast_admin` (`admin_id`),
  ADD KEY `fk_broadcast_area` (`target_area_id`),
  ADD KEY `idx_broadcast_created` (`created_at`);

--
-- Indexes for table `offer_combo_items`
--
ALTER TABLE `offer_combo_items`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uniq_combo_offer_item` (`offer_id`,`menu_item_id`),
  ADD KEY `fk_combo_item_menu_item` (`menu_item_id`),
  ADD KEY `idx_combo_offer` (`offer_id`);

--
-- Indexes for table `offer_usages`
--
ALTER TABLE `offer_usages`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_offer_usage_order` (`order_id`),
  ADD KEY `fk_offer_usage_customer` (`customer_id`),
  ADD KEY `idx_offer_usage_offer` (`offer_id`),
  ADD KEY `idx_offer_usage_customer` (`offer_id`,`customer_id`);

--
-- Indexes for table `orders`
--
ALTER TABLE `orders`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `order_code` (`order_code`),
  ADD UNIQUE KEY `uniq_customer_idempotency_key` (`customer_id`,`idempotency_key`),
  ADD KEY `fk_order_coupon` (`coupon_id`),
  ADD KEY `idx_orders_restaurant_status` (`restaurant_id`,`status`),
  ADD KEY `idx_orders_customer_created` (`customer_id`,`created_at`),
  ADD KEY `idx_orders_rider_status` (`rider_id`,`status`),
  ADD KEY `idx_orders_scheduled_for` (`scheduled_for`),
  ADD KEY `fk_order_address` (`delivery_address_id`),
  ADD KEY `fk_order_offer` (`offer_id`),
  ADD KEY `fk_order_free_delivery_offer` (`free_delivery_offer_id`);

--
-- Indexes for table `order_items`
--
ALTER TABLE `order_items`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_orderitem_order` (`order_id`),
  ADD KEY `fk_orderitem_menuitem` (`menu_item_id`);

--
-- Indexes for table `order_status_history`
--
ALTER TABLE `order_status_history`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_orderhist_order` (`order_id`);

--
-- Indexes for table `payment_providers`
--
ALTER TABLE `payment_providers`
  ADD PRIMARY KEY (`id`);

--
-- Indexes for table `payment_transactions`
--
ALTER TABLE `payment_transactions`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_ptxn_utr` (`utr`),
  ADD UNIQUE KEY `uq_ptxn_provider_bank_ref` (`provider_bank_ref`),
  ADD KEY `fk_ptxn_provider` (`provider_id`),
  ADD KEY `idx_ptxn_order` (`order_id`),
  ADD KEY `idx_ptxn_status` (`status`),
  ADD KEY `fk_ptxn_verified_by` (`verified_by_admin_id`),
  ADD KEY `idx_ptxn_expires` (`expires_at`),
  ADD KEY `idx_ptxn_rider` (`rider_id`),
  ADD KEY `idx_ptxn_purpose` (`purpose`);

--
-- Indexes for table `platform_ledger`
--
ALTER TABLE `platform_ledger`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_platform_ledger_restaurant` (`restaurant_id`),
  ADD KEY `fk_platform_ledger_order` (`order_id`),
  ADD KEY `fk_platform_ledger_payment` (`restaurant_payment_id`),
  ADD KEY `fk_platform_ledger_admin` (`admin_id`),
  ADD KEY `idx_platform_ledger_created` (`created_at`),
  ADD KEY `idx_platform_ledger_type` (`entry_type`);

--
-- Indexes for table `promo_banners`
--
ALTER TABLE `promo_banners`
  ADD PRIMARY KEY (`id`);

--
-- Indexes for table `promo_offers`
--
ALTER TABLE `promo_offers`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uniq_offer_code` (`code`),
  ADD KEY `fk_offer_menu_item` (`menu_item_id`),
  ADD KEY `fk_offer_category` (`food_category_id`),
  ADD KEY `idx_offer_restaurant_status` (`restaurant_id`,`status`,`deleted_at`);

--
-- Indexes for table `reconciliation_flags`
--
ALTER TABLE `reconciliation_flags`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_reconflag_identity` (`flag_type`,`entity_type`,`entity_id`),
  ADD KEY `fk_reconflag_order` (`order_id`),
  ADD KEY `fk_reconflag_restaurant` (`restaurant_id`),
  ADD KEY `fk_reconflag_resolved_by` (`resolved_by_admin_id`),
  ADD KEY `idx_reconflag_status` (`status`);

--
-- Indexes for table `refunds`
--
ALTER TABLE `refunds`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_refund_order` (`order_id`),
  ADD KEY `fk_refund_txn` (`payment_transaction_id`),
  ADD KEY `fk_refund_customer` (`customer_id`),
  ADD KEY `fk_refund_admin` (`admin_id`),
  ADD KEY `idx_refund_status` (`status`);

--
-- Indexes for table `restaurants`
--
ALTER TABLE `restaurants`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `owner_email` (`owner_email`),
  ADD KEY `fk_restaurant_area` (`area_id`),
  ADD KEY `fk_restaurant_category` (`restaurant_category_id`),
  ADD KEY `fk_restaurant_address_reviewed_by` (`address_reviewed_by_admin_id`);

--
-- Indexes for table `restaurant_bank_details`
--
ALTER TABLE `restaurant_bank_details`
  ADD PRIMARY KEY (`restaurant_id`),
  ADD KEY `fk_bank_verified_by` (`verified_by_admin_id`);

--
-- Indexes for table `restaurant_banners`
--
ALTER TABLE `restaurant_banners`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_banners_restaurant` (`restaurant_id`,`sort_order`);

--
-- Indexes for table `restaurant_categories`
--
ALTER TABLE `restaurant_categories`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `slug` (`slug`);

--
-- Indexes for table `restaurant_closures`
--
ALTER TABLE `restaurant_closures`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_closure_restaurant_active` (`restaurant_id`,`is_active`);

--
-- Indexes for table `restaurant_due_ledger`
--
ALTER TABLE `restaurant_due_ledger`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_ledger_order` (`order_id`),
  ADD KEY `idx_ledger_restaurant_created` (`restaurant_id`,`created_at`),
  ADD KEY `idx_ledger_restaurant_payment` (`restaurant_payment_id`);

--
-- Indexes for table `restaurant_gallery_photos`
--
ALTER TABLE `restaurant_gallery_photos`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_gallery_restaurant` (`restaurant_id`,`sort_order`);

--
-- Indexes for table `restaurant_offers`
--
ALTER TABLE `restaurant_offers`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_restaurant_offers_restaurant` (`restaurant_id`,`is_active`,`sort_order`);

--
-- Indexes for table `restaurant_payments`
--
ALTER TABLE `restaurant_payments`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_payment_restaurant` (`restaurant_id`),
  ADD KEY `fk_payment_admin` (`verified_by_admin_id`),
  ADD KEY `fk_payment_settled_by` (`settled_by_admin_id`);

--
-- Indexes for table `restaurant_payment_orders`
--
ALTER TABLE `restaurant_payment_orders`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_rpo_order` (`order_id`),
  ADD KEY `idx_rpo_payment` (`payment_id`);

--
-- Indexes for table `restaurant_staff`
--
ALTER TABLE `restaurant_staff`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `username` (`username`),
  ADD KEY `idx_staff_restaurant` (`restaurant_id`,`deleted_at`);

--
-- Indexes for table `restaurant_tags`
--
ALTER TABLE `restaurant_tags`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `slug` (`slug`);

--
-- Indexes for table `restaurant_tag_map`
--
ALTER TABLE `restaurant_tag_map`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_restaurant_tag` (`restaurant_id`,`restaurant_tag_id`),
  ADD KEY `fk_rtm_tag` (`restaurant_tag_id`);

--
-- Indexes for table `reviews`
--
ALTER TABLE `reviews`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uniq_reviews_order_id` (`order_id`),
  ADD KEY `fk_review_customer` (`customer_id`),
  ADD KEY `fk_review_rider` (`rider_id`),
  ADD KEY `idx_reviews_restaurant` (`restaurant_id`,`created_at`);

--
-- Indexes for table `review_reports`
--
ALTER TABLE `review_reports`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_review_report_once` (`review_id`,`customer_id`),
  ADD UNIQUE KEY `uq_review_report_once_restaurant` (`review_id`,`restaurant_id`),
  ADD KEY `fk_review_report_customer` (`customer_id`),
  ADD KEY `fk_review_report_restaurant` (`restaurant_id`);

--
-- Indexes for table `riders`
--
ALTER TABLE `riders`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `username` (`username`),
  ADD UNIQUE KEY `uq_riders_email` (`email`),
  ADD KEY `fk_riders_restaurant` (`restaurant_id`),
  ADD KEY `fk_riders_service_area` (`service_area_id`),
  ADD KEY `idx_riders_status_area` (`status`,`service_area_id`),
  ADD KEY `fk_rider_docs_verified_by` (`documents_verified_by_admin_id`);

--
-- Indexes for table `rider_bank_details`
--
ALTER TABLE `rider_bank_details`
  ADD PRIMARY KEY (`rider_id`);

--
-- Indexes for table `rider_cod_ledger`
--
ALTER TABLE `rider_cod_ledger`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_rider_cod_ledger_ptxn` (`payment_transaction_id`),
  ADD KEY `fk_rider_cod_ledger_order` (`order_id`),
  ADD KEY `idx_rider_cod_ledger_rider_created` (`rider_id`,`created_at`);

--
-- Indexes for table `rider_earnings_ledger`
--
ALTER TABLE `rider_earnings_ledger`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_rider_earnings_ledger_order` (`order_id`),
  ADD KEY `idx_rider_earnings_ledger_rider_created` (`rider_id`,`created_at`);

--
-- Indexes for table `rider_locations`
--
ALTER TABLE `rider_locations`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_riderloc_order` (`order_id`),
  ADD KEY `idx_riderloc_rider_time` (`rider_id`,`recorded_at`);

--
-- Indexes for table `rider_order_assignments`
--
ALTER TABLE `rider_order_assignments`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_assignment_order_status` (`order_id`,`status`),
  ADD KEY `idx_assignment_rider_status` (`rider_id`,`status`),
  ADD KEY `idx_assignment_expiry` (`status`,`expires_at`);

--
-- Indexes for table `rider_payout_requests`
--
ALTER TABLE `rider_payout_requests`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_rider_payout_ledger` (`earnings_debit_ledger_id`),
  ADD KEY `fk_rider_payout_admin` (`admin_id`),
  ADD KEY `idx_rider_payout_status` (`status`),
  ADD KEY `idx_rider_payout_rider` (`rider_id`,`created_at`),
  ADD KEY `idx_rider_payout_batch` (`payout_batch_id`);

--
-- Indexes for table `service_areas`
--
ALTER TABLE `service_areas`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_area_parent` (`parent_id`),
  ADD KEY `idx_area_level` (`level`);

--
-- Indexes for table `signup_attempts`
--
ALTER TABLE `signup_attempts`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_signup_attempts_endpoint_ip_time` (`endpoint`,`ip_address`,`created_at`);

--
-- Indexes for table `support_tickets`
--
ALTER TABLE `support_tickets`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `ticket_code` (`ticket_code`),
  ADD KEY `fk_ticket_order` (`order_id`),
  ADD KEY `idx_tickets_status_priority` (`status`,`priority`),
  ADD KEY `idx_tickets_raiser` (`raiser_type`,`raiser_id`),
  ADD KEY `idx_tickets_assigned` (`assigned_admin_id`,`status`);

--
-- Indexes for table `support_ticket_messages`
--
ALTER TABLE `support_ticket_messages`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_ticketmsg_ticket_created` (`ticket_id`,`created_at`);

--
-- Indexes for table `wallet_transactions`
--
ALTER TABLE `wallet_transactions`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_wallettxn_order` (`order_id`),
  ADD KEY `fk_wallettxn_admin` (`admin_id`),
  ADD KEY `idx_wallettxn_customer` (`customer_id`,`created_at`);

--
-- Indexes for table `wallet_withdrawals`
--
ALTER TABLE `wallet_withdrawals`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_withdrawal_wallet_txn` (`wallet_debit_txn_id`),
  ADD KEY `fk_withdrawal_admin` (`admin_id`),
  ADD KEY `idx_withdrawal_status` (`status`),
  ADD KEY `idx_withdrawal_customer` (`customer_id`,`created_at`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `admins`
--
ALTER TABLE `admins`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `admin_login_attempts`
--
ALTER TABLE `admin_login_attempts`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=22;

--
-- AUTO_INCREMENT for table `admin_permissions`
--
ALTER TABLE `admin_permissions`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=68;

--
-- AUTO_INCREMENT for table `admin_roles`
--
ALTER TABLE `admin_roles`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `app_versions`
--
ALTER TABLE `app_versions`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `area_cod_rules`
--
ALTER TABLE `area_cod_rules`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `area_payment_restrictions`
--
ALTER TABLE `area_payment_restrictions`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `area_pricing_rules`
--
ALTER TABLE `area_pricing_rules`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `area_rider_cod_limits`
--
ALTER TABLE `area_rider_cod_limits`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `audit_logs`
--
ALTER TABLE `audit_logs`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=359;

--
-- AUTO_INCREMENT for table `auth_tokens`
--
ALTER TABLE `auth_tokens`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=107;

--
-- AUTO_INCREMENT for table `banners`
--
ALTER TABLE `banners`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `commission_rules`
--
ALTER TABLE `commission_rules`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `coupons`
--
ALTER TABLE `coupons`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=9;

--
-- AUTO_INCREMENT for table `coupon_usages`
--
ALTER TABLE `coupon_usages`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=9;

--
-- AUTO_INCREMENT for table `customers`
--
ALTER TABLE `customers`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

--
-- AUTO_INCREMENT for table `customer_addresses`
--
ALTER TABLE `customer_addresses`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=9;

--
-- AUTO_INCREMENT for table `customer_cart_items`
--
ALTER TABLE `customer_cart_items`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=1474;

--
-- AUTO_INCREMENT for table `customer_favorites`
--
ALTER TABLE `customer_favorites`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=20;

--
-- AUTO_INCREMENT for table `email_otps`
--
ALTER TABLE `email_otps`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=101;

--
-- AUTO_INCREMENT for table `email_otp_logs`
--
ALTER TABLE `email_otp_logs`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=17;

--
-- AUTO_INCREMENT for table `email_otp_providers`
--
ALTER TABLE `email_otp_providers`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

--
-- AUTO_INCREMENT for table `faqs`
--
ALTER TABLE `faqs`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

--
-- AUTO_INCREMENT for table `feedback`
--
ALTER TABLE `feedback`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `food_categories`
--
ALTER TABLE `food_categories`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=11;

--
-- AUTO_INCREMENT for table `menu_categories`
--
ALTER TABLE `menu_categories`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=38;

--
-- AUTO_INCREMENT for table `menu_items`
--
ALTER TABLE `menu_items`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=84;

--
-- AUTO_INCREMENT for table `menu_item_addons`
--
ALTER TABLE `menu_item_addons`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `menu_item_addon_groups`
--
ALTER TABLE `menu_item_addon_groups`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `menu_item_categories`
--
ALTER TABLE `menu_item_categories`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=45;

--
-- AUTO_INCREMENT for table `menu_item_variants`
--
ALTER TABLE `menu_item_variants`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `notifications`
--
ALTER TABLE `notifications`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=243;

--
-- AUTO_INCREMENT for table `notification_broadcasts`
--
ALTER TABLE `notification_broadcasts`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=17;

--
-- AUTO_INCREMENT for table `offer_combo_items`
--
ALTER TABLE `offer_combo_items`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `offer_usages`
--
ALTER TABLE `offer_usages`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `orders`
--
ALTER TABLE `orders`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=71;

--
-- AUTO_INCREMENT for table `order_items`
--
ALTER TABLE `order_items`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=91;

--
-- AUTO_INCREMENT for table `order_status_history`
--
ALTER TABLE `order_status_history`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=218;

--
-- AUTO_INCREMENT for table `payment_providers`
--
ALTER TABLE `payment_providers`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `payment_transactions`
--
ALTER TABLE `payment_transactions`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=17;

--
-- AUTO_INCREMENT for table `platform_ledger`
--
ALTER TABLE `platform_ledger`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=26;

--
-- AUTO_INCREMENT for table `promo_banners`
--
ALTER TABLE `promo_banners`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `promo_offers`
--
ALTER TABLE `promo_offers`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `reconciliation_flags`
--
ALTER TABLE `reconciliation_flags`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `refunds`
--
ALTER TABLE `refunds`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `restaurants`
--
ALTER TABLE `restaurants`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=26;

--
-- AUTO_INCREMENT for table `restaurant_banners`
--
ALTER TABLE `restaurant_banners`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `restaurant_categories`
--
ALTER TABLE `restaurant_categories`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

--
-- AUTO_INCREMENT for table `restaurant_closures`
--
ALTER TABLE `restaurant_closures`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `restaurant_due_ledger`
--
ALTER TABLE `restaurant_due_ledger`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=13;

--
-- AUTO_INCREMENT for table `restaurant_gallery_photos`
--
ALTER TABLE `restaurant_gallery_photos`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=68;

--
-- AUTO_INCREMENT for table `restaurant_offers`
--
ALTER TABLE `restaurant_offers`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=43;

--
-- AUTO_INCREMENT for table `restaurant_payments`
--
ALTER TABLE `restaurant_payments`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `restaurant_payment_orders`
--
ALTER TABLE `restaurant_payment_orders`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `restaurant_staff`
--
ALTER TABLE `restaurant_staff`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=5;

--
-- AUTO_INCREMENT for table `restaurant_tags`
--
ALTER TABLE `restaurant_tags`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

--
-- AUTO_INCREMENT for table `restaurant_tag_map`
--
ALTER TABLE `restaurant_tag_map`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=50;

--
-- AUTO_INCREMENT for table `reviews`
--
ALTER TABLE `reviews`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `review_reports`
--
ALTER TABLE `review_reports`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `riders`
--
ALTER TABLE `riders`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `rider_cod_ledger`
--
ALTER TABLE `rider_cod_ledger`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `rider_earnings_ledger`
--
ALTER TABLE `rider_earnings_ledger`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `rider_locations`
--
ALTER TABLE `rider_locations`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=31;

--
-- AUTO_INCREMENT for table `rider_order_assignments`
--
ALTER TABLE `rider_order_assignments`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `rider_payout_requests`
--
ALTER TABLE `rider_payout_requests`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `service_areas`
--
ALTER TABLE `service_areas`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=23;

--
-- AUTO_INCREMENT for table `signup_attempts`
--
ALTER TABLE `signup_attempts`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `support_tickets`
--
ALTER TABLE `support_tickets`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `support_ticket_messages`
--
ALTER TABLE `support_ticket_messages`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `wallet_transactions`
--
ALTER TABLE `wallet_transactions`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `wallet_withdrawals`
--
ALTER TABLE `wallet_withdrawals`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- Constraints for dumped tables
--

--
-- Constraints for table `admins`
--
ALTER TABLE `admins`
  ADD CONSTRAINT `fk_admins_role` FOREIGN KEY (`role_id`) REFERENCES `admin_roles` (`id`);

--
-- Constraints for table `admin_role_permissions`
--
ALTER TABLE `admin_role_permissions`
  ADD CONSTRAINT `fk_arp_perm` FOREIGN KEY (`permission_id`) REFERENCES `admin_permissions` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_arp_role` FOREIGN KEY (`role_id`) REFERENCES `admin_roles` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `area_cod_rules`
--
ALTER TABLE `area_cod_rules`
  ADD CONSTRAINT `fk_area_cod_rules_area` FOREIGN KEY (`area_id`) REFERENCES `service_areas` (`id`);

--
-- Constraints for table `area_payment_restrictions`
--
ALTER TABLE `area_payment_restrictions`
  ADD CONSTRAINT `fk_area_payment_restrictions_area` FOREIGN KEY (`area_id`) REFERENCES `service_areas` (`id`);

--
-- Constraints for table `area_pricing_rules`
--
ALTER TABLE `area_pricing_rules`
  ADD CONSTRAINT `fk_area_pricing_rules_area` FOREIGN KEY (`area_id`) REFERENCES `service_areas` (`id`);

--
-- Constraints for table `area_rider_cod_limits`
--
ALTER TABLE `area_rider_cod_limits`
  ADD CONSTRAINT `fk_area_rider_cod_limits_area` FOREIGN KEY (`area_id`) REFERENCES `service_areas` (`id`);

--
-- Constraints for table `banners`
--
ALTER TABLE `banners`
  ADD CONSTRAINT `fk_banner_area` FOREIGN KEY (`area_id`) REFERENCES `service_areas` (`id`);

--
-- Constraints for table `commission_rules`
--
ALTER TABLE `commission_rules`
  ADD CONSTRAINT `fk_commission_rule_area` FOREIGN KEY (`area_id`) REFERENCES `service_areas` (`id`),
  ADD CONSTRAINT `fk_commission_rule_category` FOREIGN KEY (`food_category_id`) REFERENCES `food_categories` (`id`);

--
-- Constraints for table `coupons`
--
ALTER TABLE `coupons`
  ADD CONSTRAINT `fk_coupon_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `coupon_usages`
--
ALTER TABLE `coupon_usages`
  ADD CONSTRAINT `fk_couponusage_coupon` FOREIGN KEY (`coupon_id`) REFERENCES `coupons` (`id`),
  ADD CONSTRAINT `fk_couponusage_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`),
  ADD CONSTRAINT `fk_couponusage_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`);

--
-- Constraints for table `customer_addresses`
--
ALTER TABLE `customer_addresses`
  ADD CONSTRAINT `fk_address_area` FOREIGN KEY (`area_id`) REFERENCES `service_areas` (`id`),
  ADD CONSTRAINT `fk_address_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`);

--
-- Constraints for table `customer_bank_details`
--
ALTER TABLE `customer_bank_details`
  ADD CONSTRAINT `fk_customer_bank_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`);

--
-- Constraints for table `customer_cart_items`
--
ALTER TABLE `customer_cart_items`
  ADD CONSTRAINT `fk_cartitem_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_cartitem_menuitem` FOREIGN KEY (`menu_item_id`) REFERENCES `menu_items` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_cartitem_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `customer_favorites`
--
ALTER TABLE `customer_favorites`
  ADD CONSTRAINT `fk_fav_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`);

--
-- Constraints for table `customer_wallets`
--
ALTER TABLE `customer_wallets`
  ADD CONSTRAINT `fk_wallet_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`);

--
-- Constraints for table `email_otp_logs`
--
ALTER TABLE `email_otp_logs`
  ADD CONSTRAINT `fk_otplog_provider` FOREIGN KEY (`provider_id`) REFERENCES `email_otp_providers` (`id`) ON DELETE SET NULL;

--
-- Constraints for table `feedback`
--
ALTER TABLE `feedback`
  ADD CONSTRAINT `fk_feedback_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`);

--
-- Constraints for table `menu_categories`
--
ALTER TABLE `menu_categories`
  ADD CONSTRAINT `fk_menucat_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `menu_items`
--
ALTER TABLE `menu_items`
  ADD CONSTRAINT `fk_menuitem_category` FOREIGN KEY (`category_id`) REFERENCES `menu_categories` (`id`),
  ADD CONSTRAINT `fk_menuitem_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `menu_item_addons`
--
ALTER TABLE `menu_item_addons`
  ADD CONSTRAINT `fk_addon_group` FOREIGN KEY (`addon_group_id`) REFERENCES `menu_item_addon_groups` (`id`),
  ADD CONSTRAINT `fk_addon_item` FOREIGN KEY (`menu_item_id`) REFERENCES `menu_items` (`id`);

--
-- Constraints for table `menu_item_addon_groups`
--
ALTER TABLE `menu_item_addon_groups`
  ADD CONSTRAINT `fk_addongroup_item` FOREIGN KEY (`menu_item_id`) REFERENCES `menu_items` (`id`);

--
-- Constraints for table `menu_item_categories`
--
ALTER TABLE `menu_item_categories`
  ADD CONSTRAINT `fk_mic_category` FOREIGN KEY (`food_category_id`) REFERENCES `food_categories` (`id`),
  ADD CONSTRAINT `fk_mic_item` FOREIGN KEY (`menu_item_id`) REFERENCES `menu_items` (`id`);

--
-- Constraints for table `menu_item_variants`
--
ALTER TABLE `menu_item_variants`
  ADD CONSTRAINT `fk_variant_item` FOREIGN KEY (`menu_item_id`) REFERENCES `menu_items` (`id`);

--
-- Constraints for table `notification_broadcasts`
--
ALTER TABLE `notification_broadcasts`
  ADD CONSTRAINT `fk_broadcast_admin` FOREIGN KEY (`admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_broadcast_area` FOREIGN KEY (`target_area_id`) REFERENCES `service_areas` (`id`);

--
-- Constraints for table `offer_combo_items`
--
ALTER TABLE `offer_combo_items`
  ADD CONSTRAINT `fk_combo_item_menu_item` FOREIGN KEY (`menu_item_id`) REFERENCES `menu_items` (`id`),
  ADD CONSTRAINT `fk_combo_item_offer` FOREIGN KEY (`offer_id`) REFERENCES `promo_offers` (`id`);

--
-- Constraints for table `offer_usages`
--
ALTER TABLE `offer_usages`
  ADD CONSTRAINT `fk_offer_usage_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`),
  ADD CONSTRAINT `fk_offer_usage_offer` FOREIGN KEY (`offer_id`) REFERENCES `promo_offers` (`id`),
  ADD CONSTRAINT `fk_offer_usage_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`);

--
-- Constraints for table `orders`
--
ALTER TABLE `orders`
  ADD CONSTRAINT `fk_order_address` FOREIGN KEY (`delivery_address_id`) REFERENCES `customer_addresses` (`id`) ON DELETE SET NULL,
  ADD CONSTRAINT `fk_order_coupon` FOREIGN KEY (`coupon_id`) REFERENCES `coupons` (`id`),
  ADD CONSTRAINT `fk_order_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`),
  ADD CONSTRAINT `fk_order_free_delivery_offer` FOREIGN KEY (`free_delivery_offer_id`) REFERENCES `promo_offers` (`id`),
  ADD CONSTRAINT `fk_order_offer` FOREIGN KEY (`offer_id`) REFERENCES `promo_offers` (`id`),
  ADD CONSTRAINT `fk_order_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`),
  ADD CONSTRAINT `fk_order_rider` FOREIGN KEY (`rider_id`) REFERENCES `riders` (`id`);

--
-- Constraints for table `order_items`
--
ALTER TABLE `order_items`
  ADD CONSTRAINT `fk_orderitem_menuitem` FOREIGN KEY (`menu_item_id`) REFERENCES `menu_items` (`id`),
  ADD CONSTRAINT `fk_orderitem_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`);

--
-- Constraints for table `order_status_history`
--
ALTER TABLE `order_status_history`
  ADD CONSTRAINT `fk_orderhist_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`);

--
-- Constraints for table `payment_transactions`
--
ALTER TABLE `payment_transactions`
  ADD CONSTRAINT `fk_ptxn_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_ptxn_provider` FOREIGN KEY (`provider_id`) REFERENCES `payment_providers` (`id`),
  ADD CONSTRAINT `fk_ptxn_rider` FOREIGN KEY (`rider_id`) REFERENCES `riders` (`id`),
  ADD CONSTRAINT `fk_ptxn_verified_by` FOREIGN KEY (`verified_by_admin_id`) REFERENCES `admins` (`id`);

--
-- Constraints for table `platform_ledger`
--
ALTER TABLE `platform_ledger`
  ADD CONSTRAINT `fk_platform_ledger_admin` FOREIGN KEY (`admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_platform_ledger_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_platform_ledger_payment` FOREIGN KEY (`restaurant_payment_id`) REFERENCES `restaurant_payments` (`id`),
  ADD CONSTRAINT `fk_platform_ledger_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `promo_offers`
--
ALTER TABLE `promo_offers`
  ADD CONSTRAINT `fk_offer_category` FOREIGN KEY (`food_category_id`) REFERENCES `food_categories` (`id`),
  ADD CONSTRAINT `fk_offer_menu_item` FOREIGN KEY (`menu_item_id`) REFERENCES `menu_items` (`id`),
  ADD CONSTRAINT `fk_offer_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `reconciliation_flags`
--
ALTER TABLE `reconciliation_flags`
  ADD CONSTRAINT `fk_reconflag_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_reconflag_resolved_by` FOREIGN KEY (`resolved_by_admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_reconflag_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `refunds`
--
ALTER TABLE `refunds`
  ADD CONSTRAINT `fk_refund_admin` FOREIGN KEY (`admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_refund_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`),
  ADD CONSTRAINT `fk_refund_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_refund_txn` FOREIGN KEY (`payment_transaction_id`) REFERENCES `payment_transactions` (`id`);

--
-- Constraints for table `restaurants`
--
ALTER TABLE `restaurants`
  ADD CONSTRAINT `fk_restaurant_address_reviewed_by` FOREIGN KEY (`address_reviewed_by_admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_restaurant_area` FOREIGN KEY (`area_id`) REFERENCES `service_areas` (`id`),
  ADD CONSTRAINT `fk_restaurant_category` FOREIGN KEY (`restaurant_category_id`) REFERENCES `restaurant_categories` (`id`);

--
-- Constraints for table `restaurant_bank_details`
--
ALTER TABLE `restaurant_bank_details`
  ADD CONSTRAINT `fk_bank_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`),
  ADD CONSTRAINT `fk_bank_verified_by` FOREIGN KEY (`verified_by_admin_id`) REFERENCES `admins` (`id`);

--
-- Constraints for table `restaurant_banners`
--
ALTER TABLE `restaurant_banners`
  ADD CONSTRAINT `fk_banner_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `restaurant_closures`
--
ALTER TABLE `restaurant_closures`
  ADD CONSTRAINT `fk_closure_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `restaurant_due_ledger`
--
ALTER TABLE `restaurant_due_ledger`
  ADD CONSTRAINT `fk_ledger_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_ledger_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`),
  ADD CONSTRAINT `fk_ledger_restaurant_payment` FOREIGN KEY (`restaurant_payment_id`) REFERENCES `restaurant_payments` (`id`);

--
-- Constraints for table `restaurant_gallery_photos`
--
ALTER TABLE `restaurant_gallery_photos`
  ADD CONSTRAINT `fk_gallery_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `restaurant_offers`
--
ALTER TABLE `restaurant_offers`
  ADD CONSTRAINT `fk_restaurant_offers_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `restaurant_payments`
--
ALTER TABLE `restaurant_payments`
  ADD CONSTRAINT `fk_payment_admin` FOREIGN KEY (`verified_by_admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_payment_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`),
  ADD CONSTRAINT `fk_payment_settled_by` FOREIGN KEY (`settled_by_admin_id`) REFERENCES `admins` (`id`);

--
-- Constraints for table `restaurant_payment_orders`
--
ALTER TABLE `restaurant_payment_orders`
  ADD CONSTRAINT `fk_rpo_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_rpo_payment` FOREIGN KEY (`payment_id`) REFERENCES `restaurant_payments` (`id`);

--
-- Constraints for table `restaurant_staff`
--
ALTER TABLE `restaurant_staff`
  ADD CONSTRAINT `fk_restaurant_staff_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`);

--
-- Constraints for table `restaurant_tag_map`
--
ALTER TABLE `restaurant_tag_map`
  ADD CONSTRAINT `fk_rtm_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`),
  ADD CONSTRAINT `fk_rtm_tag` FOREIGN KEY (`restaurant_tag_id`) REFERENCES `restaurant_tags` (`id`);

--
-- Constraints for table `reviews`
--
ALTER TABLE `reviews`
  ADD CONSTRAINT `fk_review_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`),
  ADD CONSTRAINT `fk_review_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_review_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`),
  ADD CONSTRAINT `fk_review_rider` FOREIGN KEY (`rider_id`) REFERENCES `riders` (`id`);

--
-- Constraints for table `review_reports`
--
ALTER TABLE `review_reports`
  ADD CONSTRAINT `fk_review_report_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`),
  ADD CONSTRAINT `fk_review_report_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`),
  ADD CONSTRAINT `fk_review_report_review` FOREIGN KEY (`review_id`) REFERENCES `reviews` (`id`);

--
-- Constraints for table `riders`
--
ALTER TABLE `riders`
  ADD CONSTRAINT `fk_rider_docs_verified_by` FOREIGN KEY (`documents_verified_by_admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_riders_restaurant` FOREIGN KEY (`restaurant_id`) REFERENCES `restaurants` (`id`),
  ADD CONSTRAINT `fk_riders_service_area` FOREIGN KEY (`service_area_id`) REFERENCES `service_areas` (`id`);

--
-- Constraints for table `rider_bank_details`
--
ALTER TABLE `rider_bank_details`
  ADD CONSTRAINT `fk_rider_bank_rider` FOREIGN KEY (`rider_id`) REFERENCES `riders` (`id`);

--
-- Constraints for table `rider_cod_ledger`
--
ALTER TABLE `rider_cod_ledger`
  ADD CONSTRAINT `fk_rider_cod_ledger_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_rider_cod_ledger_ptxn` FOREIGN KEY (`payment_transaction_id`) REFERENCES `payment_transactions` (`id`),
  ADD CONSTRAINT `fk_rider_cod_ledger_rider` FOREIGN KEY (`rider_id`) REFERENCES `riders` (`id`);

--
-- Constraints for table `rider_earnings_ledger`
--
ALTER TABLE `rider_earnings_ledger`
  ADD CONSTRAINT `fk_rider_earnings_ledger_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_rider_earnings_ledger_rider` FOREIGN KEY (`rider_id`) REFERENCES `riders` (`id`);

--
-- Constraints for table `rider_locations`
--
ALTER TABLE `rider_locations`
  ADD CONSTRAINT `fk_riderloc_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_riderloc_rider` FOREIGN KEY (`rider_id`) REFERENCES `riders` (`id`);

--
-- Constraints for table `rider_order_assignments`
--
ALTER TABLE `rider_order_assignments`
  ADD CONSTRAINT `fk_assignment_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`),
  ADD CONSTRAINT `fk_assignment_rider` FOREIGN KEY (`rider_id`) REFERENCES `riders` (`id`);

--
-- Constraints for table `rider_payout_requests`
--
ALTER TABLE `rider_payout_requests`
  ADD CONSTRAINT `fk_rider_payout_admin` FOREIGN KEY (`admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_rider_payout_ledger` FOREIGN KEY (`earnings_debit_ledger_id`) REFERENCES `rider_earnings_ledger` (`id`),
  ADD CONSTRAINT `fk_rider_payout_rider` FOREIGN KEY (`rider_id`) REFERENCES `riders` (`id`);

--
-- Constraints for table `service_areas`
--
ALTER TABLE `service_areas`
  ADD CONSTRAINT `fk_area_parent` FOREIGN KEY (`parent_id`) REFERENCES `service_areas` (`id`);

--
-- Constraints for table `support_tickets`
--
ALTER TABLE `support_tickets`
  ADD CONSTRAINT `fk_ticket_assigned_admin` FOREIGN KEY (`assigned_admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_ticket_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`);

--
-- Constraints for table `support_ticket_messages`
--
ALTER TABLE `support_ticket_messages`
  ADD CONSTRAINT `fk_ticketmsg_ticket` FOREIGN KEY (`ticket_id`) REFERENCES `support_tickets` (`id`);

--
-- Constraints for table `wallet_transactions`
--
ALTER TABLE `wallet_transactions`
  ADD CONSTRAINT `fk_wallettxn_admin` FOREIGN KEY (`admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_wallettxn_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`),
  ADD CONSTRAINT `fk_wallettxn_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`);

--
-- Constraints for table `wallet_withdrawals`
--
ALTER TABLE `wallet_withdrawals`
  ADD CONSTRAINT `fk_withdrawal_admin` FOREIGN KEY (`admin_id`) REFERENCES `admins` (`id`),
  ADD CONSTRAINT `fk_withdrawal_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`),
  ADD CONSTRAINT `fk_withdrawal_wallet_txn` FOREIGN KEY (`wallet_debit_txn_id`) REFERENCES `wallet_transactions` (`id`);
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
