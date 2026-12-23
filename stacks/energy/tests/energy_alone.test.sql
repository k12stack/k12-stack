-- Energy Management by itself (0513): bills checked here and paid in another program.
\i stacks/tests/alone.sql
set role authenticated;
select pg_temp.district('energy');
select t_ok(pg_temp.loaded('utility_providers', '[{"name":"Gulf Power","commodities":"electricity","vendor_key":"V-0077 (their number)"}]') = 'Committed', 'A provider keeps the finance program''s vendor number as it is written');
select t_ok(pg_temp.loaded('utility_accounts', '[{"provider":"Gulf Power","account_number":"100045-2","commodity":"electricity","ledger_account":"199-51-6259"}]') = 'Committed', 'and an account its budget line');
select t_ok(pg_temp.loaded('utility_bills', '[{"account_number":"100045-2","period_start":"2026-09-01","period_end":"2026-09-30","amount":"1200.50","usage":"9000","invoice_number":"INV-1"},{"account_number":"100045-2","period_start":"2026-10-01","period_end":"2026-10-31","amount":"1250","usage":"9300","invoice_number":"INV-2"}]') = 'Committed', 'Two bills');
select b ->> 'id' as b1 from jsonb_array_elements(energy_bills_overview() -> 'bills') b where b ->> 'invoice_number' = 'INV-1' \gset
select t_ok((select (b ->> 'ready')::boolean and b ->> 'vendor_key' ~ 'V-0077' and b ->> 'ledger_account' = '199-51-6259' from jsonb_array_elements(energy_bills_overview() -> 'bills') b where b ->> 'invoice_number' = 'INV-1') and not (energy_bills_overview() ->> 'pays_here')::boolean, 'A bill is ready with no vendor record and no chart of accounts');
select pg_temp.in_('sam@smalltown-isd.example');
select t_ok((request_bill_payment(:'b1') ->> 'outside')::boolean, 'A Specialist sends it for payment');
select t_ok(pg_temp.no(request_bill_payment(:'b1')) = 'This bill was already sent for payment.', 'once');
reset role; select t_ok(not exists (select 1 from requisitions where org_id = (select id from organizations where slug = 'smalltown-isd')), 'and no requisition is made where nobody can open it'); set role authenticated;
select t_ok(pg_temp.loaded('utility_bill_payments', '[{"account_number":"100045-2","invoice_number":"INV-1","reference":"CK-9","paid_on":"2026-11-18","amount":"1200"}]') like 'The bill is for $1,200.50 and the payment is $1,200.00.%', 'A different amount is stopped');
select t_ok(pg_temp.said('utility_bill_payments', '[{"account_number":"100045-2","invoice_number":"INV-1","reference":"CK-9","paid_on":"2026-11-18"}]') = 'Bill 100045-2 is paid' and pg_temp.said('utility_bill_payments', '[{"account_number":"100045-2","period_end":"2026-09-30","reference":"CK-9"}]') ~ 'already marked paid', 'Finance''s file marks it paid, once');
select t_ok(pg_temp.loaded('utility_bill_payments', '[{"account_number":"100045-2","reference":"CK-9"}]') like 'Give the invoice number%', 'A row that names no bill says so');
select pg_temp.in_('mia@smalltown-isd.example');
select t_ok(t_allowed(save_meter('100045-2', 'M-1', 'kWh', '[]', null, 1, 60, 'file')), 'A meter');
select pg_temp.in_('cal@smalltown-isd.example');
select t_ok(pg_temp.loaded('meter_readings', '[{"meter_number":"M-1","read_at":"2026-11-04 14:00","value":"42.5"},{"meter_number":"M-1","read_at":"2026-11-04 15:00","value":"40"}]') = 'Committed', 'A Clerk loads readings for many meters');
select t_ok(pg_temp.no(record_bill_paid(:'b1', 'x')) is not null, 'but does not mark a bill paid');
