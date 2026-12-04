-- 0155 SIS wave, phase 3: scheduling (docs/work-orders/2026-12-04-sis.md). Student Records Stack, module `student`.
--
-- Course requests, the master schedule as sections, a scheduler that fills requests and balances sections, a
-- conflict report, and schedule changes with a trail. The classroom (Teaching and Learning) never has its tables
-- written from here: publishing announces `student.schedule.published`, and that stack's own handler builds its
-- classes, teachers and rosters from the event. Courses are read from the district's course catalogue.
--
-- NOT here: class-size limits in law, teacher certification for a course, and state course codes (R-01).
-- Seats per section is a district number on each section.

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('sis.schedule.manage', 'student_records', 'Scheduling', 'Build the schedule', 'Enter course requests, build sections, run the scheduler, move students and publish the schedule, at your campuses.', false, 40)
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability)
  select b, 'sis.schedule.manage' from unnest(array['Counselor', 'Assistant Principal', 'Principal', 'Manager', 'Assistant Director', 'Director']) b on conflict do nothing;
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('sis_schedule_default_seats', '25', 'A district choice: the seats a new section starts with. Class-size limits set by law are not built in: Pause and confirm.', 'Scheduling', 'Seats in a new section', 'number', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create table course_requests (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id), year uuid not null references school_years(id), course uuid not null references courses(id),
  priority int not null default 1, alternate boolean not null default false,
  entered_by uuid references people(id), created_at timestamptz not null default now()
);
create table schedule_sections (
  id uuid primary key default gen_random_uuid(),
  year uuid not null references school_years(id), campus uuid not null, course uuid not null references courses(id),
  section text not null, period text not null, teacher uuid references people(id), room text,
  seats int not null default 25 check (seats > 0),
  status text not null default 'Draft' check (status in ('Draft', 'Published')), published_at timestamptz
);
create table schedule_seats (
  id uuid primary key default gen_random_uuid(),
  section uuid not null references schedule_sections(id) on delete cascade, student uuid not null references students(id),
  starts_on date not null default current_date, ends_on date, placed_by uuid references people(id), source text not null default 'manual' check (source in ('manual', 'scheduler'))
);
create table schedule_changes (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id), from_section uuid references schedule_sections(id), to_section uuid references schedule_sections(id),
  reason text not null, changed_by uuid references people(id), changed_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['course_requests', 'schedule_sections', 'schedule_seats', 'schedule_changes']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['schedule_seats', 'schedule_changes']::regclass[]) t;
create unique index course_requests_one on course_requests (org_id, student, year, course);
create unique index schedule_sections_one on schedule_sections (org_id, year, campus, course, section);
create unique index schedule_seats_open on schedule_seats (org_id, section, student) where ends_on is null;
create index on schedule_seats (student);
revoke select on course_requests, schedule_sections, schedule_seats, schedule_changes from authenticated;
insert into sis_fields (tbl, col, class, label, mask) values
  ('course_requests', 'course', 'education', 'Requested course', 'none'), ('schedule_seats', 'section', 'education', 'Scheduled section', 'none'),
  ('schedule_changes', 'reason', 'education', 'Why the schedule changed', 'none');

-- ------------------------------------------------------------------ requests and sections
create or replace function save_course_request(p_student uuid, p_course uuid, p_priority int default 1, p_alternate boolean default false, p_remove boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare y uuid := coalesce((select id from school_years where status = 'Planning' order by starts_on limit 1), current_school_year());
begin
  if not _student_staff(p_student, 'sis.schedule.manage') then return refuse('sis.schedule.request', 'Course requests for that student aren''t part of your role.', p_student::text); end if;
  if y is null then return jsonb_build_object('allowed', false, 'reason', 'Set up the school year first.'); end if;
  if p_remove then delete from course_requests where student = p_student and year = y and course = p_course; return jsonb_build_object('allowed', true); end if;
  if not exists (select 1 from courses where id = p_course and active) then return jsonb_build_object('allowed', false, 'reason', 'That course isn''t in the catalogue.'); end if;
  insert into course_requests (student, year, course, priority, alternate, entered_by) values (p_student, y, p_course, coalesce(p_priority, 1), coalesce(p_alternate, false), current_person_id())
    on conflict (org_id, student, year, course) do update set priority = excluded.priority, alternate = excluded.alternate;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function save_schedule_section(p_year uuid, p_campus uuid, p_course uuid, p_section text, p_period text, p_teacher uuid default null, p_room text default null, p_seats int default null, p_id uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare id_ uuid; seats_ int := coalesce(p_seats, (_setting('sis_schedule_default_seats') #>> '{}')::int, 25);
begin
  if not _sis_campus_ok(p_campus, 'sis.schedule.manage') then return refuse('sis.schedule.section', 'Building the schedule at that campus isn''t part of your role.', p_campus::text); end if;
  if coalesce(trim(p_section), '') = '' or coalesce(trim(p_period), '') = '' or seats_ < 1 then return jsonb_build_object('allowed', false, 'reason', 'A section needs a section number, a period and at least one seat.'); end if;
  if p_teacher is not null and exists (select 1 from schedule_sections s where s.year = p_year and s.teacher = p_teacher and s.period = trim(p_period) and s.id is distinct from p_id) then
    return jsonb_build_object('allowed', false, 'reason', 'That teacher already has a section that period.'); end if;
  if p_id is null then
    insert into schedule_sections (year, campus, course, section, period, teacher, room, seats) values (p_year, p_campus, p_course, trim(p_section), trim(p_period), p_teacher, nullif(trim(p_room), ''), seats_)
      on conflict (org_id, year, campus, course, section) do update set period = excluded.period, teacher = excluded.teacher, room = excluded.room, seats = excluded.seats returning id into id_;
  else
    if exists (select 1 from schedule_seats t join schedule_seats o on o.student = t.student and o.ends_on is null and o.section <> t.section join schedule_sections os on os.id = o.section
                where t.section = p_id and t.ends_on is null and os.period = trim(p_period) and os.year = p_year) then
      return jsonb_build_object('allowed', false, 'reason', 'Moving this section to that period would double-book a student in it.'); end if;
    update schedule_sections set period = trim(p_period), teacher = p_teacher, room = nullif(trim(p_room), ''), seats = seats_, status = 'Draft' where id = p_id returning id into id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- Why a student can't sit in a section: null when they can.
create or replace function _seat_problem(p_section uuid, p_student uuid) returns text language sql stable security definer set search_path = public as $$
  select case
    when exists (select 1 from schedule_seats where section = s.id and student = p_student and ends_on is null) then 'Already in this section'
    when (select count(*) from schedule_seats where section = s.id and ends_on is null) >= s.seats then 'The section is full'
    when exists (select 1 from schedule_seats t join schedule_sections o on o.id = t.section where t.student = p_student and t.ends_on is null and o.year = s.year and o.period = s.period)
      then 'The student already has a class that period' end
    from schedule_sections s where s.id = p_section
$$;

create or replace function place_student(p_section uuid, p_student uuid, p_on date default current_date) returns jsonb language plpgsql security definer set search_path = public as $$
declare s schedule_sections; why text;
begin
  select * into s from schedule_sections where id = p_section;
  if not found or not _sis_campus_ok(s.campus, 'sis.schedule.manage') or not _student_staff(p_student, 'sis.schedule.manage') then
    return refuse('sis.schedule.place', 'Scheduling that student there isn''t part of your role.', p_section::text); end if;
  why := _seat_problem(p_section, p_student);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why || '.'); end if;
  insert into schedule_seats (section, student, starts_on, placed_by) values (p_section, p_student, coalesce(p_on, current_date), current_person_id());
  update schedule_sections set status = 'Draft' where id = p_section and status = 'Published';
  return jsonb_build_object('allowed', true);
end $$;

-- A change after the schedule is out: leave one section, join another, with the reason kept. Either side may be null.
create or replace function change_schedule(p_student uuid, p_from uuid, p_to uuid, p_reason text, p_on date default current_date) returns jsonb language plpgsql security definer set search_path = public as $$
declare why text;
begin
  if not _student_staff(p_student, 'sis.schedule.manage') then return refuse('sis.schedule.change', 'Changing that student''s schedule isn''t part of your role.', p_student::text); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why. The reason is kept with the change.'); end if;
  if p_from is null and p_to is null then return jsonb_build_object('allowed', false, 'reason', 'Pick the class to leave, the class to join, or both.'); end if;
  if p_from is not null then
    update schedule_seats set ends_on = coalesce(p_on, current_date) where section = p_from and student = p_student and ends_on is null;
    if not found then return jsonb_build_object('allowed', false, 'reason', 'The student isn''t in that section.'); end if;
  end if;
  if p_to is not null then
    why := _seat_problem(p_to, p_student);
    if why is not null then raise exception 'seat' using hint = why; end if;
    insert into schedule_seats (section, student, starts_on, placed_by) values (p_to, p_student, coalesce(p_on, current_date), current_person_id());
  end if;
  insert into schedule_changes (student, from_section, to_section, reason, changed_by) values (p_student, p_from, p_to, trim(p_reason), current_person_id());
  update schedule_sections set status = 'Draft' where id in (p_from, p_to) and status = 'Published';
  return jsonb_build_object('allowed', true, 'note', 'Publish the schedule to send the change to the classroom.');
exception when others then
  if sqlerrm = 'seat' then return jsonb_build_object('allowed', false, 'reason', why || '. Nothing was changed.'); end if;
  raise;
end $$;

-- ------------------------------------------------------------------ the scheduler
-- Greedy and explainable: first choices before second choices, and within a choice the courses with the fewest
-- sections first; each request goes to the open
-- section with the most room in a period the student has free, which keeps sections balanced. Alternates are tried
-- only when a first choice can't be placed. It never moves a student who is already seated.
create or replace function run_scheduler(p_year uuid, p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r record; sec uuid; placed int := 0; unfilled int := 0;
begin
  if not _sis_campus_ok(p_campus, 'sis.schedule.manage') then return refuse('sis.schedule.run', 'Running the scheduler at that campus isn''t part of your role.', p_campus::text); end if;
  for r in
    select q.student, q.course, q.alternate, q.priority,
           (select count(*) from schedule_sections s where s.year = p_year and s.campus = p_campus and s.course = q.course) options
      from course_requests q join students st on st.id = q.student
     where q.year = p_year and st.campus = p_campus and st.status = 'enrolled'
       and not exists (select 1 from schedule_seats t join schedule_sections s on s.id = t.section where t.student = q.student and t.ends_on is null and s.year = p_year and s.course = q.course)
     order by q.alternate, q.priority, 5, q.student
  loop
    -- an alternate is used only if the student still has an unfilled first choice
    if r.alternate and not exists (select 1 from course_requests q where q.student = r.student and q.year = p_year and not q.alternate
          and not exists (select 1 from schedule_seats t join schedule_sections s on s.id = t.section where t.student = q.student and t.ends_on is null and s.year = p_year and s.course = q.course)) then continue; end if;
    select s.id into sec from schedule_sections s
     where s.year = p_year and s.campus = p_campus and s.course = r.course and _seat_problem(s.id, r.student) is null
     order by s.seats - (select count(*) from schedule_seats t where t.section = s.id and t.ends_on is null) desc, s.section limit 1;
    if sec is null then if not r.alternate then unfilled := unfilled + 1; end if;
    else insert into schedule_seats (section, student, starts_on, placed_by, source)
           values (sec, r.student, greatest(current_date, (select starts_on from school_years where id = p_year)), current_person_id(), 'scheduler');
         update schedule_sections set status = 'Draft' where id = sec and status = 'Published';
         placed := placed + 1;
    end if;
  end loop;
  perform write_audit('sis.schedule.run', 'Allowed', format('%s placed, %s unfilled', placed, unfilled));
  return jsonb_build_object('allowed', true, 'placed', placed, 'unfilled', unfilled);
end $$;

-- ------------------------------------------------------------------ publish: the classroom hears it as an event
create or replace function publish_schedule(p_year uuid, p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare y school_years; payload jsonb; n int;
begin
  if not _sis_campus_ok(p_campus, 'sis.schedule.manage') then return refuse('sis.schedule.publish', 'Publishing the schedule at that campus isn''t part of your role.', p_campus::text); end if;
  select * into y from school_years where id = p_year;
  if exists (select 1 from schedule_sections where year = p_year and campus = p_campus and teacher is null and status = 'Draft') then
    return jsonb_build_object('allowed', false, 'reason', 'Every section needs a teacher of record before the schedule goes out.'); end if;
  select jsonb_agg(jsonb_build_object('id', s.id, 'course', s.course, 'campus', s.campus, 'section', s.section, 'period', s.period, 'teacher', s.teacher,
           'name', (select c.title from courses c where c.id = s.course) || ' - P' || s.period,
           'students', (select coalesce(jsonb_agg(jsonb_build_object('student', t.student, 'starts_on', t.starts_on, 'ends_on', t.ends_on)), '[]') from schedule_seats t where t.section = s.id))), count(*)
    into payload, n from schedule_sections s where s.year = p_year and s.campus = p_campus and s.status = 'Draft';
  if coalesce(n, 0) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nothing has changed since the schedule was last published.'); end if;
  update schedule_sections set status = 'Published', published_at = now() where year = p_year and campus = p_campus and status = 'Draft';
  perform _publish('student.schedule.published', jsonb_build_object('year', jsonb_build_object('name', y.name, 'starts_on', y.starts_on, 'ends_on', y.ends_on), 'campus', p_campus, 'sections', payload), null);
  perform write_audit('sis.schedule.publish', 'Allowed', format('%s sections', n));
  return jsonb_build_object('allowed', true, 'sections', n);
end $$;

-- Teaching and Learning's side of the event: its own classes, teachers and rosters, built from what was published.
create or replace function learning_on_schedule_published(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; sess uuid; s jsonb; cls uuid; st jsonb;
begin
  select payload into e from events where id = p_event;
  select id into sess from academic_sessions where kind = 'school_year' and starts_on = (e #>> '{year,starts_on}')::date and ends_on = (e #>> '{year,ends_on}')::date limit 1;
  if sess is null then select id into sess from academic_sessions where kind = 'school_year' and source_id = 'sis:' || (e #>> '{year,name}') limit 1; end if;
  if sess is null then
    insert into academic_sessions (name, kind, starts_on, ends_on, source_id) values (e #>> '{year,name}', 'school_year', (e #>> '{year,starts_on}')::date, (e #>> '{year,ends_on}')::date, 'sis:' || (e #>> '{year,name}'))
      returning id into sess;
  end if;
  for s in select * from jsonb_array_elements(e -> 'sections') loop
    select id into cls from classes where source_id = 'sis:' || (s ->> 'id');
    if cls is null then
      insert into classes (course, campus, session, section, period, name, source_id)
        values ((s ->> 'course')::uuid, (s ->> 'campus')::uuid, sess, s ->> 'section', s ->> 'period', s ->> 'name', 'sis:' || (s ->> 'id'))
        on conflict (org_id, course, session, campus, section) do update set period = excluded.period, name = excluded.name, source_id = excluded.source_id returning id into cls;
    else update classes set period = s ->> 'period', name = s ->> 'name' where id = cls;
    end if;
    update class_staff set ends_on = current_date where class = cls and role = 'teacher' and ends_on is null and person is distinct from (s ->> 'teacher')::uuid;
    if s ->> 'teacher' is not null then
      insert into class_staff (class, person, role) values (cls, (s ->> 'teacher')::uuid, 'teacher')
        on conflict (org_id, class, person, role) do update set ends_on = null;
    end if;
    for st in select * from jsonb_array_elements(s -> 'students') loop
      insert into class_enrollments (class, student, starts_on, ends_on) values (cls, (st ->> 'student')::uuid, (st ->> 'starts_on')::date, (st ->> 'ends_on')::date)
        on conflict (org_id, class, student) do update set ends_on = excluded.ends_on;
    end loop;
  end loop;
end $$;
revoke all on function learning_on_schedule_published(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('learning', 'student.schedule.published', 'Build classes, teachers of record and rosters from the published schedule', 'learning_on_schedule_published')
on conflict (stack, pattern) do update set handler = excluded.handler, purpose = excluded.purpose;

-- ------------------------------------------------------------------ the Scheduling screen
create or replace function schedule_overview(p_year uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() p, student_campus_scope(current_person_id()) scope,
                     coalesce(p_year, (select id from school_years where status = 'Planning' and exists (select 1 from schedule_sections s where s.year = school_years.id) order by starts_on limit 1), current_school_year()) y),
       sec as (select s.*, (select count(*) from schedule_seats t where t.section = s.id and t.ends_on is null) filled from schedule_sections s, me where s.year = me.y and s.campus = any (me.scope)),
       req as (select q.*, st.campus, exists (select 1 from schedule_seats t join schedule_sections s on s.id = t.section where t.student = q.student and t.ends_on is null and s.year = q.year and s.course = q.course) seated
                 from course_requests q join students st on st.id = q.student, me where q.year = me.y and st.campus = any (me.scope) and st.status = 'enrolled')
  select jsonb_build_object('allowed', true, 'year', (select jsonb_build_object('id', id, 'name', name) from school_years where id = me.y),
    'years', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name) order by starts_on desc), '[]') from school_years where status <> 'Closed'),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name, 'draft', (select count(*) from sec where sec.campus = u.location and sec.status = 'Draft')) order by u.name), '[]')
                   from org_units u where u.kind = 'campus' and u.location = any (me.scope)),
    'sections', (select coalesce(jsonb_agg(jsonb_build_object('id', sec.id, 'campus', sec.campus, 'course', (select title from courses where id = sec.course), 'course_id', sec.course,
                    'section', sec.section, 'period', sec.period, 'teacher', (select full_name from people where id = sec.teacher), 'room', sec.room, 'seats', sec.seats, 'filled', sec.filled, 'status', sec.status)
                    order by (select title from courses where id = sec.course), sec.section), '[]') from sec),
    'demand', (select coalesce(jsonb_agg(jsonb_build_object('course', d.title, 'course_id', d.course, 'requests', d.n, 'seated', d.seated, 'sections', d.sections, 'seats', d.seats,
                    'short', greatest(d.n - d.seats, 0)) order by greatest(d.n - d.seats, 0) desc, d.title), '[]')
                 from (select r.course, (select title from courses where id = r.course) title, count(*) filter (where not r.alternate) n, count(*) filter (where r.seated) seated,
                              (select count(*) from sec where sec.course = r.course) sections, (select coalesce(sum(seats), 0) from sec where sec.course = r.course) seats
                         from req r group by r.course) d),
    'unfilled', (select coalesce(jsonb_agg(jsonb_build_object('student_id', r.student, 'student', (select last_name || ', ' || first_name from students where id = r.student),
                    'course', (select title from courses where id = r.course),
                    'why', case when not exists (select 1 from sec where sec.course = r.course and sec.campus = r.campus) then 'No section of this course'
                                when not exists (select 1 from sec where sec.course = r.course and sec.campus = r.campus and sec.filled < sec.seats) then 'Every section is full'
                                else 'Every open section clashes with another class' end) order by 2, 3), '[]')
                   from req r where not r.seated and not r.alternate),
    'changes', (select coalesce(jsonb_agg(jsonb_build_object('student', (select first_name || ' ' || last_name from students where id = c.student), 'at', c.changed_at, 'reason', c.reason,
                    'by', (select full_name from people where id = c.changed_by),
                    'from', (select (select title from courses where id = s.course) || ' P' || s.period from schedule_sections s where s.id = c.from_section),
                    'to', (select (select title from courses where id = s.course) || ' P' || s.period from schedule_sections s where s.id = c.to_section)) order by c.changed_at desc), '[]')
                  from (select c.* from schedule_changes c join students st on st.id = c.student, me where st.campus = any (me.scope) order by c.changed_at desc limit 50) c),
    'courses', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', code || ' ' || title) order by title), '[]') from courses where active),
    'teachers', (select coalesce(jsonb_agg(distinct jsonb_build_object('id', p.id, 'name', p.full_name)), '[]') from role_assignments a join people p on p.id = a.person_id
                   join org_units u on u.id = a.department_id where assignment_active(a) and u.kind = 'campus' and u.location = any (me.scope) and a.role = 'Teacher'),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name) order by s.last_name, s.first_name), '[]') from students s where s.status = 'enrolled' and s.campus = any (me.scope)))
    from me where has_capability(me.p, 'sis.schedule.manage')
$$;

-- One student's schedule, for the office and the counselor.
create or replace function student_schedule(p_student uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'classes', (select coalesce(jsonb_agg(jsonb_build_object('section', s.id, 'period', s.period, 'course', (select title from courses where id = s.course), 'teacher', (select full_name from people where id = s.teacher),
                  'room', s.room, 'since', t.starts_on, 'status', s.status) order by s.period), '[]')
                  from schedule_seats t join schedule_sections s on s.id = t.section where t.student = p_student and t.ends_on is null),
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('course', (select title from courses where id = q.course), 'course_id', q.course, 'priority', q.priority, 'alternate', q.alternate) order by q.alternate, q.priority), '[]')
                   from course_requests q where q.student = p_student))
   where _student_staff(p_student, 'campus.students.view')
$$;

grant execute on function save_course_request(uuid, uuid, int, boolean, boolean), save_schedule_section(uuid, uuid, uuid, text, text, uuid, text, int, uuid),
  place_student(uuid, uuid, date), change_schedule(uuid, uuid, uuid, text, date), run_scheduler(uuid, uuid), publish_schedule(uuid, uuid),
  schedule_overview(uuid), student_schedule(uuid) to authenticated;
select _hand_functions_to_app();
