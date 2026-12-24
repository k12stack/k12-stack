-- Outside learning tools, finished: K12 Stack as an LTI 1.3 platform (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-outside-tools.md
--
-- 0080 wrote the platform side and nobody has used it with a real tool. This finishes it to what 1EdTech's published pages ask,
-- as far as a stand-in tool can check, and stays switched off until a district turns it on (0080: the System Architect, then policy).
-- 1. A tool has a contract with a last day, the grades and campuses it is for, and someone in the curriculum office who approved it.
--    The System Architect registers a tool and never approves it. Either can stop it with one press.
-- 2. A tool gets a made-up code for each person. A name or an email goes only when the tool is set to get it AND policy lists that
--    kind of data by name (student_names, student_email). Otherwise the tool opens without them.
-- 3. A teacher can pick an item inside a tool and put it on the class page or make it an assignment.
-- 4. A score a tool sends waits for the teacher, and says so when it is above the points, not final, or would replace a grade.
-- What was wrong in 0080 and is put right here: a tool's calls were answered after the connection or the tool was switched off; an
-- older score could replace a newer one; a score was taken for a student who had left the class; a signed request could be used twice;
-- accepting a score wiped the teacher's words, rubric marks and TEKS levels.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'outside tools: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'lms_tool_warn_days', '30', 'District choice.', 'Teaching and Learning', 'Warn before a tool''s contract ends',
       'Days before the last day of an outside tool''s contract to put it on the curriculum office''s to-do list. Students can''t open the tool once that day has passed.', 'number', 'department:curriculum_instruction', 1, 365
  from organizations o on conflict do nothing;

-- Two more kinds of connection (0695 uses them): a video meeting on a class, and videos played inside a page. Each says which services.
do $$ declare c record; begin
  select conname, pg_get_constraintdef(oid) def into c from pg_constraint where conrelid = 'lms_connections'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%google_files%';
  if position('''lti''::text' in c.def) = 0 then raise exception 'outside tools: the kinds of connection changed'; end if;
  execute format('alter table lms_connections drop constraint %I, add constraint %I %s', c.conname, c.conname, replace(c.def, '''lti''::text', '''lti''::text, ''live_class''::text, ''class_video''::text'));
end $$;
select pg_temp.swap('_connection_fields(text)', $x$    when 'lti' $x$, $x$    when 'live_class'      then array['services']
    when 'class_video'     then array['services']
    when 'lti' $x$);
select pg_temp.swap('my_connections()', $x$'canva', 'lti'$x$, $x$'canva', 'live_class', 'class_video', 'lti'$x$);
select pg_temp.swap('lms_connections_state()', $x$'canva', 'lti'$x$, $x$'canva', 'live_class', 'class_video', 'lti'$x$);
create function _outside_services(p_kind text) returns text[] language sql immutable set search_path = public as $$
  select case p_kind when 'live_class' then array['zoom', 'google_meet', 'teams'] when 'class_video' then array['youtube', 'vimeo'] end
$$;
create function _outside_name(p_service text) returns text language sql immutable set search_path = public as $$
  select case p_service when 'zoom' then 'Zoom' when 'google_meet' then 'Google Meet' when 'teams' then 'Microsoft Teams' when 'youtube' then 'YouTube' when 'vimeo' then 'Vimeo' end
$$;
-- The services the district switched on. None written: none open
create function _outside_on(p_kind text) returns text[] language sql stable security definer set search_path = public as $$
  select coalesce((select array_agg(s) from unnest(_outside_services(p_kind)) s where s = any (regexp_split_to_array(lower(trim(c.config ->> 'services')), '\s*,\s*'))), '{}') from (select 1) one left join lms_connections c on c.kind = p_kind
$$;
select pg_temp.swap('set_lms_connection(text,boolean,jsonb,text[])', $x$    if k in ('sharepoint_url', 'issuer')$x$, $x$    if k = 'services' and exists (select 1 from regexp_split_to_table(lower(trim(v #>> '{}')), '\s*,\s*') s where s <> '' and not s = any (_outside_services(p_kind))) then
      return jsonb_build_object('allowed', false, 'reason', format('Write the services with commas between. This connection knows %s.', array_to_string(_outside_services(p_kind), ', ')));
    end if;
    if k in ('sharepoint_url', 'issuer')$x$);

-- ===========================================================================
-- 1. The tools, who approved each, and for whom
-- ===========================================================================
alter table lti_tools
  add column purpose         text not null default 'learning' check (purpose in ('learning', 'video', 'locked_test', 'copying_check')),
  add column gets            text check (length(gets) <= 1000),                 -- what its maker says it collects, in plain words
  add column grades          text[] not null default '{}',                      -- none: every grade
  add column contract        uuid references records(id),                       -- the contract in Purchasing's own list; its last day is read from there
  add column contract_ends   date,                                              -- for a contract that is not in that list
  add column pick_uri        text check (pick_uri ~* '^https://'),              -- where a teacher picks an item; none: the tool has no such page
  add column approved_by     uuid references people(id),
  add column approved_at     timestamptz,
  add column stopped_by      uuid references people(id),
  add column stopped_at      timestamptz,
  add column stopped_why     text;
alter table lti_tools drop constraint lti_tools_scopes_check,
  add constraint lti_tools_scopes_check check (scopes <@ array['ags_lineitem', 'ags_score', 'ags_result', 'nrps']);

create table lti_tool_campuses (                                                -- none for a tool: every campus
  id      uuid primary key default gen_random_uuid(),
  tool    uuid not null references lti_tools(id) on delete cascade,
  campus  uuid not null references records(id)
);
select _org_table('lti_tool_campuses');
create unique index lti_tool_campuses_once on lti_tool_campuses (tool, campus);

create table lti_tool_requests (                                                -- a teacher asks for a tool
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (length(trim(name)) between 1 and 200),
  address     text check (address ~* '^https://' and length(address) <= 500),
  why         text not null check (length(trim(why)) between 1 and 2000),
  asked_by    uuid not null references people(id),
  asked_at    timestamptz not null default now(),
  status      text not null default 'waiting' check (status in ('waiting', 'looking', 'declined', 'approved')),
  answer      text check (length(answer) <= 2000),
  answered_by uuid references people(id),
  answered_at timestamptz
);
select _org_table('lti_tool_requests');
select _legal_hold_guard_on('lti_tool_requests');

alter table lti_links
  add column purpose     text not null default 'learning' check (purpose in ('learning', 'video', 'locked_test', 'copying_check')),
  add column url         text check (url ~* '^https://' and length(url) <= 2000),   -- the item's own address inside the tool, when it gave one
  add column item        uuid references class_items(id) on delete set null deferrable initially immediate,        -- the page of the class it opens from
  add column resource_id text check (length(resource_id) <= 255),                   -- the tool's own words for its gradebook column
  add column tag         text check (length(tag) <= 255);
create index on lti_links (class) where status = 'active';
create index on lti_links (assignment) where assignment is not null;
create index on lti_links (item) where item is not null;

alter table lti_launches alter column link drop not null,
  add column kind      text not null default 'open' check (kind in ('open', 'pick')),
  add column tool      uuid references lti_tools(id),                               -- for a pick, which has no link yet
  add column class     uuid references classes(id),
  add column picked_at timestamptz,
  add constraint lti_launches_what check (case kind when 'open' then link is not null else tool is not null and class is not null and role = 'instructor' end);

create table lti_picks (                                                        -- what a teacher picked, until they place it or drop it
  id           uuid primary key default gen_random_uuid(),
  tool         uuid not null references lti_tools(id),
  class        uuid not null references classes(id),
  person       uuid not null references people(id),
  title        text not null check (length(title) between 1 and 300),
  about        text check (length(about) <= 4000),
  url          text check (url ~* '^https://' and length(url) <= 2000),
  custom       jsonb not null default '{}',
  points       numeric check (points > 0 and points <= 10000),
  resource_id  text,
  tag          text,
  due_at       timestamptz,
  picked_at    timestamptz not null default now(),
  status       text not null default 'waiting' check (status in ('waiting', 'placed', 'dropped')),
  link         uuid references lti_links(id)
);
select _org_table('lti_picks');
create index on lti_picks (class) where status = 'waiting';

create table lti_assertions (                                                   -- signed requests already used, kept only until they run out
  id         uuid primary key default gen_random_uuid(),
  tool       uuid not null references lti_tools(id) on delete cascade,
  mark       text not null,                                                      -- the SHA-256 of the request's own id
  expires_at timestamptz not null
);
select _org_table('lti_assertions');
create unique index lti_assertions_once on lti_assertions (tool, mark);

create table lti_keys (                                                         -- which key signed for this district, and how old it is. Never the key
  id         uuid primary key default gen_random_uuid(),
  kid        text not null check (length(kid) between 1 and 200),
  made_on    date,
  first_used timestamptz not null default now(),
  last_used  timestamptz not null default now()
);
select _org_table('lti_keys');
create unique index lti_keys_once on lti_keys (org_id, kid);

-- The last day of its contract: from Purchasing's list when it is there
create function _lti_ends(t lti_tools) returns date language sql stable security definer set search_path = public as $$
  select case when t.contract is not null then (select c.ends from contract_terms c where c.contract = t.contract) else t.contract_ends end
$$;
create function _lti_today() returns date language sql stable security definer set search_path = public as $$ select (now() at time zone _tz())::date $$;

-- Whether a copy of the demo is being shown, so the words are the same everywhere
create function _outside_off(p_kind text, p_data text[] default '{}') returns text language plpgsql stable security definer set search_path = public as $$
declare r text[] := _connection_reasons(p_kind, p_data);
begin
  if cardinality(r) = 0 then return null; end if;
  if (select kind from organizations where id = current_org()) is distinct from 'district' then return 'Not connected in this demo.'; end if;
  return array_to_string(r, ' ');
end $$;

-- Why this tool can't be opened in this class, or null. For a student it asks more: the contract, its last day, their grade and what policy
-- lets the tool have.
create function _lti_closed(t lti_tools, p_class uuid, p_student uuid default null) returns text language plpgsql stable security definer set search_path = public as $$
declare c classes; g text[]; off text; ends date := _lti_ends(t);
begin
  if t.id is null or t.status <> 'active' then return 'This tool has been stopped.'; end if;
  if t.approved_at is null then return 'The curriculum office hasn''t approved this tool yet.'; end if;
  select * into c from classes where id = p_class;
  if exists (select 1 from lti_tool_campuses x where x.tool = t.id) and not exists (select 1 from lti_tool_campuses x where x.tool = t.id and x.campus = c.campus) then return 'This tool isn''t approved for this campus.'; end if;
  if t.grades <> '{}' then
    if p_student is not null then g := array(select grade from students where id = p_student); else select grade_levels into g from courses where id = c.course; end if;
    if not (coalesce(g, '{}') && t.grades) then return 'This tool isn''t approved for this grade.'; end if;
  end if;
  if p_student is not null then
    if not t.student_launch then return 'Students can''t open this tool. It is for teachers.'; end if;
    if ends is null then return 'Students can''t open this tool until the district''s contract with its maker, and its last day, are on file.'; end if;
    if ends < _lti_today() then return 'The district''s contract for this tool has ended.'; end if;
  end if;
  off := _outside_off('lti', case when p_student is not null then array['student_pii'] else '{}' end);
  return case when off is null or p_student is null or off = 'Not connected in this demo.' then off else 'Your district hasn''t connected this.' end;
end $$;

-- What a tool really gets about a student: names and email need their own line in policy, besides the tool's own setting
create function _lti_sends(t lti_tools, p_what text) returns boolean language sql stable security definer set search_path = public as $$
  select case p_what when 'name' then t.send_name and cardinality(_connection_reasons('lti', '{student_names}')) = 0
                     when 'email' then t.send_email and cardinality(_connection_reasons('lti', '{student_email}')) = 0 end
$$;
create function _lti_gets(t lti_tools) returns text language sql stable security definer set search_path = public as $$
  select 'A made-up code for each person, whether they are a teacher or a student, and the name of the class.'
    || case when _lti_sends(t, 'name') then ' Students'' names.' when t.send_name then ' It is set to get students'' names, but policy doesn''t list them, so they are not sent.' else ' No student''s name.' end
    || case when _lti_sends(t, 'email') then ' Students'' email addresses.' when t.send_email then ' It is set to get email addresses, but policy doesn''t list them, so they are not sent.' else ' No email address.' end
    || case when t.send_name or t.send_email then ' The same goes for teachers, whose details follow the tool''s own setting.' else '' end
    || case when 'nrps' = any (t.scopes) then ' It can ask for the class list, by those codes.' else '' end
    || case when t.purpose = 'copying_check' then ' It sends no score here.' when 'ags_score' = any (t.scopes) then ' It sends back scores, which wait for the teacher.' else ' It sends back no scores.' end
$$;

-- Who decides about tools
create function _lti_office() returns boolean language sql stable security definer set search_path = public as $$ select coalesce(has_capability(current_person_id(), 'learning.content.manage'), false) $$;

-- Changing what is registered takes the approval back: someone approved the old one
select pg_temp.swap('save_lti_tool(text,text,text,text,text,text,text[],text[],boolean,boolean,boolean,text,uuid)', $x$dpa_reference = nullif(trim(p_dpa_reference), '') where id = p_id$x$,
  $x$dpa_reference = nullif(trim(p_dpa_reference), ''), approved_by = null, approved_at = null where id = p_id$x$);
create or replace function set_lti_tool_status(p_id uuid, p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('core.lti.tool', 'Only the System Architect changes LTI tools.', p_id::text); end if;
  if p_status not in ('active', 'disabled') then return jsonb_build_object('allowed', false, 'reason', 'Active or disabled.'); end if;
  if p_status = 'disabled' then return stop_lti_tool(p_id); end if;
  -- Started again after a stop: the curriculum office looks at it again first
  update lti_tools set status = 'active', approved_by = case when stopped_at is null then approved_by end, approved_at = case when stopped_at is null then approved_at end, stopped_by = null, stopped_at = null, stopped_why = null
   where id = p_id;
  perform write_audit('core.lti.tool', 'Allowed', p_id::text || ' ' || p_status);
  return jsonb_build_object('allowed', true);
end $$;

create function stop_lti_tool(p_id uuid, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare t lti_tools;
begin
  if not (coalesce(current_level(), 0) = 6 or _lti_office()) then return refuse('core.lti.tool', 'The System Architect or Curriculum and Instruction stops a tool.', p_id::text); end if;
  update lti_tools set status = 'disabled', stopped_by = current_person_id(), stopped_at = now(), stopped_why = left(nullif(trim(p_why), ''), 1000) where id = p_id returning * into t;
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such tool.'); end if;
  delete from lti_access_tokens where tool = t.id;                               -- nothing it already holds works any more
  perform write_audit('core.lti.tool', 'Allowed', format('%s stopped', t.id));
  return jsonb_build_object('allowed', true);
end $$;

-- What the Architect adds to a registered tool: what it is for, where a teacher picks an item, and what its maker says it collects
create function set_lti_tool_more(p_id uuid, p_purpose text, p_pick_uri text default null, p_gets text default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('core.lti.tool', 'Only the System Architect registers LTI tools.', p_id::text); end if;
  if coalesce(p_purpose, '') not in ('learning', 'video', 'locked_test', 'copying_check') then return jsonb_build_object('allowed', false, 'reason', 'Choose what the tool is for.'); end if;
  if nullif(trim(p_pick_uri), '') is not null and trim(p_pick_uri) !~* '^https://' then return jsonb_build_object('allowed', false, 'reason', 'The address starts with https://.'); end if;
  if length(p_gets) > 1000 then return jsonb_build_object('allowed', false, 'reason', 'Keep it under 1,000 letters.'); end if;
  if exists (select 1 from lti_links where tool = p_id and status = 'active' and purpose <> p_purpose) then return jsonb_build_object('allowed', false, 'reason', 'Classes already use this tool for something else. Register it again for the new use.'); end if;
  update lti_tools set purpose = p_purpose, pick_uri = nullif(trim(p_pick_uri), ''), gets = nullif(trim(p_gets), ''), approved_by = null, approved_at = null where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No such tool.'); end if;
  perform write_audit('core.lti.tool', 'Allowed', format('%s for %s', p_id, p_purpose));
  return jsonb_build_object('allowed', true);
end $$;

-- The curriculum office approves a registered tool. The System Architect approves nothing, and nobody approves what they registered.
create function approve_lti_tool(p_id uuid, p_students boolean default false, p_grades text[] default '{}', p_campuses text[] default '{}', p_contract text default null, p_paper text default null, p_ends date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t lti_tools; con uuid; ends date; camps uuid[]; g text[]; x text;
begin
  select * into t from lti_tools where id = p_id for update;
  if not _lti_office() or coalesce(current_level(), 0) = 6 then return refuse('learning.tool.approve', 'Curriculum and Instruction approves an outside tool.', p_id::text); end if;
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such tool.'); end if;
  if t.created_by is not null and _same_person(t.created_by, me) then return refuse('learning.tool.approve', 'Someone else approves a tool you registered.', p_id::text); end if;
  if t.status <> 'active' then return jsonb_build_object('allowed', false, 'reason', 'This tool is stopped. The System Architect starts it again first.'); end if;
  g := array(select distinct trim(y) from unnest(coalesce(p_grades, '{}')) y where trim(y) <> '');
  foreach x in array g loop if not exists (select 1 from courses where x = any (grade_levels)) and not exists (select 1 from students where grade = x) then return jsonb_build_object('allowed', false, 'reason', format('There is no grade %s here. Write grades like 6, 7, 8.', x)); end if; end loop;
  camps := array(select r.id from unnest(coalesce(p_campuses, '{}')) y join records r on r.id::text = trim(y) and r.kind = 'location');
  if cardinality(camps) <> (select count(*) from unnest(coalesce(p_campuses, '{}')) y where trim(y) <> '') then return jsonb_build_object('allowed', false, 'reason', 'Choose campuses from the list.'); end if;
  if nullif(trim(p_contract), '') is not null then
    select r.id, c.ends into con, ends from records r join contract_terms c on c.contract = r.id where r.id::text = trim(p_contract);
    if con is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a contract from the list, or write what it is called.'); end if;
  else ends := p_ends; end if;
  if coalesce(p_students, false) then
    if con is null and nullif(trim(p_paper), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Students can open a tool only with the district''s contract on file (TEC §32.153(d)). Choose it, or write what it is called.'); end if;
    if ends is null then return jsonb_build_object('allowed', false, 'reason', 'Give the contract''s last day. Students can''t open the tool after it.'); end if;
    if ends < _lti_today() then return jsonb_build_object('allowed', false, 'reason', 'That contract has already ended.'); end if;
  end if;
  update lti_tools set student_launch = coalesce(p_students, false), grades = g, contract = con, contract_ends = case when con is null then p_ends end,
         dpa_reference = coalesce(nullif(trim(p_paper), ''), (select name from records where id = con), dpa_reference), approved_by = me, approved_at = now() where id = t.id;
  delete from lti_tool_campuses where tool = t.id;
  insert into lti_tool_campuses (tool, campus) select t.id, y from (select distinct unnest(camps) y) z;
  update lti_tool_requests set status = 'approved', answer = coalesce(answer, 'It is approved. Add it from Class tools.'), answered_by = me, answered_at = now() where status in ('waiting', 'looking') and lower(trim(name)) = lower(trim(t.name));
  perform write_audit('learning.tool.approve', 'Allowed', format('%s students=%s until %s', t.id, coalesce(p_students, false), ends));
  return jsonb_build_object('allowed', true, 'ends', ends);
end $$;

create function ask_for_tool(p_name text, p_why text, p_address text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); i uuid;
begin
  if not coalesce(has_capability(me, 'learning.class.teach'), false) then return refuse('learning.tool.ask', 'Teachers ask for a tool.', left(p_name, 60)); end if;
  if coalesce(trim(p_name), '') = '' or coalesce(trim(p_why), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the tool and say what your class would do with it.'); end if;
  if nullif(trim(p_address), '') is not null and trim(p_address) !~* '^https://\S+$' then return jsonb_build_object('allowed', false, 'reason', 'The address starts with https:// and has no spaces.'); end if;
  if exists (select 1 from lti_tool_requests where asked_by = me and status in ('waiting', 'looking') and lower(trim(name)) = lower(trim(p_name))) then return jsonb_build_object('allowed', false, 'reason', 'You already asked for this one.'); end if;
  if (select count(*) from lti_tool_requests where asked_by = me and asked_at > now() - interval '1 day') >= 10 then return jsonb_build_object('allowed', false, 'reason', 'That is ten in a day. Try again tomorrow.'); end if;
  insert into lti_tool_requests (name, why, address, asked_by) values (left(trim(p_name), 200), left(trim(p_why), 2000), nullif(trim(p_address), ''), me) returning id into i;
  return jsonb_build_object('allowed', true, 'id', i);
end $$;
create function answer_tool_request(p_id uuid, p_status text, p_answer text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r lti_tool_requests;
begin
  if not _lti_office() then return refuse('learning.tool.ask', 'Curriculum and Instruction answers a request for a tool.', p_id::text); end if;
  if coalesce(p_status, '') not in ('looking', 'declined') then return jsonb_build_object('allowed', false, 'reason', 'Say you are looking at it, or that the answer is no. Approving the tool answers yes.'); end if;
  if coalesce(trim(p_answer), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Write a line back to the teacher.'); end if;
  select * into r from lti_tool_requests where id = p_id;
  if r.id is null or r.status not in ('waiting', 'looking') then return jsonb_build_object('allowed', false, 'reason', 'That one has its answer.'); end if;
  if _same_person(r.asked_by, current_person_id()) then return refuse('learning.tool.ask', 'Someone else answers your request.', p_id::text); end if;
  update lti_tool_requests set status = p_status, answer = left(trim(p_answer), 2000), answered_by = current_person_id(), answered_at = now() where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 2. Opening a tool
-- ===========================================================================
create function _lti_start(t lti_tools, p_launch uuid, p_hint text, p_target text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'login_url', t.oidc_login_url, 'params', jsonb_build_object(
    'iss', coalesce((select config ->> 'issuer' from lms_connections where kind = 'lti'), ''),
    'login_hint', current_org()::text || '.' || p_launch::text, 'lti_message_hint', p_hint, 'target_link_uri', p_target,
    'client_id', t.client_id, 'lti_deployment_id', t.deployment_id))
$$;
-- Why this student can't open this link now, or null: the tool itself, then the work or the page it is on
create function _lti_waits(l lti_links, t lti_tools, p_student uuid) returns text language plpgsql stable security definer set search_path = public as $$
declare a assignments; i class_items; w text;
begin
  if not _enrolled(l.class, p_student) or not exists (select 1 from classes where id = l.class and status = 'active') then return 'That tool isn''t in one of your classes.'; end if;
  if l.assignment is not null then
    select * into a from assignments where id = l.assignment;
    if not _visible(a) or not _assigned(a, p_student) then return 'This work isn''t open to you.'; end if;
    if a.status = 'closed' then return 'This work is closed.'; end if;
    w := _work_waits(a.id, p_student) ->> 'reason';
  elsif l.item is not null then
    select * into i from class_items where id = l.item;
    if not _item_open(i) or (i.unit is not null and not (select _unit_open(u) from class_units u where u.id = i.unit)) then return 'This isn''t open yet.'; end if;
    w := _item_waits(i, p_student) ->> 'reason';
  end if;
  return coalesce(w, _lti_closed(t, l.class, p_student));
end $$;
create or replace function lti_begin_launch(p_link uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare l lti_links; t lti_tools; me uuid := current_person_id(); st uuid := current_student_id(); role text; hint text; lid uuid; why text;
begin
  select * into l from lti_links where id = p_link and status = 'active';
  if l.id is null then return jsonb_build_object('allowed', false, 'reason', 'That tool isn''t in this class.'); end if;
  select * into t from lti_tools where id = l.tool;
  if me is not null and _teaches(l.class, me) then role := 'instructor'; why := _lti_closed(t, l.class);
  elsif st is not null and _enrolled(l.class, st) then role := 'learner'; why := _lti_waits(l, t, st);
  else return refuse('learning.lti.launch', 'Only the class''s teachers and students open its tools.', p_link::text); end if;
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  hint := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  insert into lti_launches (link, person, student, role, hint_sha256) values (l.id, case when role = 'instructor' then me end, case when role = 'learner' then st end,
    role, encode(sha256(convert_to(hint, 'UTF8')), 'hex')) returning id into lid;
  return _lti_start(t, lid, hint, coalesce(l.url, t.target_link_uri));
end $$;

-- A teacher opens the tool to pick something in it for this class
create function lti_begin_pick(p_class uuid, p_tool uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare t lti_tools; me uuid := current_person_id(); hint text; lid uuid; why text;
begin
  if me is null or not _teaches(p_class, me) then return refuse('learning.lti.link', 'Only the class''s teachers add tools to it.', p_class::text); end if;
  select * into t from lti_tools where id = p_tool;
  why := _lti_closed(t, p_class);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if t.pick_uri is null or t.purpose not in ('learning', 'video') then return jsonb_build_object('allowed', false, 'reason', 'This tool has no page for picking an item. Add it to the class whole.'); end if;
  hint := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  insert into lti_launches (kind, tool, class, person, role, hint_sha256) values ('pick', t.id, p_class, me, 'instructor', encode(sha256(convert_to(hint, 'UTF8')), 'hex')) returning id into lid;
  return _lti_start(t, lid, hint, t.pick_uri);
end $$;

-- Step 2, from the LTI Edge Function after the tool's own request: the claims to sign. Used once, within five minutes, and everything
-- that was true at the press is checked again, so a tool stopped a minute ago doesn't open.
create or replace function lti_launch_claims(p_login_hint text, p_message_hint text, p_client_id text, p_redirect_uri text, p_nonce text, p_base_url text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_login_hint); x lti_launches; l lti_links; t lti_tools; c classes; co courses; sub text; claims jsonb; named boolean; mailed boolean; ref text;
  who_name text; who_given text; who_family text; who_email text; ags text[]; ns constant text := 'https://purl.imsglobal.org/spec/lti/claim/';
begin
  if o is null or coalesce(p_nonce, '') = '' or length(p_nonce) > 1000 or split_part(p_login_hint, '.', 2) !~ '^[0-9a-f-]{36}$' then return jsonb_build_object('allowed', false, 'reason', 'invalid_request'); end if;
  perform set_config('k12.org', o::text, true);
  select * into x from lti_launches where id = split_part(p_login_hint, '.', 2)::uuid
     and hint_sha256 = encode(sha256(convert_to(coalesce(p_message_hint, ''), 'UTF8')), 'hex') for update;
  if x.id is null or x.used_at is not null or x.created_at < now() - interval '5 minutes' then
    return jsonb_build_object('allowed', false, 'reason', 'login_required');
  end if;
  if x.kind = 'open' then select * into l from lti_links where id = x.link and status = 'active'; if l.id is null then return jsonb_build_object('allowed', false, 'reason', 'login_required'); end if; end if;
  select * into t from lti_tools where id = coalesce(x.tool, l.tool);
  if t.client_id is distinct from p_client_id or not coalesce(p_redirect_uri = any (t.redirect_uris), false) or t.status is distinct from 'active' then
    return jsonb_build_object('allowed', false, 'reason', 'unauthorized_client');
  end if;
  select * into c from classes where id = coalesce(x.class, l.class);
  if (case when x.role = 'learner' then _lti_waits(l, t, x.student) else _lti_closed(t, c.id) end) is not null then return jsonb_build_object('allowed', false, 'reason', 'login_required'); end if;
  update lti_launches set used_at = now() where id = x.id;
  select * into co from courses where id = c.course;
  if x.role = 'learner' then
    sub := _lti_sub(t.id, x.student); named := _lti_sends(t, 'name'); mailed := _lti_sends(t, 'email');
    select first_name || ' ' || last_name, first_name, last_name, email into who_name, who_given, who_family, who_email from students where id = x.student;
  else
    sub := _lti_sub(t.id, x.person); named := t.send_name; mailed := t.send_email;
    select full_name, split_part(full_name, ' ', 1), nullif(regexp_replace(full_name, '^\S+\s*', ''), ''), email into who_name, who_given, who_family, who_email
      from people where id = x.person;
  end if;
  claims := jsonb_build_object('aud', t.client_id, 'azp', t.client_id, 'sub', sub, 'nonce', p_nonce,
    ns || 'version', '1.3.0', ns || 'deployment_id', t.deployment_id,
    ns || 'roles', jsonb_build_array(case x.role when 'instructor' then 'http://purl.imsglobal.org/vocab/lis/v2/membership#Instructor' else 'http://purl.imsglobal.org/vocab/lis/v2/membership#Learner' end),
    ns || 'context', jsonb_build_object('id', c.id, 'label', co.code, 'title', c.name, 'type', jsonb_build_array('http://purl.imsglobal.org/vocab/lis/v2/course#CourseOffering')),
    ns || 'tool_platform', jsonb_build_object('guid', o, 'name', (select name from organizations where id = o), 'product_family_code', 'k12-stack'),
    ns || 'launch_presentation', jsonb_build_object('document_target', 'window'));
  if x.kind = 'pick' then
    claims := claims || jsonb_build_object(ns || 'message_type', 'LtiDeepLinkingRequest', ns || 'target_link_uri', t.pick_uri,
      'https://purl.imsglobal.org/spec/lti-dl/claim/deep_linking_settings', jsonb_build_object('deep_link_return_url', p_base_url || '/pick/' || o || '.' || x.id,
        'accept_types', jsonb_build_array('ltiResourceLink'), 'accept_presentation_document_targets', jsonb_build_array('window'), 'accept_multiple', true,
        'accept_lineitem', 'ags_score' = any (t.scopes), 'auto_create', false, 'data', p_message_hint));
  else
    claims := claims || jsonb_build_object(ns || 'message_type', 'LtiResourceLinkRequest', ns || 'target_link_uri', coalesce(l.url, t.target_link_uri),
      ns || 'resource_link', jsonb_build_object('id', l.id, 'title', l.title), ns || 'custom', l.custom);
    ref := o || '.' || l.id;
    ags := array(select case s when 'ags_lineitem' then 'https://purl.imsglobal.org/spec/lti-ags/scope/lineitem.readonly' when 'ags_result' then 'https://purl.imsglobal.org/spec/lti-ags/scope/result.readonly'
                               when 'ags_score' then 'https://purl.imsglobal.org/spec/lti-ags/scope/score' end
                   from unnest(t.scopes) s where s like 'ags_%');
    -- A copying check never gets the way to send a score
    if cardinality(ags) > 0 and l.assignment is not null and l.purpose <> 'copying_check' then
      claims := claims || jsonb_build_object('https://purl.imsglobal.org/spec/lti-ags/claim/endpoint', jsonb_build_object('scope', to_jsonb(ags),
        'lineitems', p_base_url || '/ags/' || ref || '/lineitems', 'lineitem', p_base_url || '/ags/' || ref || '/lineitem'));
    end if;
    if 'nrps' = any (t.scopes) then
      claims := claims || jsonb_build_object('https://purl.imsglobal.org/spec/lti-nrps/claim/namesroleservice', jsonb_build_object(
        'context_memberships_url', p_base_url || '/nrps/' || ref || '/memberships', 'service_versions', jsonb_build_array('2.0')));
    end if;
  end if;
  if named then claims := claims || jsonb_strip_nulls(jsonb_build_object('name', who_name, 'given_name', who_given, 'family_name', who_family)); end if;
  if mailed and who_email is not null then claims := claims || jsonb_build_object('email', who_email); end if;
  perform write_audit('learning.lti.launch', 'Allowed', format('%s %s %s', t.name, x.role, coalesce(l.id, x.id)));
  return jsonb_build_object('allowed', true, 'redirect_uri', p_redirect_uri, 'claims', claims, 'may_name', named);
end $$;

-- The Edge Function says which key it signed with, so the office can see how old it is. Never the key itself.
create function lti_note_key(p_login_hint text, p_kid text, p_made_on date) returns void language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_login_hint);
begin
  if o is null or coalesce(p_kid, '') = '' or length(p_kid) > 200 then return; end if;
  perform set_config('k12.org', o::text, true);
  insert into lti_keys (kid, made_on) values (p_kid, p_made_on) on conflict (org_id, kid) do update set last_used = now(), made_on = coalesce(excluded.made_on, lti_keys.made_on);
end $$;

-- ===========================================================================
-- 3. Picking an item in a tool (LTI Deep Linking 2.0)
-- ===========================================================================
-- From the Edge Function, once the tool's signature is checked. The items wait on the class until the teacher places them.
create function lti_take_pick(p_ref text, p_client_id text, p_deployment_id text, p_data text, p_items jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_ref); x lti_launches; t lti_tools; i jsonb; n int := 0; ttl text; link_ text; pts numeric; cust jsonb;
begin
  if o is null or split_part(p_ref, '.', 2) !~ '^[0-9a-f-]{36}$' then return jsonb_build_object('allowed', false, 'reason', 'invalid_request'); end if;
  perform set_config('k12.org', o::text, true);
  select * into x from lti_launches where id = split_part(p_ref, '.', 2)::uuid and kind = 'pick'
     and hint_sha256 = encode(sha256(convert_to(coalesce(p_data, ''), 'UTF8')), 'hex') for update;
  if x.id is null or x.used_at is null or x.picked_at is not null or x.used_at < now() - interval '2 hours' then return jsonb_build_object('allowed', false, 'reason', 'expired'); end if;
  select * into t from lti_tools where id = x.tool;
  if t.client_id is distinct from p_client_id or t.deployment_id is distinct from p_deployment_id then return jsonb_build_object('allowed', false, 'reason', 'unauthorized_client'); end if;
  if not _teaches(x.class, x.person) or _lti_closed(t, x.class) is not null then return jsonb_build_object('allowed', false, 'reason', 'expired'); end if;
  update lti_launches set picked_at = now() where id = x.id;
  for i in select y from jsonb_array_elements(case when jsonb_typeof(p_items) = 'array' then p_items else '[]' end) with ordinality z(y, k) where y ->> 'type' = 'ltiResourceLink' order by k limit 20 loop
    link_ := nullif(trim(i ->> 'url'), '');
    continue when link_ is not null and (link_ !~* '^https://[^\s]+$' or length(link_) > 2000);
    ttl := left(coalesce(nullif(trim(i ->> 'title'), ''), nullif(trim(i -> 'lineItem' ->> 'label'), ''), t.name), 300);
    pts := case when jsonb_typeof(i -> 'lineItem' -> 'scoreMaximum') = 'number' and 'ags_score' = any (t.scopes) then (i -> 'lineItem' ->> 'scoreMaximum')::numeric end;
    if pts is not null and not (pts > 0 and pts <= 10000) then pts := null; end if;
    select coalesce(jsonb_object_agg(key, left(value #>> '{}', 500)), '{}') into cust from (select key, value from jsonb_each(case when jsonb_typeof(i -> 'custom') = 'object' then i -> 'custom' else '{}' end)
      where jsonb_typeof(value) in ('string', 'number', 'boolean') and length(key) <= 100 order by key limit 30) z;
    insert into lti_picks (tool, class, person, title, about, url, custom, points, resource_id, tag, due_at)
    values (t.id, x.class, x.person, ttl, left(nullif(trim(i ->> 'text'), ''), 4000), link_, cust, pts, left(i -> 'lineItem' ->> 'resourceId', 255), left(i -> 'lineItem' ->> 'tag', 255),
            case when i -> 'submission' ->> 'endDateTime' ~ '^\d{4}-\d\d-\d\dT\d\d:\d\d(:\d\d(\.\d+)?)?(Z|[+-]\d\d:?\d\d)$' then (i -> 'submission' ->> 'endDateTime')::timestamptz end);
    n := n + 1;
  end loop;
  perform write_audit('learning.lti.pick', 'Allowed', format('%s %s items', t.id, n));
  return jsonb_build_object('allowed', true, 'items', n);
exception when datetime_field_overflow or invalid_datetime_format or numeric_value_out_of_range then return jsonb_build_object('allowed', false, 'reason', 'invalid_request');
end $$;

-- The teacher places what they picked: on the class page, or as an assignment with a gradebook column. Both start as drafts.
create function place_lti_pick(p_id uuid, p_as text, p_title text default null, p_unit uuid default null, p_points numeric default null, p_due_date date default null, p_publish boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p lti_picks; t lti_tools; r jsonb; aid uuid; iid uuid; lid uuid; why text; ttl text;
begin
  select * into p from lti_picks where id = p_id for update;
  if p.id is null or not _teaches(p.class) then return refuse('learning.lti.link', 'Only the class''s teachers add tools to it.', p_id::text); end if;
  if p.status <> 'waiting' then return jsonb_build_object('allowed', false, 'reason', 'That one is already on the class page.'); end if;
  select * into t from lti_tools where id = p.tool;
  if p_as = 'drop' then update lti_picks set status = 'dropped' where id = p.id; return jsonb_build_object('allowed', true); end if;
  why := _lti_closed(t, p.class);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  ttl := left(coalesce(nullif(trim(p_title), ''), p.title), 300);
  if p_as = 'work' then
    if p_points is not null and p_points <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Points are more than 0.'); end if;
    r := save_assignment(p.class, ttl, p.about, null, coalesce(p_points, p.points), case when p_due_date is null then p.due_at end, p_due_date, '{}', coalesce(p_publish, false), null, null, 'none');
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
    aid := (r ->> 'id')::uuid;
    if p_unit is not null then r := save_class_item(p.class, 'work', null, p_unit, p_assignment => aid); if not coalesce((r ->> 'allowed')::boolean, false) then raise exception '%', r ->> 'reason'; end if; end if;
  elsif p_as = 'page' then
    r := save_class_item(p.class, 'page', ttl, p_unit, p.about, p_published => coalesce(p_publish, false));
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
    iid := (r ->> 'id')::uuid;
  else return jsonb_build_object('allowed', false, 'reason', 'Put it on the class page, or make it an assignment.'); end if;
  insert into lti_links (class, tool, title, assignment, item, custom, url, purpose, resource_id, tag, created_by)
  values (p.class, p.tool, ttl, aid, iid, p.custom, p.url, t.purpose, p.resource_id, p.tag, current_person_id()) returning id into lid;
  update lti_picks set status = 'placed', link = lid where id = p.id;
  perform write_audit('learning.lti.link', 'Allowed', lid::text);
  return jsonb_build_object('allowed', true, 'id', lid, 'assignment', aid, 'item', iid);
end $$;

-- ===========================================================================
-- 4. What a tool may ask for afterwards: a key for an hour, the class list, its column, a score
-- ===========================================================================
create or replace function lti_tool_for_client(p_client_id text) returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_client_id); t lti_tools;
begin
  if o is null then return jsonb_build_object('allowed', false); end if;
  perform set_config('k12.org', o::text, true);
  select * into t from lti_tools where client_id = p_client_id and status = 'active' and approved_at is not null;
  if t.id is null or cardinality(_connection_reasons('lti', '{}')) > 0 then return jsonb_build_object('allowed', false); end if;
  return jsonb_build_object('allowed', true, 'tool', t.id, 'jwks_url', t.jwks_url, 'scopes', to_jsonb(t.scopes));
end $$;

-- A signed request is good once. The Edge Function calls this after it has checked the signature.
create function lti_take_assertion(p_client_id text, p_jti text, p_expires timestamptz) returns jsonb language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_client_id); t lti_tools; n int;
begin
  if o is null or coalesce(p_jti, '') = '' or length(p_jti) > 1000 or p_expires is null or p_expires > now() + interval '1 day' then return jsonb_build_object('allowed', false); end if;
  perform set_config('k12.org', o::text, true);
  select * into t from lti_tools where client_id = p_client_id;
  if t.id is null then return jsonb_build_object('allowed', false); end if;
  delete from lti_assertions where expires_at < now() - interval '10 minutes';
  insert into lti_assertions (tool, mark, expires_at) values (t.id, encode(sha256(convert_to(p_jti, 'UTF8')), 'hex'), p_expires) on conflict do nothing;
  get diagnostics n = row_count;
  return jsonb_build_object('allowed', n = 1);
end $$;

create or replace function lti_store_token(p_client_id text, p_token_sha256 text, p_scopes text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t lti_tools; granted text[];
begin
  if p_token_sha256 !~ '^[0-9a-f]{64}$' or not (lti_tool_for_client(p_client_id) ->> 'allowed')::boolean then return jsonb_build_object('allowed', false); end if;
  select * into t from lti_tools where client_id = p_client_id;
  granted := array(select distinct s from unnest(coalesce(p_scopes, '{}')) s where s = any (t.scopes));
  if cardinality(granted) = 0 then return jsonb_build_object('allowed', false); end if;
  insert into lti_access_tokens (token_sha256, tool, scopes, expires_at) values (p_token_sha256, t.id, granted, now() + interval '1 hour');
  delete from lti_access_tokens where expires_at < now() - interval '1 day';
  return jsonb_build_object('allowed', true, 'scopes', to_jsonb(granted), 'expires_in', 3600);
end $$;

-- Every call a tool makes is checked again against today: the connection, the tool, its approval, its class
create or replace function _lti_token(p_token text, p_link_ref text, p_scope text, out ok boolean, out tool uuid, out link lti_links) language plpgsql security definer set search_path = public as $$
declare o uuid := _token_org(p_token); tk lti_access_tokens; t lti_tools;
begin
  ok := false;
  if o is null or o is distinct from _token_org(p_link_ref) or split_part(p_link_ref, '.', 2) !~ '^[0-9a-f-]{36}$' then return; end if;
  perform set_config('k12.org', o::text, true);
  select * into tk from lti_access_tokens where token_sha256 = encode(sha256(convert_to(p_token, 'UTF8')), 'hex') and expires_at > now();
  if tk.token_sha256 is null or not (p_scope = any (tk.scopes)) then return; end if;
  select * into link from lti_links where id = split_part(p_link_ref, '.', 2)::uuid and lti_links.tool = tk.tool and status = 'active';
  select * into t from lti_tools where id = tk.tool;
  if link.id is null or not exists (select 1 from classes where id = link.class and status = 'active') or not (p_scope = any (t.scopes)) or _lti_closed(t, link.class) is not null then return; end if;
  ok := true; tool := tk.tool;
end $$;

-- The students this link is for today
create function _lti_students(l lti_links, t lti_tools) returns setof students language sql stable security definer set search_path = public as $$
  select s.* from students s where t.student_launch and _enrolled(l.class, s.id) and exists (select 1 from class_enrollments e where e.class = l.class and e.student = s.id) and _lti_closed(t, l.class, s.id) is null
     and (l.assignment is null or (select _assigned(a, s.id) from assignments a where a.id = l.assignment))
$$;

create or replace function lti_line_item(p_token text, p_link_ref text, p_base_url text) returns jsonb language plpgsql security definer set search_path = public as $$
declare v record; a assignments; l lti_links;
begin
  select * into v from _lti_token(p_token, p_link_ref, 'ags_lineitem');
  if not v.ok then select * into v from _lti_token(p_token, p_link_ref, 'ags_score'); end if;
  if not v.ok then return jsonb_build_object('allowed', false); end if;
  l := v.link;
  select * into a from assignments where id = l.assignment;
  if a.id is null or l.purpose = 'copying_check' then return jsonb_build_object('allowed', false); end if;
  return jsonb_build_object('allowed', true, 'item', jsonb_strip_nulls(jsonb_build_object('id', p_base_url || '/ags/' || p_link_ref || '/lineitem', 'label', a.title,
    'scoreMaximum', a.points, 'resourceLinkId', l.id, 'resourceId', l.resource_id, 'tag', l.tag, 'endDateTime', a.due_at)));
end $$;

-- The spec says a platform takes a score above the points, and never lets an older score replace a newer one. Taking it is not grading:
-- every score waits for the teacher.
create or replace function lti_post_score(p_token text, p_link_ref text, p_user_id text, p_score_given numeric, p_score_maximum numeric,
  p_activity text, p_grading text, p_timestamp timestamptz, p_comment text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v record; l lti_links; t lti_tools; st uuid;
begin
  select * into v from _lti_token(p_token, p_link_ref, 'ags_score');
  if not v.ok then return jsonb_build_object('allowed', false, 'reason', 'unauthorized'); end if;
  l := v.link; select * into t from lti_tools where id = v.tool;
  if l.assignment is null or l.purpose = 'copying_check' then return jsonb_build_object('allowed', false, 'reason', 'this link takes no scores'); end if;
  select s.id into st from _lti_students(l, t) s where _lti_sub(v.tool, s.id) = p_user_id;
  if st is null then return jsonb_build_object('allowed', false, 'reason', 'unknown user'); end if;
  if p_timestamp is null or p_timestamp > now() + interval '10 minutes' then return jsonb_build_object('allowed', false, 'reason', 'timestamp'); end if;
  if p_score_given is not null and (p_score_maximum is null or not (p_score_maximum > 0 and p_score_maximum < 1e6) or not (p_score_given >= 0 and p_score_given < 1e6)) then
    return jsonb_build_object('allowed', false, 'reason', 'scoreGiven needs a positive scoreMaximum');
  end if;
  perform pg_advisory_xact_lock(hashtextextended('lti score ' || l.id || st, 0));      -- two at once: one after the other, so one is waiting
  if exists (select 1 from lti_scores where link = l.id and student = st and tool_timestamp >= p_timestamp) then return jsonb_build_object('allowed', true, 'ignored', true); end if;
  update lti_scores set status = 'superseded' where link = l.id and student = st and status = 'pending';
  insert into lti_scores (link, student, score_given, score_maximum, activity_progress, grading_progress, comment, tool_timestamp)
  values (l.id, st, p_score_given, p_score_maximum, left(p_activity, 40), left(p_grading, 40), left(p_comment, 1000), p_timestamp);
  return jsonb_build_object('allowed', true);
end $$;

-- What the gradebook holds for the tool's own column, by code: only grades the students can already see
create function lti_results(p_token text, p_link_ref text, p_base_url text, p_user_id text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare v record; l lti_links; t lti_tools; a assignments;
begin
  select * into v from _lti_token(p_token, p_link_ref, 'ags_result');
  if not v.ok then return jsonb_build_object('allowed', false); end if;
  l := v.link; select * into t from lti_tools where id = v.tool; select * into a from assignments where id = l.assignment;
  if a.id is null or l.purpose = 'copying_check' then return jsonb_build_object('allowed', false); end if;
  return jsonb_build_object('allowed', true, 'results', (select coalesce(jsonb_agg(jsonb_build_object('id', p_base_url || '/ags/' || p_link_ref || '/lineitem/results/' || z.code, 'scoreOf', p_base_url || '/ags/' || p_link_ref || '/lineitem',
      'userId', z.code, 'resultScore', z.score, 'resultMaximum', a.points) order by z.code), '[]')
    from (select _lti_sub(t.id, s.id) code, g.score from _lti_students(l, t) s join grades g on g.assignment = a.id and g.student = s.id where g.score is not null and _grade_released(a.id, s.id)) z where p_user_id is null or z.code = p_user_id));
end $$;

drop function lti_members(text, text);
create function lti_members(p_token text, p_link_ref text, p_role text default null, p_limit int default null, p_skip int default 0) returns jsonb language plpgsql security definer set search_path = public as $$
declare v record; l lti_links; t lti_tools; n int := least(greatest(coalesce(p_limit, 500), 1), 500); want text := lower(regexp_replace(coalesce(p_role, ''), '^.*#', '')); out_ jsonb; total int; names boolean; mails boolean;
begin
  select * into v from _lti_token(p_token, p_link_ref, 'nrps');
  if not v.ok then return jsonb_build_object('allowed', false); end if;
  l := v.link; select * into t from lti_tools where id = v.tool; names := _lti_sends(t, 'name'); mails := _lti_sends(t, 'email');
  with who as (
    select _lti_sub(t.id, s.id) code, 'learner' r, jsonb_build_object('name', case when names then s.first_name || ' ' || s.last_name end, 'email', case when mails then s.email end) more from _lti_students(l, t) s
    union all
    select _lti_sub(t.id, p.id), 'instructor', jsonb_build_object('name', case when t.send_name then p.full_name end, 'email', case when t.send_email then p.email end)
      from (select distinct person from class_staff cs where cs.class = l.class and cs.role in ('teacher', 'co_teacher') and cs.starts_on <= current_date and (cs.ends_on is null or cs.ends_on >= current_date)) cs join people p on p.id = cs.person),
  kept as (select * from who where want = '' or r = want)
  select (select count(*) from kept), (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('status', 'Active', 'user_id', k.code, 'roles', jsonb_build_array('http://purl.imsglobal.org/vocab/lis/v2/membership#' || initcap(k.r))) || k.more) order by k.r, k.code), '[]')
    from (select * from kept order by r, code offset greatest(coalesce(p_skip, 0), 0) limit n) k) into total, out_;
  return jsonb_build_object('allowed', true, 'context', jsonb_build_object('id', l.class, 'title', (select name from classes where id = l.class)), 'members', out_,
    'next', case when greatest(coalesce(p_skip, 0), 0) + n < total then greatest(coalesce(p_skip, 0), 0) + n end);
end $$;

-- ===========================================================================
-- 5. The class's tools
-- ===========================================================================
create or replace function add_lti_link(p_class uuid, p_tool uuid, p_title text, p_points numeric default null, p_due timestamptz default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); t lti_tools; aid uuid; lid uuid; why text;
begin
  if not _teaches(p_class) then return refuse('learning.lti.link', 'Only the class''s teachers add tools to it.', p_class::text); end if;
  select * into t from lti_tools where id = p_tool;
  why := case when t.id is null then 'That tool isn''t available.' else _lti_closed(t, p_class) end;
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if t.purpose not in ('learning', 'video') then return jsonb_build_object('allowed', false, 'reason', 'This one is set on a piece of work or a quiz, not on the class.'); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give it a title.'); end if;
  if p_points is not null then
    if not ('ags_score' = any (t.scopes)) then return jsonb_build_object('allowed', false, 'reason', 'This tool isn''t set up to send scores.'); end if;
    if p_points <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Points are more than 0.'); end if;
    insert into assignments (class, title, points, due_at, status, submission_type, created_by, instructions)
    values (p_class, trim(p_title), p_points, p_due, 'draft', 'none', me, 'Opens ' || t.name || '. Scores the tool sends wait for the teacher to accept them.')
    returning id into aid;
  end if;
  insert into lti_links (class, tool, title, assignment, purpose, created_by) values (p_class, p_tool, trim(p_title), aid, t.purpose, me) returning id into lid;
  perform write_audit('learning.lti.link', 'Allowed', lid::text);
  return jsonb_build_object('allowed', true, 'id', lid, 'assignment', aid);
end $$;

-- What a teacher should look at before taking a score, or null
create function _lti_score_look(s lti_scores, a assignments) returns text language sql stable security definer set search_path = public as $$
  select concat_ws(' ', case when s.score_given > s.score_maximum then 'Above the points.' end, case when s.grading_progress is distinct from 'FullyGraded' then 'The tool says this isn''t final.' end,
    (select case when g.excused then 'This student is excused.' when g.score is not null then format('Replaces the %s already there.', _fs_num(g.score)) end from grades g where g.assignment = a.id and g.student = s.student and (g.excused or g.score is not null)))
$$;
create or replace function class_tools(p_class uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare teach boolean := _teaches(p_class); st uuid := current_student_id();
begin
  if not (teach or _enrolled(p_class, st)) then return jsonb_build_object('allowed', false, 'reason', 'Not your class.'); end if;
  return jsonb_build_object('allowed', true, 'teacher', teach, 'off', case when teach then _outside_off('lti') end,
    'available', case when teach then (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'vendor', t.vendor,
        'scores', 'ags_score' = any (t.scopes), 'students', t.student_launch, 'picks', t.pick_uri is not null) order by t.name), '[]') from lti_tools t
        where t.purpose in ('learning', 'video') and _lti_closed(t, p_class) is null) else '[]'::jsonb end,
    'picks', case when teach then (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'title', p.title, 'about', p.about, 'tool', t.name, 'points', p.points, 'due_at', p.due_at) order by p.picked_at, p.title), '[]')
        from lti_picks p join lti_tools t on t.id = p.tool where p.class = p_class and p.status = 'waiting') else '[]'::jsonb end,
    'units', case when teach then (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'title', u.title) order by u.position, u.created_at), '[]') from class_units u where u.class = p_class) else '[]'::jsonb end,
    'links', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'title', l.title, 'tool', t.name, 'assignment', l.assignment, 'purpose', l.purpose, 'why', case when teach then _lti_closed(t, p_class) end,
        'points', (select points from assignments where id = l.assignment and l.purpose <> 'copying_check'), 'students', t.student_launch,
        'pending', case when teach then (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'student', st.last_name || ', ' || st.first_name,
            'given', s.score_given, 'maximum', s.score_maximum, 'progress', s.grading_progress, 'comment', s.comment, 'received_at', s.received_at, 'look', nullif(_lti_score_look(s, a), ''))
            order by st.last_name), '[]') from lti_scores s join students st on st.id = s.student left join assignments a on a.id = l.assignment where s.link = l.id and s.status = 'pending' and s.score_given is not null) else '[]'::jsonb end)
        order by l.created_at), '[]')
       from lti_links l join lti_tools t on t.id = l.tool where l.class = p_class and l.status = 'active'
        and (teach or _lti_waits(l, t, st) is null)));
end $$;

-- Taking a score is the teacher grading: their own words, rubric marks and TEKS levels stay. A score with something to look at is taken
-- on its own, never with the rest.
create or replace function decide_lti_scores(p_ids uuid[], p_accept boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare s lti_scores; l lti_links; a assignments; g grades; n int := 0; left_ int := 0; r jsonb; sid uuid; tool_ text; many boolean := coalesce(cardinality(p_ids), 0) > 1;
begin
  foreach sid in array coalesce(p_ids, '{}') loop
    select * into s from lti_scores where id = sid for update;
    select * into l from lti_links where id = s.link;
    if s.id is null or s.status <> 'pending' or not _teaches(l.class) then
      return refuse('learning.lti.scores', 'Only the class''s teachers accept a tool''s scores.', sid::text);
    end if;
    if p_accept then
      select * into a from assignments where id = l.assignment;
      if a.id is null or a.points is null or s.score_given is null or l.purpose = 'copying_check' then return jsonb_build_object('allowed', false, 'reason', 'This score has no gradebook column to go in.'); end if;
      if many and nullif(_lti_score_look(s, a), '') is not null then left_ := left_ + 1; continue; end if;
      select * into g from grades where assignment = a.id and student = s.student;
      select name into tool_ from lti_tools where id = l.tool;
      r := grade_work(a.id, s.student, round(s.score_given / s.score_maximum * a.points, 2), coalesce(g.feedback, case when s.comment is not null then s.comment || ' (from ' || tool_ || ')' end), coalesce(g.standard_levels, '{}'), p_rubric => g.rubric);
      if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
    end if;
    update lti_scores set status = case when p_accept then 'accepted' else 'dismissed' end, decided_by = current_person_id(), decided_at = now() where id = s.id;
    n := n + 1;
  end loop;
  perform write_audit('learning.lti.scores', 'Allowed', format('%s %s', n, case when p_accept then 'accepted' else 'dismissed' end));
  return jsonb_build_object('allowed', true, 'count', n, 'left', left_);
end $$;

-- ===========================================================================
-- 6. Doors: what a class page, a piece of work or a quiz opens outside K12 Stack. One list, drawn by both apps.
-- ===========================================================================
create function _lti_door(l lti_links, t lti_tools, p_student uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_strip_nulls(jsonb_build_object('id', l.id, 'title', l.title, 'line', case l.purpose
      when 'copying_check' then format('Your teacher asks you to hand this in to %s too. It looks for words copied from somewhere else. Its report is advice for your teacher, and it doesn''t change your grade.', t.name)
      when 'locked_test' then format('This test opens in %s.', t.name) else format('Opens in %s.', t.name) end,
    'label', 'Open it', 'call', 'lti_begin_launch', 'args', jsonb_build_object('p_link', l.id), 'why', case when p_student is null then _lti_closed(t, l.class) else _lti_waits(l, t, p_student) end))
$$;
-- For a teacher or a student. A family sees no door to a tool: it opens as the student.
create function _doors(p_viewer text, p_class uuid, p_student uuid, p_assignment uuid default null, p_item uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(_lti_door(l, t, p_student) order by l.created_at), '[]') from lti_links l join lti_tools t on t.id = l.tool
   where p_viewer in ('teacher', 'student') and l.class = p_class and l.status = 'active' and l.assignment is not distinct from p_assignment and l.item is not distinct from p_item and (p_student is null or t.student_launch)
$$;
select pg_temp.swap('_class_page(uuid,text,uuid)', $x$    'updates', _updates_json(p_class),$x$, $x$    'updates', _updates_json(p_class), 'doors', _doors(p_viewer, p_class, p_student),$x$);
select pg_temp.swap('_item_json(class_items,text,uuid)', $x$jsonb_build_object('id', i.id, 'unit', i.unit,$x$, $x$jsonb_build_object('id', i.id, 'unit', i.unit, 'doors', case when i.kind = 'page' and w.waits is null then _doors(p_viewer, i.class, p_student, null, i.id) else '[]'::jsonb end,$x$);
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$jsonb_build_object('allowed', true, 'viewer', p_viewer,$x$, $x$jsonb_build_object('allowed', true, 'viewer', p_viewer, 'doors', _doors(p_viewer, a.class, case when p_viewer <> 'teacher' then p_student end, a.id),$x$);
select pg_temp.swap('my_quiz(uuid)', $x$jsonb_build_object('allowed', true, 'id', a.id, 'class', a.class,$x$, $x$jsonb_build_object('allowed', true, 'id', a.id, 'class', a.class, 'doors', _doors('student', a.class, me, a.id),$x$);

-- The same doors on the student's described class page (0553), for the phone
create function _fs_doors(p jsonb) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', d ->> 'id', 'title', d ->> 'title', 'detail', concat_ws(' ', d ->> 'line', d ->> 'why'), 'status', case when d ->> 'why' is not null then 'Not open' end,
      'actions', case when d ->> 'why' is null and d ->> 'call' is not null then jsonb_build_array(_gc_a('open', d ->> 'label', d ->> 'call', d -> 'args', '[]', '{"kind":"launch","style":"primary","done":""}')) end)) order by o), '[]')
    from jsonb_array_elements(coalesce(p, '[]')) with ordinality z(d, o)
$$;
select pg_temp.swap('_fs_class_page(jsonb,jsonb)', $x$  s := s || jsonb_build_array(_gc_sec('Work',$x$, $x$  if jsonb_array_length(coalesce(d -> 'doors', '[]')) > 0 then s := s || jsonb_build_array(_gc_sec('Outside K12 Stack', _fs_doors(d -> 'doors'))); end if;
  s := s || jsonb_build_array(_gc_sec('Work',$x$);
-- What a teacher put on the page outside any unit was on the website and missing on the phone
select pg_temp.swap('_fs_class_page(jsonb,jsonb)', $x$jsonb_array_elements(coalesce(d -> 'units', '[]'))$x$, $x$jsonb_array_elements(case when jsonb_array_length(coalesce(d -> 'top', '[]')) > 0 then jsonb_build_array(jsonb_build_object('title', 'On the class page', 'items', d -> 'top')) else '[]' end || coalesce(d -> 'units', '[]'))$x$);
select pg_temp.swap('_fs_class_page(jsonb,jsonb)', $x$'Changed.' else 'Marked as done.' end))) end,$x$, $x$'Changed.' else 'Marked as done.' end)))
            || coalesce((select jsonb_agg(_gc_a('door' || n, y ->> 'label', y ->> 'call', y -> 'args', '[]', '{"kind":"launch","style":"primary","done":""}') order by n) from jsonb_array_elements(coalesce(i -> 'doors', '[]')) with ordinality q(y, n) where y ->> 'why' is null), '[]') end,$x$);

-- ===========================================================================
-- 7. Outside tools: one screen, for a teacher, the curriculum office and the System Architect
-- ===========================================================================
create function _lti_for(t lti_tools) returns text language sql stable security definer set search_path = public as $$
  select case when t.grades = '{}' then 'Every grade' else 'Grades ' || array_to_string(t.grades, ', ') end || ', ' ||
    coalesce((select string_agg(r.name, ', ' order by r.name) from lti_tool_campuses x join records r on r.id = x.campus where x.tool = t.id), 'every campus')
$$;
create function _lti_word(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'video' then 'Questions in a video' when 'locked_test' then 'Locked-down tests' when 'copying_check' then 'Checks for copying' else 'Learning' end
$$;
create function _outside_tools_body(p_ref text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); arch boolean := coalesce(current_level(), 0) = 6; office boolean := _lti_office(); teach boolean := coalesce(has_capability(me, 'learning.class.teach'), false); reads boolean := coalesce(current_level(), 0) = 5;
  off text := _outside_off('lti'); s jsonb := '[]'; top jsonb := '[]'; warn int := coalesce((_setting('lms_tool_warn_days') #>> '{}')::int, 30); rows_ jsonb; conn lms_connections;
  camps jsonb; cons jsonb; purposes constant jsonb := '[{"value":"learning","label":"Learning"},{"value":"video","label":"Questions in a video"},{"value":"locked_test","label":"Locked-down tests"},{"value":"copying_check","label":"Checks for copying"}]';
begin
  if not (arch or office or teach or reads) then return null; end if;
  if office then
    select jsonb_agg(_gc_f('campus_' || r.id, r.name, 'yesno', false, 'No', jsonb_build_object('arg', 'p_campuses', 'as', 'flag', 'item', r.id)) order by r.name) into camps from records r where r.kind = 'location' and exists (select 1 from classes c where c.campus = r.id);
    select jsonb_agg(jsonb_build_object('value', r.id, 'label', r.name || ', to ' || to_char(c.ends, 'FMMon FMDD, YYYY')) order by r.name) into cons from contract_terms c join records r on r.id = c.contract where c.ends >= _lti_today();
  end if;
  if arch or office or reads then
    select jsonb_agg(_gc_row(jsonb_build_object('id', t.id, 'title', t.name, 'detail', concat_ws(' · ', t.vendor, _lti_word(t.purpose), _lti_for(t)),
        'status', case when t.status <> 'active' then 'Stopped' when t.approved_at is null then 'Waiting for approval' when t.student_launch and e.ends < _lti_today() then 'Contract ended' when t.student_launch and e.ends <= _lti_today() + warn then 'Contract ends soon' when off is not null then 'Not connected' else 'Open' end,
        'tone', case when t.status <> 'active' then null when t.approved_at is null then 'warn' when t.student_launch and e.ends < _lti_today() then 'bad' when t.student_launch and e.ends <= _lti_today() + warn then 'warn' when off is null then 'ok' end,
        'facts', jsonb_build_array(jsonb_build_array('What it gets', _lti_gets(t)), jsonb_build_array('What its maker says it collects', coalesce(t.gets, 'Nobody has written it down.')), jsonb_build_array('For', _lti_for(t)),
          jsonb_build_array('Students', case when t.student_launch then 'Can open it' else 'Can''t open it' end), jsonb_build_array('Contract', coalesce((select name from records where id = t.contract), t.dpa_reference, 'None on file')),
          jsonb_build_array('Its last day', coalesce(_fs_date(e.ends), 'Not on file')), jsonb_build_array('Approved', case when t.approved_at is not null then format('%s, %s', (select full_name from people where id = t.approved_by), _fs_date((t.approved_at at time zone _tz())::date)) else 'Not yet' end),
          jsonb_build_array('Last opened', coalesce((select _fs_date((max(x.used_at) at time zone _tz())::date) from lti_launches x left join lti_links l on l.id = x.link where coalesce(x.tool, l.tool) = t.id), 'Never')),
          jsonb_build_array('Classes that have it', (select count(distinct l.class)::text from lti_links l where l.tool = t.id and l.status = 'active')),
          jsonb_build_array('Stopped', case when t.stopped_at is not null then concat_ws('. ', format('%s, %s', (select full_name from people where id = t.stopped_by), _fs_date((t.stopped_at at time zone _tz())::date)), t.stopped_why) end),
          jsonb_build_array('Client id', case when arch then t.client_id end), jsonb_build_array('Deployment id', case when arch then t.deployment_id end), jsonb_build_array('Sign-in address', case when arch then t.oidc_login_url end),
          jsonb_build_array('Opens at', case when arch then t.target_link_uri end), jsonb_build_array('Returns to', case when arch then array_to_string(t.redirect_uris, ', ') end), jsonb_build_array('Its keys', case when arch then t.jwks_url end), jsonb_build_array('Picks at', case when arch then t.pick_uri end)),
        'actions', (case when office and not arch and t.status = 'active' then jsonb_build_array(_gc_a('approve', case when t.approved_at is null then 'Approve it' else 'Change who it is for' end, 'approve_lti_tool', jsonb_build_object('p_id', t.id, 'p_campuses', '[]'::jsonb),
              jsonb_build_array(_gc_f('p_students', 'Students can open it', 'yesno', true, case when t.student_launch then 'Yes' else 'No' end, '{"as":"bool","help":"Only with the district''s contract on file (TEC §32.153(d))."}'),
                _gc_f('p_contract', 'Contract', 'choice', false, t.contract::text, jsonb_build_object('options', coalesce(cons, '[]'), 'none', 'Not in Purchasing''s list')),
                _gc_f('p_paper', 'What the contract is called, if it isn''t in the list', 'text', false, case when t.contract is null then t.dpa_reference end), _gc_f('p_ends', 'Its last day, if it isn''t in the list', 'date', false, t.contract_ends::text),
                _gc_f('p_grades', 'Grades', 'text', false, array_to_string(t.grades, ', '), '{"as":"list","help":"Like 6, 7, 8. Leave it empty for every grade.","blank":"omit"}'))
                || coalesce((select jsonb_agg(case when exists (select 1 from lti_tool_campuses x where x.tool = t.id and x.campus::text = f ->> 'item') then f || '{"value":"Yes"}' else f end order by o) from jsonb_array_elements(camps) with ordinality z(f, o)), '[]'),
              jsonb_build_object('title', 'Approve ' || t.name, 'intro', concat_ws(' ', _lti_gets(t), 'With every campus on No, it is for every campus.'), 'submit', 'Approve it', 'done', 'Approved.', 'style', 'primary'))) else '[]'::jsonb end)
          || (case when t.status = 'active' and (arch or office) then jsonb_build_array(_gc_a('stop', 'Stop it now', 'stop_lti_tool', jsonb_build_object('p_id', t.id), '[]', jsonb_build_object('confirm', format('Stop %s for everyone? It can''t be opened again until the System Architect starts it and the curriculum office approves it. Scores already in the gradebook stay.', t.name), 'done', 'Stopped.', 'style', 'destructive'))) else '[]'::jsonb end)
          || (case when arch and t.status <> 'active' then jsonb_build_array(_gc_a('start', 'Start it again', 'set_lti_tool_status', jsonb_build_object('p_id', t.id, 'p_status', 'active'), '[]', '{"done":"Started. The curriculum office approves it again before anyone can open it."}')) else '[]'::jsonb end)
          || (case when arch then jsonb_build_array(_gc_a('more', 'What it is for', 'set_lti_tool_more', jsonb_build_object('p_id', t.id), jsonb_build_array(_gc_f('p_purpose', 'What it is for', 'choice', true, t.purpose, jsonb_build_object('options', purposes)),
                _gc_f('p_pick_uri', 'Where a teacher picks an item in it', 'url', false, t.pick_uri, '{"help":"Its maker calls this the deep linking address. Leave it empty if it has none."}'), _gc_f('p_gets', 'What its maker says it collects, in plain words', 'long', false, t.gets)),
              '{"done":"Saved. The curriculum office approves it again.","submit":"Save"}')) else '[]'::jsonb end)
          || (case when arch or office then jsonb_build_array(_gc_a('delete', 'Ask its maker to delete student data', 'request_lti_deletion', jsonb_build_object('p_tool', t.id), jsonb_build_array(_gc_f('p_days', 'Days the contract allows', 'number', true, '60', '{"as":"int"}'), _gc_f('p_note', 'Note', 'long')),
              '{"intro":"This writes down the request and its due day. Send it to the maker yourself, then record their answer. 60 days unless the contract says otherwise (TEC §32.156).","submit":"Write it down","done":"Written down. Due {due_on}."}')) else '[]'::jsonb end)))
        order by (t.status = 'active') desc, t.approved_at is null desc, t.name) into rows_
      from lti_tools t cross join lateral (select _lti_ends(t) ends) e;
    s := s || jsonb_build_array(_gc_sec('Tools', rows_, 'No tool is registered.', '{"footer":"The System Architect registers a tool. The curriculum office approves it. A tool stops for students once the last day of its contract has passed."}'));
    s := s || jsonb_build_array(_gc_sec('Asked for by teachers', (select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', r.name, 'detail', concat_ws(' · ', p.full_name, _fs_date((r.asked_at at time zone _tz())::date)), 'body', r.why, 'link', r.address, 'link_label', 'Its website',
        'status', case r.status when 'waiting' then 'Needs an answer' when 'looking' then 'Being looked at' when 'declined' then 'No' else 'Approved' end, 'tone', case r.status when 'waiting' then 'warn' when 'approved' then 'ok' end, 'facts', jsonb_build_array(jsonb_build_array('Answer', r.answer)),
        'actions', case when office and r.status in ('waiting', 'looking') then jsonb_build_array(_gc_a('answer', 'Answer', 'answer_tool_request', jsonb_build_object('p_id', r.id), jsonb_build_array(_gc_f('p_status', 'Your answer', 'choice', true, null, '{"options":[{"value":"looking","label":"We are looking at it"},{"value":"declined","label":"No"}]}'), _gc_f('p_answer', 'A line back to the teacher', 'long', true)), '{"submit":"Send the answer","done":"Answered."}')) end))
        order by r.status in ('waiting', 'looking') desc, r.asked_at desc) from (select * from lti_tool_requests order by status in ('waiting', 'looking') desc, asked_at desc limit 50) r join people p on p.id = r.asked_by), 'Nobody has asked for one.'));
  end if;
  if teach and not office then
    s := s || jsonb_build_array(_gc_sec('Approved for your classes', (select jsonb_agg(_gc_row(jsonb_build_object('id', t.id, 'title', t.name, 'detail', concat_ws(' · ', t.vendor, _lti_word(t.purpose), _lti_for(t)), 'facts', jsonb_build_array(jsonb_build_array('What it gets', _lti_gets(t)), jsonb_build_array('What its maker says it collects', t.gets),
          jsonb_build_array('Students', case when t.student_launch then 'Can open it' || coalesce(' through ' || _fs_date(_lti_ends(t)), '') else 'Can''t open it. It is for teachers.' end)))) order by t.name)
        from lti_tools t where t.status = 'active' and t.approved_at is not null and (t.grades = '{}' or exists (select 1 from classes c join courses k on k.id = c.course where c.id in (select _classes_of(me)) and c.status = 'active' and k.grade_levels && t.grades))
         and (not exists (select 1 from lti_tool_campuses x where x.tool = t.id) or exists (select 1 from lti_tool_campuses x join classes c on c.campus = x.campus where x.tool = t.id and c.id in (select _classes_of(me)) and c.status = 'active'))),
      'No tool is approved for your classes yet.', '{"footer":"Put one in a class from Class tools."}'));
    s := s || jsonb_build_array(_gc_sec('What you asked for', (select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', r.name, 'detail', 'Asked ' || _fs_date((r.asked_at at time zone _tz())::date), 'status', case r.status when 'waiting' then 'Waiting' when 'looking' then 'Being looked at' when 'declined' then 'No' else 'Approved' end,
        'tone', case r.status when 'approved' then 'ok' end, 'body', r.why, 'facts', jsonb_build_array(jsonb_build_array('Answer', r.answer)))) order by r.asked_at desc) from lti_tool_requests r where r.asked_by = me), 'You haven''t asked for one.'));
  end if;
  if teach then top := top || jsonb_build_array(_gc_a('ask', 'Ask for a tool', 'ask_for_tool', '{}', jsonb_build_array(_gc_f('p_name', 'What it is called', 'text', true), _gc_f('p_address', 'Its website', 'url'), _gc_f('p_why', 'What your class would do with it', 'long', true)),
    '{"intro":"The curriculum office looks at what a tool collects and whether there is a contract before students can use it.","submit":"Ask","done":"Asked. The answer shows here.","style":"primary"}')); end if;
  if arch then
    select * into conn from lms_connections where kind = 'lti';
    top := top || jsonb_build_array(_gc_a('register', 'Register a tool', 'save_lti_tool', '{"p_send_name":false,"p_send_email":false,"p_student_launch":false}', jsonb_build_array(_gc_f('p_name', 'Name', 'text', true), _gc_f('p_vendor', 'Its maker', 'text'), _gc_f('p_deployment_id', 'Deployment id', 'text', true),
        _gc_f('p_oidc_login_url', 'Sign-in address (OIDC login)', 'url', true), _gc_f('p_target_link_uri', 'Where it opens (target link)', 'url', true), _gc_f('p_jwks_url', 'Where its keys are (JWKS)', 'url', true), _gc_f('p_redirect_uris', 'Addresses it returns to, with commas between', 'text', true, null, '{"as":"list"}'),
        _gc_f('p_scopes', 'What it may do here', 'choice', false, null, '{"as":"list","blank":"omit","none":"Only open","options":[{"value":"ags_lineitem,ags_score","label":"Send scores"},{"value":"ags_lineitem,ags_score,ags_result","label":"Send scores and read back released grades"},{"value":"ags_lineitem,ags_score,nrps","label":"Send scores and read the class list, by code"}]}')),
      '{"intro":"Its maker gives you these. Names and email addresses are off. Students can''t open it until the curriculum office approves it with a contract on file.","submit":"Register","done":"Registered. Its client id is {client_id}. The curriculum office approves it next.","style":"primary"}'));
    s := s || jsonb_build_array(_gc_sec('What is switched on', jsonb_build_array(_gc_row(jsonb_build_object('id', 'lti', 'title', 'Outside learning tools', 'detail', coalesce(off, 'Open'), 'status', case when conn.status = 'on' then 'On' else 'Off' end, 'tone', case when off is null then 'ok' end,
        'facts', jsonb_build_array(jsonb_build_array('Issuer', conn.config ->> 'issuer'), jsonb_build_array('Public keys', (conn.config ->> 'issuer') || '/jwks'), jsonb_build_array('Sign-in', (conn.config ->> 'issuer') || '/auth'), jsonb_build_array('Token', (conn.config ->> 'issuer') || '/token'),
          jsonb_build_array('The key that signs', (select format('%s, %s', y.kid, case when y.made_on is null then 'its age isn''t known' else format('made %s, %s ago', _fs_date(y.made_on), _n_words((_lti_today() - y.made_on)::bigint, 'day', 'days')) end) || case when y.made_on < _lti_today() - 365 then '. It is over a year old. Make a new one.' else '' end from lti_keys y order by y.last_used desc limit 1))),
        'actions', jsonb_build_array(_gc_a('switch', case when conn.status = 'on' then 'Turn it off' else 'Turn it on' end, 'set_lms_connection', jsonb_build_object('p_kind', 'lti', 'p_on', coalesce(conn.status, 'off') <> 'on', 'p_config', coalesce(conn.config, '{}')),
            case when conn.status = 'on' then '[]'::jsonb else jsonb_build_array(_gc_f('issuer', 'This platform''s address (issuer)', 'url', true, conn.config ->> 'issuer', '{"arg":"p_config.issuer","help":"The lti function''s address, the same as LTI_ISSUER on the server."}')) end,
            case when conn.status = 'on' then '{"confirm":"Turn off every outside tool? None can be opened, and none can send a score, until you turn it on again.","done":"Off.","style":"destructive"}'::jsonb else '{"intro":"Nothing opens until district policy lists it too (ai.connectors), with the kinds of data it may get.","submit":"Turn it on","done":"On, as soon as policy lists it."}'::jsonb end)))))
      || (select jsonb_agg(_gc_row(jsonb_build_object('id', z.kind, 'title', z.title, 'detail', concat_ws(' ', z.line, coalesce(_outside_off(z.kind), 'Open for ' || (select string_agg(_outside_name(y), ', ') from unnest(_outside_on(z.kind)) y) || '.')), 'status', case when c.status = 'on' then 'On' else 'Off' end, 'tone', case when _outside_off(z.kind) is null then 'ok' end,
          'actions', jsonb_build_array(_gc_a('switch', case when c.status = 'on' then 'Turn it off' else 'Turn it on' end, 'set_lms_connection', jsonb_build_object('p_kind', z.kind, 'p_on', coalesce(c.status, 'off') <> 'on', 'p_config', coalesce(c.config, '{}')),
            case when c.status = 'on' then '[]'::jsonb else jsonb_build_array(_gc_f('services', 'Which services', 'text', true, coalesce(c.config ->> 'services', array_to_string(_outside_services(z.kind), ', ')), jsonb_build_object('arg', 'p_config.services', 'help', 'With commas between. It knows ' || array_to_string(_outside_services(z.kind), ', ') || '.'))) end,
            case when c.status = 'on' then '{"confirm":"Turn it off for every class?","done":"Off.","style":"destructive"}'::jsonb else '{"intro":"Nothing opens until district policy lists it too (ai.connectors).","submit":"Turn it on","done":"On, as soon as policy lists it."}'::jsonb end)))) order by z.n)
          from (values (1, 'live_class', 'Live class by video', 'A teacher puts a meeting''s address on a class. K12 Stack has no account with these companies and sends them nothing.'),
                       (2, 'class_video', 'Videos on a class page', 'A video from one of these plays inside the page once someone presses Play. Nothing goes to them before that.')) z(n, kind, title, line) left join lms_connections c on c.kind = z.kind),
      null, '{"footer":"The address of each part is what a tool''s maker asks for. Secrets are kept on the server and never show here."}'));
  end if;
  return jsonb_strip_nulls(jsonb_build_object('title', 'Outside tools', 'intro', 'Learning tools from other companies that open from a class. Each gets as little as it can, and nobody sends a name unless policy says so.', 'note', off, 'actions', top, 'sections', s,
    'tiles', case when arch or office or reads then jsonb_build_array(_gc_tile('Open to classes', (select count(*)::text from lti_tools where status = 'active' and approved_at is not null)), _gc_tile('Waiting for approval', n.a::text, case when n.a > 0 then 'warn' end),
        _gc_tile('Contracts ending soon', n.b::text, case when n.b > 0 then 'warn' end), _gc_tile('Asked for', n.c::text, case when n.c > 0 then 'warn' end)) end))
    from (select (select count(*) from lti_tools where status = 'active' and approved_at is null) a, (select count(*) from lti_tools t where t.status = 'active' and t.approved_at is not null and t.student_launch and _lti_ends(t) <= _lti_today() + warn) b,
                 (select count(*) from lti_tool_requests where status = 'waiting') c) n;
end $$;
create function learning_outside_tools_screen(p_args jsonb) returns jsonb language sql stable security definer set search_path = public as $$ select _outside_tools_body(p_args ->> 'ref') $$;
select _register_provider('screen', 'learning.outside_tools', 'learning', 'learning_outside_tools_screen(jsonb)', 'learning/Outside tools');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Outside tools', array['cap:learning.class.teach', 'cap:learning.content.manage']::text[]);
select _register_app_screen('learning', 'Outside tools', 'Teaching and Learning', 'Outside tools', 'app.connected.to.app.below.fill', '_app_menu_may(text,text)', 111);
-- The System Architect works in Core, on the website and the phone
select _register_app_screen('core', 'Outside tools', 'Core', 'Outside tools', 'app.connected.to.app.below.fill', '_core_lists_may()', 80);
select pg_temp.swap('core_app_screen(text,text,text)', $x$'Approval paths', 'Stacks', 'Connections') then$x$, $x$'Approval paths', 'Stacks', 'Connections', 'Outside tools') then$x$);
select pg_temp.swap('core_app_screen(text,text,text)', $x$  o := case p_screen$x$, $x$  o := case p_screen
    when 'Outside tools' then _outside_tools_body(p_ref)$x$);

-- On people's lists: scores that wait, a tool to approve or answer about, a contract about to end
create function learning_outside_tools_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select 'ToolScores:' || c.id, format('Scores from an outside tool: %s', c.name), _n_words(count(*), 'score waits for you', 'scores wait for you'), (min(s.received_at) at time zone _tz())::date + 5, '#/learning/class-tools?class=' || c.id
    from lti_scores s join lti_links l on l.id = s.link and l.status = 'active' join classes c on c.id = l.class and c.status = 'active'
   where s.status = 'pending' and s.score_given is not null and c.id in (select _classes_of(current_person_id())) and _teaches(c.id) group by c.id, c.name
  union all select 'ToolApprove:' || t.id, 'Approve an outside tool: ' || t.name, 'The System Architect registered it. Nobody can open it yet.', _lti_today() + 5, '#/learning/outside-tools' from lti_tools t where _lti_office() and t.status = 'active' and t.approved_at is null
  union all select 'ToolEnds:' || t.id, 'A tool''s contract ends: ' || t.name, 'Students can''t open it after ' || _fs_date(_lti_ends(t)) || '.', _lti_ends(t), '#/learning/outside-tools' from lti_tools t
   where _lti_office() and t.status = 'active' and t.approved_at is not null and t.student_launch and _lti_ends(t) between _lti_today() and _lti_today() + coalesce((_setting('lms_tool_warn_days') #>> '{}')::int, 30)
  union all select 'ToolAsked:' || r.id, 'A teacher asks for a tool: ' || r.name, p.full_name, (r.asked_at at time zone _tz())::date + 10, '#/learning/outside-tools' from lti_tool_requests r join people p on p.id = r.asked_by where _lti_office() and r.status = 'waiting'
$$;
select _register_provider('todo', 'learning.outside_tools', 'learning', 'learning_outside_tools_todo(jsonb)', 'Outside tools');

-- ===========================================================================
-- 8. Reading, grants
-- ===========================================================================
-- No read policy on the new tables: only the functions above read them
-- A copy of a district (0289) leaves out signed requests already used, as it leaves out launches and keys
select pg_temp.swap('_backup_excluded()', $x$'lti_access_tokens', 'lti_launches',$x$, $x$'lti_access_tokens', 'lti_launches', 'lti_assertions',$x$);
revoke all on lti_tool_campuses, lti_tool_requests, lti_picks, lti_assertions, lti_keys from authenticated, anon;
revoke all on function _lti_ends(lti_tools), _lti_today(), _outside_off(text, text[]), _lti_closed(lti_tools, uuid, uuid), _lti_sends(lti_tools, text), _lti_gets(lti_tools), _lti_office(), _lti_start(lti_tools, uuid, text, text), _lti_waits(lti_links, lti_tools, uuid),
  _lti_students(lti_links, lti_tools), _lti_score_look(lti_scores, assignments), _lti_door(lti_links, lti_tools, uuid), _doors(text, uuid, uuid, uuid, uuid), _outside_services(text), _outside_name(text), _outside_on(text), _fs_doors(jsonb), _lti_for(lti_tools), _lti_word(text), _outside_tools_body(text), learning_outside_tools_screen(jsonb),
  learning_outside_tools_todo(jsonb) from public, anon, authenticated;
revoke all on function stop_lti_tool(uuid, text), set_lti_tool_more(uuid, text, text, text), approve_lti_tool(uuid, boolean, text[], text[], text, text, date), ask_for_tool(text, text, text), answer_tool_request(uuid, text, text), lti_begin_pick(uuid, uuid),
  place_lti_pick(uuid, text, text, uuid, numeric, date, boolean) from public, anon;
grant execute on function stop_lti_tool(uuid, text), set_lti_tool_more(uuid, text, text, text), approve_lti_tool(uuid, boolean, text[], text[], text, text, date), ask_for_tool(text, text, text), answer_tool_request(uuid, text, text), lti_begin_pick(uuid, uuid),
  place_lti_pick(uuid, text, text, uuid, numeric, date, boolean) to authenticated;
revoke all on function lti_note_key(text, text, date), lti_take_pick(text, text, text, text, jsonb), lti_take_assertion(text, text, timestamptz), lti_results(text, text, text, text), lti_members(text, text, text, int, int) from public, anon, authenticated;
grant execute on function lti_note_key(text, text, date), lti_take_pick(text, text, text, text, jsonb), lti_take_assertion(text, text, timestamptz), lti_results(text, text, text, text), lti_members(text, text, text, int, int) to service_role;
select _hand_functions_to_app();
