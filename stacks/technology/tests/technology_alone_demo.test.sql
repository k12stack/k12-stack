-- The Technology Stack used by itself (0522): supplies and old tickets load, a restock goes from asked to approved to ordered by
-- the district's own purchasing office to back on the shelf, and the Network screen opens with no gear on file. With Business
-- and Finance on, the same request still goes to Finance.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values
  ('22000000-0000-0000-0000-0000000000a1', 'owner@onlytech-isd.example', now(), false), ('22000000-0000-0000-0000-0000000000b2', 'tech@onlytech-isd.example', now(), false),
  ('22000000-0000-0000-0000-0000000000b3', 'teacher@onlytech-isd.example', now(), false);
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"22000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Theo Owner"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows jsonb) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
create function pg_temp.copied() returns void language plpgsql security definer as $$   -- what a new district is given from 0500 on
declare o uuid := (select id from public.organizations where slug = 'onlytech-isd'); begin
  insert into public.role_capabilities (org_id, base, capability) select o, base, capability from public.role_capabilities where org_id = 'a0000000-0000-0000-0000-000000000001' on conflict do nothing; end $$;
create function pg_temp.hand(p_item text) returns numeric language sql as $$ select sum(on_hand) from inventory i join records r on r.id = i.item where r.key = p_item $$;
select set_config('k12.org', '', false);
set role authenticated;
select pg_temp.in_('a1', 'owner@onlytech-isd.example');
select t_ok(t_allowed(create_organization('OnlyTech ISD', '{technology}', true)), 'A district signs up for Technology and nothing else');
reset role; select pg_temp.copied(); set role authenticated;
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"}]') = 'Committed', 'It has a school');
select t_ok(pg_temp.hat('System Architect') and pg_temp.loaded('people', '[{"email":"tech@onlytech-isd.example","full_name":"Tao Lin","level":"1","department":"technology","job_title":"Specialist"},{"email":"teacher@onlytech-isd.example","full_name":"Tia Reed","level":"1"}]') = 'Committed', 'and a technician');

-- ===== The Network screen, empty =====
select pg_temp.hat('Director');
select t_ok(net_overview() -> 'kinds' = '{}' and net_topology() -> 'nodes' = '[]' and net_topology() -> 'sites' = '[]', 'With no network gear, the Network screen gets empty lists and opens');

select t_ok((select count(*) = 3 from jsonb_array_elements(cyber_overview() -> 'live' -> 'results') x where x ->> 'check' in ('dpa', 'consent', 'covered_devices') and x ->> 'status' = 'Not entered' and x ->> 'detail' ~ 'yet'), 'Rules about apps and devices say nothing is entered yet before any are listed');

-- ===== Supplies =====
select t_ok(pg_temp.loaded('technology_supplies', '[{"item_key":"T-BULB","name":"Projector bulb","location_key":"NES","on_hand":"2","reorder_point":"5","reorder_qty":"10","unit_cost":"42.50","vendor":"Demo Tech Supply","account_key":"199-11","lead_days":"7"},
  {"item_key":"T-TAPE","name":"Label tape","location_key":"NES","on_hand":"9"}]') = 'Committed', 'The Director loads the shelf');
select t_ok(jsonb_array_length(recommend_supply_actions() -> 'items') = 2 and recommend_supply_actions() #>> '{items,1,rec,verdict}' = 'Reorder now', 'and sees what to ask for');
select t_ok(t_allowed(save_supply('T-HDMI', 'HDMI cable', 'NES', 4, 2, 6, 9, 'demo tech supply')) and (select count(*) = 1 from records where kind = 'vendor'), 'A supply added on the screen uses the vendor already there');
select t_ok(pg_temp.loaded('technology_supplies', '[{"item_key":"T-X","name":"x","location_key":"GYM","on_hand":"1"}]') ~ 'schools and buildings first', 'A place that is not loaded is refused in words');

-- ===== The restock, start to finish =====
select pg_temp.in_('b2', 'tech@onlytech-isd.example');
select t_ok(not t_allowed(save_supply('T-NO', 'x', 'NES')), 'A technician does not change the shelf');
select t_ok(request_restock('T-TAPE', 5) ->> 'reason' ~ 'unit cost', 'A supply with no cost says so');
select request_restock('T-BULB') ->> 'requisition' as req \gset
select t_ok(:'req' is not null, 'The technician asks for ten bulbs');
select t_ok(not t_allowed(approve_department_requisition(:'req')), 'and can''t approve their own request');
select pg_temp.in_('a1', 'owner@onlytech-isd.example');
select t_ok(recommend_requisition(:'req') ->> 'verdict' <> 'Do not approve' and recommend_requisition(:'req')::text ~ 'not checked here', 'The recommendation says the budget is not checked here, in place of a budget of $0.00');
select approve_department_requisition(:'req') as ok \gset
select t_ok(t_allowed(:'ok'::jsonb) and (:'ok'::jsonb ->> 'outside')::boolean, 'The Director approves, and it goes to the district''s own purchasing office');
select t_ok((technology_app_purchasing() ->> 'outside')::boolean and technology_app_purchasing() #>> '{requests,0,stage}' = 'order', 'The phone lists it to send out');
select id as po from purchase_orders where requisition = :'req' \gset
select pg_temp.in_('b2', 'tech@onlytech-isd.example');
select t_ok(t_allowed(place_purchase_order(:'po', 'THEIR-88121')), 'The technician writes down that office''s order number');
select t_ok(t_allowed(receive_po(:'po')) and pg_temp.hand('T-BULB') = 12, 'and receives the bulbs: the shelf goes from 2 to 12, once');
select t_ok(not t_allowed(receive_po(:'po')), 'and only once');

-- ===== Tickets from the old help desk =====
select pg_temp.in_('a1', 'owner@onlytech-isd.example');
select t_ok(pg_temp.loaded('technology_tickets', '[{"old_ticket_number":"HD-1","title":"Projector is dark","location_key":"NES","room":"104","requested_by_email":"teacher@onlytech-isd.example","assigned_to_email":"tech@onlytech-isd.example","opened_on":"2026-12-02","priority":"High"}]') = 'Committed', 'An open ticket loads');
select t_ok((select created_at::date <= '2026-12-02' and old_number = 'HD-1' and status = 'Assigned' and requester = 'Tia Reed' from it_tickets), 'with its own date, its old number and who has it');
select t_ok(import_rows('technology_tickets', '[{"old_ticket_number":"HD-1","title":"Projector is dark"}]', true)::text ~ 'Already here' and (select count(*) = 1 from it_tickets), 'and never twice');
select t_ok(pg_temp.loaded('technology_tickets', '[{"old_ticket_number":"HD-2","title":"Done","status":"Closed"}]') ~ 'still open', 'A finished one is left out');

-- ===== Business and Finance on: nothing changed =====
select pg_temp.hat('System Architect');
select name_cfo('Fay Chief', 'cfo@onlytech-isd.example');
select t_ok(t_allowed(add_stacks('{business_office}')), 'The district names its CFO and adds Business and Finance');
select pg_temp.hat('Director');
select t_ok(save_supply('T-NEW', 'New thing', 'NES', 1, 1, 1, 5, 'Someone Else') ->> 'reason' ~ 'Purchasing adds vendors', 'Now only Purchasing adds a vendor');
select t_ok(request_restock('T-HDMI', 6) ->> 'reason' ~ 'no account', 'and a request needs an account');
reset role;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
do $$ begin
  begin insert into requisitions (title, department, vendor, amount, status) select 'x', 'technology', id, 5, 'Pending approval' from records where kind = 'vendor' limit 1; raise exception 'let in';
  exception when check_violation then perform t_ok(true, 'A purchase Finance handles still can''t be saved without an account'); end;
end $$;
