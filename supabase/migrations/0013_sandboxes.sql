-- K12 Stack: private demo sandboxes. Every demo visitor gets their own copy of Demo ISD to click through and change:
-- submit work orders, turn requisitions into POs, pay invoices, book a gym, approve change orders. Nobody sees
-- anyone else's changes, and the shared demo district (the template) never changes.
--
--   * The first time a visitor opens a stack, start_demo() makes a sandbox organization and copies the demo district
--     into it (_clone_org: every row, with new ids, and dates moved forward so the demo always looks current).
--   * Switching roles reuses the same sandbox. reset_sandbox() throws it away; the next stack you open starts fresh.
--   * Sandboxes expire after 7 days; the hourly sweep deletes expired ones. At most 500 run at once.

-- ===========================================================================
-- 1. Bookkeeping
-- ===========================================================================
alter table organizations add column seeded_at timestamptz;     -- when the demo district's data was made (its dates are relative to this)
update organizations o set seeded_at = coalesce((select min(a.at) from audit_log a where a.org_id = o.id), o.created_at)
 where kind = 'demo';

alter table people add column template_id uuid;                  -- in a sandbox: the demo-district person this one was copied from
alter table rental_orgs add column template_id uuid;
create index people_template on people (org_id, template_id) where template_id is not null;
create index rental_orgs_template on rental_orgs (org_id, template_id) where template_id is not null;

alter table demo_sessions add column org_id uuid references organizations(id) on delete cascade;

-- Foreign keys can be checked at the end of the transaction, so a copy can be loaded in any order.
do $$
declare f record;
begin
  for f in select c.conrelid::regclass as tbl, c.conname from pg_constraint c join pg_namespace n on n.oid = c.connamespace
            where n.nspname = 'public' and c.contype = 'f' and not c.condeferrable loop
    execute format('alter table %s alter constraint %I deferrable initially immediate', f.tbl, f.conname);
  end loop;
end $$;

-- ===========================================================================
-- 2. A demo session works in the visitor's sandbox
-- ===========================================================================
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

-- The demo persona is the copy of that person in your sandbox (or the person itself in the demo district).
create or replace function current_person_id() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select id from people where auth_user_id = auth.uid() and active),
    (select p.id from demo_sessions s join demo_personas d on d.key = s.persona
       join people p on (p.id = d.person or p.template_id = d.person)
      where s.auth_user_id = auth.uid() and p.active and p.demo and demo_mode()
      order by (p.template_id is not null) desc limit 1))
$$;
alter function current_person_id() owner to k12_app;

-- ===========================================================================
-- 3. Copy an organization
-- ===========================================================================
-- Copying events must not run their handlers again (the copied rows already hold the results).
do $$
declare def text;
begin
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'event_fanout';
  if position('declare s record;' in def) = 0 or position('begin' in def) = 0 then
    raise exception 'sandboxes: event_fanout changed; update this migration';
  end if;
  execute regexp_replace(def, 'declare s record;\s*begin',
    E'declare s record;\nbegin\n  if current_setting(''k12.cloning'', true) = ''on'' then return new; end if;');
end $$;

-- The audit log stays append-only, except when a sandbox is thrown away.
create or replace function audit_no_change() returns trigger language plpgsql as $$
begin
  if tg_op = 'DELETE' and current_setting('k12.purging', true) = old.org_id::text then return old; end if;
  raise exception 'The audit log is append-only';
end $$;

create or replace function _clone_org(p_from uuid, p_to uuid, p_shift interval) returns int
language plpgsql security definer set search_path = public as $$
declare
  t record; k record; a record;
  pkcol text; pkdef text; cols text; sel text; expr text; ref regclass; n int; total int := 0;
  skip text[] := array['organizations', 'org_members', 'user_org', 'org_stacks', 'import_batches', 'renter_accounts',
                       'wo_drafts', 'demo_sessions'];
begin
  perform set_config('k12.cloning', 'on', true);
  set constraints all deferred;
  drop table if exists _clone_map;
  create temporary table _clone_map (tbl regclass, old text, new text, primary key (tbl, old));

  -- Pass 1: new ids for every row whose key the database generates (uuids and numbered ids like WO-1001)
  for t in select c.oid::regclass as tbl from pg_class c join pg_namespace s on s.oid = c.relnamespace
            where s.nspname = 'public' and c.relkind = 'r' and c.relname <> all (skip)
              and exists (select 1 from pg_attribute x where x.attrelid = c.oid and x.attname = 'org_id' and not x.attisdropped) loop
    pkcol := null; pkdef := null;
    select x.attname, pg_get_expr(d.adbin, d.adrelid) into pkcol, pkdef
      from pg_constraint c join pg_attribute x on x.attrelid = c.conrelid and x.attnum = c.conkey[1]
      left join pg_attrdef d on d.adrelid = x.attrelid and d.adnum = x.attnum
     where c.conrelid = t.tbl and c.contype = 'p' and array_length(c.conkey, 1) = 1;
    if pkdef is not null then
      execute format('insert into _clone_map select %L::regclass, %I::text, (%s)::text from %s where org_id = $1', t.tbl, pkcol, pkdef, t.tbl)
        using p_from;
    end if;
  end loop;

  -- Pass 2: copy each table, translating keys and moving dates
  for t in select c.oid::regclass as tbl, c.relname from pg_class c join pg_namespace s on s.oid = c.relnamespace
            where s.nspname = 'public' and c.relkind = 'r' and c.relname <> all (skip)
              and exists (select 1 from pg_attribute x where x.attrelid = c.oid and x.attname = 'org_id' and not x.attisdropped) loop
    cols := ''; sel := '';
    for a in select x.attname, x.atttypid, format_type(x.atttypid, x.atttypmod) as typ from pg_attribute x
              where x.attrelid = t.tbl and x.attnum > 0 and not x.attisdropped and x.attgenerated = '' order by x.attnum loop
      expr := format('t.%I', a.attname);
      if a.attname = 'org_id' then
        expr := quote_literal(p_to) || '::uuid';
      elsif exists (select 1 from _clone_map m where m.tbl = t.tbl limit 1)
            and exists (select 1 from pg_constraint c where c.conrelid = t.tbl and c.contype = 'p' and array_length(c.conkey, 1) = 1
                          and c.conkey[1] = (select attnum from pg_attribute where attrelid = t.tbl and attname = a.attname)) then
        expr := format('(select m.new from _clone_map m where m.tbl = %L::regclass and m.old = t.%I::text)::%s', t.tbl, a.attname, a.typ);
      else
        -- a foreign key on this column alone (org_id aside) to a table whose ids were renumbered
        ref := null;
        select c.confrelid::regclass into ref from pg_constraint c
         where c.conrelid = t.tbl and c.contype = 'f'
           and (select array_agg(x.attname::text) from unnest(c.conkey) u(n) join pg_attribute x on x.attrelid = c.conrelid and x.attnum = u.n
                 where x.attname <> 'org_id') = array[a.attname::text]
           and exists (select 1 from _clone_map m where m.tbl = c.confrelid)
         limit 1;
        if ref is not null then
          expr := format('coalesce((select m.new from _clone_map m where m.tbl = %L::regclass and m.old = t.%I::text)::%s, t.%I)',
                         ref, a.attname, a.typ, a.attname);
        elsif a.typ in ('timestamp with time zone', 'timestamp without time zone') then
          expr := format('t.%I + %L::interval', a.attname, p_shift);
        elsif a.typ = 'date' then
          expr := format('(t.%I + %L::interval)::date', a.attname, p_shift);
        elsif a.typ = 'tstzrange' then
          expr := format('tstzrange(lower(t.%I) + %L::interval, upper(t.%I) + %L::interval, ''[)'')', a.attname, p_shift, a.attname, p_shift);
        end if;
      end if;
      if t.relname = 'people' and a.attname = 'auth_user_id' then expr := 'null::uuid'; end if;
      if t.relname in ('people', 'rental_orgs') and a.attname = 'template_id' then expr := 't.id'; end if;
      cols := cols || case when cols = '' then '' else ', ' end || quote_ident(a.attname);
      sel := sel || case when sel = '' then '' else ', ' end || expr;
    end loop;
    execute format('insert into %s (%s) select %s from %s t where t.org_id = $1 order by 1', t.tbl, cols, sel, t.tbl) using p_from;
    get diagnostics n = row_count;
    total := total + n;
  end loop;

  set constraints all immediate;
  perform set_config('k12.cloning', '', true);
  drop table _clone_map;
  return total;
end $$;
revoke all on function _clone_org(uuid, uuid, interval) from public;

-- ===========================================================================
-- 4. Start a demo: your own sandbox, the role you picked
-- ===========================================================================
create or replace function start_demo(p_persona text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d demo_personas; tpl organizations; o uuid; pid uuid; rorg uuid; made boolean := false; shift interval;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) is not true then
    return jsonb_build_object('allowed', false, 'reason', 'Demo logins use a temporary demo session, not a real account.');
  end if;
  select * into d from demo_personas where key = p_persona;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such demo login.'); end if;
  select g.* into tpl from organizations g
   where g.status = 'Active'
     and g.id = coalesce((select org_id from people where id = d.person), (select org_id from rental_orgs where id = d.renter_org));
  if tpl.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such demo login.'); end if;

  -- A district testing its own demo logins works in place. The demo district is copied into a sandbox per visitor.
  if tpl.kind <> 'demo' then
    o := tpl.id;
  else
    select g.id into o from organizations g join org_members m on m.org_id = g.id
     where m.auth_user_id = auth.uid() and g.kind = 'sandbox' and g.status = 'Active' and g.expires_at > now()
     order by g.created_at desc limit 1;
  end if;
  if o is null then
    if (select count(*) from organizations where kind = 'sandbox' and expires_at > now()) >= 500 then
      return jsonb_build_object('allowed', false, 'reason', 'The demo is very busy right now. Please try again in a little while.');
    end if;
    insert into organizations (name, slug, kind, created_by, expires_at, terms_accepted_at, public_slug_dashboard, seeded_at)
      values (tpl.name, 'sandbox-' || substr(md5(gen_random_uuid()::text), 1, 12), 'sandbox', auth.uid(),
              now() + interval '7 days', now(), true, now())
      returning id into o;
    insert into org_members (org_id, auth_user_id, role) values (o, auth.uid(), 'owner');
    insert into org_stacks (org_id, stack_id) select o, stack_id from org_stacks where org_id = tpl.id;
    shift := make_interval(days => (current_date - coalesce(tpl.seeded_at, tpl.created_at)::date));
    perform _clone_org(tpl.id, o, shift);
    made := true;
  end if;

  perform set_config('k12.org', o::text, true);
  if not demo_mode() then return jsonb_build_object('allowed', false, 'reason', 'Demo logins are off for this district.'); end if;
  delete from renter_accounts where auth_user_id = auth.uid() and demo;
  insert into demo_sessions (auth_user_id, persona, org_id) values (auth.uid(), p_persona, o)
    on conflict (auth_user_id) do update set persona = excluded.persona, org_id = excluded.org_id, started_at = now();
  if d.renter_org is not null then
    select id into rorg from rental_orgs where org_id = o and (template_id = d.renter_org or id = d.renter_org)
     order by (template_id is not null) desc limit 1;
    insert into renter_accounts (auth_user_id, org, name, email, demo, org_id)
      values (auth.uid(), rorg, d.label, 'demo-renter@example.org', true, o);
  end if;
  return jsonb_build_object('allowed', true, 'persona', p_persona, 'label', d.label, 'sandbox', o, 'new_sandbox', made,
                            'expires_at', (select expires_at from organizations where id = o));
end $$;

-- Throw your sandbox away. The next stack you open starts a fresh copy.
create or replace function reset_sandbox() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o uuid;
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'No demo session.'); end if;
  for o in select g.id from organizations g join org_members m on m.org_id = g.id
            where m.auth_user_id = auth.uid() and g.kind = 'sandbox' loop
    perform set_config('k12.purging', o::text, true);
    delete from organizations where id = o and kind = 'sandbox';
  end loop;
  perform set_config('k12.purging', '', true);
  delete from renter_accounts where auth_user_id = auth.uid() and demo;
  delete from demo_sessions where auth_user_id = auth.uid();
  return jsonb_build_object('allowed', true);
end $$;
revoke all on function reset_sandbox() from public;
grant execute on function reset_sandbox() to authenticated;

-- The public bond dashboard shows your own sandbox's numbers when you're in one
create or replace function public_bond_dashboard(p_org text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o uuid;
begin
  if p_org is null then
    select id into o from organizations where id = current_org() and status = 'Active' and public_slug_dashboard;
  end if;
  if o is null then
    select id into o from organizations
     where status = 'Active' and public_slug_dashboard and kind <> 'sandbox'
       and (p_org is null or slug = lower(p_org))
     order by (kind = 'demo') desc, created_at limit 1;
  end if;
  if o is null then return jsonb_build_object('enabled', false); end if;
  perform set_config('k12.org', o::text, true);
  return _public_bond_dashboard();
end $$;

-- ===========================================================================
-- 5. The sweep also clears expired sandboxes
-- ===========================================================================
create or replace function sweep_all_organizations() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o record; out jsonb := '{}'; gone int := 0;
begin
  for o in select id from organizations where kind = 'sandbox' and expires_at <= now() loop
    perform set_config('k12.purging', o.id::text, true);
    delete from organizations where id = o.id;
    gone := gone + 1;
  end loop;
  perform set_config('k12.purging', '', true);
  for o in select id, slug from organizations where status = 'Active' and (expires_at is null or expires_at > now()) loop
    perform set_config('k12.org', o.id::text, true);
    out := out || jsonb_build_object(o.slug, facilities_sweep());
  end loop;
  perform set_config('k12.org', '', true);
  return out || jsonb_build_object('_sandboxes_removed', gone);
end $$;
revoke all on function sweep_all_organizations() from public;

-- whoami says when your sandbox expires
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
    'stacks', (select coalesce(jsonb_agg(stack_id order by stack_id), '[]') from org_stacks where org_id = current_org()))
$$;
alter function whoami() owner to k12_app;

-- ===========================================================================
-- 6. The reviewed cross-organization list grows by two
-- ===========================================================================
create or replace function _hand_functions_to_app() returns int
language plpgsql set search_path = public as $$
declare f record; n int := 0;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef and pg_get_userbyid(p.proowner) <> 'k12_app'
              and p.proname not in ('current_org', 'public_bond_dashboard', 'sweep_all_organizations', 'create_organization',
                                    'choose_organization', 'auth_user_for_email', 'link_staff_account', 'start_demo',
                                    'register_renter', '_clone_org', 'reset_sandbox') loop
    execute format('alter function %s owner to k12_app', f.sig);
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function _hand_functions_to_app() from public;
select _hand_functions_to_app();
