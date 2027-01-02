-- SEC-14: RLS / privilege tests. Paste into the Supabase SQL Editor (dev project) or run with psql.
-- Runs in one transaction and rolls back. Expects the seed data from seed.sql to be loaded
-- (it only needs rows it creates itself, so it also works on an empty database).
begin;

-- ---------- fixtures (created as the postgres owner) ----------
insert into public.catalog_items (id, name, slug, kind, stock_quantity, is_published)
values
  ('bbbbbbbb-0000-0000-0000-000000000001', 'RLS Published',   'rls-published',   'dry_goods', 7, true),
  ('bbbbbbbb-0000-0000-0000-000000000002', 'RLS Unpublished', 'rls-unpublished', 'dry_goods', 7, false);

insert into public.reviews (id, client_name, location_city, service_tag, rating, comment, status)
values
  ('cccccccc-0000-0000-0000-000000000001', 'RLS A', 'X', 'T', 5, 'approved one', 'approved'),
  ('cccccccc-0000-0000-0000-000000000002', 'RLS B', 'X', 'T', 5, 'pending one',  'pending'),
  ('cccccccc-0000-0000-0000-000000000003', 'RLS C', 'X', 'T', 1, 'rejected one', 'rejected');

insert into public.client_inquiries (id, name, phone, status)
values ('dddddddd-0000-0000-0000-000000000001', 'Existing Lead', '+919999999999', 'new');

-- one campaign that runs today, and three that visitors must not see
insert into public.campaigns
  (id, slug, name, title, button, image_path, starts_on, ends_on, is_published)
select ('eeeeeeee-0000-0000-0000-00000000000' || v.n)::uuid, 'rls-campaign-' || v.n,
  'RLS', 'RLS', 'Go', 'brand/gallery/night-garden.webp', v.d + v.a, v.d + v.b, v.p
from (select x.*, (now() at time zone 'Asia/Kolkata')::date as d
      from (values (1, 0, 0, true), (2, 0, 9, false), (3, 1, 9, true), (4, -9, -1, true))
        as x(n, a, b, p)) v;

-- ================= ANON =================
set local role anon;

do $$
declare n int; denied boolean;
begin
  -- 1. anon cannot read raw catalog table (stock quantities)
  denied := false;
  begin
    perform 1 from public.catalog_items limit 1;
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT read catalog_items directly';

  denied := false;
  begin
    perform 1 from public.catalog_variants limit 1;
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT read catalog_variants directly';

  -- 2. public view shows published only
  select count(*) into n from public.catalog_public where slug = 'rls-published';
  assert n = 1, 'published item must be visible in catalog_public';
  select count(*) into n from public.catalog_public where slug = 'rls-unpublished';
  assert n = 0, 'unpublished item must NOT be visible in catalog_public';

  -- 3. only approved reviews visible
  select count(*) into n from public.reviews where id::text like 'cccccccc-%';
  assert n = 1, format('anon should see exactly 1 approved review, saw %s', n);

  -- 4. anon cannot read leads
  select count(*) into n from public.client_inquiries;
  assert n = 0, 'anon must not read inquiries';

  -- home page video: visitors read it, never change it
  select count(*) into n from public.home_video;
  assert n = 1, 'anon must read the home video row';
  denied := false;
  begin
    update public.home_video set caption = 'hacked';
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT change the home video';

  -- top of the home page: visitors read it, never change it
  select count(*) into n from public.home_hero;
  assert n = 1, 'anon must read the home hero row';
  denied := false;
  begin update public.home_hero set wide_image = null;
  exception when insufficient_privilege then denied := true; end;
  assert denied, 'anon must NOT change the home hero';

  -- campaigns: visitors see only published ones that are running today
  select count(*) into n from public.campaigns where slug like 'rls-campaign-%';
  assert n = 1, format('anon should see exactly 1 running campaign, saw %s', n);
  denied := false;
  begin update public.campaigns set title = 'hacked';
  exception when insufficient_privilege then denied := true; end;
  assert denied, 'anon must NOT change campaigns';
  insert into public.client_inquiries (name, phone, source, campaign_id)
  values ('RLS Campaign Lead', '+919888877777', 'campaign',
          'eeeeeeee-0000-0000-0000-000000000001');

  -- gallery: visitors read it, never change it
  select count(*) into n from public.gallery_items;
  assert n > 0, 'anon must read the gallery';
  denied := false;
  begin delete from public.gallery_items;
  exception when insufficient_privilege then denied := true; end;
  assert denied, 'anon must NOT change the gallery';

  -- website text: visitors read it, never change it
  perform 1 from public.site_text limit 1;
  denied := false;
  begin
    insert into public.site_text (key, value) values ('home.hero.title', 'hacked');
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT change the website text';

  -- 5. anon cannot read admin-only tables / views
  denied := false;
  begin
    perform 1 from public.stock_forecast limit 1;
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT read stock_forecast';

  select count(*) into n from public.orders;
  assert n = 0, 'anon must not read orders';

  -- quotations and saved clients are the admin's alone
  declare t text;
  begin
    foreach t in array array['clients', 'quotations', 'quotation_items', 'quotation_settings'] loop
      denied := false;
      begin execute format('select 1 from public.%I limit 1', t);
      exception when insufficient_privilege then denied := true; end;
      assert denied, format('anon must not read %s', t);
    end loop;
    denied := false;
    begin perform public.save_quotation(null, '{}', '[]');
    exception when insufficient_privilege then denied := true; end;
    assert denied, 'anon must not save quotations';
  end;
  select count(*) into n from public.admin_users;
  assert n = 0, 'anon must not read admin_users';

  -- 6. anon cannot call admin RPCs
  denied := false;
  begin
    perform public.decrement_stock_atomic('bbbbbbbb-0000-0000-0000-000000000001', null, 1);
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT execute decrement_stock_atomic';

  denied := false;
  begin
    perform public.confirm_order('bbbbbbbb-0000-0000-0000-000000000001');
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT execute confirm_order';

  denied := false;
  begin
    perform public.restock_item('bbbbbbbb-0000-0000-0000-000000000001', null, 1);
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT execute restock_item';

  -- 7. anon can insert a valid inquiry
  insert into public.client_inquiries (name, phone, service_category, source)
  values ('Visitor', '+919876543210', 'General', 'callback');

  insert into public.client_inquiries (name, phone, source)
  values ('Visitor form', '+919876543219', 'visitor');
  denied := false;
  begin insert into public.client_inquiries (name, phone, source)
    values ('Odd', '+919876543218', 'other');
  exception when check_violation then denied := true; end;
  assert denied, 'unknown lead sources are rejected';

  -- 8. anon cannot insert an inquiry with a non-default status
  denied := false;
  begin
    insert into public.client_inquiries (name, phone, status)
    values ('Sneaky', '+919876543211', 'completed');
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT insert inquiry with status completed';

  -- 9. phone / length validation
  denied := false;
  begin
    insert into public.client_inquiries (name, phone) values ('Bad', 'abc');
  exception when check_violation then denied := true;
  end;
  assert denied, 'invalid phone must be rejected';

  -- 10. anon can insert a pending review, but not an approved one
  insert into public.reviews (client_name, location_city, service_tag, rating, comment)
  values ('New Reviewer', 'Pune', 'Tank', 5, 'great');

  denied := false;
  begin
    insert into public.reviews (client_name, location_city, service_tag, rating, comment, status)
    values ('Self Approver', 'Pune', 'Tank', 5, 'great', 'approved');
  exception when insufficient_privilege then denied := true;
  end;
  assert denied, 'anon must NOT insert an approved review';

  -- 11. anon cannot update or delete
  update public.reviews set status = 'approved' where id = 'cccccccc-0000-0000-0000-000000000002';
  get diagnostics n = row_count;
  assert n = 0, 'anon must not update reviews';

  delete from public.reviews where id = 'cccccccc-0000-0000-0000-000000000001';
  get diagnostics n = row_count;
  assert n = 0, 'anon must not delete reviews';

  -- 12. theme is readable but not writable
  select count(*) into n from public.site_theme_config;
  assert n = 1, 'anon must read theme';
  update public.site_theme_config set theme_name = 'Hacked';
  get diagnostics n = row_count;
  assert n = 0, 'anon must not update theme';
end $$;

reset role;

-- ================= AUTHENTICATED, NOT ADMIN =================
select set_config('request.jwt.claims',
  '{"sub":"eeeeeeee-0000-0000-0000-000000000099","role":"authenticated"}', true);
set local role authenticated;

do $$
declare n int; raised boolean;
begin
  assert public.is_admin() = false, 'random authenticated user must not be admin';

  select count(*) into n from public.client_inquiries;
  assert n = 0, 'non-admin must not read inquiries';

  select count(*) into n from public.reviews where id::text like 'cccccccc-%';
  assert n = 1, 'non-admin sees approved reviews only';

  raised := false;
  begin
    perform public.decrement_stock_atomic('bbbbbbbb-0000-0000-0000-000000000001', null, 1);
  exception when others then raised := true;
    assert sqlerrm like '%Not authorized%', format('unexpected error: %s', sqlerrm);
  end;
  assert raised, 'non-admin decrement must fail with Not authorized';

  raised := false;
  begin
    perform public.restock_item('bbbbbbbb-0000-0000-0000-000000000001', null, 5);
  exception when others then raised := true;
  end;
  assert raised, 'non-admin restock must fail';

  -- CRM-03: non-admin cannot change a lead status
  raised := false;
  begin
    perform public.change_lead_status('dddddddd-0000-0000-0000-000000000001', 'quoted', 'x');
  exception when others then raised := true;
  end;
  assert raised, 'non-admin change_lead_status must fail';

  -- FUL-01: non-admin cannot create orders
  raised := false;
  begin
    perform public.create_order('X', '9876543210', null, null,
      '[{"item_id":"bbbbbbbb-0000-0000-0000-000000000001","qty":1,"unit_price":10}]'::jsonb);
  exception when others then raised := true;
  end;
  assert raised, 'non-admin create_order must fail';

  -- quotations: a signed-in user who is not the admin sees and saves nothing
  select count(*) into n from public.quotation_settings;
  assert n = 0, 'non-admin must not read quotation settings';
  raised := false;
  begin perform public.save_quotation(null, '{}', '[]');
  exception when others then raised := sqlerrm like '%Not authorized%'; end;
  assert raised, 'non-admin must not save quotations';
end $$;

reset role;

-- ================= ADMIN =================
insert into auth.users (id, instance_id, aud, role, email)
values ('eeeeeeee-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000000',
        'authenticated', 'authenticated', 'rls-admin@example.test');
insert into public.admin_users (user_id) values ('eeeeeeee-0000-0000-0000-000000000001');

select set_config('request.jwt.claims',
  '{"sub":"eeeeeeee-0000-0000-0000-000000000001","role":"authenticated"}', true);
set local role authenticated;

do $$
declare n int; stock int; raised boolean;
begin
  assert public.is_admin() = true, 'admin must be recognised';

  select count(*) into n from public.catalog_items where slug like 'rls-%';
  assert n = 2, 'admin sees unpublished items too';

  select count(*) into n from public.client_inquiries;
  assert n >= 1, 'admin reads inquiries';

  -- decrement works, writes ledger
  perform public.decrement_stock_atomic('bbbbbbbb-0000-0000-0000-000000000001', null, 3);
  select stock_quantity into stock from public.catalog_items
    where id = 'bbbbbbbb-0000-0000-0000-000000000001';
  assert stock = 4, format('stock should be 4, got %s', stock);

  select count(*) into n from public.stock_movements
    where item_id = 'bbbbbbbb-0000-0000-0000-000000000001' and delta = -3 and reason = 'sale';
  assert n = 1, 'sale must be written to ledger';

  -- over-decrement fails and leaves stock unchanged
  raised := false;
  begin
    perform public.decrement_stock_atomic('bbbbbbbb-0000-0000-0000-000000000001', null, 99);
  exception when others then raised := true;
    assert sqlerrm like '%Insufficient%', format('unexpected error: %s', sqlerrm);
  end;
  assert raised, 'over-decrement must fail';

  -- zero / negative quantity rejected
  raised := false;
  begin
    perform public.decrement_stock_atomic('bbbbbbbb-0000-0000-0000-000000000001', null, 0);
  exception when others then raised := true;
  end;
  assert raised, 'zero quantity must fail';

  -- restock
  perform public.restock_item('bbbbbbbb-0000-0000-0000-000000000001', null, 10);
  select stock_quantity into stock from public.catalog_items
    where id = 'bbbbbbbb-0000-0000-0000-000000000001';
  assert stock = 14, format('stock should be 14, got %s', stock);

  -- lead status change is audited
  update public.client_inquiries set status = 'contacted'
    where id = 'dddddddd-0000-0000-0000-000000000001';
  select count(*) into n from public.lead_events
    where inquiry_id = 'dddddddd-0000-0000-0000-000000000001'
      and from_status = 'new' and to_status = 'contacted';
  assert n = 1, 'lead transition must be logged';

  -- CRM-03: status change needs a note, logs one event carrying it
  raised := false;
  begin
    perform public.change_lead_status('dddddddd-0000-0000-0000-000000000001', 'quoted', '   ');
  exception when others then raised := true;
  end;
  assert raised, 'empty note must be rejected';

  raised := false;
  begin
    perform public.change_lead_status('dddddddd-0000-0000-0000-000000000001', 'contacted', 'same');
  exception when others then raised := true;
  end;
  assert raised, 'same status must be rejected';

  perform public.change_lead_status('dddddddd-0000-0000-0000-000000000001', 'quoted', 'Sent quote #12');
  select count(*) into n from public.lead_events
    where inquiry_id = 'dddddddd-0000-0000-0000-000000000001'
      and from_status = 'contacted' and to_status = 'quoted' and note = 'Sent quote #12';
  assert n = 1, 'rpc must log exactly one event with the note';

  -- CRM-05: notes can be added and edited; status history cannot
  insert into public.lead_events (inquiry_id, note)
    values ('dddddddd-0000-0000-0000-000000000001', 'Spoke on phone');
  select count(*) into n from public.lead_events
    where inquiry_id = 'dddddddd-0000-0000-0000-000000000001'
      and note = 'Spoke on phone' and created_by = 'eeeeeeee-0000-0000-0000-000000000001'
      and from_status is null and to_status is null;
  assert n = 1, 'note stored with author';

  update public.lead_events set note = 'Spoke on phone, visit Friday'
    where note = 'Spoke on phone';
  get diagnostics n = row_count;
  assert n = 1, 'note can be edited';

  raised := false;
  begin
    update public.lead_events set note = 'tampered'
      where inquiry_id = 'dddddddd-0000-0000-0000-000000000001' and to_status = 'quoted';
  exception when others then raised := true;
  end;
  assert raised, 'status history must not be editable';

  raised := false;
  begin
    insert into public.lead_events (inquiry_id, note)
      values ('dddddddd-0000-0000-0000-000000000001', '  ');
  exception when others then raised := true;
  end;
  assert raised, 'empty note must be rejected';

  raised := false;
  begin
    insert into public.lead_events (inquiry_id, from_status, to_status, note)
      values ('dddddddd-0000-0000-0000-000000000001', 'new', 'completed', 'fake');
  exception when others then raised := true;
  end;
  assert raised, 'fake status event must be rejected';

  -- FUL-01: create_order computes the total and leaves stock alone
  declare oid uuid; tot numeric; st int;
  begin
    oid := public.create_order('  Asha ', '+91 98765 43210', ' note ', null,
      '[{"item_id":"bbbbbbbb-0000-0000-0000-000000000001","qty":2,"unit_price":50.5},
        {"item_id":"bbbbbbbb-0000-0000-0000-000000000001","qty":1,"unit_price":10}]'::jsonb);
    select total into tot from public.orders where id = oid and status = 'draft'
      and customer_name = 'Asha' and notes = 'note';
    assert tot = 111, format('total should be 111, got %s', tot);
    select count(*) into n from public.order_items where order_id = oid;
    assert n = 2, 'both lines stored';
    select stock_quantity into st from public.catalog_items
      where id = 'bbbbbbbb-0000-0000-0000-000000000001';
    assert st = 14, 'create_order must not change stock';

    raised := false;
    begin perform public.create_order('A', '9876543210', null, null, '[]'::jsonb);
    exception when others then raised := true; end;
    assert raised, 'empty order rejected';

    raised := false;
    begin perform public.create_order('A', 'abc', null, null,
      '[{"item_id":"bbbbbbbb-0000-0000-0000-000000000001","qty":1,"unit_price":1}]'::jsonb);
    exception when others then raised := true; end;
    assert raised, 'bad phone rejected';

    raised := false;
    begin perform public.create_order('A', '9876543210', null, null,
      '[{"item_id":"bbbbbbbb-0000-0000-0000-000000000001","qty":0,"unit_price":1}]'::jsonb);
    exception when others then raised := true; end;
    assert raised, 'zero qty rejected';

    select count(*) into n from public.orders where customer_name = 'A';
    assert n = 0, 'a rejected order leaves nothing behind';
  end;

  -- home page video: admin can change it, within the rules
  update public.home_video set video_path = 'home/00112233445566aa.mp4',
    poster_path = 'home/00112233445566bb.jpg', caption = 'Test';
  get diagnostics n = row_count;
  assert n = 1, 'admin can change the home video';
  raised := false;
  begin update public.home_video set video_path = 'https://evil.test/x.mp4';
  exception when check_violation then raised := true; end;
  assert raised, 'only uploaded videos are accepted';
  raised := false;
  begin update public.home_video set poster_path = null;
  exception when check_violation then raised := true; end;
  assert raised, 'an uploaded video needs a cover';

  -- top of the home page: a photo alone, or a video with its picture
  update public.home_hero set wide_image = 'hero/00112233445566aa.webp',
    tall_image = 'hero/00112233445566bb.jpg', tall_video = 'hero/00112233445566cc.mp4';
  get diagnostics n = row_count;
  assert n = 1, 'admin can change the home hero';
  raised := false;
  begin update public.home_hero set tall_image = null;
  exception when check_violation then raised := true; end;
  assert raised, 'a hero video needs a picture';
  raised := false;
  begin update public.home_hero set wide_image = 'https://evil.test/x.jpg';
  exception when check_violation then raised := true; end;
  assert raised, 'only uploaded hero pictures are accepted';

  -- gallery: admin can add and delete, within the rules
  insert into public.gallery_items (category, image_path, ratio)
    values ('fish', 'gallery/00112233445566aa.webp', 1.5);
  delete from public.gallery_items
    where image_path = 'gallery/00112233445566aa.webp';
  get diagnostics n = row_count;
  assert n = 1, 'admin can add and delete gallery photos';
  raised := false;
  begin insert into public.gallery_items (category, image_path)
    values ('fish', 'https://evil.test/x.jpg');
  exception when check_violation then raised := true; end;
  assert raised, 'only uploaded gallery photos are accepted';

  -- website text: admin can add, change and remove wording, within the rules
  insert into public.site_text (key, value) values ('rls.test', 'One')
    on conflict (key) do update set value = excluded.value;
  update public.site_text set value = 'Two' where key = 'rls.test';
  get diagnostics n = row_count;
  assert n = 1, 'admin can change website text';
  raised := false;
  begin insert into public.site_text (key, value) values ('Bad Key', 'x');
  exception when check_violation then raised := true; end;
  assert raised, 'odd website text keys are rejected';
  delete from public.site_text where key = 'rls.test';
  get diagnostics n = row_count;
  assert n = 1, 'admin can remove website text';

  -- quotations: saved with their client, totals worked out by the server
  declare
    qid uuid; q2 uuid; tot numeric; no1 int; no2 int;
    d jsonb := '{"quote_date":"2026-12-27","client_name":"RLS Client",
      "client_phone":"+91 90000 11111","client_address":"Durgapur","discount":"1500.50","tax_rate":18}';
    items jsonb := '[
      {"item_id":"bbbbbbbb-0000-0000-0000-000000000001","description":"From stock","qty":2,"unit_price":100000},
      {"item_id":null,"description":"Typed in","qty":1,"unit_price":170650}]';
  begin
    select stock_quantity into stock from public.catalog_items
      where id = 'bbbbbbbb-0000-0000-0000-000000000001';
    qid := public.save_quotation(null, d, items);
    select total, quote_no into tot, no1 from public.quotations where id = qid and status = 'draft';
    assert tot = 435596.41, format('quotation total, got %s', tot);
    assert no1 >= 7, 'numbers continue after 006';
    select count(*) into n from public.quotation_items where quotation_id = qid and item_id is null;
    assert n = 1, 'an item outside the inventory is accepted';
    select stock_quantity into n from public.catalog_items
      where id = 'bbbbbbbb-0000-0000-0000-000000000001';
    assert n = stock, 'a quotation does not touch stock';

    -- the same phone without the country code is the same client
    q2 := public.save_quotation(null,
      d || '{"client_phone":"9000011111","client_name":"RLS Renamed","client_address":""}', items);
    select quote_no into no2 from public.quotations where id = q2;
    assert no2 = no1 + 1, 'the next quotation gets the next number';
    select count(*) into n from public.clients
      where phone_key = '9000011111' and name = 'RLS Renamed' and address = 'Durgapur';
    assert n = 1, 'one client per phone, and an empty field keeps the saved one';
    select count(*) into n from public.quotations where id = qid and client_name = 'RLS Client';
    assert n = 1, 'older quotations keep the name they were made with';

    -- editing replaces the lines and keeps number and status
    update public.quotations set status = 'sent' where id = qid;
    perform public.save_quotation(qid, d - 'discount' - 'tax_rate', items - 0);
    select count(*) into n from public.quotations
      where id = qid and total = 170650 and quote_no = no1 and status = 'sent';
    assert n = 1, 'editing updates the quotation in place';

    raised := false;
    begin perform public.save_quotation(null, d || jsonb_build_object('quote_no', no1), items);
    exception when others then raised := sqlerrm like '%number already used%'; end;
    assert raised, 'a used number is refused';
    raised := false;
    begin perform public.save_quotation(null, d || '{"discount":9999999}', items);
    exception when others then raised := sqlerrm like 'Discount is more%'; end;
    assert raised, 'a discount above the subtotal is refused';
    raised := false;
    begin perform public.save_quotation(null, d, '[]');
    exception when others then raised := true; end;
    assert raised, 'an empty quotation is refused';

    delete from public.stock_movements where item_id = 'bbbbbbbb-0000-0000-0000-000000000001';
    delete from public.order_items where item_id = 'bbbbbbbb-0000-0000-0000-000000000001';
    delete from public.catalog_items where id = 'bbbbbbbb-0000-0000-0000-000000000001';
    delete from public.clients where phone_key = '9000011111';
    select count(*) into n from public.quotations where id in (qid, q2);
    assert n = 2, 'quotations survive deleting their items and client';
  end;

  -- campaigns: the admin sees all of them, and leads outlive a deleted one
  select count(*) into n from public.campaigns where slug like 'rls-campaign-%';
  assert n = 4, 'admin must see every campaign';
  delete from public.campaigns where slug like 'rls-campaign-%';
  get diagnostics n = row_count;
  assert n = 4, 'admin can delete campaigns';
  select count(*) into n from public.client_inquiries
    where name = 'RLS Campaign Lead' and campaign_id is null;
  assert n = 1, 'a campaign lead must survive deleting the campaign';

  -- admin can moderate reviews
  update public.reviews set status = 'approved' where id = 'cccccccc-0000-0000-0000-000000000002';
  get diagnostics n = row_count;
  assert n = 1, 'admin can approve review';

  raise notice 'RLS tests passed';
end $$;

reset role;
rollback;
