-- Closing out a rental and a real district's energy numbers (0373), as the demo's own people. Rentals closes out and
-- proposes; a second person in Accounts Payable approves; another records the payment. Simulated energy data shows only
-- while the district is a demo.
\i supabase/seed/demo.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_rentals_transfers.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('re' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('re' || key)::uuid, key from demo_personas where person is not null;
create function re_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('re' || p)::uuid::text, false) $$;
create function re_num(p_sql text) returns numeric language plpgsql security definer as $$ declare n numeric; begin execute p_sql into n; return n; end $$;
create function re_id(p_event text) returns text language sql security definer as $$ select id from reservations where event_name = p_event $$;
create function re_text(p_sql text) returns text language plpgsql security definer as $$ declare n text; begin execute p_sql into n; return n; end $$;
insert into auth.users (id, is_anonymous) values (md5('re-renter')::uuid, true);
insert into renter_accounts (auth_user_id, org, name, email, demo, org_id)
values (md5('re-renter')::uuid, 'd0000000-0000-0000-0000-0000000000a1', 'Demo renter', 'demo-renter@example.org', true, 'a0000000-0000-0000-0000-000000000001');
grant execute on function re_as(text), re_num(text), re_id(text), re_text(text) to authenticated;
select count(*) as seeded from reservations \gset
\i supabase/seed/demo_rentals_transfers.sql
select t_ok((select count(*) from reservations) = :seeded, 'Loading the seed again adds no booking');
set role authenticated;

-- ===================================================================== who sees the list
select re_as('campus_teacher');
select t_ok(not t_allowed(rental_closeouts()), 'A teacher gets no close-out list');
select t_ok(not t_allowed(close_out_rental(re_id('Soccer awards night'), 'Good')), 'and closes out nothing');
select t_ok(not t_allowed(rental_refund_list()), 'and sees no deposits going back');
select set_config('request.jwt.claim.sub', md5('re-renter')::uuid::text, false);
select t_ok(not t_allowed(rental_closeouts()), 'A renter does not get the staff list');

select re_as('fr_coordinator');
select t_ok((rental_closeouts() ->> 'can_close')::boolean and jsonb_array_length(rental_closeouts() -> 'waiting') >= 2, 'The Rentals Coordinator sees the past events waiting to be closed out');
select t_ok((rentals_app_overview() ->> 'to_close')::int = jsonb_array_length(rental_closeouts() -> 'waiting'), 'and the overview counts the same ones');
select t_ok(not t_allowed(close_out_rental('RES-5000', 'Good')), 'An event that has not happened is not closed out');
select t_ok(not t_allowed(close_out_rental('RES-1', 'Good')), 'nor one that is not there');
select t_ok(not t_allowed(close_out_rental(re_id('Soccer awards night'), 'Fine')), 'The condition is one of three');
select t_ok(not t_allowed(close_out_rental(re_id('Soccer awards night'), 'Damaged', 50)), 'Damage is described');
select t_ok(not t_allowed(close_out_rental(re_id('Soccer awards night'), 'Good', 0, 30)), 'Extra hours are no more than a day');

-- ===================================================================== a deposit goes back, less an hour and a scuff
select (j -> 'sum' ->> 'extra_hour_rate')::numeric as rate, (j -> 'sum' ->> 'back')::numeric as whole
  from jsonb_array_elements(rental_closeouts() -> 'waiting') j where j ->> 'event' = 'Soccer awards night' \gset
select t_ok(:whole = 100, 'With nothing charged, the whole paid deposit would go back');
select re_num('select count(*) from ledger where kind = ''refund''') as refunds \gset
select close_out_rental(re_id('Soccer awards night'), 'Damaged', 25, 0.5, 'Scuffed floor by the side door') as d \gset
select t_ok((:'d'::jsonb ->> 'deposit_refund')::numeric = 100 - 25 - round(:rate / 2, 2), 'The damage and the extra half hour come out of the deposit');
select t_ok(:'d'::jsonb ->> 'refund_status' = 'Waiting', 'and the rest waits for Finance');
select t_ok(re_num('select count(*) from ledger where kind = ''refund''') = :refunds, 'Nothing is posted yet: Rentals does not refund');
select t_ok(not t_allowed(close_out_rental(re_id('Soccer awards night'), 'Good')), 'It is not closed out twice');
select t_ok(not t_allowed(decide_rental_refund(re_text('select id from rental_refunds where reservation = re_id(''Soccer awards night'')'), true)), 'The person who closed it out can''t approve the refund');

select set_config('request.jwt.claim.sub', md5('re-renter')::uuid::text, false);
select t_ok((select b ->> 'status_reason' like '%Scuffed floor%once Finance approves it.%' from jsonb_array_elements(rentals_app_my_bookings() -> 'bookings') b where b ->> 'event' = 'Soccer awards night'),
            'The renter reads how it was left, what was charged and what goes back');

select re_text('select id from rental_refunds where status = ''Waiting'' and reservation = re_id(''Soccer awards night'')') as rf \gset
select re_as('bo_ap_clerk');
select t_ok(t_allowed(rental_refund_list()) and not t_allowed(decide_rental_refund(:'rf', true)), 'An AP Clerk sees it and can''t approve it');
select re_as('bo_ap_manager');
select t_ok(re_num('select count(*) from notifications where topic = ''finance.rental_refund_waiting'' and person = ''d0000000-0000-0000-0000-000000000004''') >= 1, 'The AP Manager is told');
select t_ok(not t_allowed(decide_rental_refund(:'rf', false)), 'Sending it back needs a reason');
select t_ok(t_allowed(decide_rental_refund(:'rf', false, 'The scuff was there before. See the last inspection.')), 'The AP Manager sends it back');
select t_ok(not t_allowed(decide_rental_refund(:'rf', true)), 'and it is not decided twice');

select re_as('fr_coordinator');
select t_ok(re_num('select count(*) from notifications where topic = ''rentals.refund_decided''') >= 1, 'Rentals is told');
select close_out_rental(re_id('Soccer awards night'), 'Good', 0, 0.5, null) as d2 \gset
select t_ok((:'d2'::jsonb ->> 'deposit_refund')::numeric = 100 - round(:rate / 2, 2), 'Closed out again without the damage');
select re_text('select id from rental_refunds where status = ''Waiting'' and reservation = re_id(''Soccer awards night'')') as rf2 \gset
select re_as('bo_ap_manager');
select t_ok(not t_allowed(pay_rental_refund(:'rf2', 'Check', '2201')), 'It is not paid before it is approved');
select t_ok(t_allowed(decide_rental_refund(:'rf2', true)), 'Approved');
select t_ok(re_num('select sum(amount) from ledger where kind = ''refund'' and source = re_id(''Soccer awards night'')') = (:'d2'::jsonb ->> 'deposit_refund')::numeric, 'The refund is posted once, when Finance approves it');
select t_ok(not t_allowed(pay_rental_refund(:'rf2', 'Check', '2201')), 'Whoever approved it does not record the payment');
select re_as('bo_ap_clerk');
select t_ok(not t_allowed(pay_rental_refund(:'rf2', 'Check', '4111111111111111')), 'A card number is refused');
select t_ok(not t_allowed(pay_rental_refund(:'rf2', 'Check', '')), 'The check number is needed');
select t_ok(t_allowed(pay_rental_refund(:'rf2', 'Check', '2201')), 'The AP Clerk records the check');
select re_as('fr_director');
select t_ok((select j ->> 'refund_status' = 'Paid' from jsonb_array_elements(rental_closeouts() -> 'closed') j where j ->> 'event' = 'Soccer awards night'), 'and Rentals sees that it was paid');

-- ===================================================================== a renter who still owes
select re_as('fr_coordinator');
select re_num('select amount from receivables where source_ref = re_id(''Holiday craft market'')') as billed \gset
select close_out_rental(re_id('Holiday craft market'), 'Good', 0, 0) as o \gset
select t_ok((:'o'::jsonb ->> 'deposit_refund')::numeric = 0 and (:'o'::jsonb ->> 'owed')::numeric > 0, 'Unpaid: nothing goes back and the fees are still owed');
select t_ok((select (j ->> 'balance')::numeric = (:'o'::jsonb ->> 'owed')::numeric from jsonb_array_elements(rentals_app_payments() -> 'due') j where j ->> 'event' = 'Holiday craft market'),
            'It stays on Payments, for the fees and not the deposit');
select re_text('select id from rental_refunds where kind = ''Credit'' and status = ''Waiting'' and reservation = re_id(''Holiday craft market'')') as cr \gset
select re_as('bo_ap_manager');
select t_ok(t_allowed(decide_rental_refund(:'cr', true)), 'The deposit that was billed and never paid comes off the bill');
select t_ok(re_num('select receivable_balance(id) from receivables where source_ref = re_id(''Holiday craft market'')') = (:'o'::jsonb ->> 'owed')::numeric, 'so the receivable matches what Rentals says is owed');
select t_ok(business_app_screen('Receivables') -> 'sections' -> 1 ->> 'title' = 'Rental deposits' and jsonb_array_length(business_app_screen('Receivables') -> 'sections' -> 1 -> 'rows') >= 2, 'The phone shows the same drafts, to read');

-- ===================================================================== energy: a sheet of readings
select re_as('energy_specialist');
select t_ok((energy_data_sources() ->> 'demo')::boolean and (energy_data_sources() ->> 'sample_meters')::int > 0, 'The demo says its meters are simulated');
select re_text('select meter_number from meters where interval_minutes is not null order by meter_number limit 1') as m \gset
select t_ok((import_rows('meter_readings', jsonb_build_array(jsonb_build_object('meter_number', :'m', 'at', '2026-11-02 14:00', 'value', '182.5'),
    jsonb_build_object('meter_number', :'m', 'at', '2026-11-02T15:00-06:00', 'value', '180', 'estimated', 'yes')), true)::text) not like '%"ok": false%', 'A sheet of readings loads');
select t_ok(re_num(format('select count(*) from meter_readings r join meters m on m.id = r.meter where m.meter_number = %L and r.at = timestamptz ''2026-11-02 14:00 America/Chicago''', :'m')) = 1, 'and a time with no zone is the district''s own clock');
select t_ok(import_rows('meter_readings', jsonb_build_array(jsonb_build_object('meter_number', :'m', 'at', '2026-11-02 14:00', 'value', '')), false) ->> 'errors' <> '0', 'A blank value stops the row: nothing is filled in');
select t_ok(energy_command_center() ->> 'sample' = 'true', 'The command center still says sample data');
select re_as('fr_coordinator');
select t_ok(energy_data_sources() is null, 'Someone outside Energy gets nothing');

-- ===================================================================== the same district, no longer a demo
reset role;
create table re_keep as select (select count(*) from meters where source = 'simulated') as sim;
grant select on re_keep to authenticated;
update settings set value = 'false' where key = 'demo_mode' and org_id = 'a0000000-0000-0000-0000-000000000001';
insert into auth.users (id) values (md5('re-real')::uuid);
update people set auth_user_id = md5('re-real')::uuid where id = 'de000000-0000-0000-0000-000000000001';
insert into org_members (auth_user_id, org_id) select md5('re-real')::uuid, 'a0000000-0000-0000-0000-000000000001' on conflict do nothing;
insert into user_org (auth_user_id, org_id) select md5('re-real')::uuid, 'a0000000-0000-0000-0000-000000000001' on conflict do nothing;
set role authenticated;
select set_config('request.jwt.claim.sub', md5('re-real')::uuid::text, false);
select t_ok((select sim from re_keep) > 0 and jsonb_path_query_array(energy_accounts_overview(), '$.accounts[*].meters[*] ? (@.source == "simulated")') = '[]', 'Outside a demo no simulated meter is shown');
select t_ok(energy_command_center() ->> 'sample' = 'false' and jsonb_array_length(energy_command_center() -> 'exceptions') = 0, 'nor an item raised from one');
select t_ok(jsonb_path_query_array(energy_bills_overview(), '$.bills[*] ? (@.source == "simulated")') = '[]', 'nor a simulated bill');
select t_ok(not t_allowed(save_energy_connection('Pretend plant', 'simulator')), 'A simulator can''t be added');
select t_ok(energy_data_sources() ->> 'next' like 'Load the meters next%', 'and the Energy Manager is told what to load next');
reset role;
select t_ok(true, 'Rental close-out and energy numbers: done');
