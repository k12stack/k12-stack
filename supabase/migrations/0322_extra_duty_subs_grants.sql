-- 0322: Time and pay, part 3: other jobs and extra duty, account splits, shifts and places, a substitute's confirmed
-- days, and time records for grant-paid work (the gap plan of 2026-12-22; tables in 0320).
--
-- Who does what
--   * Extra duty is asked for before the work: by the person, their supervisor or HR. The person's supervisor approves
--     it, or HR when the supervisor asked. Never the person, never whoever asked. Its accounts are checked against the
--     budget when it is approved; the money is not held (as with trips, 0245).
--   * HR sets pay. Anyone but HR asks at the person's own regular rate; only HR enters another rate or a flat amount.
--   * Staff who clock in do extra duty by the hour, so the hours count toward overtime. A flat amount is for staff who
--     are exempt, and is paid once the supervisor confirms the work was done.
--   * A substitute's day is confirmed by the campus office that had them (campus.sub.fill) or by HR, which sends it to
--     payroll. A day taken back after it is paid shows on the next run.
--   * Grant time records: 2 CFR 200.430(g)(1) (read on the eCFR 2026-12-12, docs/knowledge-base/planning-funding/
--     federal-read-2026-12-12.md): charges for salaries must be based on records that accurately reflect the work
--     performed, support how the pay is split among activities, and budget estimates alone do not qualify. No interval
--     is in the rule, so HR chooses the dates. A record is drafted from approved hours, or from the planned split for
--     staff who don't clock in; the person corrects it to the work they did and signs, and their supervisor confirms.
--     K12 Stack never says a record complies.

create table sub_days (
  id uuid primary key default gen_random_uuid(),
  job uuid not null references sub_jobs(id) on delete cascade deferrable,
  sub uuid not null references people(id) deferrable,
  day date not null,
  worked boolean not null,
  portion text not null check (portion in ('Full day', 'Half day')),
  rate numeric(8,2),
  amount numeric(8,2),
  account text,                                   -- the account code key it is charged to
  note text,
  confirmed_by uuid references people(id) deferrable,
  confirmed_at timestamptz not null default now(),
  undone_at timestamptz,
  undone_by uuid references people(id) deferrable,
  undone_why text
);
select _org_table('sub_days');
create unique index sub_days_one on sub_days (org_id, job, day) where undone_at is null;
create policy hr_read on sub_days for select to authenticated using ((select hr_staff()) or sub = (select current_person_id()));
grant select on sub_days to authenticated;

create table grant_time_records (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id) on delete cascade deferrable,
  period_start date not null,
  period_end date not null,
  basis text not null check (basis in ('Approved hours', 'Planned split')),
  lines jsonb not null,                           -- [{"account", "name", "fund", "grant", "hours", "planned_percent", "percent"}]
  status text not null default 'To sign' check (status in ('To sign', 'To confirm', 'Confirmed', 'Replaced')),
  statement text,
  signed_at timestamptz,
  signed_with text,
  confirmed_by uuid references people(id) deferrable,
  confirmed_at timestamptz,
  note text,
  differs boolean not null default false,         -- the work was not split the way it was charged
  settled_at timestamptz,                         -- HR says the charge was corrected
  settled_by uuid references people(id) deferrable,
  settled_note text,
  built_by uuid references people(id) deferrable,
  built_at timestamptz not null default now(),
  check (period_end >= period_start)
);
select _org_table('grant_time_records');
create unique index grant_time_one on grant_time_records (org_id, person, period_start, period_end) where status <> 'Replaced';
create policy hr_read on grant_time_records for select to authenticated
  using ((select hr_staff()) or person = (select current_person_id()) or hr_reports_to(person, (select current_person_id())));
grant select on grant_time_records to authenticated;
select _legal_hold_guard_on(t) from unnest(array['sub_days', 'grant_time_records']::regclass[]) t;

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'subs_pay_account', '""', 'A district choice: the account code substitutes are paid from. Blank charges the absent person''s own account.', 'Human Resources', 'Account substitutes are paid from', 'text', 'department:human_resources'
  from organizations o on conflict do nothing;
insert into authority_rules (org_id, action, role_min, note)
select o.id, r.a, r.m, r.n from organizations o cross join (values
  ('people.grant_time.build', 'Specialist', 'Draft grant time records for a period that has closed, and settle a difference'),
  ('people.grant_time.confirm', 'Manager', 'HR confirms a grant time record when the person has no supervisor')) r(a, m, n)
 where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.a);

-- ===========================================================================
-- 1. Other jobs and extra duty
-- ===========================================================================
create or replace function _split_text(p_splits jsonb) returns text language sql immutable set search_path = public as $$
  select string_agg(case when jsonb_array_length(p_splits) = 1 then x ->> 'account' else format('%s %s%%', x ->> 'account', trim_scale((x ->> 'percent')::numeric)) end, ', ')
    from jsonb_array_elements(coalesce(p_splits, '[]')) x
$$;

-- What it should cost: the flat amount, or the planned hours at its rate
create or replace function _job_estimate(j time_jobs) returns numeric language sql stable security definer set search_path = public as $$
  select case when j.pay_as = 'Flat' then j.flat_amount else round(coalesce(j.planned_hours, 0) * coalesce(j.rate, _hr_regular_rate(j.person, j.starts), 0), 2) end
$$;

-- Room in each account for its share. An account with no budget entered is said, not refused.
create or replace function _job_budget(p_splits jsonb, p_amount numeric) returns jsonb
language sql stable security definer set search_path = public as $$
  with x as (select r.key, r.name, round(p_amount * (s ->> 'percent')::numeric / 100, 2) as need, budget_available(r.id) as room,
                    exists (select 1 from budget_lines b where b.account = r.id and b.fiscal_year = fiscal_year()) as budgeted
               from jsonb_array_elements(coalesce(p_splits, '[]')) s join records r on r.kind = 'account_code' and r.key = s ->> 'account')
  select jsonb_build_object('ok', coalesce(bool_and(not budgeted or room >= need), false),
    'short', (select string_agg(format('%s has %s left and this needs %s', key, to_char(room, 'FM$999,999,990.00'), to_char(need, 'FM$999,999,990.00')), '; ') from x where budgeted and room < need),
    'unbudgeted', (select string_agg(key, ', ') from x where not budgeted)) from x
$$;

create or replace function request_extra_duty(p_person uuid, p_title text, p_starts date, p_ends date, p_splits jsonb, p_hours numeric default null, p_reason text default null,
                                              p_pay_as text default 'Hourly', p_rate numeric default null, p_flat numeric default null, p_kind text default 'Extra duty',
                                              p_campus_key text default null, p_supervisor uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); hr boolean; a jsonb; bad text; j time_jobs; e hr_employees; nonexempt boolean; campus_ uuid;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  select * into e from hr_employees where person = p_person;
  if e.person is null or e.status = 'Terminated' then return refuse('people.extra_duty.request', 'Choose someone who works here now.', p_person::text); end if;
  hr := check_authority(me, 'people.time.jobs', 'human_resources', null, array[p_person]) is null;
  if me <> p_person and hr_supervisor(p_person) is distinct from me and not hr then
    return refuse('people.extra_duty.request', 'Extra duty is asked for by the person, their supervisor or Human Resources.', p_person::text); end if;
  nonexempt := e.flsa = 'Nonexempt';
  if length(trim(coalesce(p_title, ''))) < 2 then return refuse('people.extra_duty.request', 'Name the work, like Saturday tutoring.'); end if;
  if p_kind not in ('Extra duty', 'Second job') then return refuse('people.extra_duty.request', 'Choose extra duty or a second job.'); end if;
  if p_kind = 'Second job' and not hr then return refuse('people.extra_duty.request', 'Human Resources enters a second job.'); end if;
  if p_starts is null or p_ends is null or p_ends < p_starts then return refuse('people.extra_duty.request', 'Enter the first day and the last day.'); end if;
  if p_starts < _hr_local_today() and not hr then return refuse('people.extra_duty.request', 'Extra duty is approved before the work. For a day that has passed, ask Human Resources.'); end if;
  if p_ends > p_starts + 400 then return refuse('people.extra_duty.request', 'Ask for up to a year at a time.'); end if;
  if p_pay_as not in ('Hourly', 'Flat') then return refuse('people.extra_duty.request', 'It is paid by the hour or as one amount.'); end if;
  if p_pay_as = 'Flat' and nonexempt then
    return refuse('people.extra_duty.request', 'This person earns overtime, so extra duty is by the hour and their hours are clocked. A flat amount would leave hours out of the overtime count (29 CFR 778.310).'); end if;
  if (p_rate is not null or p_flat is not null) and not hr then return refuse('people.extra_duty.request', 'Human Resources sets pay. Leave the amount blank to ask at the regular rate, or ask HR to enter it.'); end if;
  if p_pay_as = 'Flat' and coalesce(p_flat, 0) <= 0 then return refuse('people.extra_duty.request', 'Enter the flat amount.'); end if;
  if p_pay_as = 'Hourly' and coalesce(p_hours, 0) <= 0 and p_kind = 'Extra duty' then return refuse('people.extra_duty.request', 'Enter about how many hours it will take.'); end if;
  if p_pay_as = 'Hourly' and p_rate is null and _hr_regular_rate(p_person, p_starts) is null then return refuse('people.extra_duty.request', 'There is no approved pay rate for this person. HR enters the rate.'); end if;
  -- most people asking don't know account codes, so blank means the person's own; HR can change it before it is approved
  if coalesce(jsonb_array_length(nullif(p_splits, 'null')), 0) = 0 then p_splits := _hr_main_splits(p_person, p_starts); end if;
  if jsonb_array_length(p_splits) = 0 then return refuse('people.extra_duty.request', 'No account is on file for this person''s job. Choose the account that pays for this, or ask Human Resources.'); end if;
  bad := _hr_split_problem(p_splits);
  if bad is not null then return refuse('people.extra_duty.request', bad); end if;
  if nullif(p_campus_key, '') is not null then
    select id into campus_ from records where kind = 'location' and key = p_campus_key;
    if campus_ is null then return refuse('people.extra_duty.request', 'No such campus.', p_campus_key); end if;
  end if;
  if p_supervisor = p_person then return refuse('people.extra_duty.request', 'No one supervises their own work. Choose someone else.'); end if;
  insert into time_jobs (person, kind, title, reason, pay_as, rate, flat_amount, planned_hours, campus, supervisor, splits, starts, ends, requested_by)
    values (p_person, p_kind, trim(p_title), nullif(trim(p_reason), ''), p_pay_as, case when p_pay_as = 'Hourly' then p_rate end, case when p_pay_as = 'Flat' then p_flat end,
            nullif(p_hours, 0), campus_, p_supervisor, p_splits, p_starts, p_ends, me) returning * into j;
  update time_jobs set estimate = _job_estimate(j) where id = j.id;
  perform write_audit('people.extra_duty.request', 'Allowed', j.id::text);
  return jsonb_build_object('allowed', true, 'id', j.id, 'estimate', _job_estimate(j));
end $$;

-- Who may decide it: the person's supervisor, or HR. Not the person, and not whoever asked.
create or replace function _job_may_decide(j time_jobs) returns text
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null then return 'Sign in first.'; end if;
  if me = j.person then return 'No one approves their own extra duty.'; end if;
  if me = j.requested_by then return 'You asked for this, so someone else approves it.'; end if;
  if hr_supervisor(j.person) = me then return null; end if;
  return check_authority(me, 'people.extra_duty.approve', 'human_resources', j.estimate, array[j.person, j.requested_by]);
end $$;

-- The person hears the answer, and so does whoever asked for them
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('people.extra_duty_decided', 'people', 'Your extra duty was decided', false, '{inapp,email}', 'Extra duty {decision}: {title}', '{why}', '#/campus/my-hr')
on conflict (topic) do nothing;
create or replace function _extra_duty_told(j time_jobs, p_decision text, p_why text, p_event bigint default null) returns void
language plpgsql security definer set search_path = public as $$
declare w uuid;
begin
  for w in select distinct x from unnest(array[j.person, j.requested_by]) x where x is not null and x is distinct from current_person_id() loop
    perform notify(w, 'people.extra_duty_decided', jsonb_build_object('decision', p_decision, 'title', j.title, 'why', p_why), p_event);
  end loop;
end $$;
revoke all on function _extra_duty_told(time_jobs, text, text, bigint) from public, anon, authenticated;

create or replace function decide_extra_duty(p_id uuid, p_approve boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare j time_jobs; why text; b jsonb; est numeric; ev bigint;
begin
  select * into j from time_jobs where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such request.'); end if;
  why := _job_may_decide(j);
  if why is not null then return refuse('people.extra_duty.approve', why, p_id::text); end if;
  if j.status <> 'Requested' then return refuse('people.extra_duty.approve', 'This request is already ' || lower(j.status) || '.', p_id::text); end if;
  if not coalesce(p_approve, false) then
    if length(trim(coalesce(p_note, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say why, so whoever asked knows.'); end if;
    update time_jobs set status = 'Denied', decided_by = current_person_id(), decided_at = now(), decision_note = trim(p_note) where id = p_id;
    perform write_audit('people.extra_duty.approve', 'Allowed', 'denied ' || p_id);
    perform _extra_duty_told(j, 'not approved', trim(p_note));
    return jsonb_build_object('allowed', true, 'status', 'Denied');
  end if;
  est := _job_estimate(j); b := _job_budget(j.splits, est);
  if not (b ->> 'ok')::boolean then return refuse('people.extra_duty.approve', 'There isn''t room in the budget: ' || (b ->> 'short') || '. Move budget first, or choose another account.', p_id::text); end if;
  update time_jobs set status = 'Approved', decided_by = current_person_id(), decided_at = now(), decision_note = nullif(trim(p_note), ''), estimate = est where id = p_id;
  perform write_audit('people.extra_duty.approve', 'Allowed', p_id::text);
  ev := _publish('people.extra_duty.approved', jsonb_build_object('job', p_id, 'person', j.person, 'title', j.title, 'starts', j.starts, 'ends', j.ends, 'estimate', est,
                                                                  'accounts', _hr_split_ids(j.splits)), null);
  perform _extra_duty_told(j, 'approved', 'It runs ' || to_char(j.starts, 'FMMon FMDD') || ' to ' || to_char(j.ends, 'FMMon FMDD') || '.', ev);
  return jsonb_build_object('allowed', true, 'status', 'Approved', 'estimate', est, 'event', ev, 'unbudgeted', b -> 'unbudgeted');
end $$;

create or replace function cancel_extra_duty(p_id uuid, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare j time_jobs; me uuid := current_person_id(); a jsonb;
begin
  select * into j from time_jobs where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such job.'); end if;
  if j.status not in ('Requested', 'Approved') then return refuse('people.extra_duty.cancel', 'This is already ' || lower(j.status) || '.', p_id::text); end if;
  if not (me in (j.requested_by, j.person) and j.status = 'Requested') and hr_supervisor(j.person) is distinct from me then
    a := authorize('people.time.jobs', 'human_resources', null, array[j.person]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  -- hours already clocked to it stay as they are; it just can't be chosen any more
  if exists (select 1 from time_punches where job = p_id and voided_at is null) then
    update time_jobs set ends = greatest(starts, _hr_local_today()) where id = p_id;
    perform write_audit('people.extra_duty.cancel', 'Allowed', 'ended ' || p_id);
    return jsonb_build_object('allowed', true, 'status', 'Ended today');
  end if;
  update time_jobs set status = 'Cancelled', decision_note = coalesce(nullif(trim(p_reason), ''), decision_note) where id = p_id;
  perform write_audit('people.extra_duty.cancel', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true, 'status', 'Cancelled');
end $$;

-- The work is done: for staff who don't clock in, the supervisor confirms it and payroll pays it.
create or replace function confirm_extra_duty(p_id uuid, p_worked_on date, p_hours numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare j time_jobs; me uuid := current_person_id(); a jsonb; amt numeric; r numeric; ev bigint;
begin
  select * into j from time_jobs where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such job.'); end if;
  if me = j.person then return refuse('people.extra_duty.approve', 'No one confirms their own work.', p_id::text); end if;
  if me is null or me not in (coalesce(j.supervisor, '00000000-0000-0000-0000-000000000000'), coalesce(hr_supervisor(j.person), '00000000-0000-0000-0000-000000000000')) then
    a := authorize('people.extra_duty.approve', 'human_resources', j.estimate, array[j.person]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if j.status <> 'Approved' then return refuse('people.extra_duty.approve', 'Only approved extra duty is confirmed. This is ' || lower(j.status) || '.', p_id::text); end if;
  if _hr_time_employee(j.person) is null then return refuse('people.extra_duty.approve', 'This person clocks in, so their hours come from the time clock and are paid from the approved week.', p_id::text); end if;
  if p_worked_on is null or p_worked_on > _hr_local_today() or p_worked_on not between j.starts and j.ends then
    return refuse('people.extra_duty.approve', format('Enter the day the work was finished, from %s to %s and not in the future.', to_char(j.starts, 'FMMon FMDD'), to_char(j.ends, 'FMMon FMDD')), p_id::text); end if;
  if j.pay_as = 'Hourly' then
    if coalesce(p_hours, 0) <= 0 then return refuse('people.extra_duty.approve', 'Enter the hours worked.', p_id::text); end if;
    if p_hours > j.planned_hours then
      return refuse('people.extra_duty.approve', format('%s hours were approved. For more, ask for the extra hours and have them approved.', trim_scale(j.planned_hours)), p_id::text); end if;
    r := coalesce(j.rate, _hr_regular_rate(j.person, p_worked_on)); amt := round(p_hours * r, 2);
  else amt := j.flat_amount; end if;
  if amt is null then return refuse('people.extra_duty.approve', 'There is no approved pay rate to pay it at.', p_id::text); end if;
  update time_jobs set status = 'Confirmed', worked_hours = p_hours, worked_on = p_worked_on, confirmed_by = me, confirmed_at = now() where id = p_id;
  perform write_audit('people.extra_duty.confirm', 'Allowed', p_id::text);
  ev := _hr_extra_pay('extra:' || p_id, 'XDUTY', j.person, j.title, p_worked_on, case when j.pay_as = 'Hourly' then p_hours end, r, amt, j.splits);
  return jsonb_build_object('allowed', true, 'amount', amt, 'event', ev);
end $$;

-- How a person's regular pay is charged, from a day on. Payroll hears it by event.
create or replace function save_pay_split(p_person uuid, p_starts date, p_splits jsonb, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; bad text;
begin
  a := authorize('people.time.jobs', 'human_resources', null, array[p_person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from hr_employees where person = p_person and status <> 'Terminated') then return refuse('people.time.jobs', 'Choose someone who works here now.', p_person::text); end if;
  if p_starts is null then return refuse('people.time.jobs', 'Enter the day it starts.'); end if;
  bad := _hr_split_problem(p_splits);
  if bad is not null then return refuse('people.time.jobs', bad); end if;
  if exists (select 1 from timesheets where person = p_person and status = 'Approved' and week_start + 6 >= p_starts) then
    return refuse('people.time.jobs', 'A week on or after that day is already approved with the old accounts. Choose a later day, or HR reopens the week first.', p_starts::text); end if;
  insert into pay_splits (person, starts, splits, note, entered_by) values (p_person, p_starts, p_splits, nullif(trim(p_note), ''), current_person_id())
    on conflict (org_id, person, starts) do update set splits = excluded.splits, note = excluded.note, entered_by = excluded.entered_by, entered_at = now();
  perform _publish('people.pay_split.saved', jsonb_build_object('person', p_person, 'starts', p_starts, 'splits', p_splits), null);
  return a;
end $$;

-- ===========================================================================
-- 2. Shifts and places
-- ===========================================================================
create or replace function save_work_shift(p_weekdays int[], p_start time, p_end time, p_starts date, p_person uuid default null, p_position_code text default null, p_ends date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; pos uuid; id_ uuid;
begin
  a := authorize('people.time.jobs', 'human_resources', null, array_remove(array[p_person], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if (p_person is null) = (nullif(p_position_code, '') is null) then return refuse('people.time.jobs', 'A shift is for one person or for one position.'); end if;
  if p_person is not null and _hr_time_employee(p_person) is not null then return refuse('people.time.jobs', _hr_time_employee(p_person), p_person::text); end if;
  if nullif(p_position_code, '') is not null then
    select id into pos from positions where code = p_position_code;
    if pos is null then return refuse('people.time.jobs', 'No position ' || p_position_code || '.', p_position_code); end if;
  end if;
  if coalesce(cardinality(p_weekdays), 0) = 0 or not p_weekdays <@ array[1, 2, 3, 4, 5, 6, 7] then return refuse('people.time.jobs', 'Choose the days.'); end if;
  if p_start is null or p_end is null or p_start = p_end then return refuse('people.time.jobs', 'Enter when the shift starts and ends.'); end if;
  if p_starts is null or p_ends < p_starts then return refuse('people.time.jobs', 'Enter the first day, and a last day on or after it.'); end if;
  insert into work_shifts (person, position, weekdays, start_time, end_time, starts, ends, entered_by)
    values (p_person, pos, (select array_agg(distinct x order by x) from unnest(p_weekdays) x), p_start, p_end, p_starts, p_ends, current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function end_work_shift(p_id uuid, p_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; s work_shifts;
begin
  select * into s from work_shifts where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such shift.'); end if;
  a := authorize('people.time.jobs', 'human_resources', null, array_remove(array[s.person], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if s.starts > coalesce(p_on, _hr_local_today()) then delete from work_shifts where id = p_id;
  else update work_shifts set ends = coalesce(p_on, _hr_local_today()) where id = p_id; end if;
  return a;
end $$;

create or replace function save_time_place(p_name text, p_campus_key text default null, p_lat numeric default null, p_lng numeric default null, p_radius int default 200, p_id uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c records; la numeric := p_lat; ln numeric := p_lng; id_ uuid;
begin
  a := authorize('people.time.jobs', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nullif(p_campus_key, '') is not null then
    select * into c from records where kind = 'location' and key = p_campus_key;
    if not found then return refuse('people.time.jobs', 'No such campus.', p_campus_key); end if;
    la := coalesce(la, (c.data ->> 'lat')::numeric); ln := coalesce(ln, coalesce(c.data ->> 'lng', c.data ->> 'lon')::numeric);
  end if;
  if la is null or ln is null then return refuse('people.time.jobs', 'This campus has no map point yet. Enter the latitude and longitude.'); end if;
  if la not between -90 and 90 or ln not between -180 and 180 then return refuse('people.time.jobs', 'That isn''t a point on the map. Latitude comes first.'); end if;
  if coalesce(p_radius, 200) not between 50 and 5000 then return refuse('people.time.jobs', 'The distance is between 50 and 5,000 meters.'); end if;
  if length(trim(coalesce(p_name, c.name, ''))) < 2 then return refuse('people.time.jobs', 'Name the place.'); end if;
  if p_id is null then
    insert into time_places (name, campus, lat, lng, radius_m, entered_by) values (trim(coalesce(nullif(trim(p_name), ''), c.name)), c.id, la, ln, coalesce(p_radius, 200), current_person_id()) returning id into id_;
  else
    update time_places set name = trim(coalesce(nullif(trim(p_name), ''), name)), campus = coalesce(c.id, campus), lat = la, lng = ln, radius_m = coalesce(p_radius, radius_m), active = true where id = p_id returning id into id_;
    if id_ is null then return refuse('people.time.jobs', 'No such place.', p_id::text); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function retire_time_place(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('people.time.jobs', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  update time_places set active = false where id = p_id;
  if not found then return refuse('people.time.jobs', 'No such place.', p_id::text); end if;
  return a;
end $$;

-- ===========================================================================
-- 3. A substitute's days
-- ===========================================================================
create or replace function _sub_may_confirm(p_campus uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and (has_capability(current_person_id(), 'hr.sub.manage')
      or (has_capability(current_person_id(), 'campus.sub.fill') and p_campus = any (campus_scope(current_person_id()))))
$$;

create or replace function _sub_account(j sub_jobs) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select key from records where kind = 'account_code' and key = nullif(trim(_setting('subs_pay_account') #>> '{}'), '')),
                  _hr_main_splits(j.absent_person, j.starts) -> 0 ->> 'account',
                  (select r.key from positions p join records r on r.id = p.account where p.id = j.position))
$$;

-- The days still to confirm: a filled job's workdays up to today, at the campuses this person answers for
create or replace function _sub_days_waiting() returns table (job uuid, job_no text, day date, sub uuid, title text, campus uuid, portion text, rate numeric)
language sql stable security definer set search_path = public as $$
  with me as materialized (select current_person_id() is not null and has_capability(current_person_id(), 'hr.sub.manage') as everywhere, (now() at time zone _tz())::date as today,
                                  case when has_capability(current_person_id(), 'campus.sub.fill') then campus_scope(current_person_id()) else '{}' end as campuses)
  select j.id, j.job_no, d::date, j.assigned_sub, j.title, j.campus, case when j.portion = 'Full day' then 'Full day' else 'Half day' end, j.pay_rate
    from me join sub_jobs j on me.everywhere or j.campus = any (me.campuses)
    cross join lateral generate_series(j.starts, least(j.ends, me.today), interval '1 day') d
   where j.status = 'Filled' and j.assigned_sub is not null and extract(isodow from d) < 6 and j.starts >= current_date - 60
     and not exists (select 1 from sub_days x where x.job = j.id and x.day = d::date and x.undone_at is null)
$$;

create or replace function confirm_sub_day(p_job uuid, p_day date, p_worked boolean default true, p_portion text default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare j sub_jobs; id_ uuid; por text; full_ numeric; amt numeric; acct text; ev bigint; jp text;
begin
  select * into j from sub_jobs where id = p_job for update;
  if j.id is null or not _sub_may_confirm(j.campus) then return refuse('student.sub.confirm', 'You don''t confirm substitutes for this campus.', p_job::text); end if;
  if j.assigned_sub = current_person_id() then return refuse('student.sub.confirm', 'No one confirms their own day.', j.job_no); end if;
  if j.status <> 'Filled' or j.assigned_sub is null then return refuse('student.sub.confirm', 'No substitute is booked on this job.', j.job_no); end if;
  if p_day is null or p_day not between j.starts and j.ends or p_day > (now() at time zone _tz())::date then
    return refuse('student.sub.confirm', 'Confirm a day of this job, on the day or after it.', j.job_no); end if;
  if exists (select 1 from sub_days where job = p_job and day = p_day and undone_at is null) then return refuse('student.sub.confirm', 'That day is already confirmed.', j.job_no); end if;
  jp := case when j.portion = 'Full day' then 'Full day' else 'Half day' end;
  por := coalesce(p_portion, jp);
  if por not in ('Full day', 'Half day') then return refuse('student.sub.confirm', 'A full day or a half day.', j.job_no); end if;
  if por <> jp and length(trim(coalesce(p_note, ''))) < 3 then return refuse('student.sub.confirm', format('The job was posted as a %s. Say why this day was different.', lower(jp)), j.job_no); end if;
  if not coalesce(p_worked, true) then
    insert into sub_days (job, sub, day, worked, portion, note, confirmed_by) values (p_job, j.assigned_sub, p_day, false, por, nullif(trim(p_note), ''), current_person_id()) returning id into id_;
    return jsonb_build_object('allowed', true, 'id', id_, 'worked', false);
  end if;
  if j.pay_rate is null then return refuse('student.sub.confirm', format('There is no substitute pay rate for %s jobs. HR sets it in Human Resources settings.', lower(j.kind)), j.job_no); end if;
  full_ := case when jp = 'Full day' then j.pay_rate else j.pay_rate * 2 end;
  amt := round(case when por = 'Full day' then full_ else full_ / 2 end, 2);
  acct := _sub_account(j);
  if acct is null then return refuse('student.sub.confirm', 'There is no account to charge. HR chooses the substitute account in Human Resources settings.', j.job_no); end if;
  insert into sub_days (job, sub, day, worked, portion, rate, amount, account, note, confirmed_by)
    values (p_job, j.assigned_sub, p_day, true, por, full_, amt, acct, nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  perform write_audit('student.sub.confirm', 'Allowed', format('%s %s', j.job_no, p_day));
  ev := _hr_extra_pay('sub:' || id_, 'SUB', j.assigned_sub, format('Substitute, %s at %s, %s', lower(por), _place(j.campus), j.job_no), p_day, null, null, amt,
                      jsonb_build_array(jsonb_build_object('account', acct, 'percent', 100)));
  return jsonb_build_object('allowed', true, 'id', id_, 'worked', true, 'amount', amt, 'event', ev);
end $$;

create or replace function undo_sub_day(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d sub_days; j sub_jobs;
begin
  select * into d from sub_days where id = p_id for update;
  if d.id is not null then select * into j from sub_jobs where id = d.job; end if;
  if d.id is null or not _sub_may_confirm(j.campus) then return refuse('student.sub.confirm', 'You don''t confirm substitutes for this campus.', p_id::text); end if;
  if d.sub = current_person_id() then return refuse('student.sub.confirm', 'No one changes their own day.', p_id::text); end if;
  if d.undone_at is not null then return refuse('student.sub.confirm', 'That was already undone.', p_id::text); end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then return refuse('student.sub.confirm', 'Say why.', p_id::text); end if;
  update sub_days set undone_at = now(), undone_by = current_person_id(), undone_why = trim(p_reason) where id = p_id;
  if d.worked then perform _hr_extra_pay_undo('sub:' || p_id, d.sub, trim(p_reason)); end if;
  perform write_audit('student.sub.confirm', 'Allowed', format('undone %s %s', j.job_no, d.day));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 4. Grant time records
-- ===========================================================================
-- An account paid by a federal award: its fund is one a recorded federal grant uses, or the district marked its budget
-- as a grant. Said from the district's own records, never guessed from a number.
create or replace function _grant_of_account(p_key text) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select g.name from grants g where g.fund = r.data -> 'fasrg' ->> 'fund' and g.funding_source like 'Federal%' order by g.period_end desc limit 1),
                  (select r.name from budget_lines b where b.account = r.id and b.is_grant limit 1))
    from records r where r.kind = 'account_code' and r.key = p_key
$$;

create or replace function _grant_time_lines(p_person uuid, p_from date, p_to date) returns jsonb
language sql stable security definer set search_path = public as $$
  with x as (
    select l ->> 'account' as account, sum((l ->> 'regular_hours')::numeric + case when (l ->> 'premium')::boolean then 0 else (l ->> 'overtime_hours')::numeric end) as h
      from timesheets t, jsonb_array_elements(t.lines) l
     where t.person = p_person and t.status = 'Approved' and t.week_start >= p_from and t.week_start + 6 <= p_to and l ->> 'account' is not null group by 1),
  h as (select 'Approved hours' as basis, account, h, round(100 * h / nullif(sum(h) over (), 0), 2) as pct from x where h > 0),
  s as (select 'Planned split' as basis, v ->> 'account' as account, null::numeric as h, (v ->> 'percent')::numeric as pct
          from jsonb_array_elements(_hr_main_splits(p_person, p_to)) v where not exists (select 1 from h)),
  a as (select * from h union all select * from s)
  select case when bool_or(_grant_of_account(a.account) is not null) then
    jsonb_build_object('basis', min(a.basis), 'lines', jsonb_agg(jsonb_build_object('account', a.account, 'name', r.name, 'fund', r.data -> 'fasrg' ->> 'fund', 'grant', _grant_of_account(a.account),
      'hours', a.h, 'planned_percent', a.pct, 'percent', a.pct) order by a.pct desc, a.account)) end
    from a join records r on r.kind = 'account_code' and r.key = a.account
$$;

create or replace function build_grant_time_records(p_from date, p_to date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r record; l jsonb; n int := 0; kept int := 0; open_ int := 0;
begin
  a := authorize('people.grant_time.build', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_from is null or p_to is null or p_to < p_from then return refuse('people.grant_time.build', 'Enter the first and last day of the period.'); end if;
  if p_to >= _hr_local_today() then return refuse('people.grant_time.build', 'The period has to be over: a record says what work was done, not what is planned (2 CFR 200.430(g)).'); end if;
  if p_to - p_from > 370 then return refuse('people.grant_time.build', 'Choose a period of a year or less.'); end if;
  for r in select e.person from hr_employees e where e.hire_date <= p_to and (e.last_day is null or e.last_day >= p_from) loop
    l := _grant_time_lines(r.person, p_from, p_to);
    continue when l is null;
    if exists (select 1 from timesheets where person = r.person and status <> 'Approved' and minutes_worked > 0 and week_start >= p_from and week_start + 6 <= p_to) then open_ := open_ + 1; continue; end if;
    if exists (select 1 from grant_time_records where person = r.person and period_start = p_from and period_end = p_to and status in ('To confirm', 'Confirmed')) then kept := kept + 1; continue; end if;
    update grant_time_records set status = 'Replaced' where person = r.person and period_start = p_from and period_end = p_to and status = 'To sign';
    insert into grant_time_records (person, period_start, period_end, basis, lines, built_by) values (r.person, p_from, p_to, l ->> 'basis', l -> 'lines', current_person_id());
    n := n + 1;
  end loop;
  return a || jsonb_build_object('built', n, 'already_signed', kept, 'weeks_open', open_);
end $$;

-- The person signs for the work they did. The percents may be corrected first; they have to add up to 100.
create or replace function _grant_time_signed(g grant_time_records, p_percents jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare new_ jsonb := g.lines; total numeric;
begin
  if p_percents is not null then
    if jsonb_typeof(p_percents) <> 'object' or exists (select 1 from jsonb_each_text(p_percents) p where coalesce(p.value, '') !~ '^\d{1,3}(\.\d{1,2})?$') then
      return jsonb_build_object('problem', 'Enter each percent as a number.'); end if;
    select jsonb_agg(x || jsonb_build_object('percent', coalesce((p_percents ->> (x ->> 'account'))::numeric, (x ->> 'percent')::numeric)) order by o) into new_ from jsonb_array_elements(g.lines) with ordinality y(x, o);
  end if;
  select sum((x ->> 'percent')::numeric) into total from jsonb_array_elements(new_) x;
  if abs(total - 100) > 0.05 then return jsonb_build_object('problem', format('The percents add up to %s. They need to add up to 100.', trim_scale(total))); end if;
  return jsonb_build_object('lines', new_, 'differs', exists (select 1 from jsonb_array_elements(new_) x where abs((x ->> 'percent')::numeric - (x ->> 'planned_percent')::numeric) >= 0.01));
end $$;

create or replace function _sign_grant_time(p_id uuid, p_percents jsonb, p_with text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare g grant_time_records; me uuid := current_person_id(); s jsonb;
begin
  select * into g from grant_time_records where id = p_id for update;
  if not found or me is null or g.person <> me then return jsonb_build_object('allowed', false, 'reason', 'This record isn''t yours to sign.'); end if;
  if g.status <> 'To sign' then return refuse('people.grant_time.sign', 'This record isn''t waiting for your signature.', p_id::text); end if;
  s := _grant_time_signed(g, p_percents);
  if s ? 'problem' then return refuse('people.grant_time.sign', s ->> 'problem', p_id::text); end if;
  update grant_time_records set lines = s -> 'lines', differs = (s ->> 'differs')::boolean, status = 'To confirm', signed_at = now(), signed_with = p_with,
         statement = 'This is a true record of how I spent my work time in this period.' where id = p_id;
  perform write_audit('people.grant_time.sign', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true, 'differs', s -> 'differs');
end $$;
create or replace function sign_grant_time(p_id uuid, p_percents jsonb default null) returns jsonb
language sql security definer set search_path = public as $$ select _sign_grant_time(p_id, p_percents, 'signed in to the K12 Stack website') $$;

create or replace function confirm_grant_time(p_id uuid, p_ok boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare g grant_time_records; me uuid := current_person_id(); a jsonb;
begin
  select * into g from grant_time_records where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such record.'); end if;
  if me = g.person then return refuse('people.grant_time.confirm', 'No one confirms their own record.', p_id::text); end if;
  if me is null or hr_supervisor(g.person) is distinct from me then
    a := authorize('people.grant_time.confirm', 'human_resources', null, array[g.person]);
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if g.status <> 'To confirm' then return refuse('people.grant_time.confirm', case when g.status = 'To sign' then 'They haven''t signed it yet.' else 'This record is already ' || lower(g.status) || '.' end, p_id::text); end if;
  if not coalesce(p_ok, false) then
    if length(trim(coalesce(p_note, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say what doesn''t match, so they can fix it.'); end if;
    update grant_time_records set status = 'To sign', signed_at = null, signed_with = null, statement = null, note = trim(p_note) where id = p_id;
    perform write_audit('people.grant_time.confirm', 'Allowed', 'sent back ' || p_id);
    return jsonb_build_object('allowed', true, 'status', 'To sign');
  end if;
  update grant_time_records set status = 'Confirmed', confirmed_by = me, confirmed_at = now(), note = nullif(trim(p_note), '') where id = p_id;
  perform write_audit('people.grant_time.confirm', 'Allowed', p_id::text);
  perform _publish('people.grant_time.confirmed', jsonb_build_object('record', p_id, 'person', g.person, 'from', g.period_start, 'to', g.period_end, 'differs', g.differs,
    'accounts', (select jsonb_agg(jsonb_build_object('account', x ->> 'account', 'charged', x -> 'planned_percent', 'worked', x -> 'percent')) from jsonb_array_elements(g.lines) x)), null);
  return jsonb_build_object('allowed', true, 'status', 'Confirmed', 'differs', g.differs);
end $$;

-- The work was not split the way it was charged: HR says when the charge has been corrected (2 CFR 200.430(g)(1)(vii)(C))
create or replace function settle_grant_time(p_id uuid, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare g grant_time_records; a jsonb;
begin
  select * into g from grant_time_records where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such record.'); end if;
  a := authorize('people.grant_time.build', 'human_resources', null, array[g.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if g.status <> 'Confirmed' or not g.differs or g.settled_at is not null then return refuse('people.grant_time.build', 'There is no difference waiting on this record.', p_id::text); end if;
  if length(trim(coalesce(p_note, ''))) < 5 then return refuse('people.grant_time.build', 'Say how the charge was corrected, like the journal entry number.', p_id::text); end if;
  update grant_time_records set settled_at = now(), settled_by = current_person_id(), settled_note = trim(p_note) where id = p_id;
  return a;
end $$;

do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public'
            and p.proname in ('_split_text', '_job_estimate', '_job_budget', '_job_may_decide', '_sub_may_confirm', '_sub_account', '_sub_days_waiting', '_grant_of_account', '_grant_time_lines', '_grant_time_signed', '_sign_grant_time') loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
  for f in select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public'
            and p.proname in ('request_extra_duty', 'decide_extra_duty', 'cancel_extra_duty', 'confirm_extra_duty', 'save_pay_split', 'save_work_shift', 'end_work_shift', 'save_time_place', 'retire_time_place',
                              'confirm_sub_day', 'undo_sub_day', 'build_grant_time_records', 'sign_grant_time', 'confirm_grant_time', 'settle_grant_time') loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

select _hand_functions_to_app();
