-- BF-23 Activity funds (0135). MONEY. The FASRG activity fund section is not supplied: no fund code from this stack.
-- Run: core/tests/run.sh stacks/finance/tests/activity-funds.test.sql
\set RAY  '00000000-0000-0000-0000-000000000014'
\set TESS '00000000-0000-0000-0000-000000000013'
\set SUPT '00000000-0000-0000-0000-000000000001'
\set BK1  '00000000-0000-0000-0000-0000000000b1'
\set SP1  '00000000-0000-0000-0000-0000000000b2'
\set BK2  '00000000-0000-0000-0000-0000000000b3'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- Two campuses, each with a bookkeeper; a sponsor at the first.
insert into auth.users (id) values (:'BK1'), (:'SP1'), (:'BK2');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'BK1', :'BK1', 'Bea Bookkeeper', 'Bookkeeper', 2), (:'SP1', :'SP1', 'Sam Sponsor', 'Teacher', 2), (:'BK2', :'BK2', 'Bo Bookkeeper', 'Bookkeeper', 2);
insert into records (id, kind, key, name) values
  ('c0000000-0000-0000-0000-0000000000a1', 'location', 'OAK', 'Oakwood High'), ('c0000000-0000-0000-0000-0000000000a2', 'location', 'PINE', 'Pine Middle');
insert into org_units (id, name, kind, reports_to, location) values
  ('campus_oak', 'Oakwood High', 'campus', 'supt', 'c0000000-0000-0000-0000-0000000000a1'),
  ('campus_pine', 'Pine Middle', 'campus', 'supt', 'c0000000-0000-0000-0000-0000000000a2');
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'BK1', 'campus_oak', 'Clerk', :'SUPT'), (:'SP1', 'campus_oak', 'Clerk', :'SUPT'), (:'BK2', 'campus_pine', 'Clerk', :'SUPT');

set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('865-00-2190.00-999', 'Due to student groups', '865', '00', '2190', '999', '99', '00')), 'The district''s own account for student activity money');
select t_ok(t_allowed(save_account_code('865-00-1110.00-999', 'Activity cash', '865', '00', '1110', '999', '99', '00')), 'and its cash');
select t_ok(t_allowed(save_activity_account('OAK-BAND', 'OAK', 'Oakwood band', :'SP1', '865-00-2190.00-999')), 'Finance opens a band sub-account at Oakwood');
select t_ok(t_allowed(save_activity_account('PINE-ART', 'PINE', 'Pine art club', null, '865-00-2190.00-999')), 'and an art club sub-account at Pine');
select set_config('request.jwt.claim.sub', :'BK1', false);
select t_ok(not t_allowed(save_activity_account('OAK-X', 'OAK', 'x', null, '865-00-2190.00-999')), 'A bookkeeper does not open sub-accounts');

-- ===== A bookkeeper sees only their campus =====
select t_ok((select count(*) from activity_accounts) = 1 and exists (select 1 from activity_accounts where id = 'OAK-BAND'), 'Oakwood''s bookkeeper sees only Oakwood');
select set_config('request.jwt.claim.sub', :'BK2', false);
select t_ok((select array_agg(id) from activity_accounts) = array['PINE-ART'], 'Pine''s bookkeeper sees only Pine');
select t_ok(not t_allowed(count_activity_cash('OAK-BAND', 50, 'Car wash')), 'and cannot work Oakwood''s money');
select t_ok(not t_allowed(activity_statement('OAK-BAND', current_date)), 'or read its statement');

-- ===== Cash is counted by two people =====
select set_config('request.jwt.claim.sub', :'SP1', false);
select count_activity_cash('OAK-BAND', 640, 'Car wash') ->> 'id' as cc \gset
select t_ok(:'cc' like 'CC-%', 'The sponsor counts the car wash money');
select t_ok((confirm_activity_count(:'cc', 640) ->> 'reason') like 'You made the first count%', 'The same person cannot make the second count');
select set_config('request.jwt.claim.sub', :'BK1', false);
select t_ok(not t_allowed(confirm_activity_count(:'cc', 600)), 'A second count that does not match is refused');
select t_ok(t_allowed(confirm_activity_count(:'cc', 640)), 'The bookkeeper counts it again and confirms');
select t_ok(activity_balance('OAK-BAND') = 640, 'and the money is in the sub-account');
select t_ok(not t_allowed(record_activity_receipt('OAK-BAND', 20, 'Loose cash', 'Cash')), 'Cash cannot skip the two-person count');
select t_ok(t_allowed(record_activity_receipt('OAK-BAND', 160, 'Booster check', 'Check')), 'A check is recorded by one person');
reset role;
select t_ok(not exists (select 1 from journal_lines l join journal_entries e on e.id = l.entry
                         where e.source in (select id from activity_receipts) group by l.entry, l.fund having sum(l.debit) <> sum(l.credit))
        and (select count(*) from journal_entries where source in (select id from activity_receipts) and status = 'Posted') = 2,
  'Each receipt posts cash and the district''s account, balanced');
set role authenticated;

-- ===== No overspending unless the district allows it =====
select set_config('request.jwt.claim.sub', :'SP1', false);
select t_ok((request_activity_disbursement('OAK-BAND', 'V-GCPAPER', 900, 'Uniform cleaning') ->> 'reason') like '%does not allow a sub-account to go below zero%', 'A sub-account cannot be overspent');
select request_activity_disbursement('OAK-BAND', 'V-GCPAPER', 700, 'Uniform cleaning') ->> 'id' as d1 \gset
select t_ok(:'d1' like 'AFD-%', 'Spending within the balance is requested');
select t_ok(not t_allowed(request_activity_disbursement('OAK-BAND', 'V-GCPAPER', 200, 'More')), 'Requests waiting count against the balance');
select t_ok((decide_activity_disbursement(:'d1', true) ->> 'reason') like 'No one approves their own request%', 'The requester cannot approve it');
select set_config('request.jwt.claim.sub', :'BK2', false);
select t_ok(not t_allowed(decide_activity_disbursement(:'d1', true)), 'Another campus cannot approve it');
select set_config('request.jwt.claim.sub', :'BK1', false);
select decide_activity_disbursement(:'d1', true) as dd \gset
select t_ok(t_allowed(:'dd'::jsonb) and (:'dd'::jsonb ->> 'balance')::numeric = 100, 'The bookkeeper approves it; $100 is left');
-- Read as the test itself: this person does not read invoices (0204, need-to-know reads).
reset role;
select t_ok((select status from invoices where id = :'dd'::jsonb ->> 'invoice') = 'Ready to pay', 'and it waits for a payment run as an invoice');
set role authenticated;
reset role;
update settings set value = 'true' where key = 'activity_overspend_allowed';
set role authenticated;
select set_config('request.jwt.claim.sub', :'SP1', false);
select t_ok(t_allowed(request_activity_disbursement('OAK-BAND', 'V-GCPAPER', 150, 'Trip deposit')), 'With the district''s setting on, it may go below zero');

-- ===== The month's statement =====
select set_config('request.jwt.claim.sub', :'BK1', false);
select activity_statement('OAK-BAND', current_date) as st \gset
select t_ok((:'st'::jsonb ->> 'in')::numeric = 800 and (:'st'::jsonb ->> 'out')::numeric = 700 and (:'st'::jsonb ->> 'closing')::numeric = 100, 'The month''s statement shows in, out and the closing balance');
reset role;
