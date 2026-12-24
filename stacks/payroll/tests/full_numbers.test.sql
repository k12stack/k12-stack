-- Full Social Security, tax ID and bank numbers, sealed (0606).
-- Run: core/tests/run.sh stacks/payroll/tests/full_numbers.test.sql
-- Every number here is made up: 666 and 000 are Social Security areas and 00 an EIN prefix that are never given out, and
-- no bank has a routing number that starts with 99.
\set CORA '00000000-0000-0000-0000-000000000003'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set PAD  '00000000-0000-0000-0000-0000000000e3'
\set E1   '00000000-0000-0000-0000-0000000000e4'
\set E2   '00000000-0000-0000-0000-0000000000e5'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'PAD'), (:'E1'), (:'E2');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'),
  (:'PAD', :'PAD', 'Pia Dunn', 'Director of Payroll', 3, 'P-3'), (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1'), (:'E2', :'E2', 'Eli Hart', 'Custodian', 1, 'E-2');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'PAD', 'payroll', 'Director');
update authority_rules set department = 'payroll' where action like 'payroll.%';
insert into role_assignments (person_id, department_id, role) values (:'RAY', 'purchasing', 'Specialist'), (:'TESS', 'purchasing', 'Manager');
insert into payroll_people (person, employee_id, status) values (:'E1', 'E-1', 'Active'), (:'E2', 'E-2', 'Active'), (:'PAM', 'P-1', 'Active'), (:'PAT', 'P-2', 'Active');

create function pg_temp.me(p text, p_code boolean default true) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p, false),
         set_config('request.jwt.claims', jsonb_build_object('sub', p, 'aal', case when p_code then 'aal2' else 'aal1' end,
           'amr', case when p_code then jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)) else '[]'::jsonb end)::text, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;

-- ===== off for a real district =====
update organizations set kind = 'district' where id = current_org();
update settings set value = 'true' where key = 'full_numbers';
select t_ok(not _real_numbers_open(), 'The lock on real numbers is shut, for every district');
set role authenticated;
select pg_temp.me(:'E1');
select t_ok(pg_temp.why(save_my_number('tax', '{"number":"666-12-3456"}')) like 'Full numbers are off%', 'A real district can''t keep a full number, even with its own setting on');
select t_ok(my_numbers() ->> 'mode' = 'off', 'and the screen says so');
reset role;
select t_ok((select count(*) from locked_numbers) = 0, 'Nothing was kept');
update organizations set kind = 'demo' where id = current_org();

-- ===== no key, no numbers =====
select set_config('k12.numbers_key', '', false);
set role authenticated;
select t_ok(pg_temp.why(save_my_number('tax', '{"number":"666-12-3456"}')) like 'The key that seals%', 'Without its key nothing is kept');
reset role;
select set_config('k12.numbers_key', repeat('n', 40), false);
set role authenticated;

-- ===== an employee's own =====
select pg_temp.me(:'E1', false);
select t_ok(pg_temp.why(save_my_number('tax', '{"number":"666-12-3456"}')) like 'Enter a code%', 'It asks for a second sign-in step');
select pg_temp.me(:'E1');
select t_ok(pg_temp.why(save_my_number('tax', '{"number":"412-12-3456"}')) like '%made-up numbers only%', 'A practice district turns away a number that could be someone''s');
select t_ok(pg_temp.why(save_my_number('tax', '{"number":"666-12-345"}')) like '%nine digits%', 'A short number is turned away');
select t_ok(t_allowed(save_my_number('tax', '{"number":"666-12-3456"}')), 'Eva enters her own Social Security number');
select t_ok(pg_temp.why(save_my_number('bank', '{"bank_name":"Demo Bank","account_type":"checking","routing":"990000014","account":"5550001234"}')) like '%does not check out%', 'A mistyped routing number is caught by its check digit');
select t_ok(pg_temp.why(save_my_number('bank', '{"bank_name":"Demo Bank","account_type":"checking","routing":"111000025","account":"5550001234"}')) like '%made-up numbers only%', 'and a real bank''s is turned away');
select t_ok(t_allowed(save_my_number('bank', '{"bank_name":"Demo Bank","account_type":"checking","routing":"990000026","account":"555-000-1234"}')), 'She enters her bank account');
select t_ok(t_allowed(save_my_number('facts', '{"first":"Eva","last":"Salas","street":"1 Made Up Ln","city":"Demo","state":"TX","zip":"77000","born":"1980-02-03","sex":"F"}')), 'and her legal name and address');
select t_ok(pg_temp.why(save_my_number('facts', '{"first":"Eva","last":"Salas","street":"1 Made Up Ln","city":"Demo","state":"Texas","zip":"77000"}')) like 'The address%', 'An address with a gap is turned away');
select my_numbers() -> 'numbers' as mine \gset
select t_ok(jsonb_array_length(:'mine') = 3 and :'mine' !~ '666123456|66612|5550001234|990000026|Made Up', 'She sees that they are there, and the last four, never the number');
reset role;

-- ===== sealed =====
select t_ok((select bool_and(position('666123456'::bytea in cipher) = 0 and position('5550001234'::bytea in cipher) = 0) from locked_numbers), 'What is kept is sealed');
select t_ok((select d ->> 'number' from _open_numbers('tax', 'person', array[:'E1'::uuid])) = '666123456', 'and opens only inside the server');
select t_ok((select count(distinct cipher) from (select _seal(:'E1', '{"number":"1"}') as cipher union all select _seal(:'E1', '{"number":"1"}')) x) = 2, 'The same number seals differently each time');
select t_ok(not exists (select 1 from audit_log where detail ~ '666-?12-?3456|5550001234|990000026|412-?12-?3456') and not exists (select 1 from events where payload::text ~ '666-?12-?3456|5550001234|990000026'), 'No audit line or event has a number in it, not even a refused one');
set role authenticated;
select t_ok((select bool_and(not has_table_privilege('authenticated', x, 'select, insert, update, delete')) from unnest(array['locked_numbers', 'number_checks']) x), 'A signed-in person has no right to the table at all');
select t_ok((select bool_and(not has_function_privilege('authenticated', p.oid, 'execute')) from pg_proc p where p.proname in ('_open_numbers', '_numbers_key', '_seal', '_number_tag', '_number_matches', '_keep_number', '_number_verified', '_wipe_number', '_numbers_rekey')), 'nor to what opens it');

-- ===== a second person =====
select pg_temp.me(:'E2');
select t_ok(not t_allowed(numbers_for('person', :'E1')) and not t_allowed(check_number('person', :'E1', 'tax', '{"number":"666123456"}')), 'Another employee can''t look or check');
select pg_temp.me(:'E1');
select t_ok(not t_allowed(verify_number_for('person', :'E1', 'tax', '{"number":"666123456"}')), 'She can''t verify her own');
select pg_temp.me(:'PAT');
select t_ok(numbers_for('person', :'E1') -> 'numbers' @> '[{"kind":"tax","last4":"3456","status":"Entered"}]' and numbers_for('person', :'E1')::text !~ '666123456', 'Payroll sees what waits');
select t_ok(not t_allowed(save_number_for('person', :'PAT', 'tax', '{"number":"666121111"}')), 'Payroll staff never enter their own this way');
select t_ok(pg_temp.why(verify_number_for('person', :'E1', 'tax')) like 'Type the number again%', 'A Social Security number is verified by typing it from the card');
select t_ok(pg_temp.why(verify_number_for('person', :'E1', 'tax', '{"number":"666123457"}')) like 'What you typed does not match%', 'A wrong one does not pass');
select t_ok(t_allowed(verify_number_for('person', :'E1', 'tax', '{"number":"666-12-3456"}')), 'The right one does');
select t_ok(pg_temp.why(verify_number_for('person', :'E1', 'bank', null, 'ok')) like 'Say how%', 'A bank account needs a word on how it was confirmed');
select t_ok(t_allowed(verify_number_for('person', :'E1', 'bank', null, 'Called Eva on the number in her file.')), 'Pat called her, so it is verified');
reset role;
select t_ok((select last4 from deposit_elections where person = :'E1') = '1234', 'The deposit starts once it is verified, not before');
set role authenticated;

-- ===== a change of bank: the old one stays until the new one is verified =====
select pg_temp.me(:'E1');
select t_ok(t_allowed(save_my_number('bank', '{"bank_name":"Other Demo Bank","account_type":"savings","routing":"990000026","account":"7770009999"}')), 'Eva changes banks');
reset role;
select t_ok((select last4 from _open_numbers('bank', 'person', array[:'E1'::uuid])) = '1234', 'Her pay still goes to the account that was verified');
set role authenticated;
select pg_temp.me(:'PAT');
select t_ok(t_allowed(verify_number_for('person', :'E1', 'bank', '{"routing":"990000026","account":"7770009999"}')), 'Pat types it from the voided check');
reset role;
select t_ok((select last4 from _open_numbers('bank', 'person', array[:'E1'::uuid])) = '9999' and (select cipher is null and tag is null from locked_numbers where person = :'E1' and kind = 'bank' and status = 'Replaced'), 'The new one takes over and the old one is wiped');
set role authenticated;

-- ===== the same number twice =====
select t_ok(t_allowed(save_number_for('person', :'E2', 'tax', '{"number":"666123456"}')), 'Eli''s is typed wrong, as Eva''s');
select t_ok(numbers_for('person', :'E2')::text !~ 'also on file', 'Whoever typed it is not told whose number it is');
select pg_temp.me(:'PAM');
select t_ok(numbers_for('person', :'E2')::text like '%also on file for Eva Salas%', 'One Social Security number on two people is pointed out to the person who verifies it');
select pg_temp.me(:'PAT');

-- ===== guessing =====
select t_ok((check_number('person', :'E1', 'tax', '{"number":"666123456"}') ->> 'matches')::boolean, 'Checking a number answers yes or no');
select check_number('person', :'E1', 'tax', jsonb_build_object('number', 666120000 + i)) from generate_series(1, 4) i;
select t_ok(pg_temp.why(check_number('person', :'E1', 'tax', '{"number":"666123456"}')) like 'Five of the numbers%', 'Five misses in an hour close it');

-- ===== vendors =====
select pg_temp.me(:'RAY');
select t_ok(pg_temp.why(save_number_for('vendor', 'V-COASTAL', 'tax', '{"number":"74-1234567","type":"ein"}')) like '%made-up numbers only%', 'A vendor''s real EIN is turned away in a practice district');
select t_ok(t_allowed(save_number_for('vendor', 'V-COASTAL', 'tax', '{"number":"00-1234567","type":"ein","classification":"Partnership"}')), 'Ray enters a vendor''s EIN from its W-9');
select t_ok(t_allowed(save_number_for('vendor', 'V-COASTAL', 'bank', '{"bank_name":"Gulf Demo Bank","account_type":"checking","routing":"990000026","account":"12345678901"}')), 'and its bank account');
reset role;
select t_ok((select tax_id_last4 from vendor_compliance c join records r on r.id = c.vendor where r.key = 'V-COASTAL' and c.kind = 'w9') = '4567'
  and (select last4 from vendor_bank_details d join records r on r.id = d.vendor where r.key = 'V-COASTAL' and d.status = 'Entered') = '8901'
  and (select payment_hold is not null from vendor_profiles f join records r on r.id = f.vendor where r.key = 'V-COASTAL'), 'The vendor file has the last four and payments are held, as before');
set role authenticated;
select t_ok(not t_allowed(verify_number_for('vendor', 'V-COASTAL', 'bank', null, 'Called the vendor at 555-010-0100.')), 'Ray can''t verify what he entered');
select pg_temp.me(:'TESS');
select t_ok(t_allowed(verify_number_for('vendor', 'V-COASTAL', 'bank', null, 'Called Sue at 555-010-0100, the number on file.')), 'Tess calls and verifies the account');
select t_ok(t_allowed(verify_number_for('vendor', 'V-COASTAL', 'tax', '{"number":"001234567"}')), 'and types the EIN again from the W-9');
reset role;
select t_ok((select payment_hold is null from vendor_profiles f join records r on r.id = f.vendor where r.key = 'V-COASTAL') and (select count(*) from locked_numbers where vendor = t_rec('vendor', 'V-COASTAL') and status = 'Verified') = 2, 'The hold lifts and both are verified');

-- ===== who still lacks what =====
set role authenticated;
select pg_temp.me(:'PAT');
select t_ok((numbers_missing('person', 'tax') ->> 'total')::int = 3 and (numbers_missing('person', 'tax') ->> 'waiting')::int = 1, 'The list shows who has no verified number');

-- ===== erasing =====
select t_ok(not t_allowed(erase_number('person', :'E1', 'tax', 'x')), 'A specialist can''t erase one');
reset role;
update people set level = 4 where id = :'CORA';
set role authenticated;
select pg_temp.me(:'CORA');
select t_ok(not t_allowed(erase_number('person', :'E1', 'tax', ' ')) and t_allowed(erase_number('person', :'E1', 'tax', 'Left in 2019 and the time to keep it has passed.')), 'The chief erases one, with a reason');
reset role;
select t_ok((select cipher is null and last4 = '3456' from locked_numbers where person = :'E1' and kind = 'tax' and status = 'Erased'), 'The number is gone; the line that it was there stays');

-- ===== a new key, and a row moved to someone else =====
select _numbers_key() as k1 \gset
select set_config('k12.numbers_key', repeat('m', 40), false);
do $$ begin perform * from _open_numbers('bank', 'person', array['00000000-0000-0000-0000-0000000000e4'::uuid]); raise exception 'opened';
exception when others then perform t_ok(sqlerrm <> 'opened', 'Without the key it was sealed with, nothing opens'); end $$;
select t_ok(_numbers_rekey(current_org(), :'k1', _numbers_key()) > 0, 'A change of key seals every row again');
select t_ok((select d ->> 'account' from _open_numbers('bank', 'person', array[:'E1'::uuid])) = '7770009999', 'and it opens with the new one');
update organizations set kind = 'district' where id = current_org();
create or replace function _real_numbers_open() returns boolean language sql immutable as $$ select true $$;
insert into locked_numbers (person, kind, cipher, last4, status) values (:'PAM', 'tax', _seal(:'E2', '{"number":"412123456"}'), '3456', 'Entered');
do $$ begin perform * from _open_numbers('tax', 'person', array['00000000-0000-0000-0000-0000000000e1'::uuid]); raise exception 'opened';
exception when others then perform t_ok(sqlerrm = 'numbers_moved', 'In a real district a seal moved to someone else does not open'); end $$;
select t_ok(_number_problem('real', 'tax', 'ssn', '{"number":"666123456"}') is not null and _number_problem('real', 'tax', 'ssn', '{"number":"412123456"}') is null
        and _number_problem('real', 'bank', null, '{"routing":"990000026","account":"55500012"}') is not null and _number_problem('real', 'bank', null, '{"routing":"111000025","account":"55500012"}') is null
        and _number_problem('real', 'tax', 'ein', '{"number":"001234567"}') is not null, 'With the lock open the rules turn round: made-up numbers are the ones refused');
