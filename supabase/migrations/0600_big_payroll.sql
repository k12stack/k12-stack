-- 0600: a pay run for a big district (docs/work-orders/2026-12-23-erp-office-speed.md).
-- The arithmetic of a paycheck does not change here: the same function builds the same lines. What changes is how the
-- rows are found. Each person's deductions, hours, days docked, W-4 and past checks were read by going through the
-- whole table, so a run got slower with the square of the head count and stopped at the 8 second limit near 600 people.

create index if not exists person_deductions_person on person_deductions (person);
create index if not exists pay_hours_person on pay_hours (person);
create index if not exists pay_adjustments_person on pay_adjustments (person);
create index if not exists pay_docks_person on pay_docks (person);
create index if not exists withholding_orders_person on withholding_orders (person);
create index if not exists tax_elections_person on tax_elections (person, effective desc);
create index if not exists payroll_ytd_opening_employee on payroll_ytd_opening (employee_id, tax_year, code);
create index if not exists pay_run_lines_person_code on pay_run_lines (person, code);
create index if not exists paychecks_person on paychecks (person, pay_date desc);
create index if not exists paychecks_run on paychecks (run, person);
create index if not exists payroll_liabilities_paycheck on payroll_liabilities (paycheck);
create index if not exists payroll_liabilities_run on payroll_liabilities (run);
create index if not exists payroll_people_group on payroll_people (org_id, pay_group);
create index if not exists payroll_people_person on payroll_people (person);

-- A block of check numbers taken at once, so a run of thousands does not rewrite the same counter row for each person.
create function _take_payment_numbers(p_bank_account uuid, p_count int) returns bigint language plpgsql security definer set search_path = public as $$
declare first_no bigint;
begin
  if coalesce(p_count, 0) < 1 then return null; end if;
  first_no := _next_payment_number(p_bank_account);
  update payment_numbers set next_number = next_number + p_count - 1 where bank_account = coalesce(p_bank_account::text, 'none');
  return first_no;
end $$;
revoke all on function _take_payment_numbers(uuid, int) from public, anon, authenticated;

-- What a released run owes to others: taxes, TRS and each payee. The whole run is joined at once, so nested loops are off.
create function _payroll_owed_lines(p_run text) returns void language sql security definer set search_path = public set enable_nestloop = off set jit = off as $$
  insert into payroll_liabilities (run, paycheck, code, payee, amount)
    select p_run, c.id, l.code, coalesce((select name from records where id = d.payee), case when l.code in ('FIT', 'SS', 'MED', 'SS_ER', 'MED_ER') then 'Federal taxes' when l.code like 'TRS%' then 'TRS' else l.code end), l.amount
      from pay_run_lines l join paychecks c on c.run = l.run and c.person = l.person left join deduction_codes d on d.code = l.code
     where l.run = p_run and l.kind in ('deduction', 'tax', 'employer')
     order by l.person;
$$;
revoke all on function _payroll_owed_lines(text) from public, anon, authenticated;

-- Paying a run: the same steps, with the account check, the check numbers and what is owed to others done once for the run.
-- Each change names the exact words it replaces, so it fails rather than guess if the function has moved on (as 0524 does).
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0600: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

do $do$ begin
  perform pg_temp.swap('release_pay_run(text)', 'n int := 0; bad text;', 'n int := 0; bad text; first_no bigint;');
  perform pg_temp.swap('release_pay_run(text)', $x$from pay_run_lines l join payroll_people w on w.person = l.person
   where l.run = p_run and (select data -> 'fasrg' ->> 'fund' from records where id = coalesce(l.account, w.account)) is null;$x$,
    $x$from pay_run_lines l join payroll_people w on w.person = l.person
    left join records acct on acct.id = coalesce(l.account, w.account)
   where l.run = p_run and acct.data -> 'fasrg' ->> 'fund' is null;$x$);
  perform pg_temp.swap('release_pay_run(text)', $x$  for pp in select l.person, sum(amount)$x$, $x$  first_no := _take_payment_numbers(null, (select count(distinct person)::int from pay_run_lines where run = p_run));
  for pp in select l.person, sum(amount)$x$);
  perform pg_temp.swap('release_pay_run(text)', '_next_payment_number(null), r.pay_date)', 'first_no + n, r.pay_date)');
  perform pg_temp.swap('release_pay_run(text)', $x$    insert into payroll_liabilities (run, paycheck, code, payee, amount)
      select p_run, pc, l.code, coalesce((select name from records where id = d.payee), case when l.code in ('FIT', 'SS', 'MED', 'SS_ER', 'MED_ER') then 'Federal taxes' when l.code like 'TRS%' then 'TRS' else l.code end), l.amount
        from pay_run_lines l left join deduction_codes d on d.code = l.code
       where l.run = p_run and l.person = pp.person and l.kind in ('deduction', 'tax', 'employer');
$x$, '');
  perform pg_temp.swap('release_pay_run(text)', $x$    n := n + 1;
  end loop;
$x$, $x$    n := n + 1;
  end loop;
  perform _payroll_owed_lines(p_run);
$x$);
end $do$;

-- A big run may take longer than an ordinary screen is allowed. The planner is told to use the indexes above: a table that
-- was small when the server first planned these reads is not small halfway through a run.
alter function draft_pay_run(text, date, text) set statement_timeout = '90s';
alter function submit_pay_run(text) set statement_timeout = '90s';
alter function _payroll_build(text) set enable_seqscan = off;
alter function _payroll_build(text) set jit = off;
alter function release_pay_run(text) set statement_timeout = '90s';
alter function release_pay_run(text) set enable_seqscan = off;
alter function release_pay_run(text) set jit = off;

select _hand_functions_to_app();
