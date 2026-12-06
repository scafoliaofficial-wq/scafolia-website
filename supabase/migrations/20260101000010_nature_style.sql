-- Adds the "nature" (Nature Aquarium) portfolio style, ScaFolia's core style.
alter table public.portfolio_projects drop constraint if exists portfolio_projects_style_check;
alter table public.portfolio_projects add constraint portfolio_projects_style_check
  check (style in ('nature','iwagumi','dutch','goldfish_biotope','marine_reef','paludarium','terrarium'));
