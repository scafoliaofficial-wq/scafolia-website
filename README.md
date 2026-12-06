# Goldfish & Aquarium Platform

Public storefront (Flutter Web / PWA) plus a single-admin portal, backed by Supabase.
Spec: `Goldfish & Aquarium Platform — Technical Blueprint.md`. Work plan: `TASKS.md`.

## Stack
Flutter Web/PWA · Supabase (Postgres 15, Auth, Storage, Edge Functions, Realtime)

## Layout
- `supabase/migrations/` SQL migrations (applied in filename order)
- `supabase/functions/` Edge Functions (Deno)
- `supabase/tests/` SQL tests
- `app/` Flutter app
- `docs/` notes

## Backend (hosted Supabase, no Docker)
We use a hosted Supabase dev project instead of a local Docker stack.

```
supabase login
supabase link --project-ref <your-project-ref>
supabase db push          # applies supabase/migrations/*
supabase functions deploy generate-receipt
```

Run `supabase/seed.sql` and the tests in `supabase/tests/` by pasting them into the dashboard SQL Editor (dev project only, never production).

## Run the app
```
cd app
flutter run -d chrome --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```
