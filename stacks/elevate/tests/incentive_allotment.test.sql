-- Elevate Stack, phase 10 (0196): the Teacher Incentive Allotment workspace. Designation records sit apart from
-- appraisals; the two figures 19 TAC 150.1043 names are computed only here; the committee recommends and TEA decides.
-- Run: core/tests/run.sh stacks/elevate/tests/incentive_allotment.test.sql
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
select elevate_observation_share(:'o1') is not null as ok \gset
select count(*) as rated from (select elevate_rate(:'e1', c, 3, 'Rated from the evidence filed under it on the shared visit.') from unnest(array['1.1','1.2','1.3','1.4','2.1','2.2','2.3','2.4','2.5','3.1','3.2','3.3','4.1','4.2','4.3','4.4']) c) x \gset
select elevate_growth_result(jsonb_build_object('evaluation', :'e1', 'measure', :'gm', 'students', 22, 'met', 15, 'period', 'Fall units 1 to 3')) is not null as ok \gset
select elevate_rate(:'e1', 'SP', 3, 'Fifteen of twenty-two students met the unit growth target.') is not null as ok \gset

-- ===== notices =====
select pg_temp.as_user(:'TCH');
select t_ok((select count(*) = 1 from jsonb_array_elements(my_notifications() -> 'items') n where n ->> 'title' = 'Feedback from a visit is ready' and n ->> 'body' like 'Paz Ruiz shared feedback from a formal observation%'),
            'Tia is told a visit was shared, and where; the notice carries none of the feedback');
select pg_temp.as_user(:'PRN');
select t_ok(t_allowed(elevate_summative_share(:'e1')), 'Paz shares the summative');
reset role;
select elevate_summative_share(:'e1') is not null as ok \gset

-- ===== the standards come from the baseline =====
select t_ok((select count(*) = 4 from elv_tia_standards) and (select domain_mean_min = 4.5 and growth_share_min = 70 and citation = '19 TAC §150.1043' from elv_tia_standards where designation = 'Master')
        and (select domain_mean_min = 3.5 and growth_share_min = 50 from elv_tia_standards where designation = 'Acknowledged'),
            'The four designations and their two figures are read from the baseline (19 TAC 150.1043)');

-- ===== off unless the district takes part =====
select pg_temp.as_user(:'DIR');
select t_ok(not t_allowed(elevate_tia()) and not t_allowed(elevate_tia_save(null, jsonb_build_object('employee', :'TCH', 'school_year', '2025-26', 'assignment', 'Grade 4 mathematics'))),
            'With no local designation system, there is no workspace');
reset role;
update settings set value = '"yes"' where key = 'elevate_tia_participates';
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(elevate_tia() is null, 'A Specialist does not keep designation records');
select pg_temp.as_user(:'DIR');
select elevate_tia_save(null, jsonb_build_object('employee', :'TCH', 'school_year', '2025-26', 'assignment', 'Grade 4 mathematics')) ->> 'id' as t1 \gset
select t_ok(:'t1' is not null and not t_allowed(elevate_tia_save(null, jsonb_build_object('employee', :'TCH', 'school_year', '2025-26', 'assignment', 'Grade 4 mathematics'))), 'One record per teacher per year');
select t_ok(not t_allowed(elevate_tia_save(:'t1', jsonb_build_object('growth_measure', :'gm', 'growth_students', 20, 'growth_met', 25))), 'Growth is two counts, no more met than students');
select t_ok(t_allowed(elevate_tia_save(:'t1', jsonb_build_object('growth_measure', :'gm', 'growth_students', 22, 'growth_met', 15))), 'The office records the growth data');
select t_ok((select (r -> 'appraisal' ->> 'mean') = '3.00' and (r -> 'appraisal' ->> 'ratings') = '8' and (r -> 'appraisal' ->> 'observed_minutes') = '50' and (r ->> 'growth_share') = '68.2'
               from jsonb_array_elements(elevate_tia() -> 'records') r),
            'Beside the record: the mean of eight Domain II and III ratings, the observed minutes, and the share of students who met growth');
select t_ok((elevate_tia() -> 'records')::text !~* 'eligib' and (elevate_tia() -> 'teachers')::text !~* 'eligib' and (elevate_tia() ->> 'says') like '%stored nowhere%', 'No one is labelled eligible; the figures are said to be stored nowhere');
select t_ok(elevate_tia_recommend(:'t1', 'Acknowledged', 'Meets both figures for acknowledged.') ->> 'reason' like '%Attest each condition%', 'The committee attests each condition first');
select elevate_tia_save(:'t1', '{"attested":{"employed_as_teacher":true,"employed_in_data_year":true,"not_already_designated":true,"certificate_in_good_standing":true}}') is not null as ok \gset
select t_ok(t_allowed(elevate_tia_recommend(:'t1', 'Acknowledged', 'The committee reviewed both figures and the conditions.')), 'The committee recommends');
select t_ok(not t_allowed(elevate_tia_save(:'t1', '{"assignment":"Changed"}')), 'A recommended record is not changed');
select t_ok(t_allowed(elevate_tia_decide(:'t1', 'Acknowledged', current_date - 1)), 'The office records what TEA decided');
select t_ok((select (r ->> 'expires_on')::date = current_date - 1 + interval '5 years' and r ->> 'status' = 'Designated' from jsonb_array_elements(elevate_tia() -> 'records') r),
            'A designation runs five years (Educ. Code 21.3521(b))');

-- ===== kept apart from the appraisal =====
select pg_temp.as_user(:'TCH');
select t_ok(elevate_tia() is null and elevate_evaluation(:'e1')::text !~* '(designation|incentive|tia_)' and elevate_report(:'e1')::text !~* '(designation|incentive)',
            'Tia''s appraisal and report say nothing of the designation');
reset role;
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'elv_tia_records' and column_name in ('evaluation', 'mean', 'domain_mean', 'score'))
        and not exists (select 1 from information_schema.columns where table_name like 'elv_%' and column_name ~ '(score|total|overall|average|composite)'),
            'A designation record names no appraisal and stores no computed figure');
