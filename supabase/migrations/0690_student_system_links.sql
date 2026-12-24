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
  if _own_student_system() then return 'This district keeps its student records in K12 Stack, so there is no other system to link. Class lists come from Student Records, and grades are posted on Report cards.'; end if;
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
create function save_student_system(p_on boolean, p_name text, p_version text default '1.1', p_base_url text default null, p_token_url text default null, p_lists boolean default false, p_grades text default 'off')
returns jsonb language plpgsql security definer set search_path = public as $$
declare was jsonb := (_link()).config; b text := nullif(rtrim(trim(p_base_url), '/'), ''); t text := nullif(trim(p_token_url), ''); u text;
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('core.connection.set', 'Only the System Architect connects outside systems.', 'student_system'); end if;
  if _link_sample() and coalesce(p_on, false) then return jsonb_build_object('allowed', false, 'reason', 'Not connected in this demo.'); end if;
  if coalesce(p_on, false) and _own_student_system() then return jsonb_build_object('allowed', false, 'reason', _link_shut('lists')); end if;
  if length(coalesce(trim(p_name), '')) not between 2 and 60 then return jsonb_build_object('allowed', false, 'reason', 'Name the student system, in up to 60 letters.'); end if;
  if p_version not in ('1.1', '1.2') then return jsonb_build_object('allowed', false, 'reason', 'The OneRoster version is 1.1 or 1.2. Ask the student system''s maker which one it speaks.'); end if;
  if coalesce(p_grades, 'off') not in ('off', 'file', 'link') then return jsonb_build_object('allowed', false, 'reason', 'Grades are off, go in a file, or go over the link.'); end if;
  foreach u in array array_remove(array[b, t], null) loop
    if u !~ '^https://[A-Za-z0-9.-]+\.[A-Za-z]{2,}(:[0-9]{2,5})?(/[A-Za-z0-9._~/%-]*)?$' or length(u) > 300 then
      return jsonb_build_object('allowed', false, 'reason', 'Each address starts with https:// and has no user name, password, question mark or space in it.');
    end if;
  end loop;
  if coalesce(p_on, false) and (coalesce(p_lists, false) or p_grades = 'link') and (b is null or t is null) then
    return jsonb_build_object('allowed', false, 'reason', 'Class lists and grades over the link need both addresses: the OneRoster address and the token address.');
  end if;
  insert into lms_connections (kind, status, config, secret_names, set_by)
  values ('student_system', case when p_on then 'on' else 'off' end, jsonb_strip_nulls(jsonb_build_object('name', trim(p_name), 'version', p_version, 'base_url', b, 'token_url', t, 'lists', coalesce(p_lists, false), 'grades', coalesce(p_grades, 'off'))),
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
-- Everything waiting for the server function, one district at a time, inside its own wall
create function _links_waiting() returns table (org uuid, pull boolean, sends uuid[]) language plpgsql security definer set search_path = public as $$
declare o uuid; h int; d date;
begin
  for o in select g.id from organizations g where g.status = 'Active' and g.kind = 'district' loop
    perform set_config('k12.org', o::text, true);
    continue when coalesce((_link()).status, 'off') <> 'on';
    update roster_pulls set status = 'Failed', finished_at = now(), reason = 'The reading stopped before it was finished. Nothing changed.' where status = 'Reading' and started_at < now() - interval '1 hour';
    update grade_sends set status = 'Not sent', finished_at = now(), reason = 'No answer came back, so it isn''t known what the student system took. Look there before you send again.' where status = 'Sending' and started_at < now() - interval '1 hour';
    h := extract(hour from now() at time zone _tz()); d := _access_today();
    org := o; sends := '{}';
    pull := _link_shut('lists') is null and not exists (select 1 from roster_pulls where status = 'Reading')
      and (exists (select 1 from roster_pulls where status = 'Asked') or (h between 1 and 5 and not exists (select 1 from roster_pulls where how = 'night' and (asked_at at time zone _tz())::date = d)));
    if _link_shut('link') is null then sends := array(select id from grade_sends where status = 'Ready' and way = 'link' order by asked_at limit 200); end if;
    if pull or cardinality(sends) > 0 then return next; end if;
  end loop;
  perform set_config('k12.org', '', true);
end $$;
create function student_links_due() returns jsonb language sql security definer set search_path = public as $$ select coalesce(jsonb_agg(jsonb_build_object('org', org, 'pull', pull, 'sends', sends)), '[]') from _links_waiting() $$;

-- Wakes the server function when there is something to do. Where the database can't make web calls (a test, a district's own server), its own timer calls /links.
create function _links_kick() returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if to_regnamespace('net') is not null then
    perform net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/oneroster-pull/links', body := '{}'::jsonb, headers := public._kick_headers(), timeout_milliseconds := 5000);
  end if;
exception when others then null;
end $$;
create function student_links_run_all() returns int language plpgsql security definer set search_path = public as $$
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
create function _roster_match(p_pull uuid) returns void language plpgsql security definer set search_path = public as $$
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
  update roster_rows r set here = coalesce((select c.id from classes c where c.source_id = r.source_id and c.status <> 'district' order by c.status limit 1),
      (select c.id from classes c join roster_rows co on co.pull = p_pull and co.kind = 'course' and co.source_id = r.data ->> 'courseSourcedId' and co.here = c.course
         join roster_rows o on o.pull = p_pull and o.kind = 'org' and o.source_id = r.data ->> 'schoolSourcedId' and o.here = c.campus
         join roster_rows s on s.pull = p_pull and s.kind = 'session' and s.source_id = split_part(r.data ->> 'termSourcedIds', ',', 1) and s.here = c.session
        where c.source_id is null and c.status = 'active' and c.section = r.data ->> 'classCode'
          and not exists (select 1 from roster_rows z where z.pull = p_pull and z.kind = 'class' and z.source_id <> r.source_id and z.data ->> 'classCode' = r.data ->> 'classCode' and z.data ->> 'courseSourcedId' = r.data ->> 'courseSourcedId'
                            and z.data ->> 'schoolSourcedId' = r.data ->> 'schoolSourcedId' and z.data ->> 'termSourcedIds' = r.data ->> 'termSourcedIds'))) where r.pull = p_pull and r.kind = 'class';
  update roster_rows r set problem = 'no_place' where r.pull = p_pull and r.kind = 'class' and (
      not exists (select 1 from roster_rows o where o.pull = p_pull and o.kind = 'org' and o.source_id = r.data ->> 'schoolSourcedId' and o.here is not null)
      or not exists (select 1 from roster_rows o where o.pull = p_pull and o.kind = 'course' and o.source_id = r.data ->> 'courseSourcedId')
      or not exists (select 1 from roster_rows o where o.pull = p_pull and o.kind = 'session' and o.source_id = split_part(r.data ->> 'termSourcedIds', ',', 1) and _roster_date(o.data ->> 'startDate') is not null and _roster_date(o.data ->> 'endDate') is not null));
  -- a student, by what a person said, or the district's student number. Never by name alone.
  update roster_rows r set here = s.id, problem = case when s.id is null then 'no_match' when s.status <> 'enrolled' then 'not_enrolled'
        when _plain_name(s.last_name) <> _plain_name(r.data ->> 'familyName') and _plain_name(s.first_name) <> _plain_name(r.data ->> 'givenName') then 'other_name' end
    from roster_rows q left join lateral (select x.* from students x where x.local_id in (q.data ->> 'identifier', q.data ->> 'username') order by (x.local_id = q.data ->> 'identifier') desc nulls last limit 1) s on true
   where r.pull = p_pull and r.kind = 'user' and r.data ->> 'role' = 'student' and q.pull = p_pull and q.kind = 'user' and q.source_id = r.source_id;
  update roster_rows r set here = i.person, problem = case when i.person is null then 'no_match' end
    from (select q.source_id, (select p.id from people p where p.active and lower(p.email) = lower(q.data ->> 'email') limit 1) person from roster_rows q where q.pull = p_pull and q.kind = 'user' and coalesce(q.data ->> 'role', '') <> 'student') i
   where r.pull = p_pull and r.kind = 'user' and r.source_id = i.source_id and r.data ->> 'role' in ('teacher', 'aide', 'administrator', 'proctor');
  -- what a person decided comes last, and stays
  update roster_rows r set here = coalesce(i.student, i.person), problem = case when i.left_out then 'left_out' when i.student is not null and (select status from students where id = i.student) <> 'enrolled' then 'not_enrolled' end
    from student_system_ids i where r.pull = p_pull and r.kind = 'user' and i.source_id = r.source_id and i.decided_by is not null and i.kind = case when r.data ->> 'role' = 'student' then 'student' else 'staff' end;
end $$;
create function _roster_kind(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'schoolYear' then 'school_year' when 'semester' then 'semester' when 'gradingPeriod' then 'grading_period' else 'term' end
$$;

-- What the list would change, written down. Reads only; the change itself is _roster_apply.
create function _roster_compare(p_pull uuid) returns void language plpgsql security definer set search_path = public as $$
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
    from roster_rows r where r.pull = p_pull and r.kind = 'user' and r.problem in ('no_match', 'other_name', 'not_enrolled')
     and exists (select 1 from roster_rows e join roster_rows c on c.pull = p_pull and c.kind = 'class' and c.problem is null and c.source_id = e.data ->> 'classSourcedId' where e.pull = p_pull and e.kind = 'enrollment' and e.data ->> 'userSourcedId' = r.source_id);
  insert into roster_changes (pull, what, student, source_id, said)
  select p_pull, 'name_differs', s.id, r.source_id, trim(concat_ws(' ', r.data ->> 'givenName', r.data ->> 'familyName')) from roster_rows r join students s on s.id = r.here
   where r.pull = p_pull and r.kind = 'user' and r.problem is null and r.data ->> 'role' = 'student' and (_plain_name(s.last_name) <> _plain_name(r.data ->> 'familyName') or _plain_name(s.first_name) <> _plain_name(r.data ->> 'givenName'))
     and not exists (select 1 from student_system_ids i where i.kind = 'student' and i.source_id = r.source_id and i.decided_by is not null);
  insert into roster_changes (pull, what, source_id, said, detail) select p_pull, 'unmatched', r.source_id, r.data ->> 'name', '{"who":"campus"}' from roster_rows r where r.pull = p_pull and r.kind = 'org' and r.problem = 'no_campus';
  insert into roster_changes (pull, what, class_source, class_name) select p_pull, 'skipped', r.source_id, coalesce(r.data ->> 'title', r.source_id) from roster_rows r where r.pull = p_pull and r.kind = 'class' and r.problem = 'no_place';
  -- out of one section and into another of the same course is a move, not an ending
  update roster_changes c set moved = true where c.pull = p_pull and c.what in ('place_ended', 'place_added', 'place_back')
     and exists (select 1 from roster_changes o where o.pull = p_pull and o.student = c.student and o.course = c.course and o.id <> c.id and (o.what = 'place_ended') <> (c.what = 'place_ended') and o.what in ('place_ended', 'place_added', 'place_back'));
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
create function _roster_apply(p_pull uuid) returns void language plpgsql security definer set search_path = public as $$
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
end $$;

-- A OneRoster file loaded by hand (0080) teaches the same ids, so a grades file can name each student the way the student system does
select pg_temp.swap('oneroster_import(jsonb,boolean)', $x$        else users_m := users_m || jsonb_build_object(r ->> 'sourcedId', jsonb_build_object('student', st)); end if;$x$,
  $x$        else users_m := users_m || jsonb_build_object(r ->> 'sourcedId', jsonb_build_object('student', st));
          insert into student_system_ids (kind, source_id, student) values ('student', r ->> 'sourcedId', st) on conflict (org_id, kind, source_id) do update set student = excluded.student, last_seen = current_date where student_system_ids.decided_by is null;
        end if;$x$);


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
              when latest.status = 'Refused' and latest.score = av.average then 'Not taken' when took.score is null then 'Not sent' when took.score <> av.average then 'Changed' else 'Sent' end,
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
  -- A newer one takes the place of one that hasn't gone
  update grade_sends set status = 'Not sent', finished_at = now(), reason = 'A newer one took its place.' where class = p_class and period = p_period and status in ('Waiting for the office', 'Ready');
  st := case when ask then 'Waiting for the office' when w = 'link' then 'Ready' else 'File ready' end;
  insert into grade_sends (class, period, way, status, destination, sent_by) values (p_class, p_period, w, st, _link_name(), current_person_id()) returning id into sid;
  insert into grade_send_rows (send, student, item, score, letter) select sid, l.student, 'average', l.average, l.letter from _send_lines(p_class, p_period) l
   where l.average is not null and (w = 'file' or l.source_id is not null) and (w = 'file' or coalesce(p_all, false) or each or l.state in ('Not sent', 'Changed', 'Not taken'));
  get diagnostics n = row_count;
  if n = 0 then delete from grade_sends where id = sid; return jsonb_build_object('allowed', false, 'nothing', true, 'reason', 'There is nothing new to send for ' || k.name || '.'); end if;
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
