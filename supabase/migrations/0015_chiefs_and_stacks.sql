-- 0015 Chiefs and stacks: who owns what, with no overlap (approved by the owner, Nov 2026)
--
-- Six chief offices, each reporting to the Superintendent. Every stack belongs to exactly one chief.
-- Every department belongs to exactly one stack, and every database module (stacks.id) to exactly one stack,
-- so no two stacks share a screen, a department or a table. Inside a department the roles are the same five:
-- Clerk < Specialist < Manager < Assistant Director < Director.
--
--   Superintendent
--   ├─ COO  Chief Operations Officer      Work Order, Facility Rental, Project Management, Energy*, Transportation*
--   ├─ CFO  Chief Financial Officer       Finance and Business Office (Purchasing + Accounts Payable)
--   ├─ CHRO Chief Human Resources Officer Human Resource*
--   ├─ CTO  Chief Technology Officer      Information Technology*
--   ├─ COS  Chief of Staff                Board and Governance*
--   └─ CCO  Chief Communications Officer  Communications*
--   (* coming soon: listed in the wizard, not yet selectable)
--
-- The Purchasing Stack is merged into the CFO's Finance and Business Office Stack. Organizations that had either half
-- now have both.

-- ===========================================================================
-- 1. The chiefs (shared reference data, the same in every organization)
-- ===========================================================================
create table chief_catalog (
  id text primary key,                 -- the chief's org unit id in every organization
  title text not null unique,
  short text not null unique,
  sort int not null
);
insert into chief_catalog values
  ('coo',  'Chief Operations Officer',       'COO',             1),
  ('cfo',  'Chief Financial Officer',        'CFO',             2),
  ('chro', 'Chief Human Resources Officer',  'CHRO',            3),
  ('cto',  'Chief Technology Officer',       'CTO',             4),
  ('cos',  'Chief of Staff',                 'Chief of Staff',  5),
  ('cco',  'Chief Communications Officer',   'CCO',             6);

-- Database modules the new stacks will use
insert into stacks (id, name) values ('energy', 'Energy'), ('communications', 'Communications') on conflict (id) do nothing;

-- ===========================================================================
-- 2. The stack catalog: one row per stack, one chief per stack, its departments below it
-- ===========================================================================
drop table stack_catalog cascade;
create table stack_catalog (
  app_id text primary key,                                   -- its id in the app (#/work_orders)
  name text not null unique,
  chief text not null references chief_catalog(id),
  status text not null default 'live' check (status in ('live', 'coming_soon')),
  sort int not null
);
create table catalog_departments (
  department_id text primary key,                            -- a department belongs to one stack
  app_id text not null references stack_catalog(app_id) on delete cascade,
  department_name text not null,
  stack_id text not null unique references stacks(id),       -- a database module belongs to one stack
  sort int not null default 1
);
insert into stack_catalog (app_id, name, chief, status, sort) values
  ('work_orders',      'Work Order Stack',                    'coo',  'live',         1),
  ('facility_rentals', 'Facility Rental Stack',               'coo',  'live',         2),
  ('projects',         'Project Management Stack',            'coo',  'live',         3),
  ('energy',           'Energy Management Stack',             'coo',  'coming_soon',  4),
  ('transportation',   'Transportation Stack',                'coo',  'coming_soon',  5),
  ('business_office',  'Finance and Business Office Stack',   'cfo',  'live',        10),
  ('hr',               'Human Resource Stack',                'chro', 'coming_soon', 20),
  ('technology',       'Information Technology Stack',        'cto',  'coming_soon', 30),
  ('governance',       'Board and Governance Stack',          'cos',  'coming_soon', 40),
  ('communications',   'Communications Stack',                'cco',  'coming_soon', 50);
insert into catalog_departments (department_id, app_id, department_name, stack_id, sort) values
  ('maintenance',      'work_orders',      'Maintenance',                        'facilities',     1),
  ('facility_rentals', 'facility_rentals', 'Facility Rentals',                   'rentals',        1),
  ('construction',     'projects',         'Construction and Capital Projects',  'capital',        1),
  ('energy',           'energy',           'Energy Management',                  'energy',         1),
  ('transportation',   'transportation',   'Transportation',                     'transportation', 1),
  ('purchasing',       'business_office',  'Purchasing',                         'procurement',    1),
  ('accounts_payable', 'business_office',  'Accounts Payable',                   'finance',        2),
  ('human_resources',  'hr',               'Human Resources',                    'people',         1),
  ('technology',       'technology',       'Information Technology',             'technology',     1),
  ('board_services',   'governance',       'Board Services and Governance',      'governance',     1),
  ('communications',   'communications',   'Communications',                     'communications', 1);

do $$
declare t text;
begin
  foreach t in array array['chief_catalog', 'stack_catalog', 'catalog_departments'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy read_catalog on %I for select to anon, authenticated using (true)', t);
    execute format('create policy app_all on %I for all to k12_app using (true) with check (true)', t);
    execute format('grant select on %I to anon, authenticated', t);
    execute format('grant select, insert, update, delete on %I to k12_app', t);
  end loop;
end $$;

-- Who listens to whom: the event subscriptions are shared configuration, readable by anyone
drop policy if exists read_subscriptions on subscriptions;
create policy read_subscriptions on subscriptions for select to anon, authenticated using (true);
grant select on subscriptions to anon, authenticated;

-- Stack to stack: every relationship is an event one stack publishes and another subscribes to (never a direct call)
create view stack_relationships with (security_invoker = true) as
  select coalesce(pc.app_id, 'core') as from_app, coalesce(pc.name, 'Core Stack') as from_name, pc.chief as from_chief,
         sc.app_id as to_app, sc.name as to_name, sc.chief as to_chief,
         s.pattern as event, s.purpose
    from subscriptions s
    join catalog_departments sd on sd.stack_id = s.stack
    join stack_catalog sc on sc.app_id = sd.app_id
    left join catalog_departments pd on pd.stack_id = split_part(s.pattern, '.', 1)
    left join stack_catalog pc on pc.app_id = pd.app_id;
grant select on stack_relationships to anon, authenticated, k12_app;

-- ===========================================================================
-- 3. Every organization gets all six chief offices under the Superintendent
-- ===========================================================================
-- Not SECURITY DEFINER: it runs inside trusted functions (create_organization, _enable_stacks) for the current organization.
create or replace function _ensure_chiefs() returns int
language plpgsql set search_path = public as $$
declare o uuid := current_org(); n int;
begin
  if o is null or not exists (select 1 from org_units where org_id = o and id = 'supt') then return 0; end if;
  insert into org_units (org_id, id, name, kind, reports_to)
    select o, c.id, c.title, 'chief', 'supt' from chief_catalog c order by c.sort
    on conflict (org_id, id) do nothing;
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function _ensure_chiefs() from public;

insert into org_units (org_id, id, name, kind, reports_to)
  select u.org_id, c.id, c.title, 'chief', 'supt'
    from org_units u cross join chief_catalog c
   where u.id = 'supt'
  on conflict (org_id, id) do nothing;

-- ===========================================================================
-- 4. Turning stacks on: every department of the stack, under its chief, run by the Director hat
-- ===========================================================================
create or replace function _enable_stacks(p_app_ids text[], p_director uuid) returns int
language plpgsql security definer set search_path = public as $$
declare d record; n int := 0; o uuid := current_org(); tpl uuid;
begin
  if o is null then raise exception 'No organization.'; end if;
  perform _ensure_chiefs();
  select id into tpl from organizations where kind = 'demo' and status = 'Active' and id <> o order by created_at limit 1;
  if tpl is null then select id into tpl from organizations where id <> o and kind = 'district' order by created_at limit 1; end if;
  for d in select c.app_id, c.chief, x.department_id, x.department_name, x.stack_id
             from stack_catalog c join catalog_departments x on x.app_id = c.app_id
            where c.app_id = any (p_app_ids) and c.status = 'live'
            order by c.sort, x.sort loop
    insert into org_units (org_id, id, name, kind, reports_to, head_person)
      values (o, d.department_id, d.department_name, 'department', d.chief, p_director)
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
revoke all on function _enable_stacks(text[], uuid) from public;

-- create_organization: all six chiefs, their approval rules, and only live stacks
do $$
declare def text;
  a text := 'select app_id from stack_catalog)';
  b text := 'Unknown stack.';
  c text := E',\n    (''coo'', ''Chief Operations Officer'', ''chief'', ''supt''), (''cfo'', ''Chief Financial Officer'', ''chief'', ''supt'');';
  e text := 'department in (''board'', ''supt'', ''coo'', ''cfo'')';
begin
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'create_organization';
  def := replace(def, E'\r', '');   -- functions pasted through the dashboard may carry Windows line endings
  if def is null or position(a in def) = 0 or position(b in def) = 0 or position(c in def) = 0 or position(e in def) = 0 then
    raise exception 'chiefs: create_organization changed; update this migration';
  end if;
  def := replace(def, a, 'select app_id from stack_catalog where status = ''live'')');
  def := replace(def, b, 'That stack isn''''t available yet. Pick from the live stacks.');
  def := replace(def, c, E';\n  perform _ensure_chiefs();');
  def := replace(def, e, 'department in (''board'', ''supt'') or department in (select id from chief_catalog)');
  execute def;
end $$;

-- add_stacks: only live stacks
do $$
declare def text; a text := '  n := _enable_stacks(p_app_ids, dir);';
begin
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'add_stacks';
  def := replace(def, E'\r', '');   -- functions pasted through the dashboard may carry Windows line endings
  if def is null or position(a in def) = 0 then raise exception 'chiefs: add_stacks changed; update this migration'; end if;
  execute replace(def, a, E'  if exists (select 1 from unnest(coalesce(p_app_ids, ''{}'')) x(i)\n'
    || E'              where i not in (select app_id from stack_catalog where status = ''live'')) then\n'
    || E'    return jsonb_build_object(''allowed'', false, ''reason'', ''That stack isn''''t available yet.'');\n'
    || E'  end if;\n' || a);
end $$;

-- whoami: a live stack is on when any of its departments' modules is on
do $$
declare def text;
  a text := E'(select coalesce(jsonb_agg(c.app_id order by c.sort), ''[]'') from stack_catalog c\n              join org_stacks s on s.stack_id = c.stack_id where s.org_id = current_org())';
begin
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'whoami';
  def := replace(def, E'\r', '');   -- functions pasted through the dashboard may carry Windows line endings
  if def is null or position(a in def) = 0 then raise exception 'chiefs: whoami changed; update this migration'; end if;
  execute replace(def, a, E'(select coalesce(jsonb_agg(c.app_id order by c.sort), ''[]'') from stack_catalog c\n'
    || E'              where c.status = ''live'' and exists (select 1 from catalog_departments x join org_stacks s on s.stack_id = x.stack_id\n'
    || E'                             where x.app_id = c.app_id and s.org_id = current_org()))');
end $$;

-- The old global on/off switch changed one shared table for every district. Stacks are per organization now.
create or replace function set_stack_enabled(p_stack text, p_enabled boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform write_audit('system.stack.enable', 'Denied', 'Use add_stacks; stacks are turned on per organization.');
  return jsonb_build_object('allowed', false, 'reason', 'Stacks are turned on for your organization in Core › Stacks with Add a stack.');
end $$;

-- ===========================================================================
-- 5. Purchasing merges into the Finance and Business Office Stack: whoever had half gets the whole
-- ===========================================================================
do $$
declare g record; dir uuid;
begin
  for g in select distinct s.org_id from org_stacks s where s.stack_id in ('finance', 'procurement')
             and (select count(*) from org_stacks t where t.org_id = s.org_id and t.stack_id in ('finance', 'procurement')) = 1 loop
    perform set_config('k12.org', g.org_id::text, true);
    select a.person_id into dir from role_assignments a
     where a.org_id = g.org_id and a.role = 'Director' and a.department_id in ('purchasing', 'accounts_payable') limit 1;
    perform _enable_stacks(array['business_office'], dir);
  end loop;
  perform set_config('k12.org', '', true);
end $$;

-- Demo logins: the Purchasing roles now open the Finance and Business Office Stack
update demo_personas set is_default = false where stack = 'purchasing';   -- the merged stack keeps one default (AP Manager)
update demo_personas set stack = 'business_office', label = 'Finance and Business Office Stack' where stack in ('purchasing', 'business_office');

select _hand_functions_to_app();
