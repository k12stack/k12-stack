-- 0401: a page for every class (2026-12-23).
--
-- Work order docs/work-orders/2026-12-23-classroom.md. A class's page holds its units in order, each with what students
-- read, open and turn in: written pages with files and links, assignments and quizzes, and materials from the district's
-- library. A teacher builds it as a draft and posts a unit when it is ready, or on a date. Updates go to the whole class,
-- never to one student, and families see them too (docs/design/lms.md, question 10). A family sees the rest of the page
-- only if the teacher turns that on: a teacher's own materials are never put in front of parents without the teacher's
-- choice (TEC 31.154(c), as the library already does; District Approved materials reach parents through Teaching materials).

alter table classes add column if not exists intro text;
alter table classes add column if not exists share_copy boolean not null default false;    -- other teachers of the course may copy it (0403)

create table class_units (
  id         uuid primary key default gen_random_uuid(),
  class      uuid not null references classes(id),
  title      text not null check (length(trim(title)) between 1 and 200),
  summary    text,
  position   int not null default 0,
  published  boolean not null default false,
  publish_at timestamptz,
  source_id  text,
  created_at timestamptz not null default now()
);
select _org_table('class_units');
create index on class_units (class, position);

create table class_items (
  id         uuid primary key default gen_random_uuid(),
  class      uuid not null references classes(id),
  unit       uuid references class_units(id),        -- null: at the top of the page
  position   int not null default 0,
  kind       text not null check (kind in ('page', 'heading', 'work', 'material')),
  title      text not null check (length(trim(title)) between 1 and 300),
  body       text check (length(body) <= 200000),    -- plain text with a few marks: # headings, **bold**, lists and links (app/rich-text.js)
  files      jsonb not null default '[]',
  links      jsonb not null default '[]',
  assignment uuid references assignments(id),
  material   uuid references curriculum_items(id),
  published  boolean not null default false,
  publish_at timestamptz,
  source_id  text,
  created_by uuid references people(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((kind = 'work') = (assignment is not null)),
  check ((kind = 'material') = (material is not null))
);
select _org_table('class_items');
create index on class_items (class, unit, position);
create unique index class_items_work on class_items (org_id, assignment) where assignment is not null;

create table class_updates (
  id         uuid primary key default gen_random_uuid(),
  class      uuid not null references classes(id),
  person     uuid not null references people(id),
  body       text not null check (length(trim(body)) between 1 and 8000),
  files      jsonb not null default '[]',
  links      jsonb not null default '[]',
  pinned     boolean not null default false,
  posted_at  timestamptz not null default now(),
  removed_at timestamptz,
  removed_by uuid references people(id)
);
select _org_table('class_updates');
create index on class_updates (class, posted_at desc);

select _legal_hold_guard_on(t) from unnest(array['class_units', 'class_items', 'class_updates']::regclass[]) t;
revoke all on class_units, class_items, class_updates from authenticated, anon;

create or replace function _unit_open(u class_units) returns boolean language sql stable set search_path = public as $$
  select u.id is null or (u.published and (u.publish_at is null or u.publish_at <= now()))
$$;
create or replace function _item_open(i class_items) returns boolean language sql stable security definer set search_path = public as $$
  select case when i.kind = 'work' then coalesce((select _visible(a) from assignments a where a.id = i.assignment), false)
              else i.published and (i.publish_at is null or i.publish_at <= now()) end
     and coalesce((select _unit_open(u) from class_units u where u.id = i.unit), true)
$$;

-- Where one student's work stands, as the student and family see it: a held grade reads as turned in
create or replace function _seen_state(p_assignment uuid, p_student uuid) returns text language sql stable security definer set search_path = public as $$
  select case when w.state = 'graded' and not _grade_released(a.id, p_student)
              then case when exists (select 1 from submissions x where x.assignment = a.id and x.student = p_student and x.late) then 'submitted_late'
                        when a.submission_type = 'online' then 'submitted' else 'not_graded' end
              else w.state end
    from assignments a cross join lateral (select _work_state(a.id, p_student) as state) w where a.id = p_assignment
$$;

create or replace function _item_json(i class_items, p_viewer text, p_student uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', i.id, 'unit', i.unit, 'kind', i.kind, 'title', coalesce(a.title, i.title), 'body', i.body, 'files', i.files, 'links', i.links,
      'published', case when i.kind = 'work' then a.status <> 'draft' else i.published end, 'publish_at', coalesce(a.publish_at, i.publish_at), 'open', _item_open(i))
    || case when a.id is not null then jsonb_build_object('work', jsonb_build_object('id', a.id, 'kind', a.kind, 'points', a.points, 'status', a.status, 'submission_type', a.submission_type, 'files', a.files, 'links', a.links,
         'due_at', case when p_student is null then a.due_at else _due_for(a.id, p_student) end,
         'state', case when p_student is not null then _seen_state(a.id, p_student) end)) else '{}'::jsonb end
    || case when m.id is not null then jsonb_build_object('material', jsonb_build_object('id', m.id, 'kind', m.kind, 'summary', m.summary, 'links', m.links)) else '{}'::jsonb end
    from (select 1) one left join assignments a on a.id = i.assignment left join curriculum_items m on m.id = i.material
$$;

create or replace function _updates_json(p_class uuid, p_most int default 50) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x.j order by x.pinned desc, x.posted_at desc), '[]') from (
    select u.pinned, u.posted_at, jsonb_build_object('id', u.id, 'body', u.body, 'files', u.files, 'links', u.links, 'pinned', u.pinned, 'at', u.posted_at,
             'by', (select full_name from people where id = u.person)) j
      from class_updates u where u.class = p_class and u.removed_at is null order by u.pinned desc, u.posted_at desc limit p_most) x
$$;

-- The page itself, for whoever is looking. Students and families get only what is open.
create or replace function _class_page(p_class uuid, p_viewer text, p_student uuid default null) returns jsonb
language sql stable security definer set search_path = public as $$
  with staff as (select p_viewer in ('teacher', 'campus') as yes),
  its as (select i, _item_json(i, p_viewer, p_student) j from class_items i, staff where i.class = p_class and (staff.yes or _item_open(i)))
  select jsonb_build_object('allowed', true, 'viewer', p_viewer,
    'class', (select jsonb_build_object('id', c.id, 'name', c.name, 'period', c.period, 'course', k.title, 'campus', r.name, 'intro', c.intro, 'family_page', c.family_page,
                'share_copy', c.share_copy, 'teacher', (select string_agg(p.full_name, ', ' order by p.full_name) from class_staff s join people p on p.id = s.person
                   where s.class = c.id and s.role in ('teacher', 'co_teacher') and (s.ends_on is null or s.ends_on >= current_date)))
                from classes c join courses k on k.id = c.course join records r on r.id = c.campus where c.id = p_class),
    'updates', _updates_json(p_class),
    'top', (select coalesce(jsonb_agg(j order by (i).position, (i).created_at), '[]') from its where (i).unit is null),
    'units', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'title', u.title, 'summary', u.summary, 'published', u.published, 'publish_at', u.publish_at, 'open', _unit_open(u),
                'items', (select coalesce(jsonb_agg(j order by (i).position, (i).created_at), '[]') from its where (i).unit = u.id)) order by u.position, u.created_at), '[]')
                from class_units u, staff where u.class = p_class and (staff.yes or _unit_open(u))),
    -- Work posted from the gradebook and not placed in a unit still shows
    'other_work', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'kind', a.kind, 'title', a.title, 'points', a.points, 'status', a.status, 'submission_type', a.submission_type,
                'due_at', case when p_student is null then a.due_at else _due_for(a.id, p_student) end,
                'state', case when p_student is not null then _seen_state(a.id, p_student) end) order by a.due_at desc nulls last, a.created_at desc), '[]')
                from assignments a, staff where a.class = p_class and (staff.yes or _visible(a)) and not exists (select 1 from class_items i where i.assignment = a.id)))
$$;

create or replace function class_page(p_class uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare viewer text; me uuid := current_student_id();
begin
  viewer := case when _teaches(p_class) then 'teacher' when _campus_learning(p_class, 'learning.campus.view') then 'campus' when me is not null and _enrolled(p_class, me) then 'student' end;
  if viewer is null then return jsonb_build_object('allowed', false, 'reason', 'This page is for the class: its students, its teachers and its campus leaders.'); end if;
  if viewer = 'campus' then perform write_audit('learning.class_page.view', 'Allowed', format('class %s (campus walkthrough)', p_class)); end if;
  return _class_page(p_class, viewer, case when viewer = 'student' then me end);
end $$;
select _mark_reading('class_page(uuid)');

-- A family sees the class's updates, and the rest of the page when the teacher has turned that on
create or replace function family_class_page(p_student uuid, p_class uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v jsonb := portal_view(p_student, 'grades'); c classes; x jsonb;
begin
  if not (v ->> 'allowed')::boolean then return v; end if;
  select * into c from classes where id = p_class;
  if c.id is null or not _enrolled(c.id, p_student) then return jsonb_build_object('allowed', false, 'reason', 'That class isn''t here.'); end if;
  x := _class_page(c.id, 'family', p_student);
  if c.family_page then return x; end if;
  return jsonb_set(jsonb_set(jsonb_set(x, '{units}', '[]'), '{top}', '[]'), '{other_work}', '[]') || jsonb_build_object('page_shared', false)
    #- '{class,intro}';
end $$;

-- ---------------------------------------------------------------- building it
create or replace function _page_refuse(p_class uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin return refuse('learning.class_page.save', 'Only the class''s teachers change its page.', p_class::text); end $$;

create or replace function save_class_page(p_class uuid, p_intro text default null, p_family boolean default false, p_share boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _teaches(p_class) then return _page_refuse(p_class); end if;
  if length(p_intro) > 20000 then return jsonb_build_object('allowed', false, 'reason', 'Keep the introduction shorter, or make it a page.'); end if;
  update classes set intro = nullif(trim(p_intro), ''), family_page = coalesce(p_family, false), share_copy = coalesce(p_share, false) where id = p_class;
  perform write_audit('learning.class_page.save', 'Allowed', format('class %s families %s copy %s', p_class, coalesce(p_family, false), coalesce(p_share, false)));
  return jsonb_build_object('allowed', true);
end $$;

-- A date to open on means it opens then, by itself
create or replace function save_unit(p_class uuid, p_title text, p_summary text default null, p_published boolean default false, p_publish_at timestamptz default null, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid;
begin
  if not _teaches(p_class) then return _page_refuse(p_class); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the unit.'); end if;
  if p_id is null then
    insert into class_units (class, title, summary, published, publish_at, position)
    values (p_class, left(trim(p_title), 200), nullif(trim(p_summary), ''), (coalesce(p_published, false) or p_publish_at is not null), p_publish_at,
            coalesce((select max(position) + 1 from class_units where class = p_class), 1)) returning id into uid;
  else
    update class_units set title = left(trim(p_title), 200), summary = nullif(trim(p_summary), ''), published = (coalesce(p_published, false) or p_publish_at is not null), publish_at = p_publish_at
     where id = p_id and class = p_class returning id into uid;
    if uid is null then return jsonb_build_object('allowed', false, 'reason', 'That unit isn''t on this page.'); end if;
  end if;
  return jsonb_build_object('allowed', true, 'id', uid);
end $$;

-- Post a unit and what is in it. Assignments in it post only when asked: posting work starts its due date.
create or replace function post_unit(p_id uuid, p_with_work boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare u class_units; a record; n int := 0; r jsonb;
begin
  select * into u from class_units where id = p_id;
  if u.id is null or not _teaches(u.class) then return _page_refuse(u.class); end if;
  update class_units set published = true, publish_at = null where id = u.id;
  update class_items set published = true, publish_at = null, updated_at = now() where unit = u.id and kind <> 'work';
  if p_with_work then
    for a in select x.id from class_items i join assignments x on x.id = i.assignment where i.unit = u.id and x.status = 'draft' loop
      r := publish_assignment(a.id);
      if not (r ->> 'allowed')::boolean then raise exception '%', r ->> 'reason'; end if;
      n := n + 1;
    end loop;
  end if;
  return jsonb_build_object('allowed', true, 'work_posted', n, 'work_waiting', (select count(*) from class_items i join assignments x on x.id = i.assignment where i.unit = u.id and x.status = 'draft'));
end $$;

create or replace function save_class_item(p_class uuid, p_kind text, p_title text, p_unit uuid default null, p_body text default null, p_files jsonb default '[]', p_links jsonb default '[]',
  p_assignment uuid default null, p_material uuid default null, p_published boolean default false, p_publish_at timestamptz default null, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare iid uuid; f jsonb; l jsonb; m curriculum_items; ttl text := left(trim(coalesce(p_title, '')), 300);
begin
  if not _teaches(p_class) then return _page_refuse(p_class); end if;
  if coalesce(p_kind, '') not in ('page', 'heading', 'work', 'material') then return jsonb_build_object('allowed', false, 'reason', 'Add a page, a heading, work or a library material.'); end if;
  if p_unit is not null and not exists (select 1 from class_units where id = p_unit and class = p_class) then return jsonb_build_object('allowed', false, 'reason', 'That unit isn''t on this page.'); end if;
  if length(p_body) > 200000 then return jsonb_build_object('allowed', false, 'reason', 'That page is too long. Split it in two, or attach it as a file.'); end if;
  f := _class_files(p_files, p_class); l := _web_links(p_links);
  if f is null then return jsonb_build_object('allowed', false, 'reason', 'A file didn''t finish uploading. Add it again.'); end if;
  if l is null then return jsonb_build_object('allowed', false, 'reason', 'A link starts with https:// and has no spaces.'); end if;
  if p_kind = 'work' then
    select title into ttl from assignments where id = p_assignment and class = p_class;
    if ttl is null then return jsonb_build_object('allowed', false, 'reason', 'That assignment isn''t in this class.'); end if;
    if exists (select 1 from class_items where assignment = p_assignment and id is distinct from p_id) then
      return jsonb_build_object('allowed', false, 'reason', 'That assignment is already on the page.');
    end if;
  elsif p_kind = 'material' then
    select * into m from curriculum_items where id = p_material;
    if m.id is null or not _library_sees(m) or m.status = 'retired' then return refuse('learning.library.use', 'That material isn''t in your library.', p_material::text); end if;
    ttl := coalesce(nullif(ttl, ''), m.title);
  end if;
  if ttl = '' then return jsonb_build_object('allowed', false, 'reason', 'Give it a title.'); end if;
  if p_id is null then
    insert into class_items (class, unit, kind, title, body, files, links, assignment, material, published, publish_at, created_by, position)
    values (p_class, p_unit, p_kind, ttl, nullif(p_body, ''), f, l, case when p_kind = 'work' then p_assignment end, case when p_kind = 'material' then p_material end,
            (coalesce(p_published, false) or p_publish_at is not null), p_publish_at, current_person_id(),
            coalesce((select max(position) + 1 from class_items where class = p_class and unit is not distinct from p_unit), 1)) returning id into iid;
  else
    update class_items set unit = p_unit, title = ttl, body = nullif(p_body, ''), files = f, links = l, published = (coalesce(p_published, false) or p_publish_at is not null), publish_at = p_publish_at, updated_at = now()
     where id = p_id and class = p_class and kind = p_kind returning id into iid;
    if iid is null then return jsonb_build_object('allowed', false, 'reason', 'That isn''t on this page.'); end if;
  end if;
  return jsonb_build_object('allowed', true, 'id', iid);
end $$;

-- The order of the whole page at once: the units, then each item with its unit (null for the top)
create or replace function arrange_class_page(p_class uuid, p_units uuid[] default null, p_items jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _teaches(p_class) then return _page_refuse(p_class); end if;
  if p_units is not null then
    update class_units u set position = x.n from unnest(p_units) with ordinality x(id, n) where u.id = x.id and u.class = p_class;
  end if;
  if p_items is not null then
    if exists (select 1 from jsonb_array_elements(p_items) e where e ->> 'unit' is not null and not exists (select 1 from class_units where id = (e ->> 'unit')::uuid and class = p_class)) then
      return jsonb_build_object('allowed', false, 'reason', 'That unit isn''t on this page.');
    end if;
    update class_items i set position = x.n, unit = (x.e ->> 'unit')::uuid from jsonb_array_elements(p_items) with ordinality x(e, n) where i.id = (x.e ->> 'id')::uuid and i.class = p_class;
  end if;
  return jsonb_build_object('allowed', true);
end $$;

-- Taking something off the page never deletes an assignment, its work or its grades.
create or replace function remove_class_item(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i class_items;
begin
  select * into i from class_items where id = p_id;
  if i.id is null or not _teaches(i.class) then return _page_refuse(i.class); end if;
  delete from class_items where id = i.id;
  perform write_audit('learning.class_page.remove', 'Allowed', format('%s "%s" class %s', i.kind, i.title, i.class));
  return jsonb_build_object('allowed', true, 'work_kept', i.kind = 'work');
exception when sqlstate 'P0001' then
  return refuse('learning.class_page.remove', sqlerrm, p_id::text);
end $$;
create or replace function remove_unit(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare u class_units; n int;
begin
  select * into u from class_units where id = p_id;
  if u.id is null or not _teaches(u.class) then return _page_refuse(u.class); end if;
  delete from class_items where unit = u.id; get diagnostics n = row_count;
  delete from class_units where id = u.id;
  perform write_audit('learning.class_page.remove', 'Allowed', format('unit "%s" with %s items, class %s', u.title, n, u.class));
  return jsonb_build_object('allowed', true, 'items', n);
exception when sqlstate 'P0001' then
  return refuse('learning.class_page.remove', sqlerrm, p_id::text);
end $$;

-- ---------------------------------------------------------------- updates to the whole class
create or replace function post_class_update(p_classes uuid[], p_body text, p_links jsonb default '[]', p_files jsonb default '[]', p_pinned boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c uuid; l jsonb := _web_links(p_links); f jsonb; n int := 0;
begin
  if coalesce(cardinality(p_classes), 0) not between 1 and 20 then return jsonb_build_object('allowed', false, 'reason', 'Choose the class, or up to 20.'); end if;
  if coalesce(trim(p_body), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Write the update.'); end if;
  if length(trim(p_body)) > 8000 then return jsonb_build_object('allowed', false, 'reason', 'That is long for an update. Put it on a page and link to it.'); end if;
  if l is null then return jsonb_build_object('allowed', false, 'reason', 'A link starts with https:// and has no spaces.'); end if;
  foreach c in array p_classes loop
    if not _teaches(c) then return refuse('learning.class.update', 'Only the class''s teachers post its updates.', c::text); end if;
  end loop;
  if jsonb_array_length(coalesce(p_files, '[]')) > 0 and cardinality(p_classes) > 1 then return jsonb_build_object('allowed', false, 'reason', 'An update with a file goes to one class at a time.'); end if;
  foreach c in array p_classes loop
    f := _class_files(p_files, c);
    if f is null then return jsonb_build_object('allowed', false, 'reason', 'A file didn''t finish uploading. Add it again.'); end if;
    insert into class_updates (class, person, body, links, files, pinned) values (c, current_person_id(), trim(p_body), l, f, coalesce(p_pinned, false));
    perform _publish('learning.class.updated', jsonb_build_object('class', c), null);
    n := n + 1;
  end loop;
  return jsonb_build_object('allowed', true, 'posted', n);
end $$;
-- Taken down, and kept
create or replace function remove_class_update(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare u class_updates;
begin
  select * into u from class_updates where id = p_id;
  if u.id is null or not (_teaches(u.class) or _campus_learning(u.class, 'learning.schedule.manage')) then
    return refuse('learning.class.update', 'Only the class''s teachers or its campus take an update down.', p_id::text);
  end if;
  update class_updates set removed_at = coalesce(removed_at, now()), removed_by = coalesce(removed_by, current_person_id()) where id = u.id;
  perform write_audit('learning.class.update_removed', 'Allowed', format('update %s class %s', u.id, u.class));
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- the student's and family's class lists point to the page
drop function _student_work(uuid, boolean);
create function _student_work(p_student uuid, p_released_only boolean) returns table (assignment uuid, class uuid, class_name text, title text,
  due_at timestamptz, state text, points numeric, score numeric, feedback text, graded_at timestamptz, category text, days_waiting int, grading_overdue boolean, links jsonb,
  kind text, submission_type text)
language sql stable security definer set search_path = public as $$
  select a.id, c.id, c.name, a.title, _due_for(a.id, p_student),
         case when p_released_only then _seen_state(a.id, p_student) else w.state end, a.points,
         case when not p_released_only or r.yes then g.score end,
         case when not p_released_only or r.yes then g.feedback end,
         case when not p_released_only or r.yes then g.graded_at end,
         gc.name,
         case when w.state in ('submitted', 'submitted_late', 'not_graded') then greatest(0, current_date - _grading_due(a.id, p_student)::date) end,
         w.state in ('submitted', 'submitted_late', 'not_graded') and a.points is not null
           and now() > _grading_due(a.id, p_student) + make_interval(days => _grading_window()),
         a.links, a.kind, a.submission_type
    from class_enrollments e join classes c on c.id = e.class and c.status = 'active'
    join assignments a on a.class = c.id and _visible(a)
    left join grades g on g.assignment = a.id and g.student = p_student
    left join grading_categories gc on gc.id = a.category
    cross join lateral (select _work_state(a.id, p_student) as state) w
    cross join lateral (select _grade_released(a.id, p_student) as yes) r
   where e.student = p_student and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)
$$;

-- The gradebook says which assignments are quizzes, so a quiz opens as one (0402)
do $do$ declare def text; was text; begin
  select pg_get_functiondef('_class_gradebook_body(uuid)'::regprocedure) into was;
  def := replace(was, '''submission_type'', a.submission_type', '''submission_type'', a.submission_type, ''kind'', a.kind');
  if def = was then raise exception 'the gradebook changed: add the kind of work by hand'; end if;
  execute def;
end $do$;

revoke all on function _seen_state(uuid, uuid), _unit_open(class_units), _item_open(class_items), _item_json(class_items, text, uuid), _updates_json(uuid, int), _class_page(uuid, text, uuid), _page_refuse(uuid),
  _student_work(uuid, boolean) from public, anon, authenticated;
select _hand_functions_to_app();
