-- BF-11 The vendor compliance file (0117).
-- Run: core/tests/run.sh stacks/procurement/tests/vendor-compliance.test.sql
--
-- Pia: Purchasing, Specialist. Paul: Purchasing, Manager. Tom: Maintenance, Clerk. Ana: Accounts Payable, Clerk.
-- Tess: Accounts Payable, Manager. Ray: Accounts Payable, Specialist. Dana approves requisitions. The CFO is the chief.
\set PIA  '00000000-0000-0000-0000-000000000015'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;
select set_config('request.jwt.claim.sub', :'PIA', false);
select id as coastal from records where kind = 'vendor' and key = 'V-COASTAL' \gset

-- ===== With no district requirement, nothing is a gap and nothing is held =====
select t_ok((select count(*) from vendor_compliance_gaps(:'coastal') where required) = 0,
  'With the district''s list empty, nothing is required of a vendor');
select t_ok((select count(*) from vendor_compliance where vendor = :'coastal' and status = 'On file') = 2,
  'The W-9 and conflict questionnaire the vendor record already said were on file are in the file');
select t_ok((select count(*) from vendor_compliance_gaps(:'coastal')) = 2
        and (select bool_and(sentence like '%not on file%') from vendor_compliance_gaps(:'coastal')),
  'The two items that are not on file are still listed, so a person can see them');
select t_ok((select bool_and(basis like '%§ 2252.908, checked%' or basis like '%§ 176.006, checked%') from vendor_compliance_gaps(:'coastal') where kind in ('conflict_disclosure', 'interested_parties')),
  'The legal items cite the section that was checked (0311, 0783)');

-- ===== Recording an item =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(save_vendor_compliance('V-COASTAL', 'w9', 'On file', null, '4417', 'Corporation', null)),
  'Someone outside Purchasing cannot record a vendor''s paperwork');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(save_vendor_compliance('V-COASTAL', 'w9', 'On file', null, '123456789', 'Corporation', null)),
  'A whole tax id is refused');
select t_ok((save_vendor_compliance('V-COASTAL', 'w9', 'On file', null, '123456789', 'Corporation', null)) ->> 'reason' like '%sealed tax ID form%',
  'and the reason says it is deliberate');
reset role;
select t_ok((select tax_id_last4 from vendor_compliance where vendor = :'coastal' and kind = 'w9') is null, 'and nothing was saved');
do $$ begin
  begin
    insert into vendor_compliance (org_id, vendor, kind, status, tax_id_last4)
      select org_id, id, 'w9', 'On file', '12-3456789' from records where key = 'V-COASTAL' and kind = 'vendor';
    raise exception 'saved';
  exception when check_violation then raise notice 'ok - A whole tax id is refused at the table, whoever writes it';
  end;
end $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not t_allowed(save_vendor_compliance('V-COASTAL', 'w8', 'On file', null, null, null, null)), 'An item the file does not know is refused');
select t_ok(t_allowed(save_vendor_compliance('V-COASTAL', 'w9', 'On file', null, '4417', 'Corporation', 'Signed 2026')), 'A Specialist records a W-9, with the last four of the tax id');
select t_ok((select w9_on_file from vendor_profiles where vendor = :'coastal'), 'and the vendor''s profile shows the W-9 on file, so nothing else keeps its own copy');
select t_ok((select verified_by from vendor_compliance where vendor = :'coastal' and kind = 'w9') is null, 'It is on file but nobody has verified it yet');
select t_ok(not t_allowed(verify_vendor_compliance('V-COASTAL', 'w9')), 'Whoever recorded it cannot verify it');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_allowed(verify_vendor_compliance('V-COASTAL', 'w9')), 'Someone else in Purchasing verifies it');

-- ===== The district's list, and expiry =====
reset role;
update settings set value = '["w9", "insurance"]' where key = 'vendor_compliance_required';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok((select count(*) from vendor_compliance_gaps(:'coastal') where required) = 1
        and (select kind from vendor_compliance_gaps(:'coastal') where required) = 'insurance',
  'With W-9 and insurance required, the missing insurance certificate is the one gap');
select t_ok(t_allowed(save_vendor_compliance('V-COASTAL', 'insurance', 'On file', current_date - 1, null, null, 'General liability')), 'An insurance certificate that expired yesterday is recorded');
select t_ok((select state from vendor_compliance_gaps(:'coastal') where kind = 'insurance') = 'expired'
        and (select sentence from vendor_compliance_gaps(:'coastal') where kind = 'insurance') like '%expired%',
  'An expired certificate counts as missing from its expiry date, and says it expired');
select t_ok(t_allowed(save_vendor_compliance('V-COASTAL', 'insurance', 'On file', current_date + 30, null, null, 'Renewed')), 'A current one is recorded');
select t_ok((select count(*) from vendor_compliance_gaps(:'coastal') where required) = 0, 'and Coastal has no gaps');

-- ===== A gap holds a payment only if the district says so =====
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'LS-8801', current_date - 2, 90, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as inv \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select approve_invoice(:'inv') ->> 'status' as st;
select set_config('request.jwt.claim.sub', :'RAY', false);
select (create_payment_run()) ->> 'id' as run \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((select count(*) from vendor_compliance_gaps((select id from records where kind = 'vendor' and key = 'V-LONESTAR')) where required) = 1,
  'Lone Star has one gap: no insurance certificate');
select t_ok(jsonb_array_length((payment_run_compliance(:'run')) -> 'vendors') = 1, 'The run''s release decision can list the vendor with gaps');
reset role;
update settings set value = 'true' where key = 'vendor_compliance_holds_payment';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select release_payment_run(:'run') as held \gset
select t_ok(not t_allowed(:'held'::jsonb) and (:'held'::jsonb ->> 'reason') like '%Lone Star%', 'With the hold on, the run is not released, and the reason names the vendor');
reset role;
update settings set value = 'false' where key = 'vendor_compliance_holds_payment';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(release_payment_run(:'run')), 'With it off, the same run is released: a gap is shown, not enforced');

-- ===== Who can see the file =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from vendor_compliance) = 0, 'Someone outside Purchasing and finance sees no vendor paperwork');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((select count(*) from vendor_compliance where vendor = :'coastal') = 3, 'Accounts Payable sees it, because it pays the vendors');
select t_ok(exists (select 1 from import_kinds where kind = 'vendor_compliance'), 'Vendor paperwork is a bulk import kind');
reset role;
