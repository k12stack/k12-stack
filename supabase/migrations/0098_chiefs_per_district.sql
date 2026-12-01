-- 0098. A district's chief tier is the district's own (owner decision, Nov 2026).
--
-- The structure was asserted globally: chief_catalog listed seven offices outside the org wall, stack_catalog.chief
-- bound every stack to one of them NOT NULL, and _ensure_chiefs() gave every district all seven whether it had them
-- or not. That fails the owner's own global-or-per-district rule (2026-11-30): the test is "would two districts ever
-- hold different values here?", and chief structure is the clearest yes in the system. One district has a Deputy
-- Superintendent of Operations; another has a superintendent who is also the business manager.
--
-- What was already right, and is left alone: authority never read the catalog. chief_over() walks the district's own
-- org chart (department -> reports_to -> a unit of kind 'chief' -> head_person), and approval_limit() goes through
-- chief_over(). save_org_unit() already creates and renames offices, and assign_department_to_chief() already moves a
-- department between them and announces core.department.moved. The settings registry was already clean too: every
-- setting is owned by 'architect', 'board', 'cfo' or 'department:<stack>', and the department case resolves through
-- chief_over(), so no setting names a chief office. The engine has always been district-flexible.
--
-- So this migration changes only the things that asserted the assignment as fact:
--   1. stack_catalog.chief becomes default_chief, nullable: a suggestion the setup wizard starts from, not a fact.
--   2. chief_catalog becomes chief_defaults, named for what it is -- the suggested office list, universal, and
--      legitimately global because no district changes it. A district's actual offices are org_units of kind
--      'chief', which they always were.
--   3. A district gets the offices it needs, not all seven.
--   4. Two offices stay fixed. The System Architect is not a chief at all (L6, never approves, holds no department
--      role). The CFO is required because finance and legal settings bind to one accountable office: the board sets
--      the purchasing threshold and approval limits and policy validation hang off it. Required means the office
--      exists, not that it is a separate person -- account_hats already lets one person hold it in a small district.
--      No statute is cited for this: it is the system's own rule until someone verifies one (knowledge base rule 4).
--   5. Nothing resolves a chief by a hardcoded id any more.

-- ---------------------------------------------------------------- 1. resolving a chief from the org chart

-- The person heading the chief office a department reports to. This replaces every `org_units where id = '<chief>'`
-- lookup: it asks the district's own chart instead of assuming an office exists under a known name.
create or replace function chief_head_over(p_dept text) returns uuid
language sql stable security definer set search_path = public as $$
  select c.head_person from org_units d join org_units c on c.id = d.reports_to
   where d.id = p_dept and d.kind = 'department' and c.kind in ('chief', 'superintendent')
$$;

-- Which office this district has each stack under, worked out from the chart rather than the catalog. A stack with
-- departments under more than one office reports them all, because that is a real state a district can arrange and
-- the screens should show it rather than pick one.
create or replace function stack_chiefs()
returns table (app_id text, chief text, chief_name text, head_person uuid, departments int)
language sql stable security definer set search_path = public as $$
  select x.app_id, c.id, c.name, c.head_person, count(*)::int
    from catalog_departments x
    join org_units d on d.id = x.department_id and d.kind = 'department'
    join org_units c on c.id = d.reports_to and c.kind in ('chief', 'superintendent')
   group by x.app_id, c.id, c.name, c.head_person
   order by x.app_id, c.id
$$;

-- ---------------------------------------------------------------- 2. the catalog stops asserting the assignment

alter table stack_catalog rename column chief to default_chief;
alter table stack_catalog alter column default_chief drop not null;
comment on column stack_catalog.default_chief is
  'The office the setup wizard suggests for this stack. Not the district''s structure: that is org_units (kind = chief) and each department''s reports_to, which the district changes with save_org_unit and assign_department_to_chief.';

alter table chief_catalog rename to chief_defaults;
comment on table chief_defaults is
  'The suggested chief offices a district may adopt at setup. Universal and global: no district changes this list. A district''s own offices are org_units of kind ''chief'', which it may rename, add to and remove from.';

-- ---------------------------------------------------------------- 3. a district gets the offices it needs

-- Was: every district got all seven offices. Now: the CFO always, because finance settings bind to it, plus the
-- offices the stacks being turned on suggest. A district adds any others itself with save_org_unit.
-- Dropped first on purpose: adding a defaulted argument with `create or replace` leaves the old zero-argument
-- function in place as a separate overload, and every existing `_ensure_chiefs()` call then fails as ambiguous.
drop function if exists _ensure_chiefs();

create or replace function _ensure_chiefs(p_app_ids text[] default null) returns int
language plpgsql set search_path = public as $$
declare o uuid := current_org(); n int;
begin
  if o is null or not exists (select 1 from org_units where org_id = o and id = 'supt') then return 0; end if;
  insert into org_units (org_id, id, name, kind, reports_to)
    select o, c.id, c.title, 'chief', 'supt' from chief_defaults c
     where c.id = 'cfo'                                   -- required: finance and legal settings bind to it
        or p_app_ids is null                              -- no list given: offer the full default tier (first setup)
        or c.id in (select default_chief from stack_catalog where app_id = any (p_app_ids))
     order by c.sort
    on conflict (org_id, id) do nothing;
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function _ensure_chiefs(text[]) from public;

-- _enable_stacks passes the stacks it is turning on, so only their offices are created, and a stack whose
-- default_chief is null (or whose office the district removed) lands under the superintendent rather than failing.
create or replace function _enable_stacks(p_app_ids text[], p_director uuid) returns int
language plpgsql security definer set search_path = public as $$
declare d record; n int := 0; o uuid := current_org(); tpl uuid; reports text;
begin
  if o is null then raise exception 'No organization.'; end if;
  perform _ensure_chiefs(p_app_ids);
  select id into tpl from organizations where kind = 'demo' and status = 'Active' and id <> o order by created_at limit 1;
  if tpl is null then select id into tpl from organizations where id <> o and kind = 'district' order by created_at limit 1; end if;
  for d in select c.app_id, c.default_chief, x.department_id, x.department_name, x.stack_id
             from stack_catalog c join catalog_departments x on x.app_id = c.app_id
            where c.app_id = any (p_app_ids) and c.status = 'live'
            order by c.sort, x.sort loop
    -- the suggestion, but only if this district actually has that office; otherwise the superintendent holds it
    -- until someone assigns it, which is a visible, fixable state rather than a failed setup.
    select case when exists (select 1 from org_units u where u.org_id = o and u.id = d.default_chief
                               and u.kind in ('chief', 'superintendent'))
                then d.default_chief else 'supt' end into reports;
    insert into org_units (org_id, id, name, kind, reports_to, head_person)
      values (o, d.department_id, d.department_name, 'department', reports, p_director)
      on conflict (org_id, id) do nothing;
    insert into department_stacks (org_id, department_id, stack_id) values (o, d.department_id, d.stack_id) on conflict do nothing;
    if p_director is not null then
      insert into role_assignments (org_id, person_id, department_id, role)
        values (o, p_director, d.department_id, 'Director') on conflict (person_id, department_id) do nothing;
    end if;
    if tpl is not null and not exists (select 1 from authority_rules where org_id = o and department = d.department_id) then
      insert into authority_rules (org_id, action, role_min, level_min, note, department)
        select o, action, role_min, level_min, note, department from authority_rules
         where org_id = tpl and person_id is null and department = d.department_id;
    end if;
    insert into org_stacks (org_id, stack_id) values (o, d.stack_id) on conflict do nothing;
  end loop;
  select count(*) into n from stack_catalog where app_id = any (p_app_ids) and status = 'live';
  return n;
end $$;

-- ---------------------------------------------------------------- 4. nothing resolves a chief by a hardcoded id

-- Both of these asked for the office literally named 'chro'. A district that calls it something else, or has folded
-- HR under another office, got the fallback silently. They now ask the chart who is over Human Resources.
create or replace function _er_hr_head() returns uuid language sql stable security definer set search_path = public as $$
  select coalesce((select head_person from org_units where id = 'human_resources'), chief_head_over('human_resources'))
$$;

create or replace function _er_level_decider(p_person uuid, p_level int) returns uuid
language sql stable security definer set search_path = public as $$
  select case p_level
    when 1 then coalesce(hr_supervisor(p_person), _er_hr_head())
    when 2 then coalesce(chief_head_over('human_resources'), _er_hr_head())
    else null end
$$;

-- ---------------------------------------------------------------- 5. the relationship map stops implying ownership

-- stack_relationships exposed stack_catalog.chief as from_chief/to_chief. After the rename that silently became the
-- *default* office, which reads as a claim about the district. The columns are renamed to say what they are. They
-- are deliberately NOT resolved through stack_chiefs(): that is SECURITY DEFINER, and a view that calls it would
-- resolve chief data with the function's privileges rather than the reader's, which is what the security_invoker
-- rule in core/tests/orgs.test.sql exists to prevent. Screens that need the district's answer call stack_chiefs()
-- themselves, which is what Core > Stacks does.
--
-- Recreated rather than replaced because a column cannot be renamed by `create or replace view`, and recreated
-- WITH (security_invoker = true): `create or replace view` resets reloptions, so the option has to be restated or
-- the wall stops applying to everyone reading it.
drop view if exists stack_relationships;
create view stack_relationships with (security_invoker = true) as
  select coalesce(pc.app_id, 'core') as from_app,
         coalesce(pc.name, 'Core Stack') as from_name,
         pc.default_chief as from_default_chief,
         sc.app_id as to_app,
         sc.name as to_name,
         sc.default_chief as to_default_chief,
         s.pattern as event,
         s.purpose
    from subscriptions s
    join catalog_departments sd on sd.stack_id = s.stack
    join stack_catalog sc on sc.app_id = sd.app_id
    left join catalog_departments pd on pd.stack_id = split_part(s.pattern, '.', 1)
    left join stack_catalog pc on pc.app_id = pd.app_id;
grant select on stack_relationships to authenticated, anon;

-- ---------------------------------------------------------------- 6. the one function with the old name baked in

-- 0015 builds create_organization by rewriting its own body text, so the rename above does not reach it: its stored
-- source still says `select id from chief_catalog`, and signing up a new organization fails on a table that no
-- longer exists. Re-patched the same way 0015 wrote it, and it raises rather than guessing if the text has moved.
do $$
declare def text; old text := 'select id from chief_catalog';
begin
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'create_organization' and p.prokind = 'f';
  if def is null or position(old in def) = 0 then
    raise exception 'chiefs: create_organization no longer selects from chief_catalog; update this migration';
  end if;
  execute replace(def, old, 'select id from chief_defaults');
end $$;

select _hand_functions_to_app();
