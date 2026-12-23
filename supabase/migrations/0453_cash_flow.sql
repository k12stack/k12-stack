-- 0453: Cash flow by month, in Business and Finance (the gap plan of 2026-12-22, merge 2b).
--
-- When the money comes and goes, so the lowest month is known before it arrives. The year's totals come from a forecast;
-- the months come from, in this order: what happened (a month that is over), dates the district entered (a state payment
-- schedule, a tax anticipation note), the shares each month had in past years, and, with no past years loaded, an even
-- twelfth, which the screen says. Nothing here moves money.

create table cash_years (
  fiscal_year int not null, opening numeric(16,2) not null, opening_source text not null, plan text not null,
  saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
select _org_table('cash_years');
alter table cash_years add primary key (org_id, fiscal_year), add foreign key (org_id, plan) references fc_plans(org_id, id) deferrable;
create table cash_months (
  fiscal_year int not null, month date not null check (extract(day from month) = 1), line text not null, amount numeric(16,2) not null, source text not null,
  saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
select _org_table('cash_months');
alter table cash_months add primary key (org_id, month, line);
create table cash_dates (
  id uuid primary key default gen_random_uuid(), fiscal_year int not null, on_date date not null, line text not null, what text not null, amount numeric(16,2) not null check (amount > 0), source text not null,
  saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
select _org_table('cash_dates');
select _legal_hold_guard_on(t) from unnest(array['cash_years', 'cash_months', 'cash_dates']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['cash_years', 'cash_months', 'cash_dates'] loop
    execute format('create policy cash_read on %I for select to authenticated using ((select finance_staff()))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;
insert into authority_rules (org_id, action, role_min, note)
select o.id, 'finance.cash.plan', 'Specialist', 'Plan cash by month and enter what happened' from organizations o where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = 'finance.cash.plan');

create function _cash_lines() returns table (line text, way text, label text, grps text[], sort int) language sql immutable set search_path = public as $$
  values ('property', 'in', 'Property taxes', array['571'], 1), ('state', 'in', 'State aid', array['58'], 2), ('federal', 'in', 'Federal money', array['59'], 3), ('local', 'in', 'Other money in', array['57', '79'], 4),
         ('payroll', 'out', 'Payroll and benefits', array['611', '612', '613', '614'], 11), ('bills', 'out', 'Bills and contracts', array['62', '63', '64', '66'], 12), ('debt', 'out', 'Debt payments', array['65'], 13), ('other', 'out', 'Other money out', array['89'], 14),
         ('once_in', 'in', 'One-time money in', array['one_time_in'], 5), ('once_out', 'out', 'One-time spending', array['one_time_out'], 15) $$;

create function _cash_run(p_year int) returns table (month date, line text, way text, amount numeric, basis text) language sql stable security definer set search_path = public as $$
  with y as (select * from cash_years where org_id = current_org() and fiscal_year = p_year),
       m as (select (fiscal_year_start(p_year) + make_interval(months => g))::date as month from generate_series(0, 11) g),
       tot as (select l.line, coalesce(sum(r.amount), 0) as amount from _cash_lines() l left join (select case when f.grp = 'ONE' then f.kind else f.grp end as grp, f.amount from y, _fc_run(y.plan) f where f.fiscal_year = p_year) r on r.grp = any (l.grps) group by 1),
       past as (select c.line, extract(month from c.month)::int as mo, c.amount / nullif(sum(c.amount) over (partition by c.fiscal_year, c.line), 0) as share, count(*) over (partition by c.fiscal_year, c.line) as n
                  from cash_months c where c.org_id = current_org() and c.fiscal_year between p_year - 5 and p_year - 1),
       share as (select p.line, p.mo, avg(p.share) as s from past p where p.n >= 12 group by 1, 2),
       norm as (select s.line, s.mo, s.s / nullif(sum(s.s) over (partition by s.line), 0) as s from share s)
  select m.month, l.line, l.way, coalesce(a.amount, d.amount, case when exists (select 1 from cash_dates z where z.org_id = current_org() and z.fiscal_year = p_year and z.line = l.line) then 0 end, round(tot.amount * sum(coalesce(n.s, 1.0 / 12)) over w, 2) - round(tot.amount * (sum(coalesce(n.s, 1.0 / 12)) over w - coalesce(n.s, 1.0 / 12)), 2)),
         case when a.amount is not null then 'Happened' when exists (select 1 from cash_dates z where z.org_id = current_org() and z.fiscal_year = p_year and z.line = l.line) then 'Dated' when tot.amount = 0 then 'None' when n.s is not null then 'Past years' else 'Spread evenly' end
    from y cross join m cross join _cash_lines() l join tot on tot.line = l.line
    left join cash_months a on a.org_id = current_org() and a.month = m.month and a.line = l.line and a.fiscal_year = p_year
    left join norm n on n.line = l.line and n.mo = extract(month from m.month)::int
    left join lateral (select sum(z.amount) as amount from cash_dates z where z.org_id = current_org() and z.fiscal_year = p_year and z.line = l.line and date_trunc('month', z.on_date)::date = m.month) d on true
  window w as (partition by l.line order by m.month)  -- rounded as it adds up, so the twelve months make the year to the cent
$$;
create function _cash_ends(p_year int) returns table (month date, money_in numeric, money_out numeric, ends numeric, happened boolean) language sql stable security definer set search_path = public as $$
  select r.month, sum(r.amount) filter (where r.way = 'in'), sum(r.amount) filter (where r.way = 'out'),
         (select opening from cash_years where org_id = current_org() and fiscal_year = p_year) + sum(sum(case when r.way = 'in' then r.amount else -r.amount end)) over (order by r.month), bool_or(r.basis = 'Happened')
    from _cash_run(p_year) r group by r.month order by r.month $$;

create function set_cash_year(p_year int, p_plan text, p_opening numeric, p_source text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.cash.plan', dept_for('accounts_payable')); p fc_plans;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from fc_plans where org_id = current_org() and id = p_plan and status <> 'Put away';
  if not found then return refuse('finance.cash.plan', 'No forecast was chosen. Choose the one the year''s totals come from.', p_plan); end if;
  if p_year is null or p_year not between p.base_year and p.base_year + p.years then return refuse('finance.cash.plan', format('That forecast covers %s to %s. Choose a year inside it.', _fy(p.base_year), _fy(p.base_year + p.years))); end if;
  if p_opening is null or length(trim(coalesce(p_source, ''))) < 3 then return refuse('finance.cash.plan', 'The opening cash is missing. Enter the cash on the first day of the year and where the figure is from.'); end if;
  insert into cash_years (fiscal_year, opening, opening_source, plan, saved_by) values (p_year, p_opening, trim(p_source), p_plan, current_person_id())
    on conflict (org_id, fiscal_year) do update set opening = excluded.opening, opening_source = excluded.opening_source, plan = excluded.plan, saved_by = excluded.saved_by, saved_at = now();
  return a;
end $$;
create function save_cash_month(p_month date, p_line text, p_amount numeric, p_source text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.cash.plan', dept_for('accounts_payable')); m date := date_trunc('month', p_month)::date; l record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into l from _cash_lines() where line = p_line or lower(label) = lower(trim(coalesce(p_line, '')));
  if not found then return refuse('finance.cash.plan', format('That is not a line of the cash plan. Choose one of these: %s.', (select string_agg(label, ', ' order by sort) from _cash_lines())), p_line); end if;
  if m is null or m >= date_trunc('month', current_date)::date then return refuse('finance.cash.plan', 'That month is not over yet. Enter what happened once it is.'); end if;
  if p_amount is null then return refuse('finance.cash.plan', 'The amount is missing. Enter it, or 0.'); end if;
  insert into cash_months (fiscal_year, month, line, amount, source, saved_by) values (fiscal_year(m), m, l.line, p_amount, coalesce(nullif(trim(p_source), ''), 'Entered by the district'), current_person_id())
    on conflict (org_id, month, line) do update set amount = excluded.amount, source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  return a || jsonb_build_object('said', format('%s, %s: %s', to_char(m, 'FMMonth YYYY'), l.label, money_text(p_amount)));
end $$;
create function finance_cash_month_row(p_args jsonb) returns jsonb language sql security definer set search_path = public as $$
  select save_cash_month((_cell(p_args, 'month') || '-01')::date, _cell(p_args, 'line'), _cell(p_args, 'amount')::numeric, _cell(p_args, 'source')) $$;
select _register_provider('import_row', 'finance.cash_months', 'finance', 'finance_cash_month_row(jsonb)', 'cash_months');
create function save_cash_date(p_on date, p_line text, p_what text, p_amount numeric, p_source text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.cash.plan', dept_for('accounts_payable'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from _cash_lines() where line = p_line) then return refuse('finance.cash.plan', 'Nothing was chosen. Choose what kind of money it is.', p_line); end if;
  if p_on is null or coalesce(p_amount, 0) <= 0 or length(trim(coalesce(p_what, ''))) < 3 then return refuse('finance.cash.plan', 'Something is missing. Enter the date, what it is and the amount.'); end if;
  if length(trim(coalesce(p_source, ''))) < 3 then return refuse('finance.cash.plan', 'The date and amount have no source. Say where they are from.'); end if;
  insert into cash_dates (fiscal_year, on_date, line, what, amount, source, saved_by) values (fiscal_year(p_on), p_on, p_line, trim(p_what), p_amount, trim(p_source), current_person_id());
  return a;
end $$;
create function remove_cash_date(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.cash.plan', dept_for('accounts_payable'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from cash_dates where org_id = current_org() and id = p_id;
  return a;
end $$;

create function finance_cash_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := check_authority(current_person_id(), 'finance.cash.plan', dept_for('accounts_payable')) is null; y cash_years; fy int := coalesce(nullif(p_args ->> 'ref', '')::int, (select fiscal_year from cash_years where org_id = current_org() order by fiscal_year = fiscal_year() desc, fiscal_year desc limit 1));
  plans jsonb; setup jsonb; acts jsonb := '[]'; lines jsonb; low record; last_ record; now_ record; even text;
begin
  if not (finance_staff() or reads_all()) then return null; end if;
  select * into y from cash_years where org_id = current_org() and fiscal_year = fy;
  plans := (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', name) order by status = 'Shared' desc, created_at desc), '[]') from fc_plans where org_id = current_org() and status <> 'Put away');
  lines := (select jsonb_agg(jsonb_build_object('value', line, 'label', label) order by sort) from _cash_lines());
  setup := _gc_a('setup', case when y.fiscal_year is null then 'Plan a year' else 'Change the start of the year' end, 'set_cash_year', '{}', jsonb_build_array(_gc_f('p_year', 'Fiscal year', 'number', true, coalesce(fy, fiscal_year())::text, '{"as":"int","help":"The year it ends."}'),
    _gc_f('p_plan', 'Forecast the totals come from', 'choice', true, y.plan, jsonb_build_object('options', plans)), _gc_f('p_opening', 'Cash on the first day', 'number', true, y.opening::text, '{"as":"number"}'), _gc_f('p_source', 'Where the figure is from', 'text', true, y.opening_source)), '{"done":"Saved."}');
  if y.fiscal_year is null then
    if p_args ->> 'ref' is not null then return null; end if;
    return jsonb_build_object('intro', 'When the money comes and goes, and the lowest month of the year.', 'empty', case when jsonb_array_length(plans) = 0 then 'Start a forecast first. The year''s totals come from it.' else 'No year is planned yet.' end, 'tiles', '[]'::jsonb, 'sections', '[]'::jsonb,
      'actions', case when may and jsonb_array_length(plans) > 0 then jsonb_build_array(setup) else '[]'::jsonb end);
  end if;
  if may then
    acts := jsonb_build_array(_gc_a('month', 'Enter a month that is over', 'save_cash_month', '{}', jsonb_build_array(_gc_f('p_month', 'Any day in the month', 'date', true), _gc_f('p_line', 'What', 'choice', true, null, jsonb_build_object('options', lines)), _gc_f('p_amount', 'Amount', 'number', true, null, '{"as":"number"}'), _gc_f('p_source', 'Where it is from', 'text')), '{"done":"Saved.","style":"primary"}'),
      _gc_a('date', 'Enter a dated amount', 'save_cash_date', '{}', jsonb_build_array(_gc_f('p_on', 'Date', 'date', true), _gc_f('p_line', 'What kind', 'choice', true, null, jsonb_build_object('options', lines)), _gc_f('p_what', 'What it is', 'text', true, null, '{"help":"Like the October state payment."}'), _gc_f('p_amount', 'Amount', 'number', true, null, '{"as":"number"}'), _gc_f('p_source', 'Where it is from', 'text', true)),
        '{"done":"Saved.","intro":"Once a kind of money has dated amounts, those dates stand for that kind for the whole year. Enter all of them."}'), setup);
  end if;
  select * into low from _cash_ends(fy) order by ends limit 1;
  select * into last_ from _cash_ends(fy) order by month desc limit 1;
  select * into now_ from _cash_ends(fy) where happened order by month desc limit 1;
  select string_agg(distinct l.label, ', ') into even from _cash_run(fy) r join _cash_lines() l on l.line = r.line where r.basis = 'Spread evenly';
  return jsonb_build_object('intro', format('%s, from %s.', _fy(fy), (select name from fc_plans where org_id = current_org() and id = y.plan)),
    'note', case when even is not null then even || ': no past months are on file, so the year is spread evenly. Load past months from Import to see the real shape.' end,
    'pick', (select case when count(*) > 1 then jsonb_build_object('label', 'Year', 'ref', fy::text, 'options', jsonb_agg(jsonb_build_object('value', fiscal_year::text, 'label', _fy(fiscal_year)) order by fiscal_year desc)) end from cash_years where org_id = current_org()),
    'tiles', jsonb_build_array(_gc_tile('Lowest month', to_char(low.month, 'FMMonth'), case when low.ends < 0 then 'bad' when low.ends < 0.05 * nullif((select sum(money_out) from _cash_ends(fy)), 0) then 'warn' else 'ok' end, _sc_money(low.ends) || ' at the end of the month'),
      _gc_tile('Cash after the last month entered', coalesce(_sc_money(now_.ends), 'None entered'), null, to_char(now_.month, 'FMMonth')), _gc_tile('Cash at the end of the year', _sc_money(last_.ends), case when last_.ends < y.opening then 'warn' end, format('%s when it started', _sc_money(y.opening)))),
    'actions', acts,
    'sections', jsonb_build_array(_gc_sec('Month by month', (select jsonb_agg(_gc_row(jsonb_build_object('id', e.month, 'title', to_char(e.month, 'FMMonth YYYY'), 'value', _sc_money(e.ends), 'detail', format('%s in, %s out', _sc_money(e.money_in), _sc_money(e.money_out)), 'status', case when e.happened then 'Happened' when e.month = low.month then 'Lowest month' end, 'tone', case when e.ends < 0 then 'bad' when e.month = low.month then 'warn' else '' end,
          'facts', (select jsonb_agg(jsonb_build_array(l.label, _sc_money(r.amount) || case r.basis when 'Dated' then ', dated' when 'Happened' then ', happened' else '' end) order by l.sort) from _cash_run(fy) r join _cash_lines() l on l.line = r.line where r.month = e.month and r.amount <> 0))) order by e.month) from _cash_ends(fy) e), null,
        jsonb_build_object('table', _sc_table(array['Month'] || array(select label from _cash_lines() order by sort) || array['Cash at the end'], (select jsonb_agg(jsonb_build_array(to_char(e.month, 'FMMon YYYY') || case when e.happened then ' *' else '' end) || (select jsonb_agg(case when r.amount = 0 then '' else _sc_money(r.amount) end order by l.sort) from _cash_run(fy) r join _cash_lines() l on l.line = r.line where r.month = e.month) || jsonb_build_array(_sc_money(e.ends)) order by e.month) from _cash_ends(fy) e)),
          'footer', 'A star marks a month that is over, with what happened entered.')),
      _gc_sec('Dated amounts', (select jsonb_agg(_gc_row(jsonb_build_object('id', d.id, 'title', d.what, 'value', _sc_money(d.amount), 'detail', _gc_day(d.on_date) || ' · ' || d.source, 'actions', case when may then jsonb_build_array(_gc_a('gone', 'Take it out', 'remove_cash_date', jsonb_build_object('p_id', d.id), '[]', '{"done":"Taken out."}')) else '[]'::jsonb end)) order by d.on_date) from cash_dates d where d.org_id = current_org() and d.fiscal_year = fy), 'None entered.')),
    'chart', jsonb_build_object('kind', 'line', 'title', 'Cash at the end of each month', 'unit', 'money', 'x', (select jsonb_agg(to_char(month, 'FMMon') order by month) from _cash_ends(fy)), 'series', jsonb_build_array(jsonb_build_object('name', 'Cash', 'values', (select jsonb_agg(ends order by month) from _cash_ends(fy))))));
end $$;
select _register_provider('screen', 'finance.cash_flow', 'finance', 'finance_cash_screen(jsonb)', 'business_office/Cash flow');

select _hand_functions_to_app();
