-- The tank video in the "What we create" section of the home page, editable
-- at /admin/cms/home-video. Safe to run more than once.
--
-- One row (id 1). An empty video_path means "use the video that ships with
-- the website"; an empty caption means "use its built-in caption".

create table if not exists public.home_video (
  id int primary key default 1 check (id = 1),
  video_path text check (video_path ~ '^home/[0-9a-f]{16}\.mp4$'),
  poster_path text check (poster_path ~ '^home/[0-9a-f]{16}\.(jpg|png|webp)$'),
  caption text check (char_length(caption) <= 160),
  updated_at timestamptz not null default now(),
  -- An uploaded video always comes with its own cover picture.
  constraint home_video_has_cover
    check ((video_path is null) = (poster_path is null))
);

drop trigger if exists trg_home_video_updated on public.home_video;
create trigger trg_home_video_updated
  before update on public.home_video
  for each row execute function public.set_updated_at();

insert into public.home_video (id) values (1) on conflict (id) do nothing;

alter table public.home_video enable row level security;

drop policy if exists "Admin all access" on public.home_video;
create policy "Admin all access" on public.home_video
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Public read home video" on public.home_video;
create policy "Public read home video" on public.home_video
  for select to anon, authenticated using (true);

revoke all on public.home_video from anon;
grant select on public.home_video to anon;
grant select, insert, update, delete on public.home_video to authenticated;

-- Storage itself refuses files that are too big (25 MB) or of another type,
-- whatever the browser claims to have checked.
update storage.buckets
set file_size_limit = 26214400,
    allowed_mime_types =
      array['image/jpeg', 'image/png', 'image/webp', 'video/mp4']
where id = 'public-media';
