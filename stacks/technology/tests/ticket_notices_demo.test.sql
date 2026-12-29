-- 0810: a technician hears when a ticket is given to them and when it is past due, then their supervisor does. On the demo district, with
-- made-up people; no message leaves the database.
-- Run: core/tests/run.sh stacks/technology/tests/ticket_notices_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\set A 'a0000000-0000-0000-0000-000000000001'
select set_config('k12.org', :'A', false);
insert into auth.users (id, is_anonymous) select md5('tk' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('tk' || key)::uuid, key from demo_personas where person is not null;
create function tk_as(p_persona text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('tk' || p_persona)::uuid::text, false) $$;
select person as tech from demo_personas where key = 'it_tech' \gset
select _it_lead() as lead, _supervisor_of(:'tech') as boss \gset
select t_ok(:'lead' is not null, 'Information Technology has a head to tell');
update it_tickets set status = 'Closed'; delete from notifications; delete from email_outbox;

-- ===== Given to someone =====
select key as disp from demo_personas p where p.person is not null and p.person <> :'tech' and has_capability(p.person, 'technology.ticket.assign') and has_capability(p.person, 'technology.ticket.create') order by key limit 1 \gset
set role authenticated; select tk_as(:'disp');
select create_it_ticket('Projector shows a red light, room of Jamie Lopez', 'Private words', 'Classroom AV', 'High', null, null, null, null, 'Web form', :'tech') ->> 'id' as t1 \gset
reset role;
select t_ok((select count(*) = 1 and min(title) = 'Ticket ' || :'t1' || ' is yours' and min(body) ~ '^High priority\. Due .*M\. Open it to see what they need\.$' and min(link) = '#/technology/my-work?t=' || :'t1' from notifications where person = :'tech'), 'The technician hears that it is theirs, how urgent, and by when');
select t_ok(not exists (select 1 from notifications where title || body ~ 'Projector|Jamie|Private') and not exists (select 1 from email_outbox where subject || body ~ 'Projector|Jamie|Private'), 'with none of the ticket''s own words');
set role authenticated; select tk_as(:'disp');
select update_it_ticket(:'t1', null, null, :'tech', 'A note');
select create_it_ticket('Nobody has this', null, 'Device', 'Low') ->> 'id' as t2 \gset
reset role;
select t_ok((select count(*) from notifications where person = :'tech') = 1, 'Saving it again for the same person says nothing, nor does a ticket nobody has');
set role authenticated; select tk_as('it_tech');
select create_it_ticket('My own find', null, 'Device', 'Low') ->> 'id' as t3 \gset
select update_it_ticket(:'t3', null, null, :'tech');
reset role;
select t_ok((select count(*) from notifications where person = :'tech') = 1, 'Taking one yourself says nothing');

-- ===== Past due =====
delete from notifications;
select t_ok(_daily_technology_notices() = 0, 'Nothing is said while there is time left');
update it_tickets set due_at = now() - interval '1 hour' where id = :'t1';
select _daily_technology_notices();
select t_ok((select count(*) = 1 and min(title) = 'Ticket ' || :'t1' || ' is past due' and min(link) = '#/technology/my-work?t=' || :'t1' from notifications where person = :'tech') and (select count(*) from notifications) = 1, 'The technician hears first, alone');
select t_ok(_daily_technology_notices() = 0, 'once');
update it_tickets set due_at = now() - interval '25 hours', late_told = now() - interval '25 hours' where id = :'t1';
delete from notifications;
select _daily_technology_notices();
select t_ok((select count(*) = 1 and bool_and(person = coalesce(:'boss', :'lead')::uuid) and min(title) = 'Ticket ' || :'t1' || ' is still past due' and min(body) ~ ('^' || :'t1' || ': high priority, was due .*, with ') from notifications), 'A day later the supervisor hears, with who has it');
select t_ok(_daily_technology_notices() = 0, 'once');
delete from notifications;
update it_tickets set due_at = now() - interval '5 minutes' where id = :'t2';
select _daily_technology_notices();
select t_ok((select count(*) = 1 and bool_and(person = :'lead'::uuid) and min(body) ~ 'with nobody' from notifications), 'One that nobody has goes to the head of the department at once');
delete from notifications;
update it_tickets set status = 'Waiting on requester', due_at = now() - interval '3 days' where id in (:'t1', :'t2');
select t_ok(_daily_technology_notices() = 0, 'One that waits on the person who asked is not anybody''s in IT to be told about');

-- ===== A new time, the switch, the hourly sweep =====
update it_tickets set status = 'Assigned', due_at = now() - interval '2 hours' where id = :'t1';
select t_ok(_daily_technology_notices() = 1, 'A ticket opened again with a new time is told again');
delete from notifications;
update it_tickets set due_at = now() - interval '3 hours' where id = :'t1';
update settings set value = 'false' where org_id = :'A' and key = 'it_notices_on';
select _it_tell_assigned(:'t1');
select t_ok(_daily_technology_notices() = 0 and not exists (select 1 from notifications), 'With the switch off nobody is told');
update settings set value = 'true' where org_id = :'A' and key = 'it_notices_on';
select set_config('request.jwt.claim.sub', '', false);
select t_ok(sweep_all_organizations() -> 'demo' ? 'tickets_past_due', 'The hourly sweep looks at tickets');
select set_config('k12.org', :'A', false);
select t_ok((select count(*) from notifications where topic = 'technology.ticket_late') = case when extract(isodow from now() at time zone _tz()) < 6 and (now() at time zone _tz())::time between '07:00' and '18:00' then 1 else 0 end, 'in working hours only');
