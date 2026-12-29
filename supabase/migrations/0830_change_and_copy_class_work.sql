-- 0830: a teacher can change work after saving it, take it back, and give one student a later day (rivals audit, December 2026).
-- Change     Title, directions, category, TEKS, points, due date and how it is turned in, from the gradebook. Once work or grades exist the
--            points and the date may still change: the teacher is told what happens, the scores keep their points or their percent as the
--            teacher chooses, and lateness is worked out again. How it is turned in stays as it was.
-- Take back  Work nobody has started is deleted. Work that has been turned in or graded is never deleted: "Stop giving it" closes it, and
--            only the students who already have work or a grade on it keep it. "Give it again" undoes that.
-- One date   give_student_date gives one student another day, before or after the work is due. set_override (0076) had no screen, and
--            clearing it threw away extra quiz tries with it.
-- Copying    Due dates move on the district's clock. They moved by hours of the server's clock, so a copy made across a time change came
--            out an hour off, and work due at 11:59 PM came out due the next day. One piece of work can be copied too.
-- Space: one word on an assignment that was stopped. No new table, no timed job.
-- Checks: stacks/learning/tests/change_assignments.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0830: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

alter table assignments add column stopped text check (stopped in ('all', 'some'));   -- who had it before it was stopped

-- ---------------------------------------------------------------- lateness, after a date changed
-- Whether work already turned in was late, and what that takes off, by the date the student has now. Work sent back and turned in again is
-- as late as its first try, unless the student got a day of their own for the second one (0400). What a teacher waived stays waived.
create function _lateness_again(p_assignment uuid, p_student uuid default null) returns int language plpgsql security definer set search_path = public as $$
declare n int; m int;
begin
  with t as (
    select s.id, s.late, _due_for(s.assignment, s.student) due,
           coalesce(s.late_at, case when s.submitted_at > s.returned_at and not exists (select 1 from assignment_overrides o where o.assignment = s.assignment and o.student = s.student and o.due_at is not null)
                                    then (select min(v.submitted_at) from submission_versions v where v.submission = s.id) end, s.submitted_at) at_
      from submissions s where s.assignment = p_assignment and (p_student is null or s.student = p_student) and s.attempt > 0)
  update submissions s set late = coalesce(t.at_ > t.due, false), late_at = case when t.at_ > t.due then t.at_ end, updated_at = now()
    from t where t.id = s.id and s.late is distinct from coalesce(t.at_ > t.due, false);
  get diagnostics n = row_count;
  update grades g set late_percent = _late_off(g.assignment, g.student)
   where g.assignment = p_assignment and (p_student is null or g.student = p_student) and g.score is not null and not g.late_waived and g.late_percent is distinct from _late_off(g.assignment, g.student);
  get diagnostics m = row_count;
  return greatest(n, m);
end $$;

-- ---------------------------------------------------------------- what the form needs
-- How far the class is: who turned it in, who has a grade, and who has only opened it.
create function _work_so_far(p_assignment uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'turned_in', (select count(*) from (select student from submissions where assignment = p_assignment and attempt > 0 union select student from quiz_attempts where assignment = p_assignment) x),
    'graded', (select count(*) from grades where assignment = p_assignment and (score is not null or excused or feedback is not null or standard_levels <> '{}')),
    'scored', (select count(*) from grades where assignment = p_assignment and score is not null),
    'started', (select count(distinct student) from (select student from submissions where assignment = p_assignment union all select student from grades where assignment = p_assignment
        union all select student from quiz_attempts where assignment = p_assignment
        union all select student from learning_files where assignment = p_assignment and student is not null) x)) $$;

create function assignment_editor(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a assignments; far jsonb; tz text := _tz();
begin
  select * into a from assignments where id = p_id;
  if a.id is null or not _teaches(a.class) then return refuse('learning.assignment.save', 'Only the class''s teachers change its work.', p_id::text); end if;
  far := _work_so_far(a.id);
  return jsonb_build_object('allowed', true, 'locked', _district_lock(a.id), 'so_far', far, 'can_delete', (far ->> 'started')::int = 0 and _district_lock(a.id) is null,
    'work', jsonb_build_object('id', a.id, 'class', a.class, 'title', a.title, 'instructions', a.instructions, 'category', (select name from grading_categories where id = a.category), 'points', a.points,
      'due_at', a.due_at, 'due_on', (a.due_at at time zone tz)::date, 'standards', to_jsonb(a.standards), 'submission_type', a.submission_type, 'kind', a.kind, 'status', a.status, 'stopped', a.stopped is not null),
    'categories', (select coalesce(jsonb_agg(jsonb_build_object('name', name, 'weight', weight) order by name), '[]') from grading_categories where class = a.class),
    'classes', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.id <> a.class, c.name), '[]') from classes c where c.status = 'active' and _teaches(c.id)),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'for', _assigned(a, s.id),
        'due_on', (o.due_at at time zone tz)::date, 'done', exists (select 1 from submissions x where x.assignment = a.id and x.student = s.id and x.attempt > 0)) order by s.last_name, s.first_name), '[]')
      from class_enrollments e join students s on s.id = e.student left join assignment_overrides o on o.assignment = a.id and o.student = s.id
     where e.class = a.class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)));
end $$;

-- ---------------------------------------------------------------- change it
create function change_assignment(p_id uuid, p_title text, p_instructions text, p_category text, p_points numeric, p_due_date date, p_standards uuid[], p_submission_type text, p_scores text default 'keep')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; far jsonb; cat uuid; due timestamptz; tz text := _tz(); std text; again int := 0; m int := 0;
begin
  select * into a from assignments where id = p_id for update;
  if a.id is null or not _teaches(a.class) then return refuse('learning.assignment.save', 'Only the class''s teachers change its work.', p_id::text); end if;
  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;
  if a.kind = 'quiz' then return jsonb_build_object('allowed', false, 'reason', 'Change a quiz in Quizzes, where its questions are.'); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give the assignment a title.'); end if;
  if coalesce(p_submission_type, '') not in ('online', 'in_class', 'none') then return jsonb_build_object('allowed', false, 'reason', 'Turned in: online, in class (paper) or nothing to turn in.'); end if;
  if p_points < 0 or p_points > 10000 then return jsonb_build_object('allowed', false, 'reason', 'Points run from 0 to 10,000.'); end if;
  if coalesce(p_scores, '') not in ('keep', 'percent') then return jsonb_build_object('allowed', false, 'reason', 'Choose whether the scores keep their points or their percent.'); end if;
  if p_category is not null then
    select id into cat from grading_categories where class = a.class and name = p_category;
    if cat is null then return jsonb_build_object('allowed', false, 'reason', format('This class has no category %s.', p_category)); end if;
  end if;
  if exists (select 1 from unnest(coalesce(p_standards, '{}')) s where not s = any (a.standards) and not exists (select 1 from standards x where x.id = s and x.active)) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose TEKS from the district''s list.');
  end if;
  far := _work_so_far(a.id);
  if (far ->> 'turned_in')::int > 0 and p_submission_type <> a.submission_type then
    return jsonb_build_object('allowed', false, 'reason', 'Students have already turned this in, so how it is turned in stays as it is.');
  end if;
  select string_agg(x.code, ', ' order by x.code) into std from standards x where x.id = any (a.standards) and not x.id = any (coalesce(p_standards, '{}'))
     and exists (select 1 from grades g where g.assignment = a.id and g.standard_levels ? x.id::text);
  if std is not null then return jsonb_build_object('allowed', false, 'reason', format('Students already have a mastery level on %s from this work. Keep it on the list.', std)); end if;
  if (far ->> 'scored')::int > 0 and p_points is distinct from a.points then
    if coalesce(p_points, 0) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Students already have a score on this, so it needs points.'); end if;
    if p_scores = 'keep' and exists (select 1 from grades where assignment = a.id and score > p_points * 2) then
      return jsonb_build_object('allowed', false, 'reason', format('Some scores are more than twice %s points. Choose to keep each student''s percent.', trim_scale(p_points)));
    end if;
  end if;
  -- The same day keeps its time. Another day keeps the time of day it had
  due := case when p_due_date is null then null when a.due_at is null then _due_at(p_due_date) when p_due_date = (a.due_at at time zone tz)::date then a.due_at
              else (p_due_date + (a.due_at at time zone tz)::time) at time zone tz end;
  update assignments set title = trim(p_title), instructions = nullif(trim(p_instructions), ''), category = cat, points = p_points, due_at = due, standards = coalesce(p_standards, '{}'), submission_type = p_submission_type where id = a.id;
  if p_points is distinct from a.points and p_scores = 'percent' and a.points > 0 and p_points > 0 then
    update grades set score = round(score / a.points * p_points, 2) where assignment = a.id and score is not null and score <> round(score / a.points * p_points, 2);
    get diagnostics again = row_count;
  end if;
  if due is distinct from a.due_at then
    m := _lateness_again(a.id);
    if due > now() then   -- not missing any more: the day hasn't come
      update grades g set missing = false where g.assignment = a.id and g.missing and _due_for(a.id, g.student) > now();
      get diagnostics again = row_count;
    end if;
  elsif p_points is distinct from a.points then m := _lateness_again(a.id); end if;
  perform write_audit('learning.assignment.save', 'Allowed', format('changed "%s" in class %s%s%s', left(trim(p_title), 80), a.class,
    case when p_points is distinct from a.points then format('; points %s to %s, %s scores, %s kept', coalesce(trim_scale(a.points)::text, 'none'), coalesce(trim_scale(p_points)::text, 'none'), far ->> 'scored', case p_scores when 'percent' then 'percents' else 'points' end) else '' end,
    case when due is distinct from a.due_at then format('; due %s to %s', coalesce((a.due_at at time zone tz)::date::text, 'none'), coalesce(p_due_date::text, 'none')) else '' end));
  return jsonb_build_object('allowed', true, 'id', a.id, 'due_at', due, 'regraded', case when (far ->> 'scored')::int > 0 and (p_points is distinct from a.points) then (far ->> 'scored')::int else greatest(again, m) end);
exception when sqlstate 'P0001' then return refuse('learning.assignment.save', sqlerrm, p_id::text);
end $$;

-- ---------------------------------------------------------------- take it back
create function delete_assignment(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; far jsonb;
begin
  select * into a from assignments where id = p_id for update;
  if a.id is null or not _teaches(a.class) then return refuse('learning.assignment.delete', 'Only the class''s teachers delete its work.', p_id::text); end if;
  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;
  far := _work_so_far(a.id);
  if (far ->> 'started')::int > 0 then
    return refuse('learning.assignment.delete', 'Students have started this or have a grade on it, so it can''t be deleted. Stop giving it instead: their work and grades stay.', p_id::text) || '{"stop": true}';
  end if;
  delete from lti_links where assignment = a.id;
  update learning_files set assignment = null where assignment = a.id;   -- a teacher's file stays with the class
  if not _drop_work(a.id) then return jsonb_build_object('allowed', false, 'stop', true, 'reason', 'Something else still uses this work, or a legal hold keeps it. Stop giving it instead.'); end if;
  perform write_audit('learning.assignment.delete', 'Allowed', format('"%s" in class %s, nobody had started it', a.title, a.class));
  return jsonb_build_object('allowed', true);
exception when sqlstate 'P0001' then return refuse('learning.assignment.delete', sqlerrm, p_id::text);
end $$;

create function stop_assignment(p_id uuid, p_stop boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; keep uuid[];
begin
  select * into a from assignments where id = p_id for update;
  if a.id is null or not _teaches(a.class) then return refuse('learning.assignment.stop', 'Only the class''s teachers stop giving its work.', p_id::text); end if;
  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;
  if p_stop then
    if a.status <> 'published' then return jsonb_build_object('allowed', false, 'reason', 'Students don''t have this work now.'); end if;
    keep := array(select student from submissions where assignment = a.id and attempt > 0 union select student from quiz_attempts where assignment = a.id
      union select student from grades where assignment = a.id and (score is not null or excused or feedback is not null or standard_levels <> '{}'));
    delete from assignment_students where assignment = a.id and not student = any (keep);
    insert into assignment_students (assignment, student, added_by) select a.id, s, current_person_id() from unnest(keep) s on conflict do nothing;
    update assignments set status = 'closed', only_some = true, stopped = case when a.only_some then 'some' else 'all' end where id = a.id;
  else
    if a.stopped is null then return jsonb_build_object('allowed', false, 'reason', 'This work isn''t stopped.'); end if;
    if a.stopped = 'all' then delete from assignment_students where assignment = a.id; end if;
    update assignments set status = 'published', only_some = a.stopped <> 'all', stopped = null where id = a.id;
  end if;
  perform write_audit('learning.assignment.stop', 'Allowed', format('%s "%s" in class %s', case when p_stop then 'stopped' else 'gave again' end, a.title, a.class));
  return jsonb_build_object('allowed', true, 'kept', coalesce(cardinality(keep), 0), 'choose', not p_stop and a.stopped = 'some');
exception when sqlstate 'P0001' then return refuse('learning.assignment.stop', sqlerrm, p_id::text);
end $$;

-- ---------------------------------------------------------------- another day for one student
create function give_student_date(p_assignment uuid, p_student uuid, p_due_date date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; tz text := _tz(); at_ timestamptz;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.override.set', 'Only the class''s teachers change due dates.', p_assignment::text); end if;
  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;
  if not _enrolled(a.class, p_student) then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.'); end if;
  if p_due_date is null then
    update assignment_overrides set due_at = null, set_by = current_person_id(), set_at = now() where assignment = a.id and student = p_student;
    delete from assignment_overrides where assignment = a.id and student = p_student and due_at is null and coalesce(extra_minutes, 0) = 0 and coalesce(extra_attempts, 0) = 0;
  else
    if not _assigned(a, p_student) then return jsonb_build_object('allowed', false, 'reason', 'This work isn''t for that student. Add them to it first.'); end if;
    if p_due_date < (now() at time zone tz)::date then return jsonb_build_object('allowed', false, 'reason', 'Choose today or a later day.'); end if;
    at_ := case when a.due_at is null then _due_at(p_due_date) else (p_due_date + (a.due_at at time zone tz)::time) at time zone tz end;
    insert into assignment_overrides (assignment, student, due_at, kind, set_by) values (a.id, p_student, at_, 'other', current_person_id())
      on conflict (org_id, assignment, student) do update set due_at = excluded.due_at, set_by = excluded.set_by, set_at = now();
    update grades set missing = false where assignment = a.id and student = p_student and missing and at_ > now();
  end if;
  perform _lateness_again(a.id, p_student);
  perform write_audit('learning.override.set', 'Allowed', format('assignment %s: %s', a.id, coalesce('one student due ' || p_due_date, 'one student back to the class''s day')));
  return jsonb_build_object('allowed', true, 'due_at', _due_for(a.id, p_student));
exception when sqlstate 'P0001' then return refuse('learning.override.set', sqlerrm, p_assignment::text);
end $$;

-- ---------------------------------------------------------------- copying
-- A date moved by days on the district's clock, so 4:00 PM stays 4:00 PM on either side of a time change.
create function _days_later(p_at timestamptz, p_days int) returns timestamptz language sql stable security definer set search_path = public as $$
  select ((p_at at time zone _tz()) + make_interval(days => p_days)) at time zone _tz() $$;
-- The category a copied piece goes to: the one of the same name, made when the class has none like it.
create function _category_for_copy(p_from uuid, p_to uuid) returns uuid language plpgsql security definer set search_path = public as $$
declare cat uuid;
begin
  if p_from is null then return null; end if;
  insert into grading_categories (class, name, weight, drop_lowest) select p_to, name, weight, drop_lowest from grading_categories g where g.id = p_from
    on conflict (org_id, class, name) do update set drop_lowest = excluded.drop_lowest where not exists (select 1 from grades gr join assignments x on x.id = gr.assignment where x.class = p_to);
  select t.id into cat from grading_categories t join grading_categories g on g.id = p_from and t.name = g.name where t.class = p_to;
  return cat;
end $$;
-- One assignment or quiz into a class, as a draft. Questions drawn from a bank this teacher can't see stay behind and are named.
create function _copy_work(a assignments, p_to uuid, p_category uuid, p_due timestamptz, p_source text, out work uuid, out left_behind jsonb) language plpgsql security definer set search_path = public as $$
declare z quizzes; it jsonb; items_ jsonb := '[]';
begin
  left_behind := '[]';
  insert into assignments (class, title, instructions, category, points, due_at, status, standards, late_allowed, created_by, source_id, submission_type, source_item, links, files, kind, rubric, rubric_from)
  values (p_to, a.title, a.instructions, p_category, a.points, p_due, 'draft', a.standards, a.late_allowed, current_person_id(), p_source,
          a.submission_type, a.source_item, a.links, coalesce(_adopt_files(a.files, p_to, true), '[]'), a.kind, a.rubric, a.rubric_from) returning id into work;
  if a.kind <> 'quiz' then return; end if;
  select * into z from quizzes where assignment = a.id;
  for it in select * from jsonb_array_elements(z.items) loop
    if it ? 'draw' then
      if exists (select 1 from question_banks b where b.id = (it -> 'draw' ->> 'bank')::uuid and _bank_seen(b)) then items_ := items_ || jsonb_build_array(it);
      else left_behind := left_behind || jsonb_build_object('what', format('Questions drawn from "%s"', it -> 'draw' ->> 'title'), 'why', 'That question bank isn''t shared with you.', 'names', jsonb_build_array(a.title)); end if;
    else items_ := items_ || jsonb_build_array(it || jsonb_build_object('files', coalesce(_adopt_files(it -> 'files', p_to, true), '[]'))); end if;
  end loop;
  insert into quizzes (assignment, items, minutes, attempts, keep, shuffle_questions, shuffle_choices, show, code)
  values (work, items_, z.minutes, z.attempts, z.keep, z.shuffle_questions, z.shuffle_choices, z.show, z.code);
  update quizzes set read_aloud_off = z.read_aloud_off where assignment = work;
end $$;

do $do$
declare def text := replace(pg_get_functiondef('copy_class(uuid,uuid,integer)'::regprocedure), E'\r', ''); f int; t int;
begin
  f := position(E'    cat := null;\n' in def); t := position(E'  end loop;\n  for u in select' in def);
  if f = 0 or t < f then raise exception '0830: copy_class changed; update this migration'; end if;
  def := left(def, f - 1) || $x$    select w.work, lost || w.left_behind into na, lost from _copy_work(a, p_to, _category_for_copy(a.category, p_to), _days_later(a.due_at, p_shift_days), k) w;
    if a.kind = 'quiz' then n_quiz := n_quiz + 1; else n_work := n_work + 1; end if;
$x$ || substr(def, t);
  if position('i record; a record;' in def) = 0 then raise exception '0830: copy_class changed; update this migration'; end if;
  execute replace(def, 'i record; a record;', 'i record; a assignments;');
  -- Say which moved dates fall on a day without school, so the teacher fixes those and not all of them
  perform pg_temp.swap('copy_class(uuid,uuid,integer)', $x$'quizzes', n_quiz, 'left_out', lost);
end$x$, $x$'quizzes', n_quiz, 'left_out', lost, 'off_days', _off_days(p_to, array(select id from assignments where class = p_to and source_id like 'copy:%' and created_at = now())));
end$x$);
end $do$;
-- Work due on a weekend, a holiday or a closure of the class's campus: {title, due_on} for each.
create function _off_days(p_class uuid, p_work uuid[]) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'title', a.title, 'due_on', d.on_) order by d.on_, a.title), '[]')
    from assignments a join classes c on c.id = a.class cross join lateral (select (a.due_at at time zone _tz())::date as on_) d
   where a.class = p_class and a.id = any (p_work) and (extract(isodow from d.on_) > 5 or calendar_day_kind(d.on_, c.campus) in ('holiday', 'closure')) $$;

create function copy_assignment(p_id uuid, p_to uuid, p_shift_days int default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; w record; cat uuid;
begin
  select * into a from assignments where id = p_id;
  if a.id is null or not _teaches(a.class) and not _may_copy(a.class) then return refuse('learning.assignment.copy', 'That work isn''t yours to copy.', p_id::text); end if;
  if not _teaches(p_to) then return refuse('learning.assignment.copy', 'Only the class''s teachers bring work into it.', p_to::text); end if;
  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;
  if p_shift_days not between -1500 and 1500 then return jsonb_build_object('allowed', false, 'reason', 'Move the due date by 1,500 days at most.'); end if;
  cat := case when a.class = p_to then a.category else (select _category_like(p_to, g.name) from grading_categories g where g.id = a.category) end;
  select * into w from _copy_work(a, p_to, cat, _days_later(a.due_at, p_shift_days), null);
  perform write_audit('learning.assignment.copy', 'Allowed', format('"%s" from class %s to %s', a.title, a.class, p_to));
  return jsonb_build_object('allowed', true, 'id', w.work, 'class', p_to, 'due_at', (select due_at from assignments where id = w.work), 'off_days', _off_days(p_to, array[w.work]), 'no_category', a.category is not null and cat is null, 'left_out', w.left_behind);
end $$;

do $do$ begin
  perform pg_temp.swap('_class_gradebook_body(uuid)', $x$'only_some', a.only_some, 'group_work'$x$, $x$'only_some', a.only_some, 'stopped', a.stopped is not null, 'group_work'$x$);
end $do$;

revoke all on function _lateness_again(uuid, uuid), _work_so_far(uuid), _days_later(timestamptz, int), _category_for_copy(uuid, uuid), _copy_work(assignments, uuid, uuid, timestamptz, text), _off_days(uuid, uuid[]),
  assignment_editor(uuid), change_assignment(uuid, text, text, text, numeric, date, uuid[], text, text), delete_assignment(uuid), stop_assignment(uuid, boolean), give_student_date(uuid, uuid, date), copy_assignment(uuid, uuid, int) from public, anon, authenticated;
grant execute on function assignment_editor(uuid), change_assignment(uuid, text, text, text, numeric, date, uuid[], text, text), delete_assignment(uuid), stop_assignment(uuid, boolean), give_student_date(uuid, uuid, date), copy_assignment(uuid, uuid, int) to authenticated;
select _hand_functions_to_app();
