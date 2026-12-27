-- Elevate appraisal steps on the phone, on the demo district: the to-dos the app opens natively (agreeing a goal,
-- recording a conference, finishing and sharing a visit's feedback, rating a dimension, the employee's answer and
-- second appraisal) run Elevate's own functions as the people the demo gives them to, and nobody else may. No
-- migration: the app calls elevate_evaluation, elevate_my, elevate_observation and Elevate's own functions (0191).
-- Run: core/tests/run.sh stacks/elevate/tests/elevate_native_demo.test.sql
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
insert into auth.users (id, is_anonymous) select md5('en' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('en' || key)::uuid, key from demo_personas where person is not null;
create function en_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('en' || p_persona)::uuid::text, false) $$;
create function en_keys(p_like text) returns text[] language sql as $$
  select coalesce(array_agg(i ->> 'key' order by i ->> 'key'), '{}') from jsonb_array_elements(my_work() -> 'items') i
   where i ->> 'source' = 'elevate.appraisal' and i ->> 'key' like p_like $$;
grant execute on function en_as(text), en_keys(text) to authenticated;
-- The post-conference is due a number of working days after the visit, and a school break stops that count. The visit moves
-- three weeks back, so it is overdue whatever day this runs.
update elv_observations set started_at = started_at - interval '21 days' where id = 'e1e00000-0000-0000-0000-0000000000a1';
set role authenticated;

-- ===== The appraiser =====
select en_as('elevate_principal');
select t_ok(cardinality(en_keys('e1e00000-0000-0000-0000-0000000000e1:Post-conference%')) = 1, 'The overdue post-conference waits on the appraiser');
select t_ok(cardinality(en_keys('e1e00000-0000-0000-0000-0000000000a3:feedback')) = 1, 'A visit''s draft feedback waits on its observer');
select split_part((en_keys('%:conference'))[1], ':', 1) as conf \gset
select t_ok(:'conf' <> '' and exists (select 1 from jsonb_array_elements(elevate_evaluation('e1e00000-0000-0000-0000-0000000000e1') -> 'conferences') c
                                        where c ->> 'id' = :'conf' and c ->> 'held_at' is null), 'A scheduled conference waits to be recorded');
select t_ok(elevate_evaluation('e1e00000-0000-0000-0000-0000000000e1') ->> 'role' = 'appraiser', 'The appraisal opens for its appraiser');

select g ->> 'id' as draft_goal from jsonb_array_elements(elevate_evaluation('e1e00000-0000-0000-0000-0000000000e1') -> 'goals') g where g ->> 'status' = 'Draft' limit 1 \gset
select t_ok((elevate_goal_save((:'draft_goal')::uuid, '{"status": "Agreed"}') ->> 'allowed')::boolean, 'The appraiser agrees a draft goal');
select t_ok(exists (select 1 from jsonb_array_elements(elevate_evaluation('e1e00000-0000-0000-0000-0000000000e1') -> 'goals') g
                     where g ->> 'id' = :'draft_goal' and g ->> 'status' = 'Agreed'), 'The goal reads as agreed');

select t_ok(not (elevate_conference_save((:'conf')::uuid, jsonb_build_object('held_at', now() + interval '1 day')) ->> 'allowed')::boolean,
            'A conference is not recorded as held in the future');
select t_ok((elevate_conference_save((:'conf')::uuid, jsonb_build_object('held_at', now(), 'notes', 'Talked through the exit tickets. (demo)')) ->> 'allowed')::boolean,
            'The appraiser records the conference as held');
select t_ok(cardinality(en_keys(:'conf' || ':conference')) = 0, 'Once held, the conference is off the list');

select t_ok((elevate_observation_save('e1e00000-0000-0000-0000-0000000000a3', '{"feedback": {"working": "Students named the parts aloud before writing them. (demo)"}}') ->> 'allowed')::boolean,
            'The observer finishes the feedback from the phone');
select t_ok((elevate_observation_share('e1e00000-0000-0000-0000-0000000000a3') ->> 'allowed')::boolean, 'The observer shares it');
select t_ok(cardinality(en_keys('e1e00000-0000-0000-0000-0000000000a3:feedback')) = 0, 'Once shared, the visit is off the list');
select t_ok(not (elevate_observation_save('e1e00000-0000-0000-0000-0000000000a3', '{"feedback": {"working": "Changed after sharing."}}') ->> 'allowed')::boolean,
            'A shared visit is not edited');

select t_ok(elevate_rate('e1e00000-0000-0000-0000-0000000000e1', '1.1', 3, 'A reason long enough to be read.') ->> 'reason' like 'No appraisal evidence%',
            'A dimension with no evidence is not rated');
select t_ok(not (elevate_rate('e1e00000-0000-0000-0000-0000000000e1', '1.2', 3, 'Too short') ->> 'allowed')::boolean, 'A rating needs its reason');
select t_ok((elevate_rate('e1e00000-0000-0000-0000-0000000000e1', '1.2', 3, 'Six practice sheets checked at the door and acted on. (demo)') ->> 'allowed')::boolean,
            'The appraiser rates a dimension with its reason');
select t_ok(elevate_summative_share('e1e00000-0000-0000-0000-0000000000e1') ->> 'reason' like 'Not every dimension%', 'The summative waits for every rating');

-- ===== The employee =====
select en_as('elevate_teacher');
select t_ok(cardinality(en_keys('step:%')) >= 1, 'The employee''s own step is on the list');
select t_ok(elevate_my() -> 'appraisals' @> '[{"id": "e1e00000-0000-0000-0000-0000000000e1", "current": true}]', 'The employee''s current appraisal is found');
select t_ok(elevate_evaluation('e1e00000-0000-0000-0000-0000000000e1') ->> 'role' = 'employee', 'It opens for the employee');
select t_ok((elevate_respond('{"observation": "e1e00000-0000-0000-0000-0000000000a3", "body": "Thank you. I will try naming aloud in math too. (demo)"}') ->> 'allowed')::boolean,
            'The employee answers the visit just shared');
select t_ok((elevate_second_request('e1e00000-0000-0000-0000-0000000000e1', 'e1e00000-0000-0000-0000-0000000000a1', 'I disagree with the rating of 2.2. (demo)') ->> 'allowed')::boolean,
            'The employee asks for a second appraisal of the formal observation');
select t_ok(elevate_acknowledge('e1e00000-0000-0000-0000-0000000000e1') ->> 'reason' like 'There is no shared summative%', 'There is no summative to acknowledge yet');
select (elevate_goal_save(null, '{"evaluation": "e1e00000-0000-0000-0000-0000000000e1", "kind": "Professional growth", "statement": "Name the strategy aloud in every lesson. (demo)"}') ->> 'id') as goal \gset
select t_ok(:'goal' <> '', 'The employee writes a goal');
select t_ok(not (elevate_goal_save(:'goal', '{"status": "Agreed"}') ->> 'allowed')::boolean, 'The employee does not agree their own goal');
select t_ok(not (elevate_rate('e1e00000-0000-0000-0000-0000000000e1', '1.2', 5, 'I rate myself distinguished here. (demo)') ->> 'allowed')::boolean, 'The employee does not rate');

-- ===== Someone else =====
select en_as('elevate_appraiser');
select t_ok(not coalesce((elevate_evaluation('e1e00000-0000-0000-0000-0000000000e1') ->> 'allowed')::boolean, false), 'Another appraiser does not open it');
select t_ok(not (elevate_conference_save(null, '{"evaluation": "e1e00000-0000-0000-0000-0000000000e1", "kind": "Mid-year", "scheduled_at": "2027-01-20T15:00:00Z"}') ->> 'allowed')::boolean,
            'Another appraiser does not schedule its conferences');
