-- 0166 Energy Stack, phase 4: budgets, variance, drift and forecasts (docs/work-orders/2026-12-05-energy.md).
--
-- Everything here is arithmetic on the district's own bills, budgets and (when loaded) daily temperatures.
--   * A forecast is last year's same month, moved by how the last three months compare with a year earlier. It comes
--     with a range and the method in words. With less than 15 months of bills there is no forecast, not a guess.
--   * Drift compares the last three bills with the same three a year before, so season is held roughly equal. When
--     daily temperatures cover both periods it compares use per degree day and says so; when they do not, it says
--     the comparison is not adjusted for weather.
--   * Degree days use a 65 °F base, the common convention. The base is a district setting.
--   * No weather is fetched here. Temperatures are loaded by the district (Import) until a source is chosen.

insert into authority_rules (action, role_min, level_min, note, org_id)
select 'energy.budget.set', 'Manager', null, 'Energy Management: Manager and above set the utility budget by building', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'energy.budget.set');
update authority_rules set department = 'energy' where action = 'energy.budget.set' and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'energy');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Energy', v.label, 'number', 'department:energy'
  from organizations o, (values
  ('energy_fiscal_start_month', '9'::jsonb, 'The month the district''s fiscal year starts (1 to 12). Set it to match the district''s adopted fiscal year.', 'Month the fiscal year starts'),
  ('energy_over_budget_pct', '5'::jsonb, 'A district choice. No law sets it. A building this far over its utility budget for the year so far is reported.', 'Over budget, year to date, that raises an exception (%)'),
  ('energy_drift_pct', '8'::jsonb, 'A district choice. No law sets it. Use this far above the same months a year earlier, three bills running, is reported.', 'Rise over the same months last year that raises an exception (%)'),
  ('energy_degree_day_base', '65'::jsonb, 'The balance temperature for heating and cooling degree days, in °F. 65 is the common convention; a district may set its own.', 'Degree-day base temperature (°F)')
  ) v(key, value, basis, label)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

create table energy_budgets (
  id uuid primary key default gen_random_uuid(),
  site uuid not null references energy_sites(id), commodity text not null check (commodity in ('electricity', 'natural_gas', 'water', 'propane', 'steam', 'chilled_water', 'other')),
  month date not null check (extract(day from month) = 1), amount numeric not null check (amount >= 0), set_by uuid references people(id), set_at timestamptz not null default now()
);
create table weather_days (
  id uuid primary key default gen_random_uuid(),
  station text not null, day date not null, avg_temp_f numeric not null check (avg_temp_f between -60 and 140),
  source text not null default 'file' check (source in ('file', 'simulated'))
);
alter table energy_sites add column weather_station text;
select _org_table(t) from unnest(array['energy_budgets', 'weather_days']::regclass[]) t;
create unique index energy_budgets_one on energy_budgets (org_id, site, commodity, month);
create unique index weather_days_one on weather_days (org_id, station, day);
revoke select on energy_budgets, weather_days from authenticated;

drop index energy_exceptions_open;
create unique index energy_exceptions_open on energy_exceptions (org_id, kind, coalesce(bill, meter, account, equipment, site)) where status in ('Open', 'Acknowledged', 'In progress');

-- ------------------------------------------------------------------ setup
create or replace function save_energy_budget(p_location_key text, p_site text, p_commodity text, p_month date, p_amount numeric) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.budget.set', 'energy'); s uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select e.id into s from energy_sites e join records r on r.id = e.location where r.key = trim(p_location_key) and lower(e.name) = lower(trim(p_site));
  if s is null then return refuse('energy.budget.set', 'That building isn''t set up yet.'); end if;
  if p_month is null or p_amount is null or p_amount < 0 or p_commodity not in ('electricity', 'natural_gas', 'water', 'propane', 'steam', 'chilled_water', 'other') then
    return refuse('energy.budget.set', 'A budget line needs a utility, a month and an amount of zero or more.'); end if;
  insert into energy_budgets (site, commodity, month, amount, set_by) values (s, p_commodity, date_trunc('month', p_month)::date, p_amount, current_person_id())
  on conflict (org_id, site, commodity, month) do update set amount = excluded.amount, set_by = excluded.set_by, set_at = now();
  return a;
end $$;

create or replace function load_weather_day(p_station text, p_day date, p_avg_temp_f numeric) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.data.enter', 'energy');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_station), '') = '' or p_day is null or p_day > current_date or p_avg_temp_f is null or p_avg_temp_f not between -60 and 140 then
    return refuse('energy.data.enter', 'A weather day needs a station, a day that has happened, and an average temperature in °F.'); end if;
  insert into weather_days (station, day, avg_temp_f) values (trim(p_station), p_day, p_avg_temp_f) on conflict (org_id, station, day) do update set avg_temp_f = excluded.avg_temp_f;
  return a;
end $$;

create or replace function set_site_weather_station(p_location_key text, p_site text, p_station text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.setup', 'energy');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update energy_sites e set weather_station = nullif(trim(p_station), '') from records r where r.id = e.location and r.key = trim(p_location_key) and lower(e.name) = lower(trim(p_site));
  if not found then return refuse('energy.setup', 'That building isn''t set up yet.'); end if;
  return a;
end $$;

-- ------------------------------------------------------------------ arithmetic
-- Heating plus cooling degree days at a station between two days, and how many of those days have a temperature on file.
create or replace function _energy_degree_days(p_station text, p_from date, p_to date, out dd numeric, out days int) language sql stable security definer set search_path = public as $$
  select coalesce(sum(abs(avg_temp_f - _energy_num('energy_degree_day_base', 65))), 0), count(*)::int from weather_days where station = p_station and day between p_from and p_to
$$;
-- The first day of the fiscal year a day falls in.
create or replace function _energy_fy_start(p_day date) returns date language sql stable security definer set search_path = public as $$
  select make_date(extract(year from p_day)::int - case when extract(month from p_day) < m then 1 else 0 end, m, 1) from (select least(greatest(_energy_num('energy_fiscal_start_month', 9)::int, 1), 12) m) q
$$;
-- A building's share of each bill, by the month the service period ends in. A bill on an account with several meters is
-- split by each main meter's building share; an account with no meter on a building is not counted for any building.
create or replace function _energy_site_bills() returns table (site uuid, commodity text, month date, period_start date, period_end date, usage numeric, amount numeric, bill uuid, sample boolean)
language sql stable security definer set search_path = public as $$
  select ms.site, a.commodity, date_trunc('month', b.period_end)::date, b.period_start, b.period_end,
         b.usage * ms.share / w.n, b.amount * ms.share / w.n, b.id, b.source = 'simulated'
    from utility_bills b join utility_accounts a on a.id = b.account
    join meters m on m.account = a.id and m.parent is null and (b.meter is null or b.meter = m.id)
    join meter_sites ms on ms.meter = m.id
    join lateral (select count(*) n from meters m2 where m2.account = a.id and m2.parent is null and (b.meter is null or b.meter = m2.id)) w on true
$$;
revoke all on function _energy_degree_days(text, date, date), _energy_fy_start(date), _energy_site_bills() from public, anon, authenticated;
-- A building's cost by calendar month: each bill spread evenly over the days it covers, so a bill that straddles two
-- months is split between them. `covered` is how many of the month's days some bill covers; a month is compared with
-- its budget only when nearly all of it is covered, so a half-billed month never looks under budget.
create or replace function _energy_site_months() returns table (site uuid, commodity text, month date, amount numeric, covered int, sample boolean)
language sql stable security definer set search_path = public as $$
  select b.site, b.commodity, m::date, sum(b.amount * (least(b.period_end, (m + interval '1 month - 1 day')::date) - greatest(b.period_start, m::date) + 1) / (b.period_end - b.period_start + 1)),
         sum(least(b.period_end, (m + interval '1 month - 1 day')::date) - greatest(b.period_start, m::date) + 1)::int, bool_or(b.sample)
    from _energy_site_bills() b cross join lateral generate_series(date_trunc('month', b.period_start), date_trunc('month', b.period_end), interval '1 month') m
   group by b.site, b.commodity, m
$$;
revoke all on function _energy_site_months() from public, anon, authenticated;


-- Next month's cost for one account: the same month a year ago times how the last three bills compare with a year
-- before. Null when there are fewer than 15 months of bills. The range is the lowest and highest of the three ratios.
create or replace function _energy_account_forecast(p_account uuid, out expected numeric, out low numeric, out high numeric, out basis text) language plpgsql stable security definer set search_path = public as $$
declare r numeric[]; b record; prior numeric; base numeric; last_end date;
begin
  select max(period_end) into last_end from utility_bills where account = p_account;
  for b in select period_end, amount / (period_end - period_start + 1) per_day from utility_bills where account = p_account order by period_end desc limit 3 loop
    select amount / (period_end - period_start + 1) into prior from utility_bills where account = p_account and period_end between b.period_end - 380 and b.period_end - 350 order by abs((b.period_end - 365) - period_end) limit 1;
    if prior is null or prior = 0 then return; end if;
    r := r || (b.per_day / prior);
  end loop;
  if coalesce(array_length(r, 1), 0) < 3 then return; end if;
  select amount into base from utility_bills where account = p_account and period_end between last_end - 350 and last_end - 320 order by abs((last_end - 335) - period_end) limit 1;
  if base is null then return; end if;
  expected := round(base * (r[1] + r[2] + r[3]) / 3, 0); low := round(base * least(r[1], r[2], r[3]), 0); high := round(base * greatest(r[1], r[2], r[3]), 0);
  basis := format('The bill for the same month last year ($%s) times how the last three bills compare with a year earlier (%s%%, %s%%, %s%%).', to_char(base, 'FM999,999,990'), round(r[3] * 100), round(r[2] * 100), round(r[1] * 100));
end $$;
revoke all on function _energy_account_forecast(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ detectors: over budget, drift
create or replace function _energy_raise_site(p_kind text, p_site uuid, p_title text, p_description text, p_cause text, p_action text, p_severity text, p_cost numeric, p_confidence numeric, p_evidence jsonb, p_sample boolean)
returns uuid language plpgsql security definer set search_path = public as $$
declare id_ uuid;
begin
  if exists (select 1 from energy_exceptions where kind = p_kind and site = p_site and coalesce(bill, meter, account, equipment) is null and status in ('Resolved', 'Dismissed') and closed_at > now() - interval '7 days') then return null; end if;
  select id into id_ from energy_exceptions where kind = p_kind and site = p_site and coalesce(bill, meter, account, equipment) is null and status in ('Open', 'Acknowledged', 'In progress');
  if id_ is null then
    insert into energy_exceptions (kind, site, title, description, likely_cause, recommended_action, severity, est_monthly_cost, confidence, evidence, sample)
      values (p_kind, p_site, p_title, p_description, p_cause, p_action, p_severity, round(p_cost, 0), p_confidence, coalesce(p_evidence, '{}'), coalesce(p_sample, false)) returning id into id_;
    perform _publish('energy.exception.raised', jsonb_build_object('exception', id_, 'kind', p_kind, 'site', p_site, 'severity', p_severity), null);
  else
    update energy_exceptions set last_seen = now(), title = p_title, description = p_description, severity = p_severity, est_monthly_cost = round(p_cost, 0), confidence = p_confidence, evidence = coalesce(p_evidence, '{}') where id = id_;
  end if;
  return id_;
end $$;
revoke all on function _energy_raise_site(text, uuid, text, text, text, text, text, numeric, numeric, jsonb, boolean) from public, anon, authenticated;

create or replace function _energy_detect_trends() returns int language plpgsql security definer set search_path = public as $$
declare s record; n int := 0; id_ uuid; fy date := _energy_fy_start(current_date); over_pct numeric := _energy_num('energy_over_budget_pct', 5); drift_pct numeric := _energy_num('energy_drift_pct', 8);
        bud numeric; act numeric; months int; c record; now_use numeric; then_use numeric; k int; n_from date; n_to date; t_from date; t_to date; adj boolean; sim boolean; ratio numeric; cost numeric;
begin
  for s in select e.*, _energy_site_label(e.id) label from energy_sites e loop
    -- over budget for the fiscal year so far: months with both a budget and a bill
    select coalesce(sum(b.amount), 0), coalesce(sum(a.amount), 0), count(distinct month), bool_or(a.sample) into bud, act, months, sim
      from (select commodity, month, amount from energy_budgets where site = s.id and month >= fy and month <= current_date) b
      join (select commodity, month, amount, sample from _energy_site_months() where site = s.id and month >= fy
               and covered >= 0.9 * extract(day from (month + interval '1 month - 1 day'))) a using (commodity, month);
    if months >= 2 and bud > 0 and act > bud * (1 + over_pct / 100.0) then
      id_ := _energy_raise_site('over_budget', s.id, format('%s is %s%% over its utility budget this year', s.label, round((act / bud - 1) * 100)),
        format('Over the %s months of this fiscal year that are fully billed, the utilities that have a budget cost $%s against a budget of $%s.', months, to_char(act, 'FM999,999,990'), to_char(bud, 'FM999,999,990')),
        'More use, a higher rate, or a budget set below last year''s cost. The open items for this building say which.', 'Work the open items for this building first; then decide whether the budget needs a transfer.',
        case when act > bud * 1.15 then 'High' else 'Medium' end, (act - bud) / months, 0.9,
        jsonb_build_object('actual_cost', round(act), 'budget', round(bud), 'months', months, 'fiscal_year_starts', fy, 'actual', true, 'cost_is', 'the average amount over budget a month so far this fiscal year, from bills'), coalesce(sim, false));
      if id_ is not null then n := n + 1; end if;
    end if;

    -- drift: each of the last three electricity or gas bills above the same bill a year earlier
    for c in select distinct commodity from _energy_site_bills() where site = s.id and commodity in ('electricity', 'natural_gas') and usage > 0 loop
      select count(*) filter (where q.r > 1 + drift_pct / 100.0), count(*), sum(q.u), sum(q.pu), min(q.ps), max(q.pe), min(q.pps), max(q.ppe), sum(q.amt), bool_or(q.sample)
        into k, months, now_use, then_use, n_from, n_to, t_from, t_to, cost, sim
        from (select x.usage / (x.period_end - x.period_start + 1) / nullif(p.usage / (p.period_end - p.period_start + 1), 0) r, x.usage u, p.usage pu, x.period_start ps, x.period_end pe, p.period_start pps, p.period_end ppe, x.amount amt, x.sample
                from (select * from _energy_site_bills() where site = s.id and commodity = c.commodity and usage > 0 order by period_end desc limit 3) x
                join lateral (select * from _energy_site_bills() y where y.site = s.id and y.commodity = c.commodity and y.usage > 0 and y.period_end between x.period_end - 380 and x.period_end - 350
                               order by abs((x.period_end - 365) - y.period_end) limit 1) p on true) q;
      if months = 3 and k = 3 and then_use > 0 then
        ratio := now_use / then_use; adj := false;
        if s.weather_station is not null then
          declare a1 record; a2 record; begin
            select * into a1 from _energy_degree_days(s.weather_station, n_from, n_to); select * into a2 from _energy_degree_days(s.weather_station, t_from, t_to);
            if a1.days >= (n_to - n_from + 1) * 0.95 and a2.days >= (t_to - t_from + 1) * 0.95 and a1.dd > 0 and a2.dd > 0 then ratio := (now_use / a1.dd) / (then_use / a2.dd); adj := true; end if;
          end;
        end if;
        if ratio > 1 + drift_pct / 100.0 then
          id_ := _energy_raise_site('drift', s.id, format('%s use at %s has crept up %s%% on last year', initcap(replace(c.commodity, '_', ' ')), s.label, round((ratio - 1) * 100)),
            format('Each of the last three bills is above the same bill a year earlier. Together they are %s%% higher%s.', round((ratio - 1) * 100),
                   case when adj then ', compared per degree day so weather is taken out' else '. This comparison is not adjusted for weather: no daily temperatures are loaded for both periods' end),
            'A slow change nobody chose: schedules lengthened, setpoints moved, equipment wearing, or space added.', 'Compare this building''s schedules and setpoints with a year ago. Check for added space or equipment.',
            'Medium', cost / 3 * (1 - 1 / ratio), case when adj then 0.8 else 0.6 end,
            jsonb_build_object('last_three_bills_use', round(now_use), 'same_bills_last_year', round(then_use), 'weather_adjusted', adj, 'cost_is', 'an estimate: the share of the last three bills above last year''s level, a month'), coalesce(sim, false));
          if id_ is not null then n := n + 1; end if;
        end if;
      end if;
    end loop;
  end loop;
  return n;
end $$;
revoke all on function _energy_detect_trends() from public, anon, authenticated;

create or replace function _energy_detect() returns int language plpgsql security definer set search_path = public as $$
declare n int; b record;
begin
  n := _energy_detect_meters() + _energy_detect_bills() + _energy_detect_equipment() + _energy_detect_trends();
  for b in select id from utility_bills where entered_at > now() - interval '45 days' loop n := n + _energy_audit_bill(b.id); end loop;
  update energy_exceptions set priority = _energy_priority(est_monthly_cost, severity, first_seen, confidence) where status in ('Open', 'Acknowledged', 'In progress');
  return n;
end $$;
revoke all on function _energy_detect() from public, anon, authenticated;

-- ------------------------------------------------------------------ what the Budget and forecast screen reads
create or replace function energy_budget_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with fy as (select _energy_fy_start(current_date) d),
       full_months as (select m.site, m.commodity, m.month, m.amount, m.sample from _energy_site_months() m, fy where m.month >= fy.d and m.covered >= 0.9 * extract(day from (m.month + interval '1 month - 1 day'))),
       budgets as (select site, commodity, month, amount from energy_budgets, fy where month >= fy.d and month < fy.d + interval '1 year'),
       -- spent, in fully billed months, on the utilities that have a budget for that month; the same months' budget beside it
       act as (select f.site, sum(f.amount) amount, bool_or(f.sample) sample, count(distinct f.month) months from full_months f join budgets b using (site, commodity, month) group by f.site),
       bud as (select b.site, sum(b.amount) filter (where exists (select 1 from full_months f where f.site = b.site and f.commodity = b.commodity and f.month = b.month)) to_date, sum(b.amount) full_year
                 from budgets b group by b.site),
       fc as (select a.id account, a.account_no, p.name provider, a.commodity, f.*, (select max(period_end) from utility_bills b where b.account = a.id) last_end
                from utility_accounts a join utility_providers p on p.id = a.provider cross join lateral _energy_account_forecast(a.id) f where a.status = 'Active')
  select jsonb_build_object('allowed', true, 'can_set', _energy_can('energy.budget.set'), 'fiscal_year_starts', (select d from fy),
    'sites', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'label', _energy_site_label(s.id), 'name', s.name, 'location_key', r.key, 'weather_station', s.weather_station,
                 'actual', round(a.amount), 'months', a.months, 'budget_to_date', round(b.to_date), 'budget_year', round(b.full_year), 'sample', coalesce(a.sample, false),
                 'variance_pct', case when b.to_date > 0 then round((a.amount / b.to_date - 1) * 100, 1) end) order by (a.amount / nullif(b.to_date, 0)) desc nulls last, r.name), '[]')
                from energy_sites s join records r on r.id = s.location left join act a on a.site = s.id left join bud b on b.site = s.id),
    'totals', (select jsonb_build_object('actual', round(coalesce((select sum(amount) from act), 0)), 'budget_to_date', round((select sum(to_date) from bud)), 'budget_year', round((select sum(full_year) from bud)))),
    'forecast', (select coalesce(jsonb_agg(jsonb_build_object('account_number', account_no, 'provider', provider, 'commodity', commodity, 'expected', expected, 'low', low, 'high', high, 'basis', basis, 'last_bill_ends', last_end) order by expected desc nulls last, account_no), '[]') from fc),
    'forecast_total', (select jsonb_build_object('expected', sum(expected), 'low', sum(low), 'high', sum(high), 'accounts', count(expected), 'without', count(*) - count(expected)) from fc),
    'weather', (select jsonb_build_object('stations', count(distinct station), 'days', count(*), 'latest', max(day), 'sample', coalesce(bool_or(source = 'simulated'), false)) from weather_days))
   where _energy_can('energy.view')
$$;

-- ------------------------------------------------------------------ bulk load
do $$
declare d text := pg_get_functiondef('_import_row'::regproc);
begin
  if position('when ''energy_budgets''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'energy_budgets' then
      perform _ok(save_energy_budget(_cell(r,'location_key'), _cell(r,'site'), _cell(r,'commodity'), _cell(r,'month')::date, _cell(r,'amount')::numeric));
      return 'Budget ' || _cell(r,'location_key') || ' ' || _cell(r,'month');
    when 'weather_days' then
      perform _ok(load_weather_day(_cell(r,'station'), _cell(r,'day')::date, _cell(r,'avg_temp_f')::numeric));
      return 'Weather ' || _cell(r,'station') || ' ' || _cell(r,'day');
    when 'student_families' then$x$);
    if position('when ''energy_budgets''' in d) = 0 then raise exception '_import_row did not take the analytics kinds'; end if;
    execute d;
  end if;
end $$;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('energy_budgets', 'Utility budgets by building', 'The utility budget for each building, by utility and month. Actual cost from bills is compared with it for the fiscal year so far.', 'Energy Management (Manager and above)', '[{"name": "location_key", "required": true, "type": "location key", "help": "", "example": "RBE"}, {"name": "site", "required": true, "type": "building name", "help": "", "example": "Main building"}, {"name": "commodity", "required": true, "type": "electricity | natural_gas | water | propane | steam | chilled_water | other", "help": "", "example": "electricity"}, {"name": "month", "required": true, "type": "date", "help": "Any day in the month.", "example": "2026-09-01"}, {"name": "amount", "required": true, "type": "number", "help": "Dollars for that month.", "example": "8200"}]'::jsonb, 68),
  ('weather_days', 'Daily temperatures', 'The average outdoor temperature for each day at a weather station, in degrees Fahrenheit. With these loaded, a year-over-year comparison is made per degree day. Set each building''s station on the Budget and forecast screen.', 'Energy Management (Clerk and above)', '[{"name": "station", "required": true, "type": "text", "help": "The station''s name or identifier. Use the same one for every day.", "example": "KSGR"}, {"name": "day", "required": true, "type": "date", "help": "", "example": "2026-11-01"}, {"name": "avg_temp_f", "required": true, "type": "number", "help": "Daily average, \u00b0F.", "example": "68.5"}]'::jsonb, 69)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;

grant execute on function save_energy_budget(text, text, text, date, numeric), load_weather_day(text, date, numeric), set_site_weather_station(text, text, text), energy_budget_overview() to authenticated;
select _hand_functions_to_app();
