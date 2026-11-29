-- Core Legal & Governance Engine, phase 6: personal devices and AI governance.
-- Ports the reference model's PersonalDevices and AIRestrictions scenarios.
\set SUPT '00000000-0000-0000-0000-000000000002'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TIA  '00000000-0000-0000-0000-000000000009'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into hr_employees (person, hire_date) values (:'TOM', '2020-08-01');

set role authenticated;
select set_config('request.jwt.claim.sub', :'SUPT', false);
select assign_legal_role('records_management_officer', :'DANA', 'Board minutes 2027-01-12 item 7');
select assign_legal_role('legal_counsel', :'MIKE', 'Engagement letter 2027-01');

-- ===== AI vendor terms =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(record_ai_vendor('District Llama', 'n/a', true, true, false, 'us')), 'Ordinary staff can''t record AI vendor terms');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(t_allowed(record_ai_vendor('District Llama', 'Runs on the district server', true, true, false, 'us')), 'A chief records a district-hosted model');
select t_ok(t_allowed(record_ai_vendor('Approved Vendor', 'DPA 2027-03', false, true, false, 'us')), 'A chief records an external vendor with zero retention');
select t_ok(t_allowed(record_ai_vendor('CloudAI', null, false, false, true, 'non_us')), 'A chief records a vendor with weak terms');
select t_ok(not t_allowed(record_ai_vendor('X', null, false, false, true, 'mars')), 'Residency must be us, non_us or unknown');

select t_ok(not t_allowed(ai_check('District Llama', 'llama', 'drafting', 'draft', '{}')), 'No vendor is approved until the district approves it');

-- The district approves vendors through the legal configuration lifecycle
select (propose_legal_change('ai.approved_vendors', '["District Llama","Approved Vendor","CloudAI"]', 'Approve AI vendors', 'CTO memo 2027-03')) ->> 'id' as c1 \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select approve_legal_change(:'c1', 'records_management_officer');
select t_ok(legal_value('ai.approved_vendors') ? 'District Llama', 'The approved vendor list is in effect');

-- ===== AI restrictions =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(ai_check('District Llama', 'llama', 'drafting', 'draft', '{}')), 'Drafting with an approved, district-hosted model is allowed');
select t_ok(not t_allowed(ai_check('District Llama', 'llama', 'drafting', 'authorize_destruction', '{}')), 'AI can never authorize destruction');
select t_ok(not t_allowed(ai_check('District Llama', 'llama', 'drafting', 'release_hold', '{}')), 'AI can never release a hold');
select t_ok(not t_allowed(ai_check('District Llama', 'llama', 'drafting', 'alter_parent_access', '{}')), 'AI can never change parent access');
select t_ok(not t_allowed(ai_check('District Llama', 'llama', 'drafting', 'interpret_court_order', '{}')), 'AI never interprets court orders');
select t_ok(not t_allowed(ai_check('District Llama', 'llama', 'drafting', 'draft', '{special_education}')), 'Special education data never goes to AI');
select t_ok(not t_allowed(ai_check('Approved Vendor', 'm1', 'drafting', 'draft', '{student_pii}')), 'Student information doesn''t go to an outside vendor');
select t_ok(t_allowed(ai_check('District Llama', 'llama', 'drafting', 'draft', '{student_pii}')), 'Student information may go to the district-hosted model');
select ai_check('CloudAI', 'c1', 'drafting', 'draft', '{employee_pii}') as weak \gset
select t_ok(not (:'weak'::jsonb ->> 'allowed')::boolean, 'A vendor that trains on data, keeps it and stores it abroad is refused for district data');
select t_ok(jsonb_array_length(:'weak'::jsonb -> 'reasons') = 3, 'Each contract problem is named (training, retention, residency)');
select t_ok(not t_allowed(ai_check('District Llama', 'llama', 'grading_students', 'draft', '{}')), 'Uses the district hasn''t approved are refused');
select t_ok(not t_allowed(ai_check('Unknown AI', 'x', 'drafting', 'draft', '{}')), 'Unknown vendors are refused');
select t_ok((select count(*) from ai_use_log where outcome = 'Denied') >= 9 and (select count(*) from ai_use_log where outcome = 'Allowed') >= 2,
  'Every AI check is logged, allowed or denied');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(not t_allowed(ai_check('District Llama', 'llama', 'drafting', 'draft', '{}')), 'Trustees don''t run district AI');

-- ===== AI recommendations must cite =====
select t_ok(cardinality(validate_ai_recommendation('{"text":"GR1000-26c applies"}')) = 4, 'An uncited recommendation is missing four things');
select t_ok(cardinality(validate_ai_recommendation('{"rule_ids":["R-TX-REC-014"],"source_citations":["13 TAC §7.131"],"confidence":"medium","verified_or_interpretation":"interpretation"}')) = 0,
  'A cited recommendation passes');

-- ===== Classifying AI interactions (a person decides) =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select id as log1 from ai_use_log where person_id = :'TOM' and outcome = 'Allowed' order by at limit 1 \gset
select t_ok(not t_allowed(classify_ai_interaction(:'log1', true, '', '{GR1000-26b}')), 'Classification needs a reason');
select t_ok(not t_allowed(classify_ai_interaction(:'log1', true, 'Drafted a letter to a vendor that was sent')), 'A record needs a series');
select t_ok(t_allowed(classify_ai_interaction(:'log1', true, 'Drafted a letter to a vendor that was sent', '{GR1000-26b}')), 'The user classifies their AI draft as correspondence');
select t_ok((select record_status from ai_use_log where id = :'log1') = 'record', 'It is now a record');
select t_ok(exists (select 1 from record_classifications where table_name = 'ai_use_log' and record_id = :'log1'), 'With a retention series');
select t_ok((select count(*) from ai_use_log where record_status = 'unclassified') > 0, 'Unclassified AI interactions stay unclassified (and kept) until a person decides');

-- ===== Personal devices and accounts =====
select report_device_record('personal_email', 'Parent emailed my Gmail about a grade; I replied', true, true) as rep \gset
select t_ok((:'rep'::jsonb ->> 'is_record')::boolean and (:'rep'::jsonb ->> 'must_preserve')::boolean, 'Official business in personal Gmail is a record that must be kept');
select t_ok((:'rep'::jsonb ->> 'prohibited_practice')::boolean, 'Using personal email was a prohibited practice');
select t_ok((:'rep'::jsonb ->> 'security_or_privacy_issue')::boolean, 'With student information in it, it is also a privacy issue');
select t_ok((:'rep'::jsonb ->> 'transfer_required')::boolean, 'It must be transferred to the district (Gov''t Code §552.004(b))');
select (:'rep'::jsonb ->> 'id') as rep1 \gset
select t_ok(not (report_device_record('personal_device', 'Photos from my vacation', false) ->> 'is_record')::boolean, 'Personal content isn''t a record');
select t_ok((report_device_record('personal_ai', 'Asked a personal chatbot to draft a staff memo', true) ->> 'prohibited_practice')::boolean,
  'Personal AI accounts aren''t approved district tools');
reset role;
insert into documents (id, title, kind, sha256, created_by) values ('d2000000-0000-0000-0000-000000000001', 'Forwarded parent email', 'email', repeat('f', 64), :'TOM');
set role authenticated;
select t_ok(t_allowed(record_device_transfer(:'rep1', 'd2000000-0000-0000-0000-000000000001')), 'The transfer is recorded');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(not t_allowed(record_device_transfer(:'rep1', 'd2000000-0000-0000-0000-000000000001')), 'Only the reporter records their own transfer');

-- ===== Departure =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select place_hold('Grade dispute', 'complaint_grievance', jsonb_build_object('custodians', jsonb_build_array(:'TOM')), 'Parent grievance over grades');
reset role;
update hr_employees set status = 'Terminated', last_day = current_date where person = :'TOM';
select t_ok(exists (select 1 from departure_checklists where person_id = :'TOM'), 'Separation starts a departure checklist');
select t_ok((select jsonb_array_length(holds) from departure_checklists where person_id = :'TOM') = 1, 'The checklist shows the holds naming this person');
select t_ok((select items -> 3 ->> 'done' from departure_checklists where person_id = :'TOM') = 'false', 'Closing accounts waits for the hold check');
do $$ begin
  begin
    delete from hr_employees where person = '00000000-0000-0000-0000-000000000011';
    raise exception 'FAIL - an employee under hold was deleted';
  exception when raise_exception then
    if sqlerrm like '%legal hold%' then raise notice 'ok - An employee record a hold names as custodian can''t be deleted (tables keyed by person)'; else raise; end if;
  end;
end $$;

-- ===== Who sees what =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select count(*) from ai_use_log) = 0, 'Trustees can''t read the AI log');
select t_ok((select count(*) from device_record_reports) = 0, 'Trustees can''t read device reports');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000008', false);
select t_ok((select count(*) from device_record_reports) = 0, 'Coworkers can''t read someone else''s device reports');
reset role;
