-- The classroom at the size of a large district. With 20,000 students, 4,700 classes and 560,000 pieces of work, a student's
-- first page took 3 seconds and a teacher's class list almost 1: the first worked out the student's work 25 times over, and
-- the second asked "is this one mine" of every class in the district. No answer changes here, only how it is found.
-- Work order: docs/work-orders/2026-12-23-classroom.md

create index if not exists assignments_class_idx on assignments (class);
create index if not exists submissions_student_idx on submissions (student);
create index if not exists grades_student_idx on grades (student);

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'classroom speed: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- A student's work, worked out once and used for every class
create or replace function my_todo() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_student_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your student account.'); end if;
  return (select jsonb_build_object('allowed', true,
      'todo', coalesce(jsonb_agg(to_jsonb(w) order by w.due_at nulls last) filter (where w.state in ('not_started', 'draft', 'missing', 'returned')), '[]'),
      'done', coalesce(jsonb_agg(to_jsonb(w) order by w.due_at desc nulls last) filter (where w.state in ('submitted', 'submitted_late', 'graded', 'excused', 'not_graded')), '[]'))
    from _student_work(me, true) w);
end $$;
select pg_temp.swap('_student_classes(uuid)', $x$  select coalesce(jsonb_agg($x$, $x$  with every as materialized (select * from _student_work(p_student, true))
  select coalesce(jsonb_agg($x$);
select pg_temp.swap('_student_classes(uuid)', 'from _student_work(p_student, true) w', 'from every w', 3);
-- The to-do list is the work already listed under each class
select pg_temp.swap('student_home()', 'me uuid := current_student_id(); s students;', 'me uuid := current_student_id(); s students; mine jsonb;');
select pg_temp.swap('student_home()', $x$  select * into s from students where id = me;
$x$, $x$  select * into s from students where id = me;
  mine := _student_classes(me);
$x$);
select pg_temp.swap('student_home()', $x$'todo', my_todo() -> 'todo', 'done', my_todo() -> 'done', 'classes', _student_classes(me),$x$,
  $x$'todo', (select coalesce(jsonb_agg(w order by (w ->> 'due_at')::timestamptz nulls last) filter (where w ->> 'state' in ('not_started', 'draft', 'missing', 'returned')), '[]') from jsonb_array_elements(mine) c, jsonb_array_elements(c -> 'work') w),
    'done', (select coalesce(jsonb_agg(w order by (w ->> 'due_at')::timestamptz desc nulls last) filter (where w ->> 'state' in ('submitted', 'submitted_late', 'graded', 'excused', 'not_graded')), '[]') from jsonb_array_elements(mine) c, jsonb_array_elements(c -> 'work') w),
    'classes', mine,$x$);

-- Every square of a class at once: the same words as _work_state and _grading_due give for one piece of work and one
-- student (core/tests/classroom_speed_demo.test.sql holds the two together). The gradebook asked them square by
-- square, three times over, and which work is overdue once more for every column.
create or replace function _class_squares(p_classes uuid[], p_student uuid default null) returns table(class uuid, assignment uuid, student uuid, state text, due timestamptz, grading_due timestamptz, score numeric, released boolean, excused boolean, late boolean, override boolean, visible boolean, points numeric, title text)
language sql stable security definer set search_path = public as $$
  select a.class, a.id, e.student,
         case when g.excused then 'excused'
              when s.redo and s.state <> 'submitted' then 'returned'
              when s.state = 'submitted' and g.id is not null and s.submitted_at > g.graded_at then case when s.late then 'submitted_late' else 'submitted' end
              when g.score is not null or g.standard_levels <> '{}' or g.feedback is not null then 'graded'
              when g.missing then 'missing'
              when s.state = 'submitted' and s.late then 'submitted_late'
              when s.state = 'submitted' then 'submitted'
              when s.state = 'returned' then 'returned'
              when d.due < now() and a.submission_type = 'online' then 'missing'
              when d.due < now() then 'not_graded'
              when s.state = 'draft' then 'draft'
              else 'not_started' end,
         d.due, greatest(d.due, case when s.state = 'submitted' then s.submitted_at end), g.score, coalesce(g.released_at <= now(), false), g.excused, s.late, o.id is not null, _visible(a), a.points, a.title
    from assignments a join class_enrollments e on e.class = a.class and (e.ends_on is null or e.ends_on >= current_date) and (p_student is null or e.student = p_student)
    left join submissions s on s.assignment = a.id and s.student = e.student
    left join grades g on g.assignment = a.id and g.student = e.student
    left join assignment_overrides o on o.assignment = a.id and o.student = e.student
    cross join lateral (select coalesce(o.due_at, a.due_at) + make_interval(mins => coalesce(o.extra_minutes, 0)) due) d
   where a.class = any (p_classes)
$$;
create or replace function _grading_backlog(p_classes uuid[]) returns table(class uuid, assignment uuid, title text, student uuid, state text, waiting_since timestamptz, days_waiting integer, overdue boolean)
language sql stable security definer set search_path = public as $$
  select q.class, q.assignment, q.title, q.student, q.state, q.grading_due, greatest(0, current_date - q.grading_due::date)::int, now() > q.grading_due + make_interval(days => (select _grading_window()))
    from _class_squares(p_classes) q where q.visible and q.points is not null and q.state in ('submitted', 'submitted_late', 'not_graded')
$$;
select pg_temp.swap('_class_gradebook_body(uuid)', $x$'overdue', exists (select 1 from _grading_backlog(array[p_class]) b where b.assignment = a.id and b.overdue))$x$, $x$'overdue', a.id in (select b.assignment from _grading_backlog(array[p_class]) b where b.overdue))$x$);
select pg_temp.swap('_class_gradebook_body(uuid)', $x$        'missing', (select count(*) from assignments a where a.class = p_class and _visible(a) and _work_state(a.id, s.id) = 'missing'),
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
$x$, $x$        'missing', coalesce(cells.missing, 0), 'work', coalesce(cells.work, '{}'), 'mastery', _mastery(p_class, s.id, false)) order by s.last_name, s.first_name), '[]')
       from class_enrollments e join students s on s.id = e.student
       left join (select q.student, count(*) filter (where q.visible and q.state = 'missing') missing,
                         jsonb_object_agg(q.assignment, jsonb_build_object('state', q.state, 'score', q.score, 'excused', q.excused, 'late', q.late, 'override', q.override,
                           'overdue', q.state in ('submitted', 'submitted_late', 'not_graded') and q.points is not null and now() > q.grading_due + make_interval(days => (select _grading_window())))) work
                    from _class_squares(array[p_class]) q group by q.student) cells on cells.student = s.id
$x$);

-- One student's work, from the same squares. Until a grade is out the student sees the work as turned in, as _seen_state says
create or replace function _student_work(p_student uuid, p_released_only boolean) returns table(assignment uuid, class uuid, class_name text, title text, due_at timestamptz, state text, points numeric, score numeric, feedback text, graded_at timestamptz,
  category text, days_waiting integer, grading_overdue boolean, links jsonb, kind text, submission_type text) language sql stable security definer set search_path = public as $$
  select a.id, c.id, c.name, a.title, q.due,
         case when p_released_only and q.state = 'graded' and not q.released then case when q.late then 'submitted_late' when a.submission_type = 'online' then 'submitted' else 'not_graded' end else q.state end, a.points,
         case when not p_released_only or q.released then g.score end, case when not p_released_only or q.released then g.feedback end, case when not p_released_only or q.released then g.graded_at end, gc.name,
         case when q.state in ('submitted', 'submitted_late', 'not_graded') then greatest(0, current_date - q.grading_due::date) end,
         q.state in ('submitted', 'submitted_late', 'not_graded') and a.points is not null and now() > q.grading_due + make_interval(days => (select _grading_window())),
         a.links, a.kind, a.submission_type
    from class_enrollments e join classes c on c.id = e.class and c.status = 'active'
    join _class_squares(array(select class from class_enrollments where student = p_student), p_student) q on q.class = c.id and q.visible
    join assignments a on a.id = q.assignment
    left join grades g on g.assignment = a.id and g.student = p_student
    left join grading_categories gc on gc.id = a.category
   where e.student = p_student and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)
$$;

-- A person's own classes, from their name and not from every class in the district. The same test as _teaches, turned round
create or replace function _classes_of(p_person uuid default null) returns setof uuid language sql stable security definer rows 8 set search_path = public as $$
  select distinct s.class from class_staff s
   where s.person = coalesce(p_person, current_person_id()) and s.role in ('teacher', 'co_teacher', 'substitute') and s.starts_on <= current_date and (s.ends_on is null or s.ends_on >= current_date)
     and has_capability(coalesce(p_person, current_person_id()), 'learning.class.teach')
$$;
create or replace function _sis_classes_of() returns setof uuid language sql stable security definer rows 8 set search_path = public as $$
  select distinct s.class from class_staff s where s.person = current_person_id() and (s.ends_on is null or s.ends_on >= current_date)
$$;
do $do$ declare f text; begin
  foreach f in array array['my_classes()', 'my_grading_alerts()', 'my_progress_notices()', 'my_grading_queue()', 'my_quizzes()', 'learning_grading_alerts_answer(jsonb)', 'learning_progress_notices_answer(jsonb)'] loop
    perform pg_temp.swap(f::regprocedure, $x$c.status = 'active' and _teaches(c.id, me)$x$, $x$c.status = 'active' and c.id in (select _classes_of(me))$x$); end loop;
  foreach f in array array['grades_overview()', 'curriculum_library(text,text)'] loop
    perform pg_temp.swap(f::regprocedure, $x$c.status = 'active' and _teaches(c.id)$x$, $x$c.status = 'active' and c.id in (select _classes_of())$x$); end loop;
  foreach f in array array['attendance_overview(date)', 'student_attendance_today_answer(jsonb)'] loop
    perform pg_temp.swap(f::regprocedure, $x$c.status = 'active' and _sis_teaches(c.id)$x$, $x$c.status = 'active' and c.id in (select _sis_classes_of())$x$); end loop;
end $do$;

revoke all on function _class_squares(uuid[], uuid), _grading_backlog(uuid[]), _classes_of(uuid), _sis_classes_of() from public, anon, authenticated;
select _hand_functions_to_app();
