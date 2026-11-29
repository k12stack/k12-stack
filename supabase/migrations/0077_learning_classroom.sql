-- Teaching and Learning Stack, phase 2: speaking Texas, fair grades, grading on time, the student portal, and live.
--
-- Texas law this follows (verified):
--   TEC §28.0216: a district grading policy must require a teacher to assign a grade that reflects the student's
--     relative mastery, may not require a minimum grade without regard to quality of work, and may allow a student a
--     reasonable opportunity to make up or redo failed work.
--   TEC §33.081(c): a grade below the equivalent of 70 on a scale of 100 in an academic class (other than a course
--     under (d-1)) at the end of a grade evaluation period suspends extracurricular participation for at least three
--     school weeks ("no pass, no play").
--   TEKS are adopted as 19 TAC chapters (e.g. Ch. 111 Mathematics), each course a section (e.g. §111.27) whose
--     subsection (b) holds knowledge and skills statements, numbered, with lettered student expectations; TEA
--     publishes breakouts that split student expectations into parts.
-- District practice (not state law): how soon grades must be entered. Texas sets no statewide deadline.
--
-- The rule the owner asked for: work a teacher hasn't graded yet NEVER counts against a student. It never shows as a
-- zero and never enters an average. Only a score the teacher enters counts, plus, if the district chooses, missing work.

-- ===========================================================================
-- 1. TEKS structure on standards
-- ===========================================================================
alter table standards add column if not exists tac_section text;          -- '§111.27'
alter table standards add column if not exists knowledge_skill text;      -- '(3)'
alter table standards add column if not exists student_expectation text;  -- '(A)'
alter table standards add column if not exists breakout text;             -- '(i)', from TEA's breakout documents
alter table standards add column if not exists standard_type text not null default 'student_expectation'
  check (standard_type in ('knowledge_skill', 'student_expectation', 'breakout', 'process', 'elps', 'other'));
alter table standards add column if not exists staar_designation text check (staar_designation in ('readiness', 'supporting'));
alter table standards add column if not exists course_title text;          -- 'Grade 7' / 'Algebra I'

drop function if exists save_standard(text, text, text, text, text, text, text);
create or replace function save_standard(p_framework text, p_code text, p_statement text, p_subject text default null, p_grade text default null,
  p_case_id text default null, p_source_url text default null, p_tac_section text default null, p_knowledge_skill text default null,
  p_student_expectation text default null, p_breakout text default null, p_type text default null, p_staar text default null,
  p_course_title text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare sid uuid;
begin
  if not has_capability(current_person_id(), 'learning.content.manage') then
    return refuse('learning.standard.save', 'Curriculum and Instruction manages standards.', p_code);
  end if;
  if coalesce(trim(p_code), '') = '' or coalesce(trim(p_statement), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'A standard needs a code and its official text.'); end if;
  if p_type is not null and p_type not in ('knowledge_skill', 'student_expectation', 'breakout', 'process', 'elps', 'other') then
    return jsonb_build_object('allowed', false, 'reason', 'Type must be knowledge_skill, student_expectation, breakout, process, elps or other.');
  end if;
  if p_staar is not null and p_staar not in ('readiness', 'supporting') then
    return jsonb_build_object('allowed', false, 'reason', 'STAAR designation must be readiness or supporting (from TEA''s assessed curriculum).');
  end if;
  insert into standards (framework, code, statement, subject, grade, case_id, source_url, tac_section, knowledge_skill, student_expectation, breakout,
                         standard_type, staar_designation, course_title)
  values (coalesce(nullif(trim(p_framework), ''), 'TEKS'), trim(p_code), trim(p_statement), p_subject, p_grade, p_case_id, p_source_url,
          p_tac_section, p_knowledge_skill, p_student_expectation, p_breakout, coalesce(p_type, 'student_expectation'), p_staar, p_course_title)
  on conflict (org_id, framework, code) do update set statement = excluded.statement, subject = excluded.subject, grade = excluded.grade,
    case_id = excluded.case_id, source_url = excluded.source_url, tac_section = excluded.tac_section, knowledge_skill = excluded.knowledge_skill,
    student_expectation = excluded.student_expectation, breakout = excluded.breakout, standard_type = excluded.standard_type,
    staar_designation = excluded.staar_designation, course_title = excluded.course_title
  returning id into sid;
  return jsonb_build_object('allowed', true, 'id', sid);
end $$;

-- ===========================================================================
-- 2. Fair grades: how work is turned in, and teacher-confirmed missing
-- ===========================================================================
-- online: turned in here, so "missing" can be known automatically. in_class or none: collected on paper or done in
-- class, so nothing is ever missing automatically; until the teacher grades it, it is "Not graded yet".
alter table assignments add column if not exists submission_type text not null default 'online' check (submission_type in ('online', 'in_class', 'none'));
alter table grades add column if not exists missing boolean not null default false;   -- marked missing by the teacher

create or replace function _work_state(p_assignment uuid, p_student uuid) returns text language sql stable security definer set search_path = public as $$
  select case when g.excused then 'excused'
              when g.score is not null or g.standard_levels <> '{}' or g.feedback is not null then 'graded'
              when g.missing then 'missing'
              when s.state = 'submitted' and s.late then 'submitted_late'
              when s.state = 'submitted' then 'submitted'
              when s.state = 'returned' then 'returned'
              when _due_for(a.id, p_student) < now() and a.submission_type = 'online' then 'missing'
              when _due_for(a.id, p_student) < now() then 'not_graded'
              when s.state = 'draft' then 'draft'
              else 'not_started' end
    from assignments a left join submissions s on s.assignment = a.id and s.student = p_student
      left join grades g on g.assignment = a.id and g.student = p_student
   where a.id = p_assignment
$$;

-- The average counts ONLY scores a teacher entered (plus missing work, if the district counts it as zero).
-- Not graded, submitted-not-graded and excused work never count.
create or replace function _class_average(p_class uuid, p_student uuid, p_released_only boolean) returns numeric
language sql stable security definer set search_path = public as $$
  with zero as (select coalesce((select (value #>> '{}')::boolean from settings where key = 'lms_missing_as_zero'), false) z),
  items as (
    select gc.id cat, gc.weight, a.points,
           case when g.excused then null
                when g.score is not null and (not p_released_only or _grade_released(a.id, p_student)) then g.score
                when (select z from zero) and _work_state(a.id, p_student) = 'missing' then 0
                else null end as earned
      from assignments a join grading_categories gc on gc.id = a.category
      left join grades g on g.assignment = a.id and g.student = p_student
     where a.class = p_class and _visible(a) and a.points > 0),
  cats as (select cat, max(weight) w, sum(earned) e, sum(points) filter (where earned is not null) p from items group by cat)
  select round(sum(w * e / p) / nullif(sum(w), 0) * 100, 1) from cats where p > 0
$$;

drop function if exists grade_work(uuid, uuid, numeric, text, jsonb, boolean);
create or replace function grade_work(p_assignment uuid, p_student uuid, p_score numeric default null, p_feedback text default null,
  p_levels jsonb default '{}', p_excused boolean default false, p_missing boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; maxl int := coalesce((select (value #>> '{}')::int from settings where key = 'lms_mastery_levels'), 4); k text; v text; rel timestamptz;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.grade.save', 'Only the class''s teachers grade its work.', p_assignment::text); end if;
  if not exists (select 1 from class_enrollments where class = a.class and student = p_student) then
    return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.');
  end if;
  if coalesce(p_missing, false) and (p_score is not null or coalesce(p_excused, false)) then
    return jsonb_build_object('allowed', false, 'reason', 'Work is missing, scored or excused: choose one.');
  end if;
  if p_score is not null and (p_score < 0 or (a.points is not null and p_score > a.points * 2)) then
    return jsonb_build_object('allowed', false, 'reason', format('Enter a score from 0 to %s.', a.points));
  end if;
  if p_score is not null and a.points is null then return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t scored. Give feedback or mastery levels.'); end if;
  for k, v in select key, value #>> '{}' from jsonb_each(coalesce(p_levels, '{}')) loop
    if not (k::uuid = any (a.standards)) then return jsonb_build_object('allowed', false, 'reason', 'Mastery levels go only on the assignment''s TEKS.'); end if;
    if v::numeric < 1 or v::numeric > maxl then return jsonb_build_object('allowed', false, 'reason', format('Mastery levels run from 1 to %s.', maxl)); end if;
  end loop;
  rel := case when (select value #>> '{}' from settings where key = 'lms_grade_release') = 'manual' then a.grades_released_at else now() end;
  insert into grades (assignment, student, score, excused, missing, feedback, standard_levels, graded_by, graded_at, released_at)
  values (p_assignment, p_student, p_score, coalesce(p_excused, false), coalesce(p_missing, false), nullif(trim(p_feedback), ''), coalesce(p_levels, '{}'),
          current_person_id(), now(), rel)
  on conflict (org_id, assignment, student) do update set score = excluded.score, excused = excluded.excused, missing = excluded.missing,
    feedback = excluded.feedback, standard_levels = excluded.standard_levels, graded_by = excluded.graded_by, graded_at = now(),
    released_at = coalesce(grades.released_at, excluded.released_at);
  update submissions set state = 'returned', updated_at = now() where assignment = p_assignment and student = p_student and state = 'submitted';
  perform _publish('learning.grade.entered', jsonb_build_object('assignment', p_assignment, 'student', p_student, 'released', rel is not null), null);
  return jsonb_build_object('allowed', true, 'released', rel is not null);
end $$;

-- save_assignment gains how work is turned in
drop function if exists save_assignment(uuid, text, text, text, numeric, timestamptz, date, uuid[], boolean, timestamptz, uuid);
create or replace function save_assignment(p_class uuid, p_title text, p_instructions text default null, p_category text default null,
  p_points numeric default null, p_due_at timestamptz default null, p_due_date date default null, p_standards uuid[] default '{}',
  p_publish boolean default false, p_publish_at timestamptz default null, p_id uuid default null, p_submission_type text default 'online') returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); cat uuid; aid uuid; due timestamptz;
begin
  if not _teaches(p_class) then return refuse('learning.assignment.save', 'Only the class''s teachers post its assignments.', p_class::text); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give the assignment a title.'); end if;
  if coalesce(p_submission_type, 'online') not in ('online', 'in_class', 'none') then
    return jsonb_build_object('allowed', false, 'reason', 'Turned in: online, in class (paper) or nothing to turn in.');
  end if;
  if p_category is not null then
    select id into cat from grading_categories where class = p_class and name = p_category;
    if cat is null then return jsonb_build_object('allowed', false, 'reason', format('This class has no category %s.', p_category)); end if;
  end if;
  if exists (select 1 from unnest(coalesce(p_standards, '{}')) s where not exists (select 1 from standards x where x.id = s and x.active)) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose TEKS from the district''s list.');
  end if;
  due := coalesce(p_due_at, case when p_due_date is not null then _due_at(p_due_date) end);
  if p_id is null then
    insert into assignments (class, title, instructions, category, points, due_at, standards, status, publish_at, created_by, submission_type)
    values (p_class, trim(p_title), p_instructions, cat, p_points, due, coalesce(p_standards, '{}'),
            case when p_publish then 'published' else 'draft' end, p_publish_at, me, coalesce(p_submission_type, 'online'))
    returning id into aid;
  else
    update assignments set title = trim(p_title), instructions = p_instructions, category = cat, points = p_points, due_at = due,
      standards = coalesce(p_standards, '{}'), publish_at = p_publish_at, submission_type = coalesce(p_submission_type, submission_type),
      status = case when p_publish then 'published' else status end
     where id = p_id and class = p_class returning id into aid;
    if aid is null then return jsonb_build_object('allowed', false, 'reason', 'No such assignment in this class.'); end if;
  end if;
  if p_publish then perform _publish('learning.assignment.published', jsonb_build_object('assignment', aid, 'class', p_class, 'due_at', due), null); end if;
  return jsonb_build_object('allowed', true, 'id', aid, 'due_at', due);
end $$;

-- ===========================================================================
-- 3. Grading on time (district practice; default one week)
-- ===========================================================================
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'lms_grading_window_days', '7', 'District practice. Texas sets no statewide deadline for entering grades; districts set it in their grading procedures.',
       'Teaching and Learning', 'Days to enter grades', 'After this many days past the due date (or after work is turned in, if later), ungraded work is a high alert for the teacher and the principal. Ungraded work never counts against the student.',
       'number', 'department:curriculum_instruction', 1, 30
  from organizations o on conflict do nothing;

-- When grading is due for one student's work: the due date, or when it was turned in if that was later
create or replace function _grading_due(p_assignment uuid, p_student uuid) returns timestamptz language sql stable security definer set search_path = public as $$
  select greatest(_due_for(p_assignment, p_student), (select submitted_at from submissions where assignment = p_assignment and student = p_student and state = 'submitted'))
$$;
create or replace function _grading_window() returns int language sql stable set search_path = public as $$
  select coalesce((select (value #>> '{}')::int from settings where key = 'lms_grading_window_days'), 7)
$$;

-- Every student's work still waiting for a grade, with how long it has waited
create or replace function _grading_backlog(p_classes uuid[]) returns table (class uuid, assignment uuid, title text, student uuid, state text,
  waiting_since timestamptz, days_waiting int, overdue boolean)
language sql stable security definer set search_path = public as $$
  select a.class, a.id, a.title, e.student, _work_state(a.id, e.student), _grading_due(a.id, e.student),
         greatest(0, (current_date - _grading_due(a.id, e.student)::date))::int,
         now() > _grading_due(a.id, e.student) + make_interval(days => _grading_window())
    from assignments a join class_enrollments e on e.class = a.class and (e.ends_on is null or e.ends_on >= current_date)
   where a.class = any (p_classes) and _visible(a) and a.points is not null
     and _work_state(a.id, e.student) in ('submitted', 'submitted_late', 'not_graded')
$$;

-- The teacher's own alerts: what is past the grading window (high) and what is close (due soon)
create or replace function my_grading_alerts() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); mine uuid[];
begin
  mine := array(select c.id from classes c where c.status = 'active' and _teaches(c.id, me));
  return jsonb_build_object('allowed', true, 'window_days', _grading_window(),
    'basis', 'District practice: grades entered within the district''s window. Ungraded work never counts against students (TEC §28.0216: grades reflect mastery).',
    'items', coalesce((select jsonb_agg(x order by x ->> 'severity', (x ->> 'oldest_days')::int desc) from (
      select jsonb_build_object('class', b.class, 'class_name', (select name from classes where id = b.class), 'assignment', b.assignment, 'title', b.title,
        'students', count(*), 'oldest_days', max(b.days_waiting),
        'severity', case when bool_or(b.overdue) then 'high' when max(b.days_waiting) >= _grading_window() - 2 then 'soon' else 'ok' end) x
        from _grading_backlog(mine) b group by b.class, b.assignment, b.title) y where x ->> 'severity' <> 'ok'), '[]'));
end $$;

-- The principal's view: grading timeliness by teacher, each count opening the work behind it
create or replace function campus_grading_timeliness(p_campus_key text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[]; cls uuid[];
begin
  if not has_capability(me, 'learning.campus.view') then
    return jsonb_build_object('allowed', false, 'reason', 'Campus leaders see grading timeliness for their campuses.');
  end if;
  scope := campus_scope(me);
  if p_campus_key is not null then scope := array(select id from records where kind = 'location' and key = p_campus_key and id = any (scope)); end if;
  cls := array(select id from classes where status = 'active' and campus = any (scope));
  perform write_audit('learning.campus.timeliness', 'Allowed', coalesce(p_campus_key, 'all my campuses'));
  return jsonb_build_object('allowed', true, 'window_days', _grading_window(),
    'teachers', coalesce((select jsonb_agg(t order by (t ->> 'overdue_items')::int desc, t ->> 'teacher') from (
      select jsonb_build_object('teacher', p.full_name, 'person', p.id,
        'classes', count(distinct c.id),
        'overdue_items', count(distinct b.assignment) filter (where b.overdue),
        'overdue_students', count(*) filter (where b.overdue),
        'oldest_days', max(b.days_waiting) filter (where b.overdue),
        'items', coalesce(jsonb_agg(distinct jsonb_build_object('class_name', c.name, 'title', b.title, 'assignment', b.assignment, 'class', c.id,
                   'days', b.days_waiting)) filter (where b.overdue), '[]')) t
        from classes c join class_staff s on s.class = c.id and s.role = 'teacher' join people p on p.id = s.person
        left join _grading_backlog(cls) b on b.class = c.id
       where c.id = any (cls) group by p.id, p.full_name) z), '[]'));
end $$;

-- Daily: one reminder email per teacher with overdue grading (at most once a day), and an event
create table grading_reminders (
  id      uuid primary key default gen_random_uuid(),
  person  uuid not null references people(id),
  sent_on date not null default current_date,
  items   int not null,
  email   uuid references email_outbox(id) on delete set null
);
select _org_table('grading_reminders');
select _legal_hold_guard_on('grading_reminders');
create unique index grading_reminders_one on grading_reminders (org_id, person, sent_on);
create policy grading_reminders_read on grading_reminders for select to authenticated using (person = current_person_id());
revoke insert, update, delete, truncate on grading_reminders from authenticated, anon;
grant select on grading_reminders to authenticated;

create or replace function learning_sweep() returns int language plpgsql security definer set search_path = public as $$
declare t record; n int := 0; eid uuid;
begin
  for t in select s.person, p.full_name, p.email, count(distinct b.assignment) items, max(b.days_waiting) oldest,
                  string_agg(distinct c.name || ': ' || b.title, E'\n') lines
             from _grading_backlog(array(select id from classes where status = 'active')) b
             join classes c on c.id = b.class join class_staff s on s.class = c.id and s.role = 'teacher' join people p on p.id = s.person
            where b.overdue and not exists (select 1 from grading_reminders r where r.person = s.person and r.sent_on = current_date)
            group by s.person, p.full_name, p.email loop
    eid := _queue_email('grading_reminder', null, t.email, t.full_name, format('Grades to enter: %s assignment%s past %s days', t.items,
             case when t.items = 1 then '' else 's' end, _grading_window()),
             format(E'Hello %s,\n\nThese assignments have work waiting for a grade longer than the district''s %s-day window (the oldest: %s days):\n\n%s\n\nUngraded work never counts against students, but families and students are waiting to see it.',
               split_part(t.full_name, ' ', 1), _grading_window(), t.oldest, t.lines),
             _portal_base() || '/#/learning/grading-alerts', 'Open grading alerts', null);
    insert into grading_reminders (person, items, email) values (t.person, t.items, eid) on conflict do nothing;
    perform _publish('learning.grading.overdue', jsonb_build_object('person', t.person, 'items', t.items, 'oldest_days', t.oldest), null);
    n := n + 1;
  end loop;
  return n;
end $$;
create or replace function learning_sweep_all() returns int language plpgsql security definer set search_path to 'public' as $$
declare o uuid; n int := 0;
begin
  for o in select distinct org_id from classes where status = 'active' loop
    perform set_config('k12.org', o::text, true);
    n := n + learning_sweep();
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;
select cron.schedule('learning-sweep', '5 13 * * 1-5', 'select public.learning_sweep_all()');   -- 7:05 am Central, school days

-- ===========================================================================
-- 4. The gradebook and family view show grading status (never a zero for ungraded work)
-- ===========================================================================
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
  return jsonb_build_object('allowed', true, 'viewer', viewer, 'window_days', _grading_window(),
    'class', jsonb_build_object('id', c.id, 'name', c.name, 'period', c.period,
      'course', (select title from courses where id = c.course), 'campus', (select name from records where id = c.campus)),
    'passing', coalesce((select (value #>> '{}')::numeric from settings where key = 'lms_passing_average'), 70),
    'categories', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'weight', weight) order by name), '[]') from grading_categories where class = p_class),
    'assignments', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'title', a.title, 'points', a.points, 'due_at', a.due_at, 'status', a.status,
        'submission_type', a.submission_type, 'category', (select name from grading_categories where id = a.category),
        'teks', (select coalesce(jsonb_agg(s.code order by s.code), '[]') from standards s where s.id = any (a.standards)), 'standards', to_jsonb(a.standards),
        'released', a.grades_released_at is not null,
        'overdue', exists (select 1 from _grading_backlog(array[p_class]) b where b.assignment = a.id and b.overdue))
        order by a.due_at nulls last, a.created_at), '[]') from assignments a where a.class = p_class),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'local_id', s.local_id,
        'average', _class_average(p_class, s.id, false),
        'missing', (select count(*) from assignments a where a.class = p_class and _visible(a) and _work_state(a.id, s.id) = 'missing'),
        'work', (select coalesce(jsonb_object_agg(a.id, jsonb_build_object('state', _work_state(a.id, s.id), 'score', g.score, 'excused', g.excused,
                   'late', sb.late, 'override', o.id is not null,
                   'overdue', _work_state(a.id, s.id) in ('submitted', 'submitted_late', 'not_graded') and a.points is not null
                              and now() > _grading_due(a.id, s.id) + make_interval(days => _grading_window()))), '{}')
                   from assignments a left join grades g on g.assignment = a.id and g.student = s.id
                   left join submissions sb on sb.assignment = a.id and sb.student = s.id
                   left join assignment_overrides o on o.assignment = a.id and o.student = s.id
                  where a.class = p_class),
        'mastery', _mastery(p_class, s.id, false)) order by s.last_name, s.first_name), '[]')
       from class_enrollments e join students s on s.id = e.student
      where e.class = p_class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)));
end $$;

-- Work items for students and families gain "waiting for a grade" days (never a zero)
drop function if exists _student_work(uuid, boolean);
create or replace function _student_work(p_student uuid, p_released_only boolean) returns table (assignment uuid, class uuid, class_name text, title text,
  due_at timestamptz, state text, points numeric, score numeric, feedback text, graded_at timestamptz, category text, days_waiting int, grading_overdue boolean)
language sql stable security definer set search_path = public as $$
  select a.id, c.id, c.name, a.title, _due_for(a.id, p_student),
         case when p_released_only and _work_state(a.id, p_student) = 'graded' and not _grade_released(a.id, p_student)
              then case when exists (select 1 from submissions x where x.assignment = a.id and x.student = p_student and x.late) then 'submitted_late'
                        when a.submission_type = 'online' then 'submitted' else 'not_graded' end
              else _work_state(a.id, p_student) end, a.points,
         case when not p_released_only or _grade_released(a.id, p_student) then g.score end,
         case when not p_released_only or _grade_released(a.id, p_student) then g.feedback end,
         case when not p_released_only or _grade_released(a.id, p_student) then g.graded_at end,
         gc.name,
         case when _work_state(a.id, p_student) in ('submitted', 'submitted_late', 'not_graded')
              then greatest(0, current_date - _grading_due(a.id, p_student)::date) end,
         _work_state(a.id, p_student) in ('submitted', 'submitted_late', 'not_graded') and a.points is not null
           and now() > _grading_due(a.id, p_student) + make_interval(days => _grading_window())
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
                       where w.state in ('submitted', 'submitted_late', 'graded', 'excused', 'not_graded')), '[]'));
end $$;

create or replace function _student_classes(p_student uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'period', c.period,
      'teacher', (select string_agg(p.full_name, ', ') from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher'),
      'average', _class_average(c.id, p_student, true),
      'updated', (select max(g.graded_at) from grades g join assignments a on a.id = g.assignment where a.class = c.id and g.student = p_student and _grade_released(a.id, p_student)),
      'waiting', (select count(*) from _student_work(p_student, true) w where w.class = c.id and w.state in ('submitted', 'submitted_late', 'not_graded')),
      'waiting_overdue', (select count(*) from _student_work(p_student, true) w where w.class = c.id and w.grading_overdue),
      'work', (select coalesce(jsonb_agg(to_jsonb(w) order by w.due_at desc nulls last), '[]') from _student_work(p_student, true) w where w.class = c.id),
      'mastery', _mastery(c.id, p_student, true)) order by c.period nulls last, c.name), '[]')
    from class_enrollments e join classes c on c.id = e.class
   where e.student = p_student and c.status = 'active' and (e.ends_on is null or e.ends_on >= current_date)
$$;

create or replace function family_grades(p_student uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  v := portal_view(p_student, 'grades');
  if not (v ->> 'allowed')::boolean then return v; end if;
  return jsonb_build_object('allowed', true, 'passing', coalesce((select (value #>> '{}')::numeric from settings where key = 'lms_passing_average'), 70),
    'window_days', _grading_window(), 'classes', _student_classes(p_student));
end $$;

-- ===========================================================================
-- 5. The student portal (#/d/<slug>/student)
-- ===========================================================================
-- A student signs in with the email the district has for them; the sign-in provider must have verified it.
create or replace function link_student_account(p_district text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o record; s students; em text := lower(coalesce(auth.jwt() ->> 'email', ''));
begin
  if auth.uid() is null or em = '' or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your school account.');
  end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such district.'); end if;
  perform set_config('k12.org', o.id::text, true);
  if exists (select 1 from students where auth_user_id = auth.uid()) then return jsonb_build_object('allowed', true, 'linked', true); end if;
  select * into s from students where lower(email) = em and auth_user_id is null and status = 'enrolled';
  if s.id is null then return jsonb_build_object('allowed', true, 'linked', false); end if;
  update students set auth_user_id = auth.uid() where id = s.id;
  perform write_audit('learning.student.register', 'Allowed', format('student %s', s.local_id));
  return jsonb_build_object('allowed', true, 'linked', true);
end $$;

create or replace function student_home() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_student_id(); s students;
begin
  if me is null then return jsonb_build_object('allowed', false, 'registered', false,
    'reason', 'This sign-in isn''t linked to a student account. Use your school email, or ask your campus office.'); end if;
  select * into s from students where id = me;
  return jsonb_build_object('allowed', true, 'registered', true, 'name', s.first_name, 'grade', s.grade,
    'todo', my_todo() -> 'todo', 'done', my_todo() -> 'done', 'classes', _student_classes(me),
    'passing', coalesce((select (value #>> '{}')::numeric from settings where key = 'lms_passing_average'), 70));
end $$;

-- The portal directory gains the student portal
create or replace function _district_portals() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare b brand_kits; o organizations; jobs int;
begin
  select * into o from organizations where id = current_org();
  select * into b from brand_kits limit 1;
  select count(*) into jobs from job_postings jp where jp.visibility in ('External', 'Both') and _hire_live(jp);
  return jsonb_build_object('found', true, 'slug', o.slug, 'district', _district_display(), 'sample', o.kind <> 'district',
    'color', coalesce(b.primary_color, '#1F4E79'), 'accent', coalesce(b.accent_color, '#C8102E'), 'logo', b.logo, 'website', b.website,
    'city', b.city, 'state', coalesce(b.state, 'TX'), 'base', _portal_base(),
    'portals', jsonb_build_array(
      jsonb_build_object('key', 'family', 'name', 'Family portal', 'open', exists (select 1 from org_stacks where stack_id = 'student'),
        'blurb', 'Parents and guardians: your students'' grades and work, and family members you invite. Sign in with the email the campus has on file.'),
      jsonb_build_object('key', 'student', 'name', 'Students', 'open', exists (select 1 from org_stacks where stack_id = 'learning'),
        'blurb', 'Your to-do list across every class, turning in work, and your grades. Sign in with your school account.'),
      jsonb_build_object('key', 'staff', 'name', 'Staff sign-in', 'open', true,
        'blurb', 'District employees: sign in with your district account.'),
      jsonb_build_object('key', 'jobs', 'name', 'Jobs', 'open', jobs > 0, 'count', jobs,
        'blurb', 'Open positions. One profile works for every district on K12 Stack.'),
      jsonb_build_object('key', 'rentals', 'name', 'Facility rentals', 'open', exists (select 1 from org_stacks where stack_id = 'rentals'),
        'blurb', 'Community groups: request a gym, field or room. The district confirms insurance and rates.'),
      jsonb_build_object('key', 'bond', 'name', 'Bond dashboard', 'open', o.public_slug_dashboard,
        'blurb', 'How bond money is being spent, project by project.')));
end $$;

-- Students' email comes with the enrollment load
drop function if exists save_student(text, text, text, date, text, text, text);
create or replace function save_student(p_local_id text, p_first text, p_last text, p_birth date, p_grade text, p_campus_key text,
  p_status text default 'enrolled', p_email text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare loc uuid; sid uuid;
begin
  select id into loc from records where kind = 'location' and key = p_campus_key;
  if loc is null then return jsonb_build_object('allowed', false, 'reason', format('No campus location %s.', p_campus_key)); end if;
  if not (has_capability(current_person_id(), 'campus.family.manage') and loc = any (campus_scope(current_person_id()))) then
    return refuse('student.student.save', 'Only campus staff who manage families at this campus enroll students.', p_local_id);
  end if;
  if coalesce(trim(p_local_id), '') = '' or coalesce(trim(p_first), '') = '' or coalesce(trim(p_last), '') = '' or p_birth is null then
    return jsonb_build_object('allowed', false, 'reason', 'Student number, first and last name and birth date are required.');
  end if;
  if p_status not in ('enrolled', 'withdrawn', 'graduated') then return jsonb_build_object('allowed', false, 'reason', 'Status must be enrolled, withdrawn or graduated.'); end if;
  if p_email is not null and trim(p_email) <> '' and trim(p_email) !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    return jsonb_build_object('allowed', false, 'reason', 'Enter the student''s school email, or leave it empty.');
  end if;
  insert into students (local_id, first_name, last_name, birth_date, grade, campus, status, withdrawn_on, created_by, email)
  values (trim(p_local_id), trim(p_first), trim(p_last), p_birth, p_grade, loc, p_status, case when p_status = 'withdrawn' then current_date end,
          current_person_id(), nullif(lower(trim(p_email)), ''))
  on conflict (org_id, local_id) do update set first_name = excluded.first_name, last_name = excluded.last_name, birth_date = excluded.birth_date,
    grade = excluded.grade, campus = excluded.campus, status = excluded.status, email = coalesce(excluded.email, students.email),
    withdrawn_on = case when excluded.status = 'withdrawn' then coalesce(students.withdrawn_on, current_date) end
  returning id into sid;
  perform write_audit('student.student.save', 'Allowed', p_local_id);
  return jsonb_build_object('allowed', true, 'id', sid);
end $$;

-- Bulk import follows the new columns
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  d := replace(d, $x$perform _ok(save_student(_cell(r,'student_id'), _cell(r,'first_name'), _cell(r,'last_name'), _cell(r,'birth_date')::date,
        _cell(r,'grade'), _cell(r,'campus_key'), coalesce(_cell(r,'status'), 'enrolled')));$x$,
    $x$perform _ok(save_student(_cell(r,'student_id'), _cell(r,'first_name'), _cell(r,'last_name'), _cell(r,'birth_date')::date,
        _cell(r,'grade'), _cell(r,'campus_key'), coalesce(_cell(r,'status'), 'enrolled'), _cell(r,'email')));$x$);
  d := replace(d, $x$perform _ok(save_standard(_cell(r,'framework'), _cell(r,'code'), _cell(r,'statement'), _cell(r,'subject'), _cell(r,'grade'),
        _cell(r,'case_id'), _cell(r,'source_url')));$x$,
    $x$perform _ok(save_standard(_cell(r,'framework'), _cell(r,'code'), _cell(r,'statement'), _cell(r,'subject'), _cell(r,'grade'),
        _cell(r,'case_id'), _cell(r,'source_url'), _cell(r,'tac_section'), _cell(r,'knowledge_skill'), _cell(r,'student_expectation'),
        _cell(r,'breakout'), _cell(r,'type'), _cell(r,'staar'), _cell(r,'course_title')));$x$);
  execute d;
end $$;

-- Generated from scripts/import_spec.py (scripts/build_templates.py)
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('students', 'Students', 'Students from the enrollment system, by campus. Loads again safely: the same student number updates in place.', 'Campus office (verifies families)', '[{"name": "student_id", "required": true, "type": "text", "help": "The district''s student number.", "example": "S-104422"}, {"name": "first_name", "required": true, "type": "text", "help": "", "example": "Mia"}, {"name": "last_name", "required": true, "type": "text", "help": "", "example": "Rivera"}, {"name": "birth_date", "required": true, "type": "date YYYY-MM-DD", "help": "Used for the 18th-birthday rights review (34 CFR 99.3).", "example": "2017-08-14"}, {"name": "grade", "required": false, "type": "text", "help": "", "example": "3"}, {"name": "campus_key", "required": true, "type": "location key", "help": "The campus, as on the Shared records sheet.", "example": "RBE"}, {"name": "status", "required": false, "type": "enrolled | withdrawn | graduated", "help": "", "example": "enrolled"}, {"name": "email", "required": false, "type": "email", "help": "The student''s school email. Students sign in to the student portal with it.", "example": ""}]'::jsonb, 27),
  ('standards', 'Standards', 'Standards teachers align work to (TEKS and others). Use the official text and, when the source publishes one, the CASE identifier.', 'Curriculum and Instruction', '[{"name": "framework", "required": false, "type": "text", "help": "Defaults to TEKS.", "example": "TEKS"}, {"name": "code", "required": true, "type": "text", "help": "The standard''s number in its framework.", "example": "7.3(A)"}, {"name": "statement", "required": true, "type": "text", "help": "The official text.", "example": ""}, {"name": "subject", "required": false, "type": "text", "help": "", "example": "Mathematics"}, {"name": "grade", "required": false, "type": "text", "help": "", "example": "7"}, {"name": "case_id", "required": false, "type": "text", "help": "CASE identifier (1EdTech), when published.", "example": ""}, {"name": "source_url", "required": false, "type": "URL", "help": "Where the official text is published.", "example": ""}, {"name": "tac_section", "required": false, "type": "text", "help": "The TEKS section in 19 TAC, e.g. \u00a7111.27.", "example": "\u00a7111.27"}, {"name": "knowledge_skill", "required": false, "type": "text", "help": "Knowledge and skills statement number.", "example": "(3)"}, {"name": "student_expectation", "required": false, "type": "text", "help": "Student expectation letter.", "example": "(A)"}, {"name": "breakout", "required": false, "type": "text", "help": "TEA breakout, if loading breakouts.", "example": ""}, {"name": "type", "required": false, "type": "knowledge_skill | student_expectation | breakout | process | elps | other", "help": "Defaults to student_expectation.", "example": "student_expectation"}, {"name": "staar", "required": false, "type": "readiness | supporting", "help": "From TEA''s assessed curriculum, for STAAR-tested courses.", "example": ""}, {"name": "course_title", "required": false, "type": "text", "help": "The TEKS course, e.g. Grade 7 or Algebra I.", "example": "Grade 7"}]'::jsonb, 30)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

-- ===========================================================================
-- 6. The stack goes live
-- ===========================================================================
update stack_catalog set status = 'live' where app_id = 'learning';

revoke all on function _grading_due(uuid, uuid), _grading_window(), _grading_backlog(uuid[]), _student_work(uuid, boolean), _student_classes(uuid),
  learning_sweep(), learning_sweep_all() from public, anon, authenticated;
revoke all on function my_grading_alerts(), campus_grading_timeliness(text), link_student_account(text), student_home() from public, anon;
grant execute on function my_grading_alerts(), campus_grading_timeliness(text), link_student_account(text), student_home() to authenticated;

select _hand_functions_to_app();
