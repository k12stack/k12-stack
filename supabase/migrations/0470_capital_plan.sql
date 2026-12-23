-- 0470: The capital plan, in Project Management (the gap plan of 2026-12-22, merge 4a).
--
-- What each building needs, scored the way the district weighs it, and funded a year at a time against what there is to spend.
-- K12 Stack suggests a need from the condition of a campus and from equipment past its life; a person confirms every one before
-- it counts. The screen shows what is left out as plainly as what is in. Unit costs are the district's own, with the year each
-- is from. A pick by hand says why. The facility plan report gathers the parts the State's rule names and says which are
-- missing; it never says a plan complies. Project cash by month sets what the open projects will need beside the bond money sold.

insert into authority_rules (org_id, action, role_min, note) select o.id, x.a, x.r, x.n from organizations o cross join (values ('capital.needs.edit', 'Manager', 'Confirm and score what buildings need, and work on the capital plan'), ('capital.plan.share', 'Director', 'Share the capital plan, and record when the facility plan went to the Board')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
create sequence need_seq start 100;
create sequence cplan_seq start 100;

create table unit_costs (
  id uuid primary key default gen_random_uuid(), name text not null, unit text not null, cost numeric(14,2) not null check (cost > 0), cost_year int not null, source text not null, saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
select _org_table('unit_costs');
alter table unit_costs add constraint unit_costs_one_name unique (org_id, name);
create table facility_needs (
  id text primary key default 'FN-' || nextval('need_seq'), location uuid not null references records(id) deferrable, title text not null, kind text not null check (kind in ('Safety', 'Building condition', 'Equipment past its life', 'Rooms and space', 'Learning', 'Site', 'Other')), detail text,
  status text not null default 'Suggested' check (status in ('Suggested', 'Confirmed', 'Done', 'Set aside')), cost numeric(14,2) check (cost > 0), cost_year int, cost_basis text, unit_cost uuid references unit_costs(id) on delete set null, quantity numeric check (quantity > 0),
  safety int not null default 0 check (safety between 0 and 5), condition int not null default 0 check (condition between 0 and 5), space int not null default 0 check (space between 0 and 5), learning int not null default 0 check (learning between 0 and 5),
  asset uuid references records(id) deferrable, project text references capital_projects(id) deferrable, found_by text not null default 'A person' check (found_by in ('A person', 'K12 Stack')), why text, note text,
  created_by uuid references people(id) deferrable, created_at timestamptz not null default now(), confirmed_by uuid references people(id) deferrable, confirmed_at timestamptz
);
select _org_table('facility_needs');
create unique index facility_needs_one_asset on facility_needs (org_id, asset) where asset is not null and status <> 'Done';
create index on facility_needs (location);
create table capital_plans (
  id text not null default 'CAP-' || nextval('cplan_seq'), name text not null, first_year int not null, years int not null default 5 check (years between 1 and 10), growth numeric not null default 4 check (growth between 0 and 25), growth_source text,
  w_safety int not null default 40 check (w_safety between 0 and 100), w_condition int not null default 30 check (w_condition between 0 and 100), w_space int not null default 15 check (w_space between 0 and 100), w_learning int not null default 15 check (w_learning between 0 and 100),
  status text not null default 'Draft' check (status in ('Draft', 'Shared', 'Put away')), created_by uuid references people(id) deferrable, created_at timestamptz not null default now(), shared_by uuid references people(id) deferrable, shared_at timestamptz, frozen jsonb, check (w_safety + w_condition + w_space + w_learning = 100)
);
select _org_table('capital_plans');
alter table capital_plans add primary key (org_id, id);
create table capital_plan_money (plan text not null, fiscal_year int not null, amount numeric(16,2) not null check (amount >= 0), source text not null, saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now());
select _org_table('capital_plan_money');
alter table capital_plan_money add primary key (org_id, plan, fiscal_year), add constraint capital_plan_money_plan_fkey foreign key (org_id, plan) references capital_plans(org_id, id) on delete cascade;
create table capital_plan_picks (plan text not null, need text not null references facility_needs(id) deferrable, fiscal_year int, reason text not null, picked_by uuid references people(id) deferrable, picked_at timestamptz not null default now());
select _org_table('capital_plan_picks');
alter table capital_plan_picks add primary key (org_id, plan, need), add constraint capital_plan_picks_plan_fkey foreign key (org_id, plan) references capital_plans(org_id, id) on delete cascade;
create table campus_capacity (campus uuid not null references records(id) deferrable, students int not null check (students > 0), counted_on date not null, source text not null, saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now());
select _org_table('campus_capacity');
alter table campus_capacity add primary key (org_id, campus);
create table facility_plan_parts (
  id uuid primary key default gen_random_uuid(), part text not null check (part in ('programs', 'condition', 'history', 'site', 'specifications', 'enrollment', 'safety')), location uuid references records(id) deferrable, words text, document uuid references documents(id), as_of date not null, saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now(), check (words is not null or document is not null)
);
select _org_table('facility_plan_parts');
create table facility_plan_presentations (id uuid primary key default gen_random_uuid(), presented_on date not null, note text, missing text[] not null default '{}', recorded_by uuid references people(id) deferrable, recorded_at timestamptz not null default now());
select _org_table('facility_plan_presentations');
create table project_cash (project text not null references capital_projects(id) deferrable, month date not null check (extract(day from month) = 1), amount numeric(16,2) not null check (amount >= 0), saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now());
select _org_table('project_cash');
alter table project_cash add primary key (org_id, project, month);
select _legal_hold_guard_on(t) from unnest(array['unit_costs', 'facility_needs', 'capital_plans', 'capital_plan_money', 'capital_plan_picks', 'campus_capacity', 'facility_plan_parts', 'facility_plan_presentations', 'project_cash']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['unit_costs', 'facility_needs', 'capital_plans', 'capital_plan_money', 'capital_plan_picks', 'campus_capacity', 'facility_plan_parts', 'facility_plan_presentations', 'project_cash'] loop
    execute format('create policy site_read on %I for select to authenticated using ((select current_level()) between 1 and 5 and (select app_staff(''projects'', ''business_office'')))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;

-- ---------------------------------------------------------------- what Maintenance and Student Records say when asked
create function facilities_building_facts() returns table (location uuid, name text, health int, open_high int, failing int, late int) language sql stable security definer set search_path = public as $$
  select h.location, h.name, h.health, (h.open_emergency + h.open_high)::int, h.failing_inspections::int, h.breached::int from campus_health h join records r on r.id = h.location and r.org_id = current_org() where h.zone is not null $$;
create function facilities_equipment_past_life(p_within_years int default 2) returns table (asset uuid, name text, location uuid, category text, ends int, cost numeric, cost_year int) language sql stable security definer set search_path = public as $$
  select d.asset, r.name, d.location, d.category, extract(year from d.acquired)::int + d.life_years, coalesce(d.replacement_cost, d.cost), case when d.replacement_cost is not null then extract(year from current_date)::int else extract(year from d.acquired)::int end
    from asset_details d join records r on r.id = d.asset where d.org_id = current_org() and d.location is not null and d.acquired is not null and d.life_years is not null and d.acquired + make_interval(years => d.life_years) < current_date + make_interval(years => p_within_years)
     and coalesce(d.replacement_cost, d.cost) > 0 and not exists (select 1 from capital_assets k where k.asset = d.asset and k.disposed_on is not null) $$;
create function student_campus_counts() returns table (campus uuid, students int) language sql stable security definer set search_path = public as $$
  with f as (select max(fall) y from enrollment_history where org_id = current_org()), h as (select r.id campus, sum(e.students)::int n from enrollment_history e join f on e.fall = f.y join records r on r.org_id = e.org_id and r.kind = 'location' and r.key = e.campus where e.org_id = current_org() group by r.id)
  select h.campus, h.n from h union all select s.campus, count(*)::int from students s where s.org_id = current_org() and s.status = 'enrolled' and s.campus is not null and not exists (select 1 from h) group by s.campus $$;
create function student_shared_outlook() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('base_fall', base_fall, 'totals', totals, 'shared_at', shared_at) from enrollment_outlooks where org_id = current_org() and status = 'Shared' order by shared_at desc limit 1 $$;
revoke execute on function facilities_building_facts(), facilities_equipment_past_life(int), student_campus_counts(), student_shared_outlook() from public, anon, authenticated;

-- ---------------------------------------------------------------- the steps
create function _rec_id(p_kind text, p_key text) returns uuid language sql stable security definer set search_path = public as $$ select id from records where org_id = current_org() and kind = p_kind and (key = trim(p_key) or (p_kind = 'location' and lower(name) = lower(trim(p_key)))) order by key = trim(p_key) desc limit 1 $$;
create function _need_gate() returns jsonb language sql volatile security definer set search_path = public as $$ select authorize('capital.needs.edit', dept_for('capital')) $$;
create function find_facility_needs() returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate(); n int := 0; x record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  for x in select * from facilities_equipment_past_life(2) e where not exists (select 1 from facility_needs f where f.org_id = current_org() and f.asset = e.asset) loop
    insert into facility_needs (location, title, kind, status, cost, cost_year, cost_basis, condition, safety, asset, found_by, why, created_by) values (x.location, 'Replace ' || x.name, 'Equipment past its life', 'Suggested', x.cost, x.cost_year, 'What Maintenance has on file for replacing it',
      least(5, greatest(2, 3 + (extract(year from current_date)::int - x.ends) / 3)), case when x.category = 'Life safety' then 5 when x.category in ('Electrical', 'Elevator') then 2 else 0 end, x.asset, 'K12 Stack', format('Its life on file %s in %s.', case when x.ends <= extract(year from current_date) then 'ended' else 'ends' end, x.ends), current_person_id());
    n := n + 1;
  end loop;
  for x in select * from facilities_building_facts() b where b.health < 60 and not exists (select 1 from facility_needs f where f.org_id = current_org() and f.location = b.location and f.kind = 'Building condition' and f.found_by = 'K12 Stack' and f.status <> 'Done') loop
    insert into facility_needs (location, title, kind, status, condition, safety, found_by, why, created_by) values (x.location, 'Look at the condition of ' || x.name, 'Building condition', 'Suggested', case when x.health < 45 then 5 when x.health < 55 then 4 else 3 end, case when x.failing > 0 then 3 else 0 end, 'K12 Stack',
      format('Its condition score is %s of 100, with %s and %s.', x.health, _n_words(x.open_high, 'urgent work order open', 'urgent work orders open'), _n_words(x.failing, 'inspection failing', 'inspections failing')), current_person_id());
    n := n + 1;
  end loop;
  return a || jsonb_build_object('found', n, 'say', case when n = 0 then 'Nothing new. Every one it can find is already on the list.' else format('%s added. Each waits for a person to confirm it.', _n_words(n, 'suggestion', 'suggestions')) end);
end $$;
create function save_facility_need(p_location uuid, p_title text, p_kind text, p_detail text default null, p_cost numeric default null, p_unit uuid default null, p_quantity numeric default null, p_safety int default 0, p_condition int default 0, p_space int default 0, p_learning int default 0, p_id text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate(); u unit_costs; c numeric := p_cost; y int := extract(year from current_date); b text := 'An estimate entered by a person'; v_id text := p_id; old facility_needs;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_title, ''))) < 3 then return refuse('capital.needs.edit', 'Say what the building needs in a few words.'); end if;
  if not exists (select 1 from records where id = p_location and org_id = current_org() and kind = 'location') then return refuse('capital.needs.edit', 'Choose a building from the list.'); end if;
  if p_kind is null or p_kind not in ('Safety', 'Building condition', 'Equipment past its life', 'Rooms and space', 'Learning', 'Site', 'Other') then return refuse('capital.needs.edit', 'Choose what kind of need it is.'); end if;
  if exists (select 1 from unnest(array[p_safety, p_condition, p_space, p_learning]) s where s not between 0 and 5) then return refuse('capital.needs.edit', 'Each score is from 0 to 5.'); end if;
  if p_unit is not null then
    select * into u from unit_costs where org_id = current_org() and id = p_unit;
    if u.id is null or coalesce(p_quantity, 0) <= 0 then return refuse('capital.needs.edit', 'Enter how many units, such as square feet.'); end if;
    c := round(u.cost * p_quantity, 2); y := u.cost_year; b := format('%s %s at %s, from %s', trim_scale(p_quantity), u.unit, money_text(u.cost), u.source);
  elsif v_id is not null then
    -- the form sends the cost back as it was: the year it is from stays, or its growth to the year built would be lost
    select * into old from facility_needs where org_id = current_org() and id = v_id;
    if c is null or c = old.cost then c := old.cost; y := coalesce(old.cost_year, y); b := coalesce(old.cost_basis, b); u.id := old.unit_cost; p_quantity := old.quantity; end if;
  end if;
  if v_id is null then
    insert into facility_needs (location, title, kind, detail, status, cost, cost_year, cost_basis, unit_cost, quantity, safety, condition, space, learning, created_by, confirmed_by, confirmed_at) values (p_location, trim(p_title), p_kind, nullif(trim(p_detail), ''), 'Confirmed', c, case when c is not null then y end, case when c is not null then b end, u.id, p_quantity,
      coalesce(p_safety, 0), coalesce(p_condition, 0), coalesce(p_space, 0), coalesce(p_learning, 0), current_person_id(), current_person_id(), now()) returning id into v_id;
  else
    update facility_needs set location = p_location, title = trim(p_title), kind = p_kind, detail = nullif(trim(p_detail), ''), cost = c, cost_year = case when c is not null then y end, cost_basis = case when c is not null then b end, unit_cost = u.id, quantity = p_quantity, safety = coalesce(p_safety, 0), condition = coalesce(p_condition, 0), space = coalesce(p_space, 0), learning = coalesce(p_learning, 0),
      status = case when status = 'Suggested' then 'Confirmed' else status end, confirmed_by = coalesce(confirmed_by, current_person_id()), confirmed_at = coalesce(confirmed_at, now()) where org_id = current_org() and id = v_id;
    if not found then return refuse('capital.needs.edit', 'That need is no longer on the list.', v_id); end if;
  end if;
  return a || jsonb_build_object('id', v_id);
end $$;
create function close_facility_need(p_id text, p_how text, p_note text default null, p_project text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate();
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_how is null or p_how not in ('Done', 'Set aside', 'Confirmed') then return refuse('capital.needs.edit', 'Choose what to do with it.', p_id); end if;
  if p_how = 'Set aside' and length(trim(coalesce(p_note, ''))) < 3 then return refuse('capital.needs.edit', 'Say why it is set aside, so the next person knows.', p_id); end if;
  update facility_needs set status = p_how, note = coalesce(nullif(trim(p_note), ''), note), project = coalesce(p_project, project), confirmed_by = coalesce(confirmed_by, current_person_id()), confirmed_at = coalesce(confirmed_at, now()) where org_id = current_org() and id = p_id;
  if not found then return refuse('capital.needs.edit', 'That need is no longer on the list.', p_id); end if;
  return a;
end $$;
create function save_unit_cost(p_name text, p_unit text, p_cost numeric, p_year int, p_source text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate();
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 2 or length(trim(coalesce(p_unit, ''))) < 1 or coalesce(p_cost, 0) <= 0 or p_year is null or p_year not between 2000 and extract(year from current_date)::int + 1 then return refuse('capital.needs.edit', 'A unit cost needs its name, its unit, the cost and the year it is from.', p_name); end if;
  if length(trim(coalesce(p_source, ''))) < 3 then return refuse('capital.needs.edit', 'Say where the cost is from, like a bid you received.', p_name); end if;
  insert into unit_costs (name, unit, cost, cost_year, source, saved_by) values (trim(p_name), trim(p_unit), p_cost, p_year, trim(p_source), current_person_id())
    on conflict (org_id, name) do update set unit = excluded.unit, cost = excluded.cost, cost_year = excluded.cost_year, source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  return a || jsonb_build_object('said', trim(p_name));
end $$;
create function capital_unit_cost_row(p_args jsonb) returns jsonb language sql security definer set search_path = public as $$ select save_unit_cost(_cell(p_args, 'name'), _cell(p_args, 'unit'), _cell(p_args, 'cost')::numeric, _cell(p_args, 'year')::int, _cell(p_args, 'source')) $$;
create function capital_need_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare v_loc uuid := _rec_id('location', _cell(p_args, 'campus'));
begin
  if v_loc is null then return jsonb_build_object('allowed', false, 'reason', 'There is no campus or building ' || coalesce(_cell(p_args, 'campus'), 'on this row') || '.'); end if;
  return save_facility_need(v_loc, _cell(p_args, 'title'), initcap_first(coalesce(_cell(p_args, 'kind'), 'Other')), _cell(p_args, 'detail'), _cell(p_args, 'cost')::numeric, null, null, coalesce(_cell(p_args, 'safety')::int, 0), coalesce(_cell(p_args, 'condition')::int, 0), coalesce(_cell(p_args, 'space')::int, 0), coalesce(_cell(p_args, 'learning')::int, 0)) || jsonb_build_object('said', _cell(p_args, 'title'));
end $$;
create function save_campus_capacity(p_campus uuid, p_students int, p_counted_on date, p_source text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate();
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(p_students, 0) <= 0 or p_counted_on is null or p_counted_on > current_date or length(trim(coalesce(p_source, ''))) < 3 then return refuse('capital.needs.edit', 'Enter how many students fit, the day it was worked out, and where the figure is from.'); end if;
  if not exists (select 1 from records where id = p_campus and org_id = current_org() and kind = 'location') then return refuse('capital.needs.edit', 'Choose a campus from the list.'); end if;
  insert into campus_capacity (campus, students, counted_on, source, saved_by) values (p_campus, p_students, p_counted_on, trim(p_source), current_person_id()) on conflict (org_id, campus) do update set students = excluded.students, counted_on = excluded.counted_on, source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  perform _publish('capital.campus_capacity.saved', jsonb_build_object('campus', p_campus, 'students', p_students), null);
  return a;
end $$;
create function capital_capacity_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare v_loc uuid := _rec_id('location', _cell(p_args, 'campus'));
begin
  if v_loc is null then return jsonb_build_object('allowed', false, 'reason', 'There is no campus ' || coalesce(_cell(p_args, 'campus'), 'on this row') || '.'); end if;
  return save_campus_capacity(v_loc, _cell(p_args, 'students')::int, coalesce(_cell(p_args, 'counted_on')::date, current_date), _cell(p_args, 'source')) || jsonb_build_object('said', _cell(p_args, 'campus'));
end $$;
do $$ begin if to_regproc('public.initcap_first') is null then execute $f$create function initcap_first(t text) returns text language sql immutable set search_path = public as $b$ select upper(left(trim(t), 1)) || lower(substr(trim(t), 2)) $b$ $f$; end if; end $$;

create function save_capital_plan(p_name text, p_first_year int, p_years int default 5, p_growth numeric default 4, p_growth_source text default null, p_safety int default 40, p_condition int default 30, p_space int default 15, p_learning int default 15, p_id text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate(); v_id text := p_id;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 3 then return refuse('capital.needs.edit', 'Name the plan.'); end if;
  if p_first_year is null or p_first_year not between fiscal_year() - 1 and fiscal_year() + 10 or p_years is null or p_years not between 1 and 10 then return refuse('capital.needs.edit', 'Choose a first year near this one, and 1 to 10 years.'); end if;
  if coalesce(p_safety, 0) + coalesce(p_condition, 0) + coalesce(p_space, 0) + coalesce(p_learning, 0) <> 100 then return refuse('capital.needs.edit', 'The four weights add up to 100. Yours add up to ' || (coalesce(p_safety, 0) + coalesce(p_condition, 0) + coalesce(p_space, 0) + coalesce(p_learning, 0)) || '.'); end if;
  if p_growth is null or p_growth not between 0 and 25 then return refuse('capital.needs.edit', 'Enter how much costs grow in a year, from 0 to 25 percent.'); end if;
  if v_id is null then insert into capital_plans (name, first_year, years, growth, growth_source, w_safety, w_condition, w_space, w_learning, created_by) values (trim(p_name), p_first_year, p_years, p_growth, p_growth_source, p_safety, p_condition, p_space, p_learning, current_person_id()) returning id into v_id;
  else
    update capital_plans set name = trim(p_name), first_year = p_first_year, years = p_years, growth = p_growth, growth_source = p_growth_source, w_safety = p_safety, w_condition = p_condition, w_space = p_space, w_learning = p_learning where org_id = current_org() and id = v_id and status = 'Draft';
    if not found then return refuse('capital.needs.edit', 'A shared plan does not change. Start a new one.', v_id); end if;
  end if;
  return a || jsonb_build_object('id', v_id);
end $$;
create function set_plan_money(p_plan text, p_year int, p_amount numeric, p_source text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate(); p capital_plans;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from capital_plans where org_id = current_org() and id = p_plan;
  if p.id is null or p.status <> 'Draft' then return refuse('capital.needs.edit', 'A shared plan does not change. Start a new one.', p_plan); end if;
  if p_year is null or p_year not between p.first_year and p.first_year + p.years - 1 then return refuse('capital.needs.edit', format('This plan runs from %s to %s.', _fy(p.first_year), _fy(p.first_year + p.years - 1)), p_plan); end if;
  if p_amount is null or p_amount < 0 or length(trim(coalesce(p_source, ''))) < 3 then return refuse('capital.needs.edit', 'Enter what there is to spend that year, and where it comes from.', p_plan); end if;
  insert into capital_plan_money (plan, fiscal_year, amount, source, saved_by) values (p_plan, p_year, p_amount, trim(p_source), current_person_id()) on conflict (org_id, plan, fiscal_year) do update set amount = excluded.amount, source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  return a;
end $$;
-- Put one need in a year, or leave it out, whatever its score. The reason stays on the plan.
create function pick_plan_need(p_plan text, p_need text, p_year int default null, p_reason text default null, p_clear boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate(); p capital_plans;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from capital_plans where org_id = current_org() and id = p_plan;
  if p.id is null or p.status <> 'Draft' then return refuse('capital.needs.edit', 'A shared plan does not change. Start a new one.', p_plan); end if;
  if p_clear then delete from capital_plan_picks where org_id = current_org() and plan = p_plan and need = p_need; return a; end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('capital.needs.edit', 'Say why. The reason shows on the plan.', p_need); end if;
  if p_year is not null and p_year not between p.first_year and p.first_year + p.years - 1 then return refuse('capital.needs.edit', format('This plan runs from %s to %s.', _fy(p.first_year), _fy(p.first_year + p.years - 1)), p_plan); end if;
  if not exists (select 1 from facility_needs where org_id = current_org() and id = p_need and status = 'Confirmed') then return refuse('capital.needs.edit', 'Confirm the need first.', p_need); end if;
  insert into capital_plan_picks (plan, need, fiscal_year, reason, picked_by) values (p_plan, p_need, p_year, trim(p_reason), current_person_id()) on conflict (org_id, plan, need) do update set fiscal_year = excluded.fiscal_year, reason = excluded.reason, picked_by = excluded.picked_by, picked_at = now();
  return a;
end $$;
create function share_capital_plan(p_id text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('capital.plan.share', dept_for('capital'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from capital_plan_money where org_id = current_org() and plan = p_id) then return refuse('capital.plan.share', 'Enter what there is to spend first.', p_id); end if;
  update capital_plans set status = 'Shared', shared_by = current_person_id(), shared_at = now(), frozen = (select coalesce(jsonb_agg(to_jsonb(r) || to_jsonb(n)), '[]') from _cp_work(p_id) r join _cp_needs(p_id) n on n.id = r.need) where org_id = current_org() and id = p_id and status = 'Draft';
  if not found then return refuse('capital.plan.share', 'That plan is already shared.', p_id); end if;
  perform _publish('capital.plan.shared', jsonb_build_object('plan', p_id), null);
  return a;
end $$;

-- The plan worked out. A need's score is its four marks, 0 to 5, by the plan's weights, out of 100. Each year, picks made by hand
-- come first, then the highest scores that still fit; a need too large for what is left waits, and a smaller one may go ahead of
-- it. Costs grow each year from the year each is from. Nothing is funded in part.
create function _cp_work(p_plan text) returns table (need text, score numeric, fiscal_year int, cost numeric, by_hand boolean, reason text, why_out text) language plpgsql stable security definer set search_path = public as $$
declare p capital_plans; y int; have numeric; x record; done text[] := '{}'; c numeric;
begin
  select * into p from capital_plans where org_id = current_org() and id = p_plan;
  if p.id is null then return; end if;
  for y in p.first_year .. p.first_year + p.years - 1 loop
    have := coalesce((select m.amount from capital_plan_money m where m.org_id = current_org() and m.plan = p_plan and m.fiscal_year = y), 0);
    for x in select n.*, k.fiscal_year ky, k.reason kr, k.need is not null picked, round((n.safety * p.w_safety + n.condition * p.w_condition + n.space * p.w_space + n.learning * p.w_learning) / 5.0, 1) s from facility_needs n left join capital_plan_picks k on k.org_id = n.org_id and k.plan = p_plan and k.need = n.id
              where n.org_id = current_org() and n.status = 'Confirmed' and n.cost is not null and not n.id = any (done) and (k.need is null or k.fiscal_year = y) order by (k.need is not null) desc, s desc, n.cost, n.id loop
      c := round(x.cost * power(1 + p.growth / 100, greatest(0, y - coalesce(x.cost_year, y))), 0);
      if x.picked or c <= have then
        have := have - c; done := done || x.id; need := x.id; score := x.s; fiscal_year := y; cost := c; by_hand := x.picked; reason := x.kr; why_out := null; return next;
      end if;
    end loop;
  end loop;
  return query select n.id, round((n.safety * p.w_safety + n.condition * p.w_condition + n.space * p.w_space + n.learning * p.w_learning) / 5.0, 1), null::int, round(n.cost * power(1 + p.growth / 100, greatest(0, p.first_year - coalesce(n.cost_year, p.first_year))), 0), k.need is not null, k.reason,
      case when k.need is not null then 'Left out by hand' when n.cost is null then 'It has no cost yet' else 'It does not fit the money' end
    from facility_needs n left join capital_plan_picks k on k.org_id = n.org_id and k.plan = p_plan and k.need = n.id where n.org_id = current_org() and n.status = 'Confirmed' and not n.id = any (done);
end $$;
-- What a plan says: worked out now while it is a draft, and as it stood on the day it was shared after that
create function _cp_run(p_plan text) returns table (need text, score numeric, fiscal_year int, cost numeric, by_hand boolean, reason text, why_out text) language plpgsql stable security definer set search_path = public as $$
declare f jsonb;
begin
  select frozen into f from capital_plans where org_id = current_org() and id = p_plan and status <> 'Draft';
  if f is null then return query select * from _cp_work(p_plan); else return query select z.* from jsonb_to_recordset(f) as z(need text, score numeric, fiscal_year int, cost numeric, by_hand boolean, reason text, why_out text); end if;
end $$;

-- Each need as the plan shows it: as it is now for a draft, and as it was on the day a plan was shared
create function _cp_needs(p_plan text) returns table (id text, title text, place text, kind text, safety int, condition int, space int, learning int, cost_basis text, cost_year int) language plpgsql stable security definer set search_path = public as $$
declare f jsonb;
begin
  select frozen into f from capital_plans c where c.org_id = current_org() and c.id = p_plan and c.status <> 'Draft';
  if f is null then return query select n.id, n.title, l.name, n.kind, n.safety::int, n.condition::int, n.space::int, n.learning::int, n.cost_basis, n.cost_year::int from facility_needs n join records l on l.id = n.location where n.org_id = current_org();
  else return query select z.* from jsonb_to_recordset(f) as z(id text, title text, place text, kind text, safety int, condition int, space int, learning int, cost_basis text, cost_year int); end if;
end $$;

-- ---------------------------------------------------------------- the Capital plan screen
create function _need_fields(n facility_needs) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(_gc_f('p_location', 'Building', 'choice', true, n.location::text, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', id, 'label', name) order by name) from records where org_id = current_org() and kind = 'location'))), _gc_f('p_title', 'What it needs', 'text', true, n.title),
    _gc_f('p_kind', 'Kind', 'choice', true, coalesce(n.kind, 'Building condition'), jsonb_build_object('options', _gc_words(array['Safety', 'Building condition', 'Equipment past its life', 'Rooms and space', 'Learning', 'Site', 'Other']))), _gc_f('p_detail', 'More about it', 'long', false, n.detail),
    _gc_f('p_cost', 'Cost today', 'number', false, case when n.unit_cost is null then trim_scale(n.cost)::text end, '{"as":"number","help":"Or choose one of your unit costs below."}'), _gc_f('p_unit', 'Or a unit cost', 'choice', false, n.unit_cost::text, jsonb_build_object('options', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', format('%s, %s for each %s', name, money_text(cost), unit)) order by name), '[]') from unit_costs where org_id = current_org()), 'none', 'None')),
    _gc_f('p_quantity', 'How many units', 'number', false, trim_scale(n.quantity)::text, '{"as":"number"}'), _gc_f('p_safety', 'Safety, 0 to 5', 'number', false, coalesce(n.safety, 0)::text, '{"as":"int","help":"5 is someone could be hurt."}'), _gc_f('p_condition', 'Condition, 0 to 5', 'number', false, coalesce(n.condition, 0)::text, '{"as":"int","help":"5 is failing now."}'),
    _gc_f('p_space', 'Rooms, 0 to 5', 'number', false, coalesce(n.space, 0)::text, '{"as":"int","help":"5 is no room for the students."}'), _gc_f('p_learning', 'Learning, 0 to 5', 'number', false, coalesce(n.learning, 0)::text, '{"as":"int","help":"5 is a program cannot run."}')) $$;
create function capital_plan_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := check_authority(current_person_id(), 'capital.needs.edit', dept_for('capital')) is null; shr boolean := check_authority(current_person_id(), 'capital.plan.share', dept_for('capital')) is null; p capital_plans; blank facility_needs; acts jsonb := '[]'; ref text := p_args ->> 'ref'; ys jsonb; total numeric; inn numeric; opts jsonb; pf jsonb;
begin
  if not _site_reads() then return null; end if;
  select * into p from capital_plans where org_id = current_org() and status <> 'Put away' and (ref is null or id = ref) order by status = 'Shared' desc, coalesce(shared_at, created_at) desc limit 1;
  if p.id is null and ref is not null then return null; end if;
  select jsonb_agg(jsonb_build_object('value', id, 'label', name || case when status = 'Draft' then ', draft' else '' end) order by created_at) into opts from capital_plans where org_id = current_org() and status <> 'Put away';
  pf := jsonb_build_array(_gc_f('p_name', 'Name', 'text', true, p.name), _gc_f('p_first_year', 'First fiscal year', 'number', true, coalesce(p.first_year, fiscal_year() + 1)::text, '{"as":"int","help":"The year it ends."}'), _gc_f('p_years', 'How many years', 'number', true, coalesce(p.years, 5)::text, '{"as":"int"}'), _gc_f('p_growth', 'Costs grow each year, percent', 'number', true, coalesce(trim_scale(p.growth)::text, '4'), '{"as":"number"}'), _gc_f('p_growth_source', 'Where that is from', 'text', false, p.growth_source),
      _gc_f('p_safety', 'Weight for safety', 'number', true, coalesce(p.w_safety, 40)::text, '{"as":"int","help":"The four weights add up to 100."}'), _gc_f('p_condition', 'Weight for condition', 'number', true, coalesce(p.w_condition, 30)::text, '{"as":"int"}'), _gc_f('p_space', 'Weight for rooms', 'number', true, coalesce(p.w_space, 15)::text, '{"as":"int"}'), _gc_f('p_learning', 'Weight for learning', 'number', true, coalesce(p.w_learning, 15)::text, '{"as":"int"}'));
  if may then
    acts := jsonb_build_array(_gc_a('need', 'Add a need', 'save_facility_need', '{}', _need_fields(blank), '{"done":"Added.","style":"primary"}'), _gc_a('find', 'Look for needs', 'find_facility_needs', '{}', '[]', '{"done":"{say}","confirm":"Look through Maintenance''s records for equipment past its life and campuses in poor condition? Each one it finds waits for you to confirm it."}'),
      _gc_a('unit', 'Add a unit cost', 'save_unit_cost', '{}', jsonb_build_array(_gc_f('p_name', 'What it is', 'text', true, null, '{"help":"Like Roof replacement."}'), _gc_f('p_unit', 'Unit', 'text', true, 'square foot'), _gc_f('p_cost', 'Cost for each unit', 'number', true, null, '{"as":"number"}'), _gc_f('p_year', 'The year it is from', 'number', true, extract(year from current_date)::text, '{"as":"int"}'), _gc_f('p_source', 'Where it is from', 'text', true)), '{"done":"Saved."}'),
      _gc_a('plan', 'New plan', 'save_capital_plan', '{}', case when p.id is null then pf else jsonb_set(pf, '{0,value}', '""') end, '{"done":"Started. Enter what there is to spend next."}'));
    if p.status = 'Draft' then acts := acts || jsonb_build_array(_gc_a('edit', 'Change this plan', 'save_capital_plan', jsonb_build_object('p_id', p.id), pf, '{"done":"Saved."}')); end if;
  end if;
  if shr and p.status = 'Draft' then acts := acts || jsonb_build_array(_gc_a('share', 'Share this plan', 'share_capital_plan', jsonb_build_object('p_id', p.id), '[]', '{"confirm":"Share this plan with the offices that read Projects? A shared plan does not change.","done":"Shared."}')); end if;
  if p.id is not null then
    select sum(r.cost), sum(r.cost) filter (where r.fiscal_year is not null) into total, inn from _cp_run(p.id) r;
    select jsonb_agg(jsonb_build_object('y', y, 'have', coalesce(m.amount, 0), 'src', m.source, 'use', coalesce(u.c, 0), 'n', coalesce(u.n, 0)) order by y) into ys from generate_series(p.first_year, p.first_year + p.years - 1) y left join capital_plan_money m on m.org_id = current_org() and m.plan = p.id and m.fiscal_year = y left join lateral (select sum(r.cost) c, count(*) n from _cp_run(p.id) r where r.fiscal_year = y) u on true;
  end if;
  return jsonb_strip_nulls(jsonb_build_object('intro', case when p.id is null then 'What each building needs, and what there is to pay for it.' else format('%s to %s. Costs grow %s a year%s. Safety counts %s, condition %s, rooms %s and learning %s, out of 100.', _fy(p.first_year), _fy(p.first_year + p.years - 1), _sc_pct(p.growth), coalesce(' (' || p.growth_source || ')', ''), p.w_safety, p.w_condition, p.w_space, p.w_learning) end,
      'pick', case when jsonb_array_length(opts) > 1 then jsonb_build_object('label', 'Plan', 'ref', p.id, 'options', opts) end, 'chart', case when ys is not null then jsonb_build_object('kind', 'bar', 'title', 'What there is to spend, and what the plan uses', 'unit', 'money', 'x', (select jsonb_agg(_fy((e ->> 'y')::int) order by e ->> 'y') from jsonb_array_elements(ys) e),
        'series', jsonb_build_array(jsonb_build_object('name', 'To spend', 'values', (select jsonb_agg((e ->> 'have')::numeric order by e ->> 'y') from jsonb_array_elements(ys) e)), jsonb_build_object('name', 'Used', 'values', (select jsonb_agg((e ->> 'use')::numeric order by e ->> 'y') from jsonb_array_elements(ys) e)))) end)) || jsonb_build_object('actions', acts,
    'tiles', (select jsonb_build_array(_gc_tile('Confirmed needs', (count(*) filter (where status = 'Confirmed'))::text, null, _sc_money(coalesce(sum(cost) filter (where status = 'Confirmed'), 0)) || ' at the costs on file'), _gc_tile('Waiting to be confirmed', (count(*) filter (where status = 'Suggested'))::text, case when count(*) filter (where status = 'Suggested') > 0 then 'warn' end)) from facility_needs where org_id = current_org())
      || case when p.id is not null then jsonb_build_array(_gc_tile('Funded in this plan', _sc_money(coalesce(inn, 0)), null, (select count(*) from _cp_run(p.id) r where r.fiscal_year is not null) || ' needs'), _gc_tile('Left out', _sc_money(coalesce(total, 0) - coalesce(inn, 0)), case when coalesce(total, 0) > coalesce(inn, 0) then 'bad' end, (select count(*) from _cp_run(p.id) r where r.fiscal_year is null) || ' needs')) else '[]'::jsonb end,
    'sections', case when p.id is not null then
      jsonb_build_array(_gc_sec('Year by year', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'y' || (e ->> 'y'), 'title', _fy((e ->> 'y')::int), 'value', _sc_money((e ->> 'use')::numeric), 'detail', format('%s to spend%s', _sc_money((e ->> 'have')::numeric), coalesce(', ' || (e ->> 'src'), ', nothing entered yet')), 'status', case when (e ->> 'use')::numeric > (e ->> 'have')::numeric then 'Over by ' || _sc_money((e ->> 'use')::numeric - (e ->> 'have')::numeric) end, 'tone', case when (e ->> 'use')::numeric > (e ->> 'have')::numeric then 'bad' end,
              'lines', (select jsonb_agg(jsonb_build_object('title', n.title, 'detail', l.name || case when r.by_hand then ' · Picked by hand: ' || r.reason else '' end, 'value', _sc_money(r.cost)) order by r.by_hand desc, r.score desc) from _cp_run(p.id) r join _cp_needs(p.id) n on n.id = r.need cross join lateral (select n.place as name) l where r.fiscal_year = (e ->> 'y')::int),
              'actions', case when may and p.status = 'Draft' then jsonb_build_array(_gc_a('money', 'What there is to spend', 'set_plan_money', jsonb_build_object('p_plan', p.id, 'p_year', (e ->> 'y')::int), jsonb_build_array(_gc_f('p_amount', 'To spend', 'number', true, case when (e ->> 'have')::numeric > 0 then e ->> 'have' end, '{"as":"number"}'), _gc_f('p_source', 'Where it comes from', 'text', true, e ->> 'src')), '{"done":"Saved."}')) end)) order by e ->> 'y') from jsonb_array_elements(ys) e)),
        _gc_sec('Funded', (select jsonb_agg(_gc_row(jsonb_build_object('id', n.id, 'title', n.title, 'value', _sc_money(r.cost), 'detail', concat_ws(' · ', l.name, n.kind, 'Score ' || trim_scale(r.score)), 'status', _fy(r.fiscal_year), 'tone', 'ok', 'facts', jsonb_build_array(jsonb_build_array('Safety, condition, rooms, learning', format('%s, %s, %s, %s', n.safety, n.condition, n.space, n.learning)), jsonb_build_array('Cost', n.cost_basis || ', ' || n.cost_year), jsonb_build_array('Picked by hand', r.reason)),
              'actions', case when may and p.status = 'Draft' then _need_pick(p, n.id, r.by_hand) end)) order by r.fiscal_year, r.score desc) from _cp_run(p.id) r join _cp_needs(p.id) n on n.id = r.need cross join lateral (select n.place as name) l where r.fiscal_year is not null), 'Nothing is funded yet. Enter what there is to spend.'),
        _gc_sec('Left out', (select jsonb_agg(_gc_row(jsonb_build_object('id', n.id, 'title', n.title, 'value', _sc_money(r.cost), 'detail', concat_ws(' · ', l.name, n.kind, 'Score ' || trim_scale(r.score)), 'status', r.why_out, 'tone', case when n.safety >= 4 then 'bad' else 'warn' end, 'facts', jsonb_build_array(jsonb_build_array('Safety, condition, rooms, learning', format('%s, %s, %s, %s', n.safety, n.condition, n.space, n.learning)), jsonb_build_array('Cost', n.cost_basis || ', ' || n.cost_year), jsonb_build_array('Why', r.reason)),
              'actions', case when may and p.status = 'Draft' then _need_pick(p, n.id, r.by_hand) end)) order by r.score desc) from _cp_run(p.id) r join _cp_needs(p.id) n on n.id = r.need cross join lateral (select n.place as name) l where r.fiscal_year is null), 'Nothing is left out.', '{"footer":"The highest scores first. These are real needs that this plan does not pay for."}')) else '[]'::jsonb end
      || jsonb_build_array(_gc_sec('Waiting to be confirmed', (select jsonb_agg(_gc_row(jsonb_build_object('id', n.id, 'title', n.title, 'value', _sc_money(n.cost), 'detail', concat_ws(' · ', l.name, n.why), 'status', 'Found by K12 Stack', 'tone', 'warn', 'actions', case when may then jsonb_build_array(_gc_a('ok', 'Check it and confirm', 'save_facility_need', jsonb_build_object('p_id', n.id), _need_fields(n), '{"done":"Confirmed.","style":"primary"}'),
            _gc_a('no', 'Set it aside', 'close_facility_need', jsonb_build_object('p_id', n.id, 'p_how', 'Set aside'), jsonb_build_array(_gc_f('p_note', 'Why', 'text', true)), '{"done":"Set aside."}')) end)) order by n.safety desc, n.condition desc, n.cost desc nulls last) from facility_needs n join records l on l.id = n.location where n.org_id = current_org() and n.status = 'Suggested'), 'Nothing is waiting.'),
        _gc_sec('Every confirmed need', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'all' || n.id, 'title', n.title, 'value', _sc_money(n.cost), 'detail', concat_ws(' · ', l.name, n.kind), 'facts', jsonb_build_array(jsonb_build_array('More', n.detail), jsonb_build_array('Safety, condition, rooms, learning', format('%s, %s, %s, %s', n.safety, n.condition, n.space, n.learning)), jsonb_build_array('Cost', n.cost_basis || ', ' || n.cost_year), jsonb_build_array('Confirmed', concat_ws(', ', _site_name(n.confirmed_by, null), _gc_when(n.confirmed_at)))),
            'actions', case when may then jsonb_build_array(_gc_a('edit', 'Change it', 'save_facility_need', jsonb_build_object('p_id', n.id), _need_fields(n), '{"done":"Saved."}'), _gc_a('done', 'It is done', 'close_facility_need', jsonb_build_object('p_id', n.id, 'p_how', 'Done'), jsonb_build_array(_gc_f('p_project', 'The project that did it', 'choice', false, null, jsonb_build_object('options', _site_projects(), 'none', 'None')), _gc_f('p_note', 'Note', 'text')), '{"done":"Marked done."}'),
              _gc_a('no', 'Set it aside', 'close_facility_need', jsonb_build_object('p_id', n.id, 'p_how', 'Set aside'), jsonb_build_array(_gc_f('p_note', 'Why', 'text', true)), '{"done":"Set aside.","style":"destructive"}')) end)) order by l.name, n.title) from facility_needs n join records l on l.id = n.location where n.org_id = current_org() and n.status = 'Confirmed'), 'No needs are confirmed yet.'),
        _gc_sec('Your unit costs', (select jsonb_agg(_gc_row(jsonb_build_object('id', u.id, 'title', u.name, 'value', money_text(u.cost), 'detail', format('For each %s, %s, %s', u.unit, u.cost_year, u.source))) order by u.name) from unit_costs u where u.org_id = current_org()), 'None yet. Add one, or load them from Import.')));
end $$;
create function _need_pick(p capital_plans, p_need text, p_by_hand boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(_gc_a('pick', 'Choose its year by hand', 'pick_plan_need', jsonb_build_object('p_plan', p.id, 'p_need', p_need), jsonb_build_array(_gc_f('p_year', 'Year', 'choice', false, null, jsonb_build_object('as', 'int', 'options', (select jsonb_agg(jsonb_build_object('value', y::text, 'label', _fy(y)) order by y) from generate_series(p.first_year, p.first_year + p.years - 1) y), 'none', 'Leave it out')), _gc_f('p_reason', 'Why', 'text', true)), '{"done":"Saved."}'))
      || case when p_by_hand then jsonb_build_array(_gc_a('auto', 'Let its score decide', 'pick_plan_need', jsonb_build_object('p_plan', p.id, 'p_need', p_need, 'p_clear', true), '[]', '{"done":"Saved."}')) else '[]'::jsonb end $$;
select _register_provider('screen', 'capital.capital_plan', 'capital', 'capital_plan_screen(jsonb)', 'projects/Capital plan');
select _register_provider('import_row', 'capital.facility_needs', 'capital', 'capital_need_row(jsonb)', 'facility_needs');
select _register_provider('import_row', 'capital.unit_costs', 'capital', 'capital_unit_cost_row(jsonb)', 'unit_costs');
select _register_provider('import_row', 'capital.campus_capacity', 'capital', 'capital_capacity_row(jsonb)', 'campus_capacity');

-- ---------------------------------------------------------------- the facility plan report
-- The seven parts the State's rule on long-range facility plans names, read in December 2026 from a published copy. The official
-- page could not be opened that day, so the rule is not in the legal baseline yet and the screen says to check the rule itself. K12 Stack lists what is on file and what is missing, and never
-- says that a plan meets the rule: that is for the district and its attorney.
create function _fp_part_names() returns table (part text, title text, help text, sort int) language sql immutable set search_path = public as $$
  values ('programs', 'Instructional programs, now and planned', 'What is taught in each building and what is coming.', 1), ('condition', 'Age and condition of buildings and systems', 'K12 Stack fills this from Maintenance. Add what an assessment found.', 2), ('history', 'Completed capital projects', 'K12 Stack fills this from Projects. Add earlier work.', 3), ('site', 'Site evaluation', 'Each site: size, drainage, access, traffic and utilities.', 4),
         ('specifications', 'Educational specifications', 'The district''s own, by kind of campus.', 5), ('enrollment', 'Enrollment projections and how many students each campus holds', 'K12 Stack fills this from the enrollment outlook that Student Records shares and the capacities you enter.', 6), ('safety', 'Where each campus stands on the safety standards', 'Which standards are met and which are not, for each campus.', 7) $$;
create function save_facility_plan_part(p_part text, p_words text, p_as_of date, p_location uuid default null, p_document uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate();
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from _fp_part_names() where part = p_part) then return refuse('capital.needs.edit', 'Choose a part of the plan.', p_part); end if;
  if p_document is null and length(trim(coalesce(p_words, ''))) < 10 then return refuse('capital.needs.edit', 'Write what the plan says, or attach the document.', p_part); end if;
  if p_as_of is null or p_as_of > current_date then return refuse('capital.needs.edit', 'Enter the day it was true.', p_part); end if;
  insert into facility_plan_parts (part, location, words, document, as_of, saved_by) values (p_part, p_location, nullif(trim(p_words), ''), p_document, p_as_of, current_person_id());
  return a;
end $$;
create function remove_facility_plan_part(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _need_gate();
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from facility_plan_parts where org_id = current_org() and id = p_id;
  return a;
end $$;
create function _fp_missing() returns text[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(n.title order by n.sort), '{}') from _fp_part_names() n where not exists (select 1 from facility_plan_parts x where x.org_id = current_org() and x.part = n.part)
     and not case n.part when 'condition' then exists (select 1 from facilities_building_facts()) when 'history' then exists (select 1 from capital_projects where org_id = current_org() and phase = 'Complete') when 'enrollment' then student_shared_outlook() is not null and exists (select 1 from campus_capacity where org_id = current_org()) else false end $$;
create function record_plan_presentation(p_on date, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('capital.plan.share', dept_for('capital'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_on is null or p_on > current_date then return refuse('capital.plan.share', 'Enter the day the Board saw it.'); end if;
  insert into facility_plan_presentations (presented_on, note, missing, recorded_by) values (p_on, nullif(trim(p_note), ''), _fp_missing(), current_person_id());
  return a;
end $$;
create function capital_facility_plan_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := check_authority(current_person_id(), 'capital.needs.edit', dept_for('capital')) is null; shr boolean := check_authority(current_person_id(), 'capital.plan.share', dept_for('capital')) is null; miss text[] := _fp_missing(); lst facility_plan_presentations; o jsonb := student_shared_outlook(); locs jsonb; f jsonb;
begin
  if not _site_reads() then return null; end if;
  select * into lst from facility_plan_presentations where org_id = current_org() order by presented_on desc limit 1;
  select jsonb_agg(jsonb_build_object('value', location, 'label', name) order by name) into locs from facilities_building_facts();
  return jsonb_build_object('title', 'Facility plan', 'intro', 'The parts of a long-range facility plan, what is on file for each, and what is missing.', 'note', 'The parts follow the State''s rule on long-range facility plans, as read in a published copy in December 2026. Check the rule itself, with your attorney, before you rely on this list. K12 Stack does not say whether a plan meets the rule.',
    'tiles', jsonb_build_array(_gc_tile('Parts on file', format('%s of 7', 7 - cardinality(miss)), case when cardinality(miss) = 0 then 'ok' else 'warn' end), _gc_tile('Last taken to the Board', coalesce(_gc_day(lst.presented_on), 'Not recorded')), _gc_tile('Five years from then', coalesce(_gc_day((lst.presented_on + interval '5 years')::date), 'Not known'), case when lst.presented_on + interval '5 years' < current_date + 180 then 'warn' end, 'How long the copy of the rule says a plan lasts')),
    'actions', case when may then jsonb_build_array(_gc_a('add', 'Write a part', 'save_facility_plan_part', '{}', jsonb_build_array(_gc_f('p_part', 'Part', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', part, 'label', title) order by sort) from _fp_part_names()))), _gc_f('p_location', 'Campus', 'choice', false, null, jsonb_build_object('options', locs, 'none', 'The whole district')), _gc_f('p_words', 'What the plan says', 'long', true), _gc_f('p_as_of', 'As of', 'date', true)), '{"done":"Saved.","style":"primary"}'),
        _gc_a('attach', 'Attach a document', 'save_facility_plan_part', jsonb_build_object('p_words', null), jsonb_build_array(_gc_f('p_part', 'Part', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', part, 'label', title) order by sort) from _fp_part_names()))), _gc_f('p_location', 'Campus', 'choice', false, null, jsonb_build_object('options', locs, 'none', 'The whole district')), _gc_f('p_as_of', 'As of', 'date', true)), '{"kind":"attach","document_kind":"facility_plan","done":"Filed."}'),
        _gc_a('capacity', 'Enter how many students a campus holds', 'save_campus_capacity', '{}', jsonb_build_array(_gc_f('p_campus', 'Campus', 'choice', true, null, jsonb_build_object('options', locs)), _gc_f('p_students', 'Students', 'number', true, null, '{"as":"int"}'), _gc_f('p_counted_on', 'Worked out on', 'date', true), _gc_f('p_source', 'Where the figure is from', 'text', true)), '{"done":"Saved."}')) else '[]'::jsonb end
      || case when shr then jsonb_build_array(_gc_a('board', 'Record that the Board saw it', 'record_plan_presentation', '{}', jsonb_build_array(_gc_f('p_on', 'Day', 'date', true), _gc_f('p_note', 'Note', 'text')), '{"done":"Recorded, with what was missing that day."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('Missing', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'm' || n.part, 'title', n.title, 'detail', n.help, 'status', 'Missing', 'tone', 'bad')) order by n.sort) from _fp_part_names() n where n.title = any (miss)), 'Every part has something on file.'))
      || (select jsonb_agg(_gc_sec(n.title, coalesce((select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', coalesce(l.name, 'The whole district'), 'detail', concat_ws(' · ', 'As of ' || _gc_day(x.as_of), d.title), 'body', x.words, 'files', case when d.storage_path is not null then jsonb_build_array(jsonb_build_object('title', d.title, 'path', d.storage_path)) end,
               'actions', case when may then jsonb_build_array(_gc_a('drop', 'Take it out', 'remove_facility_plan_part', jsonb_build_object('p_id', x.id), '[]', '{"confirm":"Take this out of the plan?","done":"Taken out.","style":"destructive"}')) end)) order by l.name nulls first, x.as_of desc) from facility_plan_parts x left join records l on l.id = x.location left join documents d on d.id = x.document where x.org_id = current_org() and x.part = n.part), '[]')
             || case n.part when 'condition' then coalesce((select jsonb_agg(_gc_row(jsonb_build_object('id', 'c' || b.location, 'title', b.name, 'value', b.health || ' of 100', 'detail', concat_ws(' · ', _n_words(b.failing, 'inspection failing', 'inspections failing'), _n_words(e.n, 'piece of equipment past its life', 'pieces of equipment past their life')), 'status', 'From Maintenance, today', 'tone', case when b.health < 50 then 'bad' when b.health < 70 then 'warn' else 'ok' end)) order by b.health) from facilities_building_facts() b cross join lateral (select count(*) n from facilities_equipment_past_life(0) q where q.location = b.location) e), '[]')
                  when 'history' then coalesce((select jsonb_agg(_gc_row(jsonb_build_object('id', 'p' || c.id, 'title', c.name, 'detail', 'Finished ' || _gc_day(c.substantial_completion), 'status', 'From Projects')) order by c.substantial_completion desc) from capital_projects c where c.org_id = current_org() and c.phase = 'Complete'), '[]')
                  when 'enrollment' then coalesce((select jsonb_agg(_gc_row(jsonb_build_object('id', 'k' || k.campus, 'title', l.name, 'value', format('%s of %s', coalesce(s.students, 0), k.students), 'detail', format('Holds %s, %s', _sc_int(k.students), k.source), 'status', _sc_pct(100.0 * coalesce(s.students, 0) / k.students, 0) || ' full', 'tone', case when s.students > k.students then 'bad' when s.students > k.students * 0.95 then 'warn' else 'ok' end)) order by 1.0 * coalesce(s.students, 0) / k.students desc) from campus_capacity k join records l on l.id = k.campus left join student_campus_counts() s on s.campus = k.campus where k.org_id = current_org()), '[]')
                    || coalesce((select jsonb_agg(_gc_row(jsonb_build_object('id', 'o' || (t ->> 'fall'), 'title', 'Fall ' || (t ->> 'fall'), 'value', _sc_int((t ->> 'middle')::numeric) || ' students', 'detail', format('Between %s and %s', _sc_int((t ->> 'low')::numeric), _sc_int((t ->> 'high')::numeric)), 'status', 'Expected')) order by t ->> 'fall') from jsonb_array_elements(case when jsonb_typeof(o -> 'totals') = 'array' then o -> 'totals' else '[]' end) t), '[]') else '[]'::jsonb end, n.help)
           order by n.sort) from _fp_part_names() n));
end $$;
select _register_provider('screen', 'capital.facility_plan', 'capital', 'capital_facility_plan_screen(jsonb)', 'projects/Facility plan');

-- ---------------------------------------------------------------- project cash by month
-- What is left of each open project's budget, spread to a month past substantial completion: a slow start, a busy middle and a
-- slow finish. A month typed by hand replaces the spread for that month, and the rest is spread over the others.
create function _project_cash(p_months int default 24) returns table (project text, month date, amount numeric, by_hand boolean) language sql stable security definer set search_path = public as $$
  with m0 as (select date_trunc('month', _gov_today())::date m), p as (select c.id, greatest(0, coalesce(b.a, 0) - coalesce(x.a, 0)) left_, greatest((select m from m0), date_trunc('month', coalesce(c.starts, _gov_today()))::date) s, greatest((select m from m0) + interval '1 month', date_trunc('month', coalesce(c.substantial_completion, _gov_today() + 365)) + interval '1 month')::date e
      from capital_projects c left join lateral (select sum(amount) a from project_budget where org_id = c.org_id and project = c.id) b on true left join lateral (select sum(amount) a from project_actuals where org_id = c.org_id and project = c.id) x on true where c.org_id = current_org() and c.phase <> 'Complete'),
  g as (select p.id, p.left_, d::date m, sin(pi() * (row_number() over (partition by p.id order by d) - 0.5) / count(*) over (partition by p.id)) w from p cross join lateral generate_series(p.s, p.e, interval '1 month') d),
  h as (select g.*, k.amount k from g left join project_cash k on k.org_id = current_org() and k.project = g.id and k.month = g.m),
  t as (select id, sum(coalesce(k, 0)) typed, sum(w) filter (where k is null) ws from h group by id)
  select h.id, h.m, round(coalesce(h.k, greatest(0, h.left_ - t.typed) * h.w::numeric / nullif(t.ws::numeric, 0), 0), 0), h.k is not null from h join t using (id) where h.m < (select m from m0) + make_interval(months => p_months) $$;
create function save_project_cash(p_project text, p_month date, p_amount numeric default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare m date := date_trunc('month', p_month)::date;
begin
  if not capital_staff() then return refuse('capital.cash.save', 'Only Construction staff change what a project expects to spend.', p_project); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district.'); end if;
  if m is null or m < date_trunc('month', _gov_today()) then return jsonb_build_object('allowed', false, 'reason', 'Choose this month or a later one.'); end if;
  if p_amount is null then delete from project_cash where org_id = current_org() and project = p_project and month = m;
  elsif p_amount < 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter zero or more.');
  else insert into project_cash (project, month, amount, saved_by) values (p_project, m, p_amount, current_person_id()) on conflict (org_id, project, month) do update set amount = excluded.amount, saved_by = excluded.saved_by, saved_at = now(); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function capital_project_cash_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := capital_staff(); sold numeric; spent numeric; runs date; tot numeric;
begin
  if not _site_reads() then return null; end if;
  select coalesce(sum(par_amount), 0) into sold from bond_series where org_id = current_org() and sale_date <= _gov_today();
  select coalesce(sum(amount), 0) into spent from project_actuals where org_id = current_org();
  select min(z.month) into runs from (select x.month, sum(sum(x.amount)) over (order by x.month) c from _project_cash(60) x group by x.month) z where z.c > sold - spent;
  select sum(amount) into tot from _project_cash(12);
  return jsonb_build_object('intro', 'What the open projects expect to spend each month, beside the bond money sold so far. Budgets that are not spent yet are spread to a month past completion; type a month to replace its share.', 'note', 'Bonds not sold yet are not counted. This is not in the general fund''s cash flow.',
    'tiles', jsonb_build_array(_gc_tile('Bond money sold', _sc_money(sold)), _gc_tile('Spent so far', _sc_money(spent)), _gc_tile('Expected, next 12 months', _sc_money(tot)), _gc_tile('Money sold so far lasts until', coalesce(to_char(runs, 'FMMonth YYYY'), 'Past every open project'), case when runs < _gov_today() + 270 then 'warn' end)), 'actions', '[]'::jsonb,
    'chart', (select jsonb_build_object('kind', 'bar', 'title', 'Expected each month, every open project', 'unit', 'money', 'x', jsonb_agg(to_char(z.month, 'FMMon YY') order by z.month), 'series', jsonb_build_array(jsonb_build_object('name', 'Expected', 'values', jsonb_agg(z.a order by z.month)))) from (select x.month, sum(x.amount) a from _project_cash(18) x group by x.month) z),
    'sections', (select coalesce(jsonb_agg(_gc_sec(c.name, (select jsonb_agg(_gc_row(jsonb_build_object('id', c.id || x.month, 'title', to_char(x.month, 'FMMonth YYYY'), 'value', _sc_money(x.amount), 'detail', case when x.by_hand then 'Typed by a person' end, 'actions', case when may then jsonb_build_array(_gc_a('set', 'Type this month', 'save_project_cash', jsonb_build_object('p_project', c.id, 'p_month', x.month), jsonb_build_array(_gc_f('p_amount', 'Expected that month', 'number', false, x.amount::text, '{"as":"number","help":"Leave it blank to spread it again."}')), '{"done":"Saved."}')) end)) order by x.month) from _project_cash(12) x where x.project = c.id and x.amount > 0),
          'Nothing is left to spend.', jsonb_build_object('footer', concat_ws(' · ', c.phase, 'Done ' || _gc_day(c.substantial_completion)))) order by c.substantial_completion), '[]') from capital_projects c where c.org_id = current_org() and c.phase <> 'Complete'));
end $$;
select _register_provider('screen', 'capital.project_cash', 'capital', 'capital_project_cash_screen(jsonb)', 'projects/Project cash');

select _hand_functions_to_app();
