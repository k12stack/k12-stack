-- Core Legal & Governance Engine, phase 4: records disposition.
-- Ports the reference model's DestructionGates, AVDisposition and ElectronicDestruction scenarios.
\set ARCH '00000000-0000-0000-0000-000000000001'
\set SUPT '00000000-0000-0000-0000-000000000002'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TIA  '00000000-0000-0000-0000-000000000009'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- Synthetic documents. d1: old work order. d2: recent work order. d3: work order + damage report (3 years).
-- d4: routine correspondence (AV). d5: transitory info (AV, unconfigured). d6: board minutes (PERMANENT).
-- d7: grade book (compound period). d8: bus video (Schedule SD, not adopted). d9: unclassified. d10: old work order for the hold test.
insert into documents (id, title, kind, sha256, created_by) select
  ('d1000000-0000-0000-0000-0000000000' || lpad(n::text, 2, '0'))::uuid, 'Doc ' || n, 'file', repeat(to_hex(n), 64 / length(to_hex(n))), :'TOM'
  from generate_series(1, 10) n;

set role authenticated;
select set_config('request.jwt.claim.sub', :'SUPT', false);
select assign_legal_role('records_management_officer', :'DANA', 'Board minutes 2027-01-12 item 7');
select assign_legal_role('legal_counsel', :'MIKE', 'Engagement letter 2027-01');

-- The district adopts Schedule GR (not SD) and sets an AV rule for routine correspondence, through the approval lifecycle.
select set_config('request.jwt.claim.sub', :'COO', false);
select (propose_legal_change('records.schedule_gr.adopted', '"yes"', 'Board adopted Schedule GR', 'Board order 2027-02 item 4')) ->> 'id' as c1 \gset
select (propose_legal_change('records.av_interpretations',
  '{"GR1000-26c":{"interpretation":"fixed_period","period_years":1,"responsible_authority":"RMO","rationale":"No value after a year","departments":["All"],"approval_date":"2027-02-01","next_review_date":"2028-02-01"}}',
  'AV rule for routine correspondence', 'RMO decision 2027-02')) ->> 'id' as c2 \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select approve_legal_change(:'c1', 'records_management_officer');
select approve_legal_change(:'c2', 'records_management_officer');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select approve_legal_change(:'c1', 'legal_counsel');
select t_ok(legal_value('records.schedule_gr.adopted') = '"yes"', 'Schedule GR is adopted through approvals');

-- Classification
select set_config('request.jwt.claim.sub', :'TOM', false);
select classify_record('documents', 'd1000000-0000-0000-0000-000000000001', array['GR1075-19'], jsonb_build_object('created', current_date - 900));
select classify_record('documents', 'd1000000-0000-0000-0000-000000000002', array['GR1075-19'], jsonb_build_object('created', current_date - 100));
select classify_record('documents', 'd1000000-0000-0000-0000-000000000003', array['GR1075-19', 'GR1075-15'], jsonb_build_object('created', current_date - 900));
select classify_record('documents', 'd1000000-0000-0000-0000-000000000004', array['GR1000-26c'], jsonb_build_object('created', current_date - 400));
select classify_record('documents', 'd1000000-0000-0000-0000-000000000005', array['GR1000-50'], jsonb_build_object('created', current_date - 4000));
select classify_record('documents', 'd1000000-0000-0000-0000-000000000006', array['GR1000-03a'], jsonb_build_object('created', current_date - 9000));
select classify_record('documents', 'd1000000-0000-0000-0000-000000000007', array['SD3325-02'], jsonb_build_object('created', current_date - 4000));
select classify_record('documents', 'd1000000-0000-0000-0000-000000000008', array['SD3500-09b'], jsonb_build_object('created', current_date - 4000));
select classify_record('documents', 'd1000000-0000-0000-0000-000000000010', array['GR1075-19'], jsonb_build_object('created', current_date - 900));
select classify_record('documents', 'd1000000-0000-0000-0000-000000000011', array['GR1075-19']);  -- no trigger date (not a real doc either)
reset role;
select _record_copy('documents', 'd1000000-0000-0000-0000-000000000001', 'search_index', 'index');
select _record_copy('documents', 'd1000000-0000-0000-0000-000000000001', 'nightly_backup', 'backup');
set role authenticated;

-- ===== The gates (05-destruction-and-disposition.md) =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((disposition_gates('documents', 'd1000000-0000-0000-0000-000000000001') ->> 'eligible')::boolean,
  'A work order past its 2 years, in an adopted schedule, with no hold, is eligible');
select t_ok(not (disposition_gates('documents', 'd1000000-0000-0000-0000-000000000002') ->> 'eligible')::boolean, 'A recent work order is not yet expired');
select t_ok(disposition_gates('documents', 'd1000000-0000-0000-0000-000000000002') -> 'reasons' ->> 0 like '%retention runs until%', 'It says when retention ends');
select t_ok(not (disposition_gates('documents', 'd1000000-0000-0000-0000-000000000003') -> 'gates' ->> 'expired')::boolean,
  'A record with two series waits for the longer one (3-year damage report)');
select t_ok((disposition_gates('documents', 'd1000000-0000-0000-0000-000000000004') ->> 'eligible')::boolean,
  'A configured AV series past its district period is eligible');
select t_ok(disposition_gates('documents', 'd1000000-0000-0000-0000-000000000005') -> 'reasons' ->> 0 like '%UNCONFIGURED%',
  'An AV series without a district interpretation is UNCONFIGURED and blocked');
select t_ok(disposition_gates('documents', 'd1000000-0000-0000-0000-000000000006') -> 'reasons' ->> 0 like '%PERMANENT%', 'PERMANENT records are never eligible');
select t_ok(disposition_gates('documents', 'd1000000-0000-0000-0000-000000000007') -> 'reasons' @> '["\"1 year after entry of grades in the academic achievement or cumulative record.\" isn''t a simple period; a person must set the rule. No date is computed."]'
         or (disposition_gates('documents', 'd1000000-0000-0000-0000-000000000007') -> 'reasons')::text like '%isn''t a simple period%',
  'A compound period (grade books) needs a person; no date is computed');
select t_ok((disposition_gates('documents', 'd1000000-0000-0000-0000-000000000008') -> 'reasons')::text like '%Schedule SD isn''t recorded as adopted%',
  'Records in an unadopted schedule are blocked');
select t_ok(not (disposition_gates('documents', 'd1000000-0000-0000-0000-000000000009') -> 'gates' ->> 'classified')::boolean, 'Unclassified records are blocked');
select t_ok((disposition_gates('documents', 'd1000000-0000-0000-0000-000000000011') -> 'reasons')::text like '%date isn''t recorded%',
  'With no trigger date, no date is computed');
select t_ok((select count(*) from jsonb_array_elements(eligible_for_disposition())) = 3, 'The eligibility list finds the three eligible records');

-- ===== Requests =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(request_destruction('[{"table":"documents","id":"d1000000-0000-0000-0000-000000000001"}]', 'routine_administrative', 'Expired')),
  'The System Architect can''t request destruction');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(request_destruction('[{"table":"documents","id":"d1000000-0000-0000-0000-000000000006"}]', 'routine_administrative', 'Clean up')),
  'A request with no eligible records is refused');
select t_ok(not t_allowed(request_destruction('[{"table":"documents","id":"d1000000-0000-0000-0000-000000000001"}]', 'under_hold', 'x')),
  'Records under a hold have no routine disposition');
select request_destruction('[{"table":"documents","id":"d1000000-0000-0000-0000-000000000001"},
                             {"table":"documents","id":"d1000000-0000-0000-0000-000000000004"},
                             {"table":"documents","id":"d1000000-0000-0000-0000-000000000010"},
                             {"table":"documents","id":"d1000000-0000-0000-0000-000000000006"}]',
                           'routine_administrative', 'Expired maintenance records and routine correspondence') as req \gset
select t_ok((:'req'::jsonb ->> 'records')::int = 3, 'Eligible records go into the request');
select t_ok(jsonb_array_length(:'req'::jsonb -> 'refused') = 1, 'The permanent board minutes are refused, with reasons');
select (:'req'::jsonb ->> 'id') as r1 \gset
select t_ok((:'req'::jsonb -> 'approvals_needed') ?& array['records_management_officer', 'department_head'], 'It needs the RMO and a department head');

-- ===== Approvals =====
select t_ok(not t_allowed(approve_destruction(:'r1', 'records_management_officer')), 'No one approves their own request');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(approve_destruction(:'r1', 'records_management_officer')), 'The System Architect never approves');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(approve_destruction(:'r1', 'records_management_officer')), 'Counsel can''t sign as RMO');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(approve_destruction(:'r1', 'records_management_officer') ->> 'status' = 'pending_approval', 'The RMO signs; a department head is still needed');
select t_ok(not t_allowed(approve_destruction(:'r1', 'department_head')), 'The RMO can''t also sign as department head (dual approval)');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(execute_destruction(:'r1', 'cryptographic_erasure')), 'Nothing runs before approval');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(approve_destruction(:'r1', 'department_head') ->> 'status' = 'approved', 'The chief over the department signs and the request is approved');

-- ===== A hold placed after approval wins =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select place_hold('Warranty dispute', 'contract_dispute', '{"records":["documents:d1000000-0000-0000-0000-000000000010"]}', 'Vendor dispute over roof work');

-- ===== Execution =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(execute_destruction(:'r1', 'delete')), 'A plain delete is never secure destruction for confidential records');
select t_ok(not t_allowed(execute_destruction(:'r1', 'shred')), 'A paper method doesn''t fit electronic confidential records');
select execute_destruction(:'r1', 'cryptographic_erasure') as ex \gset
select t_ok((:'ex'::jsonb ->> 'destroyed')::int = 2, 'Two records are destroyed');
select t_ok((:'ex'::jsonb -> 'skipped' -> 0 ->> 'id') = 'd1000000-0000-0000-0000-000000000010', 'The record put under hold after approval is skipped');
select t_ok((:'ex'::jsonb ->> 'certificate_id') = 'DC-1', 'A destruction certificate id is issued');
select t_ok(not exists (select 1 from documents where id = 'd1000000-0000-0000-0000-000000000001'), 'The destroyed record is gone');
select t_ok(exists (select 1 from documents where id = 'd1000000-0000-0000-0000-000000000010'), 'The held record is still there');
select t_ok(not t_allowed(execute_destruction(:'r1', 'cryptographic_erasure')), 'A request runs once');

-- ===== The permanent log =====
select t_ok((select count(*) from disposition_log) = 2, 'Each destruction is logged');
select t_ok((select copies from disposition_log where record_id = 'd1000000-0000-0000-0000-000000000001') @> '[{"system":"nightly_backup","kind":"backup"}]',
  'The log lists every copy, including backups that age out');
select t_ok((select series from disposition_log where record_id = 'd1000000-0000-0000-0000-000000000001') = '["GR1075-19"]', 'The log keeps the series');
select t_ok((select jsonb_array_length(approvals) from disposition_log where record_id = 'd1000000-0000-0000-0000-000000000001') = 2, 'The log keeps both approvals');
select t_ok(not exists (select 1 from record_classifications where record_id = 'd1000000-0000-0000-0000-000000000001'), 'Classification of a destroyed record is cleared');
reset role;
do $$ begin
  begin
    update disposition_log set method = 'x';
    raise exception 'FAIL - the disposition log was changed';
  exception when raise_exception then
    if sqlerrm like '%permanent%' then raise notice 'ok - Disposition records can''t be changed, even by the database owner (GR1000-40b)'; else raise; end if;
  end;
  begin
    delete from disposition_log;
    raise exception 'FAIL - the disposition log was deleted';
  exception when raise_exception then
    if sqlerrm like '%permanent%' then raise notice 'ok - Disposition records can''t be deleted'; else raise; end if;
  end;
end $$;

-- ===== Trustees =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select count(*) from disposition_log) = 0, 'Trustees can''t read the disposition log');
select t_ok(jsonb_array_length(eligible_for_disposition()) = 0, 'Trustees get no eligibility list');
reset role;
