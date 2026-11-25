-- 0016 Human Resource Stack, phase 1 (the CHRO's stack; department human_resources, module people)
--
-- What HR owns, and what it hands to the CFO
-- * HR sets the work calendar (which days an employee works, which days they're paid), the pay rate, and who holds
--   which position. HR never pays anyone.
-- * When a pay rate is approved, someone is hired or leaves, or a calendar's pay dates change, HR publishes an event.
--   The CFO's Finance and Business Office Stack subscribes and runs payroll: checks, taxes and deductions.
--   Finance never changes a rate; HR never changes a check.
--
-- What's in phase 1
-- * Work calendars: contract days and pay dates (e.g. 187SEP: 187 workdays, paid from Sept. 15 in 24 checks).
-- * Positions: budgeted positions by campus and department, filled or vacant, linked to the budget account and the
--   credential the job requires (TEC 21.003).
-- * Pay rates, with the late-hire annualizer: someone who starts mid-year earns the daily rate for the days left, spread
--   evenly over the checks left, and gets a plain-language explainer of the math.
-- * Credentials: certificates, licenses and trainings with expiry; Active, Expiring (90 days), Critical (30 days),
--   Expired. The hourly sweep raises each stage once and gives the employee and their supervisor a task.
-- * Clearances: the date and result of the fingerprint check only (TEC 22.0831, 22.0833). The record stays with DPS
--   (TEC 22.083). Hiring is refused until a clearance is on file.
-- * Onboarding: a checklist per new hire; some items are the employee's, some HR's.
--
-- Who can read HR records: HR department roles, the CHRO, the Superintendent, the person themselves and their
-- supervisor chain (through the position each person holds). Pay is narrower: HR and the person only.
-- The System Architect sets HR up but can't read HR records (CLAUDE.md).

-- ===========================================================================
-- 1. The stack goes live
-- ===========================================================================
update stack_catalog set status = 'live' where app_id = 'hr';

-- ===========================================================================
-- 2. Tables (every one walled per organization, every id with a foreign key)
-- ===========================================================================

-- Credential catalog: what a district tracks (its own ids, unique per organization)
create table credential_types (
  id text not null check (id ~ '^[A-Z0-9][A-Z0-9_-]{1,30}$'),
  name text not null,
  kind text not null check (kind in ('Certificate', 'License', 'Training', 'Endorsement')),
  renew_years int check (renew_years between 1 and 10),
  cpe_hours int check (cpe_hours >= 0),
  basis text not null,                 -- the law or policy behind it
  active boolean not null default true,
  created_at timestamptz not null default now()
);
select _org_table('credential_types');
alter table credential_types add primary key (org_id, id);

-- Work calendars: one per code and school year (187SEP, 226JUL, 260JUL ...)
create table work_calendars (
  id uuid primary key default gen_random_uuid(),
  code text not null check (code ~ '^[A-Za-z0-9_-]{2,20}$'),
  school_year text not null check (school_year ~ '^\d{4}-\d{4}$'),
  name text not null,
  first_day date not null,
  last_day date not null,
  pay_frequency text not null default 'Semimonthly' check (pay_frequency in ('Semimonthly', 'Monthly', 'Biweekly')),
  created_by uuid references people(id) deferrable,
  created_at timestamptz not null default now(),
  check (last_day > first_day)
);
select _org_table('work_calendars');
create unique index work_calendars_code on work_calendars (org_id, code, school_year);

-- The days an employee on this calendar works (contract days)
create table calendar_workdays (
  calendar uuid not null references work_calendars(id) on delete cascade deferrable,
  day date not null,
  primary key (calendar, day)
);
select _org_table('calendar_workdays');

-- The days an employee on this calendar is paid
create table pay_dates (
  calendar uuid not null references work_calendars(id) on delete cascade deferrable,
  pay_date date not null,
  primary key (calendar, pay_date)
);
select _org_table('pay_dates');

-- Budgeted positions
create table positions (
  id uuid primary key default gen_random_uuid(),
  code text not null check (length(trim(code)) between 1 and 30),
  title text not null,
  campus uuid references records(id) deferrable,         -- a location record
  department_id text,                                     -- an org unit, for central-office positions
  calendar_code text,                                     -- e.g. 187SEP
  fte numeric(4,2) not null default 1 check (fte > 0 and fte <= 1),
  account uuid references records(id) deferrable,         -- the budget account code that pays it
  credential_type text,                                   -- what the job requires (TEC 21.003)
  pay_grade text,
  status text not null default 'Vacant' check (status in ('Vacant', 'Filled', 'Frozen', 'Closed')),
  reports_to uuid references positions(id) deferrable,
  created_by uuid references people(id) deferrable,
  created_at timestamptz not null default now()
);
select _org_table('positions');
create unique index positions_code on positions (org_id, code);
alter table positions add constraint positions_department_fk foreign key (org_id, department_id)
  references org_units (org_id, id) deferrable;
alter table positions add constraint positions_credential_fk foreign key (org_id, credential_type)
  references credential_types (org_id, id) deferrable;

-- HR's detail for a person (Core's people table stays the one copy of the person)
create table hr_employees (
  person uuid primary key references people(id) on delete cascade deferrable,
  hire_date date not null,
  employment_type text not null default 'Full time' check (employment_type in ('Full time', 'Part time', 'Substitute', 'Temporary')),
  pay_type text not null default 'Salaried' check (pay_type in ('Salaried', 'Hourly')),
  flsa text not null default 'Exempt' check (flsa in ('Exempt', 'Nonexempt')),
  status text not null default 'Active' check (status in ('Active', 'On leave', 'Terminated')),
  trs_member boolean not null default true,
  last_day date,
  created_by uuid references people(id) deferrable,
  created_at timestamptz not null default now()
);
select _org_table('hr_employees');

-- Who holds which position, and when
create table position_assignments (
  id uuid primary key default gen_random_uuid(),
  position uuid not null references positions(id) deferrable,
  person uuid not null references people(id) on delete cascade deferrable,
  starts date not null,
  ends date,
  created_by uuid references people(id) deferrable,
  created_at timestamptz not null default now(),
  check (ends is null or ends >= starts)
);
select _org_table('position_assignments');
create unique index position_assignments_one_holder on position_assignments (position) where ends is null;

-- Pay rates. HR enters and approves; the numbers below are what Finance pays from.
create table pay_rates (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  position uuid references positions(id) deferrable,
  calendar uuid not null references work_calendars(id) deferrable,
  pay_type text not null check (pay_type in ('Salaried', 'Hourly')),
  annual_rate numeric(12,2) check (annual_rate > 0),      -- the position's full-year amount (salaried)
  hourly_rate numeric(8,2) check (hourly_rate > 0),
  hours_per_day numeric(4,2) not null default 8 check (hours_per_day > 0 and hours_per_day <= 24),
  effective date not null,
  basis text not null,                                    -- e.g. 'Teacher pay scale, step 5'
  contract_days int not null,                             -- workdays in the calendar
  days_paid int not null,                                 -- workdays from the effective date to the last day
  daily_rate numeric(12,4) not null,
  contract_amount numeric(12,2) not null,                 -- what this person earns this year
  checks int not null,                                    -- checks from the first one on or after the effective date
  check_amount numeric(12,2) not null,
  last_check numeric(12,2) not null,                      -- absorbs rounding so the total is exact
  first_check date not null,
  status text not null default 'Pending' check (status in ('Pending', 'Approved', 'Replaced', 'Withdrawn')),
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now(),
  approved_by uuid references people(id) deferrable,
  approved_at timestamptz,
  check ((pay_type = 'Salaried' and annual_rate is not null) or (pay_type = 'Hourly' and hourly_rate is not null))
);
select _org_table('pay_rates');

-- Credentials each employee holds
create table employee_credentials (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  credential_type text not null,
  number text,
  issued date,
  expires date,
  cpe_hours numeric(6,1) check (cpe_hours >= 0),
  document uuid references documents(id) deferrable,      -- a photo or PDF filed in Core documents
  verified_by uuid references people(id) deferrable,
  verified_at timestamptz,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now(),
  check (expires is null or issued is null or expires > issued)
);
select _org_table('employee_credentials');
alter table employee_credentials add constraint employee_credentials_type_fk foreign key (org_id, credential_type)
  references credential_types (org_id, id) deferrable;

-- Each expiry stage is raised once (the sweep runs hourly)
create table credential_alerts (
  credential uuid not null references employee_credentials(id) on delete cascade deferrable,
  stage text not null check (stage in ('Expiring', 'Critical', 'Expired')),
  event bigint references events(id) deferrable,
  raised_at timestamptz not null default now(),
  primary key (credential, stage)
);
select _org_table('credential_alerts');

-- Clearances: date and result only. The criminal history record stays in DPS's system (TEC 22.083).
create table background_checks (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  kind text not null check (kind in ('Fingerprint (FAST)', 'Name-based (DPS)')),
  checked_on date not null,
  result text not null check (result in ('Cleared', 'Needs review')),
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now()
);
select _org_table('background_checks');

-- Onboarding checklists
create table onboarding_templates (
  id text not null check (id ~ '^[a-z][a-z0-9_]{1,30}$'),
  name text not null,
  items jsonb not null check (jsonb_typeof(items) = 'array'),  -- [{key, label, owner: hr|employee, days}]
  created_at timestamptz not null default now()
);
select _org_table('onboarding_templates');
alter table onboarding_templates add primary key (org_id, id);

create table onboarding_items (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  template text not null,
  item_key text not null,
  label text not null,
  owner text not null check (owner in ('hr', 'employee')),
  due date,
  done_at timestamptz,
  done_by uuid references people(id) deferrable,
  note text,
  created_at timestamptz not null default now()
);
select _org_table('onboarding_items');
create unique index onboarding_items_once on onboarding_items (person, template, item_key);

-- ===========================================================================
-- 3. Settings (district-tunable, with the basis cited)
-- ===========================================================================
insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, s.key, s.value::jsonb, s.basis, 'Human Resources', s.label, 'number', 'department:human_resources', s.mn, s.mx
from organizations o cross join (values
  ('hr_credential_warn_days', '90', 'District practice. Certificates renew every five years with continuing education (19 TAC ch. 232); start renewal early.', 'Credential is Expiring this many days before it ends', 1, 365),
  ('hr_credential_critical_days', '30', 'District practice. An educator needs a valid certificate for the assignment (TEC 21.003).', 'Credential is Critical this many days before it ends', 1, 180),
  ('hr_clearance_valid_days', '0', 'District practice. 0 means a cleared fingerprint check on file never needs repeating before a hire (TEC 22.0833).', 'A clearance must be this recent to hire (0 = any)', 0, 3650)
) as s(key, value, basis, label, mn, mx)
on conflict do nothing;

-- The departments setting tells district settings which department owns them
update settings set value = value || '{"human_resources": "human_resources"}'
where key = 'departments' and jsonb_typeof(value) = 'object' and not value ? 'human_resources';

-- ===========================================================================
-- 4. Who may do what (copied into new districts by create_organization; any department role is checked in
--    human_resources, because every HR function passes that department)
-- ===========================================================================
insert into authority_rules (org_id, action, role_min, note)
select o.id, r.action, r.role_min, r.note
from organizations o cross join (values
  ('people.credential.save', 'Clerk', 'HR enters credentials; Specialists correct anyone''s'),
  ('people.credential.verify', 'Specialist', 'Not by whoever entered it, and not your own'),
  ('people.clearance.record', 'Specialist', 'Date and result only (TEC 22.083)'),
  ('people.catalog.save', 'Manager', 'Credential types and onboarding checklists'),
  ('people.position.save', 'Manager', 'Position control'),
  ('people.calendar.save', 'Manager', 'Work calendars and pay dates'),
  ('people.employee.hire', 'Manager', 'Clearance on file first (TEC 22.0831, 22.0833)'),
  ('people.employee.terminate', 'Manager', 'Publishes people.employee.terminated'),
  ('people.pay_rate.enter', 'Specialist', 'HR sets the rate; payroll pays it'),
  ('people.pay_rate.approve', 'Manager', 'Not by whoever entered it, and not your own pay'),
  ('people.onboarding.start', 'Specialist', 'New-hire checklist'),
  ('people.onboarding.complete', 'Clerk', 'HR items on the checklist')
) as r(action, role_min, note)
where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.action);

-- ===========================================================================
-- 5. Who can read HR records
-- ===========================================================================
create or replace function hr_setting_int(p_key text, p_default int) returns int
language sql stable set search_path = public as $$
  select coalesce((select (value #>> '{}')::int from settings where key = p_key), p_default)
$$;

-- HR department roles, the chief over Human Resources (the CHRO) and the Superintendent
create or replace function hr_staff(p_person uuid default null) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    person_rank(coalesce(p_person, current_person_id()), 'human_resources') >= 1
    or chief_over(coalesce(p_person, current_person_id()), 'human_resources')
    or (select level from people where id = coalesce(p_person, current_person_id()) and active) = 5, false)
$$;

-- The person who holds the position a person's position reports to
create or replace function hr_supervisor(p_person uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select b.person
  from position_assignments a
  join positions p on p.id = a.position
  join position_assignments b on b.position = p.reports_to and b.starts <= current_date and (b.ends is null or b.ends >= current_date)
  where a.person = p_person and a.starts <= current_date + 60 and (a.ends is null or a.ends >= current_date)
  order by a.starts desc limit 1
$$;

-- True when p_boss is above p_person through positions, or through department roles (Core's reports_to)
create or replace function hr_reports_to(p_person uuid, p_boss uuid) returns boolean
language sql stable security definer set search_path = public as $$
  with recursive up(pid, depth) as (
    select hr_supervisor(p_person), 1
    union all
    select hr_supervisor(up.pid), up.depth + 1 from up where up.pid is not null and up.depth < 15
  )
  select p_boss is not null and (exists (select 1 from up where pid = p_boss) or reports_to(p_person, p_boss))
$$;

-- HR records: HR, the person, their supervisor chain. Never the System Architect.
create or replace function hr_can_see(p_subject uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and coalesce(current_level(), 6) < 6 and (
    p_subject = current_person_id() or hr_staff() or hr_reports_to(p_subject, current_person_id()))
$$;

-- Pay: HR and the person only
create or replace function hr_pay_visible(p_subject uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and coalesce(current_level(), 6) < 6 and (p_subject = current_person_id() or hr_staff())
$$;

-- Reference data any staff member can read (calendars are how people know their workdays and paydays)
create policy staff_read on credential_types for select to authenticated using (current_level() between 1 and 5);
create policy staff_read on work_calendars for select to authenticated using (current_level() between 1 and 5);
create policy staff_read on calendar_workdays for select to authenticated using (current_level() between 1 and 5);
create policy staff_read on pay_dates for select to authenticated using (current_level() between 1 and 5);
create policy staff_read on positions for select to authenticated using (current_level() between 1 and 5);
create policy staff_read on onboarding_templates for select to authenticated using (hr_staff());
-- Records about a person
create policy hr_read on hr_employees for select to authenticated using (hr_can_see(person));
create policy hr_read on position_assignments for select to authenticated using (hr_can_see(person));
create policy hr_read on employee_credentials for select to authenticated using (hr_can_see(person));
create policy hr_read on credential_alerts for select to authenticated
  using (exists (select 1 from employee_credentials c where c.id = credential and hr_can_see(c.person)));
create policy hr_read on background_checks for select to authenticated using (hr_can_see(person));
create policy hr_read on onboarding_items for select to authenticated using (hr_can_see(person));
create policy pay_read on pay_rates for select to authenticated using (hr_pay_visible(person));

grant select on credential_types, work_calendars, calendar_workdays, pay_dates, positions, onboarding_templates,
  hr_employees, position_assignments, employee_credentials, credential_alerts, background_checks, onboarding_items, pay_rates
  to authenticated;

-- ===========================================================================
-- 6. Views (they run as the reader, so the wall and the policies above apply)
-- ===========================================================================
create view credential_status with (security_invoker = true) as
select c.id, c.person, p.full_name, p.employee_id, c.credential_type, t.name as credential, t.kind, c.number, c.issued, c.expires,
  c.cpe_hours, t.cpe_hours as cpe_required, c.document, c.verified_at is not null as verified, c.verified_at, c.entered_by,
  case when c.expires is null then 'No expiration'
       when c.expires < current_date then 'Expired'
       when c.expires <= current_date + hr_setting_int('hr_credential_critical_days', 30) then 'Critical'
       when c.expires <= current_date + hr_setting_int('hr_credential_warn_days', 90) then 'Expiring'
       else 'Active' end as status,
  c.expires - current_date as days_left
from employee_credentials c
join people p on p.id = c.person
join credential_types t on t.org_id = c.org_id and t.id = c.credential_type;

create view position_status with (security_invoker = true) as
select pos.id, pos.code, pos.title, pos.status, pos.fte, pos.pay_grade, pos.calendar_code, pos.department_id,
  pos.campus, pos.account, pos.credential_type, t.name as credential, pos.reports_to,
  a.person as holder, h.full_name as holder_name, a.starts as holder_since,
  (a.person is not null and pos.credential_type is not null and not exists (
     select 1 from employee_credentials c where c.person = a.person and c.credential_type = pos.credential_type
       and (c.expires is null or c.expires >= current_date))) as missing_credential
from positions pos
left join credential_types t on t.org_id = pos.org_id and t.id = pos.credential_type
left join position_assignments a on a.position = pos.id and a.ends is null
left join people h on h.id = a.person;

create view hr_roster with (security_invoker = true) as
select e.person, p.full_name, p.employee_id, p.title, e.hire_date, e.employment_type, e.pay_type, e.flsa, e.status, e.last_day,
  pos.code as position_code, pos.title as position_title, pos.campus, pos.calendar_code,
  hr_supervisor(e.person) as supervisor,
  (select count(*) from employee_credentials c where c.person = e.person
     and c.expires is not null and c.expires < current_date + hr_setting_int('hr_credential_warn_days', 90)) as credentials_due,
  (select max(b.checked_on) from background_checks b where b.person = e.person and b.result = 'Cleared') as cleared_on,
  (select count(*) from onboarding_items o where o.person = e.person and o.done_at is null) as onboarding_open
from hr_employees e
join people p on p.id = e.person
left join lateral (select x.position from position_assignments x where x.person = e.person and x.ends is null order by x.starts desc limit 1) a on true
left join positions pos on pos.id = a.position;

create view calendar_summary with (security_invoker = true) as
select c.id, c.code, c.school_year, c.name, c.first_day, c.last_day, c.pay_frequency,
  (select count(*) from calendar_workdays d where d.calendar = c.id) as contract_days,
  (select count(*) from pay_dates d where d.calendar = c.id) as checks,
  (select min(pay_date) from pay_dates d where d.calendar = c.id) as first_pay,
  (select max(pay_date) from pay_dates d where d.calendar = c.id) as last_pay,
  (select min(pay_date) from pay_dates d where d.calendar = c.id and d.pay_date >= current_date) as next_pay
from work_calendars c;

grant select on credential_status, position_status, hr_roster, calendar_summary to authenticated;

-- ===========================================================================
-- 7. Small helpers
-- ===========================================================================
create or replace function _hr_record(p_kind text, p_key text) returns uuid
language sql stable security definer set search_path = public as $$
  select id from records where kind = p_kind and key = p_key
$$;

-- A person by employee id (payroll's match key; never a Social Security number) or by email
create or replace function _hr_person(p_employee_id text, p_email text default null) returns uuid
language plpgsql stable security definer set search_path = public as $$
declare v uuid;
begin
  if nullif(trim(p_employee_id), '') is not null then
    select id into v from people where employee_id = trim(p_employee_id) and active limit 1;
  end if;
  if v is null and nullif(trim(p_email), '') is not null then
    select id into v from people where lower(email) = lower(trim(p_email)) and active limit 1;
  end if;
  if v is null then raise exception 'No active staff member with employee id %', coalesce(p_employee_id, p_email); end if;
  return v;
end $$;

-- The calendar with this code in a school year (or the one in effect on a date)
create or replace function _hr_calendar(p_code text, p_school_year text default null, p_on date default null)
returns uuid language sql stable security definer set search_path = public as $$
  select id from work_calendars
  where code = p_code and (p_school_year is null or school_year = p_school_year)
    and (p_on is null or p_on <= last_day)
  order by (p_on is not null and p_on between first_day and last_day) desc, first_day desc
  limit 1
$$;

-- ===========================================================================
-- 8. Work calendars and pay dates
-- ===========================================================================
-- Workdays are the weekdays from the first to the last day, minus holidays and breaks. Pay dates are generated from the
-- first pay date (semimonthly: the 15th and the last day of each month for a year) unless they are listed.
create or replace function save_work_calendar(p_code text, p_school_year text, p_name text, p_first_day date, p_last_day date,
  p_holidays date[] default '{}', p_first_pay date default null, p_pay_dates date[] default null,
  p_pay_frequency text default 'Semimonthly')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; cid uuid; nd int; np int; fp date;
begin
  a := authorize('people.calendar.save', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_code !~ '^[A-Za-z0-9_-]{2,20}$' then return refuse('people.calendar.save', 'Calendar codes use letters and digits, like 187SEP.', p_code); end if;
  if p_school_year !~ '^\d{4}-\d{4}$' then return refuse('people.calendar.save', 'School year looks like 2026-2027.', p_school_year); end if;
  if p_first_day is null or p_last_day is null or p_last_day <= p_first_day then
    return refuse('people.calendar.save', 'The last day must be after the first day.', p_code);
  end if;
  if p_last_day - p_first_day > 400 then return refuse('people.calendar.save', 'A work calendar covers one school year.', p_code); end if;
  if p_pay_frequency not in ('Semimonthly', 'Monthly', 'Biweekly') then
    return refuse('people.calendar.save', 'Pay frequency is Semimonthly, Monthly or Biweekly.', p_pay_frequency);
  end if;

  insert into work_calendars (code, school_year, name, first_day, last_day, pay_frequency, created_by)
  values (p_code, p_school_year, trim(p_name), p_first_day, p_last_day, p_pay_frequency, current_person_id())
  on conflict (org_id, code, school_year) do update set name = excluded.name, first_day = excluded.first_day,
    last_day = excluded.last_day, pay_frequency = excluded.pay_frequency
  returning id into cid;

  if exists (select 1 from pay_rates where calendar = cid and status = 'Approved') then
    -- Approved pay was figured from these days; changing them changes people's checks, so it's a new decision
    if (select count(*) from calendar_workdays where calendar = cid) <> (select count(*) from generate_series(p_first_day, p_last_day, interval '1 day') g(d)
        where extract(isodow from g.d) < 6 and g.d::date <> all (coalesce(p_holidays, '{}'))) then
      return refuse('people.calendar.save', 'Approved pay rates use this calendar. Changing its workdays changes checks: make a new calendar code instead.', p_code);
    end if;
  end if;

  delete from calendar_workdays where calendar = cid;
  insert into calendar_workdays (calendar, day)
  select cid, g.d::date from generate_series(p_first_day, p_last_day, interval '1 day') g(d)
  where extract(isodow from g.d) < 6 and g.d::date <> all (coalesce(p_holidays, '{}'));
  get diagnostics nd = row_count;

  delete from pay_dates where calendar = cid;
  if p_pay_dates is not null and cardinality(p_pay_dates) > 0 then
    insert into pay_dates (calendar, pay_date) select distinct cid, x from unnest(p_pay_dates) x;
  else
    fp := coalesce(p_first_pay, (select min(d) from (
      select make_date(extract(year from m)::int, extract(month from m)::int, 15) as d from generate_series(date_trunc('month', p_first_day), date_trunc('month', p_first_day) + interval '1 month', interval '1 month') m
      union all select (date_trunc('month', m) + interval '1 month - 1 day')::date from generate_series(date_trunc('month', p_first_day), date_trunc('month', p_first_day) + interval '1 month', interval '1 month') m) x
      where d >= p_first_day));
    if p_pay_frequency = 'Semimonthly' then
      insert into pay_dates (calendar, pay_date)
      select cid, d from (
        select make_date(extract(year from m)::int, extract(month from m)::int, 15) as d from generate_series(date_trunc('month', fp), date_trunc('month', fp) + interval '12 months', interval '1 month') m
        union select (date_trunc('month', m) + interval '1 month - 1 day')::date from generate_series(date_trunc('month', fp), date_trunc('month', fp) + interval '12 months', interval '1 month') m) x
      where d >= fp and d < fp + interval '1 year';
    elsif p_pay_frequency = 'Monthly' then
      insert into pay_dates (calendar, pay_date)
      select cid, (fp + make_interval(months => n))::date from generate_series(0, 11) n;
    else
      insert into pay_dates (calendar, pay_date)
      select cid, fp + n * 14 from generate_series(0, 25) n;
    end if;
  end if;
  select count(*) into np from pay_dates where calendar = cid;

  perform _publish('people.calendar.saved', jsonb_build_object('calendar', cid, 'code', p_code, 'school_year', p_school_year,
    'contract_days', nd, 'checks', np, 'pay_dates', (select jsonb_agg(pay_date order by pay_date) from pay_dates where calendar = cid)), null);
  return a || jsonb_build_object('id', cid, 'contract_days', nd, 'checks', np);
end $$;

-- ===========================================================================
-- 9. Positions and people
-- ===========================================================================
create or replace function save_position(p_code text, p_title text, p_campus_key text default null, p_department text default null,
  p_calendar_code text default null, p_fte numeric default 1, p_account_key text default null, p_credential_type text default null,
  p_pay_grade text default null, p_status text default null, p_reports_to_code text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; camp uuid; acct uuid; boss uuid; pid uuid; cur positions;
begin
  a := authorize('people.position.save', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_code), '') = '' or coalesce(trim(p_title), '') = '' then
    return refuse('people.position.save', 'A position needs a number and a title.', p_code);
  end if;
  if nullif(p_campus_key, '') is not null then
    camp := _hr_record('location', p_campus_key);
    if camp is null then return refuse('people.position.save', 'No campus or location ' || p_campus_key || '. Add it in Core first.', p_code); end if;
  end if;
  if nullif(p_account_key, '') is not null then
    acct := _hr_record('account_code', p_account_key);
    if acct is null then return refuse('people.position.save', 'No account code ' || p_account_key || '.', p_code); end if;
  end if;
  if nullif(p_department, '') is not null and not exists (select 1 from org_units where id = p_department) then
    return refuse('people.position.save', 'No department ' || p_department || '.', p_code);
  end if;
  if nullif(p_credential_type, '') is not null and not exists (select 1 from credential_types where id = p_credential_type) then
    return refuse('people.position.save', 'No credential type ' || p_credential_type || '.', p_code);
  end if;
  if nullif(p_reports_to_code, '') is not null then
    select id into boss from positions where code = p_reports_to_code;
    if boss is null then return refuse('people.position.save', 'No position ' || p_reports_to_code || ' to report to.', p_code); end if;
  end if;
  if p_fte is null or p_fte <= 0 or p_fte > 1 then return refuse('people.position.save', 'FTE is more than 0 and at most 1.', p_code); end if;
  select * into cur from positions where code = trim(p_code);
  if nullif(p_status, '') is not null and p_status not in ('Vacant', 'Frozen', 'Closed') then
    return refuse('people.position.save', 'Set a position Vacant, Frozen or Closed. It becomes Filled when someone is hired into it.', p_code);
  end if;
  if cur.status = 'Filled' and nullif(p_status, '') is not null then
    return refuse('people.position.save', 'Someone holds this position. End their assignment first.', p_code);
  end if;
  if boss is not null and boss = cur.id then return refuse('people.position.save', 'A position can''t report to itself.', p_code); end if;

  insert into positions (code, title, campus, department_id, calendar_code, fte, account, credential_type, pay_grade, status, reports_to, created_by)
  values (trim(p_code), trim(p_title), camp, nullif(p_department, ''), nullif(p_calendar_code, ''), p_fte, acct, nullif(p_credential_type, ''),
    nullif(p_pay_grade, ''), coalesce(nullif(p_status, ''), 'Vacant'), boss, current_person_id())
  on conflict (org_id, code) do update set title = excluded.title, campus = excluded.campus, department_id = excluded.department_id,
    calendar_code = excluded.calendar_code, fte = excluded.fte, account = excluded.account, credential_type = excluded.credential_type,
    pay_grade = excluded.pay_grade, status = case when positions.status = 'Filled' then 'Filled' else excluded.status end,
    reports_to = excluded.reports_to
  returning id into pid;
  return a || jsonb_build_object('id', pid);
end $$;

-- Hire someone into a vacant position. The clearance must be on file before the start date (TEC 22.0831, 22.0833).
-- A missing certificate doesn't block the hire (permits and emergency hires exist) but it is flagged (TEC 21.003).
create or replace function hire_employee(p_person uuid, p_position_code text, p_starts date,
  p_employment_type text default 'Full time', p_pay_type text default 'Salaried', p_flsa text default 'Exempt')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; pos positions; warn text; ev bigint; valid int := hr_setting_int('hr_clearance_valid_days', 0);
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
  if pos.credential_type is not null and not exists (select 1 from employee_credentials c where c.person = p_person
      and c.credential_type = pos.credential_type and (c.expires is null or c.expires >= p_starts)) then
    warn := format('This position requires %s (TEC 21.003). None is on file; the position will show as missing a credential until one is entered.',
      (select name from credential_types where id = pos.credential_type));
  end if;

  insert into hr_employees (person, hire_date, employment_type, pay_type, flsa, status, created_by)
  values (p_person, p_starts, p_employment_type, p_pay_type, p_flsa, 'Active', current_person_id())
  on conflict (person) do update set status = 'Active', last_day = null,
    hire_date = case when hr_employees.status = 'Terminated' then excluded.hire_date else hr_employees.hire_date end,
    employment_type = excluded.employment_type, pay_type = excluded.pay_type, flsa = excluded.flsa;
  insert into position_assignments (position, person, starts, created_by) values (pos.id, p_person, p_starts, current_person_id());
  update positions set status = 'Filled' where id = pos.id;
  if exists (select 1 from onboarding_templates where id = 'new_hire') then perform _hr_onboard(p_person, 'new_hire', p_starts); end if;
  ev := _publish('people.employee.hired', jsonb_build_object('person', p_person, 'employee_id', (select employee_id from people where id = p_person),
    'position', pos.code, 'starts', p_starts, 'employment_type', p_employment_type, 'pay_type', p_pay_type, 'flsa', p_flsa,
    'account', pos.account), null);
  return a || jsonb_build_object('event', ev, 'warning', warn);
end $$;

create or replace function terminate_employee(p_person uuid, p_last_day date, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r record; ev bigint;
begin
  a := authorize('people.employee.terminate', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from hr_employees where person = p_person and status <> 'Terminated') then
    return refuse('people.employee.terminate', 'This person isn''t an active employee.', p_person::text);
  end if;
  if p_last_day is null then return refuse('people.employee.terminate', 'Enter the last day worked.', p_person::text); end if;
  if p_reason is not null and p_reason not in ('Resignation', 'Retirement', 'End of contract', 'Non-renewal', 'Termination', 'Other') then
    return refuse('people.employee.terminate', 'Reason is Resignation, Retirement, End of contract, Non-renewal, Termination or Other.', p_reason);
  end if;
  update hr_employees set status = 'Terminated', last_day = p_last_day where person = p_person;
  ev := _publish('people.employee.terminated', jsonb_build_object('person', p_person, 'employee_id', (select employee_id from people where id = p_person),
    'last_day', p_last_day, 'reason', p_reason), null);
  for r in select x.id, x.position, p.code from position_assignments x join positions p on p.id = x.position
      where x.person = p_person and x.ends is null loop
    update position_assignments set ends = greatest(p_last_day, starts) where id = r.id;
    update positions set status = 'Vacant' where id = r.position;
    perform _publish('people.position.vacated', jsonb_build_object('position', r.code, 'last_day', p_last_day), ev);
  end loop;
  update pay_rates set status = 'Withdrawn' where person = p_person and status = 'Pending';
  return a || jsonb_build_object('event', ev);
end $$;

-- ===========================================================================
-- 10. Pay rates and the late-hire annualizer
-- ===========================================================================
-- Salaried: daily rate = full-year amount ÷ contract days, in cents. Someone who starts after the first day is paid for the
-- workdays left. That pay is spread evenly over the checks dated on or after the start date; the last check absorbs
-- rounding so the total is exact. Hourly: an estimate (hours × days left), paid by the time actually worked.
create or replace function _hr_pay_math(p_calendar uuid, p_effective date, p_pay_type text, p_annual numeric, p_hourly numeric, p_hours numeric)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c work_calendars; nd int; paid int; dr numeric; amt numeric; k int; each numeric; last numeric; fc date;
begin
  select * into c from work_calendars where id = p_calendar;
  if not found then raise exception 'No such work calendar'; end if;
  select count(*) into nd from calendar_workdays where calendar = p_calendar;
  if nd = 0 then raise exception 'Calendar % has no workdays', c.code; end if;
  select count(*) into paid from calendar_workdays where calendar = p_calendar and day >= p_effective;
  select min(pay_date), count(*) into fc, k from pay_dates where calendar = p_calendar and pay_date >= p_effective;
  if p_pay_type = 'Salaried' then
    dr := round(p_annual / nd, 2);   -- a daily rate in cents, so the explainer's math is exact
    amt := case when paid = nd then p_annual else round(dr * paid, 2) end;
  else
    dr := p_hourly * coalesce(p_hours, 8);
    amt := round(dr * paid, 2);
  end if;
  if k > 0 then
    each := round(amt / k, 2);
    last := amt - each * (k - 1);
  end if;
  return jsonb_build_object('code', c.code, 'school_year', c.school_year, 'first_day', c.first_day, 'last_day', c.last_day,
    'contract_days', nd, 'days_paid', paid, 'daily_rate', round(dr, 4), 'contract_amount', amt, 'checks', k,
    'check_amount', each, 'last_check', last, 'first_check', fc,
    'full_year_checks', (select count(*) from pay_dates where calendar = p_calendar));
end $$;

create or replace function enter_pay_rate(p_person uuid, p_calendar_code text, p_effective date, p_basis text,
  p_annual numeric default null, p_hourly numeric default null, p_hours_per_day numeric default 8,
  p_position_code text default null, p_school_year text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; cal uuid; pos uuid; m jsonb; pt text; rid uuid;
begin
  a := authorize('people.pay_rate.enter', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from hr_employees where person = p_person and status <> 'Terminated') then
    return refuse('people.pay_rate.enter', 'Hire the person into a position first.', p_person::text);
  end if;
  if (p_annual is null) = (p_hourly is null) then
    return refuse('people.pay_rate.enter', 'Enter either a yearly amount (salaried) or an hourly rate, not both.', p_person::text);
  end if;
  if coalesce(p_annual, p_hourly) <= 0 then return refuse('people.pay_rate.enter', 'The rate must be more than zero.', p_person::text); end if;
  if coalesce(trim(p_basis), '') = '' then
    return refuse('people.pay_rate.enter', 'Say where the rate comes from, e.g. the board-adopted pay scale and step.', p_person::text);
  end if;
  cal := _hr_calendar(p_calendar_code, p_school_year, p_effective);
  if cal is null then return refuse('people.pay_rate.enter', 'No work calendar ' || p_calendar_code || ' covers that date.', p_calendar_code); end if;
  if p_effective > (select last_day from work_calendars where id = cal) then
    return refuse('people.pay_rate.enter', 'The start date is after the calendar''s last day.', p_calendar_code);
  end if;
  if nullif(p_position_code, '') is not null then
    select id into pos from positions where code = p_position_code;
    if pos is null then return refuse('people.pay_rate.enter', 'No position ' || p_position_code || '.', p_position_code); end if;
  else
    select x.position into pos from position_assignments x where x.person = p_person and x.ends is null order by x.starts desc limit 1;
  end if;
  pt := case when p_annual is not null then 'Salaried' else 'Hourly' end;
  m := _hr_pay_math(cal, greatest(p_effective, (select first_day from work_calendars where id = cal)), pt, p_annual, p_hourly, p_hours_per_day);
  if (m ->> 'checks')::int = 0 then
    return refuse('people.pay_rate.enter', 'No pay dates are left on this calendar after the start date. Use next year''s calendar.', p_calendar_code);
  end if;
  insert into pay_rates (person, position, calendar, pay_type, annual_rate, hourly_rate, hours_per_day, effective, basis,
    contract_days, days_paid, daily_rate, contract_amount, checks, check_amount, last_check, first_check, entered_by)
  values (p_person, pos, cal, pt, p_annual, p_hourly, coalesce(p_hours_per_day, 8), p_effective, trim(p_basis),
    (m ->> 'contract_days')::int, (m ->> 'days_paid')::int, (m ->> 'daily_rate')::numeric, (m ->> 'contract_amount')::numeric,
    (m ->> 'checks')::int, (m ->> 'check_amount')::numeric, (m ->> 'last_check')::numeric, (m ->> 'first_check')::date, current_person_id())
  returning id into rid;
  return a || jsonb_build_object('id', rid) || m;
end $$;

-- Approve: not by whoever entered it, and never your own pay. Payroll gets the event.
create or replace function approve_pay_rate(p_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r pay_rates; ev bigint; c work_calendars;
begin
  select * into r from pay_rates where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such pay rate.'); end if;
  a := authorize('people.pay_rate.approve', 'human_resources', null, array[r.entered_by, r.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status <> 'Pending' then return refuse('people.pay_rate.approve', 'This pay rate is already ' || lower(r.status) || '.', p_id::text); end if;
  update pay_rates set status = 'Replaced' where person = r.person and calendar = r.calendar and status = 'Approved';
  update pay_rates set status = 'Approved', approved_by = current_person_id(), approved_at = now() where id = p_id;
  select * into c from work_calendars where id = r.calendar;
  ev := _publish('people.pay_rate.approved', jsonb_build_object('pay_rate', p_id, 'person', r.person,
    'employee_id', (select employee_id from people where id = r.person),
    'position', (select code from positions where id = r.position), 'calendar', c.code, 'school_year', c.school_year,
    'pay_type', r.pay_type, 'effective', r.effective, 'annual_rate', r.annual_rate, 'hourly_rate', r.hourly_rate,
    'daily_rate', r.daily_rate, 'contract_amount', r.contract_amount, 'checks', r.checks, 'check_amount', r.check_amount,
    'last_check', r.last_check, 'first_check', r.first_check,
    'account', (select account from positions where id = r.position)), null);
  return a || jsonb_build_object('event', ev);
end $$;

-- The explainer an employee can read: how their pay was figured, in plain words
create or replace function pay_explainer(p_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r pay_rates; c work_calendars; me uuid := current_person_id(); lines text[] := '{}'; late boolean; full_checks int;
  fmt_m text := 'FM$999,999,990.00'; nm text;
begin
  if p_id is null then
    select * into r from pay_rates where person = me and status = 'Approved' order by effective desc limit 1;
  else
    select * into r from pay_rates where id = p_id;
  end if;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No approved pay rate to explain yet.'); end if;
  if not (r.person = me or hr_staff(me)) or coalesce(current_level(), 6) = 6 then
    perform write_audit('people.pay.explain', 'Denied', r.id::text);
    return jsonb_build_object('allowed', false, 'reason', 'Only the employee and Human Resources can see pay.');
  end if;
  select * into c from work_calendars where id = r.calendar;
  select count(*) into full_checks from pay_dates where calendar = c.id;
  select full_name into nm from people where id = r.person;
  late := r.days_paid < r.contract_days;
  if r.pay_type = 'Salaried' then
    lines := lines || format('Your position pays %s for a full year of %s workdays on the %s calendar (%s to %s).',
      to_char(r.annual_rate, fmt_m), r.contract_days, c.code, to_char(c.first_day, 'FMMon FMDD, YYYY'), to_char(c.last_day, 'FMMon FMDD, YYYY'));
    lines := lines || format('That makes your daily rate %s ÷ %s days = %s.', to_char(r.annual_rate, fmt_m), r.contract_days, to_char(r.daily_rate, 'FM$999,990.00'));
    if late then
      lines := lines || format('You started on %s, so you work %s of the %s days this year.', to_char(r.effective, 'FMMon FMDD, YYYY'), r.days_paid, r.contract_days);
      lines := lines || format('Your pay this year is %s days × %s = %s.', r.days_paid, to_char(r.daily_rate, 'FM$999,990.00'), to_char(r.contract_amount, fmt_m));
    else
      lines := lines || format('You work all %s days, so your pay this year is the full %s.', r.contract_days, to_char(r.contract_amount, fmt_m));
    end if;
  else
    lines := lines || format('You are paid %s an hour. A %s-hour day is %s.', to_char(r.hourly_rate, 'FM$990.00'), r.hours_per_day, to_char(r.daily_rate, 'FM$999,990.00'));
    lines := lines || format('If you work all %s days left on the %s calendar, that is about %s. Your checks follow the time you actually work.',
      r.days_paid, c.code, to_char(r.contract_amount, fmt_m));
  end if;
  lines := lines || format('It is paid in %s equal checks from %s to %s: %s ÷ %s = %s per check, before deductions.',
    r.checks, to_char(r.first_check, 'FMMon FMDD'), to_char((select max(pay_date) from pay_dates where calendar = c.id), 'FMMon FMDD, YYYY'),
    to_char(r.contract_amount, fmt_m), r.checks, to_char(r.check_amount, fmt_m));
  if r.last_check <> r.check_amount then
    lines := lines || format('Your last check is %s so the total comes out to the penny.', to_char(r.last_check, fmt_m));
  end if;
  if late and r.pay_type = 'Salaried' then
    lines := lines || format('Because you started mid-year, your checks differ from a full-year employee''s (%s ÷ %s = %s). Next year, on a full calendar, you''ll get %s checks.',
      to_char(r.annual_rate, fmt_m), full_checks, to_char(round(r.annual_rate / nullif(full_checks, 0), 2), fmt_m), full_checks);
  end if;
  if c.last_day < (select max(pay_date) from pay_dates where calendar = c.id) then
    lines := lines || 'Checks keep coming after your last workday because your pay is spread over the whole pay year, including summer.'::text;
  end if;
  lines := lines || 'Taxes, TRS retirement and insurance come out of each check. Payroll in the Business Office handles those; ask them about deductions and Human Resources about your rate.'::text;
  return jsonb_build_object('allowed', true, 'person', nm, 'pay_rate', r.id, 'status', r.status, 'lines', to_jsonb(lines),
    'numbers', jsonb_build_object('annual_rate', r.annual_rate, 'hourly_rate', r.hourly_rate, 'contract_days', r.contract_days,
      'days_paid', r.days_paid, 'daily_rate', r.daily_rate, 'contract_amount', r.contract_amount, 'checks', r.checks,
      'check_amount', r.check_amount, 'last_check', r.last_check, 'first_check', r.first_check, 'calendar', c.code,
      'full_year_checks', full_checks));
end $$;

-- ===========================================================================
-- 11. Credentials and clearances
-- ===========================================================================
create or replace function save_credential(p_person uuid, p_type text, p_number text default null, p_issued date default null,
  p_expires date default null, p_cpe_hours numeric default null, p_document uuid default null, p_id uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; t credential_types; cur employee_credentials; me uuid := current_person_id(); cid uuid;
begin
  a := authorize('people.credential.save', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into t from credential_types where id = p_type and active;
  if not found then return refuse('people.credential.save', 'Choose a credential type from the catalog.', p_type); end if;
  if not exists (select 1 from people where id = p_person and active) then
    return refuse('people.credential.save', 'No active staff record for that person.', p_type);
  end if;
  if t.renew_years is not null and p_expires is null then
    return refuse('people.credential.save', format('%s renews every %s years. Enter its expiration date.', t.name, t.renew_years), p_type);
  end if;
  if p_expires is not null and p_issued is not null and p_expires <= p_issued then
    return refuse('people.credential.save', 'The expiration date must be after the issue date.', p_type);
  end if;
  if p_id is not null then
    select * into cur from employee_credentials where id = p_id;
    if not found then return refuse('people.credential.save', 'No such credential.', p_id::text); end if;
    if cur.entered_by is distinct from me and person_rank(me, 'human_resources') < 2 and not chief_over(me, 'human_resources') then
      return refuse('people.credential.save', 'Clerks change only their own entries. Ask a Specialist to correct it.', p_id::text);
    end if;
    update employee_credentials set credential_type = p_type, number = p_number, issued = p_issued, expires = p_expires,
      cpe_hours = p_cpe_hours, document = coalesce(p_document, document), verified_by = null, verified_at = null
    where id = p_id returning id into cid;
    delete from credential_alerts where credential = cid; -- a renewed credential starts its reminders over
  else
    insert into employee_credentials (person, credential_type, number, issued, expires, cpe_hours, document, entered_by)
    values (p_person, p_type, nullif(trim(p_number), ''), p_issued, p_expires, p_cpe_hours, p_document, me) returning id into cid;
  end if;
  return a || jsonb_build_object('id', cid);
end $$;

create or replace function verify_credential(p_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c employee_credentials;
begin
  select * into c from employee_credentials where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such credential.'); end if;
  a := authorize('people.credential.verify', 'human_resources', null, array[c.entered_by, c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.verified_at is not null then return refuse('people.credential.verify', 'Already verified.', p_id::text); end if;
  update employee_credentials set verified_by = current_person_id(), verified_at = now() where id = p_id;
  update onboarding_items set done_at = now(), done_by = current_person_id(), note = 'Verified ' || c.credential_type
  where person = c.person and item_key = 'credential' and done_at is null;
  return a;
end $$;

create or replace function record_background_check(p_person uuid, p_checked_on date, p_result text, p_kind text default 'Fingerprint (FAST)')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; bid uuid;
begin
  a := authorize('people.clearance.record', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_result not in ('Cleared', 'Needs review') then
    return refuse('people.clearance.record', 'Record only Cleared or Needs review. The criminal history record itself stays with DPS (TEC 22.083).', p_result);
  end if;
  if p_kind not in ('Fingerprint (FAST)', 'Name-based (DPS)') then
    return refuse('people.clearance.record', 'Kind is Fingerprint (FAST) or Name-based (DPS).', p_kind);
  end if;
  if p_checked_on is null or p_checked_on > current_date then
    return refuse('people.clearance.record', 'Enter the date the check came back (not a future date).', p_result);
  end if;
  insert into background_checks (person, kind, checked_on, result, entered_by)
  values (p_person, p_kind, p_checked_on, p_result, current_person_id()) returning id into bid;
  if p_result = 'Cleared' then
    update onboarding_items set done_at = now(), done_by = current_person_id(), note = 'Cleared ' || p_checked_on
    where person = p_person and item_key = 'clearance' and done_at is null;
  end if;
  return a || jsonb_build_object('id', bid);
end $$;

create or replace function save_credential_type(p_id text, p_name text, p_kind text, p_basis text, p_renew_years int default null,
  p_cpe_hours int default null, p_active boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.catalog.save', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id !~ '^[A-Z0-9][A-Z0-9_-]{1,30}$' then return refuse('people.catalog.save', 'Ids use capital letters, digits, - and _, like SBEC-CLASS.', p_id); end if;
  if p_kind not in ('Certificate', 'License', 'Training', 'Endorsement') then
    return refuse('people.catalog.save', 'Kind is Certificate, License, Training or Endorsement.', p_kind);
  end if;
  if coalesce(trim(p_basis), '') = '' then return refuse('people.catalog.save', 'Cite the law or policy that requires it.', p_id); end if;
  insert into credential_types (id, name, kind, renew_years, cpe_hours, basis, active)
  values (p_id, trim(p_name), p_kind, p_renew_years, p_cpe_hours, trim(p_basis), coalesce(p_active, true))
  on conflict (org_id, id) do update set name = excluded.name, kind = excluded.kind, renew_years = excluded.renew_years,
    cpe_hours = excluded.cpe_hours, basis = excluded.basis, active = excluded.active;
  return a;
end $$;

-- ===========================================================================
-- 12. Onboarding
-- ===========================================================================
create or replace function _hr_onboard(p_person uuid, p_template text, p_starts date) returns int
language plpgsql security definer set search_path = public as $$
declare t onboarding_templates; n int;
begin
  select * into t from onboarding_templates where id = p_template;
  if not found then return 0; end if;
  insert into onboarding_items (person, template, item_key, label, owner, due)
  select p_person, t.id, i ->> 'key', i ->> 'label', coalesce(i ->> 'owner', 'hr'), p_starts + coalesce((i ->> 'days')::int, 0)
  from jsonb_array_elements(t.items) i
  on conflict (person, template, item_key) do nothing;
  get diagnostics n = row_count;
  -- Items that are already true
  update onboarding_items set done_at = now(), note = 'Clearance already on file'
  where person = p_person and item_key = 'clearance' and done_at is null
    and exists (select 1 from background_checks b where b.person = p_person and b.result = 'Cleared');
  return n;
end $$;

create or replace function start_onboarding(p_person uuid, p_template text default 'new_hire', p_starts date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; n int;
begin
  a := authorize('people.onboarding.start', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from onboarding_templates where id = p_template) then
    return refuse('people.onboarding.start', 'No onboarding checklist ' || p_template || '.', p_template);
  end if;
  n := _hr_onboard(p_person, p_template, coalesce(p_starts, (select hire_date from hr_employees where person = p_person), current_date));
  return a || jsonb_build_object('items', n);
end $$;

-- The employee checks off their own items; HR checks off HR's. Clearance and credential items close themselves.
create or replace function complete_onboarding_item(p_id uuid, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; i onboarding_items; me uuid := current_person_id();
begin
  select * into i from onboarding_items where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such checklist item.'); end if;
  if i.done_at is not null then return jsonb_build_object('allowed', false, 'reason', 'Already done.'); end if;
  if i.item_key in ('clearance', 'credential') then
    return refuse('people.onboarding.complete', case i.item_key when 'clearance' then 'This closes itself when a cleared fingerprint check is recorded.'
      else 'This closes itself when HR verifies the credential.' end, p_id::text);
  end if;
  if i.owner = 'employee' then
    if i.person is distinct from me then
      return refuse('people.onboarding.complete', 'Only the new employee checks off their own items.', p_id::text);
    end if;
    perform write_audit('people.onboarding.complete', 'Allowed', i.item_key);
  else
    a := authorize('people.onboarding.complete', 'human_resources', null, array[i.person]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  update onboarding_items set done_at = now(), done_by = me, note = coalesce(p_note, note) where id = p_id;
  if not exists (select 1 from onboarding_items where person = i.person and template = i.template and done_at is null) then
    perform _publish('people.onboarding.completed', jsonb_build_object('person', i.person, 'template', i.template), null);
  end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 13. The employee's own view (the start of the employee portal)
-- ===========================================================================
create or replace function my_hr() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); e hr_employees; pos record; cal work_calendars; sup uuid;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your HR records.');
  end if;
  select * into e from hr_employees where person = me;
  select p.code, p.title, p.calendar_code, p.campus, x.starts into pos
  from position_assignments x join positions p on p.id = x.position
  where x.person = me and x.ends is null order by x.starts desc limit 1;
  if pos.calendar_code is not null then
    select * into cal from work_calendars where id = _hr_calendar(pos.calendar_code, null, current_date);
  end if;
  sup := hr_supervisor(me);
  return jsonb_build_object('allowed', true,
    'person', (select jsonb_build_object('id', id, 'name', full_name, 'title', title, 'employee_id', employee_id) from people where id = me),
    'employee', case when e.person is null then null else to_jsonb(e) - 'org_id' - 'created_by' end,
    'position', case when pos.code is null then null else jsonb_build_object('code', pos.code, 'title', pos.title, 'since', pos.starts,
      'campus', (select name from records where id = pos.campus)) end,
    'supervisor', (select full_name from people where id = sup),
    'calendar', case when cal.id is null then null else jsonb_build_object('code', cal.code, 'school_year', cal.school_year, 'name', cal.name,
      'first_day', cal.first_day, 'last_day', cal.last_day,
      'contract_days', (select count(*) from calendar_workdays where calendar = cal.id),
      'days_worked', (select count(*) from calendar_workdays where calendar = cal.id and day < current_date),
      'pay_dates', (select coalesce(jsonb_agg(pay_date order by pay_date), '[]') from pay_dates where calendar = cal.id),
      'next_pay', (select min(pay_date) from pay_dates where calendar = cal.id and pay_date >= current_date)) end,
    'credentials', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'credential', credential, 'kind', kind, 'number', number,
      'expires', expires, 'status', status, 'days_left', days_left, 'verified', verified) order by expires nulls last), '[]')
      from credential_status where person = me),
    'clearance', (select max(checked_on) from background_checks where person = me and result = 'Cleared'),
    'onboarding', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'label', label, 'owner', owner, 'due', due, 'done', done_at is not null)
      order by done_at nulls first, due), '[]') from onboarding_items where person = me),
    'pay', (select pay_explainer(null)));
end $$;

-- ===========================================================================
-- 14. The hourly sweep: each expiry stage raised once, with a task for the employee and their supervisor
-- ===========================================================================
create or replace function hr_sweep() returns jsonb
language plpgsql security definer set search_path = public as $$
declare c record; v_stage text; ev bigint; tid uuid; sup uuid; n_exp int := 0; n_crit int := 0; n_gone int := 0;
  warn int := hr_setting_int('hr_credential_warn_days', 90); crit int := hr_setting_int('hr_credential_critical_days', 30);
begin
  if current_org() is null then return jsonb_build_object('skipped', 'no organization'); end if;
  for c in select x.id, x.person, x.expires, x.credential_type, t.name, p.full_name
      from employee_credentials x join credential_types t on t.org_id = x.org_id and t.id = x.credential_type
      join people p on p.id = x.person
      join hr_employees e on e.person = x.person and e.status <> 'Terminated'
      where x.expires is not null and x.expires <= current_date + warn loop
    v_stage := case when c.expires < current_date then 'Expired' when c.expires <= current_date + crit then 'Critical' else 'Expiring' end;
    continue when exists (select 1 from credential_alerts a where a.credential = c.id and a.stage = v_stage);
    ev := _publish(case when v_stage = 'Expired' then 'people.credential.expired' else 'people.credential.expiring' end,
      jsonb_build_object('credential', c.id, 'person', c.person, 'type', c.credential_type, 'expires', c.expires, 'stage', v_stage), null);
    insert into credential_alerts (credential, stage, event) values (c.id, v_stage, ev);
    insert into tasks (kind, title, details, due)
    values ('other', format('%s: %s %s', c.full_name, c.name, case when v_stage = 'Expired' then 'has expired' else 'expires ' || to_char(c.expires, 'FMMon FMDD, YYYY') end),
      format('Renew and send the new %s to Human Resources. %s', c.name, case when v_stage = 'Expired'
        then 'An expired credential may mean the person can''t do the job it covers until it is renewed.'
        else 'Start now so it doesn''t lapse.' end), least(c.expires, current_date + 14))
    returning id into tid;
    insert into task_assignments (task_id, assignee) values (tid, c.person);
    perform _publish('core.task.assigned', jsonb_build_object('task', tid, 'assignee', c.person), ev);
    sup := hr_supervisor(c.person);
    if sup is not null and sup <> c.person then
      insert into task_assignments (task_id, assignee) values (tid, sup);
      perform _publish('core.task.assigned', jsonb_build_object('task', tid, 'assignee', sup), ev);
    end if;
    if v_stage = 'Expiring' then n_exp := n_exp + 1; elsif v_stage = 'Critical' then n_crit := n_crit + 1; else n_gone := n_gone + 1; end if;
  end loop;
  return jsonb_build_object('expiring', n_exp, 'critical', n_crit, 'expired', n_gone);
end $$;

-- The all-districts sweep runs HR's sweep in each organization too
do $$
declare def text;
begin
  select pg_get_functiondef('sweep_all_organizations()'::regprocedure) into def;
  def := replace(def, E'\r', '');
  if def is null or position('facilities_sweep()' in def) = 0 then raise exception 'hr: sweep_all_organizations changed; update this migration'; end if;
  if position('hr_sweep()' in def) = 0 then
    execute replace(def, 'facilities_sweep()', 'facilities_sweep() || jsonb_build_object(''hr'', hr_sweep())');
  end if;
end $$;

-- ===========================================================================
-- 15. Events: HR hands payroll to the CFO's stack, and access to IT
-- ===========================================================================
insert into subscriptions (stack, pattern, purpose) values
  ('finance', 'people.pay_rate.approved', 'Payroll: pay the approved check amount from the first check date; deductions stay with payroll'),
  ('finance', 'people.employee.hired', 'Payroll: add the employee to the next payroll and charge the position''s account'),
  ('finance', 'people.employee.terminated', 'Payroll: final check, stop deductions, TRS and COBRA notices'),
  ('finance', 'people.calendar.saved', 'Payroll: load the pay dates for the calendar'),
  ('finance', 'people.position.vacated', 'Budget: release the vacant position''s salary encumbrance'),
  ('technology', 'people.employee.hired', 'Create the new employee''s accounts')
on conflict do nothing;

-- ===========================================================================
-- 16. Bulk import: credential types, positions, credentials, clearances
-- ===========================================================================
insert into import_kinds (kind, title, description, who, columns, sort) values
('credential_types', 'Credential types', 'Certificates, licenses and trainings the district tracks, and how often each renews.', 'Human Resources (Manager+)',
 '[{"name": "id", "required": true, "type": "text", "help": "Short id in capitals. Never changes.", "example": "SBEC-CLASS"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Standard Classroom Teacher certificate"}, {"name": "kind", "required": true, "type": "Certificate | License | Training | Endorsement", "help": "", "example": "Certificate"}, {"name": "renew_years", "required": false, "type": "number", "help": "Blank = never expires.", "example": "5"}, {"name": "cpe_hours", "required": false, "type": "number", "help": "Continuing education hours to renew.", "example": "150"}, {"name": "basis", "required": true, "type": "text", "help": "The law or policy that requires it.", "example": "TEC 21.003; 19 TAC ch. 232"}]'::jsonb, 30),
('positions', 'Positions', 'Budgeted positions: campus, calendar, account and the credential the job requires. Load credential types first.', 'Human Resources (Manager+)',
 '[{"name": "code", "required": true, "type": "text", "help": "Position number.", "example": "T-RBE-014"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Teacher, Grade 3"}, {"name": "campus_key", "required": false, "type": "location key", "help": "", "example": "RBE"}, {"name": "department", "required": false, "type": "org unit id", "help": "For central-office positions.", "example": ""}, {"name": "calendar_code", "required": false, "type": "calendar code", "help": "Work calendar, e.g. 187SEP.", "example": "187SEP"}, {"name": "fte", "required": false, "type": "number", "help": "1 = full time.", "example": "1"}, {"name": "account_key", "required": false, "type": "account code key", "help": "Budget account that pays it.", "example": "SAL-TCH"}, {"name": "credential_type", "required": false, "type": "credential type id", "help": "What the job requires (TEC 21.003).", "example": "SBEC-CLASS"}, {"name": "pay_grade", "required": false, "type": "text", "help": "", "example": "Teacher scale"}, {"name": "reports_to_code", "required": false, "type": "position number", "help": "The supervisor''s position. Load it first.", "example": "P-RBE-001"}]'::jsonb, 31),
('credentials', 'Employee credentials', 'Each employee''s certificates, licenses and trainings with dates. Matched by employee id, never a Social Security number.', 'Human Resources (Clerk+)',
 '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id, as on Core › People.", "example": "E10442"}, {"name": "credential_type", "required": true, "type": "credential type id", "help": "", "example": "SBEC-CLASS"}, {"name": "number", "required": false, "type": "text", "help": "Certificate or license number.", "example": "1234567"}, {"name": "issued", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2023-06-01"}, {"name": "expires", "required": false, "type": "date YYYY-MM-DD", "help": "Required when the type renews.", "example": "2028-06-01"}, {"name": "cpe_hours", "required": false, "type": "number", "help": "Hours completed toward renewal.", "example": "60"}]'::jsonb, 32),
('clearances', 'Clearances', 'The date and result of each fingerprint check. Only Cleared or Needs review; the record itself stays with DPS (TEC 22.083).', 'Human Resources (Specialist+)',
 '[{"name": "employee_id", "required": true, "type": "text", "help": "", "example": "E10442"}, {"name": "checked_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-07-15"}, {"name": "result", "required": true, "type": "Cleared | Needs review", "help": "", "example": "Cleared"}, {"name": "kind", "required": false, "type": "Fingerprint (FAST) | Name-based (DPS)", "help": "", "example": "Fingerprint (FAST)"}]'::jsonb, 33)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;

do $$
declare def text; add text := $add$
    when 'credential_types' then
      perform _ok(save_credential_type(_cell(r,'id'), _cell(r,'name'), _cell(r,'kind'), _cell(r,'basis'), _cell(r,'renew_years')::int, _cell(r,'cpe_hours')::int));
      return 'Saved ' || _cell(r,'id');
    when 'positions' then
      perform _ok(save_position(_cell(r,'code'), _cell(r,'title'), _cell(r,'campus_key'), _cell(r,'department'), _cell(r,'calendar_code'),
        coalesce(_cell(r,'fte')::numeric, 1), _cell(r,'account_key'), _cell(r,'credential_type'), _cell(r,'pay_grade'), null, _cell(r,'reports_to_code')));
      return 'Saved ' || _cell(r,'code');
    when 'credentials' then
      perform _ok(save_credential(_hr_person(_cell(r,'employee_id')), _cell(r,'credential_type'), _cell(r,'number'), _cell(r,'issued')::date,
        _cell(r,'expires')::date, _cell(r,'cpe_hours')::numeric));
      return 'Saved ' || _cell(r,'credential_type') || ' for ' || _cell(r,'employee_id');
    when 'clearances' then
      perform _ok(record_background_check(_hr_person(_cell(r,'employee_id')), _cell(r,'checked_on')::date, _cell(r,'result'),
        coalesce(_cell(r,'kind'), 'Fingerprint (FAST)')));
      return 'Recorded ' || _cell(r,'employee_id');
    else
$add$;
begin
  select pg_get_functiondef('_import_row(text, jsonb)'::regprocedure) into def;
  def := replace(def, E'\r', '');
  if def is null or def !~ 'else\s+raise exception ''Unknown import kind' then raise exception 'hr: _import_row changed; update this migration'; end if;
  if position('''credential_types''' in def) = 0 then
    execute regexp_replace(def, 'else(\s+raise exception ''Unknown import kind)', add || '\1');
  end if;
end $$;

-- ===========================================================================
-- 17. Function access
-- ===========================================================================
do $$
declare f text;
begin
  -- Server-only helpers
  foreach f in array array['_hr_record(text, text)', '_hr_person(text, text)', '_hr_calendar(text, text, date)',
      '_hr_pay_math(uuid, date, text, numeric, numeric, numeric)', '_hr_onboard(uuid, text, date)', 'hr_sweep()'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke all on function %s from authenticated', f); end if;
  end loop;
  -- Called by row-level security and views, and the app's server functions
  foreach f in array array['hr_setting_int(text, int)', 'hr_staff(uuid)', 'hr_supervisor(uuid)', 'hr_reports_to(uuid, uuid)',
      'hr_can_see(uuid)', 'hr_pay_visible(uuid)',
      'save_work_calendar(text, text, text, date, date, date[], date, date[], text)',
      'save_position(text, text, text, text, text, numeric, text, text, text, text, text)',
      'hire_employee(uuid, text, date, text, text, text)', 'terminate_employee(uuid, date, text)',
      'enter_pay_rate(uuid, text, date, text, numeric, numeric, numeric, text, text)', 'approve_pay_rate(uuid)', 'pay_explainer(uuid)',
      'save_credential(uuid, text, text, date, date, numeric, uuid, uuid)', 'verify_credential(uuid)',
      'record_background_check(uuid, date, text, text)', 'save_credential_type(text, text, text, text, int, int, boolean)',
      'start_onboarding(uuid, text, date)', 'complete_onboarding_item(uuid, text)', 'my_hr()'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('grant execute on function %s to authenticated', f); end if;
  end loop;
end $$;

select _hand_functions_to_app();
