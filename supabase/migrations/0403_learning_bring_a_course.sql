-- 0403: bring a course in (2026-12-23).
--
-- Work order docs/work-orders/2026-12-23-classroom.md. Two ways to fill a class's page without starting over:
--   * copy a class: last year's, another section's, or one a teacher of the same course has offered. Pages, assignments,
--     rubrics and quizzes come as drafts. No student, work or grade is ever copied.
--   * a course exported from Schoology (or any system that writes the open Common Cartridge format). The teacher's own
--     browser opens the file and sends its parts here a unit at a time (app/course-import.js). What the file doesn't hold,
--     or K12 Stack doesn't take, is listed for the teacher before anything is saved, and kept with the import.
-- Everything arrives as a draft. An import can be undone while no student has worked on what it brought.

create table course_imports (
  id          uuid primary key default gen_random_uuid(),
  class       uuid not null references classes(id),
  person      uuid not null references people(id),
  kind        text not null check (kind in ('copy', 'common_cartridge')),
  source      text not null,                     -- the file's name, or the class copied
  sha256      text check (sha256 ~ '^[0-9a-f]{64}$'),
  counts      jsonb not null default '{}',
  left_out    jsonb not null default '[]',       -- [{what, why, names}]
  started_at  timestamptz not null default now(),
  finished_at timestamptz,
  undone_at   timestamptz
);
select _org_table('course_imports');
select _legal_hold_guard_on('course_imports');
create index on course_imports (class, started_at desc);
revoke all on course_imports from authenticated, anon;

create or replace function _tally(p jsonb, p_add jsonb) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_object_agg(k, coalesce((p ->> k)::int, 0) + coalesce((p_add ->> k)::int, 0)), '{}')
    from (select jsonb_object_keys(coalesce(p, '{}')) k union select jsonb_object_keys(coalesce(p_add, '{}'))) x
$$;

-- ---------------------------------------------------------------- copying a class
create or replace function _may_copy(p_class uuid) returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), 'learning.class.teach') and exists (select 1 from classes c where c.id = p_class and (
       exists (select 1 from class_staff s where s.class = c.id and s.person = current_person_id() and s.role in ('teacher', 'co_teacher'))
       or (c.share_copy and exists (select 1 from class_staff s join classes m on m.id = s.class where s.person = current_person_id() and s.role in ('teacher', 'co_teacher') and m.course = c.course))))
$$;

create or replace function course_sources(p_class uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _teaches(p_class) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers bring a course into it.'); end if;
  return jsonb_build_object('allowed', true, 'sources', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'session', s.name, 'starts_on', s.starts_on, 'course', k.title,
        'same_course', c.course = (select course from classes where id = p_class),
        'teacher', (select string_agg(p.full_name, ', ') from class_staff t join people p on p.id = t.person where t.class = c.id and t.role = 'teacher'),
        'units', (select count(*) from class_units u where u.class = c.id), 'pages', (select count(*) from class_items i where i.class = c.id and i.kind <> 'work'),
        'work', (select count(*) from assignments a where a.class = c.id and a.kind = 'work'), 'quizzes', (select count(*) from assignments a where a.class = c.id and a.kind = 'quiz'))
        order by (c.course = (select course from classes where id = p_class)) desc, s.starts_on desc, c.name), '[]')
      from classes c join academic_sessions s on s.id = c.session join courses k on k.id = c.course where c.id <> p_class and _may_copy(c.id)),
    'imports', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'kind', i.kind, 'source', i.source, 'counts', i.counts, 'left_out', i.left_out, 'at', i.started_at, 'finished', i.finished_at is not null, 'undone', i.undone_at is not null) order by i.started_at desc), '[]')
      from course_imports i where i.class = p_class));
end $$;

-- p_shift_days moves every due date; null leaves due dates empty. Copying again brings only what isn't here yet.
create or replace function copy_class(p_from uuid, p_to uuid, p_shift_days int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare src classes; imp uuid; u record; i record; a record; nu uuid; na uuid; cat uuid; n_units int := 0; n_pages int := 0; n_work int := 0; n_quiz int := 0; z quizzes; f jsonb; k text; it jsonb; items_ jsonb; lost jsonb := '[]';
begin
  if not _teaches(p_to) then return refuse('learning.course.copy', 'Only the class''s teachers bring a course into it.', p_to::text); end if;
  if p_from = p_to or not _may_copy(p_from) then return refuse('learning.course.copy', 'That class isn''t one you can copy.', p_from::text); end if;
  if p_shift_days not between -1500 and 1500 then return jsonb_build_object('allowed', false, 'reason', 'Choose the first day of each class to move the due dates.'); end if;
  select * into src from classes where id = p_from;
  insert into course_imports (class, person, kind, source, finished_at) values (p_to, current_person_id(), 'copy', src.name, now()) returning id into imp;
  update classes set intro = coalesce(intro, src.intro) where id = p_to;
  for a in select * from assignments where class = p_from order by created_at loop
    k := 'copy:' || a.id;
    continue when exists (select 1 from assignments where class = p_to and source_id = k);
    cat := null;
    if a.category is not null then
      insert into grading_categories (class, name, weight) select p_to, name, weight from grading_categories g where g.id = a.category on conflict (org_id, class, name) do nothing;
      select t.id into cat from grading_categories t join grading_categories g on g.id = a.category and t.name = g.name where t.class = p_to;
    end if;
    insert into assignments (class, title, instructions, category, points, due_at, status, standards, late_allowed, created_by, source_id, submission_type, source_item, links, files, kind, rubric, rubric_from)
    values (p_to, a.title, a.instructions, cat, a.points, case when p_shift_days is not null then a.due_at + make_interval(days => p_shift_days) end, 'draft', a.standards, a.late_allowed, current_person_id(), k,
            a.submission_type, a.source_item, a.links, coalesce(_adopt_files(a.files, p_to, true), '[]'), a.kind, a.rubric, a.rubric_from) returning id into na;
    if a.kind = 'quiz' then
      select * into z from quizzes where assignment = a.id; items_ := '[]';
      for it in select * from jsonb_array_elements(z.items) loop
        if it ? 'draw' then
          if exists (select 1 from question_banks b where b.id = (it -> 'draw' ->> 'bank')::uuid and _bank_seen(b)) then items_ := items_ || jsonb_build_array(it);
          else lost := lost || jsonb_build_object('what', format('Questions drawn from "%s"', it -> 'draw' ->> 'title'), 'why', 'That question bank isn''t shared with you.', 'names', jsonb_build_array(a.title)); end if;
        else items_ := items_ || jsonb_build_array(it || jsonb_build_object('files', coalesce(_adopt_files(it -> 'files', p_to, true), '[]'))); end if;
      end loop;
      insert into quizzes (assignment, items, minutes, attempts, keep, shuffle_questions, shuffle_choices, show, code)
      values (na, items_, z.minutes, z.attempts, z.keep, z.shuffle_questions, z.shuffle_choices, z.show, z.code);
      n_quiz := n_quiz + 1;
    else n_work := n_work + 1; end if;
  end loop;
  for u in select null::uuid id, null::text title, null::text summary, 0 position union all select id, title, summary, position from class_units where class = p_from order by 4 loop
    nu := null;
    if u.id is not null then
      select id into nu from class_units where class = p_to and source_id = 'copy:' || u.id;
      if nu is null then
        insert into class_units (class, title, summary, position, source_id) values (p_to, u.title, u.summary, coalesce((select max(position) + 1 from class_units where class = p_to), 1), 'copy:' || u.id) returning id into nu;
        n_units := n_units + 1;
      end if;
    end if;
    for i in select * from class_items where class = p_from and unit is not distinct from u.id order by position loop
      continue when exists (select 1 from class_items where class = p_to and source_id = 'copy:' || i.id);
      na := null;
      if i.kind = 'work' then
        select id into na from assignments where class = p_to and source_id = 'copy:' || i.assignment;
        continue when na is null or exists (select 1 from class_items where assignment = na);
      elsif i.kind = 'material' and not exists (select 1 from curriculum_items m where m.id = i.material and m.status <> 'retired' and _library_sees(m)) then
        lost := lost || jsonb_build_object('what', 'A library material', 'why', 'It isn''t in your library.', 'names', jsonb_build_array(i.title)); continue;
      end if;
      insert into class_items (class, unit, position, kind, title, body, files, links, assignment, material, created_by, source_id)
      values (p_to, nu, coalesce((select max(position) + 1 from class_items where class = p_to and unit is not distinct from nu), 1), i.kind, i.title, i.body, coalesce(_adopt_files(i.files, p_to, true), '[]'), i.links, na, i.material, current_person_id(), 'copy:' || i.id);
      if i.kind <> 'work' then n_pages := n_pages + 1; end if;
    end loop;
  end loop;
  update course_imports set counts = jsonb_build_object('units', n_units, 'pages', n_pages, 'work', n_work, 'quizzes', n_quiz), left_out = lost where id = imp;
  perform write_audit('learning.course.copy', 'Allowed', format('class %s to %s: %s units, %s pages, %s assignments, %s quizzes', p_from, p_to, n_units, n_pages, n_work, n_quiz));
  return jsonb_build_object('allowed', true, 'import', imp, 'units', n_units, 'pages', n_pages, 'work', n_work, 'quizzes', n_quiz, 'left_out', lost);
end $$;

-- ---------------------------------------------------------------- a course from a file
create or replace function start_course_import(p_class uuid, p_file text, p_sha256 text, p_left_out jsonb default '[]') returns jsonb
language plpgsql security definer set search_path = public as $$
declare x uuid; was timestamptz;
begin
  if not _teaches(p_class) then return refuse('learning.course.import', 'Only the class''s teachers bring a course into it.', p_class::text); end if;
  if lower(coalesce(p_sha256, '')) !~ '^[0-9a-f]{64}$' then return jsonb_build_object('allowed', false, 'reason', 'Choose the file again.'); end if;
  select started_at into was from course_imports where class = p_class and sha256 = lower(p_sha256) and undone_at is null and finished_at is not null order by started_at desc limit 1;
  if was is not null then return jsonb_build_object('allowed', false, 'reason', format('This file is already in this class, from %s. Undo that one first to bring it in again.', to_char(was at time zone 'America/Chicago', 'Mon FMDD'))); end if;
  insert into course_imports (class, person, kind, source, sha256, left_out)
  values (p_class, current_person_id(), 'common_cartridge', left(coalesce(nullif(trim(p_file), ''), 'A course file'), 200), lower(p_sha256),
          coalesce((select jsonb_agg(jsonb_build_object('what', left(e ->> 'what', 200), 'why', left(e ->> 'why', 400), 'names', (select coalesce(jsonb_agg(left(n, 200)), '[]') from (select n from jsonb_array_elements_text(case when jsonb_typeof(e -> 'names') = 'array' then e -> 'names' else '[]' end) n limit 100) y)))
                      from (select e from jsonb_array_elements(case when jsonb_typeof(p_left_out) = 'array' then p_left_out else '[]' end) e limit 100) z), '[]')) returning id into x;
  perform write_audit('learning.course.import', 'Allowed', format('class %s from a file, import %s', p_class, x));
  return jsonb_build_object('allowed', true, 'import', x);
end $$;

-- One unit: {title, summary, items: [{kind: page|work|quiz, title, body, files, links, points, questions, minutes, attempts}]}. Title null puts them at the top.
create or replace function add_import_unit(p_import uuid, p_unit jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m course_imports; uid uuid; i jsonb; r jsonb; q jsonb; good jsonb; bad jsonb := '[]'; tag text; n jsonb := '{}'; aid uuid; ttl text; x jsonb; num int;
begin
  select * into m from course_imports where id = p_import for update;
  if m.id is null or m.person is distinct from current_person_id() or not _teaches(m.class) or m.finished_at is not null or m.undone_at is not null then
    return refuse('learning.course.import', 'That import isn''t open.', p_import::text);
  end if;
  tag := 'import:' || m.id;
  if jsonb_typeof(p_unit -> 'items') is distinct from 'array' or jsonb_array_length(p_unit -> 'items') > 500 then return jsonb_build_object('allowed', false, 'reason', 'A unit has up to 500 things in it.'); end if;
  if nullif(trim(p_unit ->> 'title'), '') is not null then
    r := save_unit(m.class, p_unit ->> 'title', p_unit ->> 'summary');
    uid := (r ->> 'id')::uuid; update class_units set source_id = tag where id = uid;
    n := _tally(n, '{"units": 1}');
  end if;
  for i in select * from jsonb_array_elements(p_unit -> 'items') loop
    ttl := left(coalesce(nullif(trim(i ->> 'title'), ''), 'Untitled'), 300);
    if i ->> 'kind' = 'page' or i ->> 'kind' = 'heading' then
      r := save_class_item(m.class, i ->> 'kind', ttl, uid, left(i ->> 'body', 200000), coalesce(i -> 'files', '[]'), coalesce(i -> 'links', '[]'));
      if (r ->> 'allowed')::boolean then update class_items set source_id = tag where id = (r ->> 'id')::uuid; n := _tally(n, '{"pages": 1}');
      else bad := bad || jsonb_build_object('title', ttl, 'reason', r ->> 'reason'); end if;
      continue;
    end if;
    aid := null;
    if i ->> 'kind' = 'quiz' then
      good := '[]'; num := 0;
      for q in select * from jsonb_array_elements(case when jsonb_typeof(i -> 'questions') = 'array' then i -> 'questions' else '[]' end) loop
        num := num + 1; x := _question_read(q);
        if x ? 'reason' then bad := bad || jsonb_build_object('title', format('%s, question %s', ttl, num), 'reason', x ->> 'reason'); else good := good || jsonb_build_array(x -> 'question'); end if;
      end loop;
      if good <> '[]' then
        r := save_quiz(m.class, ttl, good, jsonb_strip_nulls(jsonb_build_object('minutes', case when i ->> 'minutes' ~ '^[1-9][0-9]{0,2}$' then i ->> 'minutes' end, 'attempts', case when i ->> 'attempts' ~ '^[1-9]$' then i ->> 'attempts' end)), nullif(i ->> 'body', ''));
        if (r ->> 'allowed')::boolean then aid := (r ->> 'id')::uuid; n := _tally(n, jsonb_build_object('quizzes', 1, 'questions', jsonb_array_length(good)));
        else bad := bad || jsonb_build_object('title', ttl, 'reason', r ->> 'reason'); continue; end if;
      else bad := bad || jsonb_build_object('title', ttl, 'reason', 'None of its questions could be used.'); continue; end if;
    elsif i ->> 'kind' = 'work' then
      r := save_assignment(m.class, ttl, nullif(i ->> 'body', ''), null, case when i ->> 'points' ~ '^[0-9]{1,5}(\.[0-9]{1,2})?$' then (i ->> 'points')::numeric end);
      aid := (r ->> 'id')::uuid; n := _tally(n, '{"work": 1}');
      r := set_assignment_files(aid, coalesce(i -> 'files', '[]'), coalesce(i -> 'links', '[]'));
      if not (r ->> 'allowed')::boolean then bad := bad || jsonb_build_object('title', ttl, 'reason', r ->> 'reason'); end if;
    else bad := bad || jsonb_build_object('title', ttl, 'reason', 'Not something a class page holds.'); continue; end if;
    update assignments set source_id = tag where id = aid;
    r := save_class_item(m.class, 'work', ttl, uid, null, '[]', '[]', aid);
    update class_items set source_id = tag where id = (r ->> 'id')::uuid;
  end loop;
  update course_imports set counts = _tally(counts, n), left_out = left_out || (select coalesce(jsonb_agg(jsonb_build_object('what', b ->> 'title', 'why', b ->> 'reason', 'names', '[]'::jsonb)), '[]') from jsonb_array_elements(bad) b) where id = m.id;
  return jsonb_build_object('allowed', true, 'unit', uid, 'added', n, 'problems', bad);
end $$;

-- A question bank from the file, for its importer alone. Questions that can't be used are listed, not saved.
create or replace function add_import_bank(p_import uuid, p_title text, p_questions jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m course_imports; r jsonb; q jsonb; x jsonb; good jsonb := '[]'; bad jsonb := '[]'; bid uuid; num int := 0;
begin
  select * into m from course_imports where id = p_import for update;
  if m.id is null or m.person is distinct from current_person_id() or m.finished_at is not null or m.undone_at is not null then return refuse('learning.course.import', 'That import isn''t open.', p_import::text); end if;
  for q in select * from jsonb_array_elements(case when jsonb_typeof(p_questions) = 'array' then p_questions else '[]' end) loop
    num := num + 1; x := _question_read(q);
    if x ? 'reason' then bad := bad || jsonb_build_object('title', format('%s, question %s', p_title, num), 'reason', x ->> 'reason'); else good := good || jsonb_build_array(q); end if;
  end loop;
  if good <> '[]' then
    r := save_question_bank(coalesce(nullif(trim(p_title), ''), 'Imported questions'), (select k.code from classes c join courses k on k.id = c.course where c.id = m.class));
    if not (r ->> 'allowed')::boolean then return r; end if;
    bid := (r ->> 'id')::uuid; update question_banks set source_id = 'import:' || m.id where id = bid;
    r := save_questions(bid, good);
    if not (r ->> 'allowed')::boolean then return r; end if;
  end if;
  update course_imports set counts = _tally(counts, jsonb_build_object('banks', case when bid is null then 0 else 1 end, 'bank_questions', jsonb_array_length(good))),
    left_out = left_out || (select coalesce(jsonb_agg(jsonb_build_object('what', b ->> 'title', 'why', b ->> 'reason', 'names', '[]'::jsonb)), '[]') from jsonb_array_elements(bad) b) where id = m.id;
  return jsonb_build_object('allowed', true, 'bank', bid, 'questions', jsonb_array_length(good), 'problems', bad);
end $$;

create or replace function finish_course_import(p_import uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m course_imports;
begin
  update course_imports set finished_at = now() where id = p_import and person = current_person_id() and finished_at is null and undone_at is null returning * into m;
  if m.id is null then return refuse('learning.course.import', 'That import isn''t open.', p_import::text); end if;
  perform _publish('learning.course.imported', jsonb_build_object('class', m.class, 'import', m.id), null);
  return jsonb_build_object('allowed', true, 'counts', m.counts, 'left_out', m.left_out);
end $$;

-- Take back what an import brought, except work a student has started and anything the teacher has changed since.
create or replace function undo_course_import(p_import uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m course_imports; kept int; work uuid[]; tags text[];
begin
  select * into m from course_imports where id = p_import for update;
  if m.id is null or not _teaches(m.class) then return refuse('learning.course.undo', 'Only the class''s teachers undo an import.', p_import::text); end if;
  if m.undone_at is not null then return jsonb_build_object('allowed', false, 'reason', 'That import is already undone.'); end if;
  if m.kind = 'copy' then return jsonb_build_object('allowed', false, 'reason', 'Take a copied unit off the page with Remove. Its assignments stay as drafts in the gradebook.'); end if;
  work := array(select a.id from assignments a where a.class = m.class and a.source_id = 'import:' || m.id and a.status = 'draft'
                  and (m.finished_at is null or (a.updated_at <= m.finished_at and not exists (select 1 from quizzes z where z.assignment = a.id and z.updated_at > m.finished_at)))
                  and not exists (select 1 from submissions s where s.assignment = a.id) and not exists (select 1 from grades g where g.assignment = a.id) and not exists (select 1 from quiz_attempts t where t.assignment = a.id));
  select count(*) into kept from assignments a where a.class = m.class and a.source_id = 'import:' || m.id and not a.id = any (work);
  delete from class_items where class = m.class and source_id = 'import:' || m.id and (kind <> 'work' or assignment = any (work)) and updated_at <= created_at;
  delete from quizzes where assignment = any (work);
  delete from work_comments where assignment = any (work);
  update class_items set source_id = null where class = m.class and assignment = any (work);
  delete from class_items where assignment = any (work);
  delete from assignments where id = any (work);
  delete from class_units u where class = m.class and source_id = 'import:' || m.id and not exists (select 1 from class_items i where i.unit = u.id);
  update question_banks set retired_at = now() where source_id = 'import:' || m.id and retired_at is null;
  update course_imports set undone_at = now(), finished_at = coalesce(finished_at, now()) where id = m.id;
  perform write_audit('learning.course.undo', 'Allowed', format('import %s class %s, %s assignments kept', m.id, m.class, kept));
  return jsonb_build_object('allowed', true, 'work_kept', kept, 'pages_kept', (select count(*) from class_items where class = m.class and source_id = 'import:' || m.id));
exception when sqlstate 'P0001' then return refuse('learning.course.undo', sqlerrm, p_import::text);
end $$;

-- ---------------------------------------------------------------- on the menus, website and phone alike (stacks/manifest.js)
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Course pages', array[]::text[]),
  ('learning', 'Grade work', array['cap:learning.class.teach']::text[]),
  ('learning', 'Quizzes', array['cap:learning.class.teach', 'cap:learning.content.manage']::text[]),
  ('learning', 'Rubrics', array['cap:learning.class.teach', 'cap:learning.content.manage']::text[])
on conflict (stack, screen) do update set needs = excluded.needs;
select _register_app_screen('learning', 'Course pages', 'Teaching and Learning', 'Course pages', 'rectangle.stack', '_app_menu_may(text,text)', 15);
select _register_app_screen('learning', 'Grade work', 'Teaching and Learning', 'Grade work', 'checkmark.rectangle.stack', '_app_menu_may(text,text)', 22);
select _register_app_screen('learning', 'Quizzes', 'Teaching and Learning', 'Quizzes', 'questionmark.bubble', '_app_menu_may(text,text)', 24);
select _register_app_screen('learning', 'Rubrics', 'Teaching and Learning', 'Rubrics', 'square.grid.3x2', '_app_menu_may(text,text)', 26);

-- ---------------------------------------------------------------- a private copy of the demo
-- Opening the demo copies the district with new ids (0013). Ids kept inside a list of files, a paper or a set of TEKS
-- levels have to move with them, or a pinned comment loses its file and a level loses its TEKS.
-- It runs as whoever is copying (the server's own copy step owns the list of new ids), so it is not a definer function.
create or replace function _clone_learning_ids() returns trigger language plpgsql set search_path = public as $$
declare col text; j jsonb := to_jsonb(new); t text; x text; was text;
begin
  if current_setting('k12.cloning', true) is distinct from 'on' or to_regclass('pg_temp._clone_map') is null then return new; end if;
  foreach col in array tg_argv loop
    t := j ->> col; was := t;
    continue when t is null or length(t) < 36;
    for x in select distinct m[1] from regexp_matches(t, '"([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})"', 'g') m loop
      t := replace(t, x, coalesce((select c.new from pg_temp._clone_map c where c.old = x and c.tbl = any (array['learning_files', 'standards', 'question_banks', 'questions']::regclass[]) limit 1), x));
    end loop;
    if t <> was then j := jsonb_set(j, array[col], t::jsonb); end if;
  end loop;
  return jsonb_populate_record(new, j);
end $$;
do $do$ declare r record; begin
  for r in select * from (values ('assignments', 'files, rubric'), ('submissions', 'files'), ('submission_versions', 'files'), ('grades', 'standard_levels'), ('rubrics', 'criteria'),
      ('class_items', 'files'), ('class_updates', 'files'), ('questions', 'question'), ('quizzes', 'items'), ('quiz_attempts', 'paper')) v(tbl, cols) loop
    execute format('create trigger a_clone_learning_ids before insert on %I for each row when (current_setting(''k12.cloning'', true) = ''on'') execute function _clone_learning_ids(%s)', r.tbl, r.cols);
  end loop;
end $do$;

revoke all on function _tally(jsonb, jsonb), _may_copy(uuid), _clone_learning_ids() from public, anon, authenticated;
select _hand_functions_to_app();
