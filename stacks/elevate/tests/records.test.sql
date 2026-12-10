-- Elevate Stack, phases 8 and 12 (0194, 0198): notices that carry nothing an appraisal says, the printable report with
-- its fingerprint, release only as Educ. Code 21.355 allows, the service center summary, and how the records are kept.
-- Run: core/tests/run.sh stacks/elevate/tests/records.test.sql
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
select t_ok((select count(*) = 1 from notifications where person = :'TCH' and topic = 'elevate.summative_shared')
        and not exists (select 1 from notifications where topic like 'elevate.%' and (body ~* '(proficient|distinguished|developing|improvement needed|accomplished)' or body ~ 'regroup|strateg')),
            'Tia is told her summative is ready; no notice names a level or quotes feedback');

-- ===== the report =====
set role authenticated;
select pg_temp.as_user(:'TCH');
select elevate_report(:'e1') as rep \gset
select t_ok((:'rep'::jsonb ->> 'allowed')::boolean and (:'rep'::jsonb ->> 'fingerprint') ~ '^[0-9a-f]{64}$' and (:'rep'::jsonb -> 'framework' ->> 'fingerprint') ~ '^[0-9a-f]{64}$'
        and jsonb_array_length(:'rep'::jsonb -> 'ratings') = 16 and (:'rep'::jsonb -> 'growth' ->> 'expectation') = 'At expectations' and (:'rep'::jsonb ->> 'confidential') like '%21.355(a)%',
            'The report carries the framework version''s fingerprint, sixteen ratings, student performance, a confidentiality line and a fingerprint of its own');
select t_ok((elevate_report(:'e1') ->> 'fingerprint') = (:'rep'::jsonb ->> 'fingerprint'), 'Printed twice, the same record gives the same fingerprint');
select pg_temp.as_user(:'OUT');
select t_ok(not t_allowed(elevate_report(:'e1')), 'No one outside the appraisal prints it');

-- ===== release only as the statute allows (Educ. Code 21.355) =====
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(elevate_release(:'e1', '{"basis":"hiring","to_name":"Neighbor ISD","requested_on":"2026-12-01","request_note":"Emailed request from their HR office."}')), 'A Specialist does not release an evaluation');
select pg_temp.as_user(:'DIR');
select t_ok(elevate_release(:'e1', '{"basis":"public","to_name":"A reporter","requested_on":"2026-12-01","request_note":"Asked under the Public Information Act."}') ->> 'reason' like '%confidential (Educ. Code 21.355(a))%',
            'A request under the Public Information Act is not a basis to release it');
select t_ok(t_allowed(elevate_release(:'e1', jsonb_build_object('basis', 'hiring', 'to_name', 'Neighbor ISD (synthetic)', 'requested_on', current_date - 1, 'request_note', 'Emailed request from their HR office, with the signed release.'))),
            'The Director releases it to a district where Tia applied, at its request');
select pg_temp.as_user(:'TCH');
select t_ok((select count(*) = 1 from jsonb_array_elements(elevate_evaluation(:'e1') -> 'releases') r where r ->> 'basis' like 'A school where the person applied%' and r ->> 'fingerprint' = (:'rep'::jsonb ->> 'fingerprint')),
            'Tia sees the release, and the fingerprint of what was sent');
reset role;
do $$ begin
  begin delete from elv_releases; raise exception 'a release was removed';
  exception when check_violation then null; end;
end $$;
select t_ok(exists (select 1 from audit_log where action = 'elevate.records.release' and outcome = 'Allowed'), 'The release is in the audit log');
set role authenticated;

-- ===== the service center summary (19 TAC 150.1008(b)) =====
select pg_temp.as_user(:'SPC');
select t_ok((select (c -> 'levels' -> 0 ->> 'ratings') = '16' and c ->> 'campus' = 'Test Elementary' from jsonb_array_elements(elevate_esc_summary(:'cy') -> 'campuses') c)
        and (elevate_esc_summary(:'cy') ->> 'says') like '%Pause and confirm%', 'The summary counts ratings by level for each campus, as a draft to check');
select pg_temp.as_user(:'TCH');
select t_ok(elevate_esc_summary(:'cy') is null, 'Only the office prepares it');

-- ===== the weekly digest =====
reset role;
select _elv_digest() as sent \gset
select t_ok(:'sent' >= 0 and _elv_digest() = 0, 'The digest goes to each person once a week');

-- ===== how the records are kept (SD3575-05) =====
set role authenticated;
select pg_temp.as_user(:'TCH');
select elevate_respond(jsonb_build_object('evaluation', :'e1', 'body', 'I agree with the ratings and will keep working on questioning.')) is not null as ok \gset
select t_ok(t_allowed(elevate_acknowledge(:'e1')), 'Tia acknowledges');
select pg_temp.as_user(:'PRN');
select t_ok(t_allowed(elevate_close(:'e1')), 'Paz closes the appraisal');
reset role;
select t_ok((select series_number = 'SD3575-05a' and source = 'default_map' and trigger_dates ? 'closed' from record_classifications where table_name = 'elv_evaluations' and record_id = :'e1')
        and exists (select 1 from record_classifications where table_name = 'elv_observations' and record_id = :'o1' and series_number = 'SD3575-05b')
        and exists (select 1 from record_classifications c join elv_evidence v on v.id::text = c.record_id where c.table_name = 'elv_evidence' and v.evaluation = :'e1' and c.series_number = 'SD3575-05c')
        and exists (select 1 from record_classifications where table_name = 'elv_growth_results' and series_number = 'SD3575-05a')
        and exists (select 1 from record_classifications where table_name = 'elv_responses' and series_number = 'SD3575-05f'),
            'Closing classifies the appraisal record (05a), the formal visit (05b), the appraiser''s documentation (05c), the growth results (05a) and Tia''s response (05f)');
select t_ok(not exists (select 1 from record_classifications c where c.table_name like 'elv_%' and c.trigger_dates ?| array['destroy_on', 'eligible_on', 'disposition_on']),
            'No destruction date is computed for any of them');
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(jsonb_array_length(elevate_retention() -> 'records') = 12 and (select bool_and(r ->> 'verification' = 'VERIFIED') from jsonb_array_elements(elevate_retention() -> 'records') r)
        and (select r ->> 'period' = 'PERMANENT.' from jsonb_array_elements(elevate_retention() -> 'records') r where r ->> 'record' = 'appraisal')
        and (select r ->> 'series' = 'Unscheduled' and r ->> 'period' like 'Default rules for an unscheduled record%' and r ->> 'note' like '%202.001(a)(3)%' from jsonb_array_elements(elevate_retention() -> 'records') r where r ->> 'record' = 'visit_coaching')
        and (elevate_retention() ->> 'unscheduled') like '%10 days%',
            'The office reads how each kind of record is kept, from the verified series; a coaching visit outside an appraisal follows the default rules for an unscheduled record');
select pg_temp.as_user(:'TCH');
select elevate_plan_item_save(null, '{"need":"Ask more questions that need students to justify."}') is not null as ok \gset
select t_ok(t_allowed(elevate_plan_close(:'TCH', 'The year is over.')), 'Tia closes her growth plan');
reset role;
select t_ok(exists (select 1 from record_classifications where table_name = 'elv_plans' and series_number = 'SD3575-05e')
        and exists (select 1 from record_classifications where table_name = 'elv_plan_items' and series_number = 'SD3575-05e'), 'A closed growth plan is classified as a professional growth plan (05e)');
