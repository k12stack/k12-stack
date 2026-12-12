-- Wave 1, ID-03 to ID-06 (0150): ClassLink and Clever sign-in, the sync engine, read-only while kept elsewhere,
-- undo, conflicts, the end limit and scheduled runs.
-- Run: core/tests/run.sh core/tests/sync.test.sql
\set AVA  '00000000-0000-0000-0000-000000000001'
\set TESS '00000000-0000-0000-0000-000000000013'
\set PAUL '00000000-0000-0000-0000-000000000010'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

-- ===== ID-03: a custom OpenID Connect provider is named without its custom: prefix =====
select set_config('request.jwt.claims', json_build_object('sub', :'TESS', 'email', 'tess@district.example',
                  'app_metadata', json_build_object('provider', 'custom:classlink'))::text, false);
select t_ok(_sign_in_claims() ->> 'provider' = 'classlink', 'A ClassLink session is provider classlink');
insert into org_sign_in (providers) values ('{classlink}');
select t_ok(_sign_in_refusal() is null, 'and a district that allows ClassLink lets it in');
update org_sign_in set providers = '{azure}';
select t_ok(_sign_in_refusal() like '%Use Microsoft%', 'One that allows only Microsoft refuses it, and says what to use');
delete from org_sign_in;
select set_config('request.jwt.claims', '', false);
select t_ok(exists (select 1 from integration_connectors where id = 'clever' and 'sign_in' = any (methods)), 'Clever is in the connector catalog');

-- ===== Vendors kept in another system =====
insert into records (kind, key, name, owner_stack) values
  ('vendor', 'V-1', 'Alpha Supply', 'procurement'), ('vendor', 'V-2', 'Bravo Parts', 'procurement'),
  ('vendor', 'V-3', 'Charlie HVAC', 'procurement'), ('vendor', 'V-4', 'Delta Paper', 'procurement');
update records set updated_at = now() - interval '2 days', updated_by = null where kind = 'vendor';
set role authenticated;
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(t_allowed(save_vendor('V-9', 'Kept here')), 'While K12 Stack keeps vendors, Purchasing enters them');
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok(not t_allowed(preview_sync('vendors', '[]')), 'Nothing syncs while K12 Stack is the record');
select t_ok(t_allowed(set_integration('vendors', 'csv', 'read', 'nightly')), 'The Architect says vendors are kept in another system');
select t_ok(t_allowed(save_sync_rules('vendors', false, 25, :'AVA')), 'with a 25% end limit and the Architect as owner');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok((save_vendor('V-1', 'Renamed here') ->> 'reason') like 'Kept in %. Last synced never.', 'Now the screen is read-only, on the server');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(preview_sync('vendors', '[]')), 'Only the System Architect runs a sync');
reset role;
update records set updated_at = now() - interval '2 days', updated_by = null where kind = 'vendor';

-- ===== ID-05 preview, apply, undo =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select preview_sync('vendors', '[{"key":"V-1","name":"Alpha Supply Co"},{"key":"V-2","name":"Bravo Parts"},{"key":"V-3","name":"Charlie HVAC"},{"key":"V-4","name":"Delta Paper"},{"key":"V-9","name":"Kept here"},{"key":"V-5","name":"Echo Tools"}]') as pv \gset
select t_ok((:'pv'::jsonb #>> '{counts,add}')::int = 1 and (:'pv'::jsonb #>> '{counts,change}')::int = 1 and (:'pv'::jsonb #>> '{counts,same}')::int = 4,
            'The preview: one new, one changed, four the same');
reset role;
select t_ok((select name from records where key = 'V-1') = 'Alpha Supply', 'A preview changes nothing');
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok(t_allowed(apply_sync((:'pv'::jsonb ->> 'run')::uuid)), 'A person applies it');
reset role;
select t_ok((select name from records where key = 'V-1') = 'Alpha Supply Co' and exists (select 1 from records where key = 'V-5'), 'The change and the new vendor are in');
select t_ok((select status from sync_runs where id = (:'pv'::jsonb ->> 'run')::uuid) = 'Applied', 'The run is logged');
select t_ok((select payload from sync_staged where run = (:'pv'::jsonb ->> 'run')::uuid) = '[]', 'and the feed itself is not kept');
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok(t_allowed(undo_sync_run((:'pv'::jsonb ->> 'run')::uuid)), 'Undo the run');
reset role;
select t_ok((select name from records where key = 'V-1') = 'Alpha Supply', 'Undo restores the earlier name');
select t_ok((select data ->> 'status' from records where key = 'V-5') = 'Ended', 'and ends what it added, without deleting it');
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok(not t_allowed(undo_sync_run((:'pv'::jsonb ->> 'run')::uuid)), 'A run is undone once');

-- ===== A conflict stops its record and lets the rest through =====
select preview_sync('vendors', '[{"key":"V-1","name":"Alpha One"},{"key":"V-2","name":"Bravo Two"},{"key":"V-3","name":"Charlie HVAC"},{"key":"V-4","name":"Delta Paper"},{"key":"V-9","name":"Kept here"},{"key":"V-5","name":"Echo Tools"}]') as p2 \gset
select t_ok(t_allowed(apply_sync((:'p2'::jsonb ->> 'run')::uuid)), 'A second run');
reset role;
update records set name = 'Bravo Parts Inc', updated_by = :'PAUL', updated_at = now() + interval '1 minute' where key = 'V-2';
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select preview_sync('vendors', '[{"key":"V-1","name":"Alpha Final"},{"key":"V-2","name":"Bravo Three"},{"key":"V-3","name":"Charlie HVAC"},{"key":"V-4","name":"Delta Paper"},{"key":"V-9","name":"Kept here"},{"key":"V-5","name":"Echo Tools"}]') as p3 \gset
select t_ok((:'p3'::jsonb #>> '{counts,conflict}')::int = 1, 'A record changed here since the last sync is a conflict');
select apply_sync((:'p3'::jsonb ->> 'run')::uuid) as a3 \gset
select t_ok((:'a3'::jsonb ->> 'conflicts')::int = 1, 'Applying lists it');
reset role;
select t_ok((select name from records where key = 'V-2') = 'Bravo Parts Inc' and (select name from records where key = 'V-1') = 'Alpha Final',
            'It keeps the local value; the rest went through');
select t_ok(exists (select 1 from sync_conflicts where record_key = 'V-2' and resolved_at is null and theirs ->> 'name' = 'Bravo Three'), 'and waits for a person');
select t_ok(exists (select 1 from notifications where person = :'AVA' and topic = 'core.sync_problem'), 'The owner is told');
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok(t_allowed(resolve_sync_conflict((select id from sync_conflicts where record_key = 'V-2'), true)), 'A person takes theirs');
reset role;
select t_ok((select name from records where key = 'V-2') = 'Bravo Three', 'and the record follows');

-- ===== The end limit =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select preview_sync('vendors', '[{"key":"V-1","name":"Alpha Final"}]') as p4 \gset
select t_ok((:'p4'::jsonb ->> 'over_limit')::boolean, 'A feed missing most vendors is over the end limit');
select t_ok((apply_sync((:'p4'::jsonb ->> 'run')::uuid) ->> 'reason') like '%over the 25.00% limit%', 'and does not apply without a person confirming');
reset role;
select t_ok(not exists (select 1 from records where kind = 'vendor' and data ->> 'status' = 'Ended' and key <> 'V-5'), 'Nothing was ended');

-- ===== A failed run changes nothing =====
alter table records add constraint t_no_boom check (name <> 'BOOM') not valid;
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select preview_sync('vendors', '[{"key":"V-1","name":"Alpha Final"},{"key":"V-2","name":"Bravo Three"},{"key":"V-3","name":"Charlie HVAC"},{"key":"V-4","name":"Delta Paper"},{"key":"V-9","name":"Kept here"},{"key":"V-5","name":"Echo Tools"},{"key":"V-6","name":"Fox Ok"},{"key":"V-7","name":"BOOM"}]') as p5 \gset
select t_ok((apply_sync((:'p5'::jsonb ->> 'run')::uuid) ->> 'reason') = 'The run failed and changed nothing.', 'A run that fails part way');
reset role;
select t_ok(not exists (select 1 from records where key = 'V-6'), 'leaves no partial change');
select t_ok((select status from sync_runs where id = (:'p5'::jsonb ->> 'run')::uuid) = 'Failed', 'and is logged as failed');
alter table records drop constraint t_no_boom;

-- ===== ID-06 scheduled runs =====
select sync_stage_scheduled(current_org(), 'vendors', '[{"key":"V-1","name":"Alpha Final"}]') as s1 \gset
select sync_auto_apply();
select t_ok((select status from sync_runs where id = (:'s1'::jsonb ->> 'run')::uuid) = 'Preview', 'A scheduled run waits when the domain is not set to apply on its own');
update org_integrations set auto_apply = true where domain = 'vendors';
select sync_auto_apply();
select t_ok((select status from sync_runs where id = (:'s1'::jsonb ->> 'run')::uuid) = 'Preview', 'and the share limit stops it even then');
select t_ok((select count(*) from notifications where person = :'AVA' and topic = 'core.sync_problem' and body like '%over the%limit%') = 1, 'with one notice to the owner');
update sync_runs set status = 'Undone' where id = (:'s1'::jsonb ->> 'run')::uuid;
select sync_stage_scheduled(current_org(), 'vendors', (select jsonb_agg(jsonb_build_object('key', key, 'name', name || ' (nightly)')) from records where kind = 'vendor' and coalesce(data ->> 'status', '') <> 'Ended')) as s2 \gset
select sync_auto_apply();
select t_ok((select status from sync_runs where id = (:'s2'::jsonb ->> 'run')::uuid) = 'Applied', 'Within the limit, a scheduled run applies itself');

-- ===== Reading =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok((select d ->> 'kept_in' from jsonb_array_elements(sync_overview() -> 'domains') d where d ->> 'domain' = 'vendors') like 'Kept in %', 'The screen says where vendors are kept');
select t_ok((select count(*) from sync_staged) = 0 and (select count(*) from sync_changes) = 0, 'Staged feeds and changed values are for the server only');
reset role;
select t_ok((select count(*) from sync_changes) > 0, 'though the server keeps them');
