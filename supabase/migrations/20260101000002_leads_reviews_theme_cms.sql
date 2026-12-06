-- DB-07, DB-08, DB-09, DB-10, DB-11, DB-12

-- ===== DB-07: client_inquiries =====
create table public.client_inquiries (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text not null,
  email text,
  service_category text not null default 'General'
    check (service_category in ('Custom Aquascape Build','Paludarium/Terrarium Build','Maintenance/AMC','Plants & Supplies','General')),
  message text,
  preferred_slot text
    check (preferred_slot is null or preferred_slot in
      ('Morning 09:00-12:00','Afternoon 12:00-17:00','Evening 17:00-20:00')),
  source text not null default 'inquiry' check (source in ('inquiry','callback','order')),
  status text not null default 'new' check (status in ('new','contacted','quoted','completed')),
  is_read boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_client_inquiries_updated
  before update on public.client_inquiries
  for each row execute function public.set_updated_at();

-- ===== DB-08: lead_events (audit trail) =====
create table public.lead_events (
  id uuid primary key default gen_random_uuid(),
  inquiry_id uuid not null references public.client_inquiries(id) on delete cascade,
  from_status text,
  to_status text,
  note text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

-- ===== DB-09: reviews =====
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  client_name text not null,
  location_city text not null,
  service_tag text not null,
  rating int not null check (rating >= 1 and rating <= 5),
  comment text not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected'))
);

-- ===== DB-10: site_theme_config =====
create table public.site_theme_config (
  id int primary key default 1,
  theme_name text not null,
  primary_color text not null,
  primary_hover text not null,
  accent_color text not null,
  surface_color text not null,
  background_color text not null,
  text_primary text not null,
  updated_at timestamptz not null default now(),
  constraint single_row_check check (id = 1),
  constraint theme_hex_check check (
    primary_color ~ '^#[0-9A-Fa-f]{6}$' and primary_hover ~ '^#[0-9A-Fa-f]{6}$'
    and accent_color ~ '^#[0-9A-Fa-f]{6}$' and surface_color ~ '^#[0-9A-Fa-f]{6}$'
    and background_color ~ '^#[0-9A-Fa-f]{6}$' and text_primary ~ '^#[0-9A-Fa-f]{6}$')
);
create trigger trg_theme_updated
  before update on public.site_theme_config
  for each row execute function public.set_updated_at();

insert into public.site_theme_config
  (id, theme_name, primary_color, primary_hover, accent_color, surface_color, background_color, text_primary)
values
  (1, 'Forest', '#15803D', '#166534', '#CA8A04', '#FFFFFF', '#F0FDF4', '#14532D');

-- ===== DB-11: founder, milestones, press =====
create table public.founder_profile (
  id int primary key default 1 check (id = 1),
  name text not null default '',
  headline text,
  bio text,
  credentials text,
  photo_path text,
  updated_at timestamptz not null default now()
);
create trigger trg_founder_updated
  before update on public.founder_profile
  for each row execute function public.set_updated_at();
insert into public.founder_profile (id) values (1);

create table public.milestones (
  id uuid primary key default gen_random_uuid(),
  label text not null,
  value int not null check (value >= 0),
  suffix text default '+',
  sort_order int not null default 0
);

create table public.press_highlights (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  source text,
  url text,
  published_on date,
  sort_order int not null default 0
);

-- ===== DB-12: portfolio, transformations, AMC tiers =====
create table public.portfolio_projects (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  style text not null check (style in ('iwagumi','dutch','goldfish_biotope','marine_reef','paludarium','terrarium')),
  description text,
  image_path text,
  tank_size text,
  is_published boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

create table public.transformations (
  id uuid primary key default gen_random_uuid(),
  caption text,
  before_path text not null,
  after_path text not null,
  is_published boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

create table public.amc_tiers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  price_text text,
  features jsonb not null default '[]'::jsonb,
  is_published boolean not null default true,
  sort_order int not null default 0
);
