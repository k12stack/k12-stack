-- 0324: Time and pay, part 5: two more pay errors, each reproduced in stacks/people/tests/final_pay.test.sql.
--
--   * Human Resources divides a salary by the pay dates on the work calendar (24 checks, say), and Payroll puts the
--     person in a pay group with its own schedule. Nothing compared the two, so a salary divided into 24 checks and paid
--     once a month paid half the year's pay. HR's approved pay rate now says how often it is paid. Payroll refuses a
--     group on another schedule, and a run stops for anyone already in one.
--   * A person who left was paid a whole regular check, and in a twice-a-month group two of them. The last check is now
--     what they earned less what they were paid: HR counts the workdays through the last day, each at the rate in effect
--     that day (people.final_pay.figured), and Payroll takes off the regular checks it released for the same contract.
--     Until the last day they get regular checks. When they were paid more than they earned, nothing more is paid and the
--     difference is shown; how it is settled is the district's decision. When Payroll did not release the checks before
--     the last one (a district that moved here during the year), the run stops until what the old system paid is entered
--     with the year-to-date balances, code CONTRACT_PAID.
--
-- Unused leave is not paid out here: whether it is owed is the district's own policy. Payroll still learns only from HR's
-- events and never reads an HR table; the fill-in at the end is this migration's, once.

alter table payroll_people
  add column pay_schedule text,      -- how often HR's calendar pays: monthly, semimonthly, biweekly or weekly
  add column final_pay jsonb;        -- from HR when they leave: days, earned, first_check, pay_dates

-- ------------------------------------------------------------------ Human Resources
-- How often a calendar pays, read from its own pay dates (a district may have typed them)
create or replace function _hr_pay_schedule(p_calendar uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when count(d.pay_date) < 3 then (select lower(pay_frequency) from work_calendars where id = p_calendar)
              else (select case when gap > 25 then 'monthly' when gap > 14.5 then 'semimonthly' when gap > 10 then 'biweekly' else 'weekly' end
                      from (select (max(d.pay_date) - min(d.pay_date))::numeric / (count(d.pay_date) - 1) as gap) g) end
    from pay_dates d where d.calendar = p_calendar
$$;

-- What a salaried person earned through their last day, over every contract that still has a check to come
create or replace function _hr_final_pay(p_person uuid, p_last_day date) returns jsonb
language sql stable security definer set search_path = public as $$
  with rates as (
    select r.*, c.first_day, c.last_day from pay_rates r join work_calendars c on c.id = r.calendar
     where r.person = p_person and r.status in ('Approved', 'Replaced') and r.effective <= p_last_day),
  cals as (
    select distinct r.calendar from rates r where r.pay_type = 'Salaried' and exists (select 1 from pay_dates d where d.calendar = r.calendar and d.pay_date >= p_last_day)),
  days as (
    select w.calendar, w.day, x.rate, x.annual_rate, x.contract_days
      from calendar_workdays w join cals using (calendar)
      cross join lateral (select r.calendar, r.annual_rate, r.contract_days, case when r.pay_type = 'Salaried' then r.daily_rate end as rate from rates r
                           where r.effective <= w.day and w.day between r.first_day and r.last_day order by r.approved_at desc nulls last limit 1) x
     where x.calendar = w.calendar and x.rate is not null and w.day <= p_last_day
       and w.day >= coalesce((select hire_date from hr_employees where person = p_person), w.day)),
  earned as (   -- a whole year at one rate is the yearly amount itself, not the daily rate's rounding
    select calendar, count(*) as n, case when count(*) = max(contract_days) and count(distinct annual_rate) = 1 then max(annual_rate) else sum(rate) end as amount from days group by calendar),
  dates as (
    select d.pay_date from pay_dates d join cals using (calendar)
     where d.pay_date >= (select min(r.first_check) from rates r join cals using (calendar) where r.pay_type = 'Salaried' and r.effective >= coalesce((select hire_date from hr_employees where person = p_person and hire_date > r.first_day), r.effective)))
  select case when exists (select 1 from cals) then jsonb_build_object('days', coalesce((select sum(n) from earned), 0), 'earned', coalesce((select round(sum(amount), 2) from earned), 0),
    'last_day', p_last_day, 'first_check', (select min(pay_date) from dates), 'pay_dates', (select coalesce(jsonb_agg(distinct pay_date), '[]') from dates)) end
$$;
revoke all on function _hr_pay_schedule(uuid), _hr_final_pay(uuid, date) from public, anon, authenticated;

do $$
declare def text; a text;
begin
  select replace(pg_get_functiondef('approve_pay_rate(uuid)'::regprocedure), E'\r', '') into def;
  a := $x$'last_check', r.last_check, 'first_check', r.first_check,$x$;
  if position(a in def) = 0 then raise exception 'people: approve_pay_rate changed; update this migration'; end if;
  execute replace(def, a, a || $x$ 'pay_schedule', _hr_pay_schedule(r.calendar),$x$);

  -- What they earned goes to Payroll in a notice of its own: the other departments told of a separation read no pay.
  select replace(pg_get_functiondef('terminate_employee(uuid, date, text)'::regprocedure), E'\r', '') into def;
  a := $x$'last_day', p_last_day, 'reason', p_reason), null);$x$;
  if position(a in def) = 0 then raise exception 'people: terminate_employee changed; update this migration'; end if;
  execute replace(def, a, a || $x$
  if _hr_final_pay(p_person, p_last_day) is not null then
    perform _publish('people.final_pay.figured', jsonb_build_object('person', p_person) || _hr_final_pay(p_person, p_last_day), ev);
  end if;$x$);
end $$;

-- ------------------------------------------------------------------ Payroll hears it
create or replace function payroll_on_final_pay(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  perform _payroll_person((e.payload ->> 'person')::uuid);
  update payroll_people set final_pay = e.payload - 'person', trace = p_event, updated_at = now() where person = (e.payload ->> 'person')::uuid;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('payroll', 'people.final_pay.figured', 'Payroll: the last check, from the days worked', 'payroll_on_final_pay')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

do $$
declare def text; a text;
begin
  select replace(pg_get_functiondef('payroll_on_hired(bigint)'::regprocedure), E'\r', '') into def;
  a := $x$status = 'Active', ends = null,$x$;
  if position(a in def) = 0 then raise exception 'payroll: payroll_on_hired changed; update this migration'; end if;
  execute replace(def, a, a || ' final_pay = null,');
  select replace(pg_get_functiondef('payroll_on_pay_rate(bigint)'::regprocedure), E'\r', '') into def;
  a := $x$checks = (p ->> 'checks')::int,$x$;
  if position(a in def) = 0 then raise exception 'payroll: payroll_on_pay_rate changed; update this migration'; end if;
  execute replace(def, a, a || $x$ pay_schedule = p ->> 'pay_schedule',$x$);
end $$;

-- Null when the group pays as often as HR divided the salary, and otherwise what is wrong, in words
create or replace function _pay_schedule_gap(p_schedule text, p_checks int, p_frequency text) returns text
language sql immutable set search_path = public as $$
  with w(k, words, most) as (values ('monthly', 'once a month', 13), ('semimonthly', 'twice a month', 24), ('biweekly', 'every two weeks', 27), ('weekly', 'every week', 53))
  select case
    when p_schedule is not null and p_schedule <> p_frequency then
      format('Human Resources divided this salary into checks paid %s, and this group is paid %s, so the pay would be wrong. Use a group paid %1$s, or have HR change the work calendar.',
             coalesce((select words from w where k = p_schedule), p_schedule), (select words from w where k = p_frequency))
    when p_schedule is null and p_checks > (select most from w where k = p_frequency) then
      format('Human Resources divided this salary into %s checks, more than a group paid %s has in a year. Use a group on HR''s schedule.', p_checks, (select words from w where k = p_frequency))
  end
$$;

-- What is still owed to someone who left: what they earned, less the regular checks released for the same contract
create or replace function _payroll_final_due(p_person uuid, p_date date) returns jsonb
language sql stable security definer set search_path = public as $$
  with p as (select person, employee_id, final_pay as f, (final_pay ->> 'first_check')::date as first from payroll_people where person = p_person and final_pay is not null),
  paid as (
    select coalesce(sum(l.amount), 0) as amount, count(distinct l.run) as n from p join pay_run_lines l on l.person = p.person join pay_runs x on x.id = l.run
     where l.code = 'REG' and l.kind = 'earning' and (l.inputs ? 'check_no' or l.inputs ? 'final') and x.status = 'Released' and x.pay_date >= p.first
       and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')),
  old as (select sum(o.amount) as amount from p join payroll_ytd_opening o on o.employee_id = p.employee_id and o.code = 'CONTRACT_PAID' and o.tax_year >= extract(year from p.first)),
  -- a check dated within a few days of this run may be the one this run pays
  due as (select count(*) as n from p, jsonb_array_elements_text(p.f -> 'pay_dates') d where d::date < p_date - 5)
  select jsonb_build_object('days', p.f -> 'days', 'earned', (p.f ->> 'earned')::numeric, 'paid', paid.amount + coalesce(old.amount, 0),
           'due', (p.f ->> 'earned')::numeric - paid.amount - coalesce(old.amount, 0),
           'released', paid.n, 'expected', due.n, 'complete', old.amount is not null or paid.n >= due.n)
    from p, paid, old, due
$$;
revoke all on function _payroll_final_due(uuid, date), _pay_schedule_gap(text, int, text), payroll_on_final_pay(bigint) from public, anon, authenticated;

do $$
declare def text; a text;
begin
  select replace(pg_get_functiondef('assign_pay_group(uuid, text)'::regprocedure), E'\r', '') into def;
  a := $x$  update payroll_people set pay_group = p_group where person = p_person;$x$;
  if position(a in def) = 0 then raise exception 'payroll: assign_pay_group changed; update this migration'; end if;
  execute replace(def, a, $x$  if exists (select 1 from payroll_people p join pay_groups g on g.id = p_group where p.person = p_person and p.pay_type = 'Salaried' and _pay_schedule_gap(p.pay_schedule, p.checks, g.frequency) is not null) then
    return refuse('payroll.setup', (select _pay_schedule_gap(p.pay_schedule, p.checks, g.frequency) from payroll_people p join pay_groups g on g.id = p_group where p.person = p_person), p_group);
  end if;
$x$ || a);

  select replace(pg_get_functiondef('_payroll_build(text)'::regprocedure), E'\r', '') into def;
  a := $x$varpct numeric :=$x$;
  if position(a in def) = 0 then raise exception 'payroll: _payroll_build changed; update this migration'; end if;
  def := replace(def, a, 'fin jsonb; ' || a);
  a := $x$or (ends is not null and ends >= r.pay_date - 31)$x$;
  if position(a in def) = 0 then raise exception 'payroll: _payroll_build changed; update this migration'; end if;
  def := replace(def, a, a || $x$
                   or (final_pay is not null and (_payroll_final_due(person, r.pay_date) ->> 'due')::numeric > 0)$x$);
  a := $x$and (first_check is null or first_check <= r.pay_date)$x$;
  if position(a in def) = 0 then raise exception 'payroll: _payroll_build changed; update this migration'; end if;
  def := replace(def, a, $x$and (first_check is null or first_check <= r.pay_date or (final_pay is not null and ends <= r.pay_date))$x$);
  a := $x$    if pp.pay_type = 'Salaried' and coalesce(pp.check_amount, 0) > 0 and n_paid < coalesce(pp.checks, n_paid + 1) then$x$;
  if position(a in def) = 0 then raise exception 'payroll: _payroll_build changed; update this migration'; end if;
  def := replace(def, a, $x$    fin := case when pp.final_pay is not null and pp.ends <= r.pay_date then _payroll_final_due(pp.person, r.pay_date) end;
    if fin is not null then
      -- the last check: the days worked, less what was paid (0324)
      if (fin ->> 'due')::numeric > 0 then
        insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
          values (p_run, pp.person, 'earning', 'REG', (fin ->> 'due')::numeric, pp.account, fin || jsonb_build_object('final', true, 'trace', pp.trace),
                  format('Last check: %s days worked earned %s, less %s already paid (last day %s, event %s).', fin ->> 'days', to_char((fin ->> 'earned')::numeric, 'FM$999,990.00'),
                         to_char((fin ->> 'paid')::numeric, 'FM$999,990.00'), to_char(pp.ends, 'FMMon FMDD'), pp.trace));
        perform _payroll_split_regular(p_run, pp.person, r.pay_date);
        if not (fin ->> 'complete')::boolean then
          insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'final_check', true,
            format('Payroll has released %s of the %s checks due before this last one, so what is still owed can''t be worked out. Release the earlier run first, or enter what the old system paid on this contract with the year-to-date balances, code CONTRACT_PAID.', fin ->> 'released', fin ->> 'expected'));
        end if;
      elsif (fin ->> 'due')::numeric < 0 then
        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'overpaid', false,
          format('Paid %s more than was earned: %s days worked earned %s, and %s was paid. Nothing is taken back here; the district decides how it is settled.', to_char(-(fin ->> 'due')::numeric, 'FM$999,990.00'),
                 fin ->> 'days', to_char((fin ->> 'earned')::numeric, 'FM$999,990.00'), to_char((fin ->> 'paid')::numeric, 'FM$999,990.00')));
      end if;
    elsif$x$ || substr(a, 7));
  a := $x$    if pp.status = 'Ended' then$x$;
  if position(a in def) = 0 then raise exception 'payroll: _payroll_build changed; update this migration'; end if;
  def := replace(def, a, $x$    if r.kind = 'regular' and pp.pay_type = 'Salaried' and fin is null and _pay_schedule_gap(pp.pay_schedule, pp.checks, g.frequency) is not null then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'pay_schedule', true, _pay_schedule_gap(pp.pay_schedule, pp.checks, g.frequency));
    end if;
    if pp.status = 'Ended' and coalesce(pp.ends <= r.pay_date, true) then$x$);
  a := $x$format('Employment ended %s: this is a final check.', pp.ends)$x$;
  if position(a in def) = 0 then raise exception 'payroll: _payroll_build changed; update this migration'; end if;
  def := replace(def, a, $x$format('Employment ended %s%s', to_char(pp.ends, 'FMMon FMDD, YYYY'), case when fin is null and pp.pay_type = 'Salaried'
        then '. HR sent no count of the days worked, so check the amount.' when coalesce((fin ->> 'due')::numeric, 1) > 0 then ': this is a final check.' else '. Their regular pay is settled.' end)$x$);
  execute def;

  -- A run built before HR said the person left, or before another run paid them, is built again
  select replace(pg_get_functiondef('_payroll_run_stale(text)'::regprocedure), E'\r', '') into def;
  a := $x$         union select l.person from pay_run_lines l where l.run = p_run and l.code = 'DOCK'$x$;
  if position(a in def) = 0 then raise exception 'payroll: _payroll_run_stale changed; update this migration'; end if;
  execute replace(def, a, $x$         union select l.person from pay_run_lines l join payroll_people w on w.person = l.person join pay_runs x on x.id = l.run
                where l.run = p_run and l.code = 'REG' and l.inputs ? 'check_no' and w.final_pay is not null and w.ends <= x.pay_date
         union select l.person from pay_run_lines l join pay_runs x on x.id = l.run where l.run = p_run and l.code = 'REG' and l.inputs ? 'final'
                group by l.person, x.pay_date having sum(l.amount) is distinct from (_payroll_final_due(l.person, x.pay_date) ->> 'due')::numeric
$x$ || a);
end $$;

-- ------------------------------------------------------------------ once: what HR's earlier notices did not say
update payroll_people p set pay_schedule = x.schedule
  from (select distinct on (r.person) r.person, _hr_pay_schedule(r.calendar) as schedule from pay_rates r where r.status = 'Approved' and r.pay_type = 'Salaried' order by r.person, r.approved_at desc) x
 where x.person = p.person and p.pay_type = 'Salaried';
update payroll_people p set final_pay = _hr_final_pay(p.person, p.ends) where p.status = 'Ended' and p.pay_type = 'Salaried' and p.ends >= current_date - 31;

update import_kinds set columns = replace(columns::text, 'A deduction code or one of K12 Stack''s codes."', 'A deduction code or one of K12 Stack''s codes. CONTRACT_PAID is the regular pay already paid on this year''s contract, for someone who leaves."')::jsonb
 where kind = 'payroll_ytd';

select _hand_functions_to_app();
