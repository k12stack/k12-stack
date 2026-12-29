-- 0811: every trustee hears when a board packet is ready, replaced or withdrawn, and hears nothing of what is in it. Everyone here is made
-- up; no message leaves the database.
-- Run: core/tests/run.sh stacks/governance/tests/packet_notices.test.sql
-- fixture: none
\set A 'a0000000-0000-0000-0000-000000000001'
\set DIR '00000000-0000-0000-0000-0000000000c1'
\set ANA '00000000-0000-0000-0000-0000000000d1'
select set_config('k12.org', :'A', false);
select _gov_today() as today \gset
insert into auth.users (id) values (:'DIR'); insert into auth.users (id, email, email_confirmed_at) values (:'ANA', 'ana@board.example', now());
insert into people (id, auth_user_id, full_name, title, level, email) values (:'DIR', :'DIR', 'Bea Marsh', 'Board Secretary', 3, 'bea@district.example'), ('00000000-0000-0000-0000-0000000000c9', null, 'Cal Dunn', 'Trustee', 1, 'cal@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('board_services', 'Board Services and Governance', 'department', 'supt', :'DIR');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'board_services', 'Director');
update authority_rules set department = 'board_services' where action like 'governance.%' and action not like 'governance.hold%' and action not like 'governance.disposition%' and role_min is not null;
update board_members set active = false;
insert into board_members (id, name, office, email, auth_user_id, person, active) values
  ('bb000000-0000-0000-0000-000000000001', 'Ana Ruiz', 'President', 'ana@board.example', :'ANA', null, true), ('bb000000-0000-0000-0000-000000000002', 'Ben Cole', 'Trustee', 'ben@board.example', null, null, true),
  ('bb000000-0000-0000-0000-000000000003', 'Cal Dunn', 'Trustee', null, null, '00000000-0000-0000-0000-0000000000c9', true), ('bb000000-0000-0000-0000-000000000004', 'Old Trustee', 'Trustee', 'old@board.example', null, null, false),
  ('bb000000-0000-0000-0000-000000000005', 'No Address', 'Trustee', null, null, null, true);
insert into board_meetings (id, kind, meeting_date, starts_at, place, status, version) values ('aa000000-0000-0000-0000-000000000001', 'Regular', :'today'::date + 10, '18:00', 'Board room', 'Posted', 1);
insert into agenda_versions (meeting, version, body, published_at) values ('aa000000-0000-0000-0000-000000000001', 1, 'AGENDA', now());
insert into agenda_sections (id, meeting, kind, title, position, closed_under) values ('ab000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000001', 'action', 'Action items', 4, null),
  ('ab000000-0000-0000-0000-000000000003', 'aa000000-0000-0000-0000-000000000001', 'closed', 'Closed session: personnel', 7, 'Sample');
insert into agenda_items (title, action_type, summary, meeting, section, position, status) values ('Contract award: routing software', 'approval', 'Award it.', 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000001', 1, 'Ready'),
  ('Superintendent evaluation', 'closed', 'CLOSEDSECRET', 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000003', 1, 'Ready');
create function pg_temp.as_user(u uuid, em text default null) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false); perform set_config('request.jwt.claims', jsonb_build_object('sub', u, 'email', em)::text, false);
end $$;
select to_char(:'today'::date + 10, 'FMMonth FMDD') as d, to_char(:'today'::date + 10, 'FMDay, FMMonth FMDD') || ' at 6:00 PM' as at_, 'https://push.apple.com/ana' as ep \gset

-- ===== A trustee turns on a browser =====
set role authenticated;
select pg_temp.as_user(:'ANA', 'ana@board.example');
select t_ok(t_allowed(save_trustee_push('district', :'ep', repeat('k', 87), repeat('a', 22), 'Browser')) and not t_allowed(save_trustee_push('district', 'https://elsewhere.example/x', repeat('k', 87), repeat('a', 22))), 'A trustee turns on their browser, and only a browser maker''s service is kept');
select pg_temp.as_user(:'DIR');
select set_config('k12.org', :'A', false);
select t_ok(not t_allowed(save_trustee_push('district', :'ep', repeat('k', 87), repeat('a', 22))), 'Staff can''t, and can''t take over the trustee''s');

-- ===== A draft, then the packet =====
select build_board_packet('aa000000-0000-0000-0000-000000000001', 'Evaluation moved to closed session') ->> 'id' as p1 \gset
reset role;
select t_ok(not exists (select 1 from email_outbox where kind like '%governance%packet'), 'A draft tells nobody');
set role authenticated;
select t_ok((publish_board_packet(:'p1') ->> 'told')::int = 3, 'Publishing tells the trustees who can be reached');
reset role;
select t_ok((select string_agg(to_email, ',' order by to_email) from email_outbox where kind = 'governance:packet') = 'ana@board.example,ben@board.example', 'by email to the serving trustees, not one whose term is over');
select t_ok((select bool_and(subject = 'Board packet ready: ' || :'d' || ' meeting' and body = 'The packet for the Board meeting on ' || :'at_' || ' is ready to read. Sign in to the trustee portal to open it.' and link like '%/#/d/%/trustee') from email_outbox where kind = 'governance:packet'), 'The words are the meeting''s day and hour and where to read it');
select t_ok((select count(*) = 1 and min(title) = 'Board packet ready: ' || :'d' || ' meeting' and min(link) like '#/d/%/trustee' from notifications where person = '00000000-0000-0000-0000-0000000000c9'), 'A trustee on the staff list has it as a staff notice');
select t_ok((select count(*) = 1 and min(o.body) = 'A board packet is ready or has changed' from push_outbox o join push_subscriptions s on s.id = o.subscription where s.member = 'bb000000-0000-0000-0000-000000000001'), 'The browser Ana turned on is told, and no more than that');
set role authenticated;
select t_ok(not t_allowed(publish_board_packet(:'p1')), 'A packet is published once');

-- ===== Replaced, then withdrawn =====
reset role; delete from email_outbox; delete from notifications; delete from push_outbox; set role authenticated;
select build_board_packet('aa000000-0000-0000-0000-000000000001') ->> 'id' as p2 \gset
select publish_board_packet(:'p2');
select withdraw_board_packet(:'p2', 'Closed session matter was discussed');
reset role;
select t_ok((select string_agg(subject, ' | ' order by subject) from email_outbox where to_email = 'ana@board.example') = 'Board packet replaced: ' || :'d' || ' meeting | Board packet withdrawn: ' || :'d' || ' meeting', 'A new version and a withdrawal are each told once');
select t_ok((select count(*) from email_outbox where kind = 'governance:packet' or kind like 'notification:governance%') + (select count(*) from notifications) > 0
  and not exists (select 1 from email_outbox where subject || body ~* 'closed|evaluation|contract|personnel|secret|discussed')
  and not exists (select 1 from notifications where title || body ~* 'closed|evaluation|contract|personnel|secret|discussed')
  and not exists (select 1 from push_outbox where title || body ~* 'closed|evaluation|contract|personnel|secret|discussed'), 'Nothing of the items, the reason, or a closed session is in any of them');

-- ===== When nobody is told =====
delete from email_outbox;
set role authenticated;
select build_board_packet('aa000000-0000-0000-0000-000000000001') ->> 'id' as p3 \gset
select t_ok((withdraw_board_packet(:'p3', 'Not needed') ->> 'told')::int = 0, 'Withdrawing a draft tells nobody');
select build_board_packet('aa000000-0000-0000-0000-000000000001') ->> 'id' as p4 \gset
reset role; update settings set value = 'false' where org_id = :'A' and key = 'governance_notices_on'; set role authenticated;
select t_ok((publish_board_packet(:'p4') ->> 'told')::int = 0, 'With the switch off the packet is published and nobody is told');
reset role; update settings set value = 'true' where org_id = :'A' and key = 'governance_notices_on';
update board_meetings set meeting_date = :'today'::date - 1;
select t_ok(_gov_tell_trustees('aa000000-0000-0000-0000-000000000001', 'ready') = 0 and not exists (select 1 from email_outbox), 'nor about a meeting that is over');

-- ===== The portal, and turning it off =====
update board_meetings set meeting_date = :'today'::date + 10;
set role authenticated; select pg_temp.as_user(:'ANA', 'ana@board.example');
select t_ok(public_board_screen('district', 'Trustee', null)::text ~ 'Not opened yet', 'The portal says which packet is new to them');
select t_ok((remove_trustee_push('district', :'ep') ->> 'removed')::int = 1, 'A trustee turns their browser off');
reset role;
select t_ok(not has_function_privilege('anon', 'save_trustee_push(text,text,text,text,text)', 'execute') and not has_function_privilege('authenticated', '_gov_tell_trustees(uuid,text)', 'execute'), 'and nobody signed in can send one themselves');
