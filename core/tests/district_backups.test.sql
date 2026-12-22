-- 0289 District backups: who may do what, two people for keys and destinations, and above all that one district's
-- export never holds another district's rows (a release blocker if it fails).
-- Run: core/tests/run.sh core/tests/district_backups.test.sql
\set A    'a0000000-0000-0000-0000-000000000001'
\set B    'b0000000-0000-0000-0000-00000000000b'
\set BEA  'b0000000-0000-0000-0000-0000000000b1'
\set AVA  '00000000-0000-0000-0000-000000000001'
\set SAM  '00000000-0000-0000-0000-000000000002'
\set TESS '00000000-0000-0000-0000-000000000013'
\set IVY  '00000000-0000-0000-0000-0000000000c1'

-- ===== District B, with records that must never leave in District A's backup =====
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second');
select set_config('k12.org', :'B', false);
insert into auth.users (id, is_anonymous) values (:'BEA', false);
insert into people (id, auth_user_id, full_name, title, level) values (:'BEA', :'BEA', 'Bea Architect', 'System Architect', 6);
insert into org_units (id, name, kind) values ('maintenance', 'Maintenance (District B)', 'department');
insert into work_orders (title, priority) values ('DISTRICT-B-SECRET leak', 'High');
insert into settings (key, value, basis) values ('district_name', '"DISTRICT-B-SECRET ISD"', 'Test');
select set_config('k12.org', :'A', false);

-- District A: a Director of IT, so two people can set up and approve
insert into auth.users (id, is_anonymous) values (:'IVY', false);
insert into people (id, auth_user_id, full_name, title, level) values (:'IVY', :'IVY', 'Ivy Ng', 'Director of IT', 3);
insert into org_units (id, name, kind, reports_to) values ('technology', 'Information Technology', 'department', 'cto') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'IVY', 'technology', 'Director');
insert into work_orders (title, priority) values ('District A roof', 'Low');

create or replace function t_as(p_sub uuid, p_minutes int default 2) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_sub, 'aal', 'aal2', 'email', 'x@district.example',
    'app_metadata', jsonb_build_object('provider', 'google'),
    'amr', jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now() - make_interval(mins => p_minutes))::bigint)))::text, false)
$$;
-- A valid-looking public key: k12bk1: + base64 of 1216 bytes
select 'k12bk1:' || encode(decode(repeat('ab', 1216), 'hex'), 'base64') as pk1 \gset
select replace(:'pk1', E'\n', '') as pk1 \gset
select 'k12bk1:' || replace(encode(decode(repeat('cd', 1216), 'hex'), 'base64'), E'\n', '') as pk2 \gset

set role authenticated;

-- ===== Who sees it =====
select t_as(:'TESS');
select t_ok(not t_allowed(backup_overview()), 'An AP Manager does not see backups');
select t_ok(not t_allowed(request_backup()), 'or run one');
select t_as(:'AVA');
select t_ok(t_allowed(backup_overview()) and backup_overview() ->> 'role' = 'architect', 'The System Architect sees them');
select t_ok(not (backup_overview() #>> '{can,download}')::boolean, 'but may not download (she reads no records)');
select t_ok(not t_allowed(request_backup()), 'Nothing runs before a backup key is approved');

-- ===== Keys: a second person approves =====
select t_as(:'AVA', 40);
select t_ok(not t_allowed(add_backup_key('IT safe', :'pk1')), 'Adding a key needs a fresh second sign-in step');
select t_as(:'AVA');
select t_ok(not t_allowed(add_backup_key('IT safe', 'k12bk1:bm90IGEga2V5')), 'Something that is not a key is refused');
select t_ok(t_allowed(add_backup_key('IT safe, sealed envelope', :'pk1')), 'Ava adds a key');
select t_ok(not t_allowed(add_backup_key('Again', :'pk1')), 'The same key twice is refused');
reset role;
select id as k1 from backup_keys where label like 'IT safe%' \gset
set role authenticated;
select t_ok(not t_allowed(approve_backup_key(:'k1')), 'Ava cannot approve her own key');
select t_ok(not t_allowed(request_backup()), 'and an unapproved key runs nothing');
select t_as(:'IVY');
select t_ok((backup_overview() -> 'keys' -> 0 ->> 'can_approve')::boolean, 'Ivy sees it waiting for her');
select t_ok(t_allowed(approve_backup_key(:'k1')), 'Ivy approves it');

-- ===== Destination: a second person approves, and a new access key needs it again =====
select t_as(:'AVA');
select t_ok(not t_allowed(save_backup_settings('weekly', 8, 'storage', 8, 'http://nas.local', 'k12-backups')), 'Storage must be https');
select t_ok(not t_allowed(save_backup_settings('weekly', 8, 'storage', 8, 'https://nas.district.example/path', 'k12-backups')), 'and have no path');
select t_ok(t_allowed(save_backup_settings('weekly', 8, 'storage', 8, 'https://nas.district.example', 'k12-backups', 'us-east-1', 'k12stack')),
            'Ava points the district''s copy at its NAS');
select t_ok(t_allowed(backup_storage_secret_save('v1:aXY=:Y2lwaGVy')), 'and saves its access key (already encrypted)');
select t_ok(not t_allowed(approve_backup_storage()), 'She cannot approve her own destination');
reset role;
select t_ok(_backup_storage_target(:'A') is null, 'Nothing is sent there before approval');
set role authenticated;
select t_as(:'IVY');
select t_ok(t_allowed(approve_backup_storage()), 'Ivy approves it');
reset role;
select t_ok(_backup_storage_target(:'A') ->> 'bucket' = 'k12-backups', 'Now the copy goes there');
set role authenticated;
select t_as(:'AVA');
select t_ok(t_allowed(save_backup_settings('weekly', 8, 'storage', 8, 'https://other.example', 'k12-backups')), 'Changing the address');
reset role;
select t_ok(_backup_storage_target(:'A') is null, 'stops the copies until a second person approves again');
set role authenticated;
select t_ok(t_allowed(save_backup_settings('daily', 3, 'download', 8)), 'Ava goes back to downloads, daily, 3 copies');
select t_ok(not t_allowed(save_backup_settings('hourly', 3, 'download', 8)), 'An unknown schedule is refused');

-- ===== Running =====
select t_ok(t_allowed(request_backup()), 'Ava runs one now');
select t_ok(not t_allowed(request_backup()), 'Only one at a time');
reset role;
select t_ok(not has_function_privilege('authenticated', '_backup_chunk(uuid, uuid, int, bigint, int)', 'execute'),
            'Signed-in people cannot read export pieces');
select t_ok(has_function_privilege('service_role', '_backup_chunk(uuid, uuid, int, bigint, int)', 'execute'), 'The Edge Function can');

-- The Edge Function, as the service: claim, read every piece, finish.
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
select set_config('k12.org', '', false);
-- The hourly run starts by listing the active districts as the service role itself (supabase/functions/district-backup).
set role service_role;
select count(id) as districts from organizations where status = 'Active' \gset
reset role;
select t_ok(:districts >= 2, 'The Edge Function can list the active districts');
select t_ok(not has_column_privilege('service_role', 'organizations', 'name', 'select'), 'and reads nothing else about them');
select _backup_claim(:'B') is null as b_none \gset
select t_ok(:'b_none', 'District B has nothing queued');
select _backup_claim(:'A') as claim \gset
select t_ok((:'claim'::jsonb ->> 'org_id')::uuid = :'A', 'The claimed backup is District A''s');
select t_ok(jsonb_array_length(:'claim'::jsonb -> 'keys') = 1, 'with its one approved key');
select t_ok(not (:'claim'::jsonb -> 'tables') ? 'connection_tokens' and not (:'claim'::jsonb -> 'tables') ? 'mfa_people'
            and (:'claim'::jsonb -> 'tables') ? 'work_orders', 'Sign-in secrets are left out; records are in');
select (:'claim'::jsonb ->> 'id') as bid \gset

-- Read the whole export, with District B's id set as the session's district to try to fool it.
select set_config('k12.org', :'B', false);
create temp table t_export (chunk jsonb);
do $$
declare c jsonb; nxt jsonb := jsonb_build_object('table', 1, 'offset', 0); org uuid := 'a0000000-0000-0000-0000-000000000001';
        bid uuid := (select id from district_backups where status = 'running' limit 1);
begin
  -- the test reads district_backups as the owner; the export itself runs through _backup_chunk
  loop
    c := _backup_chunk(org, bid, (nxt ->> 'table')::int, (nxt ->> 'offset')::bigint, 500);
    insert into t_export values (c -> 'chunks');
    nxt := c -> 'next';
    exit when nxt is null or jsonb_typeof(nxt) = 'null';
  end loop;
end $$;
select t_ok((select count(*) from t_export) > 1, 'The export comes in pieces');
select t_ok(not exists (select 1 from t_export where chunk::text like '%DISTRICT-B-SECRET%'), 'District B''s rows never appear in District A''s export');
select t_ok(not exists (select 1 from t_export, jsonb_array_elements(chunk) t, jsonb_array_elements_text(t -> 'rows_text') rt, lateral (select rt::jsonb r) x
                         where x.r ->> 'org_id' <> 'a0000000-0000-0000-0000-000000000001'), 'Every row carries District A''s id');
select t_ok(exists (select 1 from t_export where chunk::text like '%District A roof%'), 'District A''s own records are there');
select t_ok(not exists (select 1 from t_export where chunk::text like '%"secret_hash"%' or chunk::text like '%"key_cipher"%'),
            'Credential columns are blanked');
select t_ok(exists (select 1 from t_export, jsonb_array_elements(chunk) t where t ->> 'table' = 'audit_log'), 'The audit log is included');
select t_ok(exists (select 1 from t_export, jsonb_array_elements(chunk) t where t ->> 'table' = 'org_stacks'), 'and which stacks the district has on');

-- A backup id from another district can't be read with District B's id
select set_config('k12.org', '', false);
do $$ begin
  perform _backup_chunk('b0000000-0000-0000-0000-00000000000b', (select id from district_backups where status = 'running' limit 1), 1, 0, 10);
  raise exception 'should not get here';
exception when others then
  if sqlerrm like 'No running backup%' then raise notice 'ok - Another district''s id does not open District A''s backup'; else raise; end if;
end $$;

do $$ begin
  perform _backup_finish('a0000000-0000-0000-0000-000000000001', (select id from district_backups where status = 'running' limit 1),
                         true, 'somewhere/else.k12b', repeat('a', 64), 10, 1, 1, array['X']);
  raise exception 'should not get here';
exception when others then
  if sqlerrm like 'A backup is stored only%' then raise notice 'ok - A backup is stored only in its district''s folder'; else raise; end if;
end $$;
select t_ok(_backup_finish(:'A', :'bid', true, :'A' || '/' || :'bid' || '.k12b', repeat('a', 64), 1234, 500, 9000, array['ABCD-EF01-2345-6789']),
            'The Edge Function finishes it');
select set_config('request.jwt.claims', '', false);

-- ===== Download: fresh code, right role, logged =====
set role authenticated;
select t_as(:'AVA');
select t_ok(not t_allowed(backup_download(:'bid')), 'The System Architect cannot download');
select t_as(:'IVY', 40);
select t_ok(not t_allowed(backup_download(:'bid')), 'Ivy needs a fresh code');
select t_as(:'IVY');
select t_ok(t_allowed(backup_download(:'bid')) and backup_download(:'bid') ->> 'path' = :'A' || '/' || :'bid' || '.k12b', 'Ivy downloads it');
select t_ok((backup_overview() -> 'backups' -> 0 ->> 'downloads')::int >= 1, 'and the download is counted');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'core.backup.download' and outcome = 'Allowed'), 'and logged');
select t_ok(exists (select 1 from notifications where person = :'AVA' and topic = 'core.backup_review'), 'and the others are told');

-- ===== Keeping only so many =====
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
update backup_settings set keep_count = 1 where org_id = :'A';
insert into district_backups (org_id, kind, status, requested_at, finished_at, path) values (:'A', 'on_demand', 'ready', now() - interval '3 days', now() - interval '3 days', 'old');
select t_ok(jsonb_array_length(_backups_to_prune(:'A')) = 1 and _backups_to_prune(:'A') -> 0 ->> 'path' = 'old', 'The oldest copy past the limit goes');

-- ===== Schedule =====
update district_backups set status = 'deleted' where org_id = :'A';
select t_ok(_backups_due(:'A') = 1, 'A daily district with an approved key is due');
select t_ok(_backups_due(:'A') = 0, 'and only once');
select t_ok(_backups_due(:'B') = 0, 'District B, with no key, is not');
select t_ok(not exists (select 1 from district_backups where org_id = :'B'), 'District B, with no key, gets nothing');
