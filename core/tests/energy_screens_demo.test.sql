-- The Energy Management Stack's screens on the phone (0285), on the demo district: the Energy Manager, the Energy
-- Specialist and the superintendent get Command center, Equipment, Accounts and meters, Bills, and Budget and forecast
-- in my_app_areas, the way the website's menu shows them; a technician and a teacher get none. Each screen's function
-- (the website's own) answers on the demo and answers nothing to someone outside Energy, so the phone shows no more
-- than the website. A bill's photo from the phone waits to be keyed; it is never entered, reviewed or sent for payment.
-- Run from the repo root, on a database with 0285 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/energy_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_energy.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('en3' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('en3' || key)::uuid, key from demo_personas where person is not null;
create function en3_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('en3' || p_persona)::uuid::text, false) $$;
-- The Energy screens a persona's phone lists.
create function en3_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen' collate "C"), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'energy' and s ->> 'screen' in ('Command center', 'Equipment', 'Accounts and meters', 'Bills', 'Budget and forecast') $$;
-- Rows read as the test's owner, since nobody signed in reads the energy tables directly.
create function en3_count(p_table text) returns bigint language plpgsql security definer as $$
declare n bigint; begin execute format('select count(*) from %I', p_table) into n; return n; end $$;
create function en3_meter() returns uuid language sql security definer as $$ select id from meters where interval_minutes is not null order by meter_number limit 1 $$;
create function en3_point() returns uuid language sql security definer as $$ select id from energy_points where equipment is not null limit 1 $$;
create function en3_open() returns uuid language sql security definer as $$
  select id from energy_exceptions where status = 'Open' order by priority desc limit 1 $$;
create function en3_status(p_id uuid) returns text language sql security definer as $$ select status from energy_exceptions where id = p_id $$;
-- A file the phone stored: its sha256, and the object at document_upload_path.
create function en3_file(p_seed text, p_ext text default 'pdf') returns jsonb language sql as $$
  select jsonb_build_object('sha256', encode(sha256(p_seed::bytea), 'hex'), 'ext', p_ext) $$;
create function en3_store(p_seed text, p_ext text default 'pdf') returns void language sql security definer as $$
  insert into storage.objects (bucket_id, name) values ('district-documents',
    'a0000000-0000-0000-0000-000000000001/' || encode(sha256(p_seed::bytea), 'hex') || '.' || p_ext) $$;
grant select on storage.objects to authenticated;
grant execute on function en3_as(text), en3_screens(), en3_count(text), en3_meter(), en3_point(), en3_open(), en3_status(uuid),
  en3_file(text, text), en3_store(text, text) to authenticated;

select t_ok((select count(*) from app_screens where stack = 'energy' and area = 'Energy'
               and screen in ('Command center', 'Equipment', 'Accounts and meters', 'Bills', 'Budget and forecast')) = 5,
            'The five Energy screens are phone screens in the Energy area');
select t_ok((select bool_and(may = '_app_menu_may(text,text)'::regprocedure) from app_screens where stack = 'energy'
               and screen in ('Command center', 'Equipment', 'Accounts and meters', 'Bills', 'Budget and forecast')),
            'and each follows the website''s menu');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'energy' and sort < 900)
              = array['Command center', 'Equipment', 'Accounts and meters', 'Bills', 'Budget and forecast'],
            'in the website''s order, before Settings, Bulk import and Signatures');
set role authenticated;

-- ===================================================================== Who gets the screens
select en3_as('energy_manager');
select t_ok(en3_screens() = array['Accounts and meters', 'Bills', 'Budget and forecast', 'Command center', 'Equipment'],
            'The Energy Manager''s phone lists all five Energy screens');
select en3_as('energy_specialist');
select t_ok(cardinality(en3_screens()) = 5, 'and so does the Energy Specialist''s');
select en3_as('supt_energy');
select t_ok(cardinality(en3_screens()) = 5, 'and the superintendent''s, who reads every record');
select en3_as('wo_tech');
select t_ok(cardinality(en3_screens()) = 0, 'A maintenance technician''s phone lists none of them');
select en3_as('campus_teacher');
select t_ok(cardinality(en3_screens()) = 0, 'and nor does a teacher''s');

-- A screen is listed only to someone its function answers: the phone shows no more than the website.
create temp table en3_seen (persona text, listed boolean, reads boolean);
do $$ declare p record; begin
  for p in select key from demo_personas where person is not null loop
    perform en3_as(p.key);
    insert into en3_seen values (p.key, cardinality(en3_screens()) > 0, energy_command_center() is not null);
  end loop; end $$;
select t_ok(not exists (select 1 from en3_seen where listed and not reads),
            'Everyone whose phone lists the Energy screens can read them, and no one else is listed: ' ||
            (select count(*) filter (where listed) from en3_seen) || ' of ' || (select count(*) from en3_seen) || ' personas');

-- ===================================================================== Each screen reads on the demo
select en3_as('energy_specialist');
select t_ok((energy_command_center() ->> 'allowed')::boolean and jsonb_array_length(energy_command_center() -> 'exceptions') > 0
              and jsonb_array_length(energy_command_center() -> 'sites') > 0,
            'Command center: the ranked list and the campuses');
select t_ok((meter_profile(en3_meter(), 10) ->> 'allowed')::boolean and jsonb_array_length(meter_profile(en3_meter(), 10) -> 'hours') > 200,
            'and a meter''s hours for an item''s evidence');
select t_ok((energy_equipment_overview() ->> 'allowed')::boolean and jsonb_array_length(energy_equipment_overview() -> 'equipment') > 0
              and jsonb_array_length(energy_equipment_overview() -> 'unmapped') > 0 and jsonb_array_length(energy_equipment_overview() -> 'connections') > 0,
            'Equipment: equipment, points waiting to be named, and the connection');
select t_ok((point_history(en3_point(), 72) ->> 'allowed')::boolean, 'and a point''s last three days');
select t_ok((energy_accounts_overview() ->> 'allowed')::boolean and jsonb_array_length(energy_accounts_overview() -> 'accounts') > 0
              and jsonb_array_length(energy_accounts_overview() -> 'sites') > 0 and jsonb_array_length(energy_accounts_overview() -> 'providers') > 0,
            'Accounts and meters: accounts, buildings and providers');
select t_ok((energy_bills_overview() ->> 'allowed')::boolean and jsonb_array_length(energy_bills_overview() -> 'bills') > 0
              and jsonb_array_length(energy_bills_overview() -> 'intake') > 0 and jsonb_array_length(energy_bills_overview() -> 'expected') > 0,
            'Bills: bills, a document waiting to be keyed, and when each is expected');
select t_ok((energy_budget_overview() ->> 'allowed')::boolean and jsonb_array_length(energy_budget_overview() -> 'sites') > 0
              and jsonb_array_length(energy_budget_overview() -> 'forecast') > 0,
            'Budget and forecast: each building against its budget, and next month''s bills');

-- ===================================================================== Outsiders read nothing
select en3_as('campus_teacher');
select t_ok(energy_command_center() is null and energy_equipment_overview() is null and energy_accounts_overview() is null
              and energy_bills_overview() is null and energy_budget_overview() is null,
            'A teacher''s phone gets no answer from any Energy screen');
select t_ok(meter_profile(en3_meter(), 10) is null and point_history(en3_point(), 72) is null, 'nor a meter''s or a point''s readings');
select t_ok(not (work_energy_exception(en3_open(), 'Acknowledged') ->> 'allowed')::boolean, 'and can''t work an item');
select t_ok(not (energy_app_bill_upload(en3_file('teacher bill'), 'bill.pdf') ->> 'allowed')::boolean, 'or send a bill');
select en3_as('wo_tech');
select t_ok(energy_command_center() is null, 'A maintenance technician gets none either');

-- ===================================================================== The phone's steps
select en3_as('energy_specialist');
select en3_open() as x \gset
select t_ok((work_energy_exception(:'x', 'Acknowledged') ->> 'allowed')::boolean and en3_status(:'x') = 'Acknowledged',
            'The Specialist acknowledges the top item from the decision card');
select t_ok(not (work_energy_exception(:'x', 'Resolved', 'ok') ->> 'allowed')::boolean, 'Closing it needs a real note');
select t_ok((work_energy_exception(:'x', 'Resolved', 'Reset the overnight schedule.') ->> 'allowed')::boolean and en3_status(:'x') = 'Resolved',
            'and with one it is closed as resolved');

select en3_count('utility_bills') as bills_before, en3_count('utility_bill_intake') as intake_before \gset
select en3_store('phone bill one');
select t_ok((energy_app_bill_upload(en3_file('phone bill one'), 'Gridline bill.pdf') ->> 'allowed')::boolean,
            'A bill''s photo or PDF from the phone is received');
select t_ok(en3_count('utility_bill_intake') = :intake_before + 1 and en3_count('utility_bills') = :bills_before,
            'It waits to be keyed: no bill is entered from the phone');
select t_ok(jsonb_array_length(energy_bills_overview() -> 'intake') = :intake_before + 1, 'and shows on Bills with the others');
select t_ok(not (energy_app_bill_upload(en3_file('phone bill one'), 'Gridline bill.pdf') ->> 'allowed')::boolean,
            'The same file a second time is refused, so a bill is not entered twice');
select t_ok(not (energy_app_bill_upload(en3_file('never stored'), 'x.pdf') ->> 'allowed')::boolean, 'A file that never finished uploading is refused');
select t_ok(not (energy_app_bill_upload(en3_file('a sheet', 'xlsx'), 'x.xlsx') ->> 'allowed')::boolean, 'and so is a kind of file K12 Stack does not keep');
select t_ok(not (energy_app_bill_upload(null, 'x.pdf') ->> 'allowed')::boolean, 'and nothing at all');

select en3_as('energy_manager');
select t_ok((energy_budget_overview() ->> 'can_set')::boolean and (energy_equipment_overview() ->> 'can_setup')::boolean,
            'The Energy Manager may set budgets and set up equipment on the phone, as on the website');

reset role;
select t_ok(true, 'Energy screens on the phone: done');
