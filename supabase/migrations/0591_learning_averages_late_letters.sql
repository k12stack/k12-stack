-- How a class average is worked out: the lowest scores left out, a district's late rule, and letters (2026-12-23).
-- Work order: docs/work-orders/2026-12-23-everyday-grading.md
--
-- All three are off until someone turns them on. A teacher says how many of the lowest scores a category leaves out. The
-- district says whether late work loses points, and which letter goes with which average.
--
-- The score a teacher gives is never changed. What lateness takes off is kept beside it with the grade, so a later change of the
-- rule changes no grade already given, and the teacher can take it back for one student. A level on a standard is about what
-- the student knows, so lateness never touches it. UNVERIFIED — LEGAL REVIEW REQUIRED: whether a district may take points
-- off for lateness under the State's rules on grading policy. That is why it starts off and says so where it is turned on.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'everyday grading: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

alter table grading_categories add column drop_lowest int not null default 0 check (drop_lowest between 0 and 10);
alter table grades add column late_percent numeric(5,2) not null default 0 check (late_percent between 0 and 100),   -- of the points possible
                   add column late_waived boolean not null default false;
alter table submissions add column late_at timestamptz;          -- when late work first came in; fixing it later adds no days

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v, s.b, 'Teaching and Learning', s.l, s.d, s.t, 'department:curriculum_instruction', s.mn, s.mx
  from organizations o, (values
  ('lms_late_percent_per_day', '0'::jsonb, 'District grading policy (local policy EIA/EIE). UNVERIFIED — LEGAL REVIEW REQUIRED: whether points may be taken off for lateness.',
   'Points off for each day late', 'Percent of the points possible, for each day or part of a day after the due date. 0 takes nothing off. Only work turned in online is counted. The teacher can take it back for one student, and the score they gave always shows.', 'number', 0::numeric, 100::numeric),
  ('lms_late_percent_most', '50', 'District grading policy (local policy EIA/EIE). UNVERIFIED — LEGAL REVIEW REQUIRED: whether points may be taken off for lateness.',
   'Most points off for late work', 'Percent of the points possible. Late work never loses more than this, however late it is.', 'number', 0, 100),
  ('lms_letter_scale', '"off"', 'District grading policy (local policy EIA/EIE).',
   'Letters beside averages', 'Write each letter and the lowest average that earns it, highest first, ending at 0: A 90, B 80, C 75, D 70, F 0. The number always shows too. Write off to show numbers alone.', 'text', null, null)
  ) s(k, v, b, l, d, t, mn, mx)
on conflict do nothing;

-- ===========================================================================
-- 1. Letters
-- ===========================================================================
-- 'A 90, B 80, F 0' as [{letter, from}], highest first. Null when it can't be read.
create or replace function _letters(p text) returns jsonb language sql immutable set search_path = public as $$
  with x as (select n, regexp_match(trim(part), '^([A-Za-z][A-Za-z+\-]{0,11})\s+([0-9]{1,3}(?:\.[0-9])?)$') m from regexp_split_to_table(coalesce(p, ''), '\s*,\s*') with ordinality e(part, n)),
  y as (select n, m[1] letter, m[2]::numeric lowest, lag(m[2]::numeric) over (order by n) above from x)
  select case when count(*) between 2 and 15 and bool_and(letter is not null and lowest <= 100) and bool_and(above is null or above > lowest) and min(lowest) = 0 and count(distinct lower(letter)) = count(*)
              then jsonb_agg(jsonb_build_object('letter', letter, 'from', lowest) order by n) end from y
$$;
create or replace function _letter(p_average numeric) returns text language sql stable security definer set search_path = public as $$
  select (select l ->> 'letter' from settings s, jsonb_array_elements(_letters(s.value #>> '{}')) l
           where s.key = 'lms_letter_scale' and p_average is not null and greatest(p_average, 0) >= (l ->> 'from')::numeric order by (l ->> 'from')::numeric desc limit 1)
$$;
select pg_temp.swap('set_setting(text,jsonb)', $x$  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if p_key = 'departments'$x$, $x$  if why is null and p_key = 'lms_letter_scale' then
    p_value := to_jsonb(trim(p_value #>> '{}'));
    if lower(p_value #>> '{}') in ('', 'off') then p_value := '"off"';
    elsif _letters(p_value #>> '{}') is null then why := 'Write each letter and its lowest average, highest first, ending at 0. For example: A 90, B 80, C 75, D 70, F 0. Or write off.'; end if;
  end if;
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if p_key = 'departments'$x$);

-- ===========================================================================
-- 2. The late rule
-- ===========================================================================
-- What one score counts for, after what lateness takes off
create or replace function _counts(p_score numeric, p_points numeric, p_late numeric) returns numeric language sql immutable set search_path = public as $$
  select case when coalesce(p_late, 0) = 0 or p_points is null then p_score else least(p_score, greatest(0, round(p_score - p_points * p_late / 100, 2))) end
$$;
-- What today's rule would take off this student's work, in percent of the points. A quiz is as late as the try that counts was started.
create or replace function _late_off(p_assignment uuid, p_student uuid) returns numeric
language sql stable security definer set search_path = public as $$
  with r as (select coalesce((select (value #>> '{}')::numeric from settings where key = 'lms_late_percent_per_day'), 0) per, coalesce((select (value #>> '{}')::numeric from settings where key = 'lms_late_percent_most'), 100) most),
  w as (select case when a.kind = 'quiz' then (select t.started_at from quiz_attempts t join quizzes z on z.assignment = t.assignment where t.assignment = a.id and t.student = p_student and t.submitted_at is not null
                                                order by case when z.keep = 'highest' then t.score / nullif(t.possible, 0) end desc nulls last, t.number desc limit 1)
                    when s.late and s.attempt > 0 then coalesce(s.late_at, s.submitted_at) end at, _due_for(a.id, p_student) due
          from assignments a left join submissions s on s.assignment = a.id and s.student = p_student where a.id = p_assignment and a.points > 0)
  select coalesce((select case when r.per > 0 and w.at > w.due then least(r.most, r.per * ceil(extract(epoch from w.at - w.due) / 86400)) end from r, w), 0)
$$;
select pg_temp.swap('submit_work(uuid,text,jsonb,jsonb,text)', $x$submitted_at = now(), late = is_late,$x$, $x$submitted_at = now(), late = is_late, late_at = case when fixing then late_at when is_late then now() end,$x$);
select pg_temp.swap('grade_work(uuid,uuid,numeric,text,jsonb,boolean,boolean,jsonb)', 'standard_levels, rubric, graded_by, graded_at, released_at)', 'standard_levels, rubric, graded_by, graded_at, released_at, late_percent)');
select pg_temp.swap('grade_work(uuid,uuid,numeric,text,jsonb,boolean,boolean,jsonb)', 'current_person_id(), now(), rel)', 'current_person_id(), now(), rel, case when score_ is not null then _late_off(p_assignment, p_student) else 0 end)');
select pg_temp.swap('grade_work(uuid,uuid,numeric,text,jsonb,boolean,boolean,jsonb)', $x$    source = 'teacher',$x$, $x$    source = 'teacher', late_percent = case when grades.late_waived then 0 else excluded.late_percent end,$x$);
select pg_temp.swap('grade_work(uuid,uuid,numeric,text,jsonb,boolean,boolean,jsonb)', $x$'released', rel is not null, 'score', score_);$x$, $x$'released', rel is not null, 'score', score_,
    'counts', (select _counts(score, a.points, late_percent) from grades where assignment = p_assignment and student = p_student), 'late_percent', (select late_percent from grades where assignment = p_assignment and student = p_student));$x$);
select pg_temp.swap('_quiz_grade(uuid,uuid)', 'graded_by, graded_at, released_at, source)', 'graded_by, graded_at, released_at, source, late_percent)');
select pg_temp.swap('_quiz_grade(uuid,uuid)', $x$now(), rel, 'key')$x$, $x$now(), rel, 'key', _late_off(a.id, p_student))$x$);
select pg_temp.swap('_quiz_grade(uuid,uuid)', $x$graded_at = now(), source = 'key',$x$, $x$graded_at = now(), source = 'key', late_percent = case when grades.late_waived then 0 else excluded.late_percent end,$x$);

-- Take no points off for lateness for this student, or put the rule back
create or replace function waive_late(p_assignment uuid, p_student uuid, p_waive boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; g grades;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.grade.save', 'Only the class''s teachers grade its work.', p_assignment::text); end if;
  update grades set late_waived = coalesce(p_waive, true), late_percent = case when coalesce(p_waive, true) or score is null then 0 else _late_off(a.id, p_student) end
   where assignment = a.id and student = p_student returning * into g;
  if g.id is null then return jsonb_build_object('allowed', false, 'reason', 'Save the grade first.'); end if;
  return jsonb_build_object('allowed', true, 'late_percent', g.late_percent, 'counts', _counts(g.score, a.points, g.late_percent));
end $$;

-- ===========================================================================
-- 3. The average
-- ===========================================================================
create or replace function set_drop_lowest(p_category uuid, p_drop int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c grading_categories;
begin
  select * into c from grading_categories where id = p_category;
  if c.id is null or not _teaches(c.class) then return refuse('learning.category.save', 'Only the class''s teachers change how it is graded.', p_category::text); end if;
  if coalesce(p_drop, -1) not between 0 and 10 then return jsonb_build_object('allowed', false, 'reason', 'Leave out 0 to 10 scores.'); end if;
  update grading_categories set drop_lowest = p_drop where id = c.id;
  perform write_audit('learning.category.save', 'Allowed', format('class %s: %s leaves out %s', c.class, c.name, p_drop));
  return jsonb_build_object('allowed', true);
end $$;

-- Every score that is in a student's average, and the ones left out. Work with no score yet, and excused work, is never here,
-- so it is never what gets left out. At least one score in a category always counts.
create or replace function _average_rows(p_class uuid, p_student uuid, p_released_only boolean) returns table(assignment uuid, category uuid, weight numeric, earned numeric, points numeric, dropped boolean)
language sql stable security definer set search_path = public as $$
  with zero as (select coalesce((select (value #>> '{}')::boolean from settings where key = 'lms_missing_as_zero'), false) z),
  items as (
    select a.id, gc.id cat, gc.weight, gc.drop_lowest, a.points, a.due_at,
           case when g.excused then null
                when g.score is not null and (not p_released_only or _grade_released(a.id, p_student)) then _counts(g.score, a.points, g.late_percent)
                when (select z from zero) and _work_state(a.id, p_student) = 'missing' then 0 end as earned
      from assignments a join grading_categories gc on gc.id = a.category
      left join grades g on g.assignment = a.id and g.student = p_student
     where a.class = p_class and _visible(a) and a.points > 0 and _assigned(a, p_student))
  select id, cat, weight, earned, points,
         row_number() over (partition by cat order by earned / points, points desc, due_at nulls last, id) <= least(drop_lowest, count(*) over (partition by cat) - 1)
    from items where earned is not null
$$;
create or replace function _class_average(p_class uuid, p_student uuid, p_released_only boolean) returns numeric
language sql stable security definer set search_path = public as $$
  with cats as (select category, max(weight) w, sum(earned) e, sum(points) p from _average_rows(p_class, p_student, p_released_only) where not dropped group by category)
  select round(sum(w * e / p) / nullif(sum(w), 0) * 100, 1) from cats
$$;
create or replace function _dropped(p_class uuid, p_student uuid, p_released_only boolean) returns setof uuid language sql stable security definer set search_path = public as $$
  select r.assignment from _average_rows(p_class, p_student, p_released_only) r where r.dropped and exists (select 1 from grading_categories where class = p_class and drop_lowest > 0)
$$;

-- ===========================================================================
-- 4. Where it shows
-- ===========================================================================
select pg_temp.swap('_class_gradebook_body(uuid)', $x$jsonb_build_object('id', id, 'name', name, 'weight', weight) order by name)$x$, $x$jsonb_build_object('id', id, 'name', name, 'weight', weight, 'drop', drop_lowest) order by name)$x$);
select pg_temp.swap('_class_gradebook_body(uuid)', $x$        'average', _class_average(p_class, s.id, false),$x$, $x$        'average', av.average, 'letter', _letter(av.average), 'dropped', (select coalesce(jsonb_agg(d), '[]') from _dropped(p_class, s.id, false) d),$x$);
select pg_temp.swap('_class_gradebook_body(uuid)', $x$       left join (select q.student, count(*)$x$, $x$       cross join lateral (select _class_average(p_class, s.id, false) as average) av
       left join (select q.student, count(*)$x$);
select pg_temp.swap('_class_gradebook_body(uuid)', $x$'late', q.late, 'override', q.override,$x$, $x$'late', q.late, 'override', q.override, 'late_percent', nullif(gx.late_percent, 0), 'late_waived', nullif(gx.late_waived, false),
                           'counts', case when gx.late_percent > 0 then _counts(q.score, q.points, gx.late_percent) end,$x$);
select pg_temp.swap('_class_gradebook_body(uuid)', $x$from _class_squares(array[p_class]) q group by q.student)$x$, $x$from _class_squares(array[p_class]) q left join grades gx on gx.assignment = q.assignment and gx.student = q.student group by q.student)$x$);
select pg_temp.swap('_class_gradebook_body(uuid)', $x$    'categories',$x$, $x$    'letters', (select nullif(value #>> '{}', 'off') from settings where key = 'lms_letter_scale'),
    'late_rule', (select jsonb_build_object('per_day', (value #>> '{}')::numeric, 'most', (select (value #>> '{}')::numeric from settings where key = 'lms_late_percent_most')) from settings where key = 'lms_late_percent_per_day' and (value #>> '{}')::numeric > 0),
    'categories',$x$);

drop function _student_work(uuid, boolean);
create function _student_work(p_student uuid, p_released_only boolean) returns table(assignment uuid, class uuid, class_name text, title text, due_at timestamptz, state text, points numeric, score numeric, feedback text, graded_at timestamptz,
  category text, days_waiting integer, grading_overdue boolean, links jsonb, kind text, submission_type text, late_percent numeric, counts numeric, dropped boolean) language sql stable security definer set search_path = public as $$
  with mine as materialized (select e.class from class_enrollments e where e.student = p_student and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)),
  out_ as materialized (select d.id from mine m, lateral (select x as id from _dropped(m.class, p_student, p_released_only) x) d where exists (select 1 from grading_categories k where k.class = m.class and k.drop_lowest > 0))
  select a.id, c.id, c.name, a.title, q.due,
         case when p_released_only and q.state = 'graded' and not q.released then case when q.late then 'submitted_late' when a.submission_type = 'online' then 'submitted' else 'not_graded' end else q.state end, a.points,
         case when not p_released_only or q.released then g.score end, case when not p_released_only or q.released then g.feedback end, case when not p_released_only or q.released then g.graded_at end, gc.name,
         case when q.state in ('submitted', 'submitted_late', 'not_graded') then greatest(0, current_date - q.grading_due::date) end,
         q.state in ('submitted', 'submitted_late', 'not_graded') and a.points is not null and now() > q.grading_due + make_interval(days => (select _grading_window())),
         a.links, a.kind, a.submission_type,
         case when (not p_released_only or q.released) and g.late_percent > 0 then g.late_percent end,
         case when (not p_released_only or q.released) and g.late_percent > 0 then _counts(g.score, a.points, g.late_percent) end,
         a.id in (select id from out_)
    from class_enrollments e join classes c on c.id = e.class and c.status = 'active'
    join _class_squares(array(select class from class_enrollments where student = p_student), p_student) q on q.class = c.id and q.visible
    join assignments a on a.id = q.assignment
    left join grades g on g.assignment = a.id and g.student = p_student
    left join grading_categories gc on gc.id = a.category
   where e.student = p_student and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)
$$;
-- Work still waiting on a step before it: no links to it, as on the class page
select pg_temp.swap('_student_work(uuid,boolean)', $x$         a.links, a.kind,$x$, $x$         case when q.state = 'not_open' then '[]'::jsonb else a.links end, a.kind,$x$);
select pg_temp.swap('_student_classes(uuid)', $x$join classes c on c.id = e.class$x$ || E'\n', $x$join classes c on c.id = e.class cross join lateral (select _class_average(c.id, p_student, true) as average) av$x$ || E'\n');
select pg_temp.swap('_student_classes(uuid)', $x$      'average', _class_average(c.id, p_student, true),$x$, $x$      'average', av.average, 'letter', _letter(av.average), 'leaves_out', (select jsonb_agg(jsonb_build_object('category', k.name, 'count', k.drop_lowest) order by k.name) from grading_categories k where k.class = c.id and k.drop_lowest > 0),$x$);

select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$'graded_at', g.graded_at, 'released', _grade_released(a.id, p_student)) end,$x$, $x$'graded_at', g.graded_at, 'released', _grade_released(a.id, p_student),
      'late_percent', g.late_percent, 'late_waived', g.late_waived, 'counts', _counts(g.score, a.points, g.late_percent), 'dropped', a.id in (select _dropped(a.class, p_student, p_viewer in ('student', 'family')))) end,
    'late_off', case when p_viewer = 'teacher' then nullif(_late_off(a.id, p_student), 0) end,$x$);
select pg_temp.swap('_grading_desk_body(uuid)', $x$'score', g.score, 'excused', coalesce(g.excused, false),$x$, $x$'score', g.score, 'excused', coalesce(g.excused, false), 'counts', case when g.late_percent > 0 then _counts(g.score, a.points, g.late_percent) end,$x$);
select pg_temp.swap('_quiz_results_body(uuid)', $x$'score', g.score, 'source', g.source,$x$, $x$'score', g.score, 'source', g.source, 'late_percent', nullif(g.late_percent, 0), 'counts', case when g.late_percent > 0 then _counts(g.score, a.points, g.late_percent) end,$x$);
select pg_temp.swap('my_quiz(uuid)', $x$jsonb_build_object('score', g.score, 'feedback', g.feedback) from grades$x$, $x$jsonb_build_object('score', g.score, 'feedback', g.feedback, 'late_percent', nullif(g.late_percent, 0), 'counts', _counts(g.score, a.points, g.late_percent)) from grades$x$);
-- A copied class starts with the same number left out, unless it already has grades
select pg_temp.swap('copy_class(uuid,uuid,integer)', $x$(class, name, weight) select p_to, name, weight from grading_categories g where g.id = a.category on conflict (org_id, class, name) do nothing;$x$,
  $x$(class, name, weight, drop_lowest) select p_to, name, weight, drop_lowest from grading_categories g where g.id = a.category
        on conflict (org_id, class, name) do update set drop_lowest = excluded.drop_lowest where not exists (select 1 from grades gr join assignments x on x.id = gr.assignment where x.class = p_to);$x$);

revoke all on function _letters(text), _letter(numeric), _counts(numeric, numeric, numeric), _late_off(uuid, uuid), _average_rows(uuid, uuid, boolean), _class_average(uuid, uuid, boolean), _dropped(uuid, uuid, boolean), _student_work(uuid, boolean)
  from public, anon, authenticated;
revoke all on function waive_late(uuid, uuid, boolean), set_drop_lowest(uuid, int) from public, anon;
grant execute on function waive_late(uuid, uuid, boolean), set_drop_lowest(uuid, int) to authenticated;
-- A new district starts with letters and the late rule off, whatever the demo shows (0352)
select pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('lms_late_percent_per_day', '0'), ('lms_late_percent_most', '50'), ('lms_letter_scale', '"off"'),$x$);
select _hand_functions_to_app();
