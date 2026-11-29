-- Teaching and Learning Stack, phase 1: the database (docs/design/lms.md).
-- Modeled on OneRoster (sessions, courses, classes, enrollments, line items, results) so outside systems can map in.
-- Students and guardians are the shared records from 0073; nothing here keeps its own copy of a person or student.

-- ===========================================================================
-- 1. The stack, its department, and who can do what
-- ===========================================================================
insert into stack_catalog (app_id, name, chief, status, sort)
  values ('learning', 'Teaching and Learning Stack', 'cao', 'coming_soon', 26) on conflict (app_id) do nothing;
insert into catalog_departments (department_id, app_id, department_name, stack_id, sort)
  values ('curriculum_instruction', 'learning', 'Curriculum and Instruction', 'learning', 1) on conflict (department_id) do nothing;
update stacks set name = 'Teaching and Learning' where id = 'learning';

-- Teachers work at campuses: campuses count for this stack's permissions too
create or replace function app_departments(p_app text) returns text[] language sql stable security definer set search_path to 'public' as $$
  select coalesce(array_agg(id), '{}') from (
    select department_id as id from catalog_departments where app_id = p_app
    union select id from org_units where p_app in ('campus', 'learning') and kind = 'campus') x
$$;

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
 ('learning.class.teach', 'learning', 'Classes', 'Teach classes', 'Post assignments, collect work and grade in the classes this person teaches.', true, 10),
 ('learning.campus.view', 'learning', 'Campus', 'See the campus''s classes', 'Every class at the campuses this person serves, read-only. Each view is logged.', true, 20),
 ('learning.schedule.manage', 'learning', 'Schedule', 'Build classes and rosters', 'Create classes, assign teachers and enroll students at the campuses this person serves.', true, 30),
 ('learning.content.manage', 'learning', 'Curriculum', 'Manage courses and standards', 'The district''s course catalog and standards.', false, 40)
on conflict (key) do nothing;

create or replace function _learning_setup(p_org uuid) returns void language plpgsql security definer set search_path to 'public' as $$
begin
  perform set_config('k12.org', p_org::text, true);
  insert into role_capabilities (org_id, base, capability)
  select p_org, x.base, x.cap from (values
    ('Teacher', 'learning.class.teach'),
    ('Principal', 'learning.campus.view'), ('Principal', 'learning.schedule.manage'),
    ('Assistant Principal', 'learning.campus.view'), ('Assistant Principal', 'learning.schedule.manage'),
    ('Administrative Assistant', 'learning.schedule.manage'), ('Counselor', 'learning.campus.view'),
    ('Director', 'learning.content.manage'), ('Director', 'learning.schedule.manage'), ('Director', 'learning.campus.view'),
    ('Assistant Director', 'learning.content.manage'), ('Manager', 'learning.content.manage'), ('Specialist', 'learning.content.manage')) x(base, cap)
  on conflict do nothing;
end $$;
do $$ declare o uuid; begin
  for o in select id from organizations loop perform _learning_setup(o); end loop;
  perform set_config('k12.org', '', true);
end $$;
create or replace function _learning_on_stack() returns trigger language plpgsql security definer set search_path to 'public' as $$
begin
  if new.stack_id = 'learning' and coalesce(current_setting('k12.cloning', true), '') <> 'on'
     and exists (select 1 from people where org_id = new.org_id) then
    perform _learning_setup(new.org_id);
  end if;
  return new;
end $$;
drop trigger if exists learning_on_stack on org_stacks;
create trigger learning_on_stack after insert on org_stacks for each row execute function _learning_on_stack();

-- District choices
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value, options)
select o.id, s.k, s.v, s.b, 'Teaching and Learning', s.l, s.d, s.t, 'department:curriculum_instruction', s.mn, s.mx, s.op
  from organizations o, (values
  ('lms_default_due_time', '"16:00"'::jsonb, 'District practice. Students cite late-night deadlines as a source of stress (LMS research, Nov 2026).',
   'Default due time', 'When an assignment is due if the teacher gives only a date. 24-hour HH:MM, district time.', 'text', null::numeric, null::numeric, null::jsonb),
  ('lms_grade_release', '"on_grade"', 'District practice.', 'When students and parents see a grade',
   'on_grade: as soon as it is entered. manual: when the teacher releases the assignment''s grades.', 'text', null, null, '["on_grade", "manual"]'::jsonb),
  ('lms_missing_as_zero', 'false', 'District grading policy (local policy EIA/EIE).', 'Count missing work as zero',
   'Missing work is always shown as missing. This decides whether it also counts as zero in averages.', 'boolean', null, null, null),
  ('lms_mastery_method', '"most_recent"', 'District grading policy.', 'How mastery of a standard is calculated',
   'From the evidence on each standard: most_recent, highest, mean, or decaying_average (newer evidence counts more).', 'text', null, null,
   '["most_recent", "highest", "mean", "decaying_average"]'::jsonb),
  ('lms_mastery_levels', '4', 'District grading policy.', 'Levels on the mastery scale', 'For example 4: 1 beginning, 2 approaching, 3 meets, 4 masters.', 'number', 2, 10, null),
  ('lms_passing_average', '70', 'District grading policy (local policy EIE).', 'Passing average', 'Averages below this are shown as failing.', 'number', 0, 100, null)
  ) s(k, v, b, l, d, t, mn, mx, op)
on conflict do nothing;

-- ===========================================================================
-- 2. Sessions, courses, classes, rosters
-- ===========================================================================
create table academic_sessions (
  id        uuid primary key default gen_random_uuid(),
  name      text not null,                          -- '2026-27', 'Fall 2026', 'Six weeks 1'
  kind      text not null check (kind in ('school_year', 'semester', 'term', 'grading_period')),
  parent    uuid references academic_sessions(id),
  starts_on date not null,
  ends_on   date not null check (ends_on >= starts_on),
  source_id text
);
select _org_table('academic_sessions');

create table courses (
  id           uuid primary key default gen_random_uuid(),
  code         text not null,                       -- the district's course number
  title        text not null,
  subject      text,
  grade_levels text[] not null default '{}',
  credit       numeric(4,2),
  active       boolean not null default true,
  source_id    text
);
select _org_table('courses');
create unique index courses_code on courses (org_id, code);

create table classes (
  id        uuid primary key default gen_random_uuid(),
  course    uuid not null references courses(id),
  campus    uuid not null references records(id),   -- a location record
  session   uuid not null references academic_sessions(id),
  section   text not null default '01',
  period    text,
  name      text not null,
  status    text not null default 'active' check (status in ('active', 'archived')),
  source_id text
);
select _org_table('classes');
create unique index classes_section on classes (org_id, course, session, campus, section);

create table class_staff (
  id       uuid primary key default gen_random_uuid(),
  class    uuid not null references classes(id),
  person   uuid not null references people(id),
  role     text not null default 'teacher' check (role in ('teacher', 'co_teacher', 'aide', 'substitute')),
  starts_on date not null default current_date,
  ends_on  date
);
select _org_table('class_staff');
create unique index class_staff_one on class_staff (org_id, class, person, role);

create table class_enrollments (
  id        uuid primary key default gen_random_uuid(),
  class     uuid not null references classes(id),
  student   uuid not null references students(id),
  starts_on date not null default current_date,
  ends_on   date
);
select _org_table('class_enrollments');
create unique index class_enrollments_one on class_enrollments (org_id, class, student);

-- Students sign in too (Google or Microsoft through the district; K-2 picture sign-in comes later)
alter table students add column if not exists auth_user_id uuid unique references auth.users(id) on delete set null;
alter table students add column if not exists email text;

-- ===========================================================================
-- 3. Standards (TEKS and others, by CASE identifier when there is one)
-- ===========================================================================
-- District-loaded, never invented here: the demo district loads a synthetic set labeled as such.
create table standards (
  id         uuid primary key default gen_random_uuid(),
  framework  text not null default 'TEKS',
  case_id    text,                                  -- CASE identifier (1EdTech) when the source publishes one
  code       text not null,                         -- e.g. the TEKS knowledge-and-skills number
  statement  text not null,
  subject    text,
  grade      text,
  parent     uuid references standards(id),
  source_url text,
  active     boolean not null default true
);
select _org_table('standards');
create unique index standards_code on standards (org_id, framework, code);

-- ===========================================================================
-- 4. Assignments, overrides, submissions, grades
-- ===========================================================================
create table grading_categories (
  id     uuid primary key default gen_random_uuid(),
  class  uuid not null references classes(id),
  name   text not null,
  weight numeric(6,2) not null default 1 check (weight >= 0)
);
select _org_table('grading_categories');
create unique index grading_categories_name on grading_categories (org_id, class, name);

create table assignments (
  id           uuid primary key default gen_random_uuid(),
  class        uuid not null references classes(id),
  title        text not null,
  instructions text,
  category     uuid references grading_categories(id),
  points       numeric(8,2) check (points is null or points >= 0),   -- null: not scored (feedback or mastery only)
  due_at       timestamptz,
  publish_at   timestamptz,                         -- null: as soon as published
  status       text not null default 'draft' check (status in ('draft', 'published', 'closed')),
  standards    uuid[] not null default '{}',
  late_allowed boolean not null default true,
  grades_released_at timestamptz,                   -- for manual release
  created_by   uuid references people(id),
  created_at   timestamptz not null default now(),
  source_id    text
);
select _org_table('assignments');

-- Per-student changes without the reason behind them (no plan, diagnosis or detail is stored here)
create table assignment_overrides (
  id            uuid primary key default gen_random_uuid(),
  assignment    uuid not null references assignments(id),
  student       uuid not null references students(id),
  due_at        timestamptz,
  extra_minutes int check (extra_minutes is null or extra_minutes between 0 and 10080),
  kind          text not null default 'accommodation' check (kind in ('accommodation', 'absence', 'other')),
  set_by        uuid references people(id),
  set_at        timestamptz not null default now()
);
select _org_table('assignment_overrides');
create unique index assignment_overrides_one on assignment_overrides (org_id, assignment, student);

-- One row per student per assignment once they start. "Missing" is never stored: it is computed from the due date.
create table submissions (
  id           uuid primary key default gen_random_uuid(),
  assignment   uuid not null references assignments(id),
  student      uuid not null references students(id),
  state        text not null default 'draft' check (state in ('draft', 'submitted', 'returned')),
  body         text,
  files        jsonb not null default '[]',         -- [{document, name, sha256}]
  attempt      int not null default 0,
  submitted_at timestamptz,
  late         boolean not null default false,
  receipt      text,                                -- shown to the student: proof of what was turned in and when
  updated_at   timestamptz not null default now()
);
select _org_table('submissions');
create unique index submissions_one on submissions (org_id, assignment, student);

create table grades (
  id              uuid primary key default gen_random_uuid(),
  assignment      uuid not null references assignments(id),
  student         uuid not null references students(id),
  score           numeric(8,2),
  excused         boolean not null default false,
  feedback        text,
  standard_levels jsonb not null default '{}',      -- {standard_id: level on the mastery scale}
  graded_by       uuid references people(id),
  graded_at       timestamptz not null default now(),
  released_at     timestamptz                       -- when students and parents could first see it
);
select _org_table('grades');
create unique index grades_one on grades (org_id, assignment, student);

-- Every grade change is kept (who, when, old and new)
create table grade_history (
  id         uuid primary key default gen_random_uuid(),
  assignment uuid not null,
  student    uuid not null,
  old_score  numeric(8,2),
  new_score  numeric(8,2),
  old_excused boolean,
  new_excused boolean,
  changed_by uuid,
  changed_at timestamptz not null default now()
);
select _org_table('grade_history');

select _legal_hold_guard_on(t) from unnest(array['academic_sessions', 'courses', 'classes', 'class_staff', 'class_enrollments', 'standards',
  'grading_categories', 'assignments', 'assignment_overrides', 'submissions', 'grades', 'grade_history']::regclass[]) t;

create or replace function _grade_history() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and old.score is not distinct from new.score and old.excused = new.excused then return new; end if;
  insert into grade_history (assignment, student, old_score, new_score, old_excused, new_excused, changed_by, org_id)
  values (new.assignment, new.student, case when tg_op = 'UPDATE' then old.score end, new.score,
          case when tg_op = 'UPDATE' then old.excused end, new.excused, current_person_id(), new.org_id);
  return new;
end $$;
create trigger grade_history after insert or update on grades for each row execute function _grade_history();
create or replace function _grade_history_locked() returns trigger language plpgsql as $$
begin
  if exists (select 1 from organizations where id = old.org_id) then raise exception 'Grade history is never changed or deleted.'; end if;
  return old;
end $$;
create trigger grade_history_locked before update or delete on grade_history for each row execute function _grade_history_locked();

-- ===========================================================================
-- 5. Who is asking
-- ===========================================================================
create or replace function current_student_id() returns uuid language sql stable security definer set search_path = public as $$
  select id from students where auth_user_id = auth.uid()
$$;

create or replace function _teaches(p_class uuid, p_person uuid default null) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from class_staff s where s.class = p_class and s.person = coalesce(p_person, current_person_id())
                   and s.role in ('teacher', 'co_teacher', 'substitute') and s.starts_on <= current_date and (s.ends_on is null or s.ends_on >= current_date))
     and has_capability(coalesce(p_person, current_person_id()), 'learning.class.teach')
$$;
create or replace function _campus_learning(p_class uuid, p_cap text) returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), p_cap) and (select campus from classes where id = p_class) = any (campus_scope(current_person_id()))
$$;
create or replace function _enrolled(p_class uuid, p_student uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from class_enrollments e where e.class = p_class and e.student = p_student
                   and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date))
$$;

-- When an assignment is due for one student, with any override
create or replace function _due_for(p_assignment uuid, p_student uuid) returns timestamptz language sql stable security definer set search_path = public as $$
  select coalesce(o.due_at, a.due_at) + make_interval(mins => coalesce(o.extra_minutes, 0))
    from assignments a left join assignment_overrides o on o.assignment = a.id and o.student = p_student where a.id = p_assignment
$$;
create or replace function _visible(a assignments) returns boolean language sql stable as $$
  select a.status in ('published', 'closed') and (a.publish_at is null or a.publish_at <= now())
$$;
-- The state a student, parent or teacher sees
create or replace function _work_state(p_assignment uuid, p_student uuid) returns text language sql stable security definer set search_path = public as $$
  select case when g.excused then 'excused'
              when g.score is not null or g.standard_levels <> '{}' or g.feedback is not null then 'graded'
              when s.state = 'submitted' and s.late then 'submitted_late'
              when s.state = 'submitted' then 'submitted'
              when s.state = 'returned' then 'returned'
              when _due_for(a.id, p_student) < now() then 'missing'
              when s.state = 'draft' then 'draft'
              else 'not_started' end
    from assignments a left join submissions s on s.assignment = a.id and s.student = p_student
      left join grades g on g.assignment = a.id and g.student = p_student
   where a.id = p_assignment
$$;
-- Students and parents see a grade only once released
create or replace function _grade_released(p_assignment uuid, p_student uuid) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select g.released_at is not null and g.released_at <= now() from grades g where g.assignment = p_assignment and g.student = p_student), false)
$$;

-- ===========================================================================
-- 6. Building classes (campus schedule) and the catalog
-- ===========================================================================
create or replace function save_course(p_code text, p_title text, p_subject text default null, p_grades text[] default '{}', p_credit numeric default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare cid uuid;
begin
  if not has_capability(current_person_id(), 'learning.content.manage') then
    return refuse('learning.course.save', 'Curriculum and Instruction manages the course catalog.', p_code);
  end if;
  if coalesce(trim(p_code), '') = '' or coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'A course needs a number and a title.'); end if;
  insert into courses (code, title, subject, grade_levels, credit) values (trim(p_code), trim(p_title), p_subject, coalesce(p_grades, '{}'), p_credit)
  on conflict (org_id, code) do update set title = excluded.title, subject = excluded.subject, grade_levels = excluded.grade_levels, credit = excluded.credit
  returning id into cid;
  perform write_audit('learning.course.save', 'Allowed', p_code);
  return jsonb_build_object('allowed', true, 'id', cid);
end $$;

create or replace function save_standard(p_framework text, p_code text, p_statement text, p_subject text default null, p_grade text default null,
  p_case_id text default null, p_source_url text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare sid uuid;
begin
  if not has_capability(current_person_id(), 'learning.content.manage') then
    return refuse('learning.standard.save', 'Curriculum and Instruction manages standards.', p_code);
  end if;
  if coalesce(trim(p_code), '') = '' or coalesce(trim(p_statement), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'A standard needs a code and its statement.'); end if;
  insert into standards (framework, code, statement, subject, grade, case_id, source_url)
  values (coalesce(nullif(trim(p_framework), ''), 'TEKS'), trim(p_code), trim(p_statement), p_subject, p_grade, p_case_id, p_source_url)
  on conflict (org_id, framework, code) do update set statement = excluded.statement, subject = excluded.subject, grade = excluded.grade,
    case_id = excluded.case_id, source_url = excluded.source_url
  returning id into sid;
  return jsonb_build_object('allowed', true, 'id', sid);
end $$;

create or replace function save_session(p_name text, p_kind text, p_starts date, p_ends date, p_parent_name text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare sid uuid; par uuid;
begin
  if not (has_capability(current_person_id(), 'learning.content.manage') or has_capability(current_person_id(), 'learning.schedule.manage')) then
    return refuse('learning.session.save', 'Curriculum and Instruction or a campus scheduler sets the calendar of terms.', p_name);
  end if;
  if p_kind not in ('school_year', 'semester', 'term', 'grading_period') then return jsonb_build_object('allowed', false, 'reason', 'Kind must be school year, semester, term or grading period.'); end if;
  if p_ends < p_starts then return jsonb_build_object('allowed', false, 'reason', 'A term ends after it starts.'); end if;
  if p_parent_name is not null then select id into par from academic_sessions where name = p_parent_name; end if;
  select id into sid from academic_sessions where name = p_name and kind = p_kind;
  if sid is null then
    insert into academic_sessions (name, kind, parent, starts_on, ends_on) values (p_name, p_kind, par, p_starts, p_ends) returning id into sid;
  else
    update academic_sessions set parent = par, starts_on = p_starts, ends_on = p_ends where id = sid;
  end if;
  return jsonb_build_object('allowed', true, 'id', sid);
end $$;

create or replace function save_class(p_course_code text, p_campus_key text, p_session_name text, p_section text, p_period text default null,
  p_teacher_email text default null, p_name text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); co courses; loc uuid; ses uuid; cid uuid; t uuid;
begin
  select * into co from courses where code = p_course_code;
  select id into loc from records where kind = 'location' and key = p_campus_key;
  select id into ses from academic_sessions where name = p_session_name order by (kind = 'school_year') desc limit 1;
  if co.id is null then return jsonb_build_object('allowed', false, 'reason', format('No course %s.', p_course_code)); end if;
  if loc is null then return jsonb_build_object('allowed', false, 'reason', format('No campus %s.', p_campus_key)); end if;
  if ses is null then return jsonb_build_object('allowed', false, 'reason', format('No term %s.', p_session_name)); end if;
  if not (has_capability(me, 'learning.schedule.manage') and loc = any (campus_scope(me))) then
    return refuse('learning.class.save', 'Only schedulers at this campus build its classes.', p_course_code);
  end if;
  insert into classes (course, campus, session, section, period, name)
  values (co.id, loc, ses, coalesce(nullif(trim(p_section), ''), '01'), p_period, coalesce(nullif(trim(p_name), ''), co.title || ' (' || coalesce(nullif(trim(p_section), ''), '01') || ')'))
  on conflict (org_id, course, session, campus, section) do update set period = excluded.period, name = excluded.name
  returning id into cid;
  -- A new class gets the usual categories; the teacher can change them
  insert into grading_categories (class, name, weight) values (cid, 'Daily work', 40), (cid, 'Assessments', 60) on conflict do nothing;
  insert into record_classifications (table_name, record_id, series_number, trigger_dates, source, classified_by)
  values ('classes', cid::text, 'SD3325-02', '{}', 'default_map', me) on conflict do nothing;
  if p_teacher_email is not null then
    select id into t from people where lower(email) = lower(trim(p_teacher_email)) and active;
    if t is null then return jsonb_build_object('allowed', false, 'reason', format('No active staff member with the email %s.', p_teacher_email)); end if;
    insert into class_staff (class, person, role) values (cid, t, 'teacher') on conflict do nothing;
  end if;
  perform write_audit('learning.class.save', 'Allowed', format('%s %s %s', p_course_code, p_campus_key, p_section));
  return jsonb_build_object('allowed', true, 'id', cid);
end $$;

create or replace function enroll_student(p_class uuid, p_student_local_id text, p_starts date default current_date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare sid uuid;
begin
  if not _campus_learning(p_class, 'learning.schedule.manage') then
    return refuse('learning.enrollment.save', 'Only schedulers at this campus enroll students.', p_class::text);
  end if;
  select id into sid from students where local_id = p_student_local_id;
  if sid is null then return jsonb_build_object('allowed', false, 'reason', format('No student %s.', p_student_local_id)); end if;
  insert into class_enrollments (class, student, starts_on) values (p_class, sid, coalesce(p_starts, current_date))
  on conflict (org_id, class, student) do update set ends_on = null;
  perform _publish('learning.enrollment.added', jsonb_build_object('class', p_class, 'student', sid), null);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function drop_student(p_class uuid, p_student uuid, p_ends date default current_date) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _campus_learning(p_class, 'learning.schedule.manage') then
    return refuse('learning.enrollment.drop', 'Only schedulers at this campus change rosters.', p_class::text);
  end if;
  update class_enrollments set ends_on = coalesce(p_ends, current_date) where class = p_class and student = p_student;
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 7. The teacher's daily loop: assign, override, grade, release
-- ===========================================================================
-- Due date only: the district's default due time, in district time
create or replace function _due_at(p_date date) returns timestamptz language sql stable set search_path = public as $$
  select (p_date + coalesce(nullif((select value #>> '{}' from settings where key = 'lms_default_due_time'), ''), '16:00')::time)
         at time zone coalesce((select value #>> '{}' from settings where key = 'district_timezone'), 'America/Chicago')
$$;

create or replace function save_assignment(p_class uuid, p_title text, p_instructions text default null, p_category text default null,
  p_points numeric default null, p_due_at timestamptz default null, p_due_date date default null, p_standards uuid[] default '{}',
  p_publish boolean default false, p_publish_at timestamptz default null, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); cat uuid; aid uuid; due timestamptz;
begin
  if not _teaches(p_class) then return refuse('learning.assignment.save', 'Only the class''s teachers post its assignments.', p_class::text); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give the assignment a title.'); end if;
  if p_category is not null then
    select id into cat from grading_categories where class = p_class and name = p_category;
    if cat is null then return jsonb_build_object('allowed', false, 'reason', format('This class has no category %s.', p_category)); end if;
  end if;
  if exists (select 1 from unnest(coalesce(p_standards, '{}')) s where not exists (select 1 from standards x where x.id = s and x.active)) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose standards from the district''s list.');
  end if;
  due := coalesce(p_due_at, case when p_due_date is not null then _due_at(p_due_date) end);
  if p_id is null then
    insert into assignments (class, title, instructions, category, points, due_at, standards, status, publish_at, created_by)
    values (p_class, trim(p_title), p_instructions, cat, p_points, due, coalesce(p_standards, '{}'),
            case when p_publish then 'published' else 'draft' end, p_publish_at, me)
    returning id into aid;
  else
    update assignments set title = trim(p_title), instructions = p_instructions, category = cat, points = p_points, due_at = due,
      standards = coalesce(p_standards, '{}'), publish_at = p_publish_at, status = case when p_publish then 'published' else status end
     where id = p_id and class = p_class returning id into aid;
    if aid is null then return jsonb_build_object('allowed', false, 'reason', 'No such assignment in this class.'); end if;
  end if;
  if p_publish then perform _publish('learning.assignment.published', jsonb_build_object('assignment', aid, 'class', p_class, 'due_at', due), null); end if;
  return jsonb_build_object('allowed', true, 'id', aid, 'due_at', due);
end $$;

create or replace function publish_assignment(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments;
begin
  select * into a from assignments where id = p_id;
  if a.id is null or not _teaches(a.class) then return refuse('learning.assignment.publish', 'Only the class''s teachers publish its assignments.', p_id::text); end if;
  update assignments set status = 'published' where id = p_id;
  perform _publish('learning.assignment.published', jsonb_build_object('assignment', p_id, 'class', a.class, 'due_at', a.due_at), null);
  return jsonb_build_object('allowed', true);
end $$;

-- An accommodation or absence: a new due date or extra time for one student. No reason or plan detail is stored.
create or replace function set_override(p_assignment uuid, p_student uuid, p_due_at timestamptz default null, p_extra_minutes int default null,
  p_kind text default 'accommodation') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.override.set', 'Only the class''s teachers change due dates.', p_assignment::text); end if;
  if not _enrolled(a.class, p_student) then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.'); end if;
  if p_due_at is null and coalesce(p_extra_minutes, 0) = 0 then
    delete from assignment_overrides where assignment = p_assignment and student = p_student;
    return jsonb_build_object('allowed', true, 'removed', true);
  end if;
  insert into assignment_overrides (assignment, student, due_at, extra_minutes, kind, set_by)
  values (p_assignment, p_student, p_due_at, p_extra_minutes, coalesce(p_kind, 'accommodation'), current_person_id())
  on conflict (org_id, assignment, student) do update set due_at = excluded.due_at, extra_minutes = excluded.extra_minutes,
    kind = excluded.kind, set_by = excluded.set_by, set_at = now();
  return jsonb_build_object('allowed', true, 'due_at', _due_for(p_assignment, p_student));
end $$;

-- p_levels: {standard_id: level}. Each grade can carry evidence on the assignment's standards.
create or replace function grade_work(p_assignment uuid, p_student uuid, p_score numeric default null, p_feedback text default null,
  p_levels jsonb default '{}', p_excused boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; maxl int := coalesce((select (value #>> '{}')::int from settings where key = 'lms_mastery_levels'), 4); k text; v text; rel timestamptz;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.grade.save', 'Only the class''s teachers grade its work.', p_assignment::text); end if;
  if not exists (select 1 from class_enrollments where class = a.class and student = p_student) then
    return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.');
  end if;
  if p_score is not null and (p_score < 0 or (a.points is not null and p_score > a.points * 2)) then
    return jsonb_build_object('allowed', false, 'reason', format('Enter a score from 0 to %s.', a.points));
  end if;
  if p_score is not null and a.points is null then return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t scored. Give feedback or mastery levels.'); end if;
  for k, v in select key, value #>> '{}' from jsonb_each(coalesce(p_levels, '{}')) loop
    if not (k::uuid = any (a.standards)) then return jsonb_build_object('allowed', false, 'reason', 'Mastery levels go only on the assignment''s standards.'); end if;
    if v::numeric < 1 or v::numeric > maxl then return jsonb_build_object('allowed', false, 'reason', format('Mastery levels run from 1 to %s.', maxl)); end if;
  end loop;
  rel := case when (select value #>> '{}' from settings where key = 'lms_grade_release') = 'manual' then a.grades_released_at else now() end;
  insert into grades (assignment, student, score, excused, feedback, standard_levels, graded_by, graded_at, released_at)
  values (p_assignment, p_student, p_score, coalesce(p_excused, false), nullif(trim(p_feedback), ''), coalesce(p_levels, '{}'), current_person_id(), now(), rel)
  on conflict (org_id, assignment, student) do update set score = excluded.score, excused = excluded.excused, feedback = excluded.feedback,
    standard_levels = excluded.standard_levels, graded_by = excluded.graded_by, graded_at = now(),
    released_at = coalesce(grades.released_at, excluded.released_at);
  update submissions set state = 'returned', updated_at = now() where assignment = p_assignment and student = p_student and state = 'submitted';
  perform _publish('learning.grade.entered', jsonb_build_object('assignment', p_assignment, 'student', p_student, 'released', rel is not null), null);
  return jsonb_build_object('allowed', true, 'released', rel is not null);
end $$;

create or replace function release_grades(p_assignment uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; n int;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.grade.release', 'Only the class''s teachers release its grades.', p_assignment::text); end if;
  update assignments set grades_released_at = coalesce(grades_released_at, now()) where id = p_assignment;
  update grades set released_at = now() where assignment = p_assignment and released_at is null;
  get diagnostics n = row_count;
  perform _publish('learning.grades.released', jsonb_build_object('assignment', p_assignment, 'count', n), null);
  return jsonb_build_object('allowed', true, 'released', n);
end $$;

-- ===========================================================================
-- 8. The student's side: draft, submit, receipt, to-do
-- ===========================================================================
create or replace function save_draft(p_assignment uuid, p_body text default null, p_files jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id(); a assignments;
begin
  select * into a from assignments where id = p_assignment;
  if me is null or a.id is null or not _enrolled(a.class, me) or not _visible(a) then
    return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t open to you.');
  end if;
  if a.status = 'closed' then return jsonb_build_object('allowed', false, 'reason', 'This assignment is closed.'); end if;
  insert into submissions (assignment, student, body, files) values (p_assignment, me, p_body, coalesce(p_files, '[]'))
  on conflict (org_id, assignment, student) do update set body = coalesce(excluded.body, submissions.body),
    files = coalesce(p_files, submissions.files), updated_at = now()
    where submissions.state <> 'submitted';
  return jsonb_build_object('allowed', true, 'saved_at', now());
end $$;

create or replace function submit_work(p_assignment uuid, p_body text default null, p_files jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id(); a assignments; s submissions; due timestamptz; is_late boolean; rc text; f jsonb;
begin
  select * into a from assignments where id = p_assignment;
  if me is null or a.id is null or not _enrolled(a.class, me) or not _visible(a) then
    return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t open to you.');
  end if;
  if a.status = 'closed' then return jsonb_build_object('allowed', false, 'reason', 'This assignment is closed.'); end if;
  for f in select * from jsonb_array_elements(coalesce(p_files, '[]')) loop
    if coalesce(f ->> 'sha256', '') !~ '^[0-9a-f]{64}$' then return jsonb_build_object('allowed', false, 'reason', 'A file didn''t finish uploading. Attach it again.'); end if;
  end loop;
  due := _due_for(p_assignment, me);
  is_late := due is not null and now() > due;
  if is_late and not a.late_allowed then return jsonb_build_object('allowed', false, 'reason', 'The due date has passed and this assignment doesn''t take late work. Talk to your teacher.'); end if;
  insert into submissions (assignment, student, body, files) values (p_assignment, me, p_body, coalesce(p_files, '[]'))
  on conflict (org_id, assignment, student) do update set body = coalesce(excluded.body, submissions.body), files = coalesce(p_files, submissions.files)
  returning * into s;
  if coalesce(trim(s.body), '') = '' and jsonb_array_length(s.files) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'Add your work or attach a file before turning it in.');
  end if;
  rc := encode(sha256(convert_to(s.id::text || coalesce(s.body, '') || s.files::text || now()::text, 'UTF8')), 'hex');
  update submissions set state = 'submitted', submitted_at = now(), late = is_late, attempt = attempt + 1, receipt = rc, updated_at = now() where id = s.id;
  perform _publish('learning.work.submitted', jsonb_build_object('assignment', p_assignment, 'student', me, 'late', is_late), null);
  return jsonb_build_object('allowed', true, 'submitted_at', now(), 'late', is_late, 'receipt', left(rc, 12),
    'files', (select coalesce(jsonb_agg(x ->> 'name'), '[]') from jsonb_array_elements(coalesce(p_files, s.files)) x));
end $$;

create or replace function unsubmit_work(p_assignment uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id();
begin
  if exists (select 1 from grades where assignment = p_assignment and student = me) then
    return jsonb_build_object('allowed', false, 'reason', 'Your teacher has already graded this.');
  end if;
  update submissions set state = 'draft', updated_at = now() where assignment = p_assignment and student = me and state = 'submitted';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Nothing to take back.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- One to-do list across every class, the same layout everywhere (the student's home screen)
create or replace function _student_work(p_student uuid, p_released_only boolean) returns table (assignment uuid, class uuid, class_name text, title text,
  due_at timestamptz, state text, points numeric, score numeric, feedback text, graded_at timestamptz, category text)
language sql stable security definer set search_path = public as $$
  select a.id, c.id, c.name, a.title, _due_for(a.id, p_student),
         case when p_released_only and _work_state(a.id, p_student) = 'graded' and not _grade_released(a.id, p_student)
              then case when exists (select 1 from submissions x where x.assignment = a.id and x.student = p_student and x.late) then 'submitted_late' else 'submitted' end
              else _work_state(a.id, p_student) end, a.points,
         case when not p_released_only or _grade_released(a.id, p_student) then g.score end,
         case when not p_released_only or _grade_released(a.id, p_student) then g.feedback end,
         case when not p_released_only or _grade_released(a.id, p_student) then g.graded_at end,
         gc.name
    from class_enrollments e join classes c on c.id = e.class and c.status = 'active'
    join assignments a on a.class = c.id and _visible(a)
    left join grades g on g.assignment = a.id and g.student = p_student
    left join grading_categories gc on gc.id = a.category
   where e.student = p_student and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)
$$;

create or replace function my_todo() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_student_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your student account.'); end if;
  return jsonb_build_object('allowed', true,
    'todo', coalesce((select jsonb_agg(to_jsonb(w) order by w.due_at nulls last) from _student_work(me, true) w
                       where w.state in ('not_started', 'draft', 'missing', 'returned')), '[]'),
    'done', coalesce((select jsonb_agg(to_jsonb(w) order by w.due_at desc nulls last) from _student_work(me, true) w
                       where w.state in ('submitted', 'submitted_late', 'graded', 'excused')), '[]'));
end $$;

-- ===========================================================================
-- 9. The gradebook: traditional average and mastery, from the same evidence
-- ===========================================================================
-- A student's average in a class: category weights over released (or all, for teachers) grades
create or replace function _class_average(p_class uuid, p_student uuid, p_released_only boolean) returns numeric
language sql stable security definer set search_path = public as $$
  with zero as (select coalesce((select (value #>> '{}')::boolean from settings where key = 'lms_missing_as_zero'), false) z),
  items as (
    select gc.id cat, gc.weight, a.points,
           case when g.excused then null
                when g.score is not null and (not p_released_only or _grade_released(a.id, p_student)) then g.score
                when (select z from zero) and _work_state(a.id, p_student) = 'missing' then 0 end as earned
      from assignments a join grading_categories gc on gc.id = a.category
      left join grades g on g.assignment = a.id and g.student = p_student
     where a.class = p_class and _visible(a) and a.points > 0),
  cats as (select cat, max(weight) w, sum(earned) e, sum(points) filter (where earned is not null) p from items group by cat)
  select round(sum(w * e / p) / nullif(sum(w), 0) * 100, 1) from cats where p > 0
$$;

-- Mastery of each standard, by the district's method, on the mastery scale
create or replace function _mastery(p_class uuid, p_student uuid, p_released_only boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  with ev as (
    select k::uuid std, (v #>> '{}')::numeric lvl, coalesce(a.due_at, g.graded_at) at
      from grades g join assignments a on a.id = g.assignment, jsonb_each(g.standard_levels) x(k, v)
     where a.class = p_class and g.student = p_student and not g.excused
       and (not p_released_only or _grade_released(a.id, p_student))),
  ranked as (select ev.*, row_number() over (partition by std order by at desc) rn, count(*) over (partition by std) n from ev),
  m as (select std, case coalesce((select value #>> '{}' from settings where key = 'lms_mastery_method'), 'most_recent')
                      when 'highest' then max(lvl)
                      when 'mean' then round(avg(lvl), 2)
                      when 'decaying_average' then round(sum(lvl * power(0.65, rn - 1)) / sum(power(0.65, rn - 1)), 2)
                      else max(lvl) filter (where rn = 1) end level, max(n) evidence
          from ranked group by std)
  select coalesce(jsonb_agg(jsonb_build_object('standard', m.std, 'code', s.code, 'statement', s.statement, 'level', m.level, 'evidence', m.evidence)
                  order by s.code), '[]')
    from m join standards s on s.id = m.std
$$;

-- The teacher's (or campus leader's) gradebook for one class
create or replace function class_gradebook(p_class uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c classes; viewer text;
begin
  select * into c from classes where id = p_class;
  if c.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such class.'); end if;
  if _teaches(p_class) then viewer := 'teacher';
  elsif _campus_learning(p_class, 'learning.campus.view') then viewer := 'campus';
  else return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers and its campus leaders see this gradebook.');
  end if;
  if viewer = 'campus' then perform write_audit('learning.gradebook.view', 'Allowed', format('class %s (campus walkthrough)', p_class)); end if;
  return jsonb_build_object('allowed', true, 'viewer', viewer, 'class', jsonb_build_object('id', c.id, 'name', c.name, 'period', c.period,
      'course', (select title from courses where id = c.course), 'campus', (select name from records where id = c.campus)),
    'passing', coalesce((select (value #>> '{}')::numeric from settings where key = 'lms_passing_average'), 70),
    'categories', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'weight', weight) order by name), '[]') from grading_categories where class = p_class),
    'assignments', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'title', a.title, 'points', a.points, 'due_at', a.due_at, 'status', a.status,
        'category', (select name from grading_categories where id = a.category), 'standards', to_jsonb(a.standards),
        'released', a.grades_released_at is not null) order by a.due_at nulls last, a.created_at), '[]') from assignments a where a.class = p_class),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'local_id', s.local_id,
        'average', _class_average(p_class, s.id, false),
        'missing', (select count(*) from assignments a where a.class = p_class and _visible(a) and _work_state(a.id, s.id) = 'missing'),
        'work', (select coalesce(jsonb_object_agg(a.id, jsonb_build_object('state', _work_state(a.id, s.id), 'score', g.score, 'excused', g.excused,
                   'late', sb.late, 'override', o.id is not null)), '{}')
                   from assignments a left join grades g on g.assignment = a.id and g.student = s.id
                   left join submissions sb on sb.assignment = a.id and sb.student = s.id
                   left join assignment_overrides o on o.assignment = a.id and o.student = s.id
                  where a.class = p_class),
        'mastery', _mastery(p_class, s.id, false)) order by s.last_name, s.first_name), '[]')
       from class_enrollments e join students s on s.id = e.student
      where e.class = p_class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)));
end $$;

create or replace function my_classes() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  return jsonb_build_object('allowed', true,
    'teaching', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'period', c.period, 'campus', (select name from records where id = c.campus),
        'students', (select count(*) from class_enrollments e where e.class = c.id and (e.ends_on is null or e.ends_on >= current_date)),
        'to_grade', (select count(*) from submissions sb join assignments a on a.id = sb.assignment
                      where a.class = c.id and sb.state = 'submitted' and not exists (select 1 from grades g where g.assignment = a.id and g.student = sb.student)))
        order by c.period nulls last, c.name), '[]')
       from classes c where c.status = 'active' and _teaches(c.id, me)),
    'campus', case when has_capability(me, 'learning.campus.view') then (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'period', c.period,
        'campus', (select name from records where id = c.campus),
        'teacher', (select string_agg(p.full_name, ', ') from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher'))
        order by c.name), '[]') from classes c where c.status = 'active' and c.campus = any (campus_scope(me))) end);
end $$;

-- ===========================================================================
-- 10. Families: grades through the permission engine (0073)
-- ===========================================================================
-- portal_view decides and logs; this returns only released grades, with "last updated" and missing shown apart.
create or replace function family_grades(p_student uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  v := portal_view(p_student, 'grades');
  if not (v ->> 'allowed')::boolean then return v; end if;
  return jsonb_build_object('allowed', true, 'passing', coalesce((select (value #>> '{}')::numeric from settings where key = 'lms_passing_average'), 70),
    'classes', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'period', c.period,
        'teacher', (select string_agg(p.full_name, ', ') from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher'),
        'average', _class_average(c.id, p_student, true),
        'updated', (select max(g.graded_at) from grades g join assignments a on a.id = g.assignment where a.class = c.id and g.student = p_student and _grade_released(a.id, p_student)),
        'work', (select coalesce(jsonb_agg(to_jsonb(w) order by w.due_at desc nulls last), '[]') from _student_work(p_student, true) w where w.class = c.id),
        'mastery', _mastery(c.id, p_student, true)) order by c.period nulls last, c.name), '[]')
       from class_enrollments e join classes c on c.id = e.class
      where e.student = p_student and c.status = 'active' and (e.ends_on is null or e.ends_on >= current_date)));
end $$;

-- ===========================================================================
-- 11. Reading the tables directly (writes go only through the functions above)
-- ===========================================================================
create policy sessions_read on academic_sessions for select to authenticated using (true);
create policy courses_read on courses for select to authenticated using (true);
create policy standards_read on standards for select to authenticated using (true);
create policy classes_read on classes for select to authenticated using (
  _teaches(id) or _campus_learning(id, 'learning.campus.view') or _campus_learning(id, 'learning.schedule.manage') or _enrolled(id, current_student_id()));
create policy class_staff_read on class_staff for select to authenticated using (
  person = current_person_id() or _teaches(class) or _campus_learning(class, 'learning.campus.view') or _campus_learning(class, 'learning.schedule.manage')
  or _enrolled(class, current_student_id()));
create policy enrollments_read on class_enrollments for select to authenticated using (
  _teaches(class) or _campus_learning(class, 'learning.campus.view') or _campus_learning(class, 'learning.schedule.manage') or student = current_student_id());
create policy categories_read on grading_categories for select to authenticated using (
  _teaches(class) or _campus_learning(class, 'learning.campus.view') or _enrolled(class, current_student_id()));
create policy assignments_read on assignments for select to authenticated using (
  _teaches(class) or _campus_learning(class, 'learning.campus.view') or (_enrolled(class, current_student_id()) and _visible(assignments)));
create policy overrides_read on assignment_overrides for select to authenticated using (
  exists (select 1 from assignments a where a.id = assignment and _teaches(a.class)) or student = current_student_id());
create policy submissions_read on submissions for select to authenticated using (
  student = current_student_id() or exists (select 1 from assignments a where a.id = assignment and (_teaches(a.class) or _campus_learning(a.class, 'learning.campus.view'))));
create policy grades_read on grades for select to authenticated using (
  (student = current_student_id() and released_at is not null and released_at <= now())
  or exists (select 1 from assignments a where a.id = assignment and (_teaches(a.class) or _campus_learning(a.class, 'learning.campus.view'))));
create policy grade_history_read on grade_history for select to authenticated using (
  exists (select 1 from assignments a where a.id = assignment and (_teaches(a.class) or _campus_learning(a.class, 'learning.campus.view'))));

revoke insert, update, delete, truncate on academic_sessions, courses, classes, class_staff, class_enrollments, standards, grading_categories,
  assignments, assignment_overrides, submissions, grades, grade_history from authenticated, anon;
grant select on academic_sessions, courses, classes, class_staff, class_enrollments, standards, grading_categories,
  assignments, assignment_overrides, submissions, grades, grade_history to authenticated;

-- ===========================================================================
-- 12. Bulk loading (the district's catalog, calendar, schedule and rosters)
-- ===========================================================================
create or replace function _enroll_by_keys(p_course text, p_campus text, p_session text, p_section text, p_student text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare cid uuid;
begin
  select c.id into cid from classes c join courses co on co.id = c.course join records r on r.id = c.campus join academic_sessions s on s.id = c.session
   where co.code = p_course and r.key = p_campus and s.name = p_session and c.section = coalesce(nullif(p_section, ''), '01');
  if cid is null then return jsonb_build_object('allowed', false, 'reason', format('No class %s section %s at %s in %s. Load classes first.', p_course, p_section, p_campus, p_session)); end if;
  return enroll_student(cid, p_student);
end $$;

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('''courses''' in d) = 0 then
    d := replace(d, $x$when 'students' then$x$, $x$when 'courses' then
      perform _ok(save_course(_cell(r,'course_code'), _cell(r,'title'), _cell(r,'subject'),
        string_to_array(replace(coalesce(_cell(r,'grade_levels'), ''), ' ', ''), ','), _cell(r,'credit')::numeric));
      return 'Saved course ' || _cell(r,'course_code');
    when 'standards' then
      perform _ok(save_standard(_cell(r,'framework'), _cell(r,'code'), _cell(r,'statement'), _cell(r,'subject'), _cell(r,'grade'),
        _cell(r,'case_id'), _cell(r,'source_url')));
      return 'Saved standard ' || _cell(r,'code');
    when 'academic_sessions' then
      perform _ok(save_session(_cell(r,'name'), _cell(r,'kind'), _cell(r,'starts_on')::date, _cell(r,'ends_on')::date, _cell(r,'parent')));
      return 'Saved term ' || _cell(r,'name');
    when 'classes' then
      perform _ok(save_class(_cell(r,'course_code'), _cell(r,'campus_key'), _cell(r,'term'), _cell(r,'section'), _cell(r,'period'),
        _cell(r,'teacher_email'), _cell(r,'name')));
      return 'Saved class ' || _cell(r,'course_code') || '-' || coalesce(_cell(r,'section'), '01');
    when 'enrollments' then
      perform _ok(_enroll_by_keys(_cell(r,'course_code'), _cell(r,'campus_key'), _cell(r,'term'), _cell(r,'section'), _cell(r,'student_id')));
      return 'Enrolled ' || _cell(r,'student_id');
    when 'students' then$x$);
    execute d;
  end if;
end $$;

-- Generated from scripts/import_spec.py (scripts/build_templates.py)
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('courses', 'Courses', 'The district''s course catalog. Loads again safely: the same course number updates in place.', 'Curriculum and Instruction', '[{"name": "course_code", "required": true, "type": "text", "help": "The district''s course number.", "example": "MATH7"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Math, Grade 7"}, {"name": "subject", "required": false, "type": "text", "help": "", "example": "Mathematics"}, {"name": "grade_levels", "required": false, "type": "comma-separated", "help": "", "example": "7"}, {"name": "credit", "required": false, "type": "number", "help": "High school credit, if any.", "example": ""}]'::jsonb, 29),
  ('standards', 'Standards', 'Standards teachers align work to (TEKS and others). Use the official text and, when the source publishes one, the CASE identifier.', 'Curriculum and Instruction', '[{"name": "framework", "required": false, "type": "text", "help": "Defaults to TEKS.", "example": "TEKS"}, {"name": "code", "required": true, "type": "text", "help": "The standard''s number in its framework.", "example": "7.3(A)"}, {"name": "statement", "required": true, "type": "text", "help": "The official text.", "example": ""}, {"name": "subject", "required": false, "type": "text", "help": "", "example": "Mathematics"}, {"name": "grade", "required": false, "type": "text", "help": "", "example": "7"}, {"name": "case_id", "required": false, "type": "text", "help": "CASE identifier (1EdTech), when published.", "example": ""}, {"name": "source_url", "required": false, "type": "URL", "help": "Where the official text is published.", "example": ""}]'::jsonb, 30),
  ('academic_sessions', 'School year and grading periods', 'The school year, its semesters and its grading periods.', 'Curriculum and Instruction or campus schedulers', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "Six weeks 1"}, {"name": "kind", "required": true, "type": "school_year | semester | term | grading_period", "help": "", "example": "grading_period"}, {"name": "starts_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-08-12"}, {"name": "ends_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-09-25"}, {"name": "parent", "required": false, "type": "text", "help": "The name of the school year or semester it belongs to.", "example": "2026-27"}]'::jsonb, 31),
  ('classes', 'Classes', 'Class sections at a campus, from the master schedule. Load courses and the school year first.', 'Campus schedulers', '[{"name": "course_code", "required": true, "type": "text", "help": "", "example": "MATH7"}, {"name": "campus_key", "required": true, "type": "location key", "help": "", "example": "LMS"}, {"name": "term", "required": true, "type": "text", "help": "The school year or semester name.", "example": "2026-27"}, {"name": "section", "required": false, "type": "text", "help": "Defaults to 01.", "example": "03"}, {"name": "period", "required": false, "type": "text", "help": "", "example": "3"}, {"name": "teacher_email", "required": false, "type": "email", "help": "The teacher of record.", "example": "teacher@district.example"}, {"name": "name", "required": false, "type": "text", "help": "Defaults to the course title and section.", "example": ""}]'::jsonb, 32),
  ('enrollments', 'Class rosters', 'Which students are in which class. Load students and classes first.', 'Campus schedulers', '[{"name": "student_id", "required": true, "type": "text", "help": "", "example": "S-104422"}, {"name": "course_code", "required": true, "type": "text", "help": "", "example": "MATH7"}, {"name": "campus_key", "required": true, "type": "location key", "help": "", "example": "LMS"}, {"name": "term", "required": true, "type": "text", "help": "", "example": "2026-27"}, {"name": "section", "required": false, "type": "text", "help": "Defaults to 01.", "example": "03"}]'::jsonb, 33)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

revoke all on function _learning_setup(uuid), _learning_on_stack(), _teaches(uuid, uuid), _campus_learning(uuid, text), _enrolled(uuid, uuid),
  _due_for(uuid, uuid), _work_state(uuid, uuid), _grade_released(uuid, uuid), _student_work(uuid, boolean), _class_average(uuid, uuid, boolean),
  _mastery(uuid, uuid, boolean), _due_at(date), _visible(assignments), _grade_history(), _grade_history_locked(), _enroll_by_keys(text, text, text, text, text)
  from public, anon, authenticated;
-- The read policies call these yes/no checks
grant execute on function _teaches(uuid, uuid), _campus_learning(uuid, text), _enrolled(uuid, uuid), _visible(assignments), current_student_id() to authenticated;

select _hand_functions_to_app();
