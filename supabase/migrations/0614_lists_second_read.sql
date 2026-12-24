-- 0614: what a second reader found in the lists, the reports, the phone's finance screens and the move to Central time
-- (0604, 0610, 0611). docs/work-orders/2026-12-24-second-read-lists.md. Each fault has a check in
-- stacks/finance/tests/lists_second_read.test.sql, core/tests/lists_second_read_demo.test.sql or core/tests/district_day.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n = 0 or (p_times > 0 and n <> p_times) then raise exception '0614: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ a bill, an order or a request split across accounts
-- The plain lists named one account for a bill paid from three, and added the whole bill to it. Now the plain list names every
-- account it is split across, and these lists hold one row for each account, with that account's part. The parts always add up
-- to the whole: what has no account yet, or none the reader may see, is a row with no account.
create or replace view rep_invoices with (security_invoker = true) as
  select i.id, i.invoice_no, i.invoice_date, i.received, v.name as vendor, v.key as vendor_key, i.amount, i.tax, i.pay_amount, i.po, i.category,
         coalesce((select string_agg(r.key, ', ' order by r.key) from invoice_accounts x join records r on r.id = x.account where x.invoice = i.id), a.key) as account,
         coalesce((select string_agg(r.name, ', ' order by r.key) from invoice_accounts x join records r on r.id = x.account where x.invoice = i.id), a.name) as account_name,
         coalesce((select string_agg(distinct r.data -> 'fasrg' ->> 'fund', ', ') from invoice_accounts x join records r on r.id = x.account where x.invoice = i.id), a.data -> 'fasrg' ->> 'fund') as fund,
         coalesce((select string_agg(distinct r.data -> 'fasrg' ->> 'function', ', ') from invoice_accounts x join records r on r.id = x.account where x.invoice = i.id), a.data -> 'fasrg' ->> 'function') as function,
         coalesce((select string_agg(distinct r.data -> 'fasrg' ->> 'object', ', ') from invoice_accounts x join records r on r.id = x.account where x.invoice = i.id), a.data -> 'fasrg' ->> 'object') as object,
         i.status, i.run, e.full_name as entered_by, p.full_name as approved_by, i.note
    from invoices i left join records v on v.id = i.vendor left join records a on a.id = i.account left join people e on e.id = i.entered_by left join people p on p.id = i.approved_by;

create function split_bills() returns setof text language sql stable security definer set search_path = public as $$
  select distinct x.invoice from invoice_accounts x where current_level() between 1 and 5 and app_staff('business_office', 'projects') $$;
grant execute on function split_bills() to authenticated;
create view rep_invoice_accounts with (security_invoker = true) as
  with s as (select x.invoice, x.account, x.amount, i.amount as whole, i.tax, i.pay_amount, sum(x.amount) over w as total, row_number() over (w order by x.amount desc, x.account) as rn
               from invoice_accounts x join invoices i on i.id = x.invoice window w as (partition by x.invoice)),
       r as (select s.*, round(tax * amount / nullif(total, 0), 2) as tax_, round(pay_amount * amount / nullif(total, 0), 2) as pay_ from s),
       -- the largest part takes the odd cent of the tax and of what is to be paid
       z as (select invoice, account, amount, tax_ + case when rn = 1 then tax - sum(tax_) over (partition by invoice) else 0 end as tax, pay_ + case when rn = 1 then pay_amount - sum(pay_) over (partition by invoice) else 0 end as pay_amount from r
             union all select invoice, null, whole - total, null, null from s where rn = 1 and whole <> total
             -- someone who can't read the parts of a bill sees it with no account, never whole on its first one
             union all select i.id, case when not (select finance_staff() or reads_all()) and i.id in (select split_bills()) then null else coalesce(i.account, (select o.account from purchase_orders o where o.id = i.po and not o.lined)) end, i.amount, i.tax, i.pay_amount from invoices i where not exists (select 1 from invoice_accounts x where x.invoice = i.id))
  select q.id, q.invoice_no, q.invoice_date, q.received, q.vendor, q.vendor_key, z.amount, z.tax, z.pay_amount, q.po, q.category, a.key as account, a.name as account_name,
         a.data -> 'fasrg' ->> 'fund' as fund, a.data -> 'fasrg' ->> 'function' as function, a.data -> 'fasrg' ->> 'object' as object, q.status, q.run, q.entered_by, q.approved_by, q.note
    from z join rep_invoices q on q.id = z.invoice left join records a on a.id = z.account;

create or replace view rep_orders with (security_invoker = true) as
  select o.id, q.title, o.issued_at::date as issued, v.name as vendor, v.key as vendor_key, o.amount, o.status, o.department,
         case when o.lined then coalesce((select string_agg(distinct r.key, ', ') from requisition_lines l join requisition_line_accounts x on x.line = l.id join records r on r.id = x.account where l.requisition = o.requisition or l.po = o.id), a.key) else a.key end as account,
         case when o.lined then coalesce((select string_agg(distinct r.name, ', ') from requisition_lines l join requisition_line_accounts x on x.line = l.id join records r on r.id = x.account where l.requisition = o.requisition or l.po = o.id), a.name) else a.name end as account_name,
         case when o.lined then coalesce((select string_agg(distinct r.data -> 'fasrg' ->> 'fund', ', ') from requisition_lines l join requisition_line_accounts x on x.line = l.id join records r on r.id = x.account where l.requisition = o.requisition or l.po = o.id), a.data -> 'fasrg' ->> 'fund') else a.data -> 'fasrg' ->> 'fund' end as fund,
         o.requisition, c.key as contract, coalesce(o.blanket, false) as blanket, o.received_at::date as received, p.full_name as issued_by
    from purchase_orders o left join requisitions q on q.id = o.requisition left join records v on v.id = o.vendor left join records a on a.id = o.account left join records c on c.id = o.contract left join people p on p.id = o.issued_by;

create view rep_order_accounts with (security_invoker = true) as
  with s as (select y.id, y.account, sum(y.amount) as amount from (
               select o.id, x.account, x.amount from purchase_orders o join requisition_lines l on l.requisition = o.requisition join requisition_line_accounts x on x.line = l.id where o.lined
               union all select o.id, x.account, x.amount from purchase_orders o join requisition_lines l on l.po = o.id and l.requisition is null join requisition_line_accounts x on x.line = l.id where o.lined) y group by 1, 2 having sum(y.amount) <> 0),
       z as (select * from s
             union all select o.id, null, o.amount - coalesce(t.amount, 0) from purchase_orders o left join (select id, sum(amount) as amount from s group by 1) t on t.id = o.id where o.lined and o.amount <> coalesce(t.amount, 0)
             union all select o.id, o.account, o.amount from purchase_orders o where not o.lined)
  select q.id, q.title, q.issued, q.vendor, q.vendor_key, z.amount, q.status, q.department, a.key as account, a.name as account_name, a.data -> 'fasrg' ->> 'fund' as fund,
         q.requisition, q.contract, q.blanket, q.received, q.issued_by
    from z join rep_orders q on q.id = z.id left join records a on a.id = z.account;

create or replace view rep_requests with (security_invoker = true) as
  select r.id, r.title, r.created_at::date as asked, r.department, v.name as vendor, r.amount, r.status,
         case when r.lined then coalesce((select string_agg(distinct k.key, ', ') from requisition_lines l join requisition_line_accounts x on x.line = l.id join records k on k.id = x.account where l.requisition = r.id), a.key) else a.key end as account,
         case when r.lined then coalesce((select string_agg(distinct k.name, ', ') from requisition_lines l join requisition_line_accounts x on x.line = l.id join records k on k.id = x.account where l.requisition = r.id), a.name) else a.name end as account_name,
         case when r.lined then coalesce((select string_agg(distinct k.data -> 'fasrg' ->> 'fund', ', ') from requisition_lines l join requisition_line_accounts x on x.line = l.id join records k on k.id = x.account where l.requisition = r.id), a.data -> 'fasrg' ->> 'fund') else a.data -> 'fasrg' ->> 'fund' end as fund,
         p.full_name as asked_by, r.buy_category as buying, r.note
    from requisitions r left join records v on v.id = r.vendor left join records a on a.id = r.account left join people p on p.id = r.requested_by;

create view rep_request_accounts with (security_invoker = true) as
  with s as (select l.requisition as id, x.account, sum(x.amount) as amount from requisition_lines l join requisition_line_accounts x on x.line = l.id where l.requisition is not null group by 1, 2 having sum(x.amount) <> 0),
       z as (select s.* from s join requisitions r on r.id = s.id and r.lined
             union all select r.id, null, r.amount - coalesce(t.amount, 0) from requisitions r left join (select id, sum(amount) as amount from s group by 1) t on t.id = r.id where r.lined and r.amount <> coalesce(t.amount, 0)
             union all select r.id, r.account, r.amount from requisitions r where not r.lined)
  select q.id, q.title, q.asked, q.department, q.vendor, z.amount, q.status, a.key as account, a.name as account_name, a.data -> 'fasrg' ->> 'fund' as fund, q.asked_by, q.buying, q.note
    from z join rep_requests q on q.id = z.id left join records a on a.id = z.account;

do $$ declare v text; begin
  foreach v in array array['rep_invoice_accounts', 'rep_order_accounts', 'rep_request_accounts'] loop
    execute format('revoke all on %I from public, anon', v); execute format('grant select on %I to authenticated, k12_app', v);
  end loop; end $$;

-- The by-account lists have the plain list's columns, with the account shown to begin with.
do $do$ begin
  perform pg_temp.swap('report_columns()', $x$split_part(x.c, '|', 2), split_part$x$, $x$case when x.source like '%\_accounts' and split_part(x.c, '|', 1) = 'amount' then 'Amount in the account' else split_part(x.c, '|', 2) end, split_part$x$);
  perform pg_temp.swap('report_columns()', $x$x.c like '%|%|%|%d%' from$x$, $x$x.c like '%|%|%|%d%' or (x.source like '%\_accounts' and split_part(x.c, '|', 1) in ('account', 'account_name')) from$x$);
  perform pg_temp.swap('report_columns()', $x$) v(source, cols), unnest(v.cols)$x$, $x$) b(source, cols) cross join lateral (select b.source, b.cols union all select rtrim(b.source, 's') || '_accounts', b.cols where b.source in ('invoices', 'orders', 'requests')) v, unnest(v.cols)$x$);
  perform pg_temp.swap('report_source_name(text)', $x$('ledger', 'Budget ledger'),$x$, $x$('ledger', 'Budget ledger'), ('invoice_accounts', 'Bills by account'), ('order_accounts', 'Purchase orders by account'), ('request_accounts', 'Purchase requests by account'),$x$);

-- ------------------------------------------------------------------ the one reader of every list
  perform pg_temp.swap('run_report(jsonb,integer,integer)', 'n bigint; sums jsonb;', 'n bigint; sums jsonb; said text; base text;');
  -- A plain list filtered or added up by account, fund, function or object is answered from the list by account
  perform pg_temp.swap('run_report(jsonb,integer,integer)', $x$  select array_agg(x.k order by x.i) into cols from$x$, $x$  if src in ('invoices', 'orders', 'requests') and (exists (select 1 from jsonb_array_elements_text(case when jsonb_typeof(p_spec -> 'group') = 'array' then p_spec -> 'group' else '[]' end) g where g in ('account', 'account_name', 'fund', 'function', 'object'))
      or exists (select 1 from jsonb_array_elements(case when jsonb_typeof(p_spec -> 'filters') = 'array' then p_spec -> 'filters' else '[]' end) g
                  where g ->> 'k' in ('account', 'account_name', 'fund', 'function', 'object') and (g ->> 'op' in ('blank', 'not_blank') or trim(coalesce(g ->> 'v', '')) <> ''))) then
    src := rtrim(src, 's') || '_accounts';
  end if;
  if src like '%\_accounts' then said := 'Split across accounts, it counts once in each, with that account''s part of the amount.'; end if;
  base := case when src like '%\_accounts' then replace(src, '_accounts', 's') else src end;
  if jsonb_typeof(p_spec -> 'filters') = 'array' and jsonb_array_length(p_spec -> 'filters') > 20 then
    return jsonb_build_object('allowed', false, 'reason', 'A list takes 20 filters at most. Remove some, or use "is one of" for several values of the same column.');
  end if;
  select array_agg(x.k order by x.i) into cols from$x$);
  -- A fiscal year can be a word, so a saved list means the same thing next year
  perform pg_temp.swap('run_report(jsonb,integer,integer)', $x$      elsif c.t in ('money', 'number') then
$x$, $x$      elsif c.t in ('money', 'number') then
        if c.k = 'fiscal_year' and v in ('this_year', 'last_year', 'next_year') then v := (fiscal_year(current_date) + case v when 'last_year' then -1 when 'next_year' then 1 else 0 end)::text; end if;
$x$);
  -- Every order ends on something no two rows share, or a page repeats one row and skips another
  perform pg_temp.swap('run_report(jsonb,integer,integer)', $x$  tie := case src when 'journal' then 'line' when 'budget' then 'account' when 'vendors' then 'key' when 'payments' then 'number' when 'pay' then 'run' else 'id' end;$x$,
    $x$  tie := case src when 'journal' then 'line desc' when 'budget' then 'account, fiscal_year desc' when 'accounts' then 'account' when 'vendors' then 'key' when 'payments' then 'number desc nulls last, id desc' when 'pay' then 'run desc, person, employee_id, kind, code, account, amount desc, hours, rate' else 'id desc' || case when src <> base then ', account' else '' end end;$x$);
  perform pg_temp.swap('run_report(jsonb,integer,integer)', $x$|| format('%I%s', tie, case when src in ('budget', 'vendors') then '' else ' desc' end);$x$, '|| tie;');
  perform pg_temp.swap('run_report(jsonb,integer,integer)', $x$              else case src when 'budget' then ''$x$, $x$              else case base when 'budget' then ''$x$);
  perform pg_temp.swap('run_report(jsonb,integer,integer)', $x$return r || jsonb_build_object('allowed', true, 'grouped', true,$x$, $x$return r || jsonb_build_object('allowed', true, 'grouped', true, 'note', said,$x$);
  perform pg_temp.swap('run_report(jsonb,integer,integer)', $x$return r || jsonb_build_object('allowed', true, 'total', n,$x$, $x$return r || jsonb_build_object('allowed', true, 'total', n, 'note', said,$x$);

-- ------------------------------------------------------------------ saving a list or a report
  -- Only someone who may build that kind of report saves one: a shared one shows its name to the whole office
  perform pg_temp.swap('save_report(text,jsonb,text,boolean,text,uuid)', $x$  if pg_column_size(p_spec) > 7500 then$x$, $x$  if not coalesce(case when p_spec ->> 'source' in ('pay', 'paychecks') then payroll_staff() else finance_staff() or reads_all() end, false) then return jsonb_build_object('allowed', false, 'reason', 'Only the office that works with that list saves reports on it. Ask the business office for a copy.'); end if;
  if jsonb_typeof(p_spec -> 'filters') = 'array' and jsonb_array_length(p_spec -> 'filters') > 20 then return jsonb_build_object('allowed', false, 'reason', 'A list takes 20 filters at most. Remove some, then save it.'); end if;
  if exists (select 1 from saved_reports r where r.owner = me and coalesce(r.screen, '') = coalesce(case when p_id is null then nullif(p_screen, '') else (select o.screen from saved_reports o where o.id = p_id) end, '') and lower(r.name) = lower(trim(p_name)) and r.id is distinct from p_id) then
    return jsonb_build_object('allowed', false, 'reason', format('You already have one called "%s". Give this one another name, or open that one and change it.', trim(p_name))); end if;
  if pg_column_size(p_spec) > 7500 then$x$);

-- ------------------------------------------------------------------ the phone
  -- 0611 moved the website to the district's day; the phone still read these times as London's
  perform pg_temp.swap('business_app_gate(text)', $x$'today', (now() at time zone _tz())::date,$x$, $x$'today', (now() at time zone _tz())::date, 'tz', _tz(),$x$);
  perform pg_temp.swap('business_app_screen(text,text)', $x$at time zone 'UTC'$x$, $x$at time zone (g ->> 'tz')$x$, 0);
  perform pg_temp.swap('business_app_screen(text,text)', $x$fyr := case when extract(month from today) >= 7 then extract(year from today)::int + 1 else extract(year from today)::int end;$x$, 'fyr := fiscal_year(today);');
  -- Receipts name families and what they paid: the website offers no download of them, and the phone no share
  perform pg_temp.swap('business_app_screen(text,text)', $x$jsonb_build_object('title', 'Waiting to be deposited',$x$, $x$jsonb_build_object('title', 'Waiting to be deposited', 'share', false,$x$);
  perform pg_temp.swap('business_app_screen(text,text)', $x$jsonb_build_object('title', 'Deposits', 'empty', 'No deposits yet.',$x$, $x$jsonb_build_object('title', 'Deposits', 'share', false, 'empty', 'No deposits yet.',$x$);
  perform pg_temp.swap('business_app_report(uuid,text)', $x$not in ('pay', 'paychecks')$x$, $x$not in ('pay', 'paychecks', 'receipts')$x$);
  perform pg_temp.swap('business_app_report(uuid,text)', $x$and k <> f.money and$x$, $x$and k is distinct from f.money and$x$);
  perform pg_temp.swap('business_app_report(uuid,text)', $x$(r ->> 'source') || '.', r ->> 'note')$x$, $x$(r ->> 'source') || '.', r ->> 'note', a ->> 'note')$x$);
  -- A pay run says how many exceptions there are, not how many of them it sent; a search finds a paycheck past the first 200
  perform pg_temp.swap('payroll_run_app(text,text)', 'declare v_people int;', 'declare v_people int; v_ex int;');
  perform pg_temp.swap('payroll_run_app(text,text)', $x$  select count(distinct person) into v_people from pay_run_lines where run = r.id;$x$, $x$  select count(*) into v_ex from pay_run_exceptions where run = r.id;
  select count(distinct person) into v_people from pay_run_lines where run = r.id;$x$);
  perform pg_temp.swap('payroll_run_app(text,text)', $x$case when jsonb_array_length(ex) = 0 then$x$, $x$case when v_ex = 0 then$x$);
  perform pg_temp.swap('payroll_run_app(text,text)', $x$format('%s to review, none blocking.', jsonb_array_length(ex))$x$, $x$format('%s to review, none blocking.', to_char(v_ex, 'FM999,999'))$x$);
  perform pg_temp.swap('payroll_run_app(text,text)', $x$from (select * from paychecks where run = r.id order by number limit 200) c$x$, $x$from (select y.* from paychecks y left join people n on n.id = y.person where y.run = r.id
                          and (nullif(trim(p_q), '') is null or n.full_name ilike '%' || trim(p_q) || '%' or y.number::text = trim(p_q)) order by y.number limit 200) c$x$);

-- ------------------------------------------------------------------ the fiscal year a district keeps
  perform pg_temp.swap('whoami()', $x$'demo_mode', demo_mode(),$x$, $x$'demo_mode', demo_mode(), 'fiscal_start', coalesce(setting_num('fiscal_year_start_month'), 7)::int,$x$);
  perform pg_temp.swap('account_page(text,integer)', $x$'year', y.fy,$x$, $x$'year', y.fy, 'starts', fiscal_year_start(y.fy), 'ends', fiscal_year_start(y.fy + 1) - 1,$x$);

-- ------------------------------------------------------------------ what still leaned on a clock kept in London (0611)
  -- An order brought over kept its date as midnight in London, which is the evening before in Texas: July 1 fell in the old year
  perform pg_temp.swap('import_open_po(text,text,text,text,numeric,date,text)', 'coalesce(p_issued_on, current_date)::timestamptz)', $x$(coalesce(p_issued_on, _access_today()) + time '12:00') at time zone _tz())$x$);
  perform pg_temp.swap('import_order_line(text,text,text,integer,text,numeric,text,numeric,text,text,numeric,date,text)', 'coalesce(p_issued_on, current_date)::timestamptz,', $x$(coalesce(p_issued_on, _access_today()) + time '12:00') at time zone _tz(),$x$);
  perform pg_temp.swap('backup_download(uuid)', $x$b.finished_at at time zone 'UTC'$x$, $x$b.finished_at at time zone _tz()$x$);
end $do$;

-- The orders already brought over: midnight in London becomes noon at home on the same day. Run again, it finds none.
update purchase_orders o set issued_at = ((o.issued_at at time zone 'UTC')::date + time '12:00') at time zone 'America/Chicago'
  from carried_over c where c.kind = 'purchase_order' and c.ref = o.id and c.org_id = o.org_id
   and o.issued_at = date_trunc('day', o.issued_at at time zone 'UTC') at time zone 'UTC';

alter function _backups_due(uuid) set timezone = 'UTC';   -- its hour is kept in UTC, and the settings screen says so
alter function _elv_report(uuid) set timezone = 'UTC';    -- a report's fingerprint is made from its words, times among them

select _hand_functions_to_app();
