-- Class work without a signal, and quiet notices about classes (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-class-work-without-a-signal.md
--
-- A student's phone keeps what is due and what they write, and hands it in when the signal is back. A teacher's phone keeps
-- what was turned in, and sends scores and comments later. Each thing sent late carries a mark of its own, so it is done once
-- however often it is sent. If the work was turned in, closed or graded meanwhile, or somebody else gave a grade, the server says
-- so and changes nothing, and the person keeps their copy and decides.
--
-- The time the phone says is kept beside the time the server had the work. The server's time decides what is late, unless the
-- district says otherwise. Quizzes are never kept on a phone: their clock and their key belong to the server.
--
-- Notices are gathered every quarter of an hour, one for each person however many things happened, and never in their quiet hours.
-- What leaves the district (an email, a phone's or a browser's notice) says only that there is something new.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'offline and notices: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, s.k, s.v, s.b, 'Teaching and Learning', s.l, s.d, 'boolean', 'department:curriculum_instruction'
  from organizations o, (values
  ('lms_keep_on_phone', 'true'::jsonb, 'District choice. UNVERIFIED — LEGAL REVIEW REQUIRED: what a district must say about student work kept on a phone.',
   'Keep class work on the phone for when there is no signal', 'A student can keep what is due, and a teacher the work turned in for one assignment. It is locked with the phone, belongs to the person signed in, and is deleted when they sign out. No turns it off for everyone.'),
  ('lms_phone_time_counts', 'false', 'District grading policy (local policy EIA/EIE). UNVERIFIED — LEGAL REVIEW REQUIRED: which time decides that work is late.',
   'Let the time the phone says decide what is late', 'Work pressed without a signal reaches the school later. Both times always show to the teacher. No means the time it reached the school decides. Yes means the time the phone says decides, and a phone''s clock can be changed by whoever holds it.'),
  ('lms_class_notices', 'true', 'District choice.',
   'Notices about classes', 'Students, families and teachers choose what they are told, and when. No sends nobody anything.')
  ) s(k, v, b, l, d)
on conflict do nothing;
-- A new district starts here whatever the demo shows (0352)
select pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('lms_phone_time_counts', 'false'),$x$);

-- ===========================================================================
-- 1. Sent once, however often it is sent
-- ===========================================================================
create table work_sent_later (
  id uuid primary key default gen_random_uuid(),
  mark text not null check (mark ~ '^[A-Za-z0-9-]{8,80}$'),       -- made on the phone when the person pressed it
  kind text not null check (kind in ('work', 'grade', 'comment')),
  assignment uuid not null references assignments(id) on delete cascade,
  student uuid not null references students(id),                  -- whose work it is
  person uuid references people(id),                              -- the teacher who sent it; empty when the student did
  said_at timestamptz,                                            -- when the phone says it was pressed
  answer jsonb not null,
  sent_at timestamptz not null default now()
);
select _org_table('work_sent_later');
create unique index work_sent_later_one on work_sent_later (org_id, mark);
create index on work_sent_later (assignment, student);
select _legal_hold_guard_on('work_sent_later');

alter table submissions add column said_at timestamptz, add column said_by text check (said_by in ('phone', 'browser'));
alter table submission_versions add column said_at timestamptz, add column said_by text check (said_by in ('phone', 'browser'));

create function _class_yes(p_key text, p_else boolean) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((_setting(p_key) #>> '{}')::boolean, p_else)
$$;
-- The time that decides lateness: now, unless submit_work_later set the phone's for this one call
create function _pressed_at() returns timestamptz language sql stable set search_path = public as $$
  select coalesce(nullif(current_setting('k12.pressed_at', true), '')::timestamptz, now())
$$;
select pg_temp.swap('submit_work(uuid,text,jsonb,jsonb,text)', 'due is not null and now() > due end;', 'due is not null and _pressed_at() > due end;');
select pg_temp.swap('submit_work(uuid,text,jsonb,jsonb,text)', 'when is_late then now() end,', 'when is_late then _pressed_at() end, said_at = null, said_by = null,');
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$'receipt', left(s.receipt, 12), 'returned_note'$x$, $x$'receipt', left(s.receipt, 12), 'said_at', s.said_at, 'said_by', s.said_by, 'saved_at', s.updated_at, 'returned_note'$x$);
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$'receipt', left(v.receipt, 12)) order by v.attempt desc)$x$, $x$'receipt', left(v.receipt, 12), 'said_at', v.said_at, 'said_by', v.said_by) order by v.attempt desc)$x$);

create function _sent_before(p_mark text, p_kind text, p_assignment uuid, p_student uuid, p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w work_sent_later;
begin
  if coalesce(p_mark, '') !~ '^[A-Za-z0-9-]{8,80}$' then return jsonb_build_object('allowed', false, 'reason', 'This was sent without its mark. Update the app, then send it again.'); end if;
  perform pg_advisory_xact_lock(hashtextextended(current_org()::text || p_mark, 0));     -- two tries at once wait for each other
  select * into w from work_sent_later where mark = p_mark;
  if w.id is null then return null; end if;
  if w.kind = p_kind and w.assignment = p_assignment and w.student = p_student and w.person is not distinct from p_person then return w.answer || '{"already": true}'; end if;
  return jsonb_build_object('allowed', false, 'reason', 'That mark was used for something else. Send it again as new.');
end $$;

-- Work a student pressed "Turn it in" on without a signal. p_seen is when the server last told them what it had.
create function submit_work_later(p_assignment uuid, p_mark text, p_said_at timestamptz, p_said_by text default 'phone', p_body text default null, p_files jsonb default null,
  p_links jsonb default null, p_note text default null, p_seen timestamptz default null, p_anyway boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_student_id(); a assignments; s submissions; r jsonb; st text; due timestamptz; by_ text := case when p_said_by = 'browser' then 'browser' else 'phone' end;
begin
  if me is null then return jsonb_build_object('allowed', false, 'why', 'signed_out', 'reason', 'Sign in with your school account.'); end if;
  r := _sent_before(p_mark, 'work', p_assignment, me, null);
  if r is not null then return r; end if;
  select * into a from assignments where id = p_assignment;
  if a.kind = 'quiz' then return jsonb_build_object('allowed', false, 'why', 'quiz', 'reason', 'A quiz needs a signal from start to end.'); end if;
  if a.id is null or not _enrolled(a.class, me) or not _visible(a) then return jsonb_build_object('allowed', false, 'why', 'closed', 'reason', 'This assignment isn''t open to you any more.'); end if;
  -- Someone in the group may have changed the work since: group work goes in with a signal, by save_group_work, so nobody writes over anybody
  if _group_of(a.id, me) is not null then return jsonb_build_object('allowed', false, 'why', 'group', 'reason', 'Group work is turned in with a signal, so nobody writes over anybody. Your words are still here.'); end if;
  select * into s from submissions where assignment = a.id and student = me for update;
  st := _work_state(a.id, me);
  -- The first try got here and its answer was lost on the way back: that is this work, not somebody else's
  if s.state = 'submitted' and coalesce(s.body, '') = coalesce(p_body, '') and s.submitted_at >= p_said_at - interval '10 minutes'
     and (p_note is null or coalesce(trim(p_note), '') = coalesce(s.note, '')) and (p_links is null or _web_links(p_links) = s.links)
     and (p_files is null or (select array_agg(x ->> 'sha256' order by x ->> 'sha256') from jsonb_array_elements(_work_files(p_files, a.id, me)) x) is not distinct from (select array_agg(x ->> 'sha256' order by x ->> 'sha256') from jsonb_array_elements(s.files) x)
          and jsonb_array_length(coalesce(_work_files(p_files, a.id, me), '[1]')) = jsonb_array_length(s.files)) then
    r := jsonb_build_object('allowed', true, 'submitted_at', s.submitted_at, 'late', s.late, 'receipt', left(s.receipt, 12), 'attempt', s.attempt, 'already', true);
    insert into work_sent_later (mark, kind, assignment, student, said_at, answer) values (p_mark, 'work', a.id, me, p_said_at, r);
    return r;
  end if;
  if s.state = 'submitted' then
    return jsonb_build_object('allowed', false, 'why', 'already_in', 'submitted_at', s.submitted_at, 'reason', format('This was already turned in from somewhere else, %s. Nothing was changed.', _fs_time(s.submitted_at))); end if;
  if a.status = 'closed' then return jsonb_build_object('allowed', false, 'why', 'closed', 'reason', 'Your teacher closed this assignment before your work reached the school.'); end if;
  if st in ('graded', 'excused') and not coalesce(s.redo, false) then return jsonb_build_object('allowed', false, 'why', 'graded', 'reason', 'Your teacher graded this before your work reached the school.'); end if;
  if not coalesce(p_anyway, false) and s.id is not null and (p_seen is null or s.updated_at > p_seen)
     and (coalesce(s.body, '') <> coalesce(p_body, '') and coalesce(s.body, '') <> '' or (select count(*) from jsonb_array_elements(s.files) x where p_files is not null and not exists (select 1 from jsonb_array_elements(p_files) y where y ->> 'id' = x ->> 'id' or lower(y ->> 'sha256') = x ->> 'sha256')) > 0) then
    return jsonb_build_object('allowed', false, 'why', 'changed', 'saved_at', s.updated_at, 'theirs', left(coalesce(s.body, ''), 4000),
      'reason', 'You changed this work somewhere else after you wrote it here. Look at both, then choose which one to turn in.'); end if;
  if _class_yes('lms_phone_time_counts', false) then
    perform set_config('k12.pressed_at', greatest(least(coalesce(p_said_at, now()), now()), a.created_at)::text, true); end if;
  due := _due_for(a.id, me);
  r := submit_work(p_assignment, p_body, p_files, p_links, p_note);
  perform set_config('k12.pressed_at', '', true);
  if not (r ->> 'allowed')::boolean then
    return r || jsonb_build_object('why', case when due < now() and not a.late_allowed then 'late' else 'refused' end) ||
      case when due < now() and not a.late_allowed and p_said_at <= due then jsonb_build_object('reason', 'Your work reached the school after it was due, and this assignment doesn''t take late work. Ask your teacher for more time, then send it again from here.') else '{}'::jsonb end;
  end if;
  update submissions set said_at = coalesce(p_said_at, now()), said_by = by_ where assignment = a.id and student = me returning * into s;
  update submission_versions set said_at = s.said_at, said_by = by_ where submission = s.id and attempt = s.attempt;
  r := r || jsonb_build_object('said_at', s.said_at);
  insert into work_sent_later (mark, kind, assignment, student, said_at, answer) values (p_mark, 'work', a.id, me, s.said_at, r);
  return r;
end $$;

-- What a student's phone may keep: what is due, with its directions. Never a quiz.
create function my_work_to_take() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_student_id(); w jsonb; q int;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your school account.'); end if;
  if not _class_yes('lms_keep_on_phone', true) then return jsonb_build_object('allowed', false, 'off', true, 'person', me, 'reason', 'Your district has turned off keeping class work on the phone.'); end if;
  select coalesce(jsonb_agg(_work_detail(x.assignment, me, 'student') order by x.due_at nulls last) filter (where x.kind = 'work' and x.n <= 40), '[]'), count(*) filter (where x.kind = 'quiz') into w, q
    from (select z.*, row_number() over (partition by z.kind order by z.due_at nulls last) n from _student_work(me, true) z where z.state in ('not_started', 'draft', 'missing', 'returned')) x;
  return jsonb_build_object('allowed', true, 'person', me, 'taken_at', now(), 'work', w, 'quizzes', q, 'file_mb', _file_most() / 1048576);
end $$;

-- ===========================================================================
-- 2. Grading without a signal
-- ===========================================================================
-- One assignment's turned-in work, for its own teacher's phone. A campus leader reads on the screen, where each reading is logged.
create function grading_to_take(p_assignment uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a assignments; d jsonb; w jsonb;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.work.keep', 'Only the class''s teachers keep its work on a phone.', p_assignment::text); end if;
  if a.kind = 'quiz' then return jsonb_build_object('allowed', false, 'reason', 'A quiz is graded with a signal.'); end if;
  if not _class_yes('lms_keep_on_phone', true) then return jsonb_build_object('allowed', false, 'off', true, 'reason', 'Your district has turned off keeping class work on the phone.'); end if;
  d := grading_desk(p_assignment);
  select coalesce(jsonb_agg(_work_detail(a.id, s.student, 'teacher')), '[]') into w from submissions s
   where s.assignment = a.id and s.attempt > 0 and _enrolled(a.class, s.student) and _assigned(a, s.student);
  perform write_audit('learning.work.keep', 'Allowed', format('assignment %s: %s students'' work kept on a phone', a.id, jsonb_array_length(w)));
  return jsonb_build_object('allowed', true, 'taken_at', now(), 'desk', d, 'work', w);
end $$;

-- p_taken_at: when the server gave the copy that was graded. Anything newer than that is shown, never written over.
create function grade_work_later(p_assignment uuid, p_student uuid, p_mark text, p_said_at timestamptz, p_taken_at timestamptz, p_score numeric default null, p_feedback text default null,
  p_levels jsonb default '{}', p_excused boolean default false, p_missing boolean default false, p_rubric jsonb default null, p_waive boolean default null, p_anyway boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a assignments; g grades; s submissions; r jsonb;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.grade.save', 'Only the class''s teachers grade its work.', p_assignment::text); end if;
  r := _sent_before(p_mark, 'grade', p_assignment, p_student, me);
  if r is not null then return r; end if;
  if not coalesce(p_anyway, false) then
    select * into g from grades where assignment = a.id and student = p_student for update;
    if g.id is not null and (p_taken_at is null or g.graded_at > p_taken_at) then
      return jsonb_build_object('allowed', false, 'why', 'changed', 'reason', format('%s after you kept this work. Nothing was changed. Yours is still on this phone.', case when g.source = 'key' then 'The answer key graded this' when g.graded_by = me then 'You graded this somewhere else' else coalesce((select full_name from people where id = g.graded_by), 'Someone else') || ' graded this' end),
        'now', jsonb_build_object('score', g.score, 'excused', g.excused, 'missing', g.missing, 'feedback', g.feedback, 'rubric', g.rubric, 'by', (select full_name from people where id = g.graded_by), 'at', g.graded_at));
    end if;
    select * into s from submissions where assignment = a.id and student = p_student;
    if s.id is not null and (s.submitted_at > p_taken_at or s.redo and s.returned_at > p_taken_at) then
      return jsonb_build_object('allowed', false, 'why', 'newer_work', 'reason', case when s.redo then 'This work was sent back to the student after you kept it. Your grade is still on this phone.'
        else 'They turned in newer work after you kept this. Look at it first. Your grade is still on this phone.' end);
    end if;
  end if;
  r := grade_work(p_assignment, p_student, p_score, p_feedback, coalesce(p_levels, '{}'), p_excused, p_missing, p_rubric);
  if not (r ->> 'allowed')::boolean then return r || '{"why": "refused"}'; end if;
  if p_waive is not null then r := r || (waive_late(p_assignment, p_student, p_waive) - 'allowed' - 'reason'); end if;
  select * into g from grades where assignment = a.id and student = p_student;
  r := r || jsonb_build_object('graded_at', g.graded_at);
  insert into work_sent_later (mark, kind, assignment, student, person, said_at, answer) values (p_mark, 'grade', a.id, p_student, me, p_said_at, r);
  return r;
end $$;

create function add_work_comment_later(p_assignment uuid, p_student uuid, p_mark text, p_said_at timestamptz, p_body text, p_file uuid default null, p_page int default null, p_x numeric default null, p_y numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a assignments; r jsonb;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.comment.add', 'Only the class''s teachers comment on its work.', p_assignment::text); end if;
  r := _sent_before(p_mark, 'comment', p_assignment, p_student, me);
  if r is not null then return r; end if;
  r := add_work_comment(p_assignment, p_student, p_body, p_file, p_page, p_x, p_y);
  if not (r ->> 'allowed')::boolean then return r || '{"why": "refused"}'; end if;
  insert into work_sent_later (mark, kind, assignment, student, person, said_at, answer) values (p_mark, 'comment', a.id, p_student, me, p_said_at, r);
  return r;
end $$;

-- ===========================================================================
-- 3. Notices: who is told what
-- ===========================================================================
-- What can be told, to whom, how often it may be, and what a person starts with. Quiet to begin with.
create function _cn_kinds() returns table(kind text, who text, label text, about text, counted text, hows text[], how text, sort int) language sql immutable set search_path = public as $$
  values
    ('sent_back', 'student', 'Work sent back to fix', 'Your teacher asks you to change something and turn it in again.', 'Sent back to fix', '{off,now,daily}'::text[], 'now', 1),
    ('due_tomorrow', 'student', 'Due tomorrow', 'Work you have not turned in, the afternoon before.', 'Due tomorrow', '{off,daily}', 'daily', 2),
    ('new_work', 'student', 'New work', 'A teacher gives you something new to do.', 'New to do', '{off,now,daily,weekly}', 'off', 3),
    ('graded', 'student', 'Graded', 'A grade you can see.', 'Graded', '{off,now,daily,weekly}', 'off', 4),
    ('missing', 'family', 'Missing work', 'Something was due and not turned in.', 'Missing work', '{off,daily,weekly}', 'weekly', 1),
    ('grade_in', 'family', 'A grade is in', 'A teacher graded something and you can see it.', 'New grades', '{off,now,daily,weekly}', 'weekly', 2),
    ('waiting', 'staff', 'Work waiting too long', 'Turned in, and waiting for a grade longer than your district allows.', 'Waiting too long for a grade', '{off,daily,weekly}', 'weekly', 1),
    ('late_in', 'staff', 'Turned in late', 'Work that came in after it was due.', 'Turned in late', '{off,now,daily,weekly}', 'off', 2)
$$;
create function _cn_how(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'now' then 'Soon after it happens' when 'daily' then 'Once a day, in the afternoon' when 'weekly' then 'Once a week, on Friday' else 'Don''t tell me' end
$$;

-- One row for each person: what they chose, and when each kind was last told
create table class_notice_choices (
  id uuid primary key default gen_random_uuid(),
  student uuid references students(id) on delete cascade, guardian uuid references guardians(id) on delete cascade, person uuid references people(id) on delete cascade,
  kinds jsonb not null default '{}',
  email boolean, push boolean,                                    -- empty: what this kind of person starts with
  quiet_from time default '21:00', quiet_to time default '06:00',
  told jsonb not null default '{}',
  saved_at timestamptz,
  check (num_nonnulls(student, guardian, person) = 1)
);
select _org_table('class_notice_choices');
create unique index class_notice_choices_one on class_notice_choices (org_id, (coalesce(student, guardian, person)));
create index on class_notice_choices (student); create index on class_notice_choices (guardian); create index on class_notice_choices (person);
select _legal_hold_guard_on('class_notice_choices');

-- What was told: how many of each kind, never a name, a grade or an amount
create table class_notices (
  id uuid primary key default gen_random_uuid(),
  student uuid references students(id) on delete cascade, guardian uuid references guardians(id) on delete cascade, person uuid references people(id) on delete cascade,
  counts jsonb not null,
  made_at timestamptz not null default now(), changed_at timestamptz not null default now(), read_at timestamptz,
  notification uuid references notifications(id) on delete set null,   -- a teacher's is in their bell
  check (num_nonnulls(student, guardian, person) = 1)
);
select _org_table('class_notices');
create index on class_notices (student, changed_at desc); create index on class_notices (guardian, changed_at desc); create index on class_notices (person, changed_at desc);
select _legal_hold_guard_on('class_notices');

create index submissions_returned_at on submissions (org_id, returned_at) where returned_at is not null;
create index submissions_late_in on submissions (org_id, submitted_at) where state = 'submitted';
create index grades_released_at on grades (org_id, released_at) where released_at is not null;
create index assignments_due_at on assignments (org_id, due_at) where due_at is not null;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link)
  values ('learning.class_notice', 'learning', 'News from your classes', false, '{inapp}', 'News from your classes', '{words}', '#/learning/grade-work')
  on conflict (topic) do update set label = excluded.label, subject = excluded.subject, body = excluded.body, link = excluded.link;

-- A parent hears about work and grades only while they may see grades and get information about this student
create function _family_may_hear(p_student uuid, p_guardian uuid) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare p jsonb; g family_access_grants; st students;
begin
  select * into st from students where id = p_student;
  if st.id is null or st.status <> 'enrolled' or p_guardian is null then return false; end if;
  if exists (select 1 from student_guardians where student = p_student and guardian = p_guardian and active) then
    p := _parent_permissions(p_student, p_guardian) -> 'permissions';
    return coalesce((p -> _area_category('grades') ->> 'access')::boolean, false) and coalesce((p -> 'receive_information' ->> 'access')::boolean, false);
  end if;
  select * into g from family_access_grants where student = p_student and guardian = p_guardian and active order by created_at desc limit 1;
  return g.id is not null and 'grades' = any (g.scopes) and not (_age_on(st.birth_date) >= 18 and g.student_confirmed_at is null)
     and not exists (select 1 from student_restricted_contacts c join guardians x on lower(x.email) = c.email where c.student = p_student and c.active and x.id = p_guardian);
end $$;

-- Everything worth telling between two times. A row is one thing about one student, or for one teacher.
create function _cn_happened(p_from timestamptz, p_now timestamptz, p_daily boolean) returns table(kind text, student uuid, person uuid, assignment uuid, at timestamptz)
language sql stable security definer set search_path = public as $$
  with day_ as (select ((p_now at time zone _tz())::date + 1)::timestamp at time zone _tz() as t1, ((p_now at time zone _tz())::date + 2)::timestamp at time zone _tz() as t2),
  late as (select make_interval(days => _grading_window()) w),
  posted as (select x.id, max(x.at) at from (
      select a.id, greatest(e.created_at, a.publish_at) at from events e join assignments a on a.id::text = e.payload ->> 'assignment' where e.name = 'learning.assignment.published' and e.created_at > p_from
      union all select a.id, a.publish_at from assignments a where a.publish_at > p_from and a.publish_at <= p_now) x group by x.id),
  came_due as (select a.id, e.student, a.due_at at from assignments a join class_enrollments e on e.class = a.class where a.due_at > p_from and a.due_at <= p_now and a.status = 'published' and a.submission_type = 'online'
      union select o.assignment, o.student, o.due_at from assignment_overrides o where o.due_at > p_from and o.due_at <= p_now
      union select g.assignment, g.student, g.graded_at from grades g where g.missing and g.graded_at > p_from),
  is_due as (select a.id, e.student from day_ d, assignments a join class_enrollments e on e.class = a.class where p_daily and a.due_at >= d.t1 and a.due_at < d.t2 and a.status = 'published'
      union select o.assignment, o.student from day_ d, assignment_overrides o where p_daily and o.due_at >= d.t1 and o.due_at < d.t2)
  select 'sent_back', s.student, null::uuid, a.id, s.returned_at from submissions s join assignments a on a.id = s.assignment
   where s.returned_at > p_from and s.returned_at <= p_now and s.redo and s.state = 'returned' and a.status = 'published' and _enrolled(a.class, s.student)
  union all
  select k.kind, g.student, null, a.id, g.released_at from grades g join assignments a on a.id = g.assignment, (values ('graded'), ('grade_in')) k(kind)
   where g.released_at > p_from and g.released_at <= p_now and not g.missing and (g.score is not null or g.feedback is not null or g.standard_levels <> '{}') and _visible(a) and _enrolled(a.class, g.student)
  union all
  select 'new_work', e.student, null, a.id, p.at from posted p join assignments a on a.id = p.id join class_enrollments e on e.class = a.class
   where p.at > p_from and p.at <= p_now and a.status = 'published' and _enrolled(a.class, e.student) and _open_to(a, e.student)
  union all
  select 'due_tomorrow', d.student, null, a.id, p_now from is_due d join assignments a on a.id = d.id, day_ z
   where _enrolled(a.class, d.student) and _open_to(a, d.student) and a.submission_type <> 'none' and _due_for(a.id, d.student) >= z.t1 and _due_for(a.id, d.student) < z.t2 and _work_state(a.id, d.student) in ('not_started', 'draft', 'returned', 'missing')
  union all
  (select distinct on (a.id, d.student) 'missing', d.student, null::uuid, a.id, d.at from came_due d join assignments a on a.id = d.id
   where _enrolled(a.class, d.student) and _visible(a) and _work_state(a.id, d.student) = 'missing' order by a.id, d.student, d.at desc)
  union all
  select 'late_in', null, t.person, a.id, s.submitted_at from submissions s join assignments a on a.id = s.assignment join class_staff t on t.class = a.class
   where s.submitted_at > p_from and s.submitted_at <= p_now and s.late and s.state = 'submitted' and _teaches(a.class, t.person) and _enrolled(a.class, s.student)
  union all
  select 'waiting', null, t.person, a.id, p_now from late, submissions s join assignments a on a.id = s.assignment join class_staff t on t.class = a.class
   where p_daily and s.state = 'submitted' and s.submitted_at < p_now - late.w and _grading_due(a.id, s.student) < p_now - late.w and _teaches(a.class, t.person) and _enrolled(a.class, s.student)
$$;

create function _cn_words(p_counts jsonb) returns text language sql stable set search_path = public as $$
  select string_agg(format('%s: %s', k.counted, c.value), '. ' order by k.sort) || '.' from jsonb_each_text(p_counts) c join _cn_kinds() k on k.kind = c.key
$$;
-- What leaves the district. No name, no grade, no amount, not even how many.
create function _cn_outside(p_who text) returns text language sql immutable set search_path = public as $$
  select case p_who when 'student' then 'There''s something new in your classes. Open K12 Stack.' when 'family' then 'There''s something new from school. Open K12 Stack.' else 'Something in your classes is waiting for you. Open K12 Stack.' end
$$;

-- A device belongs to one person: staff, a parent or a student
alter table push_subscriptions alter column person drop not null;
alter table push_subscriptions add column student uuid references students(id) on delete cascade, add column guardian uuid references guardians(id) on delete cascade,
  add constraint push_subscriptions_one_owner check (num_nonnulls(person, student, guardian) = 1);
create index on push_subscriptions (student); create index on push_subscriptions (guardian);
-- A press on a notice opens /me, as every notice does, and /me sends a student or a parent on to their own page (app/me/me.js)
select pg_temp.swap('save_push_subscription(text,text,text,text)', 'do update set person = excluded.person,', 'do update set person = excluded.person, student = null, guardian = null,');

-- One pass for one district. Everyone who is due a notice gets one, however many things happened.
create function class_notices_run(p_now timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare local_ timestamp := p_now at time zone _tz(); after4 boolean := local_::time >= '16:00'; friday boolean := extract(isodow from local_) >= 5 and after4; from_ timestamptz; r record; old class_notices; n int := 0; c jsonb; nid uuid; o organizations; ring boolean;
begin
  if not _class_yes('lms_class_notices', true) then return 0; end if;
  select * into o from organizations where id = current_org();
  from_ := p_now - case when friday then interval '8 days' when after4 then interval '2 days' else interval '1 day' end;
  for r in
    with h as materialized (select * from _cn_happened(from_, p_now, after4)),
    them as (
      select 'student' as who, h.kind, h.student as id, h.assignment, h.student as about, h.at from h where h.kind in ('sent_back', 'graded', 'new_work', 'due_tomorrow')
      union all select distinct 'family', h.kind, g.guardian, h.assignment, h.student, h.at from h join (select student, guardian from student_guardians where active union select student, guardian from family_access_grants where active) g on g.student = h.student
                 where h.kind in ('missing', 'grade_in')
      union all select 'staff', h.kind, h.person, h.assignment, h.person, h.at from h where h.person is not null),
    due as (
      select t.*, ch.id as row_, ch.email, ch.push, coalesce((ch.told ->> t.kind)::timestamptz, p_now - case x.how when 'weekly' then interval '7 days' else interval '1 day' end) as told
        from them t join _cn_kinds() k on k.kind = t.kind left join class_notice_choices ch on coalesce(ch.student, ch.guardian, ch.person) = t.id
        cross join lateral (select case when ch.kinds ->> t.kind = any (k.hows) then ch.kinds ->> t.kind else k.how end as how) x
       where x.how <> 'off'
         -- never in quiet hours; what happened waits for the first pass after them
         and _after_quiet(case when ch.id is null then '21:00' else ch.quiet_from end, case when ch.id is null then '06:00' else ch.quiet_to end, p_now) <= p_now
         and (x.how = 'now' or x.how = 'daily' and after4 and coalesce(((ch.told ->> t.kind)::timestamptz at time zone _tz())::date < local_::date, true)
           or x.how = 'weekly' and friday and coalesce((ch.told ->> t.kind)::timestamptz < p_now - interval '5 days', true)))
    select d.who, d.id, max(d.row_::text)::uuid as row_, bool_or(d.email) as email, bool_or(d.push) as push, jsonb_object_agg(d.kind, d.n) as counts
      from (select who, id, kind, row_, email, push, count(*) as n from due where at > told and (who <> 'family' or _family_may_hear(about, id)) group by 1, 2, 3, 4, 5, 6) d group by d.who, d.id
  loop
    -- A person's row, made the first time they are told something
    if r.row_ is null then
      insert into class_notice_choices (student, guardian, person) values (case when r.who = 'student' then r.id end, case when r.who = 'family' then r.id end, case when r.who = 'staff' then r.id end)
        on conflict (org_id, (coalesce(student, guardian, person))) do nothing; end if;
    update class_notice_choices set told = told || (select jsonb_object_agg(k, p_now) from jsonb_object_keys(r.counts) k) where coalesce(student, guardian, person) = r.id;
    -- One not read yet takes the new things in, and nothing rings again
    select x.* into old from class_notices x left join notifications z on z.id = x.notification where coalesce(x.student, x.guardian, x.person) = r.id and x.read_at is null and z.read_at is null and x.changed_at > p_now - interval '20 hours'
       and (r.who <> 'staff' or z.id is not null) order by x.changed_at desc limit 1;
    if old.id is not null then
      c := (select jsonb_object_agg(k, coalesce((old.counts ->> k)::int, 0) + coalesce((r.counts ->> k)::int, 0)) from (select jsonb_object_keys(old.counts || r.counts) k) z);
      update class_notices set counts = c, changed_at = p_now where id = old.id;
      update notifications set body = _cn_words(c) where id = old.notification;
      n := n + 1; continue;
    end if;
    nid := null;
    if r.who = 'staff' then
      nid := (notify(r.id, 'learning.class_notice', jsonb_build_object('words', _cn_words(r.counts))) ->> 'id')::uuid;
      continue when nid is null;                                  -- no longer on the staff, or they turned it off in their bell
    end if;
    insert into class_notices (student, guardian, person, counts, made_at, changed_at, notification)
      values (case when r.who = 'student' then r.id end, case when r.who = 'family' then r.id end, case when r.who = 'staff' then r.id end, r.counts, p_now, p_now, nid);
    n := n + 1;
    continue when r.who = 'staff';
    -- Email goes only to someone who has signed in here before. A family starts with it on, a student with it off.
    if coalesce(r.email, r.who = 'family') then
      if r.who = 'student' then perform _queue_email('class_notice', null, s.email, s.first_name, 'News from your classes', _cn_outside('student'), _portal_link('student'), 'Open it') from students s where s.id = r.id and (s.auth_user_id is not null or o.kind <> 'district');
      else perform _queue_email('class_notice', null, g.email, g.full_name, 'News from school', _cn_outside('family'), _portal_link('family'), 'Open it') from guardians g where g.id = r.id and (g.auth_user_id is not null or o.kind <> 'district'); end if;
    end if;
    if coalesce(r.push, true) then
      insert into push_outbox (subscription, topic, title, body)
        select s.id, 'learning.class_notice', 'K12 Stack', _cn_outside(r.who) from push_subscriptions s where s.student = r.id or s.guardian = r.id;
    end if;
  end loop;
  return n;
end $$;
-- As the database's own timer, which sees every district (0680); each one's notices are made inside it
create function class_notices_run_all() returns int
language plpgsql security invoker set search_path = public as $$
declare o uuid; n int := 0;
begin
  -- A visitor's own copy of the demo is not swept: nothing happens in it that its visitor did not do
  for o in select g.id from organizations g join org_stacks s on s.org_id = g.id and s.stack_id = 'learning' where g.status = 'Active' and not g.spare and g.kind <> 'sandbox' loop
    perform set_config('k12.org', o::text, true);
    begin n := n + class_notices_run(); exception when others then raise warning 'class notices for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then perform cron.schedule('class-notices', '*/15 * * * *', 'select public.class_notices_run_all()'); end if;
end $$;

-- ===========================================================================
-- 4. Each person's own choices
-- ===========================================================================
create function _cn_me(p_as text) returns uuid language sql stable security definer set search_path = public as $$
  select case p_as when 'student' then current_student_id() when 'family' then current_guardian_id() when 'staff' then current_person_id() end
$$;
create function _cn_hour(t time) returns text language sql immutable set search_path = public as $$ select to_char(date '2000-01-01' + t, 'FMHH12:MI AM') $$;

create function save_class_notices(p_as text, p_sent_back text default null, p_due_tomorrow text default null, p_new_work text default null, p_graded text default null, p_missing text default null, p_grade_in text default null,
  p_waiting text default null, p_late_in text default null, p_email boolean default null, p_push boolean default null, p_quiet_from text default null, p_quiet_to text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := _cn_me(p_as); want jsonb; k record; qf time; qt time;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to choose.'); end if;
  if p_as = 'staff' and not has_capability(me, 'learning.class.teach') then return jsonb_build_object('allowed', false, 'reason', 'These are for people who teach a class.'); end if;
  want := jsonb_strip_nulls(jsonb_build_object('sent_back', p_sent_back, 'due_tomorrow', p_due_tomorrow, 'new_work', p_new_work, 'graded', p_graded, 'missing', p_missing, 'grade_in', p_grade_in, 'waiting', p_waiting, 'late_in', p_late_in));
  for k in select c.key, c.value, d.hows, d.label from jsonb_each_text(want) c left join _cn_kinds() d on d.kind = c.key and d.who = p_as loop
    if k.hows is null or not k.value = any (k.hows) then return jsonb_build_object('allowed', false, 'reason', format('Choose one of the ways for "%s".', coalesce(k.label, k.key))); end if;
  end loop;
  if (coalesce(p_quiet_from, '') <> '' and p_quiet_from !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$') or (coalesce(p_quiet_to, '') <> '' and p_quiet_to !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$') then return jsonb_build_object('allowed', false, 'reason', 'Choose the quiet hours from the lists.'); end if;
  qf := nullif(p_quiet_from, '')::time; qt := nullif(p_quiet_to, '')::time;
  if (qf is null) <> (qt is null) then return jsonb_build_object('allowed', false, 'reason', 'Choose when quiet hours start and when they end, or neither.'); end if;
  -- Daily and weekly notices go out from 4 PM. Hours that cover all of that evening would mean never.
  if qf is not null and not exists (select 1 from generate_series(0, 31) i, lateral (select ((_access_today() + time '16:00' + i * interval '15 minutes') at time zone _tz()) t) z where _after_quiet(qf, qt, z.t) <= z.t) then
    return jsonb_build_object('allowed', false, 'reason', 'Leave some time open between 4 PM and midnight, or nothing would reach you.'); end if;
  insert into class_notice_choices (student, guardian, person, kinds, email, push, quiet_from, quiet_to, saved_at)
    values (case when p_as = 'student' then me end, case when p_as = 'family' then me end, case when p_as = 'staff' then me end, want, p_email, p_push, qf, qt, now())
    on conflict (org_id, (coalesce(student, guardian, person))) do update set kinds = class_notice_choices.kinds || excluded.kinds, email = coalesce(excluded.email, class_notice_choices.email), push = coalesce(excluded.push, class_notice_choices.push),
      quiet_from = excluded.quiet_from, quiet_to = excluded.quiet_to, saved_at = now();
  -- A teacher's email is the choice their bell already has, so there is one answer and not two
  if p_as = 'staff' and p_email is not null then
    insert into notification_prefs (person, topic, channels) values (me, 'learning.class_notice', case when p_email then '{inapp,email}'::text[] else '{inapp}'::text[] end)
      on conflict (org_id, person, topic) do update set channels = excluded.channels || case when 'sms' = any (notification_prefs.channels) then '{sms}'::text[] else '{}'::text[] end, saved_at = now(); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- The screen, the same for everyone: what is new, and what they chose. Opening it marks it read.
create function _cn_screen(p_as text, p_me uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare ch class_notice_choices; mail boolean; ring boolean; new_ jsonb; mine jsonb; hours jsonb; fields jsonb;
begin
  select * into ch from class_notice_choices where coalesce(student, guardian, person) = p_me;
  if ch.id is null then ch.quiet_from := '21:00'; ch.quiet_to := '06:00'; end if;
  mail := case when p_as = 'staff' then coalesce((select 'email' = any (channels) from notification_prefs where person = p_me and topic in ('learning.class_notice', '*') order by topic = '*' limit 1), false) else coalesce(ch.email, p_as = 'family') end;
  ring := coalesce(ch.push, true);
  select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', _cn_words(x.counts), 'detail', _fs_time(x.changed_at), 'status', case when x.fresh then 'New' end, 'tone', case when x.fresh then 'warn' end,
      'open', case p_as when 'student' then '{"screen":"To do"}'::jsonb end)) order by x.changed_at desc) into new_
    from (select n.id, n.counts, n.changed_at, n.read_at is null and z.read_at is null as fresh from class_notices n left join notifications z on z.id = n.notification where coalesce(n.student, n.guardian, n.person) = p_me order by n.changed_at desc limit 20) x;
  select jsonb_agg(_gc_row(jsonb_build_object('id', k.kind, 'title', k.label, 'detail', k.about, 'value', _cn_how(h.how))) order by k.sort),
         jsonb_agg(_gc_f('p_' || k.kind, k.label, 'choice', true, h.how, jsonb_build_object('help', k.about, 'options', (select jsonb_agg(jsonb_build_object('value', o, 'label', _cn_how(o)) order by n) from unnest(k.hows) with ordinality u(o, n)))) order by k.sort)
    into mine, fields from _cn_kinds() k, lateral (select case when ch.kinds ->> k.kind = any (k.hows) then ch.kinds ->> k.kind else k.how end as how) h where k.who = p_as;
  hours := (select jsonb_agg(jsonb_build_object('value', to_char(t, 'HH24:MI'), 'label', _cn_hour(t)) order by i) from generate_series(0, 23) i, lateral (select time '00:00' + i * interval '1 hour' as t) z);
  mine := mine || jsonb_build_array(
    _gc_row(jsonb_build_object('id', 'email', 'title', 'By email', 'detail', 'One short email. It says only that there is something new.', 'value', case when mail then 'Yes' else 'No' end)),
    _gc_row(jsonb_build_object('id', 'quiet', 'title', 'Quiet hours', 'detail', 'Nothing is sent then. What happens waits until they end.', 'value', case when ch.quiet_from is null then 'None' else _cn_hour(ch.quiet_from) || ' to ' || _cn_hour(ch.quiet_to) end)))
    || case when p_as = 'staff' then '[]'::jsonb else jsonb_build_array(_gc_row(jsonb_build_object('id', 'push', 'title', 'On your phone or this browser', 'detail', 'After you turn notices on there. The phone looks for news now and then, so it can come late.', 'value', case when ring then 'Yes' else 'No' end))) end;
  fields := fields || jsonb_build_array(_gc_f('p_email', 'By email', 'yesno', false, case when mail then 'Yes' else 'No' end, '{"as":"bool"}'))
    || case when p_as = 'staff' then '[]'::jsonb else jsonb_build_array(_gc_f('p_push', 'On your phone or this browser', 'yesno', false, case when ring then 'Yes' else 'No' end, '{"as":"bool"}')) end
    || jsonb_build_array(_gc_f('p_quiet_from', 'Quiet hours start', 'choice', false, to_char(ch.quiet_from, 'HH24:MI'), jsonb_build_object('options', hours)), _gc_f('p_quiet_to', 'Quiet hours end', 'choice', false, to_char(ch.quiet_to, 'HH24:MI'), jsonb_build_object('options', hours)));
  if p_as <> 'staff' then update class_notices set read_at = now() where coalesce(student, guardian, person) = p_me and read_at is null; end if;
  return jsonb_build_object('intro', case p_as when 'student' then 'What is new in your classes, and what we tell you about.' when 'family' then 'What is new with your children''s work, and what we tell you about.' else 'What we tell you about the classes you teach.' end, 'private', true,
    'note', case when not _class_yes('lms_class_notices', true) then 'Your district has turned these notices off.' end,
    'actions', jsonb_build_array(_gc_a('choose', 'Change what we tell you', 'save_class_notices', jsonb_build_object('p_as', p_as), fields, '{"intro":"However much happens, you get one notice at a time.","submit":"Save","done":"Saved.","style":"primary"}')),
    'sections', jsonb_build_array(_gc_sec('Lately', new_, 'Nothing yet.', case when p_as = 'staff' then '{"footer":"These are in your bell too."}'::jsonb else '{}'::jsonb end),
      _gc_sec('What we tell you', mine, 'Nothing.', jsonb_build_object('footer', 'An email or a notice on a phone never names a student, a grade or an amount.'))));
end $$;
create function learning_class_notices_screen(p_args jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if current_person_id() is null or not has_capability(current_person_id(), 'learning.class.teach') then return null; end if;
  return _cn_screen('staff', current_person_id());
end $$;
select _register_provider('screen', 'learning.class_notices', 'learning', 'learning_class_notices_screen(jsonb)', 'learning/Class notices');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Class notices', array['cap:learning.class.teach']::text[]);
select _register_app_screen('learning', 'Class notices', 'Teaching and Learning', 'Class notices', 'bell', '_app_menu_may(text,text)', 19);

select pg_temp.swap('student_app()', $x$jsonb_build_object('screen', 'Calendar', 'symbol', 'calendar'))$x$, $x$jsonb_build_object('screen', 'Calendar', 'symbol', 'calendar'), jsonb_build_object('screen', 'Class notices', 'symbol', 'bell'))$x$);
select pg_temp.swap('student_screen(text,text,text)', $x$    when 'Calendar' then out := _fs_calendar(me, ref, true)$x$, $x$    when 'Class notices' then out := _cn_screen('student', me);
    when 'Calendar' then out := _fs_calendar(me, ref, true)$x$);
select pg_temp.swap('family_app()', $x$jsonb_build_object('screen', 'School news', 'symbol', 'megaphone')$x$, $x$jsonb_build_object('screen', 'School news', 'symbol', 'megaphone'), jsonb_build_object('screen', 'Class notices', 'symbol', 'bell')$x$);
select pg_temp.swap('family_screen(uuid,text,text,text)', $x$  if p_screen = 'School news' then$x$, $x$  if p_screen = 'Class notices' then return _fs_tidy(jsonb_build_object('allowed', true, 'screen', p_screen) || _cn_screen('family', me)); end if;
  if p_screen = 'School news' then$x$);

-- The phone's own look for news (0553) follows the same choices and the same quiet hours
select pg_temp.swap('family_news(timestamp with time zone)', $x$yes := exists (select 1 from _student_work(s, true) w where w.graded_at > since) or exists (select 1 from submissions x where x.student = s and x.returned_at > since); end if;$x$,
  $x$yes := exists (select 1 from class_notices n where n.student = s and n.read_at is null and n.changed_at > since) and coalesce((select push from class_notice_choices where student = s), true); end if;
  if g is not null and not yes then yes := exists (select 1 from class_notices n where n.guardian = g and n.read_at is null and n.changed_at > since) and coalesce((select push from class_notice_choices where guardian = g), true); end if;$x$);

-- A browser a student or a parent turned on
create function save_class_push(p_as text, p_endpoint text, p_p256dh text, p_auth text, p_device text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := case when p_as in ('student', 'family') then _cn_me(p_as) end; st uuid := case when p_as = 'student' then me end; gu uuid := case when p_as = 'family' then me end;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in.'); end if;
  if coalesce(p_endpoint, '') !~* '^https://([a-z0-9-]+\.)*(push\.services\.mozilla\.com|googleapis\.com|push\.apple\.com|notify\.windows\.com)/' or length(p_endpoint) > 1000 then
    return jsonb_build_object('allowed', false, 'reason', 'This browser''s notification service is not one K12 Stack sends to.'); end if;
  if length(coalesce(p_p256dh, '')) not between 80 and 100 or length(coalesce(p_auth, '')) not between 16 and 40 then return jsonb_build_object('allowed', false, 'reason', 'The browser did not give a complete subscription. Try again.'); end if;
  if (select count(*) from push_subscriptions where student = me or guardian = me) >= 10 and not exists (select 1 from push_subscriptions where endpoint = p_endpoint) then return jsonb_build_object('allowed', false, 'reason', 'Ten devices are already turned on. Turn one off first.'); end if;
  insert into push_subscriptions (student, guardian, endpoint, p256dh, auth, device) values (st, gu, p_endpoint, p_p256dh, p_auth, nullif(left(trim(coalesce(p_device, '')), 60), ''))
    on conflict (org_id, endpoint) do update set person = null, student = excluded.student, guardian = excluded.guardian, p256dh = excluded.p256dh, auth = excluded.auth, device = coalesce(excluded.device, push_subscriptions.device), failures = 0;
  return jsonb_build_object('allowed', true);
end $$;
create function remove_class_push(p_as text, p_endpoint text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := case when p_as in ('student', 'family') then _cn_me(p_as) end; n int;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in.'); end if;
  delete from push_subscriptions where endpoint = p_endpoint and (student = me or guardian = me);
  get diagnostics n = row_count;
  return jsonb_build_object('allowed', true, 'removed', n);
end $$;

-- Read only through the functions above
revoke all on work_sent_later, class_notice_choices, class_notices from anon, authenticated;
revoke all on function _class_yes(text, boolean), _pressed_at(), _sent_before(text, text, uuid, uuid, uuid), _cn_kinds(), _cn_how(text), _family_may_hear(uuid, uuid), _cn_happened(timestamptz, timestamptz, boolean), _cn_words(jsonb), _cn_outside(text),
  class_notices_run(timestamptz), class_notices_run_all(), _cn_me(text), _cn_hour(time), _cn_screen(text, uuid), learning_class_notices_screen(jsonb) from public, anon, authenticated;
revoke all on function submit_work_later(uuid, text, timestamptz, text, text, jsonb, jsonb, text, timestamptz, boolean), my_work_to_take(), grading_to_take(uuid),
  grade_work_later(uuid, uuid, text, timestamptz, timestamptz, numeric, text, jsonb, boolean, boolean, jsonb, boolean, boolean), add_work_comment_later(uuid, uuid, text, timestamptz, text, uuid, int, numeric, numeric),
  save_class_notices(text, text, text, text, text, text, text, text, text, boolean, boolean, text, text), save_class_push(text, text, text, text, text), remove_class_push(text, text) from public, anon;
grant execute on function submit_work_later(uuid, text, timestamptz, text, text, jsonb, jsonb, text, timestamptz, boolean), my_work_to_take(), grading_to_take(uuid),
  grade_work_later(uuid, uuid, text, timestamptz, timestamptz, numeric, text, jsonb, boolean, boolean, jsonb, boolean, boolean), add_work_comment_later(uuid, uuid, text, timestamptz, text, uuid, int, numeric, numeric),
  save_class_notices(text, text, text, text, text, text, text, text, text, boolean, boolean, text, text), save_class_push(text, text, text, text, text), remove_class_push(text, text) to authenticated;
select _hand_functions_to_app();
