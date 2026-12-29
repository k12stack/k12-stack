-- Board and Governance, phase 5 (0171): packets, trustee questions, the training tracker, the trustee sign-in, and the public page.
-- Run: core/tests/run.sh stacks/governance/tests/portal.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000c1'
\set SAM '00000000-0000-0000-0000-0000000000c2'
\set CLK '00000000-0000-0000-0000-0000000000c3'
\set MGR '00000000-0000-0000-0000-0000000000c4'
\set ANA '00000000-0000-0000-0000-0000000000d1'
\set BEN '00000000-0000-0000-0000-0000000000d2'
\set STR '00000000-0000-0000-0000-0000000000d3'
\set OUT '00000000-0000-0000-0000-0000000000c5'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
-- "Today" is the district's date, the one the functions use, not the database's UTC date
select _gov_today() as today \gset
insert into auth.users (id) values (:'DIR'), (:'SAM'), (:'CLK'), (:'MGR'), (:'OUT');
-- The sign-in provider has confirmed Ana's address. Ben's is not confirmed yet. The stranger's account claims Ana's address
-- in its token but the provider never confirmed it for that account.
insert into auth.users (id, email, email_confirmed_at) values (:'ANA', 'ana@board.example', now()), (:'BEN', 'ben@board.example', null), (:'STR', 'stranger@elsewhere.example', now());
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Bea Marsh', 'Board Secretary', 3, 'bea@district.example'), (:'SAM', :'SAM', 'Sam Poole', 'Board Services Specialist', 2, 'sam@district.example'),
  (:'CLK', :'CLK', 'Cleo Park', 'Board Services Clerk', 1, 'cleo@district.example'), (:'MGR', :'MGR', 'Max Reed', 'Board Services Manager', 2, 'max@district.example'),
  (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('board_services', 'Board Services and Governance', 'department', 'supt', :'DIR');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'board_services', 'Director'), (:'SAM', 'board_services', 'Specialist'), (:'CLK', 'board_services', 'Clerk'), (:'MGR', 'board_services', 'Manager');
update authority_rules set department = 'board_services' where action like 'governance.%' and action not like 'governance.hold%' and action not like 'governance.disposition%' and role_min is not null;

-- Trustees are board members, not staff: no people row, no district membership
insert into board_members (id, name, office) values ('bb000000-0000-0000-0000-000000000001', 'Ana Ruiz', 'President'), ('bb000000-0000-0000-0000-000000000002', 'Ben Cole', 'Trustee');

-- M1 is posted with an open item, a consent item, a withdrawn item and a closed item; M2 is planned with no agenda;
-- M3 was held with approved minutes and an archived recording; M4 was held with minutes still in draft.
insert into board_meetings (id, kind, meeting_date, starts_at, place, status, version) values
  ('aa000000-0000-0000-0000-000000000001', 'Regular', :'today'::date + 10, '18:00', 'Board room', 'Posted', 1),
  ('aa000000-0000-0000-0000-000000000002', 'Regular', :'today'::date + 40, '18:00', 'Board room', 'Planned', 0),
  ('aa000000-0000-0000-0000-000000000003', 'Regular', :'today'::date - 30, '18:00', 'Board room', 'Held', 1),
  ('aa000000-0000-0000-0000-000000000004', 'Regular', :'today'::date - 5, '18:00', 'Board room', 'Held', 1);
insert into agenda_versions (meeting, version, body, published_at) values
  ('aa000000-0000-0000-0000-000000000001', 1, 'AGENDA for the next meeting: contract award, consent items, closed session.', now() - interval '2 days'),
  ('aa000000-0000-0000-0000-000000000003', 1, 'AGENDA of the meeting a month ago.', now() - interval '35 days'),
  ('aa000000-0000-0000-0000-000000000004', 1, 'AGENDA of the meeting last week.', now() - interval '10 days');
insert into agenda_sections (id, meeting, kind, title, position, closed_under) values
  ('ab000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000001', 'action', 'Action items', 4, null),
  ('ab000000-0000-0000-0000-000000000002', 'aa000000-0000-0000-0000-000000000001', 'consent', 'Consent agenda', 3, null),
  ('ab000000-0000-0000-0000-000000000003', 'aa000000-0000-0000-0000-000000000001', 'closed', 'Closed session: personnel', 7, 'Tex. Gov''t Code §551.074');
insert into agenda_items (id, title, action_type, summary, recommendation, amount, meeting, section, position, status) values
  ('ac000000-0000-0000-0000-000000000001', 'Contract award: routing software', 'approval', 'Award to the low bidder.', 'Approve the award.', 48000, 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000001', 1, 'Ready'),
  ('ac000000-0000-0000-0000-000000000002', 'Minutes of the previous meeting', 'consent', null, null, null, 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000002', 1, 'Ready'),
  ('ac000000-0000-0000-0000-000000000003', 'Superintendent evaluation', 'closed', 'CLOSEDSECRET summary', null, null, 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000003', 1, 'Ready'),
  ('ac000000-0000-0000-0000-000000000004', 'An item taken off', 'approval', null, null, null, 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000001', 2, 'Withdrawn'),
  ('ac000000-0000-0000-0000-000000000005', 'An item on another meeting', 'approval', null, null, null, 'aa000000-0000-0000-0000-000000000004', null, 1, 'Ready');
insert into documents (id, title, kind, sha256, storage_path) values
  ('d0000000-0000-0000-0000-0000000000d1', 'Bid tabulation', 'bid', repeat('ab', 32), 'x/ab.pdf'), ('d0000000-0000-0000-0000-0000000000d2', 'Evaluation form', 'evaluation', repeat('cd', 32), 'x/cd.pdf');
insert into agenda_item_documents (item, document) values ('ac000000-0000-0000-0000-000000000001', 'd0000000-0000-0000-0000-0000000000d1'), ('ac000000-0000-0000-0000-000000000003', 'd0000000-0000-0000-0000-0000000000d2');
insert into board_motions (id, meeting, motion, moved_by, outcome) values ('bc000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000003', 'Approve the minutes.', 'bb000000-0000-0000-0000-000000000001', 'Carried');
insert into meeting_minutes (meeting, body, status, approved_by_motion, approved_at) values
  ('aa000000-0000-0000-0000-000000000003', 'APPROVED MINUTES of the meeting a month ago.', 'Approved', 'bc000000-0000-0000-0000-000000000001', now() - interval '3 days'),
  ('aa000000-0000-0000-0000-000000000004', 'DRAFT MINUTES that no one has approved.', 'Draft', null, null);
insert into meeting_recordings (meeting, kind, title, source_url, recorded_on, online_on) values
  ('aa000000-0000-0000-0000-000000000003', 'Video', 'Regular meeting video', 'https://video.example/m3', :'today'::date - 30, :'today'::date - 28),
  ('aa000000-0000-0000-0000-000000000004', 'Video', 'Not online yet', 'https://video.example/m4', :'today'::date - 5, null);

create function pg_temp.as_user(u uuid, em text default null) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u, 'email', em)::text, false);
end $$;
set role authenticated;

-- ===== settings start closed =====
select pg_temp.as_user(:'CLK');
select t_ok((select value from settings where key = 'governance_public_mode') = '"unconfirmed"'::jsonb, 'The public page is closed until the district chooses where it lives');
select t_ok(not (public_board('district') ->> 'open')::boolean and not (public_board('district') ? 'meetings'), 'With nothing chosen the public page shows nothing at all');
select t_ok(not exists (select 1 from jsonb_array_elements(district_portals('district') -> 'portals') p where p ->> 'key' = 'board' and (p ->> 'open')::boolean), 'and the district''s directory does not list it');

-- ===== packets =====
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(build_board_packet('aa000000-0000-0000-0000-000000000001')), 'A Clerk cannot build a packet');
select pg_temp.as_user(:'SAM');
select t_ok(not t_allowed(build_board_packet('aa000000-0000-0000-0000-000000000002')) and build_board_packet('aa000000-0000-0000-0000-000000000002') ->> 'reason' like '%Publish the agenda first%', 'A packet is built from a published agenda, not from a plan');
select build_board_packet('aa000000-0000-0000-0000-000000000001', 'First cut') as b1 \gset
select t_ok((:'b1'::jsonb ->> 'allowed')::boolean and (:'b1'::jsonb ->> 'items')::int = 2 and (:'b1'::jsonb ->> 'closed_left_out')::int = 1, 'The packet holds the two open-session items and says one closed item was left out');
select (:'b1'::jsonb ->> 'id') as p1 \gset
select t_ok((select count(*) = 2 and bool_and(title not in ('Superintendent evaluation', 'An item taken off')) from jsonb_to_recordset(governance_packet(:'p1') -> 'items') as x(title text)), 'A closed item and a withdrawn item are not in it');
select t_ok(governance_packet(:'p1')::text !~ 'CLOSEDSECRET' and governance_packet(:'p1')::text !~ repeat('cd', 32) and governance_packet(:'p1')::text ~ repeat('ab', 32), 'Nothing from the closed item or its attachment is in it, and the open attachment is listed with its fingerprint');
select t_ok(not t_allowed(publish_board_packet(:'p1')), 'A Specialist cannot publish it');
select pg_temp.as_user(:'MGR');
select t_ok(t_allowed(publish_board_packet(:'p1')), 'A Manager publishes it to the trustees');
select t_ok(not t_allowed(publish_board_packet(:'p1')), 'and cannot publish it twice');
select pg_temp.as_user(:'SAM');
select build_board_packet('aa000000-0000-0000-0000-000000000001', 'Second cut') ->> 'id' as p2 \gset
select t_ok((select count(*) filter (where status = 'Published') = 1 and count(*) = 2 from jsonb_to_recordset((governance_packets() -> 'meetings' -> 0 -> 'packets')) as x(status text)), 'A second packet is a draft; the first stays published');
select pg_temp.as_user(:'MGR');
select t_ok(t_allowed(publish_board_packet(:'p2')), 'Publishing the second supersedes the first');
select t_ok((select string_agg(status, ',' order by version) from jsonb_to_recordset((governance_packets() -> 'meetings' -> 0 -> 'packets')) as x(status text, version int)) = 'Superseded,Published', 'One packet is current; the older one is kept');
select t_ok(not t_allowed(withdraw_board_packet(:'p2', '')), 'A packet is withdrawn only with a reason');
-- The staff screens answer only to someone who may see Governance. Otis is district staff with no part in Board Services.
select pg_temp.as_user(:'OUT');
select t_ok(current_org() is not null and governance_packets() is null and governance_packet(:'p2') is null and governance_trustee_questions() is null and governance_training() is null and governance_public_preview() is null,
            'Staff outside Board Services read no packet, question, training record or preview');
select pg_temp.as_user(:'CLK');
select t_ok(governance_packets() is not null and governance_training() is not null, 'A Board Services Clerk can see them');

-- ===== a trustee is not staff =====
select pg_temp.as_user(:'ANA', 'ana@board.example');
-- a trustee's account has no district of its own: with none set, the staff functions return nothing
select set_config('k12.org', '', false);
select t_ok(current_org() is null and governance_packets() is null and governance_trustee_questions() is null and governance_training() is null, 'A trustee''s account reads nothing through the staff functions');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(not (trustee_home('district') ->> 'trustee')::boolean, 'It is not a trustee until Board Services links it');
select t_ok(not (link_trustee_account('district') ->> 'linked')::boolean, 'No email is on file for Ana, and the answer does not say so');
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(set_trustee_access('bb000000-0000-0000-0000-000000000001', 'ana@board.example', :'today'::date - 80)), 'A Clerk cannot set a trustee''s sign-in or oath date');
select pg_temp.as_user(:'MGR');
select t_ok(not t_allowed(set_trustee_access('bb000000-0000-0000-0000-000000000001', 'not an email', null)) and not t_allowed(set_trustee_access('bb000000-0000-0000-0000-000000000001', 'ana@board.example', :'today'::date + 1)), 'A bad email and an oath date in the future are refused');
select t_ok(t_allowed(set_trustee_access('bb000000-0000-0000-0000-000000000001', 'Ana@Board.example', null)) and t_allowed(set_trustee_access('bb000000-0000-0000-0000-000000000002', 'ben@board.example', null)), 'A Manager enters the two trustees'' sign-in emails');
select t_ok(not t_allowed(set_trustee_access('bb000000-0000-0000-0000-000000000002', 'ana@board.example', null)), 'Two members cannot share an email');
select pg_temp.as_user(:'ANA', 'ana@board.example');
select t_ok((link_trustee_account('district') ->> 'linked')::boolean, 'Ana signs in with the email on file, which the provider confirmed, and her account links');
select pg_temp.as_user(:'STR', 'ana@board.example');
select t_ok(not (link_trustee_account('district') ->> 'linked')::boolean and not (trustee_home('district') ->> 'trustee')::boolean, 'A second account with the same email cannot take her place');
-- An address in the token is not enough: the provider must have confirmed it for this account
select pg_temp.as_user(:'STR', 'ben@board.example');
select t_ok(not (link_trustee_account('district') ->> 'linked')::boolean and not (trustee_home('district') ->> 'trustee')::boolean, 'An account whose token claims Ben''s address, without the provider''s confirmation, does not link');
select pg_temp.as_user(:'BEN', 'ben@board.example');
select t_ok(not (link_trustee_account('district') ->> 'linked')::boolean, 'Ben''s own account does not link while his address is unconfirmed, and the answer does not say why');
reset role;
update auth.users set email_confirmed_at = now() where id = :'BEN';
set role authenticated;
select t_ok((link_trustee_account('district') ->> 'linked')::boolean, 'Once the provider confirms it, Ben links his account');
select t_ok(not (select (c ->> 'allowed')::boolean from (select link_trustee_account('nowhere') c) x), 'An unknown district links nothing');

-- ===== what a trustee sees =====
select pg_temp.as_user(:'ANA', 'ana@board.example');
select trustee_home('district') as th \gset
select t_ok((:'th'::jsonb ->> 'trustee')::boolean and :'th'::jsonb -> 'member' ->> 'name' = 'Ana Ruiz', 'Ana sees her own home');
select t_ok(jsonb_array_length(:'th'::jsonb -> 'meetings') = 2 and (:'th'::jsonb -> 'meetings' -> 0 -> 'packet' ->> 'version')::int = 2 and (:'th'::jsonb -> 'meetings' -> 0 -> 'packet' ->> 'items')::int = 2
        and jsonb_typeof(:'th'::jsonb -> 'meetings' -> 1 -> 'packet') = 'null', 'The two upcoming meetings: a current packet for the first, none for the second');
select t_ok(:'th'::text !~ 'Superintendent evaluation|CLOSEDSECRET', 'The closed item is not in her view of the agenda');
select (:'th'::jsonb -> 'meetings' -> 0 -> 'packet' ->> 'id') as tp \gset
select t_ok(not (select (c ->> 'allowed')::boolean from (select trustee_packet('district', :'p1') c) x), 'The superseded packet is not available');
select trustee_packet('district', :'tp') as pk \gset
select t_ok((:'pk'::jsonb ->> 'allowed')::boolean and jsonb_array_length(:'pk'::jsonb -> 'items') = 2 and :'pk'::jsonb ->> 'fingerprint' ~ '^[0-9a-f]{64}$' and (:'pk'::jsonb ->> 'closed_left_out')::int = 1, 'She opens the packet: two items, its fingerprint, and a note that one closed item is not in it');
select t_ok(trustee_packet('district', :'tp') is not null, 'Opening it again changes nothing');
select pg_temp.as_user(:'SAM');
select t_ok((select (x ->> 'opened')::int = 1 and (governance_packets() ->> 'trustees')::int = 2 from jsonb_array_elements(governance_packets() -> 'meetings' -> 0 -> 'packets') x where x ->> 'status' = 'Published'),
            'Staff see how many trustees have opened it, as a count and nothing more');
select t_ok(not exists (select 1 from jsonb_array_elements(governance_packets() -> 'meetings' -> 0 -> 'packets') x where x::text ~ 'Ana|Ben'), 'and not who');

-- ===== questions =====
select pg_temp.as_user(:'ANA', 'ana@board.example');
select t_ok(not t_allowed(ask_trustee_question('district', 'aa000000-0000-0000-0000-000000000001', null, 'hi')), 'A question needs words');
select t_ok(not t_allowed(ask_trustee_question('district', 'aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000005', 'Why is this item here?')), 'An item has to be on the meeting asked about');
select t_ok(ask_trustee_question('district', 'aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000003', 'What will be said about the evaluation?') ->> 'reason' like '%closed-session item%'
        and not t_allowed(ask_trustee_question('district', 'aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000004', 'Why was this taken off?')), 'A question cannot be attached to a closed-session item or a withdrawn one');
select ask_trustee_question('district', 'aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'Was the second bidder''s price checked against the state contract?') ->> 'id' as q1 \gset
select t_ok(:'q1' is not null, 'Ana asks about the contract award');
select pg_temp.as_user(:'SAM');
reset role;
select t_ok((select count(*) = 1 and bool_and(requestor = 'Ana Ruiz') from tasks where kind = 'board_question'), 'It became a task in the core engine, with the trustee as the requestor');
select t_ok((select count(*) = 1 and bool_and(assignee = :'DIR') from task_assignments a join tasks t on t.id = a.task_id where t.kind = 'board_question'), 'assigned to the head of Board Services');
set role authenticated;
select t_ok((governance_trustee_questions() ->> 'waiting')::int = 1, 'Staff see one question waiting');
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(answer_trustee_question(:'q1', 'Yes, it was checked.')), 'A Clerk cannot answer');
select pg_temp.as_user(:'BEN', 'ben@board.example');
select t_ok((select count(*) = 1 and bool_and(asked_by = 'Ana Ruiz' and not mine and status = 'Asked') from jsonb_to_recordset(trustee_home('district') -> 'questions') as x(asked_by text, mine boolean, status text)), 'Ben sees Ana''s question, with her name');
select t_ok(not t_allowed(withdraw_trustee_question('district', :'q1')), 'and cannot withdraw it');
select pg_temp.as_user(:'SAM');
select t_ok(not t_allowed(answer_trustee_question(:'q1', ' ')), 'An answer needs words');
select t_ok(t_allowed(answer_trustee_question(:'q1', 'Yes. Both bids were checked against the state contract price on file.')), 'A Specialist answers');
reset role;
select t_ok((select status = 'Complete' from tasks where kind = 'board_question') and not exists (select 1 from task_assignments a join tasks t on t.id = a.task_id where t.kind = 'board_question' and a.completed_at is null), 'The task closes with it');
set role authenticated;
select t_ok(not t_allowed(answer_trustee_question(:'q1', 'Again.')), 'A question is answered once');
select pg_temp.as_user(:'BEN', 'ben@board.example');
select t_ok((select bool_and(status = 'Answered' and answer like 'Yes. Both bids%') from jsonb_to_recordset(trustee_home('district') -> 'questions') as x(status text, answer text)), 'The answer goes to every trustee, Ben included');
select pg_temp.as_user(:'ANA', 'ana@board.example');
select ask_trustee_question('district', 'aa000000-0000-0000-0000-000000000001', null, 'Will the packet say who sits on the review panel?') ->> 'id' as q2 \gset
select t_ok(t_allowed(withdraw_trustee_question('district', :'q2')) and not t_allowed(withdraw_trustee_question('district', :'q2')), 'Ana can withdraw her own unanswered question once');
select t_ok((select bool_and(t_allowed(ask_trustee_question('district', null, null, 'Question number ' || n || ' about anything.'))) from generate_series(1, 20) n)
        and not t_allowed(ask_trustee_question('district', null, null, 'One more than twenty waiting.')), 'Twenty questions can wait at once; the next is refused');
reset role;
select count(*) as audit_n from audit_log \gset
set role authenticated;
select pg_temp.as_user(:'STR');
select t_ok(not t_allowed(ask_trustee_question('district', null, null, 'Can anyone ask a question?')) and not t_allowed(trustee_packet('district', :'tp')) and not t_allowed(withdraw_trustee_question('district', :'q1')), 'An account that is not a trustee can neither ask nor read');
reset role;
select t_ok((select count(*) from audit_log) = :audit_n, 'and its calls write nothing to the district''s audit log');
-- The agenda is reopened after the packet went out: the packet stays what it was, and everyone is told it is out of date
update board_meetings set status = 'Planned' where id = 'aa000000-0000-0000-0000-000000000001';
set role authenticated;
select pg_temp.as_user(:'ANA', 'ana@board.example');
select t_ok((trustee_home('district') -> 'meetings' -> 0 -> 'packet' ->> 'agenda_changed')::boolean and (trustee_packet('district', :'tp') ->> 'agenda_changed')::boolean, 'When the agenda is reopened, the trustee is told the packet is out of date');
select pg_temp.as_user(:'MGR');
select t_ok((select (x ->> 'agenda_changed')::boolean from jsonb_array_elements(governance_packets() -> 'meetings' -> 0 -> 'packets') x where x ->> 'status' = 'Published')
        and not t_allowed(build_board_packet('aa000000-0000-0000-0000-000000000001')), 'Staff still see the meeting and its packet, flagged, and no new packet is built until the agenda is published again');
reset role;
update board_meetings set status = 'Posted' where id = 'aa000000-0000-0000-0000-000000000001';
set role authenticated;
select pg_temp.as_user(:'ANA', 'ana@board.example');
select t_ok(not (trustee_home('district') -> 'meetings' -> 0 -> 'packet' ->> 'agenda_changed')::boolean, 'With the same agenda posted again the packet is current');

-- ===== training =====
select pg_temp.as_user(:'ANA', 'ana@board.example');
select t_ok((select count(*) = 1 and bool_and(status = 'No due date' and note like 'Enter the oath date%' and basis like '%551.005%') from jsonb_to_recordset(trustee_home('district') -> 'training') as x(status text, note text, basis text)),
            'Without an oath date the 90 days are not counted, and the rule names its section');
select pg_temp.as_user(:'MGR');
select t_ok(t_allowed(set_trustee_access('bb000000-0000-0000-0000-000000000001', 'ana@board.example', :'today'::date - 80)), 'The Manager enters Ana''s oath date, 80 days ago');
select t_ok((select x ->> 'status' = 'Due soon' and (x ->> 'due_on')::date = :'today'::date + 10 from jsonb_array_elements((governance_training() -> 'members' -> 0 -> 'status')) x where x ->> 'key' = 'tx.oma.training'), 'The course is due on the 90th day after the oath, ten days from now');
select t_ok(exists (select 1 from jsonb_array_elements(governance_command_center() -> 'attention') a where a ->> 'kind' = 'Trustee training' and a ->> 'why' like '%551.005%'), 'It is on the attention list, with the rule behind it');
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(record_trustee_training('bb000000-0000-0000-0000-000000000001', 'tx.oma.training', '{"completed_on":"2026-01-01","hours":1}')), 'A Clerk cannot record training');
select pg_temp.as_user(:'SAM');
select t_ok(not t_allowed(record_trustee_training('bb000000-0000-0000-0000-000000000001', 'tx.oma.training', jsonb_build_object('completed_on', :'today'::date + 1, 'hours', 1)))
        and not t_allowed(record_trustee_training('bb000000-0000-0000-0000-000000000001', 'tx.oma.training', jsonb_build_object('completed_on', :'today'::date, 'hours', 0)))
        and not t_allowed(record_trustee_training('bb000000-0000-0000-0000-000000000001', 'made.up', jsonb_build_object('completed_on', :'today'::date, 'hours', 1))), 'A future date, no hours and an unknown rule are refused');
select record_trustee_training('bb000000-0000-0000-0000-000000000001', 'tx.oma.training', jsonb_build_object('completed_on', :'today'::date - 3, 'hours', 2, 'provider', 'Texas Attorney General video')) ->> 'id' as tr1 \gset
select t_ok((select x ->> 'status' = 'Complete' from jsonb_array_elements((governance_training() -> 'members' -> 0 -> 'status')) x where x ->> 'key' = 'tx.oma.training')
        and not exists (select 1 from jsonb_array_elements(governance_command_center() -> 'attention') a where a ->> 'kind' = 'Trustee training'), 'A recorded two-hour course completes it and clears the line');
select t_ok(not t_allowed(strike_trustee_training(:'tr1', '')) and t_allowed(strike_trustee_training(:'tr1', 'Entered for the wrong trustee.')) and not t_allowed(strike_trustee_training(:'tr1', 'Again')), 'An entry made in error is struck with a reason, once');
select t_ok((select x ->> 'status' = 'Due soon' from jsonb_array_elements((governance_training() -> 'members' -> 0 -> 'status')) x where x ->> 'key' = 'tx.oma.training')
        and (select (r ->> 'struck')::boolean from jsonb_array_elements(governance_training() -> 'members' -> 0 -> 'records') r limit 1), 'A struck entry no longer counts, and stays on the record');
select t_ok(exists (select 1 from jsonb_array_elements(governance_command_center() -> 'attention') a where a ->> 'kind' = 'Trustee training'), 'With the entry struck, the line is raised again');
select pg_temp.as_user(:'MGR');
select save_training_requirement(null, '{"name":"Board team governance","hours":6,"due_days_after_oath":365,"basis":"District requirement"}') ->> 'id' as rq \gset
select t_ok(:'rq' is not null and not t_allowed(save_training_requirement(null, '{"name":"No basis","hours":2}')) and not t_allowed(save_training_requirement(null, '{"name":"Bad hours","hours":0,"basis":"x"}')), 'The district adds its own requirement, with its basis; hours and basis are required');
select pg_temp.as_user(:'SAM');
select t_ok(t_allowed(record_trustee_training('bb000000-0000-0000-0000-000000000001', 'district.' || :'rq', jsonb_build_object('completed_on', :'today'::date, 'hours', 3))), 'Three of six hours recorded');
select t_ok((select x ->> 'hours_done' = '3' and x ->> 'hours_needed' = '6' and x ->> 'status' = 'Upcoming' and x ->> 'kind' = 'district' from jsonb_array_elements((governance_training() -> 'members' -> 0 -> 'status')) x where x ->> 'key' = 'district.' || :'rq'),
            'It is the district''s own, three of six hours, and not yet due');
select t_ok(governance_training() ->> 'not_built' like '%UNVERIFIED — LEGAL REVIEW REQUIRED%', 'The Education Code training says plainly that it was not read');
reset role;
update governance_requirements set status = 'LEGAL REVIEW REQUIRED' where key = 'tx.oma.training';
set role authenticated;
select t_ok(not exists (select 1 from jsonb_array_elements((governance_training() -> 'members' -> 0 -> 'status')) x where x ->> 'key' = 'tx.oma.training')
        and not exists (select 1 from jsonb_array_elements(governance_command_center() -> 'attention') a where a ->> 'kind' = 'Trustee training'),
            'If the register stops holding the rule as verified, no date is counted from it and no line is raised');
reset role;
update governance_requirements set status = 'VERIFIED' where key = 'tx.oma.training';
set role authenticated;

-- ===== the public page =====
select pg_temp.as_user(:'CLK');
select t_ok((governance_command_center() ->> 'attention')::text like '%Choose where the public finds agendas%', 'Until the district chooses, the attention list asks it to');
reset role;
update settings set value = '"portal"' where key = 'governance_public_mode';
set role anon;
select public_board('district') as pb \gset
select t_ok((:'pb'::jsonb ->> 'open')::boolean and jsonb_array_length(:'pb'::jsonb -> 'meetings') = 3, 'Set to portal, anyone sees the three meetings with a published agenda');
select t_ok(:'pb'::text !~ 'CLOSEDSECRET|Superintendent evaluation|DRAFT MINUTES|Question number|Bid tabulation|Not online yet|video.example/m4', 'No closed item, draft minutes, question, packet attachment or unfiled recording appears');
select t_ok((select count(*) = 1 from jsonb_array_elements(:'pb'::jsonb -> 'meetings') m where m -> 'minutes' ->> 'body' like 'APPROVED MINUTES%'), 'Approved minutes are shown for the meeting the Board approved them for');
select t_ok((select (m -> 'recordings' -> 0 ->> 'url') = 'https://video.example/m3' from jsonb_array_elements(:'pb'::jsonb -> 'meetings') m where m ->> 'id' = 'aa000000-0000-0000-0000-000000000003'), 'A recording a person filed as online is linked');
select t_ok(not exists (select 1 from jsonb_array_elements(:'pb'::jsonb -> 'meetings') m where m ->> 'id' = 'aa000000-0000-0000-0000-000000000002'), 'A planned meeting with no published agenda is not listed');
select t_ok(not (public_board('no-such-district') ->> 'found')::boolean, 'An unknown district finds nothing');
-- the same page as rows, for the phone (0787)
select public_board_screen('district', 'Board meetings') as bs, public_board_screen('district', 'Board meetings', 'aa000000-0000-0000-0000-000000000003') as b3, public_board_screen('district', 'Board meetings', 'aa000000-0000-0000-0000-000000000004') as b4 \gset
select t_ok(jsonb_array_length(:'bs'::jsonb -> 'sections' -> 0 -> 'rows') = 3 and :'bs'::text like '%6:00 PM · Board room%', 'The phone gets the same three meetings, with the time on a 12-hour clock');
select t_ok(:'b3'::text like '%AGENDA of the meeting a month ago.%' and :'b3'::text like '%APPROVED MINUTES%' and :'b3'::text like '%"link": "https://video.example/m3"%', 'A meeting opens to its agenda, its approved minutes and its recording');
select t_ok(:'b4'::text like '%Minutes are posted after the Board approves them.%' and (:'bs' || :'b3' || :'b4') !~ 'CLOSEDSECRET|Superintendent evaluation|DRAFT MINUTES|Not online yet|video.example/m4', 'and nothing draft, closed or not yet online');
select t_ok(public_board_screen('district', 'Board meetings', 'aa000000-0000-0000-0000-000000000002') ->> 'allowed' = 'false', 'A meeting with no published agenda is not there');
-- The directory is not a public_ function: a visitor reaches it in an anonymous sign-in session, which is the authenticated role.
reset role;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000e1', false);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","is_anonymous":true}', false);
set role authenticated;
select t_ok((district_portals('district') -> 'portals') @> '[{"key":"board","open":true}]'::jsonb, 'The directory lists the page now');
reset role;
set role anon;
reset role;
update settings set value = '"link"' where key = 'governance_public_mode';
update settings set value = '"http://district.example/board"' where key = 'governance_public_url';
set role anon;
select t_ok(not (public_board('district') ->> 'open')::boolean and not (public_board('district') ? 'meetings') and public_board('district') ->> 'url' is null, 'Set to link with an address that is not https, the page stays closed and the address is not handed out');
select t_ok(public_board_screen('district', 'Board meetings')::text not like '%district.example%', 'on the phone either');
reset role;
set role authenticated;
select t_ok(not exists (select 1 from jsonb_array_elements(district_portals('district') -> 'portals') p where p ->> 'key' = 'board' and (p ->> 'open')::boolean), 'and the directory does not list it');
reset role;
set role anon;
reset role;
update settings set value = '"https://district.example/board"' where key = 'governance_public_url';
set role anon;
select t_ok((public_board('district') ->> 'open')::boolean and public_board('district') ->> 'url' = 'https://district.example/board' and not (public_board('district') ? 'meetings'), 'Set to link, it sends visitors to the district''s own page and holds nothing here');
select t_ok(public_board_screen('district', 'Board meetings')::text like '%"link": "https://district.example/board"%' and public_board_screen('district', 'Board meetings')::text not like '%AGENDA%', 'and so does the phone');
reset role;

-- ===== a long section goes on past Z (0787) =====
insert into agenda_sections (id, meeting, kind, title, position) values ('ab000000-0000-0000-0000-000000000009', 'aa000000-0000-0000-0000-000000000002', 'consent', 'Consent agenda', 1);
insert into agenda_items (title, action_type, meeting, section, position, status) select 'Long consent item ' || n, 'consent', 'aa000000-0000-0000-0000-000000000002', 'ab000000-0000-0000-0000-000000000009', n, 'Ready' from generate_series(1, 28) n;
select _gov_agenda_text('aa000000-0000-0000-0000-000000000002') as long_agenda \gset
select t_ok(:'long_agenda' like '%   A. Long consent item 1' || E'\n' || '%' and :'long_agenda' like '%   Z. Long consent item 26%' and :'long_agenda' like '%   AA. Long consent item 27%' and :'long_agenda' like '%   AB. Long consent item 28%', 'Item 27 of a section is AA and item 28 is AB');
select t_ok(_agenda_letter(52) = 'AZ' and _agenda_letter(53) = 'BA' and _agenda_letter(702) = 'ZZ' and _agenda_letter(703) = 'AAA', 'and the letters keep going');
