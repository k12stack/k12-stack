-- One student's schedule: a student who walks in mid-year, or whose requests were never entered, gets a set of classes that
-- fit together, and the teachers get them on their rosters at once.
-- Work order: docs/work-orders/2026-12-23-student-record.md
--   select suggest_schedule(student, year, array[course, ...]);    -- saves nothing
--   select place_student(student, array[section, ...], 'New to the district');

-- Sends the sections named to Teaching and Learning. publish_schedule sends every changed section of a campus; this sends the ones a person just changed.
create or replace function _send_sections(p_year uuid, p_campus uuid, p_ids uuid[]) returns int language plpgsql security definer set search_path = public as $$
declare y school_years; payload jsonb; n int;
begin
  select * into y from school_years where id = p_year;
  select jsonb_agg(jsonb_build_object('id', s.id, 'course', s.course, 'campus', s.campus, 'section', s.section, 'period', s.period, 'teacher', s.teacher,
           'term', (select jsonb_build_object('id', t.id, 'name', t.name, 'starts_on', t.starts_on, 'ends_on', t.ends_on) from school_terms t where t.id = s.term),
           'name', (select c.title from courses c where c.id = s.course) || ' - P' || s.period || coalesce(', ' || (select t.name from school_terms t where t.id = s.term), ''),
           'students', (select coalesce(jsonb_agg(jsonb_build_object('student', t.student, 'starts_on', t.starts_on, 'ends_on', t.ends_on)), '[]') from schedule_seats t where t.section = s.id))), count(*)
    into payload, n from schedule_sections s where s.year = p_year and s.campus = p_campus and s.id = any (p_ids);
  if coalesce(n, 0) = 0 then return 0; end if;
  update schedule_sections set status = 'Published', published_at = now() where id = any (p_ids);
  perform _publish('student.schedule.published', jsonb_build_object('year', jsonb_build_object('name', y.name, 'starts_on', y.starts_on, 'ends_on', y.ends_on), 'campus', p_campus, 'sections', payload), null);
  return n;
end $$;
create or replace function publish_schedule(p_year uuid, p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not _sis_campus_ok(p_campus, 'sis.schedule.manage') then return refuse('sis.schedule.publish', 'Publishing the schedule at that campus isn''t part of your role.', p_campus::text); end if;
  if exists (select 1 from schedule_sections where year = p_year and campus = p_campus and teacher is null and status = 'Draft') then
    return jsonb_build_object('allowed', false, 'reason', 'Every section needs a teacher of record before the schedule goes out.'); end if;
  n := _send_sections(p_year, p_campus, array(select id from schedule_sections where year = p_year and campus = p_campus and status = 'Draft'));
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nothing has changed since the schedule was last published.'); end if;
  perform write_audit('sis.schedule.publish', 'Allowed', format('%s sections', n));
  return jsonb_build_object('allowed', true, 'sections', n);
end $$;

-- The most courses that fit together. Each section has a number, and for each a mask of the sections that meet when it does.
-- Tries the course with the fewest choices first and the emptiest section first, and stops as soon as everything fits.
create or replace function _fit_courses(p_options jsonb, p_hits bigint[]) returns int[] language plpgsql immutable set search_path = public as $$
declare n int := jsonb_array_length(p_options); best int[] := '{}'; best_n int := -1; pos int[] := array_fill(0, array[greatest(n, 1)]); pick int[] := array_fill(0, array[greatest(n, 1)]); d int := 1; k int; o int; blocked bigint; steps int := 0; have int;
begin
  if n = 0 then return '{}'; end if;
  loop
    steps := steps + 1;
    exit when d = 0 or steps > 20000;
    if d > n then
      have := (select count(*) from unnest(pick) x where x > 0);
      if have > best_n then best := pick; best_n := have; end if;
      exit when best_n = n;
      d := d - 1; continue;
    end if;
    k := jsonb_array_length(p_options -> (d - 1));
    -- Not worth going on when even filling every course left can't beat the best so far
    if (select count(*) from unnest(pick[1:d - 1]) x where x > 0) + (n - d + 1) <= best_n then pos[d] := 0; pick[d] := 0; d := d - 1; continue; end if;
    pos[d] := pos[d] + 1;
    if pos[d] > k + 1 then pos[d] := 0; pick[d] := 0; d := d - 1; continue; end if;      -- the last choice is to leave the course out
    if pos[d] = k + 1 then pick[d] := 0; d := d + 1; continue; end if;
    o := (p_options -> (d - 1) ->> (pos[d] - 1))::int;
    select coalesce(bit_or(p_hits[x]), 0) into blocked from unnest(pick[1:d - 1]) x where x > 0;
    if blocked & (1::bigint << o) = 0 then pick[d] := o; d := d + 1; end if;
  end loop;
  return best;
end $$;

create or replace function suggest_schedule(p_student uuid, p_year uuid, p_courses uuid[]) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare st students; want uuid[]; ids uuid[]; crs uuid[]; opts jsonb; hits bigint[]; fit int[]; ordered uuid[]; per int; chosen uuid[];
begin
  if not _student_staff(p_student, 'sis.schedule.manage') then return jsonb_build_object('allowed', false, 'reason', 'Changing that student''s schedule isn''t part of your role.'); end if;
  select * into st from students where id = p_student;
  if st.status <> 'enrolled' then return jsonb_build_object('allowed', false, 'reason', 'Enroll the student first.'); end if;
  want := array(select distinct c from unnest(p_courses) c where c is not null);
  if cardinality(want) not between 1 and 12 then return jsonb_build_object('allowed', false, 'reason', 'Pick between 1 and 12 courses.'); end if;
  per := least(8, 62 / cardinality(want));
  select array_agg(id order by course, free desc, section), array_agg(course order by course, free desc, section) into ids, crs from (
    select s.id, s.course, s.section, s.seats - (select count(*) from schedule_seats t where t.section = s.id and t.ends_on is null) free,
           row_number() over (partition by s.course order by s.seats - (select count(*) from schedule_seats t where t.section = s.id and t.ends_on is null) desc, s.section) rn
      from schedule_sections s where s.year = p_year and s.campus = st.campus and s.course = any (want) and _seat_problem(s.id, p_student) is null) x where rn <= per;
  ids := coalesce(ids, '{}'); crs := coalesce(crs, '{}');
  select array_agg(m order by i) into hits from (
    select a.i, coalesce(bit_or(1::bigint << b.i::int) filter (where sa.period = sb.period and _terms_meet(p_year, sa.term, sb.term)), 0) m
      from unnest(ids) with ordinality a(id, i) join schedule_sections sa on sa.id = a.id cross join unnest(ids) with ordinality b(id, i) join schedule_sections sb on sb.id = b.id group by a.i) q;
  select jsonb_agg(o order by jsonb_array_length(o), c), array_agg(c order by jsonb_array_length(o), c) into opts, ordered from (
    select c, (select jsonb_agg(i order by i) from unnest(crs) with ordinality x(course, i) where x.course = c) o from unnest(want) c where c = any (crs)) q;
  fit := _fit_courses(coalesce(opts, '[]'), coalesce(hits, '{}'));
  chosen := array(select ids[x] from unnest(fit) x where x > 0);
  return jsonb_build_object('allowed', true, 'student', st.last_name || ', ' || st.first_name, 'classes', (select coalesce(jsonb_agg(jsonb_build_object('section', s.id, 'course', c.title, 'number', s.section, 'period', s.period,
        'term', (select name from school_terms where id = s.term), 'teacher', (select full_name from people where id = s.teacher), 'room', s.room, 'left', s.seats - (select count(*) from schedule_seats t where t.section = s.id and t.ends_on is null)) order by s.period, c.title), '[]')
      from schedule_sections s join courses c on c.id = s.course where s.id = any (chosen)),
    'left_out', (select coalesce(jsonb_agg(jsonb_build_object('course', c.title, 'why', case
        when exists (select 1 from schedule_seats t join schedule_sections s on s.id = t.section where t.student = p_student and t.ends_on is null and s.year = p_year and s.course = c.id) then 'Already in this course'
        when not exists (select 1 from schedule_sections s where s.year = p_year and s.campus = st.campus and s.course = c.id) then 'No section at this campus'
        when not exists (select 1 from schedule_sections s where s.year = p_year and s.campus = st.campus and s.course = c.id and s.seats > (select count(*) from schedule_seats t where t.section = s.id and t.ends_on is null)) then 'Every section is full'
        when not c.id = any (crs) then 'Meets when the student already has a class' else 'Meets at the same time as the other courses' end) order by c.title), '[]')
      from courses c where c.id = any (want) and not exists (select 1 from schedule_sections s where s.id = any (chosen) and s.course = c.id)));
end $$;

-- All of them or none. A class the teacher already has gets the student at once; a section not published yet waits for the schedule to go out.
create or replace function place_student(p_student uuid, p_sections uuid[], p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare st students; s record; why text; sent int := 0; y uuid; live uuid[];
begin
  if not _student_staff(p_student, 'sis.schedule.manage') then return refuse('sis.schedule.place', 'Changing that student''s schedule isn''t part of your role.', p_student::text); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why. The reason is kept with the change.'); end if;
  if coalesce(cardinality(p_sections), 0) not between 1 and 12 then return jsonb_build_object('allowed', false, 'reason', 'Pick between 1 and 12 classes.'); end if;
  select * into st from students where id = p_student for update;
  if st.status <> 'enrolled' then return jsonb_build_object('allowed', false, 'reason', 'Enroll the student first.'); end if;
  perform 1 from schedule_sections where id = any (p_sections) order by id for update;                 -- the last seat goes to one person
  if (select count(*) from schedule_sections where id = any (p_sections) and campus = st.campus) <> (select count(distinct x) from unnest(p_sections) x) or (select count(distinct year) from schedule_sections where id = any (p_sections)) <> 1 then
    return jsonb_build_object('allowed', false, 'reason', 'Every class has to be at the student''s campus, in one school year.'); end if;
  if exists (select 1 from schedule_sections x join school_years y1 on y1.id = x.year where x.id = any (p_sections) and y1.status = 'Closed') then return jsonb_build_object('allowed', false, 'reason', 'That school year is closed.'); end if;
  live := array(select id from schedule_sections where id = any (p_sections) and status = 'Published' and teacher is not null);
  for s in select x.*, c.title from schedule_sections x join courses c on c.id = x.course where x.id = any (p_sections) order by x.period, x.id loop
    y := s.year; why := _seat_problem(s.id, p_student);
    if why is not null then raise exception using errcode = 'P0S01', message = format('%s: %s. Nothing was changed.', s.title, lower(left(why, 1)) || substr(why, 2)); end if;
    insert into schedule_seats (section, student, starts_on, placed_by) values (s.id, p_student,
      greatest(current_date, coalesce((select starts_on from school_terms where id = s.term), (select starts_on from school_years where id = s.year))), current_person_id());
    insert into schedule_changes (student, to_section, reason, changed_by) values (p_student, s.id, trim(p_reason), current_person_id());
  end loop;
  if cardinality(live) > 0 then sent := _send_sections(y, st.campus, live); end if;
  perform write_audit('sis.schedule.place', 'Allowed', format('%s in %s classes', p_student, cardinality(p_sections)));
  return jsonb_build_object('allowed', true, 'classes', cardinality(p_sections), 'sent', sent, 'waiting', cardinality(p_sections) - sent);
exception when sqlstate 'P0S01' then return jsonb_build_object('allowed', false, 'reason', sqlerrm);
end $$;

-- ------------------------------------------------------------------ two sheets: the master schedule, and what students asked for
create or replace function _load_schedule_section(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare y uuid; camp uuid; c uuid; t uuid; who uuid; x jsonb;
begin
  select id into y from school_years where name = _cell(r, 'school_year') and status <> 'Closed';
  if y is null then raise exception 'There is no open school year named %.', _cell(r, 'school_year'); end if;
  select location into camp from org_units u join records l on l.id = u.location where u.kind = 'campus' and l.key = _cell(r, 'campus_key') limit 1;
  if camp is null then raise exception 'There is no campus with key %.', _cell(r, 'campus_key'); end if;
  select id into c from courses where code = _cell(r, 'course_code') and active;
  if c is null then raise exception 'There is no course with code %.', _cell(r, 'course_code'); end if;
  if _cell(r, 'term') is not null then
    select id into t from school_terms where year = y and lower(name) = lower(_cell(r, 'term'));
    if t is null then raise exception 'There is no term named % in that year. Add it on the Scheduling screen first.', _cell(r, 'term'); end if;
  end if;
  if _cell(r, 'teacher_email') is not null then
    select id into who from people where lower(email) = lower(_cell(r, 'teacher_email'));
    if who is null then raise exception 'Nobody here has the email %.', _cell(r, 'teacher_email'); end if;
  end if;
  x := save_schedule_section(y, camp, c, _cell(r, 'section'), _cell(r, 'period'), who, _cell(r, 'room'), _cell(r, 'seats')::int, null, t);
  if not (x ->> 'allowed')::boolean then raise exception '%', x ->> 'reason'; end if;
  return format('%s section %s, period %s', _cell(r, 'course_code'), _cell(r, 'section'), _cell(r, 'period'));
end $$;
create or replace function _load_course_request(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare sid uuid; c uuid; x jsonb;
begin
  select id into sid from students where local_id = _cell(r, 'student_number');
  if sid is null then raise exception 'There is no student with number %.', _cell(r, 'student_number'); end if;
  select id into c from courses where code = _cell(r, 'course_code') and active;
  if c is null then raise exception 'There is no course with code %.', _cell(r, 'course_code'); end if;
  x := save_course_request(sid, c, coalesce(_cell(r, 'priority')::int, 1), lower(coalesce(_cell(r, 'alternate'), 'no')) in ('yes', 'y', 'true', '1'));
  if not (x ->> 'allowed')::boolean then raise exception '%', x ->> 'reason'; end if;
  return format('%s asks for %s', _cell(r, 'student_number'), _cell(r, 'course_code'));
end $$;
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'schedule sheets: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
select pg_temp.swap('_import_row(text,jsonb)', $x$  when 'past_enrollments' then$x$, $x$  when 'schedule_sections' then return _load_schedule_section(r);
  when 'course_requests' then return _load_course_request(r);
  when 'past_enrollments' then$x$);
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('schedule_sections', 'Master schedule', 'Sections for the master schedule, before students are placed. Load Courses first, and add the year and any terms on the Scheduling screen. A teacher or room booked twice is refused, as on the screen. The same course and section number again is a change to that section.', 'Campus schedulers', '[{"name": "school_year", "required": true, "type": "text", "help": "The year''s name on the Enrollment screen.", "example": "2027-28"}, {"name": "campus_key", "required": true, "type": "location key", "help": "", "example": "FHS"}, {"name": "course_code", "required": true, "type": "text", "help": "", "example": "ALG2"}, {"name": "section", "required": true, "type": "text", "help": "", "example": "01"}, {"name": "period", "required": true, "type": "text", "help": "", "example": "3"}, {"name": "term", "required": false, "type": "text", "help": "A term on the Scheduling screen. Blank for a class that runs all year.", "example": ""}, {"name": "teacher_email", "required": false, "type": "email", "help": "The teacher of record.", "example": "teacher@district.example"}, {"name": "room", "required": false, "type": "text", "help": "", "example": "Room 204"}, {"name": "seats", "required": false, "type": "number", "help": "Defaults to the district''s setting.", "example": "28"}]'::jsonb, 67),
  ('course_requests', 'Course requests', 'What each student asked to take in the year being planned. Load Students and Courses first. The scheduler fills first choices before alternates. A row for the same student and course replaces what is on file.', 'Campus schedulers and counselors', '[{"name": "student_number", "required": true, "type": "text", "help": "The district''s student number.", "example": "S-1001"}, {"name": "course_code", "required": true, "type": "text", "help": "", "example": "ALG2"}, {"name": "priority", "required": false, "type": "number", "help": "1 is first. Defaults to 1.", "example": "1"}, {"name": "alternate", "required": false, "type": "yes | no", "help": "Yes for a second choice, used only when a first choice doesn''t fit.", "example": "no"}]'::jsonb, 68)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
update import_kinds set in_pieces = true where kind in ('schedule_sections', 'course_requests');
insert into app_stack_imports (stack, kind) values ('student_records', 'schedule_sections'), ('student_records', 'course_requests') on conflict do nothing;

revoke all on function _send_sections(uuid, uuid, uuid[]), _fit_courses(jsonb, bigint[]), _load_schedule_section(jsonb), _load_course_request(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
