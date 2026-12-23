-- 0571: Pay plans (gap review rank 25). A plan for a school year, by steps or by ranges, approved by a second person; people
-- placed on it by the years a second person checked (0570); next year's raise modeled before the Board votes, then turned
-- into one batch of pay rates that goes through the approval and payroll that are already there (0356, approve_pay_rate_file).
insert into authority_rules (org_id, action, role_min, note) select o.id, x.a, x.r, x.n from organizations o cross join (values
  ('people.pay_plan.edit', 'Specialist', 'Write a pay plan, place people on it and model a raise'),
  ('people.pay_plan.approve', 'Director', 'Approve a pay plan after the Board adopts it; never your own'),
  ('people.pay_plan.apply', 'Manager', 'Turn an approved plan into pay rates, which a second person still approves')) x(a, r, n)
 where not exists (select 1 from authority_rules y where y.org_id = o.id and y.action = x.a);

-- The least a district may pay a classroom teacher, full-time librarian, counselor or nurse, by years of service. From the
-- Texas Education Agency's page of minimum salary schedules, read 2026-12-23. The newest one published there is 2025-2026.
-- The same for every Texas district, so it has no district on it. Ten months, 187 days.
create table state_minimum_salaries (school_year text not null check (school_year ~ '^\d{4}-\d{4}$'), years int not null check (years between 0 and 20), ten_months numeric(8,2) not null check (ten_months > 0), source text not null, read_on date not null, primary key (school_year, years));
alter table state_minimum_salaries enable row level security;
create policy state_minimum_salaries_read on state_minimum_salaries for select to authenticated using (true);
grant select on state_minimum_salaries to authenticated, k12_app;
insert into state_minimum_salaries select '2025-2026', o - 1, v, 'Texas Education Agency, State Minimum Salary Schedules', '2026-12-23'
  from unnest(array[33960, 34690, 35410, 36150, 37690, 39230, 40770, 42200, 43550, 44840, 46040, 47180, 48280, 49280, 50250, 51160, 52030, 52840, 53610, 54340, 55030]) with ordinality x(v, o);

create table pay_plans (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) between 1 and 120), school_year text not null check (school_year ~ '^\d{4}-\d{4}$'),
  kind text not null check (kind in ('Steps', 'Ranges')), basis text not null default 'Yearly' check (basis in ('Yearly', 'Daily', 'Hourly')), days int check (days between 1 and 260), state_minimum boolean not null default false,
  raise_percent numeric(6,3) not null default 0 check (raise_percent between -50 and 100), raise_of text not null default 'Middle of the range' check (raise_of in ('Middle of the range', 'Their own pay')),
  status text not null default 'Draft' check (status in ('Draft', 'Waiting', 'Approved', 'Put away')), copied_from uuid references pay_plans(id) on delete set null deferrable, board_date date, board_action text,
  created_by uuid references people(id) deferrable, created_at timestamptz not null default now(), updated_by uuid references people(id) deferrable, approved_by uuid references people(id) deferrable, approved_at timestamptz, editors uuid[] not null default '{}'   -- everyone who wrote on it: none of them approves it
);
select _org_table('pay_plans');
create unique index pay_plans_name on pay_plans (org_id, lower(name), school_year) where status <> 'Put away';
create table pay_plan_lines (
  id uuid primary key default gen_random_uuid(), plan uuid not null references pay_plans(id) on delete cascade deferrable, grade text not null check (length(trim(grade)) between 1 and 60),
  step int check (step between 0 and 60), amount numeric(12,2) check (amount > 0), low numeric(12,2) check (low > 0), middle numeric(12,2), high numeric(12,2), check ((step is not null and amount is not null) or (step is null and low <= middle and middle <= high))
);
select _org_table('pay_plan_lines');
create unique index pay_plan_lines_one on pay_plan_lines (plan, grade, coalesce(step, -1));
create table pay_stipends (
  id uuid primary key default gen_random_uuid(), plan uuid not null references pay_plans(id) on delete cascade deferrable, name text not null check (length(trim(name)) between 1 and 120), amount numeric(10,2) not null check (amount > 0), who text
);
select _org_table('pay_stipends');
create unique index pay_stipends_one on pay_stipends (plan, lower(name));
create table pay_placements (
  id uuid primary key default gen_random_uuid(), plan uuid not null references pay_plans(id) on delete cascade deferrable, person uuid not null references people(id) on delete cascade deferrable, grade text not null, step int, amount numeric(12,2), stipends uuid[] not null default '{}',
  years numeric(4,1), why text, placed_by uuid references people(id) deferrable, placed_at timestamptz not null default now(), unique (plan, person)
);
select _org_table('pay_placements');
create index pay_placements_person on pay_placements (person);
select _legal_hold_guard_on('pay_placements');
create table pay_raises (id uuid primary key, plan uuid not null references pay_plans(id) deferrable, effective date, people int not null, made_by uuid references people(id) deferrable, made_at timestamptz not null default now());
select _org_table('pay_raises');

-- ---------------------------------------------------------------- writing a plan
create function _pay_plan_edit(p_plan uuid, out a jsonb, out pl pay_plans) language plpgsql security definer set search_path = public as $$
begin
  a := authorize('people.pay_plan.edit', 'human_resources');
  if not (a ->> 'allowed')::boolean then return; end if;
  select * into pl from pay_plans where id = p_plan for update;
  if pl.id is null then a := refuse('people.pay_plan.edit', 'No such pay plan.', p_plan::text);
  elsif pl.status <> 'Draft' then a := refuse('people.pay_plan.edit', case pl.status when 'Waiting' then 'This plan is waiting for approval. Take it back to change it.' else 'This plan is ' || lower(pl.status) || '. Copy it to make the next one.' end, pl.name);
  else update pay_plans set editors = array_append(array_remove(editors, current_person_id()), current_person_id()) where id = p_plan; end if;
end $$;
create function save_pay_plan(p_id uuid, p_name text, p_school_year text, p_kind text, p_basis text default 'Yearly', p_days int default null, p_state_minimum boolean default false, p_raise_percent numeric default 0, p_raise_of text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record; a jsonb; id_ uuid;
begin
  if p_id is not null then select * into e from _pay_plan_edit(p_id); a := e.a; else a := authorize('people.pay_plan.edit', 'human_resources'); end if;
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nullif(trim(p_name), '') is null or coalesce(p_school_year, '') !~ '^\d{4}-\d{4}$' or right(p_school_year, 4)::int <> left(p_school_year, 4)::int + 1 then return refuse('people.pay_plan.edit', 'Name the plan and write its school year like 2027-2028.', p_name); end if;
  if p_kind is null or p_kind not in ('Steps', 'Ranges') or coalesce(p_basis, 'Yearly') not in ('Yearly', 'Daily', 'Hourly') then return refuse('people.pay_plan.edit', 'A plan has steps or ranges, and pays by the year, day or hour.', p_name); end if;
  if coalesce(p_state_minimum, false) and coalesce(p_basis, 'Yearly') = 'Yearly' and p_days is null then return refuse('people.pay_plan.edit', 'Say how many days the yearly amounts cover, so they can be compared with the State''s minimum.', p_name); end if;
  if p_id is not null and exists (select 1 from pay_plan_lines l join pay_plans q on q.id = l.plan where q.id = p_id and q.kind <> p_kind) then return refuse('people.pay_plan.edit', 'This plan already has amounts. Start a new one to change its kind.', p_name); end if;
  begin
    if p_id is null then insert into pay_plans (name, school_year, kind, basis, days, state_minimum, raise_percent, raise_of, created_by) values (trim(p_name), p_school_year, p_kind, coalesce(p_basis, 'Yearly'), p_days, coalesce(p_state_minimum, false), coalesce(p_raise_percent, 0), coalesce(p_raise_of, 'Middle of the range'), current_person_id()) returning id into id_;
    else update pay_plans set name = trim(p_name), school_year = p_school_year, kind = p_kind, basis = coalesce(p_basis, 'Yearly'), days = p_days, state_minimum = coalesce(p_state_minimum, false), raise_percent = coalesce(p_raise_percent, 0), raise_of = coalesce(p_raise_of, 'Middle of the range'), updated_by = current_person_id() where id = p_id returning id into id_; end if;
  exception when unique_violation then return refuse('people.pay_plan.edit', 'A plan by that name is already here for that year.', p_name);
    when check_violation or numeric_value_out_of_range then return refuse('people.pay_plan.edit', 'A raise is -50 to 100 percent, and a plan covers 1 to 260 days.', p_name); end;
  return a || jsonb_build_object('id', id_);
end $$;
-- One amount. An empty amount takes the line off.
create function save_pay_plan_line(p_plan uuid, p_grade text, p_step int default null, p_amount numeric default null, p_low numeric default null, p_middle numeric default null, p_high numeric default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record;
begin
  select * into e from _pay_plan_edit(p_plan);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  if nullif(trim(p_grade), '') is null then return refuse('people.pay_plan.edit', 'Name the pay grade the way your positions do.', (e.pl).name); end if;
  if (e.pl).kind = 'Steps' and p_step is null then return refuse('people.pay_plan.edit', 'Say which step.', (e.pl).name); end if;
  if num_nonnulls(p_amount, p_low, p_middle, p_high) = 0 then
    delete from pay_plan_lines where plan = p_plan and grade = trim(p_grade) and step is not distinct from case when (e.pl).kind = 'Steps' then p_step end;
    return e.a;
  end if;
  begin
    insert into pay_plan_lines (plan, grade, step, amount, low, middle, high)
      values (p_plan, trim(p_grade), case when (e.pl).kind = 'Steps' then p_step end, case when (e.pl).kind = 'Steps' then p_amount end, case when (e.pl).kind = 'Ranges' then p_low end, case when (e.pl).kind = 'Ranges' then coalesce(p_middle, round((p_low + p_high) / 2, 2)) end, case when (e.pl).kind = 'Ranges' then p_high end)
      on conflict (plan, grade, coalesce(step, -1)) do update set amount = excluded.amount, low = excluded.low, middle = excluded.middle, high = excluded.high;
  exception when check_violation or not_null_violation then return refuse('people.pay_plan.edit', case (e.pl).kind when 'Steps' then 'A step is 0 to 60 and its amount is more than zero.' else 'A range runs from low through the middle to high.' end, (e.pl).name); end;
  update pay_plans set updated_by = current_person_id() where id = p_plan;
  return e.a;
end $$;
create function save_pay_stipend(p_plan uuid, p_name text, p_amount numeric, p_who text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record;
begin
  select * into e from _pay_plan_edit(p_plan);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  if nullif(trim(p_name), '') is null then return refuse('people.pay_plan.edit', 'Name the stipend.', (e.pl).name); end if;
  if coalesce(p_amount, 0) <= 0 then
    if exists (select 1 from pay_placements x join pay_stipends s on s.id = any (x.stipends) where s.plan = p_plan and lower(s.name) = lower(trim(p_name))) then return refuse('people.pay_plan.edit', 'Someone is placed with that stipend. Take it off them first.', (e.pl).name); end if;
    delete from pay_stipends where plan = p_plan and lower(name) = lower(trim(p_name)); return e.a;
  end if;
  insert into pay_stipends (plan, name, amount, who) values (p_plan, trim(p_name), p_amount, nullif(trim(p_who), '')) on conflict (plan, lower(name)) do update set name = excluded.name, amount = excluded.amount, who = excluded.who;
  return e.a;
end $$;
-- Next year's plan from this one: every amount up by a percent, a flat amount or both, to the whole dollar (the cent by the hour).
create function copy_pay_plan(p_plan uuid, p_school_year text, p_percent numeric default 0, p_flat numeric default 0) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.pay_plan.edit', 'human_resources'); pl pay_plans; r jsonb; id_ uuid; d int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into pl from pay_plans where id = p_plan;
  if pl.id is null then return refuse('people.pay_plan.edit', 'No such pay plan.', p_plan::text); end if;
  if coalesce(p_percent, 0) not between -50 and 100 then return refuse('people.pay_plan.edit', 'A raise is -50 to 100 percent.', pl.name); end if;
  r := save_pay_plan(null, pl.name, p_school_year, pl.kind, pl.basis, pl.days, pl.state_minimum, coalesce(p_percent, 0), pl.raise_of);
  if not (r ->> 'allowed')::boolean then return r; end if;
  id_ := (r ->> 'id')::uuid; d := case pl.basis when 'Yearly' then 0 else 2 end;
  begin
    insert into pay_plan_lines (plan, grade, step, amount, low, middle, high)
      select id_, grade, step, round(amount * (1 + coalesce(p_percent, 0) / 100) + coalesce(p_flat, 0), d), round(low * (1 + coalesce(p_percent, 0) / 100) + coalesce(p_flat, 0), d), round(middle * (1 + coalesce(p_percent, 0) / 100) + coalesce(p_flat, 0), d), round(high * (1 + coalesce(p_percent, 0) / 100) + coalesce(p_flat, 0), d) from pay_plan_lines where plan = p_plan;
  exception when check_violation then raise exception 'That would take an amount to zero or less.'; end;
  insert into pay_stipends (plan, name, amount, who) select id_, name, amount, who from pay_stipends where plan = p_plan;
  update pay_plans set copied_from = p_plan where id = id_;
  return a || jsonb_build_object('id', id_);
end $$;

-- ---------------------------------------------------------------- who is on it, and what it costs
-- Yearly pay for a full year under a plan, before benefits. An hourly amount uses the hours a day on file.
create function _yearly(p_basis text, p_amount numeric, p_fte numeric, p_days int, p_hours numeric) returns numeric language sql immutable set search_path = public as $$
  select round(case p_basis when 'Yearly' then p_amount * p_fte when 'Daily' then p_amount * p_days * p_fte else p_amount * p_hours * p_days end, 2) $$;
create type pay_plan_person as (person uuid, name text, emp text, job text, grade text, step int, stipends uuid[], why text, credited numeric, waiting int, fte numeric, calendar uuid, days int, hours numeric, basis text, amount numeric, extra numeric, new_year numeric, now_basis text, now_year numeric, floor_ numeric, over_ boolean, placed_by uuid, by_hand text);
revoke all on type pay_plan_person from public;
create function _pay_plan_people(p_plan uuid, p_person uuid default null) returns setof pay_plan_person
language sql stable security definer set search_path = public set enable_nestloop = off set jit = off as $$   -- right after everyone is placed the database still thinks the plan is empty
  with pl as (select * from pay_plans where id = p_plan),
  cal as (select w.code, w.id, w.first_day, (select count(*)::int from calendar_workdays d where d.calendar = w.id) n from work_calendars w, pl where w.org_id = pl.org_id and w.school_year = pl.school_year),
  seat as (select distinct on (x.person) x.person, p.title, p.fte, p.calendar_code from position_assignments x join positions p on p.id = x.position where x.org_id = current_org() and x.ends is null and (p_person is null or x.person = p_person) order by x.person, x.starts desc),
  cur as (select distinct on (r.person) r.person, r.pay_type, r.annual_rate, r.hourly_rate, r.hours_per_day, r.contract_days from pay_rates r join work_calendars w on w.id = r.calendar, pl
           where r.org_id = current_org() and r.status = 'Approved' and w.school_year < pl.school_year and (p_person is null or r.person = p_person) order by r.person, w.first_day desc, r.approved_at desc nulls last),
  moved as (select x.person, max(x.ends) ends from position_assignments x where x.org_id = current_org() and x.ends is not null and (p_person is null or x.person = p_person) group by x.person),
  crd as (select * from _service_credit(p_person)),
  mn as (select years, ten_months from state_minimum_salaries where school_year = (select max(m.school_year) from state_minimum_salaries m, pl where m.school_year <= pl.school_year))
  select z.person, pe.full_name, pe.employee_id, s.title, z.grade, z.step, z.stipends, z.why, coalesce(crd.years, 0), coalesce(crd.waiting, 0), coalesce(s.fte, 1), cal.id, coalesce(cal.n, pl.days, cur.contract_days), k.hours, pl.basis, k.amount, k.extra,
    _yearly(pl.basis, k.amount, coalesce(s.fte, 1), coalesce(cal.n, pl.days, cur.contract_days), k.hours) + k.extra, cur.pay_type, case cur.pay_type when 'Salaried' then cur.annual_rate when 'Hourly' then round(cur.hourly_rate * cur.hours_per_day * cur.contract_days, 2) end,
    case when pl.state_minimum then round(mn.ten_months / 187 * coalesce(cal.n, pl.days, cur.contract_days) * coalesce(s.fte, 1), 2) end, pl.kind = 'Ranges' and k.amount > l.high, z.placed_by,
    case when pl.basis = 'Hourly' and k.extra > 0 then 'A stipend on hourly pay' when moved.ends >= cal.first_day then 'Changed jobs this year' end
    from pay_placements z join pl on pl.id = z.plan join people pe on pe.id = z.person join hr_employees h on h.person = z.person and h.status <> 'Terminated' left join seat s on s.person = z.person left join cal on cal.code = s.calendar_code left join cur on cur.person = z.person left join crd on crd.person = z.person left join moved on moved.person = z.person
    left join pay_plan_lines l on l.plan = z.plan and l.grade = z.grade and l.step is not distinct from z.step
    left join mn on mn.years = least(20, greatest(0, coalesce(crd.years, z.step, 0)))::int
    cross join lateral (select case pl.kind when 'Steps' then l.amount else z.amount end amount, coalesce((select sum(t.amount) from pay_stipends t where t.id = any (z.stipends)), 0) extra, coalesce(case cur.pay_type when 'Hourly' then cur.hours_per_day end, 8 * coalesce(s.fte, 1)) hours) k
   where z.plan = p_plan and (p_person is null or z.person = p_person) $$;
-- Everyone in a position whose pay grade is on the plan, who isn't placed yet. Steps: last year's step on the same pay grade, one
-- more when this year is long enough to count (held otherwise, and it says so; with no calendar to tell by, it counts); without one, the years a second person checked.
-- Ranges: their own pay without last year's stipends, with the plan's raise, inside the range. Last year's stipends carry over by name.
create function place_people(p_plan uuid) returns jsonb language plpgsql security definer set search_path = public set enable_nestloop = off set jit = off as $$
declare e record; n int; me uuid := current_person_id(); last_yr text; full_ int := hr_setting_int('hr_service_full_days', 90); half_ int := hr_setting_int('hr_service_half_days', 180);
begin
  select * into e from _pay_plan_edit(p_plan);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  last_yr := (left((e.pl).school_year, 4)::int - 1) || '-' || left((e.pl).school_year, 4);
  with g as (select grade, max(step) top, min(step) bottom, max(low) low, max(middle) middle, max(high) high from pay_plan_lines where plan = p_plan group by grade),
  seat as (select distinct on (x.person) x.person, p.pay_grade, p.fte, p.calendar_code from position_assignments x join positions p on p.id = x.position join hr_employees h on h.person = x.person and h.status <> 'Terminated' where x.org_id = current_org() and x.ends is null order by x.person, x.starts desc),
  crd as (select * from _service_credit()),
  before as (select distinct on (z.person) z.person, z.grade, z.step, z.stipends, q.school_year from pay_placements z join pay_plans q on q.id = z.plan where q.org_id = current_org() and q.school_year < (e.pl).school_year and q.status = 'Approved' order by z.person, q.school_year desc, q.approved_at desc),
  had as (select b.person, sum(t.amount) x from before b cross join lateral unnest(b.stipends) u(id) join pay_stipends t on t.id = u.id group by b.person),
  cur as (select distinct on (r.person) r.person, r.pay_type, r.annual_rate, r.hourly_rate, r.contract_days, r.hours_per_day, w.school_year from pay_rates r join work_calendars w on w.id = r.calendar where r.org_id = current_org() and r.status = 'Approved' and w.school_year < (e.pl).school_year order by r.person, w.first_day desc, r.approved_at desc nulls last),
  done as (select distinct person from service_years where org_id = current_org() and school_year = last_yr and verified_at is not null),
  -- Does this year count? The checked year when there is one, and otherwise every place they work in it, through its last day
  this_ as (select s.person, coalesce(_service_year_counts(last_yr, w.pct, w.n, full_, half_), false) and d.person is null as more, case when d.person is not null then exists (select 1 from service_years y where y.person = s.person and y.school_year = last_yr and y.verified_at is not null and case y.decision when 'Count' then true when 'Do not count' then false else y.kind <> 'Work experience' and _service_year_counts(last_yr, y.percent_day, y.days, full_, half_) end)
        else coalesce(_service_year_counts(last_yr, w.pct, w.n, full_, half_), nc.code is null) end as counts, d.person is null and w.person is null and nc.code is null as guess from seat s left join (select distinct code from work_calendars where org_id = current_org() and school_year = last_yr) nc on nc.code = s.calendar_code left join _year_worked(last_yr) w on w.person = s.person left join done d on d.person = s.person),
  want as (select s.person, s.pay_grade grade, crd.years, k.kept, t.counts, t.guess, case (e.pl).kind when 'Steps' then greatest(g.bottom, least(g.top, coalesce(case when k.kept then case when b.school_year = last_yr then b.step + t.counts::int else greatest(b.step, k.mine) end end, k.mine))) end step,
      case (e.pl).kind when 'Ranges' then least(g.high, greatest(g.low, round(o.own + (case (e.pl).raise_of when 'Their own pay' then o.own else g.middle end) * (e.pl).raise_percent / 100, 2))) end amount,
      coalesce((select array_agg(n2.id) from pay_stipends n1 join pay_stipends n2 on n2.plan = p_plan and lower(n2.name) = lower(n1.name) where n1.id = any (b.stipends)), '{}') stip
    from seat s join g on g.grade = s.pay_grade join this_ t on t.person = s.person left join crd on crd.person = s.person left join before b on b.person = s.person left join had on had.person = s.person left join cur on cur.person = s.person
    cross join lateral (select b.grade = s.pay_grade and b.step is not null kept, floor(coalesce(crd.years, 0))::int + t.more::int mine) k
    cross join lateral (select case when b.school_year = cur.school_year then greatest(cur.annual_rate - coalesce(had.x, 0), 0) else cur.annual_rate end pay) y   -- the yearly rate on file has last year's stipends in it
    cross join lateral (select case (e.pl).basis when 'Yearly' then case cur.pay_type when 'Salaried' then y.pay / nullif(s.fte, 0) end when 'Daily' then case cur.pay_type when 'Salaried' then y.pay / nullif(s.fte * cur.contract_days, 0) else cur.hourly_rate * cur.hours_per_day / nullif(s.fte, 0) end
        else case cur.pay_type when 'Hourly' then cur.hourly_rate else y.pay / nullif(cur.contract_days * 8 * s.fte, 0) end end own) o)
  insert into pay_placements (plan, person, grade, step, amount, stipends, years, why, placed_by)
    select p_plan, w.person, w.grade, w.step, case (e.pl).kind when 'Ranges' then coalesce(w.amount, (select low from g where g.grade = w.grade)) end, w.stip, w.years, case when w.kept and (e.pl).kind = 'Steps' then case when not w.counts then 'Same step: this year isn''t long enough to count' when w.guess then 'One step more: no work calendar for this year, so it is taken as a full one' end end, me from want w
     where (e.pl).kind = 'Ranges' or exists (select 1 from pay_plan_lines l where l.plan = p_plan and l.grade = w.grade and l.step = w.step)
    on conflict (plan, person) do nothing;
  get diagnostics n = row_count;
  if n = 0 then return refuse('people.pay_plan.edit', 'Nobody new to place. A person is placed when their position''s pay grade is on this plan.', (e.pl).name); end if;
  return e.a || jsonb_build_object('placed', n, 'say', _n_words(n, 'person', 'people') || ' placed.');
end $$;
create function place_person(p_plan uuid, p_person uuid, p_grade text default null, p_step int default null, p_amount numeric default null, p_stipends uuid[] default null, p_why text default null, p_remove boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record; g text := nullif(trim(p_grade), ''); l record; yrs numeric := _years_credited(p_person); old pay_placements;
begin
  select * into e from _pay_plan_edit(p_plan);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  if p_person = current_person_id() then return refuse('people.pay_plan.edit', 'Someone else places you.', (e.pl).name); end if;
  if p_remove then delete from pay_placements where plan = p_plan and person = p_person; return e.a; end if;
  select * into old from pay_placements where plan = p_plan and person = p_person;
  if not exists (select 1 from hr_employees where person = p_person and status <> 'Terminated') then return refuse('people.pay_plan.edit', 'Only a current employee is placed.', (e.pl).name); end if;
  g := coalesce(g, old.grade, (select p.pay_grade from position_assignments x join positions p on p.id = x.position where x.person = p_person and x.ends is null order by x.starts desc limit 1));
  select max(step) top, max(low) low, max(high) high, bool_or(step = p_step) ok, count(*) n into l from pay_plan_lines where plan = p_plan and grade = g;
  if l.n = 0 then return refuse('people.pay_plan.edit', format('Pay grade %s isn''t on this plan.', coalesce(g, 'for their position')), (e.pl).name); end if;
  if (e.pl).kind = 'Steps' and not coalesce(l.ok, false) then return refuse('people.pay_plan.edit', 'That step isn''t on the plan for this pay grade.', (e.pl).name); end if;
  if (e.pl).kind = 'Ranges' and (p_amount is null or p_amount < l.low) then return refuse('people.pay_plan.edit', format('Pay in this range starts at %s.', to_char(l.low, 'FM$999,999,990.00')), (e.pl).name); end if;
  if ((e.pl).kind = 'Steps' and p_step > yrs + 1 or (e.pl).kind = 'Ranges' and p_amount > l.high) and nullif(trim(p_why), '') is null then return refuse('people.pay_plan.edit', case (e.pl).kind when 'Steps' then format('Their record has %s years a second person checked. Say why this step is right.', trim_scale(yrs)) else 'That is above the range. Say why.' end, (e.pl).name); end if;
  if exists (select 1 from unnest(p_stipends) x where not exists (select 1 from pay_stipends s where s.id = x and s.plan = p_plan)) then return refuse('people.pay_plan.edit', 'One of those stipends isn''t on this plan.', (e.pl).name); end if;
  insert into pay_placements (plan, person, grade, step, amount, stipends, years, why, placed_by) values (p_plan, p_person, g, case when (e.pl).kind = 'Steps' then p_step end, case when (e.pl).kind = 'Ranges' then p_amount end, coalesce(p_stipends, '{}'), yrs, nullif(trim(p_why), ''), current_person_id())
    on conflict (plan, person) do update set grade = excluded.grade, step = excluded.step, amount = excluded.amount, stipends = excluded.stipends, years = excluded.years, why = excluded.why, placed_by = excluded.placed_by, placed_at = now();
  return e.a;
end $$;

-- ---------------------------------------------------------------- approval, then pay rates
create function submit_pay_plan(p_plan uuid, p_back boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.pay_plan.edit', 'human_resources'); pl pay_plans;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into pl from pay_plans where id = p_plan for update;
  if pl.id is null or pl.status <> (case when p_back then 'Waiting' else 'Draft' end) then return refuse('people.pay_plan.edit', case when p_back then 'Only a plan that is waiting can be taken back.' else 'Only a draft goes for approval.' end, pl.name); end if;
  if not p_back and not exists (select 1 from pay_plan_lines where plan = p_plan) then return refuse('people.pay_plan.edit', 'This plan has no amounts yet.', pl.name); end if;
  update pay_plans set status = case when p_back then 'Draft' else 'Waiting' end, editors = case when p_back then editors else array_append(array_remove(editors, current_person_id()), current_person_id()) end, updated_by = current_person_id() where id = p_plan;
  return a;
end $$;
create function approve_pay_plan(p_plan uuid, p_board_date date, p_board_action text) returns jsonb language plpgsql security definer set search_path = public as $$
declare pl pay_plans; a jsonb;
begin
  select * into pl from pay_plans where id = p_plan for update;
  if pl.id is null or pl.status <> 'Waiting' then return jsonb_build_object('allowed', false, 'reason', 'Only a plan waiting for approval can be approved.'); end if;
  a := authorize('people.pay_plan.approve', 'human_resources', null, pl.editors || pl.created_by);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_board_date is null or p_board_date > _gov_today() or nullif(trim(p_board_action), '') is null then return refuse('people.pay_plan.approve', 'Enter the day the Board adopted it, today or earlier, and the agenda item.', pl.name); end if;
  update pay_plans set status = 'Approved', board_date = p_board_date, board_action = trim(p_board_action), approved_by = current_person_id(), approved_at = now() where id = p_plan;
  perform _publish('people.pay_plan.approved', jsonb_build_object('plan', p_plan, 'name', pl.name, 'school_year', pl.school_year), null);
  return a;
end $$;
create function put_away_pay_plan(p_plan uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.pay_plan.apply', 'human_resources');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if exists (select 1 from pay_raises r join pay_rates p on p.file = r.id and p.status = 'Pending' where r.plan = p_plan) then return refuse('people.pay_plan.apply', 'Pay rates from this plan are still waiting for approval.', p_plan::text); end if;
  update pay_plans set status = 'Put away' where id = p_plan and status <> 'Put away';
  if not found then return refuse('people.pay_plan.apply', 'No such pay plan.', p_plan::text); end if;
  return a;
end $$;
-- One pending rate for each person on the plan, in one batch, with the same arithmetic as _hr_pay_math: someone who starts after the
-- first day is paid for the days that are left. Nobody's pay goes down here, and nobody makes their own.
create function apply_pay_plan(p_plan uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.pay_plan.apply', 'human_resources'); pl pay_plans; me uuid := current_person_id(); n int; f uuid := gen_random_uuid(); left_ int; total int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into pl from pay_plans where id = p_plan for update;
  if pl.id is null or pl.status <> 'Approved' then return refuse('people.pay_plan.apply', 'Approve the plan first.', pl.name); end if;
  if not exists (select 1 from work_calendars where org_id = current_org() and school_year = pl.school_year) then return refuse('people.pay_plan.apply', 'Add the work calendars for ' || pl.school_year || ' first. Pay rates are figured from their days and pay dates.', pl.name); end if;
  select count(*) into total from _pay_plan_people(p_plan);
  with c as (select w.id, w.first_day, (select count(*)::int from calendar_workdays d where d.calendar = w.id) nd from work_calendars w where w.org_id = current_org() and w.school_year = pl.school_year),
  q as (select x.*, c.nd, s.position pos, greatest(c.first_day, s.starts) eff, case when pl.basis <> 'Hourly' then x.new_year end annual, case when pl.basis = 'Hourly' then round(x.amount, 2) end hourly
      from _pay_plan_people(p_plan) x join c on c.id = x.calendar join (select distinct on (z.person) z.person, z.position, z.starts from position_assignments z where z.org_id = current_org() and z.ends is null order by z.person, z.starts desc) s on s.person = x.person
     where c.nd > 0 and x.amount is not null and x.by_hand is null and x.person <> me and (x.now_year is null or x.new_year >= x.now_year)
        and not exists (select 1 from pay_rates r where r.person = x.person and r.calendar = x.calendar and r.status in ('Pending', 'Approved'))),
  span as (select z.calendar, z.eff, (select count(*)::int from calendar_workdays d where d.calendar = z.calendar and d.day >= z.eff) paid, k.n k, k.f fc from (select distinct calendar, eff from q) z cross join lateral (select count(*)::int n, min(pay_date) f from pay_dates d where d.calendar = z.calendar and d.pay_date >= z.eff) k),
  r as (select q.*, span.paid, span.k, span.fc, case when hourly is null then round(annual / nd, 2) else hourly * hours end dr from q join span on span.calendar = q.calendar and span.eff = q.eff where span.k > 0 and span.paid > 0),
  m as (select r.*, case when hourly is null and paid = nd then annual else round(dr * paid, 2) end amt from r)
  insert into pay_rates (person, position, calendar, pay_type, annual_rate, hourly_rate, hours_per_day, effective, basis, contract_days, days_paid, daily_rate, contract_amount, checks, check_amount, last_check, first_check, entered_by, file)
    select person, pos, calendar, case when hourly is null then 'Salaried' else 'Hourly' end, annual, hourly, hours, eff,
      concat_ws(', ', pl.name || ' ' || pl.school_year, grade, case when pl.kind = 'Steps' then 'step ' || step end, case when extra > 0 then 'with ' || (select string_agg(s.name, ' and ' order by s.name) from pay_stipends s where s.id = any (stipends)) end),
      nd, paid, round(dr, 4), amt, k, round(amt / k, 2), amt - round(amt / k, 2) * (k - 1), fc, me, f from m;
  get diagnostics n = row_count; left_ := total - n;
  if n = 0 then return refuse('people.pay_plan.apply', 'Nobody to pay from this plan. Each person needs a place on it, a work calendar for the year with pay dates, and pay that isn''t lower than now. Anyone marked to pay by hand is left out.', pl.name); end if;
  insert into pay_raises (id, plan, effective, people, made_by) values (f, p_plan, (select min(effective) from pay_rates where file = f), n, me);
  return a || jsonb_build_object('file', f, 'made', n, 'left_out', left_, 'say', format('%s made. A second person approves them under Pay rates.', _n_words(n, 'pay rate', 'pay rates')) || case when left_ > 0 then format(' %s left out; the plan says why.', _n_words(left_, 'person was', 'people were')) else '' end);
end $$;
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'pay plans: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
select pg_temp.swap('pay_rate_files()', 'b.filename, p.full_name by_', 'coalesce(b.filename, pl.name || '' '' || pl.school_year) as filename, p.full_name by_');
select pg_temp.swap('pay_rate_files()', 'left join people p on p.id = r.entered_by', 'left join pay_raises w on w.id = r.file left join pay_plans pl on pl.id = w.plan left join people p on p.id = r.entered_by');
select pg_temp.swap('pay_rate_files()', 'group by r.file, b.filename,', 'group by r.file, b.filename, pl.name, pl.school_year,');

-- ---------------------------------------------------------------- the screen
create function _pay_amount(p_basis text, n numeric) returns text language sql immutable set search_path = public as $$ select case when p_basis = 'Yearly' then to_char(n, 'FM$999,999,990') when n is not null then to_char(n, 'FM$999,999,990.00') || case p_basis when 'Daily' then ' a day' else ' an hour' end end $$;
create function _next_year() returns text language sql stable security definer set search_path = public as $$
  select coalesce((select (left(school_year, 4)::int + 1) || '-' || (right(school_year, 4)::int + 1) from work_calendars where org_id = current_org() and _gov_today() between first_day and last_day order by first_day desc limit 1), extract(year from _gov_today())::int || '-' || (extract(year from _gov_today())::int + 1)) $$;
create function _plan_fields(pl pay_plans) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(_gc_f('p_name', 'Name', 'text', true, pl.name, '{"help":"Like Teachers, or Operations staff."}'), _gc_f('p_school_year', 'School year', 'text', true, coalesce(pl.school_year, _next_year())), _gc_f('p_kind', 'It has', 'choice', true, pl.kind, '{"options":[{"value":"Steps","label":"Steps, by years"},{"value":"Ranges","label":"A low, middle and high"}]}'),
    _gc_f('p_basis', 'Amounts are', 'choice', true, coalesce(pl.basis, 'Yearly'), '{"options":[{"value":"Yearly","label":"By the year"},{"value":"Daily","label":"By the day"},{"value":"Hourly","label":"By the hour"}]}'), _gc_f('p_days', 'Days the yearly amounts cover', 'number', false, pl.days::text, '{"as":"int"}'),
    _gc_f('p_state_minimum', 'Compare with the State''s minimum?', 'yesno', false, case when pl.state_minimum then 'Yes' else 'No' end, '{"as":"bool","help":"Yes for teachers, librarians, counselors and nurses."}'), _gc_f('p_raise_percent', 'Raise, percent', 'number', false, trim_scale(coalesce(pl.raise_percent, 0))::text, '{"as":"number","help":"For ranges: what each person gets when they are placed."}'),
    _gc_f('p_raise_of', 'The percent is of', 'choice', false, coalesce(pl.raise_of, 'Middle of the range'), jsonb_build_object('options', _gc_words(array['Middle of the range', 'Their own pay'])))) $$;
create function _place_fields(pl pay_plans, p_grade text, p_step int, p_amount numeric, p_stipends uuid[], p_why text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(_gc_f('p_grade', 'Pay grade', 'choice', true, p_grade, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', g, 'label', g) order by g) from (select distinct grade g from pay_plan_lines where plan = pl.id) x))),
      case pl.kind when 'Steps' then _gc_f('p_step', 'Step', 'number', true, p_step::text, '{"as":"int"}') else _gc_f('p_amount', 'Pay', 'number', true, trim_scale(p_amount)::text, '{"as":"number"}') end)
    || coalesce((select jsonb_agg(_gc_f('s_' || row_number, name || ', ' || to_char(amount, 'FM$999,990'), 'yesno', false, case when id = any (p_stipends) then 'Yes' else 'No' end, jsonb_build_object('arg', 'p_stipends', 'as', 'flag', 'item', id)) order by name) from (select s.*, row_number() over (order by name) from pay_stipends s where plan = pl.id limit 20) s), '[]')
    || jsonb_build_array(_gc_f('p_why', 'Why, if it isn''t what their years say', 'text', false, p_why)) $$;
create function people_pay_plans_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare pl pay_plans; ed boolean := _hr_at_least(2); ap boolean := _hr_at_least(3); me uuid := current_person_id(); q text := lower(trim(coalesce(p_args ->> 'q', ''))); t record; secs jsonb; my text; ppl pay_plan_person[]; draft boolean; none_ pay_plans; acts jsonb := '[]'; pend int; web boolean := coalesce((p_args ->> 'web')::boolean, false);
begin
  if not _hr_sees() then return null; end if;
  if p_args ->> 'ref' is not null then select * into pl from pay_plans where id::text = p_args ->> 'ref' and org_id = current_org(); if pl.id is null then return null; end if;
  else select * into pl from pay_plans where org_id = current_org() and status <> 'Put away' order by status = 'Approved', school_year desc, name limit 1; end if;
  if ed then acts := jsonb_build_array(_gc_a('new', 'Start a plan', 'save_pay_plan', '{"p_id":null}', _plan_fields(none_), '{"done":"Started. Add its amounts, or load them from a file."}')); end if;
  if pl.id is null then return jsonb_build_object('intro', 'What each job pays, for each school year.', 'actions', acts, 'empty', 'No pay plan yet. Start one, or load one from a file under Import.', 'sections', '[]'::jsonb); end if;
  draft := pl.status = 'Draft' and ed;
  select coalesce(array_agg(x), '{}') into ppl from _pay_plan_people(pl.id) x;   -- once: it is everyone on the plan
  select count(*) n, coalesce(sum(new_year), 0) cost, coalesce(sum(now_year) filter (where new_year is not null), 0) was, count(*) filter (where now_year is not null and new_year is not null) known, coalesce(sum(new_year) filter (where now_year is not null), 0) same,
    count(*) filter (where new_year < now_year) less, count(*) filter (where new_year < floor_) under, count(*) filter (where calendar is null) nocal, count(*) filter (where over_) over_, count(*) filter (where waiting > 0) wait into t from unnest(ppl);
  my := (select max(school_year) from state_minimum_salaries where school_year <= pl.school_year);
  select count(*) into pend from pay_raises r join pay_rates p on p.file = r.id and p.status = 'Pending' where r.plan = pl.id;
  acts := case when draft then jsonb_build_array(_gc_a('edit', 'Change the plan', 'save_pay_plan', jsonb_build_object('p_id', pl.id), _plan_fields(pl), '{"done":"Saved."}'),
      _gc_a('line', case pl.kind when 'Steps' then 'Add or change a step' else 'Add or change a range' end, 'save_pay_plan_line', jsonb_build_object('p_plan', pl.id), jsonb_build_array(_gc_f('p_grade', 'Pay grade', 'text', true, null, '{"help":"Written the way your positions have it."}'))
        || case pl.kind when 'Steps' then jsonb_build_array(_gc_f('p_step', 'Step', 'number', true, null, '{"as":"int"}'), _gc_f('p_amount', 'Amount', 'number', false, null, '{"as":"number","help":"Leave it empty to take the step off."}')) else jsonb_build_array(_gc_f('p_low', 'Low', 'number', false, null, '{"as":"number","help":"Leave all three empty to take the range off."}'), _gc_f('p_middle', 'Middle', 'number', false, null, '{"as":"number"}'), _gc_f('p_high', 'High', 'number', false, null, '{"as":"number"}')) end, '{"done":"Saved."}'),
      _gc_a('stipend', 'Add or change a stipend', 'save_pay_stipend', jsonb_build_object('p_plan', pl.id), jsonb_build_array(_gc_f('p_name', 'Name', 'text', true), _gc_f('p_amount', 'Amount a year', 'number', false, null, '{"as":"number","help":"Leave it empty to take the stipend off."}'), _gc_f('p_who', 'Who gets it')), '{"done":"Saved."}'),
      _gc_a('place', 'Place everyone', 'place_people', jsonb_build_object('p_plan', pl.id), '[]', '{"done":"{say}","style":"primary"}'), _gc_a('submit', 'Send for approval', 'submit_pay_plan', jsonb_build_object('p_plan', pl.id), '[]', '{"confirm":"Send this plan for approval? It can''t change while it waits.","done":"Sent."}')) else '[]'::jsonb end
    || case when pl.status = 'Waiting' and ed then jsonb_build_array(_gc_a('back', 'Take it back', 'submit_pay_plan', jsonb_build_object('p_plan', pl.id, 'p_back', true), '[]', '{"done":"It is a draft again."}')) else '[]'::jsonb end
    || case when pl.status = 'Waiting' and check_authority(me, 'people.pay_plan.approve', 'human_resources', null, pl.editors || pl.created_by) is null then jsonb_build_array(_gc_a('approve', 'Approve it', 'approve_pay_plan', jsonb_build_object('p_plan', pl.id), jsonb_build_array(_gc_f('p_board_date', 'Day the Board adopted it', 'date', true), _gc_f('p_board_action', 'Agenda item', 'text', true)), '{"style":"primary","done":"Approved."}')) else '[]'::jsonb end
    || case when pl.status = 'Approved' and ap and web then jsonb_build_array(_gc_a('apply', 'Make the pay rates', 'apply_pay_plan', jsonb_build_object('p_plan', pl.id), '[]', jsonb_build_object('confirm', format('Make a pay rate for each person on this plan who doesn''t have one for %s? A second person approves them before Payroll uses them.', pl.school_year), 'done', '{say}', 'style', 'primary'))) else '[]'::jsonb end
    || case when ed then jsonb_build_array(_gc_a('copy', 'Copy it to a new year', 'copy_pay_plan', jsonb_build_object('p_plan', pl.id), jsonb_build_array(_gc_f('p_school_year', 'School year', 'text', true, (left(pl.school_year, 4)::int + 1) || '-' || (right(pl.school_year, 4)::int + 1)), _gc_f('p_percent', 'Raise every amount, percent', 'number', false, '0', '{"as":"number"}'), _gc_f('p_flat', 'And add', 'number', false, '0', '{"as":"number"}')), '{"done":"Copied as a draft."}')) else '[]'::jsonb end
    || case when ap then jsonb_build_array(_gc_a('away', 'Put it away', 'put_away_pay_plan', jsonb_build_object('p_plan', pl.id), '[]', '{"confirm":"Take this plan off the list? Pay rates made from it stay.","style":"destructive","done":"Put away."}')) else '[]'::jsonb end || acts;
  secs := jsonb_build_array(_gc_sec(case when q <> '' then 'People who match' else 'People to look at' end, (select jsonb_agg(_gc_row(jsonb_build_object('id', x.person, 'title', x.name, 'value', to_char(x.new_year, 'FM$999,999,990'), 'detail', concat_ws(' · ', x.job, x.grade || coalesce(', step ' || x.step, ''), case when x.now_year is not null then 'now ' || to_char(x.now_year, 'FM$999,999,990') end),
          'status', case when x.amount is null then 'Not on the plan' when x.new_year < x.now_year then 'Less than now' when x.new_year < x.floor_ then 'Under the State''s minimum' when x.over_ then 'Above the range' when x.by_hand is not null then 'Enter their pay by hand' when x.waiting > 0 then 'Years not checked' when x.calendar is null then 'No calendar yet' end, 'tone', case when x.amount is null or x.new_year < x.now_year or x.new_year < x.floor_ then 'bad' else 'warn' end,
          'facts', jsonb_build_array(jsonb_build_array('Years on their record', trim_scale(x.credited)::text), jsonb_build_array('Plan amount', _pay_amount(pl.basis, x.amount)), jsonb_build_array('Stipends', case when x.extra > 0 then to_char(x.extra, 'FM$999,990') end), jsonb_build_array('Share of a full job', trim_scale(x.fte)::text), jsonb_build_array('State''s minimum', to_char(x.floor_, 'FM$999,999,990')), jsonb_build_array('By hand because', x.by_hand), jsonb_build_array('Why', x.why)),
          'actions', case when draft and x.person <> me then jsonb_build_array(_gc_a('move', 'Change their place', 'place_person', jsonb_build_object('p_plan', pl.id, 'p_person', x.person, 'p_stipends', '[]'::jsonb), _place_fields(pl, x.grade, x.step, case when pl.kind = 'Ranges' then x.amount end, x.stipends, x.why), '{"done":"Saved."}'), _gc_a('off', 'Take them off the plan', 'place_person', jsonb_build_object('p_plan', pl.id, 'p_person', x.person, 'p_remove', true), '[]', '{"style":"destructive","done":"Taken off."}')) end)) order by x.name)
        from (select * from unnest(ppl) y where case when q <> '' then lower(y.name) like '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%' or lower(y.emp) = q else y.amount is null or y.new_year < y.now_year or y.new_year < y.floor_ or y.over_ or y.waiting > 0 or y.by_hand is not null end order by y.name limit 100) x),
      case when q <> '' then 'Nobody on this plan matches.' when t.n = 0 then 'Nobody is placed yet.' else 'Nobody needs a second look.' end, jsonb_build_object('footer', case when t.n > 0 then 'Pay is for a full year, before benefits.' || case when t.nocal > 0 then ' Until ' || pl.school_year || ' has its work calendars, this year''s days are used.' else '' end end)),
    _gc_sec('What it costs, by pay grade', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.grade, 'title', x.grade, 'value', _sc_money(x.c), 'detail', concat_ws(' · ', _n_words(x.n, 'person', 'people'), case when x.w > 0 then 'now ' || _sc_money(x.w) end))) order by x.grade) from (select grade, count(*) n, sum(new_year) c, sum(now_year) w from unnest(ppl) group by grade) x), 'Nobody is placed yet.'),
    _gc_sec('Amounts', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.grade, 'title', x.grade, 'value', case when pl.kind = 'Steps' then _pay_amount(pl.basis, x.a) || ' to ' || _pay_amount(pl.basis, x.b) else _pay_amount(pl.basis, x.a) || ' to ' || _pay_amount(pl.basis, x.b) end, 'detail', case when pl.kind = 'Steps' then _n_words(x.n, 'step', 'steps') else 'Middle ' || _pay_amount(pl.basis, x.m) end, 'lines', x.l)) order by x.grade)
        from (select l.grade, min(coalesce(l.amount, l.low)) a, max(coalesce(l.amount, l.high)) b, max(l.middle) m, count(*) n, case when pl.kind = 'Steps' then jsonb_agg(jsonb_strip_nulls(jsonb_build_object('title', 'Step ' || l.step, 'value', _pay_amount(pl.basis, l.amount), 'detail', case when mn.ten_months is not null and case pl.basis when 'Yearly' then l.amount / pl.days when 'Daily' then l.amount end * 187 < mn.ten_months then 'Under the State''s minimum' end)) order by l.step) end l
                from pay_plan_lines l left join state_minimum_salaries mn on pl.state_minimum and mn.school_year = my and mn.years = least(l.step, 20) where l.plan = pl.id group by l.grade) x), 'No amounts yet.', jsonb_build_object('footer', case when pl.state_minimum then format('Compared with the State''s minimum for %s, the newest published when this was checked in December 2026.', my) end)),
    _gc_sec('Stipends', (select jsonb_agg(_gc_row(jsonb_build_object('id', s.id, 'title', s.name, 'value', to_char(s.amount, 'FM$999,990'), 'detail', concat_ws(' · ', s.who, _n_words((select count(*) from pay_placements z where z.plan = pl.id and s.id = any (z.stipends)), 'person', 'people')))) order by s.name) from pay_stipends s where s.plan = pl.id), 'No stipends.', '{"footer":"A stipend is paid with the yearly amount, over the same paychecks."}'),
    _gc_sec('Pay rates made', (select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', _n_words(r.people, 'person', 'people'), 'detail', concat_ws(' · ', _gc_when(r.made_at), _time_name(r.made_by)), 'status', case when z.w > 0 then z.w || ' waiting' else 'Approved' end, 'tone', case when z.w > 0 then 'warn' else 'ok' end)) order by r.made_at desc) from pay_raises r cross join lateral (select count(*) w from pay_rates p where p.file = r.id and p.status = 'Pending') z where r.plan = pl.id), 'None yet.', '{"footer":"A second person approves these on Pay rates."}'));
  return jsonb_build_object('intro', 'What each job pays, for each school year. Model a raise here before the Board votes on it.', 'private', true, 'pick', jsonb_build_object('label', 'Plan', 'ref', pl.id, 'options', (select jsonb_agg(jsonb_build_object('value', id, 'label', format('%s, %s (%s)', name, school_year, lower(status))) order by school_year desc, name) from pay_plans where org_id = current_org() and (status <> 'Put away' or id = pl.id))),
    'search', case when t.n > 0 then jsonb_build_object('prompt', 'Find someone on this plan', 'q', p_args ->> 'q') end, 'note', case when pl.status = 'Approved' then format('Adopted by the Board %s, %s.', _gc_day(pl.board_date), pl.board_action) || case when ap and not web then ' Pay rates are made from it on the K12 Stack website.' else '' end when pl.status = 'Waiting' then 'Waiting for a Director who didn''t write it.' end,
    'tiles', jsonb_build_array(_gc_tile('People on it', _sc_int(t.n), null, case when t.nocal > 0 then t.nocal || ' with no work calendar yet' end), _gc_tile('A year under this plan', case when t.nocal = t.n and t.cost = 0 then 'Not known' else _sc_money(t.cost) end), _gc_tile('Compared with now', case when t.known > 0 then case when t.same > t.was then '+' else '' end || _sc_money(t.same - t.was) else 'Not known' end, null, case when t.was > 0 then _sc_pct(100 * (t.same - t.was) / t.was) end),
      _gc_tile('To look at', _sc_int(t.less + t.under + t.over_), case when t.less + t.under > 0 then 'bad' when t.over_ > 0 then 'warn' end, nullif(concat_ws(', ', case when t.less > 0 then t.less || ' paid less than now' end, case when t.under > 0 then t.under || ' under the State''s minimum' end), ''))),
    'actions', acts, 'sections', secs);
end $$;

create function people_pay_plan_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare p uuid; r jsonb; k text := case when _cell(p_args, 'step') is not null then 'Steps' else 'Ranges' end;
begin
  select id into p from pay_plans where org_id = current_org() and lower(name) = lower(_cell(p_args, 'plan')) and school_year = _cell(p_args, 'school_year') and status <> 'Put away';
  if p is null then
    r := save_pay_plan(null, _cell(p_args, 'plan'), _cell(p_args, 'school_year'), k, coalesce(_cell(p_args, 'basis'), 'Yearly'), _cell(p_args, 'days')::int);
    if not (r ->> 'allowed')::boolean then return r; end if; p := (r ->> 'id')::uuid;
  end if;
  r := save_pay_plan_line(p, _cell(p_args, 'grade'), _cell(p_args, 'step')::int, _cell(p_args, 'amount')::numeric, _cell(p_args, 'low')::numeric, _cell(p_args, 'middle')::numeric, _cell(p_args, 'high')::numeric);
  return case when (r ->> 'allowed')::boolean then r || jsonb_build_object('said', concat_ws(', ', _cell(p_args, 'plan'), _cell(p_args, 'grade'), 'step ' || _cell(p_args, 'step'))) else r end;
end $$;
select _register_provider('screen', 'people.pay_plans', 'people', 'people_pay_plans_screen(jsonb)', 'hr/Pay plans');
select _register_provider('import_row', 'people.pay_plan_lines', 'people', 'people_pay_plan_row(jsonb)', 'pay_plan_lines');
revoke all on function _pay_plan_edit(uuid), _yearly(text, numeric, numeric, int, numeric), _pay_plan_people(uuid, uuid), _pay_amount(text, numeric), _next_year(), _plan_fields(pay_plans), _place_fields(pay_plans, text, int, numeric, uuid[], text), people_pay_plans_screen(jsonb), people_pay_plan_row(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
