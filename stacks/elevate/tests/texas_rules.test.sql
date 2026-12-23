-- Elevate Stack, phase 4 (0190, 0191): the Texas appraisal rules, from the legal baseline TX-2026.12.1, counted for
-- T-TESS appraisals. Working days, orientation, the 45-minute observation, the dates of each step, the employee's
-- windows, second appraisals, a rating changed after the summative, the less-frequent option, the office's reach.
-- Run: core/tests/run.sh stacks/elevate/tests/texas_rules.test.sql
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

-- ===== the register: the appraisal rules are baseline rules, and chapter 552's register is unchanged =====
select t_ok((select count(*) from elv_rules) = 57 and (select count(*) from elv_rules where status = 'VERIFIED' and read_on = date '2026-12-09' and citation is not null and source_url like 'https://%') = 57,
            'The 57 appraisal rules of TX-2026.12.1 are Elevate''s register, each verified, cited and read on 2026-12-09');
select t_ok((select params ->> 'count' from elv_rules where key = 'tx.apr.post_conference') = '10' and (select params ->> 'unit' from elv_rules where key = 'tx.apr.post_conference') = 'working_day'
        and (select params ->> 'minutes' from elv_rules where key = 'tx.apr.observation') = '45' and (select params ->> 'count' from elv_rules where key = 'tx.apr.admin_pay') = '15',
            'The numbers come from the baseline: 10 working days, 45 minutes, 15 months');
select t_ok(not exists (select 1 from pir_rules where key like 'tx.apr.%') and (select count(*) from pir_rules) = (select count(*) from legal_rules where baseline_version = current_legal_baseline() and data ? 'procedure' and 'public_information' = any(applicable_modules)),
            'Chapter 552''s register holds only the Public Information Stack''s rules');

-- ===== set up: T-TESS approved, a cycle with its calendar, Paz appraises Tia and Ted =====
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
select elevate_assign(:'cy', :'TC2', :'PRN', :'fw') ->> 'id' as e2 \gset

-- ===== the shared instructional calendar and working days =====
reset role;
-- Student Records keeps the district's one instructional calendar; Elevate reads it through Core.
insert into school_years (id, name, starts_on, ends_on, status) values ('5c000000-0000-0000-0000-000000000001', 'This school year', current_date - 100, current_date + 150, 'Current');
insert into school_days (year, day, kind) select '5c000000-0000-0000-0000-000000000001', d::date, 'instruction' from generate_series(current_date - 100, current_date + 150, interval '1 day') d where extract(isodow from d) < 6;
-- a Friday a week or more ahead, the Monday after it a holiday, the Tuesday a staff day
select (current_date + 7 + ((5 - extract(isodow from current_date + 7)::int + 7) % 7))::date as fri \gset
update school_days set kind = 'holiday' where day = :'fri'::date + 3;
update school_days set kind = 'staff_day' where day = :'fri'::date + 4;
select t_ok(calendar_add_working_days(:'fri'::date - 1, 1) = :'fri'::date and calendar_add_working_days(:'fri'::date, 1) = :'fri'::date + 4
        and calendar_add_working_days(:'fri'::date + 4, -1) = :'fri'::date and calendar_add_working_days(current_date + 140, 30) is null,
            'A working day is an instruction or staff day of the shared calendar: weekends and holidays are skipped, and past the school year nothing is counted');
select t_ok(_elv_working(:'fri'::date, 1) = :'fri'::date + 4 and (_elv_cycle_year(:'cy') ->> 'name') = 'This school year', 'Elevate counts with that calendar');
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(t_allowed(elevate_cycle_calendar(:'cy', current_date - 95)) and not t_allowed(elevate_cycle_calendar(:'cy', current_date + 5)),
            'The office records the day the appraisal calendar was given to teachers, never a future day');
select pg_temp.as_user(:'OUT');
select t_ok(not t_allowed(elevate_cycle_calendar(:'cy', current_date - 95)), 'No one outside the office records it');
reset role;
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'elv_cycles' and column_name in ('first_day', 'last_day', 'non_working')), 'Elevate keeps no calendar of its own');
set role authenticated;

-- ===== orientation before the first observation (19 TAC 150.1003(d)(1); 150.1006) =====
select pg_temp.as_user(:'PRN');
select t_ok(elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '1 hour')) ->> 'reason' like '%needs T-TESS orientation this year, and none is recorded%',
            'A teacher new to T-TESS in the district is not formally observed before an orientation is recorded');
select t_ok(t_allowed(elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formative coaching', 'kind', 'Walkthrough', 'started_at', now() - interval '1 hour'))),
            'A coaching walkthrough is not held back');
select t_ok(t_allowed(elevate_orientation_record(:'TCH', 'T-TESS', current_date - 5)) and not t_allowed(elevate_orientation_record(:'TCH', 'T-TESS', current_date + 1)),
            'The appraiser records the orientation; it cannot be in the future');
select t_ok(elevate_observation_save(null, jsonb_build_object('employee', :'TCH', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '1 hour')) ->> 'reason' like '%No observation takes place for two weeks after it%',
            'No formal observation within two weeks of the orientation');
select pg_temp.as_user(:'SPC');
select t_ok(t_allowed(elevate_orientation_record(:'TC2', 'T-TESS', current_date - 20)), 'The office records Ted''s orientation, twenty days ago');
select pg_temp.as_user(:'PRN');
select elevate_observation_save(null, jsonb_build_object('employee', :'TC2', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '3 hours', 'minutes', 30, 'setting', 'Grade 5 science')) ->> 'id' as o1 \gset
select t_ok(:'o1' is not null, 'Two weeks after his orientation, Ted is formally observed');
select elevate_evidence_add(jsonb_build_object('observation', :'o1', 'body', 'Students planned a fair test in pairs and named the variable they would change.',
  'codes', '["1.1","1.2","1.3","1.4","2.1","2.2","2.3","2.4","2.5","3.1","3.2","3.3","4.1","4.2","4.3","4.4"]'::jsonb)) is not null as ok \gset
select t_ok(t_allowed(elevate_observation_share(:'o1')), 'The visit is shared');

-- ===== dates for each step =====
reset role;
select _elv_working((now() - interval '3 hours')::date, 10) as pcdue \gset
set role authenticated;
select t_ok((select (x ->> 'due')::date = :'pcdue'::date and x ->> 'status' in ('Open', 'Due soon') and x -> 'rule' ->> 'citation' like '19 TAC §150.1003(b)(5)%'
               from jsonb_array_elements(elevate_evaluation(:'e2') -> 'deadlines' -> 'items') x where x ->> 'key' = 'tx.apr.post_conference'),
            'The post-conference is due 10 working days after the observation, with its rule');
select t_ok((select x ->> 'status' = 'Open' and x ->> 'who' = 'Employee' from jsonb_array_elements(elevate_evaluation(:'e2') -> 'deadlines' -> 'items') x where x ->> 'key' = 'tx.apr.response' limit 1),
            'Ted''s window to answer the visit is open');
select t_ok((select x ->> 'what' ~ '^Answer or ask for a second appraisal: [a-z -]+, [A-Z][a-z]{2} [0-9]{1,2}$' from jsonb_array_elements(elevate_evaluation(:'e2') -> 'deadlines' -> 'items') x where x ->> 'key' = 'tx.apr.response' limit 1),
            'The step says what Ted can do, then which visit and its day');
select t_ok((select (x ->> 'due')::date = current_date - 20 + 6 * 7 and x ->> 'status' = 'Open' and x -> 'rule' ->> 'key' = 'tx.apr.gspd_new' from jsonb_array_elements(elevate_evaluation(:'e2') -> 'deadlines' -> 'items') x where x ->> 'key' = 'tx.apr.gspd'),
            'For a teacher new to T-TESS, the goal-setting plan is due six weeks after the orientation');
select t_ok(not t_allowed(elevate_conference_save(null, jsonb_build_object('evaluation', :'e2', 'kind', 'Post-conference', 'held_at', now(), 'observation', :'e1')))
        and t_allowed(elevate_conference_save(null, jsonb_build_object('evaluation', :'e2', 'kind', 'Post-conference', 'held_at', now(), 'observation', :'o1'))),
            'A post-conference names the formal observation it is for');
select t_ok((select x ->> 'status' = 'Met' from jsonb_array_elements(elevate_evaluation(:'e2') -> 'deadlines' -> 'items') x where x ->> 'key' = 'tx.apr.post_conference'), 'Held today, the post-conference is met');
select t_ok((select count(*) = 2 from jsonb_array_elements(elevate_evaluation(:'e2') -> 'advice') x where x ->> 'citation' like 'Educ. Code §21.35%'),
            'Beside a teacher''s ratings: appraised only on classroom teaching, and no deficiency solely for making referrals');
select t_ok((elevate_evaluation(:'e2') -> 'deadlines' ->> 'working_day') like '%instructional calendar%' and (elevate_evaluation(:'e2') -> 'deadlines' ->> 'school_year') = 'This school year',
            'Every date says what a working day is taken to be, and which school year it was counted in');

-- ===== the 45-minute observation (19 TAC 150.1003(b)(4), (g)) =====
select t_ok(bool_and(t_allowed(elevate_rate(:'e2', c, 3, 'Rated from the evidence filed under it on the shared visit.'))), 'Paz rates the sixteen dimensions')
  from unnest(array['1.1','1.2','1.3','1.4','2.1','2.2','2.3','2.4','2.5','3.1','3.2','3.3','4.1','4.2','4.3','4.4']) c;
select t_ok(elevate_summative_share(:'e2') ->> 'reason' like '%at least 45 minutes%', 'A full T-TESS summative needs an observation of at least 45 minutes');
select pg_temp.as_user(:'TC2');
select t_ok(t_allowed(elevate_consent(:'e2', 'Observation in segments')) and not t_allowed(elevate_consent(:'e2', 'Something else')), 'Ted agrees in writing to observation in segments');
select pg_temp.as_user(:'PRN');
select elevate_observation_save(null, jsonb_build_object('employee', :'TC2', 'purpose', 'Formal appraisal', 'kind', 'Formal observation', 'started_at', now() - interval '2 hours', 'minutes', 20, 'setting', 'Grade 5 science')) ->> 'id' as o2 \gset
select elevate_evidence_add(jsonb_build_object('observation', :'o2', 'body', 'Pairs recorded results in a shared table and compared them aloud.', 'codes', '["2.4"]'::jsonb)) is not null as ok \gset
select elevate_observation_share(:'o2') is not null as ok \gset
select t_ok(elevate_summative_share(:'e2') ->> 'reason' like '%at least 45 minutes%', 'Fifty minutes in two visits still needs the appraiser''s agreement too');
select t_ok(t_allowed(elevate_consent(:'e2', 'Observation in segments')), 'Paz agrees in writing');
reset role;
select t_ok((select employee_at is not null and appraiser_at is not null from elv_consents where evaluation = :'e2'), 'Both sides of the agreement are recorded');
do $$ begin
  begin update elv_consents set employee_at = now() - interval '9 days'; raise exception 'the agreement was redated';
  exception when check_violation then null; end;
end $$;
set role authenticated;
select pg_temp.as_user(:'SPC');
select elevate_measure_save(null, jsonb_build_object('name', 'Grade-level unit assessments (synthetic)', 'kind', 'District assessment', 'method', 'Pre-test and post-test on each unit; growth is the change between them.',
  'expected', 'A gain of at least one band between pre-test and post-test.', 'source', 'District assessment platform export')) ->> 'id' as gm \gset
select pg_temp.as_user(:'DIR');
select elevate_measure_approve(:'gm') is not null as ok \gset
select pg_temp.as_user(:'PRN');
select elevate_growth_result(jsonb_build_object('evaluation', :'e2', 'measure', :'gm', 'students', 24, 'met', 18, 'period', 'Fall units 1 to 3')) is not null as ok \gset
select elevate_rate(:'e2', 'SP', 3, 'Eighteen of twenty-four students met the unit growth target.') is not null as ok \gset
select t_ok(t_allowed(elevate_summative_share(:'e2')), 'Fifty minutes in two visits, with both agreements, is enough');

-- ===== the window to answer, a second appraisal, a changed rating =====
select pg_temp.as_user(:'TC2');
select t_ok((select x ->> 'status' = 'Open' from jsonb_array_elements(elevate_evaluation(:'e2') -> 'deadlines' -> 'items') x where x ->> 'key' = 'tx.apr.response' and x ->> 'what' = 'Answer or ask for a second appraisal: summative appraisal'),
            'Ted''s window to answer the summative is open');
select elevate_second_request(:'e2', null, 'I disagree with the rating on 2.1 and want another appraiser to look.') ->> 'id' as s1 \gset
select t_ok(:'s1' is not null and not t_allowed(elevate_second_request(:'e2', null, 'Asking again.')) and (select not (x ->> 'late')::boolean from jsonb_array_elements(elevate_evaluation(:'e2') -> 'second_appraisals') x),
            'Ted asks for a second appraisal of the summative, within the window, once');
select pg_temp.as_user(:'SPC');
select t_ok(elevate_second_assign(:'s1', :'PRN') ->> 'reason' like '%different appraiser%' and elevate_second_assign(:'s1', :'TC2') ->> 'reason' like '%different appraiser%',
            'The second appraiser is never the first appraiser or the employee');
select t_ok(elevate_second_assign(:'s1', :'DIR') ->> 'reason' like '%no current authorization%', 'The second appraiser holds a current authorization');
select elevate_appraiser_save(jsonb_build_object('person', :'DIR', 'framework_short', 'T-TESS', 'credential', 'T-TESS appraiser certificate (synthetic)', 'certified_on', current_date - 300)) is not null as ok \gset
select t_ok(t_allowed(elevate_second_assign(:'s1', :'DIR')), 'Dee is assigned');
select pg_temp.as_user(:'DIR');
select t_ok((elevate_evaluation(:'e2') ->> 'role') = 'second' and (elevate_evaluation(:'e2') -> 'domains' -> 1 -> 'dimensions' -> 0 -> 'rating' ->> 'level') = 'Proficient',
            'Dee opens the appraisal as its second appraiser and sees the ratings');
select t_ok(t_allowed(elevate_rate_amend(:'e2', '2.1', 4, 'On second appraisal the planning evidence supports accomplished.')), 'The second appraiser changes a rating, with a reason');
select t_ok(not t_allowed(elevate_second_record(:'s1', 'short')) and t_allowed(elevate_second_record(:'s1', 'Reviewed both visits and the plan; 2.1 is accomplished, the rest stand.')), 'and records the result');
reset role;
select t_ok((select level_rank = 4 from elv_ratings where evaluation = :'e2' and code = '2.1') and (select level_rank = 3 and basis like 'Second appraisal%' from elv_rating_history where evaluation = :'e2' and code = '2.1')
        and (select status = 'Summative shared' and acknowledged_at is null from elv_evaluations where id = :'e2') and (select count(*) = 2 from events where name = 'elevate.summative.shared'),
            'The earlier rating is kept beside the new one, and the summative goes to Ted again');
do $$ begin
  begin delete from elv_rating_history; raise exception 'the earlier rating was removed';
  exception when check_violation then null; end;
end $$;
set role authenticated;
select pg_temp.as_user(:'TCH');
select t_ok(not t_allowed(elevate_rate_amend(:'e2', '2.1', 2, 'Someone else trying to change a rating here.')), 'No one else changes a rating');
select pg_temp.as_user(:'TC2');
select t_ok((select count(*) = 1 from jsonb_array_elements(elevate_evaluation(:'e2') -> 'changed') x where x ->> 'level' = 'Proficient' and x ->> 'basis' like 'Second appraisal%'),
            'Ted sees the rating that was replaced and why');

-- ===== documentation the appraiser learned of (19 TAC 150.1003(b)(6)) =====
select pg_temp.as_user(:'PRN');
select t_ok(t_allowed(elevate_evidence_add(jsonb_build_object('evaluation', :'e1', 'source', 'Other documentation', 'body', 'Parent conference notes the teacher kept for the fall term.', 'learned_on', current_date - 2))),
            'The appraiser records when they learned of documentation');
select t_ok((select x ->> 'status' = 'Met' from jsonb_array_elements(elevate_evaluation(:'e1') -> 'deadlines' -> 'items') x where x ->> 'key' = 'tx.apr.cumulative'), 'Shared two days after, it is within 10 working days');

-- ===== less often than every year (19 TAC 150.1003(l)) =====
select pg_temp.as_user(:'SPC');
select t_ok(elevate_scope_set(:'e1', 'Less frequent') ->> 'reason' like '%does not offer%', 'Off unless the district offers it');
reset role;
update settings set value = '"yes"' where key = 'elevate_less_frequent_offered';
set role authenticated;
select t_ok(elevate_scope_set(:'e1', 'Less frequent') ->> 'reason' like '%not agreed in writing%', 'The teacher agrees in writing first');
select pg_temp.as_user(:'PRN');
select t_ok(not t_allowed(elevate_consent(:'e1', 'Less-frequent appraisal')), 'Only the teacher agrees to a less-frequent year');
select pg_temp.as_user(:'TCH');
select t_ok(t_allowed(elevate_consent(:'e1', 'Less-frequent appraisal')) and (elevate_evaluation(:'e1') -> 'less_frequent' -> 'why' ->> 0) like '%no earlier full T-TESS appraisal%',
            'Tia agrees, and sees why the conditions are not met');
select pg_temp.as_user(:'SPC');
select t_ok(elevate_scope_set(:'e1', 'Less frequent') ->> 'reason' like '%conditions in 19 TAC 150.1003(l) are not met%', 'The office cannot record it when the conditions are not met');

-- ===== the office's calendar, and what the office may open (P7) =====
select t_ok((elevate_calendar() ->> 'office')::boolean and (select count(*) >= 1 from jsonb_array_elements(elevate_calendar() -> 'due') x where x ->> 'employee' = 'Tia Cole')
        and (select count(*) = 1 from jsonb_array_elements(elevate_calendar() -> 'administrators') x where x ->> 'name' = 'Paz Ruiz' and x ->> 'last_closed' is null)
        and (select (x ->> 'calendar_late')::boolean = false from jsonb_array_elements(elevate_calendar() -> 'cycles') x),
            'The office sees what is due, the calendar given on time, and Paz, a principal with no closed appraisal in 15 months (Educ. Code 21.354(d))');
select pg_temp.as_user(:'TCH');
select t_ok(not (elevate_calendar() ->> 'office')::boolean and elevate_calendar() -> 'administrators' = 'null'::jsonb and (select bool_and(x ->> 'employee' = 'Tia Cole') from jsonb_array_elements(elevate_calendar() -> 'due') x),
            'A teacher sees only her own dates');
select pg_temp.as_user(:'SPC');
select t_ok((elevate_evaluation(:'e1') ->> 'role') = 'tracker' and (elevate_evaluation(:'e1') ->> 'status') is not null and jsonb_array_length(elevate_evaluation(:'e1') -> 'deadlines' -> 'items') >= 1
        and not (elevate_evaluation(:'e1') ?| array['domains', 'visits', 'evidence', 'goals', 'growth', 'responses', 'changed'])
        and not t_allowed(elevate_observation(:'o1')) and not t_allowed(elevate_report(:'e2')),
            'By default the office tracks each appraisal''s stage and dates and opens none of it: no visit, evidence, goal, rating, answer or report (Educ. Code 21.355)');
select t_ok((select x ->> 'reason' is null and x ->> 'status' is not null from jsonb_array_elements(elevate_evaluation(:'e2') -> 'second_appraisals') x limit 1),
            'It sees that a second appraisal was asked for, not why');
reset role;
update settings set value = '"open"' where key = 'elevate_office_reads';
set role authenticated;
select t_ok((elevate_evaluation(:'e1') ->> 'role') = 'office' and elevate_evaluation(:'e1') ? 'domains', 'A district that sets the office to open sees the appraisal');
reset role;
update settings set value = '"track_only"' where key = 'elevate_office_reads';
