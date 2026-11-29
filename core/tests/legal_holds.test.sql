-- Core Legal & Governance Engine, phase 3: classification, lineage and legal holds.
-- Ports the reference model's LegalHolds scenarios (docs/knowledge-base/legal-governance/reference-model).
\set ARCH '00000000-0000-0000-0000-000000000001'
\set SUPT '00000000-0000-0000-0000-000000000002'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TIA  '00000000-0000-0000-0000-000000000009'

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
-- Synthetic records to hold: three documents and a vendor
insert into documents (id, title, kind, sha256, created_by, created_at) values
  ('d0000000-0000-0000-0000-000000000001', 'Roof leak work order photos', 'photo', repeat('a', 64), :'DANA', '2029-03-02'),
  ('d0000000-0000-0000-0000-000000000002', 'Bus 14 incident report', 'report', repeat('b', 64), :'TOM', '2029-05-10'),
  ('d0000000-0000-0000-0000-000000000003', 'Old flyer', 'flyer', repeat('c', 64), :'TOM', '2026-01-10');
insert into records (id, kind, key, name) values ('e0000000-0000-0000-0000-000000000001', 'vendor', 'V-900', 'Acme Roofing');

set role authenticated;
select set_config('request.jwt.claim.sub', :'SUPT', false);
select assign_legal_role('legal_counsel', :'MIKE', 'Engagement letter 2027-01');
select assign_legal_role('records_management_officer', :'DANA', 'Board minutes 2027-01-12 item 7');

-- ===== Classification =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(classify_record('documents', 'd0000000-0000-0000-0000-000000000001', array['GR1075-19', 'GR1075-15'], '{"created":"2029-03-02"}')),
  'A custodian classifies one record under two series (work order and damage report)');
select t_ok((select count(*) from record_classifications where record_id = 'd0000000-0000-0000-0000-000000000001') = 2, 'Both classifications are kept');
select t_ok(not t_allowed(classify_record('documents', 'd0000000-0000-0000-0000-000000000002', array['XX9999-99'])), 'Unknown series are refused');
select t_ok(not t_allowed(classify_record('documents', 'd0000000-0000-0000-0000-000000000002', array['SD3275-01'])), 'Group headings can''t be used as a series');
select t_ok(t_allowed(classify_record('documents', 'd0000000-0000-0000-0000-000000000002', array['SD3500-09b'], '{"created":"2029-05-10"}')),
  'The bus incident is classified as incident video records');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(not t_allowed(classify_record('documents', 'd0000000-0000-0000-0000-000000000003', array['GR1000-37'])), 'Trustees don''t classify records');

-- ===== Placing holds =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(place_hold('Roof claim', 'insurance_claim', '{"series":["GR1075-15"]}', 'Claim filed')),
  'Ordinary staff can''t place holds');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(place_hold('Roof claim', 'insurance_claim', '{"series":["GR1075-15"]}', 'Claim filed')),
  'The System Architect can''t place holds');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(place_hold('Roof claim', 'insurance_claim', '{"colors":["red"]}', 'Claim filed')), 'Unknown scope dimensions are refused');
select t_ok(not t_allowed(place_hold('Roof claim', 'made_up_trigger', '{"series":["GR1075-15"]}', 'Claim filed')), 'The trigger must be one the district lists');
select (place_hold('Roof claim', 'insurance_claim', '{"series":["GR1075-15"]}', 'Insurance claim filed for roof damage',
                   null, array[:'DANA'::uuid, :'TOM'::uuid])) ->> 'id' as h1 \gset
select t_ok(:'h1' <> '', 'Counsel places a hold on property damage reports');
select (place_hold('Bus 14 lawsuit', 'filed_litigation', '{"departments":["transportation"],"date_from":"2029-01-01","date_to":"2029-12-31","tables":["documents"]}',
                   'Lawsuit filed over the Bus 14 incident')) ->> 'id' as h2 \gset
select t_ok(:'h2' <> '', 'Counsel places a litigation hold scoped by table and dates');

-- ===== What a hold covers =====
select t_ok(jsonb_array_length(record_holds('documents', 'd0000000-0000-0000-0000-000000000001')) = 1, 'The roof photos are under the claim hold');
select t_ok(jsonb_array_length(record_holds('documents', 'd0000000-0000-0000-0000-000000000003')) = 0, 'An unrelated old flyer isn''t held');
select t_ok(jsonb_array_length(record_holds('documents', 'd0000000-0000-0000-0000-000000000002')) = 0,
  'Every listed dimension must match: the bus report has no transportation department on the row, so the lawsuit hold doesn''t reach it yet');
select t_ok(t_allowed(extend_hold_scope(:'h2', '{"records":["documents:d0000000-0000-0000-0000-000000000002"]}')), 'Counsel adds the bus report to the lawsuit hold by name');
select t_ok(jsonb_array_length(record_holds('documents', 'd0000000-0000-0000-0000-000000000002')) = 1, 'Records named one by one are always covered');

-- ===== Holds block deletion at the database =====
reset role;
do $$ begin
  begin
    delete from documents where id = 'd0000000-0000-0000-0000-000000000001';
    raise exception 'FAIL - a held record was deleted';
  exception when raise_exception then
    if sqlerrm like '%legal hold%' then raise notice 'ok - A held record can''t be deleted, even by the database owner';
    else raise; end if;
  end;
end $$;
delete from documents where id = 'd0000000-0000-0000-0000-000000000003';
select t_ok(not exists (select 1 from documents where id = 'd0000000-0000-0000-0000-000000000003'), 'Unrelated records delete normally');
update documents set title = 'Roof leak photos (renamed)' where id = 'd0000000-0000-0000-0000-000000000001';
select t_ok((select title from documents where id = 'd0000000-0000-0000-0000-000000000001') like '%renamed%', 'Holds don''t block ordinary work on the record');

-- ===== Public information requests are held automatically =====
insert into tasks (id, kind, title, requestor, created_by) values
  ('f0000000-0000-0000-0000-000000000001', 'public_information', 'Roofing contracts 2028-2029', 'Local reporter', :'SUPT');
select t_ok(exists (select 1 from legal_holds where source_task = 'f0000000-0000-0000-0000-000000000001' and matter_type = 'public_information_request'),
  'A PIA request opens a hold at once (LGC §202.002(b))');
select t_ok((select responsible_contact from legal_holds where source_task = 'f0000000-0000-0000-0000-000000000001') = :'MIKE'::uuid,
  'District counsel is the hold contact');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(hold_pia_records('f0000000-0000-0000-0000-000000000001', 'records', array['e0000000-0000-0000-0000-000000000001'])),
  'Staff add responsive records to the request''s hold');
reset role;
do $$ begin
  begin
    delete from records where id = 'e0000000-0000-0000-0000-000000000001';
    raise exception 'FAIL - a record subject to a PIA request was deleted';
  exception when raise_exception then
    if sqlerrm like '%legal hold%' then raise notice 'ok - Records responsive to a PIA request can''t be deleted';
    else raise; end if;
  end;
end $$;
do $$ begin
  begin
    delete from tasks where id = 'f0000000-0000-0000-0000-000000000001';
    raise exception 'FAIL - the PIA request itself was deleted';
  exception when raise_exception then raise notice 'ok - The request itself can''t be deleted while held';
  end;
end $$;

-- ===== Acknowledgment =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(t_allowed(acknowledge_hold(:'h1')), 'A custodian acknowledges a hold notice');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(not t_allowed(acknowledge_hold(:'h1')), 'Someone without a notice can''t acknowledge it');

-- ===== Impact preview now counts records =====
select t_ok((legal_impact_preview('records.local_extensions', '{"GR1075-15":{"extra_years":2,"authority":"RMO"}}') -> 'affected_records' ->> 'count')::int = 1,
  'The preview counts the classified records a change reaches');
select t_ok((legal_impact_preview('records.local_extensions', '{"GR1075-15":{"extra_years":2,"authority":"RMO"}}') -> 'affected_records' ->> 'under_active_hold')::int = 1,
  'The preview shows how many of them are under hold');

-- ===== Release =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(release_hold(:'h1', 'done')), 'The System Architect never releases holds');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(not t_allowed(release_hold(:'h1', 'done')), 'The RMO can''t release unless the district lists the role');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(release_hold(:'h1', '')), 'A release needs a reason');
select release_hold(:'h1', 'Claim settled 2030-01-15') as rel \gset
select t_ok((:'rel'::jsonb ->> 'allowed')::boolean, 'Counsel releases the claim hold');
select t_ok(jsonb_array_length(:'rel'::jsonb -> 'destroyed') = 0, 'Releasing destroys nothing');
select t_ok(:'rel'::jsonb -> 'recalculate' @> '[{"table":"documents","id":"d0000000-0000-0000-0000-000000000001"}]',
  'Released records go back to retention review');
reset role;
delete from documents where id = 'd0000000-0000-0000-0000-000000000001';
select t_ok(not exists (select 1 from documents where id = 'd0000000-0000-0000-0000-000000000001'), 'After release the record can be deleted again (phase 4 adds the approval gates)');

-- ===== Overlapping holds =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select (place_hold('Bus 14 insurance', 'insurance_claim', '{"series":["SD3500-09b"]}', 'Insurer requested footage')) ->> 'id' as h3 \gset
select release_hold(:'h2', 'Lawsuit dismissed');
reset role;
do $$ begin
  begin
    delete from documents where id = 'd0000000-0000-0000-0000-000000000002';
    raise exception 'FAIL - a record still held by another hold was deleted';
  exception when raise_exception then raise notice 'ok - Releasing one hold leaves records held by another';
  end;
end $$;

-- ===== A district with active holds can't be deleted =====
do $$ begin
  begin
    delete from organizations where id = 'a0000000-0000-0000-0000-000000000001';
    raise exception 'FAIL - a district with active holds was deleted';
  exception when raise_exception then
    if sqlerrm like '%active legal holds%' then raise notice 'ok - A district with active holds can''t be deleted';
    else raise; end if;
  end;
end $$;

-- ===== Reading =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select count(*) from legal_holds) = 0, 'Trustees can''t see legal holds');
select t_ok(jsonb_array_length(record_holds('documents', 'd0000000-0000-0000-0000-000000000002')) = 0, 'Trustees get nothing from record_holds');
reset role;
