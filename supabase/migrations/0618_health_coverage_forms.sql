-- 0618: Form 1095-C (docs/work-orders/2026-12-24-wages-raises-benefits.md). Month by month, what each person was offered, their share of the
-- lowest price, and why the district owes no payment for them, worked out from the benefit plans (0617) and hire dates. Human Resources looks at
-- the ones that don't add up, corrects a month by hand where it must, and finishes the year. Each person can print theirs.
-- Read in the IRS's 2026 instructions for Forms 1094-C and 1095-C on Dec 24, 2026: the codes on lines 14 and 16, when line 15 is filled in, a partial
-- first month (1H with 2D), a partial last month (1H with 2B), a month not employed (1H with 2A), enrolled all month (2C ahead of the rest), the plan
-- start month, and the 120 and 150 hours the weekly rule gives months of four and five weeks. The share of income is from the revenue procedures
-- named beside each figure. The federal poverty line, TRS-ActiveCare and which safe harbor to use are the district's, with its counsel.
create table affordable_shares (from_year int primary key, percent numeric(5,2) not null, source_ref text not null);
comment on table affordable_shares is 'The share of income the lowest-priced plan may cost and still count as affordable, for each plan year (0618). Loaded only by migration.';
alter table affordable_shares enable row level security;
create policy everyone_reads on affordable_shares for select to authenticated using (true);
grant select on affordable_shares to authenticated, k12_app;
insert into affordable_shares values (2025, 9.02, 'Rev. Proc. 2024-35'), (2026, 9.96, 'Rev. Proc. 2025-25'), (2027, 10.22, 'Rev. Proc. 2026-26');
create table health_form_years (
  id bigserial primary key, year int not null check (year between 2020 and 2200), harbor text not null default 'None' check (harbor in ('None', 'Poverty line', 'Rate of pay')), poverty_line numeric(10,2) check (poverty_line > 0), saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now(), finished_by uuid references people(id) deferrable, finished_at timestamptz);
comment on table health_form_years is 'How a district shows its plans were affordable in a year, and when its 1095-C figures were finished (0618).';
select _org_table('health_form_years');
create unique index health_form_years_one on health_form_years (org_id, year);
create table health_form_fixes (
  id bigserial primary key, person uuid not null references people(id) on delete cascade deferrable, year int not null, m1 int not null check (m1 between 1 and 12), m2 int not null check (m2 between 1 and 12), check (m2 >= m1), line14 text not null, line15 numeric(8,2), line16 text, why text not null, by uuid references people(id) deferrable, at timestamptz not null default clock_timestamp(), ended_at timestamptz);
comment on table health_form_fixes is 'Months of a 1095-C set by hand, and why (0618). The newest one for a month is used.';
select _org_table('health_form_fixes');
create index health_form_fixes_person on health_form_fixes (person, year);
create table health_forms (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id) on delete cascade deferrable, year int not null, months jsonb not null, plan_start text not null, covered jsonb not null default '[]', corrected boolean not null default false, made_at timestamptz not null default now(), replaced_at timestamptz);
comment on table health_forms is 'Finished 1095-C figures: what the person was given and the file says (0618). A correction makes a new one and keeps the old.';
select _org_table('health_forms');
create unique index health_forms_one on health_forms (org_id, person, year) where replaced_at is null;
select _legal_hold_guard_on(t) from unnest(array['health_form_years', 'health_form_fixes', 'health_forms']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['health_form_years', 'health_form_fixes', 'health_forms'] loop
    execute format('create policy hr_reads on %I for select to authenticated using ((select hr_staff()))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
  end loop;
end $$;

-- The employment record only says how things are today. A form is about months gone by, so each stretch of work is kept: when it began and ended, and as what.
create table hr_job_spells (
  id bigserial primary key, person uuid not null references people(id) on delete cascade deferrable, starts date not null, ends date, employment_type text not null, at timestamptz not null default clock_timestamp());
comment on table hr_job_spells is 'Each stretch of employment, and whether it was full time (0618). Kept by a trigger on hr_employees.';
select _org_table('hr_job_spells');
create index hr_job_spells_person on hr_job_spells (person, starts);
select _legal_hold_guard_on('hr_job_spells');
create policy hr_reads on hr_job_spells for select to authenticated using ((select hr_staff()));
create policy superintendent_reads on hr_job_spells for select to authenticated using ((select reads_all()));
insert into hr_job_spells (org_id, person, starts, ends, employment_type) select org_id, person, hire_date, case when status = 'Terminated' then coalesce(last_day, hire_date) end, employment_type from hr_employees where status <> 'Terminated' or last_day >= hire_date;
create function _hr_job_spell() returns trigger language plpgsql security definer set search_path = public as $$
declare o hr_job_spells; here text := current_setting('k12.org', true);
begin
  if current_setting('k12.cloning', true) = 'on' then return null; end if;   -- a demo copy brings its own rows
  -- The stretch belongs to the employee's district, whichever district is at work
  perform set_config('k12.org', new.org_id::text, true);
  if tg_op = 'INSERT' or (old.status = 'Terminated' and new.status <> 'Terminated') then
    if tg_op = 'UPDATE' then update hr_job_spells set ends = greatest(starts, new.hire_date - 1) where person = new.person and (ends is null or ends >= new.hire_date); end if;
    if new.status <> 'Terminated' or new.last_day >= new.hire_date then insert into hr_job_spells (org_id, person, starts, ends, employment_type) values (new.org_id, new.person, new.hire_date, case when new.status = 'Terminated' then new.last_day end, new.employment_type); end if;
    perform set_config('k12.org', coalesce(here, ''), true);
    return null;
  end if;
  -- A corrected hire date moves the start of the stretch that began on the old one
  if new.hire_date <> old.hire_date then update hr_job_spells set starts = new.hire_date where person = new.person and starts = old.hire_date and new.hire_date <= coalesce(ends, new.hire_date); end if;
  select * into o from hr_job_spells where person = new.person order by starts desc, id desc limit 1;
  if new.employment_type <> old.employment_type and new.status <> 'Terminated' and o.ends is null then
    if o.starts >= current_date then update hr_job_spells set employment_type = new.employment_type where id = o.id;
    else
      update hr_job_spells set ends = current_date - 1 where id = o.id;
      insert into hr_job_spells (org_id, person, starts, employment_type) values (new.org_id, new.person, current_date, new.employment_type) returning * into o;
    end if;
  end if;
  if new.status = 'Terminated' and new.last_day is not null then
    delete from hr_job_spells where person = new.person and starts > new.last_day and starts > new.hire_date;
    update hr_job_spells set ends = greatest(starts, new.last_day) where id = (select id from hr_job_spells where person = new.person order by starts desc, id desc limit 1);
  end if;
  perform set_config('k12.org', coalesce(here, ''), true);
  return null;
end $$;
create trigger hr_job_spell after insert or update of hire_date, employment_type, status, last_day on hr_employees for each row execute function _hr_job_spell();

create function _health_months(p_year int, p_person uuid default null) returns table (person uuid, m int, here boolean, full_time boolean, waiting boolean, offered boolean, had boolean, self_insured boolean, share numeric, line14 text, line15 numeric, line16 text, fixed boolean, gap text)
language sql stable security definer set search_path = public set jit = off as $$
  with s as (select coalesce(z.harbor, 'None') as harbor, z.poverty_line from (select 1) o left join health_form_years z on z.org_id = current_org() and z.year = p_year),
    mo as materialized (select n as m, make_date(p_year, n, 1) as d1, (make_date(p_year, n, 1) + interval '1 month')::date - 1 as d2 from generate_series(1, 12) n),
    js as materialized (select j.person, j.starts, j.ends, j.employment_type, sum(j.new_) over (partition by j.person order by j.starts, j.id) as g from (select x.*, (lag(x.ends) over (partition by x.person order by x.starts, x.id) is distinct from x.starts - 1)::int as new_ from hr_job_spells x where x.org_id = current_org() and (p_person is null or x.person = p_person)) j),
    -- One row for each time someone worked here, from the day they were hired to their last day, whatever changed in between
    ep as materialized (select j.person, min(j.starts) as hire_date, case when bool_or(j.ends is null) then null else max(j.ends) end as last_day from js j group by j.person, j.g),
    ft_ as (select js.person, mo.m from js join mo on js.starts <= mo.d2 and coalesce(js.ends, mo.d2) >= mo.d1 where js.employment_type = 'Full time' group by 1, 2),
    em as (select distinct on (ep.person, mo.m) ep.person, mo.m, ep.hire_date, ep.last_day from ep join mo on ep.hire_date <= mo.d2 and coalesce(ep.last_day, mo.d2) >= mo.d1 order by ep.person, mo.m, ep.hire_date desc),
    h as materialized (select q.person, mo.m, mo.d1, mo.d2, em.hire_date, em.last_day, case when ft_.person is not null then 'Full time' else 'Other' end as employment_type
        from (select distinct person from em) q cross join mo left join em on em.person = q.person and em.m = mo.m left join ft_ on ft_.person = q.person and ft_.m = mo.m),
    pl as materialized (select p.id, p.year, p.offered_to, p.minimum_value, p.self_insured, (select employee from benefit_prices b where b.plan = p.id and b.covers = 'Employee only') as self_, exists (select 1 from benefit_prices b where b.plan = p.id and b.covers in ('Employee and spouse', 'Employee and family')) as sp, exists (select 1 from benefit_prices b where b.plan = p.id and b.covers in ('Employee and children', 'Employee and family')) as ch
                       from benefit_plans p join benefit_years y on y.id = p.year where p.org_id = current_org() and p.kind = 'Medical' and p.taken_out_at is null and y.opened_at is not null),
    -- The plans offered in each month to each kind of employee, once
    of_ as materialized (select mo.m, k.t as type_, y.id as year, y.cover_ends, (select percent from affordable_shares where from_year <= extract(year from y.starts) order by from_year desc limit 1) / 100 as pct, min(p.self_) filter (where p.minimum_value) as share, bool_or(p.minimum_value and p.sp) as sp, bool_or(p.minimum_value and p.ch) as ch, bool_or(coalesce(p.minimum_value, false)) as mv
                           from mo join benefit_years y on y.org_id = current_org() and y.opened_at is not null and y.starts <= mo.d1 and y.ends >= mo.d2 cross join (values ('Full time'), ('Everyone')) k(t) join pl p on p.year = y.id and (p.offered_to = 'Everyone' or k.t = 'Full time') group by 1, 2, 3, 4),
    hrs as materialized (select t.person, extract(month from t.week_start + 6)::int as m, sum(t.regular_hours + t.overtime_hours) as hours, max(extract(dow from t.week_start + 6)) as dow from timesheets t where t.org_id = current_org() and t.status = 'Approved' and (p_person is null or t.person = p_person) and t.week_start + 6 between make_date(p_year, 1, 1) and make_date(p_year, 12, 31) group by 1, 2),
    -- Days covered in each month. A change from one choice to the next in the middle of a month is still covered all month.
    sp as materialized (select z.person, mo.m, sum(least(z.last_, mo.d2) - greatest(z.first_, mo.d1) + 1) = mo.d2 - mo.d1 + 1 as whole, bool_or(p.self_insured) as si from _benefit_spans(p_person) z join mo on z.first_ <= mo.d2 and z.last_ >= mo.d1 join benefit_choice_lines l on l.choice = z.choice and l.kind = 'Medical' and l.plan is not null join pl p on p.id = l.plan group by z.person, mo.m, mo.d1, mo.d2),
    -- Every rate someone had, and when. A month uses the lowest one in it, or the one when the plan year or the job began if that was lower.
    rt as materialized (select q.*, lead(q.effective) over (partition by q.person order by q.effective) - 1 as until from (select distinct on (r.person, r.effective) r.person, r.effective, case when r.pay_type = 'Hourly' then 130 * r.hourly_rate else round(r.contract_amount / 12, 2) end as monthly from pay_rates r where r.org_id = current_org() and r.status in ('Approved', 'Replaced') and (p_person is null or r.person = p_person) and r.effective <= make_date(p_year, 12, 31) order by r.person, r.effective, r.entered_at desc) q),
    a as (select h.*, h.hire_date is not null as here, h.hire_date <= h.d1 and coalesce(h.last_day, h.d2) >= h.d2 as whole,
            h.employment_type = 'Full time' or coalesce(q.hours, 0) >= 30 * w.weeks as ft, o.year, o.share, o.pct, y.starts as year_starts, o.sp, o.ch, coalesce(o.mv, false) as mv, coalesce(o.cover_ends, 'The last day worked') as cover_ends, case when y.id is not null then _benefit_start(y, h.hire_date) end as may_from
            from h left join hrs q on q.person = h.person and q.m = h.m cross join lateral (select count(*) as weeks from generate_series(h.d1, h.d2, interval '1 day') g where extract(dow from g) = coalesce(q.dow, 6)) w left join of_ o on o.m = h.m and o.type_ = case when h.employment_type = 'Full time' then 'Full time' else 'Everyone' end left join benefit_years y on y.id = o.year),
    b as materialized (select a.*, a.year is not null and a.here and a.may_from <= a.d1 and (coalesce(a.last_day, a.d2) >= a.d2 or a.cover_ends = 'The end of that month') as offer, a.here and (a.hire_date > a.d1 or coalesce(a.may_from > a.d1, false)) as wait_ from a),
    rr as (select b.person, b.m, min(rt.monthly) as monthly from b join rt on rt.person = b.person and (rt.effective <= b.d2 and coalesce(rt.until, b.d2) >= b.d1 or greatest(b.year_starts, b.hire_date) between rt.effective and coalesce(rt.until, b.d2)) group by 1, 2),
    c as (select b.*, coalesce(sp.whole, false) and b.here and (coalesce(b.last_day, b.d2) >= b.d2 or b.cover_ends = 'The end of that month') as had, coalesce(sp.si, false) and b.here as si,
rr.monthly from b left join sp on sp.person = b.person and sp.m = b.m left join rr on rr.person = b.person and rr.m = b.m),
    d as (select c.*, case when not c.offer then '1H' when not c.mv then '1F' when s.harbor = 'Poverty line' and c.ft and c.sp and c.ch and c.share * 12 <= c.pct * s.poverty_line then '1A' when c.sp and c.ch then '1E' when c.sp then '1D' when c.ch then '1C' else '1B' end as l14,
            case when c.had then '2C' when not c.here then '2A' when not c.ft then '2B' when not c.offer and c.last_day < c.d2 then '2B' when not c.offer and c.wait_ then '2D'
                 when c.offer and c.mv and s.harbor = 'Poverty line' and c.share * 12 <= c.pct * s.poverty_line then '2G' when c.offer and c.mv and s.harbor = 'Rate of pay' and c.share <= c.pct * c.monthly then '2H' end as l16 from c cross join s)
  select d.person, d.m, d.here, d.here and d.ft, d.wait_ and not d.offer, d.offer and d.mv, d.had, d.si, d.share, coalesce(f.line14, d.l14), case when f.id is not null then f.line15 when d.l14 in ('1B', '1C', '1D', '1E') then d.share end, case when f.id is not null then f.line16 when d.l14 = '1A' and d.l16 = '2G' then null else d.l16 end, f.id is not null,
      case when f.id is not null or not d.here then null
        when d.ft and d.whole and not d.wait_ and not d.offer then case when d.employment_type = 'Full time' then 'Full time, and no plan was offered' else 'Full time by the hours worked, and not offered a plan' end
        when d.offer and d.ft and not d.mv then 'Offered only a plan that doesn''t meet minimum value'
        when d.offer and d.mv and d.share is null then 'No plan has a price for the employee alone'
        when d.offer and d.ft and not d.had and d.l16 is null and d.l14 <> '1A' then 'Turned it down, and no safe harbor covers the price' end
    from d left join lateral (select x.* from health_form_fixes x where x.person = d.person and x.year = p_year and d.m between x.m1 and x.m2 and x.ended_at is null order by x.at desc, x.id desc limit 1) f on true $$;
-- Who gets a form: full time in any month outside a waiting period, or covered by a plan the district insures itself
create function _health_people(p_year int, p_person uuid default null) returns table (person uuid, months jsonb, plan_start text, covered jsonb, gaps jsonb, back boolean) language sql stable security definer set search_path = public set jit = off as $$
  with x as materialized (select * from _health_months(p_year, p_person)),
    p as (select x.person, bool_or(x.full_time and not x.waiting) as ft, bool_or(x.self_insured) as si, bool_or(x.offered) as off_, jsonb_agg(jsonb_strip_nulls(jsonb_build_object('l14', x.line14, 'l15', x.line15, 'l16', x.line16, 'fixed', case when x.fixed then true end)) order by x.m) as months from x group by 1 having bool_or(x.full_time and not x.waiting) or bool_or(x.self_insured) or bool_or(x.fixed)),
    st as (select lpad(min(extract(month from y.starts))::text, 2, '0') as s from benefit_years y join benefit_plans q on q.year = y.id and q.kind = 'Medical' and q.taken_out_at is null where y.org_id = current_org() and y.opened_at is not null and y.starts <= make_date(p_year, 12, 31) and y.ends >= make_date(p_year, 1, 1))
  select p.person, case when p.si and not p.ft then (select jsonb_agg(case when z.v ? 'fixed' then z.v else '{"l14": "1G"}'::jsonb end order by z.o) from jsonb_array_elements(p.months) with ordinality z(v, o)) else p.months end,
    case when p.off_ or p.si then coalesce((select s from st), '00') else '00' end,
    case when p.si then coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('name', z.name, 'born', z.born, 'self', case when z.f is null then true end, 'months', z.months)) order by z.f is not null, z.added_at)
        from (select v.f, coalesce(f.name, (select full_name from people where id = p.person)) as name, f.born, f.added_at, jsonb_agg(distinct mo.m order by mo.m) as months from _benefit_spans(p.person) b join benefit_choice_lines l on l.choice = b.choice and l.kind = 'Medical' join benefit_plans q on q.id = l.plan and q.self_insured
                join generate_series(1, 12) mo(m) on b.first_ < make_date(p_year, mo.m, 1) + interval '1 month' and b.last_ >= make_date(p_year, mo.m, 1) cross join lateral unnest(null::uuid || l.family) v(f) left join benefit_family f on f.id = v.f group by v.f, f.name, f.born, f.added_at) z), '[]') else '[]'::jsonb end,
    gp.gaps,
    (select e.first_hired < e.hire_date and extract(year from e.hire_date) = p_year and not exists (select 1 from hr_job_spells j where j.person = e.person and j.starts < e.hire_date) from hr_employees e where e.person = p.person)
    from p left join (select g.person, jsonb_agg(jsonb_build_object('what', g.gap, 'months', g.ms)) as gaps from (select x.person, x.gap, string_agg(to_char(make_date(p_year, x.m, 1), 'Mon'), ', ' order by x.m) as ms from x where x.gap is not null group by 1, 2) g group by 1) gp on gp.person = p.person $$;

create function save_health_form_year(p_year int, p_harbor text, p_poverty_line numeric default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.benefits.open', 'human_resources');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_year is null or p_year not between 2025 and extract(year from current_date)::int + 1 or coalesce(p_harbor, '') not in ('None', 'Poverty line', 'Rate of pay') then return refuse('people.benefits.open', 'Choose the year and how the district shows its price was affordable. If you aren''t sure, choose None and ask your benefits adviser.'); end if;
  if p_harbor = 'Poverty line' and coalesce(p_poverty_line, 0) <= 0 then return refuse('people.benefits.open', 'That way needs the federal poverty line for one person. Copy it from the Health and Human Services page your adviser uses.'); end if;
  insert into health_form_years (year, harbor, poverty_line, saved_by) values (p_year, p_harbor, p_poverty_line, current_person_id()) on conflict (org_id, year) do update set harbor = excluded.harbor, poverty_line = excluded.poverty_line, saved_by = excluded.saved_by, saved_at = now();
  return a;
end $$;
create function fix_health_months(p_person uuid, p_year int, p_from int, p_to int, p_14 text, p_15 numeric, p_16 text, p_why text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.benefits.check', 'human_resources', null, array[p_person]);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from hr_employees where person = p_person and org_id = current_org()) then return refuse('people.benefits.check', 'That person is not an employee here. Open them from the list again.'); end if;
  if coalesce(p_from, 0) not between 1 and 12 or coalesce(p_to, 0) not between p_from and 12 then return refuse('people.benefits.check', 'Choose the first and last month to correct, in order. Do another set of months separately.'); end if;
  if coalesce(p_14, '') !~ '^1[A-U]$' or coalesce(p_14, '') in ('1I') or coalesce(p_16, '2A') !~ '^2[A-H]$' then return refuse('people.benefits.check', 'Line 14 is a code like 1E and line 16 is empty or a code like 2C. The IRS instructions list them.'); end if;
  if (p_14 in ('1B', '1C', '1D', '1E', '1J', '1K', '1L', '1M', '1N', '1O', '1P', '1Q', '1T', '1U')) is distinct from (p_15 is not null) then return refuse('people.benefits.check', case when p_15 is null then 'That code on line 14 needs the monthly price on line 15. Put 0 if it was free.' else 'That code on line 14 leaves line 15 empty. Clear the price.' end); end if;
  if p_15 < 0 then return refuse('people.benefits.check', 'The price on line 15 can''t be below zero. Put 0 if it was free.'); end if;
  if length(trim(coalesce(p_why, ''))) < 3 or _long_number(p_why) then return refuse('people.benefits.check', 'Say in a few words why you are setting these months by hand, with no long number. The reason stays with the form.'); end if;
  insert into health_form_fixes (person, year, m1, m2, line14, line15, line16, why, by) values (p_person, p_year, p_from, p_to, p_14, p_15, nullif(p_16, ''), trim(p_why), current_person_id());
  return a;
end $$;
create function undo_health_fixes(p_person uuid, p_year int) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.benefits.check', 'human_resources', null, array[p_person]);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update health_form_fixes set ended_at = now() where person = p_person and year = p_year and ended_at is null;
  if not found then return refuse('people.benefits.check', 'None of their months was set by hand. Nothing was changed.'); end if;
  return a;
end $$;
-- Keeps what the figures say today as each person's form. Done again after a correction, only the forms that changed are replaced.
create function finish_health_forms(p_year int) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '120s' set jit = off as $$
declare a jsonb := authorize('people.benefits.open', 'human_resources'); n int; ch int; gone int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_year is null or make_date(p_year, 12, 31) >= current_date then return refuse('people.benefits.open', format('%s isn''t over, so a month could still change. Finish the forms in January.', p_year)); end if;
  if not exists (select 1 from health_form_years where org_id = current_org() and year = p_year) then return refuse('people.benefits.open', 'First say how the district shows its price was affordable that year. Choose None if it uses no safe harbor.'); end if;
  if exists (select 1 from benefit_plans p join benefit_years y on y.id = p.year where p.org_id = current_org() and p.kind = 'Medical' and p.taken_out_at is null and y.opened_at is not null and p.minimum_value is null and y.starts <= make_date(p_year, 12, 31) and y.ends >= make_date(p_year, 1, 1)) then return refuse('people.benefits.open', 'A medical plan doesn''t say whether it meets minimum value, and line 14 depends on it. Ask the insurer, then answer it under Benefits.'); end if;
  create temp table hf_ on commit drop as select * from _health_people(p_year);
  if not exists (select 1 from hf_) then drop table hf_; return refuse('people.benefits.open', 'No one needs a form for that year from what is here. If the old system had the year, file from it.'); end if;
  with o as (update health_forms f set replaced_at = now() where f.org_id = current_org() and f.year = p_year and f.replaced_at is null and not exists (select 1 from hf_ x where x.person = f.person and x.months = f.months and x.plan_start = f.plan_start and x.covered = f.covered) returning f.person)
  select count(*) filter (where exists (select 1 from hf_ x where x.person = o.person)), count(*) filter (where not exists (select 1 from hf_ x where x.person = o.person)) into ch, gone from o;
  insert into health_forms (person, year, months, plan_start, covered, corrected) select x.person, p_year, x.months, x.plan_start, x.covered, exists (select 1 from health_forms f where f.person = x.person and f.year = p_year) from hf_ x where not exists (select 1 from health_forms f where f.person = x.person and f.year = p_year and f.replaced_at is null);
  select count(*) into n from hf_; drop table hf_;
  update health_form_years set finished_by = current_person_id(), finished_at = now() where org_id = current_org() and year = p_year;
  return a || jsonb_build_object('n', n, 'changed', ch, 'say', format('%s for %s%s. Each person sees theirs on My benefits.', _n_words(n, 'form', 'forms'), p_year, case when ch + gone > 0 then format(', %s corrected', ch + gone) else '' end));
end $$;

create function _health_table(p_months jsonb) returns jsonb language sql immutable set search_path = public as $$
  select _sc_table(array['Month', 'Offer (14)', 'Price (15)', 'Why no payment (16)'], (select jsonb_agg(jsonb_build_array(to_char(make_date(2000, n::int, 1), 'Mon'), x ->> 'l14', coalesce(_cents((x ->> 'l15')::numeric), ''), coalesce(x ->> 'l16', '')) order by n) from jsonb_array_elements(p_months) with ordinality q(x, n))) $$;
create function health_form_paper(p_person uuid, p_year int) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare f health_forms; p people; k text[] := array['1A', 'You, your spouse and children were offered a plan at a low price', '1B', 'You were offered a plan, for yourself only', '1C', 'You and your children were offered a plan', '1D', 'You and your spouse were offered a plan', '1E', 'You, your spouse and your children were offered a plan', '1F', 'You were offered a plan that doesn''t meet minimum value', '1G', 'You had the district''s own insured plan and weren''t full time', '1H', 'You weren''t offered a plan that month'];
begin
  if not coalesce(_hr_sees() or p_person = current_person_id(), false) then return jsonb_build_object('allowed', false, 'reason', 'That form isn''t yours to open.'); end if;
  select * into f from health_forms where person = p_person and year = p_year and replaced_at is null and org_id = current_org();
  if f.id is null then return jsonb_build_object('allowed', false, 'reason', format('There is no finished form for %s yet. Human Resources finishes them after the year ends.', p_year)); end if;
  select * into p from people where id = p_person;
  return jsonb_build_object('allowed', true, 'title', format('1095-C figures for %s, %s', p_year, p.full_name), 'made_at', f.made_at, 'blocks',
    _paper('h1', format('Your 1095-C figures for %s', p_year)) || case when f.corrected then _paper('note', 'Corrected. This takes the place of the one you had before.') else '[]'::jsonb end || _paper_facts('Name', p.full_name, 'Employee ID', p.employee_id, 'Employer', _district_name(), 'Plan start month', case when f.plan_start <> '00' then to_char(make_date(2000, f.plan_start::int, 1), 'FMMonth') end)
      || (select jsonb_agg(b order by n, o) from (select n, o, b from jsonb_array_elements(f.months) with ordinality q(x, n), jsonb_array_elements(_paper('p', format('%s: line 14, %s. Line 15, %s. Line 16, %s.', to_char(make_date(2000, n::int, 1), 'FMMonth'), x ->> 'l14', coalesce(_cents((x ->> 'l15')::numeric), 'empty'), coalesce(x ->> 'l16', 'empty')))) with ordinality w(b, o)) z)
      || _paper('h2', 'What line 14 means') || (select jsonb_agg(b) from (select distinct x ->> 'l14' as c from jsonb_array_elements(f.months) x) d join lateral (select k[i + 1] as t from generate_subscripts(k, 1) i where k[i] = d.c) t on true, jsonb_array_elements(_paper('p', d.c || ': ' || t.t || '.')) b)
      || case when f.covered <> '[]' then _paper('h2', 'Who was covered') || (select jsonb_agg(b) from jsonb_array_elements(f.covered) c, jsonb_array_elements(_paper('p', format('%s: %s', c ->> 'name', (select string_agg(to_char(make_date(2000, m::int, 1), 'Mon'), ', ' order by m::int) from jsonb_array_elements_text(c -> 'months') m)))) b) else '[]'::jsonb end,
    'foot', 'These are the figures on your Form 1095-C. Your district sends or posts the form itself. Keep it with your tax records.');
end $$;

create function people_health_forms_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off set statement_timeout = '30s' as $$
declare r text := coalesce(p_args ->> 'ref', ''); y int; who uuid; me uuid := current_person_id(); q text := lower(trim(coalesce(p_args ->> 'q', ''))); s health_form_years; ed boolean := check_authority(current_person_id(), 'people.benefits.check', 'human_resources') is null; op boolean := check_authority(current_person_id(), 'people.benefits.open', 'human_resources') is null; acts jsonb := '[]'; t record; x record; ms jsonb; n text; codes14 jsonb := '["1A","1B","1C","1D","1E","1F","1G","1H","1J","1K","1L","1M","1N","1O","1P","1Q","1T","1U"]'; pc numeric; nogap int; ye boolean;
begin
  if not _hr_sees() then return null; end if;
  y := coalesce(nullif(substring(r from '^\d{4}'), '')::int, extract(year from current_date - interval '4 months')::int);
  if y not between 2025 and extract(year from current_date)::int + 1 then return null; end if;
  select * into s from health_form_years where org_id = current_org() and year = y; ye := make_date(y, 12, 31) < current_date;
  ms := (select jsonb_agg(jsonb_build_object('value', g::text, 'label', to_char(make_date(2000, g, 1), 'FMMonth')) order by g) from generate_series(1, 12) g);
  if r ~ ':' then
    begin who := split_part(r, ':', 2)::uuid; exception when invalid_text_representation then return null; end;
    select * into x from _health_people(y, who); select full_name into n from people p join hr_employees e on e.person = p.id where p.id = who and e.org_id = current_org();
    if n is null then return null; end if;
    if ed and who <> me then acts := jsonb_build_array(_gc_a('fix', 'Set some months by hand', 'fix_health_months', jsonb_build_object('p_person', who, 'p_year', y), jsonb_build_array(_gc_f('p_from', 'From', 'choice', true, '1', jsonb_build_object('options', ms, 'as', 'int')), _gc_f('p_to', 'To', 'choice', true, '12', jsonb_build_object('options', ms, 'as', 'int')), _gc_f('p_14', 'Line 14, the offer', 'choice', true, null, jsonb_build_object('options', codes14)),
          _gc_f('p_15', 'Line 15, the price a month', 'number', false, null, '{"as":"number"}'), _gc_f('p_16', 'Line 16', 'choice', false, null, '{"options":["2A","2B","2C","2D","2E","2F","2G","2H"],"none":"Empty"}'), _gc_f('p_why', 'Why', 'text', true)), '{"done":"Saved."}'))
        || case when exists (select 1 from health_form_fixes where person = who and year = y and ended_at is null) then jsonb_build_array(_gc_a('undo', 'Go back to what the records say', 'undo_health_fixes', jsonb_build_object('p_person', who, 'p_year', y), '[]', '{"done":"Done."}')) else '[]'::jsonb end; end if;
    if exists (select 1 from health_forms where person = who and year = y and replaced_at is null) then acts := acts || jsonb_build_array(_gc_print('Print the finished one', 'health_form_paper', jsonb_build_object('p_person', who, 'p_year', y))); end if;
    return jsonb_build_object('title', n, 'intro', format('Their 1095-C for %s, month by month, from hire dates, hours and benefit choices.', y), 'private', true, 'back', jsonb_build_object('screen', 'Health coverage forms', 'label', 'All forms for ' || y, 'ref', y::text), 'actions', acts,
      'note', case when x.person is null then 'They need no form: they weren''t full time in any month outside a waiting period.' when x.back then 'They worked here before and came back this year. Check the months before they came back by hand.' end,
      'sections', case when x.person is null then '[]'::jsonb else jsonb_build_array(_gc_sec('To look at', (select jsonb_agg(_gc_row(jsonb_build_object('id', g ->> 'what', 'title', g ->> 'what', 'detail', g ->> 'months', 'tone', 'warn'))) from jsonb_array_elements(x.gaps) g), 'Nothing. Every month adds up.'),
        _gc_sec('The form', '[]', '', jsonb_build_object('table', _health_table(x.months), 'footer', 'Plan start month ' || x.plan_start || '.')),
        _gc_sec('Set by hand', (select jsonb_agg(_gc_row(jsonb_build_object('id', f.id, 'title', format('%s to %s: %s', to_char(make_date(2000, f.m1, 1), 'Mon'), to_char(make_date(2000, f.m2, 1), 'Mon'), concat_ws(', ', f.line14, _cents(f.line15), f.line16)), 'detail', concat_ws(' · ', f.why, _time_name(f.by), _gc_day((f.at at time zone _tz())::date)))) order by f.at desc) from health_form_fixes f where f.person = who and f.year = y and f.ended_at is null), 'No month was set by hand.')) end);
  end if;
  if op then acts := jsonb_build_array(_gc_a('how', 'How the price was affordable', 'save_health_form_year', jsonb_build_object('p_year', y), jsonb_build_array(_gc_f('p_harbor', 'Safe harbor', 'choice', true, coalesce(s.harbor, 'None'), '{"options":[{"value":"None","label":"None"},{"value":"Poverty line","label":"The federal poverty line"},{"value":"Rate of pay","label":"Each person''s rate of pay"}],"help":"Your benefits adviser or counsel tells you which one."}'),
        _gc_f('p_poverty_line', 'Federal poverty line for one person, a year', 'number', false, trim_scale(s.poverty_line)::text, '{"as":"number","help":"Only for the poverty line. Copy it from the Health and Human Services page."}')), jsonb_build_object('done', 'Saved.', 'intro', format('For %s, a plan year that starts in it may charge one person up to %s percent of the income you choose here, for its lowest price.', y, (select trim_scale(percent) from affordable_shares where from_year <= y order by from_year desc limit 1)))));
    if ye then acts := jsonb_build_array(_gc_a('finish', case when s.finished_at is null then 'Finish the forms' else 'Finish them again after corrections' end, 'finish_health_forms', jsonb_build_object('p_year', y), '[]', '{"confirm":"Keep these figures as each person''s form? They see theirs on My benefits, and the file uses them.","done":"{say}","style":"primary"}')) || acts; end if; end if;
  with p as materialized (select * from _health_people(y)), z as materialized (select hm.m, count(*) filter (where hm.full_time and not hm.waiting) as ft, count(*) filter (where hm.full_time and not hm.waiting and hm.offered) as off_, count(*) filter (where hm.here) as all_ from _health_months(y) hm group by 1),
    g as (select g.*, u.full_name, u.employee_id, count(*) over () as total from p g join people u on u.id = g.person where g.gaps is not null or g.back), l as (select l.*, u.full_name, u.employee_id, count(*) over () as total from p l join people u on u.id = l.person where q = '' or lower(u.full_name) like '%' || q || '%' or lower(coalesce(u.employee_id, '')) = q)
  select (select count(*) from p)::int as forms, (select count(*) from g)::int as gaps, (select min(case when z.ft > 0 then 100.0 * z.off_ / z.ft end) from z) as low, (select count(*) from z where z.ft > 0 and z.off_ < 0.95 * z.ft)::int as short,
    (select jsonb_agg(_gc_row(jsonb_build_object('id', w.person, 'title', w.full_name, 'detail', concat_ws('. ', (select string_agg((k ->> 'what') || ' (' || (k ->> 'months') || ')', '. ') from jsonb_array_elements(w.gaps) k), case when w.back then 'Came back this year, so check the months before' end), 'tone', 'warn', 'open', jsonb_build_object('ref', y || ':' || w.person))) order by w.full_name) from (select * from g order by full_name limit 60) w) as look,
    (select jsonb_agg(_gc_row(jsonb_build_object('id', w.person, 'title', w.full_name, 'detail', w.employee_id, 'value', (select string_agg(c, ', ') from (select distinct k ->> 'l14' as c from jsonb_array_elements(w.months) k order by 1) v), 'open', jsonb_build_object('ref', y || ':' || w.person))) order by w.full_name) from (select * from l order by full_name limit 60) w) as list, (select max(total) from l) as found,
    (select _sc_table(array['Month', 'Full time', 'Offered', 'All employees'], jsonb_agg(jsonb_build_array(to_char(make_date(2000, z.m, 1), 'Mon'), z.ft::text, z.off_::text, z.all_::text) order by z.m)) from z) as counts into t;
  return _gc_strip(jsonb_build_object('intro', format('What each full-time employee was offered in %s, for Form 1095-C.', y), 'private', true, 'search', jsonb_build_object('prompt', 'Find an employee by name or ID', 'q', p_args ->> 'q'),
    'note', case when s.finished_at is not null then format('Finished %s. The file is under Bank and tax files, 1095-C.', _gc_day((s.finished_at at time zone _tz())::date)) when not ye then format('%s isn''t over. This is where it stands today.', y) end, 'actions', acts,
    'tiles', jsonb_build_array(_gc_tile('Forms', _sc_int(t.forms)), _gc_tile('To look at', _sc_int(t.gaps), case when t.gaps > 0 then 'warn' else 'ok' end), _gc_tile('Lowest month, full time and offered', case when t.low is not null then _sc_pct(t.low) else 'None yet' end, case when t.short > 0 then 'warn' end, case when t.short > 0 then _n_words(t.short, 'month', 'months') || ' under 95 percent' end), _gc_tile('Give them to employees by', _gc_day(case y when 2026 then date '2027-03-02' else make_date(y + 1, 3, 2) end))),
    'sections', jsonb_build_array(_gc_sec('To look at', t.look, 'Nothing. Every month adds up.', case when t.gaps > 60 then format('{"footer":"The first 60 of %s."}', t.gaps)::jsonb else '{}'::jsonb end), _gc_sec('Everyone with a form', t.list, case when q <> '' then 'No one by that name has a form.' else 'No one yet.' end, case when t.found > 60 then format('{"footer":"The first 60 of %s. Search for a name."}', t.found)::jsonb else '{}'::jsonb end),
      _gc_sec('For Form 1094-C', '[]', '', jsonb_build_object('table', t.counts, 'footer', 'Full time leaves out people in a waiting period. Someone hired by the hour counts as full time in a month with 30 hours a week on their timesheets. A district that measures hours over a longer stretch sets those months by hand.')),
      _gc_sec('Other years', (select jsonb_agg(_gc_row(jsonb_build_object('id', g, 'title', g::text, 'open', jsonb_build_object('ref', g::text))) order by g desc) from generate_series(greatest(2025, y - 2), extract(year from current_date)::int) g where g <> y), null))));
end $$;
select _register_provider('screen', 'people.health_forms', 'people', 'people_health_forms_screen(jsonb)', 'hr/Health coverage forms');
insert into app_menu_screens (stack, screen, needs) values
  ('hr', 'Health coverage forms', array[]::text[]);
select _register_app_screen('hr', 'Health coverage forms', 'Human Resources', 'Health coverage forms', 'doc.text.magnifyingglass', '_app_menu_may(text,text)', 48);

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0618: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
-- Each person's own, on My benefits
select pg_temp.swap('people_my_benefits_screen(jsonb)', '  acts := acts || jsonb_build_array(_gc_a(''family''', '  acts := acts || coalesce((select jsonb_agg(_gc_print(format(''Print my 1095-C figures for %s'', f.year), ''health_form_paper'', jsonb_build_object(''p_person'', me, ''p_year'', f.year)) order by f.year desc) from health_forms f where f.person = me and f.replaced_at is null and f.year >= extract(year from current_date)::int - 2), ''[]'');
  acts := acts || jsonb_build_array(_gc_a(''family''');

-- ---------------------------------------------------------------- the file, made by Payroll, where the full numbers are
create function health_form_file(p_year int) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare y health_form_years; md text := _numbers_mode();
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  select * into y from health_form_years where org_id = current_org() and year = p_year;
  return jsonb_build_object('allowed', true, 'year', p_year, 'finished', y.finished_at, 'forms', (select count(*) from health_forms where org_id = current_org() and year = p_year and replaced_at is null), 'corrected', (select count(*) from health_forms where org_id = current_org() and year = p_year and replaced_at is null and corrected),
    'gaps', (select coalesce(jsonb_agg(jsonb_build_object('name', _payroll_name(f.person), 'why', 'No verified Social Security number.') order by _payroll_name(f.person)), '[]') from (select * from health_forms f where f.org_id = current_org() and f.year = p_year and f.replaced_at is null and md <> 'off' and not exists (select 1 from locked_numbers n where n.person = f.person and n.kind = 'tax' and n.status = 'Verified') limit 100) f),
    'changed', exists (select 1 from health_forms f where f.org_id = current_org() and f.year = p_year and f.replaced_at is null and f.made_at > (select max(made_at) from number_files where kind = '1095-C' and source = p_year::text)));
end $$;
create function make_1095c_file(p_year int, p_again text default null) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '90s' set jit = off as $$
declare a jsonb; f district_filing; why text; left_ jsonb; n int; txt text; w int; nl text := chr(13) || chr(10); head text;
begin
  a := _file_stop('payroll.file.make', 'payroll');
  if a is not null then return a; end if;
  if _long_number(p_again) then return refuse('payroll.file.make', 'That reason holds a long number, and it would show on this screen. Say why without the number.'); end if;
  if not exists (select 1 from health_form_years where org_id = current_org() and year = p_year and finished_at is not null) then return refuse('payroll.file.make', 'Human Resources hasn''t finished the 1095-C figures for that year. They do it under Health coverage forms.'); end if;
  why := _made_before('1095-C', p_year::text);
  if why is not null and coalesce(trim(p_again), '') = '' then return refuse('payroll.file.make', why) || '{"again": true}'; end if;
  select * into f from district_filing;
  drop table if exists pg_temp.hc_;
  create temp table hc_ on commit drop as
    with r as (select h.*, _payroll_name(h.person) as name, p.employee_id from health_forms h join people p on p.id = h.person where h.org_id = current_org() and h.year = p_year and h.replaced_at is null), t as (select * from _open_numbers('tax', 'person', (select array_agg(person) from r))), c as (select * from _open_numbers('facts', 'person', (select array_agg(person) from r)))
    select r.*, t.d ->> 'number' as ssn, c.d as c, case when t.status is distinct from 'Verified' then 'No verified Social Security number.' when c.d ->> 'last' is null then 'No legal name.' when c.d ->> 'street' is null or c.d ->> 'city' is null or c.d ->> 'state' is null or c.d ->> 'zip' is null then 'No full mailing address.' end as stop from r left join t on t.owner = r.person left join c on c.owner = r.person;
  select coalesce(jsonb_agg(jsonb_build_object('name', name, 'why', stop) order by name), '[]') into left_ from hc_ where stop is not null;
  select count(*), coalesce(max(jsonb_array_length(covered)), 0) into n, w from hc_ where stop is null;
  if n = 0 then return refuse('payroll.file.make', 'No one has both a verified number and a full address, so there is nothing to put in the file. Fill them in first.') || jsonb_build_object('left_out', left_); end if;
  head := 'Tax Year,Corrected,Employer EIN,Employer Name,Employer Street,Employer City,Employer State,Employer ZIP,Employer Phone,Employee ID,SSN,First Name,Middle Name,Last Name,Suffix,Street,Street 2,City,State,ZIP,Plan Start Month,'
    || (select string_agg(format('Line 14 %1$s,Line 15 %1$s,Line 16 %1$s', to_char(make_date(2000, g, 1), 'Mon')), ',' order by g) from generate_series(1, 12) g) || coalesce((select ',' || string_agg(format('Covered %1$s Name,Covered %1$s Birth Date,Covered %1$s Months', g), ',' order by g) from generate_series(1, w) g), '');
  select head || nl || string_agg(concat_ws(',', p_year::text, case when corrected then 'Y' else 'N' end, left(f.ein, 2) || '-' || right(f.ein, 7), _csv(f.legal_name), _csv(f.street), _csv(f.city), f.state, f.zip, f.contact_phone, _csv(coalesce(employee_id, '')), left(ssn, 3) || '-' || substr(ssn, 4, 2) || '-' || right(ssn, 4),
      _csv(coalesce(c ->> 'first', '')), _csv(coalesce(c ->> 'middle', '')), _csv(coalesce(c ->> 'last', '')), _csv(coalesce(c ->> 'suffix', '')), _csv(coalesce(c ->> 'street', '')), _csv(coalesce(c ->> 'street2', '')), _csv(coalesce(c ->> 'city', '')), upper(c ->> 'state'), c ->> 'zip', plan_start,
      (select string_agg((x ->> 'l14') || ',' || coalesce(to_char((x ->> 'l15')::numeric, 'FM999990.00'), '') || ',' || coalesce(x ->> 'l16', ''), ',' order by k) from jsonb_array_elements(months) with ordinality q(x, k)),
      (select string_agg(coalesce(_csv(covered -> (g - 1) ->> 'name'), '') || ',' || coalesce(covered -> (g - 1) ->> 'born', '') || ',' || coalesce((select string_agg(m, ' ') from jsonb_array_elements_text(covered -> (g - 1) -> 'months') m), ''), ',' order by g) from generate_series(1, w) g)), nl order by c ->> 'last', c ->> 'first', person) || nl into txt from hc_ where stop is null;
  return _log_file('1095-C', p_year::text, '1095-c-' || p_year || '.csv', txt, n, null, left_, p_again) || jsonb_build_object('note', 'Give this to the filing service your district uses, through its own secure upload. It makes the forms and files them with the IRS. Ten or more returns of any kind are filed electronically.');
end $$;
revoke all on function _hr_job_spell(), _health_months(int, uuid), _health_people(int, uuid), people_health_forms_screen(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
