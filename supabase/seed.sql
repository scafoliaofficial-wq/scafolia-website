-- SEC-16: development seed data (runs after migrations on `supabase db reset`)

insert into public.categories (name, slug, kind, sort_order) values
  ('Aquatic Plants', 'aquatic-plants', 'livestock', 1),
  ('Aquascaping Supplies', 'aquascaping-supplies', 'dry_goods', 2),
  ('Terrarium Supplies', 'terrarium-supplies', 'dry_goods', 3);

-- Placeholder items only: replace with the client's real products (none supplied yet).
insert into public.catalog_items
  (category_id, name, slug, description, kind, base_price, price_on_request, sku, stock_quantity, is_published, badges)
values
  ((select id from public.categories where slug = 'aquatic-plants'), 'Sample Plant Portion', 'sample-plant-portion',
   'Placeholder item. Replace with a real product.', 'livestock', 250, false, null, 10, true, '{}'),
  ((select id from public.categories where slug = 'aquascaping-supplies'), 'Sample Substrate 3L', 'sample-substrate-3l',
   'Placeholder item. Replace with a real product.', 'dry_goods', 900, false, 'SUB-3L', 5, true, '{}'),
  ((select id from public.categories where slug = 'terrarium-supplies'), 'Draft Item (unpublished)', 'draft-item',
   'Should never be visible to the public.', 'dry_goods', 100, false, 'DRAFT-1', 5, false, '{}');

insert into public.catalog_variants (item_id, label, size_class, price, price_on_request, stock_quantity, sort_order)
select i.id, v.label, v.size_class, v.price, v.por, v.stock, v.ord
from public.catalog_items i
join (values
  ('sample-plant-portion', 'Small portion', 'small', 250, false, 6, 1),
  ('sample-plant-portion', 'Large portion', 'large', null, true, 0, 2)
) as v(slug, label, size_class, price, por, stock, ord) on v.slug = i.slug;

insert into public.reviews (client_name, location_city, service_tag, rating, comment, status) values
  ('Anita R.', 'Pune', 'Custom 120G Tank', 5, 'Beautiful build and very clean installation.', 'approved'),
  ('Karan M.', 'Mumbai', 'Terrarium Build', 4, 'Healthy plants, arrived well packed.', 'approved'),
  ('Test Pending', 'Delhi', 'AMC', 5, 'Awaiting moderation.', 'pending');

insert into public.amc_tiers (name, price_text, features, sort_order) values
  ('Basic', 'From 1,500 / visit',
   '["Water parameter testing","Glass cleaning","Partial water change"]'::jsonb, 1),
  ('Standard', 'From 2,500 / visit',
   '["Everything in Basic","Substrate vacuuming","Canister filter service"]'::jsonb, 2);

insert into public.milestones (label, value, suffix, sort_order) values
  ('Years active', 10, '+', 1),
  ('Tanks commissioned', 250, '+', 2);

update public.founder_profile
set name = 'Founder Name', headline = 'Certified aquarium curator',
    bio = 'Replace with the real founder biography.'
where id = 1;
