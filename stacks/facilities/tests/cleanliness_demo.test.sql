-- Cleanliness inspections on the demo district (0270, demo_cleanliness.sql), through the same sandbox and logins a
-- visitor uses: the Custodial Supervisor reads and records, the technician is refused, the superintendent reads only.
\i supabase/seed/demo.sql
\i supabase/seed/demo_cleanliness.sql
\set V '00000000-0000-0000-0000-0000000000f1'
insert into auth.users (id, is_anonymous) values (:'V', true);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","is_anonymous":true}', false);

-- 1. The supervisor's sandbox has the sample inspections, labelled as sample data
select start_demo('wo_supervisor') as s \gset
select t_ok(t_allowed(:'s'::jsonb), 'The Custodial Supervisor opens the Work Order Stack in a private sandbox');
select :'s'::jsonb ->> 'sandbox' as box \gset
select cleanliness_scorecard(6) as sc \gset
select t_ok(t_allowed(:'sc'::jsonb) and (:'sc'::jsonb ->> 'can_inspect')::boolean and not (:'sc'::jsonb ->> 'can_setup')::boolean,
  'The supervisor reads the scorecard and may inspect; setting the levels up is for whoever changes settings');
select t_ok((:'sc'::jsonb ->> 'sample')::boolean, 'The demo''s inspections are labelled sample data');
select t_ok(jsonb_array_length(:'sc'::jsonb -> 'campuses') = 6 and (:'sc'::jsonb #>> '{district,walked}')::int = 6,
  'Six campuses, each inspected');
select t_ok((:'sc'::jsonb #>> '{campuses,0,average}')::numeric >= (:'sc'::jsonb #>> '{campuses,5,average}')::numeric
        and :'sc'::jsonb #>> '{campuses,0,follow_up}' is not null,
  'The campus that needs attention most is first, and its low restroom opened follow-up work');
select t_ok((select count(*) from jsonb_array_elements(:'sc'::jsonb -> 'campuses') c where (c ->> 'due')::boolean) = 1
        and (select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.cleanliness') = 1,
  'One campus is past the district''s 30 days, and it is on the supervisor''s to-dos');
select t_ok(jsonb_array_length(cleanliness_walks(p_month => to_char(current_date, 'YYYY-MM')) -> 'walks')
          + jsonb_array_length(cleanliness_walks(p_area => 'Restrooms') -> 'walks') > 0, 'Any number opens the inspections behind it');

-- 2. The supervisor walks the campus that is due; it leaves the to-dos
select c ->> 'id' as due from jsonb_array_elements(:'sc'::jsonb -> 'campuses') c where (c ->> 'due')::boolean \gset
select record_cleanliness_inspection(:'due', '[{"area":"Restrooms","level":2},{"area":"Classrooms","level":3},{"area":"Hallways and stairs","level":2}]'::jsonb,
  null, 'Walked after the winter concert.', 'demo-test-1') as r \gset
select t_ok(t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'rated')::int = 3 and (:'r'::jsonb ->> 'at_target')::int = 3 and :'r'::jsonb ->> 'follow_up' is null,
  'The supervisor records a walk: three areas, all at target, no follow-up work');
select t_ok((record_cleanliness_inspection(:'due', '[{"area":"Restrooms","level":5}]'::jsonb, null, null, 'demo-test-1') ->> 'id') = (:'r'::jsonb ->> 'id'),
  'Sent again with the same key it is the same inspection, not a second one');
select t_ok((select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.cleanliness') = 0,
  'and the campus is off the to-dos');

-- 3. A technician is refused, on the screen and at the database
select start_demo('wo_tech') as s2 \gset
select t_ok(not t_allowed(cleanliness_scorecard(6)) and not t_allowed(cleanliness_walks()), 'A maintenance technician cannot read cleanliness inspections');
select t_ok(not t_allowed(record_cleanliness_inspection(:'due', '[{"area":"Restrooms","level":1}]'::jsonb, null, null, 'demo-test-2')),
  'or record one');
select t_ok((select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.cleanliness') = 0,
  'and is not asked to');

-- 4. The director and the chief over Maintenance read and inspect
select start_demo('wo_director') as s3 \gset
select t_ok((cleanliness_scorecard(6) ->> 'can_inspect')::boolean, 'The Maintenance Director reads and inspects');
select start_demo('wo_chief') as s4 \gset
select t_ok((cleanliness_scorecard(6) ->> 'can_inspect')::boolean, 'So does the chief over Maintenance');

-- 5. The superintendent reads every campus and changes nothing. That reach exists only where the database refuses a
--    write (0224): the API opens a read-only transaction for a function declared STABLE, as both of these are.
select start_demo('supt_work_orders') as s5 \gset
select t_ok(not t_allowed(record_cleanliness_inspection(:'due', '[{"area":"Restrooms","level":1}]'::jsonb, null, null, 'demo-test-3')),
  'The superintendent cannot record an inspection');
select t_ok((select provolatile from pg_proc where proname = 'cleanliness_scorecard') = 's' and (select provolatile from pg_proc where proname = 'cleanliness_walks') = 's',
  'The scorecard and the inspections behind it are declared read-only, so the API runs them where nothing can change');
begin read only;
select cleanliness_scorecard(6) as su \gset
select t_ok(t_allowed(:'su'::jsonb) and not (:'su'::jsonb ->> 'can_inspect')::boolean and jsonb_array_length(:'su'::jsonb -> 'campuses') = 6,
  'The superintendent reads how clean every campus is, without the button to record');
select t_ok(answer_step('facilities.cleanliness', 'answer', '{"facts":{}}') #>> '{answer,say}' like 'On their latest cleanliness inspections the campuses average level %',
  'and hears the levels when asking how clean the campuses are');
commit;

reset role;
select t_ok((select count(*) from cleanliness_inspections where org_id = :'box' and client_ref = 'demo-test-1') = 1
        and not exists (select 1 from cleanliness_inspections where client_ref in ('demo-test-2', 'demo-test-3')),
  'One walk was recorded, in the supervisor''s own sandbox; the technician''s and the superintendent''s were not');
select t_ok(exists (select 1 from audit_log where outcome = 'Denied' and action = 'facilities.cleanliness.inspect'),
  'and the technician''s refusal is in the audit log');

-- 6. On the phone (0274): Cleanliness is on the Areas list of the people who may read it, and no one else's
set role authenticated;
select start_demo('wo_supervisor') as s6 \gset
select t_ok(exists (select 1 from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
                     where s ->> 'stack' = 'work_orders' and s ->> 'screen' = 'Cleanliness'),
  'The Custodial Supervisor has Cleanliness on the phone');
select start_demo('wo_tech') as s7 \gset
select t_ok(not exists (select 1 from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
                         where s ->> 'screen' = 'Cleanliness'),
  'A maintenance technician does not');
reset role;
