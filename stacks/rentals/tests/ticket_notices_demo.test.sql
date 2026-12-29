-- 0813: people with tickets hear once when an event moves, is cancelled or is on again.
-- Run: core/tests/run.sh stacks/rentals/tests/ticket_notices_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('tk' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('tk' || key)::uuid, key from demo_personas where person is not null;
create function tn_as(p_persona text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('tk' || p_persona)::uuid::text, false) $$;
create function tn_mail(p_like text default '%') returns bigint language sql security definer as $$ select count(*) from email_outbox where kind = 'tickets:event' and subject like p_like $$;
create function tn_body(p_to text) returns text language sql security definer as $$ select body from email_outbox where kind = 'tickets:event' and to_email = p_to order by created_at desc limit 1 $$;
create function tn_at(p_days int, p_time text) returns text language sql as $$ select ((((now() at time zone 'America/Chicago')::date + p_days) + p_time::time) at time zone 'America/Chicago')::text $$;
create function tn_ev(p_more jsonb default '{}') returns jsonb language sql as $$ select jsonb_build_object('title', 'Spring musical', 'kind', 'Fine arts', 'campus', (ticket_events_list() -> 'campuses' -> 0 ->> 'value'), 'venue', 'Auditorium', 'starts_at', tn_at(9, '19:00'), 'price', '0', 'capacity', '200') || p_more $$;
insert into guardians (id, full_name, email, language) values ('f1000000-0000-0000-0000-0000000000e1', 'Rosa Vega', 'rosa@example.org', 'es');
set role authenticated;
select tn_as('fr_coordinator');
select ticket_events_list() -> 'campuses' -> 0 ->> 'value' as campus \gset
select ticket_event_save(tn_ev()) ->> 'id' as ev \gset
select t_ok(not t_allowed(ticket_issue(:'ev', 'Lund family', 2, 'not an address')), 'An address that isn''t one is refused');
select ticket_issue(:'ev', 'Lund family', 2, ' Lund@Example.org ') as i1 \gset
select t_ok(t_allowed(:'i1'::jsonb) and (select count(*) = 2 from jsonb_array_elements(ticket_event(:'ev') -> 'tickets') t where t ->> 'email' = 'lund@example.org'), 'Tickets can carry an email, and the staff who hand them out see it');
select t_ok(t_allowed(ticket_issue(:'ev', 'Vega family', 1, 'rosa@example.org')) and t_allowed(ticket_issue(:'ev', 'Walk in', 1)) and t_allowed(ticket_issue(:'ev', 'Gone family', 1, 'gone@example.org')), 'or none');
select t_ok(t_allowed(ticket_void((select (t ->> 'id')::uuid from jsonb_array_elements(ticket_event(:'ev') -> 'tickets') t where t ->> 'holder' = 'Gone family'), 'Given back')), 'One is given back');

select ticket_event_save(tn_ev(jsonb_build_object('id', :'ev', 'note', 'Doors at 6:30', 'capacity', '250'))) as s0 \gset
select t_ok((:'s0'::jsonb ->> 'told')::int = 0 and tn_mail() = 0, 'More seats or a new note is not news');
select ticket_event_save(tn_ev(jsonb_build_object('id', :'ev', 'starts_at', tn_at(10, '18:30')))) as s1 \gset
select t_ok((:'s1'::jsonb ->> 'told')::int = 2 and tn_mail('Changed: Spring musical') = 1 and tn_mail('Cambió: Spring musical') = 1, 'Moved a day: each address with a ticket that still works hears once, however many tickets it has');
select t_ok(tn_body('lund@example.org') ~ 'It is now: .* at 6:30 PM, .*Auditorium' and tn_body('lund@example.org') ~ 'It was: .* at 7:00 PM' and tn_body('lund@example.org') ~ 'still work', 'The email gives the new day, the old one, and says the tickets still work');
select t_ok(tn_body('rosa@example.org') ~ 'Ahora es: [a-záé]+ \d+ de [a-z]+ de \d{4} a las 6:30 p\. m\.' and tn_body('rosa@example.org') !~ 'It is now', 'A parent whose language is Spanish reads it in Spanish');
select ticket_event_save(tn_ev(jsonb_build_object('id', :'ev', 'starts_at', tn_at(10, '18:30')))) as s2 \gset
select t_ok((:'s2'::jsonb ->> 'told')::int = 0 and tn_mail() = 2, 'Saved again with nothing changed: nobody hears');
select ticket_event_save(tn_ev(jsonb_build_object('id', :'ev', 'starts_at', tn_at(10, '18:30'), 'status', 'Cancelled'))) as s3 \gset
select t_ok((:'s3'::jsonb ->> 'told')::int = 2 and tn_mail('Cancelled: Spring musical') = 1 and tn_body('lund@example.org') ~ 'no longer work', 'Cancelled: they hear, and that the tickets no longer work');
select ticket_event_save(tn_ev(jsonb_build_object('id', :'ev', 'starts_at', tn_at(11, '18:30'), 'status', 'Cancelled'))) as s4 \gset
select t_ok((:'s4'::jsonb ->> 'told')::int = 0, 'A change to a cancelled event is not news');
select ticket_event_save(tn_ev(jsonb_build_object('id', :'ev', 'starts_at', tn_at(11, '18:30'), 'status', 'Open'))) as s5 \gset
select t_ok((:'s5'::jsonb ->> 'told')::int = 2 and tn_mail('Back on: Spring musical') = 1, 'On again: they hear that too');
reset role;
update settings set value = 'false' where key = 'rental_ticket_notices_on';
set role authenticated;
select ticket_event_save(tn_ev(jsonb_build_object('id', :'ev', 'starts_at', tn_at(12, '18:30')))) as s6 \gset
select t_ok((:'s6'::jsonb ->> 'told')::int = 0, 'With the district''s switch off, nobody hears');
reset role;
update settings set value = 'true' where key = 'rental_ticket_notices_on';
update ticket_events set starts_at = now() - interval '3 hours' where id = :'ev';
set role authenticated;
select ticket_event_save(tn_ev(jsonb_build_object('id', :'ev', 'starts_at', (now() - interval '2 hours')::text, 'status', 'Cancelled'))) as s7 \gset
select t_ok(t_allowed(:'s7'::jsonb) and (:'s7'::jsonb ->> 'told')::int = 0, 'An event already past is not news');
