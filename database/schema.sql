-- =============================================================================
--  RESTO SAAS — Multi-Tenant Restaurant Management Platform
--  MySQL 8+ / MariaDB 10.4+  •  Engine: InnoDB  •  Charset: utf8mb4
-- =============================================================================
--  This schema supports the full 56-feature specification:
--    - Multi-tenant (1 Super Admin + 3 Resto Admins, 3 restaurants)
--    - Time-based (Morning/Night) menus
--    - Variants, modifiers, combos, stock, dietary badges, galleries
--    - Orders (dine-in / takeaway / delivery), split bill, tips, invoices
--    - Reservations, floor plan, VIP rooms, pre-orders
--    - Coupons, flash sales, loyalty, announcements
--    - Reviews, activity logs, staff roles, analytics
--    - CSRF/session storage, password resets
--
--  All access from PHP MUST use PDO prepared statements (anti-SQL-injection).
-- =============================================================================

SET FOREIGN_KEY_CHECKS = 0;
SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- -----------------------------------------------------------------------------
-- 1. RESTAURANTS (tenants)  — Features #1-#5, #56 (SEO), #3 (branding)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS restaurants (
    id                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    name                VARCHAR(150)    NOT NULL,
    slug                VARCHAR(160)    NOT NULL,
    tagline             VARCHAR(255)    DEFAULT NULL,
    description         TEXT            DEFAULT NULL,
    logo_path           VARCHAR(255)    DEFAULT NULL,          -- #3 custom branding
    cover_path          VARCHAR(255)    DEFAULT NULL,
    favicon_path        VARCHAR(255)    DEFAULT NULL,
    primary_color       VARCHAR(9)      NOT NULL DEFAULT '#e11d48',
    secondary_color     VARCHAR(9)      NOT NULL DEFAULT '#0f172a',
    phone               VARCHAR(30)     DEFAULT NULL,
    whatsapp_number     VARCHAR(30)     DEFAULT NULL,          -- #26 WhatsApp orders
    email               VARCHAR(150)    DEFAULT NULL,
    address             VARCHAR(255)    DEFAULT NULL,
    city                VARCHAR(100)    DEFAULT NULL,
    latitude            DECIMAL(10,7)   DEFAULT NULL,
    longitude           DECIMAL(10,7)   DEFAULT NULL,
    currency_code       VARCHAR(3)      NOT NULL DEFAULT 'USD',
    currency_symbol     VARCHAR(5)      NOT NULL DEFAULT '$',
    timezone            VARCHAR(64)     NOT NULL DEFAULT 'UTC',
    -- #7 time-based menu windows
    morning_start       TIME            NOT NULL DEFAULT '06:00:00',
    morning_end         TIME            NOT NULL DEFAULT '14:00:00',
    night_start         TIME            NOT NULL DEFAULT '14:01:00',
    night_end           TIME            NOT NULL DEFAULT '23:59:59',
    -- #5 maintenance mode
    maintenance_mode    TINYINT(1)      NOT NULL DEFAULT 0,
    maintenance_message VARCHAR(255)    DEFAULT NULL,
    is_active           TINYINT(1)      NOT NULL DEFAULT 1,
    -- #56 SEO meta
    meta_title          VARCHAR(180)    DEFAULT NULL,
    meta_description    VARCHAR(300)    DEFAULT NULL,
    meta_keywords       VARCHAR(300)    DEFAULT NULL,
    og_image            VARCHAR(255)    DEFAULT NULL,
    created_at          TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_restaurants_slug (slug)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 2. RESTAURANT SETTINGS  — Features #4 (hours), #6 (tax/service), loyalty cfg
--    Structured financial settings (1:1 with restaurant).
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS restaurant_settings (
    id                      BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id           BIGINT UNSIGNED NOT NULL,
    tax_rate                DECIMAL(5,2)    NOT NULL DEFAULT 0.00,   -- #6 percentage
    tax_inclusive           TINYINT(1)      NOT NULL DEFAULT 0,
    service_charge_rate     DECIMAL(5,2)    NOT NULL DEFAULT 0.00,   -- #6 percentage
    delivery_fee            DECIMAL(10,2)   NOT NULL DEFAULT 0.00,   -- #22
    min_order_amount        DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    -- #44 loyalty config
    loyalty_enabled         TINYINT(1)      NOT NULL DEFAULT 0,
    loyalty_earn_rate       DECIMAL(6,2)    NOT NULL DEFAULT 1.00,   -- points per currency unit
    loyalty_redeem_value    DECIMAL(6,2)    NOT NULL DEFAULT 0.01,   -- currency per point
    -- #25 tip presets (JSON array of percentages e.g. [5,10,15])
    tip_presets             JSON            DEFAULT NULL,
    allow_dine_in           TINYINT(1)      NOT NULL DEFAULT 1,
    allow_takeaway          TINYINT(1)      NOT NULL DEFAULT 1,
    allow_delivery          TINYINT(1)      NOT NULL DEFAULT 1,
    allow_reservations      TINYINT(1)      NOT NULL DEFAULT 1,
    created_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at              TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_settings_restaurant (restaurant_id),
    CONSTRAINT fk_settings_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Optional flexible key/value bag for arbitrary per-resto settings
CREATE TABLE IF NOT EXISTS settings_kv (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED DEFAULT NULL,               -- NULL = global/platform
    setting_key     VARCHAR(120)    NOT NULL,
    setting_value   TEXT            DEFAULT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_kv (restaurant_id, setting_key),
    CONSTRAINT fk_kv_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 3. OPERATING HOURS  — Feature #4 (dynamic operating hours per restaurant)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS operating_hours (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    day_of_week     TINYINT         NOT NULL,                   -- 0=Sun ... 6=Sat
    open_time       TIME            DEFAULT NULL,
    close_time      TIME            DEFAULT NULL,
    is_closed       TINYINT(1)      NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    UNIQUE KEY uq_hours (restaurant_id, day_of_week),
    CONSTRAINT fk_hours_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 4. USERS & STAFF ROLES  — Features #1, #2, #48 (roles), #44 (loyalty points)
--    role: super_admin | resto_admin | manager | waiter | chef | customer
--    restaurant_id is NULL for super_admin & for gu-est customers (global).
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED DEFAULT NULL,               -- tenant scope
    role            ENUM('super_admin','resto_admin','manager','waiter','chef','customer')
                        NOT NULL DEFAULT 'customer',
    name            VARCHAR(150)    NOT NULL,
    email           VARCHAR(190)    NOT NULL,
    phone           VARCHAR(30)     DEFAULT NULL,
    password_hash   VARCHAR(255)    NOT NULL,                   -- password_hash() bcrypt/argon2
    avatar_path     VARCHAR(255)    DEFAULT NULL,
    loyalty_points  INT             NOT NULL DEFAULT 0,         -- #44
    status          ENUM('active','suspended','pending') NOT NULL DEFAULT 'active',
    last_login_at   TIMESTAMP       NULL DEFAULT NULL,
    created_at      TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_users_email (email),
    KEY idx_users_restaurant (restaurant_id),
    KEY idx_users_role (role),
    CONSTRAINT fk_users_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Password reset tokens (Security)
CREATE TABLE IF NOT EXISTS password_resets (
    id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    email       VARCHAR(190)    NOT NULL,
    token_hash  VARCHAR(255)    NOT NULL,
    expires_at  TIMESTAMP       NOT NULL,
    created_at  TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_pwreset_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Server-side sessions / CSRF persistence — Features #53, #54
CREATE TABLE IF NOT EXISTS sessions (
    id            VARCHAR(128)  NOT NULL,
    user_id       BIGINT UNSIGNED DEFAULT NULL,
    ip_address    VARCHAR(45)   DEFAULT NULL,
    user_agent    VARCHAR(255)  DEFAULT NULL,
    payload       MEDIUMTEXT    DEFAULT NULL,
    last_activity INT UNSIGNED  NOT NULL,
    PRIMARY KEY (id),
    KEY idx_sessions_user (user_id),
    KEY idx_sessions_activity (last_activity)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 5. MENU CATEGORIES  — Features #7 (period), #8 (unlimited categories)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS categories (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    name            VARCHAR(120)    NOT NULL,
    slug            VARCHAR(140)    NOT NULL,
    description     VARCHAR(255)    DEFAULT NULL,
    image_path      VARCHAR(255)    DEFAULT NULL,
    icon            VARCHAR(60)     DEFAULT NULL,               -- FontAwesome class
    menu_period     ENUM('all','morning','night') NOT NULL DEFAULT 'all', -- #7
    sort_order      INT             NOT NULL DEFAULT 0,
    is_active       TINYINT(1)      NOT NULL DEFAULT 1,
    created_at      TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_cat_slug (restaurant_id, slug),
    KEY idx_cat_restaurant (restaurant_id),
    CONSTRAINT fk_cat_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 6. PRODUCTS  — Features #7,#9,#11,#12,#14,#15,#16,#17 + #52(rating cache)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS products (
    id                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id       BIGINT UNSIGNED NOT NULL,
    category_id         BIGINT UNSIGNED DEFAULT NULL,
    name                VARCHAR(160)    NOT NULL,
    slug                VARCHAR(180)    NOT NULL,
    short_description   VARCHAR(255)    DEFAULT NULL,
    description         TEXT            DEFAULT NULL,
    base_price          DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    compare_at_price    DECIMAL(10,2)   DEFAULT NULL,           -- strikethrough price
    image_path          VARCHAR(255)    DEFAULT NULL,           -- primary image
    menu_period         ENUM('all','morning','night') NOT NULL DEFAULT 'all', -- #7
    -- #11 stock / inventory
    track_stock         TINYINT(1)      NOT NULL DEFAULT 0,
    stock_qty           INT             NOT NULL DEFAULT 0,
    is_sold_out         TINYINT(1)      NOT NULL DEFAULT 0,     -- auto-hide flag
    -- #12 dietary / flags
    is_halal            TINYINT(1)      NOT NULL DEFAULT 0,
    is_vegan            TINYINT(1)      NOT NULL DEFAULT 0,
    is_vegetarian       TINYINT(1)      NOT NULL DEFAULT 0,
    is_gluten_free      TINYINT(1)      NOT NULL DEFAULT 0,
    spice_level         TINYINT         NOT NULL DEFAULT 0,     -- 0..3
    -- #14 highlights / #17 daily special
    is_trending         TINYINT(1)      NOT NULL DEFAULT 0,
    is_bestseller       TINYINT(1)      NOT NULL DEFAULT 0,
    is_daily_special    TINYINT(1)      NOT NULL DEFAULT 0,
    -- #15 nutritional info
    calories            INT             DEFAULT NULL,
    protein_g           DECIMAL(6,2)    DEFAULT NULL,
    carbs_g             DECIMAL(6,2)    DEFAULT NULL,
    fat_g               DECIMAL(6,2)    DEFAULT NULL,
    allergens           VARCHAR(255)    DEFAULT NULL,
    prep_time_min       INT             DEFAULT NULL,
    -- #52 review aggregates (denormalized cache)
    rating_avg          DECIMAL(3,2)    NOT NULL DEFAULT 0.00,
    rating_count        INT             NOT NULL DEFAULT 0,
    sold_count          INT             NOT NULL DEFAULT 0,     -- for bestseller calc
    sort_order          INT             NOT NULL DEFAULT 0,
    is_active           TINYINT(1)      NOT NULL DEFAULT 1,
    created_at          TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_prod_slug (restaurant_id, slug),
    KEY idx_prod_restaurant (restaurant_id),
    KEY idx_prod_category (category_id),
    KEY idx_prod_period (menu_period),
    KEY idx_prod_active (is_active),
    CONSTRAINT fk_prod_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_prod_category FOREIGN KEY (category_id)
        REFERENCES categories(id) ON DELETE SET NULL ON UPDATE CASCADE,
    FULLTEXT KEY ft_prod_search (name, short_description, description)  -- #18 live search
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- #16 multi-image gallery per product
CREATE TABLE IF NOT EXISTS product_images (
    id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    product_id  BIGINT UNSIGNED NOT NULL,
    image_path  VARCHAR(255)    NOT NULL,
    alt_text    VARCHAR(160)    DEFAULT NULL,
    sort_order  INT             NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    KEY idx_pimg_product (product_id),
    CONSTRAINT fk_pimg_product FOREIGN KEY (product_id)
        REFERENCES products(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- #9 product variants (Small/Medium/Large)
CREATE TABLE IF NOT EXISTS product_variants (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    product_id      BIGINT UNSIGNED NOT NULL,
    name            VARCHAR(80)     NOT NULL,                   -- e.g. "Large"
    price_modifier  DECIMAL(10,2)   NOT NULL DEFAULT 0.00,      -- +/- on base_price
    sku             VARCHAR(80)     DEFAULT NULL,
    is_default      TINYINT(1)      NOT NULL DEFAULT 0,
    sort_order      INT             NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    KEY idx_variant_product (product_id),
    CONSTRAINT fk_variant_product FOREIGN KEY (product_id)
        REFERENCES products(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- #10 add-on modifiers (grouped) e.g. group "Extras" -> "Extra Cheese +1.00"
CREATE TABLE IF NOT EXISTS modifier_groups (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    name            VARCHAR(120)    NOT NULL,                   -- e.g. "Choose your sauce"
    min_select      INT             NOT NULL DEFAULT 0,
    max_select      INT             NOT NULL DEFAULT 1,
    is_required     TINYINT(1)      NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    KEY idx_modgrp_restaurant (restaurant_id),
    CONSTRAINT fk_modgrp_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS modifiers (
    id                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    modifier_group_id   BIGINT UNSIGNED NOT NULL,
    name                VARCHAR(120)    NOT NULL,               -- e.g. "Extra Cheese"
    price               DECIMAL(10,2)   NOT NULL DEFAULT 0.00,  -- dynamic pricing
    is_default          TINYINT(1)      NOT NULL DEFAULT 0,
    sort_order          INT             NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    KEY idx_mod_group (modifier_group_id),
    CONSTRAINT fk_mod_group FOREIGN KEY (modifier_group_id)
        REFERENCES modifier_groups(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Pivot: which modifier groups apply to which products
CREATE TABLE IF NOT EXISTS product_modifier_groups (
    product_id          BIGINT UNSIGNED NOT NULL,
    modifier_group_id   BIGINT UNSIGNED NOT NULL,
    sort_order          INT             NOT NULL DEFAULT 0,
    PRIMARY KEY (product_id, modifier_group_id),
    CONSTRAINT fk_pmg_product FOREIGN KEY (product_id)
        REFERENCES products(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_pmg_group FOREIGN KEY (modifier_group_id)
        REFERENCES modifier_groups(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- #13 combo meal builder
CREATE TABLE IF NOT EXISTS combos (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    name            VARCHAR(160)    NOT NULL,
    slug            VARCHAR(180)    NOT NULL,
    description     TEXT            DEFAULT NULL,
    image_path      VARCHAR(255)    DEFAULT NULL,
    price           DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    menu_period     ENUM('all','morning','night') NOT NULL DEFAULT 'all',
    is_active       TINYINT(1)      NOT NULL DEFAULT 1,
    sort_order      INT             NOT NULL DEFAULT 0,
    created_at      TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_combo_slug (restaurant_id, slug),
    KEY idx_combo_restaurant (restaurant_id),
    CONSTRAINT fk_combo_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS combo_items (
    id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    combo_id    BIGINT UNSIGNED NOT NULL,
    product_id  BIGINT UNSIGNED NOT NULL,
    quantity    INT             NOT NULL DEFAULT 1,
    PRIMARY KEY (id),
    KEY idx_comboitem_combo (combo_id),
    CONSTRAINT fk_comboitem_combo FOREIGN KEY (combo_id)
        REFERENCES combos(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_comboitem_product FOREIGN KEY (product_id)
        REFERENCES products(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 7. TABLES & FLOOR PLAN  — Features #20 (QR dine-in), #29 (floor), #33 (VIP)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS restaurant_tables (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    table_number    VARCHAR(30)     NOT NULL,
    capacity        INT             NOT NULL DEFAULT 2,
    zone            VARCHAR(60)     DEFAULT NULL,               -- e.g. "Patio", "Hall"
    pos_x           INT             DEFAULT NULL,               -- #29 floor-plan coords
    pos_y           INT             DEFAULT NULL,
    qr_token        VARCHAR(64)     DEFAULT NULL,               -- #20 QR code payload
    is_vip          TINYINT(1)      NOT NULL DEFAULT 0,         -- #33 VIP room
    min_spend       DECIMAL(10,2)   NOT NULL DEFAULT 0.00,      -- #33 minimum spend
    status          ENUM('available','occupied','reserved','disabled') NOT NULL DEFAULT 'available',
    PRIMARY KEY (id),
    UNIQUE KEY uq_table (restaurant_id, table_number),
    UNIQUE KEY uq_table_qr (qr_token),
    KEY idx_table_restaurant (restaurant_id),
    CONSTRAINT fk_table_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 8. ORDERS  — Features #19-#28, #41-#43 (discounts), #47 (KDS), #51 (alerts)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS orders (
    id                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id       BIGINT UNSIGNED NOT NULL,
    order_number        VARCHAR(30)     NOT NULL,               -- human ref e.g. ORD-2026-0001
    customer_id         BIGINT UNSIGNED DEFAULT NULL,           -- #23 guest checkout = NULL
    customer_name       VARCHAR(150)    DEFAULT NULL,
    customer_phone      VARCHAR(30)     DEFAULT NULL,
    customer_email      VARCHAR(190)    DEFAULT NULL,
    order_type          ENUM('dine_in','takeaway','delivery') NOT NULL DEFAULT 'dine_in',
    table_id            BIGINT UNSIGNED DEFAULT NULL,           -- #20 dine-in
    -- financial breakdown
    subtotal            DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    tax_amount          DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    service_charge      DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    discount_amount     DECIMAL(10,2)   NOT NULL DEFAULT 0.00,  -- #41
    delivery_fee        DECIMAL(10,2)   NOT NULL DEFAULT 0.00,  -- #22
    tip_amount          DECIMAL(10,2)   NOT NULL DEFAULT 0.00,  -- #25
    total               DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    coupon_id           BIGINT UNSIGNED DEFAULT NULL,           -- #41
    coupon_code         VARCHAR(50)     DEFAULT NULL,
    loyalty_earned      INT             NOT NULL DEFAULT 0,     -- #44
    loyalty_redeemed    INT             NOT NULL DEFAULT 0,     -- #44
    -- #24 split bill (JSON of split portions)
    split_data          JSON            DEFAULT NULL,
    -- status pipeline (#27 tracking, #47 KDS)
    status              ENUM('pending','confirmed','preparing','ready','served','out_for_delivery','completed','cancelled')
                            NOT NULL DEFAULT 'pending',
    payment_status      ENUM('unpaid','paid','refunded') NOT NULL DEFAULT 'unpaid',
    payment_method      ENUM('cash','card','online','whatsapp') DEFAULT NULL,
    -- #21 takeaway scheduling / #22 delivery
    scheduled_for       DATETIME        DEFAULT NULL,
    delivery_address    VARCHAR(255)    DEFAULT NULL,
    notes               VARCHAR(500)    DEFAULT NULL,
    source              ENUM('web','qr','whatsapp','pos') NOT NULL DEFAULT 'web',
    created_at          TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_order_number (restaurant_id, order_number),
    KEY idx_order_restaurant (restaurant_id),
    KEY idx_order_status (status),
    KEY idx_order_created (created_at),
    CONSTRAINT fk_order_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_order_customer FOREIGN KEY (customer_id)
        REFERENCES users(id) ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT fk_order_table FOREIGN KEY (table_id)
        REFERENCES restaurant_tables(id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS order_items (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    order_id        BIGINT UNSIGNED NOT NULL,
    product_id      BIGINT UNSIGNED DEFAULT NULL,
    combo_id        BIGINT UNSIGNED DEFAULT NULL,
    variant_id      BIGINT UNSIGNED DEFAULT NULL,
    item_name       VARCHAR(180)    NOT NULL,                   -- snapshot at order time
    variant_name    VARCHAR(80)     DEFAULT NULL,
    modifiers_json  JSON            DEFAULT NULL,               -- #10 chosen add-ons snapshot
    unit_price      DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    quantity        INT             NOT NULL DEFAULT 1,
    line_total      DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    notes           VARCHAR(255)    DEFAULT NULL,
    kitchen_status  ENUM('queued','cooking','done') NOT NULL DEFAULT 'queued', -- #47 KDS
    PRIMARY KEY (id),
    KEY idx_oitem_order (order_id),
    CONSTRAINT fk_oitem_order FOREIGN KEY (order_id)
        REFERENCES orders(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_oitem_product FOREIGN KEY (product_id)
        REFERENCES products(id) ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT fk_oitem_combo FOREIGN KEY (combo_id)
        REFERENCES combos(id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- #27 order status tracking timeline
CREATE TABLE IF NOT EXISTS order_status_history (
    id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    order_id    BIGINT UNSIGNED NOT NULL,
    status      VARCHAR(40)     NOT NULL,
    changed_by  BIGINT UNSIGNED DEFAULT NULL,
    note        VARCHAR(255)    DEFAULT NULL,
    created_at  TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_osh_order (order_id),
    CONSTRAINT fk_osh_order FOREIGN KEY (order_id)
        REFERENCES orders(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 9. RESERVATIONS  — Features #29-#33
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reservations (
    id                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id       BIGINT UNSIGNED NOT NULL,
    customer_id         BIGINT UNSIGNED DEFAULT NULL,
    customer_name       VARCHAR(150)    NOT NULL,
    customer_phone      VARCHAR(30)     NOT NULL,
    customer_email      VARCHAR(190)    DEFAULT NULL,
    table_id            BIGINT UNSIGNED DEFAULT NULL,           -- #29 selected table
    party_size          INT             NOT NULL DEFAULT 2,     -- #31 capacity check
    reservation_date    DATE            NOT NULL,               -- #30 calendar
    time_slot           TIME            NOT NULL,               -- #30 slot
    duration_min        INT             NOT NULL DEFAULT 90,
    is_vip              TINYINT(1)      NOT NULL DEFAULT 0,     -- #33
    min_spend           DECIMAL(10,2)   NOT NULL DEFAULT 0.00,  -- #33
    pre_order_id        BIGINT UNSIGNED DEFAULT NULL,           -- #32 link to an order
    special_requests    VARCHAR(500)    DEFAULT NULL,
    status              ENUM('pending','confirmed','seated','completed','cancelled','no_show')
                            NOT NULL DEFAULT 'pending',
    created_at          TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_resv_restaurant (restaurant_id),
    KEY idx_resv_date (reservation_date),
    CONSTRAINT fk_resv_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_resv_table FOREIGN KEY (table_id)
        REFERENCES restaurant_tables(id) ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT fk_resv_preorder FOREIGN KEY (pre_order_id)
        REFERENCES orders(id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 10. MARKETING — Features #41-#45
-- -----------------------------------------------------------------------------
-- #41 promo / coupon engine + #42 min-spend
CREATE TABLE IF NOT EXISTS coupons (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    code            VARCHAR(50)     NOT NULL,
    description     VARCHAR(255)    DEFAULT NULL,
    type            ENUM('fixed','percentage') NOT NULL DEFAULT 'percentage',
    value           DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    min_spend       DECIMAL(10,2)   NOT NULL DEFAULT 0.00,      -- #42
    max_discount    DECIMAL(10,2)   DEFAULT NULL,               -- cap for percentage
    usage_limit     INT             DEFAULT NULL,               -- total redemptions allowed
    used_count      INT             NOT NULL DEFAULT 0,
    per_user_limit  INT             DEFAULT NULL,
    starts_at       DATETIME        DEFAULT NULL,
    ends_at         DATETIME        DEFAULT NULL,
    is_active       TINYINT(1)      NOT NULL DEFAULT 1,
    created_at      TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_coupon_code (restaurant_id, code),
    CONSTRAINT fk_coupon_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- #43 flash sale countdown
CREATE TABLE IF NOT EXISTS flash_sales (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    title           VARCHAR(160)    NOT NULL,
    product_id      BIGINT UNSIGNED DEFAULT NULL,
    sale_price      DECIMAL(10,2)   DEFAULT NULL,
    discount_percent DECIMAL(5,2)   DEFAULT NULL,
    starts_at       DATETIME        NOT NULL,
    ends_at         DATETIME        NOT NULL,
    is_active       TINYINT(1)      NOT NULL DEFAULT 1,
    PRIMARY KEY (id),
    KEY idx_flash_restaurant (restaurant_id),
    CONSTRAINT fk_flash_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_flash_product FOREIGN KEY (product_id)
        REFERENCES products(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- #45 announcement pop-up banners
CREATE TABLE IF NOT EXISTS announcements (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED DEFAULT NULL,               -- NULL = platform-wide
    title           VARCHAR(160)    NOT NULL,
    body            TEXT            DEFAULT NULL,
    image_path      VARCHAR(255)    DEFAULT NULL,
    cta_label       VARCHAR(60)     DEFAULT NULL,
    cta_url         VARCHAR(255)    DEFAULT NULL,
    display_type    ENUM('popup','banner','toast') NOT NULL DEFAULT 'popup',
    starts_at       DATETIME        DEFAULT NULL,
    ends_at         DATETIME        DEFAULT NULL,
    is_active       TINYINT(1)      NOT NULL DEFAULT 1,
    PRIMARY KEY (id),
    KEY idx_ann_restaurant (restaurant_id),
    CONSTRAINT fk_ann_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- #44 loyalty points ledger
CREATE TABLE IF NOT EXISTS loyalty_transactions (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    user_id         BIGINT UNSIGNED NOT NULL,
    order_id        BIGINT UNSIGNED DEFAULT NULL,
    points          INT             NOT NULL,                   -- + earn / - redeem
    type            ENUM('earn','redeem','adjust','expire') NOT NULL,
    note            VARCHAR(255)    DEFAULT NULL,
    created_at      TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_loyalty_user (user_id),
    CONSTRAINT fk_loyalty_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_loyalty_user FOREIGN KEY (user_id)
        REFERENCES users(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Coupon redemption log (enforces per-user limits)
CREATE TABLE IF NOT EXISTS coupon_redemptions (
    id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    coupon_id   BIGINT UNSIGNED NOT NULL,
    order_id    BIGINT UNSIGNED DEFAULT NULL,
    user_id     BIGINT UNSIGNED DEFAULT NULL,
    created_at  TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_redeem_coupon (coupon_id),
    CONSTRAINT fk_redeem_coupon FOREIGN KEY (coupon_id)
        REFERENCES coupons(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 11. REVIEWS  — Feature #52 (review & rating management)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reviews (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    product_id      BIGINT UNSIGNED DEFAULT NULL,               -- NULL = restaurant-level
    order_id        BIGINT UNSIGNED DEFAULT NULL,
    customer_id     BIGINT UNSIGNED DEFAULT NULL,
    customer_name   VARCHAR(150)    NOT NULL,
    rating          TINYINT         NOT NULL,                   -- 1..5
    comment         TEXT            DEFAULT NULL,
    status          ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
    created_at      TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_review_restaurant (restaurant_id),
    KEY idx_review_product (product_id),
    CONSTRAINT fk_review_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_review_product FOREIGN KEY (product_id)
        REFERENCES products(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 12. ACTIVITY LOGS  — Feature #49 (who edited what)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS activity_logs (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED DEFAULT NULL,
    user_id         BIGINT UNSIGNED DEFAULT NULL,
    action          VARCHAR(80)     NOT NULL,                   -- e.g. "product.update"
    entity_type     VARCHAR(60)     DEFAULT NULL,               -- e.g. "product"
    entity_id       BIGINT UNSIGNED DEFAULT NULL,
    description     VARCHAR(500)    DEFAULT NULL,
    meta_json       JSON            DEFAULT NULL,               -- before/after diff
    ip_address      VARCHAR(45)     DEFAULT NULL,
    user_agent      VARCHAR(255)    DEFAULT NULL,
    created_at      TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_log_restaurant (restaurant_id),
    KEY idx_log_user (user_id),
    KEY idx_log_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 13. ANALYTICS (optional daily rollup)  — Feature #46, #50
--     Live charts can query orders directly; this speeds up dashboards.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS daily_sales_summary (
    id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    restaurant_id   BIGINT UNSIGNED NOT NULL,
    sale_date       DATE            NOT NULL,
    orders_count    INT             NOT NULL DEFAULT 0,
    gross_sales     DECIMAL(12,2)   NOT NULL DEFAULT 0.00,
    discounts       DECIMAL(12,2)   NOT NULL DEFAULT 0.00,
    tax_collected   DECIMAL(12,2)   NOT NULL DEFAULT 0.00,
    tips_collected  DECIMAL(12,2)   NOT NULL DEFAULT 0.00,
    net_sales       DECIMAL(12,2)   NOT NULL DEFAULT 0.00,
    PRIMARY KEY (id),
    UNIQUE KEY uq_summary (restaurant_id, sale_date),
    CONSTRAINT fk_summary_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;

-- =============================================================================
--  END OF SCHEMA — see database/seed.sql for demo data (3 restaurants,
--  1 super admin + 3 resto admins). Run schema.sql first, then seed.sql.
-- =============================================================================
