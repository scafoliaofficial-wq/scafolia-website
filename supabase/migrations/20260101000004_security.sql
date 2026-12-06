-- SEC-01 .. SEC-13, SEC-15

-- ===== SEC-01: enable RLS everywhere =====
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

-- ===== SEC-02: admin full access on every table =====
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format(
      'create policy "Admin all access" on public.%I for all to authenticated
         using (public.is_admin()) with check (public.is_admin())', t);
  end loop;
end $$;

-- ===== SEC-03: public read policies =====
create policy "Public read categories" on public.categories
  for select to anon, authenticated using (true);
create policy "Public read published items" on public.catalog_items
  for select to anon, authenticated using (is_published = true);
create policy "Public read published variants" on public.catalog_variants
  for select to anon, authenticated using (
    is_published = true and exists (
      select 1 from public.catalog_items i where i.id = item_id and i.is_published));
create policy "Public read images of published items" on public.item_images
  for select to anon, authenticated using (
    exists (select 1 from public.catalog_items i where i.id = item_id and i.is_published));
create policy "Public read approved reviews" on public.reviews
  for select to anon, authenticated using (status = 'approved');
create policy "Public read theme" on public.site_theme_config
  for select to anon, authenticated using (true);
create policy "Public read founder" on public.founder_profile
  for select to anon, authenticated using (true);
create policy "Public read milestones" on public.milestones
  for select to anon, authenticated using (true);
create policy "Public read press" on public.press_highlights
  for select to anon, authenticated using (true);
create policy "Public read portfolio" on public.portfolio_projects
  for select to anon, authenticated using (is_published);
create policy "Public read transformations" on public.transformations
  for select to anon, authenticated using (is_published);
create policy "Public read amc" on public.amc_tiers
  for select to anon, authenticated using (is_published);

-- ===== SEC-04 / SEC-05: stock-hiding views =====
-- Views run with owner rights (security_invoker off) so they can read stock,
-- but they only expose published rows and a derived status, never the count.
create view public.catalog_public as
select
  i.id, i.category_id, i.name, i.slug, i.description, i.kind,
  i.base_price, i.price_on_request, i.sku, i.pack_spec, i.badges,
  case
    when i.stock_quantity <= 0 then 'out_of_stock'
    when i.stock_quantity <= i.low_stock_threshold then 'low_stock'
    else 'in_stock'
  end as stock_status,
  i.created_at
from public.catalog_items i
where i.is_published = true;

create view public.variants_public as
select
  v.id, v.item_id, v.label, v.size_class, v.price, v.price_on_request, v.sort_order,
  case
    when v.stock_quantity <= 0 then 'out_of_stock'
    when v.stock_quantity <= i.low_stock_threshold then 'low_stock'
    else 'in_stock'
  end as stock_status
from public.catalog_variants v
join public.catalog_items i on i.id = v.item_id
where v.is_published = true and i.is_published = true;

grant select on public.catalog_public, public.variants_public to anon, authenticated;

-- Remove raw-table access to quantities for anon: drop the direct public
-- read policies on the base tables so the app must use the views.
drop policy "Public read published items" on public.catalog_items;
drop policy "Public read published variants" on public.catalog_variants;
revoke select on public.catalog_items, public.catalog_variants from anon;

-- ===== SEC-06 / SEC-08: public inserts with validation =====
alter table public.client_inquiries
  add constraint inquiry_name_len check (char_length(name) between 1 and 100),
  add constraint inquiry_phone_fmt check (phone ~ '^\+?[0-9 \-]{7,16}$'),
  add constraint inquiry_msg_len check (message is null or char_length(message) <= 2000);

alter table public.reviews
  add constraint review_name_len check (char_length(client_name) between 1 and 100),
  add constraint review_comment_len check (char_length(comment) between 1 and 2000);

create policy "Public insert inquiries" on public.client_inquiries
  for insert to anon with check (status = 'new' and is_read = false);
create policy "Public insert reviews" on public.reviews
  for insert to anon with check (status = 'pending');

-- ===== SEC-07: rate limiting (5 per hour per phone / per name+city) =====
create or replace function public.limit_inquiry_rate()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from public.client_inquiries
        where phone = new.phone and created_at > now() - interval '1 hour') >= 5 then
    raise exception 'Too many requests, please try later';
  end if;
  return new;
end $$;
create trigger trg_inquiry_rate before insert on public.client_inquiries
  for each row execute function public.limit_inquiry_rate();

create or replace function public.limit_review_rate()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from public.reviews
        where client_name = new.client_name and location_city = new.location_city
          and created_at > now() - interval '1 hour') >= 3 then
    raise exception 'Too many reviews, please try later';
  end if;
  return new;
end $$;
create trigger trg_review_rate before insert on public.reviews
  for each row execute function public.limit_review_rate();

-- ===== SEC-09: atomic decrement (admin only, writes ledger) =====
create or replace function public.decrement_stock_atomic(
  p_item_id uuid, p_variant_id uuid, p_quantity int, p_order_id uuid default null
) returns boolean
language plpgsql security definer set search_path = public as $$
declare v_stock int;
begin
  if not public.is_admin() then
    raise exception 'Not authorized';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'Quantity must be positive';
  end if;

  if p_variant_id is not null then
    select stock_quantity into v_stock from public.catalog_variants
      where id = p_variant_id and item_id = p_item_id for update;
    if not found then raise exception 'Variant not found'; end if;
    if v_stock < p_quantity then
      raise exception 'Insufficient variant inventory: % available, % requested', v_stock, p_quantity;
    end if;
    update public.catalog_variants set stock_quantity = stock_quantity - p_quantity
      where id = p_variant_id;
  else
    select stock_quantity into v_stock from public.catalog_items
      where id = p_item_id for update;
    if not found then raise exception 'Item not found'; end if;
    if v_stock < p_quantity then
      raise exception 'Insufficient master inventory: % available, % requested', v_stock, p_quantity;
    end if;
    update public.catalog_items set stock_quantity = stock_quantity - p_quantity
      where id = p_item_id;
  end if;

  insert into public.stock_movements (item_id, variant_id, delta, reason, order_id)
    values (p_item_id, p_variant_id, -p_quantity, 'sale', p_order_id);
  return true;
end $$;

revoke execute on function public.decrement_stock_atomic(uuid, uuid, int, uuid) from public, anon;
grant execute on function public.decrement_stock_atomic(uuid, uuid, int, uuid) to authenticated;

-- ===== SEC-10: confirm_order =====
create or replace function public.confirm_order(p_order_id uuid)
returns boolean
language plpgsql security definer set search_path = public as $$
declare r record; v_status text;
begin
  if not public.is_admin() then raise exception 'Not authorized'; end if;
  select status into v_status from public.orders where id = p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_status <> 'draft' then raise exception 'Order is already %', v_status; end if;

  for r in select item_id, variant_id, qty from public.order_items where order_id = p_order_id loop
    perform public.decrement_stock_atomic(r.item_id, r.variant_id, r.qty, p_order_id);
  end loop;

  update public.orders set status = 'fulfilled', fulfilled_at = now() where id = p_order_id;
  return true;
end $$;

revoke execute on function public.confirm_order(uuid) from public, anon;
grant execute on function public.confirm_order(uuid) to authenticated;

-- ===== SEC-11: restock_item =====
create or replace function public.restock_item(p_item_id uuid, p_variant_id uuid, p_qty int)
returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Not authorized'; end if;
  if p_qty is null or p_qty <= 0 then raise exception 'Quantity must be positive'; end if;

  if p_variant_id is not null then
    update public.catalog_variants set stock_quantity = stock_quantity + p_qty
      where id = p_variant_id and item_id = p_item_id;
  else
    update public.catalog_items set stock_quantity = stock_quantity + p_qty
      where id = p_item_id;
  end if;
  if not found then raise exception 'Item or variant not found'; end if;

  insert into public.stock_movements (item_id, variant_id, delta, reason)
    values (p_item_id, p_variant_id, p_qty, 'restock');
  return true;
end $$;

revoke execute on function public.restock_item(uuid, uuid, int) from public, anon;
grant execute on function public.restock_item(uuid, uuid, int) to authenticated;

-- ===== SEC-12: lead status audit trigger =====
create or replace function public.log_lead_status()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status then
    insert into public.lead_events (inquiry_id, from_status, to_status, created_by)
      values (new.id, old.status, new.status, auth.uid());
  end if;
  return new;
end $$;
create trigger trg_lead_status after update on public.client_inquiries
  for each row execute function public.log_lead_status();

-- ===== SEC-13: realtime for theme (and new leads for admin badge) =====
alter publication supabase_realtime add table public.site_theme_config;
alter publication supabase_realtime add table public.client_inquiries;

-- ===== SEC-15: storage buckets and policies =====
insert into storage.buckets (id, name, public) values
  ('public-media', 'public-media', true),
  ('cms-media', 'cms-media', true)
on conflict (id) do nothing;

create policy "Public read media" on storage.objects
  for select to anon, authenticated using (bucket_id in ('public-media', 'cms-media'));
create policy "Admin write media" on storage.objects
  for all to authenticated
  using (bucket_id in ('public-media', 'cms-media') and public.is_admin())
  with check (bucket_id in ('public-media', 'cms-media') and public.is_admin());
