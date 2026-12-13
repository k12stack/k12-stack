-- 0224 The superintendent reads everything, the notice before protected records, and the part a person plays in a
-- stack (work order 2026-12-10, tasks 3, 3a and 3b; owner decisions 2026-12-11: the superintendent "reads everything"
-- but "shouldn't be overwhelmed with menu options", and "Anything like HIPAA and FERPA need to carry that warning
-- prior to access").
--
-- 1. Reading is not writing. The superintendent's wider reach exists only where the database itself refuses a write:
--    inside a read-only transaction. The API opens one for every table read and for every call to a function declared
--    STABLE; a function that can change something is VOLATILE and runs read-write, where reads_all() is false and the
--    superintendent is whoever their roles and the approval rules say they are, as before. So no approval, payment,
--    grade or setting opens with this migration. The few reviewed functions that read one protected record and log
--    that they did are listed in sections 6 and 7: _mark_reading marks each one as reading, and a test pins the list.
--
-- 2. Protected records open after a notice. Two classes: "student" (a student education record: every Student Records
--    and classroom table that names a student) and "health" (a health record: no table holds one yet; the nurse's
--    screen in docs/backlog.md registers its tables with _record_notice_on when it is built). Which law covers a class
--    is the district's own setting, entered once its counsel has confirmed it. K12 Stack names no statute.
--    UNVERIFIED — LEGAL REVIEW REQUIRED: while a district has not entered one, the notice says "Pause and confirm".
--    The acknowledgement is logged (record_notice_acks and the audit log) and lasts record_notice_hours.
--    The database holds the superintendent to it: without a current acknowledgement the wider reach stops at every
--    student table and every function gated by a student capability. For other staff the screens show the notice and
--    log the acknowledgement; their reads keep the rules they already had (task 3b asks for the notice on the screen).
--
-- 3. stack_parts(stack) names the part a person plays in a stack, so the menu rules (app/menu-rules.js) show each role the screens it
--    uses in the eight stacks that define no capabilities. Focus only: the server checks every read and write.

-- ------------------------------------------------------------------ 1. reading, and who reads everything
create or replace function reading_only() returns boolean
language sql stable set search_path = public as $$
  select coalesce(current_setting('transaction_read_only', true), 'off') = 'on'
      or coalesce(current_setting('k12.reading', true), '') = 'on'
$$;
comment on function reading_only() is
  'True where nothing can be changed: a read-only transaction (every table read and STABLE function call through the API), or inside one of the reviewed read-and-log functions (0224).';

-- ------------------------------------------------------------------ 2. the notice before a protected record
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, v.key, '""'::jsonb, v.basis, 'Student data protection', v.label, v.description, 'text', 'department:student_services'
  from organizations o, (values
  ('record_notice_law_student',
   'The district''s own classification of its student education records, entered once its counsel has confirmed it. K12 Stack names no law here. UNVERIFIED — LEGAL REVIEW REQUIRED until counsel confirms the wording.',
   'The law named on the notice before a student education record',
   'Shown to staff before they open a student record. While this is blank the notice says "Pause and confirm".'),
  ('record_notice_law_health',
   'The district''s own classification of its health records, entered once its counsel has confirmed it. K12 Stack names no law here. UNVERIFIED — LEGAL REVIEW REQUIRED until counsel confirms the wording.',
   'The law named on the notice before a health record',
   'Shown to staff before they open a health record. While this is blank the notice says "Pause and confirm".')
  ) v(key, basis, label, description)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'record_notice_hours', '12'::jsonb,
  'A district choice: how long one acknowledgement of the protected-record notice lasts before the notice is shown again.',
  'Student data protection', 'Hours an acknowledgement of the protected-record notice lasts',
  'After this many hours the notice is shown again before a student or health record opens.', 'number', 'department:student_services', 1, 24
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'record_notice_hours');

create table if not exists record_notice_acks (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id),
  class text not null check (class in ('student', 'health')),
  law text,                               -- the law the notice named when it was acknowledged; null when none was set
  at timestamptz not null default now()
);
select _org_table('record_notice_acks');
select _legal_hold_guard_on('record_notice_acks');
create index if not exists record_notice_acks_person_idx on record_notice_acks (person, class, at desc);
revoke all on record_notice_acks from authenticated, anon;
grant select on record_notice_acks to authenticated;
comment on table record_notice_acks is
  'Each time a person acknowledged the notice shown before a class of protected record (0224). Written only by acknowledge_record_notice().';

create or replace function _record_notice_law(p_class text) returns text
language sql stable security definer set search_path = public as $$
  select nullif(btrim(case p_class when 'student' then _setting('record_notice_law_student')
                                   when 'health' then _setting('record_notice_law_health') end #>> '{}'), '')
$$;

create or replace function _record_notice_hours() returns int
language sql stable security definer set search_path = public as $$
  select least(greatest(coalesce((_setting('record_notice_hours') #>> '{}')::numeric, 12), 1), 24)::int
$$;

-- A current acknowledgement: inside the window, and of the law the notice names today (a changed setting asks again)
create or replace function record_notice_ok(p_class text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from record_notice_acks a
                  where a.person = current_person_id() and a.class = p_class
                    and a.at > now() - make_interval(hours => _record_notice_hours())
                    and a.law is not distinct from _record_notice_law(p_class))
$$;

create or replace function reads_all(p_class text default null) returns boolean
language sql stable security definer set search_path = public as $$
  select reading_only()
     and exists (select 1 from people p where p.id = current_person_id() and p.active and p.level = 5)
     and (p_class is null or record_notice_ok(p_class))
$$;
comment on function reads_all(text) is
  'The superintendent, reading (0224): level 5, where nothing can be changed, and for a class of protected record only with a current acknowledgement of its notice.';

-- Everyone but the superintendent passes: their reads keep the rules they had. The superintendent's wider reach stops
-- here until the notice is acknowledged.
create or replace function record_notice_pass(p_class text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select p.level from people p where p.id = current_person_id()), 0) <> 5 or record_notice_ok(p_class)
$$;

create or replace function record_notice(p_class text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare lvl int := current_level(); law text; kind text;
begin
  if p_class is null or p_class not in ('student', 'health') then return null; end if;
  law := _record_notice_law(p_class);
  kind := case p_class when 'student' then 'student education record' else 'health record' end;
  return jsonb_build_object(
    'class', p_class, 'kind', kind, 'law', law, 'hours', _record_notice_hours(),
    'title', 'Before you open a ' || kind,
    'text', case when law is null
      then 'Pause and confirm: the district has not yet named the law that covers a ' || kind
           || '. Confirm that your work needs this record before you open it.'
      else 'This is a ' || kind || '. The district has attached this law to it: ' || law
           || '. Open it only for the work your job requires.' end,
    'logged', 'Your acknowledgement is logged.',
    'needs_ack', coalesce(lvl between 1 and 5, false) and not record_notice_ok(p_class));
end $$;

create or replace function acknowledge_record_notice(p_class text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); lvl int := current_level(); law text;
begin
  if p_class is null or p_class not in ('student', 'health') then
    return jsonb_build_object('allowed', false, 'reason', 'That is not a class of protected record.');
  end if;
  if me is null or lvl is null or lvl not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff who read records acknowledge this notice.');
  end if;
  law := _record_notice_law(p_class);
  insert into record_notice_acks (person, class, law) values (me, p_class, law);
  perform write_audit('record_notice.acknowledge', 'Allowed',
    p_class || ': ' || coalesce(law, 'no law set by the district (pause and confirm)'));
  return jsonb_build_object('allowed', true, 'class', p_class, 'until', now() + make_interval(hours => _record_notice_hours()));
end $$;

drop policy if exists record_notice_acks_read on record_notice_acks;
create policy record_notice_acks_read on record_notice_acks for select to authenticated
  using (person = (select current_person_id()) or (select sis_protector()) or (select reads_all()));

-- Marks a table as holding a class of protected record: the superintendent's reach stops there until the notice is
-- acknowledged. New student or health tables call this (a test fails the release when one does not).
create or replace function _record_notice_on(t regclass, p_class text) returns void
language plpgsql set search_path = public as $$
begin
  if p_class not in ('student', 'health') then raise exception 'Unknown class of protected record: %', p_class; end if;
  execute format('drop policy if exists record_notice on %s', t);
  execute format('create policy record_notice on %s as restrictive for select to authenticated using ((select record_notice_pass(%L)))', t, p_class);
end $$;

do $$
declare t text;
begin
  -- Every table a browser can read that names a student or a guardian
  for t in
    select distinct c.relname::text
      from pg_constraint k join pg_class c on c.oid = k.conrelid
     where k.contype = 'f' and k.confrelid in ('students'::regclass, 'guardians'::regclass)
       and c.relnamespace = 'public'::regnamespace and has_any_column_privilege('authenticated', c.oid, 'select')
    union select unnest(array['students', 'guardians', 'grade_history', 'court_order_effects'])
  loop
    if has_any_column_privilege('authenticated', t::regclass, 'select') then perform _record_notice_on(t::regclass, 'student'); end if;
  end loop;
end $$;

-- Which capabilities open a class of protected record
alter table capabilities add column if not exists record_class text check (record_class in ('student', 'health'));
update capabilities set record_class = 'student'
 where app_id = 'student_records' or key in ('learning.class.teach', 'learning.campus.view', 'learning.schedule.manage');

-- ------------------------------------------------------------------ 3. every table a browser reads
-- One rule on every district table that staff read directly: the superintendent, reading. Tables left out, on purpose:
--   account_hats, demo_sessions, org_members, user_org   sign-in plumbing: each account's own rows
--   application_index                a job seeker's own list of applications; the district's copy is applications
--   notifications, notification_prefs, grading_reminders   each person's own inbox, choices and reminders, not records
--   staff_locations                  a person's own live location; Technology's team screen reads it through its function
--   wo_drafts                        a person's own unfinished drafts
-- Tables with no read rule for staff (read only through server functions) stay that way: the functions decide.
do $$
declare t record;
begin
  for t in
    select c.oid::regclass as rel, c.relname
      from pg_class c
     where c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
       and has_any_column_privilege('authenticated', c.oid, 'select')
       and exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped)
       and exists (select 1 from pg_policies p
                    where p.schemaname = 'public' and p.tablename = c.relname and p.permissive = 'PERMISSIVE'
                      and p.cmd in ('SELECT', 'ALL') and p.policyname <> 'superintendent_reads'
                      and ('authenticated' = any (p.roles) or 'public' = any (p.roles)))
       and c.relname not in ('account_hats', 'demo_sessions', 'org_members', 'user_org', 'application_index', 'notifications',
                             'notification_prefs', 'grading_reminders', 'staff_locations', 'wo_drafts')
  loop
    execute format('drop policy if exists superintendent_reads on %s', t.rel);
    execute format('create policy superintendent_reads on %s for select to authenticated using ((select reads_all()))', t.rel);
  end loop;
end $$;

-- ------------------------------------------------------------------ 4. the gates server functions ask
-- has_capability: as it stood, plus one line. A denial on the person still wins. Asked about anyone else, or
-- anywhere a change is possible, the answer is what it was.
create or replace function has_capability(p_person uuid, p_cap text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare app text; eff text; cls text;
begin
  select app_id, record_class into app, cls from capabilities where key = p_cap;
  if app is null or p_person is null then return false; end if;
  if not exists (select 1 from people where id = p_person and active and level between 1 and 5) then return false; end if;
  select effect into eff from person_capabilities
   where person_id = p_person and capability = p_cap and (ends is null or ends >= current_date);
  if eff = 'deny' then return false; end if;
  if eff = 'grant' then return true; end if;
  if p_person = current_person_id() and reads_all(cls) then return true; end if;
  return exists (select 1 from role_assignments a join roles r on r.name = a.role
                   join role_capabilities rc on rc.base in (r.base, r.name) and rc.capability = p_cap
                  where a.person_id = p_person and assignment_active(a) and a.department_id = any (app_departments(app)))
      or exists (select 1 from unnest(app_departments(app)) d(id)
                  where chief_over(p_person, d.id)
                    and exists (select 1 from role_capabilities rc where rc.base = 'Director' and rc.capability = p_cap));
end $$;

create or replace function campus_scope(p_person uuid) returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct u.location) filter (where u.location is not null), '{}') from org_units u
   where u.kind = 'campus' and (
     exists (select 1 from role_assignments a where a.person_id = p_person and a.department_id = u.id and assignment_active(a))
     or chief_over(p_person, u.id)
     or exists (select 1 from role_assignments a join roles r on r.name = a.role where a.person_id = p_person and a.department_id = 'campus_services'
                 and assignment_active(a) and r.base = 'Director')
     or (p_person = current_person_id() and reads_all()))
$$;

create or replace function student_campus_scope(p_person uuid) returns uuid[]
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(array_agg(distinct u.location) filter (where u.location is not null), '{}') from org_units u
   where u.kind = 'campus' and (
     exists (select 1 from role_assignments a where a.person_id = p_person and a.department_id = u.id and assignment_active(a))
     or chief_over(p_person, u.id)
     or exists (select 1 from role_assignments a join roles r on r.name = a.role
                 where a.person_id = p_person and a.department_id = 'student_services'
                   and assignment_active(a) and r.base = 'Director')
     or (p_person = current_person_id() and reads_all('student')))
$$;

create or replace function payroll_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select person_rank(current_person_id(), 'payroll') >= 1 or chief_over(current_person_id(), 'payroll') or reads_all()
$$;
create or replace function payroll_manager() returns boolean
language sql stable security definer set search_path = public as $$
  select person_rank(current_person_id(), 'payroll') >= 3 or chief_over(current_person_id(), 'payroll') or reads_all()
$$;

-- ------------------------------------------------------------------ 5. the part a person plays in a stack
-- reader   the superintendent: reads the stack, with a short menu by default
-- cabinet  a chief (level 4), in any stack: Board and Governance shows the cabinet its workspace and briefing
-- counsel  holds one of the district's legal roles (legal_role_holders): Public Information shows counsel its review
-- staff    holds a role in one of the stack's departments, or is the chief over one
-- manager  Manager or above there (or the chief)        head   Director there (or the chief)
-- chief    the chief over one of the stack's departments
-- work:<department>   every office the person works in or is chief over, whichever stack is asked about: a stack
--          that several offices share tells them apart by it, and a stack can show a screen to a neighbouring office
-- A person with no part (a requester from another department) sees the screens the menu rules leave open.
create or replace function stack_parts(p_stack text) returns jsonb
language sql stable security definer set search_path = public as $$
  with me as (select p.id, p.level from people p where p.id = current_person_id() and p.active and p.level between 1 and 5),
  r as (select d.id as dept, person_rank(me.id, d.id) as rnk, chief_over(me.id, d.id) as chief
          from me cross join lateral unnest(app_departments(p_stack)) d(id))
  select coalesce(jsonb_agg(part order by part), '[]'::jsonb) from (
    select 'reader' as part from me where level = 5
    union select 'cabinet' from me where level = 4
    union select 'counsel' from me where exists (select 1 from legal_role_holders h where h.person_id = me.id and h.ended_at is null)
    union select 'staff' from r where rnk >= 1 or chief
    union select 'manager' from r where rnk >= 3 or chief
    union select 'head' from r where rnk >= 5 or chief
    union select 'chief' from r where chief
    union select 'work:' || d.id from me join org_units d on d.kind = 'department'
     where person_rank(me.id, d.id) >= 1 or chief_over(me.id, d.id)) x
$$;
comment on function stack_parts(text) is
  'The parts the signed-in person plays in a stack (0224): reader, cabinet, counsel, staff, manager, head, chief, and work:<department> for each office they work in. For menus only; every read and write is checked where it happens.';

-- ------------------------------------------------------------------ 6. reading one protected record, logged
-- The reading mark. A marked view counts as reading for the length of the call: its own definition moves to
-- _<name>_body, which nobody calls directly, and the view becomes a wrapper that turns k12.reading on around it.
-- (Postgres would do the same with "alter function ... set k12.reading", but only for a superuser, and the role
-- that applies migrations to a hosted database is not one. A test refuses that form.)
create or replace function _mark_reading(p_fn regprocedure) returns void
language plpgsql set search_path = public as $$
declare f pg_proc; v_body text := '_' || (select proname from pg_proc where oid = p_fn) || '_body';
        v_def text := pg_get_functiondef(p_fn); v_head text; v_result text := pg_get_function_result(p_fn);
begin
  select * into f from pg_proc where oid = p_fn;
  v_head := 'CREATE OR REPLACE FUNCTION ' || format('%I.%I(', 'public', f.proname);
  if f.pronamespace <> 'public'::regnamespace or f.prokind <> 'f' or f.proretset or f.provolatile <> 'v'
     or f.proname like '\_%' or left(v_def, length(v_head)) <> v_head then
    raise exception 'The reading mark is for a view in the API that returns one value and is declared volatile, not %', p_fn;
  end if;
  if f.prosrc like '%set_config(''k12.reading'', ''on'', true)%' then return; end if;   -- marked already
  execute 'CREATE OR REPLACE FUNCTION ' || format('%I.%I(', 'public', v_body) || substr(v_def, length(v_head) + 1);
  execute format('alter function public.%I(%s) owner to %I', v_body, pg_get_function_identity_arguments(p_fn), pg_get_userbyid(f.proowner));
  execute format('revoke execute on function public.%I(%s) from public, anon, authenticated', v_body, pg_get_function_identity_arguments(p_fn));
  execute format('comment on function public.%I(%s) is %L', v_body, pg_get_function_identity_arguments(p_fn),
                 'What ' || f.proname || ' does. Called only through it, which marks the call as reading (0224).');
  execute format($w$
    create or replace function public.%I(%s) returns %s
    language plpgsql %s set search_path = public as $wrapper$
    declare was text := coalesce(current_setting('k12.reading', true), ''); r %s;
    begin
      -- Reading, for this call only (0224): the mark goes back to what it was when the call returns. A failure undoes it
      -- with everything else the failed statement did.
      perform set_config('k12.reading', 'on', true);
      r := public.%I(%s);
      perform set_config('k12.reading', was, true);
      return r;
    end $wrapper$ $w$,
    f.proname, pg_get_function_arguments(p_fn), v_result, case when f.prosecdef then 'security definer' else '' end, v_result,
    v_body, (select coalesce(string_agg('$' || i, ', ' order by i), '') from generate_series(1, f.pronargs) i));
end $$;
comment on function _mark_reading(regprocedure) is
  'Marks one reviewed read-and-log view as reading (0224): moves its definition to _<name>_body and wraps it. Run again after the view is replaced. For migrations only.';

-- These four open one student's discipline, restraint or special-program record, or reveal one masked field, and
-- write the access log as they do. They change nothing else (read 2026-12-13), so the superintendent may open them
-- after the notice: inside them reading_only() is true. A function replaced later loses the mark, and the test that
-- pins this list fails until it is reviewed and marked again.
select _mark_reading('program_case_detail(uuid)');
select _mark_reading('incident_detail(uuid)');
select _mark_reading('restraint_detail(uuid)');
select _mark_reading('reveal_student_field(text, text, uuid, text)');

-- ------------------------------------------------------------------ 7. views that write a log line or a refusal
-- The API runs a function declared stable in a read-only transaction. Three views were declared stable and yet write
-- the audit log when the read is allowed (a campus leader opening a teacher's gradebook, grading timeliness, the
-- eligibility watch): in a read-only transaction that log line cannot be written, so the read fails. They are declared
-- volatile here, which is what they are, and the log line is kept.
alter function class_gradebook(uuid) volatile;
alter function campus_grading_timeliness(text) volatile;
alter function eligibility_watch(uuid) volatile;

-- These views only read, and write an audit line when they allow or refuse (read 2026-12-13; cyber_overview also fills
-- the control catalog the first time). They run where a change is possible, so the mark is what lets the
-- superintendent read them; the ones that show students still wait for the notice, because the capability they ask
-- for is a student-record capability. team_locations is left out: where staff are is theirs to share.
select _mark_reading('class_gradebook(uuid)');
select _mark_reading('campus_grading_timeliness(text)');
select _mark_reading('eligibility_watch(uuid)');
select _mark_reading('family_registration_status(text)');
select _mark_reading('campus_overview(date)');
select _mark_reading('campus_absences(date, date)');
select _mark_reading('campus_fill_board(date, date)');
select _mark_reading('campus_job_subs(uuid)');
select _mark_reading('campus_staff_list()');
select _mark_reading('hr_subs()');
select _mark_reading('net_discovery_state()');
select _mark_reading('net_discovered_list(uuid, text, text, integer, integer)');
select _mark_reading('cyber_overview()');
select _mark_reading('cyber_audit_run(uuid)');

-- ------------------------------------------------------------------ 8. finance views ask who is reading
-- Fourteen functions behind the Receipts, Bank reconciliation, General ledger and Grants screens ran with the owner's
-- rights and asked nobody's role (found 2026-12-13 while checking who reads what): any signed-in person, an outside
-- renter included, could read undeposited receipts with payer and amount, bank matching and the month's totals through
-- them, while the tables they read (receipts, deposits, bank_lines, ledger: finance staff only since 0217 and 0223)
-- refused the same person. Each keeps its body under an internal name, which signed-in users cannot call, and the
-- name the screens call now asks first: finance_staff(), the rule those tables carry (the superintendent reads through
-- it); app_staff('business_office', 'planning_funding') for the grant view, the rule on grants. Anyone else gets no
-- rows, or a plain refusal from the three that answer with one object. The functions that call these (closing a
-- period, banking a deposit, signing a reconciliation) already authorize an Accounts Payable role, which passes.

alter function undeposited_receipts() rename to _undeposited_receipts_rows;
create function undeposited_receipts() returns table (id text, received_on date, days_held integer, past_district_rule boolean, payer text, method text, amount numeric, account text, fund text, description text, deposit text, deposit_status text)
language sql stable security definer set search_path = public as $$
  select * from _undeposited_receipts_rows() where (select finance_staff())
$$;

alter function stranded_deposits() rename to _stranded_deposits_rows;
create function stranded_deposits() returns table (id text, deposit_date date, period date, period_reason text, bank_account text, receipts integer, amount numeric)
language sql stable security definer set search_path = public as $$
  select * from _stranded_deposits_rows() where (select finance_staff())
$$;

alter function clearing_receipts() rename to _clearing_receipts_rows;
create function clearing_receipts() returns table (id text, received_on date, days_held integer, payer text, amount numeric, account text, fund text, description text, deposit text, deposit_status text)
language sql stable security definer set search_path = public as $$
  select * from _clearing_receipts_rows() where (select finance_staff())
$$;

alter function cash_not_in_a_bank_account() rename to _cash_not_in_a_bank_account_rows;
create function cash_not_in_a_bank_account() returns table (fund text, account uuid, account_key text, balance numeric)
language sql stable security definer set search_path = public as $$
  select * from _cash_not_in_a_bank_account_rows() where (select finance_staff())
$$;

alter function outstanding_checks(uuid, date) rename to _outstanding_checks_rows;
create function outstanding_checks(p_bank_account uuid, p_as_of date) returns table (entry text, entry_date date, description text, source text, amount numeric)
language sql stable security definer set search_path = public as $$
  select * from _outstanding_checks_rows(p_bank_account, p_as_of) where (select finance_staff())
$$;

alter function deposits_in_transit(uuid, date) rename to _deposits_in_transit_rows;
create function deposits_in_transit(p_bank_account uuid, p_as_of date) returns table (entry text, entry_date date, description text, source text, amount numeric)
language sql stable security definer set search_path = public as $$
  select * from _deposits_in_transit_rows(p_bank_account, p_as_of) where (select finance_staff())
$$;

alter function bank_line_candidates(bigint) rename to _bank_line_candidates_rows;
create function bank_line_candidates(p_line bigint) returns table (entry text, entry_date date, description text, source text, amount numeric, days_apart integer, reference_matches boolean, score integer, reason text)
language sql stable security definer set search_path = public as $$
  select * from _bank_line_candidates_rows(p_line) where (select finance_staff())
$$;

alter function bank_accounts_unreconciled(date) rename to _bank_accounts_unreconciled_rows;
create function bank_accounts_unreconciled(p_month date) returns table (bank_account uuid, key text, name text, last4 text, through date)
language sql stable security definer set search_path = public as $$
  select * from _bank_accounts_unreconciled_rows(p_month) where (select finance_staff())
$$;

alter function recurring_not_posted(date) rename to _recurring_not_posted_rows;
create function recurring_not_posted(p_month date) returns table (template text, name text)
language sql stable security definer set search_path = public as $$
  select * from _recurring_not_posted_rows(p_month) where (select finance_staff())
$$;

alter function period_blockers(date) rename to _period_blockers_rows;
create function period_blockers(p_month date) returns table (key text, count numeric, sentence text, link text)
language sql stable security definer set search_path = public as $$
  select * from _period_blockers_rows(p_month) where (select finance_staff())
$$;

alter function grant_budget_to_actual(text) rename to _grant_budget_to_actual_rows;
create function grant_budget_to_actual(p_grant text) returns table (object text, budget numeric, actual numeric, remaining numeric)
language sql stable security definer set search_path = public as $$
  select * from _grant_budget_to_actual_rows(p_grant) where (select app_staff('business_office', 'planning_funding'))
$$;

alter function period_checklist(date) rename to _period_checklist_all;
create function period_checklist(p_month date) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when (select finance_staff()) then _period_checklist_all(p_month)
              else jsonb_build_object('allowed', false, 'reason', 'The month-end checklist is read by the business office. Ask Accounts Payable for the figure you need.') end
$$;

alter function deposit_state(text) rename to _deposit_state_all;
create function deposit_state(p_deposit text) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when (select finance_staff()) then _deposit_state_all(p_deposit)
              else jsonb_build_object('allowed', false, 'reason', 'Deposits are read by the business office. Ask Accounts Payable about this one.') end
$$;

-- reconciliation_state answers a statement it cannot show with "error" (sign_reconciliation reads it), so the refusal does too
alter function reconciliation_state(text) rename to _reconciliation_state_all;
create function reconciliation_state(p_statement text) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when (select finance_staff()) then _reconciliation_state_all(p_statement)
              else jsonb_build_object('error', 'Bank reconciliations are read by the business office. Ask Accounts Payable about this statement.') end
$$;

-- match_bank_lines runs inside the statement import and in the demo seed, where nobody is signed in, so it reads the
-- candidates from the body itself. It also wrote its matches for any signed-in person who called it: a signed-in
-- caller is now finance staff or is refused. The rest is as written in 0094.
create or replace function match_bank_lines(p_statement text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l record; n int := 0; amb int := 0; none int := 0; cand record; c int;
begin
  if auth.uid() is not null and not finance_staff() then
    return jsonb_build_object('allowed', false, 'reason', 'Bank lines are matched by the business office. Ask Accounts Payable to match this statement.');
  end if;
  for l in select * from bank_lines where statement = p_statement and matched_entry is null loop
    select count(*) into c from _bank_line_candidates_rows(l.id) where amount = l.amount;
    if c = 1 then
      select * into cand from _bank_line_candidates_rows(l.id) where amount = l.amount;
      update bank_lines set matched_entry = cand.entry, match_kind = 'Automatic', matched_at = now()
       where id = l.id;
      n := n + 1;
    elsif c > 1 then amb := amb + 1;
    else none := none + 1;
    end if;
  end loop;
  return jsonb_build_object('matched', n, 'several_candidates', amb, 'no_candidate', none);
end $$;

select _hand_functions_to_app();
