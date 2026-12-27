-- Deletes EVERY product, real or sample. Categories are kept.
-- Run in the Supabase Dashboard -> SQL Editor. This cannot be undone.
--
-- Also deleted: variants, product photo records, restock settings (these three
-- cascade from the product), stock history and the product lines on orders.
-- Kept: categories, orders (their totals stay, their product lines do not),
-- leads, reviews, CMS content, suppliers and the uploaded files in Storage.
begin;

delete from public.stock_movements;
delete from public.order_items;
delete from public.catalog_items;

commit;

select (select count(*) from public.categories)    as categories_left,
       (select count(*) from public.catalog_items) as products_left;
