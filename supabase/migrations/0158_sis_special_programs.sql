-- 0158 SIS wave, phase 6: special programs (docs/work-orders/2026-12-04-sis.md, decision 0004 S2 and S3). Module `student`.
--
-- One case file for four programs (special education, Section 504, emergent bilingual, gifted): referral, consent,
-- evaluation, eligibility, plan, services, reviews, with deadline clocks; and the plan writer (present levels,
-- goals, services, accommodations, meeting, signatures, progress).
--
-- Access is by name (owner decision S2): the case manager, the program staff put on the case's team, and whoever
-- holds "See special programs detail" at that campus. A teacher sees only the accommodations they must deliver for
-- students in their own classes, and never which program or why. Every text field is encrypted (0152).
--
-- NOT here: any state or federal timeline, the required members of a committee, required notices and consents,
-- state forms, and state reporting (IDEA, Section 504, and the state's special education law and rules, sources S-04 and
-- S-06 to S-08). Deadline clocks are district-entered rules. The plan writer is the district's record, not a state form.

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('sis.programs.refer', 'student_records', 'Special programs', 'Refer a student and see accommodations', 'Refer a student for a program, and see the accommodations to deliver for students in your own classes.', false, 80),
  ('sis.programs.manage', 'student_records', 'Special programs', 'Work special programs cases', 'Open and work cases at your campuses: consent, evaluation, eligibility, plans and reviews. Given by name to case managers and program staff.', true, 81)
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability)
  select b, 'sis.programs.refer' from unnest(array['Teacher', 'Counselor', 'Assistant Principal', 'Principal', 'Director']) b
  union all select 'Director', 'sis.programs.manage'
on conflict do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create table program_cases (
  id uuid primary key default gen_random_uuid(),
  student uuid not null references students(id),
  program text not null check (program in ('special_education', 'section_504', 'emergent_bilingual', 'gifted')),
  status text not null default 'Referral' check (status in ('Referral', 'Consent', 'Evaluation', 'Eligibility', 'Plan', 'Active', 'Not eligible', 'Exited', 'Closed')),
  case_manager uuid references people(id), opened_on date not null default current_date, referral_source text, referral_reason_enc bytea,
  referred_by uuid references people(id), closed_on date
);
create table program_events (
  id uuid primary key default gen_random_uuid(),
  "case" uuid not null references program_cases(id) on delete cascade,
  kind text not null check (kind in ('referral', 'consent_requested', 'consent_received', 'consent_refused', 'evaluation_completed', 'eligible', 'not_eligible',
                                     'plan_meeting', 'plan_final', 'annual_review', 'reevaluation', 'exit', 'note')),
  on_date date not null default current_date, notes_enc bytea, entered_by uuid references people(id), entered_at timestamptz not null default now()
);
create table program_team (
  id uuid primary key default gen_random_uuid(),
  "case" uuid not null references program_cases(id) on delete cascade, person uuid not null references people(id),
  role text not null default 'program_staff' check (role in ('program_staff', 'evaluator', 'administrator'))
);
-- A district's own clocks: N school or calendar days from one step to the next. None are built in.
create table program_deadline_rules (
  id uuid primary key default gen_random_uuid(),
  program text not null check (program in ('special_education', 'section_504', 'emergent_bilingual', 'gifted')),
  from_kind text not null, to_kind text not null, days int not null check (days > 0),
  day_kind text not null default 'calendar' check (day_kind in ('school', 'calendar')), label text not null, basis text
);
create table program_plans (
  id uuid primary key default gen_random_uuid(),
  "case" uuid not null references program_cases(id), version int not null default 1,
  status text not null default 'Draft' check (status in ('Draft', 'Final', 'Replaced')),
  starts_on date, ends_on date, meeting_date date, present_levels_enc bytea, meeting_notes_enc bytea,
  written_by uuid references people(id), finalized_by uuid references people(id), finalized_at timestamptz
);
create table plan_goals (
  id uuid primary key default gen_random_uuid(), plan uuid not null references program_plans(id) on delete cascade, seq int not null default 1,
  area_enc bytea, goal_enc bytea not null, measure_enc bytea, baseline_enc bytea
);
create table plan_goal_progress (
  id uuid primary key default gen_random_uuid(), goal uuid not null references plan_goals(id) on delete cascade, on_date date not null default current_date,
  status text not null check (status in ('Not started', 'Progressing', 'Mastered', 'Not enough progress')), note_enc bytea, entered_by uuid references people(id)
);
create table plan_services (
  id uuid primary key default gen_random_uuid(), plan uuid not null references program_plans(id) on delete cascade,
  service_enc bytea not null, provider text, minutes int, frequency text, location text
);
create table plan_accommodations (
  id uuid primary key default gen_random_uuid(), plan uuid not null references program_plans(id) on delete cascade, text_enc bytea not null, applies_to text not null default 'All classes'
);
create table plan_signatures (
  id uuid primary key default gen_random_uuid(), plan uuid not null references program_plans(id) on delete cascade,
  name text not null, role text not null, agreed boolean not null default true, signed_on date not null default current_date, recorded_by uuid references people(id)
);
select _org_table(t) from unnest(array['program_cases', 'program_events', 'program_team', 'program_deadline_rules', 'program_plans', 'plan_goals', 'plan_goal_progress',
  'plan_services', 'plan_accommodations', 'plan_signatures']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['program_cases', 'program_events', 'program_plans', 'plan_goals', 'plan_goal_progress', 'plan_services', 'plan_accommodations', 'plan_signatures']::regclass[]) t;
create unique index program_cases_open on program_cases (org_id, student, program) where status not in ('Not eligible', 'Exited', 'Closed');
create unique index program_team_one on program_team (org_id, "case", person);
create unique index program_deadline_rules_one on program_deadline_rules (org_id, program, from_kind, to_kind);
create index on program_events ("case"); create index on program_plans ("case");
create policy pdr_read on program_deadline_rules for select to authenticated using ((select current_level()) between 1 and 6);
revoke select on program_cases, program_events, program_team, program_plans, plan_goals, plan_goal_progress, plan_services, plan_accommodations, plan_signatures from authenticated;
insert into sis_fields (tbl, col, class, label, mask) values
  ('program_cases', 'program', 'high', 'Program', 'hidden'), ('program_cases', 'status', 'high', 'Case status', 'hidden'), ('program_cases', 'referral_reason_enc', 'high', 'Why the student was referred', 'hidden'),
  ('program_events', 'notes_enc', 'high', 'Case notes', 'hidden'), ('program_plans', 'present_levels_enc', 'high', 'Present levels', 'hidden'),
  ('program_plans', 'meeting_notes_enc', 'high', 'Meeting notes', 'hidden'), ('plan_goals', 'goal_enc', 'high', 'Goal', 'hidden'), ('plan_goal_progress', 'note_enc', 'high', 'Progress note', 'hidden'),
  ('plan_services', 'service_enc', 'high', 'Service', 'hidden'), ('plan_accommodations', 'text_enc', 'high', 'Accommodation', 'hidden'), ('plan_signatures', 'name', 'high', 'Who signed', 'hidden');
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('student.program_referral', 'student', 'A student was referred for a program', false, '{inapp}', 'New referral', '{who} referred a student for {program}.', '#/student_records/special-programs'),
  ('student.program_case', 'student', 'You were put on a special programs case', true, '{inapp}', 'You are on a case', 'You were added to a case as {role}.', '#/student_records/special-programs')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ who may open a case
create or replace function _program_ok(p_case uuid, p_write boolean default false) returns boolean language sql stable security definer set search_path = public as $$
  select c.case_manager = current_person_id()
      or exists (select 1 from program_team t where t."case" = c.id and t.person = current_person_id())
      or _student_staff(c.student, 'sis.programs.manage')
      or (not p_write and (_student_staff(c.student, 'sis.programs.view')
            or exists (select 1 from sis_break_glass b where b.person = current_person_id() and b.student = c.student and now() between b.starts and b.ends)))
    from program_cases c where c.id = p_case
$$;
create or replace function _dec(p bytea) returns text language sql stable security definer set search_path = public as $$
  select case when p is null then null else extensions.pgp_sym_decrypt(p, _sis_key()) end
$$;
revoke all on function _dec(bytea), _program_ok(uuid, boolean) from public, anon, authenticated;
create or replace function _program_label(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'special_education' then 'Special education' when 'section_504' then 'Section 504' when 'emergent_bilingual' then 'Emergent bilingual' when 'gifted' then 'Gifted and talented' else p end
$$;

-- ------------------------------------------------------------------ referral and the case
-- Any teacher or counselor can refer. They do not see the case afterwards unless they are put on it.
create or replace function refer_student(p_student uuid, p_program text, p_reason text, p_source text default 'Staff') returns jsonb language plpgsql security definer set search_path = public as $$
declare id_ uuid; me uuid := current_person_id(); p uuid; camp uuid;
begin
  select campus into camp from students where id = p_student;
  if camp is null or not (_student_staff(p_student, 'sis.programs.refer') or _student_staff(p_student, 'sis.programs.manage')) then
    return refuse('sis.programs.refer', 'Referring that student isn''t part of your role.', p_student::text); end if;
  if p_program not in ('special_education', 'section_504', 'emergent_bilingual', 'gifted') or length(coalesce(trim(p_reason), '')) < 10 then
    return jsonb_build_object('allowed', false, 'reason', 'Pick the program and say what you have seen.'); end if;
  if exists (select 1 from program_cases where student = p_student and program = p_program and status not in ('Not eligible', 'Exited', 'Closed')) then
    return jsonb_build_object('allowed', true, 'note', 'Thank you. The program staff have it.');   -- never confirms or denies an existing case
  end if;
  insert into program_cases (student, program, referral_source, referral_reason_enc, referred_by) values (p_student, p_program, nullif(trim(p_source), ''), sis_encrypt(trim(p_reason)), me) returning id into id_;
  insert into program_events ("case", kind, entered_by) values (id_, 'referral', me);
  for p in select distinct a.person_id from role_assignments a where assignment_active(a) and a.person_id <> me and has_capability(a.person_id, 'sis.programs.manage') and camp = any (student_campus_scope(a.person_id)) limit 6 loop
    perform notify(p, 'student.program_referral', jsonb_build_object('who', (select full_name from people where id = me), 'program', _program_label(p_program)), null);
  end loop;
  perform write_audit('sis.programs.refer', 'Allowed', id_::text);
  return jsonb_build_object('allowed', true, 'note', 'Thank you. The program staff have it.');
exception when others then
  if sqlerrm = 'sis_key_missing' then return jsonb_build_object('allowed', false, 'reason', 'Encryption key not set. Special programs records can''t be saved until the System Architect sets it.'); end if;
  raise;
end $$;

create or replace function set_case_team(p_case uuid, p_person uuid, p_role text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c program_cases;
begin
  select * into c from program_cases where id = p_case;
  if not found or not _student_staff(c.student, 'sis.programs.manage') then return refuse('sis.programs.team', 'Staffing a case is done by whoever runs the program at that campus.', p_case::text); end if;
  if p_role = 'case_manager' then update program_cases set case_manager = p_person where id = p_case;
  elsif p_role = 'remove' then delete from program_team where "case" = p_case and person = p_person; update program_cases set case_manager = null where id = p_case and case_manager = p_person;
  elsif p_role in ('program_staff', 'evaluator', 'administrator') then
    insert into program_team ("case", person, role) values (p_case, p_person, p_role) on conflict (org_id, "case", person) do update set role = excluded.role;
  else return jsonb_build_object('allowed', false, 'reason', 'Pick a role on the case.'); end if;
  if p_role <> 'remove' then perform notify(p_person, 'student.program_case', jsonb_build_object('role', replace(p_role, '_', ' ')), null); end if;
  perform write_audit('sis.programs.team', 'Allowed', format('%s %s %s', p_case, p_person, p_role));
  return jsonb_build_object('allowed', true);
end $$;

-- A step on the case's timeline. The step moves the status; deadlines are worked out from the steps.
create or replace function add_program_event(p_case uuid, p_kind text, p_on date default current_date, p_notes text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare st text;
begin
  if not coalesce(_program_ok(p_case, true), false) then return refuse('sis.programs.event', 'Working that case isn''t part of your role.', p_case::text); end if;
  if p_kind not in ('consent_requested', 'consent_received', 'consent_refused', 'evaluation_completed', 'eligible', 'not_eligible', 'plan_meeting', 'annual_review', 'reevaluation', 'exit', 'note') then
    return jsonb_build_object('allowed', false, 'reason', 'That isn''t a step on a case.'); end if;
  if p_on is null or p_on > current_date then return jsonb_build_object('allowed', false, 'reason', 'A step is recorded on or after the day it happened.'); end if;
  insert into program_events ("case", kind, on_date, notes_enc, entered_by) values (p_case, p_kind, p_on, sis_encrypt(nullif(trim(p_notes), '')), current_person_id());
  st := case p_kind when 'consent_requested' then 'Consent' when 'consent_received' then 'Evaluation' when 'consent_refused' then 'Closed' when 'evaluation_completed' then 'Eligibility'
                    when 'eligible' then 'Plan' when 'not_eligible' then 'Not eligible' when 'exit' then 'Exited' end;
  if st is not null then update program_cases set status = st, closed_on = case when st in ('Closed', 'Not eligible', 'Exited') then p_on end where id = p_case; end if;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function save_program_deadline_rule(p_program text, p_from text, p_to text, p_days int, p_day_kind text, p_label text, p_basis text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.programs.rule', 'Deadline rules are entered by Student Services, with the law or policy behind each.', p_label); end if;
  if coalesce(p_days, 0) <= 0 or p_day_kind not in ('school', 'calendar') or coalesce(trim(p_label), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'A rule needs a label, a number of days, and school or calendar days.'); end if;
  insert into program_deadline_rules (program, from_kind, to_kind, days, day_kind, label, basis) values (p_program, p_from, p_to, p_days, p_day_kind, trim(p_label), nullif(trim(p_basis), ''))
    on conflict (org_id, program, from_kind, to_kind) do update set days = excluded.days, day_kind = excluded.day_kind, label = excluded.label, basis = excluded.basis;
  return jsonb_build_object('allowed', true);
end $$;

-- The Nth school day after a date on the district calendar; null when the calendar doesn't reach that far.
create or replace function _add_school_days(p_from date, p_n int, p_campus uuid) returns date language sql stable security definer set search_path = public as $$
  select day from (select d.day, row_number() over (order by d.day) rn from school_days d where d.day > p_from and d.kind = 'instruction' and d.campus is null) q where rn = p_n
$$;
-- Open clocks on a case: a rule whose first step has happened and whose second has not.
create or replace function _case_deadlines(p_case uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('label', q.label, 'due', q.due, 'late', q.due < current_date, 'basis', q.basis) order by q.due nulls last), '[]')
    from (select r.label, r.basis, case when r.day_kind = 'school' then _add_school_days(e.on_date, r.days, null) else e.on_date + r.days end due
            from program_cases c join program_deadline_rules r on r.program = c.program
            join lateral (select max(on_date) on_date from program_events e where e."case" = c.id and e.kind = r.from_kind) e on e.on_date is not null
           where c.id = p_case and c.status not in ('Closed', 'Not eligible', 'Exited')
             and not exists (select 1 from program_events e2 where e2."case" = c.id and e2.kind = r.to_kind and e2.on_date >= e.on_date)) q
$$;
revoke all on function _case_deadlines(uuid), _add_school_days(date, int, uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ the plan writer
-- p: present_levels, starts_on, ends_on, meeting_date, meeting_notes. One draft at a time; a final plan is never edited.
create or replace function save_plan(p_case uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare id_ uuid; c program_cases;
begin
  select * into c from program_cases where id = p_case;
  if not found or not _program_ok(p_case, true) then return refuse('sis.programs.plan', 'Writing that plan isn''t part of your role.', p_case::text); end if;
  if c.status not in ('Plan', 'Active') then return jsonb_build_object('allowed', false, 'reason', 'A plan is written once the student is found eligible.'); end if;
  select id into id_ from program_plans where "case" = p_case and status = 'Draft';
  if id_ is null then
    insert into program_plans ("case", version, written_by) values (p_case, (select coalesce(max(version), 0) + 1 from program_plans where "case" = p_case), current_person_id()) returning id into id_;
    -- a new draft starts from the plan in force, so a review edits rather than retypes
    insert into plan_goals (plan, seq, area_enc, goal_enc, measure_enc, baseline_enc) select id_, g.seq, g.area_enc, g.goal_enc, g.measure_enc, g.baseline_enc from plan_goals g join program_plans f on f.id = g.plan where f."case" = p_case and f.status = 'Final';
    insert into plan_services (plan, service_enc, provider, minutes, frequency, location) select id_, s.service_enc, s.provider, s.minutes, s.frequency, s.location from plan_services s join program_plans f on f.id = s.plan where f."case" = p_case and f.status = 'Final';
    insert into plan_accommodations (plan, text_enc, applies_to) select id_, a.text_enc, a.applies_to from plan_accommodations a join program_plans f on f.id = a.plan where f."case" = p_case and f.status = 'Final';
  end if;
  update program_plans set starts_on = coalesce(nullif(p ->> 'starts_on', '')::date, starts_on), ends_on = coalesce(nullif(p ->> 'ends_on', '')::date, ends_on),
    meeting_date = coalesce(nullif(p ->> 'meeting_date', '')::date, meeting_date),
    present_levels_enc = case when p ? 'present_levels' then sis_encrypt(nullif(trim(p ->> 'present_levels'), '')) else present_levels_enc end,
    meeting_notes_enc = case when p ? 'meeting_notes' then sis_encrypt(nullif(trim(p ->> 'meeting_notes'), '')) else meeting_notes_enc end where id = id_;
  return jsonb_build_object('allowed', true, 'plan', id_);
end $$;

create or replace function _draft_ok(p_plan uuid) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select p.status = 'Draft' and _program_ok(p."case", true) from program_plans p where p.id = p_plan), false)
$$;
revoke all on function _draft_ok(uuid) from public, anon, authenticated;

-- p_kind: goal {area, goal, measure, baseline} | service {service, provider, minutes, frequency, location} | accommodation {text, applies_to}
--         | signature {name, role, agreed} | remove {table, id}
create or replace function add_plan_item(p_plan uuid, p_kind text, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _draft_ok(p_plan) then return refuse('sis.programs.plan', 'Only a draft plan on a case you work can be changed.', p_plan::text); end if;
  if p_kind = 'goal' and length(coalesce(trim(p ->> 'goal'), '')) >= 5 then
    insert into plan_goals (plan, seq, area_enc, goal_enc, measure_enc, baseline_enc)
      values (p_plan, (select coalesce(max(seq), 0) + 1 from plan_goals where plan = p_plan), sis_encrypt(nullif(trim(p ->> 'area'), '')), sis_encrypt(trim(p ->> 'goal')), sis_encrypt(nullif(trim(p ->> 'measure'), '')), sis_encrypt(nullif(trim(p ->> 'baseline'), '')));
  elsif p_kind = 'service' and coalesce(trim(p ->> 'service'), '') <> '' then
    insert into plan_services (plan, service_enc, provider, minutes, frequency, location)
      values (p_plan, sis_encrypt(trim(p ->> 'service')), nullif(trim(p ->> 'provider'), ''), nullif(p ->> 'minutes', '')::int, nullif(trim(p ->> 'frequency'), ''), nullif(trim(p ->> 'location'), ''));
  elsif p_kind = 'accommodation' and coalesce(trim(p ->> 'text'), '') <> '' then
    insert into plan_accommodations (plan, text_enc, applies_to) values (p_plan, sis_encrypt(trim(p ->> 'text')), coalesce(nullif(trim(p ->> 'applies_to'), ''), 'All classes'));
  elsif p_kind = 'signature' and coalesce(trim(p ->> 'name'), '') <> '' and coalesce(trim(p ->> 'role'), '') <> '' then
    insert into plan_signatures (plan, name, role, agreed, signed_on, recorded_by)
      values (p_plan, trim(p ->> 'name'), trim(p ->> 'role'), coalesce((p ->> 'agreed')::boolean, true), coalesce(nullif(p ->> 'signed_on', '')::date, current_date), current_person_id());
  elsif p_kind = 'remove' and p ->> 'table' in ('plan_goals', 'plan_services', 'plan_accommodations', 'plan_signatures') then
    execute format('delete from %I where id = $1 and plan = $2', p ->> 'table') using (p ->> 'id')::uuid, p_plan;
  else return jsonb_build_object('allowed', false, 'reason', 'That item is missing something.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- A plan is final when the meeting is recorded, it has something in it, and at least two people have signed.
-- (Who must be on the committee, and what a parent's signature means, is law this does not encode.)
create or replace function finalize_plan(p_plan uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare p program_plans;
begin
  select * into p from program_plans where id = p_plan;
  if not found or not _draft_ok(p_plan) then return refuse('sis.programs.finalize', 'Only a draft plan on a case you work can be made final.', p_plan::text); end if;
  if p.meeting_date is null or p.starts_on is null or p.ends_on is null or p.ends_on <= p.starts_on then return jsonb_build_object('allowed', false, 'reason', 'Record the meeting date and the dates the plan runs.'); end if;
  if not exists (select 1 from plan_goals where plan = p_plan) and not exists (select 1 from plan_accommodations where plan = p_plan) and not exists (select 1 from plan_services where plan = p_plan) then
    return jsonb_build_object('allowed', false, 'reason', 'The plan has no goals, services or accommodations yet.'); end if;
  if (select count(*) from plan_signatures where plan = p_plan) < 2 then return jsonb_build_object('allowed', false, 'reason', 'Record who was at the meeting. A plan needs at least two signatures.'); end if;
  update program_plans set status = 'Replaced' where "case" = p."case" and status = 'Final';
  update program_plans set status = 'Final', finalized_by = current_person_id(), finalized_at = now() where id = p_plan;
  update program_cases set status = 'Active' where id = p."case";
  insert into program_events ("case", kind, on_date, entered_by) values (p."case", 'plan_meeting', p.meeting_date, current_person_id()), (p."case", 'plan_final', current_date, current_person_id());
  perform _publish('student.plan.finalized', jsonb_build_object('student', (select student from program_cases where id = p."case")), null);   -- no program, no detail
  perform write_audit('sis.programs.finalize', 'Allowed', p_plan::text);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function record_goal_progress(p_goal uuid, p_status text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare cs uuid;
begin
  select p."case" into cs from plan_goals g join program_plans p on p.id = g.plan where g.id = p_goal and p.status = 'Final';
  if cs is null or not _program_ok(cs, true) then return refuse('sis.programs.progress', 'Recording progress on that goal isn''t part of your role.', p_goal::text); end if;
  if p_status not in ('Not started', 'Progressing', 'Mastered', 'Not enough progress') then return jsonb_build_object('allowed', false, 'reason', 'Pick a progress status.'); end if;
  insert into plan_goal_progress (goal, status, note_enc, entered_by) values (p_goal, p_status, sis_encrypt(nullif(trim(p_note), '')), current_person_id());
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ reading a case (one log line per opening)
create or replace function program_case_detail(p_case uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare c program_cases; pl program_plans; fin program_plans;
begin
  select * into c from program_cases where id = p_case;
  if not found or not coalesce(_program_ok(p_case), false) then
    perform write_audit('sis.programs.open', 'Denied', p_case::text);
    return jsonb_build_object('allowed', false, 'reason', 'This case is open only to the people named on it and the administrators over that campus.');
  end if;
  insert into sensitive_access_log (person, student, action, field) values (current_person_id(), c.student, 'decrypt', 'program_cases');
  select * into pl from program_plans where "case" = p_case and status = 'Draft';
  select * into fin from program_plans where "case" = p_case and status = 'Final';
  return jsonb_build_object('allowed', true, 'id', c.id, 'can_write', coalesce(_program_ok(p_case, true), false), 'can_staff', _student_staff(c.student, 'sis.programs.manage'),
    'student', (select first_name || ' ' || last_name from students where id = c.student), 'grade', (select grade from students where id = c.student),
    'program', _program_label(c.program), 'status', c.status, 'opened_on', c.opened_on, 'referral_source', c.referral_source, 'referral_reason', _dec(c.referral_reason_enc),
    'case_manager', (select full_name from people where id = c.case_manager),
    'team', (select coalesce(jsonb_agg(jsonb_build_object('person', t.person, 'name', p.full_name, 'role', replace(t.role, '_', ' ')) order by p.full_name), '[]') from program_team t join people p on p.id = t.person where t."case" = c.id),
    'deadlines', _case_deadlines(c.id),
    'events', (select coalesce(jsonb_agg(jsonb_build_object('kind', replace(e.kind, '_', ' '), 'on', e.on_date, 'notes', _dec(e.notes_enc), 'by', (select full_name from people where id = e.entered_by)) order by e.on_date desc, e.entered_at desc), '[]')
                 from program_events e where e."case" = c.id),
    'plans', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'version', p.version, 'status', p.status, 'starts_on', p.starts_on, 'ends_on', p.ends_on, 'meeting_date', p.meeting_date,
        'present_levels', _dec(p.present_levels_enc), 'meeting_notes', _dec(p.meeting_notes_enc),
        'goals', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'area', _dec(g.area_enc), 'goal', _dec(g.goal_enc), 'measure', _dec(g.measure_enc), 'baseline', _dec(g.baseline_enc),
                    'progress', (select jsonb_build_object('status', x.status, 'on', x.on_date, 'note', _dec(x.note_enc)) from plan_goal_progress x where x.goal = g.id order by x.on_date desc, x.id desc limit 1)) order by g.seq), '[]') from plan_goals g where g.plan = p.id),
        'services', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'service', _dec(s.service_enc), 'provider', s.provider, 'minutes', s.minutes, 'frequency', s.frequency, 'location', s.location)), '[]') from plan_services s where s.plan = p.id),
        'accommodations', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'text', _dec(a.text_enc), 'applies_to', a.applies_to)), '[]') from plan_accommodations a where a.plan = p.id),
        'signatures', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'role', s.role, 'agreed', s.agreed, 'on', s.signed_on) order by s.signed_on), '[]') from plan_signatures s where s.plan = p.id))
        order by (p.status = 'Draft') desc, p.version desc), '[]') from program_plans p where p."case" = c.id and p.status in ('Draft', 'Final')));
end $$;

-- What a teacher needs: the accommodations to deliver for students in their own classes. Not the program, not why.
create or replace function my_accommodations() returns jsonb language plpgsql security definer set search_path = public as $$
declare out jsonb;
begin
  select coalesce(jsonb_agg(jsonb_build_object('student', q.name, 'class', q.class, 'accommodations', q.acc) order by q.class, q.name), '[]') into out
    from (select s.last_name || ', ' || s.first_name name, cl.name class, s.id sid,
                 (select jsonb_agg(jsonb_build_object('text', _dec(a.text_enc), 'applies_to', a.applies_to)) from plan_accommodations a join program_plans p on p.id = a.plan join program_cases c on c.id = p."case"
                   where c.student = s.id and p.status = 'Final' and (p.ends_on is null or p.ends_on >= current_date)) acc
            from class_staff cs join classes cl on cl.id = cs.class and cl.status = 'active' join class_enrollments e on e.class = cl.id and (e.ends_on is null or e.ends_on >= current_date)
            join students s on s.id = e.student where cs.person = current_person_id() and (cs.ends_on is null or cs.ends_on >= current_date)) q where q.acc is not null;
  insert into sensitive_access_log (person, student, action, field)
    select distinct current_person_id(), c.student, 'decrypt', 'plan_accommodations' from class_staff cs join class_enrollments e on e.class = cs.class and (e.ends_on is null or e.ends_on >= current_date)
      join program_cases c on c.student = e.student join program_plans p on p."case" = c.id and p.status = 'Final' where cs.person = current_person_id() and (cs.ends_on is null or cs.ends_on >= current_date)
        and exists (select 1 from plan_accommodations a where a.plan = p.id);
  return jsonb_build_object('allowed', true, 'students', out);
end $$;

-- ------------------------------------------------------------------ the Special programs screen
create or replace function programs_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() p, student_campus_scope(current_person_id()) scope, has_capability(current_person_id(), 'sis.programs.manage') mgr, has_capability(current_person_id(), 'sis.programs.view') viewer),
       mine as (select c.* from program_cases c, me where c.case_manager = me.p or exists (select 1 from program_team t where t."case" = c.id and t.person = me.p)
                   or ((me.mgr or me.viewer) and exists (select 1 from students s where s.id = c.student and s.campus = any (me.scope))))
  select jsonb_build_object('allowed', true, 'can_manage', me.mgr, 'can_rules', has_capability(me.p, 'sis.calendar.manage'), 'sees_cases', me.mgr or me.viewer or exists (select 1 from mine),
    'cases', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'student', (select last_name || ', ' || first_name from students where id = c.student), 'program', _program_label(c.program), 'status', c.status,
                'case_manager', (select full_name from people where id = c.case_manager), 'opened_on', c.opened_on,
                'next_due', (_case_deadlines(c.id) #>> '{0,due}'), 'next_label', (_case_deadlines(c.id) #>> '{0,label}'), 'late', coalesce((_case_deadlines(c.id) #>> '{0,late}')::boolean, false),
                'review_due', (select p.ends_on from program_plans p where p."case" = c.id and p.status = 'Final')) order by (c.status in ('Closed', 'Not eligible', 'Exited')), 2), '[]')
                from mine c where c.status not in ('Closed', 'Not eligible', 'Exited') or c.closed_on > current_date - 60),
    'by_program', (select coalesce(jsonb_agg(jsonb_build_object('program', _program_label(x.program), 'open', x.n, 'active', x.a) order by 1), '[]')
                     from (select program, count(*) n, count(*) filter (where status = 'Active') a from mine where status not in ('Closed', 'Not eligible', 'Exited') group by program) x),
    'rules', (select coalesce(jsonb_agg(jsonb_build_object('program', _program_label(program), 'label', label, 'days', days, 'day_kind', day_kind, 'basis', basis) order by program, label), '[]') from program_deadline_rules),
    'staff', (select coalesce(jsonb_agg(distinct jsonb_build_object('id', p.id, 'name', p.full_name)), '[]') from role_assignments a join people p on p.id = a.person_id where me.mgr and assignment_active(a)
                and (a.department_id = 'student_services' or exists (select 1 from org_units u where u.id = a.department_id and u.kind = 'campus' and u.location = any (me.scope)))),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name) order by s.last_name, s.first_name), '[]') from students s where s.status = 'enrolled' and s.campus = any (me.scope)
                   and (me.mgr or me.viewer or has_capability(me.p, 'campus.students.view')       -- a teacher refers from their own classes, not the campus roster
                        or exists (select 1 from class_enrollments e join class_staff cs on cs.class = e.class where e.student = s.id and cs.person = me.p and (e.ends_on is null or e.ends_on >= current_date)))))
    from me where me.mgr or me.viewer or has_capability(me.p, 'sis.programs.refer') or exists (select 1 from mine)
$$;

grant execute on function refer_student(uuid, text, text, text), set_case_team(uuid, uuid, text), add_program_event(uuid, text, date, text),
  save_program_deadline_rule(text, text, text, int, text, text, text), save_plan(uuid, jsonb), add_plan_item(uuid, text, jsonb), finalize_plan(uuid),
  record_goal_progress(uuid, text, text), program_case_detail(uuid), my_accommodations(), programs_overview(), _program_label(text) to authenticated;
select _hand_functions_to_app();
