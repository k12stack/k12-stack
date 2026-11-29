-- Core Legal & Governance Engine, phase 7: compliance dashboard, legal review queue, and a second baseline.
-- The second baseline here is SYNTHETIC ("US-ZZ"): test data that proves separation, not law of any state.
\set ARCH '00000000-0000-0000-0000-000000000001'
\set SUPT '00000000-0000-0000-0000-000000000002'
\set COO  '00000000-0000-0000-0000-000000000004'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set A    'a0000000-0000-0000-0000-000000000001'
\set B    'b0000000-0000-0000-0000-00000000000c'
\set BSUP 'b0000000-0000-0000-0000-0000000000c2'

-- ===== A synthetic second baseline (global tables; loaded the way migrations load the Texas one) =====
insert into legal_baselines (version, jurisdiction, status, published_on, notes)
values ('ZZ-TEST-2026.1', 'US-ZZ', 'current', current_date, 'Synthetic test baseline. Not the law of any state.');
insert into legal_rules
select (jsonb_populate_record(null::legal_rules, to_jsonb(r) || jsonb_build_object('baseline_version', 'ZZ-TEST-2026.1',
  'rule_id', 'R-ZZ-TEST-001', 'rule_name', 'Synthetic test rule', 'jurisdiction', 'US-ZZ', 'citation', 'Synthetic, not law',
  'verification_status', 'UNVERIFIED'))).*
  from legal_rules r where r.rule_id = 'R-US-FERPA-002' and r.baseline_version = current_legal_baseline('US-TX');
insert into legal_setting_defs
select (jsonb_populate_record(null::legal_setting_defs, to_jsonb(d) || jsonb_build_object('baseline_version', 'ZZ-TEST-2026.1',
  'data', case when d.key = 'parents.review_reminder_days' then d.data || '{"default_value": 45}' else d.data end))).*
  from legal_setting_defs d where d.baseline_version = current_legal_baseline('US-TX');
insert into legal_setting_deps
select (jsonb_populate_record(null::legal_setting_deps, to_jsonb(p) || '{"baseline_version": "ZZ-TEST-2026.1"}')).*
  from legal_setting_deps p where p.baseline_version = current_legal_baseline('US-TX');
insert into retention_schedules (code, edition, schedule_rule, source_url, jurisdiction)
values ('ZZ', 'Test edition', 'Synthetic test schedule', 'https://example.invalid/zz', 'US-ZZ');
insert into retention_series
select (jsonb_populate_record(null::retention_series, to_jsonb(s) || '{"schedule_code": "ZZ", "edition": "Test edition", "series_number": "ZZ100-01",
  "title": "SYNTHETIC TEST SERIES"}')).*
  from retention_series s where s.series_number = 'SD3200-03';

-- ===== District B, on the synthetic baseline =====
insert into organizations (id, name, slug) values (:'B', 'Elsewhere ISD (synthetic)', 'elsewhere');
insert into auth.users (id, is_anonymous) values (:'BSUP', false);
select set_config('k12.org', :'B', false);
insert into people (id, auth_user_id, full_name, title, level) values (:'BSUP', :'BSUP', 'Bo Super', 'Superintendent', 5);
insert into documents (id, title, kind, sha256, created_by) values ('d4000000-0000-0000-0000-000000000001', 'B record', 'memo', repeat('e', 64), :'BSUP');
select set_config('k12.org', :'A', false);

set role authenticated;
select set_config('request.jwt.claim.sub', :'SUPT', false);
select assign_legal_role('legal_counsel', :'MIKE', 'Engagement letter 2027-01');
select t_ok(district_jurisdiction() = 'US-TX' and current_legal_baseline() = current_legal_baseline('US-TX'), 'A district with no jurisdiction set is in Texas');

select set_config('k12.org', :'B', false);
select set_config('request.jwt.claim.sub', :'BSUP', false);
select t_ok(not t_allowed(set_district_jurisdiction('US-QQ', 'Board item 1')), 'A jurisdiction needs a current baseline');
select t_ok(not t_allowed(set_district_jurisdiction('US-ZZ', '')), 'Setting the jurisdiction cites the board action');
select t_ok(t_allowed(set_district_jurisdiction('US-ZZ', 'Board item 1')), 'District B''s superintendent puts the district on its own state''s baseline');
select t_ok(current_legal_baseline() = 'ZZ-TEST-2026.1', 'District B now runs on that baseline');

-- ===== Side by side =====
select t_ok(legal_value('parents.review_reminder_days') = '45'::jsonb, 'District B gets its baseline''s defaults');
select t_ok((select count(*) from retention_series_lookup('SD3200-03')) = 0, 'District B can''t see Texas schedules');
select t_ok(not t_allowed(classify_record('documents', 'd4000000-0000-0000-0000-000000000001', '{SD3200-03}')), 'A Texas series can''t be applied in District B');
select t_ok(t_allowed(classify_record('documents', 'd4000000-0000-0000-0000-000000000001', '{ZZ100-01}')), 'District B classifies under its own schedule');
select t_ok((select count(*) from legal_rules_for()) = 1, 'District B reads only its own baseline''s rules');
select t_ok(not t_allowed(set_district_jurisdiction('US-TX', 'Board item 2')), 'Once records are classified, the jurisdiction can''t simply be switched');

select set_config('k12.org', :'A', false);
select set_config('request.jwt.claim.sub', :'SUPT', false);
select t_ok(legal_value('parents.review_reminder_days') = '30'::jsonb, 'District A keeps the Texas default at the same moment');
select t_ok((select count(*) from retention_series_lookup('ZZ100-01')) = 0, 'District A can''t see District B''s schedule');
select t_ok((select count(*) from retention_series_lookup('SD3200-03')) = 1, 'District A sees its Texas series');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(not t_allowed(set_district_jurisdiction('US-ZZ', 'x')), 'Only the Superintendent sets the jurisdiction');

-- ===== The legal review queue =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(legal_review_queue()), 'Ordinary staff don''t see the legal review queue');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(legal_review_queue()), 'Neither does the System Architect');
select set_config('request.jwt.claim.sub', :'SUPT', false);
select legal_review_queue() as q \gset
select t_ok((select count(*) from jsonb_array_elements(:'q'::jsonb -> 'items') i where i ->> 'kind' = 'rule')
          = (select count(*) from legal_rules where baseline_version = current_legal_baseline() and verification_status in ('LEGAL REVIEW REQUIRED', 'UNVERIFIED')),
  'Every Texas rule that needs review or is unverified is on the queue');
select t_ok(exists (select 1 from jsonb_array_elements(:'q'::jsonb -> 'items') i where i ->> 'item_key' = 'conflict:CF-001'), 'Conflict CF-001 is on the queue');
select t_ok(exists (select 1 from jsonb_array_elements(:'q'::jsonb -> 'items') i where i ->> 'item_key' = 'setting:parents.age18_transfer'),
  'Settings that need counsel are on the queue');
select t_ok(not exists (select 1 from jsonb_array_elements(:'q'::jsonb -> 'items') i where i ->> 'item_key' = 'rule:R-ZZ-TEST-001'), 'District B''s questions aren''t on District A''s queue');
select t_ok(not t_allowed(assign_legal_review('rule:NOPE', array[:'MIKE']::uuid[])), 'Only queue items can be assigned');
select assign_legal_review('conflict:CF-001', array[:'MIKE']::uuid[], current_date + 14) as asg \gset
select t_ok((:'asg'::jsonb ->> 'allowed')::boolean, 'The Superintendent assigns CF-001 to counsel');
reset role;
select t_ok((select kind from tasks where id = (:'asg'::jsonb ->> 'task')::uuid) = 'legal_review'
        and exists (select 1 from task_assignments where task_id = (:'asg'::jsonb ->> 'task')::uuid and assignee = :'MIKE'),
  'It is a task on the one task engine, assigned to counsel');
set role authenticated;
select set_config('request.jwt.claim.sub', :'SUPT', false);
select t_ok(not t_allowed(answer_legal_review('conflict:CF-001', 'x', 'y')), 'The Superintendent doesn''t answer legal questions');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(answer_legal_review('conflict:CF-001', 'Keep access', '')), 'An answer cites its memo');
select t_ok(not t_allowed(answer_legal_review('setting:parents.age18_transfer', 'x', 'y')), 'Settings are decided through a configuration change, not here');
select t_ok(t_allowed(answer_legal_review('conflict:CF-001', 'Keep education-record access unless the order specifically revokes it.', 'Counsel memo 2027-02')),
  'Counsel records the district''s answer');
reset role;
select t_ok((select status from tasks where id = (:'asg'::jsonb ->> 'task')::uuid) = 'Closed', 'Answering closes the task');
set role authenticated;
select t_ok((select verification_status from legal_rules where rule_id = 'R-TX-EDC-001' and baseline_version = current_legal_baseline()) = 'LEGAL REVIEW REQUIRED',
  'The baseline rule stays LEGAL REVIEW REQUIRED: an answer never turns into enforced law');
select legal_review_analytics() as an \gset
select t_ok((:'an'::jsonb -> 'by_kind' -> 'conflict' ->> 'answered')::int = 1, 'Analytics count answered conflicts');
select t_ok((:'an'::jsonb -> 'by_kind' -> 'rule' ->> 'open')::int > 0, 'and open rules');

-- ===== The compliance dashboard =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(legal_compliance_summary()), 'The System Architect doesn''t see the compliance dashboard');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(not t_allowed(legal_compliance_summary()), 'Trustees don''t either');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select place_hold('Grievance', 'other', jsonb_build_object('custodians', jsonb_build_array(:'TOM')), 'Pending grievance', p_custodians => array[:'TOM']::uuid[]);
select set_config('request.jwt.claim.sub', :'SUPT', false);
select legal_compliance_summary() as dash \gset
select t_ok((:'dash'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'dash'::jsonb -> 'tiles') = 16, 'The Superintendent sees sixteen tiles');
select t_ok((select bool_and((t ->> 'count')::int = jsonb_array_length(legal_dashboard_items(t ->> 'key') -> 'items'))
               from jsonb_array_elements(:'dash'::jsonb -> 'tiles') t), 'Every count opens exactly the records behind it');
select t_ok((select t ->> 'count' from jsonb_array_elements(:'dash'::jsonb -> 'tiles') t where t ->> 'key' = 'holds_active') = '1', 'The active hold is counted');
select t_ok((select t ->> 'count' from jsonb_array_elements(:'dash'::jsonb -> 'tiles') t where t ->> 'key' = 'hold_notices_unacknowledged') = '1',
  'and its unacknowledged notice');
select t_ok(not exists (select 1 from jsonb_array_elements(:'dash'::jsonb -> 'tiles') t where t ->> 'status' ~* 'complian'),
  'No tile ever says "compliant"');
select t_ok((select bool_and(t ->> 'status' = 'Nothing open') from jsonb_array_elements(:'dash'::jsonb -> 'tiles') t where (t ->> 'count')::int = 0),
  'An empty tile says "Nothing open"');
select t_ok((select bool_and(coalesce(t ->> 'basis', '') <> '') from jsonb_array_elements(:'dash'::jsonb -> 'tiles') t), 'Every tile names its basis');
select set_config('k12.org', :'B', false);
select set_config('request.jwt.claim.sub', :'BSUP', false);
select t_ok((select t ->> 'count' from jsonb_array_elements(legal_compliance_summary() -> 'tiles') t where t ->> 'key' = 'holds_active') = '0',
  'District B''s dashboard doesn''t count District A''s hold');
select t_ok((select t ->> 'count' from jsonb_array_elements(legal_compliance_summary() -> 'tiles') t where t ->> 'key' = 'baseline_not_enforced') = '1',
  'District B''s dashboard shows its own baseline''s unenforced rule');
reset role;
select set_config('k12.org', :'A', false);
