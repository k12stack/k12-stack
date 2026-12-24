-- Links to a student system the district keeps elsewhere (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-student-system-links.md
--
-- Two directions, both off until the System Architect turns the link on AND district policy lists it (ai.connectors, 0080):
--   in:  class lists that load themselves. The Edge Function oneroster-pull reads the OneRoster service each night and hands the
--        rows here. This file compares them with what is here. The first list, and any list that would end more than a share the
--        district sets, waits for a person. Nothing is ever deleted: a place in a class gets a last day.
--   out: grades going back. A teacher sees what would be sent for one class and one grading period, sends it, and sees what the
--        student system took. By default that is one average for each student, with the student's number and no name.
-- A district that keeps its student records in K12 Stack has nothing to link: Student Records is the source, and this says so.
--
-- The demo is never connected. Its preview and its files work on made-up rows.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'student system links: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- The link is one more kind of connection. Whatever kinds are allowed today stay allowed.
do $$ declare d text := (select pg_get_constraintdef(oid) from pg_constraint where conrelid = 'lms_connections'::regclass and conname = 'lms_connections_kind_check');
begin
  if d is null or position('ARRAY[' in d) = 0 then raise exception 'student system links: the kinds of connection are not where this migration expects them'; end if;
  alter table lms_connections drop constraint lms_connections_kind_check;
  execute 'alter table lms_connections add constraint lms_connections_kind_check ' || replace(d, 'ARRAY[', 'ARRAY[''student_system''::text, ');
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v, 'District practice.', 'Teaching and Learning', s.l, s.d, s.t, 'department:curriculum_instruction', s.mn, s.mx
  from organizations o, (values
  ('lms_roster_end_limit', '10'::jsonb, 'Class lists: stop when this many percent would end',
   'When a list from the student system would take more than this percent of students out of their classes, nothing changes until a person has looked. A student who only moves to another section of the same course is not counted.', 'number', 0::numeric, 100::numeric),
  ('lms_grades_approval', 'false', 'Someone in the office approves before grades go to the student system',
   'A teacher sends a class''s grades to the campus office first, and they go on after someone there approves them.', 'boolean', null, null),
  ('lms_send_each_score', 'false', 'Send each score too, not only the average',
   'The title, the points and each student''s score go for every piece of work that counts. Off sends one average for each student.', 'boolean', null, null)
  ) s(k, v, l, d, t, mn, mx)
on conflict do nothing;
select pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('lms_roster_end_limit', '10'), ('lms_grades_approval', 'false'), ('lms_send_each_score', 'false'),$x$);

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('learning.student_system', 'learning', 'The link to the student system needs a person', false, '{inapp}', '{what}', '{reason}', '#/learning/class-lists-and-grades')
on conflict (topic) do nothing;

-- ===========================================================================
-- 1. What is kept
-- ===========================================================================
-- One list read from the student system
create table roster_pulls (
  id          uuid primary key default gen_random_uuid(),
  how         text not null check (how in ('night', 'asked', 'sample')),
  asked_by    uuid references people(id),
  asked_at    timestamptz not null default now(),
  started_at  timestamptz,
  finished_at timestamptz,
  status      text not null default 'Asked' check (status in ('Asked', 'Reading', 'Waiting', 'Stopped', 'Loaded', 'Set aside', 'Failed')),
  reason      text,
  counts      jsonb not null default '{}',
  mark        text,                                  -- what the person looked at, so a list that changed since is looked at again
  decided_by  uuid references people(id),
  decided_at  timestamptz
);
-- What it said. Dropped once the list is loaded or put aside.
create table roster_rows (
  pull      uuid not null references roster_pulls(id) on delete cascade,
  kind      text not null check (kind in ('org', 'session', 'course', 'class', 'user', 'enrollment')),
  source_id text not null,
  data      jsonb not null,
  here      uuid,                                    -- the campus, term, course, class or person this is here
  problem   text
);
-- What it changes, kept as the history
create table roster_changes (
  id           uuid primary key default gen_random_uuid(),
  pull         uuid not null references roster_pulls(id) on delete cascade,
  what         text not null check (what in ('class_added', 'class_changed', 'class_gone', 'place_added', 'place_back', 'place_ended', 'teacher_added', 'teacher_ended', 'unmatched', 'name_differs', 'held', 'skipped')),
  class        uuid references classes(id),
  class_source text,
  class_name   text,
  course       text,
  student      uuid references students(id),
  person       uuid references people(id),
  source_id    text,
  said         text,
  detail       jsonb not null default '{}',
  on_day       date,
  moved        boolean not null default false,
  done         boolean not null default false
);
-- Who is who in the student system: worked out from the number or the email, or said by a person
create table student_system_ids (
  id         uuid primary key default gen_random_uuid(),
  kind       text not null check (kind in ('campus', 'student', 'staff')),
  source_id  text not null,
  campus     uuid references records(id),
  student    uuid references students(id),
  person     uuid references people(id),
  left_out   boolean not null default false,
  decided_by uuid references people(id),              -- null: matched by itself
  decided_at timestamptz,
  last_seen  date not null default current_date,
  check (num_nonnulls(campus, student, person) = case when left_out then 0 else 1 end)
);
-- Each time grades went, or were put in a file
create table grade_sends (
  id          uuid primary key default gen_random_uuid(),
  class       uuid not null references classes(id),
  period      uuid not null references academic_sessions(id),
  way         text not null check (way in ('link', 'file')),
  status      text not null check (status in ('Waiting for the office', 'Turned down', 'Ready', 'Sending', 'Sent', 'Sent in part', 'Not sent', 'File ready', 'File made')),
  destination text not null,
  sent_by     uuid not null references people(id),
  asked_at    timestamptz not null default now(),
  decided_by  uuid references people(id),
  decided_at  timestamptz,
  note        text,
  started_at  timestamptz,
  finished_at timestamptz,
  reason      text
);
create table grade_send_rows (
  id      uuid primary key default gen_random_uuid(),
  send    uuid not null references grade_sends(id) on delete cascade,
  student uuid not null references students(id),
  item    text not null,                              -- 'average', or the id of one piece of work
  score   numeric not null,
  points  numeric not null default 100,
  letter  text,
  status  text not null default 'Waiting' check (status in ('Waiting', 'Accepted', 'Refused', 'In the file')),
  reason  text
);
select _org_table(t) from unnest(array['roster_pulls', 'roster_rows', 'roster_changes', 'student_system_ids', 'grade_sends', 'grade_send_rows']::regclass[]) t;
alter table roster_rows add primary key (org_id, pull, kind, source_id);
create unique index student_system_ids_one on student_system_ids (org_id, kind, source_id);
create unique index grade_send_rows_one on grade_send_rows (org_id, send, student, item);
create index on roster_changes (pull, what);
create index on grade_sends (class, period);
create index on grade_send_rows (student);
create index on student_system_ids (student) where student is not null;
create index on roster_pulls (org_id, asked_at desc);
create index on classes (org_id, source_id) where source_id is not null;
select _legal_hold_guard_on(t) from unnest(array['roster_changes', 'grade_sends', 'grade_send_rows']) t;
-- Nobody reads these tables: server functions only
revoke all on roster_pulls, roster_rows, roster_changes, student_system_ids, grade_sends, grade_send_rows from public, anon, authenticated;
alter table class_staff add column from_link boolean not null default false;     -- a teacher the student system put here is the only kind it takes away

-- ===========================================================================
-- 2. Is the link open?
-- ===========================================================================
create function _link() returns lms_connections language sql stable security definer set search_path = public as $$ select * from lms_connections where kind = 'student_system' $$;
create function _link_name() returns text language sql stable security definer set search_path = public as $$ select coalesce(nullif((_link()).config ->> 'name', ''), 'the student system') $$;
create function _link_sample() returns boolean language sql stable security definer set search_path = public as $$ select exists (select 1 from organizations where id = current_org() and kind <> 'district') $$;
-- Student Records is on, and nobody has said the students are kept in another system: then K12 Stack is the student system
create function _own_student_system() returns boolean language sql stable security definer set search_path = public as $$
  select _stack_on('student') and not exists (select 1 from org_integrations where domain = 'students' and mode <> 'native' and connector is not null and connector <> 'k12')
$$;
-- Why it is shut, or null. p_need: 'lists', 'link' (grades over the link) or 'file' (grades in a file)
create function _link_shut(p_need text) returns text language plpgsql stable security definer set search_path = public as $$
declare c lms_connections := _link(); r text[];
begin
  if _link_sample() then return case when p_need = 'file' then null else 'Not connected in this demo.' end; end if;
  if _own_student_system() then return 'This district keeps its student records in K12 Stack, so there is no other system to link. Class lists come from Student Records, and grades are posted on Report cards. If students are kept in another system, the System Architect says so first under Core, Integrations.'; end if;
  r := _connection_reasons('student_system', case when p_need = 'lists' then '{}'::text[] else array['grades', 'student_ids'] end);
  if p_need = 'lists' and not coalesce((c.config ->> 'lists')::boolean, false) then r := r || 'Class lists from the student system are turned off.'::text; end if;
  if p_need <> 'lists' and coalesce(c.config ->> 'grades', 'off') = 'off' then r := r || 'Sending grades to the student system is turned off.'::text; end if;
  if p_need = 'link' and coalesce(c.config ->> 'grades', '') <> 'link' then r := r || 'Grades go in a file here, not over the link.'::text; end if;
  if p_need <> 'file' and coalesce(c.config ->> 'base_url', '') = '' then r := r || 'The student system''s address isn''t set.'::text; end if;
  return nullif(array_to_string(r, ' '), '');
end $$;
-- Curriculum and Instruction, who also build schedules (as for a OneRoster file, 0080). Someone with both rights at some campuses only is not enough: a list covers every campus.
create function _rosters_office() returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), 'learning.content.manage') and has_capability(current_person_id(), 'learning.schedule.manage') and _heads_office(array['curriculum_instruction'])
$$;

-- The System Architect turns it on. No id or secret comes here: those go to the server function, which keeps them encrypted.
create function save_student_system(p_on boolean, p_name text, p_version text default '1.1', p_base_url text default null, p_token_url text default null, p_lists boolean default false, p_grades text default 'off', p_category text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare was jsonb := (_link()).config; b text := nullif(rtrim(trim(p_base_url), '/'), ''); t text := nullif(trim(p_token_url), ''); u text;
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('core.connection.set', 'Only the System Architect connects outside systems.', 'student_system'); end if;
  if _link_sample() and coalesce(p_on, false) then return jsonb_build_object('allowed', false, 'reason', 'Not connected in this demo.'); end if;
  if coalesce(p_on, false) and _own_student_system() then return jsonb_build_object('allowed', false, 'reason', _link_shut('lists')); end if;
  if length(coalesce(trim(p_name), '')) not between 2 and 60 then return jsonb_build_object('allowed', false, 'reason', 'Name the student system, in up to 60 letters.'); end if;
  if p_version not in ('1.1', '1.2') then return jsonb_build_object('allowed', false, 'reason', 'The OneRoster version is 1.1 or 1.2. Ask the student system''s maker which one it speaks.'); end if;
  if coalesce(p_grades, 'off') not in ('off', 'file', 'link') then return jsonb_build_object('allowed', false, 'reason', 'Grades are off, go in a file, or go over the link.'); end if;
  if coalesce(trim(p_category), '') !~ '^[A-Za-z0-9._:-]{0,100}$' then return jsonb_build_object('allowed', false, 'reason', 'A category''s id has letters, numbers, dots and dashes only.'); end if;
  foreach u in array array_remove(array[b, t], null) loop
    if u !~ '^https://[A-Za-z0-9.-]+\.[A-Za-z]{2,}(:[0-9]{2,5})?(/[A-Za-z0-9._~/%-]*)?$' or length(u) > 300 then
      return jsonb_build_object('allowed', false, 'reason', 'Each address starts with https:// and has no user name, password, question mark or space in it.');
    end if;
  end loop;
  if coalesce(p_on, false) and (coalesce(p_lists, false) or p_grades = 'link') and (b is null or t is null) then
    return jsonb_build_object('allowed', false, 'reason', 'Class lists and grades over the link need both addresses: the OneRoster address and the token address.');
  end if;
  insert into lms_connections (kind, status, config, secret_names, set_by)
  values ('student_system', case when p_on then 'on' else 'off' end, jsonb_strip_nulls(jsonb_build_object('name', trim(p_name), 'version', p_version, 'base_url', b, 'token_url', t, 'lists', coalesce(p_lists, false), 'grades', coalesce(p_grades, 'off'), 'category', nullif(trim(p_category), ''))),
          array['TOKEN_ENCRYPTION_KEY', 'KICK_SECRET'], current_person_id())
  on conflict (org_id, kind) do update set status = excluded.status, config = excluded.config, set_by = excluded.set_by, set_at = now();
  -- A saved id and secret are never sent to an address they were not entered for
  if was is not null and (was ->> 'base_url' is distinct from b or was ->> 'token_url' is distinct from t) then delete from connection_tokens where provider = 'student_system'; end if;
  perform write_audit('core.connection.set', 'Allowed', format('student_system %s, lists %s, grades %s', case when p_on then 'on' else 'off' end, coalesce(p_lists, false), coalesce(p_grades, 'off')));
  perform _publish('core.connection.changed', jsonb_build_object('kind', 'student_system', 'on', coalesce(p_on, false)), null);
  return jsonb_build_object('allowed', true, 'keys_needed', not exists (select 1 from connection_tokens where provider = 'student_system'));
end $$;
create function student_system_state() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c lms_connections := _link();
begin
  if coalesce(current_level(), 0) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Directors, chiefs and the System Architect see connections.'); end if;
  return jsonb_build_object('allowed', true, 'architect', current_level() = 6, 'sample', _link_sample(), 'own', _own_student_system(), 'status', coalesce(c.status, 'off'), 'config', coalesce(c.config, '{}'), 'set_at', c.set_at,
    'has_keys', exists (select 1 from connection_tokens where provider = 'student_system'), 'policy', legal_value('ai.connectors') -> 'student_system',
    'lists_shut', _link_shut('lists'), 'grades_shut', _link_shut(case when c.config ->> 'grades' = 'link' then 'link' else 'file' end));
end $$;

-- For the server function alone (service key): may this person save the id and secret, and the encrypted keeping of them
create function student_system_may_key() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) <> 6 then return jsonb_build_object('allowed', false, 'reason', 'Only the System Architect connects outside systems.'); end if;
  if _link_sample() then return jsonb_build_object('allowed', false, 'reason', 'Not connected in this demo.'); end if;
  if coalesce((_link()).config ->> 'token_url', '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Save the student system''s addresses first.'); end if;
  return jsonb_build_object('allowed', true, 'org', current_org(), 'person', current_person_id());
end $$;
create function student_system_keys_put(p_org uuid, p_person uuid, p_enc text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  if _link_sample() or coalesce(p_enc, '') = '' then return jsonb_build_object('allowed', false); end if;
  delete from connection_tokens where provider = 'student_system';
  insert into connection_tokens (person, provider, access_enc) values (p_person, 'student_system', p_enc);
  perform write_audit('core.connection.set', 'Allowed', 'student_system: id and secret saved');
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 3. Reading a list
-- ===========================================================================
-- What is waiting in one district for the server function, inside its own wall
create function _links_waiting_in(p_org uuid) returns table (org uuid, pull boolean, sends uuid[]) language plpgsql security definer set search_path = public as $$
declare h int; d date;
begin
    perform set_config('k12.org', p_org::text, true);
    -- Averages change. What couldn't go within a day, or before the link was turned off, waits for the teacher to press Send again.
    update grade_sends set status = 'Not sent', finished_at = now(), reason = 'It couldn''t go for a day, and averages may have changed since. Send it again.' where status = 'Ready' and way = 'link' and coalesce(decided_at, asked_at) < now() - interval '1 day';
    if coalesce((_link()).status, 'off') <> 'on' then
      update grade_sends set status = 'Not sent', finished_at = now(), reason = 'The link to the student system was turned off before this went.' where status = 'Ready' and way = 'link';
      return;
    end if;
    update roster_pulls set status = 'Failed', finished_at = now(), reason = 'The reading stopped before it was finished. Nothing changed.' where status = 'Reading' and started_at < now() - interval '1 hour';
    update grade_sends set status = 'Not sent', finished_at = now(), reason = 'No answer came back, so it isn''t known what the student system took. Look there before you send again.' where status = 'Sending' and started_at < now() - interval '1 hour';
    h := extract(hour from now() at time zone _tz()); d := _access_today();
    org := p_org; sends := '{}';
    pull := _link_shut('lists') is null and not exists (select 1 from roster_pulls where status = 'Reading')
      and (exists (select 1 from roster_pulls where status = 'Asked') or (h between 1 and 5 and not exists (select 1 from roster_pulls where how = 'night' and (asked_at at time zone _tz())::date = d)));
    if _link_shut('link') is null then sends := array(select id from grade_sends where status = 'Ready' and way = 'link' order by asked_at limit 200); end if;
    if pull or cardinality(sends) > 0 then return next; end if;
end $$;
-- Every district in turn. Like 0680's jobs, the list of districts is read as whoever runs this: the database's own timer or the server
-- function's service key, since k12_app sees no district before one is chosen.
create function _links_waiting() returns table (org uuid, pull boolean, sends uuid[]) language plpgsql security invoker set search_path = public as $$
declare o uuid;
begin
  for o in select g.id from organizations g where g.status = 'Active' and g.kind = 'district' loop return query select w.org, w.pull, w.sends from _links_waiting_in(o) w; end loop;
  perform set_config('k12.org', '', true);
end $$;
create function student_links_due() returns jsonb language sql security invoker set search_path = public as $$ select coalesce(jsonb_agg(jsonb_build_object('org', org, 'pull', pull, 'sends', sends)), '[]') from _links_waiting() $$;

-- Wakes the server function when there is something to do. Where the database can't make web calls (a test, a district's own server), its own timer calls /links.
create function _links_kick() returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if to_regnamespace('net') is not null then
    perform net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/oneroster-pull/links', body := '{}'::jsonb, headers := public._kick_headers(), timeout_milliseconds := 5000);
  end if;
exception when others then null;
end $$;
create function student_links_run_all() returns int language plpgsql security invoker set search_path = public as $$
declare n int := (select count(*) from _links_waiting());
begin
  if n > 0 then perform _links_kick(); end if;
  return n;
end $$;

create function ask_class_lists() returns jsonb language plpgsql security definer set search_path = public as $$
declare shut text := _link_shut('lists');
begin
  if not _rosters_office() then return refuse('learning.lists.ask', 'Curriculum and Instruction staff who also build schedules load class lists.', null); end if;
  if shut is not null then return jsonb_build_object('allowed', false, 'reason', shut); end if;
  if exists (select 1 from roster_pulls where status in ('Asked', 'Reading')) then return jsonb_build_object('allowed', false, 'reason', 'A list is already being read.'); end if;
  insert into roster_pulls (how, asked_by) values ('asked', current_person_id());
  perform write_audit('learning.lists.ask', 'Allowed', null);
  perform _links_kick();
  return jsonb_build_object('allowed', true);
end $$;

-- The three calls of the server function, with the service key: start, a page of rows, done
create function class_lists_start(p_org uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare p roster_pulls; c lms_connections; k text;
begin
  perform set_config('k12.org', p_org::text, true);
  if _link_shut('lists') is not null then return jsonb_build_object('allowed', false, 'reason', _link_shut('lists')); end if;
  if exists (select 1 from roster_pulls where status = 'Reading') then return jsonb_build_object('allowed', false, 'reason', 'Already reading.'); end if;
  select * into p from roster_pulls where status = 'Asked' order by asked_at limit 1 for update skip locked;
  if p.id is null then insert into roster_pulls (how) values ('night') returning * into p; end if;
  update roster_pulls set status = 'Reading', started_at = now() where id = p.id;
  c := _link(); select access_enc into k from connection_tokens where provider = 'student_system' order by updated_at desc limit 1;
  if k is null then
    update roster_pulls set status = 'Failed', finished_at = now(), reason = 'The id and secret for the student system aren''t saved yet.' where id = p.id;
    return jsonb_build_object('allowed', false, 'reason', 'No id and secret are saved.');
  end if;
  return jsonb_build_object('allowed', true, 'pull', p.id, 'version', c.config ->> 'version', 'base_url', c.config ->> 'base_url', 'token_url', c.config ->> 'token_url', 'keys', k);
end $$;
-- Only these parts of what the student system says are kept. A birth date, a phone number or a student's email is dropped here.
create function _roster_keep(p_kind text) returns text[] language sql immutable set search_path = public as $$
  select case p_kind when 'org' then array['name', 'type', 'identifier'] when 'session' then array['title', 'type', 'startDate', 'endDate', 'parentSourcedId']
    when 'course' then array['title', 'courseCode', 'grades', 'subjects'] when 'class' then array['title', 'classCode', 'courseSourcedId', 'schoolSourcedId', 'termSourcedIds', 'periods']
    when 'user' then array['role', 'identifier', 'username', 'givenName', 'familyName', 'grades', 'email', 'primaryOrgSourcedId', 'orgSourcedIds']
    when 'enrollment' then array['classSourcedId', 'userSourcedId', 'role', 'beginDate', 'endDate'] end
$$;
create function _roster_take(p_pull uuid, p_kind text, p_rows jsonb) returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  insert into roster_rows (pull, kind, source_id, data)
  select distinct on (r ->> 'sourcedId') p_pull, p_kind, r ->> 'sourcedId',
         (select coalesce(jsonb_object_agg(k, left(r ->> k, 400)), '{}') from unnest(_roster_keep(p_kind)) k where coalesce(r ->> k, '') <> '' and not (k = 'email' and r ->> 'role' = 'student'))
    from jsonb_array_elements(coalesce(p_rows, '[]')) r
   where coalesce(r ->> 'sourcedId', '') <> '' and lower(coalesce(r ->> 'status', 'active')) <> 'tobedeleted'
  on conflict (org_id, pull, kind, source_id) do update set data = excluded.data;
  get diagnostics n = row_count; return n;
end $$;
create function class_lists_rows(p_org uuid, p_pull uuid, p_kind text, p_rows jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  if not exists (select 1 from roster_pulls where id = p_pull and status = 'Reading') then return jsonb_build_object('allowed', false, 'reason', 'That reading is over.'); end if;
  if _roster_keep(p_kind) is null then return jsonb_build_object('allowed', false, 'reason', 'Not a part of a class list.'); end if;
  return jsonb_build_object('allowed', true, 'rows', _roster_take(p_pull, p_kind, p_rows));
end $$;

create function _roster_date(p text) returns date language plpgsql immutable set search_path = public as $$
begin return left(p, 10)::date; exception when others then return null; end $$;

-- Who and what each row is here
create function _roster_match(p_pull uuid) returns void language plpgsql security definer set search_path = public set jit = off set enable_nestloop = off as $$
begin
  update roster_rows set here = null, problem = null where pull = p_pull;
  -- a campus, by what a person said, its key, or its name
  update roster_rows r set here = coalesce((select i.campus from student_system_ids i where i.kind = 'campus' and i.source_id = r.source_id),
      (select l.id from records l where l.kind = 'location' and l.key = r.data ->> 'identifier'),
      (select l.id from records l where l.kind = 'location' and _plain_name(regexp_replace(l.name, ' \((demo|synthetic)\)$', '')) = _plain_name(r.data ->> 'name') order by l.key limit 1))
   where r.pull = p_pull and r.kind = 'org';
  update roster_rows r set problem = case when i.left_out then 'left_out' else 'no_campus' end from roster_rows o left join student_system_ids i on i.kind = 'campus' and i.source_id = o.source_id
   where r.pull = p_pull and r.kind = 'org' and o.pull = p_pull and o.kind = 'org' and o.source_id = r.source_id and r.here is null and coalesce(r.data ->> 'type', '') = 'school';
  update roster_rows r set here = coalesce((select s.id from academic_sessions s where s.source_id = r.source_id limit 1),
      (select s.id from academic_sessions s where s.name = r.data ->> 'title' and s.kind = _roster_kind(r.data ->> 'type') and s.source_id is null limit 1)) where r.pull = p_pull and r.kind = 'session';
  update roster_rows r set here = (select c.id from courses c where c.code = coalesce(r.data ->> 'courseCode', r.source_id)) where r.pull = p_pull and r.kind = 'course';
  -- a class, by the student system's own id, or the same course, campus, term and section with no id yet
  update roster_rows r set here = c.id from (select distinct on (source_id) id, source_id from classes where source_id is not null and status <> 'district' order by source_id, status, id) c where r.pull = p_pull and r.kind = 'class' and c.source_id = r.source_id;
  with k as materialized (select r.source_id, r.data ->> 'classCode' section, co.here course, o.here campus, s.here session, count(*) over (partition by co.here, o.here, s.here, r.data ->> 'classCode') n, r.here from roster_rows r
      join roster_rows co on co.pull = p_pull and co.kind = 'course' and co.source_id = r.data ->> 'courseSourcedId' and co.here is not null join roster_rows o on o.pull = p_pull and o.kind = 'org' and o.source_id = r.data ->> 'schoolSourcedId' and o.here is not null
      join roster_rows s on s.pull = p_pull and s.kind = 'session' and s.source_id = split_part(r.data ->> 'termSourcedIds', ',', 1) and s.here is not null where r.pull = p_pull and r.kind = 'class')
  update roster_rows r set here = c.id from k join classes c on c.course = k.course and c.campus = k.campus and c.session = k.session and c.section = k.section and c.source_id is null and c.status = 'active'
   where k.n = 1 and k.here is null and r.pull = p_pull and r.kind = 'class' and r.source_id = k.source_id;
  -- a class put away here stays away, whatever the list still says
  update roster_rows r set problem = 'put_away' from classes c where r.pull = p_pull and r.kind = 'class' and r.here = c.id and c.status <> 'active';
  update roster_rows r set problem = 'no_place' where r.pull = p_pull and r.kind = 'class' and (
      not exists (select 1 from roster_rows o where o.pull = p_pull and o.kind = 'org' and o.source_id = r.data ->> 'schoolSourcedId' and o.here is not null)
      or not exists (select 1 from roster_rows o where o.pull = p_pull and o.kind = 'course' and o.source_id = r.data ->> 'courseSourcedId')
      or not exists (select 1 from roster_rows o where o.pull = p_pull and o.kind = 'session' and o.source_id = split_part(r.data ->> 'termSourcedIds', ',', 1) and _roster_date(o.data ->> 'startDate') is not null and _roster_date(o.data ->> 'endDate') is not null));
  -- a student, by what a person said, or the district's student number. Never by name alone.
  update roster_rows r set here = s.id, problem = case when s.id is null then 'no_match' when s.status <> 'enrolled' then 'not_enrolled'
        when _plain_name(s.last_name) <> _plain_name(r.data ->> 'familyName') and _plain_name(s.first_name) <> _plain_name(r.data ->> 'givenName') then 'other_name' end
    from (select q.source_id, coalesce(a.id, b.id) id, coalesce(a.status, b.status) status, coalesce(a.first_name, b.first_name) first_name, coalesce(a.last_name, b.last_name) last_name
            from roster_rows q left join students a on a.local_id = q.data ->> 'identifier' left join students b on b.local_id = q.data ->> 'username' where q.pull = p_pull and q.kind = 'user') s
   where r.pull = p_pull and r.kind = 'user' and r.data ->> 'role' = 'student' and s.source_id = r.source_id;
  update roster_rows r set here = i.person, problem = case when i.person is null then 'no_match' end
    from (select distinct on (q.source_id) q.source_id, p.id person from roster_rows q left join people p on p.active and lower(p.email) = lower(q.data ->> 'email')
           where q.pull = p_pull and q.kind = 'user' and coalesce(q.data ->> 'role', '') <> 'student' order by q.source_id, p.level desc nulls last, p.id) i
   where r.pull = p_pull and r.kind = 'user' and r.source_id = i.source_id and r.data ->> 'role' in ('teacher', 'aide', 'administrator', 'proctor');
  -- someone the link knew before, whose number or email is new to us: the same person until someone says otherwise, and nothing of theirs ends
  update roster_rows r set here = coalesce(i.student, i.person), problem = 'new_number' from student_system_ids i
   where r.pull = p_pull and r.kind = 'user' and r.here is null and r.problem = 'no_match' and i.source_id = r.source_id and not i.left_out and i.kind = case when r.data ->> 'role' = 'student' then 'student' else 'staff' end and coalesce(i.student, i.person) is not null;
  -- what a person decided comes last, and stays
  update roster_rows r set here = coalesce(i.student, i.person), problem = case when i.left_out then 'left_out' when i.student is not null and (select status from students where id = i.student) <> 'enrolled' then 'not_enrolled' end
    from student_system_ids i where r.pull = p_pull and r.kind = 'user' and i.source_id = r.source_id and i.decided_by is not null and i.kind = case when r.data ->> 'role' = 'student' then 'student' else 'staff' end;
end $$;
create function _roster_kind(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'schoolYear' then 'school_year' when 'semester' then 'semester' when 'gradingPeriod' then 'grading_period' else 'term' end
$$;

-- What the list would change, written down. Reads only; the change itself is _roster_apply.
create function _roster_compare(p_pull uuid) returns void language plpgsql security definer set search_path = public set jit = off set enable_nestloop = off as $$
declare d date := _access_today(); have int; ends int; th int; tends int; lim numeric := coalesce((_setting('lms_roster_end_limit') #>> '{}')::numeric, 10);
begin
  perform _roster_match(p_pull);
  delete from roster_changes where pull = p_pull;
  insert into roster_changes (pull, what, class, class_source, class_name, course, detail)
  select p_pull, case when r.here is null then 'class_added' else 'class_changed' end, r.here, r.source_id, coalesce(r.data ->> 'title', 'Class ' || r.source_id), coalesce(co.data ->> 'courseCode', co.source_id),
         jsonb_strip_nulls(jsonb_build_object('campus', (select name from records where id = o.here), 'was', case when c.name is distinct from r.data ->> 'title' then c.name end))
    from roster_rows r left join classes c on c.id = r.here left join roster_rows co on co.pull = p_pull and co.kind = 'course' and co.source_id = r.data ->> 'courseSourcedId'
    left join roster_rows o on o.pull = p_pull and o.kind = 'org' and o.source_id = r.data ->> 'schoolSourcedId'
   where r.pull = p_pull and r.kind = 'class' and r.problem is null
     and (r.here is null or (r.data ->> 'title' is not null and c.name <> r.data ->> 'title') or (r.data ->> 'periods' is not null and c.period is distinct from split_part(r.data ->> 'periods', ',', 1)));
  -- the students the list has in each class, and those here now
  with cls as materialized (select r.source_id, r.here, coalesce(r.data ->> 'title', 'Class ' || r.source_id) title, coalesce(co.data ->> 'courseCode', co.source_id) course from roster_rows r left join roster_rows co on co.pull = p_pull and co.kind = 'course' and co.source_id = r.data ->> 'courseSourcedId'
                             where r.pull = p_pull and r.kind = 'class' and r.problem is null),
  -- classes the student system gave us before, still running, that it no longer lists
  gone as materialized (select c.id, c.name, co.code from classes c join courses co on co.id = c.course join academic_sessions s on s.id = c.session
                         where c.status = 'active' and c.source_id is not null and c.source_id not like 'sis:%' and s.ends_on >= d and not exists (select 1 from roster_rows r where r.pull = p_pull and r.kind = 'class' and r.source_id = c.source_id)),
  e as materialized (select e.data ->> 'classSourcedId' csrc, e.data ->> 'userSourcedId' usrc, e.data ->> 'role' erole, _roster_date(e.data ->> 'beginDate') b, _roster_date(e.data ->> 'endDate') z,
                       u.source_id is not null here_too, coalesce(u.here, i.student, i.person) who, u.problem, coalesce(u.data ->> 'role', case when i.kind = 'student' then 'student' when i.kind = 'staff' then 'teacher' end) urole
                       from roster_rows e left join roster_rows u on u.pull = p_pull and u.kind = 'user' and u.source_id = e.data ->> 'userSourcedId'
                       left join student_system_ids i on i.source_id = e.data ->> 'userSourcedId' and i.kind in ('student', 'staff') and not i.left_out and u.source_id is null
                      where e.pull = p_pull and e.kind = 'enrollment'),
  -- someone named on a class list whose own record didn't come: nobody's place in that class ends until it does
  unsure as materialized (select csrc, count(*) n from e where who is null and not here_too group by csrc),
  want as materialized (select cls.source_id, cls.here, cls.title, cls.course, e.who student, min(e.b) b, bool_or(e.z is null) open, max(e.z) z from e join cls on cls.source_id = e.csrc
                         where coalesce(e.erole, e.urole) = 'student' and e.who is not null and e.problem is null and exists (select 1 from students s where s.id = e.who) group by 1, 2, 3, 4, 5
                         having bool_or(e.z is null or e.z > d)),
  held as materialized (select distinct cls.here, e.who from e join cls on cls.source_id = e.csrc where e.problem is not null and e.who is not null and cls.here is not null),
  have as materialized (select en.class, en.student from class_enrollments en where (en.ends_on is null or en.ends_on >= d) and (en.class in (select here from cls where here is not null) or en.class in (select id from gone))),
  a as (insert into roster_changes (pull, what, class, class_source, class_name, course, student, on_day)
        select p_pull, case when exists (select 1 from class_enrollments x where x.class = w.here and x.student = w.student) then 'place_back' else 'place_added' end, w.here, w.source_id, w.title, w.course, w.student, greatest(w.b, case when w.here is not null and w.b is null then d end)
          from want w where not exists (select 1 from have h where h.class = w.here and h.student = w.student)),
  z as (insert into roster_changes (pull, what, class, class_name, course, student, on_day)
        select p_pull, 'place_ended', h.class, c.name, co.code, h.student, d - 1 from have h join classes c on c.id = h.class join courses co on co.id = c.course
         where not exists (select 1 from want w where w.here = h.class and w.student = h.student) and not exists (select 1 from held x where x.here = h.class and x.who = h.student)
           and not exists (select 1 from unsure y join cls on cls.source_id = y.csrc where cls.here = h.class)),
  g as (insert into roster_changes (pull, what, class, class_name, course) select p_pull, 'class_gone', id, name, code from gone where exists (select 1 from have where have.class = gone.id)),
  t as materialized (select distinct cls.source_id, cls.here, cls.title, cls.course, e.who from e join cls on cls.source_id = e.csrc
                      where e.erole = 'teacher' and e.problem is null and e.who is not null and (e.z is null or e.z > d) and exists (select 1 from people p where p.id = e.who)),
  ta as (insert into roster_changes (pull, what, class, class_source, class_name, course, person) select p_pull, 'teacher_added', t.here, t.source_id, t.title, t.course, t.who from t
          where not exists (select 1 from class_staff s where s.class = t.here and s.person = t.who and s.role in ('teacher', 'co_teacher') and (s.ends_on is null or s.ends_on >= d))),
  tz as (insert into roster_changes (pull, what, class, class_name, course, person, on_day) select p_pull, 'teacher_ended', s.class, cls.title, cls.course, s.person, d - 1 from class_staff s join cls on cls.here = s.class
          where s.from_link and s.role = 'teacher' and (s.ends_on is null or s.ends_on >= d) and not exists (select 1 from t where t.here = s.class and t.who = s.person)
            and not exists (select 1 from unsure y where y.csrc = cls.source_id) and not exists (select 1 from held x where x.here = s.class and x.who = s.person)),
  m as (insert into roster_changes (pull, what, class, class_source, class_name, said) select p_pull, 'held', cls.here, cls.source_id, cls.title,
          format('%s on this list %s no record of their own in what came. No one''s place in the class ends until they do.', _n_words(y.n, 'person', 'people'), case when y.n = 1 then 'has' else 'have' end) from unsure y join cls on cls.source_id = y.csrc)
  select (select count(*) from have), (select count(*) from class_staff s join cls on cls.here = s.class where s.from_link and s.role = 'teacher' and (s.ends_on is null or s.ends_on >= d)) into have, th;
  -- people and campuses that need a person
  insert into roster_changes (pull, what, student, source_id, said, detail)
  select p_pull, case when r.problem = 'no_match' then 'unmatched' else 'held' end, case when r.data ->> 'role' = 'student' then r.here end, r.source_id, trim(concat_ws(' ', r.data ->> 'givenName', r.data ->> 'familyName')),
         jsonb_strip_nulls(jsonb_build_object('who', case when r.data ->> 'role' = 'student' then 'student' else 'staff' end, 'why', r.problem, 'number', case when r.data ->> 'role' = 'student' then coalesce(r.data ->> 'identifier', r.data ->> 'username') end, 'email', r.data ->> 'email', 'grade', split_part(r.data ->> 'grades', ',', 1),
           'first', r.data ->> 'givenName', 'last', r.data ->> 'familyName', 'campus', (select o.here from roster_rows o where o.pull = p_pull and o.kind = 'org' and o.source_id = coalesce(r.data ->> 'primaryOrgSourcedId', split_part(r.data ->> 'orgSourcedIds', ',', 1)))))
    from roster_rows r where r.pull = p_pull and r.kind = 'user' and r.problem in ('no_match', 'other_name', 'not_enrolled', 'new_number')
     and r.source_id in (select e.data ->> 'userSourcedId' from roster_rows e join roster_rows c on c.pull = p_pull and c.kind = 'class' and c.problem is null and c.source_id = e.data ->> 'classSourcedId' where e.pull = p_pull and e.kind = 'enrollment');
  insert into roster_changes (pull, what, student, source_id, said)
  select p_pull, 'name_differs', s.id, r.source_id, trim(concat_ws(' ', r.data ->> 'givenName', r.data ->> 'familyName')) from roster_rows r join students s on s.id = r.here
   where r.pull = p_pull and r.kind = 'user' and r.problem is null and r.data ->> 'role' = 'student' and (_plain_name(s.last_name) <> _plain_name(r.data ->> 'familyName') or _plain_name(s.first_name) <> _plain_name(r.data ->> 'givenName'))
     and not exists (select 1 from student_system_ids i where i.kind = 'student' and i.source_id = r.source_id and i.decided_by is not null);
  insert into roster_changes (pull, what, source_id, said, detail) select p_pull, 'unmatched', r.source_id, r.data ->> 'name', '{"who":"campus"}' from roster_rows r where r.pull = p_pull and r.kind = 'org' and r.problem = 'no_campus';
  insert into roster_changes (pull, what, class_source, class_name, detail) select p_pull, 'skipped', r.source_id, coalesce(r.data ->> 'title', r.source_id), jsonb_build_object('why', r.problem) from roster_rows r where r.pull = p_pull and r.kind = 'class' and r.problem in ('no_place', 'put_away');
  -- out of one section and into another of the same course is a move, not an ending
  update roster_changes c set moved = true
    from (select o.id, bool_or(o.what = 'place_ended') over w and bool_or(o.what <> 'place_ended') over w both_ from roster_changes o where o.pull = p_pull and o.what in ('place_ended', 'place_added', 'place_back') window w as (partition by o.student, o.course)) m
   where m.both_ and c.id = m.id;
  ends := (select count(*) from roster_changes where pull = p_pull and what = 'place_ended' and not moved);
  tends := (select count(*) from roster_changes where pull = p_pull and what = 'teacher_ended');
  update roster_pulls p set counts = (select coalesce(jsonb_object_agg(what, n), '{}') from (select what, count(*) n from roster_changes where pull = p_pull group by what) x)
      || jsonb_build_object('places', have, 'really_ended', ends, 'moved', (select count(distinct (student, course)) from roster_changes where pull = p_pull and moved),
           'classes', (select count(*) from roster_rows where pull = p_pull and kind = 'class'), 'listed', (select count(*) from roster_rows where pull = p_pull and kind = 'enrollment'),
           'end_share', case when have > 0 then round(ends * 100.0 / have, 1) else 0 end, 'limit', lim, 'over', ends * 100.0 > lim * greatest(have, 1) or tends * 100.0 > lim * greatest(th, 1)),
    mark = (select md5(coalesce(string_agg(concat_ws('|', what, class, class_source, student, person, source_id), ',' order by what, class::text, class_source, student::text, person::text, source_id), '')) from roster_changes where pull = p_pull)
   where p.id = p_pull;
end $$;

-- Does what was written down. Everything or nothing: an error leaves the lists as they were.
create function _roster_apply(p_pull uuid) returns void language plpgsql security definer set search_path = public set jit = off set enable_nestloop = off as $$
declare d date := _access_today();
begin
  -- terms, courses and classes first, so there is somewhere to put people
  insert into academic_sessions (name, kind, starts_on, ends_on, source_id) select r.data ->> 'title', _roster_kind(r.data ->> 'type'), _roster_date(r.data ->> 'startDate'), _roster_date(r.data ->> 'endDate'), r.source_id
    from roster_rows r where r.pull = p_pull and r.kind = 'session' and r.here is null and coalesce(r.data ->> 'title', '') <> '' and _roster_date(r.data ->> 'endDate') >= _roster_date(r.data ->> 'startDate');
  update roster_rows r set here = s.id from academic_sessions s where r.pull = p_pull and r.kind = 'session' and r.here is null and s.source_id = r.source_id;
  update academic_sessions s set source_id = r.source_id, starts_on = _roster_date(r.data ->> 'startDate'), ends_on = _roster_date(r.data ->> 'endDate'),
         parent = coalesce((select p.here from roster_rows p where p.pull = p_pull and p.kind = 'session' and p.source_id = r.data ->> 'parentSourcedId' and p.here <> s.id), s.parent)
    from roster_rows r where r.pull = p_pull and r.kind = 'session' and r.here = s.id and _roster_date(r.data ->> 'endDate') >= _roster_date(r.data ->> 'startDate');
  insert into courses (code, title, subject, grade_levels, source_id)
  select distinct on (coalesce(r.data ->> 'courseCode', r.source_id)) coalesce(r.data ->> 'courseCode', r.source_id), coalesce(r.data ->> 'title', r.data ->> 'courseCode', r.source_id), nullif(split_part(coalesce(r.data ->> 'subjects', ''), ',', 1), ''), coalesce(string_to_array(nullif(replace(r.data ->> 'grades', ' ', ''), ''), ','), '{}'), r.source_id
    from roster_rows r where r.pull = p_pull and r.kind = 'course' order by 1, r.source_id
  on conflict (org_id, code) do update set source_id = excluded.source_id, title = excluded.title;
  update roster_rows r set here = c.id from courses c where r.pull = p_pull and r.kind = 'course' and c.code = coalesce(r.data ->> 'courseCode', r.source_id);
  insert into classes (course, campus, session, section, period, name, source_id)
  select co.here, o.here, s.here, case when count(*) over (partition by co.here, o.here, s.here, r.data ->> 'classCode') > 1 or r.data ->> 'classCode' is null or exists (select 1 from classes x where x.course = co.here and x.campus = o.here and x.session = s.here and x.section = r.data ->> 'classCode')
            then left(concat_ws('-', r.data ->> 'classCode', r.source_id), 80) else r.data ->> 'classCode' end, nullif(split_part(coalesce(r.data ->> 'periods', ''), ',', 1), ''), coalesce(r.data ->> 'title', 'Class ' || r.source_id), r.source_id
    from roster_rows r join roster_rows co on co.pull = p_pull and co.kind = 'course' and co.source_id = r.data ->> 'courseSourcedId' and co.here is not null
    join roster_rows o on o.pull = p_pull and o.kind = 'org' and o.source_id = r.data ->> 'schoolSourcedId' and o.here is not null
    join roster_rows s on s.pull = p_pull and s.kind = 'session' and s.source_id = split_part(r.data ->> 'termSourcedIds', ',', 1) and s.here is not null
   where r.pull = p_pull and r.kind = 'class' and r.problem is null and r.here is null;
  update roster_rows r set here = c.id from classes c where r.pull = p_pull and r.kind = 'class' and r.here is null and c.source_id = r.source_id;
  insert into grading_categories (class, name, weight) select c.class, k.n, k.w from (select r.here class from roster_rows r join roster_changes x on x.pull = p_pull and x.what = 'class_added' and x.class_source = r.source_id where r.pull = p_pull and r.kind = 'class' and r.here is not null) c,
    (values ('Daily work', 40), ('Assessments', 60)) k(n, w) on conflict do nothing;
  insert into record_classifications (table_name, record_id, series_number, trigger_dates, source, classified_by) select 'classes', r.here::text, 'SD3325-02', '{}', 'default_map', current_person_id()
    from roster_rows r join roster_changes x on x.pull = p_pull and x.what = 'class_added' and x.class_source = r.source_id where r.pull = p_pull and r.kind = 'class' and r.here is not null on conflict do nothing;
  update classes c set source_id = r.source_id, name = coalesce(r.data ->> 'title', c.name), period = coalesce(nullif(split_part(r.data ->> 'periods', ',', 1), ''), c.period), status = 'active' from roster_rows r where r.pull = p_pull and r.kind = 'class' and r.problem is null and r.here = c.id;
  update roster_changes x set class = r.here from roster_rows r where x.pull = p_pull and x.class is null and r.pull = p_pull and r.kind = 'class' and r.source_id = x.class_source;
  -- people: a place starts, starts again, or gets a last day. No row goes away.
  insert into class_enrollments (class, student, starts_on) select x.class, x.student, coalesce(x.on_day, d) from roster_changes x where x.pull = p_pull and x.what in ('place_added', 'place_back') and x.class is not null
  on conflict (org_id, class, student) do update set ends_on = null;
  update class_enrollments e set ends_on = x.on_day from roster_changes x where x.pull = p_pull and x.what = 'place_ended' and e.class = x.class and e.student = x.student;
  insert into class_staff (class, person, role, from_link) select x.class, x.person, 'teacher', true from roster_changes x where x.pull = p_pull and x.what = 'teacher_added' and x.class is not null
  on conflict (org_id, class, person, role) do update set ends_on = null, from_link = true;
  update class_staff s set ends_on = x.on_day from roster_changes x where x.pull = p_pull and x.what = 'teacher_ended' and s.class = x.class and s.person = x.person and s.role = 'teacher' and s.from_link;
  insert into student_system_ids (kind, source_id, campus, student, person)
  select k, source_id, case when k = 'campus' then here end, case when k = 'student' then here end, case when k = 'staff' then here end
    from (select r.source_id, r.here, case when r.kind = 'org' then 'campus' when r.data ->> 'role' = 'student' then 'student' else 'staff' end k from roster_rows r where r.pull = p_pull and r.kind in ('org', 'user') and r.here is not null and r.problem is null) x
  on conflict (org_id, kind, source_id) do update set last_seen = current_date, campus = excluded.campus, student = excluded.student, person = excluded.person where student_system_ids.decided_by is null;
  update roster_changes set done = true where pull = p_pull and (class is not null and what not in ('held', 'skipped'));
  delete from roster_rows where pull = p_pull;
  update roster_pulls set status = 'Loaded', finished_at = now(), reason = null where id = p_pull;
  perform _publish('learning.roster.imported', jsonb_build_object('pull', p_pull, 'loaded', (select counts from roster_pulls where id = p_pull)), null);
  perform write_audit('learning.lists.load', 'Allowed', format('list %s: %s', p_pull, (select counts from roster_pulls where id = p_pull)));
end $$;

-- A list has come in, or couldn't be read: it loads itself, waits for a person, or stops
create function _roster_decide(p_pull uuid) returns text language plpgsql security definer set search_path = public as $$
declare p roster_pulls; say text; st text; first_ boolean := not exists (select 1 from roster_pulls where status = 'Loaded' and how <> 'sample');
begin
  update roster_pulls set status = 'Set aside', reason = 'A newer list came.' where status in ('Waiting', 'Stopped') and id <> p_pull;
  delete from roster_rows where pull <> p_pull and pull in (select id from roster_pulls where status = 'Set aside');
  perform _roster_compare(p_pull);
  select * into p from roster_pulls where id = p_pull;
  if (p.counts ->> 'classes')::int = 0 or (p.counts ->> 'listed')::int = 0 then
    st := 'Failed'; say := 'The student system answered with no classes, or nobody in them. Nothing changed.'; delete from roster_changes where pull = p_pull; delete from roster_rows where pull = p_pull;
  elsif first_ or p.how = 'sample' then st := 'Waiting'; say := 'This is the first list. Nothing changes until someone has looked at it and accepted it.';
  elsif (p.counts ->> 'over')::boolean then
    st := 'Stopped'; say := format('This list would take %s%% of students out of their classes, or too many teachers. The district stops at %s%%. Nothing changed.', p.counts ->> 'end_share', trim_scale((p.counts ->> 'limit')::numeric));
  else perform _roster_apply(p_pull); return 'Loaded'; end if;
  update roster_pulls set status = st, reason = say, finished_at = now() where id = p_pull;
  return st;
end $$;
create function _links_tell(p_what text, p_reason text) returns void language plpgsql security definer set search_path = public as $$
declare who uuid := (select x from (select decided_by x, decided_at t from roster_pulls where decided_by is not null union all select asked_by, asked_at from roster_pulls where asked_by is not null) q order by t desc limit 1);
begin
  if who is not null then perform notify(who, 'learning.student_system', jsonb_build_object('what', p_what, 'reason', p_reason), null); end if;
end $$;
create function class_lists_done(p_org uuid, p_pull uuid, p_error text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare st text;
begin
  perform set_config('k12.org', p_org::text, true);
  if not exists (select 1 from roster_pulls where id = p_pull and status = 'Reading') then return jsonb_build_object('allowed', false, 'reason', 'That reading is over.'); end if;
  if p_error is null then
    begin st := _roster_decide(p_pull);
    exception when others then p_error := 'The list could not be loaded, and nothing changed: ' || left(sqlerrm, 200); end;
  end if;
  if p_error is not null then
    delete from roster_rows where pull = p_pull; st := 'Failed';
    update roster_pulls set status = 'Failed', finished_at = now(), reason = left(p_error, 400) where id = p_pull;
    perform write_audit('learning.lists.load', 'Failed', left(p_error, 200));
  end if;
  if st in ('Waiting', 'Stopped', 'Failed') then perform _links_tell(case st when 'Failed' then 'Class lists were not read' else 'A class list is waiting for you' end, (select reason from roster_pulls where id = p_pull)); end if;
  return jsonb_build_object('allowed', true, 'status', st);
end $$;

-- A person accepts the list they looked at, or puts it aside
create function decide_class_lists(p_pull uuid, p_accept boolean, p_mark text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare p roster_pulls;
begin
  if not _rosters_office() then return refuse('learning.lists.load', 'Curriculum and Instruction staff who also build schedules load class lists.', p_pull::text); end if;
  select * into p from roster_pulls where id = p_pull for update;
  if p.id is null or p.status not in ('Waiting', 'Stopped') then return jsonb_build_object('allowed', false, 'reason', 'That list isn''t waiting any more.'); end if;
  if not coalesce(p_accept, false) then
    update roster_pulls set status = 'Set aside', reason = 'Put aside. Nothing changed.', decided_by = current_person_id(), decided_at = now() where id = p_pull;
    delete from roster_rows where pull = p_pull;
    perform write_audit('learning.lists.load', 'Allowed', format('list %s put aside', p_pull));
    return jsonb_build_object('allowed', true, 'said', 'Put aside. Nothing changed.');
  end if;
  if p.how <> 'sample' and _link_shut('lists') is not null then return jsonb_build_object('allowed', false, 'reason', _link_shut('lists')); end if;
  perform _roster_compare(p_pull);
  if p_mark is distinct from (select mark from roster_pulls where id = p_pull) then return jsonb_build_object('allowed', false, 'reason', 'Something changed since you opened this list. Look again, then accept it.'); end if;
  update roster_pulls set decided_by = current_person_id(), decided_at = now() where id = p_pull;
  perform _roster_apply(p_pull);
  return jsonb_build_object('allowed', true, 'said', 'Loaded.');
exception when sqlstate 'P0001' then return refuse('learning.lists.load', sqlerrm, p_pull::text);     -- a legal hold, which says why
end $$;

-- Someone or some campus the list names that couldn't be matched: a person says who it is, or leaves it out
create function match_in_student_system(p_pull uuid, p_source_id text, p_who text, p_number text default null, p_email text default null, p_campus uuid default null, p_leave_out boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare st uuid; pe uuid; ca uuid; k text := case p_who when 'student' then 'student' when 'campus' then 'campus' when 'staff' then 'staff' end;
begin
  if not _rosters_office() then return refuse('learning.lists.match', 'Curriculum and Instruction staff who also build schedules say who is who.', p_source_id); end if;
  if k is null or not exists (select 1 from roster_changes where pull = p_pull and source_id = p_source_id and what in ('unmatched', 'held')) then return jsonb_build_object('allowed', false, 'reason', 'That name isn''t waiting any more.'); end if;
  if not coalesce(p_leave_out, false) then
    if k = 'student' then select id into st from students where local_id = trim(p_number); if st is null then return jsonb_build_object('allowed', false, 'reason', 'No student here has that number.'); end if;
    elsif k = 'staff' then select id into pe from people where active and lower(email) = lower(trim(p_email)); if pe is null then return jsonb_build_object('allowed', false, 'reason', 'No one on staff here has that email.'); end if;
    else select id into ca from records where id = p_campus and kind = 'location'; if ca is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a campus.'); end if; end if;
  end if;
  insert into student_system_ids (kind, source_id, campus, student, person, left_out, decided_by, decided_at) values (k, p_source_id, ca, st, pe, coalesce(p_leave_out, false), current_person_id(), now())
  on conflict (org_id, kind, source_id) do update set campus = excluded.campus, student = excluded.student, person = excluded.person, left_out = excluded.left_out, decided_by = excluded.decided_by, decided_at = now(), last_seen = current_date;
  perform write_audit('learning.lists.match', 'Allowed', format('%s %s %s', k, p_source_id, case when p_leave_out then 'left out' else coalesce(st, pe, ca)::text end));
  if exists (select 1 from roster_pulls where id = p_pull and status in ('Waiting', 'Stopped')) then perform _roster_compare(p_pull); end if;
  return jsonb_build_object('allowed', true, 'said', case when p_leave_out then 'Left out.' when exists (select 1 from roster_pulls where id = p_pull and status = 'Loaded') then 'Matched. The next list puts them in their classes.' else 'Matched.' end);
exception when sqlstate 'P0001' then return refuse('learning.lists.match', sqlerrm, p_source_id);
end $$;

-- A OneRoster file loaded by hand (0080) teaches the same ids, so a grades file can name each student the way the student system does
select pg_temp.swap('oneroster_import(jsonb,boolean)', $x$        else users_m := users_m || jsonb_build_object(r ->> 'sourcedId', jsonb_build_object('student', st)); end if;$x$,
  $x$        else users_m := users_m || jsonb_build_object(r ->> 'sourcedId', jsonb_build_object('student', st));
          insert into student_system_ids (kind, source_id, student) values ('student', r ->> 'sourcedId', st) on conflict (org_id, kind, source_id) do update set student = excluded.student, last_seen = current_date where student_system_ids.decided_by is null;
        end if;$x$);


-- A large district's list takes longer than a screen's answer may (0181)
alter function class_lists_done(uuid, uuid, text) set statement_timeout = '600s';
alter function class_lists_rows(uuid, uuid, text, jsonb) set statement_timeout = '120s';
alter function decide_class_lists(uuid, boolean, text) set statement_timeout = '300s';
alter function match_in_student_system(uuid, text, text, text, text, uuid, boolean) set statement_timeout = '120s';

-- ===========================================================================
-- 4. Grades going back: what would be sent
-- ===========================================================================
-- The grading periods a class has: those under its own term when there are any, else those on the same days, else its term.
create function _class_periods(p_class uuid) returns table(id uuid, name text, starts_on date, ends_on date, source_id text) language sql stable security definer set search_path = public as $$
  with recursive k as (select s.* from classes c join academic_sessions s on s.id = c.session where c.id = p_class),
  under as (select s.id, 1 as depth from academic_sessions s join k on s.parent = k.id union all select s.id, u.depth + 1 from academic_sessions s join under u on s.parent = u.id where u.depth < 5),
  near as materialized (select s.*, s.id in (select under.id from under) mine from academic_sessions s join k on s.starts_on <= k.ends_on and s.ends_on >= k.starts_on where s.kind = 'grading_period'),
  own as (select * from near where near.mine or not exists (select 1 from near n where n.mine))
  select own.id, own.name, own.starts_on, own.ends_on, own.source_id from own
  union all select k.id, k.name, k.starts_on, k.ends_on, k.source_id from k where not exists (select 1 from near)
$$;
-- The work of one period, for everyone in the class. The same rules as the gradebook's average (0591): only work in a category counts, so
-- practice and district tests that don't count never get here; what lateness takes off is off; the lowest scores a category leaves out are the
-- lowest of this period. A score the student can't see yet is held back. Work turned in and not graded has no score, never a zero.
create function _period_items(p_class uuid, p_period uuid) returns table(student uuid, assignment uuid, title text, category uuid, weight numeric, points numeric, due timestamptz, earned numeric, held boolean, waiting boolean, dropped boolean)
language sql stable security definer set search_path = public as $$
  with per as materialized (select x.starts_on, x.ends_on, _tz() tz, coalesce((select (value #>> '{}')::boolean from settings where key = 'lms_missing_as_zero'), false) zero from _class_periods(p_class) x where x.id = p_period),
  i as materialized (
    select q.student, q.assignment, a.title, gc.id cat, gc.weight, gc.drop_lowest, a.points, a.due_at, coalesce(q.due, g.graded_at, a.publish_at, a.created_at) at_,
           case when coalesce(q.excused, false) then null when q.score is not null and q.released then _counts(q.score, a.points, g.late_percent) when per.zero and q.state = 'missing' then 0 end earned,
           not coalesce(q.excused, false) and q.score is not null and not q.released held, q.state in ('submitted', 'submitted_late', 'not_graded') and q.score is null waiting
      from per cross join _class_squares(array[p_class]) q join assignments a on a.id = q.assignment join grading_categories gc on gc.id = a.category left join grades g on g.assignment = q.assignment and g.student = q.student
     where q.visible and a.points > 0 and (coalesce(q.due, g.graded_at, a.publish_at, a.created_at) at time zone per.tz)::date between per.starts_on and per.ends_on)
  select i.student, i.assignment, i.title, i.cat, i.weight, i.points, i.at_, i.earned, i.held, i.waiting,
         i.earned is not null and row_number() over (partition by i.student, i.cat, i.earned is null order by i.earned / i.points, i.points desc, i.due_at nulls last, i.assignment) <= least(i.drop_lowest, count(*) over (partition by i.student, i.cat, i.earned is null) - 1)
    from i
$$;
-- One line for each student in the class today
create function _send_lines(p_class uuid, p_period uuid) returns table(student uuid, name text, number text, source_id text, average numeric, letter text, pieces int, held int, waiting int, was numeric, was_at timestamptz, state text, why text)
language sql stable security definer set search_path = public as $$
  with i as materialized (select * from _period_items(p_class, p_period)),
  cats as (select i.student, i.category, max(i.weight) w, sum(i.earned) e, sum(i.points) p from i where i.earned is not null and not i.dropped group by i.student, i.category),
  av as (select student, round(sum(w * e / p) / nullif(sum(w), 0) * 100, 1) average from cats group by student),
  n as (select student, count(*) filter (where earned is not null and not dropped)::int pieces, count(*) filter (where i.held)::int held, count(*) filter (where i.waiting)::int waiting from i group by student),
  past as materialized (select r.student, r.score, r.status, r.reason, coalesce(s.finished_at, s.asked_at) at_ from grade_send_rows r join grade_sends s on s.id = r.send where s.class = p_class and s.period = p_period and r.item = 'average' and r.status <> 'Waiting'),
  took as (select distinct on (student) * from past where status <> 'Refused' order by student, at_ desc),
  latest as (select distinct on (student) * from past order by student, at_ desc)
  select st.id, st.last_name || ', ' || st.first_name, st.local_id, ids.source_id, av.average, _letter(av.average), coalesce(n.pieces, 0), coalesce(n.held, 0), coalesce(n.waiting, 0), took.score, took.at_,
         case when av.average is null then case when took.score is null then 'No grade yet' else 'No grade now' end
              when latest.status = 'Refused' and latest.score = av.average then 'Not taken' when took.score is null then 'Not sent' when took.score <> av.average then 'Changed' when took.status = 'In the file' then 'In the file' else 'Sent' end,
         case when latest.status = 'Refused' then latest.reason end
    from class_enrollments e join students st on st.id = e.student left join av on av.student = st.id left join n on n.student = st.id left join took on took.student = st.id left join latest on latest.student = st.id
    left join lateral (select x.source_id from student_system_ids x where x.kind = 'student' and x.student = st.id order by x.last_seen desc, x.source_id limit 1) ids on true
   where e.class = p_class and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date)
$$;
create function _each_score() returns boolean language sql stable security definer set search_path = public as $$ select coalesce((_setting('lms_send_each_score') #>> '{}')::boolean, false) $$;
-- What someone looked at, so what goes is what they saw
create function _send_mark(p_class uuid, p_period uuid) returns text language sql stable security definer set search_path = public as $$
  select md5(coalesce((select string_agg(concat_ws('|', l.student, l.average, l.letter, l.source_id), ',' order by l.student) from _send_lines(p_class, p_period) l), '')
    || case when _each_score() then coalesce((select string_agg(concat_ws('|', i.student, i.assignment, i.earned), ',' order by i.student, i.assignment) from _period_items(p_class, p_period) i where i.earned is not null), '') else '' end)
$$;
-- The campus office that builds schedules looks over a send first, when the district asks for that
create function _sends_office(p_class uuid) returns boolean language sql stable security definer set search_path = public as $$ select _campus_learning(p_class, 'learning.schedule.manage') $$;
create function _grades_way() returns text language sql stable security definer set search_path = public as $$ select case when not _link_sample() and (_link()).config ->> 'grades' = 'link' then 'link' else 'file' end $$;

-- Student Records sees this in its list of what other parts may read, and can shut it there
create function _share_grades_out(p_args jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('row', r.id, 'student', s.id, 'number', s.local_id, 'source_id', ids.source_id, 'item', r.item, 'score', r.score, 'points', r.points, 'letter', r.letter, 'class', g.class,
           'here', exists (select 1 from class_enrollments e where e.class = g.class and e.student = s.id and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date))) order by g.class, s.local_id, r.item), '[]')
    from grade_sends g join grade_send_rows r on r.send = g.id join students s on s.id = r.student
    left join lateral (select x.source_id from student_system_ids x where x.kind = 'student' and x.student = s.id order by x.last_seen desc, x.source_id limit 1) ids on true
   where g.id in (select x::uuid from jsonb_array_elements_text(p_args -> 'sends') x) and r.status <> 'Refused'
$$;
insert into sis_shares (key, consumer, label, fields, classes, fn, default_on) values
  ('learning.grades_out', 'learning', 'Averages to the district''s own student system, while that link is on', '{student number,average}', '{directory,education}', '_share_grades_out', true) on conflict (key) do nothing;
select pg_temp.swap('_link_shut(text)', $x$  if p_need = 'link' and coalesce(c.config$x$, $x$  if p_need <> 'lists' and exists (select 1 from sis_share_settings where key = 'learning.grades_out' and not enabled) then r := r || 'Student Records has turned this off under Data protection.'::text; end if;
  if p_need = 'link' and coalesce(c.config$x$);

-- ===========================================================================
-- 5. Grades going back: sending
-- ===========================================================================
create function _send_one(p_class uuid, p_period uuid, p_mark text, p_all boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare w text := _grades_way(); k classes; pe record; sid uuid; n int; ask boolean := coalesce((_setting('lms_grades_approval') #>> '{}')::boolean, false); st text; each boolean := _each_score();
begin
  select * into k from classes where id = p_class; select * into pe from _class_periods(p_class) x where x.id = p_period;
  if pe.id is null then return jsonb_build_object('allowed', false, 'reason', 'That grading period isn''t one of this class''s.'); end if;
  if pe.starts_on > _access_today() then return jsonb_build_object('allowed', false, 'reason', pe.name || ' hasn''t started.'); end if;
  if w = 'link' and (k.source_id is null or pe.source_id is null) then
    return jsonb_build_object('allowed', false, 'reason', case when k.source_id is null then k.name || ' didn''t come from the student system, so there is nowhere there to put its grades.' else pe.name || ' isn''t a grading period the student system gave us.' end); end if;
  if p_mark is not null and p_mark <> _send_mark(p_class, p_period) then return jsonb_build_object('allowed', false, 'reason', 'A grade changed since you opened this. Look again, then send.'); end if;
  if exists (select 1 from grade_sends where class = p_class and period = p_period and status = 'Sending') then return jsonb_build_object('allowed', false, 'reason', k.name || ' is being sent right now.'); end if;
  st := case when ask then 'Waiting for the office' when w = 'link' then 'Ready' else 'File ready' end;
  if not exists (select 1 from _send_lines(p_class, p_period) l where l.average is not null and (w = 'file' or l.source_id is not null) and (w = 'file' or coalesce(p_all, false) or each or l.state in ('Not sent', 'Changed', 'Not taken'))) then
    return jsonb_build_object('allowed', false, 'nothing', true, 'reason', 'There is nothing new to send for ' || k.name || '.'); end if;
  -- A newer one takes the place of one that hasn't gone
  update grade_sends set status = 'Not sent', finished_at = now(), reason = 'A newer one took its place.' where class = p_class and period = p_period and status in ('Waiting for the office', 'Ready');
  insert into grade_sends (class, period, way, status, destination, sent_by) values (p_class, p_period, w, st, _link_name(), current_person_id()) returning id into sid;
  insert into grade_send_rows (send, student, item, score, letter) select sid, l.student, 'average', l.average, l.letter from _send_lines(p_class, p_period) l
   where l.average is not null and (w = 'file' or l.source_id is not null) and (w = 'file' or coalesce(p_all, false) or each or l.state in ('Not sent', 'Changed', 'Not taken'));
  get diagnostics n = row_count;
  if each then
    insert into grade_send_rows (send, student, item, score, points) select sid, i.student, i.assignment::text, i.earned, i.points from _period_items(p_class, p_period) i
     where i.earned is not null and exists (select 1 from grade_send_rows r where r.send = sid and r.student = i.student and r.item = 'average');
  end if;
  perform write_audit('learning.grades.send', 'Allowed', format('class %s, period %s, %s students, %s, %s', p_class, p_period, n, w, st));
  return jsonb_build_object('allowed', true, 'id', sid, 'students', n, 'status', st);
end $$;
-- One class, or every class this teacher has in that period
create function send_grades(p_period uuid, p_class uuid default null, p_mark text default null, p_all boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare shut text := _link_shut(_grades_way()); r jsonb; c uuid; n int := 0; students_ int := 0; why text; st text;
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if p_class is not null and not _teaches(p_class) then return refuse('learning.grades.send', 'Only the class''s teachers send its grades.', p_class::text); end if;
  if shut is not null then return jsonb_build_object('allowed', false, 'reason', shut); end if;
  for c in select id from classes where status = 'active' and case when p_class is not null then id = p_class else id in (select _classes_of(current_person_id())) and id in (select k.id from classes k, _class_periods(k.id) x where k.id in (select _classes_of(current_person_id())) and x.id = p_period) end loop
    r := _send_one(c, p_period, p_mark, p_all);
    if (r ->> 'allowed')::boolean then n := n + 1; students_ := students_ + (r ->> 'students')::int; st := r ->> 'status'; elsif not coalesce((r ->> 'nothing')::boolean, false) or p_class is not null then why := concat_ws(' ', why, r ->> 'reason'); end if;
  end loop;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', coalesce(why, 'There is nothing new to send.')); end if;
  if st = 'Ready' then perform _links_kick(); end if;
  return jsonb_build_object('allowed', true, 'said', concat_ws(' ', case st when 'Ready' then format('On its way: %s.', _n_words(students_, 'average', 'averages')) when 'File ready' then 'The file is ready below.' else 'Sent to the campus office to look over first.' end, why));
end $$;
create function decide_grade_send(p_send uuid, p_approve boolean, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare g grade_sends; shut text;
begin
  select * into g from grade_sends where id = p_send for update;
  if g.id is null or not _sends_office(g.class) then return refuse('learning.grades.approve', 'The campus office looks over grades before they go.', p_send::text); end if;
  if g.status <> 'Waiting for the office' then return jsonb_build_object('allowed', false, 'reason', 'That one isn''t waiting any more.'); end if;
  if g.sent_by = current_person_id() then return refuse('learning.grades.approve', 'Someone else looks over the grades you sent.', p_send::text); end if;
  if not coalesce(p_approve, false) and length(coalesce(trim(p_note), '')) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Tell the teacher what to fix.'); end if;
  if p_approve then shut := _link_shut(g.way); if shut is not null then return jsonb_build_object('allowed', false, 'reason', shut); end if; end if;
  update grade_sends set status = case when not p_approve then 'Turned down' when way = 'link' then 'Ready' else 'File ready' end, decided_by = current_person_id(), decided_at = now(), note = nullif(left(trim(p_note), 500), '') where id = p_send;
  perform write_audit('learning.grades.approve', 'Allowed', format('%s %s', p_send, case when p_approve then 'approved' else 'turned down' end));
  if p_approve and g.way = 'link' then perform _links_kick(); end if;
  if not p_approve then perform notify(g.sent_by, 'learning.grades_not_taken', jsonb_build_object('reason', 'The campus office sent back the grades for ' || (select name from classes where id = g.class) || '. Open it to see why.'), null); end if;
  return jsonb_build_object('allowed', true, 'said', case when p_approve then case when g.way = 'link' then 'Approved. They are on their way.' else 'Approved. The file is ready.' end else 'Sent back to the teacher.' end);
end $$;
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('learning.grades_not_taken', 'learning', 'Grades you sent need another look', false, '{inapp}', 'Grades need another look', '{reason}', '#/learning/class-lists-and-grades') on conflict (topic) do nothing;

-- Ids for what is sent. The same class, period, student and work always give the same id, so sending again replaces and never doubles.
create function _or_id(variadic p text[]) returns text language sql immutable set search_path = public as $$ select 'k12-' || md5(array_to_string(p, '|')) $$;
create function _log_grades_out(p_person uuid, p_rows jsonb, p_to text, p_how text) returns void language sql security definer set search_path = public as $$
  insert into sensitive_access_log (person, student, action, field, reason, detail)
  select distinct p_person, (r ->> 'student')::uuid, 'export', 'grades', 'Averages for the student system', jsonb_build_object('destination', p_to, 'how', p_how) from jsonb_array_elements(p_rows) r
$$;

-- For the server function alone: one send, with the ids and numbers the student system needs, and no name
create function grades_start(p_org uuid, p_send uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare g grade_sends; c lms_connections; k text; cl classes; pe academic_sessions; why text; rows_ jsonb; shared jsonb; school text; cat text;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into g from grade_sends where id = p_send and status = 'Ready' and way = 'link' for update skip locked;
  if g.id is null then return jsonb_build_object('allowed', false, 'reason', 'Not waiting.'); end if;
  c := _link(); why := _link_shut('link');
  select access_enc into k from connection_tokens where provider = 'student_system' order by updated_at desc limit 1;
  select * into cl from classes where id = g.class; select * into pe from academic_sessions where id = g.period;
  select i.source_id into school from student_system_ids i where i.kind = 'campus' and i.campus = cl.campus and not i.left_out order by i.last_seen desc limit 1;
  why := coalesce(why, case when k is null then 'The id and secret for the student system aren''t saved yet.' when cl.source_id is null or pe.source_id is null then 'The class or the period isn''t one the student system gave us.' end);
  if why is null then shared := student_share('learning.grades_out', jsonb_build_object('sends', jsonb_build_array(p_send))); if not (shared ->> 'allowed')::boolean then why := shared ->> 'reason'; end if; end if;
  if why is not null then
    update grade_sends set status = 'Not sent', finished_at = now(), reason = why where id = p_send;
    return jsonb_build_object('allowed', false, 'reason', why);
  end if;
  -- Someone who left the class, or whom the student system doesn't know, is not sent
  update grade_send_rows r set status = 'Refused', reason = case when not (x ->> 'here')::boolean then 'No longer in this class, so not sent.' else 'Not matched to anyone in the student system, so not sent.' end
    from jsonb_array_elements(shared -> 'rows') x where r.id = (x ->> 'row')::uuid and (not (x ->> 'here')::boolean or x ->> 'source_id' is null);
  select coalesce(jsonb_agg(x), '[]') into rows_ from jsonb_array_elements(shared -> 'rows') x where (x ->> 'here')::boolean and x ->> 'source_id' is not null;
  update grade_sends set status = 'Sending', started_at = now() where id = p_send;
  perform _log_grades_out(g.sent_by, rows_, g.destination, 'link');
  cat := nullif(c.config ->> 'category', '');
  return jsonb_build_object('allowed', true, 'version', c.config ->> 'version', 'base_url', c.config ->> 'base_url', 'token_url', c.config ->> 'token_url', 'keys', k,
    'category', coalesce(cat, _or_id('category', p_org::text)), 'make_category', cat is null, 'class', cl.source_id, 'school', school, 'period', pe.source_id, 'day', _access_today(),
    'items', (select jsonb_agg(jsonb_build_object('id', _or_id(cl.id::text, pe.id::text, i.item), 'title', case when i.item = 'average' then left('Average, ' || pe.name, 100) else (select left(title, 100) from assignments where id = i.item::uuid) end,
                'assigned', greatest(pe.starts_on, case when i.item <> 'average' then (select (coalesce(publish_at, created_at) at time zone _tz())::date from assignments where id = i.item::uuid) end),
                'due', case when i.item = 'average' then pe.ends_on else coalesce((select (due_at at time zone _tz())::date from assignments where id = i.item::uuid), pe.ends_on) end, 'max', i.points) order by i.item = 'average' desc, i.item)
              from (select r ->> 'item' item, max((r ->> 'points')::numeric) points from jsonb_array_elements(rows_) r group by 1) i),
    'results', (select coalesce(jsonb_agg(jsonb_build_object('row', r ->> 'row', 'id', _or_id(cl.id::text, pe.id::text, r ->> 'item', r ->> 'student'), 'item', _or_id(cl.id::text, pe.id::text, r ->> 'item'), 'student', r ->> 'source_id', 'score', (r ->> 'score')::numeric, 'letter', r ->> 'letter')), '[]') from jsonb_array_elements(rows_) r));
end $$;
create function grades_done(p_org uuid, p_send uuid, p_results jsonb default '[]', p_error text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare g grade_sends; ok_ int; bad int; left_ int; st text;
begin
  perform set_config('k12.org', p_org::text, true);
  select * into g from grade_sends where id = p_send for update;
  if g.id is null or g.status <> 'Sending' then return jsonb_build_object('allowed', false, 'reason', 'That send is over.'); end if;
  update grade_send_rows r set status = case when (x ->> 'ok')::boolean then 'Accepted' else 'Refused' end, reason = case when not (x ->> 'ok')::boolean then left(coalesce(x ->> 'reason', 'The student system did not take it.'), 300) end
    from jsonb_array_elements(coalesce(p_results, '[]')) x where r.id = (x ->> 'row')::uuid and r.send = p_send and r.status = 'Waiting';
  select count(*) filter (where status = 'Accepted'), count(*) filter (where status = 'Refused'), count(*) filter (where status = 'Waiting') into ok_, bad, left_ from grade_send_rows where send = p_send;
  update grade_send_rows set status = 'Refused', reason = 'It never got there. Send it again.' where send = p_send and status = 'Waiting';
  st := case when ok_ = 0 then 'Not sent' when bad + left_ > 0 then 'Sent in part' else 'Sent' end;
  update grade_sends set status = st, finished_at = now(), reason = left(coalesce(p_error, case when st <> 'Sent' then format('The student system took %s of %s.', ok_, ok_ + bad + left_) end), 400) where id = p_send;
  if st <> 'Sent' then perform notify(g.sent_by, 'learning.grades_not_taken', jsonb_build_object('reason', format('The student system took %s of %s for %s.', ok_, ok_ + bad + left_, (select name from classes where id = g.class))), null); end if;
  perform _publish('learning.grades.sent', jsonb_build_object('send', p_send, 'class', g.class, 'accepted', ok_, 'refused', bad + left_), null);
  return jsonb_build_object('allowed', true, 'status', st);
end $$;

-- The file. One send, or everything ready at a campus for a period. p_part: 'grades' is the plain one; the rest are OneRoster 1.1's own files.
create function _cell_text(p text) returns text language sql immutable set search_path = public as $$ select _csv(case when p ~ '^\s*[=+@-]' then '''' || p else p end) $$;
create function _csv_file(p_head text, p_lines text[]) returns text language sql immutable set search_path = public as $$ select array_to_string(array[p_head] || p_lines, chr(13) || chr(10)) || chr(13) || chr(10) $$;
create function grade_file(p_send uuid default null, p_campus uuid default null, p_period uuid default null, p_part text default 'grades') returns jsonb language plpgsql security definer set search_path = public as $$
declare ids uuid[]; me uuid := current_person_id(); rows_ jsonb; shared jsonb; out text; pn text; letters boolean := exists (select 1 from settings where key = 'lms_letter_scale' and _letters(value #>> '{}') is not null); why text; k text := _or_id('category', current_org()::text); nm text; d text := to_char(_access_today(), 'YYYY-MM-DD');
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if p_part is null or p_part not in ('grades', 'scores', 'results', 'lineItems', 'categories', 'manifest') then return jsonb_build_object('allowed', false, 'reason', 'There is no such file.'); end if;
  if p_send is not null then
    select array_agg(id) into ids from grade_sends g where g.id = p_send and g.way = 'file' and g.status in ('File ready', 'File made') and (g.sent_by = me and _teaches(g.class) or _sends_office(g.class));
  else
    -- The newest for each class, at a campus this person builds schedules for
    select array_agg(id) into ids from (select distinct on (g.class) g.id from grade_sends g join classes c on c.id = g.class where g.period = p_period and c.campus = p_campus and g.way = 'file' and g.status in ('File ready', 'File made') and _sends_office(g.class) order by g.class, g.asked_at desc) z;
  end if;
  if ids is null then return refuse('learning.grades.file', 'That file isn''t yours, or it isn''t ready.', coalesce(p_send, p_campus)::text); end if;
  why := _link_shut('file'); if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  shared := student_share('learning.grades_out', jsonb_build_object('sends', to_jsonb(ids))); if not (shared ->> 'allowed')::boolean then return shared; end if;
  select coalesce(jsonb_agg(x || jsonb_build_object('period', g.period, 'pname', s.name, 'pid', s.source_id, 'ends', s.ends_on, 'starts', s.starts_on, 'cname', c.name, 'cid', coalesce(c.source_id, co.code || '-' || c.section), 'csrc', c.source_id, 'campus', c.campus, 'title', a.title) order by c.name, x ->> 'number', x ->> 'item'), '[]')
    into rows_ from jsonb_array_elements(shared -> 'rows') x join grade_sends g on g.id = any (ids) and g.class = (x ->> 'class')::uuid join classes c on c.id = g.class join courses co on co.id = c.course join academic_sessions s on s.id = g.period
    left join assignments a on x ->> 'item' <> 'average' and a.id::text = x ->> 'item' where (x ->> 'here')::boolean;
  if p_part in ('results', 'lineItems') and exists (select 1 from jsonb_array_elements(rows_) r where r ->> 'csrc' is null or r ->> 'pid' is null or r ->> 'source_id' is null) then
    return jsonb_build_object('allowed', false, 'reason', 'The OneRoster files need the student system''s own id for each class, period and student, and some here have none. Load a class list from the student system first, or use the plain file.'); end if;
  case p_part
    when 'grades' then out := _csv_file('Student number,Class,Class id,Grading period,Average' || case when letters then ',Letter' else '' end,
      (select array_agg(concat_ws(',', _cell_text(r ->> 'number'), _cell_text(r ->> 'cname'), _cell_text(r ->> 'cid'), _cell_text(r ->> 'pname'), trim_scale((r ->> 'score')::numeric)) || case when letters then ',' || coalesce(r ->> 'letter', '') else '' end order by o) from jsonb_array_elements(rows_) with ordinality z(r, o) where r ->> 'item' = 'average'));
    when 'scores' then out := _csv_file('Student number,Class,Class id,Grading period,Work,Score,Points',
      (select array_agg(concat_ws(',', _cell_text(r ->> 'number'), _cell_text(r ->> 'cname'), _cell_text(r ->> 'cid'), _cell_text(r ->> 'pname'), _cell_text(r ->> 'title'), trim_scale((r ->> 'score')::numeric), trim_scale((r ->> 'points')::numeric)) order by o) from jsonb_array_elements(rows_) with ordinality z(r, o) where r ->> 'item' <> 'average'));
    when 'results' then out := _csv_file('sourcedId,status,dateLastModified,lineItemSourcedId,studentSourcedId,scoreStatus,score,scoreDate,comment',
      (select array_agg(concat_ws(',', _or_id(r ->> 'class', r ->> 'period', r ->> 'item', r ->> 'student'), '', '', _or_id(r ->> 'class', r ->> 'period', r ->> 'item'), _csv(r ->> 'source_id'), 'fully graded', trim_scale((r ->> 'score')::numeric), d, '') order by o) from jsonb_array_elements(rows_) with ordinality z(r, o)));
    when 'lineItems' then out := _csv_file('sourcedId,status,dateLastModified,title,description,assignDate,dueDate,classSourcedId,categorySourcedId,gradingPeriodSourcedId,resultValueMin,resultValueMax',
      (select array_agg(l order by l) from (select distinct concat_ws(',', _or_id(r ->> 'class', r ->> 'period', r ->> 'item'), '', '', _cell_text(left(coalesce(r ->> 'title', 'Average, ' || (r ->> 'pname')), 100)), '', r ->> 'starts', r ->> 'ends', _csv(r ->> 'csrc'), coalesce(nullif((_link()).config ->> 'category', ''), k), _csv(r ->> 'pid'), '0', trim_scale((r ->> 'points')::numeric)) l from jsonb_array_elements(rows_) r) z));
    when 'categories' then out := _csv_file('sourcedId,status,dateLastModified,title', array[concat_ws(',', coalesce(nullif((_link()).config ->> 'category', ''), k), '', '', 'K12 Stack averages')]);
    when 'manifest' then out := _csv_file('propertyName,value', array['manifest.version,1.0', 'oneroster.version,1.1'] || (select array_agg('file.' || f || ',' || case when f in ('categories', 'lineItems', 'results') then 'bulk' else 'absent' end order by o)
      from unnest(array['academicSessions', 'categories', 'classes', 'classResources', 'courses', 'courseResources', 'demographics', 'enrollments', 'lineItems', 'orgs', 'resources', 'results', 'users']) with ordinality u(f, o)) || array['source.systemName,K12 Stack', 'source.systemCode,k12stack']);
  end case;
  select string_agg(distinct s.name, ', ') into pn from grade_sends g join academic_sessions s on s.id = g.period where g.id = any (ids);
  nm := case when p_part in ('grades', 'scores') then regexp_replace(lower(concat_ws('-', p_part, case when p_send is not null then (select name from classes c join grade_sends g on g.class = c.id where g.id = p_send) end, pn, d)), '[^a-z0-9]+', '-', 'g') else p_part end || '.csv';
  if p_part in ('grades', 'scores', 'results') then
    perform _log_grades_out(me, rows_, (select destination from grade_sends where id = ids[1]), 'file');
    update grade_send_rows set status = 'In the file' where send = any (ids) and status = 'Waiting' and student in (select (r ->> 'student')::uuid from jsonb_array_elements(rows_) r);
    update grade_sends set status = 'File made', finished_at = coalesce(finished_at, now()) where id = any (ids);
  end if;
  perform write_audit('learning.grades.file', 'Allowed', format('%s, %s sends', p_part, cardinality(ids)));
  return jsonb_build_object('allowed', true, 'name', nm, 'text', out);
end $$;

-- ===========================================================================
-- 6. One sign-in for students
-- ===========================================================================
-- A student could already sign in with Google, Microsoft or an emailed code when their school email matches (0550), and Clever and ClassLink buttons were
-- written (0150). Missing: the phone never showed those two, a district could not name its own sign-in service, and staff rules (0143) don't
-- reach students. Off, nothing changes. On, students use only the ways listed. The youngest age for a student's own sign-in (0550) always applies.
create table student_sign_in (
  id           uuid primary key default gen_random_uuid(),
  on_          boolean not null default false,
  ways         text[] not null default '{}' check (ways <@ array['google', 'azure', 'clever', 'classlink', 'own', 'email']),
  own_name     text,
  own_provider text check (own_provider ~ '^custom:[a-z0-9][a-z0-9-]{1,39}$' and own_provider not in ('custom:clever', 'custom:classlink')),
  saved_by     uuid references people(id),
  saved_at     timestamptz not null default now(),
  check (not on_ or cardinality(ways) > 0),
  check (not ('own' = any (ways)) or (own_name is not null and own_provider is not null))
);
select _org_table('student_sign_in');
create unique index student_sign_in_one on student_sign_in (org_id);
revoke all on student_sign_in from public, anon, authenticated;

create function _student_way_name(p text) returns text language sql stable security definer set search_path = public as $$
  select case p when 'own' then (select own_name from student_sign_in) when 'email' then 'a code sent to your school email' else _provider_name(p) end
$$;
-- Why this sign-in isn't one of the district's ways for students, or null. The account says every service it is joined to; amr says how this session began.
create function _student_way_refusal() returns text language plpgsql stable security definer set search_path = public as $$
declare w student_sign_in; have text[]; a jsonb := auth.jwt() -> 'amr';
begin
  select * into w from student_sign_in where on_; if w.id is null then return null; end if;
  if jsonb_typeof(a) = 'array' and exists (select 1 from jsonb_array_elements(a) m where m ->> 'method' in ('otp', 'magiclink', 'email/signup')) and not exists (select 1 from jsonb_array_elements(a) m where m ->> 'method' = 'oauth') then have := array['email'];
  else have := array(select regexp_replace(x, '^custom:', '') from jsonb_array_elements_text(case when jsonb_typeof(auth.jwt() #> '{app_metadata,providers}') = 'array' then auth.jwt() #> '{app_metadata,providers}' else jsonb_build_array(coalesce(auth.jwt() #>> '{app_metadata,provider}', '')) end) x);
    -- A code by email is only a way in when this session began with one
    if jsonb_typeof(a) = 'array' and exists (select 1 from jsonb_array_elements(a) m where m ->> 'method' = 'oauth') then have := array_remove(have, 'email'); end if;
  end if;
  if exists (select 1 from unnest(w.ways) y where case when y = 'own' then regexp_replace(w.own_provider, '^custom:', '') else y end = any (have)) then return null; end if;
  return 'Your district''s students sign in with ' || (select string_agg(_student_way_name(y), ' or ' order by o) from unnest(w.ways) with ordinality z(y, o)) || '. Sign out, then use that.';
end $$;
select pg_temp.swap('current_student_id()', $x$(select id from students where auth_user_id = auth.uid())$x$, $x$(select id from students where auth_user_id = auth.uid() and _student_way_refusal() is null)$x$);
select pg_temp.swap('link_student_account(text)', $x$  select * into s from students where lower(email) = em$x$, $x$  if _student_way_refusal() is not null then return jsonb_build_object('allowed', true, 'linked', false, 'reason', _student_way_refusal()); end if;
  select * into s from students where lower(email) = em$x$);
select pg_temp.swap('student_home()', $x$    'reason', 'This sign-in isn''t linked to a student account. Use your school email, or ask your campus office.')$x$,
  $x$    'reason', coalesce(_student_way_refusal(), 'This sign-in isn''t linked to a student account. Use your school email, or ask your campus office.'))$x$);
select pg_temp.swap('student_app()', $x$'reason', 'This sign-in isn''t linked to a student account. Use your school email, or ask your campus office.')$x$,
  $x$'reason', coalesce(_student_way_refusal(), 'This sign-in isn''t linked to a student account. Use your school email, or ask your campus office.'))$x$);

-- The buttons a student is shown, before anyone signs in: a district's name for its own service and nothing else about it
create function public_sign_in_ways(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare o record; w student_sign_in;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such district.'); end if;
  perform set_config('k12.org', o.id::text, true);
  select * into w from student_sign_in where on_;
  return jsonb_build_object('allowed', true, 'on', w.id is not null, 'ways', coalesce((select jsonb_agg(jsonb_build_object('id', y, 'label', case y when 'email' then 'Email' else _student_way_name(y) end,
      'provider', case y when 'own' then w.own_provider when 'clever' then 'custom:clever' when 'classlink' then 'custom:classlink' else y end) order by n) from unnest(w.ways) with ordinality z(y, n)), '[]'));
end $$;
create function save_student_sign_in(p_on boolean, p_google boolean default false, p_microsoft boolean default false, p_clever boolean default false, p_classlink boolean default false, p_email boolean default true, p_own_name text default null, p_own_provider text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; w text[]; pr text := nullif(lower(trim(p_own_provider)), ''); nm text := nullif(trim(p_own_name), '');
begin
  a := authorize('system.sign_in.configure'); if not (a ->> 'allowed')::boolean then return a; end if;
  if _link_sample() and coalesce(p_on, false) then return jsonb_build_object('allowed', false, 'reason', 'Not connected in this demo.'); end if;
  if pr is not null and pr !~ '^custom:' then pr := 'custom:' || pr; end if;
  if (nm is null) <> (pr is null) then return jsonb_build_object('allowed', false, 'reason', 'The district''s own sign-in service needs both a name for the button and its short name.'); end if;
  if pr is not null and (pr !~ '^custom:[a-z0-9][a-z0-9-]{1,39}$' or pr in ('custom:clever', 'custom:classlink') or length(nm) > 40) then return jsonb_build_object('allowed', false, 'reason', 'The short name has small letters, numbers and dashes, like our-schools. The button''s name has up to 40 letters.'); end if;
  w := array_remove(array[case when pr is not null then 'own' end, case when p_google then 'google' end, case when p_microsoft then 'azure' end, case when p_clever then 'clever' end, case when p_classlink then 'classlink' end, case when p_email then 'email' end], null);
  if coalesce(p_on, false) and cardinality(w) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Choose at least one way for students to sign in.'); end if;
  insert into student_sign_in (on_, ways, own_name, own_provider, saved_by) values (coalesce(p_on, false), w, nm, pr, current_person_id())
  on conflict (org_id) do update set on_ = excluded.on_, ways = excluded.ways, own_name = excluded.own_name, own_provider = excluded.own_provider, saved_by = excluded.saved_by, saved_at = now();
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 7. The screens, for the website and the phone
-- ===========================================================================
-- In the demo there is no student system, so the list is made from the demo's own classes with a few made-up changes in it
create function try_sample_class_lists() returns jsonb language plpgsql security definer set search_path = public as $$
declare p uuid; k record; lone record;
begin
  if not _link_sample() then return jsonb_build_object('allowed', false, 'reason', 'Made-up lists are only for the demo.'); end if;
  if not _rosters_office() then return refuse('learning.lists.ask', 'Curriculum and Instruction staff who also build schedules load class lists.', null); end if;
  insert into roster_pulls (how, asked_by, status, started_at) values ('sample', current_person_id(), 'Reading', now()) returning id into p;
  perform _roster_take(p, 'org', (select jsonb_agg(jsonb_build_object('sourcedId', 'org-' || l.key, 'type', 'school', 'identifier', l.key, 'name', l.name)) from records l where l.id in (select campus from classes where status = 'active')));
  perform _roster_take(p, 'session', (select jsonb_agg(jsonb_build_object('sourcedId', coalesce(s.source_id, 'term-' || s.id), 'title', s.name, 'type', case s.kind when 'school_year' then 'schoolYear' when 'grading_period' then 'gradingPeriod' else s.kind end, 'startDate', s.starts_on, 'endDate', s.ends_on,
      'parentSourcedId', (select coalesce(x.source_id, 'term-' || x.id) from academic_sessions x where x.id = s.parent))) from academic_sessions s));
  perform _roster_take(p, 'course', (select jsonb_agg(jsonb_build_object('sourcedId', 'course-' || co.code, 'title', co.title, 'courseCode', co.code)) from courses co where co.id in (select course from classes where status = 'active')));
  perform _roster_take(p, 'class', (select jsonb_agg(jsonb_build_object('sourcedId', coalesce(c.source_id, 'class-' || co.code || '-' || l.key || '-' || c.section), 'title', c.name, 'classCode', c.section, 'periods', c.period, 'courseSourcedId', 'course-' || co.code, 'schoolSourcedId', 'org-' || l.key, 'termSourcedIds', coalesce(s.source_id, 'term-' || s.id)))
      from classes c join courses co on co.id = c.course join records l on l.id = c.campus join academic_sessions s on s.id = c.session where c.status = 'active'));
  perform _roster_take(p, 'user', (select jsonb_agg(jsonb_build_object('sourcedId', 'stu-' || st.local_id, 'role', 'student', 'identifier', st.local_id, 'givenName', st.first_name, 'familyName', st.last_name)) from students st where st.id in (select student from class_enrollments where ends_on is null or ends_on >= current_date)));
  perform _roster_take(p, 'user', (select jsonb_agg(jsonb_build_object('sourcedId', 'staff-' || pe.id, 'role', 'teacher', 'email', pe.email, 'givenName', pe.full_name)) from people pe where pe.active and pe.email is not null and pe.id in (select person from class_staff where role = 'teacher' and (ends_on is null or ends_on >= current_date))));
  perform _roster_take(p, 'enrollment', (select jsonb_agg(jsonb_build_object('sourcedId', 'enr-' || e.id, 'role', 'student', 'classSourcedId', coalesce(c.source_id, 'class-' || co.code || '-' || l.key || '-' || c.section), 'userSourcedId', 'stu-' || st.local_id, 'beginDate', e.starts_on))
      from class_enrollments e join classes c on c.id = e.class and c.status = 'active' join courses co on co.id = c.course join records l on l.id = c.campus join students st on st.id = e.student where e.ends_on is null or e.ends_on >= current_date));
  perform _roster_take(p, 'enrollment', (select jsonb_agg(jsonb_build_object('sourcedId', 'enr-t-' || e.id, 'role', 'teacher', 'classSourcedId', coalesce(c.source_id, 'class-' || co.code || '-' || l.key || '-' || c.section), 'userSourcedId', 'staff-' || e.person))
      from class_staff e join people pe on pe.id = e.person and pe.active and pe.email is not null join classes c on c.id = e.class and c.status = 'active' join courses co on co.id = c.course join records l on l.id = c.campus where e.role = 'teacher' and (e.ends_on is null or e.ends_on >= current_date)));
  -- A new class, one student who left a class, one the district doesn't know, and one whose name is spelled another way
  select r.source_id, r.data into k from roster_rows r where r.pull = p and r.kind = 'class' order by r.source_id limit 1;
  perform _roster_take(p, 'class', jsonb_build_array(k.data || jsonb_build_object('sourcedId', 'class-new-made-up', 'title', 'Reading club (made up)', 'classCode', '99')));
  select e.source_id, e.data into lone from roster_rows e where e.pull = p and e.kind = 'enrollment' and e.data ->> 'role' = 'student' order by e.source_id limit 1;
  delete from roster_rows where pull = p and kind = 'enrollment' and source_id = lone.source_id;
  perform _roster_take(p, 'enrollment', jsonb_build_array(jsonb_build_object('sourcedId', 'enr-new-1', 'role', 'student', 'classSourcedId', 'class-new-made-up', 'userSourcedId', lone.data ->> 'userSourcedId'), jsonb_build_object('sourcedId', 'enr-new-2', 'role', 'student', 'classSourcedId', 'class-new-made-up', 'userSourcedId', 'stu-made-up')));
  perform _roster_take(p, 'user', '[{"sourcedId":"stu-made-up","role":"student","identifier":"MADE-UP-1","givenName":"Sample","familyName":"Newcomer (made up)","grades":"03"}]');
  update roster_rows set data = data || jsonb_build_object('familyName', (data ->> 'familyName') || ' (made up)') where pull = p and kind = 'user' and source_id = (select min(u.source_id) from roster_rows u where u.pull = p and u.kind = 'user' and u.data ->> 'role' = 'student' and u.source_id <> 'stu-made-up' and u.source_id <> lone.data ->> 'userSourcedId');
  perform _roster_decide(p);
  return jsonb_build_object('allowed', true, 'said', 'A made-up list is ready to look at.');
end $$;

create function _change_words(c roster_changes) returns text language sql immutable set search_path = public as $$
  select case c.what when 'class_added' then 'New class' when 'class_changed' then case when c.detail ->> 'was' is not null then 'Was called ' || (c.detail ->> 'was') else 'Its period changed' end when 'class_gone' then 'The student system no longer lists it. Everyone''s place ends. The class and its work stay.'
    when 'place_added' then case when c.moved then 'Moves into ' else 'Joins ' end || c.class_name when 'place_back' then 'Back in ' || c.class_name when 'place_ended' then case when c.moved then 'Moves out of ' else 'Leaves ' end || c.class_name || '. Their work and grades stay.'
    when 'teacher_added' then 'Teaches ' || c.class_name when 'teacher_ended' then 'No longer teaches ' || c.class_name
    when 'name_differs' then 'The student system says ' || c.said || '. The number is the same, so they are matched. Nothing here is renamed.'
    when 'unmatched' then case c.detail ->> 'who' when 'campus' then 'No campus here has this name or number. Its classes are left out.' when 'staff' then concat_ws(' ', 'No one on staff here has', coalesce(c.detail ->> 'email', 'this email') || '.', 'They are left out until Human Resource adds them, or you say who it is.')
      else concat_ws(' ', 'No student here has number', coalesce(c.detail ->> 'number', 'at all') || '.', 'Add them on Import and the next list matches them, or say who it is.') end
    when 'held' then coalesce(case c.detail ->> 'why' when 'new_number' then 'The student system has a new number or email for them that isn''t here. They keep their classes. Say who it is, or correct their record.' when 'other_name' then 'The number is a student here with another name. Nothing changes for them until you say.' when 'not_enrolled' then 'This student is not enrolled here now. Nothing changes for them until you say, or they are enrolled.' end, c.said)
    when 'skipped' then case when c.detail ->> 'why' = 'put_away' then 'Left out: this class was put away here.' else 'Left out: its campus, course or term isn''t in the list.' end end
$$;
create function _pull_section(p_pull uuid, p_what text[], p_moved boolean, p_title text, p_waits boolean) returns jsonb language sql stable security definer set search_path = public as $$
  with c as (select c, row_number() over (order by c.class_name nulls last, coalesce(st.last_name, pe.full_name, c.said), c.id) o, count(*) over () n,
      case when c.what in ('class_added', 'class_changed', 'class_gone', 'skipped') or (c.what = 'held' and c.source_id is null) then c.class_name when c.what = 'name_differs' or c.student is not null then st.last_name || ', ' || st.first_name when pe.id is not null then pe.full_name else coalesce(nullif(c.said, ''), c.source_id) end title
      from roster_changes c left join students st on st.id = c.student left join people pe on pe.id = c.person where c.pull = p_pull and c.what = any (p_what) and (p_moved is null or c.moved = p_moved))
  select case when exists (select 1 from c) then _gc_sec(format('%s (%s)', p_title, (select max(n) from c)), (select jsonb_agg(_gc_row(jsonb_build_object('id', (c.c).id, 'title', c.title, 'detail', _change_words(c.c),
      'actions', case when p_waits and (c.c).source_id is not null and (c.c).what in ('unmatched', 'held') then jsonb_build_array(
        case (c.c).detail ->> 'who' when 'campus' then _gc_a('match', 'Say which', 'match_in_student_system', jsonb_build_object('p_pull', p_pull, 'p_source_id', (c.c).source_id, 'p_who', 'campus'),
               jsonb_build_array(_gc_f('p_campus', 'Campus', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', u.location, 'label', u.name) order by u.name) from org_units u where u.kind = 'campus' and u.location is not null)))), '{"submit":"Save","done":"{said}"}')
             when 'staff' then _gc_a('match', 'Say who', 'match_in_student_system', jsonb_build_object('p_pull', p_pull, 'p_source_id', (c.c).source_id, 'p_who', 'staff'), jsonb_build_array(_gc_f('p_email', 'Their work email here', 'email', true)), '{"submit":"Save","done":"{said}"}')
             else _gc_a('match', 'Say who', 'match_in_student_system', jsonb_build_object('p_pull', p_pull, 'p_source_id', (c.c).source_id, 'p_who', 'student'), jsonb_build_array(_gc_f('p_number', 'Their student number here', 'text', true)), '{"submit":"Save","done":"{said}"}') end,
        _gc_a('leave', 'Leave out', 'match_in_student_system', jsonb_build_object('p_pull', p_pull, 'p_source_id', (c.c).source_id, 'p_who', coalesce((c.c).detail ->> 'who', 'student'), 'p_leave_out', true), '[]', '{"done":"{said}","confirm":"Leave this one out of every list from now on? You can say who it is later."}')) end)) order by o)
     from c where o <= 200), null, jsonb_strip_nulls(jsonb_build_object('footer', case when (select max(n) from c) > 200 then 'The first 200 are shown.' end))) end
$$;
create function _pull_page(p_pull uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare p roster_pulls; waits boolean; c jsonb;
begin
  select * into p from roster_pulls where id = p_pull; if p.id is null then return null; end if;
  waits := p.status in ('Waiting', 'Stopped'); c := p.counts;
  return jsonb_build_object('title', case when p.how = 'sample' then 'A made-up class list' else 'Class list from ' || _link_name() end, 'private', true, 'back', jsonb_build_object('label', 'Class lists and grades', 'screen', 'Class lists and grades'),
    'intro', format('Read %s.', to_char(p.asked_at at time zone _tz(), 'FMMonth FMDD, FMHH12:MI AM')), 'note', p.reason,
    'tiles', jsonb_build_array(_gc_tile('Join a class', (coalesce((c ->> 'place_added')::int, 0) + coalesce((c ->> 'place_back')::int, 0))::text), _gc_tile('Move section', coalesce(c ->> 'moved', '0')), _gc_tile('Leave a class', coalesce(c ->> 'really_ended', '0'), case when (c ->> 'over')::boolean then 'bad' end, coalesce(c ->> 'end_share', '0') || '% of places. The district stops at ' || coalesce(c ->> 'limit', '10') || '%.'),
      _gc_tile('Need a person', (coalesce((c ->> 'unmatched')::int, 0) + coalesce((c ->> 'held')::int, 0))::text, case when coalesce((c ->> 'unmatched')::int, 0) + coalesce((c ->> 'held')::int, 0) > 0 then 'warn' end)),
    'actions', case when waits then jsonb_build_array(
        _gc_a('accept', 'Accept this list', 'decide_class_lists', jsonb_build_object('p_pull', p.id, 'p_accept', true, 'p_mark', p.mark), '[]', jsonb_build_object('style', 'primary', 'done', '{said}', 'confirm', format('Make these changes? %s will leave a class. No student, class, work or grade is deleted.', _n_words(coalesce((c ->> 'really_ended')::int, 0), 'student', 'students')))),
        _gc_a('aside', 'Put it aside', 'decide_class_lists', jsonb_build_object('p_pull', p.id, 'p_accept', false), '[]', '{"done":"{said}"}')) else '[]'::jsonb end,
    'sections', coalesce((select jsonb_agg(x order by o) from (values (1, _pull_section(p.id, '{unmatched,held}', null, 'Need a person', waits or p.status = 'Loaded')), (2, _pull_section(p.id, '{place_ended}', false, 'Leave a class', waits)), (3, _pull_section(p.id, '{class_gone}', null, 'Classes no longer listed', waits)), (4, _pull_section(p.id, '{place_ended,place_added,place_back}', true, 'Move to another section', waits)),
        (5, _pull_section(p.id, '{place_added,place_back}', false, 'Join a class', waits)), (6, _pull_section(p.id, '{class_added,class_changed}', null, 'Classes added or changed', waits)), (7, _pull_section(p.id, '{teacher_added,teacher_ended}', null, 'Teachers', waits)), (8, _pull_section(p.id, '{name_differs}', null, 'Names that don''t match', waits)), (9, _pull_section(p.id, '{skipped}', null, 'Left out', waits))) v(o, x) where x is not null),
      jsonb_build_array(_gc_sec('Changes', '[]', 'Nothing in this list is different from what is here.'))));
end $$;

-- One class and period: what would go, and what went
create function _send_page(p_class uuid, p_period uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare k classes; pe record; mine boolean := _teaches(p_class); office boolean := _sends_office(p_class) or coalesce(current_level() = 5, false); way text := _grades_way(); shut text := _link_shut(_grades_way()); g grade_sends; rows_ jsonb; new_ int; changed int; held_ int; wait_ int; got int; acts jsonb := '[]'; secs jsonb; to_ text := _link_name(); mk text; oneroster boolean;
begin
  select * into k from classes where id = p_class and status = 'active'; if k.id is null or not (mine or office) then return null; end if;
  select * into pe from _class_periods(p_class) x where x.id = p_period; if pe.id is null then return null; end if;
  if not mine then perform write_audit('learning.grades.view', 'Allowed', format('class %s, period %s, before sending', p_class, p_period)); end if;
  select * into g from grade_sends where class = p_class and period = p_period order by asked_at desc limit 1;
  select jsonb_agg(_gc_row(jsonb_build_object('id', l.student, 'title', l.name, 'value', coalesce(concat_ws(' ', trim_scale(l.average), l.letter), 'None'), 'status', l.state, 'tone', case l.state when 'Sent' then 'ok' when 'In the file' then 'ok' when 'Changed' then 'warn' when 'Not taken' then 'bad' when 'No grade now' then 'warn' end,
      'detail', concat_ws(' ', case when l.pieces > 0 then 'From ' || _n_words(l.pieces, 'piece', 'pieces') || ' of work.' else 'No graded work that counts in this period.' end, case when l.held > 0 then l.held || ' not released yet, so left out.' end, case when l.waiting > 0 then l.waiting || ' waiting to be graded, so left out.' end,
        case when l.state = 'Changed' then 'It was ' || trim_scale(l.was) || ' when sent.' when l.state = 'No grade now' then 'It was ' || trim_scale(l.was) || ' when sent. Fix it in ' || to_ || '.' end, l.why, case when way = 'link' and l.source_id is null then 'Not matched to anyone in ' || to_ || ', so this one can''t go.' end))) order by l.name),
      count(*) filter (where l.state in ('Not sent', 'Not taken') and (way = 'file' or l.source_id is not null)), count(*) filter (where l.state = 'Changed' and (way = 'file' or l.source_id is not null)), coalesce(sum(l.held), 0), coalesce(sum(l.waiting), 0), count(*) filter (where l.state in ('Sent', 'In the file'))
    into rows_, new_, changed, held_, wait_, got from _send_lines(p_class, p_period) l;
  if mine then
    mk := _send_mark(p_class, p_period);
    acts := acts || jsonb_build_array(_gc_a('send', case when way = 'link' then 'Send grades' else 'Make the file' end, 'send_grades', jsonb_build_object('p_class', p_class, 'p_period', p_period, 'p_mark', mk), '[]', jsonb_strip_nulls(jsonb_build_object('style', 'primary', 'done', '{said}',
      'disabled', coalesce(shut, case when g.status = 'Sending' then 'On its way now.' when way = 'link' and new_ + changed = 0 then 'Nothing new to send.' when way = 'file' and new_ + changed + got = 0 then 'No averages yet.' end),
      'confirm', case when way = 'link' then format('Send %s to %s? Each goes with the student''s number and no name.%s', _n_words(new_ + changed, 'average', 'averages'), to_, case when held_ + wait_ > 0 then ' Work not graded or not released is left out.' else '' end) end))));
    if way = 'link' and shut is null and got > 0 then acts := acts || jsonb_build_array(_gc_a('again', 'Send all again', 'send_grades', jsonb_build_object('p_class', p_class, 'p_period', p_period, 'p_mark', mk, 'p_all', true), '[]', jsonb_build_object('done', '{said}', 'confirm', format('Send every average again, also the ones %s already took?', to_)))); end if;
  end if;
  if office and g.status = 'Waiting for the office' and g.sent_by <> current_person_id() then acts := acts || _decide_acts(g.id); end if;
  secs := jsonb_build_array(_gc_sec(case when way = 'link' then 'What would be sent' else 'What goes in the file' end, rows_, 'No one is in this class today.', jsonb_build_object('footer', concat_ws(' ', 'The average families see for the work due in this period, by the same rules: late points, lowest scores left out and letters.', case when coalesce((_setting('lms_missing_as_zero') #>> '{}')::boolean, false) then 'Your district counts missing work as 0. Work turned in and not graded never counts.' else 'Work with no score never counts as a zero.' end,
     case when _each_score() then 'Your district also sends each score that counts, with the title and points.' end, case when way = 'link' then 'Sent with the student system''s own id for each student, never a name or an email.' else 'The file has student numbers and no names.' end))));
  if g.id is not null and g.way = 'file' and g.status in ('File ready', 'File made') then
    oneroster := k.source_id is not null and pe.source_id is not null;
    secs := jsonb_build_array(_file_section(jsonb_build_object('p_send', g.id), format('Made %s', to_char(g.asked_at at time zone _tz(), 'FMMon FMDD, FMHH12:MI AM')), oneroster)) || secs; end if;
  return jsonb_build_object('title', k.name || ', ' || pe.name, 'private', true, 'back', jsonb_build_object('label', 'Class lists and grades', 'screen', 'Class lists and grades'),
    'intro', format('%s to %s.', to_char(pe.starts_on, 'FMMonth FMDD'), to_char(pe.ends_on, 'FMMonth FMDD')), 'note', concat_ws(' ', case when not mine then 'You are reading this for the office. It is logged.' end, case when _link_sample() and way = 'file' then 'Not connected in this demo. The file still works, on made-up grades.' end, shut),
    'pick', jsonb_build_object('label', 'Grading period', 'ref', p_class || ':' || p_period, 'options', (select jsonb_agg(jsonb_build_object('value', p_class || ':' || x.id, 'label', x.name) order by x.starts_on) from _class_periods(p_class) x where x.starts_on <= _access_today() or x.id = p_period)),
    'actions', acts, 'tiles', jsonb_build_array(_gc_tile('Not sent', new_::text), _gc_tile('Changed since', changed::text, case when changed > 0 then 'warn' end), _gc_tile(case when way = 'link' then 'Sent' else 'In the file' end, got::text, case when got > 0 then 'ok' end)),
    'sections', secs || jsonb_build_array(_gc_sec('Earlier', (select jsonb_agg(_send_row(s) order by s.asked_at desc) from (select * from grade_sends where class = p_class and period = p_period order by asked_at desc limit 10) s), 'Nothing has been sent for this period.')));
end $$;
create function _decide_acts(p_send uuid) returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_array(_gc_a('approve', 'Approve', 'decide_grade_send', jsonb_build_object('p_send', p_send, 'p_approve', true), '[]', '{"style":"primary","done":"{said}","confirm":"Approve these grades to go to the student system?"}'),
    _gc_a('back', 'Send back', 'decide_grade_send', jsonb_build_object('p_send', p_send, 'p_approve', false), jsonb_build_array(_gc_f('p_note', 'What should the teacher fix?', 'long', true)), '{"submit":"Send back","done":"{said}"}'))
$$;
create function _send_row(s grade_sends) returns jsonb language sql stable security definer set search_path = public as $$
  select _gc_row(jsonb_build_object('id', s.id, 'title', to_char(s.asked_at at time zone _tz(), 'FMMon FMDD, FMHH12:MI AM'), 'status', s.status, 'tone', case when s.status in ('Sent', 'File ready', 'File made') then 'ok' when s.status in ('Sent in part', 'Not sent', 'Turned down') then 'bad' else 'warn' end,
    'detail', concat_ws(' ', (select case when s.way = 'file' then _n_words(count(*), 'average', 'averages') || ' for a file.' when s.status in ('Sent', 'Sent in part', 'Not sent') then format('%s of %s taken by %s.', count(*) filter (where status = 'Accepted'), count(*), s.destination) else _n_words(count(*), 'average', 'averages') || ' for ' || s.destination || '.' end from grade_send_rows where send = s.id and item = 'average'),
      'From ' || (select full_name from people where id = s.sent_by) || '.', case when s.decided_by is not null then case when s.status = 'Turned down' then 'Sent back by ' else 'Approved by ' end || (select full_name from people where id = s.decided_by) || '.' end, s.note, s.reason)))
$$;
create function _file_section(p_args jsonb, p_detail text, p_oneroster boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select _gc_sec('The file for the student system', (select jsonb_agg(_gc_row(jsonb_build_object('id', x.part, 'title', x.title, 'detail', x.detail, 'actions', jsonb_build_array(_gc_a('get-' || x.part, 'Get the file', 'grade_file', p_args || jsonb_build_object('p_part', x.part), '[]', '{"kind":"savefile","done":"The file is ready."}')))) order by o)
      from (values (1, 'grades', 'The averages', 'Student number, class, grading period and average. Most student systems can load this.', true), (2, 'scores', 'Each score', 'Every score that counts, with its title and points.', _each_score()),
        (3, 'results', 'OneRoster results.csv', 'The averages, in OneRoster''s own form. It goes with the three files below.', p_oneroster), (4, 'lineItems', 'OneRoster lineItems.csv', 'What each average is for.', p_oneroster), (5, 'categories', 'OneRoster categories.csv', 'One category for them.', p_oneroster), (6, 'manifest', 'OneRoster manifest.csv', 'Says which files are in the set.', p_oneroster)) x(o, part, title, detail, on_) where x.on_), 'No file yet.',
    jsonb_build_object('footer', p_detail || '. It holds student numbers and grades. Load it, then delete it. Each time someone gets it is logged.'))
$$;

create function _student_links_screen(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r text := p_args ->> 'ref'; mine uuid[]; office boolean; sched boolean; scope uuid[]; per uuid; pers jsonb; secs jsonb := '[]'; acts jsonb := '[]'; tiles jsonb := '[]'; way text := _grades_way(); gshut text := _link_shut(_grades_way()); lshut text := _link_shut('lists'); x record; last_ roster_pulls; wait_ jsonb; note text; own boolean;
begin
  if me is null then return null; end if;
  mine := array(select c.id from classes c where c.status = 'active' and c.id in (select _classes_of(me)));
  -- The superintendent reads what the office and the campuses see (0224); the steps themselves refuse them
  office := _rosters_office() or coalesce(current_level() = 5, false); sched := has_capability(me, 'learning.schedule.manage') or coalesce(current_level() = 5, false); scope := case when sched then campus_scope(me) else '{}' end;
  if cardinality(mine) = 0 and not sched and not office then return null; end if;
  if not record_notice_pass('student') then return jsonb_build_object('intro', 'Class lists from the student system, and grades back to it.', 'note', 'Open the student records notice first. It shows when you open Students or Gradebook.', 'sections', '[]'::jsonb, 'empty', 'Nothing is shown until then.'); end if;
  if r ~ '^pull:[0-9a-f-]{36}$' then return case when office then _pull_page(substr(r, 6)::uuid) end; end if;
  if r ~ '^[0-9a-f-]{36}:[0-9a-f-]{36}$' then return _send_page(split_part(r, ':', 1)::uuid, split_part(r, ':', 2)::uuid); end if;
  if r is not null and r !~ '^period:[0-9a-f-]{36}$' then return null; end if;
  own := _own_student_system() and not _link_sample();

  -- The grading periods of these classes, the running one first
  if cardinality(mine) > 0 or sched then
    with p as (select distinct z.id, z.name, z.starts_on, z.ends_on from classes c, _class_periods(c.id) z where c.status = 'active' and (c.id = any (mine) or c.campus = any (scope)) and z.starts_on <= _access_today() and z.ends_on > _access_today() - 400)
    select jsonb_agg(jsonb_build_object('value', 'period:' || id, 'label', name) order by starts_on desc, name), coalesce((array_agg(id) filter (where r = 'period:' || id))[1], (array_agg(id order by starts_on desc))[1]) into pers, per from p;
  end if;
  if per is not null and not own then
    if cardinality(mine) > 0 then
      select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.name, 'open', jsonb_build_object('screen', 'Class lists and grades', 'ref', c.id || ':' || per), 'detail', format('%s of %s have an average.', t.has, t.n), 'status', case when t.has = 0 then 'No averages yet' when t.changed > 0 then t.changed || ' changed since sent' when t.new_ > 0 and t.sent > 0 then t.new_ || ' not sent' when t.new_ > 0 then 'Not sent' when way = 'file' then 'In the file' else 'Sent' end,
          'tone', case when t.has = 0 then null when t.changed > 0 then 'warn' when t.new_ = 0 then 'ok' end)) order by c.name) as rows_, coalesce(sum(t.new_ + t.changed), 0) as todo into x
        from classes c cross join lateral (select count(*) n, count(average) has, count(*) filter (where state = 'Changed') changed, count(*) filter (where state in ('Not sent', 'Not taken')) new_, count(*) filter (where state in ('Sent', 'In the file')) sent from _send_lines(c.id, per)) t
       where c.id = any (mine) and exists (select 1 from _class_periods(c.id) z where z.id = per);
      secs := secs || jsonb_build_array(_gc_sec('Your classes', x.rows_, 'None of your classes has this period.', jsonb_build_object('footer', 'Open a class to see every average before it goes.', 'actions', case when x.rows_ is not null and cardinality(mine) > 1 then jsonb_build_array(_gc_a('all', case when way = 'link' then 'Send all my classes' else 'Make the file for all my classes' end, 'send_grades', jsonb_build_object('p_period', per), '[]',
          jsonb_strip_nulls(jsonb_build_object('done', '{said}', 'disabled', gshut, 'confirm', case when way = 'link' then format('Send the new and changed averages of all your classes to %s?', _link_name()) else 'Make the files with every average of all your classes?' end)))) else '[]'::jsonb end)));
    end if;
    if sched then
      select jsonb_agg(_gc_row(jsonb_build_object('id', g.id, 'title', c.name, 'detail', format('%s from %s, %s.', _n_words((select count(*) from grade_send_rows z where z.send = g.id and z.item = 'average'), 'average', 'averages'), p.full_name, s.name), 'open', jsonb_build_object('screen', 'Class lists and grades', 'ref', g.class || ':' || g.period), 'actions', case when g.sent_by <> me then _decide_acts(g.id) end)) order by g.asked_at)
        into wait_ from grade_sends g join classes c on c.id = g.class join people p on p.id = g.sent_by join academic_sessions s on s.id = g.period where g.status = 'Waiting for the office' and c.campus = any (scope);
      if wait_ is not null or coalesce((_setting('lms_grades_approval') #>> '{}')::boolean, false) then secs := secs || jsonb_build_array(_gc_sec('Waiting for you to look over', wait_, 'Nothing is waiting.')); end if;
      if way = 'file' then
        for x in select c.campus, max(l.name) as name, count(distinct g.class) n, bool_and(c.source_id is not null and s.source_id is not null) orr from grade_sends g join classes c on c.id = g.class join records l on l.id = c.campus join academic_sessions s on s.id = g.period
                  where g.period = per and g.way = 'file' and g.status in ('File ready', 'File made') and c.campus = any (scope) group by c.campus order by 2 loop
          secs := secs || jsonb_build_array(_file_section(jsonb_build_object('p_campus', x.campus, 'p_period', per), format('%s, %s', x.name, _n_words(x.n, 'class', 'classes')), x.orr));
        end loop;
      end if;
    end if;
  end if;
  if office then
    select * into last_ from roster_pulls order by asked_at desc limit 1;
    if not own then
      if _link_sample() then acts := acts || jsonb_build_array(_gc_a('sample', 'Try it with a made-up list', 'try_sample_class_lists', '{}', '[]', '{"style":"primary","done":"{said}"}'));
      else acts := acts || jsonb_build_array(_gc_a('ask', 'Read the lists now', 'ask_class_lists', '{}', '[]', jsonb_strip_nulls(jsonb_build_object('done', 'Asked. It takes a few minutes.', 'disabled', coalesce(lshut, case when last_.status in ('Asked', 'Reading') then 'Being read now.' end)))));
      end if;
      secs := secs || jsonb_build_array(_gc_sec('Class lists from the student system', (select jsonb_agg(_gc_row(jsonb_build_object('id', p.id, 'title', to_char(p.asked_at at time zone _tz(), 'FMMon FMDD, FMHH12:MI AM'), 'status', case p.status when 'Waiting' then 'Waiting for you' else p.status end, 'tone', case p.status when 'Loaded' then 'ok' when 'Waiting' then 'warn' when 'Stopped' then 'bad' when 'Failed' then 'bad' end,
              'open', case when p.counts ? 'classes' then jsonb_build_object('screen', 'Class lists and grades', 'ref', 'pull:' || p.id) end,
              'detail', concat_ws(' ', case p.how when 'night' then 'By itself, at night.' when 'sample' then 'Made up.' else 'Asked for by ' || coalesce((select full_name from people where id = p.asked_by), 'someone') || '.' end, case when p.counts ? 'classes' then format('%s join, %s leave, %s move.', coalesce((p.counts ->> 'place_added')::int, 0) + coalesce((p.counts ->> 'place_back')::int, 0) - coalesce((p.counts ->> 'moved')::int, 0), coalesce(p.counts ->> 'really_ended', '0'), coalesce(p.counts ->> 'moved', '0')) end, p.reason))) order by p.asked_at desc)
          from (select * from roster_pulls order by asked_at desc limit 15) p), 'No list has been read yet.', jsonb_build_object('footer', concat_ws(' ', 'Lists are read each night. The first one waits for you, and so does any that would take more than', trim_scale(coalesce((_setting('lms_roster_end_limit') #>> '{}')::numeric, 10)) || '% of students out of their classes. A place ends. No student, class or work is ever deleted.', 'Files you choose yourself are still under Rosters.'))));
    end if;
  end if;
  note := case when own then _link_shut('lists') when _link_sample() then 'Not connected in this demo. The preview and the file work on made-up data.' else nullif(concat_ws(' ', case when cardinality(mine) > 0 or sched then gshut end, case when office and lshut is distinct from gshut then lshut end), '') end;
  return jsonb_build_object('intro', 'Class lists from the student system, and grades back to it.', 'private', true, 'note', note, 'pick', case when jsonb_array_length(coalesce(pers, '[]')) > 0 and not own then jsonb_build_object('label', 'Grading period', 'ref', 'period:' || per, 'options', pers) end,
    'actions', acts, 'tiles', tiles, 'sections', secs, 'empty', case when own then 'There is nothing to do here.' else 'No grading period has started yet.' end);
end $$;
-- Reading only, so the superintendent's wider reach holds (0224), and theirs has nothing to press
create function learning_student_links_screen(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare was text := coalesce(current_setting('k12.reading', true), ''); r jsonb;
begin
  perform set_config('k12.reading', 'on', true);
  r := _student_links_screen(p_args);
  perform set_config('k12.reading', was, true);
  return case when current_level() = 5 and r is not null then _shared_view_only(r) else r end;
end $$;

-- Grades waiting for the campus office, on their list of things to do
create function learning_grades_todo(p_args jsonb) returns table(key text, title text, detail text, due date, link text) language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); n int;
begin
  if me is null or not has_capability(me, 'learning.schedule.manage') then return; end if;
  select count(*) into n from grade_sends g join classes c on c.id = g.class where g.status = 'Waiting for the office' and g.sent_by <> me and c.campus = any (campus_scope(me));
  if n > 0 then return query select 'grades-out', 'Look over grades before they go', format('%s for the student system.', _n_words(n, 'class is waiting', 'classes are waiting')), null::date, '#/learning/class-lists-and-grades'; end if;
end $$;

-- Core: the link's settings and the students' sign-in, for the System Architect
create function _student_system_core() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c lms_connections := _link(); arch boolean := coalesce(current_level(), 0) = 6; s student_sign_in; sample boolean := _link_sample(); has_ boolean := exists (select 1 from connection_tokens where provider = 'student_system'); pol jsonb := legal_value('ai.connectors') -> 'student_system'; age text := coalesce((_setting('student_account_min_age') #>> '{}'), '13');
begin
  select * into s from student_sign_in;
  return jsonb_build_object('intro', 'The link to a student system the district keeps outside K12 Stack, and how students sign in. The other connections are set on the website.', 'note', case when sample then 'Not connected in this demo.' when _own_student_system() then _link_shut('lists') end,
    'sections', jsonb_build_array(
      _gc_sec('The student system', jsonb_build_array(
        _gc_row(jsonb_build_object('id', 'on', 'title', coalesce(c.config ->> 'name', 'Not set'), 'status', case when c.status = 'on' then 'On' else 'Off' end, 'tone', case when c.status = 'on' then 'ok' end, 'detail', concat_ws(' ', case when c.config ->> 'version' is not null then 'OneRoster ' || (c.config ->> 'version') || '.' end, c.config ->> 'base_url'))),
        _gc_row(jsonb_build_object('id', 'lists', 'title', 'Class lists each night', 'status', case when _link_shut('lists') is null then 'Open' else 'Shut' end, 'tone', case when _link_shut('lists') is null then 'ok' end, 'detail', _link_shut('lists'))),
        _gc_row(jsonb_build_object('id', 'grades', 'title', 'Grades going back', 'status', case when sample or _link_shut(_grades_way()) is null then case when _grades_way() = 'link' then 'Over the link' else 'In a file' end else 'Shut' end, 'detail', _link_shut(_grades_way()))),
        _gc_row(jsonb_build_object('id', 'keys', 'title', 'Id and secret', 'status', case when has_ then 'Saved' else 'Not saved' end, 'detail', 'Entered on the website, under Core, Connections. Kept encrypted and never shown again.')),
        _gc_row(jsonb_build_object('id', 'policy', 'title', 'District policy', 'status', case when pol is null then 'Not listed' else 'Listed' end, 'detail', case when pol is null then 'The Chief of Staff lists student_system under Legal settings, ai.connectors. Grades need the kinds grades and student_ids.' else 'May get: ' || coalesce((select string_agg(replace(d, '_', ' '), ', ') from jsonb_array_elements_text(coalesce(pol -> 'data', '[]')) d), 'nothing named') || '.' end))),
        null, jsonb_build_object('footer', 'What leaves: the student system''s own id or the student''s number, and the average. No name, no email.', 'actions', case when arch then jsonb_build_array(_gc_a('set', 'Change the link', 'save_student_system', '{}', jsonb_build_array(
            _gc_f('p_on', 'Turn it on', 'yesno', true, case when c.status = 'on' then 'Yes' else 'No' end, '{"as":"bool"}'), _gc_f('p_name', 'Name of the student system', 'text', true, c.config ->> 'name'),
            _gc_f('p_version', 'OneRoster version', 'choice', true, coalesce(c.config ->> 'version', '1.1'), '{"options":["1.1","1.2"],"help":"Its maker says which one."}'), _gc_f('p_base_url', 'OneRoster address', 'url', false, c.config ->> 'base_url', '{"help":"From the student system. It may end in /ims/oneroster/v1p1."}'), _gc_f('p_token_url', 'Token address', 'url', false, c.config ->> 'token_url'),
            _gc_f('p_lists', 'Read class lists each night', 'yesno', true, case when (c.config ->> 'lists')::boolean then 'Yes' else 'No' end, '{"as":"bool"}'), _gc_f('p_grades', 'Grades going back', 'choice', true, coalesce(c.config ->> 'grades', 'off'), '{"options":[{"value":"off","label":"Off"},{"value":"file","label":"In a file the office loads"},{"value":"link","label":"Over the link"}]}'),
            _gc_f('p_category', 'Category for the averages', 'text', false, c.config ->> 'category', '{"help":"The student system''s own id for a category. Leave it empty and one is made."}')), '{"submit":"Save","done":"Saved.","intro":"Changing an address clears the saved id and secret."}')) else '[]'::jsonb end)),
      _gc_sec('How students sign in', (select jsonb_agg(_gc_row(jsonb_build_object('id', w, 'title', case w when 'own' then s.own_name when 'email' then 'A code by email' else _provider_name(w) end, 'detail', case when w = 'own' then 'The district''s own service, ' || s.own_provider end, 'status', case when s.on_ then 'On' else 'Off' end, 'tone', case when s.on_ then 'ok' end)) order by o) from unnest(s.ways) with ordinality z(w, o)),
        'Students use any way that is turned on, with their school email.', jsonb_build_object('footer', format('Whatever the way, a student under %s has no sign-in of their own. Student Services sets that age. The school email in the student''s record has to match.', age), 'actions', case when arch then jsonb_build_array(_gc_a('ways', 'Choose the ways', 'save_student_sign_in', '{}', jsonb_build_array(
            _gc_f('p_on', 'Use only these ways', 'yesno', true, case when s.on_ then 'Yes' else 'No' end, '{"as":"bool"}'), _gc_f('p_google', 'Google', 'yesno', true, case when 'google' = any (s.ways) then 'Yes' else 'No' end, '{"as":"bool"}'), _gc_f('p_microsoft', 'Microsoft', 'yesno', true, case when 'azure' = any (s.ways) then 'Yes' else 'No' end, '{"as":"bool"}'),
            _gc_f('p_clever', 'Clever', 'yesno', true, case when 'clever' = any (s.ways) then 'Yes' else 'No' end, '{"as":"bool"}'), _gc_f('p_classlink', 'ClassLink', 'yesno', true, case when 'classlink' = any (s.ways) then 'Yes' else 'No' end, '{"as":"bool"}'), _gc_f('p_email', 'A code by email', 'yesno', true, case when s.id is null or 'email' = any (s.ways) then 'Yes' else 'No' end, '{"as":"bool"}'),
            _gc_f('p_own_name', 'The district''s own sign-in: name on the button', 'text', false, s.own_name), _gc_f('p_own_provider', 'Its short name in the sign-in settings', 'text', false, s.own_provider, '{"help":"Whoever runs this server gives it, like custom:our-schools."}')), '{"submit":"Save","done":"Saved."}')) else '[]'::jsonb end))));
end $$;
select pg_temp.swap('core_app_screen(text,text,text)', $x$'Approval paths', 'Stacks')$x$, $x$'Approval paths', 'Stacks', 'Connections')$x$);
select pg_temp.swap('core_app_screen(text,text,text)', $x$  o := case p_screen
$x$, $x$  o := case p_screen when 'Connections' then _student_system_core()
$x$);

select _register_provider('screen', 'learning.student_links', 'learning', 'learning_student_links_screen(jsonb)', 'learning/Class lists and grades');
select _register_provider('todo', 'learning.grades_out', 'learning', 'learning_grades_todo(jsonb)', 'Grades to look over');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Class lists and grades', array['cap:learning.class.teach', 'cap:learning.schedule.manage', 'cap:learning.content.manage']::text[]);
select _register_app_screen('learning', 'Class lists and grades', 'Teaching and Learning', 'Class lists and grades', 'arrow.left.arrow.right', '_app_menu_may(text,text)', 45);
select _register_app_screen('core', 'Connections', 'Core', 'Connections', 'arrow.left.arrow.right', '_core_lists_may()', 70);

-- ===========================================================================
-- 8. Who may call what
-- ===========================================================================
do $$ declare f regprocedure; svc text[] := array['student_system_keys_put', 'student_links_due', '_links_waiting', '_links_waiting_in', 'class_lists_start', 'class_lists_rows', 'class_lists_done', 'grades_start', 'grades_done'];
  open_ text[] := array['save_student_system', 'student_system_state', 'student_system_may_key', 'ask_class_lists', 'decide_class_lists', 'match_in_student_system', 'send_grades', 'decide_grade_send', 'grade_file', 'try_sample_class_lists', 'save_student_sign_in'];
begin
  for f in select oid::regprocedure from pg_proc where pronamespace = 'public'::regnamespace and proname = any (svc || open_ || array['public_sign_in_ways', '_link', '_link_name', '_link_sample', '_own_student_system', '_link_shut', '_rosters_office', '_links_kick', 'student_links_run_all', '_roster_keep', '_roster_take', '_roster_date',
      '_roster_match', '_roster_kind', '_roster_compare', '_roster_apply', '_roster_decide', '_links_tell', '_class_periods', '_period_items', '_send_lines', '_each_score', '_send_mark', '_sends_office', '_grades_way', '_share_grades_out', '_send_one', '_or_id', '_log_grades_out', '_cell_text', '_csv_file', '_student_way_name', '_student_way_refusal',
      '_change_words', '_pull_section', '_pull_page', '_send_page', '_decide_acts', '_send_row', '_file_section', '_student_links_screen', 'learning_student_links_screen', 'learning_grades_todo', '_student_system_core']) loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    if split_part(f::text, '(', 1) = any (open_) then execute format('grant execute on function %s to authenticated', f); end if;
    if split_part(f::text, '(', 1) = 'public_sign_in_ways' then execute format('grant execute on function %s to anon, authenticated', f); end if;
    if split_part(f::text, '(', 1) = any (svc) and exists (select 1 from pg_roles where rolname = 'service_role') then execute format('grant execute on function %s to service_role', f); end if;
  end loop;
end $$;
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then perform cron.schedule('student-system-links', '*/15 * * * *', 'select public.student_links_run_all()'); end if;
end $$;
select _hand_functions_to_app();
