-- 0770: "It's cold in my room" fills in the person's own room, and asks one short question.
--
-- The assistant (0211, 0228) asked "Which campus or building?" and "Which room or area?" unless the person had typed a room in
-- the phone's settings. The district already knows: the staff directory holds each person's room (0359), and the published
-- class schedule holds the room each teacher teaches in (0155, 0406). Siri, the app and the website all read it from here.
--
-- This is the room a person is assigned, never where they are. Nothing here reads a location, and only the person's own rooms
-- are read. Which room is theirs:
--   * the directory's room, at the campus they are assigned to, or at the campus where they teach in it;
--   * the rooms of their published sections this term, when the directory has none;
--   * when the two disagree, both, and the person picks. A room that can't be placed at one campus isn't offered.
-- Nothing is sent without the person's yes, exactly as before, and a room they name themselves always wins.
--
-- Installed phones ignore the new parts and keep asking. No new table and no timed job. A call is made only when a sentence
-- points at the person's own room. One small index, so a teacher's sections are found without reading the district's.
-- Checks: stacks/tests/my_own_room.test.sql, stacks/employee/tests/directory_demo.test.sql.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0770: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create index schedule_sections_teacher on schedule_sections (teacher) where teacher is not null;

-- ------------------------------------------------------------------ how a room is written
-- "Room 204", "Rm. 204" and "204" are one room
create function _room_key(p_room text) returns text language sql immutable set search_path = public as $$
  select regexp_replace(regexp_replace(lower(trim(coalesce(p_room, ''))), '^(classroom|room|rm\.?)\s*#?\s*(?=[^\s])', ''), '[^a-z0-9]', '', 'g')
$$;
-- A room inside a sentence: "room 204", "the gym", or the words as they were written
create function _room_words(p_room text) returns text language sql immutable set search_path = public as $$
  select case when lower(r) ~ '^(classroom|room|rm\.?)\s*#?\s*[a-z]{0,2}-?[0-9]\S*$' or lower(r) ~ '^(room|rm\.?)\s+[a-z]$' then 'room ' || regexp_replace(r, '^(classroom|room|rm\.?)\s*#?\s*', '', 'i')
              when lower(r) ~ '^[a-z]{0,2}-?[0-9]+[a-z]?$' then 'room ' || r
              when lower(r) in ('gym', 'main gym', 'cafeteria', 'library', 'front office', 'main office', 'restroom', 'bathroom', 'hallway', 'kitchen', 'auditorium',
                                'playground', 'parking lot', 'lobby', 'stairwell', 'computer lab', 'science lab', 'band hall', 'locker room', 'weight room', 'workroom', 'boiler room',
                                'nurse''s office', 'nurse office', 'teachers'' lounge', 'teacher''s lounge', 'teachers lounge', 'staff lounge', 'staff room') then 'the ' || lower(r)
              else r end
    from (select trim(p_room) r) x
$$;

-- ------------------------------------------------------------------ whose room
-- The campuses the signed-in person is assigned to, by role or by the position they hold
create function _my_campuses() returns table (location uuid) language sql stable security definer set search_path = public as $$
  select u.location from role_assignments a join org_units u on u.id = a.department_id
   where a.person_id = current_person_id() and assignment_active(a) and u.kind = 'campus' and u.location is not null
  union
  select p.campus from position_assignments h join positions p on p.id = h.position
   where h.person = current_person_id() and h.ends is null and p.campus is not null
$$;
create function _my_campus() returns uuid language sql stable security definer set search_path = public as $$
  select case when count(*) = 1 then (array_agg(location))[1] end from _my_campuses()
$$;

-- location is null when the room is known and the building isn't (an office in a department with no campus)
create function _my_rooms() returns table (room text, location uuid) language sql stable security definer set search_path = public as $$
  with taught as (
    select distinct on (s.campus, _room_key(s.room)) trim(s.room) room, s.campus location
      from schedule_sections s left join school_terms t on t.id = s.term
     where s.teacher = current_person_id() and s.year = current_school_year() and s.published_at is not null and _room_key(s.room) <> ''
       and (s.term is null or _access_today() between t.starts_on and t.ends_on)
     order by s.campus, _room_key(s.room), s.room),
  kept as (
    select trim(c.room) room, coalesce(m.location, h.location) location
      from staff_contacts c
      left join lateral (select case when count(*) = 1 then (array_agg(t.location))[1] end location, count(*) n from taught t where _room_key(t.room) = _room_key(c.room)) m on true
      cross join lateral (select count(*) n, _my_campus() location from _my_campuses()) h
     where c.person = current_person_id() and _room_key(c.room) <> '' and m.n <= 1 and (m.n = 1 or h.n <= 1))
  select k.room, k.location from kept k
  union all
  select t.room, t.location from taught t
   where not exists (select 1 from kept k where exists (select 1 from taught x where _room_key(x.room) = _room_key(k.room)))
     and not exists (select 1 from kept k where _room_key(k.room) = _room_key(t.room))
$$;
-- The same, as the choices of a request's room
create function _my_room_choices() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', w.name, 'label', w.name) || case when l.key is null then '{}' else jsonb_build_object('location_key', l.key) end order by l.name, w.name), '[]')
    from _my_rooms() m left join records l on l.id = m.location
    cross join lateral (select case when _room_words(m.room) like 'room %' then 'Room ' || substr(_room_words(m.room), 6) else m.room end name) w
$$;

-- ------------------------------------------------------------------ the one question
-- mine: the room came from the person's own assignment (or from "My room" on their phone), so it is said as theirs
create function _work_order_ask(p_what text, p_room text, p_place text, p_mine boolean, p_dup text) returns text language sql immutable set search_path = public as $$
  select concat(p_dup || ' ', 'Would you like me to put in ', case when p_dup is null then p_what else 'another one' end, ' for ',
                case when p_mine and w.r like 'room %' then 'your ' || w.r else w.r || ' at ' || regexp_replace(p_place, ' \((demo|synthetic)\)$', '') end, '?')
    from (select _room_words(p_room) r) w
$$;

-- ------------------------------------------------------------------ maintenance and technology requests
do $do$
declare fn regprocedure; what text; mark text;
begin
  foreach fn in array array['facilities_request_process(jsonb)', 'technology_request_process(jsonb)']::regprocedure[] loop
    what := case when fn = 'facilities_request_process(jsonb)'::regprocedure then 'a work order' else 'a technology work order' end;
    -- the room can be looked up, and each campus the person is assigned to is marked in the list
    perform pg_temp.swap(fn, $x$'ask', 'Which room or area?', 'kind', 'text')$x$, $x$'ask', 'Which room or area?', 'kind', 'text', 'mine', true)$x$);
    perform pg_temp.swap(fn, $x$jsonb_agg(jsonb_build_object('value', key, 'label', name) order by name), '[]') from records where kind = 'location')$x$,
      $x$jsonb_agg(jsonb_build_object('value', key, 'label', name) || case when id in (select location from _my_campuses()) then '{"mine": true}' else '{}' end::jsonb order by name), '[]') from records where kind = 'location')
      when 'room' then _my_room_choices()$x$);
    perform pg_temp.swap(fn, $x$return jsonb_build_object('facts', f, 'missing', to_jsonb(miss),$x$,
      format($x$return jsonb_build_object('facts', f, 'missing', to_jsonb(miss),
      'ask', case when cardinality(miss) = 0 then _work_order_ask(%L, f ->> 'room', loc.name, coalesce(p_args ->> 'mine', '') = 'true',
                    case when dup.id is not null and same then format('%%s is already open there: %%s.', dup.id, regexp_replace(trim(dup.title), '[.]+$', '')) end) end,$x$, what));
  end loop;

  -- "It's freezing in my room" is the same ask as "it's cold in my room"
  perform pg_temp.swap('facilities_request_process(jsonb)', $x$'leak', 'cold', 'hot',$x$, $x$'leak', 'cold', 'freezing', 'chilly', 'hot', 'stuffy',$x$);

  -- Already reported: an open request for the same room, or for no room at all, still asks for a second look. One in another
  -- room of the same building is named on the card and doesn't stop to ask: it isn't this one.
  perform pg_temp.swap('facilities_request_process(jsonb)', 'dup record; r jsonb;', 'dup record; same boolean := false; r jsonb;');
  perform pg_temp.swap('facilities_request_process(jsonb)', 'select w.id, w.title into dup from work_orders w', 'select w.id, w.title, w.room into dup from work_orders w');
  perform pg_temp.swap('facilities_request_process(jsonb)', $x$(cat is null or w.category is not distinct from cat) order by w.created_at desc limit 1;$x$,
    $x$(cat is null or w.category is not distinct from cat) order by _room_key(w.room) in ('', _room_key(f ->> 'room')) desc, w.created_at desc limit 1;
    same := _room_key(dup.room) in ('', _room_key(f ->> 'room'));$x$);
  perform pg_temp.swap('technology_request_process(jsonb)', 'dup record; cat text;', 'dup record; same boolean := false; cat text;');
  perform pg_temp.swap('technology_request_process(jsonb)', 'select t.id, t.title into dup from it_tickets t', 'select t.id, t.title, t.room into dup from it_tickets t');
  perform pg_temp.swap('technology_request_process(jsonb)', $x$     order by t.created_at desc limit 1;$x$,
    $x$     order by _room_key(t.room) in ('', _room_key(f ->> 'room')) desc, t.created_at desc limit 1;
    same := _room_key(dup.room) in ('', _room_key(f ->> 'room'));$x$);
  foreach mark in array array['facilities_request_process(jsonb)', 'technology_request_process(jsonb)'] loop
    perform pg_temp.swap(mark::regprocedure, $x$           else jsonb_build_object('name', 'Already reported', 'ok', null,$x$,
      $x$           when not same and not ('room' = any (miss)) then jsonb_build_object('name', 'Already reported', 'ok', true, 'text', format('%s is open in another room there (%s): %s.', dup.id, dup.room, dup.title))
           else jsonb_build_object('name', 'Already reported', 'ok', null,$x$);
  end loop;
end $do$;

revoke all on function _room_key(text), _room_words(text), _my_campuses(), _my_campus(), _my_rooms(), _my_room_choices(), _work_order_ask(text, text, text, boolean, text) from public, anon, authenticated;
select _hand_functions_to_app();
