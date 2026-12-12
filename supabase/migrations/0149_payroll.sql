-- 0149 Wave 1, Phase D: payroll (docs/work-orders/2026-12-03-money-and-people-loop.md). Decision 0003: G1 (synthetic
-- data only; releasing a pay run refuses outside a demo organization until the CFO office turns it on) and G4 (last
-- four only for bank details; no Social Security number anywhere).
--
-- HR sets pay and never pays; payroll pays and never sets. Payroll learns a person's pay only from HR's events and keeps
-- the fact with the trace of the event that set it. It never reads an HR table and never copies a name or address.
--
-- WHAT IS BUILT, AND WHAT WAITS FOR A SOURCE FILE (none of P-01 to P-07 is supplied):
--   PY-01 foundation, PY-04 gross pay and the draft run, PY-08 approve, release and post, PY-09 pay stubs: built.
--   PY-02 elections: deposit elections (bank name and last four) are built. A W-4 is stored as the form's own fields,
--         and the screen says "Pause and confirm": the form's meaning is P-01's.
--   PY-03 codes: the district's own earnings and deduction codes are built. Whether a code reduces taxable or TRS
--         wages is a flag set only from P-01 or P-03; while any code in a run has an unset flag, the run cannot be
--         approved, and the exception names the code.
--   PY-05 federal taxes and PY-06 TRS: the tables (tax_tables, trs_rates) exist, empty. While they are empty for the
--         pay date, every run has the blocking exception "Pause and confirm" and cannot be approved.
--         UNVERIFIED — LEGAL REVIEW REQUIRED.
--   PY-07 withholding orders: recorded with their document; not deducted. A run with an order on file has the
--         blocking exception "Order on file. Pause and confirm." UNVERIFIED — LEGAL REVIEW REQUIRED.
--   PY-08 direct deposit waits for V-19: every paycheck is a check, numbered from payment_numbers.
--   PY-10 period reports: a totals worksheet only, labelled unverified, no file. UNVERIFIED — LEGAL REVIEW REQUIRED.
--   PY-11: the comparison runs against a register in K12 Stack's own template (import kind payroll_register); no
--         other system's layout is built without a real sample.
--
-- POSTING. On release payroll publishes payroll.run.released with the balanced lines; the finance module posts one
-- journal entry for the run (the same closed-month rule as every automatic entry): each earning to the position's
-- account, net pay to cash, and every amount withheld or owed by the district to accounts payable, with a payroll
-- liability row per code and payee.
--
-- Retention of pay runs, lines and paychecks: not read from the knowledge base here. UNVERIFIED — LEGAL REVIEW
-- REQUIRED. They carry the legal hold guard; no function deletes them.

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, null, x.n, o.id from organizations o, (values
  ('payroll.setup',          'Specialist', 'Payroll: groups, codes, deductions, elections entered from a paper form'),
  ('payroll.adjust',         'Specialist', 'Payroll: enter a one-time adjustment'),
  ('payroll.adjust.approve', 'Manager',    'Payroll: approve an adjustment (never whoever entered it)'),
  ('payroll.run.draft',      'Specialist', 'Payroll: draft a pay run'),
  ('payroll.run.approve',    'Manager',    'Payroll: approve a pay run (never whoever drafted it)'),
  ('payroll.run.release',    'Manager',    'Payroll: release an approved pay run. MONEY (never the drafter; never whoever hired someone it first pays)'),
  ('payroll.check.void',     'Manager',    'Payroll: void a paycheck (never whoever released the run)'),
  ('payroll.cutover.sign',   'Director',   'Payroll: the chief over Payroll signs the cut-over (checked in the function)'),
  ('payroll.release.enable', 'Director',   'The chief over Payroll turns real releases on, only after the cut-over is signed')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'payroll'
 where action like 'payroll.%' and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'payroll');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Payroll', v.label, v.value_type, v.owner
  from organizations o, (values
  ('payroll_release_enabled', 'false'::jsonb, 'Owner decision 0003 (G1): pay runs move real money only after the entity owns the project, a second reviewer is named and the district has signed its payroll cut-over.', 'Release real pay runs', 'boolean', 'cfo'),
  ('payroll_variance_percent', '10'::jsonb, 'A district choice. No law sets it. A person whose pay changes by more than this from the last run is listed for review.', 'Flag a change in pay over this percent', 'number', 'department:payroll'),
  ('payroll_social_security', '"unknown"'::jsonb, 'A fact about the district: whether it takes part in Social Security. Until it is set, Social Security tax cannot be figured.', 'Does the district take part in Social Security?', 'text', 'cfo')
  ) v(key, value, basis, label, value_type, owner)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ global: tables from the source files (empty)
create table tax_tables (
  tax_year      int not null,
  kind          text not null check (kind in ('federal_withholding', 'fica')),
  frequency     text not null default 'any',
  filing_status text not null default 'any',
  rows          jsonb not null,               -- federal: [{over, base, rate}]; fica: {ss_rate, ss_wage_base, medicare_rate}
  source_id     text not null,                -- P-01
  source_ref    text not null,                -- the table and page it was read from
  verified      date not null,
  primary key (tax_year, kind, frequency, filing_status)
);
create table trs_rates (
  school_year   text not null primary key,    -- e.g. 2026-27
  member_rate   numeric(6,5) not null,
  employer_rate numeric(6,5) not null,
  source_id     text not null,                -- P-03
  source_ref    text not null,
  verified      date not null
);
do $$ declare t text; begin
  foreach t in array array['tax_tables', 'trs_rates'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (true)', t || '_read', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $$;

-- ------------------------------------------------------------------ per district
create table pay_groups (
  id        text not null check (id ~ '^[A-Z0-9_-]+$'),
  name      text not null,
  frequency text not null check (frequency in ('monthly', 'semimonthly', 'biweekly', 'weekly')),
  pay_type  text not null default 'Salaried' check (pay_type in ('Salaried', 'Hourly'))
);
create table payroll_people (
  person         uuid not null references people(id),
  employee_id    text,
  pay_group      text,
  status         text not null default 'Active' check (status in ('Active', 'Ended')),
  pay_type       text check (pay_type in ('Salaried', 'Hourly')),
  check_amount   numeric(12,2),
  checks         int,
  hourly_rate    numeric(10,4),
  daily_rate     numeric(10,2),
  first_check    date,
  last_check     numeric(12,2),               -- the amount of the final check of the contract (HR rounds the remainder into it)
  starts         date,
  ends           date,
  account        uuid references records(id),
  trs_eligible   boolean,                     -- from HR; null until HR says
  hired_by       uuid references people(id),  -- whoever hired them cannot release the first run that pays them
  trace          bigint references events(id),
  updated_at     timestamptz not null default now()
);
create table pay_hours (
  timesheet      uuid not null,
  person         uuid not null references people(id),
  week_start     date not null,
  week_end       date not null,
  regular_hours  numeric(7,2) not null default 0,
  overtime_hours numeric(7,2) not null default 0,
  regular_rate   numeric(10,4) not null default 0,
  overtime_rate  numeric(10,4) not null default 0,
  status         text not null default 'Approved' check (status in ('Approved', 'Held')),
  paid_run       text,
  trace          bigint references events(id)
);
create table pay_docks (
  source    text not null,                  -- the absence or discipline case that docked it
  kind      text not null default 'absence' check (kind in ('absence', 'suspension')),
  person    uuid not null references people(id),
  amount    numeric(12,2) not null,
  status    text not null default 'Open' check (status in ('Open', 'Reversed')),
  paid_run  text,
  trace     bigint references events(id)
);
create table earning_codes (
  code              text not null check (code ~ '^[A-Z0-9_]+$'),
  name              text not null,
  federal_taxable   boolean,                  -- from P-01 only
  trs_creditable    boolean                   -- from P-03 only
);
create table deduction_codes (
  code            text not null check (code ~ '^[A-Z0-9_]+$'),
  name            text not null,
  side            text not null default 'employee' check (side in ('employee', 'employer')),
  reduces_federal boolean,                    -- from P-01 only
  reduces_trs     boolean,                    -- from P-03 only
  annual_limit    numeric(12,2),
  payee           uuid references records(id) -- a vendor
);
create table person_deductions (
  person  uuid not null references people(id),
  code    text not null,
  amount  numeric(12,2),
  percent numeric(6,4),
  starts  date not null,
  ends    date,
  check (num_nonnulls(amount, percent) = 1)
);
create table tax_elections (
  person     uuid not null references people(id),
  effective  date not null,
  form       jsonb not null,                  -- the W-4's own fields, as written; its meaning is P-01's
  document   uuid references documents(id),
  entered_by uuid references people(id),
  trace      bigint references events(id),
  entered_at timestamptz not null default now()
);
create table deposit_elections (
  person     uuid not null references people(id),
  effective  date not null,
  bank_name  text not null,
  last4      text not null check (last4 ~ '^\d{4}$'),   -- G4: never the whole number
  entered_by uuid references people(id),
  trace      bigint references events(id),
  entered_at timestamptz not null default now()
);
create table withholding_orders (
  id        uuid primary key default gen_random_uuid(),
  person    uuid not null references people(id),
  kind      text not null,
  amount    numeric(12,2),
  percent   numeric(6,4),
  priority  int not null default 1,
  payee     text not null,
  starts    date not null,
  ends      date,
  document  uuid references documents(id),
  entered_by uuid references people(id)
);
create sequence if not exists pay_run_no start 101;
create sequence if not exists paycheck_no start 1001;
grant usage on sequence pay_run_no, paycheck_no to k12_app, authenticated;
create table pay_runs (
  id           text primary key default 'PR-' || nextval('pay_run_no'),
  pay_group    text not null,
  pay_date     date not null,
  kind         text not null default 'regular' check (kind in ('regular', 'off_cycle')),
  only_person  uuid references people(id),   -- an off-cycle run for one person (a reissued check)
  status       text not null default 'Draft' check (status in ('Draft', 'Submitted', 'Approved', 'Released')),
  drafted_by   uuid references people(id),
  drafted_at   timestamptz not null default now(),
  approved_by  uuid references people(id),
  approved_at  timestamptz,
  released_by  uuid references people(id),
  released_at  timestamptz,
  gross        numeric(14,2),
  net          numeric(14,2),
  entry        text                          -- the journal entry finance posted
);
create table pay_run_lines (
  run         text not null references pay_runs(id),
  person      uuid not null references people(id),
  kind        text not null check (kind in ('earning', 'deduction', 'tax', 'employer')),
  code        text not null,
  amount      numeric(12,2) not null,
  hours       numeric(7,2),
  rate        numeric(10,4),
  account     uuid references records(id),
  inputs      jsonb not null default '{}',
  explanation text not null
);
create table pay_run_exceptions (
  run      text not null references pay_runs(id),
  person   uuid references people(id),
  kind     text not null,
  blocking boolean not null,
  message  text not null
);
create table pay_adjustments (
  id          uuid primary key default gen_random_uuid(),
  person      uuid not null references people(id),
  code        text not null,
  amount      numeric(12,2) not null,
  note        text not null,
  entered_by  uuid references people(id),
  approved_by uuid references people(id),
  status      text not null default 'Pending' check (status in ('Pending', 'Approved', 'Paid')),
  paid_run    text
);
create table paychecks (
  id         text primary key default 'PC-' || nextval('paycheck_no'),
  run        text not null references pay_runs(id),
  person     uuid not null references people(id),
  gross      numeric(12,2) not null,
  net        numeric(12,2) not null,
  method     text not null default 'check' check (method in ('check', 'direct_deposit')),
  number     bigint,
  pay_date   date not null,
  status     text not null default 'Issued' check (status in ('Issued', 'Voided')),
  voided_by  uuid references people(id),
  void_reason text,
  reissued_as text
);
create table payroll_liabilities (
  run      text not null references pay_runs(id),
  paycheck text references paychecks(id),
  code     text not null,
  payee    text not null,
  amount   numeric(12,2) not null,
  status   text not null default 'Open' check (status in ('Open', 'Paid', 'Voided'))
);
create table payroll_register_lines (
  pay_date    date not null,
  employee_id text not null,
  code        text not null,
  amount      numeric(12,2) not null,
  loaded_by   uuid references people(id),
  loaded_at   timestamptz not null default now()
);
create table payroll_ytd_opening (           -- PY-11: year-to-date amounts brought over from the old system
  employee_id text not null,
  tax_year    int not null,
  code        text not null,
  amount      numeric(12,2) not null,
  loaded_by   uuid references people(id),
  loaded_at   timestamptz not null default now()
);
create table payroll_cutover (
  signed_by uuid references people(id),
  signed_at timestamptz,
  compared_run text,
  differences int
);
select _org_table(t) from unnest(array['pay_groups', 'payroll_people', 'pay_hours', 'pay_docks', 'earning_codes', 'deduction_codes',
  'person_deductions', 'tax_elections', 'deposit_elections', 'withholding_orders', 'pay_runs', 'pay_run_lines', 'pay_run_exceptions',
  'pay_adjustments', 'paychecks', 'payroll_liabilities', 'payroll_register_lines', 'payroll_ytd_opening', 'payroll_cutover']::regclass[]) t;
alter table pay_groups add primary key (org_id, id);
alter table payroll_people add primary key (org_id, person);
alter table pay_hours add primary key (org_id, timesheet);
alter table pay_docks add primary key (org_id, source);
alter table earning_codes add primary key (org_id, code);
alter table deduction_codes add primary key (org_id, code);
alter table payroll_cutover add column id int not null default 1 check (id = 1);
alter table payroll_cutover add primary key (org_id, id);
create index on pay_run_lines (run, person);
create index on pay_run_exceptions (run);
select _legal_hold_guard_on(t) from unnest(array['pay_runs', 'pay_run_lines', 'paychecks', 'payroll_liabilities', 'tax_elections',
  'deposit_elections', 'withholding_orders']::regclass[]) t;

-- Who can read: Payroll and the chief over it. An employee reads their own through the Employee Stack's pay stubs.
create or replace function payroll_staff() returns boolean language sql stable security definer set search_path = public as $$
  select person_rank(current_person_id(), 'payroll') >= 1 or chief_over(current_person_id(), 'payroll')
$$;
do $$ declare t text; begin
  foreach t in array array['pay_groups', 'payroll_people', 'pay_hours', 'pay_docks', 'earning_codes', 'deduction_codes', 'person_deductions',
                           'deposit_elections', 'pay_runs', 'pay_run_lines', 'pay_run_exceptions', 'pay_adjustments', 'paychecks',
                           'payroll_liabilities', 'payroll_register_lines', 'payroll_ytd_opening', 'payroll_cutover'] loop
    execute format('create policy payroll_staff on %I for select to authenticated using ((select payroll_staff()))', t);
  end loop;
end $$;
-- Tax elections and withholding orders: payroll Managers and above only (PY-07)
create or replace function payroll_manager() returns boolean language sql stable security definer set search_path = public as $$
  select person_rank(current_person_id(), 'payroll') >= 3 or chief_over(current_person_id(), 'payroll')
$$;
create policy payroll_managers on tax_elections for select to authenticated using ((select payroll_manager()));
create policy payroll_managers on withholding_orders for select to authenticated using ((select payroll_manager()));

-- Every district starts with its basic earnings codes, flags unset (set from P-01 and P-03 only)
insert into earning_codes (org_id, code, name)
select o.id, c.code, c.name from organizations o, (values ('REG', 'Regular pay'), ('OT', 'Overtime'), ('DOCK', 'Unpaid absence'), ('ADJ', 'One-time adjustment')) c(code, name)
on conflict do nothing;

-- ------------------------------------------------------------------ PY-01 HR's events
create or replace function _payroll_person(p_person uuid) returns payroll_people language plpgsql security definer set search_path = public as $$
declare r payroll_people;
begin
  select * into r from payroll_people where person = p_person;
  if not found then insert into payroll_people (person) values (p_person) returning * into r; end if;
  return r;
end $$;

create or replace function payroll_on_hired(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  perform _payroll_person((e.payload ->> 'person')::uuid);
  update payroll_people set employee_id = e.payload ->> 'employee_id', starts = (e.payload ->> 'starts')::date, status = 'Active', ends = null,
         pay_type = coalesce(e.payload ->> 'pay_type', pay_type), account = coalesce((e.payload ->> 'account')::uuid, account),
         hired_by = e.actor, trace = p_event, updated_at = now()
   where person = (e.payload ->> 'person')::uuid;
end $$;

create or replace function payroll_on_pay_rate(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb;
begin
  select * into e from events where id = p_event; p := e.payload;
  perform _payroll_person((p ->> 'person')::uuid);
  update payroll_people set employee_id = coalesce(p ->> 'employee_id', employee_id), pay_type = p ->> 'pay_type',
         check_amount = (p ->> 'check_amount')::numeric, checks = (p ->> 'checks')::int, hourly_rate = (p ->> 'hourly_rate')::numeric,
         daily_rate = (p ->> 'daily_rate')::numeric, first_check = (p ->> 'first_check')::date, last_check = (p ->> 'last_check')::numeric,
         account = coalesce((p ->> 'account')::uuid, account), trace = p_event, updated_at = now()
   where person = (p ->> 'person')::uuid;
end $$;

create or replace function payroll_on_terminated(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  perform _payroll_person((e.payload ->> 'person')::uuid);
  update payroll_people set status = 'Ended', ends = (e.payload ->> 'last_day')::date, trace = p_event, updated_at = now()
   where person = (e.payload ->> 'person')::uuid;
end $$;

create or replace function payroll_on_timesheet(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb;
begin
  select * into e from events where id = p_event; p := e.payload;
  if e.name = 'people.timesheet.approved' then
    insert into pay_hours (timesheet, person, week_start, week_end, regular_hours, overtime_hours, regular_rate, overtime_rate, status, trace)
      values ((p ->> 'timesheet')::uuid, (p ->> 'person')::uuid, (p ->> 'week_start')::date, (p ->> 'week_end')::date,
              coalesce((p ->> 'regular_hours')::numeric, 0), coalesce((p ->> 'overtime_hours')::numeric, 0),
              coalesce((p ->> 'regular_rate')::numeric, 0), coalesce((p ->> 'overtime_rate')::numeric, 0), 'Approved', p_event)
      on conflict (org_id, timesheet) do update set regular_hours = excluded.regular_hours, overtime_hours = excluded.overtime_hours,
        regular_rate = excluded.regular_rate, overtime_rate = excluded.overtime_rate, status = 'Approved', trace = p_event
      where pay_hours.paid_run is null;
  else   -- reopened: hold the hours until HR approves the week again
    update pay_hours set status = 'Held', trace = p_event where timesheet = (p ->> 'timesheet')::uuid and paid_run is null;
  end if;
end $$;

create or replace function payroll_on_absence(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb; src text; k text;
begin
  select * into e from events where id = p_event; p := e.payload;
  k := case when e.name like 'people.discipline.%' then 'suspension' else 'absence' end;
  src := coalesce(p ->> 'absence', p ->> 'case');
  if e.name in ('people.absence.approved', 'people.discipline.suspension') then
    if coalesce((p ->> 'dock_amount')::numeric, 0) > 0 then
      insert into pay_docks (source, kind, person, amount, trace) values (src, k, (p ->> 'person')::uuid, (p ->> 'dock_amount')::numeric, p_event)
        on conflict (org_id, source) do update set amount = excluded.amount, status = 'Open', trace = p_event where pay_docks.paid_run is null;
    end if;
  else   -- cancelled or rescinded: give it back if it has not been paid; if it has, payroll enters an adjustment
    update pay_docks set status = 'Reversed', trace = p_event where source = src and paid_run is null;
    if exists (select 1 from pay_docks where source = src and paid_run is not null) then
      perform write_audit('payroll.dock.reverse', 'Denied', format('%s was already docked in a released run. Enter an adjustment to pay it back.', src));
    end if;
  end if;
end $$;

-- The finance module's placeholder subscriptions (0016, 0019, 0020) were payroll's all along: they move to the module.
insert into subscriptions (stack, pattern, purpose, handler)
  select 'payroll', pattern, purpose, null from subscriptions where stack = 'finance' and purpose like 'Payroll:%' and handler is null
on conflict (stack, pattern) do nothing;
delete from subscriptions where stack = 'finance' and purpose like 'Payroll:%' and handler is null;
update subscriptions set purpose = 'Budget: the position''s approved annual rate'
 where stack = 'finance' and pattern = 'people.pay_rate.approved';
insert into subscriptions (stack, pattern, purpose, handler) values
  ('payroll', 'people.employee.hired', 'Payroll: add the employee and charge the position''s account', 'payroll_on_hired'),
  ('payroll', 'people.pay_rate.approved', 'Payroll: pay the approved check amount from the first check date', 'payroll_on_pay_rate'),
  ('payroll', 'people.employee.terminated', 'Payroll: the last check, then stop', 'payroll_on_terminated'),
  ('payroll', 'people.timesheet.approved', 'Payroll: pay the approved regular and overtime hours', 'payroll_on_timesheet'),
  ('payroll', 'people.timesheet.reopened', 'Payroll: hold a reopened week''s hours', 'payroll_on_timesheet'),
  ('payroll', 'people.absence.approved', 'Payroll: dock unpaid days at the daily rate', 'payroll_on_absence'),
  ('payroll', 'people.absence.cancelled', 'Payroll: give back docked pay', 'payroll_on_absence'),
  ('payroll', 'people.discipline.suspension', 'Payroll: dock the suspension days at the daily rate', 'payroll_on_absence'),
  ('payroll', 'people.discipline.rescinded', 'Payroll: give back pay docked for a rescinded suspension', 'payroll_on_absence'),
  ('payroll', 'employee.withholding.submitted', 'Payroll: an employee''s own W-4, kept as written (its meaning is P-01''s)', 'payroll_on_election'),
  ('payroll', 'employee.deposit.submitted', 'Payroll: an employee''s deposit election, bank name and last four only', 'payroll_on_election')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- PY-02. The Employee Stack collects an employee's own forms and announces them; payroll keeps what it may. No Social
-- Security number is kept, and a bank account is its last four digits.
-- (The work order named these employee.w4.submitted and employee.deposit.submitted; event names allow no digits, so the
-- W-4 event is employee.withholding.submitted.)
create or replace function payroll_on_election(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb; l4 text;
begin
  select * into e from events where id = p_event; p := e.payload;
  perform _payroll_person((p ->> 'person')::uuid);
  if e.name = 'employee.deposit.submitted' then
    l4 := right(regexp_replace(coalesce(p ->> 'last4', p ->> 'account', ''), '\D', '', 'g'), 4);
    if length(l4) = 4 and coalesce(trim(p ->> 'bank_name'), '') <> '' then
      insert into deposit_elections (person, effective, bank_name, last4, entered_by, trace)
        values ((p ->> 'person')::uuid, coalesce((p ->> 'effective')::date, current_date), trim(p ->> 'bank_name'), l4, e.actor, p_event);
    end if;
  else
    insert into tax_elections (person, effective, form, entered_by, trace)
      values ((p ->> 'person')::uuid, coalesce((p ->> 'effective')::date, current_date),
              coalesce(p -> 'form', '{}') - 'ssn' - 'social_security_number' - 'tin', e.actor, p_event);
  end if;
end $$;

-- A district that turns Payroll on after HR has been running catches up from HR's events, oldest first. Payroll still
-- learns only from events: it never reads HR's tables.
create or replace function _payroll_catch_up() returns int language plpgsql security definer set search_path = public as $$
declare e record; n int := 0;
begin
  for e in select v.id, s.handler from events v join subscriptions s on s.stack = 'payroll' and v.name like replace(s.pattern, '*', '%')
            where s.handler is not null order by v.id loop
    execute format('select %s($1)', e.handler::regproc) using e.id;
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function _payroll_catch_up() from public, anon, authenticated;

-- ------------------------------------------------------------------ PY-02, PY-03, PY-07 setup
create or replace function save_pay_group(p_id text, p_name text, p_frequency text, p_pay_type text default 'Salaried') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('payroll.setup', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into pay_groups (id, name, frequency, pay_type) values (upper(trim(p_id)), trim(p_name), p_frequency, coalesce(p_pay_type, 'Salaried'))
    on conflict (org_id, id) do update set name = excluded.name, frequency = excluded.frequency, pay_type = excluded.pay_type;
  return a || jsonb_build_object('id', upper(trim(p_id)));
end $$;

create or replace function assign_pay_group(p_person uuid, p_group text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('payroll.setup', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from payroll_people where person = p_person) then
    return refuse('payroll.setup', 'Payroll has nothing for this person yet. HR hires them and approves their pay first.');
  end if;
  update payroll_people set pay_group = p_group where person = p_person;
  return a;
end $$;

create or replace function save_deduction_code(p_code text, p_name text, p_side text default 'employee', p_annual_limit numeric default null, p_payee_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v uuid;
begin
  a := authorize('payroll.setup', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_payee_key is not null then
    v := (select id from records where kind = 'vendor' and key = p_payee_key);
    if v is null then return refuse('payroll.setup', format('There is no vendor %s. Load vendors first.', p_payee_key)); end if;
  end if;
  insert into deduction_codes (code, name, side, annual_limit, payee) values (upper(trim(p_code)), trim(p_name), coalesce(p_side, 'employee'), p_annual_limit, v)
    on conflict (org_id, code) do update set name = excluded.name, side = excluded.side, annual_limit = excluded.annual_limit, payee = excluded.payee;
  return a || jsonb_build_object('code', upper(trim(p_code)), 'flags', 'Unset: whether it reduces taxable or TRS wages comes only from P-01 and P-03. Pause and confirm.');
end $$;

create or replace function save_person_deduction(p_person uuid, p_code text, p_amount numeric, p_percent numeric, p_starts date, p_ends date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('payroll.setup', 'payroll', null, array[p_person]);   -- never your own
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from deduction_codes where code = upper(p_code)) then return refuse('payroll.setup', format('There is no deduction code %s.', p_code)); end if;
  insert into person_deductions (person, code, amount, percent, starts, ends) values (p_person, upper(p_code), p_amount, p_percent, p_starts, p_ends);
  return a;
end $$;

-- Whether a person is a TRS member. HR sends no such fact yet, so Payroll records it; the membership rules are P-03's.
create or replace function set_trs_membership(p_person uuid, p_member boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('payroll.setup', 'payroll', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update payroll_people set trs_eligible = p_member, updated_at = now() where person = p_person;
  if not found then return refuse('payroll.setup', 'Payroll has nothing for this person yet. HR hires them first.'); end if;
  return a || jsonb_build_object('note', 'Recorded. Who must be a TRS member comes only from P-03. Pause and confirm.');
end $$;

-- PY-02. A paper form entered by Payroll; the employee's own come by event from the Employee Stack.
create or replace function enter_election_for(p_person uuid, p_kind text, p_effective date, p_data jsonb, p_document uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; l4 text := right(regexp_replace(coalesce(p_data ->> 'account', p_data ->> 'last4', ''), '\D', '', 'g'), 4);
begin
  a := authorize('payroll.setup', 'payroll', null, array[p_person]);   -- Payroll staff never enter their own
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind = 'deposit' then
    if length(l4) <> 4 or coalesce(trim(p_data ->> 'bank_name'), '') = '' then
      return refuse('payroll.setup', 'A deposit election needs the bank''s name and the account''s last four digits. Nothing more is kept here.');
    end if;
    insert into deposit_elections (person, effective, bank_name, last4, entered_by) values (p_person, p_effective, trim(p_data ->> 'bank_name'), l4, current_person_id());
  elsif p_kind = 'w4' then
    return refuse('payroll.setup', 'A W-4 from a paper form: Pause and confirm. What its fields mean for withholding comes only from IRS Publication 15-T (P-01), which is not supplied. Nothing was saved.');
  else return refuse('payroll.setup', 'An election is a W-4 or a deposit.'); end if;
  perform write_audit('payroll.election.enter', 'Allowed', format('%s for %s from %s', p_kind, p_person, p_effective));
  return a;
end $$;

create or replace function record_withholding_order(p_person uuid, p_kind text, p_amount numeric, p_percent numeric, p_payee text, p_starts date,
                                                    p_ends date default null, p_document uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid;
begin
  a := authorize('payroll.setup', 'payroll', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into withholding_orders (person, kind, amount, percent, payee, starts, ends, document, entered_by)
    values (p_person, p_kind, p_amount, p_percent, p_payee, p_starts, p_ends, p_document, current_person_id()) returning id into id_;
  perform write_audit('payroll.order.record', 'Allowed', format('Order %s recorded for %s', id_, p_person));
  return a || jsonb_build_object('id', id_, 'note', 'Recorded, not deducted: limits and priority come only from P-06. Pause and confirm.');
end $$;

-- ------------------------------------------------------------------ PY-04 adjustments and the draft
create or replace function add_pay_adjustment(p_person uuid, p_amount numeric, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid;
begin
  a := authorize('payroll.adjust', 'payroll', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_note), '') = '' or coalesce(p_amount, 0) = 0 then return refuse('payroll.adjust', 'An adjustment needs an amount and the reason for it.'); end if;
  insert into pay_adjustments (person, code, amount, note, entered_by) values (p_person, 'ADJ', p_amount, trim(p_note), current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_, 'status', 'Pending');
end $$;

create or replace function approve_pay_adjustment(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; j pay_adjustments;
begin
  select * into j from pay_adjustments where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such adjustment.'); end if;
  a := authorize('payroll.adjust.approve', 'payroll', abs(j.amount), array[j.entered_by, j.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update pay_adjustments set approved_by = current_person_id(), status = 'Approved' where id = p_id and status = 'Pending';
  return a;
end $$;

-- Federal withholding from P-01's table for the period: base + rate * (wage - over), the row whose `over` is the highest
-- not above the wage. Returns null when no table is loaded for that year.
create or replace function calc_federal_withholding(p_wage numeric, p_year int, p_frequency text, p_filing_status text default 'single')
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('amount', round(((r ->> 'base')::numeric + (r ->> 'rate')::numeric * (p_wage - (r ->> 'over')::numeric)), 2),
                            'row', r, 'source', t.source_id || ' ' || t.source_ref)
    from tax_tables t, jsonb_array_elements(t.rows) r
   where t.tax_year = p_year and t.kind = 'federal_withholding' and t.frequency in (p_frequency, 'any') and t.filing_status in (coalesce(p_filing_status, 'single'), 'any')
     and (r ->> 'over')::numeric <= p_wage
   order by (r ->> 'over')::numeric desc limit 1
$$;

-- Builds (or rebuilds) a draft's lines and exceptions. The same inputs always give the same answer.
create or replace function _payroll_build(p_run text) returns void language plpgsql security definer set search_path = public as $$
declare r pay_runs; g pay_groups; pp record; v_gross numeric; v_net numeric; fed jsonb; fica tax_tables; trs trs_rates; ss text;
        yr int; sy text; ytd numeric; prev_gross numeric; n_paid int; ded record; amt numeric; fw numeric; tw numeric; varpct numeric := coalesce((_setting('payroll_variance_percent') #>> '{}')::numeric, 10);
begin
  select * into r from pay_runs where id = p_run;
  select * into g from pay_groups where id = r.pay_group;
  delete from pay_run_lines where run = p_run;
  delete from pay_run_exceptions where run = p_run;
  yr := extract(year from r.pay_date)::int;
  sy := case when extract(month from r.pay_date) >= 7 then yr || '-' || right((yr + 1)::text, 2) else (yr - 1) || '-' || right(yr::text, 2) end;
  ss := coalesce(_setting('payroll_social_security') #>> '{}', 'unknown');
  select * into fica from tax_tables where tax_year = yr and kind = 'fica' limit 1;
  select * into trs from trs_rates where school_year = sy;
  if not exists (select 1 from tax_tables where tax_year = yr and kind = 'federal_withholding') then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'tax_unverified', true,
      format('Federal withholding for %s: Pause and confirm. IRS Publication 15-T (P-01) is not supplied. UNVERIFIED — LEGAL REVIEW REQUIRED.', yr));
  end if;
  if fica.tax_year is null or ss = 'unknown' then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'fica_unverified', true,
      case when ss = 'unknown' then 'Social Security and Medicare: the district has not said whether it takes part in Social Security (Payroll settings). Pause and confirm.'
           else format('Social Security and Medicare rates for %s: Pause and confirm (P-01 is not supplied).', yr) end);
  end if;
  if trs.school_year is null then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'trs_unverified', true,
      format('TRS rates for %s: Pause and confirm. The TRS rate table (P-03) is not supplied. UNVERIFIED — LEGAL REVIEW REQUIRED.', sy));
  end if;

  for pp in select * from payroll_people where pay_group = r.pay_group and (r.only_person is null or person = r.only_person)
              and (status = 'Active' or (ends is not null and ends >= r.pay_date - 31))
              and (first_check is null or first_check <= r.pay_date) order by person loop
    -- earnings: a salaried contract is paid in the number of checks HR approved, the last one carrying the remainder
    select count(*) into n_paid from pay_run_lines l join pay_runs x on x.id = l.run
     where l.person = pp.person and l.code = 'REG' and x.status = 'Released' and x.pay_date >= coalesce(pp.first_check, x.pay_date)
       and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided');
    if pp.pay_type = 'Salaried' and coalesce(pp.check_amount, 0) > 0 and n_paid < coalesce(pp.checks, n_paid + 1) then
      insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
        values (p_run, pp.person, 'earning', 'REG', case when n_paid + 1 = pp.checks then coalesce(pp.last_check, pp.check_amount) else pp.check_amount end,
                pp.account, jsonb_build_object('check_amount', pp.check_amount, 'checks', pp.checks, 'check_no', n_paid + 1, 'last_check', pp.last_check, 'trace', pp.trace),
                format('Regular pay: check %s of %s, the amount HR approved (pay rate, event %s).', n_paid + 1, pp.checks, pp.trace));
    elsif pp.pay_type = 'Hourly' then
      insert into pay_run_lines (run, person, kind, code, amount, hours, rate, account, inputs, explanation)
        select p_run, pp.person, 'earning', x.code, round(x.h * x.rt, 2), x.h, x.rt, pp.account, jsonb_build_object('weeks', x.ts),
               format('%s: %s hours at %s, from the weeks HR approved.', case x.code when 'REG' then 'Regular hours' else 'Overtime' end, x.h, to_char(x.rt, 'FM$990.00##'))
          from (select 'REG' code, sum(regular_hours) h, max(regular_rate) rt, jsonb_agg(timesheet) ts from pay_hours
                 where person = pp.person and status = 'Approved' and paid_run is null and week_end <= r.pay_date having sum(regular_hours) > 0
                union all
                select 'OT', sum(overtime_hours), max(overtime_rate), jsonb_agg(timesheet) from pay_hours
                 where person = pp.person and status = 'Approved' and paid_run is null and week_end <= r.pay_date having sum(overtime_hours) > 0) x;
    end if;
    if pp.account is null then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'no_account', true,
        'No account to charge: HR sets the position''s account, and payroll takes it from HR''s events.');
    end if;
    if not exists (select 1 from pay_run_lines where run = p_run and person = pp.person and kind = 'earning')
       and coalesce(pp.check_amount, pp.hourly_rate) is null then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'no_rate', true, 'No approved pay rate from HR. HR approves a rate first.');
    end if;
    insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
      select p_run, pp.person, 'earning', 'DOCK', -d.amount, pp.account, jsonb_build_object('source', d.source, 'trace', d.trace),
             format('%s: %s docked at the daily rate HR set (event %s).', case d.kind when 'suspension' then 'Unpaid suspension' else 'Unpaid absence' end,
                    to_char(d.amount, 'FM$999,990.00'), d.trace)
        from pay_docks d where d.person = pp.person and d.status = 'Open' and d.paid_run is null;
    insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
      select p_run, pp.person, 'earning', 'ADJ', j.amount, pp.account, jsonb_build_object('adjustment', j.id), 'One-time adjustment: ' || j.note
        from pay_adjustments j where j.person = pp.person and j.status = 'Approved' and j.paid_run is null;
    if exists (select 1 from pay_hours where person = pp.person and status = 'Held' and paid_run is null) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'hours_held', false,
        'A timesheet was reopened, so its hours are held until HR approves the week again.');
    end if;
    if exists (select 1 from withholding_orders where person = pp.person and starts <= r.pay_date and (ends is null or ends >= r.pay_date)) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'order_on_file', true,
        'Order on file. Pause and confirm. Its limits and priority come only from P-06. UNVERIFIED — LEGAL REVIEW REQUIRED.');
    end if;
    if not exists (select 1 from paychecks where person = pp.person and status = 'Issued') then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'new', false, 'New this run: first paycheck.');
    end if;
    if pp.status = 'Ended' then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'ended', false, format('Employment ended %s: this is a final check.', pp.ends));
    end if;

    select coalesce(sum(amount), 0) into v_gross from pay_run_lines where run = p_run and person = pp.person and kind = 'earning';
    -- deductions, capped at their annual limit
    for ded in select d.*, c.side, c.annual_limit, c.reduces_federal, c.reduces_trs from person_deductions d join deduction_codes c on c.code = d.code
                where d.person = pp.person and d.starts <= r.pay_date and (d.ends is null or d.ends >= r.pay_date) order by d.code loop
      amt := round(coalesce(ded.amount, v_gross * ded.percent), 2);
      if ded.annual_limit is not null then
        select coalesce(sum(l.amount), 0) into ytd from pay_run_lines l join pay_runs x on x.id = l.run
         where l.person = pp.person and l.code = ded.code and x.status = 'Released' and extract(year from x.pay_date) = yr
           and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided');
        ytd := ytd + coalesce((select sum(amount) from payroll_ytd_opening where employee_id = pp.employee_id and tax_year = yr and code = ded.code), 0);
        amt := greatest(0, least(amt, ded.annual_limit - ytd));
      end if;
      if amt > 0 then
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
          values (p_run, pp.person, case ded.side when 'employer' then 'employer' else 'deduction' end, ded.code, amt,
                  jsonb_build_object('amount', ded.amount, 'percent', ded.percent, 'annual_limit', ded.annual_limit),
                  format('%s%s', ded.code, case when ded.annual_limit is not null then format(' (stops at %s a year)', to_char(ded.annual_limit, 'FM$999,990.00')) else '' end));
      end if;
    end loop;

    -- codes whose tax or TRS meaning is not yet set from a source file
    insert into pay_run_exceptions (run, person, kind, blocking, message)
      select distinct p_run, pp.person, 'code_unset', true,
             format('Code %s: whether it counts toward taxable or TRS wages is not set. Pause and confirm (P-01, P-03).', l.code)
        from pay_run_lines l left join earning_codes e on e.code = l.code and l.kind = 'earning'
                             left join deduction_codes d on d.code = l.code and l.kind in ('deduction', 'employer')
       where l.run = p_run and l.person = pp.person
         and ((l.kind = 'earning' and (e.federal_taxable is null or e.trs_creditable is null))
           or (l.kind in ('deduction', 'employer') and (d.reduces_federal is null or d.reduces_trs is null)));

    -- taxes and TRS, only from loaded tables
    fw := v_gross - coalesce((select sum(l.amount) from pay_run_lines l join deduction_codes d on d.code = l.code
                            where l.run = p_run and l.person = pp.person and l.kind = 'deduction' and d.reduces_federal), 0);
    tw := (select coalesce(sum(l.amount), 0) from pay_run_lines l join earning_codes e on e.code = l.code where l.run = p_run and l.person = pp.person and l.kind = 'earning' and e.trs_creditable)
        - coalesce((select sum(l.amount) from pay_run_lines l join deduction_codes d on d.code = l.code
                    where l.run = p_run and l.person = pp.person and l.kind = 'deduction' and d.reduces_trs), 0);
    fed := calc_federal_withholding(fw, yr, g.frequency,
             (select form ->> 'filing_status' from tax_elections where person = pp.person and effective <= r.pay_date order by effective desc limit 1));
    if fed is not null and (fed ->> 'amount')::numeric > 0 then
      insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
        values (p_run, pp.person, 'tax', 'FIT', (fed ->> 'amount')::numeric, fed, format('Federal income tax withheld on %s (%s).', to_char(fw, 'FM$999,990.00'), fed ->> 'source'));
    end if;
    if fica.tax_year is not null and ss in ('participating', 'not_participating') then
      insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
        select p_run, pp.person, k, c, round(fw * (fica.rows ->> rate)::numeric, 2), jsonb_build_object('rate', fica.rows ->> rate, 'source', fica.source_id || ' ' || fica.source_ref),
               format('%s at %s%% of %s (%s).', n, (fica.rows ->> rate)::numeric * 100, to_char(fw, 'FM$999,990.00'), fica.source_id)
          from (values ('tax', 'MED', 'medicare_rate', 'Medicare'), ('employer', 'MED_ER', 'medicare_rate', 'Medicare, district share'),
                       ('tax', 'SS', 'ss_rate', 'Social Security'), ('employer', 'SS_ER', 'ss_rate', 'Social Security, district share')) x(k, c, rate, n)
         where (x.rate = 'medicare_rate' or ss = 'participating') and fica.rows ? x.rate;
    end if;
    if trs.school_year is not null then
      if pp.trs_eligible is null then
        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'trs_unknown', true,
          'Whether this person is a TRS member has not come from HR. Pause and confirm.');
      elsif pp.trs_eligible and tw > 0 then
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation) values
          (p_run, pp.person, 'tax', 'TRS', round(tw * trs.member_rate, 2), jsonb_build_object('rate', trs.member_rate, 'wage', tw),
           format('TRS member contribution: %s%% of %s (%s %s).', trs.member_rate * 100, to_char(tw, 'FM$999,990.00'), trs.source_id, trs.source_ref)),
          (p_run, pp.person, 'employer', 'TRS_ER', round(tw * trs.employer_rate, 2), jsonb_build_object('rate', trs.employer_rate, 'wage', tw),
           format('TRS district contribution: %s%% of %s (%s %s).', trs.employer_rate * 100, to_char(tw, 'FM$999,990.00'), trs.source_id, trs.source_ref));
      end if;
    end if;

    select v_gross - coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0) into v_net from pay_run_lines where run = p_run and person = pp.person;
    if v_net < 0 then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'negative_net', true,
        format('Net pay would be %s. Fix the deductions or the adjustment first.', to_char(v_net, 'FM$999,990.00')));
    end if;
    select c.gross into prev_gross from paychecks c where c.person = pp.person and c.status = 'Issued' order by c.pay_date desc limit 1;
    if prev_gross is not null and prev_gross <> 0 and abs(v_gross - prev_gross) / abs(prev_gross) * 100 > varpct then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'variance', false,
        format('Gross pay changes from %s to %s, more than %s%%. Check it.', to_char(prev_gross, 'FM$999,990.00'), to_char(v_gross, 'FM$999,990.00'), varpct));
    end if;
  end loop;
  update pay_runs set gross = (select coalesce(sum(amount), 0) from pay_run_lines where run = p_run and kind = 'earning'),
                      net = (select coalesce(sum(amount) filter (where kind = 'earning'), 0) - coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0)
                               from pay_run_lines where run = p_run)
   where id = p_run;
end $$;

create or replace function draft_pay_run(p_group text, p_pay_date date, p_kind text default 'regular') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ text;
begin
  a := authorize('payroll.run.draft', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from pay_groups where id = p_group) then return refuse('payroll.run.draft', format('There is no pay group %s.', p_group)); end if;
  select id into id_ from pay_runs where pay_group = p_group and pay_date = p_pay_date and kind = coalesce(p_kind, 'regular') and status = 'Draft';
  if id_ is null then
    insert into pay_runs (pay_group, pay_date, kind, drafted_by) values (p_group, p_pay_date, coalesce(p_kind, 'regular'), current_person_id()) returning id into id_;
  end if;
  perform _payroll_build(id_);
  perform write_audit('payroll.run.draft', 'Allowed', format('%s for %s on %s', id_, p_group, p_pay_date));
  return a || jsonb_build_object('id', id_, 'gross', (select gross from pay_runs where id = id_), 'net', (select net from pay_runs where id = id_),
    'blocking', (select count(*) from pay_run_exceptions where run = id_ and blocking), 'exceptions', (select count(*) from pay_run_exceptions where run = id_));
end $$;

-- ------------------------------------------------------------------ PY-08 submit, approve, release, void
create or replace function submit_pay_run(p_run text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r pay_runs;
begin
  select * into r from pay_runs where id = p_run for update;
  if not found or r.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'Only a draft can be submitted.'); end if;
  if r.drafted_by <> current_person_id() then return jsonb_build_object('allowed', false, 'reason', 'Whoever drafted it submits it.'); end if;
  perform _payroll_build(p_run);
  update pay_runs set status = 'Submitted' where id = p_run;
  perform write_audit('payroll.run.submit', 'Allowed', p_run);
  return jsonb_build_object('allowed', true, 'id', p_run, 'status', 'Submitted');
end $$;

create or replace function approve_pay_run(p_run text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r pay_runs; n int;
begin
  select * into r from pay_runs where id = p_run for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such pay run.'); end if;
  a := authorize('payroll.run.approve', 'payroll', null, array[r.drafted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status <> 'Submitted' then return refuse('payroll.run.approve', 'Only a submitted run can be approved.', p_run); end if;
  select count(*) into n from pay_run_exceptions where run = p_run and blocking;
  if n > 0 then
    return refuse('payroll.run.approve', format('%s exception(s) must be cleared first: %s', n,
      (select string_agg(distinct message, ' ') from (select message from pay_run_exceptions where run = p_run and blocking limit 3) x)), p_run);
  end if;
  update pay_runs set status = 'Approved', approved_by = current_person_id(), approved_at = now() where id = p_run;
  perform write_audit('payroll.run.approve', 'Allowed', p_run);
  return a || jsonb_build_object('id', p_run, 'status', 'Approved');
end $$;

-- The journal lines for a set of paychecks: earnings to their accounts, net pay to cash, everything withheld or owed by
-- the district to accounts payable, all in the fund of the person's account. The district's share is an expense too.
create or replace function _payroll_journal(p_run text, p_person uuid default null, p_reverse boolean default false) returns jsonb
language sql stable security definer set search_path = public as $$
  with l as (
    select l.*, coalesce(l.account, pp.account) acct, (select data -> 'fasrg' ->> 'fund' from records where id = coalesce(l.account, pp.account)) fund
      from pay_run_lines l join payroll_people pp on pp.person = l.person
     where l.run = p_run and (p_person is null or l.person = p_person)),
  j as (
    select acct account, fund, sum(amount) filter (where kind in ('earning', 'employer')) dr, 0::numeric cr, 'Pay and the district''s share' memo from l group by acct, fund
    union all
    select control_account('cash', fund), fund, 0, sum(amount) filter (where kind = 'earning') - coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0), 'Net pay' from l group by fund
    union all
    select control_account('ap', fund), fund, 0, sum(amount) filter (where kind in ('deduction', 'tax', 'employer')), 'Withheld and owed' from l group by fund)
  select coalesce(jsonb_agg(jsonb_build_object('account', account, 'fund', fund,
           'debit', case when p_reverse then coalesce(cr, 0) else coalesce(dr, 0) end,
           'credit', case when p_reverse then coalesce(dr, 0) else coalesce(cr, 0) end, 'memo', memo)), '[]')
    from j where coalesce(dr, 0) <> 0 or coalesce(cr, 0) <> 0
$$;

create or replace function release_pay_run(p_run text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r pay_runs; first_pay uuid[]; o organizations; pp record; pc text; n int := 0; bad text;
begin
  select * into r from pay_runs where id = p_run for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such pay run.'); end if;
  select array_agg(distinct x.hired_by) into first_pay from payroll_people x
   where x.person in (select person from pay_run_lines where run = p_run)
     and not exists (select 1 from paychecks c where c.person = x.person and c.status = 'Issued') and x.hired_by is not null;
  a := authorize('payroll.run.release', 'payroll', null, array[r.drafted_by] || coalesce(first_pay, '{}'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status <> 'Approved' then return refuse('payroll.run.release', 'Only an approved run can be released.', p_run); end if;
  select * into o from organizations where id = current_org();
  if o.kind = 'district' and not coalesce((_setting('payroll_release_enabled') #>> '{}')::boolean, false) then
    return refuse('payroll.run.release', 'Real pay runs are not turned on for this district (decision 0003, G1). It needs the signed payroll cut-over, then the chief over Payroll turns it on.', p_run);
  end if;
  select string_agg(distinct l.code, ', ') into bad from pay_run_lines l join payroll_people w on w.person = l.person
   where l.run = p_run and (select data -> 'fasrg' ->> 'fund' from records where id = coalesce(l.account, w.account)) is null;
  if bad is not null then return refuse('payroll.run.release', 'Some pay has no account with a fund, so it cannot post: ' || bad || '. HR sets the position''s account.', p_run); end if;

  for pp in select l.person, sum(amount) filter (where kind = 'earning') gross,
                   sum(amount) filter (where kind = 'earning') - coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0) net
              from pay_run_lines l where l.run = p_run group by l.person order by l.person loop
    insert into paychecks (run, person, gross, net, method, number, pay_date)
      values (p_run, pp.person, pp.gross, pp.net, 'check', _next_payment_number(null), r.pay_date) returning id into pc;
    insert into payroll_liabilities (run, paycheck, code, payee, amount)
      select p_run, pc, l.code, coalesce((select name from records where id = d.payee), case when l.code in ('FIT', 'SS', 'MED', 'SS_ER', 'MED_ER') then 'Federal taxes' when l.code like 'TRS%' then 'TRS' else l.code end), l.amount
        from pay_run_lines l left join deduction_codes d on d.code = l.code
       where l.run = p_run and l.person = pp.person and l.kind in ('deduction', 'tax', 'employer');
    perform _publish('payroll.stub.issued', jsonb_build_object('paycheck', pc, 'person', pp.person, 'pay_date', r.pay_date, 'gross', pp.gross, 'net', pp.net,
      'earnings', (select jsonb_agg(jsonb_build_object('code', code, 'name', code, 'hours', hours, 'amount', amount)) from pay_run_lines where run = p_run and person = pp.person and kind = 'earning'),
      'deductions', (select jsonb_agg(jsonb_build_object('code', code, 'name', code, 'amount', amount, 'employer', kind = 'employer')) from pay_run_lines where run = p_run and person = pp.person and kind <> 'earning')), null);
    n := n + 1;
  end loop;
  update pay_adjustments set status = 'Paid', paid_run = p_run where status = 'Approved' and paid_run is null and person in (select person from pay_run_lines where run = p_run and code = 'ADJ');
  update pay_hours set paid_run = p_run where status = 'Approved' and paid_run is null and week_end <= r.pay_date and person in (select person from pay_run_lines where run = p_run);
  update pay_docks set paid_run = p_run where status = 'Open' and paid_run is null and person in (select person from pay_run_lines where run = p_run and code = 'DOCK');
  update pay_runs set status = 'Released', released_by = current_person_id(), released_at = now() where id = p_run;
  perform _publish('payroll.run.released', jsonb_build_object('run', p_run, 'pay_date', r.pay_date, 'gross', r.gross, 'net', r.net, 'paychecks', n,
                                                              'lines', _payroll_journal(p_run)), null);
  perform write_audit('payroll.run.release', 'Allowed', format('MONEY: %s released, %s paychecks, net %s', p_run, n, r.net));
  return a || jsonb_build_object('id', p_run, 'status', 'Released', 'paychecks', n, 'entry', (select entry from pay_runs where id = p_run));
end $$;

create or replace function void_paycheck(p_paycheck text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c paychecks; r pay_runs;
begin
  select * into c from paychecks where id = p_paycheck for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such paycheck.'); end if;
  select * into r from pay_runs where id = c.run;
  a := authorize('payroll.check.void', 'payroll', c.net, array[r.released_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.status = 'Voided' then return refuse('payroll.check.void', 'It is already voided.', p_paycheck); end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('payroll.check.void', 'Say why it is being voided. It stays on the record.', p_paycheck); end if;
  update paychecks set status = 'Voided', voided_by = current_person_id(), void_reason = trim(p_reason) where id = p_paycheck;
  update payroll_liabilities set status = 'Voided' where paycheck = p_paycheck and status = 'Open';
  -- what the check paid is owed again: hours, docks and adjustments go back to waiting for a run
  update pay_hours set paid_run = null where person = c.person and paid_run = c.run;
  update pay_docks set paid_run = null where person = c.person and paid_run = c.run;
  update pay_adjustments set paid_run = null, status = 'Approved' where person = c.person and paid_run = c.run;
  perform _publish('payroll.check.voided', jsonb_build_object('paycheck', p_paycheck, 'run', c.run, 'person', c.person, 'pay_date', c.pay_date,
                                                              'reason', trim(p_reason), 'lines', _payroll_journal(c.run, c.person, true)), null);
  perform write_audit('payroll.check.void', 'Allowed', format('MONEY: %s voided: %s', p_paycheck, trim(p_reason)));
  return a || jsonb_build_object('id', p_paycheck, 'status', 'Voided');
end $$;

-- A voided check is paid again by an off-cycle run for that person alone, drafted, approved and released like any other.
create or replace function reissue_paycheck(p_paycheck text, p_pay_date date default current_date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; c paychecks; g text; id_ text;
begin
  select * into c from paychecks where id = p_paycheck;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such paycheck.'); end if;
  a := authorize('payroll.run.draft', 'payroll', null, array[c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.status <> 'Voided' then return refuse('payroll.run.draft', 'Only a voided paycheck is reissued.', p_paycheck); end if;
  if c.reissued_as is not null then return refuse('payroll.run.draft', format('It was already reissued in %s.', c.reissued_as), p_paycheck); end if;
  select pay_group into g from pay_runs where id = c.run;
  insert into pay_runs (pay_group, pay_date, kind, only_person, drafted_by) values (g, coalesce(p_pay_date, current_date), 'off_cycle', c.person, current_person_id())
    returning id into id_;
  perform _payroll_build(id_);
  update paychecks set reissued_as = id_ where id = p_paycheck;
  perform write_audit('payroll.run.draft', 'Allowed', format('%s drafted to reissue %s', id_, p_paycheck));
  return a || jsonb_build_object('id', id_, 'gross', (select gross from pay_runs where id = id_));
end $$;

-- ------------------------------------------------------------------ finance posts it; the Employee Stack files the stub
create or replace function _post_lines(p_trace bigint, p_source text, p_description text, p_date date, p_lines jsonb) returns text
language plpgsql security definer set search_path = public as $$
declare je text; landed date := first_open_month(p_date); d date := p_date; note text := ''; bad text;
begin
  if landed is null then landed := date_trunc('month', p_date)::date; note := ' Waiting: every month since is closed.';
  elsif landed <> date_trunc('month', p_date)::date then
    note := format(' Dated into %s because %s was already closed.', to_char(landed, 'FMMonth YYYY'), to_char(p_date, 'FMMonth YYYY')); d := landed;
  end if;
  insert into journal_entries (entry_date, period, source, description, created_by, trace) values (d, landed, p_source, p_description || note, null, p_trace) returning id into je;
  insert into journal_lines (entry, account, fund, debit, credit, memo)
    select je, (x ->> 'account')::uuid, x ->> 'fund', (x ->> 'debit')::numeric, (x ->> 'credit')::numeric, x ->> 'memo' from jsonb_array_elements(p_lines) x;
  bad := journal_unbalanced(je);
  if bad is not null or (note like ' Waiting%') then
    perform write_audit('finance.journal.auto', 'Denied', format('%s held as a draft: %s', je, coalesce(bad, note)));
    return je;
  end if;
  update journal_entries set status = 'Posted', posted_at = now() where id = je;
  perform write_audit('finance.journal.auto', 'Allowed', format('%s posted %s%s', p_source, je, note));
  return je;
end $$;

create or replace function finance_on_payroll(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; je text;
begin
  select * into e from events where id = p_event;
  if e.name = 'payroll.run.released' then
    je := _post_lines(p_event, e.payload ->> 'run', format('Payroll %s paid %s', e.payload ->> 'run', e.payload ->> 'pay_date'), (e.payload ->> 'pay_date')::date, e.payload -> 'lines');
    update pay_runs set entry = je where id = e.payload ->> 'run';
  else
    perform _post_lines(p_event, e.payload ->> 'paycheck', format('Paycheck %s voided: %s', e.payload ->> 'paycheck', e.payload ->> 'reason'), current_date, e.payload -> 'lines');
  end if;
end $$;

create or replace function employee_on_stub(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb;
begin
  select * into e from events where id = p_event; p := e.payload;
  if e.name = 'payroll.stub.issued' then
    insert into pay_stubs (person, pay_date, gross, net, earnings, deductions, ytd, source, external_id)
      values ((p ->> 'person')::uuid, (p ->> 'pay_date')::date, (p ->> 'gross')::numeric, (p ->> 'net')::numeric,
              coalesce(p -> 'earnings', '[]'), coalesce(p -> 'deductions', '[]'),
              jsonb_build_object('gross', (select coalesce(sum(gross), 0) + (p ->> 'gross')::numeric from pay_stubs s where s.person = (p ->> 'person')::uuid
                                             and extract(year from s.pay_date) = extract(year from (p ->> 'pay_date')::date) and s.source = 'K12 Stack' and coalesce(s.ytd ->> 'void', '') <> 'true')),
              'K12 Stack', p ->> 'paycheck')
      on conflict (person, pay_date, external_id) do nothing;
    perform notify((p ->> 'person')::uuid, 'payroll.pay_stub', jsonb_build_object('pay_date', to_char((p ->> 'pay_date')::date, 'FMMon FMDD, YYYY')), p_event);
  else   -- a voided paycheck's stub is marked void, never deleted
    update pay_stubs set ytd = coalesce(ytd, '{}') || '{"void": true}' where person = (p ->> 'person')::uuid and external_id = p ->> 'paycheck';
  end if;
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'payroll.run.released', 'Post the pay run: pay to its accounts, net pay to cash, withholdings to payables', 'finance_on_payroll'),
  ('finance', 'payroll.check.voided', 'Reverse a voided paycheck', 'finance_on_payroll'),
  ('employee', 'payroll.stub.issued', 'File the pay stub where the employee sees it, and tell them', 'employee_on_stub'),
  ('employee', 'payroll.check.voided', 'Mark the stub void', 'employee_on_stub')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- ------------------------------------------------------------------ PY-10 totals worksheet (no file)
create or replace function payroll_period_totals(p_from date, p_to date) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', payroll_staff(), 'label', 'Totals worksheet only. UNVERIFIED — LEGAL REVIEW REQUIRED: the TRS, federal and state report layouts (P-03, P-04, P-05) are not supplied, so no file is produced.',
    'from', p_from, 'to', p_to,
    'totals', coalesce((select jsonb_agg(jsonb_build_object('kind', kind, 'code', code, 'amount', amt, 'people', ppl) order by kind, code)
                          from (select l.kind, l.code, sum(l.amount) amt, count(distinct l.person) ppl from pay_run_lines l join pay_runs r on r.id = l.run
                                 where r.status = 'Released' and r.pay_date between p_from and p_to
                                   and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')
                                 group by l.kind, l.code) x), '[]'))
  where payroll_staff()
$$;

-- ------------------------------------------------------------------ PY-11 parallel run and cut-over
create or replace function load_payroll_register_line(p_pay_date date, p_employee_id text, p_code text, p_amount numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('payroll.setup', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into payroll_register_lines (pay_date, employee_id, code, amount, loaded_by) values (p_pay_date, trim(p_employee_id), upper(trim(p_code)), p_amount, current_person_id());
  return a;
end $$;

create or replace function load_payroll_ytd(p_employee_id text, p_tax_year int, p_code text, p_amount numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('payroll.setup', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from payroll_people where employee_id = trim(p_employee_id)) then
    return refuse('payroll.setup', format('Payroll has no employee %s. HR hires them first.', p_employee_id));
  end if;
  insert into payroll_ytd_opening (employee_id, tax_year, code, amount, loaded_by) values (trim(p_employee_id), p_tax_year, upper(trim(p_code)), p_amount, current_person_id());
  return a;
end $$;

-- Every difference by person and code between a run and the old system's register for the same pay date
create or replace function compare_pay_run(p_run text) returns jsonb language sql stable security definer set search_path = public as $$
  with r as (select * from pay_runs where id = p_run),
  ours as (select pp.employee_id, l.code, sum(l.amount) amt from pay_run_lines l join payroll_people pp on pp.person = l.person where l.run = p_run group by 1, 2),
  theirs as (select employee_id, code, sum(amount) amt from payroll_register_lines where pay_date = (select pay_date from r) group by 1, 2)
  select jsonb_build_object('allowed', payroll_staff(), 'run', p_run,
    'differences', coalesce((select jsonb_agg(jsonb_build_object('employee_id', coalesce(o.employee_id, t.employee_id), 'code', coalesce(o.code, t.code),
                                        'ours', o.amt, 'theirs', t.amt, 'difference', coalesce(o.amt, 0) - coalesce(t.amt, 0)) order by 1)
                               from ours o full join theirs t on t.employee_id = o.employee_id and t.code = o.code
                              where coalesce(o.amt, 0) <> coalesce(t.amt, 0)), '[]'))
  where payroll_staff()
$$;

create or replace function sign_payroll_cutover(p_run text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; d int;
begin
  a := authorize('payroll.cutover.sign', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not chief_over(current_person_id(), 'payroll') then
    return refuse('payroll.cutover.sign', 'The chief over Payroll signs the cut-over.');
  end if;
  d := jsonb_array_length(compare_pay_run(p_run) -> 'differences');
  if d is null then return refuse('payroll.cutover.sign', 'There is no such run to compare.'); end if;
  if d > 0 then return refuse('payroll.cutover.sign', format('The parallel run still has %s difference(s). Explain or fix each one first.', d), p_run); end if;
  insert into payroll_cutover (signed_by, signed_at, compared_run, differences) values (current_person_id(), now(), p_run, 0)
    on conflict (org_id, id) do update set signed_by = excluded.signed_by, signed_at = now(), compared_run = excluded.compared_run, differences = 0;
  perform _publish('payroll.cutover.signed', jsonb_build_object('run', p_run), null);
  perform write_audit('payroll.cutover.sign', 'Allowed', format('Payroll cut-over signed on run %s with no differences', p_run));
  return a || jsonb_build_object('signed', true);
end $$;

create or replace function set_payroll_release(p_on boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('payroll.release.enable', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not chief_over(current_person_id(), 'payroll') then
    return refuse('payroll.release.enable', 'The chief over Payroll turns real releases on or off (decision 0003).');
  end if;
  if p_on and not exists (select 1 from payroll_cutover where signed_at is not null) then
    return refuse('payroll.release.enable', 'Sign the payroll cut-over first: a parallel run with no differences.');
  end if;
  update settings set value = to_jsonb(coalesce(p_on, false)), set_by = current_person_id(), set_at = now() where key = 'payroll_release_enabled';
  perform write_audit('payroll.release.enable', 'Allowed', format('Real pay runs %s', case when p_on then 'on' else 'off' end));
  return a || jsonb_build_object('enabled', coalesce(p_on, false));
end $$;

-- What Payroll's screens read on open
create or replace function payroll_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'people', (select count(*) from payroll_people where status = 'Active'),
    'no_group', (select count(*) from payroll_people where status = 'Active' and pay_group is null),
    'runs_open', (select count(*) from pay_runs where status in ('Draft', 'Submitted', 'Approved')),
    'blocking', (select count(*) from pay_run_exceptions e join pay_runs r on r.id = e.run where r.status in ('Draft', 'Submitted') and e.blocking),
    'tax_loaded', exists (select 1 from tax_tables where tax_year = extract(year from current_date)::int),
    'trs_loaded', exists (select 1 from trs_rates),
    'social_security', coalesce(_setting('payroll_social_security') #>> '{}', 'unknown'),
    'release_enabled', coalesce((_setting('payroll_release_enabled') #>> '{}')::boolean, false),
    'demo', (select kind <> 'district' from organizations where id = current_org()),
    'cutover', (select jsonb_build_object('signed_at', signed_at, 'run', compared_run) from payroll_cutover limit 1))
  where payroll_staff()
$$;

grant execute on function save_pay_group(text, text, text, text), assign_pay_group(uuid, text), save_deduction_code(text, text, text, numeric, text),
  save_person_deduction(uuid, text, numeric, numeric, date, date), enter_election_for(uuid, text, date, jsonb, uuid),
  record_withholding_order(uuid, text, numeric, numeric, text, date, date, uuid), add_pay_adjustment(uuid, numeric, text), approve_pay_adjustment(uuid),
  draft_pay_run(text, date, text), reissue_paycheck(text, date), submit_pay_run(text), approve_pay_run(text), release_pay_run(text), void_paycheck(text, text),
  payroll_period_totals(date, date), load_payroll_register_line(date, text, text, numeric), load_payroll_ytd(text, int, text, numeric), compare_pay_run(text), sign_payroll_cutover(text),
  set_payroll_release(boolean), payroll_overview(), set_trs_membership(uuid, boolean), payroll_staff(), payroll_manager() to authenticated;
revoke all on function _payroll_build(text), _payroll_journal(text, uuid, boolean), _post_lines(bigint, text, text, date, jsonb) from public, anon, authenticated;

-- import kinds
do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''pay_groups''' in d) = 0 then
    d := replace(d, $x$  when 'org_units' then$x$, $x$  when 'pay_groups' then
    perform _ok(save_pay_group(_cell(r,'id'), _cell(r,'name'), _cell(r,'frequency'), coalesce(_cell(r,'pay_type'), 'Salaried')));
    return 'Pay group ' || _cell(r,'id');
  when 'deduction_codes' then
    perform _ok(save_deduction_code(_cell(r,'code'), _cell(r,'name'), coalesce(_cell(r,'side'), 'employee'), _cell(r,'annual_limit')::numeric, _cell(r,'payee_vendor')));
    return 'Deduction ' || _cell(r,'code') || ' (tax and TRS meaning: Pause and confirm)';
  when 'person_deductions' then
    perform _ok(save_person_deduction((select id from people where employee_id = _cell(r,'employee_id') limit 1), _cell(r,'code'),
                                      _cell(r,'amount')::numeric, _cell(r,'percent')::numeric, _cell(r,'starts')::date, _cell(r,'ends')::date));
    return 'Deduction ' || _cell(r,'code') || ' for ' || _cell(r,'employee_id');
  when 'payroll_ytd' then
    perform _ok(load_payroll_ytd(_cell(r,'employee_id'), _cell(r,'tax_year')::int, _cell(r,'code'), _cell(r,'amount')::numeric));
    return 'Year to date ' || _cell(r,'employee_id') || ' ' || _cell(r,'code');
  when 'payroll_register' then
    perform _ok(load_payroll_register_line(_cell(r,'pay_date')::date, _cell(r,'employee_id'), _cell(r,'code'), _cell(r,'amount')::numeric));
    return 'Register ' || _cell(r,'pay_date') || ' ' || _cell(r,'employee_id') || ' ' || _cell(r,'code');
  when 'org_units' then$x$);
    if position('when ''pay_groups''' in d) = 0 then raise exception '_import_row did not take the payroll kinds'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
('pay_groups', 'Pay groups', 'The district''s pay groups: who is paid together and how often. People are put in a group on the Payroll setup screen.', 'Payroll (Specialist and above)', '[{"name": "id", "required": true, "type": "text", "help": "Capitals, e.g. MONTHLY.", "example": "MONTHLY"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Monthly salaried"}, {"name": "frequency", "required": true, "type": "monthly | semimonthly | biweekly | weekly", "help": "", "example": "monthly"}, {"name": "pay_type", "required": false, "type": "Salaried | Hourly", "help": "Default Salaried.", "example": "Salaried"}]'::jsonb, 51),
('deduction_codes', 'Deduction codes', 'The district''s own deductions (insurance, annuities, dues). Whether a code reduces taxable or TRS wages is not set here: it comes only from the IRS and TRS sources (P-01, P-03), and until then any run that uses the code says Pause and confirm.', 'Payroll (Specialist and above)', '[{"name": "code", "required": true, "type": "text", "help": "Capitals, e.g. DENTAL.", "example": "DENTAL"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Dental plan"}, {"name": "side", "required": false, "type": "employee | employer", "help": "Who pays it. Default employee.", "example": "employee"}, {"name": "annual_limit", "required": false, "type": "number", "help": "It stops for the year at this amount.", "example": ""}, {"name": "payee_vendor", "required": false, "type": "vendor number", "help": "The vendor it is paid to.", "example": ""}]'::jsonb, 52),
('person_deductions', 'Employee deductions', 'Which deductions each employee has. An amount or a percent of gross, not both. Payroll staff never load their own.', 'Payroll (Specialist and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "", "example": "E-1001"}, {"name": "code", "required": true, "type": "deduction code", "help": "", "example": "DENTAL"}, {"name": "amount", "required": false, "type": "number", "help": "Each check. Or give a percent.", "example": "24.50"}, {"name": "percent", "required": false, "type": "decimal, e.g. 0.05", "help": "Of gross, each check.", "example": ""}, {"name": "starts", "required": true, "type": "date", "help": "", "example": "2026-09-01"}, {"name": "ends", "required": false, "type": "date", "help": "", "example": ""}]'::jsonb, 53),
('payroll_ytd', 'Year-to-date payroll balances', 'Amounts already paid or withheld this year in the old system, so yearly limits carry on where they left off. One row per employee, year and code.', 'Payroll (Specialist and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "", "example": "E-1001"}, {"name": "tax_year", "required": true, "type": "year", "help": "", "example": "2026"}, {"name": "code", "required": true, "type": "text", "help": "A deduction code or one of K12 Stack''s codes.", "example": "DENTAL"}, {"name": "amount", "required": true, "type": "number", "help": "", "example": "220.50"}]'::jsonb, 54),
('payroll_register', 'Old payroll register (parallel run)', 'The old system''s register for one pay date, in K12 Stack''s own layout: one row per employee and code. Payroll compares it line for line with its own run before the cut-over is signed. No other system''s layout is built without a real sample.', 'Payroll (Specialist and above)', '[{"name": "pay_date", "required": true, "type": "date", "help": "", "example": "2026-09-30"}, {"name": "employee_id", "required": true, "type": "text", "help": "", "example": "E-1001"}, {"name": "code", "required": true, "type": "text", "help": "Use K12 Stack''s codes: REG, OT, DOCK, ADJ, FIT, MED, SS, TRS, or your deduction codes.", "example": "REG"}, {"name": "amount", "required": true, "type": "number", "help": "", "example": "5000.00"}]'::jsonb, 55)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
