-- K12 Stack: organizations. One database, many districts, and no district can see or change another's data.
--
-- How the isolation works
--   * Every district table gets org_id, filled automatically from current_org() on insert.
--   * Every district table gets a RESTRICTIVE row-level policy: org_id = current_org(). Restrictive policies are
--     ANDed with every other policy, so no read policy, however broad, can reach another organization's rows.
--   * The server functions (SECURITY DEFINER) are owned by k12_app, a role that does NOT bypass row-level security.
--     So the same restrictive policy applies inside every function: a bug in a function can't leak or change
--     another organization's rows, because the database filters them out before the function sees them.
--   * Only a short, reviewed list of functions stays owned by postgres and works across organizations:
--     current_org() itself, the organization functions, the hourly sweep, and the public bond dashboard.
--   * Text ids that a district chooses (department ids, settings keys, job titles, cost codes, program ids) are
--     unique per organization: their keys become (org_id, id), and the foreign keys to them include org_id.
--
-- Which organization am I in? current_org(), in order:
--   1. k12.org, set (transaction-local) by trusted server code: the seed, the sweep, the public dashboard.
--      No client can set it: PostgREST exposes only functions in public, and none of them sets it from input.
--   2. The organization the signed-in user chose (user_org), if they belong to it.
--   3. The organization where the user has a staff record.
--   4. A renter's organization, through their rental organization.
--   5. A demo login's organization, through the demo persona.
-- No match means NULL, and NULL matches no row: a signed-out visitor sees nothing and can insert nothing.

-- ===========================================================================
-- 1. The application role
-- ===========================================================================
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'k12_app') then
    create role k12_app nologin nobypassrls;
  end if;
  execute format('grant k12_app to %I', current_user);         -- lets the migration hand functions to k12_app
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant authenticated to k12_app;                              -- auth.uid(), auth.jwt() and the auth schema
  end if;
end $$;
grant usage, create on schema public to k12_app;
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'extensions') then grant usage on schema extensions to k12_app; end if;
  if exists (select 1 from pg_namespace where nspname = 'auth') then grant usage on schema auth to k12_app; end if;
end $$;

-- ===========================================================================
-- 2. Organizations
-- ===========================================================================
create table organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 2 and 120),
  slug text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,48}$'),
  kind text not null default 'district' check (kind in ('district', 'demo', 'sandbox')),
  status text not null default 'Active' check (status in ('Active', 'Suspended')),
  created_by uuid,                                        -- auth user
  created_at timestamptz not null default now(),
  expires_at timestamptz,                                 -- sandboxes only
  terms_accepted_at timestamptz,
  public_slug_dashboard boolean not null default false    -- show this organization's bond dashboard at #/public/<slug>
);

-- Members: who may sign in to an organization (a staff record also counts; see current_org()).
create table org_members (
  org_id uuid not null references organizations(id) on delete cascade,
  auth_user_id uuid not null,
  role text not null default 'member' check (role in ('owner', 'member')),
  created_at timestamptz not null default now(),
  primary key (org_id, auth_user_id)
);

-- The organization a signed-in user is working in, when they belong to more than one.
create table user_org (
  auth_user_id uuid primary key,
  org_id uuid not null references organizations(id) on delete cascade,
  chosen_at timestamptz not null default now()
);

-- Which stacks an organization has turned on. Core is always on.
create table org_stacks (
  org_id uuid not null references organizations(id) on delete cascade,
  stack_id text not null references stacks(id),
  enabled_at timestamptz not null default now(),
  primary key (org_id, stack_id)
);

-- The organization that holds every row that existed before this migration (the demo district on a demo project).
insert into organizations (id, name, slug, kind, terms_accepted_at, public_slug_dashboard)
select 'a0000000-0000-0000-0000-000000000001',
       coalesce((select value #>> '{}' from settings where key = 'district_name'), 'District'),
       case when coalesce((select (value #>> '{}')::boolean from settings where key = 'demo_mode'), false) then 'demo' else 'district' end,
       case when coalesce((select (value #>> '{}')::boolean from settings where key = 'demo_mode'), false) then 'demo' else 'district' end,
       now(), true;

-- ===========================================================================
-- 4. org_id on every district table, filled from current_org()
-- ===========================================================================
-- Shared, not per district: the stack catalog, import templates, demo login catalog and sessions, event subscriptions.
drop table if exists _global; create temporary table _global (t text primary key);
insert into _global values ('organizations'), ('org_members'), ('user_org'), ('org_stacks'), ('stacks'), ('import_kinds'),
  ('demo_personas'), ('demo_sessions'), ('subscriptions');

do $$
declare t text;
begin
  for t in select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'public' and c.relkind = 'r' and c.relname not in (select g.t from _global g) order by 1 loop
    execute format('alter table %I add column org_id uuid not null default %L references organizations(id) on delete cascade',
                   t, 'a0000000-0000-0000-0000-000000000001');
    execute format('create index %I on %I (org_id)', t || '_org_id_idx', t);
  end loop;
end $$;

-- ===========================================================================
-- 4b. current_org()
-- ===========================================================================
create or replace function current_org() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    nullif(current_setting('k12.org', true), '')::uuid,
    (select u.org_id from user_org u
      where u.auth_user_id = auth.uid()
        and (exists (select 1 from org_members m where m.org_id = u.org_id and m.auth_user_id = u.auth_user_id)
             or exists (select 1 from people p where p.org_id = u.org_id and p.auth_user_id = u.auth_user_id and p.active))),
    (select p.org_id from people p where p.auth_user_id = auth.uid() and p.active order by p.created_at limit 1),
    (select m.org_id from org_members m where m.auth_user_id = auth.uid() order by m.created_at limit 1),
    (select ra.org_id from renter_accounts ra where ra.auth_user_id = auth.uid() and ra.active limit 1),
    (select p.org_id from demo_sessions s join demo_personas d on d.key = s.persona join people p on p.id = d.person
      where s.auth_user_id = auth.uid()),
    (select o.org_id from demo_sessions s join demo_personas d on d.key = s.persona join rental_orgs o on o.id = d.renter_org
      where s.auth_user_id = auth.uid())
  )
$$;


do $$
declare t text;
begin
  for t in select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'public' and c.relkind = 'r' and c.relname not in (select g.t from _global g) order by 1 loop
    execute format('alter table %I alter column org_id set default current_org()', t);
  end loop;
end $$;

-- ===========================================================================
-- 5. District-chosen text ids are unique per organization
-- ===========================================================================
-- For each table keyed by a district-chosen id: drop the foreign keys that point at it, re-key it as (org_id, id),
-- and re-create those foreign keys with org_id in front (same ON DELETE behaviour).
drop table if exists _fks; create temporary table _fks (tbl regclass, name text, cols text, reftbl regclass, refcols text, ondelete text);

do $$
declare
  t text; pk text; pkcols text; f record;
  keyed text[] := array['org_units', 'roles', 'settings', 'inspection_templates', 'rental_equipment',
                        'capital_programs', 'funding_sources', 'bond_series', 'cost_codes'];
begin
  -- remember and drop the foreign keys
  insert into _fks
  select c.conrelid::regclass, c.conname,
         (select string_agg(quote_ident(a.attname), ', ' order by k.ord) from unnest(c.conkey) with ordinality k(n, ord)
            join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.n),
         c.confrelid::regclass,
         (select string_agg(quote_ident(a.attname), ', ' order by k.ord) from unnest(c.confkey) with ordinality k(n, ord)
            join pg_attribute a on a.attrelid = c.confrelid and a.attnum = k.n),
         case c.confdeltype when 'c' then 'cascade' when 'r' then 'restrict' else 'no action' end
  from pg_constraint c
  where c.contype = 'f' and c.confrelid::regclass::text = any (keyed);
  for f in select * from _fks loop
    execute format('alter table %s drop constraint %I', f.tbl, f.name);
  end loop;

  -- re-key
  foreach t in array keyed loop
    select c.conname, (select string_agg(quote_ident(a.attname), ', ' order by k.ord) from unnest(c.conkey) with ordinality k(n, ord)
                         join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.n)
      into pk, pkcols
    from pg_constraint c where c.conrelid = t::regclass and c.contype = 'p';
    execute format('alter table %I drop constraint %I', t, pk);
    execute format('alter table %I add primary key (org_id, %s)', t, pkcols);
  end loop;

  -- re-create the foreign keys with org_id
  for f in select * from _fks loop
    execute format('alter table %s add constraint %I foreign key (org_id, %s) references %s (org_id, %s) on delete %s',
                   f.tbl, f.name, f.cols, f.reftbl, f.refcols, f.ondelete);
  end loop;
end $$;

-- department_stacks is keyed by department: include the organization
alter table department_stacks drop constraint department_stacks_pkey;
alter table department_stacks add primary key (org_id, department_id, stack_id);

-- Other uniqueness that is per organization
alter table people drop constraint people_auth_user_id_key;
create unique index people_org_auth_user on people (org_id, auth_user_id);
alter table records drop constraint records_kind_key_key;
alter table records add constraint records_kind_key_key unique (org_id, kind, key);

-- Functions whose upserts named the old keys
do $$
declare fn text; def text;
begin
  foreach fn in array array['save_capital_program', 'save_funding_source', 'save_org_unit'] loop
    select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = fn;
    if def is null or position('on conflict (id)' in def) = 0 then raise exception 'organizations: % changed; update this migration', fn; end if;
    execute replace(def, 'on conflict (id)', 'on conflict (org_id, id)');
  end loop;
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'save_role';
  if position('on conflict (name)' in def) = 0 then raise exception 'organizations: save_role changed; update this migration'; end if;
  execute replace(def, 'on conflict (name)', 'on conflict (org_id, name)');
end $$;

-- A staff email is unique within an organization, not across all of them
drop index people_email_key;
create unique index people_email_key on people (org_id, lower(email)) where email is not null;

-- Linking a staff record to a sign-in reads auth.users, which k12_app can't. One narrow trusted helper does it.
create or replace function auth_user_for_email(p_email text) returns uuid
language sql stable security definer set search_path = public as $$
  select id from auth.users where lower(email) = lower(trim(p_email)) limit 1
$$;
revoke all on function auth_user_for_email(text) from public;
do $$
declare def text;
begin
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'save_person';
  if position('(select id from auth.users u where lower(u.email) = lower(trim(p_email)))' in def) = 0 then
    raise exception 'organizations: save_person changed; update this migration';
  end if;
  execute replace(def, '(select id from auth.users u where lower(u.email) = lower(trim(p_email)))', 'auth_user_for_email(p_email)');
end $$;

-- ===========================================================================
-- 6. The audit chain is kept per organization
-- ===========================================================================
create or replace function audit_chain() returns trigger language plpgsql set search_path = public, extensions as $$
declare prev text;
begin
  if new.org_id is null then raise exception 'audit entries belong to an organization'; end if;
  perform pg_advisory_xact_lock(4242, hashtext(new.org_id::text));
  select hash into prev from audit_log where org_id = new.org_id order by id desc limit 1;
  new.prev_hash := coalesce(prev, '');
  new.hash := audit_row_hash(new.prev_hash, new.at, new.actor, new.action, new.outcome, new.detail);
  return new;
end $$;

-- request_reservation named a variable org_id (the renter's organization); rename it now that org_id is a column
do $$
declare def text;
begin
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'request_reservation';
  if position('org_id uuid' in def) = 0 then raise exception 'organizations: request_reservation changed; update this migration'; end if;
  execute regexp_replace(def, '\morg_id\M', 'renter_org_id', 'g');
end $$;

-- Verification checks one organization's chain, so it needs to know which
do $$
declare def text;
begin
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'verify_audit_chain';
  if position('  for r in select * from audit_log order by id loop' in def) = 0 then
    raise exception 'organizations: verify_audit_chain changed; update this migration';
  end if;
  execute replace(def, '  for r in select * from audit_log order by id loop',
    E'  if current_org() is null then raise exception \'Verify the audit chain inside an organization.\'; end if;\n  for r in select * from audit_log order by id loop');
end $$;

-- ===========================================================================
-- 7. Row-level security: the organization wall
-- ===========================================================================
do $$
declare t text;
begin
  for t in select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'public' and c.relkind = 'r' and c.relname not in (select g.t from _global g) loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy org_wall on %I as restrictive for all to public using (org_id = current_org()) with check (org_id = current_org())', t);
    execute format('create policy app_all on %I for all to k12_app using (true) with check (true)', t);
  end loop;
end $$;

-- The shared tables: the app reads them; only trusted code changes them.
do $$
declare t text;
begin
  foreach t in array array['stacks', 'import_kinds', 'demo_personas', 'demo_sessions', 'subscriptions'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy app_all on %I for all to k12_app using (true) with check (true)', t);
  end loop;
end $$;

alter table organizations enable row level security;
alter table org_members enable row level security;
alter table user_org enable row level security;
alter table org_stacks enable row level security;
create policy read_own_org on organizations for select to authenticated using (id = current_org());
create policy read_own_membership on org_members for select to authenticated using (auth_user_id = auth.uid());
create policy read_own_choice on user_org for select to authenticated using (auth_user_id = auth.uid());
create policy read_org_stacks on org_stacks for select to authenticated using (org_id = current_org());
create policy app_read on organizations for select to k12_app using (id = current_org());
create policy app_all on org_stacks for all to k12_app using (org_id = current_org()) with check (org_id = current_org());
create policy app_read on org_members for select to k12_app using (org_id = current_org());

grant select, insert, update, delete on all tables in schema public to k12_app;
grant usage, select on all sequences in schema public to k12_app;
grant execute on all functions in schema public to k12_app;
alter default privileges in schema public grant execute on functions to k12_app;
grant select on organizations, org_members, user_org, org_stacks to authenticated;
revoke all on organizations, org_members, user_org, org_stacks from anon;
alter default privileges in schema public grant select, insert, update, delete on tables to k12_app;
alter default privileges in schema public grant usage, select on sequences to k12_app;

-- ===========================================================================
-- 8. Hand the server functions to k12_app
-- ===========================================================================
-- Everything SECURITY DEFINER in public except the reviewed cross-organization functions below.
drop table if exists _trusted; create temporary table _trusted (f text primary key);
insert into _trusted values ('current_org'), ('public_bond_dashboard'), ('sweep_all_organizations'),
  ('create_organization'), ('choose_organization'), ('auth_user_for_email'),
  ('link_staff_account'),
  ('start_demo'),            -- picks the demo persona's organization before anything else runs
  ('register_renter');      -- a community group signs up with one district   -- runs when the auth service adds a user: links that email's staff records in every organization

do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef and p.proname not in (select t.f from _trusted t) loop
    execute format('alter function %s owner to k12_app', f.sig);
  end loop;
end $$;

-- ===========================================================================
-- 9. Cross-organization functions (owned by the migration's role, reviewed one by one)
-- ===========================================================================

-- The public bond dashboard: anyone, no sign-in, totals only, for one organization that has published it.
-- With no slug it shows the demo district (or the first organization that published one). The inner function (owned by k12_app) only sees that organization.
alter function public_bond_dashboard() rename to _public_bond_dashboard;
alter function _public_bond_dashboard() owner to k12_app;
revoke all on function _public_bond_dashboard() from public, anon, authenticated;
create or replace function public_bond_dashboard(p_org text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o uuid;
begin
  select id into o from organizations
   where status = 'Active' and public_slug_dashboard
     and (p_org is null or slug = lower(p_org))
   order by (kind = 'demo') desc, created_at limit 1;
  if o is null then return jsonb_build_object('enabled', false); end if;
  perform set_config('k12.org', o::text, true);
  return _public_bond_dashboard();
end $$;
revoke all on function public_bond_dashboard(text) from public;
grant execute on function public_bond_dashboard(text) to authenticated;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then execute 'grant execute on function public_bond_dashboard(text) to anon'; end if;
end $$;

-- A community group signs up with one district (by its slug; with none, the only district there is).
alter function register_renter(text, text, text, text) rename to _register_renter;
alter function _register_renter(text, text, text, text) owner to k12_app;
revoke all on function _register_renter(text, text, text, text) from public, authenticated;
create or replace function register_renter(p_org_name text, p_contact_name text, p_email text, p_phone text default null,
                                           p_district text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid;
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign up first.'); end if;
  if p_district is not null then
    select id into o from organizations where slug = lower(p_district) and status = 'Active' and kind <> 'sandbox';
  elsif (select count(*) from organizations where status = 'Active' and kind <> 'sandbox') = 1 then
    select id into o from organizations where status = 'Active' and kind <> 'sandbox';
  end if;
  if o is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the district you want to book with.'); end if;
  perform set_config('k12.org', o::text, true);
  return _register_renter(p_org_name, p_contact_name, p_email, p_phone);
end $$;
revoke all on function register_renter(text, text, text, text, text) from public;
grant execute on function register_renter(text, text, text, text, text) to authenticated;

-- The hourly sweep runs once per active organization, each in its own context.
create or replace function sweep_all_organizations() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o record; out jsonb := '{}';
begin
  for o in select id, slug from organizations where status = 'Active' and (expires_at is null or expires_at > now()) loop
    perform set_config('k12.org', o.id::text, true);
    out := out || jsonb_build_object(o.slug, facilities_sweep());
  end loop;
  perform set_config('k12.org', '', true);
  return out;
end $$;
revoke all on function sweep_all_organizations() from public;
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    begin perform cron.unschedule('facilities-sweep'); exception when others then null; end;
    perform cron.schedule('facilities-sweep', '5 * * * *', 'select public.sweep_all_organizations()');
  end if;
end $$;

-- Switch the organization you're working in (only one you belong to).
create or replace function choose_organization(p_org uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if not exists (select 1 from org_members where org_id = p_org and auth_user_id = auth.uid())
     and not exists (select 1 from people where org_id = p_org and auth_user_id = auth.uid() and active) then
    return jsonb_build_object('allowed', false, 'reason', 'You are not a member of that organization.');
  end if;
  insert into user_org (auth_user_id, org_id) values (auth.uid(), p_org)
    on conflict (auth_user_id) do update set org_id = excluded.org_id, chosen_at = now();
  return jsonb_build_object('allowed', true, 'org', p_org);
end $$;
revoke all on function choose_organization(uuid) from public;
grant execute on function choose_organization(uuid) to authenticated;

-- Organizations come later (sign-up and sandboxes); until then the function exists so the allowlist is complete.
create or replace function create_organization(p_name text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  return jsonb_build_object('allowed', false, 'reason', 'Creating organizations is not open yet.');
end $$;
revoke all on function create_organization(text) from public;

-- A demo login works in the organization its persona belongs to.
create or replace function start_demo(p_persona text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d demo_personas; o uuid;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) is not true then
    return jsonb_build_object('allowed', false, 'reason', 'Demo logins use a temporary demo session, not a real account.');
  end if;
  select * into d from demo_personas where key = p_persona;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such demo login.'); end if;
  o := coalesce((select org_id from people where id = d.person), (select org_id from rental_orgs where id = d.renter_org));
  if o is null or not exists (select 1 from organizations where id = o and status = 'Active') then
    return jsonb_build_object('allowed', false, 'reason', 'No such demo login.');
  end if;
  perform set_config('k12.org', o::text, true);
  if not demo_mode() then return jsonb_build_object('allowed', false, 'reason', 'Demo logins are off for this district.'); end if;
  delete from renter_accounts where auth_user_id = auth.uid() and demo;
  insert into demo_sessions (auth_user_id, persona) values (auth.uid(), p_persona)
    on conflict (auth_user_id) do update set persona = excluded.persona, started_at = now();
  if d.renter_org is not null then
    insert into renter_accounts (auth_user_id, org, name, email, demo, org_id)
      values (auth.uid(), d.renter_org, d.label, 'demo-renter@example.org', true, o);
  end if;
  return jsonb_build_object('allowed', true, 'persona', p_persona, 'label', d.label);
end $$;

revoke all on function current_org() from public;
grant execute on function current_org() to authenticated, k12_app;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then execute 'grant execute on function current_org() to anon'; end if;
end $$;

-- ===========================================================================
-- 10. The existing district gets every stack, and whoami says which organization you're in
-- ===========================================================================
insert into org_stacks (org_id, stack_id) select 'a0000000-0000-0000-0000-000000000001', id from stacks;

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
    'district', (select value #>> '{}' from settings where key = 'district_name'),
    'org', (select jsonb_build_object('id', o.id, 'name', o.name, 'slug', o.slug, 'kind', o.kind) from organizations o where o.id = current_org()),
    'stacks', (select coalesce(jsonb_agg(stack_id order by stack_id), '[]') from org_stacks where org_id = current_org()))
$$;
alter function whoami() owner to k12_app;

drop table if exists _global, _fks, _trusted;

-- ===========================================================================
-- 11. For future migrations
-- ===========================================================================
-- Every new district table:      select _org_table('my_table');
-- At the end of every migration:  select _hand_functions_to_app();
-- core/tests/orgs.test.sql fails if either is forgotten.
create or replace function _org_table(t regclass) returns void
language plpgsql set search_path = public as $$
begin
  if not exists (select 1 from pg_attribute where attrelid = t and attname = 'org_id' and not attisdropped) then
    execute format('alter table %s add column org_id uuid not null default current_org() references organizations(id) on delete cascade', t);
    execute format('create index on %s (org_id)', t);
  end if;
  execute format('alter table %s enable row level security', t);
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t::text and policyname = 'org_wall') then
    execute format('create policy org_wall on %s as restrictive for all to public using (org_id = current_org()) with check (org_id = current_org())', t);
    execute format('create policy app_all on %s for all to k12_app using (true) with check (true)', t);
  end if;
  execute format('grant select, insert, update, delete on %s to k12_app', t);
end $$;

create or replace function _hand_functions_to_app() returns int
language plpgsql set search_path = public as $$
declare f record; n int := 0;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef and pg_get_userbyid(p.proowner) <> 'k12_app'
              and p.proname not in ('current_org', 'public_bond_dashboard', 'sweep_all_organizations', 'create_organization',
                                    'choose_organization', 'auth_user_for_email', 'link_staff_account', 'start_demo',
                                    'register_renter') loop
    execute format('alter function %s owner to k12_app', f.sig);
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function _org_table(regclass), _hand_functions_to_app() from public;
