-- The public gallery, editable at /admin/cms/gallery. Safe to run more than
-- once.
--
-- It starts with the pictures and videos that ship with the website
-- (app/web/brand/gallery/), so the admin can change, reorder and delete those
-- too. They are added only when the table is first created: running this again
-- never brings back deleted ones.

do $$
begin
  if to_regclass('public.gallery_items') is not null then
    return;
  end if;

  create table public.gallery_items (
    id uuid primary key default gen_random_uuid(),
    category text not null
      check (category in ('tanks', 'plants', 'fish', 'terrariums')),
    caption text not null default '' check (char_length(caption) <= 160),
    -- For a video, its cover picture.
    image_path text not null check (
      image_path ~ '^(brand/gallery/[a-z0-9-]+|gallery/[0-9a-f]{16})\.(jpg|png|webp)$'),
    thumb_path text check (
      thumb_path ~ '^(brand/gallery/[a-z0-9-]+|gallery/[0-9a-f]{16})\.(jpg|png|webp)$'),
    video_path text check (
      video_path ~ '^(brand/gallery/[a-z0-9-]+|gallery/[0-9a-f]{16})\.mp4$'),
    -- Width divided by height.
    ratio double precision not null default 1 check (ratio between 0.1 and 10),
    sort_order int not null default 0,
    created_at timestamptz not null default now()
  );

  insert into public.gallery_items
    (category, caption, image_path, thumb_path, video_path, ratio, sort_order)
  select
    s.category,
    -- Captions could be changed under "Website text" before.
    left(coalesce(t.value, s.caption), 160),
    'brand/gallery/' || s.name || '.webp',
    'brand/gallery/' || s.name || '-s.webp',
    case when s.is_video then 'brand/gallery/' || s.name || '.mp4' end,
    s.ratio,
    s.place
  from (values
      (0, 'dutch-colour-bed', 'tanks', 'Layered colour, front to back', 1.336, false),
      (1, 'driftwood-arch', 'tanks', 'Driftwood arch with red stems', 1.779, false),
      (2, 'vertical-vivarium', 'terrariums', 'Vertical garden with ferns, moss and roots', 0.750, false),
      (3, 'blue-rams', 'fish', 'A pair of electric blue rams', 1.000, false),
      (4, 'driftwood-valley', 'tanks', 'Twisted driftwood over a sand path', 1.459, false),
      (5, 'pink-stems', 'plants', 'Pink stems reaching for the light', 1.000, false),
      (6, 'red-betta', 'fish', 'Halfmoon betta', 1.000, false),
      (7, 'mossy-stumps', 'tanks', 'Moss-topped wood and orange stems', 1.779, false),
      (8, 'rainbowfish-dark', 'fish', 'Boesemani rainbowfish', 1.336, false),
      (9, 'gnarled-wood', 'tanks', 'Old wood, young plants', 0.815, false),
      (10, 'bucephalandra-wood', 'plants', 'Bucephalandra settled on wood', 1.336, false),
      (11, 'open-water', 'tanks', 'Open water and tall stones', 1.779, false),
      (12, 'tetras-red-stems', 'fish', 'Tetras above a red hedge', 0.800, false),
      (13, 'stone-and-stems', 'tanks', 'Stone ridge and a wall of stems', 1.513, false),
      (14, 'red-shrimp', 'fish', 'Red shrimp in the grass', 0.800, false),
      (15, 'rock-ledge', 'tanks', 'Rock ledge with Anubias', 0.800, false),
      (16, 'grass-tuft', 'plants', 'A perfect tuft', 1.000, false),
      (17, 'rainbowfish-serpae', 'fish', 'Rainbowfish and tetras in a planted tank', 1.000, false),
      (18, 'fern-crown', 'tanks', 'A crown of Java fern', 0.750, false),
      (19, 'discus-portrait', 'fish', 'Discus portrait', 0.750, false),
      (20, 'night-garden', 'tanks', 'Stone, stems and a low green carpet', 1.731, false),
      (21, 'feathery-stems', 'plants', 'Feathery stem plants', 1.779, false),
      (22, 'clownfish', 'fish', 'Clownfish and wrasse', 0.750, false),
      (23, 'dense-corner', 'tanks', 'A dense corner with room to swim', 1.657, false),
      (24, 'bucephalandra-shade', 'plants', 'Bucephalandra in the shade', 1.000, false),
      (25, 'discus-group', 'fish', 'Discus group over driftwood', 0.800, false),
      (26, 'colour-reflections', 'tanks', 'Colour, doubled by the surface', 0.800, false),
      (27, 'floating-leaves', 'plants', 'Floating plants in flower', 0.800, false),
      (28, 'framed-greenery', 'terrariums', 'Greenery under a favourite painting', 1.210, false),
      (29, 'discus-bokeh', 'fish', 'Discus on the move', 0.800, false),
      (30, 'dutch-street', 'tanks', 'Rows of colour in a long tank', 1.910, false),
      (31, 'java-fern', 'plants', 'Java fern', 0.800, false),
      (32, 'rainbowfish-leaves', 'fish', 'Rainbowfish among the leaves', 0.800, false),
      (33, 'above-and-below', 'tanks', 'Growth above and below the waterline', 1.779, false),
      (34, 'betta-stones', 'fish', 'Betta between the stones', 0.800, false),
      (35, 'red-hedge', 'plants', 'A hedge of red stems', 0.634, false),
      (36, 'planted-classic', 'tanks', 'Fern, wood and river stone', 1.000, false),
      (37, 'discus-shoal', 'fish', 'Young discus', 0.750, false),
      (38, 'leaf-frame', 'plants', 'Red leaves behind green', 0.547, false),
      (39, 'pink-tips', 'plants', 'Pink tips under strong light', 1.000, false),
      (40, 'nano-stone', 'tanks', 'A small tank, fully grown in', 1.001, false),
      (41, 'copperband', 'fish', 'Copperband butterflyfish', 0.750, false),
      (42, 'dark-leaves', 'plants', 'Dark leaves on wood', 0.800, false),
      (43, 'tetra-shoal', 'fish', 'A small shoal', 1.000, false),
      (44, 'surface-stems', 'tanks', 'Stems meeting the surface', 0.800, false),
      (45, 'coleus', 'terrariums', 'Coleus in close-up', 1.000, false),
      (46, 'tetras-foreground', 'fish', 'Tetras over the foreground', 0.800, false),
      (47, 'pink-forest', 'plants', 'Inside the red stems', 0.800, false),
      (48, 'silver-rainbow', 'fish', 'Rainbowfish in the light', 1.390, false),
      (49, 'floating-pads', 'plants', 'Floating pads', 0.800, false),
      (50, 'fern-on-wood', 'plants', 'Water fern on driftwood', 1.000, false),
      (51, 'spotted-leaves', 'plants', 'Spotted leaves', 1.336, false),
      (52, 'golden-algae-eater', 'fish', 'At rest on stone', 1.369, false),
      (53, 'fresh-stems', 'plants', 'Fresh green stems', 0.800, false),
      (54, 'red-guppy', 'fish', 'Red guppy', 1.000, false),
      (55, 'reef-start', 'tanks', 'A new reef tank, first clownfish', 1.000, false),
      (56, 'new-growth', 'plants', 'New growth', 0.800, false),
      (57, 'striped-cichlid', 'fish', 'Striped cichlid', 1.018, false),
      (58, 'evening-room', 'tanks', 'Evening light in the room', 0.800, false),
      (59, 'v-discus-tank', 'fish', 'Discus and angelfish', 0.562, true),
      (60, 'v-dutch-tank', 'tanks', 'A Dutch-style tank in the studio', 0.562, true),
      (61, 'v-paludarium', 'terrariums', 'Leaves above, water below', 0.562, true),
      (62, 'v-red-stems', 'plants', 'Rainbowfish around red stems', 0.561, true),
      (63, 'v-angelfish', 'fish', 'Angelfish in a planted tank', 0.562, true),
      (64, 'v-jungle', 'tanks', 'Around a jungle layout', 0.562, true),
      (65, 'v-cichlids', 'fish', 'Cichlids and dragon stone', 0.562, true),
      (66, 'v-hardscape', 'tanks', 'Building a rock hardscape', 0.562, true),
      (67, 'v-nano', 'tanks', 'The small tank, alive', 0.562, true),
      (68, 'v-shrimp', 'fish', 'A red shrimp grazing', 0.561, true),
      (69, 'v-crypts', 'plants', 'Cryptocorynes in the current', 0.562, true),
      (70, 'v-goldfish', 'fish', 'Goldfish under blue light', 1.481, true),
      (71, 'v-cube', 'tanks', 'A planted cube', 0.562, true),
      (72, 'v-leaves', 'plants', 'Slow green', 0.562, true)
  ) as s (place, name, category, caption, ratio, is_video)
  left join public.site_text t on t.key = 'gallery.item.' || s.name;
end $$;

alter table public.gallery_items enable row level security;

drop policy if exists "Admin all access" on public.gallery_items;
create policy "Admin all access" on public.gallery_items
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Public read gallery" on public.gallery_items;
create policy "Public read gallery" on public.gallery_items
  for select to anon, authenticated using (true);

revoke all on public.gallery_items from anon;
grant select on public.gallery_items to anon;
grant select, insert, update, delete on public.gallery_items to authenticated;
