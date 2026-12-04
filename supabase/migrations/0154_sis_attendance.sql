-- 0154 SIS wave, phase 2: attendance (docs/work-orders/2026-12-04-sis.md). Student Records Stack, module `student`.
--
-- Period attendance by the teacher, daily attendance by the office, one official record per student per day,
-- corrections with a trail, absence notes from parents, and a watch list.
--
-- NOT here: the state's attendance accounting rules (the official snapshot time, what counts as present for
-- funding, ADA, the compulsory-attendance thresholds and notices). Those come from the Student Attendance
-- Accounting Handbook (source S-01). The official period, the codes and the watch thresholds are district-entered.

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('sis.attendance.take', 'student_records', 'Attendance', 'Take attendance', 'Take roll for your own classes.', false, 30),
  ('sis.attendance.manage', 'student_records', 'Attendance', 'Manage attendance', 'Enter daily attendance, correct any entry with a reason, decide absence notes and see the watch list, at your campuses.', false, 31)
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability)
  select b, 'sis.attendance.take' from unnest(array['Teacher', 'Substitute', 'Instructional Aide', 'Attendance Clerk', 'Administrative Assistant', 'Counselor', 'Assistant Principal', 'Principal']) b
  union all select b, 'sis.attendance.manage' from unnest(array['Attendance Clerk', 'Administrative Assistant', 'Assistant Principal', 'Principal', 'Specialist', 'Manager', 'Assistant Director', 'Director']) b
  union all select b, 'campus.students.view' from unnest(array['Teacher']) b where false   -- teachers do not get the campus roster; they see their own classes
on conflict do nothing;
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('sis_attendance_official_period', '""', 'A district choice until the attendance handbook is supplied (S-01): which class period is the official daily record. Blank: only attendance entered by the office is official. Pause and confirm the snapshot rule.', 'Attendance', 'Official attendance period', 'text', 'department:student_services'),
  ('sis_attendance_teacher_days_back', '0', 'A district choice. How many days back a teacher may take or retake roll. Older days are corrected by the office, with a reason.', 'Attendance', 'Days back a teacher may take roll', 'number', 'department:student_services'),
  ('sis_attendance_watch_absences', '3', 'A district choice for when a student appears on the watch list. The compulsory-attendance thresholds and required notices are in Tex. Educ. Code ch. 25: Pause and confirm before relying on this number.', 'Attendance', 'Unexcused absences that put a student on the watch list', 'number', 'department:student_services'),
  ('sis_attendance_watch_days', '28', 'A district choice: the window, in days, the watch list counts over.', 'Attendance', 'Watch list window in days', 'number', 'department:student_services'),
  ('sis_attendance_excused_code', '""', 'A district choice: the code an accepted absence note sets.', 'Attendance', 'Code for an accepted absence note', 'text', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create table attendance_codes (
  id uuid primary key default gen_random_uuid(),
  code text not null, label text not null,
  kind text not null check (kind in ('absent', 'tardy', 'present')),      -- present: at school but not in class (a field trip, the nurse)
  excused boolean not null default false,
  state_code text                                                           -- blank until mapped from the state's list (S-01, R-01)
);
create table attendance (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id),
  day date not null,
  class uuid references classes(id),               -- null: the office's daily entry
  code text not null,
  minutes_late int, note text,
  source text not null default 'teacher' check (source in ('teacher', 'office', 'note')),
  taken_by uuid references people(id), taken_at timestamptz not null default now()
);
-- Roll was taken for this class on this day (everyone not marked was present).
create table attendance_rolls (
  id uuid primary key default gen_random_uuid(),
  class uuid not null references classes(id), day date not null,
  taken_by uuid references people(id), taken_at timestamptz not null default now()
);
create table attendance_changes (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id), day date not null, class uuid references classes(id),
  old_code text, new_code text, reason text not null,
  changed_by uuid references people(id), changed_at timestamptz not null default now()
);
create table absence_notes (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id), guardian uuid references guardians(id),
  day_from date not null, day_to date not null check (day_to >= day_from), reason text not null,
  status text not null default 'Received' check (status in ('Received', 'Accepted', 'Not accepted')),
  decided_by uuid references people(id), decided_at timestamptz, created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['attendance_codes', 'attendance', 'attendance_rolls', 'attendance_changes', 'absence_notes']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['attendance', 'attendance_changes', 'absence_notes']::regclass[]) t;
create unique index attendance_codes_one on attendance_codes (org_id, code);
create unique index attendance_one on attendance (org_id, student, day, coalesce(class, '00000000-0000-0000-0000-000000000000'));
create unique index attendance_rolls_one on attendance_rolls (org_id, class, day);
create index on attendance (day); create index on attendance_changes (student, day);
create policy ac_read on attendance_codes for select to authenticated using (true);
revoke select on attendance, attendance_rolls, attendance_changes, absence_notes from authenticated;
insert into sis_fields (tbl, col, class, label, mask) values
  ('attendance', 'code', 'education', 'Attendance code', 'none'), ('attendance', 'day', 'education', 'Day', 'none'),
  ('attendance', 'note', 'restricted', 'Attendance note', 'hidden'), ('absence_notes', 'reason', 'restricted', 'Reason a parent gave', 'hidden'),
  ('attendance_changes', 'reason', 'education', 'Why attendance was changed', 'none');
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('student.absence_note', 'student', 'A parent sent an absence note', false, '{inapp}', 'Absence note to review', '{student}: {days}', '#/student_records/attendance')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ helpers
create or replace function _att_kind(p_code text) returns text language sql stable security definer set search_path = public as $$
  select kind || case when excused then ':excused' else '' end from attendance_codes where code = p_code
$$;
-- The official record for a day: the office's entry if there is one, else the mark from the official period.
create or replace function _daily_code(p_student uuid, p_day date) returns text language sql stable security definer set search_path = public as $$
  select coalesce(
    (select a.code from attendance a where a.student = p_student and a.day = p_day and a.class is null),
    (select a.code from attendance a join classes c on c.id = a.class
      where a.student = p_student and a.day = p_day and nullif(_setting('sis_attendance_official_period') #>> '{}', '') is not null
        and c.period = _setting('sis_attendance_official_period') #>> '{}' limit 1))
$$;
create or replace function _sis_teaches(p_class uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from class_staff s where s.class = p_class and s.person = current_person_id() and (s.ends_on is null or s.ends_on >= current_date))
$$;
create or replace function _att_set(p_student uuid, p_day date, p_class uuid, p_code text, p_minutes int, p_note text, p_source text, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
declare old text;
begin
  select code into old from attendance where student = p_student and day = p_day and class is not distinct from p_class;
  if old is not distinct from p_code then return; end if;
  if p_code is null then delete from attendance where student = p_student and day = p_day and class is not distinct from p_class;
  elsif old is null then
    insert into attendance (student, day, class, code, minutes_late, note, source, taken_by) values (p_student, p_day, p_class, p_code, p_minutes, nullif(trim(p_note), ''), p_source, current_person_id());
  else update attendance set code = p_code, minutes_late = p_minutes, note = coalesce(nullif(trim(p_note), ''), note), source = p_source, taken_by = current_person_id(), taken_at = now()
        where student = p_student and day = p_day and class is not distinct from p_class;
  end if;
  if p_reason is not null then
    insert into attendance_changes (student, day, class, old_code, new_code, reason, changed_by) values (p_student, p_day, p_class, old, p_code, p_reason, current_person_id());
  end if;
  if p_code is not null and _att_kind(p_code) like 'absent%' and _daily_code(p_student, p_day) = p_code then
    perform _publish('student.attendance.absent', jsonb_build_object('student', p_student, 'day', p_day, 'excused', _att_kind(p_code) like '%excused'), null);
  end if;
end $$;
revoke all on function _att_set(uuid, date, uuid, text, int, text, text, text), _daily_code(uuid, date), _att_kind(text) from public, anon, authenticated;

create or replace function save_attendance_code(p_code text, p_label text, p_kind text, p_excused boolean default false, p_state_code text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.attendance.code', 'Managing attendance codes isn''t part of your role.', p_code); end if;
  if coalesce(trim(p_code), '') = '' or coalesce(trim(p_label), '') = '' or p_kind not in ('absent', 'tardy', 'present') then
    return jsonb_build_object('allowed', false, 'reason', 'A code needs a code, a label and a kind: absent, tardy or present.'); end if;
  insert into attendance_codes (code, label, kind, excused, state_code) values (trim(p_code), trim(p_label), p_kind, coalesce(p_excused, false), nullif(trim(p_state_code), ''))
    on conflict (org_id, code) do update set label = excluded.label, kind = excluded.kind, excused = excluded.excused, state_code = excluded.state_code;
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ taking roll
-- A class's roster for a day with today's marks. The teacher of the class, or the office at that campus.
create or replace function attendance_roll(p_class uuid, p_day date default current_date) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'class', c.name, 'period', c.period, 'day', p_day, 'school_day', is_school_day(p_day, c.campus),
    'taken', (select jsonb_build_object('at', r.taken_at, 'by', (select full_name from people where id = r.taken_by)) from attendance_rolls r where r.class = c.id and r.day = p_day),
    'codes', (select coalesce(jsonb_agg(jsonb_build_object('code', code, 'label', label, 'kind', kind) order by kind, code), '[]') from attendance_codes),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name,
        'code', (select a.code from attendance a where a.student = s.id and a.day = p_day and a.class = c.id),
        'office', (select a.code from attendance a where a.student = s.id and a.day = p_day and a.class is null)) order by s.last_name, s.first_name), '[]')
      from class_enrollments e join students s on s.id = e.student
     where e.class = c.id and e.starts_on <= p_day and (e.ends_on is null or e.ends_on >= p_day) and s.status = 'enrolled'))
    from classes c where c.id = p_class and (_sis_teaches(c.id) or _sis_campus_ok(c.campus, 'sis.attendance.manage'))
$$;

-- p_marks: [{student, code, minutes_late}] for everyone NOT simply present. Everyone else on the roster is present.
create or replace function take_attendance(p_class uuid, p_day date, p_marks jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare c classes; me uuid := current_person_id(); office boolean; back int := coalesce((_setting('sis_attendance_teacher_days_back') #>> '{}')::int, 0);
        again boolean; m record; s record; n int := 0;
begin
  select * into c from classes where id = p_class;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such class.'); end if;
  office := _sis_campus_ok(c.campus, 'sis.attendance.manage');
  if not office and not (_sis_teaches(p_class) and has_capability(me, 'sis.attendance.take')) then return refuse('sis.attendance.take', 'You take roll for your own classes.', p_class::text); end if;
  if p_day > current_date then return jsonb_build_object('allowed', false, 'reason', 'Attendance can''t be taken for a day that hasn''t happened.'); end if;
  if not is_school_day(p_day, c.campus) then return jsonb_build_object('allowed', false, 'reason', 'That isn''t a school day on the calendar.'); end if;
  if not office and p_day < current_date - back then
    return jsonb_build_object('allowed', false, 'reason', 'That day is closed to teachers. Ask the attendance office to correct it.'); end if;
  if exists (select 1 from jsonb_array_elements(coalesce(p_marks, '[]')) x where not exists (select 1 from attendance_codes k where k.code = x ->> 'code')) then
    return jsonb_build_object('allowed', false, 'reason', 'One of those codes isn''t in the district''s list.'); end if;
  again := exists (select 1 from attendance_rolls where class = p_class and day = p_day);
  for s in select e.student from class_enrollments e where e.class = p_class and e.starts_on <= p_day and (e.ends_on is null or e.ends_on >= p_day) loop
    select x ->> 'code' as code, nullif(x ->> 'minutes_late', '')::int as mins into m from jsonb_array_elements(coalesce(p_marks, '[]')) x where (x ->> 'student')::uuid = s.student limit 1;
    perform _att_set(s.student, p_day, p_class, m.code, m.mins, null, case when office and not _sis_teaches(p_class) then 'office' else 'teacher' end, case when again then 'Roll retaken' end);
    if m.code is not null then n := n + 1; end if;
  end loop;
  insert into attendance_rolls (class, day, taken_by) values (p_class, p_day, me)
    on conflict (org_id, class, day) do update set taken_by = excluded.taken_by, taken_at = now();
  return jsonb_build_object('allowed', true, 'marked', n);
end $$;

-- The office: a daily entry, or a correction to any entry. Always with a reason, always in the trail.
create or replace function correct_attendance(p_student uuid, p_day date, p_code text, p_reason text, p_class uuid default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _student_staff(p_student, 'sis.attendance.manage') then return refuse('sis.attendance.correct', 'Correcting attendance for that student isn''t part of your role.', p_student::text); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why. The reason is kept with the change.'); end if;
  if nullif(p_code, '') is not null and not exists (select 1 from attendance_codes where code = p_code) then return jsonb_build_object('allowed', false, 'reason', 'That code isn''t in the district''s list.'); end if;
  if p_day > current_date then return jsonb_build_object('allowed', false, 'reason', 'That day hasn''t happened.'); end if;
  perform _att_set(p_student, p_day, p_class, nullif(p_code, ''), null, p_note, 'office', trim(p_reason));
  perform write_audit('sis.attendance.correct', 'Allowed', format('%s %s %s', p_student, p_day, coalesce(nullif(p_code, ''), 'present')));
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ absence notes from parents
create or replace function report_absence(p_student uuid, p_from date, p_to date, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare g uuid := current_guardian_id(); p uuid; nm text;
begin
  if g is null or not exists (select 1 from student_guardians sg where sg.guardian = g and sg.student = p_student and sg.active and sg.identity_verified) then
    return jsonb_build_object('allowed', false, 'reason', 'Only a verified parent or guardian can send an absence note.'); end if;
  if p_from is null or coalesce(p_to, p_from) < p_from or coalesce(p_to, p_from) - p_from > 30 or coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Give the day or days and the reason.'); end if;
  insert into absence_notes (student, guardian, day_from, day_to, reason) values (p_student, g, p_from, coalesce(p_to, p_from), trim(p_reason));
  select first_name || ' ' || last_name into nm from students where id = p_student;
  for p in select distinct a.person_id from role_assignments a where assignment_active(a) and a.department_id like 'campus%' and has_capability(a.person_id, 'sis.attendance.manage')
            and (select campus from students where id = p_student) = any (student_campus_scope(a.person_id)) limit 6 loop
    perform notify(p, 'student.absence_note', jsonb_build_object('student', nm, 'days', p_from::text || case when coalesce(p_to, p_from) > p_from then ' to ' || p_to::text else '' end), null);
  end loop;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function decide_absence_note(p_id uuid, p_accept boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare n absence_notes; code text := nullif(_setting('sis_attendance_excused_code') #>> '{}', ''); d date;
begin
  select * into n from absence_notes where id = p_id;
  if not found or not _student_staff(n.student, 'sis.attendance.manage') then return refuse('sis.attendance.note', 'Deciding absence notes for that student isn''t part of your role.', p_id::text); end if;
  if n.status <> 'Received' then return jsonb_build_object('allowed', false, 'reason', 'That note was already decided.'); end if;
  if p_accept and code is null then return jsonb_build_object('allowed', false, 'reason', 'Pick the code an accepted note sets, in Settings › Attendance.'); end if;
  if p_accept then
    for d in select x::date from generate_series(n.day_from, least(n.day_to, current_date), interval '1 day') x where is_school_day(x::date, (select campus from students where id = n.student)) loop
      perform _att_set(n.student, d, null, code, null, null, 'note', 'Absence note accepted');
    end loop;
  end if;
  update absence_notes set status = case when p_accept then 'Accepted' else 'Not accepted' end, decided_by = current_person_id(), decided_at = now() where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

-- What a parent sees, through the parent-rights engine (portal area `attendance`), which logs the disclosure.
create or replace function family_attendance(p_student uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  v := portal_view(p_student, 'attendance');
  if not (v ->> 'allowed')::boolean then return v; end if;
  return jsonb_build_object('allowed', true,
    'days', (select coalesce(jsonb_agg(jsonb_build_object('day', q.day, 'label', q.label, 'kind', q.kind, 'excused', q.excused) order by q.day desc), '[]')
               from (select d.day, k.label, k.kind, k.excused from (select distinct a.day from attendance a where a.student = p_student and a.day > current_date - 120) d
                       join attendance_codes k on k.code = _daily_code(p_student, d.day)) q),
    'notes', (select coalesce(jsonb_agg(jsonb_build_object('from', day_from, 'to', day_to, 'status', status) order by day_from desc), '[]') from absence_notes where student = p_student and created_at > now() - interval '120 days'));
end $$;

-- ------------------------------------------------------------------ the Attendance screen
create or replace function attendance_overview(p_day date default current_date) returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() p, student_campus_scope(current_person_id()) scope, has_capability(current_person_id(), 'sis.attendance.manage') mgr,
                     coalesce((_setting('sis_attendance_watch_absences') #>> '{}')::int, 3) wn, coalesce((_setting('sis_attendance_watch_days') #>> '{}')::int, 28) wd),
       daily as (select s.id, s.first_name, s.last_name, s.grade, s.campus, _daily_code(s.id, p_day) code from students s, me where me.mgr and s.status = 'enrolled' and s.campus = any (me.scope))
  select jsonb_build_object('allowed', true, 'day', p_day, 'can_manage', me.mgr, 'can_codes', has_capability(me.p, 'sis.calendar.manage'),
    'official_period', nullif(_setting('sis_attendance_official_period') #>> '{}', ''),
    'codes', (select coalesce(jsonb_agg(jsonb_build_object('code', code, 'label', label, 'kind', kind, 'excused', excused, 'state_code', state_code) order by kind, code), '[]') from attendance_codes),
    'my_classes', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'period', c.period,
                    'students', (select count(*) from class_enrollments e where e.class = c.id and e.starts_on <= p_day and (e.ends_on is null or e.ends_on >= p_day)),
                    'taken', exists (select 1 from attendance_rolls r where r.class = c.id and r.day = p_day),
                    'marked', (select count(*) from attendance a where a.class = c.id and a.day = p_day)) order by c.period nulls last, c.name), '[]')
                    from classes c where c.status = 'active' and _sis_teaches(c.id)),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name, 'school_day', is_school_day(p_day, u.location),
                    'enrolled', (select count(*) from daily d where d.campus = u.location),
                    'absent', (select count(*) from daily d where d.campus = u.location and _att_kind(d.code) like 'absent%'),
                    'tardy', (select count(*) from daily d where d.campus = u.location and _att_kind(d.code) like 'tardy%'),
                    'rolls_due', (select count(*) from classes c where c.campus = u.location and c.status = 'active'
                                    and exists (select 1 from class_enrollments e where e.class = c.id and e.starts_on <= p_day and (e.ends_on is null or e.ends_on >= p_day))
                                    and not exists (select 1 from attendance_rolls r where r.class = c.id and r.day = p_day))) order by u.name), '[]')
                    from org_units u where me.mgr and u.kind = 'campus' and u.location = any (me.scope)),
    'not_taken', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'period', c.period, 'campus', (select name from records where id = c.campus),
                    'teacher', (select string_agg(p.full_name, ', ') from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher')) order by c.period nulls last, c.name), '[]')
                    from classes c where me.mgr and c.campus = any (me.scope) and c.status = 'active' and is_school_day(p_day, c.campus)
                     and exists (select 1 from class_enrollments e where e.class = c.id and e.starts_on <= p_day and (e.ends_on is null or e.ends_on >= p_day))
                     and not exists (select 1 from attendance_rolls r where r.class = c.id and r.day = p_day)),
    'exceptions', (select coalesce(jsonb_agg(jsonb_build_object('student', d.id, 'name', d.last_name || ', ' || d.first_name, 'grade', d.grade, 'code', d.code,
                    'label', (select label from attendance_codes k where k.code = d.code), 'kind', _att_kind(d.code)) order by d.last_name, d.first_name), '[]') from daily d where d.code is not null),
    'notes', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'student', s.first_name || ' ' || s.last_name, 'from', n.day_from, 'to', n.day_to,
                    'by', (select full_name from guardians where id = n.guardian), 'sent', n.created_at) order by n.created_at), '[]')
                    from absence_notes n join students s on s.id = n.student where me.mgr and n.status = 'Received' and s.campus = any (me.scope)),
    'watch', (select coalesce(jsonb_agg(jsonb_build_object('student', w.id, 'name', w.name, 'grade', w.grade, 'unexcused', w.n, 'last', w.last) order by w.n desc, w.name), '[]')
                from (select s.id, s.last_name || ', ' || s.first_name name, s.grade, count(*) n, max(x.day) last
                        from students s join lateral (select distinct a.day from attendance a where a.student = s.id and a.day > current_date - me.wd) x on true
                       where me.mgr and s.status = 'enrolled' and s.campus = any (me.scope) and _att_kind(_daily_code(s.id, x.day)) = 'absent'
                       group by s.id having count(*) >= me.wn) w),
    'watch_rule', jsonb_build_object('absences', me.wn, 'days', me.wd),
    'changes', (select coalesce(jsonb_agg(jsonb_build_object('student', s.first_name || ' ' || s.last_name, 'day', c.day, 'old', coalesce(c.old_code, 'present'), 'new', coalesce(c.new_code, 'present'),
                    'reason', c.reason, 'by', (select full_name from people where id = c.changed_by), 'at', c.changed_at) order by c.changed_at desc), '[]')
                  from (select * from attendance_changes order by changed_at desc limit 200) c join students s on s.id = c.student where me.mgr and s.campus = any (me.scope)),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.last_name || ', ' || d.first_name) order by d.last_name, d.first_name), '[]') from daily d))
    from me where has_capability(me.p, 'sis.attendance.take') or me.mgr
$$;

-- An export kind: counts per student, nothing restricted.
create or replace function _export_attendance(p_students uuid[]) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('student_number', s.local_id, 'last_name', s.last_name, 'first_name', s.first_name, 'grade', s.grade,
           'absent_unexcused', (select count(*) from (select distinct a.day from attendance a where a.student = s.id) d where _att_kind(_daily_code(s.id, d.day)) = 'absent'),
           'absent_excused', (select count(*) from (select distinct a.day from attendance a where a.student = s.id) d where _att_kind(_daily_code(s.id, d.day)) = 'absent:excused'),
           'tardy', (select count(*) from (select distinct a.day from attendance a where a.student = s.id) d where _att_kind(_daily_code(s.id, d.day)) like 'tardy%')) order by s.last_name, s.first_name), '[]')
    from students s where s.id = any (p_students)
$$;
revoke all on function _export_attendance(uuid[]) from public, anon, authenticated;
insert into sis_export_kinds (kind, label, classes, fn) values ('attendance', 'Attendance totals by student', '{directory,education}', '_export_attendance');

grant execute on function save_attendance_code(text, text, text, boolean, text), attendance_roll(uuid, date), take_attendance(uuid, date, jsonb),
  correct_attendance(uuid, date, text, text, uuid, text), report_absence(uuid, date, date, text), decide_absence_note(uuid, boolean),
  family_attendance(uuid), attendance_overview(date) to authenticated;
select _hand_functions_to_app();
