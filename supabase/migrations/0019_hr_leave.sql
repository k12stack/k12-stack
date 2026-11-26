-- 0019 Human Resource Stack, phase 2: leave and absence.
--
-- HR controls absences and leave balances; payroll in the CFO's stack takes out unpaid days. When an absence is
-- approved HR publishes people.absence.approved with the days charged to each balance and any unpaid (docked) days at
-- the employee's daily rate. Finance docks the next check; it never decides what leave was used.
--
-- How an absence is counted
-- * Each leave type says how it is measured: workdays (the employee's own work calendar, so holidays and days off
--   don't count), calendar days, or workweeks. State personal leave and local leave are in days of work; FMLA is
--   12 workweeks in a 12-month period (29 U.S.C. 2612); temporary disability leave and assault leave run on the
--   calendar; military leave is 15 workdays a fiscal year (Gov't Code 437.202).
-- * Paid balances are used in the order the employee chooses. Board policy can't restrict the order of use between
--   state personal leave and district leave (TEC 22.003(a)), so the district default order is only a default.
-- * Whatever no balance covers is unpaid: docked days × the daily rate from the approved pay rate.
-- * FMLA and temporary disability leave protect the job; paid balances run alongside them (29 U.S.C. 2612(d)).
-- * Annual leave is granted for the school year and prorated for someone who starts late: grant × days paid ÷
--   contract days, rounded to the half day (the district can change the rounding).
-- Laws flagged for counsel in the leave type notes: assault leave charging (TEC 22.003(b)), the TDL day count
-- (TEC 21.409(f)) and military leave coverage for school districts (Gov't Code 437.202).

-- ===========================================================================
-- 1. Leave types (district-editable; each organization gets the Texas starting set)
-- ===========================================================================
create table leave_types (
  id text not null check (id ~ '^[A-Z][A-Z0-9_]{1,15}$'),
  name text not null,
  source text not null check (source in ('State', 'Federal', 'Local', 'District')),
  counts text not null check (counts in ('workdays', 'calendar_days', 'workweeks')),
  paid boolean not null,                 -- paid on its own (without drawing a balance)
  balance boolean not null,              -- drawn from a balance the employee holds
  protects_job boolean not null default false,
  annual_grant numeric(6,2),             -- days granted each school year (balance types)
  prorate boolean not null default true,
  limit_amount numeric(8,2),             -- e.g. 12 (workweeks), 15 (workdays), 730 (calendar days)
  limit_period text check (limit_period in ('rolling_12_months', 'fiscal_year', 'per_event')),
  basis text not null,
  note text,
  sort int not null default 50,
  active boolean not null default true
);
select _org_table('leave_types');
alter table leave_types add primary key (org_id, id);

create or replace function _hr_ensure_leave_types() returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if current_org() is null then return 0; end if;
  insert into leave_types (id, name, source, counts, paid, balance, protects_job, annual_grant, prorate, limit_amount, limit_period, basis, note, sort) values
    ('LSL', 'Local sick leave', 'Local', 'workdays', false, true, false, 5, true, null, null, 'DEC(LOCAL)', 'District leave; the board sets the days.', 10),
    ('STPB', 'State personal leave', 'State', 'workdays', false, true, false, 5, true, null, null,
      'TEC 22.003(a): five days a year, no limit on accumulation, transfers between Texas districts', 'The employee chooses the order of use with district leave (TEC 22.003(a)).', 20),
    ('VAC', 'Vacation (12-month staff)', 'District', 'workdays', false, true, false, 10, true, null, null, 'DEC(LOCAL)', 'For 12-month employees only.', 30),
    ('FML', 'Family and medical leave', 'Federal', 'workweeks', false, false, true, null, false, 12, 'rolling_12_months',
      '29 U.S.C. 2612: 12 workweeks in a 12-month period', 'Job-protected. Paid balances may run alongside it; the rest is unpaid.', 40),
    ('TDL', 'Temporary disability leave', 'State', 'calendar_days', false, false, true, null, false, 180, 'per_event',
      'TEC 21.409: full-time educators; the board sets a maximum of not less than 180 days', 'Counsel: confirm whether the 180 days are calendar or school days.', 50),
    ('ASLT', 'Assault leave', 'State', 'calendar_days', true, false, true, null, false, 730, 'per_event',
      'TEC 22.003(b): days needed to recuperate, not more than two years after the assault', 'Counsel: confirm how the district charges assault leave under 22.003(b).', 60),
    ('MIL', 'Military leave', 'State', 'workdays', true, false, true, null, false, 15, 'fiscal_year',
      'Gov''t Code 437.202: 15 paid workdays a fiscal year for training or duty', 'Counsel: confirm coverage for school district employees.', 70),
    ('JURY', 'Jury duty', 'District', 'workdays', true, false, true, null, false, null, null, 'DEC(LOCAL)', 'Paid; no balance used.', 80),
    ('UNPD', 'Unpaid leave', 'District', 'workdays', false, false, false, null, false, null, null, 'DEC(LOCAL)', 'Approved time off without pay.', 90)
  on conflict do nothing;
  get diagnostics n = row_count;
  return n;
end $$;

-- ===========================================================================
-- 2. The leave ledger, absences, and who reads them
-- ===========================================================================
create table leave_ledger (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  leave_type text not null,
  school_year text not null check (school_year ~ '^\d{4}-\d{4}$'),
  entry_date date not null,
  days numeric(7,2) not null,            -- + granted or carried in, - used
  kind text not null check (kind in ('Grant', 'Carryover', 'Use', 'Adjustment', 'Reversal')),
  absence uuid,
  note text,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now()
);
select _org_table('leave_ledger');
alter table leave_ledger add constraint leave_ledger_type_fk foreign key (org_id, leave_type) references leave_types (org_id, id) deferrable;
create unique index leave_ledger_one_grant on leave_ledger (person, leave_type, school_year) where kind = 'Grant';

create table absences (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  leave_type text not null,
  starts date not null,
  ends date not null,
  partial_days numeric(4,2) check (partial_days > 0 and partial_days < 1),   -- a half day is 0.5 (one-day absences)
  use_order text[],                       -- the employee's choice of which balances to use first
  note text,
  event_date date,                        -- assault leave: the date of the assault
  status text not null default 'Requested' check (status in ('Requested', 'Approved', 'Denied', 'Withdrawn')),
  workdays numeric(7,2) not null,
  calendar_days int not null,
  charged jsonb not null default '{}',    -- {"LSL": 2, "STPB": 1}
  unpaid_days numeric(7,2) not null default 0,
  daily_rate numeric(12,4),
  dock_amount numeric(12,2) not null default 0,
  requested_by uuid references people(id) deferrable,
  requested_at timestamptz not null default now(),
  decided_by uuid references people(id) deferrable,
  decided_at timestamptz,
  decision_note text,
  check (ends >= starts)
);
select _org_table('absences');
alter table absences add constraint absences_type_fk foreign key (org_id, leave_type) references leave_types (org_id, id) deferrable;
alter table leave_ledger add constraint leave_ledger_absence_fk foreign key (absence) references absences(id) on delete cascade deferrable;

create policy staff_read on leave_types for select to authenticated using ((select current_level()) between 1 and 5);
create policy hr_read on leave_ledger for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
create policy hr_read on absences for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
grant select on leave_types, leave_ledger, absences to authenticated;

insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, s.key, s.value::jsonb, s.basis, 'Human Resources', s.label, s.vt, 'department:human_resources', s.mn, s.mx
from organizations o cross join (values
  ('hr_leave_default_order', '["LSL", "STPB", "VAC"]', 'list', 'District default. The employee may choose a different order (TEC 22.003(a)).', 'Balances used first, by default', null::numeric, null::numeric),
  ('hr_leave_round_to', '0.5', 'number', 'District practice: prorated grants round to the half day.', 'Round prorated grants to (days)', 0.25, 1)
) as s(key, value, vt, basis, label, mn, mx)
on conflict do nothing;

insert into authority_rules (org_id, action, role_min, note)
select o.id, r.action, r.role_min, r.note
from organizations o cross join (values
  ('people.absence.approve', 'Manager', 'HR approves any absence; a supervisor approves their own team''s'),
  ('people.absence.enter', 'Clerk', 'HR enters an absence for someone'),
  ('people.leave.grant', 'Specialist', 'Annual leave grants and opening balances'),
  ('people.leave.adjust', 'Manager', 'Corrections to a balance, with a reason')
) as r(action, role_min, note)
where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.action);

-- ===========================================================================
-- 3. Counting and charging
-- ===========================================================================
-- The calendar an employee works on for a date (from their approved pay rate, else their position)
create or replace function _hr_person_calendar(p_person uuid, p_on date) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select r.calendar from pay_rates r join work_calendars c on c.id = r.calendar
      where r.person = p_person and r.status = 'Approved' and p_on between c.first_day and c.last_day order by r.effective desc limit 1),
    (select _hr_calendar(p.calendar_code, null, p_on) from position_assignments a join positions p on p.id = a.position
      where a.person = p_person and a.ends is null order by a.starts desc limit 1))
$$;

create or replace function _hr_school_year(p_calendar uuid, p_on date) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select school_year from work_calendars where id = p_calendar),
    case when extract(month from p_on) >= 7 then extract(year from p_on)::int || '-' || (extract(year from p_on)::int + 1)
         else (extract(year from p_on)::int - 1) || '-' || extract(year from p_on)::int end)
$$;

-- The fiscal year a date falls in, by its ending year (July 1 start)
create or replace function _hr_fy(p_on date) returns int language sql immutable as $$
  select extract(year from p_on)::int + case when extract(month from p_on) >= 7 then 1 else 0 end
$$;

-- A balance, for the employee, their supervisor chain and HR (null for anyone else)
create or replace function leave_balance(p_person uuid, p_leave_type text) returns numeric
language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null or hr_can_see(p_person)
    then (select coalesce(sum(days), 0) from leave_ledger where person = p_person and leave_type = p_leave_type) end
$$;

-- The plan for an absence: what it counts as, what each balance covers, and what is unpaid.
create or replace function _hr_absence_plan(p_person uuid, p_type text, p_starts date, p_ends date, p_partial numeric,
  p_use_order text[], p_exclude uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare t leave_types; cal uuid; wd numeric; cd int; need numeric; got numeric; bal numeric; k text; order_ text[];
  charged jsonb := '{}'; unpaid numeric := 0; rate numeric; used numeric; problems text[] := '{}'; units numeric;
begin
  perform _hr_ensure_leave_types();
  select * into t from leave_types where id = p_type and active;
  if not found then return jsonb_build_object('problem', 'Choose a leave type from the list.'); end if;
  cal := _hr_person_calendar(p_person, p_starts);
  if cal is null then return jsonb_build_object('problem', 'This person has no work calendar. Hire them into a position with a calendar first.'); end if;
  select count(*) into wd from calendar_workdays where calendar = cal and day between p_starts and p_ends;
  if p_partial is not null then
    if p_starts <> p_ends then return jsonb_build_object('problem', 'A partial day is a single date.'); end if;
    wd := least(wd, p_partial);
  end if;
  cd := p_ends - p_starts + 1;
  if wd = 0 and t.counts <> 'calendar_days' then
    return jsonb_build_object('problem', 'None of those dates are workdays on this person''s calendar.');
  end if;
  units := case t.counts when 'workdays' then wd when 'calendar_days' then cd else round(wd / 5, 2) end;

  -- Limits
  if t.limit_amount is not null then
    if t.limit_period = 'rolling_12_months' then
      select coalesce(sum(case when t.counts = 'workweeks' then a.workdays / 5 else a.workdays end), 0) into used
      from absences a where a.person = p_person and a.leave_type = p_type and a.status = 'Approved'
        and a.ends >= p_starts - interval '12 months' and a.id is distinct from p_exclude;
    elsif t.limit_period = 'fiscal_year' then
      select coalesce(sum(case t.counts when 'calendar_days' then a.calendar_days else a.workdays end), 0) into used
      from absences a where a.person = p_person and a.leave_type = p_type and a.status = 'Approved'
        and _hr_fy(a.starts) = _hr_fy(p_starts) and a.id is distinct from p_exclude;
    else used := 0;
    end if;
    if used + units > t.limit_amount then
      problems := problems || format('%s allows %s %s%s; this would make %s.', t.name, trim_scale(t.limit_amount), replace(t.counts, '_', ' '),
        case t.limit_period when 'rolling_12_months' then ' in 12 months' when 'fiscal_year' then ' a year' else '' end, trim_scale(round(used + units, 2)));
    end if;
  end if;

  -- Paid on its own: nothing drawn
  if t.paid then
    return jsonb_build_object('leave_type', t.id, 'name', t.name, 'counts', t.counts, 'workdays', wd, 'calendar_days', cd, 'units', units,
      'charged', '{}'::jsonb, 'unpaid_days', 0, 'daily_rate', null, 'dock_amount', 0, 'problems', to_jsonb(problems), 'calendar', cal);
  end if;

  -- Draw balances: the requested type first when it is a balance, then the employee's order, then the district default
  need := wd;
  order_ := case when t.balance then array[t.id] else '{}' end
    || coalesce(p_use_order, array(select jsonb_array_elements_text(coalesce((select value from settings where key = 'hr_leave_default_order'), '[]'))));
  if t.id <> 'UNPD' then
    foreach k in array order_ loop
      exit when need <= 0;
      continue when charged ? k or not exists (select 1 from leave_types where id = k and balance and active);
      bal := leave_balance(p_person, k) - coalesce((select sum((a.charged ->> k)::numeric) from absences a
        where a.person = p_person and a.status = 'Requested' and a.id is distinct from p_exclude and a.charged ? k), 0);
      got := least(need, greatest(bal, 0));
      if got > 0 then charged := charged || jsonb_build_object(k, got); need := need - got; end if;
    end loop;
  end if;
  unpaid := greatest(need, 0);
  select r.daily_rate into rate from pay_rates r where r.person = p_person and r.calendar = cal and r.status = 'Approved' order by r.effective desc limit 1;
  return jsonb_build_object('leave_type', t.id, 'name', t.name, 'counts', t.counts, 'workdays', wd, 'calendar_days', cd, 'units', units,
    'charged', charged, 'unpaid_days', unpaid, 'daily_rate', rate, 'dock_amount', round(coalesce(rate, 0) * unpaid, 2),
    'problems', to_jsonb(problems), 'calendar', cal);
end $$;

-- ===========================================================================
-- 4. Requests, decisions, grants
-- ===========================================================================
-- An employee requests their own; HR (Clerk+) enters one for anyone. Returns the plan so the screen can show it.
create or replace function request_absence(p_person uuid, p_leave_type text, p_starts date, p_ends date default null,
  p_partial_days numeric default null, p_use_order text[] default null, p_note text default null, p_event_date date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a jsonb; plan jsonb; aid uuid; e date := coalesce(p_ends, p_starts);
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  perform _hr_ensure_leave_types();
  if p_person is distinct from me then
    a := authorize('people.absence.enter', 'human_resources', null, '{}');
    if not (a ->> 'allowed')::boolean then return a; end if;
  else
    perform write_audit('people.absence.request', 'Allowed', p_leave_type);
  end if;
  if p_starts is null or e < p_starts then return refuse('people.absence.request', 'Enter a first day and a last day on or after it.', p_leave_type); end if;
  if e - p_starts > 400 then return refuse('people.absence.request', 'Enter one absence of up to a year at a time.', p_leave_type); end if;
  if p_leave_type = 'ASLT' and (p_event_date is null or e > p_event_date + 730) then
    return refuse('people.absence.request', 'Assault leave needs the date of the assault and ends within two years of it (TEC 22.003(b)).', p_leave_type);
  end if;
  if exists (select 1 from absences where person = p_person and status in ('Requested', 'Approved') and daterange(starts, ends, '[]') && daterange(p_starts, e, '[]')) then
    return refuse('people.absence.request', 'These dates overlap another absence. Change or withdraw that one first.', p_leave_type);
  end if;
  plan := _hr_absence_plan(p_person, p_leave_type, p_starts, e, p_partial_days, p_use_order);
  if plan ? 'problem' then return refuse('people.absence.request', plan ->> 'problem', p_leave_type); end if;
  insert into absences (person, leave_type, starts, ends, partial_days, use_order, note, event_date, workdays, calendar_days, charged,
    unpaid_days, daily_rate, dock_amount, requested_by)
  values (p_person, p_leave_type, p_starts, e, p_partial_days, p_use_order, nullif(trim(p_note), ''), p_event_date,
    (plan ->> 'workdays')::numeric, (plan ->> 'calendar_days')::int, plan -> 'charged', (plan ->> 'unpaid_days')::numeric,
    (plan ->> 'daily_rate')::numeric, (plan ->> 'dock_amount')::numeric, me)
  returning id into aid;
  return jsonb_build_object('allowed', true, 'id', aid) || plan;
end $$;

-- The supervisor (through positions) or HR (Manager+) decides. Never your own.
create or replace function _hr_may_decide(p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if me = p_person then return refuse('people.absence.approve', 'No one approves their own absence.', p_person::text); end if;
  if hr_supervisor(p_person) = me then
    perform write_audit('people.absence.approve', 'Allowed', 'supervisor');
    return jsonb_build_object('allowed', true);
  end if;
  return authorize('people.absence.approve', 'human_resources', null, array[p_person]);
end $$;

create or replace function approve_absence(p_id uuid, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; x absences; plan jsonb; k text; sy text; ev bigint;
begin
  select * into x from absences where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such absence.'); end if;
  a := _hr_may_decide(x.person);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if x.status <> 'Requested' then return refuse('people.absence.approve', 'This absence is already ' || lower(x.status) || '.', p_id::text); end if;
  -- Balances may have changed since the request: charge what is true now
  plan := _hr_absence_plan(x.person, x.leave_type, x.starts, x.ends, x.partial_days, x.use_order, x.id);
  if plan ? 'problem' then return refuse('people.absence.approve', plan ->> 'problem', p_id::text); end if;
  if jsonb_array_length(plan -> 'problems') > 0 then
    return refuse('people.absence.approve', plan -> 'problems' ->> 0, p_id::text);
  end if;
  sy := _hr_school_year((plan ->> 'calendar')::uuid, x.starts);
  for k in select jsonb_object_keys(plan -> 'charged') loop
    insert into leave_ledger (person, leave_type, school_year, entry_date, days, kind, absence, entered_by)
    values (x.person, k, sy, x.starts, -((plan -> 'charged' ->> k)::numeric), 'Use', x.id, current_person_id());
  end loop;
  update absences set status = 'Approved', decided_by = current_person_id(), decided_at = now(), decision_note = p_note,
    workdays = (plan ->> 'workdays')::numeric, calendar_days = (plan ->> 'calendar_days')::int, charged = plan -> 'charged',
    unpaid_days = (plan ->> 'unpaid_days')::numeric, daily_rate = (plan ->> 'daily_rate')::numeric, dock_amount = (plan ->> 'dock_amount')::numeric
  where id = p_id;
  ev := _publish('people.absence.approved', jsonb_build_object('absence', p_id, 'person', x.person,
    'employee_id', (select employee_id from people where id = x.person), 'leave_type', x.leave_type, 'starts', x.starts, 'ends', x.ends,
    'workdays', plan -> 'workdays', 'charged', plan -> 'charged', 'unpaid_days', plan -> 'unpaid_days', 'daily_rate', plan -> 'daily_rate',
    'dock_amount', plan -> 'dock_amount'), null);
  return jsonb_build_object('allowed', true, 'event', ev) || plan;
end $$;

create or replace function deny_absence(p_id uuid, p_note text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; x absences;
begin
  select * into x from absences where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such absence.'); end if;
  a := _hr_may_decide(x.person);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if x.status <> 'Requested' then return refuse('people.absence.deny', 'This absence is already ' || lower(x.status) || '.', p_id::text); end if;
  if coalesce(trim(p_note), '') = '' then return refuse('people.absence.deny', 'Say why, so the employee knows what to do next.', p_id::text); end if;
  update absences set status = 'Denied', decided_by = current_person_id(), decided_at = now(), decision_note = p_note where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

-- The employee withdraws a request; HR (Manager+) can cancel an approved absence, which gives the days back
create or replace function withdraw_absence(p_id uuid, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; x absences; me uuid := current_person_id();
begin
  select * into x from absences where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such absence.'); end if;
  if x.status = 'Requested' and x.person = me then
    update absences set status = 'Withdrawn', decided_at = now(), decision_note = p_note where id = p_id;
    perform write_audit('people.absence.withdraw', 'Allowed', p_id::text);
    return jsonb_build_object('allowed', true);
  end if;
  a := authorize('people.leave.adjust', 'human_resources', null, array[x.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if x.status not in ('Requested', 'Approved') then return refuse('people.leave.adjust', 'This absence is already ' || lower(x.status) || '.', p_id::text); end if;
  if x.status = 'Approved' then
    insert into leave_ledger (person, leave_type, school_year, entry_date, days, kind, absence, note, entered_by)
    select person, leave_type, school_year, current_date, -days, 'Reversal', absence, coalesce(p_note, 'Absence cancelled'), me
    from leave_ledger where absence = p_id and kind = 'Use';
    perform _publish('people.absence.cancelled', jsonb_build_object('absence', p_id, 'person', x.person,
      'employee_id', (select employee_id from people where id = x.person), 'dock_amount_reversed', x.dock_amount), null);
  end if;
  update absences set status = 'Withdrawn', decided_by = me, decided_at = now(), decision_note = coalesce(p_note, decision_note) where id = p_id;
  return a;
end $$;

-- Annual grants for a school year: prorated for anyone who started after the first day (grant × days paid ÷ contract days)
create or replace function grant_annual_leave(p_school_year text, p_person uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r record; t leave_types; amt numeric; step numeric; n int := 0; skipped int := 0;
begin
  a := authorize('people.leave.grant', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  perform _hr_ensure_leave_types();
  step := coalesce((select (value #>> '{}')::numeric from settings where key = 'hr_leave_round_to'), 0.5);
  for r in select distinct on (e.person) e.person, pr.days_paid, pr.contract_days, c.code
      from hr_employees e
      join pay_rates pr on pr.person = e.person and pr.status = 'Approved'
      join work_calendars c on c.id = pr.calendar and c.school_year = p_school_year
      where e.status <> 'Terminated' and (p_person is null or e.person = p_person)
      order by e.person, pr.effective desc loop
    for t in select * from leave_types where balance and active and annual_grant is not null loop
      continue when t.id = 'VAC' and r.code not like '26%';   -- vacation is for 12-month calendars
      amt := case when t.prorate then floor(t.annual_grant * r.days_paid / r.contract_days / step + 0.5) * step else t.annual_grant end;
      insert into leave_ledger (person, leave_type, school_year, entry_date, days, kind, note, entered_by)
      values (r.person, t.id, p_school_year, current_date, amt, 'Grant',
        case when r.days_paid < r.contract_days then format('%s × %s of %s days, rounded to %s', t.annual_grant, r.days_paid, r.contract_days, step) end,
        current_person_id())
      on conflict (person, leave_type, school_year) where kind = 'Grant' do nothing;
      if found then n := n + 1; else skipped := skipped + 1; end if;
    end loop;
  end loop;
  return a || jsonb_build_object('granted', n, 'already_granted', skipped);
end $$;

-- Opening balances and corrections
create or replace function adjust_leave(p_person uuid, p_leave_type text, p_days numeric, p_note text, p_kind text default 'Adjustment',
  p_school_year text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize(case when p_kind = 'Carryover' then 'people.leave.grant' else 'people.leave.adjust' end, 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  perform _hr_ensure_leave_types();
  if p_kind not in ('Carryover', 'Adjustment') then return refuse('people.leave.adjust', 'Use Carryover or Adjustment.', p_kind); end if;
  if not exists (select 1 from leave_types where id = p_leave_type and balance) then
    return refuse('people.leave.adjust', 'Only leave with a balance can be adjusted.', p_leave_type);
  end if;
  if p_days is null or p_days = 0 or coalesce(trim(p_note), '') = '' then
    return refuse('people.leave.adjust', 'Enter the days and the reason.', p_leave_type);
  end if;
  insert into leave_ledger (person, leave_type, school_year, entry_date, days, kind, note, entered_by)
  values (p_person, p_leave_type, coalesce(p_school_year, _hr_school_year(_hr_person_calendar(p_person, current_date), current_date)),
    current_date, p_days, p_kind, trim(p_note), current_person_id());
  return a;
end $$;

-- ===========================================================================
-- 5. Plain language: what leave I have, and how an absence was counted
-- ===========================================================================
create or replace function leave_explainer(p_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare x absences; t leave_types; lines text[] := '{}'; k text; me uuid := current_person_id(); bal numeric; names jsonb;
begin
  select * into x from absences where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such absence.'); end if;
  if not (x.person = me or hr_staff(me) or hr_reports_to(x.person, me)) or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Only the employee, their supervisor and HR can see this.');
  end if;
  select * into t from leave_types where id = x.leave_type;
  select jsonb_object_agg(id, name) into names from leave_types;
  lines := lines || case when x.starts = x.ends then format('%s, %s%s.', t.name, to_char(x.starts, 'FMDy FMMon FMDD, YYYY'),
      case when x.partial_days is not null then format(' (%s of the day)', case x.partial_days when 0.5 then 'half' when 0.25 then 'a quarter' else trim_scale(x.partial_days)::text end) else '' end)
    else format('%s, %s to %s.', t.name, to_char(x.starts, 'FMDy FMMon FMDD'), to_char(x.ends, 'FMDy FMMon FMDD, YYYY')) end;
  lines := lines || case t.counts
    when 'workdays' then case when x.calendar_days = 1 then format('%s is counted in workdays on your work calendar, so this counts as %s day%s.',
        t.name, trim_scale(x.workdays), case when x.workdays = 1 then '' else 's' end)
      else format('%s is counted in workdays on your work calendar: %s of these %s calendar days are workdays, so it counts as %s day%s.',
      t.name, trim_scale(x.workdays), x.calendar_days, trim_scale(x.workdays), case when x.workdays = 1 then '' else 's' end) end
    when 'calendar_days' then format('%s is counted in calendar days: %s days, weekends and holidays included (%s of them are workdays).', t.name, x.calendar_days, trim_scale(x.workdays))
    else format('%s is counted in workweeks: %s workdays is %s workweeks of your 12 (29 U.S.C. 2612).', t.name, trim_scale(x.workdays), trim_scale(round(x.workdays / 5, 2))) end;
  if t.paid then
    lines := lines || format('It is paid and doesn''t use any of your leave balances (%s).', t.basis);
  else
    for k in select jsonb_object_keys(x.charged) loop
      bal := leave_balance(x.person, k);
      lines := lines || format('%s day%s came from %s. %s', trim_scale((x.charged ->> k)::numeric), case when (x.charged ->> k)::numeric = 1 then '' else 's' end,
        lower(names ->> k), case when x.status = 'Approved' then format('That balance is now %s.', trim_scale(bal)) else format('You have %s before this is approved.', trim_scale(bal)) end);
    end loop;
    if x.unpaid_days > 0 then
      lines := lines || format('%s day%s aren''t covered by any leave you have, so %s unpaid: %s × your daily rate of %s = %s, taken from your next check by payroll.',
        trim_scale(x.unpaid_days), case when x.unpaid_days = 1 then '' else 's' end, case when x.unpaid_days = 1 then 'it is' else 'they are' end,
        trim_scale(x.unpaid_days), to_char(x.daily_rate, 'FM$999,990.00'), to_char(x.dock_amount, 'FM$999,999,990.00'));
    else
      lines := lines || 'Your leave covers all of it, so your pay doesn''t change.'::text;
    end if;
    if t.protects_job then lines := lines || format('Your job is protected while on %s; paid balances run alongside it.', t.name); end if;
  end if;
  lines := lines || format('Status: %s.%s', lower(x.status), case when x.decision_note is not null then ' Note: ' || x.decision_note else '' end);
  return jsonb_build_object('allowed', true, 'lines', to_jsonb(lines), 'absence', to_jsonb(x) - 'org_id');
end $$;

create or replace function my_leave(p_person uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); who uuid := coalesce(p_person, current_person_id()); cal uuid; fml numeric; mil numeric; sy text;
begin
  if me is null or coalesce(current_level(), 6) = 6 then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.'); end if;
  if who <> me and not (hr_staff(me) or hr_reports_to(who, me)) then
    return jsonb_build_object('allowed', false, 'reason', 'Only the employee, their supervisor and HR can see leave.');
  end if;
  perform _hr_ensure_leave_types();
  cal := _hr_person_calendar(who, current_date);
  sy := _hr_school_year(cal, current_date);
  select coalesce(sum(workdays) / 5, 0) into fml from absences where person = who and leave_type = 'FML' and status = 'Approved' and ends >= current_date - interval '12 months';
  select coalesce(sum(workdays), 0) into mil from absences where person = who and leave_type = 'MIL' and status = 'Approved' and _hr_fy(starts) = _hr_fy(current_date);
  return jsonb_build_object('allowed', true, 'school_year', sy,
    'balances', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'counts', t.counts, 'source', t.source, 'basis', t.basis,
        'balance', leave_balance(who, t.id),
        'granted_this_year', (select coalesce(sum(days), 0) from leave_ledger l where l.person = who and l.leave_type = t.id and l.school_year = sy and l.kind in ('Grant', 'Carryover')),
        'used_this_year', (select coalesce(-sum(days), 0) from leave_ledger l where l.person = who and l.leave_type = t.id and l.school_year = sy and l.kind in ('Use', 'Reversal')))
      order by t.sort), '[]') from leave_types t where t.balance and t.active),
    'other_leave', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'counts', t.counts, 'paid', t.paid, 'protects_job', t.protects_job,
        'basis', t.basis, 'limit', t.limit_amount, 'period', t.limit_period,
        'remaining', case t.id when 'FML' then greatest(t.limit_amount - fml, 0) when 'MIL' then greatest(t.limit_amount - mil, 0) end) order by t.sort), '[]')
      from leave_types t where not t.balance and t.active),
    'absences', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'leave_type', a.leave_type, 'starts', a.starts, 'ends', a.ends, 'workdays', a.workdays,
        'calendar_days', a.calendar_days, 'status', a.status, 'charged', a.charged, 'unpaid_days', a.unpaid_days, 'dock_amount', a.dock_amount) order by a.starts desc), '[]')
      from absences a where a.person = who),
    'default_order', (select value from settings where key = 'hr_leave_default_order'));
end $$;

-- ===========================================================================
-- 6. Views, events, imports, access
-- ===========================================================================
create view absence_status with (security_invoker = true) as
select a.id, a.person, p.full_name, p.employee_id, a.leave_type, t.name as leave_name, t.counts, a.starts, a.ends, a.partial_days,
  a.workdays, a.calendar_days, a.charged, a.unpaid_days, a.dock_amount, a.status, a.note, a.requested_at, a.decided_at, a.decision_note,
  hr_supervisor(a.person) as supervisor
from absences a join people p on p.id = a.person join leave_types t on t.org_id = a.org_id and t.id = a.leave_type;

create view leave_balances with (security_invoker = true) as
select l.person, p.full_name, p.employee_id, l.leave_type, t.name as leave_name, sum(l.days) as balance,
  sum(l.days) filter (where l.kind in ('Grant', 'Carryover')) as added, -sum(l.days) filter (where l.kind in ('Use', 'Reversal')) as used
from leave_ledger l join people p on p.id = l.person join leave_types t on t.org_id = l.org_id and t.id = l.leave_type
group by l.person, p.full_name, p.employee_id, l.leave_type, t.name;
grant select on absence_status, leave_balances to authenticated;

insert into subscriptions (stack, pattern, purpose) values
  ('finance', 'people.absence.approved', 'Payroll: dock unpaid days at the daily rate from the next check'),
  ('finance', 'people.absence.cancelled', 'Payroll: give back any docked pay')
on conflict do nothing;

insert into import_kinds (kind, title, description, who, columns, sort) values
('leave_balances', 'Leave balances', 'Opening leave balances carried in from another system or another Texas district (state personal leave transfers, TEC 22.003(a)). Matched by employee id.', 'Human Resources (Specialist+)',
 '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id, as on Core › People.", "example": "E10442"}, {"name": "leave_type", "required": true, "type": "LSL | STPB | VAC", "help": "A leave type with a balance.", "example": "STPB"}, {"name": "days", "required": true, "type": "number", "help": "Days carried in.", "example": "12.5"}, {"name": "note", "required": true, "type": "text", "help": "Where the balance comes from.", "example": "Carried from prior system, June 30"}]'::jsonb, 34)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;

do $$
declare def text; add text := $add$
    when 'leave_balances' then
      perform _ok(adjust_leave(_hr_person(_cell(r,'employee_id')), _cell(r,'leave_type'), _cell(r,'days')::numeric, _cell(r,'note'), 'Carryover'));
      return 'Carried ' || _cell(r,'days') || ' ' || _cell(r,'leave_type') || ' for ' || _cell(r,'employee_id');
    else
$add$;
begin
  select pg_get_functiondef('_import_row(text, jsonb)'::regprocedure) into def;
  def := replace(def, E'\r', '');
  if def is null or def !~ 'else\s+raise exception ''Unknown import kind' then raise exception 'hr leave: _import_row changed; update this migration'; end if;
  if position('''leave_balances''' in def) = 0 then
    execute regexp_replace(def, 'else(\s+raise exception ''Unknown import kind)', add || '\1');
  end if;
end $$;

-- Every existing organization gets the Texas leave types
do $$
declare o record;
begin
  for o in select id from organizations loop
    perform set_config('k12.org', o.id::text, true);
    perform _hr_ensure_leave_types();
  end loop;
  perform set_config('k12.org', '', true);
end $$;

do $$
declare f text;
begin
  foreach f in array array['_hr_ensure_leave_types()', '_hr_person_calendar(uuid, date)', '_hr_school_year(uuid, date)',
      '_hr_absence_plan(uuid, text, date, date, numeric, text[], uuid)', '_hr_may_decide(uuid)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke all on function %s from authenticated', f); end if;
  end loop;
  foreach f in array array['leave_balance(uuid, text)', 'request_absence(uuid, text, date, date, numeric, text[], text, date)',
      'approve_absence(uuid, text)', 'deny_absence(uuid, text)', 'withdraw_absence(uuid, text)', 'grant_annual_leave(text, uuid)',
      'adjust_leave(uuid, text, numeric, text, text, text)', 'leave_explainer(uuid)', 'my_leave(uuid)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('grant execute on function %s to authenticated', f); end if;
  end loop;
end $$;

select _hand_functions_to_app();
