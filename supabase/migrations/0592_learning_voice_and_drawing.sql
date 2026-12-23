-- A teacher's voice, and a teacher's pen (2026-12-23).
-- Work order: docs/work-orders/2026-12-23-everyday-grading.md
--
-- 1. A comment can carry a recording of up to three minutes. It is kept in the class's private store, in a folder no student
--    can write to. The student and the family can open it only when they can read the comment. A line of words always goes
--    with it, for a person who can't listen. Nothing is sent to an outside service, and no words are made from the sound.
-- 2. A teacher can draw and highlight on a page of what was turned in. The student's file is never changed: the strokes are
--    kept beside it, by file and page, and are shown over it to whoever may read the comments.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'everyday grading: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

alter table learning_files add column voice boolean not null default false;      -- a teacher's recording about a student's work
alter table work_comments add column audio uuid references learning_files(id), add column seconds int check (seconds between 1 and 180);

create or replace function _voice_most() returns bigint language sql immutable set search_path = public as $$ select 8 * 1048576::bigint $$;
-- A student and a family hear and read what the teacher said once the grade is out, or the work was sent back
create or replace function _comments_shown(p_assignment uuid, p_student uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _grade_released(p_assignment, p_student) or coalesce((select redo from submissions where assignment = p_assignment and student = p_student), false)
$$;

-- district/class/work/assignment/student/hash.ext, district/class/voice/assignment/student/hash.ext or district/class/shared/hash.ext
create or replace function learning_file_access(p_name text, p_write boolean) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare p text[] := string_to_array(coalesce(p_name, ''), '/'); n int := array_length(string_to_array(coalesce(p_name, ''), '/'), 1); uid text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
        cls uuid; a assignments; f learning_files;
begin
  if n is null or n not in (4, 6) or p[1] is distinct from current_org()::text
     or p[n] !~ ('^[0-9a-f]{64}\.(' || array_to_string(_file_kinds(), '|') || ')$')
     or p[2] !~ uid or not (case n when 4 then p[3] = 'shared' else p[3] in ('work', 'voice') end) then return false; end if;
  cls := p[2]::uuid;
  if p_write then
    if n = 4 then return _teaches(cls); end if;
    if p[4] !~ uid or p[5] !~ uid then return false; end if;
    select * into a from assignments where id = p[4]::uuid and class = cls;
    if p[3] = 'voice' then
      return a.id is not null and p[6] ~ '\.(m4a|wav|mp3)$' and _teaches(cls) and exists (select 1 from class_enrollments where class = cls and student = p[5]::uuid);
    end if;
    if p[5] is distinct from current_student_id()::text then return false; end if;
    return _work_open(a, current_student_id());
  end if;
  -- Stored but not recorded yet: only the person who may put it there (add_learning_file looks for it)
  if not exists (select 1 from learning_files where path = p_name) then return learning_file_access(p_name, true); end if;
  for f in select * from learning_files where path = p_name loop
    if _teaches(f.class) or (_campus_learning(f.class, 'learning.campus.view') and record_notice_pass('student')) then return true; end if;
    if f.voice and not (_comments_shown(f.assignment, f.student) and exists (select 1 from work_comments w where w.audio = f.id and w.removed_at is null)) then return false; end if;
    if f.student is not null then return coalesce(f.student = current_student_id(), false) or _portal_may(f.student, 'grades'); end if;
    if _enrolled(f.class, current_student_id()) and _class_file_shown(f, current_student_id(), false) then return true; end if;
    if current_guardian_id() is not null
       and exists (select 1 from class_enrollments e where e.class = f.class and (e.ends_on is null or e.ends_on >= current_date)
                      and _portal_may(e.student, 'grades') and _class_file_shown(f, e.student, true)) then return true; end if;
  end loop;
  return false;
end $$;
select pg_temp.swap('add_learning_file(text,text,bigint)', '(class, assignment, student, added_by, name, ext, path, sha256, bytes)', '(class, assignment, student, added_by, name, ext, path, sha256, bytes, voice)');
select pg_temp.swap('add_learning_file(text,text,bigint)', 'case when n = 4 then current_person_id() end,', $x$case when n = 4 or p[3] = 'voice' then current_person_id() end,$x$);
select pg_temp.swap('add_learning_file(text,text,bigint)', $x$split_part(p[n], '.', 1), p_bytes)$x$, $x$split_part(p[n], '.', 1), p_bytes, p[3] = 'voice')$x$);
-- A teacher's recording is never part of what a student turns in
select pg_temp.swap('_work_files(jsonb,uuid,uuid)', 'k.student = p_student' || E'\n', 'k.student = p_student and not k.voice' || E'\n');
select pg_temp.swap('learning_file_path(text,text,bigint,uuid,uuid)', 'where assignment = a.id and student = me) >= 60', 'where assignment = a.id and student = me and not voice) >= 60');

-- Where a recording goes. The server names the place, as for any other file.
create or replace function voice_comment_path(p_assignment uuid, p_student uuid, p_ext text, p_sha256 text, p_bytes bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare a assignments; at text;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers comment on its work.'); end if;
  if coalesce(p_bytes, 0) not between 1 and _voice_most() then return jsonb_build_object('allowed', false, 'reason', 'That recording is empty or too long. Keep it under three minutes.'); end if;
  at := concat_ws('/', current_org(), a.class, 'voice', a.id, p_student, lower(coalesce(p_sha256, '')) || '.' || lower(coalesce(p_ext, '')));
  if not learning_file_access(at, true) then return jsonb_build_object('allowed', false, 'reason', 'That recording can''t be added here.'); end if;
  return jsonb_build_object('allowed', true, 'bucket', 'learning-files', 'path', at);
end $$;

-- The recording, once stored, and the words that go with it, as one comment
create or replace function add_voice_comment(p_assignment uuid, p_student uuid, p_path text, p_bytes bigint, p_seconds int, p_body text, p_file uuid default null, p_page int default null, p_x numeric default null, p_y numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; r jsonb; f learning_files;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.comment.add', 'Only the class''s teachers comment on its work.', p_assignment::text); end if;
  if coalesce(trim(p_body), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Write the main point in a line, for anyone who can''t listen.'); end if;
  if coalesce(p_seconds, 0) not between 1 and 180 then return jsonb_build_object('allowed', false, 'reason', 'Record between one second and three minutes.'); end if;
  if coalesce(p_bytes, 0) > _voice_most() or coalesce(p_path, '') not like concat_ws('/', current_org(), a.class, 'voice', a.id, p_student, '%') then
    return jsonb_build_object('allowed', false, 'reason', 'That recording can''t be added here.');
  end if;
  r := add_learning_file(p_path, 'Voice comment.' || split_part(p_path, '.', 2), p_bytes);
  if not (r ->> 'allowed')::boolean then return r; end if;
  select * into f from learning_files where id = (r -> 'file' ->> 'id')::uuid;
  r := add_work_comment(a.id, p_student, p_body, p_file, p_page, p_x, p_y, false);
  if not (r ->> 'allowed')::boolean then return r; end if;
  update work_comments set audio = f.id, seconds = p_seconds where id = (r ->> 'id')::uuid;
  return r;
end $$;

-- ===========================================================================
-- Drawing on a page
-- ===========================================================================
create table work_marks (
  id         uuid primary key default gen_random_uuid(),
  assignment uuid not null references assignments(id),
  student    uuid not null references students(id),
  file       uuid not null references learning_files(id),
  page       int not null check (page between 1 and 2000),
  -- [{t: pen or light, c: a color's name, w: width, p: [x, y, x, y, ...]}]. Every number is a part of the page, 0 to 1, so it
  -- lands in the same place on a phone and on a wall screen. w is a part of the page's width.
  strokes    jsonb not null check (jsonb_typeof(strokes) = 'array'),
  person     uuid not null references people(id),
  updated_at timestamptz not null default now()
);
select _org_table('work_marks');
create unique index work_marks_one on work_marks (org_id, file, page);
create index on work_marks (assignment, student);
select _legal_hold_guard_on('work_marks');
revoke all on work_marks from authenticated, anon;

-- The strokes, checked and with nothing in them but what a stroke has. Null when one can't be read.
create or replace function _strokes(p jsonb) returns jsonb language plpgsql immutable set search_path = public as $$
declare s jsonb; out_ jsonb := '[]'; n int; w numeric;
begin
  if jsonb_typeof(p) is distinct from 'array' or jsonb_array_length(p) > 500 or length(p::text) > 600000 then return null; end if;
  for s in select x from jsonb_array_elements(p) x loop
    if jsonb_typeof(s) is distinct from 'object' or coalesce(s ->> 't', '') not in ('pen', 'light') or coalesce(s ->> 'c', '') not in ('red', 'blue', 'green', 'black', 'yellow', 'pink')
       or jsonb_typeof(s -> 'w') is distinct from 'number' or jsonb_typeof(s -> 'p') is distinct from 'array' then return null; end if;
    n := jsonb_array_length(s -> 'p'); w := (s ->> 'w')::numeric;
    if n < 2 or n % 2 = 1 or n > 6000 or w not between 0.001 and 0.06 then return null; end if;
    if exists (select 1 from jsonb_array_elements(s -> 'p') v where jsonb_typeof(v) <> 'number') then return null; end if;
    if exists (select 1 from jsonb_array_elements_text(s -> 'p') v where v::numeric not between 0 and 1) then return null; end if;
    out_ := out_ || jsonb_build_array(jsonb_build_object('t', s -> 't', 'c', s -> 'c', 'w', round(w, 5), 'p', (select jsonb_agg(round(v::numeric, 4) order by o) from jsonb_array_elements_text(s -> 'p') with ordinality z(v, o))));
  end loop;
  return out_;
end $$;

-- What is drawn on one page, all of it each time. No strokes: the page is clean again.
create or replace function save_work_marks(p_assignment uuid, p_student uuid, p_file uuid, p_page int, p_strokes jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; s jsonb := _strokes(p_strokes);
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.marks.save', 'Only the class''s teachers draw on its work.', p_assignment::text); end if;
  if not exists (select 1 from learning_files where id = p_file and assignment = a.id and student = p_student and not voice) then
    return jsonb_build_object('allowed', false, 'reason', 'That file isn''t part of this student''s work.');
  end if;
  if s is null or coalesce(p_page, 0) not between 1 and 2000 then return jsonb_build_object('allowed', false, 'reason', 'That is more than one page can hold. Clear some of it and try again.'); end if;
  if s = '[]' then delete from work_marks where file = p_file and page = p_page;
  else
    insert into work_marks (assignment, student, file, page, strokes, person) values (a.id, p_student, p_file, p_page, s, current_person_id())
    on conflict (org_id, file, page) do update set strokes = excluded.strokes, person = excluded.person, updated_at = now();
  end if;
  return jsonb_build_object('allowed', true, 'strokes', jsonb_array_length(s));
end $$;

-- ===========================================================================
-- Where both show
-- ===========================================================================
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$'x', w.x, 'y', w.y, 'body', w.body,$x$, $x$'x', w.x, 'y', w.y, 'body', w.body, 'seconds', w.seconds,
      'audio', (select _file_json(f) from learning_files f where f.id = w.audio),$x$);
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$    'can_turn_in',$x$, $x$    'marks', case when see.comments then (select coalesce(jsonb_agg(jsonb_build_object('file', m.file, 'page', m.page, 'strokes', m.strokes) order by m.file, m.page), '[]')
      from work_marks m where m.assignment = a.id and m.student = p_student) else '[]'::jsonb end,
    'can_turn_in',$x$);
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$or _grade_released(a.id, p_student) or coalesce(s.redo, false) as comments$x$, $x$or _comments_shown(a.id, p_student) as comments$x$);

revoke all on function _voice_most(), _comments_shown(uuid, uuid), _strokes(jsonb) from public, anon, authenticated;
revoke all on function learning_file_access(text, boolean), voice_comment_path(uuid, uuid, text, text, bigint), add_voice_comment(uuid, uuid, text, bigint, int, text, uuid, int, numeric, numeric), save_work_marks(uuid, uuid, uuid, int, jsonb) from public, anon;
grant execute on function learning_file_access(text, boolean), voice_comment_path(uuid, uuid, text, text, bigint), add_voice_comment(uuid, uuid, text, bigint, int, text, uuid, int, numeric, numeric), save_work_marks(uuid, uuid, uuid, int, jsonb) to authenticated;
-- The demo's one recording: a computer's voice reading made-up words (0548 lists every made-up paper by its fingerprint)
insert into made_up_files (sha256, file) values
  ('78d8abe0bfbfc39a44aa3567b5831e247bcc4962e08557d3e1f5ae89c13ea1f2', 'class-voice-comment.wav')
on conflict do nothing;

select _hand_functions_to_app();
