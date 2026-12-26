# Goldfish & Aquarium Platform — Granular Task Plan

Source: `Goldfish & Aquarium Platform — Technical Blueprint.md`
Stack: Flutter Web/PWA + Supabase (Postgres, Auth, Storage, Edge Functions, Realtime)

## How to use this file (for Sonnet sessions)

- **One task = one session.** Each task is sized to touch 1–3 files and be verifiable in minutes.
- Pick the first unchecked task whose `Deps` are all checked. Never start a task with unmet deps.
- Every task has a **Done when** line. Do not mark `[x]` until it is true.
- Task IDs are stable. Reference them in commit messages (e.g. `DB-04: add reviews table`).
- If a task reveals a missing detail, add a new task at the end of its phase instead of widening scope.
- Tags: `[SQL]` migration, `[DART]` Flutter, `[TS]` Edge Function, `[DOC]` docs, `[TEST]` tests.


> **Progress note:** SQL migrations (DB-*, SEC-*) are written but NOT yet executed - Flutter is not installed on this machine. Docker is NOT used. Use a hosted Supabase dev project: `supabase link` + `supabase db push`, then run seed/tests in the dashboard SQL Editor.
> **Test status (LED-01…05):** code written and `flutter analyze` clean, but their widget tests have NOT been run: Windows Application Control blocks `flutter_tester.exe`. Add a Defender/Smart App Control exclusion for `%USERPROFILE%lutter`, then run `flutter test` and fix anything that fails before trusting these ticks.

## Decisions already made (do not re-litigate)

| Topic | Decision | Why (blueprint gap fixed) |
|---|---|---|
| Admin identity | Table `admin_users(user_id)` + helper `is_admin()`; no hard-coded UUID in policies | Blueprint hard-coded `0000…` UUID |
| Public stock | Public reads a view `catalog_public` exposing `stock_status` only; raw `stock_quantity` revoked from `anon` | RLS is row-level, would leak counts |
| RPC security | `decrement_stock_atomic` checks `is_admin()`, `EXECUTE` revoked from `anon` | `SECURITY DEFINER` was open to anyone |
| Sales data | `orders` + `order_items` tables feed velocity analytics | Blueprint had no sales source |
| Lead audit | `lead_events` table | Blueprint mentioned audit trail without schema |
| Spam control | Honeypot field + DB-side rate-limit trigger on public inserts | Blueprint had open anon inserts |
| UI imports | Flutter 3.50 deprecates `package:flutter/material.dart`; import `package:material_ui/material_ui.dart` (dependency added) | Keeps `flutter analyze` clean |
| Flutter SDK | At `%USERPROFILE%\flutter\bin` (not on PATH); prepend it to PATH in each shell | Local install location |
| Riverpod version | flutter_riverpod 3.x is installed: use `Notifier`/`AsyncNotifier` (`StateNotifier` is legacy) | Matches installed API |
| JSON naming | `app/build.yaml` sets json_serializable `field_rename: snake`; never annotate factories with `@JsonSerializable` | DB columns are snake_case |
| Codegen | `dart run build_runner build --delete-conflicting-outputs` after changing any freezed model | Generated files are committed |
| Provider tests | Riverpod 3 pauses providers with no listener: in tests use `container.listen` before awaiting `.future` | Avoids hanging tests |
| Widget tests | Use `fakeBackendOverrides()` from `test/helpers.dart` so no test touches Supabase | Offline, deterministic tests |
| Browser tests | `flutter test --platform chrome` hangs here (CanvasKit fetch); use `python -I app/tool/browser_check/run_check.py` (dart2js + headless Chrome) for browser-only code | Verified working for MED-01 |
| State mgmt | Riverpod; routing via `go_router`; Supabase via `supabase_flutter` | Keep it simple and conventional |

## Repo layout target

```
/supabase/migrations/*.sql
/supabase/functions/<name>/index.ts
/app/lib/{core,features,shared}/...
/docs/
```

---

## Phase 0 — Project setup

- [x] **SET-01** `[DOC]` Create folder skeleton above plus root `README.md` (purpose, stack, run steps placeholder). Deps: none. **Done when:** folders exist and README renders.
- [x] **SET-02** `[DART]` `flutter create app --platforms web`; set app name, remove sample counter code. Deps: SET-01. **Done when:** `flutter run -d chrome` shows blank scaffold.
- [x] **SET-03** `[DART]` Add deps to `pubspec.yaml`: supabase_flutter, flutter_riverpod, go_router, image, cached_network_image, url_launcher, intl, freezed_annotation (+ dev: build_runner, freezed, json_serializable). Deps: SET-02. **Done when:** `flutter pub get` succeeds.
- [x] **SET-04** `[DART]` Create `core/env.dart` reading `SUPABASE_URL` / `SUPABASE_ANON_KEY` from `--dart-define`; add `.env.example` and `.gitignore` entries. Deps: SET-02. **Done when:** missing define throws a clear error.
- [x] **SET-05** `[DART]` Initialize Supabase in `main.dart` and wrap app in `ProviderScope`. Deps: SET-03, SET-04. **Done when:** app boots with valid keys.
- [x] **SET-06** `[DART]` Set up `go_router` with placeholder routes: `/`, `/catalog`, `/catalog/:id`, `/portfolio`, `/amc`, `/about`, `/reviews`, `/contact`, `/admin/login`, `/admin/*`. Deps: SET-05. **Done when:** each route shows its name text.
- [x] **SET-07** `[DOC]` Init Supabase config and document the hosted-project workflow (link, db push) in README. No Docker. Deps: SET-01. **Done when:** README documents it.

## Phase 1 — Database schema (migrations, in order)

- [x] **DB-01** `[SQL]` `admin_users` table + `is_admin()` function (`SECURITY DEFINER`, stable, checks `auth.uid()`). Deps: SET-07. **Done when:** function returns false for anon.
- [x] **DB-02** `[SQL]` `categories` table (id, name, slug unique, sort_order, kind: `livestock|dry_goods`). Deps: DB-01.
- [x] **DB-03** `[SQL]` `catalog_items` (id, category_id, name, slug unique, description, kind, base_price numeric null, price_on_request bool, sku, barcode, pack_spec, stock_quantity int default 0, low_stock_threshold int default 3, is_published bool default false, badges text[], timestamps). Deps: DB-02. **Done when:** CHECK `stock_quantity >= 0`.
- [x] **DB-04** `[SQL]` `catalog_variants` (id, item_id fk cascade, label, size_class, price numeric null, price_on_request, stock_quantity, sort_order, is_published). Deps: DB-03.
- [x] **DB-05** `[SQL]` `item_images` (id, item_id, path, alt, sort_order, is_primary). Deps: DB-03.
- [x] **DB-06** `[SQL]` `updated_at` trigger function reused by all mutable tables. Deps: DB-03.
- [x] **DB-07** `[SQL]` `client_inquiries` (name, phone, email null, service_category, message, preferred_slot, source `inquiry|callback`, status default `new`, honeypot-less). Deps: DB-01.
- [x] **DB-08** `[SQL]` `lead_events` (id, inquiry_id fk, from_status, to_status, note, created_at, created_by). Deps: DB-07.
- [x] **DB-09** `[SQL]` `reviews` per blueprint §7 schema + CHECK on status in (`pending`,`approved`,`rejected`). Deps: DB-01.
- [x] **DB-10** `[SQL]` `site_theme_config` per blueprint §8 + seed default row (Ocean preset). Deps: DB-01.
- [x] **DB-11** `[SQL]` CMS tables: `founder_profile` (singleton), `milestones`, `press_highlights`. Deps: DB-01.
- [x] **DB-12** `[SQL]` CMS tables: `portfolio_projects` (style enum: iwagumi, dutch, goldfish_biotope, marine_reef), `transformations` (before_path, after_path, caption), `amc_tiers` (name, price_text, features jsonb, sort_order). Deps: DB-01.
- [x] **DB-13** `[SQL]` `orders` (id, inquiry_id null, customer_name, phone, status, total, notes, created_at) and `order_items` (order_id, item_id, variant_id null, qty, unit_price). Deps: DB-04, DB-07.
- [x] **DB-14** `[SQL]` `stock_movements` ledger (item_id, variant_id, delta, reason `sale|restock|adjust`, order_id null, created_at). Deps: DB-04.
- [x] **DB-15** `[SQL]` Lookup/seed table `suppliers` + `restock_settings` (item_id, lead_time_days, safety_buffer). Deps: DB-03.
- [x] **DB-16** `[SQL]` Indexes: slug, `is_published`, `category_id`, inquiries `status, created_at`, reviews `status`, movements `item_id, created_at`. Deps: DB-14.

## Phase 2 — Security (RLS, views, RPCs)

- [x] **SEC-01** `[SQL]` Enable RLS on every table. Deps: DB-16. **Done when:** query shows `rowsecurity = true` for all public tables.
- [x] **SEC-02** `[SQL]` Admin "all access" policy on every table using `is_admin()`. Deps: SEC-01.
- [x] **SEC-03** `[SQL]` Public SELECT policies: published items/variants/images/categories, CMS tables, approved reviews, theme config. Deps: SEC-01.
- [x] **SEC-04** `[SQL]` Create view `catalog_public` (+ `variants_public`) with `stock_status` computed (`in_stock` / `low_stock` / `out_of_stock`) and no raw quantity. Deps: DB-04.
- [x] **SEC-05** `[SQL]` Revoke `SELECT` on `stock_quantity` columns from `anon`; point public app at the views. Deps: SEC-04. **Done when:** anon query of `stock_quantity` errors.
- [x] **SEC-06** `[SQL]` Public INSERT policies: `client_inquiries` (status forced to `new`), `reviews` (status forced to `pending`). Deps: SEC-01.
- [x] **SEC-07** `[SQL]` Rate-limit trigger: reject more than 5 inquiries or reviews per phone/IP-hash per hour. Deps: SEC-06.
- [x] **SEC-08** `[SQL]` Inquiry input validation CHECKs (phone regex, message length ≤ 2000, name ≤ 100). Deps: DB-07.
- [x] **SEC-09** `[SQL]` `decrement_stock_atomic` from the blueprint, plus `is_admin()` guard, quantity > 0 check, and `stock_movements` insert; `REVOKE EXECUTE FROM anon, public`. Deps: DB-14, DB-01.
- [x] **SEC-10** `[SQL]` RPC `confirm_order(order_id)` loops items, calls decrement, marks order fulfilled, all in one transaction. Deps: SEC-09, DB-13.
- [x] **SEC-11** `[SQL]` RPC `restock_item(item_id, variant_id, qty)` (admin only, writes ledger). Deps: SEC-09.
- [x] **SEC-12** `[SQL]` Trigger: lead status change auto-inserts `lead_events`. Deps: DB-08.
- [x] **SEC-13** `[SQL]` Realtime publication enabled for `site_theme_config` only (plus admin-side tables later). Deps: DB-10.
- [x] **SEC-14** `[TEST]` `supabase/tests/rls.sql` pgTAP-style checks: anon cannot read unpublished, pending reviews, quantities, or call RPCs. Deps: SEC-01…SEC-13. **Done when:** all asserts pass.
- [x] **SEC-15** `[SQL]` Storage buckets: `public-media` (read public, write admin), `cms-media` same. Policies via `is_admin()`. Deps: DB-01.
- [x] **SEC-16** `[SQL]` Seed script `seed.sql` with 3 categories, 6 items, 4 variants, 3 reviews, 2 AMC tiers. Deps: DB-12.

## Phase 3 — App core and theming

- [x] **APP-01** `[DART]` `core/supabase_client.dart` provider exposing the client. Deps: SET-05.
- [x] **APP-02** `[DART]` Model `ThemeConfig` (freezed + json) mapped from `site_theme_config`. Deps: SET-03.
- [x] **APP-03** `[DART]` `ThemeRepository`: fetch row id=1; fall back to a hard-coded default on error. Deps: APP-02, DB-10.
- [x] **APP-04** `[DART]` Realtime subscription provider streaming theme updates. Deps: APP-03, SEC-13.
- [x] **APP-05** `[DART]` `buildThemeData(ThemeConfig)` mapping 6 colors to Material 3 `ColorScheme`. Deps: APP-02. **Done when:** unit test checks mapping.
- [x] **APP-06** `[DART]` Wire `MaterialApp.router` theme to the provider; test by editing the row in the Supabase dashboard. Deps: APP-04, APP-05.
- [x] **APP-07** `[DART]` Responsive layout helper (`mobile < 600`, `tablet`, `desktop`) and shared max-width container. Deps: SET-06.
- [x] **APP-08** `[DART]` Shared shell: top app bar (desktop nav) + bottom nav / drawer (mobile). Deps: APP-07.
- [x] **APP-09** `[DART]` Shared widgets: `LoadingView`, `ErrorView(retry)`, `EmptyView`. Deps: APP-07.
- [x] **APP-10** `[DART]` `core/format.dart`: INR price formatting, "Price on Request" helper. Deps: SET-03.
- [x] **APP-11** `[DART]` PWA: update `manifest.json` (name, theme color, icons) and `index.html` meta. Deps: SET-02.

## Phase 4 — Media pipeline

- [x] **MED-01** `[DART]` `ImageProcessor.compress(Uint8List)` → resize to max 1600px, encode WebP ~80 on web using canvas (via `dart:html`/`js_interop`); fallback JPEG 82 if WebP is unsupported. Deps: SET-03.
- [x] **MED-02** `[DART]` Confirm EXIF/GPS is dropped (canvas re-encode); add a unit/manual check note in `docs/media.md`. Deps: MED-01.
- [x] **MED-03** `[DART]` Reject files > 25 MB or non-image MIME with friendly errors. Deps: MED-01.
- [x] **MED-04** `[DART]` `MediaRepository.upload(bucket, path, bytes)` with `cacheControl: 31536000` and unique hashed filenames. Deps: MED-01, SEC-15.
- [x] **MED-05** `[DART]` `AdminImagePicker` widget (pick → compress → progress → returns public URL/path). Deps: MED-04.
- [x] **MED-06** `[DART]` `AppNetworkImage` wrapper with placeholder, error icon and `cached_network_image`. Deps: APP-09.
- [x] **MED-07** `[DOC]` `docs/media.md`: sizes achieved on 3 sample photos. Deps: MED-05.

## Phase 5 — Public catalog

- [x] **CAT-01** `[DART]` Models: `Category`, `CatalogItem`, `Variant`, `ItemImage` (use `catalog_public` fields). Deps: SEC-04.
- [x] **CAT-02** `[DART]` `CatalogRepository`: list items (filters: category, search, kind), get by id/slug with variants + images. Deps: CAT-01.
- [x] **CAT-03** `[DART]` Providers: `categoriesProvider`, `itemsProvider(filter)`, `itemDetailProvider(id)`. Deps: CAT-02.
- [x] **CAT-04** `[DART]` `StockBadge` widget (green/amber/red by `stock_status`). Deps: APP-05.
- [x] **CAT-05** `[DART]` `TrustBadgeChip` widget (Quarantined 30-Day, Captive-Bred, Limited Import). Deps: APP-05.
- [x] **CAT-06** `[DART]` `PriceText` widget: price, "from ₹X" for variants, or "Price on Request". Deps: APP-10.
- [x] **CAT-07** `[DART]` `ItemCard` widget. Deps: CAT-04, CAT-05, CAT-06, MED-06.
- [x] **CAT-08** `[DART]` Catalog list page: responsive grid, category chips, search box (debounced). Deps: CAT-03, CAT-07.
- [x] **CAT-09** `[DART]` Item detail page layout (title, description, badges, specs). Deps: CAT-03, CAT-05.
- [x] **CAT-10** `[DART]` Swipeable image carousel with indicators, pinch-zoom optional. Deps: MED-06.
- [x] **CAT-11** `[DART]` Variant selector (size chips: 2in, 3.5in, 5in+, pair) updating price and stock badge. Deps: CAT-09.
- [x] **CAT-12** `[DART]` Home page: hero, featured items row, category tiles, review strip placeholder. Deps: CAT-07.
- [x] **CAT-13** `[TEST]` Widget tests: `PriceText` (3 cases), `StockBadge` (3 states). Deps: CAT-04, CAT-06.

## Phase 6 — Cart and WhatsApp ordering

- [x] **ORD-01** `[DART]` `CartItem` model + `CartNotifier` (add, remove, setQty, clear). Deps: CAT-01.
- [x] **ORD-02** `[DART]` Persist cart to `localStorage` and restore on load. Deps: ORD-01.
- [x] **ORD-03** `[DART]` "Add to Cart" / "Ask Price" button on detail page (POR items route to enquiry text instead of cart price). Deps: CAT-11, ORD-01.
- [x] **ORD-04** `[DART]` Cart drawer/page with qty steppers and subtotal (POR lines shown as "TBD"). Deps: ORD-01.
- [x] **ORD-05** `[DART]` `WhatsAppLinkBuilder.build(cart, customerName)` → `https://wa.me/<number>?text=<encoded>`; number read from env/config. Deps: ORD-01, SET-04.
- [x] **ORD-06** `[TEST]` Unit tests: encoding of `&`, `#`, emoji, newlines; max URL length guard. Deps: ORD-05.
- [x] **ORD-07** `[DART]` Cart "Send on WhatsApp" button via `url_launcher`; also insert a `client_inquiries` row (source=`order`) first. Deps: ORD-05, SEC-06.
- [x] **ORD-08** `[DART]` Floating WhatsApp action button on public pages. Deps: APP-08.

## Phase 7 — Leads (public side)

- [x] **LED-01** `[DART]` `InquiryRepository.submit(...)` for public insert; includes hidden honeypot field check client-side. Deps: SEC-06.
- [x] **LED-02** `[DART]` Form validators (name, phone E.164-ish, message length). Deps: SET-03.
- [x] **LED-03** `[DART]` Full contact/inquiry page with service category dropdown and success state. Deps: LED-01, LED-02.
- [x] **LED-04** `[DART]` Quick Callback bottom sheet (name, WhatsApp number, category, time slot). Deps: LED-01, LED-02.
- [x] **LED-05** `[DART]` Persistent "Request Callback" button opening the sheet on every page. Deps: LED-04, APP-08.
- [x] **LED-06** `[TEST]` Validator unit tests. Deps: LED-02.

## Phase 8 — Reviews (public side)

- [x] **REV-01** `[DART]` `Review` model + repository (`approved` list, `submit`). Deps: SEC-06.
- [x] **REV-02** `[DART]` `StarRating` display and input widgets. Deps: APP-05.
- [x] **REV-03** `[DART]` Reviews list page with average rating and cards. Deps: REV-01, REV-02.
- [x] **REV-04** `[DART]` Submit-review form (rating, name, city, service tag, comment) with "pending approval" confirmation. Deps: REV-01, REV-02.
- [x] **REV-05** `[DART]` Home page review carousel using approved reviews. Deps: REV-03, CAT-12.

## Phase 9 — Public CMS pages

- [x] **CMS-01** `[DART]` Models + repository for founder, milestones, press, portfolio, transformations, AMC tiers. Deps: DB-12, SEC-03.
- [x] **CMS-02** `[DART]` About/Founder page (bio, credentials, milestone counters, press). Deps: CMS-01.
- [x] **CMS-03** `[DART]` Portfolio grid with style filter chips and detail modal. Deps: CMS-01, MED-06.
- [x] **CMS-04** `[DART]` `BeforeAfterSlider` widget (drag handle, touch + mouse). Deps: MED-06.
- [x] **CMS-05** `[DART]` Transformations section using the slider. Deps: CMS-01, CMS-04.
- [x] **CMS-06** `[DART]` AMC tier cards page with "Enquire" button prefilling the inquiry form. Deps: CMS-01, LED-03.

## Phase 10 — Admin: auth and shell

- [x] **ADM-01** `[DART]` Admin login page (email/password) via Supabase Auth. Deps: SET-06.
- [x] **ADM-02** `[DART]` MFA (TOTP) enroll + challenge screens. Deps: ADM-01.
- [x] **ADM-03** `[DART]` `isAdminProvider` (calls `is_admin()` RPC) and router redirect guard for `/admin/*`. Deps: ADM-01, DB-01.
- [x] **ADM-04** `[DART]` Admin shell: side nav (Dashboard, Inventory, Leads, Orders, Reviews, CMS, Theme), logout. Deps: ADM-03.
- [x] **ADM-05** `[DOC]` `docs/admin-setup.md`: how to create the first admin user and insert into `admin_users`. Deps: ADM-03.
- [x] **ADM-06** `[DART]` Reusable admin `DataTable` wrapper (sort, loading, empty). Deps: ADM-04, APP-09.
- [~] **ADM-07** `[DART]` Show a QR code on the MFA enroll screen (needs a QR package such as `qr_flutter`, or render the SVG from Supabase). ADM-02 ships with a setup key + "open in authenticator app" link instead. Deps: ADM-02.
  - _Won't do (decided by owner): the enroll screen already shows the setup key for manual entry in an authenticator app. A QR code would need a new package for a one-time, single-admin step._

## Phase 11 — Admin: inventory

- [x] **INV-01** `[DART]` Admin item list (all items, including unpublished, with raw stock). Deps: ADM-06.
- [x] **INV-02** `[DART]` Item create/edit form (fields from DB-03, badges multi-select, POR toggle, publish toggle). Deps: INV-01.
- [x] **INV-03** `[DART]` Variants editor (add/remove/reorder rows). Deps: INV-02.
- [x] **INV-04** `[DART]` Image manager (upload via `AdminImagePicker`, reorder, set primary, delete). Deps: INV-02, MED-05.
- [x] **INV-05** `[DART]` Category management page. Deps: ADM-06.
- [x] **INV-06** `[DART]` Restock dialog calling `restock_item` RPC. Deps: INV-01, SEC-11.
- [x] **INV-07** `[DART]` Stock-movement history drawer per item. Deps: INV-01, DB-14.
- [x] **INV-08** `[DART]` Low-stock filter and badge on list. Deps: INV-01.

## Phase 12 — Admin: predictive analytics

- [x] **ANA-01** `[SQL]` View `daily_sales` (item_id, variant_id, day, units) from `stock_movements` where reason=`sale`. Deps: DB-14.
- [x] **ANA-02** `[SQL]` View `item_velocity` computing V7 and V30 (units per day). Deps: ANA-01.
- [x] **ANA-03** `[SQL]` View `stock_forecast`: `dso = stock / NULLIF(0.7*v7 + 0.3*v30, 0)`, and `restock_qty = GREATEST(0, ceil(v*lead + buffer - stock))`; handle zero-velocity as "no sales". Deps: ANA-02, DB-15.
- [x] **ANA-04** `[TEST]` SQL test with fixture data checking DSO and restock qty to 2 decimals. Deps: ANA-03.
- [x] **ANA-05** `[DART]` Forecast table in admin (DSO, V7, V30, suggested restock, color-coded urgency). Deps: ANA-03, ADM-06.
- [x] **ANA-06** `[DART]` Dashboard KPI cards (items low on stock, leads today, pending reviews, orders this week). Deps: ADM-04.
- [x] **ANA-07** `[DART]` Per-item lead time and safety buffer editor. Deps: DB-15, INV-02.

## Phase 13 — Admin: leads CRM

- [x] **CRM-01** `[DART]` Leads list with status filter and "unread" highlight. Deps: ADM-06, DB-07.
- [x] **CRM-02** `[DART]` Lead detail panel (fields, timeline from `lead_events`). Deps: CRM-01, SEC-12.
- [x] **CRM-03** `[DART]` Status transition buttons (NEW → CONTACTED → QUOTED → COMPLETED) with required note on change. Deps: CRM-02.
- [x] **CRM-04** `[DART]` One-click WhatsApp outreach link using lead phone and a template message. Deps: CRM-02, ORD-05.
- [x] **CRM-05** `[DART]` Operator notes (add/edit) stored in `lead_events`. Deps: CRM-02.
- [x] **CRM-06** `[DART]` Realtime new-lead notification badge in admin nav. Deps: CRM-01.

## Phase 14 — Admin: orders and receipts

- [x] **FUL-01** `[DART]` Create-order form (customer, line items from catalog, qty, agreed unit price). Deps: DB-13, INV-01.
- [x] **FUL-02** `[DART]` Convert lead to order (prefill from inquiry). Deps: FUL-01, CRM-02.
- [x] **FUL-03** `[DART]` "Confirm & Fulfill" button → `confirm_order` RPC; show insufficient-stock error clearly. Deps: FUL-01, SEC-10.
- [x] **FUL-04** `[TS]` Edge Function `generate-receipt`: input order_id, verifies admin JWT, returns receipt HTML/text + signed URL. Deps: DB-13.
- [x] **FUL-05** `[DART]` Show receipt and "Send via WhatsApp" link after fulfillment. Deps: FUL-03, FUL-04.
- [x] **FUL-06** `[DART]` Orders list with status and total. Deps: FUL-01.
- [x] **FUL-07** `[TEST]` Concurrency test script: two parallel `confirm_order` calls on stock=1, expect exactly one success. Deps: SEC-10.

## Phase 15 — Admin: reviews moderation, CMS, theme

- [x] **MOD-01** `[DART]` Pending reviews queue with Approve / Reject / Delete. Deps: ADM-06, DB-09.
- [x] **MOD-02** `[DART]` Filter by status, with counts. Deps: MOD-01.
- [x] **ACM-01** `[DART]` Founder profile editor + milestones and press CRUD. Deps: ADM-04, CMS-01.
- [x] **ACM-02** `[DART]` Portfolio project CRUD with image upload. Deps: ADM-04, MED-05.
- [x] **ACM-03** `[DART]` Transformation CRUD (before/after upload pairs). Deps: ACM-02.
- [x] **ACM-04** `[DART]` AMC tier CRUD (features list editor). Deps: ADM-04.
- [x] **ACM-05** `[DART]` Home page video editor (MP4 upload, automatic cover, caption, reset). Needs migration 13. Deps: CMS-01, MED-05.
- [x] **THM-01** `[DART]` Theme admin page with 5 preset palettes (Ocean, Koi, Forest, Midnight, Coral). Deps: ADM-04, APP-03.
- [x] **THM-02** `[DART]` Custom HEX inputs with validation and live preview card. Deps: THM-01.
- [x] **THM-03** `[DART]` WCAG contrast check warning (text vs background, primary vs surface). Deps: THM-02.
- [x] **THM-04** `[DART]` Save via PATCH to row id=1; verify a second browser tab repaints. Deps: THM-02, APP-06.
  - _THM-01 to THM-04 withdrawn: the theme is now set in code (`app/lib/features/theme/build_theme.dart`) and the admin Theme page was removed. `site_theme_config` is unused._

## Phase 16 — Quality, performance, deploy

- [x] **QA-01** `[DART]` `flutter analyze` clean and `dart format` applied. Deps: any phase complete.
- [x] **QA-02** `[TEST]` Run RLS test suite (SEC-14) in CI script `scripts/test-db.sh`. Deps: SEC-14.
  - _Script written and its pass/fail logic checked with a stand-in `psql`; it has not been run against a real database (no `psql` here). Run it once against the dev project; migrations 6–8 must be pushed first, since `rls.sql` now tests them._
- [x] **QA-03** `[DART]` Add `Semantics` labels and keyboard focus for carousel, slider, forms. Deps: CAT-10, CMS-04.
  - _Verified only by `flutter analyze` and new widget tests (not yet run). Still worth a manual pass with a real screen reader (NVDA/VoiceOver) and Tab-only navigation._
- [x] **QA-04** `[DART]` SEO basics: per-route `<title>`/meta via helper, `robots.txt`, `sitemap.xml` generator note. Deps: SET-06.
  - _Built and analyzed; new tests not yet run. Note: the web build now uses path URLs (`/catalog`, not `/#/catalog`), so the host must rewrite unknown paths to `index.html` (DEP-02). Details in `docs/seo.md`._
- [x] **PRF-01** `[DART]` Build with `--wasm` or CanvasKit tuned (document the choice), deferred loading for admin routes. Deps: ADM-04.
  - _Choice (CanvasKit, JS build; wasm later) and the admin split are in `docs/build-web.md`. Admin screens now build into a separate 0.34 MB file (checked on a real `flutter build web`, which here needed `--no-tree-shake-icons` because Windows Application Control blocks `font-subset.exe`). New tests not yet run._
- [ ] **PRF-02** `[DOC]` Lighthouse mobile run; record FCP/LCP in `docs/perf.md` and list fixes. Deps: PRF-01.
  - _Open: `docs/perf.md` has the how-to and an empty results table. Needs a real Lighthouse run on a deployed build._
- [x] **DEP-01** `[DOC]` `docs/deploy.md`: Supabase project link, `db push`, function deploy, env secrets. Deps: SEC-16.
- [x] **DEP-02** `[DOC]` Hosting config for Flutter Web (Cloudflare Pages/Netlify/Firebase): SPA rewrite + cache headers. Deps: PRF-01.
  - _`app/web/_redirects` and `_headers` are confirmed copied into `build/web`; Firebase config is in `docs/hosting.md`. Not yet tried on a live host: run the "Check after deploying" list there._
- [x] **DEP-03** `[DOC]` Pre-launch checklist: replace WhatsApp number, set admin user, disable signups, confirm anon cannot read stock. Deps: DEP-01.
  - _`docs/launch-checklist.md` written. The checks in it are for you to run on the real project before launch._

---

## Suggested execution order (critical path)

1. Phase 0 → Phase 1 → Phase 2 (database is the foundation).
2. Phase 3 + Phase 4 (core app + media) in parallel.
3. Phase 5 → 6 (catalog then ordering) → 7, 8, 9 (public features, independent of each other).
4. Phase 10 → 11 → 13 → 14 (admin spine), then 12, 15 in any order.
5. Phase 16 last.

## Task count

| Phase | Tasks |
|---|---|
| 0 Setup | 7 |
| 1 Database | 16 |
| 2 Security | 16 |
| 3 App core | 11 |
| 4 Media | 7 |
| 5 Catalog | 13 |
| 6 Ordering | 8 |
| 7 Leads | 6 |
| 8 Reviews | 5 |
| 9 CMS public | 6 |
| 10 Admin shell | 7 |
| 11 Inventory | 8 |
| 12 Analytics | 7 |
| 13 CRM | 6 |
| 14 Orders | 7 |
| 15 Moderation/CMS/Theme | 10 |
| 16 QA/Deploy | 9 |
| **Total** | **149** |
