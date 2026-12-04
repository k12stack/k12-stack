-- 0153 SIS wave, phase 1: school years, enrollment history, registration and records requests
-- (docs/work-orders/2026-12-04-sis.md). Student Records Stack, module `student`.
--
-- What is NOT here, on purpose: state entry and withdrawal codes, residency and age rules, and the documents a
-- district must or may ask for. Those are district-entered lists (enrollment_codes, registration_requirements).
-- A state code beside a district code stays blank until the TEDS source file is supplied (R-01): "Pause and confirm".

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('sis.enroll.manage', 'student_records', 'Enrollment', 'Enroll and withdraw students', 'Enter and decide registrations, enroll, withdraw and transfer students, and track records requests, at your campuses.', false, 20),
  ('sis.calendar.manage', 'student_records', 'Enrollment', 'Manage the school year', 'Set up school years and the calendar of instruction days, and open yearly re-registration.', false, 21)
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability) values
  ('Administrative Assistant', 'sis.enroll.manage'), ('Attendance Clerk', 'sis.enroll.manage'), ('Counselor', 'sis.enroll.manage'),
  ('Assistant Principal', 'sis.enroll.manage'), ('Principal', 'sis.enroll.manage'),
  ('Specialist', 'sis.enroll.manage'), ('Manager', 'sis.enroll.manage'), ('Assistant Director', 'sis.enroll.manage'), ('Director', 'sis.enroll.manage'),
  ('Assistant Director', 'sis.calendar.manage'), ('Director', 'sis.calendar.manage')
on conflict do nothing;
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('sis_registration_open', 'false', 'A district choice. On: parents can start and submit a registration in the family portal.', 'Enrollment', 'Online registration is open', 'boolean', 'department:student_services'),
  ('sis_enroll_with_missing_documents', 'true', 'A district choice. On: a registration can be approved while a required document is still missing, with a note; the gap stays on the watch list. Some students must be enrolled at once without documents: Pause and confirm the rule with counsel.', 'Enrollment', 'Allow enrollment while a document is missing', 'boolean', 'department:student_services'),
  ('sis_records_request_days', '10', 'State law sets the time to send records to another district, in working days. The rule is not in the legal baseline yet: Pause and confirm the number before relying on the due date (S-02).', 'Enrollment', 'Working days to answer a records request', 'number', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

-- ------------------------------------------------------------------ school years and the calendar
create table school_years (
  id uuid primary key default gen_random_uuid(),
  name text not null, starts_on date not null, ends_on date not null check (ends_on > starts_on),
  status text not null default 'Planning' check (status in ('Planning', 'Current', 'Closed'))
);
create table school_days (
  id uuid primary key default gen_random_uuid(),
  year uuid not null references school_years(id),
  campus uuid,                                   -- null: the whole district
  day date not null,
  kind text not null default 'instruction' check (kind in ('instruction', 'holiday', 'staff_day', 'closure')),
  note text
);
-- ------------------------------------------------------------------ enrollment
create table enrollment_codes (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('entry', 'exit')), code text not null, label text not null,
  state_code text                                -- blank until the district maps it from the state's published list (R-01)
);
create table enrollments (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id), year uuid not null references school_years(id),
  campus uuid not null, grade text,
  entered_on date not null, entry_code text, exited_on date, exit_code text, exit_note text,
  created_by uuid references people(id), created_at timestamptz not null default now(),
  check (exited_on is null or exited_on >= entered_on)
);
create table registration_requirements (
  id uuid primary key default gen_random_uuid(),
  key text not null, label text not null, required boolean not null default true,
  applies_to text not null default 'new' check (applies_to in ('all', 'new', 'returning')),
  basis text                                     -- the law or local policy the district cites for asking
);
create table registrations (
  id uuid primary key default gen_random_uuid(),
  year uuid not null references school_years(id),
  kind text not null check (kind in ('new', 'returning')),
  status text not null default 'Draft' check (status in ('Draft', 'Submitted', 'Approved', 'Denied', 'Withdrawn')),
  student uuid references students(id), guardian uuid references guardians(id),
  first_name text not null, last_name text not null, birth_date date, grade text, campus uuid not null, prior_school text,
  address text, adult_name text, adult_email text, adult_phone text,
  relationship text not null default 'parent' check (relationship in ('parent', 'legal_guardian', 'acting_as_parent')),
  notes text, submitted_at timestamptz, decided_by uuid references people(id), decided_at timestamptz, decision_note text,
  created_by uuid references people(id), created_at timestamptz not null default now()
);
create table registration_documents (
  id uuid primary key default gen_random_uuid(),
  registration uuid not null references registrations(id) on delete cascade,
  requirement uuid not null references registration_requirements(id),
  status text not null default 'Missing' check (status in ('Missing', 'Received', 'Verified')),
  note text, checked_by uuid references people(id), checked_at timestamptz
);
create table records_requests (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id),
  direction text not null check (direction in ('incoming', 'outgoing')),   -- incoming: we asked another school; outgoing: they asked us
  other_school text not null, requested_on date not null default current_date, due_on date, completed_on date, method text,
  status text not null default 'Open' check (status in ('Open', 'Completed', 'Cancelled')), note text,
  created_by uuid references people(id)
);
select _org_table(t) from unnest(array['school_years', 'school_days', 'enrollment_codes', 'enrollments', 'registration_requirements', 'registrations',
  'registration_documents', 'records_requests']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['enrollments', 'registrations', 'registration_documents', 'records_requests']::regclass[]) t;
create unique index school_years_name on school_years (org_id, name);
create unique index school_years_current on school_years (org_id) where status = 'Current';
create unique index school_days_one on school_days (org_id, year, coalesce(campus, '00000000-0000-0000-0000-000000000000'), day);
create unique index enrollment_codes_one on enrollment_codes (org_id, kind, code);
create unique index enrollments_open on enrollments (org_id, student) where exited_on is null;
create index on enrollments (student); create index on registrations (campus, status);
create unique index registration_requirements_key on registration_requirements (org_id, key);
create unique index registration_documents_one on registration_documents (org_id, registration, requirement);
-- Reference lists are readable by staff; everything personal is read through functions.
create policy sy_read on school_years for select to authenticated using (true);
create policy sd_read on school_days for select to authenticated using (true);
create policy ec_read on enrollment_codes for select to authenticated using ((select current_level()) between 1 and 6);
create policy rr_read on registration_requirements for select to authenticated using (true);
revoke select on enrollments, registrations, registration_documents, records_requests from authenticated;

insert into sis_fields (tbl, col, class, label, mask) values
  ('enrollments', 'campus', 'education', 'Campus of enrollment', 'none'), ('enrollments', 'grade', 'education', 'Grade', 'none'),
  ('enrollments', 'entered_on', 'education', 'Entry date', 'none'), ('enrollments', 'exited_on', 'education', 'Exit date', 'none'),
  ('enrollments', 'exit_note', 'restricted', 'Why the student left', 'hidden'),
  ('registrations', 'first_name', 'education', 'First name', 'none'), ('registrations', 'last_name', 'education', 'Last name', 'none'),
  ('registrations', 'birth_date', 'restricted', 'Date of birth', 'year'), ('registrations', 'address', 'restricted', 'Home address', 'hidden'),
  ('registrations', 'adult_name', 'education', 'Adult''s name', 'none'), ('registrations', 'adult_email', 'restricted', 'Adult''s email', 'initial'),
  ('registrations', 'adult_phone', 'restricted', 'Adult''s phone', 'last4'), ('registrations', 'prior_school', 'education', 'Previous school', 'none'),
  ('registrations', 'notes', 'restricted', 'Registration notes', 'hidden'),
  ('records_requests', 'other_school', 'education', 'Other school', 'none');

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('student.registration_submitted', 'student', 'A registration is waiting', false, '{inapp}', 'Registration to review', '{name} ({grade}) was registered for {year}.', '#/student_records/enrollment')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ helpers
create or replace function _sis_campus_ok(p_campus uuid, p_cap text) returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), p_cap) and p_campus = any (student_campus_scope(current_person_id()))
$$;
create or replace function current_school_year() returns uuid language sql stable security definer set search_path = public as $$
  select id from school_years where status = 'Current'
$$;
-- A day school is in session for a campus: the campus's own row wins over the district's.
create or replace function is_school_day(p_day date, p_campus uuid default null) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select d.kind = 'instruction' from school_days d where d.day = p_day and (d.campus is null or d.campus = p_campus)
                    order by (d.campus is not null) desc limit 1), false)
$$;
create or replace function _add_working_days(p_from date, p_n int) returns date language plpgsql immutable set search_path = public as $$
declare d date := p_from; left_ int := p_n;
begin
  while left_ > 0 loop d := d + 1; if extract(isodow from d) < 6 then left_ := left_ - 1; end if; end loop;
  return d;
end $$;

-- Reveal now covers every registered table that carries a student or a campus (0152 knew two tables).
create or replace function reveal_student_field(p_tbl text, p_col text, p_row uuid, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f sis_fields; sid uuid; camp uuid; v text; ok boolean; me uuid := current_person_id();
begin
  select * into f from sis_fields where tbl = p_tbl and col = p_col;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That is not a field that can be revealed here.'); end if;
  if p_tbl = 'students' then sid := p_row;
  elsif p_tbl = 'guardians' then select sg.student into sid from student_guardians sg where sg.guardian = p_row and _student_staff(sg.student, 'sis.reveal') limit 1;
  elsif exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = p_tbl and column_name = 'student') then
    execute format('select student from %I where id = $1', p_tbl) into sid using p_row;
  end if;
  if sid is null and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = p_tbl and column_name = 'campus') then
    execute format('select campus from %I where id = $1', p_tbl) into camp using p_row;
  end if;
  ok := case when sid is not null then _student_staff(sid, 'sis.reveal') and (f.class <> 'high' or _sis_high_ok(sid))
             when camp is not null then f.class <> 'high' and _sis_campus_ok(camp, 'sis.reveal') else false end;
  if not coalesce(ok, false) then
    perform write_audit('sis.reveal', 'Denied', format('%s.%s for %s', p_tbl, p_col, p_row));
    return jsonb_build_object('allowed', false, 'reason', 'You don''t have this student in your campuses, or revealing this field isn''t part of your role.');
  end if;
  if coalesce((_setting('sis_reveal_reason_required') #>> '{}')::boolean, true) and coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why you need it. The reason is kept with the log.');
  end if;
  execute format('select %I::text from %I where id = $1', p_col, p_tbl) into v using p_row;
  insert into sensitive_access_log (person, student, action, field, reason, detail)
    values (me, sid, 'reveal', p_tbl || '.' || p_col, nullif(trim(p_reason), ''), jsonb_build_object('row', p_row));
  return jsonb_build_object('allowed', true, 'value', v, 'label', f.label);
end $$;

-- ------------------------------------------------------------------ the school year
create or replace function save_school_year(p_name text, p_starts date, p_ends date, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.save', 'Setting up the school year isn''t part of your role.', p_name); end if;
  if coalesce(trim(p_name), '') = '' or p_starts is null or p_ends is null or p_ends <= p_starts then
    return jsonb_build_object('allowed', false, 'reason', 'Give the year a name, a first day and a later last day.'); end if;
  if p_id is null then insert into school_years (name, starts_on, ends_on) values (trim(p_name), p_starts, p_ends) returning id into id_;
  else update school_years set name = trim(p_name), starts_on = p_starts, ends_on = p_ends where id = p_id and status <> 'Closed' returning id into id_;
    if id_ is null then return jsonb_build_object('allowed', false, 'reason', 'A closed year can''t be changed.'); end if;
  end if;
  perform write_audit('sis.year.save', 'Allowed', trim(p_name));
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

create or replace function set_school_year_status(p_id uuid, p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.year.status', 'Setting up the school year isn''t part of your role.', p_status); end if;
  if p_status = 'Current' then update school_years set status = 'Closed' where status = 'Current' and id <> p_id; end if;
  update school_years set status = p_status where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such year.'); end if;
  perform write_audit('sis.year.status', 'Allowed', format('%s %s', p_id, p_status));
  return jsonb_build_object('allowed', true);
end $$;

-- Every weekday in the year becomes an instruction day unless a day is already set. The district then marks holidays.
create or replace function build_school_calendar(p_year uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare y school_years; n int;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.calendar.build', 'Setting up the calendar isn''t part of your role.', p_year::text); end if;
  select * into y from school_years where id = p_year;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such year.'); end if;
  insert into school_days (year, day) select y.id, d::date from generate_series(y.starts_on, y.ends_on, interval '1 day') d
   where extract(isodow from d) < 6 and not exists (select 1 from school_days x where x.year = y.id and x.campus is null and x.day = d::date);
  get diagnostics n = row_count;
  return jsonb_build_object('allowed', true, 'added', n);
end $$;

create or replace function set_school_day(p_year uuid, p_day date, p_kind text, p_campus uuid default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.calendar.day', 'Setting up the calendar isn''t part of your role.', p_day::text); end if;
  if p_kind not in ('instruction', 'holiday', 'staff_day', 'closure') or not exists (select 1 from school_years where id = p_year and p_day between starts_on and ends_on) then
    return jsonb_build_object('allowed', false, 'reason', 'Pick a day inside the school year and what kind of day it is.'); end if;
  update school_days set kind = p_kind, note = nullif(trim(p_note), '') where year = p_year and day = p_day and campus is not distinct from p_campus;
  if not found then insert into school_days (year, campus, day, kind, note) values (p_year, p_campus, p_day, p_kind, nullif(trim(p_note), '')); end if;
  perform write_audit('sis.calendar.day', 'Allowed', format('%s %s', p_day, p_kind));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function save_enrollment_code(p_kind text, p_code text, p_label text, p_state_code text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.code.save', 'Managing enrollment codes isn''t part of your role.', p_code); end if;
  if p_kind not in ('entry', 'exit') or coalesce(trim(p_code), '') = '' or coalesce(trim(p_label), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A code needs a kind (entry or exit), a code and a label.'); end if;
  insert into enrollment_codes (kind, code, label, state_code) values (p_kind, trim(p_code), trim(p_label), nullif(trim(p_state_code), ''))
    on conflict (org_id, kind, code) do update set label = excluded.label, state_code = excluded.state_code;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function save_registration_requirement(p_key text, p_label text, p_required boolean default true, p_applies_to text default 'new', p_basis text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.requirement.save', 'Managing registration requirements isn''t part of your role.', p_key); end if;
  if coalesce(trim(p_key), '') = '' or coalesce(trim(p_label), '') = '' or p_applies_to not in ('all', 'new', 'returning') then
    return jsonb_build_object('allowed', false, 'reason', 'A requirement needs a short key, a label, and who it applies to (all, new or returning).'); end if;
  insert into registration_requirements (key, label, required, applies_to, basis) values (trim(p_key), trim(p_label), coalesce(p_required, true), p_applies_to, nullif(trim(p_basis), ''))
    on conflict (org_id, key) do update set label = excluded.label, required = excluded.required, applies_to = excluded.applies_to, basis = excluded.basis;
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ enroll, withdraw, transfer
create or replace function _enroll(p_student uuid, p_campus uuid, p_grade text, p_on date, p_code text) returns uuid
language plpgsql security definer set search_path = public as $$
declare y uuid; id_ uuid;
begin
  select id into y from school_years where p_on between starts_on and ends_on order by (status = 'Current') desc limit 1;
  if y is null then y := current_school_year(); end if;
  if y is null then raise exception 'no_school_year' using hint = 'Set up the school year first.'; end if;
  insert into enrollments (student, year, campus, grade, entered_on, entry_code, created_by) values (p_student, y, p_campus, p_grade, p_on, nullif(trim(p_code), ''), current_person_id())
    returning id into id_;
  update students set campus = p_campus, grade = coalesce(p_grade, grade), status = 'enrolled', withdrawn_on = null where id = p_student;
  perform _publish('student.enrollment.started', jsonb_build_object('student', p_student, 'campus', p_campus, 'grade', p_grade, 'on', p_on), null);
  return id_;
end $$;
revoke all on function _enroll(uuid, uuid, text, date, text) from public, anon, authenticated;

create or replace function enroll_in_school(p_student uuid, p_campus uuid, p_grade text, p_on date default current_date, p_code text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _sis_campus_ok(p_campus, 'sis.enroll.manage') then return refuse('sis.enroll', 'Enrolling students at that campus isn''t part of your role.', p_student::text); end if;
  if exists (select 1 from enrollments where student = p_student and exited_on is null) then
    return jsonb_build_object('allowed', false, 'reason', 'This student is already enrolled. Withdraw or transfer them first.'); end if;
  if current_school_year() is null and not exists (select 1 from school_years where p_on between starts_on and ends_on) then
    return jsonb_build_object('allowed', false, 'reason', 'Set up the school year first.'); end if;
  perform _enroll(p_student, p_campus, p_grade, p_on, p_code);
  perform write_audit('sis.enroll', 'Allowed', format('%s at %s', p_student, p_campus));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function withdraw_student(p_student uuid, p_on date default current_date, p_code text default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e enrollments;
begin
  select * into e from enrollments where student = p_student and exited_on is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'This student has no open enrollment.'); end if;
  if not _sis_campus_ok(e.campus, 'sis.enroll.manage') then return refuse('sis.withdraw', 'Withdrawing students at that campus isn''t part of your role.', p_student::text); end if;
  if p_on < e.entered_on then return jsonb_build_object('allowed', false, 'reason', 'The last day can''t be before the first day.'); end if;
  update enrollments set exited_on = p_on, exit_code = nullif(trim(p_code), ''), exit_note = nullif(trim(p_note), '') where id = e.id;
  update students set status = 'withdrawn', withdrawn_on = p_on where id = p_student;
  perform _publish('student.enrollment.ended', jsonb_build_object('student', p_student, 'campus', e.campus, 'on', p_on), null);
  perform write_audit('sis.withdraw', 'Allowed', format('%s on %s', p_student, p_on));
  return jsonb_build_object('allowed', true);
end $$;

-- A move inside the district: one enrollment ends the day before the next begins. Needs both campuses.
create or replace function transfer_student(p_student uuid, p_campus uuid, p_on date default current_date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e enrollments;
begin
  select * into e from enrollments where student = p_student and exited_on is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'This student has no open enrollment.'); end if;
  if e.campus = p_campus then return jsonb_build_object('allowed', false, 'reason', 'The student is already at that campus.'); end if;
  if not _sis_campus_ok(e.campus, 'sis.enroll.manage') or not _sis_campus_ok(p_campus, 'sis.enroll.manage') then
    return refuse('sis.transfer', 'A transfer needs someone who covers both campuses, such as Student Services.', p_student::text); end if;
  if p_on <= e.entered_on then return jsonb_build_object('allowed', false, 'reason', 'The first day at the new campus must be after the first day at the old one.'); end if;
  update enrollments set exited_on = p_on - 1, exit_note = 'Transfer inside the district' where id = e.id;
  perform _enroll(p_student, p_campus, e.grade, p_on, null);
  perform write_audit('sis.transfer', 'Allowed', format('%s to %s', p_student, p_campus));
  return jsonb_build_object('allowed', true);
end $$;

-- Students loaded before this migration have no enrollment row. This gives each one a row from the year's first day.
create or replace function backfill_enrollments() returns jsonb language plpgsql security definer set search_path = public as $$
declare y school_years; n int;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.enroll.backfill', 'This is done by whoever manages the school year.', null); end if;
  select * into y from school_years where status = 'Current';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Mark a school year as current first.'); end if;
  insert into enrollments (student, year, campus, grade, entered_on, created_by)
    select s.id, y.id, s.campus, s.grade, y.starts_on, current_person_id() from students s
     where s.status = 'enrolled' and s.campus is not null and not exists (select 1 from enrollments e where e.student = s.id and e.exited_on is null);
  get diagnostics n = row_count;
  return jsonb_build_object('allowed', true, 'added', n);
end $$;

-- ------------------------------------------------------------------ registration
create or replace function _next_student_number() returns text language plpgsql security definer set search_path = public as $$
declare n bigint;
begin
  perform pg_advisory_xact_lock(hashtext('student_number' || current_org()::text));
  select coalesce(max(nullif(regexp_replace(local_id, '\D', '', 'g'), '')::bigint), 100000) + 1 into n from students where length(regexp_replace(local_id, '\D', '', 'g')) between 1 and 12;
  return 'S' || n;
end $$;
revoke all on function _next_student_number() from public, anon, authenticated;

-- p: first_name, last_name, birth_date, grade, campus, prior_school, address, adult_name, adult_email, adult_phone, relationship, notes
-- Staff start one at their campus. A parent starts one in the family portal when online registration is open.
create or replace function start_registration(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); g guardians; camp uuid := nullif(p ->> 'campus', '')::uuid; y uuid; id_ uuid;
begin
  select * into g from guardians where id = current_guardian_id();
  if me is null and g.id is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if g.id is not null and me is null and not coalesce((_setting('sis_registration_open') #>> '{}')::boolean, false) then
    return jsonb_build_object('allowed', false, 'reason', 'Online registration isn''t open right now. Contact the campus office.'); end if;
  if me is not null and (camp is null or not _sis_campus_ok(camp, 'sis.enroll.manage')) then return refuse('sis.registration.start', 'Registering students at that campus isn''t part of your role.', camp::text); end if;
  if camp is null or coalesce(trim(p ->> 'first_name'), '') = '' or coalesce(trim(p ->> 'last_name'), '') = '' or nullif(p ->> 'birth_date', '') is null then
    return jsonb_build_object('allowed', false, 'reason', 'A registration needs the student''s name, date of birth and a campus.'); end if;
  y := coalesce(nullif(p ->> 'year', '')::uuid, current_school_year(), (select id from school_years where status = 'Planning' order by starts_on limit 1));
  if y is null then return jsonb_build_object('allowed', false, 'reason', 'The district hasn''t set up a school year yet.'); end if;
  insert into registrations (year, kind, guardian, first_name, last_name, birth_date, grade, campus, prior_school, address, adult_name, adult_email, adult_phone, relationship, notes, created_by)
    values (y, 'new', g.id, trim(p ->> 'first_name'), trim(p ->> 'last_name'), (p ->> 'birth_date')::date, nullif(trim(p ->> 'grade'), ''), camp, nullif(trim(p ->> 'prior_school'), ''),
            coalesce(nullif(trim(p ->> 'address'), ''), g.address), coalesce(nullif(trim(p ->> 'adult_name'), ''), g.full_name),
            coalesce(nullif(lower(trim(p ->> 'adult_email')), ''), g.email), coalesce(nullif(trim(p ->> 'adult_phone'), ''), g.phone),
            coalesce(nullif(p ->> 'relationship', ''), 'parent'), nullif(trim(p ->> 'notes'), ''), me)
    returning id into id_;
  insert into registration_documents (registration, requirement) select id_, r.id from registration_requirements r where r.applies_to in ('all', 'new');
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

create or replace function _registration_mine(r registrations) returns boolean language sql stable security definer set search_path = public as $$
  select (r.guardian is not null and r.guardian = current_guardian_id()) or _sis_campus_ok(r.campus, 'sis.enroll.manage')
$$;

-- A parent confirms or corrects the contact details on a draft (yearly re-registration).
create or replace function update_registration(p_id uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r registrations;
begin
  select * into r from registrations where id = p_id;
  if not found or not _registration_mine(r) then return jsonb_build_object('allowed', false, 'reason', 'That registration isn''t yours to change.'); end if;
  if r.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'It has already been sent in. Ask the campus office to change it.'); end if;
  update registrations set address = coalesce(nullif(trim(p ->> 'address'), ''), address), adult_phone = coalesce(nullif(trim(p ->> 'adult_phone'), ''), adult_phone),
    adult_email = coalesce(nullif(lower(trim(p ->> 'adult_email')), ''), adult_email), notes = coalesce(nullif(trim(p ->> 'notes'), ''), notes) where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function submit_registration(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r registrations; p uuid;
begin
  select * into r from registrations where id = p_id;
  if not found or not _registration_mine(r) then return jsonb_build_object('allowed', false, 'reason', 'That registration isn''t yours to send.'); end if;
  if r.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'It has already been sent in.'); end if;
  update registrations set status = 'Submitted', submitted_at = now() where id = p_id;
  for p in select distinct a.person_id from role_assignments a where assignment_active(a) and has_capability(a.person_id, 'sis.enroll.manage')
            and r.campus = any (student_campus_scope(a.person_id)) and a.department_id like 'campus%' limit 8 loop
    perform notify(p, 'student.registration_submitted', jsonb_build_object('name', r.first_name || ' ' || r.last_name, 'grade', coalesce(r.grade, ''),
      'year', (select name from school_years where id = r.year)), null);
  end loop;
  perform _publish('student.registration.submitted', jsonb_build_object('registration', p_id, 'campus', r.campus, 'kind', r.kind), null);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function check_registration_document(p_registration uuid, p_requirement uuid, p_status text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r registrations;
begin
  select * into r from registrations where id = p_registration;
  if not found or not _sis_campus_ok(r.campus, 'sis.enroll.manage') then return refuse('sis.registration.document', 'Checking documents at that campus isn''t part of your role.', p_registration::text); end if;
  if p_status not in ('Missing', 'Received', 'Verified') then return jsonb_build_object('allowed', false, 'reason', 'A document is missing, received or verified.'); end if;
  update registration_documents set status = p_status, note = nullif(trim(p_note), ''), checked_by = current_person_id(), checked_at = now()
   where registration = p_registration and requirement = p_requirement;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That document isn''t on this registration.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- Approving a new registration creates the student, the adult (identity not yet verified) and the enrollment.
create or replace function decide_registration(p_id uuid, p_approve boolean, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r registrations; me uuid := current_person_id(); sid uuid; gid uuid; y school_years; miss int; start_ date;
begin
  select * into r from registrations where id = p_id for update;
  if not found or not _sis_campus_ok(r.campus, 'sis.enroll.manage') then return refuse('sis.registration.decide', 'Deciding registrations at that campus isn''t part of your role.', p_id::text); end if;
  if r.status <> 'Submitted' then return jsonb_build_object('allowed', false, 'reason', 'Only a submitted registration can be decided.'); end if;
  if r.created_by = me then return refuse('sis.registration.decide', 'You entered this registration. Someone else decides it.', p_id::text); end if;
  if not p_approve then
    if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why. The family is told the reason.'); end if;
    update registrations set status = 'Denied', decided_by = me, decided_at = now(), decision_note = trim(p_note) where id = p_id;
    perform write_audit('sis.registration.decide', 'Allowed', format('%s denied', p_id));
    return jsonb_build_object('allowed', true, 'status', 'Denied');
  end if;
  select count(*) into miss from registration_documents d join registration_requirements q on q.id = d.requirement where d.registration = p_id and q.required and d.status = 'Missing';
  if miss > 0 and (not coalesce((_setting('sis_enroll_with_missing_documents') #>> '{}')::boolean, true) or coalesce(trim(p_note), '') = '') then
    return jsonb_build_object('allowed', false, 'reason', format('%s required document%s still missing. %s', miss, case when miss = 1 then ' is' else 's are' end,
      case when coalesce((_setting('sis_enroll_with_missing_documents') #>> '{}')::boolean, true) then 'To enroll anyway, add a note saying why.' else 'This district doesn''t enroll until they are in.' end));
  end if;
  select * into y from school_years where id = r.year;
  if r.kind = 'new' then
    insert into students (local_id, first_name, last_name, birth_date, grade, campus, created_by)
      values (_next_student_number(), r.first_name, r.last_name, r.birth_date, r.grade, r.campus, me) returning id into sid;
    gid := coalesce(r.guardian, (select id from guardians where lower(email) = r.adult_email limit 1));
    if gid is null and r.adult_name is not null then
      insert into guardians (full_name, email, phone, address) values (r.adult_name, r.adult_email, r.adult_phone, r.address) returning id into gid;
    end if;
    if gid is not null then
      insert into student_guardians (student, guardian, relationship, is_primary) values (sid, gid, r.relationship, true) on conflict do nothing;
    end if;
    start_ := greatest(least(current_date, y.ends_on), y.starts_on);
    perform _enroll(sid, r.campus, r.grade, start_, null);
  else
    sid := r.student;
    -- The parent confirmed these, so the adult's record takes them.
    update guardians set phone = coalesce(r.adult_phone, phone), address = coalesce(r.address, address) where id = r.guardian;
  end if;
  update registrations set status = 'Approved', student = sid, guardian = coalesce(gid, guardian), decided_by = me, decided_at = now(), decision_note = nullif(trim(p_note), '') where id = p_id;
  perform _publish('student.registration.approved', jsonb_build_object('registration', p_id, 'student', sid, 'campus', r.campus, 'kind', r.kind), null);
  perform write_audit('sis.registration.decide', 'Allowed', format('%s approved%s', p_id, case when miss > 0 then format(' with %s document(s) missing', miss) else '' end));
  return jsonb_build_object('allowed', true, 'status', 'Approved', 'student', sid);
end $$;

-- Yearly re-registration: a draft for every enrolled student with a primary adult, for the parent to confirm.
create or replace function open_reregistration(p_year uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.reregistration.open', 'Opening re-registration isn''t part of your role.', p_year::text); end if;
  if not exists (select 1 from school_years where id = p_year and status <> 'Closed') then return jsonb_build_object('allowed', false, 'reason', 'Pick a year that isn''t closed.'); end if;
  insert into registrations (year, kind, student, guardian, first_name, last_name, birth_date, grade, campus, address, adult_name, adult_email, adult_phone, relationship, created_by)
    select p_year, 'returning', s.id, g.id, s.first_name, s.last_name, s.birth_date, s.grade, s.campus, g.address, g.full_name, g.email, g.phone, sg.relationship, null
      from students s join student_guardians sg on sg.student = s.id and sg.active and sg.is_primary join guardians g on g.id = sg.guardian
     where s.status = 'enrolled' and s.campus = any (student_campus_scope(current_person_id()))
       and not exists (select 1 from registrations r where r.student = s.id and r.year = p_year);
  get diagnostics n = row_count;
  insert into registration_documents (registration, requirement)
    select r.id, q.id from registrations r cross join registration_requirements q
     where r.year = p_year and r.kind = 'returning' and q.applies_to in ('all', 'returning') on conflict do nothing;
  perform write_audit('sis.reregistration.open', 'Allowed', format('%s drafts', n));
  return jsonb_build_object('allowed', true, 'drafts', n);
end $$;

-- The family portal: a parent's own registrations, with what the office still needs.
create or replace function my_registrations() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'open', coalesce((_setting('sis_registration_open') #>> '{}')::boolean, false),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus' and u.location is not null),
    'registrations', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'status', r.status, 'student', r.first_name || ' ' || r.last_name, 'grade', r.grade,
        'year', (select name from school_years where id = r.year), 'campus', (select name from records where id = r.campus),
        'address', r.address, 'adult_phone', r.adult_phone, 'adult_email', r.adult_email, 'decision_note', r.decision_note,
        'documents', (select coalesce(jsonb_agg(jsonb_build_object('label', q.label, 'required', q.required, 'status', d.status) order by q.label), '[]')
                        from registration_documents d join registration_requirements q on q.id = d.requirement where d.registration = r.id)) order by r.created_at desc), '[]')
      from registrations r where r.guardian = current_guardian_id()))
   where current_guardian_id() is not null
$$;

-- ------------------------------------------------------------------ records requests
create or replace function open_records_request(p_student uuid, p_direction text, p_other_school text, p_requested_on date default current_date, p_method text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare n int := coalesce((_setting('sis_records_request_days') #>> '{}')::int, 10);
begin
  if not _student_staff(p_student, 'sis.enroll.manage') then return refuse('sis.records.request', 'Records requests for that student aren''t part of your role.', p_student::text); end if;
  if p_direction not in ('incoming', 'outgoing') or coalesce(trim(p_other_school), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say which school, and whether we asked them or they asked us.'); end if;
  insert into records_requests (student, direction, other_school, requested_on, due_on, method, created_by)
    values (p_student, p_direction, trim(p_other_school), coalesce(p_requested_on, current_date), _add_working_days(coalesce(p_requested_on, current_date), n), nullif(trim(p_method), ''), current_person_id());
  return jsonb_build_object('allowed', true);
end $$;

create or replace function complete_records_request(p_id uuid, p_on date default current_date, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r records_requests;
begin
  select * into r from records_requests where id = p_id;
  if not found or not _student_staff(r.student, 'sis.enroll.manage') then return refuse('sis.records.complete', 'Records requests for that student aren''t part of your role.', p_id::text); end if;
  update records_requests set status = 'Completed', completed_on = p_on, note = coalesce(nullif(trim(p_note), ''), note) where id = p_id and status = 'Open';
  if r.direction = 'outgoing' then
    insert into sensitive_access_log (person, student, action, field, reason, detail)
      values (current_person_id(), r.student, 'export', 'records_request', 'Records sent to ' || r.other_school, jsonb_build_object('request', p_id));
  end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ what the Enrollment screen reads
create or replace function enrollment_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() p, student_campus_scope(current_person_id()) scope),
       yr as (select * from school_years where status = 'Current')
  select jsonb_build_object('allowed', true,
    'can_manage', has_capability(me.p, 'sis.enroll.manage'), 'can_calendar', has_capability(me.p, 'sis.calendar.manage'),
    'registration_open', coalesce((_setting('sis_registration_open') #>> '{}')::boolean, false),
    'years', (select coalesce(jsonb_agg(jsonb_build_object('id', y.id, 'name', y.name, 'starts_on', y.starts_on, 'ends_on', y.ends_on, 'status', y.status,
                'instruction_days', (select count(*) from school_days d where d.year = y.id and d.campus is null and d.kind = 'instruction'),
                'days_off', (select coalesce(jsonb_agg(jsonb_build_object('day', d.day, 'kind', d.kind, 'note', d.note) order by d.day), '[]')
                               from (select * from school_days d where d.year = y.id and d.kind <> 'instruction' and d.day >= current_date order by d.day limit 6) d)) order by y.starts_on desc), '[]') from school_years y),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name,
                'enrolled', (select count(*) from enrollments e where e.campus = u.location and e.exited_on is null)) order by u.name), '[]')
                from org_units u where u.kind = 'campus' and u.location = any (me.scope)),
    'by_grade', (select coalesce(jsonb_agg(jsonb_build_object('grade', g.grade, 'n', g.n) order by g.o, g.grade), '[]')
                from (select coalesce(e.grade, '') grade, count(*) n, case when e.grade ~ '^\d+$' then e.grade::int when e.grade = 'K' then 0 else -1 end o
                        from enrollments e where e.exited_on is null and e.campus = any (me.scope) group by 1, 3) g),
    'not_enrolled', (select count(*) from students s where s.status = 'enrolled' and s.campus = any (me.scope) and not exists (select 1 from enrollments e where e.student = s.id and e.exited_on is null)),
    'registrations', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'status', r.status, 'name', r.first_name || ' ' || r.last_name, 'grade', r.grade,
                'campus', (select name from records where id = r.campus), 'year', (select name from school_years where id = r.year),
                'born', sis_mask(r.birth_date::text, 'year'), 'adult', r.adult_name, 'adult_phone', sis_mask(r.adult_phone, 'last4'), 'submitted_at', r.submitted_at,
                'mine', r.created_by = me.p, 'by_family', r.created_by is null,
                'documents', (select coalesce(jsonb_agg(jsonb_build_object('requirement', q.id, 'label', q.label, 'required', q.required, 'status', d.status) order by q.label), '[]')
                                from registration_documents d join registration_requirements q on q.id = d.requirement where d.registration = r.id))
                order by (r.status = 'Submitted') desc, r.submitted_at desc nulls last), '[]')
                from (select * from registrations r where r.campus = any (me.scope) and (r.status in ('Submitted', 'Draft') or r.decided_at > now() - interval '30 days') limit 200) r),
    'moves', (select coalesce(jsonb_agg(jsonb_build_object('student', s.first_name || ' ' || s.last_name, 'student_id', s.id, 'campus', (select name from records where id = e.campus),
                'grade', e.grade, 'entered_on', e.entered_on, 'exited_on', e.exited_on,
                'code', coalesce((select c.label from enrollment_codes c where c.kind = case when e.exited_on is null then 'entry' else 'exit' end and c.code = coalesce(e.exit_code, e.entry_code)), coalesce(e.exit_code, e.entry_code)))
                order by greatest(e.entered_on, coalesce(e.exited_on, e.entered_on)) desc), '[]')
                from enrollments e join students s on s.id = e.student
               where e.campus = any (me.scope) and (e.entered_on > current_date - 30 or e.exited_on > current_date - 30)
                 and e.entered_on > coalesce((select starts_on from yr), current_date - 400)),
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'student', s.first_name || ' ' || s.last_name, 'direction', q.direction, 'other_school', q.other_school,
                'requested_on', q.requested_on, 'due_on', q.due_on, 'status', q.status, 'late', q.status = 'Open' and q.due_on < current_date) order by q.due_on), '[]')
                from records_requests q join students s on s.id = q.student where s.campus = any (me.scope) and (q.status = 'Open' or q.completed_on > current_date - 30)),
    'requirements', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'label', label, 'required', required, 'applies_to', applies_to, 'basis', basis) order by label), '[]') from registration_requirements),
    'codes', (select coalesce(jsonb_agg(jsonb_build_object('kind', kind, 'code', code, 'label', label, 'state_code', state_code) order by kind, code), '[]') from enrollment_codes),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'grade', s.grade) order by s.last_name, s.first_name), '[]')
                from students s where s.status = 'enrolled' and s.campus = any (me.scope)))
    from me where has_capability(me.p, 'campus.students.view')
$$;

grant execute on function current_school_year(), is_school_day(date, uuid), save_school_year(text, date, date, uuid), set_school_year_status(uuid, text),
  build_school_calendar(uuid), set_school_day(uuid, date, text, uuid, text), save_enrollment_code(text, text, text, text),
  save_registration_requirement(text, text, boolean, text, text), enroll_in_school(uuid, uuid, text, date, text), withdraw_student(uuid, date, text, text),
  transfer_student(uuid, uuid, date), backfill_enrollments(), start_registration(jsonb), update_registration(uuid, jsonb), submit_registration(uuid),
  check_registration_document(uuid, uuid, text, text), decide_registration(uuid, boolean, text), open_reregistration(uuid), my_registrations(),
  open_records_request(uuid, text, text, date, text), complete_records_request(uuid, date, text), enrollment_overview() to authenticated;

select _hand_functions_to_app();
