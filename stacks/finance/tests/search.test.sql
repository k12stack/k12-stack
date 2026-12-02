-- UX-05 Search (0122): one box finds vendors, orders, invoices, checks, accounts, receipts and exact amounts, for
-- finance staff; anyone else finds only the requisitions they asked for themselves.
-- Run: core/tests/run.sh stacks/finance/tests/search.test.sql
--
-- Mike and Tom request purchases in Maintenance. Ana: Accounts Payable, Clerk. Tess: Manager. Ray: Specialist.
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;

select set_config('request.jwt.claim.sub', :'MIKE', false);
select (submit_requisition('Belts for the Riverbend air handlers', 'maintenance', 'SUP', 'V-LONESTAR', 412.18)) ->> 'id' as rq_mike \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select (submit_requisition('Ceiling tiles for Oakwood', 'maintenance', 'SUP', 'V-LONESTAR', 233.40)) ->> 'id' as rq_tom \gset
select t_ok(:'rq_mike' is not null and :'rq_tom' is not null, 'Two people each ask for a purchase');

select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'SRCH-77', current_date - 3, 1888.88, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as inv \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(approve_invoice(:'inv')), 'An invoice is approved');
select set_config('request.jwt.claim.sub', :'RAY', false);
select control_account('cash', '199') is not null as has_cash \gset
select (create_payment_run()) ->> 'id' as run \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(save_bank_account('OPER', 'Operating account', 'Gulf Coast State Bank', 'Operating', '4417', array['199-1110'])),
  'The operating account holds the general fund''s cash, so checks are numbered');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run')), 'and paid by check');
select number::text as chk from payments where invoice = :'inv' \gset

-- ===== Finance staff find anything =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select count(*) from finance_search(:'chk') where kind = 'Payment' and label like 'Check %' and amount = 1888.88) = 1,
  'A check number finds the payment, with its amount');
select t_ok(exists (select 1 from finance_search('$1,888.88') where kind = 'Invoice' and id = :'inv'), 'An exact amount, written with a dollar sign and comma, finds the invoice');
select t_ok(exists (select 1 from finance_search('SRCH-77') where kind = 'Invoice'), 'The vendor''s invoice number finds it');
select t_ok(exists (select 1 from finance_search('lone star') where kind = 'Vendor' and link = 'vendors'), 'Part of a vendor''s name finds the vendor, with the screen it is on');
select t_ok(exists (select 1 from finance_search('legal') where kind = 'Account'), 'An account is found by its name');
select t_ok(exists (select 1 from finance_search('Oakwood') where kind = 'Requisition' and id = :'rq_tom'), 'Finance finds anyone''s requisition');
select t_ok((select count(*) from finance_search('x')) = 0, 'One letter finds nothing');
select t_ok((select count(*) from finance_search('100%_')) = 0, 'Wildcards are taken literally');

-- ===== A requester finds only their own requisitions =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(exists (select 1 from finance_search('Belts') where id = :'rq_mike'), 'A requester finds their own requisition');
select t_ok(not exists (select 1 from finance_search('Oakwood')), 'but not someone else''s');
select t_ok(not exists (select 1 from finance_search('SRCH-77')) and not exists (select 1 from finance_search('1888.88')),
  'and cannot find an invoice, by number or by amount');
select t_ok(not exists (select 1 from finance_search(:'chk') where kind <> 'Requisition') and not exists (select 1 from finance_search('lone star')),
  'nor a check or a vendor');
reset role;
