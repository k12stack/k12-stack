-- 0140 BF-31 and BF-33: the auditor's working papers, the monthly board financial report, and an optional public page.
--
-- BF-31. V-02 (TEA AUDIT instructions and the AFR data feed) and the FASRG pieces are not supplied, so there is no data
-- feed file. This builds only the "prepared by client" papers an auditor asks for, each tied to the ledger where the
-- ledger holds the number: the trial balance, the latest bank reconciliation per account, open payables, open
-- receivables, and the capital asset roll-forward (cost only; there is no depreciation).
--
-- BF-33. V-21 (Educ. Code transparency text and the Comptroller's criteria) is not supplied, so nothing here is called
-- required. The monthly board financial report (budget to actual, cash by bank account, payments at or above the
-- district's own reporting amount) is a document the district chooses to produce. The public spending page is on the
-- district's portals and is off until the district turns it on; vendor names show only if the district chooses; no bank
-- detail, tax id or employee payment ever appears on it.

-- ------------------------------------------------------------------ BF-31 working papers
create or replace function audit_working_papers(p_as_of date)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare fy int := fiscal_year(p_as_of); fy0 date := fiscal_year_start(fiscal_year(p_as_of)); tb jsonb; ap jsonb; ar jsonb; recs jsonb; fa jsonb;
begin
  if not finance_staff() then return jsonb_build_object('allowed', false, 'reason', 'Only finance prepares the working papers. Ask finance.'); end if;
  select jsonb_build_object('rows', coalesce(jsonb_agg(to_jsonb(t) order by t.fund, t.account_key), '[]'),
                            'debits', coalesce(sum(t.debit), 0), 'credits', coalesce(sum(t.credit), 0),
                            'balanced', coalesce(sum(t.debit), 0) = coalesce(sum(t.credit), 0))
    into tb from trial_balance_as_of(p_as_of, null) t;
  select jsonb_build_object('rows', coalesce(jsonb_agg(jsonb_build_object('invoice', i.id, 'vendor', v.name, 'invoice_no', i.invoice_no, 'date', i.invoice_date,
            'fund', a.data -> 'fasrg' ->> 'fund', 'amount', i.amount, 'status', i.status) order by i.invoice_date), '[]'),
            'total', coalesce(sum(i.amount), 0),
            'ledger', (select coalesce(sum(t.credit - t.debit), 0) from trial_balance_as_of(p_as_of, null) t join records r on r.key = t.account_key and r.kind = 'account_code'
                        where r.data -> 'fasrg' ->> 'object' = control_object('ap')))
    into ap from invoices i join records v on v.id = i.vendor join records a on a.id = i.account
   where i.status not in ('Paid') and i.invoice_date <= p_as_of;
  select jsonb_build_object('rows', coalesce(jsonb_agg(jsonb_build_object('receivable', r.id, 'customer', r.customer, 'due', r.due_on, 'balance', receivable_balance(r.id),
            'posted', r.journal_entry is not null) order by r.due_on), '[]'),
            'total', coalesce(sum(receivable_balance(r.id)) filter (where r.journal_entry is not null), 0),
            'tracked_only', coalesce(sum(receivable_balance(r.id)) filter (where r.journal_entry is null), 0),
            'ledger', (select coalesce(sum(t.debit - t.credit), 0) from trial_balance_as_of(p_as_of, null) t join records x on x.key = t.account_key and x.kind = 'account_code'
                        where x.id in (select distinct ar_account from receivables where ar_account is not null)))
    into ar from receivables r where r.status = 'Open' and r.billed_on <= p_as_of;
  select coalesce(jsonb_agg(jsonb_build_object('bank_account', b.key, 'name', b.name, 'statement_date', s.statement_date, 'statement_balance', rc.statement_balance,
            'adjusted_balance', rc.adjusted_balance, 'book_balance', rc.book_balance, 'difference', rc.difference, 'signed', rc.signed_at is not null) order by b.key), '[]')
    into recs from cash_by_bank_account b
    left join lateral (select * from bank_statements s where s.bank_account = b.bank_account and s.statement_date <= p_as_of order by s.statement_date desc limit 1) s on true
    left join reconciliations rc on rc.statement = s.id;
  select jsonb_build_object('fiscal_year', fy,
      'beginning', coalesce(sum(cost) filter (where acquired_on < fy0 and (disposed_on is null or disposed_on >= fy0) and status in ('Active', 'Disposed')), 0),
      'additions', coalesce(sum(cost) filter (where acquired_on between fy0 and p_as_of and status in ('Active', 'Disposed')), 0),
      'disposals', coalesce(sum(cost) filter (where disposed_on between fy0 and p_as_of), 0),
      'ending', coalesce(sum(cost) filter (where acquired_on <= p_as_of and (disposed_on is null or disposed_on > p_as_of) and status in ('Active', 'Disposed')), 0),
      'note', 'Cost only. No depreciation is kept, because the capital asset guidance has not been supplied.')
    into fa from capital_assets;
  return jsonb_build_object('allowed', true, 'as_of', p_as_of, 'trial_balance', tb, 'bank_reconciliations', recs, 'payables', ap, 'receivables', ar, 'capital_assets', fa,
    'note', 'Prepared by client. There is no state data feed file: the AFR data feed specification has not been supplied.');
end $$;
grant execute on function audit_working_papers(date) to authenticated;

-- ------------------------------------------------------------------ BF-33 the monthly board financial report
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, x.k, x.v::jsonb, x.b, 'Finance', x.l, x.d, x.t, 'cfo'
  from organizations o, (values
    ('board_report_payment_amount', 'null', 'A district choice. No law supplied here sets a reporting amount.', 'Board report: list payments at or above',
     'Payments at or above this amount are listed in the monthly board financial report. Empty until set; none are listed until then.', 'number'),
    ('public_finance_page', 'false', 'A district choice. The transparency law and criteria (V-21) have not been supplied, so this stack does not say a page is required.',
     'Public spending page', 'When on, the district''s portals show its budget and check register. Off by default.', 'boolean'),
    ('public_register_vendor_names', 'false', 'A district choice.', 'Public register shows vendor names',
     'When on, the public register names vendors. Employees are never shown; employee payments are left out entirely.', 'boolean')) x(k, v, b, l, d, t)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

create sequence if not exists board_report_seq start 1;
create table board_financial_reports (
  id         text not null default 'BFR-' || nextval('board_report_seq'),
  month      date not null,
  snapshot   jsonb not null,
  sha256     text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  document   uuid references documents(id),
  saved_by   uuid references people(id),
  saved_at   timestamptz not null default now()
);
select _org_table('board_financial_reports');
select _legal_hold_guard_on('board_financial_reports');
alter table board_financial_reports add primary key (org_id, id);
create policy board_financial_reports_staff on board_financial_reports for select to authenticated using ((select finance_staff()));
grant usage on sequence board_report_seq to k12_app;

insert into authority_rules (action, role_min, note, org_id)
select 'finance.board.report', 'Specialist', 'Accounts Payable: produce and keep the monthly board financial report', o.id
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.board.report');

create or replace function board_financial_report(p_month date)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare m0 date := date_trunc('month', p_month)::date; m1 date := (date_trunc('month', p_month) + interval '1 month - 1 day')::date; th numeric := _setting_num('board_report_payment_amount');
begin
  if not finance_staff() then return jsonb_build_object('allowed', false, 'reason', 'Only finance produces the board report. Ask finance.'); end if;
  return jsonb_build_object('allowed', true, 'month', m0, 'through', m1, 'fiscal_year', fiscal_year(m1),
    'budget_to_actual', (select coalesce(jsonb_agg(jsonb_build_object('fund', b.fund, 'budget', b.budget, 'encumbered', b.encumbered, 'actual', b.actual, 'remaining', b.remaining)), '[]')
                           from (select fund, sum(budget) as budget, sum(encumbered) as encumbered, sum(actual) as actual, sum(remaining) as remaining
                                   from budget_to_actual(fiscal_year(m1), m1) group by fund order by fund) b),
    'cash', (select coalesce(jsonb_agg(jsonb_build_object('bank_account', name, 'balance', balance) order by key), '[]') from cash_by_bank_account),
    'payments_threshold', th,
    'payments', case when th is null then '[]'::jsonb else (select coalesce(jsonb_agg(jsonb_build_object('paid_on', p.paid_on,
        'payee', case when v.data ? 'person' then 'Employee reimbursement' else v.name end, 'amount', p.amount) order by p.amount desc), '[]')
        from payments p join records v on v.id = p.vendor where p.status = 'Issued' and p.paid_on between m0 and m1 and p.amount >= th) end,
    'note', 'Produced at the district''s choice. No law supplied here makes this report required.');
end $$;
grant execute on function board_financial_report(date) to authenticated;

create or replace function save_board_financial_report(p_month date)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; snap jsonb; sha text; f jsonb; rid text;
begin
  a := authorize('finance.board.report', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_month is null or date_trunc('month', p_month) > date_trunc('month', current_date) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a month that has started. The report covers that month.');
  end if;
  snap := board_financial_report(p_month);
  sha := encode(sha256(convert_to(snap::text, 'UTF8')), 'hex');
  f := file_document(format('Board financial report, %s', to_char(p_month, 'FMMonth YYYY')), 'board_report', sha, null, '[]'::jsonb);
  insert into board_financial_reports (month, snapshot, sha256, document, saved_by) values (date_trunc('month', p_month)::date, snap, sha, (f ->> 'id')::uuid, current_person_id())
    returning id into rid;
  update documents set links = jsonb_build_array(jsonb_build_object('kind', 'board_financial_report', 'id', rid)) where id = (f ->> 'id')::uuid;
  return a || jsonb_build_object('id', rid, 'sha256', sha);
end $$;

-- ------------------------------------------------------------------ BF-33 the public spending page
-- Anyone may call it. With the district's setting off it says only that the page is not open.
create or replace function public_finance(p_district text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare o record; names boolean; minamt numeric; fy int;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false); end if;
  perform set_config('k12.org', o.id::text, true);
  if not coalesce((select (value #>> '{}')::boolean from settings where key = 'public_finance_page'), false) then
    return jsonb_build_object('found', true, 'open', false);
  end if;
  names := coalesce((select (value #>> '{}')::boolean from settings where key = 'public_register_vendor_names'), false);
  minamt := _setting_num('board_report_payment_amount');
  fy := fiscal_year();
  return jsonb_build_object('found', true, 'open', true, 'district', _district_display(), 'fiscal_year', fy,
    'budget', (select coalesce(jsonb_agg(jsonb_build_object('function', x.function_code, 'budget', x.budget, 'actual', x.actual) order by x.function_code), '[]')
                 from (select function_code, sum(budget) as budget, sum(actual) as actual from budget_to_actual(fy, current_date) group by function_code) x),
    -- Payee and amount only: never a bank account, a check number, a tax id, or a payment to an employee.
    'register', (select coalesce(jsonb_agg(jsonb_build_object('paid_on', p.paid_on, 'payee', case when names then v.name else 'Vendor' end, 'amount', p.amount)
                   order by p.paid_on desc, p.amount desc), '[]')
                   from payments p join records v on v.id = p.vendor
                  where p.status = 'Issued' and p.paid_on >= current_date - 365 and not (v.data ? 'person') and coalesce((v.data ->> 'employee')::boolean, false) = false
                    and (minamt is null or p.amount >= minamt)),
    'note', 'Published at the district''s choice.');
end $$;
grant execute on function public_finance(text) to anon, authenticated;

-- The portal directory lists the page only when the district has turned it on.
do $$ declare d text; begin
  d := pg_get_functiondef('_district_portals'::regproc);
  if position('''finance''' in d) = 0 then
    d := replace(d, $x$      jsonb_build_object('key', 'bond',$x$,
      $x$      jsonb_build_object('key', 'finance', 'name', 'Spending and budget',
        'open', coalesce((select (value #>> '{}')::boolean from settings where key = 'public_finance_page'), false),
        'blurb', 'The district''s budget and the payments it has made, as the district chooses to publish them.'),
      jsonb_build_object('key', 'bond',$x$);
    if position('''finance''' in d) = 0 then raise exception '_district_portals did not take the finance page'; end if;
    execute d;
  end if;
end $$;

select _hand_functions_to_app();
