-- Elevate Stack, phase 6 (0192): student growth. A catalog of measures approved by a second person; results as counts on
-- an appraisal, never a student; student performance rated by the appraiser beside them, in the terms of 19 TAC 150.1002(g).
-- Run: core/tests/run.sh stacks/elevate/tests/student_growth.test.sql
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
select elevate_cycle_save(null, jsonb_build_object('name', 'This year', 'starts', current_date - 120, 'ends', current_date + 200)) ->> 'id' as cy \gset
select elevate_appraiser_save(jsonb_build_object('person', :'PRN', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)) is not null as ok \gset
select pg_temp.as_user(:'DIR');
select elevate_framework_approve(:'fw') is not null as ok \gset
select pg_temp.as_user(:'SPC');
select elevate_assign(:'cy', :'TCH', :'PRN', :'fw') ->> 'id' as e1 \gset

-- ===== the catalog =====
select t_ok(not t_allowed(elevate_measure_save(null, jsonb_build_object('name', 'Unit tests', 'kind', 'District assessment', 'method', 'short', 'expected', 'A gain of one band.', 'source', 'Platform')))
        and not t_allowed(elevate_measure_save(null, jsonb_build_object('name', 'Unit tests', 'kind', 'A guess', 'method', 'Pre-test and post-test on each unit; growth is the change.', 'expected', 'A gain of one band.', 'source', 'Platform'))),
            'A measure says how growth is determined, and is one of the kinds the district uses');
select elevate_measure_save(null, jsonb_build_object('name', 'Grade-level unit assessments (synthetic)', 'kind', 'District assessment', 'method', 'Pre-test and post-test on each unit; growth is the change between them.',
  'expected', 'A gain of at least one band between pre-test and post-test.', 'source', 'District assessment platform export', 'applies_to', 'Grades 3 to 5, mathematics')) ->> 'id' as gm \gset
select t_ok(elevate_measure_approve(:'gm') ->> 'reason' is not null, 'The author does not approve her own measure');
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(elevate_measure_approve(:'gm')), 'The Director approves it');
reset role;
do $$ begin
  begin update elv_growth_measures set method = 'Changed after approval, quietly.'; raise exception 'an approved measure was edited';
  exception when check_violation then null; end;
end $$;
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(elevate_measure_save(:'gm', '{"name":"Renamed"}')), 'An approved measure is retired and redrafted, never edited');
select pg_temp.as_user(:'TCH');
select t_ok(not t_allowed(elevate_measure_save(null, '{"name":"Mine"}')) and (elevate_growth() is null), 'A teacher neither drafts measures nor reads the catalog screen');

-- ===== results: counts, never a student =====
select t_ok(not t_allowed(elevate_growth_result(jsonb_build_object('evaluation', :'e1', 'measure', :'gm', 'students', 20, 'met', 12, 'period', 'Fall'))), 'A teacher does not enter her own results');
select pg_temp.as_user(:'PRN');
select t_ok(not t_allowed(elevate_growth_result(jsonb_build_object('evaluation', :'e1', 'measure', :'gm', 'students', 20, 'met', 21, 'period', 'Fall')))
        and not t_allowed(elevate_growth_result(jsonb_build_object('evaluation', :'e1', 'measure', :'gm', 'students', 0, 'met', 0, 'period', 'Fall'))),
            'A result is two counts: students, and students who met expected growth, no more than all of them');
select elevate_growth_result(jsonb_build_object('evaluation', :'e1', 'measure', :'gm', 'students', 8, 'met', 5, 'period', 'Fall units 1 to 3')) ->> 'id' as r1 \gset
select t_ok((elevate_evaluation(:'e1') -> 'growth' -> 'results' -> 0 ->> 'small')::boolean, 'A result for fewer students than the district''s setting carries a caution');
select elevate_growth_result(jsonb_build_object('supersedes', :'r1', 'students', 22, 'met', 15, 'period', 'Fall units 1 to 3', 'note', 'The first entry counted one section only.')) ->> 'id' as r2 \gset
select t_ok(:'r2' is not null and jsonb_array_length(elevate_evaluation(:'e1') -> 'growth' -> 'results') = 1 and (elevate_evaluation(:'e1') -> 'growth' -> 'results' -> 0 ->> 'students') = '22',
            'A correction replaces a result on the screen');
reset role;
select t_ok((select superseded from elv_growth_results where id = :'r1') and not exists (select 1 from information_schema.columns where table_name like 'elv_growth%' and column_name ~ '(student_id|student$|score|percent)'),
            'The first entry is kept; no growth table names a student or stores a score or a percentage');
do $$ begin
  begin update elv_growth_results set met = 22; raise exception 'a result was edited';
  exception when check_violation then null; end;
end $$;
set role authenticated;

-- ===== the rating =====
select pg_temp.as_user(:'PRN');
select t_ok(elevate_rate(:'e1', 'CG', 3, 'Campus growth on a teacher appraisal, which is wrong.') ->> 'reason' like '%teacher''s appraisal rates student performance (SP)%', 'A teacher''s appraisal rates student performance, not campus growth');
select t_ok(not t_allowed(elevate_rate(:'e1', 'SP', 3, 'too short')) and not t_allowed(elevate_rate(:'e1', 'SP', null, 'No level, and that is not allowed here.', true)), 'Student performance has a level and a reason, and is never set aside');
select t_ok(t_allowed(elevate_rate(:'e1', 'SP', 3, 'Fifteen of twenty-two students met the unit growth target.')), 'Paz rates student performance');
select pg_temp.as_user(:'TCH');
select t_ok((elevate_evaluation(:'e1') -> 'growth' -> 'rating') = 'null'::jsonb and jsonb_array_length(elevate_evaluation(:'e1') -> 'growth' -> 'results') = 1,
            'Tia sees the results now, and the rating when the summative is shared');
select pg_temp.as_user(:'PRN');
select t_ok((elevate_evaluation(:'e1') -> 'growth' -> 'rating' ->> 'expectation') = 'At expectations' and (elevate_evaluation(:'e1') -> 'growth' ->> 'term_kind') = 'levels',
            'Each level carries its paired term from 19 TAC 150.1002(g)');
select pg_temp.as_user(:'SPC');
select t_ok(jsonb_array_length(elevate_growth() -> 'terms') = 5 and (elevate_growth() -> 'measures' -> 0 ->> 'results') = '1' and jsonb_array_length(elevate_growth() -> 'rules') = 4,
            'The catalog lists the five terms, each measure''s use, and the rules behind it');
select t_ok(not t_allowed(elevate_measure_retire(:'gm')), 'Only the Director retires a measure');
select pg_temp.as_user(:'DIR');
select t_allowed(elevate_measure_retire(:'gm')) as retired \gset
select pg_temp.as_user(:'PRN');
select t_ok(:'retired' and jsonb_array_length(elevate_evaluation(:'e1') -> 'growth' -> 'measures') = 0, 'A retired measure is offered for no new result');

-- ===== bulk loading (0199) =====
select pg_temp.as_user(:'SPC');
select t_ok((import_rows('elevate_measures', '[{"name":"Reading growth, grades 3 to 5 (synthetic)","kind":"District assessment","method":"Beginning-of-year and end-of-year reading levels; growth is the change in level.","expected":"A gain of at least one level.","source":"District reading platform"}]', true) ->> 'errors')::int = 0
        and (import_rows('elevate_measures', '[{"name":"A measure with no method","kind":"Portfolio","method":"short","expected":"Something.","source":"Somewhere"}]', true) ->> 'errors')::int = 1,
            'Growth measures load as drafts, with the same checks as one entered by hand');
select t_ok((import_rows('elevate_cycles', '[{"name":"Next year","starts":"2027-08-01","ends":"2028-06-15","status":"Planned","calendar_given_on":"2026-12-01"}]', true) ->> 'errors')::int = 0
        and (import_rows('elevate_orientations', '[{"employee_email":"tia@district.example","framework":"T-TESS","held_on":"2026-08-18"}]', true) ->> 'errors')::int = 0
        and (import_rows('elevate_orientations', '[{"employee_email":"nobody@district.example","framework":"T-TESS","held_on":"2026-08-18"}]', true) ->> 'errors')::int = 1,
            'A cycle loads with the day its calendar was given; orientations load for staff who exist');
reset role;
select t_ok((select calendar_given_on = date '2026-12-01' from elv_cycles where name = 'Next year') and (select status = 'Draft' from elv_growth_measures where name like 'Reading growth%')
        and exists (select 1 from elv_orientations o join people p on p.id = o.employee where p.email = 'tia@district.example' and o.held_on = date '2026-08-18'),
            'What was loaded is there, and a loaded measure waits for someone else to approve it');
