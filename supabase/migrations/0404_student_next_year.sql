-- 0404 Moving every student to the next school year (docs/work-orders/2026-12-23-student-record.md). Student Records, module `student`.
--
-- A plan says where each student goes: the next grade, the same grade again, finished, or leaving. Campuses correct their own
-- students, Student Services says which campus each grade goes to, a second person approves, and the year starts in one step.
-- It can be rehearsed any time (everything runs, the numbers come back, nothing is kept) and undone until the new year is in use.
--
-- NOT here: the state's rules on promotion and retention. A student kept in a grade needs a reason from a person; which reasons
-- the law allows, and who has to agree, is not built in. UNVERIFIED — LEGAL REVIEW REQUIRED.

insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('sis_last_grade', '12', 'A district choice: the highest grade taught here. A student in it finishes when the year ends.', 'Enrollment', 'Highest grade', 'number', 'department:student_services'),
  ('sis_undo_year_days', '14', 'A district choice: how many days after a new year starts the move can still be undone. It can''t be once the new year has grades or attendance.', 'Enrollment', 'Days a new year can be undone', 'number', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create table year_plans (
  id          uuid primary key default gen_random_uuid(),
  year        uuid not null references school_years(id),          -- the year students are moving into
  from_year   uuid not null references school_years(id),
  status      text not null default 'Draft' check (status in ('Draft', 'Approved', 'Started')),
  made_by     uuid references people(id), made_at timestamptz not null default now(),
  changed_by  uuid[] not null default '{}',                       -- everyone who changed it since: none of them approves it
  approved_by uuid references people(id), approved_at timestamptz,
  started_by  uuid references people(id), started_at timestamptz,
  counts      jsonb
);
create table year_moves (
  id             uuid primary key default gen_random_uuid(),
  plan           uuid not null references year_plans(id) on delete cascade,
  student        uuid not null references students(id),
  from_campus    uuid not null, from_grade text,
  action         text not null check (action in ('next', 'same_grade', 'finished', 'leaving')),
  to_campus      uuid, to_grade text,
  by_hand        boolean not null default false,
  reason         text,
  set_by         uuid references people(id), set_at timestamptz not null default now(),
  old_enrollment uuid, new_enrollment uuid                       -- filled when the year starts, for undo
);
-- Where a grade goes when a campus doesn't teach it: "going into 6 from Riverbend: Lakeview Middle". The district's own list, kept from year to year.
create table campus_feeders (
  id        uuid primary key default gen_random_uuid(),
  campus    uuid not null, grade text not null, to_campus uuid not null,
  set_by    uuid references people(id), set_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['year_plans', 'year_moves', 'campus_feeders']::regclass[]) t;
select _legal_hold_guard_on('year_moves'::regclass);
create unique index year_plans_one on year_plans (org_id, year);
create unique index year_moves_one on year_moves (org_id, plan, student);
create index on year_moves (plan, from_campus);
create index on year_moves (student);
create unique index campus_feeders_one on campus_feeders (org_id, campus, grade);
revoke all on year_plans, year_moves, campus_feeders from authenticated, anon;
insert into sis_fields (tbl, col, class, label, mask) values
  ('year_moves', 'action', 'education', 'What happens next year', 'none'), ('year_moves', 'reason', 'restricted', 'Why a student stays in a grade or leaves', 'hidden')
on conflict do nothing;

-- ------------------------------------------------------------------ grades in order
create or replace function _grade_no(p text) returns int language sql immutable set search_path = public as $$
  select case when upper(trim(p)) in ('EE', 'PK3') then -2 when upper(trim(p)) in ('PK', 'PK4') then -1 when upper(trim(p)) in ('K', 'KG', 'KN') then 0
              when trim(p) ~ '^[0-9]{1,2}$' then trim(p)::int end
$$;
-- The next grade, written the way this district writes its grades (1 or 01, K or KG). Null after the last one, or when the grade isn't one we know.
create or replace function _next_grade(p text) returns text language sql stable security definer set search_path = public as $$
  select case when _grade_no(p) is null or _grade_no(p) >= coalesce((_setting('sis_last_grade') #>> '{}')::int, 12) then null
    when _grade_no(p) = -2 then coalesce((select grade from students where _grade_no(grade) = -1 limit 1), 'PK')
    when _grade_no(p) = -1 then coalesce((select grade from students where _grade_no(grade) = 0 limit 1), 'K')
    else lpad((_grade_no(p) + 1)::text, case when _grade_no(p) + 1 < 10 and exists (select 1 from students where grade ~ '^0[1-9]$') then 2 else 1 end
              + case when _grade_no(p) + 1 >= 10 then 1 else 0 end, '0') end
$$;

-- ------------------------------------------------------------------ the plan
-- Whose students a person plans for: every campus for Student Services, their own campuses for a campus office.
create or replace function _office_scope(p_person uuid) returns uuid[] language sql stable security definer set search_path = public as $$
  select case when has_capability(p_person, 'sis.calendar.manage') then coalesce((select array_agg(distinct location) from org_units where kind = 'campus' and location is not null), '{}') else student_campus_scope(p_person) end
$$;
-- Already enrolled in the new year itself, such as a kindergartner registered in the spring. The plan leaves them where they are.
create or replace function _already_in(p_student uuid, p_year uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from enrollments where student = p_student and year = p_year and exited_on is null)
$$;
-- The campus a grade goes to from this one: the district's list first, then the same campus when it teaches that grade.
create or replace function _next_campus(p_campus uuid, p_grade text) returns uuid language sql stable security definer set search_path = public as $$
  select coalesce((select to_campus from campus_feeders where campus = p_campus and grade = p_grade),
                  case when _grade_no(p_grade) <= (select max(_grade_no(grade)) from students where status = 'enrolled' and campus = p_campus) then p_campus end)
$$;
create or replace function _year_plan(p_year uuid) returns year_plans language sql stable security definer set search_path = public as $$
  select * from year_plans where year = p_year
$$;

-- Works out every row nobody has set by hand. A row set by hand goes back to automatic if the student has moved since.
create or replace function _fill_year_plan(p_plan uuid) returns void language plpgsql security definer set search_path = public as $$
declare y uuid := (select year from year_plans where id = p_plan);
begin
  delete from year_moves m using students s where m.plan = p_plan and s.id = m.student
    and (not m.by_hand or s.status <> 'enrolled' or s.campus is distinct from m.from_campus or s.grade is distinct from m.from_grade or _already_in(s.id, y));
  with g as (select grade, _next_grade(grade) nxt, _grade_no(grade) no from (select distinct grade from students where status = 'enrolled') x),
  top as (select campus, max(_grade_no(grade)) top from students where status = 'enrolled' group by campus)
  insert into year_moves (plan, student, from_campus, from_grade, action, to_campus, to_grade)
  select p_plan, s.id, s.campus, s.grade, case when g.nxt is null and g.no is not null then 'finished' else 'next' end,
         case when g.nxt is null then null else coalesce(f.to_campus, case when _grade_no(g.nxt) <= top.top then s.campus end) end, g.nxt
    from students s join top on top.campus = s.campus left join g on g.grade is not distinct from s.grade
    left join campus_feeders f on f.campus = s.campus and f.grade = g.nxt
   where s.status = 'enrolled' and s.campus is not null and not _already_in(s.id, y)
  on conflict (org_id, plan, student) do nothing;
end $$;

create or replace function plan_next_year(p_year uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare y school_years; o school_years; p year_plans;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.plan', 'Planning the next year is done by Student Services.', p_year::text); end if;
  select * into y from school_years where id = p_year;
  select * into o from school_years where status = 'Current';
  if y.id is null or y.status <> 'Planning' then return jsonb_build_object('allowed', false, 'reason', 'Pick a year that is still being planned.'); end if;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'Mark this school year as current first.'); end if;
  if y.starts_on <= o.ends_on then return jsonb_build_object('allowed', false, 'reason', format('%s starts before %s ends. Fix the dates first.', y.name, o.name)); end if;
  insert into year_plans (year, from_year, made_by) values (y.id, o.id, current_person_id()) on conflict (org_id, year) do nothing;
  select * into p from year_plans where year = y.id for update;
  perform _fill_year_plan(p.id);
  update year_plans set status = 'Draft', from_year = o.id, approved_by = null, approved_at = null, made_by = current_person_id(), made_at = now(), changed_by = '{}' where id = p.id;
  perform write_audit('sis.year.plan', 'Allowed', y.name);
  return jsonb_build_object('allowed', true, 'students', (select count(*) from year_moves where plan = p.id));
end $$;

-- A change sends the plan back for approval, and whoever made the change can't be the one who approves it.
create or replace function _year_plan_changed(p_plan uuid) returns void language sql security definer set search_path = public as $$
  update year_plans set status = 'Draft', approved_by = null, approved_at = null, changed_by = case when current_person_id() = any (changed_by) then changed_by else changed_by || current_person_id() end where id = p_plan
$$;
-- Where one grade goes from one campus. Kept for next time as well.
create or replace function set_campus_feeder(p_year uuid, p_campus uuid, p_grade text, p_to_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare p year_plans; n int;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.feeder', 'Student Services says which campus each grade goes to.', p_grade); end if;
  if not exists (select 1 from org_units where kind = 'campus' and location = p_to_campus) or not exists (select 1 from org_units where kind = 'campus' and location = p_campus) then
    return jsonb_build_object('allowed', false, 'reason', 'Pick a campus.'); end if;
  select * into p from year_plans where year = p_year for update;                     -- one change at a time, and none while the year is starting
  if p.status = 'Started' then return jsonb_build_object('allowed', false, 'reason', 'That year has already started.'); end if;
  insert into campus_feeders (campus, grade, to_campus, set_by) values (p_campus, p_grade, p_to_campus, current_person_id())
    on conflict (org_id, campus, grade) do update set to_campus = excluded.to_campus, set_by = excluded.set_by, set_at = now();
  update year_moves set to_campus = p_to_campus where plan = p.id and from_campus = p_campus and to_grade = p_grade and action = 'next' and not by_hand;
  get diagnostics n = row_count;
  perform _year_plan_changed(p.id);
  perform write_audit('sis.year.feeder', 'Allowed', format('grade %s, %s students', p_grade, n));
  return jsonb_build_object('allowed', true, 'students', n);
end $$;

-- One student, by the office of the campus they are at now. 'auto' puts the student back to what the plan works out.
create or replace function set_next_year(p_year uuid, p_student uuid, p_action text, p_to_campus uuid default null, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p year_plans; m year_moves; nxt text;
begin
  if not _student_staff(p_student, 'sis.enroll.manage') and not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.student', 'That student''s next year isn''t yours to set.', p_student::text); end if;
  select * into p from year_plans where year = p_year for update;                     -- one change at a time, and none while the year is starting
  if p.id is null then return jsonb_build_object('allowed', false, 'reason', 'Student Services hasn''t started the plan for that year.'); end if;
  if p.status = 'Started' then return jsonb_build_object('allowed', false, 'reason', 'That year has already started. Transfer or withdraw the student instead.'); end if;
  if p_action not in ('next', 'same_grade', 'finished', 'leaving', 'auto') then return jsonb_build_object('allowed', false, 'reason', 'Pick what happens next year.'); end if;
  select * into m from year_moves where plan = p.id and student = p_student for update;
  if m.id is null then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in the plan yet. Ask Student Services to refresh it.'); end if;
  if p_action = 'auto' then
    delete from year_moves where id = m.id;
    perform _fill_year_plan(p.id);
  else
    if p_action <> 'next' and length(coalesce(trim(p_reason), '')) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say why. The reason is kept with the student''s record.'); end if;
    if p_to_campus is not null and not exists (select 1 from org_units where kind = 'campus' and location = p_to_campus) then return jsonb_build_object('allowed', false, 'reason', 'Pick a campus.'); end if;
    nxt := case p_action when 'next' then _next_grade(m.from_grade) when 'same_grade' then m.from_grade end;
    if p_action = 'next' and nxt is null then return jsonb_build_object('allowed', false, 'reason', 'There is no next grade after this one. Choose finished, or the same grade again.'); end if;
    update year_moves set action = p_action, to_grade = nxt, by_hand = true, reason = nullif(trim(p_reason), ''), set_by = current_person_id(), set_at = now(),
      to_campus = case p_action when 'same_grade' then coalesce(p_to_campus, from_campus)
                                when 'next' then coalesce(p_to_campus, _next_campus(m.from_campus, nxt)) end
     where id = m.id;
  end if;
  perform _year_plan_changed(p.id);
  perform write_audit('sis.year.student', 'Allowed', format('%s %s', p_student, p_action));
  return jsonb_build_object('allowed', true);
end $$;

-- What stands between this plan and a start. Empty when it is ready to approve.
create or replace function _year_plan_problems(p year_plans) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('what', what, 'count', n) order by srt), '[]') from (
    select 1 srt, 'students have a grade this list doesn''t know. Correct it on the student''s record.' what, count(*) n from year_moves where plan = p.id and action = 'next' and to_grade is null
    union all select 2, 'students have no campus for their next grade. Choose where each grade goes.', count(*) from year_moves where plan = p.id and action = 'next' and to_grade is not null and to_campus is null
    union all select 3, 'enrolled students aren''t in the plan, or have moved since it was made. Refresh it.', count(*) from students s left join year_moves m on m.plan = p.id and m.student = s.id
       where s.status = 'enrolled' and s.campus is not null and not _already_in(s.id, p.year) and (m.id is null or m.from_campus <> s.campus or m.from_grade is distinct from s.grade)
    union all select 4, 'enrolled students have no campus on their record.', count(*) from students where status = 'enrolled' and campus is null) x where n > 0
$$;

create or replace function approve_next_year(p_year uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare p year_plans; bad jsonb;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.approve', 'Approving the next year is done by Student Services.', p_year::text); end if;
  select * into p from year_plans where year = p_year for update;                     -- one change at a time, and none while the year is starting
  if p.id is null or p.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'There is no plan waiting for approval.'); end if;
  if p.made_by = current_person_id() or current_person_id() = any (p.changed_by) then return refuse('sis.year.approve', 'You made or changed this plan. Someone else approves it.', p_year::text); end if;
  bad := _year_plan_problems(p);
  if bad <> '[]' then return jsonb_build_object('allowed', false, 'reason', format('%s %s', bad -> 0 ->> 'count', bad -> 0 ->> 'what')); end if;
  update year_plans set status = 'Approved', approved_by = current_person_id(), approved_at = now() where id = p.id;
  perform write_audit('sis.year.approve', 'Allowed', p_year::text);
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ the start itself, all or nothing
create or replace function _start_year(p_plan uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare p year_plans; o school_years; y school_years; r jsonb;
begin
  select * into p from year_plans where id = p_plan;
  select * into o from school_years where id = p.from_year; select * into y from school_years where id = p.year;
  -- Someone who left after the plan was made has already left. They aren't moved, and an undo doesn't bring them back
  delete from year_moves m using students s where m.plan = p.id and s.id = m.student and s.status <> 'enrolled';
  update year_moves m set old_enrollment = e.id, new_enrollment = case when m.action in ('next', 'same_grade') then gen_random_uuid() end
    from enrollments e where m.plan = p.id and e.student = m.student and e.exited_on is null;
  update year_moves set new_enrollment = gen_random_uuid() where plan = p.id and action in ('next', 'same_grade') and new_enrollment is null;
  update enrollments e set exited_on = greatest(e.entered_on, o.ends_on), exit_note = case m.action when 'leaving' then coalesce(m.reason, 'Not returning') when 'finished' then 'Finished' else 'End of the school year' end
    from year_moves m where m.plan = p.id and e.id = m.old_enrollment;
  insert into enrollments (id, student, year, campus, grade, entered_on, created_by)
    select m.new_enrollment, m.student, y.id, m.to_campus, m.to_grade, y.starts_on, current_person_id() from year_moves m where m.plan = p.id and m.action in ('next', 'same_grade');
  update students s set campus = m.to_campus, grade = m.to_grade from year_moves m where m.plan = p.id and s.id = m.student and m.action in ('next', 'same_grade')
     and (s.campus, s.grade) is distinct from (m.to_campus, m.to_grade);
  update students s set status = case m.action when 'finished' then 'graduated' else 'withdrawn' end, withdrawn_on = o.ends_on
    from year_moves m where m.plan = p.id and s.id = m.student and m.action in ('finished', 'leaving');
  update school_years set status = 'Closed' where id = o.id;
  update school_years set status = 'Current' where id = y.id;
  select jsonb_build_object('students', count(*), 'next', count(*) filter (where action = 'next'), 'same_grade', count(*) filter (where action = 'same_grade'), 'finished', count(*) filter (where action = 'finished'),
           'leaving', count(*) filter (where action = 'leaving'), 'new_campus', count(*) filter (where to_campus <> from_campus),
           'by_campus', (select coalesce(jsonb_agg(jsonb_build_object('campus', c.name, 'students', c.n) order by c.name), '[]') from (select (select name from org_units u where u.kind = 'campus' and u.location = x.to_campus limit 1) name, count(*) n
                            from year_moves x where x.plan = p.id and x.to_campus is not null group by x.to_campus) c))
    into r from year_moves where plan = p.id;
  update year_plans set status = 'Started', started_by = current_person_id(), started_at = now(), counts = r where id = p.id;
  return r;
end $$;

create or replace function _may_start_year(p year_plans) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare bad jsonb;
begin
  if p.id is null then return jsonb_build_object('allowed', false, 'reason', 'There is no plan for that year yet.'); end if;
  if p.status = 'Started' then return jsonb_build_object('allowed', false, 'reason', 'That year has already started.'); end if;
  bad := _year_plan_problems(p);
  if bad <> '[]' then return jsonb_build_object('allowed', false, 'reason', format('%s %s', bad -> 0 ->> 'count', bad -> 0 ->> 'what')); end if;
  return null;
end $$;

-- Does the whole start, reads the numbers, and puts everything back.
create or replace function rehearse_next_year(p_year uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare p year_plans := _year_plan(p_year); no_ jsonb; r jsonb; t0 timestamptz := clock_timestamp();
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.rehearse', 'Rehearsing the next year is done by Student Services.', p_year::text); end if;
  no_ := _may_start_year(p); if no_ is not null then return no_; end if;
  begin
    r := _start_year(p.id);
    r := r || jsonb_build_object('check', jsonb_build_object('enrolled', (select count(*) from students where status = 'enrolled'), 'rows', (select count(*) from enrollments where exited_on is null)));
    raise exception 'rehearsed' using errcode = 'P0R01';
  exception when sqlstate 'P0R01' then null; end;
  perform write_audit('sis.year.rehearse', 'Allowed', format('%s students', r ->> 'students'));
  return jsonb_build_object('allowed', true, 'counts', r, 'seconds', round(extract(epoch from clock_timestamp() - t0)::numeric, 1));
end $$;

create or replace function start_next_year(p_year uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare p year_plans; no_ jsonb; r jsonb; o school_years;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.start', 'Starting the new year is done by Student Services.', p_year::text); end if;
  select * into p from year_plans where year = p_year for update;
  lock table students, enrollments in share row exclusive mode;                        -- nobody is enrolled, moved or withdrawn while every student moves
  no_ := _may_start_year(p); if no_ is not null then return no_; end if;
  if p.status <> 'Approved' then return jsonb_build_object('allowed', false, 'reason', 'Someone else has to approve the plan first.'); end if;
  select * into o from school_years where id = p.from_year;
  if o.status <> 'Current' then return jsonb_build_object('allowed', false, 'reason', 'The plan was made from a year that is no longer current. Refresh it.'); end if;
  if current_date <= o.ends_on then return jsonb_build_object('allowed', false, 'reason', format('%s runs through %s. You can rehearse the start until then.', o.name, to_char(o.ends_on, 'FMMonth FMDD, YYYY'))); end if;
  r := _start_year(p.id);
  perform _publish('student.year.started', jsonb_build_object('year', p.year, 'from_year', o.id, 'from_ends_on', o.ends_on, 'students', r -> 'students'), null);
  -- Buses, and anyone else who follows one student, hear only about those whose campus changed or who left
  perform _publish('student.enrollment.started', jsonb_build_object('student', m.student, 'campus', m.to_campus, 'grade', m.to_grade, 'on', (select starts_on from school_years where id = p.year)), null)
    from year_moves m where m.plan = p.id and m.action in ('next', 'same_grade') and m.to_campus <> m.from_campus;
  perform _publish('student.enrollment.ended', jsonb_build_object('student', m.student, 'campus', m.from_campus, 'on', o.ends_on), null) from year_moves m where m.plan = p.id and m.action in ('finished', 'leaving');
  perform write_audit('sis.year.start', 'Allowed', format('%s students moved', r ->> 'students'));
  return jsonb_build_object('allowed', true, 'counts', r);
end $$;

create or replace function _why_no_undo(p year_plans) returns text language sql stable security definer set search_path = public as $$
  select case when p.id is null or p.status <> 'Started' then 'That year hasn''t started.'
    when (select status from school_years where id = p.year) <> 'Current' then 'That year is no longer the current one.'
    when p.started_at < now() - make_interval(days => coalesce((_setting('sis_undo_year_days') #>> '{}')::int, 14)) then format('It started more than %s days ago.', coalesce((_setting('sis_undo_year_days') #>> '{}')::int, 14))
    when exists (select 1 from attendance a where a.day >= (select starts_on from school_years where id = p.year)) then 'Attendance has been taken in the new year.'
    when exists (select 1 from posted_grades g join grading_periods q on q.id = g.period where q.year = p.year) then 'Grades have been posted in the new year.'
    when exists (select 1 from enrollments e where e.year = p.year and e.created_at > p.started_at and not exists (select 1 from year_moves m where m.plan = p.id and m.new_enrollment = e.id))
      or exists (select 1 from year_moves m join enrollments e on e.id = m.new_enrollment where m.plan = p.id and e.exited_on is not null) then 'Students have been enrolled, moved or withdrawn since.' end
$$;
create or replace function undo_next_year(p_year uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare p year_plans; why text;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.undo', 'Undoing the start of a year is done by Student Services.', p_year::text); end if;
  select * into p from year_plans where year = p_year for update;
  why := _why_no_undo(p); if why is not null then return jsonb_build_object('allowed', false, 'reason', why || ' It can''t be undone now.'); end if;
  delete from enrollments e using year_moves m where m.plan = p.id and e.id = m.new_enrollment;
  update enrollments e set exited_on = null, exit_note = null from year_moves m where m.plan = p.id and e.id = m.old_enrollment;
  update students s set campus = m.from_campus, grade = m.from_grade, status = 'enrolled', withdrawn_on = null from year_moves m where m.plan = p.id and s.id = m.student;
  update school_years set status = 'Planning' where id = p.year;
  update school_years set status = 'Current' where id = p.from_year;
  perform _publish('student.year.undone', jsonb_build_object('year', p.year, 'from_year', p.from_year), null);
  perform _publish('student.enrollment.started', jsonb_build_object('student', m.student, 'campus', m.from_campus, 'grade', m.from_grade, 'on', (select starts_on from school_years where id = p.from_year)), null)
    from year_moves m where m.plan = p.id and (m.action in ('finished', 'leaving') or m.to_campus <> m.from_campus);
  update year_moves set old_enrollment = null, new_enrollment = null where plan = p.id;
  update year_plans set status = 'Draft', approved_by = null, approved_at = null, started_by = null, started_at = null, counts = null where id = p.id;
  perform write_audit('sis.year.undo', 'Allowed', p_year::text);
  return jsonb_build_object('allowed', true);
exception when sqlstate 'P0001' then return refuse('sis.year.undo', sqlerrm, p_year::text);
end $$;

-- "Make current" used to change the year and leave every student where they were. With students enrolled, the plan does it.
create or replace function set_school_year_status(p_id uuid, p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.status', 'Setting up the school year isn''t part of your role.', p_status); end if;
  if p_status = 'Current' and exists (select 1 from school_years y join enrollments e on e.year = y.id and e.exited_on is null where y.status = 'Current' and y.id <> p_id) then
    return jsonb_build_object('allowed', false, 'reason', 'Students are enrolled in the year that is current now. Move them with Next year, which makes the new year current.');
  end if;
  if p_status <> 'Current' and exists (select 1 from school_years y join enrollments e on e.year = y.id and e.exited_on is null where y.id = p_id and y.status = 'Current') then
    return jsonb_build_object('allowed', false, 'reason', 'Students are enrolled in this year. Next year closes it when it moves them.');
  end if;
  if p_status = 'Current' then update school_years set status = 'Closed' where status = 'Current' and id <> p_id; end if;
  update school_years set status = p_status where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such year.'); end if;
  perform write_audit('sis.year.status', 'Allowed', format('%s %s', p_id, p_status));
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ the Next year screen
create or replace function next_year_overview(p_year uuid default null, p_campus uuid default null, p_show text default null, p_find text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[] := _office_scope(me); all_ boolean := has_capability(me, 'sis.calendar.manage'); p year_plans; y school_years; o school_years; f text := lower(nullif(trim(p_find), ''));
begin
  if not has_capability(me, 'sis.enroll.manage') and not all_ then return null; end if;
  select * into o from school_years where status = 'Current';
  select * into y from school_years where id = coalesce(p_year, (select a.year from year_plans a join school_years b on b.id = a.year where a.status <> 'Started' and b.status = 'Planning' order by b.starts_on limit 1),
    (select id from school_years where status = 'Planning' and starts_on > coalesce(o.ends_on, '-infinity') order by starts_on limit 1),
    (select year from year_plans where status = 'Started' and started_at > now() - interval '60 days' order by started_at desc limit 1));
  p := _year_plan(y.id);
  return jsonb_build_object('allowed', true, 'can_plan', all_, 'can_change', all_ or has_capability(me, 'sis.enroll.manage'),
    'year', case when y.id is not null then jsonb_build_object('id', y.id, 'name', y.name, 'starts_on', y.starts_on, 'status', y.status) end,
    'from', (select jsonb_build_object('id', id, 'name', name, 'ends_on', ends_on, 'over', current_date > ends_on) from school_years where id = coalesce(p.from_year, o.id)),
    'plan', case when p.id is not null then jsonb_build_object('status', p.status, 'made_by', (select full_name from people where id = p.made_by), 'made_at', p.made_at, 'mine', p.made_by = me or me = any (p.changed_by),
        'approved_by', (select full_name from people where id = p.approved_by), 'approved_at', p.approved_at, 'started_at', p.started_at, 'counts', p.counts,
        'problems', case when p.status <> 'Started' then _year_plan_problems(p) else '[]' end, 'no_undo', case when p.status = 'Started' then _why_no_undo(p) end) end,
    'grades_open', (select count(*) from grading_periods where year = coalesce(p.from_year, o.id) and status <> 'Closed'),
    'unconfirmed', (select count(*) from registrations r where r.year = y.id and r.kind = 'returning' and r.status = 'Draft' and r.campus = any (scope)),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus' and (all_ or u.location = any (scope))),
    'totals', (select coalesce(jsonb_agg(jsonb_build_object('campus', (select name from org_units u where u.kind = 'campus' and u.location = t.from_campus limit 1), 'campus_id', t.from_campus, 'students', t.n, 'next', t.a, 'same_grade', t.b, 'finished', t.c, 'leaving', t.d, 'by_hand', t.h) order by 1), '[]')
       from (select from_campus, count(*) n, count(*) filter (where action = 'next') a, count(*) filter (where action = 'same_grade') b, count(*) filter (where action = 'finished') c, count(*) filter (where action = 'leaving') d,
                    count(*) filter (where by_hand) h from year_moves where plan = p.id and from_campus = any (scope) group by from_campus) t),
    -- One line for each grade leaving a campus: where it goes
    'paths', (select coalesce(jsonb_agg(jsonb_build_object('campus_id', t.from_campus, 'campus', (select name from org_units u where u.kind = 'campus' and u.location = t.from_campus limit 1), 'grade', t.to_grade, 'students', t.n,
                'to_id', t.to_campus, 'to', (select name from org_units u where u.kind = 'campus' and u.location = t.to_campus limit 1), 'set', exists (select 1 from campus_feeders c where c.campus = t.from_campus and c.grade = t.to_grade))
                order by t.to_campus is not null, 2, _grade_no(t.to_grade)), '[]')
       from (select from_campus, to_grade, to_campus, count(*) n from year_moves where plan = p.id and action = 'next' and not by_hand and to_grade is not null and from_campus = any (scope) group by 1, 2, 3) t),
    'students', (select coalesce(jsonb_agg(x.j order by x.nm), '[]') from (select s.last_name || ', ' || s.first_name nm, jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'number', s.local_id, 'campus_id', m.from_campus,
                'campus', (select name from org_units u where u.kind = 'campus' and u.location = m.from_campus limit 1), 'grade', m.from_grade, 'action', m.action, 'to_grade', m.to_grade, 'to_id', m.to_campus,
                'to', (select name from org_units u where u.kind = 'campus' and u.location = m.to_campus limit 1), 'by_hand', m.by_hand, 'has_reason', m.reason is not null, 'move', m.id) j
         from year_moves m join students s on s.id = m.student where m.plan = p.id and m.from_campus = any (scope) and (p_campus is null or m.from_campus = p_campus)
          and (f is null or lower(s.last_name || ', ' || s.first_name) like '%' || f || '%' or lower(s.first_name || ' ' || s.last_name) like '%' || f || '%' or lower(s.local_id) = f)
          and case coalesce(p_show, 'changed') when 'all' then true when 'changed' then m.by_hand or f is not null when 'problems' then m.action = 'next' and (m.to_grade is null or m.to_campus is null) else m.action = p_show end
         order by 1 limit 300) x));
end $$;

-- Teaching and Learning's side: last year's classes leave everyone's list. Teachers can still copy them (0403). Undone with the year.
alter table classes add column if not exists closed_with uuid;             -- the school year whose end closed it
alter table class_enrollments add column if not exists closed_with uuid;
create or replace function learning_on_year(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; nm text; y uuid; ends date;
begin
  select name, payload into nm, e from events where id = p_event;
  y := (e ->> 'from_year')::uuid;
  if nm = 'student.year.started' then
    ends := (e ->> 'from_ends_on')::date + 7;                               -- the classroom's own year may end a few days later
    update class_enrollments x set ends_on = greatest(x.starts_on, s.ends_on), closed_with = y from classes c join academic_sessions s on s.id = c.session
     where x.class = c.id and x.ends_on is null and c.status = 'active' and s.ends_on <= ends;
    update classes c set status = 'archived', closed_with = y from academic_sessions s where s.id = c.session and c.status = 'active' and s.ends_on <= ends;
  elsif nm = 'student.year.undone' then
    update class_enrollments set ends_on = null, closed_with = null where closed_with = y;
    update classes set status = 'active', closed_with = null where closed_with = y;
  end if;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('learning', 'student.year.*', 'Close last year''s classes when a new school year starts, and open them again if that is undone', 'learning_on_year')
on conflict (stack, pattern) do update set handler = excluded.handler, purpose = excluded.purpose;

insert into app_menu_screens (stack, screen, needs) values
  ('student_records', 'Next year', array['cap:sis.enroll.manage']::text[]) on conflict do nothing;
select _register_app_screen('student_records', 'Next year', 'Student Records', 'Next year', 'arrow.up.forward.square', '_app_menu_may(text,text)', 33);

revoke all on function _grade_no(text), _next_grade(text), _year_plan(uuid), _fill_year_plan(uuid), _year_plan_problems(year_plans), _start_year(uuid), _may_start_year(year_plans), _why_no_undo(year_plans), _office_scope(uuid), _already_in(uuid, uuid), _next_campus(uuid, text), _year_plan_changed(uuid), learning_on_year(bigint)
  from public, anon, authenticated;
select _hand_functions_to_app();
