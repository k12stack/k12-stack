-- Group work: one piece turned in by several students (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-groups-and-falling-behind.md
--
-- A teacher puts students in groups for one assignment. Anyone in the group can add to the work and turn it in, and every member
-- sees it and who turned it in. The teacher grades the group once and can give one student a different score.
--
-- How it is kept: every member keeps a whole copy of the group's work on their own record, as if they had turned it in themselves, and the
-- copies change together. So everything that already reads one student's work, grade, comments and average (the gradebook, families, custody, late
-- rules, a legal hold) goes on reading that student's own rows and can't show another's. A file belongs to the student who added it and opens for
-- whoever holds it in their copy of the work, and for nobody else.
--
-- Members see each other as a first name and a last initial. There is no chat and no comment between students, on purpose. A student who
-- is in no group (added late, or left out) works alone and is never stuck. A student who changes groups gets the new group's work;
-- a draft that was theirs alone is set aside for them, never handed to the group and never lost.
-- UNVERIFIED — LEGAL REVIEW REQUIRED: work several students made sits in each one's record, and each one's parent can read it.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'group work: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

alter table assignments add column group_work boolean not null default false;
create table assignment_groups (
  id         uuid primary key default gen_random_uuid(),
  assignment uuid not null references assignments(id) on delete cascade,
  name       text not null check (length(trim(name)) between 1 and 60),
  position   int not null default 1,
  created_at timestamptz not null default now()
);
create table assignment_group_members (
  id         uuid primary key default gen_random_uuid(),
  grp        uuid not null references assignment_groups(id) on delete cascade,
  assignment uuid not null references assignments(id) on delete cascade,
  student    uuid not null references students(id),
  added_by   uuid references people(id),
  added_at   timestamptz not null default now()
);
select _org_table('assignment_groups'); select _org_table('assignment_group_members');
create index on assignment_groups (assignment);
create unique index assignment_group_members_one on assignment_group_members (org_id, assignment, student);
create index on assignment_group_members (grp);
create index on assignment_group_members (student);
select _legal_hold_guard_on(t) from unnest(array['assignment_groups', 'assignment_group_members']::regclass[]) t;
revoke all on assignment_groups, assignment_group_members from authenticated, anon;

alter table submissions add column edits int not null default 0,                        -- goes up each time the group's work changes, the same on every copy
                        add column changed_by uuid references students(id), add column turned_in_by uuid references students(id),
                        add column put_aside jsonb;                                    -- the student's own draft from before they joined a group
alter table submission_versions add column turned_in_by uuid references students(id);
alter table grades add column from_group uuid references assignment_groups(id) on delete set null;   -- the group's grade; empty: this student's own
alter table work_comments add column batch uuid;                                       -- one comment, written on every member's copy
create index on work_comments (batch) where batch is not null;
-- A private copy of the demo points the files set aside at its own files too (0082)
drop trigger a_clone_learning_ids on submissions;
create trigger a_clone_learning_ids before insert on submissions for each row when (current_setting('k12.cloning', true) = 'on') execute function _clone_learning_ids('files', 'put_aside');

-- ===========================================================================
-- 1. Who is with whom
-- ===========================================================================
create function _group_of(p_assignment uuid, p_student uuid) returns uuid language sql stable security definer set search_path = public as $$
  select grp from assignment_group_members where assignment = p_assignment and student = p_student
$$;
-- The student and everyone in their group who is in the class and has the work today. A student in no group is alone.
create function _group_with(p_assignment uuid, p_student uuid) returns uuid[] language sql stable security definer set search_path = public as $$
  select array[p_student] || array(select m.student from assignment_group_members m join assignments a on a.id = m.assignment
    where m.assignment = p_assignment and m.grp = _group_of(p_assignment, p_student) and m.student <> p_student and _enrolled(a.class, m.student) and _assigned(a, m.student) order by m.student)
$$;
-- "Ava S." is all one student sees of another here
create function _first_and_initial(p_student uuid) returns text language sql stable security definer set search_path = public as $$
  select first_name || ' ' || left(last_name, 1) || '.' from students where id = p_student
$$;
-- One change to a group's work at a time
create function _group_lock(p_assignment uuid, p_student uuid) returns void language plpgsql security definer set search_path = public as $$
declare g uuid := _group_of(p_assignment, p_student);
begin if g is not null then perform pg_advisory_xact_lock(hashtextextended('group/' || g, 0)); end if; end $$;

-- A file is on this student's work: they added it, or the group's work in their own copy holds it
create function _work_has(p_assignment uuid, p_student uuid, p_file uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from learning_files f where f.id = p_file and f.assignment = p_assignment and not f.voice and (f.student = p_student
    or exists (select 1 from submissions s where s.assignment = p_assignment and s.student = p_student and (s.files @> jsonb_build_array(jsonb_build_object('id', f.id)) or s.put_aside -> 'files' @> jsonb_build_array(jsonb_build_object('id', f.id))))
    or exists (select 1 from submission_versions v where v.assignment = p_assignment and v.student = p_student and v.files @> jsonb_build_array(jsonb_build_object('id', f.id)))))
$$;

-- The rest of the group's copies become the same as this one. Each member is late, or not, by their own due date.
create function _group_share(p_assignment uuid, p_from uuid, p_turned_in boolean) returns void language plpgsql security definer set search_path = public as $$
declare s submissions; t submissions; m uuid; me uuid := current_student_id(); due timestamptz; fixing boolean; lt boolean;
begin
  if _group_of(p_assignment, p_from) is null then return; end if;
  update submissions set edits = edits + 1, changed_by = coalesce(me, changed_by), turned_in_by = case when p_turned_in then me else turned_in_by end
   where assignment = p_assignment and student = p_from returning * into s;
  if s.id is null then return; end if;
  if p_turned_in then update submission_versions set turned_in_by = me where submission = s.id and attempt = s.attempt; end if;
  foreach m in array _group_with(p_assignment, p_from) loop
    continue when m = p_from;
    insert into submissions (assignment, student) values (p_assignment, m) on conflict do nothing;
    select * into t from submissions where assignment = p_assignment and student = m for update;
    due := _due_for(p_assignment, m); fixing := t.redo and (due is null or due <= t.returned_at);
    lt := case when not p_turned_in or fixing then t.late else due is not null and s.submitted_at > due end;
    update submissions set body = s.body, files = s.files, links = s.links, note = s.note, state = s.state, redo = s.redo, returned_note = s.returned_note, returned_at = s.returned_at, returned_by = s.returned_by,
           submitted_at = s.submitted_at, receipt = s.receipt, edits = s.edits, changed_by = s.changed_by, turned_in_by = s.turned_in_by, updated_at = now(), late = lt,
           late_at = case when not p_turned_in or fixing then late_at when lt then s.submitted_at end, attempt = attempt + case when p_turned_in then 1 else 0 end
     where id = t.id returning * into t;
    if p_turned_in then
      insert into submission_versions (submission, assignment, student, attempt, body, files, links, note, submitted_at, late, receipt, turned_in_by)
      values (t.id, p_assignment, m, t.attempt, t.body, t.files, t.links, t.note, t.submitted_at, t.late, t.receipt, me);
    end if;
  end loop;
end $$;

-- ===========================================================================
-- 2. Putting students in groups
-- ===========================================================================
-- Something was written, attached or linked in it
create function _has_work(s submissions) returns boolean language sql immutable set search_path = public as $$
  select coalesce(trim(s.body), '') <> '' or jsonb_array_length(s.files) > 0 or jsonb_array_length(s.links) > 0
$$;
-- A student joins a group (or works alone: p_to null). p_alone: nobody else keeps what is in their copy now.
create function _group_join(p_assignment uuid, p_student uuid, p_to uuid, p_new uuid[], p_alone boolean) returns void language plpgsql security definer set search_path = public as $$
declare r submissions; k submissions; v submission_versions; lt boolean; due timestamptz := _due_for(p_assignment, p_student);
begin
  select * into r from submissions where assignment = p_assignment and student = p_student for update;
  -- The work of whoever was in the group already
  if p_to is not null then
    select s.* into k from assignment_group_members m join submissions s on s.assignment = p_assignment and s.student = m.student
     where m.grp = p_to and not m.student = any (p_new) order by s.edits desc, s.updated_at desc limit 1;
  end if;
  if r.id is not null and (r.state <> 'submitted' and p_alone or p_to is not null and k.id is null) and _has_work(r) then
    update submissions set put_aside = jsonb_build_object('body', r.body, 'files', r.files, 'links', r.links, 'note', r.note, 'at', now()) where id = r.id;
  end if;
  update work_comments set removed_at = now() where assignment = p_assignment and student = p_student and batch is not null and removed_at is null;
  if k.id is null then
    -- Alone again after the group turned it in: what they turned in stays theirs
    if p_to is null and r.attempt > 0 then return; end if;
    if r.id is not null then update submissions set body = null, files = '[]', links = '[]', note = null, state = 'draft', redo = false, returned_note = null, edits = 0, changed_by = null, turned_in_by = null,
      submitted_at = null, receipt = null, late = false, late_at = null, updated_at = now() where id = r.id; end if;
    return;
  end if;
  if r.id is null then insert into submissions (assignment, student) values (p_assignment, p_student) returning * into r; end if;
  if k.attempt > 0 then select * into v from submission_versions where submission = k.id order by attempt desc limit 1; end if;
  lt := due is not null and v.submitted_at > due;
  update submissions set body = k.body, files = k.files, links = k.links, note = k.note, state = case when k.redo and k.state <> 'submitted' then 'returned' when k.state = 'returned' then 'submitted' else k.state end, redo = k.redo,
         returned_note = k.returned_note, returned_at = k.returned_at, returned_by = k.returned_by, submitted_at = k.submitted_at, receipt = k.receipt, edits = k.edits, changed_by = k.changed_by, turned_in_by = k.turned_in_by, updated_at = now(),
         attempt = attempt + case when v.id is not null then 1 else 0 end, late = case when v.id is not null then lt else late end, late_at = case when v.id is not null then case when lt then v.submitted_at end else late_at end
   where id = r.id returning * into r;
  if v.id is not null then
    insert into submission_versions (submission, assignment, student, attempt, body, files, links, note, submitted_at, late, receipt, turned_in_by)
    values (r.id, p_assignment, p_student, r.attempt, v.body, v.files, v.links, v.note, v.submitted_at, r.late, v.receipt, v.turned_in_by);
    update grades set missing = false where assignment = p_assignment and student = p_student and missing and score is null;
  end if;
  insert into work_comments (assignment, student, file, page, x, y, body, person, created_at, audio, seconds, batch)
  select w.assignment, p_student, w.file, w.page, w.x, w.y, w.body, w.person, w.created_at, w.audio, w.seconds, w.batch from work_comments w where w.assignment = p_assignment and w.student = k.student and w.batch is not null and w.removed_at is null;
end $$;

-- p_groups: [{id, name, students: [..]}], the whole arrangement each time. Null: everyone works alone again.
create function set_assignment_groups(p_assignment uuid, p_groups jsonb default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; g jsonb; n int := 0; gid uuid; keep uuid[] := '{}'; want jsonb := '{}'; k text; stays text; movers uuid[]; everyone uuid[]; x record; was jsonb;
begin
  select * into a from assignments where id = p_assignment for update;
  if a.id is null or not _teaches(a.class) then return refuse('learning.assignment.groups', 'Only the class''s teachers put students in groups.', p_assignment::text); end if;
  if a.kind <> 'work' then return jsonb_build_object('allowed', false, 'reason', 'A quiz is each student''s own. Groups are for work.'); end if;
  if exists (select 1 from lti_links where assignment = a.id) then return jsonb_build_object('allowed', false, 'reason', 'This work opens in an outside tool, which keeps each student''s own work.'); end if;
  if p_groups is null then
    if exists (select 1 from assignment_group_members m where m.assignment = a.id and (exists (select 1 from submissions s where s.assignment = a.id and s.student = m.student and s.attempt > 0) or exists (select 1 from grades q where q.assignment = a.id and q.student = m.student and q.from_group is not null))) then
      return jsonb_build_object('allowed', false, 'reason', 'A group has already turned this in or has a grade, so the groups stay.');
    end if;
    -- Nobody loses a word: each keeps the copy they have
    delete from assignment_groups where assignment = a.id;
    update assignments set group_work = false where id = a.id;
    return jsonb_build_object('allowed', true, 'groups', 0);
  end if;
  if jsonb_typeof(p_groups) <> 'array' or jsonb_array_length(p_groups) > 100 then return jsonb_build_object('allowed', false, 'reason', 'Make up to 100 groups.'); end if;
  -- Read it all before anything changes
  for g in select e from jsonb_array_elements(p_groups) e loop
    if jsonb_typeof(g -> 'students') is distinct from 'array' then return jsonb_build_object('allowed', false, 'reason', 'Choose the students of each group.'); end if;
    for k in select distinct jsonb_array_elements_text(g -> 'students') loop
      if k !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' or not _enrolled(a.class, k::uuid) then return jsonb_build_object('allowed', false, 'reason', 'One of those students isn''t in this class.'); end if;
      if not _assigned(a, k::uuid) then return jsonb_build_object('allowed', false, 'reason', 'This work isn''t for one of those students. Add them to it first.'); end if;
      if want ? k then return jsonb_build_object('allowed', false, 'reason', (select first_name || ' ' || last_name from students where id = k::uuid) || ' is in two groups. Choose one.'); end if;
      want := want || jsonb_build_object(k, true);
    end loop;
  end loop;
  if want = '{}' then return jsonb_build_object('allowed', false, 'reason', 'Put at least one student in a group.'); end if;
  if not a.group_work then
    select string_agg(s.first_name || ' ' || s.last_name, ', ' order by s.last_name, s.first_name) into stays from students s where exists (select 1 from submissions z where z.assignment = a.id and z.student = s.id and z.attempt > 0);
    if stays is not null then return jsonb_build_object('allowed', false, 'reason', format('%s already turned this in alone. Make a new assignment for the groups.', stays)); end if;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('group/' || z.id, 0)) from (select id from assignment_groups where assignment = a.id order by id) z;

  begin
    was := (select coalesce(jsonb_object_agg(student, grp), '{}') from assignment_group_members where assignment = a.id);
    for g in select e from jsonb_array_elements(p_groups) e loop
      continue when jsonb_array_length(g -> 'students') = 0;
      n := n + 1; gid := null;
      if coalesce(g ->> 'id', '') ~ '^[0-9a-f-]{36}$' then
        update assignment_groups set name = left(coalesce(nullif(trim(g ->> 'name'), ''), name), 60), position = n where id = (g ->> 'id')::uuid and assignment = a.id and not id = any (keep) returning id into gid;
      end if;
      if gid is null then insert into assignment_groups (assignment, name, position) values (a.id, left(coalesce(nullif(trim(g ->> 'name'), ''), 'Group ' || n), 60), n) returning id into gid; end if;
      keep := keep || gid;
      insert into assignment_group_members (grp, assignment, student, added_by) select gid, a.id, s::uuid, current_person_id() from (select distinct jsonb_array_elements_text(g -> 'students') s) q
      on conflict (org_id, assignment, student) do update set grp = excluded.grp, added_by = excluded.added_by, added_at = now() where assignment_group_members.grp <> excluded.grp;
    end loop;
    delete from assignment_group_members where assignment = a.id and not want ? student::text and _enrolled(a.class, student);
    -- Who changed: a new group, no group, or a copy that fell behind while they were out of the class
    movers := array(select w.key::uuid from jsonb_each_text(was) w where not exists (select 1 from assignment_group_members m where m.assignment = a.id and m.student = w.key::uuid and m.grp = w.value::uuid)
      union select m.student from assignment_group_members m where m.assignment = a.id and not was ? m.student::text);
    select string_agg(s.first_name || ' ' || s.last_name, ', ' order by s.last_name, s.first_name) into stays from students s join grades q on q.assignment = a.id and q.student = s.id
     where s.id = any (movers) and (q.score is not null or q.feedback is not null or q.standard_levels <> '{}');
    if stays is not null then raise exception using errcode = 'K1201', message = format('%s already has a grade on this, so they stay where they are.', stays); end if;
    everyone := movers || array(select m.student from assignment_group_members m left join submissions s on s.assignment = a.id and s.student = m.student
      where m.assignment = a.id and _enrolled(a.class, m.student) and not m.student = any (movers) and coalesce(s.edits, 0) < (select max(z.edits) from assignment_group_members o join submissions z on z.assignment = a.id and z.student = o.student where o.grp = m.grp));
    for x in select u.student, (was ->> u.student::text)::uuid old, _group_of(a.id, u.student) now from unnest(everyone) u(student) loop
      -- Set aside what only they have: a draft from working alone, or from a group that nobody is left in
      perform _group_join(a.id, x.student, x.now, everyone, x.old is distinct from x.now and not exists (select 1 from assignment_group_members o where o.grp = x.old and not o.student = any (everyone)));
    end loop;
    delete from assignment_groups where assignment = a.id and not id = any (keep) and not exists (select 1 from assignment_group_members m where m.grp = assignment_groups.id);
    update assignments set group_work = true where id = a.id;
  exception
    when sqlstate 'K1201' then return jsonb_build_object('allowed', false, 'reason', sqlerrm);
    when sqlstate 'P0001' then return refuse('learning.assignment.groups', sqlerrm, a.id::text);
  end;
  perform write_audit('learning.assignment.groups', 'Allowed', format('assignment %s: %s groups, %s students', a.id, n, (select count(*) from jsonb_object_keys(want))));
  return jsonb_build_object('allowed', true, 'groups', n, 'alone', (select count(*) from class_enrollments e where e.class = a.class and _enrolled(a.class, e.student) and _assigned(a, e.student) and not want ? e.student::text));
end $$;

-- The groups of one assignment, the students in none, and earlier work whose groups can be used again
create function assignment_groups_of(p_assignment uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a assignments;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers put students in groups.'); end if;
  return jsonb_build_object('allowed', true, 'id', a.id, 'title', a.title, 'group_work', a.group_work, 'quiz', a.kind = 'quiz',
    'groups', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'students', k.students, 'state', k.state) order by g.position, g.created_at), '[]') from assignment_groups g
        cross join lateral (select jsonb_agg(m.student order by s.last_name, s.first_name) students, case when bool_or(q.score is not null) then 'Graded' when bool_or(z.state = 'submitted') then 'Turned in' when bool_or(_has_work(z)) then 'Started' end state
          from assignment_group_members m join students s on s.id = m.student left join submissions z on z.assignment = a.id and z.student = m.student left join grades q on q.assignment = a.id and q.student = m.student and q.from_group = g.id
         where m.grp = g.id and _enrolled(a.class, m.student) and _assigned(a, m.student)) k where g.assignment = a.id and k.students is not null),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'group', _group_of(a.id, s.id)) order by s.last_name, s.first_name), '[]') from class_enrollments e join students s on s.id = e.student
        where e.class = a.class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date) and _assigned(a, s.id)),
    'earlier', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'title', o.title, 'groups', (select count(*) from assignment_groups g where g.assignment = o.id)) order by o.created_at desc), '[]') from assignments o where o.class = a.class and o.group_work and o.id <> a.id));
end $$;

-- A first try at groups, for the teacher to change and save: shuffled, or the ones used before. Nobody is left on their own.
create function suggest_groups(p_assignment uuid, p_size int default null, p_from uuid default null) returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare a assignments; o assignments; ids uuid[]; n int; out_ jsonb;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers put students in groups.'); end if;
  if p_from is not null then
    select * into o from assignments where id = p_from and class = a.class and group_work;
    if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'Choose earlier group work of this class.'); end if;
    select coalesce(jsonb_agg(jsonb_build_object('name', g.name, 'students', k.students) order by g.position, g.created_at), '[]') into out_ from assignment_groups g
      cross join lateral (select jsonb_agg(m.student) students from assignment_group_members m where m.grp = g.id and _enrolled(a.class, m.student) and _assigned(a, m.student)) k where g.assignment = o.id and k.students is not null;
    return jsonb_build_object('allowed', true, 'groups', out_);
  end if;
  if coalesce(p_size, 0) not between 2 and 10 then return jsonb_build_object('allowed', false, 'reason', 'Choose 2 to 10 students in a group.'); end if;
  ids := array(select e.student from class_enrollments e where e.class = a.class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date) and _assigned(a, e.student) order by random());
  if cardinality(ids) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nobody is in this class yet.'); end if;
  n := greatest(1, cardinality(ids) / p_size);
  select jsonb_agg(jsonb_build_object('name', 'Group ' || k, 'students', s) order by k) into out_ from (select 1 + (i - 1) % n k, jsonb_agg(x) s from unnest(ids) with ordinality u(x, i) group by 1) q;
  return jsonb_build_object('allowed', true, 'groups', out_);
end $$;
-- Someone the work is no longer for is in no group on it
select pg_temp.swap('set_assignment_students(uuid,uuid[])', $x$  insert into assignment_students (assignment, student, added_by)$x$, $x$  delete from assignment_group_members where assignment = a.id and not student = any (pick);
  insert into assignment_students (assignment, student, added_by)$x$);

-- ===========================================================================
-- 3. Working together
-- ===========================================================================
do $do$ declare f text; begin
  foreach f in array array['save_draft(uuid,text,jsonb,jsonb,text)', 'submit_work(uuid,text,jsonb,jsonb,text)'] loop
    perform pg_temp.swap(f::regprocedure, $x$'This assignment isn''t open to you.'); end if;$x$, $x$'This assignment isn''t open to you.'); end if;
  perform _group_lock(a.id, me);$x$);
  end loop;
end $do$;
select pg_temp.swap('save_draft(uuid,text,jsonb,jsonb,text)', $x$  return jsonb_build_object('allowed', true, 'saved_at', now());$x$, $x$  perform _group_share(a.id, me, false);
  return jsonb_build_object('allowed', true, 'saved_at', now());$x$);
select pg_temp.swap('submit_work(uuid,text,jsonb,jsonb,text)', $x$  perform _publish('learning.work.submitted',$x$, $x$  perform _group_share(a.id, me, true);
  perform _publish('learning.work.submitted',$x$);
-- A file a groupmate added stays on the work when someone else saves it
select pg_temp.swap('_work_files(jsonb,uuid,uuid)', 'k.student = p_student and not k.voice', 'not k.voice and (k.student = p_student or _work_has(p_assignment, p_student, k.id))');

select pg_temp.swap('unsubmit_work(uuid)', $x$  select * into s from submissions where assignment = p_assignment and student = me for update;$x$, $x$  perform _group_lock(p_assignment, me);
  select * into s from submissions where assignment = p_assignment and student = me for update;$x$);
select pg_temp.swap('unsubmit_work(uuid)', $x$student = me and graded_at >= s.submitted_at) then$x$, $x$student = any (_group_with(p_assignment, me)) and graded_at >= s.submitted_at and (student = me or score is not null or feedback is not null or standard_levels <> '{}')) then$x$);
select pg_temp.swap('unsubmit_work(uuid)', $x$  update submissions set state = 'draft', updated_at = now() where id = s.id;$x$, $x$  update submissions set state = 'draft', updated_at = now() where id = s.id;
  perform _group_share(p_assignment, me, false);$x$);

-- Sent back once, to the whole group, with one new date for all of them
select pg_temp.swap('return_work(uuid,uuid,text,date)', $x$  select * into s from submissions where assignment = a.id and student = p_student for update;$x$, $x$  perform _group_lock(a.id, p_student);
  select * into s from submissions where assignment = a.id and student = p_student for update;$x$);
select pg_temp.swap('return_work(uuid,uuid,text,date)', $x$values (a.id, p_student, _due_at(p_due_date), 'other', current_person_id())$x$, $x$select a.id, z, _due_at(p_due_date), 'other', current_person_id() from unnest(_group_with(a.id, p_student)) z$x$);
select pg_temp.swap('return_work(uuid,uuid,text,date)', $x$  if p_due_date is not null then$x$, $x$  perform _group_share(a.id, p_student, false);
  if p_due_date is not null then$x$);

-- What a member saves or turns in, when a groupmate may have changed it since they opened it. p_edits is the number that came with the work.
-- Nothing is written over: the answer says who changed it and gives the group's work as it is now, and their own words stay on their screen.
create function save_group_work(p_assignment uuid, p_edits int, p_body text default null, p_files jsonb default null, p_links jsonb default null, p_note text default null, p_turn_in boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id(); s submissions; r jsonb;
begin
  if me is null or not _work_open((select a from assignments a where a.id = p_assignment), me) then return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t open to you.'); end if;
  perform _group_lock(p_assignment, me);
  select * into s from submissions where assignment = p_assignment and student = me;
  if _group_of(p_assignment, me) is not null and coalesce(s.edits, 0) <> coalesce(p_edits, 0) then
    return jsonb_build_object('allowed', true, 'saved', false, 'changed', true, 'turned_in', s.state = 'submitted', 'by', case when s.changed_by = me then 'You, somewhere else,' else coalesce(_first_and_initial(s.changed_by), 'Your teacher') end,
      'work', jsonb_build_object('body', s.body, 'files', s.files, 'links', s.links, 'note', s.note, 'edits', s.edits, 'state', s.state));
  end if;
  r := case when p_turn_in then submit_work(p_assignment, p_body, p_files, p_links, p_note) else save_draft(p_assignment, p_body, p_files, p_links, p_note) end;
  if not (r ->> 'allowed')::boolean then return r; end if;
  return r || jsonb_build_object('saved', true, 'changed', false, 'edits', (select edits from submissions where assignment = p_assignment and student = me));
end $$;

-- ===========================================================================
-- 4. Files, comments, a recording and a pen: for whoever holds the group's work
-- ===========================================================================
select pg_temp.swap('learning_file_access(text,boolean)', $x$    if f.voice and not (_comments_shown(f.assignment, f.student) and exists (select 1 from work_comments w where w.audio = f.id and w.removed_at is null)) then return false; end if;
    if f.student is not null then return coalesce(f.student = current_student_id(), false) or _portal_may(f.student, 'grades'); end if;$x$,
$x$    -- A recording: whoever has the comment it is on, once they can read it
    if f.voice then return exists (select 1 from work_comments w where w.audio = f.id and w.removed_at is null and _comments_shown(f.assignment, w.student) and (w.student = current_student_id() or _portal_may(w.student, 'grades'))); end if;
    -- Work: the student who added it, whoever holds the group's work it is on (still, when the groups are gone), and the family of either
    if f.student is not null then return coalesce(f.student = current_student_id(), false) or _portal_may(f.student, 'grades')
      or exists (select 1 from assignments ga join submissions s on s.assignment = ga.id where ga.id = f.assignment and (s.student = current_student_id() or _portal_may(s.student, 'grades')) and _work_has(ga.id, s.student, f.id)); end if;$x$);
select pg_temp.swap('add_work_comment(uuid,uuid,text,uuid,integer,numeric,numeric,boolean)', $x$not exists (select 1 from learning_files where id = p_file and assignment = a.id and student = p_student)$x$, $x$not _work_has(a.id, p_student, p_file)$x$);
select pg_temp.swap('add_work_comment(uuid,uuid,text,uuid,integer,numeric,numeric,boolean)', $x$  if p_keep and$x$, $x$  -- On group work one comment is on every member's copy
  if _group_of(a.id, p_student) is not null then
    update work_comments set batch = cid where id = cid;
    insert into work_comments (assignment, student, file, page, x, y, body, person, batch) select w.assignment, z, w.file, w.page, w.x, w.y, w.body, w.person, cid from work_comments w, unnest(_group_with(a.id, p_student)) z where w.id = cid and z <> p_student;
  end if;
  if p_keep and$x$);
select pg_temp.swap('add_voice_comment(uuid,uuid,text,bigint,integer,text,uuid,integer,numeric,numeric)', $x$where id = (r ->> 'id')::uuid;$x$, $x$where id = (r ->> 'id')::uuid or batch = (r ->> 'id')::uuid;$x$);
select pg_temp.swap('remove_work_comment(uuid)', 'where id = c.id;', 'where id = c.id or batch = c.batch;');
select pg_temp.swap('save_work_marks(uuid,uuid,uuid,integer,jsonb)', $x$not exists (select 1 from learning_files where id = p_file and assignment = a.id and student = p_student and not voice)$x$, $x$not _work_has(a.id, p_student, p_file)$x$);

-- ===========================================================================
-- 5. One grade for the group, and a different one for one student
-- ===========================================================================
-- A grade given to one student is their own; the group's grade doesn't write over it
select pg_temp.swap('grade_work(uuid,uuid,numeric,text,jsonb,boolean,boolean,jsonb)', $x$    source = 'teacher',$x$, $x$    source = 'teacher', from_group = null,$x$);
create function _own_grade(g grades) returns boolean language sql immutable set search_path = public as $$
  select g.id is not null and g.from_group is null and (g.score is not null or g.excused or g.feedback is not null or g.standard_levels <> '{}')
$$;
-- p_student is any member. p_everyone also writes over the ones with a grade of their own.
create function grade_group(p_assignment uuid, p_student uuid, p_score numeric default null, p_feedback text default null, p_levels jsonb default '{}', p_excused boolean default false, p_missing boolean default false,
  p_rubric jsonb default null, p_everyone boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; g uuid := _group_of(p_assignment, p_student); m uuid; r jsonb; mine jsonb; kept text[] := '{}'; n int := 0;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.grade.save', 'Only the class''s teachers grade its work.', p_assignment::text); end if;
  if g is null then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in a group on this work.'); end if;
  perform _group_lock(a.id, p_student);
  begin
    foreach m in array _group_with(a.id, p_student) loop
      if not coalesce(p_everyone, false) and exists (select 1 from grades q where q.assignment = a.id and q.student = m and _own_grade(q)) then kept := kept || (select first_name || ' ' || last_name from students where id = m); continue; end if;
      r := grade_work(a.id, m, p_score, p_feedback, p_levels, p_excused, p_missing, p_rubric);
      if not (r ->> 'allowed')::boolean then raise exception using errcode = 'K1201', message = r ->> 'reason'; end if;
      update grades set from_group = g where assignment = a.id and student = m;
      n := n + 1; if mine is null or m = p_student then mine := r; end if;
    end loop;
  exception when sqlstate 'K1201' then return jsonb_build_object('allowed', false, 'reason', sqlerrm); end;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Every student in this group has a score of their own. Choose to change those too, or grade one student.'); end if;
  return mine || jsonb_build_object('students', n, 'kept', to_jsonb(kept));
end $$;

-- ===========================================================================
-- 6. Where the group shows
-- ===========================================================================
-- For the teacher and the campus: everyone, with where each stands. For a student: first names and a last initial. For a family: how many, and no names.
create function _group_json(a assignments, p_student uuid, p_viewer text) returns jsonb language sql stable security definer set search_path = public as $$
  select case when not a.group_work then null when g.id is null then jsonb_build_object('alone', true)
    else jsonb_build_object('id', g.id, 'name', g.name, 'others', cardinality(z.ids) - 1, 'edits', case when p_viewer = 'student' then coalesce(s.edits, 0) end) || case
      when p_viewer in ('teacher', 'campus') then jsonb_build_object('changed_by', (select first_name || ' ' || last_name from students where id = s.changed_by), 'turned_in_by', (select first_name || ' ' || last_name from students where id = s.turned_in_by),
        'own', coalesce((select _own_grade(q) from grades q where q.assignment = a.id and q.student = p_student), false),
        'members', (select jsonb_agg(jsonb_build_object('id', k.id, 'name', k.last_name || ', ' || k.first_name, 'state', _work_state(a.id, k.id), 'score', q.score, 'excused', coalesce(q.excused, false), 'own', coalesce(_own_grade(q), false), 'late', coalesce(w.late, false)) order by k.last_name, k.first_name)
          from students k left join grades q on q.assignment = a.id and q.student = k.id left join submissions w on w.assignment = a.id and w.student = k.id where k.id = any (z.ids)),
        'added', (select jsonb_object_agg(f.id, k.first_name || ' ' || k.last_name) from jsonb_array_elements(s.files) e join learning_files f on f.id::text = e ->> 'id' join students k on k.id = f.student))
      when p_viewer = 'student' then jsonb_build_object('changed_by', case when s.changed_by = p_student then 'You' else _first_and_initial(s.changed_by) end, 'turned_in_by', case when s.turned_in_by = p_student then 'You' else _first_and_initial(s.turned_in_by) end,
        'members', (select jsonb_agg(_first_and_initial(k.id) order by k.first_name, k.last_name) from students k where k.id = any (z.ids) and k.id <> p_student),
        'added', (select jsonb_object_agg(f.id, case when f.student = p_student then 'You' else _first_and_initial(f.student) end) from jsonb_array_elements(s.files) e join learning_files f on f.id::text = e ->> 'id'))
      else jsonb_build_object('turned_in_by', case when s.turned_in_by = p_student then (select first_name from students where id = p_student) when s.turned_in_by is not null then 'someone in the group' end) end end
    from (select 1) one left join assignment_groups g on g.id = _group_of(a.id, p_student) left join submissions s on s.assignment = a.id and s.student = p_student cross join lateral (select _group_with(a.id, p_student) ids) z
$$;
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$jsonb_build_object('allowed', true, 'viewer', p_viewer,$x$, $x$jsonb_build_object('allowed', true, 'viewer', p_viewer, 'group', _group_json(a, p_student, p_viewer), 'put_aside', case when p_viewer in ('student', 'teacher') then s.put_aside end,$x$);
-- The pen is on the file: on group work each sees it on the files in their own copy
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$from work_marks m where m.assignment = a.id and m.student = p_student)$x$, $x$from work_marks m where m.assignment = a.id and case when a.group_work then _work_has(a.id, p_student, m.file) else m.student = p_student end)$x$);
select pg_temp.swap('_grading_desk_body(uuid)', $x$'only_some', a.only_some,$x$, $x$'only_some', a.only_some, 'group_work', a.group_work,$x$);
select pg_temp.swap('_grading_desk_body(uuid)', $x$        'files', jsonb_array_length(coalesce(s.files, '[]')),$x$, $x$        'group', case when a.group_work then (select ag.name from assignment_groups ag where ag.id = _group_of(a.id, st.id)) end, 'own', case when a.group_work then _own_grade(g) end,
        'files', jsonb_array_length(coalesce(s.files, '[]')),$x$);
select pg_temp.swap('_class_gradebook_body(uuid)', $x$'only_some', a.only_some,$x$, $x$'only_some', a.only_some, 'group_work', a.group_work,$x$);
select pg_temp.swap('my_grading_queue()', $x$'rubric', a.rubric is not null,$x$, $x$'rubric', a.rubric is not null, 'group_work', a.group_work,$x$);

-- The described pages: what a family sees, and a student on a page that isn't the phone's own
create function _fs_group(d jsonb) returns text language sql immutable set search_path = public as $$
  select case when d -> 'group' ->> 'id' is null then null
    when d ->> 'viewer' = 'student' then concat_ws(' ', d -> 'group' ->> 'name', 'with', (select string_agg(x, ', ') from jsonb_array_elements_text(d -> 'group' -> 'members') x))
    else 'Done in a group with ' || case d -> 'group' ->> 'others' when '1' then '1 other student' when '0' then 'no one else yet' else (d -> 'group' ->> 'others') || ' other students' end end
$$;
select pg_temp.swap('_fs_work_page(jsonb)', $x$'facts', jsonb_build_array(jsonb_build_array('Sent back because', w ->> 'returned_note'))$x$, $x$'facts', jsonb_build_array(jsonb_build_array('Group work', _fs_group(d)), jsonb_build_array('Turned in by', case when w ->> 'submitted_at' is not null then d -> 'group' ->> 'turned_in_by' end), jsonb_build_array('Sent back because', w ->> 'returned_note'))$x$);

revoke all on function _group_of(uuid, uuid), _group_with(uuid, uuid), _first_and_initial(uuid), _group_lock(uuid, uuid), _work_has(uuid, uuid, uuid), _group_share(uuid, uuid, boolean), _has_work(submissions), _group_join(uuid, uuid, uuid, uuid[], boolean),
  _own_grade(grades), _group_json(assignments, uuid, text), _fs_group(jsonb) from public, anon, authenticated;
revoke all on function set_assignment_groups(uuid, jsonb), assignment_groups_of(uuid), suggest_groups(uuid, int, uuid), save_group_work(uuid, int, text, jsonb, jsonb, text, boolean), grade_group(uuid, uuid, numeric, text, jsonb, boolean, boolean, jsonb, boolean) from public, anon;
grant execute on function set_assignment_groups(uuid, jsonb), assignment_groups_of(uuid), suggest_groups(uuid, int, uuid), save_group_work(uuid, int, text, jsonb, jsonb, text, boolean), grade_group(uuid, uuid, numeric, text, jsonb, boolean, boolean, jsonb, boolean) to authenticated;
select _hand_functions_to_app();
