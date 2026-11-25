-- K12 Stack: sign up and create your organization.
--
-- Sign in with Google (or Microsoft), accept the pilot terms, name the organization and pick stacks. Core is always on.
-- The person who creates it wears two hats, each a separate staff record with its own rules (approved by the owner):
--   * System Architect: sets things up in Core. Never approves anything or holds a department role.
--   * Director: a Director of each department behind the stacks they turned on, so one person can try the stacks.
-- "Acting as" switches hats. No one approves their own work, so real approvals still need a second person.
-- Stacks can be added later from Core, and each new one gets its department, with the Director hat in charge.

-- ===========================================================================
-- 1. Hats: one sign-in, several staff records in an organization
-- ===========================================================================
create table account_hats (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  auth_user_id uuid not null,
  person_id uuid not null references people(id) on delete cascade,
  label text not null,
  active boolean not null default false,
  primary key (org_id, auth_user_id, person_id)
);
create unique index account_hats_one_active on account_hats (org_id, auth_user_id) where active;
select _org_table('account_hats');
create policy own_hats on account_hats for select to authenticated using (auth_user_id = (select auth.uid()));

-- Your staff record is the hat you're wearing (or the one linked to your sign-in)
create or replace function current_person_id() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select h.person_id from account_hats h join people p on p.id = h.person_id
      where h.auth_user_id = auth.uid() and h.active and p.active),
    (select id from people where auth_user_id = auth.uid() and active order by level desc limit 1),
    (select p.id from demo_sessions s join demo_personas d on d.key = s.persona
       join people p on (p.id = d.person or p.template_id = d.person)
      where s.auth_user_id = auth.uid() and p.active and p.demo and demo_mode()
      order by (p.template_id is not null) desc limit 1))
$$;

-- Hats also make you a member (for current_org)
create or replace function current_org() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    nullif(current_setting('k12.org', true), '')::uuid,
    (select u.org_id from user_org u
      where u.auth_user_id = auth.uid()
        and (exists (select 1 from org_members m where m.org_id = u.org_id and m.auth_user_id = u.auth_user_id)
             or exists (select 1 from people p where p.org_id = u.org_id and p.auth_user_id = u.auth_user_id and p.active))),
    (select s.org_id from demo_sessions s where s.auth_user_id = auth.uid() and s.org_id is not null),
    (select p.org_id from people p where p.auth_user_id = auth.uid() and p.active order by p.created_at limit 1),
    (select m.org_id from org_members m where m.auth_user_id = auth.uid() order by m.created_at limit 1),
    (select ra.org_id from renter_accounts ra where ra.auth_user_id = auth.uid() and ra.active limit 1),
    (select p.org_id from demo_sessions s join demo_personas d on d.key = s.persona join people p on p.id = d.person
      where s.auth_user_id = auth.uid()),
    (select o.org_id from demo_sessions s join demo_personas d on d.key = s.persona join rental_orgs o on o.id = d.renter_org
      where s.auth_user_id = auth.uid())
  )
$$;

create or replace function switch_hat(p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from account_hats where auth_user_id = auth.uid() and person_id = p_person) then
    return jsonb_build_object('allowed', false, 'reason', 'That isn''t one of your roles.');
  end if;
  update account_hats set active = (person_id = p_person) where auth_user_id = auth.uid();
  return jsonb_build_object('allowed', true);
end $$;
revoke all on function switch_hat(uuid) from public;
grant execute on function switch_hat(uuid) to authenticated;

-- ===========================================================================
-- 2. The stacks a new organization can turn on, and the department behind each
-- ===========================================================================
create table stack_catalog (
  stack_id text primary key references stacks(id),   -- the stack's id in the database
  app_id text not null unique,                       -- its id in the app (#/work_orders)
  name text not null,
  department_id text not null,
  department_name text not null,
  chief text not null check (chief in ('coo', 'cfo')),
  work_key text not null,                            -- its key in the 'departments' setting (dept_for)
  sort int not null
);
insert into stack_catalog values
  ('facilities', 'work_orders',      'Work Order Stack',         'maintenance',      'Maintenance',                       'coo', 'facilities',       1),
  ('procurement','purchasing',       'Purchasing Stack',         'purchasing',       'Purchasing',                        'cfo', 'purchasing',       2),
  ('finance',    'business_office',  'Business Office Stack',    'accounts_payable', 'Accounts Payable',                  'cfo', 'accounts_payable', 3),
  ('rentals',    'facility_rentals', 'Facility Rental Stack',    'facility_rentals', 'Facility Rentals',                  'coo', 'rentals',          4),
  ('capital',    'projects',         'Project Management Stack', 'construction',     'Construction and Capital Projects', 'coo', 'capital',          5);
alter table stack_catalog enable row level security;
create policy read_catalog on stack_catalog for select to anon, authenticated using (true);
create policy app_all on stack_catalog for all to k12_app using (true) with check (true);
grant select on stack_catalog to anon, authenticated;

-- Turn stacks on: department, its place in the org chart, the Director hat in charge, the department's approval rules
-- (copied from the demo district's) and the stack itself. Works in the current organization only; it is trusted only
-- because it reads the demo district's approval rules as a template. Used by the wizard and by Core later.
create or replace function _enable_stacks(p_app_ids text[], p_director uuid) returns int
language plpgsql security definer set search_path = public as $$
declare c stack_catalog; n int := 0; o uuid := current_org(); tpl uuid;
begin
  if o is null then raise exception 'No organization.'; end if;
  select id into tpl from organizations where kind = 'demo' and status = 'Active' and id <> o order by created_at limit 1;
  if tpl is null then select id into tpl from organizations where id <> o and kind = 'district' order by created_at limit 1; end if;
  for c in select * from stack_catalog where app_id = any (p_app_ids) loop
    insert into org_units (id, name, kind, reports_to, head_person)
      values (c.department_id, c.department_name, 'department', c.chief, p_director)
      on conflict (org_id, id) do nothing;
    insert into department_stacks (department_id, stack_id) values (c.department_id, c.stack_id) on conflict do nothing;
    if p_director is not null then
      insert into role_assignments (person_id, department_id, role)
        values (p_director, c.department_id, 'Director') on conflict (person_id, department_id) do nothing;
    end if;
    if tpl is not null and not exists (select 1 from authority_rules where org_id = o and department = c.department_id) then
      insert into authority_rules (org_id, action, role_min, level_min, note, department)
        select o, action, role_min, level_min, note, department from authority_rules
         where org_id = tpl and person_id is null and department = c.department_id;
    end if;
    insert into org_stacks (org_id, stack_id) values (o, c.stack_id) on conflict do nothing;
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function _enable_stacks(text[], uuid) from public;

-- Core: the organization's owner or System Architect adds stacks later
create or replace function add_stacks(p_app_ids text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare dir uuid; n int;
begin
  if coalesce(current_level(), -1) <> 6
     and not exists (select 1 from org_members where org_id = current_org() and auth_user_id = auth.uid() and role = 'owner') then
    return jsonb_build_object('allowed', false, 'reason', 'Only the System Architect adds stacks.');
  end if;
  select h.person_id into dir from account_hats h join people p on p.id = h.person_id
   where h.auth_user_id = auth.uid() and p.level < 6 order by p.level desc limit 1;
  n := _enable_stacks(p_app_ids, dir);
  perform write_audit('core.stacks.add', 'Allowed', array_to_string(p_app_ids, ', '));
  return jsonb_build_object('allowed', true, 'added', n);
end $$;
revoke all on function add_stacks(text[]) from public;
grant execute on function add_stacks(text[]) to authenticated;

-- ===========================================================================
-- 3. Create an organization
-- ===========================================================================
create or replace function create_organization(p_name text, p_stacks text[] default '{}', p_accept_terms boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid(); claims jsonb := auth.jwt(); nm text := trim(coalesce(p_name, ''));
  who text; mail text; o uuid; tpl uuid; v_base text; v_slug text; arch uuid; dir uuid; t text;
begin
  if uid is null or coalesce((claims ->> 'is_anonymous')::boolean, false) then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with Google or Microsoft first.');
  end if;
  if not coalesce(p_accept_terms, false) then
    return jsonb_build_object('allowed', false, 'reason', 'Please accept the Terms of Service and the pilot rules.');
  end if;
  if length(nm) < 2 or length(nm) > 120 then
    return jsonb_build_object('allowed', false, 'reason', 'Give the organization a name (2 to 120 characters).');
  end if;
  if (select count(*) from org_members m join organizations g on g.id = m.org_id
       where m.auth_user_id = uid and m.role = 'owner' and g.kind = 'district') >= 3 then
    return jsonb_build_object('allowed', false, 'reason', 'You can own up to 3 organizations in the pilot.');
  end if;
  if exists (select 1 from unnest(coalesce(p_stacks, '{}')) x(a) where a not in (select app_id from stack_catalog)) then
    return jsonb_build_object('allowed', false, 'reason', 'Unknown stack.');
  end if;

  who := coalesce(nullif(claims #>> '{user_metadata,full_name}', ''), nullif(claims #>> '{user_metadata,name}', ''),
                  split_part(coalesce(claims ->> 'email', 'Owner'), '@', 1));
  mail := lower(claims ->> 'email');
  v_base := trim(both '-' from regexp_replace(lower(nm), '[^a-z0-9]+', '-', 'g'));
  v_base := left(case when length(v_base) < 2 then 'district' else v_base end, 40);
  v_slug := v_base;
  while exists (select 1 from organizations where slug = v_slug) loop
    v_slug := v_base || '-' || substr(md5(gen_random_uuid()::text), 1, 4);
  end loop;

  insert into organizations (name, slug, kind, created_by, terms_accepted_at)
    values (nm, v_slug, 'district', uid, now()) returning id into o;
  insert into org_members (org_id, auth_user_id, role) values (o, uid, 'owner');
  insert into user_org (auth_user_id, org_id) values (uid, o)
    on conflict (auth_user_id) do update set org_id = excluded.org_id, chosen_at = now();
  perform set_config('k12.org', o::text, true);

  -- Starting configuration, copied from the demo district: settings, job titles, approval rules, inspection checklists,
  -- construction cost codes. Then the district's own name, and demo logins off.
  select id into tpl from organizations where kind = 'demo' and status = 'Active' order by created_at limit 1;
  if tpl is null then select id into tpl from organizations where id <> o and kind = 'district' order by created_at limit 1; end if;
  if tpl is not null then
    insert into settings (key, value, basis, board_action, category, label, description, value_type, owner, min_value, max_value, options)
      select key, value, basis, board_action, category, label, description, value_type, owner, min_value, max_value, options
        from settings where org_id = tpl;
    insert into roles (name, base, approval_limit, is_base) select name, base, approval_limit, is_base from roles where org_id = tpl;
    insert into inspection_templates (id, name, category, frequency_days, items, basis, active)
      select id, name, category, frequency_days, items, basis, active from inspection_templates where org_id = tpl;
    insert into cost_codes (code, name, category) select code, name, category from cost_codes where org_id = tpl;
  end if;
  update settings set value = to_jsonb(nm) where key = 'district_name';
  update settings set value = to_jsonb(upper(left(regexp_replace(nm, '[^A-Za-z]', '', 'g'), 6))) where key = 'district_short';
  update settings set value = 'false' where key = 'demo_mode';

  -- The org chart's top, ready for departments
  insert into org_units (id, name, kind, reports_to) values
    ('board', 'Board of Trustees', 'board', null), ('supt', 'Superintendent', 'superintendent', 'board'),
    ('coo', 'Chief Operations Officer', 'chief', 'supt'), ('cfo', 'Chief Financial Officer', 'chief', 'supt');
  if tpl is not null then
    insert into authority_rules (action, role_min, level_min, note, department)
      select action, role_min, level_min, note, department from authority_rules
       where org_id = tpl and person_id is null and (department is null or department in ('board', 'supt', 'coo', 'cfo'));
  end if;

  -- Two hats: the System Architect, linked to the sign-in, and a Director
  insert into people (full_name, title, level, email, auth_user_id)
    values (who, 'System Architect', 6, mail, uid) returning id into arch;
  insert into people (full_name, title, level)
    values (who || ' (Director)', 'Director', 3) returning id into dir;
  insert into account_hats (auth_user_id, person_id, label, active) values
    (uid, arch, 'System Architect', true), (uid, dir, 'Director', false);

  perform _enable_stacks(coalesce(p_stacks, '{}'), dir);
  perform write_audit('core.organization.create', 'Allowed', nm);
  perform set_config('k12.org', '', true);
  return jsonb_build_object('allowed', true, 'org', o, 'slug', v_slug);
end $$;
revoke all on function create_organization(text, text[], boolean) from public;
grant execute on function create_organization(text, text[], boolean) to authenticated;
drop function if exists create_organization(text);

-- The organizations you belong to, for the sign-in page
create or replace function my_organizations() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'slug', g.slug, 'role', m.role,
                                               'current', g.id = current_org()) order by g.created_at), '[]')
  from organizations g join org_members m on m.org_id = g.id
  where m.auth_user_id = auth.uid() and g.kind = 'district' and g.status = 'Active'
$$;
revoke all on function my_organizations() from public;
grant execute on function my_organizations() to authenticated;

-- whoami also lists your hats and the stacks your organization has on (by app id)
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
    'org', (select jsonb_build_object('id', o.id, 'name', o.name, 'slug', o.slug, 'kind', o.kind, 'expires_at', o.expires_at)
            from organizations o where o.id = current_org()),
    'stacks', (select coalesce(jsonb_agg(stack_id order by stack_id), '[]') from org_stacks where org_id = current_org()),
    'apps', (select coalesce(jsonb_agg(c.app_id order by c.sort), '[]') from stack_catalog c
              join org_stacks s on s.stack_id = c.stack_id where s.org_id = current_org()),
    'hats', (select coalesce(jsonb_agg(jsonb_build_object('person', h.person_id, 'label', h.label, 'active', h.active,
                                                          'level', p.level) order by p.level desc), '[]')
             from account_hats h join people p on p.id = h.person_id where h.auth_user_id = auth.uid()),
    'signed_in', coalesce((auth.jwt() ->> 'is_anonymous')::boolean, true) = false and auth.uid() is not null,
    'email', (auth.jwt() ->> 'email'))
$$;

-- ===========================================================================
-- 4. The reviewed cross-organization list grows by two (my_organizations, _enable_stacks)
-- ===========================================================================
create or replace function _hand_functions_to_app() returns int
language plpgsql set search_path = public as $$
declare f record; n int := 0;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef and pg_get_userbyid(p.proowner) <> 'k12_app'
              and p.proname not in ('current_org', 'public_bond_dashboard', 'sweep_all_organizations', 'create_organization',
                                    'choose_organization', 'auth_user_for_email', 'link_staff_account', 'start_demo',
                                    'register_renter', '_clone_org', 'reset_sandbox', 'my_organizations', '_enable_stacks') loop
    execute format('alter function %s owner to k12_app', f.sig);
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function _hand_functions_to_app() from public;
select _hand_functions_to_app();
