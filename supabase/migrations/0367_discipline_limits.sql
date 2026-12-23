-- 0367: limits on removing a student from class, what must exist first, and reminders
-- (docs/work-orders/2026-12-23-attendance-and-discipline.md). Student Records Stack, module `student`. Uses student_limits (0366).
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - a 60-day out-of-school suspension of a kindergarten student was accepted with no question;
--   - nothing asked whether the conference or the paperwork had happened before a removal;
--   - no date was kept for a conference, a parent's notice or a review.
--
-- What is built: a district enters the longest removal, the grades where one is limited, the paperwork that comes first
-- and the reminders, each with where it was read, and a second person confirms it (counsel's answer first, when it is
-- law). A confirmed limit is checked when an action is decided: past it, the action is refused with the reason, or waits
-- for the office the limit names. Whoever asks never answers.
--
-- The law: Tex. Educ. Code ch. 37. The official site could not be opened from this build on 2026-12-23, so NO limit,
-- grade or date is written here: UNVERIFIED — LEGAL REVIEW REQUIRED. Until a limit is confirmed, a removal longer than
-- the district's own watch number waits for Student Services. That is a district choice with a switch, and not the law.
-- Not here: hearings and appeals, alternative placements and expulsion, and the rules for a student with a disability.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'discipline limits: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into capabilities (key, app_id, area, label, description, sensitive, sort, record_class) values
  ('sis.discipline.approve', 'student_records', 'Discipline', 'Decide a removal past a limit',
   'Answer when a campus asks for a removal that a limit sends to Student Services. Never one you asked for or filed.', true, 72, 'student')
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability) values ('Director', 'sis.discipline.approve') on conflict do nothing;
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('sis_discipline_long_removal_check', 'true',
   'A district choice, not a rule of law. While no longest removal is confirmed for an action, one for more days than the watch list number waits for Student Services.',
   'Discipline', 'A long removal waits for Student Services when no limit is confirmed', 'boolean', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create table discipline_requests (
  id          uuid primary key default gen_random_uuid(),
  incident    uuid not null references discipline_incidents(id), student uuid not null references students(id),
  action_code text not null, starts_on date not null, days numeric(5, 1) not null default 0, notes_enc bytea,
  why         text not null, office text not null check (office in ('Principal', 'Student Services')),
  asked_by    uuid not null references people(id), asked_at timestamptz not null default now(),
  status      text not null default 'Waiting' check (status in ('Waiting', 'Approved', 'Refused', 'Withdrawn')),
  decided_by  uuid references people(id), decided_at timestamptz, answer_enc bytea,
  check (status not in ('Approved', 'Refused') or (decided_by is not null and decided_by <> asked_by))
);
create table discipline_papers (
  id       uuid primary key default gen_random_uuid(),
  request  uuid references discipline_requests(id), action uuid references discipline_actions(id),
  limit_id uuid not null references student_limits(id), dated date not null, kept_at text not null,
  added_by uuid references people(id), added_at timestamptz not null default now(),
  check (request is not null or action is not null)
);
create table discipline_due (
  id       uuid primary key default gen_random_uuid(),
  action   uuid not null references discipline_actions(id), limit_id uuid not null references student_limits(id),
  counted_from date not null,
  due_on   date,                                     -- blank while the school calendar doesn't reach it: _due_day counts again
  done_on  date, done_by uuid references people(id), note_enc bytea, created_at timestamptz not null default now()
);
alter table discipline_actions add column approved_by uuid references people(id);
comment on column discipline_actions.approved_by is 'Who said yes when a limit sent this removal to an office (0367).';
do $$ declare t text; begin
  foreach t in array array['discipline_requests', 'discipline_papers', 'discipline_due'] loop
    perform _org_table(t::regclass); perform _legal_hold_guard_on(t::regclass);
    execute format('revoke all on %I from anon, authenticated', t);
  end loop;
end $$;
create unique index discipline_requests_waiting on discipline_requests (org_id, incident, student, action_code) where status = 'Waiting';
create index on discipline_requests (student); create index on discipline_papers (action); create index on discipline_papers (request);
create index on discipline_due (action); create index discipline_due_open on discipline_due (org_id, due_on) where done_on is null;
insert into sis_fields (tbl, col, class, label, mask) values
  ('discipline_requests', 'notes_enc', 'high', 'Notes with a removal that waits', 'hidden'), ('discipline_requests', 'why', 'high', 'Why a removal waits', 'hidden'),
  ('discipline_requests', 'answer_enc', 'high', 'What the office answered', 'hidden'), ('discipline_due', 'note_enc', 'high', 'What came of a discipline reminder', 'hidden');
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('student.discipline_decided', 'student', 'A removal you asked for was decided', false, '{inapp}', 'A removal you asked for was {answer}', 'Open Discipline to read the answer.', '#/student_records/discipline')
on conflict (topic) do nothing;
do $$ begin
  perform pg_temp.swap('_sis_encrypted_columns()', $x$('discipline_incidents', 'narrative_enc'),$x$,
    $x$('discipline_requests', 'notes_enc'), ('discipline_requests', 'answer_enc'), ('discipline_due', 'note_enc'), ('discipline_incidents', 'narrative_enc'),$x$);
end $$;

-- ================================================================== the check
create function _limit_fits(l student_limits, c discipline_codes, p_grade text) returns boolean language sql immutable set search_path = public as $$
  select l.area = 'discipline' and l.status = 'Confirmed' and (c.code = any (l.actions) or (l.actions = '{}' and c.removal))
     and (l.grades = '{}' or lower(trim(p_grade)) in (select lower(g) from unnest(l.grades) g))
$$;
create function _limit_says(l student_limits) returns text language sql stable security definer set search_path = public as $$
  select format('%s. %s, read %s.', _limit_words(l), l.basis, to_char(l.read_on, 'FMMonth FMDD, YYYY'))
$$;
-- What stands between this student and this action: reasons to refuse, an office that decides, papers that must exist.
create function _discipline_check(i discipline_incidents, p_student uuid, c discipline_codes, p_days numeric) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare l student_limits; g text; total numeric; refuse_ text[] := '{}'; ask text[] := '{}'; office_ text; papers jsonb := '[]'; bounded boolean := false; watch numeric;
begin
  select nullif(trim(grade), '') into g from students where id = p_student;
  if g is null and exists (select 1 from student_limits x where x.area = 'discipline' and x.status = 'Confirmed' and x.grades <> '{}' and (c.code = any (x.actions) or (x.actions = '{}' and c.removal))) then
    refuse_ := refuse_ || 'This student''s grade isn''t on file, and a limit depends on it. Enter the grade first.'::text; end if;
  for l in select x.* from student_limits x where _limit_fits(x, c, g) order by x.kind, x.days, x.label loop
    if l.kind = 'longest' then
      bounded := true;
      select coalesce(sum(a.days), 0) + coalesce(p_days, 0) into total from discipline_actions a join discipline_codes k on k.kind = 'action' and k.code = a.action_code
       where a.student = p_student and (k.code = any (l.actions) or (l.actions = '{}' and k.removal))
         and case l.per when 'incident' then a.incident = i.id else a.starts_on >= _year_start() end;
      continue when total <= l.days;
      if l.effect = 'refuse' then refuse_ := refuse_ || format('%s This would make %s days.', _limit_says(l), trim_scale(total)); continue; end if;
      ask := ask || format('%s This would make %s days.', _limit_says(l), trim_scale(total));
    elsif l.kind = 'grades' then
      continue when i.behavior_code = any (l.behaviors);
      if l.effect = 'refuse' then refuse_ := refuse_ || _limit_says(l); continue; end if;
      ask := ask || _limit_says(l);
    elsif l.kind = 'paper' then papers := papers || jsonb_build_object('id', l.id, 'label', l.label, 'basis', l.basis); continue;
    else continue; end if;
    -- when two limits name two offices, Student Services answers for both
    office_ := case when office_ = 'Student Services' then office_ else l.office end;
  end loop;
  if c.removal and not bounded and coalesce((_setting('sis_discipline_long_removal_check') #>> '{}')::boolean, true) then
    watch := coalesce((_setting('sis_discipline_removal_watch_days') #>> '{}')::numeric, 5);
    select coalesce(sum(a.days), 0) + coalesce(p_days, 0) into total from discipline_actions a join discipline_codes k on k.kind = 'action' and k.code = a.action_code and k.removal
     where a.student = p_student and a.incident = i.id;
    if total > watch then
      office_ := 'Student Services';
      ask := ask || format('No longest removal is confirmed for %s, and %s days is more than the district''s watch number, %s. The limit in Tex. Educ. Code ch. 37: UNVERIFIED — LEGAL REVIEW REQUIRED.', lower(c.label), trim_scale(total), trim_scale(watch));
    end if;
  end if;
  return jsonb_build_object('refuse', to_jsonb(refuse_), 'ask', to_jsonb(ask), 'office', office_, 'papers', papers);
end $$;

-- ================================================================== reminders
create function _days_after(p_from date, p_n int, p_kind text, p_campus uuid) returns date language sql stable security definer set search_path = public as $$
  select case when p_n = 0 then p_from when p_kind = 'calendar' then p_from + p_n else _add_school_days(p_from, p_n, p_campus) end
$$;
create function _removal_last_day(a discipline_actions) returns date language sql stable security definer set search_path = public as $$
  select _days_after(a.starts_on, greatest(ceil(a.days)::int - 1, 0), 'school', null)
$$;
create function _set_reminders(p_action uuid) returns void language plpgsql security definer set search_path = public as $$
declare a discipline_actions; c discipline_codes; l student_limits; g text; f date;
begin
  select * into a from discipline_actions where id = p_action;
  select * into c from discipline_codes where kind = 'action' and code = a.action_code;
  select grade into g from students where id = a.student;
  for l in select x.* from student_limits x where x.kind = 'due' and _limit_fits(x, c, g) loop
    f := case l.due_from when 'decided' then (a.decided_at at time zone _tz())::date when 'first day' then a.starts_on else _removal_last_day(a) end;
    insert into discipline_due (action, limit_id, counted_from, due_on) values (p_action, l.id, coalesce(f, a.starts_on), case when f is not null then _days_after(f, l.due_days, l.day_kind, null) end);
  end loop;
end $$;
-- A day the calendar didn't reach when the reminder was made is counted again each time it is read
create function _due_day(d discipline_due) returns date language sql stable security definer set search_path = public as $$
  select coalesce(d.due_on, (select _days_after(case when l.due_from = 'last day' and d.counted_from = a.starts_on then _removal_last_day(a) else d.counted_from end, l.due_days, l.day_kind, null)
    from student_limits l, discipline_actions a where l.id = d.limit_id and a.id = d.action))
$$;
create function _finish_reminder(p_due uuid, p_on date, p_note text) returns void language plpgsql security definer set search_path = public as $$
declare d discipline_due; l student_limits; a discipline_actions; n date;
begin
  update discipline_due set done_on = p_on, done_by = current_person_id(), note_enc = sis_encrypt(nullif(trim(p_note), '')) where id = p_due and done_on is null returning * into d;
  if d.id is null then return; end if;
  select * into l from student_limits where id = d.limit_id; select * into a from discipline_actions where id = d.action;
  if not l.repeats then return; end if;
  n := _days_after(p_on, l.due_days, l.day_kind, null);
  if coalesce(n <= _removal_last_day(a), true) then insert into discipline_due (action, limit_id, counted_from, due_on) values (a.id, l.id, p_on, n); end if;
end $$;

-- ================================================================== deciding
create function _add_discipline_action(p_incident uuid, p_student uuid, p_action text, p_starts date, p_days numeric, p_notes bytea, p_by uuid, p_approved uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare id_ uuid; rem boolean;
begin
  select removal into rem from discipline_codes where kind = 'action' and code = p_action;
  insert into discipline_actions (incident, student, action_code, starts_on, days, notes_enc, decided_by, approved_by) values (p_incident, p_student, p_action, p_starts, p_days, p_notes, p_by, p_approved) returning id into id_;
  perform _set_reminders(id_);
  perform _publish('student.discipline.action_assigned', jsonb_build_object('student', p_student, 'removal', rem, 'starts_on', p_starts, 'days', p_days), null);
  return id_;
end $$;

-- p_papers: [{limit, dated, kept_at}] for what the district's limits say must exist first
drop function assign_discipline_action(uuid, uuid, text, date, numeric, text);
create function assign_discipline_action(p_incident uuid, p_student uuid, p_action text, p_starts date, p_days numeric default 0, p_notes text default null, p_papers jsonb default '[]') returns jsonb
language plpgsql security definer set search_path = public as $$
declare i discipline_incidents; c discipline_codes; me uuid := current_person_id(); k jsonb; missing text; act uuid; req uuid; x jsonb; no text;
begin
  select * into i from discipline_incidents where id = p_incident for update;
  if not found or not _sis_campus_ok(i.campus, 'sis.discipline.manage') then return refuse('sis.discipline.action', 'Deciding discipline at that campus isn''t part of your role.', p_incident::text); end if;
  if i.reported_by = me then return refuse('sis.discipline.action', 'You filed this referral. Another administrator decides it.', p_incident::text); end if;
  if i.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'This incident is closed.'); end if;
  select * into c from discipline_codes where kind = 'action' and code = p_action;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Pick an action from the district''s list.'); end if;
  if not exists (select 1 from discipline_students where incident = p_incident and student = p_student and role = 'involved') then
    return jsonb_build_object('allowed', false, 'reason', 'An action is for a student involved in the incident.'); end if;
  if p_starts is null or coalesce(p_days, 0) < 0 or (c.removal and coalesce(p_days, 0) <= 0) then return jsonb_build_object('allowed', false, 'reason', 'Give the first day, and for a removal how many days.'); end if;
  if p_starts < (i.occurred_at at time zone _tz())::date then return jsonb_build_object('allowed', false, 'reason', 'The first day can''t be before the incident.'); end if;
  if p_days > 400 then return jsonb_build_object('allowed', false, 'reason', 'That is more days than a school year has. Check the number.'); end if;
  no := _no_sis_key(); if no is not null and nullif(trim(p_notes), '') is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;

  k := _discipline_check(i, p_student, c, p_days);
  if jsonb_array_length(k -> 'refuse') > 0 then
    return refuse('sis.discipline.action', (select string_agg(r, ' ') from jsonb_array_elements_text(k -> 'refuse') r), format('%s %s, %s days', p_incident, p_action, p_days)); end if;
  begin
    select string_agg(q ->> 'label', '; ') into missing from jsonb_array_elements(k -> 'papers') q
     where not exists (select 1 from jsonb_array_elements(case jsonb_typeof(p_papers) when 'array' then p_papers else '[]' end) y
                        where y ->> 'limit' = q ->> 'id' and (y ->> 'dated')::date <= _access_today() and length(trim(coalesce(y ->> 'kept_at', ''))) >= 3);
  exception when others then return jsonb_build_object('allowed', false, 'reason', 'A date on the paperwork can''t be read. Check it.'); end;
  if missing is not null then
    return refuse('sis.discipline.action', format('This has to exist first: %s. Give the day it happened and where the paper is kept.', missing), format('%s %s', p_incident, p_action)) || jsonb_build_object('papers', k -> 'papers'); end if;

  if jsonb_array_length(k -> 'ask') > 0 then
    if exists (select 1 from discipline_requests where incident = p_incident and student = p_student and action_code = p_action and status = 'Waiting') then
      return jsonb_build_object('allowed', false, 'reason', 'That removal is already waiting for an answer.'); end if;
    insert into discipline_requests (incident, student, action_code, starts_on, days, notes_enc, why, office, asked_by)
      values (p_incident, p_student, p_action, p_starts, coalesce(p_days, 0), sis_encrypt(nullif(trim(p_notes), '')), (select string_agg(r, ' ') from jsonb_array_elements_text(k -> 'ask') r), k ->> 'office', me) returning id into req;
  else act := _add_discipline_action(p_incident, p_student, p_action, p_starts, coalesce(p_days, 0), sis_encrypt(nullif(trim(p_notes), '')), me, null);
  end if;
  for x in select y from jsonb_array_elements(case jsonb_typeof(p_papers) when 'array' then p_papers else '[]' end) y, jsonb_array_elements(k -> 'papers') q where y ->> 'limit' = q ->> 'id' loop
    insert into discipline_papers (request, action, limit_id, dated, kept_at, added_by) values (req, act, (x ->> 'limit')::uuid, (x ->> 'dated')::date, left(trim(x ->> 'kept_at'), 200), me);
  end loop;
  perform write_audit('sis.discipline.action', 'Allowed', format('%s %s%s', p_incident, p_action, case when req is not null then ' waits for ' || (k ->> 'office') end));
  if req is not null then
    return jsonb_build_object('allowed', true, 'waiting', true, 'id', req, 'office', k ->> 'office',
      'note', format('Not in force yet. %s decides it, and the student stays in class until then. %s', case k ->> 'office' when 'Principal' then 'The principal' else 'Student Services' end, (select string_agg(r, ' ') from jsonb_array_elements_text(k -> 'ask') r)));
  end if;
  return jsonb_build_object('allowed', true, 'note', 'Record how and when the parent was told.');
end $$;

create function _may_answer_removal(q discipline_requests) returns boolean language sql stable security definer set search_path = public as $$
  select q.asked_by <> current_person_id() and not exists (select 1 from discipline_incidents i where i.id = q.incident and i.reported_by = current_person_id())
     and (_student_staff(q.student, 'sis.discipline.approve')
          or (q.office = 'Principal' and _student_staff(q.student, 'sis.discipline.manage')
              and exists (select 1 from students s join org_units u on u.kind = 'campus' and u.location = s.campus join role_assignments a on a.department_id = u.id and a.person_id = current_person_id() and assignment_active(a)
                            join roles r on r.name = a.role and r.base = 'Principal' where s.id = q.student)))
$$;
-- p_decision: Approved, Refused, or Withdrawn by whoever asked
create function decide_discipline_request(p_id uuid, p_decision text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare q discipline_requests; i discipline_incidents; c discipline_codes; k jsonb; act uuid; no text; me uuid := current_person_id();
begin
  select * into q from discipline_requests where id = p_id for update;
  if q.id is null or not (_may_answer_removal(q) or (q.asked_by = me and p_decision = 'Withdrawn')) then
    return refuse('sis.discipline.answer', case when q.asked_by = me then 'You asked for this one. Someone else decides it.' else 'Deciding that isn''t part of your role.' end, p_id::text); end if;
  if q.status <> 'Waiting' then return jsonb_build_object('allowed', false, 'reason', 'It was already decided.'); end if;
  if p_decision is null or p_decision not in ('Approved', 'Refused', 'Withdrawn') or (p_decision = 'Withdrawn' and q.asked_by <> me) then return jsonb_build_object('allowed', false, 'reason', 'Approve it or refuse it.'); end if;
  if p_decision <> 'Withdrawn' and length(coalesce(trim(p_note), '')) < 5 then return jsonb_build_object('allowed', false, 'reason', 'Say why, in a sentence. It is kept with the record.'); end if;
  no := _no_sis_key(); if no is not null and nullif(trim(p_note), '') is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  if p_decision = 'Approved' then
    select * into i from discipline_incidents where id = q.incident for update; select * into c from discipline_codes where kind = 'action' and code = q.action_code;
    if i.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'The incident was closed.'); end if;
    -- what was asked for is checked again today: an office can answer for a limit that names it, never for one that refuses
    k := _discipline_check(i, q.student, c, q.days);
    if jsonb_array_length(k -> 'refuse') > 0 then return refuse('sis.discipline.answer', (select string_agg(r, ' ') from jsonb_array_elements_text(k -> 'refuse') r), p_id::text); end if;
    if q.office = 'Principal' and k ->> 'office' = 'Student Services' and not _student_staff(q.student, 'sis.discipline.approve') then
      return refuse('sis.discipline.answer', 'A limit changed since this was asked. Student Services decides it now.', p_id::text); end if;
    act := _add_discipline_action(q.incident, q.student, q.action_code, q.starts_on, q.days, q.notes_enc, q.asked_by, me);
    update discipline_papers set action = act where request = p_id;
  end if;
  update discipline_requests set status = p_decision, decided_by = case when p_decision = 'Withdrawn' then null else me end, decided_at = now(), answer_enc = sis_encrypt(nullif(left(trim(p_note), 400), '')) where id = p_id;
  if p_decision <> 'Withdrawn' then perform notify(q.asked_by, 'student.discipline_decided', jsonb_build_object('answer', lower(p_decision)), null); end if;
  perform write_audit('sis.discipline.answer', 'Allowed', format('%s %s', p_id, p_decision));
  return jsonb_build_object('allowed', true, 'note', case p_decision when 'Approved' then 'Approved. The campus records how the parent was told.' when 'Refused' then 'Refused. The campus has been told.' else 'Withdrawn.' end);
end $$;

create function complete_discipline_reminder(p_id uuid, p_on date, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d discipline_due; a discipline_actions; no text;
begin
  select * into d from discipline_due where id = p_id for update; select * into a from discipline_actions where id = d.action;
  if d.id is null or not _student_staff(a.student, 'sis.discipline.manage') then return refuse('sis.discipline.reminder', 'That isn''t part of your role.', p_id::text); end if;
  if d.done_on is not null then return jsonb_build_object('allowed', false, 'reason', 'It is already marked done.'); end if;
  if p_on is null or p_on > _access_today() or p_on < (a.decided_at at time zone _tz())::date - 30 then return jsonb_build_object('allowed', false, 'reason', 'Give the day it was done. It can''t be in the future.'); end if;
  no := _no_sis_key(); if no is not null and nullif(trim(p_note), '') is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  perform _finish_reminder(p_id, p_on, p_note);
  perform write_audit('sis.discipline.reminder', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;

do $$ begin
  -- a parent told is the reminder for it done
  perform pg_temp.swap('record_discipline_notice(uuid,text,date)', $x$parent_notified_how = trim(p_how) where id = p_action;$x$,
    $x$parent_notified_how = trim(p_how) where id = p_action;
  perform _finish_reminder(d.id, coalesce(p_on, current_date), null) from discipline_due d join student_limits l on l.id = d.limit_id where d.action = p_action and d.done_on is null and l.step = 'Notice to the parent';$x$);
  perform pg_temp.swap('close_incident(uuid)', $x$  if exists (select 1 from discipline_actions where incident = p_id and parent_notified_on is null) then$x$,
    $x$  if exists (select 1 from discipline_requests where incident = p_id and status = 'Waiting') then
    return jsonb_build_object('allowed', false, 'reason', 'A removal is waiting for an answer. Withdraw it, or wait for the answer, before closing.'); end if;
  if exists (select 1 from discipline_actions where incident = p_id and parent_notified_on is null) then$x$);
  -- the open incident says what each action needs first, what waits, and what is due
  perform pg_temp.swap('_incident_detail_body(uuid)', $x$    'actions', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'student',$x$,
    $x$    'choices', (select coalesce(jsonb_agg(jsonb_build_object('code', c.code, 'label', c.label, 'removal', c.removal) order by c.code), '[]') from discipline_codes c where c.kind = 'action'),
    'papers', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'label', l.label, 'basis', l.basis, 'for', _limit_reach(l)) order by l.label), '[]') from student_limits l where l.area = 'discipline' and l.kind = 'paper' and l.status = 'Confirmed'),
    'waiting', (select coalesce(jsonb_agg(_removal_json(q) order by q.asked_at), '[]') from discipline_requests q where q.incident = p_id and q.status in ('Waiting', 'Refused')),
    'due', (select coalesce(jsonb_agg(_reminder_json(d) order by _due_day(d) nulls last), '[]') from discipline_due d join discipline_actions x on x.id = d.action where x.incident = p_id),
    'actions', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'approved_by', (select full_name from people where id = a.approved_by),
        'papers', (select coalesce(jsonb_agg(jsonb_build_object('label', l.label, 'dated', y.dated, 'kept_at', y.kept_at) order by l.label), '[]') from discipline_papers y join student_limits l on l.id = y.limit_id where y.action = a.id), 'student',$x$);
end $$;
create function _removal_json(q discipline_requests) returns jsonb language sql security definer set search_path = public as $$
  select jsonb_build_object('id', q.id, 'incident', q.incident, 'student', (select first_name || ' ' || last_name from students where id = q.student), 'grade', (select grade from students where id = q.student),
    'campus', (select r.name from discipline_incidents i join records r on r.id = i.campus where i.id = q.incident), 'action', (select label from discipline_codes where kind = 'action' and code = q.action_code),
    'behavior', (select c.label from discipline_incidents i join discipline_codes c on c.kind = 'behavior' and c.code = i.behavior_code where i.id = q.incident),
    'starts_on', q.starts_on, 'days', q.days, 'why', q.why, 'office', q.office, 'status', q.status, 'answer', sis_open(q.answer_enc, q.student, 'discipline_requests.answer_enc', 'sis.discipline.manage'), 'asked_by', (select full_name from people where id = q.asked_by), 'asked_at', q.asked_at,
    'mine', q.asked_by = current_person_id(), 'can_decide', q.status = 'Waiting' and _may_answer_removal(q))
$$;
create function _reminder_json(d discipline_due) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', d.id, 'incident', a.incident, 'student', (select first_name || ' ' || last_name from students where id = a.student), 'action', (select label from discipline_codes where kind = 'action' and code = a.action_code),
    'label', l.label, 'step', l.step, 'basis', l.basis, 'due_on', _due_day(d), 'done_on', d.done_on, 'done_by', (select full_name from people where id = d.done_by), 'late', d.done_on is null and coalesce(_due_day(d) < _access_today(), false))
    from discipline_actions a, student_limits l where a.id = d.action and l.id = d.limit_id
$$;

create function discipline_limits() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[]; mgr boolean := has_capability(me, 'sis.discipline.manage');
begin
  if not (mgr or has_capability(me, 'sis.discipline.approve') or _may_enter_limits() or _holds_legal_role(me, 'legal_counsel')) then
    return jsonb_build_object('allowed', false, 'reason', 'Campus administrators and Student Services see this.'); end if;
  scope := case when mgr or has_capability(me, 'sis.discipline.approve') then student_campus_scope(me) else '{}' end;
  return jsonb_build_object('allowed', true, 'can_rules', _may_enter_limits(), 'can_confirm', _may_enter_limits() or _holds_legal_role(me, 'legal_counsel'), 'limits', _limits_json('discipline'),
    'bounded', exists (select 1 from student_limits where area = 'discipline' and kind = 'longest' and status = 'Confirmed'),
    'long_check', coalesce((_setting('sis_discipline_long_removal_check') #>> '{}')::boolean, true), 'watch_days', coalesce((_setting('sis_discipline_removal_watch_days') #>> '{}')::numeric, 5),
    'actions', (select coalesce(jsonb_agg(jsonb_build_object('code', code, 'label', label) order by code), '[]') from discipline_codes where kind = 'action'),
    'behaviors', (select coalesce(jsonb_agg(jsonb_build_object('code', code, 'label', label) order by code), '[]') from discipline_codes where kind = 'behavior'),
    'waiting', (select coalesce(jsonb_agg(_removal_json(q) order by q.asked_at), '[]') from discipline_requests q join students s on s.id = q.student where q.status = 'Waiting' and s.campus = any (scope)),
    'due', (select coalesce(jsonb_agg(_reminder_json(d) order by _due_day(d) nulls last), '[]') from discipline_due d join discipline_actions a on a.id = d.action join students s on s.id = a.student where d.done_on is null and s.campus = any (scope)));
end $$;

-- the to-do list, on the website and the phone. No student is named.
create function student_discipline_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); n int; d date;
begin
  if has_capability(me, 'sis.discipline.manage') then
    select count(*), min(_due_day(x)) into n, d from discipline_due x join discipline_actions a on a.id = x.action
     where x.done_on is null and _due_day(x) <= _access_today() + 3 and a.decided_by = me;
    if n > 0 then return query select 'discipline-due', format('Discipline reminders: %s due', n), 'A conference, a notice or a review is due. Open Discipline to see which.', d, '#/student_records/discipline'; end if;
  end if;
  if exists (select 1 from discipline_requests where status = 'Waiting') and (has_capability(me, 'sis.discipline.approve') or has_capability(me, 'sis.discipline.manage')) then
    select count(*) into n from discipline_requests q where q.status = 'Waiting' and _may_answer_removal(q);
    if n > 0 then return query select 'discipline-answer', format('Removals waiting for your answer: %s', n), 'A limit sends each one to you. The student stays in class until you answer.', _access_today(), '#/student_records/discipline'; end if;
  end if;
end $$;
select _register_provider('todo', 'student.discipline', 'student', 'student_discipline_todo(jsonb)', 'Discipline reminders, and removals waiting for an answer');

revoke all on function _limit_fits(student_limits, discipline_codes, text), _limit_says(student_limits), _discipline_check(discipline_incidents, uuid, discipline_codes, numeric), _days_after(date, int, text, uuid),
  _removal_last_day(discipline_actions), _set_reminders(uuid), _due_day(discipline_due), _finish_reminder(uuid, date, text), _add_discipline_action(uuid, uuid, text, date, numeric, bytea, uuid, uuid), _may_answer_removal(discipline_requests),
  _removal_json(discipline_requests), _reminder_json(discipline_due), student_discipline_todo(jsonb) from public, anon, authenticated;
do $$ declare f text; begin
  foreach f in array array['assign_discipline_action(uuid, uuid, text, date, numeric, text, jsonb)', 'decide_discipline_request(uuid, text, text)', 'complete_discipline_reminder(uuid, date, text)', 'discipline_limits()'] loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
select _hand_functions_to_app();
