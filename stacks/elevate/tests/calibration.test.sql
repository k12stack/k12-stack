-- Elevate Stack, phase 9 (0195): calibration sets rated by an authorized expert and opened by someone else; an
-- appraiser's attempt set beside the expert's for that appraiser alone; the office sees only how a big enough group did;
-- trends over years by level, for groups at or above the district's setting.
-- Run: core/tests/run.sh stacks/elevate/tests/calibration.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000b1'
\set TCH '00000000-0000-0000-0000-0000000000b2'
\set TC2 '00000000-0000-0000-0000-0000000000b3'
\set OUT '00000000-0000-0000-0000-0000000000b6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'TC2'), (:'OUT');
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


set role authenticated;
select pg_temp.as_user(:'SPC');
select elevate_framework_adopt('ttess') ->> 'id' as fw \gset
select elevate_framework_save(:'fw', '{"effective_from":"2016-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2016-06-14 item 9"}') is not null as ok \gset
select elevate_appraiser_save(jsonb_build_object('person', :'PRN', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)) is not null as ok \gset
select elevate_appraiser_save(jsonb_build_object('person', :'TC2', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)) is not null as ok \gset
select pg_temp.as_user(:'DIR');
select elevate_framework_approve(:'fw') is not null as ok \gset

-- ===== a set =====
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(elevate_calibration_save(null, jsonb_build_object('framework', :'fw', 'name', 'Grade 4 fractions lesson', 'description', 'A 20-minute recorded lesson (synthetic).', 'codes', '["2.4","9.9"]'::jsonb)))
        and not t_allowed(elevate_calibration_save(null, jsonb_build_object('framework', :'fw', 'name', 'Grade 4 fractions lesson', 'description', 'A 20-minute recorded lesson (synthetic).', 'codes', '["2.4"]'::jsonb, 'expert', :'TCH'))),
            'A set asks about dimensions of the framework, and its expert holds a current authorization');
select elevate_calibration_save(null, jsonb_build_object('framework', :'fw', 'name', 'Grade 4 fractions lesson', 'description', 'A 20-minute recorded lesson (synthetic).', 'url', 'https://video.district.example/lesson-12',
  'codes', '["2.4","2.5"]'::jsonb, 'expert', :'PRN')) ->> 'id' as cs \gset
select pg_temp.as_user(:'DIR');
select t_ok(elevate_calibration_open(:'cs') ->> 'reason' like '%not rated it yet%', 'A set is not opened before the expert rates it');
select pg_temp.as_user(:'PRN');
select t_ok(not t_allowed(elevate_calibration_expert(:'cs', '{"2.4":3,"2.5":4}', '{"2.4":"Short.","2.5":"Students explained regrouping in their own words."}')), 'The expert gives a reason for each rating');
select t_ok(t_allowed(elevate_calibration_expert(:'cs', '{"2.4":3,"2.5":4}', '{"2.4":"Questions were mostly recall; two asked students to justify.","2.5":"Students explained regrouping in their own words."}')), 'Paz, the expert, rates the set');
select pg_temp.as_user(:'SPC');
select t_ok(elevate_calibration_open(:'cs') ->> 'reason' is not null, 'The person who built it does not open it');
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(elevate_calibration_open(:'cs')), 'The Director opens it');

-- ===== an attempt =====
select pg_temp.as_user(:'PRN');
select t_ok(not t_allowed(elevate_calibration_attempt(:'cs', '{"2.4":3,"2.5":4}')), 'The expert does not take her own set');
select pg_temp.as_user(:'TC2');
select t_ok(not t_allowed(elevate_calibration_attempt(:'cs', '{"2.4":3}')) and t_allowed(elevate_calibration_attempt(:'cs', '{"2.4":3,"2.5":2}')), 'Ted, an appraiser, rates every dimension the set asks about');
select t_ok((select bool_and(case x ->> 'code' when '2.4' then x ->> 'apart' = 'Same level' else x ->> 'apart' = 'Further apart' and x ->> 'why' like 'Students explained%' end)
               from (select jsonb_array_elements(s -> 'my_last') x from jsonb_array_elements(elevate_calibration() -> 'sets') s) q),
            'Ted sees his attempt beside the expert''s, with her reason, as same level or how far apart');
select pg_temp.as_user(:'SPC');
select t_ok((select s -> 'group' = 'null'::jsonb and (s ->> 'people_tried') = '1' and s -> 'my_last' = 'null'::jsonb from jsonb_array_elements(elevate_calibration() -> 'sets') s),
            'The office sees how many tried, and nothing of how one person did');
reset role;
update settings set value = '3' where key = 'elevate_min_group';
set role authenticated;
select elevate_calibration_attempt(:'cs', '{"2.4":2,"2.5":5}') is not null as ok \gset
select pg_temp.as_user(:'DIR');
select elevate_calibration_attempt(:'cs', '{"2.4":3,"2.5":4}') is not null as ok \gset
select pg_temp.as_user(:'SPC');
select t_ok((select (s -> 'group' -> 0 ->> 'same') = '2' and (s -> 'group' -> 0 ->> 'one_apart') = '1' and (s -> 'group' -> 1 ->> 'further') = '1' from jsonb_array_elements(elevate_calibration() -> 'sets') s),
            'At or above the district''s smallest group, the office sees how the group did, dimension by dimension');
reset role;
select t_ok(not exists (select 1 from information_schema.columns where table_name like 'elv_calibration%' and column_name ~ '(score|percent|rank$|agreement)'), 'No calibration table stores a score or an agreement figure');
set role authenticated;
select pg_temp.as_user(:'TCH');
select t_ok(elevate_calibration() is null, 'A teacher who appraises no one is not shown calibration');

-- ===== trends over years =====
select pg_temp.as_user(:'SPC');
select t_ok(jsonb_array_length(elevate_trends() -> 'series') = 0 and (elevate_trends() ->> 'says') like '%No total, average or ranking%', 'With no shared summative there is nothing to show');
reset role;
update settings set value = '5' where key = 'elevate_min_group';
select t_ok(not exists (select 1 from pg_proc p where p.proname = 'elevate_trends' and pg_get_functiondef(p.oid) ~* '\m(avg|rank\(|percent_rank|ntile)\M'), 'Trends compute no average and no ranking');
