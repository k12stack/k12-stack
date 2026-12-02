-- BF-10a Vendor bank details: entered by one person, verified by another, and a change holds payment (0118).
-- Run: core/tests/run.sh stacks/procurement/tests/vendor-bank.test.sql
--
-- Pia: Purchasing, Specialist (she created the fixture's vendors). Paul: Purchasing, Manager. Tom: Maintenance, Clerk.
-- Ana: Accounts Payable, Clerk. Tess: Accounts Payable, Manager. Ray: Accounts Payable, Specialist. The CFO is the chief.
\set PIA  '00000000-0000-0000-0000-000000000015'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;

create function pg_temp.run_for(p_vendor text, p_no text, p_amount numeric) returns text language plpgsql as $$
declare inv text; begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000012', false);
  inv := (enter_invoice(p_vendor, p_no, current_date - 2, p_amount, 0, null, 'Legal services', 'LEGAL')) ->> 'id';
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000013', false);
  perform approve_invoice(inv);
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000014', false);
  return (create_payment_run()) ->> 'id';
end $$;

select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(set_vendor_payment_method('V-COASTAL', 'ach', null)), 'Coastal is to be paid by ACH');

-- ===== An ACH vendor with no verified bank details is not paid =====
select pg_temp.run_for('V-COASTAL', 'CH-5001', 120) as run1 \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select release_payment_run(:'run1') as r1 \gset
select t_ok(not t_allowed(:'r1'::jsonb) and (:'r1'::jsonb ->> 'reason') like '%Coastal%' and (:'r1'::jsonb ->> 'reason') like '%bank details%',
  'A run paying an ACH vendor with no verified bank details is not released, and the reason names the vendor');

-- ===== Entering =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(enter_vendor_bank_details('V-COASTAL', 'Gulf Coast State Bank', 'checking', '7731', null)),
  'Someone outside Purchasing cannot enter a vendor''s bank details');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(enter_vendor_bank_details('V-COASTAL', 'Gulf Coast State Bank', 'checking', '000123456789', null)),
  'A whole account number is refused');
select t_ok((enter_vendor_bank_details('V-COASTAL', 'Gulf Coast State Bank', 'checking', '000123456789', null)) ->> 'reason' like '%deliberately not stored%',
  'and the reason says it is deliberate');
reset role;
do $$ begin
  begin
    insert into vendor_bank_details (org_id, vendor, bank_name, account_type, last4)
      select org_id, id, 'X', 'checking', '123456789' from records where kind = 'vendor' and key = 'V-COASTAL';
    raise exception 'saved';
  exception when check_violation then raise notice 'ok - A whole account number is refused at the table, whoever writes it';
  end;
  begin
    insert into vendor_bank_details (org_id, vendor, bank_name, account_type, last4, note)
      select org_id, id, 'X', 'checking', '1234', 'routing 111000025 account 000123456789' from records where kind = 'vendor' and key = 'V-COASTAL';
    raise exception 'saved';
  exception when check_violation then raise notice 'ok - and so is one written into the note';
  end;
end $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'PIA', false);
select enter_vendor_bank_details('V-COASTAL', 'Gulf Coast State Bank', 'checking', '7731', 'From the vendor''s letterhead form') as e1 \gset
select t_ok(t_allowed(:'e1'::jsonb), 'A Specialist in Purchasing enters Coastal''s bank details, last four only');
select t_ok((select payment_hold from vendor_profiles vp join records v on v.id = vp.vendor where v.key = 'V-COASTAL') like 'Bank details changed and not yet verified by a second person%',
  'Coastal is on payment hold until a second person verifies them');
select t_ok(exists (select 1 from events where name = 'procurement.vendor.bank_changed'), 'The change is announced');

-- ===== Verifying =====
select t_ok(not t_allowed(verify_vendor_bank_details('V-COASTAL', 'Called the number on file')), 'Whoever entered them cannot verify them');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(verify_vendor_bank_details('V-COASTAL', ' ')), 'Verifying says how the vendor confirmed them');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(verify_vendor_bank_details('V-COASTAL', 'Called the number on file')), 'Someone outside Purchasing cannot verify them');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_allowed(verify_vendor_bank_details('V-COASTAL', 'Called 281-555-0140, the number in the vendor file, and spoke to their controller')),
  'The Purchasing Manager, who neither entered them nor created the vendor, verifies them');
select t_ok((select payment_hold from vendor_profiles vp join records v on v.id = vp.vendor where v.key = 'V-COASTAL') is null, 'The hold comes off');
select set_config('request.jwt.claim.sub', :'CFO', false);
select release_payment_run(:'run1') as r2 \gset
select t_ok(t_allowed(:'r2'::jsonb), 'The run is released');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select vendor_bank_detail from payments where run = :'run1') = (select id from vendor_bank_details where status = 'Verified'),
  'The payment records which verified bank details it went to');

-- ===== Whoever created the vendor cannot verify its bank details =====
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_allowed(save_vendor('V-NEWCO', 'New Co Services', true, true, 'Quote')), 'The Purchasing Manager adds a vendor');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(t_allowed(enter_vendor_bank_details('V-NEWCO', 'First Bank', 'checking', '2210', null)), 'A Specialist enters its bank details');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(verify_vendor_bank_details('V-NEWCO', 'Called them')), 'The person who created the vendor cannot verify its bank details');

-- ===== Details changed between building a run and releasing it =====
select pg_temp.run_for('V-COASTAL', 'CH-5002', 80) as run2 \gset
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(t_allowed(enter_vendor_bank_details('V-COASTAL', 'Other Bank', 'checking', '9902', 'Vendor emailed new details')), 'Coastal''s bank details are changed after the run was built');
select t_ok((select count(*) from vendor_bank_details v join records r on r.id = v.vendor where r.key = 'V-COASTAL' and v.status = 'Superseded') = 1,
  'The old details are kept, marked superseded');
select set_config('request.jwt.claim.sub', :'CFO', false);
select release_payment_run(:'run2') as r3 \gset
select t_ok(not t_allowed(:'r3'::jsonb) and (:'r3'::jsonb ->> 'reason') like '%Coastal%' and (:'r3'::jsonb ->> 'reason') like '%not yet verified%',
  'The release is stopped, and the refusal names the vendor');
select t_ok((select status from payment_runs where id = :'run2') = 'Draft', 'The run is still a draft');

-- ===== A check vendor is not held by having no bank details =====
select pg_temp.run_for('V-LONESTAR', 'LS-5003', 40) as run3 \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
reset role;
update invoices set status = 'Ready to pay', run = null where run = :'run2';
delete from payment_runs where id = :'run2';
update payment_runs set total = (select sum(pay_amount) from invoices where run = :'run3') where id = :'run3';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run3')), 'A vendor paid by check needs no bank details');

-- ===== Who can see them =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from vendor_bank_details) = 0, 'Someone outside Purchasing and finance sees no bank details');
reset role;

-- ===== A printable check =====
select t_ok(amount_in_words(1234.5) = 'One thousand two hundred thirty-four and 50/100 dollars', 'An amount is written out in words, cents as a fraction');
select t_ok(amount_in_words(0.07) = 'Zero and 07/100 dollars' and amount_in_words(2000000) = 'Two million and 00/100 dollars'
        and amount_in_words(115.999) = 'One hundred sixteen and 00/100 dollars', 'Small, round and rounding-up amounts read correctly');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select id as chk from payments where run = :'run3' \gset
select check_for(:'chk') as c \gset
select t_ok((:'c'::jsonb ->> 'amount_words') = 'Forty and 00/100 dollars' and (:'c'::jsonb ->> 'memo') like 'Invoice LS-5003%'
        and (:'c'::jsonb ->> 'payee') is not null and not (:'c'::jsonb ? 'routing'), 'A check carries payee, amount in words, and the invoice it pays, and no routing number');
select t_ok(check_for((select id from payments where run = :'run1')) is null, 'An ACH payment has no check to print');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(check_for(:'chk') is null, 'Someone outside finance cannot print one');
reset role;
