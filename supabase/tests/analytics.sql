-- ANA-04: fixture test for stock_forecast. Run with:
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/analytics.sql
-- Everything runs inside a transaction that is rolled back.
begin;

insert into public.catalog_items (id, name, slug, kind, stock_quantity)
values ('aaaaaaaa-0000-0000-0000-000000000001', 'Test Fish', 'test-fish-ana', 'livestock', 5);

insert into public.restock_settings (item_id, lead_time_days, safety_buffer)
values ('aaaaaaaa-0000-0000-0000-000000000001', 7, 2);

-- 14 units sold yesterday (inside 7d and 30d), 16 sold 20 days ago (inside 30d only)
insert into public.stock_movements (item_id, delta, reason, created_at) values
  ('aaaaaaaa-0000-0000-0000-000000000001', -14, 'sale', now() - interval '1 day'),
  ('aaaaaaaa-0000-0000-0000-000000000001', -16, 'sale', now() - interval '20 days');

-- Expected: V7 = 14/7 = 2, V30 = 30/30 = 1, weighted = 1.7
--           DSO = 5 / 1.7 = 2.94
--           restock = ceil(1.7*7 + 2 - 5) = ceil(8.9) = 9
do $$
declare f record;
begin
  select * into f from public.stock_forecast
   where item_id = 'aaaaaaaa-0000-0000-0000-000000000001';

  assert f.v7 = 2.0000, format('v7 expected 2, got %s', f.v7);
  assert f.v30 = 1.0000, format('v30 expected 1, got %s', f.v30);
  assert f.weighted_velocity = 1.7000, format('weighted expected 1.7, got %s', f.weighted_velocity);
  assert f.days_until_stockout = 2.94, format('DSO expected 2.94, got %s', f.days_until_stockout);
  assert f.suggested_restock = 9, format('restock expected 9, got %s', f.suggested_restock);

  -- zero-velocity item must yield NULL DSO and non-negative restock
  insert into public.catalog_items (id, name, slug, kind, stock_quantity)
  values ('aaaaaaaa-0000-0000-0000-000000000002', 'Idle Fish', 'idle-fish-ana', 'livestock', 10);
  select * into f from public.stock_forecast
   where item_id = 'aaaaaaaa-0000-0000-0000-000000000002';
  assert f.days_until_stockout is null, 'idle item DSO must be null';
  assert f.suggested_restock = 0, format('idle restock expected 0, got %s', f.suggested_restock);

  raise notice 'analytics tests passed';
end $$;

rollback;
