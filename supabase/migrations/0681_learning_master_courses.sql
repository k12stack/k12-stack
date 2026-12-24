-- Master courses: one course's pages, units, assignments, quizzes and rubrics that classes follow (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-district-tests-and-master-courses.md
--
-- A master course is a class page with no campus, no term and no students (status 'district', 0680), so the curriculum office
-- builds it with the screens teachers use: Course pages, the gradebook's New assignment, Quizzes, Rubrics and Bring in a course.
-- What is on its page is what classes get. Nothing moves until the office presses Send the changes, which says first what
-- will change and in how many classes.
--
--   * New things arrive as drafts, with no due date, for the teacher to post.
--   * A thing the teacher changed stays as they made it and stops following, until they take the district's version back.
--   * Work a student has started or been graded on, and a page a student marked done, never changes and never goes away.
--   * A thing the office takes off the master goes from a class only while it is an untouched draft there.
--
-- What was sent is remembered as a fingerprint (SHA-256) of its words, so whether a teacher changed something is read from the
-- thing itself, whichever screen or import changed it. Due dates, posting, category and place on the page are the class's own.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'master courses: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table master_courses (
  class       uuid primary key references classes(id),
  created_by  uuid not null references people(id),
  created_at  timestamptz not null default now(),
  sent_at     timestamptz,
  sent_by     uuid references people(id),
  put_away_at timestamptz
);
select _org_table('master_courses');

create table class_follows (
  class         uuid primary key references classes(id),     -- a class follows one master course at a time
  master        uuid not null references classes(id),            -- the master course: a class that has a row in master_courses. A copy of a district maps classes
  started_at    timestamptz not null default now(),
  started_by    uuid references people(id),
  stopped_at    timestamptz,
  stopped_by    uuid references people(id),
  waiting_since timestamptz,                                 -- it has something on the way
  got_at        timestamptz,                                 -- when it last got something new
  seen_at       timestamptz                                  -- when its teacher last looked
);
select _org_table('class_follows');
create index on class_follows (master);

-- One thing of the master and the class's copy of it. A copy the teacher took off is null, and isn't sent again.
create table followed_parts (
  id        uuid primary key default gen_random_uuid(),
  class     uuid not null references classes(id),
  master    uuid not null references classes(id),
  kind      text not null,                                   -- unit, page, heading, material, work or quiz
  title     text not null,
  from_unit uuid references class_units(id) on delete set null,
  from_item uuid references class_items(id) on delete set null,
  unit      uuid references class_units(id) on delete set null,
  item      uuid references class_items(id) on delete set null,
  work      uuid references assignments(id),
  sent      text not null check (sent ~ '^[0-9a-f]{64}$'),
  sent_at   timestamptz not null default now()
);
select _org_table('followed_parts');
create unique index followed_parts_unit on followed_parts (org_id, class, from_unit);
create unique index followed_parts_item on followed_parts (org_id, class, from_item);
create index on followed_parts (from_unit);
create index on followed_parts (from_item);
create index on followed_parts (unit);
create index on followed_parts (item);
create index on followed_parts (work);

select _legal_hold_guard_on(t) from unnest(array['master_courses', 'class_follows', 'followed_parts']::regclass[]) t;
revoke all on master_courses, class_follows, followed_parts from authenticated, anon;

-- ===========================================================================
-- 1. What a thing says, as a fingerprint
-- ===========================================================================
-- When a unit was named, so a new name waits for Send like everything else
alter table class_units add column named_at timestamptz not null default now();
create function _unit_named() returns trigger language plpgsql set search_path = public as $$
begin
  if (new.title, new.summary) is distinct from (old.title, old.summary) then new.named_at := now(); end if;
  return new;
end $$;
create trigger unit_named before update on class_units for each row execute function _unit_named();
-- Ids are written as the TEKS code, the bank or the material they stand for, so a private copy of the demo reads the same (0403)
create or replace function _said(j jsonb) returns text language plpgsql stable security definer set search_path = public as $$
declare t text := coalesce(j, 'null')::text; x text; w text;
begin
  for x in select distinct m[1] from regexp_matches(t, '([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})', 'g') m loop
    select coalesce((select framework || ' ' || code from standards where id = x::uuid), (select 'bank ' || title from question_banks where id = x::uuid), (select 'material ' || title from curriculum_items where id = x::uuid)) into w;
    if w is not null then t := replace(t, x, w); end if;
  end loop;
  return encode(sha256(convert_to(t, 'UTF8')), 'hex');
end $$;
create or replace function _files_said(p jsonb) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_array(f ->> 'name', f ->> 'sha256') order by n), '[]') from jsonb_array_elements(case when jsonb_typeof(p) = 'array' then p else '[]' end) with ordinality e(f, n)
$$;
create or replace function _unit_said(u class_units) returns text language sql stable security definer set search_path = public as $$
  select _said(jsonb_build_array(trim(u.title), coalesce(trim(u.summary), '')))
$$;
create or replace function _item_said(i class_items) returns text language sql stable security definer set search_path = public as $$
  select _said(case when i.kind <> 'work' then jsonb_build_array(i.kind, trim(i.title), coalesce(i.body, ''), i.links, i.material, _files_said(i.files))
    else (select jsonb_build_array(a.kind, trim(a.title), coalesce(trim(a.instructions), ''), trim_scale(a.points), (select coalesce(jsonb_agg(s order by s), '[]') from (select x.framework || ' ' || x.code s from standards x where x.id = any (a.standards)) y),
                a.submission_type, a.late_allowed, a.links, a.rubric, _files_said(a.files))
              || case when z.assignment is null then '[]'::jsonb else jsonb_build_array(z.minutes, z.attempts, z.keep, z.shuffle_questions, z.shuffle_choices, z.show, z.code,
                   (select coalesce(jsonb_agg((q - 'files' - 'from') || jsonb_build_object('files', _files_said(q -> 'files')) order by n), '[]') from jsonb_array_elements(z.items) with ordinality e(q, n))) end
            from assignments a left join quizzes z on z.assignment = a.id where a.id = i.assignment) end)
$$;
create or replace function _item_begun(i class_items) returns boolean language sql stable security definer set search_path = public as $$
  select case when i.kind = 'work' then _work_begun(i.assignment) else exists (select 1 from class_item_progress k where k.item = i.id and k.done_at is not null) end
$$;
-- When a thing in a master was last changed
create or replace function _item_changed(i class_items) returns timestamptz language sql stable security definer set search_path = public as $$
  select greatest(i.updated_at, (select greatest(a.updated_at, z.updated_at) from assignments a left join quizzes z on z.assignment = a.id where a.id = i.assignment))
$$;
-- Why a thing in a master can't go to classes yet
create or replace function _item_blocked(i class_items) returns text language sql stable security definer set search_path = public as $$
  select case when i.kind = 'material' and not exists (select 1 from curriculum_items m where m.id = i.material and m.status = 'active' and m.tier = 'district') then 'This material isn''t in the district''s library, so teachers can''t open it.'
              when i.kind = 'work' then (select case when coalesce(z.items, '[]') = '[]' then 'This quiz has no questions yet.'
                     when exists (select 1 from jsonb_array_elements(z.items) q left join question_banks b on b.id::text = q -> 'draw' ->> 'bank' where q ? 'draw' and not coalesce(b.shared and b.retired_at is null, false)) then 'This quiz draws from a question bank that isn''t shared with teachers.' end
                   from quizzes z where z.assignment = i.assignment) end
$$;

-- ===========================================================================
-- 2. What sending would do
-- ===========================================================================
-- One row for each thing and each class: new, change, same, kept (the teacher changed it), begun (a student has started it),
-- off (the teacher took it off), blocked, and for what the master no longer has: remove or stays.
create or replace function _master_plan(p_master uuid, p_class uuid default null) returns table(class uuid, kind text, title text, ord int, from_id uuid, part uuid, print text, changed_at timestamptz, what text, why text)
language sql stable security definer set search_path = public set jit = off as $$
  with f as materialized (select w.class from class_follows w join classes c on c.id = w.class and c.status = 'active' where w.master = p_master and w.stopped_at is null and (p_class is null or w.class = p_class)),
  m as materialized (
    select 'unit'::text kind, u.title, (row_number() over (order by u.position, u.created_at))::int ord, u.id from_id, _unit_said(u) print, u.named_at changed_at, null::text why from class_units u where u.class = p_master
    union all
    select coalesce(nullif(a.kind, 'work'), i.kind), coalesce(a.title, i.title), 1000 * coalesce(u.position, 0) + 100000 + i.position, i.id, _item_said(i), _item_changed(i), _item_blocked(i)
      from class_items i left join assignments a on a.id = i.assignment left join class_units u on u.id = i.unit where i.class = p_master),
  x as (select f.class, m.*, p.id part, p.sent, p.unit, p.item from f cross join m left join followed_parts p on p.class = f.class and coalesce(p.from_unit, p.from_item) = m.from_id)
  select x.class, x.kind, x.title, x.ord, x.from_id, x.part, x.print, x.changed_at,
         case when x.why is not null then 'blocked' when x.part is null then 'new' when x.unit is null and x.item is null then 'off' when x.sent = x.print then 'same'
              when x.item is not null and (select _item_begun(i) from class_items i where i.id = x.item) then 'begun'
              when x.sent <> coalesce((select _item_said(i) from class_items i where i.id = x.item), (select _unit_said(u) from class_units u where u.id = x.unit)) then 'kept' else 'change' end, x.why
    from x
  union all
  select p.class, p.kind, p.title, 900000, null, p.id, null, null,
         case when p.item is not null then (select case when not _item_begun(i) and _item_said(i) = p.sent and (case when i.kind = 'work' then (select a.status = 'draft' from assignments a where a.id = i.assignment) else not i.published end) then 'remove' else 'stays' end from class_items i where i.id = p.item)
              else (select case when not u.published and _unit_said(u) = p.sent and not exists (select 1 from class_items i where i.unit = u.id
                      and not exists (select 1 from followed_parts y join class_items yi on yi.id = y.item where y.item = i.id and y.from_item is null and y.sent = _item_said(yi) and not _item_begun(yi)
                                        and (case when yi.kind = 'work' then (select a.status = 'draft' from assignments a where a.id = yi.assignment) else not yi.published end))) then 'remove' else 'stays' end from class_units u where u.id = p.unit) end, null
    from followed_parts p join f on f.class = p.class where p.master = p_master and p.from_unit is null and p.from_item is null and (p.item is not null or p.unit is not null)
$$;

-- ===========================================================================
-- 3. Sending
-- ===========================================================================
-- One thing of the master into one class: made new, or written over the copy it has
create or replace function _master_put(p_class uuid, p_master uuid, p_from uuid, p_part uuid, p_print text) returns void
language plpgsql security definer set search_path = public as $$
declare u class_units; i class_items; a assignments; z quizzes; p followed_parts; nu uuid; ni uuid; na uuid; who_ uuid; k text; files_ jsonb;
begin
  select * into p from followed_parts where id = p_part;
  select * into u from class_units where id = p_from and class = p_master;
  if u.id is not null then
    if p.unit is not null then update class_units set title = u.title, summary = u.summary where id = p.unit; nu := p.unit;
    else insert into class_units (class, title, summary, position) values (p_class, u.title, u.summary, coalesce((select max(position) + 1 from class_units where class = p_class), 1)) returning id into nu; end if;
    insert into followed_parts (class, master, kind, title, from_unit, unit, sent) values (p_class, p_master, 'unit', u.title, u.id, nu, p_print)
      on conflict (org_id, class, from_unit) do update set title = excluded.title, unit = excluded.unit, sent = excluded.sent, sent_at = now();
    return;
  end if;
  select * into i from class_items where id = p_from and class = p_master;
  if i.id is null then return; end if;
  who_ := coalesce((select person from class_staff s where s.class = p_class and s.role = 'teacher' and (s.ends_on is null or s.ends_on >= current_date) order by s.starts_on, s.id limit 1), (select created_by from master_courses where class = p_master));
  k := i.kind;
  if i.kind = 'work' then
    select * into a from assignments where id = i.assignment; k := case when a.kind = 'quiz' then 'quiz' else 'work' end;
    files_ := coalesce(_adopt_files(a.files, p_class, true), '[]');
    na := p.work;
    if na is not null then
      update assignments set title = a.title, instructions = a.instructions, points = a.points, standards = a.standards, submission_type = a.submission_type, late_allowed = a.late_allowed, links = a.links, files = files_,
        rubric = a.rubric, rubric_from = a.rubric_from, source_item = a.source_item where id = na;
    else
      insert into assignments (class, title, instructions, category, points, status, standards, late_allowed, created_by, submission_type, source_item, links, files, kind, rubric, rubric_from)
      values (p_class, a.title, a.instructions, (select _category_like(p_class, g.name) from grading_categories g where g.id = a.category), a.points, 'draft', a.standards, a.late_allowed, who_, a.submission_type, a.source_item, a.links, files_, a.kind, a.rubric, a.rubric_from) returning id into na;
    end if;
    if a.kind = 'quiz' then
      select * into z from quizzes where assignment = a.id;
      insert into quizzes (assignment, items, minutes, attempts, keep, shuffle_questions, shuffle_choices, show, code) values (na, _items_for(z.items, p_class), z.minutes, z.attempts, z.keep, z.shuffle_questions, z.shuffle_choices, z.show, z.code)
      on conflict (assignment) do update set items = excluded.items, minutes = excluded.minutes, attempts = excluded.attempts, keep = excluded.keep, shuffle_questions = excluded.shuffle_questions, shuffle_choices = excluded.shuffle_choices, show = excluded.show, code = excluded.code, updated_at = now();
    end if;
  else files_ := coalesce(_adopt_files(i.files, p_class, true), '[]'); end if;
  ni := p.item;
  if ni is not null then update class_items set title = i.title, body = i.body, links = i.links, files = case when i.kind = 'work' then '[]' else files_ end, material = i.material, updated_at = now() where id = ni;
  else
    -- In the class's copy of its unit, or at the top when the teacher took that unit off. Work already placed keeps its place.
    if na is not null then select id into ni from class_items where assignment = na; end if;
    if ni is null then
      select y.unit into nu from followed_parts y where y.class = p_class and y.from_unit = i.unit;
      insert into class_items (class, unit, position, kind, title, body, files, links, assignment, material, created_by)
      values (p_class, nu, coalesce((select max(position) + 1 from class_items where class = p_class and unit is not distinct from nu), 1), i.kind, coalesce(a.title, i.title), i.body, case when i.kind = 'work' then '[]' else files_ end, i.links, na, i.material, who_) returning id into ni;
    end if;
  end if;
  insert into followed_parts (class, master, kind, title, from_item, item, work, sent) values (p_class, p_master, k, coalesce(a.title, i.title), i.id, ni, na, p_print)
    on conflict (org_id, class, from_item) do update set title = excluded.title, item = excluded.item, work = excluded.work, sent = excluded.sent, sent_at = now();
end $$;

-- Everything waiting for one class. What the office changed after p_before waits for the next time it presses Send.
-- p_plan: this class's rows of the plan, worked out for many classes at once. A copy is looked at again just before it is
-- written over, since a teacher or a student may have touched it since.
create or replace function _master_send(p_class uuid, p_before timestamptz, p_plan jsonb default null) returns int
language plpgsql security definer set search_path = public as $$
declare w class_follows; r record; n int := 0; fresh boolean := false; p followed_parts;
begin
  select * into w from class_follows where class = p_class for update;
  if w.class is null or w.stopped_at is not null then return 0; end if;
  p_plan := coalesce(p_plan, (select jsonb_agg(to_jsonb(x) order by x.ord, x.from_id) from _master_plan(w.master, p_class) x where x.what in ('new', 'change', 'remove')));
  for r in select x.* from jsonb_array_elements(coalesce(p_plan, '[]')) with ordinality e(j, o), jsonb_to_record(e.j) x(what text, from_id uuid, part uuid, print text, changed_at timestamptz) where x.changed_at is null or x.changed_at <= p_before order by e.o loop
    if r.what in ('change', 'remove') then
      select * into p from followed_parts where id = r.part;
      continue when p.id is null or p.item is not null and (select _item_begun(i) or _item_said(i) <> p.sent from class_items i where i.id = p.item) or p.unit is not null and (select _unit_said(u) <> p.sent from class_units u where u.id = p.unit);
      -- Posted since the plan was made: students have it, so it stays
      continue when r.what = 'remove' and (exists (select 1 from class_items i left join assignments a on a.id = i.assignment where i.id = p.item and case when i.kind = 'work' then a.status <> 'draft' else i.published end)
        or exists (select 1 from class_units u where u.id = p.unit and u.published));
    end if;
    if r.what = 'remove' then
      begin
        if p.work is not null then
          update followed_parts set work = null, item = null where id = p.id;
          if not _drop_work(p.work) then raise exception using errcode = 'K1202', message = 'kept'; end if;
        elsif p.item is not null then delete from class_items where id = p.item;
        else
          if exists (select 1 from class_items where unit = p.unit) then raise exception using errcode = 'K1202', message = 'kept'; end if;
          delete from class_units where id = p.unit;
        end if;
        delete from followed_parts where id = p.id;
      exception when sqlstate 'K1202' or sqlstate 'P0001' or foreign_key_violation then continue; end;      -- something holds it: it stays with the class
    else perform _master_put(p_class, w.master, r.from_id, r.part, r.print); fresh := fresh or r.what = 'new'; end if;
    n := n + 1;
  end loop;
  -- A unit whose last things just went goes too
  begin
    for p in select * from followed_parts q where q.class = p_class and q.master = w.master and q.from_unit is null and q.unit is not null loop
      delete from class_units u where u.id = p.unit and not u.published and _unit_said(u) = p.sent and not exists (select 1 from class_items i where i.unit = u.id);
    end loop;
    delete from followed_parts q where q.class = p_class and q.from_unit is null and q.from_item is null and q.unit is null and q.item is null;
  exception when sqlstate 'P0001' then null; end;
  if fresh then     -- what has to come first, for things that just came
    update class_items n set after_item = y.item, after_percent = o.after_percent from followed_parts x join class_items o on o.id = x.from_item join followed_parts y on y.class = x.class and y.from_item = o.after_item
     where x.class = p_class and n.id = x.item and n.after_item is null and x.sent_at >= now() and y.item is not null and not _leads_to(y.item, n.id);
    update class_units n set after_item = y.item, after_percent = o.after_percent from followed_parts x join class_units o on o.id = x.from_unit join followed_parts y on y.class = x.class and y.from_item = o.after_item
     where x.class = p_class and n.id = x.unit and n.after_item is null and x.sent_at >= now() and y.item is not null and not exists (select 1 from class_items i where i.unit = n.id and _leads_to(y.item, i.id));
  end if;
  update class_follows set waiting_since = null, got_at = case when n > 0 then now() else got_at end where class = p_class;
  return n;
end $$;
create or replace function _master_send_some(p_seconds numeric, p_master uuid default null) returns int
language plpgsql security definer set search_path = public set jit = off as $$
declare m record; r record; n int := 0; stop timestamptz := clock_timestamp() + make_interval(secs => p_seconds);
begin
  for m in select x.class, x.sent_at from master_courses x where x.sent_at is not null and x.put_away_at is null and (p_master is null or x.class = p_master)
             and exists (select 1 from class_follows w where w.master = x.class and w.waiting_since is not null and w.stopped_at is null) order by x.sent_at loop
    for r in with pl as materialized (select x.class, jsonb_agg(to_jsonb(x) order by x.ord, x.from_id) rows_ from _master_plan(m.class) x where x.what in ('new', 'change', 'remove') group by x.class)
        select w.class, coalesce(pl.rows_, '[]') plan from class_follows w left join pl on pl.class = w.class
         where w.master = m.class and w.waiting_since is not null and w.stopped_at is null order by w.waiting_since, w.class loop
      if clock_timestamp() > stop then return n; end if;
      perform _master_send(r.class, m.sent_at, r.plan); n := n + 1;
    end loop;
  end loop;
  return n;
end $$;
select pg_temp.swap('_district_sweep()', $x$  if exists (select 1 from quiz_remarks)$x$, $x$  if exists (select 1 from class_follows where waiting_since is not null) then n := n + _master_send_some(30); end if;
  if exists (select 1 from quiz_remarks)$x$);

-- ===========================================================================
-- 4. The office's steps, and a teacher's
-- ===========================================================================
create or replace function create_master_course(p_title text, p_course uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare cls uuid; ttl text := left(trim(coalesce(p_title, '')), 200);
begin
  if not _writes_curriculum() then return _district_refuse('learning.master_course.save', p_title); end if;
  if ttl = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the master course.'); end if;
  if not exists (select 1 from courses where id = p_course and active) then return jsonb_build_object('allowed', false, 'reason', 'Choose a course from the district''s list.'); end if;
  cls := _district_class(p_course, ttl);
  insert into master_courses (class, created_by) values (cls, current_person_id());
  perform write_audit('learning.master_course.save', 'Allowed', format('master course %s started', cls));
  return jsonb_build_object('allowed', true, 'id', cls);
end $$;

-- A class that follows nothing, unless its own teacher stopped on purpose
create or replace function _may_be_added(p_class uuid) returns boolean language sql stable security definer set search_path = public as $$
  select not exists (select 1 from class_follows f where f.class = p_class and (f.stopped_at is null or exists (select 1 from class_staff s where s.class = f.class and s.person = f.stopped_by)))
$$;
-- This year's classes of its course follow it: at one campus, or everywhere
create or replace function add_master_followers(p_master uuid, p_campus uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare n int; m master_courses;
begin
  select * into m from master_courses where class = p_master for update;
  if m.class is null or not _writes_curriculum() then return _district_refuse('learning.master_course.follow', p_master::text); end if;
  if m.put_away_at is not null then return jsonb_build_object('allowed', false, 'reason', 'This master course was put away.'); end if;
  insert into class_follows (class, master, started_by, waiting_since)
    select c.id, m.class, current_person_id(), case when m.sent_at is not null then now() end from classes c join academic_sessions s on s.id = c.session
     where c.status = 'active' and c.course = (select course from classes where id = m.class) and s.ends_on >= current_date and (p_campus is null or c.campus = p_campus) and _may_be_added(c.id)
    on conflict (class) do update set master = excluded.master, started_at = now(), started_by = excluded.started_by, stopped_at = null, stopped_by = null, waiting_since = excluded.waiting_since;
  get diagnostics n = row_count;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'No other class of this course is there to add. Each one follows a master course already, or its teacher stopped on purpose.'); end if;
  perform write_audit('learning.master_course.follow', 'Allowed', format('master course %s, %s classes added', m.class, n));
  if m.sent_at is not null then perform _master_send_some(4, m.class); end if;
  return jsonb_build_object('allowed', true, 'added', n, 'say', _n_words(n, 'class follows it now.', 'classes follow it now.') || case when m.sent_at is null then ' They get nothing until you press Send the changes.' else ' They get what you last sent.' end);
end $$;

-- A teacher joins their own class to the master of its course, or comes back to it
create or replace function follow_master_course(p_class uuid, p_master uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m master_courses; n int := 0; c classes;
begin
  select * into c from classes where id = p_class;
  if c.id is null or c.status <> 'active' or not _teaches(c.id) then return refuse('learning.master_course.follow', 'Only the class''s teachers choose what it follows.', p_class::text); end if;
  select * into m from master_courses where class = p_master and put_away_at is null;
  if m.class is null or (select course from classes where id = m.class) <> c.course then return jsonb_build_object('allowed', false, 'reason', 'Choose the master course of this class''s own course.'); end if;
  insert into class_follows (class, master, started_by) values (c.id, m.class, current_person_id())
    on conflict (class) do update set master = excluded.master, started_at = now(), started_by = excluded.started_by, stopped_at = null, stopped_by = null;
  if m.sent_at is not null then n := _master_send(c.id, m.sent_at); end if;
  perform write_audit('learning.master_course.follow', 'Allowed', format('class %s follows %s', c.id, m.class));
  return jsonb_build_object('allowed', true, 'got', n, 'say', case when n > 0 then format('%s came in as drafts for you to post.', _n_words(n, 'thing', 'things')) when m.sent_at is null then 'Your class follows it now. Nothing has been sent yet.' else 'Your class follows it now.' end);
end $$;

create or replace function stop_following(p_class uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not (_teaches(p_class) or _writes_curriculum()) then return refuse('learning.master_course.follow', 'Only the class''s teachers and Curriculum and Instruction choose what it follows.', p_class::text); end if;
  update class_follows set stopped_at = now(), stopped_by = current_person_id(), waiting_since = null where class = p_class and stopped_at is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'This class isn''t following a master course.'); end if;
  perform write_audit('learning.master_course.follow', 'Allowed', format('class %s stopped', p_class));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function send_master_changes(p_master uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m master_courses; all_ int; n int;
begin
  select * into m from master_courses where class = p_master for update;
  if m.class is null or not _writes_curriculum() then return _district_refuse('learning.master_course.send', p_master::text); end if;
  if m.put_away_at is not null then return jsonb_build_object('allowed', false, 'reason', 'This master course was put away.'); end if;
  if not exists (select 1 from class_follows where master = m.class and stopped_at is null) then return jsonb_build_object('allowed', false, 'reason', 'No class follows this yet.'); end if;
  update class_follows w set waiting_since = now() where w.master = m.class and w.stopped_at is null and w.class in (select x.class from _master_plan(m.class) x where x.what in ('new', 'change', 'remove'));
  get diagnostics all_ = row_count;
  if all_ = 0 then return jsonb_build_object('allowed', false, 'reason', 'Every class that follows it already has everything it can get.'); end if;
  update master_courses set sent_at = clock_timestamp(), sent_by = current_person_id() where class = m.class;
  n := _master_send_some(4, m.class);
  perform write_audit('learning.master_course.send', 'Allowed', format('master course %s to %s classes', m.class, all_));
  return jsonb_build_object('allowed', true, 'sent', n, 'waiting', greatest(all_ - n, 0), 'say', _n_words(n, 'class has the changes.', 'classes have the changes.') || case when all_ > n then format(' The other %s get them within about 20 minutes.', all_ - n) else '' end);
end $$;

-- The teacher gives up their own version of one thing, or brings back one they took off
create or replace function take_district_version(p_part uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p followed_parts; m master_courses; r record; i class_items;
begin
  select * into p from followed_parts where id = p_part for update;
  if p.id is null or not _teaches(p.class) then return refuse('learning.master_course.take', 'Only the class''s teachers change its page.', p_part::text); end if;
  if not exists (select 1 from class_follows where class = p.class and master = p.master and stopped_at is null) then return jsonb_build_object('allowed', false, 'reason', 'Your class isn''t following this master course now. Follow it again first.'); end if;
  if coalesce(p.from_unit, p.from_item) is null then return jsonb_build_object('allowed', false, 'reason', 'The district took this off its master course, so there is no version to take.'); end if;
  if p.work is not null and _work_begun(p.work) or p.item is not null and (select _item_begun(x) from class_items x where x.id = p.item) then
    return jsonb_build_object('allowed', false, 'reason', 'A student has started this, so it stays as it is.');
  end if;
  select * into m from master_courses where class = p.master;
  select * into r from _master_plan(p.master, p.class) x where x.part = p.id;
  if r.what = 'blocked' or r.changed_at > m.sent_at then return jsonb_build_object('allowed', false, 'reason', 'The district is changing this now. Take it after they send it.'); end if;
  perform _master_put(p.class, p.master, r.from_id, p.id, r.print);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function put_away_master_course(p_master uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not _writes_curriculum() then return _district_refuse('learning.master_course.save', p_master::text); end if;
  update master_courses set put_away_at = now() where class = p_master and put_away_at is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That master course isn''t on the list.'); end if;
  update class_follows set stopped_at = now(), stopped_by = current_person_id(), waiting_since = null where master = p_master and stopped_at is null;
  get diagnostics n = row_count;
  perform write_audit('learning.master_course.save', 'Allowed', format('master course %s put away, %s classes stop following', p_master, n));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 5. The office works on it with the screens teachers have
-- ===========================================================================
select pg_temp.swap('my_classes()', $x$        order by c.period nulls last, c.name), '[]')
       from classes c where c.status = 'active' and c.id in (select _classes_of(me))),$x$, $x$        order by c.period nulls last, c.name), '[]')
       from classes c where c.status = 'active' and c.id in (select _classes_of(me)))
      || case when _writes_curriculum() then (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'period', null, 'campus', 'Master course', 'master', true, 'students', 0, 'to_grade', 0) order by c.name), '[]')
           from master_courses m join classes c on c.id = m.class where m.put_away_at is null) else '[]'::jsonb end,$x$);
select pg_temp.swap('_class_page(uuid,text,uuid)', $x$join records r on r.id = c.campus where c.id = p_class$x$, $x$left join records r on r.id = c.campus where c.id = p_class$x$);
select pg_temp.swap('_class_page(uuid,text,uuid)', $x$'campus', r.name,$x$, $x$'campus', case when c.status = 'district' then 'Master course' else r.name end, 'master', c.status = 'district',$x$);
select pg_temp.swap('_class_gradebook_body(uuid)', $x$'campus', (select name from records where id = c.campus)),$x$, $x$'campus', case when c.status = 'district' then 'Master course' else (select name from records where id = c.campus) end, 'master', c.status = 'district'),$x$);
select pg_temp.swap('_may_copy(uuid)', $x$  select has_capability(current_person_id(), 'learning.class.teach') and$x$, $x$  select (has_capability(current_person_id(), 'learning.content.manage') and exists (select 1 from classes c where c.id = p_class and c.status = 'active' and c.share_copy))
      or has_capability(current_person_id(), 'learning.class.teach') and$x$);
select pg_temp.swap('my_quizzes()', $x$  if not has_capability(me, 'learning.class.teach') then$x$, $x$  if not has_capability(me, 'learning.class.teach') and not _writes_curriculum() then$x$);
select pg_temp.swap('my_quizzes()', $x$where c.status = 'active' and c.id in (select _classes_of(me))$x$, $x$where c.status <> 'archived' and c.id = any (array(select _classes_of(me) union select m.class from master_courses m where m.put_away_at is null and _writes_curriculum()))$x$);
select pg_temp.swap('_district_tie(uuid)', $x$from district_tests t where t.assignment = p_assignment))$x$, $x$from district_tests t where t.assignment = p_assignment),
                  (select jsonb_build_object('role', 'master', 'class', a.class) from assignments a join master_courses m on m.class = a.class where a.id = p_assignment))$x$);

-- ===========================================================================
-- 6. The screen: Master courses
-- ===========================================================================
create or replace function _mc_kind(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'unit' then 'Unit' when 'page' then 'Page' when 'heading' then 'Heading' when 'material' then 'Library material' when 'quiz' then 'Quiz' else 'Assignment' end
$$;
create or replace function _mc_people(p_class uuid) returns text language sql stable security definer set search_path = public as $$
  select string_agg(p.full_name, ', ' order by p.full_name) from class_staff s join people p on p.id = s.person where s.class = p_class and s.role in ('teacher', 'co_teacher') and (s.ends_on is null or s.ends_on >= current_date)
$$;

create or replace function learning_master_courses_screen(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); ed boolean := _writes_curriculum(); office boolean; ref text := p_args ->> 'ref'; mine uuid[]; m master_courses; c classes; w class_follows; r jsonb; opts jsonb; secs jsonb := '[]'; acts jsonb := '[]'; touch int; n int; kept_ int; plan jsonb;
begin
  if me is null then return null; end if;
  office := ed or exists (select 1 from people where id = me and active and level = 5);
  mine := array(select _classes_of(me));
  -- Whether a student has started something is read from student records, which the superintendent opens after the notice (0224)
  if office and not ed and not record_notice_pass('student') then
    return jsonb_build_object('intro', 'A course built once, that classes follow.', 'note', 'Open the student records notice first.', 'private', true, 'tiles', '[]'::jsonb, 'actions', '[]'::jsonb, 'sections', '[]'::jsonb, 'empty', 'The notice opens with this screen.');
  end if;

  -- ---------------------------------------------------------------- the lists
  if ref is null then
    if office then
      if ed then
        select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', title) order by title), '[]') into opts from courses where active;
        acts := jsonb_build_array(_gc_a('new', 'New master course', 'create_master_course', '{}', jsonb_build_array(_gc_f('p_title', 'Name', 'text', true, null, '{"help":"Like Algebra 1, district master."}'), _gc_f('p_course', 'Course', 'choice', true, null, jsonb_build_object('options', opts))),
          '{"submit":"Start it","done":"Started. Open it to build its page and choose the classes.","style":"primary"}'));
      end if;
      select jsonb_agg(_gc_row(jsonb_build_object('id', x.class, 'title', k.name, 'detail', concat_ws(' · ', co.title, case when x.sent_at is null then 'Nothing sent yet' else 'Last sent ' || _gc_when(x.sent_at) end),
          'value', _n_words((select count(*) from class_follows f where f.master = x.class and f.stopped_at is null), 'class', 'classes'), 'open', jsonb_build_object('screen', 'Master courses', 'ref', x.class))) order by k.name) into r
        from master_courses x join classes k on k.id = x.class join courses co on co.id = k.course where x.put_away_at is null;
      secs := jsonb_build_array(_gc_sec('Master courses', r, 'No master course yet.'));
    end if;
    if cardinality(mine) > 0 then
      select jsonb_agg(_gc_row(jsonb_build_object('id', k.id, 'title', k.name, 'detail', case when f.class is not null and f.stopped_at is null then 'Follows ' || (select name from classes where id = f.master) else 'Follows no master course' end,
          'status', case when f.stopped_at is null and f.got_at > coalesce(f.seen_at, '-infinity') then 'New from the district' end, 'tone', 'ok',
          'open', case when f.class is not null and f.stopped_at is null then jsonb_build_object('screen', 'Master courses', 'ref', 'class:' || k.id) end,
          'actions', case when f.class is null or f.stopped_at is not null then jsonb_build_array(_gc_a('follow', 'Follow it', 'follow_master_course', jsonb_build_object('p_class', k.id), jsonb_build_array(_gc_f('p_master', 'Master course', 'choice', true, null, jsonb_build_object('options',
              (select jsonb_agg(jsonb_build_object('value', x.class, 'label', y.name) order by y.name) from master_courses x join classes y on y.id = x.class where x.put_away_at is null and y.course = k.course)))),
              '{"intro":"What it holds comes in as drafts for you to post. What you already have stays.","submit":"Follow it","done":"{say}"}')) end)) order by k.name) into r
        from classes k left join class_follows f on f.class = k.id where k.id = any (mine) and k.status = 'active' and (f.class is not null or exists (select 1 from master_courses x join classes y on y.id = x.class where x.put_away_at is null and y.course = k.course));
      secs := secs || jsonb_build_array(_gc_sec('Your classes', r, 'The district has no master course for your classes yet.'));
    end if;
    return jsonb_build_object('intro', case when office then 'A course built once, that classes follow. When you change it, press Send the changes and every class gets them.' else 'A course the district builds, that your class can follow. New things come in as drafts. What you change stays yours.' end,
      'private', true, 'tiles', '[]'::jsonb, 'actions', acts, 'sections', secs);
  end if;

  -- ---------------------------------------------------------------- a teacher's class
  if ref ~ '^class:[0-9a-f-]{36}$' then
    select * into c from classes where id = substr(ref, 7)::uuid;
    if c.id is null or not c.id = any (mine) then return null; end if;
    select * into w from class_follows where class = c.id and stopped_at is null;
    if w.class is null then return null; end if;
    update class_follows set seen_at = clock_timestamp() where class = c.id;
    select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.title, 'detail', concat_ws(' · ', _mc_kind(z.kind), z.place), 'status', z.state, 'tone', case when z.state = 'Same as the district''s' then 'ok' when z.state in ('You changed it', 'You took it off') then 'warn' end,
        'facts', jsonb_build_array(jsonb_build_array('What that means', case z.state when 'You changed it' then 'It stays as you made it, and the district''s changes to it don''t come in.' when 'You took it off' then 'It isn''t sent again.' when 'A student has started it' then 'It stays exactly as it is, whatever the district changes.'
             when 'No longer the district''s' then 'The district took it off its master course. It is yours to keep or take off.' else 'The district''s changes come in by themselves.' end), jsonb_build_array('Last sent', _gc_when(z.sent_at))),
        'actions', case when z.state = 'You changed it' then jsonb_build_array(_gc_a('take', 'Take the district''s version', 'take_district_version', jsonb_build_object('p_part', z.id), '[]', '{"confirm":"Write the district''s version over yours? Your words are gone after that. It follows the district again.","done":"It is the district''s version again."}'))
                        when z.state = 'You took it off' then jsonb_build_array(_gc_a('take', 'Bring it back', 'take_district_version', jsonb_build_object('p_part', z.id), '[]', '{"done":"It is back on your page, as a draft."}')) end)) order by z.ord, z.pos, z.title), count(*) filter (where z.state = 'You changed it') into r, kept_
      from (select p.id, coalesce(a.title, i.title, u.title, p.title) title, p.kind, p.sent_at, coalesce(iu.position, u.position, 0) ord, case when p.kind = 'unit' then -1 else coalesce(i.position, 9999) end pos, iu.title place,
              case when p.item is null and p.unit is null then case when coalesce(p.from_item, p.from_unit) is not null then 'You took it off' end when coalesce(p.from_item, p.from_unit) is null then 'No longer the district''s' when i.id is not null and _item_begun(i) then 'A student has started it'
                   when p.sent <> coalesce(case when i.id is not null then _item_said(i) end, case when u.id is not null then _unit_said(u) end) then 'You changed it' else 'Same as the district''s' end state
            from followed_parts p left join class_items i on i.id = p.item left join assignments a on a.id = i.assignment left join class_units iu on iu.id = i.unit left join class_units u on u.id = p.unit where p.class = c.id and p.master = w.master) z where z.state is not null;
    return jsonb_build_object('title', c.name, 'private', true, 'back', jsonb_build_object('label', 'Your classes', 'screen', 'Master courses'), 'intro', 'Follows ' || (select name from classes where id = w.master) || '. New things come in as drafts. Post them on your course page.',
      'tiles', jsonb_build_array(_gc_tile('From the district', jsonb_array_length(coalesce(r, '[]'))::text), _gc_tile('You changed', kept_::text)),
      'actions', jsonb_build_array(_gc_a('stop', 'Stop following', 'stop_following', jsonb_build_object('p_class', c.id), '[]', '{"confirm":"Stop following? Everything on your page stays, and nothing more comes in. You can follow it again later.","style":"destructive","done":"Your class stopped following."}')),
      'sections', jsonb_build_array(_gc_sec('Your page', jsonb_build_array(_gc_row(jsonb_build_object('id', 'page', 'title', 'Open your course page', 'open', jsonb_build_object('screen', 'Course pages', 'ref', c.id))))), _gc_sec('What came from the district', r, 'Nothing has been sent yet.')));
  end if;

  -- ---------------------------------------------------------------- one master course, for the office
  if not office or ref !~ '^[0-9a-f-]{36}$' then return null; end if;
  select * into m from master_courses where class = ref::uuid and put_away_at is null;
  if m.class is null then return null; end if;
  select * into c from classes where id = m.class;
  with p as materialized (select * from _master_plan(m.class)),
  t as (select kind, title, ord, coalesce(from_id::text, kind || title) k, max(why) why, count(*) filter (where what = 'new') new_, count(*) filter (where what = 'change') change_, count(*) filter (where what = 'remove') remove_, count(*) filter (where what = 'kept') kept, count(*) filter (where what = 'begun') begun,
               count(*) filter (where what = 'off') off_, count(*) filter (where what = 'stays') stays, count(*) filter (where what = 'blocked') blocked from p group by 1, 2, 3, 4)
  select (select jsonb_agg(_gc_row(jsonb_build_object('id', k, 'title', title, 'detail', concat_ws(' · ', _mc_kind(kind), case when blocked > 0 then why end, case when new_ > 0 then 'new to ' || _n_words(new_, 'class', 'classes') end, case when change_ > 0 then 'changes in ' || _n_words(change_, 'class', 'classes') end,
              case when remove_ > 0 then 'goes from ' || _n_words(remove_, 'class', 'classes') end, case when kept > 0 then _n_words(kept, 'teacher keeps their own', 'teachers keep their own') end, case when begun > 0 then _n_words(begun, 'class has started it', 'classes have started it') end,
              case when off_ > 0 then _n_words(off_, 'teacher took it off', 'teachers took it off') end, case when stays > 0 then 'stays in ' || _n_words(stays, 'class', 'classes') end),
              'status', case when blocked > 0 then 'Can''t go yet' when new_ > 0 then 'New' when change_ > 0 then 'Changed' when remove_ > 0 then 'Taken off' end, 'tone', case when blocked > 0 then 'warn' else 'ok' end)) order by ord, title)
            from t where new_ + change_ + remove_ + blocked > 0),
         (select count(distinct class) from p where what in ('new', 'change', 'remove')) into plan, touch;
  select count(*) into n from class_follows where master = m.class and stopped_at is null;
  select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.name, 'detail', concat_ws(' · ', z.campus, z.who), 'status', case when z.waiting_since is not null then 'On its way' when z.got_at is null then 'Nothing yet' end,
      'actions', case when ed then jsonb_build_array(_gc_a('stop', 'Stop following', 'stop_following', jsonb_build_object('p_class', z.id), '[]', '{"confirm":"This class keeps what it has and gets nothing more. Its teacher can follow again.","style":"destructive","done":"It stopped following."}')) end)) order by z.campus, z.name) into r
    from (select k.id, k.name, e.name campus, _mc_people(k.id) who, f.waiting_since, f.got_at from class_follows f join classes k on k.id = f.class left join records e on e.id = k.campus where f.master = m.class and f.stopped_at is null order by e.name, k.name limit 200) z;
  if ed then
    acts := case when touch > 0 then jsonb_build_array(_gc_a('send', 'Send the changes', 'send_master_changes', jsonb_build_object('p_master', m.class), '[]', jsonb_build_object('confirm',
          format('Send the changes to %s? New things arrive as drafts. What a teacher changed, and what a student has started, stays as it is.', _n_words(touch, 'class', 'classes')), 'done', '{say}', 'style', 'primary'))) else '[]'::jsonb end
      || jsonb_build_array(_gc_a('add', 'Have classes follow it', 'add_master_followers', jsonb_build_object('p_master', m.class), jsonb_build_array(_gc_f('p_campus', 'Campus', 'choice', false, null, jsonb_build_object('none', 'Every campus', 'options',
            (select coalesce(jsonb_agg(jsonb_build_object('value', e.id, 'label', e.name || ' (' || e.n || ')') order by e.name), '[]') from (select r1.id, r1.name, count(*) n from classes k join academic_sessions s on s.id = k.session and s.ends_on >= current_date join records r1 on r1.id = k.campus
                where k.status = 'active' and k.course = c.course and _may_be_added(k.id) group by 1, 2) e), 'help', 'Each class of this course that follows no master course yet.'))), '{"done":"{say}"}'),
        _gc_a('away', 'Put it away', 'put_away_master_course', jsonb_build_object('p_master', m.class), '[]', '{"confirm":"Take this master course off the list? Its classes keep everything they have and stop following.","style":"destructive","done":"Put away."}'));
  end if;
  return jsonb_build_object('title', c.name, 'private', true, 'back', jsonb_build_object('label', 'All master courses', 'screen', 'Master courses'),
    'intro', concat_ws(' · ', (select title from courses where id = c.course), case when m.sent_at is null then 'Nothing sent yet' else 'Last sent ' || _gc_when(m.sent_at) end),
    'tiles', jsonb_build_array(_gc_tile('Classes that follow', n::text), _gc_tile('Classes the next Send changes', touch::text, case when touch > 0 then 'warn' end)), 'actions', acts,
    'sections', case when ed then jsonb_build_array(_gc_sec('The course', jsonb_build_array(_gc_row(jsonb_build_object('id', 'page', 'title', 'Open the course page', 'detail', format('%s, %s', _n_words((select count(*) from class_units where class = m.class), 'unit', 'units'), _n_words((select count(*) from class_items where class = m.class), 'thing on it', 'things on it')),
          'open', jsonb_build_object('screen', 'Course pages', 'ref', m.class)))), null, '{"footer":"What is on its page is what classes get. Its assignments start in the Gradebook and its quizzes in Quizzes, as for any class."}')) else '[]'::jsonb end
      || jsonb_build_array(_gc_sec('What Send will do', plan, case when n = 0 then 'Choose the classes first.' else 'Every class has everything it can get.' end),
           _gc_sec('Classes that follow', r, 'None yet.', jsonb_build_object('footer', case when n > 200 then format('The first 200 of %s.', n) end))));
end $$;
select _register_provider('screen', 'learning.master_courses', 'learning', 'learning_master_courses_screen(jsonb)', 'learning/Master courses');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Master courses', array['cap:learning.class.teach', 'cap:learning.content.manage']::text[]);
select _register_app_screen('learning', 'Master courses', 'Teaching and Learning', 'Master courses', 'square.stack.3d.up', '_app_menu_may(text,text)', 16);

-- A teacher hears that something new is waiting to be posted
create or replace function learning_master_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null or not has_capability(current_person_id(), 'learning.class.teach') then return; end if;
  return query select 'master:' || c.id, format('New from the district in %s', c.name), format('Sent %s. It is all a draft until you post it.', to_char(w.got_at at time zone _tz(), 'FMMon FMDD')), null::date, '#/learning/master-courses'
    from class_follows w join classes c on c.id = w.class and c.status = 'active' where w.class in (select _classes_of(current_person_id())) and w.stopped_at is null and w.got_at > coalesce(w.seen_at, '-infinity');
end $$;
select _register_provider('todo', 'learning.master_courses', 'learning', 'learning_master_todo(jsonb)', 'New from a master course');

revoke all on function _said(jsonb), _files_said(jsonb), _unit_said(class_units), _item_said(class_items), _item_begun(class_items), _item_changed(class_items), _item_blocked(class_items), _master_plan(uuid, uuid), _master_put(uuid, uuid, uuid, uuid, text),
  _master_send(uuid, timestamptz, jsonb), _master_send_some(numeric, uuid), _mc_kind(text), _mc_people(uuid), _may_be_added(uuid), learning_master_courses_screen(jsonb), learning_master_todo(jsonb) from public, anon, authenticated;
revoke all on function create_master_course(text, uuid), add_master_followers(uuid, uuid), follow_master_course(uuid, uuid), stop_following(uuid), send_master_changes(uuid), take_district_version(uuid), put_away_master_course(uuid) from public, anon;
grant execute on function create_master_course(text, uuid), add_master_followers(uuid, uuid), follow_master_course(uuid, uuid), stop_following(uuid), send_master_changes(uuid), take_district_version(uuid), put_away_master_course(uuid) to authenticated;
select _hand_functions_to_app();
