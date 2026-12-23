-- Courses for staff: Human Resources writes a short course (things to read, questions to answer), people take it on the
-- website or their phone, and finishing it counts for the required training it is tied to.
-- Work order: docs/work-orders/2026-12-23-staff-courses.md
--   select my_staff_courses();
--   select start_staff_course(course);  select do_course_step(course, step, choice);
-- A course here is the district's own words. Where the law asks for a program somebody else has to approve, HR leaves the
-- course untied, and the completion still comes from that program.

create table staff_courses (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  about       text,
  minutes     int,
  requirement text,                                              -- training_requirements.id, when finishing counts for it
  pass_mark   int not null default 80 check (pass_mark between 0 and 100),
  status      text not null default 'Draft' check (status in ('Draft', 'Open', 'Closed')),
  created_by  uuid references people(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table staff_course_steps (
  id       uuid primary key default gen_random_uuid(),
  course   uuid not null references staff_courses(id) on delete cascade,
  seq      int not null,
  kind     text not null check (kind in ('read', 'check')),
  title    text not null,                                        -- the heading, or the question itself
  body     text, link text,
  choices  jsonb, answer int, why text                           -- a check: its choices, which one is right (from 1), and what to say after
);
create table staff_course_tries (
  id          uuid primary key default gen_random_uuid(),
  course      uuid not null references staff_courses(id),
  person      uuid not null references people(id),
  started_at  timestamptz not null default now(),
  done        jsonb not null default '{}',                       -- step -> {"choice": 2}, or {} for a page read. Right or not is worked out from the key, so a corrected key counts
  score       int, passed boolean, finished_at timestamptz
);
select _org_table(t) from unnest(array['staff_courses', 'staff_course_steps', 'staff_course_tries']::regclass[]) t;
select _legal_hold_guard_on('staff_course_tries'::regclass);
create index on staff_course_steps (course, seq);
create index on staff_course_tries (person, course, started_at desc);
create index on staff_course_tries (course, finished_at);
create unique index staff_course_tries_open on staff_course_tries (org_id, course, person) where finished_at is null;
revoke all on staff_courses, staff_course_steps, staff_course_tries from authenticated, anon;

-- ------------------------------------------------------------------ Human Resources writes it
create or replace function staff_courses_overview() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _hr_at_least(1) then return jsonb_build_object('allowed', false, 'reason', 'Staff courses are kept by Human Resources.'); end if;
  return jsonb_build_object('allowed', true, 'can_edit', _hr_at_least(2),
    'courses', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title, 'about', c.about, 'minutes', c.minutes, 'status', c.status, 'pass_mark', c.pass_mark,
        'requirement', (select title from training_requirements where id = c.requirement), 'pages', (select count(*) from staff_course_steps where course = c.id and kind = 'read'), 'questions', (select count(*) from staff_course_steps where course = c.id and kind = 'check'),
        'finished', (select count(distinct person) from staff_course_tries where course = c.id and passed), 'taking', (select count(*) from staff_course_tries where course = c.id and finished_at is null)) order by c.status = 'Closed', c.title), '[]') from staff_courses c),
    'requirements', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', title) order by title), '[]') from training_requirements where active));
end $$;
create or replace function staff_course_edit(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _hr_at_least(2) then return jsonb_build_object('allowed', false, 'reason', 'HR (Specialist or above) writes staff courses.'); end if;
  return coalesce((select jsonb_build_object('allowed', true, 'id', c.id, 'title', c.title, 'about', c.about, 'minutes', c.minutes, 'requirement', c.requirement, 'pass_mark', c.pass_mark, 'status', c.status, 'updated_at', c.updated_at,
      'steps', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', s.id, 'kind', s.kind, 'title', s.title, 'body', s.body, 'link', s.link, 'choices', s.choices, 'answer', s.answer, 'why', s.why)) order by s.seq), '[]') from staff_course_steps s where s.course = c.id))
    from staff_courses c where c.id = p_id), jsonb_build_object('allowed', false, 'reason', 'No such course.'));
end $$;
-- The whole course at once: p has title, about, minutes, requirement, pass_mark and steps, in order. A step keeps its id, so
-- someone partway through keeps their place when the course is corrected. p.updated_at is the one the course was opened
-- with: a screen left open can't write over what someone else changed since.
create or replace function save_staff_course(p_id uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare c staff_courses; s jsonb; n int := 0; id_ uuid := p_id; keep uuid[] := '{}'; sid uuid; ch text[]; bad text;
begin
  if not _hr_at_least(2) then return refuse('people.course.save', 'HR (Specialist or above) writes staff courses.', p ->> 'title'); end if;
  if coalesce(trim(p ->> 'title'), '') = '' or length(p ->> 'title') > 200 then return jsonb_build_object('allowed', false, 'reason', 'A course needs a title of up to 200 letters.'); end if;
  if nullif(p ->> 'requirement', '') is not null and not exists (select 1 from training_requirements where id = p ->> 'requirement') then return jsonb_build_object('allowed', false, 'reason', 'Pick a training from the list.'); end if;
  if coalesce((p ->> 'pass_mark')::int, 80) not between 0 and 100 or coalesce((p ->> 'minutes')::int, 1) not between 1 and 600 then return jsonb_build_object('allowed', false, 'reason', 'The pass mark is 0 to 100, and a course takes 1 to 600 minutes.'); end if;
  if jsonb_array_length(case when jsonb_typeof(p -> 'steps') = 'array' then p -> 'steps' else '[]' end) > 100 then return jsonb_build_object('allowed', false, 'reason', 'Up to 100 pages and questions.'); end if;
  if id_ is not null then
    select * into c from staff_courses where id = id_ for update;
    if c.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such course.'); end if;
    if (p ->> 'updated_at')::timestamptz is distinct from c.updated_at then return jsonb_build_object('allowed', false, 'reason', 'Someone changed this course while you had it open. Open it again, then make your change.'); end if;
  end if;
  for s in select * from jsonb_array_elements(coalesce(p -> 'steps', '[]')) loop
    n := n + 1;
    ch := array(select trim(x) from jsonb_array_elements_text(case when jsonb_typeof(s -> 'choices') = 'array' then s -> 'choices' else '[]' end) x where trim(x) <> '');
    bad := case when coalesce(trim(s ->> 'title'), '') = '' then 'needs a title' when s ->> 'kind' is null or s ->> 'kind' not in ('read', 'check') then 'is neither a page nor a question'
      when coalesce(trim(s ->> 'link'), '') <> '' and _web_links(jsonb_build_array(jsonb_build_object('url', s ->> 'link'))) is null then 'has a link that isn''t a web address'
      when s ->> 'kind' = 'read' and coalesce(trim(s ->> 'body'), '') = '' and coalesce(trim(s ->> 'link'), '') = '' then 'needs words or a link'
      when length(s ->> 'body') > 20000 then 'is too long'
      when s ->> 'kind' = 'check' and cardinality(ch) not between 2 and 6 then 'needs two to six choices'
      when s ->> 'kind' = 'check' and coalesce((s ->> 'answer')::int, 0) not between 1 and cardinality(ch) then 'needs its right answer marked' end;
    if bad is not null then return jsonb_build_object('allowed', false, 'reason', format('%s %s %s.', case s ->> 'kind' when 'check' then 'Question' else 'Page' end, n, bad)); end if;
  end loop;
  if n = 0 and c.status = 'Open' then return jsonb_build_object('allowed', false, 'reason', 'People are taking this course. Close it before emptying it.'); end if;
  if id_ is null then insert into staff_courses (title, created_by) values (trim(p ->> 'title'), current_person_id()) returning id into id_; end if;
  update staff_courses set title = trim(p ->> 'title'), updated_at = clock_timestamp(), about = nullif(trim(p ->> 'about'), ''), minutes = (p ->> 'minutes')::int, requirement = nullif(p ->> 'requirement', ''), pass_mark = coalesce((p ->> 'pass_mark')::int, 80) where id = id_;
  n := 0;
  for s in select * from jsonb_array_elements(coalesce(p -> 'steps', '[]')) loop
    n := n + 1; sid := null;
    ch := array(select trim(x) from jsonb_array_elements_text(case when jsonb_typeof(s -> 'choices') = 'array' then s -> 'choices' else '[]' end) x where trim(x) <> '');
    if s ->> 'id' ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then
      update staff_course_steps set seq = n, kind = s ->> 'kind', title = trim(s ->> 'title'), body = nullif(trim(s ->> 'body'), ''), link = nullif(trim(s ->> 'link'), ''), choices = case when s ->> 'kind' = 'check' then to_jsonb(ch) end,
        answer = case when s ->> 'kind' = 'check' then (s ->> 'answer')::int end, why = nullif(trim(s ->> 'why'), '') where id = (s ->> 'id')::uuid and course = id_ and id <> all (keep) returning id into sid;
    end if;
    if sid is null then
      insert into staff_course_steps (course, seq, kind, title, body, link, choices, answer, why) values (id_, n, s ->> 'kind', trim(s ->> 'title'), nullif(trim(s ->> 'body'), ''), nullif(trim(s ->> 'link'), ''),
        case when s ->> 'kind' = 'check' then to_jsonb(ch) end, case when s ->> 'kind' = 'check' then (s ->> 'answer')::int end, nullif(trim(s ->> 'why'), '')) returning id into sid;
    end if;
    keep := keep || sid;
  end loop;
  delete from staff_course_steps where course = id_ and id <> all (keep);
  perform write_audit('people.course.save', 'Allowed', trim(p ->> 'title'));
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create or replace function set_staff_course_status(p_id uuid, p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _hr_at_least(2) then return refuse('people.course.status', 'HR (Specialist or above) opens staff courses.', p_id::text); end if;
  if p_status is null or p_status not in ('Open', 'Closed') then return jsonb_build_object('allowed', false, 'reason', 'A course is opened or closed.'); end if;
  if p_status = 'Open' and not exists (select 1 from staff_course_steps where course = p_id) then return jsonb_build_object('allowed', false, 'reason', 'Add a page or a question first.'); end if;
  update staff_courses set status = p_status, updated_at = clock_timestamp() where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such course.'); end if;
  perform write_audit('people.course.status', 'Allowed', format('%s %s', p_id, p_status));
  return jsonb_build_object('allowed', true);
end $$;
-- Who has finished and who is partway. Scores are HR's to see; a question's answers are nobody's.
create or replace function staff_course_people(p_id uuid, p_find text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _hr_at_least(1) then return jsonb_build_object('allowed', false, 'reason', 'Staff courses are kept by Human Resources.'); end if;
  return (with latest as (select distinct on (t.person) t.* from staff_course_tries t where t.course = p_id order by t.person, t.passed is true desc, t.started_at desc),
    named as (select l.*, p.full_name, p.title job from latest l join people p on p.id = l.person where coalesce(trim(p_find), '') = '' or p.full_name ilike '%' || replace(replace(trim(p_find), '%', ''), '_', '') || '%'),
    page as (select * from named order by passed is true, full_name limit 200)              -- who still has to finish comes first
    select jsonb_build_object('allowed', true, 'title', (select title from staff_courses where id = p_id), 'total', (select count(*) from named),
      'people', (select coalesce(jsonb_agg(jsonb_build_object('person', g.person, 'name', g.full_name, 'title', g.job, 'status', case when g.finished_at is null then 'Taking it' when g.passed then 'Finished' else 'Below the pass mark' end,
        'on', coalesce(g.finished_at, g.started_at), 'score', g.score, 'tries', (select count(*) from staff_course_tries x where x.course = p_id and x.person = g.person)) order by g.passed is true, g.full_name), '[]') from page g)));
end $$;

-- ------------------------------------------------------------------ taking it
create or replace function my_staff_courses() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); req jsonb := '[]';
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Staff courses open for staff.'); end if;
  req := my_training();
  return jsonb_build_object('allowed', true, 'courses', (select coalesce(jsonb_agg(j order by late, title), '[]') from (
    select c.title, case when r.x is null then 2 when r.x ->> 'status' = 'Complete' then 3 when r.x ->> 'status' = 'Overdue' then 0 else 1 end late,
      jsonb_build_object('id', c.id, 'title', c.title, 'about', c.about, 'minutes', c.minutes, 'steps', (select count(*) from staff_course_steps where course = c.id),
        'done', (select count(*) from staff_course_steps s where s.course = c.id and o.done ? s.id::text), 'required', r.x is not null, 'due', case when r.x ->> 'status' <> 'Complete' then r.x ->> 'due' end, 'due_status', r.x ->> 'status',
        'finished_on', (select max(finished_at) from staff_course_tries where course = c.id and person = me and passed),
        'status', case when r.x ->> 'status' = 'Complete' or (r.x is null and exists (select 1 from staff_course_tries where course = c.id and person = me and passed)) then 'Finished' when o.id is not null then 'Started' else 'Not started' end) j
      from staff_courses c left join lateral (select x from jsonb_array_elements(req) x where x ->> 'id' = c.requirement limit 1) r on true
      left join staff_course_tries o on o.course = c.id and o.person = me and o.finished_at is null
     where c.status = 'Open') q));
end $$;
-- The course as the person sees it: a question says which choice is right only once it is answered.
create or replace function _course_for(p_id uuid, p_person uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'id', c.id, 'title', c.title, 'about', c.about, 'minutes', c.minutes, 'pass_mark', c.pass_mark, 'started', t.id is not null, 'finished', t.finished_at is not null, 'passed', t.passed, 'score', t.score, 'finished_at', t.finished_at,
    'steps', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', s.id, 'kind', s.kind, 'title', s.title, 'body', s.body, 'link', s.link, 'choices', s.choices, 'done', t.done ? s.id::text, 'chose', (t.done -> s.id::text ->> 'choice')::int,
        'right', (t.done -> s.id::text ->> 'choice')::int = s.answer, 'answer', case when t.done ? s.id::text then s.answer end, 'why', case when t.done ? s.id::text then s.why end)) order by s.seq), '[]') from staff_course_steps s where s.course = c.id))
    from staff_courses c left join lateral (select * from staff_course_tries x where x.course = c.id and x.person = p_person order by x.finished_at is not null, x.started_at desc limit 1) t on true where c.id = p_id
$$;
create or replace function staff_course(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null or not exists (select 1 from staff_courses where id = p_id and status = 'Open') then return jsonb_build_object('allowed', false, 'reason', 'That course isn''t open.'); end if;
  return _course_for(p_id, current_person_id());
end $$;
-- Marks a try whose every step is done, and records the training it counts for.
create or replace function _course_done(p_try uuid) returns void language plpgsql security definer set search_path = public as $$
declare t staff_course_tries; c staff_courses; asked int; got int; pct int; ok boolean;
begin
  select * into t from staff_course_tries where id = p_try and finished_at is null for update;
  select * into c from staff_courses where id = t.course;
  if t.id is null or exists (select 1 from staff_course_steps x where x.course = c.id and not t.done ? x.id::text) then return; end if;
  select count(*), count(*) filter (where (t.done -> x.id::text ->> 'choice')::int = x.answer) into asked, got from staff_course_steps x where x.course = c.id and x.kind = 'check';
  pct := case when asked = 0 then 100 else floor(100.0 * got / asked) end; ok := pct >= c.pass_mark;
  update staff_course_tries set score = pct, passed = ok, finished_at = now() where id = t.id;
  if ok and exists (select 1 from training_requirements where id = c.requirement) then
    insert into training_records (person, requirement, completed_on, source, external_id) values (t.person, c.requirement, (now() at time zone _tz())::date, 'K12 Stack course', 'course:' || t.id);
    perform write_audit('people.course.finish', 'Allowed', format('%s counts for %s', c.title, c.requirement));
  end if;
end $$;
-- Starts it, or starts again after a finish. A course already under way goes on from where it was. If Human
-- Resources took out the only step left, it finishes here.
create or replace function start_staff_course(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not exists (select 1 from staff_courses where id = p_id and status = 'Open') then return jsonb_build_object('allowed', false, 'reason', 'That course isn''t open.'); end if;
  insert into staff_course_tries (course, person) values (p_id, me) on conflict do nothing;
  perform _course_done(id) from staff_course_tries where course = p_id and person = me and finished_at is null;
  return _course_for(p_id, me);
end $$;
-- One page read, or one question answered. The first answer counts. The last step finishes the course.
create or replace function do_course_step(p_id uuid, p_step uuid, p_choice int default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c staff_courses; t staff_course_tries; s staff_course_steps;
begin
  select * into c from staff_courses where id = p_id and status = 'Open';
  if me is null or c.id is null then return jsonb_build_object('allowed', false, 'reason', 'That course isn''t open.'); end if;
  select * into t from staff_course_tries where course = p_id and person = me and finished_at is null for update;
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'Start the course first.'); end if;
  select * into s from staff_course_steps where id = p_step and course = p_id;
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'The course changed. Open it again.'); end if;
  if s.kind = 'check' and (p_choice is null or p_choice not between 1 and jsonb_array_length(s.choices)) then return jsonb_build_object('allowed', false, 'reason', 'Pick an answer.'); end if;
  if not t.done ? s.id::text then
    t.done := t.done || jsonb_build_object(s.id::text, case when s.kind = 'check' then jsonb_build_object('choice', p_choice) else '{}' end);
    update staff_course_tries set done = t.done where id = t.id;
  end if;
  perform _course_done(t.id);
  return _course_for(p_id, me);
end $$;

-- ------------------------------------------------------------------ the two menus
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'staff courses: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
select pg_temp.swap('_campus_app_may(text,text)', $x$  if p_screen in ('Sub jobs',$x$, $x$  if p_screen = 'My courses' then return true; end if;          -- substitutes too
  if p_screen in ('Sub jobs',$x$);
insert into app_menu_screens (stack, screen, needs) values
  ('hr', 'Staff courses', array[]::text[]),
  ('campus', 'My courses', array[]::text[]) on conflict do nothing;
select _register_app_screen('hr', 'Staff courses', 'Human Resources', 'Staff courses', 'text.book.closed', '_app_menu_may(text,text)', 55);
select _register_app_screen('campus', 'My courses', 'Employee', 'My courses', 'text.book.closed', '_campus_app_may(text,text)', 25);

-- A private copy of the demo gives every row a new id (0013). A try keeps step ids inside a list, so they move with it (0403)
select pg_temp.swap('_clone_learning_ids()', $x$'question_banks', 'questions']$x$, $x$'question_banks', 'questions', 'staff_course_steps']$x$);
create trigger a_clone_learning_ids before insert on staff_course_tries for each row when (current_setting('k12.cloning', true) = 'on') execute function _clone_learning_ids(done);
revoke all on function _course_for(uuid, uuid), _course_done(uuid) from public, anon, authenticated;
select _hand_functions_to_app();
