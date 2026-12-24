-- The state's quarterly wage report (0615), checked place by place in both layouts.
-- Run: core/tests/run.sh stacks/payroll/tests/state_wage_report.test.sql
-- Every number here is made up (see full_numbers.test.sql).
\set CFO  '00000000-0000-0000-0000-000000000003'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
\set E3   '00000000-0000-0000-0000-0000000000e6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false), set_config('k12.numbers_key', repeat('n', 40), false);
update organizations set kind = 'demo' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'E1'), (:'E2'), (:'E3');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'),
  (:'E1', :'E1', 'Eva Núñez-Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2'), (:'E3', :'E3', 'Ed Cole', 'Driver', 1, 'E-3');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist');
update authority_rules set department = 'payroll' where action like 'payroll.%';
insert into payroll_people (person, employee_id, status) values (:'E1', 'E-1', 'Active'), (:'E2', 'E-2', 'Active'), (:'E3', 'E-3', 'Active');
insert into pay_groups (id, name, frequency) values ('MON', 'Monthly', 'monthly') on conflict do nothing;
create function pg_temp.me(p text, p_code boolean default true) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p, false),
         set_config('request.jwt.claims', jsonb_build_object('sub', p, 'aal', case when p_code then 'aal2' else 'aal1' end,
           'amr', case when p_code then jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)) else '[]'::jsonb end)::text, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;
create function pg_temp.line(p text, n int) returns text language sql as $$ select (string_to_array(p, chr(13) || chr(10)))[n] $$;
insert into earning_codes (code, name, federal_taxable, trs_creditable) values ('REG', 'Regular pay', true, true), ('MILES', 'Mileage paid back', false, false) on conflict (org_id, code) do update set federal_taxable = excluded.federal_taxable;
insert into deduction_codes (code, name, side, reduces_federal, reduces_trs) values ('TSA', 'Annuity', 'employee', true, false);
select _keep_number('person', :'E1', 'tax', 'ssn', '{"number":"666123456"}', '{}'), _keep_number('person', :'E1', 'facts', null, '{"first":"Eva","middle":"Quinn","last":"Núñez-Salas","street":"1 Made Up Ln","city":"Demo","state":"TX","zip":"77000"}', '{}'),
       _keep_number('person', :'E2', 'tax', 'ssn', '{"number":"666223456"}', '{}'), _keep_number('person', :'E2', 'facts', null, '{"first":"Eli","last":"Hart","street":"2 Made Up Ln","city":"Demo","state":"TX","zip":"770001234"}', '{}');
update locked_numbers set status = 'Verified', effective = '2026-01-01' where kind <> 'facts';
update payroll_people set pay_type = 'Salaried', starts = '2026-01-05' where person = :'E1';
update payroll_people set pay_type = 'Hourly', starts = '2026-08-03' where person = :'E2';
update payroll_people set pay_type = 'Salaried', starts = '2026-08-20', ends = '2026-09-10' where person = :'E3';
insert into pay_hours (timesheet, person, week_start, week_end, regular_hours, regular_rate) values (gen_random_uuid(), :'E2', '2026-08-09', '2026-08-15', 40, 25), (gen_random_uuid(), :'E2', '2026-09-20', '2026-09-26', 40, 25);
insert into pay_runs (id, pay_group, pay_date, status, released_at) values ('PR-W1', 'MON', '2026-06-30', 'Released', now()), ('PR-W2', 'MON', '2026-07-31', 'Released', now()), ('PR-W3', 'MON', '2026-09-30', 'Released', now()), ('PR-W4', 'MON', '2026-10-01', 'Released', now()), ('PR-W5', 'MON', '2026-09-15', 'Approved', null);
insert into paychecks (id, run, person, gross, net, number, pay_date, status) values ('PC-W1', 'PR-W1', :'E1', 7000, 1, 1, '2026-06-30', 'Issued'), ('PC-W2', 'PR-W2', :'E1', 5000, 1, 2, '2026-07-31', 'Issued'), ('PC-W3', 'PR-W3', :'E1', 5000, 1, 3, '2026-09-30', 'Issued'), ('PC-W4', 'PR-W3', :'E2', 2000, 1, 4, '2026-09-30', 'Issued'),
  ('PC-W5', 'PR-W2', :'E2', 900, 1, 5, '2026-07-31', 'Voided'), ('PC-W6', 'PR-W4', :'E1', 5000, 1, 6, '2026-10-01', 'Issued'), ('PC-W7', 'PR-W3', :'E3', 1000.55, 1, 7, '2026-09-30', 'Issued');
insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation) select r, p::uuid, k, c, a, '{}', 'test' from (values
  ('PR-W1', :'E1', 'earning', 'REG', 7000), ('PR-W2', :'E1', 'earning', 'REG', 5000), ('PR-W2', :'E1', 'deduction', 'TSA', 400), ('PR-W2', :'E1', 'tax', 'TRS', 412.5), ('PR-W2', :'E1', 'earning', 'MILES', 60), ('PR-W3', :'E1', 'earning', 'REG', 5000),
  ('PR-W3', :'E2', 'earning', 'REG', 2000), ('PR-W2', :'E2', 'earning', 'REG', 900), ('PR-W4', :'E1', 'earning', 'REG', 5000), ('PR-W3', :'E3', 'earning', 'REG', 1000.55)) v(r, p, k, c, a);

set role authenticated;
select pg_temp.me(:'E1');
select t_ok(not t_allowed(wage_report(2026, 3)) and not t_allowed(make_wage_file(2026, 3)) and not t_allowed(leave_off_wage_report(:'E1', 2026, 3, 'I would rather not be on it')), 'Only Payroll sees the report, and no one takes themselves off it');
select pg_temp.me(:'PAM');
select t_ok(t_allowed(wage_report(2026, 3)) and not t_allowed(wage_report(2026, 5)) and not t_allowed(wage_report(null, 1)), 'A quarter is 1 to 4');
select wage_report(2026, 3) as v \gset
select t_ok((:'v'::jsonb -> 'sums' ->> 'wages')::numeric = 13000.55 and (:'v'::jsonb ->> 'not_wages')::numeric = 60, 'Wages are all pay by pay date: nothing taken out for an annuity or TRS, no voided check, no mileage, not October 1');
select t_ok((:'v'::jsonb -> 'sums' ->> 'taxable')::numeric = 2000 + 2000 + 1000.55, 'Taxed only up to 9,000 for the year: Eva had 7,000 before this quarter');
select t_ok((:'v'::jsonb -> 'sums' ->> 'm1')::int = 1 and (:'v'::jsonb -> 'sums' ->> 'm2')::int = 2 and (:'v'::jsonb -> 'sums' ->> 'm3')::int = 1, 'On the 12th: a salary counts while the job runs, hours count in the week that holds it, and a job from Aug 20 to Sept 10 never does');
select t_ok((:'v'::jsonb ->> 'gaps')::int = 1 and :'v'::jsonb -> 'rows' -> 0 ->> 'name' = 'Ed Cole' and :'v'::jsonb -> 'rows' -> 0 ->> 'gap' like 'No verified%' and (:'v'::jsonb ->> 'waiting')::int = 1 and :'v'::jsonb ->> 'due' = '2026-10-31', 'Whoever is missing something comes first, with the due date and the run not released');
select t_ok((wage_report(2026, 3, 'hart') ->> 'total')::int = 1 and (wage_report(2026, 3, null, 'gaps') ->> 'total')::int = 1 and (wage_report(2026, 3, null, 'off') ->> 'total')::int = 0 and jsonb_array_length(wage_report(2026, 3, null, 'all', 50) -> 'rows') = 0, 'It searches, filters and pages');

-- ===== what the file needs first =====
select t_ok(pg_temp.why(make_wage_file(2026, 3)) like 'The district''s own details%', 'It asks for the district''s details');
select pg_temp.me(:'CFO');
select t_ok(t_allowed(save_district_filing('{"legal_name":"Demo Independent School District #1","ein":"00-7654321","street":"100 Practice Way #4","city":"Demo","state":"tx","zip":"770001234","contact_name":"Pam Lee","contact_phone":"555-010-0100","contact_email":"pam@demo.example"}')), 'The chief sets them');
select pg_temp.me(:'PAM');
select t_ok(pg_temp.why(make_wage_file(2026, 3)) like '%not released%', 'A run not released stops it, so the report is the whole quarter');
select t_ok(pg_temp.why(make_wage_file(extract(year from current_date)::int, extract(quarter from current_date)::int)) like 'That quarter is not over%', 'A quarter still running makes no file');
reset role;
delete from pay_runs where id = 'PR-W5';
set role authenticated;
select t_ok(pg_temp.why(make_wage_file(2026, 3)) like 'The district''s state employer account%', 'Then the state''s account');
\set W '{"account":"01-234567-8","pays":"Reimburses the state","layout":"QuickFile","naics":"611110","county":"079","outside_county":"0"'
select t_ok(not t_allowed(save_wage_filing((:'W' || '}')::jsonb)), 'A payroll manager can''t set it');
select pg_temp.me(:'CFO');
select t_ok(not t_allowed(save_wage_filing((:'W' || ',"account":"1234"}')::jsonb)) and not t_allowed(save_wage_filing((:'W' || ',"pays":"Pays the tax"}')::jsonb)) and not t_allowed(save_wage_filing((:'W' || ',"county":"Bend"}')::jsonb)) and not t_allowed(save_wage_filing((:'W' || ',"layout":"Paper"}')::jsonb)) and not t_allowed(save_wage_filing('{}')), 'It refuses a short account, a tax with no rate, a county by name, a layout it does not have, and nothing at all');
select t_ok(t_allowed(save_wage_filing((:'W' || '}')::jsonb)), 'The chief over Payroll sets it');
select pg_temp.me(:'PAM', false);
select t_ok(pg_temp.why(make_wage_file(2026, 3)) like 'Enter a code%', 'It takes a fresh code');
select pg_temp.me(:'PAM');
select make_wage_file(2026, 3) as f \gset
select t_ok(not t_allowed(:'f'::jsonb) and :'f'::jsonb -> 'left_out' @> '[{"name":"Ed Cole"}]' and :'f'::jsonb -> 'text' is null, 'One person with no number stops it and is named: the state takes one report with everyone in it');
select pg_temp.me(:'PAT');
select t_ok(not t_allowed(leave_off_wage_report(:'E3', 2026, 3, 'Work the state does not cover')), 'A specialist can''t leave someone off');
select pg_temp.me(:'PAM');
select t_ok(not t_allowed(leave_off_wage_report(:'E3', 2026, 3, 'no')) and not t_allowed(leave_off_wage_report(:'E3', 2026, 3, 'It is 666-12-3456, not theirs')) and not t_allowed(leave_off_wage_report(:'PAM', 2026, 3, 'Work the state does not cover')) and not t_allowed(leave_off_wage_report(:'E3', 2026, 3, null)), 'It wants a real reason with no long number, never your own pay, and there is nothing to put back yet');
select t_ok(t_allowed(leave_off_wage_report(:'E3', 2026, 3, 'A trustee: work the state does not cover')), 'A manager leaves one off with the reason');
select t_ok((wage_report(2026, 3) ->> 'off')::int = 1 and (wage_report(2026, 3) ->> 'off_wages')::numeric = 1000.55 and (wage_report(2026, 2) ->> 'off')::int = 0, 'From that quarter on, and the list still shows it');

-- ===== the older layout, which QuickFile takes =====
select make_wage_file(2026, 3) as f \gset
select :'f'::jsonb ->> 'text' as t \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 2 and (:'f'::jsonb ->> 'total')::numeric = 12000 and :'f'::jsonb ->> 'name' = 'state_wages_2026_q3.txt' and length(:'f'::jsonb ->> 'name') <= 45, 'Two people, 12,000');
select t_ok((select bool_and(length(l) = 275) and count(*) = 7 and string_agg(left(l, 1), '' order by n) = 'ABESSTF' from regexp_split_to_table(rtrim(:'t', chr(13) || chr(10)), '\r\n') with ordinality x(l, n)), 'Every record is 275 long, in the state''s order');
select t_ok(left(pg_temp.line(:'t', 1), 163) = 'A2026007654321UTAX     ' || rpad('DEMO INDEPENDENT SCHOOL DISTRICT #1', 50) || rpad('100 PRACTICE WAY #4', 40) || rpad('DEMO', 25) || 'TX' || repeat(' ', 13) || '77000-1234'
  and substr(pg_temp.line(:'t', 1), 164, 50) = rpad('PAM LEE', 30) || '5550100100' || repeat(' ', 10) and substr(pg_temp.line(:'t', 1), 214, 1) = 'Y' and substr(pg_temp.line(:'t', 1), 243, 8) = to_char(current_date, 'MMDDYYYY'), 'Who sends it');
select t_ok(left(pg_temp.line(:'t', 2), 38) = 'B2026007654321' || repeat(' ', 20) || 'UTAX', 'The basic record');
select t_ok(left(pg_temp.line(:'t', 3), 14) = 'E2026007654321' and substr(pg_temp.line(:'t', 3), 149, 10) = '-123477000' and substr(pg_temp.line(:'t', 3), 167) = rpad('UTAX48012345678611110091', 109), 'The employer: account 012345678, a school, the quarter ending in month 09, with wages');
select t_ok(pg_temp.line(:'t', 4) = 'S666223456' || rpad('HART', 20) || rpad('ELI', 12) || ' 48' || repeat(' ', 18) || '00000000200000' || repeat(' ', 14) || '00000000200000' || repeat(' ', 37) || 'UTAX012345678611110' || repeat(' ', 10) || '00000' || repeat(' ', 35) || '010' || '092026' || repeat(' ', 55), 'Eli: 2,000, there on the 12th of August only');
select t_ok(pg_temp.line(:'t', 5) = 'S666123456' || rpad('NUNEZ-SALAS', 20) || rpad('EVA', 12) || 'Q48' || repeat(' ', 18) || '00000001000000' || repeat(' ', 14) || '00000000200000' || repeat(' ', 37) || 'UTAX012345678611110' || repeat(' ', 10) || '00000' || repeat(' ', 35) || '111' || '092026' || repeat(' ', 55), 'Eva: 10,000 paid, 2,000 of it taxable, there all three months');
select t_ok(pg_temp.line(:'t', 6) = rpad('T0000002UTAX' || repeat(' ', 14) || '00000001200000' || repeat(' ', 14) || '00000000400000' || repeat(' ', 13) || '.00000' || repeat('0', 13) || repeat(' ', 126) || '0000001' || '0000002' || '0000001' || '079' || '0000000', 275), 'The totals: a district that reimburses the state owes no tax');
select t_ok(pg_temp.line(:'t', 7) = rpad('F00000000020000000001UTAX' || repeat(' ', 15) || '000000001200000' || repeat(' ', 15) || '000000000400000', 275), 'The last record');
select t_ok(:'f'::jsonb ->> 'note' like '%QuickFile%' and pg_temp.why(make_wage_file(2026, 3)) like '%made this file on%' and (make_wage_file(2026, 3) ->> 'again')::boolean and not t_allowed(make_wage_file(2026, 3, 'for 666123456')), 'It says where to take it, and a second one asks why');
select t_ok(wage_report(2026, 3) -> 'changed' = 'null', 'What was filed is still what was paid');

-- ===== the newer layout, and a district that pays the tax =====
select pg_temp.me(:'CFO');
select t_ok(t_allowed(save_wage_filing((:'W' || ',"layout":"TxUS","pays":"Pays the tax","rate":"0.25"}')::jsonb)), 'The chief changes the layout and the rate');
select pg_temp.me(:'PAM');
select t_ok((wage_report(2026, 3) ->> 'tax')::numeric = 10, 'A quarter of one percent of 4,000');
select make_wage_file(2026, 3, 'The state moved to its new system') as f \gset
select :'f'::jsonb ->> 'text' as t \gset
select t_ok((select bool_and(length(l) = 275) and string_agg(left(l, 1), '' order by n) = 'AESSTF' from regexp_split_to_table(rtrim(:'t', chr(13) || chr(10)), '\r\n') with ordinality x(l, n)) and :'t' !~ '[#%]', 'The new layout has no basic record and no # or %');
select t_ok(left(pg_temp.line(:'t', 1), 23) = 'A    007654321' || repeat(' ', 9) and substr(pg_temp.line(:'t', 1), 154, 10) = '77000-1234' and substr(pg_temp.line(:'t', 1), 208, 40) = rpad('pam@demo.example', 40), 'Who sends it, with an email');
select t_ok(substr(pg_temp.line(:'t', 2), 149, 10) = '77000-1234' and substr(pg_temp.line(:'t', 2), 167) = rpad('UTAX48' || rpad('012345678', 15) || '091', 109), 'The employer');
select t_ok(pg_temp.line(:'t', 3) = 'S666223456' || rpad('HART', 20) || rpad('ELI', 12) || ' 48' || repeat(' ', 18) || '00000000200000' || repeat(' ', 85) || rpad('012345678', 15) || repeat(' ', 35) || '010' || '092026' || repeat('0', 15) || '  ' || '00' || repeat(' ', 35), 'Eli again: wages in 64, account in 163, months in 213, quarter in 216, an original in 239');
select t_ok(pg_temp.line(:'t', 5) = rpad('T0000002' || repeat(' ', 18) || '00000001200000' || '00000000800000' || '00000000400000' || repeat(' ', 13) || '092026' || repeat(' ', 139) || '0000001' || '0000002' || '0000001', 275) and pg_temp.line(:'t', 6) = rpad('F0000000002' || repeat(' ', 29) || '000000001200000', 275), 'The totals');

-- ===== after it was filed =====
reset role;
update paychecks set status = 'Voided' where id = 'PC-W4';
insert into payroll_ytd_opening (employee_id, tax_year, code, amount) values ('E-1', 2026, 'MED_WAGES', 1500), ('E-1', 2026, 'FIT_WAGES', 1100);
set role authenticated;
select t_ok(wage_report(2026, 3) -> 'changed' ->> 'was' = '12000.00' and (wage_report(2026, 3) -> 'sums' ->> 'wages')::numeric = 10000, 'A check voided later: the screen says the quarter no longer matches what was filed');
select t_ok((wage_report(2026, 3) -> 'sums' ->> 'taxable')::numeric = 500, 'Pay the old system made that year counts toward the 9,000');
select t_ok(t_allowed(leave_off_wage_report(:'E3', 2026, 4, null)) and (wage_report(2026, 3) ->> 'off')::int = 1 and not t_allowed(leave_off_wage_report(:'E3', 2026, 4, null)), 'Back on from the next quarter, the one already reported stays as it was');
select t_ok(t_allowed(leave_off_wage_report(:'E3', 2026, 3, null)), 'Someone left off goes back on');
select t_ok((wage_report(2026, 3) ->> 'off')::int = 0, 'and the report shows it');
reset role;
select t_ok((select count(*) = 1 and bool_and(ended_by = :'PAM' and reason like 'A trustee%') from wage_report_left_out), 'What was decided before stays on file');
select t_ok((select count(*) = 2 and bool_and(kind = 'State wages') from number_files where source = '2026 Q3') and not exists (select 1 from number_files where to_jsonb(number_files)::text like '%666223456%'), 'The log keeps totals, never a number');
update organizations set kind = 'district' where id = current_org();
set role authenticated;
select t_ok(pg_temp.why(make_wage_file(2026, 3, 'x')) like 'Full numbers are off%' and t_allowed(wage_report(2026, 3)) and (wage_report(2026, 3) ->> 'gaps')::int = 0, 'A real district makes no file yet, and still sees its figures');
reset role;
