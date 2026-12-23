-- The Employee Stack used by itself (0520): a district with only this stack loads its own calendar, positions, balances,
-- substitutes and training, and one day off goes from asked to approved to a substitute's confirmed day. No HR record opens.
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values
  ('20000000-0000-0000-0000-0000000000a1', 'owner@onlystaff-isd.example', now(), false), ('20000000-0000-0000-0000-0000000000b1', 'principal@onlystaff-isd.example', now(), false),
  ('20000000-0000-0000-0000-0000000000b2', 'teacher@onlystaff-isd.example', now(), false), ('20000000-0000-0000-0000-0000000000b3', 'office@onlystaff-isd.example', now(), false),
  ('20000000-0000-0000-0000-0000000000b4', 'sub@onlystaff-isd.example', now(), false);
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"20000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Ola Owner"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows jsonb) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
create function pg_temp.pid(p_mail text) returns uuid language sql as $$ select id from people where email = p_mail $$;
create function pg_temp.d(p_add int) returns text language sql as $$   -- a weekday at least p_add days ahead
  select to_char(g, 'YYYY-MM-DD') from generate_series(current_date + p_add, current_date + p_add + 4, interval '1 day') g where extract(isodow from g) < 6 order by g limit 1 $$;
-- What create_organization copies for a new district from 0500 on (role permissions, the campus roles)
create function pg_temp.copied() returns void language plpgsql security definer as $$
declare o uuid := (select id from public.organizations where slug = 'onlystaff-isd'); begin
  insert into public.role_capabilities (org_id, base, capability) select o, base, capability from public.role_capabilities where org_id = (select id from public.organizations where kind = 'demo' limit 1) on conflict do nothing;
  perform public._campus_setup(o); perform set_config('k12.org', '', false); end $$;
select set_config('k12.org', '', false);
set role authenticated;

select pg_temp.in_('a1', 'owner@onlystaff-isd.example');
select t_ok(t_allowed(create_organization('OnlyStaff ISD', '{campus}', true)), 'A district signs up for the Employee Stack and nothing else');
reset role; select pg_temp.copied(); set role authenticated;
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"}]') = 'Committed', 'with a school');
select t_ok(pg_temp.hat('System Architect') and t_allowed(save_org_unit('nes', 'Northside Elementary', 'campus', 'supt', null, 'NES')), 'on its org chart');
select t_ok(pg_temp.loaded('people', '[{"email":"principal@onlystaff-isd.example","full_name":"Pat Moss","level":"3","employee_id":"E1","department":"nes","job_title":"Principal"},
  {"email":"teacher@onlystaff-isd.example","full_name":"Tia Reed","level":"1","employee_id":"E2","department":"nes","job_title":"Teacher"},
  {"email":"office@onlystaff-isd.example","full_name":"Ora Finch","level":"1","employee_id":"E3","department":"nes","job_title":"Administrative Assistant"}]') = 'Committed', 'The System Architect loads the staff');

-- ===== The Director sets it up =====
select pg_temp.hat('Director');
select t_ok(my_capabilities('campus') ? 'campus.desk.manage', 'With Human Resource off, the Director sets up leave, substitutes and calendars');
select t_ok(jsonb_array_length(my_import_kinds('campus') -> 'kinds') = 8, 'and has eight sheets to do it with');
select t_ok(pg_temp.loaded('work_calendars', jsonb_build_array(jsonb_build_object('calendar_code', '187', 'school_year', '2026-2027', 'name', 'Teachers', 'first_day', to_char(current_date - 60, 'YYYY-MM-DD'), 'last_day', to_char(current_date + 200, 'YYYY-MM-DD'),
  'holidays', to_char(current_date + 100, 'YYYY-MM-DD') || '..' || to_char(current_date + 106, 'YYYY-MM-DD')))) = 'Committed', 'It loads a work calendar');
select t_ok((select count(*) = 0 from calendar_workdays where day between current_date + 100 and current_date + 106), 'and a week written as a range is a week off');
select t_ok(pg_temp.loaded('work_calendars', '[{"calendar_code":"X1","school_year":"2026-2027","name":"Bad","first_day":"2026-08-05","last_day":"2027-05-28","holidays":"Labor Day"}]') ~ 'Holidays are dates like', 'A holiday written in words is refused in words');
select t_ok(pg_temp.loaded('positions', '[{"code":"P-1","title":"Principal","campus_key":"NES","calendar_code":"187"},{"code":"T-1","title":"Teacher, Grade 3","campus_key":"NES","calendar_code":"187"},{"code":"O-1","title":"Office assistant","campus_key":"NES"}]') = 'Committed', 'and positions');
select t_ok(pg_temp.loaded('employees', '[{"employee_id":"E1","hire_date":"2019-08-05","position_code":"P-1"},{"employee_id":"E2","hire_date":"2021-08-05","position_code":"T-1"},{"employee_id":"E3","hire_date":"2020-08-05","position_code":"O-1"}]') = 'Committed', 'and who holds each one');
select t_ok(pg_temp.loaded('leave_balances', '[{"employee_id":"E2","leave_type":"LSL","days":"4","note":"Carried in"}]') = 'Committed', 'and leave balances');
select t_ok(pg_temp.loaded('substitutes', '[{"email":"sub@onlystaff-isd.example","full_name":"Sal Ives","phone":"281-555-0142","job_types":"Teacher","cleared_on":"2026-08-01"}]') = 'Committed', 'and a substitute');
select t_ok(pg_temp.loaded('training_requirements', '[{"id":"SAFE-1","title":"Safety basics","basis":"District practice","audience":"All staff","due_month":"10","due_day":"1","renews":"Yearly"}]') = 'Committed', 'and required training');
select t_ok(pg_temp.loaded('training_records', '[{"employee_id":"E2","training_id":"SAFE-1","completed_on":"2026-08-14"}]') = 'Committed', 'and who has finished it');
select t_ok(t_allowed(hr_subs()) and jsonb_array_length(hr_subs() -> 'subs') = 1, 'The Director sees the whole substitute pool');
select t_ok(t_allowed(set_setting('subs_quiet_start', '"20:00"')), 'and sets the rules for substitutes');

-- ===== What it does not open =====
select t_ok(not t_allowed(set_setting('hr_discipline_active_months', '6')), 'No other Human Resources setting');
select t_ok(not t_allowed(enter_pay_rate(pg_temp.pid('teacher@onlystaff-isd.example'), '187', current_date, 'x', 50000)), 'No pay rate');
select t_ok(pg_temp.loaded('pay_stubs', '[{"employee_id":"E2","pay_date":"2026-11-25","gross":"100","net":"90"}]') ~ 'HR', 'No pay stub');
select t_ok(not hr_staff(), 'The Director is not Human Resources staff');
select t_ok((select count(*) from hr_employees where person = pg_temp.pid('teacher@onlystaff-isd.example')) = 0 and (select count(*) from leave_ledger) = 0, 'and can''t read a person''s employment record or balance');
select t_ok(not t_allowed(adjust_leave(current_person_id(), 'LSL', 5, 'mine')), 'Nobody adds to their own leave');

-- ===== The first win: ask, approve, fill, confirm =====
select pg_temp.in_('b2', 'teacher@onlystaff-isd.example');
select t_ok(not my_capabilities('campus') ? 'campus.desk.manage' and not t_allowed(hr_subs()), 'A teacher has none of it');
select campus_request_absence(null, 'LSL', pg_temp.d(7)::date, null, 'Full day', null, true) as ask \gset
select t_ok(t_allowed(:'ask'::jsonb) and (:'ask'::jsonb ->> 'unpaid_days')::numeric = 0 and :'ask'::jsonb #>> '{sub_job,job_no}' is not null, 'A teacher asks for a day, it is covered by leave, and a substitute job posts');
select pg_temp.in_('b1', 'principal@onlystaff-isd.example');
select approve_absence((:'ask'::jsonb ->> 'id')::uuid) as yes \gset
select t_ok(t_allowed(:'yes'::jsonb) and (:'yes'::jsonb ->> 'unpaid_days')::numeric = 0 and :'yes'::jsonb #>> '{charged,LSL}' = '1', 'The principal approves it, and it is charged to the real balance, never read as unpaid');
select pg_temp.in_('b4', 'sub@onlystaff-isd.example');
select t_ok(t_allowed(sub_accept((select (j ->> 'id')::uuid from jsonb_array_elements(my_sub_home() -> 'open_jobs') j limit 1))), 'The substitute, who had signed in before anyone added them, takes the job');
reset role;   -- the day comes
update sub_jobs set starts = current_date, ends = current_date where assigned_sub is not null and org_id = (select id from organizations where slug = 'onlystaff-isd');
set role authenticated;
select pg_temp.in_('b1', 'principal@onlystaff-isd.example');
select (b ->> 'id') as job from jsonb_array_elements(campus_fill_board(current_date, current_date) -> 'jobs') b limit 1 \gset
select t_ok(t_allowed(confirm_sub_day(:'job', current_date)), 'With no payroll here, the principal confirms the day without an account code');
reset role;
select t_ok(exists (select 1 from events where name = 'people.extra_pay.approved' and org_id = (select id from organizations where slug = 'onlystaff-isd') and (payload ->> 'amount')::numeric > 0), 'and what is owed is announced for whoever pays substitutes');
set role authenticated;

-- ===== Absences the old program already has =====
select pg_temp.in_('a1', 'owner@onlystaff-isd.example');
select t_ok(pg_temp.loaded('absences_booked', jsonb_build_array(jsonb_build_object('employee_id', 'E2', 'leave_type', 'Local sick leave', 'starts', pg_temp.d(30), 'substitute_email', 'sub@onlystaff-isd.example'))) = 'Committed', 'An absence already booked loads with its substitute');
select t_ok(import_rows('absences_booked', jsonb_build_array(jsonb_build_object('employee_id', 'E2', 'leave_type', 'LSL', 'starts', pg_temp.d(30))), true, 'again.csv')::text ~ 'Already on file', 'and loading it again adds nothing');
reset role;
select t_ok((select count(*) = 1 from sub_jobs j join absences a on a.id = j.absence where a.starts = pg_temp.d(30)::date and j.status = 'Filled'), 'That job is filled, and no other substitute was asked');
set role authenticated;
select t_ok(pg_temp.loaded('absences_booked', '[{"employee_id":"E2","leave_type":"LSL","starts":"2026-01-05"}]') ~ 'still to come', 'Leave already taken is not loaded here');
select t_ok(campus_request_absence(pg_temp.pid('office@onlystaff-isd.example'), 'LSL', pg_temp.d(7)::date) ->> 'reason' ~ 'Work calendars sheet', 'Someone with no calendar: the message says which sheet to load');

-- ===== Someone the System Architect names =====
select t_ok(pg_temp.hat('System Architect') and t_allowed(set_person_capability(pg_temp.pid('office@onlystaff-isd.example'), 'campus.desk.manage', 'grant', 'Keeps leave for the district')), 'The System Architect names the person who keeps leave');
select pg_temp.in_('b3', 'office@onlystaff-isd.example');
select t_ok(pg_temp.loaded('leave_balances', '[{"employee_id":"E1","leave_type":"STPB","days":"3","note":"Carried in"}]') = 'Committed', 'and that person loads a balance');
select t_ok(pg_temp.loaded('leave_balances', '[{"employee_id":"E3","leave_type":"STPB","days":"30","note":"Mine"}]') <> 'Committed', 'but not their own');

-- ===== Human Resource is turned on: it all goes back to HR =====
select pg_temp.in_('a1', 'owner@onlystaff-isd.example'); select pg_temp.hat('System Architect');
select t_ok(t_allowed(add_stacks('{hr}')), 'The district adds the Human Resource Stack');
select pg_temp.in_('b3', 'office@onlystaff-isd.example');
select t_ok(not my_capabilities('campus') ? 'campus.desk.manage' and pg_temp.loaded('leave_balances', '[{"employee_id":"E1","leave_type":"STPB","days":"1","note":"x"}]') <> 'Committed', 'and the Employee side can load nothing of HR''s any more');
select t_ok(not t_allowed(hr_subs()) and not t_allowed(set_setting('subs_quiet_start', '"19:00"')), 'nor keep the pool or its rules');
