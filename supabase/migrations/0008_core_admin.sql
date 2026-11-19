-- K12 Stack: Core administration, the framework every district configures.
-- Accounts and staff, the org chart (departments assigned to chiefs), job titles, approval paths scoped by
-- department, a settings registry with owners and validation, stacks on or off, bulk import of anything with a
-- dry run, and demo logins for a demo project.
--
-- Who does what (CLAUDE.md authority model):
--   System Architect (level 6): structure. Accounts, org chart, job titles, approval paths, structural settings.
--   Chiefs and Directors: staff their own departments. CFO: finance settings. The board: its threshold.
--   The Architect still approves nothing and reads no district records.

-- ===========================================================================
-- 1. People: email links a sign-in to a staff record
-- ===========================================================================
alter table people add column email text, add column employee_id text, add column demo boolean not null default false;
create unique index people_email_key on people (lower(email)) where email is not null;

-- When someone signs in for the first time with a staff email, link the account to the staff record.
create or replace function link_staff_account() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.email is not null then
    update people set auth_user_id = new.id
      where lower(email) = lower(new.email) and auth_user_id is null and active and not demo;
  end if;
  return new;
end $$;
create trigger link_staff_account after insert or update of email on auth.users
  for each row execute function link_staff_account();

-- Read access for the org chart pieces that had none
create policy role_assignments_read on role_assignments for select to authenticated using (current_level() between 1 and 6);
create policy read_people_architect on people for select to authenticated using (current_level() = 6);
alter table authority_rules add column id bigserial, add column department text references org_units(id);
alter table authority_rules add primary key (id);
create policy authority_rules_read on authority_rules for select to authenticated using (current_level() between 1 and 6);

-- ===========================================================================
-- 2. Demo logins (demo projects only)
-- ===========================================================================
-- A demo visitor signs in anonymously and picks a persona. Only when settings.demo_mode is true, only for
-- anonymous sessions, and only onto people marked demo. A real account never becomes a persona.
create table demo_personas (
  key text primary key,                  -- 'core', 'finance', ...
  label text not null,                   -- 'Core (System Architect)'
  description text not null,
  person uuid references people(id),     -- staff personas
  renter_org uuid references rental_orgs(id),   -- the renter persona
  sort int not null default 0,
  check ((person is null) <> (renter_org is null))
);
create table demo_sessions (
  auth_user_id uuid primary key references auth.users(id) on delete cascade,
  persona text not null references demo_personas(key),
  started_at timestamptz not null default now()
);
alter table demo_personas enable row level security;
alter table demo_sessions enable row level security;
create policy demo_personas_read on demo_personas for select to authenticated using (true);
create policy demo_sessions_own on demo_sessions for select to authenticated using (auth_user_id = auth.uid());
alter table renter_accounts add column demo boolean not null default false;

create or replace function demo_mode() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select (value #>> '{}')::boolean from settings where key = 'demo_mode'), false)
$$;

-- Staff identity now includes a demo persona (demo projects only)
create or replace function current_person_id() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select id from people where auth_user_id = auth.uid() and active),
    (select p.id from demo_sessions s join demo_personas d on d.key = s.persona join people p on p.id = d.person
      where s.auth_user_id = auth.uid() and p.active and p.demo and demo_mode()))
$$;
create or replace function current_level() returns int
language sql stable security definer set search_path = public as $$
  select level from people where id = current_person_id()
$$;

create or replace function start_demo(p_persona text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d demo_personas;
begin
  if not demo_mode() then return jsonb_build_object('allowed', false, 'reason', 'Demo logins are off for this district.'); end if;
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) is not true then
    return jsonb_build_object('allowed', false, 'reason', 'Demo logins use a temporary demo session, not a real account.');
  end if;
  select * into d from demo_personas where key = p_persona;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such demo login.'); end if;
  delete from renter_accounts where auth_user_id = auth.uid() and demo;
  insert into demo_sessions (auth_user_id, persona) values (auth.uid(), p_persona)
    on conflict (auth_user_id) do update set persona = excluded.persona, started_at = now();
  if d.renter_org is not null then
    insert into renter_accounts (auth_user_id, org, name, email, demo)
      values (auth.uid(), d.renter_org, d.label, 'demo-renter@example.org', true);
  end if;
  return jsonb_build_object('allowed', true, 'persona', p_persona, 'label', d.label);
end $$;

create or replace function end_demo() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  delete from renter_accounts where auth_user_id = auth.uid() and demo;
  delete from demo_sessions where auth_user_id = auth.uid();
  return jsonb_build_object('allowed', true);
end $$;

-- Who am I? For the app header and menus.
create or replace function whoami() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'person', (select jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title, 'level', p.level, 'demo', p.demo)
               from people p where p.id = current_person_id()),
    'renter_org', (select jsonb_build_object('id', o.id, 'name', o.name, 'status', o.status) from rental_orgs o where o.id = current_renter_org()),
    'roles', (select coalesce(jsonb_agg(jsonb_build_object('department', a.department_id, 'role', a.role, 'base', r.base)), '[]')
              from role_assignments a join roles r on r.name = a.role where a.person_id = current_person_id() and assignment_active(a)),
    'chief_of', (select coalesce(jsonb_agg(id), '[]') from org_units where kind = 'chief' and head_person = current_person_id()),
    'persona', (select persona from demo_sessions where auth_user_id = auth.uid()),
    'demo_mode', demo_mode(),
    'district', (select value from settings where key = 'district_name'))
$$;

-- ===========================================================================
-- 3. Settings registry: every district choice in one place, with an owner and limits
-- ===========================================================================
alter table settings
  add column category text not null default 'General',
  add column label text,
  add column description text,
  add column value_type text not null default 'json' check (value_type in ('number','text','boolean','list','object','timezone','json')),
  add column owner text not null default 'architect',   -- 'architect' | 'cfo' | 'board' | 'department:<work>'
  add column min_value numeric,
  add column max_value numeric,
  add column options jsonb;                              -- allowed values for text settings

insert into settings (key, value, basis) values
  ('district_name', '"Sample ISD"', 'Shown on every screen and report.'),
  ('district_short', '"SISD"', 'Short name.'),
  ('support_email', '"help@district.example"', 'Where people go for help.'),
  ('brand_color', '"#1E4FC2"', 'Main color for screens.'),
  ('sign_in_provider', '"email"', 'How staff sign in: email, entra (Microsoft) or google. Providers are set up in Supabase Auth.'),
  ('demo_mode', 'false', 'Demo logins on. Turn on only in a demo project with synthetic data.')
on conflict (key) do nothing;

update settings s set category = m.category, label = m.label, value_type = m.vtype, owner = m.owner,
  min_value = m.mn, max_value = m.mx, options = m.opts
from (values
  ('district_name','District','District name','text','architect',null::numeric,null::numeric,null::jsonb),
  ('district_short','District','Short name','text','architect',null,null,null),
  ('support_email','District','Help email','text','architect',null,null,null),
  ('brand_color','District','Brand color','text','architect',null,null,null),
  ('district_timezone','District','Time zone','timezone','architect',null,null,null),
  ('sign_in_provider','Security','Staff sign-in','text','architect',null,null,'["email","entra","google"]'::jsonb),
  ('demo_mode','Security','Demo logins','boolean','architect',null,null,null),
  ('departments','Structure','Which department does each kind of work','object','architect',null,null,null),
  ('intake_drafts_per_hour','Security','AI intake drafts per person per hour','number','architect',1,500,null),
  ('board_threshold','Finance','Board approval threshold','number','board',1,100000,null),
  ('default_limits','Finance','Default approval limits by base role','object','cfo',null,null,null),
  ('fiscal_year_start_month','Finance','Fiscal year starts (month)','number','cfo',1,12,null),
  ('ap_match_tolerance','Finance','Invoice match tolerance','object','cfo',null,null,null),
  ('ap_second_approval','Finance','Second approval at or above','number','cfo',0,null,null),
  ('ap_nonpo_categories','Finance','Payments allowed without a PO','list','cfo',null,null,null),
  ('rental_revenue_account','Finance','Rental revenue account code','text','cfo',null,null,null),
  ('wo_response_hours','Facilities','Response deadline by priority (hours)','object','department:facilities',null,null,null),
  ('wo_categories','Facilities','Work order categories','list','department:facilities',null,null,null),
  ('pm_lead_days','Facilities','Open PM work this many days ahead','number','department:facilities',0,60,null),
  ('rental_min_notice_days','Facility Rentals','Notice required (days)','number','department:rentals',0,90,null),
  ('rental_hvac_lead_minutes','Facility Rentals','HVAC starts before an event (minutes)','number','department:rentals',0,240,null),
  ('rental_setup_lead_minutes','Facility Rentals','Setup due before an event (minutes)','number','department:rentals',0,480,null),
  ('rental_layouts','Facility Rentals','Room layouts','list','department:rentals',null,null,null),
  ('rental_layout_rates','Facility Rentals','Table and chair fees','object','department:rentals',null,null,null),
  ('capital_delivery_methods','Capital Projects','Delivery methods','list','department:capital',null,null,null)
) as m(key, category, label, vtype, owner, mn, mx, opts)
where s.key = m.key;
update settings set label = initcap(replace(key, '_', ' ')) where label is null;

-- Who may change a setting
create or replace function setting_problem(p_key text) returns text
language plpgsql stable security definer set search_path = public as $$
declare s settings; me uuid := current_person_id(); work text; reason text;
begin
  select * into s from settings where key = p_key;
  if not found then return 'No such setting.'; end if;
  if s.owner = 'board' then return 'This setting changes board policy. Use the board-action form (set_board_threshold).'; end if;
  if s.owner = 'architect' then return check_authority(me, 'system.settings.set'); end if;
  if s.owner = 'cfo' then return check_authority(me, 'finance.settings.set'); end if;
  if s.owner like 'department:%' then
    work := split_part(s.owner, ':', 2);
    if chief_over(me, dept_for(work)) or person_rank(me, dept_for(work)) >= 5 then return null; end if;
    return format('Only the director of %s or the chief over it changes this.', coalesce(dept_for(work), work));
  end if;
  return 'Unknown owner for this setting.';
end $$;

create or replace function set_setting(p_key text, p_value jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare s settings; why text; t text := jsonb_typeof(p_value);
begin
  why := setting_problem(p_key);
  if why is not null then return refuse('core.setting.set', why, p_key); end if;
  select * into s from settings where key = p_key;
  why := case s.value_type
    when 'number' then case when t <> 'number' then 'Enter a number.'
                            when s.min_value is not null and (p_value #>> '{}')::numeric < s.min_value then format('At least %s.', s.min_value)
                            when s.max_value is not null and (p_value #>> '{}')::numeric > s.max_value then format('At most %s.', s.max_value) end
    when 'text' then case when t <> 'string' then 'Enter text.'
                          when s.options is not null and not (s.options ? (p_value #>> '{}')) then 'Choose one of: ' || (select string_agg(x, ', ') from jsonb_array_elements_text(s.options) x) end
    when 'boolean' then case when t <> 'boolean' then 'Enter true or false.' end
    when 'list' then case when t <> 'array' then 'Enter a list, e.g. ["A","B"].'
                          when exists (select 1 from jsonb_array_elements(p_value) e where jsonb_typeof(e) <> 'string') then 'List items must be text.'
                          when jsonb_array_length(p_value) = 0 then 'A list needs at least one item.' end
    when 'object' then case when t <> 'object' then 'Enter an object, e.g. {"a":1}.' end
    when 'timezone' then case when t <> 'string' or not exists (select 1 from pg_timezone_names where name = p_value #>> '{}') then 'Enter a time zone such as America/Chicago.' end
    else null end;
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if p_key = 'departments' and exists (select 1 from jsonb_each_text(p_value) d where not exists (select 1 from org_units o where o.id = d.value and o.kind = 'department')) then
    return jsonb_build_object('allowed', false, 'reason', 'Every value must be a department id from the org chart.');
  end if;
  update settings set value = p_value, set_by = current_person_id(), set_at = now() where key = p_key;
  perform write_audit('core.setting.set', 'Allowed', format('%s = %s', p_key, left(p_value::text, 300)));
  perform _publish('core.setting.changed', jsonb_build_object('key', p_key), null);
  return jsonb_build_object('allowed', true);
end $$;

-- Stacks a district uses. A stack that's off keeps its data but its screens and imports are hidden.
alter table stacks add column enabled boolean not null default true;
create or replace function set_stack_enabled(p_stack text, p_enabled boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('system.stack.enable');
  if not (a ->> 'allowed')::boolean then return a; end if;
  update stacks set enabled = p_enabled where id = p_stack;
  if not found then raise exception 'No stack %', p_stack; end if;
  return a;
end $$;

-- ===========================================================================
-- 4. Accounts, org chart, job titles, staffing
-- ===========================================================================
create or replace function save_person(p_email text, p_full_name text, p_level int, p_title text default null,
                                       p_employee_id text default null, p_active boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; pid uuid; me uuid := current_person_id();
begin
  a := authorize('system.people.save');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('allowed', false, 'reason', 'Enter a valid email.'); end if;
  if p_level is null or p_level not between 0 and 6 then return jsonb_build_object('allowed', false, 'reason', 'Level must be 0 to 6.'); end if;
  if coalesce(trim(p_full_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Enter a name.'); end if;
  select id into pid from people where lower(email) = lower(trim(p_email));
  if pid = me and (p_level <> 6 or not p_active) then
    return refuse('system.people.save', 'You can''t lower or turn off your own System Architect account.', p_email);
  end if;
  if pid is null then
    insert into people (email, full_name, title, level, employee_id, active, auth_user_id)
      values (lower(trim(p_email)), trim(p_full_name), p_title, p_level, p_employee_id, p_active,
              (select id from auth.users u where lower(u.email) = lower(trim(p_email))))
      returning id into pid;
  else
    update people set full_name = trim(p_full_name), title = coalesce(p_title, title), level = p_level,
      employee_id = coalesce(p_employee_id, employee_id), active = p_active where id = pid;
    if not p_active then update role_assignments set ends = current_date where person_id = pid and (ends is null or ends > current_date); end if;
  end if;
  perform _publish('core.person.saved', jsonb_build_object('person', pid, 'active', p_active), null);
  return a || jsonb_build_object('id', pid);
end $$;

create or replace function save_org_unit(p_id text, p_name text, p_kind text, p_reports_to text default null, p_head_email text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; head uuid;
begin
  a := authorize('system.org.save');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id !~ '^[a-z][a-z0-9_]{1,40}$' then return jsonb_build_object('allowed', false, 'reason', 'Ids use lowercase letters, digits and _.'); end if;
  if p_kind = 'department' and not exists (select 1 from org_units where id = p_reports_to and kind in ('chief','superintendent')) then
    return jsonb_build_object('allowed', false, 'reason', 'A department reports to a chief (or the superintendent).');
  end if;
  if p_head_email is not null and p_head_email <> '' then
    select id into head from people where lower(email) = lower(p_head_email);
    if head is null then return jsonb_build_object('allowed', false, 'reason', 'No staff record for ' || p_head_email || '. Load people first.'); end if;
  end if;
  insert into org_units (id, name, kind, reports_to, head_person) values (p_id, p_name, p_kind, nullif(p_reports_to, ''), head)
    on conflict (id) do update set name = excluded.name, kind = excluded.kind, reports_to = excluded.reports_to,
      head_person = coalesce(excluded.head_person, org_units.head_person);
  return a;
end $$;

-- Departments move between chiefs only here, by the System Architect.
create or replace function assign_department_to_chief(p_department text, p_chief text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; was text;
begin
  a := authorize('system.org.save');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from org_units where id = p_department and kind = 'department') then
    return jsonb_build_object('allowed', false, 'reason', 'No such department.');
  end if;
  if not exists (select 1 from org_units where id = p_chief and kind in ('chief','superintendent')) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a chief.');
  end if;
  select reports_to into was from org_units where id = p_department;
  update org_units set reports_to = p_chief where id = p_department;
  perform _publish('core.department.moved', jsonb_build_object('department', p_department, 'from', was, 'to', p_chief), null);
  return a || jsonb_build_object('from', was);
end $$;

create or replace function save_role(p_title text, p_base text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('system.roles.save');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_base not in ('Clerk','Specialist','Manager','Assistant Director','Director') then
    return jsonb_build_object('allowed', false, 'reason', 'Base role must be Clerk, Specialist, Manager, Assistant Director or Director.');
  end if;
  if exists (select 1 from roles where name = p_title and is_base) and p_title <> p_base then
    return jsonb_build_object('allowed', false, 'reason', 'The five base roles can''t be redefined.');
  end if;
  insert into roles (name, base) values (trim(p_title), p_base) on conflict (name) do update set base = excluded.base;
  return a;
end $$;

-- Staff a department: the System Architect, the chief over it, or its Director. Never yourself,
-- and (unless Architect or chief) never at or above your own role.
create or replace function staff_department(p_person uuid, p_department text, p_role text,
                                            p_supervisor uuid default null, p_ends date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); lvl int := current_level(); boss boolean; mine int; theirs int;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  boss := lvl = 6 or chief_over(me, p_department);
  mine := person_rank(me, p_department);
  theirs := role_rank((select base from roles where name = p_role));
  if theirs = 0 then return jsonb_build_object('allowed', false, 'reason', 'Unknown job title: ' || p_role); end if;
  if p_person = me then return refuse('core.staff.assign', 'You can''t assign yourself a role.', p_department); end if;
  if not boss and mine < 5 then return refuse('core.staff.assign', 'Only the department''s Director, its chief or the System Architect staffs it.', p_department); end if;
  if not boss and theirs >= mine then return refuse('core.staff.assign', 'You can assign only roles below your own.', p_department); end if;
  if (select level from people where id = p_person) = 6 then return refuse('core.staff.assign', 'The System Architect can''t hold a department role.', p_department); end if;
  if not exists (select 1 from org_units where id = p_department and kind = 'department') then
    return jsonb_build_object('allowed', false, 'reason', 'No such department.');
  end if;
  insert into role_assignments (person_id, department_id, role, supervisor, ends, assigned_by)
    values (p_person, p_department, p_role, p_supervisor, p_ends, me)
    on conflict (person_id, department_id) do update set role = excluded.role, supervisor = excluded.supervisor,
      ends = excluded.ends, assigned_by = excluded.assigned_by, starts = least(role_assignments.starts, current_date);
  perform write_audit('core.staff.assign', 'Allowed', format('%s %s %s', p_person, p_department, p_role));
  perform _publish('core.staff.assigned', jsonb_build_object('person', p_person, 'department', p_department, 'role', p_role), null);
  return jsonb_build_object('allowed', true);
end $$;

-- Approval paths: who may take an action, optionally only in one department
create or replace function save_approval_rule(p_action text, p_department text default null, p_approver_email text default null,
                                              p_role_min text default null, p_level_min int default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; approver uuid; rid bigint;
begin
  a := authorize('system.authority.add');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_action !~ '^[a-z][a-z_]*(\.[a-z][a-z_]*){1,3}$' or p_action like 'system.%' then
    return jsonb_build_object('allowed', false, 'reason', 'Actions look like stack.thing.verb; system actions belong to the System Architect only.');
  end if;
  if num_nonnulls(nullif(p_approver_email, ''), nullif(p_role_min, ''), p_level_min) <> 1 then
    return jsonb_build_object('allowed', false, 'reason', 'Give exactly one approver: a person, a minimum role, or a minimum level.');
  end if;
  if nullif(p_approver_email, '') is not null then
    select id into approver from people where lower(email) = lower(p_approver_email) and active;
    if approver is null then return jsonb_build_object('allowed', false, 'reason', 'No active staff record for ' || p_approver_email || '.'); end if;
    if (select level from people where id = approver) = 6 then
      return jsonb_build_object('allowed', false, 'reason', 'The System Architect can''t be an approver.');
    end if;
  end if;
  if nullif(p_role_min, '') is not null and not exists (select 1 from roles where name = p_role_min) then
    return jsonb_build_object('allowed', false, 'reason', 'Unknown role: ' || p_role_min);
  end if;
  if p_level_min is not null and p_level_min not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Minimum level must be 1 to 5.');
  end if;
  if nullif(p_department, '') is not null and not exists (select 1 from org_units where id = p_department) then
    return jsonb_build_object('allowed', false, 'reason', 'No such department: ' || p_department);
  end if;
  insert into authority_rules (action, department, person_id, role_min, level_min, note)
    values (p_action, nullif(p_department, ''), approver, nullif(p_role_min, ''), p_level_min, p_note) returning id into rid;
  perform _publish('core.approval_path.changed', jsonb_build_object('action', p_action, 'rule', rid), null);
  return a || jsonb_build_object('id', rid);
end $$;

create or replace function remove_approval_rule(p_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; act text;
begin
  a := authorize('system.authority.add');
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from authority_rules where id = p_id returning action into act;
  if act is null then return jsonb_build_object('allowed', false, 'reason', 'No such rule.'); end if;
  perform _publish('core.approval_path.changed', jsonb_build_object('action', act, 'removed', p_id), null);
  return a;
end $$;

-- Approval rules can now be limited to a department.
-- (Same check as 0006, with the department scope added.)
create or replace function check_authority(
  p_person uuid, p_action text, p_department text default null,
  p_amount numeric default null, p_creators uuid[] default '{}')
returns text language plpgsql stable security definer set search_path = public as $$
declare lvl int; via uuid; thr numeric := board_threshold(); lim numeric;
begin
  p_creators := array_remove(coalesce(p_creators, '{}'), null);
  select level into lvl from people where id = p_person and active;
  if lvl is null then return 'You are not an active user.'; end if;
  if p_action like 'system.%' then
    if lvl = 6 then return null; end if;
    return 'Only the System Architect can change system structure.';
  end if;
  if lvl = 6 then return 'The System Architect can''t approve district actions.'; end if;
  if p_person = any(p_creators) then
    return 'No one approves their own work, and whoever creates a vendor or employee record can''t pay it.';
  end if;
  if not exists (select 1 from authority_rules where action = p_action) then
    return format('No approver list is set for %s.', p_action);
  end if;
  select c.who into via
  from (
    select p_person as who, 0 as pref
    union all
    select d.from_person, 1 from delegations d
    where d.to_person = p_person and (d.action is null or d.action = p_action)
      and current_date between d.starts and d.ends
  ) c
  join people pp on pp.id = c.who and pp.active and pp.level < 6
  where c.who <> all(p_creators)
    and exists (
      select 1 from authority_rules r
      where r.action = p_action
        and (r.department is null or r.department = p_department)
        and (
           r.person_id = c.who
        or (r.level_min is not null and pp.level >= r.level_min)
        or (r.role_min is not null and (chief_over(c.who, p_department)
              or person_rank(c.who, p_department) >= role_rank((select base from roles where name = r.role_min))))))
  order by c.pref
  limit 1;
  if via is null then return format('You are not on the approver list for %s.', p_action); end if;
  if p_amount is not null then
    if p_amount >= thr then
      return format('Amounts of $%s or more need board approval (CH(LOCAL)).', to_char(thr, 'FM999,999,999,990'));
    end if;
    lim := approval_limit(via, p_department);
    if p_amount > lim then
      return format('$%s is over the approval limit of $%s.', to_char(p_amount, 'FM999,999,999,990.00'), to_char(lim, 'FM999,999,999,990.00'));
    end if;
  end if;
  return null;
end $$;

-- ===========================================================================
-- 5. Bulk import: any kind, a dry run first, all-or-nothing on commit
-- ===========================================================================
create table import_kinds (
  kind text primary key,
  title text not null,
  description text not null,
  who text not null,
  columns jsonb not null,
  sort int not null default 0
);
alter table import_kinds enable row level security;
create policy import_kinds_read on import_kinds for select to authenticated using (current_level() between 1 and 6);

create table import_batches (
  id uuid primary key default gen_random_uuid(),
  kind text not null references import_kinds(kind),
  filename text,
  row_count int not null,
  error_count int not null,
  status text not null check (status in ('Checked','Committed','Rejected')),
  results jsonb not null,
  created_by uuid references people(id),
  created_at timestamptz not null default now()
);
alter table import_batches enable row level security;
create policy import_batches_read on import_batches for select to authenticated
  using (created_by = current_person_id() or current_level() = 6);

-- Small helpers for text cells
create or replace function _cell(r jsonb, k text) returns text language sql immutable as $$ select nullif(trim(r ->> k), '') $$;
create or replace function _yes(r jsonb, k text) returns boolean language sql immutable as $$
  select case lower(coalesce(nullif(trim(r ->> k), ''), 'no')) when 'yes' then true when 'y' then true when 'true' then true
              when '1' then true when 'no' then false when 'n' then false when 'false' then false when '0' then false end
$$;
create or replace function _ok(res jsonb) returns jsonb language plpgsql as $$
begin
  if res ? 'allowed' and not (res ->> 'allowed')::boolean then raise exception '%', res ->> 'reason'; end if;
  return res;
end $$;

-- One row of one kind. Raises with a plain message when the row can't be applied.
create or replace function _import_row(p_kind text, r jsonb) returns text
language plpgsql security definer set search_path = public as $$
declare pid uuid; sup uuid; res jsonb; v uuid; org uuid; tz text := (select value #>> '{}' from settings where key = 'district_timezone');
begin
  case p_kind
  when 'org_units' then
    perform _ok(save_org_unit(_cell(r,'id'), _cell(r,'name'), _cell(r,'kind'), _cell(r,'reports_to'), _cell(r,'head_email')));
    return 'Saved ' || _cell(r,'id');
  when 'roles' then
    perform _ok(save_role(_cell(r,'title'), _cell(r,'base_role')));
    return 'Saved ' || _cell(r,'title');
  when 'people' then
    res := _ok(save_person(_cell(r,'email'), _cell(r,'full_name'), _cell(r,'level')::int, _cell(r,'title'), _cell(r,'employee_id')));
    pid := (res ->> 'id')::uuid;
    if _cell(r,'department') is not null then
      if _cell(r,'job_title') is null then raise exception 'job_title is required with department'; end if;
      if _cell(r,'supervisor_email') is not null then
        select id into sup from people where lower(email) = lower(_cell(r,'supervisor_email'));
        if sup is null then raise exception 'Supervisor % is not loaded yet', _cell(r,'supervisor_email'); end if;
      end if;
      perform _ok(staff_department(pid, _cell(r,'department'), _cell(r,'job_title'), sup, _cell(r,'role_ends')::date));
    end if;
    return 'Saved ' || _cell(r,'email');
  when 'approval_paths' then
    res := _ok(save_approval_rule(_cell(r,'action'), _cell(r,'department'), _cell(r,'approver_email'), _cell(r,'min_role'), _cell(r,'min_level')::int, _cell(r,'note')));
    return 'Rule ' || (res ->> 'id') || ' for ' || _cell(r,'action');
  when 'settings' then
    perform _ok(set_setting(_cell(r,'key'), _cell(r,'value')::jsonb));
    return 'Set ' || _cell(r,'key');
  when 'records' then
    if _cell(r,'kind') not in ('location','item','account_code') then raise exception 'kind must be location, item or account_code'; end if;
    perform _ok(save_record(_cell(r,'kind'), _cell(r,'key'), _cell(r,'name'), coalesce(_cell(r,'data')::jsonb, '{}')));
    return 'Saved ' || _cell(r,'kind') || ' ' || _cell(r,'key');
  when 'vendors' then
    perform _ok(save_vendor(_cell(r,'key'), _cell(r,'name'), coalesce(_yes(r,'w9_on_file'), false), coalesce(_yes(r,'ciq_on_file'), false),
                            coalesce(_cell(r,'basis'), 'None on file'), coalesce(_yes(r,'exempt'), false)));
    return 'Saved ' || _cell(r,'key');
  when 'contracts' then
    perform _ok(save_contract(_cell(r,'key'), _cell(r,'vendor_key'), _cell(r,'what'), _cell(r,'method'), _cell(r,'nte')::numeric,
                              _cell(r,'starts')::date, _cell(r,'ends')::date, _cell(r,'board_action'), coalesce(_cell(r,'spent_before')::numeric, 0)));
    return 'Saved ' || _cell(r,'key');
  when 'budgets' then
    perform _ok(set_budget(_cell(r,'account_key'), _cell(r,'amount')::numeric, coalesce(_yes(r,'is_grant'), false), _cell(r,'fiscal_year')::int));
    return 'Budget ' || _cell(r,'account_key');
  when 'assets' then
    perform _ok(save_asset(_cell(r,'key'), _cell(r,'name'), _cell(r,'location_key'), _cell(r,'cost')::numeric, _cell(r,'acquired')::date,
                           _cell(r,'life_years')::int, 'Imported', _cell(r,'category'), _cell(r,'make'), _cell(r,'model'), _cell(r,'serial'),
                           _cell(r,'pm_interval_days')::int, _cell(r,'next_pm')::date, _cell(r,'replacement_cost')::numeric));
    return 'Saved ' || _cell(r,'key');
  when 'inventory' then
    perform _ok(set_inventory(_cell(r,'item_key'), _cell(r,'location_key'), _cell(r,'on_hand')::numeric, coalesce(_cell(r,'reorder_point')::numeric, 0),
                              coalesce(_cell(r,'reorder_qty')::numeric, 0), coalesce(_cell(r,'unit_cost')::numeric, 0)));
    return 'Stocked ' || _cell(r,'item_key');
  when 'inspection_points' then
    perform _ok(save_inspection_point(_cell(r,'template'), _cell(r,'location_key'), _cell(r,'area'), _cell(r,'asset_key')));
    return 'Saved ' || _cell(r,'area');
  when 'venues' then
    perform _ok(save_venue(_cell(r,'location_key'), _cell(r,'name'), _cell(r,'kind'), _cell(r,'capacity')::int,
      jsonb_strip_nulls(jsonb_build_object('Commercial', _cell(r,'rate_commercial')::numeric, 'Nonprofit', _cell(r,'rate_nonprofit')::numeric,
                                           'District partner', _cell(r,'rate_partner')::numeric)),
      coalesce(_cell(r,'deposit')::numeric, 100), coalesce(_cell(r,'custodial_rate')::numeric, 40), _cell(r,'hvac_zone')));
    return 'Saved ' || _cell(r,'name');
  when 'blackouts' then
    perform _ok(save_blackout((_cell(r,'starts')::timestamp at time zone tz), (_cell(r,'ends')::timestamp at time zone tz),
                              _cell(r,'reason'), _cell(r,'location_key')));
    return 'Blocked ' || _cell(r,'starts');
  when 'reservations' then
    select id into v from venues where location = record_id('location', _cell(r,'location_key')) and name = _cell(r,'venue');
    if v is null then raise exception 'No venue % at %', _cell(r,'venue'), _cell(r,'location_key'); end if;
    select id into org from rental_orgs where lower(name) = lower(_cell(r,'organization'));
    if org is null then raise exception 'No registered organization named %', _cell(r,'organization'); end if;
    res := _ok(request_reservation(v, _cell(r,'event_name'), (_cell(r,'starts')::timestamp at time zone tz), (_cell(r,'ends')::timestamp at time zone tz),
                                   _cell(r,'attendance')::int, coalesce(_cell(r,'layout'), 'As is'), 0, 0, '{}', null, 'once', 1, org));
    if not (res -> 'dates' -> 0 ->> 'created')::boolean then raise exception '%', res -> 'dates' -> 0 ->> 'reason'; end if;
    return 'Requested ' || (res -> 'dates' -> 0 ->> 'id');
  when 'capital_projects' then
    select id into pid from people where lower(email) = lower(_cell(r,'manager_email'));
    perform _ok(save_capital_project(_cell(r,'program'), _cell(r,'name'), _cell(r,'location_key'), _cell(r,'delivery_method'), pid,
                                     _cell(r,'starts')::date, _cell(r,'substantial_completion')::date));
    return 'Saved ' || _cell(r,'name');
  when 'project_budgets' then
    perform _ok(set_project_budget(_cell(r,'project'), _cell(r,'cost_code'), _cell(r,'funding_source'), _cell(r,'amount')::numeric, _cell(r,'reason')));
    return 'Budget ' || _cell(r,'project') || ' ' || _cell(r,'cost_code');
  else
    raise exception 'Unknown import kind %', p_kind;
  end case;
end $$;

-- Check (p_commit = false) or load (p_commit = true) a file's rows. Rows are objects keyed by column name.
-- A load is all or nothing: if any row fails, nothing is saved and every problem is listed.
create or replace function import_rows(p_kind text, p_rows jsonb, p_commit boolean default false, p_filename text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare k import_kinds; me uuid := current_person_id(); results jsonb := '[]'; errors int := 0; i int := 0; r jsonb;
        msg text; extra text; missing text; status text; bid uuid;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Only district staff can import.'); end if;
  select * into k from import_kinds where kind = p_kind;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Unknown import kind: ' || p_kind); end if;
  if jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The file has no rows.');
  end if;
  if jsonb_array_length(p_rows) > 5000 then return jsonb_build_object('allowed', false, 'reason', 'Load at most 5,000 rows at a time.'); end if;

  begin
    for r in select value from jsonb_array_elements(p_rows) loop
      i := i + 1;
      -- The template's example row, left unchanged, is skipped
      if not exists (select 1 from jsonb_array_elements(k.columns) c
                     where coalesce(_cell(r, c ->> 'name'), '') <> coalesce(nullif(c ->> 'example', ''), '')) then
        results := results || jsonb_build_object('row', i, 'ok', true, 'skipped', true, 'message', 'Example row skipped');
        continue;
      end if;
      select string_agg(x, ', ') into extra from jsonb_object_keys(r) x
        where not exists (select 1 from jsonb_array_elements(k.columns) c where c ->> 'name' = x);
      select string_agg(c ->> 'name', ', ') into missing from jsonb_array_elements(k.columns) c
        where (c ->> 'required')::boolean and _cell(r, c ->> 'name') is null;
      begin
        if extra is not null then raise exception 'Unknown columns: %', extra; end if;
        if missing is not null then raise exception 'Missing: %', missing; end if;
        msg := _import_row(p_kind, r);
        results := results || jsonb_build_object('row', i, 'ok', true, 'message', msg);
      exception when others then
        errors := errors + 1;
        results := results || jsonb_build_object('row', i, 'ok', false, 'message', sqlerrm);
      end;
    end loop;
    -- Undo everything on a check, or when any row failed
    if not p_commit or errors > 0 then raise exception 'k12_import_rollback'; end if;
  exception when others then
    if sqlerrm <> 'k12_import_rollback' then raise; end if;
  end;

  status := case when errors > 0 then 'Rejected' when p_commit then 'Committed' else 'Checked' end;
  insert into import_batches (kind, filename, row_count, error_count, status, results, created_by)
    values (p_kind, p_filename, i, errors, status, results, me) returning id into bid;
  perform write_audit('core.import.' || lower(status), case when errors > 0 then 'Denied' else 'Allowed' end,
                      format('%s: %s rows, %s errors', p_kind, i, errors));
  if status = 'Committed' then perform _publish('core.import.committed', jsonb_build_object('kind', p_kind, 'rows', i, 'batch', bid), null); end if;
  return jsonb_build_object('allowed', errors = 0, 'status', status, 'rows', i, 'errors', errors, 'batch', bid, 'results', results);
end $$;

-- The import kinds and their columns (generated from scripts/import_spec.py, same as templates/)
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('org_units', 'Org chart', 'Board, superintendent, chiefs and departments, and who each reports to. Load before people.', 'System Architect', '[{"name": "id", "required": true, "type": "text", "help": "Short id, letters, digits and _ only. Never changes.", "example": "maintenance"}, {"name": "name", "required": true, "type": "text", "help": "Name people see.", "example": "Maintenance"}, {"name": "kind", "required": true, "type": "board | superintendent | chief | department", "help": "What it is.", "example": "department"}, {"name": "reports_to", "required": false, "type": "org unit id", "help": "The unit above it. A department reports to a chief.", "example": "coo"}, {"name": "head_email", "required": false, "type": "email", "help": "The head''s email; that person must be loaded too (load people, then re-run).", "example": "dana.reyes@district.example"}]'::jsonb, 1),
  ('roles', 'Job titles', 'Job titles and the base role each works at. Base roles set what a title may do: Clerk enters, Specialist corrects, Manager+ approves within a limit, Director staffs.', 'System Architect', '[{"name": "title", "required": true, "type": "text", "help": "Job title as people know it.", "example": "HVAC Supervisor"}, {"name": "base_role", "required": true, "type": "Clerk | Specialist | Manager | Assistant Director | Director", "help": "The level it works at.", "example": "Manager"}]'::jsonb, 2),
  ('people', 'Staff and accounts', 'Staff, their level, and their department role. When someone signs in with this email, their account links automatically.', 'System Architect', '[{"name": "email", "required": true, "type": "email", "help": "District email. Unique.", "example": "dana.reyes@district.example"}, {"name": "full_name", "required": true, "type": "text", "help": "", "example": "Dana Reyes"}, {"name": "title", "required": false, "type": "text", "help": "Display title.", "example": "Director of Maintenance"}, {"name": "level", "required": true, "type": "0-6", "help": "0 trustee, 1-4 staff (4 = chief), 5 superintendent, 6 system architect.", "example": "3"}, {"name": "employee_id", "required": false, "type": "text", "help": "HR id, for matching to payroll.", "example": "E10442"}, {"name": "department", "required": false, "type": "org unit id", "help": "Department for the role below.", "example": "maintenance"}, {"name": "job_title", "required": false, "type": "job title", "help": "From the Job titles sheet. Required with department.", "example": "Director"}, {"name": "supervisor_email", "required": false, "type": "email", "help": "Who they report to. Load supervisors first or re-run.", "example": "owen.park@district.example"}, {"name": "role_ends", "required": false, "type": "date YYYY-MM-DD", "help": "For temporary assignments.", "example": ""}]'::jsonb, 3),
  ('approval_paths', 'Approval paths', 'Who may take each official action. One row per approver rule: a named person, a minimum job level, or a minimum staff level. Approval limits still apply.', 'System Architect', '[{"name": "action", "required": true, "type": "action name", "help": "stack.thing.verb, e.g. procurement.po.approve. See docs/stack-map.md.", "example": "procurement.po.approve"}, {"name": "department", "required": false, "type": "org unit id", "help": "Limit the rule to one department. Blank = any.", "example": "maintenance"}, {"name": "approver_email", "required": false, "type": "email", "help": "A named approver. Use one of the three approver columns.", "example": ""}, {"name": "min_role", "required": false, "type": "base role or job title", "help": "Anyone at this role or above in the department.", "example": "Manager"}, {"name": "min_level", "required": false, "type": "1-5", "help": "Anyone at this staff level or above.", "example": ""}, {"name": "note", "required": false, "type": "text", "help": "Why, or the policy it comes from.", "example": "CH(LOCAL)"}]'::jsonb, 4),
  ('settings', 'District settings', 'Change district settings in bulk. Each key''s owner, type and limits are checked as if changed one at a time.', 'Whoever owns each setting', '[{"name": "key", "required": true, "type": "setting key", "help": "See the Settings screen for every key.", "example": "pm_lead_days"}, {"name": "value", "required": true, "type": "JSON value", "help": "Numbers bare, text in quotes, lists in [ ].", "example": "10"}]'::jsonb, 5),
  ('records', 'Shared records', 'Locations, items, account codes and other shared records. Vendors, contracts and assets have their own sheets with more fields.', 'Any staff with a department role', '[{"name": "kind", "required": true, "type": "location | item | account_code", "help": "", "example": "location"}, {"name": "key", "required": true, "type": "text", "help": "The district''s number for it.", "example": "RBE"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Riverbend Elementary"}, {"name": "data", "required": false, "type": "JSON object", "help": "Extra fields, e.g. zone, aliases, condition.", "example": "{\"zone\":\"2\",\"aliases\":[\"Riverbend\"]}"}]'::jsonb, 6),
  ('vendors', 'Vendors', 'Vendors with their paperwork status.', 'Any staff with a department role', '[{"name": "key", "required": true, "type": "text", "help": "Vendor number.", "example": "V-1001"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Gulf Coast Supply"}, {"name": "w9_on_file", "required": false, "type": "yes | no", "help": "", "example": "yes"}, {"name": "ciq_on_file", "required": false, "type": "yes | no", "help": "Conflict of interest questionnaire (Local Gov''t Code 176).", "example": "yes"}, {"name": "basis", "required": false, "type": "text", "help": "How the district buys from them.", "example": "Cooperative contract"}, {"name": "exempt", "required": false, "type": "yes | no", "help": "Exempt from competitive procurement (e.g. utilities).", "example": "no"}]'::jsonb, 7),
  ('contracts', 'Contracts', 'Board-approved contracts and their not-to-exceed amounts.', 'Purchasing (Specialist+)', '[{"name": "key", "required": true, "type": "text", "help": "Contract number.", "example": "K-2240"}, {"name": "vendor_key", "required": true, "type": "vendor number", "help": "", "example": "V-1001"}, {"name": "what", "required": true, "type": "text", "help": "", "example": "Classroom and office supplies"}, {"name": "method", "required": true, "type": "text", "help": "How it was procured.", "example": "Cooperative contract"}, {"name": "nte", "required": true, "type": "number", "help": "Board-approved not-to-exceed.", "example": "450000"}, {"name": "starts", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2025-02-01"}, {"name": "ends", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2027-01-31"}, {"name": "board_action", "required": true, "type": "text", "help": "Minutes and item.", "example": "MIN-2025-01-13 item 9"}, {"name": "spent_before", "required": false, "type": "number", "help": "Spent under it before this system.", "example": "402000"}]'::jsonb, 8),
  ('budgets', 'Budgets', 'Annual budget per account code.', 'Budget office (Director+)', '[{"name": "account_key", "required": true, "type": "account code key", "help": "", "example": "SUP"}, {"name": "amount", "required": true, "type": "number", "help": "", "example": "150000"}, {"name": "is_grant", "required": false, "type": "yes | no", "help": "Grant accounts warn instead of stopping an overspend.", "example": "no"}, {"name": "fiscal_year", "required": false, "type": "year", "help": "Fiscal year by its ending year. Blank = current.", "example": "2027"}]'::jsonb, 9),
  ('assets', 'Assets', 'Equipment and buildings, with preventive maintenance schedules and replacement values (for FCI).', 'Facilities staff', '[{"name": "key", "required": true, "type": "text", "help": "Asset tag.", "example": "AHU-C3"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "AHU C-3, 20 hp"}, {"name": "location_key", "required": false, "type": "location key", "help": "", "example": "RBE"}, {"name": "category", "required": false, "type": "work order category", "help": "", "example": "HVAC"}, {"name": "make", "required": false, "type": "text", "help": "", "example": "Trane"}, {"name": "model", "required": false, "type": "text", "help": "", "example": "M-Series"}, {"name": "serial", "required": false, "type": "text", "help": "", "example": "SN123"}, {"name": "cost", "required": false, "type": "number", "help": "", "example": "64000"}, {"name": "acquired", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2021-06-01"}, {"name": "life_years", "required": false, "type": "number", "help": "", "example": "20"}, {"name": "pm_interval_days", "required": false, "type": "number", "help": "", "example": "90"}, {"name": "next_pm", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": ""}, {"name": "replacement_cost", "required": false, "type": "number", "help": "", "example": "120000"}]'::jsonb, 10),
  ('inventory', 'Inventory', 'Stock on hand by item and location.', 'Purchasing (Specialist+)', '[{"name": "item_key", "required": true, "type": "item key", "help": "Load items on the Shared records sheet first.", "example": "P-FILTER"}, {"name": "location_key", "required": true, "type": "location key", "help": "", "example": "WH-MAIN"}, {"name": "on_hand", "required": true, "type": "number", "help": "", "example": "10"}, {"name": "reorder_point", "required": false, "type": "number", "help": "", "example": "4"}, {"name": "reorder_qty", "required": false, "type": "number", "help": "", "example": "20"}, {"name": "unit_cost", "required": false, "type": "number", "help": "", "example": "12.50"}]'::jsonb, 11),
  ('inspection_points', 'Inspection points', 'Each extinguisher, AED, playground or roof section that gets inspected.', 'Facilities managers', '[{"name": "template", "required": true, "type": "fire_extinguisher | aed | exit_lighting | playground | hvac_filter | roof", "help": "", "example": "fire_extinguisher"}, {"name": "location_key", "required": true, "type": "location key", "help": "", "example": "RBE"}, {"name": "area", "required": true, "type": "text", "help": "Where it is.", "example": "B-hall by room 204"}, {"name": "asset_key", "required": false, "type": "asset tag", "help": "", "example": ""}]'::jsonb, 12),
  ('venues', 'Rental venues', 'Spaces outside groups can rent, with hourly rates by rate class.', 'Facility Rentals (Manager+)', '[{"name": "location_key", "required": true, "type": "location key", "help": "", "example": "RBE"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Main gym"}, {"name": "kind", "required": true, "type": "text", "help": "Gym, Cafeteria, Auditorium, Field, Classroom, Library.", "example": "Gym"}, {"name": "capacity", "required": true, "type": "number", "help": "", "example": "300"}, {"name": "rate_commercial", "required": true, "type": "number", "help": "Per hour.", "example": "120"}, {"name": "rate_nonprofit", "required": false, "type": "number", "help": "Per hour.", "example": "50"}, {"name": "rate_partner", "required": false, "type": "number", "help": "Per hour, district partners.", "example": "0"}, {"name": "deposit", "required": false, "type": "number", "help": "", "example": "100"}, {"name": "custodial_rate", "required": false, "type": "number", "help": "Per hour.", "example": "40"}, {"name": "hvac_zone", "required": false, "type": "text", "help": "Building automation zone id.", "example": "RBE-AHU-2"}]'::jsonb, 13),
  ('blackouts', 'Rental blackout dates', 'District use first: testing days, school events, closures.', 'Facility Rentals (Specialist+)', '[{"name": "starts", "required": true, "type": "date-time", "help": "YYYY-MM-DD HH:MM", "example": "2027-04-14 00:00"}, {"name": "ends", "required": true, "type": "date-time", "help": "", "example": "2027-04-15 00:00"}, {"name": "reason", "required": true, "type": "text", "help": "", "example": "STAAR testing"}, {"name": "location_key", "required": false, "type": "location key", "help": "Blank = district-wide.", "example": "RBE"}]'::jsonb, 14),
  ('reservations', 'Rental bookings', 'Bring in bookings from another system or a calendar export. Each row is checked like a request.', 'Facility Rentals staff', '[{"name": "location_key", "required": true, "type": "location key", "help": "", "example": "RBE"}, {"name": "venue", "required": true, "type": "venue name", "help": "", "example": "Main gym"}, {"name": "organization", "required": true, "type": "registered organization name", "help": "", "example": "Sugar Land Soccer Club"}, {"name": "event_name", "required": true, "type": "text", "help": "", "example": "U12 practice"}, {"name": "starts", "required": true, "type": "date-time", "help": "YYYY-MM-DD HH:MM", "example": "2027-03-02 17:00"}, {"name": "ends", "required": true, "type": "date-time", "help": "", "example": "2027-03-02 19:00"}, {"name": "attendance", "required": true, "type": "number", "help": "", "example": "30"}, {"name": "layout", "required": false, "type": "Banquet | Theater | Classroom | Reception | Boardroom | As is", "help": "", "example": "As is"}]'::jsonb, 15),
  ('capital_projects', 'Capital projects', 'Projects under a program, with their delivery method (Gov''t Code 2269).', 'Construction (Manager+)', '[{"name": "program", "required": true, "type": "program id", "help": "", "example": "2023-BOND"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Riverbend Elementary renovation"}, {"name": "location_key", "required": false, "type": "location key", "help": "", "example": "RBE"}, {"name": "delivery_method", "required": true, "type": "delivery method", "help": "From the district''s list.", "example": "Construction manager at risk"}, {"name": "manager_email", "required": false, "type": "email", "help": "", "example": ""}, {"name": "starts", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": ""}, {"name": "substantial_completion", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2028-07-15"}]'::jsonb, 16),
  ('project_budgets', 'Project budgets', 'Budget lines by project, cost code and funding source.', 'Construction (Director+)', '[{"name": "project", "required": true, "type": "project id", "help": "CP-100", "example": "CP-100"}, {"name": "cost_code", "required": true, "type": "cost code", "help": "", "example": "02-100"}, {"name": "funding_source", "required": true, "type": "funding source id", "help": "", "example": "2023-A"}, {"name": "amount", "required": true, "type": "number", "help": "", "example": "30000000"}, {"name": "reason", "required": true, "type": "text", "help": "", "example": "GMP budget"}]'::jsonb, 17)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;


-- ===========================================================================
-- 6. Approver lists for the new actions, function access
-- ===========================================================================
-- system.* actions need no rows (the System Architect holds them). Finance settings need a named CFO rule:
-- load it on the Approval paths template (action finance.settings.set, approver_email = the CFO).

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname = any(array['link_staff_account','demo_mode','current_person_id','current_level',
             'start_demo','end_demo','whoami','setting_problem','set_setting','set_stack_enabled','save_person','save_org_unit',
             'assign_department_to_chief','save_role','staff_department','save_approval_rule','remove_approval_rule','check_authority',
             '_cell','_yes','_ok','_import_row','import_rows']) loop
    execute format('revoke execute on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'anon') then execute format('revoke execute on function %s from anon', f); end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then execute format('revoke execute on function %s from authenticated', f); end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then execute format('grant execute on function %s to service_role', f); end if;
  end loop;
end $$;
grant execute on function
  current_person_id(), current_level(), demo_mode(),          -- used by row-level security
  start_demo(text), end_demo(), whoami(), set_setting(text, jsonb), set_stack_enabled(text, boolean),
  save_person(text, text, int, text, text, boolean), save_org_unit(text, text, text, text, text),
  assign_department_to_chief(text, text), save_role(text, text),
  staff_department(uuid, text, text, uuid, date),
  save_approval_rule(text, text, text, text, int, text), remove_approval_rule(bigint),
  import_rows(text, jsonb, boolean, text)
to authenticated;
