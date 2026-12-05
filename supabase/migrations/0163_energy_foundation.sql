-- 0163 Energy Stack, phase 1: the foundation and the command center (docs/work-orders/2026-12-05-energy.md).
-- Module `energy`, Energy Management department. The stack goes live in the catalog.
--
-- Providers, sites (a building's energy facts, on a location record), utility accounts, meters that can serve several
-- buildings, bills, interval readings with a quality flag, and exceptions: one row per problem found, scored and ranked,
-- so the Energy Manager is shown what needs attention instead of opening every campus.
--
-- Rules of the stack, set here:
--   * Monitor and recommend only. Nothing in this module writes to building equipment.
--   * Missing data is missing. No function fills a gap with a made-up value.
--   * A dollar figure on an exception is an ESTIMATE from the account's own billed rate, and is labelled so.
--   * Data from a simulator is marked `simulated` on the meter and "Sample data" on every screen that shows it.
--   * No emissions factor, tariff rule or incentive is written from memory; those are district-entered (later phases).
-- Unit conversions used for energy use intensity are physical constants: 1 kWh = 3.412 kBtu, 1 therm = 100 kBtu.

update stack_catalog set status = 'live' where app_id = 'energy';

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('energy.view',           'Clerk', null::int, 'Energy Management: see the command center, accounts, meters and bills'),
  ('energy.view',           null, 4, 'Chiefs and the superintendent see the command center'),
  ('energy.data.enter',     'Clerk', null, 'Energy Management: enter bills and load meter readings'),
  ('energy.setup',          'Manager', null, 'Energy Management: Manager and above set up providers, sites, accounts and meters'),
  ('energy.exception.work', 'Specialist', null, 'Energy Management: acknowledge, assign, resolve or dismiss an exception'),
  ('energy.detect.run',     'Specialist', null, 'Energy Management: run the detectors now')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'energy' where action like 'energy.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'energy');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Energy', v.label, v.value_type, 'department:energy'
  from organizations o, (values
  ('energy_overnight_rise_pct', '30'::jsonb, 'A district choice. No law sets it. Overnight use this far above the meter''s own recent normal raises an exception.', 'Overnight use above normal that raises an exception (%)', 'number'),
  ('energy_weekend_ratio_pct', '65'::jsonb, 'A district choice. No law sets it. Weekend use above this share of a weekday raises an exception.', 'Weekend use, as a share of a weekday, that raises an exception (%)', 'number'),
  ('energy_missing_hours', '6'::jsonb, 'A district choice. No law sets it. An interval meter silent for this long raises an exception.', 'Hours without a reading before a meter is reported silent', 'number'),
  ('energy_bill_jump_pct', '25'::jsonb, 'A district choice. No law sets it. A bill this far above the account''s own average cost per day raises an exception.', 'Bill increase that raises an exception (%)', 'number'),
  ('energy_min_exception_dollars', '50'::jsonb, 'A district choice. No law sets it. Problems estimated below this much a month are not raised.', 'Smallest estimated monthly cost worth an exception ($)', 'number')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ tables
create table utility_providers (
  id uuid primary key default gen_random_uuid(),
  name text not null, commodities text[] not null default '{}', phone text, website text,
  vendor_key text,                               -- the vendor record in Business and Finance this provider is paid as
  notes text
);
-- A building's energy facts. The building itself is a location record; this adds what energy needs to know about it.
create table energy_sites (
  id uuid primary key default gen_random_uuid(),
  location uuid not null references records(id), name text not null,
  floor_area_sqft numeric check (floor_area_sqft > 0), year_built int, students int, notes text
);
create table utility_accounts (
  id uuid primary key default gen_random_uuid(),
  provider uuid not null references utility_providers(id), account_number text not null,
  commodity text not null check (commodity in ('electricity', 'natural_gas', 'water', 'propane', 'steam', 'chilled_water', 'other')), other_label text,
  service_address text, rate_name text, expected_cycle_days int not null default 30 check (expected_cycle_days between 7 and 400),
  ledger_account text, status text not null default 'Active' check (status in ('Active', 'Closed')), notes text
);
create table meters (
  id uuid primary key default gen_random_uuid(),
  account uuid not null references utility_accounts(id), meter_number text not null, name text,
  unit text not null, multiplier numeric not null default 1 check (multiplier > 0),
  parent uuid references meters(id),             -- a submeter sits under the meter that feeds it
  interval_minutes int check (interval_minutes in (5, 15, 30, 60)),
  source text not null default 'manual' check (source in ('manual', 'file', 'utility_feed', 'gateway', 'simulated')),
  installed_on date, removed_on date, replaced_by uuid references meters(id)
);
-- One meter can serve several buildings, each with its share of the use.
create table meter_sites (
  id uuid primary key default gen_random_uuid(),
  meter uuid not null references meters(id) on delete cascade, site uuid not null references energy_sites(id),
  share numeric not null default 1 check (share > 0 and share <= 1)
);
create table utility_bills (
  id uuid primary key default gen_random_uuid(),
  account uuid not null references utility_accounts(id), meter uuid references meters(id),
  invoice_number text, period_start date not null, period_end date not null check (period_end >= period_start),
  usage numeric, demand numeric, amount numeric not null check (amount >= 0), due_on date,
  estimated_read boolean not null default false,
  source text not null default 'manual' check (source in ('manual', 'file', 'email', 'upload', 'utility_feed', 'simulated')),
  status text not null default 'Received' check (status in ('Received', 'Reviewed', 'Flagged')),
  entered_by uuid references people(id), entered_at timestamptz not null default now()
);
-- Interval data. Absence of a row IS the missing reading.
create table meter_readings (
  meter uuid not null references meters(id), at timestamptz not null,
  value numeric not null, demand numeric,
  quality text not null default 'measured' check (quality in ('measured', 'estimated')),
  primary key (meter, at)
);
create table energy_exceptions (
  id uuid primary key default gen_random_uuid(),
  kind text not null,
  site uuid references energy_sites(id), meter uuid references meters(id), account uuid references utility_accounts(id), bill uuid references utility_bills(id),
  title text not null, description text not null, likely_cause text, recommended_action text,
  severity text not null check (severity in ('Low', 'Medium', 'High', 'Critical')),
  est_monthly_cost numeric, confidence numeric not null default 0.5 check (confidence between 0 and 1),
  priority int not null default 0, evidence jsonb not null default '{}',
  agent_can_resolve boolean not null default false, needs_approval boolean not null default true, sample boolean not null default false,
  status text not null default 'Open' check (status in ('Open', 'Acknowledged', 'In progress', 'Resolved', 'Dismissed')),
  first_seen timestamptz not null default now(), last_seen timestamptz not null default now(),
  assigned_to uuid references people(id), closed_by uuid references people(id), closed_at timestamptz, note text
);
select _org_table(t) from unnest(array['utility_providers', 'energy_sites', 'utility_accounts', 'meters', 'meter_sites', 'utility_bills', 'meter_readings', 'energy_exceptions']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['utility_bills', 'utility_accounts', 'energy_exceptions']::regclass[]) t;
create unique index utility_providers_name on utility_providers (org_id, lower(name));
create unique index energy_sites_one on energy_sites (org_id, location, lower(name));
create unique index utility_accounts_one on utility_accounts (org_id, provider, account_number);
create unique index meters_one on meters (org_id, account, meter_number);
create unique index meter_sites_one on meter_sites (org_id, meter, site);
create unique index utility_bills_one on utility_bills (org_id, account, period_start, period_end, coalesce(invoice_number, ''));
-- One open exception per kind and subject (the bill, else the meter, else the account). Real columns, not a text key,
-- so a visitor's sandbox copy still matches its own rows.
create unique index energy_exceptions_open on energy_exceptions (org_id, kind, coalesce(bill, meter, account)) where status in ('Open', 'Acknowledged', 'In progress');
create index on meter_readings (at); create index on utility_bills (account, period_end desc);
revoke select on utility_providers, energy_sites, utility_accounts, meters, meter_sites, utility_bills, meter_readings, energy_exceptions from authenticated;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('energy.exception', 'energy', 'A high-priority energy exception', false, '{inapp}', 'Energy: {title}', '{site}: {title}. {action}', '#/energy/command-center')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ helpers
create or replace function _energy_tz() returns text language sql stable security definer set search_path = public as $$
  select coalesce(_setting('district_timezone') #>> '{}', 'America/Chicago')
$$;
create or replace function _energy_num(p_key text, p_default numeric) returns numeric language sql stable security definer set search_path = public as $$
  select coalesce((_setting(p_key) #>> '{}')::numeric, p_default)
$$;
-- What a unit costs on this account, from its own bills over the last year. Null when there are no bills with use.
create or replace function _energy_rate(p_account uuid) returns numeric language sql stable security definer set search_path = public as $$
  select sum(amount) / nullif(sum(usage), 0) from utility_bills where account = p_account and usage > 0 and period_end > current_date - 400
$$;
create or replace function _energy_can(p_action text) returns boolean language sql stable security definer set search_path = public as $$
  select check_authority(current_person_id(), p_action, 'energy') is null
$$;
-- The priority score, 0 to 100. Half is money (an estimated $2,000 a month or more scores full), three tenths is
-- severity, two tenths is how long it has been open (full at 14 days); the whole is scaled by confidence.
create or replace function _energy_priority(p_cost numeric, p_severity text, p_first_seen timestamptz, p_confidence numeric) returns int language sql immutable set search_path = public as $$
  select round((0.5 * least(coalesce(p_cost, 0) / 2000.0, 1)
              + 0.3 * case p_severity when 'Critical' then 1 when 'High' then 0.7 when 'Medium' then 0.4 else 0.15 end
              + 0.2 * least(extract(epoch from now() - p_first_seen) / (14 * 86400.0), 1))
             * (0.5 + 0.5 * p_confidence) * 100)::int
$$;
-- A building's name on screen: its campus, and the building's own name when the campus has more than one.
create or replace function _energy_site_label(p_site uuid) returns text language sql stable security definer set search_path = public as $$
  select r.name || case when (select count(*) from energy_sites x where x.location = e.location) > 1 then ', ' || e.name else '' end
    from energy_sites e join records r on r.id = e.location where e.id = p_site
$$;
revoke all on function _energy_site_label(uuid) from public, anon, authenticated;
revoke all on function _energy_tz(), _energy_num(text, numeric), _energy_rate(uuid), _energy_priority(numeric, text, timestamptz, numeric) from public, anon, authenticated;

-- Raise an exception, or refresh the open one for the same thing. Never reopens one a person closed in the last 7 days.
create or replace function _energy_raise(p_kind text, p_site uuid, p_meter uuid, p_account uuid, p_bill uuid, p_title text, p_description text,
  p_cause text, p_action text, p_severity text, p_cost numeric, p_confidence numeric, p_evidence jsonb, p_sample boolean) returns uuid
language plpgsql security definer set search_path = public as $$
declare id_ uuid; fresh boolean := false; p uuid; subj uuid := coalesce(p_bill, p_meter, p_account);
begin
  if subj is null then raise exception 'An exception needs a bill, a meter or an account.'; end if;
  if p_cost is not null and p_cost < _energy_num('energy_min_exception_dollars', 50) then return null; end if;
  if exists (select 1 from energy_exceptions where kind = p_kind and coalesce(bill, meter, account) = subj and status in ('Resolved', 'Dismissed') and closed_at > now() - interval '7 days') then return null; end if;
  select id into id_ from energy_exceptions where kind = p_kind and coalesce(bill, meter, account) = subj and status in ('Open', 'Acknowledged', 'In progress');
  if id_ is null then
    insert into energy_exceptions (kind, site, meter, account, bill, title, description, likely_cause, recommended_action, severity, est_monthly_cost, confidence, evidence, sample)
      values (p_kind, p_site, p_meter, p_account, p_bill, p_title, p_description, p_cause, p_action, p_severity, round(p_cost, 0), p_confidence, coalesce(p_evidence, '{}'), coalesce(p_sample, false))
      returning id into id_;
    fresh := true;
  else
    update energy_exceptions set last_seen = now(), description = p_description, severity = p_severity, est_monthly_cost = round(p_cost, 0), confidence = p_confidence, evidence = coalesce(p_evidence, '{}') where id = id_;
  end if;
  update energy_exceptions set priority = _energy_priority(est_monthly_cost, severity, first_seen, confidence) where id = id_;
  if fresh then
    perform _publish('energy.exception.raised', jsonb_build_object('exception', id_, 'kind', p_kind, 'site', p_site, 'severity', p_severity, 'est_monthly_cost', round(p_cost, 0)), null);
    if p_severity in ('High', 'Critical') then
      select head_person into p from org_units where id = 'energy';
      if p is not null then
        perform notify(p, 'energy.exception', jsonb_build_object('title', p_title, 'site', coalesce(_energy_site_label(p_site), 'District'), 'action', coalesce(p_action, '')), null);
      end if;
    end if;
  end if;
  return id_;
end $$;
revoke all on function _energy_raise(text, uuid, uuid, uuid, uuid, text, text, text, text, text, numeric, numeric, jsonb, boolean) from public, anon, authenticated;

-- ------------------------------------------------------------------ setup (Manager and above in Energy Management)
create or replace function save_utility_provider(p_name text, p_commodities text[] default '{}', p_vendor_key text default null, p_phone text default null, p_website text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.setup', 'energy'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' then return refuse('energy.setup', 'A provider needs a name.'); end if;
  if nullif(trim(p_vendor_key), '') is not null and not exists (select 1 from records where kind = 'vendor' and key = trim(p_vendor_key)) then
    return refuse('energy.setup', 'That vendor isn''t in Business and Finance. Add the vendor there first, or leave it blank.'); end if;
  select id into id_ from utility_providers where lower(name) = lower(trim(p_name));
  if id_ is null then insert into utility_providers (name, commodities, vendor_key, phone, website) values (trim(p_name), coalesce(p_commodities, '{}'), nullif(trim(p_vendor_key), ''), nullif(trim(p_phone), ''), nullif(trim(p_website), '')) returning id into id_;
  else update utility_providers set commodities = coalesce(p_commodities, commodities), vendor_key = coalesce(nullif(trim(p_vendor_key), ''), vendor_key), phone = coalesce(nullif(trim(p_phone), ''), phone), website = coalesce(nullif(trim(p_website), ''), website) where id = id_;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function save_energy_site(p_location_key text, p_name text, p_floor_area_sqft numeric default null, p_year_built int default null, p_students int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.setup', 'energy'); loc uuid; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into loc from records where kind = 'location' and key = trim(p_location_key);
  if loc is null then return refuse('energy.setup', 'That location isn''t in the district''s records. Use the location''s key.'); end if;
  if coalesce(trim(p_name), '') = '' or coalesce(p_floor_area_sqft, 1) <= 0 then return refuse('energy.setup', 'A site needs a name, and a floor area above zero if one is given.'); end if;
  select id into id_ from energy_sites where location = loc and lower(name) = lower(trim(p_name));
  if id_ is null then insert into energy_sites (location, name, floor_area_sqft, year_built, students) values (loc, trim(p_name), p_floor_area_sqft, p_year_built, p_students) returning id into id_;
  else update energy_sites set floor_area_sqft = coalesce(p_floor_area_sqft, floor_area_sqft), year_built = coalesce(p_year_built, year_built), students = coalesce(p_students, students) where id = id_;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function save_utility_account(p_provider text, p_account_number text, p_commodity text, p_service_address text default null, p_rate_name text default null,
  p_cycle_days int default 30, p_ledger_account text default null, p_other_label text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.setup', 'energy'); prov uuid; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into prov from utility_providers where lower(name) = lower(trim(p_provider));
  if prov is null then return refuse('energy.setup', 'Add the provider first.'); end if;
  if coalesce(trim(p_account_number), '') = '' or p_commodity not in ('electricity', 'natural_gas', 'water', 'propane', 'steam', 'chilled_water', 'other') then
    return refuse('energy.setup', 'An account needs its number and what it is for: electricity, natural_gas, water, propane, steam, chilled_water or other.'); end if;
  if nullif(trim(p_ledger_account), '') is not null and not exists (select 1 from records where kind = 'account_code' and key = trim(p_ledger_account)) then
    return refuse('energy.setup', 'That account code isn''t in the chart of accounts.'); end if;
  insert into utility_accounts (provider, account_number, commodity, other_label, service_address, rate_name, expected_cycle_days, ledger_account)
    values (prov, trim(p_account_number), p_commodity, nullif(trim(p_other_label), ''), nullif(trim(p_service_address), ''), nullif(trim(p_rate_name), ''), coalesce(p_cycle_days, 30), nullif(trim(p_ledger_account), ''))
  on conflict (org_id, provider, account_number) do update set commodity = excluded.commodity, other_label = excluded.other_label, service_address = coalesce(excluded.service_address, utility_accounts.service_address),
    rate_name = coalesce(excluded.rate_name, utility_accounts.rate_name), expected_cycle_days = excluded.expected_cycle_days, ledger_account = coalesce(excluded.ledger_account, utility_accounts.ledger_account)
  returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

-- p_sites: [{"site": "<site name>", "location": "<location key>", "share": 0.6}]. Shares of one meter can't pass 1.
create or replace function save_meter(p_account_number text, p_meter_number text, p_unit text, p_sites jsonb default '[]', p_name text default null, p_multiplier numeric default 1,
  p_interval_minutes int default null, p_source text default 'manual', p_parent_meter text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.setup', 'energy'); acct uuid; id_ uuid; par uuid; x jsonb; s uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into acct from utility_accounts where account_number = trim(p_account_number);
  if acct is null then return refuse('energy.setup', 'Add the utility account first.'); end if;
  if coalesce(trim(p_meter_number), '') = '' or coalesce(trim(p_unit), '') = '' or coalesce(p_multiplier, 1) <= 0 then return refuse('energy.setup', 'A meter needs its number, its unit, and a multiplier above zero.'); end if;
  if p_source = 'simulated' and not demo_mode() then return refuse('energy.setup', 'Simulated meters are for the demo district only.'); end if;
  if nullif(trim(p_parent_meter), '') is not null then
    select id into par from meters where meter_number = trim(p_parent_meter);
    if par is null then return refuse('energy.setup', 'The meter this one sits under isn''t on file.'); end if;
  end if;
  if (select coalesce(sum((v ->> 'share')::numeric), 0) from jsonb_array_elements(coalesce(p_sites, '[]')) v) > 1.0001 then
    return refuse('energy.setup', 'The buildings'' shares of a meter can''t add up to more than 100%.'); end if;
  insert into meters (account, meter_number, name, unit, multiplier, interval_minutes, source, parent)
    values (acct, trim(p_meter_number), nullif(trim(p_name), ''), trim(p_unit), coalesce(p_multiplier, 1), p_interval_minutes, coalesce(p_source, 'manual'), par)
  on conflict (org_id, account, meter_number) do update set name = coalesce(excluded.name, meters.name), unit = excluded.unit, multiplier = excluded.multiplier,
    interval_minutes = excluded.interval_minutes, source = excluded.source, parent = excluded.parent
  returning id into id_;
  if jsonb_array_length(coalesce(p_sites, '[]')) > 0 then
    delete from meter_sites where meter = id_;
    for x in select * from jsonb_array_elements(p_sites) loop
      select e.id into s from energy_sites e join records r on r.id = e.location where lower(e.name) = lower(x ->> 'site') and (x ->> 'location' is null or r.key = x ->> 'location') limit 1;
      if s is null then raise exception 'site' using hint = x ->> 'site'; end if;
      insert into meter_sites (meter, site, share) values (id_, s, coalesce((x ->> 'share')::numeric, 1));
    end loop;
  end if;
  return a || jsonb_build_object('id', id_);
exception when others then
  if sqlerrm = 'site' then return jsonb_build_object('allowed', false, 'reason', 'One of those sites isn''t set up yet. Nothing was saved.'); end if;
  raise;
end $$;

-- ------------------------------------------------------------------ data in
create or replace function enter_utility_bill(p_account_number text, p_period_start date, p_period_end date, p_amount numeric, p_usage numeric default null, p_demand numeric default null,
  p_invoice_number text default null, p_due_on date default null, p_estimated_read boolean default false, p_meter_number text default null, p_source text default 'manual') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.data.enter', 'energy'); acct uuid; m uuid; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into acct from utility_accounts where account_number = trim(p_account_number);
  if acct is null then return refuse('energy.data.enter', 'That account number isn''t on file. Check the number, or add the account.'); end if;
  if p_period_start is null or p_period_end is null or p_period_end < p_period_start or p_amount is null or p_amount < 0 or coalesce(p_usage, 0) < 0 then
    return refuse('energy.data.enter', 'A bill needs its service period and an amount; use can''t be below zero.'); end if;
  if p_period_end > current_date + 5 then return refuse('energy.data.enter', 'The service period ends in the future. Check the dates.'); end if;
  if p_source = 'simulated' and not demo_mode() then return refuse('energy.data.enter', 'Simulated bills are for the demo district only.'); end if;
  if exists (select 1 from utility_bills where account = acct and period_start = p_period_start and period_end = p_period_end and coalesce(invoice_number, '') = coalesce(nullif(trim(p_invoice_number), ''), '')) then
    return refuse('energy.data.enter', 'A bill for this account and service period is already entered. A second copy would count the cost twice.'); end if;
  if nullif(trim(p_meter_number), '') is not null then select id into m from meters where account = acct and meter_number = trim(p_meter_number); end if;
  insert into utility_bills (account, meter, invoice_number, period_start, period_end, usage, demand, amount, due_on, estimated_read, source, entered_by)
    values (acct, m, nullif(trim(p_invoice_number), ''), p_period_start, p_period_end, p_usage, p_demand, p_amount, p_due_on, coalesce(p_estimated_read, false), coalesce(p_source, 'manual'), current_person_id())
    returning id into id_;
  perform _publish('energy.bill.received', jsonb_build_object('bill', id_, 'account', acct, 'amount', p_amount), null);
  return a || jsonb_build_object('id', id_);
end $$;

-- p_rows: [{"at": "<timestamp>", "value": 12.5, "demand": 50, "quality": "measured"}]. A reading for a time already
-- on file replaces it. Rows with no value are refused, not stored as zero.
create or replace function load_meter_readings(p_meter_number text, p_rows jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.data.enter', 'energy'); m meters; n int; bad int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from meters where meter_number = trim(p_meter_number);
  if not found then return refuse('energy.data.enter', 'That meter isn''t on file.'); end if;
  select count(*) into bad from jsonb_array_elements(coalesce(p_rows, '[]')) x
   where nullif(x ->> 'value', '') is null or nullif(x ->> 'at', '') is null or (x ->> 'value')::numeric < 0 or (x ->> 'at')::timestamptz > now() + interval '1 hour';
  if bad > 0 then return refuse('energy.data.enter', format('%s row%s no time, no value, a value below zero, or a time in the future. Nothing was loaded: a missing reading stays missing.', bad, case when bad = 1 then ' has' else 's have' end)); end if;
  insert into meter_readings (meter, at, value, demand, quality)
    select m.id, (x ->> 'at')::timestamptz, (x ->> 'value')::numeric * m.multiplier, nullif(x ->> 'demand', '')::numeric * m.multiplier, coalesce(nullif(x ->> 'quality', ''), 'measured')
      from jsonb_array_elements(coalesce(p_rows, '[]')) x
  on conflict (meter, at) do update set value = excluded.value, demand = excluded.demand, quality = excluded.quality;
  get diagnostics n = row_count;
  return a || jsonb_build_object('loaded', n);
end $$;

-- ------------------------------------------------------------------ the first four detectors
-- Rules and simple statistics on the meter's own history. No model decides a number is abnormal.
create or replace function _energy_detect() returns int language plpgsql security definer set search_path = public as $$
declare tz text := _energy_tz(); r record; n int := 0; rise numeric := _energy_num('energy_overnight_rise_pct', 30); ratio numeric := _energy_num('energy_weekend_ratio_pct', 65);
        quiet numeric := _energy_num('energy_missing_hours', 6); jump numeric := _energy_num('energy_bill_jump_pct', 25); rate numeric; cost numeric; today date := (now() at time zone _energy_tz())::date; site_ uuid; site_name text; id_ uuid;
begin
  for r in select m.*, a.commodity, a.id acct from meters m join utility_accounts a on a.id = m.account where m.interval_minutes is not null and m.removed_on is null and a.status = 'Active' loop
    select ms.site, _energy_site_label(ms.site) into site_, site_name from meter_sites ms where ms.meter = r.id order by ms.share desc limit 1;
    rate := _energy_rate(r.acct);

    -- 1. Silent meter: nothing for longer than the district's limit.
    declare last_at timestamptz; hrs numeric;
    begin
      select max(at) into last_at from meter_readings where meter = r.id;
      hrs := extract(epoch from now() - last_at) / 3600.0;
      if last_at is not null and hrs > quiet then
        id_ := _energy_raise('missing_data', site_, r.id, r.acct, null,
          format('No data from meter %s for %s hours', r.meter_number, round(hrs)),
          format('The last reading from meter %s (%s) arrived %s. Everything after that is missing, and nothing has been filled in.', r.meter_number, coalesce(r.name, r.commodity), to_char(last_at at time zone tz, 'Mon FMDD at HH12:MI AM')),
          'The meter, its communication link, or the feed that delivers its data has stopped.', 'Check the meter''s data source. If the meter was replaced, record the replacement.',
          case when hrs > 72 then 'High' when hrs > 24 then 'Medium' else 'Low' end, null, 0.95, jsonb_build_object('last_reading', last_at, 'hours_silent', round(hrs)), r.source = 'simulated');
        if id_ is not null then n := n + 1; end if;
        continue;   -- the other checks need current data
      end if;
    end;

    -- 2. Overnight use above the meter's own recent normal (midnight to 4 a.m., last 7 nights against the 28 before).
    declare recent numeric; base numeric; nights int;
    begin
      select avg(v) filter (where d > today - 7), percentile_cont(0.5) within group (order by v) filter (where d <= today - 7), count(*) filter (where d > today - 7)
        into recent, base, nights
        from (select (at at time zone tz)::date d, sum(value) v from meter_readings where meter = r.id and at > now() - interval '36 days' and extract(hour from at at time zone tz) < 4 group by 1 having count(*) >= (4 * 60 / r.interval_minutes) * 0.75) q;
      if nights >= 4 and base > 0 and recent > base * (1 + rise / 100.0) then
        cost := (recent - base) * coalesce(rate, 0) * 30;
        id_ := _energy_raise('overnight', site_, r.id, r.acct, null,
          format('Overnight %s use is up %s%% at %s', replace(r.commodity, '_', ' '), round((recent / base - 1) * 100), coalesce(site_name, 'meter ' || r.meter_number)),
          format('Between midnight and 4 a.m. this meter averaged %s %s a night over the last week. Its normal over the four weeks before was %s.', round(recent, 1), r.unit, round(base, 1)),
          case r.commodity when 'water' then 'A leak, a stuck valve, or irrigation running at night.' else 'Equipment left running overnight: a schedule override, a failed controller, or lighting left on.' end,
          case r.commodity when 'water' then 'Send maintenance to check for running water after hours.' else 'Check the building''s overnight schedule and any overrides set in the last two weeks.' end,
          case when recent > base * 2 then 'High' else 'Medium' end, case when rate is null then null else cost end, least(0.6 + nights * 0.05, 0.9),
          jsonb_build_object('recent_nightly', round(recent, 1), 'normal_nightly', round(base, 1), 'unit', r.unit, 'nights', nights, 'rate', round(rate, 4), 'cost_is', 'an estimate: extra use a night times this account''s billed rate times 30'), r.source = 'simulated');
        if id_ is not null then n := n + 1; end if;
      end if;
    end;

    -- 3. Weekends using nearly as much as a weekday (last 21 days, whole days only). The school calendar belongs to
    --    Student Records, and stacks don't read each other's tables: holidays arrive by event in the schedules phase.
    declare off_avg numeric; on_avg numeric; off_days int;
    begin
      select avg(v) filter (where not school), avg(v) filter (where school), count(*) filter (where not school) into off_avg, on_avg, off_days
        from (select d, sum(value) v, extract(isodow from d) < 6 school from (select (at at time zone tz)::date d, value from meter_readings where meter = r.id and at > now() - interval '22 days') x
               where d < today group by d having count(*) >= (24 * 60 / r.interval_minutes) * 0.9) q;
      if off_days >= 2 and on_avg > 0 and off_avg > on_avg * ratio / 100.0 then
        cost := (off_avg - on_avg * ratio / 100.0) * coalesce(rate, 0) * 8;
        id_ := _energy_raise('weekend', site_, r.id, r.acct, null,
          format('%s uses %s%% of a weekday''s %s on weekends', coalesce(site_name, 'Meter ' || r.meter_number), round(off_avg / on_avg * 100), replace(r.commodity, '_', ' ')),
          format('On %s weekend days in the last three weeks this meter averaged %s %s a day, against %s on weekdays.', off_days, round(off_avg), r.unit, round(on_avg)),
          'The building runs its occupied schedule on weekends, or an event schedule was never cleared.', 'Compare the building''s weekend schedule with what was actually booked there.',
          'Medium', case when rate is null then null else cost end, 0.7,
          jsonb_build_object('weekend_daily', round(off_avg), 'weekday_daily', round(on_avg), 'unit', r.unit, 'days', off_days, 'cost_is', 'an estimate: use above the district''s limit times the billed rate times 8 weekend days a month'), r.source = 'simulated');
        if id_ is not null then n := n + 1; end if;
      end if;
    end;
  end loop;

  -- 4. A bill well above the account's own average cost per day over the year before it.
  for r in select b.*, a.account_number, a.commodity, (b.amount / greatest(b.period_end - b.period_start + 1, 1)) per_day
             from utility_bills b join utility_accounts a on a.id = b.account where b.entered_at > now() - interval '45 days' loop
    declare prior numeric; k int;
    begin
      select avg(amount / greatest(period_end - period_start + 1, 1)), count(*) into prior, k from utility_bills where account = r.account and period_end < r.period_start and period_end > r.period_start - 400;
      if k >= 3 and prior > 0 and r.per_day > prior * (1 + jump / 100.0) then
        select ms.site into site_ from meters m join meter_sites ms on ms.meter = m.id where m.account = r.account order by ms.share desc limit 1;
        id_ := _energy_raise('bill_jump', site_, r.meter, r.account, r.id,
          format('Bill for account %s is %s%% above its usual cost', r.account_number, round((r.per_day / prior - 1) * 100)),
          format('The bill for %s to %s is $%s, or $%s a day. Over the %s bills before it this account averaged $%s a day.', to_char(r.period_start, 'Mon FMDD'), to_char(r.period_end, 'Mon FMDD'), to_char(r.amount, 'FM999,999,990.00'), round(r.per_day, 2), k, round(prior, 2)),
          case when r.estimated_read then 'The bill is based on an estimated reading.' else 'More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.' end,
          'Review the bill before it is paid.', case when r.per_day > prior * 2 then 'High' else 'Medium' end,
          (r.per_day - prior) * 30, 0.8, jsonb_build_object('amount', r.amount, 'per_day', round(r.per_day, 2), 'usual_per_day', round(prior, 2), 'bills_compared', k, 'estimated_read', r.estimated_read), r.source = 'simulated');
        if id_ is not null then n := n + 1; update utility_bills set status = 'Flagged' where id = r.id and status = 'Received'; end if;
      end if;
    end;
  end loop;
  update energy_exceptions set priority = _energy_priority(est_monthly_cost, severity, first_seen, confidence) where status in ('Open', 'Acknowledged', 'In progress');
  return n;
end $$;
revoke all on function _energy_detect() from public, anon, authenticated;

create or replace function run_energy_detectors() returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.detect.run', 'energy');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  return a || jsonb_build_object('raised_or_refreshed', _energy_detect());
end $$;

-- Hourly, for every district that has the stack on.
create or replace function energy_detect_all() returns int language plpgsql security definer set search_path = public as $$
declare o record; n int := 0;
begin
  -- A visitor's sandbox is not swept on the clock; its "Run the checks now" button does the same work.
  for o in select s.org_id from org_stacks s join organizations g on g.id = s.org_id where s.stack_id = 'energy' and g.kind <> 'sandbox' loop
    perform set_config('k12.org', o.org_id::text, true);
    n := n + _energy_detect();
  end loop;
  return n;
end $$;
revoke all on function energy_detect_all() from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'energy-detect';
    perform cron.schedule('energy-detect', '7 * * * *', 'select energy_detect_all()');
  end if;
end $$;

-- A person works an exception. Resolving or dismissing needs a note, so the next person knows what was done.
create or replace function work_energy_exception(p_id uuid, p_status text, p_note text default null, p_assign uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.exception.work', 'energy'); x energy_exceptions;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from energy_exceptions where id = p_id;
  if not found then return refuse('energy.exception.work', 'No such exception.'); end if;
  if p_status not in ('Acknowledged', 'In progress', 'Resolved', 'Dismissed') then return refuse('energy.exception.work', 'An exception is acknowledged, in progress, resolved or dismissed.'); end if;
  if x.status in ('Resolved', 'Dismissed') then return refuse('energy.exception.work', 'This one is already closed. If the problem returns it will be raised again.'); end if;
  if p_status in ('Resolved', 'Dismissed') and length(coalesce(trim(p_note), '')) < 5 then return refuse('energy.exception.work', 'Say what was done, or why it is not a problem.'); end if;
  update energy_exceptions set status = p_status, note = coalesce(nullif(trim(p_note), ''), note), assigned_to = coalesce(p_assign, assigned_to),
    closed_by = case when p_status in ('Resolved', 'Dismissed') then current_person_id() end, closed_at = case when p_status in ('Resolved', 'Dismissed') then now() end where id = p_id;
  return a;
end $$;

-- ------------------------------------------------------------------ what the screens read
create or replace function energy_command_center() returns jsonb language sql stable security definer set search_path = public as $$
  with tz as (select _energy_tz() z),
       bills as (select b.*, a.commodity from utility_bills b join utility_accounts a on a.id = b.account),
       use30 as (select a.commodity, m.unit, sum(r.value) v, count(*) n from meter_readings r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account where r.at > now() - interval '30 days' group by 1, 2),
       prev30 as (select a.commodity, sum(r.value) v, count(*) n from meter_readings r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account where r.at > now() - interval '60 days' and r.at <= now() - interval '30 days' group by 1),
       site_use as (select ms.site, a.commodity, sum(r.value * ms.share) v from meter_readings r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account join meter_sites ms on ms.meter = m.id
                     where r.at > now() - interval '30 days' group by 1, 2),
       site_cost as (select ms.site, sum(b.amount * ms.share) c from utility_bills b join meters m on m.account = b.account and (b.meter is null or b.meter = m.id) join meter_sites ms on ms.meter = m.id
                      where b.period_end > current_date - 365 and m.parent is null group by 1),
       ex as (select * from energy_exceptions where status in ('Open', 'Acknowledged', 'In progress'))
  select jsonb_build_object('allowed', true, 'can_work', _energy_can('energy.exception.work'), 'can_run', _energy_can('energy.detect.run'),
    'sample', exists (select 1 from meters where source = 'simulated'),
    'use', (select coalesce(jsonb_agg(jsonb_build_object('commodity', u.commodity, 'unit', u.unit, 'last_30', round(u.v), 'prior_30', round(p.v),
              -- compared only when the 30 days before are as fully covered; a short history is not a trend
              'change_pct', case when p.v > 0 and p.n >= u.n * 0.9 then round((u.v / p.v - 1) * 100, 1) end) order by u.commodity), '[]') from use30 u left join prev30 p on p.commodity = u.commodity),
    'cost_12m', (select coalesce(sum(amount), 0) from bills where period_end > current_date - 365),
    'cost_prior_12m', (select sum(amount) from bills where period_end > current_date - 730 and period_end <= current_date - 365),
    'cost_by_commodity', (select coalesce(jsonb_agg(jsonb_build_object('commodity', commodity, 'cost', c) order by c desc), '[]') from (select commodity, round(sum(amount)) c from bills where period_end > current_date - 365 group by 1) q),
    'peak_demand', (select jsonb_build_object('value', round(max(r.demand)), 'at', (array_agg(r.at order by r.demand desc nulls last))[1]) from meter_readings r join meters m on m.id = r.meter join utility_accounts a on a.id = m.account
                     where a.commodity = 'electricity' and r.at > now() - interval '30 days' and r.demand is not null),
    'floor_area', (select sum(floor_area_sqft) from energy_sites),
    'meters', (select jsonb_build_object('total', count(*), 'interval', count(*) filter (where interval_minutes is not null),
                 'reporting', count(*) filter (where interval_minutes is not null and exists (select 1 from meter_readings r where r.meter = meters.id and r.at > now() - make_interval(hours => _energy_num('energy_missing_hours', 6)::int)))) from meters where removed_on is null),
    'bills_30', (select jsonb_build_object('received', count(*), 'flagged', count(*) filter (where status = 'Flagged'), 'estimated', count(*) filter (where estimated_read)) from utility_bills where entered_at > now() - interval '30 days'),
    'exceptions', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'kind', e.kind, 'title', e.title, 'description', e.description, 'likely_cause', e.likely_cause, 'recommended_action', e.recommended_action,
                    'severity', e.severity, 'est_monthly_cost', e.est_monthly_cost, 'confidence', e.confidence, 'priority', e.priority, 'status', e.status, 'evidence', e.evidence,
                    'agent_can_resolve', e.agent_can_resolve, 'needs_approval', e.needs_approval, 'sample', e.sample, 'first_seen', e.first_seen,
                    'site', _energy_site_label(e.site),
                    'meter', (select meter_number from meters where id = e.meter), 'meter_id', e.meter, 'assigned_to', (select full_name from people where id = e.assigned_to)) order by e.priority desc, e.first_seen), '[]') from ex e),
    'est_monthly_at_risk', (select coalesce(sum(est_monthly_cost), 0) from ex),
    'sites', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'label', _energy_site_label(s.id), 'floor_area', s.floor_area_sqft,
                 'kwh_30', (select round(v) from site_use u where u.site = s.id and u.commodity = 'electricity'),
                 'cost_12m', (select round(c) from site_cost c where c.site = s.id),
                 'cost_per_sqft', (select round(c / s.floor_area_sqft, 2) from site_cost c where c.site = s.id and s.floor_area_sqft > 0),
                 -- energy use intensity for the last 30 days, scaled to a year: kBtu per square foot. Measured interval data only.
                 'eui', case when s.floor_area_sqft > 0 then round(((select coalesce(sum(case u.commodity when 'electricity' then u.v * 3.412 when 'natural_gas' then u.v * 100 end), 0) from site_use u where u.site = s.id) * 365.0 / 30) / s.floor_area_sqft, 1) end,
                 'open', (select count(*) from ex where ex.site = s.id), 'worst', (select max(priority) from ex where ex.site = s.id),
                 'at_risk', (select coalesce(sum(est_monthly_cost), 0) from ex where ex.site = s.id)) order by (select max(priority) from ex where ex.site = s.id) desc nulls last, s.name), '[]') from energy_sites s),
    'closed_30', (select jsonb_build_object('resolved', count(*) filter (where status = 'Resolved'), 'dismissed', count(*) filter (where status = 'Dismissed')) from energy_exceptions where closed_at > now() - interval '30 days'))
   where _energy_can('energy.view')
$$;

-- One meter's load, by hour, for the chart beside an exception. Hours with no data come back as null, not zero.
create or replace function meter_profile(p_meter uuid, p_days int default 7) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'unit', m.unit, 'meter', m.meter_number, 'sample', m.source = 'simulated',
    'hours', (select jsonb_agg(jsonb_build_object('t', h, 'v', (select round(sum(r.value), 2) from meter_readings r where r.meter = m.id and r.at >= h and r.at < h + interval '1 hour')) order by h)
                from generate_series(date_trunc('hour', now()) - make_interval(days => least(greatest(p_days, 1), 31)), date_trunc('hour', now()), interval '1 hour') h))
    from meters m where m.id = p_meter and _energy_can('energy.view')
$$;

create or replace function energy_accounts_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_setup', _energy_can('energy.setup'), 'can_enter', _energy_can('energy.data.enter'),
    'providers', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'commodities', commodities, 'vendor_key', vendor_key, 'phone', phone) order by name), '[]') from utility_providers),
    'sites', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'campus', r.name, 'location_key', r.key, 'floor_area', s.floor_area_sqft, 'year_built', s.year_built, 'students', s.students) order by r.name, s.name), '[]')
                from energy_sites s join records r on r.id = s.location),
    'locations', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name) order by name), '[]') from records where kind = 'location'),
    'accounts', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'provider', p.name, 'account_number', a.account_number, 'commodity', a.commodity, 'service_address', a.service_address, 'rate_name', a.rate_name,
                    'cycle_days', a.expected_cycle_days, 'ledger_account', a.ledger_account, 'status', a.status,
                    'last_bill', (select max(period_end) from utility_bills b where b.account = a.id), 'rate', round(_energy_rate(a.id), 4),
                    'meters', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'meter_number', m.meter_number, 'name', m.name, 'unit', m.unit, 'multiplier', m.multiplier, 'interval_minutes', m.interval_minutes, 'source', m.source,
                                 'under', (select meter_number from meters x where x.id = m.parent), 'last_reading', (select max(at) from meter_readings r where r.meter = m.id),
                                 'serves', (select coalesce(jsonb_agg(jsonb_build_object('site', e.name, 'share', ms.share) order by ms.share desc), '[]') from meter_sites ms join energy_sites e on e.id = ms.site where ms.meter = m.id)) order by m.meter_number), '[]')
                                 from meters m where m.account = a.id)) order by p.name, a.account_number), '[]')
                   from utility_accounts a join utility_providers p on p.id = a.provider),
    'bills', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'account_number', a.account_number, 'provider', p.name, 'commodity', a.commodity, 'invoice_number', b.invoice_number, 'period_start', b.period_start, 'period_end', b.period_end,
                 'usage', b.usage, 'demand', b.demand, 'amount', b.amount, 'due_on', b.due_on, 'estimated_read', b.estimated_read, 'source', b.source, 'status', b.status) order by b.period_end desc, a.account_number), '[]')
                from (select * from utility_bills order by period_end desc limit 300) b join utility_accounts a on a.id = b.account join utility_providers p on p.id = a.provider))
   where _energy_can('energy.view')
$$;

-- One more building for a meter (the bulk load sends a row per meter and building). Shares of a meter can't pass 1.
create or replace function add_meter_site(p_meter_number text, p_location_key text, p_site text, p_share numeric default 1) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.setup', 'energy'); m uuid; s uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into m from meters where meter_number = trim(p_meter_number);
  select e.id into s from energy_sites e join records r on r.id = e.location where r.key = trim(p_location_key) and lower(e.name) = lower(trim(p_site));
  if m is null or s is null then return refuse('energy.setup', 'The meter or the building isn''t set up yet.'); end if;
  if coalesce(p_share, 1) <= 0 or coalesce(p_share, 1) + coalesce((select sum(share) from meter_sites where meter = m and site <> s), 0) > 1.0001 then
    return refuse('energy.setup', 'The buildings'' shares of a meter can''t add up to more than 100%.'); end if;
  insert into meter_sites (meter, site, share) values (m, s, coalesce(p_share, 1)) on conflict (org_id, meter, site) do update set share = excluded.share;
  return a;
end $$;

-- ------------------------------------------------------------------ bulk load (generated from scripts/import_spec.py)
do $$
declare d text;
begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''utility_providers''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'utility_providers' then
      perform _ok(save_utility_provider(_cell(r,'name'), coalesce(string_to_array(replace(_cell(r,'commodities'), ' ', ''), ','), '{}'), _cell(r,'vendor_key'), _cell(r,'phone')));
      return 'Provider ' || _cell(r,'name');
    when 'energy_sites' then
      perform _ok(save_energy_site(_cell(r,'location_key'), _cell(r,'name'), _cell(r,'floor_area_sqft')::numeric, _cell(r,'year_built')::int, _cell(r,'students')::int));
      return _cell(r,'location_key') || ' ' || _cell(r,'name');
    when 'utility_accounts' then
      perform _ok(save_utility_account(_cell(r,'provider'), _cell(r,'account_number'), _cell(r,'commodity'), _cell(r,'service_address'), _cell(r,'rate_name'),
        coalesce(_cell(r,'cycle_days')::int, 30), _cell(r,'ledger_account')));
      return 'Account ' || _cell(r,'account_number');
    when 'utility_meters' then
      perform _ok(save_meter(_cell(r,'account_number'), _cell(r,'meter_number'), _cell(r,'unit'), '[]', _cell(r,'name'), coalesce(_cell(r,'multiplier')::numeric, 1),
        _cell(r,'interval_minutes')::int, case when _cell(r,'interval_minutes') is null then 'manual' else 'file' end, _cell(r,'parent_meter')));
      if _cell(r,'site') is not null then
        perform _ok(add_meter_site(_cell(r,'meter_number'), _cell(r,'location_key'), _cell(r,'site'), coalesce(_cell(r,'share')::numeric, 1)));
      end if;
      return 'Meter ' || _cell(r,'meter_number');
    when 'utility_bills' then
      perform _ok(enter_utility_bill(_cell(r,'account_number'), _cell(r,'period_start')::date, _cell(r,'period_end')::date, _cell(r,'amount')::numeric, _cell(r,'usage')::numeric,
        _cell(r,'demand')::numeric, _cell(r,'invoice_number'), _cell(r,'due_on')::date, coalesce(_yes(r,'estimated_read'), false), null, 'file'));
      return 'Bill ' || _cell(r,'account_number') || ' to ' || _cell(r,'period_end');
    when 'student_families' then$x$);
    if position('when ''utility_providers''' in d) = 0 then raise exception '_import_row did not take the energy kinds'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('utility_providers', 'Utility providers', 'The companies and cities the district buys electricity, gas, water and other utilities from. The vendor key links a provider to the vendor Business and Finance pays.', 'Energy Management (Manager and above)', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "Gulf Coast Electric"}, {"name": "commodities", "required": false, "type": "list", "help": "Comma-separated: electricity, natural_gas, water, propane, steam, chilled_water, other.", "example": "electricity"}, {"name": "vendor_key", "required": false, "type": "vendor key", "help": "Must already exist in Business and Finance.", "example": ""}, {"name": "phone", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 62),
  ('energy_sites', 'Buildings for energy', 'Each building the district tracks energy for, on its campus or site. Floor area is what turns use into use per square foot.', 'Energy Management (Manager and above)', '[{"name": "location_key", "required": true, "type": "location key", "help": "The campus or site, as kept in the district''s records.", "example": "RBE"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Main building"}, {"name": "floor_area_sqft", "required": false, "type": "number", "help": "Gross floor area.", "example": "78000"}, {"name": "year_built", "required": false, "type": "number", "help": "", "example": "1998"}, {"name": "students", "required": false, "type": "number", "help": "", "example": "610"}]'::jsonb, 63),
  ('utility_accounts', 'Utility accounts', 'One row per account with a provider. Load providers first.', 'Energy Management (Manager and above)', '[{"name": "provider", "required": true, "type": "provider name", "help": "", "example": "Gulf Coast Electric"}, {"name": "account_number", "required": true, "type": "text", "help": "As printed on the bill.", "example": "100-2231-07"}, {"name": "commodity", "required": true, "type": "electricity | natural_gas | water | propane | steam | chilled_water | other", "help": "", "example": "electricity"}, {"name": "service_address", "required": false, "type": "text", "help": "", "example": "1 River Rd"}, {"name": "rate_name", "required": false, "type": "text", "help": "The rate or tariff name printed on the bill.", "example": ""}, {"name": "cycle_days", "required": false, "type": "number", "help": "Days between bills. Default 30.", "example": "30"}, {"name": "ledger_account", "required": false, "type": "account code", "help": "The budget line these bills are paid from.", "example": ""}]'::jsonb, 64),
  ('utility_meters', 'Utility meters', 'One row per meter and building it serves. A meter that serves two buildings gets two rows, each with its share; shares of one meter can''t pass 1. Load accounts and buildings first.', 'Energy Management (Manager and above)', '[{"name": "account_number", "required": true, "type": "account number", "help": "", "example": "100-2231-07"}, {"name": "meter_number", "required": true, "type": "text", "help": "", "example": "M-44817"}, {"name": "unit", "required": true, "type": "text", "help": "kWh, therm, gal and so on.", "example": "kWh"}, {"name": "name", "required": false, "type": "text", "help": "What it measures.", "example": "Main electric service"}, {"name": "multiplier", "required": false, "type": "number", "help": "Default 1.", "example": "1"}, {"name": "interval_minutes", "required": false, "type": "5 | 15 | 30 | 60", "help": "Blank = bills only.", "example": "15"}, {"name": "parent_meter", "required": false, "type": "meter number", "help": "For a submeter: the meter that feeds it.", "example": ""}, {"name": "location_key", "required": false, "type": "location key", "help": "The building it serves.", "example": "RBE"}, {"name": "site", "required": false, "type": "building name", "help": "", "example": "Main building"}, {"name": "share", "required": false, "type": "number", "help": "Between 0 and 1. Default 1.", "example": "1"}]'::jsonb, 65),
  ('utility_bills', 'Utility bill history', 'Past bills, so new ones have something to be compared with. Twelve months or more is best. A bill already entered for the same account and service period is refused, never doubled.', 'Energy Management (Clerk and above)', '[{"name": "account_number", "required": true, "type": "account number", "help": "", "example": "100-2231-07"}, {"name": "period_start", "required": true, "type": "date", "help": "", "example": "2026-10-03"}, {"name": "period_end", "required": true, "type": "date", "help": "", "example": "2026-11-01"}, {"name": "amount", "required": true, "type": "number", "help": "Total due, in dollars.", "example": "8412.55"}, {"name": "usage", "required": false, "type": "number", "help": "In the meter''s unit.", "example": "76480"}, {"name": "demand", "required": false, "type": "number", "help": "Billed demand, if any.", "example": "212"}, {"name": "invoice_number", "required": false, "type": "text", "help": "", "example": ""}, {"name": "due_on", "required": false, "type": "date", "help": "", "example": ""}, {"name": "estimated_read", "required": false, "type": "yes | no", "help": "Yes when the utility estimated the reading.", "example": "no"}]'::jsonb, 66)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;


grant execute on function save_utility_provider(text, text[], text, text, text), save_energy_site(text, text, numeric, int, int), save_utility_account(text, text, text, text, text, int, text, text),
  save_meter(text, text, text, jsonb, text, numeric, int, text, text), enter_utility_bill(text, date, date, numeric, numeric, numeric, text, date, boolean, text, text), load_meter_readings(text, jsonb),
  run_energy_detectors(), work_energy_exception(uuid, text, text, uuid), energy_command_center(), meter_profile(uuid, int), energy_accounts_overview(), _energy_can(text), add_meter_site(text, text, text, numeric) to authenticated;
select _hand_functions_to_app();
