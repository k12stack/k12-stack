-- Payroll with Human Resource off (0524): people, pay and hours load from sheets, a second person approves who is paid, and a pay
-- run has them in it. With Human Resource on, both sheets are refused.
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values
  ('24000000-0000-0000-0000-0000000000a1', 'owner@onlyfinance-isd.example', now(), false), ('24000000-0000-0000-0000-0000000000b1', 'payroll@onlyfinance-isd.example', now(), false),
  ('24000000-0000-0000-0000-0000000000b2', 'teacher@onlyfinance-isd.example', now(), false);
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"24000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Fay Owner"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows jsonb) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
select set_config('k12.org', '', false);
set role authenticated;
select pg_temp.in_('a1', 'owner@onlyfinance-isd.example');
select t_ok(t_allowed(create_organization('OnlyFinance ISD', '{business_office}', true)), 'A district signs up for Business and Finance and nothing else');
select t_ok((name_cfo('Fay Chief', 'cfo@onlyfinance-isd.example') ->> 'turned_on')::boolean, 'and it turns on when the CFO is named');
select t_ok(jsonb_path_exists(my_import_kinds('business_office'), '$.kinds[*] ? (@.kind == "bank_statement_lines")'), 'Its Import offers Bank statement lines, where Bank reconciliation sends people');
reset role;
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'payroll_people_waiting' and column_name ~* 'ssn|social|bank|routing'), 'The people and pay list has no place for a Social Security or bank account number');
select t_ok(not exists (select 1 from import_kinds, jsonb_array_elements(columns) c where kind in ('payroll_people', 'payroll_hours') and c ->> 'name' ~* 'ssn|social|bank|routing'), 'and neither do the sheets');
set role authenticated;
select pg_temp.hat('System Architect');
select string_agg(id, ',') as units from org_units \gset
select t_ok(pg_temp.loaded('people', jsonb_build_array(jsonb_build_object('email', 'payroll@onlyfinance-isd.example', 'full_name', 'Pam Yates', 'level', '1', 'employee_id', 'E1', 'department', (select department_id from catalog_departments where stack_id = 'payroll' limit 1), 'job_title', 'Specialist'),
  jsonb_build_object('email', 'teacher@onlyfinance-isd.example', 'full_name', 'Tia Reed', 'level', '1', 'employee_id', 'E2'), jsonb_build_object('email', 'cook@onlyfinance-isd.example', 'full_name', 'Cam Diaz', 'level', '1', 'employee_id', 'E3'))) = 'Committed', 'Staff load');
select pg_temp.hat('Director');
select t_ok(pg_temp.loaded('account_codes', '[{"key":"SAL-TCH","name":"Teacher salaries","code":"199-11-6119.00-001-811"}]') = 'Committed' and pg_temp.loaded('pay_groups', '[{"id":"MONTHLY","name":"Monthly","frequency":"monthly","pay_type":"Salaried"},{"id":"HOURLY","name":"Hourly","frequency":"biweekly","pay_type":"Hourly"}]') = 'Committed', 'and pay groups');

-- ===== People and pay: sent by one, approved by another =====
select pg_temp.in_('b1', 'payroll@onlyfinance-isd.example');
select t_ok(pg_temp.loaded('payroll_people', '[{"employee_id":"E2","pay_group":"MONTHLY","pay_type":"Salaried","check_amount":"4875.00","checks_left":"8","account_key":"SAL-TCH","trs_member":"yes"},{"employee_id":"E3","pay_group":"HOURLY","pay_type":"Hourly","hourly_rate":"16.40","account_key":"SAL-TCH"}]') = 'Committed', 'Payroll sends who is paid, and how much');
select t_ok(pg_temp.loaded('payroll_people', '[{"employee_id":"E1","pay_group":"MONTHLY","check_amount":"9999","checks_left":"8"}]') <> 'Committed', 'Nobody loads their own pay');
select t_ok(pg_temp.loaded('payroll_people', '[{"employee_id":"E2","pay_group":"HOURLY","check_amount":"10","checks_left":"8"}]') ~ 'is for hourly staff', 'A salary in an hourly group is refused');
select payroll_people_files() as f \gset
select t_ok(jsonb_array_length(:'f'::jsonb -> 'files') = 1 and (:'f'::jsonb #>> '{files,0,waiting}')::int = 2 and :'f'::jsonb #>> '{files,0,no}' is not null, 'Two people wait, and the sender may not approve them');
select t_ok(not t_allowed(decide_payroll_people((:'f'::jsonb #>> '{files,0,file}')::uuid, true)), 'nor does it anyway');
select t_ok((select count(*) from payroll_people) = 0, 'Until then payroll pays nobody from it');
select t_ok(pg_temp.loaded('payroll_hours', '[{"employee_id":"E3","week_end":"2026-12-19","regular_hours":"38.5"}]') ~ 'second person approve', 'and takes no hours for them');
select pg_temp.in_('a1', 'owner@onlyfinance-isd.example');
select t_ok(payroll_people_files() #>> '{files,0,no}' is null and payroll_people_files() #>> '{files,0,people,1,pay}' = '$4,875.00 × 8', 'The Director sees each amount');
select t_ok((decide_payroll_people((:'f'::jsonb #>> '{files,0,file}')::uuid, true) ->> 'decided')::int = 2, 'and approves the file');
select t_ok((select count(*) = 2 from payroll_people where status = 'Active' and pay_group is not null), 'Payroll has its people');

-- ===== Hours, and a run with people in it =====
select pg_temp.in_('b1', 'payroll@onlyfinance-isd.example');
select t_ok(pg_temp.loaded('payroll_hours', '[{"employee_id":"E3","week_end":"2026-12-19","regular_hours":"40","overtime_hours":"2"}]') = 'Committed', 'Approved hours load');
select t_ok(pg_temp.loaded('payroll_hours', '[{"employee_id":"E3","week_end":"2026-12-19","regular_hours":"38.5","overtime_hours":"0"}]') = 'Committed', 'and so does the same week again');
select t_ok((select sum(regular_hours) = 38.5 and sum(overtime_hours) = 0 from pay_hours), 'which replaces itself');
select t_ok(pg_temp.loaded('payroll_hours', '[{"employee_id":"E3","week_end":"2026-12-12","regular_hours":"44"}]') ~ 'overtime_hours', 'More than 40 regular hours is refused');
select t_ok(pg_temp.loaded('payroll_hours', '[{"employee_id":"E2","week_end":"2026-12-19","regular_hours":"40"}]') ~ 'paid a salary', 'and so are hours for someone on a salary');
select draft_pay_run('HOURLY', current_date) as r1 \gset
select draft_pay_run('MONTHLY', current_date) as r2 \gset
select t_ok(t_allowed(:'r1'::jsonb) and t_allowed(:'r2'::jsonb), 'Two runs are drafted');
select t_ok((select sum(amount) from pay_run_lines where kind = 'earning' and code = 'REG' and hours is not null) = round(38.5 * 16.40, 2) and not exists (select 1 from pay_run_lines where explanation ~ 'HR approved'), 'The hourly run pays 38.5 hours at $16.40, and nothing says HR approved it');
select t_ok((select max(amount) from pay_run_lines where kind = 'earning') = 4875 and exists (select 1 from pay_run_lines where explanation ~ 'People and pay file'), 'and the monthly run pays $4,875.00, saying where the number came from');

-- ===== Human Resource on: its word is the only one =====
select pg_temp.in_('a1', 'owner@onlyfinance-isd.example'); select pg_temp.hat('System Architect');
select t_ok(t_allowed(add_stacks('{hr}')), 'The district adds Human Resource');
select pg_temp.in_('b1', 'payroll@onlyfinance-isd.example');
select t_ok(pg_temp.loaded('payroll_people', '[{"employee_id":"E2","pay_group":"MONTHLY","check_amount":"1","checks_left":"8"}]') ~ 'Human Resource is on' and pg_temp.loaded('payroll_hours', '[{"employee_id":"E3","week_end":"2026-12-12","regular_hours":"4"}]') ~ 'Human Resource is on', 'and both sheets are closed');
select pg_temp.in_('b2', 'teacher@onlyfinance-isd.example');
select t_ok(not t_allowed(payroll_people_files()), 'A teacher sees none of it');
