-- The photo or video behind the headline at the top of the home page,
-- editable at /admin/cms/hero. Safe to run more than once.
--
-- One row (id 1). "wide" is for computers and tablets, "tall" for phones.
-- An empty image means "not set": phones then use the wide one, and computers
-- the photo that ships with the website. A video always has an image, shown
-- while it loads.

create table if not exists public.home_hero (
  id int primary key default 1 check (id = 1),
  wide_image text check (wide_image ~ '^hero/[0-9a-f]{16}\.(jpg|png|webp)$'),
  wide_video text check (wide_video ~ '^hero/[0-9a-f]{16}\.mp4$'),
  tall_image text check (tall_image ~ '^hero/[0-9a-f]{16}\.(jpg|png|webp)$'),
  tall_video text check (tall_video ~ '^hero/[0-9a-f]{16}\.mp4$'),
  updated_at timestamptz not null default now(),
  constraint home_hero_video_has_image check (
    (wide_video is null or wide_image is not null)
    and (tall_video is null or tall_image is not null))
);

drop trigger if exists trg_home_hero_updated on public.home_hero;
create trigger trg_home_hero_updated
  before update on public.home_hero
  for each row execute function public.set_updated_at();

insert into public.home_hero (id) values (1) on conflict (id) do nothing;

alter table public.home_hero enable row level security;

drop policy if exists "Admin all access" on public.home_hero;
create policy "Admin all access" on public.home_hero
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Public read home hero" on public.home_hero;
create policy "Public read home hero" on public.home_hero
  for select to anon, authenticated using (true);

revoke all on public.home_hero from anon;
grant select on public.home_hero to anon;
grant select, insert, update, delete on public.home_hero to authenticated;
