-- District tests: one test the curriculum office writes once and gives to every class of a course (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-district-tests-and-master-courses.md
--
-- The test itself is an ordinary quiz (0402) in a class with no campus, no term and no students (status 'district'), so the
-- same editor writes it, with banks, TEKS and pictures. Giving it puts a copy of that quiz in each class. A copy is an
-- ordinary quiz of that class: extra time, another day for one student, marking and the gradebook work as they always have.
-- While a copy is tied to the district test its teacher can't change its questions, rules or days. When the office fixes a
-- question or its key, every copy is fixed and every try already turned in is marked again.
--
-- It is not in a class average unless the office says so, and students see no result until the office releases them.
--
-- Results are counted, never listed by student. The office sees every campus, and a group with fewer than 5 marked papers is
-- hidden, along with the next smallest when that would give it away. A campus leader sees their own campus and a teacher
-- their own classes, whose students they may already open. Every opening by the office or a campus leader is logged.
--
-- Quizzes also gain something to read in front of several questions (kind 'passage'), as a reading test needs.
--
-- Big districts: giving a test, and marking again, work for a few seconds and leave the rest to the ten minute sweep (0402).

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'district tests: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ===========================================================================
-- 1. A class with nobody in it, for what the district writes
-- ===========================================================================
alter table classes drop constraint classes_status_check;
alter table classes add constraint classes_status_check check (status in ('active', 'archived', 'district'));
alter table classes alter column campus drop not null, alter column session drop not null;
alter table classes add constraint classes_place_check check (status = 'district' or (campus is not null and session is not null));

-- The people who write for the district are the teachers of such a class. With no campus, no leader and no list of a campus meets it.
create or replace function _teaches(p_class uuid, p_person uuid default null) returns boolean language sql stable security definer set search_path = public as $$
  select (exists (select 1 from class_staff s where s.class = p_class and s.person = coalesce(p_person, current_person_id())
                   and s.role in ('teacher', 'co_teacher', 'substitute') and s.starts_on <= current_date and (s.ends_on is null or s.ends_on >= current_date))
     and has_capability(coalesce(p_person, current_person_id()), 'learning.class.teach'))
      or (exists (select 1 from classes c where c.id = p_class and c.status = 'district') and has_capability(coalesce(p_person, current_person_id()), 'learning.content.manage'))
$$;
create or replace function _no_student_here() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from classes c where c.id = new.class and c.status = 'district') then raise exception 'The district''s own copy of a course has no students or teachers.'; end if;
  return new;
end $$;
create trigger no_student_here before insert or update of class on class_enrollments for each row execute function _no_student_here();
create trigger no_teacher_here before insert or update of class on class_staff for each row execute function _no_student_here();

create or replace function _district_class(p_course uuid, p_name text) returns uuid language sql security definer set search_path = public as $$
  insert into classes (course, name, status) values (p_course, p_name, 'district') returning id
$$;

-- ===========================================================================
-- 2. The test, where it goes, and each class's copy
-- ===========================================================================
create table district_tests (
  id          uuid primary key default gen_random_uuid(),
  assignment  uuid not null references assignments(id),     -- the quiz the office writes
  opens_at    timestamptz,
  closes_at   timestamptz,
  posted      boolean not null default true,                -- false: it arrives as a draft and the teacher posts it
  counts      boolean not null default false,               -- in the class average
  category    text,                                         -- the class category it goes in, when it counts
  given_at    timestamptz,
  given_by    uuid references people(id),
  giving      boolean not null default false,               -- classes are still getting their copy
  released_at timestamptz,                                  -- students and families see results from here on
  released_by uuid references people(id),
  put_away_at timestamptz,
  created_by  uuid not null references people(id),
  created_at  timestamptz not null default now(),
  check (closes_at > opens_at)
);
select _org_table('district_tests');
create unique index district_tests_quiz on district_tests (org_id, assignment);

create table district_test_courses (
  id     uuid primary key default gen_random_uuid(),
  test   uuid not null references district_tests(id),
  course uuid not null references courses(id)
);
select _org_table('district_test_courses');
create unique index district_test_courses_one on district_test_courses (org_id, test, course);

-- None: every campus
create table district_test_campuses (
  id     uuid primary key default gen_random_uuid(),
  test   uuid not null references district_tests(id),
  campus uuid not null references records(id)
);
select _org_table('district_test_campuses');
create unique index district_test_campuses_one on district_test_campuses (org_id, test, campus);

create table district_test_copies (
  assignment uuid primary key references assignments(id),
  test       uuid not null references district_tests(id),
  class      uuid not null references classes(id),
  given_at   timestamptz not null default now()
);
select _org_table('district_test_copies');
create unique index district_test_copies_one on district_test_copies (org_id, test, class);
create index on district_test_copies (class);

-- Tries still to be marked again after the office fixed a question
create table quiz_remarks (
  attempt  uuid primary key references quiz_attempts(id) on delete cascade,
  asked_at timestamptz not null default now()
);
select _org_table('quiz_remarks');

select _legal_hold_guard_on(t) from unnest(array['district_tests', 'district_test_courses', 'district_test_campuses', 'district_test_copies']::regclass[]) t;
revoke all on district_tests, district_test_courses, district_test_campuses, district_test_copies, quiz_remarks from authenticated, anon;

create or replace function _writes_curriculum() returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), 'learning.content.manage')
$$;
-- Why a teacher can't change this quiz, or null when it is their own
create or replace function _district_lock(p_assignment uuid) returns text language sql stable security definer set search_path = public as $$
  select 'This is a district test. Curriculum and Instruction set its questions, rules and days so they are the same in every class.'
    from district_test_copies where assignment = p_assignment
$$;
create or replace function _district_held(p_assignment uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from district_test_copies c join district_tests t on t.id = c.test where c.assignment = p_assignment and t.released_at is null)
$$;
-- A student has turned in, started, or been graded on it
create or replace function _work_begun(p_assignment uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from submissions where assignment = p_assignment) or exists (select 1 from grades where assignment = p_assignment)
      or exists (select 1 from quiz_attempts where assignment = p_assignment) or exists (select 1 from learning_files where assignment = p_assignment)
$$;
-- Work nobody has started goes away whole. False: something keeps it (a hold, a tool), and it stays.
create or replace function _drop_work(p_assignment uuid) returns boolean language plpgsql security definer set search_path = public as $$
begin
  if _work_begun(p_assignment) then return false; end if;
  delete from class_items where assignment = p_assignment;
  delete from work_comments where assignment = p_assignment;
  delete from assignment_overrides where assignment = p_assignment;
  delete from district_test_copies where assignment = p_assignment;
  delete from quizzes where assignment = p_assignment;
  delete from assignments where id = p_assignment;
  return true;
exception when foreign_key_violation or sqlstate 'P0001' then return false;
end $$;

-- ===========================================================================
-- 3. The office writes it and says where it goes
-- ===========================================================================
create or replace function _district_refuse(p_what text, p_ref text default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin return refuse(p_what, 'Only Curriculum and Instruction does this.', p_ref); end $$;

create or replace function create_district_test(p_title text, p_course uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); cls uuid; aid uuid; tid uuid; ttl text := left(trim(coalesce(p_title, '')), 200);
begin
  if not _writes_curriculum() then return _district_refuse('learning.district_test.save', p_title); end if;
  if ttl = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the test.'); end if;
  if not exists (select 1 from courses where id = p_course and active) then return jsonb_build_object('allowed', false, 'reason', 'Choose a course from the district''s list.'); end if;
  cls := _district_class(p_course, ttl);
  insert into assignments (class, title, points, status, created_by, submission_type, kind, late_allowed) values (cls, ttl, 0, 'draft', me, 'online', 'quiz', false) returning id into aid;
  insert into quizzes (assignment, attempts) values (aid, 1);
  insert into district_tests (assignment, created_by) values (aid, me) returning id into tid;
  insert into district_test_courses (test, course) values (tid, p_course);
  perform write_audit('learning.district_test.save', 'Allowed', format('test %s started', tid));
  return jsonb_build_object('allowed', true, 'id', tid, 'quiz', aid);
end $$;

-- The days, and what the scores do. Copies already in classes follow.
create or replace function save_district_test_days(p_test uuid, p_first date, p_opens text, p_last date, p_closes text, p_posted boolean default true, p_counts boolean default false, p_category text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t district_tests; a timestamptz; b timestamptz; cat text := left(nullif(trim(p_category), ''), 100);
begin
  select * into t from district_tests where id = p_test for update;
  if t.id is null or not _writes_curriculum() then return _district_refuse('learning.district_test.save', p_test::text); end if;
  if p_first is null or p_last is null or coalesce(p_opens, '') !~ '^([01]?[0-9]|2[0-3]):[0-5][0-9]' or coalesce(p_closes, '') !~ '^([01]?[0-9]|2[0-3]):[0-5][0-9]' then
    return jsonb_build_object('allowed', false, 'reason', 'Choose the day and time it opens, and the day and time it closes.');
  end if;
  a := (p_first + left(p_opens, 5)::time) at time zone _tz(); b := (p_last + left(p_closes, 5)::time) at time zone _tz();
  if b <= a then return jsonb_build_object('allowed', false, 'reason', 'It has to close after it opens.'); end if;
  if t.released_at is not null and b > now() then return jsonb_build_object('allowed', false, 'reason', 'Results are already released, so the test can''t open again.'); end if;
  if coalesce(p_counts, false) and cat is null then return jsonb_build_object('allowed', false, 'reason', 'Name the category it goes in, like Assessments.'); end if;
  update district_tests set opens_at = a, closes_at = b, posted = coalesce(p_posted, true), counts = coalesce(p_counts, false), category = case when p_counts then cat end where id = t.id;
  -- A teacher's own choice of category stays when it still counts
  update assignments x set publish_at = a, due_at = b, status = case when coalesce(p_posted, true) and x.status = 'draft' then 'published' else x.status end,
      category = case when coalesce(p_counts, false) then coalesce(case when t.category is not distinct from cat then x.category end, _category_like(c.class, cat)) end
    from district_test_copies c where c.test = t.id and x.id = c.assignment;
  perform write_audit('learning.district_test.save', 'Allowed', format('test %s from %s to %s, %s', t.id, a, b, case when p_counts then 'counts' else 'doesn''t count' end));
  return jsonb_build_object('allowed', true);
exception when check_violation then return jsonb_build_object('allowed', false, 'reason', 'It has to close after it opens.');
end $$;
create or replace function _category_like(p_class uuid, p_name text) returns uuid language sql stable security definer set search_path = public as $$
  select id from grading_categories where class = p_class and lower(trim(name)) = lower(trim(p_name)) order by id limit 1
$$;

-- A course or a campus, put on the list or taken off it. Classes that already have the test keep it.
create or replace function change_district_test_places(p_test uuid, p_course uuid default null, p_campus uuid default null, p_add boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t district_tests;
begin
  select * into t from district_tests where id = p_test for update;
  if t.id is null or not _writes_curriculum() then return _district_refuse('learning.district_test.save', p_test::text); end if;
  if p_course is not null then
    if p_add and not exists (select 1 from courses where id = p_course and active) then return jsonb_build_object('allowed', false, 'reason', 'Choose a course from the district''s list.'); end if;
    if not p_add and (select count(*) from district_test_courses where test = t.id) < 2 then return jsonb_build_object('allowed', false, 'reason', 'A district test is for at least one course.'); end if;
    if p_add then insert into district_test_courses (test, course) values (t.id, p_course) on conflict do nothing; else delete from district_test_courses where test = t.id and course = p_course; end if;
  elsif p_campus is not null then
    if p_add and not exists (select 1 from org_units where kind = 'campus' and location = p_campus) then return jsonb_build_object('allowed', false, 'reason', 'Choose a campus.'); end if;
    if p_add then insert into district_test_campuses (test, campus) values (t.id, p_campus) on conflict do nothing; else delete from district_test_campuses where test = t.id and campus = p_campus; end if;
  else return jsonb_build_object('allowed', false, 'reason', 'Choose a course or a campus.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 4. Giving it
-- ===========================================================================
-- The classes it is for that don't have it yet
create or replace function _district_test_waits(t district_tests) returns setof uuid language sql stable security definer set search_path = public as $$
  select c.id from classes c join academic_sessions s on s.id = c.session
   where c.status = 'active' and c.course in (select course from district_test_courses where test = t.id)
     and s.ends_on >= current_date and s.starts_on <= coalesce(t.closes_at, now())::date
     and (not exists (select 1 from district_test_campuses where test = t.id) or c.campus in (select campus from district_test_campuses where test = t.id))
     and not exists (select 1 from district_test_copies x where x.test = t.id and x.class = c.id)
   order by c.campus, c.id
$$;
create or replace function _district_give(p_test uuid, p_seconds numeric) returns int
language plpgsql security definer set search_path = public as $$
declare t district_tests; a assignments; z quizzes; c uuid; n int := 0; nid uuid; stop timestamptz := clock_timestamp() + make_interval(secs => p_seconds); left_ boolean := false; pics boolean;
begin
  select * into t from district_tests where id = p_test for update;
  select * into a from assignments where id = t.assignment;
  select * into z from quizzes where assignment = a.id;
  pics := exists (select 1 from jsonb_array_elements(z.items) i where jsonb_typeof(i -> 'files') = 'array' and i -> 'files' <> '[]');
  for c in select * from _district_test_waits(t) loop
    if clock_timestamp() > stop then left_ := true; exit; end if;
    insert into assignments (class, title, instructions, category, points, due_at, publish_at, status, standards, late_allowed, created_by, submission_type, kind)
    values (c, a.title, a.instructions, case when t.counts then _category_like(c, t.category) end, a.points, t.closes_at, t.opens_at, case when t.posted then 'published' else 'draft' end, a.standards, false,
            coalesce((select person from class_staff s where s.class = c and s.role = 'teacher' and (s.ends_on is null or s.ends_on >= current_date) order by s.starts_on, s.id limit 1), t.given_by), 'online', 'quiz') returning id into nid;
    insert into quizzes (assignment, items, minutes, attempts, keep, shuffle_questions, shuffle_choices, show, code)
    values (nid, case when pics then _items_for(z.items, c) else z.items end, z.minutes, z.attempts, z.keep, z.shuffle_questions, z.shuffle_choices, z.show, z.code);
    insert into district_test_copies (assignment, test, class) values (nid, t.id, c);
    if t.posted then perform _publish('learning.assignment.published', jsonb_build_object('assignment', nid, 'class', c, 'due_at', t.closes_at), null); end if;
    n := n + 1;
  end loop;
  update district_tests set giving = left_ where id = t.id and giving is distinct from left_;
  return n;
end $$;
-- The same questions with their pictures listed for another class, so its students can open them
create or replace function _items_for(p_items jsonb, p_class uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare i jsonb; out_ jsonb := '[]';
begin
  for i in select * from jsonb_array_elements(coalesce(p_items, '[]')) loop
    out_ := out_ || jsonb_build_array(case when jsonb_typeof(i -> 'files') = 'array' and i -> 'files' <> '[]' then i || jsonb_build_object('files', coalesce(_adopt_files(i -> 'files', p_class, true), '[]')) else i end);
  end loop;
  return out_;
end $$;

create or replace function give_district_test(p_test uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t district_tests; z quizzes; all_ int; n int;
begin
  select * into t from district_tests where id = p_test for update;
  if t.id is null or not _writes_curriculum() then return _district_refuse('learning.district_test.give', p_test::text); end if;
  select * into z from quizzes where assignment = t.assignment;
  if t.put_away_at is not null then return jsonb_build_object('allowed', false, 'reason', 'This test was put away.'); end if;
  if _quiz_points(z.items) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Write the questions first.'); end if;
  if t.opens_at is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the days first.'); end if;
  if t.closes_at <= now() then return jsonb_build_object('allowed', false, 'reason', 'Its last day has passed. Change the days first.'); end if;
  if t.released_at is not null then return jsonb_build_object('allowed', false, 'reason', 'Results are already released, so no other class can take it.'); end if;
  select count(*) into all_ from _district_test_waits(t);
  if all_ = 0 then return jsonb_build_object('allowed', false, 'reason', case when exists (select 1 from district_test_copies where test = t.id) then 'Every class of these courses at these campuses already has it.' else 'No class this year is on these courses at these campuses.' end); end if;
  update district_tests set given_at = coalesce(given_at, now()), given_by = current_person_id() where id = t.id;
  n := _district_give(t.id, 4);
  perform write_audit('learning.district_test.give', 'Allowed', format('test %s to %s classes', t.id, all_));
  return jsonb_build_object('allowed', true, 'given', n, 'waiting', all_ - n, 'say', _n_words(n, 'class has it.', 'classes have it.') || case when all_ > n then format(' The other %s get it within about 20 minutes.', all_ - n) else '' end);
end $$;

-- What the office changed reaches every copy. p_mark: a question changed, so tries already turned in are marked again.
create or replace function _district_sync(p_quiz uuid, p_mark boolean) returns void
language plpgsql security definer set search_path = public as $$
declare t district_tests; a assignments; z quizzes; pics boolean;
begin
  select * into t from district_tests where assignment = p_quiz;
  if t.id is null then return; end if;
  select * into a from assignments where id = p_quiz;
  select * into z from quizzes where assignment = p_quiz;
  pics := exists (select 1 from jsonb_array_elements(z.items) i where jsonb_typeof(i -> 'files') = 'array' and i -> 'files' <> '[]');
  update classes set name = a.title where id = a.class;
  update assignments set status = 'draft', due_at = null, category = null where id = a.id;      -- the office's own copy is never posted
  update assignments x set title = a.title, instructions = a.instructions, points = a.points, standards = a.standards from district_test_copies c where c.test = t.id and x.id = c.assignment;
  update quizzes q set items = case when pics then _items_for(z.items, c.class) else z.items end, minutes = z.minutes, attempts = z.attempts, keep = z.keep, shuffle_questions = z.shuffle_questions,
         shuffle_choices = z.shuffle_choices, show = z.show, code = z.code, updated_at = now() from district_test_copies c where c.test = t.id and q.assignment = c.assignment;
  if p_mark then
    insert into quiz_remarks (attempt) select x.id from quiz_attempts x join district_test_copies c on c.assignment = x.assignment where c.test = t.id on conflict (attempt) do update set asked_at = now();
    perform _remark_some(4);
  end if;
end $$;
create or replace function _remark_some(p_seconds numeric) returns int language plpgsql security definer set search_path = public as $$
declare x uuid; n int := 0; stop timestamptz := clock_timestamp() + make_interval(secs => p_seconds);
begin
  for x in select r.attempt from quiz_remarks r order by r.asked_at for update skip locked loop
    exit when clock_timestamp() > stop;
    perform _attempt_correct(x);
    delete from quiz_remarks where attempt = x;
    n := n + 1;
  end loop;
  return n;
end $$;
-- What didn't fit in a few seconds, every ten minutes with the quizzes whose time ran out (0402)
create or replace function _district_sweep() returns int language plpgsql security definer set search_path = public as $$
declare x uuid; n int := 0;
begin
  for x in select id from district_tests where giving and put_away_at is null and closes_at > now() loop n := n + _district_give(x, 30); end loop;
  if exists (select 1 from quiz_remarks) then n := n + _remark_some(30); end if;
  return n;
end $$;
select pg_temp.swap('quiz_time_sweep_all()', 'n := n + _quiz_time_sweep();', 'n := n + _quiz_time_sweep() + _district_sweep();');
-- It goes through every district, and k12_app sees none before one is chosen. So the list is read as whoever runs the job (the
-- database's own timer, which nobody signed in can be), and each district's work still runs as k12_app inside that district.
alter function quiz_time_sweep_all() security invoker;

-- From one class: gone when nobody has started it; otherwise it stays as that teacher's own quiz and leaves the district's results
create or replace function take_back_district_test(p_test uuid, p_class uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c district_test_copies; gone boolean;
begin
  if not _writes_curriculum() then return _district_refuse('learning.district_test.take_back', p_test::text); end if;
  select * into c from district_test_copies where test = p_test and class = p_class;
  if c.assignment is null then return jsonb_build_object('allowed', false, 'reason', 'That class doesn''t have this test.'); end if;
  gone := _drop_work(c.assignment);
  if not gone then delete from district_test_copies where assignment = c.assignment; end if;
  perform write_audit('learning.district_test.take_back', 'Allowed', format('test %s class %s %s', p_test, p_class, case when gone then 'removed' else 'left with the teacher' end));
  return jsonb_build_object('allowed', true, 'say', case when gone then 'Taken back. Nobody had started it.' else 'Students had started it, so it stays in the class as the teacher''s own quiz. It is out of the district''s results.' end);
exception when sqlstate 'P0001' then return refuse('learning.district_test.take_back', sqlerrm, p_test::text);
end $$;

create or replace function release_district_results(p_test uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t district_tests; n int; wait_ int; last_ timestamptz;
begin
  select * into t from district_tests where id = p_test for update;
  if t.id is null or not _writes_curriculum() then return _district_refuse('learning.district_test.release', p_test::text); end if;
  if t.given_at is null then return jsonb_build_object('allowed', false, 'reason', 'No class has this test yet.'); end if;
  if t.released_at is not null then return jsonb_build_object('allowed', false, 'reason', 'Results are already released.'); end if;
  if t.closes_at > now() then return jsonb_build_object('allowed', false, 'reason', format('The test is open until %s. Release results after that, so no class sees them early.', _gc_when(t.closes_at))); end if;
  -- Releasing shows the right answers, so students a teacher gave more days finish first
  select count(distinct o.student), max(o.due_at) into n, last_ from district_test_copies c join assignment_overrides o on o.assignment = c.assignment join classes k on k.id = c.class
   where c.test = t.id and k.status = 'active' and o.due_at > now() and _enrolled(c.class, o.student) and not exists (select 1 from quiz_attempts x where x.assignment = c.assignment and x.student = o.student and x.submitted_at is not null);
  if n > 0 then return jsonb_build_object('allowed', false, 'reason', format('%s more days, until %s. Release results after that, so nobody sees the answers early.', _n_words(n, 'student has', 'students have'), _gc_when(last_))); end if;
  select count(*) into wait_ from quiz_attempts x join district_test_copies c on c.assignment = x.assignment where c.test = t.id and x.submitted_at is not null and x.waiting > 0;
  update district_tests set released_at = now(), released_by = current_person_id() where id = t.id;
  update assignments x set grades_released_at = coalesce(x.grades_released_at, now()) from district_test_copies c where c.test = t.id and x.id = c.assignment;
  update grades g set released_at = now() from district_test_copies c where c.test = t.id and g.assignment = c.assignment and g.released_at is null;
  get diagnostics n = row_count;
  perform _publish('learning.grades.released', jsonb_build_object('assignment', c.assignment, 'count', (select count(*) from grades g where g.assignment = c.assignment)), null) from district_test_copies c where c.test = t.id;
  perform write_audit('learning.district_test.release', 'Allowed', format('test %s, %s results, %s still to mark', t.id, n, wait_));
  return jsonb_build_object('allowed', true, 'released', n, 'say', format('%s released.', _n_words(n, 'result', 'results')) || case when wait_ > 0 then format(' %s when a teacher has marked them.', _n_words(wait_, 'more shows', 'more show')) else '' end);
end $$;

create or replace function put_away_district_test(p_test uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _writes_curriculum() then return _district_refuse('learning.district_test.save', p_test::text); end if;
  if exists (select 1 from district_tests t join district_test_copies c on c.test = t.id where t.id = p_test and t.given_at is not null and t.released_at is null and t.closes_at <= now()) then
    return jsonb_build_object('allowed', false, 'reason', 'Release the results first. Students can''t see them once the test is put away.'); end if;
  update district_tests set put_away_at = now(), giving = false where id = p_test and put_away_at is null and (given_at is null or closes_at <= now());
  if not found then return jsonb_build_object('allowed', false, 'reason', 'A test that classes still have open stays on the list.'); end if;
  perform write_audit('learning.district_test.save', 'Allowed', format('test %s put away', p_test));
  return jsonb_build_object('allowed', true);
end $$;

-- When it counts, the class's teacher says which of their categories it goes in
create or replace function set_district_test_category(p_assignment uuid, p_category uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) or _district_lock(a.id) is null then return refuse('learning.district_test.category', 'Only the class''s teachers choose its category.', p_assignment::text); end if;
  if not (select t.counts from district_test_copies c join district_tests t on t.id = c.test where c.assignment = a.id) then return jsonb_build_object('allowed', false, 'reason', 'This test isn''t in class averages.'); end if;
  if not exists (select 1 from grading_categories where id = p_category and class = a.class) then return jsonb_build_object('allowed', false, 'reason', 'Choose one of this class''s categories.'); end if;
  update assignments set category = p_category where id = a.id;
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 5. Everywhere a teacher could change a copy, or let its results out
-- ===========================================================================
select pg_temp.swap('save_quiz(uuid,text,jsonb,jsonb,text,text,numeric,date,boolean,uuid)', $x$ return jsonb_build_object('allowed', false, 'reason', 'That quiz isn''t in this class.'); end if;$x$,
  $x$ return jsonb_build_object('allowed', false, 'reason', 'That quiz isn''t in this class.'); end if;
    if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;$x$);
select pg_temp.swap('save_quiz(uuid,text,jsonb,jsonb,text,text,numeric,date,boolean,uuid)', $x$begun := exists (select 1 from quiz_attempts where assignment = a.id);$x$,
  $x$begun := exists (select 1 from quiz_attempts where assignment = a.id) or exists (select 1 from district_tests d join district_test_copies c on c.test = d.id join quiz_attempts x on x.assignment = c.assignment where d.assignment = a.id);$x$);
select pg_temp.swap('save_quiz(uuid,text,jsonb,jsonb,text,text,numeric,date,boolean,uuid)', $x$  return jsonb_build_object('allowed', true, 'id', aid, 'points'$x$, $x$  perform _district_sync(aid, begun and old.items is distinct from items_);      -- a district test's copies (0680)
  return jsonb_build_object('allowed', true, 'id', aid, 'points'$x$);
select pg_temp.swap('save_quiz(uuid,text,jsonb,jsonb,text,text,numeric,date,boolean,uuid)', $x$(select count(*) from quiz_attempts where assignment = aid and submitted_at is not null)$x$,
  $x$(select count(*) from quiz_attempts where submitted_at is not null and (assignment = aid or assignment in (select c.assignment from district_tests d join district_test_copies c on c.test = d.id where d.assignment = aid)))$x$);
select pg_temp.swap('save_assignment(uuid,text,text,text,numeric,timestamp with time zone,date,uuid[],boolean,timestamp with time zone,uuid,text)', $x$  if coalesce(trim(p_title), '') = '' then$x$,
  $x$  if p_id is not null and _district_lock(p_id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(p_id)); end if;
  if coalesce(trim(p_title), '') = '' then$x$);
select pg_temp.swap('set_assignment_files(uuid,jsonb,jsonb)', $x$  f := _class_files($x$, $x$  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;
  f := _class_files($x$);
select pg_temp.swap('set_assignment_rubric(uuid,uuid)', $x$  if exists (select 1 from grades where assignment = a.id and rubric$x$, $x$  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;
  if exists (select 1 from grades where assignment = a.id and rubric$x$);
select pg_temp.swap('set_assignment_students(uuid,uuid[])', $x$  if p_students is null then$x$, $x$  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', 'A district test goes to everyone in the class. Excuse a student who doesn''t take it.'); end if;
  if p_students is null then$x$);
select pg_temp.swap('release_grades(uuid)', $x$  update assignments set grades_released_at$x$, $x$  if _district_held(a.id) then return jsonb_build_object('allowed', false, 'reason', 'This is a district test. Curriculum and Instruction releases its results to every class at once.'); end if;
  update assignments set grades_released_at$x$);
select pg_temp.swap('grade_work(uuid,uuid,numeric,text,jsonb,boolean,boolean,jsonb)', 'then a.grades_released_at else now() end;', E'then a.grades_released_at else now() end;\n  if _district_held(a.id) then rel := null; end if;');
select pg_temp.swap('_quiz_grade(uuid,uuid)', 'then a.grades_released_at else now() end;', E'then a.grades_released_at else now() end;\n  if _district_held(a.id) then rel := null; end if;');
-- A class that is copied doesn't take the district's test along
select pg_temp.swap('copy_class(uuid,uuid,integer)', 'from assignments where class = p_from order by created_at loop', 'from assignments where class = p_from and _district_lock(id) is null order by created_at loop');
-- Whoever could give someone another try can read what a copy is
create or replace function _district_tie(p_assignment uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('role', 'copy', 'test', test, 'reason', _district_lock(p_assignment), 'released', not _district_held(p_assignment)) from district_test_copies where assignment = p_assignment),
                  (select jsonb_build_object('role', 'test', 'test', t.id, 'classes', (select count(*) from district_test_copies c where c.test = t.id)) from district_tests t where t.assignment = p_assignment))
$$;
select pg_temp.swap('quiz_editor(uuid)', $x$'begun', (select count(distinct student) from quiz_attempts where assignment = a.id));$x$,
  $x$'district', _district_tie(a.id), 'begun', (select count(distinct (assignment, student)) from quiz_attempts where assignment = a.id or assignment in (select c.assignment from district_tests t join district_test_copies c on c.test = t.id where t.assignment = a.id)));$x$);
select pg_temp.swap('_quiz_results_body(uuid)', $x$'tries', z.attempts, 'keep', z.keep,$x$, $x$'district', _district_tie(a.id), 'tries', z.attempts, 'keep', z.keep,$x$);
select pg_temp.swap('my_quizzes()', $x$'title', a.title, 'status', a.status,$x$, $x$'title', a.title, 'district', _district_lock(a.id) is not null, 'status', a.status,$x$);

-- ===========================================================================
-- 6. Something to read in front of several questions
-- ===========================================================================
-- A ninth kind, 'passage': words or a picture, no points and no answer. The questions after it, up to the next one, are
-- about it, so a quiz that mixes its questions keeps each passage with its own.
select pg_temp.swap('_question_read(jsonb)', $x$'match', 'order', 'essay')$x$, $x$'match', 'order', 'essay', 'passage')$x$);
select pg_temp.swap('_question_read(jsonb)', $x$  if q ->> 'points' is not null then$x$, $x$  if k = 'passage' then
    return jsonb_build_object('question', jsonb_build_object('kind', k, 'prompt', prompt_, 'points', 0, 'answer', null, 'standards', '[]'::jsonb, 'files', coalesce(q -> 'files', '[]'), 'feedback', ''));
  end if;
  if q ->> 'points' is not null then$x$);
select pg_temp.swap('_mark_answer(jsonb,jsonb)', $x$  if k = 'essay' then return null; end if;$x$, $x$  if k = 'passage' then return 0; end if;
  if k = 'essay' then return null; end if;$x$);
select pg_temp.swap('save_questions(uuid,jsonb,boolean)', $x$n := n + 1; r := _question_read(q);$x$, $x$n := n + 1; r := case when q ->> 'kind' = 'passage' then '{"reason": "Something to read stays with its quiz, in front of its questions."}'::jsonb else _question_read(q) end;$x$);
select pg_temp.swap(f::regprocedure, $x$case when i ? 'draw' then (i -> 'draw' ->> 'count')::int else 1 end$x$, $x$case when i ? 'draw' then (i -> 'draw' ->> 'count')::int when i ->> 'kind' = 'passage' then 0 else 1 end$x$) from unnest(array['my_quizzes()', 'my_quiz(uuid)']) f;
select pg_temp.swap('start_quiz(uuid,text)', $x$select x from jsonb_array_elements(z.items) with ordinality e(x, n) order by case when z.shuffle_questions then random() else n end loop$x$,
  $x$select x from (select e.x, e.n, max(e.n) filter (where e.x ->> 'kind' = 'passage') over (order by e.n) of_ from jsonb_array_elements(z.items) with ordinality e(x, n)) y
           order by case when z.shuffle_questions then md5(coalesce(y.of_, y.n) || ':' || (select random())) end, y.n loop$x$);
select pg_temp.swap('start_quiz(uuid,text)', $x$  if paper_ = '[]' then$x$, $x$  if not exists (select 1 from jsonb_array_elements(paper_) p where p ->> 'kind' <> 'passage') then$x$);
select pg_temp.swap('_quiz_results_body(uuid)', $x$from t, jsonb_array_elements(t.paper) with ordinality x(q, n))$x$, $x$from t, jsonb_array_elements(t.paper) with ordinality x(q, n) where x.q ->> 'kind' <> 'passage')$x$);
select pg_temp.swap('_quiz_results_body(uuid)', $x$select n from jsonb_array_elements(z.items) with ordinality e(it, n) where it$x$, $x$select n from (select it, row_number() over (order by o) n from jsonb_array_elements(z.items) with ordinality w(it, o) where it ->> 'kind' is distinct from 'passage') e where it$x$);

-- ===========================================================================
-- 7. Results
-- ===========================================================================
-- Counts and averages over the classes asked for. p_hide: hide a group with fewer than 5 marked papers, and the next smallest
-- when what is left out would otherwise be plain from the total. A paper still waiting for a mark is then in no question's
-- figures either, since it isn't in that count of 5. Excused students are in none of it. Not p_deep: the groups alone.
create or replace function _district_results(p_test uuid, p_classes uuid[], p_by text, p_hide boolean, p_deep boolean default true) returns jsonb
language sql stable security definer set search_path = public set jit = off as $$
  with cp as materialized (select d.assignment, d.class, k.campus, k.name, r.name campus_name, z.keep, z.items, a.status
             from district_test_copies d join classes k on k.id = d.class join assignments a on a.id = d.assignment join quizzes z on z.assignment = d.assignment left join records r on r.id = k.campus
            where d.test = p_test and (p_classes is null or d.class = any (p_classes))),
  tries as materialized (select distinct on (t.assignment, t.student) cp.class, cp.campus, t.assignment, t.student, t.paper, t.answers, t.marks, t.waiting, case when t.waiting = 0 then t.score / nullif(t.possible, 0) end pct
             from cp join quiz_attempts t on t.assignment = cp.assignment and t.submitted_at is not null
             left join grades g on g.assignment = t.assignment and g.student = t.student where not coalesce(g.excused, false)
            order by t.assignment, t.student, case when cp.keep = 'highest' then t.score / nullif(t.possible, 0) end desc nulls last, t.number desc),
  due as materialized (select cp.class, cp.campus, count(*) n from cp join class_enrollments e on e.class = cp.class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)
             left join grades g on g.assignment = cp.assignment and g.student = e.student where not coalesce(g.excused, false) group by 1, 2),
  tot as (select count(*) n, count(*) filter (where waiting > 0) wait, count(pct) marked, avg(pct) av from tries),
  grp as (select k.id, k.name, k.classes, coalesce(x.n, 0) n, coalesce(x.wait, 0) wait, coalesce(x.marked, 0) marked, x.av, coalesce(d.n, 0) due, k.drafts, k.assignment
            from (select case p_by when 'campus' then campus else class end id, min(case p_by when 'campus' then campus_name else name end) as name, count(*) classes, count(*) filter (where status = 'draft') drafts, min(assignment::text) assignment from cp group by 1) k
            left join (select case p_by when 'campus' then campus else class end id, count(*) n, count(*) filter (where waiting > 0) wait, count(pct) marked, avg(pct) av from tries group by 1) x on x.id = k.id
            left join (select case p_by when 'campus' then campus else class end id, sum(n) n from due group by 1) d on d.id = k.id),
  shown as (select g.*, coalesce(sum(marked) over (order by marked, id rows between unbounded preceding and 1 preceding), 0) before from grp g),
  q as materialized (select t.assignment, t.student, x.q, coalesce(x.q ->> 'from', x.q ->> 'id') k, t.answers -> (x.q ->> 'id') ans, (t.marks -> (x.q ->> 'id') ->> 'points')::numeric got, (x.q ->> 'points')::numeric pts
             from tries t, jsonb_array_elements(t.paper) x(q) where x.q ->> 'kind' <> 'passage' and p_deep and (not p_hide or t.waiting = 0 and (select marked from tot) >= 5)),
  said as materialized (select k, ans, count(*) n from q group by k, ans),
  ord as (select it ->> 'id' id, row_number() over (order by n) n from (select items from cp limit 1) z, jsonb_array_elements(z.items) with ordinality e(it, n) where it ->> 'kind' is distinct from 'passage'),
  qs as (select k, count(*) n, count(got) marked, avg(got / nullif(pts, 0)) p, (array_agg(q.q order by q.assignment, q.student))[1] q from q group by k)
  select jsonb_build_object('classes', (select count(*) from cp), 'due', (select coalesce(sum(n), 0) from due), 'turned_in', tot.n, 'waiting', tot.wait,
    'percent', case when not p_hide or tot.marked >= 5 then round(tot.av * 100) end, 'hidden', p_hide and tot.marked < 5 and tot.n > 0,
    'groups', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'classes', classes, 'drafts', drafts, 'assignment', assignment, 'due', due, 'turned_in', n, 'waiting', wait,
        'hidden', p_hide and n > 0 and (marked < 5 or before between 1 and 4), 'percent', case when not p_hide or not (marked < 5 or before between 1 and 4) then round(av * 100) end) order by name, id), '[]') from shown),
    'teks', (select coalesce(jsonb_agg(jsonb_build_object('code', s.code, 'statement', s.statement, 'percent', p, 'questions', c) order by s.code), '[]') from (
        select st, round(sum(got) / nullif(sum(pts), 0) * 100) p, count(distinct k) c, count(distinct (assignment, student)) kids from q, jsonb_array_elements_text(q.q -> 'standards') st where got is not null group by st) x
        join standards s on s.id::text = x.st where not p_hide or kids >= 5),
    'questions', (select coalesce(jsonb_agg(jsonb_build_object('id', k, 'number', o.n, 'kind', qs.q ->> 'kind', 'prompt', qs.q ->> 'prompt', 'answered', qs.n, 'waiting', qs.n - marked,
        'hidden', p_hide and marked < 5, 'percent', case when not p_hide or marked >= 5 then round(p * 100) end,
        'teks', (select coalesce(jsonb_agg(s.code order by s.code), '[]') from standards s where qs.q -> 'standards' ? s.id::text),
        'choices', case when (not p_hide or marked >= 5) and qs.q ->> 'kind' in ('choice', 'multi', 'true_false') then
           (select jsonb_agg(jsonb_build_object('text', c.t, 'right', qs.q -> 'answer' = to_jsonb(c.id) or qs.q -> 'answer' @> to_jsonb(c.id) or qs.q ->> 'answer' = c.id,
                     'count', (select coalesce(sum(y.n), 0) from said y where y.k = qs.k and (y.ans = to_jsonb(c.id) or y.ans @> to_jsonb(c.id) or y.ans #>> '{}' = c.id))) order by c.o)
              from (select e ->> 'id' id, e ->> 'text' t, o from jsonb_array_elements(coalesce(qs.q -> 'choices', '[]')) with ordinality z(e, o)
                    union all select v, initcap(v), o from unnest(array['true', 'false']) with ordinality u(v, o) where qs.q ->> 'kind' = 'true_false') c) end) order by o.n nulls last, k), '[]')
      from qs left join lateral (select min(n) n from ord where ord.id = qs.q ->> 'id' or ord.id = split_part(qs.q ->> 'id', '-', 1)) o on true)) from tot
$$;

-- ===========================================================================
-- 8. The screen: District tests
-- ===========================================================================
create or replace function _dt_window(t district_tests) returns text language sql stable security definer set search_path = public as $$
  select case when t.opens_at is null then 'No days yet' else _gc_when(t.opens_at) || ' to ' || _gc_when(t.closes_at) end
$$;
create or replace function _dt_state(t district_tests) returns text language sql stable security definer set search_path = public as $$
  select case when t.released_at is not null then 'Results released' when t.given_at is null then 'Draft' when t.opens_at > now() then 'Opens ' || to_char(t.opens_at at time zone _tz(), 'FMMon FMDD')
              when t.closes_at > now() then 'Open now' else 'Closed' end
$$;
create or replace function _dt_figure(g jsonb) returns text language sql immutable set search_path = public as $$
  select case when (g ->> 'hidden')::boolean then 'Hidden' when g ->> 'percent' is not null then (g ->> 'percent') || '%' when (g ->> 'turned_in')::int > 0 then 'To mark' else 'None yet' end
$$;
create or replace function _dt_done(g jsonb) returns text language sql immutable set search_path = public as $$
  select format('%s of %s turned in', g ->> 'turned_in', g ->> 'due') || case when (g ->> 'waiting')::int > 0 then format(', %s to mark', g ->> 'waiting') else '' end
$$;
create or replace function _dt_day_fields(t district_tests) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(
    _gc_f('p_first', 'First day', 'date', true, (t.opens_at at time zone _tz())::date::text), _gc_f('p_opens', 'Opens at', 'time', true, coalesce(to_char(t.opens_at at time zone _tz(), 'HH24:MI'), '08:00')),
    _gc_f('p_last', 'Last day', 'date', true, (t.closes_at at time zone _tz())::date::text), _gc_f('p_closes', 'Closes at', 'time', true, coalesce(to_char(t.closes_at at time zone _tz(), 'HH24:MI'), '16:00')),
    _gc_f('p_posted', 'Post it for the teachers', 'yesno', true, case when t.posted then 'Yes' else 'No' end, '{"as":"bool","help":"No leaves it as a draft for each teacher to post."}'),
    _gc_f('p_counts', 'Count it in class averages', 'yesno', true, case when t.counts then 'Yes' else 'No' end, '{"as":"bool"}'),
    _gc_f('p_category', 'Category it goes in', 'text', false, t.category, '{"when":{"field":"p_counts","is":"Yes"},"help":"Like Assessments. A teacher whose class has no category by this name chooses one of theirs."}'))
$$;

create or replace function _dt_result_sections(r jsonb, p_by text, p_test uuid, p_office boolean, p_links boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(
    _gc_sec(case p_by when 'campus' then 'By campus' else 'By class' end, (select jsonb_agg(_gc_row(jsonb_build_object('id', g ->> 'id', 'title', g ->> 'name', 'value', _dt_figure(g),
        'detail', concat_ws(' · ', _dt_done(g), case when p_by = 'campus' then _n_words((g ->> 'classes')::int, 'class', 'classes') end, case when (g ->> 'drafts')::int > 0 then case when p_by = 'campus' then _n_words((g ->> 'drafts')::int, 'class has not posted it', 'classes have not posted it') else 'Not posted yet' end end),
        'open', case when p_by = 'campus' then jsonb_build_object('screen', 'District tests', 'ref', p_test || '|' || (g ->> 'id')) when p_links then jsonb_build_object('screen', 'Quizzes', 'ref', g ->> 'assignment') end,
        'actions', case when p_office and p_by = 'class' then jsonb_build_array(_gc_a('back', 'Take it back', 'take_back_district_test', jsonb_build_object('p_test', p_test, 'p_class', g ->> 'id'), '[]',
              '{"confirm":"Take the test back from this class? If a student has started it, it stays in the class as the teacher''s own quiz and leaves the district''s results.","done":"{say}","style":"destructive"}')) end)) order by o)
      from jsonb_array_elements(r -> 'groups') with ordinality x(g, o)), 'No class has it yet.',
      jsonb_build_object('footer', case when p_office then 'A group with fewer than 5 marked papers is hidden, so nobody can be picked out. When only one is that small, the next smallest is hidden too.' end)),
    _gc_sec('By TEKS', (select jsonb_agg(_gc_row(jsonb_build_object('id', k ->> 'code', 'title', k ->> 'code', 'value', (k ->> 'percent') || '%', 'detail', concat_ws(' · ', k ->> 'statement', _n_words((k ->> 'questions')::int, 'question', 'questions')),
        'status', case when (k ->> 'percent')::int < 70 then 'Look again' end, 'tone', case when (k ->> 'percent')::int < 70 then 'warn' end)) order by o) from jsonb_array_elements(r -> 'teks') with ordinality x(k, o)), 'Nothing to show yet.'),
    _gc_sec('By question', (select jsonb_agg(_gc_row(jsonb_build_object('id', k ->> 'id', 'title', coalesce((k ->> 'number') || '. ', '') || left(regexp_replace(coalesce(_fs_text(k ->> 'prompt'), 'A picture'), '\s+', ' ', 'g'), 160),
        'value', case when (k ->> 'hidden')::boolean then 'Hidden' when k ->> 'percent' is null then 'To mark' else (k ->> 'percent') || '%' end,
        'detail', concat_ws(' · ', _n_words((k ->> 'answered')::int, 'student', 'students'), case when (k ->> 'waiting')::int > 0 then format('%s to mark', k ->> 'waiting') end, (select string_agg(c, ', ') from jsonb_array_elements_text(k -> 'teks') c)),
        'status', case when (k ->> 'percent')::int < 60 then 'Look again' end, 'tone', case when (k ->> 'percent')::int < 60 then 'warn' end,
        'lines', case when jsonb_typeof(k -> 'choices') = 'array' then (select jsonb_agg(jsonb_build_object('title', (c ->> 'text') || case when (c ->> 'right')::boolean then ' (right)' else '' end, 'value', c ->> 'count') order by n) from jsonb_array_elements(k -> 'choices') with ordinality y(c, n)) end)) order by o)
      from jsonb_array_elements(r -> 'questions') with ordinality x(k, o)), 'Nothing to show yet.'))
$$;

create or replace function learning_district_tests_screen(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); ed boolean := _writes_curriculum(); office boolean; lead boolean; camps uuid[]; mine uuid[]; parts text[] := string_to_array(p_args ->> 'ref', '|'); t district_tests; a assignments; z quizzes; r jsonb; top jsonb;
        ids uuid[]; by_ text; camp uuid; n int; items int; acts jsonb := '[]'; secs jsonb := '[]'; copies int; note text; opts jsonb; tiles jsonb;
begin
  if me is null then return null; end if;
  office := ed or exists (select 1 from people where id = me and active and level = 5);
  -- The counts come from student records, which the superintendent opens after the notice (0224)
  if office and not ed and not record_notice_pass('student') then
    return jsonb_build_object('intro', 'Tests the district gives in every class of a course.', 'note', 'Open the student records notice first.', 'private', true, 'tiles', '[]'::jsonb, 'actions', '[]'::jsonb, 'sections', '[]'::jsonb, 'empty', 'The notice opens with this screen.');
  end if;
  lead := not office and has_capability(me, 'learning.campus.view');
  camps := case when lead then campus_scope(me) else '{}' end;
  mine := array(select _classes_of(me));

  -- ---------------------------------------------------------------- the list
  if parts is null then
    if office then
      if ed then
        select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', title) order by title), '[]') into opts from courses where active;
        acts := jsonb_build_array(_gc_a('new', 'New district test', 'create_district_test', '{}', jsonb_build_array(_gc_f('p_title', 'Name', 'text', true), _gc_f('p_course', 'Course', 'choice', true, null, jsonb_build_object('options', opts, 'help', 'You can add more courses next.'))),
          '{"submit":"Start it","done":"Started. Open it to write the questions and choose the days.","style":"primary"}'));
      end if;
      select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', q.title, 'status', _dt_state(x), 'tone', case when x.given_at is null then 'warn' when x.released_at is null and x.closes_at > now() and x.opens_at <= now() then 'ok' end,
          'detail', concat_ws(' · ', (select string_agg(c.title, ', ' order by c.title) from district_test_courses d join courses c on c.id = d.course where d.test = x.id), _dt_window(x)),
          'value', case when x.given_at is not null then _n_words((select count(*) from district_test_copies c where c.test = x.id), 'class', 'classes') end, 'open', jsonb_build_object('screen', 'District tests', 'ref', x.id))) order by x.created_at desc) into r
        from district_tests x join assignments q on q.id = x.assignment where x.put_away_at is null and (ed or x.given_at is not null);
      return jsonb_build_object('intro', 'One test, written once and given to every class of a course. Each class gets its own copy, and the results come back together.', 'private', true, 'actions', acts, 'tiles', '[]'::jsonb,
        'sections', jsonb_build_array(_gc_sec('Tests', r, 'No district test yet.')));
    end if;
    if lead then
      select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', q.title, 'status', _dt_state(x), 'detail', _dt_window(x), 'value', _n_words(k.n, 'class', 'classes'), 'open', jsonb_build_object('screen', 'District tests', 'ref', x.id))) order by x.opens_at desc) into r
        from district_tests x join assignments q on q.id = x.assignment cross join lateral (select count(*) n from district_test_copies c join classes y on y.id = c.class where c.test = x.id and y.campus = any (camps)) k where x.put_away_at is null and k.n > 0;
      secs := jsonb_build_array(_gc_sec('At your campus', r, 'No district test at your campus yet.', '{"footer":"Opening results is logged."}'));
    end if;
    if cardinality(mine) > 0 then
      select jsonb_agg(_gc_row(jsonb_build_object('id', c.assignment, 'title', q.title, 'detail', concat_ws(' · ', y.name, _dt_window(x)), 'status', case when q.status = 'draft' then 'Not posted yet' else _dt_state(x) end, 'tone', case when q.status = 'draft' then 'warn' end,
          'value', (select count(distinct w.student) from quiz_attempts w where w.assignment = c.assignment and w.submitted_at is not null) || ' turned in',
          'facts', jsonb_build_array(jsonb_build_array('In class averages', case when not x.counts then 'No' when q.category is null then 'Yes, once you choose a category' else 'Yes, in ' || (select name from grading_categories where id = q.category) end),
              jsonb_build_array('Results', case when x.released_at is null then 'You see them now. Students see them when Curriculum and Instruction releases them.' else 'Released to students and families' end)),
          'open', jsonb_build_object('screen', 'District tests', 'ref', x.id),
          'actions', case when q.status = 'draft' then jsonb_build_array(_gc_a('post', 'Post it', 'publish_assignment', jsonb_build_object('p_id', q.id), '[]', jsonb_build_object('confirm', format('Post this test? Students can open it from %s.', _gc_when(x.opens_at)), 'done', 'Posted.', 'style', 'primary'))) else '[]'::jsonb end
            || case when x.counts then jsonb_build_array(_gc_a('cat', 'Choose its category', 'set_district_test_category', jsonb_build_object('p_assignment', q.id), jsonb_build_array(_gc_f('p_category', 'Category', 'choice', true, q.category::text,
                  jsonb_build_object('options', (select coalesce(jsonb_agg(jsonb_build_object('value', g.id, 'label', g.name) order by g.name), '[]') from grading_categories g where g.class = c.class)))), '{"done":"Saved."}')) else '[]'::jsonb end)) order by x.opens_at desc, y.name) into r
        from district_test_copies c join district_tests x on x.id = c.test join assignments q on q.id = c.assignment join classes y on y.id = c.class where c.class = any (mine) and x.put_away_at is null;
      secs := secs || jsonb_build_array(_gc_sec('Your classes', r, 'No district test for your classes yet.', '{"footer":"Mark written answers, give extra time and give another day in Quizzes, as with any quiz."}'));
    end if;
    return jsonb_build_object('intro', 'Tests the district gives in every class of a course.', 'private', true, 'actions', '[]'::jsonb, 'tiles', '[]'::jsonb, 'sections', secs);
  end if;

  -- ---------------------------------------------------------------- one test
  if parts[1] !~ '^[0-9a-f-]{36}$' or coalesce(parts[2], '00000000-0000-0000-0000-000000000000') !~ '^[0-9a-f-]{36}$' then return null; end if;
  select * into t from district_tests where id = parts[1]::uuid; camp := parts[2]::uuid;
  if t.id is null or (t.given_at is null and not ed) then return null; end if;
  if not office then
    ids := array(select c.class from district_test_copies c join classes y on y.id = c.class where c.test = t.id and (y.campus = any (camps) or c.class = any (mine)));
    if cardinality(ids) = 0 then return null; end if;
  end if;
  select * into a from assignments where id = t.assignment; select * into z from quizzes where assignment = a.id;
  select coalesce(sum(case when i ? 'draw' then (i -> 'draw' ->> 'count')::int when i ->> 'kind' = 'passage' then 0 else 1 end), 0) into items from jsonb_array_elements(z.items) i;
  select count(*) into copies from district_test_copies where test = t.id;
  by_ := case when camp is null and (office or cardinality(array(select distinct y.campus from classes y where y.id = any (ids))) > 1) then 'campus' else 'class' end;
  if copies > 0 then
    if camp is not null then
      -- A campus hidden on the district's list is hidden here too
      if office then
        top := _district_results(t.id, null, 'campus', true, false);
        if not exists (select 1 from jsonb_array_elements(top -> 'groups') g where (g ->> 'id')::uuid = camp) then return null; end if;
        if exists (select 1 from jsonb_array_elements(top -> 'groups') g where (g ->> 'id')::uuid = camp and (g ->> 'hidden')::boolean) then note := 'Too few marked papers here to show results without pointing at a student.'; end if;
        ids := array(select c.class from district_test_copies c join classes y on y.id = c.class where c.test = t.id and y.campus = camp);
      else ids := array(select y.id from classes y where y.id = any (ids) and y.campus = camp); if cardinality(ids) = 0 then return null; end if; end if;
    end if;
    r := _district_results(t.id, ids, by_, office);
    if note is not null then r := r || jsonb_build_object('percent', null, 'hidden', true, 'teks', '[]'::jsonb, 'questions', '[]'::jsonb, 'groups', (select jsonb_agg(g || '{"percent":null,"hidden":true}') from jsonb_array_elements(r -> 'groups') g)); end if;
    if office or lead then perform write_audit('learning.district_test.view', 'Allowed', format('test %s%s', t.id, case when camp is not null then ' campus ' || camp when lead then ' (own campus)' else '' end)); end if;
    tiles := jsonb_build_array(_gc_tile('Turned in', format('%s of %s', r ->> 'turned_in', r ->> 'due')), _gc_tile('Average', _dt_figure(r)), _gc_tile('Waiting for a mark', r ->> 'waiting', case when (r ->> 'waiting')::int > 0 then 'warn' end));
    secs := _dt_result_sections(r, by_, t.id, ed, not office);
  end if;
  if ed and camp is null then
    n := (select count(*) from _district_test_waits(t));
    acts := case when t.released_at is null and n > 0 and items > 0 and t.closes_at > now() then jsonb_build_array(_gc_a('give', format('Give it to %s', _n_words(n, case when copies > 0 then 'more class' else 'class' end, case when copies > 0 then 'more classes' else 'classes' end)), 'give_district_test', jsonb_build_object('p_test', t.id), '[]',
          jsonb_build_object('confirm', format('Each class gets its own copy, open %s.%s', _dt_window(t), case when t.posted then ' Students see it when it opens.' else ' Each teacher posts it.' end), 'done', '{say}', 'style', 'primary'))) else '[]'::jsonb end
      || case when t.given_at is not null and t.released_at is null and t.closes_at <= now() then jsonb_build_array(_gc_a('release', 'Release results to students', 'release_district_results', jsonb_build_object('p_test', t.id), '[]',
          jsonb_build_object('confirm', 'Students and their families see their own results now. This can''t be taken back.' || case when (r ->> 'waiting')::int > 0 then format(' %s still waiting for a mark.', _n_words((r ->> 'waiting')::int, 'paper is', 'papers are')) else '' end, 'done', '{say}', 'style', 'primary'))) else '[]'::jsonb end
      || jsonb_build_array(_gc_a('days', case when t.opens_at is null then 'Choose the days' else 'Change the days' end, 'save_district_test_days', jsonb_build_object('p_test', t.id), _dt_day_fields(t), '{"title":"Days and scores","submit":"Save","done":"Saved."}'))
      || case when t.given_at is null or t.closes_at <= now() and (t.released_at is not null or copies = 0) then jsonb_build_array(_gc_a('away', 'Put it away', 'put_away_district_test', jsonb_build_object('p_test', t.id), '[]', '{"confirm":"Take this test off the list? Classes keep their copies and students keep their grades.","style":"destructive","done":"Put away."}')) else '[]'::jsonb end;
    secs := jsonb_build_array(_gc_sec('The test', jsonb_build_array(
        _gc_row(jsonb_build_object('id', 'questions', 'title', 'Questions and rules', 'detail', concat_ws(' · ', _n_words(items, 'question', 'questions'), _fs_num(_quiz_points(z.items)) || ' points', case when z.minutes is not null then z.minutes || ' minutes' else 'No time limit' end,
            case when z.attempts is null then 'As many tries as they like' else _n_words(z.attempts, 'try', 'tries') end, case when z.code is not null then 'Start word: ' || z.code end), 'status', case when items = 0 then 'Write them' end, 'tone', case when items = 0 then 'warn' end,
            'open', jsonb_build_object('screen', 'Quizzes', 'ref', a.id || '|edit'))),
        _gc_row(jsonb_build_object('id', 'days', 'title', 'Days', 'detail', _dt_window(t), 'status', case when t.opens_at is null then 'Choose them' end, 'tone', case when t.opens_at is null then 'warn' end)),
        _gc_row(jsonb_build_object('id', 'counts', 'title', 'In class averages', 'detail', case when t.counts then 'Yes, in ' || t.category else 'No' end)),
        _gc_row(jsonb_build_object('id', 'results', 'title', 'Results for students', 'detail', case when t.released_at is not null then 'Released ' || _gc_when(t.released_at) else 'Held until you release them' end)),
        _gc_row(jsonb_build_object('id', 'moving', 'title', 'Still giving it', 'detail', 'The rest of the classes get it within about 20 minutes.', 'status', case when t.giving then 'Working' end))) - case when t.giving then 99 else 4 end))
      || jsonb_build_array(_gc_sec('Courses', (select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.title, 'detail', c.code, 'actions', case when c.many > 1 then jsonb_build_array(_gc_a('off', 'Take it off', 'change_district_test_places', jsonb_build_object('p_test', t.id, 'p_course', c.id, 'p_add', false), '[]', '{"done":"Off the list."}')) end)) order by c.title)
            from (select co.*, count(*) over () many from district_test_courses d join courses co on co.id = d.course where d.test = t.id) c), 'Choose a course.',
          jsonb_build_object('actions', jsonb_build_array(_gc_a('course', 'Add a course', 'change_district_test_places', jsonb_build_object('p_test', t.id), jsonb_build_array(_gc_f('p_course', 'Course', 'choice', true, null, jsonb_build_object('options',
            (select coalesce(jsonb_agg(jsonb_build_object('value', co.id, 'label', co.title) order by co.title), '[]') from courses co where co.active and not exists (select 1 from district_test_courses d where d.test = t.id and d.course = co.id))))), '{"done":"Added."}')))),
        _gc_sec('Campuses', (select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.name, 'actions', jsonb_build_array(_gc_a('off', 'Take it off', 'change_district_test_places', jsonb_build_object('p_test', t.id, 'p_campus', c.id, 'p_add', false), '[]', '{"done":"Off the list."}')))) order by c.name)
            from district_test_campuses d join records c on c.id = d.campus where d.test = t.id), 'Every campus. Add one to give it only there.',
          jsonb_build_object('actions', jsonb_build_array(_gc_a('campus', 'Add a campus', 'change_district_test_places', jsonb_build_object('p_test', t.id), jsonb_build_array(_gc_f('p_campus', 'Campus', 'choice', true, null, jsonb_build_object('options',
            (select coalesce(jsonb_agg(jsonb_build_object('value', u.location, 'label', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus' and u.location is not null and not exists (select 1 from district_test_campuses d where d.test = t.id and d.campus = u.location))))), '{"done":"Added."}')))))
      || case when copies > 0 then secs else '[]'::jsonb end;
  end if;
  return jsonb_build_object('title', a.title || case when camp is not null then ', ' || (select name from records where id = camp) else '' end, 'private', true,
    'back', case when camp is not null then jsonb_build_object('label', 'The whole test', 'screen', 'District tests', 'ref', t.id) else jsonb_build_object('label', 'All district tests', 'screen', 'District tests') end,
    'intro', concat_ws(' · ', _dt_state(t), _dt_window(t)), 'note', coalesce(note, case when lead then 'You are seeing your own campus. This opening is logged.' when office and copies > 0 then 'No student is named here. This opening is logged.' end),
    'tiles', coalesce(tiles, '[]'), 'actions', acts, 'sections', secs);
end $$;
select _register_provider('screen', 'learning.district_tests', 'learning', 'learning_district_tests_screen(jsonb)', 'learning/District tests');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'District tests', array['cap:learning.class.teach', 'cap:learning.campus.view', 'cap:learning.content.manage']::text[]);
select _register_app_screen('learning', 'District tests', 'Teaching and Learning', 'District tests', 'checklist.checked', '_app_menu_may(text,text)', 25);

revoke all on function _no_student_here(), _district_class(uuid, text), _writes_curriculum(), _district_lock(uuid), _district_held(uuid), _work_begun(uuid), _drop_work(uuid), _district_refuse(text, text), _category_like(uuid, text),
  _district_test_waits(district_tests), _district_give(uuid, numeric), _items_for(jsonb, uuid), _district_sync(uuid, boolean), _remark_some(numeric), _district_sweep(), _district_tie(uuid), _district_results(uuid, uuid[], text, boolean, boolean),
  _dt_window(district_tests), _dt_state(district_tests), _dt_figure(jsonb), _dt_done(jsonb), _dt_day_fields(district_tests), _dt_result_sections(jsonb, text, uuid, boolean, boolean), learning_district_tests_screen(jsonb) from public, anon, authenticated;
revoke all on function create_district_test(text, uuid), save_district_test_days(uuid, date, text, date, text, boolean, boolean, text), change_district_test_places(uuid, uuid, uuid, boolean), give_district_test(uuid), take_back_district_test(uuid, uuid),
  release_district_results(uuid), put_away_district_test(uuid), set_district_test_category(uuid, uuid) from public, anon;
grant execute on function create_district_test(text, uuid), save_district_test_days(uuid, date, text, date, text, boolean, boolean, text), change_district_test_places(uuid, uuid, uuid, boolean), give_district_test(uuid), take_back_district_test(uuid, uuid),
  release_district_results(uuid), put_away_district_test(uuid), set_district_test_category(uuid, uuid) to authenticated;
select _hand_functions_to_app();
