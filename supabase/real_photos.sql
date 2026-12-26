-- Swaps the sample portfolio, before/after pairs and some product photos for
-- real ScaFolia pictures (scripts/make_gallery.py puts them on the website).
--
-- Run it AFTER the website with these pictures is live, or they will show as
-- missing. Paste into Supabase -> SQL Editor -> Run. Safe to run twice.
-- Only rows marked is_sample are removed; anything added in the admin stays.
-- Titles and descriptions say only what the pictures show; edit them in
-- the admin under CMS -> Portfolio.
begin;

delete from public.portfolio_projects where is_sample;
insert into public.portfolio_projects (title, style, description, image_path, sort_order)
select v.title, v.style, v.description, 'brand/gallery/' || v.file || '.webp', v.ord
from (values
  ('Layers of Colour',   'dutch',       'Red, lime and deep green stem plants stepped from front to back.',         'dutch-colour-bed',  1),
  ('Driftwood Arch',     'nature',      'A driftwood arch wrapped in red stems, over a soft green foreground.',     'driftwood-arch',    2),
  ('Vertical Garden',    'paludarium',  'Ferns, moss and twisting roots climbing the back of a tall glass garden.', 'vertical-vivarium', 3),
  ('Driftwood Valley',   'nature',      'Twisted wood on both sides of an open sand path.',                         'driftwood-valley',  4),
  ('Mossy Stumps',       'nature',      'Moss-topped wood, warm orange stems and dark stone.',                      'mossy-stumps',      5),
  ('Open Water',         'nature',      'Tall stones and light planting, with plenty of room to swim.',             'open-water',        6),
  ('Stone and Stems',    'nature',      'A rugged stone ridge in front of a wall of pink stems.',                   'stone-and-stems',   7),
  ('Rows of Colour',     'dutch',       'Groups of contrasting plants along a long tank.',                          'dutch-street',      8),
  ('Rock Ledge',         'nature',      'Layered rock with Anubias, above a sand foreground.',                      'rock-ledge',        9),
  ('Old Wood',           'nature',      'A gnarled branch reaching over grasses and young plants.',                 'gnarled-wood',     10),
  ('Framed Greenery',    'terrarium',   'Dense small-leaved greenery over wood and stone.',                         'framed-greenery',  11),
  ('First Reef',         'marine_reef', 'A new marine tank with its rock in place and the first clownfish.',        'reef-start',       12)
) as v(title, style, description, file, ord)
where not exists (
  select 1 from public.portfolio_projects p
  where p.image_path = 'brand/gallery/' || v.file || '.webp'
);

delete from public.transformations where is_sample;
insert into public.transformations (caption, before_path, after_path, sort_order)
select 'The same tank and stones: first set up, then grown in.',
       'brand/gallery/ba-before.webp', 'brand/gallery/ba-after.webp', 1
where not exists (
  select 1 from public.transformations where before_path = 'brand/gallery/ba-before.webp'
);

-- Product photos, only where the picture clearly shows that product and the
-- demo drawing is still in place.
update public.item_images m
set path = 'brand/gallery/ba-product-' || v.file || '.webp'
from (values
  ('red-cherry-shrimp',   'shrimp'),
  ('rotala-rotundifolia', 'rotala'),
  ('seiryu-stone',        'stone'),
  ('spider-wood',         'wood')
) as v(slug, file)
join public.catalog_items i on i.slug = v.slug
where m.item_id = i.id and m.is_primary and m.path like 'demo/%';

commit;
