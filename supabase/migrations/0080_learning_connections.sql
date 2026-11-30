-- Teaching and Learning Stack, phase 5: connections. docs/design/lms.md.
--   Microsoft 365 and Google Drive file pickers, Canva (Connect API), LTI 1.3 (K12 Stack as the platform: Core launch,
--   Assignment and Grade Services, Names and Role Provisioning), OneRoster 1.2 CSV import, and a Claude connector over MCP
--   that reads curriculum and drafts, never decides.
--
-- Two keys open every connection:
--   1. The System Architect switches it on and enters its public settings (client ids, tenant). Credentials stay in
--      server secrets; only their names are stored here (docs/security.md).
--   2. District policy lists it in ai.connectors with the kinds of data it may receive (owner: Chief of Staff; set through
--      the legal configuration lifecycle, 0069). Unlisted connectors are blocked.
-- Student information: an LTI tool may receive it only with a district contract on file (TEC §32.153(d), as enacted by
-- HB 2087, 2017: disclosure to a contracted third party for a school purpose, the contract barring other uses). The
-- Claude connector never receives it while ai.student_data is district_hosted_only (0072). Tools get a pseudonymous id
-- per tool, not the student's name or email, unless the Architect turns that on for the tool.
-- TEC §32.156 (HB 2087): an operator deletes a student's covered information within 60 days of the district's request,
-- unless the contract says otherwise. Deletion requests to tools are recorded with that date.
-- Scores a tool sends back are held for the teacher to accept. They never enter the gradebook on their own.
-- Retention of launch and score logs: UNVERIFIED — LEGAL REVIEW REQUIRED.


-- ===========================================================================
-- 0. Fix (0077): a signed-in student finds their district. current_org() had branches for staff, members, renters and
-- guardians but not students, so on a later visit a student's portal and tools saw nothing. Same pattern as the
-- guardian branch (0073); not a new cross-district function.
-- ===========================================================================
do $$ declare d text; begin
  d := pg_get_functiondef('current_org()'::regprocedure);
  if position('from students st where st.auth_user_id' in d) = 0 then
    d := replace(d, '(select g.org_id from guardians g where g.auth_user_id = auth.uid() order by g.created_at limit 1)',
      '(select g.org_id from guardians g where g.auth_user_id = auth.uid() order by g.created_at limit 1),
    (select st.org_id from students st where st.auth_user_id = auth.uid() limit 1)');
    execute d;
  end if;
end $$;

-- ===========================================================================
-- 1. Connections and the two keys
-- ===========================================================================
create table lms_connections (
  id           uuid primary key default gen_random_uuid(),
  kind         text not null check (kind in ('microsoft_files', 'google_files', 'canva', 'lti', 'claude_mcp')),
  status       text not null default 'off' check (status in ('off', 'on')),
  config       jsonb not null default '{}',          -- public settings only; validated below
  secret_names text[] not null default '{}',         -- names of server secrets, never their values
  set_by       uuid references people(id),
  set_at       timestamptz not null default now()
);
select _org_table('lms_connections');
create unique index lms_connections_kind on lms_connections (org_id, kind);

-- The public settings each kind may hold. Anything else is refused, so a secret can't be pasted in by mistake.
create or replace function _connection_fields(p_kind text) returns text[] language sql immutable as $$
  select case p_kind
    when 'microsoft_files' then array['client_id', 'tenant_id', 'sharepoint_url']
    when 'google_files'    then array['client_id', 'app_id', 'browser_key']   -- a referrer-restricted browser key, public by design
    when 'canva'           then array['client_id']
    when 'lti'             then array['issuer']
    when 'claude_mcp'      then array['vendor', 'model', 'client_ids']
  end
$$;
create or replace function _connection_secrets(p_kind text) returns text[] language sql immutable as $$
  select case p_kind
    when 'canva' then array['CANVA_CLIENT_SECRET', 'TOKEN_ENCRYPTION_KEY']
    when 'lti'   then array['LTI_PRIVATE_JWK']
    else '{}'::text[] end
$$;

create or replace function set_lms_connection(p_kind text, p_on boolean, p_config jsonb default '{}', p_secret_names text[] default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare k text; v jsonb; bad text[];
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('core.connection.set', 'Only the System Architect connects outside systems.', p_kind); end if;
  if _connection_fields(p_kind) is null then return jsonb_build_object('allowed', false, 'reason', 'Unknown connection.'); end if;
  if jsonb_typeof(coalesce(p_config, '{}')) <> 'object' then return jsonb_build_object('allowed', false, 'reason', 'Settings must be an object.'); end if;
  bad := array(select key from jsonb_each(coalesce(p_config, '{}')) where not (key = any (_connection_fields(p_kind))));
  if cardinality(bad) > 0 then
    return jsonb_build_object('allowed', false, 'reason', format('Not a setting for this connection: %s. Credentials go in server secrets (docs/security.md).', array_to_string(bad, ', ')));
  end if;
  for k, v in select key, value from jsonb_each(coalesce(p_config, '{}')) loop
    if jsonb_typeof(v) = 'string' and ((v #>> '{}') ~* '(-----BEGIN|sk-ant-|^sk-|secret|password|eyJhbGci)' or length(v #>> '{}') > 300) then
      return jsonb_build_object('allowed', false, 'reason', format('"%s" looks like a credential. Put credentials in server secrets.', k));
    end if;
    if k in ('sharepoint_url', 'issuer') and (v #>> '{}') !~* '^https://' then
      return jsonb_build_object('allowed', false, 'reason', format('%s must start with https://.', k));
    end if;
  end loop;
  if p_secret_names is not null and exists (select 1 from unnest(p_secret_names) s where s !~ '^[A-Z][A-Z0-9_]{2,63}$') then
    return jsonb_build_object('allowed', false, 'reason', 'Secret names are capital letters, digits and underscores, like CANVA_CLIENT_SECRET.');
  end if;
  insert into lms_connections (kind, status, config, secret_names, set_by)
  values (p_kind, case when p_on then 'on' else 'off' end, coalesce(p_config, '{}'), coalesce(p_secret_names, _connection_secrets(p_kind)), current_person_id())
  on conflict (org_id, kind) do update set status = excluded.status, config = excluded.config,
    secret_names = coalesce(p_secret_names, lms_connections.secret_names), set_by = excluded.set_by, set_at = now();
  perform _publish('core.connection.changed', jsonb_build_object('kind', p_kind, 'on', p_on), null);
  perform write_audit('core.connection.set', 'Allowed', format('%s %s', p_kind, case when p_on then 'on' else 'off' end));
  return jsonb_build_object('allowed', true);
end $$;

-- Why a connection is closed for this kind of data, or nothing if it is open
create or replace function _connection_reasons(p_kind text, p_data text[] default '{}') returns text[]
language plpgsql stable security definer set search_path = public as $$
declare c lms_connections; pol jsonb := legal_value('ai.connectors'); r text[] := '{}'; d text;
begin
  select * into c from lms_connections where kind = p_kind;
  if c.id is null or c.status <> 'on' then r := array_append(r, 'The System Architect hasn''t turned this connection on.'); end if;
  if pol is null or jsonb_typeof(pol) <> 'object' or not (pol ? p_kind) then
    r := array_append(r, 'District policy doesn''t list this connection (ai.connectors). Unlisted connectors are blocked.');
  else
    foreach d in array coalesce(p_data, '{}') loop
      if not coalesce(pol -> p_kind -> 'data' ? d, false) then
        r := array_append(r, format('District policy doesn''t allow sending %s to it (ai.connectors).', replace(d, '_', ' ')));
      end if;
    end loop;
  end if;
  return r;
end $$;

create or replace function connection_check(p_kind text, p_data text[] default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r text[];
begin
  if current_person_id() is null and current_student_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  r := _connection_reasons(p_kind, p_data);
  return jsonb_build_object('allowed', cardinality(r) = 0, 'reasons', to_jsonb(r), 'reason', array_to_string(r, ' '));
end $$;

-- What the screens need: which connections are open to this person, with only their public settings
create or replace function my_connections() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  return jsonb_build_object('allowed', true, 'connections', coalesce((select jsonb_object_agg(k, jsonb_build_object(
      'open', cardinality(_connection_reasons(k, '{}')) = 0, 'reasons', to_jsonb(_connection_reasons(k, '{}')),
      'config', case when cardinality(_connection_reasons(k, '{}')) = 0
                     then (select coalesce(jsonb_object_agg(f.key, f.value) filter (where f.key <> 'client_ids'), '{}') from lms_connections c, jsonb_each(c.config) f where c.kind = k)
                     else '{}' end))
    from unnest(array['microsoft_files', 'google_files', 'canva', 'lti', 'claude_mcp']) k), '{}'));
end $$;

-- The System Architect's view
create or replace function lms_connections_state() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) < 3 then return refuse('core.connection.view', 'Directors, chiefs and the System Architect see connections.', null); end if;
  return jsonb_build_object('allowed', true, 'architect', current_level() = 6, 'policy', legal_value('ai.connectors'),
    'connections', (select coalesce(jsonb_agg(jsonb_build_object('kind', k, 'status', coalesce(c.status, 'off'), 'config', coalesce(c.config, '{}'),
        'fields', to_jsonb(_connection_fields(k)), 'secret_names', to_jsonb(coalesce(c.secret_names, _connection_secrets(k))),
        'set_by', (select full_name from people where id = c.set_by), 'set_at', c.set_at,
        'reasons', to_jsonb(_connection_reasons(k, '{}'))) order by k), '[]')
      from unnest(array['microsoft_files', 'google_files', 'canva', 'lti', 'claude_mcp']) k left join lms_connections c on c.kind = k),
    'tools', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'vendor', t.vendor, 'status', t.status, 'client_id', t.client_id,
        'deployment_id', t.deployment_id, 'oidc_login_url', t.oidc_login_url, 'target_link_uri', t.target_link_uri, 'jwks_url', t.jwks_url,
        'redirect_uris', t.redirect_uris, 'scopes', t.scopes, 'send_name', t.send_name, 'send_email', t.send_email,
        'student_launch', t.student_launch, 'dpa_reference', t.dpa_reference, 'deletion_requests',
        (select coalesce(jsonb_agg(jsonb_build_object('requested_at', d.requested_at, 'due_on', d.due_on, 'confirmed_at', d.confirmed_at, 'note', d.note) order by d.requested_at desc), '[]')
           from lti_deletion_requests d where d.tool = t.id)) order by t.name), '[]') from lti_tools t));
end $$;

-- ===========================================================================
-- 2. Files from Microsoft 365, Google Drive and Canva
-- ===========================================================================
alter table assignments add column if not exists links jsonb not null default '[]';
alter table curriculum_items add column if not exists ai_drafted boolean not null default false;
alter table assignments add column if not exists ai_drafted boolean not null default false;

-- Each provider's file addresses. A picked file is a link to where it already lives; nothing is copied.
create or replace function _cloud_host_ok(p_provider text, p_url text) returns boolean language sql immutable as $$
  select case p_provider
    when 'microsoft_files' then p_url ~* '^https://([a-z0-9-]+\.)*(sharepoint\.com|onedrive\.live\.com|1drv\.ms|office\.com)(/|$)'
    when 'google_files'    then p_url ~* '^https://(docs|drive|sites|forms|slides|sheets)\.google\.com(/|$)'
    when 'canva'           then p_url ~* '^https://(www\.)?canva\.com/design/'
    else false end
$$;

create or replace function attach_cloud_file(p_target text, p_id uuid, p_provider text, p_file jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r text[]; url text := trim(p_file ->> 'url'); nm text := left(coalesce(nullif(trim(p_file ->> 'name'), ''), 'File'), 200);
  link jsonb; i curriculum_items; a assignments;
begin
  if p_target not in ('library_item', 'assignment') then return jsonb_build_object('allowed', false, 'reason', 'Attach to a library item or an assignment.'); end if;
  r := _connection_reasons(p_provider, array['curriculum']);
  if cardinality(r) > 0 then return refuse('learning.file.attach', array_to_string(r, ' '), p_provider); end if;
  if url is null or not _cloud_host_ok(p_provider, url) then
    return jsonb_build_object('allowed', false, 'reason', 'That link isn''t a file from this service.');
  end if;
  link := jsonb_build_object('label', nm, 'url', url, 'provider', p_provider, 'mime', left(p_file ->> 'mime', 100), 'file_id', left(p_file ->> 'id', 200));
  if p_target = 'library_item' then
    select * into i from curriculum_items where id = p_id;
    if i.id is null or i.owner <> me then return refuse('learning.file.attach', 'Only the author adds files to their material.', p_id::text); end if;
    if i.tier <> 'personal' or i.status = 'pending' then return jsonb_build_object('allowed', false, 'reason', 'Shared and pending materials are sealed. Fork it to add files.'); end if;
    update curriculum_items set links = links || jsonb_build_array(link), updated_at = now() where id = p_id;
  else
    select * into a from assignments where id = p_id;
    if a.id is null or not _teaches(a.class) then return refuse('learning.file.attach', 'Only the class''s teachers add files to its assignments.', p_id::text); end if;
    update assignments set links = links || jsonb_build_array(link) where id = p_id;
  end if;
  perform write_audit('learning.file.attach', 'Allowed', format('%s %s %s', p_provider, p_target, p_id));
  return jsonb_build_object('allowed', true, 'link', link);
end $$;

-- Students and families see an assignment's files with the work (0077 _student_work, plus links)
drop function if exists _student_work(uuid, boolean);
create function _student_work(p_student uuid, p_released_only boolean) returns table (assignment uuid, class uuid, class_name text, title text,
  due_at timestamptz, state text, points numeric, score numeric, feedback text, graded_at timestamptz, category text, days_waiting int, grading_overdue boolean,
  links jsonb)
language sql stable security definer set search_path = public as $$
  select a.id, c.id, c.name, a.title, _due_for(a.id, p_student),
         case when p_released_only and _work_state(a.id, p_student) = 'graded' and not _grade_released(a.id, p_student)
              then case when exists (select 1 from submissions x where x.assignment = a.id and x.student = p_student and x.late) then 'submitted_late'
                        when a.submission_type = 'online' then 'submitted' else 'not_graded' end
              else _work_state(a.id, p_student) end, a.points,
         case when not p_released_only or _grade_released(a.id, p_student) then g.score end,
         case when not p_released_only or _grade_released(a.id, p_student) then g.feedback end,
         case when not p_released_only or _grade_released(a.id, p_student) then g.graded_at end,
         gc.name,
         case when _work_state(a.id, p_student) in ('submitted', 'submitted_late', 'not_graded')
              then greatest(0, current_date - _grading_due(a.id, p_student)::date) end,
         _work_state(a.id, p_student) in ('submitted', 'submitted_late', 'not_graded') and a.points is not null
           and now() > _grading_due(a.id, p_student) + make_interval(days => _grading_window()),
         a.links
    from class_enrollments e join classes c on c.id = e.class and c.status = 'active'
    join assignments a on a.class = c.id and _visible(a)
    left join grades g on g.assignment = a.id and g.student = p_student
    left join grading_categories gc on gc.id = a.category
   where e.student = p_student and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)
$$;
revoke all on function _student_work(uuid, boolean) from public, anon, authenticated;

-- ===========================================================================
-- 3. LTI 1.3: K12 Stack as the platform
-- ===========================================================================
create table lti_tools (
  id              uuid primary key default gen_random_uuid(),
  name            text not null,
  vendor          text,
  client_id       text not null,                     -- issued by K12 Stack: <org uuid>.<uuid>, so the server finds the district
  deployment_id   text not null,
  oidc_login_url  text not null check (oidc_login_url ~* '^https://'),
  target_link_uri text not null check (target_link_uri ~* '^https://'),
  jwks_url        text not null check (jwks_url ~* '^https://'),
  redirect_uris   text[] not null check (cardinality(redirect_uris) > 0),
  scopes          text[] not null default '{}' check (scopes <@ array['ags_lineitem', 'ags_score', 'nrps']),
  send_name       boolean not null default false,
  send_email      boolean not null default false,
  student_launch  boolean not null default false,
  dpa_reference   text,                              -- the district's contract with the operator (TEC §32.153(d))
  status          text not null default 'active' check (status in ('active', 'disabled')),
  created_by      uuid references people(id),
  created_at      timestamptz not null default now(),
  check (not student_launch or coalesce(trim(dpa_reference), '') <> '')
);
select _org_table('lti_tools');
create unique index lti_tools_client on lti_tools (org_id, client_id);

create table lti_links (
  id          uuid primary key default gen_random_uuid(),
  class       uuid not null references classes(id),
  tool        uuid not null references lti_tools(id),
  title       text not null,
  assignment  uuid references assignments(id),        -- a gradebook column when the tool sends scores
  custom      jsonb not null default '{}',
  status      text not null default 'active' check (status in ('active', 'removed')),
  created_by  uuid not null references people(id),
  created_at  timestamptz not null default now()
);
select _org_table('lti_links');

create table lti_launches (
  id          uuid primary key default gen_random_uuid(),
  link        uuid not null references lti_links(id),
  person      uuid references people(id),
  student     uuid references students(id),
  role        text not null check (role in ('instructor', 'learner')),
  hint_sha256 text not null,
  created_at  timestamptz not null default now(),
  used_at     timestamptz
);
select _org_table('lti_launches');

create table lti_access_tokens (
  token_sha256 text primary key,
  tool        uuid not null references lti_tools(id),
  scopes      text[] not null,
  expires_at  timestamptz not null,
  created_at  timestamptz not null default now()
);
select _org_table('lti_access_tokens');

create table lti_scores (
  id                 uuid primary key default gen_random_uuid(),
  link               uuid not null references lti_links(id),
  student            uuid not null references students(id),
  score_given        numeric,
  score_maximum      numeric check (score_maximum is null or score_maximum > 0),
  activity_progress  text,
  grading_progress   text,
  comment            text,
  tool_timestamp     timestamptz,
  received_at        timestamptz not null default now(),
  status             text not null default 'pending' check (status in ('pending', 'accepted', 'dismissed', 'superseded')),
  decided_by         uuid references people(id),
  decided_at         timestamptz
);
select _org_table('lti_scores');
select _legal_hold_guard_on('lti_scores');

create table lti_deletion_requests (
  id           uuid primary key default gen_random_uuid(),
  tool         uuid not null references lti_tools(id),
  student      uuid references students(id),          -- null: every student's information
  requested_by uuid not null references people(id),
  requested_at timestamptz not null default now(),
  due_on       date not null,                          -- 60 days unless the contract says otherwise (TEC §32.156)
  confirmed_at timestamptz,
  note         text
);
select _org_table('lti_deletion_requests');
select _legal_hold_guard_on('lti_deletion_requests');

-- The tool sees a stable id per tool, never the district's student number
create or replace function _lti_sub(p_tool uuid, p_subject uuid) returns text language sql immutable as $$
  select encode(sha256(convert_to(p_tool::text || ':' || p_subject::text, 'UTF8')), 'hex')
$$;
create or replace function _token_org(p_token text) returns uuid language sql immutable as $$
  select case when p_token ~ '^[0-9a-f-]{36}\.' then split_part(p_token, '.', 1)::uuid end
$$;

create or replace function save_lti_tool(p_name text, p_vendor text, p_deployment_id text, p_oidc_login_url text, p_target_link_uri text,
  p_jwks_url text, p_redirect_uris text[], p_scopes text[] default '{}', p_send_name boolean default false, p_send_email boolean default false,
  p_student_launch boolean default false, p_dpa_reference text default null, p_id uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare tid uuid; cid text;
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('core.lti.tool', 'Only the System Architect registers LTI tools.', p_name); end if;
  if coalesce(trim(p_name), '') = '' or coalesce(trim(p_deployment_id), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the tool and its deployment id.'); end if;
  if p_student_launch and coalesce(trim(p_dpa_reference), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Students can launch a tool only with the district''s contract on file (TEC §32.153(d)). Record the agreement first.');
  end if;
  if exists (select 1 from unnest(coalesce(p_redirect_uris, '{}')) u where u !~* '^https://') or cardinality(coalesce(p_redirect_uris, '{}')) = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'Redirect addresses must start with https://.');
  end if;
  if p_id is null then
    cid := current_org()::text || '.' || gen_random_uuid()::text;
    insert into lti_tools (name, vendor, client_id, deployment_id, oidc_login_url, target_link_uri, jwks_url, redirect_uris, scopes, send_name, send_email,
      student_launch, dpa_reference, created_by)
    values (trim(p_name), p_vendor, cid, trim(p_deployment_id), p_oidc_login_url, p_target_link_uri, p_jwks_url, p_redirect_uris, coalesce(p_scopes, '{}'),
      coalesce(p_send_name, false), coalesce(p_send_email, false), coalesce(p_student_launch, false), nullif(trim(p_dpa_reference), ''), current_person_id())
    returning id into tid;
  else
    update lti_tools set name = trim(p_name), vendor = p_vendor, deployment_id = trim(p_deployment_id), oidc_login_url = p_oidc_login_url,
      target_link_uri = p_target_link_uri, jwks_url = p_jwks_url, redirect_uris = p_redirect_uris, scopes = coalesce(p_scopes, '{}'),
      send_name = coalesce(p_send_name, false), send_email = coalesce(p_send_email, false), student_launch = coalesce(p_student_launch, false),
      dpa_reference = nullif(trim(p_dpa_reference), '') where id = p_id returning id into tid;
    if tid is null then return jsonb_build_object('allowed', false, 'reason', 'No such tool.'); end if;
  end if;
  perform write_audit('core.lti.tool', 'Allowed', format('%s students=%s name=%s email=%s', p_name, p_student_launch, p_send_name, p_send_email));
  return jsonb_build_object('allowed', true, 'id', tid, 'client_id', (select client_id from lti_tools where id = tid));
exception when check_violation then
  return jsonb_build_object('allowed', false, 'reason', 'Check the addresses (https) and scopes.');
end $$;

create or replace function set_lti_tool_status(p_id uuid, p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('core.lti.tool', 'Only the System Architect changes LTI tools.', p_id::text); end if;
  if p_status not in ('active', 'disabled') then return jsonb_build_object('allowed', false, 'reason', 'Active or disabled.'); end if;
  update lti_tools set status = p_status where id = p_id;
  perform write_audit('core.lti.tool', 'Allowed', p_id::text || ' ' || p_status);
  return jsonb_build_object('allowed', true);
end $$;

-- TEC §32.156: the district asks the operator to delete what it holds
create or replace function request_lti_deletion(p_tool uuid, p_student uuid default null, p_days int default 60, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); rid uuid;
begin
  if not (coalesce(current_level(), 0) = 6 or has_capability(me, 'learning.content.manage')) then
    return refuse('core.lti.deletion', 'The System Architect or Curriculum and Instruction asks a tool to delete student information.', p_tool::text);
  end if;
  if p_days is null or p_days < 1 then return jsonb_build_object('allowed', false, 'reason', 'Give the days the contract allows (60 if it says nothing, TEC §32.156).'); end if;
  insert into lti_deletion_requests (tool, student, requested_by, due_on, note) values (p_tool, p_student, me, current_date + p_days, p_note) returning id into rid;
  perform _publish('core.lti.deletion_requested', jsonb_build_object('request', rid, 'tool', p_tool), null);
  perform write_audit('core.lti.deletion', 'Allowed', rid::text);
  return jsonb_build_object('allowed', true, 'id', rid, 'due_on', current_date + p_days);
end $$;

create or replace function confirm_lti_deletion(p_id uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not (coalesce(current_level(), 0) = 6 or has_capability(current_person_id(), 'learning.content.manage')) then
    return refuse('core.lti.deletion', 'The System Architect or Curriculum and Instruction records the operator''s confirmation.', p_id::text);
  end if;
  update lti_deletion_requests set confirmed_at = now(), note = coalesce(p_note, note) where id = p_id and confirmed_at is null;
  return jsonb_build_object('allowed', true);
end $$;

-- A teacher places a tool in a class; with scores on, it gets a gradebook column
create or replace function add_lti_link(p_class uuid, p_tool uuid, p_title text, p_points numeric default null, p_due timestamptz default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t lti_tools; aid uuid; lid uuid; r text[];
begin
  if not _teaches(p_class) then return refuse('learning.lti.link', 'Only the class''s teachers add tools to it.', p_class::text); end if;
  select * into t from lti_tools where id = p_tool and status = 'active';
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'That tool isn''t available.'); end if;
  r := _connection_reasons('lti', '{}');
  if cardinality(r) > 0 then return refuse('learning.lti.link', array_to_string(r, ' '), p_tool::text); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give it a title.'); end if;
  if p_points is not null then
    if not ('ags_score' = any (t.scopes)) then return jsonb_build_object('allowed', false, 'reason', 'This tool isn''t set up to send scores.'); end if;
    insert into assignments (class, title, points, due_at, status, submission_type, created_by, instructions)
    values (p_class, trim(p_title), p_points, p_due, 'draft', 'none', me, 'Opens ' || t.name || '. Scores the tool sends wait for the teacher to accept them.')
    returning id into aid;
  end if;
  insert into lti_links (class, tool, title, assignment, created_by) values (p_class, p_tool, trim(p_title), aid, me) returning id into lid;
  perform write_audit('learning.lti.link', 'Allowed', lid::text);
  return jsonb_build_object('allowed', true, 'id', lid, 'assignment', aid);
end $$;

create or replace function remove_lti_link(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare l lti_links;
begin
  select * into l from lti_links where id = p_id;
  if l.id is null or not _teaches(l.class) then return refuse('learning.lti.link', 'Only the class''s teachers remove its tools.', p_id::text); end if;
  update lti_links set status = 'removed' where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

-- Step 1 of a launch, from the browser: who is launching, and where the tool's login starts (OIDC third-party login)
create or replace function lti_begin_launch(p_link uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare l lti_links; t lti_tools; me uuid := current_person_id(); st uuid := current_student_id(); role text; hint text; lid uuid; r text[];
begin
  select * into l from lti_links where id = p_link and status = 'active';
  if l.id is null then return jsonb_build_object('allowed', false, 'reason', 'That tool isn''t in this class.'); end if;
  select * into t from lti_tools where id = l.tool and status = 'active';
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'This tool has been turned off.'); end if;
  if me is not null and _teaches(l.class, me) then role := 'instructor';
  elsif st is not null and _enrolled(l.class, st) then
    if not t.student_launch then return jsonb_build_object('allowed', false, 'reason', 'Students can''t open this tool yet. The district needs a contract with its maker on file.'); end if;
    role := 'learner';
  else return refuse('learning.lti.launch', 'Only the class''s teachers and students open its tools.', p_link::text); end if;
  r := _connection_reasons('lti', case when role = 'learner' then array['student_pii'] else '{}' end);
  if cardinality(r) > 0 then return refuse('learning.lti.launch', array_to_string(r, ' '), p_link::text); end if;
  hint := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  insert into lti_launches (link, person, student, role, hint_sha256) values (l.id, case when role = 'instructor' then me end, case when role = 'learner' then st end,
    role, encode(sha256(convert_to(hint, 'UTF8')), 'hex')) returning id into lid;
  return jsonb_build_object('allowed', true, 'login_url', t.oidc_login_url, 'params', jsonb_build_object(
    'iss', coalesce((select config ->> 'issuer' from lms_connections where kind = 'lti'), ''),
    'login_hint', current_org()::text || '.' || lid::text, 'lti_message_hint', hint, 'target_link_uri', t.target_link_uri,
    'client_id', t.client_id, 'lti_deployment_id', t.deployment_id));
end $$;

-- Step 2, from the LTI Edge Function after the tool's authentication request: the claims for the id_token.
-- Single use, five minutes, the redirect must be one the tool registered.
create or replace function lti_launch_claims(p_login_hint text, p_message_hint text, p_client_id text, p_redirect_uri text, p_nonce text, p_base_url text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_login_hint); x lti_launches; l lti_links; t lti_tools; c classes; co courses; sub text; claims jsonb;
  who_name text; who_given text; who_family text; who_email text; ags text[];
begin
  if o is null or coalesce(p_nonce, '') = '' then return jsonb_build_object('allowed', false, 'reason', 'invalid_request'); end if;
  perform set_config('k12.org', o::text, true);
  select * into x from lti_launches where id = split_part(p_login_hint, '.', 2)::uuid
     and hint_sha256 = encode(sha256(convert_to(coalesce(p_message_hint, ''), 'UTF8')), 'hex') for update;
  if x.id is null or x.used_at is not null or x.created_at < now() - interval '5 minutes' then
    return jsonb_build_object('allowed', false, 'reason', 'login_required');
  end if;
  select * into l from lti_links where id = x.link;
  select * into t from lti_tools where id = l.tool;
  if t.client_id <> p_client_id or not (p_redirect_uri = any (t.redirect_uris)) or t.status <> 'active' then
    return jsonb_build_object('allowed', false, 'reason', 'unauthorized_client');
  end if;
  update lti_launches set used_at = now() where id = x.id;
  select * into c from classes where id = l.class;
  select * into co from courses where id = c.course;
  if x.role = 'learner' then
    sub := _lti_sub(t.id, x.student);
    select first_name || ' ' || last_name, first_name, last_name, email into who_name, who_given, who_family, who_email from students where id = x.student;
  else
    sub := _lti_sub(t.id, x.person);
    select full_name, split_part(full_name, ' ', 1), nullif(regexp_replace(full_name, '^\S+\s*', ''), ''), email into who_name, who_given, who_family, who_email
      from people where id = x.person;
  end if;
  claims := jsonb_build_object('aud', t.client_id, 'sub', sub, 'nonce', p_nonce,
    'https://purl.imsglobal.org/spec/lti/claim/message_type', 'LtiResourceLinkRequest',
    'https://purl.imsglobal.org/spec/lti/claim/version', '1.3.0',
    'https://purl.imsglobal.org/spec/lti/claim/deployment_id', t.deployment_id,
    'https://purl.imsglobal.org/spec/lti/claim/target_link_uri', t.target_link_uri,
    'https://purl.imsglobal.org/spec/lti/claim/resource_link', jsonb_build_object('id', l.id, 'title', l.title),
    'https://purl.imsglobal.org/spec/lti/claim/roles', jsonb_build_array(case x.role when 'instructor'
        then 'http://purl.imsglobal.org/vocab/lis/v2/membership#Instructor' else 'http://purl.imsglobal.org/vocab/lis/v2/membership#Learner' end),
    'https://purl.imsglobal.org/spec/lti/claim/context', jsonb_build_object('id', c.id, 'label', co.code, 'title', c.name,
        'type', jsonb_build_array('http://purl.imsglobal.org/vocab/lis/v2/course#CourseOffering')),
    'https://purl.imsglobal.org/spec/lti/claim/tool_platform', jsonb_build_object('guid', o, 'name', (select name from organizations where id = o),
        'product_family_code', 'k12-stack'),
    'https://purl.imsglobal.org/spec/lti/claim/custom', l.custom,
    'https://purl.imsglobal.org/spec/lti/claim/launch_presentation', jsonb_build_object('document_target', 'window'));
  if t.send_name then claims := claims || jsonb_build_object('name', who_name, 'given_name', who_given, 'family_name', who_family); end if;
  if t.send_email and who_email is not null then claims := claims || jsonb_build_object('email', who_email); end if;
  ags := array(select case s when 'ags_lineitem' then 'https://purl.imsglobal.org/spec/lti-ags/scope/lineitem.readonly'
                             when 'ags_score' then 'https://purl.imsglobal.org/spec/lti-ags/scope/score' end
                 from unnest(t.scopes) s where s in ('ags_lineitem', 'ags_score'));
  if cardinality(ags) > 0 and l.assignment is not null then
    claims := claims || jsonb_build_object('https://purl.imsglobal.org/spec/lti-ags/claim/endpoint', jsonb_build_object('scope', to_jsonb(ags),
      'lineitems', p_base_url || '/ags/' || o || '.' || l.id || '/lineitems',
      'lineitem', p_base_url || '/ags/' || o || '.' || l.id || '/lineitem'));
  end if;
  if 'nrps' = any (t.scopes) then
    claims := claims || jsonb_build_object('https://purl.imsglobal.org/spec/lti-nrps/claim/namesroleservice', jsonb_build_object(
      'context_memberships_url', p_base_url || '/nrps/' || o || '.' || l.id || '/memberships', 'service_versions', jsonb_build_array('2.0')));
  end if;
  perform write_audit('learning.lti.launch', 'Allowed', format('%s %s %s', t.name, x.role, l.id));
  return jsonb_build_object('allowed', true, 'redirect_uri', p_redirect_uri, 'claims', claims);
end $$;

-- The token endpoint: the Edge Function has verified the tool's signed client assertion against its JWKS
create or replace function lti_tool_for_client(p_client_id text) returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_client_id); t lti_tools;
begin
  if o is null then return jsonb_build_object('allowed', false); end if;
  perform set_config('k12.org', o::text, true);
  select * into t from lti_tools where client_id = p_client_id and status = 'active';
  if t.id is null then return jsonb_build_object('allowed', false); end if;
  return jsonb_build_object('allowed', true, 'tool', t.id, 'jwks_url', t.jwks_url, 'scopes', to_jsonb(t.scopes));
end $$;

create or replace function lti_store_token(p_client_id text, p_token_sha256 text, p_scopes text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_client_id); t lti_tools; granted text[];
begin
  if o is null or p_token_sha256 !~ '^[0-9a-f]{64}$' then return jsonb_build_object('allowed', false); end if;
  perform set_config('k12.org', o::text, true);
  select * into t from lti_tools where client_id = p_client_id and status = 'active';
  if t.id is null then return jsonb_build_object('allowed', false); end if;
  granted := array(select s from unnest(coalesce(p_scopes, '{}')) s where s = any (t.scopes));
  insert into lti_access_tokens (token_sha256, tool, scopes, expires_at) values (p_token_sha256, t.id, granted, now() + interval '1 hour');
  delete from lti_access_tokens where expires_at < now() - interval '1 day';
  return jsonb_build_object('allowed', true, 'scopes', to_jsonb(granted), 'expires_in', 3600);
end $$;

create or replace function _lti_token(p_token text, p_link_ref text, p_scope text, out ok boolean, out tool uuid, out link lti_links) language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_token); tk lti_access_tokens;
begin
  ok := false;
  if o is null or o <> _token_org(p_link_ref) then return; end if;
  perform set_config('k12.org', o::text, true);
  select * into tk from lti_access_tokens where token_sha256 = encode(sha256(convert_to(p_token, 'UTF8')), 'hex') and expires_at > now();
  if tk.token_sha256 is null or not (p_scope = any (tk.scopes)) then return; end if;
  select * into link from lti_links where id = split_part(p_link_ref, '.', 2)::uuid and lti_links.tool = tk.tool and status = 'active';
  if link.id is null then return; end if;
  ok := true; tool := tk.tool;
end $$;

-- Assignment and Grade Services: the link's one line item, and scores coming back
create or replace function lti_line_item(p_token text, p_link_ref text, p_base_url text) returns jsonb language plpgsql security definer set search_path = public as $$
declare v record; a assignments;
begin
  select * into v from _lti_token(p_token, p_link_ref, 'ags_lineitem');
  if not v.ok then select * into v from _lti_token(p_token, p_link_ref, 'ags_score'); end if;
  if not v.ok then return jsonb_build_object('allowed', false); end if;
  select * into a from assignments where id = (v.link).assignment;
  if a.id is null then return jsonb_build_object('allowed', false); end if;
  return jsonb_build_object('allowed', true, 'item', jsonb_build_object('id', p_base_url || '/ags/' || p_link_ref || '/lineitem', 'label', a.title,
    'scoreMaximum', a.points, 'resourceLinkId', (v.link).id, 'endDateTime', a.due_at));
end $$;

create or replace function lti_post_score(p_token text, p_link_ref text, p_user_id text, p_score_given numeric, p_score_maximum numeric,
  p_activity text, p_grading text, p_timestamp timestamptz, p_comment text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v record; st uuid;
begin
  select * into v from _lti_token(p_token, p_link_ref, 'ags_score');
  if not v.ok then return jsonb_build_object('allowed', false, 'reason', 'unauthorized'); end if;
  select e.student into st from class_enrollments e where e.class = (v.link).class and _lti_sub(v.tool, e.student) = p_user_id;
  if st is null then return jsonb_build_object('allowed', false, 'reason', 'unknown user'); end if;
  if p_score_given is not null and (p_score_maximum is null or p_score_maximum <= 0 or p_score_given < 0) then
    return jsonb_build_object('allowed', false, 'reason', 'scoreGiven needs a positive scoreMaximum');
  end if;
  update lti_scores set status = 'superseded' where link = (v.link).id and student = st and status = 'pending';
  insert into lti_scores (link, student, score_given, score_maximum, activity_progress, grading_progress, comment, tool_timestamp)
  values ((v.link).id, st, p_score_given, p_score_maximum, left(p_activity, 40), left(p_grading, 40), left(p_comment, 1000), p_timestamp);
  return jsonb_build_object('allowed', true);
end $$;

-- Names and Role Provisioning: the class's members, by the tool's ids; names and email only if the tool is set to receive them
create or replace function lti_members(p_token text, p_link_ref text) returns jsonb language plpgsql security definer set search_path = public as $$
declare v record; t lti_tools;
begin
  select * into v from _lti_token(p_token, p_link_ref, 'nrps');
  if not v.ok then return jsonb_build_object('allowed', false); end if;
  select * into t from lti_tools where id = v.tool;
  return jsonb_build_object('allowed', true, 'context', jsonb_build_object('id', (v.link).class, 'title', (select name from classes where id = (v.link).class)),
    'members', (select coalesce(jsonb_agg(m), '[]') from (
      select jsonb_strip_nulls(jsonb_build_object('status', 'Active', 'user_id', _lti_sub(t.id, s.id),
        'roles', jsonb_build_array('http://purl.imsglobal.org/vocab/lis/v2/membership#Learner'),
        'name', case when t.send_name then s.first_name || ' ' || s.last_name end, 'email', case when t.send_email then s.email end)) m
        from class_enrollments e join students s on s.id = e.student
       where e.class = (v.link).class and t.student_launch and (e.ends_on is null or e.ends_on >= current_date)
      union all
      select jsonb_strip_nulls(jsonb_build_object('status', 'Active', 'user_id', _lti_sub(t.id, p.id),
        'roles', jsonb_build_array('http://purl.imsglobal.org/vocab/lis/v2/membership#Instructor'),
        'name', case when t.send_name then p.full_name end, 'email', case when t.send_email then p.email end))
        from class_staff cs join people p on p.id = cs.person where cs.class = (v.link).class and cs.role = 'teacher') z));
end $$;

-- The teacher's side: tools in the class, scores waiting, accept or dismiss
create or replace function class_tools(p_class uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not (_teaches(p_class) or _enrolled(p_class, current_student_id())) then return jsonb_build_object('allowed', false, 'reason', 'Not your class.'); end if;
  return jsonb_build_object('allowed', true, 'teacher', _teaches(p_class),
    'available', case when _teaches(p_class) then (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'vendor', t.vendor,
        'scores', 'ags_score' = any (t.scopes), 'students', t.student_launch) order by t.name), '[]') from lti_tools t where t.status = 'active') else '[]'::jsonb end,
    'links', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'title', l.title, 'tool', t.name, 'assignment', l.assignment,
        'points', (select points from assignments where id = l.assignment), 'students', t.student_launch,
        'pending', case when _teaches(p_class) then (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'student', st.last_name || ', ' || st.first_name,
            'given', s.score_given, 'maximum', s.score_maximum, 'progress', s.grading_progress, 'comment', s.comment, 'received_at', s.received_at)
            order by st.last_name), '[]') from lti_scores s join students st on st.id = s.student where s.link = l.id and s.status = 'pending') else '[]'::jsonb end)
        order by l.created_at), '[]')
       from lti_links l join lti_tools t on t.id = l.tool where l.class = p_class and l.status = 'active'
        and (_teaches(p_class) or t.student_launch)));
end $$;

create or replace function decide_lti_scores(p_ids uuid[], p_accept boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare s lti_scores; l lti_links; a assignments; n int := 0; r jsonb; sid uuid;
begin
  foreach sid in array coalesce(p_ids, '{}') loop
    select * into s from lti_scores where id = sid;
    select * into l from lti_links where id = s.link;
    if s.id is null or s.status <> 'pending' or not _teaches(l.class) then
      return refuse('learning.lti.scores', 'Only the class''s teachers accept a tool''s scores.', sid::text);
    end if;
    if p_accept then
      select * into a from assignments where id = l.assignment;
      if a.id is null or a.points is null or s.score_given is null then return jsonb_build_object('allowed', false, 'reason', 'This score has no gradebook column to go in.'); end if;
      r := grade_work(a.id, s.student, round(s.score_given / s.score_maximum * a.points, 2),
        case when s.comment is not null then s.comment || ' (from ' || (select name from lti_tools where id = l.tool) || ')' end);
      if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
    end if;
    update lti_scores set status = case when p_accept then 'accepted' else 'dismissed' end, decided_by = current_person_id(), decided_at = now() where id = s.id;
    n := n + 1;
  end loop;
  perform write_audit('learning.lti.scores', 'Allowed', format('%s %s', n, case when p_accept then 'accepted' else 'dismissed' end));
  return jsonb_build_object('allowed', true, 'count', n);
end $$;

-- ===========================================================================
-- 4. OneRoster 1.2 CSV import (rosters from the SIS)
-- ===========================================================================
-- Files are the CSVs of a OneRoster bundle, parsed by the browser: {"academicSessions.csv": [{...}], "classes.csv": [...]}.
-- Campuses and staff are matched, never created (Core owns locations; Human Resource owns staff). Students are matched by
-- their district id (OneRoster identifier) and created only if the person also manages students. A dry run reports and
-- changes nothing. Each run is logged in sync_runs (0062).
create or replace function oneroster_import(p_files jsonb, p_dry_run boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); rep jsonb := '{}'; r jsonb; res jsonb; n int; bad jsonb := '[]'; run uuid;
  sessions jsonb := '{}'; courses_m jsonb := '{}'; orgs jsonb := '{}'; classes_m jsonb := '{}'; users_m jsonb := '{}'; cnt jsonb := '{}';
  kindmap jsonb := '{"schoolYear":"school_year","semester":"semester","term":"term","gradingPeriod":"grading_period"}';
  loc text; cid uuid; sid uuid; st uuid; pid uuid;
begin
  if not (has_capability(me, 'learning.content.manage') and has_capability(me, 'learning.schedule.manage')) then
    return refuse('learning.oneroster.import', 'Curriculum and Instruction staff who also build schedules load OneRoster files.', null);
  end if;
  if jsonb_typeof(coalesce(p_files, '{}')) <> 'object' then return jsonb_build_object('allowed', false, 'reason', 'Choose the CSV files from the OneRoster bundle.'); end if;
  insert into sync_runs (domain, connector, direction, status, detail) values ('rosters', 'oneroster', 'in', 'Running', jsonb_build_object('dry_run', p_dry_run)) returning id into run;
  begin
    -- orgs: match campuses by key (identifier) or name
    for r in select * from jsonb_array_elements(coalesce(p_files -> 'orgs.csv', '[]')) loop
      select key into loc from records where kind = 'location' and (key = r ->> 'identifier' or lower(name) like lower(r ->> 'name') || '%') order by (key = r ->> 'identifier') desc limit 1;
      if loc is null and coalesce(r ->> 'type', '') = 'school' then bad := bad || jsonb_build_object('file', 'orgs.csv', 'id', r ->> 'sourcedId', 'problem', 'No campus matches ' || coalesce(r ->> 'name', '')); end if;
      if loc is not null then orgs := orgs || jsonb_build_object(r ->> 'sourcedId', loc); end if;
    end loop;
    cnt := cnt || jsonb_build_object('campuses_matched', (select count(*) from jsonb_object_keys(orgs)));
    -- academicSessions
    n := 0;
    for r in select * from jsonb_array_elements(coalesce(p_files -> 'academicSessions.csv', '[]')) order by (value ->> 'parentSourcedId') nulls first loop
      continue when coalesce(r ->> 'status', 'active') = 'tobedeleted';
      res := save_session(r ->> 'title', coalesce(kindmap ->> (r ->> 'type'), 'term'), (r ->> 'startDate')::date, (r ->> 'endDate')::date,
        (select x ->> 'title' from jsonb_array_elements(p_files -> 'academicSessions.csv') x where x ->> 'sourcedId' = r ->> 'parentSourcedId' limit 1));
      if (res ->> 'allowed')::boolean then
        update academic_sessions set source_id = r ->> 'sourcedId' where id = (res ->> 'id')::uuid;
        sessions := sessions || jsonb_build_object(r ->> 'sourcedId', r ->> 'title'); n := n + 1;
      else bad := bad || jsonb_build_object('file', 'academicSessions.csv', 'id', r ->> 'sourcedId', 'problem', res ->> 'reason'); end if;
    end loop;
    cnt := cnt || jsonb_build_object('sessions', n);
    -- courses
    n := 0;
    for r in select * from jsonb_array_elements(coalesce(p_files -> 'courses.csv', '[]')) loop
      continue when coalesce(r ->> 'status', 'active') = 'tobedeleted';
      res := save_course(coalesce(nullif(r ->> 'courseCode', ''), r ->> 'sourcedId'), r ->> 'title', nullif(split_part(coalesce(r ->> 'subjects', ''), ',', 1), ''),
        string_to_array(nullif(replace(coalesce(r ->> 'grades', ''), ' ', ''), ''), ','));
      if (res ->> 'allowed')::boolean then
        update courses set source_id = r ->> 'sourcedId' where id = (res ->> 'id')::uuid;
        courses_m := courses_m || jsonb_build_object(r ->> 'sourcedId', coalesce(nullif(r ->> 'courseCode', ''), r ->> 'sourcedId')); n := n + 1;
      else bad := bad || jsonb_build_object('file', 'courses.csv', 'id', r ->> 'sourcedId', 'problem', res ->> 'reason'); end if;
    end loop;
    cnt := cnt || jsonb_build_object('courses', n);
    -- classes
    n := 0;
    for r in select * from jsonb_array_elements(coalesce(p_files -> 'classes.csv', '[]')) loop
      continue when coalesce(r ->> 'status', 'active') = 'tobedeleted';
      if not (orgs ? (r ->> 'schoolSourcedId')) or not (courses_m ? (r ->> 'courseSourcedId')) or not (sessions ? split_part(r ->> 'termSourcedIds', ',', 1)) then
        bad := bad || jsonb_build_object('file', 'classes.csv', 'id', r ->> 'sourcedId', 'problem', 'Its school, course or term isn''t in the files or didn''t load.');
        continue;
      end if;
      res := save_class(courses_m ->> (r ->> 'courseSourcedId'), orgs ->> (r ->> 'schoolSourcedId'), sessions ->> split_part(r ->> 'termSourcedIds', ',', 1),
        coalesce(nullif(r ->> 'classCode', ''), '01'), nullif(split_part(coalesce(r ->> 'periods', ''), ',', 1), ''), null, nullif(r ->> 'title', ''));
      if (res ->> 'allowed')::boolean then
        update classes set source_id = r ->> 'sourcedId' where id = (res ->> 'id')::uuid;
        classes_m := classes_m || jsonb_build_object(r ->> 'sourcedId', res ->> 'id'); n := n + 1;
      else bad := bad || jsonb_build_object('file', 'classes.csv', 'id', r ->> 'sourcedId', 'problem', res ->> 'reason'); end if;
    end loop;
    cnt := cnt || jsonb_build_object('classes', n);
    -- users: match students by district id, staff by email
    for r in select * from jsonb_array_elements(coalesce(p_files -> 'users.csv', '[]')) loop
      continue when coalesce(r ->> 'status', 'active') = 'tobedeleted';
      if r ->> 'role' = 'student' then
        select id into st from students where local_id = coalesce(nullif(r ->> 'identifier', ''), r ->> 'username');
        if st is null then bad := bad || jsonb_build_object('file', 'users.csv', 'id', r ->> 'sourcedId', 'problem', 'No student with district id ' || coalesce(r ->> 'identifier', '?') || '. Load students first.');
        else users_m := users_m || jsonb_build_object(r ->> 'sourcedId', jsonb_build_object('student', st)); end if;
      elsif r ->> 'role' in ('teacher', 'aide', 'administrator') then
        select id into pid from people where active and lower(email) = lower(r ->> 'email');
        if pid is null then bad := bad || jsonb_build_object('file', 'users.csv', 'id', r ->> 'sourcedId', 'problem', 'No staff member with email ' || coalesce(r ->> 'email', '?') || '. Human Resource adds staff.');
        else users_m := users_m || jsonb_build_object(r ->> 'sourcedId', jsonb_build_object('person', pid, 'email', lower(r ->> 'email'))); end if;
      end if;
    end loop;
    cnt := cnt || jsonb_build_object('students_matched', (select count(*) from jsonb_each(users_m) u where u.value ? 'student'),
                                      'staff_matched', (select count(*) from jsonb_each(users_m) u where u.value ? 'person'));
    -- enrollments
    n := 0;
    for r in select * from jsonb_array_elements(coalesce(p_files -> 'enrollments.csv', '[]')) loop
      continue when coalesce(r ->> 'status', 'active') = 'tobedeleted';
      cid := (classes_m ->> (r ->> 'classSourcedId'))::uuid;
      if cid is null or not (users_m ? (r ->> 'userSourcedId')) then
        bad := bad || jsonb_build_object('file', 'enrollments.csv', 'id', r ->> 'sourcedId', 'problem', 'Its class or person didn''t load.'); continue;
      end if;
      if users_m -> (r ->> 'userSourcedId') ? 'student' then
        res := enroll_student(cid, (select local_id from students where id = (users_m -> (r ->> 'userSourcedId') ->> 'student')::uuid),
          coalesce(nullif(r ->> 'beginDate', '')::date, current_date));
      else
        if not (_campus_learning(cid, 'learning.schedule.manage')) then res := jsonb_build_object('allowed', false, 'reason', 'Not a campus you schedule.');
        else insert into class_staff (class, person, role) values (cid, (users_m -> (r ->> 'userSourcedId') ->> 'person')::uuid,
               case when r ->> 'role' = 'teacher' then 'teacher' else 'teacher' end) on conflict do nothing;
             res := jsonb_build_object('allowed', true); end if;
      end if;
      if (res ->> 'allowed')::boolean then n := n + 1;
      else bad := bad || jsonb_build_object('file', 'enrollments.csv', 'id', r ->> 'sourcedId', 'problem', res ->> 'reason'); end if;
    end loop;
    cnt := cnt || jsonb_build_object('enrollments', n);
    rep := jsonb_build_object('allowed', true, 'dry_run', p_dry_run, 'loaded', cnt, 'problems', bad);
    if p_dry_run then raise exception using errcode = 'P0K12', message = rep::text; end if;
  exception when sqlstate 'P0K12' then
    rep := sqlerrm::jsonb;
  end;
  update sync_runs set finished_at = now(), status = case when p_dry_run then 'Preview' when jsonb_array_length(rep -> 'problems') > 0 then 'Finished with problems' else 'Finished' end,
    rows_in = coalesce((select sum(value::text::int) from jsonb_each(rep -> 'loaded')), 0), errors = jsonb_array_length(rep -> 'problems'), detail = rep where id = run;
  perform write_audit('learning.oneroster.import', 'Allowed', format('%s %s', case when p_dry_run then 'preview' else 'load' end, rep -> 'loaded'));
  if not p_dry_run then perform _publish('learning.roster.imported', jsonb_build_object('run', run, 'loaded', rep -> 'loaded'), null); end if;
  return rep || jsonb_build_object('run', run);
end $$;

-- ===========================================================================
-- 5. The Claude connector (MCP): reads curriculum, drafts, never decides
-- ===========================================================================
-- Called by the mcp Edge Function as the signed-in teacher (an OAuth token from Supabase Auth's OAuth 2.1 server).
-- Teachers and curriculum staff only (owner: teacher-only AI at launch). No student information leaves: class lists
-- come back as counts. Every call goes through ai_check (0072) and is logged in ai_use_log.
create or replace function mcp_tools() returns jsonb language sql immutable as $$
  select '[
    {"name":"my_classes","description":"The classes you teach: course, period and how many students (no names).","inputSchema":{"type":"object","properties":{}}},
    {"name":"course_teks","description":"The TEKS loaded for a course, by course number.","inputSchema":{"type":"object","properties":{"course":{"type":"string"}},"required":["course"]}},
    {"name":"search_library","description":"Search the curriculum library you can see (District Approved, Campus Shared, yours).","inputSchema":{"type":"object","properties":{"query":{"type":"string"},"tier":{"type":"string","enum":["district","campus","personal"]}}}},
    {"name":"get_material","description":"Read one library material by id.","inputSchema":{"type":"object","properties":{"id":{"type":"string"}},"required":["id"]}},
    {"name":"teks_coverage","description":"Which TEKS each course''s District Approved materials cover (curriculum staff and campus leaders).","inputSchema":{"type":"object","properties":{}}},
    {"name":"draft_material","description":"Save a draft lesson, unit or activity to your personal library, marked as AI-drafted. It stays private until you share it.","inputSchema":{"type":"object","properties":{"title":{"type":"string"},"kind":{"type":"string","enum":["unit","lesson","activity","resource"]},"course":{"type":"string"},"summary":{"type":"string"},"body":{"type":"string"},"teks":{"type":"array","items":{"type":"string"}}},"required":["title","body"]}},
    {"name":"draft_assignment","description":"Create a draft assignment in one of your classes, marked as AI-drafted. Students don''t see it until you publish it.","inputSchema":{"type":"object","properties":{"class_id":{"type":"string"},"title":{"type":"string"},"instructions":{"type":"string"},"points":{"type":"number"},"teks":{"type":"array","items":{"type":"string"}}},"required":["class_id","title","instructions"]}}
  ]'::jsonb
$$;

create or replace function mcp_call(p_tool text, p_args jsonb default '{}') returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c lms_connections; chk jsonb; r text[]; res jsonb; cid text := auth.jwt() ->> 'client_id'; nid uuid;
  cats text[] := case when p_tool in ('my_classes') then array['class_names'] else array['curriculum'] end;
begin
  if me is null or not (has_capability(me, 'learning.class.teach') or has_capability(me, 'learning.content.manage')) then
    return jsonb_build_object('allowed', false, 'reason', 'The Claude connector is for teachers and curriculum staff.');
  end if;
  if not (mcp_tools() @> jsonb_build_array(jsonb_build_object('name', p_tool))) then return jsonb_build_object('allowed', false, 'reason', 'Unknown tool.'); end if;
  r := _connection_reasons('claude_mcp', cats);
  if cardinality(r) > 0 then return refuse('learning.mcp.call', array_to_string(r, ' '), p_tool); end if;
  select * into c from lms_connections where kind = 'claude_mcp';
  if jsonb_array_length(coalesce(c.config -> 'client_ids', '[]')) > 0 and not (c.config -> 'client_ids' ? coalesce(cid, '')) then
    return refuse('learning.mcp.call', 'This app isn''t one the district approved for the connector.', coalesce(cid, 'none'));
  end if;
  chk := ai_check(coalesce(c.config ->> 'vendor', 'Anthropic'), coalesce(c.config ->> 'model', 'claude'), 'drafting',
    case when p_tool like 'draft_%' then 'draft' else 'read' end, cats);
  if not (chk ->> 'allowed')::boolean then
    return jsonb_build_object('allowed', false, 'reason', (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x));
  end if;
  case p_tool
    when 'my_classes' then
      res := (select coalesce(jsonb_agg(jsonb_build_object('class_id', k.id, 'name', k.name, 'course', co.code, 'course_title', co.title, 'period', k.period,
          'students', (select count(*) from class_enrollments e where e.class = k.id and (e.ends_on is null or e.ends_on >= current_date)))
          order by k.period nulls last), '[]') from classes k join courses co on co.id = k.course where k.status = 'active' and _teaches(k.id));
    when 'course_teks' then
      res := (select coalesce(jsonb_agg(jsonb_build_object('code', s.code, 'statement', s.statement, 'type', s.standard_type, 'staar', s.staar_designation) order by s.code), '[]')
                from courses co, _course_standards(co.id) s where co.code = p_args ->> 'course');
    when 'search_library' then
      res := curriculum_library(p_args ->> 'query', p_args ->> 'tier') -> 'items';
      res := (select coalesce(jsonb_agg(jsonb_build_object('id', i ->> 'id', 'title', i ->> 'title', 'tier', i ->> 'tier', 'kind', i ->> 'kind',
                 'course', i ->> 'course', 'summary', i ->> 'summary', 'teks', i -> 'teks')), '[]') from jsonb_array_elements(res) i);
    when 'get_material' then
      res := curriculum_item((p_args ->> 'id')::uuid);
      if (res ->> 'allowed')::boolean then res := (res -> 'item') - 'can_approve' - 'mine'; else return res; end if;
    when 'teks_coverage' then
      res := materials_coverage();
      if not (res ->> 'allowed')::boolean then return res; end if;
      res := res -> 'courses';
    when 'draft_material' then
      res := save_curriculum_item(null, p_args ->> 'title', coalesce(p_args ->> 'kind', 'lesson'), p_args ->> 'course', null, null, p_args ->> 'summary', p_args ->> 'body',
        null, array(select jsonb_array_elements_text(coalesce(p_args -> 'teks', '[]'))), 'teacher_developed', false, null, false);
      if not (res ->> 'allowed')::boolean then return res; end if;
      update curriculum_items set ai_drafted = true where id = (res ->> 'id')::uuid;
      res := res || jsonb_build_object('note', 'Saved as a private draft in your library. Review it before you share or use it.');
    when 'draft_assignment' then
      if not _teaches((p_args ->> 'class_id')::uuid) then return refuse('learning.mcp.call', 'Only the class''s teachers draft its assignments.', p_args ->> 'class_id'); end if;
      insert into assignments (class, title, instructions, points, standards, status, created_by, ai_drafted)
      values ((p_args ->> 'class_id')::uuid, left(p_args ->> 'title', 200), p_args ->> 'instructions', (p_args ->> 'points')::numeric,
        _std_ids(array(select jsonb_array_elements_text(coalesce(p_args -> 'teks', '[]')))), 'draft', me, true) returning id into nid;
      res := jsonb_build_object('assignment', nid, 'status', 'draft', 'note', 'A draft in your gradebook. Students don''t see it until you publish it.');
  end case;
  perform write_audit('learning.mcp.call', 'Allowed', p_tool);
  return jsonb_build_object('allowed', true, 'result', res, 'label', 'AI output is a draft. A person decides (docs/security.md).');
end $$;

-- ===========================================================================
-- 6. Canva: OAuth state and per-person tokens, encrypted by the Edge Function before they reach the database
-- ===========================================================================
create table connection_oauth_states (
  state_sha256 text primary key,
  person      uuid not null references people(id),
  provider    text not null,
  verifier_enc text not null,                        -- the PKCE verifier, encrypted with TOKEN_ENCRYPTION_KEY
  return_to   text,
  created_at  timestamptz not null default now()
);
select _org_table('connection_oauth_states');
create table connection_tokens (
  person       uuid not null references people(id),
  provider     text not null,
  access_enc   text not null,                       -- encrypted with TOKEN_ENCRYPTION_KEY (AES-GCM); the database never sees the token
  refresh_enc  text,
  expires_at   timestamptz,
  updated_at   timestamptz not null default now()
);
select _org_table('connection_tokens');
create unique index connection_tokens_one on connection_tokens (org_id, person, provider);

create or replace function oauth_state_put(p_provider text, p_state text, p_verifier_enc text, p_return_to text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text[];
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  r := _connection_reasons(p_provider, array['curriculum']);
  if cardinality(r) > 0 then return refuse('learning.connection.start', array_to_string(r, ' '), p_provider); end if;
  if _token_org(p_state) is distinct from current_org() then return jsonb_build_object('allowed', false, 'reason', 'Bad state.'); end if;
  delete from connection_oauth_states where created_at < now() - interval '15 minutes';
  insert into connection_oauth_states (state_sha256, person, provider, verifier_enc, return_to)
  values (encode(sha256(convert_to(p_state, 'UTF8')), 'hex'), current_person_id(), p_provider, p_verifier_enc, p_return_to);
  return jsonb_build_object('allowed', true);
end $$;

-- Service role only (the Edge Function's callback): take the state once, store the encrypted tokens
create or replace function oauth_state_take(p_state text) returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_state); s connection_oauth_states;
begin
  if o is null then return jsonb_build_object('allowed', false); end if;
  perform set_config('k12.org', o::text, true);
  delete from connection_oauth_states where state_sha256 = encode(sha256(convert_to(p_state, 'UTF8')), 'hex') and created_at > now() - interval '15 minutes'
  returning * into s;
  if s.person is null then return jsonb_build_object('allowed', false); end if;
  return jsonb_build_object('allowed', true, 'org', o, 'person', s.person, 'provider', s.provider, 'verifier_enc', s.verifier_enc, 'return_to', s.return_to);
end $$;
create or replace function oauth_tokens_put(p_org uuid, p_person uuid, p_provider text, p_access_enc text, p_refresh_enc text, p_expires_at timestamptz)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  insert into connection_tokens (person, provider, access_enc, refresh_enc, expires_at) values (p_person, p_provider, p_access_enc, p_refresh_enc, p_expires_at)
  on conflict (org_id, person, provider) do update set access_enc = excluded.access_enc, refresh_enc = coalesce(excluded.refresh_enc, connection_tokens.refresh_enc),
    expires_at = excluded.expires_at, updated_at = now();
  return jsonb_build_object('allowed', true);
end $$;
create or replace function oauth_tokens_get(p_org uuid, p_person uuid, p_provider text) returns jsonb language plpgsql security definer set search_path = public as $$
declare t connection_tokens;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into t from connection_tokens where person = p_person and provider = p_provider;
  if t.person is null then return jsonb_build_object('allowed', false); end if;
  return jsonb_build_object('allowed', true, 'access_enc', t.access_enc, 'refresh_enc', t.refresh_enc, 'expires_at', t.expires_at);
end $$;
-- Who is calling, for the Edge Function (as the signed-in person)
create or replace function connection_whoami() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', current_person_id() is not null, 'person', current_person_id(), 'org', current_org(),
    'canva_connected', exists (select 1 from connection_tokens where person = current_person_id() and provider = 'canva'))
$$;
create or replace function disconnect_provider(p_provider text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  delete from connection_tokens where person = current_person_id() and provider = p_provider;
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 7. Reading, grants
-- ===========================================================================
create policy lms_connections_read on lms_connections for select to authenticated using (coalesce(current_level(), 0) >= 3);
create policy lti_tools_read on lti_tools for select to authenticated using (coalesce(current_level(), 0) >= 3);
create policy lti_links_read on lti_links for select to authenticated using (_teaches(class) or _enrolled(class, current_student_id()));
create policy lti_scores_read on lti_scores for select to authenticated using (exists (select 1 from lti_links l where l.id = link and _teaches(l.class)));
create policy lti_deletions_read on lti_deletion_requests for select to authenticated using (coalesce(current_level(), 0) >= 3);
-- lti_launches, lti_access_tokens, connection_oauth_states and connection_tokens have no read policy: server functions only
revoke all on lms_connections, lti_tools, lti_links, lti_launches, lti_access_tokens, lti_scores, lti_deletion_requests, connection_oauth_states, connection_tokens
  from authenticated, anon;
grant select on lms_connections, lti_tools, lti_links, lti_scores, lti_deletion_requests to authenticated;

revoke all on function _connection_fields(text), _connection_secrets(text), _connection_reasons(text, text[]), _cloud_host_ok(text, text), _lti_sub(uuid, uuid),
  _token_org(text), _lti_token(text, text, text) from public, anon, authenticated;
revoke all on function mcp_tools() from public, anon;
grant execute on function mcp_tools() to authenticated;
revoke all on function set_lms_connection(text, boolean, jsonb, text[]), connection_check(text, text[]), my_connections(), lms_connections_state(),
  attach_cloud_file(text, uuid, text, jsonb), save_lti_tool(text, text, text, text, text, text, text[], text[], boolean, boolean, boolean, text, uuid),
  set_lti_tool_status(uuid, text), request_lti_deletion(uuid, uuid, int, text), confirm_lti_deletion(uuid, text), add_lti_link(uuid, uuid, text, numeric, timestamptz),
  remove_lti_link(uuid), lti_begin_launch(uuid), class_tools(uuid), decide_lti_scores(uuid[], boolean), oneroster_import(jsonb, boolean),
  mcp_call(text, jsonb), oauth_state_put(text, text, text, text), connection_whoami(), disconnect_provider(text) from public, anon;
grant execute on function set_lms_connection(text, boolean, jsonb, text[]), connection_check(text, text[]), my_connections(), lms_connections_state(),
  attach_cloud_file(text, uuid, text, jsonb), save_lti_tool(text, text, text, text, text, text, text[], text[], boolean, boolean, boolean, text, uuid),
  set_lti_tool_status(uuid, text), request_lti_deletion(uuid, uuid, int, text), confirm_lti_deletion(uuid, text), add_lti_link(uuid, uuid, text, numeric, timestamptz),
  remove_lti_link(uuid), lti_begin_launch(uuid), class_tools(uuid), decide_lti_scores(uuid[], boolean), oneroster_import(jsonb, boolean),
  mcp_call(text, jsonb), oauth_state_put(text, text, text, text), connection_whoami(), disconnect_provider(text) to authenticated;
-- The Edge Functions' server-side steps run as service_role and are never callable from a browser
revoke all on function lti_launch_claims(text, text, text, text, text, text), lti_tool_for_client(text), lti_store_token(text, text, text[]),
  lti_line_item(text, text, text), lti_post_score(text, text, text, numeric, numeric, text, text, timestamptz, text), lti_members(text, text),
  oauth_state_take(text), oauth_tokens_put(uuid, uuid, text, text, text, timestamptz), oauth_tokens_get(uuid, uuid, text) from public, anon, authenticated;
grant execute on function lti_launch_claims(text, text, text, text, text, text), lti_tool_for_client(text), lti_store_token(text, text, text[]),
  lti_line_item(text, text, text), lti_post_score(text, text, text, numeric, numeric, text, text, timestamptz, text), lti_members(text, text),
  oauth_state_take(text), oauth_tokens_put(uuid, uuid, text, text, text, timestamptz), oauth_tokens_get(uuid, uuid, text) to service_role;

select _hand_functions_to_app();
