-- 0530: Teaching and Learning, Student Records and Elevate, each used alone (owner's rule: a district may start with any one
-- stack). What was wrong, each seen in a district with only that stack:
--   - Teaching and Learning alone: nobody could load a student, so there were no rosters, grades or notices; and a teacher had no
--     way to finish a grading period, because the periods open in Student Records;
--   - Student Records alone: nobody could load a course, a published schedule made no classes to take roll in, and there was
--     nowhere to put a grading period's grades;
--   - Elevate alone: every date it counts read "Not counted", because only Student Services could enter the school year.
--
-- One rule throughout: the record stays the one shared record (principle 1). Only who may keep it changes, only while the stack
-- that normally keeps it is off, and it goes back by itself the day that stack is turned on.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'stacks alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------- 1. students and families, wherever a stack needs them ----------
-- The same roles at the same campuses as Student Records gives (_family_setup, 0056 and 0103), given once. A district that has
-- since taken one away is left as it chose. Transportation's riders and Communications' family messages read the same students.
create or replace function _family_on_stack() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.stack_id in ('student', 'learning', 'communications', 'transportation') and coalesce(current_setting('k12.cloning', true), '') <> 'on'
     and exists (select 1 from people where org_id = new.org_id)
     and not exists (select 1 from role_capabilities where org_id = new.org_id and capability in ('campus.students.view', 'campus.family.manage')) then
    perform _family_setup(new.org_id);
  end if;
  return new;
end $$;
do $do$
declare o uuid;
begin
  for o in select distinct s.org_id from org_stacks s where s.stack_id in ('learning', 'communications', 'transportation')
            and not exists (select 1 from role_capabilities c where c.org_id = s.org_id and c.capability in ('campus.students.view', 'campus.family.manage')) loop
    perform _family_setup(o);
  end loop;
  perform set_config('k12.org', '', true);
end $do$;

-- ---------- 2. who stands in while a stack is off ----------
-- A Director or Assistant Director of one of these offices, or the chief over it. Never a campus role, never the architect
create function _heads_office(p_offices text[]) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from people p where p.id = current_person_id() and p.active and p.level between 1 and 5)
     and (exists (select 1 from role_assignments a join roles r on r.name = a.role
                   where a.person_id = current_person_id() and a.department_id = any (p_offices) and assignment_active(a) and r.base in ('Director', 'Assistant Director'))
          or exists (select 1 from org_units u where u.id = any (p_offices) and u.kind = 'department' and chief_over(current_person_id(), u.id)))
$$;
-- The school year is Core's one calendar (0191). Student Services keeps it. With Student Records off there is no such office, so
-- the offices whose own dates are counted on it may
create function _keeps_calendar() returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), 'sis.calendar.manage')
      or (not _stack_on('student') and _heads_office(array['curriculum_instruction', 'educator_effectiveness', 'transportation']))
$$;
-- The course catalog is Curriculum and Instruction's. With Teaching and Learning off, Student Services keeps it
create function _keeps_courses() returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), 'learning.content.manage')
      or (not _stack_on('learning') and _heads_office(array['student_services']))
$$;
do $do$
declare f regprocedure;
begin
  foreach f in array array['save_school_year(text,date,date,uuid)', 'set_school_year_status(uuid,text)', 'set_school_day(uuid,date,text,uuid,text)', 'build_school_calendar(uuid)']::regprocedure[] loop
    perform pg_temp.swap(f, $x$has_capability(current_person_id(), 'sis.calendar.manage')$x$, $x$_keeps_calendar()$x$);
  end loop;
  perform pg_temp.swap('save_course(text,text,text,text[],numeric,boolean,boolean,boolean)', $x$has_capability(current_person_id(), 'learning.content.manage')$x$, $x$_keeps_courses()$x$);
  perform pg_temp.swap('save_course(text,text,text,text[],numeric,boolean,boolean,boolean)', $x$'Curriculum and Instruction manages the course catalog.'$x$,
    $x$case when _stack_on('learning') then 'Curriculum and Instruction manages the course catalog.' else 'The Director of Student Services manages the course catalog.' end$x$);
end $do$;

-- ---------- 3. sheets: the school year, its grading periods, enrollment and period grades ----------
create function _load_school_year(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare nm text := _cell(r, 'school_year'); s date := _cell(r, 'first_day')::date; e date := _cell(r, 'last_day')::date; y school_years; res jsonb; want text := _cell(r, 'status'); n int;
begin
  if want is not null and want not in ('Planning', 'Current', 'Closed') then raise exception 'Status is Planning, Current or Closed.'; end if;
  select * into y from school_years where lower(name) = lower(nm);
  if y.id is null or y.starts_on <> s or y.ends_on <> e then
    res := _ok(save_school_year(nm, s, e, y.id));
    y.id := (res ->> 'id')::uuid;
  end if;
  n := (_ok(build_school_calendar(y.id)) ->> 'added')::int;
  select * into y from school_years where id = y.id;
  want := coalesce(want, case when y.status = 'Planning' and _access_today() between y.starts_on and y.ends_on then 'Current' else y.status end);
  if want <> y.status then perform _ok(set_school_year_status(y.id, want)); end if;
  return format('%s, %s, %s school days added', nm, lower(want), n);
end $$;

create function _load_school_day(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare y uuid; loc uuid;
begin
  if not _keeps_calendar() then perform _ok(set_school_day(null, _cell(r, 'day')::date, _cell(r, 'kind'), null, null)); end if;
  select id into y from school_years where lower(name) = lower(_cell(r, 'school_year'));
  if y is null then raise exception 'There is no school year called %. Load School years first.', _cell(r, 'school_year'); end if;
  if _cell(r, 'campus_key') is not null then
    select id into loc from records where kind = 'location' and key = _cell(r, 'campus_key');
    if loc is null then raise exception 'There is no campus with the key %. Leave it blank for the whole district.', _cell(r, 'campus_key'); end if;
  end if;
  perform _ok(set_school_day(y, _cell(r, 'day')::date, _cell(r, 'kind'), loc, _cell(r, 'note')));
  return _cell(r, 'day') || ' ' || _cell(r, 'kind');
end $$;

create function _load_grading_period(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare y uuid := (select id from school_years where lower(name) = lower(_cell(r, 'school_year')));
begin
  if y is null then raise exception 'There is no school year called %. Load School years first.', _cell(r, 'school_year'); end if;
  perform _ok(save_grading_period(y, _cell(r, 'order')::int, _cell(r, 'name'), _cell(r, 'starts_on')::date, _cell(r, 'ends_on')::date));
  return 'Grading period ' || _cell(r, 'name');
end $$;

-- Where a student has been this year, with the real days. A fact being recorded, so nothing is announced
create function _load_enrollment(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare st students; loc uuid; y uuid; e enrollments; d1 date := _cell(r, 'entered_on')::date; d2 date := _cell(r, 'exited_on')::date;
begin
  select id into loc from records where kind = 'location' and key = _cell(r, 'campus_key');
  if loc is null then raise exception 'There is no campus with the key %.', _cell(r, 'campus_key'); end if;
  if not _sis_campus_ok(loc, 'sis.enroll.manage') then perform _ok(refuse('sis.enroll', 'Enrolling students at that campus isn''t part of your role.', _cell(r, 'student_id'))); end if;
  select * into st from students where local_id = _cell(r, 'student_id');
  if st.id is null then raise exception 'No student %. Load Students first.', _cell(r, 'student_id'); end if;
  select id into y from school_years where d1 between starts_on and ends_on order by (status = 'Current') desc limit 1;
  if y is null then raise exception 'No school year covers %. Load School years first.', d1; end if;
  if d1 > _access_today() or d2 > _access_today() then raise exception 'That day has not happened yet.'; end if;
  if d2 < d1 then raise exception 'The last day can''t be before the first day.'; end if;
  if _cell(r, 'entry_code') is not null and not exists (select 1 from enrollment_codes where kind = 'entry' and code = _cell(r, 'entry_code')) then raise exception 'There is no entry code %. Load Entry and exit codes first.', _cell(r, 'entry_code'); end if;
  if _cell(r, 'exit_code') is not null and not exists (select 1 from enrollment_codes where kind = 'exit' and code = _cell(r, 'exit_code')) then raise exception 'There is no exit code %. Load Entry and exit codes first.', _cell(r, 'exit_code'); end if;
  -- the row already on file for this stay: the same first day, or the open one the Enrollment screen made on the year's first day
  select * into e from enrollments x where x.student = st.id and x.campus = loc and (x.entered_on = d1 or (x.year = y and x.exited_on is null and x.entry_code is null and x.entered_on = (select starts_on from school_years where id = y)))
   order by (x.entered_on = d1) desc limit 1 for update;
  if exists (select 1 from enrollments x where x.student = st.id and x.id is distinct from e.id and daterange(x.entered_on, x.exited_on, '[]') && daterange(d1, d2, '[]')) then
    raise exception 'Student % is already enrolled somewhere on those days.', st.local_id; end if;
  if e.id is null then
    insert into enrollments (student, year, campus, grade, entered_on, entry_code, exited_on, exit_code, created_by)
      values (st.id, y, loc, coalesce(_cell(r, 'grade'), st.grade), d1, _cell(r, 'entry_code'), d2, _cell(r, 'exit_code'), current_person_id());
  else
    if e.exited_on is not null and d2 is null then raise exception 'Student % already left on %. Enroll them again on the Enrollment screen.', st.local_id, e.exited_on; end if;
    update enrollments set entered_on = d1, grade = coalesce(_cell(r, 'grade'), grade), entry_code = coalesce(_cell(r, 'entry_code'), entry_code), exited_on = coalesce(d2, exited_on), exit_code = coalesce(_cell(r, 'exit_code'), exit_code) where id = e.id;
  end if;
  if d2 is null then update students set campus = loc, grade = coalesce(_cell(r, 'grade'), grade), status = 'enrolled', withdrawn_on = null where id = st.id; end if;
  perform write_audit('sis.enroll', 'Allowed', format('%s at %s from %s', st.id, loc, d1));
  return format('Student %s, %s%s', st.local_id, d1, case when d2 is not null then ' to ' || d2 else '' end);
end $$;

-- One grade for one student, course and period. The gradebook posts these when Teaching and Learning is on (0156). This is for a
-- district that grades somewhere else, and for periods that ended before the district started here.
create function _keep_period_grade(p_student uuid, p_period grading_periods, p_course uuid, p_grade numeric, p_comment text, p_teacher text, p_class_name text) returns text
language plpgsql security definer set search_path = public as $$
declare g posted_grades; v numeric := round(p_grade, 0);
begin
  if p_grade is null or p_grade < 0 or p_grade > 120 then raise exception 'A grade is a number from 0 to 120.'; end if;
  if p_period.status = 'Upcoming' then raise exception '% has not opened yet.', p_period.name; end if;
  select * into g from posted_grades where student = p_student and period = p_period.id and course = p_course for update;
  if g.id is not null and g.grade is not distinct from v then return 'Already on file'; end if;
  if g.id is not null and (p_period.status = 'Closed' or _stack_on('learning')) then
    raise exception 'A grade of % is already posted. Change it on Report cards, with the reason.', g.grade; end if;
  insert into posted_grades (student, period, course, course_title, class_name, teacher, grade, comment, posted_by)
    values (p_student, p_period.id, p_course, (select title from courses where id = p_course), p_class_name, p_teacher, v, nullif(trim(p_comment), ''), current_person_id())
    on conflict (org_id, student, period, course) do update set grade = excluded.grade, comment = coalesce(excluded.comment, posted_grades.comment),
      class_name = coalesce(excluded.class_name, posted_grades.class_name), teacher = coalesce(excluded.teacher, posted_grades.teacher), posted_by = excluded.posted_by, posted_at = now();
  return 'Posted';
end $$;

create function enter_period_grade(p_student text, p_course text, p_period uuid, p_grade numeric, p_comment text default null, p_teacher text default null, p_section text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare st uuid := (select id from students where local_id = trim(p_student)); co courses; g grading_periods; t text; said text;
begin
  if st is null or not _student_staff(st, 'sis.grades.manage') then return refuse('sis.grades.enter', 'Entering that grade isn''t part of your role, or there is no such student at your campuses.', p_student); end if;
  select * into co from courses where code = trim(p_course);
  if co.id is null then return jsonb_build_object('allowed', false, 'reason', format('No course %s. Load Courses first.', p_course)); end if;
  select * into g from grading_periods where id = p_period;
  if g.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such grading period. Load Grading periods first.'); end if;
  if nullif(trim(p_teacher), '') is not null then
    select full_name into t from people where lower(email) = lower(trim(p_teacher)) and level between 1 and 5;
    if t is null then return jsonb_build_object('allowed', false, 'reason', format('No staff member with the email %s.', p_teacher)); end if;
  end if;
  said := _keep_period_grade(st, g, co.id, p_grade, p_comment, t, case when nullif(trim(p_section), '') is not null then co.title || ' (' || trim(p_section) || ')' end);
  perform write_audit('sis.grades.enter', 'Allowed', format('%s %s %s', st, co.code, g.name));
  return jsonb_build_object('allowed', true, 'said', said);
exception when raise_exception then return jsonb_build_object('allowed', false, 'reason', sqlerrm);
end $$;

-- A teacher (or the campus office) types a class's grades. Only while there is no gradebook to post them from
create function enter_class_grades(p_class uuid, p_period uuid, p_grades jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare c classes; g grading_periods; x record; n int := 0; t text;
begin
  select * into c from classes where id = p_class;
  if c.id is null or not ((_sis_teaches(c.id) and has_capability(current_person_id(), 'sis.grades.post')) or _sis_campus_ok(c.campus, 'sis.grades.manage')) then
    return refuse('sis.grades.enter', 'You enter grades for your own classes.', p_class::text); end if;
  if _stack_on('learning') then return refuse('sis.grades.enter', 'Grades are posted from the gradebook in Teaching and Learning.', p_class::text); end if;
  select * into g from grading_periods where id = p_period;
  if g.id is null or g.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'That grading period isn''t open for posting.'); end if;
  if jsonb_typeof(p_grades) is distinct from 'object' then return jsonb_build_object('allowed', false, 'reason', 'Enter at least one grade.'); end if;
  select string_agg(p.full_name, ', ') into t from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher' and s.ends_on is null;
  for x in select key, value from jsonb_each_text(p_grades) loop
    continue when nullif(trim(x.value), '') is null;
    if not exists (select 1 from class_enrollments e where e.class = c.id and e.student::text = x.key) then return refuse('sis.grades.enter', 'One of those students isn''t in this class.', p_class::text); end if;
    if x.value !~ '^\s*\d{1,3}(\.\d+)?\s*$' then return jsonb_build_object('allowed', false, 'reason', 'A grade is a number from 0 to 120.'); end if;
    perform _keep_period_grade(x.key::uuid, g, c.course, x.value::numeric, null, t, c.name);
    n := n + 1;
  end loop;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter at least one grade.'); end if;
  perform write_audit('sis.grades.enter', 'Allowed', format('%s: %s grades for %s', c.name, n, g.name));
  return jsonb_build_object('allowed', true, 'posted', n);
exception when raise_exception then return jsonb_build_object('allowed', false, 'reason', sqlerrm);
end $$;

create function _load_period_grade(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare y uuid; per uuid; res jsonb;
begin
  y := case when _cell(r, 'school_year') is null then current_school_year() else (select id from school_years where lower(name) = lower(_cell(r, 'school_year'))) end;
  select id into per from grading_periods where year = y and lower(name) = lower(_cell(r, 'grading_period'));
  if per is null then raise exception 'There is no grading period called "%" in that school year. Load Grading periods first.', _cell(r, 'grading_period'); end if;
  res := _ok(enter_period_grade(_cell(r, 'student_id'), _cell(r, 'course_code'), per, _cell(r, 'grade')::numeric, _cell(r, 'comment'), _cell(r, 'teacher_email'), _cell(r, 'section')));
  return format('%s for %s, %s', res ->> 'said', _cell(r, 'student_id'), _cell(r, 'course_code'));
end $$;

-- History, not news: nothing is announced, so no family gets an email about last September
create function _load_past_attendance(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare st students; d date := _cell(r, 'day')::date; c text := _cell(r, 'code'); old text;
begin
  select * into st from students where local_id = _cell(r, 'student_id');
  if st.id is null or not _student_staff(st.id, 'sis.attendance.manage') then perform _ok(refuse('sis.attendance.correct', 'There is no such student at your campuses, or attendance isn''t part of your role.', _cell(r, 'student_id'))); end if;
  if not exists (select 1 from attendance_codes where code = c) then raise exception 'There is no attendance code %. Load Attendance codes first.', c; end if;
  if d >= _access_today() then raise exception 'This sheet is for days before today. Enter today''s on the Attendance screen.'; end if;
  if not is_school_day(d, st.campus) then raise exception '% isn''t a school day on the calendar.', d; end if;
  select code into old from attendance where student = st.id and day = d and class is null;
  if old = c then return 'Already on file'; end if;
  if old is not null then raise exception '% is already marked % on %. Change it on the Attendance screen, with the reason.', st.local_id, old, d; end if;
  insert into attendance (student, day, code, note, source, taken_by) values (st.id, d, c, _cell(r, 'note'), 'office', current_person_id());
  perform write_audit('sis.attendance.correct', 'Allowed', format('%s %s %s, from the old system', st.id, d, c));
  return format('%s, %s: %s', st.local_id, d, c);
end $$;

create function _load_past_credit(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare st uuid := (select id from students where local_id = _cell(r, 'student_id'));
begin
  if st is null or not _student_staff(st, 'sis.grades.manage') then perform _ok(refuse('sis.grades.transfer', 'There is no such student at your campuses, or transcripts aren''t part of your role.', _cell(r, 'student_id'))); end if;
  if exists (select 1 from transcript_entries t where t.student = st and t.year_name = _cell(r, 'school_year') and lower(t.course_title) = lower(_cell(r, 'course_title')) and lower(coalesce(t.school, '')) = lower(_cell(r, 'school'))) then
    return 'Already on file'; end if;
  perform _ok(add_transfer_credit(st, _cell(r, 'school_year'), _cell(r, 'school'), _cell(r, 'course_title'), _cell(r, 'subject'), _cell(r, 'grade')::numeric, _cell(r, 'credit')::numeric));
  return format('%s, %s', _cell(r, 'student_id'), _cell(r, 'course_title'));
end $$;

do $do$
begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
$x$, $x$  case p_kind
  when 'attendance_history' then return _load_past_attendance(r);
  when 'past_credits' then return _load_past_credit(r);
  when 'school_years' then return _load_school_year(r);
  when 'grading_periods' then return _load_grading_period(r);
  when 'student_enrollments' then return _load_enrollment(r);
  when 'period_grades' then return _load_period_grade(r);
$x$);
  perform pg_temp.swap('_import_row(text,jsonb)', $x$      perform _ok(set_school_day((select id from school_years where name = _cell(r,'school_year')), _cell(r,'day')::date, _cell(r,'kind'),
        (select id from records where kind = 'location' and key = _cell(r,'campus_key')), _cell(r,'note')));
      return _cell(r,'day') || ' ' || _cell(r,'kind');$x$, $x$      return _load_school_day(r);$x$);

  -- ---------- 4. Student Records alone ----------
  -- The class list is shared: roll is taken in it. Teaching and Learning builds it when it hears of the schedule; with that stack
  -- off, publishing builds it here, by the same function. The event still goes out for a classroom program elsewhere, with the
  -- numbers and emails such a program can match, and no names.
  perform pg_temp.swap('_send_sections(uuid,uuid,uuid[])', $x$declare y school_years; payload jsonb; n int;$x$, $x$declare y school_years; payload jsonb; n int; ev bigint; alone boolean := not _stack_on('learning');$x$);
  perform pg_temp.swap('_send_sections(uuid,uuid,uuid[])', $x$jsonb_build_object('student', t.student, 'starts_on', t.starts_on, 'ends_on', t.ends_on)$x$, $x$jsonb_build_object('student', t.student, 'starts_on', t.starts_on, 'ends_on', t.ends_on)
             || case when alone then jsonb_build_object('student_id', (select local_id from students where id = t.student)) else '{}' end$x$);
  perform pg_temp.swap('_send_sections(uuid,uuid,uuid[])', $x$from schedule_seats t where t.section = s.id))), count(*)$x$, $x$from schedule_seats t where t.section = s.id))
           || case when alone then jsonb_build_object('course_code', (select code from courses where id = s.course), 'campus_key', (select key from records where id = s.campus), 'teacher_email', (select email from people where id = s.teacher)) else '{}' end), count(*)$x$);
  perform pg_temp.swap('_send_sections(uuid,uuid,uuid[])', $x$  perform _publish('student.schedule.published'$x$, $x$  ev := _publish('student.schedule.published'$x$);
  perform pg_temp.swap('_send_sections(uuid,uuid,uuid[])', $x$payload), null);$x$, $x$payload), null);
  if alone then perform learning_on_schedule_published(ev); end if;$x$);
  perform pg_temp.swap('publish_schedule(uuid,uuid)', $x$jsonb_build_object('allowed', true, 'sections', n)$x$, $x$jsonb_build_object('allowed', true, 'sections', n, 'alone', not _stack_on('learning'))$x$);
  perform pg_temp.swap('schedule_overview(uuid)', $x$jsonb_build_object('allowed', true, 'can_terms'$x$, $x$jsonb_build_object('allowed', true, 'alone', not _stack_on('learning'), 'can_add_course', not _stack_on('learning') and _keeps_courses(), 'can_terms'$x$);

  perform pg_temp.swap('grades_overview()', $x$'passing', me.pass, 'year', me.y,$x$, $x$'passing', me.pass, 'year', me.y, 'gradebook', _stack_on('learning'),
    -- with no gradebook, a teacher types a class's grades here, and the office may for its campuses
    'to_enter', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'teacher', (select string_agg(p.full_name, ', ') from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher' and s.ends_on is null),
                    'students', k.kids, 'posted', k.done) order by c.name), '[]')
                  from classes c, cur, lateral (select coalesce(jsonb_agg(jsonb_build_object('id', st.id, 'name', st.last_name || ', ' || st.first_name, 'grade', x.grade) order by st.last_name, st.first_name), '[]') kids, count(x.id) done
                                             from class_enrollments e join students st on st.id = e.student left join posted_grades x on x.student = st.id and x.period = cur.id and x.course = c.course
                                            where e.class = c.id and (e.ends_on is null or e.ends_on >= current_date)) k
                 where not _stack_on('learning') and c.status = 'active' and jsonb_array_length(k.kids) > 0 and ((me.mgr and c.campus = any (me.scope)) or _sis_teaches(c.id))),
    'courses', (select case when me.mgr and not _stack_on('learning') then coalesce(jsonb_agg(jsonb_build_object('id', code, 'name', code || ' ' || title) order by title), '[]') else '[]' end from courses where active),$x$);
  perform pg_temp.swap('grades_overview()', $x$'name', s.last_name || ', ' || s.first_name) order by s.last_name, s.first_name), '[]') from students s where me.mgr$x$,
    $x$'number', s.local_id, 'name', s.last_name || ', ' || s.first_name) order by s.last_name, s.first_name), '[]') from students s where me.mgr$x$);

  -- A student who was here on the first day and has left did not show in "Entries and exits, last 30 days"
  perform pg_temp.swap('enrollment_overview()', $x$(e.entered_on > current_date - 30 or e.exited_on > current_date - 30)
                 and e.entered_on > coalesce((select starts_on from yr), current_date - 400)$x$,
    $x$(e.exited_on > current_date - 30 or (e.entered_on > current_date - 30 and e.entered_on > coalesce((select starts_on from yr), current_date - 400)))$x$);

  -- ---------- 5. Teaching and Learning alone: finish a grading period ----------
  -- The periods are the ones on the School year and grading periods sheet. Posting announces the averages with the numbers another
  -- student system matches on. No name goes with them.
  perform pg_temp.swap('post_class_grades(uuid,uuid,jsonb)', $x$declare c classes; g grading_periods; rows jsonb;$x$, $x$declare c classes; g grading_periods; rows jsonb; a academic_sessions; more jsonb := '{}';$x$);
  perform pg_temp.swap('post_class_grades(uuid,uuid,jsonb)', $x$  if not found or g.status <> 'Open' then return$x$, $x$  if not _stack_on('student') then
    select * into a from academic_sessions where id = p_period and kind = 'grading_period';
    if a.id is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a grading period. Load School year and grading periods first.'); end if;
    if a.starts_on > current_date then return jsonb_build_object('allowed', false, 'reason', 'That grading period hasn''t started.'); end if;
    g.id := a.id; g.starts_on := a.starts_on; g.ends_on := a.ends_on;
    more := jsonb_build_object('grading_period', a.name, 'course_code', (select code from courses where id = c.course), 'campus_key', (select key from records where id = c.campus), 'section', c.section,
      'term', (select name from academic_sessions where id = c.session), 'teacher_email', (select email from people where id = current_person_id()));
  elsif not found or g.status <> 'Open' then return$x$);
  perform pg_temp.swap('post_class_grades(uuid,uuid,jsonb)', $x$'comment', p_comments ->> e.student::text)$x$, $x$'comment', p_comments ->> e.student::text)
           || case when a.id is not null then jsonb_build_object('student_id', (select local_id from students where id = e.student)) else '{}' end$x$);
  perform pg_temp.swap('post_class_grades(uuid,uuid,jsonb)', $x$  perform _publish('learning.grades.posted'$x$, $x$  if a.id is not null and jsonb_array_length(rows) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nobody was on this class''s list during that grading period.'); end if;
  perform _publish('learning.grades.posted'$x$);
  perform pg_temp.swap('post_class_grades(uuid,uuid,jsonb)', $x$'posted_by', current_person_id(), 'grades', rows)$x$, $x$'posted_by', current_person_id(), 'grades', rows) || more$x$);
end $do$;

-- What the Gradebook needs to offer that button. With Student Records on, posting stays where it is, on Report cards
create function grade_posting(p_class uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select case when _stack_on('student') or not _teaches(p_class) then jsonb_build_object('allowed', true, 'here', false)
    else jsonb_build_object('allowed', true, 'here', true, 'periods', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name, 'ends_on', a.ends_on,
           'posted_at', (select max(e.created_at) from events e where e.name = 'learning.grades.posted' and e.payload ->> 'class' = p_class::text and e.payload ->> 'period' = a.id::text)) order by a.starts_on), '[]')
         from academic_sessions a join classes c on c.id = p_class join academic_sessions t on t.id = c.session
        where a.kind = 'grading_period' and a.starts_on <= current_date and a.starts_on <= t.ends_on and a.ends_on >= t.starts_on)) end
$$;

revoke all on function _heads_office(text[]), _keeps_calendar(), _keeps_courses(), _load_school_year(jsonb), _load_school_day(jsonb), _load_grading_period(jsonb), _load_enrollment(jsonb),
  _load_period_grade(jsonb), _load_past_attendance(jsonb), _load_past_credit(jsonb), _keep_period_grade(uuid, grading_periods, uuid, numeric, text, text, text) from public, anon, authenticated;
revoke all on function enter_period_grade(text, text, uuid, numeric, text, text, text), enter_class_grades(uuid, uuid, jsonb), grade_posting(uuid) from public, anon;
grant execute on function enter_period_grade(text, text, uuid, numeric, text, text, text), enter_class_grades(uuid, uuid, jsonb), grade_posting(uuid) to authenticated;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('school_years', 'School years', 'The school year every stack counts on: its first and last day. Loading it fills in the weekdays as school days. Load this first, then School calendar days takes out the holidays and staff days.', 'Student Services (Assistant Director and above). With Student Records off, the Director of Curriculum and Instruction or Educator Effectiveness', '[{"name": "school_year", "required": true, "type": "text", "help": "", "example": "2026-27"}, {"name": "first_day", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-08-12"}, {"name": "last_day", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2027-05-27"}, {"name": "status", "required": false, "type": "Planning | Current | Closed", "help": "Blank makes the year that covers today the current one.", "example": "Current"}]'::jsonb, 96),
  ('grading_periods', 'Grading periods', 'The periods report cards are made for. Load School years first. A period opens for grades on the Report cards screen.', 'Student Services (Assistant Director and above)', '[{"name": "school_year", "required": true, "type": "text", "help": "As on School years.", "example": "2026-27"}, {"name": "order", "required": true, "type": "number", "help": "1 for the first period.", "example": "1"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "First nine weeks"}, {"name": "starts_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-08-12"}, {"name": "ends_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-10-09"}]'::jsonb, 97),
  ('student_enrollments', 'Entries and exits', 'The days each student entered and left a campus this year, from the old student system. Load Students and School years first. A student still here has no exit day. Nobody is told, and a row already on file is corrected.', 'Campus office, for its own students', '[{"name": "student_id", "required": true, "type": "text", "help": "Load students first.", "example": "S-104422"}, {"name": "campus_key", "required": true, "type": "location key", "help": "", "example": "RBE"}, {"name": "grade", "required": false, "type": "text", "help": "", "example": "3"}, {"name": "entered_on", "required": true, "type": "date YYYY-MM-DD", "help": "The first day at this campus.", "example": "2026-08-12"}, {"name": "entry_code", "required": false, "type": "text", "help": "From Entry and exit codes.", "example": ""}, {"name": "exited_on", "required": false, "type": "date YYYY-MM-DD", "help": "Blank while the student is still here.", "example": ""}, {"name": "exit_code", "required": false, "type": "text", "help": "From Entry and exit codes.", "example": ""}]'::jsonb, 98),
  ('period_grades', 'Grading period grades', 'Each student''s grade for one course in one grading period, from another gradebook or from periods that ended before you started here. Load Courses and Grading periods first. A grade already posted is never replaced by this sheet: it is changed on Report cards, with the reason.', 'Campus office, for its own students', '[{"name": "student_id", "required": true, "type": "text", "help": "Load students first.", "example": "S-104422"}, {"name": "course_code", "required": true, "type": "text", "help": "From Courses.", "example": "MATH7"}, {"name": "grading_period", "required": true, "type": "text", "help": "The period''s name.", "example": "First nine weeks"}, {"name": "grade", "required": true, "type": "number, 0 to 120", "help": "", "example": "88"}, {"name": "comment", "required": false, "type": "text", "help": "Families read this on the report card.", "example": ""}, {"name": "section", "required": false, "type": "text", "help": "", "example": "01"}, {"name": "teacher_email", "required": false, "type": "email", "help": "", "example": "dana.reyes@district.example"}, {"name": "school_year", "required": false, "type": "text", "help": "Blank means the current year.", "example": "2026-27"}]'::jsonb, 99),
  ('attendance_history', 'Attendance so far this year', 'Absences and tardies already on record this year in the old student system, one row per student and day. Load Students, School years and Attendance codes first. A day with no row counts as present. No family is written to about a day loaded here, and a day already on file is changed on the Attendance screen.', 'Campus office, for its own students', '[{"name": "student_id", "required": true, "type": "text", "help": "Load students first.", "example": "S-104422"}, {"name": "day", "required": true, "type": "date YYYY-MM-DD", "help": "Before today.", "example": "2026-09-14"}, {"name": "code", "required": true, "type": "attendance code", "help": "From Attendance codes.", "example": "A"}, {"name": "note", "required": false, "type": "text", "help": "Never a health detail.", "example": ""}]'::jsonb, 100),
  ('past_credits', 'Past courses and credits', 'Courses finished before you started here, for transcripts and graduation plans. A row already on file is left alone.', 'Campus office, for its own students', '[{"name": "student_id", "required": true, "type": "text", "help": "Load students first.", "example": "S-101180"}, {"name": "school_year", "required": true, "type": "text", "help": "", "example": "2025-26"}, {"name": "school", "required": true, "type": "text", "help": "Where it was earned. Your own high school counts.", "example": "Riverbend High School"}, {"name": "course_title", "required": true, "type": "text", "help": "", "example": "Algebra I"}, {"name": "subject", "required": false, "type": "text", "help": "Matches the subject on the graduation plan.", "example": "Mathematics"}, {"name": "grade", "required": false, "type": "number", "help": "", "example": "91"}, {"name": "credit", "required": true, "type": "number", "help": "Credit earned.", "example": "1"}]'::jsonb, 101),
  ('school_calendar', 'School calendar days', 'Days that are not ordinary instruction days: holidays, staff days and closures. Load School years first, then these. A campus key makes the day apply to that campus only.', 'Student Services (Assistant Director and above). With Student Records off, the Director of Curriculum and Instruction or Educator Effectiveness', '[{"name": "school_year", "required": true, "type": "text", "help": "The year''s name, as on School years.", "example": "2026-27"}, {"name": "day", "required": true, "type": "date", "help": "", "example": "2026-11-25"}, {"name": "kind", "required": true, "type": "holiday | staff_day | closure | instruction", "help": "", "example": "holiday"}, {"name": "campus_key", "required": false, "type": "campus key", "help": "Blank = the whole district.", "example": ""}, {"name": "note", "required": false, "type": "text", "help": "", "example": "Fall break"}]'::jsonb, 58),
  ('courses', 'Courses', 'The district''s course catalog. Loads again safely: the same course number updates in place.', 'Curriculum and Instruction. With Teaching and Learning off, the Director of Student Services', '[{"name": "course_code", "required": true, "type": "text", "help": "The district''s course number.", "example": "MATH7"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Math, Grade 7"}, {"name": "subject", "required": false, "type": "text", "help": "", "example": "Mathematics"}, {"name": "grade_levels", "required": false, "type": "comma-separated", "help": "", "example": "7"}, {"name": "credit", "required": false, "type": "number", "help": "High school credit, if any.", "example": ""}, {"name": "foundation", "required": false, "type": "yes | no", "help": "English language arts and reading, math, science or social studies (TEC 28.002(a)(1)): three-week progress notices apply.", "example": "yes"}, {"name": "uil_exempt", "required": false, "type": "yes | no", "help": "A course the district identifies under TEC 33.081(d-1); not counted for no pass, no play.", "example": "no"}, {"name": "academic", "required": false, "type": "yes | no", "help": "Counts for extracurricular eligibility (TEC 33.081). Defaults to yes.", "example": "yes"}]'::jsonb, 34),
  ('students', 'Students', 'Students from the enrollment system, by campus. The one list every stack reads. Loads again safely: the same student number updates in place.', 'The principal or campus office for their own campus, or the chief over it', '[{"name": "student_id", "required": true, "type": "text", "help": "The district''s student number.", "example": "S-104422"}, {"name": "first_name", "required": true, "type": "text", "help": "", "example": "Mia"}, {"name": "last_name", "required": true, "type": "text", "help": "", "example": "Rivera"}, {"name": "birth_date", "required": true, "type": "date YYYY-MM-DD", "help": "Used for the 18th-birthday rights review (34 CFR 99.3).", "example": "2017-08-14"}, {"name": "grade", "required": false, "type": "text", "help": "", "example": "3"}, {"name": "campus_key", "required": true, "type": "location key", "help": "The campus, as on the Shared records sheet.", "example": "RBE"}, {"name": "status", "required": false, "type": "enrolled | withdrawn | graduated", "help": "", "example": "enrolled"}, {"name": "email", "required": false, "type": "email", "help": "The student''s school email. Students sign in to the student portal with it.", "example": ""}]'::jsonb, 32),
  ('student_families', 'Parents and guardians', 'Parents and legal guardians the campus has verified. Others (grandparents, sitters) are invited by the primary caregiver in the portal, never loaded here. Court orders are filed one by one for review.', 'The principal or campus office for their own campus, or the chief over it', '[{"name": "student_id", "required": true, "type": "text", "help": "Load students first.", "example": "S-104422"}, {"name": "full_name", "required": true, "type": "text", "help": "", "example": "Maria Rivera"}, {"name": "email", "required": true, "type": "email", "help": "They sign in to the parent portal with it.", "example": "maria.rivera@example.org"}, {"name": "phone", "required": false, "type": "phone", "help": "", "example": "281-555-0101"}, {"name": "relationship", "required": true, "type": "parent | legal_guardian | acting_as_parent", "help": "34 CFR 99.3.", "example": "parent"}, {"name": "primary_caregiver", "required": false, "type": "yes | no", "help": "One per student. Controls family invitations.", "example": "yes"}, {"name": "pickup", "required": false, "type": "yes | no", "help": "Designated by the campus.", "example": "yes"}, {"name": "emergency_contact", "required": false, "type": "yes | no", "help": "From enrollment.", "example": "yes"}]'::jsonb, 33)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('learning', 'students'), ('learning', 'student_families'), ('learning', 'school_years'), ('learning', 'school_calendar'),
  ('student_records', 'school_years'), ('student_records', 'courses'), ('student_records', 'grading_periods'), ('student_records', 'student_enrollments'), ('student_records', 'period_grades'), ('student_records', 'attendance_history'), ('student_records', 'past_credits'),
  ('elevate', 'school_years'), ('elevate', 'school_calendar') on conflict do nothing;
update import_kinds set in_pieces = true where kind in ('student_enrollments', 'period_grades', 'attendance_history', 'past_credits');

select _hand_functions_to_app();
