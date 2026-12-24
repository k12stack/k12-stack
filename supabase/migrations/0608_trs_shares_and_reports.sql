-- 0608: the TRS shares that depend on the person, and TRS's monthly report files.
-- Work order: docs/work-orders/2026-12-23-erp-office-speed.md. Design: docs/design/full-numbers.md.
--
-- Read on Dec 23, 2026, all from TRS of Texas:
--   Statutory Minimum examples (effective 9/1/2025), the Payroll Manual for public schools, the surcharge page, and the
--   RE Portal Report Formatting Guide for ISDs, ESCs and charter schools.
-- What they say, and what is figured here for a month:
--   * District share (2%): on the pay up to the state minimum salary where the job has one, on all of it where it does
--     not. A charter school pays it on all of it.
--   * Statutory minimum: the state's rate on pay above the state minimum, or above the grant-paid part when that is more.
--   * A new member's first 90 days: the state's rate on all TRS pay received in each month the 90 days touch. In those
--     months neither the statutory minimum nor the grant share is owed. The grant's TRS-Care share still is.
--   * Pay from federal funds or private grants: the state's rate and the federal TRS-Care rate on that part.
--   * A retiree over the monthly limit: the pension surcharge on their pay, and the TRS-Care surcharge once a month.
-- Not figured, and said on the screen: a gap in a new member's service, school nutrition's reimbursement method, a surcharge shared with
-- another district, and changes to a month already reported (records 25, 45 and 27), which are keyed into TRS's own site.

create table trs_people (
  person uuid not null references people(id) on delete cascade, org_id uuid not null default current_org() references organizations(id) on delete cascade,
  position_code text check (position_code in ('01', '02', '03', '04', '05', '06', '07', '09')), employment_type text check (employment_type in ('S', 'P', 'F', 'M')),
  starts date, contract_from date, contract_to date, full_time_hours int check (full_time_hours = 0 or full_time_hours between 30 and 40), hours_week numeric(4,1) check (hours_week between 0 and 60), short_week boolean not null default false,
  state_minimum numeric(10,2) check (state_minimum >= 0), first_day date, retired_on date, care_enrolled boolean not null default false, over_limit boolean not null default false,
  changed_at timestamptz not null default now(), changed_by uuid references people(id), reported_month date, reported_at timestamptz,
  primary key (org_id, person));
comment on table trs_people is 'What TRS asks about each person''s job: position code, employment type, contract dates, monthly state minimum, first day as a member, retirement (0608).';
create index trs_people_person on trs_people (person);
select _org_table('trs_people');
create policy payroll_staff on trs_people for select to authenticated using ((select payroll_staff()));
create trigger legal_hold_guard before delete on trs_people for each row execute function _legal_hold_guard();

create table trs_months (
  person uuid not null references people(id) on delete cascade, org_id uuid not null default current_org() references organizations(id) on delete cascade,
  month date not null check (extract(day from month) = 1), days int not null check (days between 0 and 31), hours int check (hours between 0 and 744), zero_reason text check (zero_reason in ('A', 'C', 'F', 'L')), set_by uuid references people(id), set_at timestamptz not null default now(),
  primary key (org_id, person, month));
comment on table trs_months is 'Days and hours for one person and month where someone corrected what the calendar and timesheets say (0608).';
select _org_table('trs_months');
create policy payroll_staff on trs_months for select to authenticated using ((select payroll_staff()));
create trigger legal_hold_guard before delete on trs_months for each row execute function _legal_hold_guard();

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options)
select o.id, x.k, x.v, x.b, 'Payroll', x.l, x.d, x.t, 'department:payroll', x.o
  from organizations o cross join (values
    ('trs_employer_kind', '"district"'::jsonb, 'TRS of Texas, Payroll Manual: a charter school''s 2% is on all TRS pay; a district''s stops at the state minimum.', 'Kind of TRS employer', 'A school district, or a charter school or service center. It changes what the 2% district share is figured on.', 'text', '["district", "charter"]'::jsonb),
    ('trs_grant_funds', '["200-239", "241", "243-289"]'::jsonb, 'TRS of Texas, Payroll Manual: contributions on pay from federal funds and private grants. Which funds count is the district''s to confirm. UNVERIFIED — LEGAL REVIEW REQUIRED.', 'Funds that are federal or private grants', 'Pay charged to these funds owes TRS the grant share. School nutrition funds are left off because TRS takes another method for them.', 'list', null)) x(k, v, b, l, d, t, o)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

create function _trs_grant_fund(p_fund text, p_list jsonb) returns boolean language sql immutable set search_path = public as $$
  select coalesce(p_fund ~ '^[0-9]{3}$' and exists (select 1 from jsonb_array_elements_text(p_list) r where p_fund between split_part(r, '-', 1) and coalesce(nullif(split_part(r, '-', 2), ''), r)), false)
$$;

-- The district's shares for a run, for everyone on it at once or for one person. Each is worked out on the whole month so
-- far and less what the month's earlier runs already figured, so two checks in a month come to the same as one. None of
-- it comes out of anyone's pay, so it is added after the rest of the run is built.
create function _trs_shares(p_run text, p_person uuid, p_date date, p_year text) returns void language plpgsql security definer set search_path = public set jit = off set enable_nestloop = off set enable_seqscan = on as $$
declare r trs_rates; funds jsonb := coalesce(_setting('trs_grant_funds'), '[]'); m0 date := date_trunc('month', p_date)::date; worked date := date_trunc('month', p_date - 15)::date; district boolean := coalesce(_setting('trs_employer_kind') #>> '{}', 'district') = 'district';
begin
  select * into r from trs_rates where school_year = p_year;
  -- members
  with tw as materialized (select l.person, (l.inputs ->> 'wage')::numeric as tw from pay_run_lines l where l.run = p_run and l.code = 'TRS' and (p_person is null or l.person = p_person)),
  fd as (select a.id from records a where a.kind = 'account_code' and _trs_grant_fund(a.data -> 'fasrg' ->> 'fund', funds)),
  gr as (select l.person, sum(l.amount) filter (where fd.id is not null) / nullif(sum(l.amount), 0) as part from pay_run_lines l join tw using (person) join earning_codes e on e.code = l.code left join payroll_people pp on pp.person = l.person left join fd on fd.id = coalesce(l.account, pp.account)
          where l.run = p_run and l.kind = 'earning' and e.trs_creditable group by 1),
  pr as (select l.person, sum((l.inputs ->> 'wage')::numeric) filter (where l.code = 'TRS') as w, sum((l.inputs ->> 'grant')::numeric) filter (where l.code = 'TRS_ER') as g, sum(l.amount) filter (where l.code = 'TRS_ER') as er, sum(l.amount) filter (where l.code = 'TRS_NEW') as nw, sum(l.amount) filter (where l.code = 'TRS_SM') as sm,
                sum(l.amount) filter (where l.code = 'TRS_GRANT') as gs, sum(l.amount) filter (where l.code = 'TRS_GRANT_CARE') as gc
           from pay_run_lines l join pay_runs x on x.id = l.run join tw using (person) where l.code in ('TRS', 'TRS_ER', 'TRS_NEW', 'TRS_SM', 'TRS_GRANT', 'TRS_GRANT_CARE') and x.status = 'Released' and x.id <> p_run and x.pay_date >= m0 and x.pay_date < m0 + interval '1 month'
            and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided') group by 1),
  m as (select tw.person, round(tw.tw * coalesce(gr.part, 0), 2) as g1, coalesce(pr.w, 0) + tw.tw as w, coalesce(pr.g, 0) + round(tw.tw * coalesce(gr.part, 0), 2) as g, t.state_minimum as lo,
               coalesce(m0 between date_trunc('month', t.first_day)::date and date_trunc('month', t.first_day + 89)::date, false) as fresh, pr
          from tw left join gr using (person) left join pr on pr.person = tw.person left join trs_people t on t.person = tw.person where t.person is not null or gr.part > 0),
  c as (select m.*, case when district and lo is not null then least(w, lo) else w end as base from m),
  up as (update pay_run_lines l set amount = round(c.base * r.employer_rate, 2) - coalesce((c.pr).er, 0), inputs = l.inputs || jsonb_build_object('wage', c.base, 'grant', c.g1),
           explanation = format('TRS Public Education Employer contribution, district share: %s%% of %s%s (TRS of Texas, %s, %s).', trim_scale(r.employer_rate * 100), to_char(c.base, 'FM$999,990.00'), case when c.base < c.w then ', which is the state minimum for this job' else ' of TRS pay this month' end, r.source_ref, r.source_id)
         from c where l.run = p_run and l.person = c.person and l.code = 'TRS_ER')
  insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
    select p_run, x.person, 'employer', x.code, x.due - x.had, jsonb_build_object('rate', x.rate, 'wage', x.on_, 'source', r.source_id), format('%s: %s%% of %s (TRS of Texas, %s).', x.name, trim_scale(x.rate * 100), to_char(x.on_, 'FM$999,990.00'), r.source_id)
      from (select c.person, v.code, v.rate, v.on_, v.name, round(v.on_ * v.rate, 2) as due, coalesce(v.had, 0) as had from c cross join lateral (values
              ('TRS_NEW', r.state_rate, case when fresh then w else 0 end, 'TRS for a new member''s first 90 days, paid by the district in the state''s place', (pr).nw),
              ('TRS_SM', r.state_rate, case when fresh or lo is null then 0 else greatest(w - greatest(lo, g), 0) end, 'TRS statutory minimum, on pay above the state minimum' || case when g > lo then ' and the grant''s part' else '' end, (pr).sm),
              ('TRS_GRANT', r.state_rate, case when fresh then 0 else g end, 'TRS on pay from federal funds or private grants', (pr).gs),
              ('TRS_GRANT_CARE', r.federal_care_rate, g, 'TRS-Care on pay from federal funds or private grants', (pr).gc)) v(code, rate, on_, name, had)) x where x.due <> x.had;
  -- working retirees
  with t as materialized (select t.person, t.over_limit, t.care_enrolled, coalesce(sum(l.amount) filter (where e.trs_creditable), 0) as pay from trs_people t join payroll_people pp on pp.person = t.person and pp.trs_eligible is not true join pay_run_lines l on l.run = p_run and l.person = t.person and l.kind = 'earning' left join earning_codes e on e.code = l.code
                           where t.retired_on >= date '2005-09-01' and (p_person is null or t.person = p_person) group by 1, 2, 3),
  sur as (insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
            select p_run, person, 'employer', 'TRS_SUR', round(pay * r.pension_surcharge_rate, 2), jsonb_build_object('rate', r.pension_surcharge_rate, 'wage', pay, 'source', r.source_id), format('TRS pension surcharge for a retiree over the monthly limit: %s%% of %s (%s).', trim_scale(r.pension_surcharge_rate * 100), to_char(pay, 'FM$999,990.00'), r.source_ref) from t where over_limit and pay > 0
            union all select p_run, person, 'employer', 'TRS_CARE_SUR', r.care_surcharge_monthly, jsonb_build_object('source', r.source_id), format('TRS-Care surcharge for a retiree over the monthly limit, once a month (%s). If another TRS employer paid this retiree too, each owes an equal part; correct it with TRS.', r.source_ref) from t
             where over_limit and care_enrolled and not exists (select 1 from pay_run_lines l join pay_runs x on x.id = l.run where l.person = t.person and l.code = 'TRS_CARE_SUR' and x.status = 'Released' and x.id <> p_run and date_trunc('month', x.pay_date) = m0))
  insert into pay_run_exceptions (run, person, kind, blocking, message)
    select p_run, t.person, 'retiree_hours', false, format('This TRS retiree has %s hours in %s. Over 92 in a month, the district owes TRS surcharges. If that is right, turn on "Over the monthly limit" in their TRS details and build the run again.', trim_scale(h.hrs), to_char(worked, 'FMMonth'))
      from t join lateral (select sum(regular_hours + overtime_hours) as hrs from pay_hours where person = t.person and status = 'Approved' and not premium and week_end >= worked and week_end < worked + interval '1 month') h on h.hrs > 92 where not t.over_limit;
end $$;

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare d text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int := (length(d) - length(replace(d, p_from, ''))) / length(p_from);
begin
  if n <> p_times then raise exception '0608: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(d, p_from, p_to);
end $$;
do $do$ declare f regprocedure; begin
  select oid::regprocedure into f from pg_proc where proname = '_payroll_build' and pronargs = 2 and pronamespace = 'public'::regnamespace;
  perform pg_temp.swap(f, 'declare r pay_runs; g pay_groups;', 'declare ntrs int; r pay_runs; g pay_groups;');
  perform pg_temp.swap(f, $$  if trs_lines and p_person is null then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'trs_not_figured', false,
      format('TRS: the member, member TRS-Care, Public Education Employer and district TRS-Care contributions are figured (TRS of Texas, %s). Not figured here: '
             'the statutory minimum on pay above the state minimum salary, the district''s payment for a new member''s first 90 days, contributions on '
             'federal or private grant pay, and the surcharges for working retirees. Check them on the TRS report.', trs.source_ref));
  end if;$$, $$  if trs.school_year is not null then perform _trs_shares(p_run, p_person, r.pay_date, trs.school_year); end if;
  if trs_lines and p_person is null then
    ntrs := (select count(distinct l.person) from pay_run_lines l where l.run = p_run and l.code = 'TRS' and not exists (select 1 from trs_people t where t.person = l.person));
    if ntrs > 0 then
      insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'trs_not_figured', false,
        format('%s TRS members have no TRS details yet. For them the member, TRS-Care and district shares are figured (TRS of Texas, %s), but not the statutory minimum above the state minimum salary '
               'or a new member''s first 90 days. Fill in their TRS details, then build the run again.', ntrs, trs.source_ref));
    end if;
  end if;$$);
end $do$;

-- ===== what TRS asks about each person =====
-- Up to 5,000 at once, so a district can paste the whole list from its old system. A row that can't be used says why.
create function save_trs_people(p_rows jsonb) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare a jsonb := authorize('payroll.setup', 'payroll'); x jsonb; who uuid; n int := 0; bad jsonb := '[]'; why text; me uuid := current_person_id(); k text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) not between 1 and 5000 then return refuse('payroll.setup', 'Send between 1 and 5,000 people at a time. Split a longer list.'); end if;
  -- the demo takes no one's own file (0548): a few people typed or pasted are fine, a district's list is not
  if demo_files_closed() and jsonb_array_length(p_rows) > 20 then return _demo_files_say(); end if;
  for x in select * from jsonb_array_elements(p_rows) loop
    who := null; why := null;
    select person into who from payroll_people where person::text = x ->> 'person' or employee_id = trim(x ->> 'employee_id') limit 1;
    if who is null then why := 'Not on the payroll list.'; elsif who = me then why := 'Someone else sets your own.'; end if;
    if why is null then
      begin
        insert into trs_people as t (person, position_code, employment_type, starts, contract_from, contract_to, full_time_hours, hours_week, short_week, state_minimum, first_day, retired_on, care_enrolled, over_limit, changed_by)
          values (who, nullif(lpad(trim(x ->> 'position_code'), 2, '0'), ''), nullif(upper(trim(x ->> 'employment_type')), ''), nullif(x ->> 'starts', '')::date, nullif(x ->> 'contract_from', '')::date, nullif(x ->> 'contract_to', '')::date, nullif(x ->> 'full_time_hours', '')::int, nullif(x ->> 'hours_week', '')::numeric,
                  coalesce((x ->> 'short_week')::boolean, false), nullif(x ->> 'state_minimum', '')::numeric, nullif(x ->> 'first_day', '')::date, nullif(x ->> 'retired_on', '')::date, coalesce((x ->> 'care_enrolled')::boolean, false), coalesce((x ->> 'over_limit')::boolean, false), me)
        on conflict (org_id, person) do update set position_code = excluded.position_code, employment_type = excluded.employment_type, starts = excluded.starts, contract_from = excluded.contract_from, contract_to = excluded.contract_to, full_time_hours = excluded.full_time_hours, hours_week = excluded.hours_week,
          short_week = excluded.short_week, state_minimum = excluded.state_minimum, first_day = excluded.first_day, retired_on = excluded.retired_on, care_enrolled = excluded.care_enrolled, over_limit = excluded.over_limit, changed_by = me, changed_at = now();
        n := n + 1;
      exception when others then why := 'One of its values does not fit: a position code is 01 to 07 or 09, a type is S, P, F or M, dates are year-month-day.'; end;
    end if;
    if why is not null and jsonb_array_length(bad) < 100 then bad := bad || jsonb_build_object('row', coalesce(x ->> 'employee_id', x ->> 'person'), 'why', why); end if;
  end loop;
  perform write_audit('payroll.setup', 'Allowed', format('TRS details saved for %s people, %s rows not used', n, jsonb_array_length(p_rows) - n));
  return a || jsonb_build_object('done', n, 'left', bad, 'left_count', jsonb_array_length(p_rows) - n);
end $$;

create function set_trs_month(p_person uuid, p_month date, p_days int, p_hours int default null, p_zero_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('payroll.setup', 'payroll', null, array[p_person]);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_days is null or p_days not between 0 and 31 or coalesce(p_hours, 0) not between 0 and 744 or p_days = 0 and coalesce(p_zero_reason, '') not in ('A', 'C', 'F', 'L') then return refuse('payroll.setup', 'Days are 0 to 31. When they are 0, TRS needs the reason: accrued pay, off months, final pay or unpaid leave.'); end if;
  insert into trs_months (person, month, days, hours, zero_reason, set_by) values (p_person, date_trunc('month', p_month)::date, p_days, p_hours, case when p_days = 0 then p_zero_reason end, current_person_id())
    on conflict (org_id, person, month) do update set days = excluded.days, hours = excluded.hours, zero_reason = excluded.zero_reason, set_by = excluded.set_by, set_at = now();
  perform write_audit('payroll.setup', 'Allowed', format('TRS days for %s in %s: %s', p_person, to_char(p_month, 'YYYY-MM'), p_days));
  return a;
end $$;

-- ===== the month =====
create function _trs_month_rows(p_month date) returns table (person uuid, name text, employee_id text, retiree boolean, gross numeric, eligible numeric, member numeric, member_care numeric, re_care numeric, grant_pay numeric, grant_share numeric, grant_care numeric, new_member numeric, employer numeric,
  state_minimum numeric, statutory numeric, pension_sur numeric, care_sur numeric, position_code text, employment_type text, hours_worked int, hours_scheduled int, days int, zero_reason text, ended date)
language sql stable security definer set search_path = public set jit = off as $$
  with b as (select date_trunc('month', p_month)::date as d1, (date_trunc('month', p_month) + interval '1 month')::date as d2),
  ln as materialized (select l.* from pay_run_lines l join pay_runs x on x.id = l.run, b where x.status = 'Released' and x.pay_date >= b.d1 and x.pay_date < b.d2 and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')),
  s as (select l.person, coalesce(sum(l.amount) filter (where l.kind = 'earning'), 0) as gross, coalesce(sum((l.inputs ->> 'wage')::numeric) filter (where l.code = 'TRS'), 0) as elig, coalesce(sum(l.amount) filter (where l.code = 'TRS'), 0) as mem, coalesce(sum(l.amount) filter (where l.code = 'TRS_CARE'), 0) as mc,
               coalesce(sum(l.amount) filter (where l.code = 'TRS_CARE_ER'), 0) as rc, coalesce(sum((l.inputs ->> 'grant')::numeric) filter (where l.code = 'TRS_ER'), 0) as gp, coalesce(sum(l.amount) filter (where l.code = 'TRS_GRANT'), 0) as gs, coalesce(sum(l.amount) filter (where l.code = 'TRS_GRANT_CARE'), 0) as gc,
               coalesce(sum(l.amount) filter (where l.code = 'TRS_NEW'), 0) as nm, coalesce(sum(l.amount) filter (where l.code = 'TRS_ER'), 0) as er, coalesce(sum(l.amount) filter (where l.code = 'TRS_SM'), 0) as sm, coalesce(sum(l.amount) filter (where l.code = 'TRS_SUR'), 0) as ps, coalesce(sum(l.amount) filter (where l.code = 'TRS_CARE_SUR'), 0) as cs
          from ln l group by 1),
  h as (select h.person, sum(h.regular_hours + h.overtime_hours) as hrs from pay_hours h, b where h.status = 'Approved' and not h.premium and h.week_end >= b.d1 and h.week_end < b.d2 group by 1),
  -- school days in the month: on the person's own calendar where there is one, and otherwise its weekdays
  cal as (select distinct code from payroll_calendars),
  k as materialized (select c.code, array_agg(distinct x) as days from payroll_calendars c cross join lateral unnest(c.days) x, b where x >= b.d1 and x < b.d2 group by 1
                     union all select null, array_agg(g::date) from b, generate_series(b.d1, b.d2 - 1, interval '1 day') g where extract(isodow from g) < 6),
  dk as (select l.person, sum(l.amount) as amt from ln l where l.code = 'DOCK' group by 1),
  dy as (select w.person, case when w.starts <= b.d1 is not false and w.ends is null then coalesce(cardinality(k.days), 0) else (select count(*) from unnest(k.days) x where x >= coalesce(w.starts, x) and x <= coalesce(w.ends, x)) end
                          + coalesce(round(dk.amt / nullif(w.daily_rate, 0)), 0) as n, w.pay_type, w.status, w.ends
           from payroll_people w cross join b left join cal on cal.code = w.calendar left join k on k.code is not distinct from cal.code left join dk on dk.person = w.person where w.person in (select person from s))
  select s.person, p.full_name, w.employee_id, w.trs_eligible is not true and t.retired_on is not null, s.gross, s.elig, s.mem, s.mc, s.rc, s.gp, s.gs, s.gc, s.nm, s.er, case when s.elig > 0 and s.nm = 0 then coalesce(t.state_minimum, 0) else 0 end, s.sm, s.ps, s.cs, t.position_code, t.employment_type,
         case when t.employment_type = 'S' and w.trs_eligible then 0 when m.hours is not null then m.hours when dy.pay_type = 'Hourly' then least(coalesce(round(h.hrs), 0), 999)::int else 0 end,
         case when t.employment_type = 'S' or dy.pay_type = 'Hourly' or m.hours is not null then 0 else least(coalesce(round(t.hours_week), 40), 99)::int end,
         coalesce(m.days, greatest(dy.n, 0))::int, case when coalesce(m.days, greatest(dy.n, 0)) = 0 then coalesce(m.zero_reason, case when dy.status = 'Ended' then 'F' when dy.pay_type = 'Hourly' then 'A' else 'C' end) end, w.ends
    from s join people p on p.id = s.person left join payroll_people w on w.person = s.person left join trs_people t on t.person = s.person left join h on h.person = s.person left join dy on dy.person = s.person left join b on true left join trs_months m on m.person = s.person and m.month = b.d1
   where w.trs_eligible or t.retired_on is not null
$$;

create function trs_month(p_month date, p_q text default null, p_only_gaps boolean default false, p_offset int default 0) returns jsonb language plpgsql stable security definer set search_path = public set jit = off set statement_timeout = '30s' as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return (with r as materialized (select x.*, concat_ws(' ', case when x.position_code is null then 'No position code.' end, case when x.employment_type is null then 'No employment type.' end,
                 case when _numbers_mode() <> 'off' and not exists (select 1 from locked_numbers n where n.person = x.person and n.kind = 'tax' and n.status = 'Verified') then 'No verified Social Security number.' end,
                 case when _numbers_mode() <> 'off' and not exists (select 1 from locked_numbers n where n.person = x.person and n.kind = 'facts' and n.status in ('Entered', 'Verified')) then 'No legal name and birth date.' end) as gap from _trs_month_rows(p_month) x),
     f as (select * from r where (nullif(trim(p_q), '') is null or name ilike '%' || trim(p_q) || '%' or employee_id = trim(p_q)) and (not p_only_gaps or gap <> ''))
    select jsonb_build_object('allowed', true, 'month', date_trunc('month', p_month)::date, 'mode', _numbers_mode(), 'people', (select count(*) from r where not retiree), 'retirees', (select count(*) from r where retiree), 'gaps', (select count(*) from r where gap <> ''), 'total', (select count(*) from f),
      'sums', (select jsonb_build_object('eligible', coalesce(sum(eligible), 0), 'member', coalesce(sum(member), 0), 'member_care', coalesce(sum(member_care), 0), 're_care', coalesce(sum(re_care), 0), 'employer', coalesce(sum(employer), 0), 'new_member', coalesce(sum(new_member), 0), 'statutory', coalesce(sum(statutory), 0),
                 'grant_pay', coalesce(sum(grant_pay), 0), 'grant_share', coalesce(sum(grant_share), 0), 'grant_care', coalesce(sum(grant_care), 0), 'pension_sur', coalesce(sum(pension_sur), 0), 'care_sur', coalesce(sum(care_sur), 0),
                 'owed', coalesce(sum(member + member_care + re_care + employer + new_member + statutory + grant_share + grant_care + pension_sur + care_sur), 0)) from r),
      'rows', (select coalesce(jsonb_agg(to_jsonb(q)), '[]') from (select * from f order by gap = '', name, person limit 50 offset greatest(coalesce(p_offset, 0), 0)) q),
      'waiting', (select count(*) from pay_runs where status <> 'Released' and date_trunc('month', pay_date) = date_trunc('month', p_month)),
      'files', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'kind', kind, 'name', name, 'lines', lines, 'total', total, 'at', made_at, 'by', _payroll_name(made_by)) order by made_at desc), '[]') from number_files where kind like 'TRS%' and source = to_char(p_month, 'YYYY-MM'))));
end $$;

create function trs_person(p_person uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return jsonb_build_object('allowed', true, 'person', p_person, 'name', _payroll_name(p_person), 'details', (select to_jsonb(t) - 'org_id' - 'changed_by' from trs_people t where t.person = p_person), 'starts', (select starts from payroll_people where person = p_person));
end $$;

-- RP: regular payroll. ED: new people, changed jobs, people who left. ER: working retirees.
create function make_trs_file(p_report text, p_month date, p_again text default null) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '90s' set jit = off set work_mem = '64MB' as $$
declare a jsonb; f district_filing; why text; nl text := chr(13) || chr(10); txt text; left_ jsonb; n int; total numeric; head text; m0 date := date_trunc('month', p_month)::date; src text := to_char(p_month, 'YYYY-MM'); s record; ss text; body text; n2 int;
begin
  a := _file_stop('payroll.file.make', 'payroll');
  if a is not null then return a; end if;
  if coalesce(p_report, '') not in ('RP', 'ED', 'ER') or p_month is null then return refuse('payroll.file.make', 'Choose the regular payroll, employee data or retiree report, and a month.'); end if;
  select * into f from district_filing;
  if f.trs_number is null then return refuse('payroll.file.make', 'The district''s TRS employer number is not set. The chief over Finance adds it to the district''s details.'); end if;
  why := _made_before('TRS ' || p_report, src);
  if why is not null and coalesce(trim(p_again), '') = '' then return refuse('payroll.file.make', why) || '{"again": true}'; end if;
  ss := case when coalesce(_setting('payroll_social_security') #>> '{}', '') = 'participating' then 'Y' else 'M' end;
  drop table if exists pg_temp.tr_;
  create temp table tr_ on commit drop as
    with who as (select x.person from _trs_month_rows(m0) x where p_report <> 'ED' and x.retiree = (p_report = 'ER')
                 union select t.person from trs_people t join payroll_people w on w.person = t.person where p_report = 'ED' and t.retired_on is null and (t.reported_at is null or t.reported_month = m0 or t.changed_at > t.reported_at or date_trunc('month', w.ends) = m0)),
         t as (select * from _open_numbers('tax', 'person', (select array_agg(person) from who))), c as (select * from _open_numbers('facts', 'person', (select array_agg(person) from who)))
    select who.person, p.full_name, t.d ->> 'number' as ssn, c.d as c, x.position_code, x.employment_type, x.starts, x.contract_from, x.contract_to, x.full_time_hours, x.short_week, x.first_day,
           case when t.status is distinct from 'Verified' then 'No verified Social Security number.' when c.d is null or c.d ->> 'born' is null or c.d ->> 'sex' is null then 'TRS needs the legal name, birth date and M or F.' when x.position_code is null or x.employment_type is null then 'No TRS position code or employment type.'
                when p_report = 'ED' and (coalesce(x.starts, w.starts) is null or x.contract_from is null or x.contract_to is null) then 'TRS needs the start date and the contract''s first and last day.' end as why,
           (t.d ->> 'number') || to_char((c.d ->> 'born')::date, 'MMDDYYYY') || (c.d ->> 'sex') || _fw(c.d ->> 'last', 30) || _fw(c.d ->> 'first', 25) || _fw(c.d ->> 'middle', 25) || _fw(replace(c.d ->> 'suffix', '.', ''), 4) as id,
           w.starts as hired, w.ends, w.status as wstatus, w.pay_type, w.hourly_rate, w.trs_eligible
      from who join people p on p.id = who.person left join trs_people x on x.person = who.person left join payroll_people w on w.person = who.person left join t on t.owner = who.person left join c on c.owner = who.person;
  select coalesce(jsonb_agg(jsonb_build_object('name', full_name, 'why', tr_.why) order by full_name), '[]') into left_ from tr_ where tr_.why is not null;
  select count(*) into n from tr_ where tr_.why is null;
  if n = 0 then return refuse('payroll.file.make', case when jsonb_array_length(left_) > 0 then 'No one on this report has everything TRS asks for. Fill in what is missing first.' else 'No one belongs on that report for that month. Nothing was made.' end) || jsonb_build_object('left_out', left_); end if;
  if p_report = 'RP' then
    select string_agg('RP20' || t.id || x.position_code || lpad(x.hours_worked::text, 3, '0') || lpad(x.hours_scheduled::text, 2, '0') || lpad(x.days::text, 2, '0') || coalesce(x.zero_reason, ' ') || _fz(x.eligible, 9) || repeat('0', 9) || _fz(x.gross, 9) || _fz(x.member, 9) || _fz(x.member_care, 9) || _fz(x.re_care, 9) || repeat('0', 9) || ' '
             || _fz(x.grant_pay, 9) || _fz(x.grant_share, 9) || _fz(x.grant_care, 9) || _fz(x.new_member, 9) || _fz(x.employer, 9) || _fz(x.state_minimum, 9) || _fz(x.statutory, 9), nl order by t.id),
           sum(x.eligible) as e, sum(x.gross) as g, sum(x.member) as m, sum(x.member_care) as mc, sum(x.re_care) as rc, sum(x.grant_pay) as gp, sum(x.grant_share) as gs, sum(x.grant_care) as gc, sum(x.new_member) as nm, sum(x.employer) as er, sum(x.state_minimum) as sm, sum(x.statutory) as st
      into s from tr_ t join _trs_month_rows(m0) x on x.person = t.person where t.why is null;
    head := lpad(f.trs_number, 4, '0') || to_char(m0, 'MMYYYY') || lpad(n::text, 6, '0') || _fz(s.e, 11) || repeat('0', 11) || _fz(s.g, 11) || _fz(s.m, 11) || _fz(s.mc, 11) || _fz(s.rc, 11) || repeat('0', 11) || _fz(s.gp, 11) || _fz(s.gs, 11) || _fz(s.gc, 11) || _fz(s.nm, 11) || _fz(s.er, 11) || _fz(s.sm, 11) || _fz(s.st, 11)
      || repeat(' ' || repeat('0', 11), 6) || repeat('0', 11) || repeat(' ' || repeat('0', 11), 7);
    txt := head || nl || s.string_agg || nl; total := s.m + s.mc + s.rc + s.er + s.nm + s.st + s.gs + s.gc;
  elsif p_report = 'ER' then
    select string_agg('ER20' || t.id || x.position_code || case x.employment_type when 'S' then 'S' when 'F' then 'F' else 'H' end || lpad((case when x.hours_worked = 0 then least(round(x.hours_scheduled * x.days / 5.0), 999)::int else x.hours_worked end)::text, 3, '0') || lpad(x.days::text, 2, '0') || coalesce(x.zero_reason, ' ') || _fz(x.gross, 9) || _fz(x.pension_sur, 9) || _fz(x.care_sur, 9)
             || to_char(greatest(m0, coalesce(t.starts, t.hired, m0)), 'MMDDYYYY') || to_char(least((m0 + interval '1 month')::date - 1, coalesce(t.ends, date '9999-01-01')), 'MMDDYYYY') || 'N', nl order by t.id), sum(x.gross) as g, sum(x.pension_sur) as p, sum(x.care_sur) as c
      into s from tr_ t join _trs_month_rows(m0) x on x.person = t.person where t.why is null;
    txt := lpad(f.trs_number, 4, '0') || to_char(m0, 'MMYYYY') || lpad(n::text, 6, '0') || _fz(s.g, 11) || _fz(s.p, 11) || _fz(s.c, 11) || repeat(' ' || repeat('0', 11), 3) || nl || s.string_agg || nl; total := s.p + s.c;
  else
    select string_agg(l, nl order by id, k), count(*) into body, n2 from (
      select t.id, 1 as k, 'ED20' || t.id || _fw(c ->> 'street', 50) || _fw(c ->> 'street2', 50) || repeat(' ', 50) || _fw(c ->> 'city', 20) || upper(c ->> 'state') || left(_digits(c ->> 'zip'), 5) || rpad(substr(_digits(c ->> 'zip'), 6), 4) || repeat(' ', 20) || 'USA ' || repeat(' ', 10) || repeat(' ', 100) || repeat(' ', 10) as l from tr_ t where t.why is null
      union all select t.id, 2, 'ED40' || t.id || case when t.trs_eligible then 'Y' else 'N' end || 'N' || to_char(coalesce(t.starts, t.hired), 'MMDDYYYY') || to_char(t.contract_from, 'MMDDYYYY') || to_char(t.contract_to, 'MMDDYYYY') || t.position_code || lpad(coalesce(t.full_time_hours, 40)::text, 2, '0') || t.employment_type || ' ' || ss
             || case when t.pay_type = 'Hourly' then 'H' || _fz(t.hourly_rate, 5) else 'S00000' end || case when t.short_week then 'Y' else 'N' end || ' ' || repeat('0', 8) || ' ' from tr_ t where t.why is null
      union all select t.id, 3, 'ED90' || t.id || to_char(t.ends, 'MMDDYYYY') || 'E' || to_char(m0, 'MMYYYY') || repeat('0', 9) from tr_ t where t.why is null and t.wstatus = 'Ended' and date_trunc('month', t.ends) = m0) q;
    txt := lpad(f.trs_number, 4, '0') || to_char(m0, 'MMYYYY') || lpad(n2::text, 9, '0') || nl || body || nl; n := n2;
    update trs_people set reported_month = m0, reported_at = now() where person in (select t.person from tr_ t where t.why is null);
  end if;
  return _log_file('TRS ' || p_report, src, lower(p_report) || '_' || lpad(f.trs_number, 4, '0') || '_' || to_char(m0, 'MMYYYY') || '.txt', txt, n, total, left_, p_again)
    || jsonb_build_object('note', 'Upload it in TRS''s own reporting site and clear what it flags there. ' || case when jsonb_array_length(left_) > 0 then 'The people left out are still owed for, so add them before the report closes.' else 'Its total should match what is owed on the What is owed list.' end);
end $$;

-- Pay screens called every TRS share by its short code. Say what each is.
create function pay_code_names() returns jsonb language sql stable security definer set search_path = public as $$
  select '{"FIT":"Federal income tax","SS":"Social Security","SS_ER":"Social Security, district","MED":"Medicare","MED_ER":"Medicare, district","TRS":"TRS, member","TRS_CARE":"TRS-Care, member","TRS_ER":"TRS, district","TRS_CARE_ER":"TRS-Care, district","TRS_NEW":"TRS, new member''s first 90 days","TRS_SM":"TRS, statutory minimum","TRS_GRANT":"TRS, grant pay","TRS_GRANT_CARE":"TRS-Care, grant pay","TRS_SUR":"TRS, retiree surcharge","TRS_CARE_SUR":"TRS-Care, retiree surcharge"}'::jsonb
         || coalesce((select jsonb_object_agg(code, name) from deduction_codes where org_id = current_org()), '{}') || coalesce((select jsonb_object_agg(code, name) from earning_codes where org_id = current_org()), '{}')
$$;

select _hand_functions_to_app();
