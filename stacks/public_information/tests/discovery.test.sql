-- Public Information Stack, phase 5 (0178): searching records inside K12 Stack, connectors and their two keys, the
-- simulator that never touches a real request, what a search keeps, duplicates, the places a person searches, and the
-- coverage report a closing rests on.
-- Run: core/tests/run.sh stacks/public_information/tests/discovery.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000d1'
\set SPC '00000000-0000-0000-0000-0000000000d2'
\set CLK '00000000-0000-0000-0000-0000000000d3'
\set ARC '00000000-0000-0000-0000-0000000000d4'
\set OUT '00000000-0000-0000-0000-0000000000d5'
\set ORG 'a0000000-0000-0000-0000-000000000001'
select set_config('k12.org', :'ORG', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'CLK'), (:'ARC'), (:'OUT');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Pia Okafor', 'Public Information Officer', 3, 'pia@district.example'), (:'SPC', :'SPC', 'Sol Reyes', 'Records Specialist', 2, 'sol@district.example'),
  (:'CLK', :'CLK', 'Cam Ito', 'Records Clerk', 1, 'cam@district.example'), (:'ARC', :'ARC', 'Ari Chen', 'System Architect', 6, 'ari@district.example'),
  (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('public_information_office', 'Public Information Office', 'department', 'supt', :'DIR'),
  ('t_hr', 'Human Resources (test)', 'department', 'supt', null);
insert into role_assignments (person_id, department_id, role, supervisor) values (:'DIR', 'public_information_office', 'Director', null), (:'SPC', 'public_information_office', 'Specialist', :'DIR'),
  (:'CLK', 'public_information_office', 'Clerk', :'DIR');
update authority_rules set department = 'public_information_office' where action like 'pir.%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;
-- Volatile wrappers, so a check beside a write reads what the write left; and readers of closed tables.
create function pg_temp.disc(p_id uuid) returns jsonb language plpgsql as $$ begin return pir_discovery(p_id); end $$;
create function pg_temp.cov(p_id uuid, p_ref text) returns jsonb language plpgsql as $$ begin return (select x from jsonb_array_elements(pir_discovery(p_id) -> 'coverage') x where x ->> 'ref' = p_ref); end $$;
create function pg_temp.conn() returns jsonb language plpgsql as $$ begin return (select x from jsonb_array_elements(pir_connectors_state() -> 'connectors') x where x ->> 'kind' = 'microsoft_365'); end $$;
create function pg_temp.n(q text) returns bigint language plpgsql as $$ declare r bigint; begin execute q into r; return r; end $$;
alter function pg_temp.n(text) owner to k12_app; alter function pg_temp.n(text) security definer;
create function pg_temp.core_search(a jsonb) returns jsonb language plpgsql as $$ begin return records_search(a); end $$;
alter function pg_temp.core_search(jsonb) owner to k12_app; alter function pg_temp.core_search(jsonb) security definer;
-- District policy as the legal configuration lifecycle would leave it (0069): approved and in effect.
create function pg_temp.policy(v jsonb) returns void language plpgsql as $$
declare vid uuid;
begin
  insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by, decided_at, org_id)
  values ((select coalesce(max(version), 0) + 1 from legal_config_versions), current_legal_baseline(), 'ai.connectors', 'approved', current_date - 1, 'Test', '{}', '00000000-0000-0000-0000-0000000000d1', now(), 'a0000000-0000-0000-0000-000000000001')
  returning id into vid;
  insert into legal_config_values (version_id, setting_key, value, decision_reference, org_id) values (vid, 'ai.connectors', v, 'Test', 'a0000000-0000-0000-0000-000000000001');
end $$;

-- ===== what the software knows =====
select t_ok((select count(*) = 1 from core_providers where kind = 'records_search' and key = 'core.documents' and module = 'core')
        and (select status = 'simulator' from pir_connector_kinds where key = 'microsoft_365') and (select status = 'coming_soon' from pir_connector_kinds where key = 'google_workspace'),
            'Core has one registered records search, and the software knows Microsoft 365 (simulator) and Google Workspace (not built)');
create function pg_temp.wrong(p_args jsonb) returns jsonb language sql security definer as $$ select '{}'::jsonb $$;
do $$ begin
  begin perform _register_provider('records_search', 'core.wrong', 'core', 'pg_temp.wrong(jsonb)'::regprocedure, 'Wrong shape'); raise exception 'took it';
  exception when others then if sqlerrm = 'took it' then raise; end if; end;
end $$;
select t_ok(true, 'A records search of the wrong shape is refused by the registry');
select t_ok(not has_function_privilege('authenticated', 'records_search(jsonb)', 'execute') and not has_function_privilege('authenticated', 'core_documents_search(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'pir_search_finish(uuid, uuid, jsonb)', 'execute') and not has_function_privilege('authenticated', 'pir_connector_checked(uuid, uuid, boolean, text, int, uuid)', 'execute')
        and not has_table_privilege('authenticated', 'pir_found', 'select') and not has_table_privilege('authenticated', 'pir_found', 'insert'),
            'A signed-in person cannot run the core search directly, report a search''s results, report a health check, or write a found item');

set role authenticated;
select pg_temp.as_user(:'CLK');
select (pir_intake(jsonb_build_object('request_text', 'All correspondence about the gym roof warranty, 2025 to today.', 'channel', 'Email', 'received_at', now() - interval '2 hours')) ->> 'id') as r1 \gset
select (pir_intake(jsonb_build_object('request_text', 'Sample request: emails about bus route 14 changes.', 'channel', 'Email', 'received_at', now() - interval '2 hours')) ->> 'id') as r2 \gset
select (pir_intake(jsonb_build_object('request_text', 'The same request about the gym roof, sent twice.', 'channel', 'Email', 'received_at', now() - interval '1 hour')) ->> 'id') as r3 \gset
select (file_document('Gym roof warranty letter', 'correspondence', repeat('a1', 32)) ->> 'id') as d1 \gset
select (file_document('Roofing contract 2025', 'contract', repeat('b2', 32)) ->> 'id') as d2 \gset
select (file_document('Bus route 14 map', 'map', repeat('c3', 32)) ->> 'id') as d3 \gset
select (file_document('Letter asking about the gym roof', 'public_information_request', repeat('d4', 32)) ->> 'id') as d4 \gset
select t_ok(t_allowed(pir_attach_original(:'r1', :'d4')), 'The request''s own letter is filed as its original');
reset role;
update pir_requests set sample = true where id = :'r2';
set role authenticated;

-- ===== records inside K12 Stack =====
select t_ok(not t_allowed(pir_search_records(:'r1', 'roof')), 'A Clerk does not run a search');
select pg_temp.as_user(:'SPC');
select t_ok(pg_temp.cov(:'r1', 'k12') ->> 'state' = 'Open' and (pg_temp.cov(:'r1', 'k12') ->> 'open')::boolean and pg_temp.cov(:'r1', 'k12') ->> 'covers' like '%Filed documents%'
        and (pg_temp.disc(:'r1') -> 'search' ->> 'sources')::int = 1 and (pg_temp.disc(:'r1') -> 'search' ->> 'sources_open')::int = 1,
            'A new request has one source, the records in K12 Stack, and it is open; the report says what that source covers');
select t_ok(not t_allowed(pir_search_records(:'r1', 'ro')) and not t_allowed(pir_search_records(:'r1', repeat('roof ', 80))) and not t_allowed(pir_search_records(:'r1', 'roof', current_date, current_date - 1))
        and not t_allowed(pir_search_records(gen_random_uuid(), 'roof')), 'A search needs real words, not too many, dates in order and a request');
select pir_search_records(:'r1', 'roof') as s1 \gset
select t_ok((:'s1'::jsonb ->> 'found')::int = 2 and (:'s1'::jsonb ->> 'added')::int = 2 and (:'s1'::jsonb ->> 'duplicates')::int = 0 and not (:'s1'::jsonb ->> 'truncated')::boolean,
            'Searching for "roof" finds the two filed documents with it in the title, and not the request''s own letter');
select t_ok(pg_temp.cov(:'r1', 'k12') ->> 'state' = 'Searched' and not (pg_temp.cov(:'r1', 'k12') ->> 'open')::boolean and pg_temp.cov(:'r1', 'k12') ->> 'by' = 'Sol Reyes' and pg_temp.cov(:'r1', 'k12') ->> 'terms' = 'roof'
        and (pg_temp.cov(:'r1', 'k12') ->> 'found')::int = 2 and pg_temp.disc(:'r1') -> 'request' ->> 'status' = 'In progress',
            'The coverage report shows who searched, with what words and what came back, and the request is in progress');
select t_ok(jsonb_array_length(pg_temp.disc(:'r1') -> 'found') = 2 and (select bool_and(f ->> 'source' = 'k12:core.documents' and f ->> 'held_by' = 'Cam Ito') from jsonb_array_elements(pg_temp.disc(:'r1') -> 'found') f)
        and exists (select 1 from jsonb_array_elements(pir_request(:'r1') -> 'history') e where e ->> 'kind' = 'Search run' and e ->> 'detail' like '%"roof"%2 found%'),
            'Each found item says where it came from and who holds it, and the search is in the request''s history');
select t_ok((pir_search_records(:'r1', 'roof warranty') ->> 'found')::int = 1 and (pg_temp.disc(:'r1') -> 'search' ->> 'found')::int = 2,
            'Every word must appear, and an item found twice is kept once');
select t_ok((pir_search_records(:'r1', 'roof', current_date + 1, null) ->> 'found')::int = 0 and (pir_search_records(:'r1', 'roof', current_date - 1, current_date) ->> 'found')::int = 2, 'Dates narrow a search');
select t_ok((pg_temp.core_search('{"terms":"roof","limit":1}') -> 'providers' -> 0 ->> 'more')::boolean and jsonb_array_length(pg_temp.core_search('{"terms":"roof","limit":1}') -> 'rows') = 1,
            'When more match than are listed, the core search says so');
select pg_temp.as_user(:'OUT');
select t_ok(pir_discovery(:'r1') is null and pir_discovery_overview() is null and pir_connectors_state() is null, 'Someone outside the office sees no searches and no connectors');

-- ===== connectors: two keys =====
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(pir_save_connector('microsoft_365', true)), 'A Specialist does not turn a connector on');
select pg_temp.as_user(:'ARC');
select t_ok(not t_allowed(pir_save_connector('google_workspace', true)) and not t_allowed(pir_save_connector('nothing', true))
        and not t_allowed(pir_save_connector('microsoft_365', true, 'simulator', '{"client_secret":"x"}')) and not t_allowed(pir_save_connector('microsoft_365', true, 'simulator', '{"tenant_id":"my secret value"}'))
        and not t_allowed(pir_save_connector('microsoft_365', true, 'live', '{"tenant_id":"t-1"}')) and not t_allowed(pir_save_connector('microsoft_365', true, 'cloud')),
            'The Architect cannot turn on a connector that is not built, enter a credential as a setting, or go live without the tenant and application ids');
select (pir_save_connector('microsoft_365', true, 'simulator') ->> 'id') as c1 \gset
select t_ok(pg_temp.conn() ->> 'status' = 'on' and pg_temp.conn() ->> 'mode' = 'simulator' and pg_temp.conn() ->> 'health' = 'Not checked' and pg_temp.conn() ->> 'set_by' = 'Ari Chen'
        and pg_temp.conn() -> 'reasons' ->> 0 like '%District policy does not list it%' and (pir_connectors_state() ->> 'architect')::boolean,
            'Turned on by the Architect, it is still closed: district policy does not list it');
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(pir_queue_search(:'r2', :'c1', 'mail', 'route 14', null, null, array['otis@district.example']))
        and pg_temp.cov(:'r2', 'connector:' || :'c1' || ':mail') ->> 'state' = 'Open' and pg_temp.cov(:'r2', 'connector:' || :'c1' || ':mail') ->> 'why_not' like '%policy%',
            'A search through it is refused, and the source shows as open with the reason');
reset role;
select pg_temp.policy('{"microsoft_365_discovery":{"data":["mail"]}}');
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(pir_queue_search(:'r2', :'c1', 'files', 'route 14')) and pir_queue_search(:'r2', :'c1', 'files', 'route 14') ->> 'reason' like '%read files%'
        and not t_allowed(pir_queue_search(:'r2', :'c1', 'calendar', 'route 14')), 'Policy lists mail only: files stay closed, and it searches nothing it was not built to');
select t_ok(not t_allowed(pir_queue_search(:'r1', :'c1', 'mail', 'roof', null, null, array['otis@district.example'])) and pir_queue_search(:'r1', :'c1', 'mail', 'roof', null, null, array['otis@district.example']) ->> 'reason' like '%sample%'
        and pg_temp.cov(:'r1', 'connector:' || :'c1' || ':mail') is null,
            'The simulator is never run on a real request, and is not listed as a source of one');
select t_ok(not t_allowed(pir_queue_search(:'r2', :'c1', 'mail', 'route 14')) and not t_allowed(pir_queue_search(:'r2', :'c1', 'mail', 'route 14', null, null, array['not an address']))
        and not t_allowed(pir_queue_search(:'r2', :'c1', 'mail', 'route 14', null, null, (select array_agg('p' || g || '@district.example') from generate_series(1, 51) g))),
            'Mail is searched in named mailboxes: at least one, each an address, no more than fifty');
select (pir_queue_search(:'r2', :'c1', 'mail', 'route 14', null, null, array['Otis@district.example ', 'pia@district.example', 'otis@district.example']) ->> 'id') as q1 \gset
select t_ok(pg_temp.cov(:'r2', 'connector:' || :'c1' || ':mail') ->> 'state' = 'Search running' and (pg_temp.cov(:'r2', 'connector:' || :'c1' || ':mail') ->> 'open')::boolean
        and pg_temp.cov(:'r2', 'connector:' || :'c1' || ':mail') -> 'custodians' = '["otis@district.example", "pia@district.example"]'
        and not t_allowed(pir_queue_search(:'r2', :'c1', 'mail', 'route 14 again', null, null, array['otis@district.example'])),
            'The search waits for the connector service, with each mailbox listed once; a second one does not queue behind it');
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(pir_search_claim(:'q1')), 'A Clerk''s sign-in cannot take a search for the service');
select pg_temp.as_user(:'SPC');
select pir_search_claim(:'q1') as plan \gset
select t_ok(t_allowed(:'plan'::jsonb) and :'plan'::jsonb ->> 'mode' = 'simulator' and :'plan'::jsonb -> 'plan' ->> 'terms' = 'route 14' and :'plan'::jsonb -> 'plan' ->> 'part' = 'mail'
        and jsonb_array_length(:'plan'::jsonb -> 'plan' -> 'custodians') = 2 and :'plan'::jsonb ->> 'org' = :'ORG' and not t_allowed(pir_search_claim(:'q1')),
            'The service takes it once, as a person in the office, and gets the plan: the words, the part, the mailboxes');
reset role;
select pir_search_finish(:'ORG', :'q1', jsonb_build_object('ok', true, 'searched', '[{"where":"otis@district.example","found":2},{"where":"pia@district.example","found":2}]'::jsonb, 'items', jsonb_build_array(
  jsonb_build_object('ref', 'm-otis-1', 'title', 'Route 14 change next week', 'kind', 'Email', 'at', '2026-11-03T14:00:00Z', 'held_by', 'otis@district.example', 'dup_key', 'mid:<a1@sim>', 'meta', '{"from":"pia@district.example"}'::jsonb),
  jsonb_build_object('ref', 'm-pia-1', 'title', 'Route 14 change next week', 'kind', 'Email', 'at', '2026-11-03T14:00:00Z', 'held_by', 'pia@district.example', 'dup_key', 'mid:<a1@sim>', 'meta', '{"from":"pia@district.example"}'::jsonb),
  jsonb_build_object('ref', 'm-otis-2', 'title', 'RE: Route 14 stop at Elm', 'kind', 'Email', 'at', '2026-11-05T09:30:00Z', 'held_by', 'otis@district.example', 'dup_key', 'mid:<a2@sim>'),
  jsonb_build_object('ref', 'm-pia-2', 'title', 'Route 14 map attached', 'kind', 'Email', 'at', '2026-11-06T09:30:00Z', 'held_by', 'pia@district.example', 'dup_key', 'sha256:' || repeat('c3', 32)),
  jsonb_build_object('title', 'An item with no id of its own')))) as fin \gset
select t_ok(:'fin'::jsonb ->> 'status' = 'Done' and (:'fin'::jsonb ->> 'added')::int = 4 and (:'fin'::jsonb ->> 'duplicates')::int = 1, 'The service reports four messages; one is the same message in a second mailbox, and an item with no id is not kept');
set role authenticated;
select t_ok(pg_temp.cov(:'r2', 'connector:' || :'c1' || ':mail') ->> 'state' = 'Searched' and (pg_temp.cov(:'r2', 'connector:' || :'c1' || ':mail') ->> 'simulated')::boolean
        and pg_temp.cov(:'r2', 'connector:' || :'c1' || ':mail') ->> 'name' like '%(simulator)' and pg_temp.conn() ->> 'health' = 'Healthy'
        and exists (select 1 from jsonb_array_elements(pir_request(:'r2') -> 'history') e where e ->> 'kind' = 'Search run' and e ->> 'detail' like '%(simulator)%2 mailboxes%'),
            'The source is searched, marked as a simulator everywhere it shows, and the connector is healthy');
select t_ok((select count(*) = 1 from jsonb_array_elements(pg_temp.disc(:'r2') -> 'found') f where f ->> 'duplicate_of' is not null)
        and (select (f ->> 'copies')::int = 1 from jsonb_array_elements(pg_temp.disc(:'r2') -> 'found') f where f ->> 'title' = 'Route 14 change next week' and f ->> 'duplicate_of' is null)
        and jsonb_array_length(pg_temp.disc(:'r2') -> 'found') = 4 and (select bool_and((f ->> 'sample')::boolean) from jsonb_array_elements(pg_temp.disc(:'r2') -> 'found') f),
            'The duplicate is marked and kept beside the one it copies, and what a simulator found is labelled sample');
select t_ok((pir_search_records(:'r2', 'route 14') ->> 'duplicates')::int = 1 and (pg_temp.disc(:'r2') -> 'search' ->> 'duplicates')::int = 2,
            'A filed document with the same content as an attachment already found is marked as its duplicate, across sources');

-- the same search again keeps nothing twice; a mailbox that cannot be read fails the whole search
select (pir_queue_search(:'r2', :'c1', 'mail', 'route 14', null, null, array['otis@district.example']) ->> 'id') as q2 \gset
select t_ok(t_allowed(pir_search_claim(:'q2')), 'A second search of the same source is taken');
reset role;
select t_ok((pir_search_finish(:'ORG', :'q2', '{"ok":true,"items":[{"ref":"m-otis-1","title":"Route 14 change next week","held_by":"otis@district.example","dup_key":"mid:<a1@sim>"}]}') ->> 'added')::int = 0
        and not t_allowed(pir_search_finish(:'ORG', :'q2', '{"ok":true,"items":[]}')) and not t_allowed(pir_search_finish(:'ORG', gen_random_uuid(), '{"ok":true}')),
            'Found again, an item is not kept twice; a search is reported once');
select pg_temp.policy('{"microsoft_365_discovery":{"data":["mail","files"]}}');
set role authenticated;
select (pir_queue_search(:'r2', :'c1', 'files', 'route 14') ->> 'id') as q3 \gset
select t_ok(t_allowed(pir_search_claim(:'q3')), 'With files listed in policy, a file search is taken');
reset role;
select t_ok(pir_search_finish(:'ORG', :'q3', '{"ok":true,"searched":[{"where":"OneDrive and SharePoint","found":1},{"where":"Transportation site","error":"403 Forbidden"}],"items":[{"ref":"f-1","title":"Route 14.xlsx"}]}') ->> 'status' = 'Failed',
            'One place that could not be read fails the search');
set role authenticated;
select t_ok(pg_temp.cov(:'r2', 'connector:' || :'c1' || ':files') ->> 'state' = 'Search failed' and (pg_temp.cov(:'r2', 'connector:' || :'c1' || ':files') ->> 'open')::boolean
        and pg_temp.cov(:'r2', 'connector:' || :'c1' || ':files') ->> 'failed' like '%403 Forbidden%' and pg_temp.conn() ->> 'health' = 'Failing'
        and not exists (select 1 from jsonb_array_elements(pg_temp.disc(:'r2') -> 'found') f where f ->> 'title' = 'Route 14.xlsx')
        and exists (select 1 from jsonb_array_elements(pir_request(:'r2') -> 'history') e where e ->> 'kind' = 'Search failed' and e ->> 'detail' like '%Nothing from it was kept%'),
            'A failed search keeps nothing, leaves the source open, says why, and marks the connector as failing');
select (pir_queue_search(:'r2', :'c1', 'files', 'route 14') ->> 'id') as q4 \gset
select t_ok(not t_allowed(pir_cancel_search(:'q4', 'no')) and t_allowed(pir_cancel_search(:'q4', 'The connector service is not answering today.')) and not t_allowed(pir_cancel_search(:'q4', 'Cancel it again.'))
        and not t_allowed(pir_cancel_search(:'q1', 'A finished search is not cancelled.')), 'A waiting search is cancelled with a reason; a finished one stands');
select t_ok(pg_temp.cov(:'r2', 'connector:' || :'c1' || ':files') ->> 'state' = 'Search failed' and not t_allowed(pir_search_claim(:'q4')), 'Cancelled, it cannot be taken, and the source is still open');

-- ===== health, and a live connector that has not been proven =====
select pg_temp.as_user(:'OUT');
select t_ok(not t_allowed(pir_connector_ask(:'c1')), 'Someone outside the office cannot ask for a health check');
select pg_temp.as_user(:'SPC');
select t_ok(t_allowed(pir_connector_ask(:'c1')) and pir_connector_ask(:'c1') ->> 'mode' = 'simulator' and pir_connector_ask(:'c1') ->> 'credential' = 'pir:microsoft_365', 'The office can; the service learns where the connector''s credentials are kept, not what they are');
reset role;
select t_ok(pir_connector_checked(:'ORG', :'c1', true, 'The simulator answered.', 12, :'SPC') ->> 'health' = 'Healthy', 'The service reports a check');
set role authenticated;
select pg_temp.as_user(:'ARC');
select t_ok(pg_temp.conn() ->> 'health' = 'Healthy' and (pg_temp.conn() -> 'checks' -> 0 ->> 'simulated')::boolean and pg_temp.conn() -> 'checks' -> 0 ->> 'by' = 'Sol Reyes'
        and not t_allowed(pir_verify_connector(:'c1', 'Searched the superintendent''s mailbox for a known message and it came back.')),
            'The check is in the connector''s log as a simulator check, and a simulator is never verified');
select t_ok(t_allowed(pir_save_connector('microsoft_365', true, 'live', '{"tenant_id":"t-1","client_id":"app-1","region":"US"}')) and pg_temp.conn() ->> 'health' = 'Not checked' and pg_temp.conn() ->> 'verified_at' is null
        and not t_allowed(pir_verify_connector(:'c1', 'Searched the superintendent''s mailbox for a known message and it came back.')),
            'Pointed at a live tenant, it is a different connection: not checked, not verified, and not verifiable until a check against the tenant passes');
select pg_temp.as_user(:'SPC');
select t_ok(pg_temp.cov(:'r1', 'connector:' || :'c1' || ':mail') ->> 'state' = 'Open' and pg_temp.cov(:'r1', 'connector:' || :'c1' || ':mail') ->> 'name' = 'Microsoft 365: mail'
        and (pg_temp.disc(:'r1') -> 'search' ->> 'sources')::int = 3, 'A live connector is a source of every open request: mail and files join the report');
select (pir_queue_search(:'r1', :'c1', 'mail', 'roof warranty', '2025-01-01', null, array['pia@district.example']) ->> 'id') as q5 \gset
select t_ok(t_allowed(pir_search_claim(:'q5')), 'A search of the live tenant is taken');
reset role;
select t_ok(pir_search_finish(:'ORG', :'q5', '{"ok":true,"truncated":true,"searched":[{"where":"pia@district.example","found":1,"more":true}],"items":[{"ref":"live-1","title":"Roof warranty claim","kind":"Email","held_by":"pia@district.example"}]}') ->> 'status' = 'Done'
        and pir_connector_checked(:'ORG', :'c1', true, 'Token issued; the organization answered.', 240, :'ARC') ->> 'health' = 'Healthy', 'It answers, and a check against the tenant passes');
set role authenticated;
select t_ok((pg_temp.cov(:'r1', 'connector:' || :'c1' || ':mail') ->> 'unverified')::boolean and (pg_temp.cov(:'r1', 'connector:' || :'c1' || ':mail') ->> 'truncated')::boolean
        and not (pg_temp.cov(:'r1', 'connector:' || :'c1' || ':mail') ->> 'simulated')::boolean and (pg_temp.disc(:'r1') -> 'search' ->> 'truncated')::int = 1
        and exists (select 1 from jsonb_array_elements(pir_request(:'r1') -> 'history') e where e ->> 'detail' like '%has not been proven%' and e ->> 'detail' like '%held more than it returned%'),
            'Its search is shown as from a connector not yet proven, and as cut short: the source held more than it returned');
select pg_temp.as_user(:'ARC');
select t_ok(not t_allowed(pir_verify_connector(:'c1', 'Looks fine.')) and t_allowed(pir_verify_connector(:'c1', 'Searched pia@district.example for a known message of 2026-11-03; the PIO confirmed the one result.'))
        and pg_temp.conn() ->> 'verified_by' = 'Ari Chen', 'After a passing check the Architect records how it was proven, in words');
select pg_temp.as_user(:'SPC');
select (pir_queue_search(:'r1', :'c1', 'files', 'roof warranty') ->> 'id') as q6 \gset
select t_ok(pg_temp.n(format('select count(*) from pir_searches where id = %L and not unverified and not simulated', :'q6')) = 1 and t_allowed(pir_cancel_search(:'q6', 'Not needed for this request.')),
            'A search asked for after that is not marked unverified');
select pg_temp.as_user(:'ARC');
select t_ok(t_allowed(pir_save_connector('microsoft_365', true, 'live', '{"tenant_id":"t-2","client_id":"app-1"}')) and pg_temp.conn() ->> 'verified_at' is null, 'A different tenant is not the one that was proven');

-- ===== the places a person searches, and explaining a source =====
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(pir_save_source(null, '{"name":"Personnel files, HR vault","holds":"Paper personnel files for current staff."}')), 'A Specialist does not change the list of places');
select pg_temp.as_user(:'DIR');
select t_ok(not t_allowed(pir_save_source(null, '{"name":"HR","holds":"Paper personnel files."}')) and not t_allowed(pir_save_source(null, '{"name":"Personnel files","holds":"x"}'))
        and not t_allowed(pir_save_source(null, '{"name":"Personnel files","holds":"Paper personnel files.","unit":"nowhere"}')), 'A place needs a name, what it holds, and a real unit if one is given');
select (pir_save_source(null, '{"name":"Personnel files, HR vault","holds":"Paper personnel files for current staff.","unit":"t_hr"}') ->> 'id') as p1 \gset
select (pir_save_source(null, '{"name":"Bus camera system","holds":"Video from bus cameras, kept by the vendor for 30 days."}') ->> 'id') as p2 \gset
select t_ok((pg_temp.disc(:'r1') -> 'search' ->> 'sources')::int = 5 and pg_temp.cov(:'r1', 'source:' || :'p1') ->> 'state' = 'Open' and not (pg_temp.cov(:'r1', 'source:' || :'p1') ->> 'can_search')::boolean
        and (select count(*) = 2 from jsonb_array_elements(pir_connectors_state() -> 'sources') s where s ->> 'retired_at' is null),
            'Each place joins every open request''s coverage report as something a person searches');
select t_ok(not t_allowed(pir_set_status(:'r1', 'Closed', 'Nothing was found anywhere.', 'No responsive information'))
        and pir_set_status(:'r1', 'Closed', 'Nothing was found anywhere.', 'No responsive information') ->> 'reason' like '%neither searched nor explained%Bus camera system%Microsoft 365: files%Personnel files, HR vault%',
            'The request is not closed as having nothing responsive while sources are neither searched nor explained; the refusal names them');
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(pir_explain_sources(:'r1', array['source:' || :'p2'], 'Not searched', 'The request is about a roof, not buses.')), 'A Clerk does not explain a source away');
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(pir_explain_sources(:'r1', array['source:' || :'p2'], 'Not searched', 'no')) and not t_allowed(pir_explain_sources(:'r1', array['source:' || :'p2'], 'Skipped', 'The request is about a roof, not buses.'))
        and not t_allowed(pir_explain_sources(:'r1', '{}', 'Not searched', 'The request is about a roof, not buses.')) and not t_allowed(pir_explain_sources(:'r1', array['source:' || gen_random_uuid()], 'Not searched', 'The request is about a roof, not buses.'))
        and not t_allowed(pir_explain_sources(:'r1', array['k12'], 'Not searched', 'It was searched, so this must be refused.')),
            'An explanation needs a reason, a real decision and a real source, and does not replace a search that was run');
select t_ok(t_allowed(pir_explain_sources(:'r1', array['source:' || :'p2', 'connector:' || :'c1' || ':files'], 'Not searched', 'The request is for correspondence about a roof warranty; neither holds any.'))
        and t_allowed(pir_explain_sources(:'r1', array['source:' || :'p1'], 'Searched by a person', 'Lee in HR looked through the vault index on December 8 and found no roof correspondence.')),
            'One explanation can cover two sources; another records that a person searched');
select t_ok(pg_temp.cov(:'r1', 'source:' || :'p2') ->> 'state' = 'Not searched' and not (pg_temp.cov(:'r1', 'source:' || :'p2') ->> 'open')::boolean and pg_temp.cov(:'r1', 'source:' || :'p2') ->> 'by' = 'Sol Reyes'
        and pg_temp.cov(:'r1', 'source:' || :'p2') ->> 'explanation' like '%neither holds any%' and pg_temp.cov(:'r1', 'source:' || :'p1') ->> 'state' = 'Searched by a person'
        and (pg_temp.disc(:'r1') -> 'search' ->> 'sources_open')::int = 0 and (pg_temp.disc(:'r1') -> 'search' ->> 'sources_left_out')::int = 2
        and not (pg_temp.disc(:'r1') -> 'search' ->> 'complete')::boolean,
            'The report shows each decision with who made it and why; with nothing open the sources are covered, and the search is still not called complete without a department''s certification');
select t_ok(t_allowed(pir_explain_sources(:'r1', array['source:' || :'p2'], 'Open again', 'The requestor wrote that bus video of the roof work is wanted too.')) and (pg_temp.cov(:'r1', 'source:' || :'p2') ->> 'open')::boolean
        and t_allowed(pir_explain_sources(:'r1', array['source:' || :'p2'], 'Not searched', 'The vendor confirmed by phone that video from that month is gone.')),
            'A source can be opened again, and explained again; each entry is kept');
select (pir_assign(:'r1', 't_hr', 'Any roof warranty correspondence kept by Human Resources.', null, null, :'DIR') ->> 'id') as a1 \gset
select t_ok(pg_temp.cov(:'r1', 'unit:' || :'a1') ->> 'state' = 'Waiting for the department' and (pg_temp.disc(:'r1') -> 'search' ->> 'sources_open')::int = 1 and (pg_temp.disc(:'r1') -> 'search' ->> 'sources_unexplained')::int = 0
        and not t_allowed(pir_explain_sources(:'r1', array['unit:' || :'a1'], 'Not searched', 'The office cannot answer for a department.')),
            'A department that was asked is a source too, and only it answers for itself');
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(pir_certify(:'a1', '{"places":"The HR shared drive and the vault index.","method":"Searched for roof and warranty, 2025 to today.","found":"Nothing responsive","agree":true}'))
        and pg_temp.cov(:'r1', 'unit:' || :'a1') ->> 'state' = 'Searched by a person' and pg_temp.cov(:'r1', 'unit:' || :'a1') ->> 'reported' = 'Nothing responsive'
        and (pg_temp.disc(:'r1') -> 'search' ->> 'complete')::boolean, 'When it certifies, the report shows what it said, and the search is complete');
select t_ok(not t_allowed(pir_set_status(:'r1', 'Closed', 'Released the two roof documents and one message.', 'Released in part'))
        and t_allowed(pir_review_items(array(select (i ->> 'id')::uuid from jsonb_array_elements(pir_review(:'r1') -> 'items') i), 'Responsive')),
            'It still does not close while what was found has not been reviewed (phase 6); the office reviews it');
select t_ok(t_allowed(pir_set_status(:'r1', 'Closed', 'Released the two roof documents and one message.', 'Released in part')), 'Now the request closes as released');
select t_ok(not t_allowed(pir_search_records(:'r1', 'roof')) and not t_allowed(pir_explain_sources(:'r1', array['source:' || :'p2'], 'Open again', 'After closing, nothing is changed.'))
        and not t_allowed(pir_queue_search(:'r1', :'c1', 'mail', 'roof', null, null, array['pia@district.example'])), 'A closed request is not searched or explained further');
select t_ok(t_allowed(pir_set_status(:'r3', 'Closed', 'The same request as the one before it.', 'Duplicate of another request')), 'A request closed as a duplicate does not rest on a search');

select t_ok(not t_allowed(pir_retire_source(:'p2', 'gone')) and t_allowed(pir_retire_source(:'p2', 'The vendor contract ended; no video is kept any more.')) and not t_allowed(pir_retire_source(:'p2', 'It was already retired once.'))
        and not t_allowed(pir_save_source(:'p2', '{"name":"Bus camera system","holds":"Video from bus cameras."}')), 'A place is retired with a reason, once, and not edited after');
select t_ok(pg_temp.cov(:'r2', 'source:' || :'p2') is null and pg_temp.cov(:'r1', 'source:' || :'p2') ->> 'state' = 'Not searched' and pg_temp.cov(:'r2', 'source:' || :'p1') ->> 'state' = 'Open',
            'A retired place leaves the reports of requests still open, and stays on the one that recorded a decision about it');

-- ===== the screens =====
select t_ok((pir_discovery_overview() -> 'counts' ->> 'open')::int = 1 and (pir_discovery_overview() -> 'counts' ->> 'unexplained')::int = 1 and (pir_discovery_overview() -> 'counts' ->> 'failed')::int = 1
        and (pir_discovery_overview() -> 'requests' -> 0 ->> 'found')::int = 5 and jsonb_array_length(pir_discovery_overview() -> 'recent') >= 8
        and (pir_overview() -> 'counts' ->> 'sources_open')::int = 1 and (pir_overview() -> 'counts' ->> 'connectors_failing')::int = 0,
            'The Discovery screen and the Overview count the requests with a source still open and the searches that failed');
select t_ok((select count(*) = 2 from jsonb_array_elements(pg_temp.disc(:'r2') -> 'found_by_source')) and (pg_temp.disc(:'r1') ->> 'says') like '%does not say that everything was found%',
            'A request''s discovery lists what was found by source, and says plainly what the report is not');
reset role;

-- ===== what is kept stays as it was =====
do $$ begin
  begin update pir_found set title = 'Changed'; raise exception 'edited'; exception when check_violation then null; end;
  begin delete from pir_found; raise exception 'deleted'; exception when check_violation then null; end;
  begin update pir_coverage_notes set explanation = 'Changed afterwards.'; raise exception 'edited'; exception when check_violation then null; end;
  begin delete from pir_connector_checks; raise exception 'deleted'; exception when check_violation then null; end;
end $$;
select t_ok(true, 'A found item, an explanation and a health check are never edited or removed');
select t_ok((select count(*) = 5 from pir_coverage_notes) and (select count(*) = 8 from pir_found) and (select count(*) = 2 from pir_connector_checks)
        and (select count(*) >= 20 from audit_log where action in ('pir.manage', 'pir.sources', 'pir.connector.set') and outcome = 'Denied'), 'Every entry is there, and refusals are logged');
insert into organizations (id, name, slug) values ('b0000000-0000-0000-0000-00000000000d', 'Other ISD (synthetic)', 'other-pir5');
select set_config('k12.org', 'b0000000-0000-0000-0000-00000000000d', false);
select t_ok(pg_temp.n('select count(*) from pir_found') = 0 and pg_temp.n('select count(*) from pir_searches') = 0 and pg_temp.n('select count(*) from pir_connectors') = 0 and pg_temp.n('select count(*) from pir_sources') = 0
        and pg_temp.n('select count(*) from pir_coverage_notes') = 0 and pg_temp.n('select count(*) from pir_connector_kinds') = 2,
            'Another district sees none of it: only the list of connectors the software knows is shared');
