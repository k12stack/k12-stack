-- Ending access when someone leaves (0350, docs/work-orders/2026-12-22-end-access.md). Each numbered case is one the work
-- order names. Before 0350 cases 1, 2, 3, 6 and 7 failed. People are made up.
\set A 'a0000000-0000-0000-0000-000000000001'
\set ARCH '00000000-0000-0000-0000-000000000001'
\set DIR  '00000000-0000-0000-0000-000000000021'
\set MGR  '00000000-0000-0000-0000-000000000022'
\set SPEC '00000000-0000-0000-0000-000000000023'
\set LEE  '00000000-0000-0000-0000-000000000025'
\set COV  '00000000-0000-0000-0000-000000000026'
\set DOT  '00000000-0000-0000-0000-000000000027'
\set HAT  '00000000-0000-0000-0000-000000000028'
\set OLD  '00000000-0000-0000-0000-000000000029'
\set SPV  '00000000-0000-0000-0000-000000000024'
reset role;
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr', 'business_office'], null);
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(21, 29) n where n <> 28;
insert into people (id, auth_user_id, full_name, title, level, employee_id, email) values
  (:'DIR', :'DIR', 'Hal Director', 'Director of Human Resources', 3, 'E-21', 'hal@district.example'),
  (:'MGR', :'MGR', 'Mia Manager', 'HR Manager', 2, 'E-22', 'mia@district.example'),
  (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-23', 'sid@district.example'),
  (:'SPV', :'SPV', 'Sue Supervisor', 'Supervisor', 2, 'E-24', 'sue@district.example'),
  (:'LEE', :'LEE', 'Lee Leaver', 'HR Manager', 2, 'E-25', 'lee@district.example'),
  (:'COV', :'COV', 'Cov Covering', 'HR Clerk', 1, 'E-26', 'cov@district.example'),
  (:'DOT', :'DOT', 'Dot Dismissed', 'Custodian', 1, 'E-27', 'dot@district.example'),
  (:'HAT', null, 'Lee Leaver', 'Second record', 3, 'E-28', 'lee.second@district.example'),
  (:'OLD', :'OLD', 'Ola Olden', 'Custodian', 1, 'E-29', 'ola@district.example');
update org_units set head_person = :'DIR' where id = 'human_resources';
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'human_resources', 'Director'), (:'MGR', 'human_resources', 'Manager'),
  (:'SPEC', 'human_resources', 'Specialist'), (:'LEE', 'human_resources', 'Manager'), (:'COV', 'human_resources', 'Clerk');
insert into guardians (auth_user_id, full_name, email) values (:'LEE', 'Lee Leaver', 'lee.home@family.example');
insert into hr_employees (person, hire_date, flsa, pay_type) values (:'LEE', current_date - 400, 'Nonexempt', 'Hourly'), (:'DOT', current_date - 400, 'Nonexempt', 'Hourly'),
  (:'OLD', current_date - 400, 'Nonexempt', 'Hourly'), (:'MGR', current_date - 400, 'Exempt', 'Salaried');
create or replace function pg_temp.act(p uuid) returns void language sql as $$ select set_config('request.jwt.claim.sub', p::text, false) $$;
create or replace function pg_temp.today() returns date language sql as $$ select (now() at time zone 'America/Chicago')::date $$;

set role authenticated;
select pg_temp.act(:'DIR');
select save_position('H-1', 'Supervisor', null, null, null), save_position('H-2', 'HR Manager', null, null, null, 1, null, null, null, null, 'H-1'),
       save_position('H-3', 'Custodian', null, null, null, 1, null, null, null, null, 'H-1'), save_position('H-4', 'Custodian', null, null, null, 1, null, null, null, null, 'H-1');
reset role;
insert into position_assignments (position, person, starts) select p.id, x.who, current_date - 400 from positions p join (values ('H-1', :'SPV'::uuid), ('H-2', :'LEE'), ('H-3', :'DOT'), ('H-4', :'OLD')) x(code, who) on x.code = p.code;
update positions set status = 'Filled' where code like 'H-%';

-- ===== Who may do it =====
set role authenticated;
select pg_temp.act(:'SPEC');
select t_ok(not t_allowed(record_departure_notice(:'LEE', pg_temp.today(), pg_temp.today() + 14, 'Resignation')) and not t_allowed(end_access_now(:'LEE', 'Termination'))
  and not t_allowed(pause_access(:'LEE', 'x')) and not t_allowed(resume_access(:'LEE')) and not t_allowed(change_last_day(:'LEE', pg_temp.today())) and not t_allowed(cancel_notice(:'LEE')),
  'An HR Specialist can''t record notice, end access or pause it');
select pg_temp.act(:'MGR');
select t_ok(not t_allowed(end_access_now(:'MGR', 'Resignation')) and not t_allowed(pause_access(:'MGR', 'x')), 'No one ends or pauses their own access');
select t_ok((end_access_now(:'ARCH', 'Termination')) ->> 'reason' like 'The System Architect%', 'Human Resources can''t end the System Architect''s account');
select t_ok((record_departure_notice(:'LEE', pg_temp.today(), pg_temp.today() - 1, 'Resignation')) ->> 'reason' like '%has passed%', 'Notice needs a last day still to come');
select t_ok((record_departure_notice(:'LEE', pg_temp.today(), pg_temp.today() + 14, 'Bored')) ->> 'reason' like 'Reason is%', 'and a reason from the list');

-- ===== 4 and 5. Notice changes nothing until the last day; a changed mind leaves everything as it was =====
select t_ok(t_allowed(record_departure_notice(:'LEE', pg_temp.today() - 1, pg_temp.today() + 14, 'Resignation')), 'An HR Manager records two weeks'' notice');
select pg_temp.act(:'LEE');
select t_ok(current_person_id() = :'LEE', 'Lee still signs in');
select t_ok((my_hr() -> 'employee' ->> 'last_day')::date = pg_temp.today() + 14, 'and sees the last day on My HR');
reset role;
select t_ok((select status from hr_employees where person = :'LEE') = 'Active' and (select status from positions where code = 'H-2') = 'Filled', 'Lee''s status and position do not change');
select t_ok(_hr_time_employee(:'LEE') is null, 'Lee can still clock in');
select t_ok((select ends = pg_temp.today() + 14 from payroll_people where person = :'LEE'), 'Payroll already knows the last day');
select t_ok(exists (select 1 from events where name = 'people.employee.notice_given' and not payload ? 'reason'), 'What other departments read has no reason in it');
select t_ok(not exists (select 1 from events where name = 'people.employee.terminated'), 'Nobody is told Lee is gone');
set role authenticated;
select pg_temp.act(:'MGR');
select t_ok((change_last_day(:'LEE', pg_temp.today() + 21) ->> 'last_day')::date = pg_temp.today() + 21, 'The last day can move');
select t_ok((select count(*) from jsonb_array_elements(people_leaving() -> 'leaving')) = 1 and (people_leaving() -> 'leaving' -> 0 ->> 'days_left')::int = 21, 'People leaving shows Lee, 21 days left');
select t_ok(people_leaving() #>> '{leaving,0,flags}' like '%Named in person%' is false, 'and no warning that does not apply');
select t_ok(t_allowed(cancel_notice(:'LEE')) and not t_allowed(cancel_notice(:'LEE')), 'Notice can be taken back, once');
reset role;
select t_ok((select last_day is null and status = 'Active' from hr_employees where person = :'LEE') and (select ends is null and status = 'Active' from payroll_people where person = :'LEE'),
  'Then Human Resources and Payroll are as they were');

-- ===== Pausing is not ending =====
insert into push_subscriptions (person, endpoint, p256dh, auth) values (:'LEE', 'https://push.example/1', repeat('a', 87), repeat('b', 22));
set role authenticated;
select pg_temp.act(:'MGR');
select t_ok(not t_allowed(pause_access(:'LEE', ' ')) and t_allowed(pause_access(:'LEE', 'On leave while a complaint is looked into')), 'A pause needs a reason');
select pg_temp.act(:'LEE');
select t_ok(current_person_id() is null, 'A paused person is nobody on the server');
select t_ok((check_sign_in() ->> 'staff_ended') like 'Your staff access is paused%' and t_allowed(check_sign_in()), 'Lee is told, and stays signed in as a parent');
reset role;
select t_ok((select status from hr_employees where person = :'LEE') = 'Active' and (select status from positions where code = 'H-2') = 'Filled', 'Employment and position stay');
select notify(:'LEE', 'people.credential_expiring', '{"credential": "x", "expires": "y"}');
select t_ok(exists (select 1 from notifications where person = :'LEE') and not exists (select 1 from email_outbox where to_email = 'lee@district.example') and not exists (select 1 from push_outbox),
  'A notice waits in the app; nothing goes to an email or a phone');
set role authenticated;
select pg_temp.act(:'MGR');
select t_ok(jsonb_array_length(people_leaving() -> 'paused') = 1, 'Human Resources sees the pause');
select t_ok(t_allowed(resume_access(:'LEE')), 'and ends it');
select t_ok(jsonb_array_length(people_leaving() -> 'paused') = 0, 'so nobody is paused');
select pg_temp.act(:'LEE');
select t_ok(current_person_id() = :'LEE', 'Lee is back');

-- ===== 1, 2, 3, 7 and 8. The cut-off, with no job run =====
reset role;
insert into account_hats (auth_user_id, person_id, label, active) values (:'LEE', :'LEE', 'First', true), (:'LEE', :'HAT', 'Second', false);
insert into delegations (from_person, to_person, starts, ends) values (:'LEE', :'COV', current_date - 1, current_date + 60);
insert into ai_personal_keys (person, provider, model, key_cipher, last4) values (:'LEE', 'anthropic', 'x-model', '\x00', '1234');
insert into connection_tokens (person, provider, access_enc) values (:'LEE', 'google', 'x');
select t_ok(check_authority(:'COV', 'people.employee.hire', 'human_resources') is null, 'Cov approves in Lee''s name through a delegation');
delete from notifications;
set role authenticated;
select pg_temp.act(:'MGR');
select record_departure_notice(:'LEE', pg_temp.today(), pg_temp.today() + 3, 'Resignation');
reset role;
update staff_departures set ends_at = clock_timestamp() + interval '1 second' where person = :'LEE' and status = 'Planned';
set role authenticated;
select pg_temp.act(:'LEE');
select t_ok(current_person_id() = :'LEE', 'One second before the cut-off Lee''s session works');
select pg_sleep(1.2);
select t_ok(current_person_id() is null, '1. Just after it, the same open session is nobody, and no job has run');
select t_ok((select count(*) from people) = 0 or not exists (select 1 from hr_employees), 'and reads no staff records');
select switch_hat(:'HAT');
select t_ok(current_person_id() is null, '2. Lee''s second staff record is refused too');
select t_ok(current_guardian_id() is not null, 'Lee''s family account still answers');
select t_ok(t_allowed(check_sign_in()) and check_sign_in() ->> 'staff_ended' like 'Your staff access ended on %. For pay stubs or records, contact Human Resources.', 'and the sign-in screen says what happened');
reset role;
select t_ok(check_authority(:'COV', 'people.employee.hire', 'human_resources') is not null, '3. Cov can no longer approve in Lee''s name');
select t_ok(check_authority(:'LEE', 'people.employee.hire', 'human_resources') = 'You are not an active user.', 'nor can Lee');
select notify(:'LEE', 'people.credential_expiring', '{"credential": "x", "expires": "y"}');
select t_ok(not exists (select 1 from notifications where person = :'LEE') and not exists (select 1 from email_outbox where to_email = 'lee@district.example'), '7. No notice goes to Lee');
select t_ok(ai_key_for_call(:'A', :'LEE', 'personal') is null and not t_allowed(oauth_tokens_get(:'A', :'LEE', 'google')), 'The server won''t use Lee''s keys or connections');
select t_ok((select active from people where id = :'LEE') and (select status from hr_employees where person = :'LEE') = 'Active', '8. All of that with the hourly job still to come');

-- ===== The hourly clean-up =====
insert into mfa_people (auth_user_id) values (:'LEE');
select t_ok((hr_access_sweep() ->> 'ended')::int = 1 and (hr_access_sweep() ->> 'ended')::int = 0, 'The hourly job finishes it once');
select t_ok((select status from hr_employees where person = :'LEE') = 'Terminated' and (select status from positions where code = 'H-2') = 'Vacant', 'Employment ends and the position opens');
select t_ok((select count(*) from events where name = 'people.employee.terminated') = 1 and (select count(*) from events where name = 'people.employee.access_ended') = 1
  and exists (select 1 from events where name = 'people.position.vacated' and payload ->> 'position' = 'H-2'), 'and the other stacks are told, once');
select t_ok(not (select bool_or(active) from people where id in (:'LEE', :'HAT')), 'Both staff records are off');
select t_ok((select ends < current_date + 4 from role_assignments where person_id = :'LEE') and (select ends < current_date + 4 from delegations where from_person = :'LEE'), 'Roles and delegations have an end date and are kept');
select t_ok(not exists (select 1 from push_subscriptions where person = :'LEE') and not exists (select 1 from ai_personal_keys where person = :'LEE')
  and not exists (select 1 from connection_tokens where person = :'LEE') and not exists (select 1 from mfa_people where auth_user_id = :'LEE'), 'Keys, links and the second-step record are gone');

-- ===== End access now =====
set role authenticated;
select pg_temp.act(:'DOT');
select t_ok(t_allowed(set_time_pin('2580')) and current_person_id() = :'DOT', 'Dot works here');
select pg_temp.act(:'MGR');
select t_ok((end_access_now(:'DOT', '')) ->> 'reason' like 'Reason is%', 'End access now asks for a reason');
select t_ok(end_access_now(:'DOT', 'Termination', 'Walked out by the director') ->> 'status' = 'Ended', 'then works at once');
select pg_temp.act(:'DOT');
select t_ok(current_person_id() is null, 'Dot''s open session is over');
select t_ok(not t_allowed(check_sign_in()) and check_sign_in() ->> 'reason' like 'Your staff access ended on %' and (check_sign_in() ->> 'ended')::boolean, 'With no other account on the sign-in, it is refused and says why');
reset role;
select t_ok(not exists (select 1 from time_pins where person = :'DOT') and not t_allowed(_kiosk_who('E-27', '2580', null)), 'The clock PIN is gone');
set role authenticated;
select pg_temp.act(:'MGR');
select t_ok((select x ->> 'note' from jsonb_array_elements(people_leaving() -> 'left') x where x ->> 'name' = 'Dot Dismissed') = 'Walked out by the director', 'Human Resources sees who ended it and why');
select pg_temp.act(:'SPV');
select t_ok(not t_allowed(people_leaving()), 'A supervisor outside Human Resources does not');
select t_ok(not has_table_privilege('authenticated', 'staff_departures', 'select') and not has_table_privilege('authenticated', 'staff_pauses', 'select'), 'and no browser can read the tables');

-- ===== 6. Only a rehire turns them on =====
select pg_temp.act(:'ARCH');
select t_ok(save_person('dot@district.example', 'Dot Dismissed', 1) ->> 'warning' like '%stays off until Human Resources rehires them%', 'Saving Dot again works and says the access stays off');
select t_ok(not t_allowed(save_person('dot@district.example', 'Dot Dismissed', 1, null, null, true)), 'Asking for it on is refused');
reset role;
select _import_row('people', '{"email": "dot@district.example", "full_name": "Dot Dismissed", "level": "1"}');
select t_ok(not (select active from people where id = :'DOT'), 'Loading the staff file leaves Dot off');
set role authenticated;
select t_ok(t_allowed(save_person('sue@district.example', 'Sue Supervisor', 2, null, null, false)), 'The System Architect turns an account off by hand');
select t_ok(t_allowed(save_person('sue@district.example', 'Sue Supervisor', 2)), 'and saves it again later');
reset role;
select t_ok(not (select active from people where id = :'SPV'), 'It stays off until someone turns it on');
set role authenticated;
select t_ok(t_allowed(save_person('sue@district.example', 'Sue Supervisor', 2, null, null, true)), 'The System Architect turns it on');
select pg_temp.act(:'SPEC');
select record_background_check(:'LEE', current_date - 1, 'Cleared'), record_registry_check(:'LEE', current_date - 1, 'Not listed');
select pg_temp.act(:'MGR');
select t_ok((hire_employee(:'LEE', 'H-3', current_date) ->> 'rehired')::boolean, 'Human Resources rehires Lee on the same record');
reset role;
select t_ok((select active from people where id = :'LEE') and (select status = 'Active' and last_day is null from hr_employees where person = :'LEE'), 'The account is on again');
select t_ok(not exists (select 1 from role_assignments a where person_id = :'LEE' and assignment_active(a)) and check_authority(:'COV', 'people.employee.hire', 'human_resources') is not null, 'with none of the old roles or delegations');
select t_ok((select count(*) from staff_departures where person = :'LEE' and status = 'Rehired') = 1, 'and the first departure stays on file');
set role authenticated;
select pg_temp.act(:'LEE');
select t_ok(current_person_id() = :'LEE', 'Lee signs in');

-- ===== Someone marked Terminated before this existed =====
reset role;
update hr_employees set status = 'Terminated', last_day = current_date - 90 where person = :'OLD';
set role authenticated;
select pg_temp.act(:'OLD');
select t_ok(current_person_id() = :'OLD', 'Ola left in the past and can still sign in');
reset role;
select t_ok((hr_access_sweep() ->> 'left_before')::int = 1, 'The first run finds the account');
select t_ok(not (select active from people where id = :'OLD'), 'and ends it');
select t_ok((select how from staff_departures where person = :'OLD') = 'Before 0350' and (select count(*) from events where name = 'people.employee.terminated' and payload ->> 'person' = :'OLD') = 0,
  'and Human Resources sees it was from before; the other stacks are not told twice');

-- ===== terminate_employee keeps its name =====
insert into people (id, full_name, level, employee_id) values ('00000000-0000-0000-0000-000000000031', 'Tim Terms', 1, 'E-31'), ('00000000-0000-0000-0000-000000000032', 'Tia Terms', 1, 'E-32');
insert into hr_employees (person, hire_date) values ('00000000-0000-0000-0000-000000000031', current_date - 99), ('00000000-0000-0000-0000-000000000032', current_date - 99);
set role authenticated;
select pg_temp.act(:'MGR');
select t_ok(terminate_employee('00000000-0000-0000-0000-000000000031', pg_temp.today() + 5, 'Retirement') ->> 'status' = 'Leaving'
  and terminate_employee('00000000-0000-0000-0000-000000000031', pg_temp.today(), 'Retirement') ->> 'status' = 'Leaving', 'A last day ahead, today included, is notice');
select t_ok(terminate_employee('00000000-0000-0000-0000-000000000032', pg_temp.today() - 2, 'Resignation') ->> 'status' = 'Ended', 'One that has passed ends it now');

-- ===== 9. The district's own clock =====
reset role;
select t_ok(_access_end('2026-12-31') = '2027-01-01 06:00+00', 'December 31 ends at midnight Central, not at midnight UTC');
select t_ok(_access_end('2026-06-30') = '2026-07-01 05:00+00', 'and in summer time');
select t_ok(_access_end('2026-03-08') = '2026-03-09 05:00+00' and _access_end('2026-11-01') = '2026-11-02 06:00+00', 'On the days the clocks change the day still ends at midnight');
update settings set value = '17' where key = 'access_ends_hour';
select t_ok(_access_end('2026-12-31') = '2026-12-31 23:00+00' and _access_said(_access_end('2026-12-31')) = 'December 31, 2026 at 5:00 PM', 'A district can set an earlier hour');
update settings set value = '"America/Denver"' where key = 'district_timezone';
select t_ok(_access_end('2026-12-31') = '2027-01-01 00:00+00', 'or another time zone');

-- ===== Every line about a departure has code behind it, or says it does not =====
select t_ok(not exists (select 1 from subscriptions where pattern like 'people.employee.%' and handler is null and purpose not like 'Not built yet%'),
  'No stack is listed as acting on a departure with nothing behind it');
