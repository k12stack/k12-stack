-- 0139 BF-27 and BF-28: leases and subscriptions (schedule only), and debt service.
--
-- BF-27. V-10 (GASB 87 and 96 summaries confirmed by an accountant) is not supplied. So this keeps each lease or
-- subscription's terms and builds its payment schedule, and posts no amortization, liability or right-to-use entry.
-- Every screen showing them says LEGAL REVIEW REQUIRED.
--
-- BF-28. No source needed. Bond series belong to Project Management: Finance hears capital.bonds.sold (never reads its
-- tables) and opens a debt issue for it. Finance adds the debt service schedule, the district picks its own debt service
-- fund and accounts from its chart, payments post from that fund's cash, and the outstanding debt report reads the
-- schedule. A debt issue can also be entered by hand, so this works with Project Management off.

-- ------------------------------------------------------------------ BF-27 leases and subscriptions
create table leases (
  id          text not null check (id ~ '^[A-Z0-9-]{2,24}$'),
  kind        text not null check (kind in ('Lease', 'Subscription')),
  what        text not null check (length(trim(what)) > 0),
  vendor      uuid references records(id),
  account     uuid references records(id),         -- where the payments are coded
  starts      date not null,
  ends        date not null check (ends >= starts),
  payment     numeric(14,2) not null check (payment > 0),
  frequency   text not null check (frequency in ('Monthly', 'Quarterly', 'Annually')),
  contract    uuid references records(id),
  saved_by    uuid references people(id),
  saved_at    timestamptz not null default now()
);
select _org_table('leases');
select _legal_hold_guard_on('leases');
alter table leases add primary key (org_id, id);
create policy leases_staff on leases for select to authenticated using ((select finance_staff()));

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('finance.lease.manage', 'Specialist', 'Accounts Payable: keep lease and subscription terms and schedules'),
  ('finance.debt.manage', 'Specialist', 'Accounts Payable: keep debt service schedules'),
  ('finance.debt.pay', 'Manager', 'Accounts Payable: pay debt service from the debt service fund')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

create or replace function save_lease(p_id text, p_kind text, p_what text, p_vendor_key text, p_account_key text, p_starts date, p_ends date,
                                      p_payment numeric, p_frequency text, p_contract_key text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('finance.lease.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(upper(trim(p_id)), '') !~ '^[A-Z0-9-]{2,24}$' or p_kind not in ('Lease', 'Subscription') or coalesce(trim(p_what), '') = ''
     or p_starts is null or p_ends is null or p_ends < p_starts or coalesce(p_payment, 0) <= 0 or p_frequency not in ('Monthly', 'Quarterly', 'Annually') then
    return jsonb_build_object('allowed', false, 'reason', 'A lease needs a code, whether it is a lease or a subscription, what it is, dates in order, the payment and how often. Fill in each one.');
  end if;
  insert into leases (id, kind, what, vendor, account, starts, ends, payment, frequency, contract, saved_by)
    values (upper(trim(p_id)), p_kind, trim(p_what), (select id from records where kind = 'vendor' and key = p_vendor_key),
            (select id from records where kind = 'account_code' and key = p_account_key), p_starts, p_ends, p_payment, p_frequency,
            (select id from records where kind = 'contract' and key = p_contract_key), current_person_id())
  on conflict (org_id, id) do update set kind = excluded.kind, what = excluded.what, vendor = excluded.vendor, account = excluded.account, starts = excluded.starts,
    ends = excluded.ends, payment = excluded.payment, frequency = excluded.frequency, contract = excluded.contract, saved_by = excluded.saved_by, saved_at = now();
  return a || jsonb_build_object('id', upper(trim(p_id)), 'label', 'LEGAL REVIEW REQUIRED: no amortization or liability entries are made');
end $$;

-- Each payment date from the start, at the frequency, through the end.
create or replace function lease_schedule(p_id text)
returns table (n int, due_on date, payment numeric, paid_by_then numeric, remaining numeric)
language sql stable security definer set search_path = public as $$
  with l as (select * from leases where id = p_id and finance_staff()),
       s as (select row_number() over (order by d)::int as n, d::date as due_on
               from l, generate_series(l.starts, l.ends, case l.frequency when 'Monthly' then interval '1 month' when 'Quarterly' then interval '3 months' else interval '1 year' end) d)
  select s.n, s.due_on, l.payment, l.payment * s.n, l.payment * ((select count(*) from s) - s.n) from s, l order by s.n
$$;
grant execute on function lease_schedule(text) to authenticated;

-- ------------------------------------------------------------------ BF-28 debt service
-- Project Management's bond sale carries the date and funding source, so Finance needs nothing from its tables.
do $$ declare d text; begin
  d := pg_get_functiondef('record_bond_sale(text, text, date, numeric, text)'::regprocedure);
  if position('''sale_date''' in d) = 0 then
    d := replace(d, $x$jsonb_build_object('series', p_id, 'par', p_par)$x$,
                    $x$jsonb_build_object('series', p_id, 'par', p_par, 'sale_date', p_sale_date, 'funding_source', p_funding_source)$x$);
    if position('''sale_date''' in d) = 0 then raise exception 'record_bond_sale did not take the fuller event'; end if;
    execute d;
  end if;
end $$;

create table debt_issues (
  id                text not null check (length(trim(id)) > 0),
  description       text,
  par               numeric(16,2) not null check (par > 0),
  sale_date         date,
  source            text not null default 'finance' check (source in ('finance', 'project_management')),
  fund              text check (fund is null or fund ~ '^[0-9]{3}$'),
  principal_account uuid references records(id),
  interest_account  uuid references records(id),
  saved_by          uuid references people(id),
  created_at        timestamptz not null default now()
);
select _org_table('debt_issues');
select _legal_hold_guard_on('debt_issues');
alter table debt_issues add primary key (org_id, id);
create policy debt_issues_staff on debt_issues for select to authenticated using ((select finance_staff()));

create table debt_schedule (
  issue         text not null,
  due_on        date not null,
  principal     numeric(16,2) not null default 0 check (principal >= 0),
  interest      numeric(16,2) not null default 0 check (interest >= 0),
  paid_on       date,
  paid_by       uuid references people(id),
  principal_entry text,
  interest_entry  text,
  check (principal + interest > 0)
);
select _org_table('debt_schedule');
select _legal_hold_guard_on('debt_schedule');
alter table debt_schedule add primary key (org_id, issue, due_on);
alter table debt_schedule add foreign key (org_id, issue) references debt_issues (org_id, id);
create policy debt_schedule_staff on debt_schedule for select to authenticated using ((select finance_staff()));

create or replace function finance_on_bonds_sold(p_event bigint)
returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  insert into debt_issues (id, description, par, sale_date, source)
    values (e.payload ->> 'series', 'Bond series ' || (e.payload ->> 'series') || coalesce(', ' || (e.payload ->> 'funding_source'), ''),
            (e.payload ->> 'par')::numeric, (e.payload ->> 'sale_date')::date, 'project_management')
  on conflict (org_id, id) do nothing;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'capital.bonds.sold', 'Open a debt issue for the bond series, for its debt service schedule', 'finance_on_bonds_sold')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

create or replace function save_debt_issue(p_id text, p_description text, p_par numeric, p_sale_date date, p_fund text, p_principal_key text, p_interest_key text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; pa uuid; ia uuid;
begin
  a := authorize('finance.debt.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_id), '') = '' or coalesce(p_par, 0) <= 0 or coalesce(p_fund, '') !~ '^[0-9]{3}$' then
    return jsonb_build_object('allowed', false, 'reason', 'A debt issue needs its name, the par amount and the district''s debt service fund (three digits). Fill in each one.');
  end if;
  select id into pa from records where kind = 'account_code' and key = p_principal_key and data -> 'fasrg' ->> 'fund' = p_fund;
  select id into ia from records where kind = 'account_code' and key = p_interest_key and data -> 'fasrg' ->> 'fund' = p_fund;
  if pa is null or ia is null then
    return jsonb_build_object('allowed', false, 'reason', format('Choose the principal and interest accounts from fund %s in the district''s chart. Both must be in the debt service fund.', p_fund));
  end if;
  insert into debt_issues (id, description, par, sale_date, fund, principal_account, interest_account, saved_by)
    values (trim(p_id), nullif(trim(p_description), ''), p_par, p_sale_date, p_fund, pa, ia, current_person_id())
  on conflict (org_id, id) do update set description = coalesce(excluded.description, debt_issues.description), par = excluded.par,
    sale_date = coalesce(excluded.sale_date, debt_issues.sale_date), fund = excluded.fund, principal_account = excluded.principal_account,
    interest_account = excluded.interest_account, saved_by = excluded.saved_by;
  return a || jsonb_build_object('id', trim(p_id));
end $$;

-- p_lines: [{"due_on": "2027-02-15", "principal": 0, "interest": 812500}, ...]. Paid lines are never replaced.
create or replace function save_debt_schedule(p_issue text, p_lines jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; i debt_issues; tot numeric;
begin
  a := authorize('finance.debt.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into i from debt_issues where id = p_issue;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no debt issue %s. Add it first.', p_issue)); end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The schedule has no lines. Enter each payment date with its principal and interest.');
  end if;
  select coalesce(sum((x ->> 'principal')::numeric), 0) into tot from jsonb_array_elements(p_lines) x;
  if tot <> i.par then
    return jsonb_build_object('allowed', false, 'reason', format('The principal on the schedule adds to $%s, not the $%s par. Correct the schedule.',
      to_char(tot, 'FM999,999,990.00'), to_char(i.par, 'FM999,999,990.00')));
  end if;
  delete from debt_schedule where issue = p_issue and paid_on is null;
  insert into debt_schedule (issue, due_on, principal, interest)
    select p_issue, (x ->> 'due_on')::date, coalesce((x ->> 'principal')::numeric, 0), coalesce((x ->> 'interest')::numeric, 0)
      from jsonb_array_elements(p_lines) x
    on conflict (org_id, issue, due_on) do nothing;
  return a || jsonb_build_object('issue', p_issue, 'lines', jsonb_array_length(p_lines));
end $$;

create or replace function pay_debt_service(p_issue text, p_due_on date, p_paid_on date default current_date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; i debt_issues; s debt_schedule; cash uuid; pe text; ie text;
begin
  select * into i from debt_issues where id = p_issue;
  select * into s from debt_schedule where issue = p_issue and due_on = p_due_on for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That payment is not on the schedule. Check the date.'); end if;
  if s.paid_on is not null then return jsonb_build_object('allowed', false, 'reason', format('The %s payment was paid on %s. Each is paid once.', p_due_on, s.paid_on)); end if;
  a := authorize('finance.debt.pay', dept_for('accounts_payable'), s.principal + s.interest, array[i.saved_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if i.fund is null or i.principal_account is null or i.interest_account is null then
    return jsonb_build_object('allowed', false, 'reason', 'The district has not chosen the debt service fund and accounts for this issue. Set them on the issue first.');
  end if;
  if p_paid_on is null or p_paid_on > current_date then return jsonb_build_object('allowed', false, 'reason', 'Enter the day it was paid. It cannot be in the future.'); end if;
  cash := control_account('cash', i.fund);
  if s.principal > 0 then pe := _post_two_line(p_issue || '-' || to_char(p_due_on, 'YYYYMMDD') || '-P', format('%s principal due %s', p_issue, p_due_on), i.principal_account, cash, s.principal, p_paid_on); end if;
  if s.interest > 0 then ie := _post_two_line(p_issue || '-' || to_char(p_due_on, 'YYYYMMDD') || '-I', format('%s interest due %s', p_issue, p_due_on), i.interest_account, cash, s.interest, p_paid_on); end if;
  update debt_schedule set paid_on = p_paid_on, paid_by = current_person_id(), principal_entry = pe, interest_entry = ie where issue = p_issue and due_on = p_due_on;
  perform _publish('finance.debt.paid', jsonb_build_object('issue', p_issue, 'due_on', p_due_on, 'principal', s.principal, 'interest', s.interest), null);
  perform write_audit('finance.debt.pay', 'Allowed', format('%s due %s paid on %s: principal %s, interest %s', p_issue, p_due_on, p_paid_on, s.principal, s.interest));
  return a || jsonb_build_object('principal_entry', pe, 'interest_entry', ie);
end $$;

create or replace function outstanding_debt()
returns table (issue text, description text, par numeric, principal_paid numeric, outstanding numeric, next_due date, next_amount numeric)
language sql stable security definer set search_path = public as $$
  select i.id, i.description, i.par,
         coalesce((select sum(principal) from debt_schedule s where s.issue = i.id and s.paid_on is not null), 0),
         i.par - coalesce((select sum(principal) from debt_schedule s where s.issue = i.id and s.paid_on is not null), 0),
         (select min(due_on) from debt_schedule s where s.issue = i.id and s.paid_on is null),
         (select principal + interest from debt_schedule s where s.issue = i.id and s.paid_on is null order by due_on limit 1)
    from debt_issues i where finance_staff() order by i.sale_date nulls last, i.id
$$;
grant execute on function outstanding_debt() to authenticated;

select _hand_functions_to_app();
