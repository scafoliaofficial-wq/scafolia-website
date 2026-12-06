-- ===== CRM-03: status change with a required note =====
-- The audit trigger now reads an optional note from a transaction-local setting,
-- so a status change and its note land in ONE lead_events row.
create or replace function public.log_lead_status()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status then
    insert into public.lead_events (inquiry_id, from_status, to_status, note, created_by)
      values (new.id, old.status, new.status,
              nullif(current_setting('app.lead_note', true), ''), auth.uid());
  end if;
  return new;
end $$;

create or replace function public.change_lead_status(p_lead_id uuid, p_to text, p_note text)
returns void language plpgsql security definer set search_path = public as $$
declare
  cur text;
  n text := btrim(coalesce(p_note, ''));
begin
  if not public.is_admin() then
    raise exception 'Not authorized';
  end if;
  if n = '' then
    raise exception 'A note is required';
  end if;
  if length(n) > 1000 then
    raise exception 'Note is too long';
  end if;
  if p_to not in ('new', 'contacted', 'quoted', 'completed') then
    raise exception 'Invalid status';
  end if;
  select status into cur from public.client_inquiries where id = p_lead_id for update;
  if not found then
    raise exception 'Lead not found';
  end if;
  if cur = p_to then
    raise exception 'Lead is already %', p_to;
  end if;
  perform set_config('app.lead_note', n, true);
  update public.client_inquiries set status = p_to where id = p_lead_id;
  perform set_config('app.lead_note', '', true);
end $$;

revoke execute on function public.change_lead_status(uuid, text, text) from public, anon;
grant execute on function public.change_lead_status(uuid, text, text) to authenticated;
