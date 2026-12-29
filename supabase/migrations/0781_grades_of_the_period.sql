-- 0781: a report card carries the grading period's own grade.
-- Posting for a grading period (0156, 0530) sent each student's average for the whole class so far, so the second nine weeks carried
-- the first one's work again, and the final grade, the mean of the periods, counted it twice. Now a period's grade is the average of
-- the work that falls in it: work counts on its due date for that student, or when it was graded if it has no due date, on the
-- district's clock, the way grades sent to a student system are worked out (0690). Everything else is the gradebook's rule (0591):
-- excused and ungraded work isn't counted, lateness comes off, and the lowest scores a category leaves out are the lowest of the period.
-- The extracurricular watch (0078) asked for a period and answered with the whole class average too; it reads the period now.
-- Grades already posted stay as they are: a teacher posts again while the period is open, or the office changes one with its reason.
-- Functions only: no table, no column, no row, no timed job. Checks: stacks/learning/tests/period_grades.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0781: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- One student's average for the work between two days. Without the days it is _class_average, every score included.
create or replace function _period_average(p_class uuid, p_student uuid, p_from date, p_to date) returns numeric
language sql stable security definer set search_path = public as $$
  with zero as (select coalesce((select (value #>> '{}')::boolean from settings where key = 'lms_missing_as_zero'), false) z, _tz() tz),
  items as (
    select a.id, gc.id cat, gc.weight, gc.drop_lowest, a.points, a.due_at,
           case when g.excused then null when g.score is not null then _counts(g.score, a.points, g.late_percent)
                when (select z from zero) and _work_state(a.id, p_student) = 'missing' then 0 end as earned
      from assignments a join grading_categories gc on gc.id = a.category
      left join grades g on g.assignment = a.id and g.student = p_student
     where a.class = p_class and _visible(a) and a.points > 0 and _assigned(a, p_student)
       and (coalesce(_due_for(a.id, p_student), g.graded_at, a.publish_at, a.created_at) at time zone (select tz from zero))::date
           between coalesce(p_from, '-infinity') and coalesce(p_to, 'infinity')),
  counted as (
    select cat, weight, earned, points,
           row_number() over (partition by cat order by earned / points, points desc, due_at nulls last, id) <= least(drop_lowest, count(*) over (partition by cat) - 1) as dropped
      from items where earned is not null),
  cats as (select cat, max(weight) w, sum(earned) e, sum(points) p from counted where not dropped group by cat)
  select round(sum(w * e / p) / nullif(sum(w), 0) * 100, 1) from cats
$$;
revoke all on function _period_average(uuid, uuid, date, date) from public, anon, authenticated;

do $do$ begin
  perform pg_temp.swap('post_class_grades(uuid,uuid,jsonb)', $x$_class_average(p_class, e.student, false)$x$, $x$_period_average(p_class, e.student, g.starts_on, g.ends_on)$x$);
  perform pg_temp.swap('decide_eligibility(uuid,uuid,text,text)', $x$_class_average(c.id, p_student, false)$x$, $x$_period_average(c.id, p_student, per.starts_on, per.ends_on)$x$);
  perform pg_temp.swap('_eligibility_watch_body(uuid)', $x$jsonb_build_object('class', c.name, 'average', _class_average(c.id, s.id, false))$x$, $x$jsonb_build_object('class', c.name, 'average', av.average)$x$);
  perform pg_temp.swap('_eligibility_watch_body(uuid)', $x$ and not co.uil_exempt
       where _class_average(c.id, s.id, false) < 70$x$, $x$ and not co.uil_exempt
        cross join lateral (select _period_average(c.id, s.id, per.starts_on, per.ends_on) as average) av
       where av.average < 70$x$);
end $do$;
select _hand_functions_to_app();
