-- K12 Stack: the stack launcher.
-- Demo logins are grouped by stack, so the app opens on the stacks (as on k12stack.org) instead of job titles.
-- Inside a stack, a visitor can switch between that stack's roles (clerk, manager, director) to see approvals work.
-- Also adds read-only views the stack screens use. No new write paths.

-- ===========================================================================
-- 1. Demo logins belong to a stack
-- ===========================================================================
alter table demo_personas
  add column if not exists stack text,         -- 'core', 'business_office', 'purchasing', 'work_orders', 'facility_rentals', 'projects'
  add column if not exists role_label text,    -- what the role switcher shows: 'AP Clerk', 'Director of Maintenance'
  add column if not exists is_default boolean not null default false;  -- the role a stack opens as

create unique index if not exists demo_personas_one_default on demo_personas (stack) where is_default;

-- whoami also says which stack the demo login belongs to
create or replace function whoami() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'person', (select jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title, 'level', p.level, 'demo', p.demo)
               from people p where p.id = current_person_id()),
    'renter_org', (select jsonb_build_object('id', o.id, 'name', o.name, 'status', o.status) from rental_orgs o where o.id = current_renter_org()),
    'roles', (select coalesce(jsonb_agg(jsonb_build_object('department', a.department_id, 'role', a.role, 'base', r.base)), '[]')
              from role_assignments a join roles r on r.name = a.role where a.person_id = current_person_id() and assignment_active(a)),
    'chief_of', (select coalesce(jsonb_agg(u.id), '[]') from org_units u where u.kind = 'chief' and u.head_person = current_person_id()),
    'persona', (select persona from demo_sessions where auth_user_id = auth.uid()),
    'stack', (select d.stack from demo_sessions s join demo_personas d on d.key = s.persona where s.auth_user_id = auth.uid()),
    'role_label', (select d.role_label from demo_sessions s join demo_personas d on d.key = s.persona where s.auth_user_id = auth.uid()),
    'demo_mode', demo_mode(),
    'district', (select value #>> '{}' from settings where key = 'district_name'))
$$;

-- ===========================================================================
-- 2. Read-only views for the stack screens (row-level security of the base tables applies)
-- ===========================================================================

-- Budget by account: budget, open encumbrances, expenses, available (same arithmetic as budget_available)
create or replace view budget_status with (security_invoker = true) as
select r.id as account, r.key, r.name, b.fiscal_year, b.amount as budget, b.is_grant,
       coalesce(sum(case l.kind when 'encumbrance' then l.amount when 'liquidation' then -l.amount end), 0) as encumbered,
       coalesce(sum(l.amount) filter (where l.kind = 'expense'), 0) as spent,
       b.amount - coalesce(sum(case l.kind when 'expense' then l.amount when 'encumbrance' then l.amount when 'liquidation' then -l.amount end), 0) as available
from budget_lines b
join records r on r.id = b.account
left join ledger l on l.account = b.account and l.fiscal_year = b.fiscal_year
group by r.id, r.key, r.name, b.fiscal_year, b.amount, b.is_grant;

-- Contracts with what is left under the board-approved limit
create or replace view contract_status with (security_invoker = true) as
select c.contract, k.key, k.name, v.name as vendor, c.what, c.method, c.nte, c.starts, c.ends, c.board_action,
       c.spent_before + coalesce((select sum(p.amount) from purchase_orders p where p.contract = c.contract and p.status <> 'Cancelled'), 0) as used,
       c.nte - c.spent_before - coalesce((select sum(p.amount) from purchase_orders p where p.contract = c.contract and p.status <> 'Cancelled'), 0) as remaining,
       case when c.ends < current_date then 'Expired' when c.ends < current_date + 90 then 'Ends within 90 days' else 'Active' end as state
from contract_terms c join records k on k.id = c.contract join records v on v.id = c.vendor;

-- Vendors with compliance flags and twelve months of purchase orders
create or replace view vendor_status with (security_invoker = true) as
select r.id as vendor, r.key, r.name, coalesce(p.w9_on_file, false) as w9_on_file, coalesce(p.ciq_on_file, false) as ciq_on_file,
       coalesce(p.basis, 'None on file') as basis, coalesce(p.exempt, false) as exempt,
       coalesce((select sum(o.amount) from purchase_orders o where o.vendor = r.id and o.status <> 'Cancelled' and o.issued_at > now() - interval '12 months'), 0) as po_12mo,
       (select count(*) from contract_terms c where c.vendor = r.id and c.ends >= current_date) as active_contracts
from records r left join vendor_profiles p on p.vendor = r.id
where r.kind = 'vendor';

-- Assets with location, age and preventive maintenance state
create or replace view asset_status with (security_invoker = true) as
select a.id as asset, a.key, a.name, l.key as location_key, l.name as location, d.category, d.make, d.model, d.cost, d.acquired,
       d.life_years, d.replacement_cost, d.pm_interval_days, d.next_pm,
       case when d.acquired is null or d.life_years is null then null
            else round(extract(epoch from age(current_date, d.acquired)) / 31557600 / d.life_years * 100) end as life_used_pct,
       case when d.next_pm is null then 'No schedule' when d.next_pm < current_date then 'PM overdue'
            when d.next_pm <= current_date + 14 then 'PM due soon' else 'Current' end as pm_state,
       (select count(*) from work_orders w where w.asset = a.id and w.status <> 'Completed') as open_work
from records a left join asset_details d on d.asset = a.id left join records l on l.id = d.location
where a.kind = 'asset';

do $$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on budget_status, contract_status, vendor_status, asset_status from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke all on budget_status, contract_status, vendor_status, asset_status from authenticated';
    execute 'grant select on budget_status, contract_status, vendor_status, asset_status to authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant all on budget_status, contract_status, vendor_status, asset_status to service_role';
  end if;
end $$;

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname = 'whoami' loop
    execute format('revoke execute on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke execute on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('grant execute on function %s to authenticated', f); end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then execute format('grant execute on function %s to service_role', f); end if;
  end loop;
end $$;
