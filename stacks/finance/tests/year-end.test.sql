-- BF-20 (first part) Closing a fiscal year to fund balance (0113).
-- Run: core/tests/run.sh stacks/finance/tests/year-end.test.sql
--
-- Tom: Maintenance, Clerk. Tess: Accounts Payable, Manager. Ray: Accounts Payable, Specialist. The CFO is the chief over finance.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select fiscal_year() - 1 as fy \gset
select fiscal_year() - 2 as prior \gset
select fiscal_year_start(:fy) as y0 \gset
select (fiscal_year_start(:fy + 1) - 1) as y1 \gset
select fiscal_year_start(:prior) as p0 \gset
reset role;
select control_account('cash', '199') as cash \gset
select control_account('ap', '199') as ap \gset
set role authenticated;
select t_ok(t_allowed(save_account_code('199-00-5749.00-001', 'Local revenue - other', '199', '00', '5749', '001', '99', '00')), 'A revenue account exists');

create function pg_temp.entry(p_date date, p_what text, p_lines jsonb) returns text language plpgsql as $$
declare r jsonb; begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000014', false);
  r := create_journal_entry(p_date, p_what, p_lines);
  if not (r ->> 'allowed')::boolean then raise exception 'draft refused: %', r ->> 'reason'; end if;
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000013', false);
  r := post_journal_entry(r ->> 'id');
  if not (r ->> 'allowed')::boolean then raise exception 'post refused: %', r ->> 'reason'; end if;
  return r ->> 'id';
end $$;
create function pg_temp.l(p_account text, p_debit numeric, p_credit numeric) returns jsonb language sql as $$
  select jsonb_build_object('account', p_account, 'debit', p_debit, 'credit', p_credit) $$;
-- Close every month of a fiscal year but the last p_leave, as the CFO.
create function pg_temp.close_months(p_fy int, p_leave int default 0) returns int language plpgsql as $$
declare m date; n int := 0; r jsonb; begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', false);
  for m in select generate_series(fiscal_year_start(p_fy), fiscal_year_start(p_fy) + interval '11 months' - (p_leave || ' months')::interval, interval '1 month')::date loop
    continue when exists (select 1 from fiscal_periods p where p.month_start = m and p.status = 'Closed');
    r := close_period(m, 'test');
    if not (r ->> 'allowed')::boolean then raise exception 'close % refused: %', m, r ->> 'reason'; end if;
    n := n + 1;
  end loop;
  return n;
end $$;

-- The year before: 200 received. The year being closed: 1,000 received, 300 and 50 spent. This year: 70 received.
select pg_temp.entry(:'p0'::date + 20, 'Received the year before', jsonb_build_array(pg_temp.l('199-1110', 200, 0), pg_temp.l('199-00-5749.00-001', 0, 200)));
select pg_temp.entry(:'y0'::date + 10, 'Received in the year', jsonb_build_array(pg_temp.l('199-1110', 1000, 0), pg_temp.l('199-00-5749.00-001', 0, 1000)));
select pg_temp.entry(:'y0'::date + 40, 'Supplies in the year', jsonb_build_array(pg_temp.l('SUP', 300, 0), pg_temp.l('199-1110', 0, 300)));
select pg_temp.entry(:'y1'::date, 'Legal bill owed at year end', jsonb_build_array(pg_temp.l('LEGAL', 50, 0), pg_temp.l('199-2110', 0, 50)));
select pg_temp.entry(current_date, 'Received this year', jsonb_build_array(pg_temp.l('199-1110', 70, 0), pg_temp.l('199-00-5749.00-001', 0, 70)));

-- ===== The preview =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(close_fiscal_year(:fy)), 'Someone outside finance cannot preview a year-end close');
select set_config('request.jwt.claim.sub', :'RAY', false);
select (select count(*) from journal_entries) as before \gset
select close_fiscal_year(:fy) as dry \gset
select t_ok(t_allowed(:'dry'::jsonb) and ((:'dry'::jsonb) ->> 'dry_run')::boolean and (select count(*) from journal_entries) = :before,
  'Finance staff can preview the close, and the preview posts nothing');
select t_ok((select bool_and((select sum((l ->> 'debit')::numeric) = sum((l ->> 'credit')::numeric) from jsonb_array_elements(e -> 'lines') l))
               from jsonb_array_elements((:'dry'::jsonb) -> 'entries') e), 'Each fund''s closing entry balances');
select t_ok(((:'dry'::jsonb) -> 'checklist' ->> 'fund_balance_object') = '3600', 'It closes to object 3600, unassigned fund balance, unless the district set another');
select t_ok(jsonb_array_length((:'dry'::jsonb) -> 'checklist' -> 'months_open') = 12 and ((:'dry'::jsonb) -> 'checklist' ->> 'prior_year_open')::boolean,
  'The checklist says every month is still open, and that the year before has not been closed');

-- ===== What stops a close =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(close_fiscal_year(:fy, false)), 'A Manager cannot close a year');
select set_config('request.jwt.claim.sub', :'CFO', false);
select close_fiscal_year(:fy, false) as r1 \gset
select t_ok(not t_allowed(:'r1'::jsonb) and (:'r1'::jsonb ->> 'reason') like '%month%', 'A year with months still open cannot close, and the reason says so');
select pg_temp.close_months(:prior);
select pg_temp.close_months(:fy, 1);
select close_fiscal_year(:fy, false) as r2 \gset
select t_ok(not t_allowed(:'r2'::jsonb) and (:'r2'::jsonb ->> 'reason') like '%' || to_char(:'y1'::date, 'FMMonth YYYY') || '%',
  'With one month left open, the reason names it');
select pg_temp.close_months(:fy);
select close_fiscal_year(:fy, false) as r3 \gset
select t_ok(not t_allowed(:'r3'::jsonb) and (:'r3'::jsonb ->> 'reason') like '%' || :prior || '%',
  'A year cannot close while the year before it is still open');
select t_ok(exists (select 1 from fiscal_periods where month_start = date_trunc('month', :'y1'::date)::date and status = 'Closed'), 'The months themselves are closed');

select close_fiscal_year(:prior, false) as c0 \gset
select t_ok(t_allowed(:'c0'::jsonb), 'The year before closes first');
select t_ok((select credit - debit from trial_balance_as_of(:'y0'::date - 1, '199') where account_key = '199-3600') = 200,
  'Its 200 is now in unassigned fund balance');

select set_config('request.jwt.claim.sub', :'RAY', false);
select create_journal_entry(:'y0'::date + 5, 'A draft left in the year', jsonb_build_array(pg_temp.l('SUP', 9, 0), pg_temp.l('LEGAL', 0, 9))) ->> 'id' as dr \gset
select set_config('request.jwt.claim.sub', :'CFO', false);
select close_fiscal_year(:fy, false) as r4 \gset
select t_ok(not t_allowed(:'r4'::jsonb) and (:'r4'::jsonb ->> 'reason') like '%draft%', 'A draft left in the year stops the close');
reset role;
delete from journal_lines where entry = :'dr'; delete from journal_entries where id = :'dr';
update settings set value = '"2110"' where key = 'fund_balance_control_object';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select close_fiscal_year(:fy, false) as r5 \gset
select t_ok(not t_allowed(:'r5'::jsonb) and (:'r5'::jsonb ->> 'reason') like '%fund balance%', 'A closing account that is not a fund balance object (3xxx) is refused');
reset role;
update settings set value = '"3600"' where key = 'fund_balance_control_object';
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);

-- ===== The close =====
select close_fiscal_year(:fy, false, 'Audit complete') as c1 \gset
select t_ok(t_allowed(:'c1'::jsonb) and jsonb_array_length((:'c1'::jsonb) -> 'entries') = 1, 'The year closes with one entry for its one fund');
select t_ok((select coalesce(sum(abs(debit - credit)), 0) from trial_balance_as_of(:'y1'::date, '199') where class in ('revenue', 'expenditure', 'other_source', 'other_use')) = 0,
  'Every revenue and expenditure account stands at nothing as the year ends');
select t_ok((select credit - debit from trial_balance_as_of(:'y1'::date, '199') where account_key = '199-3600') = 850,
  'Unassigned fund balance holds both years: 200 and 650');
select t_ok((select count(*) from fund_balance_sheet('199', :'y1'::date) where account_key is null) = 0,
  'The balance sheet at year end has no "not yet closed" line left');
select t_ok((select sum(amount) filter (where section = 'asset') = sum(amount) filter (where section <> 'asset') from fund_balance_sheet('199', :'y1'::date)),
  'and it balances');
select t_ok((select amount from fund_balance_sheet('199', current_date) where account_key is null) = 70,
  'Today''s balance sheet shows only this year''s 70 as not yet closed: the new year opened on the old year''s ending balances');
select t_ok((select amount from fund_operating_statement('199', :'y0'::date, :'y1'::date) where section = 'net_change') = 650
        and (select sum(amount) from fund_operating_statement('199', :'y0'::date, :'y1'::date) where section = 'revenue') = 1000,
  'The closed year''s statement still shows what was earned and spent: the closing entry is not activity');
select t_ok((select actual from budget_to_actual(:fy, :'y1'::date) where fund = '199' and function_code = '51') = 300,
  'and budget to actual still shows the year''s spending');
select t_ok((select count(*) from statement_lines('199', 'SUP', :'y0'::date, :'y1'::date)) = 1, 'The lines behind a number leave the closing entry out too');
select t_ok((select status from fiscal_years where fiscal_year = :fy) = 'Closed' and (select note from fiscal_years where fiscal_year = :fy) = 'Audit complete',
  'The year is recorded as closed, with who and why');

select (select count(*) from journal_entries) as after \gset
select close_fiscal_year(:fy, false) as c2 \gset
select t_ok(not t_allowed(:'c2'::jsonb) and (select count(*) from journal_entries) = :after, 'Closing it a second time is refused and posts nothing');

-- ===== Reopening =====
select t_ok(not t_allowed(reopen_fiscal_year(:prior, 'Auditor adjustment')), 'A year cannot be reopened while the year after it is closed');
select t_ok(not t_allowed(reopen_fiscal_year(:fy, ' ')), 'Reopening needs a reason');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(reopen_fiscal_year(:fy, 'Auditor adjustment')), 'A Manager cannot reopen a year');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(t_allowed(reopen_fiscal_year(:fy, 'Auditor adjustment')), 'With a reason, the last closed year reopens');
select t_ok((select credit - debit from trial_balance_as_of(:'y1'::date, '199') where account_key = '199-3600') = 200
        and (select amount from fund_balance_sheet('199', :'y1'::date) where account_key is null) = 650,
  'Its 650 is back out of fund balance and shown as not yet closed');
select t_ok((select status from fiscal_years where fiscal_year = :fy) = 'Reopened', 'The record says it was reopened');
select t_ok(t_allowed(close_fiscal_year(:fy, false, 'Closed again')), 'and it can be closed again');
select t_ok((select credit - debit from trial_balance_as_of(:'y1'::date, '199') where account_key = '199-3600') = 850, 'to the same fund balance');
reset role;
select t_ok((select count(*) from audit_log where action = 'finance.year.close' and outcome = 'Allowed' and detail like 'Fiscal year % closed:%') = 3
        and exists (select 1 from audit_log where action = 'finance.year.close' and outcome = 'Denied')
        and (select count(*) from audit_log where action = 'finance.year.reopen' and outcome = 'Allowed') = 1,
  'Every close, every refusal and the reopening are in the audit log');
