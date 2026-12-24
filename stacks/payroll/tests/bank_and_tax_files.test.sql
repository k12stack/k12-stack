-- Files for the bank, Social Security and the IRS (0607), checked position by position.
-- Run: core/tests/run.sh stacks/payroll/tests/bank_and_tax_files.test.sql
-- Every number here is made up (see full_numbers.test.sql).
\set CFO  '00000000-0000-0000-0000-000000000003'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
\set E3   '00000000-0000-0000-0000-0000000000e6'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false), set_config('k12.numbers_key', repeat('n', 40), false);
update organizations set kind = 'demo' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'E1'), (:'E2'), (:'E3');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'),
  (:'E1', :'E1', 'Eva Núñez-Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2'), (:'E3', :'E3', 'Ed Cole', 'Driver', 1, 'E-3');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'RAY', 'purchasing', 'Specialist'), (:'TESS', 'purchasing', 'Manager');
update authority_rules set department = 'payroll' where action like 'payroll.%';
insert into payroll_people (person, employee_id, status) values (:'E1', 'E-1', 'Active'), (:'E2', 'E-2', 'Active'), (:'E3', 'E-3', 'Active');
insert into pay_groups (id, name, frequency) values ('MON', 'Monthly', 'monthly') on conflict do nothing;
create function pg_temp.me(p text, p_code boolean default true) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p, false),
         set_config('request.jwt.claims', jsonb_build_object('sub', p, 'aal', case when p_code then 'aal2' else 'aal1' end,
           'amr', case when p_code then jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)) else '[]'::jsonb end)::text, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;
create function pg_temp.line(p text, n int) returns text language sql as $$ select (string_to_array(p, chr(13) || chr(10)))[n] $$;
insert into earning_codes (code, name, federal_taxable, trs_creditable) values ('REG', 'Regular pay', true, true) on conflict do nothing;
insert into deduction_codes (code, name, side, reduces_federal, reduces_trs) values ('TSA', 'Annuity', 'employee', true, false), ('HEALTH_ER', 'District health share', 'employer', false, false);

-- ===== the numbers and the district =====
select _keep_number('person', :'E1', 'tax', 'ssn', '{"number":"666123456"}', '{}'), _keep_number('person', :'E1', 'bank', null, '{"routing":"990000026","account":"5550001234"}', '{"bank_name":"Demo Bank","account_type":"checking"}'),
       _keep_number('person', :'E1', 'facts', null, '{"first":"Eva","middle":"Q","last":"Núñez-Salas","street":"1 Made Up Ln","city":"Demo","state":"TX","zip":"77000"}', '{}'),
       _keep_number('person', :'E2', 'tax', 'ssn', '{"number":"666223456"}', '{}'), _keep_number('person', :'E2', 'bank', null, '{"routing":"990000013","account":"0777"}', '{"bank_name":"Demo Bank","account_type":"savings"}'),
       _keep_number('person', :'E2', 'facts', null, '{"first":"Eli","last":"Hart","street":"2 Made Up Ln","city":"Demo","state":"TX","zip":"770001234"}', '{}');
update locked_numbers set status = 'Verified', effective = '2026-01-01' where kind <> 'facts';
insert into pay_runs (id, pay_group, pay_date, status, released_at) values ('PR-T1', 'MON', '2026-10-30', 'Released', now()), ('PR-T2', 'MON', '2026-11-30', 'Released', now()), ('PR-T3', 'MON', '2026-12-31', 'Approved', null);
insert into paychecks (id, run, person, gross, net, number, pay_date) values ('PC-T1', 'PR-T1', :'E1', 5000, 3500.25, 1, '2026-10-30'), ('PC-T2', 'PR-T1', :'E2', 2000, 1500.10, 2, '2026-10-30'), ('PC-T3', 'PR-T1', :'E3', 1000, 900, 3, '2026-10-30'), ('PC-T4', 'PR-T2', :'E1', 5000, 3500.25, 4, '2026-11-30');
select t_ok((select array_agg(method order by id) from paychecks where run = 'PR-T1') = '{direct_deposit,direct_deposit,check}', 'Pay goes by deposit once an account is verified, and by check until then');
insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
  select r, p::uuid, k, c, a, i::jsonb, 'test' from (values
    ('PR-T1', :'E1', 'earning', 'REG', 5000, '{}'), ('PR-T1', :'E1', 'tax', 'TRS', 412.50, '{"wage":5000}'), ('PR-T1', :'E1', 'tax', 'FIT', 400, '{}'), ('PR-T1', :'E1', 'tax', 'MED', 72.50, '{"wage":5000,"medicare_rate":0.0145}'), ('PR-T1', :'E1', 'employer', 'MED_ER', 72.50, '{}'), ('PR-T1', :'E1', 'deduction', 'TSA', 100, '{}'), ('PR-T1', :'E1', 'employer', 'HEALTH_ER', 300, '{}'),
    ('PR-T2', :'E1', 'earning', 'REG', 5000, '{}'), ('PR-T2', :'E1', 'tax', 'TRS', 412.50, '{"wage":5000}'), ('PR-T2', :'E1', 'tax', 'FIT', 400, '{}'), ('PR-T2', :'E1', 'tax', 'MED', 72.50, '{"wage":5000}'), ('PR-T2', :'E1', 'employer', 'MED_ER', 72.50, '{}'), ('PR-T2', :'E1', 'deduction', 'TSA', 100, '{}'), ('PR-T2', :'E1', 'employer', 'HEALTH_ER', 300, '{}'),
    ('PR-T1', :'E2', 'earning', 'REG', 2000, '{}'), ('PR-T1', :'E2', 'tax', 'FIT', 100, '{}'), ('PR-T1', :'E2', 'tax', 'SS', 124, '{"ss_wage":2000,"ss_rate":0.062}'), ('PR-T1', :'E2', 'employer', 'SS_ER', 124, '{}'), ('PR-T1', :'E2', 'tax', 'MED', 29, '{"wage":2000}'), ('PR-T1', :'E2', 'employer', 'MED_ER', 29, '{}'),
    ('PR-T1', :'E3', 'earning', 'REG', 1000, '{}'), ('PR-T1', :'E3', 'tax', 'FIT', 85.50, '{}'), ('PR-T1', :'E3', 'tax', 'MED', 14.50, '{"wage":1000}'), ('PR-T1', :'E3', 'employer', 'MED_ER', 14.50, '{}')) v(r, p, k, c, a, i);

set role authenticated;
select pg_temp.me(:'PAM');
select t_ok(pg_temp.why(make_bank_file('PR-T1')) like 'The district''s own details%', 'It asks for the district''s own details first');
select t_ok(not t_allowed(save_district_filing('{"legal_name":"x"}')), 'A payroll manager can''t set them');
select pg_temp.me(:'CFO');
\set D '{"legal_name":"Demo Independent School District","ein":"00-7654321","street":"100 Practice Way","city":"Demo","state":"tx","zip":"77000","contact_name":"Pam Lee","contact_phone":"555-010-0100","contact_email":"pam@demo.example","ssa_user_id":"DEMO1234","bank_name":"Practice Bank","bank_routing":"990000013","trs_number":"9999"'
select t_ok(pg_temp.why(save_district_filing((:'D' || ',"bank_routing":"111000025"}')::jsonb)) like '%made-up numbers only%', 'The chief can''t enter a real bank in a practice district');
select t_ok(t_allowed(save_district_filing((:'D' || '}')::jsonb)), 'The chief sets them');

-- ===== direct deposit =====
select pg_temp.me(:'PAT');
select t_ok(not t_allowed(make_bank_file('PR-T1')), 'A specialist can''t make a bank file');
select pg_temp.me(:'PAM', false);
select t_ok(pg_temp.why(make_bank_file('PR-T1')) like 'Enter a code%', 'It takes a fresh code');
select pg_temp.me(:'PAM');
select t_ok(pg_temp.why(make_bank_file('PR-T3')) like 'Only a released%', 'and a released run');
select make_bank_file('PR-T1') as f \gset
select :'f'::jsonb ->> 'text' as t \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 2 and (:'f'::jsonb ->> 'total')::numeric = 5000.35 and :'f'::jsonb -> 'left_out' = '[]', 'Two deposits; the person paid by check is not in it');
select t_ok((select bool_and(length(l) = 94) and count(*) % 10 = 0 from regexp_split_to_table(rtrim(:'t', chr(13) || chr(10)), '\r\n') l), 'Every record is 94 characters, in blocks of ten');
select t_ok(pg_temp.line(:'t', 1) ~ ('^101 9900000131007654321' || to_char(now() at time zone 'America/Chicago', 'YYMMDD') || '\d{4}A094101PRACTICE BANK          DEMO INDEPENDENT SCHOOL        $'), 'The file header names the bank and the district');
select t_ok(pg_temp.line(:'t', 2) = '5220DEMO INDEPENDENT' || repeat(' ', 20) || '1007654321PPDPAYROLL   261030261030   1990000010000001', 'The batch header: deposits only, dated the pay date');
select t_ok(pg_temp.line(:'t', 3) = '6329900000130777             0000150010E-2            ELI HART                0990000010000001', 'Eli''s goes to savings');
select t_ok(pg_temp.line(:'t', 4) = '6229900000265550001234       0000350025E-1            EVA NUNEZ-SALAS         0990000010000002', 'Eva''s to checking, with her name spelled for the bank');
select t_ok(pg_temp.line(:'t', 5) = '82200000020198000003' || repeat('0', 12) || '000000500035' || '1007654321' || repeat(' ', 25) || '990000010000001', 'The batch total and the bank''s check sum');
select t_ok(pg_temp.line(:'t', 6) = '9000001000001000000020198000003' || repeat('0', 12) || '000000500035' || repeat(' ', 39) and pg_temp.line(:'t', 7) = repeat('9', 94), 'The file total, then filler');
reset role;
select t_ok((select count(*) = 1 and max(total) = 5000.35 and max(sha256) = encode(sha256(convert_to(:'t', 'UTF8')), 'hex') from number_files where source = 'PR-T1'), 'The log keeps its totals and fingerprint');
select t_ok(not exists (select 1 from number_files f where f::text ~ '5550001234') and not exists (select 1 from audit_log where detail ~ '5550001234|666123456'), 'and never the numbers in it');
set role authenticated;
select t_ok((make_bank_file('PR-T1') ->> 'again')::boolean and pg_temp.why(make_bank_file('PR-T1')) like 'Pam Lee made this file%', 'A second copy is stopped, because it could pay everyone twice');
select t_ok(t_allowed(make_bank_file('PR-T1', 'The bank lost the first one.')), 'and made with a reason');
select make_bank_file('test') as f \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 2 and pg_temp.line(:'f'::jsonb ->> 'text', 3) like '6339900000130777             0000000000%', 'New accounts can be tested first with a zero-dollar entry');
select t_ok(pg_temp.why(make_bank_file('test')) like 'Every account%', 'once each');
reset role;
update locked_numbers set status = 'Erased', cipher = null where person = :'E2' and kind = 'bank';
set role authenticated;
select make_bank_file('PR-T1', 'Checking what is left out') as f \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 1 and :'f'::jsonb #>> '{left_out,0,name}' = 'Eli Hart' and (:'f'::jsonb #>> '{left_out,0,amount}')::numeric = 1500.10, 'Anyone the file can''t pay is named, with the amount');

-- ===== W-2 =====
select t_ok(t_allowed(set_deduction_w2('TSA', 'E')) and t_allowed(set_deduction_w2('HEALTH_ER', 'DD')) and not t_allowed(set_deduction_w2('TSA', 'Q')), 'Payroll says which W-2 box a deduction goes in');
select make_w2_file(2026) as f \gset
select :'f'::jsonb ->> 'text' as t \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 2 and :'f'::jsonb #>> '{left_out,0,name}' = 'Ed Cole' and :'f'::jsonb #>> '{left_out,0,why}' like 'No verified Social Security%', 'Two W-2s; the one it can''t make is named, with why');
select t_ok((select bool_and(length(l) = 512) from regexp_split_to_table(rtrim(:'t', chr(13) || chr(10)), '\r\n') l) and (select string_agg(left(l, 2), ' ') from regexp_split_to_table(rtrim(:'t', chr(13) || chr(10)), '\r\n') l) = 'RA RE RW RT RE RW RT RF', 'Every record is 512 characters, and people in Social Security are filed apart from those in Medicare only');
select t_ok(substr(pg_temp.line(:'t', 1), 3, 17) = '007654321DEMO1234' and substr(pg_temp.line(:'t', 1), 38, 32) = 'DEMO INDEPENDENT SCHOOL DISTRICT' and substr(pg_temp.line(:'t', 1), 217, 4) = 'DEMO' and substr(pg_temp.line(:'t', 1), 396, 7) = 'PAM LEE'
        and substr(pg_temp.line(:'t', 1), 423, 10) = '5550100100' and substr(pg_temp.line(:'t', 1), 446, 16) = 'pam@demo.example' and substr(pg_temp.line(:'t', 1), 500, 1) = 'L', 'RA: who sends it and who to call');
select t_ok(substr(pg_temp.line(:'t', 2), 3, 14) = '2026 007654321' and substr(pg_temp.line(:'t', 2), 174, 1) = 'S' and substr(pg_temp.line(:'t', 2), 219, 3) = 'R 0' and substr(pg_temp.line(:'t', 5), 219, 1) = 'Q' and substr(pg_temp.line(:'t', 2), 222, 7) = 'PAM LEE' and substr(pg_temp.line(:'t', 2), 279, 16) = 'pam@demo.example', 'RE: a local government, and which kind of pay');
select pg_temp.line(:'t', 6) as w \gset
select t_ok(substr(:'w', 3, 9) = '666123456' and substr(:'w', 12, 3) = 'EVA' and substr(:'w', 27, 1) = 'Q' and substr(:'w', 42, 11) = 'NUNEZ-SALAS' and substr(:'w', 88, 12) = '1 MADE UP LN' and substr(:'w', 110, 4) = 'DEMO' and substr(:'w', 132, 7) = 'TX77000', 'RW: whose it is');
select t_ok(substr(:'w', 188, 66) = '00000897500' || '00000080000' || repeat('0', 22) || '00001000000' || '00000014500', 'RW: pay less TRS and the annuity in box 1, tax in box 2, all of it in box 5');
select t_ok(substr(:'w', 298, 11) = '00000020000' and substr(:'w', 463, 11) = '00000060000' and substr(:'w', 486, 1) = '0' and substr(:'w', 488, 2) = '10' and substr(:'w', 397, 11) = repeat(' ', 11), 'RW: the annuity in box 12 E, health cost in DD, and the retirement plan box ticked');
select pg_temp.line(:'t', 7) as r \gset
select t_ok(left(:'r', 24) = 'RT0000001' || '000000000897500' and substr(:'r', 160, 15) = '000000000020000' and substr(:'r', 295, 15) = '000000000060000' and substr(pg_temp.line(:'t', 8), 8, 9) = '000000002', 'RT and RF: the totals and the count');
select t_ok(:'f'::jsonb ->> 'note' like '%AccuWage%' and t_allowed(w2_check(2026)), 'It says to test it, and the check figures are still there');

-- a year the old system started
reset role;
insert into payroll_ytd_opening (employee_id, tax_year, code, amount) values ('E-2', 2026, 'FIT', 500);
set role authenticated;
select t_ok(make_w2_file(2026, 'again') -> 'left_out' @> '[{"name":"Eli Hart"}]', 'Someone whose earlier pay came over without its taxable wages is left out, not filed short');
reset role;
insert into payroll_ytd_opening (employee_id, tax_year, code, amount) values ('E-2', 2026, 'FIT_WAGES', 9000), ('E-2', 2026, 'MED_WAGES', 9500), ('E-2', 2026, 'MED', 137.75), ('E-2', 2026, 'SS_WAGES', 9500), ('E-2', 2026, 'SS', 589);
set role authenticated;
select pg_temp.line(make_w2_file(2026, 'again') ->> 'text', 3) as w \gset
select t_ok(substr(:'w', 188, 22) = '00001100000' || '00000060000', 'With them, both parts of the year are on one W-2');

-- ===== 941 =====
select form_941(2026, 4) as q \gset
select t_ok((:'q'::jsonb #>> '{lines,1,3}')::numeric = 11975 and (:'q'::jsonb #>> '{lines,2,3}')::numeric = 985.50 and (:'q'::jsonb #>> '{lines,3,3}')::numeric = 248 and (:'q'::jsonb #>> '{lines,4,3}')::numeric = 377, '941: wages, tax withheld, and both halves of Social Security and Medicare');
select t_ok((:'q'::jsonb #>> '{lines,10,3}')::numeric = 1610.50 and jsonb_array_length(:'q'::jsonb -> 'days') = 2 and (:'q'::jsonb ->> 'waiting')::int = 1, 'The total is what was withheld and owed, by pay day, and a run not released yet is pointed out');

-- ===== vendors =====
select pg_temp.me(:'RAY');
select t_ok(t_allowed(save_number_for('vendor', 'V-COASTAL', 'bank', '{"bank_name":"Gulf Demo Bank","account_type":"checking","routing":"990000026","account":"12345678901"}')) and t_allowed(save_number_for('vendor', 'V-COASTAL', 'tax', '{"number":"00-1234567","type":"ein","classification":"Partnership"}'))
        and t_allowed(save_number_for('vendor', 'V-COASTAL', 'facts', '{"business":"Coastal Supply, LLC","street":"9 Pier St.","city":"Demo","state":"TX","zip":"77001"}')), 'A vendor''s bank, EIN and address');
select pg_temp.me(:'TESS');
select t_ok(t_allowed(verify_number_for('vendor', 'V-COASTAL', 'bank', null, 'Called Sue at 555-010-0100, on file.')) and t_allowed(verify_number_for('vendor', 'V-COASTAL', 'tax', '{"number":"001234567"}')), 'are verified by a second person');
reset role;
update vendor_profiles set payment_method = 'ach' where vendor = t_rec('vendor', 'V-COASTAL');
update records set data = jsonb_set(data, '{fasrg,object}', '"6219"') where kind = 'account_code' and key = 'LEGAL';
insert into payment_runs (id, run_date, status, total, released_at) values ('RUN-T1', '2026-11-05', 'Released', 3050, now());
insert into invoices (id, vendor, invoice_no, invoice_date, amount, status, account, run) values ('AP-T1', t_rec('vendor', 'V-COASTAL'), 'C-1', '2026-11-01', 2500, 'Paid', t_rec('account_code', 'LEGAL'), 'RUN-T1'), ('AP-T2', t_rec('vendor', 'V-COASTAL'), 'C-2', '2026-11-01', 50, 'Paid', t_rec('account_code', 'SUP'), 'RUN-T1'), ('AP-T3', t_rec('vendor', 'V-LONESTAR'), 'L-1', '2026-11-01', 500, 'Paid', t_rec('account_code', 'LEGAL'), 'RUN-T1');
insert into payments (id, invoice, run, vendor, method, amount, number, paid_on, paid_with) values ('PMT-T1', 'AP-T1', 'RUN-T1', t_rec('vendor', 'V-COASTAL'), 'ach', 2500, 901, '2026-11-05', null), ('PMT-T2', 'AP-T2', 'RUN-T1', t_rec('vendor', 'V-COASTAL'), 'ach', 50, 901, '2026-11-05', 'PMT-T1'), ('PMT-T3', 'AP-T3', 'RUN-T1', t_rec('vendor', 'V-LONESTAR'), 'ach', 500, 902, '2026-11-05', null);
set role authenticated;
select pg_temp.me(:'TESS');
select make_bank_file('RUN-T1') as f \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 1 and (:'f'::jsonb ->> 'total')::numeric = 2550 and :'f'::jsonb #>> '{left_out,0,amount}' = '500.00', 'One payment for two bills; the vendor with no full account is named');
select t_ok(substr(pg_temp.line(:'f'::jsonb ->> 'text', 2), 51, 13) = 'CCDPAYMENT   ' and pg_temp.line(:'f'::jsonb ->> 'text', 3) like '62299000002612345678901      0000255000PMT-T1%1990000010000001' and pg_temp.line(:'f'::jsonb ->> 'text', 4) like '705NTE*ZZZ*INVOICES C-1, C-2\\%00010000001', 'A business payment, with the invoice numbers for the vendor');
select t_ok(length(pg_temp.line(:'f'::jsonb ->> 'text', 4)) = 94, 'The line of invoice numbers is 94 characters too');

select vendor_tax_forms(2026) as v \gset
select t_ok((:'v'::jsonb ->> 'limit')::numeric = 2000 and :'v'::jsonb ->> 'source' like 'IRS Instructions%', 'The 1099 amount for 2026 is the IRS''s, with its source');
select t_ok(:'v'::jsonb -> 'rows' @> '[{"vendor_key":"V-COASTAL","nec":2500,"state":"Ready"}]', 'Services count; the supplies on the same check do not');
select make_1099_file(2026, 'NEC') as f \gset
select t_ok(pg_temp.line(:'f'::jsonb ->> 'text', 2) = '1099-NEC,2026,EIN,00-7654321,B,Demo Independent School District,,,,,,US,100 Practice Way,,Demo,TX,77000,D,5550100100,EIN,00-1234567,B,Coastal Supply  LLC,,,,,,US,9 Pier St,,Demo,TX,77001,,V-COASTAL,N,2500.00,N,,0.00', 'The 1099 row has the payer, the vendor and the amount');
select t_ok(array_length(string_to_array(pg_temp.line(:'f'::jsonb ->> 'text', 1), ','), 1) = array_length(string_to_array(pg_temp.line(:'f'::jsonb ->> 'text', 2), ','), 1), 'with a heading for every column');
select t_ok(not t_allowed(choose_vendor_tax_form('V-COASTAL', 2026, 'Leave out', '')) and t_allowed(choose_vendor_tax_form('V-COASTAL', 2026, 'Leave out', 'Paid through its parent company.')), 'Leaving a vendor out needs a reason');
select t_ok(vendor_tax_forms(2026) -> 'rows' @> '[{"vendor_key":"V-COASTAL","state":"Left out"}]', 'and shows on the list');
do $$ declare v text; begin   -- a vendor paid only for goods, reported on purpose
  select r ->> 'vendor_key' into v from jsonb_array_elements(vendor_tax_forms(2026) -> 'rows') r where (r ->> 'nec')::numeric + (r ->> 'rent')::numeric + (r ->> 'medical')::numeric = 0 and r ->> 'choice' is null and (r ->> 'paid')::numeric > 0 limit 1;
  if v is null then raise notice 'no such vendor here'; return; end if;
  perform choose_vendor_tax_form(v, 2026, 'Report', 'The invoices were for services.');
  perform t_ok((select (r ->> 'nec')::numeric = (r ->> 'paid')::numeric from jsonb_array_elements(vendor_tax_forms(2026) -> 'rows') r where r ->> 'vendor_key' = v), 'Report on a vendor with nothing on the list reports all of it');
end $$;
select t_ok(vendor_tax_forms(2027) ->> 'limit' is null and pg_temp.why(make_1099_file(2027, 'NEC')) like '%not loaded yet%', 'A year whose amount has not been read makes no file');
select t_ok((number_files_home('finance') -> 'files')::text !~ '00-?1234567|12345678901' and jsonb_array_length(number_files_home('finance') -> 'files') = 2 and not t_allowed(number_files_home('payroll')), 'Finance sees its own files, not Payroll''s');
-- ===== a real district =====
reset role;
update organizations set kind = 'district' where id = current_org();
set role authenticated;
select pg_temp.me(:'PAM');
select t_ok(pg_temp.why(make_bank_file('PR-T1', 'x')) like 'Full numbers are off%' and pg_temp.why(make_w2_file(2026, 'x')) like 'Full numbers are off%', 'A real district makes no file');
select t_ok(t_allowed(form_941(2026, 4)), 'The 941 figures have no one''s number in them, so they are there for everyone');
