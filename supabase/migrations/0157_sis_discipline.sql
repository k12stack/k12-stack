-- 0157 SIS wave, phase 5: discipline (docs/work-orders/2026-12-04-sis.md). Module `student`.
--
-- A referral from any staff member, an administrator's decision, parent notice, removal days and a restraint log.
-- Narratives, statements and notes are highly restricted: encrypted at rest (0152), opened only by the campus
-- administrators who handle discipline, and every opening is logged against each student involved.
--
-- NOT here: the Student Code of Conduct, which behaviors require which action, hearing and appeal steps, the limits
-- on removing a student with a disability, restraint documentation and notice deadlines, and state discipline
-- codes (the Education Code's discipline chapter and the state's restraint rule, source S-05). Codes are district-entered; the rest says Pause and confirm.

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('sis.discipline.report', 'student_records', 'Discipline', 'File a discipline referral', 'Report an incident at your campus. You see the status of your own referrals, not what was decided or written by others.', false, 70),
  ('sis.discipline.manage', 'student_records', 'Discipline', 'Handle discipline', 'Read incident narratives, decide actions, record parent notice and keep the restraint log, at your campuses. Each record opened is logged.', true, 71)
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability)
  select b, 'sis.discipline.report' from unnest(array['Teacher', 'Substitute', 'Instructional Aide', 'Counselor', 'Administrative Assistant', 'Attendance Clerk', 'Assistant Principal', 'Principal']) b
  union all select b, 'sis.discipline.manage' from unnest(array['Assistant Principal', 'Principal', 'Director']) b
on conflict do nothing;
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('sis_discipline_removal_watch_days', '5', 'A district choice: total days removed from class in the school year that put a student on the removal watch list. Limits in law, and the rules for students with disabilities, are not built in: Pause and confirm (S-05).', 'Discipline', 'Removal days that put a student on the watch list', 'number', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create table discipline_codes (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('behavior', 'action')), code text not null, label text not null,
  removal boolean not null default false,          -- an action that takes the student out of class
  state_code text
);
create table discipline_incidents (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null, occurred_at timestamptz not null, location text, behavior_code text not null,
  narrative_enc bytea,
  status text not null default 'Open' check (status in ('Open', 'Closed')),
  reported_by uuid references people(id), created_at timestamptz not null default now(), closed_by uuid references people(id), closed_at timestamptz
);
create table discipline_students (
  id uuid primary key default gen_random_uuid(),
  incident uuid not null references discipline_incidents(id) on delete cascade, student uuid not null references students(id),
  role text not null default 'involved' check (role in ('involved', 'harmed', 'witness')), statement_enc bytea
);
create table discipline_actions (
  id uuid primary key default gen_random_uuid(),
  incident uuid not null references discipline_incidents(id), student uuid not null references students(id),
  action_code text not null, starts_on date not null, days numeric(5, 1) not null default 0, notes_enc bytea,
  decided_by uuid references people(id), decided_at timestamptz not null default now(),
  parent_notified_on date, parent_notified_how text
);
create table restraint_log (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id), campus uuid not null, occurred_at timestamptz not null, minutes int,
  kind text not null check (kind in ('restraint', 'time_out')), staff text, description_enc bytea,
  parent_notified_on date, parent_notified_how text, written_notice_on date,
  created_by uuid references people(id), created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['discipline_codes', 'discipline_incidents', 'discipline_students', 'discipline_actions', 'restraint_log']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['discipline_incidents', 'discipline_students', 'discipline_actions', 'restraint_log']::regclass[]) t;
create unique index discipline_codes_one on discipline_codes (org_id, kind, code);
create unique index discipline_students_one on discipline_students (org_id, incident, student);
create index on discipline_actions (student); create index on discipline_incidents (campus, status);
create policy dc_read on discipline_codes for select to authenticated using ((select current_level()) between 1 and 6);
revoke select on discipline_incidents, discipline_students, discipline_actions, restraint_log from authenticated;
insert into sis_fields (tbl, col, class, label, mask) values
  ('discipline_incidents', 'narrative_enc', 'high', 'What happened', 'hidden'), ('discipline_incidents', 'behavior_code', 'restricted', 'Behavior', 'hidden'),
  ('discipline_incidents', 'location', 'restricted', 'Where it happened', 'hidden'), ('discipline_students', 'statement_enc', 'high', 'Student statement', 'hidden'),
  ('discipline_students', 'role', 'restricted', 'Part in the incident', 'hidden'), ('discipline_actions', 'action_code', 'restricted', 'Discipline action', 'hidden'),
  ('discipline_actions', 'days', 'restricted', 'Days removed', 'hidden'), ('discipline_actions', 'notes_enc', 'high', 'Administrator''s notes', 'hidden'),
  ('restraint_log', 'description_enc', 'high', 'Restraint description', 'hidden'), ('restraint_log', 'kind', 'restricted', 'Restraint or time-out', 'hidden');
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('student.discipline_referral', 'student', 'A discipline referral was filed', false, '{inapp}', 'Discipline referral', '{who} filed a referral at {campus}.', '#/student_records/discipline')
on conflict (topic) do nothing;

-- Open an encrypted field for someone whose role covers this student for this kind of record (or who has emergency
-- access to them). Every opening is logged. Later phases use it with their own capability.
create or replace function sis_open(p_cipher bytea, p_student uuid, p_field text, p_capability text) returns text language plpgsql security definer set search_path = public as $$
begin
  if p_cipher is null then return null; end if;
  if not (_student_staff(p_student, p_capability) or exists (select 1 from sis_break_glass b where b.person = current_person_id() and b.student = p_student and now() between b.starts and b.ends)) then return null; end if;
  insert into sensitive_access_log (person, student, action, field) values (current_person_id(), p_student, 'decrypt', p_field);
  return extensions.pgp_sym_decrypt(p_cipher, _sis_key());
end $$;
revoke all on function sis_open(bytea, uuid, text, text) from public, anon, authenticated;

create or replace function save_discipline_code(p_kind text, p_code text, p_label text, p_removal boolean default false, p_state_code text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.discipline.code', 'Discipline codes are entered by Student Services, from the Student Code of Conduct.', p_code); end if;
  if p_kind not in ('behavior', 'action') or coalesce(trim(p_code), '') = '' or coalesce(trim(p_label), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'A code needs a kind (behavior or action), a code and a label.'); end if;
  insert into discipline_codes (kind, code, label, removal, state_code) values (p_kind, trim(p_code), trim(p_label), coalesce(p_removal, false) and p_kind = 'action', nullif(trim(p_state_code), ''))
    on conflict (org_id, kind, code) do update set label = excluded.label, removal = excluded.removal, state_code = excluded.state_code;
  return jsonb_build_object('allowed', true);
end $$;

-- p_students: [{student, role}]. Anyone on the campus staff can file one; they don't see it again in full.
create or replace function report_incident(p_campus uuid, p_occurred_at timestamptz, p_behavior text, p_narrative text, p_students jsonb, p_location text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; me uuid := current_person_id(); p uuid; x jsonb;
begin
  if not _sis_campus_ok(p_campus, 'sis.discipline.report') then return refuse('sis.discipline.report', 'Filing a referral at that campus isn''t part of your role.', p_campus::text); end if;
  if not exists (select 1 from discipline_codes where kind = 'behavior' and code = p_behavior) then return jsonb_build_object('allowed', false, 'reason', 'Pick a behavior from the district''s list.'); end if;
  if length(coalesce(trim(p_narrative), '')) < 10 or coalesce(jsonb_array_length(p_students), 0) = 0 or p_occurred_at is null or p_occurred_at > now() + interval '5 minutes' then
    return jsonb_build_object('allowed', false, 'reason', 'Say when it happened, what happened, and which students were involved.'); end if;
  if exists (select 1 from jsonb_array_elements(p_students) s where not exists (select 1 from students st where st.id = (s ->> 'student')::uuid and st.campus = p_campus)) then
    return jsonb_build_object('allowed', false, 'reason', 'Every student must be enrolled at that campus.'); end if;
  begin
    insert into discipline_incidents (campus, occurred_at, location, behavior_code, narrative_enc, reported_by)
      values (p_campus, p_occurred_at, nullif(trim(p_location), ''), p_behavior, sis_encrypt(trim(p_narrative)), me) returning id into id_;
  exception when others then
    if sqlerrm = 'sis_key_missing' then return jsonb_build_object('allowed', false, 'reason', 'Encryption key not set. Discipline records can''t be saved until the System Architect sets it.'); end if;
    raise;
  end;
  for x in select * from jsonb_array_elements(p_students) loop
    insert into discipline_students (incident, student, role) values (id_, (x ->> 'student')::uuid, coalesce(nullif(x ->> 'role', ''), 'involved')) on conflict do nothing;
  end loop;
  for p in select distinct a.person_id from role_assignments a where assignment_active(a) and a.person_id <> me and a.department_id like 'campus%'
            and has_capability(a.person_id, 'sis.discipline.manage') and p_campus = any (student_campus_scope(a.person_id)) limit 6 loop
    perform notify(p, 'student.discipline_referral', jsonb_build_object('who', (select full_name from people where id = me), 'campus', (select name from records where id = p_campus)), null);
  end loop;
  perform write_audit('sis.discipline.report', 'Allowed', id_::text);
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- The full record, for the administrators who handle discipline at that campus. Opening it is logged per student.
create or replace function incident_detail(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare i discipline_incidents; first_ uuid; out jsonb;
begin
  select * into i from discipline_incidents where id = p_id;
  if not found or not _sis_campus_ok(i.campus, 'sis.discipline.manage') then
    perform write_audit('sis.discipline.open', 'Denied', p_id::text);
    return jsonb_build_object('allowed', false, 'reason', 'Reading discipline records at that campus isn''t part of your role.');
  end if;
  select student into first_ from discipline_students where incident = p_id order by (role = 'involved') desc, id limit 1;
  out := jsonb_build_object('allowed', true, 'id', i.id, 'status', i.status, 'occurred_at', i.occurred_at, 'location', i.location, 'campus', (select name from records where id = i.campus),
    'behavior', (select label from discipline_codes where kind = 'behavior' and code = i.behavior_code), 'reported_by', (select full_name from people where id = i.reported_by),
    'mine', i.reported_by = current_person_id(),
    'narrative', sis_open(i.narrative_enc, first_, 'discipline_incidents.narrative_enc', 'sis.discipline.manage'),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('student', s.student, 'name', st.first_name || ' ' || st.last_name, 'grade', st.grade, 'role', s.role,
        'removed_days', (select coalesce(sum(a.days), 0) from discipline_actions a join discipline_codes c on c.kind = 'action' and c.code = a.action_code and c.removal
                           where a.student = s.student and a.starts_on >= coalesce((select starts_on from school_years where status = 'Current'), current_date - 365))) order by s.role, st.last_name), '[]')
      from discipline_students s join students st on st.id = s.student where s.incident = p_id),
    'actions', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'student', (select first_name || ' ' || last_name from students where id = a.student),
        'action', (select label from discipline_codes where kind = 'action' and code = a.action_code), 'starts_on', a.starts_on, 'days', a.days,
        'notes', sis_open(a.notes_enc, a.student, 'discipline_actions.notes_enc', 'sis.discipline.manage'),
        'decided_by', (select full_name from people where id = a.decided_by), 'parent_notified_on', a.parent_notified_on, 'parent_notified_how', a.parent_notified_how) order by a.decided_at), '[]')
      from discipline_actions a where a.incident = p_id));
  -- the narrative names everyone in it, so the opening is logged against each of them
  insert into sensitive_access_log (person, student, action, field) select current_person_id(), s.student, 'decrypt', 'discipline_incidents.narrative_enc'
    from discipline_students s where s.incident = p_id and s.student <> first_;
  return out;
end $$;

create or replace function assign_discipline_action(p_incident uuid, p_student uuid, p_action text, p_starts date, p_days numeric default 0, p_notes text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i discipline_incidents; c discipline_codes; me uuid := current_person_id();
begin
  select * into i from discipline_incidents where id = p_incident;
  if not found or not _sis_campus_ok(i.campus, 'sis.discipline.manage') then return refuse('sis.discipline.action', 'Deciding discipline at that campus isn''t part of your role.', p_incident::text); end if;
  if i.reported_by = me then return refuse('sis.discipline.action', 'You filed this referral. Another administrator decides it.', p_incident::text); end if;
  if i.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'This incident is closed.'); end if;
  select * into c from discipline_codes where kind = 'action' and code = p_action;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Pick an action from the district''s list.'); end if;
  if not exists (select 1 from discipline_students where incident = p_incident and student = p_student and role = 'involved') then
    return jsonb_build_object('allowed', false, 'reason', 'An action is for a student involved in the incident.'); end if;
  if p_starts is null or coalesce(p_days, 0) < 0 or (c.removal and coalesce(p_days, 0) <= 0) then return jsonb_build_object('allowed', false, 'reason', 'Give the first day, and for a removal how many days.'); end if;
  insert into discipline_actions (incident, student, action_code, starts_on, days, notes_enc, decided_by) values (p_incident, p_student, p_action, p_starts, coalesce(p_days, 0), sis_encrypt(nullif(trim(p_notes), '')), me);
  perform _publish('student.discipline.action_assigned', jsonb_build_object('student', p_student, 'removal', c.removal, 'starts_on', p_starts, 'days', coalesce(p_days, 0)), null);
  perform write_audit('sis.discipline.action', 'Allowed', format('%s %s', p_incident, p_action));
  return jsonb_build_object('allowed', true, 'note', 'Record how and when the parent was told.');
end $$;

create or replace function record_discipline_notice(p_action uuid, p_how text, p_on date default current_date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a discipline_actions;
begin
  select * into a from discipline_actions where id = p_action;
  if not found or not _student_staff(a.student, 'sis.discipline.manage') then return refuse('sis.discipline.notice', 'That isn''t part of your role.', p_action::text); end if;
  if coalesce(trim(p_how), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say how the parent was told: a call, in person, a letter.'); end if;
  update discipline_actions set parent_notified_on = coalesce(p_on, current_date), parent_notified_how = trim(p_how) where id = p_action;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function close_incident(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare i discipline_incidents;
begin
  select * into i from discipline_incidents where id = p_id;
  if not found or not _sis_campus_ok(i.campus, 'sis.discipline.manage') then return refuse('sis.discipline.close', 'That isn''t part of your role.', p_id::text); end if;
  if i.reported_by = current_person_id() then return refuse('sis.discipline.close', 'You filed this referral. Another administrator closes it.', p_id::text); end if;
  if exists (select 1 from discipline_actions where incident = p_id and parent_notified_on is null) then
    return jsonb_build_object('allowed', false, 'reason', 'Record parent notice for every action before closing.'); end if;
  update discipline_incidents set status = 'Closed', closed_by = current_person_id(), closed_at = now() where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ restraint and time-out
create or replace function log_restraint(p_student uuid, p_occurred_at timestamptz, p_kind text, p_minutes int, p_staff text, p_description text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _student_staff(p_student, 'sis.discipline.manage') then return refuse('sis.restraint.log', 'Keeping the restraint log for that student isn''t part of your role.', p_student::text); end if;
  if p_kind not in ('restraint', 'time_out') or p_occurred_at is null or length(coalesce(trim(p_description), '')) < 10 or coalesce(trim(p_staff), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say when, what kind, which staff, and what happened.'); end if;
  insert into restraint_log (student, campus, occurred_at, minutes, kind, staff, description_enc, created_by)
    values (p_student, (select campus from students where id = p_student), p_occurred_at, p_minutes, p_kind, trim(p_staff), sis_encrypt(trim(p_description)), current_person_id());
  perform write_audit('sis.restraint.log', 'Allowed', p_student::text);
  return jsonb_build_object('allowed', true, 'note', 'Record when the parent was told and when written notice went home.');
exception when others then
  if sqlerrm = 'sis_key_missing' then return jsonb_build_object('allowed', false, 'reason', 'Encryption key not set. This can''t be saved until the System Architect sets it.'); end if;
  raise;
end $$;

create or replace function record_restraint_notice(p_id uuid, p_how text, p_on date default current_date, p_written_on date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r restraint_log;
begin
  select * into r from restraint_log where id = p_id;
  if not found or not _student_staff(r.student, 'sis.discipline.manage') then return refuse('sis.restraint.notice', 'That isn''t part of your role.', p_id::text); end if;
  update restraint_log set parent_notified_on = coalesce(p_on, parent_notified_on), parent_notified_how = coalesce(nullif(trim(p_how), ''), parent_notified_how), written_notice_on = coalesce(p_written_on, written_notice_on) where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function restraint_detail(p_id uuid) returns jsonb language sql security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'student', (select first_name || ' ' || last_name from students where id = r.student), 'occurred_at', r.occurred_at, 'kind', r.kind, 'minutes', r.minutes, 'staff', r.staff,
    'description', sis_open(r.description_enc, r.student, 'restraint_log.description_enc', 'sis.discipline.manage'))
    from restraint_log r where r.id = p_id and _student_staff(r.student, 'sis.discipline.manage')
$$;

-- What a parent sees (portal area `discipline`): what was decided for their child, never the narrative or other students.
create or replace function family_discipline(p_student uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  v := portal_view(p_student, 'discipline');
  if not (v ->> 'allowed')::boolean then return v; end if;
  return jsonb_build_object('allowed', true, 'actions', (select coalesce(jsonb_agg(jsonb_build_object('date', a.starts_on, 'days', a.days,
      'behavior', (select label from discipline_codes c join discipline_incidents i on i.id = a.incident where c.kind = 'behavior' and c.code = i.behavior_code),
      'action', (select label from discipline_codes where kind = 'action' and code = a.action_code)) order by a.starts_on desc), '[]')
    from discipline_actions a where a.student = p_student and a.starts_on > current_date - 365));
end $$;

-- ------------------------------------------------------------------ the Discipline screen
create or replace function discipline_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() p, student_campus_scope(current_person_id()) scope, has_capability(current_person_id(), 'sis.discipline.manage') mgr,
                     coalesce((_setting('sis_discipline_removal_watch_days') #>> '{}')::numeric, 5) wd, coalesce((select starts_on from school_years where status = 'Current'), current_date - 365) ys),
       inc as (select i.* from discipline_incidents i, me where me.mgr and i.campus = any (me.scope))
  select jsonb_build_object('allowed', true, 'can_manage', me.mgr, 'can_codes', has_capability(me.p, 'sis.calendar.manage'), 'watch_days', me.wd,
    'codes', (select coalesce(jsonb_agg(jsonb_build_object('kind', kind, 'code', code, 'label', label, 'removal', removal, 'state_code', state_code) order by kind, code), '[]') from discipline_codes),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus' and u.location = any (me.scope)),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'campus', s.campus) order by s.last_name, s.first_name), '[]') from students s where s.status = 'enrolled' and s.campus = any (me.scope)),
    'mine', (select coalesce(jsonb_agg(jsonb_build_object('occurred_at', i.occurred_at, 'status', i.status, 'filed', i.created_at) order by i.created_at desc), '[]')
               from discipline_incidents i where i.reported_by = me.p and i.created_at > now() - interval '90 days'),
    'incidents', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'occurred_at', i.occurred_at, 'campus', (select name from records where id = i.campus), 'status', i.status,
                    'behavior', (select label from discipline_codes where kind = 'behavior' and code = i.behavior_code),
                    'students', (select count(*) from discipline_students s where s.incident = i.id and s.role = 'involved'),
                    'actions', (select count(*) from discipline_actions a where a.incident = i.id),
                    'notice_due', (select count(*) from discipline_actions a where a.incident = i.id and a.parent_notified_on is null),
                    'reported_by', (select full_name from people where id = i.reported_by)) order by (i.status = 'Open') desc, i.occurred_at desc), '[]')
                    from (select * from inc where status = 'Open' or occurred_at > now() - interval '60 days' order by occurred_at desc limit 200) i),
    'by_behavior', (select coalesce(jsonb_agg(jsonb_build_object('behavior', b.label, 'n', b.n) order by b.n desc), '[]')
                      from (select (select label from discipline_codes where kind = 'behavior' and code = inc.behavior_code) label, count(*) n from inc where occurred_at >= me.ys group by 1) b),
    'removals', (select coalesce(jsonb_agg(jsonb_build_object('student', r.name, 'grade', r.grade, 'days', r.days) order by r.days desc), '[]')
                   from (select s.last_name || ', ' || s.first_name name, s.grade, sum(a.days) days from discipline_actions a join discipline_codes c on c.kind = 'action' and c.code = a.action_code and c.removal
                           join students s on s.id = a.student where me.mgr and s.campus = any (me.scope) and a.starts_on >= me.ys group by s.id having sum(a.days) >= me.wd) r),
    'restraints', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'student', (select first_name || ' ' || last_name from students where id = r.student), 'occurred_at', r.occurred_at, 'kind', r.kind,
                    'minutes', r.minutes, 'parent_notified_on', r.parent_notified_on, 'written_notice_on', r.written_notice_on) order by r.occurred_at desc), '[]')
                     from restraint_log r where me.mgr and r.campus = any (me.scope) and r.occurred_at >= me.ys))
    from me where me.mgr or has_capability(me.p, 'sis.discipline.report')
$$;

grant execute on function save_discipline_code(text, text, text, boolean, text), report_incident(uuid, timestamptz, text, text, jsonb, text), incident_detail(uuid),
  assign_discipline_action(uuid, uuid, text, date, numeric, text), record_discipline_notice(uuid, text, date), close_incident(uuid),
  log_restraint(uuid, timestamptz, text, int, text, text), record_restraint_notice(uuid, text, date, date), restraint_detail(uuid), family_discipline(uuid), discipline_overview() to authenticated;
select _hand_functions_to_app();

-- A campus column is a location record. Saying so lets a visitor sandbox (a renumbered copy of the demo district,
-- 0013) follow it; without the reference the copy would still point at the demo district's campuses.
alter table enrollments add foreign key (campus) references records(id);
alter table registrations add foreign key (campus) references records(id);
alter table school_days add foreign key (campus) references records(id);
alter table schedule_sections add foreign key (campus) references records(id);
alter table sis_exports add foreign key (campus) references records(id);
alter table discipline_incidents add foreign key (campus) references records(id);
alter table restraint_log add foreign key (campus) references records(id);

-- The demo district and its visitor sandboxes share one derived key (both hold only synthetic data, and a sandbox
-- cannot see the demo district's row to borrow its id, which is what 0152 tried). A real district's key is its own.
create or replace function _sis_key() returns text language plpgsql stable security definer set search_path = public as $$
declare k text := nullif(current_setting('k12.sis_key', true), ''); who text;
begin
  if current_org() is null then raise exception 'sis_key_missing' using hint = 'No district is selected.'; end if;
  if k is null then
    begin execute 'select decrypted_secret from vault.decrypted_secrets where name = ''k12_sis_key'' limit 1' into k;
    exception when others then k := null; end;
  end if;
  if k is null or length(k) < 32 then raise exception 'sis_key_missing' using hint = 'Encryption key not set. Set k12.sis_key or the vault secret k12_sis_key (32 characters or more).'; end if;
  select case when o.kind in ('demo', 'sandbox') then 'demo' else o.id::text end into who from organizations o where o.id = current_org();
  return encode(extensions.hmac(coalesce(who, current_org()::text), k, 'sha256'), 'hex');
end $$;
revoke all on function _sis_key() from public, anon, authenticated;
select _hand_functions_to_app();
