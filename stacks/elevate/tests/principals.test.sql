-- Elevate Stack, phase 7 (0193): principals under T-PESS, and other campus administrators under a framework the
-- district adapts to their job (19 TAC 150.1021-150.1028; Educ. Code 21.354, 21.3541).
-- Run: core/tests/run.sh stacks/elevate/tests/principals.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000b1'
\set APR '00000000-0000-0000-0000-0000000000b4'
\set SUP '00000000-0000-0000-0000-0000000000c1'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'APR'), (:'SUP');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dee Marsh', 'Director of Educator Effectiveness', 3, 'dee@district.example'), (:'SPC', :'SPC', 'Sy Boone', 'Appraisal Specialist', 2, 'sy@district.example'),
  (:'PRN', :'PRN', 'Paz Ruiz', 'Principal', 3, 'paz@district.example'), (:'APR', :'APR', 'Ana Price', 'Assistant Principal', 2, 'ana@district.example'),
  (:'SUP', :'SUP', 'Sol Ortiz', 'Executive Director of Schools', 4, 'sol@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'supt', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'educator_effectiveness', 'Director'), (:'SPC', 'educator_effectiveness', 'Specialist'),
  (:'PRN', 'campus_t', 'Director'), (:'APR', 'campus_t', 'Assistant Director');
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null;
create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;

select t_ok((select adoptable and jsonb_array_length(levels) = 5 and levels -> 0 ->> 'name' = 'Distinguished' and (select count(*) from jsonb_array_elements(structure) d, jsonb_array_elements(d -> 'dimensions') m) = 21
               and source = 'tac-150-bb' from elv_library where key = 'tpess-150') and (select not adoptable from elv_library where key = 'tpess'),
            'T-PESS can be adopted: five standards, 21 indicators, and the five levels 19 TAC 150.1022(e) names');

set role authenticated;
select pg_temp.as_user(:'SPC');
select elevate_framework_adopt('tpess-150') ->> 'id' as fw \gset
select (select jsonb_agg(m ->> 'code') from jsonb_array_elements(elevate_framework(:'fw') -> 'structure') d, jsonb_array_elements(d -> 'dimensions') m) as codes \gset
select elevate_framework_save(:'fw', '{"effective_from":"2016-08-01","policy_reference":"DNB(LOCAL)","board_action":"MIN-2016-06-14 item 10"}') is not null as ok \gset
select elevate_cycle_save(null, jsonb_build_object('name', 'This year', 'starts', current_date - 120, 'ends', current_date + 200)) ->> 'id' as cy \gset
select elevate_appraiser_save(jsonb_build_object('person', :'SUP', 'framework_short', 'T-PESS', 'credential', 'T-PESS appraiser certificate (synthetic)', 'certified_on', current_date - 400)) is not null as ok \gset
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(elevate_framework_approve(:'fw')), 'The Director approves the district''s copy of T-PESS');
select pg_temp.as_user(:'SPC');
select t_ok(elevate_assign(:'cy', :'APR', :'SUP', :'fw') ->> 'reason' like '%does not lead a campus%150.1028(b)%', 'A framework for principals is not given to an assistant principal');
select elevate_assign(:'cy', :'PRN', :'SUP', :'fw') ->> 'id' as e1 \gset
select t_ok(:'e1' is not null, 'Sol appraises Paz, who leads the campus');

-- ===== the principal's year =====
select pg_temp.as_user(:'PRN');
select t_ok(elevate_goal_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'Professional growth', 'statement', 'A teacher''s kind of goal on a principal''s appraisal.')) ->> 'reason' like '%principal''s own practice%',
            'A principal''s goal is about practice or the campus');
select elevate_goal_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'Principal practice', 'statement', 'Give every new teacher written feedback within two days of each visit.')) ->> 'id' as g1 \gset
select elevate_goal_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'Campus goal', 'statement', 'Raise attendance in grades 3 to 5 through family outreach.')) ->> 'id' as g2 \gset
select t_ok(t_allowed(elevate_self_assess(:'e1', 'Strong on instructional leadership; feedback to new teachers is often late.')), 'Paz writes a self-assessment');
select pg_temp.as_user(:'SUP');
select t_ok(t_allowed(elevate_goal_save(:'g2', '{"status":"Agreed"}')) and t_allowed(elevate_goal_save(:'g1', '{"status":"Agreed"}')), 'Sol agrees both goals');
select t_ok(t_allowed(elevate_conference_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'Pre-evaluation', 'held_at', now() - interval '90 days'))), 'A pre-evaluation conference is recorded');
select elevate_evidence_add(jsonb_build_object('evaluation', :'e1', 'source', 'Conference', 'body', 'Campus walk with the principal; reviewed the campus plan, PLC notes and the feedback log.',
  'codes', :'codes'::jsonb)) is not null as ok \gset
select t_ok(bool_and(t_allowed(elevate_rate(:'e1', c, 3, 'Seen on the campus walk and in the plan review.'))), 'Sol rates the 21 indicators') from jsonb_array_elements_text(:'codes'::jsonb) c;
select t_ok(elevate_summative_share(:'e1') ->> 'reason' like '%Not yet held: End of year, Mid-year%', 'The summative waits for the mid-year and end-of-year conferences (19 TAC 150.1023)');
select t_ok(t_allowed(elevate_conference_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'Mid-year', 'held_at', now() - interval '30 days')))
        and t_allowed(elevate_conference_save(null, jsonb_build_object('evaluation', :'e1', 'kind', 'End of year', 'held_at', now() - interval '1 day'))), 'They are held');
select t_ok(elevate_summative_share(:'e1') ->> 'reason' like '%Every agreed goal is rated%', 'Each agreed goal is rated (19 TAC 150.1022(e))');
select t_ok(not t_allowed(elevate_goal_rate(:'g1', 9, 'Not a level of this framework at all.')) and t_allowed(elevate_goal_rate(:'g1', 3, 'Feedback reached new teachers within two days in most weeks.'))
        and t_allowed(elevate_goal_rate(:'g2', 4, 'Attendance rose in all three grades after family calls.')), 'Sol rates both goals on the framework''s levels');
select t_ok(elevate_summative_share(:'e1') ->> 'reason' like 'Campus growth is not rated yet%', 'Campus growth is part of a principal''s appraisal (19 TAC 150.1022(f))');
select pg_temp.as_user(:'SPC');
select elevate_measure_save(null, jsonb_build_object('name', 'Campus growth on the state assessment (synthetic)', 'kind', 'Third-party assessment, third-party targets', 'for_kind', 'Principal',
  'method', 'The share of the campus''s students meeting the state''s growth expectation, as the agency reports it.', 'expected', 'Met the state''s growth expectation.', 'source', 'Agency accountability report')) ->> 'id' as gm \gset
select pg_temp.as_user(:'DIR');
select elevate_measure_approve(:'gm') is not null as ok \gset
select pg_temp.as_user(:'SUP');
select elevate_growth_result(jsonb_build_object('evaluation', :'e1', 'measure', :'gm', 'students', 410, 'met', 270, 'period', 'Last school year')) is not null as ok \gset
select t_ok(not t_allowed(elevate_rate(:'e1', 'SP', 3, 'Student performance on a principal appraisal is the wrong code.')) and t_allowed(elevate_rate(:'e1', 'CG', 3, 'Two in three students met the growth expectation.')),
            'A principal''s appraisal rates campus growth');
select t_ok(t_allowed(elevate_summative_share(:'e1')), 'With every step done, Sol shares the summative');
select pg_temp.as_user(:'PRN');
select t_ok(jsonb_array_length(elevate_evaluation(:'e1') -> 'goal_ratings') = 2 and jsonb_array_length(elevate_evaluation(:'e1') -> 'self_assessments') = 1
        and (select bool_and((x ->> 'done')::boolean) from jsonb_array_elements(elevate_evaluation(:'e1') -> 'principal_steps') x) and (elevate_evaluation(:'e1') -> 'growth' ->> 'code') = 'CG',
            'Paz sees her goal ratings, her self-assessment, the three conferences and campus growth');

-- ===== an assistant principal: the district adapts the framework to the job (150.1028(b)) =====
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(elevate_framework_adapt(:'fw', '{"name":"Same name","short":"T-PESS AP"}')), 'An adapted framework has a name of its own, not T-PESS');
select elevate_framework_adapt(:'fw', '{"name":"Assistant principal appraisal","short":"AP appraisal"}') ->> 'id' as ap \gset
select t_ok((elevate_framework(:'ap') ->> 'kind') = 'Campus administrator' and (elevate_framework(:'ap') ->> 'origin') = 'Local' and (elevate_framework(:'ap') -> 'governance' ->> 'adapted_from') like 'T-PESS%'
        and (select count(*) = 21 from jsonb_array_elements(elevate_framework(:'ap') -> 'structure') d, jsonb_array_elements(d -> 'dimensions') m)
        and exists (select 1 from jsonb_array_elements_text(elevate_framework(:'ap') -> 'gaps') g where g like '%job description%'),
            'The adapted copy is a local draft for campus administrators, with T-PESS''s parts to change, and it asks for the job description it fits');
select elevate_framework_save(:'ap', '{"job_description":"Assistant principal, elementary: discipline, master schedule, PLC support (job description AP-ELEM-2026)."}') is not null as ok \gset
select t_ok(not exists (select 1 from jsonb_array_elements_text(elevate_framework(:'ap') -> 'gaps') g where g like '%job description%')
        and exists (select 1 from jsonb_array_elements_text(elevate_framework(:'ap') -> 'gaps') g where g like '%district-level planning%'),
            'With the job description recorded, it still goes through the district''s own approval like any local framework (Educ. Code 21.354(c)(2))');
