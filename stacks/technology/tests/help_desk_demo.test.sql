-- The help desk from the other side (0358): a teacher sees the tickets they sent, talks to IT, closes one or says it isn't
-- fixed, and is told when something changes; and how-to guides, written, approved, found and offered before a ticket is sent.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_help_desk.sql
\i supabase/seed/demo_help_desk.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fd', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fd", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fd', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.who(p text) returns uuid language sql as $$ select person from demo_personas where key = p $$;
create function pg_temp.sent(p_id text) returns jsonb language sql as $$ select x from jsonb_array_elements(my_it_tickets() -> 'sent') x where x ->> 'id' = p_id $$;
-- Read after a change made in the same line
create function pg_temp.tk(p_id text) returns it_tickets language sql as $$ select * from it_tickets where id = p_id $$;
create function pg_temp.news(p_topic text, p_person uuid) returns bigint language sql as $$ select count(*) from notifications where topic = p_topic and person = p_person $$;

-- ===== The demo =====
select t_ok((select count(*) from it_tickets where requester_person = pg_temp.who('campus_teacher')) = 2 and (select count(*) from staff_guide_versions) = 8 and (select count(*) from district_links) = 5, 'The seed loads twice and adds its rows once');
select pg_temp.as_('campus_teacher');
select t_ok(jsonb_array_length(my_it_tickets() -> 'sent') = 2 and jsonb_array_length(my_it_tickets() -> 'mine') = 0 and jsonb_array_length(my_it_tickets() -> 'waiting') = 0 and not (my_it_tickets() ->> 'works_tickets')::boolean,
  'A teacher sees the two tickets they sent, and none of IT''s lists');
select t_ok((select my_it_tickets() -> 'sent' -> 0 ->> 'next') = 'IT is waiting on your answer.' and jsonb_array_length(my_it_tickets() -> 'sent' -> 0 -> 'replies') = 1, 'The open one comes first, with the question IT asked');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'technology.ticket_answer' and x ->> 'title' like 'Answer IT on IT-%'), 'and it is on their list of what waits on them');

-- ===== A ticket, from sent to closed =====
select create_it_ticket('Keyboard keys stick', 'The E and R keys', 'Device', 'Medium', 'RBE', '104') ->> 'id' as tk \gset
select t_ok(pg_temp.sent(:'tk') ->> 'next' = 'Waiting for IT to give it to a technician.' and pg_temp.sent(:'tk') ->> 'place' like 'Riverbend Elementary%104', 'A new ticket says where it stands');
select t_ok(not (pg_temp.sent(:'tk') ? 'note') and not (pg_temp.sent(:'tk') ? 'cost'), 'without IT''s notes or costs');
select t_ok(t_allowed(reply_it_ticket(:'tk', 'It is the laptop from cart B.')) and pg_temp.sent(:'tk') -> 'replies' -> 0 ->> 'who' = 'You', 'They can add to it');
select t_ok(pg_temp.said(update_it_ticket(:'tk', null, null, null, 'A note')) like '%reply to it on My tickets%', 'and can''t write in IT''s notes');
select pg_temp.as_('campus_secretary');
select t_ok(pg_temp.sent(:'tk') is null and not t_allowed(it_ticket_card(:'tk')) and not t_allowed(reply_it_ticket(:'tk', 'Me too')) and not t_allowed(close_my_ticket(:'tk')) and not t_allowed(update_it_ticket(:'tk', null, null, null, 'x')),
  'Someone else at the campus can''t see it, reply, close it or write on it');
select pg_temp.as_('it_director');
select t_ok(t_allowed(update_it_ticket(:'tk', null, null, pg_temp.who('it_tech'))) and pg_temp.news('technology.ticket_news', pg_temp.who('campus_teacher')) = 0, 'IT gives it to a technician, which is IT''s business and sends no notice');
select pg_temp.as_('it_tech');
select t_ok(it_ticket_card(:'tk') -> 'replies' -> 0 ->> 'body' = 'It is the laptop from cart B.' and (it_ticket_card(:'tk') ->> 'may_reply')::boolean, 'The technician reads the reply on the ticket');
select t_ok(t_allowed(reply_it_ticket(:'tk', 'Is it only those two keys?', 'Wait')) and (pg_temp.tk(:'tk')).status = 'Waiting on requester', 'A technician asks, and the ticket waits');
select t_ok((select count(*) from notifications where topic = 'technology.ticket_news' and person = pg_temp.who('campus_teacher') and title = 'Your ticket ' || :'tk' || ': IT needs something from you' and title || body not like '%Keyboard%') = 1, 'The teacher is told, with no words from the ticket in the notice');
select t_ok(not t_allowed(close_my_ticket(:'tk')), 'A technician doesn''t close it as if they had sent it');
select pg_temp.as_('campus_teacher');
select t_ok(t_allowed(reply_it_ticket(:'tk', 'Yes, just those.')) and (pg_temp.tk(:'tk')).status = 'In progress', 'The answer puts it back to work');
select t_ok(pg_temp.news('technology.ticket_answered', pg_temp.who('it_tech')) = 1, 'and the technician is told');
select t_ok(not t_allowed(reply_it_ticket(:'tk', 'Still broken', 'Reopen')) and not t_allowed(reply_it_ticket(:'tk', '  ')), 'An open ticket isn''t reopened, and an empty reply isn''t sent');
select pg_temp.as_('it_director');
select t_ok(t_allowed(update_it_ticket(:'tk', 'Resolved', null, null, 'Keyboard replaced')), 'IT fixes it');
select pg_temp.as_('campus_teacher');
select t_ok(pg_temp.sent(:'tk') ->> 'resolution' = 'Keyboard replaced' and (pg_temp.sent(:'tk') ->> 'may_reopen')::boolean and pg_temp.news('technology.ticket_news', pg_temp.who('campus_teacher')) = 2, 'The teacher is told, and sees what was done');
select t_ok(t_allowed(reply_it_ticket(:'tk', 'The R key still sticks.', 'Reopen')) and (pg_temp.tk(:'tk')).status = 'Assigned' and (pg_temp.tk(:'tk')).resolved_at is null and (pg_temp.tk(:'tk')).due_at > now(), 'It isn''t fixed: the ticket is open again with the same technician and a new due time');
select t_ok(t_allowed(close_my_ticket(:'tk', 'It works now.')) and pg_temp.sent(:'tk') ->> 'status' = 'Closed' and (pg_temp.tk(:'tk')).resolution = 'Keyboard replaced', 'They close it themselves');
select t_ok(pg_temp.said(reply_it_ticket(:'tk', 'Again')) like '%is closed. Send a new ticket%' and not t_allowed(close_my_ticket(:'tk')), 'and a closed ticket stays closed');
select t_ok(core_my_requests_answer('{"op": "answer"}') ->> 'link' in ('#/campus/my-tickets', '#/work_orders/requests'), 'The assistant''s answer opens a screen they have');

-- ===== Opened for someone by the help desk =====
select pg_temp.as_('it_helpdesk');
select create_it_ticket('Badge printer offline', null, 'Printing', 'Low', null, null, null, 'demo teacher') ->> 'id' as forsome \gset
select create_it_ticket('Clock is slow', null, 'Device', 'Low', null, null, null, 'Someone at the front desk') ->> 'id' as nobody \gset
select t_ok((select requester_person from it_tickets where id = :'forsome') = pg_temp.who('campus_teacher') and (select requester_person from it_tickets where id = :'nobody') is null, 'A name that is one person on staff makes it their ticket; any other name is only a name');
select t_ok(pg_temp.said(reply_it_ticket(:'nobody', 'Hello')) like 'Nobody on staff is on record%', 'and there is no one to reply to on that one');
select pg_temp.as_('campus_teacher');
select t_ok(pg_temp.sent(:'forsome') is not null, 'The teacher sees it');

-- ===== Finding a guide =====
select t_ok((find_guides() ->> 'count')::int = 6 and not exists (select 1 from jsonb_array_elements(find_guides() -> 'guides') x where x ->> 'title' like '%captions%' or x ->> 'title' like '%loaner%'), 'Staff see the six approved guides, and neither the one waiting nor the one sent back');
select t_ok(find_guides('projector') -> 'guides' -> 0 ->> 'title' = 'Connect a laptop to the classroom display' and find_guides('locked out') -> 'guides' -> 0 ->> 'title' = 'Reset your own password', 'A search finds one by the other words people use');
select t_ok((find_guides('passw') ->> 'count')::int = 1 and (find_guides(null, 'human_resources') ->> 'count')::int = 1 and (find_guides('zebra') ->> 'count')::int = 0 and t_allowed(find_guides('100% "of _ it''s \ | & !')), 'by part of a word, by department, or not at all; and odd characters are only characters');
select t_ok(guides_for_request('My projector won''t show the laptop') -> 0 ->> 'title' = 'Connect a laptop to the classroom display' and jsonb_array_length(guides_for_request('Room is too hot')) = 0 and guides_for_request('Room is too hot', 'work_orders') -> 0 ->> 'department' = 'maintenance'
  and jsonb_array_length(guides_for_request('')) = 0, 'While a ticket is written, the guide that fits is offered, from the department that would get it');
select (guides_for_request('My projector won''t show the laptop') -> 0 ->> 'id') as gd \gset
select (read_guide(:'gd') ->> 'helped')::int as was \gset
select t_ok(t_allowed(mark_guide(:'gd', true, true)) and t_allowed(mark_guide(:'gd', true)), 'This helped is one press');
select t_ok((read_guide(:'gd') ->> 'helped')::int = :was + 1 and (read_guide(:'gd') ->> 'my_mark')::boolean
  and (select before_ticket from staff_guide_marks where guide = :'gd' and person = pg_temp.who('campus_teacher')), 'This helped counts a person once, and remembers that it saved a ticket');
select t_ok(t_allowed(mark_guide(:'gd', false)), 'A person can change their mind');
select t_ok((read_guide(:'gd') ->> 'helped')::int = :was and not (read_guide(:'gd') ->> 'may_edit')::boolean and read_guide(:'gd') -> 'next' = 'null'::jsonb, 'the count goes back, and a reader isn''t offered changes');

-- ===== Writing and approving one =====
select t_ok(pg_temp.said(save_guide(null, 'technology', 'My own guide', 'Do it my way, always.')) = 'You write guides for a department you work in.', 'A teacher doesn''t write Technology''s guides');
select t_ok(t_allowed(save_guide(null, 'campus_rbe', 'Check out the reading cart', E'1. Sign the sheet.\n2. Bring it back by 3.')), 'but can write one for their campus');
select pg_temp.as_('it_helpdesk');
select t_ok(pg_temp.said(save_guide(null, 'technology', 'Hi', 'Too short a title here')) like 'Give it a title%' and pg_temp.said(save_guide(null, 'technology', 'Watch the video', 'See the link below.', null, 'http://video.example/x')) like '%https://%'
  and pg_temp.said(save_guide(null, 'technology', 'Watch the video', 'See the link below.', null, 'https://user:pw@video.example/x')) like 'That isn''t a full web address%', 'A guide needs a title, and its link has to be https with nothing hidden in it');
select save_guide(null, 'technology', 'Zebra printer labels', E'1. Load the roll.\n2. Press Feed.', 'label maker') as sv \gset
select t_ok(:'sv'::jsonb ->> 'status' = 'Waiting' and not t_allowed(decide_guides(array[(:'sv'::jsonb ->> 'version')::uuid], true)), 'The help desk writes one and can''t approve it');
select pg_temp.as_('campus_teacher');
select t_ok((find_guides('zebra') ->> 'count')::int = 0 and not t_allowed(read_guide((:'sv'::jsonb ->> 'id')::uuid)) and not t_allowed(decide_guides(array[(:'sv'::jsonb ->> 'version')::uuid], true)), 'Until it is approved, staff can''t find it or open it');
select pg_temp.as_('it_director');
select t_ok((select x ->> 'title' from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'employee.guides') = 'Approve 2 how-to guides', 'Approving is one line on the director''s list, however many wait');
select t_ok(pg_temp.said(decide_guides(array[(:'sv'::jsonb ->> 'version')::uuid], false)) like 'Say what to change%', 'Sending one back needs a reason');
select t_ok(t_allowed(decide_guides(array[(:'sv'::jsonb ->> 'version')::uuid], true)), 'The director approves it');
select t_ok(exists (select 1 from events where name = 'employee.guide.published'), 'and the other stacks can hear that it is up');
select save_guide((:'sv'::jsonb ->> 'id')::uuid, null, 'Zebra printer labels', E'1. Load the roll, shiny side up.\n2. Press Feed.', 'label maker') as s2 \gset
select t_ok(pg_temp.said(decide_guides(array[(:'s2'::jsonb ->> 'version')::uuid], true)) like 'You wrote this one%', 'The director''s own change waits for someone else');
select pg_temp.as_('campus_teacher');
select t_ok(read_guide((:'sv'::jsonb ->> 'id')::uuid) ->> 'body' like '1. Load the roll.%', 'and staff keep reading the approved words meanwhile');
select pg_temp.as_('it_chief');
select t_ok(t_allowed(decide_guides(array[(:'s2'::jsonb ->> 'version')::uuid], true)), 'The chief over the department approves it');
do $$ begin update staff_guide_versions set body = 'Changed after approval' where status = 'Published'; raise exception 'no';
exception when others then perform t_ok(sqlerrm like 'An approved guide is not edited%', 'An approved guide can''t be changed underneath'); end $$;
select t_ok(t_allowed(retire_guide((:'sv'::jsonb ->> 'id')::uuid)), 'A manager takes one down');
select t_ok((find_guides('zebra') ->> 'count')::int = 0, 'and it is gone from the search');
select t_ok((find_guides() ->> 'may_write')::boolean and jsonb_array_length(guide_desk() -> 'departments') >= 1, 'The chief has a desk for guides');

-- ===== A sheet of guides =====
select pg_temp.as_('it_helpdesk');
create temp table sheet as select jsonb_build_array(
  jsonb_build_object('department', 'Information Technology', 'title', 'Share a file with a class', 'steps', '1. Open the file.|2. Press Share.', 'other_names', 'send, handout', 'link', ''),
  jsonb_build_object('department', 'technology', 'title', 'Scan to email', 'steps', '1. Put the page on the glass.|2. Pick Email.', 'other_names', '', 'link', 'https://video.demo-district.example/scan')) r;
select t_ok((import_rows('staff_guides', (select r from sheet), true, 'guides.csv') ->> 'status') = 'Committed', 'A sheet loads guides');
select t_ok((select count(*) from staff_guide_versions where status = 'Waiting' and title in ('Share a file with a class', 'Scan to email')) = 2, 'and each waits for approval');
select t_ok((import_rows('staff_guides', (select r from sheet), true, 'guides.csv') -> 'results' -> 0 ->> 'message') = 'Already on file', 'Loading it again is noticed');
select t_ok((select count(*) from staff_guide_versions where title = 'Scan to email') = 1, 'and changes nothing');
select t_ok(import_rows('staff_guides', '[{"department": "human_resources", "title": "Someone else''s", "steps": "1. Not mine to write."}]', false, 'x.csv') -> 'results' -> 0 ->> 'message' = 'You write guides for a department you work in.', 'for their own department only');
select pg_temp.as_('it_director');
select t_ok((decide_guides(array(select id from staff_guide_versions where status = 'Waiting' and guide in (select id from staff_guides where department = 'technology')), true) ->> 'decided')::int = 3, 'and the director approves the lot in one step');

-- ===== Someone whose access has ended =====
insert into staff_departures (person, last_day, ends_at, reason) values (pg_temp.who('campus_teacher'), current_date - 1, now() - interval '1 hour', 'Resignation');
select pg_temp.as_('campus_teacher');
select t_ok(not t_allowed(my_it_tickets()) and not t_allowed(find_guides()) and guides_for_request('projector') = '[]' and not t_allowed(reply_it_ticket(:'forsome', 'Hello')), 'gets no tickets and no guides');
