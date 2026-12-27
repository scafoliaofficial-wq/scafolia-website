-- Lets the form that opens after a few minutes on the site save its leads,
-- shown as "Visitor" in the admin. Safe to run more than once.
alter table public.client_inquiries
  drop constraint if exists client_inquiries_source_check;
alter table public.client_inquiries
  add constraint client_inquiries_source_check
  check (source in ('inquiry', 'callback', 'order', 'visitor'));
