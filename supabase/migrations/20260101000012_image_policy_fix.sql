-- Public product photos were blocked (HTTP 401 / "permission denied for table
-- catalog_items"): the policy on item_images looked up catalog_items, but
-- visitors may not read that table (it holds raw stock counts).
--
-- A SECURITY DEFINER function answers only "is this item published?" for
-- the visitor, without exposing the table or any stock figure.

create or replace function public.item_is_published(p_item uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.catalog_items i
    where i.id = p_item and i.is_published
  );
$$;

revoke all on function public.item_is_published(uuid) from public;
grant execute on function public.item_is_published(uuid) to anon, authenticated;

drop policy if exists "Public read images of published items" on public.item_images;
create policy "Public read images of published items" on public.item_images
  for select to anon, authenticated
  using (public.item_is_published(item_id));
