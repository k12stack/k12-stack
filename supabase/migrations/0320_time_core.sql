-- 0320: Time and pay, part 1 (the gap plan of 2026-12-22). What the time clock counts, and what payroll is told.
--
-- Three errors found in the live code on 2026-12-22, each with a test that failed before this migration:
--   1. A raise that starts between two weeks on one paycheck paid both weeks at the higher rate (payroll took the
--      highest rate of the weeks it paid). Payroll now pays each week's own lines (0321).
--   2. With overtime given as comp time, the hours were counted and then neither paid nor kept. There is now a comp
--      time bank: hours earned, used, paid out and corrected, and overtime past the limit is paid.
--   3. A shift that crossed the end of the workweek showed as a missing punch in both weeks. It is now split at the
--      week's edge, and the punches themselves are never changed.
-- Found while fixing them, and fixed here too:
--   4. Once a raise was approved, a week worked before it had no rate at all, because approving a rate marks the one
--      before it Replaced and the week's rate was looked up among Approved rates only. Those hours went to payroll
--      at $0.
--   5. A shift that spans the change to or from daylight saving time was counted by the clock on the wall, an hour
--      long or short. Hours are now counted as elapsed time.
--
-- The rules, and where each was read (2026-12-22):
--   * Overtime is 1.5 times the regular rate for hours over 40 in the fixed workweek: 29 U.S.C. 207(a); the workweek
--     is fixed: 29 CFR 778.105.
--   * Two or more rates in one workweek: the regular rate is the week's straight-time pay divided by its hours (the
--     weighted average), and the half on top is paid on the overtime hours: 29 CFR 778.115. No other method is used.
--   * Comp time for a public agency: 1.5 hours for each overtime hour, under an agreement reached before the work, to
--     at most 240 hours, or 480 for public safety, emergency response or seasonal work; past the limit, overtime is
--     paid: 29 U.S.C. 207(o)(1) to (3). Used within a reasonable period after it is asked for unless that would
--     unduly disrupt the agency: 207(o)(5). Paid out at separation at the higher of the final regular rate and the
--     average regular rate of the last three years: 207(o)(4).
--   Counsel to confirm the form of agreement the district uses, before a district turns comp time on.
--
-- Also here: other jobs and extra duty (time_jobs), the account split of a person's main pay (pay_splits), expected
-- shifts (work_shifts), the places a punch is expected from (time_places), and badges (time_badges). No fingerprint,
-- face or map point of a person is kept: a phone's place is compared once, on the server, and only the place's name
-- and "inside" or "outside" stay with the punch; Face ID tells the app yes or no.

-- ===========================================================================
-- 1. Tables
-- ===========================================================================

-- Another job a person holds beside their position, or extra duty approved before the work. The hours of either are
-- clocked against it, paid at its rate and charged to its accounts.
create table time_jobs (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  kind text not null default 'Extra duty' check (kind in ('Second job', 'Extra duty')),
  title text not null check (length(trim(title)) between 2 and 120),
  reason text,
  pay_as text not null default 'Hourly' check (pay_as in ('Hourly', 'Flat')),
  rate numeric(10,4) check (rate > 0),            -- null: the person's own regular rate
  flat_amount numeric(10,2) check (flat_amount > 0),
  planned_hours numeric(7,2) check (planned_hours > 0),
  campus uuid references records(id) deferrable,
  supervisor uuid references people(id) deferrable,   -- who answers for these hours; null: the person's own supervisor
  splits jsonb not null default '[]',             -- [{"account": "<account code key>", "percent": 100}], adding to 100
  starts date not null,
  ends date not null,
  status text not null default 'Requested' check (status in ('Requested', 'Approved', 'Denied', 'Cancelled', 'Confirmed')),
  requested_by uuid references people(id) deferrable,
  requested_at timestamptz not null default now(),
  decided_by uuid references people(id) deferrable,
  decided_at timestamptz,
  decision_note text,
  estimate numeric(12,2),
  worked_hours numeric(7,2),                      -- staff who don't clock in: what the supervisor confirmed was worked
  worked_on date,
  confirmed_by uuid references people(id) deferrable,
  confirmed_at timestamptz,
  check (ends >= starts),
  check ((pay_as = 'Flat') = (flat_amount is not null))
);
select _org_table('time_jobs');
create index time_jobs_person on time_jobs (person, status);

-- How a person's main pay is charged when it is not all to the position's account. Newest start on or before a day wins.
create table pay_splits (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  starts date not null,
  splits jsonb not null,
  note text,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now()
);
select _org_table('pay_splits');
alter table pay_splits add constraint pay_splits_one_start unique (org_id, person, starts);

create table comp_agreements (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  agreed_on date not null,                        -- reached before the work it covers (29 U.S.C. 207(o)(2)(A))
  ends date,
  limit_hours numeric(5,1) not null default 240 check (limit_hours > 0 and limit_hours <= 480),
  limit_reason text check (limit_reason in ('Public safety', 'Emergency response', 'Seasonal')),
  note text,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now(),
  check (limit_hours <= 240 or limit_reason is not null)
);
select _org_table('comp_agreements');

create table comp_payouts (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  reason text not null check (reason in ('Separation', 'Cash out')),
  hours numeric(7,2) not null check (hours > 0),
  rate numeric(10,4),
  basis jsonb not null default '{}',              -- the final rate, the three-year average and which was higher
  amount numeric(12,2),
  as_of date not null,
  status text not null default 'Draft' check (status in ('Draft', 'Approved', 'Cancelled')),
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now(),
  decided_by uuid references people(id) deferrable,
  decided_at timestamptz
);
select _org_table('comp_payouts');

-- Every hour in and out of the bank. The balance is the sum; nothing is overwritten.
create table comp_ledger (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  entry_date date not null,
  kind text not null check (kind in ('Earned', 'Used', 'Paid out', 'Corrected', 'Reversed')),
  hours numeric(7,2) not null check (hours <> 0),
  timesheet uuid references timesheets(id) on delete set null deferrable,
  absence uuid references absences(id) on delete set null deferrable,
  payout uuid references comp_payouts(id) on delete set null deferrable,
  note text,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now()
);
select _org_table('comp_ledger');
create index comp_ledger_person on comp_ledger (person);

-- Expected days and times, for a position or for one person (a person's own shifts win over their position's).
create table work_shifts (
  id uuid primary key default gen_random_uuid(),
  person uuid references people(id) on delete cascade deferrable,
  position uuid references positions(id) on delete cascade deferrable,
  job uuid references time_jobs(id) on delete cascade deferrable,
  weekdays int[] not null check (cardinality(weekdays) between 1 and 7 and weekdays <@ array[1, 2, 3, 4, 5, 6, 7]),  -- ISO: 1 Monday
  start_time time not null,
  end_time time not null,                         -- earlier than the start: the shift ends the next day
  starts date not null,
  ends date,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now(),
  check (num_nonnulls(person, position) = 1),
  check (start_time <> end_time),
  check (ends is null or ends >= starts)
);
select _org_table('work_shifts');

-- Where a phone punch is expected from: a point and a distance. The place, never the person.
create table time_places (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 2 and 80),
  campus uuid references records(id) deferrable,
  lat numeric(9,6) not null check (lat between -90 and 90),
  lng numeric(9,6) not null check (lng between -180 and 180),
  radius_m int not null default 200 check (radius_m between 50 and 5000),
  active boolean not null default true,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now()
);
select _org_table('time_places');

-- A badge is a random code printed as a barcode. Only its hash is kept; a new badge replaces the old one.
create table time_badges (
  person uuid primary key references people(id) on delete cascade deferrable,
  code_hash text not null,
  made_by uuid references people(id) deferrable,
  made_at timestamptz not null default now()
);
select _org_table('time_badges');
create index time_badges_code on time_badges (code_hash);

-- A second job's own supervisor answers for its hours before the week is approved.
create table time_job_oks (
  timesheet uuid not null references timesheets(id) on delete cascade deferrable,
  job uuid not null references time_jobs(id) on delete cascade deferrable,
  hours numeric(6,2) not null,
  confirmed_by uuid references people(id) deferrable,
  confirmed_at timestamptz not null default now(),
  primary key (timesheet, job)
);
select _org_table('time_job_oks');

alter table time_punches drop constraint time_punches_source_check;
alter table time_punches add constraint time_punches_source_check check (source in ('Kiosk', 'Web', 'Phone', 'Correction', 'File'));
alter table time_punches
  add column job uuid references time_jobs(id) on delete set null deferrable,
  add column place text,                          -- the name of the place it was compared with
  add column place_result text check (place_result in ('Inside', 'Outside', 'Not shared')),
  add column face_id boolean,                     -- the phone said Face ID passed; nothing about the face is sent or kept
  add column offline boolean not null default false,
  add column clock_off_seconds int,               -- how far the kiosk's clock was from the server's when it sent the punch
  add column client_ref text;                     -- the kiosk's or file's own id for the punch, so it is taken once
create unique index time_punches_ref on time_punches (org_id, client_ref) where client_ref is not null;

alter table timesheets
  add column overtime_paid numeric(6,2) not null default 0,   -- overtime hours paid in money (the rest became comp time)
  add column lines jsonb not null default '[]',               -- what payroll is told, by job, rate and account
  add column flags jsonb not null default '[]',               -- late, early, missed or unscheduled, and punches outside a place
  add column regular_rate numeric(10,4);
update timesheets set overtime_paid = case when comp_hours > 0 then 0 else overtime_hours end;

select _legal_hold_guard_on(t) from unnest(array['time_jobs', 'pay_splits', 'comp_agreements', 'comp_ledger', 'comp_payouts']::regclass[]) t;

create policy hr_read on time_jobs for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or supervisor = (select current_person_id())
         or requested_by = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
create policy hr_read on pay_splits for select to authenticated using ((select hr_staff()) or person = (select current_person_id()));
create policy hr_read on comp_agreements for select to authenticated using ((select hr_staff()) or person = (select current_person_id()));
create policy hr_read on comp_payouts for select to authenticated using ((select hr_staff()) or person = (select current_person_id()));
create policy hr_read on comp_ledger for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
create policy hr_read on work_shifts for select to authenticated using ((select hr_staff()) or person = (select current_person_id()));
create policy hr_read on time_places for select to authenticated using ((select hr_staff()));
create policy hr_read on time_job_oks for select to authenticated using ((select hr_staff()));
grant select on time_jobs, pay_splits, comp_agreements, comp_payouts, comp_ledger, work_shifts, time_places, time_job_oks to authenticated;
revoke all on time_badges from anon, authenticated;   -- badge codes never leave the server
-- A supervisor reads the week but not the pay, so the lines and the rate go only through functions that check who asks
revoke select on timesheets from authenticated;
do $$ begin execute (select format('grant select (%s) on timesheets to authenticated', string_agg(quote_ident(column_name), ', ')) from information_schema.columns
  where table_schema = 'public' and table_name = 'timesheets' and column_name not in ('lines', 'regular_rate')); end $$;

-- ===========================================================================
-- 2. Settings and who may do what
-- ===========================================================================
insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, s.key, s.value::jsonb, s.basis, 'Human Resources', s.label, s.vt, 'department:human_resources', s.mn, s.mx
from organizations o cross join (values
  ('hr_comp_limit_hours', '240', 'number', 'The most comp time a person may hold, unless their agreement names public safety, emergency response or seasonal work, where the law allows up to 480 (29 U.S.C. 207(o)(3)(A)). Overtime past it is paid.', 'Comp time limit (hours)', 1::numeric, 240::numeric),
  ('hr_time_places', '"Off"', 'text', 'District practice. Off; Flag (a phone punch away from a listed place is accepted and shown to the supervisor); or Refuse. Time worked must be paid wherever it was worked (29 CFR 785.11), so Refuse still needs a way to report the time.', 'Phone punches away from a listed place', null, null),
  ('hr_time_face_id', 'false', 'boolean', 'District practice: the phone asks for Face ID before a punch. The phone answers yes or no; no picture or measurement of a face is sent or kept.', 'Ask for Face ID when clocking in on a phone', null, null),
  ('hr_time_badge_pin', 'false', 'boolean', 'District practice: a badge alone clocks a person in, or a badge and their PIN.', 'A badge also needs the PIN', null, null),
  ('hr_time_shift_grace', '7', 'number', 'District practice: minutes before or after a shift''s time before a punch is shown as early or late. Pay always follows the punches.', 'Minutes before a punch is early or late', 0, 60),
  ('hr_time_warn_hours', '36', 'number', 'District practice: tell the supervisor when someone reaches this many hours in a workweek, so overtime is a choice (it starts after 40, 29 U.S.C. 207(a)).', 'Warn the supervisor at (hours in a week)', 1, 40)
) as s(key, value, vt, basis, label, mn, mx)
on conflict do nothing;

insert into authority_rules (org_id, action, role_min, note)
select o.id, r.action, r.role_min, r.note
from organizations o cross join (values
  ('people.time.jobs', 'Specialist', 'Enter other jobs, account splits, shifts, places and badges'),
  ('people.extra_duty.approve', 'Manager', 'HR approves extra duty; a supervisor approves their own team''s'),
  ('people.comp.manage', 'Specialist', 'Record comp time agreements and correct a balance'),
  ('people.comp.payout', 'Manager', 'Approve paying out comp time (never whoever entered it)')
) as r(action, role_min, note)
where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.action);

-- ===========================================================================
-- 3. The rate that was in effect, and the accounts
-- ===========================================================================

-- The pay rate that applied on a day. Approving a new rate marks the one before it Replaced, but it still applied to
-- the days before the new one started. On any day, the rate approved last among those that had started wins, within the
-- newest work calendar that had one.
create or replace function _hr_rate_on(p_person uuid, p_on date) returns pay_rates
language sql stable security definer set search_path = public as $$
  select r.* from pay_rates r join work_calendars c on c.id = r.calendar
   where r.person = p_person and r.status in ('Approved', 'Replaced') and r.effective <= p_on
   order by c.first_day desc, r.approved_at desc nulls last, r.effective desc limit 1
$$;

create or replace function _hr_regular_rate(p_person uuid, p_on date) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce(hourly_rate, round(daily_rate / nullif(hours_per_day, 0), 2)) from _hr_rate_on(p_person, p_on)
$$;

create or replace function _hr_hours_per_day(p_person uuid, p_on date) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce((select hours_per_day from _hr_rate_on(p_person, p_on)), 8)
$$;

-- What is wrong with an account split, or null. Accounts are named by their account code key, as on every screen.
create or replace function _hr_split_problem(p_splits jsonb) returns text
language plpgsql stable security definer set search_path = public as $$
declare x jsonb; total numeric := 0;
begin
  if jsonb_typeof(p_splits) is distinct from 'array' or jsonb_array_length(p_splits) = 0 then return 'Choose the account that pays it.'; end if;
  for x in select * from jsonb_array_elements(p_splits) loop
    if not exists (select 1 from records where kind = 'account_code' and key = x ->> 'account') then
      return format('There is no account code %s.', coalesce(x ->> 'account', '(blank)')); end if;
    if coalesce(x ->> 'percent', '') !~ '^\d{1,3}(\.\d{1,2})?$' or (x ->> 'percent')::numeric <= 0 then return 'Each account needs a percent above zero.'; end if;
    total := total + (x ->> 'percent')::numeric;
  end loop;
  if total <> 100 then return format('The percents add up to %s. They need to add up to 100.', trim_scale(total)); end if;
  if (select count(*) <> count(distinct s ->> 'account') from jsonb_array_elements(p_splits) s) then return 'An account is listed twice.'; end if;
  return null;
end $$;

-- The accounts a person's main pay is charged to on a day: their split, or their position's account.
create or replace function _hr_main_splits(p_person uuid, p_on date) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select splits from pay_splits where person = p_person and starts <= p_on order by starts desc limit 1),
    (select jsonb_build_array(jsonb_build_object('account', r.key, 'percent', 100))
       from position_assignments a join positions p on p.id = a.position join records r on r.id = p.account
      where a.person = p_person and a.starts <= p_on order by a.starts desc limit 1),
    '[]')
$$;

-- ===========================================================================
-- 4. Comp time: the bank
-- ===========================================================================
create or replace function _comp_balance(p_person uuid, p_but_timesheet uuid default null) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce(sum(hours), 0) from comp_ledger
   where person = p_person and (p_but_timesheet is null or timesheet is distinct from p_but_timesheet)
$$;

create or replace function _hr_overtime_is_comp() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select value #>> '{}' from settings where key = 'hr_time_overtime_as'), 'Pay') = 'Comp time'
$$;

-- What a week's overtime becomes: comp time where there is an agreement and room for it, and money for the rest.
create or replace function _comp_split(p_person uuid, p_week date, p_ot numeric) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare g comp_agreements; room numeric; comp numeric; ot numeric := coalesce(p_ot, 0); lim numeric; ts uuid;
begin
  if ot <= 0 or not _hr_overtime_is_comp() then return jsonb_build_object('comp_hours', 0, 'comp_overtime', 0, 'paid_overtime', ot); end if;
  if exists (select 1 from hr_employees where person = p_person and status = 'Terminated') then
    return jsonb_build_object('comp_hours', 0, 'comp_overtime', 0, 'paid_overtime', ot, 'why', 'This person has separated, so overtime is paid.');
  end if;
  select * into g from comp_agreements where person = p_person and agreed_on <= p_week and (ends is null or ends >= p_week + 6)
   order by agreed_on desc limit 1;
  if g.id is null then
    return jsonb_build_object('comp_hours', 0, 'comp_overtime', 0, 'paid_overtime', ot,
      'why', 'There is no comp time agreement on file for this week, so overtime is paid (29 U.S.C. 207(o)(2)).');
  end if;
  lim := case when g.limit_reason is null then least(g.limit_hours, hr_setting_int('hr_comp_limit_hours', 240)) else g.limit_hours end;
  ts := (select id from timesheets where person = p_person and week_start = p_week);
  room := greatest(lim - _comp_balance(p_person, ts), 0);
  comp := least(round(ot * 1.5, 2), room);
  -- the overtime hours the comp time stands for; the rest is paid
  return jsonb_build_object('comp_hours', comp, 'comp_overtime', case when comp = round(ot * 1.5, 2) then ot else round(comp / 1.5, 2) end,
    'paid_overtime', case when comp = round(ot * 1.5, 2) then 0 else ot - round(comp / 1.5, 2) end, 'limit', lim,
    'why', case when comp < round(ot * 1.5, 2) then format('Comp time stops at %s hours, so the rest is paid (29 U.S.C. 207(o)(3)).', trim_scale(lim)) end);
end $$;

-- Comp time is a kind of leave a person can ask for, while the district gives it or anyone still holds some.
create or replace function _hr_ensure_leave_types() returns integer
language plpgsql security definer set search_path = public as $$
declare n int; on_ boolean;
begin
  if current_org() is null then return 0; end if;
  on_ := _hr_overtime_is_comp() or exists (select 1 from comp_ledger);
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
  if on_ then
    insert into leave_types (id, name, source, counts, paid, balance, protects_job, annual_grant, prorate, basis, note, sort) values
      ('COMP', 'Comp time', 'Federal', 'workdays', false, true, false, null, false,
       '29 U.S.C. 207(o)(5): used within a reasonable period after you ask, unless it would unduly disrupt the district''s work',
       'Earned in place of overtime pay, 1.5 hours for each overtime hour. A day is charged at your hours a day.', 35)
      on conflict do nothing;
  end if;
  update leave_types set active = on_ where id = 'COMP' and active is distinct from on_;
  return n;
end $$;

create or replace function _comp_leave_type() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return null; end if;
  perform _hr_ensure_leave_types();
  return null;
end $$;
create trigger comp_leave_type after update of value on settings for each row when (new.key = 'hr_time_overtime_as') execute function _comp_leave_type();
create trigger comp_leave_type after insert on comp_ledger for each statement execute function _comp_leave_type();

-- A comp time balance is kept in hours; leave is asked for in days, so it reads in days at the person's hours a day.
create or replace function leave_balance(p_person uuid, p_leave_type text) returns numeric
language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null or hr_can_see(p_person)
    then case when p_leave_type = 'COMP' then trunc(greatest(_comp_balance(p_person), 0) / _hr_hours_per_day(p_person, current_date), 2)
              else (select coalesce(sum(days), 0) from leave_ledger where person = p_person and leave_type = p_leave_type) end end
$$;

create or replace function save_comp_agreement(p_person uuid, p_agreed_on date, p_limit_hours numeric default null, p_limit_reason text default null,
                                               p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid;
begin
  a := authorize('people.comp.manage', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if _hr_time_employee(p_person) is not null then return refuse('people.comp.manage', _hr_time_employee(p_person), p_person::text); end if;
  if p_agreed_on is null or p_agreed_on > _hr_local_today() then
    return refuse('people.comp.manage', 'Enter the day the agreement was reached. It covers work after that day (29 U.S.C. 207(o)(2)).', p_person::text); end if;
  if coalesce(p_limit_hours, 0) > 240 and nullif(p_limit_reason, '') is null then
    return refuse('people.comp.manage', 'More than 240 hours is only for public safety, emergency response or seasonal work (29 U.S.C. 207(o)(3)(A)). Choose which.', p_person::text); end if;
  if coalesce(p_limit_hours, 240) <= 0 or coalesce(p_limit_hours, 240) > 480 then return refuse('people.comp.manage', 'The limit is between 1 and 480 hours.', p_person::text); end if;
  update comp_agreements set ends = p_agreed_on - 1 where person = p_person and ends is null and agreed_on < p_agreed_on;
  delete from comp_agreements where person = p_person and agreed_on >= p_agreed_on and ends is null;
  insert into comp_agreements (person, agreed_on, limit_hours, limit_reason, note, entered_by)
    values (p_person, p_agreed_on, coalesce(p_limit_hours, case when nullif(p_limit_reason, '') is not null then 480 else hr_setting_int('hr_comp_limit_hours', 240) end),
            nullif(p_limit_reason, ''), nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function end_comp_agreement(p_person uuid, p_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.comp.manage', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update comp_agreements set ends = greatest(coalesce(p_on, _hr_local_today()), agreed_on) where person = p_person and ends is null;
  if not found then return refuse('people.comp.manage', 'There is no comp time agreement to end.', p_person::text); end if;
  return a;
end $$;

create or replace function correct_comp_time(p_person uuid, p_hours numeric, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.comp.manage', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(p_hours, 0) = 0 or abs(p_hours) > 480 then return refuse('people.comp.manage', 'Enter the hours to add, or a minus sign to take hours away.', p_person::text); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('people.comp.manage', 'Say why. It stays with the balance.', p_person::text); end if;
  if _comp_balance(p_person) + p_hours < 0 then return refuse('people.comp.manage', format('That would leave less than zero. The balance is %s hours.', trim_scale(_comp_balance(p_person))), p_person::text); end if;
  insert into comp_ledger (person, entry_date, kind, hours, note, entered_by) values (p_person, _hr_local_today(), 'Corrected', round(p_hours, 2), trim(p_reason), current_person_id());
  return a || jsonb_build_object('balance', _comp_balance(p_person));
end $$;

-- What an hour of comp time is worth when it is paid: the regular rate now, or at separation the higher of the final
-- rate and the average of the last three years (29 U.S.C. 207(o)(4)). The average is over the weeks approved here.
create or replace function _comp_payout_rate(p_person uuid, p_reason text, p_as_of date) returns jsonb
language sql stable security definer set search_path = public as $$
  with r as (select _hr_regular_rate(p_person, p_as_of) as final,
                    (select round(sum(t.regular_rate * (t.regular_hours + t.overtime_hours)) / nullif(sum(t.regular_hours + t.overtime_hours), 0), 4)
                       from timesheets t where t.person = p_person and t.status = 'Approved' and t.regular_rate > 0
                        and t.week_start > p_as_of - interval '3 years' and t.week_start <= p_as_of) as avg3)
  select jsonb_build_object('final_rate', final, 'three_year_average', case when p_reason = 'Separation' then avg3 end,
           'rate', case when p_reason = 'Separation' then greatest(final, avg3) else final end,
           'used', case when p_reason = 'Separation' and avg3 > final then 'the three-year average, which is higher' else 'the regular rate' end)
    from r
$$;

create or replace function _comp_draft_payout(p_person uuid, p_reason text, p_hours numeric, p_as_of date) returns uuid
language plpgsql security definer set search_path = public as $$
declare b jsonb := _comp_payout_rate(p_person, p_reason, p_as_of); id_ uuid;
begin
  if coalesce(p_hours, 0) <= 0 then return null; end if;
  delete from comp_payouts where person = p_person and status = 'Draft' and reason = p_reason;
  insert into comp_payouts (person, reason, hours, rate, basis, amount, as_of, entered_by)
    values (p_person, p_reason, p_hours, (b ->> 'rate')::numeric, b, round(p_hours * (b ->> 'rate')::numeric, 2), p_as_of, current_person_id()) returning id into id_;
  return id_;
end $$;

-- Someone leaves with hours in the bank: the payout is drafted for HR to approve.
create or replace function _comp_on_separation() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return null; end if;
  perform _comp_draft_payout(new.person, 'Separation', _comp_balance(new.person), coalesce(new.last_day, _hr_local_today()));
  update comp_agreements set ends = greatest(coalesce(new.last_day, _hr_local_today()), agreed_on) where person = new.person and ends is null;
  return null;
end $$;
create trigger comp_on_separation after update of status on hr_employees for each row
  when (new.status = 'Terminated' and old.status is distinct from 'Terminated') execute function _comp_on_separation();

create or replace function cash_out_comp(p_person uuid, p_hours numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid;
begin
  a := authorize('people.comp.manage', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(p_hours, 0) <= 0 or p_hours > _comp_balance(p_person) then
    return refuse('people.comp.manage', format('Enter hours above zero, up to the balance of %s.', trim_scale(greatest(_comp_balance(p_person), 0))), p_person::text); end if;
  if _hr_regular_rate(p_person, _hr_local_today()) is null then return refuse('people.comp.manage', 'There is no approved pay rate to pay it at.', p_person::text); end if;
  id_ := _comp_draft_payout(p_person, 'Cash out', round(p_hours, 2), _hr_local_today());
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function decide_comp_payout(p_id uuid, p_approve boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; c comp_payouts; b jsonb; h numeric; ev bigint;
begin
  select * into c from comp_payouts where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such payout.'); end if;
  a := authorize('people.comp.payout', 'human_resources', c.amount, array[c.person, c.entered_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.status <> 'Draft' then return refuse('people.comp.payout', 'This payout is already ' || lower(c.status) || '.', p_id::text); end if;
  if not coalesce(p_approve, false) then
    update comp_payouts set status = 'Cancelled', decided_by = current_person_id(), decided_at = now() where id = p_id;
    return a || jsonb_build_object('status', 'Cancelled');
  end if;
  -- the balance and the rate as they are now: a last week may have been approved since it was drafted
  h := case when c.reason = 'Separation' then _comp_balance(c.person) else least(c.hours, _comp_balance(c.person)) end;
  if h <= 0 then return refuse('people.comp.payout', 'There is no comp time left to pay.', p_id::text); end if;
  b := _comp_payout_rate(c.person, c.reason, c.as_of);
  if (b ->> 'rate') is null then return refuse('people.comp.payout', 'There is no approved pay rate to pay it at.', p_id::text); end if;
  update comp_payouts set status = 'Approved', hours = h, rate = (b ->> 'rate')::numeric, basis = b, amount = round(h * (b ->> 'rate')::numeric, 2),
         decided_by = current_person_id(), decided_at = now() where id = p_id returning * into c;
  insert into comp_ledger (person, entry_date, kind, hours, payout, note, entered_by)
    values (c.person, _hr_local_today(), 'Paid out', -h, p_id, c.reason, current_person_id());
  ev := _hr_extra_pay('comp:' || p_id, 'COMP', c.person, format('Comp time paid out (%s): %s hours at %s', lower(c.reason), trim_scale(h), b ->> 'used'),
                      least(c.as_of, _hr_local_today()), h, c.rate, c.amount, _hr_main_splits(c.person, c.as_of));
  return a || jsonb_build_object('status', 'Approved', 'hours', h, 'amount', c.amount, 'event', ev);
end $$;

-- ===========================================================================
-- 5. Pay that isn't a week of hours: one event payroll listens for
-- ===========================================================================
-- Extra duty by the piece, a substitute's day, paid leave for hourly staff and a comp time payout. The source is the
-- thing that earned it, so it is paid once. The accounts go by their own ids, with the share each carries.
create or replace function _hr_extra_pay(p_source text, p_code text, p_person uuid, p_title text, p_day date, p_hours numeric, p_rate numeric,
                                         p_amount numeric, p_splits jsonb) returns bigint
language plpgsql security definer set search_path = public as $$
begin
  return _publish('people.extra_pay.approved', jsonb_build_object('source', p_source, 'code', p_code, 'person', p_person,
    'employee_id', (select employee_id from people where id = p_person), 'title', p_title, 'day', p_day, 'hours', p_hours, 'rate', p_rate, 'amount', p_amount,
    'accounts', _hr_split_ids(p_splits)), null);
end $$;

create or replace function _hr_split_ids(p_splits jsonb) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('account', r.id, 'percent', (x ->> 'percent')::numeric) order by o), '[]')
    from jsonb_array_elements(coalesce(p_splits, '[]')) with ordinality s(x, o) join records r on r.kind = 'account_code' and r.key = x ->> 'account'
$$;

create or replace function _hr_extra_pay_undo(p_source text, p_person uuid, p_why text) returns bigint
language sql security definer set search_path = public as $$
  select _publish('people.extra_pay.reversed', jsonb_build_object('source', p_source, 'person', p_person, 'why', p_why), null)
$$;

-- ===========================================================================
-- 6. Counting a week
-- ===========================================================================
create or replace function _hr_round_at(p_t timestamptz, p_minutes int) returns timestamptz language sql immutable set search_path = public as $$
  select case when coalesce(p_minutes, 0) <= 0 then p_t else to_timestamp(round(extract(epoch from p_t) / (p_minutes * 60)) * (p_minutes * 60)) end
$$;

drop function _hr_round_time(timestamp, int);   -- replaced: it rounded the clock on the wall

-- The weeks a punch at this moment counts in: its own, and the one next to it when the shift crosses the edge.
create or replace function _hr_punch_weeks(p_person uuid, p_at timestamptz, p_kind text) returns date[]
language sql stable security definer set search_path = public as $$
  with w as (select _hr_week_start((p_at at time zone _hr_tz())::date) as wk),
       b as (select kind, punched_at from time_punches where person = p_person and voided_at is null and punched_at < p_at order by punched_at desc, (kind = 'In') desc limit 1),
       n as (select kind, punched_at from time_punches where person = p_person and voided_at is null and punched_at > p_at order by punched_at, (kind = 'In') limit 1)
  select array_agg(distinct x) from (
    select wk as x from w
    union select _hr_week_start((b.punched_at at time zone _hr_tz())::date) from b where p_kind = 'Out' and b.kind = 'In' and p_at - b.punched_at <= interval '16 hours'
    union select _hr_week_start((n.punched_at at time zone _hr_tz())::date) from n where p_kind = 'In' and n.kind = 'Out' and n.punched_at - p_at <= interval '16 hours') y
$$;

-- An employee's hours for one workweek. A shift that crosses the week's edge counts in each week for the part worked in
-- it. Hours are elapsed time, so the change to or from daylight saving time neither adds nor drops an hour.
create or replace function _hr_time_calc(p_person uuid, p_week date) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  tz text := _hr_tz(); rnd int := hr_setting_int('hr_time_round_minutes', 0);
  ws timestamptz := p_week::timestamp at time zone _hr_tz(); we timestamptz := (p_week + 7)::timestamp at time zone _hr_tz();
  p record; t timestamptz; open_at timestamptz; open_job uuid; s timestamptz; e timestamptz; m numeric; mins numeric := 0; per_day jsonb := '{}';
  work jsonb := '{}'; spans jsonb := '[]'; ex text[] := '{}'; d text; k text;
  hrs numeric; ot numeric; on_clock boolean := false; leave numeric; n int := 0; c jsonb; l jsonb;
begin
  for p in
    select * from (
      (select kind, punched_at, job, 0 as part from time_punches where person = p_person and voided_at is null and punched_at < ws
        order by punched_at desc, (kind = 'In') desc limit 1)
      union all
      (select kind, punched_at, job, 1 from time_punches where person = p_person and voided_at is null and punched_at >= ws and punched_at < we)
      union all
      (select kind, punched_at, job, 2 from time_punches where person = p_person and voided_at is null and punched_at >= we
        order by punched_at, (kind = 'In') limit 1)) x
    order by punched_at, (kind = 'In')
  loop
    if p.part = 1 then n := n + 1; end if;
    t := _hr_round_at(p.punched_at, rnd);
    -- the punch before the week only opens a shift that runs into it; the one after only closes a shift that runs out of it
    continue when p.part = 0 and p.kind = 'Out';
    if p.part = 1 and p.kind = 'Out' and open_at is not null and open_at < ws and t - open_at > interval '16 hours' then open_at := null; end if;
    if p.part = 1 and p.kind = 'In' and open_at is not null and open_at < ws then open_at := null; end if;   -- last week's missing punch
    exit when p.part = 2 and (p.kind = 'In' or open_at is null or t - open_at > interval '16 hours');
    if p.kind = 'In' then
      if open_at is not null then
        ex := ex || format('Clock-in on %s at %s has no clock-out.', to_char(open_at at time zone tz, 'FMDy FMMon FMDD'), to_char(open_at at time zone tz, 'FMHH12:MI AM'));
      end if;
      open_at := t; open_job := p.job;
    elsif open_at is null then
      ex := ex || format('Clock-out on %s at %s has no clock-in.', to_char(t at time zone tz, 'FMDy FMMon FMDD'), to_char(t at time zone tz, 'FMHH12:MI AM'));
    else
      if t - open_at > interval '16 hours' then
        ex := ex || format('The shift starting %s at %s is longer than 16 hours.', to_char(open_at at time zone tz, 'FMDy FMMon FMDD'), to_char(open_at at time zone tz, 'FMHH12:MI AM'));
      end if;
      s := greatest(open_at, ws); e := least(t, we);
      m := greatest(extract(epoch from e - s) / 60, 0);
      if m > 0 then
        mins := mins + m;
        d := (s at time zone tz)::date::text;
        per_day := jsonb_set(per_day, array[d], to_jsonb(coalesce((per_day ->> d)::numeric, 0) + m));
        k := d || '|' || coalesce(open_job::text, '');
        work := jsonb_set(work, array[k], to_jsonb(coalesce((work ->> k)::numeric, 0) + m));
        spans := spans || jsonb_build_object('in', open_at, 'out', t, 'day', (open_at at time zone tz)::date, 'job', open_job);
      end if;
      open_at := null;
    end if;
  end loop;
  if open_at is not null and open_at >= ws then
    if open_at > now() - interval '16 hours' then on_clock := true;
    else ex := ex || format('Clock-in on %s at %s has no clock-out.', to_char(open_at at time zone tz, 'FMDy FMMon FMDD'), to_char(open_at at time zone tz, 'FMHH12:MI AM'));
    end if;
  elsif open_at is not null and open_at > now() - interval '16 hours' then on_clock := true;   -- still on last week's shift
  end if;
  hrs := round(mins / 60, 2);
  ot := greatest(hrs - 40, 0);
  c := _comp_split(p_person, p_week, ot);
  l := _hr_week_lines(p_person, p_week, work, hrs, ot, (c ->> 'comp_overtime')::numeric);
  select count(*) into leave from generate_series(p_week, p_week + 6, interval '1 day') g(d)
  where extract(isodow from g.d) < 6 and exists (select 1 from absences a where a.person = p_person and a.status = 'Approved' and g.d::date between a.starts and a.ends);
  return jsonb_build_object('week_start', p_week, 'week_end', p_week + 6, 'minutes', round(mins, 1), 'hours', hrs,
    'regular_hours', hrs - ot, 'overtime_hours', ot, 'overtime_paid', c -> 'paid_overtime', 'comp_hours', c -> 'comp_hours', 'comp_note', c -> 'why',
    'lines', l -> 'lines', 'regular_rate', l -> 'regular_rate',
    'days', (select coalesce(jsonb_agg(jsonb_build_object('day', q.k, 'hours', round(q.v::numeric / 60, 2)) order by q.k), '[]') from jsonb_each_text(per_day) q(k, v)),
    'jobs', (select coalesce(jsonb_agg(jsonb_build_object('job', q.job, 'title', coalesce(j.title, 'Regular work'), 'hours', round(q.m / 60, 2)) order by q.job nulls first), '[]')
               from (select nullif(split_part(x.k, '|', 2), '')::uuid as job, sum(x.v::numeric) as m from jsonb_each_text(work) x(k, v) group by 1) q
               left join time_jobs j on j.id = q.job),
    'flags', _hr_week_flags(p_person, p_week, spans),
    'exceptions', to_jsonb(ex), 'on_clock', on_clock, 'leave_days', leave, 'punches', n,
    'ended', p_week + 7 <= (now() at time zone tz)::date);
end $$;

-- What payroll pays for a week, line by line: each job at its own rate, a raise from the day it started, overtime at
-- 1.5 times the regular rate, and each line charged to its accounts. With one rate all week, the first 40 hours are
-- straight time and the rest are at 1.5 times. With more than one, every hour is paid at its own rate and overtime adds
-- half the weighted average rate (29 CFR 778.115), charged by each job's share of the hours. For a salaried person who
-- earns overtime, the salary covers the first 40 hours of their own position, so only what is beyond it is listed.
create or replace function _hr_week_lines(p_person uuid, p_week date, p_work jsonb, p_hours numeric, p_ot numeric, p_comp_ot numeric) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare g record; groups jsonb := '[]'; n int := 0; salaried boolean; rr numeric; paid_ot numeric := coalesce(p_ot, 0) - coalesce(p_comp_ot, 0);
        out_ jsonb := '[]'; h numeric; left_ot numeric; oh numeric; total numeric := 0;
begin
  if coalesce(p_hours, 0) <= 0 then return jsonb_build_object('lines', '[]'::jsonb, 'regular_rate', _hr_regular_rate(p_person, p_week + 6)); end if;
  salaried := coalesce((select pay_type = 'Salaried' from hr_employees where person = p_person), false);
  for g in
    with w as (select split_part(x.k, '|', 1)::date as day, nullif(split_part(x.k, '|', 2), '')::uuid as job, x.v::numeric as mins from jsonb_each_text(p_work) x(k, v)),
         r as (select w.mins, w.job, coalesce(j.title, 'Regular work') as title, case when j.kind = 'Extra duty' then 'XDUTY' else 'REG' end as code,
                      coalesce(case when j.id is not null then j.rate end, _hr_regular_rate(p_person, w.day), 0) as rate,
                      case when j.id is not null and jsonb_array_length(j.splits) > 0 then j.splits else _hr_main_splits(p_person, w.day) end as splits
                 from w left join time_jobs j on j.id = w.job),
         s as (select job, title, code, rate, splits, sum(mins) as mins from r group by job, title, code, rate, splits),
         q as (select *, round(mins / 60, 2) as hrs, row_number() over (order by mins desc, title, rate) as rn from s)
    select job, title, code, rate, splits, hrs + case when rn = 1 then p_hours - sum(hrs) over () else 0 end as hrs from q order by (job is not null), title, rate
  loop
    groups := groups || jsonb_build_object('job', g.job, 'title', g.title, 'code', g.code, 'rate', g.rate, 'splits', g.splits, 'hours', g.hrs);
    n := n + 1; total := total + g.hrs * g.rate;
  end loop;
  rr := round(total / p_hours, 4);
  if (select count(distinct (x ->> 'rate')::numeric) = 1 and n = 1 from jsonb_array_elements(groups) x) then
    for g in select * from jsonb_to_recordset(groups) as x(job uuid, title text, code text, rate numeric, splits jsonb, hours numeric) loop
      out_ := out_ || _hr_line_parts(g.job, g.title, g.code, g.splits, case when salaried and g.job is null then 0 else p_hours - p_ot end, g.rate, paid_ot, round(g.rate * 1.5, 4), false, salaried);
    end loop;
  else
    left_ot := paid_ot; h := 0;
    for g in select x.*, row_number() over (order by x.o desc) as back from (
               select (y ->> 'job')::uuid as job, y ->> 'title' as title, y ->> 'code' as code, (y ->> 'rate')::numeric as rate, y -> 'splits' as splits, (y ->> 'hours')::numeric as hours, o
                 from jsonb_array_elements(groups) with ordinality z(y, o)) x order by x.o loop
      oh := case when g.back = 1 then left_ot else round(paid_ot * g.hours / p_hours, 2) end;
      left_ot := left_ot - oh;
      -- the overtime hours that became comp time are not paid in money, so they come off each job by its share
      h := case when salaried and g.job is null then greatest(g.hours - 40, 0) else g.hours - round(coalesce(p_comp_ot, 0) * g.hours / p_hours, 2) end;
      out_ := out_ || _hr_line_parts(g.job, g.title, g.code, g.splits, h, g.rate, oh, round(rr * 0.5, 4), true, salaried);
    end loop;
  end if;
  return jsonb_build_object('lines', out_, 'regular_rate', rr);
end $$;

-- One line for each account a job's pay is charged to; the last one carries the rounding
create or replace function _hr_line_parts(p_job uuid, p_title text, p_code text, p_splits jsonb, p_reg numeric, p_rate numeric, p_ot numeric, p_ot_rate numeric,
                                          p_premium boolean, p_beyond_salary boolean) returns jsonb
language plpgsql immutable set search_path = public as $$
declare x jsonb; o int := 0; n int; reg_left numeric := p_reg; ot_left numeric := p_ot; r numeric; t numeric; out_ jsonb := '[]';
begin
  if coalesce(p_reg, 0) = 0 and coalesce(p_ot, 0) = 0 then return out_; end if;
  if jsonb_array_length(coalesce(p_splits, '[]')) = 0 then p_splits := '[{"percent": 100}]'; end if;
  n := jsonb_array_length(p_splits);
  for x in select * from jsonb_array_elements(p_splits) loop
    o := o + 1;
    r := case when o = n then reg_left else round(p_reg * (x ->> 'percent')::numeric / 100, 2) end;
    t := case when o = n then ot_left else round(p_ot * (x ->> 'percent')::numeric / 100, 2) end;
    reg_left := reg_left - r; ot_left := ot_left - t;
    if r <> 0 or t <> 0 then
      out_ := out_ || jsonb_build_object('title', p_title, 'code', p_code, 'account', x ->> 'account', 'regular_hours', r, 'regular_rate', p_rate,
                                         'overtime_hours', t, 'overtime_rate', p_ot_rate, 'premium', p_premium, 'beyond_salary', p_beyond_salary);
    end if;
  end loop;
  return out_;
end $$;

-- What a supervisor should look at. Nothing here changes pay: pay follows the punches.
create or replace function _hr_week_flags(p_person uuid, p_week date, p_spans jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare tz text := _hr_tz(); grace interval := make_interval(mins => hr_setting_int('hr_time_shift_grace', 7)); today date := _hr_local_today();
        pos uuid; mine boolean; out_ jsonb := '[]'; d date; s record; f timestamptz; l timestamptz; st timestamptz; en timestamptz; any_ boolean; x record;
begin
  for x in select punched_at, kind, place, place_result from time_punches where person = p_person and voided_at is null and place_result in ('Outside', 'Not shared')
             and punched_at >= (p_week::timestamp at time zone tz) and punched_at < ((p_week + 7)::timestamp at time zone tz) order by punched_at loop
    out_ := out_ || jsonb_build_object('kind', x.place_result, 'day', (x.punched_at at time zone tz)::date, 'text', format('Clocked %s on %s at %s %s.', lower(x.kind),
      to_char(x.punched_at at time zone tz, 'FMDy FMMon FMDD'), to_char(x.punched_at at time zone tz, 'FMHH12:MI AM'),
      case when x.place_result = 'Outside' then 'away from ' || coalesce(x.place, 'every listed place') else 'without sharing the phone''s place' end));
  end loop;
  select a.position into pos from position_assignments a where a.person = p_person and a.starts <= p_week + 6 and (a.ends is null or a.ends >= p_week) order by a.starts desc limit 1;
  mine := exists (select 1 from work_shifts w where w.person = p_person and w.starts <= p_week + 6 and (w.ends is null or w.ends >= p_week));
  if not exists (select 1 from work_shifts w where ((mine and w.person = p_person) or (not mine and w.position = pos)) and w.starts <= p_week + 6 and (w.ends is null or w.ends >= p_week)) then
    return out_; end if;
  for d in select p_week + i from generate_series(0, 6) i loop
    exit when d > today;
    any_ := false;
    for s in select w.start_time, w.end_time from work_shifts w where ((mine and w.person = p_person) or (not mine and w.position = pos))
               and w.starts <= d and (w.ends is null or w.ends >= d) and extract(isodow from d)::int = any (w.weekdays) order by w.start_time loop
      any_ := true;
      st := (d + s.start_time) at time zone tz; en := (d + s.end_time + case when s.end_time <= s.start_time then interval '1 day' else interval '0' end) at time zone tz;
      select min((y ->> 'in')::timestamptz), max((y ->> 'out')::timestamptz) into f, l from jsonb_array_elements(p_spans) y
       where (y ->> 'in')::timestamptz < en + interval '4 hours' and (y ->> 'out')::timestamptz > st - interval '4 hours';
      if f is null then
        if en < now() and not exists (select 1 from absences a where a.person = p_person and a.status in ('Requested', 'Approved') and d between a.starts and a.ends)
           and (_hr_person_calendar(p_person, d) is null or exists (select 1 from calendar_workdays c where c.calendar = _hr_person_calendar(p_person, d) and c.day = d)
                or extract(isodow from d) > 5) then
          out_ := out_ || jsonb_build_object('kind', 'Missed', 'day', d, 'text', format('No punches for the %s shift on %s.', to_char(s.start_time, 'FMHH12:MI AM'), to_char(d, 'FMDy FMMon FMDD')));
        end if;
      else
        if f > st + grace then out_ := out_ || jsonb_build_object('kind', 'Late', 'day', d, 'text', format('Started %s at %s; the shift starts at %s.', to_char(d, 'FMDy FMMon FMDD'), to_char(f at time zone tz, 'FMHH12:MI AM'), to_char(s.start_time, 'FMHH12:MI AM')));
        elsif f < st - grace then out_ := out_ || jsonb_build_object('kind', 'Early', 'day', d, 'text', format('Started %s at %s, before the %s shift.', to_char(d, 'FMDy FMMon FMDD'), to_char(f at time zone tz, 'FMHH12:MI AM'), to_char(s.start_time, 'FMHH12:MI AM'))); end if;
        if l < en - grace and en < now() then out_ := out_ || jsonb_build_object('kind', 'Left early', 'day', d, 'text', format('Finished %s at %s; the shift ends at %s.', to_char(d, 'FMDy FMMon FMDD'), to_char(l at time zone tz, 'FMHH12:MI AM'), to_char(s.end_time, 'FMHH12:MI AM')));
        elsif l > en + grace then out_ := out_ || jsonb_build_object('kind', 'Stayed late', 'day', d, 'text', format('Finished %s at %s, after the shift''s %s end.', to_char(d, 'FMDy FMMon FMDD'), to_char(l at time zone tz, 'FMHH12:MI AM'), to_char(s.end_time, 'FMHH12:MI AM'))); end if;
      end if;
    end loop;
    if not any_ and exists (select 1 from jsonb_array_elements(p_spans) y where (y ->> 'day')::date = d and y ->> 'job' is null) then
      out_ := out_ || jsonb_build_object('kind', 'Unscheduled', 'day', d, 'text', format('Worked %s with no shift that day.', to_char(d, 'FMDy FMMon FMDD')));
    end if;
  end loop;
  return out_;
end $$;

create or replace function _hr_timesheet_sync(p_person uuid, p_week date) returns timesheets
language plpgsql security definer set search_path = public as $$
declare c jsonb := _hr_time_calc(p_person, p_week); t timesheets;
begin
  insert into timesheets (person, week_start) values (p_person, p_week) on conflict (org_id, person, week_start) do nothing;
  update timesheets set minutes_worked = (c ->> 'minutes')::numeric, regular_hours = (c ->> 'regular_hours')::numeric,
    overtime_hours = (c ->> 'overtime_hours')::numeric, overtime_paid = (c ->> 'overtime_paid')::numeric, comp_hours = (c ->> 'comp_hours')::numeric,
    leave_days = (c ->> 'leave_days')::numeric, days = c -> 'days', exceptions = c -> 'exceptions', lines = coalesce(c -> 'lines', '[]'), flags = c -> 'flags',
    regular_rate = (c ->> 'regular_rate')::numeric, updated_at = now()
  where person = p_person and week_start = p_week and status <> 'Approved';
  select * into t from timesheets where person = p_person and week_start = p_week;
  return t;
end $$;

-- Every week a punch touches, brought up to date
create or replace function _hr_sync_weeks(p_person uuid, p_weeks date[]) returns void
language sql security definer set search_path = public as $$
  select _hr_timesheet_sync(p_person, w) from unnest(p_weeks) w
$$;

-- ===========================================================================
-- 7. Punches: the job, the place, the badge, and a kiosk with no connection
-- ===========================================================================
drop function _hr_punch(uuid, text, uuid, text);
drop function punch(text);
drop function kiosk_punch(uuid, text, text, text);

-- The jobs a person can clock in to today, beside their regular work
create or replace function _time_jobs_today(p_person uuid, p_on date) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', j.id, 'title', j.title, 'kind', j.kind, 'campus', _place(j.campus), 'ends', j.ends) order by j.title), '[]')
    from time_jobs j where j.person = p_person and j.status = 'Approved' and j.pay_as = 'Hourly' and p_on between j.starts and j.ends
$$;

-- Compares a phone's place with the listed places, once, and answers with the nearest place's name and in or out. The
-- map point is not stored or logged.
create or replace function _time_place_check(p_lat numeric, p_lng numeric, p_accuracy numeric default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when p_lat is null or p_lng is null then jsonb_build_object('result', 'Not shared')
    else coalesce((select jsonb_build_object('place', name, 'result', case when dist <= radius_m + least(greatest(coalesce(p_accuracy, 0), 0), 100) then 'Inside' else 'Outside' end)
      from (select name, radius_m, 6371000 * 2 * asin(least(1, sqrt(power(sin(radians((lat - p_lat)::float8) / 2), 2)
                     + cos(radians(p_lat::float8)) * cos(radians(lat::float8)) * power(sin(radians((lng - p_lng)::float8) / 2), 2)))) as dist
              from time_places where active) d
      order by (dist > radius_m + least(greatest(coalesce(p_accuracy, 0), 0), 100)), dist limit 1), jsonb_build_object('result', 'Outside')) end
$$;

create or replace function _hr_punch(p_person uuid, p_source text, p_clock uuid, p_kind text default null, p_job uuid default null, p_at timestamptz default now(),
                                     p_place jsonb default null, p_face boolean default null, p_ref text default null, p_offline boolean default false, p_clock_off int default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare last time_punches; k text := p_kind; pid uuid; wk date; c jsonb; wks date[]; day date := (p_at at time zone _hr_tz())::date; ttl text; w date;
begin
  if p_ref is not null and exists (select 1 from time_punches where client_ref = p_ref) then return jsonb_build_object('allowed', true, 'already', true); end if;
  select * into last from time_punches where person = p_person and voided_at is null and punched_at <= p_at order by punched_at desc, (kind = 'In') desc limit 1;
  if k is null then
    k := case when last.kind = 'In' and last.punched_at > p_at - interval '16 hours' then 'Out' else 'In' end;
  end if;
  if k = 'Switch' and not (last.kind = 'In' and last.punched_at > p_at - interval '16 hours') then k := 'In'; end if;
  if last.punched_at > p_at - interval '1 minute' and last.kind = k then
    return jsonb_build_object('allowed', false, 'reason', 'You just clocked ' || lower(k) || '.');
  end if;
  if p_job is not null then
    select title into ttl from time_jobs where id = p_job and person = p_person and status = 'Approved' and pay_as = 'Hourly' and day between starts and ends;
    if ttl is null then return jsonb_build_object('allowed', false, 'reason', 'That job isn''t open to you today. Ask your supervisor.'); end if;
  end if;
  if k = 'Switch' and last.job is not distinct from p_job then
    return jsonb_build_object('allowed', false, 'reason', format('You''re already clocked in to %s.', coalesce(ttl, 'your regular work'))); end if;
  wks := _hr_punch_weeks(p_person, p_at, case when k = 'Switch' then 'Out' else k end);
  if exists (select 1 from timesheets where person = p_person and week_start = any (wks) and status = 'Approved') then
    return jsonb_build_object('allowed', false, 'reason', 'That week is already approved. Tell your supervisor, and HR reopens it.'); end if;
  if k = 'Switch' then
    insert into time_punches (person, punched_at, kind, source, clock, entered_by, job, note, client_ref, offline, clock_off_seconds)
      values (p_person, p_at, 'Out', p_source, p_clock, coalesce(current_person_id(), p_person), last.job, 'Changed jobs', p_ref || ':out', p_offline, p_clock_off);
  end if;
  insert into time_punches (person, punched_at, kind, source, clock, entered_by, job, place, place_result, face_id, client_ref, offline, clock_off_seconds)
  values (p_person, p_at, case when k = 'Switch' then 'In' else k end, p_source, p_clock, coalesce(current_person_id(), p_person),
          case when k = 'Out' then last.job else p_job end, p_place ->> 'place', p_place ->> 'result', p_face, p_ref, p_offline, p_clock_off) returning id into pid;
  perform _hr_sync_weeks(p_person, wks);
  wk := _hr_week_start(day);
  c := _hr_time_calc(p_person, wk);
  return jsonb_build_object('allowed', true, 'id', pid, 'kind', case when k = 'Switch' then 'In' else k end, 'at', p_at, 'week_hours', c -> 'hours', 'job', ttl,
    'place', p_place ->> 'result',
    'message', concat_ws(' ',
      case when k = 'Switch' then format('Changed to %s at %s.', coalesce(ttl, 'your regular work'), to_char(p_at at time zone _hr_tz(), 'FMHH12:MI AM'))
           else format('Clocked %s%s at %s.', lower(k), case when k = 'In' and ttl is not null then ' to ' || ttl else '' end, to_char(p_at at time zone _hr_tz(), 'FMHH12:MI AM')) end,
      format('%s hours so far this week.', trim_scale((c ->> 'hours')::numeric)),
      case when p_place ->> 'result' = 'Outside' then 'You''re away from the listed places, so your supervisor will see that.'
           when p_place ->> 'result' = 'Not shared' then 'Your phone''s place wasn''t shared, so your supervisor will see that.' end,
      case when k <> 'Out' and (c ->> 'hours')::numeric >= hr_setting_int('hr_time_warn_hours', 36) then 'You''re close to 40 hours. Check with your supervisor before you go over.' end));
end $$;

-- Clock in or out from My HR or the phone, when the district allows it. p_kind: In, Out, Switch (to p_job, or back to
-- regular work), or blank to do the next one. p_from is 'Phone' from the app.
create or replace function punch(p_kind text default null, p_job uuid default null, p_lat numeric default null, p_lng numeric default null,
                                 p_accuracy numeric default null, p_face boolean default null, p_from text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); why text; places text; at_ jsonb; r jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if coalesce((select (value #>> '{}')::boolean from settings where key = 'hr_time_web_punch'), true) is not true then
    return refuse('people.time.punch', 'Clock in at a kiosk; the district doesn''t allow clocking in from My HR.', null);
  end if;
  if p_kind is not null and p_kind not in ('In', 'Out', 'Switch') then return refuse('people.time.punch', 'In, Out or Switch.', p_kind); end if;
  why := _hr_time_employee(me);
  if why is not null then return refuse('people.time.punch', why, null); end if;
  if p_from = 'Phone' and coalesce((_setting('hr_time_face_id') #>> '{}')::boolean, false) and p_face is not true then
    return jsonb_build_object('allowed', false, 'face_id', true, 'reason', 'Your district asks for Face ID to clock in on a phone. Try again and look at the phone.'); end if;
  places := coalesce(_setting('hr_time_places') #>> '{}', 'Off');
  if places in ('Flag', 'Refuse') and exists (select 1 from time_places where active) then
    at_ := _time_place_check(p_lat, p_lng, p_accuracy);
    if places = 'Refuse' and at_ ->> 'result' <> 'Inside' then
      return refuse('people.time.punch', case when at_ ->> 'result' = 'Outside' then 'You''re not at a listed place.' else 'Share your phone''s place to clock in here.' end
        || ' If you''re working, tell your supervisor now so the time is added. All time worked is paid.', null); end if;
  end if;
  perform write_audit('people.time.punch', 'Allowed', case when p_from = 'Phone' then 'phone' else 'web' end);
  return _hr_punch(me, case when p_from = 'Phone' then 'Phone' else 'Web' end, null, p_kind, p_job, now(), at_, case when p_from = 'Phone' then p_face end);
end $$;

-- Who is at the kiosk: a badge (and a PIN, if the district asks), or an employee id and a PIN. Never says which was wrong.
create or replace function _kiosk_who(p_employee_id text, p_pin text, p_badge text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare who uuid; pin time_pins; nope text := case when nullif(trim(p_badge), '') is null then 'Employee ID or PIN not recognized.' else 'Badge not recognized. Use your employee ID and PIN.' end;
begin
  if nullif(trim(p_badge), '') is not null then
    select b.person into who from time_badges b join people p on p.id = b.person and p.active where b.code_hash = _hr_hash('badge', upper(trim(p_badge)));
    if who is null then
      perform write_audit('people.time.punch', 'Denied', 'unknown badge');
      return jsonb_build_object('allowed', false, 'reason', nope); end if;
    if not coalesce((_setting('hr_time_badge_pin') #>> '{}')::boolean, false) then return jsonb_build_object('allowed', true, 'person', who); end if;
    if nullif(p_pin, '') is null then return jsonb_build_object('allowed', false, 'needs_pin', true, 'reason', 'Now enter your PIN.'); end if;
  else
    select id into who from people where employee_id = trim(p_employee_id) and active;
  end if;
  select * into pin from time_pins where person = who;
  if who is null or pin.person is null then
    perform write_audit('people.time.punch', 'Denied', 'unknown employee or no PIN');
    return jsonb_build_object('allowed', false, 'reason', nope);
  end if;
  if pin.locked_until > now() then return jsonb_build_object('allowed', false, 'reason', 'Too many tries. Wait 15 minutes or ask HR to reset your PIN.'); end if;
  if pin.pin_hash <> _hr_hash(pin.pin_salt, coalesce(p_pin, '')) then
    update time_pins set failed = failed + 1, locked_until = case when failed + 1 >= 5 then now() + interval '15 minutes' end where person = who;
    perform write_audit('people.time.punch', 'Denied', 'wrong PIN');
    return jsonb_build_object('allowed', false, 'reason', nope);
  end if;
  update time_pins set failed = 0, locked_until = null where person = who;
  return jsonb_build_object('allowed', true, 'person', who);
end $$;

create or replace function _kiosk_clock(p_clock uuid, p_key text) returns text
language plpgsql security definer set search_path = public as $$
declare c time_clocks;
begin
  if current_org() is null then return 'This kiosk isn''t signed in to a district.'; end if;
  select * into c from time_clocks where id = p_clock and active;
  if not found or c.key_hash <> _hr_hash(c.key_salt, coalesce(p_key, '')) then
    perform write_audit('people.time.punch', 'Denied', 'clock key');
    return 'This clock isn''t registered. Ask HR to set it up again.';
  end if;
  update time_clocks set last_seen = now() where id = c.id;
  return null;
end $$;

-- The kiosk. Someone with another job open today is asked which one before they clock in: p_job is 'regular' or the
-- job's id. p_kind 'Switch' changes jobs without clocking out.
create or replace function kiosk_punch(p_clock uuid, p_key text, p_employee_id text default null, p_pin text default null, p_badge text default null,
                                       p_job text default null, p_kind text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w jsonb; who uuid; why text; r jsonb; jobs jsonb; last time_punches; job_ uuid; first_ text;
begin
  why := _kiosk_clock(p_clock, p_key);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if p_kind is not null and p_kind not in ('In', 'Out', 'Switch') then return jsonb_build_object('allowed', false, 'reason', 'In, Out or Switch.'); end if;
  w := _kiosk_who(p_employee_id, p_pin, p_badge);
  if not (w ->> 'allowed')::boolean then return w; end if;
  who := (w ->> 'person')::uuid;
  why := _hr_time_employee(who);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  first_ := split_part(replace((select full_name from people where id = who), ' (synthetic)', ''), ' ', 1);
  if nullif(p_job, '') is not null and p_job <> 'regular' then
    begin job_ := p_job::uuid; exception when others then return jsonb_build_object('allowed', false, 'reason', 'Choose a job from the list.'); end;
  end if;
  jobs := _time_jobs_today(who, _hr_local_today());
  if jsonb_array_length(jobs) > 0 and nullif(p_job, '') is null and p_kind is distinct from 'Out' then
    select * into last from time_punches where person = who and voided_at is null order by punched_at desc, (kind = 'In') desc limit 1;
    return jsonb_build_object('allowed', true, 'choose', true, 'name', first_, 'jobs', jobs,
      'on_clock', coalesce(last.kind = 'In' and last.punched_at > now() - interval '16 hours', false), 'current', last.job,
      'message', case when last.kind = 'In' and last.punched_at > now() - interval '16 hours' then 'Clock out, or change jobs?' else 'Which job are you clocking in to?' end);
  end if;
  r := _hr_punch(who, 'Kiosk', p_clock, p_kind, job_);
  perform write_audit('people.time.punch', case when (r ->> 'allowed')::boolean then 'Allowed' else 'Denied' end, 'kiosk');
  return r || jsonb_build_object('name', first_);
end $$;

-- Punches a kiosk kept while it had no connection. Each has the kiosk's own id for it, so sending it again changes
-- nothing. p_sent_at is what the kiosk's clock says now: the difference from the server's clock is taken off each punch
-- and kept beside it. Each punch is answered on its own, so one that can't be taken doesn't hold up the rest.
create or replace function kiosk_sync(p_clock uuid, p_key text, p_sent_at timestamptz, p_punches jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare why text; x jsonb; off_ interval := now() - p_sent_at; at_ timestamptz; w jsonb; r jsonb; out_ jsonb := '[]'; job_ uuid; who uuid;
begin
  why := _kiosk_clock(p_clock, p_key);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if p_sent_at is null or jsonb_typeof(p_punches) is distinct from 'array' or jsonb_array_length(p_punches) > 500 then
    return jsonb_build_object('allowed', false, 'reason', 'Send up to 500 punches at a time, with the kiosk''s own time.'); end if;
  if abs(extract(epoch from off_)) <= 60 then off_ := interval '0'; end if;
  for x in select v from jsonb_array_elements(p_punches) v order by v ->> 'at' loop
    begin
      at_ := (x ->> 'at')::timestamptz + off_;
      job_ := case when coalesce(x ->> 'job', 'regular') in ('', 'regular') then null else (x ->> 'job')::uuid end;
      if length(coalesce(x ->> 'ref', '')) < 8 then r := jsonb_build_object('allowed', false, 'reason', 'This punch has no id.');
      elsif exists (select 1 from time_punches where client_ref = x ->> 'ref') then r := jsonb_build_object('allowed', true, 'already', true);
      elsif at_ > now() + interval '1 minute' or at_ < now() - interval '14 days' then
        r := jsonb_build_object('allowed', false, 'reason', 'This punch is more than 14 days old or in the future. HR adds it by hand.');
      elsif coalesce(x ->> 'kind', '') not in ('In', 'Out', 'Switch') then r := jsonb_build_object('allowed', false, 'reason', 'This punch doesn''t say in or out.');
      else
        w := _kiosk_who(x ->> 'employee_id', x ->> 'pin', x ->> 'badge');
        who := (w ->> 'person')::uuid;
        if not (w ->> 'allowed')::boolean then r := w;
        elsif _hr_time_employee(who) is not null then r := jsonb_build_object('allowed', false, 'reason', _hr_time_employee(who));
        else r := _hr_punch(who, 'Kiosk', p_clock, x ->> 'kind', job_, at_, null, null, x ->> 'ref', true, extract(epoch from off_)::int); end if;
      end if;
    exception when others then r := jsonb_build_object('allowed', false, 'reason', 'This punch couldn''t be read.');
    end;
    out_ := out_ || jsonb_build_object('ref', x ->> 'ref', 'taken', coalesce((r ->> 'allowed')::boolean, false), 'reason', r ->> 'reason');
  end loop;
  perform write_audit('people.time.punch', 'Allowed', format('kiosk sent %s kept punches', jsonb_array_length(p_punches)));
  return jsonb_build_object('allowed', true, 'clock_off_seconds', extract(epoch from off_)::int, 'results', out_);
end $$;

-- A new badge: a random code, shown once to print. The badge before it stops working.
create or replace function make_time_badge(p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; code text := ''; abc constant text := '23456789ABCDEFGHJKMNPQRSTUVWXYZ'; h text := encode(sha256(convert_to(gen_random_uuid()::text || gen_random_uuid()::text || clock_timestamp()::text, 'UTF8')), 'hex'); i int;
begin
  a := authorize('people.time.jobs', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if _hr_time_employee(p_person) is not null then return refuse('people.time.jobs', _hr_time_employee(p_person), p_person::text); end if;
  for i in 0 .. 13 loop code := code || substr(abc, 1 + (('x' || substr(h, 1 + i * 4, 4))::bit(16)::int % length(abc)), 1); end loop;
  insert into time_badges (person, code_hash, made_by) values (p_person, _hr_hash('badge', code), current_person_id())
    on conflict (person) do update set code_hash = excluded.code_hash, made_by = excluded.made_by, made_at = now();
  return a || jsonb_build_object('code', code, 'name', (select full_name from people where id = p_person),
    'note', 'Print it now. The code is shown only once, and any badge this person had stops working.');
end $$;

create or replace function stop_time_badge(p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.time.jobs', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from time_badges where person = p_person;
  if not found then return refuse('people.time.jobs', 'This person has no badge.', p_person::text); end if;
  return a;
end $$;

-- One punch from another clock's file (import kind time_punches). HR loads it; the same row twice is taken once.
create or replace function import_time_punch(p_employee_id text, p_date date, p_time time, p_kind text, p_job text default null, p_clock text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; who uuid; at_ timestamptz; k text := initcap(trim(p_kind)); j uuid; r jsonb;
begin
  select id into who from people where employee_id = trim(p_employee_id) and active;
  a := authorize('people.time.correct', 'human_resources', null, array_remove(array[who], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if who is null then return refuse('people.time.correct', format('There is no active employee %s.', p_employee_id)); end if;
  if _hr_time_employee(who) is not null then return refuse('people.time.correct', _hr_time_employee(who), p_employee_id); end if;
  if k not in ('In', 'Out') then return refuse('people.time.correct', 'The punch is In or Out.', p_kind); end if;
  at_ := (p_date + p_time) at time zone _hr_tz();
  if at_ > now() then return refuse('people.time.correct', 'A punch can''t be in the future.', p_employee_id); end if;
  if nullif(trim(p_job), '') is not null then
    select id into j from time_jobs where person = who and lower(title) = lower(trim(p_job)) and status = 'Approved' and p_date between starts and ends order by starts desc limit 1;
    if j is null then return refuse('people.time.correct', format('%s has no approved job called %s on that day.', p_employee_id, p_job)); end if;
  end if;
  r := _hr_punch(who, 'File', null, k, j, at_, null, null, format('file:%s:%s:%s', trim(p_employee_id), to_char(p_date + p_time, 'YYYYMMDDHH24MISS'), k));
  if coalesce((r ->> 'allowed')::boolean, false) and nullif(trim(p_clock), '') is not null and r ? 'id' then
    update time_punches set note = 'From ' || trim(p_clock) where id = (r ->> 'id')::uuid; end if;
  return r;
end $$;

-- A missing or wrong punch: add the right one (with a reason) or void the wrong one. Never your own; never an approved week.
drop function correct_punch(uuid, timestamptz, text, text);
create or replace function correct_punch(p_person uuid, p_at timestamptz, p_kind text, p_reason text, p_job uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; wks date[]; pid uuid;
begin
  a := _hr_time_may(p_person, 'people.time.correct');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind not in ('In', 'Out') or p_at is null then return refuse('people.time.correct', 'Enter the time and In or Out.', null); end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('people.time.correct', 'Say why the punch is being added.', null); end if;
  if p_at > now() then return refuse('people.time.correct', 'A punch can''t be in the future.', null); end if;
  if p_job is not null and not exists (select 1 from time_jobs where id = p_job and person = p_person and status = 'Approved' and pay_as = 'Hourly'
                                        and (p_at at time zone _hr_tz())::date between starts and ends) then
    return refuse('people.time.correct', 'That job isn''t open to this person on that day.', p_job::text); end if;
  wks := _hr_punch_weeks(p_person, p_at, p_kind);
  if exists (select 1 from timesheets where person = p_person and week_start = any (wks) and status = 'Approved') then
    return refuse('people.time.correct', case when cardinality(wks) > 1 then 'This shift crosses into a week that is approved. HR reopens it first.' else 'That week is approved. HR reopens it first.' end, wks[1]::text);
  end if;
  insert into time_punches (person, punched_at, kind, source, note, entered_by, job)
  values (p_person, p_at, p_kind, 'Correction', trim(p_reason), current_person_id(), case when p_kind = 'In' then p_job end) returning id into pid;
  perform _hr_sync_weeks(p_person, wks);
  return jsonb_build_object('allowed', true, 'id', pid);
end $$;

create or replace function void_punch(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; x time_punches; wks date[];
begin
  select * into x from time_punches where id = p_id and voided_at is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such punch.'); end if;
  a := _hr_time_may(x.person, 'people.time.correct');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('people.time.correct', 'Say why the punch is being removed.', null); end if;
  wks := _hr_punch_weeks(x.person, x.punched_at, x.kind);
  if exists (select 1 from timesheets where person = x.person and week_start = any (wks) and status = 'Approved') then
    return refuse('people.time.correct', case when cardinality(wks) > 1 then 'This shift crosses into a week that is approved. HR reopens it first.' else 'That week is approved. HR reopens it first.' end, wks[1]::text);
  end if;
  update time_punches set voided_at = now(), voided_by = current_person_id(), void_reason = trim(p_reason) where id = p_id;
  perform _hr_sync_weeks(x.person, wks);
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 8. Approving a week
-- ===========================================================================

-- A second job with its own supervisor: that supervisor confirms its hours before the week is approved.
create or replace function _job_hours_waiting(p_timesheet uuid) returns table (job uuid, title text, hours numeric, supervisor uuid)
language plpgsql stable security definer set search_path = public as $$
declare t timesheets; boss uuid;
begin
  select * into t from timesheets where id = p_timesheet and status <> 'Approved';
  -- The week is only counted when someone else runs one of their jobs, which is rare
  if not found or not exists (select 1 from time_jobs j where j.person = t.person and j.supervisor is not null and j.supervisor <> t.person and j.starts <= t.week_start + 6) then return; end if;
  boss := hr_supervisor(t.person);
  return query select j.id, j.title, (x ->> 'hours')::numeric, j.supervisor
    from jsonb_array_elements(_hr_time_calc(t.person, t.week_start) -> 'jobs') x join time_jobs j on j.id = (x ->> 'job')::uuid
   where j.supervisor is not null and j.supervisor <> t.person and j.supervisor is distinct from boss
     and not exists (select 1 from time_job_oks o where o.timesheet = t.id and o.job = j.id and o.hours = (x ->> 'hours')::numeric);
end $$;

create or replace function confirm_job_hours(p_timesheet uuid, p_job uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); w record; t timesheets; a jsonb;
begin
  select * into t from timesheets where id = p_timesheet;
  select * into w from _job_hours_waiting(p_timesheet) x where x.job = p_job;
  if me is null or w.job is null then return jsonb_build_object('allowed', false, 'reason', 'Those hours aren''t waiting for anyone to confirm.'); end if;
  if me = t.person then return refuse('people.timesheet.approve', 'No one confirms their own hours.', p_timesheet::text); end if;
  if w.supervisor <> me then
    a := authorize('people.timesheet.approve', 'human_resources', null, array[t.person]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  else perform write_audit('people.timesheet.approve', 'Allowed', 'job supervisor'); end if;
  insert into time_job_oks (timesheet, job, hours, confirmed_by) values (p_timesheet, p_job, w.hours, me)
    on conflict (timesheet, job) do update set hours = excluded.hours, confirmed_by = excluded.confirmed_by, confirmed_at = now();
  return jsonb_build_object('allowed', true, 'hours', w.hours);
end $$;

create or replace function approve_timesheet(p_id uuid, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; t timesheets; ev bigint; c jsonb; w text;
begin
  select * into t from timesheets where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such timesheet.'); end if;
  a := _hr_time_may(t.person, 'people.timesheet.approve');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if t.status = 'Approved' then return refuse('people.timesheet.approve', 'This week is already approved.', p_id::text); end if;
  if t.week_start + 7 > _hr_local_today() then return refuse('people.timesheet.approve', 'Approve a week after it ends.', p_id::text); end if;
  t := _hr_timesheet_sync(t.person, t.week_start);
  c := _hr_time_calc(t.person, t.week_start);
  if (c ->> 'on_clock')::boolean then
    return refuse('people.timesheet.approve', 'They are still on the shift that started last week. Approve it once they clock out.', p_id::text); end if;
  if jsonb_array_length(t.exceptions) > 0 then
    return refuse('people.timesheet.approve', 'Fix the punches first: ' || (t.exceptions ->> 0), p_id::text);
  end if;
  select string_agg(format('%s hours of %s, by %s', trim_scale(x.hours), x.title, (select replace(full_name, ' (synthetic)', '') from people where id = x.supervisor)), '; ') into w
    from _job_hours_waiting(p_id) x;
  if w is not null then return refuse('people.timesheet.approve', 'These hours are confirmed first: ' || w || '.', p_id::text); end if;
  update timesheets set status = 'Approved', decided_by = current_person_id(), decided_at = now(), decision_note = p_note where id = p_id;
  if t.comp_hours > 0 then
    insert into comp_ledger (person, entry_date, kind, hours, timesheet, note, entered_by)
      values (t.person, t.week_start + 6, 'Earned', t.comp_hours, p_id, format('Week of %s', to_char(t.week_start, 'FMMon FMDD')), current_person_id());
  end if;
  ev := _publish('people.timesheet.approved', jsonb_build_object('timesheet', p_id, 'person', t.person,
    'employee_id', (select employee_id from people where id = t.person), 'week_start', t.week_start, 'week_end', t.week_start + 6,
    'regular_hours', t.regular_hours, 'overtime_hours', t.overtime_paid,
    'comp_hours', t.comp_hours, 'regular_rate', t.regular_rate, 'overtime_rate', round(t.regular_rate * 1.5, 4),
    'lines', (select coalesce(jsonb_agg((x - 'account') || jsonb_build_object('account', (select id from records where kind = 'account_code' and key = x ->> 'account'))), '[]')
                from jsonb_array_elements(t.lines) x)), null);
  return jsonb_build_object('allowed', true, 'event', ev, 'regular_hours', t.regular_hours, 'overtime_hours', t.overtime_hours, 'overtime_paid', t.overtime_paid,
    'comp_hours', t.comp_hours, 'comp_note', c -> 'comp_note');
end $$;

create or replace function reopen_timesheet(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; t timesheets; h numeric;
begin
  select * into t from timesheets where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such timesheet.'); end if;
  a := authorize('people.timesheet.reopen', 'human_resources', null, array[t.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if t.status <> 'Approved' then return refuse('people.timesheet.reopen', 'Only an approved week is reopened.', p_id::text); end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('people.timesheet.reopen', 'Say why.', p_id::text); end if;
  update timesheets set status = 'Open', decided_by = current_person_id(), decided_at = now(), decision_note = trim(p_reason) where id = p_id;
  -- comp time it earned comes back out of the bank until the week is approved again
  select sum(hours) into h from comp_ledger where timesheet = p_id;
  if coalesce(h, 0) <> 0 then
    insert into comp_ledger (person, entry_date, kind, hours, timesheet, note, entered_by) values (t.person, _hr_local_today(), 'Reversed', -h, p_id, 'Week reopened: ' || trim(p_reason), current_person_id());
  end if;
  perform _publish('people.timesheet.reopened', jsonb_build_object('timesheet', p_id, 'person', t.person,
    'employee_id', (select employee_id from people where id = t.person), 'week_start', t.week_start,
    'regular_hours', t.regular_hours, 'overtime_hours', t.overtime_paid, 'comp_hours', t.comp_hours), null);
  return a;
end $$;

-- What the week adds up to, in the words the employee reads
create or replace function timesheet_explainer(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t timesheets; lines text[] := '{}'; d jsonb; me uuid := current_person_id(); pay boolean; ot_as text; c jsonb; many boolean; money_ numeric := 0; x numeric;
begin
  select * into t from timesheets where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such timesheet.'); end if;
  if not hr_can_see(t.person) then return jsonb_build_object('allowed', false, 'reason', 'Only the employee, their supervisor and HR can see this.'); end if;
  pay := hr_pay_visible(t.person);
  c := _hr_time_calc(t.person, t.week_start);
  many := exists (select 1 from jsonb_array_elements(t.lines) l where (l ->> 'premium')::boolean);
  lines := lines || format('Workweek %s to %s.', to_char(t.week_start, 'FMDy FMMon FMDD'), to_char(t.week_start + 6, 'FMDy FMMon FMDD, YYYY'));
  for d in select * from jsonb_array_elements(t.days) loop
    lines := lines || format('%s: %s hours.', to_char((d ->> 'day')::date, 'FMDay FMMon FMDD'), trim_scale((d ->> 'hours')::numeric));
  end loop;
  lines := lines || format('%s hours worked in all.', trim_scale(t.regular_hours + t.overtime_hours));
  if jsonb_array_length(c -> 'jobs') > 1 then
    for d in select * from jsonb_array_elements(c -> 'jobs') loop lines := lines || format('%s: %s hours.', d ->> 'title', trim_scale((d ->> 'hours')::numeric)); end loop;
  end if;
  if t.overtime_hours > 0 then
    if t.comp_hours > 0 then
      lines := lines || format('The first 40 hours are regular time. %s are overtime, given as %s hours of comp time (1.5 for each, 29 U.S.C. 207(o)).',
        case when t.overtime_paid > 0 then format('Of the other %s, %s', trim_scale(t.overtime_hours), trim_scale(t.overtime_hours - t.overtime_paid)) else 'The other ' || trim_scale(t.overtime_hours) end, trim_scale(t.comp_hours));
    end if;
    if t.overtime_paid > 0 then
      lines := lines || case when many
        then format('Every hour is paid at its own rate. %s overtime hours add half the week''s average rate%s (29 CFR 778.115).', trim_scale(t.overtime_paid),
               case when pay and t.regular_rate is not null then format(': half of %s = %s an hour', to_char(t.regular_rate, 'FM$990.0099'), to_char(round(t.regular_rate / 2, 4), 'FM$990.0099')) else '' end)
        else format('The first 40 hours are regular time. The other %s are overtime, paid at 1.5 times the regular rate%s (29 U.S.C. 207(a)).',
               trim_scale(t.overtime_paid), case when pay and t.regular_rate is not null then format(': 1.5 × %s = %s an hour', to_char(t.regular_rate, 'FM$990.00'), to_char(round(t.regular_rate * 1.5, 2), 'FM$990.00')) else '' end) end;
    end if;
    if t.status <> 'Approved' and c ->> 'comp_note' is not null then lines := lines || (c ->> 'comp_note'); end if;
  else
    lines := lines || 'No overtime: overtime starts after 40 hours worked in the workweek.'::text;
  end if;
  if t.leave_days > 0 then
    lines := lines || format('%s day%s of leave this week are paid from leave, not counted as hours worked.', trim_scale(t.leave_days), case when t.leave_days = 1 then '' else 's' end);
  end if;
  for d in select * from jsonb_array_elements(t.flags) loop lines := lines || ('To look at: ' || (d ->> 'text')); end loop;
  for d in select * from jsonb_array_elements(t.exceptions) loop
    lines := lines || ('To fix: ' || (d #>> '{}'));
  end loop;
  lines := lines || format('Status: %s.%s', lower(t.status), case when t.decision_note is not null then ' Note: ' || t.decision_note else '' end);
  return jsonb_build_object('allowed', true, 'lines', to_jsonb(lines),
    'timesheet', to_jsonb(t) - 'org_id' - case when pay then '' else 'lines' end - case when pay then '' else 'regular_rate' end);
end $$;

-- ===========================================================================
-- 9. Leave: comp time is charged to its own bank, and hourly staff are paid for paid leave
-- ===========================================================================
-- Hourly staff are paid only for the hours payroll is told about, and nothing told payroll about their paid leave. Each
-- approved absence now sends its paid days, one line for each workweek, at the person's rate and hours a day.
create or replace function _hr_pay_leave(p_absence uuid) returns int
language plpgsql security definer set search_path = public as $$
declare a absences; w record; n int := 0; t leave_types; hpd numeric; paid_left numeric; cal uuid;
begin
  select * into a from absences where id = p_absence;
  if not coalesce((select pay_type = 'Hourly' from hr_employees where person = a.person), false) then return 0; end if;
  select * into t from leave_types where id = a.leave_type;
  paid_left := a.workdays - a.unpaid_days;
  if paid_left <= 0 then return 0; end if;
  cal := _hr_person_calendar(a.person, a.starts);
  for w in select _hr_week_start(d.day) as wk, max(d.day) as last_day, count(*) as days from calendar_workdays d
            where d.calendar = cal and d.day between a.starts and a.ends group by 1 order by 1 loop
    exit when paid_left <= 0;
    hpd := _hr_hours_per_day(a.person, w.last_day);
    perform _hr_extra_pay(format('leave:%s:%s', p_absence, w.wk), 'LEAVE', a.person, format('Paid leave (%s)', t.name), w.last_day,
      round(least(w.days, paid_left) * hpd, 2), _hr_regular_rate(a.person, w.last_day), round(round(least(w.days, paid_left) * hpd, 2) * _hr_regular_rate(a.person, w.last_day), 2),
      _hr_main_splits(a.person, w.last_day));
    paid_left := paid_left - least(w.days, paid_left); n := n + 1;
  end loop;
  return n;
end $$;

create or replace function _comp_use(p_absence uuid) returns void
language plpgsql security definer set search_path = public as $$
declare a absences; d numeric;
begin
  select * into a from absences where id = p_absence;
  d := (a.charged ->> 'COMP')::numeric;
  if coalesce(d, 0) > 0 then
    insert into comp_ledger (person, entry_date, kind, hours, absence, note, entered_by)
      values (a.person, a.starts, 'Used', -round(d * _hr_hours_per_day(a.person, a.starts), 2), p_absence, format('%s days off', trim_scale(d)), current_person_id());
  end if;
end $$;

-- Both follow the absence itself, so every way of approving or withdrawing one is covered.
create or replace function _absence_pay() returns trigger language plpgsql security definer set search_path = public as $$
declare h numeric; w text;
begin
  if current_setting('k12.cloning', true) = 'on' then return null; end if;
  if new.status = 'Approved' and old.status is distinct from 'Approved' then
    perform _comp_use(new.id);
    perform _hr_pay_leave(new.id);
  elsif old.status = 'Approved' and new.status <> 'Approved' then
    select sum(hours) into h from comp_ledger where absence = new.id;
    if coalesce(h, 0) <> 0 then
      insert into comp_ledger (person, entry_date, kind, hours, absence, note, entered_by) values (new.person, _hr_local_today(), 'Reversed', -h, new.id, 'Leave ' || lower(new.status), current_person_id());
    end if;
    for w in select e.payload ->> 'source' from events e where e.name = 'people.extra_pay.approved' and e.payload ->> 'source' like 'leave:' || new.id || ':%' loop
      perform _hr_extra_pay_undo(w, new.person, 'The leave was ' || lower(new.status) || '.');
    end loop;
  end if;
  return null;
end $$;
create trigger absence_pay after update of status on absences for each row execute function _absence_pay();

-- approve_absence writes the balances it charges to leave_ledger; comp time has its own ledger, in hours.
do $$
declare def text; old_ text := 'for k in select jsonb_object_keys(plan -> ''charged'') loop';
begin
  select replace(pg_get_functiondef('approve_absence(uuid, text)'::regprocedure), E'\r', '') into def;
  if position(old_ in def) = 0 then raise exception 'time: approve_absence changed; update this migration'; end if;
  execute replace(def, old_, old_ || E'\n    continue when k = ''COMP'';   -- kept in comp_ledger, in hours (0320)');
end $$;

-- Comp time shows among a person's leave only when they are paid by the hour or otherwise earn overtime.
do $$
declare def text; old_ text := 'from leave_types t where t.balance and t.active)';
begin
  select replace(pg_get_functiondef('my_leave(uuid)'::regprocedure), E'\r', '') into def;
  if position(old_ in def) = 0 then raise exception 'time: my_leave changed; update this migration'; end if;
  execute replace(def, old_, 'from leave_types t where t.balance and t.active and (t.id <> ''COMP'' or _hr_time_employee(who) is null))');
end $$;

-- ===========================================================================
-- 10. The sweep: a word before someone passes 40 hours, and one notice for a week's approvals
-- ===========================================================================
-- Each week waiting on a supervisor is in their own work list now (0323), so the weekly reminder is a notice and no
-- longer a second to-do that stayed open after the weeks were approved.
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('people.time_near_overtime', 'people', 'Someone is close to 40 hours', false, '{inapp}', '{name} has worked {hours} hours this week',
   'Overtime starts after 40 hours. Decide whether the work can wait or the overtime is needed. Any hours they work are paid either way.', '#/campus/my-team'),
  ('people.timesheets_waiting', 'people', 'Timesheets waiting for your approval', false, '{inapp,email}', 'Timesheets to approve for the week of {week}: {count}',
   'Payroll pays from approved weeks. They are in your work list and under My team, due {due}.', '#/campus/my-team')
on conflict (topic) do nothing;

create or replace function _hr_time_notice(p_key text, p_person uuid, p_topic text, p_data jsonb, p_event text, p_payload jsonb) returns boolean
language plpgsql security definer set search_path = public as $$
declare ev bigint;
begin
  if p_person is null or exists (select 1 from time_alerts where key = p_key) then return false; end if;
  ev := _publish(p_event, p_payload, null);
  insert into time_alerts (key, event) values (p_key, ev);
  perform notify(p_person, p_topic, p_data, ev);
  return true;
end $$;

do $$
declare def text; a text; b text;
begin
  select replace(pg_get_functiondef('hr_time_sweep()'::regprocedure), E'\r', '') into def;
  a := $x$    if _hr_time_task(format('approve:%s:%s', r.sup, r.week_start),
        format('Approve %s timesheet%s for the week of %s', r.n, case when r.n = 1 then '' else 's' end, to_char(r.week_start, 'FMMon FMDD')),
        format('Waiting for you: %s. Open Human Resources › Time to approve or send back. Payroll pays from approved weeks.', replace(r.names, ' (synthetic)', '')),
        r.week_start + 7 + due_days, array[r.sup], 'people.timesheet.approval_due',
        jsonb_build_object('supervisor', r.sup, 'week_start', r.week_start, 'timesheets', r.n)) then n_sup := n_sup + 1; end if;$x$;
  if position(a in def) = 0 then raise exception 'time: hr_time_sweep changed; update this migration'; end if;
  def := replace(def, a, $x$    if _hr_time_notice(format('approve:%s:%s', r.sup, r.week_start), r.sup, 'people.timesheets_waiting',
        jsonb_build_object('week', to_char(r.week_start, 'FMMon FMDD'), 'count', r.n, 'due', to_char(r.week_start + 7 + due_days, 'FMMon FMDD')),
        'people.timesheet.approval_due', jsonb_build_object('supervisor', r.sup, 'week_start', r.week_start, 'timesheets', r.n)) then n_sup := n_sup + 1; end if;$x$);
  a := '  -- One task per supervisor per week for the timesheets waiting on them';
  if position(a in def) = 0 then raise exception 'time: hr_time_sweep changed; update this migration'; end if;
  execute replace(def, a, $x$  -- Someone close to 40 hours this week, while there is still time to choose
  for r in select t.person, t.week_start, t.regular_hours + t.overtime_hours as h, p.full_name from timesheets t join people p on p.id = t.person
      where t.week_start = this_week and t.regular_hours + t.overtime_hours >= hr_setting_int('hr_time_warn_hours', 36) and t.regular_hours + t.overtime_hours < 40 loop
    sup := coalesce(hr_supervisor(r.person), hr_head);
    perform _hr_time_notice(format('near40:%s:%s', r.person, r.week_start), sup, 'people.time_near_overtime',
      jsonb_build_object('name', replace(r.full_name, ' (synthetic)', ''), 'hours', trim_scale(r.h)),
      'people.time.near_overtime', jsonb_build_object('person', r.person, 'week_start', r.week_start, 'hours', r.h));
  end loop;
  -- One notice per supervisor per week for the timesheets waiting on them$x$);
end $$;

-- ===========================================================================
-- 11. Access
-- ===========================================================================
do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('_hr_rate_on', '_hr_regular_rate', '_hr_hours_per_day', '_hr_split_problem', '_hr_main_splits', '_comp_balance',
              '_hr_overtime_is_comp', '_comp_split', '_hr_ensure_leave_types', '_comp_leave_type', '_comp_payout_rate', '_comp_draft_payout', '_comp_on_separation',
              '_hr_extra_pay', '_hr_split_ids', '_hr_extra_pay_undo', '_hr_round_at', '_hr_punch_weeks', '_hr_time_calc', '_hr_week_lines', '_hr_line_parts', '_hr_week_flags',
              '_hr_timesheet_sync', '_hr_sync_weeks', '_time_jobs_today', '_time_place_check', '_hr_punch', '_kiosk_who', '_kiosk_clock', '_job_hours_waiting',
              '_hr_pay_leave', '_comp_use', '_absence_pay', '_hr_time_notice') loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
  foreach f in array array['save_comp_agreement(uuid, date, numeric, text, text)', 'end_comp_agreement(uuid, date)', 'correct_comp_time(uuid, numeric, text)',
      'cash_out_comp(uuid, numeric)', 'decide_comp_payout(uuid, boolean)', 'punch(text, uuid, numeric, numeric, numeric, boolean, text)',
      'kiosk_punch(uuid, text, text, text, text, text, text)', 'kiosk_sync(uuid, text, timestamptz, jsonb)', 'make_time_badge(uuid)', 'stop_time_badge(uuid)',
      'import_time_punch(text, date, time, text, text, text)', 'correct_punch(uuid, timestamptz, text, text, uuid)', 'void_punch(uuid, text)',
      'confirm_job_hours(uuid, uuid)', 'approve_timesheet(uuid, text)', 'reopen_timesheet(uuid, text)', 'timesheet_explainer(uuid)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

select _hand_functions_to_app();
