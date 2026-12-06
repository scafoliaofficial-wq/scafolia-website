# Deploying the backend (hosted Supabase, no Docker)

Use a separate **dev** project for testing and a **prod** project for launch. Never run `supabase/tests/*` or `scripts/concurrency_test.py` against prod.

## 1. Create and link the project
1. Create a project at supabase.com (note the project ref and DB password).
2. In a terminal at the repo root:
   ```
   supabase login
   supabase link --project-ref <project-ref>
   ```

## 2. Apply the schema
```
supabase db push
```
Applies `supabase/migrations/*` in filename order (admin/catalog → leads/CMS → orders → security → analytics).
If it fails, fix the SQL in the failing migration and push again (safe while the project is still empty).

## 3. Seed (dev only)
Open **Dashboard → SQL Editor**, paste `supabase/seed.sql`, run. Skip this on prod.

## 4. Run the tests (dev only)
**One command** (needs `psql`; see `scripts/test-db.sh` for details):
```
export DATABASE_URL='postgresql://postgres:<password>@db.<ref>.supabase.co:5432/postgres'
export DB_TEST_TARGET=dev
scripts/test-db.sh
```
It runs both SQL suites below, checks each printed its "passed" notice, and exits non-zero on any failure (usable in CI). Set the four variables from the concurrency step as well to run that test too.

Or by hand, paste and run in the SQL Editor:
- `supabase/tests/rls.sql` — expect notice `RLS tests passed`
- `supabase/tests/analytics.sql` — expect notice `analytics tests passed`

Then, after creating the admin (step 6):
```
set SUPABASE_URL=...  & set SUPABASE_ANON_KEY=...  & set ADMIN_EMAIL=...  & set ADMIN_PASSWORD=...
python -I scripts/concurrency_test.py
```
Expect `PASS`.

## 5. Edge Functions
```
supabase secrets set SHOP_NAME="Your Shop Name" DEFAULT_COUNTRY_CODE=91
supabase functions deploy generate-receipt
```
`SUPABASE_URL` and `SUPABASE_ANON_KEY` are injected automatically.

## 6. Create the single admin
1. **Dashboard → Authentication → Users → Add user** (email + strong password, auto-confirm).
2. Copy the user's UUID, then in the SQL Editor:
   ```sql
   insert into public.admin_users (user_id) values ('<user-uuid>');
   ```
3. Enable TOTP MFA under Authentication settings (the admin enrolls in the app).

## 7. Lock down auth
- **Authentication → Providers → Email:** turn **off** "Allow new users to sign up" (there is exactly one admin).
- Keep the `service_role` key out of the Flutter app and out of git. The app uses only the anon key.

## 8. App configuration
Build/run Flutter with:
```
--dart-define=SUPABASE_URL=https://<ref>.supabase.co
--dart-define=SUPABASE_ANON_KEY=<anon key>
--dart-define=WHATSAPP_NUMBER=<digits with country code>
```

## Rollback
Migrations are forward-only. On dev, the simplest reset is **Dashboard → Settings → Reset database**, then `supabase db push` again. On prod, write a new corrective migration instead.
