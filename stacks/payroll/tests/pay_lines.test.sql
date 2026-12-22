-- Payroll pays each week's own lines, and a release marks only what the run paid (0321). HR's events are sent by hand,
-- as payroll hears them. People and pay are made up; the tax and TRS rates are the official ones 0257 loads.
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

-- ===== Two weeks at two rates; two jobs on two accounts =====
select pg_temp.week(:'W1', :'HANK', '2026-09-06', jsonb_build_array(pg_temp.line(:'inst', 40, 20)));
select pg_temp.week(:'W2', :'HANK', '2026-09-13', jsonb_build_array(pg_temp.line(:'inst', 30, 25, 6, 11.875, 'Regular work', 'REG', true), pg_temp.line(:'t1', 20, 15, 4, 11.875, 'Bus monitor', 'REG', true)));
-- a counselor paid by salary: 60% from one fund, 40% from another, 3 hours of overtime beyond the salary, and a club
select _publish('people.pay_split.saved', jsonb_build_object('person', :'SALLY', 'starts', '2026-09-01', 'splits', '[{"account": "INST", "percent": 60}, {"account": "T1", "percent": 40}]'::jsonb), null);
select _publish('people.pay_split.saved', jsonb_build_object('person', :'SALLY', 'starts', '2026-12-01', 'splits', '[{"account": "INST", "percent": 100}]'::jsonb), null);
select pg_temp.week(:'W3', :'SALLY', '2026-09-13', jsonb_build_array(pg_temp.line(:'inst', 0, 33.75, 3, 50.625, 'Regular work', 'REG', false, true)));
select _publish('people.extra_pay.approved', jsonb_build_object('source', 'extra:club', 'code', 'XDUTY', 'person', :'SALLY', 'title', 'Chess club', 'day', '2026-09-20', 'amount', 100.01,
  'accounts', jsonb_build_array(jsonb_build_object('account', :'inst', 'percent', 50), jsonb_build_object('account', :'t1', 'percent', 50))), null);
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('MONTHLY', '2026-09-30') ->> 'id' as run \gset
select t_ok((select sum(amount) = 800 + 750 + 300 + 71.25 + 47.5 from pay_run_lines where run = :'run' and person = :'HANK' and kind = 'earning'), 'Each week and each job is paid at its own rate, and overtime adds the half on top');
select t_ok((select sum(amount) = 347.5 from pay_run_lines where run = :'run' and person = :'HANK' and kind = 'earning' and account = :'t1'), 'The second job is charged to its own account');
select t_ok((select sum(amount) filter (where account = :'inst') = 3000 and sum(amount) filter (where account = :'t1') = 2000 from pay_run_lines where run = :'run' and person = :'SALLY' and code = 'REG'),
  'A $5,000 check is charged 60/40, by the split in effect on the pay date');
select t_ok((select sum(amount) between 151.87 and 151.88 from pay_run_lines where run = :'run' and person = :'SALLY' and code = 'OT'), 'A salaried person''s 3 overtime hours are paid beyond the salary');
select t_ok((select sum(amount) = 100.01 and count(*) = 2 from pay_run_lines where run = :'run' and person = :'SALLY' and code = 'XDUTY'), 'The club''s $100.01 is split to the cent');
select t_ok(not exists (select 1 from pay_run_lines where run = :'run' and explanation = ''), 'Every line explains itself');
select t_ok(not exists (select 1 from pay_run_exceptions where run = :'run' and blocking), 'Nothing blocks the run');

-- ===== The journal: withholding and the district's share follow the wages =====
reset role;
create temp table j as select x ->> 'fund' as fund, (x ->> 'debit')::numeric as dr, (x ->> 'credit')::numeric as cr, x ->> 'memo' as memo, (x ->> 'account')::uuid as account from jsonb_array_elements(_payroll_journal(:'run')) x;
select t_ok((select bool_and(b = 0) from (select fund, sum(dr) - sum(cr) as b from j group by fund) x) and (select count(distinct fund) = 2 from j), 'The entry balances in each fund');
select t_ok((select sum(dr) from j where account = :'t1') > 347.5 + 2000 + 50, 'The federal grant carries its share of the district''s cost, not only the wages');
select t_ok((select sum(cr) filter (where memo = 'Net pay') from j) = (select net from pay_runs where id = :'run'), 'Net pay in the entry is the run''s net pay');

-- ===== Hours approved after a run was submitted are not marked as paid by it =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok(t_allowed(submit_pay_run(:'run')), 'Submitted');
reset role;
select pg_temp.week(:'W4', :'HANK', '2026-09-20', jsonb_build_array(pg_temp.line(:'inst', 10, 25)));
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAM', false);
select t_ok(t_allowed(approve_pay_run(:'run')), 'Approved');
select set_config('request.jwt.claim.sub', :'PAD', false);

-- ===== Something the run pays is reopened first: it can't be released as it stands =====
reset role;
select _publish('people.timesheet.reopened', jsonb_build_object('timesheet', :'W2', 'person', :'HANK'), null);
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAD', false);
select t_ok((release_pay_run(:'run')) ->> 'reason' like 'Something changed since this run was built, for 1 person%', 'A run that names a reopened week is refused');
select set_config('request.jwt.claim.sub', :'PAT', false);
select t_ok(not t_allowed(return_pay_run(:'run', 'Week reopened')), 'A specialist can''t send it back');
select set_config('request.jwt.claim.sub', :'PAD', false);
select t_ok(not t_allowed(return_pay_run(:'run', '')), 'It needs a reason');
select t_ok(t_allowed(return_pay_run(:'run', 'HR reopened a week')), 'It goes back to Draft');
reset role;
select pg_temp.week(:'W2', :'HANK', '2026-09-13', jsonb_build_array(pg_temp.line(:'inst', 30, 25)));
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('MONTHLY', '2026-09-30'), submit_pay_run(:'run');
reset role;
\set W5 '00000000-0000-0000-0000-0000000000f5'
select pg_temp.week(:'W5', :'HANK', '2026-08-30', jsonb_build_array(pg_temp.line(:'inst', 7, 20)));
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAM', false);
select approve_pay_run(:'run');
select set_config('request.jwt.claim.sub', :'PAD', false);
select t_ok(t_allowed(release_pay_run(:'run')), 'Built again, approved again and released');
select t_ok((select bool_and(paid_run = :'run') from pay_hours where timesheet in (:'W1', :'W2', :'W3', :'W4')) and (select paid_run is null from pay_hours where timesheet = :'W5'),
  'It marks the weeks it paid, and the week approved after it was built is still owed');
select t_ok((select bool_and(paid_run = :'run') from pay_items where source = 'extra:club'), 'and the club');
reset role;
select t_ok((select bool_or(x ->> 'name' = 'Chess club') from pay_stubs c, jsonb_array_elements(c.earnings) x where c.person = :'SALLY'), 'Her stub names the club');
select t_ok((select status = 'Posted' from journal_entries where id = (select entry from pay_runs where id = :'run')), 'Finance posted the entry across both funds');
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('MONTHLY', '2026-10-31') ->> 'id' as run2 \gset
select t_ok((select sum(amount) = 140 from pay_run_lines where run = :'run2' and person = :'HANK' and kind = 'earning'), 'The next run pays it, once');

-- ===== A week or a club changed after it was paid is shown, never quietly paid twice =====
reset role;
select _publish('people.timesheet.reopened', jsonb_build_object('timesheet', :'W1', 'person', :'HANK'), null);
select pg_temp.week(:'W1', :'HANK', '2026-09-06', jsonb_build_array(pg_temp.line(:'inst', 42, 20)));
select _publish('people.extra_pay.reversed', jsonb_build_object('source', 'extra:club', 'person', :'SALLY', 'why', 'Wrong person'), null);
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('MONTHLY', '2026-10-31');
select t_ok((select sum(amount) = 140 from pay_run_lines where run = :'run2' and person = :'HANK' and kind = 'earning'), 'Two more hours on a paid week aren''t added by themselves');
select t_ok((select count(distinct person) = 2 from pay_run_exceptions where run = :'run2' and kind like 'changed%'), 'Both changes are listed on the next run for someone to settle');

select add_pay_adjustment(:'HANK', 40, 'Two more hours, week of Sep 6') ->> 'id' as adj \gset
select set_config('request.jwt.claim.sub', :'PAM', false);
select approve_pay_adjustment(:'adj');
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('MONTHLY', '2026-10-31'), submit_pay_run(:'run2');
select set_config('request.jwt.claim.sub', :'PAM', false);
select approve_pay_run(:'run2');
select set_config('request.jwt.claim.sub', :'PAD', false);
select release_pay_run(:'run2');
select t_ok((select not bool_or(changed_after_paid) from pay_hours where person = :'HANK'), 'Paying the adjustment settles the changed week');

-- ===== Voiding a check gives back what it paid =====
select set_config('request.jwt.claim.sub', :'PAM', false);
select t_ok(t_allowed(void_paycheck((select id from paychecks where run = :'run' and person = :'SALLY'), 'Paid to the wrong person')), 'A check is voided');
reset role;
select t_ok((select bool_and(paid_run is null) from pay_items where source = 'extra:club') and (select paid_run is null from pay_hours where timesheet = :'W3'), 'and its hours and items are open again');
