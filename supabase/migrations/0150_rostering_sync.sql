-- 0150 Wave 1, Phase E: rostering and sync (docs/work-orders/2026-12-03-money-and-people-loop.md, ID-03 to ID-06).
-- Design note: docs/design/rostering-sync.md.
--
-- ID-03 Sign in with ClassLink and Clever. Supabase Auth supports any OpenID Connect provider as a custom provider whose
--   identifier starts with "custom:" (https://supabase.com/docs/guides/auth/custom-oauth-providers, read 2026-12-03),
--   so no sign-in function of our own is needed and the owner gate in the work order does not arise. A session from
--   one carries app_metadata.provider = 'custom:classlink' or 'custom:clever'; the district's rules name them
--   'classlink' and 'clever'. Person matching is ID-01's: a staff account links only to a confirmed email.
-- ID-04 Rosters over the network. The Edge Function oneroster-pull reads OneRoster 1.2 over REST with an OAuth 2.0
--   client-credentials token and stages what it read here; the preview is oneroster_import's own dry run; a person
--   applies it. Credentials are encrypted in connection_tokens and never leave the server.
-- ID-05 Sync engine. A domain's source is the district's org_integrations row (mode 'read' = kept in another system).
--   Each stack registers one sync_import provider per domain it owns (0144). preview_sync, apply_sync, undo_sync_run.
--   A sync never deletes: a record missing from a full feed is marked ended. A record changed here since the last
--   sync is a conflict: it stops, the rest go through. While a connector is the source, the domain's own screens are
--   read-only on the server ("Kept in <system>. Last synced <time>.").
--   The first domain built on it is vendors (procurement). Layouts for a named vendor's export are built only from a
--   real sample in MG/; until then a feed is K12 Stack's own CSV (columns key, name), loaded on Core › Connections.
-- ID-06 Schedules. org_integrations.schedule already exists. A staged run from a scheduled pull applies on its own only
--   when the domain is set to apply without review and it would end no more than end_limit_percent (default 5) of the
--   domain's records; otherwise it waits and the connection's owner is notified. The Ed-Fi client is a connector
--   method in the Edge Function. SFTP is not built (backlog).

-- ------------------------------------------------------------------ ID-03
do $$ declare d text; begin
  d := pg_get_functiondef('_sign_in_claims'::regproc);
  d := replace(d, $x$'provider', coalesce(auth.jwt() #>> '{app_metadata,provider}', ''),$x$,
                  $x$'provider', regexp_replace(coalesce(auth.jwt() #>> '{app_metadata,provider}', ''), '^custom:', ''),$x$);
  if position('^custom:' in d) = 0 then raise exception '_sign_in_claims did not take the custom: prefix'; end if;
  execute d;
end $$;

-- ------------------------------------------------------------------ connectors and per-domain settings
insert into integration_connectors (id, name, vendor, kind, domains, methods, note, sort) values
  ('classlink', 'ClassLink Roster Server', 'ClassLink', 'Rostering', '{rosters}', '{oneroster_api,sign_in}',
   'OneRoster 1.2 over REST and OpenID Connect sign-in. The district supplies the Roster Server address and credentials.', 17),
  ('clever', 'Clever', 'Clever', 'Rostering', '{rosters}', '{oneroster_api,sign_in}',
   'OpenID Connect sign-in (issuer https://clever.com, https://dev.clever.com/docs/oidc-implementation, read 2026-12-03); Clever configures the application for OIDC. Rosters over OneRoster where the district''s Clever account offers it.', 18)
on conflict (id) do update set name = excluded.name, vendor = excluded.vendor, kind = excluded.kind, domains = excluded.domains,
  methods = excluded.methods, note = excluded.note;
update integration_connectors set methods = array_append(methods, 'ed_fi_api') where id = 'ed_fi' and not ('ed_fi_api' = any (methods));
update integration_connectors set domains = array_append(domains, 'vendors') where id in ('csv') and not ('vendors' = any (domains));

alter table org_integrations add column if not exists auto_apply boolean not null default false;
alter table org_integrations add column if not exists end_limit_percent numeric(5,2) not null default 5 check (end_limit_percent between 0 and 100);
alter table org_integrations add column if not exists owner uuid references people(id);

-- Global: which domains the engine can sync, which record kind each guards and which provider imports it. Code, not data.
create table sync_domains (
  domain      text primary key,
  record_kind text,                 -- the records kind whose screens go read-only while a connector is the source
  module      text not null,
  provider    text not null,        -- core_providers key, kind sync_import
  label       text not null
);
alter table sync_domains enable row level security;
create policy sync_domains_read on sync_domains for select to authenticated using (true);
grant select on sync_domains to authenticated, k12_app;

create table sync_staged (
  run       uuid primary key references sync_runs(id) on delete cascade,
  domain    text not null,
  connector text not null,
  full_feed boolean not null default true,
  scheduled boolean not null default false,
  payload   jsonb not null,
  preview   jsonb,
  staged_by uuid references people(id),
  staged_at timestamptz not null default now()
);
create table sync_changes (
  run     uuid not null references sync_runs(id),
  record  uuid not null references records(id),
  action  text not null check (action in ('add', 'change', 'end')),
  before  jsonb,
  after   jsonb
);
create table sync_conflicts (
  id          uuid primary key default gen_random_uuid(),
  run         uuid not null references sync_runs(id),
  domain      text not null,
  record_key  text not null,
  reason      text not null,
  theirs      jsonb,
  resolved_by uuid references people(id),
  resolved_at timestamptz
);
create table sync_mappings (
  domain      text not null,
  connector   text not null,
  local_field text not null,
  remote_field text not null
);
select _org_table(t) from unnest(array['sync_staged', 'sync_changes', 'sync_conflicts', 'sync_mappings']::regclass[]) t;
alter table sync_mappings add primary key (org_id, domain, connector, local_field);
create index on sync_changes (run);
select _legal_hold_guard_on('sync_changes');
create policy sync_conflicts_read on sync_conflicts for select to authenticated using ((select current_level()) between 1 and 6);
create policy sync_mappings_read on sync_mappings for select to authenticated using ((select current_level()) between 1 and 6);
-- sync_staged and sync_changes hold record values: server functions only.

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.sync_problem', 'core', 'A sync needs a person', true, '{inapp,email}', 'Sync: {domain} needs review', '{reason}', '#/core/integrations')
on conflict (topic) do nothing;

insert into authority_rules (action, level_min, note, org_id)
select x.a, 6, x.n, o.id from organizations o, (values
  ('system.sync.configure', 'Core: set a domain''s source, schedule, review rule and mappings'),
  ('system.sync.run', 'Core: preview, apply and undo a sync run')) x(a, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

-- ------------------------------------------------------------------ read-only while kept elsewhere
create or replace function _sync_kept_in(p_domain text) returns text language sql stable security definer set search_path = public as $$
  select format('Kept in %s. Last synced %s.', coalesce(c.name, i.connector),
                coalesce(to_char(i.last_run at time zone coalesce(_setting('district_timezone') #>> '{}', 'America/Chicago'), 'FMMon FMDD, YYYY FMHH12:MI AM'), 'never'))
    from org_integrations i left join integration_connectors c on c.id = i.connector
   where i.domain = p_domain and i.mode = 'read' and i.connector is not null and i.connector <> 'k12'
$$;

do $$ declare d text; begin
  d := pg_get_functiondef('save_record'::regproc);
  if position('_sync_kept_in' in d) = 0 then
    d := replace(d, $x$  select * into existing from records where kind = p_kind and key = p_key;$x$,
      $x$  if _sync_kept_in((select domain from sync_domains where record_kind = p_kind limit 1)) is not null then
    perform write_audit(action, 'Denied', format('%s %s: %s', p_kind, p_key, _sync_kept_in((select domain from sync_domains where record_kind = p_kind limit 1))));
    return jsonb_build_object('allowed', false, 'reason', _sync_kept_in((select domain from sync_domains where record_kind = p_kind limit 1)));
  end if;
  select * into existing from records where kind = p_kind and key = p_key;$x$);
    if position('_sync_kept_in' in d) = 0 then raise exception 'save_record did not take the sync guard'; end if;
    execute d;
  end if;
end $$;

-- ------------------------------------------------------------------ the vendors provider (procurement owns vendors)
-- p_args: {rows: [{key, name}], apply: bool, run: uuid, full: bool, since: timestamptz}
-- answers {allowed, results: [{key, action, reason}], counts: {add, change, end, same, conflict}, existing}
create or replace function procurement_vendor_sync(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; ex records; res jsonb := '[]'; act text; why text; run uuid := (p_args ->> 'run')::uuid;
        doit boolean := coalesce((p_args ->> 'apply')::boolean, false); since timestamptz := (p_args ->> 'since')::timestamptz;
        seen text[] := '{}'; nd jsonb;
begin
  for r in select * from jsonb_array_elements(coalesce(p_args -> 'rows', '[]')) loop
    act := null; why := null;
    if coalesce(trim(r ->> 'key'), '') = '' or coalesce(trim(r ->> 'name'), '') = '' then
      res := res || jsonb_build_object('key', r ->> 'key', 'action', 'conflict', 'reason', 'A vendor needs a number and a name.'); continue;
    end if;
    seen := seen || trim(r ->> 'key');
    select * into ex from records where kind = 'vendor' and key = trim(r ->> 'key');
    if not found then act := 'add';
    elsif ex.name = trim(r ->> 'name') and coalesce(ex.data ->> 'status', '') <> 'Ended' then act := 'same';
    elsif since is not null and ex.updated_at > since and ex.updated_by is not null then
      act := 'conflict'; why := format('Changed here on %s since the last sync. Decide which is right.', to_char(ex.updated_at, 'FMMon FMDD'));
    else act := 'change'; end if;
    if doit and act = 'add' then
      insert into records (kind, key, name, data, owner_stack) values ('vendor', trim(r ->> 'key'), trim(r ->> 'name'), jsonb_build_object('synced_by', run), 'procurement')
        returning * into ex;
      insert into sync_changes (run, record, action, before, after) values (run, ex.id, 'add', null, to_jsonb(ex) - 'org_id');
    elsif doit and act = 'change' then
      nd := (ex.data - 'status') || jsonb_build_object('synced_by', run);
      insert into sync_changes (run, record, action, before, after) values (run, ex.id, 'change', jsonb_build_object('name', ex.name, 'data', ex.data),
                                                                              jsonb_build_object('name', trim(r ->> 'name'), 'data', nd));
      update records set name = trim(r ->> 'name'), data = nd, updated_by = null, updated_at = now() where id = ex.id;
    end if;
    res := res || jsonb_build_object('key', trim(r ->> 'key'), 'action', act, 'reason', why);
  end loop;
  if coalesce((p_args ->> 'full')::boolean, true) then
    for ex in select * from records where kind = 'vendor' and key <> all (seen) and coalesce(data ->> 'status', '') <> 'Ended' order by key loop
      if doit then
        insert into sync_changes (run, record, action, before, after) values (run, ex.id, 'end', jsonb_build_object('name', ex.name, 'data', ex.data),
                                                                                jsonb_build_object('name', ex.name, 'data', ex.data || '{"status": "Ended"}'));
        update records set data = data || jsonb_build_object('status', 'Ended', 'synced_by', run), updated_by = null, updated_at = now() where id = ex.id;
      end if;
      res := res || jsonb_build_object('key', ex.key, 'action', 'end', 'reason', 'Not in the feed: marked ended, never deleted.');
    end loop;
  end if;
  return jsonb_build_object('allowed', true, 'results', res,
    'existing', (select count(*) from records where kind = 'vendor' and coalesce(data ->> 'status', '') <> 'Ended'),
    'counts', (select jsonb_object_agg(a, n) from (select x ->> 'action' a, count(*) n from jsonb_array_elements(res) x group by 1) c));
end $$;
revoke all on function procurement_vendor_sync(jsonb) from public, anon, authenticated;
select _register_provider('sync_import', 'procurement.vendors', 'procurement', 'procurement_vendor_sync(jsonb)', 'Vendors');
insert into sync_domains (domain, record_kind, module, provider, label) values ('vendors', 'vendor', 'procurement', 'procurement.vendors', 'Vendors')
on conflict (domain) do update set record_kind = excluded.record_kind, module = excluded.module, provider = excluded.provider, label = excluded.label;

-- ------------------------------------------------------------------ ID-05 the engine
create or replace function _sync_last_applied(p_domain text) returns sync_runs language sql stable security definer set search_path = public as $$
  select * from sync_runs where domain = p_domain and status = 'Applied' order by finished_at desc limit 1
$$;

-- Stages a feed and previews it. p_scheduled is for the pull function's scheduled run (no person).
create or replace function _sync_stage(p_domain text, p_rows jsonb, p_full boolean, p_scheduled boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d sync_domains; i org_integrations; run uuid; pv jsonb; ends int; ex int;
begin
  select * into d from sync_domains where domain = p_domain;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('%s cannot be synced yet.', p_domain)); end if;
  select * into i from org_integrations where domain = p_domain;
  if i.connector is null or i.mode = 'native' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is kept in K12 Stack. Choose a connector as its source first.', d.label));
  end if;
  insert into sync_runs (domain, connector, direction, status, rows_in, triggered_by, detail)
    values (p_domain, i.connector, 'in', 'Preview', jsonb_array_length(coalesce(p_rows, '[]')), current_person_id(), jsonb_build_object('scheduled', p_scheduled))
    returning id into run;
  pv := call_provider('sync_import', d.provider, jsonb_build_object('rows', p_rows, 'apply', false, 'run', run, 'full', p_full,
                                                                     'since', (_sync_last_applied(p_domain)).finished_at));
  ends := coalesce((pv #>> '{counts,end}')::int, 0); ex := greatest(coalesce((pv ->> 'existing')::int, 0), 1);
  pv := pv || jsonb_build_object('run', run, 'end_share', round(ends * 100.0 / ex, 2), 'over_limit', ends * 100.0 / ex > i.end_limit_percent,
                                 'end_limit_percent', i.end_limit_percent);
  insert into sync_staged (run, domain, connector, full_feed, scheduled, payload, preview, staged_by)
    values (run, p_domain, i.connector, p_full, p_scheduled, coalesce(p_rows, '[]'), pv, current_person_id());
  update sync_runs set detail = detail || jsonb_build_object('counts', pv -> 'counts', 'over_limit', pv -> 'over_limit') where id = run;
  return pv;
end $$;

create or replace function preview_sync(p_domain text, p_rows jsonb, p_full boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('system.sync.run');
  if not (a ->> 'allowed')::boolean then return a; end if;
  return a || _sync_stage(p_domain, p_rows, coalesce(p_full, true), false);
end $$;

-- Applies a staged run, all or nothing. Conflicts stop their record and let the rest through.
create or replace function _sync_apply(p_run uuid, p_confirm_ends boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s sync_staged; d sync_domains; out jsonb; i org_integrations; n int;
begin
  select * into s from sync_staged where run = p_run for update;
  if not found or (select status from sync_runs where id = p_run) <> 'Preview' then
    return jsonb_build_object('allowed', false, 'reason', 'Only a run waiting in preview can be applied.');
  end if;
  select * into d from sync_domains where domain = s.domain;
  select * into i from org_integrations where domain = s.domain;
  if coalesce((s.preview ->> 'over_limit')::boolean, false) and not coalesce(p_confirm_ends, false) then
    return jsonb_build_object('allowed', false, 'reason', format('This run would end %s%% of %s, over the %s%% limit. Check the feed, or confirm the ends.',
                              s.preview ->> 'end_share', lower(d.label), i.end_limit_percent));
  end if;
  begin
    out := call_provider('sync_import', d.provider, jsonb_build_object('rows', s.payload, 'apply', true, 'run', p_run, 'full', s.full_feed,
                                                                        'since', (_sync_last_applied(s.domain)).finished_at));
    insert into sync_conflicts (run, domain, record_key, reason, theirs)
      select p_run, s.domain, x ->> 'key', coalesce(x ->> 'reason', 'Conflict'), (select y from jsonb_array_elements(s.payload) y where y ->> 'key' = x ->> 'key' limit 1)
        from jsonb_array_elements(out -> 'results') x where x ->> 'action' = 'conflict';
    get diagnostics n = row_count;
  exception when others then
    update sync_runs set status = 'Failed', finished_at = now(), errors = 1, detail = detail || jsonb_build_object('error', left(sqlerrm, 300)) where id = p_run;
    if i.owner is not null then
      perform notify(i.owner, 'core.sync_problem', jsonb_build_object('domain', d.label, 'reason', 'The run failed and changed nothing: ' || left(sqlerrm, 200)), null);
    end if;
    return jsonb_build_object('allowed', false, 'reason', 'The run failed and changed nothing.');
  end;
  update sync_runs set status = 'Applied', finished_at = now(), errors = n,
         rows_out = (select count(*) from sync_changes where run = p_run), detail = detail || jsonb_build_object('applied_counts', out -> 'counts') where id = p_run;
  update org_integrations set last_run = now() where domain = s.domain;
  update sync_staged set payload = '[]' where run = p_run;   -- the feed itself is not kept once applied
  if n > 0 and i.owner is not null then
    perform notify(i.owner, 'core.sync_problem', jsonb_build_object('domain', d.label, 'reason', format('%s record(s) changed here and in %s. They were not synced.', n, i.connector)), null);
  end if;
  perform write_audit('system.sync.apply', 'Allowed', format('%s run %s applied: %s', s.domain, p_run, out -> 'counts'));
  return jsonb_build_object('allowed', true, 'run', p_run, 'counts', out -> 'counts', 'conflicts', n);
end $$;

create or replace function apply_sync(p_run uuid, p_confirm_ends boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('system.sync.run');
  if not (a ->> 'allowed')::boolean then return a; end if;
  return _sync_apply(p_run, p_confirm_ends);
end $$;

-- Restores what the run changed. Only the latest applied run of its domain, and an added record is ended, not deleted.
create or replace function undo_sync_run(p_run uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r sync_runs; c record;
begin
  a := authorize('system.sync.run');
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from sync_runs where id = p_run;
  if r.status is distinct from 'Applied' or (_sync_last_applied(r.domain)).id <> p_run then
    return refuse('system.sync.run', 'Only the latest applied run of a domain can be undone, until the next run.', p_run::text);
  end if;
  for c in select * from sync_changes where run = p_run order by action desc loop
    if c.action = 'add' then
      update records set data = data || '{"status": "Ended"}', updated_by = null, updated_at = now() where id = c.record;
    else
      update records set name = c.before ->> 'name', data = c.before -> 'data', updated_by = null, updated_at = now() where id = c.record;
    end if;
  end loop;
  update sync_runs set status = 'Undone', detail = detail || jsonb_build_object('undone_by', current_person_id(), 'undone_at', now()) where id = p_run;
  perform write_audit('system.sync.undo', 'Allowed', format('%s run %s undone', r.domain, p_run));
  return a || jsonb_build_object('run', p_run, 'status', 'Undone');
end $$;

create or replace function resolve_sync_conflict(p_id uuid, p_take_theirs boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; c sync_conflicts; d sync_domains;
begin
  a := authorize('system.sync.run');
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from sync_conflicts where id = p_id and resolved_at is null;
  if not found then return refuse('system.sync.run', 'That conflict is already settled.'); end if;
  select * into d from sync_domains where domain = c.domain;
  if p_take_theirs and c.theirs is not null then
    update records set name = c.theirs ->> 'name', updated_by = null, updated_at = now() where kind = d.record_kind and key = c.record_key;
  end if;
  update sync_conflicts set resolved_by = current_person_id(), resolved_at = now() where id = p_id;
  return a;
end $$;

-- Where the record lives is set_integration's (0063). These are the sync engine's own rules for a domain.
create or replace function save_sync_rules(p_domain text, p_auto_apply boolean default false, p_end_limit numeric default 5, p_owner uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('system.sync.configure');
  if not (a ->> 'allowed')::boolean then return a; end if;
  update org_integrations set auto_apply = coalesce(p_auto_apply, false), end_limit_percent = coalesce(p_end_limit, 5),
         owner = coalesce(p_owner, owner, current_person_id()), set_by = current_person_id(), set_at = now()
   where domain = p_domain;
  if not found then return refuse('system.sync.configure', 'Choose the system this data is kept in first.'); end if;
  return a;
end $$;

-- What Core › Integrations shows: each domain's source, last run, runs waiting, conflicts.
create or replace function sync_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', coalesce(current_level(), 0) between 1 and 6, 'domains', coalesce(jsonb_agg(jsonb_build_object(
    'domain', d.domain, 'label', d.label, 'source', coalesce(c.name, 'K12 Stack'), 'connector', i.connector, 'mode', coalesce(i.mode, 'native'),
    'schedule', coalesce(i.schedule, 'manual'), 'auto_apply', coalesce(i.auto_apply, false), 'end_limit_percent', coalesce(i.end_limit_percent, 5),
    'last_run', i.last_run, 'kept_in', _sync_kept_in(d.domain),
    'waiting', (select count(*) from sync_runs r where r.domain = d.domain and r.status = 'Preview'),
    'conflicts', (select count(*) from sync_conflicts k where k.domain = d.domain and k.resolved_at is null),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'status', r.status, 'started_at', r.started_at, 'rows_in', r.rows_in,
                                                         'counts', r.detail -> 'counts', 'over_limit', r.detail -> 'over_limit') order by r.started_at desc), '[]')
               from (select * from sync_runs r where r.domain = d.domain order by started_at desc limit 5) r)) order by d.label), '[]'))
    from sync_domains d left join org_integrations i on i.domain = d.domain left join integration_connectors c on c.id = i.connector
   where coalesce(current_level(), 0) between 1 and 6
$$;

-- ------------------------------------------------------------------ ID-06 scheduled runs
-- The Edge Function's scheduled pull stages a run through this (service role only).
create or replace function sync_stage_scheduled(p_org uuid, p_domain text, p_rows jsonb, p_full boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  return _sync_stage(p_domain, p_rows, coalesce(p_full, true), true);
end $$;
revoke all on function sync_stage_scheduled(uuid, text, jsonb, boolean) from public, anon, authenticated;

-- Every 15 minutes: a scheduled run applies itself only if the domain says so and it is within the end limit.
create or replace function sync_auto_apply() returns int language plpgsql security definer set search_path = public as $$
declare s record; n int := 0; res jsonb;
begin
  for s in select st.run, st.domain, st.preview, st.org_id, i.auto_apply, i.owner, d.label from sync_staged st
             join sync_runs r on r.id = st.run and r.status = 'Preview'
             join org_integrations i on i.org_id = st.org_id and i.domain = st.domain
             join sync_domains d on d.domain = st.domain
            where st.scheduled and coalesce((r.detail ->> 'notified')::boolean, false) = false loop
    perform set_config('k12.org', s.org_id::text, true);
    if s.auto_apply and not coalesce((s.preview ->> 'over_limit')::boolean, false) then
      res := _sync_apply(s.run, false);
      n := n + 1;
    else
      update sync_runs set detail = detail || '{"notified": true}' where id = s.run;
      if s.owner is not null then
        perform notify(s.owner, 'core.sync_problem', jsonb_build_object('domain', s.label, 'reason',
          case when coalesce((s.preview ->> 'over_limit')::boolean, false)
               then format('The scheduled run would end %s%% of the records, over the %s%% limit. It was stopped for review.', s.preview ->> 'end_share', s.preview ->> 'end_limit_percent')
               else 'A scheduled run is waiting for review.' end), null);
      end if;
    end if;
  end loop;
  return n;
end $$;
revoke all on function sync_auto_apply() from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'sync-auto-apply';
    perform cron.schedule('sync-auto-apply', '*/15 * * * *', 'select sync_auto_apply()');
  end if;
end $$;

-- ------------------------------------------------------------------ ID-04 rosters pulled over the network
-- The Edge Function oneroster-pull calls these as the signed-in person. oneroster_import (0080) still decides who may
-- load rosters, and its dry run is the preview.
create or replace function stage_roster_pull(p_connector text, p_files jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare pv jsonb; run uuid;
begin
  if not exists (select 1 from integration_connectors where id = p_connector and 'oneroster_api' = any (methods)) then
    return jsonb_build_object('allowed', false, 'reason', format('%s does not offer OneRoster over the network.', p_connector));
  end if;
  pv := oneroster_import(p_files, true);
  if not coalesce((pv ->> 'allowed')::boolean, true) then return pv; end if;
  insert into sync_runs (domain, connector, direction, status, triggered_by, detail)
    values ('rosters', p_connector, 'in', 'Preview', current_person_id(), jsonb_build_object('preview', pv - 'problems')) returning id into run;
  insert into sync_staged (run, domain, connector, payload, preview, staged_by) values (run, 'rosters', p_connector, p_files, pv, current_person_id());
  return pv || jsonb_build_object('allowed', true, 'run', run);
end $$;

create or replace function apply_roster_pull(p_run uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare s sync_staged; out jsonb;
begin
  select * into s from sync_staged where run = p_run and domain = 'rosters';
  if not found or (select status from sync_runs where id = p_run) <> 'Preview' then
    return jsonb_build_object('allowed', false, 'reason', 'Only a roster pull waiting in preview can be applied.');
  end if;
  out := oneroster_import(s.payload, false);
  if coalesce((out ->> 'allowed')::boolean, true) then
    update sync_runs set status = 'Applied', finished_at = now(), detail = detail || jsonb_build_object('applied_by', current_person_id()) where id = p_run;
    update sync_staged set payload = '{}' where run = p_run;
  end if;
  return out || jsonb_build_object('run', p_run);
end $$;

-- The Architect saves a connection's address; the Edge Function saves its credentials, encrypted, through the
-- existing oauth_tokens_put (connection_tokens).
create or replace function save_connection_address(p_domain text, p_connector text, p_base_url text, p_token_url text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('system.sync.configure');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_base_url !~ '^https://[^\s/]+' or coalesce(p_token_url, 'https://x') !~ '^https://[^\s/]+' then
    return refuse('system.sync.configure', 'Each address must start with https://.');
  end if;
  insert into org_integrations (domain, connector, mode, config, owner, set_by, set_at)
    values (p_domain, p_connector, 'read', jsonb_strip_nulls(jsonb_build_object('base_url', p_base_url, 'token_url', p_token_url)), current_person_id(), current_person_id(), now())
  on conflict (org_id, domain) do update set connector = excluded.connector, config = coalesce(org_integrations.config, '{}') || excluded.config,
    set_by = excluded.set_by, set_at = now();
  return a;
end $$;

-- For the Edge Function only (service role): where a connection lives and whose encrypted credentials it uses.
create or replace function sync_connection_get(p_org uuid, p_domain text) returns jsonb language plpgsql security definer set search_path = public as $$
declare i org_integrations;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into i from org_integrations where domain = p_domain;
  if not found or i.connector is null then return jsonb_build_object('allowed', false, 'reason', 'No connection is set for ' || p_domain); end if;
  return jsonb_build_object('allowed', true, 'connector', i.connector, 'base_url', i.config ->> 'base_url', 'token_url', i.config ->> 'token_url',
                            'resource', i.config ->> 'resource', 'owner', i.owner, 'credential', 'sync:' || p_domain);
end $$;
revoke all on function sync_connection_get(uuid, text) from public, anon, authenticated;

grant execute on function preview_sync(text, jsonb, boolean), apply_sync(uuid, boolean), undo_sync_run(uuid), resolve_sync_conflict(uuid, boolean),
  save_sync_rules(text, boolean, numeric, uuid), sync_overview(), stage_roster_pull(text, jsonb), apply_roster_pull(uuid),
  save_connection_address(text, text, text, text) to authenticated;
revoke all on function _sync_stage(text, jsonb, boolean, boolean), _sync_apply(uuid, boolean) from public, anon, authenticated;

select _hand_functions_to_app();
