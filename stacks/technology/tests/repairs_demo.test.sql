-- The help desk's repairs (0824 to 0827): a photo on a ticket, a loaner that comes back when the repair closes, a due time in
-- working hours, and rules that say who a new ticket goes to.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_checkout.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fd', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fd", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fd', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.who(p text) returns uuid language sql as $$ select person from demo_personas where key = p $$;
create function pg_temp.tk(p_id text) returns it_tickets language sql as $$ select * from it_tickets where id = p_id $$;
\set SHA  'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
\set SHB  'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'

-- ===== A photo on a ticket (0824) =====
select pg_temp.as_('campus_principal');
select create_it_ticket('Cracked screen', 'Dropped in the hall', 'Device', 'Medium', 'RBE', '104') ->> 'id' as tk \gset
select it_ticket_photo_path(:'tk', :'SHA') ->> 'path' as path \gset
select t_ok(:'path' = 'a0000000-0000-0000-0000-000000000001/' || :'tk' || '/' || :'SHA' || '.jpg' and it_ticket_photo_path(:'tk', :'SHA') ->> 'bucket' = 'work-order-photos', 'The server names the folder, in the store work order photos use');
select t_ok(it_ticket_photo_access(:'path', true) and not work_order_photo_access(:'path', true) and not work_order_photo_access(:'path', false), 'The person who sent it may store a photo there, by the ticket''s rule and not the work order''s');
select t_ok(t_allowed(add_it_ticket_photo(:'tk', :'path', :'SHA', 2048)), 'and it is recorded');
select t_ok((add_it_ticket_photo(:'tk', :'path', :'SHA', 2048) ->> 'already')::boolean and jsonb_array_length(it_ticket_photos(:'tk') -> 'photos') = 1, 'once');
select t_ok(pg_temp.said(add_it_ticket_photo(:'tk', 'elsewhere/' || :'SHA' || '.jpg', :'SHA', 2048)) like 'The photo was not stored%' and pg_temp.said(add_it_ticket_photo(:'tk', replace(:'path', :'SHA', :'SHB'), :'SHB', 20000000)) like '%up to 10 MB%' and not t_allowed(it_ticket_photo_path(:'tk', 'x')) and not t_allowed(it_ticket_photo_path(:'tk', :'SHB', 'exe')), 'One stored elsewhere, too large, or not a photo is refused');
select pg_temp.as_('hr_director');
select t_ok(not t_allowed(it_ticket_photos(:'tk')) and not it_ticket_photo_access(:'path', false) and not t_allowed(it_ticket_photo_path(:'tk', :'SHB')), 'Someone else on staff can''t see it or add one');
select pg_temp.as_('it_tech');
select t_ok(it_ticket_photo_access(:'path', false) and (it_ticket_photos(:'tk') ->> 'may_add')::boolean, 'Technology sees it and may add its own');
select t_ok(bool_and(t_allowed(add_it_ticket_photo(:'tk', replace(:'path', :'SHA', repeat(n::text, 64)), repeat(n::text, 64), 1000))), 'up to') from generate_series(1, 5) n;
select t_ok(pg_temp.said(it_ticket_photo_path(:'tk', :'SHB')) like '%already has 6 photos%', 'six');
select t_ok(t_allowed(update_it_ticket(:'tk', 'Resolved', null, null, 'New screen')), 'Fixed (1)');
select t_ok(not (it_ticket_photos(:'tk') ->> 'may_add')::boolean and not it_ticket_photo_access(:'path', true) and it_ticket_photo_access(:'path', false), 'A fixed ticket keeps its photos and takes no more');
select t_ok(not has_table_privilege('authenticated', 'it_ticket_photos', 'select'), 'The table is read only through the functions');

-- ===== A loaner on the repair ticket, and a ticket from a damage record (0825) =====
create function pg_temp.lo(p_id text) returns it_loaners language sql as $$ select * from it_loaners where ticket = p_id order by back_on nulls first limit 1 $$;
create function pg_temp.dev(p_tag text) returns uuid language sql as $$ select id from records where kind = 'device' and key = p_tag $$;
select key as free from records r where kind = 'device' and coalesce(data ->> 'status', 'In service') = 'In service' and data ->> 'location' = 'RBE' and not exists (select 1 from checkouts c where c.device = r.id and closed_on is null) and not exists (select 1 from it_tickets t where t.device = r.id and t.status not in ('Resolved', 'Closed')) order by key limit 1 \gset
select key as free2 from records r where kind = 'device' and key > :'free' and coalesce(data ->> 'status', 'In service') = 'In service' and data ->> 'location' = 'RBE' and not exists (select 1 from checkouts c where c.device = r.id and closed_on is null) and not exists (select 1 from it_tickets t where t.device = r.id and t.status not in ('Resolved', 'Closed')) order by key limit 1 \gset
select pg_temp.as_('campus_principal');
select create_it_ticket('My laptop won''t start', null, 'Device', 'High', 'RBE', '12') ->> 'id' as tk \gset
select t_ok(not t_allowed(hand_out_loaner(:'tk', :'free')) and not (it_ticket_card(:'tk') -> 'loaner' ? 'may_hand'), 'The person who sent a ticket can''t lend themselves a device');
select pg_temp.as_('it_tech');
select t_ok((it_ticket_card(:'tk') #>> '{loaner,may_hand}')::boolean and it_ticket_card(:'tk') #>> '{loaner,to,0,value}' = 'Sender' and jsonb_array_length(it_ticket_card(:'tk') #> '{loaner,to}') = 1, 'Technology is offered a loaner for whoever sent it');
select t_ok(pg_temp.said(hand_out_loaner(:'tk', 'NO-SUCH')) like 'No device has%' and pg_temp.said(hand_out_loaner(:'tk', :'free', 'Sender', current_date - 5)) like '%past%' and pg_temp.said(hand_out_loaner(:'tk', :'free', 'Student')) like 'No student%', 'An unknown tag, a past date and a student nobody knows are refused in words');
select t_ok(t_allowed(hand_out_loaner(:'tk', :'free')), 'It is handed out (1)');
select t_ok(it_ticket_card(:'tk') #>> '{loaner,words}' like :'free' || ' is out to %, until the repair is done.' and pg_temp.said(hand_out_loaner(:'tk', :'free2')) like '%already has a loaner%', 'and the ticket says who has it, until the repair is done');
select pg_temp.as_('it_director');
select t_ok(pg_temp.said(change_device(:'free', '{"status": "Retired"}', 'Broken')) like '%out as a loaner%' and it_device(:'free') ->> 'loaner' like '%is out to%', 'A device on loan can''t be retired, and its page says where it is');
select pg_temp.as_('it_tech');
select t_ok(t_allowed(update_it_ticket(:'tk', 'Resolved', null, null, 'New power supply')), 'The repair is done (1)');
select t_ok((pg_temp.lo(:'tk')).due_on = _access_today() and (pg_temp.lo(:'tk')).back_on is null, 'so the loaner is due back today, and stays on the list until it is back');
select t_ok(exists (select 1 from notifications where topic = 'technology.ticket_news' and person = pg_temp.who('campus_principal') and title || body like '%' || :'tk' || '%' and body like '%The loaner, ' || :'free' || ', is due back now.%'), 'and the person is told');
update it_loaners set due_on = _access_today() - 3 where ticket = :'tk';
select t_ok(shared_screen('technology', 'Loaners') -> 'sections' -> 0 -> 'rows' -> 0 ->> 'status' = '3 days late' and exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'title' = 'Loaners past due: 1'), 'Three days on it is on the past due list, and on the list of whoever handed it out');
select t_ok(t_allowed(take_back_loaner((pg_temp.lo(:'tk')).id, 'Worn')), 'It is back (1)');
select t_ok((pg_temp.lo(:'tk')).back_as = 'Returned' and (pg_temp.lo(:'tk')).condition_in = 'Worn' and not t_allowed(take_back_loaner((pg_temp.lo(:'tk')).id)), 'and off the list, once');

-- From a damage record, for a student
select l.id as loss, d.key as broke from checkout_losses l join checkouts c on c.id = l.checkout join records d on d.id = c.device where l.kind = 'Damaged' and l.ticket is null limit 1 \gset
select pg_temp.as_('it_network');
select t_ok(not t_allowed(open_repair_ticket(:'loss')) and not (shared_screen('technology', 'Loaners')::text like '%Damaged devices%'), 'A technician with no campus on Check-out doesn''t see its damage records');
select pg_temp.as_('campus_secretary');
select t_ok((select (x ->> 'may_repair')::boolean from jsonb_array_elements(checkout_overview() -> 'losses') x where x ->> 'id' = :'loss'), 'The campus office may open a repair ticket from a damage record');
select open_repair_ticket(:'loss') ->> 'id' as rk \gset
select t_ok((pg_temp.tk(:'rk')).device = pg_temp.dev(:'broke') and (pg_temp.tk(:'rk')).title like 'Repair %' and (select not bool_or((pg_temp.tk(:'rk'))::text ilike '%' || s.last_name || '%') from students s join checkout_losses l on l.student = s.id where l.id = :'loss'), 'The ticket names the device and never the student');
select t_ok((open_repair_ticket(:'loss') ->> 'already')::boolean and (select x ->> 'ticket' from jsonb_array_elements(checkout_overview() -> 'losses') x where x ->> 'id' = :'loss') = :'rk', 'one ticket to a record, and the record says which');
select pg_temp.as_('it_network');
select t_ok(pg_temp.said(hand_out_loaner(:'rk', :'free', 'Student')) like '%campus named for them%', 'A student''s loaner needs the campus on Check-out');
select pg_temp.as_('it_tech');
select t_ok(t_allowed(hand_out_loaner(:'rk', :'free', 'Student', _access_today() + 14)), 'With it, the loaner goes to the student (1)');
select t_ok((pg_temp.lo(:'rk')).holder = 'A student' and exists (select 1 from checkouts c join checkout_losses l on l.student = c.student where l.id = :'loss' and c.id = (pg_temp.lo(:'rk')).checkout and c.closed_on is null and c.due_on = _access_today() + 14), 'as a check-out on that student''s own list');
select pg_temp.as_('it_network');
select t_ok(shared_screen('technology', 'Loaners')::text like '%A student at Riverbend%', 'Somebody in Technology who doesn''t cover that campus reads "A student", not the name');
select pg_temp.as_('it_tech');
select t_ok(t_allowed(update_it_ticket(:'rk', 'Resolved', null, null, 'New screen')), 'Repaired (1)');
select t_ok((select c.due_on = _access_today() from checkouts c where c.id = (pg_temp.lo(:'rk')).checkout), 'The student''s check-out is due today too');
select pg_temp.as_('campus_secretary');
select t_ok((check_in(t_rec('location', 'RBE'), jsonb_build_array(jsonb_build_object('code', :'free', 'condition', 'Good'))) ->> 'done') = '1', 'The campus office scans it in (1)');
select t_ok((pg_temp.lo(:'rk')).back_as = 'Returned', 'and it is off the Loaners list too');

-- ===== When it is due, in support hours (0826) =====
-- A calendar of its own, so the days don't move with today's date: a Thursday and a Friday at school, then a Monday off.
create function pg_temp.at_(p text) returns timestamptz language sql as $$ select p::timestamp at time zone 'America/Chicago' $$;
delete from school_days where day between '2027-02-08' and '2027-02-28';
insert into school_days (org_id, year, day, kind) select 'a0000000-0000-0000-0000-000000000001', (select id from school_years where '2027-02-10' between starts_on and ends_on and org_id = 'a0000000-0000-0000-0000-000000000001'), d::date, case when d::date = '2027-02-15' then 'holiday' else 'instruction' end
  from generate_series('2027-02-08'::date, '2027-02-26', '1 day') d where extract(isodow from d) < 6;
select t_ok(_it_add_hours(pg_temp.at_('2027-02-11 15:30'), 3) = pg_temp.at_('2027-02-12 09:30'), 'Three hours from 3:30 on a Thursday is 9:30 on Friday');
select t_ok(_it_add_hours(pg_temp.at_('2027-02-12 15:30'), 8) = pg_temp.at_('2027-02-16 14:30'), 'Eight hours from Friday afternoon skip the weekend and Monday''s holiday');
select t_ok(_it_add_hours(pg_temp.at_('2027-02-13 11:00'), 4) = pg_temp.at_('2027-02-16 11:30'), 'One sent on Saturday starts when Technology does');
select t_ok(_it_add_hours(pg_temp.at_('2029-06-08 15:30'), 3) = pg_temp.at_('2029-06-11 09:30'), 'Past the last calendar, Monday to Friday count');
select t_ok(_it_minutes_between(pg_temp.at_('2027-02-12 16:00'), pg_temp.at_('2027-02-16 08:00')) = 60, 'Friday at 4:00 to Tuesday at 8:00 is one hour of support');
update settings set value = '"late"' where key = 'it_day_starts';
select t_ok(_it_add_hours(pg_temp.at_('2027-02-11 15:30'), 3) = pg_temp.at_('2027-02-12 09:30'), 'A time nobody can read falls back to 7:30 to 4:30');
update settings set value = '"07:30"' where key = 'it_day_starts';
update settings set value = 'false' where key = 'it_count_support_hours';
select t_ok(_it_add_hours(pg_temp.at_('2027-02-12 15:30'), 8) = pg_temp.at_('2027-02-12 23:30'), 'A district that turns it off counts every hour');
update settings set value = 'true' where key = 'it_count_support_hours';

select pg_temp.as_('campus_principal');
select create_it_ticket('Projector is dim', null, 'Classroom AV', 'High', 'RBE', '3') ->> 'id' as tk \gset
select t_ok((pg_temp.tk(:'tk')).due_at = _it_add_hours((pg_temp.tk(:'tk')).created_at, 8), 'A new ticket is due by the same clock');
select pg_temp.as_('it_tech');
select t_ok(t_allowed(update_it_ticket(:'tk', null, null, pg_temp.who('it_tech'))) and t_allowed(reply_it_ticket(:'tk', 'Which room is it now?', 'Wait')), 'IT asks a question and waits (1)');
select t_ok((pg_temp.tk(:'tk')).waiting_since is not null and (select sla from it_ticket_sla where ticket = :'tk') = 'Paused', 'and the clock stops');
update it_tickets set waiting_since = now() - interval '9 days', due_at = now() - interval '8 days' where id = :'tk';
select t_ok((select sla from it_ticket_sla where ticket = :'tk') = 'Paused' and not exists (select 1 from jsonb_array_elements(it_tickets_page('Past due') -> 'rows') x where x ->> 'id' = :'tk'), 'Nine days without an answer isn''t late');
select (pg_temp.tk(:'tk')).due_at as was, _it_minutes_between((pg_temp.tk(:'tk')).waiting_since, now()) as gap \gset
select pg_temp.as_('campus_principal');
select t_ok(t_allowed(reply_it_ticket(:'tk', 'Room 3 still')), 'They answer (1)');
select t_ok((pg_temp.tk(:'tk')).due_at = _it_add_hours(:'was'::timestamptz, :gap / 60.0) and (pg_temp.tk(:'tk')).paused_minutes = :gap and (pg_temp.tk(:'tk')).waiting_since is null and (select sla from it_ticket_sla where ticket = :'tk') <> 'Paused', 'and the time it waited is added back');
select pg_temp.as_('it_director');
select t_ok(t_allowed(update_it_ticket(:'tk', null, 'Low')), 'A lower priority (1)');
select t_ok((pg_temp.tk(:'tk')).due_at = _it_add_hours((pg_temp.tk(:'tk')).created_at, 72 + :gap / 60.0), 'counts from when it was sent, and keeps the time it waited');

-- ===== Rules for who a new ticket goes to (0827) =====
create function pg_temp.new_(cat text, loc text) returns text language sql as $$ select create_it_ticket('Rule test', null, cat, 'Low', loc) ->> 'id' $$;
select pg_temp.as_('campus_principal');
select pg_temp.new_('Network', 'FHS') as t0 \gset
select t_ok((pg_temp.tk(:'t0')).assigned_to is null and (pg_temp.tk(:'t0')).status = 'New', 'With no rules a new ticket waits for a person');
select pg_temp.as_('it_tech');
select t_ok(not t_allowed(save_ticket_rule('anyone')) and shared_screen('technology', 'Ticket rules') -> 'actions' = '[]', 'A technician reads the rules and can''t write one');
select pg_temp.as_('it_director');
select t_ok(pg_temp.said(save_ticket_rule('person:' || pg_temp.who('it_helpdesk'))) like 'Nobody there can work%' and pg_temp.said(save_ticket_rule('anyone', 'Plumbing')) like 'Choose a kind%' and pg_temp.said(save_ticket_rule('anyone', null, 'NOWHERE')) like 'Choose a campus%' and pg_temp.said(save_ticket_rule('person:x')) like 'Choose who%', 'Somebody who can''t work tickets, an unknown kind or an unknown campus is refused');
select t_ok(t_allowed(save_ticket_rule('person:' || pg_temp.who('it_network'), 'Network')) and t_allowed(save_ticket_rule('person:' || pg_temp.who('it_tech'), 'Network', 'RBE')) and t_allowed(save_ticket_rule('role:Specialist')), 'A manager writes three (1)');
select pg_temp.as_('campus_principal');
select pg_temp.new_('Network', 'FHS') as t1, pg_temp.new_('Network', 'RBE') as t2, pg_temp.new_('Printing', 'RBE') as t3 \gset
select t_ok((pg_temp.tk(:'t1')).assigned_to = pg_temp.who('it_network') and (pg_temp.tk(:'t2')).assigned_to = pg_temp.who('it_tech') and (pg_temp.tk(:'t1')).status = 'Assigned', 'The closest rule wins');
select t_ok((pg_temp.tk(:'t3')).assigned_to in (select a.person_id from role_assignments a where a.role = 'Specialist') and (select count(*) from it_tickets where assigned_to = (pg_temp.tk(:'t3')).assigned_to and status not in ('Resolved', 'Closed') and id <> :'t3')
  = (select min(n) from (select (select count(*) from it_tickets t where t.assigned_to = a.person_id and t.status not in ('Resolved', 'Closed') and t.id <> :'t3') n from role_assignments a where a.role = 'Specialist' and a.department_id = 'technology' and assignment_active(a)) z), 'and a role''s ticket goes to whoever has the fewest open');
select t_ok(exists (select 1 from notifications where person = pg_temp.who('it_network') and topic = 'technology.ticket_assigned' and title || body || coalesce(link, '') like '%' || :'t1' || '%') and (pg_temp.tk(:'t0')).assigned_to is null, 'They are told, and a ticket already open doesn''t move');
select pg_temp.as_('it_director');
select t_ok(it_ticket_card(:'t1') ->> 'rule' = 'A rule sent it to them: Network, any campus.', 'The ticket says a rule sent it');
select t_ok(t_allowed(update_it_ticket(:'t1', null, null, pg_temp.who('it_tech'))), 'A person gives it to somebody else (1)');
select t_ok((it_ticket_card(:'t1') -> 'rule') = 'null', 'and then it is theirs, not the rule''s');
select t_ok(t_allowed(save_ticket_rule('person:' || pg_temp.who('it_tech'), 'Network')) and (select count(*) from it_ticket_rules where category = 'Network' and location is null) = 1, 'Writing it again changes the one rule');
update people set active = false where id = pg_temp.who('it_tech');
select pg_temp.as_('campus_principal');
select pg_temp.new_('Network', 'RBE') as t4 \gset
select t_ok((pg_temp.tk(:'t4')).assigned_to <> pg_temp.who('it_tech'), 'A rule for somebody who has left is passed over for the next one');
update people set active = true where id = pg_temp.who('it_tech');
select pg_temp.as_('it_director');
select t_ok(bool_and(t_allowed(remove_ticket_rule(id))), 'They come off (1)') from it_ticket_rules;
select t_ok(shared_screen('technology', 'Ticket rules') #>> '{sections,0,empty}' like 'No rules%', 'and a person gives out every ticket again');
