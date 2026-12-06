-- ANA-01, ANA-02, ANA-03
-- All views use security_invoker so the caller's RLS applies (admin only).

-- ===== ANA-01: daily sales =====
create view public.daily_sales with (security_invoker = true) as
select
  item_id,
  variant_id,
  date_trunc('day', created_at)::date as day,
  sum(-delta)::int as units
from public.stock_movements
where reason = 'sale'
group by item_id, variant_id, date_trunc('day', created_at)::date;

-- ===== ANA-02: velocity (units/day over 7 and 30 day windows) =====
create view public.item_velocity with (security_invoker = true) as
with stock_keys as (
  select i.id as item_id, null::uuid as variant_id, i.name as label, i.stock_quantity
  from public.catalog_items i
  where not exists (select 1 from public.catalog_variants v where v.item_id = i.id)
  union all
  select v.item_id, v.id, i.name || ' - ' || v.label, v.stock_quantity
  from public.catalog_variants v
  join public.catalog_items i on i.id = v.item_id
),
sales as (
  select
    item_id,
    variant_id,
    coalesce(sum(-delta) filter (where created_at >= now() - interval '7 days'), 0) as units_7,
    coalesce(sum(-delta) filter (where created_at >= now() - interval '30 days'), 0) as units_30
  from public.stock_movements
  where reason = 'sale'
  group by item_id, variant_id
)
select
  k.item_id,
  k.variant_id,
  k.label,
  k.stock_quantity,
  coalesce(s.units_7, 0)::numeric / 7  as v7,
  coalesce(s.units_30, 0)::numeric / 30 as v30
from stock_keys k
left join sales s
  on s.item_id = k.item_id and s.variant_id is not distinct from k.variant_id;

-- ===== ANA-03: forecast =====
-- weighted velocity = 0.7*V7 + 0.3*V30
-- DSO = stock / weighted velocity (NULL when there are no recent sales)
-- restock = ceil(weighted * lead_days + safety - stock), floored at 0
create view public.stock_forecast with (security_invoker = true) as
select
  v.item_id,
  v.variant_id,
  v.label,
  v.stock_quantity,
  round(v.v7, 4)  as v7,
  round(v.v30, 4) as v30,
  round(0.7 * v.v7 + 0.3 * v.v30, 4) as weighted_velocity,
  round(v.stock_quantity / nullif(0.7 * v.v7 + 0.3 * v.v30, 0), 2) as days_until_stockout,
  coalesce(r.lead_time_days, 7) as lead_time_days,
  coalesce(r.safety_buffer, 2) as safety_buffer,
  greatest(
    0,
    ceil((0.7 * v.v7 + 0.3 * v.v30) * coalesce(r.lead_time_days, 7)
         + coalesce(r.safety_buffer, 2) - v.stock_quantity)
  )::int as suggested_restock
from public.item_velocity v
left join public.restock_settings r on r.item_id = v.item_id;

-- Views must not be readable by anonymous visitors.
revoke all on public.daily_sales, public.item_velocity, public.stock_forecast from anon;
grant select on public.daily_sales, public.item_velocity, public.stock_forecast to authenticated;
