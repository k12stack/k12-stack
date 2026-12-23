-- 0402: quizzes that mark themselves, and question banks (2026-12-23).
--
-- Work order docs/work-orders/2026-12-23-classroom.md. A quiz is an assignment (kind quiz), so its due date, category, TEKS,
-- release and place on the page work as they do for any work, and its score lands in the same gradebook. The teacher writes
-- the key; the key marks. An essay waits for the teacher, and until every answer is marked nothing goes in the gradebook, so
-- a half-marked quiz never counts against a student.
--
-- A student never receives the key: the paper sent to a browser has the questions and choices only. Each try keeps the
-- paper that student saw. A time limit runs on the server, with the student's extra time added, and a try that runs out is
-- turned in with what was saved. Nothing records what else a student does on the computer.
--
-- Question kinds: one choice, several choices, true or false, fill in (one blank or several), a number (with a tolerance;
-- 3/4 and 0.75 are the same answer), matching, putting in order, and essay.

create table question_banks (
  id         uuid primary key default gen_random_uuid(),
  owner      uuid not null references people(id),
  title      text not null check (length(trim(title)) between 1 and 200),
  course     uuid references courses(id),
  shared     boolean not null default false,          -- teachers in the district may use and copy it
  source_id  text,
  retired_at timestamptz,
  created_at timestamptz not null default now()
);
select _org_table('question_banks');
create index on question_banks (owner);

create table questions (
  id         uuid primary key default gen_random_uuid(),
  bank       uuid not null references question_banks(id),
  question   jsonb not null,                          -- as _question_read returns it, with its key
  position   int not null default 0,
  retired_at timestamptz,
  updated_at timestamptz not null default now()
);
select _org_table('questions');
create index on questions (bank, position);

create table quizzes (
  assignment uuid primary key references assignments(id),
  items      jsonb not null default '[]',             -- each a question with its key, or {id, draw: {bank, count, points}}
  minutes    int check (minutes between 1 and 600),
  attempts   int check (attempts between 1 and 50),   -- null: as many as they like
  keep       text not null default 'highest' check (keep in ('highest', 'latest')),
  shuffle_questions boolean not null default false,
  shuffle_choices   boolean not null default false,
  show       text not null default 'score' check (show in ('score', 'answers', 'answers_after_due')),
  code       text,                                    -- said aloud in the room to open it
  updated_at timestamptz not null default now()
);
select _org_table('quizzes');

create table quiz_attempts (
  id           uuid primary key default gen_random_uuid(),
  assignment   uuid not null references assignments(id),
  student      uuid not null references students(id),
  number       int not null,
  paper        jsonb not null,                        -- the questions this student got, in the order they got them, with the key
  answers      jsonb not null default '{}',
  marks        jsonb not null default '{}',           -- {question id: {points, by: key|teacher, note}}
  started_at   timestamptz not null default now(),
  closes_at    timestamptz,
  submitted_at timestamptz,
  ran_out      boolean not null default false,
  waiting      int not null default 0,                -- answers a teacher still has to mark
  score        numeric(8,2),
  possible     numeric(8,2)
);
select _org_table('quiz_attempts');
create unique index quiz_attempts_one on quiz_attempts (org_id, assignment, student, number);
create unique index quiz_attempts_open on quiz_attempts (org_id, assignment, student) where submitted_at is null;
create index on quiz_attempts (closes_at) where submitted_at is null;

-- More time on every timed quiz in a class. No reason is stored, as with a due date change.
create table class_extra_time (
  id      uuid primary key default gen_random_uuid(),
  class   uuid not null references classes(id),
  student uuid not null references students(id),
  percent int not null check (percent between 1 and 300),
  set_by  uuid references people(id),
  set_at  timestamptz not null default now()
);
select _org_table('class_extra_time');
create unique index class_extra_time_one on class_extra_time (org_id, class, student);

select _legal_hold_guard_on(t) from unnest(array['question_banks', 'questions', 'quizzes', 'quiz_attempts', 'class_extra_time']::regclass[]) t;
revoke all on question_banks, questions, quizzes, quiz_attempts, class_extra_time from authenticated, anon;

alter table assignment_overrides add column if not exists extra_attempts int check (extra_attempts between 0 and 50);
alter table grades add column if not exists source text not null default 'teacher' check (source in ('teacher', 'key'));

-- ---------------------------------------------------------------- reading a question a person wrote or a file brought in
create or replace function _as_number(p text) returns numeric language plpgsql immutable set search_path = public as $$
declare t text := regexp_replace(trim(coalesce(p, '')), '[$,%]', '', 'g'); m text[];
begin
  if length(t) > 40 then return null; end if;
  if t ~ '^[-+]?([0-9]+(\.[0-9]*)?|\.[0-9]+)$' then return t::numeric; end if;
  m := regexp_match(t, '^([-+]?)(?:([0-9]+)[ -]+)?([0-9]+) ?/ ?([0-9]+)$');
  if m is null or m[4]::numeric = 0 then return null; end if;
  return (case when m[1] = '-' then -1 else 1 end) * (coalesce(m[2]::numeric, 0) + m[3]::numeric / m[4]::numeric);
end $$;
create or replace function _same_words(p text) returns text language sql immutable set search_path = public as $$
  select regexp_replace(regexp_replace(translate(trim(coalesce(p, '')), '’‘“”', '''''""'), '\s+', ' ', 'g'), '\.$', '')
$$;

create or replace function _question_read(q jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := q ->> 'kind'; ch jsonb := '[]'; op jsonb := '[]'; ans jsonb; x jsonb; y jsonb; ids text[] := '{}'; oids text[] := '{}'; n int := 0; pts numeric := 1; std jsonb; out_ jsonb; bl jsonb := '[]'; acc jsonb; prompt_ text := trim(coalesce(q ->> 'prompt', ''));
begin
  if jsonb_typeof(q) is distinct from 'object' or k is null or k not in ('choice', 'multi', 'true_false', 'blank', 'number', 'match', 'order', 'essay') then
    return jsonb_build_object('reason', 'Choose the kind of question.');
  end if;
  if prompt_ = '' and jsonb_array_length(coalesce(q -> 'files', '[]')) = 0 then return jsonb_build_object('reason', 'Write the question.'); end if;
  if length(prompt_) > 20000 then return jsonb_build_object('reason', 'That question is too long.'); end if;
  if q ->> 'points' is not null then
    if q ->> 'points' !~ '^[0-9]{1,4}(\.[0-9]{1,2})?$' then return jsonb_build_object('reason', 'Points are a number from 0 up.'); end if;
    pts := (q ->> 'points')::numeric;
  end if;
  if k in ('choice', 'multi', 'match', 'order') then
    if jsonb_typeof(q -> 'choices') is distinct from 'array' or jsonb_array_length(q -> 'choices') not between 2 and 30 then return jsonb_build_object('reason', 'Add at least two choices.'); end if;
    for x in select * from jsonb_array_elements(q -> 'choices') loop
      n := n + 1;
      if coalesce(trim(x ->> 'text'), '') = '' then return jsonb_build_object('reason', 'A choice is empty.'); end if;
      ids := ids || coalesce(nullif(x ->> 'id', ''), 'c' || n);
      ch := ch || jsonb_build_object('id', ids[n], 'text', left(trim(x ->> 'text'), 2000));
    end loop;
    if (select count(distinct i) from unnest(ids) i) < cardinality(ids) then return jsonb_build_object('reason', 'Two choices have the same id.'); end if;
  end if;
  if k = 'choice' then
    ans := q -> 'answer';
    if ans is null or not ((ans #>> '{}') = any (ids)) then return jsonb_build_object('reason', 'Mark the right choice.'); end if;
    ans := to_jsonb(ans #>> '{}');
  elsif k = 'multi' then
    if jsonb_typeof(q -> 'answer') is distinct from 'array' or jsonb_array_length(q -> 'answer') = 0
       or exists (select 1 from jsonb_array_elements_text(q -> 'answer') a where not a = any (ids)) then return jsonb_build_object('reason', 'Mark every right choice.'); end if;
    ans := (select jsonb_agg(distinct a) from jsonb_array_elements_text(q -> 'answer') a);
  elsif k = 'true_false' then
    if coalesce(q ->> 'answer', '') not in ('true', 'false') then return jsonb_build_object('reason', 'Say whether it is true or false.'); end if;
    ans := to_jsonb((q ->> 'answer')::boolean);
  elsif k = 'blank' then
    if jsonb_typeof(q -> 'answer') is distinct from 'array' or jsonb_array_length(q -> 'answer') not between 1 and 20 then return jsonb_build_object('reason', 'Give the answer for each blank.'); end if;
    for x in select * from jsonb_array_elements(q -> 'answer') loop
      acc := (select jsonb_agg(left(trim(a), 200)) from jsonb_array_elements_text(case when jsonb_typeof(x) = 'array' then x else jsonb_build_array(x #>> '{}') end) a where trim(a) <> '');
      if acc is null then return jsonb_build_object('reason', 'Give the answer for each blank.'); end if;
      bl := bl || jsonb_build_array(acc);
    end loop;
    ans := bl;
  elsif k = 'number' then
    if _as_number(q -> 'answer' ->> 'value') is null then return jsonb_build_object('reason', 'Give the number, like 12, 0.75 or 3/4.'); end if;
    if coalesce(nullif(q -> 'answer' ->> 'within', ''), '0') !~ '^[0-9]{1,9}(\.[0-9]{1,6})?$' then return jsonb_build_object('reason', 'How close counts is a number, like 0.1.'); end if;
    ans := jsonb_build_object('value', left(q -> 'answer' ->> 'value', 40), 'within', coalesce(nullif(q -> 'answer' ->> 'within', ''), '0')::numeric);
  elsif k = 'match' then
    n := 0;
    for y in select * from jsonb_array_elements(coalesce(q -> 'options', '[]')) loop
      n := n + 1;
      if coalesce(trim(y ->> 'text'), '') = '' then return jsonb_build_object('reason', 'A match is empty.'); end if;
      oids := oids || coalesce(nullif(y ->> 'id', ''), 'm' || n);
      op := op || jsonb_build_object('id', oids[n], 'text', left(trim(y ->> 'text'), 2000));
    end loop;
    ans := q -> 'answer';
    if n < 2 or jsonb_typeof(ans) is distinct from 'object' or exists (select 1 from unnest(ids) i where not coalesce(ans ->> i = any (oids), false)) then
      return jsonb_build_object('reason', 'Every item on the left needs its match.');
    end if;
    ans := (select jsonb_object_agg(i, ans ->> i) from unnest(ids) i);
  elsif k = 'order' then
    ans := to_jsonb(ids);                       -- written in the right order; a student gets them mixed
    if jsonb_typeof(q -> 'answer') = 'array' and (select array_agg(a order by a) from jsonb_array_elements_text(q -> 'answer') a) = (select array_agg(i order by i) from unnest(ids) i) then ans := q -> 'answer'; end if;
  end if;
  std := (select coalesce(jsonb_agg(s.id), '[]') from jsonb_array_elements_text(case when jsonb_typeof(q -> 'standards') = 'array' then q -> 'standards' else '[]' end) t
            join standards s on s.id::text = t and s.active);
  out_ := jsonb_build_object('kind', k, 'prompt', prompt_, 'points', pts, 'answer', ans, 'standards', std,
    'files', coalesce(q -> 'files', '[]'), 'feedback', left(coalesce(trim(q ->> 'feedback'), ''), 4000));
  if ch <> '[]' then out_ := out_ || jsonb_build_object('choices', ch); end if;
  if op <> '[]' then out_ := out_ || jsonb_build_object('options', op); end if;
  if k = 'blank' then out_ := out_ || jsonb_build_object('exact_case', coalesce((q ->> 'exact_case')::boolean, false)); end if;
  if k in ('multi', 'blank', 'match', 'order') then out_ := out_ || jsonb_build_object('partial', coalesce((q ->> 'partial')::boolean, true)); end if;
  return jsonb_build_object('question', out_);
exception when invalid_text_representation or invalid_parameter_value then
  return jsonb_build_object('reason', 'Part of that question can''t be read.');
end $$;

-- How much of the points an answer earns, 0 to 1. Null: a teacher marks it.
create or replace function _mark_answer(q jsonb, a jsonb) returns numeric
language plpgsql immutable set search_path = public as $$
declare k text := q ->> 'kind'; key jsonb := q -> 'answer'; total numeric; good numeric := 0; wrong numeric := 0; given jsonb := coalesce(a, 'null'); f numeric;
begin
  if given = 'null' or given #>> '{}' = '' or given = '[]' or given = '{}' then return 0; end if;
  if k = 'essay' then return null; end if;
  if k in ('choice', 'true_false') then return case when given #>> '{}' = key #>> '{}' then 1 else 0 end; end if;
  if k = 'number' then
    f := _as_number(given #>> '{}');
    return case when f is not null and abs(f - _as_number(key ->> 'value')) <= (key ->> 'within')::numeric then 1 else 0 end;
  end if;
  if k = 'multi' then
    if jsonb_typeof(given) <> 'array' then return 0; end if;
    total := jsonb_array_length(key);
    select count(distinct g) filter (where key ? g), count(distinct g) filter (where not key ? g) into good, wrong from jsonb_array_elements_text(given) g;
    f := greatest(0, good - wrong) / total;
  elsif k = 'blank' then
    if jsonb_typeof(given) <> 'array' then given := jsonb_build_array(given #>> '{}'); end if;
    total := jsonb_array_length(key);
    select count(*) into good from jsonb_array_elements(key) with ordinality b(accept, n)
     where exists (select 1 from jsonb_array_elements_text(b.accept) x
                    where case when (q ->> 'exact_case')::boolean then _same_words(x) = _same_words(given ->> (n::int - 1)) else lower(_same_words(x)) = lower(_same_words(given ->> (n::int - 1))) end);
    f := good / total;
  elsif k = 'match' then
    if jsonb_typeof(given) <> 'object' then return 0; end if;
    select count(*), count(*) filter (where given ->> e.key = e.value) into total, good from jsonb_each_text(key) e;
    f := good / total;
  elsif k = 'order' then
    if jsonb_typeof(given) <> 'array' then return 0; end if;
    total := jsonb_array_length(key);
    select count(*) into good from jsonb_array_elements_text(key) with ordinality e(id, n) where given ->> (n::int - 1) = e.id;
    f := good / total;
  end if;
  return case when coalesce((q ->> 'partial')::boolean, true) or f = 1 then f else 0 end;
end $$;

-- A choice's own id gives its place in the key away (put these in order: c1, c2, c3). So on a student's paper every
-- choice goes out under a code that only that paper's hidden salt explains, and answers come back the same way.
create or replace function _code(p_salt text, p_id text) returns text language sql immutable set search_path = public as $$
  select 'k' || left(encode(sha256(convert_to(p_salt || ':' || p_id, 'UTF8')), 'hex'), 12)
$$;
create or replace function _coded(p_salt text, p_choices jsonb) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(c || jsonb_build_object('id', _code(p_salt, c ->> 'id')) order by n), '[]') from jsonb_array_elements(p_choices) with ordinality x(c, n)
$$;
-- One answer from codes to ids (p_out false) or from ids to codes. A code this paper never had is left blank.
create or replace function _answer_coded(q jsonb, a jsonb, p_out boolean) returns jsonb
language plpgsql immutable set search_path = public as $$
declare m jsonb;
begin
  if not q ? 'salt' or a is null or q ->> 'kind' not in ('choice', 'multi', 'match', 'order') then return a; end if;
  select coalesce(jsonb_object_agg(case when p_out then i else _code(q ->> 'salt', i) end, case when p_out then _code(q ->> 'salt', i) else i end), '{}') into m
    from (select c ->> 'id' i from jsonb_array_elements(coalesce(q -> 'choices', '[]') || coalesce(q -> 'options', '[]')) c) x;
  return case jsonb_typeof(a)
    when 'string' then coalesce(m -> (a #>> '{}'), '""')
    when 'array' then (select coalesce(jsonb_agg(coalesce(m -> (v #>> '{}'), '""') order by n), '[]') from jsonb_array_elements(a) with ordinality e(v, n))
    when 'object' then (select coalesce(jsonb_object_agg(m ->> k, m -> (v #>> '{}')), '{}') from jsonb_each(a) e(k, v) where m ? k and m ? (v #>> '{}'))
    else 'null'::jsonb end;
end $$;

-- What a student gets: the question and its choices, never the key
create or replace function _question_shown(q jsonb) returns jsonb language sql immutable set search_path = public as $$
  select (q - 'answer' - 'feedback' - 'standards' - 'from' - 'salt')
      || case when q ? 'salt' and jsonb_typeof(q -> 'choices') = 'array' then jsonb_build_object('choices', _coded(q ->> 'salt', q -> 'choices')) else '{}'::jsonb end
      || case when q ? 'salt' and jsonb_typeof(q -> 'options') = 'array' then jsonb_build_object('options', _coded(q ->> 'salt', q -> 'options')) else '{}'::jsonb end
      || case when q ->> 'kind' = 'blank' then jsonb_build_object('blanks', jsonb_array_length(q -> 'answer')) else '{}'::jsonb end
$$;
create or replace function _mixed(p jsonb) returns jsonb language sql volatile set search_path = public as $$
  select coalesce(jsonb_agg(x order by random()), '[]') from jsonb_array_elements(p) x
$$;

-- The same file, listed for another class too, so its students can open it. The bytes stay where they are.
create or replace function _adopt_files(p_files jsonb, p_class uuid, p_trusted boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare x jsonb; f learning_files; g learning_files; r jsonb := '[]';
begin
  for x in select * from jsonb_array_elements(case when jsonb_typeof(p_files) = 'array' then p_files else '[]' end) loop
    f := null; select * into f from learning_files where id::text = x ->> 'id' and student is null;
    if f.id is null or not (p_trusted or f.class = p_class or learning_file_access(f.path, false)) then return null; end if;
    g := null; select * into g from learning_files where path = f.path and class = p_class;
    if g.id is null then
      insert into learning_files (class, added_by, name, ext, path, sha256, bytes, sample_url)
      values (p_class, coalesce(current_person_id(), f.added_by), f.name, f.ext, f.path, f.sha256, f.bytes, f.sample_url) returning * into g;
    end if;
    r := r || _file_json(g);
  end loop;
  return r;
end $$;

-- ---------------------------------------------------------------- question banks
create or replace function _bank_seen(b question_banks) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(b.id is not null and b.retired_at is null and (b.owner = current_person_id()
     or (b.shared and (has_capability(current_person_id(), 'learning.class.teach') or has_capability(current_person_id(), 'learning.content.manage')))), false)
$$;
create or replace function my_question_banks() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not has_capability(me, 'learning.class.teach') and not has_capability(me, 'learning.content.manage') then
    return jsonb_build_object('allowed', false, 'reason', 'Question banks are for teachers and Curriculum and Instruction.');
  end if;
  return jsonb_build_object('allowed', true, 'banks', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'title', b.title, 'shared', b.shared, 'mine', b.owner = me, 'owner', p.full_name,
      'course', c.title, 'course_code', c.code, 'questions', (select count(*) from questions q where q.bank = b.id and q.retired_at is null)) order by (b.owner = me) desc, b.title), '[]')
    from question_banks b join people p on p.id = b.owner left join courses c on c.id = b.course where _bank_seen(b)));
end $$;
create or replace function question_bank(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare b question_banks;
begin
  select * into b from question_banks where id = p_id;
  if not _bank_seen(b) then return jsonb_build_object('allowed', false, 'reason', 'That question bank isn''t on your list.'); end if;
  return jsonb_build_object('allowed', true, 'bank', jsonb_build_object('id', b.id, 'title', b.title, 'shared', b.shared, 'mine', b.owner = current_person_id(), 'course_code', (select code from courses where id = b.course)),
    'questions', (select coalesce(jsonb_agg(q.question || jsonb_build_object('id', q.id, 'teks', (select coalesce(jsonb_agg(s.code order by s.code), '[]') from standards s where q.question -> 'standards' ? s.id::text)) order by q.position, q.updated_at), '[]')
                    from questions q where q.bank = b.id and q.retired_at is null));
end $$;
create or replace function save_question_bank(p_title text, p_course_code text default null, p_shared boolean default false, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); bid uuid; co uuid;
begin
  if not has_capability(me, 'learning.class.teach') and not has_capability(me, 'learning.content.manage') then
    return refuse('learning.bank.save', 'Question banks are for teachers and Curriculum and Instruction.', p_title);
  end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the question bank.'); end if;
  if nullif(p_course_code, '') is not null then
    select id into co from courses where code = p_course_code;
    if co is null then return jsonb_build_object('allowed', false, 'reason', format('No course %s.', p_course_code)); end if;
  end if;
  if p_id is null then insert into question_banks (owner, title, course, shared) values (me, left(trim(p_title), 200), co, coalesce(p_shared, false)) returning id into bid;
  else
    update question_banks set title = left(trim(p_title), 200), course = co, shared = coalesce(p_shared, false) where id = p_id and owner = me and retired_at is null returning id into bid;
    if bid is null then return refuse('learning.bank.save', 'Only the person who made a question bank changes it.', p_id::text); end if;
  end if;
  return jsonb_build_object('allowed', true, 'id', bid);
end $$;
create or replace function retire_question_bank(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  update question_banks set retired_at = now() where id = p_id and owner = current_person_id() and retired_at is null;
  if not found then return refuse('learning.bank.retire', 'Only the person who made a question bank takes it off the list.', p_id::text); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- One question or many (a file brought in). With p_check, says what is wrong with each and saves nothing.
create or replace function save_questions(p_bank uuid, p_questions jsonb, p_check boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare b question_banks; q jsonb; r jsonb; bad jsonb := '[]'; ready jsonb := '[]'; n int := 0; at int; first uuid; qid uuid; f jsonb;
begin
  select * into b from question_banks where id = p_bank;
  if b.id is null or b.owner is distinct from current_person_id() or b.retired_at is not null then
    return refuse('learning.question.save', 'Only the person who made a question bank adds to it.', p_bank::text);
  end if;
  if jsonb_typeof(p_questions) <> 'array' or jsonb_array_length(p_questions) not between 1 and 1000 then return jsonb_build_object('allowed', false, 'reason', 'Add 1 to 1,000 questions at a time.'); end if;
  for q in select * from jsonb_array_elements(p_questions) loop
    n := n + 1; r := _question_read(q);
    if r ? 'reason' then bad := bad || jsonb_build_object('number', n, 'prompt', left(q ->> 'prompt', 80), 'reason', r ->> 'reason'); continue; end if;
    -- a file on a question is one this teacher can open
    f := (select jsonb_agg(_file_json(k)) from jsonb_array_elements(r -> 'question' -> 'files') x join learning_files k on k.id::text = x ->> 'id' and k.student is null and learning_file_access(k.path, false));
    ready := ready || jsonb_build_array(r -> 'question' || jsonb_build_object('files', coalesce(f, '[]'), 'id', q ->> 'id'));
  end loop;
  if p_check or bad <> '[]' then return jsonb_build_object('allowed', bad = '[]', 'ready', jsonb_array_length(ready), 'problems', bad, 'reason', case when bad <> '[]' then format('%s of %s can''t be used yet.', jsonb_array_length(bad), n) end); end if;
  at := coalesce((select max(position) from questions where bank = b.id), 0);
  for q in select * from jsonb_array_elements(ready) loop
    if coalesce(q ->> 'id', '') ~ '^[0-9a-f-]{36}$' then
      update questions set question = q - 'id', updated_at = now() where id = (q ->> 'id')::uuid and bank = b.id and retired_at is null returning id into qid;
      if qid is null then return jsonb_build_object('allowed', false, 'reason', 'That question isn''t in this bank.'); end if;
    else at := at + 1; insert into questions (bank, question, position) values (b.id, q - 'id', at) returning id into qid; end if;
    first := coalesce(first, qid);
  end loop;
  return jsonb_build_object('allowed', true, 'saved', jsonb_array_length(ready), 'id', first);
end $$;
create or replace function retire_question(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  update questions q set retired_at = now() from question_banks b where q.id = p_id and b.id = q.bank and b.owner = current_person_id() and q.retired_at is null;
  if not found then return refuse('learning.question.retire', 'Only the person who made a question bank takes a question out.', p_id::text); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- making a quiz
create or replace function _quiz_points(p_items jsonb) returns numeric language sql immutable set search_path = public as $$
  select coalesce(sum(case when i ? 'draw' then (i -> 'draw' ->> 'count')::numeric * (i -> 'draw' ->> 'points')::numeric else (i ->> 'points')::numeric end), 0) from jsonb_array_elements(coalesce(p_items, '[]')) i
$$;

create or replace function save_quiz(p_class uuid, p_title text, p_items jsonb, p_settings jsonb default '{}', p_instructions text default null, p_category text default null,
  p_points numeric default null, p_due_date date default null, p_publish boolean default false, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; old quizzes; b question_banks; i jsonb; r jsonb; items_ jsonb := '[]'; n int := 0; f jsonb; std uuid[]; aid uuid; begun boolean := false; q questions; ids text[] := '{}'; iid text; due date := p_due_date; t record;
        mins int := nullif(p_settings ->> 'minutes', '')::int; tries int := nullif(p_settings ->> 'attempts', '')::int;
begin
  if not _teaches(p_class) then return refuse('learning.quiz.save', 'Only the class''s teachers make its quizzes.', p_class::text); end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) not between 1 and 200 then return jsonb_build_object('allowed', false, 'reason', 'A quiz has 1 to 200 questions.'); end if;
  if mins not between 1 and 600 then return jsonb_build_object('allowed', false, 'reason', 'A time limit is 1 to 600 minutes.'); end if;
  if tries not between 1 and 50 then return jsonb_build_object('allowed', false, 'reason', 'Tries are 1 to 50, or leave it empty for as many as they like.'); end if;
  if p_id is not null then
    select * into a from assignments where id = p_id and class = p_class and kind = 'quiz' for update;
    if a.id is null then return jsonb_build_object('allowed', false, 'reason', 'That quiz isn''t in this class.'); end if;
    select * into old from quizzes where assignment = a.id;
    begun := exists (select 1 from quiz_attempts where assignment = a.id);
  end if;
  for i in select * from jsonb_array_elements(p_items) loop
    n := n + 1;
    iid := case when coalesce(i ->> 'id', '') ~ '^q[0-9]{1,4}$' and not (i ->> 'id') = any (ids) then i ->> 'id' else 'q' || (1000 + n) end;
    ids := ids || iid;
    if i ? 'draw' then
      select * into b from question_banks where id::text = i -> 'draw' ->> 'bank';
      if not _bank_seen(b) then return jsonb_build_object('allowed', false, 'reason', format('Question %s draws from a bank that isn''t on your list.', n)); end if;
      if coalesce(i -> 'draw' ->> 'count', '') !~ '^[1-9][0-9]{0,2}$' or coalesce(i -> 'draw' ->> 'points', '1') !~ '^[0-9]{1,4}(\.[0-9]{1,2})?$'
         or (i -> 'draw' ->> 'count')::int > (select count(*) from questions x where x.bank = b.id and x.retired_at is null) then
        return jsonb_build_object('allowed', false, 'reason', format('"%s" doesn''t have that many questions to draw.', b.title));
      end if;
      items_ := items_ || jsonb_build_object('id', iid, 'draw', jsonb_build_object('bank', b.id, 'title', b.title, 'count', (i -> 'draw' ->> 'count')::int, 'points', coalesce(i -> 'draw' ->> 'points', '1')::numeric));
      std := std || array(select distinct s::uuid from questions x, jsonb_array_elements_text(x.question -> 'standards') s where x.bank = b.id and x.retired_at is null);
    else
      r := _question_read(i);
      if r ? 'reason' then return jsonb_build_object('allowed', false, 'reason', format('Question %s: %s', n, r ->> 'reason'), 'question', n); end if;
      -- A question from a bank brings its files; anything else is a file this teacher can open
      q := null; if coalesce(i ->> 'from', '') ~ '^[0-9a-f-]{36}$' then select x.* into q from questions x join question_banks y on y.id = x.bank where x.id = (i ->> 'from')::uuid and _bank_seen(y); end if;
      f := _adopt_files(r -> 'question' -> 'files', p_class, q.id is not null and q.question -> 'files' = r -> 'question' -> 'files');
      if f is null then return jsonb_build_object('allowed', false, 'reason', format('Question %s has a file that isn''t there. Add it again.', n), 'question', n); end if;
      items_ := items_ || (r -> 'question' || jsonb_strip_nulls(jsonb_build_object('id', iid, 'files', f, 'from', q.id)));
      std := std || array(select s::uuid from jsonb_array_elements_text(r -> 'question' -> 'standards') s);
    end if;
  end loop;
  if _quiz_points(items_) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'At least one question has to be worth something.'); end if;
  if begun and exists (
      select 1 from (select o ->> 'id' id, coalesce(o ->> 'kind', 'draw') k, o -> 'draw' d, (select jsonb_agg(c ->> 'id' order by c ->> 'id') from jsonb_array_elements(o -> 'choices') c) c from jsonb_array_elements(old.items) o) x
      full join (select o ->> 'id' id, coalesce(o ->> 'kind', 'draw') k, o -> 'draw' d, (select jsonb_agg(c ->> 'id' order by c ->> 'id') from jsonb_array_elements(o -> 'choices') c) c from jsonb_array_elements(items_) o) y on y.id = x.id
      where x.id is null or y.id is null or x.k <> y.k or x.c is distinct from y.c or x.d is distinct from y.d) then
    return jsonb_build_object('allowed', false, 'reason', 'Students have started this quiz. You can still fix wording, answers and points, but not add, remove or swap questions. Copy it to make another.');
  end if;
  std := array(select distinct s from unnest(std) s);
  r := save_assignment(p_class, p_title, p_instructions, p_category, coalesce(p_points, _quiz_points(items_)), null, due, std, coalesce(p_publish, false), null, p_id, 'online');
  if not (r ->> 'allowed')::boolean then return r; end if;
  aid := (r ->> 'id')::uuid;
  update assignments set kind = 'quiz' where id = aid;
  insert into quizzes (assignment, items, minutes, attempts, keep, shuffle_questions, shuffle_choices, show, code)
  values (aid, items_, mins, tries, case when p_settings ->> 'keep' = 'latest' then 'latest' else 'highest' end, coalesce((p_settings ->> 'shuffle_questions')::boolean, false),
          coalesce((p_settings ->> 'shuffle_choices')::boolean, false), case when p_settings ->> 'show' in ('answers', 'answers_after_due') then p_settings ->> 'show' else 'score' end,
          nullif(left(trim(p_settings ->> 'code'), 40), ''))
  on conflict (assignment) do update set items = excluded.items, minutes = excluded.minutes, attempts = excluded.attempts, keep = excluded.keep, shuffle_questions = excluded.shuffle_questions,
    shuffle_choices = excluded.shuffle_choices, show = excluded.show, code = excluded.code, updated_at = now();
  if begun then     -- the key or the points changed: every try already turned in is marked again
    for t in select id from quiz_attempts where assignment = aid loop perform _attempt_correct(t.id); end loop;
  end if;
  return jsonb_build_object('allowed', true, 'id', aid, 'points', coalesce(p_points, _quiz_points(items_)), 'due_at', r ->> 'due_at', 'marked_again', case when begun then (select count(*) from quiz_attempts where assignment = aid and submitted_at is not null) end);
exception when invalid_text_representation or numeric_value_out_of_range then
  return jsonb_build_object('allowed', false, 'reason', 'A setting can''t be read. Check the time limit and the number of tries.');
end $$;

create or replace function quiz_editor(p_assignment uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare a assignments; z quizzes;
begin
  select * into a from assignments where id = p_assignment and kind = 'quiz';
  if a.id is null or not _teaches(a.class) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers open a quiz''s questions.'); end if;
  select * into z from quizzes where assignment = a.id;
  return jsonb_build_object('allowed', true, 'id', a.id, 'class', a.class, 'title', a.title, 'instructions', a.instructions, 'points', a.points, 'due_at', a.due_at, 'status', a.status,
    'category', (select name from grading_categories where id = a.category), 'items', z.items, 'question_points', _quiz_points(z.items),
    'settings', jsonb_build_object('minutes', z.minutes, 'attempts', z.attempts, 'keep', z.keep, 'shuffle_questions', z.shuffle_questions, 'shuffle_choices', z.shuffle_choices, 'show', z.show, 'code', z.code),
    'begun', (select count(distinct student) from quiz_attempts where assignment = a.id));
end $$;

-- The quizzes of the classes a person teaches
create or replace function my_quizzes() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not has_capability(me, 'learning.class.teach') then return jsonb_build_object('allowed', false, 'reason', 'Quizzes are for teachers.'); end if;
  return jsonb_build_object('allowed', true, 'quizzes', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'class', c.id, 'class_name', c.name, 'title', a.title, 'status', a.status, 'due_at', a.due_at,
      'points', a.points, 'questions', (select coalesce(sum(case when i ? 'draw' then (i -> 'draw' ->> 'count')::int else 1 end), 0) from jsonb_array_elements(z.items) i), 'minutes', z.minutes,
      'students', (select count(*) from class_enrollments e where e.class = c.id and (e.ends_on is null or e.ends_on >= current_date)),
      'done', (select count(distinct t.student) from quiz_attempts t where t.assignment = a.id and t.submitted_at is not null),
      'to_mark', (select count(*) from quiz_attempts t where t.assignment = a.id and t.submitted_at is not null and t.waiting > 0),
      'average', (select round(avg(g.score / nullif(a.points, 0)) * 100) from grades g where g.assignment = a.id and g.score is not null)) order by a.created_at desc), '[]')
    from assignments a join classes c on c.id = a.class join quizzes z on z.assignment = a.id where c.status = 'active' and _teaches(c.id, me)));
end $$;

-- ---------------------------------------------------------------- taking it
create or replace function _attempt_json(t quiz_attempts, p_keys boolean) returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_object('id', t.id, 'number', t.number, 'started_at', t.started_at, 'closes_at', t.closes_at,
    'seconds_left', case when t.closes_at is not null and t.submitted_at is null then greatest(0, extract(epoch from t.closes_at - now())::int) end, 'submitted_at', t.submitted_at, 'ran_out', t.ran_out, 'waiting', t.waiting,
    'score', t.score, 'possible', t.possible, 'answers', case when p_keys then t.answers else
      (select coalesce(jsonb_object_agg(q ->> 'id', _answer_coded(q, t.answers -> (q ->> 'id'), true)), '{}') from jsonb_array_elements(t.paper) q where t.answers ? (q ->> 'id')) end,
    'questions', (select jsonb_agg(case when p_keys then (q - 'salt') || jsonb_build_object('mark', t.marks -> (q ->> 'id')) else _question_shown(q) end order by n) from jsonb_array_elements(t.paper) with ordinality x(q, n)))
$$;

create or replace function _quiz_grade(p_assignment uuid, p_student uuid) returns void
language plpgsql security definer set search_path = public as $$
declare a assignments; z quizzes; t quiz_attempts; g grades; maxl int := coalesce((select (value #>> '{}')::int from settings where key = 'lms_mastery_levels'), 4); lv jsonb; rel timestamptz; waits boolean;
begin
  select * into a from assignments where id = p_assignment;
  select * into z from quizzes where assignment = a.id;
  waits := exists (select 1 from quiz_attempts where assignment = a.id and student = p_student and submitted_at is not null and waiting > 0);
  if waits then return; end if;            -- nothing counts until every answer is marked
  select * into t from quiz_attempts where assignment = a.id and student = p_student and submitted_at is not null
   order by case when z.keep = 'highest' then score / nullif(possible, 0) end desc nulls last, number desc limit 1;
  if t.id is null then return; end if;
  select * into g from grades where assignment = a.id and student = p_student;
  if g.id is not null and g.source = 'teacher' and (g.score is not null or g.excused) then      -- the teacher's own score stands
    update submissions set state = 'returned' where assignment = a.id and student = p_student and state = 'submitted' and submitted_at <= g.graded_at;
    return;
  end if;
  select jsonb_object_agg(s, greatest(1, round(got / nullif(of_, 0) * maxl))) into lv from (
    select s, sum(coalesce((t.marks -> (q ->> 'id') ->> 'points')::numeric, 0)) got, sum((q ->> 'points')::numeric) of_
      from jsonb_array_elements(t.paper) q, jsonb_array_elements_text(q -> 'standards') s where s::uuid = any (a.standards) group by s) x where of_ > 0;
  rel := case when (select value #>> '{}' from settings where key = 'lms_grade_release') = 'manual' then a.grades_released_at else now() end;
  insert into grades (assignment, student, score, standard_levels, graded_by, graded_at, released_at, source)
  values (a.id, p_student, case when a.points is not null then round(t.score / nullif(t.possible, 0) * a.points, 2) end, coalesce(lv, '{}'), a.created_by, now(), rel, 'key')
  on conflict (org_id, assignment, student) do update set score = excluded.score, standard_levels = excluded.standard_levels, missing = false, graded_at = now(), source = 'key',
    released_at = coalesce(grades.released_at, excluded.released_at);
  update submissions set state = 'returned', updated_at = now() where assignment = a.id and student = p_student and state = 'submitted';
  perform _publish('learning.grade.entered', jsonb_build_object('assignment', a.id, 'student', p_student, 'released', rel is not null), null);
end $$;

-- Mark a try with the key on its own paper. Marks a teacher gave stay.
create or replace function _attempt_mark(p_attempt uuid) returns void
language plpgsql security definer set search_path = public as $$
declare t quiz_attempts; q jsonb; f numeric; m jsonb := '{}'; w int := 0; old jsonb;
begin
  select * into t from quiz_attempts where id = p_attempt for update;
  for q in select * from jsonb_array_elements(t.paper) loop
    old := t.marks -> (q ->> 'id');
    if old ->> 'by' = 'teacher' then m := m || jsonb_build_object(q ->> 'id', old || jsonb_build_object('points', least((old ->> 'points')::numeric, (q ->> 'points')::numeric))); continue; end if;
    f := _mark_answer(q, t.answers -> (q ->> 'id'));
    if f is null then w := w + 1; else m := m || jsonb_build_object(q ->> 'id', jsonb_build_object('points', round(f * (q ->> 'points')::numeric, 2), 'by', 'key')); end if;
  end loop;
  update quiz_attempts set marks = m, waiting = w, possible = (select sum((x ->> 'points')::numeric) from jsonb_array_elements(t.paper) x),
    score = (select coalesce(sum((e.value ->> 'points')::numeric), 0) from jsonb_each(m) e) where id = t.id;
end $$;

-- After a teacher fixes a question: the paper takes the fixed key, points and words, and the try is marked again
create or replace function _attempt_correct(p_attempt uuid) returns void
language plpgsql security definer set search_path = public as $$
declare t quiz_attempts; z quizzes;
begin
  select * into t from quiz_attempts where id = p_attempt for update;
  select * into z from quizzes where assignment = t.assignment;
  update quiz_attempts set paper = (select jsonb_agg(coalesce(
      (select q || jsonb_build_object('answer', i -> 'answer', 'points', i -> 'points', 'prompt', i -> 'prompt', 'feedback', i -> 'feedback', 'standards', i -> 'standards')
              || case when i ? 'partial' then jsonb_build_object('partial', i -> 'partial') else '{}'::jsonb end || case when i ? 'exact_case' then jsonb_build_object('exact_case', i -> 'exact_case') else '{}'::jsonb end
              || case when i ? 'choices' then jsonb_build_object('choices', (select jsonb_agg(coalesce((select w from jsonb_array_elements(i -> 'choices') w where w ->> 'id' = c ->> 'id'), c) order by k)
                                                                             from jsonb_array_elements(q -> 'choices') with ordinality y(c, k))) else '{}'::jsonb end
              || case when i ? 'options' then jsonb_build_object('options', (select jsonb_agg(coalesce((select w from jsonb_array_elements(i -> 'options') w where w ->> 'id' = c ->> 'id'), c) order by k)
                                                                             from jsonb_array_elements(q -> 'options') with ordinality y(c, k))) else '{}'::jsonb end
         from jsonb_array_elements(z.items) i where i ->> 'id' = q ->> 'id' and not i ? 'draw'), q) order by n) from jsonb_array_elements(t.paper) with ordinality x(q, n))
   where id = t.id;
  if t.submitted_at is not null then perform _attempt_mark(t.id); perform _quiz_grade(t.assignment, t.student); end if;
end $$;

create or replace function _attempt_close(p_attempt uuid, p_ran_out boolean) returns void
language plpgsql security definer set search_path = public as $$
declare t quiz_attempts; is_late boolean; s submissions; due timestamptz; at timestamptz;
begin
  select * into t from quiz_attempts where id = p_attempt for update;
  if t.submitted_at is not null then return; end if;
  at := case when p_ran_out then t.closes_at else now() end;
  due := _due_for(t.assignment, t.student); is_late := due is not null and t.started_at > due;     -- started in time is in time
  update quiz_attempts set submitted_at = at, ran_out = p_ran_out where id = t.id;
  insert into submissions (assignment, student, state, submitted_at, late, attempt, receipt)
  values (t.assignment, t.student, 'submitted', at, is_late, t.number, encode(sha256(convert_to(t.id::text || t.answers::text || at::text, 'UTF8')), 'hex'))
  on conflict (org_id, assignment, student) do update set state = 'submitted', submitted_at = excluded.submitted_at, late = excluded.late, attempt = excluded.attempt, receipt = excluded.receipt, updated_at = now()
  returning * into s;
  perform _publish('learning.work.submitted', jsonb_build_object('assignment', t.assignment, 'student', t.student, 'late', is_late), null);
  perform _attempt_mark(t.id);
  perform _quiz_grade(t.assignment, t.student);
end $$;

-- Tries whose time is up are turned in with what was saved: when anyone looks, and every ten minutes
create or replace function _quiz_time_sweep(p_assignment uuid default null, p_student uuid default null) returns int
language plpgsql security definer set search_path = public as $$
declare t record; n int := 0;
begin
  for t in select id from quiz_attempts where submitted_at is null and closes_at < now() - interval '1 minute'
             and (p_assignment is null or assignment = p_assignment) and (p_student is null or student = p_student) loop
    perform _attempt_close(t.id, true); n := n + 1;
  end loop;
  return n;
end $$;
create or replace function quiz_time_sweep_all() returns int
language plpgsql security definer set search_path to 'public' as $$
declare o uuid; n int := 0;
begin
  for o in select id from organizations loop
    perform set_config('k12.org', o::text, true);
    n := n + _quiz_time_sweep();
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;
select cron.schedule('quiz-time-sweep', '*/10 * * * *', 'select public.quiz_time_sweep_all()');

create or replace function _tries_allowed(p_assignment uuid, p_student uuid) returns int language sql stable security definer set search_path = public as $$
  select z.attempts + coalesce((select extra_attempts from assignment_overrides where assignment = p_assignment and student = p_student), 0) from quizzes z where z.assignment = p_assignment
$$;

-- The quiz's front page for a student: the rules, their tries, and what they may see of each
create or replace function my_quiz(p_assignment uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id(); a assignments; z quizzes; used int; allowed_ int; due timestamptz; keys boolean; pct int; ov assignment_overrides; may boolean; why text;
begin
  select * into a from assignments where id = p_assignment and kind = 'quiz';
  if me is null or a.id is null or not _visible(a) or not _enrolled(a.class, me) then return jsonb_build_object('allowed', false, 'reason', 'This quiz isn''t open to you.'); end if;
  perform _quiz_time_sweep(a.id, me);
  select * into z from quizzes where assignment = a.id;
  select * into ov from assignment_overrides where assignment = a.id and student = me;
  select count(*) into used from quiz_attempts where assignment = a.id and student = me;
  allowed_ := _tries_allowed(a.id, me); due := _due_for(a.id, me);
  select percent into pct from class_extra_time where class = a.class and student = me;
  why := case when exists (select 1 from quiz_attempts where assignment = a.id and student = me and submitted_at is null) then null
              when a.status = 'closed' then 'This quiz is closed.' when used >= allowed_ then 'You have used every try.'
              when due < now() and not a.late_allowed then 'The due date has passed. Talk to your teacher.' end;
  -- Never the key to someone who can still take it: not with a try open, nor with one left
  keys := why is not null and _grade_released(a.id, me) and (z.show = 'answers' or (z.show = 'answers_after_due' and due < now()));
  return jsonb_build_object('allowed', true, 'id', a.id, 'class', a.class, 'title', a.title, 'instructions', a.instructions, 'points', a.points, 'due_at', due,
    'minutes', case when z.minutes is not null then ceil(z.minutes * (1 + coalesce(pct, 0) / 100.0)) + coalesce(ov.extra_minutes, 0) end,
    'questions', (select coalesce(sum(case when i ? 'draw' then (i -> 'draw' ->> 'count')::int else 1 end), 0) from jsonb_array_elements(z.items) i),
    'tries', allowed_, 'used', used, 'keep', z.keep, 'needs_code', z.code is not null, 'may_start', why is null, 'why_not', why,
    'open', (select _attempt_json(t, false) from quiz_attempts t where t.assignment = a.id and t.student = me and t.submitted_at is null),
    'grade', case when _grade_released(a.id, me) then (select jsonb_build_object('score', g.score, 'feedback', g.feedback) from grades g where g.assignment = a.id and g.student = me) end,
    'attempts', (select coalesce(jsonb_agg(case when keys then _attempt_json(t, true)
        else jsonb_build_object('id', t.id, 'number', t.number, 'started_at', t.started_at, 'submitted_at', t.submitted_at, 'ran_out', t.ran_out, 'waiting', t.waiting) end
        || case when not _grade_released(a.id, me) then '{}'::jsonb when t.waiting = 0 then jsonb_build_object('score', t.score, 'possible', t.possible) else '{}'::jsonb end order by t.number desc), '[]')
      from quiz_attempts t where t.assignment = a.id and t.student = me and t.submitted_at is not null));
end $$;

create or replace function start_quiz(p_assignment uuid, p_code text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id(); a assignments; z quizzes; t quiz_attempts; i jsonb; q jsonb; paper_ jsonb := '[]'; used int; due timestamptz; k int; r record; mins numeric; seen uuid[] := '{}';
begin
  select * into a from assignments where id = p_assignment and kind = 'quiz';
  if me is null or a.id is null or not _visible(a) or not _enrolled(a.class, me) then return jsonb_build_object('allowed', false, 'reason', 'This quiz isn''t open to you.'); end if;
  perform _quiz_time_sweep(a.id, me);
  select * into t from quiz_attempts where assignment = a.id and student = me and submitted_at is null;
  if t.id is not null then return jsonb_build_object('allowed', true, 'attempt', _attempt_json(t, false), 'resumed', true); end if;
  select * into z from quizzes where assignment = a.id for update;
  if a.status = 'closed' then return jsonb_build_object('allowed', false, 'reason', 'This quiz is closed.'); end if;
  if coalesce(jsonb_array_length(z.items), 0) = 0 then return jsonb_build_object('allowed', false, 'reason', 'This quiz has no questions yet.'); end if;
  select count(*) into used from quiz_attempts where assignment = a.id and student = me;
  if used >= _tries_allowed(a.id, me) then return jsonb_build_object('allowed', false, 'reason', 'You have used every try.'); end if;
  due := _due_for(a.id, me);
  if due < now() and not a.late_allowed then return jsonb_build_object('allowed', false, 'reason', 'The due date has passed. Talk to your teacher.'); end if;
  if z.code is not null and lower(trim(coalesce(p_code, ''))) <> lower(z.code) then return jsonb_build_object('allowed', false, 'needs_code', true, 'reason', case when coalesce(trim(p_code), '') = '' then 'Your teacher will give you the code.' else 'That isn''t the code.' end); end if;
  for i in select x from jsonb_array_elements(z.items) with ordinality e(x, n) order by case when z.shuffle_questions then random() else n end loop
    if i ? 'draw' then
      k := 0;
      for r in select x.id, x.question from questions x where x.bank = (i -> 'draw' ->> 'bank')::uuid and x.retired_at is null and not x.id = any (seen) order by random() limit (i -> 'draw' ->> 'count')::int loop
        k := k + 1; seen := seen || r.id;
        paper_ := paper_ || jsonb_build_array(r.question || jsonb_build_object('id', (i ->> 'id') || '-' || k, 'from', r.id, 'points', i -> 'draw' -> 'points',
          'files', _adopt_files(r.question -> 'files', a.class, true)));
      end loop;
    else paper_ := paper_ || jsonb_build_array(i); end if;
  end loop;
  if paper_ = '[]' then return jsonb_build_object('allowed', false, 'reason', 'This quiz has no questions ready yet. Tell your teacher.'); end if;
  -- Mixed up now, so this student's order stays the same each time they come back
  paper_ := (select jsonb_agg(p || jsonb_build_object('salt', gen_random_uuid()) || case when p ->> 'kind' = 'order' or (z.shuffle_choices and p ->> 'kind' in ('choice', 'multi')) then jsonb_build_object('choices', _mixed(p -> 'choices'))
                                       when p ->> 'kind' = 'match' then jsonb_build_object('options', _mixed(p -> 'options')) else '{}'::jsonb end order by n)
               from jsonb_array_elements(paper_) with ordinality e(p, n));
  mins := ceil(z.minutes * (1 + coalesce((select percent from class_extra_time where class = a.class and student = me), 0) / 100.0))
          + coalesce((select extra_minutes from assignment_overrides where assignment = a.id and student = me), 0);
  insert into quiz_attempts (assignment, student, number, paper, closes_at) values (a.id, me, used + 1, paper_, now() + make_interval(mins => mins::int)) returning * into t;
  insert into submissions (assignment, student) values (a.id, me) on conflict (org_id, assignment, student) do nothing;
  return jsonb_build_object('allowed', true, 'attempt', _attempt_json(t, false));
exception when unique_violation then      -- pressed twice
  select * into t from quiz_attempts where assignment = p_assignment and student = me and submitted_at is null;
  return jsonb_build_object('allowed', true, 'attempt', _attempt_json(t, false), 'resumed', true);
end $$;

create or replace function _answers_in(t quiz_attempts, p_answers jsonb) returns jsonb language sql immutable set search_path = public as $$
  select t.answers || coalesce((select jsonb_object_agg(e.key, _answer_coded(q, e.value, false)) from jsonb_each(case when jsonb_typeof(p_answers) = 'object' then p_answers else '{}' end) e
     join jsonb_array_elements(t.paper) q on q ->> 'id' = e.key where length(e.value::text) <= 60000), '{}')
$$;
create or replace function save_quiz_answers(p_attempt uuid, p_answers jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t quiz_attempts; me uuid := current_student_id();
begin
  select * into t from quiz_attempts where id = p_attempt and student = me for update;
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'That isn''t your quiz.'); end if;
  if t.submitted_at is not null then return jsonb_build_object('allowed', false, 'reason', 'This try is turned in.', 'closed', true); end if;
  if t.closes_at < now() - interval '30 seconds' then
    perform _attempt_close(t.id, true);
    return jsonb_build_object('allowed', false, 'reason', 'Time is up. What you had saved is turned in.', 'closed', true);
  end if;
  update quiz_attempts set answers = _answers_in(t, p_answers) where id = t.id;
  return jsonb_build_object('allowed', true, 'saved_at', now(), 'seconds_left', case when t.closes_at is not null then greatest(0, extract(epoch from t.closes_at - now())::int) end);
end $$;
create or replace function hand_in_quiz(p_attempt uuid, p_answers jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare t quiz_attempts; me uuid := current_student_id(); shown boolean;
begin
  select * into t from quiz_attempts where id = p_attempt and student = me for update;
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'That isn''t your quiz.'); end if;
  if t.submitted_at is null then
    if t.closes_at is null or t.closes_at >= now() - interval '30 seconds' then update quiz_attempts set answers = _answers_in(t, p_answers) where id = t.id; end if;
    perform _attempt_close(t.id, coalesce(t.closes_at < now(), false));
  end if;
  select * into t from quiz_attempts where id = p_attempt;
  shown := _grade_released(t.assignment, me) and t.waiting = 0;
  return jsonb_build_object('allowed', true, 'submitted_at', t.submitted_at, 'waiting', t.waiting, 'ran_out', t.ran_out, 'score', case when shown then t.score end, 'possible', case when shown then t.possible end,
    'receipt', (select left(receipt, 12) from submissions where assignment = t.assignment and student = me));
end $$;

-- What a student or family has been given in a class: files on work they can see, on updates, on pages that are open, and on
-- this student's own quiz papers. Families read the pages only when the teacher shares them (as in family_class_page).
create or replace function _class_file_shown(f learning_files, p_student uuid, p_family boolean) returns boolean
language sql stable security definer set search_path = public as $$
  with w as (select jsonb_build_array(jsonb_build_object('id', f.id)) x)
  select exists (select 1 from assignments a, w where a.class = f.class and _visible(a) and a.files @> x)
      or exists (select 1 from class_updates u, w where u.class = f.class and u.removed_at is null and u.files @> x)
      or ((not p_family or (select family_page from classes where id = f.class)) and exists (select 1 from class_items i, w where i.class = f.class and i.files @> x and _item_open(i)))
      or (not p_family and exists (select 1 from quiz_attempts t join assignments a on a.id = t.assignment, w
                                    where a.class = f.class and t.student = p_student and t.paper @> jsonb_build_array(jsonb_build_object('files', x))))
$$;

-- ---------------------------------------------------------------- the teacher tries it first: nothing is saved
create or replace function preview_quiz(p_assignment uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare a assignments; z quizzes;
begin
  select * into a from assignments where id = p_assignment and kind = 'quiz';
  if a.id is null or not (_teaches(a.class) or _campus_learning(a.class, 'learning.campus.view')) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers and campus leaders preview its quizzes.'); end if;
  select * into z from quizzes where assignment = a.id;
  return jsonb_build_object('allowed', true, 'title', a.title, 'instructions', a.instructions, 'minutes', z.minutes, 'questions',
    (select jsonb_agg(q order by n, k) from (
       select n, 0::bigint k, _question_shown(i || case when i ->> 'kind' = 'order' then jsonb_build_object('choices', (select jsonb_agg(c order by md5(c ->> 'id' || a.id::text)) from jsonb_array_elements(i -> 'choices') c))
                                   when i ->> 'kind' = 'match' then jsonb_build_object('options', (select jsonb_agg(c order by md5(c ->> 'id' || a.id::text)) from jsonb_array_elements(i -> 'options') c)) else '{}'::jsonb end) q
         from jsonb_array_elements(z.items) with ordinality e(i, n) where not i ? 'draw'
       union all
       select e.n, d.k, _question_shown(d.question || jsonb_build_object('id', d.id, 'points', i -> 'draw' -> 'points')) from jsonb_array_elements(z.items) with ordinality e(i, n)
         cross join lateral (select x.id, x.question, row_number() over (order by x.position) k from questions x where x.bank = (i -> 'draw' ->> 'bank')::uuid and x.retired_at is null order by x.position limit (i -> 'draw' ->> 'count')::int) d
        where i ? 'draw') s));
end $$;
create or replace function check_quiz_preview(p_assignment uuid, p_answers jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare a assignments; z quizzes;
begin
  select * into a from assignments where id = p_assignment and kind = 'quiz';
  if a.id is null or not (_teaches(a.class) or _campus_learning(a.class, 'learning.campus.view')) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers and campus leaders preview its quizzes.'); end if;
  select * into z from quizzes where assignment = a.id;
  return (select jsonb_build_object('allowed', true, 'score', coalesce(sum(round(f * pts, 2)), 0), 'possible', sum(pts), 'waiting', count(*) filter (where f is null),
             'marks', jsonb_object_agg(id, jsonb_build_object('points', round(f * pts, 2), 'of', pts, 'answer', q -> 'answer', 'feedback', q -> 'feedback')))
    from (select q, id, pts, _mark_answer(q, p_answers -> id) f from (
      select i q, i ->> 'id' id, (i ->> 'points')::numeric pts from jsonb_array_elements(z.items) i where not i ? 'draw'
      union all
      select d.question, d.id::text, (i -> 'draw' ->> 'points')::numeric from jsonb_array_elements(z.items) i
        cross join lateral (select x.id, x.question from questions x where x.bank = (i -> 'draw' ->> 'bank')::uuid and x.retired_at is null order by x.position limit (i -> 'draw' ->> 'count')::int) d where i ? 'draw') y) w);
end $$;

-- ---------------------------------------------------------------- results
create or replace function quiz_results(p_assignment uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; z quizzes; viewer text;
begin
  select * into a from assignments where id = p_assignment and kind = 'quiz';
  viewer := case when a.id is null then null when _teaches(a.class) then 'teacher' when _campus_learning(a.class, 'learning.campus.view') then 'campus' end;
  if viewer is null then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers and its campus leaders see a quiz''s results.'); end if;
  if viewer = 'campus' then
    if not record_notice_pass('student') then return jsonb_build_object('allowed', false, 'reason', 'Open the student records notice first.'); end if;
    perform write_audit('learning.work.view', 'Allowed', format('quiz results %s (campus walkthrough)', a.id));
  end if;
  select * into z from quizzes where assignment = a.id;
  return jsonb_build_object('allowed', true, 'viewer', viewer, 'id', a.id, 'class', a.class, 'class_name', (select name from classes where id = a.class), 'title', a.title, 'points', a.points, 'due_at', a.due_at, 'status', a.status,
    'tries', z.attempts, 'keep', z.keep, 'minutes', z.minutes, 'question_points', _quiz_points(z.items),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'state', _work_state(a.id, s.id), 'score', g.score, 'source', g.source,
        'extra_time', (select percent from class_extra_time x where x.class = a.class and x.student = s.id),
        'attempts', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'number', t.number, 'started_at', t.started_at, 'submitted_at', t.submitted_at, 'ran_out', t.ran_out, 'score', t.score, 'possible', t.possible, 'waiting', t.waiting) order by t.number), '[]')
                       from quiz_attempts t where t.assignment = a.id and t.student = s.id)) order by s.last_name, s.first_name), '[]')
      from class_enrollments e join students s on s.id = e.student left join grades g on g.assignment = a.id and g.student = s.id
     where e.class = a.class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)),
    -- each question over every student's kept or latest marked try
    'questions', (with t as (select distinct on (student) * from quiz_attempts where assignment = a.id and submitted_at is not null
                               order by student, case when z.keep = 'highest' then score / nullif(possible, 0) end desc nulls last, number desc),
        q as (select t.student, x.q, x.n, coalesce(x.q ->> 'from', x.q ->> 'id') k, t.answers -> (x.q ->> 'id') ans, (t.marks -> (x.q ->> 'id') ->> 'points')::numeric got
                from t, jsonb_array_elements(t.paper) with ordinality x(q, n))
      select coalesce(jsonb_agg(j order by srt, k), '[]') from (
        select k, coalesce(min(i.n), 9999) srt, jsonb_build_object('id', k, 'number', min(i.n), 'kind', min(q.q ->> 'kind'), 'prompt', min(q.q ->> 'prompt'), 'answered', count(*), 'waiting', count(*) filter (where got is null),
            'percent', round(avg(got / nullif((q.q ->> 'points')::numeric, 0)) * 100),
            'teks', (select coalesce(jsonb_agg(distinct s.code), '[]') from standards s where (array_agg(q.q -> 'standards'))[1] ? s.id::text),
            'choices', case when min(q.q ->> 'kind') in ('choice', 'multi', 'true_false') then coalesce((
               select jsonb_agg(jsonb_build_object('text', c ->> 'text', 'right', (array_agg(q.q -> 'answer'))[1] @> to_jsonb(c ->> 'id') or (array_agg(q.q -> 'answer'))[1] = to_jsonb(c ->> 'id'),
                    'count', (select count(*) from q q2 where q2.k = q.k and (q2.ans @> to_jsonb(c ->> 'id') or q2.ans = to_jsonb(c ->> 'id')))))
                 from jsonb_array_elements((array_agg(q.q -> 'choices'))[1]) c), '[]')
              || case when min(q.q ->> 'kind') = 'true_false' then (select jsonb_agg(jsonb_build_object('text', initcap(v), 'right', (array_agg(q.q ->> 'answer'))[1] = v, 'count', (select count(*) from q q2 where q2.k = q.k and q2.ans #>> '{}' = v))) from unnest(array['true', 'false']) v) else '[]'::jsonb end end,
            'common_wrong', case when min(q.q ->> 'kind') in ('blank', 'number') then (select jsonb_agg(jsonb_build_object('text', w, 'count', c)) from (
               select q2.ans #>> '{}' w, count(*) c from q q2 where q2.k = q.k and q2.got < (q2.q ->> 'points')::numeric and q2.ans is not null group by 1 order by 2 desc, 1 limit 3) y) end) j
          from q left join lateral (select n from jsonb_array_elements(z.items) with ordinality e(it, n) where it ->> 'id' = q.q ->> 'id' or it ->> 'id' = split_part(q.q ->> 'id', '-', 1)) i on true group by k) r),
    'teks', (with t as (select distinct on (student) * from quiz_attempts where assignment = a.id and submitted_at is not null
                          order by student, case when z.keep = 'highest' then score / nullif(possible, 0) end desc nulls last, number desc)
      select coalesce(jsonb_agg(jsonb_build_object('code', s.code, 'statement', s.statement, 'percent', p, 'questions', c) order by s.code), '[]') from (
        select st, round(sum(coalesce((t.marks -> (q ->> 'id') ->> 'points')::numeric, 0)) / nullif(sum((q ->> 'points')::numeric), 0) * 100) p, count(distinct q ->> 'id') c
          from t, jsonb_array_elements(t.paper) q, jsonb_array_elements_text(q -> 'standards') st group by st) x join standards s on s.id::text = x.st),
    -- what still needs a person, question by question
    'to_mark', (select coalesce(jsonb_agg(jsonb_build_object('attempt', t.id, 'question', q ->> 'id', 'prompt', q ->> 'prompt', 'points', q -> 'points', 'guide', q ->> 'feedback', 'student', s.id,
        'name', s.last_name || ', ' || s.first_name, 'answer', t.answers -> (q ->> 'id')) order by q ->> 'id', s.last_name, s.first_name), '[]')
      from quiz_attempts t join students s on s.id = t.student, jsonb_array_elements(t.paper) q
     where t.assignment = a.id and t.submitted_at is not null and t.waiting > 0 and not t.marks ? (q ->> 'id')));
end $$;
create or replace function quiz_attempt(p_attempt uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t quiz_attempts; cls uuid; viewer text;
begin
  select * into t from quiz_attempts where id = p_attempt;
  select class into cls from assignments where id = t.assignment;
  viewer := case when cls is null then null when _teaches(cls) then 'teacher' when _campus_learning(cls, 'learning.campus.view') and record_notice_pass('student') then 'campus' end;
  if viewer is null then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers and its campus leaders see a student''s answers.'); end if;
  if viewer = 'campus' then perform write_audit('learning.work.view', 'Allowed', format('quiz try %s (campus walkthrough)', t.id)); end if;
  return jsonb_build_object('allowed', true, 'viewer', viewer, 'student', (select last_name || ', ' || first_name from students where id = t.student), 'attempt', _attempt_json(t, true));
end $$;
select _mark_reading('quiz_results(uuid)'), _mark_reading('quiz_attempt(uuid)');

create or replace function score_quiz_answer(p_attempt uuid, p_question text, p_points numeric, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t quiz_attempts; cls uuid; q jsonb;
begin
  select * into t from quiz_attempts where id = p_attempt for update;
  select class into cls from assignments where id = t.assignment;
  if t.id is null or not _teaches(cls) then return refuse('learning.quiz.score', 'Only the class''s teachers mark its quizzes.', p_attempt::text); end if;
  if t.submitted_at is null then return jsonb_build_object('allowed', false, 'reason', 'That try isn''t turned in yet.'); end if;
  select x into q from jsonb_array_elements(t.paper) x where x ->> 'id' = p_question;
  if q is null then return jsonb_build_object('allowed', false, 'reason', 'That question isn''t on this try.'); end if;
  if p_points is null or p_points < 0 or p_points > (q ->> 'points')::numeric then return jsonb_build_object('allowed', false, 'reason', format('Give 0 to %s points.', q ->> 'points')); end if;
  update quiz_attempts set marks = marks || jsonb_build_object(p_question, jsonb_strip_nulls(jsonb_build_object('points', p_points, 'by', 'teacher', 'note', left(nullif(trim(p_note), ''), 1000)))) where id = t.id;
  perform _attempt_mark(t.id);
  perform _quiz_grade(t.assignment, t.student);
  return jsonb_build_object('allowed', true, 'waiting', (select waiting from quiz_attempts where id = t.id), 'score', (select score from quiz_attempts where id = t.id));
end $$;

create or replace function allow_quiz_try(p_assignment uuid, p_student uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments;
begin
  select * into a from assignments where id = p_assignment and kind = 'quiz';
  if a.id is null or not _teaches(a.class) then return refuse('learning.quiz.another_try', 'Only the class''s teachers give another try.', p_assignment::text); end if;
  if not _enrolled(a.class, p_student) then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.'); end if;
  if _tries_allowed(a.id, p_student) is null then return jsonb_build_object('allowed', false, 'reason', 'This quiz already allows as many tries as they like.'); end if;
  insert into assignment_overrides (assignment, student, kind, set_by, extra_attempts) values (a.id, p_student, 'other', current_person_id(), 1)
  on conflict (org_id, assignment, student) do update set extra_attempts = coalesce(assignment_overrides.extra_attempts, 0) + 1, set_by = excluded.set_by, set_at = now();
  return jsonb_build_object('allowed', true, 'tries', _tries_allowed(a.id, p_student));
end $$;
create or replace function set_extra_time(p_class uuid, p_student uuid, p_percent int) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _teaches(p_class) then return refuse('learning.extra_time.set', 'Only the class''s teachers set extra time.', p_class::text); end if;
  if not _enrolled(p_class, p_student) then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.'); end if;
  if coalesce(p_percent, 0) = 0 then delete from class_extra_time where class = p_class and student = p_student; return jsonb_build_object('allowed', true, 'removed', true); end if;
  if p_percent not between 1 and 300 then return jsonb_build_object('allowed', false, 'reason', 'Extra time is 1 to 300 percent.'); end if;
  insert into class_extra_time (class, student, percent, set_by) values (p_class, p_student, p_percent, current_person_id())
  on conflict (org_id, class, student) do update set percent = excluded.percent, set_by = excluded.set_by, set_at = now();
  return jsonb_build_object('allowed', true);
exception when sqlstate 'P0001' then return refuse('learning.extra_time.set', sqlerrm, p_student::text);
end $$;

-- A score the teacher types is the teacher's, and a quiz's key never writes over it
do $$
declare def text := pg_get_functiondef('grade_work(uuid,uuid,numeric,text,jsonb,boolean,boolean,jsonb)'::regprocedure); a text := 'graded_by = excluded.graded_by, graded_at = now(),';
begin
  if position(a in def) = 0 then raise exception '0402: grade_work is not the function this migration expects'; end if;
  execute replace(def, a, a || E'\n    source = ''teacher'',');
end $$;

revoke all on function _as_number(text), _same_words(text), _question_read(jsonb), _mark_answer(jsonb, jsonb), _question_shown(jsonb), _mixed(jsonb), _adopt_files(jsonb, uuid, boolean), _bank_seen(question_banks),
  _quiz_points(jsonb), _attempt_json(quiz_attempts, boolean), _quiz_grade(uuid, uuid), _attempt_mark(uuid), _attempt_correct(uuid), _attempt_close(uuid, boolean), _quiz_time_sweep(uuid, uuid), quiz_time_sweep_all(),
  _tries_allowed(uuid, uuid), _answers_in(quiz_attempts, jsonb), _code(text, text), _coded(text, jsonb), _answer_coded(jsonb, jsonb, boolean) from public, anon, authenticated;
select _hand_functions_to_app();
