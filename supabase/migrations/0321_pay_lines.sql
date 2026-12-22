-- 0321: Time and pay, part 2: payroll pays each week's own lines (the gap plan of 2026-12-22; 0320 is the time side).
--
-- What was wrong, each reproduced in stacks/payroll/tests/pay_lines.test.sql:
--   * Two approved weeks at different rates on one check were both paid at the higher rate. pay_hours now keeps a line
--     for each job, rate and account, and a run adds up only lines that are alike.
--   * Hours, docks and adjustments approved after a run was submitted were marked as paid by that run when it was
--     released, though it never paid them. A release now marks only what the run's own lines name, and refuses when
--     something it names has been reopened or reversed since. A run can go back to Draft to be built again.
--   * An hourly person's unpaid absence was docked although the hours were never in their pay, so the day was lost
--     twice. Hourly pay is no longer docked for an absence or a suspension.
--   * An hourly person's paid leave never reached payroll. It arrives as people.extra_pay.approved (0320).
--   * A salaried person who earns overtime was never paid it. What HR lists beyond the salary is now paid.
--
-- Payroll still learns only from HR's events and never reads an HR table.
--
-- The journal charges what is withheld and the district's share by each account's part of the person's gross pay, so a
-- grant or a campus carries its own share, and nothing is charged to a fund that paid no wages.

-- ------------------------------------------------------------------ tables
alter table pay_hours
  add column line int not null default 0,
  add column title text not null default 'Regular hours',
  add column code text not null default 'REG',
  add column account uuid references records(id),
  add column premium boolean not null default false,          -- overtime_rate is the half on top (29 CFR 778.115)
  add column beyond_salary boolean not null default false,    -- a salaried person: pay beyond the salary
  add column changed_after_paid boolean not null default false;
alter table pay_hours drop constraint pay_hours_pkey;
alter table pay_hours add primary key (org_id, timesheet, line);

create table pay_items (
  source    text not null,                  -- what earned it: extra:, sub:, leave: or comp: and its id
  part      int not null default 0,         -- one for each account it is charged to
  person    uuid not null references people(id),
  code      text not null,
  title     text not null,
  day       date not null,
  hours     numeric(7,2),
  rate      numeric(10,4),
  amount    numeric(12,2) not null,
  account   uuid references records(id),
  status    text not null default 'Approved' check (status in ('Approved', 'Reversed')),
  why       text,
  paid_run  text,
  changed_after_paid boolean not null default false,
  trace     bigint references events(id)
);
select _org_table('pay_items');
alter table pay_items add primary key (org_id, source, part);
create index on pay_items (person) where paid_run is null;
create policy payroll_staff on pay_items for select to authenticated using ((select payroll_staff()));
grant select on pay_items to authenticated;
select _legal_hold_guard_on('pay_items');

alter table payroll_people add column splits jsonb;   -- [{"account": key, "percent": 60}], from HR; null: the position's account

insert into earning_codes (org_id, code, name)
select o.id, c.code, c.name from organizations o, (values ('XDUTY', 'Extra duty'), ('SUB', 'Substitute pay'), ('LEAVE', 'Paid leave, hourly staff'), ('COMP', 'Comp time paid out')) c(code, name)
on conflict do nothing;

insert into authority_rules (action, role_min, level_min, note, org_id, department)
select 'payroll.run.return', 'Manager', null, 'Payroll: send a run back to Draft before it is released', o.id, (select 'payroll' where exists (select 1 from org_units u where u.org_id = o.id and u.id = 'payroll'))
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'payroll.run.return');

-- ------------------------------------------------------------------ HR's events
create or replace function payroll_on_timesheet(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb; ts uuid; x jsonb; i int := 0; before numeric; after_ numeric;
begin
  select * into e from events where id = p_event; p := e.payload; ts := (p ->> 'timesheet')::uuid;
  if e.name = 'people.timesheet.approved' then
    if exists (select 1 from pay_hours where timesheet = ts and paid_run is not null) then
      -- already paid: nothing is paid twice, and a difference is shown on the next run until someone settles it
      select sum(regular_hours * regular_rate + overtime_hours * overtime_rate) into before from pay_hours where timesheet = ts;
      select sum(coalesce((l ->> 'regular_hours')::numeric, 0) * coalesce((l ->> 'regular_rate')::numeric, 0) + coalesce((l ->> 'overtime_hours')::numeric, 0) * coalesce((l ->> 'overtime_rate')::numeric, 0))
        into after_ from jsonb_array_elements(coalesce(p -> 'lines', '[]')) l;
      update pay_hours set changed_after_paid = round(coalesce(before, 0), 2) <> round(coalesce(after_, 0), 2) where timesheet = ts;
      return;
    end if;
    delete from pay_hours where timesheet = ts;
    if jsonb_typeof(p -> 'lines') = 'array' then
      for x in select * from jsonb_array_elements(p -> 'lines') loop
        insert into pay_hours (timesheet, line, person, week_start, week_end, title, code, account, regular_hours, overtime_hours, regular_rate, overtime_rate, premium, beyond_salary, status, trace)
          values (ts, i, (p ->> 'person')::uuid, (p ->> 'week_start')::date, (p ->> 'week_end')::date, coalesce(x ->> 'title', 'Regular hours'), coalesce(x ->> 'code', 'REG'), (x ->> 'account')::uuid,
                  coalesce((x ->> 'regular_hours')::numeric, 0), coalesce((x ->> 'overtime_hours')::numeric, 0), coalesce((x ->> 'regular_rate')::numeric, 0), coalesce((x ->> 'overtime_rate')::numeric, 0),
                  coalesce((x ->> 'premium')::boolean, false), coalesce((x ->> 'beyond_salary')::boolean, false), 'Approved', p_event);
        i := i + 1;
      end loop;
    else   -- a week approved before 0320 sent lines
      insert into pay_hours (timesheet, person, week_start, week_end, regular_hours, overtime_hours, regular_rate, overtime_rate, status, trace)
        values (ts, (p ->> 'person')::uuid, (p ->> 'week_start')::date, (p ->> 'week_end')::date, coalesce((p ->> 'regular_hours')::numeric, 0), coalesce((p ->> 'overtime_hours')::numeric, 0),
                coalesce((p ->> 'regular_rate')::numeric, 0), coalesce((p ->> 'overtime_rate')::numeric, 0), 'Approved', p_event);
    end if;
  else   -- reopened: hold the hours until HR approves the week again
    update pay_hours set status = 'Held', trace = p_event where timesheet = ts and paid_run is null;
  end if;
end $$;

create or replace function payroll_on_extra_pay(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb; x jsonb; i int := 0; n int; left_ numeric; part_ numeric; accts jsonb; hl numeric; hp numeric;
begin
  select * into e from events where id = p_event; p := e.payload;
  if e.name = 'people.extra_pay.approved' then
    perform _payroll_person((p ->> 'person')::uuid);
    update payroll_people set employee_id = coalesce(employee_id, p ->> 'employee_id') where person = (p ->> 'person')::uuid;
    if exists (select 1 from pay_items where source = p ->> 'source' and paid_run is not null) then return; end if;   -- paid once
    delete from pay_items where source = p ->> 'source';
    accts := case when jsonb_array_length(coalesce(p -> 'accounts', '[]')) = 0 then '[{"percent": 100}]' else p -> 'accounts' end;
    n := jsonb_array_length(accts); left_ := (p ->> 'amount')::numeric; hl := (p ->> 'hours')::numeric;
    for x in select * from jsonb_array_elements(accts) loop
      i := i + 1;
      part_ := case when i = n then left_ else round((p ->> 'amount')::numeric * (x ->> 'percent')::numeric / 100, 2) end; left_ := left_ - part_;
      hp := case when i = n then hl else round((p ->> 'hours')::numeric * (x ->> 'percent')::numeric / 100, 2) end; hl := hl - hp;
      insert into pay_items (source, part, person, code, title, day, hours, rate, amount, account, trace)
        values (p ->> 'source', i, (p ->> 'person')::uuid, p ->> 'code', p ->> 'title', (p ->> 'day')::date, hp, (p ->> 'rate')::numeric, part_, (x ->> 'account')::uuid, p_event);
    end loop;
  else
    update pay_items set status = 'Reversed', why = p ->> 'why', changed_after_paid = paid_run is not null, trace = p_event where source = p ->> 'source';
  end if;
end $$;

create or replace function payroll_on_pay_split(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  perform _payroll_person((e.payload ->> 'person')::uuid);
  -- each split keeps the day it starts, so a check uses the one in effect on its pay date
  update payroll_people set splits = (select jsonb_agg(s order by s ->> 'starts') from (
      select s from jsonb_array_elements(coalesce(splits, '[]')) s where s ->> 'starts' <> e.payload ->> 'starts'
      union all select jsonb_build_object('starts', e.payload ->> 'starts', 'splits', e.payload -> 'splits')) y(s)), updated_at = now()
   where person = (e.payload ->> 'person')::uuid;
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('payroll', 'people.timesheet.approved', 'Payroll: pay the approved hours, by job, rate and account', 'payroll_on_timesheet'),
  ('payroll', 'people.extra_pay.approved', 'Payroll: extra duty, substitute days, hourly staff''s paid leave and comp time payouts', 'payroll_on_extra_pay'),
  ('payroll', 'people.extra_pay.reversed', 'Payroll: take back extra pay that was undone', 'payroll_on_extra_pay'),
  ('payroll', 'people.pay_split.saved', 'Payroll: charge a person''s regular pay to more than one account', 'payroll_on_pay_split')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- ------------------------------------------------------------------ the draft
-- A salaried check charged to more than one account: one line for each, adding up to the check to the cent
create or replace function _payroll_split_regular(p_run text, p_person uuid, p_date date) returns void
language plpgsql security definer set search_path = public as $$
declare s jsonb; l pay_run_lines; x jsonb; i int := 0; n int; left_ numeric; part_ numeric;
begin
  select v -> 'splits' into s from payroll_people p, jsonb_array_elements(coalesce(p.splits, '[]')) v
   where p.person = p_person and (v ->> 'starts')::date <= p_date order by v ->> 'starts' desc limit 1;
  n := coalesce(jsonb_array_length(s), 0);
  if n = 0 then return; end if;
  select * into l from pay_run_lines where run = p_run and person = p_person and code = 'REG' and kind = 'earning';
  if not found then return; end if;
  delete from pay_run_lines where run = p_run and person = p_person and code = 'REG' and kind = 'earning';
  left_ := l.amount;
  for x in select * from jsonb_array_elements(s) loop
    i := i + 1;
    part_ := case when i = n then left_ else round(l.amount * (x ->> 'percent')::numeric / 100, 2) end; left_ := left_ - part_;
    insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
      values (p_run, p_person, 'earning', 'REG', part_, coalesce((select id from records where kind = 'account_code' and key = x ->> 'account'), l.account),
              l.inputs || jsonb_build_object('percent', (x ->> 'percent')::numeric, 'of', l.amount),
              rtrim(l.explanation, '.') || case when n > 1 then format('; %s%% of it to %s.', trim_scale((x ->> 'percent')::numeric), x ->> 'account') else '.' end);
  end loop;
end $$;

create or replace function _payroll_build(p_run text) returns void language plpgsql security definer set search_path = public as $$
declare r pay_runs; g pay_groups; pp record; v_gross numeric; v_net numeric; fed jsonb; fica tax_tables; trs trs_rates; ss text; w4 jsonb; fx jsonb;
        yr int; sy text; ytd numeric; ficaw numeric; trs_member numeric; trs_lines boolean := false; prev_gross numeric; n_paid int; ded record; amt numeric; fw numeric; tw numeric; varpct numeric := coalesce((_setting('payroll_variance_percent') #>> '{}')::numeric, 10);
begin
  select * into r from pay_runs where id = p_run;
  select * into g from pay_groups where id = r.pay_group;
  delete from pay_run_lines where run = p_run;
  delete from pay_run_exceptions where run = p_run;
  yr := extract(year from r.pay_date)::int;
  sy := _trs_school_year(r.pay_date);
  ss := coalesce(_setting('payroll_social_security') #>> '{}', 'unknown');
  select * into fica from tax_tables where tax_year = yr and kind = 'fica' limit 1;
  select * into trs from trs_rates where school_year = sy;
  if not exists (select 1 from tax_tables where tax_year = yr and kind = 'federal_worksheet') then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'tax_unverified', true,
      format('Federal withholding for %s: Pause and confirm. IRS Publication 15-T for %s: %s', yr, yr, _payroll_rate_gap('federal_withholding', yr::text)));
  end if;
  if fica.tax_year is null or ss = 'unknown' then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'fica_unverified', true,
      case when ss = 'unknown' then 'Social Security and Medicare: the district has not said whether it takes part in Social Security (Payroll settings). Pause and confirm.'
           else format('Social Security and Medicare rates for %s: Pause and confirm. IRS Publication 15 for %s: %s', yr, yr, _payroll_rate_gap('fica', yr::text)) end);
  end if;
  if trs.school_year is null then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'trs_unverified', true,
      format('TRS rates for %s: Pause and confirm. TRS of Texas contribution rates for %s: %s', sy, sy, _payroll_rate_gap('trs', sy)));
  end if;

  for pp in select * from payroll_people where pay_group = r.pay_group and (r.only_person is null or person = r.only_person)
              and (status = 'Active' or (ends is not null and ends >= r.pay_date - 31)
                   -- someone who left is still paid what was approved after they did: a last week, or their comp time
                   or exists (select 1 from pay_hours h where h.person = payroll_people.person and h.status = 'Approved' and h.paid_run is null and h.week_end <= r.pay_date)
                   or exists (select 1 from pay_items i where i.person = payroll_people.person and i.status = 'Approved' and i.paid_run is null and i.day <= r.pay_date))
              and (first_check is null or first_check <= r.pay_date) order by person loop
    -- earnings: a salaried contract is paid in the number of checks HR approved, the last one carrying the remainder
    select count(distinct l.run) into n_paid from pay_run_lines l join pay_runs x on x.id = l.run
     where l.person = pp.person and l.code = 'REG' and l.inputs ? 'check_no' and x.status = 'Released' and x.pay_date >= coalesce(pp.first_check, x.pay_date)
       and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided');
    if pp.pay_type = 'Salaried' and coalesce(pp.check_amount, 0) > 0 and n_paid < coalesce(pp.checks, n_paid + 1) then
      insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
        values (p_run, pp.person, 'earning', 'REG', case when n_paid + 1 = pp.checks then coalesce(pp.last_check, pp.check_amount) else pp.check_amount end,
                pp.account, jsonb_build_object('check_amount', pp.check_amount, 'checks', pp.checks, 'check_no', n_paid + 1, 'last_check', pp.last_check, 'trace', pp.trace),
                format('Regular pay: check %s of %s, the amount HR approved (pay rate, event %s).', n_paid + 1, pp.checks, pp.trace));
      perform _payroll_split_regular(p_run, pp.person, r.pay_date);
    end if;
    -- hours HR approved: each week's own lines, grouped only where the job, code, rate and account are the same. For a
    -- salaried person the check above covers their regular week, so only what HR listed beyond it is added.
    insert into pay_run_lines (run, person, kind, code, amount, hours, rate, account, inputs, explanation)
      select p_run, pp.person, 'earning', x.code, round(x.h * x.rt, 2), x.h, x.rt, coalesce(x.account, pp.account),
             jsonb_build_object('weeks', x.ts, 'title', x.title, 'premium', x.premium),
             format('%s: %s hours at %s, from the weeks HR approved%s.',
                    case when x.premium then 'Overtime, the half added to straight time' when x.code = 'OT' then 'Overtime' else x.title end,
                    trim_scale(x.h), to_char(x.rt, 'FM$990.0099'), case when x.premium then ' (half the week''s average rate, 29 CFR 778.115)' else '' end)
        from (select code, title, regular_rate as rt, account, false as premium, sum(regular_hours) as h, jsonb_agg(distinct timesheet) as ts from pay_hours
               where person = pp.person and status = 'Approved' and paid_run is null and week_end <= r.pay_date and regular_hours > 0
                 and (pp.pay_type = 'Hourly' or beyond_salary) group by code, title, regular_rate, account
              union all
              select 'OT', 'Overtime', overtime_rate, account, premium, sum(overtime_hours), jsonb_agg(distinct timesheet) from pay_hours
               where person = pp.person and status = 'Approved' and paid_run is null and week_end <= r.pay_date and overtime_hours > 0
                 and (pp.pay_type = 'Hourly' or beyond_salary) group by overtime_rate, account, premium) x
       order by x.code <> 'REG', x.code, x.rt;
    if exists (select 1 from pay_run_lines where run = p_run and person = pp.person and kind = 'earning' and hours > 0 and coalesce(rate, 0) = 0) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'no_rate', true,
        'Some approved hours have no pay rate, so they would pay nothing. HR approves a rate that covers those weeks, then reopens and approves them again.');
    end if;
    -- extra duty by the piece, a substitute's days, paid leave for hourly staff, a comp time payout
    insert into pay_run_lines (run, person, kind, code, amount, hours, rate, account, inputs, explanation)
      select p_run, pp.person, 'earning', i.code, i.amount, nullif(i.hours, 0), i.rate, coalesce(i.account, pp.account), jsonb_build_object('item', i.source, 'part', i.part, 'title', i.title, 'trace', i.trace),
             format('%s, %s%s (event %s).', i.title, to_char(i.day, 'FMMon FMDD'), case when i.hours > 0 and i.rate > 0 then format(': %s hours at %s', trim_scale(i.hours), to_char(i.rate, 'FM$990.0099')) else '' end, i.trace)
        from pay_items i where i.person = pp.person and i.status = 'Approved' and i.paid_run is null and i.day <= r.pay_date order by i.day, i.source, i.part;
    if pp.account is null and (exists (select 1 from pay_run_lines where run = p_run and person = pp.person and kind = 'earning' and account is null)
                               or not exists (select 1 from pay_run_lines where run = p_run and person = pp.person and kind = 'earning')) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'no_account', true,
        'No account to charge: HR sets the position''s account, and payroll takes it from HR''s events.');
    end if;
    if not exists (select 1 from pay_run_lines where run = p_run and person = pp.person and kind = 'earning')
       and coalesce(pp.check_amount, pp.hourly_rate) is null and pp.status = 'Active' then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'no_rate', true, 'No approved pay rate from HR. HR approves a rate first.');
    end if;
    insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
      select p_run, pp.person, 'earning', 'DOCK', -d.amount, pp.account, jsonb_build_object('source', d.source, 'trace', d.trace),
             format('%s: %s docked at the daily rate HR set (event %s).', case d.kind when 'suspension' then 'Unpaid suspension' else 'Unpaid absence' end,
                    to_char(d.amount, 'FM$999,990.00'), d.trace)
        from pay_docks d where d.person = pp.person and d.status = 'Open' and d.paid_run is null
         and pp.pay_type is distinct from 'Hourly';   -- hours not worked are never in an hourly person's pay, so there is nothing to take back
    insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
      select p_run, pp.person, 'earning', 'ADJ', j.amount, pp.account, jsonb_build_object('adjustment', j.id), 'One-time adjustment: ' || j.note
        from pay_adjustments j where j.person = pp.person and j.status = 'Approved' and j.paid_run is null;
    if exists (select 1 from pay_hours where person = pp.person and status = 'Held' and paid_run is null) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'hours_held', false,
        'A timesheet was reopened, so its hours are held until HR approves the week again.');
    end if;
    if exists (select 1 from pay_hours where person = pp.person and changed_after_paid)
       or exists (select 1 from pay_items where person = pp.person and status = 'Reversed' and paid_run is not null and changed_after_paid) then
      insert into pay_run_exceptions (run, person, kind, blocking, message)
        select p_run, pp.person, 'changed_after_paid', false, format('Changed after it was paid: %s. Work out the difference and enter an adjustment; paying it clears this.', string_agg(what, '; ')) from (
          select distinct format('the week of %s, paid in %s', to_char(week_start, 'FMMon FMDD'), paid_run) as what from pay_hours where person = pp.person and changed_after_paid
          union select format('%s on %s, paid in %s', title, to_char(day, 'FMMon FMDD'), paid_run) from pay_items where person = pp.person and status = 'Reversed' and changed_after_paid) y;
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

    -- TRS first: the member contribution comes out before federal income tax (TRS: "withheld before taxes"; IRS: an
    -- employer pick-up under section 414(h)(2) is excluded from income tax wages, not from Social Security and Medicare).
    tw := (select coalesce(sum(l.amount), 0) from pay_run_lines l join earning_codes e on e.code = l.code where l.run = p_run and l.person = pp.person and l.kind = 'earning' and e.trs_creditable)
        - coalesce((select sum(l.amount) from pay_run_lines l join deduction_codes d on d.code = l.code
                    where l.run = p_run and l.person = pp.person and l.kind = 'deduction' and d.reduces_trs), 0);
    trs_member := 0;
    if trs.school_year is not null then
      if pp.trs_eligible is null then
        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'trs_unknown', true,
          'Whether this person is a TRS member has not come from HR. Pause and confirm.');
      elsif pp.trs_eligible and tw > 0 then
        trs_member := round(tw * trs.member_rate, 2);
        trs_lines := true;
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
          select p_run, pp.person, x.k, x.c, round(tw * x.rate, 2), jsonb_build_object('rate', x.rate, 'wage', tw, 'source', trs.source_id),
                 format('%s: %s%% of %s of TRS pay (TRS of Texas, %s, %s).', x.n, x.rate * 100, to_char(tw, 'FM$999,990.00'), trs.source_ref, trs.source_id)
            from (values ('tax', 'TRS', trs.member_rate, 'TRS member contribution, before federal income tax'),
                         ('tax', 'TRS_CARE', trs.member_care_rate, 'TRS-Care member contribution, after tax'),
                         ('employer', 'TRS_ER', trs.employer_rate, 'TRS Public Education Employer contribution, district share'),
                         ('employer', 'TRS_CARE_ER', trs.employer_care_rate, 'TRS-Care, district share')) x(k, c, rate, n)
           where round(tw * x.rate, 2) > 0;
      end if;
    end if;

    -- federal income tax: Publication 15-T, Worksheet 1A, on taxable pay less the deductions that come before it
    fw := (select coalesce(sum(l.amount), 0) from pay_run_lines l left join earning_codes e on e.code = l.code
            where l.run = p_run and l.person = pp.person and l.kind = 'earning' and e.federal_taxable is distinct from false)
        - coalesce((select sum(l.amount) from pay_run_lines l join deduction_codes d on d.code = l.code
                    where l.run = p_run and l.person = pp.person and l.kind = 'deduction' and d.reduces_federal), 0);
    ficaw := fw;
    fw := fw - trs_member;
    w4 := (select form from tax_elections where person = pp.person and effective <= r.pay_date order by effective desc, entered_at desc limit 1);
    fed := calc_federal_withholding(greatest(fw, 0), yr, g.frequency, w4);
    if fed ? 'error' then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'w4_unreadable', true, fed ->> 'error');
    elsif fed is not null then
      if w4 is null then
        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'no_w4', false,
          'No W-4 on file: federal income tax is withheld as Single with no other entries, as Publication 15-T says for an employee who gives none.');
      end if;
      if (fed ->> 'amount')::numeric > 0 then
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
          values (p_run, pp.person, 'tax', 'FIT', (fed ->> 'amount')::numeric, fed || jsonb_build_object('wage', fw),
                  format('Federal income tax on %s of taxable pay%s: %s, %s (IRS Publication 15-T %s, Worksheet 1A; %s).', to_char(fw, 'FM$999,990.00'),
                         case when trs_member > 0 then ' after the TRS member contribution' else '' end,
                         replace(fed ->> 'filing_status', '_', ' '), case fed ->> 'schedule' when 'checkbox' then 'Step 2 checked' else 'standard withholding' end,
                         yr, fed ->> 'source'));
      end if;
    end if;

    -- Social Security and Medicare on the same pay (the TRS member contribution does not lower it), counted over the year
    if fica.tax_year is not null and ss in ('participating', 'not_participating') and ficaw > 0 then
      select coalesce(sum((l.inputs ->> 'wage')::numeric), 0) into ytd from pay_run_lines l join pay_runs x on x.id = l.run
       where l.person = pp.person and l.code = 'MED' and x.status = 'Released' and extract(year from x.pay_date) = yr
         and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided');
      ytd := ytd + coalesce((select sum(amount) from payroll_ytd_opening where employee_id = pp.employee_id and tax_year = yr and code = 'MED_WAGES'), 0);
      fx := calc_fica(ficaw, ytd, yr, ss = 'participating');
      insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation) values
        (p_run, pp.person, 'tax', 'MED', (fx ->> 'medicare')::numeric + (fx ->> 'addl')::numeric, fx,
         format('Medicare: %s%% of %s%s (IRS Publication 15 %s, %s).', (fx ->> 'medicare_rate')::numeric * 100, to_char(ficaw, 'FM$999,990.00'),
                case when (fx ->> 'addl')::numeric > 0 then format(', plus Additional Medicare of %s%% on the %s above %s this year', (fx ->> 'addl_rate')::numeric * 100,
                                                                  to_char((fx ->> 'addl_wage')::numeric, 'FM$999,990.00'), to_char((fx ->> 'addl_threshold')::numeric, 'FM$999,990')) else '' end,
                yr, fx ->> 'source')),
        (p_run, pp.person, 'employer', 'MED_ER', (fx ->> 'medicare')::numeric, fx,
         format('Medicare, district share: %s%% of %s (IRS Publication 15 %s). There is no district share of Additional Medicare.', (fx ->> 'medicare_rate')::numeric * 100,
                to_char(ficaw, 'FM$999,990.00'), yr));
      if ss = 'participating' and (fx ->> 'ss')::numeric > 0 then
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
          select p_run, pp.person, k, c, (fx ->> 'ss')::numeric, fx,
                 format('%s: %s%% of %s%s (IRS Publication 15 %s, %s).', n, (fx ->> 'ss_rate')::numeric * 100, to_char((fx ->> 'ss_wage')::numeric, 'FM$999,990.00'),
                        case when (fx ->> 'ss_wage')::numeric < ficaw then format(', which reaches the %s wage base for the year', to_char((fx ->> 'ss_wage_base')::numeric, 'FM$999,990')) else '' end,
                        yr, fx ->> 'source')
            from (values ('tax', 'SS', 'Social Security'), ('employer', 'SS_ER', 'Social Security, district share')) x(k, c, n);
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
  if trs_lines then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'trs_not_figured', false,
      format('TRS: the member, member TRS-Care, Public Education Employer and district TRS-Care contributions are figured (TRS of Texas, %s). Not figured here: '
             'the statutory minimum on pay above the state minimum salary, the district''s payment for a new member''s first 90 days, contributions on '
             'federal or private grant pay, and the surcharges for working retirees. Check them on the TRS report.', trs.source_ref));
  end if;
  update pay_runs set gross = (select coalesce(sum(amount), 0) from pay_run_lines where run = p_run and kind = 'earning'),
                      net = (select coalesce(sum(amount) filter (where kind = 'earning'), 0) - coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0)
                               from pay_run_lines where run = p_run)
   where id = p_run;
end $$;

-- ------------------------------------------------------------------ release: pay, and mark, exactly what the lines name
create or replace function _payroll_run_stale(p_run text) returns text
language sql stable security definer set search_path = public as $$
  with w as (select l.person, (t.v)::uuid as ts from pay_run_lines l, jsonb_array_elements_text(case when jsonb_typeof(l.inputs -> 'weeks') = 'array' then l.inputs -> 'weeks' else '[]' end) t(v) where l.run = p_run),
       bad as (
         select distinct w.person from w where not exists (select 1 from pay_hours h where h.timesheet = w.ts and h.status = 'Approved' and h.paid_run is null)
         union select l.person from pay_run_lines l where l.run = p_run and l.inputs ? 'item'
                and not exists (select 1 from pay_items i where i.source = l.inputs ->> 'item' and i.part = (l.inputs ->> 'part')::int and i.status = 'Approved' and i.paid_run is null and i.amount = l.amount)
         union select l.person from pay_run_lines l where l.run = p_run and l.code = 'DOCK' and not exists (select 1 from pay_docks d where d.source = l.inputs ->> 'source' and d.status = 'Open' and d.paid_run is null))
  select case when count(*) > 0 then format('Something changed since this run was built, for %s %s. Send it back to Draft and build it again.', count(*), case when count(*) = 1 then 'person' else 'people' end) end from bad
$$;

do $$
declare def text; a text; b text;
begin
  select replace(pg_get_functiondef('release_pay_run(text)'::regprocedure), E'\r', '') into def;
  a := $x$  select string_agg(distinct l.code, ', ') into bad from pay_run_lines l join payroll_people w on w.person = l.person$x$;
  if position(a in def) = 0 then raise exception 'payroll: release_pay_run changed; update this migration'; end if;
  def := replace(def, a, $x$  bad := _payroll_run_stale(p_run);
  if bad is not null then return refuse('payroll.run.release', bad, p_run); end if;
$x$ || a);
  a := $x$  update pay_adjustments set status = 'Paid', paid_run = p_run where status = 'Approved' and paid_run is null and person in (select person from pay_run_lines where run = p_run and code = 'ADJ');
  update pay_hours set paid_run = p_run where status = 'Approved' and paid_run is null and week_end <= r.pay_date and person in (select person from pay_run_lines where run = p_run);
  update pay_docks set paid_run = p_run where status = 'Open' and paid_run is null and person in (select person from pay_run_lines where run = p_run and code = 'DOCK');$x$;
  b := $x$  -- only what this run's lines name: anything approved since it was built waits for the next run (0321)
  update pay_adjustments set status = 'Paid', paid_run = p_run where status = 'Approved' and paid_run is null
     and id::text in (select inputs ->> 'adjustment' from pay_run_lines where run = p_run and code = 'ADJ');
  update pay_hours set paid_run = p_run where status = 'Approved' and paid_run is null
     and timesheet in (select t.v::uuid from pay_run_lines l, jsonb_array_elements_text(l.inputs -> 'weeks') t(v) where l.run = p_run and jsonb_typeof(l.inputs -> 'weeks') = 'array');
  update pay_docks set paid_run = p_run where status = 'Open' and paid_run is null
     and source in (select inputs ->> 'source' from pay_run_lines where run = p_run and code = 'DOCK');
  update pay_items i set paid_run = p_run where i.status = 'Approved' and i.paid_run is null
     and exists (select 1 from pay_run_lines l where l.run = p_run and l.inputs ->> 'item' = i.source and (l.inputs ->> 'part')::int = i.part);
  -- the adjustment someone entered settles what changed after it was paid
  update pay_hours set changed_after_paid = false where changed_after_paid and person in (select person from pay_run_lines where run = p_run and code = 'ADJ');
  update pay_items set changed_after_paid = false where changed_after_paid and person in (select person from pay_run_lines where run = p_run and code = 'ADJ');$x$;
  if position(a in def) = 0 then raise exception 'payroll: release_pay_run changed; update this migration'; end if;
  def := replace(def, a, b);
  a := $x$jsonb_build_object('code', code, 'name', code, 'hours', hours, 'amount', amount)) from pay_run_lines where run = p_run and person = pp.person and kind = 'earning')$x$;
  if position(a in def) = 0 then raise exception 'payroll: release_pay_run changed; update this migration'; end if;
  def := replace(def, a, $x$jsonb_build_object('code', l.code, 'name', coalesce(case when l.code not in ('REG', 'OT') then l.inputs ->> 'title' end,
      case when l.inputs ->> 'title' not in ('Regular hours', 'Regular work', 'Overtime') then l.inputs ->> 'title' end, (select c.name from earning_codes c where c.code = l.code), l.code), 'hours', l.hours, 'rate', l.rate, 'amount', l.amount)
      order by l.code <> 'REG', l.code) from pay_run_lines l where l.run = p_run and l.person = pp.person and l.kind = 'earning')$x$);
  execute def;

  select replace(pg_get_functiondef('void_paycheck(text, text)'::regprocedure), E'\r', '') into def;
  a := $x$  update pay_docks set paid_run = null where person = c.person and paid_run = c.run;$x$;
  if position(a in def) = 0 then raise exception 'payroll: void_paycheck changed; update this migration'; end if;
  execute replace(def, a, a || $x$
  update pay_items set paid_run = null, changed_after_paid = false where person = c.person and paid_run = c.run;
  update pay_hours set changed_after_paid = false where person = c.person and paid_run is null and changed_after_paid;$x$);
end $$;

-- Back to Draft, before any money moves: to build it again when something changed, or to fix what the approver found.
create or replace function return_pay_run(p_run text, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r pay_runs;
begin
  select * into r from pay_runs where id = p_run for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such pay run.'); end if;
  a := authorize('payroll.run.return', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status not in ('Submitted', 'Approved') then return refuse('payroll.run.return', 'Only a submitted or approved run goes back to Draft. A released run is corrected by voiding a paycheck.', p_run); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('payroll.run.return', 'Say why, so whoever drafted it knows what to fix.', p_run); end if;
  update pay_runs set status = 'Draft', approved_by = null, approved_at = null where id = p_run;
  perform write_audit('payroll.run.return', 'Allowed', format('%s back to Draft: %s', p_run, trim(p_reason)));
  return a || jsonb_build_object('id', p_run, 'status', 'Draft');
end $$;

-- ------------------------------------------------------------------ the journal follows the money
-- Earnings to their own accounts. What is withheld, and the district's share, by each account's part of the person's
-- gross pay, the largest account carrying the rounding. Balanced in every fund, because net pay is what is left there.
create or replace function _payroll_journal(p_run text, p_person uuid default null, p_reverse boolean default false) returns jsonb
language sql stable security definer set search_path = public as $$
  with l as (
    select l.person, l.kind, l.amount, coalesce(l.account, pp.account) as acct from pay_run_lines l join payroll_people pp on pp.person = l.person
     where l.run = p_run and (p_person is null or l.person = p_person)),
  e as (select person, acct, sum(amount) as amount from l where kind = 'earning' group by person, acct),
  tot as (select person, sum(amount) filter (where kind = 'earning') as gross, coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0) as held,
                 coalesce(sum(amount) filter (where kind = 'employer'), 0) as share from l group by person),
  s as (select e.person, e.acct, e.amount, t.held, t.share, row_number() over (partition by e.person order by e.amount desc, e.acct) as rn,
               case when t.gross <> 0 then round(t.held * e.amount / t.gross, 2) else 0 end as h, case when t.gross <> 0 then round(t.share * e.amount / t.gross, 2) else 0 end as d
          from e join tot t on t.person = e.person),
  f as (select person, acct, amount, h + case when rn = 1 then held - sum(h) over (partition by person) else 0 end as held,
               d + case when rn = 1 then share - sum(d) over (partition by person) else 0 end as share from s),
  a as (select f.acct, r.data -> 'fasrg' ->> 'fund' as fund, sum(f.amount) as pay, sum(f.held) as held, sum(f.share) as share from f left join records r on r.id = f.acct group by 1, 2),
  j as (
    select acct as account, fund, pay + share as dr, 0::numeric as cr, 'Pay and the district''s share' as memo from a
    union all select control_account('cash', fund), fund, 0, sum(pay) - sum(held), 'Net pay' from a group by fund
    union all select control_account('ap', fund), fund, 0, sum(held) + sum(share), 'Withheld and owed' from a group by fund)
  select coalesce(jsonb_agg(jsonb_build_object('account', account, 'fund', fund,
           'debit', case when p_reverse then cr else dr end, 'credit', case when p_reverse then dr else cr end, 'memo', memo)), '[]')
    from j where dr <> 0 or cr <> 0
$$;

-- ------------------------------------------------------------------ the phone and the website read the same run
do $$
declare def text; a text;
begin
  select replace(pg_get_functiondef('payroll_run_app(text)'::regprocedure), E'\r', '') into def;
  a := $x$'release', r.status = 'Approved' and$x$;
  if position(a in def) = 0 then raise exception 'payroll: payroll_run_app changed; update this migration'; end if;
  execute replace(def, a, $x$'return', r.status in ('Submitted', 'Approved') and check_authority(me, 'payroll.run.return', 'payroll') is null,
                              $x$ || a);
end $$;

revoke all on function _payroll_build(text), _payroll_split_regular(text, uuid, date), _payroll_run_stale(text), _payroll_journal(text, uuid, boolean),
  payroll_on_timesheet(bigint), payroll_on_extra_pay(bigint), payroll_on_pay_split(bigint) from public, anon, authenticated;
revoke all on function return_pay_run(text, text) from public, anon;
grant execute on function return_pay_run(text, text) to authenticated;

select _hand_functions_to_app();
