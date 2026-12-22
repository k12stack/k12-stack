-- Two pay errors found on 2026-12-22: a salaried group paid on a different schedule than Human Resources set (half a
-- year's pay), and a person who left paid a whole regular check, twice, instead of the days they worked (0324).
-- Both checks failed on the code before it. People and pay are made up.
-- fixture: shared (accounts); people 20-29.
\set A 'a0000000-0000-0000-0000-000000000001'
\set DIR   '00000000-0000-0000-0000-000000000021'
\set SPEC  '00000000-0000-0000-0000-000000000022'
\set PRIN  '00000000-0000-0000-0000-000000000024'
\set LEE   '00000000-0000-0000-0000-000000000025'
\set NOA   '00000000-0000-0000-0000-000000000026'
\set AVA   '00000000-0000-0000-0000-000000000027'
\set RAE   '00000000-0000-0000-0000-000000000023'
\set PAT   '00000000-0000-0000-0000-000000000028'
\set PAM   '00000000-0000-0000-0000-000000000029'
\set PIA   '00000000-0000-0000-0000-000000000020'
reset role;
select set_config('k12.org', :'A', false);
select _enable_stacks(array['hr', 'business_office'], null);
insert into auth.users (id) select ('00000000-0000-0000-0000-0000000000' || n)::uuid from generate_series(20, 29) n;
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'DIR', :'DIR', 'Hal Director', 'HR Director', 3, 'E-21'), (:'SPEC', :'SPEC', 'Sid Specialist', 'HR Specialist', 2, 'E-22'),
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3, 'E-24'), (:'LEE', :'LEE', 'Lee Leaver', 'Counselor', 1, 'E-25'),
  (:'NOA', :'NOA', 'Noa Notice', 'Counselor', 1, 'E-26'), (:'AVA', :'AVA', 'Ava Ahead', 'Counselor', 1, 'E-27'), (:'RAE', :'RAE', 'Rae Raise', 'Counselor', 1, 'E-23'),
  (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'E-28'), (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'E-29'), (:'PIA', :'PIA', 'Pia Dunn', 'Director of Payroll', 3, 'E-20');
update org_units set head_person = :'DIR' where id = 'human_resources';
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'human_resources', 'Director'), (:'SPEC', 'human_resources', 'Specialist'),
  (:'PAT', 'payroll', 'Specialist'), (:'PAM', 'payroll', 'Manager'), (:'PIA', 'payroll', 'Director');
update authority_rules set department = 'payroll' where action like 'payroll.%';
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
update settings set value = 'true' where key = 'payroll_release_enabled';

-- A twelve-month calendar with 261 workdays and 24 checks; $26,100 a year is $100 a day and $1,087.50 a check
set role authenticated;
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok((save_work_calendar('261S', '2026-2027', 'Twelve-month staff', '2026-07-01', '2027-06-30', array[]::date[], '2026-07-15') ->> 'checks')::int = 24, 'HR pays this calendar twice a month: 24 checks');
select save_position('P-1', 'Principal', 'RBE', null, '261S');
select save_position(c, 'Counselor', 'RBE', null, '261S', 1, 'INST', null, null, null, 'P-1') from unnest(array['A-1', 'A-2', 'A-3', 'A-4']) c;
select set_config('request.jwt.claim.sub', :'SPEC', false);
select record_background_check(p, '2026-06-01', 'Cleared'), record_registry_check(p, '2026-06-01', 'Not listed') from unnest(array[:'PRIN', :'LEE', :'NOA', :'AVA', :'RAE']::uuid[]) p;
select set_config('request.jwt.claim.sub', :'DIR', false);
select hire_employee(:'PRIN', 'P-1', '2026-07-01');
select t_ok(bool_and(t_allowed(hire_employee(p, c, '2026-07-01'))), 'Four counselors are hired') from (values (:'LEE'::uuid, 'A-1'), (:'NOA', 'A-2'), (:'AVA', 'A-3'), (:'RAE', 'A-4')) x(p, c);
select set_config('request.jwt.claim.sub', :'SPEC', false);
create temp table rates as select p, (enter_pay_rate(p, '261S', '2026-07-01', 'Counselor scale, step 1', 26100)) ->> 'id' as id from unnest(array[:'LEE', :'NOA', :'AVA', :'RAE']::uuid[]) p;
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(bool_and(t_allowed(approve_pay_rate(id::uuid))), 'and their pay is approved') from rates;

-- ===== 1. The group must pay as often as HR divided the salary =====
select set_config('request.jwt.claim.sub', :'PAT', false);
select save_pay_group('MONTHLY', 'Monthly', 'monthly', 'Salaried'), save_pay_group('TWICE', 'Twice a month', 'semimonthly', 'Salaried');
select t_ok(assign_pay_group(:'LEE', 'MONTHLY') ->> 'reason' like '%twice a month%once a month%', 'A person HR pays twice a month is not put in a monthly group, which would pay half their salary');
select t_ok(t_allowed(assign_pay_group(p, 'TWICE')), 'They go in a group paid twice a month') from unnest(array[:'LEE', :'NOA', :'AVA', :'RAE']::uuid[]) p;
select set_trs_membership(p, true) from unnest(array[:'LEE', :'NOA', :'AVA', :'RAE']::uuid[]) p;
select save_pay_group('TWICE', 'Twice a month', 'monthly', 'Salaried');
select draft_pay_run('TWICE', '2026-07-15') ->> 'id' as r1 \gset
select t_ok((select count(*) from pay_run_exceptions where run = :'r1' and kind = 'pay_schedule' and blocking) = 4, 'If the group''s schedule is changed later, its runs are blocked for each person it would pay wrong');
select save_pay_group('TWICE', 'Twice a month', 'semimonthly', 'Salaried');

create or replace function pg_temp.pay(d date) returns text language plpgsql as $$
declare r text; x jsonb;
begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000028', false);
  r := draft_pay_run('TWICE', d) ->> 'id'; x := submit_pay_run(r); if not (x ->> 'allowed')::boolean then raise exception '%', x; end if;
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000029', false); x := approve_pay_run(r); if not (x ->> 'allowed')::boolean then raise exception '%', x; end if;
  x := release_pay_run(r); if not (x ->> 'allowed')::boolean then raise exception '%', x; end if;
  return r;
end $$;
create or replace function pg_temp.reg(r text, p uuid) returns numeric language sql as $$ select coalesce(sum(amount), 0) from pay_run_lines where run = r and person = p and code = 'REG' $$;
select pg_temp.pay('2026-07-15') as p1 \gset
select t_ok(pg_temp.reg(:'p1', :'LEE') = 1087.50, 'Each regular check is one twenty-fourth of the salary');

-- ===== 2. Leaving: the days worked, less what was already paid =====
-- Ava leaves after 6 workdays, having been paid for more
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(terminate_employee(:'AVA', '2026-07-08', 'Resignation')), 'Ava leaves on July 8');
select t_ok(not exists (select 1 from events where name = 'people.employee.terminated' and payload::text ~ 'earned|rate'), 'The notice other departments read says nothing about pay');
select pg_temp.pay('2026-07-31') as p2 \gset
select t_ok(pg_temp.reg(:'p2', :'AVA') = 0 and (select message from pay_run_exceptions where run = :'p2' and person = :'AVA' and kind = 'overpaid') like '%$487.50%',
  'Six days earned $600.00 and $1,087.50 was paid: nothing more is paid, and the $487.50 is shown, not taken back');
-- Rae gets a raise on August 3 and Noa gives notice early
select set_config('request.jwt.claim.sub', :'SPEC', false);
select (enter_pay_rate(:'RAE', '261S', '2026-08-03', 'Counselor scale, step 9', 52200)) ->> 'id' as raise \gset
select set_config('request.jwt.claim.sub', :'DIR', false);
select approve_pay_rate(:'raise');
select terminate_employee(:'NOA', '2026-08-21', 'Resignation');
select pg_temp.pay('2026-08-15') as p3 \gset
select t_ok(pg_temp.reg(:'p3', :'NOA') = 1087.50, 'Someone who has given notice gets a regular check until their last day');
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('TWICE', '2026-08-31') ->> 'id' as p4 \gset
select submit_pay_run(:'p4'); select set_config('request.jwt.claim.sub', :'PAM', false); select approve_pay_run(:'p4');
select set_config('request.jwt.claim.sub', :'DIR', false);
select terminate_employee(:'LEE', '2026-08-21', 'Resignation'), terminate_employee(:'RAE', '2026-08-21', 'Resignation');
select set_config('request.jwt.claim.sub', :'PAM', false);
select t_ok(release_pay_run(:'p4') ->> 'reason' like '%build it again%', 'A run built before HR recorded that someone left is not released with their old check');
select return_pay_run(:'p4', 'Two people left since it was built');
select pg_temp.pay('2026-08-31') as p4 \gset
select t_ok(pg_temp.reg(:'p4', :'NOA') = 537.50 and pg_temp.reg(:'p4', :'LEE') = 537.50, '38 workdays earned $3,800.00; three checks paid $3,262.50; the last check is $537.50, not another $1,087.50');
select t_ok((select explanation from pay_run_lines where run = :'p4' and person = :'NOA' and code = 'REG') like '%38 days%$3,800.00%$3,262.50%', 'and the line says how it was worked out');
-- 23 days in July at $100 and 15 in August at $200, less two checks at the old rate and one at the new
select t_ok(pg_temp.reg(:'p4', :'RAE') = 5300 - (select sum(amount) from pay_run_lines where person = :'RAE' and code = 'REG' and run in (:'p1', :'p2', :'p3')), 'After a raise, each day is paid at the rate in effect that day');
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('TWICE', '2026-09-15') ->> 'id' as p5 \gset
select t_ok(not exists (select 1 from pay_run_lines where run = :'p5'), 'Two weeks later there is no second last check');
-- voiding the last check makes it due again
select set_config('request.jwt.claim.sub', :'PIA', false);
select void_paycheck(id, 'Printed with the wrong address') from paychecks where run = :'p4' and person = :'LEE';
select reissue_paycheck(id) ->> 'id' as re from paychecks where run = :'p4' and person = :'LEE' \gset
select t_ok(pg_temp.reg(:'re', :'LEE') = 537.50, 'A last check that is voided is reissued for the same amount');

-- ===== 3. When earlier checks were paid somewhere else, the amount is not guessed =====
reset role;
update paychecks set status = 'Voided' where person = :'NOA';   -- as if payroll had only just moved to K12 Stack
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('TWICE', '2026-09-15');
select t_ok((select blocking and message like '%0 of the 4 checks%' from pay_run_exceptions where run = :'p5' and person = :'NOA' and kind = 'final_check'), 'A last check stops for a person when payroll never released the checks before it');
select load_payroll_ytd('E-26', 2026, 'CONTRACT_PAID', 3300);
select draft_pay_run('TWICE', '2026-09-15');
select t_ok(pg_temp.reg(:'p5', :'NOA') = 500 and not exists (select 1 from pay_run_exceptions where run = :'p5' and person = :'NOA' and kind = 'final_check' and blocking),
  'What the old system paid is entered once with the year-to-date balances, and the last check is the rest');

-- ===== 4. Coming back =====
select set_config('request.jwt.claim.sub', :'SPEC', false);
select record_background_check(:'LEE', '2026-09-20', 'Cleared'), record_registry_check(:'LEE', '2026-09-20', 'Not listed');
select set_config('request.jwt.claim.sub', :'DIR', false);
select t_ok(t_allowed(hire_employee(:'LEE', 'A-1', '2026-10-01')), 'Lee is hired again on October 1');
select set_config('request.jwt.claim.sub', :'SPEC', false);
select (enter_pay_rate(:'LEE', '261S', '2026-10-01', 'Counselor scale, step 1', 26100)) ->> 'id' as back \gset
select set_config('request.jwt.claim.sub', :'DIR', false);
select approve_pay_rate(:'back');
select set_config('request.jwt.claim.sub', :'PAT', false);
select draft_pay_run('TWICE', '2026-10-15') ->> 'id' as p6 \gset
select t_ok(pg_temp.reg(:'p6', :'LEE') > 1000 and not exists (select 1 from pay_run_exceptions where run = :'p6' and person = :'LEE' and kind = 'ended'), 'and is on regular checks, with no last check left over');
