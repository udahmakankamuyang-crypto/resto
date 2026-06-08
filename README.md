# Resto SaaS — Multi-Tenant Restaurant Management Platform

Pure PHP 8+ • MySQL • Tailwind/Bootstrap (CDN) • Vanilla JS/jQuery • GSAP/AOS • Chart.js
No Node, no NPM, no Composer dependencies — plug-and-play for cPanel / shared hosting.

## Setup
1. Create a MySQL database (e.g. `resto_saas`).
2. Import `database/schema.sql`, then `database/seed.sql`.
3. Copy `config/config.sample.php` to `config/config.php` and set DB credentials.
4. Point your web root at the project root (the root `.htaccess` handles clean URLs).
5. Visit the site. Demo logins (password `Admin@123`):
   - Super Admin: `super@resto.test`
   - Resto Admins: `admin1@resto.test`, `admin2@resto.test`, `admin3@resto.test`

## Folder Structure
```
resto/
├── .htaccess                  # Clean routing (no .php) + security headers
├── .gitignore
├── index.php                  # Front controller / router entry (Step 4)
├── config/
│   ├── config.sample.php      # Copy -> config.php (DB creds, app settings)
│   └── config.php             # (git-ignored, you create this)
├── database/
│   ├── schema.sql             # Full 56-feature schema  ✅
│   └── seed.sql               # 3 restos + 1 super admin + 3 resto admins ✅
├── app/
│   ├── core/                  # Router, DB (PDO), Request, Response, Auth, Csrf, View, Session
│   ├── controllers/           # Frontend, Cart, Order, Reservation, Admin, SuperAdmin, KDS...
│   ├── models/                # Restaurant, User, Product, Category, Order, Coupon, Review...
│   ├── middleware/            # auth, role, tenant-scope, maintenance, csrf
│   └── helpers/               # money, time-menu (morning/night), seo, sanitize, whatsapp
├── includes/                  # bootstrap.php, functions.php (shared procedural helpers)
├── routes/                    # web.php (route map consumed by index.php)
├── views/
│   ├── layouts/               # app, admin, superadmin shells (dark/light, sticky header)
│   ├── partials/              # header, footer, cart-drawer, announcement-popup, skeletons
│   ├── frontend/              # home, menu, product, checkout, track, reservation, invoice
│   ├── admin/                 # dashboard, menu mgmt, orders, KDS, reservations, coupons...
│   ├── superadmin/            # platform dashboard, manage 3 restaurants, staff, logs
│   ├── auth/                  # login, forgot/reset password
│   └── errors/                # 403, 404, 500, maintenance
├── public/
│   ├── assets/{css,js,img}/   # custom styles, theme.js (dark mode), cart.js, charts.js
│   └── uploads/               # logos, product images (git-ignored)
├── storage/
│   ├── logs/                  # app + activity logs
│   └── cache/
└── cron/                      # daily_summary.php, expire_coupons.php (optional)
```

## Feature → Schema Map
All 56 features are backed by tables in `database/schema.sql`. Key mappings are
documented inline in that file (e.g. `-- #7 time-based menu windows`).

## Build Order (Step 4 — awaiting your command)
Pick where to start, e.g.:
- "Start with the core (router, PDO, auth, CSRF)"
- "Start with the Frontend UI (home + time-based menu + cart)"
- "Start with the Super Admin Dashboard"
- "Start with the Resto Admin Dashboard / KDS"
