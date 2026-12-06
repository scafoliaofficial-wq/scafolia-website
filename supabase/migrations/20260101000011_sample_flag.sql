-- Marks rows that are demo/sample content (loaded by supabase/demo_content.sql).
-- The public site labels them "Sample" so invented reviews, figures, prices and
-- projects are never presented as real. Rows the admin creates default to false.
-- Remove all sample rows before launch with supabase/remove_demo_content.sql.

alter table public.catalog_items      add column if not exists is_sample boolean not null default false;
alter table public.reviews            add column if not exists is_sample boolean not null default false;
alter table public.portfolio_projects add column if not exists is_sample boolean not null default false;
alter table public.transformations    add column if not exists is_sample boolean not null default false;
alter table public.milestones         add column if not exists is_sample boolean not null default false;
alter table public.amc_tiers          add column if not exists is_sample boolean not null default false;

-- Expose the flag on the public catalogue view (new column appended at the end,
-- which "create or replace view" allows).
create or replace view public.catalog_public as
select
  i.id, i.category_id, i.name, i.slug, i.description, i.kind,
  i.base_price, i.price_on_request, i.sku, i.pack_spec, i.badges,
  case
    when i.stock_quantity <= 0 then 'out_of_stock'
    when i.stock_quantity <= i.low_stock_threshold then 'low_stock'
    else 'in_stock'
  end as stock_status,
  i.created_at,
  i.is_sample
from public.catalog_items i
where i.is_published = true;

-- Visitors may submit reviews but must not be able to mark their own as sample
-- (or anything else): the public insert policy already forces status; force this too.
drop policy if exists "Public insert reviews" on public.reviews;
create policy "Public insert reviews" on public.reviews
  for insert to anon with check (status = 'pending' and is_sample = false);
