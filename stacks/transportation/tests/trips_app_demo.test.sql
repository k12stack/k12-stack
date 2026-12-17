-- Trips on the phone (0252), on the demo district: "Where do my trips stand" says, for each trip a person can see, the
-- step it is on and who may take it; Decide opens the trip's own card when the step is the asker's; Nudge asks the
-- nearest owners inside K12 Stack only, once a day, with no email; and nothing names a rider.
-- Run: core/tests/run.sh stacks/transportation/tests/trips_app_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('ta' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('ta' || key)::uuid, key from demo_personas where person is not null;
create function ta_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('ta' || p_persona)::uuid::text, false) $$;
create function ta_ans() returns jsonb language sql as $$
  select answer_step('transportation.my_trips', 'answer', '{"facts":{}}') -> 'answer' $$;
create function ta_step(p_ref text) returns jsonb language sql as $$
  select s from jsonb_array_elements(ta_ans() -> 'steps') s where s ->> 'ref' = p_ref limit 1 $$;
create function ta_name(p_persona text) returns text language sql as $$
  select p.full_name from demo_personas d join people p on p.id = d.person where d.key = p_persona $$;
set role authenticated;

-- ===== Who is on first =====
select ta_as('campus_teacher');
select t_ok(jsonb_array_length(ta_ans() -> 'steps') = 3, 'The teacher sees the three trips they asked for');
select t_ok((select bool_and(not s ? 'ids' and not s ? 'code') from jsonb_array_elements(ta_ans() -> 'steps') s),
  'People ids and step codes stay on the server');
select t_ok(ta_step('TRIP-2') ->> 'who' like ta_name('campus_principal') || '%' and not (ta_step('TRIP-2') ->> 'mine')::boolean
            and ta_step('TRIP-2') -> 'decide' = 'null'::jsonb and ta_step('TRIP-2') -> 'nudge' ->> 'ref' = 'TRIP-2',
  'The robotics trip waits on the principal, who is named first, and the teacher can nudge');
select t_ok(ta_step('TRIP-3') ->> 'step' like 'Transportation puts a bus and a driver on the trip to %'
            and ta_step('TRIP-3') -> 'nudge' ->> 'ref' = 'TRIP-3',
  'The nature center trip waits on Transportation to find a bus');
select t_ok(ta_step('TRIP-1') ->> 'tone' = 'ok' and ta_step('TRIP-1') -> 'nudge' = 'null'::jsonb,
  'An approved trip shows done, with nothing to nudge');
select t_ok(ta_ans() ->> 'say' like (ta_ans() -> 'steps' -> 0 ->> 'title') || ': ' || (ta_ans() -> 'steps' -> 0 ->> 'step') || ' Waiting on %',
  'The sentence leads with who is on first, so Siri says it too');

select ta_as('campus_principal');
select t_ok((ta_step('TRIP-2') ->> 'mine')::boolean and ta_step('TRIP-2') ->> 'who' = 'You'
            and ta_step('TRIP-2') -> 'decide' ->> 'source' = 'transportation.trips'
            and ta_step('TRIP-2') -> 'decide' ->> 'key' = 'tr-trip:TRIP-2:approve'
            and ta_step('TRIP-2') -> 'nudge' = 'null'::jsonb,
  'For the principal the step is theirs, and Decide opens the trip''s approval card');
select t_ok(ta_ans() ->> 'say' like 'The next step is yours: %', 'and the sentence says so first');

select ta_as('transportation_director');
select t_ok(ta_step('TRIP-3') -> 'decide' ->> 'key' = 'tr-trip:TRIP-3:schedule',
  'For the Transportation director, the unseated trip is theirs to schedule');

-- ===== Nudge: inside K12 Stack only =====
select ta_as('campus_teacher');
select t_ok(nudge_step('transportation.trip', 'TRIP-2') ->> 'say' = format('I asked %s. It is on their list and their phone.', ta_name('campus_principal')),
  'Nudging the robotics trip asks the principal only, not the chiefs who may also approve');
select t_ok(nudge_step('transportation.trip', 'TRIP-2') ->> 'say' = format('%s was already asked today.', ta_name('campus_principal')),
  'and asking again the same day sends nothing more');
select t_ok((nudge_step('transportation.trip', 'TRIP-3') -> 'asked') ? ta_name('transportation_director'),
  'Nudging the nature center trip asks Transportation');
select t_ok(not t_allowed(nudge_step('transportation.trip', 'TRIP-1')), 'An approved trip can''t be nudged');
select t_ok(not t_allowed(nudge_step('transportation.trip', 'TRIP-404')), 'A trip that isn''t there can''t be nudged');
select ta_as('campus_principal');
select t_ok(not t_allowed(nudge_step('transportation.trip', 'TRIP-2')), 'Nobody nudges a step that is their own');
reset role;
select t_ok((select count(*) from notifications n join demo_personas d on d.person = n.person
              where d.key = 'campus_principal' and n.topic = 'transportation.trip_nudge') = 1,
  'The principal got one notice');
select t_ok(not exists (select 1 from notifications n join people p on p.id = n.person
                         where n.topic = 'transportation.trip_nudge' and p.title ~* 'superintendent|chief' and n.body like '%Robotics%'),
  'No chief was asked about the robotics trip');
select t_ok(not exists (select 1 from notifications where topic = 'transportation.trip_nudge' and 'email' = any(channels)),
  'No email goes out for a nudge');
select t_ok((select count(*) from audit_log where action = 'transportation.trip.nudge') >= 2, 'Each nudge is in the audit log');
set role authenticated;

-- ===== Decide: the principal approves =====
select ta_as('campus_teacher');
select t_ok(not t_allowed(tr_decide_trip('TRIP-2', true, null)), 'The teacher can''t approve their own trip');
select ta_as('campus_principal');
select t_ok(t_allowed(tr_decide_trip('TRIP-2', true, null)), 'The principal approves the robotics trip');
select ta_as('campus_teacher');
select t_ok(ta_step('TRIP-2') ->> 'tone' = 'ok' and ta_step('TRIP-2') -> 'nudge' = 'null'::jsonb,
  'Now the teacher sees it approved, with nothing left to nudge');

-- ===== Contractor pay still nudges =====
select ta_as('pm_director');
select t_ok(nudge_step('capital.contractor_pay', 'nope') ? 'allowed', 'Contractor pay nudges still go through');
select t_ok(not t_allowed(nudge_step('anything.else', 'x')), 'Only listed sources can be nudged');
reset role;
