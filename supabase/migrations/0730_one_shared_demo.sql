-- 0730: one shared demo, started over every night (docs/work-orders/2026-12-24-one-shared-demo.md, docs/organizations.md).
--
-- Thomas, Dec 24, 2026: "I don't even know if I want each district to be able to start their own sandbox. All changes should
-- just stay and the database should just reset nightly." Until now every visitor got a private copy of the demo district. Making
-- and deleting those copies was most of the work the small demo server did, and most of its space after the log.
--
-- Now there are two:
--   the original   organizations.kind = 'demo': what the seed files made. Nobody signs in to it and no job runs in it.
--   today's demo   organizations.shared: one copy of the original. Every visitor works in it and sees what the others changed.
-- At 3 AM the district's time a new copy of the original takes its place, with its dates moved up to this week, and the old
-- one is deleted. It is one transaction: if anything goes wrong, yesterday's demo stays and it is tried again.
--
-- A real district is not touched: every statement here names a demo or a copy of it.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0730: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ the shared demo
alter table organizations add column if not exists shared boolean not null default false;
comment on column organizations.shared is 'Today''s demo: the one copy of the demo district that every visitor works in (0730). A new one takes its place each night.';

-- Its id says what it is, so a rule about the shared demo costs a real district nothing to pass (0731). A district's own id is
-- drawn at random; one that began this way (1 in 4 billion) is refused here and drawn again.
create or replace function _shared_demo(p_org uuid) returns boolean language sql immutable parallel safe set search_path = public as $$
  select p_org between 'dede0000-0000-0000-0000-000000000000' and 'dede0000-ffff-ffff-ffff-ffffffffffff'
$$;
alter table organizations add constraint organizations_shared_demo check (
  (not _shared_demo(id) or (kind = 'sandbox' and not practice)) and (not shared or _shared_demo(id)));
create unique index organizations_one_shared on organizations (shared) where shared;

-- When the demo starts over next: 3 AM where the district is
create or replace function _demo_starts_over(p_after timestamptz default now()) returns timestamptz language sql stable set search_path = public as $$
  select (case when l::time < '03:00' then l::date else l::date + 1 end + time '03:00') at time zone _tz() from (select p_after at time zone _tz() as l) x
$$;

-- ------------------------------------------------------------------ what happened to it, and who may start it over
create table ops.demo_resets (
  id bigint generated always as identity primary key,
  why text not null check (why in ('first', 'night', 'button', 'new samples')),
  asked_by uuid,                                      -- the sign-in that pressed the button
  asked_at timestamptz not null default now(),
  started_at timestamptz, finished_at timestamptz,
  outcome text not null default 'Asked' check (outcome in ('Asked', 'Done', 'Failed')),
  says text, org uuid, rows_copied int, megabytes numeric
);
create unique index demo_resets_one_asked on ops.demo_resets ((true)) where outcome = 'Asked';
-- Whose sign-in may start the public demo over. Added on the server by its owner; never by a screen, a migration or a seed.
create table ops.demo_keepers (auth_user_id uuid primary key references auth.users(id) on delete cascade, added_at timestamptz not null default now());
alter table ops.demo_resets enable row level security;
alter table ops.demo_keepers enable row level security;
revoke all on ops.demo_resets, ops.demo_keepers from public, anon, authenticated;

-- The person behind the sign-in, never the made-up person they are working as: a visitor's sign-in is a temporary one with no
-- account, so whoever they play, the demo's own System Architect included, they are refused here.
create or replace function ops.may_reset_demo() returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select auth.uid() is not null
     and coalesce((auth.jwt() ->> 'is_anonymous')::boolean, true) = false
     and exists (select 1 from auth.users u where u.id = auth.uid() and not coalesce(u.is_anonymous, false))
     and exists (select 1 from organizations where kind = 'demo' and status = 'Active')
     and (exists (select 1 from ops.demo_keepers k where k.auth_user_id = auth.uid())
          -- on a district's own server, where no owner was named, its System Architect
          or (not exists (select 1 from ops.demo_keepers) and (select count(*) from organizations where kind = 'district') = 1
              and exists (select 1 from people p join organizations g on g.id = p.org_id and g.kind = 'district'
                           where p.auth_user_id = auth.uid() and p.active and p.level = 6)))
$$;

-- ------------------------------------------------------------------ a copy, and a fast end
-- To delete a copy in one statement, the database looks for each of its rows in every table that could point at it, and most of
-- those columns have no index: the live server could not do it in its two minutes. A copy goes whole, so nothing in it is left to
-- point at anything, and that search is switched off here, for the one transaction that deletes. Making a copy does the same: the
-- original's rows lead to each other already, and loading every table's own rules for 29,000 rows took 150 MB of the live
-- server's 500. The few rules that give a copy a fresh token, number or audit chain say so ("enable always", below) and still run.
-- A server that doesn't let this role do so deletes the slower way.
create or replace function ops.row_checks(p_on boolean) returns boolean language plpgsql set search_path = pg_catalog, pg_temp as $$
begin
  execute format('set local session_replication_role = %s', case when p_on then 'origin' else 'replica' end);
  return true;
exception when insufficient_privilege then return false;
end $$;

create or replace function ops.demo_tz() returns text language sql stable set search_path = public, pg_temp as $$
  select coalesce((select value #>> '{}' from settings s join organizations o on o.id = s.org_id where o.kind = 'demo' and s.key in ('district_timezone', 'hr_time_zone') and s.value #>> '{}' is not null order by s.key limit 1), 'America/Chicago')
$$;
-- Today where the demo district is, never the server's day
create or replace function ops.demo_shift(p_tpl uuid, p_on date default null) returns interval language sql stable set search_path = public, pg_temp as $$
  select make_interval(days => (floor((coalesce(p_on, (now() at time zone z.tz)::date) - (coalesce(o.seeded_at, o.created_at) at time zone z.tz)::date) / 7.0) * 7)::int)
    from organizations o, (select ops.demo_tz() as tz) z
   where o.id = p_tpl
$$;

do $$ declare t record; begin
  for t in select g.tgrelid::regclass as tbl, g.tgname from pg_trigger g join pg_proc f on f.oid = g.tgfoid
            where not g.tgisinternal and f.proname in ('_clone_learning_ids', '_clone_fresh_token', '_hire_fresh_token', '_tk_clone_fresh_serial', 'audit_chain') loop
    execute format('alter table %s enable always trigger %I', t.tbl, t.tgname);
  end loop;
end $$;

-- A copy of the original, whole or not at all
drop function ops.copy_demo(uuid, uuid);
create function ops.copy_demo(p_tpl uuid) returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare o uuid := ('dede0000' || substr(gen_random_uuid()::text, 9))::uuid; was text := coalesce(current_setting('k12.org', true), ''); n int; lost text; fast boolean;
begin
  insert into organizations (id, name, slug, kind, terms_accepted_at, public_slug_dashboard, seeded_at)
    select o, g.name, 'sandbox-de' || substr(md5(o::text), 1, 10), 'sandbox', now(), true, now() from organizations g where g.id = p_tpl;
  insert into org_stacks (org_id, stack_id) select o, stack_id from org_stacks where org_id = p_tpl;
  perform set_config('k12.org', o::text, true);
  fast := ops.row_checks(false);
  n := _clone_org(p_tpl, o, ops.demo_shift(p_tpl));
  if fast then perform ops.row_checks(true); end if;
  -- Nobody is let in to a copy that a made-up person is missing from
  select string_agg(d.key, ', ') into lost from demo_personas d
   where (d.person is not null and not exists (select 1 from people p where p.org_id = o and p.template_id = d.person and p.active))
      or (d.renter_org is not null and not exists (select 1 from rental_orgs r where r.org_id = o and r.template_id = d.renter_org))
      or (d.guardian_email is not null and not exists (select 1 from guardians x where x.org_id = o and lower(x.email) = lower(d.guardian_email)))
      or (d.student_local_id is not null and not exists (select 1 from students s where s.org_id = o and s.local_id = d.student_local_id));
  if lost is not null then raise exception 'The new demo has nobody for %', left(lost, 200); end if;
  perform set_config('k12.org', was, true), set_config('k12.demo_rows', n::text, true);
  return o;
end $$;

-- Puts a new copy in today's place. Everybody who has the demo open stays the person they were, in the new one.
create or replace function ops.reset_demo() returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare tpl organizations; o uuid; was uuid;
begin
  -- Not while the original is being loaded (ops.empty_demo holds this to the end)
  if not pg_try_advisory_xact_lock(hashtext('ops.demo_original')) then raise exception 'The sample data is being loaded.'; end if;
  select * into tpl from organizations where kind = 'demo' and status = 'Active' order by created_at limit 1;
  if tpl.id is null then raise exception 'There is no demo on this server.'; end if;
  -- The free database plan stops taking writes at 500 MB, and a copy needs about 10
  if pg_database_size(current_database()) > 480 * 1024 * 1024::bigint and exists (select 1 from organizations where shared) then raise exception 'The database is nearly full.'; end if;
  if to_regclass('pg_temp._demo_visitors') is not null then
    insert into demo_sessions (auth_user_id, persona, started_at, org_id) select v.auth_user_id, v.persona, v.started_at, tpl.id from _demo_visitors v join demo_personas d on d.key = v.persona on conflict do nothing;
  end if;
  o := ops.copy_demo(tpl.id);
  select id into was from organizations where shared;
  -- today's demo, and every private copy there was before 0730, ends here
  update organizations set shared = false, expires_at = least(coalesce(expires_at, now()), now())
   where kind = 'sandbox' and not practice and id <> o and (shared or expires_at is null or expires_at > now());
  update organizations set shared = true where id = o;
  delete from org_members m using organizations g where g.id = m.org_id and g.kind = 'sandbox' and not g.practice;
  delete from user_org u using organizations g where g.id = u.org_id and g.kind = 'sandbox' and not g.practice;
  delete from renter_accounts r using organizations g where r.demo and g.id = r.org_id and g.kind = 'sandbox' and not g.practice;
  update demo_sessions s set org_id = o from organizations g where g.id = s.org_id and g.id <> o and (g.kind = 'demo' or g.kind = 'sandbox' and not g.practice);
  insert into renter_accounts (auth_user_id, org, name, email, demo, org_id)
    select s.auth_user_id, r.id, d.label, 'demo-renter@example.org', true, o
      from demo_sessions s join demo_personas d on d.key = s.persona and d.renter_org is not null join rental_orgs r on r.org_id = o and r.template_id = d.renter_org
     where s.org_id = o on conflict do nothing;
  return o;
end $$;

-- ------------------------------------------------------------------ a small server comes first
-- On Dec 24 the live server, with half a gigabyte of memory and a small share of a processor, stopped answering while it deleted
-- old copies one after another. So nothing here runs beside somebody's slow screen, on a server that is short of processor time,
-- or in the first quarter hour after a restart, when it is busy enough. What waits is asked about again a minute later,
-- and from 5 to 6 AM it is done on a slow server too.
create or replace function ops.just_started() returns boolean language sql stable set search_path = pg_catalog as $$ select pg_postmaster_start_time() > now() - interval '15 minutes' $$;
create or replace function ops.server_needs_rest() returns text language plpgsql volatile security definer set search_path = pg_catalog, ops, pg_temp as $$
declare t0 timestamptz;
begin
  if ops.just_started() then return 'the server has just started'; end if;
  if exists (select 1 from pg_stat_activity where datname = current_database() and backend_type in ('client backend', 'background worker', 'pg_cron') and state = 'active' and pid <> pg_backend_pid() and clock_timestamp() - query_start > interval '4 seconds') then return 'the server is busy'; end if;
  t0 := clock_timestamp();      -- a hundredth of a second of work, or two; the live server at its slowest takes twenty times that
  perform sum(sqrt(n)) from generate_series(1, 60000) n;
  if clock_timestamp() - t0 > interval '250 milliseconds' then return 'the server is slow'; end if;
  return null;
end $$;
-- When the last attempt to start over began. A sequence keeps its number when everything else is undone, so one that has no
-- outcome beside it is one the server stopped in the middle of.
create sequence ops.demo_began minvalue 0 start 0;

-- Deletes ended copies table by table, each piece kept, for five seconds in a minute at most. The copy itself goes last, so what
-- is left half done is found again a minute later. Nobody can open an ended copy.
create or replace function ops.clear_demo_copy(p_seconds numeric default 5, p_anyway boolean default false) returns text language plpgsql security definer set search_path = public, pg_temp as $$
declare o uuid; r record; fast boolean; rest text; t0 timestamptz := clock_timestamp();
begin
  select id into o from organizations where kind = 'sandbox' and not shared and expires_at < now() - interval '2 minutes' order by expires_at limit 1 for update skip locked;
  if o is null then return 'nothing to clear'; end if;
  if not p_anyway then rest := ops.server_needs_rest(); elsif ops.just_started() then rest := 'the server has just started'; end if;
  if rest is not null then return rest; end if;
  perform set_config('k12.purging', o::text, true), set_config('k12.org', o::text, true);
  fast := ops.row_checks(false);
  -- the slow way is a minute's work or more on a small server: only at night
  if not fast and extract(hour from now() at time zone ops.demo_tz()) not between 1 and 5 then
    perform set_config('k12.purging', '', true), set_config('k12.org', '', true);
    return 'waiting for the night';
  end if;
  if fast then
    for r in select c.oid::regclass as tbl from pg_class c join pg_attribute a on a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped
              where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' order by c.oid desc loop
      execute format('delete from %s where org_id = $1', r.tbl) using o;
      if clock_timestamp() - t0 > make_interval(secs => p_seconds) then
        perform ops.row_checks(true), set_config('k12.purging', '', true), set_config('k12.org', '', true);
        return 'clearing one';
      end if;
    end loop;
  end if;
  delete from organizations where id = o and kind = 'sandbox' and not shared;
  if fast then perform ops.row_checks(true); end if;
  perform set_config('k12.purging', '', true), set_config('k12.org', '', true);
  return 'cleared one';
end $$;

-- ------------------------------------------------------------------ the one job, every minute
-- Is there no demo yet, did somebody press the button, is it 3 AM: then start over. Otherwise delete what has ended.
create or replace function ops.tend_demo(p_now timestamptz default now()) returns text language plpgsql security definer set search_path = public, pg_temp as $$
declare tpl uuid; open_ organizations; r ops.demo_resets; why_ text; tz text; h int; o uuid; t0 timestamptz := clock_timestamp(); err text; tries int; rest text; began timestamptz;
begin
  if not pg_try_advisory_xact_lock(hashtext('ops.tend_demo')) then return 'still at it'; end if;
  select id into tpl from organizations where kind = 'demo' and status = 'Active' order by created_at limit 1;
  if tpl is null or not exists (select 1 from demo_personas) then return ops.clear_demo_copy(); end if;
  tz := ops.demo_tz();
  h := extract(hour from p_now at time zone tz);
  select * into open_ from organizations where shared;
  -- The server stopped, or was stopped, while the last one was under way. All of it was undone, so yesterday's demo stands.
  select to_timestamp(last_value) into began from ops.demo_began where last_value > 0;
  if began is not null and not exists (select 1 from ops.demo_resets where outcome <> 'Asked' and started_at >= began) then
    update ops.demo_resets set outcome = 'Failed', started_at = began, finished_at = p_now, says = 'The database stopped partway through' where outcome = 'Asked';
    if not found then insert into ops.demo_resets (why, asked_at, started_at, finished_at, outcome, says) values ('night', began, began, p_now, 'Failed', 'The database stopped partway through'); end if;
    return 'the last one was cut off';
  end if;
  select * into r from ops.demo_resets where outcome = 'Asked';
  -- after one that failed, twenty minutes' rest, and no more than five in a day
  select count(*) into tries from ops.demo_resets where outcome = 'Failed' and finished_at > p_now - interval '20 hours' and why <> 'button';
  if r.id is not null then why_ := r.why;
  elsif tries >= 5 or exists (select 1 from ops.demo_resets where outcome = 'Failed' and why <> 'button' and finished_at > p_now - interval '20 minutes') then why_ := null;
  elsif open_.id is null then why_ := 'first';
  elsif exists (select 1 from ops.demo_resets where outcome = 'Failed' and says ~ '^The database stopped' and finished_at > p_now - interval '20 hours') then why_ := null;   -- not again tonight
  elsif (h between 3 and 5 and open_.created_at < date_trunc('day', p_now at time zone tz) at time zone tz + interval '2 hours')
     or open_.created_at < p_now - interval '40 hours' then why_ := 'night'; end if;     -- a night was missed: the server was asleep
  if why_ is null then return ops.clear_demo_copy(p_anyway => h = 5); end if;

  -- A night waits for a quiet minute until 5 AM, and then for nothing but a server that has just started: one that is always slow
  -- would never start over. The owner's button doesn't wait.
  if why_ = 'night' and h between 3 and 4 then rest := ops.server_needs_rest(); elsif why_ <> 'button' and ops.just_started() then rest := 'the server has just started'; end if;
  if rest is not null then return rest; end if;

  perform setval('ops.demo_began', floor(extract(epoch from t0))::bigint);
  if r.id is null then insert into ops.demo_resets (why, asked_at) values (why_, p_now) returning * into r; end if;
  begin
    o := ops.reset_demo();
  exception when query_canceled or others then
    get stacked diagnostics err = message_text;
    update ops.demo_resets set outcome = 'Failed', started_at = t0, finished_at = p_now, says = left(err, 300) where id = r.id;
    raise warning 'The demo did not start over (%): %', why_, err;
    return 'failed: ' || err;
  end;
  update ops.demo_resets set outcome = 'Done', started_at = t0, finished_at = clock_timestamp(), org = o, rows_copied = nullif(current_setting('k12.demo_rows', true), '')::int,
      megabytes = round(pg_database_size(current_database()) / 1048576.0, 1),
      says = format('%s seconds', round(extract(epoch from clock_timestamp() - t0)::numeric, 1)) where id = r.id;
  delete from ops.demo_resets where asked_at < p_now - interval '90 days';
  return 'started over: ' || why_;
end $$;

-- After new samples were loaded, or from the button. One at a time: a second press joins the first.
create or replace function ops.ask_demo_reset(p_why text, p_by uuid default null) returns void language sql security definer set search_path = public, pg_temp as $$
  insert into ops.demo_resets (why, asked_by) values (p_why, p_by) on conflict ((true)) where outcome = 'Asked' do nothing
$$;

-- What a screen asks: which demo this is, when it starts over, and whether this sign-in may do it now
create or replace function ops.demo_state() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select case when not exists (select 1 from organizations where kind = 'demo' and status = 'Active') then jsonb_build_object('allowed', true, 'demo', false)
    else jsonb_build_object('allowed', true, 'demo', true, 'org', (select id from organizations where shared), 'opened_at', (select created_at from organizations where shared),
      'starts_over_at', (select (case when l::time < '03:00' then l::date else l::date + 1 end + time '03:00') at time zone ops.demo_tz() from (select now() at time zone ops.demo_tz() as l) x),
      'starting_over', exists (select 1 from ops.demo_resets where outcome = 'Asked'), 'may_start_over', ops.may_reset_demo())
      || case when ops.may_reset_demo() then jsonb_build_object('last', (select jsonb_build_object('why', why, 'outcome', outcome, 'finished_at', finished_at, 'says', says)
              from ops.demo_resets where outcome <> 'Asked' order by id desc limit 1)) else '{}' end end
$$;
create or replace function ops.press_demo_reset() returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not ops.may_reset_demo() then
    return jsonb_build_object('allowed', false, 'reason', 'Only the demo''s owner, signed in with their own account, can start the shared demo over. It starts over by itself every night at 3 AM Central.'); end if;
  -- a small server: a quarter of an hour between two, and six in a day
  if exists (select 1 from ops.demo_resets where outcome <> 'Asked' and started_at > now() - interval '15 minutes') then
    return jsonb_build_object('allowed', false, 'reason', 'The demo started over less than 15 minutes ago. Try again a little later.'); end if;
  if (select count(*) from ops.demo_resets where why = 'button' and outcome <> 'Asked' and started_at > now() - interval '24 hours') >= 6 then
    return jsonb_build_object('allowed', false, 'reason', 'The demo started over six times today, which is as often as this server allows. It starts over by itself at 3 AM Central.'); end if;
  perform ops.ask_demo_reset('button', auth.uid());
  return ops.demo_state();
end $$;
create or replace function demo_state() returns jsonb language sql stable security definer set search_path = public as $$ select ops.demo_state() $$;
create or replace function start_demo_over() returns jsonb language sql volatile security definer set search_path = public as $$ select ops.press_demo_reset() $$;

-- ------------------------------------------------------------------ signing in as somebody
create or replace function start_demo(p_persona text) returns jsonb
language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare d demo_personas; o uuid; rorg uuid;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) is not true then
    return jsonb_build_object('allowed', false, 'reason', 'Demo logins use a temporary demo session, not a real account.');
  end if;
  perform use_practice(false);
  select * into d from demo_personas where key = p_persona;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such demo login.'); end if;
  -- A district testing its own demo logins works in place. Everybody else works in today's demo, together.
  select g.id into o from organizations g where g.kind <> 'demo' and g.status = 'Active' and not _shared_demo(g.id)
     and g.id = coalesce((select org_id from people where id = d.person), (select org_id from rental_orgs where id = d.renter_org));
  if o is null then
    select id into o from organizations where shared and status = 'Active';
    if o is null then       -- a new server, before its first minute
      if not exists (select 1 from organizations where kind = 'demo' and status = 'Active') then return jsonb_build_object('allowed', false, 'reason', 'No such demo login.'); end if;
      -- never in a visitor's own request where the job makes it
      if exists (select 1 from pg_extension where extname = 'pg_cron') then return jsonb_build_object('allowed', false, 'reason', 'The demo is getting ready. Try again in a few minutes.'); end if;
      perform pg_advisory_xact_lock(hashtext('ops.tend_demo'));
      select id into o from organizations where shared and status = 'Active';
      if o is null then o := ops.reset_demo(); end if;
    end if;
    -- somebody new since last night, or whom another visitor's work signed out for today
    if (d.person is not null and not exists (select 1 from people where org_id = o and template_id = d.person and active and _access_state(id) is null))
       or (d.renter_org is not null and not exists (select 1 from rental_orgs where org_id = o and template_id = d.renter_org))
       or (d.guardian_email is not null and not exists (select 1 from guardians where org_id = o and lower(email) = lower(d.guardian_email)))
       or (d.student_local_id is not null and not exists (select 1 from students where org_id = o and local_id = d.student_local_id)) then
      return jsonb_build_object('allowed', false, 'reason', 'This person is away from the demo today. Choose somebody else, or come back tomorrow: the demo starts over every night.');
    end if;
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
  -- 'sandbox' and 'new_sandbox' are what an iPhone app from before 0730 reads
  return jsonb_build_object('allowed', true, 'persona', p_persona, 'label', d.label, 'sandbox', o, 'new_sandbox', false, 'shared', _shared_demo(o),
                            'starts_over_at', case when _shared_demo(o) then _demo_starts_over() end);
end $$;

-- "Start over" was a visitor throwing their own copy away. Now it is a way back to the list of people, and changes nothing for
-- anybody else. An iPhone app from before 0730 still asks for it.
create or replace function reset_sandbox() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'No demo session.'); end if;
  update organizations g set expires_at = now() from org_members m where m.org_id = g.id and m.auth_user_id = auth.uid() and g.practice and g.expires_at > now();
  delete from renter_accounts where auth_user_id = auth.uid() and demo;
  delete from demo_sessions where auth_user_id = auth.uid();
  return jsonb_build_object('allowed', true);
end $$;

do $do$ begin
  perform pg_temp.swap('whoami()', $x$'expires_at', o.expires_at, 'practice', o.practice)$x$,
    $x$'expires_at', o.expires_at, 'practice', o.practice, 'shared', o.shared, 'starts_over_at', case when o.shared then _demo_starts_over() end)$x$);
  -- The demo's public pages are today's demo, for everybody: what is sent from one starts over with the rest, and the original stays as it was
  perform pg_temp.swap('_hire_orgs(text)', $x$  if lower(p_slug) = 'demo' and auth.uid() is not null then
    return query select o.id, 'demo'::text, o.name, o.kind from organizations o join org_members m on m.org_id = o.id
      where m.auth_user_id = auth.uid() and o.kind = 'sandbox' and not coalesce(o.practice, false) and o.status = 'Active' and o.expires_at > now()
      order by o.created_at desc limit 1;$x$, $x$  if lower(p_slug) = 'demo' then
    return query select o.id, 'demo'::text, o.name, o.kind from organizations o where o.shared and o.status = 'Active';$x$);
  perform pg_temp.swap('public_bond_dashboard(text)', $x$    select id into o from organizations where status = 'Active' and (id = mine and kind = 'sandbox' or kind = 'demo') order by (kind = 'sandbox') desc, created_at limit 1;$x$,
    $x$    select id into o from organizations where status = 'Active' and (id = mine and kind = 'sandbox' or kind = 'demo' or shared) order by coalesce(id = mine and kind = 'sandbox', false) desc, shared desc, created_at limit 1;$x$);
  perform pg_temp.swap('public_bond_dashboard(text)', $x$-- a visitor's own copy of the demo, when they have opened one$x$, $x$-- a visitor's practice district, or today's demo$x$);
  perform pg_temp.swap('register_renter(text,text,text,text,text)', $x$    select id into o from organizations where slug = lower(p_district) and status = 'Active' and kind <> 'sandbox';$x$,
    $x$    select id into o from organizations where status = 'Active' and (shared and lower(p_district) = 'demo' or slug = lower(p_district) and kind <> 'sandbox') order by shared desc limit 1;$x$);
  -- Somebody signed in with their own account still tries the practice application in a temporary session
  perform pg_temp.swap('submit_application(text,text,jsonb,uuid[],text,jsonb,jsonb)', $x$  if o.kind = 'demo' then$x$, $x$  if o.kind = 'demo' or (o.kind = 'sandbox' and not _hire_anon()) then$x$);
  -- the trustee's own page opens for somebody who is trying the demo, not for every temporary session
  perform pg_temp.swap('_gov_trustee_for(text)', $x$    if o.kind <> 'sandbox' then return null; end if;$x$, $x$    if o.kind <> 'sandbox' or not exists (select 1 from demo_sessions s where s.auth_user_id = auth.uid() and s.org_id = o.id) then return null; end if;$x$);
  perform pg_temp.swap('careers_job(text,text)', $x$'needs_sandbox', o.kind = 'demo',$x$, $x$'needs_sandbox', o.kind = 'demo' or (o.kind = 'sandbox' and not anon),$x$);

  -- ---------------------------------------------------------------- the jobs leave the original alone, and no job deletes a copy in one statement
  perform pg_temp.swap('sweep_all_organizations()', $x$  for o in select id from organizations where kind = 'sandbox' and expires_at <= now() loop
    perform set_config('k12.purging', o.id::text, true), set_config('k12.org', o.id::text, true);
    delete from organizations where id = o.id;
    gone := gone + 1;
  end loop;
  perform set_config('k12.purging', '', true), set_config('k12.org', '', true);
  for o in select id, slug from organizations where status = 'Active' and not spare and (expires_at is null or expires_at > now()) loop$x$,
    $x$  for o in select id, slug from organizations where status = 'Active' and not (kind = 'demo' and exists (select 1 from organizations where shared)) and (expires_at is null or expires_at > now()) loop$x$);
  -- The class notices ran in the original and in no copy. Now they run in districts.
  perform pg_temp.swap('class_notices_run_all()', $x$and not g.spare and g.kind <> 'sandbox' loop$x$, $x$and (g.kind = 'district' or g.kind = 'demo' and not exists (select 1 from organizations where shared)) loop$x$);
  -- A practice district ends with the day too, the next night when it was started within two hours of 3 AM
  perform pg_temp.swap('start_practice(text,text[])', $x$'sandbox', true, now() + interval '7 days', p_stacks$x$, $x$'sandbox', true, _demo_starts_over(now() + interval '2 hours'), p_stacks$x$);
  perform pg_temp.swap('start_practice(text,text[])', $x$    perform set_config('k12.purging', o::text, true);
    delete from organizations where id = o and practice;$x$, $x$    delete from org_members where org_id = o and auth_user_id = uid;
    delete from user_org where org_id = o and auth_user_id = uid;
    update organizations set expires_at = least(expires_at, now()) where id = o and practice;$x$);
end $do$;

-- Temporary sign-ins nobody used for a week. Their copies are no longer theirs to keep.
create or replace function ops.purge_demo() returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare u uuid; n_user int := 0; n_skip int := 0;
begin
  for u in
    select au.id from auth.users au
     where au.is_anonymous and au.created_at < now() - interval '7 days'
       and not exists (select 1 from demo_sessions s where s.auth_user_id = au.id and s.started_at > now() - interval '7 days')
       and not exists (select 1 from org_members m join organizations g on g.id = m.org_id
                        where m.auth_user_id = au.id and (g.kind <> 'sandbox' or g.expires_at >= now()))
       and not exists (select 1 from people p join organizations g on g.id = p.org_id
                        where p.auth_user_id = au.id and g.kind not in ('sandbox', 'demo'))
  loop
    begin
      delete from org_members where auth_user_id = u;
      delete from user_org where auth_user_id = u;
      delete from auth.users where id = u;
      n_user := n_user + 1;
    exception when others then
      n_skip := n_skip + 1;
    end;
  end loop;
  insert into ops.cleanup_runs (sandboxes_removed, logins_removed, logins_skipped) values (0, n_user, n_skip);
  delete from ops.cleanup_runs where ran_at < now() - interval '1 year';
  return jsonb_build_object('logins_removed', n_user, 'skipped', n_skip);
end $$;

-- On the small server the first list after a quiet spell is slow (0563): the same read, in the demo people use
create or replace function ops.keep_demo_warm() returns text language plpgsql security definer set search_path = public, pg_temp set statement_timeout = '20s' as $$
declare o uuid; chief uuid; r jsonb;
begin
  select id into o from organizations where shared and exists (select 1 from organizations where kind = 'demo' and status = 'Active');
  if o is null then return 'no demo here'; end if;
  -- never beside the job that starts the demo over or deletes an old one
  if exists (select 1 from pg_locks where locktype = 'advisory' and database = (select oid from pg_database where datname = current_database()) and granted and mode = 'ExclusiveLock' and pid <> pg_backend_pid() and objsubid = 1
              and (classid::bigint << 32 | objid::bigint) = hashtext('ops.tend_demo')::bigint) then return 'the demo is being tended'; end if;
  select p.id into chief from demo_personas d join people p on p.org_id = o and p.template_id = d.person where d.key = 'bo_finance_chief';
  if chief is null then return 'no Finance chief here'; end if;
  perform set_config('transaction_read_only', 'on', true), set_config('k12.org', o::text, true);
  perform _fact_put('person', chief::text);
  perform whoami(), my_links();
  r := my_work();
  perform set_config('k12.org', '', true);
  return case when (r ->> 'allowed')::boolean then 'read ' || (r ->> 'count') || ' to-dos' else 'the list was refused' end;
end $$;

-- ------------------------------------------------------------------ the samples are loaded whole
-- The dates ran weeks ahead because new sample files were loaded beside ones from weeks before, and one number of weeks was added
-- to all of them. The original is now made again from nothing each time samples change, so every date in it counts from the same
-- day. scripts/load-demo.sh --from-empty does it in one transaction: this empties the original (all but the starting setup that
-- the migrations made) and every copy, the files load as they do on a new server, and reset_demo makes today's demo from them.
-- Until that ends visitors read the demo they had. If a file fails, nothing has changed.
create or replace function ops.empty_demo() returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare tpl uuid; r record; n int; total int := 0;
  -- the starting setup that the migrations made, which no seed file makes again
  keep text[] := array['settings', 'authority_rules', 'role_capabilities', 'notification_templates', 'org_stacks', 'roles', 'leave_types', 'cost_codes',
                       'posting_rules', 'earning_codes', 'inspection_templates', 'rental_equipment', 'org_mfa'];
begin
  if exists (select 1 from organizations where kind = 'district') then raise exception 'A real district is on this server: its samples are not loaded again.'; end if;
  select id into tpl from organizations where kind = 'demo' and status = 'Active' order by created_at limit 1;
  if tpl is null then return 0; end if;
  -- a copy being made now ends first, and none is made until this transaction ends
  perform pg_advisory_xact_lock(hashtext('ops.demo_original'));
  update organizations set seeded_at = null where id = tpl;
  perform set_config('k12.purging', tpl::text, true), set_config('k12.org', tpl::text, true);
  if not ops.row_checks(false) then raise exception 'This server''s role cannot empty the original. Build it again instead.'; end if;
  -- who is working as whom is kept, for reset_demo to put back in the new demo: the first file clears it with the demo logins
  create temp table if not exists _demo_visitors on commit drop as
    select s.auth_user_id, s.persona, s.started_at from demo_sessions s join organizations g on g.id = s.org_id and (g.kind = 'demo' or g.kind = 'sandbox' and not g.practice);
  delete from demo_sessions s using _demo_visitors v where v.auth_user_id = s.auth_user_id;
  delete from demo_personas;
  for r in select c.oid::regclass as tbl from pg_class c join pg_attribute a on a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped
            where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and c.relname <> 'demo_sessions' loop
    execute format('delete from %s where org_id in (select id from organizations where kind = ''sandbox'')', r.tbl);
  end loop;
  update organizations set expires_at = now() where kind = 'sandbox' and not shared and (expires_at is null or expires_at > now());
  for r in select c.oid::regclass as tbl from pg_class c join pg_attribute a on a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped
            where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and c.relname <> all (keep || 'demo_sessions'::text) loop
    execute format('delete from %s where org_id = $1', r.tbl) using tpl;
    get diagnostics n = row_count; total := total + n;
  end loop;
  -- a rule for one person came with that person, and so did the stacks the seed files turn on
  delete from authority_rules where org_id = tpl and person_id is not null;
  delete from org_stacks where org_id = tpl and stack_id in ('communications', 'energy', 'public_information', 'elevate', 'planning', 'federal_programs');
  for r in select f.conrelid::regclass as tbl, a.attname as col from pg_constraint f join pg_attribute a on a.attrelid = f.conrelid and a.attnum = any (f.conkey) and not a.attnotnull
            where f.contype = 'f' and f.conrelid::regclass::text = any (keep) and f.confrelid::regclass::text <> all (keep || '{organizations}'::text[]) and a.attname <> 'org_id' loop
    execute format('update %s set %I = null where org_id = $1 and %I is not null', r.tbl, r.col, r.col) using tpl;
  end loop;
  perform ops.row_checks(true);
  perform set_config('k12.purging', '', true), set_config('k12.org', '', true);
  return total;
end $$;

-- ------------------------------------------------------------------ what is no longer needed
do $$ begin
  if to_regclass('cron.job') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname in ('demo-copy-ready', 'demo-clear-old', 'demo-tend');
    -- Its own limit: the server's two minutes is for people waiting at a screen, and nobody waits for this
    perform cron.schedule('demo-tend', '* * * * *', 'set statement_timeout = ''10min''; select ops.tend_demo()');
  end if;
end $$;
drop function ops.keep_demo_ready(), ops.take_demo_copy(uuid, demo_personas, uuid), ops.demo_loading(boolean), ops.retire_demo_copy(uuid, uuid), ops.demo_in_use();
drop function if exists ops.clear_demo_copy();
update organizations set spare = false where spare;
alter table organizations drop column spare, drop column claimed_at, drop column copies_paused_until;

revoke all on sequence ops.demo_began from public, anon, authenticated;
grant usage on schema ops to k12_app;
revoke all on all functions in schema ops from public, anon, authenticated, k12_app;
grant execute on function ops.demo_state(), ops.press_demo_reset() to k12_app;
revoke all on function _shared_demo(uuid), _demo_starts_over(timestamptz) from public, anon, authenticated;
grant execute on function _shared_demo(uuid), _demo_starts_over(timestamptz) to k12_app, authenticated, service_role;

select _hand_functions_to_app();
