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

revoke all on function _send_sections(uuid, uuid, uuid[]), _fit_courses(jsonb, bigint[]) from public, anon, authenticated;
select _hand_functions_to_app();
