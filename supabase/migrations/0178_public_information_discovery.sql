-- Public Information Stack, phase 5: discovery and connectors.
-- Work order docs/work-orders/2026-12-06-public-information.md (row 5); design docs/design/public-information.md.
--
--   * A search finds where records are. It never makes one. Every found item is a pointer to something a source
--     returned: its title, its date, who holds it, where it is. Nothing is collected, opened or copied in this phase,
--     and nothing a model wrote is stored here.
--   * Three kinds of source. Records inside K12 Stack, searched through the core by the person's own access. A
--     connector to an outside system, read-only, open only when the System Architect has turned it on and district
--     policy lists it with what it may read (ai.connectors). And the places a person searches: paper, a system with no
--     connector, a department.
--   * The coverage report lists every source a search should reach, whether it was searched, by whom and with what
--     words, or why it was not. A request is not closed as released, or as "no responsive information", while a source
--     is neither searched nor explained (decision D6). The report says what was searched. It does not say everything
--     was found.
--   * Microsoft 365 is built against a simulator. A simulator returns sample data, so it searches sample requests
--     only. A live connector is shown as unverified until a person records that it was proven against the district's
--     own tenant; none has been.
--   * Duplicates are marked, never dropped: the same message in two mailboxes is two records the district holds.
--     A person decides what to do with them in review.
--   * Results come back from the connector service through the service role only. A signed-in person cannot write a
--     found item.
-- Retention of search logs and found-item lists: UNVERIFIED — LEGAL REVIEW REQUIRED. They are kept with the request
-- file and fall under its hold.

-- ------------------------------------------------------------------ core: a records search any stack can answer
-- 0144's registry gains one kind. Core asks every stack that registered a search; each answers from its own tables,
-- under the caller's own access. Stacks still never call each other.
alter table core_providers drop constraint core_providers_kind_check;
alter table core_providers add constraint core_providers_kind_check check (kind in ('report_feed', 'audience', 'sync_import', 'records_search'));
create or replace function _provider_shape(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind
    when 'report_feed' then 'TABLE(record_type text, record_key text, source_ref text, data jsonb)'
    when 'audience'    then 'TABLE(person uuid, channel_hints jsonb)'
    when 'sync_import' then 'jsonb'
    when 'records_search' then 'TABLE(ref text, title text, kind text, at timestamp with time zone, held_by text, dup_key text, meta jsonb)' end
$$;

-- Core's own: the document store. Titles and kinds, not contents (nothing indexes what is inside a file).
-- p_args: {terms, from, to, limit}. Every word must appear. Any district staff member may see a filed document (0002).
create or replace function core_documents_search(p_args jsonb) returns table (ref text, title text, kind text, at timestamptz, held_by text, dup_key text, meta jsonb)
language sql stable security definer set search_path = public as $$
  select d.id::text, d.title, d.kind, d.created_at, p.full_name, 'sha256:' || d.sha256, jsonb_build_object('sha256', d.sha256, 'used_by', jsonb_array_length(d.links))
    from documents d left join people p on p.id = d.created_by
   where coalesce(current_level(), 0) between 1 and 5
     and (p_args ->> 'from' is null or d.created_at >= (p_args ->> 'from')::date)
     and (p_args ->> 'to' is null or d.created_at < (p_args ->> 'to')::date + 1)
     and not exists (select 1 from regexp_split_to_table(lower(trim(coalesce(p_args ->> 'terms', ''))), '\s+') w
                      where w <> '' and position(w in lower(d.title || ' ' || replace(d.kind, '_', ' '))) = 0)
   order by d.created_at desc, d.id
   limit least(coalesce((p_args ->> 'limit')::int, 200), 500) + 1
$$;
revoke all on function core_documents_search(jsonb) from public, anon, authenticated;
select _register_provider('records_search', 'core.documents', 'core', 'core_documents_search(jsonb)', 'Filed documents (titles, not contents)');

-- Every registered search, one after another. Server-side only: a stack calls it after its own authority check.
create or replace function records_search(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare p record; got jsonb; rows jsonb := '[]'; provs jsonb := '[]'; lim int := least(greatest(coalesce((p_args ->> 'limit')::int, 200), 1), 500);
begin
  if coalesce(current_level(), 0) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Only district staff search records.'); end if;
  for p in select * from core_providers where kind = 'records_search' order by key loop
    got := call_provider('records_search', p.key, coalesce(p_args, '{}') || jsonb_build_object('limit', lim));
    provs := provs || jsonb_build_object('key', p.key, 'label', p.label, 'module', p.module, 'found', least(jsonb_array_length(got), lim), 'more', jsonb_array_length(got) > lim);
    rows := rows || coalesce((select jsonb_agg(x || jsonb_build_object('provider', p.key) order by n) from jsonb_array_elements(got) with ordinality t(x, n) where n <= lim), '[]');
  end loop;
  return jsonb_build_object('allowed', true, 'providers', provs, 'rows', rows);
end $$;
revoke all on function records_search(jsonb) from public, anon, authenticated;

-- ------------------------------------------------------------------ the connectors the software knows (code: global)
create table pir_connector_kinds (
  key text primary key, name text not null, vendor text not null,
  parts jsonb not null,                                       -- [{key, label, reads}]: what it can search
  fields text[] not null, secrets text[] not null default '{}',
  status text not null check (status in ('simulator', 'coming_soon')),
  permissions text not null, note text not null, sort int not null
);
alter table pir_connector_kinds enable row level security;
create policy read_all on pir_connector_kinds for select to authenticated using (true);
grant select on pir_connector_kinds to authenticated;
insert into pir_connector_kinds (key, name, vendor, parts, fields, secrets, status, permissions, note, sort) values
  ('microsoft_365', 'Microsoft 365', 'Microsoft',
   '[{"key":"mail","label":"Mail","reads":"The mailboxes named on the search: sender, subject and body are searched; the subject, sender, date and mailbox come back. Attachments are searched only when asked by name."},
     {"key":"files","label":"Files","reads":"OneDrive and SharePoint files the application may read: the name, where it is, who last changed it and when come back."}]',
   '{tenant_id,client_id,region}', '{TOKEN_ENCRYPTION_KEY}', 'simulator',
   'Read only, application permissions granted by the tenant''s administrator: Mail.Read for the named mailboxes (GET /users/{id}/messages with $search; Microsoft lists Mail.ReadBasic.All as the least privileged for listing, and does not say whether it allows a search of the body) and Files.Read.All for file search (POST /search/query, entity type driveItem). Microsoft Graph pages read 2026-12-07 and 2026-12-08. Nothing is written to the tenant.',
   'Built against a simulator and not proven against a live tenant. A live connection is shown as unverified until a person records that it was proven against the district''s own tenant.', 1),
  ('google_workspace', 'Google Workspace', 'Google',
   '[{"key":"mail","label":"Mail","reads":"Not built."},{"key":"files","label":"Files","reads":"Not built."}]',
   '{}', '{}', 'coming_soon', 'Not built.', 'Listed because it is next after Microsoft 365 (decision P4). It cannot be turned on.', 2);

-- ------------------------------------------------------------------ the district's own
create table pir_connectors (
  id uuid primary key default gen_random_uuid(), kind text not null references pir_connector_kinds(key),
  status text not null default 'off' check (status in ('off', 'on')),
  mode text not null default 'simulator' check (mode in ('simulator', 'live')),
  config jsonb not null default '{}',                         -- public settings only; credentials are encrypted in connection_tokens by the service
  secret_names text[] not null default '{}',
  verified_at timestamptz, verified_by uuid references people(id), verified_note text,
  health text not null default 'Not checked' check (health in ('Not checked', 'Healthy', 'Failing')), health_at timestamptz, health_detail text,
  set_by uuid references people(id), set_at timestamptz not null default now(), sample boolean not null default false
);
create table pir_connector_checks (
  id bigserial primary key, connector uuid not null references pir_connectors(id), at timestamptz not null default now(),
  ok boolean not null, detail text, ms int, simulated boolean not null default false, asked_by uuid references people(id)
);
-- Places a person searches: paper, a system with no connector, a vendor's portal.
create table pir_sources (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) >= 3),
  holds text not null check (length(trim(holds)) >= 5),       -- what is kept there
  unit text,                                                  -- the department or campus that keeps it, if one does
  added_by uuid references people(id), added_at timestamptz not null default now(),
  retired_at timestamptz, retired_reason text, sample boolean not null default false
);
create table pir_searches (
  id uuid primary key default gen_random_uuid(), request uuid not null references pir_requests(id),
  origin text not null check (origin in ('k12', 'connector')), connector uuid references pir_connectors(id),
  part text not null check (part in ('records', 'mail', 'files')),
  terms text not null, date_from date, date_to date, custodians text[] not null default '{}',
  status text not null default 'Queued' check (status in ('Queued', 'Running', 'Done', 'Failed', 'Cancelled')),
  found int, added int, duplicates int, truncated boolean not null default false,
  searched jsonb not null default '[]',                       -- what each place answered: [{where, found, more, error}]
  detail text,                                                -- why it failed or was cancelled
  simulated boolean not null default false, unverified boolean not null default false,
  asked_by uuid not null references people(id), asked_at timestamptz not null default now(), started_at timestamptz, finished_at timestamptz,
  sample boolean not null default false,
  check ((origin = 'k12') = (connector is null)), check ((origin = 'k12') = (part = 'records'))
);
create table pir_found (
  id uuid primary key default gen_random_uuid(), request uuid not null references pir_requests(id), search uuid not null references pir_searches(id),
  source_key text not null,                                   -- 'k12:core.documents', 'microsoft_365:mail'
  ref text not null,                                          -- the source's own id for it
  title text not null, kind text, at timestamptz, held_by text, location text, size bigint,
  dup_key text, duplicate_of uuid references pir_found(id),
  meta jsonb not null default '{}', found_at timestamptz not null default clock_timestamp(), sample boolean not null default false
);
-- Why a source was not searched by the software: a person searched it, or it was left out for a stated reason.
create table pir_coverage_notes (
  id bigserial primary key, request uuid not null references pir_requests(id), source_ref text not null,
  decision text not null check (decision in ('Searched by a person', 'Not searched', 'Open again')),
  explanation text not null check (length(trim(explanation)) >= 10),
  by uuid not null references people(id), at timestamptz not null default now()
);
select _org_table(t) from unnest(array['pir_connectors', 'pir_connector_checks', 'pir_sources', 'pir_searches', 'pir_found', 'pir_coverage_notes']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['pir_sources', 'pir_searches', 'pir_found', 'pir_coverage_notes']::regclass[]) t;
create unique index pir_connectors_one on pir_connectors (org_id, kind);
create unique index pir_found_one on pir_found (org_id, request, source_key, ref);
create index on pir_found (request, dup_key) where dup_key is not null;
create index on pir_searches (request, asked_at);
create index on pir_coverage_notes (request, source_ref, id);
create index on pir_connector_checks (connector, id);
revoke select on pir_connectors, pir_connector_checks, pir_sources, pir_searches, pir_found, pir_coverage_notes from authenticated;
create trigger pir_found_only_grows before update or delete on pir_found for each row execute function _pir_history_only_grows();
create trigger pir_coverage_notes_only_grow before update or delete on pir_coverage_notes for each row execute function _pir_history_only_grows();
create trigger pir_connector_checks_only_grow before update or delete on pir_connector_checks for each row execute function _pir_history_only_grows();

alter table pir_events drop constraint pir_events_kind_check;
alter table pir_events add constraint pir_events_kind_check check (kind in ('Received', 'Original attached', 'Coordinator named', 'Details changed', 'Status changed', 'Note', 'Closed', 'Withdrawn', 'Reopened',
  'Entry corrected',
  'Made available', 'Certified a later date', 'No responsive information notice', 'Previous determination notice', 'Ruling requested', 'Requestor told of ruling request', 'Ruling submission sent',
  'Comments copied to requestor', 'Third party involved', 'Third party notified', 'AG asked for more', 'More sent to AG', 'AG decision received', 'Acted on AG decision', 'Clarification sent', 'Clarification answered',
  'Cost estimate sent', 'Cost estimate answered', 'Deposit required', 'Deposit received', 'Programming or manipulation needed', 'Programming extension noticed', 'Programming statement sent', 'Programming statement answered',
  'Department asked', 'Assignment changed', 'Assignment cancelled', 'Search certified', 'Certification sent back',
  'Search run', 'Search failed', 'Search cancelled', 'Source explained'));

insert into authority_rules (action, role_min, level_min, note, org_id)
select 'pir.sources', 'Manager', null, 'Public Information Manager and above keep the list of places a person searches', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'pir.sources');
update authority_rules set department = 'public_information_office' where action = 'pir.sources' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'public_information_office');

-- ------------------------------------------------------------------ helpers
-- Why a connector is closed for a kind of content, or nothing if it is open. Two keys: the Architect and district policy.
create or replace function _pir_connector_reasons(c pir_connectors, p_part text default null) returns text[] language plpgsql stable security definer set search_path = public as $$
declare pol jsonb := legal_value('ai.connectors'); k text := c.kind || '_discovery'; r text[] := '{}';
begin
  if c.id is null or c.status <> 'on' then r := array_append(r, 'The System Architect has not turned this connector on.'); end if;
  if pol is null or jsonb_typeof(pol) <> 'object' or not (pol ? k) then
    r := array_append(r, format('District policy does not list it (ai.connectors, as "%s"). Unlisted connectors are blocked.', k));
  elsif p_part is not null and not coalesce(pol -> k -> 'data' ? p_part, false) then
    r := array_append(r, format('District policy does not allow it to read %s (ai.connectors).', p_part));
  end if;
  return r;
end $$;

-- Every source a search of this request should reach, and where each stands.
create or replace function _pir_coverage(p_request uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with r as (select * from pir_requests where id = p_request),
  src as (
    select 'k12' ref, 'k12' kind, 'Records in K12 Stack' name,
           'Filed documents, by title. A stack''s own records are covered only where that stack has registered a search: ' ||
             coalesce((select string_agg(label, '; ' order by key) from core_providers where kind = 'records_search'), 'none') || '.' covers,
           null::uuid connector, 'records' part, true can_search, null::text why_not, 0 sort, null::timestamptz since
      from r
    union all
    select 'connector:' || c.id || ':' || (p ->> 'key'), 'connector', k.name || ': ' || lower(p ->> 'label') || case when c.mode = 'simulator' then ' (simulator)' else '' end, p ->> 'reads',
           c.id, p ->> 'key', cardinality(_pir_connector_reasons(c, p ->> 'key')) = 0, nullif(array_to_string(_pir_connector_reasons(c, p ->> 'key'), ' '), ''), 1, null
      from pir_connectors c join pir_connector_kinds k on k.key = c.kind cross join lateral jsonb_array_elements(k.parts) p cross join r
     where c.status = 'on' and (c.mode = 'live' or r.sample)
    union all
    select 'source:' || s.id, 'source', s.name, s.holds, null, null, false, 'A person searches this one. Record who searched it, or why it was not searched.', 2, null
      from pir_sources s cross join r where s.retired_at is null or exists (select 1 from pir_coverage_notes n where n.request = r.id and n.source_ref = 'source:' || s.id)
    union all
    select 'unit:' || x.id, 'unit', u.name, x.asked, null, null, false, null, 3, null
      from pir_assignments x join org_units u on u.id = x.unit where x.request = p_request and x.status <> 'Cancelled'
  ),
  st as (
    select s.*, sr.id search, sr.status search_status, sr.terms, sr.date_from, sr.date_to, sr.custodians, sr.found, sr.duplicates, sr.truncated, sr.simulated, sr.unverified, sr.detail search_detail,
           sr.asked_by search_by, coalesce(sr.finished_at, sr.asked_at) search_at,
           n.decision, n.explanation, n.by note_by, n.at note_at,
           a.status unit_status, a.due unit_due, ce.by cert_by, ce.at cert_at, ce.places cert_places, ce.found cert_found
      from src s
      left join lateral (select * from pir_searches q where q.request = p_request and s.kind in ('k12', 'connector') and q.part = s.part and q.connector is not distinct from s.connector and q.status <> 'Cancelled'
                          order by (q.status = 'Done') desc, q.asked_at desc limit 1) sr on true
      left join lateral (select * from pir_coverage_notes n where n.request = p_request and n.source_ref = s.ref order by n.id desc limit 1) n on true
      left join pir_assignments a on s.kind = 'unit' and a.id::text = substr(s.ref, 6)
      left join pir_certifications ce on ce.id = a.certification
  ),
  f as (
    select st.*, case
        when kind = 'unit' then case when unit_status = 'Certified' then 'Searched by a person' else 'Waiting for the department' end
        when search_status = 'Done' then 'Searched'
        when search_status in ('Queued', 'Running') then 'Search running'
        when decision in ('Searched by a person', 'Not searched') then decision
        when search_status = 'Failed' then 'Search failed'
        else 'Open' end state
      from st)
  select coalesce(jsonb_agg(jsonb_build_object('ref', ref, 'kind', kind, 'name', name, 'covers', covers, 'part', part, 'connector', connector, 'state', state,
      'open', state in ('Open', 'Search running', 'Search failed', 'Waiting for the department'),
      'can_search', can_search, 'why_not', why_not, 'search', search, 'terms', terms, 'date_from', date_from, 'date_to', date_to, 'custodians', to_jsonb(custodians),
      'found', found, 'duplicates', duplicates, 'truncated', coalesce(truncated, false), 'simulated', coalesce(simulated, false), 'unverified', coalesce(unverified, false), 'failed', search_detail,
      'explanation', case when kind = 'unit' then cert_places when state in ('Searched by a person', 'Not searched') then explanation end,
      'by', (select full_name from people where id = case when kind = 'unit' then cert_by when state in ('Searched', 'Search running', 'Search failed') then search_by when state in ('Searched by a person', 'Not searched') then note_by end),
      'at', case when kind = 'unit' then cert_at when state in ('Searched', 'Search running', 'Search failed') then search_at when state in ('Searched by a person', 'Not searched') then note_at end,
      'due', unit_due, 'reported', cert_found) order by sort, name, ref), '[]')
    from f
$$;

-- The search of a request in one line: the departments (phase 4) and now every source.
create or replace function _pir_search(p_request uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with c as (select x from jsonb_array_elements(_pir_coverage(p_request)) x),
       s as (select count(*) n, count(*) filter (where (x ->> 'open')::boolean) open_n, count(*) filter (where (x ->> 'open')::boolean and x ->> 'kind' <> 'unit') unexplained,
                    count(*) filter (where x ->> 'state' = 'Searched') searched, count(*) filter (where x ->> 'state' = 'Not searched') left_out,
                    count(*) filter (where (x ->> 'truncated')::boolean) truncated from c)
  select jsonb_build_object('asked', count(*) filter (where status <> 'Cancelled'), 'certified', count(*) filter (where status = 'Certified'), 'open', count(*) filter (where status = 'Assigned'),
    'overdue', count(*) filter (where status = 'Assigned' and due < _pir_today()),
    'sources', (select n from s), 'sources_open', (select open_n from s), 'sources_unexplained', (select unexplained from s), 'sources_searched', (select searched from s),
    'sources_left_out', (select left_out from s), 'truncated', (select truncated from s),
    'found', (select count(*) from pir_found f where f.request = p_request), 'duplicates', (select count(*) from pir_found f where f.request = p_request and f.duplicate_of is not null),
    'complete', (select open_n = 0 from s) and count(*) filter (where status = 'Certified') > 0,
    'gaps', (select count(*) from pir_assignments x join pir_certifications c on c.id = x.certification where x.request = p_request and x.status = 'Certified' and nullif(trim(coalesce(c.not_searched, '')), '') is not null))
    from pir_assignments where request = p_request
$$;

-- Keep what a source returned. The same item from the same source is kept once; an item whose content matches one
-- already found on this request is marked as its duplicate and kept.
create or replace function _pir_keep_found(q pir_searches, p_items jsonb, out added int, out dups int) language plpgsql security definer set search_path = public as $$
declare it jsonb; first uuid; got uuid; dk text;
begin
  added := 0; dups := 0;
  for it in select x from jsonb_array_elements(coalesce(p_items, '[]')) x loop
    continue when nullif(trim(coalesce(it ->> 'ref', '')), '') is null or nullif(trim(coalesce(it ->> 'source_key', '')), '') is null;
    dk := nullif(trim(coalesce(it ->> 'dup_key', '')), '');
    first := null;
    if dk is not null then select id into first from pir_found where request = q.request and dup_key = dk and not (source_key = it ->> 'source_key' and ref = it ->> 'ref') order by found_at, id limit 1; end if;
    insert into pir_found (request, search, source_key, ref, title, kind, at, held_by, location, size, dup_key, duplicate_of, meta, sample)
    values (q.request, q.id, left(it ->> 'source_key', 80), left(it ->> 'ref', 400), left(coalesce(nullif(trim(it ->> 'title'), ''), '(no title)'), 400), left(it ->> 'kind', 80),
            (it ->> 'at')::timestamptz, left(it ->> 'held_by', 200), left(it ->> 'location', 600), (it ->> 'size')::bigint, left(dk, 300), first, coalesce(it -> 'meta', '{}'), q.sample)
    on conflict (org_id, request, source_key, ref) do nothing returning id into got;
    if got is not null then added := added + 1; if first is not null then dups := dups + 1; end if; end if;
    got := null;
  end loop;
end $$;
revoke all on function _pir_connector_reasons(pir_connectors, text), _pir_coverage(uuid), _pir_keep_found(pir_searches, jsonb) from public, anon, authenticated;

-- ------------------------------------------------------------------ connectors
-- The System Architect turns a connector on or off and enters its public settings. Nothing else may.
create or replace function pir_save_connector(p_kind text, p_on boolean, p_mode text default 'simulator', p_config jsonb default '{}') returns jsonb language plpgsql security definer set search_path = public as $$
declare k pir_connector_kinds; key_ text; v jsonb; bad text[]; c pir_connectors;
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('pir.connector.set', 'Only the System Architect connects outside systems.', p_kind); end if;
  select * into k from pir_connector_kinds where key = p_kind;
  if k.key is null then return refuse('pir.connector.set', 'Unknown connector.'); end if;
  if k.status = 'coming_soon' then return refuse('pir.connector.set', format('%s is not built yet.', k.name)); end if;
  if coalesce(p_mode, '') not in ('simulator', 'live') then return refuse('pir.connector.set', 'Choose the simulator or the district''s own tenant.'); end if;
  if jsonb_typeof(coalesce(p_config, '{}')) <> 'object' then return refuse('pir.connector.set', 'Settings must be an object.'); end if;
  bad := array(select j.key from jsonb_each(coalesce(p_config, '{}')) j where not (j.key = any (k.fields)));
  if cardinality(bad) > 0 then return refuse('pir.connector.set', format('Not a setting for this connector: %s. Credentials are entered separately and kept encrypted (docs/security.md).', array_to_string(bad, ', '))); end if;
  for key_, v in select j.key, j.value from jsonb_each(coalesce(p_config, '{}')) j loop
    if jsonb_typeof(v) <> 'string' or (v #>> '{}') ~* '(-----BEGIN|secret|password|eyJhbGci)' or length(v #>> '{}') > 120 then
      return refuse('pir.connector.set', format('"%s" does not look like a public setting. A client secret is never entered here.', key_)); end if;
  end loop;
  if p_on and p_mode = 'live' and (nullif(p_config ->> 'tenant_id', '') is null or nullif(p_config ->> 'client_id', '') is null) then
    return refuse('pir.connector.set', 'A live connection needs the tenant id and the application (client) id.'); end if;
  insert into pir_connectors (kind, status, mode, config, secret_names, set_by)
  values (p_kind, case when p_on then 'on' else 'off' end, p_mode, coalesce(p_config, '{}'), k.secrets, current_person_id())
  on conflict (org_id, kind) do update set status = excluded.status, config = excluded.config, set_by = excluded.set_by, set_at = now(), mode = excluded.mode,
    -- a different tenant, application or mode is a different connection: what was proven and checked no longer stands
    verified_at = case when pir_connectors.mode = excluded.mode and pir_connectors.config = excluded.config then pir_connectors.verified_at end,
    verified_by = case when pir_connectors.mode = excluded.mode and pir_connectors.config = excluded.config then pir_connectors.verified_by end,
    verified_note = case when pir_connectors.mode = excluded.mode and pir_connectors.config = excluded.config then pir_connectors.verified_note end,
    health = case when pir_connectors.mode = excluded.mode and pir_connectors.config = excluded.config then pir_connectors.health else 'Not checked' end,
    health_at = case when pir_connectors.mode = excluded.mode and pir_connectors.config = excluded.config then pir_connectors.health_at end,
    health_detail = case when pir_connectors.mode = excluded.mode and pir_connectors.config = excluded.config then pir_connectors.health_detail end
  returning * into c;
  perform _publish('core.connection.changed', jsonb_build_object('kind', 'pir:' || p_kind, 'on', p_on), null);
  perform write_audit('pir.connector.set', 'Allowed', format('%s %s (%s)', p_kind, case when p_on then 'on' else 'off' end, p_mode));
  return jsonb_build_object('allowed', true, 'id', c.id);
end $$;

-- A person records that a live connector was proven against the district's own tenant. Never automatic.
create or replace function pir_verify_connector(p_id uuid, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c pir_connectors; last pir_connector_checks;
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('pir.connector.set', 'Only the System Architect records that a connector was proven.'); end if;
  select * into c from pir_connectors where id = p_id;
  if c.id is null then return refuse('pir.connector.set', 'No such connector.'); end if;
  if c.mode <> 'live' then return refuse('pir.connector.set', 'A simulator is never verified. It returns sample data.'); end if;
  select * into last from pir_connector_checks where connector = p_id order by id desc limit 1;
  if last.id is null or not last.ok or last.simulated then return refuse('pir.connector.set', 'Its last check against the tenant did not pass. Check it first.'); end if;
  if length(trim(coalesce(p_note, ''))) < 20 then return refuse('pir.connector.set', 'Say how it was proven: what was searched for, in which mailbox or site, and what a person confirmed came back.'); end if;
  update pir_connectors set verified_at = now(), verified_by = current_person_id(), verified_note = trim(p_note) where id = p_id;
  perform write_audit('pir.connector.verify', 'Allowed', format('%s: %s', c.kind, left(trim(p_note), 200)));
  return jsonb_build_object('allowed', true);
end $$;

-- For the connector service, as the signed-in person: may this person ask it to check this connector?
create or replace function pir_connector_ask(p_connector uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c pir_connectors;
begin
  if not (_pir_can('pir.view') or coalesce(current_level(), 0) = 6) then return jsonb_build_object('allowed', false, 'reason', 'Only the Public Information Office and the System Architect check connectors.'); end if;
  select * into c from pir_connectors where id = p_connector;
  if c.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such connector.'); end if;
  if c.status <> 'on' then return jsonb_build_object('allowed', false, 'reason', 'This connector is off.'); end if;
  return jsonb_build_object('allowed', true, 'org', current_org(), 'person', current_person_id(), 'connector', c.id, 'kind', c.kind, 'mode', c.mode, 'config', c.config,
                            'owner', c.set_by, 'credential', 'pir:' || c.kind, 'architect', coalesce(current_level(), 0) = 6);
end $$;

-- The service reports a check. Service role only.
create or replace function pir_connector_checked(p_org uuid, p_connector uuid, p_ok boolean, p_detail text default null, p_ms int default null, p_by uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare c pir_connectors;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into c from pir_connectors where id = p_connector;
  if c.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such connector.'); end if;
  insert into pir_connector_checks (connector, ok, detail, ms, simulated, asked_by) values (p_connector, coalesce(p_ok, false), left(p_detail, 500), p_ms, c.mode = 'simulator', p_by);
  update pir_connectors set health = case when coalesce(p_ok, false) then 'Healthy' else 'Failing' end, health_at = now(), health_detail = left(p_detail, 500) where id = p_connector;
  return jsonb_build_object('allowed', true, 'health', case when coalesce(p_ok, false) then 'Healthy' else 'Failing' end);
end $$;
revoke all on function pir_connector_checked(uuid, uuid, boolean, text, int, uuid) from public, anon, authenticated;

-- The Connectors screen.
create or replace function pir_connectors_state() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'architect', coalesce(current_level(), 0) = 6, 'can_sources', _pir_can('pir.sources'), 'today', _pir_today(),
    'policy_key', 'ai.connectors',
    'connectors', (select coalesce(jsonb_agg(jsonb_build_object('kind', k.key, 'name', k.name, 'vendor', k.vendor, 'kind_status', k.status, 'parts', k.parts, 'fields', to_jsonb(k.fields),
        'permissions', k.permissions, 'note', k.note, 'id', c.id, 'status', coalesce(c.status, 'off'), 'mode', coalesce(c.mode, 'simulator'), 'config', coalesce(c.config, '{}'),
        'policy_name', k.key || '_discovery',
        'reasons', case when c.id is null then '[]'::jsonb else to_jsonb(_pir_connector_reasons(c, null)) end,
        'part_reasons', case when c.id is null then '{}'::jsonb else (select jsonb_object_agg(p ->> 'key', to_jsonb(_pir_connector_reasons(c, p ->> 'key'))) from jsonb_array_elements(k.parts) p) end,
        'verified_at', c.verified_at, 'verified_by', (select full_name from people where id = c.verified_by), 'verified_note', c.verified_note,
        'health', case when coalesce(c.status, 'off') = 'off' then 'Off' else c.health end, 'health_at', c.health_at, 'health_detail', c.health_detail,
        'health_age', case when c.health_at is not null then _pir_today() - (c.health_at at time zone _pir_tz())::date end,
        'set_by', (select full_name from people where id = c.set_by), 'set_at', c.set_at, 'sample', coalesce(c.sample, false),
        'searches', (select count(*) from pir_searches q where q.connector = c.id and q.status = 'Done'),
        'failed', (select count(*) from pir_searches q where q.connector = c.id and q.status = 'Failed'),
        'checks', (select coalesce(jsonb_agg(jsonb_build_object('at', h.at, 'ok', h.ok, 'detail', h.detail, 'ms', h.ms, 'simulated', h.simulated, 'by', (select full_name from people where id = h.asked_by)) order by h.id desc), '[]')
                     from (select * from pir_connector_checks h where h.connector = c.id order by h.id desc limit 8) h)) order by k.sort), '[]')
      from pir_connector_kinds k left join pir_connectors c on c.kind = k.key),
    'k12', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'label', label, 'module', module) order by key), '[]') from core_providers where kind = 'records_search'),
    'sources', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'holds', s.holds, 'unit', s.unit, 'unit_name', u.name, 'retired_at', s.retired_at, 'retired_reason', s.retired_reason,
        'sample', s.sample, 'added_by', (select full_name from people where id = s.added_by), 'added_at', s.added_at) order by (s.retired_at is not null), s.name), '[]')
      from pir_sources s left join org_units u on u.id = s.unit),
    'units', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name) order by (u.kind = 'campus'), u.name), '[]') from org_units u where u.kind in ('department', 'campus')))
   where _pir_can_view() or coalesce(current_level(), 0) = 6
$$;

-- ------------------------------------------------------------------ the places a person searches
create or replace function pir_save_source(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.sources', 'public_information_office'); f jsonb := coalesce(p_fields, '{}'); s pir_sources; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(f ->> 'name', ''))) < 3 then return refuse('pir.sources', 'Name the place: "Personnel files, HR vault".'); end if;
  if length(trim(coalesce(f ->> 'holds', ''))) < 5 then return refuse('pir.sources', 'Say what is kept there.'); end if;
  if nullif(f ->> 'unit', '') is not null and not exists (select 1 from org_units where id = f ->> 'unit' and kind in ('department', 'campus')) then return refuse('pir.sources', 'Choose a department or a campus, or leave it blank.'); end if;
  if p_id is null then
    insert into pir_sources (name, holds, unit, added_by) values (trim(f ->> 'name'), trim(f ->> 'holds'), nullif(f ->> 'unit', ''), current_person_id()) returning id into id_;
  else
    select * into s from pir_sources where id = p_id;
    if s.id is null then return refuse('pir.sources', 'No such place.'); end if;
    if s.retired_at is not null then return refuse('pir.sources', 'This place is no longer used. Add it again if it is.'); end if;
    update pir_sources set name = trim(f ->> 'name'), holds = trim(f ->> 'holds'), unit = nullif(f ->> 'unit', '') where id = p_id;
    id_ := p_id;
  end if;
  perform write_audit('pir.sources', 'Allowed', trim(f ->> 'name'));
  return a || jsonb_build_object('id', id_);
end $$;
-- A place is never deleted: searches already recorded against it keep their meaning.
create or replace function pir_retire_source(p_id uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.sources', 'public_information_office'); s pir_sources;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from pir_sources where id = p_id;
  if s.id is null or s.retired_at is not null then return refuse('pir.sources', 'No such place in use.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then return refuse('pir.sources', 'Say why it is no longer searched: emptied, moved, replaced by what.'); end if;
  update pir_sources set retired_at = now(), retired_reason = trim(p_reason) where id = p_id;
  perform write_audit('pir.sources', 'Allowed', format('Retired %s: %s', s.name, trim(p_reason)));
  return a;
end $$;

-- ------------------------------------------------------------------ searching
create or replace function _pir_search_why(p_request uuid, p_terms text, p_from date, p_to date) returns text language sql stable security definer set search_path = public as $$
  select case
    when r.id is null then 'No such request.'
    when r.status in ('Closed', 'Withdrawn') then format('%s is %s. Reopen it to search again.', r.tracking_no, lower(r.status))
    when length(regexp_replace(coalesce(p_terms, ''), '\s', '', 'g')) < 3 then 'Give the words to search for: at least three letters.'
    when length(p_terms) > 300 then 'Keep the words under 300 characters. Run a second search for more.'
    when p_from is not null and p_to is not null and p_to < p_from then 'The last date is before the first.' end
    from (select 1) x left join pir_requests r on r.id = p_request
$$;
revoke all on function _pir_search_why(uuid, text, date, date) from public, anon, authenticated;

-- Search the records inside K12 Stack, now, as the person asking.
create or replace function pir_search_records(p_request uuid, p_terms text, p_from date default null, p_to date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); r pir_requests; why text; res jsonb; q pir_searches; n int; d int; more boolean;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _pir_search_why(p_request, p_terms, p_from, p_to);
  if why is not null then return refuse('pir.manage', why); end if;
  select * into r from pir_requests where id = p_request;
  res := records_search(jsonb_build_object('terms', trim(p_terms), 'from', p_from, 'to', p_to, 'limit', 200));
  if not (res ->> 'allowed')::boolean then return refuse('pir.manage', res ->> 'reason'); end if;
  more := exists (select 1 from jsonb_array_elements(res -> 'providers') p where (p ->> 'more')::boolean);
  insert into pir_searches (request, origin, part, terms, date_from, date_to, status, truncated, asked_by, started_at, finished_at, sample,
                            searched)
  values (p_request, 'k12', 'records', trim(p_terms), p_from, p_to, 'Done', more, current_person_id(), now(), now(), r.sample,
          (select coalesce(jsonb_agg(jsonb_build_object('where', p ->> 'label', 'found', (p ->> 'found')::int, 'more', (p ->> 'more')::boolean)), '[]') from jsonb_array_elements(res -> 'providers') p))
  returning * into q;
  -- the request's own original is not a record found by searching for it
  select added, dups into n, d from _pir_keep_found(q, (select coalesce(jsonb_agg(jsonb_build_object('source_key', 'k12:' || (x ->> 'provider'), 'ref', x ->> 'ref', 'title', x ->> 'title', 'kind', x ->> 'kind',
      'at', x ->> 'at', 'held_by', x ->> 'held_by', 'dup_key', x ->> 'dup_key', 'meta', x -> 'meta')), '[]') from jsonb_array_elements(res -> 'rows') x where x ->> 'ref' is distinct from r.original_document::text));
  update pir_searches set found = (select count(*) from jsonb_array_elements(res -> 'rows') x where x ->> 'ref' is distinct from r.original_document::text), added = n, duplicates = d where id = q.id returning * into q;
  perform _pir_log(p_request, 'Search run', format('Records in K12 Stack searched for "%s"%s: %s found, %s new to this request%s.', q.terms,
      case when p_from is not null or p_to is not null then format(' (%s to %s)', coalesce(to_char(p_from, 'FMMonth FMDD, YYYY'), 'any date'), coalesce(to_char(p_to, 'FMMonth FMDD, YYYY'), 'any date')) else '' end,
      q.found, n, case when more then '. More matched than were listed; narrow the words or the dates' else '' end), jsonb_build_object('search', q.id));
  if r.status = 'Received' then update pir_requests set status = 'In progress', updated_at = now() where id = p_request; end if;
  perform write_audit('pir.manage', 'Allowed', format('%s: searched K12 Stack', r.tracking_no));
  return a || jsonb_build_object('id', q.id, 'found', q.found, 'added', n, 'duplicates', d, 'truncated', more);
end $$;

-- Ask a connector to search. The search waits for the connector service, which runs it and reports back.
create or replace function pir_queue_search(p_request uuid, p_connector uuid, p_part text, p_terms text, p_from date default null, p_to date default null, p_custodians text[] default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); r pir_requests; why text; c pir_connectors; rs text[]; cust text[]; sid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _pir_search_why(p_request, p_terms, p_from, p_to);
  if why is not null then return refuse('pir.manage', why); end if;
  select * into r from pir_requests where id = p_request;
  select * into c from pir_connectors where id = p_connector;
  if c.id is null then return refuse('pir.manage', 'No such connector.'); end if;
  if not exists (select 1 from pir_connector_kinds k, jsonb_array_elements(k.parts) p where k.key = c.kind and p ->> 'key' = p_part) then return refuse('pir.manage', 'This connector does not search that.'); end if;
  rs := _pir_connector_reasons(c, p_part);
  if cardinality(rs) > 0 then return refuse('pir.manage', array_to_string(rs, ' ')); end if;
  -- a simulator answers with sample data: it is never run on a real request
  if c.mode = 'simulator' and not r.sample then return refuse('pir.manage', 'The simulator returns sample data. It searches sample requests only, never a real one.'); end if;
  cust := array(select distinct lower(trim(x)) from unnest(coalesce(p_custodians, '{}')) x where trim(x) <> '' order by 1);
  if p_part = 'mail' then
    if cardinality(cust) = 0 then return refuse('pir.manage', 'Name the mailboxes to search, by email address. Mail is searched one mailbox at a time.'); end if;
    if cardinality(cust) > 50 then return refuse('pir.manage', 'Name 50 mailboxes or fewer on one search.'); end if;
    if exists (select 1 from unnest(cust) x where x !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then return refuse('pir.manage', 'Each mailbox is an email address.'); end if;
  end if;
  if exists (select 1 from pir_searches q where q.request = p_request and q.connector = p_connector and q.part = p_part and q.status in ('Queued', 'Running')) then
    return refuse('pir.manage', 'A search of this source is already waiting on this request. Let it finish, or cancel it.'); end if;
  insert into pir_searches (request, origin, connector, part, terms, date_from, date_to, custodians, simulated, unverified, asked_by, sample)
  values (p_request, 'connector', p_connector, p_part, trim(p_terms), p_from, p_to, cust, c.mode = 'simulator', c.mode = 'live' and c.verified_at is null, current_person_id(), r.sample) returning id into sid;
  if r.status = 'Received' then update pir_requests set status = 'In progress', updated_at = now() where id = p_request; end if;
  perform write_audit('pir.manage', 'Allowed', format('%s: asked %s to search %s', r.tracking_no, c.kind, p_part));
  return a || jsonb_build_object('id', sid);
end $$;

-- The connector service, as the person who asked or another in the office, takes a waiting search and gets its plan.
create or replace function pir_search_claim(p_search uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); q pir_searches; c pir_connectors; rs text[];
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into q from pir_searches where id = p_search for update;
  if q.id is null or q.origin <> 'connector' then return refuse('pir.manage', 'No such connector search.'); end if;
  if q.status <> 'Queued' then return refuse('pir.manage', format('This search is %s.', lower(q.status))); end if;
  select * into c from pir_connectors where id = q.connector;
  rs := _pir_connector_reasons(c, q.part);
  if cardinality(rs) > 0 or (c.mode = 'simulator') <> q.simulated then
    update pir_searches set status = 'Failed', finished_at = now(), detail = coalesce(nullif(array_to_string(rs, ' '), ''), 'The connector changed after this search was asked for. Ask again.') where id = p_search;
    return refuse('pir.manage', coalesce(nullif(array_to_string(rs, ' '), ''), 'The connector changed after this search was asked for. Ask again.'));
  end if;
  update pir_searches set status = 'Running', started_at = now() where id = p_search;
  return jsonb_build_object('allowed', true, 'org', current_org(), 'search', q.id, 'connector', c.id, 'kind', c.kind, 'mode', c.mode, 'config', c.config, 'owner', c.set_by, 'credential', 'pir:' || c.kind,
    'plan', jsonb_build_object('part', q.part, 'terms', q.terms, 'from', q.date_from, 'to', q.date_to, 'custodians', to_jsonb(q.custodians)));
end $$;

-- The connector service reports what the source returned, or that it failed. Service role only.
-- p_payload: {ok, error, truncated, searched: [{where, found, more, error}], items: [{ref, title, kind, at, held_by, location, size, dup_key, meta}]}
create or replace function pir_search_finish(p_org uuid, p_search uuid, p_payload jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare q pir_searches; c pir_connectors; r pir_requests; p jsonb := coalesce(p_payload, '{}'); n int; d int; total int; part_fail boolean; nm text;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into q from pir_searches where id = p_search for update;
  if q.id is null or q.origin <> 'connector' then return jsonb_build_object('allowed', false, 'reason', 'No such connector search.'); end if;
  if q.status <> 'Running' then return jsonb_build_object('allowed', false, 'reason', format('This search is %s.', lower(q.status))); end if;
  select * into c from pir_connectors where id = q.connector;
  select * into r from pir_requests where id = q.request;
  nm := (select k.name from pir_connector_kinds k where k.key = c.kind) || ' ' || q.part || case when q.simulated then ' (simulator)' else '' end;
  if jsonb_typeof(coalesce(p -> 'items', '[]')) <> 'array' or jsonb_array_length(coalesce(p -> 'items', '[]')) > 5000 then p := jsonb_build_object('ok', false, 'error', 'The connector sent back something this system does not read.'); end if;
  -- one mailbox that could not be read makes the search a failure: a partial answer is not shown as a search
  part_fail := exists (select 1 from jsonb_array_elements(coalesce(p -> 'searched', '[]')) s where nullif(s ->> 'error', '') is not null);
  if not coalesce((p ->> 'ok')::boolean, false) or part_fail then
    update pir_searches set status = 'Failed', finished_at = now(), searched = coalesce(p -> 'searched', '[]'),
      detail = left(coalesce(nullif(p ->> 'error', ''), (select string_agg((s ->> 'where') || ': ' || (s ->> 'error'), '; ') from jsonb_array_elements(p -> 'searched') s where nullif(s ->> 'error', '') is not null), 'The connector did not say why.'), 800) where id = p_search returning * into q;
    update pir_connectors set health = 'Failing', health_at = now(), health_detail = left(q.detail, 500) where id = c.id;
    insert into pir_events (request, kind, detail, data, by) values (q.request, 'Search failed', format('%s could not be searched: %s Nothing from it was kept.', nm, q.detail), jsonb_build_object('search', q.id), q.asked_by);
    return jsonb_build_object('allowed', true, 'status', 'Failed');
  end if;
  total := jsonb_array_length(coalesce(p -> 'items', '[]'));
  select added, dups into n, d from _pir_keep_found(q, (select coalesce(jsonb_agg(x || jsonb_build_object('source_key', c.kind || ':' || q.part)), '[]') from jsonb_array_elements(coalesce(p -> 'items', '[]')) x));
  update pir_searches set status = 'Done', finished_at = now(), found = total, added = n, duplicates = d, truncated = coalesce((p ->> 'truncated')::boolean, false), searched = coalesce(p -> 'searched', '[]') where id = p_search returning * into q;
  update pir_connectors set health = 'Healthy', health_at = now(), health_detail = 'Answered a search.' where id = c.id;
  insert into pir_events (request, kind, detail, data, by) values (q.request, 'Search run', format('%s searched for "%s"%s: %s found, %s new to this request, %s of them a copy of something already found%s%s.', nm, q.terms,
      case when cardinality(q.custodians) > 0 then format(' in %s', case when cardinality(q.custodians) = 1 then '1 mailbox' else cardinality(q.custodians) || ' mailboxes' end) else '' end, total, n, d,
      case when q.truncated then '. The source held more than it returned; narrow the words or the dates' else '' end,
      case when q.unverified then '. This connector has not been proven against the district''s tenant' else '' end), jsonb_build_object('search', q.id), q.asked_by);
  return jsonb_build_object('allowed', true, 'status', 'Done', 'found', total, 'added', n, 'duplicates', d);
end $$;
revoke all on function pir_search_finish(uuid, uuid, jsonb) from public, anon, authenticated;

-- A search that is waiting or stuck is cancelled with a reason, so the source shows as open again.
create or replace function pir_cancel_search(p_search uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); q pir_searches;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into q from pir_searches where id = p_search;
  if q.id is null then return refuse('pir.manage', 'No such search.'); end if;
  if q.status not in ('Queued', 'Running') then return refuse('pir.manage', format('This search is %s. What it found stays with the request.', lower(q.status))); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('pir.manage', 'Say why it is cancelled.'); end if;
  update pir_searches set status = 'Cancelled', finished_at = now(), detail = trim(p_reason) where id = p_search;
  perform _pir_log(q.request, 'Search cancelled', format('A search for "%s" was cancelled before it answered. %s', q.terms, trim(p_reason)), jsonb_build_object('search', q.id));
  return a;
end $$;

-- Say that a person searched a source, or why it was not searched. One explanation can cover several sources.
create or replace function pir_explain_sources(p_request uuid, p_refs text[], p_decision text, p_explanation text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); r pir_requests; cov jsonb; ref_ text; s jsonb; names text[] := '{}';
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from pir_requests where id = p_request;
  if r.id is null then return refuse('pir.manage', 'No such request.'); end if;
  if r.status in ('Closed', 'Withdrawn') then return refuse('pir.manage', format('%s is %s.', r.tracking_no, lower(r.status))); end if;
  if coalesce(p_decision, '') not in ('Searched by a person', 'Not searched', 'Open again') then return refuse('pir.manage', 'Say whether a person searched it, or that it was not searched.'); end if;
  if length(trim(coalesce(p_explanation, ''))) < 10 then return refuse('pir.manage',
    case p_decision when 'Searched by a person' then 'Say who searched it, how and when.' when 'Not searched' then 'Say why it was not searched. This is kept with the request and shown in its coverage report.' else 'Say why it is open again.' end); end if;
  if cardinality(coalesce(p_refs, '{}')) = 0 then return refuse('pir.manage', 'Choose at least one source.'); end if;
  cov := _pir_coverage(p_request);
  foreach ref_ in array p_refs loop
    select x into s from jsonb_array_elements(cov) x where x ->> 'ref' = ref_;
    if s is null then return refuse('pir.manage', 'That is not a source on this request.'); end if;
    if s ->> 'kind' = 'unit' then return refuse('pir.manage', format('%s answers for itself: it certifies its own search. Cancel the assignment if it is not needed.', s ->> 'name')); end if;
    if s ->> 'state' = 'Searched' and p_decision <> 'Open again' then return refuse('pir.manage', format('%s was searched. Its search stands.', s ->> 'name')); end if;
    insert into pir_coverage_notes (request, source_ref, decision, explanation, by) values (p_request, ref_, p_decision, trim(p_explanation), current_person_id());
    names := array_append(names, s ->> 'name');
  end loop;
  perform _pir_log(p_request, 'Source explained', format('%s: %s. %s', array_to_string(names, '; '), lower(p_decision), trim(p_explanation)), jsonb_build_object('refs', to_jsonb(p_refs), 'decision', p_decision));
  perform write_audit('pir.manage', 'Allowed', format('%s: %s %s', r.tracking_no, lower(p_decision), array_to_string(names, '; ')));
  return a;
end $$;

-- ------------------------------------------------------------------ closing rests on the coverage report
do $$ declare d text; begin
  d := pg_get_functiondef('pir_set_status(uuid, text, text, text)'::regprocedure);
  d := replace(d, $x$    update pir_requests set status = 'Closed', close_reason = p_reason$x$,
$x$    if p_reason in ('Released in full', 'Released in part', 'No responsive information') then
      select count(*), string_agg(c ->> 'name', '; ' order by c ->> 'name') into n, waiting from jsonb_array_elements(_pir_coverage(p_id)) c where (c ->> 'open')::boolean and c ->> 'kind' <> 'unit';
      if n > 0 then return refuse(act, format('The search is not complete: %s neither searched nor explained (%s). Search it, or record on the Discovery screen why it was not searched.', case when n = 1 then '1 source is' else n || ' sources are' end, waiting)); end if;
    end if;
    update pir_requests set status = 'Closed', close_reason = p_reason$x$);
  if position('neither searched nor explained' in d) = 0 then raise exception 'pir_set_status did not take the coverage check'; end if;
  execute d;
  d := pg_get_functiondef('pir_overview()'::regprocedure);
  d := replace(d, $x$'searches_open',$x$, $x$'sources_open', (select count(*) from o where (_pir_search(o.id) ->> 'sources_unexplained')::int > 0),
        'connectors_failing', (select count(*) from pir_connectors c where c.status = 'on' and c.health = 'Failing'),
        'searches_open',$x$);
  if position('sources_open' in d) = 0 then raise exception 'pir_overview did not take the sources count'; end if;
  execute d;
end $$;

-- ------------------------------------------------------------------ reads
-- The Discovery screen for one request: its coverage report, its searches and what they found.
create or replace function pir_discovery(p_request uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('allowed', true, 'can_manage', _pir_can('pir.manage'), 'today', _pir_today(),
      'request', jsonb_build_object('id', r.id, 'tracking_no', r.tracking_no, 'status', r.status, 'summary', coalesce(r.summary, left(regexp_replace(r.request_text, '\s+', ' ', 'g'), 200)),
          'request_text', r.request_text, 'date_from', r.date_from, 'date_to', r.date_to, 'sample', r.sample),
      'says', 'This lists where the district looked, with what words, and what each place returned. It does not say that everything was found, and it is not legal advice.',
      'search', _pir_search(r.id), 'coverage', _pir_coverage(r.id),
      'connectors', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', k.name, 'mode', c.mode, 'verified', c.verified_at is not null, 'health', c.health,
            'parts', (select jsonb_agg(p || jsonb_build_object('reasons', to_jsonb(_pir_connector_reasons(c, p ->> 'key')))) from jsonb_array_elements(k.parts) p)) order by k.sort), '[]')
          from pir_connectors c join pir_connector_kinds k on k.key = c.kind where c.status = 'on' and (c.mode = 'live' or r.sample)),
      'searches', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'origin', q.origin, 'part', q.part, 'status', q.status, 'terms', q.terms, 'date_from', q.date_from, 'date_to', q.date_to,
            'name', case when q.origin = 'k12' then 'Records in K12 Stack' else (select k.name || ': ' || q.part from pir_connectors c join pir_connector_kinds k on k.key = c.kind where c.id = q.connector) end,
            'custodians', to_jsonb(q.custodians), 'found', q.found, 'added', q.added, 'duplicates', q.duplicates, 'truncated', q.truncated, 'searched', q.searched, 'detail', q.detail,
            'simulated', q.simulated, 'unverified', q.unverified, 'by', p.full_name, 'at', q.asked_at, 'finished_at', q.finished_at) order by q.asked_at desc, q.id), '[]')
          from pir_searches q left join people p on p.id = q.asked_by where q.request = r.id),
      'found_by_source', (select coalesce(jsonb_agg(jsonb_build_object('source', s, 'n', n, 'duplicates', d) order by s), '[]')
          from (select source_key s, count(*) n, count(*) filter (where duplicate_of is not null) d from pir_found f where f.request = r.id group by 1) x),
      'found_shown', 500,
      'found', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'source', f.source_key, 'title', f.title, 'kind', f.kind, 'at', f.at, 'held_by', f.held_by, 'location', f.location, 'size', f.size,
            'duplicate_of', f.duplicate_of, 'copies', (select count(*) from pir_found g where g.duplicate_of = f.id), 'search', f.search, 'sample', f.sample,
            'from', f.meta ->> 'from', 'attachments', (f.meta ->> 'has_attachments')::boolean) order by f.at desc nulls last, f.found_at, f.id), '[]')
          from (select * from pir_found f where f.request = r.id order by f.at desc nulls last, f.found_at, f.id limit 500) f))
    from pir_requests r where r.id = p_request),
    jsonb_build_object('allowed', false, 'reason', 'No such request.'))
   where _pir_can_view()
$$;

-- The Discovery screen: every open request and how far its search has got.
create or replace function pir_discovery_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with o as (select r.*, _pir_search(r.id) s, _pir_next_date(r) nxt from pir_requests r where r.status in ('Received', 'In progress', 'Awaiting requestor'))
  select jsonb_build_object('allowed', true, 'can_manage', _pir_can('pir.manage'), 'today', _pir_today(),
    'says', 'A search finds where records are. It does not collect them and it does not decide what is responsive.',
    'counts', jsonb_build_object('open', (select count(*) from o), 'not_started', (select count(*) from o where (s ->> 'sources_searched')::int = 0 and (s ->> 'certified')::int = 0),
        'unexplained', (select count(*) from o where (s ->> 'sources_unexplained')::int > 0), 'covered', (select count(*) from o where (s ->> 'sources_open')::int = 0),
        'running', (select count(*) from pir_searches q join o on o.id = q.request where q.status in ('Queued', 'Running')),
        'failed', (select count(*) from pir_searches q join o on o.id = q.request where q.status = 'Failed' and not exists (select 1 from pir_searches z where z.request = q.request and z.part = q.part and z.connector is not distinct from q.connector and z.asked_at > q.asked_at and z.status <> 'Cancelled')),
        'found', (select coalesce(sum((s ->> 'found')::int), 0) from o)),
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'tracking_no', o.tracking_no, 'status', o.status, 'summary', coalesce(o.summary, left(regexp_replace(o.request_text, '\s+', ' ', 'g'), 110)),
          'sources', (s ->> 'sources')::int, 'open', (s ->> 'sources_open')::int, 'unexplained', (s ->> 'sources_unexplained')::int, 'found', (s ->> 'found')::int, 'duplicates', (s ->> 'duplicates')::int,
          'next_date', o.nxt, 'sample', o.sample,
          'last_search', (select max(coalesce(q.finished_at, q.asked_at)) from pir_searches q where q.request = o.id and q.status = 'Done')) order by o.nxt nulls last, o.tracking_no), '[]') from o),
    'recent', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'request', q.request, 'tracking_no', r.tracking_no, 'status', q.status, 'terms', q.terms, 'found', q.found, 'at', q.asked_at, 'by', p.full_name,
          'simulated', q.simulated,
          'name', case when q.origin = 'k12' then 'Records in K12 Stack' else (select k.name || ': ' || q.part from pir_connectors c join pir_connector_kinds k on k.key = c.kind where c.id = q.connector) end) order by q.asked_at desc), '[]')
        from (select * from pir_searches order by asked_at desc limit 12) q join pir_requests r on r.id = q.request left join people p on p.id = q.asked_by))
   where _pir_can_view()
$$;

grant execute on function pir_save_connector(text, boolean, text, jsonb), pir_verify_connector(uuid, text), pir_connector_ask(uuid), pir_connectors_state(), pir_save_source(uuid, jsonb), pir_retire_source(uuid, text),
  pir_search_records(uuid, text, date, date), pir_queue_search(uuid, uuid, text, text, date, date, text[]), pir_search_claim(uuid), pir_cancel_search(uuid, text), pir_explain_sources(uuid, text[], text, text),
  pir_discovery(uuid), pir_discovery_overview() to authenticated;
select _hand_functions_to_app();
