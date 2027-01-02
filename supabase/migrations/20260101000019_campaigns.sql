-- Campaigns: offers and booking drives with their own page (/offers/<slug>),
-- shown around the site and edited at /admin/campaigns. Safe to run more than
-- once.
--
-- starts_on and ends_on are whole days in India, both included. Visitors can
-- only read a campaign that is published and running, so a planned offer
-- cannot be found early.

create table if not exists public.campaigns (
  id uuid primary key default gen_random_uuid(),
  -- The page address. Kept when the name changes, so shared links still work.
  slug text not null unique check (
    char_length(slug) <= 60 and slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  design text not null default 'offer' check (design in ('offer', 'booking')),
  name text not null check (char_length(name) between 1 and 60),
  title text not null check (char_length(title) between 1 and 80),
  body text not null default '' check (char_length(body) <= 400),
  offer_line text not null default '' check (char_length(offer_line) <= 100),
  -- The few words on the hanging tag, e.g. "15% off".
  tag_label text not null default '' check (char_length(tag_label) <= 16),
  button text not null check (char_length(button) between 1 and 30),
  image_path text not null check (
    image_path ~ '^(brand/gallery/[a-z0-9-]+|campaigns/[0-9a-f]{16})\.(jpg|png|webp)$'),
  service_category text not null default 'General' check (service_category in
    ('Custom Aquascape Build', 'Paludarium/Terrarium Build', 'Maintenance/AMC',
     'Plants & Supplies', 'General')),
  starts_on date not null,
  ends_on date not null,
  is_published boolean not null default false,
  show_tag boolean not null default true,
  show_hero boolean not null default false,
  show_strip boolean not null default false,
  show_band boolean not null default false,
  show_popup boolean not null default false,
  -- [{"title": "...", "text": "..."}]
  points jsonb not null default '[]' check (
    jsonb_typeof(points) = 'array' and octet_length(points::text) <= 8000),
  -- Offer page: [{"name": "...", "note": "...", "price": 1000, "offer_price": 850}]
  options jsonb not null default '[]' check (
    jsonb_typeof(options) = 'array' and octet_length(options::text) <= 8000),
  -- Booking page: the days that can be picked (Sundays are left out).
  visits_from date,
  visits_to date,
  full_days date[] not null default '{}',
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint campaigns_dates check (ends_on >= starts_on),
  constraint campaigns_visits check (
    design <> 'booking'
    or (visits_from is not null and visits_to is not null
        and visits_to between visits_from and visits_from + 31))
);

drop trigger if exists trg_campaigns_updated on public.campaigns;
create trigger trg_campaigns_updated
  before update on public.campaigns
  for each row execute function public.set_updated_at();

alter table public.campaigns enable row level security;

drop policy if exists "Admin all access" on public.campaigns;
create policy "Admin all access" on public.campaigns
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Public read running campaigns" on public.campaigns;
create policy "Public read running campaigns" on public.campaigns
  for select to anon, authenticated using (
    is_published
    and (now() at time zone 'Asia/Kolkata')::date between starts_on and ends_on);

revoke all on public.campaigns from anon;
grant select on public.campaigns to anon;
grant select, insert, update, delete on public.campaigns to authenticated;

-- Leads that came from a campaign's page. They stay when it is deleted.
alter table public.client_inquiries
  add column if not exists campaign_id uuid
  references public.campaigns (id) on delete set null;
create index if not exists client_inquiries_campaign
  on public.client_inquiries (campaign_id) where campaign_id is not null;

alter table public.client_inquiries
  drop constraint if exists client_inquiries_source_check;
alter table public.client_inquiries
  add constraint client_inquiries_source_check
  check (source in ('inquiry', 'callback', 'order', 'visitor', 'campaign'));
