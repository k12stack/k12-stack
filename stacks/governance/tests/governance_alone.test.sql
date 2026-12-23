-- Board and Governance used by itself (0532): trustees who can sign in, an agenda from a sheet, and a vote that reaches someone.
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"20000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Gina Ortiz"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows text) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows::jsonb, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.said(p_kind text, p_rows text) returns text language sql as $$
  select string_agg(x ->> 'message', '; ') from jsonb_array_elements(import_rows(p_kind, p_rows::jsonb, true, 'x.csv') -> 'results') x $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
insert into auth.users (id, email, email_confirmed_at, is_anonymous) select ('20000000-0000-0000-0000-0000000000' || x.n)::uuid, x.mail, now(), false
  from (values ('a1', 'gina@alone.example'), ('b1', 'pat@alone.example'), ('b2', 'tess@alone.example'), ('b3', 'cass@alone.example'), ('b4', 'dee@alone.example')) x(n, mail);
select set_config('k12.org', '', false);
set role authenticated;
select pg_temp.in_('a1', 'gina@alone.example');
select t_ok(t_allowed(create_organization('Alone ISD', '{governance}', true)), 'A district starts with Board and Governance only');
select t_ok(pg_temp.loaded('people', '[{"email":"dee@alone.example","full_name":"Dee Park","title":"Superintendent","level":"5","employee_id":"E1"},{"email":"tess@alone.example","full_name":"Tess Rowe","title":"Maintenance","level":"3","employee_id":"E2"}]') = 'Committed'
  and t_allowed(save_org_unit('maintenance', 'Maintenance', 'department', 'coo', 'tess@alone.example')), 'with a superintendent and a head of Maintenance');
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('board_members', '[{"name":"Ana Ruiz","office":"President","email":"Ana@board.example","oath_on":"' || (current_date - 20) || '"},{"name":"Ben Cole","office":"Trustee"},{"name":"Cy Dunn","office":"Secretary","oath_on":"' || (current_date - 300) || '"}]') = 'Committed', 'The trustees load, with an email and an oath date');
reset role;
select t_ok((select email = 'ana@board.example' and oath_on = current_date - 20 from board_members where name = 'Ana Ruiz') and (select email is null and oath_on is null from board_members where name = 'Ben Cole'), 'each kept where the portal and the training clock read it');
set role authenticated; select pg_temp.in_('a1', 'gina@alone.example');
select t_ok(pg_temp.loaded('board_members', '[{"name":"Ana Ruiz","office":"President","seat":"Position 3"}]') = 'Committed', 'A row with the email left blank');
reset role; select t_ok((select email = 'ana@board.example' and seat = 'Position 3' from board_members where name = 'Ana Ruiz'), 'leaves the one on file'); set role authenticated;
select t_ok(pg_temp.loaded('board_members', '[{"name":"Ben Cole","email":"ana@board.example"}]') ~ 'already has that email', 'and two trustees never share one');
select t_ok(pg_temp.said('board_meetings', '[{"date":"' || (current_date + 1) || '","starts_at":"18:00"}]') ~ 'can''t be published on time', 'A meeting too soon to post says so as it loads');
select t_ok(pg_temp.loaded('board_meetings', '[{"date":"' || (current_date + 30) || '","starts_at":"18:00","place":"Board room"}]') = 'Committed', 'The next meeting loads');
select t_ok(pg_temp.loaded('agenda_items', '[{"meeting_date":"' || (current_date + 31) || '","title":"Approve something"}]') ~ 'no meeting being planned', 'An item for a day with no meeting is caught');
select t_ok(pg_temp.loaded('agenda_items', '[{"meeting_date":"' || (current_date + 30) || '","title":"Approve the roof replacement","department":"Maintenance","summary":"A new roof","recommendation":"Approve the contract","amount":"412000","funding_source":"Bond","procurement_method":"Proposals","their_program":"Old purchasing","their_reference":"REQ-20418"},{"meeting_date":"' || (current_date + 30) || '","title":"Approve the bell schedule","department":"maintenance"}]') = 'Committed', 'The agenda items load');
select t_ok(pg_temp.loaded('agenda_items', '[{"title":"Approve the roof replacement, north wing","their_reference":"REQ-20418"}]') = 'Committed', 'The same reference again');
reset role;
select t_ok((select count(*) = 2 and bool_or(title ~ 'north wing' and amount = 412000 and source_kind = 'outside' and source_program = 'Old purchasing') from agenda_items), 'updates its item and keeps the rest');
select id as ana from board_members where name = 'Ana Ruiz' \gset
select id as ben from board_members where name = 'Ben Cole' \gset
select jsonb_agg(jsonb_build_object('member', id, 'vote', 'Aye')) as ayes, jsonb_agg(jsonb_build_object('member', id, 'vote', 'No')) as noes from board_members \gset
select id as mtg from board_meetings where meeting_date = current_date + 30 \gset
select id as roof from agenda_items where source_ref = 'REQ-20418' \gset
select id as bell from agenda_items where source_ref is null \gset
set role authenticated;
select t_ok(not t_allowed(save_agenda_item(null, '{"title":"Another roof","their_reference":"REQ-20418"}')), 'Two items never carry one reference');
select t_ok(t_allowed(save_agenda_item(null, '{"title":"Pretend purchase","source_kind":"requisition","source_ref":"REQ-1"}')), 'An item that claims to be another stack''s own record');
reset role; select t_ok((select source_kind is null and source_ref is null from agenda_items where title = 'Pretend purchase'), 'is only a typed item');
update board_meetings set status = 'Held' where id = :'mtg';
insert into meeting_attendance (meeting, member, present) select :'mtg', id, true from board_members;
set role authenticated;
select t_ok(t_allowed(record_motion(:'mtg', :'roof', 'Approve the roof contract as presented', :'ana', :'ben',
  :'ayes', 'Carried')), 'The Board approves the item from the other program');
select t_ok(t_allowed(record_motion(:'mtg', :'bell', 'Approve the bell schedule as presented', :'ana', null,
  :'noes', 'Failed')), 'and turns down the typed one');
reset role;
select t_ok((select payload ->> 'source' = 'outside' and payload ->> 'ref' = 'REQ-20418' and payload ->> 'title' ~ 'roof' and payload ->> 'amount' = '412000' and payload ->> 'program' = 'Old purchasing' and payload ->> 'department' = 'Maintenance'
  from events where name = 'governance.item.approved' order by id desc limit 1), 'The approval goes out with the other program''s own number');
select t_ok((select count(*) from events where name = 'governance.item.approved') = 1, 'and a motion that failed approves nothing');
select t_ok((select count(*) from notifications n join people p on p.id = n.person where p.email = 'tess@alone.example' and n.topic = 'governance.item_decided') = 2
  and exists (select 1 from notifications where topic = 'governance.item_decided' and body ~ 'failed') and exists (select 1 from notifications where topic = 'governance.item_decided' and body ~ 'REQ-20418'), 'The head of Maintenance hears both answers');
set role authenticated;
select t_ok(t_allowed(draft_minutes(:'mtg')), 'The minutes are drafted');
select t_ok(not (governance_meeting_record(:'mtg') #>> '{meeting,minutes,behind}')::boolean, 'Minutes drafted now are up to date');
reset role; update meeting_minutes set drafted_at = now() - interval '1 hour' where meeting = :'mtg'; set role authenticated;
select t_ok((governance_meeting_record(:'mtg') #>> '{meeting,minutes,behind}')::boolean, 'Minutes drafted before the last vote say they are behind');
