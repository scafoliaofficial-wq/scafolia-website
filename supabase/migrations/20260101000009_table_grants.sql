-- Table-level privileges for the API roles.
--
-- Older Supabase projects granted these automatically; newer ones do not, which
-- gives "42501 permission denied for table ..." before RLS is even consulted.
-- Grants only open the door to the table: RLS policies (migration 4) still decide
-- which rows each role can read or write.

-- Admin (signed-in) role: full table access, restricted to admins by the
-- "Admin all access" policies via is_admin().
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;

-- Public (anon) role: only what the storefront needs. Raw stock tables
-- (catalog_items, catalog_variants) are deliberately NOT granted: the public app
-- reads the catalog_public / variants_public views instead.
grant select on
  public.categories,
  public.item_images,
  public.reviews,
  public.site_theme_config,
  public.founder_profile,
  public.milestones,
  public.press_highlights,
  public.portfolio_projects,
  public.transformations,
  public.amc_tiers
to anon;

grant insert on public.client_inquiries, public.reviews to anon;
grant usage, select on all sequences in schema public to anon;

-- Views were granted in migrations 4 and 5; restate so the file stands alone.
grant select on public.catalog_public, public.variants_public to anon, authenticated;

-- Tables created by future migrations get the admin-role grant too (RLS still applies).
alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public
  grant usage, select on sequences to authenticated;
