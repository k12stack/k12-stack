-- What a second reader found in vendor payments, full numbers and the files made from them (0613).
-- Run: core/tests/run.sh stacks/finance/tests/second_read.test.sql
-- Every number here is made up (see stacks/payroll/tests/full_numbers.test.sql).
\set CFO  '00000000-0000-0000-0000-000000000003'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARA '00000000-0000-0000-0000-000000000018'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set TESS '00000000-0000-0000-0000-000000000013'
\set ANA  '00000000-0000-0000-0000-000000000012'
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
  (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2'), (:'E3', :'E3', 'Ed Cole', 'Driver', 1, 'E-3');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'RAY', 'purchasing', 'Specialist'), (:'TESS', 'purchasing', 'Manager');
update authority_rules set department = 'payroll' where action like 'payroll.%';
insert into payroll_people (person, employee_id, status) values (:'E1', 'E-1', 'Active'), (:'E2', 'E-2', 'Active'), (:'E3', 'E-3', 'Active');
insert into pay_groups (id, name, frequency) values ('MON', 'Monthly', 'monthly') on conflict do nothing;
insert into district_filing (legal_name, ein, street, city, state, zip, contact_name, contact_phone, contact_email, ssa_user_id, bank_name, bank_routing)
  values ('Demo Independent School District', '007654321', '100 Practice Way', 'Demo', 'TX', '77000', 'Pam Lee', '5550100100', 'pam@demo.example', 'DEMO1234', 'Practice Bank', '990000013');
create function pg_temp.me(p text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p, false), set_config('request.jwt.claims', jsonb_build_object('sub', p, 'aal', 'aal2', 'amr', jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;
create function pg_temp.line(p text, n int) returns text language sql as $$ select (string_to_array(p, chr(13) || chr(10)))[n] $$;
create temp sequence pay_no start 5000;
-- a bill already paid by ACH in a released run
create function pg_temp.paid(p_run text, p_vendor text, p_no text, p_amount numeric, p_with text default null, p_account text default 'SUP') returns text language plpgsql as $$
declare i text; p text;
begin
  insert into payment_runs (id, run_date, status, total, released_at) values (p_run, current_date, 'Released', p_amount, now()) on conflict do nothing;
  insert into invoices (vendor, invoice_no, invoice_date, amount, status, account, run) values (t_rec('vendor', p_vendor), p_no, current_date, p_amount, 'Paid', t_rec('account_code', p_account), p_run) returning id into i;
  insert into payments (invoice, run, vendor, method, amount, number, paid_on, paid_with) values (i, p_run, t_rec('vendor', p_vendor), 'ach', p_amount, coalesce((select number from payments where id = p_with), nextval('pg_temp.pay_no')), current_date, p_with) returning id into p;
  return p;
end $$;
create function pg_temp.bank(p_vendor text, p_account text) returns jsonb language sql as $$
  select save_number_for('vendor', p_vendor, 'bank', jsonb_build_object('bank_name', 'Gulf Demo Bank', 'account_type', 'checking', 'routing', '990000026', 'account', p_account)) $$;
create function pg_temp.accounts(p jsonb) returns text language sql as $$   -- the accounts a bank file pays, by their last four
  select string_agg(right(trim(substr(l, 13, 17)), 4), ',' order by l) from regexp_split_to_table(p ->> 'text', '\r\n') l where l like '6%' $$;
update vendor_profiles set payment_method = 'ach' where vendor in (t_rec('vendor', 'V-COASTAL'), t_rec('vendor', 'V-LONESTAR'));
insert into vendor_profiles (vendor, payment_method) select t_rec('vendor', v), 'ach' from unnest(array['V-COASTAL', 'V-LONESTAR', 'V-GCPAPER']) v on conflict (vendor) do update set payment_method = 'ach';

set role authenticated;
select pg_temp.me(:'RAY');
select t_ok(t_allowed(pg_temp.bank('V-COASTAL', '12345677731')), 'Ray enters a vendor''s account');
select pg_temp.me(:'TESS');
select t_ok(t_allowed(verify_number_for('vendor', 'V-COASTAL', 'bank', null, 'Called Sue at 555-010-0100, on file.')), 'and Tess verifies it');
reset role;
select pg_temp.paid('RUN-A', 'V-COASTAL', 'C-1', 100) as pa \gset

-- ===== who can make a file that holds whole numbers, or change what is in it =====
set role authenticated;
select t_ok(not exists (select 1 from (values (:'MIKE'), (:'CARA'), (:'TOM'), (:'E1'), (:'ANA'), (:'PAM')) w(who) cross join lateral pg_temp.me(w.who)
   cross join lateral (values (make_bank_file('RUN-A')), (make_1099_file(2026, 'NEC')), (set_tax_form_object('6219', 'RENT')), (choose_vendor_tax_form('V-COASTAL', 2026, 'Leave out', 'Because.'))) f(r) where t_allowed(f.r)),
  'Managers of Maintenance, Construction and Payroll, a clerk and a teacher can''t make a vendor file or change a 1099');
select t_ok(not exists (select 1 from (values (:'MIKE'), (:'CARA'), (:'TOM'), (:'E1'), (:'TESS')) w(who) cross join lateral pg_temp.me(w.who)
   cross join lateral (values (make_bank_file('PR-A')), (make_bank_file('test')), (make_w2_file(2026)), (make_trs_file('RP', '2026-11-01')), (numbers_for('person', :'E1')), (check_number('person', :'E1', 'tax', '{"number":"666123456"}')),
     (save_number_for('person', :'E2', 'tax', '{"number":"666123456"}')), (verify_number_for('person', :'E1', 'tax', '{"number":"666123456"}')), (erase_number('person', :'E1', 'tax', 'No reason')), (numbers_missing('person', 'tax'))) f(r) where t_allowed(f.r)),
  'and none of them, nor Accounts Payable, reaches a staff member''s numbers or files');
select t_ok(not exists (select 1 from (values (:'MIKE'), (:'CARA'), (:'TOM'), (:'E1'), (:'PAM')) w(who) cross join lateral pg_temp.me(w.who)
   cross join lateral (values (numbers_for('vendor', 'V-COASTAL')), (check_number('vendor', 'V-COASTAL', 'bank', '{"routing":"990000026","account":"12345677731"}')), (pg_temp.bank('V-COASTAL', '1')), (verify_number_for('vendor', 'V-COASTAL', 'bank', null, 'I called them myself.')),
     (erase_number('vendor', 'V-COASTAL', 'bank', 'No reason')), (numbers_missing('vendor', 'bank'))) f(r) where t_allowed(f.r)), 'nor a vendor''s');
select pg_temp.me(:'TESS');
select make_bank_file('RUN-A') as f \gset
select t_ok(t_allowed(:'f') and pg_temp.accounts(:'f') = '7731', 'Accounts Payable''s own manager makes the vendor file');

-- ===== an account changed on the older form =====
select pg_temp.me(:'RAY');
select t_ok(t_allowed(enter_vendor_bank_details('V-COASTAL', 'New Demo Bank', 'checking', '4242', 'Letter from the vendor')), 'Ray types only the last four of a new account');
reset role; select pg_temp.paid('RUN-B', 'V-COASTAL', 'C-2', 1234.56) \g /dev/null
set role authenticated;
select pg_temp.me(:'TESS');
select make_bank_file('RUN-B') as f \gset
select t_ok(not t_allowed(:'f') and :'f'::jsonb #>> '{left_out,0,why}' like 'Payments to them are on hold%', 'While it waits, payments are held and no file pays the old account');
select t_ok(t_allowed(verify_vendor_bank_details('V-COASTAL', 'Called Sue at 555-010-0100, on file.')), 'Tess verifies the four digits');
select make_bank_file('RUN-B') as f \gset
select t_ok(not t_allowed(:'f') and jsonb_array_length(:'f'::jsonb -> 'left_out') = 1, 'The file does not pay the account they had before');
select t_ok(numbers_missing('vendor', 'bank') -> 'rows' @> '[{"key":"V-COASTAL"}]', 'and the vendor is on the list of full numbers to enter');
select pg_temp.me(:'RAY'); select pg_temp.bank('V-COASTAL', '99887764242') \g /dev/null
select pg_temp.me(:'TESS');
select t_ok(pg_temp.why(verify_vendor_bank_details('V-COASTAL', 'Called Sue at 555-010-0100, on file.')) like 'The full account was entered too%', 'With the full number waiting, the older Verify sends her to the one place that verifies both');
select t_ok((select payment_hold is not null from vendor_profiles where vendor = t_rec('vendor', 'V-COASTAL')), 'and the hold stays');
select t_ok(t_allowed(verify_number_for('vendor', 'V-COASTAL', 'bank', '{"routing":"990000026","account":"99887764242"}')), 'She verifies it there');
select make_bank_file('RUN-B') as f \gset
select t_ok(pg_temp.accounts(:'f') = '4242', 'and the file pays the new account');
reset role; select pg_temp.paid('RUN-C', 'V-COASTAL', 'C-3', 20) \g /dev/null
update vendor_profiles set payment_hold = 'The vendor says its account was hacked.' where vendor = t_rec('vendor', 'V-COASTAL');
set role authenticated;
select t_ok(not t_allowed(make_bank_file('RUN-C')), 'A hold put on after the run was released keeps the vendor out of the file');
reset role; update vendor_profiles set payment_hold = null where vendor = t_rec('vendor', 'V-COASTAL'); set role authenticated;
select pg_temp.me(:'RAY');
select t_ok(pg_temp.why(save_number_for('vendor', 'V-COASTAL', 'bank', jsonb_build_object('bank_name', 'B', 'account_type', 'checking', 'routing', '990000026', 'account', '5556667778', 'effective', current_date + 30))) like '%Enter it on the day it starts%', 'A vendor''s account can''t be dated ahead, because the old one stops the moment it is entered');

-- ===== a tax number changed on the older W-9 form =====
select t_ok(t_allowed(save_number_for('vendor', 'V-COASTAL', 'tax', '{"number":"00-1237751","type":"ein","classification":"Partnership"}')) and t_allowed(save_number_for('vendor', 'V-COASTAL', 'facts', '{"business":"Coastal Supply","street":"9 Pier St.","city":"Demo, North","state":"TX","zip":"77001"}')), 'Ray enters the EIN and address');
select pg_temp.me(:'TESS');
select t_ok(pg_temp.why(verify_vendor_compliance('V-COASTAL', 'w9')) like 'The full tax ID was entered too%', 'The older Verify sends her to the full number here too');
select t_ok(t_allowed(verify_number_for('vendor', 'V-COASTAL', 'tax', '{"number":"001237751"}')), 'Tess verifies it');
reset role;
update records set data = jsonb_set(data, '{fasrg,object}', '"6219"') where kind = 'account_code' and key = 'LEGAL';
select pg_temp.paid('RUN-D', 'V-COASTAL', 'C-4', 5000, null, 'LEGAL') \g /dev/null
set role authenticated;
select t_ok(vendor_tax_forms(extract(year from current_date)::int, 'Ready') -> 'rows' @> '[{"vendor_key":"V-COASTAL"}]', 'The vendor is ready for a 1099');
select pg_temp.me(:'RAY');
select t_ok(t_allowed(save_vendor_compliance('V-COASTAL', 'w9', 'On file', null, '9876', null, 'New W-9')), 'A new W-9 comes with another tax ID, four digits on the older form');
select t_ok(vendor_tax_forms(extract(year from current_date)::int, 'Needs a tax number') -> 'rows' @> '[{"vendor_key":"V-COASTAL"}]', 'The old number is not used for the 1099');
select pg_temp.me(:'TESS');
select t_ok(make_1099_file(extract(year from current_date)::int, 'NEC') #>> '{left_out,0,why}' = 'No verified tax number.', 'nor put in the file');
reset role;
select t_ok(t_allowed(r), 'It is verified by four digits') from (select set_config('request.jwt.claim.sub', :'TESS', false), verify_vendor_compliance('V-COASTAL', 'w9') as r) x;
select t_ok(not exists (select 1 from locked_numbers where vendor = t_rec('vendor', 'V-COASTAL') and kind = 'tax' and cipher is not null), 'and the old number is wiped then');

-- ===== a second file, for whoever was left out of the first =====
select _keep_number('person', p, 'bank', null, jsonb_build_object('routing', '990000013', 'account', a), '{"bank_name":"Demo Bank","account_type":"checking"}') from (values (:'E1'::uuid, '5550001111'), (:'E2', '5550002222')) v(p, a);
update locked_numbers set status = 'Verified', effective = '2026-01-01' where person is not null;
insert into pay_runs (id, pay_group, pay_date, status, released_at) values ('PR-A', 'MON', current_date + 5, 'Released', now()), ('PR-B', 'MON', current_date + 5, 'Released', now()), ('PR-C', 'MON', current_date + 90, 'Released', now());
insert into paychecks (id, run, person, gross, net, number, pay_date) values ('PC-1', 'PR-A', :'E1', 5000, 3500, 1, current_date + 5), ('PC-2', 'PR-A', :'E2', 2000, 1500, 2, current_date + 5);
insert into deposit_elections (person, effective, bank_name, last4, entered_by) values (:'E2', current_date, 'Other Demo Bank', '8888', :'PAT');
set role authenticated;
select pg_temp.me(:'PAM');
select make_bank_file('PR-A') as f \gset
select t_ok(pg_temp.accounts(:'f') = '1111' and :'f'::jsonb #>> '{left_out,0,why}' like '%ending 8888%', 'Eli changed his deposit on the older form, so his pay does not go to the account before it');
select t_ok((select (r ->> 'unsent')::int = 1 from jsonb_array_elements(number_files_home('payroll') -> 'runs') r where r ->> 'id' = 'PR-A'), 'The screen says one is in no file');
reset role; delete from deposit_elections where person = :'E2'; set role authenticated;
select make_bank_file('PR-A') as f \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 1 and pg_temp.accounts(:'f') = '2222' and :'f'::jsonb ->> 'name' like '%-2.ach', 'Once his is right, the second file holds only him');
select t_ok((make_bank_file('PR-A') ->> 'again')::boolean, 'With everyone in a file, another asks for a reason');
select make_bank_file('PR-A', 'The bank lost both') as f \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 2 and :'f'::jsonb ->> 'note' like '%paid twice%', 'and the whole one says what happens if both are uploaded');

-- voiding a paycheck that is in a bank file asks where the money is first
begin;
select void_paycheck('PC-1', 'Wrong amount') as v \gset
select t_ok(not t_allowed(:'v') and :'v'::jsonb ->> 'ask' = 'returned' and :'v'::jsonb ->> 'reason' like '%may already have the money%', 'A paycheck in a bank file is not voided until someone says where the money is');
select t_ok(not t_allowed(void_paycheck('PC-1', 'Wrong amount', 'Not sure')), 'and "not sure" is no answer');
select t_ok(t_allowed(void_paycheck('PC-1', 'Wrong amount', 'Came back')), 'Once the bank sent it back it can be voided');
reset role;
select t_ok((select bool_and(returned = 'Came back') from number_file_items where item = 'PC-1'), 'and the file''s record says the money came back');
rollback;

-- pay that was in a file, voided and drafted again
reset role;
update paychecks set status = 'Voided', reissued_as = 'PR-B' where id = 'PC-1';
insert into paychecks (id, run, person, gross, net, number, pay_date) values ('PC-3', 'PR-B', :'E1', 5000, 3500, 3, current_date + 5);
set role authenticated;
select make_bank_file('PR-B') as f \gset
select t_ok(not t_allowed(:'f') and :'f'::jsonb #>> '{left_out,0,returned}' = 'PC-1', 'Eva''s voided pay may have reached her, so she is not paid again until someone says');
select t_ok(not t_allowed(say_deposit_returned('PC-1', 'Maybe')) and not t_allowed(say_deposit_returned('PC-2', 'Came back')) and t_allowed(say_deposit_returned('PC-1', 'Came back')), 'Payroll says the bank sent it back');
select t_ok(pg_temp.accounts(make_bank_file('PR-B')) = '1111', 'and now it goes');

-- ===== an account that starts later =====
select pg_temp.me(:'E1');
select t_ok(t_allowed(save_my_number('bank', jsonb_build_object('bank_name', 'Later Bank', 'account_type', 'savings', 'routing', '990000026', 'account', '5550003333', 'effective', current_date + 60))), 'Eva gives an account to use in two months');
select pg_temp.me(:'PAT');
select t_ok(t_allowed(verify_number_for('person', :'E1', 'bank', '{"routing":"990000026","account":"5550003333"}')), 'Pat verifies it now');
reset role;
insert into pay_runs (id, pay_group, pay_date, status, released_at) values ('PR-D', 'MON', current_date + 6, 'Released', now());
insert into paychecks (id, run, person, gross, net, number, pay_date) values ('PC-4', 'PR-D', :'E1', 5000, 3500, 4, current_date + 6), ('PC-5', 'PR-C', :'E1', 5000, 3500, 5, current_date + 90);
select t_ok((select bool_and(method = 'direct_deposit') from paychecks where id in ('PC-4', 'PC-5')), 'Her pay stays by deposit in between');
set role authenticated;
select pg_temp.me(:'PAM');
select t_ok(pg_temp.accounts(make_bank_file('PR-D')) = '1111' and pg_temp.accounts(make_bank_file('PR-C')) = '3333', 'Pay before that day goes to the old account and pay after it to the new one');
select t_ok((select count(*) = 2 and bool_and(n ->> 'status' = 'Verified') and count(n ->> 'starts') = 1 from jsonb_array_elements(numbers_for('person', :'E1') -> 'numbers') n where n ->> 'kind' = 'bank'), 'The screen shows both, and when the new one starts');
reset role;
update locked_numbers set effective = current_date where status = 'Scheduled';
select _numbers_started();
select t_ok((select array_agg(last4 || ' ' || status order by id) from locked_numbers where person = :'E1' and kind = 'bank') = '{"1111 Replaced","3333 Verified"}', 'On its day the new one takes over and the old one is wiped');

-- ===== guessing whose number it is =====
set role authenticated;
select pg_temp.me(:'E3');
select save_my_number('bank', '{"bank_name":"B","account_type":"checking","routing":"990000013","account":"5550002222"}') \g /dev/null
select t_ok(my_numbers()::text !~ 'Eli Hart|also on file', 'An employee who types a coworker''s account is not told whose it is');
select count(save_my_number('bank', jsonb_build_object('bank_name', 'B', 'account_type', 'checking', 'routing', '990000013', 'account', (5550009000 + i)::text))) from generate_series(1, 4) i \g /dev/null
select t_ok(pg_temp.why(save_my_number('bank', '{"bank_name":"B","account_type":"checking","routing":"990000013","account":"5550002222"}')) like '%five times in the last day%', 'and can''t keep trying');

-- ===== voiding a payment that is in a bank file =====
select pg_temp.me(:'TESS');
select t_ok(void_payment(:'pa', 'Wrong amount') ->> 'ask' = 'returned' and (select status from payments where id = :'pa') = 'Issued', 'A payment in a bank file is not voided until someone says where the money is');
select void_payment(:'pa', 'Wrong amount', 'Came back') \g /dev/null
select t_ok((select status from payments where id = :'pa') = 'Voided', 'With that said, it is');
reset role;
select pg_temp.paid('RUN-E', 'V-COASTAL', 'C-5', 30) as pe \gset
set role authenticated;
select t_ok(t_allowed(void_payment(:'pe', 'Entered twice')), 'One that was never in a file is voided as before');

-- ===== 1099 files in parts =====
reset role;
create function pg_temp.vendors(p_from int, p_to int, p_status text) returns void language plpgsql as $$
declare i int; v uuid; n bigint;
begin
  for i in p_from .. p_to loop
    insert into records (kind, key, name, data) values ('vendor', 'V-Z' || i, 'Zed ' || lpad(i::text, 3, '0'), '{}') returning id into v;
    n := _keep_number('vendor', v, 'tax', 'ein', jsonb_build_object('number', '00' || lpad((2000000 + i)::text, 7, '0')), '{}'); update locked_numbers set status = p_status where id = n;
    perform _keep_number('vendor', v, 'facts', null, jsonb_build_object('business', 'Zed ' || i, 'street', '1 A St', 'city', 'Demo', 'state', 'TX', 'zip', '77001'), '{}');
    perform pg_temp.paid('RUN-Z', 'V-Z' || i, 'Z-' || i, 3000, null, 'LEGAL');
  end loop;
end $$;
select pg_temp.vendors(1, 1, 'Entered'), pg_temp.vendors(2, 151, 'Verified');
set role authenticated;
select make_1099_file(extract(year from current_date)::int, 'NEC') as p1 \gset
reset role; update locked_numbers n set status = 'Verified' from records r where r.id = n.vendor and r.key = 'V-Z1' and n.kind = 'tax'; set role authenticated;
select make_1099_file(extract(year from current_date)::int, 'NEC', 2) as p2 \gset
select t_ok((:'p1'::jsonb ->> 'lines')::int = 100 and (:'p2'::jsonb ->> 'lines')::int = 51 and (select count(*) = 151 and count(distinct m[1]) = 151 from regexp_matches((:'p1'::jsonb ->> 'text') || (:'p2'::jsonb ->> 'text'), 'V-Z\d+', 'g') m), 'A vendor who became ready between two parts is in one of them, and no one is in both');
select t_ok((make_1099_file(extract(year from current_date)::int, 'NEC', 1) ->> 'again')::boolean, 'A part that was made asks for a reason');
select t_ok((select array_agg(m[1] order by m[1]) from regexp_matches(make_1099_file(extract(year from current_date)::int, 'NEC', 1, 'IRIS turned it back') ->> 'text', 'V-Z\d+', 'g') m) = (select array_agg(m[1] order by m[1]) from regexp_matches(:'p1'::jsonb ->> 'text', 'V-Z\d+', 'g') m), 'and holds the same vendors when it is made again');
select t_ok(pg_temp.why(make_1099_file(extract(year from current_date)::int, 'NEC')) like 'Every vendor who is ready is in one of the 2 parts%', 'With everyone in a part there is no third');

-- a comma in a name or a city
reset role;
select pg_temp.vendors(152, 152, 'Verified');
update locked_numbers set tin_type = 'ssn' where vendor = t_rec('vendor', 'V-Z152') and kind = 'tax';
select _keep_number('vendor', t_rec('vendor', 'V-Z152'), 'facts', null, '{"first":"Ann","last":"Reed, Jr.","street":"1 A St","city":"Demo, North","state":"TX","zip":"77001"}', '{}') \g /dev/null
set role authenticated;
select pg_temp.line(make_1099_file(extract(year from current_date)::int, 'NEC') ->> 'text', 2) as l \gset
select t_ok((select count(*) from regexp_matches(:'l', '("[^"]*"|[^,"]*)(,|$)', 'g')) - 1 = 41 and :'l' like '%,3000.00,N,,0.00', 'A comma in a name does not move the amount to another column');

-- ===== a repeating bill =====
select pg_temp.me(:'ANA');
select save_repeating_bill('Copier lease', 'V-GCPAPER', 'Utilities', '[{"account":"SUP","amount":500}]', 5) ->> 'id' as rb \gset
select enter_repeating_bills((date_trunc('month', current_date) - interval '1 month')::date, jsonb_build_array(jsonb_build_object('id', :'rb', 'invoice_no', 'INV-88123'))) \g /dev/null
select enter_repeating_bills(current_date, jsonb_build_array(jsonb_build_object('id', :'rb', 'invoice_no', 'INV-88123'))) #>> '{bills,0,status}' as st \gset
select t_ok(:'st' = 'Possible duplicate', 'The same invoice number a month later is a possible duplicate, whatever entered it');

-- ===== a change of key =====
reset role;
select _numbers_key() as k1 \gset
select set_config('k12.numbers_key', repeat('m', 40), false);
select _numbers_rekey(current_org(), :'k1', _numbers_key()) \g /dev/null
set role authenticated;
select pg_temp.me(:'PAT');
select t_ok((check_number('person', :'E2', 'bank', '{"routing":"990000013","account":"5550002222"}') ->> 'matches')::boolean, 'After a change of key a typed number still matches');

-- ===== whole numbers in notes =====
reset role;
select t_ok((select bool_and(_long_number(x)) from unnest(array['Called 713-555-0100, they read back 550012345678', 'acct 5500 1234 5678', 'They closed 880011447731', 'it is 5500-1234-56']) x)
        and not exists (select 1 from unnest(array['Called Sue at 555-010-0100 on 12/15/2026 at 10:30.', 'Called (713) 555-0100, and 1-713-555-0199.', 'Letter of 2026-12-20, 2 pages', 'Suite 1204, spoke to 3 people', null]) x where _long_number(x)), 'A whole number is seen beside a phone number, and in groups; phone numbers and dates are fine');
set role authenticated;
select pg_temp.me(:'RAY');
select t_ok(not t_allowed(enter_vendor_bank_details('V-LONESTAR', 'Demo Bank', 'checking', '1212', 'Letter says acct 5500 1234 1212')), 'A vendor note can''t hold one');
select pg_temp.bank('V-LONESTAR', '55001212') \g /dev/null
select pg_temp.me(:'TESS');
select t_ok(not t_allowed(verify_number_for('vendor', 'V-LONESTAR', 'bank', null, 'Called 555-010-0100, they read back 55001212')) and t_allowed(verify_number_for('vendor', 'V-LONESTAR', 'bank', null, 'Called 555-010-0100 and spoke to Lou.')), 'nor the note on how it was confirmed');
select t_ok(not t_allowed(make_bank_file('RUN-B', 'Account 55001212 was wrong')), 'nor the reason for another file');
reset role; update people set level = 4 where id = :'CFO'; set role authenticated;
select pg_temp.me(:'CFO');
select t_ok(not t_allowed(erase_number('vendor', 'V-LONESTAR', 'bank', 'They closed 880011447731')), 'nor the reason for erasing one');
select pg_temp.me(:'E2');
select t_ok(save_my_number('bank', '{"bank_name":"B","account_type":"checking","routing":"990000013","account":"8142"}') ->> 'last4' = '0042', 'A four-digit account is not shown whole as its last four');

-- ===== invoice numbers a bank can't read =====
reset role;
select pg_temp.paid('RUN-F', 'V-LONESTAR', E'Nº 77–8\nA*B~C\\ and a long tail that goes on and on past what fits in the record for it', 75) \g /dev/null
set role authenticated;
select pg_temp.me(:'TESS');
select make_bank_file('RUN-F') as f \gset
select t_ok((select bool_and(length(l) = 94 and octet_length(l) = 94) from regexp_split_to_table(rtrim(:'f'::jsonb ->> 'text', chr(13) || chr(10)), '\r\n') l) and pg_temp.line(:'f'::jsonb ->> 'text', 4) ~ '\*\*75\.00\\', 'An odd invoice number leaves every record at 94 characters, with the amount in it');

-- ===== the board report =====
reset role;
update settings set value = '5000' where key = 'board_report_payment_amount';
select pg_temp.paid('RUN-G', 'V-GCPAPER', 'G-1', 3000) as g1 \gset
select pg_temp.paid('RUN-G', 'V-GCPAPER', 'G-2', 3740, :'g1') \g /dev/null
set role authenticated;
select t_ok(board_financial_report(current_date) -> 'payments' @> '[{"payee":"Gulf Coast Paper","amount":6740}]', 'One check for two bills is on the board report at its whole amount');

-- ===== one bad total does not stop everyone's W-2 =====
reset role;
insert into earning_codes (code, name, federal_taxable, trs_creditable) values ('REG', 'Regular pay', true, true) on conflict do nothing;
insert into deduction_codes (code, name, side, reduces_federal, reduces_trs, w2_box) values ('TSA', 'Annuity', 'employee', true, false, 'E') on conflict (org_id, code) do update set w2_box = 'E';
insert into pay_runs (id, pay_group, pay_date, status, released_at) values ('PR-W', 'MON', '2026-11-30', 'Released', now());
insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation) select 'PR-W', p::uuid, k, c, a, i::jsonb, 'test' from (values (:'E1', 'earning', 'REG', 5000, '{}'), (:'E1', 'deduction', 'TSA', -100, '{}'), (:'E2', 'earning', 'REG', 2000, '{}'), (:'E2', 'tax', 'MED', 29, '{"wage":2000}')) v(p, k, c, a, i);
insert into paychecks (id, run, person, gross, net, number, pay_date) values ('PC-W1', 'PR-W', :'E1', 5000, 5100, 11, '2026-11-30'), ('PC-W2', 'PR-W', :'E2', 2000, 1971, 12, '2026-11-30');
select _keep_number('person', p, 'tax', 'ssn', jsonb_build_object('number', n), '{}'), _keep_number('person', p, 'facts', null, '{"first":"A","last":"B","street":"1 A St","city":"Demo","state":"TX","zip":"77000"}', '{}') from (values (:'E1'::uuid, '666123456'), (:'E2', '666223456')) v(p, n) \g /dev/null
update locked_numbers set status = 'Verified' where kind = 'tax' and person is not null;
set role authenticated;
select pg_temp.me(:'PAM');
select make_w2_file(2026) as f \gset
select t_ok((:'f'::jsonb ->> 'lines')::int = 1 and :'f'::jsonb #>> '{left_out,0,name}' = 'Eva Salas', 'Someone whose annuity comes to less than zero is left out and named, and the rest are made');

-- ===== the same bill, brought over and typed in =====
reset role;
set role authenticated;
select pg_temp.me(:'RAY');
select import_open_invoice('V-GCELEC', 'OLD-9001', current_date - 20, 840, 'SUP') ->> 'id' as carried \gset
select pg_temp.me(:'ANA');
select enter_invoice('V-GCELEC', 'OLD 9001', current_date - 20, 900, 0, null, 'Utilities', 'SUP') as typed \gset
select t_ok(:'typed'::jsonb ->> 'status' = 'Possible duplicate', 'A bill typed in while the same one waits from the old system is a possible duplicate');
select pg_temp.me(:'TESS');
select t_ok(pg_temp.why(confirm_carried_invoice(:'carried')) like '%has the same number and vendor%', 'and the one brought over is not confirmed beside it');
select resolve_invoice(:'typed'::jsonb ->> 'id', 'hold', 'Same as the one brought over') \g /dev/null
select t_ok(t_allowed(confirm_carried_invoice(:'carried')), 'With the other on hold, it is');
select t_ok(release_invoice_hold(:'typed'::jsonb ->> 'id') ->> 'status' = 'Possible duplicate', 'Taking that one off hold later says it may be a duplicate');

-- ===== what the check of the fixed version found =====
-- being handed an approval for a while
reset role;
insert into delegations (from_person, to_person, action, starts, ends) values (:'TESS', :'E1', 'finance.file.make', current_date - 1, current_date + 5);
set role authenticated;
select pg_temp.me(:'E1');
select t_ok(pg_temp.why(make_bank_file('RUN-A')) like 'Files that hold full numbers are made in the office%', 'An approval handed to a teacher does not reach a file of whole numbers');

-- a file that was never uploaded
reset role;
select pg_temp.paid('RUN-N', 'V-LONESTAR', 'N-1', 40) as n1, pg_temp.paid('RUN-N', 'V-COASTAL', 'N-2', 60) as n2 \gset
select _in_bank_file(:'n1') is null as fresh \gset
set role authenticated;
select pg_temp.me(:'TESS');
select make_bank_file('RUN-N') as f \gset
reset role;
insert into number_file_items (file, item, amount) select :'f'::jsonb ->> 'id', x, 1 from unnest(array[:'n1', :'n2']) x where t_allowed(:'f') and _in_bank_file(x) is null;
select t_ok(_in_bank_file(:'n1') = _in_bank_file(:'n2'), 'Two payments are in one file');
select _money_returned(:'n1', 'Never uploaded') \g /dev/null
select t_ok(_in_bank_file(:'n1') is null and _in_bank_file(:'n2') is null, 'A file that was never uploaded sent neither of them, so both can go in the next one');

-- a deposit that was to start later, replaced by one that starts now
create function pg_temp.goes(d int) returns text language sql as $$   -- the choice that counts for pay dated in d days
  select e.last4 from deposit_elections e where e.person = '00000000-0000-0000-0000-0000000000e6' and e.effective <= current_date + d and not _election_gone(e.person, e.last4, e.entered_at) order by e.effective desc, e.entered_at desc limit 1 $$;
select _keep_number('person', :'E3', 'bank', null, jsonb_build_object('routing', '990000013', 'account', a), jsonb_build_object('bank_name', 'Demo Bank', 'account_type', 'checking', 'effective', e)) as id from (values ('5550007701', current_date - 30)) v(a, e) \gset e0_
update locked_numbers set effective = current_date - 30 where id = :e0_id; select _number_verified(:e0_id, 'test') \g /dev/null
select _keep_number('person', :'E3', 'bank', null, '{"routing":"990000013","account":"5550003333"}', '{"bank_name":"Later Bank","account_type":"checking"}') as id \gset e1_
update locked_numbers set effective = current_date + 20 where id = :e1_id; select _number_verified(:e1_id, 'test') \g /dev/null
select t_ok((select status from locked_numbers where id = :e1_id) = 'Scheduled', 'An account to start in 20 days waits');
select _keep_number('person', :'E3', 'bank', null, '{"routing":"990000013","account":"5550004444"}', '{"bank_name":"Now Bank","account_type":"checking"}') as id \gset e2_
update locked_numbers set effective = current_date where id = :e2_id; select _number_verified(:e2_id, 'test') \g /dev/null
select t_ok((select array_agg(last4 order by d) from (select d, pg_temp.goes(d) as last4 from unnest(array[5, 25]) d) x) = array['4444', '4444'],
            'Replaced by one that starts today, pay keeps going there after the 20 days too, and never turns into a check');

-- a new tax number ending in the same four digits
select _keep_number('vendor', t_rec('vendor', 'V-LONESTAR'), 'tax', 'ein', '{"number":"123454321"}', '{}') as id \gset t1_
update locked_numbers set status = 'Verified' where id = :t1_id;
select _keep_number('vendor', t_rec('vendor', 'V-LONESTAR'), 'tax', 'ein', '{"number":"987654321"}', '{}') \g /dev/null
select t_ok(not exists (select 1 from _vendor_sealed('tax', array[t_rec('vendor', 'V-LONESTAR')]) where why is null), 'While a new tax number waits, the old one is not filed, though both end in 4321');

-- repeating bills whose numbers differ only by the month's name, and two bills brought over
set role authenticated;
select pg_temp.me(:'ANA');
select save_repeating_bill('Water', 'V-GCPAPER', 'Utilities', '[{"account":"SUP","amount":310}]', 5) ->> 'id' as rw \gset
select enter_repeating_bills((date_trunc('month', current_date) - interval '1 month')::date, jsonb_build_array(jsonb_build_object('id', :'rw', 'invoice_no', 'ACCT 55014 NOV'))) \g /dev/null
select t_ok(enter_repeating_bills(current_date, jsonb_build_array(jsonb_build_object('id', :'rw', 'invoice_no', 'ACCT 55014 DEC'))) #>> '{bills,0,status}' <> 'Possible duplicate', 'The same account number with another month is not a duplicate');
select pg_temp.me(:'RAY');
select import_open_invoice('V-GCELEC', 'STMT 1001-A', current_date - 20, 50, 'SUP') ->> 'id' as sa, import_open_invoice('V-GCELEC', 'STMT 1001-B', current_date - 20, 840, 'SUP') ->> 'id' as sb \gset
select pg_temp.me(:'TESS');
select t_ok(t_allowed(confirm_carried_invoice(:'sa')) and t_allowed(confirm_carried_invoice(:'sb')), 'Two statements that differ by a letter and an amount are two bills');
reset role;
select t_ok(not exists (select 1 from unnest(array['Called (713)555-0100', '713/555-0100', '1(800)555-0100', '555-0100', 'Spoke on 12.20.2026 at 10']) x where _long_number(x)), 'Phone numbers and dates as people write them are not account numbers');

-- the whole file made again: which one was never uploaded
select _in_bank_file(:'n1') is null as clear \gset
insert into number_files (id, kind, source, name, lines, total, sha256) values ('NF-T1', 'Vendor payments', 'RUN-N', 'one', 2, 100, 'x'), ('NF-T2', 'Vendor payments', 'RUN-N', 'two', 2, 100, 'y');
insert into number_file_items (file, item, amount) values ('NF-T1', :'n1', 40), ('NF-T1', :'n2', 60), ('NF-T2', :'n1', 40), ('NF-T2', :'n2', 60);
update people set level = 4 where id = :'CFO';
set role authenticated;
select pg_temp.me(:'CFO');
select void_payment(:'n1', 'The bank lost it', 'Never uploaded') as v \gset
select t_ok(not t_allowed(:'v') and :'v'::jsonb ->> 'reason' like 'Noted.%also in bank file NF-T1%', 'The later file was never uploaded, but an earlier one has it too, so that one is asked about');
reset role;
select t_ok((select count(*) = 2 from number_file_items where file = 'NF-T1' and returned is null) and (select count(*) = 0 from number_file_items where file = 'NF-T2' and returned is null), 'and only the later file is cleared');

-- a full number erased while another waits to start
select _wipe_number(id, 'Erased') from locked_numbers where person = :'E3' and kind = 'bank' and status in ('Verified', 'Scheduled') \g /dev/null
select _keep_number('person', :'E3', 'bank', null, '{"routing":"990000013","account":"5550005555"}', '{"bank_name":"After Bank","account_type":"checking"}') as id \gset e3_
update locked_numbers set effective = current_date where id = :e3_id; select _number_verified(:e3_id, 'test') \g /dev/null
select t_ok((select array_agg(pg_temp.goes(d) order by d) from unnest(array[5, 25]) d) = array['5555', '5555'], 'After an erased account is replaced, pay goes to the new one on both sides of the old start date');
-- a four-digit choice made since stays the one that counts
select _keep_number('person', :'E3', 'bank', null, '{"routing":"990000013","account":"5550006666"}', '{"bank_name":"Later Bank","account_type":"checking"}') as id \gset e4_
update locked_numbers set effective = current_date + 40 where id = :e4_id; select _number_verified(:e4_id, 'test') \g /dev/null
insert into deposit_elections (person, effective, bank_name, last4, entered_by, entered_at) values (:'E3', current_date + 1, 'Other Bank', '8888', :'PAT', clock_timestamp());
select _keep_number('person', :'E3', 'bank', null, '{"routing":"990000013","account":"5550007777"}', '{"bank_name":"Later Still","account_type":"checking"}') as id \gset e5_
update locked_numbers set effective = current_date + 60 where id = :e5_id; select _number_verified(:e5_id, 'test') \g /dev/null
select t_ok((select array_agg(pg_temp.goes(d) order by d) from unnest(array[5, 45, 65]) d) = array['8888', '8888', '7777'], 'A waiting account replaced by a later one gives way to the choice made since, not to an older account');
select t_ok(_long_number('90 - 123-4567') and _long_number('12345, 555-0100'), 'Digits before a phone-shaped number make it a long number again');
