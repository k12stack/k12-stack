-- 0603: pay earned and not yet paid, and figures that tie (docs/work-orders/2026-12-23-erp-office-speed.md).
--   * A contract paid over twelve months is earned in ten. At a fiscal year end the part worked and not yet paid is owed to
--     staff and belongs in that year. This works it out for each person and drafts the entry and the one that takes it back.
--   * Payroll's checks, what it owes others and the books are put side by side, so a difference is found before a form is.
--   * The figures a quarterly return and a W-2 are checked against. They are figures only: nothing is filed from here, and
--     no Social Security number is held.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0603: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ the days of a contract
-- HR says which days a calendar works, in the event it already sends. Payroll keeps them; it never reads an HR table.
do $do$ begin
  perform pg_temp.swap('save_work_calendar(text, text, text, date, date, date[], date, date[], text)', '''contract_days'', nd, ''checks'', np, ''pay_dates'',',
    '''contract_days'', nd, ''checks'', np, ''workdays'', (select jsonb_agg(day order by day) from calendar_workdays where calendar = cid), ''pay_dates'',');
end $do$;
alter table payroll_people add column contract_amount numeric(12,2), add column calendar text, add column school_year text, add column pay_from date;

create table payroll_calendars (code text not null, school_year text not null, days date[] not null, updated_at timestamptz not null default now());
select _org_table('payroll_calendars');
alter table payroll_calendars add primary key (org_id, code, school_year);
create policy payroll_staff on payroll_calendars for select to authenticated using ((select payroll_staff()));
grant select on payroll_calendars to authenticated;

create function payroll_on_calendar(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare p jsonb;
begin
  select payload into p from events where id = p_event;
  if jsonb_typeof(p -> 'workdays') is distinct from 'array' then return; end if;
  insert into payroll_calendars (code, school_year, days) values (p ->> 'code', p ->> 'school_year', array(select d::date from jsonb_array_elements_text(p -> 'workdays') d order by 1))
    on conflict (org_id, code, school_year) do update set days = excluded.days, updated_at = now();
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values ('payroll', 'people.calendar.saved', 'Payroll: the days a contract works, to know what is earned and not yet paid', 'payroll_on_calendar')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- Once, for calendars and pay rates that were sent before this: what the events would have carried
insert into payroll_calendars (org_id, code, school_year, days)
  select c.org_id, c.code, c.school_year, array_agg(w.day order by w.day) from work_calendars c join calendar_workdays w on w.calendar = c.id group by 1, 2, 3;
update payroll_people p set contract_amount = (e.payload ->> 'contract_amount')::numeric, calendar = e.payload ->> 'calendar', school_year = e.payload ->> 'school_year', pay_from = (e.payload ->> 'effective')::date
  from events e where e.id = p.trace and e.name = 'people.pay_rate.approved';

-- ------------------------------------------------------------------ next year's pay waits its turn
-- HR approves next year's pay, or a raise, before its first payday. Payroll used to take it at once, and because a check is
-- only paid from the new pay's first payday on, everyone approved early was left out of every run until then. The new pay
-- now waits here and is used by the first run on or after its first payday; until then the pay in effect goes on.
create table payroll_next_pay (person uuid not null references people(id) on delete cascade deferrable, first_check date not null, event bigint not null, pay jsonb not null, sent_at timestamptz not null default now());
select _org_table('payroll_next_pay');
alter table payroll_next_pay add primary key (org_id, person, first_check);
create policy payroll_staff on payroll_next_pay for select to authenticated using ((select payroll_staff()));
grant select on payroll_next_pay to authenticated;

create or replace function payroll_on_pay_rate(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb; had payroll_people; pay jsonb; who uuid; fc date;
begin
  select * into e from events where id = p_event; p := e.payload; who := (p ->> 'person')::uuid; fc := (p ->> 'first_check')::date;
  perform _payroll_person(who);
  select * into had from payroll_people where person = who;
  pay := jsonb_build_object('employee_id', coalesce(p ->> 'employee_id', had.employee_id), 'pay_type', p ->> 'pay_type', 'check_amount', p -> 'check_amount', 'checks', p -> 'checks', 'pay_schedule', p ->> 'pay_schedule',
    'hourly_rate', p -> 'hourly_rate', 'daily_rate', p -> 'daily_rate', 'from_file', false, 'first_check', fc, 'last_check', p -> 'last_check', 'account', coalesce(p ->> 'account', had.account::text),
    'contract_amount', p -> 'contract_amount', 'calendar', p ->> 'calendar', 'school_year', p ->> 'school_year', 'pay_from', p ->> 'effective', 'trace', p_event);
  if had.pay_type = 'Salaried' and had.check_amount > 0 and had.status = 'Active' and fc > current_date and fc > coalesce(had.first_check, '-infinity') then
    insert into payroll_next_pay (person, first_check, event, pay) values (who, fc, p_event, pay) on conflict (org_id, person, first_check) do update set event = excluded.event, pay = excluded.pay, sent_at = now();
  else
    delete from payroll_next_pay where person = who and first_check <= fc;
    perform _payroll_set_pay(who, pay);
  end if;
end $$;

create function _payroll_set_pay(p_person uuid, p_pay jsonb) returns void language sql security definer set search_path = public as $$
  update payroll_people p set (employee_id, pay_type, check_amount, checks, pay_schedule, hourly_rate, daily_rate, from_file, first_check, last_check, account, contract_amount, calendar, school_year, pay_from, trace, updated_at)
    = (select n.employee_id, n.pay_type, n.check_amount, n.checks, n.pay_schedule, n.hourly_rate, n.daily_rate, n.from_file, n.first_check, n.last_check, n.account, n.contract_amount, n.calendar, n.school_year, n.pay_from, n.trace, now()
         from jsonb_populate_record(p, p_pay) n)
   where p.person = p_person $$;

-- Who is paid on a date, at the pay in effect that day
create function _payroll_people_on(p_date date) returns setof payroll_people language sql stable security definer set search_path = public set jit = off as $$
  select (case when n.pay is null then p else jsonb_populate_record(p, n.pay) end).* from payroll_people p
    left join (select distinct on (person) person, pay from payroll_next_pay where first_check <= p_date order by person, first_check desc) n on n.person = p.person $$;

-- Once a run has paid someone at their new pay, it is their pay
create function _payroll_next_pay_taken(p_run text) returns void language plpgsql security definer set search_path = public as $$
declare n record;
begin
  for n in select distinct on (x.person) x.person, x.first_check, x.pay from payroll_next_pay x join pay_runs r on r.id = p_run
            where x.first_check <= r.pay_date and exists (select 1 from pay_run_lines l where l.run = p_run and l.person = x.person) order by x.person, x.first_check desc loop
    perform _payroll_set_pay(n.person, n.pay);
    delete from payroll_next_pay where person = n.person and first_check <= n.first_check;
  end loop;
end $$;
do $do$ begin
  perform pg_temp.swap('_payroll_build(text, uuid)', 'for pp in select * from payroll_people where', 'for pp in select * from _payroll_people_on(r.pay_date) payroll_people where');
  perform pg_temp.swap('release_pay_run(text)', '  perform _payroll_owed_lines(p_run);', '  perform _payroll_owed_lines(p_run);
  perform _payroll_next_pay_taken(p_run);');
end $do$;

-- ------------------------------------------------------------------ earned and not yet paid
do $do$ begin
  perform pg_temp.swap('control_object(text)', 'when ''accrual'' then ''2210''', 'when ''accrual'' then ''2210'' when ''wages'' then ''2160''');
  perform pg_temp.swap('control_account(text, text)', 'when ''accrual'' then ''Accrued expenditures''', 'when ''accrual'' then ''Accrued expenditures''
                           when ''wages'' then ''Accrued wages payable''');   -- object 2160, FASRG v20 A.4.2 (0091)
end $do$;

-- What each salaried person on a contract has earned by a day, and been paid. A day's part of the contract is the contract
-- over its days. The district's share is estimated at the rate on their last check.
create function _summer_pay(p_as_of date) returns table (person uuid, account uuid, days int, of_days int, contract numeric, earned numeric, paid numeric, owed numeric, share numeric)
language sql stable security definer set search_path = public set jit = off as $$
  with p as (select w.person, w.employee_id, w.account, w.contract_amount, w.first_check, w.pay_from,
                    (select count(*)::int from unnest(c.days) d where d >= w.pay_from) as of_days, (select count(*)::int from unnest(c.days) d where d >= w.pay_from and d <= p_as_of) as days
               from payroll_people w join payroll_calendars c on c.code = w.calendar and c.school_year = w.school_year
              where w.status = 'Active' and w.pay_type = 'Salaried' and w.contract_amount > 0 and w.pay_from <= p_as_of),
       paid as materialized (select l.person, x.pay_date, sum(l.amount) as amount from pay_run_lines l join pay_runs x on x.id = l.run
               where l.code = 'REG' and l.kind = 'earning' and l.inputs ? 'check_no' and x.status = 'Released' and x.pay_date <= p_as_of
                 and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided') group by 1, 2),
       last_ as materialized (select distinct on (c.person) c.person, c.run, c.gross from paychecks c where c.status = 'Issued' order by c.person, c.pay_date desc, c.number desc),
       top as materialized (select l.person, sum(l.amount) / nullif(max(z.gross), 0) as rate from last_ z join pay_run_lines l on l.run = z.run and l.person = z.person and l.kind = 'employer' group by 1),
       y as (select p.*, round(p.contract_amount * p.days / nullif(p.of_days, 0), 2) as earned,
                    coalesce((select sum(q.amount) from paid q where q.person = p.person and q.pay_date >= p.first_check), 0)
                      + coalesce((select sum(o.amount) from payroll_ytd_opening o where o.employee_id = p.employee_id and o.code = 'CONTRACT_PAID' and o.tax_year >= extract(year from p.first_check)), 0) as paid from p)
  select y.person, y.account, y.days, y.of_days, y.contract_amount, y.earned, y.paid, y.earned - y.paid, round(greatest(y.earned - y.paid, 0) * coalesce(t.rate, 0), 2)
    from y left join top t on t.person = y.person where y.earned is not null $$;

-- Payroll sees each person; Finance sees the accounts, with no names
create function summer_pay_owed(p_as_of date, p_q text default null, p_offset int default 0) returns jsonb language plpgsql stable security definer set search_path = public set statement_timeout = '30s' as $$
declare me uuid := current_person_id();
begin
  if not (payroll_staff() or finance_staff()) then return jsonb_build_object('allowed', false, 'reason', 'Payroll and the business office see this.'); end if;
  if p_as_of is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the day to work it out for, like the last day of the fiscal year.'); end if;
  return (with s as materialized (select * from _summer_pay(p_as_of)),
    a as (select coalesce(r.data -> 'fasrg' ->> 'fund', '') as fund, r.key, r.name, sum(s.owed) as pay, sum(s.share) as share, count(*) as people from s left join records r on r.id = s.account where s.owed > 0 group by 1, 2, 3),
    f as (select s.*, _payroll_name(s.person) as name from s where payroll_staff() and s.owed <> 0),
    g as (select * from f where nullif(trim(p_q), '') is null or lower(name) like '%' || lower(trim(p_q)) || '%')
    select jsonb_build_object('allowed', true, 'as_of', p_as_of, 'people', (select count(*) from s where owed > 0), 'pay', (select coalesce(sum(pay), 0) from a), 'share', (select coalesce(sum(share), 0) from a),
      'ahead', (select jsonb_build_object('people', count(*), 'amount', coalesce(-sum(owed), 0)) from s where owed < 0),
      'no_calendar', (select count(*) from payroll_people w where w.status = 'Active' and w.pay_type = 'Salaried' and coalesce(w.check_amount, 0) > 0
                        and not exists (select 1 from payroll_calendars c where c.code = w.calendar and c.school_year = w.school_year)),
      'accounts', (select coalesce(jsonb_agg(to_jsonb(a) order by a.key), '[]') from a),
      'names', payroll_staff(), 'total', (select count(*) from g),
      'staff', (select coalesce(jsonb_agg(to_jsonb(p) - 'account'), '[]') from (select * from g order by owed desc, name limit 50 offset greatest(coalesce(p_offset, 0), 0)) p),
      'entries', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'status', e.status, 'date', e.entry_date) order by e.id), '[]') from journal_entries e where e.source = 'summer_pay:' || p_as_of and e.status <> 'Void'),
      'may_draft', check_authority(me, 'finance.journal.enter', dept_for('accounts_payable')) is null));
end $$;

-- Two drafts: the pay and the district's share into that year, and the same thing taken back the next day, because the summer
-- checks charge the accounts again when they are paid. Someone else posts each one, as any entry.
create function draft_summer_pay(p_as_of date) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '30s' as $$
declare a jsonb; r1 jsonb; r2 jsonb; fwd jsonb; back jsonb; src text := 'summer_pay:' || p_as_of;
begin
  a := authorize('finance.journal.enter', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_as_of is null then return refuse('finance.journal.enter', 'No day is chosen. Choose the day to work it out for.'); end if;
  if exists (select 1 from journal_entries where source = src and status in ('Draft', 'Posted')) then
    return refuse('finance.journal.enter', format('The entry for %s is already drafted or posted. Look for it on the Journal screen.', to_char(p_as_of, 'FMMon FMDD, YYYY')), src); end if;
  if exists (select 1 from _summer_pay(p_as_of) s left join records r on r.id = s.account where s.owed > 0 and r.data -> 'fasrg' ->> 'fund' is null) then
    return refuse('finance.journal.enter', 'Someone owed pay has no account with a fund. HR sets the position''s account first.'); end if;
  -- a fund that has never owed wages gets its account first, so the entry below can name it
  perform control_account('wages', f.fund), control_account('accrual', f.fund) from (select distinct r.data -> 'fasrg' ->> 'fund' as fund from _summer_pay(p_as_of) s join records r on r.id = s.account where s.owed > 0) f;
  with x as (select s.account, r.key, r.data -> 'fasrg' ->> 'fund' as fund, sum(s.owed) as pay, sum(s.share) as share from _summer_pay(p_as_of) s join records r on r.id = s.account where s.owed > 0 group by 1, 2, 3),
       l as (select 1 as o, key, pay + share as dr, 0::numeric as cr, 'Pay earned and not yet paid, with the district''s share' as memo from x
             union all select 2, (select key from records where id = control_account('wages', fund)), 0, sum(pay), 'Owed to staff' from x group by fund
             union all select 3, (select key from records where id = control_account('accrual', fund)), 0, sum(share), 'The district''s share, at the rate on each last check' from x group by fund having sum(share) > 0)
  select jsonb_agg(jsonb_build_object('account', key, 'debit', dr, 'credit', cr, 'memo', memo) order by o, key), jsonb_agg(jsonb_build_object('account', key, 'debit', cr, 'credit', dr, 'memo', memo) order by o, key) into fwd, back from l;
  if fwd is null then return refuse('finance.journal.enter', 'Nobody on a contract has earned more than they were paid by that day, so there is nothing to record. Check the day, and that contracts are on Payroll setup.'); end if;
  r1 := create_journal_entry(p_as_of, format('Pay earned through %s and not yet paid', to_char(p_as_of, 'FMMon FMDD, YYYY')), fwd, src);
  if not (r1 ->> 'allowed')::boolean then return r1; end if;
  r2 := create_journal_entry(p_as_of + 1, format('Takes back %s, because the summer checks charge these accounts again', r1 ->> 'id'), back, 'summer_pay_back:' || p_as_of);
  return a || jsonb_build_object('id', r1 ->> 'id', 'back', r2 ->> 'id', 'balanced', (r1 ->> 'balanced')::boolean and (r2 ->> 'balanced')::boolean, 'period_closed', r1 -> 'period_closed');
end $$;

-- ------------------------------------------------------------------ figures that tie
create function payroll_check_figures(p_from date, p_to date) returns jsonb language plpgsql stable security definer set search_path = public set jit = off set statement_timeout = '30s' as $$
declare out_ jsonb;
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  if p_from is null or p_to is null or p_to < p_from then return jsonb_build_object('allowed', false, 'reason', 'Choose the first and the last pay date.'); end if;
  with runs as materialized (select id, entry from pay_runs where status = 'Released' and pay_date between p_from and p_to),
       ln as materialized (select l.* from pay_run_lines l join runs r on r.id = l.run where not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')),
       t as (select coalesce(sum(amount) filter (where kind = 'earning'), 0) as gross, coalesce(sum(amount) filter (where kind = 'employer'), 0) as share,
                    coalesce(sum(amount) filter (where kind in ('tax', 'deduction')), 0) as held, count(distinct person) as people from ln),
       ck as (select coalesce(sum(c.net), 0) as net, count(*) as n from paychecks c join runs r on r.id = c.run where c.status = 'Issued'),
       ow as (select coalesce(sum(x.amount), 0) as owed from payroll_liabilities x join runs r on r.id = x.run where x.status <> 'Voided'),
       -- the entries of these runs, and the ones that took back a voided check of them
       bk as (select coalesce(sum(j.debit - j.credit) filter (where j.memo = 'Pay and the district''s share'), 0) as cost, coalesce(sum(j.credit - j.debit) filter (where j.memo = 'Net pay'), 0) as net,
                     coalesce(sum(j.credit - j.debit) filter (where j.memo = 'Withheld and owed'), 0) as owed
                from journal_lines j join journal_entries e on e.id = j.entry
               where e.status in ('Posted', 'Reversed') and (e.id in (select entry from runs) or e.source in (select c.id from paychecks c join runs r on r.id = c.run where c.status = 'Voided'))),
       tr as (select l.person, sum(l.amount) as trs from ln l where l.code = 'TRS' group by 1),
       w as (select coalesce(sum((l.inputs ->> 'wage')::numeric) filter (where l.code = 'MED'), 0) as med_wage, coalesce(sum(l.amount) filter (where l.code in ('MED', 'MED_ER')), 0) as med_tax,
                    coalesce(sum((l.inputs ->> 'ss_wage')::numeric) filter (where l.code = 'SS'), 0) as ss_wage, coalesce(sum(l.amount) filter (where l.code in ('SS', 'SS_ER')), 0) as ss_tax,
                    coalesce(sum((l.inputs ->> 'addl_wage')::numeric) filter (where l.code = 'MED'), 0) as addl_wage, coalesce(sum((l.inputs ->> 'addl')::numeric) filter (where l.code = 'MED'), 0) as addl_tax,
                    coalesce(sum(l.amount) filter (where l.code = 'FIT'), 0) as fit, max((l.inputs ->> 'medicare_rate')::numeric) filter (where l.code = 'MED') as med_rate,
                    max((l.inputs ->> 'ss_rate')::numeric) filter (where l.code = 'SS') as ss_rate,
                    coalesce(sum((l.inputs ->> 'wage')::numeric) filter (where l.code = 'TRS'), 0) as trs_wage, coalesce(sum(l.amount) filter (where l.code = 'TRS'), 0) as trs, coalesce(sum(l.amount) filter (where l.code = 'TRS_CARE'), 0) as care,
                    coalesce(sum(l.amount) filter (where l.code = 'TRS_ER'), 0) as trs_er, coalesce(sum(l.amount) filter (where l.code = 'TRS_CARE_ER'), 0) as care_er from ln l),
       fit as (select coalesce(sum(l.amount) filter (where l.kind = 'earning' and e.federal_taxable is distinct from false), 0) - coalesce(sum(l.amount) filter (where l.kind = 'deduction' and d.reduces_federal), 0) - coalesce((select sum(trs) from tr), 0) as wage
                 from ln l left join earning_codes e on e.code = l.code left join deduction_codes d on d.code = l.code)
  select jsonb_build_object('allowed', true, 'from', p_from, 'to', p_to, 'runs', (select count(*) from runs), 'people', t.people,
    'ties', jsonb_build_array(
      jsonb_build_object('name', 'Pay and the district''s share', 'payroll', t.gross + t.share, 'books', bk.cost, 'difference', t.gross + t.share - bk.cost, 'why', 'Every earning line and the district''s share, against what the runs charged to accounts.'),
      jsonb_build_object('name', 'Net pay', 'payroll', ck.net, 'books', bk.net, 'difference', ck.net - bk.net, 'why', 'The paychecks still good, against the cash the runs took.'),
      jsonb_build_object('name', 'Checks add up', 'payroll', t.gross - t.held, 'books', ck.net, 'difference', t.gross - t.held - ck.net, 'why', 'Gross less what was withheld, against the paychecks themselves.'),
      jsonb_build_object('name', 'Owed to others', 'payroll', t.held + t.share, 'books', bk.owed, 'difference', t.held + t.share - bk.owed, 'why', 'Taxes, TRS and deductions, against what the runs put in accounts payable.'),
      jsonb_build_object('name', 'Owed to others, listed', 'payroll', t.held + t.share, 'books', ow.owed, 'difference', t.held + t.share - ow.owed, 'why', 'The same amount, against the list on What is owed.')),
    'federal', jsonb_build_array(
      jsonb_build_object('name', 'Wages for federal income tax', 'wage', fit.wage, 'tax', w.fit),
      jsonb_build_object('name', 'Social Security, both halves', 'wage', w.ss_wage, 'tax', w.ss_tax, 'expected', round(w.ss_wage * coalesce(w.ss_rate, 0) * 2, 2)),
      jsonb_build_object('name', 'Medicare, both halves', 'wage', w.med_wage, 'tax', w.med_tax - w.addl_tax, 'expected', round(w.med_wage * coalesce(w.med_rate, 0) * 2, 2)),
      jsonb_build_object('name', 'Additional Medicare', 'wage', w.addl_wage, 'tax', w.addl_tax)),
    'trs', jsonb_build_object('wage', w.trs_wage, 'member', w.trs, 'member_care', w.care, 'employer', w.trs_er, 'employer_care', w.care_er),
    'before', exists (select 1 from payroll_ytd_opening where tax_year between extract(year from p_from) and extract(year from p_to)),
    'note', 'Figures to check a form against. Nothing is filed from here. A few cents between the two tax columns is rounding on each check.')
    into out_ from t, ck, ow, bk, w, fit;
  return out_;
end $$;

-- The same figures for each person for a year, to check against their W-2. No Social Security number is held or shown.
create function w2_check(p_year int, p_q text default null, p_offset int default 0) returns jsonb language plpgsql stable security definer set search_path = public set jit = off set statement_timeout = '30s' as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return (with ln as materialized (select l.* from pay_run_lines l join pay_runs x on x.id = l.run where x.status = 'Released' and extract(year from x.pay_date) = p_year
              and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')),
    f as (select l.person, coalesce(sum(l.amount) filter (where l.kind = 'earning'), 0) as gross,
              coalesce(sum(l.amount) filter (where l.kind = 'earning' and e.federal_taxable is distinct from false), 0) - coalesce(sum(l.amount) filter (where (l.kind = 'deduction' and d.reduces_federal) or l.code = 'TRS'), 0) as wages,
              coalesce(sum(l.amount) filter (where l.code = 'FIT'), 0) as fit, coalesce(sum((l.inputs ->> 'ss_wage')::numeric) filter (where l.code = 'SS'), 0) as ss_wages, coalesce(sum(l.amount) filter (where l.code = 'SS'), 0) as ss,
              coalesce(sum((l.inputs ->> 'wage')::numeric) filter (where l.code = 'MED'), 0) as med_wages, coalesce(sum(l.amount) filter (where l.code = 'MED'), 0) as med, coalesce(sum(l.amount) filter (where l.code = 'TRS'), 0) as trs
           from ln l left join earning_codes e on e.code = l.code left join deduction_codes d on d.code = l.code group by 1),
    g as (select f.*, _payroll_name(f.person) as name, w.employee_id, exists (select 1 from payroll_ytd_opening o where o.employee_id = w.employee_id and o.tax_year = p_year) as before
            from f left join payroll_people w on w.person = f.person),
    h as (select * from g where nullif(trim(p_q), '') is null or lower(name) like '%' || lower(trim(p_q)) || '%' or employee_id = trim(p_q))
    select jsonb_build_object('allowed', true, 'year', p_year, 'total', (select count(*) from h),
      'sums', (select jsonb_build_object('people', count(*), 'gross', coalesce(sum(gross), 0), 'wages', coalesce(sum(wages), 0), 'fit', coalesce(sum(fit), 0), 'ss_wages', coalesce(sum(ss_wages), 0), 'ss', coalesce(sum(ss), 0),
                 'med_wages', coalesce(sum(med_wages), 0), 'med', coalesce(sum(med), 0), 'trs', coalesce(sum(trs), 0)) from f),
      'people', (select coalesce(jsonb_agg(to_jsonb(p)), '[]') from (select * from h order by name, person limit 50 offset greatest(coalesce(p_offset, 0), 0)) p)));
end $$;

select _hand_functions_to_app();
