-- Deletes every row loaded by demo_content.sql (flagged is_sample = true).
-- Real rows the admin created are kept. Run in the SQL Editor before launch.
-- Categories are kept (edit or delete them in the admin); empty ones simply
-- show no products.
begin;
delete from public.catalog_items      where is_sample;  -- also removes their variants and images
delete from public.reviews            where is_sample;
delete from public.portfolio_projects where is_sample;
delete from public.transformations    where is_sample;
delete from public.milestones         where is_sample;
delete from public.amc_tiers          where is_sample;
commit;
