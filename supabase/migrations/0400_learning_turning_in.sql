-- 0400: turning in files, photos and links, rubrics, and comments on the work (2026-12-23).
--
-- Work order docs/work-orders/2026-12-23-classroom.md. The first of four files that let a district leave its separate
-- learning management system: this one, course pages (0401), quizzes (0402) and bringing a course in (0403).
--
-- What a student turns in: words, files (a photo, a PDF, an Office document, a recording) and links. Files go straight to
-- the district's own private bucket at a place the server names. Every turn-in is kept, so a second try never erases the
-- first. A teacher scores with or without a rubric, comments on the work or on a spot in a file, and can send it back to
-- fix. What a teacher writes is seen by the student and, in the family portal, by the parents, once it is released. There
-- are no replies: staff and students don't message one another here (docs/design/lms.md, question 10).
--
-- The rule this stack keeps: work not graded yet never counts against a student. A grade already given stays in the
-- average while the student fixes the work, until the teacher scores the new try.

-- ---------------------------------------------------------------- district choices
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'lms_file_mb', '25', 'District practice. Larger files cost storage and are slow on a home connection.',
       'Teaching and Learning', 'Largest file in a class (MB)', 'The largest single file a student or a teacher can add to a class. Up to 50.',
       'number', 'department:curriculum_instruction', 1, 50
  from organizations o on conflict do nothing;

-- ---------------------------------------------------------------- the files
insert into storage.buckets (id, name, public, file_size_limit) values ('learning-files', 'learning-files', false, 52428800)
  on conflict (id) do nothing;

create table learning_files (
  id         uuid primary key default gen_random_uuid(),
  class      uuid not null references classes(id),
  assignment uuid references assignments(id),           -- with student: work turned in. Neither: a file of the class
  student    uuid references students(id),
  added_by   uuid references people(id),                -- the teacher, for a file of the class
  name       text not null check (length(name) between 1 and 200),
  ext        text not null,
  path       text not null,
  sha256     text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  bytes      bigint not null check (bytes between 1 and 52428800),
  sample_url text check (sample_url ~ '^/app/samples/[a-z0-9-]+\.[a-z0-9]+$'),   -- the demo's made-up files, served by the website
  added_at   timestamptz not null default now(),
  check ((assignment is null) = (student is null))
);
select _org_table('learning_files');
select _legal_hold_guard_on('learning_files');
create unique index learning_files_path on learning_files (org_id, path, class);      -- a copied course (0403) lists the same file again
create index on learning_files (path);
create index on learning_files (assignment, student);
create index on learning_files (class);
revoke all on learning_files from authenticated, anon;

create or replace function _file_kinds() returns text[] language sql immutable set search_path = public as $$
  select array['pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp', 'gif', 'docx', 'xlsx', 'pptx', 'doc', 'xls', 'ppt', 'odt', 'ods', 'odp',
               'rtf', 'txt', 'csv', 'm4a', 'mp3', 'wav', 'mp4', 'mov', 'webm']
$$;
create or replace function _file_most() returns bigint language sql stable set search_path = public as $$
  select coalesce((select (value #>> '{}')::numeric from settings where key = 'lms_file_mb'), 25)::bigint * 1048576
$$;
create or replace function _file_json(f learning_files) returns jsonb language sql immutable set search_path = public as $$
  select jsonb_strip_nulls(jsonb_build_object('id', f.id, 'name', f.name, 'ext', f.ext, 'bytes', f.bytes, 'path', f.path, 'sha256', f.sha256, 'url', f.sample_url))
$$;

-- What portal_view decides, without its log line: a storage rule may ask many times for one page. The page itself is
-- logged when it is opened (family_work_detail, family_class_page).
create or replace function _portal_may(p_student uuid, p_area text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_guardian_id(); cat text := _area_category(p_area); g family_access_grants; st students;
begin
  if me is null or cat is null then return false; end if;
  if exists (select 1 from student_guardians where student = p_student and guardian = me and active) then
    return coalesce((_parent_permissions(p_student, me) -> 'permissions' -> cat ->> 'access')::boolean, false);
  end if;
  select * into st from students where id = p_student;
  select * into g from family_access_grants where student = p_student and guardian = me and active order by created_at desc limit 1;
  return g.id is not null and p_area = any (g.scopes)
     and not (_age_on(st.birth_date) >= 18 and g.student_confirmed_at is null)
     and not exists (select 1 from student_restricted_contacts c join guardians x on lower(x.email) = c.email
                      where c.student = p_student and c.active and x.id = me);
end $$;

-- work: turned in as words, files and links. quiz: answered here (0402).
alter table assignments add column if not exists files jsonb not null default '[]';     -- what the teacher hands out with it
alter table assignments add column if not exists kind text not null default 'work' check (kind in ('work', 'quiz'));

-- A student may still add to or change this work
create or replace function _work_open(a assignments, p_student uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(p_student is not null and a.id is not null and a.status = 'published' and _visible(a) and a.submission_type = 'online' and a.kind = 'work'
     and _enrolled(a.class, p_student), false)
$$;

-- Set on a class by its teacher (0401 adds the screens): families may read the course page
alter table classes add column if not exists family_page boolean not null default false;

-- When what an assignment asks was last changed. Undoing an import leaves alone work a teacher has rewritten since (0403).
alter table assignments add column if not exists updated_at timestamptz not null default now();
create or replace function _assignment_changed() returns trigger language plpgsql set search_path = public as $$
begin
  if (new.title, new.instructions, new.points, new.rubric, new.files, new.links, new.standards, new.due_at)
     is distinct from (old.title, old.instructions, old.points, old.rubric, old.files, old.links, old.standards, old.due_at) then new.updated_at := now(); end if;
  return new;
end $$;
create trigger assignment_changed before update on assignments for each row execute function _assignment_changed();

-- A class file a student or family has been given: handed out with work they can see. 0402 adds updates, pages and quizzes.
-- A file on a draft or a hidden page is the teacher's alone.
create or replace function _class_file_shown(f learning_files, p_student uuid, p_family boolean) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from assignments a where a.class = f.class and _visible(a) and a.files @> jsonb_build_array(jsonb_build_object('id', f.id)))
$$;

-- district/class/work/assignment/student/hash.ext, or district/class/shared/hash.ext
create or replace function learning_file_access(p_name text, p_write boolean) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare p text[] := string_to_array(coalesce(p_name, ''), '/'); n int := array_length(string_to_array(coalesce(p_name, ''), '/'), 1);
        cls uuid; a assignments; f learning_files;
begin
  if n is null or n not in (4, 6) or p[1] is distinct from current_org()::text
     or p[n] !~ ('^[0-9a-f]{64}\.(' || array_to_string(_file_kinds(), '|') || ')$')
     or p[2] !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' or p[3] <> (case n when 4 then 'shared' else 'work' end) then return false; end if;
  cls := p[2]::uuid;
  if p_write then
    if n = 4 then return _teaches(cls); end if;
    if p[4] !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' or p[5] is distinct from current_student_id()::text then return false; end if;
    select * into a from assignments where id = p[4]::uuid and class = cls;
    return _work_open(a, current_student_id());
  end if;
  -- Stored but not recorded yet: only the person who may put it there (add_learning_file looks for it)
  if not exists (select 1 from learning_files where path = p_name) then return learning_file_access(p_name, true); end if;
  for f in select * from learning_files where path = p_name loop
    if _teaches(f.class) or (_campus_learning(f.class, 'learning.campus.view') and record_notice_pass('student')) then return true; end if;
    if f.student is not null then return coalesce(f.student = current_student_id(), false) or _portal_may(f.student, 'grades'); end if;
    if _enrolled(f.class, current_student_id()) and _class_file_shown(f, current_student_id(), false) then return true; end if;
    if current_guardian_id() is not null
       and exists (select 1 from class_enrollments e where e.class = f.class and (e.ends_on is null or e.ends_on >= current_date)
                      and _portal_may(e.student, 'grades') and _class_file_shown(f, e.student, true)) then return true; end if;
  end loop;
  return false;
end $$;
revoke execute on function learning_file_access(text, boolean) from public, anon;
grant execute on function learning_file_access(text, boolean) to authenticated;

drop policy if exists learning_files_insert on storage.objects;
drop policy if exists learning_files_read on storage.objects;
create policy learning_files_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'learning-files' and (select public.learning_file_access(name, true)));
create policy learning_files_read on storage.objects for select to authenticated
  using (bucket_id = 'learning-files' and (select public.learning_file_access(name, false)));

-- Where to put a file. The server names the place; the browser and the phone never choose the district or the student.
create or replace function learning_file_path(p_name text, p_sha256 text, p_bytes bigint, p_assignment uuid default null, p_class uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare sha text := lower(coalesce(p_sha256, '')); x text := lower(coalesce(substring(p_name from '\.([A-Za-z0-9]{1,5})$'), '')); a assignments; me uuid := current_student_id();
begin
  if x = 'jpeg' then x := 'jpg'; end if;
  if sha !~ '^[0-9a-f]{64}$' or not (x = any (_file_kinds())) then
    return jsonb_build_object('allowed', false, 'reason', 'That kind of file can''t be added. Use a photo, a PDF, an Office document, a recording or a video.');
  end if;
  if coalesce(p_bytes, 0) < 1 then return jsonb_build_object('allowed', false, 'reason', 'That file is empty.'); end if;
  if p_bytes > _file_most() then
    return jsonb_build_object('allowed', false, 'reason', format('That file is %s MB. A file here can be up to %s MB.', ceil(p_bytes / 1048576.0), _file_most() / 1048576));
  end if;
  if p_assignment is not null then
    select * into a from assignments where id = p_assignment;
    if not _work_open(a, me) then return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t open to you.'); end if;
    if (select count(*) from learning_files where assignment = a.id and student = me) >= 60 then
      return jsonb_build_object('allowed', false, 'reason', 'This assignment already has 60 of your files. Ask your teacher.');
    end if;
    return jsonb_build_object('allowed', true, 'bucket', 'learning-files', 'path', concat_ws('/', current_org(), a.class, 'work', a.id, me, sha || '.' || x));
  end if;
  if p_class is null or not _teaches(p_class) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers add files to it.'); end if;
  return jsonb_build_object('allowed', true, 'bucket', 'learning-files', 'path', concat_ws('/', current_org(), p_class, 'shared', sha || '.' || x));
end $$;

-- Record it once it is there. The same file twice is the same file.
create or replace function add_learning_file(p_path text, p_name text, p_bytes bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p text[] := string_to_array(coalesce(p_path, ''), '/'); n int := coalesce(array_length(string_to_array(coalesce(p_path, ''), '/'), 1), 0); there boolean := true; f learning_files;
        nm text := left(coalesce(nullif(trim(regexp_replace(coalesce(p_name, ''), '[\x00-\x1f/\\]', ' ', 'g')), ''), 'File'), 200);
begin
  if not learning_file_access(p_path, true) then return refuse('learning.file.add', 'That file can''t be added here.', left(p_path, 200)); end if;
  if coalesce(p_bytes, 0) not between 1 and _file_most() then return jsonb_build_object('allowed', false, 'reason', 'That file is empty or too large.'); end if;
  if to_regclass('storage.objects') is not null then
    execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there using 'learning-files', p_path;
  end if;
  if not there then return jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.'); end if;
  insert into learning_files (class, assignment, student, added_by, name, ext, path, sha256, bytes)
  values (p[2]::uuid, case when n = 6 then p[4]::uuid end, case when n = 6 then p[5]::uuid end, case when n = 4 then current_person_id() end,
          nm, split_part(p[n], '.', 2), p_path, split_part(p[n], '.', 1), p_bytes)
  on conflict (org_id, path, class) do update set name = excluded.name
  returning * into f;
  return jsonb_build_object('allowed', true, 'file', _file_json(f));
end $$;

-- The files of one student's work, by id. Null when one of them isn't there.
create or replace function _work_files(p_files jsonb, p_assignment uuid, p_student uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when count(*) filter (where f.id is null) > 0 or count(*) > 20 then null else coalesce(jsonb_agg(_file_json(f) order by e.n), '[]') end
    from jsonb_array_elements(case when jsonb_typeof(p_files) = 'array' then p_files else '[]' end) with ordinality e(x, n)
    left join lateral (select * from learning_files k where k.assignment = p_assignment and k.student = p_student
                          and (k.id::text = e.x ->> 'id' or k.sha256 = lower(e.x ->> 'sha256')) order by (k.id::text = e.x ->> 'id') desc limit 1) f on true
$$;
-- The files of a class, by id, for a page, an update or a question
create or replace function _class_files(p_files jsonb, p_class uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when count(*) filter (where f.id is null) > 0 or count(*) > 50 then null else coalesce(jsonb_agg(_file_json(f) order by e.n), '[]') end
    from jsonb_array_elements(case when jsonb_typeof(p_files) = 'array' then p_files else '[]' end) with ordinality e(x, n)
    left join learning_files f on f.class = p_class and f.student is null and f.id::text = e.x ->> 'id'
$$;
-- Links a person adds: a web address and what to call it. Null when one isn't a web address.
create or replace function _web_links(p_links jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select case when count(*) filter (where coalesce(trim(e.x ->> 'url'), '') !~* '^https?://[a-z0-9.-]+(:[0-9]+)?([/?#]\S*)?$' or length(e.x ->> 'url') > 2000) > 0 or count(*) > 50 then null
              else coalesce(jsonb_agg((e.x - 'url' - 'label') || jsonb_build_object('url', trim(e.x ->> 'url'),
                     'label', left(coalesce(nullif(trim(e.x ->> 'label'), ''), trim(e.x ->> 'url')), 200)) order by e.n), '[]') end
    from jsonb_array_elements(case when jsonb_typeof(p_links) = 'array' then p_links else '[]' end) with ordinality e(x, n)
$$;

-- The files and links handed out with an assignment. Links picked from Drive or Microsoft (attach_cloud_file) keep their marks.
create or replace function set_assignment_files(p_assignment uuid, p_files jsonb default '[]', p_links jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; f jsonb; l jsonb;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.assignment.files', 'Only the class''s teachers change its assignments.', p_assignment::text); end if;
  f := _class_files(p_files, a.class); l := case when p_links is null then a.links else _web_links(p_links) end;
  if f is null then return jsonb_build_object('allowed', false, 'reason', 'A file didn''t finish uploading. Add it again.'); end if;
  if l is null then return jsonb_build_object('allowed', false, 'reason', 'A link starts with https:// and has no spaces.'); end if;
  update assignments set files = f, links = l where id = a.id;
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- what was turned in, every time
alter table submissions add column if not exists links jsonb not null default '[]';
alter table submissions add column if not exists note text;                       -- the student's note, sent with the work
alter table submissions add column if not exists redo boolean not null default false;   -- the teacher sent it back to fix
alter table submissions add column if not exists returned_note text;
alter table submissions add column if not exists returned_at timestamptz;
alter table submissions add column if not exists returned_by uuid references people(id);

create table submission_versions (
  id           uuid primary key default gen_random_uuid(),
  submission   uuid not null references submissions(id),
  assignment   uuid not null references assignments(id),
  student      uuid not null references students(id),
  attempt      int not null,
  body         text,
  files        jsonb not null default '[]',
  links        jsonb not null default '[]',
  note         text,
  submitted_at timestamptz not null,
  late         boolean not null default false,
  receipt      text
);
select _org_table('submission_versions');
select _legal_hold_guard_on('submission_versions');
create unique index submission_versions_one on submission_versions (org_id, submission, attempt);
create index on submission_versions (assignment, student);
revoke all on submission_versions from authenticated, anon;

create or replace function _work_state(p_assignment uuid, p_student uuid) returns text language sql stable security definer set search_path = public as $$
  select case when g.excused then 'excused'
              when s.redo and s.state <> 'submitted' then 'returned'
              -- turned in after it was graded or marked missing: waiting for the teacher again
              when s.state = 'submitted' and g.id is not null and s.submitted_at > g.graded_at then case when s.late then 'submitted_late' else 'submitted' end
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

drop function save_draft(uuid, text, jsonb);
create function save_draft(p_assignment uuid, p_body text default null, p_files jsonb default null, p_links jsonb default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id(); a assignments; f jsonb; l jsonb; n int;
begin
  select * into a from assignments where id = p_assignment;
  if a.status = 'closed' and _enrolled(a.class, me) then return jsonb_build_object('allowed', false, 'reason', 'This assignment is closed.'); end if;
  if not _work_open(a, me) then return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t open to you.'); end if;
  if p_files is not null then f := _work_files(p_files, a.id, me);
    if f is null then return jsonb_build_object('allowed', false, 'reason', 'A file didn''t finish uploading. Attach it again.'); end if; end if;
  if p_links is not null then l := _web_links(p_links);
    if l is null then return jsonb_build_object('allowed', false, 'reason', 'A link starts with https:// and has no spaces.'); end if; end if;
  if _work_state(a.id, me) in ('graded', 'excused') and not coalesce((select redo from submissions where assignment = a.id and student = me), false) then
    return jsonb_build_object('allowed', false, 'reason', 'Your teacher has already graded this. To fix it, ask your teacher to send it back.');
  end if;
  insert into submissions (assignment, student, body, files, links, note) values (a.id, me, p_body, coalesce(f, '[]'), coalesce(l, '[]'), nullif(trim(p_note), ''))
  on conflict (org_id, assignment, student) do update set body = coalesce(p_body, submissions.body), files = coalesce(f, submissions.files),
    links = coalesce(l, submissions.links), note = case when p_note is null then submissions.note else nullif(trim(p_note), '') end, updated_at = now()
    where submissions.state <> 'submitted';
  get diagnostics n = row_count;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'It is turned in. Take it back to change it.'); end if;
  return jsonb_build_object('allowed', true, 'saved_at', now());
end $$;

drop function submit_work(uuid, text, jsonb);
create function submit_work(p_assignment uuid, p_body text default null, p_files jsonb default null, p_links jsonb default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id(); a assignments; s submissions; due timestamptz; is_late boolean; fixing boolean; rc text; f jsonb; l jsonb;
begin
  select * into a from assignments where id = p_assignment;
  if a.status = 'closed' and _enrolled(a.class, me) then return jsonb_build_object('allowed', false, 'reason', 'This assignment is closed.'); end if;
  if not _work_open(a, me) then return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t open to you.'); end if;
  if p_files is not null then f := _work_files(p_files, a.id, me);
    if f is null then return jsonb_build_object('allowed', false, 'reason', 'A file didn''t finish uploading. Attach it again.'); end if; end if;
  if p_links is not null then l := _web_links(p_links);
    if l is null then return jsonb_build_object('allowed', false, 'reason', 'A link starts with https:// and has no spaces.'); end if; end if;
  select * into s from submissions where assignment = a.id and student = me for update;
  if s.state = 'submitted' then return jsonb_build_object('allowed', false, 'reason', 'It is already turned in. Take it back to change it.'); end if;
  if not coalesce(s.redo, false) and _work_state(a.id, me) in ('graded', 'excused') then
    return jsonb_build_object('allowed', false, 'reason', 'Your teacher has already graded this. To fix it, ask your teacher to send it back.');
  end if;
  due := _due_for(a.id, me);
  -- Fixing work the teacher sent back is as late as the first try was, unless the teacher set a new date
  fixing := coalesce(s.redo, false) and (due is null or due <= s.returned_at);
  is_late := case when fixing then s.late else due is not null and now() > due end;
  if is_late and not fixing and not a.late_allowed then
    return jsonb_build_object('allowed', false, 'reason', 'The due date has passed and this assignment doesn''t take late work. Talk to your teacher.');
  end if;
  if coalesce(trim(coalesce(p_body, s.body)), '') = '' and jsonb_array_length(coalesce(f, s.files, '[]')) = 0 and jsonb_array_length(coalesce(l, s.links, '[]')) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'Add your work, a file or a link before turning it in.');
  end if;
  insert into submissions (assignment, student, body, files, links, note) values (a.id, me, p_body, coalesce(f, '[]'), coalesce(l, '[]'), nullif(trim(p_note), ''))
  on conflict (org_id, assignment, student) do update set body = coalesce(p_body, submissions.body), files = coalesce(f, submissions.files),
    links = coalesce(l, submissions.links), note = case when p_note is null then submissions.note else nullif(trim(p_note), '') end
  returning * into s;
  rc := encode(sha256(convert_to(s.id::text || coalesce(s.body, '') || s.files::text || s.links::text || now()::text, 'UTF8')), 'hex');
  update submissions set state = 'submitted', submitted_at = now(), late = is_late, attempt = attempt + 1, receipt = rc, updated_at = now() where id = s.id returning * into s;
  insert into submission_versions (submission, assignment, student, attempt, body, files, links, note, submitted_at, late, receipt)
  values (s.id, a.id, me, s.attempt, s.body, s.files, s.links, s.note, s.submitted_at, s.late, s.receipt);
  perform _publish('learning.work.submitted', jsonb_build_object('assignment', a.id, 'student', me, 'late', is_late), null);
  return jsonb_build_object('allowed', true, 'submitted_at', s.submitted_at, 'late', is_late, 'receipt', left(rc, 12), 'attempt', s.attempt,
    'files', (select coalesce(jsonb_agg(x ->> 'name'), '[]') from jsonb_array_elements(s.files) x),
    'links', (select coalesce(jsonb_agg(x ->> 'label'), '[]') from jsonb_array_elements(s.links) x));
end $$;

-- Taken back before the teacher has looked. A grade given to an earlier try doesn't stop it.
create or replace function unsubmit_work(p_assignment uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id(); s submissions; a assignments;
begin
  select * into a from assignments where id = p_assignment;
  if a.kind <> 'work' then return jsonb_build_object('allowed', false, 'reason', 'A quiz that is turned in stays turned in.'); end if;
  select * into s from submissions where assignment = p_assignment and student = me for update;
  if s.id is null or s.state <> 'submitted' then
    return jsonb_build_object('allowed', false, 'reason', case when exists (select 1 from grades where assignment = p_assignment and student = me)
      then 'Your teacher has already graded this.' else 'Nothing to take back.' end);
  end if;
  if a.status = 'closed' then return jsonb_build_object('allowed', false, 'reason', 'This assignment is closed.'); end if;
  if exists (select 1 from grades where assignment = p_assignment and student = me and graded_at >= s.submitted_at) then
    return jsonb_build_object('allowed', false, 'reason', 'Your teacher has already graded this.');
  end if;
  update submissions set state = 'draft', updated_at = now() where id = s.id;
  return jsonb_build_object('allowed', true);
end $$;

-- Send it back to fix, with what to fix. Any grade already given stays until the new try is scored.
create or replace function return_work(p_assignment uuid, p_student uuid, p_note text, p_due_date date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; s submissions;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.work.return', 'Only the class''s teachers send its work back.', p_assignment::text); end if;
  select * into s from submissions where assignment = a.id and student = p_student for update;
  if s.id is null or s.attempt = 0 then return jsonb_build_object('allowed', false, 'reason', 'That student hasn''t turned this in yet.'); end if;
  if a.status = 'closed' then return jsonb_build_object('allowed', false, 'reason', 'This assignment is closed. Open it again first.'); end if;
  if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say what to fix.'); end if;
  if p_due_date < current_date then return jsonb_build_object('allowed', false, 'reason', 'The new due date has passed.'); end if;
  update submissions set state = 'returned', redo = true, returned_note = left(trim(p_note), 2000), returned_at = now(), returned_by = current_person_id(), updated_at = now() where id = s.id;
  if p_due_date is not null then
    insert into assignment_overrides (assignment, student, due_at, kind, set_by) values (a.id, p_student, _due_at(p_due_date), 'other', current_person_id())
    on conflict (org_id, assignment, student) do update set due_at = excluded.due_at, set_by = excluded.set_by, set_at = now();
  end if;
  perform _publish('learning.work.returned', jsonb_build_object('assignment', a.id, 'student', p_student), null);
  return jsonb_build_object('allowed', true, 'due_at', _due_for(a.id, p_student));
end $$;

-- ---------------------------------------------------------------- rubrics
-- A rubric is rows (what is looked at) with levels (how well), each worth points. An assignment keeps its own copy, so
-- changing the rubric later never changes work already scored with it.
create table rubrics (
  id         uuid primary key default gen_random_uuid(),
  owner      uuid not null references people(id),
  title      text not null check (length(trim(title)) between 1 and 200),
  criteria   jsonb not null,           -- [{id, title, about, standard, levels: [{points, label, about}]}], best level first
  shared     boolean not null default false,      -- every teacher in the district may use and copy it
  retired_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
select _org_table('rubrics');
select _legal_hold_guard_on('rubrics');
create index on rubrics (owner);
revoke all on rubrics from authenticated, anon;

alter table assignments add column if not exists rubric jsonb;
alter table assignments add column if not exists rubric_from uuid references rubrics(id);
alter table grades add column if not exists rubric jsonb not null default '{}';     -- {row id: {points, note}}

create or replace function _rubric_points(p_criteria jsonb) returns numeric language sql immutable set search_path = public as $$
  select coalesce(sum((select max((l ->> 'points')::numeric) from jsonb_array_elements(c -> 'levels') l)), 0) from jsonb_array_elements(coalesce(p_criteria, '[]')) c
$$;
-- Reads what a person typed into clean rows, or says what is wrong: {"criteria": [...]} or {"reason": "..."}
create or replace function _rubric_read(p_criteria jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb; l jsonb; rows jsonb := '[]'; levels jsonb; n int := 0; pts numeric; std uuid; rid text;
begin
  if jsonb_typeof(p_criteria) <> 'array' or jsonb_array_length(p_criteria) not between 1 and 20 then return jsonb_build_object('reason', 'A rubric has 1 to 20 rows.'); end if;
  for c in select * from jsonb_array_elements(p_criteria) loop
    n := n + 1; levels := '[]';
    if coalesce(trim(c ->> 'title'), '') = '' then return jsonb_build_object('reason', format('Name row %s.', n)); end if;
    if jsonb_typeof(c -> 'levels') is distinct from 'array' or jsonb_array_length(c -> 'levels') not between 2 and 10 then
      return jsonb_build_object('reason', format('"%s" needs 2 to 10 levels.', left(c ->> 'title', 60)));
    end if;
    for l in select * from jsonb_array_elements(c -> 'levels') loop
      if coalesce(l ->> 'points', '') !~ '^[0-9]{1,4}(\.[0-9]{1,2})?$' then return jsonb_build_object('reason', format('Each level of "%s" needs its points.', left(c ->> 'title', 60))); end if;
      pts := (l ->> 'points')::numeric;
      levels := levels || jsonb_build_object('points', pts, 'label', left(coalesce(nullif(trim(l ->> 'label'), ''), pts::text), 80), 'about', left(coalesce(trim(l ->> 'about'), ''), 600));
    end loop;
    select jsonb_agg(x order by (x ->> 'points')::numeric desc) into levels from jsonb_array_elements(levels) x;
    if (select count(distinct x ->> 'points') from jsonb_array_elements(levels) x) < jsonb_array_length(levels) then
      return jsonb_build_object('reason', format('Two levels of "%s" have the same points.', left(c ->> 'title', 60)));
    end if;
    std := null;
    if coalesce(c ->> 'standard', '') ~ '^[0-9a-f-]{36}$' then select id into std from standards where id = (c ->> 'standard')::uuid and active; end if;
    rid := case when coalesce(c ->> 'id', '') ~ '^r[0-9]{1,3}$' and not exists (select 1 from jsonb_array_elements(rows) r where r ->> 'id' = c ->> 'id') then c ->> 'id'
                else 'r' || (100 + n) end;
    rows := rows || jsonb_build_object('id', rid, 'title', left(trim(c ->> 'title'), 160), 'about', left(coalesce(trim(c ->> 'about'), ''), 600), 'standard', std, 'levels', levels);
  end loop;
  if _rubric_points(rows) <= 0 then return jsonb_build_object('reason', 'The best levels have to be worth something.'); end if;
  return jsonb_build_object('criteria', rows);
end $$;

create or replace function my_rubrics() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not has_capability(me, 'learning.class.teach') and not has_capability(me, 'learning.content.manage') then
    return jsonb_build_object('allowed', false, 'reason', 'Rubrics are for teachers and Curriculum and Instruction.');
  end if;
  return jsonb_build_object('allowed', true, 'rubrics', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'criteria', r.criteria,
      'points', _rubric_points(r.criteria), 'shared', r.shared, 'mine', r.owner = me, 'owner', p.full_name, 'updated_at', r.updated_at,
      'used', (select count(*) from assignments a where a.rubric_from = r.id)) order by (r.owner = me) desc, r.title), '[]')
    from rubrics r join people p on p.id = r.owner where r.retired_at is null and (r.owner = me or r.shared)));
end $$;

create or replace function save_rubric(p_title text, p_criteria jsonb, p_shared boolean default false, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); x jsonb; rid uuid;
begin
  if not has_capability(me, 'learning.class.teach') and not has_capability(me, 'learning.content.manage') then
    return refuse('learning.rubric.save', 'Rubrics are for teachers and Curriculum and Instruction.', p_title);
  end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the rubric.'); end if;
  x := _rubric_read(p_criteria);
  if x ? 'reason' then return jsonb_build_object('allowed', false, 'reason', x ->> 'reason'); end if;
  if p_id is null then
    insert into rubrics (owner, title, criteria, shared) values (me, left(trim(p_title), 200), x -> 'criteria', coalesce(p_shared, false)) returning id into rid;
  else
    update rubrics set title = left(trim(p_title), 200), criteria = x -> 'criteria', shared = coalesce(p_shared, false), updated_at = now()
     where id = p_id and owner = me and retired_at is null returning id into rid;
    if rid is null then return refuse('learning.rubric.save', 'Only the person who made a rubric changes it. Copy it to make your own.', p_id::text); end if;
  end if;
  return jsonb_build_object('allowed', true, 'id', rid);
end $$;

create or replace function retire_rubric(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  update rubrics set retired_at = now() where id = p_id and owner = current_person_id() and retired_at is null;
  if not found then return refuse('learning.rubric.retire', 'Only the person who made a rubric takes it off the list.', p_id::text); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- Put a rubric on an assignment, or take it off (null). Not once work has been scored with the one it has.
create or replace function set_assignment_rubric(p_assignment uuid, p_rubric uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; r rubrics;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.rubric.use', 'Only the class''s teachers change its assignments.', p_assignment::text); end if;
  if exists (select 1 from grades where assignment = a.id and rubric <> '{}') then
    return jsonb_build_object('allowed', false, 'reason', 'Work is already scored with this assignment''s rubric, so it stays.');
  end if;
  if p_rubric is null then update assignments set rubric = null, rubric_from = null where id = a.id; return jsonb_build_object('allowed', true); end if;
  select * into r from rubrics where id = p_rubric and retired_at is null and (owner = current_person_id() or shared);
  if r.id is null then return jsonb_build_object('allowed', false, 'reason', 'That rubric isn''t on your list.'); end if;
  update assignments set rubric = r.criteria, rubric_from = r.id, points = coalesce(points, _rubric_points(r.criteria)),
    standards = (select coalesce(array_agg(distinct s), '{}') from unnest(standards || array(select (c ->> 'standard')::uuid from jsonb_array_elements(r.criteria) c where c ->> 'standard' is not null)) s)
   where id = a.id;
  return jsonb_build_object('allowed', true, 'points', _rubric_points(r.criteria));
end $$;

-- ---------------------------------------------------------------- comments on the work
-- A comment on the whole piece, or on a spot in one file: the page (1 for a photo) and how far across and down.
-- The teacher's only. A comment taken down is kept.
create table work_comments (
  id         uuid primary key default gen_random_uuid(),
  assignment uuid not null references assignments(id),
  student    uuid not null references students(id),
  file       uuid references learning_files(id),
  page       int check (page between 1 and 2000),
  x          numeric(6,4) check (x between 0 and 1),
  y          numeric(6,4) check (y between 0 and 1),
  body       text not null check (length(trim(body)) between 1 and 4000),
  person     uuid not null references people(id),
  created_at timestamptz not null default now(),
  removed_at timestamptz
);
select _org_table('work_comments');
select _legal_hold_guard_on('work_comments');
create index on work_comments (assignment, student);
revoke all on work_comments from authenticated, anon;

-- What a teacher writes often, one tap away
create table saved_comments (
  id         uuid primary key default gen_random_uuid(),
  person     uuid not null references people(id),
  body       text not null check (length(trim(body)) between 1 and 1000),
  created_at timestamptz not null default now()
);
select _org_table('saved_comments');
select _legal_hold_guard_on('saved_comments');
create unique index saved_comments_one on saved_comments (org_id, person, md5(body));
revoke all on saved_comments from authenticated, anon;

create or replace function add_work_comment(p_assignment uuid, p_student uuid, p_body text, p_file uuid default null, p_page int default null,
  p_x numeric default null, p_y numeric default null, p_keep boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; cid uuid; me uuid := current_person_id();
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.comment.add', 'Only the class''s teachers comment on its work.', p_assignment::text); end if;
  if not exists (select 1 from class_enrollments where class = a.class and student = p_student) then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.'); end if;
  if coalesce(trim(p_body), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Write the comment.'); end if;
  if length(trim(p_body)) > 4000 then return jsonb_build_object('allowed', false, 'reason', 'That is longer than a comment can be. Use the feedback box or a file.'); end if;
  if p_file is not null and not exists (select 1 from learning_files where id = p_file and assignment = a.id and student = p_student) then
    return jsonb_build_object('allowed', false, 'reason', 'That file isn''t part of this student''s work.');
  end if;
  insert into work_comments (assignment, student, file, page, x, y, body, person)
  values (a.id, p_student, p_file, case when p_file is not null then greatest(1, least(coalesce(p_page, 1), 2000)) end,
          case when p_file is not null then least(greatest(p_x, 0), 1) end, case when p_file is not null then least(greatest(p_y, 0), 1) end, trim(p_body), me) returning id into cid;
  if p_keep and length(trim(p_body)) <= 1000 then insert into saved_comments (person, body) values (me, trim(p_body)) on conflict do nothing; end if;
  return jsonb_build_object('allowed', true, 'id', cid);
end $$;
create or replace function remove_work_comment(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c work_comments; cls uuid;
begin
  select * into c from work_comments where id = p_id;
  select class into cls from assignments where id = c.assignment;
  if c.id is null or not _teaches(cls) then return refuse('learning.comment.remove', 'Only the class''s teachers take a comment down.', p_id::text); end if;
  update work_comments set removed_at = coalesce(removed_at, now()) where id = c.id;
  return jsonb_build_object('allowed', true);
end $$;
create or replace function forget_saved_comment(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  delete from saved_comments where id = p_id and person = current_person_id();
  return jsonb_build_object('allowed', true);
exception when sqlstate 'P0001' then
  return refuse('learning.comment.forget', sqlerrm, p_id::text);
end $$;

-- ---------------------------------------------------------------- grading, with a rubric if there is one
drop function grade_work(uuid, uuid, numeric, text, jsonb, boolean, boolean);
create function grade_work(p_assignment uuid, p_student uuid, p_score numeric default null, p_feedback text default null,
  p_levels jsonb default '{}', p_excused boolean default false, p_missing boolean default false, p_rubric jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; maxl int := coalesce((select (value #>> '{}')::int from settings where key = 'lms_mastery_levels'), 4); k text; v text; rel timestamptz;
        c jsonb; marks jsonb := '{}'; m jsonb; got numeric := 0; scored int := 0; best numeric; levels jsonb := coalesce(p_levels, '{}'); score_ numeric := p_score;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.grade.save', 'Only the class''s teachers grade its work.', p_assignment::text); end if;
  if not exists (select 1 from class_enrollments where class = a.class and student = p_student) then
    return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.');
  end if;
  if p_rubric is not null and p_rubric <> '{}' and not coalesce(p_missing, false) and not coalesce(p_excused, false) then
    if a.rubric is null then return jsonb_build_object('allowed', false, 'reason', 'This assignment has no rubric.'); end if;
    for c in select * from jsonb_array_elements(a.rubric) loop
      m := p_rubric -> (c ->> 'id');
      continue when m is null or m ->> 'points' is null;
      select l into m from jsonb_array_elements(c -> 'levels') l where (l ->> 'points')::numeric = (p_rubric -> (c ->> 'id') ->> 'points')::numeric;
      if m is null then return jsonb_build_object('allowed', false, 'reason', format('Choose one of the levels of "%s".', c ->> 'title')); end if;
      best := (select max((l ->> 'points')::numeric) from jsonb_array_elements(c -> 'levels') l);
      marks := marks || jsonb_build_object(c ->> 'id', jsonb_strip_nulls(jsonb_build_object('points', (m ->> 'points')::numeric, 'note', left(nullif(trim(p_rubric -> (c ->> 'id') ->> 'note'), ''), 600))));
      got := got + (m ->> 'points')::numeric; scored := scored + 1;
      -- A row tied to a TEKS is evidence on it, unless the teacher set the level by hand
      if c ->> 'standard' is not null and (c ->> 'standard')::uuid = any (a.standards) and not levels ? (c ->> 'standard') and best > 0 then
        levels := levels || jsonb_build_object(c ->> 'standard', greatest(1, round((m ->> 'points')::numeric / best * maxl)));
      end if;
    end loop;
    if score_ is null and a.points is not null then
      if scored < jsonb_array_length(a.rubric) then return jsonb_build_object('allowed', false, 'reason', 'Choose a level on every row, or type the score.'); end if;
      score_ := round(got / _rubric_points(a.rubric) * a.points, 2);
    end if;
  end if;
  if coalesce(p_missing, false) and (score_ is not null or coalesce(p_excused, false)) then
    return jsonb_build_object('allowed', false, 'reason', 'Work is missing, scored or excused: choose one.');
  end if;
  if score_ is not null and (score_ < 0 or (a.points is not null and score_ > a.points * 2)) then
    return jsonb_build_object('allowed', false, 'reason', format('Enter a score from 0 to %s.', a.points));
  end if;
  if score_ is not null and a.points is null then return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t scored. Give feedback or mastery levels.'); end if;
  for k, v in select key, value #>> '{}' from jsonb_each(levels) loop
    if not (k::uuid = any (a.standards)) then return jsonb_build_object('allowed', false, 'reason', 'Mastery levels go only on the assignment''s TEKS.'); end if;
    if v::numeric < 1 or v::numeric > maxl then return jsonb_build_object('allowed', false, 'reason', format('Mastery levels run from 1 to %s.', maxl)); end if;
  end loop;
  rel := case when (select value #>> '{}' from settings where key = 'lms_grade_release') = 'manual' then a.grades_released_at else now() end;
  insert into grades (assignment, student, score, excused, missing, feedback, standard_levels, rubric, graded_by, graded_at, released_at)
  values (p_assignment, p_student, score_, coalesce(p_excused, false), coalesce(p_missing, false), nullif(trim(p_feedback), ''), levels, marks,
          current_person_id(), now(), rel)
  on conflict (org_id, assignment, student) do update set score = excluded.score, excused = excluded.excused, missing = excluded.missing,
    feedback = excluded.feedback, standard_levels = excluded.standard_levels, rubric = excluded.rubric, graded_by = excluded.graded_by, graded_at = now(),
    released_at = coalesce(grades.released_at, excluded.released_at);
  update submissions set state = case when state = 'submitted' then 'returned' else state end, redo = false, updated_at = now()
   where assignment = p_assignment and student = p_student and (state = 'submitted' or redo);
  perform _publish('learning.grade.entered', jsonb_build_object('assignment', p_assignment, 'student', p_student, 'released', rel is not null), null);
  return jsonb_build_object('allowed', true, 'released', rel is not null, 'score', score_);
end $$;

-- A column of scores at once. Feedback, mastery and rubric marks already given stay; a blank is left alone.
create or replace function enter_scores(p_assignment uuid, p_rows jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb; g grades; x jsonb; n int := 0; bad jsonb := '[]'; sid uuid;
begin
  if not exists (select 1 from assignments a where a.id = p_assignment and _teaches(a.class)) then
    return refuse('learning.grade.save', 'Only the class''s teachers grade its work.', p_assignment::text);
  end if;
  if jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 500 then return jsonb_build_object('allowed', false, 'reason', 'Enter up to 500 scores at a time.'); end if;
  for r in select * from jsonb_array_elements(p_rows) loop
    continue when coalesce(r ->> 'score', '') = '';
    sid := (r ->> 'student')::uuid;
    if r ->> 'score' !~ '^[0-9]{1,6}(\.[0-9]{1,2})?$' then
      bad := bad || jsonb_build_object('student', sid, 'reason', 'Not a number.'); continue;
    end if;
    g := null; select * into g from grades where assignment = p_assignment and student = sid;
    x := grade_work(p_assignment, sid, (r ->> 'score')::numeric, g.feedback, coalesce(g.standard_levels, '{}'), false, false, null);
    if (x ->> 'allowed')::boolean then
      if g.rubric <> '{}' then update grades set rubric = g.rubric where id = g.id; end if;
      n := n + 1;
    else bad := bad || jsonb_build_object('student', sid, 'reason', x ->> 'reason'); end if;
  end loop;
  return jsonb_build_object('allowed', true, 'saved', n, 'problems', bad);
end $$;

-- Everything the teacher's classes are waiting on, oldest first
create or replace function my_grading_queue() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); mine uuid[];
begin
  if not has_capability(me, 'learning.class.teach') then return jsonb_build_object('allowed', false, 'reason', 'Grading is for the teachers of a class.'); end if;
  mine := array(select c.id from classes c where c.status = 'active' and _teaches(c.id, me));
  return jsonb_build_object('allowed', true, 'window_days', _grading_window(), 'work', (select coalesce(jsonb_agg(j order by waiting desc nulls last, due desc nulls last), '[]') from (
    select a.due_at due, x.oldest waiting, jsonb_build_object('id', a.id, 'kind', a.kind, 'title', a.title, 'class', a.class, 'class_name', c.name, 'due_at', a.due_at, 'points', a.points,
        'submission_type', a.submission_type, 'rubric', a.rubric is not null, 'waiting', x.n, 'oldest_days', x.oldest, 'overdue', x.late, 'students', y.all_, 'graded', y.graded, 'turned_in', y.turned) j
      from assignments a join classes c on c.id = a.class
      cross join lateral (select count(*) filter (where b.state in ('submitted', 'submitted_late')) n, max(b.days_waiting) filter (where b.state in ('submitted', 'submitted_late')) oldest, coalesce(bool_or(b.overdue), false) late
                            from _grading_backlog(array[a.class]) b where b.assignment = a.id) x
      cross join lateral (select count(*) all_, count(*) filter (where g.score is not null or g.excused or g.feedback is not null) graded, count(*) filter (where s.attempt > 0) turned
                            from class_enrollments e left join grades g on g.assignment = a.id and g.student = e.student left join submissions s on s.assignment = a.id and s.student = e.student
                           where e.class = a.class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)) y
     where a.class = any (mine) and a.status <> 'draft' and (x.n > 0 or a.due_at is null or a.due_at > now() - interval '45 days')) q));
end $$;

-- ---------------------------------------------------------------- reading one piece of work
create or replace function _work_detail(p_assignment uuid, p_student uuid, p_viewer text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'viewer', p_viewer,
    'assignment', jsonb_build_object('id', a.id, 'class', a.class, 'class_name', c.name, 'kind', a.kind, 'title', a.title, 'instructions', a.instructions, 'links', a.links, 'files', a.files, 'points', a.points,
      'due_at', _due_for(a.id, p_student), 'submission_type', a.submission_type, 'status', a.status, 'late_allowed', a.late_allowed, 'rubric', a.rubric,
      'teks', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'code', t.code, 'statement', t.statement) order by t.code), '[]') from standards t where t.id = any (a.standards))),
    'student', jsonb_build_object('id', st.id, 'name', case when p_viewer in ('teacher', 'campus') then st.last_name || ', ' || st.first_name else st.first_name end),
    'state', case when not see.grade and _work_state(a.id, p_student) = 'graded'
                  then case when s.late then 'submitted_late' when a.submission_type = 'online' then 'submitted' else 'not_graded' end else _work_state(a.id, p_student) end,
    'work', case when s.id is not null then jsonb_build_object('body', s.body, 'files', s.files, 'links', s.links, 'note', s.note, 'attempt', s.attempt, 'state', s.state,
      'submitted_at', s.submitted_at, 'late', s.late, 'receipt', left(s.receipt, 12), 'returned_note', case when s.redo then s.returned_note end, 'returned_at', s.returned_at) end,
    'history', (select coalesce(jsonb_agg(jsonb_build_object('attempt', v.attempt, 'body', v.body, 'files', v.files, 'links', v.links, 'note', v.note, 'submitted_at', v.submitted_at,
      'late', v.late, 'receipt', left(v.receipt, 12)) order by v.attempt desc), '[]') from submission_versions v where v.assignment = a.id and v.student = p_student),
    'grade', case when see.grade and g.id is not null then jsonb_build_object('score', g.score, 'excused', g.excused, 'missing', g.missing, 'feedback', g.feedback,
      'levels', g.standard_levels, 'rubric', g.rubric, 'graded_at', g.graded_at, 'released', _grade_released(a.id, p_student)) end,
    'comments', case when see.comments then (select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'file', w.file, 'page', w.page, 'x', w.x, 'y', w.y, 'body', w.body,
      'by', p.full_name, 'at', w.created_at) order by w.created_at), '[]') from work_comments w join people p on p.id = w.person
      where w.assignment = a.id and w.student = p_student and w.removed_at is null) else '[]'::jsonb end,
    'can_turn_in', p_viewer = 'student' and _work_open(a, p_student) and coalesce(s.state, 'draft') <> 'submitted'
                   and (coalesce(s.redo, false) or _work_state(a.id, p_student) not in ('graded', 'excused')),
    'can_take_back', p_viewer = 'student' and s.state = 'submitted' and a.status <> 'closed' and _work_state(a.id, p_student) in ('submitted', 'submitted_late'))
    from assignments a join classes c on c.id = a.class join students st on st.id = p_student
    left join submissions s on s.assignment = a.id and s.student = p_student
    left join grades g on g.assignment = a.id and g.student = p_student
    cross join lateral (select p_viewer in ('teacher', 'campus') or _grade_released(a.id, p_student) as grade,
                               p_viewer in ('teacher', 'campus') or _grade_released(a.id, p_student) or coalesce(s.redo, false) as comments) see
   where a.id = p_assignment
$$;

create or replace function my_work_detail(p_assignment uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_student_id(); a assignments;
begin
  select * into a from assignments where id = p_assignment;
  if me is null or a.id is null or not _visible(a) or not _enrolled(a.class, me) then
    return jsonb_build_object('allowed', false, 'reason', 'This assignment isn''t open to you.');
  end if;
  return _work_detail(a.id, me, 'student') || jsonb_build_object('file_mb', _file_most() / 1048576, 'kinds', to_jsonb(_file_kinds()));
end $$;

create or replace function family_work_detail(p_student uuid, p_assignment uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v jsonb := portal_view(p_student, 'grades'); a assignments;
begin
  if not (v ->> 'allowed')::boolean then return v; end if;
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _visible(a) or not exists (select 1 from class_enrollments where class = a.class and student = p_student) then
    return jsonb_build_object('allowed', false, 'reason', 'That work isn''t here.');
  end if;
  return _work_detail(a.id, p_student, 'family');
end $$;

-- The grading screen: everyone in the class and where their work stands
create or replace function grading_desk(p_assignment uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; viewer text; me uuid := current_person_id();
begin
  select * into a from assignments where id = p_assignment;
  viewer := case when a.id is null then null when _teaches(a.class) then 'teacher' when _campus_learning(a.class, 'learning.campus.view') then 'campus' end;
  if viewer is null then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers and its campus leaders see this work.'); end if;
  if viewer = 'campus' then
    if not record_notice_pass('student') then return jsonb_build_object('allowed', false, 'reason', 'Open the student records notice first.'); end if;
    perform write_audit('learning.work.view', 'Allowed', format('assignment %s (campus walkthrough)', a.id));
  end if;
  return jsonb_build_object('allowed', true, 'viewer', viewer, 'window_days', _grading_window(),
    'levels', coalesce((select (value #>> '{}')::int from settings where key = 'lms_mastery_levels'), 4),
    'release', coalesce((select value #>> '{}' from settings where key = 'lms_grade_release'), 'on_grade'),
    'assignment', jsonb_build_object('id', a.id, 'class', a.class, 'class_name', (select name from classes where id = a.class), 'kind', a.kind, 'title', a.title, 'points', a.points, 'due_at', a.due_at,
      'status', a.status, 'submission_type', a.submission_type, 'rubric', a.rubric, 'instructions', a.instructions, 'links', a.links, 'files', a.files, 'released', a.grades_released_at is not null,
      'teks', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'code', t.code, 'statement', t.statement) order by t.code), '[]') from standards t where t.id = any (a.standards))),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', st.id, 'name', st.last_name || ', ' || st.first_name, 'state', w.state,
        'late', coalesce(s.late, false), 'attempt', coalesce(s.attempt, 0), 'submitted_at', s.submitted_at, 'score', g.score, 'excused', coalesce(g.excused, false),
        'files', jsonb_array_length(coalesce(s.files, '[]')), 'waiting', case when w.state in ('submitted', 'submitted_late', 'not_graded')
          then greatest(0, current_date - _grading_due(a.id, st.id)::date) end) order by st.last_name, st.first_name), '[]')
      from class_enrollments e join students st on st.id = e.student
      left join submissions s on s.assignment = a.id and s.student = st.id
      left join grades g on g.assignment = a.id and g.student = st.id
      cross join lateral (select _work_state(a.id, st.id) as state) w
     where e.class = a.class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)),
    'saved_comments', case when viewer = 'teacher' then (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'body', k.body) order by k.created_at desc), '[]')
      from saved_comments k where k.person = me) else '[]'::jsonb end);
end $$;

create or replace function student_work(p_assignment uuid, p_student uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; viewer text;
begin
  select * into a from assignments where id = p_assignment;
  viewer := case when a.id is null then null when _teaches(a.class) then 'teacher' when _campus_learning(a.class, 'learning.campus.view') then 'campus' end;
  if viewer is null or not exists (select 1 from class_enrollments where class = a.class and student = p_student) then
    return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers and its campus leaders see this work.');
  end if;
  if viewer = 'campus' then
    if not record_notice_pass('student') then return jsonb_build_object('allowed', false, 'reason', 'Open the student records notice first.'); end if;
    perform write_audit('learning.work.view', 'Allowed', format('assignment %s student %s (campus walkthrough)', a.id, p_student));
  end if;
  return _work_detail(a.id, p_student, viewer);
end $$;
-- A new try after a grade is waiting too
do $$
declare def text := pg_get_functiondef('my_classes()'::regprocedure); a text := 'not exists (select 1 from grades g where g.assignment = a.id and g.student = sb.student)';
begin
  if position(a in def) = 0 then raise exception '0400: my_classes is not the function this migration expects'; end if;
  execute replace(def, a, 'not exists (select 1 from grades g where g.assignment = a.id and g.student = sb.student and g.graded_at >= sb.submitted_at)');
end $$;
select _mark_reading('grading_desk(uuid)'), _mark_reading('student_work(uuid,uuid)');

revoke all on function _file_most(), _file_kinds(), _file_json(learning_files), _portal_may(uuid, text), _work_open(assignments, uuid), _work_files(jsonb, uuid, uuid),
  _class_files(jsonb, uuid), _web_links(jsonb), _rubric_points(jsonb), _rubric_read(jsonb), _work_detail(uuid, uuid, text),
  _class_file_shown(learning_files, uuid, boolean), _assignment_changed() from public, anon, authenticated;
select _hand_functions_to_app();
