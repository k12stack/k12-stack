-- Safety and Security on the phone, first part (0275), on the demo district: who gets the Safety screens, the door walk
-- and the re-check as to-dos for the principal whose campus owes them, and both leave the list once done through the
-- stack's own functions.
-- Run: core/tests/run.sh stacks/safety/tests/safety_app_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_safety.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('sa' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('sa' || key)::uuid, key from demo_personas where person is not null;
create function sa_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('sa' || p_persona)::uuid::text, false) $$;
create function sa_keys() returns text[] language sql as $$
  select coalesce(array_agg(i ->> 'key' order by i ->> 'key'), '{}') from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = 'safety.doors' $$;
create function sa_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen'), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s where s ->> 'stack' = 'safety' $$;
select location as rbe from org_units where org_id = 'a0000000-0000-0000-0000-000000000001' and id = 'campus_rbe' \gset
select _ss_today() as td \gset
set role authenticated;

-- ===== Who gets Safety on the phone =====
select sa_as('hr_employee');
select t_ok(not ('Today' = any (sa_screens())) and not ('Doors' = any (sa_screens())), 'A teacher gets no Safety Today and no door walk');
select t_ok(('Report a problem' = any (sa_screens())) = (ss_report_options() is not null), 'and reporting a door or lock follows the district''s rule for who may report');
select t_ok(cardinality(sa_keys()) = 0, 'and nothing of Safety on their list');

select sa_as('safety_director');
select t_ok('Today' = any (sa_screens()), 'The Director of Safety gets Safety Today');
select t_ok(not exists (select 1 from unnest(sa_keys()) k where k like 'ss-doors:%'), 'The weekly walk is the campus''s duty, so it is not on the director''s list');

-- ===== The principal's campus owes this week's walk and a re-check =====
select sa_as('safety_principal');
select t_ok(sa_screens() @> array['Doors', 'Today'], 'The principal gets Safety Today and the door walk');
select t_ok(('ss-doors:' || :'rbe') = any (sa_keys()), 'This week''s walk at Riverbend is on the principal''s list');
select t_ok((select count(*) from unnest(sa_keys()) k where k like 'ss-recheck:%') = 1, 'and the fixed door waiting for the re-check');

-- The walk: every exterior door in use, all closed, latched and locked.
select ss_door_walk(:'rbe') as walk \gset
select ss_record_inspection(:'rbe', 'Weekly exterior doors', :'td'::date, true,
  (select jsonb_agg(jsonb_build_object('door', d ->> 'id', 'ok', true)) from jsonb_array_elements(:'walk'::jsonb -> 'doors') d)) as rec \gset
select t_ok(t_allowed(:'rec'::jsonb) and (:'rec'::jsonb ->> 'failed')::int = 0, 'Recording the walk runs the stack''s own function');
select t_ok(not (('ss-doors:' || :'rbe') = any (sa_keys())), 'and the walk leaves the list');

-- The re-check passes and the report closes.
select split_part(k, ':', 2) as def from unnest(sa_keys()) k where k like 'ss-recheck:%' \gset
select t_ok(t_allowed(ss_recheck_deficiency(:'def'::uuid, true, 'Locks and latches (sample).')), 'The re-check runs the stack''s own function');
select t_ok(not exists (select 1 from unnest(sa_keys()) k where k like 'ss-recheck:%'), 'and it leaves the list');
reset role;
