-- DB-01, DB-02, DB-03, DB-04, DB-05, DB-06

-- ===== DB-01: admin identity =====
create table public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.admin_users where user_id = auth.uid());
$$;

-- ===== DB-06: updated_at trigger (defined early, reused below) =====
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ===== DB-02: categories =====
create table public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  kind text not null check (kind in ('livestock', 'dry_goods')),
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

-- ===== DB-03: catalog_items =====
create table public.catalog_items (
  id uuid primary key default gen_random_uuid(),
  category_id uuid references public.categories(id) on delete set null,
  name text not null,
  slug text not null unique,
  description text,
  kind text not null check (kind in ('livestock', 'dry_goods')),
  base_price numeric(10,2) check (base_price is null or base_price >= 0),
  price_on_request boolean not null default false,
  sku text,
  barcode text,
  pack_spec text,
  stock_quantity int not null default 0 check (stock_quantity >= 0),
  low_stock_threshold int not null default 3 check (low_stock_threshold >= 0),
  is_published boolean not null default false,
  badges text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_catalog_items_updated
  before update on public.catalog_items
  for each row execute function public.set_updated_at();

-- ===== DB-04: catalog_variants =====
create table public.catalog_variants (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.catalog_items(id) on delete cascade,
  label text not null,
  size_class text,
  price numeric(10,2) check (price is null or price >= 0),
  price_on_request boolean not null default false,
  stock_quantity int not null default 0 check (stock_quantity >= 0),
  sort_order int not null default 0,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_catalog_variants_updated
  before update on public.catalog_variants
  for each row execute function public.set_updated_at();

-- ===== DB-05: item_images =====
create table public.item_images (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.catalog_items(id) on delete cascade,
  path text not null,
  alt text,
  sort_order int not null default 0,
  is_primary boolean not null default false,
  created_at timestamptz not null default now()
);
