-- Core Legal & Governance Engine, phase 2: a district's own legal configuration.
-- Ports the reference model's ImpactWarnings scenarios (docs/knowledge-base/legal-governance/reference-model)
-- and tests the propose -> approve -> effective -> rollback lifecycle.
\set ARCH '00000000-0000-0000-0000-000000000001'
\set SUPT '00000000-0000-0000-0000-000000000002'
\set CFO  '00000000-0000-0000-0000-000000000003'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TIA  '00000000-0000-0000-0000-000000000009'
set role authenticated;

-- ===== Legal roles =====
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(not t_allowed(assign_legal_role('records_management_officer', :'DANA', 'Board minutes 2027-01-12 item 7')),
  'A chief can''t record who holds a legal role');
select set_config('request.jwt.claim.sub', :'SUPT', false);
select t_ok(not t_allowed(assign_legal_role('records_management_officer', :'DANA', '')), 'The RMO designation must be cited');
select t_ok(t_allowed(assign_legal_role('records_management_officer', :'DANA', 'Board minutes 2027-01-12 item 7')),
  'The Superintendent records the board''s RMO designation (LGC §203.025)');
select t_ok(t_allowed(assign_legal_role('legal_counsel', :'MIKE', 'Engagement letter 2027-01')), 'The Superintendent records district counsel');
select t_ok(not t_allowed(assign_legal_role('records_management_officer', :'TIA', 'x')), 'Trustees can''t hold a legal role');

-- ===== Who may propose =====
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(propose_legal_change('holds.review_interval_days', '60', 'test', 'x')),
  'The System Architect doesn''t propose legal policy');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(propose_legal_change('holds.review_interval_days', '60', 'test', 'x')), 'Ordinary staff don''t propose legal settings');
select set_config('request.jwt.claim.sub', :'COO', false);
select t_ok(not t_allowed(propose_legal_change('holds.review_interval_days', '60', '', 'x')), 'A proposal needs a reason');

-- ===== Blocked changes (reference model: ConflictingRules, ImpactWarnings) =====
select t_ok(not t_allowed(propose_legal_change('parents.default_record_access', '"deny"', 'test', 'x')),
  'Federal default parent access can''t be changed (34 CFR §99.4)');
select t_ok(not t_allowed(propose_legal_change('holds.triggers',
            (legal_value('holds.triggers') || '{"filed_litigation":"none"}'), 'test', 'x')),
  'Filed litigation can''t be set to no hold (LGC §202.002)');
select t_ok((legal_impact_preview('records.local_extensions', '{"SD3575-11":{"extra_years":1,"authority":"x"}}') -> 'conflicts' -> 0 ->> 'conflict') = 'CF-002',
  'Extending a destroy-by series is conflict CF-002');
select t_ok(not t_allowed(propose_legal_change('records.local_extensions', '{"SD3575-11":{"extra_years":1,"authority":"x"}}', 'test', 'x')),
  'An extension on criminal history checks is refused');
select t_ok(not t_allowed(propose_legal_change('records.local_extensions', '{"GR1075-19":{"extra_years":-1,"authority":"x"}}', 'test', 'x')),
  'A district can''t shorten retention (LGC §203.042)');
select t_ok(not t_allowed(propose_legal_change('records.av_interpretations', '{"GR1000-26c":{"interpretation":"fixed_period","period_years":1}}', 'test', 'x')),
  'An AV interpretation needs all its documentation');
select t_ok(not t_allowed(propose_legal_change('records.av_interpretations', '{"GR1075-19":{"interpretation":"fixed_period"}}', 'test', 'x')),
  'Only AV series take an AV interpretation');
select t_ok(not t_allowed(propose_legal_change('disposition.automation_allowed', '"always"', 'test', 'x')),
  'Automation can never skip human approval');
select t_ok(not t_allowed(propose_legal_change('holds.release_authority', '["ai"]', 'test', 'x')), 'AI can never release holds');
select t_ok(not t_allowed(propose_legal_change('holds.review_interval_days', '60', 'test', 'x', current_date - 1)),
  'A change can''t take effect in the past');

-- ===== Impact preview is scoped and cited =====
select legal_impact_preview('records.local_extensions', '{"SD3300-04":{"extra_years":2,"authority":"board"}}') as p \gset
select t_ok((:'p'::jsonb -> 'affected_modules') ?& array['sis', 'parent_portal', 'document_management', 'backups', 'search_analytics', 'ai_assistant'],
  'A student health retention change flags the SIS, portal, documents, backups, search and AI');
select t_ok(not ((:'p'::jsonb -> 'affected_modules') ? 'work_orders'), 'It doesn''t flag work orders');
select t_ok(jsonb_path_exists(:'p'::jsonb, '$.authority[*] ? (@.rule_id == "R-TX-REC-002")'), 'It cites LGC §203.042 (R-TX-REC-002)');
select t_ok((:'p'::jsonb ->> 'blocked')::boolean = false, 'It is allowed');
select t_ok((legal_impact_preview('records.schedule_editions', '{"SD":"Fourth Edition"}') -> 'related_settings') ? 'records.series_classification_map',
  'An edition change reaches the series classification map');
select t_ok((legal_impact_preview('records.schedule_editions', '{"SD":"Fourth Edition"}') -> 'additional_approvals') ? 'legal_counsel',
  'An edition change needs counsel');
select t_ok((legal_impact_preview('ai.prohibited_data', '["special_education"]') -> 'affected_modules') ?& array['ai_assistant', 'integrations'],
  'An AI data restriction reaches the AI assistant and integrations');

-- ===== Lifecycle: propose, approve, effective =====
select set_config('request.jwt.claim.sub', :'COO', false);
select propose_legal_change('holds.release_authority', '["legal_counsel","superintendent"]', 'Superintendent may also release',
                            'Administrative regulation GBA-R') as r \gset
select t_ok((:'r'::jsonb ->> 'allowed')::boolean, 'The COO proposes who may release holds');
select (:'r'::jsonb ->> 'id') as v1 \gset
select t_ok((:'r'::jsonb -> 'approvals_needed') ?& array['records_management_officer', 'legal_counsel'], 'It needs the RMO and counsel');
select t_ok(legal_value('holds.release_authority') = '["legal_counsel"]', 'Nothing changes before approval');
select t_ok(not t_allowed(approve_legal_change(:'v1', 'records_management_officer')), 'No one approves their own proposal');
select set_config('request.jwt.claim.sub', :'ARCH', false);
select t_ok(not t_allowed(approve_legal_change(:'v1', 'records_management_officer')), 'The System Architect never approves');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(approve_legal_change(:'v1', 'records_management_officer')), 'Someone without the role can''t approve as RMO');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(approve_legal_change(:'v1', 'records_management_officer') ->> 'status' = 'pending_approval', 'The RMO signs; counsel is still needed');
select t_ok(not t_allowed(approve_legal_change(:'v1', 'legal_counsel')), 'The RMO can''t also sign as counsel');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(approve_legal_change(:'v1', 'legal_counsel') ->> 'status' = 'approved', 'Counsel signs and the change is approved');
select t_ok(legal_value('holds.release_authority') = '["legal_counsel","superintendent"]', 'The new value is in effect');
select t_ok(not t_allowed(approve_legal_change(:'v1', 'legal_counsel')), 'An approved change can''t be signed again');

-- ===== A future effective date =====
select set_config('request.jwt.claim.sub', :'COO', false);
select (propose_legal_change('holds.review_interval_days', '60', 'Review holds every 60 days', 'RMO decision 2027-02',
                             current_date + 30)) ->> 'id' as v2 \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(approve_legal_change(:'v2', 'records_management_officer') ->> 'status' = 'approved', 'A dated change is approved');
select t_ok(legal_value('holds.review_interval_days') = '90', 'It doesn''t take effect before its date');

-- ===== Rejection =====
select set_config('request.jwt.claim.sub', :'COO', false);
select (propose_legal_change('edisposal.backup_expiry_days', '400', 'Keep backups longer', 'CTO memo')) ->> 'id' as v3 \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(not t_allowed(reject_legal_change(:'v3', 'records_management_officer', '')), 'A rejection needs a reason');
select t_ok(reject_legal_change(:'v3', 'records_management_officer', 'Conflicts with disposition plans') ->> 'status' = 'rejected', 'The RMO rejects it');
select t_ok(legal_value('edisposal.backup_expiry_days') = '35', 'A rejected change never takes effect');

-- ===== Rollback goes back through approval =====
select set_config('request.jwt.claim.sub', :'SUPT', false);
select rollback_legal_change(:'v1', 'Counsel prefers to hold release authority alone') as rb \gset
select t_ok((:'rb'::jsonb ->> 'allowed')::boolean, 'The Superintendent proposes a rollback');
select t_ok((:'rb'::jsonb -> 'impact' ->> 'new_value') = '["legal_counsel"]', 'The rollback restores the earlier value');
select t_ok(legal_value('holds.release_authority') = '["legal_counsel","superintendent"]', 'Until approved, the current value stands');
select (:'rb'::jsonb ->> 'id') as v4 \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select approve_legal_change(:'v4', 'records_management_officer');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select approve_legal_change(:'v4', 'legal_counsel');
select t_ok(legal_value('holds.release_authority') = '["legal_counsel"]', 'After approval the rollback is in effect');
select t_ok((select rollback_of from legal_config_versions where id = :'v4') = :'v1'::uuid, 'The rollback links to the version it reverses');

-- ===== Overview, audit, events =====
select t_ok(jsonb_array_length(legal_settings_overview()) = 56, 'Staff see every legal setting with its current value');
select t_ok(jsonb_array_length(legal_settings_overview('Legal Holds')) = 3, 'The overview filters by section');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(jsonb_array_length(legal_settings_overview()) = 0, 'Trustees don''t see district configuration');
select t_ok((select count(*) from legal_config_versions) = 0, 'Trustees can''t read the configuration tables');
reset role;
select t_ok((select count(*) from audit_log where action = 'legal.config.approve' and outcome = 'Allowed') >= 5, 'Approvals are in the audit chain');
select t_ok((select count(*) from audit_log where action like 'legal.config.%' and outcome = 'Denied') >= 8, 'Refusals are logged');
select t_ok((select count(*) from events where name = 'core.legal_config.approved') >= 3, 'Approvals publish core.legal_config.approved');

-- ===== Signed-out visitors =====
set role anon;
do $$ begin
  begin
    perform legal_value('holds.triggers');
    raise exception 'FAIL - signed-out visitors could read legal configuration';
  exception when insufficient_privilege then raise notice 'ok - Signed-out visitors can''t call legal configuration functions';
  end;
end $$;
reset role;
