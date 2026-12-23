-- 0369: what assets lose in value, and one list of them (docs/work-orders/2026-12-23-downloads-and-assets.md).
--
-- What was wrong, each checked on a copy of the demo before this file:
--   - the register (0138) kept cost only. No useful life, no schedule, no entry, so the auditor's schedule was made by hand;
--   - Finance's tag, Technology's device and Maintenance's equipment are three lists. add_capital_asset refused a device,
--     nothing compared the lists, and a unit disposed of in one stayed in service in another;
--   - an asset was added one at a time.
--
-- What is built, all of it Business and Finance's own (it reads the other two stacks' lists and writes neither):
--   asset_classes            the district's classes. They start EMPTY: K12 Stack ships no useful life, salvage value or account,
--                            because the State's and GASB's guidance has not been read. A district's accountant enters them.
--   depreciation_schedule()  straight line: cost less salvage, spread over the life by month, to the cent
--   propose_depreciation()   one draft journal entry for a finished year. Someone else posts it on the Journal, as for any entry
--   asset_find()             one search over the three lists; asset_mismatches() what does not agree, for a person to settle
--   link_asset_record()      says two records are the same thing. Finance keeps the link; neither record is changed
--   finance.asset.disposed   Technology now hears it, and gets a ticket when the thing is on its list too

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'assets: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ================================================================== the district's classes
create table asset_classes (
  code          text not null check (code ~ '^[A-Za-z0-9 _.-]{1,30}$'),
  name          text not null check (length(name) between 2 and 100),
  life_years    numeric(5,2) check (life_years > 0 and life_years <= 100),
  salvage_percent numeric(5,2) not null default 0 check (salvage_percent >= 0 and salvage_percent < 100),
  expense_account     uuid references records(id),
  accumulated_account uuid references records(id),
  basis         text,
  saved_by      uuid references people(id),
  saved_at      timestamptz not null default now()
);
select _org_table('asset_classes');
alter table asset_classes add primary key (org_id, code);
create policy asset_classes_staff on asset_classes for select to authenticated using ((select app_staff('business_office')));
create policy superintendent_reads on asset_classes for select to authenticated using ((select reads_all()));
comment on column asset_classes.life_years is 'The district''s own useful life. Empty means the class is not depreciated, such as land (0369).';

alter table capital_assets add column class text, add column in_service_on date, add column salvage_value numeric(16,2) check (salvage_value >= 0),
  add foreign key (org_id, class) references asset_classes (org_id, code);

create sequence if not exists depreciation_seq start 1;
grant usage on sequence depreciation_seq to k12_app;
create table depreciation_runs (
  id           text not null default 'DEP-' || nextval('depreciation_seq'),
  fiscal_year  int not null,
  entry        text not null references journal_entries(id),
  total        numeric(16,2) not null,
  first_year   text not null,
  proposed_by  uuid references people(id),
  proposed_at  timestamptz not null default now()
);
select _org_table('depreciation_runs');
select _legal_hold_guard_on('depreciation_runs');
alter table depreciation_runs add primary key (org_id, id);
create table depreciation_lines (
  run     text not null,
  asset   uuid not null references records(id),
  class   text not null,
  amount  numeric(16,2) not null
);
select _org_table('depreciation_lines');
select _legal_hold_guard_on('depreciation_lines');
alter table depreciation_lines add primary key (org_id, run, asset), add foreign key (org_id, run) references depreciation_runs (org_id, id);
create policy depreciation_runs_staff on depreciation_runs for select to authenticated using ((select finance_staff()));
create policy depreciation_lines_staff on depreciation_lines for select to authenticated using ((select finance_staff()));
create policy superintendent_reads on depreciation_runs for select to authenticated using ((select reads_all()));
create policy superintendent_reads on depreciation_lines for select to authenticated using ((select reads_all()));

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options)
select o.id, 'depreciation_first_year', '"By month"', 'UNVERIFIED — LEGAL REVIEW REQUIRED. The district''s accountant confirms the convention its auditor accepts.', 'Finance', 'Depreciation in the first year',
  'By month: starts with the month the asset went into service. Half year: half of a year''s amount in the first year, whatever the month.', 'text', 'cfo', '["By month", "Half year"]'::jsonb
  from organizations o on conflict do nothing;

-- A run still counts while its entry is a draft or posted. One whose entry was reversed doesn't, and the year can be proposed again.
create function _depreciation_live(p_fiscal_year int default null) returns setof depreciation_runs
language sql stable security definer set search_path = public as $$
  select d.* from depreciation_runs d join journal_entries e on e.id = d.entry where e.status in ('Draft', 'Posted') and (p_fiscal_year is null or d.fiscal_year = p_fiscal_year)
$$;

create function save_asset_class(p_code text, p_name text, p_life_years numeric, p_salvage_percent numeric default 0, p_expense_key text default null, p_accumulated_key text default null, p_basis text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; e uuid; c uuid; was asset_classes; f1 text; f2 text; k text := trim(coalesce(p_code, ''));
begin
  a := authorize('finance.settings.set');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if k !~ '^[A-Za-z0-9 _.-]{1,30}$' or length(trim(coalesce(p_name, ''))) < 2 then return jsonb_build_object('allowed', false, 'reason', 'Give the class a short code and a name. Staff choose it by both.'); end if;
  if p_life_years is not null and (p_life_years <= 0 or p_life_years > 100) then return jsonb_build_object('allowed', false, 'reason', 'The useful life is more than 0 and at most 100 years. Leave it blank for something that isn''t depreciated, such as land.'); end if;
  if coalesce(p_salvage_percent, 0) < 0 or coalesce(p_salvage_percent, 0) >= 100 then return jsonb_build_object('allowed', false, 'reason', 'The salvage value is 0 to 99.99 percent of the cost. Enter a percent in that range.'); end if;
  if p_life_years is not null then
    if length(trim(coalesce(p_basis, ''))) < 5 then return jsonb_build_object('allowed', false, 'reason', 'Say where the life comes from, such as the district''s capitalization policy. The auditor asks.'); end if;
    e := record_maybe('account_code', p_expense_key); c := record_maybe('account_code', p_accumulated_key);
    if e is null or c is null or e = c then return jsonb_build_object('allowed', false, 'reason', 'Choose two accounts from the chart of accounts: the one depreciation is charged to and the one it builds up in. Add them to the chart first if they are missing.'); end if;
    select data -> 'fasrg' ->> 'fund' into f1 from records where id = e; select data -> 'fasrg' ->> 'fund' into f2 from records where id = c;
    if f1 is distinct from f2 then return jsonb_build_object('allowed', false, 'reason', 'Both accounts must be in the same fund, or the entry would not balance. Choose two in one fund.'); end if;
  end if;
  select * into was from asset_classes where code = k;
  if was.code is not null and (was.life_years is distinct from p_life_years or was.salvage_percent is distinct from coalesce(p_salvage_percent, 0))
     and exists (select 1 from depreciation_lines l join _depreciation_live() d on d.id = l.run where l.class = k) then
    return refuse('finance.settings.set', 'A year of depreciation already uses this class, so its life and salvage value stay as they are. Make a new class, and ask the accountant how to treat the change.', k);
  end if;
  insert into asset_classes (code, name, life_years, salvage_percent, expense_account, accumulated_account, basis, saved_by)
    values (k, trim(p_name), p_life_years, coalesce(p_salvage_percent, 0), e, c, nullif(trim(p_basis), ''), current_person_id())
    on conflict (org_id, code) do update set name = excluded.name, life_years = excluded.life_years, salvage_percent = excluded.salvage_percent,
      expense_account = excluded.expense_account, accumulated_account = excluded.accumulated_account, basis = excluded.basis, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('finance.asset.class', 'Allowed', format('%s: %s years, %s%% salvage', k, coalesce(p_life_years::text, 'no'), coalesce(p_salvage_percent, 0)));
  return a || jsonb_build_object('code', k);
end $$;

create function set_asset_depreciation(p_asset uuid, p_class text, p_in_service_on date default null, p_salvage_value numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; c capital_assets;
begin
  a := authorize('finance.asset.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from capital_assets where asset = p_asset for update;
  if c.asset is null or c.status not in ('Active', 'Disposed') then return jsonb_build_object('allowed', false, 'reason', 'Confirm the asset on the register first. Then set how it depreciates.'); end if;
  if not exists (select 1 from asset_classes where code = p_class) then return jsonb_build_object('allowed', false, 'reason', format('There is no class %s. The finance chief sets the classes.', coalesce(p_class, ''))); end if;
  if coalesce(p_in_service_on, c.in_service_on, c.acquired_on) < c.acquired_on then return jsonb_build_object('allowed', false, 'reason', 'It can''t go into service before it was acquired. Correct one of the two dates.'); end if;
  if p_salvage_value is not null and (p_salvage_value < 0 or p_salvage_value >= c.cost) then return jsonb_build_object('allowed', false, 'reason', 'The salvage value is less than the cost. Enter a lower amount.'); end if;
  if exists (select 1 from depreciation_lines l join _depreciation_live() d on d.id = l.run where l.asset = p_asset) then
    return refuse('finance.asset.manage', 'A year of this asset''s depreciation is already in an entry, so its class, date and salvage value stay as they are. Ask the accountant how to treat a change.', p_asset::text);
  end if;
  update capital_assets set class = p_class, in_service_on = coalesce(p_in_service_on, in_service_on, acquired_on), salvage_value = p_salvage_value where asset = p_asset;
  perform write_audit('finance.asset.manage', 'Allowed', format('Asset %s: class %s, in service %s', coalesce(c.tag, p_asset::text), p_class, coalesce(p_in_service_on, c.in_service_on, c.acquired_on)));
  return a || jsonb_build_object('class', p_class);
end $$;

-- Straight line. Months are counted from the month it went into service (or the middle of its first year) to the end of the
-- year, never past the life, and stop with the month it is disposed of. Each year is the difference between two running
-- totals, so the years add up to the cost less salvage, to the cent.
create function _depreciation(p_fiscal_year int) returns table (asset uuid, tag text, name text, class text, cost numeric, salvage numeric, in_service_on date, life_years numeric, before numeric, this_year numeric, after numeric, book numeric, posted_before numeric)
language sql stable security definer set search_path = public as $$
  with y as (select fiscal_year_start(p_fiscal_year) as s, fiscal_year_start(p_fiscal_year + 1) as e, coalesce(_setting('depreciation_first_year') #>> '{}', 'By month') = 'Half year' as half),
  x as (
    select c.asset, c.tag, r.name, c.class, c.cost, coalesce(c.salvage_value, round(c.cost * k.salvage_percent / 100, 2)) as salvage, coalesce(c.in_service_on, c.acquired_on) as d, k.life_years,
           case when y.half then fiscal_year_start(fiscal_year(coalesce(c.in_service_on, c.acquired_on))) + interval '6 months' else date_trunc('month', coalesce(c.in_service_on, c.acquired_on)) end as from_,
           case when c.status = 'Disposed' then date_trunc('month', c.disposed_on) end as stop, y.s, y.e
      from capital_assets c join asset_classes k on k.code = c.class join records r on r.id = c.asset, y
     where c.status in ('Active', 'Disposed') and k.life_years is not null),
  m as (
    select x.*, round(x.life_years * 12) as life,
           (select greatest(0, extract(year from age(least(x.s, coalesce(x.stop, x.s)), x.from_)) * 12 + extract(month from age(least(x.s, coalesce(x.stop, x.s)), x.from_)))) as m0,
           (select greatest(0, extract(year from age(least(x.e, coalesce(x.stop, x.e)), x.from_)) * 12 + extract(month from age(least(x.e, coalesce(x.stop, x.e)), x.from_)))) as m1
      from x),
  t as (select m.*, round((m.cost - m.salvage) * least(m.m0, m.life) / m.life, 2) as b, round((m.cost - m.salvage) * least(m.m1, m.life) / m.life, 2) as a from m where m.from_ < m.e and (m.stop is null or m.stop >= m.s))
  select t.asset, t.tag, t.name, t.class, t.cost, t.salvage, t.d, t.life_years, t.b, t.a - t.b, t.a, t.cost - t.a,
         coalesce((select sum(l.amount) from depreciation_lines l join _depreciation_live() d on d.id = l.run where l.asset = t.asset and d.fiscal_year < p_fiscal_year), 0)
    from t
$$;

create function depreciation_schedule(p_fiscal_year int default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare fy int := coalesce(p_fiscal_year, fiscal_year(_access_today()) - 1); rows_ jsonb; d depreciation_runs; e journal_entries; me uuid := current_person_id();
begin
  if not coalesce(finance_staff(), false) and not coalesce(reads_all(), false) then return jsonb_build_object('allowed', false, 'reason', 'The depreciation schedule is for the Business Office.'); end if;
  if fy not between 1950 and 2150 then return jsonb_build_object('allowed', false, 'reason', 'Choose a fiscal year.'); end if;
  select coalesce(jsonb_agg(to_jsonb(x) order by x.class, x.tag), '[]') into rows_ from _depreciation(fy) x;
  select * into d from _depreciation_live(fy) limit 1;
  select * into e from journal_entries where id = d.entry;
  return jsonb_build_object('allowed', true, 'fiscal_year', fy, 'starts', fiscal_year_start(fy), 'ends', fiscal_year_start(fy + 1) - 1, 'finished', fiscal_year_start(fy + 1) <= _access_today(),
    'first_year', coalesce(_setting('depreciation_first_year') #>> '{}', 'By month'), 'rows', rows_,
    'classes', (select coalesce(jsonb_agg(jsonb_build_object('code', k.code, 'name', k.name, 'life_years', k.life_years, 'salvage_percent', k.salvage_percent, 'basis', k.basis,
        'expense', (select key from records where id = k.expense_account), 'accumulated', (select key from records where id = k.accumulated_account),
        'assets', (select count(*) from capital_assets c where c.class = k.code and c.status = 'Active'), 'this_year', (select coalesce(sum(x.this_year), 0) from _depreciation(fy) x where x.class = k.code)) order by k.name), '[]') from asset_classes k),
    'no_class', (select coalesce(jsonb_agg(jsonb_build_object('asset', c.asset, 'tag', c.tag, 'name', r.name, 'cost', c.cost, 'acquired_on', c.acquired_on) order by c.tag), '[]')
                   from capital_assets c join records r on r.id = c.asset where c.status = 'Active' and c.class is null),
    'run', case when d.id is not null then jsonb_build_object('id', d.id, 'entry', d.entry, 'status', e.status, 'total', d.total, 'by', (select full_name from people where id = d.proposed_by), 'at', d.proposed_at) end,
    'can_classes', check_authority(me, 'finance.settings.set') is null, 'can_manage', check_authority(me, 'finance.asset.manage', dept_for('accounts_payable')) is null,
    'can_propose', check_authority(me, 'finance.journal.enter', dept_for('accounts_payable')) is null,
    'note', 'Straight line. UNVERIFIED — LEGAL REVIEW REQUIRED: K12 Stack has not read the State''s accounting guide or the GASB statements on capital assets, so it supplies no lives. The district''s accountant confirms the classes, the first-year rule, and which statements the entry belongs to.');
end $$;

create function propose_depreciation(p_fiscal_year int, p_leave_out boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r jsonb; n int; lines jsonb; total numeric; did text; adj boolean;
begin
  if fiscal_year_start(p_fiscal_year + 1) > _access_today() then
    return refuse('finance.journal.enter', format('Fiscal year %s ends %s. Its depreciation is proposed once the year is over.', p_fiscal_year, to_char(fiscal_year_start(p_fiscal_year + 1) - 1, 'FMMonth FMDD, YYYY')), p_fiscal_year::text);
  end if;
  if exists (select 1 from _depreciation_live(p_fiscal_year)) then
    return refuse('finance.journal.enter', format('Fiscal year %s already has a depreciation entry (%s). Reverse it on the Journal first if it is wrong.', p_fiscal_year, (select entry from _depreciation_live(p_fiscal_year) limit 1)), p_fiscal_year::text);
  end if;
  if exists (select 1 from _depreciation_live() d where d.fiscal_year > p_fiscal_year) then return refuse('finance.journal.enter', 'A later year is already in an entry. Depreciation goes in one year after another.', p_fiscal_year::text); end if;
  select count(*) into n from capital_assets where status = 'Active' and class is null;
  if n > 0 and not coalesce(p_leave_out, false) then return jsonb_build_object('allowed', false, 'no_class', n, 'reason', format('%s on the register %s no class yet. Give each one a class, or say to leave them out.', case n when 1 then 'One asset' else n || ' assets' end, case n when 1 then 'has' else 'have' end)); end if;
  select jsonb_agg(l order by o), sum(amt) filter (where o like '%1') into lines, total from (
    select k.code || '1' as o, jsonb_build_object('account', (select key from records where id = k.expense_account), 'debit', sum(x.this_year), 'memo', format('%s, %s assets', k.name, count(*))) as l, sum(x.this_year) as amt
      from _depreciation(p_fiscal_year) x join asset_classes k on k.code = x.class where x.this_year > 0 group by k.code, k.name, k.expense_account
    union all
    select k.code || '2', jsonb_build_object('account', (select key from records where id = k.accumulated_account), 'credit', sum(x.this_year), 'memo', format('%s, %s assets', k.name, count(*))), sum(x.this_year)
      from _depreciation(p_fiscal_year) x join asset_classes k on k.code = x.class where x.this_year > 0 group by k.code, k.name, k.accumulated_account) z;
  if lines is null then return jsonb_build_object('allowed', false, 'reason', format('Nothing on the register depreciates in fiscal year %s. Set a class with a useful life on the assets first.', p_fiscal_year)); end if;
  adj := exists (select 1 from fiscal_years y where y.fiscal_year = p_fiscal_year and y.status = 'Adjusting');
  if adj then r := create_adjusting_entry(p_fiscal_year, format('Depreciation for fiscal year %s', p_fiscal_year), lines);
  else r := create_journal_entry(fiscal_year_start(p_fiscal_year + 1) - 1, format('Depreciation for fiscal year %s', p_fiscal_year), lines, 'depreciation:' || p_fiscal_year); end if;
  if not (r ->> 'allowed')::boolean then return r; end if;
  insert into depreciation_runs (fiscal_year, entry, total, first_year, proposed_by) values (p_fiscal_year, r ->> 'id', total, coalesce(_setting('depreciation_first_year') #>> '{}', 'By month'), current_person_id()) returning id into did;
  insert into depreciation_lines (run, asset, class, amount) select did, x.asset, x.class, x.this_year from _depreciation(p_fiscal_year) x where x.this_year > 0;
  perform write_audit('finance.asset.depreciate', 'Allowed', format('%s: fiscal year %s, %s in %s, waiting to be posted', did, p_fiscal_year, money_text(total), r ->> 'id'));
  return jsonb_build_object('allowed', true, 'id', did, 'entry', r ->> 'id', 'total', total, 'period_closed', r -> 'period_closed');
end $$;

-- ================================================================== one asset list
create table capital_asset_links (
  asset      uuid not null references records(id),
  list       text not null check (list in ('Technology', 'Maintenance')),
  record     uuid references records(id) on delete cascade,        -- a device or a piece of equipment: the shared record
  node       uuid references net_nodes(id) on delete cascade,      -- network gear, which Technology keeps apart
  note       text,
  linked_by  uuid references people(id),
  linked_at  timestamptz not null default now()
);
select _org_table('capital_asset_links');
alter table capital_asset_links add constraint capital_asset_links_one check (num_nonnulls(record, node) = 1);
create unique index capital_asset_links_ref on capital_asset_links (org_id, list, coalesce(record, node));
create policy capital_asset_links_staff on capital_asset_links for select to authenticated using ((select app_staff('business_office')));
create policy superintendent_reads on capital_asset_links for select to authenticated using ((select reads_all()));
create table asset_mismatch_notes (
  key       text not null,
  note      text not null check (length(note) between 3 and 500),
  noted_by  uuid references people(id),
  noted_at  timestamptz not null default now()
);
select _org_table('asset_mismatch_notes');
alter table asset_mismatch_notes add primary key (org_id, key);
create policy asset_mismatch_notes_staff on asset_mismatch_notes for select to authenticated using ((select app_staff('business_office')));
create policy superintendent_reads on asset_mismatch_notes for select to authenticated using ((select reads_all()));

create function _may_find_assets() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(current_level(), 0) between 1 and 5 and (coalesce(finance_staff(), false) or app_staff('business_office', 'technology', 'work_orders') or coalesce(reads_all(), false)) $$;

-- The three lists, side by side. thing is what ties them: the shared record itself, or Finance's link to it. Who a device is
-- assigned to stays in Technology, because it can name a student.
create function _asset_lists() returns table (thing uuid, list text, ref uuid, tag text, name text, serial text, place text, cost numeric, status text)
language sql stable security definer set search_path = public as $$
  select c.asset, 'Finance', c.asset, c.tag, r.name, coalesce(d.serial, r.data ->> 'serial'),
         coalesce((select l.name from capital_asset_counts k join records l on l.id = k.location where k.asset = c.asset order by k.counted_at desc limit 1), case when r.owner_stack = 'finance' then (select name from records where id = d.location) end),
         c.cost, c.status
    from capital_assets c join records r on r.id = c.asset left join asset_details d on d.asset = c.asset where c.status in ('Proposed', 'Active', 'Disposed')
  union all
  select coalesce((select k.asset from capital_asset_links k where k.list = 'Technology' and coalesce(k.record, k.node) = e.ref), e.ref), 'Technology', e.ref, e.tag, e.name, e.serial, e.site, e.cost, e.status from it_equipment e
  union all
  select coalesce((select k.asset from capital_asset_links k where k.list = 'Maintenance' and k.record = r.id), r.id), 'Maintenance', r.id, r.key, r.name, d.serial, (select name from records where id = d.location), d.cost, 'In service'
    from records r join asset_details d on d.asset = r.id where r.kind = 'asset' and r.owner_stack is distinct from 'finance'
$$;

create function asset_find(p_q text default null, p_limit int default 50, p_offset int default 0) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare q text := nullif(trim(coalesce(p_q, '')), '');
begin
  if not _may_find_assets() then return jsonb_build_object('allowed', false, 'reason', 'The asset list is for the Business Office, Technology and Maintenance.'); end if;
  return (with a as (select * from _asset_lists()), g as (
      select a.thing, min(coalesce(a.tag, '')) as first_tag, jsonb_agg(jsonb_build_object('list', a.list, 'tag', a.tag, 'name', a.name, 'serial', a.serial, 'place', a.place, 'cost', a.cost, 'status', a.status) order by a.list) as lists
        from a group by a.thing having q is null or bool_or(concat_ws(' ', a.tag, a.name, a.serial, a.place) ilike '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%'))
    select jsonb_build_object('allowed', true, 'total', (select count(*) from g), 'in_finance', (select count(*) from a where list = 'Finance'), 'in_technology', (select count(*) from a where list = 'Technology'), 'in_maintenance', (select count(*) from a where list = 'Maintenance'),
      'rows', (select coalesce(jsonb_agg(jsonb_build_object('thing', x.thing, 'lists', x.lists) order by jsonb_array_length(x.lists) desc, x.first_tag), '[]')
                 from (select * from g order by jsonb_array_length(lists) desc, first_tag limit least(greatest(p_limit, 1), 200) offset greatest(p_offset, 0)) x)));
end $$;

-- What does not agree. Each has a key, so a person can settle it with a note and it stays off the list until it changes.
create function _asset_mismatches() returns table (key text, kind text, says text, asset uuid, list text, ref uuid)
language sql stable security definer set search_path = public as $$
  with a as (select * from _asset_lists()), f as (select * from a where a.list = 'Finance'), o as (select * from a where a.list <> 'Finance'), th as (select _setting_num('capital_asset_threshold') as n)
  -- the same tag or serial number on two lists, and nobody has said it is one thing
  select format('same|%s|%s', f.ref, o.ref), 'Maybe the same thing',
         format('Finance''s %s (%s) and %s''s %s (%s) have the same %s.', coalesce(f.tag, 'asset'), f.name, o.list, o.tag, o.name, case when lower(trim(f.serial)) = lower(trim(o.serial)) then 'serial number' else 'tag' end), f.ref, o.list, o.ref
    from f join o on o.thing <> f.thing and (lower(trim(f.serial)) = lower(trim(o.serial)) or lower(trim(f.tag)) = lower(trim(o.tag)))
  union all
  select format('gone|%s|%s', f.ref, o.ref), 'Disposed of, still in service', format('Finance disposed of %s (%s), and %s still lists it as %s.', f.tag, f.name, o.list, lower(o.status)), f.ref, o.list, o.ref
    from f join o on o.thing = f.thing where f.status = 'Disposed' and o.status not in ('Retired', 'Disposed')
  union all
  select format('retired|%s|%s', f.ref, o.ref), 'Retired, still on the register', format('%s retired %s (%s), and it is still on Finance''s register.', o.list, o.tag, o.name), f.ref, o.list, o.ref
    from f join o on o.thing = f.thing where f.status = 'Active' and o.status in ('Retired', 'Disposed')
  union all
  select format('place|%s|%s|%s|%s', f.ref, o.ref, f.place, o.place), 'In two places', format('Finance counted %s (%s) at %s. %s has it at %s.', f.tag, f.name, f.place, o.list, o.place), f.ref, o.list, o.ref
    from f join o on o.thing = f.thing where f.status = 'Active' and f.place is not null and o.place is not null and f.place <> o.place and o.status not in ('Retired', 'Disposed')
  union all
  select format('missing|%s', o.ref), 'Not on the register', format('%s''s %s (%s) cost %s, at or above the district''s threshold, and Finance does not have it.', o.list, o.tag, o.name, money_text(o.cost)), null, o.list, o.ref
    from o, th where o.cost >= th.n and o.status not in ('Retired', 'Disposed') and not exists (select 1 from f where f.thing = o.thing)
  union all
  select format('alone|%s', f.ref), 'Only Finance has it', format('Neither Technology nor Maintenance has %s (%s).', coalesce(f.tag, 'an untagged asset'), f.name), f.ref, null, null
    from f where f.status = 'Active' and not exists (select 1 from o where o.thing = f.thing)
      and not exists (select 1 from o where lower(trim(f.serial)) = lower(trim(o.serial)) or lower(trim(f.tag)) = lower(trim(o.tag)))
$$;

create function asset_mismatches() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare may text := check_authority(current_person_id(), 'finance.asset.manage', dept_for('accounts_payable'));
begin
  if not _may_find_assets() then return jsonb_build_object('allowed', false, 'reason', 'The asset list is for the Business Office, Technology and Maintenance.'); end if;
  return (with m as (select x.*, n.note, n.noted_at, (select full_name from people where id = n.noted_by) as noted_by from _asset_mismatches() x left join asset_mismatch_notes n on n.key = x.key)
    select jsonb_build_object('allowed', true, 'can_settle', may is null, 'threshold', _setting_num('capital_asset_threshold'),
      'open', (select coalesce(jsonb_agg(jsonb_build_object('key', m.key, 'kind', m.kind, 'says', m.says, 'asset', m.asset, 'list', m.list, 'ref', m.ref) order by m.kind, m.says), '[]') from m where m.note is null),
      'settled', (select coalesce(jsonb_agg(jsonb_build_object('key', m.key, 'kind', m.kind, 'says', m.says, 'note', m.note, 'by', m.noted_by, 'at', m.noted_at) order by m.noted_at desc), '[]') from m where m.note is not null)));
end $$;

create function link_asset_record(p_asset uuid, p_list text, p_ref uuid, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('finance.asset.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from capital_assets where asset = p_asset and status in ('Active', 'Proposed', 'Disposed'))
     or not exists (select 1 from _asset_lists() x where x.list = p_list and x.ref = p_ref and p_list <> 'Finance') then
    return jsonb_build_object('allowed', false, 'reason', 'Choose an asset on the register and a record on Technology''s or Maintenance''s list. Both are needed to tie them together.');
  end if;
  if exists (select 1 from capital_asset_links where list = p_list and coalesce(record, node) = p_ref) or exists (select 1 from capital_assets where asset = p_ref) then
    return jsonb_build_object('allowed', false, 'reason', 'That record is already tied to an asset on the register. Untie it there first.');
  end if;
  insert into capital_asset_links (asset, list, record, node, note, linked_by) select p_asset, p_list, r.id, case when r.id is null then p_ref end, nullif(left(trim(p_note), 300), ''), current_person_id()
    from (select p_ref as x) z left join records r on r.id = z.x;
  perform write_audit('finance.asset.manage', 'Allowed', format('Asset %s is %s''s %s', (select tag from capital_assets where asset = p_asset), p_list, (select tag from _asset_lists() x where x.list = p_list and x.ref = p_ref)));
  return a;
end $$;
create function unlink_asset_record(p_list text, p_ref uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; gone uuid;
begin
  a := authorize('finance.asset.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from capital_asset_links where list = p_list and coalesce(record, node) = p_ref returning asset into gone;
  if gone is null then return jsonb_build_object('allowed', false, 'reason', 'Those two are not tied together. Reopen the asset to see what it is tied to.'); end if;
  perform write_audit('finance.asset.manage', 'Allowed', format('Asset %s is no longer tied to %s''s record %s', (select tag from capital_assets where asset = gone), p_list, p_ref));
  return a;
end $$;
create function settle_asset_mismatch(p_key text, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; said text;
begin
  a := authorize('finance.asset.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select says into said from _asset_mismatches() where key = p_key;
  if said is null then return jsonb_build_object('allowed', false, 'reason', 'That one is no longer on the list. Reopen the list to see what is left.'); end if;
  if length(trim(coalesce(p_note, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say what you found, so the next person does not look again. A few words are enough.'); end if;
  insert into asset_mismatch_notes (key, note, noted_by) values (p_key, left(trim(p_note), 500), current_person_id())
    on conflict (org_id, key) do update set note = excluded.note, noted_by = excluded.noted_by, noted_at = now();
  perform write_audit('finance.asset.manage', 'Allowed', format('Settled: %s %s', said, left(trim(p_note), 200)));
  return a;
end $$;

-- Finance's tag may point at a device as well as at equipment: it is the same shared record
do $$ begin
  perform pg_temp.swap('add_capital_asset(text,numeric,date,text,uuid)', $x$select id into aid from records where kind = 'asset' and key = p_asset_key;$x$, $x$select id into aid from records where kind in ('asset', 'device') and key = p_asset_key order by kind limit 1;$x$);
  perform pg_temp.swap('audit_working_papers(date)', $x$'note', 'Cost only. No depreciation is kept, because the capital asset guidance has not been supplied.'$x$, $x$'note', 'Cost only. The depreciation schedule for a finished year is on Capital assets, under Depreciation.'$x$);
end $$;

-- ------------------------------------------------------------------ Technology hears that Finance disposed of a device
create function technology_on_asset_disposed(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; x record; tid text;
begin
  select payload into e from events where id = p_event;
  if not exists (select 1 from org_stacks where stack_id = 'technology') then return; end if;
  for x in select i.ref, i.tag, i.name, i.source from it_equipment i where i.status not in ('Retired', 'Disposed')
             and (i.ref = (e ->> 'asset')::uuid or i.ref in (select coalesce(k.record, k.node) from capital_asset_links k where k.list = 'Technology' and k.asset = (e ->> 'asset')::uuid)) loop
    if exists (select 1 from it_tickets where title = 'Retire ' || x.tag || ': Finance disposed of it' and status not in ('Resolved', 'Closed')) then continue; end if;
    insert into it_tickets (title, detail, category, priority, status, requester, channel, device, trace)
      values ('Retire ' || x.tag || ': Finance disposed of it', format('%s left the district under %s. Wipe it, take it off the network and mark it retired.', x.name, coalesce(e ->> 'board_action', 'a board action')),
              'Device', 'Medium', 'New', 'Business Office', 'Business Office', case when x.source = 'device' then x.ref end, p_event) returning id into tid;
    perform _publish('technology.ticket.opened', jsonb_build_object('ticket', tid, 'priority', 'Medium', 'location', null, 'assigned_to', null), p_event);
  end loop;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('technology', 'finance.asset.disposed', 'Open a ticket to wipe and retire a device that Finance disposed of', 'technology_on_asset_disposed');

-- ================================================================== loading the register from files
create function load_capital_asset(p_tag text, p_name text, p_asset_number text, p_cost numeric, p_acquired_on date, p_class text, p_in_service_on date, p_salvage numeric, p_campus text, p_serial text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; aid uuid; loc uuid; t text := trim(coalesce(p_tag, '')); had boolean;
begin
  a := authorize('finance.asset.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if t = '' or coalesce(p_cost, 0) <= 0 or p_acquired_on is null then return jsonb_build_object('allowed', false, 'reason', 'The tag, the cost or the date acquired is missing. Fill in all three.'); end if;
  if p_acquired_on > _access_today() then return jsonb_build_object('allowed', false, 'reason', 'The date acquired is in the future. Use the day the district took it.'); end if;
  if p_campus is not null then
    select id into loc from records where kind = 'location' and key = p_campus;
    if loc is null then return jsonb_build_object('allowed', false, 'reason', format('There is no campus or building %s. Check the location key on the Campuses list.', p_campus)); end if;
  end if;
  select asset into aid from capital_assets where tag = t;
  had := aid is not null;
  if had and exists (select 1 from capital_assets c where c.asset = aid and (c.cost, c.acquired_on) is distinct from (p_cost::numeric(16,2), p_acquired_on))
     and exists (select 1 from depreciation_lines l join _depreciation_live() d on d.id = l.run where l.asset = aid) then
    return jsonb_build_object('allowed', false, 'reason', format('Tag %s has depreciation in an entry, so its cost and date stay as they are. Reverse that entry first, or leave them out of the row.', t));
  end if;
  if not had then
    if p_asset_number is not null then
      select id into aid from records where kind in ('asset', 'device') and key = p_asset_number order by kind limit 1;
      if aid is null then return jsonb_build_object('allowed', false, 'reason', format('There is no asset or device %s. Leave the column blank to add a new one.', p_asset_number)); end if;
      if exists (select 1 from capital_assets where asset = aid) then return jsonb_build_object('allowed', false, 'reason', format('%s is already on the register with another tag. Use that tag, or correct the asset number.', p_asset_number)); end if;
    else
      if length(trim(coalesce(p_name, ''))) < 2 then return jsonb_build_object('allowed', false, 'reason', 'A new asset needs a name. Add what it is, such as Walk-in freezer.'); end if;
      insert into records (kind, key, name, owner_stack, created_by) values ('asset', 'FA-' || t, trim(p_name), 'finance', current_person_id()) returning id into aid;
      insert into asset_details (asset, location, cost, acquired, source, serial) values (aid, loc, p_cost, p_acquired_on, 'Loaded by the Business Office', nullif(trim(p_serial), ''));
    end if;
    insert into capital_assets (asset, tag, cost, acquired_on, status, confirmed_by, confirmed_at) values (aid, t, p_cost, p_acquired_on, 'Active', current_person_id(), now());
  else
    update capital_assets set cost = p_cost, acquired_on = p_acquired_on where asset = aid and (cost, acquired_on) is distinct from (p_cost::numeric(16,2), p_acquired_on);
  end if;
  if p_class is not null then
    if not exists (select 1 from asset_classes where code = p_class) then return jsonb_build_object('allowed', false, 'reason', format('There is no class %s. Load Asset classes first.', p_class)); end if;
    if exists (select 1 from capital_assets c where c.asset = aid and (c.class, c.in_service_on, c.salvage_value) is distinct from (p_class, coalesce(p_in_service_on, p_acquired_on), p_salvage::numeric(16,2))) then return set_asset_depreciation(aid, p_class, p_in_service_on, p_salvage); end if;
  end if;
  return a || jsonb_build_object('tag', t, 'new', not had);
end $$;
do $do$ begin perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'account_codes' then$x$, $x$  when 'asset_classes' then
    perform _ok(save_asset_class(_cell(r,'code'), _cell(r,'name'), _cell(r,'life_years')::numeric, coalesce(_cell(r,'salvage_percent')::numeric, 0), _cell(r,'expense_account'), _cell(r,'accumulated_account'), _cell(r,'basis')));
    return 'Class ' || _cell(r,'code');
  when 'capital_assets' then
    perform _ok(load_capital_asset(_cell(r,'tag'), _cell(r,'name'), _cell(r,'asset_number'), _cell(r,'cost')::numeric, _cell(r,'acquired_on')::date, _cell(r,'class'), _cell(r,'in_service_on')::date, _cell(r,'salvage_value')::numeric, _cell(r,'location_key'), _cell(r,'serial')));
    return 'Asset ' || _cell(r,'tag');
  when 'account_codes' then$x$); end $do$;
insert into app_stack_imports (stack, kind) values ('business_office', 'asset_classes'), ('business_office', 'capital_assets');
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('asset_classes', 'Asset classes', 'The district''s own classes of capital asset, with the useful life its capitalization policy gives each one. K12 Stack supplies no lives. A class with no life is not depreciated, such as land. Load the chart of accounts first. A code already on file is replaced, unless a year of depreciation already uses it.', 'The finance chief', '[{"name": "code", "required": true, "type": "text", "help": "A short code.", "example": "VEH"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Vehicles"}, {"name": "life_years", "required": false, "type": "number", "help": "The district''s useful life in years. Blank means not depreciated.", "example": "9"}, {"name": "salvage_percent", "required": false, "type": "number", "help": "What it is worth at the end, as a percent of its cost. Defaults to 0.", "example": "5"}, {"name": "expense_account", "required": false, "type": "account key", "help": "The account depreciation is charged to. Required with a life.", "example": "DEP-EXP"}, {"name": "accumulated_account", "required": false, "type": "account key", "help": "The account it builds up in, in the same fund. Required with a life.", "example": "DEP-ACC"}, {"name": "basis", "required": false, "type": "text", "help": "Where the life comes from. Required with a life.", "example": "Capitalization policy, made up for this example"}]'::jsonb, 96),
  ('capital_assets', 'Capital assets', 'The register from the system before this one, by tag. Load Asset classes first. Give the asset number when Technology or Maintenance already keeps the item, so it stays one record. A tag already on file is updated, unless its depreciation is already in an entry.', 'Accounts Payable (Specialist and above)', '[{"name": "tag", "required": true, "type": "text", "help": "The number on the sticker. Each is used once.", "example": "FA-10442"}, {"name": "name", "required": false, "type": "text", "help": "Required for an item no one else keeps.", "example": "Walk-in freezer"}, {"name": "asset_number", "required": false, "type": "text", "help": "Technology''s device or Maintenance''s asset number, when it is on their list.", "example": ""}, {"name": "cost", "required": true, "type": "number", "help": "", "example": "18500.00"}, {"name": "acquired_on", "required": true, "type": "date", "help": "", "example": "2024-08-01"}, {"name": "class", "required": false, "type": "text", "help": "A code from Asset classes.", "example": "KITCH"}, {"name": "in_service_on", "required": false, "type": "date", "help": "Defaults to the date acquired.", "example": "2024-08-15"}, {"name": "salvage_value", "required": false, "type": "number", "help": "In dollars. Blank uses the class''s percent.", "example": ""}, {"name": "location_key", "required": false, "type": "location key", "help": "The campus or building.", "example": "RBE"}, {"name": "serial", "required": false, "type": "text", "help": "", "example": "WF-2291"}]'::jsonb, 97)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

update import_kinds set in_pieces = true where kind = 'capital_assets';

revoke all on function _depreciation(int), _depreciation_live(int), _asset_lists(), _asset_mismatches(), _may_find_assets(), technology_on_asset_disposed(bigint),
  load_capital_asset(text, text, text, numeric, date, text, date, numeric, text, text) from public, anon, authenticated;
select _hand_functions_to_app();
