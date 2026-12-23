-- Public Information Stack (0371, 0372): marks and reasons, the released copy, a second person's approval, the private
-- link and its code, the ledger, and the public's own request page.
-- Run: core/tests/run.sh stacks/public_information/tests/release.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000e1'
\set SPC '00000000-0000-0000-0000-0000000000e2'
\set CLK '00000000-0000-0000-0000-0000000000e3'
\set OUT '00000000-0000-0000-0000-0000000000e5'
\set CNS '00000000-0000-0000-0000-0000000000e6'
\set ORG 'a0000000-0000-0000-0000-000000000001'
select set_config('k12.org', :'ORG', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'CLK'), (:'OUT'), (:'CNS');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Pia Okafor', 'Public Information Officer', 3, 'pia@district.example'), (:'SPC', :'SPC', 'Sol Reyes', 'Records Specialist', 2, 'sol@district.example'),
  (:'CLK', :'CLK', 'Cam Ito', 'Records Clerk', 1, 'cam@district.example'), (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example'), (:'CNS', :'CNS', 'Lena Marsh', 'District counsel', 4, 'lena@district.example');
insert into legal_role_holders (person_id, role, assigned_by, reference) values (:'CNS', 'legal_counsel', :'CNS', 'Test');
insert into org_units (id, name, kind, reports_to, head_person) values ('public_information_office', 'Public Information Office', 'department', 'supt', :'DIR'),
  ('t_fac', 'Facilities (test)', 'department', 'supt', null);
insert into role_assignments (person_id, department_id, role, supervisor) values (:'DIR', 'public_information_office', 'Director', null), (:'SPC', 'public_information_office', 'Specialist', :'DIR'),
  (:'CLK', 'public_information_office', 'Clerk', :'DIR');
update authority_rules set department = 'public_information_office' where action like 'pir.%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;

update organizations set kind = 'demo', slug = 'demo' where id = :'ORG';   -- a demo shows the link and the code it would have emailed
insert into org_stacks (org_id, stack_id) values (:'ORG', 'public_information') on conflict do nothing;
create function pg_temp.n(q text) returns bigint language plpgsql as $$ declare r bigint; begin execute q into r; return r; end $$;
alter function pg_temp.n(text) owner to k12_app; alter function pg_temp.n(text) security definer;
create function pg_temp.v(q text) returns text language plpgsql as $$ declare r text; begin execute q into r; return r; end $$;
alter function pg_temp.v(text) owner to k12_app; alter function pg_temp.v(text) security definer;
create function pg_temp.fails(q text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then return true; end $$;
-- a file finished uploading
create function pg_temp.stored(p text) returns text language plpgsql security definer as $$ begin insert into storage.objects (bucket_id, name) values ('public-records', p); return p; end $$;
-- a visitor with no sign-in, who belongs to no district
create function pg_temp.visitor(ip text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claim.sub', '', false); perform set_config('request.jwt.claims', '{}', false); perform set_config('k12.org', '', false);
  perform set_config('request.headers', jsonb_build_object('x-real-ip', ip)::text, false); end $$;
create function pg_temp.set_of(r uuid) returns jsonb language plpgsql as $$ begin return pir_release(r) -> 'sets' -> 0; end $$;
create function pg_temp.file_of(r uuid, t text) returns jsonb language plpgsql as $$ begin return (select f from jsonb_array_elements(pg_temp.set_of(r) -> 'files') f where f ->> 'title' = t); end $$;
grant execute on all functions in schema pg_temp to anon, authenticated;
grant select on storage.objects to authenticated;   -- as on Supabase; the bucket's policies decide which rows

select t_ok(not has_table_privilege('authenticated', 'pir_marks', 'select') and not has_table_privilege('authenticated', 'pir_deliveries', 'select') and not has_table_privilege('authenticated', 'pir_online', 'select')
        and not has_function_privilege('anon', 'pir_release(uuid)', 'execute') and has_function_privilege('anon', 'public_records_open(text, text)', 'execute') and not has_function_privilege('anon', '_pir_by_token(text)', 'execute'),
            'The tables are closed; a visitor reaches only the link''s own functions');

set role authenticated;
select pg_temp.as_user(:'CLK');
select (pir_intake(jsonb_build_object('request_text', 'The field trip roster and the bus contract for the museum trip.', 'channel', 'Email', 'requestor_name', 'Rita Question', 'requestor_email', 'rita@example.org', 'received_at', now() - interval '2 hours')) ->> 'id') as r1 \gset

-- ===== reasons: the baseline's one, and counsel's own =====
select pg_temp.as_user(:'SPC');
select t_ok((select count(*) = 1 and bool_and(x ->> 'citation' like '%552.114%' and x ->> 'says' like '%UNVERIFIED — LEGAL REVIEW REQUIRED%') from jsonb_array_elements(pir_release(:'r1') -> 'reasons') x),
            'The software offers one reason, from the legal baseline, and says what about it was not verified');
select t_ok(not t_allowed(pir_save_withhold_reason('{"label":"A made-up reason","citation":"Tex. Something 1.1","authority":"Another law","reference":"Said so"}')), 'Staff do not add a reason');
select pg_temp.as_user(:'CNS');
select t_ok(pir_app_screen('Release') -> 'actions' @> '[{"id":"reason"}]', 'Counsel is offered the list of reasons on the phone too');
select t_ok(not t_allowed(pir_save_withhold_reason('{"label":"Test reason","citation":"Test citation"}')) and t_allowed(pir_save_withhold_reason('{"label":"Test reason from counsel","citation":"Test citation 1.23","authority":"Previous determination","reference":"Test determination 1"}')),
            'Counsel adds one with the law and what lets the district rely on it');
select x ->> 'key' as mine from jsonb_array_elements(pir_release(:'r1') -> 'reasons') x where x ->> 'key' like 'district:%' \gset
\set BASE 'baseline:R-TX-PIA-005'

-- ===== a set, and marks =====
select pg_temp.as_user(:'CLK');
select t_ok(pir_file_path(:'r1', repeat('a', 64)) is null and not t_allowed(pir_file_add(:'r1', '{}')), 'A Clerk does not prepare a set');
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(pir_file_add(:'r1', jsonb_build_object('title', 'Roster', 'sha256', repeat('a', 64), 'bytes', 900, 'pages', '[{"w":612,"h":792},{"w":612,"h":792}]'::jsonb))), 'A file that never arrived is refused');
select pg_temp.stored(pir_file_path(:'r1', repeat('a', 64))), pg_temp.stored(pir_file_path(:'r1', repeat('b', 64))), pg_temp.stored(pir_file_path(:'r1', repeat('c', 64))), pg_temp.stored(pir_file_path(:'r1', repeat('d', 64))) \gset z_
select (pir_file_add(:'r1', jsonb_build_object('title', 'Roster', 'sha256', repeat('a', 64), 'bytes', 900, 'pages', '[{"w":612,"h":792},{"w":612,"h":792}]'::jsonb)) ->> 'id') as f1 \gset
select (pir_file_add(:'r1', jsonb_build_object('title', 'Contract', 'sha256', repeat('b', 64), 'bytes', 900, 'pages', '[{"w":612,"h":792}]'::jsonb)) ->> 'id') as f2 \gset
select (pir_file_add(:'r1', jsonb_build_object('title', 'Memo', 'sha256', repeat('c', 64), 'bytes', 900, 'pages', '[{"w":612,"h":792}]'::jsonb)) ->> 'id') as f3 \gset
select t_ok(jsonb_array_length(pir_release(:'r1') -> 'sets') = 1 and jsonb_array_length(pg_temp.set_of(:'r1') -> 'files') = 3 and not t_allowed(pir_file_add(:'r1', jsonb_build_object('title', 'Again', 'sha256', repeat('b', 64), 'bytes', 900, 'pages', '[{"w":1,"h":1}]'::jsonb))),
            'Files go into one open set, each once');
select t_ok(not t_allowed(pir_mark_add(:'f1', '[{"page":1,"x":0.1,"y":0.1,"w":0.2,"h":0.05}]')) and not t_allowed(pir_mark_add(:'f1', '[{"page":1,"x":0.1,"y":0.1,"w":0.2,"h":0.05,"reason":"it is private"}]'))
        and not t_allowed(pir_mark_add(:'f1', jsonb_build_array(jsonb_build_object('page', 3, 'x', 0.1, 'y', 0.1, 'w', 0.2, 'h', 0.05, 'reason', :'BASE')))) and not t_allowed(pir_mark_add(:'f1', jsonb_build_array(jsonb_build_object('page', 1, 'x', 0.9, 'y', 0.1, 'w', 0.2, 'h', 0.05, 'reason', :'BASE')))),
            'A mark needs a reason from the list and a place on a page of the file');
select t_ok(t_allowed(pir_mark_add(:'f1', jsonb_build_array(jsonb_build_object('page', 1, 'x', 0.1, 'y', 0.1, 'w', 0.2, 'h', 0.05, 'reason', :'BASE'), jsonb_build_object('page', 2, 'x', 0.1, 'y', 0.1, 'w', 0.2, 'h', 0.05, 'reason', :'mine'),
          jsonb_build_object('page', 1, 'x', 0.5, 'y', 0.5, 'w', 0.2, 'h', 0.05, 'kind', 'phone', 'state', 'Set aside'))))
        and pg_temp.file_of(:'r1', 'Roster') ->> 'treatment' = 'Pictures', 'Marks are kept with their reasons, a suggestion turned down is remembered, and a marked file goes out as pictures');
select t_ok(not t_allowed(pir_file_treat(:'f1', 'As it is')) and t_allowed(pir_file_treat(:'f2', 'As it is')) and not t_allowed(pir_file_treat(:'f3', 'Withheld')) and t_allowed(pir_file_treat(:'f3', 'Withheld', :'mine', 'Test')),
            'A marked file cannot go out as it is, and a withheld file needs a reason');
select pg_temp.set_of(:'r1') ->> 'id' as s1 \gset
select t_ok(pir_set_submit(:'s1') ->> 'reason' like '%Make the released copy of: Roster%', 'A set is not sent for approval without the copy that goes out');
select pg_temp.file_of(:'r1', 'Roster') ->> 'marks_hash' as h1 \gset
select t_ok(pir_app_screen('Release', jsonb_build_object('r', :'r1')) -> 'actions' @> '[{"id":"submit"}]' and pir_app_screen('Release', jsonb_build_object('r', :'r1')) #> '{sections,0,rows,0,files}' @> '[{"which":"mark"},{"which":"original"}]'
        and pir_app_screen('Release', jsonb_build_object('r', :'r1')) #> '{sections,0,rows,2,actions,0,fields}' @> '[{"key":"p_treatment","value":"Withheld"},{"key":"p_reason"}]' and pir_app_screen('Release', jsonb_build_object('r', :'r1'))::text like '%"which": "add"%', 'The phone offers the same steps: add, mark, how it goes out, send for approval');
select t_ok(not t_allowed(pir_released_copy(:'f1', jsonb_build_object('sha256', repeat('a', 64), 'bytes', 800, 'marks', :'h1'))), 'The original is not offered back as the released copy');
select t_ok(t_allowed(pir_released_copy(:'f1', jsonb_build_object('sha256', repeat('d', 64), 'bytes', 800, 'marks', :'h1'))) and pg_temp.file_of(:'r1', 'Roster') ->> 'copy' = 'ready', 'The copy is recorded with its own fingerprint');
select t_ok(t_allowed(pir_mark_add(:'f1', jsonb_build_array(jsonb_build_object('page', 2, 'x', 0.5, 'y', 0.5, 'w', 0.2, 'h', 0.05, 'reason', :'BASE')))) and pg_temp.file_of(:'r1', 'Roster') ->> 'copy' = 'old' and not t_allowed(pir_set_submit(:'s1'))
        and not t_allowed(pir_released_copy(:'f1', jsonb_build_object('sha256', repeat('d', 64), 'bytes', 800, 'marks', :'h1'))), 'A mark added later makes the copy old, and an old copy does not go');
select pg_temp.file_of(:'r1', 'Roster') ->> 'marks_hash' as h2 \gset
select t_ok(t_allowed(pir_released_copy(:'f1', jsonb_build_object('sha256', repeat('d', 64), 'bytes', 800, 'marks', :'h2'))) and t_allowed(pir_set_submit(:'s1', 'Ready')) and not t_allowed(pir_mark_add(:'f1', jsonb_build_array(jsonb_build_object('page', 2, 'x', 0.1, 'y', 0.5, 'w', 0.2, 'h', 0.05, 'reason', :'BASE')))),
            'Once it waits for approval nothing in it changes');
select t_ok(pg_temp.n('select count(*) from notifications where topic = ''public_information.approve''') = 1, 'The office''s head is told, by request number only');

-- ===== a second person =====
select t_ok(not t_allowed(pir_set_decide(:'s1', true)), 'The person who prepared it does not approve it');
select t_ok(not t_allowed(pir_deliver(:'s1')), 'Nothing unapproved is sent');
select pg_temp.as_user(:'OUT');
select t_ok(pir_release(:'r1') is null and pir_ledger() is null and not t_allowed(pir_file_open(:'f1', 'original')) and not t_allowed(pir_set_decide(:'s1', true)) and not pir_storage_access(:'z_stored', false), 'Someone outside the office sees none of it');
select pg_temp.as_user(:'DIR');
select t_ok(pir_set_decide(:'s1', true) ->> 'reason' like '%Not opened yet: Roster, Contract.%', 'The approver opens each file first');
select t_ok(pir_file_open(:'f1', 'released') ->> 'path' like '%' || repeat('d', 64) || '.pdf' and pir_file_open(:'f1', 'original') ->> 'path' like '%' || repeat('a', 64) || '.pdf' and not t_allowed(pir_file_open(:'f3', 'released')), 'Each opens as it will go out; nothing opens of a withheld one');
select t_ok(not t_allowed(pir_set_decide(:'s1', false)) and t_allowed(pir_set_decide(:'s1', false, 'Mark the second phone number.')) and pg_temp.set_of(:'r1') ->> 'status' = 'Draft', 'The approver can send it back, saying why');
select pg_temp.as_user(:'SPC');
select t_ok(t_allowed(pir_set_submit(:'s1')), 'And it comes again');
select pg_temp.as_user(:'DIR');
select pir_file_open(:'f2', 'released') \gset y_
select t_ok(t_allowed(pir_set_decide(:'s1', true)) and pg_temp.set_of(:'r1') ->> 'status' = 'Approved' and length(pg_temp.set_of(:'r1') ->> 'seal') = 64, 'Approved, and sealed');
reset role;
select t_ok(pg_temp.fails(format('update pir_set_files set treatment = ''As it is'' where id = %L', :'f1')) and pg_temp.fails(format('update pir_sets set sealed = ''{}'' where id = %L', :'s1')) and pg_temp.fails('delete from pir_release_log')
        and pg_temp.fails(format('insert into pir_marks (file, request, page, x, y, w, h, reason, origin) values (%L, %L, 1, 0, 0, 0.1, 0.1, ''x'', ''person'')', :'f1', :'r1')) and (select sealed::text not like '%rita%' from pir_sets where id = :'s1'),
            'What was approved cannot be changed by anyone, and the log only grows');

-- ===== the private link =====
set role authenticated;
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(pir_deliver(:'s1')), 'A Clerk does not send records');
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(pir_deliver(:'s1', 'someone@else.example')), 'Another address needs a word on how the requestor gave it');
reset role; select set_config('k12.org', :'ORG', false);
update organizations set kind = 'district' where id = :'ORG';
insert into settings (key, value, basis) values ('email_daily_limit', '0', 'Test') on conflict (org_id, key) do update set value = '0';
set role authenticated;
select t_ok(pir_deliver(:'s1') ->> 'reason' like '%daily email limit%' and pg_temp.set_of(:'r1') #>> '{deliveries,0,state}' = 'Ended' and pg_temp.n('select count(*) from events where name = ''public_information.request.released''') = 0, 'When the email cannot go, it says so and nothing counts as sent');
reset role; select set_config('k12.org', :'ORG', false);
update organizations set kind = 'demo' where id = :'ORG'; update settings set value = '300' where key = 'email_daily_limit';
set role authenticated;
select pir_deliver(:'s1') as sent \gset
select t_ok(t_allowed(:'sent'::jsonb), 'Sent ' || :'sent');
select split_part((:'sent'::jsonb) ->> 'demo_link', '/delivery/', 2) as tok, (:'sent'::jsonb) ->> 'delivery' as dl \gset
select t_ok(length(:'tok') > 90 and pg_temp.n('select count(*) from pir_events where kind in (''Records delivered'', ''Made available'')') = 2 and pg_temp.n('select count(*) from events where name = ''public_information.request.released''') = 1
        and pg_temp.v('select max(to_email) from email_outbox where kind = ''public_records_delivery''') = 'rita@example.org' and pg_temp.n(format('select count(*) from pir_deliveries where token_hash = %L', :'tok')) = 0, 'Sent: a private link goes to the address on the request, the clock hears of it, and the link itself is not kept');
set role anon;
select pg_temp.visitor('203.0.113.9');
select t_ok(public_records_open('nonsense') ->> 'state' = 'invalid' and public_records_open(left(:'tok', 100) || 'x') ->> 'state' = 'invalid', 'A wrong link opens nothing');
select t_ok(public_records_open(:'tok') ->> 'state' = 'prove' and not (public_records_open(:'tok') ? 'files') and public_records_open(:'tok') ->> 'email_hint' = 'r•••@example.org' and not t_allowed(public_records_file(:'tok', null, :'f1')), 'The link alone shows no file and hides the address');
select public_records_send_code(:'tok') ->> 'demo_code' as code \gset
select t_ok(not t_allowed(public_records_send_code(:'tok')) and not t_allowed(public_records_prove(:'tok', '000000x')), 'Codes come a minute apart, and a wrong one is refused');
select public_records_prove(:'tok', :'code') ->> 'pass' as pass \gset
select t_ok(length(:'pass') = 64 and not t_allowed(public_records_prove(:'tok', :'code')), 'The right code works once');
select t_ok(public_records_open(:'tok') ->> 'state' = 'prove' and jsonb_array_length(public_records_open(:'tok', :'pass') -> 'files') = 3 and public_records_open(:'tok', :'pass')::text not like '%rita%', 'Only the browser that gave the code sees the list');
select t_ok(public_records_file(:'tok', :'pass', :'f1') ->> 'path' like '%' || repeat('d', 64) || '.pdf' and (public_records_file(:'tok', :'pass', :'f1') ->> 'pictures')::boolean and not t_allowed(public_records_file(:'tok', :'pass', :'f3')) and not t_allowed(public_records_file(:'tok', :'pass', gen_random_uuid())),
            'It fetches the released copy, never the original, and nothing withheld');
set role authenticated;
select set_config('k12.org', :'ORG', false);
select pg_temp.as_user(:'SPC');
select t_ok((select x ->> 'opens' = '2' and x ->> 'downloads' = '2' and x ->> 'state' = 'Open' from jsonb_array_elements(pg_temp.set_of(:'r1') -> 'deliveries') with ordinality z(x, n) where n = 1) and jsonb_array_length(pir_ledger(:'r1') -> 'rows') = 1
        and pir_ledger(:'r1') #> '{rows,0,files,0,marks}' @> '[{"count":1,"label":"Test reason from counsel"}]' and pir_ledger(:'r1') #>> '{rows,0,files,2,withheld,citation}' = 'Test citation 1.23', 'The ledger says what was given, what was withheld under what, and each opening');
select t_ok(pir_app_screen('Release', jsonb_build_object('r', :'r1')) ->> 'title' like 'Release: %' and pir_app_screen('Release', '{"f":"ledger"}') #>> '{sections,0,rows,0,lines,0,detail}' like 'Withheld: 2 parts: Education record%' , 'The phone shows the same');

-- ===== ended, expired, locked, pulled back =====
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(pir_delivery_end(:'dl', 'No reason')), 'A Clerk does not end a link');
select pg_temp.as_user(:'DIR');
select t_ok(not t_allowed(pir_set_status(:'r1', 'Closed', 'Sent by link', 'Released in full')), 'A request with something withheld is not closed as released in full');
select pir_deliver(:'s1') ->> 'demo_link' as l2 \gset
select split_part(:'l2', '/delivery/', 2) as tok2 \gset
set role anon;
select pg_temp.visitor('203.0.113.9');
select t_ok(public_records_open(:'tok', :'pass') ->> 'state' = 'ended' and public_records_open(:'tok2') ->> 'state' = 'prove', 'A new link ends the last one, open or not');
select public_records_prove(:'tok2', '1'), public_records_prove(:'tok2', '2'), public_records_prove(:'tok2', '3'), public_records_prove(:'tok2', '4'), public_records_prove(:'tok2', '5') \gset w_
select t_ok(public_records_open(:'tok2') ->> 'state' = 'locked' and not t_allowed(public_records_send_code(:'tok2')), 'Five wrong codes lock a link');
reset role; select set_config('k12.org', :'ORG', false);
update pir_deliveries set code_attempts = 0, expires_at = now() - interval '1 minute' where ended_at is null;
select t_ok(public_records_open(:'tok2') ->> 'state' = 'expired', 'A link ends after the days the district set');
update pir_deliveries set expires_at = now() + interval '1 day' where ended_at is null;
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(pir_set_pull_back(:'s1', 'A name was missed')), 'A Specialist does not pull a set back');
select pg_temp.as_user(:'DIR');
select t_ok((pir_set_pull_back(:'s1', 'A name was missed') ->> 'downloads')::int = 2 and public_records_open(:'tok2') ->> 'state' = 'ended' and not t_allowed(pir_deliver(:'s1')), 'Pulling back stops every link and says how often it was downloaded');
select t_ok(pir_ledger(:'r1') #>> '{rows,0,status}' = 'Pulled back' and jsonb_array_length(pir_ledger(:'r1') #> '{rows,0,files}') = 3, 'It stays in the ledger as it was');
-- the Director prepared the next one: counsel approves it
select (pir_file_add(:'r1', jsonb_build_object('title', 'Contract', 'sha256', repeat('b', 64), 'bytes', 900, 'pages', '[{"w":612,"h":792}]'::jsonb)) ->> 'id') as f4 \gset
select pir_file_treat(:'f4', 'As it is'), pg_temp.set_of(:'r1') ->> 'id' as s2 \gset
select t_ok(not t_allowed(pir_set_status(:'r1', 'Closed', 'Sent by link', 'Released in part')) and t_allowed(pir_set_submit(:'s2')) and not t_allowed(pir_set_decide(:'s2', true)), 'A request with a set under way is not closed, and the Director does not approve the Director''s own');
select pg_temp.as_user(:'CNS');
select pir_file_open(:'f4', 'released') \gset y_
select t_ok(t_allowed(pir_set_decide(:'s2', true)) and pg_temp.set_of(:'r1') ->> 'approved_by' = 'Lena Marsh', 'Counsel approves where the office has no other');
reset role;

-- ===== the public page =====
select pg_temp.visitor('198.51.100.4');
set role anon;
select t_ok(not (public_request_page('demo') ->> 'open')::boolean and not t_allowed(public_request_submit('demo', '{"request_text":"The adopted budget for this year."}')) and not (public_request_page('nowhere-isd') ->> 'open')::boolean, 'The page is closed until the district opens it');
reset role; select set_config('k12.org', :'ORG', false);
update settings set value = 'true' where key = 'pir_public_page';
update settings set value = '"Write to the Records Office."' where key = 'pir_public_ways';
select t_ok((select (p ->> 'open')::boolean from jsonb_array_elements(_district_portals() -> 'portals') p where p ->> 'key' = 'records'), 'Turned on, it is in the district''s directory');
select pg_temp.visitor('198.51.100.4');
set role anon;
select t_ok(public_request_page('demo') ->> 'ways' = 'Write to the Records Office.' and not t_allowed(public_request_submit('demo', '{"request_text":"Budget"}')) and not t_allowed(public_request_submit('demo', '{"request_text":"The adopted budget for this year.","email":"nope"}'))
        and not t_allowed(public_request_submit('demo', '{"request_text":"The adopted budget for this year.","website":"http://spam.example"}')) and not t_allowed(public_request_submit('demo', '{"request_text":"The adopted budget for this year.","delivery":"Electronic copies"}')), 'It says what is missing, and turns away a program that fills the hidden box');
select public_request_submit('demo', '{"request_text":"The adopted budget for this year.","email":"Ana@Example.org","delivery":"Electronic copies"}') as filed \gset
select t_ok((:'filed'::jsonb) ->> 'tracking_no' like 'PIR-%-0002' and (:'filed'::jsonb) ->> 'code' ~ '^[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}$', 'A request filed with no account and no name gets its number and a follow code');
select t_ok(public_request_status('demo', (:'filed'::jsonb) ->> 'tracking_no', lower((:'filed'::jsonb) ->> 'code')) ->> 'status' = 'Received'
        and public_request_status('demo', (:'filed'::jsonb) ->> 'tracking_no', (:'filed'::jsonb) ->> 'code')::text !~* 'budget|ana@', 'The number and the code show where it stands, and none of its words');
select t_ok(public_request_status('demo', (:'filed'::jsonb) ->> 'tracking_no', 'AAAA-AAAA-AAAA') = public_request_status('demo', 'PIR-2020-0999', 'AAAA-AAAA-AAAA')
        and public_request_status('demo', regexp_replace((:'filed'::jsonb) ->> 'tracking_no', '2$', '1'), (:'filed'::jsonb) ->> 'code') ->> 'reason' like 'No request matches%', 'A wrong code and a number that does not exist read the same, and one code opens one request');
select public_request_submit('demo', '{"request_text":"Another request, number two."}'), public_request_submit('demo', '{"request_text":"Another request, number three."}'), public_request_submit('demo', '{"request_text":"Another request, number four."}'), public_request_submit('demo', '{"request_text":"Another request, number five."}') as five \gset v_
select t_ok(t_allowed(:'v_five'::jsonb) and public_request_submit('demo', '{"request_text":"Another request, number six."}') ->> 'reason' like '%Your request was not filed. Write to the Records Office.', 'After five in an hour from one address it says so, and says how else to ask');
reset role; select set_config('k12.org', :'ORG', false);
select t_ok((select r.channel = 'Online' and r.entered_by is null and r.requestor_email = 'ana@example.org' and r.coordinator = :'DIR'::uuid and exists (select 1 from legal_holds h where h.source_task = r.task) and exists (select 1 from pir_events e where e.request = r.id and e.kind = 'Received')
               from pir_requests r where r.tracking_no = (:'filed'::jsonb) ->> 'tracking_no')
        and (select count(*) = 5 from notifications where topic = 'public_information.online') and not exists (select 1 from pir_public_hits where who like '%198.51%') and not exists (select 1 from pir_online where follow_hash like '%-%'),
            'It is a request like any other: a coordinator, a task, a hold and a history. No address and no code is kept');
