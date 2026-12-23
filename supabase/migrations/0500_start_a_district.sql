-- 0500: a district can start with any one stack (docs/work-orders/2026-12-23-start-your-district.md).
--
-- Found by running each of the 17 stacks alone in a new district:
--   - the sign-up screen was off, and the function behind it was not: any signed-in account could still make a district;
--   - a new district got no permissions for its job titles, no posting rules, no earnings codes and no new hire checklist, so
--     most stacks opened half empty and bills never reached the ledger;
--   - two set-up steps waited for stack names that were changed long ago, so they never ran;
--   - an event for a stack that is off still ran inside it: work orders, bills and payroll rows nobody could open.
--
-- What this does:
--   1. Sign-ups are closed on the server. The owner opens them, or invites one district by email.
--   2. A practice district: the same start, for a demo visitor, with made-up samples only. It is a sandbox: it is never a real
--      district, never becomes one, and is deleted after seven days.
--   3. A new district, and one that adds a stack, gets what that stack needs to run.
--   4. An event for a stack that is off waits in hand_overs: the list to send to whoever does that work (0544).
--   5. A stack can be turned off. Its records stay, and they are back when it is turned on.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'start a district: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------- 1. sign-ups, closed on the server ----------
create table signup_doors (
  id boolean primary key default true check (id),
  mode text not null default 'closed' check (mode in ('closed', 'invited', 'open')),
  changed_at timestamptz not null default now()
);
create table signup_invites (
  email text primary key check (email = lower(email) and email ~ '^[^@\s]+@[^@\s]+$'),
  district text not null, checked_how text not null,        -- how a person confirmed who is asking
  invited_at timestamptz not null default now(), expires_at timestamptz not null default now() + interval '30 days', used_at timestamptz
);
insert into signup_doors default values;
alter table signup_doors enable row level security;
alter table signup_invites enable row level security;
create policy app_reads on signup_doors for select to k12_app using (true);
create policy app_reads on signup_invites for select to k12_app using (true);
create policy app_uses on signup_invites for update to k12_app using (true) with check (true);
revoke all on signup_doors, signup_invites from anon, authenticated;
grant select on signup_doors, signup_invites to k12_app;
grant update (used_at) on signup_invites to k12_app;

-- closed | invited (this email may) | open | first (a district's own server, before anyone owns a district there)
create function _signup_state(p_email text) returns text language sql stable security definer set search_path = public as $$
  select case
    when not exists (select 1 from organizations where kind = 'demo')
     and not exists (select 1 from org_members m join organizations o on o.id = m.org_id where o.kind = 'district') then 'first'
    when (select mode from signup_doors) = 'open' then 'open'
    when (select mode from signup_doors) = 'invited'
     and exists (select 1 from signup_invites where email = lower(p_email) and used_at is null and expires_at > now()) then 'invited'
    else 'closed' end
$$;
create function signup_state() returns jsonb language sql stable security definer set search_path = public as $$
  -- an invitation is only shown to an address that Google or Microsoft vouches for
  select jsonb_build_object('state', _signup_state(m.mail),
    'district', (select district from signup_invites where email = lower(m.mail) and used_at is null and expires_at > now()))
    from (select case when auth.jwt() #>> '{app_metadata,provider}' in ('google', 'azure') then auth.jwt() ->> 'email' end mail) m
$$;

-- ---------- 2 and 3. one way to set up a district, real or practice ----------
alter table organizations add column practice boolean not null default false;
alter table organizations add constraint organizations_practice_is_a_sandbox check (not practice or (kind = 'sandbox' and expires_at is not null));

do $do$
begin
  if md5(pg_get_functiondef('create_organization(text,text[],boolean)'::regprocedure)) <> 'caca9b2d63bcf161fae81ed82505a63f' then
    raise exception 'start a district: create_organization changed; bring the change into _build_organization'; end if;
end $do$;

create function _build_organization(p_uid uuid, p_name text, p_slug text, p_kind text, p_practice boolean, p_expires timestamptz, p_stacks text[], p_who text, p_mail text)
returns uuid language plpgsql security definer set search_path = public as $$
declare o uuid; tpl uuid; arch uuid; dir uuid;
begin
  insert into organizations (name, slug, kind, practice, expires_at, created_by, terms_accepted_at)
    values (p_name, p_slug, p_kind, p_practice, p_expires, p_uid, now()) returning id into o;
  insert into org_members (org_id, auth_user_id, role) values (o, p_uid, 'owner');
  insert into user_org (auth_user_id, org_id) values (p_uid, o)
    on conflict (auth_user_id) do update set org_id = excluded.org_id, chosen_at = now();
  perform set_config('k12.org', o::text, true);

  -- Starting configuration, copied from the demo district: settings, job titles, approval rules, inspection checklists,
  -- construction cost codes. Then the district's own name, and demo logins off.
  tpl := _starting_district(o);
  if tpl is not null then
    insert into settings (key, value, basis, board_action, category, label, description, value_type, owner, min_value, max_value, options)
      select key, value, basis, board_action, category, label, description, value_type, owner, min_value, max_value, options
        from settings where org_id = tpl;
    insert into roles (name, base, approval_limit, is_base) select name, base, approval_limit, is_base from roles where org_id = tpl;
    insert into inspection_templates (id, name, category, frequency_days, items, basis, active)
      select id, name, category, frequency_days, items, basis, active from inspection_templates where org_id = tpl;
    insert into cost_codes (code, name, category) select code, name, category from cost_codes where org_id = tpl;
  end if;
  update settings set value = to_jsonb(p_name) where org_id = o and key = 'district_name';
  update settings set value = to_jsonb(upper(left(regexp_replace(p_name, '[^A-Za-z]', '', 'g'), 6))) where org_id = o and key = 'district_short';
  update settings set value = 'false' where org_id = o and key = 'demo_mode';
  perform _settings_start_unanswered();

  -- The org chart's top, ready for departments
  insert into org_units (id, name, kind, reports_to) values
    ('board', 'Board of Trustees', 'board', null), ('supt', 'Superintendent', 'superintendent', 'board');
  perform _ensure_chiefs();
  if tpl is not null then
    insert into authority_rules (action, role_min, level_min, note, department)
      select action, role_min, level_min, note, department from authority_rules
       where org_id = tpl and person_id is null and (department is null or department in ('board', 'supt') or department in (select id from chief_defaults));
  end if;

  -- Two hats: the System Architect, linked to the sign-in, and a Director
  insert into people (full_name, title, level, email, auth_user_id)
    values (p_who, 'System Architect', 6, p_mail, p_uid) returning id into arch;
  insert into people (full_name, title, level)
    values (p_who || ' (Director)', 'Director', 3) returning id into dir;
  insert into account_hats (auth_user_id, person_id, label, active) values
    (p_uid, arch, 'System Architect', true), (p_uid, dir, 'Director', false);

  perform _enable_stacks(coalesce(p_stacks, '{}'), dir);
  perform write_audit('core.organization.create', 'Allowed', p_name);
  perform set_config('k12.org', '', true);
  return o;
end $$;

-- Whose starting configuration a new district copies: the demo district, or on a server without one the district the
-- migrations made, while nobody has ever signed in to it. Never a district that someone uses: its settings are its own.
create function _starting_district(p_not uuid) returns uuid language sql stable security definer set search_path = public as $$
  select coalesce((select id from organizations where kind = 'demo' and status = 'Active' and id is distinct from p_not order by created_at limit 1),
                  (select g.id from organizations g where g.id is distinct from p_not and g.kind = 'district'
                      and not exists (select 1 from org_members m where m.org_id = g.id) and not exists (select 1 from people p where p.org_id = g.id and p.auth_user_id is not null)
                    order by g.created_at limit 1))
$$;

create or replace function create_organization(p_name text, p_stacks text[] default '{}', p_accept_terms boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); claims jsonb := auth.jwt(); nm text := trim(coalesce(p_name, '')); mail text := lower(auth.jwt() ->> 'email');
        o uuid; v_base text; v_slug text; door text;
begin
  if uid is null or coalesce((claims ->> 'is_anonymous')::boolean, false) or coalesce(claims #>> '{app_metadata,provider}', '') not in ('google', 'azure') then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with Google or Microsoft first.');
  end if;
  door := _signup_state(mail);
  if door = 'closed' then
    return jsonb_build_object('allowed', false, 'closed', true, 'reason', 'New districts can''t start here yet. You can set up a practice district with made-up files, and keep your list for when it opens.');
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
  if exists (select 1 from unnest(coalesce(p_stacks, '{}')) x(a) where a not in (select app_id from stack_catalog where status = 'live')) then
    return jsonb_build_object('allowed', false, 'reason', 'That stack isn''t available yet. Pick from the live stacks.');
  end if;
  v_base := trim(both '-' from regexp_replace(lower(nm), '[^a-z0-9]+', '-', 'g'));
  v_base := left(case when length(v_base) < 2 then 'district' else v_base end, 40);
  if _starting_district(null) is null then
    return jsonb_build_object('allowed', false, 'reason', 'This server has no starting district to copy, so a new one can''t start here.');
  end if;
  loop   -- always with an ending of its own: a plain address when it is free would tell a stranger which districts are here
    v_slug := v_base || '-' || substr(md5(gen_random_uuid()::text), 1, 4);
    exit when not exists (select 1 from organizations where slug = v_slug);
  end loop;
  o := _build_organization(uid, nm, v_slug, 'district', false, null, p_stacks,
         coalesce(nullif(claims #>> '{user_metadata,full_name}', ''), nullif(claims #>> '{user_metadata,name}', ''), split_part(coalesce(mail, 'Owner'), '@', 1)), mail);
  if door = 'invited' then update signup_invites set used_at = now() where email = mail; end if;
  return jsonb_build_object('allowed', true, 'org', o, 'slug', v_slug);
end $$;

-- A practice district. Only a demo visitor (a temporary session, not an account) has one, and one at a time.
create function start_practice(p_name text, p_stacks text[]) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare uid uuid := auth.uid(); nm text := trim(coalesce(p_name, '')); o uuid;
begin
  if uid is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) is not true then
    return jsonb_build_object('allowed', false, 'reason', 'A practice district belongs to the demo. Sign out of your account first.'); end if;
  if length(nm) not between 2 and 120 then return jsonb_build_object('allowed', false, 'reason', 'Give the practice district a name (2 to 120 characters).'); end if;
  if coalesce(cardinality(p_stacks), 0) = 0 or exists (select 1 from unnest(p_stacks) x(a) where a not in (select app_id from stack_catalog where status = 'live')) then
    return jsonb_build_object('allowed', false, 'reason', 'Pick at least one stack.'); end if;
  if not exists (select 1 from organizations where kind = 'demo' and status = 'Active') then return jsonb_build_object('allowed', false, 'reason', 'There is no demo on this server.'); end if;
  if (select count(*) from organizations where kind = 'sandbox' and expires_at > now()) >= 500 then
    return jsonb_build_object('allowed', false, 'reason', 'The demo is very busy right now. Please try again in a little while.'); end if;
  for o in select g.id from organizations g join org_members m on m.org_id = g.id where m.auth_user_id = uid and g.practice loop
    perform set_config('k12.purging', o::text, true);
    delete from organizations where id = o and practice;
  end loop;
  perform set_config('k12.purging', '', true);
  o := _build_organization(uid, left(nm, 108) || ' (practice)', 'practice-' || substr(md5(gen_random_uuid()::text), 1, 12), 'sandbox', true, now() + interval '7 days', p_stacks, 'You', null);
  return jsonb_build_object('allowed', true, 'org', o, 'expires_at', (select expires_at from organizations where id = o));
end $$;

do $do$ begin   -- a visitor is in their practice district while they chose it, and in the demo otherwise
  perform pg_temp.swap('current_org()', '(select p.org_id from people p where p.auth_user_id = auth.uid() and p.active order by p.created_at limit 1)', '(select p.org_id from people p where p.auth_user_id = auth.uid() and p.active and not exists (select 1 from organizations g where g.id = p.org_id and g.practice) order by p.created_at limit 1)');
  perform pg_temp.swap('current_org()', '(select m.org_id from org_members m where m.auth_user_id = auth.uid() order by m.created_at limit 1)', '(select m.org_id from org_members m where m.auth_user_id = auth.uid() and not exists (select 1 from organizations g where g.id = m.org_id and g.practice) order by m.created_at limit 1)');
end $do$;

-- Back to the demo district, or back to the practice district. Both stay until they expire.
create function use_practice(p_on boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); o uuid;
begin
  select g.id into o from organizations g join org_members m on m.org_id = g.id
   where m.auth_user_id = uid and g.practice and g.expires_at > now() order by g.created_at desc limit 1;
  if p_on then
    if o is null then return jsonb_build_object('allowed', false, 'reason', 'You have no practice district. Start one.'); end if;
    insert into user_org (auth_user_id, org_id) values (uid, o) on conflict (auth_user_id) do update set org_id = excluded.org_id, chosen_at = now();
  else
    delete from user_org u using organizations g where u.auth_user_id = uid and g.id = u.org_id and g.practice;
  end if;
  return jsonb_build_object('allowed', true, 'practice', o is not null);
end $$;

-- Choosing a person in the demo leaves the practice district; reset throws both away, as it did
do $do$
begin
  perform pg_temp.swap('start_demo(text)', $x$  select * into d from demo_personas where key = p_persona;$x$, $x$  perform use_practice(false);
  select * into d from demo_personas where key = p_persona;$x$);
  perform pg_temp.swap('start_demo(text)', $x$     where m.auth_user_id = auth.uid() and g.kind = 'sandbox' and g.status = 'Active' and g.expires_at > now()$x$,
    $x$     where m.auth_user_id = auth.uid() and g.kind = 'sandbox' and not g.practice and g.status = 'Active' and g.expires_at > now()$x$);
  perform pg_temp.swap('whoami()', $x$'kind', o.kind, 'expires_at', o.expires_at)$x$, $x$'kind', o.kind, 'expires_at', o.expires_at, 'practice', o.practice)$x$);
end $do$;

-- What each stack needs from the starting district. Runs when a district is made and whenever it adds a stack
create function _stack_needs(p_org uuid, p_tpl uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  insert into role_capabilities (org_id, base, capability)
    select p_org, r.base, r.capability from role_capabilities r join capabilities c on c.key = r.capability
     where r.org_id = p_tpl and exists (select 1 from catalog_departments x join org_stacks s on s.org_id = p_org and s.stack_id = x.stack_id where x.app_id = c.app_id)
       -- a district that already decided what a job title may do in this stack is left alone
       and not exists (select 1 from role_capabilities have join capabilities hc on hc.key = have.capability where have.org_id = p_org and hc.app_id = c.app_id)
  on conflict do nothing;
  if exists (select 1 from org_stacks where org_id = p_org and stack_id = 'finance') and not exists (select 1 from posting_rules where org_id = p_org) then
    insert into posting_rules (org_id, event, line_no, side, account_rule, memo, active, note)
      select p_org, event, line_no, side, account_rule, memo, active, note from posting_rules where org_id = p_tpl;
  end if;
  if exists (select 1 from org_stacks where org_id = p_org and stack_id = 'payroll') then
    insert into earning_codes (org_id, code, name, federal_taxable, trs_creditable)
      select p_org, code, name, federal_taxable, trs_creditable from earning_codes where org_id = p_tpl on conflict do nothing;
  end if;
  if exists (select 1 from org_stacks where org_id = p_org and stack_id = 'people') then
    insert into onboarding_templates (org_id, id, name, items) select p_org, id, name, items from onboarding_templates where org_id = p_tpl on conflict do nothing;
  end if;
end $$;

do $do$
begin
  perform pg_temp.swap('_enable_stacks(text[],uuid)', $x$  select count(*) into n from stack_catalog$x$, $x$  if tpl is not null then perform _stack_needs(o, tpl); end if;
  delete from stacks_off where org_id = o and app_id = any (p_app_ids);
  select count(*) into n from stack_catalog$x$);
  -- the module is named student, and the Employee Stack's module is named employee
  perform pg_temp.swap('_sis_on_stack()', $x$if new.stack_id = 'student_records' then$x$, $x$if new.stack_id = 'student' and exists (select 1 from people where org_id = new.org_id) then$x$);   -- a copy of the demo has no people yet, and copies its settings
  perform pg_temp.swap('_campus_on_stack()', $x$if new.stack_id = 'student' and$x$, $x$if new.stack_id in ('student', 'employee') and$x$);
end $do$;

-- The finance settings and the Board's limit belong to the finance chief, whoever the org chart says that is. The starting
-- district names its own made-up chief, so a new district had nobody who could change them.
create function _finance_chief_changed() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.id = 'cfo' and coalesce(current_setting('k12.cloning', true), '') <> 'on'
     and exists (select 1 from organizations where id = new.org_id and created_by is not null) then   -- a district that signed itself up; one that has its approval paths keeps them
    delete from authority_rules where org_id = new.org_id and note = 'The finance chief, from the org chart';
    if new.head_person is not null then
      insert into authority_rules (org_id, action, person_id, note)
        select new.org_id, a, new.head_person, 'The finance chief, from the org chart'
          from unnest(array['finance.settings.set', 'finance.board_threshold.set', 'capital.funding.save']) a
         where not exists (select 1 from authority_rules r where r.org_id = new.org_id and r.action = a);
    end if;
  end if;
  return new;
end $$;
create trigger finance_chief_changed after insert or update of head_person on org_units for each row execute function _finance_chief_changed();

-- ---------- 4. work for a stack that is off ----------
create table hand_overs (
  id bigserial primary key,
  event bigint references events(id) on delete cascade deferrable,
  name text not null,                       -- the event's name
  from_app text not null, to_app text not null, to_stack text not null,
  row_ jsonb not null default '{}',         -- filled when it is read (0544): what the file says
  status text not null default 'To send' check (status in ('To send', 'Sent', 'Answered', 'Not needed', 'Taken in here')),
  sent_at timestamptz, sent_by uuid references people(id) on delete set null deferrable,
  their_reference text check (length(their_reference) <= 120), their_status text check (length(their_status) <= 120), answered_on date, note text check (length(note) <= 500),
  created_at timestamptz not null default now()
);
select _org_table('hand_overs');
create unique index hand_overs_once on hand_overs (event, to_stack);
create index hand_overs_open on hand_overs (org_id, from_app, status);
revoke all on hand_overs from anon, authenticated;   -- read through hand_over_list (0544)

create function _app_of_stack(p_stack text) returns text language sql stable security definer set search_path = public as $$
  select app_id from catalog_departments where stack_id = p_stack limit 1 $$;

do $do$
begin
  perform pg_temp.swap('event_fanout()', $x$    insert into event_inbox (event_id, stack) values (new.id, s.stack) on conflict do nothing;$x$,
$x$    -- The stack that would act is off here: nothing runs where nobody can see it. It waits on the list to hand over (0500)
    if s.stack <> 'core' and not exists (select 1 from org_stacks k where k.org_id = new.org_id and k.stack_id = s.stack) then
      if _app_of_stack(new.stack) is distinct from _app_of_stack(s.stack) and _app_of_stack(s.stack) is not null then
        insert into hand_overs (org_id, event, name, from_app, to_app, to_stack)
          values (new.org_id, new.id, new.name, coalesce(_app_of_stack(new.stack), new.stack), _app_of_stack(s.stack), s.stack) on conflict do nothing;
      end if;
      continue;
    end if;
    insert into event_inbox (event_id, stack) values (new.id, s.stack) on conflict do nothing;$x$);
  -- A request to a stack that is off says so, instead of a promise nobody will keep
  perform pg_temp.swap('create_work_order(text,text,text,text,text,text,text,uuid,text,text,text,numeric)', $x$  return _open_work_order($x$,
$x$  if not _stack_on('facilities') then return refuse('facilities.work_order.create', 'Your district doesn''t take work orders in K12 Stack. Use the way your Maintenance office asks for.', p_title); end if;
  return _open_work_order($x$);
  perform pg_temp.swap('create_it_ticket(text,text,text,text,text,text,text,text,text,uuid)', $x$  if coalesce(trim(p_title), '') = '' then$x$,
$x$  if not _stack_on('technology') then return refuse('technology.ticket.create', 'Your district doesn''t take technology tickets in K12 Stack. Use the way your Technology office asks for.', p_title); end if;
  if coalesce(trim(p_title), '') = '' then$x$);
end $do$;

-- ---------- 5. turning a stack off, and on again ----------
create table stacks_off (
  app_id text not null, off_at timestamptz not null default now(), off_by uuid references people(id) on delete set null deferrable, why text check (length(why) <= 300),
  org_id uuid not null default current_org() references organizations(id) on delete cascade, primary key (org_id, app_id)
);
select _org_table('stacks_off');
revoke all on stacks_off from anon, authenticated;   -- read through setup_board

create function _may_set_up() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(current_level(), -1) = 6 or exists (select 1 from org_members where org_id = current_org() and auth_user_id = auth.uid() and role = 'owner') $$;

-- What stops: the screens, the menu and new work from other stacks. What stays: every record, role and setting.
create function turn_off_stack(p_app text, p_why text default null, p_check boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare nm text; listens text[]; waiting int;
begin
  if not _may_set_up() then return refuse('core.stacks.off', 'Only the System Architect turns a stack off.', p_app); end if;
  select name into nm from stack_catalog where app_id = p_app;
  if nm is null or not exists (select 1 from catalog_departments x join org_stacks s on s.stack_id = x.stack_id and s.org_id = current_org() where x.app_id = p_app) then
    return refuse('core.stacks.off', 'That stack isn''t on.', p_app); end if;
  select array_agg(distinct r.from_name || ': ' || r.purpose order by r.from_name || ': ' || r.purpose) into listens from stack_relationships r
   where r.to_app = p_app and r.from_app <> p_app
     and exists (select 1 from catalog_departments x join org_stacks s on s.stack_id = x.stack_id and s.org_id = current_org() where x.app_id = r.from_app);
  select count(*) into waiting from role_assignments a join catalog_departments x on x.department_id = a.department_id and x.app_id = p_app where assignment_active(a);
  if p_check then return jsonb_build_object('allowed', true, 'check', true, 'name', nm, 'people', waiting, 'handed_over', coalesce(to_jsonb(listens), '[]'),
    'say', 'Its screens close for everyone. Every record, role and setting stays, and is back when you turn it on again.'); end if;
  delete from org_stacks s where s.org_id = current_org() and s.stack_id in (select stack_id from catalog_departments where app_id = p_app);
  insert into stacks_off (app_id, off_by, why) values (p_app, current_person_id(), nullif(trim(p_why), ''))
    on conflict (org_id, app_id) do update set off_at = now(), off_by = excluded.off_by, why = excluded.why;
  perform write_audit('core.stacks.off', 'Allowed', nm);
  return jsonb_build_object('allowed', true, 'name', nm);
end $$;

-- ---------- districts that started before this ----------
do $do$
declare o record; t uuid;
begin
  for o in select id from organizations where kind = 'district' and exists (select 1 from org_members where org_id = organizations.id) loop
    perform set_config('k12.org', o.id::text, true);
    t := _starting_district(o.id);
    if t is not null then perform _stack_needs(o.id, t); end if;
    if exists (select 1 from org_stacks where org_id = o.id and stack_id = 'student') then perform _sis_setup(o.id); end if;
    if exists (select 1 from org_stacks where org_id = o.id and stack_id in ('student', 'employee')) then perform _campus_setup(o.id); end if;
  end loop;
  perform set_config('k12.org', '', true);
end $do$;

do $do$
begin
  -- _build_organization, _stack_needs and start_practice cross from one district to another to copy the start, as
  -- create_organization and start_demo do; _signup_state looks at every district. The same reviewed list (docs/organizations.md)
  perform pg_temp.swap('_hand_functions_to_app()', $x$'_enable_stacks',$x$, $x$'_enable_stacks', '_build_organization', '_starting_district', '_stack_needs', 'start_practice', 'use_practice', '_signup_state',$x$);
end $do$;
select _hand_functions_to_app();
