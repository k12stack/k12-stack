-- 0020 Human Resource Stack, phase 3: timekeeping.
--
-- Hourly and other nonexempt staff clock in and out at a kiosk (a shared device at a campus) or, if the district allows
-- it, from My HR. Each week becomes a timesheet. The supervisor approves it; HR approves when there is no supervisor.
-- An approved timesheet goes to payroll in the CFO's stack as people.timesheet.approved with regular and overtime
-- hours. HR never pays; payroll never changes hours.
--
-- The rules
-- * Overtime is hours worked over 40 in the district's fixed workweek, at 1.5 times the regular rate (29 U.S.C. 207(a)).
--   A public employer may give compensatory time instead, 1.5 hours for each overtime hour (29 U.S.C. 207(o)); the
--   district picks one (hr_time_overtime_as). Leave and holidays aren't hours worked, so they don't count toward 40.
-- * The workweek is a fixed, recurring seven days (29 CFR 778.105); the district sets the day it starts.
-- * Punches can be rounded to the nearest 5, 6, 10 or 15 minutes, which is neutral over time (29 CFR 785.48(b)).
--   The default is no rounding.
-- * Exempt staff don't clock in.
-- * A kiosk is registered by HR and holds a secret key. An employee punches with their employee id and a PIN that only
--   they set; five wrong PINs lock the PIN for 15 minutes. PINs and keys are stored only as salted hashes.
-- * No one corrects or approves their own time. A correction needs a reason and is kept beside the original punch.
-- * Every Monday-morning sweep (hourly, it acts once per week) gives each supervisor one task listing the timesheets
--   waiting for them; if they're still waiting after hr_time_approval_days, HR gets a task. A clock-in with no
--   clock-out after 16 hours gives the employee and supervisor a task.
--
-- Also here: sandbox copies move the demo district's dates by whole weeks, so workdays, workweeks and pay dates keep
-- their weekdays (a Monday stays a Monday).

-- ===========================================================================
-- 1. Tables
-- ===========================================================================
create table time_clocks (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  campus text,                           -- location key
  key_salt text not null,
  key_hash text not null,
  active boolean not null default true,
  last_seen timestamptz,
  created_by uuid references people(id) deferrable,
  created_at timestamptz not null default now()
);
select _org_table('time_clocks');

create table time_pins (
  person uuid primary key references people(id) on delete cascade deferrable,
  pin_salt text not null,
  pin_hash text not null,
  failed int not null default 0,
  locked_until timestamptz,
  set_by uuid references people(id) deferrable,
  set_at timestamptz not null default now()
);
select _org_table('time_pins');

create table time_punches (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  punched_at timestamptz not null,
  kind text not null check (kind in ('In', 'Out')),
  source text not null check (source in ('Kiosk', 'Web', 'Correction')),
  clock uuid references time_clocks(id) on delete set null deferrable,
  note text,
  entered_by uuid references people(id) deferrable,
  entered_at timestamptz not null default now(),
  voided_at timestamptz,
  voided_by uuid references people(id) deferrable,
  void_reason text
);
select _org_table('time_punches');
create index time_punches_person on time_punches (person, punched_at);

create table timesheets (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  week_start date not null,
  status text not null default 'Open' check (status in ('Open', 'Submitted', 'Approved', 'Returned')),
  minutes_worked numeric(8,1) not null default 0,
  regular_hours numeric(6,2) not null default 0,
  overtime_hours numeric(6,2) not null default 0,
  comp_hours numeric(6,2) not null default 0,
  leave_days numeric(4,1) not null default 0,
  days jsonb not null default '[]',
  exceptions jsonb not null default '[]',
  submitted_at timestamptz,
  decided_by uuid references people(id) deferrable,
  decided_at timestamptz,
  decision_note text,
  updated_at timestamptz not null default now()
);
select _org_table('timesheets');
alter table timesheets add constraint timesheets_one_week unique (org_id, person, week_start);

-- One reminder per supervisor per week (and per missing punch), so the sweep never nags twice
create table time_alerts (
  key text not null,
  task uuid,
  event bigint,
  created_at timestamptz not null default now()
);
select _org_table('time_alerts');
alter table time_alerts add primary key (org_id, key);

-- ===========================================================================
-- 2. Who reads what
-- ===========================================================================
create policy hr_read on time_clocks for select to authenticated using ((select hr_staff()));
create policy hr_read on time_punches for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
create policy hr_read on timesheets for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
create policy hr_read on time_alerts for select to authenticated using ((select hr_staff()));
revoke all on time_pins, time_clocks from anon, authenticated;   -- keys and PINs never leave the server
grant select (id, name, campus, active, last_seen, created_at, org_id) on time_clocks to authenticated;
grant select on time_punches, timesheets, time_alerts to authenticated;
-- time_pins: no one reads it but the server functions

insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, s.key, s.value::jsonb, s.basis, 'Human Resources', s.label, s.vt, 'department:human_resources', s.mn, s.mx
from organizations o cross join (values
  ('hr_time_zone', '"America/Chicago"', 'text', 'The district''s time zone; workweeks and days are counted in it.', 'Time zone for time clocks', null::numeric, null::numeric),
  ('hr_time_week_start', '0', 'number', 'A fixed, recurring workweek (29 CFR 778.105). 0 = Sunday, 1 = Monday ... 6 = Saturday.', 'Workweek starts on (0 = Sunday)', 0, 6),
  ('hr_time_round_minutes', '0', 'number', 'Round punches to the nearest 5, 6, 10 or 15 minutes, or 0 for none (29 CFR 785.48(b)).', 'Round punches to (minutes)', 0, 15),
  ('hr_time_overtime_as', '"Pay"', 'text', 'Overtime is paid at 1.5 times the regular rate (29 U.S.C. 207(a)) or given as comp time at 1.5 hours per hour (29 U.S.C. 207(o)). Pay or Comp time.', 'Overtime is', null, null),
  ('hr_time_web_punch', 'true', 'boolean', 'District practice: let nonexempt staff clock in from My HR as well as a kiosk.', 'Clock in from My HR', null, null),
  ('hr_time_approval_days', '2', 'number', 'District practice: days after the week ends before HR is told a timesheet is still waiting.', 'Days to approve before HR is told', 1, 14)
) as s(key, value, vt, basis, label, mn, mx)
on conflict do nothing;

insert into authority_rules (org_id, action, role_min, note)
select o.id, r.action, r.role_min, r.note
from organizations o cross join (values
  ('people.time.clocks', 'Manager', 'Register and retire time clocks'),
  ('people.time.correct', 'Specialist', 'HR corrects punches; a supervisor corrects their own team''s'),
  ('people.time.pin', 'Specialist', 'Reset an employee''s time clock PIN'),
  ('people.timesheet.approve', 'Manager', 'HR approves any timesheet; a supervisor approves their own team''s'),
  ('people.timesheet.reopen', 'Manager', 'Reopen an approved week to correct it')
) as r(action, role_min, note)
where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.action);

-- ===========================================================================
-- 3. Counting hours
-- ===========================================================================
create or replace function _hr_tz() returns text language sql stable set search_path = public as $$
  select coalesce((select value #>> '{}' from settings where key = 'hr_time_zone'), 'America/Chicago')
$$;

create or replace function _hr_local_today() returns date language sql stable set search_path = public as $$
  select (now() at time zone _hr_tz())::date
$$;

-- The first day of the workweek that holds a date
create or replace function _hr_week_start(p_day date) returns date language sql stable set search_path = public as $$
  select p_day - ((extract(dow from p_day)::int - hr_setting_int('hr_time_week_start', 0) + 7) % 7)
$$;

create or replace function _hr_round_time(p_t timestamp, p_minutes int) returns timestamp language sql immutable as $$
  select case when coalesce(p_minutes, 0) <= 0 then p_t
    else to_timestamp(round(extract(epoch from p_t) / (p_minutes * 60)) * (p_minutes * 60)) at time zone 'UTC' end
$$;

-- An employee's hours for one workweek, in plain numbers
create or replace function _hr_time_calc(p_person uuid, p_week date) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  tz text := _hr_tz(); rnd int := hr_setting_int('hr_time_round_minutes', 0);
  now_local timestamp := now() at time zone _hr_tz();
  p record; t timestamp; open_at timestamp; m numeric; mins numeric := 0; per_day jsonb := '{}'; ex text[] := '{}';
  hrs numeric; ot numeric; on_clock boolean := false; leave numeric; n int := 0;
begin
  for p in select kind, (punched_at at time zone tz) as at from time_punches
      where person = p_person and voided_at is null
        and punched_at >= (p_week::timestamp at time zone tz) and punched_at < ((p_week + 7)::timestamp at time zone tz)
      order by punched_at loop
    n := n + 1;
    t := _hr_round_time(p.at, rnd);
    if p.kind = 'In' then
      if open_at is not null then
        ex := ex || format('Clock-in on %s at %s has no clock-out.', to_char(open_at, 'FMDy FMMon FMDD'), to_char(open_at, 'FMHH12:MI AM'));
      end if;
      open_at := t;
    elsif open_at is null then
      ex := ex || format('Clock-out on %s at %s has no clock-in.', to_char(t, 'FMDy FMMon FMDD'), to_char(t, 'FMHH12:MI AM'));
    else
      m := extract(epoch from t - open_at) / 60;
      if m > 16 * 60 then
        ex := ex || format('The shift starting %s at %s is longer than 16 hours.', to_char(open_at, 'FMDy FMMon FMDD'), to_char(open_at, 'FMHH12:MI AM'));
      end if;
      mins := mins + m;
      per_day := jsonb_set(per_day, array[open_at::date::text], to_jsonb(coalesce((per_day ->> open_at::date::text)::numeric, 0) + m));
      open_at := null;
    end if;
  end loop;
  if open_at is not null then
    if open_at > now_local - interval '16 hours' then on_clock := true;
    else ex := ex || format('Clock-in on %s at %s has no clock-out.', to_char(open_at, 'FMDy FMMon FMDD'), to_char(open_at, 'FMHH12:MI AM'));
    end if;
  end if;
  hrs := round(mins / 60, 2);
  ot := greatest(hrs - 40, 0);
  select count(*) into leave from generate_series(p_week, p_week + 6, interval '1 day') g(d)
  where extract(isodow from g.d) < 6 and exists (select 1 from absences a where a.person = p_person and a.status = 'Approved' and g.d::date between a.starts and a.ends);
  return jsonb_build_object('week_start', p_week, 'week_end', p_week + 6, 'minutes', round(mins, 1), 'hours', hrs,
    'regular_hours', hrs - ot, 'overtime_hours', ot,
    'comp_hours', case when coalesce((select value #>> '{}' from settings where key = 'hr_time_overtime_as'), 'Pay') = 'Comp time' then round(ot * 1.5, 2) else 0 end,
    'days', (select coalesce(jsonb_agg(jsonb_build_object('day', k, 'hours', round(v::numeric / 60, 2)) order by k), '[]') from jsonb_each_text(per_day) e(k, v)),
    'exceptions', to_jsonb(ex), 'on_clock', on_clock, 'leave_days', leave, 'punches', n,
    'ended', p_week + 7 <= now_local::date);
end $$;

-- Keep the stored timesheet in step with the punches (an approved week stays as approved)
create or replace function _hr_timesheet_sync(p_person uuid, p_week date) returns timesheets
language plpgsql security definer set search_path = public as $$
declare c jsonb := _hr_time_calc(p_person, p_week); t timesheets;
begin
  insert into timesheets (person, week_start) values (p_person, p_week) on conflict (org_id, person, week_start) do nothing;
  update timesheets set minutes_worked = (c ->> 'minutes')::numeric, regular_hours = (c ->> 'regular_hours')::numeric,
    overtime_hours = (c ->> 'overtime_hours')::numeric, comp_hours = (c ->> 'comp_hours')::numeric, leave_days = (c ->> 'leave_days')::numeric,
    days = c -> 'days', exceptions = c -> 'exceptions', updated_at = now()
  where person = p_person and week_start = p_week and status <> 'Approved';
  select * into t from timesheets where person = p_person and week_start = p_week;
  return t;
end $$;

-- The regular rate payroll uses: the hourly rate, or the daily rate ÷ hours a day for a salaried nonexempt employee
create or replace function _hr_regular_rate(p_person uuid, p_on date) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce(hourly_rate, round(daily_rate / nullif(hours_per_day, 0), 2)) from pay_rates
  where person = p_person and status = 'Approved' and effective <= p_on order by effective desc limit 1
$$;

create or replace function _hr_time_employee(p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when e.person is null then 'Only employees in Human Resources clock in.'
    when e.status = 'Terminated' then 'This employee has separated.'
    when e.flsa = 'Exempt' then 'Exempt staff don''t clock in; their time isn''t tracked by the hour.' end
  from (select p_person as person) x left join hr_employees e on e.person = x.person
$$;

-- Supervisor (through positions) or HR (with the given action). Never your own.
create or replace function _hr_time_may(p_person uuid, p_action text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if me = p_person then return refuse(p_action, 'No one corrects or approves their own time.', p_person::text); end if;
  if hr_supervisor(p_person) = me then
    perform write_audit(p_action, 'Allowed', 'supervisor');
    return jsonb_build_object('allowed', true);
  end if;
  return authorize(p_action, 'human_resources', null, array[p_person]);
end $$;

-- ===========================================================================
-- 4. Clocks, PINs and punches
-- ===========================================================================
create or replace function _hr_hash(p_salt text, p_secret text) returns text language sql immutable as $$
  select encode(sha256(convert_to(p_salt || ':' || p_secret, 'UTF8')), 'hex')
$$;

create or replace function register_time_clock(p_name text, p_campus_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; k text := substr(encode(sha256(convert_to(gen_random_uuid()::text || clock_timestamp()::text, 'UTF8')), 'hex'), 1, 24);
  s text := gen_random_uuid()::text; cid uuid;
begin
  a := authorize('people.time.clocks', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' then return refuse('people.time.clocks', 'Name the clock (where it hangs).', null); end if;
  if p_campus_key is not null and not exists (select 1 from records where kind = 'location' and key = p_campus_key) then
    return refuse('people.time.clocks', 'No such campus.', p_campus_key);
  end if;
  insert into time_clocks (name, campus, key_salt, key_hash, created_by) values (trim(p_name), p_campus_key, s, _hr_hash(s, k), current_person_id())
  returning id into cid;
  return jsonb_build_object('allowed', true, 'id', cid, 'key', k,
    'note', 'Enter this key on the kiosk once. It is shown only now; register the clock again if it is lost.');
end $$;

create or replace function retire_time_clock(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.time.clocks', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  update time_clocks set active = false where id = p_id;
  return a;
end $$;

-- Set your own PIN; HR (Specialist+) can set one for someone who forgot theirs
create or replace function set_time_pin(p_pin text, p_person uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); who uuid := coalesce(p_person, current_person_id()); a jsonb; s text := gen_random_uuid()::text;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if who <> me then
    a := authorize('people.time.pin', 'human_resources', null, array[who]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if p_pin is null or p_pin !~ '^\d{4,8}$' then return refuse('people.time.pin', 'A PIN is 4 to 8 digits.', null); end if;
  if p_pin ~ '^(\d)\1+$' or position(p_pin in '0123456789') > 0 or position(p_pin in '9876543210') > 0 then
    return refuse('people.time.pin', 'Pick a PIN that isn''t a repeated digit or a run like 1234.', null);
  end if;
  insert into time_pins (person, pin_salt, pin_hash, set_by) values (who, s, _hr_hash(s, p_pin), me)
  on conflict (person) do update set pin_salt = excluded.pin_salt, pin_hash = excluded.pin_hash, failed = 0, locked_until = null,
    set_by = excluded.set_by, set_at = now();
  perform write_audit('people.time.pin', 'Allowed', who::text);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function _hr_punch(p_person uuid, p_source text, p_clock uuid, p_kind text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare last time_punches; k text := p_kind; pid uuid; wk date; c jsonb;
begin
  select * into last from time_punches where person = p_person and voided_at is null order by punched_at desc limit 1;
  if k is null then
    k := case when last.kind = 'In' and last.punched_at > now() - interval '16 hours' then 'Out' else 'In' end;
  end if;
  if last.punched_at > now() - interval '1 minute' and last.kind = k then
    return jsonb_build_object('allowed', false, 'reason', 'You just clocked ' || lower(k) || '.');
  end if;
  insert into time_punches (person, punched_at, kind, source, clock, entered_by)
  values (p_person, now(), k, p_source, p_clock, coalesce(current_person_id(), p_person)) returning id into pid;
  wk := _hr_week_start(_hr_local_today());
  perform _hr_timesheet_sync(p_person, wk);
  c := _hr_time_calc(p_person, wk);
  return jsonb_build_object('allowed', true, 'id', pid, 'kind', k, 'at', now(), 'week_hours', c -> 'hours',
    'message', format('Clocked %s at %s. %s hours so far this week.', lower(k), to_char(now() at time zone _hr_tz(), 'FMHH12:MI AM'), trim_scale((c ->> 'hours')::numeric)));
end $$;

-- The kiosk: the clock's key, then the employee's id and PIN. Answers never say which part was wrong.
create or replace function kiosk_punch(p_clock uuid, p_key text, p_employee_id text, p_pin text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare c time_clocks; who uuid; pin time_pins; why text; r jsonb; nope constant text := 'Employee ID or PIN not recognized.';
begin
  if current_org() is null then return jsonb_build_object('allowed', false, 'reason', 'This kiosk isn''t signed in to a district.'); end if;
  select * into c from time_clocks where id = p_clock and active;
  if not found or c.key_hash <> _hr_hash(c.key_salt, coalesce(p_key, '')) then
    perform write_audit('people.time.punch', 'Denied', 'clock key');
    return jsonb_build_object('allowed', false, 'reason', 'This clock isn''t registered. Ask HR to set it up again.');
  end if;
  update time_clocks set last_seen = now() where id = c.id;
  select id into who from people where employee_id = trim(p_employee_id) and active;
  select * into pin from time_pins where person = who;
  if who is null or pin.person is null then
    perform write_audit('people.time.punch', 'Denied', 'unknown employee or no PIN');
    return jsonb_build_object('allowed', false, 'reason', nope);
  end if;
  if pin.locked_until > now() then
    return jsonb_build_object('allowed', false, 'reason', 'Too many tries. Wait 15 minutes or ask HR to reset your PIN.');
  end if;
  if pin.pin_hash <> _hr_hash(pin.pin_salt, coalesce(p_pin, '')) then
    update time_pins set failed = failed + 1, locked_until = case when failed + 1 >= 5 then now() + interval '15 minutes' end where person = who;
    perform write_audit('people.time.punch', 'Denied', 'wrong PIN');
    return jsonb_build_object('allowed', false, 'reason', nope);
  end if;
  update time_pins set failed = 0, locked_until = null where person = who;
  why := _hr_time_employee(who);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  r := _hr_punch(who, 'Kiosk', c.id);
  perform write_audit('people.time.punch', case when (r ->> 'allowed')::boolean then 'Allowed' else 'Denied' end, 'kiosk');
  return r || jsonb_build_object('name', split_part(replace((select full_name from people where id = who), ' (synthetic)', ''), ' ', 1));
end $$;

-- Clock in or out from My HR, when the district allows it
create or replace function punch(p_kind text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); why text;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if coalesce((select (value #>> '{}')::boolean from settings where key = 'hr_time_web_punch'), true) is not true then
    return refuse('people.time.punch', 'Clock in at a kiosk; the district doesn''t allow clocking in from My HR.', null);
  end if;
  if p_kind is not null and p_kind not in ('In', 'Out') then return refuse('people.time.punch', 'In or Out.', p_kind); end if;
  why := _hr_time_employee(me);
  if why is not null then return refuse('people.time.punch', why, null); end if;
  perform write_audit('people.time.punch', 'Allowed', 'web');
  return _hr_punch(me, 'Web', null, p_kind);
end $$;

-- A missing or wrong punch: add the right one (with a reason) or void the wrong one. Never your own; never an approved week.
create or replace function correct_punch(p_person uuid, p_at timestamptz, p_kind text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; wk date; pid uuid;
begin
  a := _hr_time_may(p_person, 'people.time.correct');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind not in ('In', 'Out') or p_at is null then return refuse('people.time.correct', 'Enter the time and In or Out.', null); end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('people.time.correct', 'Say why the punch is being added.', null); end if;
  if p_at > now() then return refuse('people.time.correct', 'A punch can''t be in the future.', null); end if;
  wk := _hr_week_start((p_at at time zone _hr_tz())::date);
  if exists (select 1 from timesheets where person = p_person and week_start = wk and status = 'Approved') then
    return refuse('people.time.correct', 'That week is approved. HR reopens it first.', wk::text);
  end if;
  insert into time_punches (person, punched_at, kind, source, note, entered_by)
  values (p_person, p_at, p_kind, 'Correction', trim(p_reason), current_person_id()) returning id into pid;
  perform _hr_timesheet_sync(p_person, wk);
  return jsonb_build_object('allowed', true, 'id', pid);
end $$;

create or replace function void_punch(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; x time_punches; wk date;
begin
  select * into x from time_punches where id = p_id and voided_at is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such punch.'); end if;
  a := _hr_time_may(x.person, 'people.time.correct');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('people.time.correct', 'Say why the punch is being removed.', null); end if;
  wk := _hr_week_start((x.punched_at at time zone _hr_tz())::date);
  if exists (select 1 from timesheets where person = x.person and week_start = wk and status = 'Approved') then
    return refuse('people.time.correct', 'That week is approved. HR reopens it first.', wk::text);
  end if;
  update time_punches set voided_at = now(), voided_by = current_person_id(), void_reason = trim(p_reason) where id = p_id;
  perform _hr_timesheet_sync(x.person, wk);
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 5. Timesheets: the employee signs, the supervisor approves, payroll pays
-- ===========================================================================
create or replace function submit_timesheet(p_week date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); wk date; t timesheets;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  wk := _hr_week_start(coalesce(p_week, _hr_local_today() - 7));
  t := _hr_timesheet_sync(me, wk);
  if t.status = 'Approved' then return refuse('people.timesheet.submit', 'This week is already approved.', wk::text); end if;
  update timesheets set status = 'Submitted', submitted_at = now() where id = t.id;
  perform write_audit('people.timesheet.submit', 'Allowed', wk::text);
  return jsonb_build_object('allowed', true, 'id', t.id, 'hours', t.regular_hours + t.overtime_hours, 'exceptions', t.exceptions);
end $$;

create or replace function approve_timesheet(p_id uuid, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; t timesheets; rate numeric; ev bigint; ot_as text;
begin
  select * into t from timesheets where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such timesheet.'); end if;
  a := _hr_time_may(t.person, 'people.timesheet.approve');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if t.status = 'Approved' then return refuse('people.timesheet.approve', 'This week is already approved.', p_id::text); end if;
  if t.week_start + 7 > _hr_local_today() then return refuse('people.timesheet.approve', 'Approve a week after it ends.', p_id::text); end if;
  t := _hr_timesheet_sync(t.person, t.week_start);
  if jsonb_array_length(t.exceptions) > 0 then
    return refuse('people.timesheet.approve', 'Fix the punches first: ' || (t.exceptions ->> 0), p_id::text);
  end if;
  rate := _hr_regular_rate(t.person, t.week_start + 6);
  ot_as := coalesce((select value #>> '{}' from settings where key = 'hr_time_overtime_as'), 'Pay');
  update timesheets set status = 'Approved', decided_by = current_person_id(), decided_at = now(), decision_note = p_note where id = p_id;
  ev := _publish('people.timesheet.approved', jsonb_build_object('timesheet', p_id, 'person', t.person,
    'employee_id', (select employee_id from people where id = t.person), 'week_start', t.week_start, 'week_end', t.week_start + 6,
    'regular_hours', t.regular_hours, 'overtime_hours', case when ot_as = 'Pay' then t.overtime_hours else 0 end,
    'comp_hours', t.comp_hours, 'regular_rate', rate, 'overtime_rate', round(rate * 1.5, 4)), null);
  return jsonb_build_object('allowed', true, 'event', ev, 'regular_hours', t.regular_hours, 'overtime_hours', t.overtime_hours, 'comp_hours', t.comp_hours);
end $$;

create or replace function return_timesheet(p_id uuid, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; t timesheets;
begin
  select * into t from timesheets where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such timesheet.'); end if;
  a := _hr_time_may(t.person, 'people.timesheet.approve');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if t.status = 'Approved' then return refuse('people.timesheet.approve', 'This week is already approved; HR reopens it.', p_id::text); end if;
  if coalesce(trim(p_note), '') = '' then return refuse('people.timesheet.approve', 'Say what needs to change.', p_id::text); end if;
  update timesheets set status = 'Returned', decided_by = current_person_id(), decided_at = now(), decision_note = trim(p_note) where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

create or replace function reopen_timesheet(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; t timesheets;
begin
  select * into t from timesheets where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such timesheet.'); end if;
  a := authorize('people.timesheet.reopen', 'human_resources', null, array[t.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if t.status <> 'Approved' then return refuse('people.timesheet.reopen', 'Only an approved week is reopened.', p_id::text); end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('people.timesheet.reopen', 'Say why.', p_id::text); end if;
  update timesheets set status = 'Open', decided_by = current_person_id(), decided_at = now(), decision_note = trim(p_reason) where id = p_id;
  perform _publish('people.timesheet.reopened', jsonb_build_object('timesheet', p_id, 'person', t.person,
    'employee_id', (select employee_id from people where id = t.person), 'week_start', t.week_start,
    'regular_hours', t.regular_hours, 'overtime_hours', t.overtime_hours, 'comp_hours', t.comp_hours), null);
  return a;
end $$;

-- What the week adds up to, in the words the employee reads
create or replace function timesheet_explainer(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t timesheets; lines text[] := '{}'; d jsonb; rate numeric; me uuid := current_person_id(); pay boolean; ot_as text;
begin
  select * into t from timesheets where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such timesheet.'); end if;
  if not hr_can_see(t.person) then return jsonb_build_object('allowed', false, 'reason', 'Only the employee, their supervisor and HR can see this.'); end if;
  pay := hr_pay_visible(t.person);
  ot_as := coalesce((select value #>> '{}' from settings where key = 'hr_time_overtime_as'), 'Pay');
  lines := lines || format('Workweek %s to %s.', to_char(t.week_start, 'FMDy FMMon FMDD'), to_char(t.week_start + 6, 'FMDy FMMon FMDD, YYYY'));
  for d in select * from jsonb_array_elements(t.days) loop
    lines := lines || format('%s: %s hours.', to_char((d ->> 'day')::date, 'FMDay FMMon FMDD'), trim_scale((d ->> 'hours')::numeric));
  end loop;
  lines := lines || format('%s hours worked in all.', trim_scale(t.regular_hours + t.overtime_hours));
  if t.overtime_hours > 0 then
    rate := _hr_regular_rate(t.person, t.week_start + 6);
    lines := lines || case when ot_as = 'Comp time'
      then format('The first 40 hours are regular time. The other %s are overtime, given as %s hours of comp time (1.5 for each, 29 U.S.C. 207(o)).',
        trim_scale(t.overtime_hours), trim_scale(t.comp_hours))
      else format('The first 40 hours are regular time. The other %s are overtime, paid at 1.5 times the regular rate%s (29 U.S.C. 207(a)).',
        trim_scale(t.overtime_hours), case when pay and rate is not null then format(': 1.5 × %s = %s an hour', to_char(rate, 'FM$990.00'), to_char(round(rate * 1.5, 2), 'FM$990.00')) else '' end) end;
  else
    lines := lines || 'No overtime: overtime starts after 40 hours worked in the workweek.'::text;
  end if;
  if t.leave_days > 0 then
    lines := lines || format('%s day%s of leave this week are paid from leave, not counted as hours worked.', trim_scale(t.leave_days), case when t.leave_days = 1 then '' else 's' end);
  end if;
  for d in select * from jsonb_array_elements(t.exceptions) loop
    lines := lines || ('To fix: ' || (d #>> '{}'));
  end loop;
  lines := lines || format('Status: %s.%s', lower(t.status), case when t.decision_note is not null then ' Note: ' || t.decision_note else '' end);
  return jsonb_build_object('allowed', true, 'lines', to_jsonb(lines), 'timesheet', to_jsonb(t) - 'org_id');
end $$;

-- My time: this week so far, recent weeks, whether I'm on the clock
create or replace function my_time() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); wk date; why text;
begin
  if me is null or coalesce(current_level(), 6) = 6 then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.'); end if;
  why := _hr_time_employee(me);
  if why is not null then return jsonb_build_object('allowed', true, 'tracked', false, 'why', why); end if;
  wk := _hr_week_start(_hr_local_today());
  perform _hr_timesheet_sync(me, wk);
  return jsonb_build_object('allowed', true, 'tracked', true,
    'web_punch', coalesce((select (value #>> '{}')::boolean from settings where key = 'hr_time_web_punch'), true),
    'has_pin', exists (select 1 from time_pins where person = me),
    'week', _hr_time_calc(me, wk),
    'punches', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'at', punched_at, 'kind', kind, 'source', source, 'note', note) order by punched_at), '[]')
      from time_punches where person = me and voided_at is null and punched_at >= (wk::timestamp at time zone _hr_tz())),
    'timesheets', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'week_start', week_start, 'status', status, 'hours', regular_hours + overtime_hours,
        'overtime_hours', overtime_hours, 'comp_hours', comp_hours, 'exceptions', exceptions, 'note', decision_note) order by week_start desc), '[]')
      from (select * from timesheets where person = me order by week_start desc limit 8) x));
end $$;

-- ===========================================================================
-- 6. The sweep: weekly approval reminders, escalation, missing clock-outs
-- ===========================================================================
create or replace function _hr_time_task(p_key text, p_title text, p_details text, p_due date, p_people uuid[], p_event text, p_payload jsonb)
returns boolean language plpgsql security definer set search_path = public as $$
declare tid uuid; ev bigint; p uuid;
begin
  if exists (select 1 from time_alerts where key = p_key) then return false; end if;
  ev := _publish(p_event, p_payload, null);
  insert into tasks (kind, title, details, due) values ('other', p_title, p_details, p_due) returning id into tid;
  foreach p in array coalesce((select array_agg(distinct x) from unnest(p_people) x where x is not null), '{}'::uuid[]) loop
    insert into task_assignments (task_id, assignee) values (tid, p);
    perform _publish('core.task.assigned', jsonb_build_object('task', tid, 'assignee', p), ev);
  end loop;
  insert into time_alerts (key, task, event) values (p_key, tid, ev);
  return true;
end $$;

create or replace function hr_time_sweep() returns jsonb
language plpgsql security definer set search_path = public as $$
declare tz text; today date; this_week date; r record; n_sup int := 0; n_hr int := 0; n_miss int := 0; due_days int;
  hr_head uuid; sup uuid;
begin
  if current_org() is null then return jsonb_build_object('skipped', 'no organization'); end if;
  if not exists (select 1 from time_punches limit 1) then return jsonb_build_object('punches', 0); end if;
  tz := _hr_tz(); today := _hr_local_today(); this_week := _hr_week_start(today);
  due_days := hr_setting_int('hr_time_approval_days', 2);
  hr_head := (select head_person from org_units where id = 'human_resources');
  -- Bring every recent week up to date
  for r in select distinct person, _hr_week_start((punched_at at time zone tz)::date) as wk from time_punches
      where voided_at is null and punched_at >= now() - interval '42 days' loop
    perform _hr_timesheet_sync(r.person, r.wk);
  end loop;
  -- One task per supervisor per week for the timesheets waiting on them
  for r in select coalesce(hr_supervisor(t.person), hr_head) as sup, t.week_start, count(*) as n, string_agg(p.full_name, ', ' order by p.full_name) as names
      from timesheets t join people p on p.id = t.person
      where t.status <> 'Approved' and t.week_start < this_week and t.week_start >= this_week - 42 and t.minutes_worked > 0
      group by 1, 2 loop
    continue when r.sup is null;
    if _hr_time_task(format('approve:%s:%s', r.sup, r.week_start),
        format('Approve %s timesheet%s for the week of %s', r.n, case when r.n = 1 then '' else 's' end, to_char(r.week_start, 'FMMon FMDD')),
        format('Waiting for you: %s. Open Human Resources › Time to approve or send back. Payroll pays from approved weeks.', replace(r.names, ' (synthetic)', '')),
        r.week_start + 7 + due_days, array[r.sup], 'people.timesheet.approval_due',
        jsonb_build_object('supervisor', r.sup, 'week_start', r.week_start, 'timesheets', r.n)) then n_sup := n_sup + 1; end if;
  end loop;
  -- Still waiting after the grace days: tell HR
  for r in select t.week_start, count(*) as n from timesheets t
      where t.status <> 'Approved' and t.week_start + 7 + due_days <= today and t.week_start >= this_week - 42 and t.minutes_worked > 0
      group by 1 loop
    if _hr_time_task(format('late:%s', r.week_start),
        format('%s timesheet%s for the week of %s still need approval', r.n, case when r.n = 1 then '' else 's' end, to_char(r.week_start, 'FMMon FMDD')),
        'Supervisors were reminded. Follow up so payroll can pay these hours on time (29 U.S.C. 207: overtime is paid on the regular payday for the period).',
        today + 1, array[hr_head], 'people.timesheet.approval_late', jsonb_build_object('week_start', r.week_start, 'timesheets', r.n)) then n_hr := n_hr + 1; end if;
  end loop;
  -- A clock-in with no clock-out after 16 hours
  for r in select x.id, x.person, x.punched_at, p.full_name from time_punches x join people p on p.id = x.person
      where x.kind = 'In' and x.voided_at is null and x.punched_at < now() - interval '16 hours' and x.punched_at >= now() - interval '14 days'
        and not exists (select 1 from time_punches y where y.person = x.person and y.voided_at is null and y.punched_at > x.punched_at) loop
    sup := hr_supervisor(r.person);
    if _hr_time_task(format('missing:%s', r.id),
        format('%s: missing clock-out on %s', replace(r.full_name, ' (synthetic)', ''), to_char(r.punched_at at time zone tz, 'FMDy FMMon FMDD')),
        format('Clocked in at %s with no clock-out. The supervisor or HR adds the right time in Human Resources › Time, with a reason.',
          to_char(r.punched_at at time zone tz, 'FMHH12:MI AM')),
        today + 1, array[r.person, coalesce(sup, hr_head)], 'people.time.missing_punch', jsonb_build_object('punch', r.id, 'person', r.person)) then n_miss := n_miss + 1; end if;
  end loop;
  return jsonb_build_object('supervisor_reminders', n_sup, 'hr_reminders', n_hr, 'missing_clock_outs', n_miss);
end $$;

do $$
declare def text;
begin
  select pg_get_functiondef('sweep_all_organizations()'::regprocedure) into def;
  def := replace(def, E'\r', '');
  if def is null or position('hr_sweep()' in def) = 0 then raise exception 'hr time: sweep_all_organizations changed; update this migration'; end if;
  if position('hr_time_sweep()' in def) = 0 then
    execute replace(def, 'hr_sweep()', 'hr_sweep(), ''time'', hr_time_sweep()');
  end if;
end $$;

-- ===========================================================================
-- 7. Views, events, sandboxes, access
-- ===========================================================================
create view timesheet_status with (security_invoker = true) as
select t.id, t.person, p.full_name, p.employee_id, t.week_start, t.week_start + 6 as week_end, t.status,
  t.regular_hours + t.overtime_hours as hours, t.regular_hours, t.overtime_hours, t.comp_hours, t.leave_days,
  jsonb_array_length(t.exceptions) as problems, t.exceptions, t.submitted_at, t.decided_at, t.decision_note,
  hr_supervisor(t.person) as supervisor
from timesheets t join people p on p.id = t.person;

create view punch_log with (security_invoker = true) as
select x.id, x.person, p.full_name, p.employee_id, x.punched_at, x.kind, x.source, c.name as clock, x.note,
  x.voided_at, x.void_reason, x.entered_by
from time_punches x join people p on p.id = x.person left join time_clocks c on c.id = x.clock;
grant select on timesheet_status, punch_log to authenticated;

insert into subscriptions (stack, pattern, purpose) values
  ('finance', 'people.timesheet.approved', 'Payroll: pay the approved regular and overtime hours (or book comp time)'),
  ('finance', 'people.timesheet.reopened', 'Payroll: hold or reverse hours from a reopened week')
on conflict do nothing;

-- Sandboxes move dates by whole weeks, so a Monday stays a Monday (workdays, workweeks, pay dates)
do $$
declare def text; old text := 'make_interval(days => (current_date - coalesce(tpl.seeded_at, tpl.created_at)::date))';
begin
  if not exists (select 1 from pg_proc where proname = 'start_demo') then return; end if;
  select pg_get_functiondef('start_demo(text)'::regprocedure) into def;
  def := replace(def, E'\r', '');
  if position('round((current_date' in def) > 0 then return; end if;
  if position(old in def) = 0 then raise exception 'hr time: start_demo changed; update this migration'; end if;
  execute replace(def, old, 'make_interval(days => (round((current_date - coalesce(tpl.seeded_at, tpl.created_at)::date) / 7.0) * 7)::int)');
end $$;

do $$
declare f text;
begin
  foreach f in array array['_hr_tz()', '_hr_local_today()', '_hr_week_start(date)', '_hr_time_calc(uuid, date)', '_hr_timesheet_sync(uuid, date)',
      '_hr_regular_rate(uuid, date)', '_hr_time_employee(uuid)', '_hr_time_may(uuid, text)', '_hr_hash(text, text)',
      '_hr_punch(uuid, text, uuid, text)', '_hr_time_task(text, text, text, date, uuid[], text, jsonb)', 'hr_time_sweep()'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke all on function %s from authenticated', f); end if;
  end loop;
  foreach f in array array['register_time_clock(text, text)', 'retire_time_clock(uuid)', 'set_time_pin(text, uuid)', 'kiosk_punch(uuid, text, text, text)',
      'punch(text)', 'correct_punch(uuid, timestamptz, text, text)', 'void_punch(uuid, text)', 'submit_timesheet(date)',
      'approve_timesheet(uuid, text)', 'return_timesheet(uuid, text)', 'reopen_timesheet(uuid, text)', 'timesheet_explainer(uuid)', 'my_time()'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke all on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('grant execute on function %s to authenticated', f); end if;
  end loop;
end $$;

select _hand_functions_to_app();
