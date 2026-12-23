-- Trustees open the papers in a published packet, closed-session papers go only to the trustees named, and policy is read
-- by every staff member and, when marked public, by anyone (0362)
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_board_desk.sql
\i supabase/seed/demo_board_desk.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fc', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fc", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fc', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
\set W 'b7000000-0000-4000-8000-000000000001'
\set STUDY 'b7000000-0000-4000-8000-0000000000d1'
-- Two people who sign in with a confirmed email and are not staff: a trustee, and someone who is not one
insert into auth.users (id, email, email_confirmed_at) values ('e0000000-0000-0000-0000-0000000000a1', 'elena.whitfield@trustees.example', now()), ('e0000000-0000-0000-0000-0000000000a2', 'priya.nandakumar@trustees.example', now()), ('e0000000-0000-0000-0000-0000000000a3', 'someone@else.example', now());
create function pg_temp.signed(p_n int, p_email text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', jsonb_build_object('sub', 'e0000000-0000-0000-0000-0000000000a' || p_n, 'role', 'authenticated', 'email', p_email)::text, false); perform set_config('k12.org', '', false); end $$;
select slug from organizations where id = 'a0000000-0000-0000-0000-000000000001' \gset
select id as pk from board_packets where meeting = :'W' \gset
select id as closed from closed_papers where sample \gset

-- ===== the papers of an open packet =====
select pg_temp.signed(1, 'elena.whitfield@trustees.example');
select t_ok(not trustee_file_access('a0000000-0000-0000-0000-000000000001/x.pdf'), 'An account that is not linked to a trustee reads no file');
select t_ok(link_trustee_account(:'slug') ->> 'linked' = 'true', 'A trustee signs in');
select set_config('k12.org', '', false);
select trustee_packet(:'slug', :'pk') as p \gset
select t_ok((select bool_and((d ->> 'file')::boolean) from jsonb_array_elements(:'p'::jsonb -> 'items') i, jsonb_array_elements(i -> 'documents') d), 'The packet says which papers can be opened');
select t_ok(trustee_paper(:'slug', :'pk', :'STUDY') @> '{"allowed": true, "bucket": "district-documents", "path": "sample:board-boundary-study.pdf", "name": "Attendance boundary study (demo).pdf"}', 'A trustee opens a paper in it');
select t_ok(pg_temp.said(trustee_paper(:'slug', :'pk', (select id from documents where storage_path like 'sample:%' and id::text not like 'b7%' limit 1))) = 'That paper is not in this packet.' or not exists (select 1 from documents where storage_path like 'sample:%' and id::text not like 'b7%'), 'and only a paper in it');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select opens from board_paper_opens where document = :'STUDY') = 5, 'It is counted');
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'board_paper_opens' and column_name in ('member', 'person')), 'and no name is kept');
-- a stored file, read through the storage rule
insert into documents (id, title, kind, sha256, storage_path) values ('b7000000-0000-4000-8000-0000000000f1', 'Stored', 'board_item', repeat('ab', 32), 'a0000000-0000-0000-0000-000000000001/' || repeat('ab', 32) || '.pdf'), ('b7000000-0000-4000-8000-0000000000f2', 'Not in a packet', 'board_item', repeat('cd', 32), 'a0000000-0000-0000-0000-000000000001/' || repeat('cd', 32) || '.pdf');
update board_packet_items set documents = documents || jsonb_build_array(jsonb_build_object('id', 'b7000000-0000-4000-8000-0000000000f1', 'title', 'Stored', 'sha256', repeat('ab', 32))) where packet = :'pk' and position = 1;
select set_config('k12.org', '', false);
select t_ok(trustee_file_access('a0000000-0000-0000-0000-000000000001/' || repeat('ab', 32) || '.pdf'), 'The file rule lets a trustee read a paper in a published packet');
select t_ok(coalesce(current_setting('k12.org', true), '') = '', 'and leaves the sign-in as it was');
select t_ok(not trustee_file_access('a0000000-0000-0000-0000-000000000001/' || repeat('cd', 32) || '.pdf'), 'and no other document of the district');
select pg_temp.signed(3, 'someone@else.example');
select t_ok(not trustee_file_access('a0000000-0000-0000-0000-000000000001/' || repeat('ab', 32) || '.pdf') and pg_temp.said(trustee_paper(:'slug', :'pk', :'STUDY')) = 'Sign in as a trustee.', 'Someone who is not a trustee reads nothing');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update board_packets set status = 'Withdrawn' where id = :'pk';
select pg_temp.signed(1, 'elena.whitfield@trustees.example');
select t_ok(not trustee_file_access('a0000000-0000-0000-0000-000000000001/' || repeat('ab', 32) || '.pdf') and not (trustee_paper(:'slug', :'pk', :'STUDY') ->> 'allowed')::boolean, 'A withdrawn packet closes its papers');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update board_packets set status = 'Published' where id = :'pk';
select pg_temp.as_('board_specialist');
select t_ok((governance_packet(:'pk') -> 'items' -> 0 -> 'documents' -> 0 ->> 'opens')::int = 5, 'Board Services sees how many times, never who');
select t_ok((board_paper(:'pk', :'STUDY') ->> 'allowed')::boolean, 'and opens the paper itself');
select pg_temp.as_('campus_teacher');
select t_ok(not (board_paper(:'pk', :'STUDY') ->> 'allowed')::boolean, 'A teacher does not');

-- ===== closed-session papers =====
select pg_temp.signed(1, 'elena.whitfield@trustees.example');
select t_ok(jsonb_array_length(trustee_home(:'slug') -> 'closed_papers') = 1, 'A trustee it was released to sees the closed-session paper');
select t_ok((trustee_closed_paper(:'slug', :'closed') ->> 'allowed')::boolean, 'and opens it');
select pg_temp.signed(2, 'priya.nandakumar@trustees.example'); select link_trustee_account(:'slug'); select set_config('k12.org', '', false);
select t_ok(jsonb_array_length(trustee_home(:'slug') -> 'closed_papers') = 0 and pg_temp.said(trustee_closed_paper(:'slug', :'closed')) like 'That paper is not open to you%', 'A trustee it was not released to does not see that it exists');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select pg_temp.as_('board_specialist');
select t_ok(not (file_closed_paper((select item from closed_papers limit 1), 'X', repeat('ef', 32), 'x') ->> 'allowed')::boolean, 'A Specialist files no closed-session paper');
select t_ok(not (governance_app_screen('Closed papers') ->> 'allowed')::boolean, 'and has no such screen');
select pg_temp.as_('board_secretary');
select board_file_path('closed', (select item from closed_papers limit 1), repeat('ef', 32), 'pdf') as bp \gset
select t_ok(:'bp'::jsonb ->> 'bucket' = 'board-files', 'A Manager is given a private place for the file, apart from the document store');
select t_ok(pg_temp.said(board_file_path('closed', (select id from agenda_items where meeting = :'W' and action_type = 'discussion'), repeat('ef', 32), 'pdf')) = 'Choose an item in a closed section.', 'only for an item in a closed section');
select t_ok(board_file_access(:'bp'::jsonb ->> 'path', true) and not board_file_access(:'bp'::jsonb ->> 'path', false), 'They may put it there, and filing it is not reading it');
select file_closed_paper((select item from closed_papers limit 1), 'Appraisal', repeat('ef', 32), :'bp'::jsonb ->> 'path') as cp \gset
select t_ok((:'cp'::jsonb ->> 'allowed')::boolean, 'It is filed');
select t_ok(pg_temp.said(release_closed_paper((:'cp'::jsonb ->> 'id')::uuid, array[(select id from board_members where name like 'Elena%')])) = 'Someone other than the person who filed it releases it.', 'No one releases a paper they filed');
select t_ok(pg_temp.said(open_closed_paper((:'cp'::jsonb ->> 'id')::uuid, 'x')) like 'Say why%', 'Staff say why before they open one');
select t_ok((open_closed_paper((:'cp'::jsonb ->> 'id')::uuid, 'Checking the appraisal') ->> 'allowed')::boolean, 'With a reason it opens');
select t_ok(board_file_access(:'bp'::jsonb ->> 'path', false), 'and then the file rule lets them, for five minutes');
select t_ok((select count(*) from closed_paper_log where paper = (:'cp'::jsonb ->> 'id')::uuid and action = 'Opened' and purpose = 'Checking the appraisal') = 1, 'The look is logged');
update closed_papers set filed_by = null where id = (:'cp'::jsonb ->> 'id')::uuid;
select t_ok((release_closed_paper((:'cp'::jsonb ->> 'id')::uuid, array[(select id from board_members where name like 'Priya%')]) ->> 'released')::int = 1, 'It is released to one trustee by name');
select pg_temp.signed(2, 'priya.nandakumar@trustees.example');
select t_ok(board_file_access(:'bp'::jsonb ->> 'path', false), 'who may read the file');
select pg_temp.signed(1, 'elena.whitfield@trustees.example');
select t_ok(not board_file_access(:'bp'::jsonb ->> 'path', false), 'and no other trustee may');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update board_meetings set meeting_date = current_date - 2 where id = :'W';
select t_ok(not _gov_closed_paper_open(:'closed', (select id from board_members where name like 'Elena%')), 'It closes when the meeting day is over');
update board_meetings set meeting_date = current_date + 16 where id = :'W';
update settings set value = 'false' where key = 'governance_closed_papers';
select t_ok(not _gov_closed_paper_open(:'closed', (select id from board_members where name like 'Elena%')), 'and nothing is open while the district has it off');
select t_ok((select count(*) from settings where key in ('governance_closed_papers', 'grievance_intake') and org_id <> 'a0000000-0000-0000-0000-000000000001' and value <> 'false') = 0, 'which is how a real district starts');

-- ===== policy =====
select pg_temp.as_('campus_teacher');
select t_ok(jsonb_array_length(district_policies() -> 'policies') = 7, 'A teacher reads every adopted policy');
select t_ok(length(district_policy((select id from board_policies where code = 'CV')) ->> 'body') > 5 and district_policy((select id from board_policies where code = 'CV')) ->> 'adopted_on' is not null, 'with its text and the day it was adopted');
select t_ok(jsonb_array_length(district_policies('wellness') -> 'policies') >= 1 and jsonb_array_length(district_policies('zzzz') -> 'policies') = 0, 'and searches them');
select t_ok((governance_app_screen('District policies') ->> 'allowed')::boolean and governance_app_screen('District policies', (select id::text from board_policies where code = 'CV'))::text like '%The policy%', 'on the website and the phone alike');
select t_ok(exists (select 1 from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s where s ->> 'screen' = 'District policies'), 'It is on their list of screens');
select t_ok(not (set_policy_public(array[(select id from board_policies where code = 'CV')], true) ->> 'allowed')::boolean, 'A teacher puts none on the public page');
select set_config('request.jwt.claims', '', false); select set_config('k12.org', '', false);
select id as dec from board_policies where code = 'CV' and org_id = 'a0000000-0000-0000-0000-000000000001' \gset
select set_config('k12.org', '', false); set role anon;
select public_policies(:'slug') as all_, public_policies(:'slug', 'change order') as found_, public_policy(:'slug', :'dec') as private_ \gset
select public_policy(:'slug', (:'all_'::jsonb -> 'policies' -> 0 ->> 'id')::uuid) as one_ \gset
reset role;
select t_ok(jsonb_array_length(:'all_'::jsonb -> 'policies') = 5, 'Anyone reads the five marked public, with no sign-in');
select t_ok(:'all_' not like '%"CV"%' and :'found_' not like '%"CV"%', 'and nothing of the others, by search or by list');
select t_ok((:'one_'::jsonb ->> 'allowed')::boolean, 'One opens');
select t_ok(pg_temp.said(:'private_') like 'That policy is not on the public page%', 'A private one does not, by its address either');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select pg_temp.as_('board_secretary');
select t_ok((set_policy_public(array[:'dec'::uuid], true) ->> 'changed')::int = 1 and governance_app_screen('Policies', :'dec')::text like '%Take it off the public page%', 'Board Services puts a policy on the page, from the website or the phone');
select t_ok((district_portals(:'slug') -> 'portals') @> '[{"key": "policies", "open": true}]', 'The page is in the district''s list of public pages');
select set_config('request.jwt.claims', '', false), set_config('k12.org', '', false); set role anon;
select public_board_screen(:'slug', 'Policies') as pp, public_board_screen(:'slug', 'Policies', :'dec') as p1, public_board_screen(:'slug', 'Trustee') as pt, public_board_screen(:'slug', 'Packet', :'dec') as pk0, public_board_screen('no-such-district', 'Policies') as pn \gset
reset role;
select t_ok(:'pp' like '%"screen": "Policies"%' and (:'p1'::jsonb ->> 'allowed')::boolean and not (:'pn'::jsonb ->> 'allowed')::boolean, 'The phone reads the same public pages with no sign-in');
select t_ok(:'pt'::jsonb ->> 'signin' is not null and :'pt'::jsonb -> 'sections' = '[]' and not (:'pk0'::jsonb ->> 'allowed')::boolean, 'and a stranger is shown a sign-in where the trustee portal would be, and nothing of it');

-- ===== the demo =====
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false); select pg_temp.as_('board_secretary');
select t_ok(start_demo('board_secretary') ->> 'sandbox' is not null, 'A visitor opens the demo');
select set_config('k12.org', '', false);
select trustee_home('demo') as h \gset
select t_ok((:'h'::jsonb ->> 'trustee')::boolean and :'h'::jsonb -> 'member' ->> 'office' = 'President', 'and sees the trustee portal as its President, in their own copy');
select t_ok((select count(*) from jsonb_array_elements(:'h'::jsonb -> 'meetings') m where m -> 'packet' ->> 'id' is not null) = 1, 'with a packet to open');
select (select m -> 'packet' ->> 'id' from jsonb_array_elements(:'h'::jsonb -> 'meetings') m where m -> 'packet' ->> 'id' is not null) as spk \gset
select t_ok((trustee_paper('demo', :'spk', ((trustee_packet('demo', :'spk') -> 'items' -> 0 -> 'documents' -> 0) ->> 'id')::uuid) ->> 'allowed')::boolean, 'and its papers open in the copy too');
select public_board_screen('demo', 'Trustee') as pt, public_board_screen('demo', 'Packet', :'spk') as pk1 \gset
select t_ok(:'pt'::jsonb -> 'sections' -> 0 -> 'rows' @> jsonb_build_array(jsonb_build_object('open', jsonb_build_object('screen', 'Packet', 'ref', :'spk'))) and :'pt' like '%Closed-session papers%' and :'pt' like '%ask_trustee_question%', 'The phone draws the trustee portal: the packet, a place for closed-session papers, and a question');
select t_ok((select count(*) from jsonb_array_elements(:'pk1'::jsonb -> 'sections' -> 0 -> 'rows') r, jsonb_array_elements(r -> 'actions') a where a ->> 'call' = 'trustee_paper' and a ->> 'kind' = 'paper') >= 2, 'and the packet with a button to open each paper');
insert into auth.users (id, is_anonymous) values ('e0000000-0000-0000-0000-0000000000a9', true);
select set_config('request.jwt.claims', '{"sub": "e0000000-0000-0000-0000-0000000000a9", "role": "authenticated", "is_anonymous": true}', false), set_config('k12.org', '', false);
select t_ok(not (trustee_home(:'slug') ->> 'trustee')::boolean, 'Someone with no copy of their own is no trustee');
