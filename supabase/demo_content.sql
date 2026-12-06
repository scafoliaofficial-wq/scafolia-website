-- =====================================================================
-- ScaFolia DEMO CONTENT
-- =====================================================================
-- Fills the site with realistic sample content so it looks complete while the
-- client prepares real photos, products and text. Everything here can be
-- edited or deleted from the admin panel.
--
-- Run it once: Supabase Dashboard -> SQL Editor -> paste this file -> Run.
--
-- WARNING: this REPLACES the catalogue and CMS content. It empties categories,
-- products (and their variants, images, stock history, restock settings and
-- order lines), reviews, portfolio, transformations, AMC plans, milestones and
-- press, then inserts the demo rows. Leads and orders are left alone.
-- Do not run it again once the client has entered real content.
--
-- Needs migration 20260101000011_sample_flag.sql (adds the is_sample flags).
-- Every row inserted here is flagged is_sample = true, and the public site shows
-- a "Sample" label on it. supabase/remove_demo_content.sql deletes them all.
--
-- BEFORE LAUNCH replace or delete, in the admin:
--   * the demo reviews (they are samples, not real customers)
--   * the milestone numbers (years, scapes built, ...) with true figures
--   * prices, stock and product text
--   * every image whose path starts with demo/ (they show a "Demo image" mark)
-- =====================================================================

begin;

truncate public.categories, public.catalog_items, public.reviews,
         public.portfolio_projects, public.transformations, public.amc_tiers,
         public.milestones, public.press_highlights
  restart identity cascade;

-- ---------------------------------------------------------------- categories
insert into public.categories (name, slug, kind, sort_order) values
  ('Aquatic Plants',            'aquatic-plants',   'livestock', 1),
  ('Fish & Shrimp',             'fish-shrimp',      'livestock', 2),
  ('Hardscape',                 'hardscape',        'dry_goods', 3),
  ('Substrates',                'substrates',       'dry_goods', 4),
  ('Lighting & CO2',            'lighting-co2',     'dry_goods', 5),
  ('Filtration',                'filtration',       'dry_goods', 6),
  ('Fertilisers & Care',        'fertilisers-care', 'dry_goods', 7),
  ('Terrarium & Paludarium',    'terrarium',        'dry_goods', 8);

-- ---------------------------------------------------------------- products
insert into public.catalog_items
  (category_id, name, slug, description, kind, base_price, price_on_request,
   sku, pack_spec, stock_quantity, low_stock_threshold, is_published, badges)
select c.id, v.name, v.slug, v.description, c.kind, v.price, v.por,
       v.sku, v.pack, v.stock, 3, true, v.badges
from (values
  -- Aquatic plants
  ('aquatic-plants', 'Monte Carlo (Tissue Culture Cup)', 'monte-carlo-tc',
   'A bright green carpeting plant that spreads into a dense lawn. Grown in a sterile lab cup: no snails, no algae, no pests. Medium light with CO2 for the best carpet.',
   349::numeric, false, 'PL-MC-TC', '1 cup (approx. 5 x 5 cm)', 24, array['Tissue Culture', 'Pest-Free']),
  ('aquatic-plants', 'Dwarf Hairgrass (Tissue Culture Cup)', 'dwarf-hairgrass-tc',
   'Fine grass-like foreground plant for Iwagumi and nature layouts. Separate into small tufts and plant 2 cm apart.',
   299, false, 'PL-DHG-TC', '1 cup', 18, array['Tissue Culture', 'Pest-Free']),
  ('aquatic-plants', 'Anubias Nana Petite', 'anubias-nana-petite',
   'Slow-growing, very hardy and perfect on rocks and wood. Do not bury the rhizome. Low light friendly.',
   450, false, 'PL-ANP', 'Potted', 9, array['Beginner Friendly']),
  ('aquatic-plants', 'Rotala Rotundifolia', 'rotala-rotundifolia',
   'Classic stem plant that turns pink-red under strong light. Ideal for the background of Dutch and nature layouts.',
   null, false, 'PL-ROT', 'Bunch', 30, array['Fast Growing']),
  ('aquatic-plants', 'Java Moss', 'java-moss',
   'Easy moss for wood, rocks and shrimp tanks. Tie or glue it on and trim to shape.',
   null, false, 'PL-JM', 'Portion', 40, array['Beginner Friendly']),
  ('aquatic-plants', 'Java Fern Windelov', 'java-fern-windelov',
   'Lace-leaf Java fern that softens hardscape. Attach to wood or stone; tolerates low light and no CO2.',
   399, false, 'PL-JFW', 'On lava rock', 2, array['Beginner Friendly']),

  -- Fish & shrimp
  ('fish-shrimp', 'Neon Tetra', 'neon-tetra',
   'The classic schooling fish for planted tanks. Keep in groups of 8 or more.',
   null, false, 'FS-NT', 'Pack', 60, array['Quarantined', 'Captive-Bred']),
  ('fish-shrimp', 'Ember Tetra', 'ember-tetra',
   'Small, glowing orange tetra that suits nano aquascapes. Peaceful and shrimp-safe.',
   null, false, 'FS-ET', 'Pack', 0, array['Quarantined']),
  ('fish-shrimp', 'Red Cherry Shrimp', 'red-cherry-shrimp',
   'Hardy algae-eating shrimp in deep red. Breeds readily in a mature planted tank.',
   null, false, 'FS-RCS', 'Pack', 35, array['Quarantined', 'Captive-Bred']),

  -- Hardscape
  ('hardscape', 'Seiryu Stone', 'seiryu-stone',
   'Blue-grey stone with sharp ridges, the classic choice for Iwagumi layouts. Each piece is unique.',
   null, false, 'HS-SEI', 'By weight', 120, array['Hand-Picked']),
  ('hardscape', 'Dragon Stone (Ohko)', 'dragon-stone',
   'Light, textured clay stone full of holes, great for building height and caves. Inert.',
   null, false, 'HS-DRG', 'By weight', 80, array['Hand-Picked']),
  ('hardscape', 'Spider Wood', 'spider-wood',
   'Branchy root wood for natural, tree-like scapes. Pre-soaked and cleaned.',
   null, false, 'HS-SPW', 'Per piece', 14, array['Hand-Picked']),

  -- Substrates
  ('substrates', 'Aqua Soil (Nutrient Substrate)', 'aqua-soil',
   'Granular nutrient soil that feeds plants and keeps water soft. The base of most planted aquascapes.',
   null, false, 'SB-AS', 'Bag', 25, '{}'::text[]),
  ('substrates', 'Cosmetic River Sand', 'river-sand',
   'Fine natural sand for foreground paths and beaches. Rinse before use.',
   350, false, 'SB-RS', '2 kg bag', 3, '{}'::text[]),

  -- Lighting & CO2
  ('lighting-co2', 'Planted Tank LED Light', 'planted-led-light',
   'Full-spectrum LED designed for plant growth, with adjustable brightness and a built-in timer.',
   null, false, 'LC-LED', 'Light unit', 7, array['1-Year Warranty']),
  ('lighting-co2', 'CO2 Starter Kit', 'co2-starter-kit',
   'Pressurised CO2 kit with regulator, solenoid, bubble counter and diffuser. Cylinder sold separately.',
   7500, false, 'LC-CO2', 'Kit', 4, array['1-Year Warranty']),

  -- Filtration
  ('filtration', 'Canister Filter 1000 L/h', 'canister-filter-1000',
   'Quiet external canister filter for tanks up to 250 L, with media baskets and glass-friendly hoses.',
   6200, false, 'FL-CAN-1000', 'Filter unit', 5, array['1-Year Warranty']),

  -- Fertilisers & care
  ('fertilisers-care', 'All-in-One Liquid Fertiliser', 'all-in-one-fertiliser',
   'Complete macro and micro nutrients for planted tanks. Dose weekly after water changes.',
   650, false, 'FC-AIO-500', '500 ml', 22, '{}'::text[]),

  -- Terrarium & paludarium
  ('terrarium', 'Closed Terrarium Kit', 'closed-terrarium-kit',
   'Everything for a self-sustaining jar garden: glass jar, drainage layer, soil, moss, stones and tools. Plants included.',
   2499, false, 'TP-KIT', 'Kit', 6, array['Gift Ready']),
  ('terrarium', 'Cork Bark Piece', 'cork-bark',
   'Natural cork bark for paludarium backgrounds and terrarium climbing.',
   550, false, 'TP-CORK', 'Per piece', 10, '{}'::text[]),
  ('terrarium', 'Ready Nano Aquascape (30 cm)', 'ready-nano-aquascape',
   'A fully planted 30 cm nano aquascape, set up and grown in by us. Delivered and installed locally. Larger sizes on request.',
   null, false, 'TP-NANO', 'Complete set-up', 2, array['Hand-Built'])
) as v(cat, name, slug, description, price, por, sku, pack, stock, badges)
join public.categories c on c.slug = v.cat;

-- ---------------------------------------------------------------- variants
insert into public.catalog_variants
  (item_id, label, size_class, price, price_on_request, stock_quantity, sort_order)
select i.id, v.label, v.size_class, v.price, v.por, v.stock, v.ord
from (values
  ('rotala-rotundifolia',  'Bunch of 8 stems',  'small',  180::numeric, false, 20, 1),
  ('rotala-rotundifolia',  'Bunch of 20 stems', 'large',  390,  false, 10, 2),
  ('java-moss',            'Small portion',     'small',  150,  false, 25, 1),
  ('java-moss',            'Large portion',     'large',  280,  false, 15, 2),
  ('neon-tetra',           'Pack of 6',         'pack_6', 420,  false, 40, 1),
  ('neon-tetra',           'Pack of 12',        'pack_12',780,  false, 20, 2),
  ('ember-tetra',          'Pack of 6',         'pack_6', 540,  false, 0,  1),
  ('red-cherry-shrimp',    'Pack of 5',         'pack_5', 350,  false, 25, 1),
  ('red-cherry-shrimp',    'Pack of 10',        'pack_10',650,  false, 10, 2),
  ('seiryu-stone',         '1 kg',              '1kg',    220,  false, 80, 1),
  ('seiryu-stone',         '5 kg (mixed sizes)','5kg',    1000, false, 40, 2),
  ('dragon-stone',         '1 kg',              '1kg',    260,  false, 50, 1),
  ('dragon-stone',         '5 kg (mixed sizes)','5kg',    1200, false, 30, 2),
  ('spider-wood',          'Small (20-30 cm)',  'small',  450,  false, 6,  1),
  ('spider-wood',          'Medium (30-45 cm)', 'medium', 850,  false, 5,  2),
  ('spider-wood',          'Large (45 cm+)',    'large',  null, true,  3,  3),
  ('aqua-soil',            '3 litre bag',       '3l',     1250, false, 15, 1),
  ('aqua-soil',            '9 litre bag',       '9l',     2900, false, 10, 2),
  ('planted-led-light',    '60 cm',             '60cm',   4500, false, 4,  1),
  ('planted-led-light',    '90 cm',             '90cm',   6800, false, 3,  2),
  ('ready-nano-aquascape', '30 cm',             '30cm',   8999, false, 2,  1),
  ('ready-nano-aquascape', '45 cm and larger',  '45cm',   null, true,  0,  2)
) as v(slug, label, size_class, price, por, stock, ord)
join public.catalog_items i on i.slug = v.slug;

-- ---------------------------------------------------------------- product images
insert into public.item_images (item_id, path, alt, sort_order, is_primary)
select i.id, 'demo/' || v.file, i.name, 0, true
from (values
  ('monte-carlo-tc', 'p-monte-carlo.jpg'),
  ('dwarf-hairgrass-tc', 'p-hairgrass.jpg'),
  ('anubias-nana-petite', 'p-anubias.jpg'),
  ('rotala-rotundifolia', 'p-rotala.jpg'),
  ('java-moss', 'p-java-moss.jpg'),
  ('java-fern-windelov', 'p-fern.jpg'),
  ('neon-tetra', 'p-neon-tetra.jpg'),
  ('ember-tetra', 'p-ember-tetra.jpg'),
  ('red-cherry-shrimp', 'p-cherry-shrimp.jpg'),
  ('seiryu-stone', 'p-seiryu-stone.jpg'),
  ('dragon-stone', 'p-dragon-stone.jpg'),
  ('spider-wood', 'p-spider-wood.jpg'),
  ('aqua-soil', 'p-aqua-soil.jpg'),
  ('river-sand', 'p-sand.jpg'),
  ('planted-led-light', 'p-light.jpg'),
  ('co2-starter-kit', 'p-co2.jpg'),
  ('canister-filter-1000', 'p-filter.jpg'),
  ('all-in-one-fertiliser', 'p-fertiliser.jpg'),
  ('closed-terrarium-kit', 'p-terrarium-kit.jpg'),
  ('cork-bark', 'p-cork-bark.jpg'),
  ('ready-nano-aquascape', 'scape-nano.jpg')
) as v(slug, file)
join public.catalog_items i on i.slug = v.slug;

-- A second photo on a few products so the detail-page carousel has something to swipe.
insert into public.item_images (item_id, path, alt, sort_order, is_primary)
select i.id, 'demo/' || v.file, i.name || ' in a layout', 1, false
from (values
  ('monte-carlo-tc', 'scape-iwagumi.jpg'),
  ('seiryu-stone', 'scape-iwagumi.jpg'),
  ('spider-wood', 'scape-nature.jpg'),
  ('rotala-rotundifolia', 'scape-dutch.jpg')
) as v(slug, file)
join public.catalog_items i on i.slug = v.slug;

-- ---------------------------------------------------------------- reviews (SAMPLES)
insert into public.reviews (client_name, location_city, service_tag, rating, comment, status) values
  ('Riya S.',    'Kolkata',  'Custom Aquascape Build', 5,
   'They designed a 3 ft nature aquascape for our living room. The layout looks like a forest under water and the plants arrived healthy.', 'approved'),
  ('Arnab D.',   'Howrah',   'Maintenance/AMC', 5,
   'Monthly maintenance is always on time. The tank has never looked this clean and the plants keep growing.', 'approved'),
  ('Meghna P.',  'Kolkata',  'Paludarium/Terrarium Build', 5,
   'Our paludarium with the little waterfall is the first thing guests notice. Great advice on plants and care.', 'approved'),
  ('Sourav B.',  'Salt Lake','Plants & Supplies', 4,
   'Tissue culture plants were clean and pest-free. Delivery was quick and well packed.', 'approved'),
  ('Ankita R.',  'Durgapur', 'Plants & Supplies', 5,
   'Bought the closed terrarium kit as a gift. Everything was included and the instructions were easy.', 'approved'),
  ('Kunal M.',   'Kolkata',  'Custom Aquascape Build', 5,
   'Patient team, explained every step from hardscape to planting. Our office Iwagumi is a real talking point.', 'approved');

-- ---------------------------------------------------------------- portfolio
insert into public.portfolio_projects (title, style, description, image_path, tank_size, sort_order) values
  -- The first three use real ScaFolia photos (brand/); their titles, sizes and
  -- descriptions are sample text for the client to replace.
  ('Colour Garden',        'dutch',      'Terraced stem plants in red, lime and deep green, with a carpet running to the front glass.', 'brand/photo-planted-tank.jpg', '120 x 50 x 50 cm', 1),
  ('Driftwood Fern Forest','nature',     'Twisted wood draped with Java fern and moss, a shoal of cardinal tetras weaving through.',   'brand/tank-video-poster.jpg',  '90 x 45 x 45 cm', 2),
  ('Crimson Stem Bed',     'dutch',      'A dense bed of red stem plants over moss, trimmed to keep the colour bright.',               'brand/photo-red-plants.jpg',   '60 x 30 x 36 cm', 3),
  ('Mountain Ridge',       'iwagumi',    'Seiryu stone ridgeline with a Monte Carlo lawn. Minimal, calm and open.',                    'demo/scape-iwagumi.jpg',      '60 x 30 x 36 cm', 4),
  ('Cliffside Stream',     'paludarium', 'Rock cliffs above, a shallow stream below, with mosses and ferns in the mist.',              'demo/scape-paludarium.jpg',   '75 x 45 x 60 cm', 5),
  ('Jar of Moss',          'terrarium',  'A closed jar garden with cushion moss, stone and a small fern. Almost no care.',             'demo/scape-terrarium.jpg',    '25 cm jar', 6);

-- ---------------------------------------------------------------- transformations
insert into public.transformations (caption, before_path, after_path, sort_order) values
  ('Algae-covered community tank rebuilt as a nature aquascape.', 'demo/before-1.jpg', 'demo/after-1.jpg', 1),
  ('Neglected office tank turned into a clean Iwagumi layout.',   'demo/before-2.jpg', 'demo/after-2.jpg', 2);

-- ---------------------------------------------------------------- AMC plans
insert into public.amc_tiers (name, price_text, features, sort_order) values
  ('Nano Care', 'From ₹1,200 / visit',
   '["For tanks up to 60 cm","Water testing and partial water change","Glass and lily-pipe cleaning","Plant trimming"]'::jsonb, 1),
  ('Studio Care', 'From ₹2,500 / visit',
   '["Everything in Nano Care","Filter and media service","Substrate vacuuming","CO2 and fertiliser check","Re-planting where needed"]'::jsonb, 2),
  ('Signature Care', 'Custom quote',
   '["Large and showpiece tanks, paludariums","Weekly or fortnightly visits","Full re-scape once a year","Priority WhatsApp support"]'::jsonb, 3);

-- ---------------------------------------------------------------- about / founder
update public.founder_profile set
  name = 'ScaFolia Studio',
  headline = 'Aquascapes, paludariums and terrariums, designed and cared for by hand',
  credentials = 'Aquascaping and aquarium project specialists',
  bio = 'ScaFolia brings nature indoors. We design and build planted aquariums, paludariums and terrariums for homes, offices and cafés, and we keep them healthy with regular care plans.' || E'\n\n' ||
        'Every layout starts with a conversation about your space and how much time you want to spend on upkeep. We then choose the hardscape, plants and livestock to match, and grow the tank in before handing it over.' || E'\n\n' ||
        'We also supply the plants, hardscape and equipment we use ourselves, so you can build your own scape with confidence.',
  photo_path = null
where id = 1;

insert into public.milestones (label, value, suffix, sort_order) values
  ('Years of experience', 5,   '+', 1),
  ('Aquascapes built',    120, '+', 2),
  ('Plant species',       80,  '+', 3),
  ('Happy clients',       300, '+', 4);

-- ---------------------------------------------------------------- mark as sample
-- Everything above is demo content. The site labels these rows "Sample".
update public.catalog_items      set is_sample = true;
update public.reviews            set is_sample = true;
update public.portfolio_projects set is_sample = true;
update public.transformations    set is_sample = true;
update public.milestones         set is_sample = true;
update public.amc_tiers          set is_sample = true;

commit;
