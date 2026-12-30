-- The old system's register beside our runs, signing, and the switch for real pay (0864). Run: core/tests/run.sh stacks/payroll/tests/old_register.test.sql
\set CORA '00000000-0000-0000-0000-000000000003'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set PAD  '00000000-0000-0000-0000-0000000000e3'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update organizations set kind = 'district' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'PAD'), (:'E1'), (:'E2');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'), (:'PAD', :'PAD', 'Pia Dunn', 'Director of Payroll', 3, 'P-3'), (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'PAD', 'payroll', 'Director');
update authority_rules set department = 'payroll' where action like 'payroll.%';
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
insert into pay_groups (id, name, frequency) values ('MON', 'Monthly', 'monthly'), ('MON2', 'Monthly, support', 'monthly');
insert into payroll_people (person, employee_id, pay_group, pay_type, check_amount, checks, first_check, account, trs_eligible) values (:'E1', 'E-1', 'MON', 'Salaried', 5000, 12, '2026-09-30', t_rec('account_code', 'INST'), true), (:'E2', 'E-2', 'MON2', 'Salaried', 3000, 12, '2026-09-30', t_rec('account_code', 'INST'), false);
create function pg_temp.me(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;

set role authenticated;
select pg_temp.me(:'TOM');
select t_ok(not t_allowed(register_compare()), 'Only Payroll sees it');
select pg_temp.me(:'PAT');
select t_ok(register_compare() -> 'run' = 'null' and register_compare() ->> 'why_not' like 'Real pay is not open to any district yet%', 'With no old register loaded there is nothing to compare, and it says what real pay waits for');
select draft_pay_run('MON', '2026-09-30') ->> 'id' as r1 \gset
select draft_pay_run('MON2', '2026-09-30') ->> 'id' as r2 \gset
-- the old system: the same, but for one line of Eva's, and someone we don't have
select count(*) from (select load_payroll_register_line('2026-09-30', p.employee_id, l.code, sum(l.amount) + case when p.employee_id = 'E-1' and l.code = 'FIT' then 10 else 0 end) from pay_run_lines l join payroll_people p on p.person = l.person where l.run in (:'r1', :'r2') group by p.employee_id, l.code) x;
select load_payroll_register_line('2026-09-30', 'E-9', 'REG', 1000);
select register_compare() as c \gset
select t_ok((:'c'::jsonb #>> '{loaded,people}')::int = 3 and (:'c'::jsonb ->> 'paid_here')::int = 2 and (:'c'::jsonb ->> 'differ')::int = 2 and (:'c'::jsonb ->> 'lines_differ')::int = 2, 'Two pay groups are compared with the one register together: two people differ, on two lines');
select t_ok(:'c'::jsonb #>> '{rows,0,employee_id}' = 'E-9' and (:'c'::jsonb #>> '{rows,0,only_theirs}')::boolean and :'c'::jsonb #>> '{rows,1,name}' = 'Eva Salas' and :'c'::jsonb #>> '{rows,1,lines,0,name}' = 'Federal income tax' and (:'c'::jsonb #>> '{rows,1,lines,0,difference}')::numeric = -10,
            'Each person and line that differs, the largest first: someone only the old system paid, and ten dollars of Eva''s tax');
select t_ok((register_compare(:'r1', 'Eva') ->> 'total')::int = 1, 'and one can be found by name');
select pg_temp.me(:'CORA');
select t_ok(pg_temp.why(sign_payroll_cutover(:'r1')) like '2 lines are still different%', 'With a difference left it can''t be signed');
select t_ok(pg_temp.why(set_payroll_release(true)) like 'Real pay is not open to any district yet%', 'nor real pay turned on');
select pg_temp.me(:'PAT');
select load_payroll_register_line('2026-09-30', 'E-9', 'REG', -1000), load_payroll_register_line('2026-09-30', 'E-1', 'FIT', -10);
select t_ok((register_compare() ->> 'differ')::int = 0, 'Put right, nothing differs');
reset role;
insert into pay_runs (id, pay_group, pay_date) values ('PR-NONE', 'MON', '2025-01-31');
set role authenticated;
select pg_temp.me(:'CORA');
select t_ok(pg_temp.why(sign_payroll_cutover('PR-NONE')) like 'That run pays no one%', 'An empty run beside an empty register is not proof');
select t_ok(t_allowed(sign_payroll_cutover(:'r1')), 'The chief over Payroll signs');
select t_ok(register_compare() #>> '{signed,run}' = :'r1', 'and the screen shows it');
select t_ok(register_compare() -> 'cautions' @> '["W-4s are still off here, so everyone is withheld as Single with no other entries."]' and register_compare() ->> 'why_not' like 'Real pay is not open to any district yet%', 'and reads what real pay would still leave out, and that it is not open yet (0876)');
select t_ok(pg_temp.why(set_payroll_release(true)) like 'Real pay is not open to any district yet%', 'and the button says the same');
reset role;
create or replace function _real_numbers_open() returns boolean language sql immutable as $$ select true $$;   -- as a migration would, after counsel
set role authenticated;
select pg_temp.me(:'PAD');
select t_ok(not t_allowed(set_payroll_release(true)) and register_compare() ->> 'why_not' = 'The chief over Payroll turns real pay on.', 'No one else can');
select pg_temp.me(:'CORA');
select t_ok(t_allowed(set_payroll_release(true)), 'The chief turns it on');
reset role;
create or replace function _real_numbers_open() returns boolean language sql immutable as $$ select false $$;
set role authenticated;
select t_ok((register_compare() ->> 'enabled')::boolean and t_allowed(set_payroll_release(false)), 'and off, which always works');
reset role;
-- loading the same file twice doubles it, and the screen says so
insert into payroll_register_lines (pay_date, employee_id, code, amount, loaded_at) values ('2026-09-30', 'E-1', 'REG', 5000, now() + interval '1 hour');
set role authenticated;
select t_ok((register_compare() #>> '{loaded,twice}')::int = 1, 'A line loaded twice is pointed out');
reset role;
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('release_pay_run', 'set_payroll_release', 'payroll_run_app', 'payroll_period_totals', '_payroll_build', 'sign_payroll_cutover') and p.prosrc ~ '\m(P-0[1-7]|decision 0003|G1)\M'), 'No builder''s code is left in what Payroll reads');
