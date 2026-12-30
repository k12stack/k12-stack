-- What a pay or deduction code does to taxes and TRS (0863). Run: core/tests/run.sh stacks/payroll/tests/code_flags.test.sql
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update organizations set kind = 'demo' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'E1'), (:'E2');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'), (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist');
update authority_rules set department = 'payroll' where action like 'payroll.%';
update settings set value = '"participating"' where key = 'payroll_social_security';
insert into pay_groups (id, name, frequency) values ('MON', 'Monthly', 'monthly');
insert into payroll_people (person, employee_id, pay_group, pay_type, check_amount, checks, first_check, account, trs_eligible) values (:'E1', 'E-1', 'MON', 'Salaried', 5000, 12, date_trunc('year', current_date), t_rec('account_code', 'INST'), true), (:'E2', 'E-2', 'MON', 'Salaried', 5000, 12, date_trunc('year', current_date), t_rec('account_code', 'INST'), true);
create function pg_temp.me(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;
create function pg_temp.line(p_run text, p_person uuid, p_code text) returns numeric language sql as $$ select (inputs ->> 'wage')::numeric from pay_run_lines where run = p_run and person = p_person and code = p_code $$;

-- ===== the starter list is a draft a person accepts =====
set role authenticated;
select pg_temp.me(:'E1');
select t_ok(not t_allowed(payroll_codes()) and not t_allowed(set_code_flags('{"type":"earning","code":"REG","federal":true,"trs":true}')), 'Only Payroll sees and sets this');
select pg_temp.me(:'PAT');
select payroll_codes() as c \gset
select t_ok(:'c'::jsonb -> 'starters' @> '[{"code":"403B","federal":true,"medicare":false,"trs":false,"w2_box":"E"}, {"code":"REG","here":true}]' and not (:'c'::jsonb -> 'deductions') @> '[{"code":"403B"}]', 'The list is offered, and nothing of it is in use yet');
select t_ok((select bool_and((x ->> 'unset')::boolean) from jsonb_array_elements(:'c'::jsonb -> 'earnings') x), 'Every pay code starts with no answer');
select t_ok((accept_code_starters(array['REG', 'ADJ', '403B', '403BR', 'HEALTH']) ->> 'accepted')::int = 5, 'A person accepts five of them');
select payroll_codes() as c \gset
select t_ok(:'c'::jsonb -> 'earnings' @> '[{"code":"REG","unset":false,"by":"Pat Moss"}, {"code":"ADJ","federal":true,"unset":true}, {"code":"OT","unset":true}]', 'Each says who set it. A one-time adjustment still asks about TRS, because the list does not guess');
select t_ok(not t_allowed(accept_code_starters(array['REG', '403B'])), 'An answer already given is never changed by the list');

-- ===== a 403(b) lowers income tax wages, not Social Security or Medicare wages =====
reset role;
insert into person_deductions (person, code, amount, starts) values (:'E1', '403B', 500, current_date - 400), (:'E2', 'HEALTH', 500, current_date - 400);
set role authenticated;
select draft_pay_run('MON', current_date) ->> 'id' as r \gset
reset role;
select t_ok((select amount from pay_run_lines where run = :'r' and person = :'E1' and code = 'MED') = 72.50 and pg_temp.line(:'r', :'E1', 'MED') = 5000 and pg_temp.line(:'r', :'E1', 'SS') = 5000, '403(b): Medicare is 1.45% of 5,000, 72.50. Before 0863 it was 65.25, on 4,500');
select t_ok(pg_temp.line(:'r', :'E1', 'FIT') = 5000 - 412.50 - 500, 'and income tax is on 5,000 less TRS and the 500');
select t_ok(pg_temp.line(:'r', :'E1', 'TRS') = 5000, 'and TRS is on all of it');
select t_ok(pg_temp.line(:'r', :'E2', 'MED') = 4500 and pg_temp.line(:'r', :'E2', 'FIT') = 5000 - 412.50 - 500 and pg_temp.line(:'r', :'E2', 'TRS') = 5000, 'Health cover through a cafeteria plan lowers both, and not TRS');
select t_ok(not exists (select 1 from pay_run_exceptions where run = :'r' and blocking), 'Nothing blocks');

-- ===== the W-2 boxes =====
update pay_runs set status = 'Released' where id = :'r';
select t_ok((select wages = 4087.50 and ss_wages = 5000 and med_wages = 5000 and boxes = '{"E": 500}' from _w2_rows(extract(year from current_date)::int) where person = :'E1'), 'W-2: box 1 is 4,087.50, boxes 3 and 5 are 5,000, and box 12 E is 500');
select t_ok((select wages = 4087.50 and ss_wages = 4500 and med_wages = 4500 and boxes = '{}' from _w2_rows(extract(year from current_date)::int) where person = :'E2'), 'and with health cover, 4,087.50 and 4,500');

-- ===== setting one by hand =====
set role authenticated;
select t_ok(t_allowed(save_deduction_code('TSA', 'Another annuity')), 'A new code');
select t_ok(pg_temp.why(set_code_flags('{"type":"deduction","code":"TSA","federal":true,"medicare":true,"trs":false,"w2_box":"E"}')) like 'A before-tax 401(k), 403(b)%' and pg_temp.why(set_code_flags('{"type":"deduction","code":"TSA","federal":true,"medicare":false,"trs":false,"w2_box":"BB"}')) like 'Roth pay is taxed now%', 'The W-2 box and the answers have to agree');
select t_ok(set_code_flags('{"type":"deduction","code":"TSA","federal":true,"medicare":false,"trs":false,"orders":"no","w2_box":"E","checked_by":"Made-up CPA firm"}') ->> 'note' like 'Saved. It is used%', 'Saved');
select t_ok(set_code_flags('{"type":"deduction","code":"403B","federal":true,"medicare":false,"trs":false,"orders":"no","w2_box":"E"}') ->> 'note' like '%already used in pay released this year%', 'A code already paid with this year says so');
select t_ok(t_allowed(save_deduction_code('HP2', 'Second health plan')) and t_allowed(set_code_flags('{"type":"deduction","code":"HP2","federal":true,"medicare":true,"trs":false}')) and pg_temp.why(set_deduction_w2('HP2', 'E')) like 'This code does not work like%', 'The W-2 screen can''t call a health plan a 403(b)');
reset role;
insert into deduction_codes (code, name, side, reduces_federal, reduces_trs) values ('OLD', 'Set before', 'employee', true, false);
insert into person_deductions (person, code, amount, starts) values (:'E1', 'OLD', 10, current_date - 400);
set role authenticated;
select draft_pay_run('MON', current_date + 31) ->> 'id' as r2 \gset
select t_ok(exists (select 1 from pay_run_exceptions where run = :'r2' and blocking and message like 'Code OLD: nobody has said%'), 'A before-tax code that has not said about Medicare stops the run and is named');
reset role;

-- ===== a real district names who confirmed it =====
update organizations set kind = 'district' where id = current_org();
set role authenticated;
select t_ok(pg_temp.why(accept_code_starters(array['457B'])) like 'This list has not been checked by counsel or a CPA%' and pg_temp.why(set_code_flags('{"type":"deduction","code":"OLD","federal":true,"medicare":false,"trs":false}')) like 'Name the CPA or counsel%', 'A real district says who confirmed it');
select t_ok(t_allowed(accept_code_starters(array['457B'], 'Made-up CPA firm, Jan 5')), 'and then it is accepted');
reset role;
