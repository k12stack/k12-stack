-- Wave 1, SR-02 and SR-03 (0145): runs, sign-off, sealing, and the checks. No state layout is loaded (R-01 is not
-- supplied), so the test builds a fixture collection that exists only here.
-- Run: core/tests/run.sh core/tests/reporting.test.sql
\set CORA '00000000-0000-0000-0000-000000000003'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- ===== The fixture: two feeds, each owned by a stand-in stack function =====
create table t_src (part text, k text, name text, role text);
insert into t_src values ('ap', 'E1', 'Ana', 'A'), ('ap', 'E2', '', 'A'), ('pu', 'E3', 'Pia', 'Z');
create function t_feed_ap(p_args jsonb) returns table (record_type text, record_key text, source_ref text, data jsonb)
  language sql security definer set search_path = public as
  $$ select 'staff', k, '#/hr/people?k=' || k, jsonb_build_object('name', name, 'role', role) from t_src where part = 'ap' $$;
create function t_feed_pu(p_args jsonb) returns table (record_type text, record_key text, source_ref text, data jsonb)
  language sql security definer set search_path = public as
  $$ select 'staff', k, null, jsonb_build_object('name', name, 'role', role) from t_src where part = 'pu' $$;
select _register_provider('report_feed', 'finance.t_ap', 'finance', 't_feed_ap(jsonb)', 'Fixture: AP staff');
select _register_provider('report_feed', 'procurement.t_pu', 'procurement', 't_feed_pu(jsonb)', 'Fixture: purchasing staff');
insert into report_collections (id, name, agency, layout_version, source_id, verified, fixture)
  values ('t_staff', 'Fixture staff file', 'Test agency', 'T1', 'none', null, true);
insert into report_collection_feeds values
  ('t_staff', 'finance.t_ap', 'accounts_payable', 'Accounts Payable staff'),
  ('t_staff', 'procurement.t_pu', 'purchasing', 'Purchasing staff');
insert into report_code_tables values ('t_staff', 'roles', 'A', 'Role A'), ('t_staff', 'roles', 'B', 'Role B');
insert into report_rules values
  ('T-1', 't_staff', 'staff', 'error', 'required', 'name', null, 'Every staff record needs a name.', 'fixture'),
  ('T-2', 't_staff', 'staff', 'error', 'code', 'role', 'roles', 'Role must be on the role code table.', 'fixture');
insert into report_collections (id, name, agency, layout_version, source_id, verified)
  values ('t_empty', 'Collection with no layout', 'Test agency', 'T1', 'R-01', null);

set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(build_report_run('t_empty')), 'A collection with no layout loaded cannot be built');
select t_ok(build_report_run('t_empty') ->> 'reason' = 'Layout not loaded. Pause and confirm.', 'and says "Layout not loaded. Pause and confirm."');
select t_ok(t_allowed(save_local_report_rule('D-1', 't_staff', 'staff', 'pattern', 'name', '^[A-Z]', 'Names start with a capital (district check).')),
            'A Manager adds a district check');

-- ===== Run 1: Tess builds; it has errors =====
select set_config('test.run1', build_report_run('t_staff') ->> 'id', false);
select t_ok((select status from report_runs where id = current_setting('test.run1')::uuid) = 'Checked', 'A built run is checked');
select t_ok((select count(*) from report_findings where run = current_setting('test.run1')::uuid and severity = 'error') = 2,
            'Two state checks fail: a blank name and a role not on the code table');
select t_ok((select source_ref from report_findings where run = current_setting('test.run1')::uuid and record_key = 'E2' and rule_id = 'T-1') = '#/hr/people?k=E2',
            'Each finding links to the record behind it');
select t_ok(not t_allowed(sign_report_part(current_setting('test.run1')::uuid, 'finance.t_ap')), 'The builder cannot sign a part');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(sign_report_part(current_setting('test.run1')::uuid, 'finance.t_ap')), 'A Specialist cannot sign (Manager or above)');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(sign_report_part(current_setting('test.run1')::uuid, 'finance.t_ap')), 'A Manager in another department cannot sign AP''s part');
select t_ok(t_allowed(sign_report_part(current_setting('test.run1')::uuid, 'procurement.t_pu')), 'The Purchasing Manager signs Purchasing''s part');
select set_config('request.jwt.claim.sub', :'CORA', false);
select t_ok(t_allowed(sign_report_part(current_setting('test.run1')::uuid, 'finance.t_ap')), 'The chief over Accounts Payable signs its part');
select t_ok((select status from report_runs where id = current_setting('test.run1')::uuid) = 'Signed', 'Every part signed: the run is Signed');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(seal_report_run(current_setting('test.run1')::uuid)), 'A run with a failing state check cannot be sealed');

-- ===== The daily check, then the records are fixed =====
reset role;
select t_ok(report_check_today('t_staff') = 2, 'Would fail today: two errors');
update t_src set name = 'ed' where k = 'E2';
update t_src set role = 'B' where k = 'E3';
select t_ok(report_check_today('t_staff') = 1, 'Fixed records close their findings on their own; the new name only trips the district check');
select t_ok((select severity from report_findings where run is null and closed_at is null) = 'warning'
            and (select rule_source from report_findings where run is null and closed_at is null) = 'district', 'and it is the district check');
select t_ok(exists (select 1 from events where name = 'core.report.finding_opened'), 'Opening findings raises core.report.finding_opened');

-- ===== Run 2: Ray builds a clean run; only the district check warns =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select set_config('test.run2', build_report_run('t_staff') ->> 'id', false);
select t_ok((select count(*) from report_findings where run = current_setting('test.run2')::uuid and severity = 'error') = 0
            and (select count(*) from report_findings where run = current_setting('test.run2')::uuid and rule_source = 'district') = 1,
            'Run 2: no errors, one district warning');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(sign_report_part(current_setting('test.run2')::uuid, 'finance.t_ap')), 'Tess signs AP''s part (she did not build this one)');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_allowed(sign_report_part(current_setting('test.run2')::uuid, 'procurement.t_pu')), 'Paul signs Purchasing''s part');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(not t_allowed(seal_report_run(current_setting('test.run2')::uuid)), 'The builder cannot seal');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(t_allowed(seal_report_run(current_setting('test.run2')::uuid)), 'A district check does not block sealing');
reset role;
select t_ok((select r.sha256 = f.sha256 and f.sha256 = encode(sha256(convert_to(f.content, 'UTF8')), 'hex') and r.document is not null
               from report_runs r join report_files f on f.run = r.id where r.id = current_setting('test.run2')::uuid),
            'The stored file''s hash matches, and it is filed as a document');
select t_ok(exists (select 1 from events where name = 'core.report.sealed'), 'core.report.sealed is raised');
do $$ begin
  update report_run_rows set data = '{}' where run = current_setting('test.run2')::uuid;
  perform t_ok(false, 'A sealed run cannot be edited');
exception when others then perform t_ok(sqlerrm like '%sealed%', 'A sealed run cannot be edited'); end $$;
do $$ begin
  update report_files set content = 'x' where run = current_setting('test.run2')::uuid;
  perform t_ok(false, 'A sealed file cannot be changed');
exception when others then perform t_ok(true, 'A sealed file cannot be changed'); end $$;
do $$ begin
  update report_runs set as_of = as_of - 1 where id = current_setting('test.run2')::uuid;
  perform t_ok(false, 'A sealed run''s header cannot be changed');
exception when others then perform t_ok(true, 'A sealed run''s header cannot be changed'); end $$;

set role authenticated;
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(mark_report_submitted(current_setting('test.run2')::uuid, '  ')), 'Submitting needs the agency''s receipt');
select t_ok(t_allowed(mark_report_submitted(current_setting('test.run2')::uuid, 'TEA-CONF-0001')), 'With it, the run is Submitted');
reset role;
select t_ok((select status from report_runs where id = current_setting('test.run2')::uuid) = 'Submitted'
            and exists (select 1 from events where name = 'core.report.submitted'), 'and core.report.submitted is raised');
select t_ok((reporting_overview() -> 'collections') = '[]'::jsonb or not exists (
              select 1 from jsonb_array_elements(reporting_overview() -> 'collections') c where c ->> 'id' like 't_staff'),
            'Fixture collections are never listed');
