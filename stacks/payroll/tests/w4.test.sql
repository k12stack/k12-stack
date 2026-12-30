-- Form W-4 on file, and pay withheld from it (0860). Run: core/tests/run.sh stacks/payroll/tests/w4.test.sql
-- The IRS amounts are from Publication 15-T (2027): the one worked example it prints, and rows of its Section 2 wage bracket tables,
-- which round to the dollar what Worksheet 1A figures. Made-up people.
\set CORA '00000000-0000-0000-0000-000000000003'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update organizations set kind = 'demo' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'E1'), (:'E2');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'),
  (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist');
update authority_rules set department = 'payroll' where action like 'payroll.%';
insert into org_stacks (org_id, stack_id) values (current_org(), 'payroll') on conflict do nothing;
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
insert into pay_groups (id, name, frequency) values ('SEMI', 'Twice a month', 'semimonthly');
insert into payroll_people (person, employee_id, pay_group, pay_type, check_amount, checks, first_check, account, trs_eligible)
  values (:'E1', 'E-1', 'SEMI', 'Salaried', 2005, 24, '2027-01-15', t_rec('account_code', 'INST'), false), (:'E2', 'E-2', 'SEMI', 'Salaried', 2005, 24, '2027-01-15', t_rec('account_code', 'INST'), false);
create function pg_temp.me(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;
create function pg_temp.fit(p_wage numeric, p_how_often text, p_form jsonb) returns numeric language sql as $$ select (calc_federal_withholding(p_wage, 2027, p_how_often, p_form) ->> 'amount')::numeric $$;
create function pg_temp.tax(p_run text, p_person uuid) returns numeric language sql as $$ select coalesce((select amount from pay_run_lines where run = p_run and person = p_person and code = 'FIT'), 0) $$;

-- ===== the IRS's own figures =====
select t_ok(round(pg_temp.fit(300 + 236.50, 'weekly', '{"form_year":2019,"filing_status":"single","allowances":1}')) = 31,
            'IRS worked example: $300 a week, a 2019 W-4, Single with one allowance, plus $236.50 for a nonresident: $31');
select t_ok(round(pg_temp.fit(2005, 'semimonthly', '{"filing_status":"married_jointly"}')) = 62 and round(pg_temp.fit(2005, 'semimonthly', '{"filing_status":"married_jointly","step2_checkbox":true}')) = 147
        and round(pg_temp.fit(2005, 'semimonthly', '{"filing_status":"head_of_household"}')) = 101 and round(pg_temp.fit(2005, 'semimonthly', '{"filing_status":"head_of_household","step2_checkbox":true}')) = 174
        and round(pg_temp.fit(2005, 'semimonthly', '{"filing_status":"single"}')) = 147 and round(pg_temp.fit(2005, 'semimonthly', '{"filing_status":"single","step2_checkbox":true}')) = 251,
            'IRS bracket table, twice a month, $1,995 to $2,015: 62, 147, 101, 174, 147 and 251');
select t_ok(round(pg_temp.fit(4985, 'monthly', '{"filing_status":"married_jointly"}')) = 224 and round(pg_temp.fit(4985, 'monthly', '{"filing_status":"head_of_household"}')) = 319
        and round(pg_temp.fit(4985, 'monthly', '{"filing_status":"married_separately"}')) = 411 and round(pg_temp.fit(4985, 'monthly', '{"filing_status":"single","step2_checkbox":true}')) = 717,
            'IRS bracket table, monthly, $4,965 to $5,005: 224, 319, 411 and 717');
select t_ok(_w4_exempt_until(2026) = '2027-02-16' and _w4_exempt_until(2027) = '2028-02-15' and _w4_exempt_until(2030) = '2031-02-18',
            'An exempt claim ends February 15, or the next business day: Presidents'' Day in 2027, a weekend and Presidents'' Day in 2031');

-- ===== an employee signs their own =====
set role authenticated;
select pg_temp.me(:'E1');
select t_ok(my_w4() ->> 'name' = 'Eva Salas' and (my_w4() ->> 'may_file')::boolean and my_w4() -> 'current' = 'null' and my_w4() ->> 'statement' like 'Under penalties of perjury%', 'Eva sees that no W-4 is on file, and the words she signs under');
\set F '{"form_year": 2026, "filing_status": "head_of_household", "step3_children": "2,200", "step3_other": 500, "step4c_extra": "$25"}'
select t_ok(pg_temp.why(file_w4(null, (:'F'::jsonb || jsonb_build_object('form_year', extract(year from current_date)::int)), 'Eva Sales', 'self')) like 'To sign, type your name%', 'A name that is not hers is not a signature');
select t_ok(pg_temp.why(file_w4(:'E2', :'F', 'Eva Salas', 'self')) like 'You can sign only your own%', 'She can''t sign for someone else');
select t_ok(pg_temp.why(file_w4(null, :'F'::jsonb || '{"ssn": "666-12-3456"}', 'Eva Salas', 'self')) like '%never holds a Social Security number%', 'A Social Security number is not accepted');
select t_ok(pg_temp.why(file_w4(null, (:'F'::jsonb || jsonb_build_object('form_year', extract(year from current_date)::int, 'step4c_extra', 'lots')), 'Eva Salas', 'self')) like '%can''t be read%', 'nor an amount that can''t be read');
select t_ok(pg_temp.why(file_w4(null, '{"form_year": 2019, "filing_status": "single"}', 'Eva Salas', 'self')) like 'Use the 20%form%', 'nor an old form');
-- a made-up person signs without the brackets that say so (0876)
reset role;
update people set full_name = 'Eva Salas (synthetic)' where id = :'E1';
set role authenticated;
select file_w4(null, :'F'::jsonb || jsonb_build_object('form_year', extract(year from current_date)::int), '  eva   salas ', 'self') as r \gset
select t_ok(t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'effective')::date = current_date, 'Signed, and used from today');
select t_ok((my_w4() #>> '{current,step3_amount}')::numeric = 2700 and (my_w4() #>> '{current,step4c_extra}')::numeric = 25 and my_w4() #>> '{current,how}' = 'self', 'The two lines of Step 3 are added up, and she can read it back');
select t_ok((select count(*) from tax_elections) = 0, 'The table itself stays closed to her');
select t_ok(pg_temp.why(file_w4(:'E2', '{}', 'x', 'paper')) is not null and not t_allowed(person_w4(:'E2')), 'and she can''t enter or read anyone else''s');

-- ===== Payroll types in a paper one =====
select pg_temp.me(:'PAT');
select t_ok(pg_temp.why(file_w4(:'E2', '{"form_year": 2026, "filing_status": "single"}', null, 'paper')) like 'Give the date the employee signed it%', 'A paper form needs its signing date');
select t_ok(pg_temp.why(file_w4(:'PAT', '{"form_year": 2026, "filing_status": "single", "signed_on": "2026-12-01"}', null, 'paper')) is not null, 'Payroll staff never enter their own');
select t_ok(pg_temp.why(file_w4(:'E2', '{"form_year": 2026, "filing_status": "single", "step3_children": 2200, "step3_other": 500, "step3_amount": 500, "signed_on": "2026-12-01"}', null, 'paper')) like 'The total in Step 3%', 'A total smaller than its lines is sent back');
select t_ok(pg_temp.why(file_w4(:'E2', '{"form_year": 2026, "exempt": true, "step4c_extra": 10, "signed_on": "2026-12-01"}', null, 'paper')) like '%leaves Steps 2, 3 and 4 empty%', 'An exempt claim has no other entries');
select t_ok(pg_temp.why(file_w4(:'E2', '{"form_year": 2026, "filing_status": "single", "signed_on": "2026-12-01", "effective": "2028-01-01"}', null, 'paper')) like '%within about 30 days%', 'and is in use within about 30 days');
select t_ok(t_allowed(enter_election_for(:'E2', 'w4', current_date, '{"form_year": 2018, "filing_status": "married", "allowances": 2, "signed_on": "2018-08-01"}')), 'A form from before 2020 that is still in use can be typed in');
select t_ok((person_w4(:'E2') ->> 'answers_hidden')::boolean and person_w4(:'E2') #>> '{current,form_year}' = '2018' and not (person_w4(:'E2') -> 'current' ? 'filing_status'), 'A specialist sees that one is there, not its answers');
select pg_temp.me(:'PAM');
select t_ok(person_w4(:'E2') #>> '{current,filing_status}' = 'married', 'A manager reads the answers');

-- ===== the run uses it, on the day it applies =====
reset role;
delete from tax_elections;
insert into tax_elections (person, effective, form, how, signed_on, exempt_until) values
  (:'E1', '2027-01-01', '{"form_year": 2027, "filing_status": "head_of_household"}', 'self', '2027-01-01', null), (:'E1', '2027-02-01', '{"form_year": 2027, "filing_status": "married_jointly", "step2_checkbox": true}', 'self', '2027-01-20', null),
  (:'E2', '2026-03-01', '{"form_year": 2026, "exempt": true}', 'paper', '2026-03-01', _w4_exempt_until(2026));
set role authenticated;
select pg_temp.me(:'PAT');
select draft_pay_run('SEMI', '2027-01-31') ->> 'id' as r1 \gset
select draft_pay_run('SEMI', '2027-02-28') ->> 'id' as r2 \gset
reset role;
select t_ok(round(pg_temp.tax(:'r1', :'E1')) = 101 and round(pg_temp.tax(:'r2', :'E1')) = 147, 'January uses the W-4 in effect then, February the new one, and both stay on file');
select t_ok(pg_temp.tax(:'r1', :'E2') = 0 and exists (select 1 from pay_run_exceptions where run = :'r1' and person = :'E2' and kind = 'w4_exempt' and not blocking and message like '%through Feb 16, 2027%'), 'Exempt: nothing withheld, and the run says why and until when');
select t_ok(round(pg_temp.tax(:'r2', :'E2')) = 147 and exists (select 1 from pay_run_exceptions where run = :'r2' and person = :'E2' and kind = 'w4_exempt_ended' and not blocking), 'After it ends with no new form: Single with no entries, and the run says so');
select t_ok(not exists (select 1 from pay_run_exceptions where run in (:'r1', :'r2') and kind = 'no_w4'), 'Neither has "no W-4 on file"');

-- ===== an IRS lock-in letter =====
set role authenticated;
select pg_temp.me(:'PAT');
select t_ok(t_allowed(file_w4(:'E1', jsonb_build_object('form_year', extract(year from current_date)::int, 'filing_status', 'single', 'signed_on', current_date), null, 'irs_letter')), 'Payroll follows the IRS''s letter');
select pg_temp.me(:'E1');
select t_ok(pg_temp.why(file_w4(null, jsonb_build_object('form_year', extract(year from current_date)::int, 'filing_status', 'married_jointly'), 'Eva Salas', 'self')) like 'The IRS told the district%' and (my_w4() ->> 'locked_by_irs')::boolean, 'and her own form can''t undo it');

-- ===== a real district: off until the same lock as the bank and tax files opens =====
reset role;
update organizations set kind = 'district' where id = current_org();
update settings set value = 'true' where key = 'payroll_w4_rules';
set role authenticated;
select pg_temp.me(:'E2');
select t_ok(pg_temp.why(file_w4(null, jsonb_build_object('form_year', extract(year from current_date)::int, 'filing_status', 'single'), 'Eli Hart', 'self')) like '%off in every real district until counsel%' and not (my_w4() ->> 'may_file')::boolean, 'In a real district it is refused, and the screen says why, whatever the setting says');
reset role;
