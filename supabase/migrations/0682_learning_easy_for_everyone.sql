-- What a teacher makes, easier for everyone to read, hear and watch (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-accessible-and-spanish.md
--
-- 1. The words for a picture, a recording, a video or a PDF are kept with the file, and students and families get them wherever the
--    file is. A picture can be marked as decoration.
-- 2. A check finds what a machine can really tell: a file with no words, a link called "here", a skipped heading, long runs of
--    capitals. It is advice beside Save. It never stops a teacher, and it never says a page "passes".
-- 3. One page lists what is left in a class. A campus leader and the curriculum office see counts by campus, and no names.
-- 4. A quiz can turn reading aloud off, when it tests reading. A student the teacher gave it to always has it.
-- Our class pages have no tables, so there is no check for one here.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'easy for everyone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ===========================================================================
-- 1. Words kept with a file
-- ===========================================================================
alter table learning_files
  add column words      text check (length(trim(words)) between 1 and 8000),   -- what a picture shows, or what is said in a recording
  add column decorative boolean not null default false,                        -- a picture that adds nothing to say
  add column has_text   boolean;                                               -- a PDF: true when its words can be read; null when nobody has looked
comment on column learning_files.has_text is 'Set by the website or the phone, which open the PDF and look for words. Null: not looked at.';

-- The files as they are kept on a page, with today's words beside each
create function _with_words(p_files jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if p_files is null or jsonb_typeof(p_files) <> 'array' or jsonb_array_length(p_files) = 0 then return p_files; end if;
  return (select jsonb_agg(x.f || coalesce(jsonb_strip_nulls(jsonb_build_object('words', l.words, 'decorative', case when l.decorative then true end, 'no_text', case when l.has_text = false then true end)), '{}') order by x.o)
            from jsonb_array_elements(p_files) with ordinality x(f, o) left join learning_files l on l.id::text = x.f ->> 'id');
end $$;

select pg_temp.swap('_updates_json(uuid,integer)', $x$'files', u.files,$x$, $x$'files', _with_words(u.files),$x$);
select pg_temp.swap('_item_json(class_items,text,uuid)', $x$then i.files else$x$, $x$then _with_words(i.files) else$x$);
select pg_temp.swap('_item_json(class_items,text,uuid)', $x$then a.files else$x$, $x$then _with_words(a.files) else$x$);
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$'files', a.files,$x$, $x$'files', _with_words(a.files),$x$);
create function _question_words(q jsonb) returns jsonb language sql stable set search_path = public as $$
  select case when jsonb_typeof(q -> 'files') = 'array' and q -> 'files' <> '[]'::jsonb then q || jsonb_build_object('files', _with_words(q -> 'files')) else q end
$$;
select pg_temp.swap('_attempt_json(quiz_attempts,boolean)', $x$then (q - 'salt') ||$x$, $x$then (_question_words(q) - 'salt') ||$x$);
select pg_temp.swap('_attempt_json(quiz_attempts,boolean)', $x$else _question_shown(q) end$x$, $x$else _question_words(_question_shown(q)) end$x$);
select pg_temp.swap('preview_quiz(uuid)', $x$(select jsonb_agg(q order by n, k) from ($x$, $x$(select jsonb_agg(_question_words(q) order by n, k) from ($x$);
select pg_temp.swap('_fs_files(jsonb)', $x$else 'class-files/' || (f ->> 'path') end)$x$, $x$else 'class-files/' || (f ->> 'path') end)
      || case when f ->> 'words' is not null then jsonb_build_object('words', f ->> 'words') else '{}'::jsonb end$x$);
-- A file taken into another class brings its words
select pg_temp.swap('_adopt_files(jsonb,uuid,boolean)', $x$(class, added_by, name, ext, path, sha256, bytes, sample_url)$x$, $x$(class, added_by, name, ext, path, sha256, bytes, sample_url, words, decorative, has_text)$x$);
select pg_temp.swap('_adopt_files(jsonb,uuid,boolean)', $x$f.sha256, f.bytes, f.sample_url)$x$, $x$f.sha256, f.bytes, f.sample_url, f.words, f.decorative, f.has_text)$x$);

create function save_file_words(p_id uuid, p_words text, p_decorative boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare f learning_files; w text := nullif(trim(regexp_replace(coalesce(p_words, ''), '[\x00-\x08\x0b\x0c\x0e-\x1f]', '', 'g')), ''); picture boolean;
begin
  select * into f from learning_files where id = p_id for update;
  if f.id is null or f.student is not null or f.voice or not _teaches(f.class) then return refuse('learning.file.words', 'Only the class''s teachers say what its files show.', p_id::text); end if;
  picture := f.ext = any (array['png', 'jpg', 'jpeg', 'heic', 'webp', 'gif']);
  if coalesce(p_decorative, false) and not picture then return jsonb_build_object('allowed', false, 'reason', 'Only a picture can be decoration.'); end if;
  if w is null and not coalesce(p_decorative, false) then return jsonb_build_object('allowed', false, 'reason', case when picture then 'Say what the picture shows, or mark it as decoration.' else 'Write what it says.' end); end if;
  if length(w) > (case when picture then 500 else 8000 end) then
    return jsonb_build_object('allowed', false, 'reason', case when picture then 'Keep it to a sentence or two, up to 500 letters.' else 'That is too long to keep beside the file. Put the rest on a page.' end); end if;
  update learning_files set words = case when coalesce(p_decorative, false) then null else w end, decorative = coalesce(p_decorative, false) where id = f.id;
  return jsonb_build_object('allowed', true);
end $$;

-- The website or the phone opened a PDF and looked for words. It says only yes or no.
create function note_file_text(p_id uuid, p_has_text boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare f learning_files;
begin
  select * into f from learning_files where id = p_id;
  if f.id is null or f.student is not null or f.ext <> 'pdf' or not _teaches(f.class) then return refuse('learning.file.words', 'Only the class''s teachers look over its files.', p_id::text); end if;
  update learning_files set has_text = p_has_text where id = f.id and has_text is distinct from p_has_text;
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 2. The check
-- ===========================================================================
-- A link's own words: null when they say enough, 'link_bare' for an address, 'link_here' for "here" and its friends, in both languages
create function _link_says(p_label text) returns text language sql immutable set search_path = public as $$
  with x as (select lower(trim(regexp_replace(coalesce(p_label, ''), '[[:punct:][:space:]]+$', ''))) t)
  select case when t ~ '^(https?://|www\.)' or t ~ '^[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}(/\S*)?$' then 'link_bare'
    when t = '' or t = any (array['here', 'click here', 'click', 'link', 'this link', 'the link', 'this', 'more', 'read more', 'learn more', 'see more', 'go', 'open', 'website', 'web site', 'page', 'video', 'watch', 'watch here', 'download',
      'aquí', 'aqui', 'haz clic aquí', 'haz clic aqui', 'haga clic aquí', 'haga clic aqui', 'clic aquí', 'clic aqui', 'enlace', 'este enlace', 'más', 'mas', 'leer más', 'leer mas', 'ver más', 'ver mas', 'abrir']) then 'link_here' end from x
$$;

-- What a machine can tell about words with our marks (app/rich-text.js). Each finding: { rule, at }.
-- A page's headings close up on their own when nobody used the level between, so only a real gap counts, as the page is drawn.
create function _access_text(p text) returns jsonb language plpgsql immutable set search_path = public as $$
declare out jsonb := '[]'; m text[]; used int[]; l text; n int; was int := 0; w text; run text[]; bare text;
begin
  if coalesce(trim(p), '') = '' then return out; end if;
  for m in select regexp_matches(p, '\[([^\]\n]+)\]\((https://[^\s)]+)\)', 'g') loop
    if _link_says(m[1]) is not null then out := out || jsonb_build_object('rule', _link_says(m[1]), 'at', left(m[1], 80)); end if;
  end loop;
  bare := regexp_replace(p, '\[[^\]\n]+\]\(https://[^\s)]+\)', ' ', 'g');
  for m in select regexp_matches(bare, '(https?://\S+)', 'g') loop out := out || jsonb_build_object('rule', 'link_bare', 'at', left(m[1], 80)); end loop;
  used := array(select distinct length(x[1]) from regexp_matches(replace(p, E'\r', ''), '^(#{1,3})\s+\S', 'gn') x order by 1);
  for m in select regexp_matches(replace(p, E'\r', ''), '^(#{1,3})\s+(\S[^\n]*)', 'gn') loop
    n := array_position(used, length(m[1]));
    if n > was + 1 then out := out || jsonb_build_object('rule', 'heading', 'at', left(m[2], 80)); end if;
    was := n;
  end loop;
  foreach l in array string_to_array(replace(bare, E'\r', ''), E'\n') loop
    run := '{}';
    foreach w in array regexp_split_to_array(l || ' .', '\s+') loop
      if w ~ '[[:alpha:]]' and w = upper(w) and w <> lower(w) then run := run || w;
      elsif w ~ '[[:alpha:]]' or w = '.' then
        if cardinality(run) >= 5 and length(regexp_replace(array_to_string(run, ''), '[^[:alpha:]]', '', 'g')) >= 20 then out := out || jsonb_build_object('rule', 'capitals', 'at', left(array_to_string(run, ' '), 80)); end if;
        run := '{}';
      end if;
    end loop;
  end loop;
  return out;
end $$;

-- The same words with the two things a machine can put right by itself: headings in order, and capitals as a sentence
create function _access_fixed(p text) returns text language plpgsql immutable set search_path = public as $$
declare out text[] := '{}'; l text; m text[]; used int[]; n int; was int := 0; q jsonb; at text; s text;
begin
  if p is null then return null; end if;
  used := array(select distinct length(x[1]) from regexp_matches(replace(p, E'\r', ''), '^(#{1,3})\s+\S', 'gn') x order by 1);
  foreach l in array string_to_array(replace(p, E'\r', ''), E'\n') loop
    m := regexp_match(l, '^(#{1,3})(\s+\S.*)$');
    if m is not null then n := least(array_position(used, length(m[1])), was + 1); l := repeat('#', n) || m[2]; was := n; end if;
    -- A run of capitals becomes a sentence. A name in it loses its capital, so the teacher reads it over before saving.
    for q in select x from jsonb_array_elements(_access_text(regexp_replace(l, '^#{1,3}\s+', ''))) x where x ->> 'rule' = 'capitals' loop
      at := rtrim(q ->> 'at'); s := lower(l);
      l := coalesce((regexp_match(l, '^(\s*(?:#{1,3}\s+|[-*•]\s+|\d{1,3}[.)]\s+)?)'))[1], '') || (select string_agg(upper(left(t[2], 1)) || substr(t[2], 2) || t[1], '' order by o)
        from (select array[coalesce(z[2], ''), z[1]] t, o from regexp_matches(regexp_replace(s, '^\s*(?:#{1,3}\s+|[-*•]\s+|\d{1,3}[.)]\s+)?', ''), '([^.!?]*[.!?]*)(\s*)', 'g') with ordinality y(z, o) where z[1] <> '') p);
      exit;
    end loop;
    out := out || l;
  end loop;
  return array_to_string(out, E'\n');
end $$;

-- What is missing beside a file: { rule, file, name }. 'pdf_look': nobody has opened this PDF to see if it has words.
create function _access_files(p_files jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if p_files is null or jsonb_typeof(p_files) <> 'array' or jsonb_array_length(p_files) = 0 then return '[]'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('rule', r.rule, 'file', l.id, 'name', l.name) order by x.o), '[]')
    from jsonb_array_elements(p_files) with ordinality x(f, o) join learning_files l on l.id::text = x.f ->> 'id'
    cross join lateral (select case when l.words is not null or l.decorative then null
      when l.ext in ('png', 'jpg', 'jpeg', 'heic', 'webp', 'gif') then 'picture' when l.ext in ('m4a', 'mp3', 'wav') then 'sound' when l.ext in ('mp4', 'mov', 'webm') then 'video'
      when l.ext = 'pdf' and l.has_text = false then 'pdf' when l.ext = 'pdf' and l.has_text is null then 'pdf_look' end rule) r where r.rule is not null);
end $$;

-- Each rule in words: what is wrong, and what helps. One place, for both apps.
create function _access_say(p_rule text, p_at text) returns jsonb language sql immutable set search_path = public as $$
  select case p_rule
    when 'picture' then jsonb_build_object('say', format('"%s" has no words saying what it shows.', p_at), 'how', 'Someone who can''t see it, or whose pictures don''t load, hears nothing. A sentence is enough.')
    when 'sound' then jsonb_build_object('say', format('"%s" has no words beside it.', p_at), 'how', 'Write what is said, for someone who can''t hear it.')
    when 'video' then jsonb_build_object('say', format('"%s" has no captions or words beside it.', p_at), 'how', 'Write what is said and shown. If the video has captions built in, say so here.')
    when 'pdf' then jsonb_build_object('say', format('"%s" is a picture of a page. It can''t be read aloud or searched.', p_at), 'how', 'Attach the document it was made from, or write what it says.')
    when 'pdf_look' then jsonb_build_object('say', format('Nobody has checked whether "%s" can be read aloud.', p_at), 'how', 'K12 Stack opens it and looks.')
    when 'link_here' then jsonb_build_object('say', format('The link "%s" doesn''t say where it goes.', p_at), 'how', 'Name what it opens, like "Fractions practice".')
    when 'link_bare' then jsonb_build_object('say', format('"%s" is a bare web address. It is read aloud letter by letter.', p_at), 'how', 'Give it a few words that say what it opens.')
    when 'heading' then jsonb_build_object('say', format('The heading "%s" skips a level.', p_at), 'how', 'Someone listening finds their way by headings in order.')
    when 'capitals' then jsonb_build_object('say', format('"%s" is a long run of capitals.', p_at), 'how', 'Capitals are slower to read, and may be read out one letter at a time.') end
$$;

-- Advice beside Save. p_files and p_links are what is on the form now, saved or not. Nothing is kept.
create function check_class_words(p_class uuid, p_text text default null, p_files jsonb default '[]', p_links jsonb default '[]') returns jsonb language plpgsql stable security definer set search_path = public as $$
declare t jsonb; f jsonb; k jsonb; fixed text;
begin
  if not _teaches(p_class) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers check its pages.'); end if;
  if length(p_text) > 200000 then return jsonb_build_object('allowed', false, 'reason', 'That page is too long to check.'); end if;
  t := _access_text(p_text);
  -- Only files of this class: the check says nothing about anyone else's
  f := _access_files((select jsonb_agg(jsonb_build_object('id', l.id) order by x.o) from jsonb_array_elements(case when jsonb_typeof(p_files) = 'array' then p_files else '[]' end) with ordinality x(j, o)
         join learning_files l on l.id::text = x.j ->> 'id' and l.class = p_class and l.student is null));
  select coalesce(jsonb_agg(jsonb_build_object('rule', _link_says(j ->> 'label'), 'at', left(j ->> 'label', 80)) order by o), '[]') into k
    from jsonb_array_elements(case when jsonb_typeof(p_links) = 'array' then p_links else '[]' end) with ordinality x(j, o) where _link_says(j ->> 'label') is not null;
  if exists (select 1 from jsonb_array_elements(t) x where x ->> 'rule' in ('heading', 'capitals')) then fixed := _access_fixed(p_text); end if;
  return jsonb_build_object('allowed', true, 'fixed', fixed,
    'findings', (select coalesce(jsonb_agg(x || _access_say(x ->> 'rule', coalesce(x ->> 'at', x ->> 'name')) order by o), '[]') from jsonb_array_elements(t || k || f) with ordinality z(x, o)));
end $$;

-- How many there are in the words of each thing, kept as it is saved, so a count for a whole campus is quick. Files are counted when asked.
alter table class_items   add column to_fix smallint not null default 0;
alter table assignments   add column to_fix smallint not null default 0;
alter table class_updates add column to_fix smallint not null default 0;
alter table quizzes       add column to_fix smallint not null default 0;
create function _access_links(p_links jsonb) returns int language sql immutable set search_path = public as $$
  select count(*)::int from jsonb_array_elements(case when jsonb_typeof(p_links) = 'array' then p_links else '[]' end) l where _link_says(l ->> 'label') is not null
$$;
create function _access_quiz(p_items jsonb) returns int language sql immutable set search_path = public as $$
  select coalesce(sum(jsonb_array_length(_access_text(i ->> 'prompt'))), 0)::int from jsonb_array_elements(case when jsonb_typeof(p_items) = 'array' then p_items else '[]' end) i where i ? 'prompt'
$$;
create function _access_count() returns trigger language plpgsql set search_path = public as $$
begin
  new.to_fix := least(9999, case tg_table_name
    when 'quizzes' then _access_quiz(to_jsonb(new) -> 'items')
    when 'assignments' then jsonb_array_length(_access_text(to_jsonb(new) ->> 'instructions')) + _access_links(to_jsonb(new) -> 'links')
    else jsonb_array_length(_access_text(to_jsonb(new) ->> 'body')) + _access_links(to_jsonb(new) -> 'links') end);
  return new;
end $$;
-- A private copy of the demo brings the counts with it
create trigger access_count_new before insert on class_items   for each row when (current_setting('k12.cloning', true) is distinct from 'on') execute function _access_count();
create trigger access_count_new before insert on assignments   for each row when (current_setting('k12.cloning', true) is distinct from 'on') execute function _access_count();
create trigger access_count_new before insert on class_updates for each row when (current_setting('k12.cloning', true) is distinct from 'on') execute function _access_count();
create trigger access_count_new before insert on quizzes       for each row when (current_setting('k12.cloning', true) is distinct from 'on') execute function _access_count();
create trigger access_count before update of body, links on class_items           for each row execute function _access_count();
create trigger access_count before update of instructions, links on assignments   for each row execute function _access_count();
create trigger access_count before update of body, links on class_updates         for each row execute function _access_count();
create trigger access_count before update of items on quizzes                     for each row execute function _access_count();

-- What was written before today is counted once
do $$ declare o uuid; begin
  for o in select id from organizations loop
    perform set_config('k12.org', o::text, false);
    update class_items set body = body where org_id = o and (coalesce(body, '') <> '' or links <> '[]');
    update assignments set instructions = instructions where org_id = o and (coalesce(instructions, '') <> '' or links <> '[]');
    update class_updates set body = body where org_id = o;
    update quizzes set items = items where org_id = o;
  end loop;
  perform set_config('k12.org', '', false);
end $$;

-- ===========================================================================
-- 3. What is left in a class, and by campus
-- ===========================================================================
-- Everything a teacher made in one class that students can be given, with its words, links and files
create function _access_things(p_class uuid) returns table(kind text, ref uuid, title text, words text, links jsonb, files jsonb) language sql stable security definer set search_path = public as $$
  select 'intro', c.id, 'Welcome words', c.intro, '[]'::jsonb, '[]'::jsonb from classes c where c.id = p_class and c.intro is not null
  union all select 'page', i.id, i.title, i.body, i.links, i.files from class_items i where i.class = p_class and i.kind = 'page'
  union all select case a.kind when 'quiz' then 'quiz' else 'work' end, a.id, a.title, a.instructions, a.links, a.files from assignments a where a.class = p_class
  union all select 'question', a.id, format('%s, question %s', a.title, q.n), q.i ->> 'prompt', '[]'::jsonb, coalesce(q.i -> 'files', '[]')
    from assignments a join quizzes z on z.assignment = a.id cross join lateral jsonb_array_elements(z.items) with ordinality q(i, n) where a.class = p_class and q.i ? 'prompt'
  union all (select 'update', u.id, 'Update, ' || to_char(u.posted_at at time zone _tz(), 'FMMon FMDD'), u.body, u.links, u.files from class_updates u where u.class = p_class and u.removed_at is null order by u.posted_at desc limit 50)
$$;
create function _access_where(p_kind text, p_title text) returns text language sql immutable set search_path = public as $$
  select case p_kind when 'page' then 'On the page "' || p_title || '"' when 'work' then 'In the directions for "' || p_title || '"' when 'quiz' then 'In the quiz "' || p_title || '"' when 'question' then 'In ' || p_title when 'intro' then 'In the welcome words' else p_title end
$$;

-- A file from Drive, OneDrive or Canva isn't added to one class's copy of a district test either
select pg_temp.swap('attach_cloud_file(text,uuid,text,jsonb)', $x$  update assignments set links = links || jsonb_build_array(link) where id = p_id;$x$,
  $x$  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;
    update assignments set links = links || jsonb_build_array(link) where id = p_id;$x$);

-- One press: put the headings in order and the capitals as sentences, in what is saved now
create function fix_class_words(p_kind text, p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare c uuid; was text; now_ text;
begin
  case p_kind when 'intro' then select id, intro into c, was from classes where id = p_id for update;
    when 'page' then select class, body into c, was from class_items where id = p_id and kind = 'page' for update;
    when 'work', 'quiz' then select class, instructions into c, was from assignments where id = p_id for update;
    when 'update' then select class, body into c, was from class_updates where id = p_id and removed_at is null for update;
    else null; end case;
  if c is null or not _teaches(c) then return refuse('learning.words.fix', 'Only the class''s teachers change what is on its page.', p_id::text); end if;
  if p_kind in ('work', 'quiz') and _district_lock(p_id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(p_id)); end if;
  now_ := _access_fixed(was);
  if now_ is not distinct from was then return jsonb_build_object('allowed', false, 'reason', 'Nothing here can be put right by itself any more. Open it to change the words.'); end if;
  case p_kind when 'intro' then update classes set intro = now_ where id = p_id; when 'page' then update class_items set body = now_, updated_at = now() where id = p_id; when 'update' then update class_updates set body = now_ where id = p_id;
    else update assignments set instructions = now_ where id = p_id; end case;
  perform write_audit('learning.words.fix', 'Allowed', format('%s %s', p_kind, p_id));
  return jsonb_build_object('allowed', true);
end $$;

create function learning_easy_for_everyone_screen(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); teach boolean := has_capability(me, 'learning.class.teach'); lead boolean := has_capability(me, 'learning.campus.view'); office boolean := has_capability(me, 'learning.content.manage');
        cls uuid; opts jsonb; f jsonb; s jsonb := '[]'; looks jsonb; n int := 0; rule text; camps jsonb; names constant jsonb := '{"picture":"Pictures that need words","sound":"Recordings that need words","video":"Videos that need words","pdf":"PDFs that can''t be read aloud","pdf_look":"PDFs nobody has checked yet","link":"Links to reword","writing":"Headings and capitals"}';
begin
  if me is null or not (teach or lead or office) then return null; end if;
  if teach then
    select jsonb_agg(jsonb_build_object('value', c.id, 'label', c.name) order by c.name), coalesce((array_agg(c.id order by c.name) filter (where c.id::text = p_args ->> 'ref'))[1], (array_agg(c.id order by c.name))[1]) into opts, cls
      from classes c where c.id in (select _classes_of(me)) and c.status = 'active' and _teaches(c.id);
    if p_args ->> 'ref' is not null and cls::text is distinct from p_args ->> 'ref' then return null; end if;
  end if;
  if cls is not null then
    -- A file used in two places is one line, with both places on it
    with found as (select x, t.kind, t.ref, t.title, y.o, _access_where(t.kind, t.title) place
      from _access_things(cls) t cross join lateral (select _access_text(t.words) || (select coalesce(jsonb_agg(jsonb_build_object('rule', _link_says(l ->> 'label'), 'at', left(l ->> 'label', 80))), '[]') from jsonb_array_elements(t.links) l where _link_says(l ->> 'label') is not null) || _access_files(t.files) j) z
      cross join lateral jsonb_array_elements(z.j) with ordinality y(x, o)),
    lines as (select x || jsonb_build_object('kind', kind, 'ref', ref, 'place', place, 'fixes', x ->> 'rule' in ('heading', 'capitals') and kind <> 'question') j, title, o from found where not x ? 'file'
      union all select (array_agg(x))[1] || jsonb_build_object('place', string_agg(distinct place, '. '), 'fixes', false), min(title), min(o) from found where x ? 'file' group by x ->> 'file')
    select coalesce(jsonb_agg(j order by title, o), '[]') into f from lines;
    n := (select count(*) from jsonb_array_elements(f) x where x ->> 'rule' <> 'pdf_look');
    foreach rule in array array['picture', 'video', 'sound', 'pdf', 'link', 'writing', 'pdf_look'] loop
      if exists (select 1 from jsonb_array_elements(f) x where case rule when 'link' then x ->> 'rule' like 'link%' when 'writing' then x ->> 'rule' in ('heading', 'capitals') else x ->> 'rule' = rule end) then
        s := s || jsonb_build_array(_gc_sec(names ->> rule, (select jsonb_agg(_gc_row(jsonb_build_object('id', rule || o, 'title', coalesce(x ->> 'name', x ->> 'at'), 'detail', x ->> 'place', 'body', concat_ws(' ', _access_say(x ->> 'rule', coalesce(x ->> 'at', x ->> 'name')) ->> 'say', _access_say(x ->> 'rule', '') ->> 'how'),
            'files', case when x ->> 'file' is not null then _fs_files((select jsonb_build_array(_file_json(l)) from learning_files l where l.id::text = x ->> 'file')) end,
            'actions', case when rule in ('picture', 'video', 'sound', 'pdf') then jsonb_build_array(_gc_a('words', 'Add words', 'save_file_words', jsonb_build_object('p_id', x ->> 'file'), jsonb_build_array(_gc_f('p_words', case rule when 'picture' then 'What does it show?' else 'What does it say?' end, 'long', true, null,
                   jsonb_build_object('help', case rule when 'picture' then 'A sentence is enough. Say what matters for the lesson.' when 'pdf' then 'Write what is on the page, or attach the document it was made from instead.' else 'What is said, in order. If captions are built in, say so.' end))), '{"done":"Saved. Students and families get these words too.","submit":"Save the words","style":"primary"}'))
                 || case when rule = 'picture' then jsonb_build_array(_gc_a('plain', 'It is decoration', 'save_file_words', jsonb_build_object('p_id', x ->> 'file', 'p_words', null, 'p_decorative', true), '[]', '{"done":"Marked as decoration."}')) else '[]'::jsonb end
               when (x ->> 'fixes')::boolean then jsonb_build_array(_gc_a('fix', 'Fix it', 'fix_class_words', jsonb_build_object('p_kind', x ->> 'kind', 'p_id', x ->> 'ref'), '[]', '{"confirm":"Put the headings in order and turn long capitals into sentences here? Read it over after, because a name may lose its capital.","done":"Fixed. Read it over."}')) end)) order by o)
            from jsonb_array_elements(f) with ordinality z(x, o) where case rule when 'link' then x ->> 'rule' like 'link%' when 'writing' then x ->> 'rule' in ('heading', 'capitals') else x ->> 'rule' = rule end), null,
          case rule when 'link' then '{"footer":"Open the page or the directions in Course pages to change the words of a link."}'::jsonb when 'pdf_look' then '{"footer":"K12 Stack opens each one here and looks for words it can read. The file goes nowhere else."}'::jsonb else '{}'::jsonb end));
      end if;
    end loop;
    looks := (select jsonb_agg(distinct jsonb_build_object('id', l.id, 'path', l.path, 'url', l.sample_url, 'ext', l.ext, 'name', l.name)) from jsonb_array_elements(f) x join learning_files l on l.id::text = x ->> 'file' where x ->> 'rule' = 'pdf_look');
    if n = 0 then s := jsonb_build_array(_gc_sec('In this class', '[]', 'Nothing to fix that a machine can find.')) || s; end if;
  end if;
  if lead or office then
    select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.name, 'value', z.total::text, 'detail', case when z.total = 0 then 'Nothing a machine can find' else concat_ws(' · ', _n_words(nullif(z.pictures, 0), 'picture', 'pictures'), _n_words(nullif(z.media, 0), 'recording or video', 'recordings and videos'), _n_words(nullif(z.pdfs, 0), 'PDF', 'PDFs'), _n_words(nullif(z.writing, 0), 'link or heading', 'links and headings')) end)) order by z.name) into camps
      from (with cs as materialized (select c.id, c.campus, c.intro from classes c where c.status = 'active' and (office or c.campus = any (campus_scope(me)))),
            words as (select cs.campus, sum(t.n) n from cs join lateral (select jsonb_array_length(_access_text(cs.intro)) + (select coalesce(sum(to_fix), 0) from class_items i where i.class = cs.id) + (select coalesce(sum(a.to_fix + coalesce(q.to_fix, 0)), 0) from assignments a left join quizzes q on q.assignment = a.id where a.class = cs.id)
                         + (select coalesce(sum(to_fix), 0) from class_updates u where u.class = cs.id and u.removed_at is null) n) t on true group by cs.campus),
            shown as (select cs.campus, x.f ->> 'id' id from cs join class_items i on i.class = cs.id and i.files <> '[]' cross join lateral jsonb_array_elements(i.files) x(f)
                union select cs.campus, x.f ->> 'id' from cs join assignments a on a.class = cs.id and a.files <> '[]' cross join lateral jsonb_array_elements(a.files) x(f)
                union select cs.campus, x.f ->> 'id' from cs join class_updates u on u.class = cs.id and u.removed_at is null and u.files <> '[]' cross join lateral jsonb_array_elements(u.files) x(f)
                union select cs.campus, x.f ->> 'id' from cs join assignments a on a.class = cs.id join quizzes q on q.assignment = a.id and q.items @? '$[*].files[*]' cross join lateral jsonb_path_query(q.items, '$[*].files[*]') x(f)),
            files as (select sh.campus, count(*) filter (where l.ext in ('png', 'jpg', 'jpeg', 'heic', 'webp', 'gif')) pictures, count(*) filter (where l.ext in ('m4a', 'mp3', 'wav', 'mp4', 'mov', 'webm')) media, count(*) filter (where l.ext = 'pdf' and l.has_text = false) pdfs
                        from shown sh join learning_files l on l.id::text = sh.id and l.words is null and not l.decorative group by sh.campus)
            select r.id, r.name, coalesce(w.n, 0)::int writing, coalesce(x.pictures, 0)::int pictures, coalesce(x.media, 0)::int media, coalesce(x.pdfs, 0)::int pdfs, (coalesce(w.n, 0) + coalesce(x.pictures, 0) + coalesce(x.media, 0) + coalesce(x.pdfs, 0))::int total
              from words w join records r on r.id = w.campus left join files x on x.campus = w.campus) z;
    perform write_audit('learning.access.view', 'Allowed', 'counts by campus');
    s := s || jsonb_build_array(_gc_sec('By campus', camps, 'No classes yet.', '{"footer":"How much is left to add, to see where help or time would do the most good. It says nothing about any teacher, and a big number often means a lot was made."}'));
  end if;
  return jsonb_strip_nulls(jsonb_build_object('intro', case when cls is not null then 'What would help someone who listens to this class instead of seeing it, or reads it on a small screen.' else 'What would help students who listen, or who need words beside a picture.' end,
      'note', 'This finds only what a machine can tell. It can''t say whether the words are good, or that a page works for everyone.', 'look', looks,
      'pick', case when jsonb_array_length(coalesce(opts, '[]')) > 0 then jsonb_build_object('label', 'Class', 'ref', cls, 'options', opts) end,
      'tiles', case when cls is not null then jsonb_build_array(_gc_tile('To fix in this class', n::text, case when n = 0 then 'ok' else 'warn' end)) else '[]'::jsonb end)) || jsonb_build_object('sections', s, 'actions', '[]'::jsonb);
end $$;

select _register_provider('screen', 'learning.easy_for_everyone', 'learning', 'learning_easy_for_everyone_screen(jsonb)', 'learning/Easy for everyone');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Easy for everyone', array['cap:learning.class.teach', 'cap:learning.campus.view', 'cap:learning.content.manage']::text[]);
select _register_app_screen('learning', 'Easy for everyone', 'Teaching and Learning', 'Easy for everyone', 'accessibility', '_app_menu_may(text,text)', 17);

-- ===========================================================================
-- 4. Reading aloud
-- ===========================================================================
alter table quizzes add column read_aloud_off boolean not null default false;   -- this quiz tests reading
create table class_read_aloud (                                                 -- always read aloud for this student, whatever a quiz says
  id      uuid primary key default gen_random_uuid(),
  class   uuid not null references classes(id),
  student uuid not null references students(id),
  set_by  uuid references people(id),
  set_at  timestamptz not null default now()
);
select _org_table('class_read_aloud');
create unique index class_read_aloud_one on class_read_aloud (org_id, class, student);
create index on class_read_aloud (student);
select _legal_hold_guard_on('class_read_aloud');
revoke all on class_read_aloud from authenticated, anon;

create function set_read_aloud(p_class uuid, p_student uuid, p_on boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _teaches(p_class) then return refuse('learning.read_aloud.set', 'Only the class''s teachers set this.', p_class::text); end if;
  if not _enrolled(p_class, p_student) then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.'); end if;
  if coalesce(p_on, false) then insert into class_read_aloud (class, student, set_by) values (p_class, p_student, current_person_id()) on conflict (org_id, class, student) do nothing;
  else delete from class_read_aloud where class = p_class and student = p_student; end if;
  return jsonb_build_object('allowed', true);
exception when sqlstate 'P0001' then return refuse('learning.read_aloud.set', sqlerrm, p_student::text);
end $$;

select pg_temp.swap('my_quiz(uuid)', $x$'needs_code', z.code is not null,$x$, $x$'needs_code', z.code is not null, 'read_aloud', not z.read_aloud_off or exists (select 1 from class_read_aloud r where r.class = a.class and r.student = me),$x$);
select pg_temp.swap('save_quiz(uuid,text,jsonb,jsonb,text,text,numeric,date,boolean,uuid)', $x$  if begun then     -- the key$x$, $x$  if p_settings ? 'read_aloud_off' then update quizzes set read_aloud_off = coalesce((p_settings ->> 'read_aloud_off')::boolean, false) where assignment = aid; end if;
  if begun then     -- the key$x$);
select pg_temp.swap('quiz_editor(uuid)', $x$'show', z.show,$x$, $x$'show', z.show, 'read_aloud_off', z.read_aloud_off,$x$);
select pg_temp.swap('preview_quiz(uuid)', $x$'minutes', z.minutes,$x$, $x$'minutes', z.minutes, 'read_aloud', not z.read_aloud_off,$x$);
select pg_temp.swap('copy_class(uuid,uuid,integer)', $x$      n_quiz := n_quiz + 1;$x$, $x$      update quizzes set read_aloud_off = z.read_aloud_off where assignment = na;
      n_quiz := n_quiz + 1;$x$);
-- A district test and a master course carry it to every class, and a class that only differs here differs
select pg_temp.swap('_district_give(uuid,numeric)', 'z.show, z.code);', 'z.show, z.code); update quizzes set read_aloud_off = z.read_aloud_off where assignment = nid;');
select pg_temp.swap('_district_sync(uuid,boolean)', 'show = z.show, code = z.code,', 'show = z.show, read_aloud_off = z.read_aloud_off, code = z.code,');
select pg_temp.swap('_master_put(uuid,uuid,uuid,uuid,text)', 'code = excluded.code, updated_at = now();', 'code = excluded.code, updated_at = now(); update quizzes set read_aloud_off = z.read_aloud_off where assignment = na;');
select pg_temp.swap('_item_said(class_items)', 'z.shuffle_choices, z.show, z.code,', 'z.shuffle_choices, z.show, z.code, z.read_aloud_off,');
select pg_temp.swap('_quiz_results_body(uuid)', $x$        'extra_time', ($x$, $x$        'read_aloud', exists (select 1 from class_read_aloud x where x.class = a.class and x.student = s.id),
        'extra_time', ($x$);

revoke all on function _with_words(jsonb), _question_words(jsonb), _link_says(text), _access_text(text), _access_fixed(text), _access_files(jsonb), _access_say(text, text), _access_links(jsonb), _access_quiz(jsonb), _access_count(), _access_things(uuid), _access_where(text, text),
  learning_easy_for_everyone_screen(jsonb) from public, anon, authenticated;
revoke all on function save_file_words(uuid, text, boolean), note_file_text(uuid, boolean), check_class_words(uuid, text, jsonb, jsonb), fix_class_words(text, uuid), set_read_aloud(uuid, uuid, boolean) from public, anon;
grant execute on function save_file_words(uuid, text, boolean), note_file_text(uuid, boolean), check_class_words(uuid, text, jsonb, jsonb), fix_class_words(text, uuid), set_read_aloud(uuid, uuid, boolean) to authenticated;
-- Two more made-up papers for the demo: a drawing with words, and a poem that is only a picture of a page (0548)
insert into made_up_files (sha256, file) values
  ('d143f0e4b3e1ab1831bd58ef0f6cb6475ef37e9e73867a0800bf87941991b53b', 'class-story-mountain.jpg'),
  ('13451b74df22a21d9dc38ccf72f3b9ce5c4856b7c318b2bc08964ea1305214bc', 'class-poem-scan.pdf')
on conflict do nothing;
select _hand_functions_to_app();
