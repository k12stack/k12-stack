-- 0219 Human Resource Stack: fixes from the CHRO review (docs/work-orders/2026-12-03-hr-chro-review.md).
--
-- 1. Misconduct reporting follows TEC Chapter 22A (SB 571, 89th Legislature, 2025), which replaced TEC 21.006.
--    The clock starts when the district becomes aware of the evidence, not at a finding, and it covers employees who
--    hold no certificate (reported to the commissioner, TEC 22A.052) as well as educators (reported to SBEC, 22A.051).
--    LEGAL REVIEW REQUIRED: the deadlines below were read from the enrolled bill and TEA's 2025-06-26 letter, not
--    from counsel. The district's attorney confirms them before a real district relies on this.
-- 2. An employment contract record (probationary, term, continuing, non-Chapter 21, at-will). Whether a suspension
--    or termination waits for the Board is read from it, instead of guessed from the position's certificate.
-- 3. Positions carry a subject and grade band, so a missing certificate can be ruled on under TEC 21.0032 (HB 2,
--    2025): allowed under a permit, waiver or the district's approved plan, or not allowed.
-- 4. A Do Not Hire Registry check (TEC 22A.151) is recorded and required before a hire. The offer letter no longer
--    says the affidavit is notarized; TEC 22A.055 asks for the agency's form.
-- 5. FMLA: an eligibility check (29 U.S.C. 2611(2)) when leave is requested, and the two notices (29 CFR 825.300).
-- 6. Settings that are choices get their list of choices.

-- ===========================================================================
-- 0. Which credentials are SBEC certificates
-- ===========================================================================
alter table credential_types add column if not exists sbec boolean not null default false;   -- issued under TEC ch. 21, subch. B
update credential_types set sbec = true where kind = 'Certificate' and (id ilike 'SBEC%' or basis ilike '%21.003%') and not sbec;

-- A new certificate type that cites TEC 21.003 starts as an SBEC certificate; HR can change it in the catalog.
create or replace function _hr_sbec_default() returns trigger language plpgsql set search_path = public as $$
begin
  if new.kind = 'Certificate' and (new.id ilike 'SBEC%' or new.basis ilike '%21.003%') then new.sbec := true; end if;
  return new;
end $$;
drop trigger if exists hr_sbec_default on credential_types;
create trigger hr_sbec_default before insert on credential_types for each row execute function _hr_sbec_default();

create or replace function mark_sbec_certificate(p_id text, p_sbec boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.catalog.save', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  update credential_types set sbec = coalesce(p_sbec, false) where id = p_id;
  if not found then return refuse('people.catalog.save', 'No credential type ' || coalesce(p_id, '') || '.', p_id); end if;
  return a;
end $$;

create or replace function hr_setting_bool(p_key text, p_default boolean) returns boolean
language sql stable set search_path = public as $$
  select coalesce((select (value #>> '{}')::boolean from settings where key = p_key and org_id = current_org()), p_default)
$$;

-- ===========================================================================
-- 1. Employment contracts
-- ===========================================================================
create table employment_contracts (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  contract_type text not null check (contract_type in ('Probationary', 'Term', 'Continuing', 'Non-Chapter 21', 'At-will')),
  starts date not null,
  ends date,
  board_date date,                 -- the meeting that approved it
  board_action text,               -- the agenda item or minute reference
  note text,
  entered_by uuid references people(id) deferrable,
  created_at timestamptz not null default now(),
  check (ends is null or ends >= starts)
);
select _org_table('employment_contracts');
create unique index employment_contracts_start on employment_contracts (person, starts);
select _legal_hold_guard_on('employment_contracts');
create policy hr_read on employment_contracts for select to authenticated using (hr_can_see(person));
grant select on employment_contracts to authenticated;

insert into authority_rules (org_id, action, role_min, note)
select o.id, r.action, r.role_min, r.note
from organizations o cross join (values
  ('people.contract.save', 'Manager', 'Record an employment contract; never your own'),
  ('people.misconduct.report', 'Specialist', 'Start the misconduct reporting clock and record that the report was filed')
) as r(action, role_min, note)
where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.action);

-- Probationary, term and continuing contracts are the Chapter 21 contracts (TEC ch. 21, subchs. C, D, E).
create or replace function save_contract(p_person uuid, p_type text, p_starts date, p_ends date default null,
  p_board_date date default null, p_board_action text default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; cid uuid;
begin
  a := authorize('people.contract.save', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_type is null or p_type not in ('Probationary', 'Term', 'Continuing', 'Non-Chapter 21', 'At-will') then
    return refuse('people.contract.save', 'Type is Probationary, Term, Continuing, Non-Chapter 21 or At-will.', p_type);
  end if;
  if not exists (select 1 from hr_employees where person = p_person and status <> 'Terminated') then
    return refuse('people.contract.save', 'Only a current employee has a contract.', null);
  end if;
  if p_starts is null then return refuse('people.contract.save', 'Enter the day the contract starts.', null); end if;
  if p_ends is not null and p_ends < p_starts then return refuse('people.contract.save', 'The contract can''t end before it starts.', null); end if;
  if p_type in ('Probationary', 'Term') and p_ends is null then
    return refuse('people.contract.save', 'A probationary or term contract has an end date.', p_type);
  end if;
  update employment_contracts set ends = p_starts - 1
   where person = p_person and starts < p_starts and (ends is null or ends >= p_starts);
  insert into employment_contracts (person, contract_type, starts, ends, board_date, board_action, note, entered_by)
  values (p_person, p_type, p_starts, p_ends, p_board_date, nullif(trim(p_board_action), ''), nullif(trim(p_note), ''), current_person_id())
  on conflict (person, starts) do update set contract_type = excluded.contract_type, ends = excluded.ends,
    board_date = excluded.board_date, board_action = excluded.board_action, note = excluded.note, entered_by = excluded.entered_by
  returning id into cid;
  return a || jsonb_build_object('id', cid);
end $$;

-- The contract in force today. With none recorded, the old guess stands in (the position requires an SBEC
-- certificate) so that pay is never docked without the Board by mistake, and the answer says it was a guess.
create or replace function _hr_contract(p_person uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select jsonb_build_object('recorded', true, 'type', c.contract_type, 'chapter_21', c.contract_type in ('Probationary', 'Term', 'Continuing'))
       from employment_contracts c where c.person = p_person and c.starts <= current_date and (c.ends is null or c.ends >= current_date)
      order by c.starts desc limit 1),
    jsonb_build_object('recorded', false, 'type', null, 'chapter_21', exists (
      select 1 from position_assignments a join positions p on p.id = a.position
        join credential_types t on t.org_id = p.org_id and t.id = p.credential_type
       where a.person = p_person and a.starts <= current_date and (a.ends is null or a.ends >= current_date) and t.sbec)))
$$;

create or replace function _er_contract_employee(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select (_hr_contract(p_person) ->> 'chapter_21')::boolean
$$;

-- ===========================================================================
-- 2. Certification for foundation subjects (TEC 21.0032)
-- ===========================================================================
alter table positions add column if not exists subject_area text
  check (subject_area in ('Elementary, all subjects', 'Reading and language arts', 'Mathematics', 'Science', 'Social studies', 'Other'));
alter table positions add column if not exists grade_band text check (grade_band in ('K-5', '6-8', '9-12'));
alter table position_assignments add column if not exists cert_exception text
  check (cert_exception in ('School district teaching permit (TEC 21.055)', 'Commissioner waiver (TEC 7.056)'));
alter table position_assignments add column if not exists cert_exception_until date;
alter table position_assignments add column if not exists cert_exception_note text;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'hr_cert_delay_plan', 'false'::jsonb,
  'TEC 21.0032 (HB 2, 2025). A district whose plan the commissioner approved may delay the certification requirement for foundation subjects. Turn this on only with the approval in hand.',
  'Human Resources', 'The commissioner approved our plan to delay certification',
  'When on, a foundation-subject teacher without the certificate shows as allowed under the plan instead of not allowed.',
  'boolean', 'department:human_resources'
from organizations o on conflict do nothing;

create or replace function set_position_subject(p_code text, p_subject text, p_grade_band text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.position.save', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nullif(p_subject, '') is not null and p_subject not in ('Elementary, all subjects', 'Reading and language arts', 'Mathematics', 'Science', 'Social studies', 'Other') then
    return refuse('people.position.save', 'Subject is Elementary (all subjects), Reading and language arts, Mathematics, Science, Social studies or Other.', p_subject);
  end if;
  if nullif(p_grade_band, '') is not null and p_grade_band not in ('K-5', '6-8', '9-12') then
    return refuse('people.position.save', 'Grades are K-5, 6-8 or 9-12.', p_grade_band);
  end if;
  update positions set subject_area = nullif(p_subject, ''), grade_band = nullif(p_grade_band, '') where code = p_code;
  if not found then return refuse('people.position.save', 'No position ' || coalesce(p_code, '') || '.', p_code); end if;
  return a;
end $$;

-- A permit or waiver belongs to the person in the position, so it sits on the assignment and ends with it.
create or replace function record_cert_exception(p_position_code text, p_exception text, p_until date default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; aid uuid;
begin
  a := authorize('people.position.save', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nullif(p_exception, '') is not null and p_exception not in ('School district teaching permit (TEC 21.055)', 'Commissioner waiver (TEC 7.056)') then
    return refuse('people.position.save', 'Record a school district teaching permit (TEC 21.055) or a commissioner waiver (TEC 7.056).', p_exception);
  end if;
  if nullif(p_exception, '') is not null and coalesce(trim(p_note), '') = '' then
    return refuse('people.position.save', 'Say where the permit or waiver is on file (the board action or the approval).', p_position_code);
  end if;
  select x.id into aid from position_assignments x join positions p on p.id = x.position where p.code = p_position_code and x.ends is null;
  if aid is null then return refuse('people.position.save', 'Nobody holds position ' || coalesce(p_position_code, '') || '.', p_position_code); end if;
  update position_assignments set cert_exception = nullif(p_exception, ''), cert_exception_until = case when nullif(p_exception, '') is not null then p_until end,
    cert_exception_note = case when nullif(p_exception, '') is not null then trim(p_note) end where id = aid;
  return a;
end $$;

-- cert_status says what a missing certificate means. "Not allowed" is only the case the law names outright:
-- K-5 reading and mathematics from 2026-2027. Other foundation subjects phase in later, so they say "Check".
create or replace view position_status with (security_invoker = true) as
select pos.id, pos.code, pos.title, pos.status, pos.fte, pos.pay_grade, pos.calendar_code, pos.department_id,
  pos.campus, pos.account, pos.credential_type, t.name as credential, pos.reports_to,
  a.person as holder, h.full_name as holder_name, a.starts as holder_since,
  m.missing as missing_credential,
  pos.subject_area, pos.grade_band, a.cert_exception, a.cert_exception_until,
  case when not m.missing then null
       when a.cert_exception is not null and (a.cert_exception_until is null or a.cert_exception_until >= current_date) then 'Allowed'
       when pos.subject_area is null then 'Check'
       when pos.subject_area = 'Other' then 'Check'
       when hr_setting_bool('hr_cert_delay_plan', false) then 'Allowed'
       when pos.grade_band = 'K-5' and pos.subject_area in ('Elementary, all subjects', 'Reading and language arts', 'Mathematics') then 'Not allowed'
       else 'Check' end as cert_status,
  case when not m.missing then null
       when a.cert_exception is not null and (a.cert_exception_until is null or a.cert_exception_until >= current_date) then a.cert_exception
       when pos.subject_area is null then 'Set the subject and grades on this position so the rule can be applied.'
       when pos.subject_area = 'Other' then 'Not a foundation subject. A permit, waiver or the district''s innovation plan may cover it (TEC 21.003).'
       when hr_setting_bool('hr_cert_delay_plan', false) then 'The commissioner approved the district''s plan to delay (TEC 21.0032).'
       when pos.grade_band = 'K-5' and pos.subject_area in ('Elementary, all subjects', 'Reading and language arts', 'Mathematics')
         then 'K-5 reading and mathematics teachers must hold the certificate from 2026-2027 (TEC 21.0032). Record a permit or waiver, or reassign.'
       else 'A foundation subject. The certificate requirement phases in by school year (TEC 21.0032); check the year for this subject and grade.' end as cert_reason
from positions pos
left join credential_types t on t.org_id = pos.org_id and t.id = pos.credential_type
left join position_assignments a on a.position = pos.id and a.ends is null
left join people h on h.id = a.person
cross join lateral (select (a.person is not null and pos.credential_type is not null and not exists (
     select 1 from employee_credentials c where c.person = a.person and c.credential_type = pos.credential_type
       and (c.expires is null or c.expires >= current_date))) as missing) m;

-- ===========================================================================
-- 3. The Do Not Hire Registry (TEC 22A.151)
-- ===========================================================================
create table registry_checks (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  checked_on date not null,
  result text not null check (result in ('Not listed', 'Listed')),
  entered_by uuid references people(id) deferrable,
  created_at timestamptz not null default now()
);
select _org_table('registry_checks');
create index registry_checks_person on registry_checks (person, checked_on desc);
select _legal_hold_guard_on('registry_checks');
create policy hr_read on registry_checks for select to authenticated using ((select hr_staff()));   -- HR only
grant select on registry_checks to authenticated;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'hr_registry_check_days', '0'::jsonb,
  'District practice. TEC 22A.151 bars hiring a person on the registry; how recent the check must be is the district''s choice.',
  'Human Resources', 'A registry check must be this recent to hire (0 = any)',
  'Days before the hire is recorded. 0 accepts any check on file that found the person not listed.',
  'number', 'department:human_resources', 0, 365
from organizations o on conflict do nothing;

create or replace function record_registry_check(p_person uuid, p_checked_on date, p_result text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; rid uuid;
begin
  a := authorize('people.clearance.record', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_result is null or p_result not in ('Not listed', 'Listed') then
    return refuse('people.clearance.record', 'Record Not listed or Listed.', p_result);
  end if;
  if p_checked_on is null or p_checked_on > current_date then
    return refuse('people.clearance.record', 'Enter the date you checked the registry (not a future date).', p_result);
  end if;
  if not exists (select 1 from people where id = p_person) then return refuse('people.clearance.record', 'No such person.', null); end if;
  insert into registry_checks (person, checked_on, result, entered_by) values (p_person, p_checked_on, p_result, current_person_id()) returning id into rid;
  if p_result = 'Not listed' then
    update onboarding_items set done_at = now(), done_by = current_person_id(), note = 'Not listed ' || p_checked_on
     where person = p_person and item_key = 'registry' and done_at is null;
    return a || jsonb_build_object('id', rid);
  end if;
  return a || jsonb_build_object('id', rid, 'warning',
    'A person on the registry can''t be hired, and a current employee who is listed must be discharged (TEC 22A.151). Tell the Superintendent today.');
end $$;

-- Hire someone into a vacant position. The clearance (TEC 22.0831, 22.0833) and the registry check (TEC 22A.151)
-- must be on file. A missing certificate doesn't block the hire, because permits and waivers exist, but the answer
-- says what the law requires for the position (TEC 21.003, 21.0032).
create or replace function hire_employee(p_person uuid, p_position_code text, p_starts date,
  p_employment_type text default 'Full time', p_pay_type text default 'Salaried', p_flsa text default 'Exempt')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; pos positions; warn text; ev bigint; valid int := hr_setting_int('hr_clearance_valid_days', 0);
  reg_days int := hr_setting_int('hr_registry_check_days', 0); reg registry_checks;
begin
  a := authorize('people.employee.hire', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from people where id = p_person and active) then
    return refuse('people.employee.hire', 'Add the person in Core › People first.', p_position_code);
  end if;
  if (select level from people where id = p_person) = 6 then
    return refuse('people.employee.hire', 'The System Architect account isn''t an employee. Hire the person''s own staff record.', p_position_code);
  end if;
  select * into pos from positions where code = p_position_code;
  if not found then return refuse('people.employee.hire', 'No position ' || p_position_code || '.', p_position_code); end if;
  if pos.status <> 'Vacant' then
    return refuse('people.employee.hire', format('Position %s is %s. Only a vacant position can be filled.', pos.code, lower(pos.status)), p_position_code);
  end if;
  if p_starts is null then return refuse('people.employee.hire', 'Enter the start date.', p_position_code); end if;
  if not exists (select 1 from background_checks b where b.person = p_person and b.result = 'Cleared'
      and b.checked_on <= p_starts and (valid = 0 or b.checked_on >= p_starts - valid)) then
    return refuse('people.employee.hire', 'A cleared fingerprint check must be on file before the start date (TEC 22.0831, 22.0833). Record the clearance first.', p_position_code);
  end if;
  select * into reg from registry_checks where person = p_person order by checked_on desc, created_at desc limit 1;
  if reg.id is null then
    return refuse('people.employee.hire', 'Check the Do Not Hire Registry and record the result in Clearances before hiring (TEC 22A.151).', p_position_code);
  end if;
  if reg.result = 'Listed' then
    return refuse('people.employee.hire', 'This person is on the Do Not Hire Registry and can''t be hired (TEC 22A.151).', p_position_code);
  end if;
  if reg_days > 0 and reg.checked_on < current_date - reg_days then
    return refuse('people.employee.hire', format('The registry check is from %s. District practice asks for one in the last %s days; check again and record it (TEC 22A.151).',
      to_char(reg.checked_on, 'FMMon FMDD, YYYY'), reg_days), p_position_code);
  end if;
  if pos.credential_type is not null and not exists (select 1 from employee_credentials c where c.person = p_person
      and c.credential_type = pos.credential_type and (c.expires is null or c.expires >= p_starts)) then
    warn := format('This position requires %s (TEC 21.003). None is on file; the position will show as missing a credential until one is entered.',
      (select name from credential_types where id = pos.credential_type))
      || case when pos.grade_band = 'K-5' and pos.subject_area in ('Elementary, all subjects', 'Reading and language arts', 'Mathematics') and not hr_setting_bool('hr_cert_delay_plan', false)
           then ' K-5 reading and mathematics teachers must hold the certificate from 2026-2027 (TEC 21.0032): record a permit or waiver in Positions, or this assignment is not allowed.'
           else '' end;
  end if;

  insert into hr_employees (person, hire_date, employment_type, pay_type, flsa, status, created_by)
  values (p_person, p_starts, p_employment_type, p_pay_type, p_flsa, 'Active', current_person_id())
  on conflict (person) do update set status = 'Active', last_day = null,
    hire_date = case when hr_employees.status = 'Terminated' then excluded.hire_date else hr_employees.hire_date end,
    employment_type = excluded.employment_type, pay_type = excluded.pay_type, flsa = excluded.flsa;
  insert into position_assignments (position, person, starts, created_by) values (pos.id, p_person, p_starts, current_person_id());
  update positions set status = 'Filled' where id = pos.id;
  if exists (select 1 from onboarding_templates where id = 'new_hire') then perform _hr_onboard(p_person, 'new_hire', p_starts); end if;
  update onboarding_items set done_at = now(), done_by = current_person_id(), note = 'Not listed ' || reg.checked_on
   where person = p_person and item_key = 'registry' and done_at is null;
  ev := _publish('people.employee.hired', jsonb_build_object('person', p_person, 'employee_id', (select employee_id from people where id = p_person),
    'position', pos.code, 'starts', p_starts, 'employment_type', p_employment_type, 'pay_type', p_pay_type, 'flsa', p_flsa,
    'account', pos.account), null);
  return a || jsonb_build_object('event', ev, 'warning', warn);
end $$;

-- The roster gains the contract in force and the latest registry check (HR sees the check; others see nothing).
create or replace view hr_roster with (security_invoker = true) as
select e.person, p.full_name, employee_id_of(p.id) as employee_id, p.title, e.hire_date, e.employment_type, e.pay_type, e.flsa, e.status, e.last_day,
  pos.code as position_code, pos.title as position_title, pos.campus, pos.calendar_code,
  hr_supervisor(e.person) as supervisor,
  (select count(*) from employee_credentials c where c.person = e.person
     and c.expires is not null and c.expires < current_date + hr_setting_int('hr_credential_warn_days', 90)) as credentials_due,
  (select max(b.checked_on) from background_checks b where b.person = e.person and b.result = 'Cleared') as cleared_on,
  (select count(*) from onboarding_items o where o.person = e.person and o.done_at is null) as onboarding_open,
  k.contract_type, k.starts as contract_starts, k.ends as contract_ends,
  (select max(r.checked_on) from registry_checks r where r.person = e.person and r.result = 'Not listed') as registry_checked_on
from hr_employees e
join people p on p.id = e.person
left join lateral (select x.position from position_assignments x where x.person = e.person and x.ends is null order by x.starts desc limit 1) a on true
left join positions pos on pos.id = a.position
left join lateral (select c.contract_type, c.starts, c.ends from employment_contracts c
   where c.person = e.person and c.starts <= current_date and (c.ends is null or c.ends >= current_date) order by c.starts desc limit 1) k on true;

-- The offer letter: TEC 22A.055 asks for the affidavit on the agency's form. It doesn't say notarized.
update doc_templates set body = replace(body, 'the notarized or sworn pre-employment affidavit (TEC 22A.055)',
    'the pre-employment affidavit on the Texas Education Agency''s form (TEC 22A.055)')
 where key = 'offer_letter' and position('the notarized or sworn pre-employment affidavit (TEC 22A.055)' in body) > 0;
do $$
declare def text;
begin
  select pg_get_functiondef('ensure_hiring_defaults()'::regprocedure) into def;
  def := replace(def, E'\r', '');
  if def is null then raise exception 'hr review: ensure_hiring_defaults is missing; update this migration'; end if;
  if position('the notarized or sworn pre-employment affidavit (TEC 22A.055)' in def) > 0 then
    execute replace(def, 'the notarized or sworn pre-employment affidavit (TEC 22A.055)',
      'the pre-employment affidavit on the Texas Education Agency''''s form (TEC 22A.055)');
  end if;
end $$;

-- ===========================================================================
-- 4. Misconduct reporting (TEC 22A.051, 22A.052)
-- ===========================================================================
alter table er_cases add column if not exists report_track text check (report_track in ('48 hours', '7 business days'));
alter table er_cases add column if not exists report_to text check (report_to in ('SBEC', 'TEA'));
alter table er_cases add column if not exists aware_at timestamptz;               -- when the campus first knew of the evidence
alter table er_cases add column if not exists superintendent_told_at timestamptz;
alter table er_cases add column if not exists report_due_at timestamptz;
alter table er_cases add column if not exists reported_at timestamptz;
alter table er_cases add column if not exists reported_by uuid references people(id) deferrable;

-- Reports started under the old rule keep their date.
update er_cases set report_track = '7 business days', report_to = 'SBEC',
    report_due_at = (sbec_report_due + 1)::timestamp at time zone 'America/Chicago'
 where sbec_report_due is not null and report_track is null;

-- An educator (holds an SBEC certificate) is reported to SBEC; anyone else to the commissioner at TEA.
create or replace function _er_report_to(p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when exists (select 1 from employee_credentials c join credential_types t on t.org_id = c.org_id and t.id = c.credential_type
    where c.person = p_person and t.sbec) then 'SBEC' else 'TEA' end
$$;

create or replace function _er_superintendent() returns uuid language sql stable security definer set search_path = public as $$
  select coalesce((select head_person from org_units where kind = 'superintendent' and head_person is not null limit 1),
    (select id from people where level = 5 and active order by created_at limit 1))
$$;

create or replace function _er_start_report(p_case uuid, p_track text, p_aware_at timestamptz default null) returns timestamptz
language plpgsql security definer set search_path = public as $$
declare c er_cases; who text; v_due timestamptz; tz text := _hr_tz(); cite text; body text;
begin
  select * into c from er_cases where id = p_case and kind = 'Investigation';
  if not found or c.reported_at is not null then return null; end if;
  if c.report_track = '48 hours' or c.report_track = p_track then return c.report_due_at; end if;   -- never loosen a clock that is running
  who := _er_report_to(c.person);
  if p_track = '48 hours' then
    v_due := now() + interval '48 hours';
    cite := case who when 'SBEC' then 'TEC 22A.051(d)(2)' else 'TEC 22A.052(e)' end;
    body := format('There is evidence of abuse or another unlawful act with a student or minor, a romantic or sexual relationship, inappropriate communication, or a failure to keep appropriate boundaries. The superintendent reports to %s within 48 hours of learning of it (%s). The clock started when the district learned of the evidence. It doesn''t wait for the investigation to finish, and the investigation continues even if the employee resigns. If child abuse or neglect is suspected, the separate report under Family Code 261.101 is also required. Record the filing in the case.',
      case who when 'SBEC' then 'the State Board for Educator Certification' else 'the commissioner of education (TEA)' end, cite);
  else
    v_due := (_er_add_business_days(current_date, 7) + 1)::timestamp at time zone tz;
    cite := 'TEC 22A.051(d)(1)';
    body := 'An educator left the district (terminated or resigned) and there is evidence of misconduct listed in TEC 22A.051(a)(2). The superintendent reports to the State Board for Educator Certification within seven business days of learning of it (TEC 22A.051(d)(1)). Record the filing in the case.';
  end if;
  update er_cases set report_track = p_track, report_to = who, aware_at = coalesce(aware_at, p_aware_at, now()), superintendent_told_at = now(),
    report_due_at = v_due, sbec_report_due = (v_due at time zone tz)::date where id = p_case;
  perform _er_note(p_case, 'Step', format('Report to %s due %s (%s).', who, to_char(v_due at time zone tz, 'FMMon FMDD, YYYY FMHH12:MI AM'), cite)
    || case when p_track = '48 hours' and coalesce(p_aware_at, now()) < now() - interval '48 hours'
         then format(' The campus knew on %s. A principal tells the superintendent within 48 hours of learning of the evidence (TEC 22A.051(c)(2), 22A.052(d)).',
           to_char(p_aware_at at time zone tz, 'FMMon FMDD, YYYY')) else '' end, false);
  perform _er_task('report:' || p_case || ':' || p_track, format('%s: report to %s by %s', c.case_no, who, to_char(v_due at time zone tz, 'FMMon FMDD FMHH12:MI AM')),
    body, (v_due at time zone tz)::date, array[_er_superintendent(), _er_hr_head()], 'people.investigation.report_due',
    jsonb_build_object('case', p_case, 'due', v_due, 'report_to', who, 'track', p_track));
  return v_due;
end $$;

drop function if exists open_investigation(uuid, text, text, text, uuid, boolean);
create or replace function open_investigation(p_subject uuid, p_allegation text, p_title text, p_summary text,
  p_complainant uuid default null, p_involves_student boolean default false, p_student_harm boolean default false,
  p_aware_at timestamptz default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; cid uuid; no text; v_due timestamptz;
begin
  a := authorize('people.er.open', 'human_resources', null, array[p_subject]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_title), '') = '' or coalesce(trim(p_summary), '') = '' then return refuse('people.er.open', 'Say what is alleged.', null); end if;
  if p_aware_at is not null and p_aware_at > now() then return refuse('people.er.open', 'The day the campus learned of it can''t be in the future.', null); end if;
  no := _er_case_no();
  insert into er_cases (case_no, kind, person, title, summary, status, opened_by, allegation, complainant, involves_student, due, aware_at)
  values (no, 'Investigation', p_subject, trim(p_title), trim(p_summary), 'New', current_person_id(), p_allegation, p_complainant,
    coalesce(p_involves_student, false) or coalesce(p_student_harm, false), current_date + _er_setting('hr_investigation_days', 30),
    case when coalesce(p_student_harm, false) then coalesce(p_aware_at, now()) end)
  returning id into cid;
  perform _er_note(cid, 'Note', 'Opened.' || case when p_involves_student or p_student_harm then ' A student is involved; the student is not named here.' else '' end, false);
  perform _publish('people.investigation.opened', jsonb_build_object('case', cid, 'allegation', p_allegation), null);
  if coalesce(p_student_harm, false) then v_due := _er_start_report(cid, '48 hours', coalesce(p_aware_at, now())); end if;
  return jsonb_build_object('allowed', true, 'id', cid, 'case_no', no, 'report_due_at', v_due, 'report_to', case when v_due is not null then _er_report_to(p_subject) end);
end $$;

-- Evidence of harm to a student that turns up after the case is open starts the same 48-hour clock.
create or replace function flag_misconduct_evidence(p_id uuid, p_aware_at timestamptz default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c er_cases; me uuid := current_person_id(); a jsonb; v_due timestamptz;
begin
  select * into c from er_cases where id = p_id and kind = 'Investigation';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such investigation.'); end if;
  if me is not null and c.assigned_to = me and me <> c.person then
    perform write_audit('people.misconduct.report', 'Allowed', c.case_no || ' (investigator)');
  else
    a := authorize('people.misconduct.report', 'human_resources', null, array[c.person]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if c.reported_at is not null then return refuse('people.misconduct.report', 'The report for this case is already filed.', c.case_no); end if;
  if c.report_track = '48 hours' then return refuse('people.misconduct.report', 'The 48-hour clock is already running for this case.', c.case_no); end if;
  if p_aware_at is not null and p_aware_at > now() then return refuse('people.misconduct.report', 'The day the campus learned of it can''t be in the future.', c.case_no); end if;
  update er_cases set involves_student = true where id = p_id;
  v_due := _er_start_report(p_id, '48 hours', coalesce(p_aware_at, now()));
  return jsonb_build_object('allowed', true, 'report_due_at', v_due, 'report_to', _er_report_to(c.person));
end $$;

-- HR, the chief over HR or the Superintendent records that the report was filed, and when.
create or replace function record_misconduct_report(p_id uuid, p_reported_at timestamptz default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c er_cases; me uuid := current_person_id(); a jsonb; v_at timestamptz := coalesce(p_reported_at, now());
begin
  select * into c from er_cases where id = p_id and kind = 'Investigation';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such investigation.'); end if;
  if me is not null and me <> c.person and me = _er_superintendent() then
    perform write_audit('people.misconduct.report', 'Allowed', c.case_no || ' (superintendent)');
  else
    a := authorize('people.misconduct.report', 'human_resources', null, array[c.person]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if c.report_track is null then return refuse('people.misconduct.report', 'No report is due on this case.', c.case_no); end if;
  if c.reported_at is not null then return refuse('people.misconduct.report', 'The report is already recorded.', c.case_no); end if;
  if v_at > now() then return refuse('people.misconduct.report', 'Enter when the report was filed (not a future time).', c.case_no); end if;
  if coalesce(trim(p_note), '') = '' then return refuse('people.misconduct.report', 'Give the confirmation or reference from the filing.', c.case_no); end if;
  update er_cases set reported_at = v_at, reported_by = me where id = p_id;
  perform _er_note(p_id, 'Step', format('Reported to %s on %s%s. %s', c.report_to, to_char(v_at at time zone _hr_tz(), 'FMMon FMDD, YYYY FMHH12:MI AM'),
    case when v_at > c.report_due_at then ', after the deadline' else '' end, trim(p_note)), false);
  perform _publish('people.investigation.reported', jsonb_build_object('case', p_id, 'report_to', c.report_to, 'late', v_at > c.report_due_at), null);
  return jsonb_build_object('allowed', true, 'late', v_at > c.report_due_at);
end $$;

-- A finding no longer starts the clock. A substantiated finding against an educator with no report running asks HR
-- to decide, because the seven-business-day report follows a termination or resignation (TEC 22A.051(a)(2), (a)(3)).
create or replace function record_finding(p_id uuid, p_finding text, p_summary text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c er_cases; me uuid := current_person_id();
begin
  select * into c from er_cases where id = p_id and kind = 'Investigation';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such investigation.'); end if;
  if c.assigned_to is distinct from me then return refuse('people.er.finding', 'The assigned investigator records the finding.', null); end if;
  if p_finding not in ('Substantiated', 'Not substantiated', 'Inconclusive') or coalesce(trim(p_summary), '') = '' then
    return refuse('people.er.finding', 'Substantiated, not substantiated or inconclusive, with the reasons.', null);
  end if;
  update er_cases set finding = p_finding, status = 'Finding made', outcome = trim(p_summary) where id = p_id;
  perform _er_note(p_id, 'Decision', p_finding || ': ' || trim(p_summary), false);
  if p_finding = 'Substantiated' and c.report_track is null and c.reported_at is null then
    perform _er_task('reportcheck:' || p_id, c.case_no || ': decide whether a misconduct report is due',
      'The finding is substantiated and no report is running. If there is evidence of harm to a student (abuse, a romantic or sexual relationship, inappropriate communication, or a failure to keep boundaries), start the 48-hour report from the case now (TEC 22A.051(d)(2), 22A.052(e)). If an educator is terminated or resigns with evidence of other misconduct listed in TEC 22A.051(a)(2), the report is due within seven business days (TEC 22A.051(d)(1)); the system starts that clock when the separation is recorded.',
      current_date + 1, array[_er_hr_head()], 'people.investigation.report_check', jsonb_build_object('case', p_id));
  end if;
  perform _publish('people.investigation.finding', jsonb_build_object('case', p_id, 'finding', p_finding), null);
  return jsonb_build_object('allowed', true, 'report_due_at', c.report_due_at, 'report_decision_needed', p_finding = 'Substantiated' and c.report_track is null);
end $$;

create or replace view er_case_status with (security_invoker = true) as
select c.id, c.case_no, c.kind, c.person, p.full_name, employee_id_of(p.id) as employee_id, c.title, c.status, c.opened_on, c.due, c.closed_on,
  c.assigned_to, a.full_name as assigned_name, c.category, c.step, _er_step_name(c.step) as step_name, c.days_suspended, c.dock_amount,
  c.board_action, c.expires_on, c.acknowledged_at, c.allegation, c.involves_student, c.finding, c.sbec_report_due, c.event_date,
  c.level, c.untimely, c.basis, c.granted, c.review_on, c.outcome,
  (c.due < current_date and c.closed_on is null and c.status not in ('Finding made', 'Decided', 'Issued', 'Acknowledged')) as overdue,
  c.report_track, c.report_to, c.aware_at, c.report_due_at, c.reported_at,
  (c.report_due_at is not null and c.reported_at is null and c.report_due_at < now()) as report_overdue
from er_cases c join people p on p.id = c.person left join people a on a.id = c.assigned_to;

-- The hourly sweep: start the seven-business-day clock when an educator under investigation has left, and chase a
-- report that is past its deadline.
create or replace function hr_misconduct_sweep() returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; n_start int := 0; n_late int := 0;
begin
  if current_org() is null then return jsonb_build_object('skipped', 'no organization'); end if;
  for r in select c.id from er_cases c join hr_employees e on e.person = c.person
      where c.kind = 'Investigation' and c.report_track is null and c.reported_at is null and e.status = 'Terminated'
        and coalesce(c.finding, '') <> 'Not substantiated' and _er_report_to(c.person) = 'SBEC' loop
    if _er_start_report(r.id, '7 business days') is not null then n_start := n_start + 1; end if;
  end loop;
  for r in select * from er_cases where kind = 'Investigation' and report_due_at < now() and reported_at is null loop
    if _er_task('reportlate:' || r.id, r.case_no || ': the misconduct report is past due',
      format('The report to %s was due %s. File it now and record the filing in the case (TEC 22A.051, 22A.052).', r.report_to,
        to_char(r.report_due_at at time zone _hr_tz(), 'FMMon FMDD FMHH12:MI AM')),
      current_date, array[_er_superintendent(), _er_hr_head()], 'people.investigation.report_overdue', jsonb_build_object('case', r.id)) then n_late := n_late + 1; end if;
  end loop;
  return jsonb_build_object('reports_started', n_start, 'reports_late', n_late);
end $$;

do $$
declare def text;
begin
  select pg_get_functiondef('sweep_all_organizations()'::regprocedure) into def;
  def := replace(def, E'\r', '');
  if def is null or position('hr_relations_sweep()' in def) = 0 then raise exception 'hr review: sweep_all_organizations changed; update this migration'; end if;
  if position('hr_misconduct_sweep()' in def) = 0 then
    execute replace(def, 'hr_relations_sweep()', 'hr_relations_sweep(), ''misconduct'', hr_misconduct_sweep()');
  end if;
end $$;

-- ===========================================================================
-- 5. Family and medical leave: eligibility and notices
-- ===========================================================================
alter table absences add column if not exists fml_eligible boolean;        -- null: someone has to look
alter table absences add column if not exists fml_basis jsonb;
alter table absences add column if not exists fml_notice_due date;         -- eligibility notice, 29 CFR 825.300(b)
alter table absences add column if not exists fml_notice_sent date;
alter table absences add column if not exists fml_designation_sent date;   -- designation notice, 29 CFR 825.300(d)

-- 12 months of service and 1,250 hours worked in the 12 months before the leave (29 U.S.C. 2611(2)(A)).
-- Hours come from approved and open timesheets. Staff who don't clock in have no hours on record, so the answer
-- says a person has to confirm it (29 CFR 825.110(c)(3)).
create or replace function _hr_fmla(p_person uuid, p_on date) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e hr_employees; months int; hours numeric; tracked boolean; ok boolean; lines text[] := '{}';
begin
  select * into e from hr_employees where person = p_person;
  if not found then return jsonb_build_object('eligible', null, 'lines', jsonb_build_array('No employment record.')); end if;
  months := (extract(year from age(p_on, e.hire_date)) * 12 + extract(month from age(p_on, e.hire_date)))::int;
  tracked := exists (select 1 from timesheets t where t.person = p_person);
  select coalesce(sum(t.minutes_worked), 0) / 60 into hours from timesheets t
   where t.person = p_person and t.week_start >= p_on - 365 and t.week_start < p_on;
  lines := lines || format('Hired %s: %s months of service on %s. 12 are needed (29 U.S.C. 2611(2)(A)(i)).%s',
    to_char(e.hire_date, 'FMMon FMDD, YYYY'), months, to_char(p_on, 'FMMon FMDD, YYYY'),
    case when months < 12 then ' Count earlier service with the district too if the employee was rehired.' else '' end);
  if tracked then
    lines := lines || format('%s hours on timesheets in the 12 months before. 1,250 are needed (29 U.S.C. 2611(2)(A)(ii)).', trim_scale(round(hours, 1)));
  else
    lines := lines || 'No timesheets: this employee doesn''t clock in. A full-time teacher is treated as meeting the 1,250 hours unless the district''s records show otherwise (29 CFR 825.110(c)(3)). Confirm it for anyone part time.'::text;
  end if;
  -- Under 12 months: not eligible, unless an earlier assignment shows a rehire, which a person has to count.
  ok := case when months < 12 then
               case when exists (select 1 from position_assignments a where a.person = p_person and a.starts < e.hire_date) then null else false end
             when tracked then hours >= 1250
             when e.employment_type = 'Full time' then true
             else null end;
  return jsonb_build_object('eligible', ok, 'months', months, 'hours', case when tracked then round(hours, 1) end, 'hours_tracked', tracked, 'lines', to_jsonb(lines));
end $$;

create or replace function fmla_eligibility(p_person uuid, p_on date default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not hr_can_see(p_person) then return jsonb_build_object('allowed', false, 'reason', 'Only HR, the employee and their supervisors see this.'); end if;
  return jsonb_build_object('allowed', true) || _hr_fmla(p_person, coalesce(p_on, current_date));
end $$;

create or replace function _hr_fml_stamp() returns trigger language plpgsql security definer set search_path = public as $$
declare f jsonb;
begin
  if new.leave_type = 'FML' and new.fml_notice_due is null then   -- a copied row (a sandbox) keeps what it had
    perform set_config('k12.fml_new', new.id::text, true);
    f := _hr_fmla(new.person, new.starts);
    new.fml_eligible := (f ->> 'eligible')::boolean;
    new.fml_basis := f;
    new.fml_notice_due := _er_add_business_days(current_date, 5);
  end if;
  return new;
end $$;
drop trigger if exists hr_fml_stamp on absences;
create trigger hr_fml_stamp before insert on absences for each row execute function _hr_fml_stamp();

create or replace function _hr_fml_task() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.leave_type = 'FML' and current_setting('k12.fml_new', true) = new.id::text then
    perform _er_task('fmlnotice:' || new.id, 'Family and medical leave: send the eligibility notice by ' || to_char(new.fml_notice_due, 'FMMon FMDD'),
      'An employee asked for family and medical leave. Tell them in writing whether they are eligible, with their rights and responsibilities, within five business days (29 CFR 825.300(b), (c)). '
        || case new.fml_eligible when true then 'The records show they are eligible.' when false then 'The records show they are not eligible yet; say why in the notice.'
           else 'Eligibility needs a person to confirm: open the absence in Leave.' end
        || ' Record the notice in Leave. When you have enough to decide, send the designation notice within five business days too (29 CFR 825.300(d)).',
      new.fml_notice_due, array[_er_hr_head()], 'people.absence.fmla_notice_due', jsonb_build_object('absence', new.id, 'person', new.person));
  end if;
  return null;
end $$;
drop trigger if exists hr_fml_task on absences;
create trigger hr_fml_task after insert on absences for each row execute function _hr_fml_task();

create or replace function record_fmla_notice(p_absence uuid, p_kind text, p_on date default null, p_eligible boolean default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; x absences; d date := coalesce(p_on, current_date);
begin
  select * into x from absences where id = p_absence;
  if not found or x.leave_type <> 'FML' then return jsonb_build_object('allowed', false, 'reason', 'No such family and medical leave request.'); end if;
  a := authorize('people.leave.grant', 'human_resources', null, array[x.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind not in ('Eligibility', 'Designation') then return refuse('people.leave.grant', 'The notice is Eligibility or Designation.', p_kind); end if;
  if d > current_date then return refuse('people.leave.grant', 'Enter the day the notice was given (not a future date).', p_kind); end if;
  if p_kind = 'Eligibility' then
    if coalesce(p_eligible, x.fml_eligible) is null then
      return refuse('people.leave.grant', 'Say whether the employee is eligible. The records alone couldn''t tell.', null);
    end if;
    update absences set fml_notice_sent = d, fml_eligible = coalesce(p_eligible, fml_eligible) where id = p_absence;
  else
    if x.fml_notice_sent is null then return refuse('people.leave.grant', 'Record the eligibility notice first.', null); end if;
    update absences set fml_designation_sent = d where id = p_absence;
  end if;
  return a;
end $$;

create or replace view absence_status with (security_invoker = true) as
select a.id, a.person, p.full_name, employee_id_of(p.id) as employee_id, a.leave_type, t.name as leave_name, t.counts, a.starts, a.ends, a.partial_days,
  a.workdays, a.calendar_days, a.charged, a.unpaid_days, a.dock_amount, a.status, a.note, a.requested_at, a.decided_at, a.decision_note,
  hr_supervisor(a.person) as supervisor,
  a.fml_eligible, a.fml_basis, a.fml_notice_due, a.fml_notice_sent, a.fml_designation_sent
from absences a join people p on p.id = a.person join leave_types t on t.org_id = a.org_id and t.id = a.leave_type;

-- ===========================================================================
-- 6. Settings that are choices say so
-- ===========================================================================
update settings set options = '["Pay", "Comp time"]'::jsonb where key = 'hr_time_overtime_as' and options is null;
update settings set options = '["Hourly", "Everyone", "No one"]'::jsonb where key = 'time_clock_required' and options is null;
update settings set options = '["request", "approval"]'::jsonb where key = 'subs_post_when' and options is null;

-- ===========================================================================
-- 7. Who may call what
-- ===========================================================================
do $$
declare f text;
begin
  foreach f in array array['_hr_contract(uuid)', '_er_contract_employee(uuid)', '_er_report_to(uuid)', '_er_superintendent()',
      '_er_start_report(uuid, text, timestamptz)', 'hr_misconduct_sweep()', '_hr_fmla(uuid, date)', '_hr_fml_stamp()', '_hr_fml_task()', '_hr_sbec_default()'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke all on function %s from authenticated', f); end if;
  end loop;
  foreach f in array array['mark_sbec_certificate(text, boolean)', 'hr_setting_bool(text, boolean)', 'save_contract(uuid, text, date, date, date, text, text)',
      'set_position_subject(text, text, text)', 'record_cert_exception(text, text, date, text)', 'record_registry_check(uuid, date, text)',
      'hire_employee(uuid, text, date, text, text, text)', 'open_investigation(uuid, text, text, text, uuid, boolean, boolean, timestamptz)',
      'flag_misconduct_evidence(uuid, timestamptz)', 'record_misconduct_report(uuid, timestamptz, text)', 'record_finding(uuid, text, text)',
      'fmla_eligibility(uuid, date)', 'record_fmla_notice(uuid, text, date, boolean)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('grant execute on function %s to authenticated', f); end if;
  end loop;
end $$;
grant select on position_status, hr_roster, er_case_status, absence_status to authenticated;

-- The three views above show the employee ID through employee_id_of() (0218): it is read by Human Resources, Payroll,
-- the superintendent and its owner, and the staff directory's grant no longer includes the column.
select _hand_functions_to_app();
