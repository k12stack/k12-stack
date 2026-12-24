-- TRS shares that depend on the person, and TRS's monthly files (0608).
-- Run: core/tests/run.sh stacks/payroll/tests/trs_reports.test.sql
-- The expected amounts are TRS of Texas's own published examples (Statutory Minimum examples, effective 9/1/2025).
\set CFO  '00000000-0000-0000-0000-000000000003'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false), set_config('k12.numbers_key', repeat('n', 40), false);
update organizations set kind = 'demo' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'PAT');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2');
insert into people (id, full_name, title, level, employee_id) select ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'Case ' || i, 'Teacher', 1, 'T-' || i from generate_series(1, 7) i;
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist');
update authority_rules set department = 'payroll' where action like 'payroll.%';
create function pg_temp.me(p text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p, false), set_config('request.jwt.claims', jsonb_build_object('sub', p, 'aal', 'aal2', 'amr', jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;
create function pg_temp.p(i int) returns uuid language sql as $$ select ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid $$;
create function pg_temp.line(p text, n int) returns text language sql as $$ select (string_to_array(p, chr(13) || chr(10)))[n] $$;
create function pg_temp.amt(p_run text, i int, c text) returns numeric language sql as $$ select coalesce(sum(amount), 0) from pay_run_lines where run = p_run and person = pg_temp.p(i) and code = c $$;
insert into earning_codes (code, name, federal_taxable, trs_creditable) values ('REG', 'Regular pay', true, true) on conflict (org_id, code) do update set federal_taxable = true, trs_creditable = true;
insert into pay_groups (id, name, frequency) values ('MON', 'Monthly', 'monthly');
update settings set value = '"not_participating"' where key = 'payroll_social_security';
insert into records (kind, key, name, data) values ('account_code', 'GRANT', 'Grant pay', '{"fasrg":{"fund":"211","function":"11","object":"6119","org":"001","sub":"00","pic":"99"}}'), ('account_code', 'LOCALPAY', 'Local pay', '{"fasrg":{"fund":"199","function":"11","object":"6119","org":"001","sub":"00","pic":"11"}}');
-- the published examples: 1 has no grant; 2 is half grant; 3 has more grant than the state minimum; 4 is all grant.
-- 5 is a new member; 6 is a job with no state minimum; 7 is a retiree over the limit.
insert into payroll_people (person, employee_id, pay_group, status, pay_type, check_amount, checks, first_check, starts, account, trs_eligible, daily_rate)
  select pg_temp.p(i), 'T-' || i, 'MON', 'Active', 'Salaried', case when i = 1 then 3000 else 4000 end, 12, '2026-09-30', '2026-08-01', t_rec('account_code', case when i = 4 then 'GRANT' else 'LOCALPAY' end), i <> 7, 200 from generate_series(1, 7) i;
update payroll_people set splits = '[{"starts":"2026-08-01","splits":[{"account":"GRANT","percent":50},{"account":"LOCALPAY","percent":50}]}]' where person = pg_temp.p(2);
update payroll_people set splits = '[{"starts":"2026-08-01","splits":[{"account":"GRANT","percent":87.5},{"account":"LOCALPAY","percent":12.5}]}]' where person = pg_temp.p(3);

set role authenticated;
select pg_temp.me(:'PAT');
select save_trs_people('[{"employee_id":"T-1","position_code":"2","employment_type":"f","contract_from":"2026-08-01","contract_to":"2027-06-30","state_minimum":2830,"hours_week":40},
  {"employee_id":"T-2","position_code":"02","employment_type":"F","contract_from":"2026-08-01","contract_to":"2027-06-30","state_minimum":3396,"hours_week":40},{"employee_id":"T-3","position_code":"02","employment_type":"F","contract_from":"2026-08-01","contract_to":"2027-06-30","state_minimum":3396,"hours_week":40},
  {"employee_id":"T-4","position_code":"02","employment_type":"F","contract_from":"2026-08-01","contract_to":"2027-06-30","state_minimum":3396,"hours_week":40},{"employee_id":"T-5","position_code":"02","employment_type":"F","contract_from":"2026-08-01","contract_to":"2027-06-30","state_minimum":3396,"first_day":"2026-08-20","hours_week":40},
  {"employee_id":"T-7","position_code":"04","employment_type":"F","retired_on":"2015-06-30","care_enrolled":true,"over_limit":true,"hours_week":40},{"employee_id":"T-9","position_code":"02"},{"employee_id":"T-6","position_code":"44"},{"employee_id":"P-2","position_code":"03"}]') as s \gset
select t_ok((:'s'::jsonb ->> 'done')::int = 6 and jsonb_array_length(:'s'::jsonb -> 'left') = 3, 'A pasted list goes in; the rows that can''t be used say why, and no one sets their own');
select draft_pay_run('MON', '2026-10-15') ->> 'id' as r1 \gset
reset role;
select t_ok(pg_temp.amt(:'r1', 1, 'TRS') = 247.50 and pg_temp.amt(:'r1', 1, 'TRS_ER') = 56.60 and pg_temp.amt(:'r1', 1, 'TRS_SM') = 14.03 and pg_temp.amt(:'r1', 1, 'TRS_GRANT') = 0, 'TRS example 1: 3,000 with a 2,830 minimum owes 56.60 and 14.03');
select t_ok(pg_temp.amt(:'r1', 2, 'TRS_ER') = 67.92 and pg_temp.amt(:'r1', 2, 'TRS_SM') = 49.83 and pg_temp.amt(:'r1', 2, 'TRS_GRANT') = 165 and pg_temp.amt(:'r1', 2, 'TRS_GRANT_CARE') = 25, 'TRS example 2: half paid by a grant');
select t_ok(pg_temp.amt(:'r1', 3, 'TRS_ER') = 67.92 and pg_temp.amt(:'r1', 3, 'TRS_SM') = 41.25 and pg_temp.amt(:'r1', 3, 'TRS_GRANT') = 288.75 and pg_temp.amt(:'r1', 3, 'TRS_GRANT_CARE') = 43.75, 'TRS example 3: the grant pays more than the state minimum');
select t_ok(pg_temp.amt(:'r1', 4, 'TRS_ER') = 67.92 and pg_temp.amt(:'r1', 4, 'TRS_SM') = 0 and pg_temp.amt(:'r1', 4, 'TRS_GRANT') = 330 and pg_temp.amt(:'r1', 4, 'TRS_GRANT_CARE') = 50, 'TRS example 4: all of it from a grant');
select t_ok(pg_temp.amt(:'r1', 5, 'TRS_NEW') = 330 and pg_temp.amt(:'r1', 5, 'TRS_SM') = 0 and pg_temp.amt(:'r1', 5, 'TRS_ER') = 67.92, 'A new member: the district pays the state''s share, and no statutory minimum');
select t_ok(pg_temp.amt(:'r1', 6, 'TRS_ER') = 80 and pg_temp.amt(:'r1', 6, 'TRS_SM') = 0, 'A job with no state minimum: 2% of all of it');
select t_ok(pg_temp.amt(:'r1', 7, 'TRS') = 0 and pg_temp.amt(:'r1', 7, 'TRS_SUR') = 660 and pg_temp.amt(:'r1', 7, 'TRS_CARE_SUR') = 535, 'A retiree over the monthly limit: both surcharges, nothing withheld');
select t_ok((select message from pay_run_exceptions where run = :'r1' and kind = 'trs_not_figured') like '1 TRS members have no TRS details%', 'The run says who still has no TRS details');
select t_ok((select sum(amount) filter (where kind = 'earning') - sum(amount) filter (where kind in ('tax', 'deduction')) from pay_run_lines where run = :'r1') = (select net from pay_runs where id = :'r1'), 'None of it comes out of anyone''s pay');
update pay_runs set status = 'Released', released_at = now() where id = :'r1';
insert into paychecks (run, person, gross, net, number, pay_date) select :'r1', person, sum(amount) filter (where kind = 'earning'), 1000, row_number() over (), '2026-10-30' from pay_run_lines where run = :'r1' group by person;

-- a second check in the same month: the month as a whole decides
set role authenticated;
select pg_temp.me(:'PAT');
select draft_pay_run('MON', '2026-10-31') ->> 'id' as r2 \gset
reset role;
select t_ok(pg_temp.amt(:'r2', 1, 'TRS_ER') = 0 and pg_temp.amt(:'r2', 1, 'TRS_SM') = 247.50 and pg_temp.amt(:'r2', 7, 'TRS_CARE_SUR') = 0 and pg_temp.amt(:'r2', 7, 'TRS_SUR') = 660, 'Two checks in a month: the state minimum and the TRS-Care surcharge count once');
delete from pay_run_exceptions where run = :'r2'; delete from pay_run_lines where run = :'r2'; delete from pay_runs where id = :'r2';

-- a new member's 90 days end in November; December is an ordinary month
set role authenticated;
select pg_temp.me(:'PAT');
select draft_pay_run('MON', '2026-12-31') ->> 'id' as r3 \gset
reset role;
select t_ok(pg_temp.amt(:'r3', 5, 'TRS_NEW') = 0 and pg_temp.amt(:'r3', 5, 'TRS_SM') = 49.83, 'After the month with the 90th day, the statutory minimum starts');
delete from pay_run_exceptions where run = :'r3'; delete from pay_run_lines where run = :'r3'; delete from pay_runs where id = :'r3';

-- a charter school
update settings set value = '"charter"' where key = 'trs_employer_kind';
set role authenticated;
select pg_temp.me(:'PAT');
select draft_pay_run('MON', '2026-11-30') ->> 'id' as r4 \gset
reset role;
select t_ok(pg_temp.amt(:'r4', 1, 'TRS_ER') = 60 and pg_temp.amt(:'r4', 1, 'TRS_SM') = 14.03, 'A charter school pays its 2% on all of it');
update settings set value = '"district"' where key = 'trs_employer_kind';
delete from pay_run_exceptions where run = :'r4'; delete from pay_run_lines where run = :'r4'; delete from pay_runs where id = :'r4';

-- a retiree not marked, with too many hours
update trs_people set over_limit = false where person = pg_temp.p(7);
insert into pay_hours (timesheet, person, week_start, week_end, regular_hours, regular_rate, status) select gen_random_uuid(), pg_temp.p(7), d::date, d::date + 6, 30, 20, 'Approved' from generate_series(date '2026-11-02', date '2026-11-23', interval '7 days') d;
set role authenticated;
select draft_pay_run('MON', '2026-11-30') ->> 'id' as r5 \gset
reset role;
select t_ok(exists (select 1 from pay_run_exceptions where run = :'r5' and kind = 'retiree_hours' and message like '%120 hours in November%') and pg_temp.amt(:'r5', 7, 'TRS_SUR') = 0, 'A retiree with over 92 hours who is not marked is pointed out');
delete from pay_run_exceptions where run = :'r5'; delete from pay_run_lines where run = :'r5'; delete from pay_runs where id = :'r5';

-- ===== the monthly files =====
insert into district_filing (legal_name, ein, street, city, state, zip, contact_name, contact_phone, contact_email, trs_number) values ('Demo ISD', '007654321', '1 A St', 'Demo', 'TX', '77000', 'Pam Lee', '5550100100', 'p@demo.example', '99');
select _keep_number('person', pg_temp.p(i), 'tax', 'ssn', jsonb_build_object('number', '66610000' || i), '{}'), _keep_number('person', pg_temp.p(i), 'facts', null, jsonb_build_object('first', 'Case', 'last', 'Example' || i, 'street', i || ' Made Up Ln', 'city', 'Demo', 'state', 'TX', 'zip', '77000', 'born', '1980-01-0' || i, 'sex', 'F'), '{}') from generate_series(1, 7) i where i <> 6;
update locked_numbers set status = 'Verified' where kind = 'tax';
insert into payroll_calendars (code, school_year, days) select 'CAL', '2026-2027', array_agg(d::date) from generate_series(date '2026-10-01', date '2026-10-30', interval '1 day') d where extract(isodow from d) < 6 and d <> date '2026-10-12';
update payroll_people set calendar = 'CAL' where person = pg_temp.p(1);
set role authenticated;
select pg_temp.me(:'PAM');
select make_trs_file('RP', '2026-10-15') as f \gset
select :'f'::jsonb ->> 'text' as t \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 5 and :'f'::jsonb #>> '{left_out,0,name}' = 'Case 6' and jsonb_array_length(:'f'::jsonb -> 'left_out') = 1, 'Five on the payroll report; the one missing something is named, and the retiree is not on it');
select t_ok(length(pg_temp.line(:'t', 1)) = 337 and (select bool_and(length(l) = 243) from regexp_split_to_table(rtrim(:'t', chr(13) || chr(10)), '\r\n') with ordinality x(l, o) where o > 1), 'The header is 337 long and each person 243');
select t_ok(left(pg_temp.line(:'t', 1), 27) = '0099' || '102026' || '000005' || '00001900000', 'The header: employer, month, count and eligible pay');
select pg_temp.line(:'t', 2) as w \gset
select t_ok(left(:'w', 22) = 'RP2066610000101011980F' and substr(:'w', 23, 8) = 'EXAMPLE1' and substr(:'w', 107, 10) = '0200040' || '21 ', 'RP20: who, the position, scheduled hours, and 21 days from the calendar') ;
select t_ok(substr(:'w', 117, 45) = '000300000' || '000000000' || '000300000' || '000024750' || '000001950' and substr(:'w', 217, 27) = '000005660' || '000283000' || '000001403', 'RP20: the pay, the member''s part, the 2%, the state minimum and the statutory minimum');
select t_ok(substr(pg_temp.line(:'t', 3), 181, 27) = '000200000' || '000016500' || '000002500' and substr(pg_temp.line(:'t', 6), 208, 9) = '000033000' and substr(pg_temp.line(:'t', 6), 226, 18) = repeat('0', 18), 'RP20: the grant''s part, and a new member''s');
select t_ok((:'f'::jsonb ->> 'total')::numeric = (trs_month('2026-10-01') #>> '{sums,owed}')::numeric - 660 - 535 - (select sum(amount) from pay_run_lines where run = :'r1' and person = pg_temp.p(6) and code like 'TRS%'), 'The file''s total is what the screen says is owed, less the retiree and the one left out');
select t_ok((trs_month('2026-10-01') ->> 'gaps')::int = 1 and (trs_month('2026-10-01', null, true) ->> 'total')::int = 1, 'The month''s list can show only who has a gap');

select make_trs_file('ER', '2026-10-01') as f \gset
select t_ok(length(pg_temp.line(:'f'::jsonb ->> 'text', 1)) = 85 and length(pg_temp.line(:'f'::jsonb ->> 'text', 2)) = 159 and pg_temp.line(:'f'::jsonb ->> 'text', 1) like '0099102026000001' || '00000400000' || '00000066000' || '00000053500' || '%', 'The retiree report: one retiree, both surcharges');
select t_ok(substr(pg_temp.line(:'f'::jsonb ->> 'text', 2), 107, 53) = '04F176' || '22 ' || '000400000' || '000066000' || '000053500' || '10012026' || '10312026' || 'N', 'ER20: full time, hours and days, pay and surcharges');

select make_trs_file('ED', '2026-10-01') as f \gset
select :'f'::jsonb ->> 'text' as t \gset
select t_ok(pg_temp.line(:'t', 1) = '0099102026000000010' and (select string_agg(left(l, 4) || length(l), ',') from (select l from regexp_split_to_table(rtrim(:'t', chr(13) || chr(10)), '\r\n') with ordinality x(l, o) where o in (2, 3)) q) = 'ED20431,ED40156', 'Employee data: an address and a job record for each of five people');
select t_ok(substr(pg_temp.line(:'t', 3), 107, 50) = 'YN' || '08012026' || '08012026' || '06302027' || '0240F MS00000N ' || '00000000 ', 'ED40: a member, the contract dates, a teacher, full time, Medicare only, salaried');
select t_ok(pg_temp.why(make_trs_file('ED', '2026-11-01')) like 'No one belongs%', 'Once reported, they are not reported again');
reset role;
update payroll_people set status = 'Ended', ends = '2026-11-20' where person = pg_temp.p(3);
set role authenticated;
select make_trs_file('ED', '2026-11-01') as f \gset
select t_ok(right(pg_temp.line(:'f'::jsonb ->> 'text', 4), 24) = '11202026' || 'E' || '112026' || '000000000', 'Someone who left is reported in that month');
select t_ok(not exists (select 1 from number_files where kind = 'TRS RP' and source <> '2026-10') and (make_trs_file('RP', '2026-10-01') ->> 'again')::boolean, 'A second copy of a month asks why');
