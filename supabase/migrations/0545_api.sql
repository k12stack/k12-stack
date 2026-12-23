-- 0545: the K12 Stack API (docs/design/api.md). Off until a System Architect turns it on.
--
--   * On for the district, for people one at a time, or both; one stack at a time; read only, or read and write.
--   * A person's key reads what that person can see and nothing else, and stops the moment their access ends.
--   * A district key reads a stack only after the head of that stack's office agrees, and never more than that person can see:
--     an architect who can't open a stack's records can't make a key that does.
--   * Keys are shown once and kept as a hash. They end on a date, can be cancelled at once, have limits, and every call is on file.
--   * Columns that name or describe a person stay out (owner, 2026-12-22: "PII must be seriously protected"). An architect may
--     allow named columns of one list to one named system, with a reason and an end date; the other architects are told.
--   * No approvals, payments, signatures, grades or sealed records, and no student records, in either direction.

create table api_access (
  org_id uuid primary key default current_org() references organizations(id) on delete cascade,
  district_on boolean not null default false, people_on boolean not null default false, changed_by uuid references people(id) on delete set null deferrable, changed_at timestamptz not null default now()
);
create table api_stacks (
  app_id text not null, mode text not null check (mode in ('read', 'write')), set_by uuid references people(id) on delete set null deferrable, set_at timestamptz not null default now(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade, primary key (org_id, app_id)
);
create table api_people (
  person uuid not null references people(id) on delete cascade deferrable, mode text not null check (mode in ('read', 'write')), ends_on date not null, allowed_by uuid references people(id) on delete set null deferrable, allowed_at timestamptz not null default now(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade, primary key (org_id, person)
);
create table api_keys (
  id uuid primary key default gen_random_uuid(), name text not null check (length(name) between 2 and 80), person uuid references people(id) on delete cascade deferrable,   -- null: a district key
  key_hash text not null unique, last4 text not null, made_by uuid references people(id) on delete set null deferrable, made_at timestamptz not null default now(), ends_on date not null,
  cancelled_at timestamptz, cancelled_by uuid references people(id) on delete set null deferrable, last_used_at timestamptz,
  per_minute int not null default 60 check (per_minute between 1 and 600), per_day int not null default 5000 check (per_day between 1 and 100000)
);
create table api_key_stacks (
  key uuid not null references api_keys(id) on delete cascade deferrable, app_id text not null, mode text not null check (mode in ('read', 'write')), lists text[],        -- null: every list the API has for the stack
  agreed_by uuid references people(id) on delete set null deferrable, agreed_at timestamptz, declined_at timestamptz,
  org_id uuid not null default current_org() references organizations(id) on delete cascade, primary key (key, app_id)
);
create table api_allowances (
  id uuid primary key default gen_random_uuid(), key uuid not null references api_keys(id) on delete cascade deferrable, feed text not null references feeds(feed), fields text[] not null check (cardinality(fields) > 0),
  system text not null check (length(trim(system)) between 2 and 120), reason text not null check (length(trim(reason)) between 10 and 500), ends_on date not null,
  allowed_by uuid references people(id) on delete set null deferrable, allowed_at timestamptz not null default now(), stopped_at timestamptz, stopped_by uuid references people(id) on delete set null deferrable
);
create table api_calls (       -- each call: which key, what it asked for, how many rows. Never what was in them
  id bigserial primary key, key uuid not null references api_keys(id) on delete cascade deferrable, at timestamptz not null default now(),
  way text not null check (way in ('read', 'write', 'about')), what text, rows_ int, outcome text not null default 'Refused', private_columns text[] not null default '{}',
  acts_as uuid references people(id) on delete set null deferrable, running_in text
);
do $do$ declare t text; begin
  foreach t in array array['api_access', 'api_stacks', 'api_people', 'api_keys', 'api_key_stacks', 'api_allowances', 'api_calls'] loop
    perform _org_table(t); execute format('revoke all on %I from anon, authenticated', t); end loop;
end $do$;
create index api_calls_lately on api_calls (key, at desc);
create index api_calls_running on api_calls (running_in) where running_in is not null;
create trigger a_who_changed after insert or update or delete or truncate on api_calls for each statement execute function _who_changed();
alter table api_calls enable always trigger a_who_changed;

alter table import_kinds add column api_ok boolean not null default false;   -- may a key send this sheet
update import_kinds set api_ok = true where kind in ('work_orders', 'inventory', 'assets', 'devices', 'technology_supplies', 'venues', 'blackouts', 'rental_equipment', 'meter_readings', 'weather_days', 'utility_bills', 'energy_equipment',
  'transportation_vehicles', 'transportation_stops', 'transportation_depots', 'safety_doors', 'safety_equipment', 'courses', 'vendors', 'hand_over_answers');

-- ---------- whose view a call has ----------
create function _api_for() returns uuid language sql stable security definer set search_path = public as $$
  select p.id from api_calls c join people p on p.id = c.acts_as and p.active
   where auth.uid() is null and c.running_in = pg_current_xact_id_if_assigned()::text and _access_state(p.id) is null order by c.id desc limit 1 $$;
do $do$ declare d text; f text; begin
  -- last of all, and only with nobody signed in: the same place a background load says who it acts for (0356)
  foreach f in array array['current_person_id()'] loop
    d := pg_get_functiondef(f::regprocedure);
    if d !~ '_loading_for\(\)' then
      select pg_get_functiondef(p.oid), p.oid::regprocedure::text into d, f from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prosrc like '%s.auth_user_id = auth.uid() and p.active and p.demo and demo_mode()%_loading_for()%' limit 1;
    end if;
    if d is null or length(d) - length(replace(d, '_loading_for()', '')) <> length('_loading_for()') then raise exception 'api: current_person_id changed; update this migration'; end if;
    execute replace(d, '_loading_for()', '_loading_for(), _api_for()');
  end loop;
end $do$;

create function _api_head(p_app text, p_person uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from catalog_departments c where c.app_id = p_app and (person_rank(p_person, c.department_id) >= role_rank('Director') or chief_over(p_person, c.department_id))) $$;
-- in a small district one person holds both roles; the question shows whichever they are using
create function _api_head_mine(p_app text) returns boolean language sql stable security definer set search_path = public as $$
  select _api_head(p_app, current_person_id()) or exists (select 1 from account_hats h join people p on p.id = h.person_id and p.active where h.auth_user_id = auth.uid() and _api_head(p_app, h.person_id)) $$;
create function _api_real() returns boolean language sql stable security definer set search_path = public as $$ select kind = 'district' from organizations where id = current_org() $$;

-- A key checked at the door, the call put on file, and what it may read. Only the server's own function gets here.
create function _api_open(p_org uuid, p_hash text, p_way text, p_what text) returns jsonb language plpgsql security definer set search_path = public as $$
declare k api_keys; s api_key_stacks; f feeds; app text; who uuid; call bigint; hide text[]; ok_ text[]; mode_ text; n int;
        no_key constant jsonb := '{"allowed": false, "status": 401, "reason": "That key is not valid. It may have ended or been cancelled."}';
begin
  perform set_config('request.jwt.claims', '', true), set_config('request.jwt.claim.sub', '', true), set_config('k12.org', p_org::text, true);   -- the key itself names its district, so nothing here looks across districts
  select * into k from api_keys where key_hash = p_hash;
  if k.id is null then return no_key; end if;
  if k.cancelled_at is not null or k.ends_on < current_date or not exists (select 1 from api_access a where case when k.person is null then a.district_on else a.people_on end) or not _api_real() then return no_key; end if;
  if k.person is not null and not exists (select 1 from api_people a join people p on p.id = a.person and p.active where a.person = k.person and a.ends_on >= current_date and _access_state(p.id) is null) then return no_key; end if;
  perform pg_advisory_xact_lock(hashtextextended(k.id::text, 0));
  select count(*) filter (where at > now() - interval '1 minute'), count(*) into n, call from api_calls where key = k.id and at > now() - interval '1 day';
  if n >= k.per_minute or call >= k.per_day then return jsonb_build_object('allowed', false, 'status', 429, 'reason', 'This key has reached its limit. Try again later.', 'retry', case when call >= k.per_day then 3600 else 60 end); end if;
  insert into api_calls (key, way, what) values (k.id, p_way, left(p_what, 80)) returning id into call;
  update api_keys set last_used_at = now() where id = k.id;
  if p_way = 'about' then update api_calls set outcome = 'Allowed' where id = call; return jsonb_build_object('allowed', true, 'call', call, 'key', k.id); end if;

  if p_way = 'read' then select * into f from feeds where feed = p_what; app := f.app_id;
    if app = 'core' then select app_id into app from api_key_stacks where key = k.id and p_what = any (lists) limit 1; end if;
  else select i.stack into app from app_stack_imports i join import_kinds x on x.kind = i.kind and x.api_ok join api_key_stacks y on y.key = k.id and y.app_id = i.stack and y.mode = 'write' where i.kind = p_what limit 1; end if;
  select * into s from api_key_stacks where key = k.id and app_id = app;
  select mode into mode_ from api_stacks where app_id = app;
  if s.key is null or mode_ is null or not _app_on(app) or (p_way = 'write' and (mode_ <> 'write' or s.mode <> 'write'))
     or (k.person is not null and p_way = 'write' and (select a.mode from api_people a where a.person = k.person) <> 'write') or (s.lists is not null and p_way = 'read' and not p_what = any (s.lists)) then
    return jsonb_build_object('allowed', false, 'status', 403, 'reason', 'This key can''t do that. A System Architect sets which stacks and lists it reaches.'); end if;
  who := coalesce(k.person, s.agreed_by);
  if who is null or not exists (select 1 from people p where p.id = who and p.active and _access_state(p.id) is null) or (k.person is null and not _api_head(app, who)) then
    return jsonb_build_object('allowed', false, 'status', 403, 'reason', 'The head of that office has not agreed to this key yet, or the person who agreed has left.'); end if;
  update api_calls set acts_as = who, running_in = pg_current_xact_id()::text where id = call;
  if p_way = 'write' then return jsonb_build_object('allowed', true, 'call', call, 'key', k.id, 'name', k.name); end if;

  hide := array(select jsonb_object_keys(f.private));
  select coalesce(array_agg(distinct x), '{}') into ok_ from api_allowances a, unnest(a.fields) x where a.key = k.id and a.feed = f.feed and a.stopped_at is null and a.ends_on >= current_date;
  if f.api = 'never' or (f.api = 'allowed' and cardinality(ok_) = 0) then
    return jsonb_build_object('allowed', false, 'status', 403, 'reason', 'That list names or describes people and is not in the API unless a System Architect allows it.'); end if;
  hide := array(select x from unnest(hide) x where not x = any (ok_));
  update api_calls set private_columns = ok_ where id = call;
  return jsonb_build_object('allowed', true, 'call', call, 'key', k.id, 'org', k.org_id, 'sql', f.sql_, 'gate', f.gate, 'title', f.title, 'hide', to_jsonb(hide), 'private', to_jsonb(ok_));
end $$;
create function _api_close(p_call bigint, p_rows int, p_outcome text) returns void language sql security definer set search_path = public as $$
  update api_calls set rows_ = p_rows, outcome = p_outcome, running_in = null where id = p_call $$;

-- One page of a list, read as the person behind the key with that person's own row rules
create function api_read(p_org uuid, p_hash text, p_list text, p_from int default 0, p_limit int default 200) returns jsonb language plpgsql security invoker set search_path = public as $$
declare o jsonb := _api_open(p_org, p_hash, 'read', p_list); r jsonb; back text := current_user; n int; lim int := least(greatest(coalesce(p_limit, 200), 1), 500); start_ int := least(greatest(coalesce(p_from, 0), 0), 1000000);
begin
  if not (o ->> 'allowed')::boolean then return o; end if;
  begin
    perform set_config('role', 'authenticated', true);
    if o ->> 'gate' = 'own' then execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from (select * from (%s) q offset %s limit %s) x', o ->> 'sql', start_, lim) into r;
    else r := feed_office(p_list, start_, lim); end if;
    perform set_config('role', back, true);
  exception when others then        -- what went wrong inside is never sent out: an error can quote a value
    perform set_config('role', back, true); perform _api_close((o ->> 'call')::bigint, 0, 'Failed');
    return jsonb_build_object('allowed', false, 'status', 500, 'reason', 'That list could not be read. Try again, or tell your System Architect.'); end;
  n := jsonb_array_length(r);
  select coalesce(jsonb_agg(x - array(select jsonb_array_elements_text(o -> 'hide')) order by i), '[]') into r from jsonb_array_elements(r) with ordinality y(x, i);
  perform _api_close((o ->> 'call')::bigint, n, 'Allowed');
  return jsonb_build_object('allowed', true, 'list', p_list, 'title', o ->> 'title', 'rows', r, 'from', start_, 'next', case when n = lim then start_ + n end, 'left_out', o -> 'hide', 'org', o -> 'org', 'private', o -> 'private');
end $$;
create function api_write(p_org uuid, p_hash text, p_sheet text, p_rows jsonb, p_commit boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare o jsonb := _api_open(p_org, p_hash, 'write', p_sheet); r jsonb;
begin
  if not (o ->> 'allowed')::boolean then return o; end if;
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) not between 1 and 500 then perform _api_close((o ->> 'call')::bigint, 0, 'Refused'); return jsonb_build_object('allowed', false, 'status', 400, 'reason', 'Send between 1 and 500 rows.'); end if;
  begin r := import_rows(p_sheet, p_rows, p_commit, 'API: ' || (o ->> 'name'));
  exception when others then perform _api_close((o ->> 'call')::bigint, 0, 'Failed'); return jsonb_build_object('allowed', false, 'status', 500, 'reason', 'Those rows could not be read. Try again, or tell your System Architect.'); end;
  perform _api_close((o ->> 'call')::bigint, jsonb_array_length(p_rows), case when (r ->> 'allowed')::boolean then 'Allowed' else 'Refused' end);
  return case when r ? 'results' then jsonb_build_object('allowed', (r ->> 'allowed')::boolean, 'status', case when (r ->> 'allowed')::boolean then 200 else 422 end, 'saved', r ->> 'status' = 'Committed', 'rows', r -> 'rows', 'errors', r -> 'errors', 'results', _load_notes(r -> 'results'))
              else jsonb_build_object('allowed', false, 'status', 403, 'reason', r ->> 'reason') end;
end $$;
create function api_about(p_org uuid, p_hash text) returns jsonb language plpgsql security definer set search_path = public as $$
declare o jsonb := _api_open(p_org, p_hash, 'about', null);
begin
  if not (o ->> 'allowed')::boolean then return o; end if;
  return jsonb_build_object('allowed', true, 'district', (select value #>> '{}' from settings where key = 'district_name'),
    'read', (select coalesce(jsonb_agg(jsonb_build_object('list', f.feed, 'title', f.title, 'stack', s.app_id, 'left_out', (select coalesce(jsonb_agg(x), '[]') from jsonb_object_keys(f.private) x)) order by f.sort), '[]')
       from api_key_stacks s join api_stacks a on a.app_id = s.app_id join feeds f on (f.app_id = s.app_id and f.api = 'yes' or f.api = 'allowed' and exists (select 1 from api_allowances w where w.key = s.key and w.feed = f.feed and w.stopped_at is null and w.ends_on >= current_date)) and (s.lists is null or f.feed = any (s.lists)) where s.key = (o ->> 'key')::uuid),
    'write', (select coalesce(jsonb_agg(jsonb_build_object('sheet', k.kind, 'title', k.title, 'stack', s.app_id, 'columns', (select jsonb_agg(c - 'example') from jsonb_array_elements(k.columns) c)) order by k.sort), '[]')
       from api_key_stacks s join api_stacks a on a.app_id = s.app_id and a.mode = 'write' join app_stack_imports i on i.stack = s.app_id join import_kinds k on k.kind = i.kind and k.api_ok where s.key = (o ->> 'key')::uuid and s.mode = 'write'));
end $$;

-- ---------- the architect's settings ----------
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.api_key_waiting', 'core', 'An API key asks to read your stack', false, '{inapp,email}', 'An API key needs your answer: {name}', '{by} made an API key that would {mode} {stack} as you. Agree or say no in My account.', '#/api'),
  ('core.api_private_allowed', 'core', 'The API was allowed private details', true, '{inapp,email}', 'Private details allowed through the API: {system}', '{by} allowed {fields} from {list} to {system} until {until}. Reason: {reason}', '#/api')
on conflict (topic) do nothing;

create function _architect() returns boolean language sql stable security definer set search_path = public as $$ select coalesce(current_level(), -1) = 6 and current_person_id() is not null $$;
create function set_api(p_district boolean, p_people boolean) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _architect() then return refuse('core.api.set', 'Only a System Architect turns the API on or off.', null); end if;
  insert into api_access (district_on, people_on, changed_by) values (p_district, p_people, current_person_id()) on conflict (org_id) do update set district_on = excluded.district_on, people_on = excluded.people_on, changed_by = excluded.changed_by, changed_at = now();
  perform write_audit('core.api.set', 'Allowed', format('district keys %s, people''s keys %s', case when p_district then 'on' else 'off' end, case when p_people then 'on' else 'off' end));
  return jsonb_build_object('allowed', true);
end $$;
create function set_api_stack(p_app text, p_mode text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _architect() then return refuse('core.api.stack', 'Only a System Architect sets which stacks the API reaches.', p_app); end if;
  if not _app_on(p_app) then return jsonb_build_object('allowed', false, 'reason', 'That stack is off here.'); end if;
  if p_mode is null then delete from api_stacks where app_id = p_app;
  elsif p_mode in ('read', 'write') then insert into api_stacks (app_id, mode, set_by) values (p_app, p_mode, current_person_id()) on conflict (org_id, app_id) do update set mode = excluded.mode, set_by = excluded.set_by, set_at = now();
  else return jsonb_build_object('allowed', false, 'reason', 'Choose off, read only, or read and write.'); end if;
  perform write_audit('core.api.stack', 'Allowed', format('%s: %s', p_app, coalesce(p_mode, 'off'))); return jsonb_build_object('allowed', true);
end $$;
create function set_api_person(p_person uuid, p_mode text, p_ends_on date default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _architect() then return refuse('core.api.person', 'Only a System Architect lets a person make a key.', null); end if;
  if p_mode is null then delete from api_people where person = p_person;
    update api_keys set cancelled_at = now(), cancelled_by = current_person_id() where person = p_person and cancelled_at is null;
  else
    if p_mode not in ('read', 'write') then return jsonb_build_object('allowed', false, 'reason', 'Choose read only, or read and write.'); end if;
    if not exists (select 1 from people where id = p_person and active and level between 1 and 5 and email is not null) then return jsonb_build_object('allowed', false, 'reason', 'Choose someone on staff who signs in.'); end if;
    if coalesce(p_ends_on, current_date + 365) not between current_date + 1 and current_date + 366 then return jsonb_build_object('allowed', false, 'reason', 'Pick an end date within a year.'); end if;
    insert into api_people (person, mode, ends_on, allowed_by) values (p_person, p_mode, coalesce(p_ends_on, current_date + 365), current_person_id()) on conflict (org_id, person) do update set mode = excluded.mode, ends_on = excluded.ends_on, allowed_by = excluded.allowed_by, allowed_at = now();
  end if;
  perform write_audit('core.api.person', 'Allowed', format('%s: %s', (select full_name from people where id = p_person), coalesce(p_mode, 'off'))); return jsonb_build_object('allowed', true);
end $$;

-- p_stacks: [{"app": "work_orders", "mode": "read", "lists": ["assets"]}]. The key comes back once, here, and never again
create function make_api_key(p_name text, p_mine boolean, p_stacks jsonb, p_ends_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); secret text; k uuid; s jsonb; h record; top text;
begin
  if p_mine then
    if not exists (select 1 from api_access where people_on) or not exists (select 1 from api_people where person = me and ends_on >= current_date) then return refuse('core.api.key', 'A System Architect has not turned the API on for you.', p_name); end if;
  elsif not _architect() then return refuse('core.api.key', 'Only a System Architect makes a district key.', p_name);
  elsif not exists (select 1 from api_access where district_on) then return jsonb_build_object('allowed', false, 'reason', 'Turn the API on for the district first.'); end if;
  if length(trim(coalesce(p_name, ''))) not between 2 and 80 then return jsonb_build_object('allowed', false, 'reason', 'Name the key after the program that will use it.'); end if;
  if p_ends_on is null or p_ends_on not between current_date + 1 and current_date + 366 then return jsonb_build_object('allowed', false, 'reason', 'Pick an end date within a year.'); end if;
  if jsonb_typeof(p_stacks) is distinct from 'array' or jsonb_array_length(p_stacks) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Pick at least one stack.'); end if;
  if (select count(*) from api_keys where cancelled_at is null and ends_on >= current_date and person is not distinct from case when p_mine then me end) >= 20 then return jsonb_build_object('allowed', false, 'reason', 'Cancel a key you no longer use first.'); end if;
  for s in select * from jsonb_array_elements(p_stacks) loop
    select mode into top from api_stacks where app_id = s ->> 'app';
    if top is null or s ->> 'mode' is null or s ->> 'mode' not in ('read', 'write') or (s ->> 'mode' = 'write' and (top <> 'write' or (p_mine and (select mode from api_people where person = me) <> 'write'))) then
      return jsonb_build_object('allowed', false, 'reason', format('The API is not set to %s that stack.', case when s ->> 'mode' = 'write' then 'write to' else 'read' end)); end if;
    if jsonb_typeof(s -> 'lists') = 'array' and exists (select 1 from jsonb_array_elements_text(s -> 'lists') l where not exists (select 1 from feeds f where f.feed = l and f.api <> 'never' and f.app_id in (s ->> 'app', 'core'))) then
      return jsonb_build_object('allowed', false, 'reason', 'One of those lists is not in the API.'); end if;
  end loop;
  secret := 'k12_' || replace(current_org()::text, '-', '') || '_' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
  insert into api_keys (name, person, key_hash, last4, made_by, ends_on) values (trim(p_name), case when p_mine then me end, encode(sha256(convert_to(secret, 'UTF8')), 'hex'), right(secret, 4), me, p_ends_on) returning id into k;
  for s in select * from jsonb_array_elements(p_stacks) loop
    insert into api_key_stacks (key, app_id, mode, lists, agreed_by, agreed_at) values (k, s ->> 'app', s ->> 'mode', case when jsonb_typeof(s -> 'lists') = 'array' then array(select jsonb_array_elements_text(s -> 'lists')) end, case when p_mine then me end, case when p_mine then now() end) on conflict do nothing;
    if not p_mine then
      for h in select p.id from people p where p.active and p.level between 1 and 5 and p.email is not null and _api_head(s ->> 'app', p.id) limit 5 loop
        perform notify(h.id, 'core.api_key_waiting', jsonb_build_object('name', trim(p_name), 'by', (select full_name from people where id = me), 'mode', case when s ->> 'mode' = 'write' then 'read and write' else 'read' end, 'stack', (select name from stack_catalog where app_id = s ->> 'app')), null); end loop;
    end if;
  end loop;
  perform write_audit('core.api.key', 'Allowed', format('%s, ending in %s', trim(p_name), right(secret, 4)));
  return jsonb_build_object('allowed', true, 'id', k, 'key', secret, 'last4', right(secret, 4));
end $$;
create function answer_api_key(p_key uuid, p_app text, p_yes boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare k api_keys;
begin
  select * into k from api_keys where id = p_key and person is null and cancelled_at is null;
  if k.id is null or not exists (select 1 from api_key_stacks where key = p_key and app_id = p_app) then return jsonb_build_object('allowed', false, 'reason', 'That key is gone.'); end if;
  if not _api_head(p_app, current_person_id()) then return refuse('core.api.agree', 'The head of the office that keeps those records answers this.', p_app); end if;
  update api_key_stacks set agreed_by = case when p_yes then current_person_id() end, agreed_at = case when p_yes then now() end, declined_at = case when not p_yes then now() end where key = p_key and app_id = p_app;
  perform write_audit('core.api.agree', case when p_yes then 'Allowed' else 'Denied' end, format('%s: %s', k.name, p_app)); return jsonb_build_object('allowed', true);
end $$;
create function cancel_api_key(p_key uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare k api_keys;
begin
  select * into k from api_keys where id = p_key;
  if k.id is null or not (_architect() or k.person = current_person_id() or exists (select 1 from api_key_stacks where key = p_key and agreed_by = current_person_id())) then return refuse('core.api.cancel', 'An architect, the person it belongs to, or the head who agreed to it cancels a key.', null); end if;
  update api_keys set cancelled_at = coalesce(cancelled_at, now()), cancelled_by = coalesce(cancelled_by, current_person_id()) where id = p_key;
  perform write_audit('core.api.cancel', 'Allowed', k.name); return jsonb_build_object('allowed', true);
end $$;
create function allow_api_private(p_key uuid, p_list text, p_fields text[], p_system text, p_reason text, p_ends_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare k api_keys; f feeds; a record; stack_ text;
begin
  if not _architect() then return refuse('core.api.private', 'Only a System Architect allows private details through the API.', p_list); end if;
  select * into k from api_keys where id = p_key and cancelled_at is null and ends_on >= current_date; select * into f from feeds where feed = p_list;
  if k.id is null or f.feed is null or f.api = 'never' then return jsonb_build_object('allowed', false, 'reason', 'That list is never in the API.'); end if;
  if coalesce(cardinality(p_fields), 0) = 0 or exists (select 1 from unnest(p_fields) x where not f.private ? x) then return jsonb_build_object('allowed', false, 'reason', 'Pick the columns, one by one.'); end if;
  if length(trim(coalesce(p_system, ''))) < 2 or length(trim(coalesce(p_reason, ''))) < 10 then return jsonb_build_object('allowed', false, 'reason', 'Name the system that receives them and say why it needs them.'); end if;
  if p_ends_on is null or p_ends_on not between current_date + 1 and least(k.ends_on, current_date + 366) then return jsonb_build_object('allowed', false, 'reason', 'Pick an end date no later than the key''s.'); end if;
  insert into api_allowances (key, feed, fields, system, reason, ends_on, allowed_by) values (p_key, p_list, p_fields, trim(p_system), trim(p_reason), p_ends_on, current_person_id());
  -- every other architect hears of it, and so does the head whose view the key has
  for a in select p.id from people p where p.active and p.id is distinct from current_person_id() and (p.level = 6 or p.id in (select agreed_by from api_key_stacks where key = p_key)) loop
    perform notify(a.id, 'core.api_private_allowed', jsonb_build_object('by', (select full_name from people where id = current_person_id()), 'fields', replace(array_to_string(p_fields, ', '), '_', ' '), 'list', f.title, 'system', trim(p_system), 'until', to_char(p_ends_on, 'Mon FMDD, YYYY'), 'reason', trim(p_reason)), null); end loop;
  perform write_audit('core.api.private', 'Allowed', format('%s: %s to %s until %s', f.title, array_to_string(p_fields, ', '), trim(p_system), p_ends_on)); return jsonb_build_object('allowed', true);
end $$;
create function stop_api_private(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _architect() then return refuse('core.api.private', 'Only a System Architect stops this.', null); end if;
  update api_allowances set stopped_at = now(), stopped_by = current_person_id() where id = p_id and stopped_at is null;
  perform write_audit('core.api.private.stop', 'Allowed', p_id::text); return jsonb_build_object('allowed', true);
end $$;

-- Everything the screen needs, for an architect, a person with a key of their own, or the head of an office who is asked
create function api_screen() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); arch boolean := _architect();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to your district first.'); end if;
  return jsonb_build_object('allowed', true, 'architect', arch, 'real', _api_real(),
    'district_on', coalesce((select district_on from api_access), false), 'people_on', coalesce((select people_on from api_access), false),
    'mine', (select jsonb_build_object('mode', mode, 'ends_on', ends_on) from api_people where person = me and ends_on >= current_date and exists (select 1 from api_access where people_on)),
    'stacks', (select coalesce(jsonb_agg(jsonb_build_object('app', c.app_id, 'name', c.name, 'mode', a.mode,
        'lists', (select coalesce(jsonb_agg(jsonb_build_object('list', f.feed, 'title', f.title, 'api', f.api, 'private', f.private) order by f.sort), '[]') from feeds f where f.app_id = c.app_id and f.api <> 'never'),
        'sheets', (select coalesce(jsonb_agg(k.title order by k.sort), '[]') from app_stack_imports i join import_kinds k on k.kind = i.kind and k.api_ok where i.stack = c.app_id)) order by c.sort), '[]')
      from stack_catalog c left join api_stacks a on a.app_id = c.app_id where c.status = 'live' and _app_on(c.app_id) and (arch or a.app_id is not null)),
    'people', case when arch then (select coalesce(jsonb_agg(jsonb_build_object('person', p.id, 'name', p.full_name, 'title', p.title, 'mode', a.mode, 'ends_on', a.ends_on) order by p.full_name), '[]') from api_people a join people p on p.id = a.person) end,
    'staff', case when arch then (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', full_name, 'title', title) order by full_name), '[]') from (select * from people where active and level between 1 and 5 and email is not null order by full_name limit 1000) p) end,
    'keys', (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'name', k.name, 'last4', k.last4, 'mine', k.person = me, 'district', k.person is null, 'person', p.full_name, 'made_at', k.made_at, 'ends_on', k.ends_on, 'cancelled_at', k.cancelled_at, 'last_used_at', k.last_used_at,
        'today', (select count(*) from api_calls c where c.key = k.id and c.at > now() - interval '1 day'),
        'stacks', (select coalesce(jsonb_agg(jsonb_build_object('app', s.app_id, 'name', c.name, 'mode', s.mode, 'lists', s.lists, 'agreed_by', g.full_name, 'agreed_at', s.agreed_at, 'declined_at', s.declined_at, 'asks_me', k.person is null and s.agreed_at is null and s.declined_at is null and _api_head_mine(s.app_id)) order by c.sort), '[]')
            from api_key_stacks s join stack_catalog c on c.app_id = s.app_id left join people g on g.id = s.agreed_by where s.key = k.id),
        'private', (select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'list', w.feed, 'title', f.title, 'fields', w.fields, 'system', w.system, 'reason', w.reason, 'ends_on', w.ends_on, 'by', b.full_name) order by w.allowed_at), '[]') from api_allowances w join feeds f on f.feed = w.feed left join people b on b.id = w.allowed_by where w.key = k.id and w.stopped_at is null and w.ends_on >= current_date))
        order by k.cancelled_at is not null, k.made_at desc), '[]')
      from api_keys k left join people p on p.id = k.person where arch or k.person = me or exists (select 1 from api_key_stacks s where s.key = k.id and k.person is null and _api_head(s.app_id, me))));
end $$;
create function api_key_calls(p_key uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('at', c.at, 'way', c.way, 'what', coalesce(f.title, k.title, c.what), 'rows', c.rows_, 'outcome', c.outcome, 'private', to_jsonb(c.private_columns)) order by c.at desc), '[]')
    from (select * from api_calls where key = p_key order by at desc limit 200) c left join feeds f on f.feed = c.what and c.way = 'read' left join import_kinds k on k.kind = c.what and c.way = 'write'
   where _architect() or exists (select 1 from api_keys x where x.id = p_key and x.person = current_person_id()) or exists (select 1 from api_key_stacks s where s.key = p_key and _api_head(s.app_id, current_person_id())) $$;

select _hand_functions_to_app();
do $do$ begin
  revoke all on function api_read(uuid, text, text, int, int), api_write(uuid, text, text, jsonb, boolean), api_about(uuid, text), _api_open(uuid, text, text, text), _api_close(bigint, int, text) from public, anon, authenticated;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function api_read(uuid, text, text, int, int), api_write(uuid, text, text, jsonb, boolean), api_about(uuid, text), _api_open(uuid, text, text, text), _api_close(bigint, int, text) to service_role; end if;
end $do$;
