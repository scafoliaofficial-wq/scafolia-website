-- ===== CRM-05: operator notes in lead_events =====
-- A note is a lead_events row with no from_status and no to_status.
-- Admins add and edit them through the table (RLS already limits it to admins).
alter table public.lead_events alter column created_by set default auth.uid();

create or replace function public.guard_lead_events()
returns trigger language plpgsql as $$
begin
  if tg_op = 'INSERT' then
    -- Status rows are written by the audit trigger (security definer, owner role).
    -- A direct insert may only be a plain note.
    if (new.from_status is not null or new.to_status is not null)
       and current_user not in ('postgres', 'supabase_admin') then
      raise exception 'Status history is written by the system';
    end if;
  else
    if old.from_status is not null or old.to_status is not null then
      raise exception 'Status history cannot be edited';
    end if;
    if new.inquiry_id is distinct from old.inquiry_id
       or new.from_status is not null or new.to_status is not null
       or new.created_by is distinct from old.created_by
       or new.created_at is distinct from old.created_at then
      raise exception 'Only the note text can be edited';
    end if;
  end if;
  if new.from_status is null and new.to_status is null then
    if btrim(coalesce(new.note, '')) = '' then
      raise exception 'A note cannot be empty';
    end if;
    if length(new.note) > 1000 then
      raise exception 'Note is too long';
    end if;
  end if;
  return new;
end $$;

create trigger trg_guard_lead_events
  before insert or update on public.lead_events
  for each row execute function public.guard_lead_events();
