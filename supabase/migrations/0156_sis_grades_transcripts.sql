-- 0156 SIS wave, phase 4: report cards and transcripts (docs/work-orders/2026-12-04-sis.md). Module `student`.
--
-- Grading periods; grades posted from the classroom by event; report cards; final grades and credit; GPA and rank
-- by district policy; graduation plan progress; the transcript.
--
-- NOT here: the passing standard, GPA scale, weighting and rank rules as law or policy (they are district settings
-- that cite local policy), the state graduation programs (district-entered requirements), and the state transcript
-- format, the Academic Achievement Record (source S-03). The transcript here is the district's record, not the AAR.

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('sis.grades.post', 'student_records', 'Grades', 'Post grades', 'Post each grading period''s grades for your own classes.', false, 50),
  ('sis.grades.manage', 'student_records', 'Grades', 'Manage grades and transcripts', 'Open and close grading periods, change a posted grade with a reason, finalize the year, enter transfer credit and issue transcripts, at your campuses.', true, 51)
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability)
  select b, 'sis.grades.post' from unnest(array['Teacher', 'Counselor', 'Assistant Principal', 'Principal']) b
  union all select b, 'sis.grades.manage' from unnest(array['Counselor', 'Assistant Principal', 'Principal', 'Manager', 'Assistant Director', 'Director']) b
on conflict do nothing;
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('sis_passing_grade', '70', 'The grade that earns credit. Set it from the district''s grading policy; confirm against state rule before relying on it.', 'Grades and transcripts', 'Passing grade', 'number', 'department:student_services'),
  ('sis_gpa_weighted', 'false', 'A district choice from local policy: add each course''s extra points (set per course) to the average.', 'Grades and transcripts', 'Show a weighted average', 'boolean', 'department:student_services'),
  ('sis_rank_enabled', 'false', 'A district choice. Class rank is governed by local policy and by state law on automatic admission: Pause and confirm before turning it on.', 'Grades and transcripts', 'Calculate class rank', 'boolean', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create table grading_periods (
  id uuid primary key default gen_random_uuid(),
  year uuid not null references school_years(id), seq int not null, name text not null,
  starts_on date not null, ends_on date not null check (ends_on >= starts_on),
  status text not null default 'Upcoming' check (status in ('Upcoming', 'Open', 'Closed'))   -- Open: teachers post. Closed: report cards are out.
);
create table posted_grades (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id), period uuid not null references grading_periods(id), course uuid not null references courses(id),
  course_title text not null, class_name text, teacher text, grade numeric(5, 2), comment text,
  posted_by uuid references people(id), posted_at timestamptz not null default now()
);
create table grade_changes (
  id uuid primary key default gen_random_uuid(),
  posted_grade uuid not null references posted_grades(id), student uuid not null references students(id),
  old_grade numeric(5, 2), new_grade numeric(5, 2), reason text not null, changed_by uuid references people(id), changed_at timestamptz not null default now()
);
create table course_weights (id uuid primary key default gen_random_uuid(), course uuid not null references courses(id), extra_points numeric(4, 2) not null default 0, label text);
create table transcript_entries (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id), year_name text not null, course uuid references courses(id),
  course_code text, course_title text not null, subject text, grade numeric(5, 2), credit_attempted numeric(4, 2) not null default 0, credit_earned numeric(4, 2) not null default 0,
  source text not null default 'district' check (source in ('district', 'transfer')), school text,
  entered_by uuid references people(id), entered_at timestamptz not null default now()
);
create table graduation_requirements (id uuid primary key default gen_random_uuid(), plan text not null, subject text not null, credits numeric(4, 2) not null, basis text);
create table student_grad_plans (id uuid primary key default gen_random_uuid(), student uuid not null references students(id), plan text not null, set_by uuid references people(id), set_at timestamptz not null default now());
select _org_table(t) from unnest(array['grading_periods', 'posted_grades', 'grade_changes', 'course_weights', 'transcript_entries', 'graduation_requirements', 'student_grad_plans']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['posted_grades', 'grade_changes', 'transcript_entries']::regclass[]) t;
create unique index grading_periods_one on grading_periods (org_id, year, name);
create unique index posted_grades_one on posted_grades (org_id, student, period, course);
create unique index course_weights_one on course_weights (org_id, course);
create unique index transcript_entries_one on transcript_entries (org_id, student, year_name, course) where source = 'district';
create unique index graduation_requirements_one on graduation_requirements (org_id, plan, subject);
create unique index student_grad_plans_one on student_grad_plans (org_id, student);
create index on posted_grades (student); create index on transcript_entries (student);
create policy gp_read on grading_periods for select to authenticated using (true);
create policy gr_read on graduation_requirements for select to authenticated using (true);
revoke select on posted_grades, grade_changes, transcript_entries, student_grad_plans, course_weights from authenticated;
insert into sis_fields (tbl, col, class, label, mask) values
  ('posted_grades', 'grade', 'education', 'Posted grade', 'none'), ('posted_grades', 'comment', 'education', 'Report card comment', 'none'),
  ('grade_changes', 'reason', 'education', 'Why a grade changed', 'none'), ('transcript_entries', 'grade', 'education', 'Final grade', 'none'),
  ('transcript_entries', 'credit_earned', 'education', 'Credit earned', 'none'), ('student_grad_plans', 'plan', 'education', 'Graduation plan', 'none');

-- ------------------------------------------------------------------ grading periods
create or replace function save_grading_period(p_year uuid, p_seq int, p_name text, p_starts date, p_ends date) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.grades.period', 'Setting up grading periods isn''t part of your role.', p_name); end if;
  if coalesce(trim(p_name), '') = '' or p_starts is null or p_ends is null or p_ends < p_starts then return jsonb_build_object('allowed', false, 'reason', 'A grading period needs a name, a first day and a last day.'); end if;
  insert into grading_periods (year, seq, name, starts_on, ends_on) values (p_year, coalesce(p_seq, 1), trim(p_name), p_starts, p_ends)
    on conflict (org_id, year, name) do update set seq = excluded.seq, starts_on = excluded.starts_on, ends_on = excluded.ends_on;
  return jsonb_build_object('allowed', true);
end $$;

-- Open: teachers may post. Closed: report cards are out to families and a grade changes only with a reason.
create or replace function set_grading_period_status(p_id uuid, p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.grades.manage') or cardinality(student_campus_scope(current_person_id())) = 0 then
    return refuse('sis.grades.period', 'Opening and closing grading periods isn''t part of your role.', p_status); end if;
  if p_status not in ('Upcoming', 'Open', 'Closed') then return jsonb_build_object('allowed', false, 'reason', 'A period is upcoming, open or closed.'); end if;
  update grading_periods set status = p_status where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such period.'); end if;
  perform write_audit('sis.grades.period', 'Allowed', format('%s %s', p_id, p_status));
  if p_status = 'Closed' then perform _publish('student.report_cards.issued', jsonb_build_object('period', p_id), null); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ posting, from the classroom, by event
-- Teaching and Learning's function: the teacher of the class posts its current averages for an open period.
create or replace function post_class_grades(p_class uuid, p_period uuid, p_comments jsonb default '{}') returns jsonb language plpgsql security definer set search_path = public as $$
declare c classes; g grading_periods; rows jsonb;
begin
  select * into c from classes where id = p_class;
  if not found or not _teaches(p_class) then return refuse('learning.grades.post', 'You post grades for your own classes.', p_class::text); end if;
  select * into g from grading_periods where id = p_period;
  if not found or g.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'That grading period isn''t open for posting.'); end if;
  select coalesce(jsonb_agg(jsonb_build_object('student', e.student, 'grade', _class_average(p_class, e.student, false), 'comment', p_comments ->> e.student::text)), '[]') into rows
    from class_enrollments e where e.class = p_class and e.starts_on <= g.ends_on and (e.ends_on is null or e.ends_on >= g.starts_on);
  perform _publish('learning.grades.posted', jsonb_build_object('class', p_class, 'class_name', c.name, 'course', c.course, 'period', p_period,
    'teacher', (select full_name from people where id = current_person_id()), 'posted_by', current_person_id(), 'grades', rows), null);
  return jsonb_build_object('allowed', true, 'posted', jsonb_array_length(rows), 'ungraded', (select count(*) from jsonb_array_elements(rows) x where x ->> 'grade' is null));
end $$;

-- Student Records' side: the posted grades become the official record for the period, while it is open.
create or replace function student_on_grades_posted(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; g grading_periods; x jsonb;
begin
  select payload into e from events where id = p_event;
  select * into g from grading_periods where id = (e ->> 'period')::uuid;
  if not found or g.status <> 'Open' then raise exception 'The grading period is not open for posting'; end if;
  for x in select * from jsonb_array_elements(e -> 'grades') loop
    insert into posted_grades (student, period, course, course_title, class_name, teacher, grade, comment, posted_by)
      values ((x ->> 'student')::uuid, g.id, (e ->> 'course')::uuid, (select title from courses where id = (e ->> 'course')::uuid), e ->> 'class_name', e ->> 'teacher',
              round((x ->> 'grade')::numeric, 0), nullif(trim(x ->> 'comment'), ''), (e ->> 'posted_by')::uuid)
      on conflict (org_id, student, period, course) do update set grade = excluded.grade, comment = coalesce(excluded.comment, posted_grades.comment), class_name = excluded.class_name,
        teacher = excluded.teacher, posted_by = excluded.posted_by, posted_at = now();
  end loop;
end $$;
revoke all on function student_on_grades_posted(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('student', 'learning.grades.posted', 'Record the posted grades as the official grades for the grading period', 'student_on_grades_posted')
on conflict (stack, pattern) do update set handler = excluded.handler, purpose = excluded.purpose;

create or replace function change_posted_grade(p_id uuid, p_grade numeric, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare g posted_grades;
begin
  select * into g from posted_grades where id = p_id for update;
  if not found or not _student_staff(g.student, 'sis.grades.manage') then return refuse('sis.grades.change', 'Changing that grade isn''t part of your role.', p_id::text); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why. A grade change is kept with its reason.'); end if;
  if p_grade is null or p_grade < 0 or p_grade > 120 then return jsonb_build_object('allowed', false, 'reason', 'Enter the new grade.'); end if;
  if g.posted_by = current_person_id() then return refuse('sis.grades.change', 'You posted this grade. Someone else changes it.', p_id::text); end if;
  insert into grade_changes (posted_grade, student, old_grade, new_grade, reason, changed_by) values (p_id, g.student, g.grade, p_grade, trim(p_reason), current_person_id());
  update posted_grades set grade = p_grade where id = p_id;
  perform write_audit('sis.grades.change', 'Allowed', format('%s: %s to %s', p_id, g.grade, p_grade));
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ the year's final grades and credit
create or replace function finalize_year_grades(p_year uuid, p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare y school_years; pass numeric := coalesce((_setting('sis_passing_grade') #>> '{}')::numeric, 70); n int;
begin
  if not _sis_campus_ok(p_campus, 'sis.grades.manage') then return refuse('sis.grades.finalize', 'Finalizing grades at that campus isn''t part of your role.', p_campus::text); end if;
  select * into y from school_years where id = p_year;
  if exists (select 1 from grading_periods where year = p_year and status <> 'Closed') then return jsonb_build_object('allowed', false, 'reason', 'Close every grading period first.'); end if;
  insert into transcript_entries (student, year_name, course, course_code, course_title, subject, grade, credit_attempted, credit_earned, entered_by)
    select g.student, y.name, g.course, c.code, c.title, c.subject, round(avg(g.grade), 0), coalesce(c.credit, 0), case when round(avg(g.grade), 0) >= pass then coalesce(c.credit, 0) else 0 end, current_person_id()
      from posted_grades g join grading_periods p on p.id = g.period join courses c on c.id = g.course join students s on s.id = g.student
     where p.year = p_year and s.campus = p_campus and g.grade is not null group by g.student, g.course, c.code, c.title, c.subject, c.credit
  on conflict (org_id, student, year_name, course) where source = 'district'
    do update set grade = excluded.grade, credit_attempted = excluded.credit_attempted, credit_earned = excluded.credit_earned, entered_at = now();
  get diagnostics n = row_count;
  perform write_audit('sis.grades.finalize', 'Allowed', format('%s final grades', n));
  return jsonb_build_object('allowed', true, 'entries', n);
end $$;

create or replace function add_transfer_credit(p_student uuid, p_year_name text, p_school text, p_course_title text, p_subject text, p_grade numeric, p_credit numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _student_staff(p_student, 'sis.grades.manage') then return refuse('sis.grades.transfer', 'Entering transfer credit for that student isn''t part of your role.', p_student::text); end if;
  if coalesce(trim(p_school), '') = '' or coalesce(trim(p_course_title), '') = '' or coalesce(trim(p_year_name), '') = '' or coalesce(p_credit, -1) < 0 then
    return jsonb_build_object('allowed', false, 'reason', 'Transfer credit needs the school, the year, the course and the credit.'); end if;
  insert into transcript_entries (student, year_name, course_title, subject, grade, credit_attempted, credit_earned, source, school, entered_by)
    values (p_student, trim(p_year_name), trim(p_course_title), nullif(trim(p_subject), ''), p_grade, p_credit, p_credit, 'transfer', trim(p_school), current_person_id());
  perform write_audit('sis.grades.transfer', 'Allowed', format('%s: %s from %s', p_student, p_course_title, p_school));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function set_course_weight(p_course uuid, p_extra numeric, p_label text default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.grades.weight', 'Course weights are set by Student Services, from local policy.', p_course::text); end if;
  insert into course_weights (course, extra_points, label) values (p_course, coalesce(p_extra, 0), nullif(trim(p_label), ''))
    on conflict (org_id, course) do update set extra_points = excluded.extra_points, label = excluded.label;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function save_graduation_requirement(p_plan text, p_subject text, p_credits numeric, p_basis text default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.grades.plan', 'Graduation plans are entered by Student Services.', p_plan); end if;
  if coalesce(trim(p_plan), '') = '' or coalesce(trim(p_subject), '') = '' or coalesce(p_credits, 0) <= 0 then return jsonb_build_object('allowed', false, 'reason', 'A requirement needs a plan, a subject and credits.'); end if;
  insert into graduation_requirements (plan, subject, credits, basis) values (trim(p_plan), trim(p_subject), p_credits, nullif(trim(p_basis), ''))
    on conflict (org_id, plan, subject) do update set credits = excluded.credits, basis = excluded.basis;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function set_student_grad_plan(p_student uuid, p_plan text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _student_staff(p_student, 'sis.grades.manage') then return refuse('sis.grades.plan', 'Setting that student''s graduation plan isn''t part of your role.', p_student::text); end if;
  if not exists (select 1 from graduation_requirements where plan = p_plan) then return jsonb_build_object('allowed', false, 'reason', 'That plan hasn''t been entered.'); end if;
  insert into student_grad_plans (student, plan, set_by) values (p_student, p_plan, current_person_id())
    on conflict (org_id, student) do update set plan = excluded.plan, set_by = excluded.set_by, set_at = now();
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ the academic record
-- Credit-weighted average of final grades; the weighted figure adds each course's extra points when the district turns it on.
create or replace function _student_gpa(p_student uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'average', round(sum(t.grade * t.credit_attempted) / nullif(sum(t.credit_attempted), 0), 2),
    'weighted', case when coalesce((_setting('sis_gpa_weighted') #>> '{}')::boolean, false)
                     then round(sum((t.grade + coalesce(w.extra_points, 0)) * t.credit_attempted) / nullif(sum(t.credit_attempted), 0), 2) end,
    'credits_attempted', coalesce(sum(t.credit_attempted), 0), 'credits_earned', coalesce(sum(t.credit_earned), 0))
    from transcript_entries t left join course_weights w on w.course = t.course where t.student = p_student and t.grade is not null and t.credit_attempted > 0
$$;
revoke all on function _student_gpa(uuid) from public, anon, authenticated;

create or replace function _transcript(p_student uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'student', (select jsonb_build_object('name', first_name || ' ' || last_name, 'number', local_id, 'grade', grade, 'campus', (select name from records where id = campus), 'born', sis_mask(birth_date::text, 'year')) from students where id = p_student),
    'years', (select coalesce(jsonb_agg(jsonb_build_object('year', y.year_name, 'entries', y.entries) order by y.year_name), '[]')
                from (select t.year_name, jsonb_agg(jsonb_build_object('code', t.course_code, 'title', t.course_title, 'subject', t.subject, 'grade', t.grade, 'attempted', t.credit_attempted, 'earned', t.credit_earned,
                               'source', t.source, 'school', t.school) order by t.course_title) entries from transcript_entries t where t.student = p_student group by t.year_name) y),
    'gpa', _student_gpa(p_student),
    'rank', case when coalesce((_setting('sis_rank_enabled') #>> '{}')::boolean, false) then
              (select jsonb_build_object('rank', r.rnk, 'of', r.n) from (select s.id, rank() over (order by coalesce((_student_gpa(s.id) ->> 'weighted')::numeric, (_student_gpa(s.id) ->> 'average')::numeric) desc nulls last) rnk, count(*) over () n
                 from students s, students me where me.id = p_student and s.campus = me.campus and s.grade = me.grade and s.status = 'enrolled') r where r.id = p_student) end,
    'plan', (select jsonb_build_object('plan', p.plan, 'subjects', (select coalesce(jsonb_agg(jsonb_build_object('subject', q.subject, 'required', q.credits,
                'earned', (select coalesce(sum(t.credit_earned), 0) from transcript_entries t where t.student = p_student and t.subject = q.subject)) order by q.subject), '[]')
                from graduation_requirements q where q.plan = p.plan)) from student_grad_plans p where p.student = p_student))
$$;
revoke all on function _transcript(uuid) from public, anon, authenticated;

create or replace function student_transcript(p_student uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _student_staff(p_student, 'sis.grades.manage'),
    'plans', (select coalesce(jsonb_agg(distinct plan), '[]') from graduation_requirements)) || _transcript(p_student)
   where _student_staff(p_student, 'campus.students.view')
$$;

-- An official copy leaves the district: purpose and destination, and it is in the student's access log.
create or replace function issue_transcript(p_student uuid, p_purpose text, p_destination text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _student_staff(p_student, 'sis.grades.manage') then return refuse('sis.transcript.issue', 'Issuing that student''s transcript isn''t part of your role.', p_student::text); end if;
  if length(coalesce(trim(p_purpose), '')) < 5 or coalesce(trim(p_destination), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say what it is for and where it is going.'); end if;
  insert into sensitive_access_log (person, student, action, field, reason, detail) values (current_person_id(), p_student, 'export', 'transcript', trim(p_purpose), jsonb_build_object('destination', trim(p_destination)));
  return jsonb_build_object('allowed', true, 'issued_at', now(), 'district', (select name from organizations where id = current_org()),
    'note', 'District transcript. The state''s Academic Achievement Record format is not built: Pause and confirm (S-03).') || _transcript(p_student);
end $$;

create or replace function _report_card(p_student uuid, p_period uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('period', g.name, 'period_id', g.id, 'status', g.status,
    'grades', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'course', x.course_title, 'teacher', x.teacher, 'grade', x.grade, 'comment', x.comment) order by x.course_title), '[]')
                 from posted_grades x where x.student = p_student and x.period = g.id),
    'absences', (select count(*) from (select distinct a.day from attendance a where a.student = p_student and a.day between g.starts_on and g.ends_on) d where _att_kind(_daily_code(p_student, d.day)) like 'absent%'),
    'tardies', (select count(*) from (select distinct a.day from attendance a where a.student = p_student and a.day between g.starts_on and g.ends_on) d where _att_kind(_daily_code(p_student, d.day)) like 'tardy%'))
    from grading_periods g where g.id = p_period
$$;
revoke all on function _report_card(uuid, uuid) from public, anon, authenticated;

create or replace function report_card(p_student uuid, p_period uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'student', (select first_name || ' ' || last_name from students where id = p_student), 'can_manage', _student_staff(p_student, 'sis.grades.manage'))
         || _report_card(p_student, p_period)
   where _student_staff(p_student, 'campus.students.view')
$$;

-- Families see a report card once the period is closed, through the parent-rights engine (area `grades`).
create or replace function family_report_cards(p_student uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  v := portal_view(p_student, 'grades');
  if not (v ->> 'allowed')::boolean then return v; end if;
  return jsonb_build_object('allowed', true, 'passing', coalesce((_setting('sis_passing_grade') #>> '{}')::numeric, 70),
    'cards', (select coalesce(jsonb_agg(_report_card(p_student, g.id) order by g.ends_on desc), '[]') from grading_periods g
               where g.status = 'Closed' and exists (select 1 from posted_grades x where x.student = p_student and x.period = g.id)));
end $$;

-- ------------------------------------------------------------------ the Report cards screen
create or replace function grades_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() p, student_campus_scope(current_person_id()) scope, has_capability(current_person_id(), 'sis.grades.manage') mgr,
                     coalesce((_setting('sis_passing_grade') #>> '{}')::numeric, 70) pass, current_school_year() y),
       per as (select g.* from grading_periods g, me where g.year = me.y),
       cur as (select * from per where status = 'Open' order by seq limit 1),
       last_ as (select * from per where status in ('Open', 'Closed') order by (status = 'Open') desc, seq desc limit 1)
  select jsonb_build_object('allowed', true, 'can_manage', me.mgr, 'can_setup', has_capability(me.p, 'sis.calendar.manage'), 'passing', me.pass, 'year', me.y,
    'year_name', (select name from school_years where id = me.y),
    'periods', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'seq', seq, 'name', name, 'starts_on', starts_on, 'ends_on', ends_on, 'status', status,
                  'posted', (select count(*) from posted_grades x where x.period = per.id)) order by seq), '[]') from per),
    'open', (select jsonb_build_object('id', id, 'name', name) from cur),
    'my_classes', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'students', (select count(*) from class_enrollments e where e.class = c.id and (e.ends_on is null or e.ends_on >= current_date)),
                    'posted', (select count(*) from posted_grades x, cur where x.period = cur.id and x.course = c.course and x.class_name = c.name)) order by c.name), '[]')
                    from classes c where c.status = 'active' and _teaches(c.id)),
    'classes', (select coalesce(jsonb_agg(jsonb_build_object('name', c.name, 'campus', (select name from records where id = c.campus),
                    'teacher', (select string_agg(p.full_name, ', ') from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher' and s.ends_on is null),
                    'students', (select count(*) from class_enrollments e where e.class = c.id and (e.ends_on is null or e.ends_on >= current_date)),
                    'posted', (select count(*) from posted_grades x, cur where x.period = cur.id and x.course = c.course and x.class_name = c.name)) order by c.name), '[]')
                  from classes c where me.mgr and exists (select 1 from cur) and c.status = 'active' and c.campus = any (me.scope)
                   and exists (select 1 from class_enrollments e where e.class = c.id and (e.ends_on is null or e.ends_on >= current_date))),
    'failing', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'student_id', x.student, 'student', (select last_name || ', ' || first_name from students where id = x.student),
                    'course', x.course_title, 'teacher', x.teacher, 'grade', x.grade) order by x.grade, 3), '[]')
                  from posted_grades x join last_ on last_.id = x.period join students s on s.id = x.student where me.mgr and s.campus = any (me.scope) and x.grade < me.pass),
    'last_period', (select name from last_),
    'changes', (select coalesce(jsonb_agg(jsonb_build_object('student', (select first_name || ' ' || last_name from students where id = c.student), 'course', (select course_title from posted_grades where id = c.posted_grade),
                    'old', c.old_grade, 'new', c.new_grade, 'reason', c.reason, 'by', (select full_name from people where id = c.changed_by), 'at', c.changed_at) order by c.changed_at desc), '[]')
                  from (select c.* from grade_changes c join students s on s.id = c.student, me where me.mgr and s.campus = any (me.scope) order by c.changed_at desc limit 50) c),
    'requirements', (select coalesce(jsonb_agg(jsonb_build_object('plan', plan, 'subject', subject, 'credits', credits, 'basis', basis) order by plan, subject), '[]') from graduation_requirements),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name) order by u.name), '[]') from org_units u where me.mgr and u.kind = 'campus' and u.location = any (me.scope)),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name) order by s.last_name, s.first_name), '[]') from students s where me.mgr and s.status = 'enrolled' and s.campus = any (me.scope)))
    from me where me.mgr or has_capability(me.p, 'sis.grades.post')
$$;

grant execute on function save_grading_period(uuid, int, text, date, date), set_grading_period_status(uuid, text), post_class_grades(uuid, uuid, jsonb),
  change_posted_grade(uuid, numeric, text), finalize_year_grades(uuid, uuid), add_transfer_credit(uuid, text, text, text, text, numeric, numeric),
  set_course_weight(uuid, numeric, text), save_graduation_requirement(text, text, numeric, text), set_student_grad_plan(uuid, text),
  student_transcript(uuid), issue_transcript(uuid, text, text), report_card(uuid, uuid), family_report_cards(uuid), grades_overview() to authenticated;
select _hand_functions_to_app();
