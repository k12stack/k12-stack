-- Demo district: the Energy Stack, phase 1. Synthetic only; never run in a real district.
-- Run after demo.sql (it uses the demo campuses, the demo power vendor and a demo account code).
-- Everything here is SAMPLE DATA from a simulator: every meter's source is 'simulated', so every screen labels it.
-- Shows: six campuses with a year of bills and five weeks of hourly readings; two campuses left running overnight,
-- one running weekends like weekdays, a water meter flowing all night, a meter that went silent, and a bill well above
-- its usual; four gas bills that have stopped coming, a late fee, and a bill document waiting to be keyed (phase 2).
-- The detectors then run, so the command center opens on a ranked list.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  mgr uuid := 'de000000-0000-0000-0000-000000000001';
  spec uuid := 'de000000-0000-0000-0000-000000000002';
  tz text := 'America/Chicago';
  pw uuid; wa uuid; c record; s uuid; a uuid; m uuid; n int; base numeric;
begin
  perform set_config('k12.org', t::text, true);
  insert into org_units (id, name, kind, reports_to, org_id) values ('energy', 'Energy Management', 'department', 'coo', t) on conflict do nothing;
  insert into department_stacks (department_id, stack_id, org_id) values ('energy', 'energy', t) on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'energy') on conflict do nothing;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (mgr, 'Avery Nolan', 'Energy Manager', 3, 'avery.nolan@demo.example', true, t),
    (spec, 'Jordan Vale', 'Energy Specialist', 2, 'jordan.vale@demo.example', true, t)
  on conflict (id) do nothing;
  update org_units set head_person = mgr where org_id = t and id = 'energy';
  insert into role_assignments (person_id, department_id, role, org_id) values (mgr, 'energy', 'Director', t), (spec, 'energy', 'Specialist', t)
  on conflict (person_id, department_id) do nothing;
  update authority_rules set department = 'energy' where org_id = t and action like 'energy.%' and role_min is not null;

  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('energy_manager', 'Energy Management Stack', 'Open the command center: the problems worth your time, ranked, with the evidence behind each.', mgr, 95, 'energy', 'Energy Manager', true),
    ('energy_specialist', 'Energy Management Stack', 'Work the exception list, enter bills and load meter data.', spec, 96, 'energy', 'Energy Specialist', false)
  on conflict (key) do nothing;

  if exists (select 1 from utility_accounts where org_id = t) then return; end if;

  insert into utility_providers (name, commodities, vendor_key, org_id) values ('Texas Gridline Energy (demo)', '{electricity}', 'V-POWER', t) returning id into pw;
  insert into utility_providers (name, commodities, org_id) values ('Demo City Water (demo)', '{water}', t) returning id into wa;

  n := 0;
  for c in select r.id, r.key, x.sqft, x.yr, x.kids, x.base from records r
             join (values ('RBE', 78000, 1998, 610, 55), ('LMS', 142000, 2006, 980, 95), ('FHS', 310000, 2012, 2400, 210),
                          ('CCE', 74000, 1987, 540, 50), ('OPM', 136000, 2001, 890, 90), ('PGE', 81000, 2016, 650, 48)) x(key, sqft, yr, kids, base) on x.key = r.key
            where r.org_id = t and r.kind = 'location' order by r.key loop
    n := n + 1;
    insert into energy_sites (location, name, floor_area_sqft, year_built, students, org_id) values (c.id, 'Main building', c.sqft, c.yr, c.kids, t) returning id into s;
    insert into utility_accounts (provider, account_number, commodity, service_address, rate_name, ledger_account, org_id)
      values (pw, 'TGE-10' || n, 'electricity', c.key || ' campus (demo)', 'Large general service (demo)', 'UTIL', t) returning id into a;
    insert into meters (account, meter_number, name, unit, interval_minutes, source, installed_on, org_id)
      values (a, 'E-' || c.key, 'Main electric service', 'kWh', 60, 'simulated', current_date - 2000, t) returning id into m;
    insert into meter_sites (meter, site, share, org_id) values (m, s, 1, t);

    -- Five weeks of hourly kWh. Weekday days run at the campus's base load times about four; nights and weekends near base.
    -- The injected problems: FHS and CCE run high overnight for the last week; OPM runs weekends like weekdays;
    -- LMS stopped reporting 20 hours ago. A small repeatable wobble stands in for weather; nothing is random.
    insert into meter_readings (meter, at, value, demand, quality, org_id)
    select m, h at time zone tz,
           round((c.base * (case
             when c.key in ('FHS', 'CCE') and extract(hour from h) < 5 and h::date > (now() at time zone tz)::date - 7 then 2.6
             when (extract(isodow from h) < 6 or c.key = 'OPM') and extract(hour from h) between 7 and 16 then 4.0
             when extract(isodow from h) < 6 and extract(hour from h) in (6, 17) then 2.2
             else 1.0 end) * (0.94 + (abs(hashtext(c.key || h::text)) % 13) / 100.0))::numeric, 1),
           null, 'measured', t
      from generate_series(date_trunc('hour', now() at time zone tz) - interval '35 days', date_trunc('hour', now() at time zone tz) - interval '1 hour', interval '1 hour') h
     where not (c.key = 'LMS' and h > (now() at time zone tz) - interval '20 hours');
    update meter_readings set demand = round(value * 1.15) where meter = m;

    -- Twelve months of bills at about eleven cents a unit. Riverbend's latest is well above its usual.
    insert into utility_bills (account, meter, invoice_number, period_start, period_end, usage, demand, amount, due_on, source, status, entered_by, entered_at, org_id)
    select a, m, 'TGE-' || c.key || '-' || lpad((13 - k)::text, 2, '0'), pe - 29, pe, u, round(c.base * 4.6),
           round((u * 0.11 * case when c.key = 'RBE' and k = 1 then 1.42 else 1 end)::numeric, 2), pe + 21, 'simulated', 'Received', spec, pe + interval '4 days', t
      from (select k, (current_date - 5 - 30 * (k - 1)) pe, round(c.base * 24 * 30 * 1.75 * (1 + 0.18 * sin(k * 0.52))) u from generate_series(1, 12) k) q;
    -- The latest bill's use is what the meter recorded for the same days, so the bill and the meter agree.
    update utility_bills b set usage = q.u, amount = round((q.u * 0.11 * case when c.key = 'RBE' then 1.42 else 1 end)::numeric, 2)
      from (select round(sum(value)) u from meter_readings r where r.meter = m and r.at >= ((current_date - 34)::timestamp at time zone tz) and r.at < ((current_date - 4)::timestamp at time zone tz)) q
     where b.account = a and b.period_end = current_date - 5 and q.u > 0;
  end loop;

  -- Pecan Grove's water meter: a steady flow all night for the last week, where it used to drop to almost nothing.
  select e.id into s from energy_sites e join records r on r.id = e.location where e.org_id = t and r.key = 'PGE';
  insert into utility_accounts (provider, account_number, commodity, service_address, org_id) values (wa, 'DCW-2207', 'water', 'PGE campus (demo)', t) returning id into a;
  insert into meters (account, meter_number, name, unit, interval_minutes, source, org_id) values (a, 'W-PGE', 'Domestic water', 'gal', 60, 'simulated', t) returning id into m;
  insert into meter_sites (meter, site, share, org_id) values (m, s, 1, t);
  insert into meter_readings (meter, at, value, quality, org_id)
  select m, h at time zone tz,
         round((case when extract(isodow from h) < 6 and extract(hour from h) between 7 and 16 then 420 else 12 end
                + case when h::date > (now() at time zone tz)::date - 7 then 260 else 0 end) * (0.95 + (abs(hashtext('w' || h::text)) % 11) / 100.0)::numeric, 0), 'measured', t
    from generate_series(date_trunc('hour', now() at time zone tz) - interval '35 days', date_trunc('hour', now() at time zone tz) - interval '1 hour', interval '1 hour') h;
  insert into utility_bills (account, meter, invoice_number, period_start, period_end, usage, amount, due_on, source, entered_by, entered_at, org_id)
  select a, m, 'DCW-' || to_char(pe, 'YYMMDD'), pe - 29, pe, 118000, 1062.00, pe + 20, 'simulated', spec, pe + interval '6 days', t
    from (select (current_date - 8 - 30 * (k - 1)) pe from generate_series(1, 6) k) q;

  -- Phase 2. Four gas accounts whose bills have stopped coming; a late fee on Founders High's latest electric bill;
  -- and one bill document waiting to be keyed.
  if to_regclass('utility_bill_intake') is not null then
    insert into utility_providers (name, commodities, org_id) values ('Lone Star Gas (demo)', '{natural_gas}', t) returning id into pw;
    n := 0;
    for c in select r.key from records r where r.org_id = t and r.kind = 'location' and r.key in ('CCE', 'LMS', 'OPM', 'PGE') order by r.key loop
      n := n + 1;
      insert into utility_accounts (provider, account_number, commodity, service_address, org_id) values (pw, 'LSG-40' || n, 'natural_gas', c.key || ' campus (demo)', t) returning id into a;
      insert into utility_bills (account, invoice_number, period_start, period_end, usage, amount, due_on, source, entered_by, entered_at, org_id)
      select a, 'LSG-' || c.key || '-' || k, pe - 29, pe, 900 + 60 * k, round(((900 + 60 * k) * 0.92)::numeric, 2), pe + 20, 'simulated', spec, pe + interval '5 days', t
        from (select k, (current_date - 44 - 4 * n - 30 * (k - 1)) pe from generate_series(1, 6) k) q;
    end loop;
    insert into utility_bill_lines (bill, kind, description, amount, org_id)
    select b.id, x.kind, x.d, case x.kind when 'late_fee' then 187.40 when 'demand' then round(b.amount * 0.22, 2) when 'tax' then 0 else b.amount - 187.40 - round(b.amount * 0.22, 2) end, t
      from utility_bills b join utility_accounts ac on ac.id = b.account join meters mm on mm.account = ac.id
      cross join (values ('energy', 'Energy charge (demo)'), ('demand', 'Demand charge (demo)'), ('late_fee', 'Late payment charge (demo)')) x(kind, d)
     where b.org_id = t and mm.meter_number = 'E-FHS' and b.period_end = current_date - 5;
    insert into documents (id, title, kind, sha256, org_id) values ('de000000-0000-0000-0000-0000000000d1', 'Texas Gridline bill, Oak Park Middle (demo).pdf', 'utility_bill', encode(sha256('demo energy bill 1'::bytea), 'hex'), t)
    on conflict (id) do nothing;
    insert into utility_bill_intake (document, file_name, source, received_by, received_at, org_id)
      values ('de000000-0000-0000-0000-0000000000d1', 'Texas Gridline bill, Oak Park Middle (demo).pdf', 'upload', spec, now() - interval '1 day', t);
  end if;

  perform _energy_detect();
end $seed$;
