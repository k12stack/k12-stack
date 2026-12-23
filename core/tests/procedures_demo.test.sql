-- How to do a job safely (migration 0277), on the demo district: the district's own procedures, safety reminders
-- first, for Maintenance and Technology staff only, each reading only their own department's.
-- Run from the repo root, on a database with 0277 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/procedures_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_procedures.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('wp' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('wp' || key)::uuid, key from demo_personas where person is not null;
create function wp_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('wp' || p_persona)::uuid::text, false) $$;
create function wp_offered(p_key text) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(my_answers() -> 'items') x where x ->> 'key' = p_key) $$;
create function wp_ask(p_facts jsonb default '{}') returns jsonb language sql as $$
  select answer_step('facilities.procedure', 'answer', jsonb_build_object('facts', p_facts)) -> 'answer' $$;
create function wp_choices() returns text[] language sql as $$
  select array(select x ->> 'label' from jsonb_array_elements(answer_step('facilities.procedure', 'choices', '{"fact":"procedure"}') -> 'answer') x order by 1) $$;
grant execute on function wp_as(text), wp_offered(text), wp_ask(jsonb), wp_choices() to authenticated;

select t_ok((select count(*) from work_procedures where sample) = 5, 'Five sample procedures are loaded');
set role authenticated;

-- ===================================================================== A Maintenance technician
select wp_as('wo_tech');
select t_ok(wp_offered('facilities.procedure'), 'A Maintenance technician is offered how to do a job safely');
select t_ok(wp_choices() = array['Reset a tripped breaker', 'Roof access', 'Rooftop unit not cooling'],
            'and picks from Maintenance''s procedures only');
select t_ok(wp_ask('{"procedure":"working on the roof at Riverbend"}') ->> 'say' like
              'Roof access. Safety first: Walk slowly, because roofs can be slick.%Lock the roof hatch as you leave. Then: Check the weather first%',
            'A roof job is read with the safety reminders first, ending with locking the hatch');
select t_ok((select array_agg(x ->> 'label') from jsonb_array_elements(wp_ask('{"procedure":"roof"}') -> 'rows') x)
              = array['Safety', 'Safety', 'Safety', 'Safety', 'Step 1', 'Step 2', 'Step 3', 'Step 4'],
            'with four safety rows and the steps, eight rows at most');
select t_ok(wp_ask('{"procedure":"the RTU on the gym is not cooling"}') ->> 'say' like 'Rooftop unit not cooling. Safety first: Lock out and tag out%',
            'An RTU that is not cooling starts with lockout and tagout');
select t_ok(wp_ask('{}') -> 'missing' = '["procedure"]', 'With no job named, it asks which job');
select t_ok(wp_ask('{"procedure":"projector"}') ->> 'say' like 'Your district has no procedure for that yet.%I have: Reset a tripped breaker, Roof access and Rooftop unit not cooling.',
            'A Technology procedure is not read to Maintenance; it says what there is');

-- ===================================================================== An IT technician
select wp_as('it_tech');
select t_ok(wp_choices() = array['Projector or display not showing', 'Work in a network closet'], 'An IT technician picks from Technology''s procedures only');
select t_ok(wp_ask('{"procedure":"the projector in room 12 has no picture"}') ->> 'say' like 'Projector or display not showing. Safety first: Use a stepladder%',
            'A projector job starts with using a stepladder');
select t_ok(wp_ask('{"procedure":"roof hatch"}') ->> 'say' like 'Your district has no procedure for that yet.%', 'and is not read Maintenance''s roof procedure');

-- ===================================================================== Someone else
select wp_as('campus_teacher');
select t_ok(not wp_offered('facilities.procedure') and wp_ask('{"procedure":"roof"}') is null, 'A teacher is not offered procedures, and asking is refused');
select wp_as('wo_tech');
select t_ok((select count(*) from work_procedures) = 0, 'No one reads the table directly, not even a technician; only the answer does, as the person');
reset role;
