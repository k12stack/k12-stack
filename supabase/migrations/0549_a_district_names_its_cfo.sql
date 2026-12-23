-- 0549: a district that signs itself up names its CFO before Business and Finance turns on (the owner's decision, Dec 23, 2026).
--
-- The finance settings and the Board's purchase limit are the CFO's alone there: no other finance role, no approval path and
-- no stand-in changes them. A district that starts with something else names its CFO later. A practice district has a made-up
-- one, whom the visitor may act as. Districts that were here before are not touched: organizations.cfo_required is false.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'names its cfo: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

alter table organizations add column cfo_required boolean not null default false;   -- set once, when a district signs itself up
alter table organizations add column finance_waits boolean not null default false;  -- it picked Business and Finance, and has no CFO yet

create function _cfo_district() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select cfo_required from organizations where id = current_org()), false) $$;
-- The CFO: a chief, still working here, at the head of the CFO's office on the org chart
create function _cfo() returns uuid language sql stable security definer set search_path = public as $$
  select p.id from org_units u join people p on p.id = u.head_person where u.org_id = current_org() and u.id = 'cfo' and p.active and p.level = 4 and _access_state(p.id) is null $$;

do $do$ begin
  perform pg_temp.swap('_build_organization(uuid,text,text,text,boolean,timestamp with time zone,text[],text,text)', $x$  perform _enable_stacks(coalesce(p_stacks, '{}'), dir);$x$,
    $x$  update organizations set cfo_required = true where id = o;   -- 0549
  perform _enable_stacks(coalesce(p_stacks, '{}'), dir);$x$);
  -- The one place a stack turns on
  perform pg_temp.swap('_enable_stacks(text[],uuid)', $x$  perform _ensure_chiefs(p_app_ids);$x$, $x$  perform _ensure_chiefs(p_app_ids);
  if 'business_office' = any (p_app_ids) and (select cfo_required from organizations where id = o)
     and not exists (select 1 from org_units u join people p on p.id = u.head_person where u.org_id = o and u.id = 'cfo' and p.active and p.level = 4) then
    update organizations set finance_waits = true where id = o;   -- 0549: it turns on when the CFO is named
    p_app_ids := array_remove(p_app_ids, 'business_office');
  elsif 'business_office' = any (p_app_ids) then update organizations set finance_waits = false where id = o and finance_waits; end if;$x$);
  perform pg_temp.swap('add_stacks(text[])', $x$  n := _enable_stacks(p_app_ids, dir);$x$, $x$  if 'business_office' = any (p_app_ids) and _cfo_district() and _cfo() is null then
    return jsonb_build_object('allowed', false, 'needs_cfo', true, 'reason', 'Name your CFO first, on the page that sets up your district. Business and Finance turns on after that.'); end if;
  n := _enable_stacks(p_app_ids, dir);$x$);
  -- Who may change what is the CFO's
  perform pg_temp.swap('check_authority(uuid,text,text,numeric,uuid[])', $x$  if p_person = any(p_creators) or exists$x$, $x$  if p_action in ('finance.settings.set', 'finance.board_threshold.set') and _cfo_district() then   -- 0549
    return case when p_person = _cfo() then null when _cfo() is null then 'Only the CFO changes this, and your district has not named one yet.' else 'Only the CFO changes this.' end; end if;
  if p_person = any(p_creators) or exists$x$);
end $do$;

-- The bond programs on Funding follow the CFO too, unless the district has its own approval path for them (0500, now by cfo_required)
create or replace function _finance_chief_changed() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.id = 'cfo' and coalesce(current_setting('k12.cloning', true), '') <> 'on' and exists (select 1 from organizations where id = new.org_id and cfo_required) then
    delete from authority_rules where org_id = new.org_id and note = 'The CFO, from the org chart';
    if exists (select 1 from people where id = new.head_person and level = 4) then
      insert into authority_rules (org_id, action, person_id, note)
        select new.org_id, a, new.head_person, 'The CFO, from the org chart' from unnest(array['finance.settings.set', 'finance.board_threshold.set', 'capital.funding.save']) a
         where not exists (select 1 from authority_rules r where r.org_id = new.org_id and r.action = a);
    end if;
  end if;
  return new;
end $$;

-- Naming the CFO: someone already on the staff list, a new person by name and work email, or the one setting up, who holds it as
-- one more role. What waited for a CFO turns on.
create function name_cfo(p_name text default null, p_email text default null, p_me boolean default false, p_person uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o organizations; nm text := trim(coalesce(p_name, '')); mail text := lower(trim(coalesce(p_email, ''))); who uuid; dir uuid; hat boolean := coalesce(p_me, false); on_ int := 0;
begin
  if not _may_set_up() then return refuse('core.cfo.name', 'Only the System Architect names the CFO.'); end if;
  select * into o from organizations where id = current_org();
  if not coalesce(o.cfo_required, false) then return refuse('core.cfo.name', 'Your district names its chiefs on the org chart, in Core.'); end if;
  if o.practice then   -- nobody's real name goes into a practice district
    nm := 'Casey Moreno (made up)'; mail := ''; hat := true; p_person := null;
    select id into who from people where full_name = nm and level = 4 and active;
  elsif p_person is not null then
    select id into who from people where id = p_person and active and level between 1 and 5;
    if who is null then return refuse('core.cfo.name', 'Choose someone on your staff list.'); end if;
  elsif hat then
    select p.id into who from account_hats h join people p on p.id = h.person_id where h.auth_user_id = auth.uid() and p.active and p.level = 4 limit 1;
    select full_name into nm from people p join account_hats h on h.person_id = p.id where h.auth_user_id = auth.uid() and p.level = 6 limit 1;
    if nm is null then return refuse('core.cfo.name', 'Give the CFO''s name and work email.'); end if;
    nm := nm || ' (CFO)';
  else
    if length(nm) not between 2 and 120 then return refuse('core.cfo.name', 'Give the CFO''s name.'); end if;
    if mail !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return refuse('core.cfo.name', 'Give the CFO''s work email. They sign in with it.'); end if;
    select id into who from people where lower(email) = mail and active and level < 6;
    if who is null and exists (select 1 from people where lower(email) = mail) then return refuse('core.cfo.name', 'That email belongs to a System Architect or to someone who left. If you are the CFO too, choose "I am the CFO".'); end if;
  end if;
  if who is null then insert into people (full_name, title, level, email) values (nm, 'Chief Financial Officer', 4, nullif(mail, '')) returning id into who;
  else update people set title = 'Chief Financial Officer', level = 4 where id = who and (level <> 4 or title is distinct from 'Chief Financial Officer'); end if;
  if hat then insert into account_hats (auth_user_id, person_id, label, active) values (auth.uid(), who, 'CFO', false) on conflict do nothing; end if;
  perform _ensure_chiefs('{}');
  update org_units set head_person = who where id = 'cfo';
  perform write_audit('core.cfo.name', 'Allowed', 'The CFO is named');
  if o.finance_waits then
    select h.person_id into dir from account_hats h join people p on p.id = h.person_id where h.auth_user_id = auth.uid() and p.level = 3 limit 1;
    on_ := _enable_stacks(array['business_office'], dir);
  end if;
  return jsonb_build_object('allowed', true, 'name', (select full_name from people where id = who), 'turned_on', on_ > 0,
    'say', case when on_ > 0 then 'Your CFO is named, and Business and Finance is on.' else 'Your CFO is named.' end);
end $$;

-- A suggested choice on the setup board, taken by whichever of this person's own roles may make it. Someone who set up a small
-- district and is its CFO too should not have to know which of the two they are at the moment.
create function set_setup_choice(p_key text, p_value jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare was uuid := current_person_id(); h uuid; why text := setting_problem(p_key); r jsonb;
begin
  if why is null then return set_setting(p_key, p_value); end if;
  for h in select x.person_id from account_hats x join people p on p.id = x.person_id and p.active where x.auth_user_id = auth.uid() and x.org_id = current_org() and x.person_id <> was loop
    perform _ok(switch_hat(h));
    if setting_problem(p_key) is null then r := set_setting(p_key, p_value); perform _ok(switch_hat(was)); return r; end if;
  end loop;
  perform _ok(switch_hat(was));
  return refuse('core.setting.set', why, p_key);
end $$;

do $do$ begin
  perform pg_temp.swap('setup_board()', $x$    'practice', (select practice from organizations where id = current_org()),$x$, $x$    'practice', (select practice from organizations where id = current_org()),
    'cfo', case when lead and _cfo_district() then jsonb_build_object('name', (select full_name from people where id = _cfo()), 'waits', (select finance_waits and _cfo() is null from organizations where id = current_org())) end,$x$);
end $do$;
revoke all on function _cfo_district(), _cfo(), name_cfo(text, text, boolean, uuid), set_setup_choice(text, jsonb) from public, anon, authenticated;
grant execute on function name_cfo(text, text, boolean, uuid), set_setup_choice(text, jsonb) to authenticated;
select _hand_functions_to_app();
