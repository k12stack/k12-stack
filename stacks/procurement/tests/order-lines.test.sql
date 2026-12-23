-- Purchasing with line items (0379): requests and orders with lines and split accounts, receiving in parts, returns, the match
-- by line, change orders by line, close orders shown to the approver, and open orders loaded line by line. The ledger is read
-- before and after each step.
-- Run: core/tests/run.sh stacks/procurement/tests/order-lines.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set CFO  '00000000-0000-0000-0000-000000000003'
create function pg_temp.as_(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false) $$;
-- What is set aside, spent and available, read past the wall
create function ol_enc(p_po text, p_acct text default null) returns numeric language sql security definer as $$
  select coalesce(sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end), 0) from ledger where source = p_po and (p_acct is null or account = record_id('account_code', p_acct)) $$;
create function ol_spent(p_acct text) returns numeric language sql security definer as $$ select coalesce(sum(amount), 0) from ledger where kind = 'expense' and account = record_id('account_code', p_acct) $$;
create function ol_avail(p_acct text) returns numeric language sql security definer as $$ select budget_available(record_id('account_code', p_acct)) $$;
create function ol_line(p_po text, p_no int) returns bigint language sql security definer as $$ select id from _po_lines(p_po) where line_no = p_no $$;
create function ol_open_enc() returns numeric language sql security definer as $$ select coalesce(sum(case kind when 'encumbrance' then amount when 'liquidation' then -amount end), 0) from ledger $$;
create function ol_je(p_inv text, p_acct text) returns numeric language sql security definer as $$
  select coalesce(sum(l.debit - l.credit), 0) from journal_entries e join journal_lines l on l.entry = e.id where e.source = p_inv and l.account = record_id('account_code', p_acct) and e.status in ('Posted', 'Reversed') $$;
create function ol_bad_funds() returns bigint language sql security definer as $$ select count(*) from trial_balance_check() where difference <> 0 $$;
create function ol_status(p_id text) returns text language sql security definer as $$ select coalesce((select status from purchase_orders where id = p_id), (select status from invoices where id = p_id), (select status from requisitions where id = p_id)) $$;
create function pg_temp.t_fails(p text, msg text) returns void language plpgsql as $$ begin
  begin execute p; exception when others then raise notice 'ok - %', msg; return; end;
  raise exception 'FAIL - %', msg; end $$;
-- Approve and pay one invoice
create function pg_temp.pay(p_inv text) returns text language plpgsql as $$
declare run text; r jsonb; begin
  perform pg_temp.as_('00000000-0000-0000-0000-000000000013'); r := approve_invoice(p_inv);
  if not (r ->> 'allowed')::boolean then raise exception 'approve refused: %', r ->> 'reason'; end if;
  perform pg_temp.as_('00000000-0000-0000-0000-000000000014'); run := create_payment_run() ->> 'id';
  perform pg_temp.as_('00000000-0000-0000-0000-000000000003'); r := release_payment_run(run);
  if not (r ->> 'allowed')::boolean then raise exception 'release refused: %', r ->> 'reason'; end if;
  return run;
end $$;
select pg_temp.as_(:'RAY');
select save_record('account_code', 'CUST', '199-51-6319.02-999 Custodial supplies', '{"fasrg":{"fund":"199","function":"51","object":"6319","sub":"02","org":"999","pic":"99"}}') is not null as made;
select pg_temp.as_(:'CFO');
select set_budget('CUST', 95000) is not null as set;
select ol_avail('SUP') as sup0, ol_avail('CUST') as cust0, ol_spent('SUP') as ssup0, ol_spent('CUST') as scust0 \gset
set role authenticated;

-- ===== An order with one amount is untouched =====
select pg_temp.as_(:'TOM');
select submit_requisition('Belts', 'maintenance', 'SUP', 'V-COASTAL', 300) ->> 'id' as rq \gset
select pg_temp.as_(:'DANA');
select approve_requisition(:'rq') ->> 'po' as plain \gset
select t_ok(ol_enc(:'plain') = 300 and ol_enc(:'plain', 'SUP') = 300, 'An order with one amount sets that amount aside in its one account');
select pg_temp.as_(:'TOM');
select t_ok(t_allowed(receive_po(:'plain', 'All here')), 'and is received whole, as before');
select pg_temp.as_(:'PAUL');
select t_ok((change_po_lines(:'plain', '[]', 'x') ->> 'allowed') = 'false', 'It has no lines to change');

-- ===== Asking, with lines =====
select pg_temp.as_(:'TOM');
select t_ok(submit_requisition_lines('Shop', 'maintenance', 'V-COASTAL', '[]') ->> 'reason' like 'Add at least one line%', 'A request needs a line');
select t_ok(submit_requisition_lines('Shop', 'maintenance', 'V-COASTAL', '[{"description":"Fan","qty":"0","unit_price":"5","account":"SUP"}]') ->> 'reason' like 'Line 1, Fan: the number is missing%', 'and says which line is wrong');
select t_ok(submit_requisition_lines('Shop', 'maintenance', 'V-COASTAL', '[{"description":"Fan","qty":"2","unit_price":"50","split":[{"account":"SUP","amount":"60"},{"account":"CUST","amount":"30"}]}]') ->> 'reason'
  like '%add up to $90.00 and the line is $100.00%', 'Accounts that do not add up to the line are refused');
select t_ok(submit_requisition_lines('Shop', 'maintenance', 'V-COASTAL', '[{"description":"Fan","qty":"2","unit_price":"50","account":"SUP"},{"description":"Desk","qty":"1","unit_price":"50","account":"T1"}]') ->> 'reason'
  like 'The lines use funds 199 and 211%', 'and so are accounts in two funds');
select submit_requisition_lines('Fans and cleaner', 'maintenance', 'V-COASTAL',
  '[{"description":"Fan motor","qty":"10","unit":"each","unit_price":"100","account":"SUP","deliver_to":"RBE"},
    {"description":"Floor cleaner","qty":"30","unit":"case","unit_price":"20","split":[{"account":"SUP","amount":"200"},{"account":"CUST","amount":"400"}]}]') as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Pending approval' and (:'r'::jsonb ->> 'amount')::numeric = 1600, 'Two lines make one request, and its amount is what they add up to');
select :'r'::jsonb ->> 'id' as req \gset
select t_ok((select jsonb_agg(a ->> 'key' || ' ' || (a ->> 'amount')) from jsonb_array_elements(order_lines(:'req') -> 'accounts') a) = '["SUP 1200.00", "CUST 400.00"]', 'and each account''s share is on it');
select t_ok(ol_enc(:'req') = 0 and ol_avail('SUP') = :sup0 - 300, 'Asking sets nothing aside');
select t_ok(not t_allowed(approve_requisition(:'req')), 'The person who asked cannot approve it');

-- ===== Budget is checked in each account =====
reset role;
update budget_lines set amount = 500 where account = record_id('account_code', 'CUST') and fiscal_year = fiscal_year();
set role authenticated;
select t_ok(submit_requisition_lines('Too much cleaner', 'maintenance', 'V-COASTAL', '[{"description":"Filter","qty":"1","unit_price":"100","account":"SUP"},{"description":"Cleaner","qty":"1","unit_price":"600","account":"CUST"}]') ->> 'note'
  like '$500.00 available in CUST and this needs $600.00%', 'A request over one of its accounts is stopped, and the account is named');
select t_ok(submit_requisition_lines('Enough cleaner', 'maintenance', 'V-COASTAL', '[{"description":"Filter","qty":"1","unit_price":"600","account":"SUP"},{"description":"Cleaner","qty":"1","unit_price":"100","account":"CUST"}]') ->> 'status'
  = 'Pending approval', 'The same total passes when each account can pay its own share');
reset role;
update budget_lines set amount = 95000 where account = record_id('account_code', 'CUST') and fiscal_year = fiscal_year();
set role authenticated;

-- ===== The order =====
select pg_temp.as_(:'DANA');
select approve_requisition(:'req') ->> 'po' as po \gset
select t_ok(ol_enc(:'po', 'SUP') = 1200 and ol_enc(:'po', 'CUST') = 400 and ol_enc(:'po') = 1600, 'The order sets each account''s share aside in that account');
select t_ok(ol_avail('SUP') = :sup0 - 1500 and ol_avail('CUST') = :cust0 - 400, 'and the budget left in both goes down by that share');
select t_ok(change_po_amount(:'po', 2000, 'More') ->> 'allowed' = 'false', 'Its amount is not changed on its own');
select pg_temp.as_(:'PIA');
select t_ok(make_blanket_po(:'po', current_date + 90) ->> 'reason' like '%is made of lines%', 'and it does not become a blanket');

-- ===== Receiving in parts =====
select ol_line(:'po', 1) as l1, ol_line(:'po', 2) as l2 \gset
select pg_temp.as_(:'DANA');
select t_ok(not t_allowed(record_delivery(:'po', format('[{"line":%s,"qty":4}]', :'l1')::jsonb)), 'Whoever approved the order does not receive it');
select pg_temp.as_(:'ANA');
select t_ok(not t_allowed(record_delivery(:'po', format('[{"line":%s,"qty":4}]', :'l1')::jsonb)), 'and neither does Accounts Payable');
select pg_temp.as_(:'TOM');
select t_ok((select string_agg(l ->> 'name', ', ' order by l ->> 'line_no') from jsonb_array_elements(delivery_form(null, :'po') -> 'lines') l) = 'Fan motor, Floor cleaner', 'The receiving form lists the lines still to come');
select t_ok(not t_allowed(record_delivery(:'po', format('[{"line":%s,"qty":11}]', :'l1')::jsonb)), 'More than was ordered is refused');
select t_ok((record_delivery(:'po', format('[{"line":%s,"qty":4}]', :'l1')::jsonb, null, 'Six to follow') ->> 'complete') = 'false', 'Part of a line is received');
select t_ok((order_lines(:'po') -> 'lines' -> 0 ->> 'to_come')::numeric = 6 and order_lines(:'po') -> 'deliveries' -> 0 ->> 'by' is not null and ol_status(:'po') = 'Issued',
  'The order says how many are to come and who received the rest, and stays open');
select t_ok(ol_enc(:'po') = 1600, 'Receiving moves no money');

-- ===== A bill for the part that came, then the same bill for the other part =====
select pg_temp.as_(:'TOM');
select t_ok(not t_allowed(enter_invoice_lines('V-COASTAL', 'CH-1', current_date, 0, :'po', format('[{"line":%s,"qty":4,"unit_price":100}]', :'l1')::jsonb)), 'Only Accounts Payable enters an invoice');
select pg_temp.as_(:'ANA');
select enter_invoice_lines('V-COASTAL', 'CH-7001', current_date, 0, :'po', format('[{"line":%s,"qty":4,"unit_price":100}]', :'l1')::jsonb) as i1 \gset
select t_ok((:'i1'::jsonb ->> 'status') = 'Ready for approval', 'A bill for the four that came matches');
select t_ok(enter_invoice_lines('V-COASTAL', 'CH-7001', current_date, 0, :'po', format('[{"line":%s,"qty":4,"unit_price":100}]', :'l1')::jsonb) ->> 'status' = 'Possible duplicate', 'The same invoice number again is a possible duplicate');
select enter_invoice_lines('V-COASTAL', 'CH-7002', current_date, 0, :'po', format('[{"line":%s,"qty":4,"unit_price":100}]', :'l1')::jsonb) as i2 \gset
select t_ok((:'i2'::jsonb ->> 'status') = 'Waiting on receiving' and (:'i2'::jsonb ->> 'note') like '%8 billed and 4 received%', 'A second bill of the same amount waits for goods, and says so. It is not called a duplicate');
reset role;
delete from invoice_accounts where invoice in (select id from invoices where status = 'Possible duplicate');
delete from invoice_lines where invoice in (select id from invoices where status = 'Possible duplicate');
delete from invoices where status = 'Possible duplicate' and po = :'po';
set role authenticated;
select pg_temp.pay(:'i1'::jsonb ->> 'id') as run1 \gset
select t_ok(ol_enc(:'po', 'SUP') = 800 and ol_enc(:'po', 'CUST') = 400 and ol_status(:'po') = 'Issued', 'Paying it takes $400 off what is set aside, and the order stays open');
select t_ok(ol_spent('SUP') = :ssup0 + 400 and ol_spent('CUST') = :scust0, 'and only the account of that line has spent anything');
select t_ok(ol_je(:'i1'::jsonb ->> 'id', 'SUP') = 400 and ol_bad_funds() = 0, 'The journal agrees, and every fund balances');

-- The rest arrives, in one count
select pg_temp.as_(:'TOM');
select t_ok((receive_po(:'po', 'All here') ->> 'complete') = 'true' and ol_status(:'po') = 'Received', 'Receiving the whole order counts every line left, and the order is received');
reset role; select event_id from event_inbox where status = 'Failed' limit 5; set role authenticated;
select t_ok(ol_status(:'i2'::jsonb ->> 'id') = 'Ready for approval', 'The waiting bill is matched by itself');

-- ===== A difference waits for a person, with the reason =====
select pg_temp.as_(:'ANA');
select enter_invoice_lines('V-COASTAL', 'CH-7003', current_date, 0, :'po', format('[{"line":%s,"qty":30,"unit_price":23}]', :'l2')::jsonb) as i3 \gset
select t_ok((:'i3'::jsonb ->> 'status') = 'Match exception' and (:'i3'::jsonb ->> 'note') like 'Line 2, Floor cleaner: billed at $23.00 each and the order says $20.00, $90.00 more%', 'A price past the tolerance waits, and the reason names the line');
select enter_invoice_lines('V-COASTAL', 'CH-7004', current_date, 0, :'po', format('[{"line":%s,"qty":3,"unit_price":100}]', :'l1')::jsonb) as i4 \gset
select t_ok((:'i4'::jsonb ->> 'status') = 'Match exception' and (:'i4'::jsonb ->> 'note') like 'Line 1, Fan motor: 11 billed in all and 10 ordered.%', 'and so does more than was ordered, counting every bill');
select pg_temp.as_(:'TESS');
select t_ok(invoice_exception_card(:'i3'::jsonb ->> 'id') #>> '{ways,0,amount}' = '600.00', 'The order''s price for that bill is $600, not the whole order');
select t_ok(t_allowed(resolve_invoice(:'i3'::jsonb ->> 'id', 'pay_po_price', 'Vendor agreed')), 'A manager pays the order''s price');
select t_ok(t_allowed(resolve_invoice(:'i4'::jsonb ->> 'id', 'hold', 'Asked the vendor')), 'and holds the extra one');
select pg_temp.pay(:'i3'::jsonb ->> 'id') as run3 \gset
select t_ok(ol_spent('SUP') = :ssup0 + 600 and ol_spent('CUST') = :scust0 + 400 and ol_enc(:'po', 'CUST') = 0 and ol_enc(:'po', 'SUP') = 600, 'A split line is spent in both of its accounts, in the split''s proportions');
select t_ok(ol_je(:'i3'::jsonb ->> 'id', 'SUP') = 200 and ol_je(:'i3'::jsonb ->> 'id', 'CUST') = 400 and ol_bad_funds() = 0, 'in the journal too, in one entry that balances');

-- ===== Voiding puts each account back =====
reset role; select id as pay3 from payments where invoice = :'i3'::jsonb ->> 'id' \gset
set role authenticated;
select pg_temp.as_(:'TESS');
select t_ok(t_allowed(void_payment(:'pay3', 'Lost in the mail')), 'A payment on it is voided');
select t_ok(ol_spent('CUST') = :scust0 and ol_enc(:'po', 'CUST') = 400 and ol_enc(:'po', 'SUP') = 800 and ol_status(:'po') = 'Received', 'and each account has its own share set aside again');
select t_ok(ol_je(:'i3'::jsonb ->> 'id', 'CUST') = 400 and ol_bad_funds() = 0, 'The books still owe it');
select pg_temp.as_(:'RAY'); select create_payment_run() ->> 'id' as run4 \gset
select pg_temp.as_(:'CFO'); select t_ok(t_allowed(release_payment_run(:'run4')), 'It is paid again');
select pg_temp.pay(:'i2'::jsonb ->> 'id') as run5 \gset
select t_ok(ol_status(:'po') = 'Received' and ol_enc(:'po', 'SUP') = 200, 'Two fan motors are still to be billed, so the order waits');
select pg_temp.as_(:'ANA');
select enter_invoice('V-COASTAL', 'CH-7005', current_date, 199, 0, :'po') as i5 \gset
select t_ok((:'i5'::jsonb ->> 'status') = 'Ready for approval', 'A bill with one amount is matched to what came in and is not billed yet');
select pg_temp.pay(:'i5'::jsonb ->> 'id') as run6 \gset
select t_ok(ol_status(:'po') = 'Closed' and ol_enc(:'po') = 0 and ol_spent('SUP') = :ssup0 + 1199 and ol_spent('CUST') = :scust0 + 400, 'When all of it is billed the order closes, with the wrong bill still on hold, and the dollar that was saved is let go');
select pg_temp.as_(:'TESS');
select t_ok(release_invoice_hold(:'i4'::jsonb ->> 'id', 'x') ->> 'status' = 'Match exception', 'Taken off hold, that bill still waits for a person');
select resolve_invoice(:'i4'::jsonb ->> 'id', 'pay_po_price', null) as none \gset
select t_ok(:'none'::jsonb ->> 'reason' like 'Nothing that came in%', 'and there is no order price left to pay it at');
select resolve_invoice(:'i4'::jsonb ->> 'id', 'hold', 'Vendor will withdraw it') is not null as held2;
select t_ok(ol_avail('SUP') = :sup0 - 300 - 1199 and ol_avail('CUST') = :cust0 - 400, 'What is left in each budget is what was there, less what was paid');

-- ===== Returns =====
select pg_temp.as_(:'TOM');
select submit_requisition_lines('Chairs', 'maintenance', 'V-COASTAL', '[{"description":"Chair","qty":"10","unit_price":"30","account":"SUP"}]') ->> 'id' as rq2 \gset
select pg_temp.as_(:'DANA'); select approve_requisition(:'rq2') ->> 'po' as po2 \gset
select ol_line(:'po2', 1) as c1 \gset
select pg_temp.as_(:'TOM');
select t_ok(t_allowed(receive_po(:'po2', 'All here')) and ol_status(:'po2') = 'Received', 'Ten chairs come in');
select t_ok(record_return(:'po2', format('[{"line":%s,"qty":11}]', :'c1')::jsonb, 'Broken') ->> 'reason' like '%10 came in%', 'No more goes back than came in');
select pg_temp.as_(:'ANA');
select enter_invoice_lines('V-COASTAL', 'CH-8001', current_date, 0, :'po2', format('[{"line":%s,"qty":10,"unit_price":30}]', :'c1')::jsonb) ->> 'id' as i6 \gset
select t_ok(ol_status(:'i6') = 'Ready for approval', 'and are billed');
select pg_temp.as_(:'TOM');
select record_return(:'po2', format('[{"line":%s,"qty":2}]', :'c1')::jsonb, 'Two came broken') as ret \gset
select t_ok((:'ret'::jsonb ->> 'credit')::numeric = 60 and ol_status(:'po2') = 'Issued', 'Two go back: $60 of it was billed, and the order is open again');
select t_ok(ol_status(:'i6') = 'Waiting on receiving', 'The bill nobody has approved yet waits again');
reset role; select t_ok(exists (select 1 from notifications where topic = 'finance.return_credit'), 'and Accounts Payable is told to ask for a credit'); set role authenticated;
select pg_temp.as_(:'TOM');
select t_ok(not t_allowed(change_po_lines(:'po2', format('[{"line":%s,"qty":8,"unit_price":30}]', :'c1')::jsonb, 'No replacement')), 'The department cannot change the order');
select pg_temp.as_(:'PAUL');
select t_ok(change_po_lines(:'po2', format('[{"line":%s,"qty":8,"unit_price":30}]', :'c1')::jsonb, 'No replacement') ->> 'reason' like '%already came in or were billed%', 'nor can Purchasing go below what was billed');
select pg_temp.as_(:'TESS'); select resolve_invoice(:'i6', 'hold', 'Vendor is sending a new one') is not null as held;
select pg_temp.as_(:'PAUL');
select change_po_lines(:'po2', format('[{"line":%s,"qty":8,"unit_price":30}]', :'c1')::jsonb, 'No replacement') as chg \gset
select t_ok((:'chg'::jsonb ->> 'difference')::numeric = -60 and ol_enc(:'po2') = 240 and ol_status(:'po2') = 'Received', 'With that bill on hold, taking two off frees $60, and the order is received');

-- ===== Change orders, by line =====
select pg_temp.as_(:'TOM');
select submit_requisition_lines('Mixed', 'maintenance', 'V-COASTAL', '[{"description":"Hose","qty":"3","unit_price":"33.33","split":[{"account":"SUP","amount":"50"},{"account":"CUST","amount":"49.99"}]}]') ->> 'id' as rq3 \gset
select pg_temp.as_(:'DANA'); select approve_requisition(:'rq3') ->> 'po' as po3 \gset
select ol_line(:'po3', 1) as h1 \gset
select pg_temp.as_(:'PAUL');
select t_ok(t_allowed(change_po_lines(:'po3', format('[{"line":%s,"qty":6,"unit_price":33.33}]', :'h1')::jsonb, 'Three more')), 'Purchasing doubles a line');
select t_ok(ol_enc(:'po3', 'SUP') = 100 and ol_enc(:'po3', 'CUST') = 99.98 and ol_enc(:'po3') = 199.98, 'and each account sets aside its own part of the difference, to the cent');

-- ===== More than was ordered, when the district marks it instead of refusing it =====
reset role; update settings set value = '"flag"' where key = 'po_over_receipt'; set role authenticated;
select pg_temp.as_(:'TOM');
select record_delivery(:'po3', format('[{"line":%s,"qty":8}]', :'h1')::jsonb) as ov \gset
select t_ok(t_allowed(:'ov'::jsonb) and (:'ov'::jsonb ->> 'say') like '%Hose: 2 more than ordered%' and order_lines(:'po3') -> 'deliveries' -> 0 ->> 'flag' like 'Hose%', 'The whole count is saved and the extra is marked');
select pg_temp.as_(:'ANA');
select t_ok(enter_invoice_lines('V-COASTAL', 'CH-9009', current_date, 0, :'po3', format('[{"line":%s,"qty":8,"unit_price":33.33}]', :'h1')::jsonb) ->> 'note' like '%8 billed in all and 6 ordered%', 'but a bill for the extra still waits for a person');
reset role; update settings set value = '"refuse"' where key = 'po_over_receipt'; set role authenticated;

-- ===== Lines without an account =====
select pg_temp.as_(:'TOM');
select submit_requisition_lines('No idea', 'maintenance', 'V-COASTAL', '[{"description":"Rags","qty":"5","unit_price":"10"},{"description":"Mop","qty":"1","unit_price":"25","account":"CUST"}]') as nc \gset
select t_ok((:'nc'::jsonb ->> 'status') = 'Needs coding', 'A line with no account waits for Accounts Payable');
select pg_temp.as_(:'TESS');
select t_ok(code_requisition(:'nc'::jsonb ->> 'id', 'T1') ->> 'reason' like 'The other lines are in another fund%', 'An account in another fund is refused');
select t_ok(code_requisition(:'nc'::jsonb ->> 'id', 'SUP') ->> 'status' = 'Pending approval', 'One in the same fund is taken for the lines that had none');
select t_ok((select jsonb_agg(a ->> 'key' || ' ' || (a ->> 'amount')) from jsonb_array_elements(order_lines(:'nc'::jsonb ->> 'id') -> 'accounts') a) = '["SUP 50.00", "CUST 25.00"]', 'and the coded line keeps its own');
select t_ok(code_requisition_lines(:'nc'::jsonb ->> 'id', jsonb_build_array(jsonb_build_object('line', (order_lines(:'nc'::jsonb ->> 'id') -> 'lines' -> 0 -> 'line'), 'split', '[{"account":"SUP","amount":"20"},{"account":"CUST","amount":"30"}]'::jsonb))) ->> 'status' = 'Pending approval',
  'A line is split between accounts while the request waits');
select t_ok(order_lines(:'nc'::jsonb ->> 'id') -> 'accounts' -> 0 ->> 'key' = 'CUST', 'and the account with the most on it leads');

-- ===== Sent back, fixed, sent again =====
select pg_temp.as_(:'DANA'); select t_ok(t_allowed(decide_requisition(:'nc'::jsonb ->> 'id', 'Returned', 'Two mops')), 'The approver sends it back');
select pg_temp.as_(:'TOM');
select t_ok(resubmit_requisition(:'nc'::jsonb ->> 'id', 100, null) ->> 'reason' like '%made of lines%', 'Its amount is not changed on its own');
select t_ok((resubmit_requisition_lines(:'nc'::jsonb ->> 'id', null, '[{"description":"Mop","qty":"2","unit_price":"25","account":"CUST"}]') ->> 'amount')::numeric = 50, 'Its lines are, and the amount follows');

-- ===== Orders close together =====
reset role; select coalesce((select value from settings where key = 'default_limits') ->> 'Manager', '0')::numeric as mgr, current_date - 100 as old \gset
set role authenticated;
select pg_temp.as_(:'DANA');
select t_ok(purchase_split_note(:'nc'::jsonb ->> 'id') ->> 'show' = 'false', 'Small orders that stay under every limit together show nothing');
select pg_temp.as_(:'TOM');
select submit_requisition_lines('Motors, second set', 'maintenance', 'V-COASTAL', jsonb_build_array(jsonb_build_object('description', 'Motor', 'qty', '1', 'unit_price', (:mgr - 500)::text, 'account', 'SUP'))) ->> 'id' as big \gset
select pg_temp.as_(:'DANA');
select purchase_split_note(:'big') as sn \gset
select t_ok((:'sn'::jsonb ->> 'show')::boolean and (:'sn'::jsonb ->> 'limit') = 'Manager approval limit' and jsonb_array_length(:'sn'::jsonb -> 'orders') >= 3, 'One just under a limit lists the other orders to that vendor, and names the limit');
select t_ok((:'sn'::jsonb ->> 'say') not ilike '%avoid%' and (:'sn'::jsonb ->> 'say') not ilike '%violat%' and ol_status(:'big') = 'Pending approval', 'It accuses no one and stops nothing');
reset role; update settings set value = 'null' where key = 'purchase_split_days'; set role authenticated;
select t_ok(purchase_split_note(:'big') ->> 'show' = 'false', 'A district that leaves the days empty sees none');

-- ===== Loaded from another system =====
select pg_temp.as_(:'TOM');
reset role; select ol_open_enc() as enc1 \gset
create function ol_load(p jsonb) returns text language sql security definer as $$ select _import_row('open_order_lines', p) $$;
grant execute on function ol_load(jsonb) to authenticated;
set role authenticated;
select pg_temp.t_fails(format('select ol_load(%L)', '{"number":"P-1","line":"1","vendor_key":"V-COASTAL","department":"maintenance","description":"Filter","quantity":"40","unit_price":"6.25","account_key":"SUP"}'), 'Someone outside Accounts Payable cannot load orders');
select pg_temp.as_(:'RAY');
select ol_load('{"number":"P-1","line":"1","vendor_key":"V-COASTAL","department":"maintenance","description":"Filter","quantity":"40","unit_price":"6.25","account_key":"SUP","received":"10"}') is not null as a,
       ol_load('{"number":"P-1","line":"2","vendor_key":"V-COASTAL","department":"maintenance","description":"Soap","quantity":"5","unit":"case","unit_price":"30","account_key":"CUST"}') is not null as b;
reset role; select ref as old_po from carried_over where external_no = 'P-1' \gset
set role authenticated;
select t_ok(ol_enc(:'old_po', 'SUP') = 250 and ol_enc(:'old_po', 'CUST') = 150, 'Two rows make one order, each line set aside in its own account');
select pg_temp.t_fails(format('select ol_load(%L)', '{"number":"P-1","line":"2","vendor_key":"V-COASTAL","department":"maintenance","description":"Soap","quantity":"5","unit_price":"30","account_key":"CUST"}'), 'The same line is not loaded twice');
select t_ok((order_lines(:'old_po') -> 'lines' -> 0 ->> 'to_come')::numeric = 30 and (order_lines(:'old_po') ->> 'amount')::numeric = 400, 'It says what is still to come');
select pg_temp.as_(:'TOM');
select t_ok((receive_po(:'old_po', 'The rest') ->> 'complete') = 'true', 'and is received like any other');

-- ===== Year end, in each account =====
reset role;
select t_ok((select count(*) = 2 and sum(open_amount) = 400 from _open_orders_at_year_end(fiscal_year()) where po = :'old_po'), 'At year end the order''s open money is listed in both accounts');
select t_ok((select count(*) = 2 and sum(amount) = 400 from _received_not_invoiced(fiscal_year()) where po = :'old_po'), 'and so is what came in and was never billed');
select t_ok((select count(*) from _received_not_invoiced(fiscal_year()) where po = :'po') = 0, 'An order that was billed in full is not');
select t_ok(not exists (select 1 from event_inbox where status = 'Failed'), 'Every hand-off worked');

-- ===== What the approver reads, on the website and the phone =====
update settings set value = '90' where key = 'purchase_split_days';
set role authenticated;
select pg_temp.as_(:'DANA');
select t_ok((recommend_requisition(:'big') -> 'reasons')::text like '%Other orders: This request is $24,500.00.%', 'The approver''s card lists the close orders');
reset role;
select t_ok((_finance_needs_review_0227(jsonb_build_object('key', 'Approve a requisition:' || :'big')) -> 'facts')::text like '%Motor, 1 each at $24,500.00%', 'and the lines');
