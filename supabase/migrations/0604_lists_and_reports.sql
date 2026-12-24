-- 0604: lists you shape, and your own reports (docs/work-orders/2026-12-23-erp-office-speed.md).
-- One reader answers every long finance list and every report. It searches, filters, sorts, adds up and pages in the database,
-- so a screen holds 50 rows and not 40,000. It runs as the person asking: the views below obey row-level security, so a report
-- can never show a row its reader could not already open. Only the sources and columns listed here can be asked for.

-- ------------------------------------------------------------------ what can be read
create view rep_invoices with (security_invoker = true) as
  select i.id, i.invoice_no, i.invoice_date, i.received, v.name as vendor, v.key as vendor_key, i.amount, i.tax, i.pay_amount, i.po, i.category, a.key as account, a.name as account_name,
         a.data -> 'fasrg' ->> 'fund' as fund, a.data -> 'fasrg' ->> 'function' as function, a.data -> 'fasrg' ->> 'object' as object, i.status, i.run, e.full_name as entered_by, p.full_name as approved_by, i.note
    from invoices i left join records v on v.id = i.vendor left join records a on a.id = i.account left join people e on e.id = i.entered_by left join people p on p.id = i.approved_by;
create view rep_orders with (security_invoker = true) as
  select o.id, q.title, o.issued_at::date as issued, v.name as vendor, v.key as vendor_key, o.amount, o.status, o.department, a.key as account, a.name as account_name, a.data -> 'fasrg' ->> 'fund' as fund,
         o.requisition, c.key as contract, coalesce(o.blanket, false) as blanket, o.received_at::date as received, p.full_name as issued_by
    from purchase_orders o left join requisitions q on q.id = o.requisition left join records v on v.id = o.vendor left join records a on a.id = o.account left join records c on c.id = o.contract left join people p on p.id = o.issued_by;
create view rep_requests with (security_invoker = true) as
  select r.id, r.title, r.created_at::date as asked, r.department, v.name as vendor, r.amount, r.status, a.key as account, a.name as account_name, a.data -> 'fasrg' ->> 'fund' as fund, p.full_name as asked_by, r.buy_category as buying, r.note
    from requisitions r left join records v on v.id = r.vendor left join records a on a.id = r.account left join people p on p.id = r.requested_by;
create view rep_entries with (security_invoker = true) as
  select e.id, e.entry_date, e.description, e.source, e.status, (select sum(l.debit) from journal_lines l where l.entry = e.id) as amount, (select count(*) from journal_lines l where l.entry = e.id) as lines,
         e.reverses, e.reversed_by, c.full_name as written_by, p.full_name as posted_by, coalesce(e.adjusting, false) as adjusting
    from journal_entries e left join people c on c.id = e.created_by left join people p on p.id = e.posted_by;
create view rep_journal with (security_invoker = true) as
  select e.id as entry, e.entry_date, e.description, a.key as account, a.name as account_name, l.fund, a.data -> 'fasrg' ->> 'function' as function, a.data -> 'fasrg' ->> 'object' as object, a.data -> 'fasrg' ->> 'org' as organization,
         a.data -> 'fasrg' ->> 'pic' as program, l.debit, l.credit, l.debit - l.credit as net, l.memo, e.source, e.status, l.id as line
    from journal_lines l join journal_entries e on e.id = l.entry left join records a on a.id = l.account;
create view rep_ledger with (security_invoker = true) as
  select l.id, l.created_at::date as on_date, a.key as account, a.name as account_name, a.data -> 'fasrg' ->> 'fund' as fund, a.data -> 'fasrg' ->> 'function' as function, l.fiscal_year, l.kind, l.amount, l.source
    from ledger l left join records a on a.id = l.account;
create view rep_budget with (security_invoker = true) as
  select b.key as account, b.name as account_name, r.data -> 'fasrg' ->> 'fund' as fund, r.data -> 'fasrg' ->> 'function' as function, r.data -> 'fasrg' ->> 'object' as object, r.data -> 'fasrg' ->> 'org' as organization,
         r.data -> 'fasrg' ->> 'pic' as program, b.fiscal_year, b.budget, b.encumbered, b.spent, b.available, case when b.budget > 0 then round(100 * (b.encumbered + b.spent) / b.budget) end as percent_used, b.is_grant,
         case when r.data ? 'fasrg' then format('%s-%s-%s.%s-%s-%s%s', r.data -> 'fasrg' ->> 'fund', r.data -> 'fasrg' ->> 'function', r.data -> 'fasrg' ->> 'object', r.data -> 'fasrg' ->> 'sub', r.data -> 'fasrg' ->> 'org', right(b.fiscal_year::text, 1), r.data -> 'fasrg' ->> 'pic') end as code
    from budget_status b join records r on r.id = b.account;
create view rep_payments with (security_invoker = true) as
  select p.id, p.number, p.paid_on, v.name as vendor, v.key as vendor_key, case p.method when 'ach' then 'ACH' else initcap(p.method) end as method, p.amount, i.invoice_no, p.invoice, p.run, p.status, p.entry, p.void_reason, coalesce(b.name, 'No bank account') as bank
    from payments p left join records v on v.id = p.vendor left join invoices i on i.id = p.invoice left join records b on b.id = p.bank_account;
create view rep_vendors with (security_invoker = true) as
  select v.key, v.name, case coalesce(p.payment_method, 'check') when 'ach' then 'ACH' else initcap(coalesce(p.payment_method, 'check')) end as payment_method, coalesce(p.w9_on_file, false) as w9, coalesce(p.ciq_on_file, false) as ciq, p.payment_hold, coalesce(p.basis, 'None on file') as basis, coalesce(p.exempt, false) as exempt,
         (select count(*) from contract_terms c where c.vendor = v.id and c.ends >= current_date) as contracts,
         case when p.payment_hold is not null then 'Held' else coalesce((select case b.status when 'Entered' then 'Waiting to be verified' else b.status end from vendor_bank_details b where b.vendor = v.id and b.status <> 'Superseded' order by b.entered_at desc limit 1), 'None') end as bank,
         (select count(*) from settings q cross join lateral jsonb_array_elements_text(case when jsonb_typeof(q.value) = 'array' then q.value else '[]' end) k left join vendor_compliance c on c.vendor = v.id and c.kind = k
           where q.key = 'vendor_compliance_required' and (c.vendor is null or c.status = 'Missing' or (c.status = 'On file' and c.expires < current_date))) as missing,
         (select coalesce(sum(o.amount), 0) from purchase_orders o where o.vendor = v.id and o.status <> 'Cancelled' and o.issued_at > now() - interval '1 year') as ordered_12_months,
         (select coalesce(sum(y.amount), 0) from payments y where y.vendor = v.id and y.status = 'Issued' and y.paid_on > current_date - 365) as paid_12_months
    from records v left join vendor_profiles p on p.vendor = v.id where v.kind = 'vendor';
create view rep_receipts with (security_invoker = true) as
  select r.id, r.received_on, r.payer, r.description, r.method, r.reference, r.amount, a.key as account, a.name as account_name, c.name as campus, r.deposit, case when r.voided_at is not null then 'Voided' when r.deposit is null then 'Not yet banked' else 'Banked' end as status
    from receipts r left join records a on a.id = r.account left join records c on c.id = r.campus;
create view rep_pay with (security_invoker = true) as
  select l.run, r.pay_date, r.pay_group, r.status, p.full_name as person, w.employee_id, l.kind, l.code, l.amount, l.hours, l.rate, a.key as account, a.name as account_name, a.data -> 'fasrg' ->> 'fund' as fund, a.data -> 'fasrg' ->> 'function' as function
    from pay_run_lines l join pay_runs r on r.id = l.run left join people p on p.id = l.person left join payroll_people w on w.person = l.person left join records a on a.id = coalesce(l.account, w.account);
create view rep_paychecks with (security_invoker = true) as
  select c.id, c.number, c.pay_date, c.run, p.full_name as person, w.employee_id, w.pay_group, c.gross, c.net, c.status, c.void_reason
    from paychecks c left join people p on p.id = c.person left join payroll_people w on w.person = c.person;
create view rep_accounts with (security_invoker = true) as
  select a.key as account, a.name as account_name, g.f ->> 'fund' as fund, n.fund_name, g.f ->> 'function' as function, n.function_name, g.f ->> 'object' as object, coalesce(c.name, 'Unknown') as class, g.f ->> 'org' as organization, g.f ->> 'pic' as program, n.program_name,
         case when a.data ? 'fasrg' then format('%s-%s-%s.%s-%s-%s%s', g.f ->> 'fund', g.f ->> 'function', g.f ->> 'object', g.f ->> 'sub', g.f ->> 'org', right(fiscal_year()::text, 1), g.f ->> 'pic') end as code,
         exists (select 1 from budget_lines b where b.account = a.id and b.fiscal_year = fiscal_year()) as budgeted, a.created_at::date as added
    from records a cross join lateral (select a.data -> 'fasrg' as f) g left join fasrg_object_classes c on c.first_digit = left(g.f ->> 'object', 1)
    cross join lateral (select case when g.f ->> 'function' = '00' then 'Not a cost' else (select x.name from fasrg_functions x where x.code = g.f ->> 'function' limit 1) end as function_name,
      (select x.name from fasrg_funds x where g.f ->> 'fund' ~ '^[0-9]+$' and (g.f ->> 'fund')::int between x.low and x.high order by x.high - x.low limit 1) as fund_name,
      (select x.name from fasrg_program_intents x where g.f ->> 'pic' ~ '^[0-9]+$' and (g.f ->> 'pic')::int between x.low and x.high order by x.high - x.low limit 1) as program_name) n
   where a.kind = 'account_code';
do $$ declare v text; begin
  foreach v in array array['rep_accounts', 'rep_invoices', 'rep_orders', 'rep_requests', 'rep_entries', 'rep_journal', 'rep_ledger', 'rep_budget', 'rep_payments', 'rep_vendors', 'rep_receipts', 'rep_pay', 'rep_paychecks'] loop
    execute format('revoke all on %I from public, anon', v); execute format('grant select on %I to authenticated, k12_app', v);
  end loop; end $$;

-- The columns people see, in order. t is the type: text, money, number, date, yes, status. s: search looks here. d: shown to begin with.
create function report_columns() returns table (source text, o int, k text, label text, t text, s boolean, d boolean) language sql immutable set search_path = public as $$
  select x.source, x.o, split_part(x.c, '|', 1), split_part(x.c, '|', 2), split_part(x.c, '|', 3), x.c like '%|%|%|%s%', x.c like '%|%|%|%d%' from (
    select v.source, u.o::int, u.c from (values
    ('invoices', array['id|Bill|text|sd', 'invoice_no|Invoice number|text|sd', 'vendor|Vendor|text|sd', 'invoice_date|Invoice date|date|d', 'received|Received|date|', 'amount|Amount|money|d', 'pay_amount|To pay|money|', 'tax|Tax|money|', 'status|Status|status|d', 'po|Purchase order|text|sd', 'account|Account|text|sd',
      'account_name|Account name|text|', 'fund|Fund|text|', 'function|Function|text|', 'object|Object|text|', 'category|Kind|text|', 'run|Payment run|text|', 'entered_by|Entered by|text|', 'approved_by|Approved by|text|', 'vendor_key|Vendor number|text|s', 'note|Note|text|']),
    ('orders', array['id|Order|text|sd', 'title|What for|text|sd', 'vendor|Vendor|text|sd', 'issued|Issued|date|d', 'amount|Amount|money|d', 'status|Status|status|d', 'department|Department|text|d', 'account|Account|text|s', 'account_name|Account name|text|', 'fund|Fund|text|', 'requisition|Request|text|s', 'contract|Contract|text|', 'blanket|Blanket order|yes|', 'received|Received|date|', 'issued_by|Issued by|text|', 'vendor_key|Vendor number|text|s']),
    ('requests', array['id|Request|text|sd', 'title|What for|text|sd', 'asked|Asked on|date|d', 'asked_by|Asked by|text|sd', 'department|Department|text|d', 'vendor|Vendor|text|sd', 'amount|Amount|money|d', 'status|Status|status|d', 'account|Account|text|s', 'account_name|Account name|text|', 'fund|Fund|text|', 'buying|Buying|text|', 'note|Note|text|']),
    ('entries', array['id|Entry|text|sd', 'entry_date|Date|date|d', 'description|What|text|sd', 'amount|Debits|money|d', 'lines|Lines|number|', 'status|Status|status|d', 'source|From|text|sd', 'written_by|Written by|text|', 'posted_by|Posted by|text|d', 'reverses|Reverses|text|', 'reversed_by|Reversed by|text|', 'adjusting|Year-end adjustment|yes|']),
    ('journal', array['entry_date|Date|date|d', 'entry|Entry|text|sd', 'description|What|text|sd', 'account|Account|text|sd', 'account_name|Account name|text|d', 'fund|Fund|text|', 'function|Function|text|', 'object|Object|text|', 'organization|Organization|text|', 'program|Program intent|text|', 'debit|Debit|money|d', 'credit|Credit|money|d', 'net|Debit less credit|money|', 'memo|Memo|text|s', 'source|From|text|s', 'status|Status|status|']),
    ('ledger', array['id|Row|number|', 'on_date|Date|date|d', 'account|Account|text|sd', 'account_name|Account name|text|d', 'kind|Kind|status|d', 'amount|Amount|money|d', 'source|From|text|sd', 'fiscal_year|Fiscal year|number|', 'fund|Fund|text|', 'function|Function|text|']),
    ('budget', array['account|Account|text|sd', 'account_name|Account name|text|sd', 'code|State account code|text|s', 'fund|Fund|text|', 'function|Function|text|', 'object|Object|text|', 'organization|Organization|text|', 'program|Program intent|text|', 'fiscal_year|Fiscal year|number|', 'budget|Budget|money|d', 'encumbered|On order|money|d', 'spent|Spent|money|d', 'available|Left|money|d', 'percent_used|Percent used|number|', 'is_grant|Grant|yes|']),
    ('payments', array['number|Number|number|sd', 'paid_on|Paid on|date|d', 'vendor|Vendor|text|sd', 'amount|Amount|money|d', 'method|How|text|d', 'bank|From|text|sd', 'invoice_no|Invoice number|text|sd', 'status|Status|status|d', 'run|Payment run|text|s', 'entry|Entry|text|', 'invoice|Bill|text|s', 'id|Payment|text|s', 'vendor_key|Vendor number|text|s', 'void_reason|Why voided|text|']),
    ('accounts', array['account|Account|text|sd', 'account_name|Account name|text|sd', 'code|State account code|text|sd', 'fund|Fund|text|', 'fund_name|Fund name|text|sd', 'function|Function|text|', 'function_name|Function name|text|sd', 'object|Object|text|', 'class|Class|status|sd', 'organization|Organization|text|', 'program|Program intent|text|', 'program_name|Program intent name|text|s', 'budgeted|Budgeted this year|yes|d', 'added|Added|date|']),
    ('vendors', array['name|Vendor|text|sd', 'key|Vendor number|text|sd', 'basis|How we buy|text|sd', 'payment_method|Paid by|text|d', 'bank|Bank details|status|d', 'missing|Papers missing|number|d', 'contracts|Contracts|number|', 'ordered_12_months|Ordered, last 12 months|money|d', 'paid_12_months|Paid, last 12 months|money|', 'w9|W-9 on file|yes|', 'ciq|Conflict form on file|yes|', 'exempt|Exempt|yes|', 'payment_hold|Payments held because|text|']),
    ('receipts', array['id|Receipt|text|sd', 'received_on|Received|date|d', 'payer|From|text|sd', 'description|For|text|sd', 'method|How|text|', 'reference|Reference|text|s', 'amount|Amount|money|d', 'account|Account|text|s', 'account_name|Account name|text|', 'campus|Campus|text|', 'deposit|Deposit|text|s', 'status|Status|status|d']),
    ('pay', array['pay_date|Pay date|date|d', 'run|Run|text|sd', 'pay_group|Pay group|text|', 'person|Person|text|sd', 'employee_id|Employee number|text|s', 'kind|Kind|status|', 'code|Code|text|sd', 'amount|Amount|money|d', 'hours|Hours|number|d', 'rate|Rate|number|', 'account|Account|text|s', 'account_name|Account name|text|', 'fund|Fund|text|', 'function|Function|text|', 'status|Run status|status|']),
    ('paychecks', array['id|Paycheck|text|s', 'number|Number|number|sd', 'pay_date|Pay date|date|d', 'person|Person|text|sd', 'employee_id|Employee number|text|s', 'pay_group|Pay group|text|', 'run|Run|text|s', 'gross|Gross|money|d', 'net|Net|money|d', 'status|Status|status|d', 'void_reason|Why voided|text|'])
    ) v(source, cols), unnest(v.cols) with ordinality u(c, o)) x $$;
create function report_source_name(p_source text) returns text language sql immutable set search_path = public as $$   -- its name, or null when there is no such source
  select n from (values ('accounts', 'Chart of accounts'), ('budget', 'Budget'), ('journal', 'Journal lines'), ('entries', 'Journal entries'), ('ledger', 'Budget ledger'), ('invoices', 'Bills'), ('payments', 'Payments'), ('orders', 'Purchase orders'), ('requests', 'Purchase requests'),
    ('vendors', 'Vendors'), ('receipts', 'Receipts'), ('pay', 'Pay lines'), ('paychecks', 'Paychecks')) v(s, n) where s = p_source $$;

-- What this person may build a report on, with its columns
create function report_sources() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare fin boolean := finance_staff() or reads_all(); pay boolean := coalesce(payroll_staff(), false);
begin
  if not (fin or pay) then return jsonb_build_object('allowed', false, 'reason', 'The business office and Payroll build reports here.'); end if;
  return jsonb_build_object('allowed', true, 'sources', (select jsonb_agg(jsonb_build_object('source', s.source, 'name', report_source_name(s.source), 'private', s.source in ('pay', 'paychecks', 'receipts'), 'columns', s.cols) order by report_source_name(s.source))
    from (select c.source, jsonb_agg(jsonb_build_object('k', c.k, 'label', c.label, 't', c.t, 'd', c.d) order by c.o) as cols from report_columns() c group by 1) s
   where case when s.source in ('pay', 'paychecks') then pay else fin end));
end $$;

-- A date said in words, so a saved report means the same thing next month: today, this_month, last_month, this_year, last_year (fiscal)
create function report_when(p text) returns daterange language sql stable security definer set search_path = public as $$
  select case p when 'today' then daterange(current_date, current_date, '[]')
    when 'last_7_days' then daterange(current_date - 6, current_date, '[]') when 'last_30_days' then daterange(current_date - 29, current_date, '[]')
    when 'this_month' then daterange(date_trunc('month', current_date)::date, (date_trunc('month', current_date) + interval '1 month')::date)
    when 'last_month' then daterange((date_trunc('month', current_date) - interval '1 month')::date, date_trunc('month', current_date)::date)
    when 'this_year' then daterange(fiscal_year_start(fiscal_year(current_date)), fiscal_year_start(fiscal_year(current_date) + 1))
    when 'last_year' then daterange(fiscal_year_start(fiscal_year(current_date) - 1), fiscal_year_start(fiscal_year(current_date))) end $$;

-- p_spec: {source, columns[], filters[{k, op, v}], group[], sort{k, desc}, q}. Grouped, it shows each group with a count and its totals.
-- It is NOT security definer: every row is read as the person asking.
create function run_report(p_spec jsonb, p_offset int default 0, p_limit int default 50) returns jsonb
language plpgsql stable set search_path = public set jit = off set statement_timeout = '30s' as $$
declare src text := p_spec ->> 'source'; q text := nullif(trim(p_spec ->> 'q'), ''); cols text[]; grp text[]; f jsonb; c record; w text[] := '{}'; sql text; sel text; ord text; tot text; r jsonb; v text; op text; rng daterange; sk text; tie text;
        lim int := least(greatest(coalesce(p_limit, 50), 1), 5000); off_ int := greatest(coalesce(p_offset, 0), 0); gkeys text[]; list text[]; n bigint; sums jsonb;
begin
  if report_source_name(src) is null then return jsonb_build_object('allowed', false, 'reason', 'There is no such list.'); end if;
  select array_agg(x.k order by x.i) into cols from (select a.k, min(a.i) as i from jsonb_array_elements_text(case when jsonb_typeof(p_spec -> 'columns') = 'array' then p_spec -> 'columns' else '[]' end) with ordinality a(k, i)
    join report_columns() rc on rc.source = src and rc.k = a.k group by a.k) x;
  if cols is null then select array_agg(k order by o) into cols from report_columns() where source = src and d; end if;
  select array_agg(a.k order by a.i) into grp from jsonb_array_elements_text(case when jsonb_typeof(p_spec -> 'group') = 'array' then p_spec -> 'group' else '[]' end) with ordinality a(k, i) join report_columns() rc on rc.source = src and rc.k = a.k where a.i <= 4;

  for f in select value from jsonb_array_elements(case when jsonb_typeof(p_spec -> 'filters') = 'array' then p_spec -> 'filters' else '[]' end) limit 20 loop
    select * into c from report_columns() where source = src and k = f ->> 'k';
    if not found then return jsonb_build_object('allowed', false, 'reason', format('This list has no column %s.', left(f ->> 'k', 40))); end if;
    op := f ->> 'op'; v := f ->> 'v';
    if op = 'blank' then w := w || format('(%I is null or %I::text = '''')', c.k, c.k); continue; elsif op = 'not_blank' then w := w || format('(%I is not null and %I::text <> '''')', c.k, c.k); continue; end if;
    if op in ('one_of', 'none_of') then   -- a list of values
      if jsonb_typeof(f -> 'v') is distinct from 'array' then continue; end if;
      select array_agg(x) into list from jsonb_array_elements_text(f -> 'v') x;
      w := w || case when op = 'one_of' then format('%I::text = any (%L::text[])', c.k, list) else format('(%I is null or %I::text <> all (%L::text[]))', c.k, c.k, list) end;
      continue;
    end if;
    if nullif(trim(v), '') is null then continue; end if;   -- a filter not filled in yet
    begin
      if c.t = 'date' then
        rng := report_when(v);
        if rng is not null then w := w || format('%I <@ %L::daterange', c.k, rng); continue; end if;
        w := w || format('%I %s %L::date', c.k, case op when 'from' then '>=' when 'to' then '<=' when 'not' then '<>' else '=' end, v::date);
      elsif c.t in ('money', 'number') then
        w := w || format('%I %s %L::numeric', c.k, case op when 'from' then '>=' when 'to' then '<=' when 'not' then '<>' else '=' end, replace(replace(v, ',', ''), '$', '')::numeric);
      elsif c.t = 'yes' then w := w || format('%I = %L::boolean', c.k, v::boolean);
      elsif op = 'has' then w := w || format('%I ilike %L', c.k, '%' || replace(replace(replace(v, '\', '\\'), '%', '\%'), '_', '\_') || '%');
      elsif op = 'starts' then w := w || format('%I ilike %L', c.k, replace(replace(replace(v, '\', '\\'), '%', '\%'), '_', '\_') || '%');
      elsif op = 'from' then w := w || format('%I >= %L', c.k, v); elsif op = 'to' then w := w || format('%I <= %L', c.k, v);
      elsif op = 'not' then w := w || format('lower(coalesce(%I, '''')) <> lower(%L)', c.k, v); else w := w || format('lower(%I) = lower(%L)', c.k, v); end if;
    exception when others then return jsonb_build_object('allowed', false, 'reason', format('%s: "%s" is not a %s.', c.label, left(v, 40), case c.t when 'date' then 'date' when 'yes' then 'yes or no' else 'number' end)); end;
  end loop;
  if q is not null then
    select '(' || string_agg(format('%I::text ilike %L', k, '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%'), ' or ') || case when replace(replace(q, ',', ''), '$', '') ~ '^\d+(\.\d{1,2})?$'
        then coalesce((select ' or ' || string_agg(format('%I = %L::numeric', k, replace(replace(q, ',', ''), '$', '')), ' or ') from report_columns() where source = src and t = 'money'), '') else '' end || ')'
      into sql from report_columns() where source = src and s;
    w := w || sql;
  end if;
  sql := format(' from %I%s', 'rep_' || src, case when cardinality(w) > 0 then ' where ' || array_to_string(w, ' and ') else '' end);

  sk := p_spec -> 'sort' ->> 'k';
  if grp is not null then
    -- one row for each group: the columns that make it, how many, and each amount added up
    select array_agg(k order by o) into cols from report_columns() where source = src and t = 'money' and (jsonb_typeof(p_spec -> 'columns') is distinct from 'array' or p_spec -> 'columns' ? k) and not k = any (grp);
    sel := (select string_agg(format('%I', g), ', ' order by i) from unnest(grp) with ordinality u(g, i)) || ', count(*) as rows_' || coalesce((select string_agg(format(', sum(%I) as %I', x, x), '' order by i) from unnest(cols) with ordinality u(x, i)), '');
    gkeys := grp || 'rows_'::text || coalesce(cols, '{}');
    ord := case when sk = any (gkeys) then format('%I %s nulls last, ', sk, case when (p_spec -> 'sort' ->> 'desc')::boolean then 'desc' else 'asc' end) else '' end || (select string_agg(i::text, ', ') from generate_series(1, cardinality(grp)) i);
    execute format('with g as materialized (select %s%s group by %s) select jsonb_build_object(''total'', (select count(*) from g), ''rows'', (select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from (select * from g order by %s limit %s offset %s) x), ''sums'', (select jsonb_build_object(''rows_'', sum(rows_)%s) from g))',
      sel, sql, (select string_agg(i::text, ', ') from generate_series(1, cardinality(grp)) i), ord, lim, off_, coalesce((select string_agg(format(', %L, sum(%I)', x, x), '') from unnest(cols) x), '')) into r;
    return r || jsonb_build_object('allowed', true, 'grouped', true, 'columns', (select jsonb_agg(jsonb_build_object('k', y.k, 'label', coalesce(rc.label, 'How many'), 't', coalesce(rc.t, 'number')) order by y.i)
      from unnest(gkeys) with ordinality y(k, i) left join report_columns() rc on rc.source = src and rc.k = y.k));
  end if;

  tie := case src when 'journal' then 'line' when 'budget' then 'account' when 'vendors' then 'key' when 'payments' then 'number' when 'pay' then 'run' else 'id' end;
  ord := case when exists (select 1 from report_columns() where source = src and k = sk) then format('%I %s nulls last, ', sk, case when (p_spec -> 'sort' ->> 'desc')::boolean then 'desc' else 'asc' end)
              else case src when 'budget' then '' when 'vendors' then 'name, ' when 'entries' then 'entry_date desc, ' when 'journal' then 'entry_date desc, ' when 'invoices' then 'received desc nulls last, ' when 'orders' then 'issued desc nulls last, '
                when 'requests' then 'asked desc, ' when 'payments' then 'paid_on desc, ' when 'receipts' then 'received_on desc, ' when 'pay' then 'pay_date desc, person, ' when 'paychecks' then 'pay_date desc, ' else '' end end || format('%I%s', tie, case when src in ('budget', 'vendors') then '' else ' desc' end);
  tot := coalesce((select string_agg(format(', %L, sum(%I)', k, k), '') from report_columns() where source = src and t = 'money' and k = any (cols)), '');
  sel := (select string_agg(format('%I', x), ', ' order by i) from unnest(cols) with ordinality u(x, i));
  execute 'select count(*)' || sql into n;
  execute format('select jsonb_build_object(''rows'', (select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from (select %s%s%s order by %s limit %s offset %s) x))', sel,
    -- each row carries its own record's key, whatever columns are shown, so a button beside it always knows its record
    format(', %I as key_', case src when 'vendors' then 'key' when 'budget' then 'account' when 'accounts' then 'account' when 'journal' then 'entry' when 'pay' then 'run' else 'id' end), sql, ord, lim, off_) into r;
  -- adding up a long list is asked for on its own, so the first page is not held up by it
  if (p_spec ->> 'sums')::boolean and tot <> '' then execute format('select jsonb_build_object(%s)%s', substr(tot, 3), sql) into sums; r := r || jsonb_build_object('sums', sums); end if;
  return r || jsonb_build_object('allowed', true, 'total', n, 'columns', (select jsonb_agg(jsonb_build_object('k', rc.k, 'label', rc.label, 't', rc.t) order by y.i) from unnest(cols) with ordinality y(k, i) join report_columns() rc on rc.source = src and rc.k = y.k));
end $$;

-- ------------------------------------------------------------------ saved lists and reports
create table saved_reports (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null references people(id) on delete cascade deferrable,
  name text not null check (length(name) between 2 and 80), note text,
  screen text,                                  -- the screen whose list it shapes; none for a report of its own
  spec jsonb not null check (jsonb_typeof(spec) = 'object' and pg_column_size(spec) < 8000),
  shared boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
select _org_table('saved_reports');
create unique index on saved_reports (org_id, owner, coalesce(screen, ''), lower(name));

create function my_reports() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', current_person_id() is not null, 'reports', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name, 'note', r.note, 'screen', r.screen, 'spec', r.spec, 'shared', r.shared,
      'mine', r.owner = current_person_id(), 'by', p.full_name, 'source', report_source_name(r.spec ->> 'source'), 'updated_at', r.updated_at) order by r.owner <> current_person_id(), lower(r.name))
    from saved_reports r join people p on p.id = r.owner
   where (r.owner = current_person_id() or r.shared) and case when r.spec ->> 'source' in ('pay', 'paychecks') then payroll_staff() else finance_staff() or reads_all() end), '[]')) $$;

-- A shared report shares the question, never the answer: each reader sees only the rows they could already open.
create function save_report(p_name text, p_spec jsonb, p_screen text default null, p_shared boolean default false, p_note text default null, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); id_ uuid;
begin
  if me is null or coalesce(current_level(), 0) not between 1 and 6 then return jsonb_build_object('allowed', false, 'reason', 'Only district staff save reports.'); end if;
  if length(trim(coalesce(p_name, ''))) not between 2 and 80 then return jsonb_build_object('allowed', false, 'reason', 'Give it a name, 2 to 80 letters.'); end if;
  if report_source_name(p_spec ->> 'source') is null then return jsonb_build_object('allowed', false, 'reason', 'Choose what the report is about.'); end if;
  if pg_column_size(p_spec) > 7500 then return jsonb_build_object('allowed', false, 'reason', 'That report has too many filters to save.'); end if;
  if p_id is not null then
    update saved_reports set name = trim(p_name), spec = p_spec - 'q' - 'sums', shared = coalesce(p_shared, false), note = nullif(trim(p_note), ''), updated_at = now() where id = p_id and owner = me returning id into id_;
    if id_ is null then return jsonb_build_object('allowed', false, 'reason', 'Only whoever saved it can change it. Save a copy of your own.'); end if;
  else
    if (select count(*) from saved_reports where owner = me) >= 200 then return jsonb_build_object('allowed', false, 'reason', 'You have 200 saved. Delete one first.'); end if;
    insert into saved_reports (owner, name, spec, screen, shared, note) values (me, trim(p_name), p_spec - 'q' - 'sums', nullif(p_screen, ''), coalesce(p_shared, false), nullif(trim(p_note), ''))
      on conflict (org_id, owner, coalesce(screen, ''), lower(name)) do update set spec = excluded.spec, shared = excluded.shared, note = coalesce(excluded.note, saved_reports.note), updated_at = now() returning id into id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create function delete_report(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  delete from saved_reports where id = p_id and owner = current_person_id();
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Only whoever saved it can delete it.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ choosing from thousands
-- Every vendor or account in one answer: a district with 6,000 accounts asked ten times for a drop-down before.
create function record_names(p_kinds text[]) returns jsonb language sql stable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_array(r.id, r.kind, r.key, r.name, case when r.kind = 'account_code' then r.data -> 'fasrg' ->> 'object' end, case when r.kind = 'account_code' then r.data -> 'fasrg' ->> 'fund' end)), '[]') from records r where r.kind = any (p_kinds) $$;

create index if not exists journal_entries_date on journal_entries (org_id, entry_date desc, id desc);
create index if not exists invoices_received on invoices (org_id, received desc, id desc);
create index if not exists invoices_vendor on invoices (vendor);
create index if not exists purchase_orders_issued on purchase_orders (org_id, issued_at desc, id desc);
create index if not exists purchase_orders_vendor on purchase_orders (vendor);
create index if not exists payments_paid on payments (org_id, paid_on desc, number desc);
create index if not exists payments_vendor on payments (vendor);

-- ------------------------------------------------------------------ the Reports screen
insert into app_menu_screens (stack, screen, needs) values
  ('business_office', 'Reports', array['part:work:accounts_payable', 'part:work:purchasing', 'part:work:payroll']::text[]);
do $do$ declare def text := pg_get_functiondef('_list_download_offered(text, text)'::regprocedure); was text := $s$'Old checks', $s$; begin
  if (length(def) - length(replace(def, was, ''))) / length(was) <> 1 then raise exception '0604: _list_download_offered has changed'; end if;
  execute replace(def, was, was || $s$'Reports', $s$);
end $do$;

select _hand_functions_to_app();
