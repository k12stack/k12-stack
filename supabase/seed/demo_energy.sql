-- Demo district: the Energy Stack, phase 1. Synthetic only; never run in a real district.
-- Run after demo.sql (it uses the demo campuses, the demo power vendor and a demo account code).
-- Everything here is SAMPLE DATA from a simulator: every meter's source is 'simulated', so every screen labels it.
-- Shows: six campuses with a year of bills and five weeks of hourly readings; two campuses left running overnight,
-- one running weekends like weekdays, a water meter flowing all night, a meter that went silent, and a bill well above
-- its usual. The detectors then run, so the command center opens on a ranked list.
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
      values (pw, 'TGE-10' || n, 'electricity', c.key || ' campus (demo)', 'Large general service (demo)', null, t) returning id into a;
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
    select a, m, 'TGE-' || c.key || '-' || to_char(pe, 'YYMM'), pe - 29, pe, u, round(c.base * 4.6),
           round((u * 0.11 * case when c.key = 'RBE' and k = 1 then 1.42 else 1 end)::numeric, 2), pe + 21, 'simulated', 'Received', spec, pe + interval '4 days', t
      from (select k, (current_date - 5 - 30 * (k - 1)) pe, round(c.base * 24 * 30 * 1.75 * (1 + 0.18 * sin(k * 0.52))) u from generate_series(1, 12) k) q;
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
  select a, m, 'DCW-' || to_char(pe, 'YYMM'), pe - 29, pe, 118000, 1062.00, pe + 20, 'simulated', spec, pe + interval '6 days', t
    from (select (current_date - 8 - 30 * (k - 1)) pe from generate_series(1, 6) k) q;

  perform _energy_detect();
end $seed$;
