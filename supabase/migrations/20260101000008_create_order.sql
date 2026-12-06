-- ===== FUL-01: create a draft order atomically =====
-- Stock is NOT touched here; confirm_order does that. Total is computed from the lines.
create or replace function public.create_order(
  p_customer_name text, p_phone text, p_notes text, p_inquiry_id uuid, p_items jsonb)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_name text := btrim(coalesce(p_customer_name, ''));
  v_phone text := btrim(coalesce(p_phone, ''));
  v_notes text := nullif(btrim(coalesce(p_notes, '')), '');
  v_id uuid;
  v_total numeric(12,2) := 0;
  r record;
  v_variant_count int;
begin
  if not public.is_admin() then raise exception 'Not authorized'; end if;
  if v_name = '' or length(v_name) > 100 then raise exception 'Invalid customer name'; end if;
  if v_phone !~ '^\+?[0-9 \-]{7,16}$' then raise exception 'Invalid phone number'; end if;
  if v_notes is not null and length(v_notes) > 1000 then raise exception 'Notes too long'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0 then
    raise exception 'An order needs at least one item';
  end if;
  if jsonb_array_length(p_items) > 50 then raise exception 'Too many items'; end if;
  if p_inquiry_id is not null
     and not exists (select 1 from public.client_inquiries where id = p_inquiry_id) then
    raise exception 'Lead not found';
  end if;

  insert into public.orders (inquiry_id, customer_name, phone, notes)
    values (p_inquiry_id, v_name, v_phone, v_notes)
    returning id into v_id;

  for r in
    select (e->>'item_id')::uuid as item_id,
           nullif(e->>'variant_id', '')::uuid as variant_id,
           (e->>'qty')::int as qty,
           (e->>'unit_price')::numeric as unit_price
    from jsonb_array_elements(p_items) e
  loop
    if r.qty is null or r.qty < 1 or r.qty > 9999 then raise exception 'Invalid quantity'; end if;
    if r.unit_price is null or r.unit_price < 0 or r.unit_price > 9999999 then
      raise exception 'Invalid price';
    end if;
    if not exists (select 1 from public.catalog_items where id = r.item_id) then
      raise exception 'Item not found';
    end if;
    select count(*) into v_variant_count from public.catalog_variants where item_id = r.item_id;
    if v_variant_count > 0 and r.variant_id is null then
      raise exception 'Choose a variant for this item';
    end if;
    if r.variant_id is not null and not exists (
         select 1 from public.catalog_variants where id = r.variant_id and item_id = r.item_id) then
      raise exception 'Variant does not belong to the item';
    end if;
    insert into public.order_items (order_id, item_id, variant_id, qty, unit_price)
      values (v_id, r.item_id, r.variant_id, r.qty, round(r.unit_price, 2));
    v_total := v_total + r.qty * round(r.unit_price, 2);
  end loop;

  update public.orders set total = v_total where id = v_id;
  return v_id;
end $$;

revoke execute on function public.create_order(text, text, text, uuid, jsonb) from public, anon;
grant execute on function public.create_order(text, text, text, uuid, jsonb) to authenticated;
