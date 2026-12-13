-- Each person's Elevate home and menu, by the part they play (0202).
-- Run: core/tests/run.sh stacks/elevate/tests/role_home.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
\set CCH '00000000-0000-0000-0000-0000000000c1'
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000b1'
\set TCH '00000000-0000-0000-0000-0000000000b2'
\set TC2 '00000000-0000-0000-0000-0000000000b3'
\set OUT '00000000-0000-0000-0000-0000000000b6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'TC2'), (:'OUT'), (:'CCH');
-- My work (0208) asks a stack's to-do provider only where the district has the stack turned on
insert into org_stacks (org_id, stack_id) values (current_org(), 'elevate') on conflict do nothing;
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dee Marsh', 'Director of Educator Effectiveness', 3, 'dee@district.example'), (:'SPC', :'SPC', 'Sy Boone', 'Appraisal Specialist', 2, 'sy@district.example'),
  (:'PRN', :'PRN', 'Paz Ruiz', 'Principal', 3, 'paz@district.example'), (:'TCH', :'TCH', 'Tia Cole', 'Teacher, grade 4', 1, 'tia@district.example'),
  (:'TC2', :'TC2', 'Ted Shaw', 'Teacher, grade 5', 1, 'ted@district.example'), (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'supt', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'educator_effectiveness', 'Director'), (:'SPC', 'educator_effectiveness', 'Specialist'),
  (:'PRN', 'campus_t', 'Director'), (:'TCH', 'campus_t', 'Clerk'), (:'TC2', 'campus_t', 'Clerk');
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;

-- ===== set up: one T-TESS appraisal taken to a shared summative =====
set role authenticated;
select pg_temp.as_user(:'SPC');
select elevate_framework_adopt('ttess') ->> 'id' as fw \gset
select elevate_framework_save(:'fw', '{"effective_from":"2016-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2016-06-14 item 9"}') is not null as ok \gset
select elevate_cycle_save(null, jsonb_build_object('name', 'This year', 'starts', current_date - 120, 'ends', current_date + 200)) ->> 'id' as cy \gset
select elevate_appraiser_save(jsonb_build_object('person', :'PRN', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)) is not null as ok \gset
select elevate_measure_save(null, jsonb_build_object('name', 'Grade-level unit assessments (synthetic)', 'kind', 'District assessment', 'method', 'Pre-test and post-test on each unit; growth is the change between them.',
  'expected', 'A gain of at least one band between pre-test and post-test.', 'source', 'District assessment platform export')) ->> 'id' as gm \gset
select pg_temp.as_user(:'DIR');
select elevate_framework_approve(:'fw') is not null as ok \gset
select elevate_measure_approve(:'gm') is not null as ok \gset
select pg_temp.as_user(:'SPC');
select elevate_assign(:'cy', :'TCH', :'PRN', :'fw') ->> 'id' as e1 \gset
select elevate_orientation_record(:'TCH', 'T-TESS', current_date - 30) is not null as ok \gset
select pg_temp.as_user(:'PRN');
select elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '3 hours', 'minutes', 50)) ->> 'id' as o1 \gset
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Students explained their strategies to a partner before sharing with the class.',
  'codes', '["1.1","1.2","1.3","1.4","2.1","2.2","2.3","2.4","2.5","3.1","3.2","3.3","4.1","4.2","4.3","4.4"]'::jsonb)) is not null as ok \gset
select elevate_observation_save(:'o1', jsonb_build_object('feedback', jsonb_build_object('observed',
  'Students planned a fair test in pairs and named the variable they would change. The teacher asked each pair to justify its prediction before starting.'))) is not null as ok \gset
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Pairs recorded results in a shared table and compared them aloud.')) ->> 'id' as v2 \gset

reset role;
insert into people (id, auth_user_id, full_name, title, level, email) values (:'CCH', :'CCH', 'Cy Hale', 'Instructional Coach', 2, 'cy@district.example');
set role authenticated;
select pg_temp.as_user(:'SPC');
select elevate_coach_assign(:'CCH', :'TC2', current_date - 10, null, 'Small-group reading') is not null as ok \gset

-- ===== who plays which part =====
select pg_temp.as_user(:'TCH');
select t_ok(elevate_roles() = '["employee"]'::jsonb, 'Tia is being appraised, and nothing else');
select t_ok(elevate_home() ? 'employee' and not (elevate_home() ?| array['appraiser', 'coach', 'lead', 'office', 'instruction']), 'Her home has her own section only');
select t_ok((elevate_home() -> 'employee' -> 'evaluation' ->> 'id') = :'e1' and jsonb_typeof(elevate_home() -> 'employee' -> 'steps') = 'array', 'It leads with her appraisal and her own steps');
select t_ok((select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'elevate.appraisal' and x ->> 'link' = '#/elevate/my-appraisal')
              = jsonb_array_length(elevate_home() -> 'employee' -> 'steps') + case when elevate_home() -> 'employee' ->> 'to_acknowledge' is null then 0 else 1 end
        and not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'elevate.appraisal' and x ->> 'link' <> '#/elevate/my-appraisal'),
            'My work in the App holds her own steps and nobody else''s');
select pg_temp.as_user(:'PRN');
select t_ok(elevate_roles() @> '["appraiser", "lead"]'::jsonb and not elevate_roles() ? 'office', 'Paz appraises and leads the campus');
select t_ok(jsonb_array_length(elevate_home() -> 'appraiser' -> 'queue') >= 1 and (elevate_home() -> 'appraiser' ->> 'drafts')::int = 1,
            'Her queue has what needs her, and counts her draft visit');
select t_ok((elevate_home() -> 'lead' ->> 'total')::int = 1 and (elevate_home() -> 'lead' -> 'by_appraiser' -> 0 ->> 'mine')::boolean, 'As campus leader she sees the campus''s appraisals by appraiser, in counts');
select t_ok(elevate_home()::text not like '%fair test%', 'No visit content is on the home screen');
-- My work in the App (0225) holds the same queue, row for row: the step, the person and the day
select t_ok((select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'elevate.appraisal' and x ->> 'link' = '#/elevate/command-center')
              = jsonb_array_length(elevate_home() -> 'appraiser' -> 'queue')
        and (select bool_and(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x
                                      where x ->> 'source' = 'elevate.appraisal' and x ->> 'title' = q ->> 'what' and x ->> 'detail' = (q ->> 'employee') || ' · ' || (q ->> 'status')
                                        and x ->> 'due' is not distinct from left(q ->> 'due', 10)))
               from jsonb_array_elements(elevate_home() -> 'appraiser' -> 'queue') q),
            'My work holds her queue as the stack lists it, each row opening the Command center');
select t_ok((select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'elevate.appraisal' and (x ->> 'title' like '%fair test%' or x ->> 'detail' like '%fair test%')) = 0,
            'and no visit content');
select pg_temp.as_user(:'CCH');
select t_ok(elevate_roles() = '["coach"]'::jsonb and (elevate_home() -> 'coach' -> 'teachers' -> 0 ->> 'employee') = 'Ted Shaw', 'Cy coaches Ted, and that is all his home shows');
select t_ok(not (elevate_home() -> 'coach')::text ~ '(evaluation|rating|appraiser|due)', 'A coach sees no appraisal, rating, appraiser or deadline');
select t_ok(t_allowed(my_work()) and not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'elevate.appraisal'), 'and no appraisal step is on his work');
select pg_temp.as_user(:'DIR');
select t_ok(elevate_roles() = '["office"]'::jsonb and (elevate_home() -> 'office' ->> 'total')::int = 1 and (elevate_home() -> 'office' ->> 'coaching')::int = 1, 'The office sees the cycle in counts');
select t_ok(elevate_home()::text not like '%fair test%' and not (elevate_home() ? 'appraiser'), 'The office sees no content and no queue of its own');
select pg_temp.as_user(:'OUT');
select t_ok(elevate_roles() = '[]'::jsonb and (elevate_home() ->> 'allowed')::boolean, 'Someone with no part gets an empty home, not an error');
reset role;
select t_ok(not has_function_privilege('anon', 'elevate_home()', 'execute') and not has_function_privilege('authenticated', '_elv_open_steps(uuid, text)', 'execute'), 'Nothing here is open without signing in, and the helper is not callable from a browser');
