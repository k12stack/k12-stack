-- Work for some of a class, and a page that opens one step after another (2026-12-23).
-- Work order: docs/work-orders/2026-12-23-everyday-grading.md
--
-- 1. An assignment or a quiz goes to everyone in the class, or only to the students its teacher chose. The others never see
--    it, it is never missing for them, and it never counts in their average.
-- 2. Anything on the course page, or a whole unit, can wait for one thing before it: finish it, or score at least a number
--    on it. The student and the family see what is waiting and why. Work that is still closed to a student is never missing.
--    Only a grade the student can already see opens the next step, so a step never gives a held grade away. A teacher can let one student
--    go on. Work a student has started never closes again.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'everyday grading: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ===========================================================================
-- 1. Work for chosen students
-- ===========================================================================
alter table assignments add column only_some boolean not null default false;   -- true: only the students in assignment_students
create table assignment_students (
  id         uuid primary key default gen_random_uuid(),
  assignment uuid not null references assignments(id) on delete cascade,
  student    uuid not null references students(id),
  added_by   uuid references people(id),
  added_at   timestamptz not null default now()
);
select _org_table('assignment_students');
create unique index assignment_students_one on assignment_students (org_id, assignment, student);
create index on assignment_students (student);

create or replace function _assigned(a assignments, p_student uuid) returns boolean language sql stable security definer set search_path = public as $$
  select not a.only_some or exists (select 1 from assignment_students x where x.assignment = a.id and x.student = p_student)
$$;

-- Who an assignment is for. No list, or null: everyone.
create or replace function set_assignment_students(p_assignment uuid, p_students uuid[] default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; pick uuid[]; stays text;
begin
  select * into a from assignments where id = p_assignment for update;
  if a.id is null or not _teaches(a.class) then return refuse('learning.assignment.students', 'Only the class''s teachers choose who gets its work.', p_assignment::text); end if;
  if p_students is null then
    delete from assignment_students where assignment = a.id;
    update assignments set only_some = false where id = a.id;
    return jsonb_build_object('allowed', true, 'everyone', true);
  end if;
  pick := array(select distinct s from unnest(p_students) s where s is not null);
  if cardinality(pick) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Choose at least one student, or give it to everyone.'); end if;
  if exists (select 1 from unnest(pick) s where not exists (select 1 from class_enrollments e where e.class = a.class and e.student = s and (e.ends_on is null or e.ends_on >= current_date))) then
    return jsonb_build_object('allowed', false, 'reason', 'One of those students isn''t in this class.');
  end if;
  -- Work already turned in or graded stays with its student
  select string_agg(s.first_name || ' ' || s.last_name, ', ' order by s.last_name, s.first_name) into stays from students s
   where not s.id = any (pick) and (exists (select 1 from submissions x where x.assignment = a.id and x.student = s.id and x.attempt > 0)
      or exists (select 1 from quiz_attempts t where t.assignment = a.id and t.student = s.id)
      or exists (select 1 from grades g where g.assignment = a.id and g.student = s.id));
  if stays is not null then return jsonb_build_object('allowed', false, 'reason', format('%s already turned this in or has a grade on it. Keep them on the list, or excuse them.', stays)); end if;
  delete from assignment_students where assignment = a.id and not student = any (pick);
  insert into assignment_students (assignment, student, added_by) select a.id, s, current_person_id() from unnest(pick) s on conflict do nothing;
  update assignments set only_some = true where id = a.id;
  return jsonb_build_object('allowed', true, 'everyone', false, 'students', cardinality(pick));
end $$;

-- ===========================================================================
-- 2. What has to come first
-- ===========================================================================
alter table class_items add column after_item uuid references class_items(id) on delete set null,
                        add column after_percent numeric(5,2) check (after_percent > 0 and after_percent <= 100);
-- A unit points to an item and an item to its unit, so the key waits for the end when a private copy of the demo is made (0082)
alter table class_units add column after_item uuid references class_items(id) on delete set null deferrable initially immediate,
                        add column after_percent numeric(5,2) check (after_percent > 0 and after_percent <= 100);
create index if not exists class_items_assignment_idx on class_items (assignment) where assignment is not null;
create index on class_items (after_item) where after_item is not null;
create index on class_units (after_item) where after_item is not null;

-- A page or material the student marked done, and anything a teacher said may count as done
create table class_item_progress (
  id        uuid primary key default gen_random_uuid(),
  item      uuid not null references class_items(id) on delete cascade,
  student   uuid not null references students(id),
  done_at   timestamptz,                             -- the student pressed Mark as done
  passed_at timestamptz,                             -- the teacher let this student go on without it
  passed_by uuid references people(id)
);
select _org_table('class_item_progress');
create unique index class_item_progress_one on class_item_progress (org_id, item, student);
create index on class_item_progress (student);

select _legal_hold_guard_on(t) from unnest(array['assignment_students', 'class_item_progress']::regclass[]) t;
revoke all on assignment_students, class_item_progress from authenticated, anon;

-- Null when the step before is done for this student; otherwise what it is. `reason` says it in words.
create or replace function _step_waits(p_after uuid, p_percent numeric, p_student uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case
    when k.passed_at is not null then null
    when i.kind = 'work' and not _assigned(a, p_student) then null             -- not this student's work: nothing to wait for
    when not _item_open(i) then jsonb_build_object('reason', 'Opens later. The step before it isn''t posted yet.')
    when i.kind <> 'work' then case when k.done_at is null then jsonb_build_object('item', i.id, 'title', i.title, 'kind', i.kind, 'reason', format('Opens when you mark "%s" as done.', i.title)) end
    when coalesce(g.excused, false) and coalesce(g.released_at <= now(), false) then null
    when p_percent is null then
      case when coalesce(s.attempt, 0) = 0 and _seen_state(a.id, p_student) not in ('graded', 'excused') then jsonb_build_object('item', i.id, 'title', a.title, 'kind', a.kind,
        'reason', case when a.submission_type = 'online' then format('Opens when you turn in "%s".', a.title) else format('Opens when "%s" is graded.', a.title) end) end
    when g.score is not null and g.released_at <= now() and a.points > 0 and g.score / a.points * 100 >= p_percent then null
    else jsonb_build_object('item', i.id, 'title', a.title, 'kind', a.kind, 'percent', p_percent, 'reason', format('Opens when you score at least %s%% on "%s".', trim_scale(p_percent), a.title)) end
    from class_items i left join assignments a on a.id = i.assignment
    left join class_item_progress k on k.item = i.id and k.student = p_student
    left join grades g on g.assignment = a.id and g.student = p_student
    left join submissions s on s.assignment = a.id and s.student = p_student
   where i.id = p_after
$$;

-- What one thing on the page waits for: its unit's step first, then its own. Null: open. Started or graded work never closes again.
create or replace function _item_waits(i class_items, p_student uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when i.after_item is null and (i.unit is null or not exists (select 1 from class_units u where u.id = i.unit and u.after_item is not null)) then null
    when i.kind = 'work' and (exists (select 1 from submissions s where s.assignment = i.assignment and s.student = p_student)
                           or exists (select 1 from grades g where g.assignment = i.assignment and g.student = p_student)) then null
    else coalesce((select _step_waits(u.after_item, u.after_percent, p_student) from class_units u where u.id = i.unit and u.after_item is not null),
                  case when i.after_item is not null then _step_waits(i.after_item, i.after_percent, p_student) end) end
$$;
create or replace function _work_waits(p_assignment uuid, p_student uuid) returns jsonb
language sql stable security definer set search_path = public as $$ select _item_waits(i, p_student) from class_items i where i.assignment = p_assignment limit 1 $$;

-- Posted, for this student, and not waiting on anything
create or replace function _open_to(a assignments, p_student uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _visible(a) and _assigned(a, p_student) and _work_waits(a.id, p_student) is null
$$;
create or replace function _item_open_to(i class_items, p_student uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _item_open(i) and (i.kind <> 'work' or coalesce((select _assigned(a, p_student) from assignments a where a.id = i.assignment), false)) and _item_waits(i, p_student) is null
$$;

-- True when some step on the page would end up waiting for itself
create or replace function _steps_loop(p_class uuid) returns boolean language sql stable security definer set search_path = public as $$
  with recursive edge as (
      select id a, after_item b from class_items where class = p_class and after_item is not null
      union select i.id, u.after_item from class_items i join class_units u on u.id = i.unit where i.class = p_class and u.after_item is not null),
    walk as (select a, b from edge union select w.a, e.b from walk w join edge e on e.a = w.b)
  select exists (select 1 from walk where a = b)
$$;

-- True when p_from waits, by however many steps, for p_to
create or replace function _leads_to(p_from uuid, p_to uuid) returns boolean language sql stable security definer set search_path = public as $$
  with recursive walk as (select p_from i union
      select x.b from walk w join class_items i on i.id = w.i left join class_units u on u.id = i.unit cross join lateral (values (i.after_item), (u.after_item)) x(b) where x.b is not null)
  select exists (select 1 from walk where i = p_to)
$$;

-- What a thing on the page, or a unit, waits for. p_after null: nothing.
create or replace function set_next_step(p_item uuid default null, p_unit uuid default null, p_after uuid default null, p_percent numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare cls uuid; k class_items; a assignments;
begin
  if (p_item is null) = (p_unit is null) then return jsonb_build_object('allowed', false, 'reason', 'Choose one thing on the page, or one unit.'); end if;
  cls := coalesce((select class from class_items where id = p_item), (select class from class_units where id = p_unit));
  if cls is null or not _teaches(cls) then return _page_refuse(cls); end if;
  if p_after is not null then
    select * into k from class_items where id = p_after and class = cls;
    if k.id is null then return jsonb_build_object('allowed', false, 'reason', 'The step before has to be on this page.'); end if;
    if k.kind = 'heading' then return jsonb_build_object('allowed', false, 'reason', 'A heading can''t be finished. Choose a page, a material or work.'); end if;
    if p_percent is not null then
      if p_percent <= 0 or p_percent > 100 then return jsonb_build_object('allowed', false, 'reason', 'Enter a score from 1 to 100 percent.'); end if;
      select * into a from assignments where id = k.assignment;
      if a.id is null or coalesce(a.points, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Only work with points can ask for a score.'); end if;
    end if;
  end if;
  begin
    if p_item is not null then update class_items set after_item = p_after, after_percent = case when p_after is not null then p_percent end, updated_at = now() where id = p_item;
    else update class_units set after_item = p_after, after_percent = case when p_after is not null then p_percent end where id = p_unit; end if;
    if _steps_loop(cls) then raise exception using errcode = 'K1201', message = 'loop'; end if;
  exception when sqlstate 'K1201' then return jsonb_build_object('allowed', false, 'reason', 'That would leave a step waiting for itself. Choose something earlier.'); end;
  return jsonb_build_object('allowed', true);
end $$;

-- A student says a page or a material is done, or takes that back
create or replace function mark_item_done(p_item uuid, p_done boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i class_items; me uuid := current_student_id();
begin
  select * into i from class_items where id = p_item;
  if me is null or i.id is null or not _enrolled(i.class, me) or i.kind not in ('page', 'material') or not _item_open_to(i, me) then
    return jsonb_build_object('allowed', false, 'reason', 'That isn''t open to you.');
  end if;
  insert into class_item_progress (item, student, done_at) values (i.id, me, case when p_done then now() end)
  on conflict (org_id, item, student) do update set done_at = excluded.done_at;
  return jsonb_build_object('allowed', true, 'done', coalesce(p_done, false));
end $$;

-- The students one thing or one unit is still closed to, and why
create or replace function who_waits(p_item uuid default null, p_unit uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare cls uuid; af uuid; pc numeric; t text;
begin
  if p_item is not null then select class, after_item, after_percent, title into cls, af, pc, t from class_items where id = p_item;
  else select class, after_item, after_percent, title into cls, af, pc, t from class_units where id = p_unit; end if;
  if cls is null or not _teaches(cls) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers see who is waiting.'); end if;
  return jsonb_build_object('allowed', true, 'title', t, 'after', af,
    'after_title', (select coalesce(a.title, i.title) from class_items i left join assignments a on a.id = i.assignment where i.id = af), 'percent', pc,
    'waiting', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name,
          'score', (select round(g.score / nullif(a.points, 0) * 100, 1) from class_items i join assignments a on a.id = i.assignment join grades g on g.assignment = a.id and g.student = s.id where i.id = af)) order by s.last_name, s.first_name), '[]')
      from class_enrollments e join students s on s.id = e.student
     where e.class = cls and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date) and af is not null and _step_waits(af, pc, s.id) is not null),
    'let_on', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name) order by s.last_name, s.first_name), '[]')
      from class_item_progress k join students s on s.id = k.student where k.item = af and k.passed_at is not null));
end $$;

-- Count a step as done for one student, so what waits for it opens
create or replace function let_student_on(p_item uuid, p_student uuid, p_yes boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i class_items;
begin
  select * into i from class_items where id = p_item;
  if i.id is null or not _teaches(i.class) then return _page_refuse(i.class); end if;
  if not _enrolled(i.class, p_student) then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.'); end if;
  insert into class_item_progress (item, student, passed_at, passed_by) values (i.id, p_student, case when p_yes then now() end, case when p_yes then current_person_id() end)
  on conflict (org_id, item, student) do update set passed_at = excluded.passed_at, passed_by = excluded.passed_by;
  perform write_audit('learning.step.let_on', 'Allowed', format('item %s student %s %s', i.id, p_student, case when p_yes then 'may go on' else 'waits again' end));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 3. Everywhere a student, a family or a count meets an assignment
-- ===========================================================================
drop policy assignments_read on assignments;
create policy assignments_read on assignments for select to authenticated
  using (_teaches(class) or _campus_learning(class, 'learning.campus.view') or (_enrolled(class, current_student_id()) and _open_to(assignments, current_student_id())));

select pg_temp.swap('_work_state(uuid,uuid)', $x$              when _due_for(a.id, p_student) < now() and a.submission_type = 'online' then 'missing'$x$,
  $x$              when not _assigned(a, p_student) then 'not_assigned'
              when _work_waits(a.id, p_student) is not null then 'not_open'
              when _due_for(a.id, p_student) < now() and a.submission_type = 'online' then 'missing'$x$);

-- The same words for a whole class at once (0410). Which work can be waiting is found once, so a class with no steps pays nothing.
select pg_temp.swap('_class_squares(uuid[],uuid)', $x$
  select a.class, a.id, e.student,$x$, $x$
  with steps as materialized (select i.assignment id from class_items i left join class_units u on u.id = i.unit
                               where i.class = any (p_classes) and i.assignment is not null and (i.after_item is not null or u.after_item is not null))
  select a.class, a.id, e.student,$x$);
select pg_temp.swap('_class_squares(uuid[],uuid)', $x$              when d.due < now() and a.submission_type = 'online' then 'missing'$x$,
  $x$              when a.id in (select id from steps) and _work_waits(a.id, e.student) is not null then 'not_open'
              when d.due < now() and a.submission_type = 'online' then 'missing'$x$);
select pg_temp.swap('_class_squares(uuid[],uuid)', $x$   where a.class = any (p_classes)$x$ || E'\n', $x$   where a.class = any (p_classes) and (not a.only_some or exists (select 1 from assignment_students x where x.assignment = a.id and x.student = e.student))$x$ || E'\n');

select pg_temp.swap('_class_average(uuid,uuid,boolean)', 'where a.class = p_class and _visible(a) and a.points > 0)', 'where a.class = p_class and _visible(a) and a.points > 0 and _assigned(a, p_student))');
select pg_temp.swap('learning_class_measures(jsonb)', $x$where a.class = any (mine.ids) and _visible(a) and$x$, $x$where a.class = any (mine.ids) and _visible(a) and _assigned(a, e.student) and _work_waits(a.id, e.student) is null and$x$);
select pg_temp.swap('learning_campus_measures(jsonb)', $x$where a.class in (select id from cl) and _visible(a) and$x$, $x$where a.class in (select id from cl) and _visible(a) and _assigned(a, e.student) and _work_waits(a.id, e.student) is null and$x$);

select pg_temp.swap('_work_open(assignments,uuid)', 'and _visible(a) and', 'and _open_to(a, p_student) and');
select pg_temp.swap('my_work_detail(uuid)', $x$  return _work_detail($x$, $x$  if _work_waits(a.id, me) is not null then return jsonb_build_object('allowed', false, 'waits', true, 'reason', _work_waits(a.id, me) ->> 'reason'); end if;
  return _work_detail($x$);
select pg_temp.swap('my_work_detail(uuid)', 'not _visible(a) or', 'not _visible(a) or not _assigned(a, me) or');
select pg_temp.swap('family_work_detail(uuid,uuid)', 'not _visible(a) or', 'not _visible(a) or not _assigned(a, p_student) or');
select pg_temp.swap('family_work_detail(uuid,uuid)', $x$  return _work_detail($x$, $x$  if _work_waits(a.id, p_student) is not null then return jsonb_build_object('allowed', false, 'waits', true, 'reason', _work_waits(a.id, p_student) ->> 'reason'); end if;
  return _work_detail($x$);
do $do$ declare f text; begin
  foreach f in array array['my_quiz(uuid)', 'start_quiz(uuid,text)'] loop
    perform pg_temp.swap(f::regprocedure, 'not _visible(a) or not _enrolled(a.class, me)', 'not _visible(a) or not _assigned(a, me) or not _enrolled(a.class, me)');
    perform pg_temp.swap(f::regprocedure, $x$  perform _quiz_time_sweep(a.id, me);$x$, $x$  if _work_waits(a.id, me) is not null then return jsonb_build_object('allowed', false, 'waits', true, 'reason', _work_waits(a.id, me) ->> 'reason'); end if;
  perform _quiz_time_sweep(a.id, me);$x$);
  end loop;
end $do$;
-- A student opens an outside tool only when its assignment is for them and waits for nothing
select pg_temp.swap('lti_begin_launch(uuid)', $x$  elsif st is not null and _enrolled(l.class, st) then$x$,
  $x$  elsif st is not null and _enrolled(l.class, st) and (l.assignment is null or (select _assigned(a, st) and _work_waits(a.id, st) is null from assignments a where a.id = l.assignment)) then$x$);

-- Files: only on something open to that student
select pg_temp.swap('_class_file_shown(learning_files,uuid,boolean)', 'where a.class = f.class and _visible(a) and a.files @> x)', 'where a.class = f.class and a.files @> x and _open_to(a, p_student))');
select pg_temp.swap('_class_file_shown(learning_files,uuid,boolean)', 'and i.files @> x and _item_open(i))', 'and i.files @> x and _item_open_to(i, p_student))');

-- Staff lists: only the students the work is for
select pg_temp.swap('_grading_desk_body(uuid)', $x$     where e.class = a.class and e.starts_on$x$, $x$     where e.class = a.class and _assigned(a, st.id) and e.starts_on$x$);
select pg_temp.swap('_grading_desk_body(uuid)', $x$'released', a.grades_released_at is not null,$x$, $x$'released', a.grades_released_at is not null, 'only_some', a.only_some,$x$);
select pg_temp.swap('_quiz_results_body(uuid)', $x$     where e.class = a.class and e.starts_on$x$, $x$     where e.class = a.class and _assigned(a, s.id) and e.starts_on$x$);
select pg_temp.swap('my_grading_queue()', $x$                           where e.class = a.class and e.starts_on$x$, $x$                           where e.class = a.class and _assigned(a, e.student) and e.starts_on$x$);
select pg_temp.swap('_class_gradebook_body(uuid)', $x$'released', a.grades_released_at is not null,$x$, $x$'released', a.grades_released_at is not null, 'only_some', a.only_some,
        'for', case when a.only_some then (select coalesce(jsonb_agg(x.student), '[]') from assignment_students x where x.assignment = a.id) end,$x$);
select pg_temp.swap('grade_work(uuid,uuid,numeric,text,jsonb,boolean,boolean,jsonb)', $x$  if p_rubric is not null and p_rubric <> '{}'$x$, $x$  if not _assigned(a, p_student) then return jsonb_build_object('allowed', false, 'reason', 'This work isn''t for that student. Add them to it first.'); end if;
  if p_rubric is not null and p_rubric <> '{}'$x$);
select pg_temp.swap('set_override(uuid,uuid,timestamp with time zone,integer,text)', $x$  if p_due_at is null and$x$, $x$  if not _assigned(a, p_student) then return jsonb_build_object('allowed', false, 'reason', 'This work isn''t for that student. Add them to it first.'); end if;
  if p_due_at is null and$x$);

-- The page. Something that waits shows its title and what opens it, and nothing it holds
create or replace function _step_json(p_after uuid, p_percent numeric) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('item', i.id, 'title', coalesce(a.title, i.title), 'kind', coalesce(a.kind, i.kind), 'percent', p_percent)
    from class_items i left join assignments a on a.id = i.assignment where i.id = p_after
$$;
select pg_temp.swap('_item_json(class_items,text,uuid)', $x$left join curriculum_items m on m.id = i.material$x$,
  $x$left join curriculum_items m on m.id = i.material and (p_student is null or _item_waits(i, p_student) is null)
      cross join lateral (select case when p_student is not null then _item_waits(i, p_student) end as waits) w$x$);
select pg_temp.swap('_item_json(class_items,text,uuid)', $x$'publish_at', coalesce(a.publish_at, i.publish_at), 'open', _item_open(i))$x$,
  $x$'publish_at', coalesce(a.publish_at, i.publish_at), 'open', _item_open(i) and w.waits is null)
    || case when p_student is null then jsonb_build_object('after', _step_json(i.after_item, i.after_percent))
            else jsonb_build_object('waits', w.waits, 'done', exists (select 1 from class_item_progress k where k.item = i.id and k.student = p_student and k.done_at is not null)) end$x$);
select pg_temp.swap('_item_json(class_items,text,uuid)', $x$'body', i.body, 'files', i.files, 'links', i.links,$x$,
  $x$'body', case when w.waits is null then i.body end, 'files', case when w.waits is null then i.files else '[]' end, 'links', case when w.waits is null then i.links else '[]' end,$x$);
select pg_temp.swap('_item_json(class_items,text,uuid)', $x$'submission_type', a.submission_type, 'files', a.files, 'links', a.links,$x$,
  $x$'submission_type', a.submission_type, 'files', case when w.waits is null then a.files else '[]' end, 'links', case when w.waits is null then a.links else '[]' end,
         'only_some', case when p_student is null then a.only_some end,$x$);
select pg_temp.swap('_class_page(uuid,text,uuid)', '(staff.yes or _item_open(i))', '(staff.yes or (_item_open(i) and (i.kind <> ''work'' or coalesce((select _assigned(a, p_student) from assignments a where a.id = i.assignment), false))))');
select pg_temp.swap('_class_page(uuid,text,uuid)', $x$'open', _unit_open(u),$x$, $x$'open', _unit_open(u),
                'after', case when staff.yes then _step_json(u.after_item, u.after_percent) end, 'waits', case when not staff.yes and u.after_item is not null then _step_waits(u.after_item, u.after_percent, p_student) end,$x$);
select pg_temp.swap('_class_page(uuid,text,uuid)', '(staff.yes or _visible(a)) and not exists', '(staff.yes or (_visible(a) and _assigned(a, p_student))) and not exists');
select pg_temp.swap('_class_page(uuid,text,uuid)', $x$'status', a.status, 'submission_type', a.submission_type,$x$, $x$'status', a.status, 'submission_type', a.submission_type, 'only_some', case when staff.yes then a.only_some end,$x$);

-- Moving things about may not leave a step waiting for itself
select pg_temp.swap('arrange_class_page(uuid,uuid[],jsonb)', $x$    update class_items i set position = x.n, unit = (x.e ->> 'unit')::uuid from jsonb_array_elements(p_items) with ordinality x(e, n) where i.id = (x.e ->> 'id')::uuid and i.class = p_class;$x$, $x$    begin
      update class_items i set position = x.n, unit = (x.e ->> 'unit')::uuid from jsonb_array_elements(p_items) with ordinality x(e, n) where i.id = (x.e ->> 'id')::uuid and i.class = p_class;
      if _steps_loop(p_class) then raise exception using errcode = 'K1201', message = 'loop'; end if;
    exception when sqlstate 'K1201' then return jsonb_build_object('allowed', false, 'reason', 'That would leave a step waiting for itself. Change what it waits for first.'); end;$x$);
select pg_temp.swap('save_class_item(uuid,text,text,uuid,text,jsonb,jsonb,uuid,uuid,boolean,timestamp with time zone,uuid)', $x$  else
    update class_items set unit = p_unit,$x$, $x$  else
    if exists (select 1 from class_items i where i.id = p_id and i.unit is distinct from p_unit) and p_unit is not null
       and exists (select 1 from class_units u where u.id = p_unit and (u.after_item = p_id or _leads_to(u.after_item, p_id))) then
      return jsonb_build_object('allowed', false, 'reason', 'That unit waits for this. Change what the unit waits for first.');
    end if;
    update class_items set unit = p_unit,$x$);

-- A copied class keeps its steps. Who the work was for does not come along: those students are in the other class
select pg_temp.swap('copy_class(uuid,uuid,integer)', $x$  update course_imports set counts =$x$, $x$  update class_items n set after_item = m.id, after_percent = o.after_percent from class_items o, class_items m
   where n.class = p_to and o.class = p_from and n.source_id = 'copy:' || o.id and n.after_item is null and m.class = p_to and m.source_id = 'copy:' || o.after_item;
  update class_units n set after_item = m.id, after_percent = o.after_percent from class_units o, class_items m
   where n.class = p_to and o.class = p_from and n.source_id = 'copy:' || o.id and n.after_item is null and m.class = p_to and m.source_id = 'copy:' || o.after_item;
  update course_imports set counts =$x$);

revoke all on function _assigned(assignments, uuid), _step_waits(uuid, numeric, uuid), _item_waits(class_items, uuid), _work_waits(uuid, uuid), _item_open_to(class_items, uuid), _steps_loop(uuid), _leads_to(uuid, uuid), _step_json(uuid, numeric)
  from public, anon, authenticated;
revoke all on function _open_to(assignments, uuid), set_assignment_students(uuid, uuid[]), set_next_step(uuid, uuid, uuid, numeric), mark_item_done(uuid, boolean), who_waits(uuid, uuid), let_student_on(uuid, uuid, boolean) from public, anon;
grant execute on function _open_to(assignments, uuid), set_assignment_students(uuid, uuid[]), set_next_step(uuid, uuid, uuid, numeric), mark_item_done(uuid, boolean), who_waits(uuid, uuid), let_student_on(uuid, uuid, boolean) to authenticated;
select _hand_functions_to_app();
