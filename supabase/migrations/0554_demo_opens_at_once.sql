-- 0554: a first visit to the demo opens at once (2026-12-23).
--
-- The first role a visitor picks makes them a private copy of the demo district. That copy has grown to 823 tables. On
-- the live demo it took 38 seconds after the reload of Dec 23, and two visitors at the same moment both ran out of time.
-- Three changes:
--   the copy itself does less work for the same rows
--   the database keeps five copies ready, made while nobody waits, and start_demo hands one over
--   when none is left, copies are made one at a time, and whoever waited takes a ready one if there is one by then
-- What a visitor gets is the same: their own sandbox, nobody else in it, the same rows, the same dates.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0554: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ the order tables are copied in
-- For each table in turn this looked again at every table not yet placed: with 823 tables that was half the time a
-- copy takes. Now each table keeps a count of the parents still to come. Same rule, same order.
create or replace function _clone_order(p_skip text[]) returns table(tbl regclass, relname text, pos integer)
language plpgsql stable security definer set search_path = public as $$
declare ids oid[]; names text[]; n int; waits int[]; kids int[]; first_kid int[]; kid_count int[]; pick int; placed int := 0; c int; i int; low int := 1;
begin
  select array_agg(x.oid order by x.oid), array_agg(x.relname::text order by x.oid) into ids, names
    from pg_class x join pg_namespace s on s.oid = x.relnamespace
   where s.nspname = 'public' and x.relkind = 'r' and x.relname <> all (p_skip)
     and exists (select 1 from pg_attribute a where a.attrelid = x.oid and a.attname = 'org_id' and not a.attisdropped);
  n := coalesce(cardinality(ids), 0);
  if n = 0 then return; end if;
  -- how many different parents each table waits for, and each table's children in one list
  with t as (select o, p::int from unnest(ids) with ordinality u(o, p)),
       e as materialized (select distinct ch.p child, pa.p parent from pg_constraint f join t ch on ch.o = f.conrelid join t pa on pa.o = f.confrelid
                           where f.contype = 'f' and f.confrelid <> f.conrelid),
       k as (select t.p, (select count(*) from e where e.child = t.p)::int w, (select count(*) from e where e.parent = t.p)::int c from t),
       s as (select k.*, (1 + coalesce(sum(k.c) over (order by k.p rows between unbounded preceding and 1 preceding), 0))::int f from k)
  select (select array_agg(w order by p) from s), (select array_agg(f order by p) from s), (select array_agg(k.c order by k.p) from k),
         (select array_agg(child order by parent, child) from e)
    into waits, first_kid, kid_count, kids;
  while placed < n loop
    -- the first table whose parents (other copied tables) are all placed: waits is -1 once a table is placed
    pick := array_position(waits, 0);
    -- a cycle: place the oldest table left and rely on its deferrable keys
    if pick is null then
      while waits[low] < 0 loop low := low + 1; end loop;
      pick := low;
    end if;
    waits[pick] := -1; placed := placed + 1;
    for i in first_kid[pick] .. first_kid[pick] + kid_count[pick] - 1 loop
      c := kids[i];
      if waits[c] > 0 then waits[c] := waits[c] - 1; end if;
    end loop;
    tbl := ids[pick]::regclass; relname := names[pick]; pos := placed;
    return next;
  end loop;
end $$;

-- The copy itself: an empty table is passed over (nearly one in four), and what a table's keys are is asked once for the
-- table and not once for every column. The rows copied are the same.
do $do$ declare f regprocedure := '_clone_org(uuid,uuid,interval)'; begin
  perform pg_temp.swap(f, $x$  pkcol text; pkdef text;$x$, $x$  has boolean; mapped text; refs jsonb;
  pkcol text; pkdef text;$x$);
  perform pg_temp.swap(f, $x$    cols := ''; sel := '';
$x$, $x$    execute format('select exists (select 1 from %s where org_id = $1)', t.tbl) into has using p_from;
    continue when not has;
    cols := ''; sel := '';
    -- the table's own key, when this table was renumbered
    select x.attname into mapped from pg_constraint c join pg_attribute x on x.attrelid = c.conrelid and x.attnum = c.conkey[1]
     where c.conrelid = t.tbl and c.contype = 'p' and array_length(c.conkey, 1) = 1 and exists (select 1 from _clone_map m where m.tbl = t.tbl);
    -- each column that alone (org_id aside) points at a table whose ids were renumbered
    select coalesce(jsonb_object_agg(q.col, q.ref), '{}') into refs from (
      select distinct on (u.cols[1]) u.cols[1] as col, c.confrelid::regclass::text as ref
        from pg_constraint c cross join lateral (select array_agg(x.attname::text) as cols from unnest(c.conkey) y(num)
               join pg_attribute x on x.attrelid = c.conrelid and x.attnum = y.num where x.attname <> 'org_id') u
       where c.conrelid = t.tbl and c.contype = 'f' and cardinality(u.cols) = 1 and exists (select 1 from _clone_map m where m.tbl = c.confrelid)
       order by u.cols[1], c.conname) q;
$x$);
  perform pg_temp.swap(f, $x$      elsif exists (select 1 from _clone_map m where m.tbl = t.tbl limit 1)
            and exists (select 1 from pg_constraint c where c.conrelid = t.tbl and c.contype = 'p' and array_length(c.conkey, 1) = 1
                          and c.conkey[1] = (select attnum from pg_attribute where attrelid = t.tbl and attname = a.attname)) then$x$, $x$      elsif a.attname = mapped then$x$);
  perform pg_temp.swap(f, $x$        ref := null;
        select c.confrelid::regclass into ref from pg_constraint c
         where c.conrelid = t.tbl and c.contype = 'f'
           and (select array_agg(x.attname::text) from unnest(c.conkey) u(n) join pg_attribute x on x.attrelid = c.conrelid and x.attnum = u.n
                 where x.attname <> 'org_id') = array[a.attname::text]
           and exists (select 1 from _clone_map m where m.tbl = c.confrelid)
         limit 1;$x$, $x$        ref := (refs ->> a.attname)::regclass;$x$);
end $do$;

-- ------------------------------------------------------------------ a copy of the demo made ahead of time
-- The first role a visitor picks makes their private copy of the demo district: every row, with new ids. That is seconds
-- of work with the visitor watching. Now the database keeps five copies ready, made while nobody waits, and start_demo hands
-- one over. A ready copy belongs to nobody: it has no member, so nobody can read it until it is given to one visitor.
-- Only a server with a demo district makes one. A district's own server has none, so nothing here runs there.
alter table organizations add column if not exists spare boolean not null default false,
                          add column if not exists claimed_at timestamptz,
                          add column if not exists copies_paused_until timestamptz;
alter table organizations drop constraint if exists organizations_spare_is_a_sandbox;
alter table organizations add constraint organizations_spare_is_a_sandbox
  check (not spare or (kind = 'sandbox' and not practice and expires_at is not null and created_by is null));
comment on column organizations.spare is 'A demo copy made ahead of time, waiting for a visitor. It has no member until start_demo gives it to one (0554).';
comment on column organizations.claimed_at is 'When a copy made ahead of time was given to its visitor (0554).';
comment on column organizations.copies_paused_until is 'On the demo district: no copy is made ahead of time until then, while the demo data is loading (0554).';

-- How far a copy made today moves its dates: whole weeks since the demo district was seeded, so a Monday stays a Monday
create or replace function ops.demo_shift(p_tpl uuid, p_on date default current_date) returns interval
language sql stable set search_path = public, pg_temp as $$
  select make_interval(days => (floor((p_on - coalesce(seeded_at, created_at)::date) / 7.0) * 7)::int) from organizations where id = p_tpl
$$;

create or replace function ops.copy_demo(p_tpl uuid, p_for uuid) returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare o uuid;
begin
  insert into organizations (name, slug, kind, created_by, expires_at, terms_accepted_at, public_slug_dashboard, seeded_at, spare)
    select g.name, 'sandbox-' || substr(md5(gen_random_uuid()::text), 1, 12), 'sandbox', p_for,
           now() + case when p_for is null then interval '1 day' else interval '7 days' end, now(), true, now(), p_for is null
      from organizations g where g.id = p_tpl
    returning id into o;
  if p_for is not null then insert into org_members (org_id, auth_user_id, role) values (o, p_for, 'owner'); end if;
  insert into org_stacks (org_id, stack_id) select o, stack_id from org_stacks where org_id = p_tpl;
  perform _clone_org(p_tpl, o, ops.demo_shift(p_tpl));
  return o;
end $$;

-- One of the copies made ahead of time, if there is one with this login that is as fresh as a copy made now. Two visitors
-- never get the same one: the second passes over a row the first has locked.
create or replace function ops.take_demo_copy(p_tpl uuid, p_login demo_personas, p_for uuid) returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare o uuid;
begin
  update organizations set spare = false, created_by = p_for, created_at = now(), claimed_at = now(), terms_accepted_at = now(),
                           expires_at = now() + interval '7 days'
   where id = (select g.id from organizations g
                where g.spare and g.status = 'Active' and g.expires_at > now()
                  and g.name = (select name from organizations where id = p_tpl)
                  and ops.demo_shift(p_tpl, g.seeded_at::date) = ops.demo_shift(p_tpl)
                  and (p_login.person is null or exists (select 1 from people p where p.org_id = g.id and p.template_id = p_login.person))
                  and (p_login.renter_org is null or exists (select 1 from rental_orgs r where r.org_id = g.id and r.template_id = p_login.renter_org))
                  and (p_login.guardian_email is null or exists (select 1 from guardians x where x.org_id = g.id and lower(x.email) = lower(p_login.guardian_email)))
                  and (p_login.student_local_id is null or exists (select 1 from students s where s.org_id = g.id and s.local_id = p_login.student_local_id))
                order by g.created_at limit 1 for update skip locked)
   returning id into o;
  if o is not null then insert into org_members (org_id, auth_user_id, role) values (o, p_for, 'owner'); end if;
  return o;
end $$;

-- Every minute: are five ready? One is made at a time. While any is left, it waits two minutes after the last one was
-- taken, so it doesn't compete with the first screens of the visitor who took it. A copy nobody took in a day goes with
-- the expired ones, in the hourly sweep.
create or replace function ops.keep_demo_ready() returns text
language plpgsql security definer set search_path = public, pg_temp set statement_timeout = '120s' as $$
declare tpl organizations; n int;
begin
  if not pg_try_advisory_xact_lock(hashtext('ops.copy_demo')) then return 'a copy is being made'; end if;
  select * into tpl from organizations where kind = 'demo' and status = 'Active' order by created_at limit 1;
  if tpl.id is null then return 'no demo here'; end if;
  if tpl.copies_paused_until > now() then return 'the demo data is loading'; end if;
  -- Dates move by whole weeks, so a copy made before this week's move would be a week behind a new one
  update organizations set expires_at = now() where spare and expires_at > now() and ops.demo_shift(tpl.id, seeded_at::date) <> ops.demo_shift(tpl.id);
  select count(*) into n from organizations where spare and status = 'Active' and expires_at > now();
  if n >= 5 then return 'ready'; end if;
  if n > 0 and exists (select 1 from organizations where claimed_at > now() - interval '2 minutes') then return 'one was just taken'; end if;
  -- The free database plan stops taking writes at 500 MB. Visitors' own copies come first.
  if pg_database_size(current_database()) > 420 * 1024 * 1024::bigint then return 'the database is nearly full'; end if;
  perform ops.copy_demo(tpl.id, null);
  return 'made one';
end $$;

-- scripts/load-demo.sh says when it starts and ends: a copy made ahead of time must not be of half the data, or of the old
create or replace function ops.demo_loading(p_loading boolean) returns void
language sql security definer set search_path = public, pg_temp as $$
  update organizations set expires_at = now() where spare and expires_at > now();
  update organizations set copies_paused_until = case when p_loading then now() + interval '30 minutes' end where kind = 'demo';
$$;
revoke all on function ops.demo_shift(uuid, date), ops.copy_demo(uuid, uuid), ops.take_demo_copy(uuid, demo_personas, uuid), ops.keep_demo_ready(), ops.demo_loading(boolean) from public, anon, authenticated;

do $do$ declare f regprocedure := 'start_demo(text)'; begin
  perform pg_temp.swap(f, $x$    insert into organizations (name, slug, kind, created_by, expires_at, terms_accepted_at, public_slug_dashboard, seeded_at)
      values (tpl.name, 'sandbox-' || substr(md5(gen_random_uuid()::text), 1, 12), 'sandbox', auth.uid(),
              now() + interval '7 days', now(), true, now())
      returning id into o;
    insert into org_members (org_id, auth_user_id, role) values (o, auth.uid(), 'owner');
    insert into org_stacks (org_id, stack_id) select o, stack_id from org_stacks where org_id = tpl.id;
    shift := make_interval(days => (floor((current_date - coalesce(tpl.seeded_at, tpl.created_at)::date) / 7.0) * 7)::int);
    perform _clone_org(tpl.id, o, shift);
$x$, $x$    o := ops.take_demo_copy(tpl.id, d, auth.uid());
    if o is null then
      -- One copy at a time: several at once each take several times as long, and all of them can run out of time
      perform pg_advisory_xact_lock(hashtext('ops.copy_demo'));
      o := ops.take_demo_copy(tpl.id, d, auth.uid());
      if o is null then o := ops.copy_demo(tpl.id, auth.uid()); end if;
    end if;
$x$);
  perform pg_temp.swap(f, $x$ made boolean := false; shift interval;$x$, $x$ made boolean := false;$x$);
end $do$;

-- The hourly sweep leaves a waiting copy alone, so it stays as the demo district was, like a copy made on the spot
do $do$ begin
  perform pg_temp.swap('sweep_all_organizations()', $x$where status = 'Active' and (expires_at is null or expires_at > now()) loop$x$,
                       $x$where status = 'Active' and not spare and (expires_at is null or expires_at > now()) loop$x$);
end $do$;

do $$ begin
  if to_regclass('cron.job') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'demo-copy-ready';
    perform cron.schedule('demo-copy-ready', '* * * * *', 'select ops.keep_demo_ready()');
  end if;
end $$;

select _hand_functions_to_app();
