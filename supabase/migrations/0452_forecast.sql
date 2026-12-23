-- 0452: The forecast, in Business and Finance (the gap plan of 2026-12-22, merge 2b).
--
-- A plan starts from a budget the district already has, or from a closed year, and carries it forward with what the
-- district enters. K12 Stack supplies no rate, no tax figure and no state aid figure of its own:
--   * State aid is the total the district works out in its regional service center's or the State's own template and types
--     in, with where it came from. K12 Stack does not calculate state aid.
--   * An assumption nobody entered is held flat, and the screen lists every one that was.
--   * One-time money is shown apart and never carried into the next year.
-- What comes out: money in, money out, the fund balance, how many days of spending it covers, and the first year that
-- spends more than it takes in. Raises are priced for the first year and the last. Up to four plans sit side by side.
--   * Accounting drafts (finance.forecast.edit). The head of finance shares (finance.forecast.share). A version for the
--     Board is frozen when it is proposed and needs a second person (finance.forecast.seal).

create table fc_history (
  fiscal_year int not null check (fiscal_year between 1990 and 2100),
  fund text not null check (fund ~ '^[0-9]{3}$'),
  kind text not null check (kind in ('revenue', 'spending', 'source', 'use', 'balance')),
  function text not null default '00' check (function ~ '^[0-9]{2}$'),
  grp text not null,                                                   -- the object group (_fc_groups)
  object text not null default '',                                     -- the object code as loaded; blank for a group's own total
  amount numeric(16,2) not null,
  source text not null default 'Loaded by the district',
  saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
select _org_table('fc_history');
alter table fc_history add primary key (org_id, fiscal_year, fund, kind, function, grp, object);
create sequence fc_plan_seq;
create table fc_plans (
  id text not null default 'FP-' || nextval('fc_plan_seq'),
  name text not null check (length(trim(name)) between 2 and 80),
  base_year int not null, years int not null default 5 check (years between 1 and 10),
  funds text[] not null default '{199}', base_from text not null, base_note text,
  opening_balance numeric(16,2), opening_source text,
  status text not null default 'Draft' check (status in ('Draft', 'Shared', 'Put away')),
  compare boolean not null default false,
  created_by uuid references people(id) deferrable, created_at timestamptz not null default now(),
  shared_by uuid references people(id) deferrable, shared_at timestamptz
);
select _org_table('fc_plans');
alter table fc_plans add primary key (org_id, id);
create table fc_base (
  plan text not null, fund text not null, kind text not null check (kind in ('revenue', 'spending', 'source', 'use')),
  function text not null, grp text not null, amount numeric(16,2) not null
);
select _org_table('fc_base');
alter table fc_base add primary key (org_id, plan, fund, kind, function, grp), add foreign key (org_id, plan) references fc_plans(org_id, id) on delete cascade deferrable;
create table fc_assumptions (
  plan text not null, key text not null, fiscal_year int not null, value numeric not null, source text not null,
  set_by uuid references people(id) deferrable, set_at timestamptz not null default now()
);
select _org_table('fc_assumptions');
alter table fc_assumptions add primary key (org_id, plan, key, fiscal_year), add foreign key (org_id, plan) references fc_plans(org_id, id) on delete cascade deferrable;
create table fc_raises (
  id uuid primary key default gen_random_uuid(), plan text not null, name text not null, percent numeric, flat numeric, step numeric,
  created_by uuid references people(id) deferrable, created_at timestamptz not null default now()
);
select _org_table('fc_raises');
alter table fc_raises add foreign key (org_id, plan) references fc_plans(org_id, id) on delete cascade deferrable;
create table fc_versions (
  id uuid primary key default gen_random_uuid(), plan text not null, name text not null, frozen jsonb not null, sha256 text not null,
  status text not null default 'Waiting' check (status in ('Waiting', 'Sealed', 'Taken back')),
  proposed_by uuid references people(id) deferrable, proposed_at timestamptz not null default now(),
  sealed_by uuid references people(id) deferrable, sealed_at timestamptz
);
select _org_table('fc_versions');
alter table fc_versions add foreign key (org_id, plan) references fc_plans(org_id, id) deferrable;
create table fc_enrollment (                                          -- what Student Records shared, district totals only
  fiscal_year int not null, low int, middle int, high int, outlook text not null, received_at timestamptz not null default now()
);
select _org_table('fc_enrollment');
alter table fc_enrollment add primary key (org_id, fiscal_year);
select _legal_hold_guard_on(t) from unnest(array['fc_history', 'fc_plans', 'fc_base', 'fc_assumptions', 'fc_raises', 'fc_versions', 'fc_enrollment']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['fc_history', 'fc_plans', 'fc_base', 'fc_assumptions', 'fc_raises', 'fc_versions', 'fc_enrollment'] loop
    execute format('create policy fc_read on %I for select to authenticated using ((select finance_staff()))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;

insert into authority_rules (org_id, action, role_min, note)
select o.id, r.a, r.m, r.n from organizations o cross join (values
  ('finance.forecast.edit', 'Specialist', 'Draft a forecast, enter what it assumes and load past years'),
  ('finance.forecast.share', 'Director', 'Share a forecast with leadership'),
  ('finance.forecast.seal', 'Manager', 'Second person on a forecast version for the Board')) r(a, m, n)
 where not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.a);
insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'forecast_floor_days', 'null', 'A district choice: how many days of spending the fund balance should cover, from your own fund balance policy. Blank: the forecast shows the days and draws no line.', 'Finance', 'Days of spending the fund balance should cover', 'number', 'department:accounts_payable'
  from organizations o on conflict do nothing;

-- ---------------------------------------------------------------- the words
create function _fc_groups() returns table (grp text, kind text, label text, sort int) language sql immutable set search_path = public as $$
  values ('571', 'revenue', 'Property taxes', 1), ('57', 'revenue', 'Other local money', 2), ('58', 'revenue', 'State money', 3), ('59', 'revenue', 'Federal money', 4),
         ('611', 'spending', 'Pay, teachers and professionals', 11), ('612', 'spending', 'Pay, support staff', 12), ('613', 'spending', 'Employee allowances', 13), ('614', 'spending', 'Benefits', 14),
         ('62', 'spending', 'Contracted services', 15), ('63', 'spending', 'Supplies', 16), ('64', 'spending', 'Other operating', 17), ('65', 'spending', 'Debt payments', 18), ('66', 'spending', 'Capital outlay', 19),
         ('79', 'source', 'Other sources', 21), ('89', 'use', 'Other uses', 22), ('36', 'balance', 'Fund balance', 31) $$;
create function _fc_group(p_object text) returns text language sql immutable set search_path = public as $$
  select case when p_object like '571%' then '571' when p_object like '61%' then case when left(p_object, 3) in ('611', '612', '613', '614') then left(p_object, 3) else '611' end when p_object like '3%' then '36' else left(p_object, 2) end $$;
-- What can be assumed. unit: percent (a change from the year before), level (the figure for that year), money, people
create function _fc_keys() returns table (key text, label text, unit text, part text, help text, sort int) language sql immutable set search_path = public as $$
  values ('enrollment', 'Students', 'people', 'Students', 'Total enrollment for the year. Shared by Student Records, or typed.', 1),
    ('attendance_rate', 'Attendance rate', 'rate', 'Students', 'Percent. Used to show average daily attendance beside the state aid you type.', 2),
    ('per_student', 'Spending that follows each student', 'money', 'Students', 'Dollars added or taken away for each student gained or lost. Blank: spending does not follow enrollment.', 3),
    ('taxable_value', 'Taxable property value', 'money', 'Money in', 'Total taxable value after exemptions and any freeze, from your appraisal district or the certified roll.', 11),
    ('tax_rate', 'Tax rate for this fund', 'rate100', 'Money in', 'Dollars for each $100 of value: the maintenance and operations rate for the general fund.', 12),
    ('collection_rate', 'Taxes collected', 'rate', 'Money in', 'Percent of the levy you expect to collect in the year.', 13),
    ('state_aid', 'State aid', 'money', 'Money in', 'The total from your service center''s or the State''s own template. K12 Stack does not calculate state aid.', 14),
    ('local_growth', 'Other local money, change', 'percent', 'Money in', 'Percent change from the year before.', 15),
    ('federal_growth', 'Federal money, change', 'percent', 'Money in', 'Percent change from the year before.', 16),
    ('raise_percent', 'Raise', 'percent', 'People', 'Percent added to pay.', 21),
    ('step_percent', 'Steps on the pay schedule', 'percent', 'People', 'Percent pay grows because people move up a step.', 22),
    ('raise_flat', 'Flat raise for each full-time position', 'money', 'People', 'Dollars for each full-time position.', 23),
    ('staff_fte', 'Full-time positions', 'people', 'People', 'Used to price a flat raise. Blank: the filled positions on the position list.', 24),
    ('positions_change', 'Positions added or cut', 'people', 'People', 'Full-time positions, with a minus sign for a cut.', 25),
    ('position_cost', 'Average pay of a position', 'money', 'People', 'Yearly pay used to price positions added or cut.', 26),
    ('benefits_growth', 'Benefits, change', 'percent', 'People', 'Percent change in health and other benefits.', 27),
    ('retirement_rate', 'Retirement and taxes on new pay', 'rate', 'People', 'Percent of each new dollar of pay that the district also owes.', 28),
    ('price_growth', 'Prices, change', 'percent', 'Everything else', 'Percent change for contracts, supplies and other operating costs.', 31),
    ('one_time_in', 'One-time money in', 'money', 'Everything else', 'Not carried into the next year.', 32),
    ('one_time_out', 'One-time spending', 'money', 'Everything else', 'Not carried into the next year.', 33) $$;
create function _fc_say(p_unit text, v numeric) returns text language sql immutable set search_path = public as $$
  select case when v is null then null when p_unit in ('percent', 'rate') then trim_scale(v)::text || '%' when p_unit = 'rate100' then '$' || trim_scale(v)::text when p_unit = 'money' then _sc_money(v) else to_char(v, 'FM999,999,990.##') end $$;
create function _fy(p int) returns text language sql immutable set search_path = public as $$ select 'FY ' || p $$;

-- ---------------------------------------------------------------- a year the district already has
-- A closed year: what the district loaded, or else the books
create function _fc_year(p_year int, p_funds text[]) returns table (fund text, kind text, function text, grp text, amount numeric)
language sql stable security definer set search_path = public as $$
  select h.fund, h.kind, h.function, h.grp, h.amount from fc_history h where h.org_id = current_org() and h.fiscal_year = p_year and h.fund = any (p_funds) and h.kind <> 'balance'
  union all
  select l.fund, case fasrg_class(r.data -> 'fasrg') when 'revenue' then 'revenue' when 'expenditure' then 'spending' when 'other_source' then 'source' else 'use' end,
         coalesce(r.data -> 'fasrg' ->> 'function', '00'), _fc_group(r.data -> 'fasrg' ->> 'object'),
         sum(case when fasrg_class(r.data -> 'fasrg') in ('revenue', 'other_source') then l.credit - l.debit else l.debit - l.credit end)
    from journal_lines l join journal_entries e on e.id = l.entry join records r on r.id = l.account
   where l.org_id = current_org() and l.fund = any (p_funds) and journal_in_books(e.status) and not journal_is_closing(e.source)
     and e.entry_date >= fiscal_year_start(p_year) and e.entry_date < fiscal_year_start(p_year + 1)
     and fasrg_class(r.data -> 'fasrg') in ('revenue', 'expenditure', 'other_source', 'other_use')
     and not exists (select 1 from fc_history h where h.org_id = current_org() and h.fiscal_year = p_year and h.fund = l.fund and h.kind <> 'balance')
   group by 1, 2, 3, 4
$$;
create function _fc_history_years(p_funds text[]) returns int[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct fiscal_year order by fiscal_year), '{}') from fc_history where org_id = current_org() and fund = any (p_funds) and kind <> 'balance' $$;

-- ---------------------------------------------------------------- the arithmetic
-- Every line of every year. Year 0 is the base. p_over changes assumptions for a what-if: {"raise_percent/2028": 3}
create function _fc_run(p_plan text, p_over jsonb default '{}') returns table (fiscal_year int, kind text, fund text, function text, grp text, amount numeric)
language plpgsql stable security definer set search_path = public as $$
declare p fc_plans; a jsonb; fs text[]; ks text[]; fns text[]; gs text[]; v numeric[]; nv numeric[]; n int; y int; i int; fy int; pay numeric; pay2 numeric; spend numeric; tot numeric; lvl numeric; fte numeric; add_ numeric; s0 numeric; s1 numeric; ben numeric;
begin
  select * into p from fc_plans where org_id = current_org() and id = p_plan;
  if not found then return; end if;
  select coalesce(jsonb_object_agg(x.key || '/' || x.fiscal_year, x.value), '{}') || coalesce(p_over, '{}') into a from fc_assumptions x where x.org_id = current_org() and x.plan = p_plan;
  select array_agg(b.fund order by b.fund, b.kind, b.function, b.grp), array_agg(b.kind order by b.fund, b.kind, b.function, b.grp), array_agg(b.function order by b.fund, b.kind, b.function, b.grp),
         array_agg(b.grp order by b.fund, b.kind, b.function, b.grp), array_agg(b.amount order by b.fund, b.kind, b.function, b.grp) into fs, ks, fns, gs, v from fc_base b where b.org_id = current_org() and b.plan = p_plan;
  n := coalesce(array_length(fs, 1), 0);
  if n = 0 then return; end if;
  -- a figure typed for money the base year has no line for still counts
  if not 'spending' = any (ks) then return; end if;
  if not '58' = any (gs) and exists (select 1 from jsonb_object_keys(a) k where k like 'state\_aid/%') then fs := fs || p.funds[1]; ks := ks || 'revenue'::text; fns := fns || '00'::text; gs := gs || '58'::text; v := v || 0::numeric; n := n + 1; end if;
  if not '571' = any (gs) and exists (select 1 from jsonb_object_keys(a) k where k like 'taxable\_value/%') then fs := fs || p.funds[1]; ks := ks || 'revenue'::text; fns := fns || '00'::text; gs := gs || '571'::text; v := v || 0::numeric; n := n + 1; end if;
  if not '614' = any (gs) and exists (select 1 from jsonb_object_keys(a) k where k like 'retirement\_rate/%') then fs := fs || p.funds[1]; ks := ks || 'spending'::text; fns := fns || '11'::text; gs := gs || '614'::text; v := v || 0::numeric; n := n + 1; end if;
  for i in 1..n loop fiscal_year := p.base_year; kind := ks[i]; fund := fs[i]; function := fns[i]; grp := gs[i]; amount := v[i]; return next; end loop;
  s0 := (a ->> ('enrollment/' || p.base_year))::numeric;
  for y in 1..p.years loop
    fy := p.base_year + y; nv := v;
    pay := 0; spend := 0; ben := 0;
    for i in 1..n loop if ks[i] = 'spending' then spend := spend + v[i]; if gs[i] in ('611', '612') then pay := pay + v[i]; elsif gs[i] = '614' then ben := ben + v[i]; end if; end if; end loop;
    fte := coalesce((a ->> ('staff_fte/' || fy))::numeric, (select sum(b.fte) from position_budget b where b.org_id = current_org() and b.status = 'Filled'));
    add_ := coalesce((a ->> ('raise_flat/' || fy))::numeric, 0) * coalesce(fte, 0) + coalesce((a ->> ('positions_change/' || fy))::numeric, 0) * coalesce((a ->> ('position_cost/' || fy))::numeric, 0);
    pay2 := 0;
    for i in 1..n loop
      if ks[i] = 'spending' and gs[i] in ('611', '612') then
        nv[i] := v[i] * (1 + (coalesce((a ->> ('raise_percent/' || fy))::numeric, 0) + coalesce((a ->> ('step_percent/' || fy))::numeric, 0)) / 100) + case when pay > 0 then add_ * v[i] / pay else 0 end;
        pay2 := pay2 + nv[i];
      end if;
    end loop;
    for i in 1..n loop
      if ks[i] = 'revenue' then
        if gs[i] = '571' then
          lvl := (a ->> ('taxable_value/' || fy))::numeric * (a ->> ('tax_rate/' || fy))::numeric / 100 * (a ->> ('collection_rate/' || fy))::numeric / 100;
          if lvl is not null then select sum(v[j]), count(*) into tot, add_ from generate_series(1, n) j where gs[j] = '571'; nv[i] := case when tot > 0 then lvl * v[i] / tot else lvl / add_ end; end if;
        elsif gs[i] = '58' then
          lvl := (a ->> ('state_aid/' || fy))::numeric;
          if lvl is not null then select sum(v[j]), count(*) into tot, add_ from generate_series(1, n) j where gs[j] = '58'; nv[i] := case when tot > 0 then lvl * v[i] / tot else lvl / add_ end; end if;
        elsif gs[i] = '59' then nv[i] := v[i] * (1 + coalesce((a ->> ('federal_growth/' || fy))::numeric, 0) / 100);
        else nv[i] := v[i] * (1 + coalesce((a ->> ('local_growth/' || fy))::numeric, 0) / 100); end if;
      elsif ks[i] = 'spending' then
        if gs[i] = '614' then
          nv[i] := v[i] * (1 + coalesce((a ->> ('benefits_growth/' || fy))::numeric, 0) / 100) + coalesce((a ->> ('retirement_rate/' || fy))::numeric, 0) / 100 * (pay2 - pay) * case when ben > 0 then v[i] / ben else 1.0 / (select count(*) from generate_series(1, n) j where gs[j] = '614') end;
        elsif gs[i] in ('62', '63', '64') then nv[i] := v[i] * (1 + coalesce((a ->> ('price_growth/' || fy))::numeric, 0) / 100); end if;
      end if;
    end loop;
    s1 := (a ->> ('enrollment/' || fy))::numeric;
    if s0 is not null and s1 is not null and a ? ('per_student/' || fy) then
      add_ := (s1 - s0) * (a ->> ('per_student/' || fy))::numeric;
      for i in 1..n loop if ks[i] = 'spending' and spend > 0 then nv[i] := nv[i] + add_ * v[i] / spend; end if; end loop;
    end if;
    s0 := coalesce(s1, s0);
    for i in 1..n loop fiscal_year := fy; kind := ks[i]; fund := fs[i]; function := fns[i]; grp := gs[i]; amount := round(nv[i], 2); return next; end loop;
    if a ? ('one_time_in/' || fy) then fiscal_year := fy; kind := 'one_time_in'; fund := p.funds[1]; function := '00'; grp := 'ONE'; amount := (a ->> ('one_time_in/' || fy))::numeric; return next; end if;
    if a ? ('one_time_out/' || fy) then fiscal_year := fy; kind := 'one_time_out'; fund := p.funds[1]; function := '00'; grp := 'ONE'; amount := (a ->> ('one_time_out/' || fy))::numeric; return next; end if;
    v := nv;
  end loop;
end $$;

-- One line a year: money in, money out, the balance and the days of spending it covers
create function _fc_years(p_plan text, p_over jsonb default '{}') returns table (fiscal_year int, money_in numeric, money_out numeric, once numeric, net numeric, balance numeric, days numeric)
language sql stable security definer set search_path = public as $$
  with p as (select * from fc_plans where org_id = current_org() and id = p_plan),
       t as (select r.fiscal_year as fy, sum(amount) filter (where kind = 'revenue') as i, sum(amount) filter (where kind = 'spending') as o,
                    coalesce(sum(case when kind in ('source', 'one_time_in') then amount when kind in ('use', 'one_time_out') then -amount end), 0) as x from _fc_run(p_plan, p_over) r group by 1),
       u as (select fy, coalesce(i, 0) i, coalesce(o, 0) o, x, (select opening_balance from p) + sum(coalesce(i, 0) - coalesce(o, 0) + x) over (order by fy) as b from t)
  select fy, i, o, x, i - o + x, b, case when o > 0 then round(b / (o / 365.0)) end from u order by fy
$$;

-- What was left blank, year by year, so nobody reads a flat line as a prediction
create function _fc_flat(p_plan text) returns table (key text, label text, years int[]) language sql stable security definer set search_path = public as $$
  select k.key, k.label, array_agg(y order by y) from fc_plans p cross join lateral generate_series(p.base_year + 1, p.base_year + p.years) y cross join _fc_keys() k
   where p.org_id = current_org() and p.id = p_plan and k.key in ('taxable_value', 'tax_rate', 'collection_rate', 'state_aid', 'local_growth', 'federal_growth', 'raise_percent', 'step_percent', 'benefits_growth', 'retirement_rate', 'price_growth')
     and not exists (select 1 from fc_assumptions a where a.org_id = p.org_id and a.plan = p.id and a.key = k.key and a.fiscal_year = y)
     and exists (select 1 from fc_base b where b.org_id = p.org_id and b.plan = p.id and b.grp = any (case k.key when 'taxable_value' then array['571'] when 'tax_rate' then array['571'] when 'collection_rate' then array['571'] when 'state_aid' then array['58'] when 'local_growth' then array['57']
           when 'federal_growth' then array['59'] when 'benefits_growth' then array['614'] when 'price_growth' then array['62', '63', '64'] else array['611', '612'] end))
   group by 1, 2, k.sort order by k.sort $$;
-- The first year that spends more than it takes in, one-time money left out
create function _fc_gap(p_plan text) returns int language sql stable security definer set search_path = public as $$
  select min(y.fiscal_year) from _fc_years(p_plan) y join fc_plans p on p.org_id = current_org() and p.id = p_plan where y.fiscal_year > p.base_year and y.money_in < y.money_out $$;
-- Null when the signed-in person may do this to this forecast; the refusal when not
create function _fc_open(p_id text, p_action text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize(p_action, dept_for('accounts_payable'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  perform 1 from fc_plans x where x.org_id = current_org() and x.id = p_id and x.status <> 'Put away' for update;
  if not found then return refuse(p_action, 'No such forecast.', p_id); end if;
  return null;
end $$;

-- ---------------------------------------------------------------- what people do
create function save_fc_history(p_year int, p_fund text, p_kind text, p_function text, p_group text, p_amount numeric, p_source text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.forecast.edit', dept_for('accounts_payable')); g text; k text; ob text; fn text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_year is null or p_year not between 1990 and 2100 then return refuse('finance.forecast.edit', 'That is not a fiscal year. Enter the year it ends, like 2026.'); end if;
  if coalesce(p_fund, '') !~ '^[0-9]{3}$' then return refuse('finance.forecast.edit', 'That is not a fund. Enter its three digits, like 199.', p_fund); end if;
  select x.grp, x.kind into g, k from _fc_groups() x where x.grp = p_group or x.grp = _fc_group(p_group) order by x.grp = p_group desc limit 1;
  if g is null then return refuse('finance.forecast.edit', 'That object group is not one the forecast uses. Enter an object code, like 6119, or its group.', p_group); end if;
  if p_kind is not null and p_kind <> k then return refuse('finance.forecast.edit', format('Object group %s is %s, not %s. Check the object code.', g, k, p_kind)); end if;
  if p_amount is null then return refuse('finance.forecast.edit', 'The amount is missing. Enter it in dollars.'); end if;
  -- Object codes add up to their group. A group's own total and its objects cannot both count
  ob := case when k <> 'balance' and p_group ~ '^[0-9]{4}$' then p_group else '' end; fn := case when k = 'spending' then lpad(coalesce(nullif(p_function, ''), '00'), 2, '0') else '00' end;
  if exists (select 1 from fc_history h where h.org_id = current_org() and h.fiscal_year = p_year and h.fund = p_fund and h.kind = k and h.function = fn and h.grp = g and (h.object = '') <> (ob = '') and h.amount <> 0) then
    return refuse('finance.forecast.edit', format('%s already has %s for that year, fund and function. Load one or the other, and enter 0 for the one you do not want.', g, case when ob = '' then 'figures by object code' else 'one total' end), p_group);
  end if;
  insert into fc_history (fiscal_year, fund, kind, function, grp, object, amount, source, saved_by) values (p_year, p_fund, k, fn, g, ob, p_amount, coalesce(nullif(trim(p_source), ''), 'Loaded by the district'), current_person_id())
    on conflict (org_id, fiscal_year, fund, kind, function, grp, object) do update set amount = excluded.amount, source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  return a || jsonb_build_object('said', format('%s, fund %s, %s %s', _fy(p_year), p_fund, (select label from _fc_groups() x where x.grp = g), money_text(p_amount)));
end $$;
create function finance_history_row(p_args jsonb) returns jsonb language sql security definer set search_path = public as $$
  select save_fc_history(_cell(p_args, 'fiscal_year')::int, _cell(p_args, 'fund'), null, _cell(p_args, 'function'), _cell(p_args, 'object'), _cell(p_args, 'amount')::numeric, _cell(p_args, 'source')) $$;
select _register_provider('import_row', 'finance.forecast_history', 'finance', 'finance_history_row(jsonb)', 'finance_history');

create function start_forecast(p_name text, p_from text, p_years int default 5, p_funds text default '199', p_opening numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.forecast.edit', dept_for('accounts_payable')); fs text[]; b int; id_ text; note_ text := ''; y int; src text; bv budget_versions;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('finance.forecast.edit', 'The forecast has no name. Give it one.'); end if;
  if coalesce(p_years, 5) not between 1 and 10 then return refuse('finance.forecast.edit', 'That is too many or too few years. Look ahead between 1 and 10.'); end if;
  fs := array(select trim(x) from unnest(string_to_array(coalesce(nullif(trim(p_funds), ''), '199'), ',')) x);
  if exists (select 1 from unnest(fs) f where f !~ '^[0-9]{3}$') then return refuse('finance.forecast.edit', 'Those are not funds. Enter three-digit funds, separated by commas, like 199.', p_funds); end if;
  src := split_part(coalesce(p_from, ''), ':', 1);
  if src = 'copy' then
    select base_year into b from fc_plans where org_id = current_org() and id = split_part(p_from, ':', 2);
    if b is null then return refuse('finance.forecast.edit', 'No such forecast to copy. Choose one from the list.', p_from); end if;
    insert into fc_plans (name, base_year, years, funds, base_from, base_note, opening_balance, opening_source, created_by)
      select trim(p_name), base_year, coalesce(p_years, years), funds, base_from, base_note, coalesce(p_opening, opening_balance), opening_source, current_person_id() from fc_plans where org_id = current_org() and id = split_part(p_from, ':', 2) returning id into id_;
    insert into fc_base (plan, fund, kind, function, grp, amount) select id_, fund, kind, function, grp, amount from fc_base where org_id = current_org() and plan = split_part(p_from, ':', 2);
    insert into fc_assumptions (plan, key, fiscal_year, value, source, set_by, set_at) select id_, key, fiscal_year, value, source, set_by, set_at from fc_assumptions where org_id = current_org() and plan = split_part(p_from, ':', 2);
    return a || jsonb_build_object('id', id_);
  elsif src = 'budget' then b := split_part(p_from, ':', 2)::int;
  elsif src = 'version' then
    select * into bv from budget_versions where org_id = current_org() and id = split_part(p_from, ':', 2);
    if not found then return refuse('finance.forecast.edit', 'No such budget version. Choose one from the list.', p_from); end if;
    b := bv.fiscal_year;
  elsif src = 'year' then b := split_part(p_from, ':', 2)::int;
  else return refuse('finance.forecast.edit', 'The forecast has nothing to start from. Choose a budget or a closed year.', p_from); end if;
  insert into fc_plans (name, base_year, years, funds, base_from, opening_balance, opening_source, created_by) values (trim(p_name), b, coalesce(p_years, 5), fs, p_from, p_opening, case when p_opening is not null then 'Typed when the forecast was started' end, current_person_id()) returning id into id_;
  if src = 'year' then insert into fc_base (plan, fund, kind, function, grp, amount) select id_, fund, kind, function, grp, sum(amount) from _fc_year(b, fs) group by 2, 3, 4, 5 having sum(amount) <> 0;
  else
    insert into fc_base (plan, fund, kind, function, grp, amount)
      select id_, r.data -> 'fasrg' ->> 'fund', case fasrg_class(r.data -> 'fasrg') when 'revenue' then 'revenue' when 'expenditure' then 'spending' when 'other_source' then 'source' else 'use' end,
             coalesce(r.data -> 'fasrg' ->> 'function', '00'), _fc_group(r.data -> 'fasrg' ->> 'object'), sum(l.amount)
        from (select account, amount from budget_lines where org_id = current_org() and fiscal_year = b and src = 'budget' union all select account, amount from budget_version_lines where org_id = current_org() and version = bv.id and src = 'version') l join records r on r.id = l.account
       where r.data -> 'fasrg' ->> 'fund' = any (fs) and fasrg_class(r.data -> 'fasrg') in ('revenue', 'expenditure', 'other_source', 'other_use') group by 2, 3, 4, 5 having sum(l.amount) <> 0;
    -- a budget that holds no estimate of money coming in takes it from the last year on file, and says so
    if not exists (select 1 from fc_base where org_id = current_org() and plan = id_ and kind = 'revenue') then
      y := (select max(z) from unnest(_fc_history_years(fs)) z where z < b);
      if y is not null then
        insert into fc_base (plan, fund, kind, function, grp, amount) select id_, fund, kind, function, grp, sum(amount) from _fc_year(y, fs) where kind = 'revenue' group by 2, 3, 4, 5 having sum(amount) <> 0;
        note_ := format('The budget holds no estimate of money coming in, so that part starts from %s.', _fy(y));
      end if;
    end if;
  end if;
  if not exists (select 1 from fc_base where org_id = current_org() and plan = id_ and kind = 'spending') then
    delete from fc_plans where org_id = current_org() and id = id_;
    return refuse('finance.forecast.edit', 'There is nothing in that budget or year for those funds. Load past years from Import (Past years for the forecast), or choose another start.', p_from);
  end if;
  if p_opening is null then
    select sum(amount) into p_opening from fc_history where org_id = current_org() and kind = 'balance' and fund = any (fs) and fiscal_year = b - 1;
    update fc_plans set opening_balance = p_opening, opening_source = case when p_opening is not null then _fy(b - 1) || ', on file' end where org_id = current_org() and id = id_;
  end if;
  update fc_plans set base_note = nullif(note_, '') where org_id = current_org() and id = id_;
  insert into fc_assumptions (plan, key, fiscal_year, value, source, set_by) select id_, 'enrollment', e.fiscal_year, e.middle, 'Student Records, outlook ' || e.outlook, current_person_id() from fc_enrollment e where e.org_id = current_org() and e.fiscal_year between b and b + coalesce(p_years, 5);
  return a || jsonb_build_object('id', id_);
end $$;

create function set_forecast_assumption(p_plan text, p_key text, p_years text, p_value numeric, p_source text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p fc_plans; bad jsonb; k record; ys int[];
begin
  bad := _fc_open(p_plan, 'finance.forecast.edit');
  if bad is not null then return bad; end if;
  select * into p from fc_plans where org_id = current_org() and id = p_plan;
  if p.status = 'Shared' then return refuse('finance.forecast.edit', 'This forecast is shared, so it stays as it is. Make a copy and change that.', p_plan); end if;
  select * into k from _fc_keys() where key = p_key;
  if not found then return refuse('finance.forecast.edit', 'Nothing was chosen. Choose what to assume.', p_key); end if;
  ys := case when p_years = 'all' then array(select generate_series(p.base_year + case when p_key = 'enrollment' then 0 else 1 end, p.base_year + p.years)) else array[p_years::int] end;
  if exists (select 1 from unnest(ys) y where y not between p.base_year and p.base_year + p.years or (y = p.base_year and p_key <> 'enrollment')) then return refuse('finance.forecast.edit', format('That year is not in this forecast. Choose one from %s to %s.', _fy(p.base_year + 1), _fy(p.base_year + p.years))); end if;
  if p_value is null then
    delete from fc_assumptions where org_id = current_org() and plan = p_plan and key = p_key and fiscal_year = any (ys);
    return jsonb_build_object('allowed', true, 'say', k.label || ' is held flat again.');
  end if;
  if length(trim(coalesce(p_source, ''))) < 3 then return refuse('finance.forecast.edit', 'The figure has no source. Say where it is from.'); end if;
  if k.unit = 'percent' and abs(p_value) > 50 then return refuse('finance.forecast.edit', 'That is a change of more than 50 percent in a year. Enter 3 for 3 percent.'); end if;
  if k.unit = 'rate' and p_value not between 0 and 100 then return refuse('finance.forecast.edit', 'That percent will not work here. Enter one from 0 to 100.'); end if;
  if k.unit = 'rate100' and p_value not between 0 and 5 then return refuse('finance.forecast.edit', 'That is not a tax rate. Enter the rate for each $100 of value, like 0.7575.'); end if;
  insert into fc_assumptions (plan, key, fiscal_year, value, source, set_by) select p_plan, p_key, y, p_value, trim(p_source), current_person_id() from unnest(ys) y
    on conflict (org_id, plan, key, fiscal_year) do update set value = excluded.value, source = excluded.source, set_by = excluded.set_by, set_at = now();
  return jsonb_build_object('allowed', true, 'say', format('%s: %s for %s.', k.label, _fc_say(k.unit, p_value), case when p_years = 'all' then 'every year' else _fy(p_years::int) end));
end $$;
create function set_forecast_opening(p_plan text, p_amount numeric, p_source text) returns jsonb language plpgsql security definer set search_path = public as $$
declare p fc_plans; bad jsonb;
begin
  bad := _fc_open(p_plan, 'finance.forecast.edit');
  if bad is not null then return bad; end if;
  select * into p from fc_plans where org_id = current_org() and id = p_plan;
  if p.status = 'Shared' then return refuse('finance.forecast.edit', 'This forecast is shared, so it stays as it is. Make a copy and change that.', p_plan); end if;
  if p_amount is null or length(trim(coalesce(p_source, ''))) < 3 then return refuse('finance.forecast.edit', 'The fund balance needs an amount and a source. Enter both, like last year''s audit.'); end if;
  update fc_plans set opening_balance = p_amount, opening_source = trim(p_source) where org_id = current_org() and id = p_plan;
  return jsonb_build_object('allowed', true);
end $$;
create function mark_forecast(p_plan text, p_what text) returns jsonb language plpgsql security definer set search_path = public as $$
declare p fc_plans; bad jsonb;
begin
  bad := _fc_open(p_plan, case when p_what = 'share' then 'finance.forecast.share' else 'finance.forecast.edit' end);
  if bad is not null then return bad; end if;
  select * into p from fc_plans where org_id = current_org() and id = p_plan;
  if p_what = 'share' then
    if p.status = 'Shared' then return refuse('finance.forecast.share', 'It is already shared. Start a new forecast to change it.'); end if;
    update fc_plans set status = 'Shared', shared_by = current_person_id(), shared_at = now() where org_id = current_org() and id = p_plan;
  elsif p_what = 'compare' then
    if not p.compare and (select count(*) from fc_plans where org_id = current_org() and compare and status <> 'Put away') >= 4 then return refuse('finance.forecast.edit', 'Four forecasts are side by side already. Take one out first.'); end if;
    update fc_plans set compare = not compare where org_id = current_org() and id = p_plan;
  elsif p_what = 'put away' then update fc_plans set status = 'Put away', compare = false where org_id = current_org() and id = p_plan;
  else return refuse('finance.forecast.edit', 'Nothing was chosen. Choose what to do with it.', p_what); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function save_forecast_raise(p_plan text, p_name text, p_percent numeric, p_flat numeric, p_step numeric) returns jsonb language plpgsql security definer set search_path = public as $$
declare p fc_plans; bad jsonb;
begin
  bad := _fc_open(p_plan, 'finance.forecast.edit');
  if bad is not null then return bad; end if;
  select * into p from fc_plans where org_id = current_org() and id = p_plan;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('finance.forecast.edit', 'The option has no name. Give it one, like 3 percent.'); end if;
  if coalesce(p_percent, p_flat, p_step) is null then return refuse('finance.forecast.edit', 'The raise has no size. Enter a percent, a flat amount or a step.'); end if;
  if (select count(*) from fc_raises where org_id = current_org() and plan = p_plan) >= 6 then return refuse('finance.forecast.edit', 'Six options are on this forecast already. Take one out first.'); end if;
  insert into fc_raises (plan, name, percent, flat, step, created_by) values (p_plan, trim(p_name), p_percent, p_flat, p_step, current_person_id());
  return jsonb_build_object('allowed', true);
end $$;
create function remove_forecast_raise(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.forecast.edit', dept_for('accounts_payable'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from fc_raises where org_id = current_org() and id = p_id;
  return a;
end $$;
-- What an option adds in the first year and in the last, against the forecast with no raise that first year
create function _fc_raise_cost(p_raise fc_raises) returns jsonb language sql stable security definer set search_path = public as $$
  with p as (select base_year b, years n from fc_plans where org_id = current_org() and id = p_raise.plan),
       none as (select y.* from p, _fc_years(p_raise.plan, jsonb_build_object('raise_percent/' || (b + 1), 0, 'raise_flat/' || (b + 1), 0, 'step_percent/' || (b + 1), 0)) y),
       with_ as (select y.* from p, _fc_years(p_raise.plan, jsonb_build_object('raise_percent/' || (b + 1), coalesce(p_raise.percent, 0), 'raise_flat/' || (b + 1), coalesce(p_raise.flat, 0), 'step_percent/' || (b + 1), coalesce(p_raise.step, 0))) y)
  select jsonb_build_object('first', (select w.money_out - o.money_out from with_ w join none o using (fiscal_year), p where fiscal_year = b + 1),
                            'last', (select w.money_out - o.money_out from with_ w join none o using (fiscal_year), p where fiscal_year = b + n),
                            'total', (select sum(w.money_out - o.money_out) from with_ w join none o using (fiscal_year)), 'gap', (select min(w.fiscal_year) from with_ w, p where w.fiscal_year > b and w.money_in < w.money_out)) $$;
create function propose_forecast_version(p_plan text, p_name text) returns jsonb language plpgsql security definer set search_path = public as $$
declare p fc_plans; bad jsonb; j jsonb;
begin
  bad := _fc_open(p_plan, 'finance.forecast.edit');
  if bad is not null then return bad; end if;
  select * into p from fc_plans where org_id = current_org() and id = p_plan;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('finance.forecast.edit', 'The version has no name. Give it one, like January workshop.'); end if;
  j := jsonb_build_object('plan', p.id, 'plan_name', p.name, 'base', p.base_from, 'base_year', p.base_year, 'funds', p.funds, 'opening', p.opening_balance, 'opening_source', p.opening_source,
    'years', (select jsonb_agg(to_jsonb(y) order by y.fiscal_year) from _fc_years(p_plan) y),
    'assumptions', (select coalesce(jsonb_agg(jsonb_build_object('key', a.key, 'year', a.fiscal_year, 'value', a.value, 'source', a.source) order by a.key, a.fiscal_year), '[]') from fc_assumptions a where a.org_id = current_org() and a.plan = p_plan),
    'held_flat', (select coalesce(jsonb_agg(jsonb_build_object('label', f.label, 'years', f.years)), '[]') from _fc_flat(p_plan) f));
  insert into fc_versions (plan, name, frozen, sha256, proposed_by) values (p_plan, trim(p_name), j, encode(sha256(convert_to(j::text, 'UTF8')), 'hex'), current_person_id());
  return jsonb_build_object('allowed', true);
end $$;
create function decide_forecast_version(p_id uuid, p_seal boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare v fc_versions; a jsonb;
begin
  select * into v from fc_versions where org_id = current_org() and id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such version. Choose one from the list.'); end if;
  if v.status <> 'Waiting' then return refuse('finance.forecast.seal', format('This version is already %s. Propose a new one to change it.', lower(v.status)), p_id::text); end if;
  if not coalesce(p_seal, false) and v.proposed_by = current_person_id() then update fc_versions set status = 'Taken back' where id = p_id; return jsonb_build_object('allowed', true); end if;
  a := authorize('finance.forecast.seal', dept_for('accounts_payable'), null, array[v.proposed_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update fc_versions set status = case when p_seal then 'Sealed' else 'Taken back' end, sealed_by = current_person_id(), sealed_at = now() where id = p_id;
  return a;
end $$;

-- ---------------------------------------------------------------- what Student Records shares
create function finance_on_enrollment_outlook(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  delete from fc_enrollment where org_id = e.org_id;
  insert into fc_enrollment (org_id, fiscal_year, low, middle, high, outlook)
    select e.org_id, (y ->> 'fiscal_year')::int, (y ->> 'low')::int, (y ->> 'middle')::int, (y ->> 'high')::int, e.payload ->> 'outlook' from jsonb_array_elements(e.payload -> 'years') y
    union all select e.org_id, (e.payload ->> 'base_fall')::int + 1, n, n, n, e.payload ->> 'outlook' from (select (e.payload ->> 'students')::int n) z where n is not null;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values ('finance', 'student.enrollment_outlook.shared', 'The forecast''s students by year: district totals only', 'finance_on_enrollment_outlook') on conflict do nothing;
create function use_shared_enrollment(p_plan text) returns jsonb language plpgsql security definer set search_path = public as $$
declare p fc_plans; bad jsonb; n int;
begin
  bad := _fc_open(p_plan, 'finance.forecast.edit');
  if bad is not null then return bad; end if;
  select * into p from fc_plans where org_id = current_org() and id = p_plan;
  if p.status = 'Shared' then return refuse('finance.forecast.edit', 'This forecast is shared, so it stays as it is. Make a copy and change that.', p_plan); end if;
  insert into fc_assumptions (plan, key, fiscal_year, value, source, set_by) select p_plan, 'enrollment', e.fiscal_year, e.middle, 'Student Records, outlook ' || e.outlook, current_person_id() from fc_enrollment e where e.org_id = current_org() and e.fiscal_year between p.base_year and p.base_year + p.years
    on conflict (org_id, plan, key, fiscal_year) do update set value = excluded.value, source = excluded.source, set_by = excluded.set_by, set_at = now();
  get diagnostics n = row_count;
  if n = 0 then return refuse('finance.forecast.edit', 'Student Records has not shared an outlook for these years. Ask them to share one, or enter the figures here.'); end if;
  return jsonb_build_object('allowed', true, 'years', n);
end $$;

-- ---------------------------------------------------------------- the screen, for the website and the phone
create function finance_forecast_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); p fc_plans; opts jsonb; starts jsonb; acts jsonb := '[]'; secs jsonb; yrs jsonb; floor_ numeric := setting_num('forecast_floor_days'); gap int; last_ record; first_ record; low record; y0 record; ed boolean; may boolean; newf jsonb; keys jsonb; cmp int; pos numeric; basepay numeric; k record; r jsonb;
begin
  if not (finance_staff() or reads_all()) then return null; end if;
  may := check_authority(me, 'finance.forecast.edit', dept_for('accounts_payable')) is null;
  select * into p from fc_plans where org_id = current_org() and status <> 'Put away' and (id = p_args ->> 'ref' or p_args ->> 'ref' is null) order by status = 'Shared' desc, shared_at desc nulls last, created_at desc limit 1;
  select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', name || case when status = 'Draft' then ' (draft)' else '' end) order by status = 'Shared' desc, created_at desc), '[]') into opts from fc_plans where org_id = current_org() and status <> 'Put away';
  starts := (select coalesce(jsonb_agg(o order by n), '[]') from (
    select 1 as n, jsonb_build_object('value', 'budget:' || fy, 'label', 'The budget for ' || _fy(fy)) as o from (select distinct fiscal_year fy from budget_lines where org_id = current_org()) z
    union all select 2, jsonb_build_object('value', 'version:' || id, 'label', format('%s budget version %s, %s', kind, id, _fy(fiscal_year))) from budget_versions where org_id = current_org()
    union all select 3, jsonb_build_object('value', 'year:' || y, 'label', 'What happened in ' || _fy(y)) from unnest(_fc_history_years('{199}')) y
    union all select 4, jsonb_build_object('value', 'copy:' || (x ->> 'value'), 'label', 'A copy of ' || (x ->> 'label')) from jsonb_array_elements(opts) x) z);
  newf := _gc_a('new', 'New forecast', 'start_forecast', '{}', jsonb_build_array(_gc_f('p_name', 'Name', 'text', true, null, '{"help":"Like Steady growth, or 3 percent raise."}'), _gc_f('p_from', 'Start from', 'choice', true, null, jsonb_build_object('options', starts)),
    _gc_f('p_years', 'Years ahead', 'number', true, '5', '{"as":"int"}'), _gc_f('p_funds', 'Funds', 'text', true, '199', '{"help":"Three-digit funds, separated by commas."}'), _gc_f('p_opening', 'Fund balance when the first year starts', 'number', false, null, '{"as":"number","help":"Blank uses the balance on file for the year before, if there is one."}')), '{"done":"Started. Enter what it assumes next."}');
  if p.id is null then
    if p_args ->> 'ref' is not null then return null; end if;
    return jsonb_build_object('intro', 'Carry a budget forward and see the first year that does not balance.', 'empty', 'No forecast yet.', 'tiles', '[]'::jsonb, 'sections', '[]'::jsonb, 'actions', case when may then jsonb_build_array(newf) else '[]'::jsonb end);
  end if;
  ed := may and p.status = 'Draft';
  gap := _fc_gap(p.id);
  select * into y0 from _fc_years(p.id) order by fiscal_year limit 1;
  select * into first_ from _fc_years(p.id) where fiscal_year = p.base_year + 1;
  select * into last_ from _fc_years(p.id) order by fiscal_year desc limit 1;
  select * into low from _fc_years(p.id) where fiscal_year > p.base_year order by days nulls last, fiscal_year limit 1;
  yrs := jsonb_build_array(jsonb_build_object('value', 'all', 'label', 'Every year')) || (select jsonb_agg(jsonb_build_object('value', s::text, 'label', _fy(s))) from generate_series(p.base_year + 1, p.base_year + p.years) s);
  keys := (select jsonb_agg(jsonb_build_object('value', key, 'label', part || ': ' || label) order by sort) from _fc_keys());
  if ed then
    acts := jsonb_build_array(_gc_a('assume', 'Enter an assumption', 'set_forecast_assumption', jsonb_build_object('p_plan', p.id), jsonb_build_array(_gc_f('p_key', 'What', 'choice', true, null, jsonb_build_object('options', keys)), _gc_f('p_years', 'Year', 'choice', true, 'all', jsonb_build_object('options', yrs)),
        _gc_f('p_value', 'Figure', 'number', false, null, '{"as":"number","help":"Percents as 3 for 3 percent, tax rates as 0.7575. Blank holds it flat."}'), _gc_f('p_source', 'Where it is from', 'text', false, null, '{"help":"Like the certified roll, the service center''s template, or the pay study."}')), '{"done":"{say}","style":"primary","intro":"K12 Stack supplies no rate and no state aid figure. Every figure is yours, with where it came from."}'),
      _gc_a('raise', 'Price a raise', 'save_forecast_raise', jsonb_build_object('p_plan', p.id), jsonb_build_array(_gc_f('p_name', 'Name', 'text', true), _gc_f('p_percent', 'Percent', 'number', false, null, '{"as":"number"}'), _gc_f('p_flat', 'Flat dollars for each full-time position', 'number', false, null, '{"as":"number"}'), _gc_f('p_step', 'Step, percent', 'number', false, null, '{"as":"number"}')), '{"done":"Priced."}'),
      _gc_a('opening', 'Set the fund balance', 'set_forecast_opening', jsonb_build_object('p_plan', p.id), jsonb_build_array(_gc_f('p_amount', format('Fund balance when %s starts', _fy(p.base_year)), 'number', true, p.opening_balance::text, '{"as":"number"}'), _gc_f('p_source', 'Where it is from', 'text', true, p.opening_source)), '{"done":"Saved."}'));
    if exists (select 1 from fc_enrollment where org_id = current_org()) then acts := acts || jsonb_build_array(_gc_a('students', 'Use the shared enrollment', 'use_shared_enrollment', jsonb_build_object('p_plan', p.id), '[]', '{"confirm":"Replace the students in this forecast with the middle figure Student Records shared?","done":"Students updated for {years} years."}')); end if;
  end if;
  if may then
    acts := acts || jsonb_build_array(newf, _gc_a('compare', case when p.compare then 'Take out of the comparison' else 'Put side by side' end, 'mark_forecast', jsonb_build_object('p_plan', p.id, 'p_what', 'compare'), '[]', '{"done":"Done."}'),
      _gc_a('version', 'Propose a version for the Board', 'propose_forecast_version', jsonb_build_object('p_plan', p.id), jsonb_build_array(_gc_f('p_name', 'Name', 'text', true, null, '{"help":"Like January workshop."}')), '{"done":"Frozen. Someone else checks it and seals it.","intro":"The figures are frozen as they stand now. A second person seals the version."}'));
    if p.status = 'Draft' and check_authority(me, 'finance.forecast.share', dept_for('accounts_payable')) is null then acts := acts || jsonb_build_array(_gc_a('share', 'Share it', 'mark_forecast', jsonb_build_object('p_plan', p.id, 'p_what', 'share'), '[]', '{"confirm":"Once shared, this forecast stays as it is and opens first for everyone who can see it. Share it?","done":"Shared."}')); end if;
    acts := acts || jsonb_build_array(_gc_a('away', 'Put it away', 'mark_forecast', jsonb_build_object('p_plan', p.id, 'p_what', 'put away'), '[]', '{"confirm":"Take this forecast off the screen? Its record is kept.","done":"Put away.","style":"destructive"}'));
  end if;

  secs := jsonb_build_array(_gc_sec('Year by year', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'y' || y.fiscal_year, 'title', _fy(y.fiscal_year) || case when y.fiscal_year = p.base_year then ' (start)' else '' end, 'value', _sc_money(y.net),
        'detail', case when y.net >= 0 then 'Takes in what it spends' when y.money_in >= y.money_out then 'Short only because of one-time spending' else 'Spends more than it takes in' end, 'tone', case when y.net < 0 then 'bad' else 'ok' end, 'status', case when y.days is not null then format('Balance covers %s days', _sc_int(y.days)) end,
        'facts', jsonb_build_array(jsonb_build_array('Money in', _sc_money(y.money_in)), jsonb_build_array('Money out', _sc_money(y.money_out)), jsonb_build_array('One-time and other', case when y.once <> 0 then _sc_money(y.once) end), jsonb_build_array('Fund balance at the end', _sc_money(y.balance)), jsonb_build_array('Days of spending it covers', _sc_int(y.days))))) order by y.fiscal_year) from _fc_years(p.id) y), null,
      jsonb_build_object('table', _sc_table(array['Year', 'Money in', 'Money out', 'One-time and other', 'Left over', 'Fund balance', 'Days covered'], (select jsonb_agg(jsonb_build_array(_fy(y.fiscal_year), _sc_money(y.money_in), _sc_money(y.money_out), case when y.once = 0 then '' else _sc_money(y.once) end, _sc_money(y.net), coalesce(_sc_money(y.balance), 'Not set'), coalesce(_sc_int(y.days), '')) order by y.fiscal_year) from _fc_years(p.id) y)),
        'footer', case when p.opening_balance is null then 'Set the fund balance to see how long it lasts.' when floor_ is not null then format('Your policy asks for %s days. ', _sc_int(floor_)) || coalesce('The first year under it is ' || _fy((select min(fiscal_year) from _fc_years(p.id) where days < floor_ and fiscal_year > p.base_year)) || '.', 'No year falls under it.') end)),
    _gc_sec('What was held flat', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'f' || f.key, 'title', f.label, 'detail', 'Nothing entered for ' || case when array_length(f.years, 1) = p.years then 'any year' else _and_list(array(select _fy(z) from unnest(f.years) z)) end, 'status', 'Held flat', 'tone', 'warn'))) from _fc_flat(p.id) f), 'Every assumption has a figure.',
      '{"footer":"A blank is not a prediction. The amount from the year before is carried as it is until someone enters a figure."}'),
    _gc_sec('What it assumes', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'a' || q.key, 'title', q.label, 'value', q.v, 'detail', q.src, 'facts', q.f)) order by q.sort) from (
        select kk.key, kk.label, kk.sort, case when min(a.value) = max(a.value) then _fc_say(kk.unit, min(a.value)) else _fc_say(kk.unit, min(a.value)) || ' to ' || _fc_say(kk.unit, max(a.value)) end v, string_agg(distinct a.source, '; ') src, jsonb_agg(jsonb_build_array(_fy(a.fiscal_year), _fc_say(kk.unit, a.value)) order by a.fiscal_year) f
          from fc_assumptions a join _fc_keys() kk on kk.key = a.key where a.org_id = current_org() and a.plan = p.id group by 1, 2, 3, kk.unit) q), 'Nothing entered yet, so every year repeats the first.'),
    _gc_sec('Where the money goes', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'g' || q.grp, 'title', q.label, 'value', _sc_money(q.a1), 'detail', case when q.a0 > 0 then format('%s in %s, %s', _sc_money(q.a0), _fy(p.base_year), case when q.a1 = q.a0 then 'no change' else case when q.a1 > q.a0 then 'up ' else 'down ' end || _sc_pct(abs(q.a1 - q.a0) / q.a0 * 100) end) end)) order by q.sort)
        from (select g.grp, g.label, g.sort, sum(r.amount) filter (where r.fiscal_year = p.base_year) a0, sum(r.amount) filter (where r.fiscal_year = p.base_year + p.years) a1 from _fc_run(p.id) r join _fc_groups() g on g.grp = r.grp group by 1, 2, 3) q), null,
      jsonb_build_object('footer', format('In %s, against %s.', _fy(p.base_year + p.years), _fy(p.base_year)), 'table', _sc_table(array['Money'] || array(select _fy(s) from generate_series(p.base_year, p.base_year + p.years) s),
        (select jsonb_agg(z.r order by z.sort) from (select g.sort, jsonb_build_array(g.label) || jsonb_agg(_sc_money(q.a) order by q.fiscal_year) r from (select r.grp, r.fiscal_year, sum(r.amount) a from _fc_run(p.id) r where r.grp <> 'ONE' group by 1, 2) q join _fc_groups() g on g.grp = q.grp group by g.sort, g.label) z)))),
    _gc_sec('What a raise costs', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.name, 'value', _sc_money((x.c ->> 'first')::numeric), 'detail', format('%s in %s, and %s over %s years', _sc_money((x.c ->> 'last')::numeric), _fy(p.base_year + p.years), _sc_money((x.c ->> 'total')::numeric), p.years),
        'status', case when x.c ->> 'gap' is null then 'Balances every year' else 'First gap: ' || _fy((x.c ->> 'gap')::int) end, 'tone', case when x.c ->> 'gap' is null then 'ok' else 'bad' end,
        'facts', jsonb_build_array(jsonb_build_array('Percent', _fc_say('percent', x.percent)), jsonb_build_array('Flat amount', _sc_money(x.flat)), jsonb_build_array('Full-time positions it covers', case when x.flat is not null then _sc_int(coalesce((select value from fc_assumptions fa where fa.org_id = current_org() and fa.plan = p.id and fa.key = 'staff_fte' and fa.fiscal_year = p.base_year + 1), (select sum(fte) from position_budget pb where pb.org_id = current_org() and pb.status = 'Filled'))) end), jsonb_build_array('Step', _fc_say('percent', x.step)), jsonb_build_array('Cost in ' || _fy(p.base_year + 1), _sc_money((x.c ->> 'first')::numeric)), jsonb_build_array('Cost in ' || _fy(p.base_year + p.years), _sc_money((x.c ->> 'last')::numeric))),
        'actions', case when ed then jsonb_build_array(_gc_a('drop', 'Take this option out', 'remove_forecast_raise', jsonb_build_object('p_id', x.id), '[]', '{"done":"Taken out."}')) else '[]'::jsonb end)) order by x.created_at) from (select fr.*, _fc_raise_cost(fr) c from fc_raises fr where fr.org_id = current_org() and fr.plan = p.id) x), 'No raise priced yet.',
      jsonb_build_object('footer', format('Each option is priced against no raise in %s, with the retirement and taxes that follow pay when you have entered that rate. Later years keep what the forecast assumes.', _fy(p.base_year + 1)))));
  select count(*) into cmp from fc_plans where org_id = current_org() and compare and status <> 'Put away';
  if cmp >= 2 then
    secs := secs || jsonb_build_array(_gc_sec('Side by side', (select jsonb_agg(_gc_row(jsonb_build_object('id', 's' || c.id, 'title', c.name, 'value', _sc_money(l.balance), 'detail', format('Fund balance at the end of %s', _fy(l.fiscal_year)), 'status', case when _fc_gap(c.id) is null then 'Balances every year' else 'First gap: ' || _fy(_fc_gap(c.id)) end, 'tone', case when _fc_gap(c.id) is null then 'ok' else 'bad' end,
          'facts', (select jsonb_agg(jsonb_build_array(kk.label, a.v) order by kk.sort) from (select key, string_agg(distinct _fc_say((select unit from _fc_keys() u where u.key = fa.key), value), ', ') v from fc_assumptions fa where fa.org_id = c.org_id and fa.plan = c.id group by 1) a join _fc_keys() kk on kk.key = a.key
               where (select count(distinct coalesce((select string_agg(o.fiscal_year || ':' || o.value, ',' order by o.fiscal_year) from fc_assumptions o where o.org_id = c.org_id and o.plan = c2.id and o.key = a.key), '')) from fc_plans c2 where c2.org_id = c.org_id and c2.compare and c2.status <> 'Put away') > 1), 'open', jsonb_build_object('ref', c.id))) order by c.created_at)
        from fc_plans c cross join lateral (select * from _fc_years(c.id) order by fiscal_year desc limit 1) l where c.org_id = current_org() and c.compare and c.status <> 'Put away'), null,
      jsonb_build_object('footer', 'Open one to see only the assumptions that differ.', 'table', _sc_table(array['Left over'] || array(select name from fc_plans where org_id = current_org() and compare and status <> 'Put away' order by created_at),
        (select jsonb_agg(z.r order by z.y) from (select y.fiscal_year y, jsonb_build_array(_fy(y.fiscal_year)) || jsonb_agg(_sc_money(y.net) order by c.created_at) r from fc_plans c cross join lateral _fc_years(c.id) y where c.org_id = current_org() and c.compare and c.status <> 'Put away' group by 1) z)))));
  end if;
  select sum(total) into pos from position_projection(); select sum(amount) into basepay from fc_base where org_id = current_org() and plan = p.id and grp in ('611', '612', '614');
  secs := secs || jsonb_build_array(_gc_sec('Versions for the Board', (select jsonb_agg(_gc_row(jsonb_build_object('id', v.id, 'title', v.name, 'detail', format('Proposed by %s, %s', pp.full_name, _gc_day(v.proposed_at::date)), 'status', v.status, 'tone', case v.status when 'Sealed' then 'ok' when 'Waiting' then 'warn' else '' end,
        'facts', jsonb_build_array(jsonb_build_array('Sealed by', sp.full_name), jsonb_build_array('Fingerprint', left(v.sha256, 16))) || (select coalesce(jsonb_agg(jsonb_build_array(_fy((y ->> 'fiscal_year')::int), 'Left over ' || _sc_money((y ->> 'net')::numeric))), '[]') from jsonb_array_elements(v.frozen -> 'years') y),
        'actions', case when v.status = 'Waiting' and v.proposed_by = me then jsonb_build_array(_gc_a('back', 'Take it back', 'decide_forecast_version', jsonb_build_object('p_id', v.id, 'p_seal', false), '[]', '{"done":"Taken back."}'))
          when v.status = 'Waiting' and check_authority(me, 'finance.forecast.seal', dept_for('accounts_payable'), null, array[v.proposed_by]) is null then jsonb_build_array(_gc_a('seal', 'Seal it', 'decide_forecast_version', jsonb_build_object('p_id', v.id, 'p_seal', true), '[]', '{"confirm":"You are the second person. Sealing says these are the figures the Board will see.","done":"Sealed.","style":"primary"}')) else '[]'::jsonb end)) order by v.proposed_at desc)
      from fc_versions v left join people pp on pp.id = v.proposed_by left join people sp on sp.id = v.sealed_by where v.org_id = current_org() and v.plan = p.id), 'None yet.'),
    _gc_sec('Where it starts', jsonb_build_array(
      _gc_row(jsonb_build_object('id', 'start', 'title', case split_part(p.base_from, ':', 1) when 'budget' then 'The budget for ' || _fy(p.base_year) when 'version' then 'Budget version ' || split_part(p.base_from, ':', 2) else 'What happened in ' || _fy(p.base_year) end, 'detail', concat_ws(' ', 'Fund' || case when array_length(p.funds, 1) > 1 then 's ' else ' ' end || _and_list(p.funds) || '.', p.base_note))),
      _gc_row(jsonb_build_object('id', 'open', 'title', 'Fund balance when it starts', 'value', coalesce(_sc_money(p.opening_balance), 'Not set'), 'detail', p.opening_source)),
      _gc_row(jsonb_build_object('id', 'pos', 'title', 'Pay and benefits it starts from', 'value', _sc_money(basepay), 'detail', case when pos > 0 then format('The position list prices pay at %s. If the two are far apart, find out why before you rely on this.', _sc_money(pos)) end)))));
  return jsonb_build_object('title', 'Forecast', 'intro', 'A budget carried forward with the figures your district enters. K12 Stack supplies no rate, no tax figure and no state aid figure.',
    'pick', case when jsonb_array_length(opts) > 1 then jsonb_build_object('label', 'Forecast', 'ref', p.id, 'options', opts) end,
    'tiles', jsonb_build_array(_gc_tile('First gap', case when gap is null then 'None' else _fy(gap) end, case when gap is null then 'ok' else 'bad' end, case when gap is null then format('Every year to %s takes in what it spends', _fy(p.base_year + p.years)) else 'The first year that spends more than it takes in' end),
      _gc_tile('Left over in ' || _fy(p.base_year + 1), _sc_money(first_.net), case when first_.net < 0 then 'bad' end),
      _gc_tile('Left over in ' || _fy(p.base_year + p.years), _sc_money(last_.net), case when last_.net < 0 then 'bad' end),
      _gc_tile('Fund balance at the end', coalesce(_sc_money(last_.balance), 'Not set'), case when last_.balance < 0 or last_.days < floor_ then 'bad' end, case when last_.days is not null then format('%s days of spending', _sc_int(last_.days)) end)),
    'actions', acts, 'sections', secs,
    'chart', jsonb_build_object('kind', 'line', 'title', 'Money in and money out', 'unit', 'money', 'x', (select jsonb_agg(_fy(y.fiscal_year) order by y.fiscal_year) from _fc_years(p.id) y), 'series', jsonb_build_array(
      jsonb_build_object('name', 'Money in', 'values', (select jsonb_agg(y.money_in order by y.fiscal_year) from _fc_years(p.id) y)), jsonb_build_object('name', 'Money out', 'values', (select jsonb_agg(y.money_out order by y.fiscal_year) from _fc_years(p.id) y)))));
end $$;
select _register_provider('screen', 'finance.forecast', 'finance', 'finance_forecast_screen(jsonb)', 'business_office/Forecast');

-- ---------------------------------------------------------------- on people's lists: a version that waits for a second person
create function finance_forecast_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select 'ForecastVersion:' || v.id, 'Check a forecast version: ' || v.name, format('%s · proposed by %s', p.name, q.full_name), v.proposed_at::date + 5, '#/business_office/forecast?ref=' || p.id
    from fc_versions v join fc_plans p on p.org_id = v.org_id and p.id = v.plan left join people q on q.id = v.proposed_by
   where v.org_id = current_org() and v.status = 'Waiting' and check_authority(current_person_id(), 'finance.forecast.seal', dept_for('accounts_payable'), null, array[v.proposed_by]) is null $$;
revoke all on function finance_forecast_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'finance.forecast_version', 'finance', 'finance_forecast_todo(jsonb)', 'Forecast versions to check');

select _hand_functions_to_app();
