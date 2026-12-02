-- 0113 BF-20 (first part): closing a fiscal year to fund balance.
--
-- Until now revenue and expenditure were never closed out, so the trial balance carried every year's activity for
-- ever and the balance sheet needed a line named "not yet closed". This migration closes a year: one entry per
-- fund that brings every revenue, expenditure, other resource and other use account to nothing and puts the
-- difference in fund balance.
--
-- Read from the owner's copy of TEA FASRG Version 20, Module 1 FAR Appendices, on 2026-12-01 and 2026-12-02
-- (docs/knowledge-base/business-finance-sources/FASRG-20/SOURCE.md):
--   A.4.3, pages 121 to 125   object codes 3xxx are fund balances; 3600 is Unassigned Fund Balance
--   C.3.4, page 257           the guide's closing entries close revenues and expenditures to 3600
-- The guide's example also closes the budgetary accounts (estimated revenues, appropriations). This stack keeps
-- budget in the budget subledger, not in the journal, so there are no budgetary accounts here to close.
--
-- Not in this migration, and coming as the second part of BF-20: an adjusting period for audit entries, the
-- accrual of goods received and not invoiced, and carrying open purchase orders into the new year (C.2.2).
--
-- Retention for the fiscal_years record has not been looked up in the TSLAC schedules:
-- UNVERIFIED -- LEGAL REVIEW REQUIRED. It gets the legal-hold guard now.

-- ---------------------------------------------------------------- 1. the account a year closes into

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'fund_balance_control_object', '"3600"'::jsonb,
       'TEA FASRG Version 20, Module 1 FAR Appendices: A.4.3 (object 3600 is Unassigned Fund Balance) and C.3.4 (the closing entries close revenues and expenditures to 3600). Read 2026-12-01. A district that closes to another fund balance object sets it here.',
       'Finance', 'Fund balance object a year closes into',
       'The four-digit object code year-end close moves each fund''s result into. It must be a fund balance object, which begin with 3.',
       'text', 'cfo'
  from organizations o
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'fund_balance_control_object');

insert into authority_rules (action, role_min, note, org_id)
select 'finance.year.close', 'Director', 'Finance: close or reopen a fiscal year', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.year.close');

create or replace function control_object(p_kind text) returns text
language sql stable set search_path = public, pg_temp as $$
  select coalesce(
    (select s.value #>> '{}' from settings s where s.key = p_kind || '_control_object'
      order by (s.org_id is distinct from current_org()) limit 1),
    case p_kind when 'cash' then '1110' when 'ap' then '2110' when 'accrual' then '2210' when 'fund_balance' then '3600' end)
$$;

-- As 0091 wrote it, with one more kind. A control account is opened the first time it is needed.
create or replace function control_account(p_kind text, p_fund text) returns uuid
language plpgsql security definer set search_path = public as $$
declare obj text := control_object(p_kind); acct uuid; key text; nm text;
begin
  if p_fund is null or p_fund !~ '^[0-9]{3}$' then
    raise exception 'A % control account needs the fund it belongs to (got %)', p_kind, coalesce(p_fund, 'nothing');
  end if;
  select r.id into acct from records r
   where r.kind = 'account_code' and r.data -> 'fasrg' ->> 'fund' = p_fund
     and r.data -> 'fasrg' ->> 'object' = obj
   order by r.created_at limit 1;
  if acct is not null then return acct; end if;

  key := format('%s-%s', p_fund, obj);
  nm := format('%s-00-%s.00-999 %s', p_fund, obj,
               case p_kind when 'cash' then 'Cash and cash equivalents'
                           when 'ap' then 'Accounts payable'
                           when 'accrual' then 'Accrued expenditures'
                           when 'fund_balance' then case obj when '3600' then 'Unassigned fund balance' else 'Fund balance' end end);
  insert into records (kind, key, name, data, owner_stack, created_by)
    values ('account_code', key, nm,
            jsonb_build_object('fasrg', jsonb_build_object('fund', p_fund, 'function', '00', 'object', obj,
                                                           'sub', '00', 'org', '999', 'pic', '99'),
                               'control', p_kind),
            'finance', current_person_id())
    returning id into acct;
  perform write_audit('finance.journal.control_account', 'Allowed',
                      format('Opened %s for fund %s (object %s, %s)', key, p_fund, obj,
                             case p_kind when 'cash' then 'FASRG v20 A.4.1' when 'fund_balance' then 'FASRG v20 A.4.3' else 'FASRG v20 A.4.2' end));
  return acct;
end $$;

-- ---------------------------------------------------------------- 2. the record of a closed year

create table fiscal_years (
  fiscal_year   int not null,
  status        text not null default 'Closed' check (status in ('Closed', 'Reopened')),
  closed_by     uuid references people(id),
  closed_at     timestamptz not null default now(),
  note          text,
  entries       text[] not null default '{}',        -- the closing entries, one per fund
  to_fund_balance numeric(14,2) not null default 0,  -- what the close moved into fund balance, all funds
  reopened_by   uuid references people(id),
  reopened_at   timestamptz,
  reopen_reason text
);
select _org_table('fiscal_years');
select _legal_hold_guard_on('fiscal_years');
alter table fiscal_years add primary key (org_id, fiscal_year);
create policy fiscal_years_staff on fiscal_years for select to authenticated using ((select finance_staff()));

-- A closing entry is the books being tidied, not something the district earned or spent. Statements of activity
-- leave it out; the balance sheet, which is where it lands, keeps it.
create or replace function journal_is_closing(p_source text) returns boolean
language sql immutable set search_path = public, pg_temp as $$ select coalesce(p_source, '') like 'year_end_close:%' $$;

-- ---------------------------------------------------------------- 3. the statements, now that a year can close

-- The "not yet closed" line appears only while there is something not yet closed.
create or replace function fund_balance_sheet(p_fund text, p_as_of date)
returns table (section text, account_key text, account_name text, amount numeric)
language sql stable set search_path = public, pg_temp as $$
  with t as (select * from trial_balance_as_of(p_as_of, p_fund)),
       rows as (
    select t.class as section, t.account_key, t.account_name,
           case when t.class = 'asset' then t.debit - t.credit else t.credit - t.debit end as amount,
           array_position(array['asset', 'liability', 'clearing', 'fund_balance'], t.class) as o
      from t where t.class in ('asset', 'liability', 'clearing', 'fund_balance')
    union all
    select 'fund_balance', null, 'Revenue over (under) expenditure, not yet closed to fund balance',
           sum(case when t.class in ('revenue', 'other_source') then t.credit - t.debit else -(t.debit - t.credit) end), 5
      from t where t.class in ('revenue', 'other_source', 'expenditure', 'other_use')
    having coalesce(sum(case when t.class in ('revenue', 'other_source') then t.credit - t.debit else -(t.debit - t.credit) end), 0) <> 0)
  select r.section, r.account_key, r.account_name, r.amount from rows r order by r.o, r.account_key
$$;

create or replace function fund_operating_statement(p_fund text, p_from date, p_to date)
returns table (section text, account_key text, account_name text, amount numeric)
language sql stable set search_path = public, pg_temp as $$
  with t as (
    select r.key, r.name, fasrg_class(r.data -> 'fasrg') as class, sum(l.debit) as debit, sum(l.credit) as credit
      from journal_lines l
      join journal_entries e on e.id = l.entry
      join records r on r.id = l.account
     where journal_in_books(e.status) and not journal_is_closing(e.source)
       and l.fund = p_fund and e.entry_date between p_from and p_to
     group by r.key, r.name, r.data),
       rows as (
    select t.class as section, t.key as account_key, t.name as account_name,
           case when t.class in ('revenue', 'other_source') then t.credit - t.debit else t.debit - t.credit end as amount,
           array_position(array['revenue', 'expenditure', 'other_source', 'other_use'], t.class) as o
      from t where t.class in ('revenue', 'expenditure', 'other_source', 'other_use')
    union all
    select 'net_change', null, 'Net change in fund balance',
           coalesce(sum(case when t.class in ('revenue', 'other_source') then t.credit - t.debit else -(t.debit - t.credit) end), 0), 5
      from t where t.class in ('revenue', 'expenditure', 'other_source', 'other_use') having count(*) > 0)
  select r.section, r.account_key, r.account_name, r.amount from rows r
   where r.section = 'net_change' or r.amount <> 0 order by r.o, r.account_key
$$;

do $$ declare d text; begin
  d := pg_get_functiondef('budget_to_actual(int, date)'::regprocedure);
  if position('journal_is_closing' in d) = 0 then
    d := replace(d, 'where journal_in_books(e.status) and e.entry_date >= fy.a',
                    'where journal_in_books(e.status) and not journal_is_closing(e.source) and e.entry_date >= fy.a');
    execute d;
  end if;
  d := pg_get_functiondef('statement_lines(text, text, date, date)'::regprocedure);
  if position('journal_is_closing' in d) = 0 then
    d := replace(d, 'where journal_in_books(e.status) and l.fund = p_fund',
                    $x$where journal_in_books(e.status) and l.fund = p_fund
     and not (journal_is_closing(e.source) and fasrg_class(r.data -> 'fasrg') in ('revenue', 'expenditure', 'other_source', 'other_use'))$x$);
    execute d;
  end if;
end $$;

-- ---------------------------------------------------------------- 4. what a year-end close would do, and whether it can

-- The lines that would close a year: every account of the four activity classes with a balance from entries dated
-- on or before the year's last day, and one line per fund to the fund balance account.
create or replace function _year_end_lines(p_fiscal_year int)
returns table (fund text, account uuid, account_key text, account_name text, debit numeric, credit numeric, is_fund_balance boolean)
language sql stable security definer set search_path = public as $$
  with z as (select (fiscal_year_start(p_fiscal_year + 1) - 1) as d),
       b as (select l.fund, l.account, r.key, r.name, sum(l.debit - l.credit) as net
               from journal_lines l
               join journal_entries e on e.id = l.entry
               join records r on r.id = l.account, z
              where journal_in_books(e.status) and e.entry_date <= z.d
                and fasrg_class(r.data -> 'fasrg') in ('revenue', 'expenditure', 'other_source', 'other_use')
              group by l.fund, l.account, r.key, r.name
             having sum(l.debit - l.credit) <> 0)
  select b.fund, b.account, b.key, b.name, greatest(-b.net, 0), greatest(b.net, 0), false from b
  union all
  select b.fund, null, b.fund || '-' || control_object('fund_balance'), 'Fund balance', greatest(sum(b.net), 0), greatest(-sum(b.net), 0), true
    from b group by b.fund
   order by 1, 7, 3
$$;
revoke all on function _year_end_lines(int) from public, anon, authenticated;

create or replace function year_end_checklist(p_fiscal_year int)
returns jsonb language sql stable security definer set search_path = public as $$
  with y as (select fiscal_year_start(p_fiscal_year) as a, (fiscal_year_start(p_fiscal_year + 1) - 1) as z),
       months as (select g::date as m from y, generate_series(y.a, y.z, interval '1 month') g),
       open as (select m.m from months m
                 where not exists (select 1 from fiscal_periods p where p.month_start = m.m and p.status = 'Closed') order by 1)
  select jsonb_build_object(
    'fiscal_year', p_fiscal_year, 'starts', y.a, 'ends', y.z, 'ended', y.z < current_date,
    'closed', exists (select 1 from fiscal_years f where f.fiscal_year = p_fiscal_year and f.status = 'Closed'),
    'months_open', coalesce((select jsonb_agg(to_char(o.m, 'FMMonth YYYY')) from open o), '[]'::jsonb),
    'drafts', (select count(*) from journal_entries e where e.status = 'Draft' and e.entry_date between y.a and y.z),
    'funds_out_of_balance', (select count(*) from trial_balance_check() where difference <> 0),
    -- the year before has activity that no close has moved to fund balance
    'prior_year_open', exists (select 1 from journal_lines l join journal_entries e on e.id = l.entry join records r on r.id = l.account
                                where journal_in_books(e.status) and e.entry_date < y.a
                                  and fasrg_class(r.data -> 'fasrg') in ('revenue', 'expenditure', 'other_source', 'other_use')
                                group by l.fund, l.account having sum(l.debit - l.credit) <> 0),
    'next_year_closed', exists (select 1 from fiscal_years f where f.fiscal_year = p_fiscal_year + 1 and f.status = 'Closed'),
    'fund_balance_object', control_object('fund_balance'),
    'fund_balance_object_ok', control_object('fund_balance') ~ '^3[0-9]{3}$',
    'to_fund_balance', coalesce((select sum(l.credit - l.debit) from _year_end_lines(p_fiscal_year) l where l.is_fund_balance), 0))
    from y
$$;
revoke all on function year_end_checklist(int) from public, anon;

-- ---------------------------------------------------------------- 5. the close

-- p_dry_run is the default on purpose: asking what a close would do must never do it.
create or replace function close_fiscal_year(p_fiscal_year int, p_dry_run boolean default true, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare c jsonb; a jsonb; z date := fiscal_year_start(p_fiscal_year + 1) - 1; f record; je text; made text[] := '{}';
        preview jsonb; total numeric := 0; src text := 'year_end_close:' || p_fiscal_year;
begin
  if not finance_staff() then
    return refuse('finance.year.close', 'Only finance staff can see what a year-end close would do.', p_fiscal_year::text);
  end if;
  c := year_end_checklist(p_fiscal_year);
  select coalesce(jsonb_agg(jsonb_build_object('fund', x.fund, 'to_fund_balance', x.fb, 'lines', x.lines) order by x.fund), '[]'::jsonb) into preview
    from (select l.fund, sum(l.credit - l.debit) filter (where l.is_fund_balance) as fb,
                 jsonb_agg(jsonb_build_object('account_key', l.account_key, 'account_name', l.account_name, 'debit', l.debit,
                                              'credit', l.credit, 'fund_balance', l.is_fund_balance) order by l.is_fund_balance, l.account_key) as lines
            from _year_end_lines(p_fiscal_year) l group by l.fund) x;
  if p_dry_run then
    return jsonb_build_object('allowed', true, 'dry_run', true, 'checklist', c, 'entries', preview);
  end if;

  a := authorize('finance.year.close', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if (c ->> 'closed')::boolean then
    return refuse('finance.year.close', format('Fiscal year %s is already closed. Reopen it first if it has to change.', p_fiscal_year), p_fiscal_year::text);
  end if;
  if not (c ->> 'ended')::boolean then
    return refuse('finance.year.close', format('Fiscal year %s does not end until %s.', p_fiscal_year, to_char(z, 'FMDD FMMonth YYYY')), p_fiscal_year::text);
  end if;
  if jsonb_array_length(c -> 'months_open') > 0 then
    return refuse('finance.year.close',
      case when jsonb_array_length(c -> 'months_open') = 1 then format('%s is still open. Close the month first.', c -> 'months_open' ->> 0)
           else format('%s months of fiscal year %s are still open, starting with %s. Close each month first.',
                       jsonb_array_length(c -> 'months_open'), p_fiscal_year, c -> 'months_open' ->> 0) end, p_fiscal_year::text);
  end if;
  if (c ->> 'prior_year_open')::boolean then
    return refuse('finance.year.close', format('Fiscal year %s still has revenue or spending that was never closed. Close %s first, so each year''s result reaches fund balance in order.',
                                               p_fiscal_year - 1, p_fiscal_year - 1), p_fiscal_year::text);
  end if;
  if (c ->> 'drafts')::int > 0 then
    return refuse('finance.year.close', format('%s journal %s dated in fiscal year %s still a draft. Post or remove %s first.', c ->> 'drafts',
                    case when (c ->> 'drafts')::int = 1 then 'entry is' else 'entries are' end, p_fiscal_year,
                    case when (c ->> 'drafts')::int = 1 then 'it' else 'them' end), p_fiscal_year::text);
  end if;
  if (c ->> 'funds_out_of_balance')::int > 0 then
    return refuse('finance.year.close', 'A fund is out of balance. Find the entry on the Journal screen before closing the year.', p_fiscal_year::text);
  end if;
  if not (c ->> 'fund_balance_object_ok')::boolean then
    return refuse('finance.year.close', format('The account a year closes into is set to object %s, which is not a fund balance object. Fund balance objects begin with 3 (FASRG Version 20, A.4.3). Change it in Settings.',
                                               c ->> 'fund_balance_object'), p_fiscal_year::text);
  end if;

  -- One entry per fund, dated the year's last day. Its month is closed, and that is right: this is the one entry
  -- that belongs after the last month's close, and only this function can write it.
  for f in select distinct l.fund from _year_end_lines(p_fiscal_year) l order by 1 loop
    insert into journal_entries (entry_date, period, source, description, created_by)
      values (z, date_trunc('month', z)::date, src,
              format('Year-end close of fiscal year %s, fund %s, to fund balance', p_fiscal_year, f.fund), null)
      returning id into je;
    insert into journal_lines (entry, account, fund, debit, credit, memo)
    select je, coalesce(l.account, control_account('fund_balance', f.fund)), f.fund, l.debit, l.credit,
           case when l.is_fund_balance then 'The year''s result, to fund balance' else 'Closed at year end' end
      from _year_end_lines(p_fiscal_year) l where l.fund = f.fund;
    if journal_unbalanced(je) is not null then
      raise exception 'The closing entry for fund % does not balance: %', f.fund, journal_unbalanced(je);
    end if;
    update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = je;
    made := made || je;
  end loop;
  total := coalesce((c ->> 'to_fund_balance')::numeric, 0);

  insert into fiscal_years (fiscal_year, status, closed_by, note, entries, to_fund_balance)
    values (p_fiscal_year, 'Closed', current_person_id(), p_note, made, total)
  on conflict (org_id, fiscal_year) do update set status = 'Closed', closed_by = excluded.closed_by, closed_at = now(), note = excluded.note,
    entries = excluded.entries, to_fund_balance = excluded.to_fund_balance, reopened_by = null, reopened_at = null, reopen_reason = null;
  perform write_audit('finance.year.close', 'Allowed', format('Fiscal year %s closed: %s to fund balance in %s (%s)', p_fiscal_year,
                      to_char(total, 'FM$999,999,999,990.00'), array_to_string(made, ', '), coalesce(p_note, 'no note')));
  perform publish('finance.year.closed', jsonb_build_object('fiscal_year', p_fiscal_year, 'entries', to_jsonb(made), 'to_fund_balance', total));
  return a || jsonb_build_object('status', 'Closed', 'fiscal_year', p_fiscal_year, 'entries', to_jsonb(made), 'to_fund_balance', total);
end $$;

-- Reopening reverses the closing entries, each with a mirror dated the same day, so the year reads as it did
-- before the close and can be closed again. Only the most recent closed year can be reopened.
create or replace function reopen_fiscal_year(p_fiscal_year int, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; y fiscal_years; e text; je text; n int := 0;
begin
  a := authorize('finance.year.close', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into y from fiscal_years where fiscal_year = p_fiscal_year and status = 'Closed' for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('Fiscal year %s is not closed.', p_fiscal_year)); end if;
  if coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why the year is being reopened. It stays on the record.');
  end if;
  if exists (select 1 from fiscal_years where fiscal_year = p_fiscal_year + 1 and status = 'Closed') then
    return refuse('finance.year.close', format('Fiscal year %s is closed, and it opened on this year''s ending balances. Reopen %s first.',
                                               p_fiscal_year + 1, p_fiscal_year + 1), p_fiscal_year::text);
  end if;
  foreach e in array y.entries loop
    continue when (select status from journal_entries where id = e) <> 'Posted';
    insert into journal_entries (entry_date, period, source, description, reverses, created_by)
      select x.entry_date, x.period, x.source, format('Reverses %s: fiscal year %s reopened. %s', e, p_fiscal_year, trim(p_reason)), e, null
        from journal_entries x where x.id = e
      returning id into je;
    insert into journal_lines (entry, account, fund, debit, credit, memo)
      select je, l.account, l.fund, l.credit, l.debit, format('Reversal of %s', e) from journal_lines l where l.entry = e;
    update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = je;
    update journal_entries set status = 'Reversed', reversed_by = je where id = e;
    n := n + 1;
  end loop;
  update fiscal_years set status = 'Reopened', reopened_by = current_person_id(), reopened_at = now(), reopen_reason = trim(p_reason)
   where fiscal_year = p_fiscal_year;
  perform write_audit('finance.year.reopen', 'Allowed', format('Fiscal year %s reopened, %s closing %s reversed: %s', p_fiscal_year, n,
                      case when n = 1 then 'entry' else 'entries' end, trim(p_reason)));
  perform publish('finance.year.reopened', jsonb_build_object('fiscal_year', p_fiscal_year, 'reason', trim(p_reason)));
  return a || jsonb_build_object('status', 'Reopened', 'fiscal_year', p_fiscal_year);
end $$;

select _hand_functions_to_app();
