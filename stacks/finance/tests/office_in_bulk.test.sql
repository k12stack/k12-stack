-- Ledger work, bills and requests in fewer steps (0605).
-- Run: core/tests/run.sh stacks/finance/tests/office_in_bulk.test.sql
-- Tom: Maintenance, Clerk. Ana: Accounts Payable, Clerk. Tess: Manager. Ray: Specialist. The CFO releases.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set DANA '00000000-0000-0000-0000-000000000005'
\set CFO  '00000000-0000-0000-0000-000000000003'
create function pg_temp.me(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false) $$;
set role authenticated;

-- ===== drafts =====
select pg_temp.me(:'RAY');
select create_journal_entry(current_date, 'Move postage', '[{"account":"SUP","debit":100},{"account":"LEGAL","credit":90}]') ->> 'id' as je \gset
select pg_temp.me(:'TESS');
select t_ok(not t_allowed(post_journal_entry(:'je')), 'A draft that does not balance cannot be posted');
select t_ok(not t_allowed(change_journal_draft(:'je', null, 'x', '[{"account":"SUP","debit":1},{"account":"LEGAL","credit":1}]')), 'Someone else cannot rewrite it, so the poster is always a second person');
select pg_temp.me(:'RAY');
select t_ok(not t_allowed(change_journal_draft(:'je', null, 'x', '[{"account":"NOPE","debit":1},{"account":"LEGAL","credit":1}]')) and (select count(*) from journal_lines where entry = :'je') = 2, 'An account that does not exist changes nothing');
select t_ok((change_journal_draft(:'je', null, 'Move postage and paper', '[{"account":"SUP","debit":60,"memo":"paper"},{"account":"SUP","debit":40},{"account":"LEGAL","credit":100}]') ->> 'balanced')::boolean, 'Its writer fixes it, with as many lines as it needs');
select create_journal_entry(current_date, 'Not needed', '[{"account":"SUP","debit":5},{"account":"LEGAL","credit":5}]') ->> 'id' as je2 \gset
select t_ok(not t_allowed(drop_journal_draft(:'je2', ' ')) and t_allowed(drop_journal_draft(:'je2', 'Typed twice')), 'Dropping a draft needs a reason');
select t_ok(not exists (select 1 from journal_entries where id = :'je2'), 'A draft nobody needs is dropped, with the reason');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.journal.drop' and detail like '%Not needed%Typed twice%SUP debit 5.00%'), 'and what it said stays in the audit log');
set role authenticated;
select create_journal_entry(current_date, 'Second', '[{"account":"SUP","debit":7},{"account":"LEGAL","credit":7}]') ->> 'id' as je3 \gset
select create_journal_entry(current_date, 'Off', '[{"account":"SUP","debit":7},{"account":"LEGAL","credit":6}]') ->> 'id' as je4 \gset
select t_ok(not t_allowed(post_journal_entries(array[:'je', :'je3'])), 'Ray cannot post the stack he wrote');
select pg_temp.me(:'TESS');
select post_journal_entries(array[:'je', :'je3', :'je4', 'JE-none']) as p \gset
select t_ok((:'p'::jsonb ->> 'done')::int = 2 and jsonb_array_length(:'p'::jsonb -> 'left') = 2, 'Tess posts a stack: two go in, and the two that cannot say why');
select t_ok((select array_agg(status order by id) from journal_entries where id in (:'je', :'je3')) = '{Posted,Posted}' and (select status from journal_entries where id = :'je4') = 'Draft', 'the good ones are posted and the bad one is still a draft');

-- ===== bills in a stack, one payment for a vendor =====
select pg_temp.me(:'ANA');
select enter_invoice('V-LONESTAR', 'BK-1', current_date - 5, 250, 0, null, 'Legal services', 'LEGAL') ->> 'id' as b1 \gset
select enter_invoice('V-LONESTAR', 'BK-2', current_date - 4, 75.25, 0, null, 'Postage', 'SUP') ->> 'id' as b2 \gset
select enter_invoice('V-COASTAL', 'BK-3', current_date - 3, 40, 0, null, 'Postage', 'SUP') ->> 'id' as b3 \gset
select enter_invoice('V-COASTAL', 'BK-4', current_date - 3, 41, 3, null, 'Postage', 'SUP') ->> 'id' as b4 \gset
select t_ok(not t_allowed(approve_invoices(array[:'b1'])), 'Whoever entered a bill cannot approve it in a stack either');
select t_ok(not t_allowed(enter_split_invoice('V-COASTAL', 'BK-5', current_date, 100, 0, 'Utilities', '[{"account":"SUP","amount":60},{"account":"LEGAL","amount":30}]')), 'Shares that do not add up are refused');
select enter_split_invoice('V-COASTAL', 'BK-5', current_date, 100, 0, 'Utilities', '[{"account":"SUP","amount":60},{"account":"LEGAL","amount":40}]') ->> 'id' as b5 \gset
select pg_temp.me(:'TESS');
select approve_invoices(array[:'b1', :'b2', :'b3', :'b4', :'b5']) as a \gset
select t_ok((:'a'::jsonb ->> 'done')::int = 4 and :'a'::jsonb #>> '{left,0,id}' = :'b4', 'Four are approved in one press; the one billed sales tax is left to look at');
select t_ok((select sum(l.debit) from journal_lines l join journal_entries e on e.id = l.entry where e.source = :'b5' and l.account = t_rec('account_code', 'LEGAL')) = 40, 'A split bill is booked to each of its accounts');
select pg_temp.me(:'RAY');
select create_payment_run() ->> 'id' as run \gset
select pg_temp.me(:'CFO');
select t_ok(t_allowed(release_payment_run(:'run')), 'The run is released');
select pg_temp.me(:'TESS');
select t_ok((select count(*) from payments where run = :'run') = 4 and (select count(distinct number) from payments where run = :'run') = 2, 'Four bills, two payments: one for each vendor');
select id as p1, number as n1, entry as e1 from payments where invoice = :'b1' \gset
select id as p2 from payments where invoice = :'b2' \gset
select t_ok((select paid_with = :'p1' and entry = :'e1' from payments where id = :'p2'), 'Bills on one check share its number and its entry');
select t_ok((select sum(debit) from journal_lines where entry = :'e1') = 325.25 and journal_unbalanced(:'e1') is null, 'The entry is for the whole check, so the bank line matches it');
select t_ok((check_for(:'p2') ->> 'amount')::numeric = 325.25 and jsonb_array_length(check_for(:'p1') -> 'lines') = 2 and check_for(:'p1') ->> 'amount_words' ilike '%three hundred%', 'The check is for the total, and its stub lists both bills');
select t_ok((select sum(amount) from ledger where source = :'b5' and kind = 'expense') = 100 and (select count(*) from ledger where source = :'b5' and kind = 'expense') = 2, 'The split bill is spent from both accounts in the budget');
select t_ok((select payments = 1 and total = 325.25 from vendor_payments_by_year(extract(year from current_date)::int) where vendor_key = 'V-LONESTAR'), 'The year''s worksheet counts one payment');
select void_payment(:'p2', 'Lost in the mail') as v \gset
select t_ok(t_allowed(:'v'::jsonb) and (select count(*) from payments where run = :'run' and status = 'Voided') = 2, 'Voiding either bill voids the check');
select t_ok((select count(*) from invoices where id in (:'b1', :'b2') and status = 'Ready to pay' and run is null) = 2, 'and both bills can be paid again');
select t_ok((select sum(l.debit - l.credit) from journal_lines l join journal_entries e on e.id = l.entry where e.id = :'e1' or e.reverses = :'e1') = 0 and (select count(*) from journal_entries where reverses = :'e1') = 1, 'with one reversing entry');
select void_payment((select id from payments where invoice = :'b5'), 'Wrong address') as v2 \gset
select t_ok(coalesce((select sum(amount) from ledger where account = t_rec('account_code', 'LEGAL') and source in (:'b5', (select id from payments where invoice = :'b5'))), 0) = 0, 'Voiding a split bill takes it back out of each account');
reset role;
update settings set value = 'false' where key = 'one_payment_per_vendor';
set role authenticated;
select pg_temp.me(:'RAY');
select create_payment_run() ->> 'id' as run2 \gset
select pg_temp.me(:'CFO');
select t_ok(t_allowed(release_payment_run(:'run2')), 'The voided bills go out again');
select t_ok((select count(distinct (coalesce(bank_account::text, ''), number)) from payments where run = :'run2') = (select count(*) from payments where run = :'run2'), 'With the setting off, every bill gets its own payment');

-- ===== bills that repeat =====
select pg_temp.me(:'TOM');
select t_ok(not t_allowed(save_repeating_bill('Copiers', 'V-COASTAL', 'Utilities', '[{"account":"SUP","amount":75},{"account":"LEGAL","amount":25}]', 31)), 'Someone outside Accounts Payable cannot set one up');
select pg_temp.me(:'ANA');
select t_ok(t_allowed(save_repeating_bill('Copiers', 'V-COASTAL', 'Utilities', '[{"account":"SUP","amount":75},{"account":"LEGAL","amount":25}]', 31)), 'Ana sets up a bill that comes every month, split two ways');
select repeating_bills_for() #>> '{bills,0,id}' as rb \gset
select t_ok((repeating_bills_for() #>> '{bills,0,due}')::boolean, 'It is due this month');
select t_ok((enter_repeating_bills((date_trunc('month', current_date) - interval '1 month')::date, jsonb_build_array(jsonb_build_object('id', :'rb'))) ->> 'done')::int = 1, 'Last month''s goes in');
select enter_repeating_bills(current_date, jsonb_build_array(jsonb_build_object('id', :'rb', 'amount', 120))) as rm \gset
select t_ok(:'rm'::jsonb #>> '{bills,0,status}' = 'Ready for approval', 'and this month''s, at a different amount');
select t_ok((select sum(amount) from invoice_accounts where invoice = :'rm'::jsonb #>> '{bills,0,id}') = 120 and (select max(amount) from invoice_accounts where invoice = :'rm'::jsonb #>> '{bills,0,id}') = 90, 'shared out in the usual proportions');
select t_ok(not t_allowed(enter_repeating_bills(current_date, jsonb_build_array(jsonb_build_object('id', :'rb')))) and not (repeating_bills_for() #>> '{bills,0,due}')::boolean, 'It cannot go in twice in one month');
select t_ok((enter_repeating_bills((date_trunc('month', current_date) - interval '2 month')::date, jsonb_build_array(jsonb_build_object('id', :'rb'))) #>> '{bills,0,status}') = 'Ready for approval', 'The same amount as another month is not called a duplicate');

-- ===== an account =====
select t_ok(account_page('SUP') ->> 'key' = 'SUP' and account_page('SUP') -> 'months' <> '[]', 'An account''s page has its budget and its months');
select pg_temp.me(:'TOM');
select t_ok(account_page('SUP') is null and repeating_bills_for() -> 'bills' = '[]', 'and is for the business office');

-- ===== next year =====
select save_next_year_request('August filters', 'maintenance', 'Something else', null, 'Local', 'V-COASTAL', 400) as ny \gset
select t_ok(t_allowed(:'ny'::jsonb) and (:'ny'::jsonb ->> 'year')::int = fiscal_year() + 1, 'Tom writes a request for next year');
select t_ok(not t_allowed(send_next_year_requests(array[:'ny'::jsonb ->> 'id'])), 'It cannot be sent before that year starts');
select pg_temp.me(:'ANA');
select t_ok(not t_allowed(remove_next_year_request(:'ny'::jsonb ->> 'id')), 'Someone else cannot remove it');
reset role;
update next_year_requests set fiscal_year = fiscal_year();
set role authenticated;
select pg_temp.me(:'TOM');
select t_ok((send_next_year_requests(array[:'ny'::jsonb ->> 'id']) ->> 'done')::int = 1, 'When the year opens, one press sends it');
select t_ok((select status = 'Sent' and requisition is not null from next_year_requests), 'through the usual checks');
