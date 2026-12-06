# Pre-launch checklist

Do this against the **production** Supabase project and the live site, in order. Tick each box only after you have seen the result yourself. Details live in `docs/deploy.md`, `docs/admin-setup.md` and `docs/hosting.md`.

## 1. Backend
- [ ] All migrations applied to prod (`supabase db push`). The `supabase/seed.sql` demo data is **not** loaded on prod.
- [ ] Edge Functions deployed, including `generate-receipt`.
- [ ] `scripts/test-db.sh` has passed on a **dev** project. (It refuses to run on anything else; never point it at prod.)

## 1b. Demo content (`supabase/demo_content.sql`)
The site was filled with sample content so it looks complete during review. Every demo row is flagged `is_sample = true` (migration `20260101000011_sample_flag.sql`) and the site shows a **Sample** label on it; sample reviews never count towards the average rating. Before launch:
- [ ] Run `supabase/remove_demo_content.sql` in the SQL Editor to delete every sample row at once (real rows are kept), **or** replace them one by one in the admin panel. A demo row you edit keeps its Sample label until you delete it and add your own.
- [ ] Delete the sample **reviews**. They are not real customers, and publishing them as real would mislead visitors.
- [ ] Replace the **milestone numbers** (years, aquascapes built, plant species, clients) with true figures, or delete them.
- [ ] Replace or delete every sample **product**, with real prices and stock.
- [ ] Replace every image whose path starts with `demo/` with a real photo (product photos show a "Demo image" mark).
- [ ] Rewrite the About text, portfolio projects, before/after captions and AMC plans in the client's own words.
- [ ] Review the fixed home-page wording (hero, the five offerings, process, approach) at the top of `app/lib/features/home/home_page.dart` and the contact details in `app/lib/core/site_info.dart`.
- [ ] Brand files (logo, banners, hero crops, video) are rebuilt from the originals in `assets/brand/` by `python scripts/make_brand_assets.py`. If the client sends higher-resolution originals (the tank photo is only 1280 px wide), replace them there and rerun it.

## 2. WhatsApp number
- [ ] The release build uses the real number: `--dart-define=WHATSAPP_NUMBER=<digits with country code, no + or spaces>`, e.g. `919876543210`.
- [ ] It is not the sample number from docs or `.env` files. Search the repo for it: `grep -rn "9876543210" .`
- [ ] On the live site, click the floating WhatsApp button and a cart "Order via WhatsApp" link. Confirm the chat opens to **your** number with the pre-filled message.

## 3. Admin user
- [ ] Exactly one admin exists (`docs/admin-setup.md`). Check in the SQL Editor:
  ```sql
  select u.email from public.admin_users a join auth.users u on u.id = a.user_id;
  ```
  It should list only the owner.
- [ ] The admin password is strong and unique. Two-step verification (TOTP) is enrolled; sign out and back in to confirm the code is asked for.
- [ ] Known gap: the database does not require the MFA step itself, only the app does. A stolen password alone still reaches the data through the API. Treat the password accordingly.

## 4. Sign-ups disabled
- [ ] Dashboard, Authentication, Providers, Email: **Allow new users to sign up** is off. (`enable_signup = false` in `supabase/config.toml` only affects local dev.)
- [ ] Also off: anonymous sign-ins, and any social provider you do not use.
- [ ] Test it. This must fail with a "signups not allowed" style error:
  ```
  curl -X POST "https://<ref>.supabase.co/auth/v1/signup" \
    -H "apikey: <anon key>" -H "Content-Type: application/json" \
    -d '{"email":"probe@example.com","password":"Probe-12345"}'
  ```
  If it succeeds, delete that user in the dashboard and fix the setting.

## 5. Anonymous visitors cannot read stock
Use the anon key only (the one in the built app). Each should return **no stock numbers**:
- [ ] `GET /rest/v1/catalog_items?select=stock_quantity` returns an error or `[]` (permission denied is expected).
- [ ] `GET /rest/v1/catalog_variants?select=*` same.
- [ ] `GET /rest/v1/stock_forecast?select=*`, `/rest/v1/orders?select=*`, `/rest/v1/client_inquiries?select=*`, `/rest/v1/admin_users?select=*`: error or `[]`.
- [ ] `GET /rest/v1/catalog_public?select=*` works and has **no** `stock_quantity` column (only a status such as in stock or out).

Example:
```
curl "https://<ref>.supabase.co/rest/v1/catalog_items?select=stock_quantity" \
  -H "apikey: <anon key>" -H "Authorization: Bearer <anon key>"
```

## 6. Keys and secrets
- [ ] The `service_role` key is not in the built app: `grep -c "service_role" build/web/main.dart.js*` gives 0 for every file.
- [ ] `git` history and the repo contain no `.env` or keys.
- [ ] The Supabase project's SMTP / email settings are set if you rely on auth emails.

## 7. Site
- [ ] Hosting checks in `docs/hosting.md` pass: deep links such as `/catalog` reload without a 404, and security headers are present.
- [ ] `/robots.txt` is served and the `Sitemap:` line points at the real domain (`docs/seo.md`).
- [ ] Lighthouse numbers recorded in `docs/perf.md`.
- [ ] Phone check: place a test inquiry via the contact form and see it appear in admin Leads; delete the test lead and any test order afterwards.
- [ ] Demo catalog items and reviews are removed or replaced with real ones.
