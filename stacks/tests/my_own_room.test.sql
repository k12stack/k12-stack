-- "It's cold in my room" (0770): the person's own room, from the directory and the published class schedule, and the one short
-- question before anything is sent. Run: core/tests/run.sh stacks/tests/my_own_room.test.sql
-- fixture: none
\i stacks/student/tests/sis_fixture.sql
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'facilities'), ('a0000000-0000-0000-0000-000000000001', 'technology') on conflict do nothing;
insert into school_terms (id, year, seq, name, starts_on, ends_on) values
  ('f2100000-0000-0000-0000-000000000001', :'YEAR', 1, 'Fall', current_date - 100, current_date - 10), ('f2100000-0000-0000-0000-000000000002', :'YEAR', 2, 'Spring', current_date - 9, current_date + 200);
create function pg_temp.as_(p uuid) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', p)::text, false), set_config('request.jwt.claim.sub', p::text, false) $$;
create function t_rooms(p text default 'facilities.request') returns text language sql as $$
  select coalesce(string_agg((x ->> 'value') || '@' || coalesce(x ->> 'location_key', '?'), ', ' order by o), '') from jsonb_array_elements(process_step(p, 'choices', '{"fact":"room"}') -> 'answer') with ordinality y(x, o) $$;
create function t_campus() returns text language sql as $$
  select string_agg(x ->> 'value', ',' order by x ->> 'value') from jsonb_array_elements(process_step('facilities.request', 'choices', '{"fact":"location_key"}') -> 'answer') x where (x ->> 'mine')::boolean $$;
create function t_ask(p jsonb, p_key text default 'facilities.request') returns text language sql as $$ select process_step(p_key, 'preview', p) -> 'answer' ->> 'ask' $$;
create function pg_temp.teach(p_id int, p_campus uuid, p_teacher uuid, p_room text, p_out boolean default true, p_term uuid default null) returns void language sql as $$
  insert into schedule_sections (id, year, campus, course, section, period, teacher, room, status, published_at, term)
    values (('f5000000-0000-0000-0000-' || lpad(p_id::text, 12, '0'))::uuid, 'f2000000-0000-0000-0000-000000000001', p_campus, 'f4000000-0000-0000-0000-000000000001', p_id::text, p_id::text, p_teacher, p_room,
            case when p_out then 'Published' else 'Draft' end, case when p_out then now() end, p_term) $$;

-- ===== Nothing on file: it is asked, with their campus already known =====
select pg_temp.as_(:'TCH');
select t_ok(t_rooms() = '' and t_campus() = 'RBE', 'A teacher with no room on file is offered none, and their own campus is marked');
select t_ok((select x ->> 'mine' from jsonb_array_elements(my_processes() -> 'items') p, jsonb_array_elements(p -> 'facts') x where p ->> 'key' = 'facilities.request' and x ->> 'key' = 'room') = 'true', 'The room says it can be looked up');

-- ===== The directory =====
insert into staff_contacts (person, room) values (:'TCH', 'Room 204'), (:'TCH2', '12'), (:'STUD', 'Administration, office 9');
select t_ok(t_rooms() = 'Room 204@RBE' and t_rooms('technology.request') = 'Room 204@RBE', 'The directory''s room, at the campus they are assigned to, for maintenance and for technology');
select pg_temp.as_(:'TCH2');
select t_ok(t_rooms() = 'Room 12@RBE', 'Each person gets their own room and nobody else''s, and a bare number reads as a room');
select pg_temp.as_(:'STUD');
select t_ok(t_rooms() = 'Administration, office 9@?' and t_campus() is null, 'An office with no campus is known, and the building is still asked');

-- ===== The class schedule =====
select pg_temp.as_(:'TCH');
select pg_temp.teach(1, :'RBE', :'TCH', 'Rm. 204'), pg_temp.teach(2, :'RBE', :'TCH', '210');
select t_ok(t_rooms() = 'Room 204@RBE', 'A teacher who also teaches elsewhere still has one room: the one in the directory');
update staff_contacts set room = 'Room 118' where person = :'TCH';
select t_ok(t_rooms() = 'Room 118@RBE, Room 204@RBE, Room 210@RBE', 'When the directory and the schedule disagree, none is picked for them');
delete from staff_contacts where person = :'TCH';
select t_ok(t_rooms() = 'Room 204@RBE, Room 210@RBE', 'With nothing in the directory, the rooms they teach in');
delete from schedule_sections where section = '2';
select t_ok(t_rooms() = 'Room 204@RBE', 'and one room is one answer');
select pg_temp.teach(3, :'RBE', :'TCH', '301', false), pg_temp.teach(4, :'RBE', :'TCH', '302', true, 'f2100000-0000-0000-0000-000000000001'), pg_temp.teach(5, :'RBE', :'TCH2', '303');
select t_ok(t_rooms() = 'Room 204@RBE', 'A draft, a term that is over and another teacher''s class don''t count');
update school_years set status = 'Closed' where id = :'YEAR';
select t_ok(t_rooms() = '', 'and neither does a year that is over');
update school_years set status = 'Current' where id = :'YEAR';

-- ===== Two campuses =====
insert into role_assignments (person_id, department_id, role, supervisor) values (:'TCH', 'campus_oak', 'Teacher', :'PRN2');
delete from schedule_sections;
insert into staff_contacts (person, room) values (:'TCH', '204');
select t_ok(t_rooms() = '' and t_campus() = 'OAK,RBE', 'A room that could be at either of two campuses isn''t guessed');
select pg_temp.teach(6, :'OAK', :'TCH', 'Room 204');
select t_ok(t_rooms() = 'Room 204@OAK', 'and is known once the schedule says which');
select pg_temp.teach(7, :'RBE', :'TCH', 'Room 204');
select t_ok(t_rooms() = 'Room 204@OAK, Room 204@RBE', 'The same number at both campuses stays two rooms');

-- ===== The one question =====
select pg_temp.as_(:'TCH2');
select t_ok(t_ask('{"mine":true,"facts":{"title":"Room is too cold","location_key":"RBE","room":"Room 204","category":"HVAC"}}') = 'Would you like me to put in a work order for your room 204?', 'Their own room');
select t_ok(t_ask('{"facts":{"title":"Room is too cold","location_key":"RBE","room":"204"}}') = 'Would you like me to put in a work order for room 204 at Riverbend Elementary?', 'A room they named says where');
select t_ok(t_ask('{"facts":{"title":"Lights","location_key":"RBE","room":"Gym"}}') = 'Would you like me to put in a work order for the gym at Riverbend Elementary?', 'and so does a place with a name');
select t_ok(t_ask('{"mine":true,"facts":{"title":"Projector is out","location_key":"RBE","room":"Room 204"}}', 'technology.request') = 'Would you like me to put in a technology work order for your room 204?', 'Technology asks the same way');
select t_ok(t_ask('{"mine":true,"facts":{"title":"Cold","location_key":"RBE"}}') is null, 'There is no question while something is still missing');
select t_ok((select count(*) from work_orders) = 0 and (select count(*) from it_tickets) = 0, 'and asking sends nothing');

select t_ok(t_ask('{"facts":{"title":"There''s a leak in the library ceiling","location_key":"RBE","room":"library"}}') = 'Would you like me to put in a work order for the library at Riverbend Elementary?', 'A place with no campus named says which campus it took');

-- ===== Already open =====
select process_step('facilities.request', 'submit', '{"said":"cold","facts":{"title":"Room is too cold","location_key":"RBE","room":"Rm 204","category":"HVAC"}}') ->> 'id' as wo \gset
select t_ok(t_ask('{"mine":true,"facts":{"title":"Still cold","location_key":"RBE","room":"Room 204","category":"HVAC"}}') = :'wo' || ' is already open there: Room is too cold. Would you like me to put in another one for your room 204?', 'One already open for the same room is said first');
select process_step('facilities.request', 'preview', '{"mine":true,"facts":{"title":"Cold","location_key":"RBE","room":"Room 12","category":"HVAC"}}') -> 'answer' as other \gset
select t_ok(:'other'::jsonb ->> 'ask' = 'Would you like me to put in a work order for your room 12?' and :'other'::jsonb -> 'review' -> 'rec' ->> 'tone' = 'ok' and :'other'::jsonb::text like '%' || :'wo' || ' is open in another room there%',
  'One in another room is named on the card, and doesn''t lengthen the question');
update work_orders set room = null where id = :'wo';
select t_ok(t_ask('{"mine":true,"facts":{"title":"Cold","location_key":"RBE","room":"Room 12","category":"HVAC"}}') like :'wo' || ' is already open there%', 'One with no room could be this one, so it is said');

-- ===== How rooms are written =====
select t_ok(_room_key('Room 204') = '204' and _room_key('rm. 204') = '204' and _room_key(' 204 ') = '204' and _room_key('Classroom B-12') = 'b12' and _room_key('Room') = 'room' and _room_key(null) = '' and _room_key('Gym') = 'gym', 'One room, however it was typed');
select t_ok(_room_words('Room 204') = 'room 204' and _room_words('204B') = 'room 204B' and _room_words('P-3') = 'room P-3' and _room_words('Room B') = 'room B' and _room_words('Library') = 'the library' and _room_words('Mechanical room') = 'Mechanical room', 'and said the way a person says it');
select t_ok(not exists (select 1 from unnest(array['_my_rooms()', '_my_room_choices()', '_my_campuses()', '_my_campus()']) f where has_function_privilege('authenticated', f, 'execute') or has_function_privilege('anon', f, 'execute')), 'Rooms are read only through the request itself');
