-- DB-13, DB-14, DB-15, DB-16

-- ===== DB-13: orders =====
create table public.orders (
  id uuid primary key default gen_random_uuid(),
  inquiry_id uuid references public.client_inquiries(id) on delete set null,
  customer_name text not null,
  phone text not null,
  status text not null default 'draft' check (status in ('draft','fulfilled','cancelled')),
  total numeric(12,2) not null default 0 check (total >= 0),
  notes text,
  created_at timestamptz not null default now(),
  fulfilled_at timestamptz
);

create table public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  item_id uuid not null references public.catalog_items(id),
  variant_id uuid references public.catalog_variants(id),
  qty int not null check (qty > 0),
  unit_price numeric(10,2) not null check (unit_price >= 0)
);

-- ===== DB-14: stock_movements ledger =====
create table public.stock_movements (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.catalog_items(id),
  variant_id uuid references public.catalog_variants(id),
  delta int not null check (delta <> 0),
  reason text not null check (reason in ('sale','restock','adjust')),
  order_id uuid references public.orders(id) on delete set null,
  created_at timestamptz not null default now()
);

-- ===== DB-15: suppliers and restock settings =====
create table public.suppliers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  contact text,
  created_at timestamptz not null default now()
);

create table public.restock_settings (
  item_id uuid primary key references public.catalog_items(id) on delete cascade,
  supplier_id uuid references public.suppliers(id) on delete set null,
  lead_time_days int not null default 7 check (lead_time_days >= 0),
  safety_buffer int not null default 2 check (safety_buffer >= 0)
);

-- ===== DB-16: indexes =====
create index idx_items_published on public.catalog_items (is_published);
create index idx_items_category on public.catalog_items (category_id);
create index idx_variants_item on public.catalog_variants (item_id);
create index idx_images_item on public.item_images (item_id);
create index idx_inquiries_status on public.client_inquiries (status, created_at desc);
create index idx_lead_events_inquiry on public.lead_events (inquiry_id, created_at);
create index idx_reviews_status on public.reviews (status, created_at desc);
create index idx_movements_item on public.stock_movements (item_id, created_at desc);
create index idx_order_items_order on public.order_items (order_id);
