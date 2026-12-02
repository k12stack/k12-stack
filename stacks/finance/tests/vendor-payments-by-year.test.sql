-- BF-12 Payments to vendors by calendar year: the worksheet only (0119). No box, no threshold, no export.
-- Run: core/tests/run.sh stacks/finance/tests/vendor-payments-by-year.test.sql
--
-- Pia: Purchasing, Specialist. Paul: Purchasing, Manager. Tom: Maintenance, Clerk. Ana: Accounts Payable, Clerk.
-- Tess: Accounts Payable, Manager. Ray: Accounts Payable, Specialist. The CFO is the chief.
\set PIA  '00000000-0000-0000-0000-000000000015'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
select extract(year from current_date)::int as yr \gset
set role authenticated;

create function pg_temp.pay(p_vendor text, p_no text, p_amount numeric) returns text language plpgsql as $$
declare inv text; run text; r jsonb; begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000012', false);
  inv := (enter_invoice(p_vendor, p_no, current_date - 2, p_amount, 0, null, 'Legal services', 'LEGAL')) ->> 'id';
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000013', false);
  r := approve_invoice(inv);
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000014', false);
  run := (create_payment_run()) ->> 'id';
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', false);
  r := release_payment_run(run);
  if not (r ->> 'allowed')::boolean then raise exception 'release refused: %', r ->> 'reason'; end if;
  return inv;
end $$;

-- Lone Star is paid three times by check; one of those is voided. Coastal is paid by card.
select pg_temp.pay('V-LONESTAR', 'LS-1', 300) as i1 \gset
select pg_temp.pay('V-LONESTAR', 'LS-2', 450.25) as i2 \gset
select pg_temp.pay('V-LONESTAR', 'LS-3', 1000) as i3 \gset
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(set_vendor_payment_method('V-COASTAL', 'card', null)), 'Coastal is paid by card');
select pg_temp.pay('V-COASTAL', 'CH-1', 820) as i4 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(void_payment((select id from payments where invoice = :'i3'), 'Lost in the mail')), 'One Lone Star check is voided');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(t_allowed(save_vendor_compliance('V-LONESTAR', 'w9', 'On file', null, '4417', 'Corporation', null)), 'Lone Star''s W-9 is on file');

-- ===== The worksheet =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((select total from vendor_payments_by_year(:yr) where vendor_key = 'V-LONESTAR') = 750.25,
  'Lone Star''s total is its released payments in the calendar year, less the voided one');
select t_ok((select total from vendor_payments_by_year(:yr) where vendor_key = 'V-LONESTAR')
          = (select sum(amount) from payments p join records v on v.id = p.vendor where v.key = 'V-LONESTAR' and p.status = 'Issued' and extract(year from p.paid_on) = :yr),
  'and it ties to the issued payments');
select t_ok((select payments from vendor_payments_by_year(:yr) where vendor_key = 'V-LONESTAR') = 2, 'The voided payment is not counted');
select t_ok((select tax_classification || ' ' || tax_id_last4 from vendor_payments_by_year(:yr) where vendor_key = 'V-LONESTAR') = 'Corporation 4417',
  'Each vendor carries its tax classification and the last four of its tax id from the vendor file');
select t_ok((select card_total = 820 and flags like '%card%' from vendor_payments_by_year(:yr) where vendor_key = 'V-COASTAL'),
  'A vendor paid by card is listed and flagged, not dropped');
select t_ok((select flags like '%W-9%' from vendor_payments_by_year(:yr) where vendor_key = 'V-COASTAL'), 'A vendor with no W-9 on file is flagged');
select t_ok((select count(*) from vendor_payments_by_year(:yr - 1)) = 0, 'A year with no payments is empty');
select t_ok((select bool_and(basis like '%UNVERIFIED — LEGAL REVIEW REQUIRED%') from vendor_payments_by_year(:yr)),
  'Every row says the reporting rules behind it are unverified');

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from vendor_payments_by_year(:yr)) = 0, 'Someone outside finance sees nothing');
reset role;
