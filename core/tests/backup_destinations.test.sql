-- 0725 Where a district's backups go: several places, two people to approve each, keys and sign-ins kept encrypted and
-- never shown back, and above all one district never reaching another's places, keys, sign-ins, copies or fetch keys
-- (a release blocker if any of it fails).
-- Run: core/tests/run.sh core/tests/backup_destinations.test.sql
\set A    'a0000000-0000-0000-0000-000000000001'
\set B    'b0000000-0000-0000-0000-00000000000b'
\set BEA  'b0000000-0000-0000-0000-0000000000b1'
\set AVA  '00000000-0000-0000-0000-000000000001'
\set TESS '00000000-0000-0000-0000-000000000013'
\set IVY  '00000000-0000-0000-0000-0000000000c1'
\set ENC  'v1:aXY=:Y2lwaGVy'

-- ===== District B, with a place, a key, a sign-in and a backup of its own =====
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second');
select set_config('k12.org', :'B', false);
insert into auth.users (id, is_anonymous) values (:'BEA', false);
insert into people (id, auth_user_id, full_name, title, level) values (:'BEA', :'BEA', 'Bea Architect', 'System Architect', 6);
insert into backup_destinations (id, kind, label, settings, keep_count, proposed_by, approved_by, approved_at, connected_by, connected_at)
values ('bbbbbbbb-0000-0000-0000-0000000000d1', 'google_drive', 'B-SECRET Drive', '{}', 5, :'BEA', null, null, :'BEA', now()),
       ('bbbbbbbb-0000-0000-0000-0000000000d2', 'backup_computer', 'B-SECRET PC', '{}', 5, :'BEA', null, null, null, null);
update backup_destinations set approved_by = :'AVA', approved_at = now() where org_id = :'B';   -- set as the owner, to have something to reach for
insert into backup_destination_secrets (destination_id, secret_enc) values ('bbbbbbbb-0000-0000-0000-0000000000d1', 'v1:QkJC:Qi1TRUNSRVQ=');
insert into backup_destination_secrets (destination_id, fetch_key_sha256) values ('bbbbbbbb-0000-0000-0000-0000000000d2', repeat('b', 64));
insert into backup_oauth_states (state_sha256, destination_id, verifier_enc, person_id) values (repeat('e', 64), 'bbbbbbbb-0000-0000-0000-0000000000d1', :'ENC', :'BEA');
insert into district_backups (id, org_id, kind, status, requested_at, finished_at, path, sha256, bytes)
values ('bbbbbbbb-0000-0000-0000-0000000000b9', :'B', 'on_demand', 'ready', now(), now(), :'B' || '/bbbbbbbb-0000-0000-0000-0000000000b9.k12b', repeat('b', 64), 10);
select set_config('k12.org', :'A', false);

-- District A: a Director of IT, so two people can set up and approve
insert into auth.users (id, is_anonymous) values (:'IVY', false);
insert into people (id, auth_user_id, full_name, title, level) values (:'IVY', :'IVY', 'Ivy Ng', 'Director of IT', 3);
insert into org_units (id, name, kind, reports_to) values ('technology', 'Information Technology', 'department', 'cto') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'IVY', 'technology', 'Director');

create or replace function t_as(p_sub uuid, p_minutes int default 2) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_sub, 'aal', 'aal2', 'email', 'x@district.example',
    'app_metadata', jsonb_build_object('provider', 'google'),
    'amr', jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now() - make_interval(mins => p_minutes))::bigint)))::text, false)
$$;
grant execute on function t_as(uuid, int) to authenticated;

set role authenticated;

-- ===== Who may set places up =====
select t_as(:'TESS');
select t_ok(not t_allowed(save_backup_destination(null, 'backup_computer', 'Office PC')), 'An AP Manager cannot add a place');
select t_as(:'AVA', 40);
select t_ok(not t_allowed(save_backup_destination(null, 'backup_computer', 'Office PC')), 'A place needs a fresh authenticator code');
select t_as(:'AVA');
select t_ok(not t_allowed(save_backup_destination(null, 'ftp', 'Old FTP')), 'An unknown kind is refused');
select t_ok(not t_allowed(save_backup_destination(null, 's3', 'NAS', '{"endpoint":"http://nas.local","bucket":"k12"}')), 'S3 storage must be https');
select t_ok(not t_allowed(save_backup_destination(null, 's3', 'NAS', '{"endpoint":"https://nas.district.example/x","bucket":"k12"}')), 'and have no path');
select t_ok(not t_allowed(save_backup_destination(null, 'backup_computer', 'PC', '{}', 0)), 'At least one copy is kept');
select t_ok(not t_allowed(save_backup_settings('weekly', 8, 'storage', 8, 'https://nas.district.example', 'k12-backups')),
            'The old single storage setting now points to places');

-- ===== S3: a key, a second person, and a change needs them both again =====
select save_backup_destination(null, 's3', 'District NAS', '{"endpoint":"https://nas.district.example","bucket":"k12-backups","prefix":"k12stack"}', 4) as r \gset
select t_ok(t_allowed(:'r'::jsonb) and :'r'::jsonb ->> 'state' = 'needs_key', 'Ava adds the district NAS; it waits for its access key');
select (:'r'::jsonb ->> 'id') as s3 \gset
select t_ok(not t_allowed(approve_backup_destination(:'s3')), 'Nobody can approve it without a key');
select t_ok(not t_allowed(backup_destination_secret_save(:'s3', 'plain text secret')), 'Only an encrypted key is taken');
select t_ok(t_allowed(backup_destination_secret_save(:'s3', :'ENC')), 'The key is saved (encrypted by the Edge Function first)');
select t_ok(not t_allowed(approve_backup_destination(:'s3')), 'Ava cannot approve her own place');
reset role;
select t_ok(_backup_destinations_due(:'A') = '[]'::jsonb, 'Nothing is sent there before a second person approves');
set role authenticated;
select t_as(:'IVY');
select t_ok((select bool_or((p ->> 'can_approve')::boolean) from jsonb_array_elements(backup_overview() -> 'destinations') p), 'Ivy sees it waiting for her');
select t_ok(t_allowed(approve_backup_destination(:'s3')), 'Ivy approves it');
reset role;
select t_ok(jsonb_array_length(_backup_destinations_due(:'A')) = 1 and _backup_destinations_due(:'A') -> 0 ->> 'secret_enc' = :'ENC', 'Now copies go there');
set role authenticated;
select t_as(:'AVA');
select t_ok(t_allowed(save_backup_destination(:'s3', 's3', 'District NAS', '{"endpoint":"https://other.example","bucket":"k12-backups"}', 4)), 'Ava changes the address');
reset role;
select t_ok(_backup_destinations_due(:'A') = '[]'::jsonb and not exists (select 1 from backup_destination_secrets where destination_id = :'s3'),
            'which stops the copies and drops the old key until both steps are done again');
set role authenticated;
select t_ok(t_allowed(backup_destination_secret_save(:'s3', :'ENC')), 'Ava saves the key again');
select t_as(:'IVY');
select t_ok(t_allowed(approve_backup_destination(:'s3')), 'Ivy approves again');
select t_ok(t_allowed(set_backup_destination_enabled(:'s3', false)), 'Ivy pauses it');
reset role;
select t_ok(_backup_destinations_due(:'A') = '[]'::jsonb, 'A paused place gets nothing');
set role authenticated;
select t_ok(t_allowed(set_backup_destination_enabled(:'s3', true)), 'and resumes it');

-- ===== A backup computer: a fetch key shown once, only its hash kept =====
select t_as(:'AVA');
select save_backup_destination(null, 'backup_computer', 'Library server, USB drive', '{}', 10) ->> 'id' as pc \gset
select new_backup_fetch_key(:'pc') as fk \gset
select t_ok(t_allowed(:'fk'::jsonb) and :'fk'::jsonb ->> 'fetch_key' ~ ('^k12bf1\.' || :'A' || '\.' || :'pc' || '\.[0-9a-f]{64}$'), 'Ava makes a fetch key for it');
select (:'fk'::jsonb ->> 'fetch_key') as key \gset
select t_ok(not (backup_overview()::text like '%' || right(:'key', 64) || '%'), 'The key is never shown again');
select t_as(:'IVY');
select t_ok(t_allowed(approve_backup_destination(:'pc')), 'Ivy approves the backup computer');
reset role;
select encode(sha256(convert_to(:'key', 'UTF8')), 'hex') as ksha \gset
select t_ok(not exists (select 1 from backup_destination_secrets where fetch_key_sha256 = :'key' or secret_enc = :'key'), 'Only the key''s hash is stored');
select t_ok(_backup_fetch_next(:'A', :'pc', :'ksha') ->> 'allowed' = 'true' and _backup_fetch_next(:'A', :'pc', :'ksha') -> 'backup' = 'null'::jsonb,
            'With no backup yet, the computer is told there is nothing new');
insert into district_backups (id, org_id, kind, status, requested_at, finished_at, path, sha256, bytes)
values ('aaaaaaaa-0000-0000-0000-0000000000a9', :'A', 'on_demand', 'ready', now(), now(), :'A' || '/aaaaaaaa-0000-0000-0000-0000000000a9.k12b', repeat('a', 64), 20);
select t_ok(_backup_fetch_next(:'A', :'pc', :'ksha') ->> 'backup' = 'aaaaaaaa-0000-0000-0000-0000000000a9', 'It gets District A''s newest backup');
select t_ok(_backup_fetch_next(:'A', :'pc', :'ksha') ->> 'name' ~ '^k12stack-backup-\d{8}-\d{4}-aaaaaaaa\.k12b$', 'under a name it can sort');
select t_ok(_backup_fetch_done(:'A', :'pc', :'ksha', 'aaaaaaaa-0000-0000-0000-0000000000a9', true), 'and reports it saved');
select t_ok(_backup_fetch_next(:'A', :'pc', :'ksha') -> 'backup' = 'null'::jsonb, 'so it is not offered again');
select t_ok((select ok from backup_copies where destination_id = :'pc' order by at desc limit 1), 'The copy is recorded');

-- ===== Google Drive or OneDrive: a one-use sign-in, within fifteen minutes =====
set role authenticated;
select t_as(:'AVA');
select save_backup_destination(null, 'google_drive', 'District Google Drive', '{}', 6) ->> 'id' as gd \gset
select t_ok(not t_allowed(backup_oauth_begin(:'gd', 'not-a-hash', :'ENC')), 'A sign-in needs a proper state');
select t_ok(t_allowed(backup_oauth_begin(:'gd', repeat('1', 64), :'ENC')), 'Ava starts the Google sign-in');
select t_ok(not t_allowed(approve_backup_destination(:'gd')), 'It cannot be approved before someone signs in');
reset role;
select t_ok(_backup_oauth_finish(:'B', repeat('1', 64)) is null, 'District B''s id does not finish District A''s sign-in');
select t_ok(_backup_oauth_finish(:'A', repeat('1', 64)) ->> 'destination' = :'gd', 'The right district and state finish it');
select t_ok(_backup_oauth_finish(:'A', repeat('1', 64)) is null, 'but only once');
insert into backup_oauth_states (state_sha256, destination_id, verifier_enc, person_id, created_at) values (repeat('2', 64), :'gd', :'ENC', :'AVA', now() - interval '20 minutes');
select t_ok(_backup_oauth_finish(:'A', repeat('2', 64)) is null, 'and not after fifteen minutes');
select t_ok(not _backup_destination_connected(:'B', :'gd', :'ENC', :'BEA'), 'District B cannot attach a sign-in to District A''s place');
select t_ok(_backup_destination_connected(:'A', :'gd', :'ENC', :'AVA'), 'The sign-in is saved');
set role authenticated;
select t_as(:'IVY');
select t_ok(t_allowed(approve_backup_destination(:'gd')), 'and a second person approves it');
reset role;
select t_ok(jsonb_array_length(_backup_destinations_due(:'A')) = 2, 'Both the NAS and the Drive now get each backup');
select t_ok(_backup_destination_result(:'A', :'gd', 'aaaaaaaa-0000-0000-0000-0000000000a9', false, null, 'The Google Drive sign-in has expired', 'v1:TkVX:bmV3'),
            'A failed copy is recorded');
select t_ok((select last_error from backup_destinations where id = :'gd') like 'The Google Drive sign-in%', 'with its reason on the place');
select t_ok(exists (select 1 from notifications where topic = 'core.backup_failed' and person in (:'AVA', :'IVY')), 'and the backup administrators are told');

-- ===== Release blocker: District A never reaches District B's places =====
select t_ok(not exists (select 1 from jsonb_array_elements(_backup_destinations_due(:'A')) p where p ->> 'id' like 'bbbbbbbb%'), 'District B''s places are not in District A''s list');
select t_ok(not _backup_destination_result(:'A', 'bbbbbbbb-0000-0000-0000-0000000000d1', 'aaaaaaaa-0000-0000-0000-0000000000a9', true), 'A result for District B''s place under A is refused');
select t_ok(not _backup_destination_result(:'A', :'gd', 'bbbbbbbb-0000-0000-0000-0000000000b9', true), 'and so is a result naming District B''s backup');
select t_ok(_backup_fetch_next(:'A', 'bbbbbbbb-0000-0000-0000-0000000000d2', repeat('b', 64)) ->> 'allowed' = 'false', 'District B''s fetch key does not work as District A');
select t_ok(_backup_fetch_next(:'B', :'pc', :'ksha') ->> 'allowed' = 'false', 'District A''s fetch key does not work as District B');
select t_ok(_backup_fetch_next(:'A', :'pc', repeat('b', 64)) ->> 'allowed' = 'false', 'nor a wrong key');
select t_ok(not _backup_fetch_done(:'A', :'pc', :'ksha', 'bbbbbbbb-0000-0000-0000-0000000000b9', true), 'District A''s computer cannot claim District B''s backup');
select t_ok(_backup_oauth_finish(:'A', repeat('e', 64)) is null, 'District B''s sign-in state does not finish as District A');
select set_config('request.jwt.claims', '', false);
set role authenticated;
select t_as(:'AVA');
select t_ok(not (backup_overview()::text like '%B-SECRET%'), 'District A''s overview shows nothing of District B');
select t_ok(not t_allowed(approve_backup_destination('bbbbbbbb-0000-0000-0000-0000000000d1')), 'District A cannot approve District B''s place');
select t_ok(not t_allowed(set_backup_destination_enabled('bbbbbbbb-0000-0000-0000-0000000000d1', false)), 'or pause it');
select t_ok(not t_allowed(remove_backup_destination('bbbbbbbb-0000-0000-0000-0000000000d1')), 'or remove it');
select t_ok(not t_allowed(save_backup_destination('bbbbbbbb-0000-0000-0000-0000000000d1', 'google_drive', 'Hijack')), 'or change it');
select t_ok(not t_allowed(new_backup_fetch_key('bbbbbbbb-0000-0000-0000-0000000000d2')), 'or make a fetch key for it');
select t_ok(not t_allowed(backup_oauth_begin('bbbbbbbb-0000-0000-0000-0000000000d1', repeat('3', 64), :'ENC')), 'or sign in to it');
select t_ok((select count(*) from backup_destinations) = 0 and (select count(*) from backup_destination_secrets) = 0
            and (select count(*) from backup_copies) = 0 and (select count(*) from backup_oauth_states) = 0,
            'Signed-in people read none of these tables directly, in any district');
select t_ok(not (backup_overview()::text ~ '(v1:[A-Za-z0-9+/=]+:|"secret_enc"|"fetch_key_sha256"|verifier)'), 'The overview never carries a key, a sign-in or a hash');
reset role;
select t_ok((select count(*) from backup_destinations where org_id = :'B') = 2 and (select approved_by from backup_destinations where id = 'bbbbbbbb-0000-0000-0000-0000000000d1') = :'AVA',
            'District B''s places are untouched');
select t_ok((select secret_enc from backup_destination_secrets where destination_id = 'bbbbbbbb-0000-0000-0000-0000000000d1') = 'v1:QkJC:Qi1TRUNSRVQ=', 'and so is its sign-in');

-- ===== Only the Edge Function runs the service side =====
select t_ok(not has_function_privilege('authenticated', '_backup_destinations_due(uuid)', 'execute')
        and not has_function_privilege('authenticated', '_backup_fetch_next(uuid, uuid, text)', 'execute')
        and not has_function_privilege('authenticated', '_backup_oauth_finish(uuid, text)', 'execute')
        and not has_function_privilege('anon', '_backup_fetch_next(uuid, uuid, text)', 'execute')
        and not has_function_privilege('authenticated', '_backup_destination_connected(uuid, uuid, text, uuid)', 'execute'),
        'Signed-in people and visitors cannot call the service side');
select t_ok(has_function_privilege('service_role', '_backup_destinations_due(uuid)', 'execute'), 'The Edge Function can');

-- ===== Remove, and what is logged =====
set role authenticated;
select t_as(:'AVA');
select t_ok(t_allowed(remove_backup_destination(:'gd')), 'Ava removes the Drive');
reset role;
select t_ok(not exists (select 1 from backup_destination_secrets where destination_id = :'gd'), 'and its sign-in is deleted');
select t_ok(jsonb_array_length(_backup_destinations_due(:'A')) = 1, 'Only the NAS gets copies now');
select t_ok((select count(*) from backup_events where org_id = :'A' and action in ('place_added', 'place_changed', 'place_key', 'place_approved', 'place_paused',
             'place_resumed', 'place_removed', 'place_signed_in', 'place_sign_in_started')) >= 10, 'Every change is in the backup log');
select t_ok(exists (select 1 from backup_events where org_id = :'A' and action = 'copied') and exists (select 1 from backup_events where org_id = :'A' and action = 'copy_failed'),
            'and so is every copy, good or failed');
select t_ok(exists (select 1 from audit_log where action = 'core.backup.approve' and outcome = 'Allowed'), 'Approvals are in the audit log');

-- ===== At most six places =====
set role authenticated;
select t_as(:'AVA');
select save_backup_destination(null, 'backup_computer', 'Spare ' || g) from generate_series(1, 4) g;   -- with the NAS and the library server, six
select t_ok(not t_allowed(save_backup_destination(null, 'backup_computer', 'One too many')), 'A district keeps at most six places');
