-- A substitute's confirmed days reach payroll, and grant-paid staff sign for the time they worked (0322). People,
-- places and pay are made up.
-- fixture: shared (accounts INST, fund 199, and T1, fund 211)
\set A 'a0000000-0000-0000-0000-000000000001'
\set DIR '00000000-0000-0000-0000-000000000021'
\set SPEC '00000000-0000-0000-0000-000000000022'
\set PRIN '00000000-0000-0000-0000-000000000024'
\set TEA '00000000-0000-0000-0000-000000000025'
\set SUB '00000000-0000-0000-0000-000000000026'
\set OPRIN '00000000-0000-0000-0000-000000000027'
\set AIDE '00000000-0000-0000-0000-000000000028'
\set PAT '00000000-0000-0000-0000-000000000029'
reset role;
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr', 'business_office', 'campus'], null);
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(20, 29) n on conflict do nothing;
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'DIR', :'DIR', 'Hal Director', 'HR Director', 3, 'E-21'), (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-22'),
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'E-24'), (:'TEA', :'TEA', 'Tina Teacher', 'Teacher', 1, 'E-25'),
  (:'SUB', :'SUB', 'Sue Bell', 'Substitute', 1, 'E-26'), (:'OPRIN', :'OPRIN', 'Opal Other', 'Principal', 3, 'E-27'),
  (:'AIDE', :'AIDE', 'Ada Aide', 'Aide', 1, 'E-28'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'E-29');
update org_units set head_person = :'DIR' where id = 'human_resources';
insert into records (kind, key, name) select 'location', 'MAE', 'Maple Elementary' where not exists (select 1 from records where kind = 'location' and key = 'MAE');
insert into org_units (id, name, kind, reports_to, location) values ('campus_rbe', 'Riverbend Elementary', 'campus', 'cao', t_rec('location', 'RBE')), ('campus_mae', 'Maple Elementary', 'campus', 'cao', t_rec('location', 'MAE')),
  ('payroll', 'Payroll', 'department', 'cfo', null) on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'human_resources', 'Director'), (:'SPEC', 'human_resources', 'Specialist'),
  (:'PRIN', 'campus_rbe', 'Principal'), (:'OPRIN', 'campus_mae', 'Principal'), (:'PAT', 'payroll', 'Specialist');
select _hr_week_start(_hr_local_today()) - 21 as w0, _hr_week_start(_hr_local_today()) - 14 as w1, _hr_week_start(_hr_local_today()) - 7 as w2, _hr_local_today() + 1 as tmr \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'DIR', false);
select save_work_calendar('260X', extract(year from :'w1'::date - 60)::int || '-' || extract(year from :'w1'::date - 60)::int + 1, 'Twelve-month staff', :'w1'::date - 60, :'w1'::date + 280, array[]::date[], :'w1'::date - 30);
select save_position('P-1', 'Principal', 'RBE', null, '260X');
select save_position(c, 'Staff', 'RBE', null, '260X', 1, a, null, null, null, 'P-1') from (values ('T-1', 'INST'), ('A-1', 'INST')) x(c, a);
select set_config('request.jwt.claim.sub', :'SPEC', false);
select record_background_check(p, :'w1'::date - 90, 'Cleared'), record_registry_check(p, :'w1'::date - 90, 'Not listed') from unnest(array[:'PRIN', :'TEA', :'AIDE']::uuid[]) p;
select set_config('request.jwt.claim.sub', :'DIR', false);
select hire_employee(:'PRIN', 'P-1', :'w1'::date - 60);
select hire_employee(:'TEA', 'T-1', :'w1'::date - 60, 'Full time', 'Salaried', 'Exempt');
select hire_employee(:'AIDE', 'A-1', :'w1'::date - 60, 'Full time', 'Hourly', 'Nonexempt');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select (enter_pay_rate(:'AIDE', '260X', :'w1'::date - 60, 'Aide scale', null, 20.00)) ->> 'id' as r \gset
select set_config('request.jwt.claim.sub', :'DIR', false);
select approve_pay_rate(:'r');

-- ===== A substitute's days =====
reset role;
insert into sub_jobs (id, job_no, absent_person, campus, kind, title, starts, ends, portion, pay_rate, status, assigned_sub, posted_by)
  values ('00000000-0000-0000-0000-00000000005b', 'SJ-1', :'TEA', t_rec('location', 'RBE'), 'Teacher', 'Grade 3', :'w2'::date + 1, :'w2'::date + 5, 'Full day', 120, 'Filled', :'SUB', :'PRIN');
\set JOB '00000000-0000-0000-0000-00000000005b'
set role authenticated;
select set_config('request.jwt.claim.sub', :'OPRIN', false);
select t_ok(not t_allowed(confirm_sub_day(:'JOB', :'w2'::date + 1)), 'Another campus can''t confirm her days');
select set_config('request.jwt.claim.sub', :'SUB', false);
select t_ok(not t_allowed(confirm_sub_day(:'JOB', :'w2'::date + 1)), 'Nor can the substitute');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(((confirm_sub_day(:'JOB', :'w2'::date + 1)) ->> 'amount')::numeric = 120, 'Her principal confirms Monday at the job''s daily rate');
select t_ok((confirm_sub_day(:'JOB', :'w2'::date + 1)) ->> 'reason' = 'That day is already confirmed.', 'once');
select t_ok((confirm_sub_day(:'JOB', :'w2'::date + 2, true, 'Half day')) ->> 'reason' like 'The job was posted as a full day%', 'A half day on a full-day job needs a reason');
select t_ok(((confirm_sub_day(:'JOB', :'w2'::date + 2, true, 'Half day', 'Left at noon')) ->> 'amount')::numeric = 60, 'and pays half');
select t_ok((confirm_sub_day(:'JOB', :'w2'::date + 3, false, null, 'Did not come')) ->> 'worked' = 'false', 'A day not worked is recorded and pays nothing');
select t_ok(not t_allowed(confirm_sub_day(:'JOB', :'w2'::date + 6)), 'A day outside the job is refused');
reset role;
select t_ok((select count(*) = 2 and sum(amount) = 180 and bool_and(account = t_rec('account_code', 'INST')) from pay_items where person = :'SUB' and code = 'SUB'),
  'Payroll holds $180, charged to the absent teacher''s own account');
select id as d2 from sub_days where day = :'w2'::date + 2 \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(t_allowed(undo_sub_day(:'d2', 'She stayed all day')) and t_allowed(confirm_sub_day(:'JOB', :'w2'::date + 2)), 'A day is taken back and confirmed again');
reset role;
select t_ok((select sum(amount) = 240 from pay_items where person = :'SUB' and status = 'Approved'), 'and payroll holds $240');
update settings set value = '"SUP"' where key = 'subs_pay_account';
set role authenticated;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select confirm_sub_day(:'JOB', :'w2'::date + 4);
reset role;
select t_ok(exists (select 1 from pay_items where person = :'SUB' and account = t_rec('account_code', 'SUP')), 'A district can pay substitutes from one account');
set role authenticated;
select set_config('request.jwt.claim.sub', :'SUB', false);
select t_ok((select count(*) = 5 from sub_days), 'She sees her own days');
select set_config('request.jwt.claim.sub', :'TEA', false);
select t_ok(not exists (select 1 from sub_days), 'and the teacher she filled in for does not');

-- ===== Grant time records =====
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok(not t_allowed(save_pay_split(:'TEA', :'w1', '[{"account": "INST", "percent": 60}, {"account": "T1", "percent": 30}]')), 'A split adds up to 100');
select save_pay_split(p, :'w1', '[{"account": "INST", "percent": 60}, {"account": "T1", "percent": 40}]') from unnest(array[:'TEA', :'AIDE']::uuid[]) p;
reset role;
select t_ok((select count(*) = 2 from payroll_people where splits is not null), 'Payroll hears the split by event');
insert into grants (id, name, fund, funding_source, period_start, period_end, award_amount) values ('TITLE1', 'Title I, Part A', '211', 'Federal through the state', :'w1'::date - 200, :'w1'::date + 200, 500000);
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select correct_punch(:'AIDE', ((:'w1'::date + d) + time '08:00') at time zone 'America/Chicago', 'In', 'Sheet'), correct_punch(:'AIDE', ((:'w1'::date + d) + time '16:00') at time zone 'America/Chicago', 'Out', 'Sheet') from generate_series(1, 5) d;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok((build_grant_time_records(:'w1', current_date + 5)) ->> 'reason' like 'The period has to be over%', 'A record says what was done, so the period has to be over');
select b ->> 'built' as built, b ->> 'weeks_open' as open from (select build_grant_time_records(:'w1', :'w2'::date - 1) b) x \gset
select t_ok(:built = 1 and :open = 1, 'The teacher''s is drafted; the aide''s waits for their week to be approved');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select approve_timesheet(id) from timesheets where person = :'AIDE' and week_start = :'w1';
select set_config('request.jwt.claim.sub', :'SPEC', false);
select build_grant_time_records(:'w1', :'w2'::date - 1);
select t_ok((select basis = 'Approved hours' and (select sum((x ->> 'hours')::numeric) = 40 from jsonb_array_elements(lines) x) from grant_time_records where person = :'AIDE' and status = 'To sign'), 'The aide''s comes from 40 approved hours');
select t_ok((select basis = 'Planned split' and (select bool_or(x ->> 'grant' = 'Title I, Part A') from jsonb_array_elements(lines) x) from grant_time_records where person = :'TEA' and status = 'To sign'),
  'The teacher''s starts from the planned split and names the grant');
select id as gt from grant_time_records where person = :'TEA' and status = 'To sign' \gset
select t_ok(not t_allowed(sign_grant_time(:'gt')), 'No one signs for someone else');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((confirm_grant_time(:'gt', true)) ->> 'reason' like 'They haven''t signed%', 'It isn''t confirmed before it is signed');
select set_config('request.jwt.claim.sub', :'TEA', false);
select t_ok((sign_grant_time(:'gt', '{"INST": 50, "T1": 40}')) ->> 'reason' like 'The percents add up to 90%', 'What they enter adds up to 100');
select t_ok((sign_grant_time(:'gt', '{"INST": 75, "T1": 25}')) ->> 'differs' = 'true', 'The teacher corrects it to the work they did, and signs');
select t_ok(not t_allowed(confirm_grant_time(:'gt', true)), 'No one confirms their own record');
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((confirm_grant_time(:'gt', false)) ->> 'reason' like 'Say what%', 'Sending it back needs a reason');
select t_ok((confirm_grant_time(:'gt', true)) ->> 'differs' = 'true', 'The supervisor confirms it');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select t_ok((build_grant_time_records(:'w1', :'w2'::date - 1)) ->> 'already_signed' = '1', 'Drafting again leaves signed records alone');
select t_ok(t_allowed(settle_grant_time(:'gt', 'Journal entry JE-12')), 'HR records how the charge was corrected');
select t_ok(not t_allowed(settle_grant_time(:'gt', 'Journal entry JE-12')), 'once');
select set_config('request.jwt.claim.sub', :'OPRIN', false);
select t_ok(not exists (select 1 from grant_time_records), 'Other supervisors can''t see the records');

-- ===== What the screens read, and the work list (0323) =====
reset role; update settings set value = '"SUP"' where key = 'subs_pay_account'; set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(stack_parts('campus') ? 'supervisor', 'A supervisor''s menu shows My team');
select team_time_app() as tm \gset
select t_ok((:'tm'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'tm'::jsonb -> 'people') = 2, 'My team lists the two people who report to this principal');
select t_ok(position('"rate"' in (:'tm'::jsonb -> 'weeks')::text) = 0, 'A week on My team carries no pay');
select t_ok(jsonb_array_length(sub_days_app() -> 'waiting') = 1 and jsonb_array_length(sub_days_app() -> 'confirmed') = 4, 'Friday''s substitute is still to confirm');
select set_config('request.jwt.claim.sub', :'TEA', false);
select t_ok(not (stack_parts('campus') ? 'supervisor') and not (team_time_app() ->> 'allowed')::boolean, 'Someone with no one under them has no My team');
select t_ok(not (hr_jobs_app() ->> 'allowed')::boolean and not (sub_days_app() ->> 'allowed')::boolean, 'nor HR''s screens');
select my_time() as mt \gset
select t_ok(:'mt'::jsonb ->> 'tracked' = 'false' and jsonb_array_length(:'mt'::jsonb -> 'grant_records') = 1, 'Exempt staff still see their grant time records in My time');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select hr_jobs_app() as hj \gset
select t_ok((:'hj'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'hj'::jsonb -> 'splits') = 2 and jsonb_array_length(:'hj'::jsonb -> 'grant_records') = 2, 'HR reads splits and grant records in one place');

-- the aide's record is still to sign: it waits in the work list, and then in the supervisor's
select set_config('request.jwt.claim.sub', :'AIDE', false);
select x ->> 'key' as sk from (select x from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'people.grant_time_sign') y \gset
select t_ok(:'sk' like 'sign:%', 'The aide''s record waits in the aide''s work list');
select t_ok((my_work_review('people.grant_time_sign', :'sk') -> 'review' -> 'rec' ->> 'tone') = 'ok', 'with a card that says what it is based on');
reset role;
select t_ok(_face_id_step('people.grant_time_sign', :'sk') = 'sign_grant_time' and _face_id_step('people.timesheets', 'approve:x') = 'approve_timesheet' and _face_id_step('people.extra_duty', 'confirm:x') is null,
  'On the phone, signing and approving take Face ID; confirming finished work is entered with its day');
select jsonb_build_object('person', :'AIDE', 'approval_source', 'people.grant_time_sign', 'approval_key', :'sk', 'approval_values', jsonb_build_object('percents', '{"INST": 70, "T1": 30}'::jsonb)) as rc \gset
select set_config('request.jwt.claim.sub', :'TEA', false);
select t_ok(not (_approval_verified(jsonb_populate_record(null::release_challenges, :'rc')) ->> 'allowed')::boolean, 'A Face ID check made for someone else signs nothing');
select set_config('request.jwt.claim.sub', :'AIDE', false);
select t_ok((_approval_verified(jsonb_populate_record(null::release_challenges, :'rc')) ->> 'face_id')::boolean, 'Once the phone''s check passes, the record is signed');
select t_ok((select signed_with like '%Face ID' and differs and lines -> 0 ->> 'percent' = '70' from grant_time_records where 'sign:' || id = :'sk'), 'with the percents corrected on the phone, and says how');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'people.grant_time_confirm') and
            exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'employee.sub_days'), 'The principal''s list has the record to confirm and the substitute''s day');
select t_ok(jsonb_array_length(my_work() -> 'unavailable') = 0, 'and nothing in the list failed to load');
-- a week and a request to decide
select correct_punch(:'AIDE', ((:'w0'::date + 1) + time '08:00') at time zone 'America/Chicago', 'In', 'Sheet'), correct_punch(:'AIDE', ((:'w0'::date + 1) + time '12:00') at time zone 'America/Chicago', 'Out', 'Sheet');
select set_config('request.jwt.claim.sub', :'AIDE', false);
select request_extra_duty(:'AIDE', 'Science night', :'tmr', :'tmr', null, 3);
select set_config('request.jwt.claim.sub', :'PRIN', false);
select t_ok((select count(*) = 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'people.timesheets' and x ->> 'title' like 'Approve Ada Aide''s timesheet for the week of%'), 'The aide''s other week is a to-do of its own');
select x ->> 'key' as ek from (select x from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'people.extra_duty') y \gset
select t_ok((my_work_review('people.extra_duty', :'ek') -> 'review' -> 'rec' -> 'reasons' -> 1 ->> 'text') like 'These hours count toward overtime%', 'and the request''s card warns about overtime');
select t_ok((select bool_or(x ->> 'key' = :'ek') from jsonb_array_elements(my_work() -> 'items') x) and jsonb_array_length(my_work() -> 'unavailable') = 0, 'Each opens its card');
