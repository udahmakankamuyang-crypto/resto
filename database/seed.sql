-- =============================================================================
--  RESTO SAAS — Demo Seed Data
--  Run AFTER schema.sql.
--  Default password for ALL demo accounts below: Admin@123
-- =============================================================================

SET FOREIGN_KEY_CHECKS = 0;

-- ---------------------------------------------------------------------------
-- 3 Restaurants (the multi-tenant requirement)
-- ---------------------------------------------------------------------------
INSERT INTO restaurants (id, name, slug, tagline, description, primary_color, secondary_color, phone, whatsapp_number, email, address, city, currency_code, currency_symbol, timezone, meta_title, meta_description)
VALUES
(1, 'Saffron & Smoke', 'saffron-smoke', 'Modern Indian Grill', 'Premium charcoal-grilled Indian cuisine with a contemporary twist.', '#e11d48', '#0f172a', '+1-555-0101', '15550101', 'hello@saffronsmoke.test', '12 Curry Lane', 'New York', 'USD', '$', 'America/New_York', 'Saffron & Smoke — Modern Indian Grill', 'Premium charcoal-grilled Indian cuisine, dine-in, takeaway & delivery.'),
(2, 'La Tavola', 'la-tavola', 'Authentic Italian Kitchen', 'Handmade pasta, wood-fired pizza, and Italian classics.', '#16a34a', '#1c1917', '+1-555-0202', '15550202', 'ciao@latavola.test', '88 Roma Street', 'Chicago', 'USD', '$', 'America/Chicago', 'La Tavola — Authentic Italian Kitchen', 'Handmade pasta and wood-fired pizza in the heart of the city.'),
(3, 'Sakura Ramen House', 'sakura-ramen', 'Japanese Comfort Food', 'Rich tonkotsu broth, fresh sushi, and authentic Japanese plates.', '#9333ea', '#18181b', '+1-555-0303', '15550303', 'konnichiwa@sakura.test', '7 Tokyo Ave', 'San Francisco', 'USD', '$', 'America/Los_Angeles', 'Sakura Ramen House — Japanese Comfort Food', 'Authentic ramen, sushi and Japanese comfort food.');

-- Per-restaurant financial settings
INSERT INTO restaurant_settings (restaurant_id, tax_rate, service_charge_rate, delivery_fee, min_order_amount, loyalty_enabled, loyalty_earn_rate, loyalty_redeem_value, tip_presets)
VALUES
(1, 8.50, 10.00, 4.99, 10.00, 1, 1.00, 0.01, JSON_ARRAY(5,10,15,20)),
(2, 7.25, 12.00, 3.99, 15.00, 1, 1.00, 0.01, JSON_ARRAY(10,15,18)),
(3, 9.00, 0.00, 5.50, 12.00, 0, 1.00, 0.01, JSON_ARRAY(5,10,15));

-- Operating hours (Mon-Sun) — sample: open 10:00-23:00 daily
INSERT INTO operating_hours (restaurant_id, day_of_week, open_time, close_time, is_closed) VALUES
(1,0,'10:00:00','23:00:00',0),(1,1,'10:00:00','23:00:00',0),(1,2,'10:00:00','23:00:00',0),
(1,3,'10:00:00','23:00:00',0),(1,4,'10:00:00','23:59:00',0),(1,5,'10:00:00','23:59:00',0),(1,6,'10:00:00','23:00:00',0),
(2,0,'11:00:00','22:30:00',0),(2,1,'11:00:00','22:30:00',0),(2,2,'11:00:00','22:30:00',0),
(2,3,'11:00:00','22:30:00',0),(2,4,'11:00:00','23:30:00',0),(2,5,'11:00:00','23:30:00',0),(2,6,'11:00:00','22:30:00',0),
(3,0,'12:00:00','22:00:00',0),(3,1,'12:00:00','22:00:00',0),(3,2,'12:00:00','22:00:00',0),
(3,3,'12:00:00','22:00:00',0),(3,4,'12:00:00','23:00:00',0),(3,5,'12:00:00','23:00:00',0),(3,6,'12:00:00','22:00:00',0);

-- ---------------------------------------------------------------------------
-- Users: 1 Super Admin + 3 Resto Admins  (password = Admin@123)
-- ---------------------------------------------------------------------------
INSERT INTO users (restaurant_id, role, name, email, phone, password_hash, status) VALUES
(NULL, 'super_admin',  'Platform Owner',   'super@resto.test',     '+1-555-0000', '$2y$12$T6wUhRG4Qx5bnXgu4U.16OwqpZM2Q.pqNBM8omq3xUL06dr2LQ83m', 'active'),
(1,    'resto_admin',  'Saffron Manager',  'admin1@resto.test',    '+1-555-0101', '$2y$12$T6wUhRG4Qx5bnXgu4U.16OwqpZM2Q.pqNBM8omq3xUL06dr2LQ83m', 'active'),
(2,    'resto_admin',  'Tavola Manager',   'admin2@resto.test',    '+1-555-0202', '$2y$12$T6wUhRG4Qx5bnXgu4U.16OwqpZM2Q.pqNBM8omq3xUL06dr2LQ83m', 'active'),
(3,    'resto_admin',  'Sakura Manager',   'admin3@resto.test',    '+1-555-0303', '$2y$12$T6wUhRG4Qx5bnXgu4U.16OwqpZM2Q.pqNBM8omq3xUL06dr2LQ83m', 'active');

-- Optional extra staff (waiter/chef) for Restaurant 1
INSERT INTO users (restaurant_id, role, name, email, phone, password_hash, status) VALUES
(1, 'waiter', 'Saffron Waiter', 'waiter1@resto.test', '+1-555-0111', '$2y$12$T6wUhRG4Qx5bnXgu4U.16OwqpZM2Q.pqNBM8omq3xUL06dr2LQ83m', 'active'),
(1, 'chef',   'Saffron Chef',   'chef1@resto.test',   '+1-555-0112', '$2y$12$T6wUhRG4Qx5bnXgu4U.16OwqpZM2Q.pqNBM8omq3xUL06dr2LQ83m', 'active');

-- ---------------------------------------------------------------------------
-- Sample categories (with morning/night periods) for Restaurant 1
-- ---------------------------------------------------------------------------
INSERT INTO categories (restaurant_id, name, slug, menu_period, icon, sort_order) VALUES
(1, 'Breakfast',   'breakfast',   'morning', 'fa-mug-saucer',  1),
(1, 'Lunch Mains', 'lunch-mains', 'all',     'fa-bowl-food',   2),
(1, 'Dinner Grill','dinner-grill','night',   'fa-fire',        3),
(1, 'Beverages',   'beverages',   'all',     'fa-martini-glass', 4);

-- ---------------------------------------------------------------------------
-- Sample products for Restaurant 1 (covers period, dietary, stock, flags)
-- ---------------------------------------------------------------------------
INSERT INTO products (restaurant_id, category_id, name, slug, short_description, base_price, menu_period, is_halal, spice_level, is_trending, is_bestseller, is_daily_special, calories, track_stock, stock_qty)
VALUES
(1, 1, 'Masala Omelette',     'masala-omelette',     'Fluffy eggs, onion, chili, coriander.',           7.50,  'morning', 1, 1, 1, 0, 0, 320, 0, 0),
(1, 1, 'Aloo Paratha',        'aloo-paratha',        'Stuffed potato flatbread with yogurt.',           6.00,  'morning', 1, 1, 0, 1, 0, 410, 0, 0),
(1, 3, 'Charcoal Lamb Chops', 'charcoal-lamb-chops', 'Marinated lamb, smoked over charcoal.',           18.90, 'night',   1, 2, 1, 1, 1, 540, 1, 12),
(1, 3, 'Tandoori Platter',    'tandoori-platter',    'Mixed grill: chicken, paneer, prawn.',            22.50, 'night',   1, 2, 0, 1, 0, 680, 1, 8),
(1, 2, 'Butter Chicken',      'butter-chicken',      'Creamy tomato gravy, served with naan.',          14.00, 'all',     1, 1, 1, 1, 0, 600, 0, 0),
(1, 4, 'Mango Lassi',         'mango-lassi',         'Sweet yogurt drink with fresh mango.',            4.50,  'all',     1, 0, 0, 0, 0, 180, 0, 0);

-- Variants for Mango Lassi (#9)
INSERT INTO product_variants (product_id, name, price_modifier, is_default, sort_order) VALUES
(6, 'Regular', 0.00, 1, 1),
(6, 'Large',   1.50, 0, 2);

-- Modifier group + modifiers (#10) for Butter Chicken
INSERT INTO modifier_groups (id, restaurant_id, name, min_select, max_select, is_required) VALUES
(1, 1, 'Add Extras', 0, 3, 0);
INSERT INTO modifiers (modifier_group_id, name, price, sort_order) VALUES
(1, 'Extra Naan',     2.00, 1),
(1, 'Extra Gravy',    1.50, 2),
(1, 'Extra Spicy',    0.00, 3);
INSERT INTO product_modifier_groups (product_id, modifier_group_id) VALUES (5, 1);

-- Tables / floor plan (#20, #29, #33)
INSERT INTO restaurant_tables (restaurant_id, table_number, capacity, zone, qr_token, is_vip, min_spend, status) VALUES
(1, 'T1', 2, 'Hall',  'qr-r1-t1', 0, 0.00, 'available'),
(1, 'T2', 4, 'Hall',  'qr-r1-t2', 0, 0.00, 'available'),
(1, 'T3', 6, 'Patio', 'qr-r1-t3', 0, 0.00, 'available'),
(1, 'VIP1', 10,'VIP Room','qr-r1-vip1', 1, 200.00, 'available');

-- Sample coupon (#41/#42)
INSERT INTO coupons (restaurant_id, code, description, type, value, min_spend, max_discount, usage_limit, starts_at, ends_at, is_active) VALUES
(1, 'WELCOME10', '10% off your first order', 'percentage', 10.00, 20.00, 15.00, 1000, NOW(), DATE_ADD(NOW(), INTERVAL 60 DAY), 1);

SET FOREIGN_KEY_CHECKS = 1;

-- =============================================================================
--  LOGIN CREDENTIALS (demo)
--    Super Admin : super@resto.test  / Admin@123
--    Resto 1     : admin1@resto.test / Admin@123
--    Resto 2     : admin2@resto.test / Admin@123
--    Resto 3     : admin3@resto.test / Admin@123
-- =============================================================================
