-- BF-24 Investments (0136). Source: the owner's PFIA specification (PFIA-SPEC), not the statute; the district's own
-- adopted policy is what is enforced, and it must be loaded first.
-- Run: core/tests/run.sh stacks/finance/tests/investments.test.sql
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(save_account_code('199-00-1120.00-999', 'Investments', '199', '00', '1120', '999', '99', '00')), 'A general fund investment account');
select t_ok(t_allowed(save_account_code('199-00-1110.00-999', 'Cash', '199', '00', '1110', '999', '99', '00')), 'the general fund''s cash');
select t_ok(t_allowed(save_account_code('199-00-5742.00-999', 'Interest earnings', '199', '00', '5742', '999', '99', '00')), 'and an earnings account');
select t_ok(t_allowed(save_account_code('599-00-1120.00-999', 'Debt service investments', '599', '00', '1120', '999', '99', '00')), 'Debt service investments');
select t_ok(t_allowed(save_account_code('599-00-1110.00-999', 'Debt service cash', '599', '00', '1110', '999', '99', '00')), 'and debt service cash');
select t_ok(t_allowed(save_account_code('599-00-5742.00-999', 'Debt service earnings', '599', '00', '5742', '999', '99', '00')), 'and debt service earnings');

-- ===== Nothing is invested until the district's policy is loaded =====
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(designate_investment_officer(:'RAY', 'MIN 2026-08-14 item 6', current_date - 100)), 'The CFO records the board''s designation of Ray');
select t_ok(t_allowed(designate_investment_officer(:'TESS', 'MIN 2026-08-14 item 6', current_date - 100, null, 5000000)), 'and of Tess, with a $5 million limit');
select t_ok(t_allowed(save_investment_counterparty('TEXPOOLX', 'Example local government pool', 'Investment pool', 'MIN 2026-08-14 item 7', current_date - 100, current_date + 265)),
  'An approved pool is recorded, without its acknowledgment yet');
select t_ok(t_allowed(save_investment_counterparty('BANKA', 'First Example Bank', 'Bank', 'MIN 2026-08-14 item 7', current_date - 100, current_date + 265)), 'and an approved bank');
select set_config('request.jwt.claim.sub', :'RAY', false);
select check_investment('Certificate of deposit', 'BANKA', 250000, current_date, current_date + 180) as c0 \gset
select t_ok((:'c0'::jsonb -> 0 ->> 'rule') = 'District policy loaded' and (:'c0'::jsonb -> 0 ->> 'severity') = 'BLOCK', 'With no policy loaded, the checks block');
select t_ok((record_investment('CD-001', 'Certificate of deposit', 'BANKA', '199-00-1120.00-999', 250000, current_date, current_date + 180) ->> 'reason') like '%District policy loaded%',
  'and nothing can be recorded');
select t_ok(not t_allowed(attest_investment_policy('2026', current_date - 120, 'MIN 2026-08-14 item 5', null, current_date + 245, array['Certificate of deposit'])), 'Only the CFO attests the policy');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(attest_investment_policy('2026', current_date - 120, 'MIN 2026-08-14 item 5', null, current_date + 245, array['Certificate of deposit'])), 'and only with the document uploaded');
select (file_document('Investment policy CDA(LOCAL) 2026', 'policy', repeat('c', 64), null, '[]'::jsonb) ->> 'id') as doc \gset
select t_ok(t_allowed(attest_investment_policy('2026', current_date - 120, 'MIN 2026-08-14 item 5', :'doc'::uuid, current_date + 245,
  array['Certificate of deposit', 'Local government investment pool'], 400)), 'The CFO uploads and attests the adopted policy');

-- ===== Pre-trade checks follow the district's policy =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((record_investment('CP-001', 'Commercial paper', 'BANKA', '199-00-1120.00-999', 100000, current_date, current_date + 90) ->> 'reason') like '%Instrument allowed by the district%',
  'An instrument the district''s policy does not allow is blocked, even if state law might');
select t_ok((record_investment('CD-002', 'Certificate of deposit', 'BANKA', '199-00-1120.00-999', 100000, current_date, current_date + 500) ->> 'reason') like '%Longest maturity%',
  'A maturity past the policy''s limit is blocked');
select t_ok((record_investment('POOL-1', 'Local government investment pool', 'TEXPOOLX', '599-00-1120.00-999', 100000, current_date, null) ->> 'reason') like '%acknowledg%',
  'A pool with no signed acknowledgment of the policy is blocked');
select t_ok((record_investment('CD-003', 'Certificate of deposit', 'NOBANK', '199-00-1120.00-999', 100000, current_date, current_date + 90) ->> 'reason') like '%Counterparty approved%',
  'A counterparty not on the district''s list is blocked');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((record_investment('CD-004', 'Certificate of deposit', 'BANKA', '199-00-1120.00-999', 6000000, current_date, current_date + 90) ->> 'reason') like '%Delegated limit%',
  'An amount over the officer''s delegated limit is blocked');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(record_investment('CD-005', 'Certificate of deposit', 'BANKA', '199-00-1120.00-999', 100, current_date, current_date + 90)), 'Someone who is not an investment officer cannot record');

select set_config('request.jwt.claim.sub', :'RAY', false);
select record_investment('CD-001', 'Certificate of deposit', 'BANKA', '199-00-1120.00-999', 250000, current_date - 30, current_date + 150, 0.0415, 'n/a') as r1 \gset
select :'r1'::jsonb ->> 'id' as inv1 \gset
select t_ok(t_allowed(:'r1'::jsonb) and exists (select 1 from jsonb_array_elements(:'r1'::jsonb -> 'findings') f where f ->> 'severity' = 'REVIEW'),
  'An allowed CD is recorded, with state-law eligibility left for a person to confirm');
select t_ok((approve_investment(:'inv1', true) ->> 'reason') like 'Whoever recorded an investment does not approve it%', 'The officer who recorded it cannot approve it');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(approve_investment(:'inv1', false)), 'The approver must confirm eligibility');
select t_ok(t_allowed(approve_investment(:'inv1', true)), 'Another officer approves it');

select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(save_investment_counterparty('TEXPOOLX', 'Example local government pool', 'Investment pool', 'MIN 2026-08-14 item 7', current_date - 100, current_date + 265, :'doc'::uuid)),
  'The pool''s signed acknowledgment is filed');
select set_config('request.jwt.claim.sub', :'TESS', false);
select record_investment('POOL-1', 'Local government investment pool', 'TEXPOOLX', '599-00-1120.00-999', 80000, current_date - 20) ->> 'id' as inv2 \gset
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(t_allowed(approve_investment(:'inv2', true)), 'A debt service pool position is approved');

-- ===== Interest posts to the right fund's cash; holdings tie to the ledger =====
select t_ok(not t_allowed(post_investment_interest(:'inv2', 300, current_date, '199-00-5742.00-999')), 'Earnings cannot post to another fund''s revenue');
select t_ok(t_allowed(post_investment_interest(:'inv2', 300, current_date, '599-00-5742.00-999')), 'Pool earnings post in debt service');
select t_ok(t_allowed(post_investment_interest(:'inv1', 860, current_date, '199-00-5742.00-999')), 'CD earnings post in the general fund');
reset role;
select t_ok((select sum(l.debit) from journal_lines l join journal_entries e on e.id = l.entry
              where e.source like :'inv2' || '-interest-%' and l.account = control_account('cash', '599')) = 300
        and not exists (select 1 from journal_lines l join journal_entries e on e.id = l.entry where e.source like :'inv2' || '-interest-%' and l.fund <> '599'),
  'Interest posts to the debt service fund''s cash, and only there');
select t_ok(not exists (select 1 from investments_tie() where difference <> 0) and (select held from investments_tie() where fund = '199') = 250000
        and (select held from investments_tie() where fund = '599') = 80000, 'Holdings tie to the ledger in each fund');
set role authenticated;

-- ===== The report: complete only when every officer has signed, then delivered =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select prepare_investment_report(current_date - 89, current_date) ->> 'id' as rep \gset
select t_ok((select snapshot ->> 'contents_basis' from investment_reports where id = :'rep') like '%UNVERIFIED%', 'The report says its required contents are unverified');
select t_ok(t_allowed(sign_investment_report(:'rep')), 'Ray signs');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(not t_allowed(deliver_investment_report(:'rep', current_date, current_date)), 'With one officer''s signature missing it cannot be delivered');
select t_ok(not t_allowed(sign_investment_report(:'rep')), 'Someone who is not an officer cannot sign');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((sign_investment_report(:'rep') ->> 'signatures_missing')::int = 0, 'Tess signs; every officer has signed');
select t_ok(not t_allowed(deliver_investment_report(:'rep', current_date, null)), 'Delivery needs both the board''s and the superintendent''s date');
select t_ok(t_allowed(deliver_investment_report(:'rep', current_date, current_date)), 'Delivered to the board and the superintendent');
reset role;
