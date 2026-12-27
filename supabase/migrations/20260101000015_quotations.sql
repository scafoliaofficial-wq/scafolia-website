-- Quotations and saved clients, used at /admin/quotations. Admin only.
-- Safe to run more than once.

-- ===== Saved clients: one per phone number =====
create table if not exists public.clients (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 1 and 100),
  phone text not null check (phone ~ '^\+?[0-9 \-]{7,16}$'),
  -- The same number typed with or without the country code is the same client.
  phone_key text generated always as
    (right(regexp_replace(phone, '[^0-9]', '', 'g'), 10)) stored unique,
  email text check (char_length(email) <= 200),
  address text check (char_length(address) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
drop trigger if exists trg_clients_updated on public.clients;
create trigger trg_clients_updated
  before update on public.clients
  for each row execute function public.set_updated_at();

-- ===== Quotations =====
-- Client details are copied in, so an old quotation never changes when the
-- saved client does.
create table if not exists public.quotations (
  id uuid primary key default gen_random_uuid(),
  quote_no int not null unique check (quote_no between 1 and 999999),
  quote_date date not null,
  status text not null default 'draft'
    check (status in ('draft', 'sent', 'accepted', 'declined')),
  client_id uuid references public.clients(id) on delete set null,
  client_name text not null,
  client_phone text not null,
  client_email text,
  client_address text,
  subject text,
  notes text,
  terms text,
  discount numeric(12,2) not null default 0 check (discount >= 0),
  tax_rate numeric(5,2) not null default 0 check (tax_rate between 0 and 100),
  subtotal numeric(14,2) not null default 0,
  tax numeric(14,2) not null default 0,
  total numeric(14,2) not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists idx_quotations_client on public.quotations (client_id);
drop trigger if exists trg_quotations_updated on public.quotations;
create trigger trg_quotations_updated
  before update on public.quotations
  for each row execute function public.set_updated_at();

-- item_id is empty for lines typed in by hand. The description is kept when an
-- inventory item is deleted.
create table if not exists public.quotation_items (
  id uuid primary key default gen_random_uuid(),
  quotation_id uuid not null references public.quotations(id) on delete cascade,
  item_id uuid references public.catalog_items(id) on delete set null,
  variant_id uuid references public.catalog_variants(id) on delete set null,
  description text not null check (char_length(btrim(description)) between 1 and 200),
  qty numeric(8,2) not null check (qty > 0),
  unit_price numeric(10,2) not null check (unit_price >= 0),
  sort_order int not null default 0
);
create index if not exists idx_quotation_items_quotation
  on public.quotation_items (quotation_id, sort_order);

-- ===== Business details and starting text of every new quotation =====
create table if not exists public.quotation_settings (
  id int primary key default 1 check (id = 1),
  address text not null default '' check (char_length(address) <= 500),
  phone text not null default '' check (char_length(phone) <= 50),
  notes text not null default '' check (char_length(notes) <= 2000),
  terms text not null default '' check (char_length(terms) <= 2000)
);
insert into public.quotation_settings (id, address, phone, notes, terms) values (
  1,
  E'1C, Suchana Apartment\n57 Dr. S.P. Mukherjee Road\nGorabazar, North 24 Parganas\nKolkata - 700028',
  '+91 89614 08162',
  E'Transportation charges will be added as per the quotation.\nThe actual bill may vary from the quotation.',
  E'The quotation is valid for 7 days after the date of issue.\nDelivery time: 1 month\nPayment terms: 50% advance, 25% mid project and 25% after delivery'
) on conflict (id) do nothing;

-- ===== Access: admin only =====
do $$
declare t text;
begin
  foreach t in array array['clients', 'quotations', 'quotation_items', 'quotation_settings'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "Admin all access" on public.%I', t);
    execute format('create policy "Admin all access" on public.%I for all to authenticated '
      || 'using (public.is_admin()) with check (public.is_admin())', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

-- ===== Save a quotation, its lines and its client together =====
-- p_id null makes a new quotation. Totals are always worked out here.
create or replace function public.save_quotation(p_id uuid, p_data jsonb, p_items jsonb)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_id uuid := p_id;
  v_no int := nullif(p_data->>'quote_no', '')::int;
  v_name text := btrim(coalesce(p_data->>'client_name', ''));
  v_phone text := btrim(coalesce(p_data->>'client_phone', ''));
  v_email text := nullif(btrim(coalesce(p_data->>'client_email', '')), '');
  v_address text := nullif(btrim(coalesce(p_data->>'client_address', '')), '');
  v_discount numeric := round(coalesce((p_data->>'discount')::numeric, 0), 2);
  v_rate numeric := round(coalesce((p_data->>'tax_rate')::numeric, 0), 2);
  v_client uuid;
  v_sub numeric;
  v_tax numeric;
begin
  if not public.is_admin() then raise exception 'Not authorized'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'A quotation needs at least one item';
  end if;
  if jsonb_array_length(p_items) > 100 then raise exception 'Too many items'; end if;

  insert into public.clients as c (name, phone, email, address)
    values (v_name, v_phone, v_email, v_address)
    on conflict (phone_key) do update
      set name = excluded.name, phone = excluded.phone,
          email = coalesce(excluded.email, c.email),
          address = coalesce(excluded.address, c.address)
    returning c.id into v_client;

  -- One at a time, so two new quotations never get the same number.
  perform pg_advisory_xact_lock(hashtext('quotations.quote_no'));
  if v_no is null and v_id is not null then
    select quote_no into v_no from public.quotations where id = v_id;
  end if;
  if v_no is null then
    -- Quotation 006 was the last one made by hand.
    select greatest(coalesce(max(quote_no), 0), 6) + 1 into v_no from public.quotations;
  end if;
  if exists (select 1 from public.quotations
             where quote_no = v_no and id is distinct from v_id) then
    raise exception 'Quotation number already used';
  end if;

  if v_id is null then
    insert into public.quotations (quote_no, quote_date, client_name, client_phone)
      values (v_no, (p_data->>'quote_date')::date, v_name, v_phone)
      returning id into v_id;
  elsif not exists (select 1 from public.quotations where id = v_id) then
    raise exception 'Quotation not found';
  end if;

  delete from public.quotation_items where quotation_id = v_id;
  -- An inventory item deleted in the meantime stays on as a plain line.
  insert into public.quotation_items
    (quotation_id, item_id, variant_id, description, qty, unit_price, sort_order)
  select v_id, i.id, v.id, btrim(e.value->>'description'),
         round((e.value->>'qty')::numeric, 2),
         round((e.value->>'unit_price')::numeric, 2),
         e.ordinality
  from jsonb_array_elements(p_items) with ordinality e
  left join public.catalog_items i on i.id = nullif(e.value->>'item_id', '')::uuid
  left join public.catalog_variants v
    on v.id = nullif(e.value->>'variant_id', '')::uuid and v.item_id = i.id;

  select sum(round(qty * unit_price, 2)) into v_sub
    from public.quotation_items where quotation_id = v_id;
  if v_discount > v_sub then raise exception 'Discount is more than the subtotal'; end if;
  v_tax := round((v_sub - v_discount) * v_rate / 100, 2);

  update public.quotations set
    quote_no = v_no,
    quote_date = (p_data->>'quote_date')::date,
    client_id = v_client,
    client_name = v_name, client_phone = v_phone,
    client_email = v_email, client_address = v_address,
    subject = nullif(btrim(coalesce(p_data->>'subject', '')), ''),
    notes = nullif(btrim(coalesce(p_data->>'notes', '')), ''),
    terms = nullif(btrim(coalesce(p_data->>'terms', '')), ''),
    discount = v_discount, tax_rate = v_rate,
    subtotal = v_sub, tax = v_tax, total = v_sub - v_discount + v_tax
  where id = v_id;
  return v_id;
end $$;

revoke execute on function public.save_quotation(uuid, jsonb, jsonb) from public, anon;
grant execute on function public.save_quotation(uuid, jsonb, jsonb) to authenticated;
