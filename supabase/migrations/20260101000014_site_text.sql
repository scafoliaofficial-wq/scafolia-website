-- The admin's own wording for the public site, edited at /admin/cms/text.
-- Safe to run more than once.
--
-- Only changed texts are stored. A key with no row shows the original wording
-- that ships with the website (app/lib/core/text/site_text_entries.dart); an
-- empty value hides a text that may be left out.

create table if not exists public.site_text (
  key text primary key
    check (char_length(key) <= 100 and key ~ '^[a-z0-9_]+(\.[a-z0-9_-]+)+$'),
  value text not null check (char_length(value) <= 2000),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_site_text_updated on public.site_text;
create trigger trg_site_text_updated
  before update on public.site_text
  for each row execute function public.set_updated_at();

alter table public.site_text enable row level security;

drop policy if exists "Admin all access" on public.site_text;
create policy "Admin all access" on public.site_text
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Public read site text" on public.site_text;
create policy "Public read site text" on public.site_text
  for select to anon, authenticated using (true);

revoke all on public.site_text from anon;
grant select on public.site_text to anon;
grant select, insert, update, delete on public.site_text to authenticated;
