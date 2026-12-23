-- 0374: a family asks for another campus, and a team knows who is ready to play
-- (docs/work-orders/2026-12-23-rentals-energy-transfers-athletics.md). Module `student`.
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - transfer_student could move a student, and nobody could ask for a move: no request, no reason, no seats, no answer;
--   - a student who moved kept their classes at the old campus open, so the old teachers still saw them;
--   - there was no team, no roster, and nowhere to say that a physical is on file.
--
-- Transfers inside the district. The family asks in the family portal, or the office enters a paper request. Staff see the
-- seats each campus entered. Someone who covers both campuses, and who neither entered the request nor is one of the
-- student's adults, decides with a reason the family reads. The student moves only after the family says yes, on the day that was offered.
-- What the family wrote is encrypted, opens for that decision only, and every opening is logged. No rule on who may
-- transfer, no order of priority and no deadline is built in: the district writes its own rules, families read them first,
-- and requests stay closed until it has. UNVERIFIED — LEGAL REVIEW REQUIRED: who may ask and accept when parents share decisions,
-- and any transfer a law requires. Transfers from other districts are not built.
--
-- Athletics. A team, its roster for a school year, and a checklist. A physical is a health record: this keeps that it is
-- on file, its date, and an end worked out from the number of days the district sets. There is no column for a finding, a
-- doctor or a note, on purpose. A coach sees On file, Missing or Expired, for the coach's own teams. The grades check is
-- yes, no or not known, never a grade. State athletic rules are not read: UNVERIFIED — LEGAL REVIEW REQUIRED, and no
-- screen says a student is eligible under them.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0374: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into capabilities (key, app_id, area, label, description, sensitive, sort, record_class) values
  ('sis.athletics.view', 'student_records', 'Athletics', 'See a team''s checklist', 'See who is on the teams you coach and whether each item on the checklist is on file. Never a grade, a date or a medical finding. Adding a coach to a team gives this.', true, 90, 'student'),
  ('sis.athletics.manage', 'student_records', 'Athletics', 'Manage teams and record physicals', 'Set up teams and rosters at your campuses, and record that a physical or a form is on file. Give it by name to an athletic trainer or coordinator.', true, 91, 'student')
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability)
  select b, c from unnest(array['Principal', 'Assistant Principal', 'Director']) b, unnest(array['sis.athletics.view', 'sis.athletics.manage']) c on conflict do nothing;
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('transfer_requests_open', 'false', 'District choice. Off until the district opens it.', 'Enrollment', 'Families can ask for another campus', 'boolean', 'department:student_services'),
  ('transfer_rules_text', '""', 'The district''s own transfer policy. Nothing is suggested.', 'Enrollment', 'Transfer rules families read first', 'text', 'department:student_services'),
  ('transfer_answer_days', '0', 'District choice. 0 means no deadline.', 'Enrollment', 'Days a family has to answer an offer', 'number', 'department:student_services'),
  ('athletics_physical_days', '0', 'District choice, from the rules it follows. 0 means not set. UNVERIFIED — LEGAL REVIEW REQUIRED.', 'Athletics', 'Days a physical counts for', 'number', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('student.transfer_waiting', 'student', 'A transfer request is waiting', false, '{inapp,email}', 'A transfer request to review', 'A family asked for {campus}. Open Transfers to read it and decide.', '#/student_records/transfers'),
  ('student.transfer_answered', 'student', 'A family answered a transfer offer', false, '{inapp}', 'A family answered an offer', 'A family {answer} a place at {campus}.', '#/student_records/transfers')
on conflict (topic) do nothing;

-- ================================================================== moving a student
create table transfer_seats (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id), year uuid not null references school_years(id), grade text not null,
  seats int not null check (seats between 0 and 5000), set_by uuid references people(id), set_at timestamptz not null default now()
);
create table transfer_requests (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id), year uuid not null references school_years(id),
  from_campus uuid not null references records(id), to_campus uuid not null references records(id), grade text,
  guardian uuid references guardians(id), entered_by uuid references people(id), asked_at timestamptz not null default now(), reason_enc bytea,
  status text not null default 'Asked' check (status in ('Asked', 'Offered', 'Not approved', 'Accepted', 'Declined', 'Withdrawn', 'Expired', 'Moved', 'Stopped')),
  decided_by uuid references people(id), decided_at timestamptz, decision text, office_note_enc bytea,
  starts_on date, answer_by date, answered_at timestamptz, answered_how text, moved_at timestamptz, check (from_campus <> to_campus)
);
select _org_table('transfer_seats'), _org_table('transfer_requests');
select _legal_hold_guard_on('transfer_seats'), _legal_hold_guard_on('transfer_requests');
create unique index transfer_seats_one on transfer_seats (org_id, campus, year, grade);
create unique index transfer_requests_open on transfer_requests (org_id, student) where status in ('Asked', 'Offered', 'Accepted');
create index on transfer_requests (to_campus, status);
revoke all on transfer_seats, transfer_requests from anon, authenticated;
insert into sis_fields (tbl, col, class, label, mask) values
  ('transfer_requests', 'reason_enc', 'high', 'Why the family asked', 'hidden'), ('transfer_requests', 'office_note_enc', 'high', 'The office''s note', 'hidden'),
  ('transfer_requests', 'decision', 'restricted', 'What the family was told', 'hidden'), ('transfer_requests', 'to_campus', 'restricted', 'Campus asked for', 'hidden');

-- Both encrypted columns are on the list the re-encrypt reads (0212)
do $$ begin
  perform pg_temp.swap('_sis_encrypted_columns()', $x$('ai_internal_servers', 'key_cipher')$x$, $x$('ai_internal_servers', 'key_cipher'),
         ('transfer_requests', 'reason_enc'), ('transfer_requests', 'office_note_enc')$x$);
end $$;

-- One place moves a student, for the office's own transfer and for a family's
create function _move_student(p_student uuid, p_campus uuid, p_on date) returns text
language plpgsql security definer set search_path = public as $$
declare e enrollments;
begin
  select * into e from enrollments where student = p_student and exited_on is null for update;
  if not found then return 'This student has no open enrollment.'; end if;
  if e.campus = p_campus then return 'The student is already at that campus.'; end if;
  if p_on <= e.entered_on then return 'The first day at the new campus must be after the first day at the old one.'; end if;
  update enrollments set exited_on = p_on - 1, exit_note = 'Transfer inside the district' where id = e.id;
  perform _enroll(p_student, p_campus, e.grade, p_on, null);
  perform _leave_teams(p_student, p_campus);
  return null;
end $$;
-- A student who moved or left is no longer on the teams at the old campus
create function _leave_teams(p_student uuid, p_keep uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update athletic_rosters r set left_on = current_date from athletic_teams t where t.id = r.team and r.student = p_student and r.left_on is null and t.campus is distinct from p_keep;
end $$;
do $$ begin
  perform pg_temp.swap('transfer_student(uuid,uuid,date)', $x$  if p_on <= e.entered_on then return jsonb_build_object('allowed', false, 'reason', 'The first day at the new campus must be after the first day at the old one.'); end if;
  update enrollments set exited_on = p_on - 1, exit_note = 'Transfer inside the district' where id = e.id;
  perform _enroll(p_student, p_campus, e.grade, p_on, null);
$x$, $x$  if p_on <= e.entered_on then return jsonb_build_object('allowed', false, 'reason', 'The first day at the new campus must be after the first day at the old one.'); end if;
  perform _move_student(p_student, p_campus, p_on);
$x$);
  perform pg_temp.swap('withdraw_student(uuid,date,text,text)', $x$  update students set status = 'withdrawn', withdrawn_on = p_on where id = p_student;$x$,
  $x$  update students set status = 'withdrawn', withdrawn_on = p_on where id = p_student;
  perform _leave_teams(p_student, null);$x$);
end $$;

-- Teaching and Learning closes the classes left behind. It owns that table; Student Records only says the student moved.
create function learning_on_moved(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; s uuid; at_ date; last_ date;
begin
  select * into e from events where id = p_event;
  s := nullif(e.payload ->> 'student', '')::uuid; at_ := coalesce(nullif(e.payload ->> 'on', '')::date, current_date);
  if s is null then return; end if;
  last_ := case when e.name = 'student.enrollment.ended' then at_ else at_ - 1 end;
  update class_enrollments ce set ends_on = greatest(last_, ce.starts_on) from classes c
   where c.id = ce.class and ce.student = s and (ce.ends_on is null or ce.ends_on > last_)
     and (e.name = 'student.enrollment.ended' or c.campus <> (e.payload ->> 'campus')::uuid);
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('learning', 'student.enrollment.started', 'Close the classes a student left at another campus', 'learning_on_moved'),
  ('learning', 'student.enrollment.ended', 'Close the classes of a student who left the district', 'learning_on_moved')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

create function _transfer_open() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((_setting('transfer_requests_open') #>> '{}')::boolean, false) and coalesce(trim(_setting('transfer_rules_text') #>> '{}'), '') <> ''
$$;
-- May this adult ask for, or answer for, this student online? The parent-rights engine decides (0070): a verified adult the
-- district may give information to, and never one whose order takes school decisions away.
create function _transfer_adult(p_student uuid, p_guardian uuid) returns text
language plpgsql stable security definer set search_path = public as $$
declare p jsonb;
begin
  if p_guardian is null then return 'Sign in to the family portal.'; end if;
  p := _parent_permissions(p_student, p_guardian) -> 'permissions';
  if not coalesce((p -> 'receive_information' ->> 'access')::boolean, false) or p -> 'educational_decisions' ->> 'state' = 'denied' then
    return 'This can''t be done online for this student. Contact the campus office.'; end if;
  return null;
end $$;
-- Someone who covers both campuses, and is not one of the student's adults
create function _transfer_decider(p_person uuid, t transfer_requests) returns boolean
language sql stable security definer set search_path = public as $$
  select has_capability(p_person, 'sis.enroll.manage') and array[t.from_campus, t.to_campus] <@ student_campus_scope(p_person) and p_person is distinct from t.entered_by
    and not exists (select 1 from student_guardians sg join guardians g on g.id = sg.guardian join people x on x.id = p_person
                     where sg.student = t.student and sg.active and (g.auth_user_id = x.auth_user_id or lower(g.email) = lower(x.email)))
$$;
create function _tell_transfer(t transfer_requests) returns void
language sql security definer set search_path = public as $$
  select notify(p.id, 'student.transfer_waiting', jsonb_build_object('campus', (select name from records where id = t.to_campus)), null)
    from (select distinct a.person_id id from role_assignments a where a.department_id = 'student_services' and assignment_active(a)) p where _transfer_decider(p.id, t)
$$;
-- To the adult who asked, with no name and no campus in it: anyone may open that mailbox
create function _mail_transfer(t transfer_requests) returns void
language sql security definer set search_path = public as $$
  select _queue_email('family:transfer', null, g.email, g.full_name, 'Your request has an answer', E'The district answered the campus transfer request you sent. Sign in to the family portal to read it.', _portal_link('family', null), 'Open the family portal')
    from guardians g where g.id = t.guardian and coalesce(g.email, '') <> '' and g.auth_user_id is not null
$$;

create function _ask_transfer(p_student uuid, p_campus uuid, p_year uuid, p_reason text, p_guardian uuid, p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e enrollments; y school_years; t transfer_requests;
begin
  select * into e from enrollments where student = p_student and exited_on is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'This student has no open enrollment. Contact the campus office.'); end if;
  if not exists (select 1 from org_units where kind = 'campus' and location = p_campus) or p_campus = e.campus then return jsonb_build_object('allowed', false, 'reason', 'Choose another campus.'); end if;
  select * into y from school_years where id = coalesce(p_year, current_school_year());
  if not found or y.ends_on < current_date or y.status = 'Closed' then return jsonb_build_object('allowed', false, 'reason', 'Choose this school year or a coming one.'); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why you are asking. Only the people who decide read it.'); end if;
  insert into transfer_requests (student, year, from_campus, to_campus, grade, guardian, entered_by, reason_enc)
    values (p_student, y.id, e.campus, p_campus, e.grade, p_guardian, p_person, sis_encrypt(left(trim(p_reason), 4000))) returning * into t;
  perform write_audit('sis.transfer.ask', 'Allowed', t.id::text);
  perform _tell_transfer(t);
  return jsonb_build_object('allowed', true, 'id', t.id, 'status', t.status);
exception when unique_violation then
  return jsonb_build_object('allowed', false, 'reason', 'A new request can''t be started for this student right now. Contact the campus office.');
end $$;

-- ------------------------------------------------------------------ the family's side
create function my_transfers() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'open', _transfer_open(), 'rules', case when _transfer_open() then _setting('transfer_rules_text') #>> '{}' end,
    'years', (select coalesce(jsonb_agg(jsonb_build_object('id', y.id, 'name', y.name) order by y.starts_on), '[]') from school_years y where y.status <> 'Closed' and y.ends_on >= current_date),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus' and u.location is not null),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.first_name, 'campus', s.campus) order by s.first_name), '[]')
       from students s join student_guardians sg on sg.student = s.id and sg.guardian = g.id and sg.active and sg.identity_verified where s.status = 'enrolled' and _transfer_adult(s.id, g.id) is null),
    -- Only what this adult asked. Another adult's request is never shown: it could say where a child is going
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'student', s.first_name, 'to', (select name from records where id = t.to_campus), 'year', (select name from school_years where id = t.year),
         'asked_at', t.asked_at, 'status', t.status, 'decision', t.decision, 'starts_on', t.starts_on, 'answer_by', t.answer_by) order by t.asked_at desc), '[]')
       from transfer_requests t join students s on s.id = t.student where t.guardian = g.id and (t.status not in ('Withdrawn', 'Declined') or t.asked_at > now() - interval '1 year')))
    from guardians g where g.id = current_guardian_id()
$$;
create function ask_transfer(p_student uuid, p_campus uuid, p_year uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_guardian_id(); why text := _transfer_adult(p_student, me);
begin
  if why is not null then perform write_audit('sis.transfer.ask', 'Denied', coalesce(me::text, 'no guardian')); return jsonb_build_object('allowed', false, 'reason', why); end if;
  if not _transfer_open() then return jsonb_build_object('allowed', false, 'reason', 'The district isn''t taking transfer requests online right now. Contact the campus office.'); end if;
  return _ask_transfer(p_student, p_campus, p_year, p_reason, me, null);
end $$;

create function _finish_transfer(p_id uuid) returns text
language plpgsql security definer set search_path = public as $$
declare t transfer_requests; why text;
begin
  select * into t from transfer_requests where id = p_id for update;
  if t.status <> 'Accepted' or t.starts_on > _access_today() then return t.status; end if;
  why := _move_student(t.student, t.to_campus, t.starts_on);
  update transfer_requests set status = case when why is null then 'Moved' else 'Stopped' end, moved_at = case when why is null then now() end where id = p_id returning * into t;
  perform write_audit('sis.transfer', case when why is null then 'Allowed' else 'Denied' end, concat_ws('; ', p_id::text, why));
  return t.status;
end $$;
-- The family's yes or no. An adult answers in the portal; the office records an answer given on paper, and says how.
create function answer_transfer(p_id uuid, p_accept boolean, p_how text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t transfer_requests; me uuid := current_person_id(); g uuid := current_guardian_id(); st text; why text;
begin
  select * into t from transfer_requests where id = p_id for update;
  if t.id is null or not (t.guardian is not distinct from g and g is not null or me is not null and _sis_campus_ok(t.from_campus, 'sis.enroll.manage')) then
    return refuse('sis.transfer.answer', 'That request isn''t yours to answer.', p_id::text); end if;
  if t.status <> 'Offered' then return jsonb_build_object('allowed', false, 'reason', 'There is no offer waiting for an answer.'); end if;
  if t.guardian is not distinct from g and g is not null then
    why := _transfer_adult(t.student, g);
    if why is not null then return refuse('sis.transfer.answer', why, p_id::text); end if;
  elsif coalesce(trim(p_how), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say how the family answered, such as a signed form and its date.'); end if;
  if t.answer_by < _access_today() then update transfer_requests set status = 'Expired' where id = p_id; return jsonb_build_object('allowed', false, 'reason', 'The day to answer has passed. Contact the campus office.'); end if;
  update transfer_requests set status = case when p_accept then 'Accepted' else 'Declined' end, answered_at = now(), answered_how = left(coalesce(nullif(trim(p_how), ''), 'In the family portal'), 200) where id = p_id;
  perform write_audit('sis.transfer.answer', 'Allowed', format('%s %s', p_id, case when p_accept then 'yes' else 'no' end));
  st := case when p_accept then _finish_transfer(p_id) else 'Declined' end;
  if t.decided_by is not null then perform notify(t.decided_by, 'student.transfer_answered', jsonb_build_object('campus', (select name from records where id = t.to_campus), 'answer', case when p_accept then 'accepted' else 'turned down' end), null); end if;
  return jsonb_build_object('allowed', true, 'status', st, 'starts_on', t.starts_on);
end $$;
create function withdraw_transfer(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t transfer_requests;
begin
  select * into t from transfer_requests where id = p_id for update;
  if t.id is null or not (t.guardian = current_guardian_id() or current_person_id() is not null and _sis_campus_ok(t.from_campus, 'sis.enroll.manage')) is true then
    return refuse('sis.transfer.withdraw', 'That request isn''t yours to take back.', p_id::text); end if;
  if t.status not in ('Asked', 'Offered', 'Accepted') then return jsonb_build_object('allowed', false, 'reason', 'That request is finished.'); end if;
  update transfer_requests set status = 'Withdrawn', answered_at = now() where id = p_id;
  perform write_audit('sis.transfer.withdraw', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true, 'status', 'Withdrawn');
end $$;

-- ------------------------------------------------------------------ the office's side
create function enter_transfer(p_student uuid, p_campus uuid, p_year uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _student_staff(p_student, 'sis.enroll.manage') then return refuse('sis.transfer.ask', 'Entering a request for that student isn''t part of your role.', p_student::text); end if;
  return _ask_transfer(p_student, p_campus, p_year, p_reason, (select guardian from student_guardians where student = p_student and is_primary and active and identity_verified), current_person_id());
end $$;
create function save_transfer_seats(p_campus uuid, p_year uuid, p_grade text, p_seats int) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _sis_campus_ok(p_campus, 'sis.enroll.manage') then return refuse('sis.transfer.seats', 'Setting seats at that campus isn''t part of your role.', p_campus::text); end if;
  if coalesce(trim(p_grade), '') = '' or coalesce(p_seats, -1) not between 0 and 5000 or not exists (select 1 from school_years where id = p_year) then
    return jsonb_build_object('allowed', false, 'reason', 'Enter the school year, the grade and how many seats are open to transfers.'); end if;
  insert into transfer_seats (campus, year, grade, seats, set_by) values (p_campus, p_year, trim(p_grade), p_seats, current_person_id())
    on conflict (org_id, campus, year, grade) do update set seats = excluded.seats, set_by = excluded.set_by, set_at = now();
  perform write_audit('sis.transfer.seats', 'Allowed', format('%s grade %s: %s', p_campus, trim(p_grade), p_seats));
  return jsonb_build_object('allowed', true);
end $$;
-- Seats a campus entered, and the places already promised or taken
create function _transfer_seats(p_campus uuid, p_year uuid, p_grade text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('seats', s.n, 'taken', t.n, 'left', s.n - t.n)
    from (select (select seats from transfer_seats where campus = p_campus and year = p_year and grade = p_grade) n) s,
         (select count(*)::int n from transfer_requests where to_campus = p_campus and year = p_year and grade is not distinct from p_grade and status in ('Offered', 'Accepted', 'Moved')) t
$$;
create function transfers_overview() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[] := student_campus_scope(me);
begin
  if me is null or not has_capability(me, 'campus.students.view') then return jsonb_build_object('allowed', false, 'reason', 'Transfers are for the campus office and Student Services.'); end if;
  return jsonb_build_object('allowed', true, 'can_manage', has_capability(me, 'sis.enroll.manage'), 'open', _transfer_open(),
    'rules_written', coalesce(trim(_setting('transfer_rules_text') #>> '{}'), '') <> '', 'years', (select coalesce(jsonb_agg(jsonb_build_object('id', y.id, 'name', y.name, 'current', y.status = 'Current') order by y.starts_on), '[]') from school_years y where y.status <> 'Closed'),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name, 'mine', u.location = any (scope)) order by u.name), '[]') from org_units u where u.kind = 'campus' and u.location is not null),
    'seats', (select coalesce(jsonb_agg(jsonb_build_object('campus', q.campus, 'campus_name', (select name from records where id = q.campus), 'year', q.year, 'year_name', (select name from school_years where id = q.year), 'grade', q.grade) || _transfer_seats(q.campus, q.year, q.grade) order by (select name from records where id = q.campus), q.grade), '[]')
                from (select * from transfer_seats where campus = any (scope) limit 500) q),
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'student', s.first_name || ' ' || s.last_name, 'grade', t.grade, 'from', (select name from records where id = t.from_campus), 'to', (select name from records where id = t.to_campus),
                'year', (select name from school_years where id = t.year), 'asked_at', t.asked_at, 'by_family', t.entered_by is null, 'status', t.status, 'starts_on', t.starts_on, 'answer_by', t.answer_by,
                'room', _transfer_seats(t.to_campus, t.year, t.grade), 'can_decide', t.status = 'Asked' and _transfer_decider(me, t), 'can_answer', t.status = 'Offered' and _sis_campus_ok(t.from_campus, 'sis.enroll.manage'))
                order by t.status = 'Asked' desc, t.asked_at desc), '[]')
                from (select * from transfer_requests x where x.from_campus = any (scope) or x.to_campus = any (scope) order by x.status = 'Asked' desc, x.asked_at desc limit 200) t join students s on s.id = t.student),
    'students', case when has_capability(me, 'sis.enroll.manage') then (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'grade', s.grade) order by s.last_name, s.first_name), '[]')
                from students s where s.status = 'enrolled' and s.campus = any (scope)) else '[]' end);
end $$;
-- One request, with what the family wrote. It opens for the people who decide it, and the opening is logged.
create function transfer_detail(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t transfer_requests; me uuid := current_person_id(); p jsonb; reads boolean;
begin
  select * into t from transfer_requests where id = p_id;
  reads := t.id is not null and me is not null and has_capability(me, 'sis.enroll.manage') and (array[t.from_campus, t.to_campus] <@ student_campus_scope(me) or t.entered_by is not distinct from me);
  if reads is not true then
    perform write_audit('sis.transfer.open', 'Denied', p_id::text);
    return jsonb_build_object('allowed', false, 'reason', 'Reading a family''s reason is for whoever decides the request, such as Student Services.'); end if;
  p := case when t.guardian is not null then _parent_permissions(t.student, t.guardian) end;
  return jsonb_build_object('allowed', true, 'id', t.id, 'status', t.status, 'student', (select first_name || ' ' || last_name from students where id = t.student), 'grade', t.grade,
    'from', (select name from records where id = t.from_campus), 'to', (select name from records where id = t.to_campus), 'room', _transfer_seats(t.to_campus, t.year, t.grade), 'year', (select name from school_years where id = t.year),
    'asked_by', (select full_name from guardians where id = t.guardian), 'entered_by', (select full_name from people where id = t.entered_by), 'reason', sis_open(t.reason_enc, t.student, 'transfer_requests.reason_enc', 'sis.enroll.manage'),
    'office_note', sis_open(t.office_note_enc, t.student, 'transfer_requests.office_note_enc', 'sis.enroll.manage'),
    'check_orders', exists (select 1 from court_orders o where o.student = t.student and o.review_status <> 'superseded'), 'decision', t.decision, 'decided_by', (select full_name from people where id = t.decided_by), 'decided_at', t.decided_at,
    'starts_on', t.starts_on, 'answer_by', t.answer_by, 'answered_how', t.answered_how, 'can_decide', t.status = 'Asked' and _transfer_decider(me, t));
end $$;
select _mark_reading('transfer_detail(uuid)');
create function decide_transfer(p_id uuid, p_approve boolean, p_reason text, p_starts date default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t transfer_requests; me uuid := current_person_id(); y school_years; days int := coalesce((_setting('transfer_answer_days') #>> '{}')::int, 0);
begin
  select * into t from transfer_requests where id = p_id for update;
  if t.id is null or me is null or not _transfer_decider(me, t) then
    return refuse('sis.transfer.decide', 'A transfer is decided by someone who covers both campuses, such as Student Services, and who neither entered the request nor is one of the student''s adults.', p_id::text); end if;
  if t.status <> 'Asked' then return jsonb_build_object('allowed', false, 'reason', 'That request was decided already.'); end if;
  if coalesce(trim(p_reason), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give the reason. The family reads it.'); end if;
  if p_approve then
    select * into y from school_years where id = t.year;
    if p_starts is null or p_starts < _access_today() or p_starts not between y.starts_on and y.ends_on then
      return jsonb_build_object('allowed', false, 'reason', format('Give the first day at the new campus, today or later, inside %s.', y.name)); end if;
  end if;
  update transfer_requests set status = case when p_approve then 'Offered' else 'Not approved' end, decided_by = me, decided_at = now(), decision = left(trim(p_reason), 1000),
    office_note_enc = sis_encrypt(nullif(left(trim(p_note), 2000), '')), starts_on = case when p_approve then p_starts end, answer_by = case when p_approve and days > 0 then least(_access_today() + days, p_starts) end where id = p_id returning * into t;
  perform write_audit('sis.transfer.decide', 'Allowed', format('%s %s', p_id, t.status));
  perform _mail_transfer(t);
  return jsonb_build_object('allowed', true, 'status', t.status, 'room', _transfer_seats(t.to_campus, t.year, t.grade));
end $$;
create function transfer_sweep() returns int
language plpgsql security definer set search_path = public as $$
declare r record; n int := 0;
begin
  update transfer_requests set status = 'Expired' where status = 'Offered' and answer_by < _access_today();
  for r in select id from transfer_requests where status = 'Accepted' and starts_on <= _access_today() loop perform _finish_transfer(r.id); n := n + 1; end loop;
  return n;
end $$;
do $$ begin
  perform pg_temp.swap('sweep_all_organizations()', $x$'absences', absence_notice_sweep(),$x$, $x$'absences', absence_notice_sweep(), 'transfers', transfer_sweep(),$x$);
end $$;

-- ================================================================== athletics
create table athletic_teams (
  id uuid primary key default gen_random_uuid(), campus uuid not null references records(id), year uuid not null references school_years(id),
  sport text not null check (trim(sport) <> ''), name text not null check (trim(name) <> ''), status text not null default 'Active' check (status in ('Active', 'Closed')),
  created_by uuid references people(id), created_at timestamptz not null default now()
);
create table athletic_coaches (team uuid not null references athletic_teams(id) on delete cascade, person uuid not null references people(id), added_by uuid references people(id), primary key (team, person));
create table athletic_rosters (
  id uuid primary key default gen_random_uuid(), team uuid not null references athletic_teams(id) on delete cascade, student uuid not null references students(id),
  joined_on date not null default current_date, left_on date, added_by uuid references people(id)
);
create table athletic_forms (key text not null, label text not null check (trim(label) <> ''), days int not null default 0 check (days between 0 and 3660), active boolean not null default true);
create table athletic_on_file (
  student uuid not null references students(id), item text not null, dated date not null, recorded_by uuid references people(id), recorded_at timestamptz not null default now()
);
comment on table athletic_on_file is 'That a physical or a form is on file, and its date. Nothing about what it says: there is no column for a finding, and none is to be added (0374).';
select _org_table('athletic_teams'), _org_table('athletic_coaches'), _org_table('athletic_rosters'), _org_table('athletic_forms'), _org_table('athletic_on_file');
select _legal_hold_guard_on('athletic_teams'), _legal_hold_guard_on('athletic_rosters'), _legal_hold_guard_on('athletic_on_file');
alter table athletic_forms add primary key (org_id, key);
alter table athletic_on_file add primary key (org_id, student, item);
create unique index athletic_teams_one on athletic_teams (org_id, campus, year, lower(name));
create unique index athletic_rosters_one on athletic_rosters (org_id, team, student);
create index on athletic_rosters (student);
revoke all on athletic_teams, athletic_coaches, athletic_rosters, athletic_forms, athletic_on_file from anon, authenticated;
insert into sis_fields (tbl, col, class, label, mask) values
  ('athletic_on_file', 'item', 'restricted', 'Physical or form on file', 'hidden'), ('athletic_on_file', 'dated', 'restricted', 'Date of the physical or form', 'hidden');

-- Grades, as yes or no: every course on the last closed report card at or over the district's passing grade
create function _grades_check(p_student uuid) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select case when bool_and(x.grade >= coalesce((_setting('sis_passing_grade') #>> '{}')::numeric, 70)) then 'Yes' else 'No' end
    from posted_grades x where x.student = p_student and x.grade is not null and x.period = (select g.id from grading_periods g join posted_grades q on q.period = g.id and q.student = p_student where g.status = 'Closed' order by g.ends_on desc limit 1)), 'Not known')
$$;
create function _athletic_items(p_student uuid, p_dates boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('item', i.key, 'label', i.label, 'state', case when f.dated is null then 'Missing' when i.days > 0 and f.dated + i.days < current_date then 'Expired' else 'On file' end,
      'dated', case when p_dates then f.dated end, 'ends', case when p_dates and i.days > 0 then f.dated + i.days end)) order by i.o, i.label)
    from (select 'physical' key, 'Physical' label, coalesce((_setting('athletics_physical_days') #>> '{}')::int, 0) days, 0 o union all select key, label, days, 1 from athletic_forms where active) i
    left join athletic_on_file f on f.student = p_student and f.item = i.key
$$;
create function _athletic_row(r athletic_rosters, p_dates boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', r.id, 'student', s.id, 'name', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'items', i.items, 'grades', g.ok,
      'ready', g.ok = 'Yes' and not exists (select 1 from jsonb_array_elements(i.items) x where x ->> 'state' <> 'On file'))
    from students s, lateral (select _athletic_items(s.id, p_dates) items) i, lateral (select _grades_check(s.id) ok) g where s.id = r.student
$$;
create function _athletic_team_ok(t athletic_teams, p_manage boolean) returns boolean
language sql stable security definer set search_path = public as $$
  select _sis_campus_ok(t.campus, 'sis.athletics.manage') or (not p_manage and has_capability(current_person_id(), 'sis.athletics.view')
     and exists (select 1 from athletic_coaches c where c.team = t.id and c.person = current_person_id()))
$$;
create function athletics_overview() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); mng boolean := has_capability(me, 'sis.athletics.manage'); scope uuid[] := student_campus_scope(me);
begin
  if me is null or not (mng or has_capability(me, 'sis.athletics.view')) then return jsonb_build_object('allowed', false, 'reason', 'Teams are for coaches, campus leaders and the people who keep physicals.'); end if;
  return jsonb_build_object('allowed', true, 'can_manage', mng and coalesce(array_length(scope, 1), 0) > 0, 'physical_days', coalesce((_setting('athletics_physical_days') #>> '{}')::int, 0),
    'forms', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'label', label, 'days', days, 'active', active) order by label), '[]') from athletic_forms),
    'years', (select coalesce(jsonb_agg(jsonb_build_object('id', y.id, 'name', y.name, 'current', y.status = 'Current') order by y.starts_on), '[]') from school_years y where y.status <> 'Closed'),
    'campuses', case when mng then (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus' and u.location = any (scope)) else '[]' end,
    'teams', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'sport', t.sport, 'campus', (select name from records where id = t.campus), 'campus_id', t.campus, 'year', (select name from school_years where id = t.year), 'year_id', t.year, 'status', t.status,
         'coaches', (select coalesce(jsonb_agg(p.full_name order by p.full_name), '[]') from athletic_coaches c join people p on p.id = c.person where c.team = t.id),
         'players', (select count(*) from athletic_rosters r where r.team = t.id and r.left_on is null),
         'ready', (select count(*) from athletic_rosters r where r.team = t.id and r.left_on is null and (_athletic_row(r, false) ->> 'ready')::boolean)) order by t.status, t.sport, t.name), '[]')
       from athletic_teams t where _athletic_team_ok(t, false)));
end $$;
create function athletic_team(p_team uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t athletic_teams; mng boolean;
begin
  select * into t from athletic_teams where id = p_team;
  if t.id is null or not _athletic_team_ok(t, false) then return refuse('sis.athletics.open', 'That team isn''t yours to open.', p_team::text); end if;
  mng := _athletic_team_ok(t, true);
  -- Dates of physicals show to whoever records them, and that opening is written down
  if mng then perform write_audit('sis.athletics.open', 'Allowed', format('team %s with dates', p_team)); end if;
  return jsonb_build_object('allowed', true, 'id', t.id, 'name', t.name, 'sport', t.sport, 'status', t.status, 'can_manage', mng, 'campus', (select name from records where id = t.campus), 'year', (select name from school_years where id = t.year),
    'physical_days', coalesce((_setting('athletics_physical_days') #>> '{}')::int, 0),
    'coaches', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name), '[]') from athletic_coaches c join people p on p.id = c.person where c.team = t.id),
    'roster', (select coalesce(jsonb_agg(_athletic_row(r, mng) order by s.last_name, s.first_name), '[]') from athletic_rosters r join students s on s.id = r.student where r.team = t.id and r.left_on is null),
    'staff', case when mng then (select coalesce(jsonb_agg(distinct jsonb_build_object('id', p.id, 'name', p.full_name)), '[]') from people p join role_assignments a on a.person_id = p.id and assignment_active(a) join org_units u on u.id = a.department_id and u.location = t.campus where p.active) else '[]' end,
    'students', case when mng then (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'grade', s.grade) order by s.last_name, s.first_name), '[]') from students s where s.status = 'enrolled' and s.campus = t.campus
        and not exists (select 1 from athletic_rosters r where r.team = t.id and r.student = s.id and r.left_on is null)) else '[]' end);
end $$;
select _mark_reading('athletic_team(uuid)');

create function save_athletic_team(p_id uuid, p_campus uuid, p_year uuid, p_sport text, p_name text, p_status text default 'Active') returns jsonb
language plpgsql security definer set search_path = public as $$
declare t athletic_teams; id_ uuid := p_id;
begin
  if p_id is not null then select * into t from athletic_teams where id = p_id; end if;
  if (p_id is not null and (t.id is null or not _athletic_team_ok(t, true))) or not _sis_campus_ok(p_campus, 'sis.athletics.manage') then return refuse('sis.athletics.team', 'Setting up teams at that campus isn''t part of your role.', p_campus::text); end if;
  if coalesce(trim(p_sport), '') = '' or coalesce(trim(p_name), '') = '' or not exists (select 1 from school_years where id = p_year) or coalesce(p_status, 'Active') not in ('Active', 'Closed') then
    return jsonb_build_object('allowed', false, 'reason', 'A team needs a campus, a school year, a sport and a name.'); end if;
  if exists (select 1 from athletic_teams x where x.campus = p_campus and x.year = p_year and lower(x.name) = lower(trim(p_name)) and x.id is distinct from p_id) then return jsonb_build_object('allowed', false, 'reason', 'That campus has a team with that name this year.'); end if;
  if p_id is null then insert into athletic_teams (campus, year, sport, name, created_by) values (p_campus, p_year, left(trim(p_sport), 60), left(trim(p_name), 120), current_person_id()) returning id into id_;
  else update athletic_teams set year = p_year, sport = left(trim(p_sport), 60), name = left(trim(p_name), 120), status = coalesce(p_status, status) where id = p_id; end if;
  perform write_audit('sis.athletics.team', 'Allowed', id_::text);
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
-- A coach is staff at the campus. Adding one opens this screen to them, for their own teams only; taking the last team away closes it.
create function set_team_coach(p_team uuid, p_person uuid, p_on boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t athletic_teams;
begin
  select * into t from athletic_teams where id = p_team;
  if t.id is null or not _athletic_team_ok(t, true) then return refuse('sis.athletics.coach', 'Naming coaches for that team isn''t part of your role.', p_team::text); end if;
  if p_on then
    if not exists (select 1 from people p join role_assignments a on a.person_id = p.id and assignment_active(a) join org_units u on u.id = a.department_id and u.location = t.campus where p.id = p_person and p.active) then
      return jsonb_build_object('allowed', false, 'reason', 'A coach has a role at the team''s campus. Add that first.'); end if;
    insert into athletic_coaches (team, person, added_by) values (p_team, p_person, current_person_id()) on conflict do nothing;
    if not has_capability(p_person, 'sis.athletics.view') then
      insert into person_capabilities (person_id, capability, effect, reason, granted_by) values (p_person, 'sis.athletics.view', 'grant', 'Coaches a team', current_person_id()) on conflict (org_id, person_id, capability) do nothing;
    end if;
  else
    delete from athletic_coaches where team = p_team and person = p_person;
    if not exists (select 1 from athletic_coaches where person = p_person) then delete from person_capabilities where person_id = p_person and capability = 'sis.athletics.view' and reason = 'Coaches a team'; end if;
  end if;
  perform write_audit('sis.athletics.coach', 'Allowed', format('%s %s %s', p_team, p_person, case when p_on then 'added' else 'removed' end));
  return jsonb_build_object('allowed', true);
end $$;
create function set_team_player(p_team uuid, p_student uuid, p_on boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t athletic_teams;
begin
  select * into t from athletic_teams where id = p_team;
  if t.id is null or not _athletic_team_ok(t, true) then return refuse('sis.athletics.roster', 'Changing that roster isn''t part of your role.', p_team::text); end if;
  if p_on then
    if t.status <> 'Active' or not exists (select 1 from students where id = p_student and campus = t.campus and status = 'enrolled') then return jsonb_build_object('allowed', false, 'reason', 'Choose a student enrolled at the team''s campus, and an active team.'); end if;
    insert into athletic_rosters (team, student, added_by) values (p_team, p_student, current_person_id()) on conflict (org_id, team, student) do update set left_on = null, added_by = excluded.added_by;
  else update athletic_rosters set left_on = current_date where team = p_team and student = p_student and left_on is null; end if;
  perform write_audit('sis.athletics.roster', 'Allowed', format('%s %s %s', p_team, p_student, case when p_on then 'added' else 'left' end));
  return jsonb_build_object('allowed', true);
end $$;
create function save_athletic_form(p_key text, p_label text, p_days int default 0, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k text := lower(regexp_replace(trim(coalesce(nullif(p_key, ''), p_label, '')), '[^a-zA-Z0-9]+', '_', 'g'));
begin
  -- One list for the district, so it belongs to whoever covers every campus
  if not has_capability(current_person_id(), 'sis.athletics.manage') or exists (select 1 from org_units u where u.kind = 'campus' and u.location is not null and not u.location = any (student_campus_scope(current_person_id()))) then
    return refuse('sis.athletics.form', 'The list of forms is the same for every campus, so Student Services keeps it.', k); end if;
  if coalesce(trim(p_label), '') = '' or k in ('', 'physical') or coalesce(p_days, 0) not between 0 and 3660 then return jsonb_build_object('allowed', false, 'reason', 'Name the form, and say how many days it counts for. 0 means it does not run out.'); end if;
  insert into athletic_forms (key, label, days, active) values (k, left(trim(p_label), 120), coalesce(p_days, 0), coalesce(p_active, true)) on conflict (org_id, key) do update set label = excluded.label, days = excluded.days, active = excluded.active;
  perform write_audit('sis.athletics.form', 'Allowed', k);
  return jsonb_build_object('allowed', true, 'key', k);
end $$;
create function record_athletic_item(p_student uuid, p_item text, p_dated date) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _student_staff(p_student, 'sis.athletics.manage') then return refuse('sis.athletics.record', 'Recording physicals and forms isn''t part of your role.', p_student::text); end if;
  if p_item <> 'physical' and not exists (select 1 from athletic_forms where key = p_item and active) then return jsonb_build_object('allowed', false, 'reason', 'That isn''t on the district''s list.'); end if;
  if p_dated > current_date then return jsonb_build_object('allowed', false, 'reason', 'The date can''t be in the future.'); end if;
  if p_dated is null then delete from athletic_on_file where student = p_student and item = p_item;
  else insert into athletic_on_file (student, item, dated, recorded_by) values (p_student, p_item, p_dated, current_person_id()) on conflict (org_id, student, item) do update set dated = excluded.dated, recorded_by = excluded.recorded_by, recorded_at = now(); end if;
  perform write_audit('sis.athletics.record', 'Allowed', format('%s %s %s', p_student, p_item, case when p_dated is null then 'not on file' else 'on file' end));
  return jsonb_build_object('allowed', true);
exception when others then
  if sqlerrm like '%legal_hold%' then return jsonb_build_object('allowed', false, 'reason', 'A legal hold keeps this record.'); end if;
  raise;
end $$;

-- A district that signs up beside the demo starts with none of the demo's answers (0352)
do $$ begin
  perform pg_temp.swap('_settings_start_unanswered()', $x$('vendor_compliance_required', '[]')$x$, $x$('vendor_compliance_required', '[]'),
    ('transfer_requests_open', 'false'), ('transfer_rules_text', '""'), ('athletics_physical_days', '0')$x$);
end $$;

-- ================================================================== menus, sheets and grants
insert into app_menu_screens (stack, screen, needs) values
  ('student_records', 'Transfers', array['cap:campus.students.view']::text[]),
  ('student_records', 'Athletics', array['cap:sis.athletics.view']::text[]);
insert into app_stack_settings (stack, category) values ('student_records', 'Athletics') on conflict do nothing;
select _register_app_screen('student_records', 'Transfers', 'Student Records', 'Transfers', 'arrow.left.arrow.right', '_app_menu_may(text,text)', 35);
select _register_app_screen('student_records', 'Athletics', 'Student Records', 'Athletics', 'figure.run', '_app_menu_may(text,text)', 85);
do $$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$    when 'meter_readings' then return _load_reading(r);$x$, $x$    when 'meter_readings' then return _load_reading(r);
    when 'transfer_seats' then
      perform _ok(save_transfer_seats((select id from records where kind = 'location' and key = _cell(r,'location_key')), (select id from school_years where name = _cell(r,'school_year')), _cell(r,'grade'), _cell(r,'seats')::int));
      return format('Seats for %s, grade %s', _cell(r,'location_key'), _cell(r,'grade'));$x$);
end $$;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('transfer_seats', 'Seats open to transfers', 'How many seats each campus opens to students asking to move from another campus, by school year and grade. A row already on file is replaced. Staff see what is left when they decide a request.', 'Student Records (campus office and above)', '[{"name": "location_key", "required": true, "type": "location key", "help": "The campus.", "example": "RBE"}, {"name": "school_year", "required": true, "type": "text", "help": "Written as it is under Enrollment.", "example": "2027-28"}, {"name": "grade", "required": true, "type": "text", "help": "", "example": "3"}, {"name": "seats", "required": true, "type": "number", "help": "0 means none.", "example": "6"}]'::jsonb, 62)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('student_records', 'transfer_seats') on conflict do nothing;

revoke all on function _move_student(uuid, uuid, date), _leave_teams(uuid, uuid), learning_on_moved(bigint), _transfer_open(), _transfer_adult(uuid, uuid), _transfer_decider(uuid, transfer_requests), _tell_transfer(transfer_requests), _mail_transfer(transfer_requests), _ask_transfer(uuid, uuid, uuid, text, uuid, uuid), _finish_transfer(uuid), _transfer_seats(uuid, uuid, text), transfer_sweep(), _grades_check(uuid), _athletic_items(uuid, boolean), _athletic_row(athletic_rosters, boolean), _athletic_team_ok(athletic_teams, boolean) from public, anon, authenticated;
revoke all on function my_transfers(), ask_transfer(uuid, uuid, uuid, text), answer_transfer(uuid, boolean, text), withdraw_transfer(uuid), enter_transfer(uuid, uuid, uuid, text), save_transfer_seats(uuid, uuid, text, int), transfers_overview(), transfer_detail(uuid), decide_transfer(uuid, boolean, text, date, text), athletics_overview(), athletic_team(uuid), save_athletic_team(uuid, uuid, uuid, text, text, text), set_team_coach(uuid, uuid, boolean), set_team_player(uuid, uuid, boolean), save_athletic_form(text, text, int, boolean), record_athletic_item(uuid, text, date) from public, anon;
grant execute on function my_transfers(), ask_transfer(uuid, uuid, uuid, text), answer_transfer(uuid, boolean, text), withdraw_transfer(uuid), enter_transfer(uuid, uuid, uuid, text), save_transfer_seats(uuid, uuid, text, int), transfers_overview(), transfer_detail(uuid), decide_transfer(uuid, boolean, text, date, text), athletics_overview(), athletic_team(uuid), save_athletic_team(uuid, uuid, uuid, text, text, text), set_team_coach(uuid, uuid, boolean), set_team_player(uuid, uuid, boolean), save_athletic_form(text, text, int, boolean), record_athletic_item(uuid, text, date) to authenticated;

select _hand_functions_to_app();
