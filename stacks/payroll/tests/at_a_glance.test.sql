-- Payroll you can check at a glance (0602): a run against each person's last check, one person built again, back pay from the
-- approved rate, and what was withheld recorded as paid. People and pay are made up; the rates are the official ones 0257 loads.
-- fixture: shared (accounts INST, fund 199, and T1, fund 211)
\set CORA '00000000-0000-0000-0000-000000000003'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set PAD  '00000000-0000-0000-0000-0000000000e3'
\set SALLY '00000000-0000-0000-0000-0000000000e4'
\set HANK  '00000000-0000-0000-0000-0000000000e5'
\set W1   '00000000-0000-0000-0000-0000000000f1'
\set W2   '00000000-0000-0000-0000-0000000000f2'
\set W3   '00000000-0000-0000-0000-0000000000f3'
\set W4   '00000000-0000-0000-0000-0000000000f4'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'PAD'), (:'SALLY'), (:'HANK');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'),
  (:'PAD', :'PAD', 'Pia Dunn', 'Director of Payroll', 3, 'P-3'),
  (:'SALLY', :'SALLY', 'Sally Hart', 'Counselor', 1, 'E-1'), (:'HANK', :'HANK', 'Hank Cruz', 'Aide', 1, 'E-2');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'PAD', 'payroll', 'Director');
update authority_rules set department = 'payroll' where action like 'payroll.%';
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
update settings set value = 'true' where key = 'payroll_release_enabled';
select t_rec('account_code', 'INST') as inst, t_rec('account_code', 'T1') as t1 \gset

create or replace function pg_temp.week(ts uuid, who uuid, wk date, lines jsonb) returns bigint language sql as $$
  select _publish('people.timesheet.approved', jsonb_build_object('timesheet', ts, 'person', who, 'week_start', wk, 'week_end', wk + 6, 'lines', lines), null) $$;
create or replace function pg_temp.line(acct uuid, reg numeric, rate numeric, ot numeric default 0, otr numeric default null, ttl text default 'Regular work', cd text default 'REG', prem boolean default false, beyond boolean default false)
returns jsonb language sql as $$ select jsonb_build_object('account', acct, 'regular_hours', reg, 'regular_rate', rate, 'overtime_hours', ot, 'overtime_rate', coalesce(otr, rate * 1.5), 'title', ttl, 'code', cd, 'premium', prem, 'beyond_salary', beyond) $$;
select _publish('people.employee.hired', jsonb_build_object('person', :'SALLY', 'employee_id', 'E-1', 'starts', '2026-08-01', 'pay_type', 'Salaried', 'account', :'inst'), null);
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'SALLY', 'employee_id', 'E-1', 'pay_type', 'Salaried', 'check_amount', 5000, 'checks', 12, 'last_check', 5000, 'daily_rate', 270, 'first_check', '2026-09-30', 'account', :'inst'), null);
select _publish('people.employee.hired', jsonb_build_object('person', :'HANK', 'employee_id', 'E-2', 'starts', '2026-08-01', 'pay_type', 'Hourly', 'account', :'inst'), null);
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'HANK', 'employee_id', 'E-2', 'pay_type', 'Hourly', 'hourly_rate', 20, 'first_check', '2026-09-30', 'account', :'inst'), null);
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select save_pay_group('MONTHLY', 'Monthly', 'monthly', 'Salaried');
select assign_pay_group(p, 'MONTHLY') from unnest(array[:'SALLY', :'HANK']::uuid[]) p;
select set_trs_membership(p, true) from unnest(array[:'SALLY', :'HANK']::uuid[]) p;
reset role;


create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$ begin perform set_config('request.jwt.claim.sub', p::text, false); end $$;
create or replace function pg_temp.pay(d date, p1 uuid, p2 uuid) returns text language plpgsql as $$
declare r text; x jsonb;
begin
  perform pg_temp.who(p1); r := draft_pay_run('MONTHLY', d) ->> 'id'; x := submit_pay_run(r);
  perform pg_temp.who(p2); x := approve_pay_run(r); x := release_pay_run(r);
  if not (x ->> 'allowed')::boolean then raise exception 'not released: %', x; end if;
  return r;
end $$;
select _publish('people.pay_split.saved', jsonb_build_object('person', :'SALLY', 'starts', '2026-09-01', 'splits', '[{"account": "INST", "percent": 60}, {"account": "T1", "percent": 40}]'::jsonb), null);
select pg_temp.week(:'W1', :'HANK', '2026-09-06', jsonb_build_array(pg_temp.line(:'inst', 40, 20)));
set role authenticated;

-- ===== The first run, paid in bulk =====
select pg_temp.pay('2026-09-30', :'PAT', :'PAM') as r1 \gset
select t_ok((select count(*) = 2 and min(number) + 1 = max(number) and count(distinct number) = 2 from paychecks where run = :'r1'), 'Check numbers run on, one for each person');
reset role;
select t_ok((select sum(l.amount) from payroll_liabilities l where l.run = :'r1') = (select sum(amount) from pay_run_lines where run = :'r1' and kind <> 'earning'), 'Everything withheld, and the district''s share, is owed to someone');
select t_ok(not exists (select 1 from payroll_liabilities l join paychecks c on c.id = l.paycheck where l.run = :'r1' and not exists (select 1 from pay_run_lines x where x.run = c.run and x.person = c.person and x.code = l.code and x.amount = l.amount)), 'Each amount owed names the paycheck it came from');
select t_ok((select count(*) = 2 from pay_stubs where person in (:'SALLY', :'HANK')), 'Each person has a pay stub');
select t_ok((select next_number from payment_numbers where bank_account = 'none') = (select max(number) + 1 from paychecks), 'The next check number follows the last one used');

-- ===== The next run against the last =====
select pg_temp.week(:'W2', :'HANK', '2026-10-04', jsonb_build_array(pg_temp.line(:'inst', 40, 20, 5)));
set role authenticated;
select pg_temp.who(:'PAT');
select draft_pay_run('MONTHLY', '2026-10-31') ->> 'id' as r2 \gset
select pay_run_review(:'r2') as v \gset
select t_ok((:'v'::jsonb -> 'counts' ->> 'people')::int = 2 and (:'v'::jsonb -> 'counts' ->> 'changed')::int = 1 and (:'v'::jsonb -> 'counts' ->> 'same')::int = 1, 'One check changed and one is the same as last time');
select t_ok(jsonb_array_length(:'v'::jsonb -> 'people') = 1 and :'v'::jsonb -> 'people' -> 0 ->> 'name' = 'Hank Cruz', 'Only the person whose check changed is listed');
select t_ok(:'v'::jsonb -> 'people' -> 0 -> 'moves' -> 0 ->> 'code' = 'OT' and (:'v'::jsonb -> 'people' -> 0 -> 'moves' -> 0 ->> 'change')::numeric = 150, 'It says why: $150.00 of overtime');
select t_ok((select (t ->> 'change')::numeric = 150 from jsonb_array_elements(:'v'::jsonb -> 'totals') t where t ->> 'name' = 'Gross pay'), 'The two runs are $150.00 apart');
select t_ok((pay_run_review(:'r2', 'all', 'E-1') ->> 'total')::int = 1 and (pay_run_review(:'r2', 'all', 'sally') ->> 'total')::int = 1, 'A person is found by name or employee number');
select t_ok((pay_run_person(:'r2', :'HANK') -> 'last' ->> 'run') = :'r1' and (select bool_or(x ->> 'why' like 'Overtime%') from jsonb_array_elements(pay_run_person(:'r2', :'HANK') -> 'lines') x), 'One person''s check stands beside their last, and each line says where it came from');

-- ===== One person built again =====
create temp table was as select * from pay_run_lines where run = :'r2' and person = :'SALLY';
select t_ok(t_allowed(add_pay_adjustment(:'HANK', 40, 'Phone money for September')), 'An adjustment is entered');
select pg_temp.who(:'PAM');
select t_ok((approve_pay_adjustments((select array_agg(id) from pay_adjustments where status = 'Pending')) ->> 'approved')::int = 1, 'Several are approved in one step');
select pg_temp.who(:'PAT');
select t_ok(t_allowed(rebuild_pay_run_person(:'r2', :'HANK')), 'Hank is built again');
select t_ok((select amount = 40 from pay_run_lines where run = :'r2' and person = :'HANK' and code = 'ADJ'), 'His check now has the adjustment');
select t_ok(not exists (select 1 from (table was except all select * from pay_run_lines where run = :'r2' and person = :'SALLY') x), 'Nobody else was touched');
select t_ok((select gross from pay_runs where id = :'r2') = (select sum(amount) from pay_run_lines where run = :'r2' and kind = 'earning'), 'The run''s total follows');
create temp table one as select person, kind, code, amount, hours, rate, account, explanation from pay_run_lines where run = :'r2';
create temp table onx as select person, kind, blocking, message from pay_run_exceptions where run = :'r2';
select t_ok(t_allowed(draft_pay_run('MONTHLY', '2026-10-31')), 'The whole run is built again');
select t_ok(not exists (select 1 from (table one except all select person, kind, code, amount, hours, rate, account, explanation from pay_run_lines where run = :'r2') x)
        and not exists (select 1 from (table onx except all select person, kind, blocking, message from pay_run_exceptions where run = :'r2') x)
        and (select count(*) from onx) = (select count(*) from pay_run_exceptions where run = :'r2'), 'Building one person gives the same answer as building everyone');
select t_ok(t_allowed(submit_pay_run(:'r2')) and not t_allowed(rebuild_pay_run_person(:'r2', :'HANK')), 'A submitted run is not changed one person at a time');
select pg_temp.who(:'PAM');
select t_ok(t_allowed(approve_pay_run(:'r2')) and t_allowed(release_pay_run(:'r2')), 'The second run is paid');

-- ===== Back pay =====
reset role;
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'SALLY', 'employee_id', 'E-1', 'pay_type', 'Salaried', 'effective', '2026-09-01', 'check_amount', 5200, 'checks', 12, 'last_check', 5200, 'daily_rate', 280, 'first_check', '2026-09-30', 'account', :'inst'), null);
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'HANK', 'employee_id', 'E-2', 'pay_type', 'Hourly', 'effective', '2026-10-01', 'hourly_rate', 21, 'first_check', '2026-10-31', 'account', :'inst'), null);
set role authenticated;
select pg_temp.who(:'PAT');
select back_pay_owed() as b \gset
select t_ok((select (x ->> 'owed')::numeric = 400 and (x ->> 'checks')::int = 2 from jsonb_array_elements(:'b'::jsonb -> 'people') x where x ->> 'person' = :'SALLY'), 'A raise back to September owes two checks'' difference');
select t_ok((select (x ->> 'owed')::numeric = 40 + 7.5 from jsonb_array_elements(:'b'::jsonb -> 'people') x where x ->> 'person' = :'HANK'), 'An hourly raise owes only the weeks since it took effect, overtime included');
select t_ok((add_back_pay(array[:'SALLY', :'HANK']::uuid[]) ->> 'added')::int = 2, 'Both are added in one step');
select t_ok((back_pay_owed() ->> 'owed')::numeric = 0 and (add_back_pay(array[:'SALLY', :'HANK']::uuid[]) ->> 'added')::int = 0, 'The same raise is not paid twice');
select t_ok((select count(*) = 2 and bool_and(status = 'Pending') from pay_adjustments where back_pay_for is not null), 'Each waits for a second person');
select t_ok(not t_allowed(approve_pay_adjustments((select array_agg(id) from pay_adjustments where status = 'Pending'))), 'Whoever added them can''t approve them');

-- ===== What was withheld, sent on =====
select payroll_owed() as o \gset
select t_ok((select sum((x ->> 'amount')::numeric) from jsonb_array_elements(:'o'::jsonb -> 'open') x) = (select sum(amount) from pay_run_lines where kind <> 'earning' and run in (:'r1', :'r2')), 'The list is everything both runs owe');
select t_ok(not t_allowed(record_payroll_owed(array[:'r1'], 'TRS', current_date, 'Electronic', 'TEXNET 4471')), 'A Specialist can''t record it');
select pg_temp.who(:'PAM');
select t_ok(not t_allowed(record_payroll_owed(array[:'r1'], 'TRS', current_date + 1, 'Electronic', 'TEXNET 4471')) and not t_allowed(record_payroll_owed(array[:'r1'], 'TRS', current_date, 'Electronic', '')), 'It needs a day that has come and a confirmation');
select record_payroll_owed(array[:'r1', :'r2'], 'TRS', current_date, 'Electronic', 'TEXNET 4471') as t \gset
select t_ok(t_allowed(:'t'::jsonb) and (:'t'::jsonb ->> 'amount')::numeric = (select sum(amount) from pay_run_lines where code like 'TRS%' and run in (:'r1', :'r2')), 'Two runs'' TRS is recorded as one payment');
select t_ok(not t_allowed(record_payroll_owed(array[:'r1', :'r2'], 'TRS', current_date, 'Electronic', 'TEXNET 4471')), 'It can''t be recorded twice');
select t_ok(t_allowed(record_payroll_owed(array[:'r1', :'r2'], 'Federal taxes', current_date, 'Electronic', 'EFTPS 270')), 'The federal deposit is recorded');
reset role;
select t_ok((select status = 'Posted' and source = :'t'::jsonb ->> 'id' from journal_entries where id = :'t'::jsonb ->> 'entry'), 'Finance posted it');
create or replace function pg_temp.ap() returns numeric language sql as $$ select sum(abs(b)) from (select l.fund, sum(l.credit - l.debit) as b from journal_lines l join journal_entries e on e.id = l.entry
  where e.status = 'Posted' and l.account = control_account('ap', l.fund) and (e.source like 'PR-%' or e.source like 'WH-%') group by l.fund) x $$;
select t_ok(pg_temp.ap() = 0, 'With everyone paid, nothing is left in accounts payable in any fund, to the cent');
set role authenticated;
select pg_temp.who(:'PAM');
select t_ok(not t_allowed(undo_payroll_owed(:'t'::jsonb ->> 'id', '')) and t_allowed(undo_payroll_owed(:'t'::jsonb ->> 'id', 'Wrong confirmation number')), 'A mistake is undone with a reason');
select t_ok((select count(*) = 2 from jsonb_array_elements(payroll_owed() -> 'open')), 'And both runs owe TRS again');
reset role;
select t_ok(pg_temp.ap() = (select sum(amount) from pay_run_lines where code like 'TRS%' and run in (:'r1', :'r2')), 'Accounts payable owes it again too');

-- ===== Who may look =====
set role authenticated;
select pg_temp.who(:'SALLY');
select t_ok(not t_allowed(pay_run_review(:'r1')) and not t_allowed(pay_run_person(:'r1', :'HANK')) and not t_allowed(back_pay_owed()) and not t_allowed(payroll_owed()), 'Someone outside Payroll sees none of it');
