-- 0563: the to-do list asks for its facts faster (2026-12-23).
--
-- 0353 remembers, for one request, who is signed in, in which district and what they may do. A to-do list reads those
-- answers about 2,000 times, so what one reading costs is most of what is left. Nothing here changes an answer, or what
-- an answer rests on.

-- ------------------------------------------------------------------ what is remembered for one request, read in one step
-- Asked about 2,000 times for one list. The setting's name and what the answer is tied to were two more functions, and
-- both were worked out even when there was nothing to find. What an answer is tied to is exactly 0353's.
create or replace function _fact_get(p_key text) returns text
language plpgsql stable set search_path = public as $$
declare k text; v text := current_setting('k12.fact_' || case when position('/' in p_key) = 0 then p_key else (hashtext(p_key) & 127)::text end, true);
begin
  if v is null or v = '' then return null; end if;
  -- While a demo copy is being thrown away, who and where change row by row inside one statement
  if coalesce(current_setting('k12.purging', true), '') <> '' then return null; end if;
  k := concat_ws('/', statement_timestamp(), current_setting('k12.who_v', true), current_setting('k12.org', true),
                 current_setting('transaction_read_only', true), current_setting('k12.reading', true),
                 current_setting('request.jwt.claims', true), current_setting('request.jwt.claim.sub', true)) || '|' || p_key || '|';
  if left(v, length(k)) <> k then return null; end if;
  return substr(v, length(k) + 1);
end $$;

-- ------------------------------------------------------------------ whether a person's access has ended or is paused
-- 0350's rule, moved unchanged to _access_state_now. Every approver check asks it, 40 times and more for one list, and
-- each time it gathered all of the person's records again. The tables it reads are all watched (0353).
do $$ declare src text := (select prosrc from pg_proc where oid = '_access_state(uuid)'::regprocedure); begin
  if src like '%_fact_get%' then return; end if;
  execute format('create or replace function _access_state_now(p_person uuid) returns text language sql stable security definer set search_path = public as %L', src);
end $$;
create or replace function _access_state(p_person uuid) returns text
language plpgsql stable security definer set search_path = public as $$
declare k text := 'access/' || coalesce(p_person::text, ''); v text := _fact_get(k); r text;
begin
  if v is not null then return nullif(v, '~'); end if;
  r := _access_state_now(p_person);
  perform _fact_put(k, r);
  return r;
end $$;
revoke all on function _access_state_now(uuid), _access_state(uuid), _fact_get(text) from public, anon, authenticated;

-- ------------------------------------------------------------------ throwing a demo copy away
-- Each deleted row asks whether its district still exists, and the wall asked who the visitor is each time. While a copy
-- is being deleted the district is known: it is that copy.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0563: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
do $do$ begin
  perform pg_temp.swap('sweep_all_organizations()', $x$perform set_config('k12.purging', o.id::text, true);$x$, $x$perform set_config('k12.purging', o.id::text, true), set_config('k12.org', o.id::text, true);$x$);
  perform pg_temp.swap('sweep_all_organizations()', $x$perform set_config('k12.purging', '', true);$x$, $x$perform set_config('k12.purging', '', true), set_config('k12.org', '', true);$x$);
end $do$;

-- Start over deleted the visitor's copy while they watched: 23 to 31 seconds on the live demo. Now it cuts every tie
-- between the visitor and the copy, so nobody can open it again, and marks it expired. The job below deletes it, whole,
-- a few minutes later.
create or replace function ops.retire_demo_copy(p_org uuid, p_uid uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare t record;
begin
  if not exists (select 1 from organizations where id = p_org and kind = 'sandbox') then raise exception 'Only a demo copy can be thrown away.'; end if;
  perform set_config('k12.purging', p_org::text, true), set_config('k12.org', p_org::text, true);
  -- every column that ties a row of a district to a sign-in, read from the catalog so that a new table is not forgotten
  for t in select c.oid::regclass as tbl, a.attname as col, a.attnotnull as needed
             from pg_class c join pg_attribute a on a.attrelid = c.oid and not a.attisdropped
            where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and a.atttypid = 'uuid'::regtype
              and (a.attname in ('auth_user_id', 'candidate')
                   or exists (select 1 from pg_constraint f where f.conrelid = c.oid and f.contype = 'f' and f.confrelid = 'auth.users'::regclass and f.conkey = array[a.attnum]))
              and exists (select 1 from pg_attribute o where o.attrelid = c.oid and o.attname = 'org_id' and not o.attisdropped)
            order by 1, 2 loop
    execute format(case when t.needed then 'delete from %1$s where org_id = $1 and %2$I = $2' else 'update %1$s set %2$I = null where org_id = $1 and %2$I = $2' end, t.tbl, t.col)
      using p_org, p_uid;
  end loop;
  update organizations set expires_at = now() where id = p_org;
  perform set_config('k12.purging', '', true), set_config('k12.org', '', true);
end $$;

create or replace function reset_sandbox() returns jsonb
language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare o uuid;
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'No demo session.'); end if;
  for o in select g.id from organizations g join org_members m on m.org_id = g.id
            where m.auth_user_id = auth.uid() and g.kind = 'sandbox' loop
    perform ops.retire_demo_copy(o, auth.uid());
  end loop;
  delete from renter_accounts where auth_user_id = auth.uid() and demo;
  delete from demo_sessions where auth_user_id = auth.uid();
  return jsonb_build_object('allowed', true);
end $$;

-- Making or deleting a copy is 20 to 45 seconds of work on the live demo, and on the small free database everybody else
-- waits meanwhile: somebody who opened the demo then waited 11 seconds for the list of people (2026-12-23). So both wait
-- for a quiet moment. The website and the app ask through PostgREST, which signs in as authenticator and closes a
-- connection half a minute after its last request. The jobs themselves run as the owner and don't count.
create or replace function ops.demo_in_use() returns boolean
language sql volatile security definer set search_path = pg_catalog, pg_temp as $$
  select exists (select 1 from pg_stat_activity
                  where usename = 'authenticator' and (state = 'active' or state_change > clock_timestamp() - interval '30 seconds'))
$$;
do $do$ begin
  -- With one left or none, waiting would cost the next visitor more than it saves
  perform pg_temp.swap('ops.keep_demo_ready()', $x$claimed_at > now() - interval '2 minutes') then return 'one was just taken'; end if;$x$,
    $x$claimed_at > now() - case when n > 1 then interval '10 minutes' else interval '2 minutes' end) then return 'one was just taken'; end if;
  if n > 1 and ops.demo_in_use() then return 'the demo is in use'; end if;$x$);
end $do$;

-- Every minute: one demo copy whose time is up is deleted, two minutes after it ended, so it doesn't compete with the
-- first screens of a visitor who just started over. While the demo is in use it waits longer, up to half an hour. The
-- hourly sweep still takes whatever is left.
create or replace function ops.clear_demo_copy() returns text
language plpgsql security definer set search_path = public, pg_temp set statement_timeout = '120s' as $$
declare o uuid; busy boolean;
begin
  if not pg_try_advisory_xact_lock(hashtext('ops.clear_demo_copy')) then return 'another one is running'; end if;
  -- A visitor waiting for a copy to be made comes first
  if not pg_try_advisory_lock(hashtext('ops.copy_demo')) then return 'a copy is being made'; end if;
  perform pg_advisory_unlock(hashtext('ops.copy_demo'));
  busy := ops.demo_in_use();
  select id into o from organizations where kind = 'sandbox' and expires_at < now() - case when busy then interval '30 minutes' else interval '2 minutes' end order by expires_at limit 1 for update skip locked;
  if o is null then return 'nothing to clear'; end if;
  perform set_config('k12.purging', o::text, true), set_config('k12.org', o::text, true);
  delete from organizations where id = o and kind = 'sandbox';
  perform set_config('k12.purging', '', true), set_config('k12.org', '', true);
  return 'cleared one';
end $$;
revoke all on function ops.retire_demo_copy(uuid, uuid), ops.clear_demo_copy(), ops.demo_in_use() from public, anon, authenticated;

-- ------------------------------------------------------------------ the demo stays awake
-- On the small free database a to-do list took 2.5 seconds after a few quiet minutes and 0.3 the next time, with the
-- same work and nothing read from disk: what the list needs had been moved out of memory. Another visitor's list, right
-- after, took 0.4. So on a server with a demo district, one list is read every minute: the demo district's own, as its
-- made-up Finance chief. There is no account or session behind it, and it can only read.
create or replace function ops.keep_demo_warm() returns text
language plpgsql security definer set search_path = public, pg_temp set statement_timeout = '20s' as $$
declare tpl organizations; chief uuid; r jsonb;
begin
  select * into tpl from organizations where kind = 'demo' and status = 'Active' order by created_at limit 1;
  if tpl.id is null then return 'no demo here'; end if;
  if tpl.copies_paused_until > now() then return 'the demo data is loading'; end if;
  select person into chief from demo_personas where key = 'bo_finance_chief';
  if chief is null then return 'no Finance chief here'; end if;
  perform set_config('transaction_read_only', 'on', true), set_config('k12.org', tpl.id::text, true);
  -- who is asking, for this one statement only (0353). Only the server can write that.
  perform _fact_put('person', chief::text);
  perform whoami(), my_links();
  r := my_work();
  perform set_config('k12.org', '', true);
  return case when (r ->> 'allowed')::boolean then 'read ' || (r ->> 'count') || ' to-dos' else 'the list was refused' end;
end $$;
revoke all on function ops.keep_demo_warm() from public, anon, authenticated;
do $$ begin
  if to_regclass('cron.job') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname in ('demo-keep-warm', 'demo-clear-old');
    perform cron.schedule('demo-clear-old', '* * * * *', 'select ops.clear_demo_copy()');
    perform cron.schedule('demo-keep-warm', '* * * * *', 'select ops.keep_demo_warm()');
  end if;
end $$;

select _hand_functions_to_app();
