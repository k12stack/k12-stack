-- A copy of a Google or Microsoft file for each student (2026-12-24). Switched off in every district and in the demo.
-- Work order: docs/work-orders/2026-12-24-google-and-microsoft-copies.md
--
-- A teacher chooses one Doc, Sheet, Slides, Word, Excel or PowerPoint file, and each student the work is for gets a copy of their own in a
-- folder in the TEACHER'S OWN drive, shared with that student alone. A group shares one. The server function supabase/functions/class-copies
-- talks to Google and Microsoft with the district's own registration; this file decides who may ask, what is left to do, and who should be
-- able to change which copy right now. K12 Stack keeps the file's address, never the file.
--
-- Access is worked out, not remembered: _copy_want says what a student should have now (edit, view or none), class_copy_shares says what
-- the service last told us they have, and the work list is every row where the two differ. So turning in never waits for Google or Microsoft:
-- the row differs until the service answers, a run tries again, and the teacher reads that it is not done yet.
--
-- Three keys: the System Architect turns the connection on, district policy lists it with "curriculum" and "student_email" (a file can't be
-- shared with a student without their school address), and the person asking teaches the class. File names carry a number and no student name unless
-- policy also lists "student_names".
-- UNVERIFIED — LEGAL REVIEW REQUIRED: how long the copies are kept, who answers a parent's or a records request for them, and what happens to
-- them when a teacher leaves. They stay in the district's own Google or Microsoft, under its own rules.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'class copies: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- The names of the secrets the server function reads for these two, now that they have one
select pg_temp.swap('_connection_secrets(text)', $x$    else '{}'::text[] end$x$, $x$    when 'google_files'    then array['GOOGLE_FILES_CLIENT_SECRET', 'TOKEN_ENCRYPTION_KEY']
    when 'microsoft_files' then array['MICROSOFT_FILES_CLIENT_SECRET', 'TOKEN_ENCRYPTION_KEY']
    else '{}'::text[] end$x$);
update lms_connections set secret_names = _connection_secrets(kind) where kind in ('google_files', 'microsoft_files') and secret_names = '{}';

-- ===========================================================================
-- 1. What is kept
-- ===========================================================================
create table class_copies (                                    -- one set of copies for one assignment
  id            uuid primary key default gen_random_uuid(),
  assignment    uuid not null references assignments(id) on delete cascade,
  provider      text not null check (provider in ('google_files', 'microsoft_files')),
  source_file   text not null check (source_file ~ '^[A-Za-z0-9!_.~-]{1,200}$'),
  source_name   text not null,
  kind          text not null check (kind in ('doc', 'sheet', 'slides', 'word', 'excel', 'powerpoint')),
  made_by       uuid not null references people(id),            -- whose drive the copies are in
  drive         text, folder text, folder_url text,             -- the teacher's folder for them, once it is made
  paused        boolean not null default false,
  claimed_until timestamptz, tries int not null default 0, next_try timestamptz not null default now(), why text,   -- making the folder
  checked_at    timestamptz not null default '-infinity',        -- when the whole list was last looked over
  made_at       timestamptz not null default now(),
  removed_at    timestamptz, removed_by uuid references people(id)
);
create table class_copy_items (                                -- one copy: a student's, or a group's
  id            uuid primary key default gen_random_uuid(),
  copy          uuid not null references class_copies(id) on delete cascade,
  student       uuid references students(id),
  grp           uuid references assignment_groups(id) on delete set null,
  number        int not null,                                  -- what the file is called instead of a name
  state         text not null default 'waiting' check (state in ('waiting', 'copying', 'made')),
  file          text, url text,
  monitor_enc   text,                                          -- Microsoft copies in the background: where to ask, encrypted by the function
  begun         boolean not null default false,                -- asked for once already, so look for it before asking again
  claimed_until timestamptz, tries int not null default 0, next_try timestamptz not null default now(), why text,
  made_at       timestamptz
);
create table class_copy_shares (                               -- what one student can do with one copy, as the service last answered
  id            uuid primary key default gen_random_uuid(),
  item          uuid not null references class_copy_items(id) on delete cascade,
  student       uuid not null references students(id),
  access        text not null default 'none' check (access in ('none', 'view', 'edit')),
  permission    text,                                          -- the service's own id for it
  wake          boolean not null default false,                -- the student turned in, took back or was sent the work: look now
  claimed_until timestamptz, tries int not null default 0, next_try timestamptz not null default now(), why text,
  changed_at    timestamptz
);
create table copy_picks (                                      -- a finished sign-in, waiting for the same person to come back to K12 Stack
  handle_sha256 text primary key,
  person        uuid not null references people(id),
  provider      text not null, assignment uuid not null references assignments(id) on delete cascade, picked text,
  access_enc    text not null, refresh_enc text, expires_at timestamptz,
  created_at    timestamptz not null default now()
);
create table connection_revocations (                          -- a sign-in that ended here and still has to be ended at the service
  id            uuid primary key default gen_random_uuid(),
  provider      text not null, token_enc text not null, tries int not null default 0, next_try timestamptz not null default now(), created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['class_copies', 'class_copy_items', 'class_copy_shares', 'copy_picks', 'connection_revocations']) t;
select _legal_hold_guard_on(t) from unnest(array['class_copies', 'class_copy_items', 'class_copy_shares']::regclass[]) t;
create unique index class_copies_one on class_copies (org_id, assignment) where removed_at is null;
create unique index class_copy_items_student on class_copy_items (org_id, copy, student) where student is not null;
create unique index class_copy_items_group on class_copy_items (org_id, copy, grp) where grp is not null;
create unique index class_copy_items_number on class_copy_items (org_id, copy, number);
create unique index class_copy_shares_one on class_copy_shares (org_id, item, student);
create index on class_copy_shares (student);
create index on class_copy_shares (org_id) where wake;
create index on class_copies (made_by); create index on copy_picks (person); create index on copy_picks (assignment); create index on class_copy_items (student); create index on class_copy_items (grp); create index on class_copies (removed_by);
revoke all on class_copies, class_copy_items, class_copy_shares, copy_picks, connection_revocations from authenticated, anon;
-- Sign-ins never leave in a district's own backup file
select pg_temp.swap('_backup_excluded()', $x$'connection_tokens',$x$, $x$'connection_tokens', 'connection_revocations', 'copy_picks',$x$);

-- ===========================================================================
-- 2. Who should be able to do what, right now
-- ===========================================================================
-- Why copies can't be made with this service, in plain words. Empty: they can.
create function _copies_closed(p_provider text) returns text language plpgsql stable security definer set search_path = public as $$
declare c lms_connections; pol jsonb := legal_value('ai.connectors') -> p_provider -> 'data'; nm text := case p_provider when 'google_files' then 'Google' else 'Microsoft' end;
begin
  if (select kind from organizations where id = current_org()) is distinct from 'district' then return 'Not connected in this demo.'; end if;
  select * into c from lms_connections where kind = p_provider;
  if c.id is null or c.status <> 'on' then return format('Your district has not connected %s. The System Architect turns it on.', nm); end if;
  if coalesce(c.config ->> 'client_id', '') = '' or (p_provider = 'microsoft_files' and coalesce(c.config ->> 'tenant_id', '') = '') then return format('%s is turned on, but its settings are not finished. The System Architect fills them in.', nm); end if;
  if pol is null or not pol ? 'curriculum' then return format('District policy does not list %s for class materials.', nm); end if;
  if not pol ? 'student_email' then return format('District policy does not let K12 Stack give %s a student''s school email address. A file can''t be shared with one student without it.', nm); end if;
  return null;
end $$;

create function _copies_can_be(a assignments) returns text language sql stable security definer set search_path = public as $$
  select case when a.kind <> 'work' then 'A quiz is answered in K12 Stack, so there is nothing to copy.' when a.submission_type <> 'online' then 'This work isn''t turned in online. Change how it is turned in first.'
    when exists (select 1 from lti_links where assignment = a.id) then 'This work opens in an outside tool, which keeps each student''s own work.'
    when exists (select 1 from classes c where c.id = a.class and c.status = 'district') then 'A course the office keeps has no students. Each class''s teacher makes the copies.' end
$$;

-- The copy a student works in now: their group's when they are in one, otherwise their own
create function _copy_item(p_assignment uuid, p_student uuid) returns uuid language sql stable security definer set search_path = public as $$
  select i.id from class_copies c join class_copy_items i on i.copy = c.id cross join lateral (select _group_of(p_assignment, p_student) g) z
   where c.assignment = p_assignment and c.removed_at is null and case when z.g is null then i.student = p_student and i.grp is null else i.grp = z.g end limit 1
$$;

-- edit: they are working on it. view: it is turned in, graded, closed or past a date that takes no late work. none: it isn't theirs, or isn't open yet.
create function _copy_want(p_item uuid, p_student uuid) returns text language plpgsql stable security definer set search_path = public as $$
declare i class_copy_items; c class_copies; a assignments; s submissions; g uuid; due timestamptz;
begin
  select * into i from class_copy_items where id = p_item; select * into c from class_copies where id = i.copy; select * into a from assignments where id = c.assignment;
  if i.id is null or c.removed_at is not null or not _assigned(a, p_student) or not _visible(a) then return 'none'; end if;
  g := _group_of(a.id, p_student);
  -- The groups are gone: who had their file open still reads it, and someone moved out of it before stays out
  if i.student is null and i.grp is null then return case when exists (select 1 from class_copy_shares z where z.item = i.id and z.student = p_student and z.access <> 'none') then 'view' else 'none' end; end if;
  if i.student is null and g is distinct from i.grp then return 'none'; end if;
  if i.student is not null and i.student <> p_student then return 'none'; end if;
  select * into s from submissions where assignment = a.id and student = p_student;
  if _work_waits(a.id, p_student) is not null and coalesce(s.attempt, 0) = 0 then return 'none'; end if;
  -- Their own from before they joined a group stays theirs to read
  if i.student is not null and g is not null then return 'view'; end if;
  due := _due_for(a.id, p_student);
  if _work_open(a, p_student) and coalesce(s.state, 'draft') <> 'submitted' and (coalesce(s.redo, false) or (_work_state(a.id, p_student) not in ('graded', 'excused') and (a.late_allowed or due is null or due > now()))) then return 'edit'; end if;
  return 'view';
end $$;

-- A copy for every student and group the work is for, and a row for everyone who should have it. Nothing that is there is made again.
create function _copies_fill(p_copy uuid) returns void language plpgsql security definer set search_path = public as $$
declare c class_copies; a assignments; n int;
begin
  select * into c from class_copies where id = p_copy; select * into a from assignments where id = c.assignment;
  if c.removed_at is null then
    select coalesce(max(number), 0) into n from class_copy_items where copy = c.id;
    insert into class_copy_items (copy, student, grp, number)
    select c.id, q.student, q.grp, n + row_number() over (order by q.ord) from (
      select case when m.g is null then e.student end student, m.g grp, min(s.last_name || ' ' || s.first_name || s.id) ord
        from class_enrollments e join students s on s.id = e.student cross join lateral (select _group_of(a.id, e.student) g) m
       where e.class = a.class and _enrolled(a.class, e.student) and _assigned(a, e.student) group by 1, 2) q
     where not exists (select 1 from class_copy_items i where i.copy = c.id and (i.student = q.student or i.grp = q.grp))
    on conflict do nothing;
  end if;
  insert into class_copy_shares (item, student)
  select i.id, e.student from class_enrollments e join class_copy_items i on i.id = _copy_item(a.id, e.student) where e.class = a.class and i.copy = c.id and _enrolled(a.class, e.student)
  on conflict do nothing;
end $$;

-- Turned in, taken back, sent back, graded or moved to another group: that student's access is looked at now, not at the next round
create function _copy_wake() returns trigger language plpgsql security definer set search_path = public as $$
declare n int; who uuid := case when tg_op = 'DELETE' then old.student else new.student end; wk uuid := case when tg_op = 'DELETE' then old.assignment else new.assignment end;
begin
  update class_copy_shares x set wake = true, next_try = now(), tries = 0 from class_copy_items i join class_copies c on c.id = i.copy where x.item = i.id and x.student = who and c.assignment = wk and not x.wake;
  get diagnostics n = row_count;
  if n > 0 then
    begin
      perform net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/class-copies/scheduled', body := '{}'::jsonb, headers := public._kick_headers(), timeout_milliseconds := 5000);
    exception when others then null;                            -- the run every five minutes finds it
    end;
  end if;
  return null;
end $$;
create trigger class_copy_wake after update of state, redo on submissions for each row when (old.state is distinct from new.state or old.redo is distinct from new.redo) execute function _copy_wake();
create trigger class_copy_wake_new after insert on submissions for each row when (new.state = 'submitted') execute function _copy_wake();
create trigger class_copy_wake after insert or update or delete on grades for each row execute function _copy_wake();
create trigger class_copy_wake after insert or update or delete on assignment_group_members for each row execute function _copy_wake();

-- The date, who the work is for, or whether it is open changed: the next run looks the whole list over, not an hour later
create function _copy_look() returns trigger language plpgsql security definer set search_path = public as $$
declare o jsonb := case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end;
begin
  if tg_table_name = 'class_enrollments' then
    update class_copies c set checked_at = '-infinity' from assignments a where a.class = (o ->> 'class')::uuid and c.assignment = a.id and c.removed_at is null and c.checked_at > '-infinity';
  else
    update class_copies set checked_at = '-infinity' where assignment = coalesce(o ->> 'assignment', o ->> 'id')::uuid and removed_at is null and checked_at > '-infinity';
  end if;
  return null;
end $$;
create trigger class_copy_look after update of status, due_at, late_allowed, publish_at, only_some on assignments for each row execute function _copy_look();
create trigger class_copy_look after insert or delete on assignment_students for each row execute function _copy_look();
create trigger class_copy_look after insert or update or delete on class_enrollments for each row execute function _copy_look();
create trigger class_copy_look after insert or update or delete on assignment_overrides for each row execute function _copy_look();
-- Work with copies in a teacher's drive isn't dropped as if nobody had started it
select pg_temp.swap('_work_begun(uuid)', 'or exists (select 1 from learning_files where assignment = p_assignment)', 'or exists (select 1 from learning_files where assignment = p_assignment) or exists (select 1 from class_copies where assignment = p_assignment)');

-- ===========================================================================
-- 3. The teacher
-- ===========================================================================
create function _copy_why(p_why text, p_provider text) returns text language sql immutable set search_path = public as $$
  select case p_why when 'sign_in' then format('Sign in to %s again to go on.', q.nm) when 'off' then format('%s is turned off for the district now, so nothing there can be changed from here.', q.nm)
    when 'no_address' then 'This student has no school email address in K12 Stack, so the file can''t be shared with them.' when 'no_account' then format('%s doesn''t know this student''s school email address.', q.nm)
    when 'not_allowed' then format('%s didn''t allow it. Your district''s own %s settings may block sharing. Ask Technology.', q.nm, q.nm) when 'gone' then format('%s can''t find the file. It may have been moved or deleted.', q.nm)
    when 'full' then 'Your drive is full. Make room, then try again.' when 'busy' then format('%s asked us to slow down. It is tried again by itself.', q.nm) when 'no_answer' then format('%s didn''t answer. It is tried again by itself.', q.nm)
    when 'setup' then format('%s didn''t accept the district''s settings. Ask the System Architect to check them.', q.nm) when null then null else format('%s didn''t finish. It is tried again by itself.', q.nm) end
    from (select case p_provider when 'google_files' then 'Google' else 'Microsoft' end nm) q where p_why is not null
$$;

-- Exactly what leaves K12 Stack, in words for the teacher before they start
create function _copies_sent(p_provider text) returns text language sql stable security definer set search_path = public as $$
  select format('K12 Stack gives %s each student''s school email address, so the copy opens for that student alone, and a name for each file. ', q.nm)
      || case when coalesce(legal_value('ai.connectors') -> p_provider -> 'data' ? 'student_names', false) then 'The name holds the student''s name, because district policy allows it.' else 'The name is your file''s name and a number, never the student''s name.' end
    from (select case p_provider when 'google_files' then 'Google' else 'Microsoft' end nm) q
$$;
-- What stops the whole set, when something does: the connection was closed, or the teacher whose drive it is isn't signed in
create function _copies_stopped(c class_copies) returns text language sql stable security definer set search_path = public as $$
  select coalesce(_copies_closed(c.provider), case when not exists (select 1 from connection_tokens t where t.person = c.made_by and t.provider = c.provider)
    then case when c.made_by = current_person_id() then _copy_why('sign_in', c.provider)
      else format('%s has to sign in to %s again before anything there can change.', (select full_name from people where id = c.made_by), case c.provider when 'google_files' then 'Google' else 'Microsoft' end) end end)
$$;

create function class_copies_state(p_assignment uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a assignments; c class_copies; me uuid := current_person_id(); nots text; items jsonb;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers make copies for it.'); end if;
  select * into c from class_copies where assignment = a.id and removed_at is null;
  nots := _copies_can_be(a);
  if c.id is not null then
    select jsonb_agg(jsonb_build_object('number', i.number, 'group', g.name, 'state', i.state, 'url', i.url, 'why', _copy_why(i.why, c.provider), 'stuck', i.tries >= 8, 'students', coalesce(k.v, '[]')) order by i.number) into items
      from class_copy_items i left join assignment_groups g on g.id = i.grp
      left join lateral (select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name, 'access', x.access, 'want', w.want, 'why', case when x.access <> w.want then _copy_why(x.why, c.provider) end) order by s.last_name, s.first_name) v
        from class_copy_shares x join students s on s.id = x.student cross join lateral (select _copy_want(i.id, x.student) want) w where x.item = i.id and (x.access <> 'none' or w.want <> 'none' or i.student = x.student)) k on true
     where i.copy = c.id and (i.state = 'made' or _copy_needed(i, a.id));
  end if;
  return jsonb_build_object('allowed', true, 'assignment', a.id, 'title', a.title, 'not_here', nots, 'posted', _visible(a),
    'students', (select count(*) from class_enrollments e where e.class = a.class and _enrolled(a.class, e.student) and _assigned(a, e.student)),
    'services', (select jsonb_agg(jsonb_build_object('provider', p, 'name', case p when 'google_files' then 'Google' else 'Microsoft' end, 'open', _copies_closed(p) is null, 'why', _copies_closed(p),
        'names', coalesce(legal_value('ai.connectors') -> p -> 'data' ? 'student_names', false), 'sends', _copies_sent(p),
        'signed_in', exists (select 1 from connection_tokens t where t.person = me and t.provider = p)) order by p) from unnest(array['google_files', 'microsoft_files']) p),
    'copies', case when c.id is not null then jsonb_build_object('id', c.id, 'provider', c.provider, 'source', c.source_name, 'kind', c.kind, 'mine', c.made_by = me, 'owner', (select full_name from people where id = c.made_by), 'folder_url', c.folder_url,
        'paused', c.paused, 'why', coalesce(_copies_stopped(c), _copy_why(c.why, c.provider)), 'sign_in', c.made_by = me and _copies_closed(c.provider) is null and (c.why = 'sign_in' or not exists (select 1 from connection_tokens t where t.person = me and t.provider = c.provider)),
        'total', coalesce(jsonb_array_length(items), 0), 'made', (select count(*) from class_copy_items where copy = c.id and state = 'made'),
        'left', _copies_left(c.id), 'items', coalesce(items, '[]')) end);
end $$;

-- Somebody would work in this copy today: a student who works alone, or a group with anyone in it
create function _copy_needed(i class_copy_items, p_assignment uuid) returns boolean language sql stable security definer set search_path = public as $$
  select case when i.student is not null then _copy_item(p_assignment, i.student) = i.id else exists (select 1 from assignment_group_members m where m.grp = i.grp) end
$$;
-- How many things are still to do: copies to make, and access to set
create function _copies_left(p_copy uuid) returns int language sql stable security definer set search_path = public as $$
  select ((select count(*) from class_copy_items i join class_copies c on c.id = i.copy where i.copy = p_copy and i.state <> 'made' and c.removed_at is null and coalesce(_copy_needed(i, c.assignment), false))
    + (select count(*) from class_copy_shares x join class_copy_items i on i.id = x.item where i.copy = p_copy and i.state = 'made' and x.access <> _copy_want(i.id, x.student)))::int
$$;

-- May this person make copies for this work with this service? The server function asks before it does anything.
create function class_copies_may(p_assignment uuid, p_provider text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a assignments; r text;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return jsonb_build_object('allowed', false, 'reason', 'Only the class''s teachers make copies for it.'); end if;
  if coalesce(p_provider, '') not in ('google_files', 'microsoft_files') then return jsonb_build_object('allowed', false, 'reason', 'Choose Google or Microsoft.'); end if;
  r := coalesce(_copies_can_be(a), _copies_closed(p_provider));
  if r is not null then return jsonb_build_object('allowed', false, 'reason', r); end if;
  return jsonb_build_object('allowed', true, 'org', current_org(), 'person', current_person_id());
end $$;

-- The file is chosen. One set for each piece of work: asking again for the same file answers with the set that is there.
create function class_copies_start(p_assignment uuid, p_provider text, p_picked jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare may jsonb := class_copies_may(p_assignment, p_provider); c class_copies; me uuid := current_person_id();
begin
  if not (may ->> 'allowed')::boolean then return refuse('learning.copies.make', may ->> 'reason', p_assignment::text); end if;
  if coalesce(p_picked ->> 'id', '') !~ '^[A-Za-z0-9!_.~-]{1,200}$' or coalesce(p_picked ->> 'kind', '') not in ('doc', 'sheet', 'slides', 'word', 'excel', 'powerpoint') then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a Doc, a Sheet, Slides, or a Word, Excel or PowerPoint file.'); end if;
  perform pg_advisory_xact_lock(hashtextextended('copies/' || p_assignment, 0));
  select * into c from class_copies where assignment = p_assignment and removed_at is null;
  if c.id is not null then
    if c.source_file = p_picked ->> 'id' and c.made_by = me then update class_copies set paused = false, tries = 0, next_try = now() where id = c.id; perform _copies_fill(c.id); return jsonb_build_object('allowed', true, 'already', true); end if;
    return jsonb_build_object('allowed', false, 'reason', format('This work already has copies, of %s. Stop using those first.', c.source_name));
  end if;
  insert into class_copies (assignment, provider, source_file, source_name, kind, made_by) values (p_assignment, p_provider, p_picked ->> 'id', left(coalesce(nullif(trim(p_picked ->> 'name'), ''), 'File'), 200), p_picked ->> 'kind', me) returning * into c;
  perform _copies_fill(c.id);
  if not exists (select 1 from class_copy_items where copy = c.id) then delete from class_copies where id = c.id; return jsonb_build_object('allowed', false, 'reason', 'Nobody has this work yet, so there is nobody to make a copy for.'); end if;
  perform write_audit('learning.copies.make', 'Allowed', format('%s: %s copies with %s', p_assignment, (select count(*) from class_copy_items where copy = c.id), p_provider));
  return jsonb_build_object('allowed', true, 'already', false);
end $$;

-- pause, go (also tries again what failed), or stop using them. Files stay in the teacher's drive; the students' access is taken away.
create function class_copies_set(p_assignment uuid, p_do text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; c class_copies;
begin
  select * into a from assignments where id = p_assignment;
  if a.id is null or not _teaches(a.class) then return refuse('learning.copies.change', 'Only the class''s teachers change its copies.', p_assignment::text); end if;
  select * into c from class_copies where assignment = a.id and removed_at is null for update;
  if c.id is null then return jsonb_build_object('allowed', false, 'reason', 'This work has no copies.'); end if;
  if p_do = 'pause' then update class_copies set paused = true where id = c.id;
  elsif p_do = 'go' then
    update class_copies set paused = false, tries = 0, next_try = now(), why = null where id = c.id;
    update class_copy_items set tries = 0, next_try = now(), why = null where copy = c.id and state <> 'made' and (tries > 0 or why is not null);
    update class_copy_shares x set tries = 0, next_try = now(), why = null from class_copy_items i where i.id = x.item and i.copy = c.id and (x.tries > 0 or x.why is not null);
    perform _copies_fill(c.id);
  elsif p_do = 'remove' then
    if exists (select 1 from submission_versions v where v.assignment = a.id and v.links @? '$[*].copy') then
      return jsonb_build_object('allowed', false, 'reason', 'A student has turned in their copy, so the copies stay.'); end if;
    update class_copies set removed_at = now(), removed_by = current_person_id(), checked_at = '-infinity' where id = c.id;
  else return jsonb_build_object('allowed', false, 'reason', 'Pause, go on or stop.'); end if;
  perform write_audit('learning.copies.change', 'Allowed', format('%s: %s', a.id, p_do));
  return jsonb_build_object('allowed', true, 'org', current_org(), 'copy', c.id, 'mine', c.made_by = current_person_id());
end $$;

-- ===========================================================================
-- 4. The student's copy, on their work and on the teacher's desk
-- ===========================================================================
-- What each viewer reads of it. Families and campus leaders never get the address: the file is shared with the student alone, so it wouldn't open.
create function _copy_json(a assignments, p_student uuid, p_viewer text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c class_copies; i class_copy_items; x class_copy_shares; s submissions; want text; nm text; svc text; said text; stop text; acc text;
begin
  select * into c from class_copies where assignment = a.id and removed_at is null;
  if c.id is null then return null; end if;
  select * into i from class_copy_items where id = _copy_item(a.id, p_student); select * into x from class_copy_shares where item = i.id and student = p_student;
  select * into s from submissions where assignment = a.id and student = p_student; stop := _copies_stopped(c); select first_name into nm from students where id = p_student;
  want := case when i.id is not null then _copy_want(i.id, p_student) else 'none' end; svc := case c.provider when 'google_files' then 'Google' else 'Microsoft' end;
  acc := coalesce(x.access, 'none');
  if p_viewer = 'student' then
    return jsonb_build_object('service', svc, 'name', c.source_name, 'access', acc, 'shared', i.grp is not null, 'url', case when i.state = 'made' and acc <> 'none' and want <> 'none' then i.url end,
      'said', case when i.id is null or i.state <> 'made' or acc = 'none' and want <> 'none' then case when x.why in ('no_address', 'no_account', 'not_allowed') then 'Your copy can''t be shared with you yet. Tell your teacher.' else 'Your copy isn''t ready yet. Look again in a few minutes.' end
        when want = 'none' then 'Your copy opens when the work opens.'
        when want = 'edit' and acc = 'view' then 'Your copy opens for changes again in a few minutes.'
        when want = 'edit' then case when i.grp is not null then 'Your group works in this file together. It goes in with your work when one of you turns it in.' else 'Work in this file. It goes in with your work when you turn it in.' end
        when s.state = 'submitted' then 'It went in with your work. You can read it, and change it again if you take your work back or your teacher sends it back.'
        else 'You can read this file. It is closed for changes.' end);
  elsif p_viewer = 'family' then return jsonb_build_object('service', svc, 'name', c.source_name, 'said', format('%s works in a %s file of their own. It opens in %s''s school account. Ask %s to show it to you.', nm, svc, nm, nm));
  end if;
  said := case when i.id is null or i.state <> 'made' then coalesce(stop, _copy_why(i.why, c.provider), 'The copy isn''t made yet.')
    when coalesce(x.access, 'none') = want then case want when 'edit' then nm || ' can work in this file now.' when 'view' then nm || ' can read this file and can''t change it.'
        || case when s.state = 'submitted' and x.changed_at > s.submitted_at + interval '1 minute' then format(' %s could change it until %s, after turning it in.', nm, _fs_time(x.changed_at)) else '' end else nm || ' can''t open it yet. It is shared when the work opens.' end
    when x.access = 'edit' then format('%s can still change this file. Turning that off has not worked yet. ', nm) || coalesce(stop, _copy_why(x.why, c.provider), 'It is tried again by itself.')
    when want = 'edit' and x.access = 'view' then format('%s can read this file and can''t change it yet. ', nm) || coalesce(stop, _copy_why(x.why, c.provider), 'It is being opened again.')
    else format('It isn''t shared with %s yet. ', nm) || coalesce(stop, _copy_why(x.why, c.provider), 'That is being done.') end;
  if p_viewer = 'campus' then said := said || format(' The file is in %s''s own drive. Ask them to share it with you.', (select full_name from people where id = c.made_by));
  elsif c.made_by is distinct from current_person_id() then said := said || format(' It is in %s''s drive, so it opens for you once they share the folder with you.', (select full_name from people where id = c.made_by)); end if;
  return jsonb_build_object('service', svc, 'name', c.source_name, 'number', i.number, 'ready', i.state = 'made', 'access', coalesce(x.access, 'none'), 'want', want, 'behind', coalesce(x.access, 'none') = 'edit' and want <> 'edit',
    'said', said, 'url', case when p_viewer = 'teacher' then i.url end);
end $$;

-- The links of a piece of work for one reader. A draft leaves the copy out, since it is shown by itself and goes with the work when it is turned in.
create function _copy_links(p_links jsonb, p_viewer text, p_draft boolean default false) returns jsonb language sql immutable set search_path = public as $$
  select case when not coalesce(p_links, '[]') @? '$[*].copy' then p_links when p_viewer = 'teacher' or (p_viewer = 'student' and not p_draft) then p_links
    else coalesce((select jsonb_agg(l order by n) from jsonb_array_elements(p_links) with ordinality e(l, n) where not l ? 'copy'), '[]') end
$$;
-- What goes in when the student turns it in: their links, and their copy once it has been theirs to open
create function _with_copy(p_links jsonb, p_assignment uuid, p_student uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare i class_copy_items; c class_copies; mine jsonb := _copy_links(p_links, 'draft', true);
begin
  select k.* into i from class_copy_items k join class_copy_shares x on x.item = k.id and x.student = p_student and x.access <> 'none' where k.id = _copy_item(p_assignment, p_student) and k.state = 'made';
  if i.id is null then return mine; end if;
  select * into c from class_copies where id = i.copy;
  return coalesce(mine, '[]') || jsonb_build_array(jsonb_build_object('label', c.source_name, 'url', i.url, 'provider', c.provider, 'copy', i.id));
end $$;
select pg_temp.swap('submit_work_later(uuid,text,timestamptz,text,text,jsonb,jsonb,text,timestamptz,boolean)', '_web_links(p_links) = s.links', '_with_copy(_web_links(p_links), a.id, me) = s.links');
select pg_temp.swap('submit_work(uuid,text,jsonb,jsonb,text)', $x$  if is_late and not fixing and not a.late_allowed then$x$, $x$  l := _with_copy(coalesce(l, s.links), a.id, me);
  if is_late and not fixing and not a.late_allowed then$x$);
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$'viewer', p_viewer,$x$, $x$'viewer', p_viewer, 'copy', _copy_json(a, p_student, p_viewer),$x$);
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$'links', s.links,$x$, $x$'links', _copy_links(s.links, p_viewer, s.state <> 'submitted'),$x$);
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$'links', v.links,$x$, $x$'links', _copy_links(v.links, p_viewer),$x$);
select pg_temp.swap('save_group_work(uuid,integer,text,jsonb,jsonb,text,boolean)', $x$'links', s.links,$x$, $x$'links', _copy_links(s.links, 'student', s.state <> 'submitted'),$x$);
-- The family's page, on the website and the iPhone
select pg_temp.swap('_fs_work_page(jsonb)', $x$  if w is not null and w <> 'null'::jsonb then
    s := s || jsonb_build_array(_gc_sec('What was turned in'$x$, $x$  if d -> 'copy' ->> 'said' is not null then
    s := s || jsonb_build_array(_gc_sec('The file they work in', jsonb_build_array(_gc_row(jsonb_build_object('id', 'copy', 'title', d -> 'copy' ->> 'name', 'body', d -> 'copy' ->> 'said', 'link', d -> 'copy' ->> 'url')))));
  end if;
  if w is not null and w <> 'null'::jsonb then
    s := s || jsonb_build_array(_gc_sec('What was turned in'$x$);

-- ===========================================================================
-- 5. The server function's own steps. Never callable from a browser.
-- ===========================================================================
-- The district's own registration: public ids, and the NAMES of its secrets
create function class_copies_client(p_org uuid, p_provider text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c lms_connections; r text;
begin
  perform set_config('k12.org', p_org::text, true);
  r := _copies_closed(p_provider);
  if r is not null then return jsonb_build_object('allowed', false, 'reason', r); end if;
  select * into c from lms_connections where kind = p_provider;
  return jsonb_build_object('allowed', true, 'client_id', c.config ->> 'client_id', 'tenant_id', c.config ->> 'tenant_id', 'app_id', c.config ->> 'app_id', 'secret_names', to_jsonb(c.secret_names));
end $$;

-- A sign-in came back. It waits here until the person who began it is back in K12 Stack, so a link sent to someone else gives nobody their files.
create function copy_pick_put(p_org uuid, p_person uuid, p_provider text, p_assignment uuid, p_handle text, p_picked text, p_access_enc text, p_refresh_enc text, p_expires_at timestamptz) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  if _access_state(p_person) is not null or not exists (select 1 from people where id = p_person) or not exists (select 1 from assignments where id = p_assignment) then return jsonb_build_object('allowed', false); end if;
  insert into copy_picks (handle_sha256, person, provider, assignment, picked, access_enc, refresh_enc, expires_at)
  values (encode(sha256(convert_to(p_handle, 'UTF8')), 'hex'), p_person, p_provider, p_assignment, p_picked, p_access_enc, p_refresh_enc, p_expires_at);
  return jsonb_build_object('allowed', true);
end $$;
create function copy_pick_take(p_org uuid, p_person uuid, p_handle text) returns jsonb language plpgsql security definer set search_path = public as $$
declare k copy_picks;
begin
  perform set_config('k12.org', p_org::text, true);
  delete from copy_picks where handle_sha256 = encode(sha256(convert_to(coalesce(p_handle, ''), 'UTF8')), 'hex') returning * into k;
  if k.person is null then return jsonb_build_object('allowed', false); end if;
  if k.person <> p_person or k.created_at < now() - interval '10 minutes' then                 -- someone else came back, or too late: keep nothing, and end it at the service
    if k.provider = 'google_files' then insert into connection_revocations (provider, token_enc) values (k.provider, coalesce(k.refresh_enc, k.access_enc)); end if;
    return jsonb_build_object('allowed', false);
  end if;
  return jsonb_build_object('allowed', true, 'domain', nullif(lower(split_part((select email from people where id = p_person), '@', 2)), ''), 'provider', k.provider, 'assignment', k.assignment, 'picked', k.picked, 'access_enc', k.access_enc, 'refresh_enc', k.refresh_enc, 'expires_at', k.expires_at);
end $$;

-- The next few things to do for one set, each held for four minutes, longer than any call may take, so nobody does it twice. One caller at a time chooses.
create function class_copies_claim(p_org uuid, p_copy uuid, p_most int default 4) returns jsonb language plpgsql security definer set search_path = public as $$
declare c class_copies; a assignments; r text; jobs jsonb := '[]'; i class_copy_items; x record; names boolean; hold timestamptz := clock_timestamp() + interval '4 minutes'; most int := least(greatest(coalesce(p_most, 4), 1), 10); st students;
begin
  perform set_config('k12.org', p_org::text, true);
  perform pg_advisory_xact_lock(hashtextextended('copies/' || p_copy, 0));
  select * into c from class_copies where id = p_copy; select * into a from assignments where id = c.assignment;
  if c.id is null then return jsonb_build_object('allowed', false, 'why', 'gone'); end if;
  r := _copies_closed(c.provider);
  if r is not null then update class_copy_shares z set wake = false from class_copy_items k where k.id = z.item and k.copy = c.id and z.wake; update class_copies set checked_at = now() where id = c.id; return jsonb_build_object('allowed', false, 'why', 'off'); end if;
  perform _copies_fill(c.id);
  update class_copies set checked_at = now() where id = c.id;
  names := coalesce(legal_value('ai.connectors') -> c.provider -> 'data' ? 'student_names', false);
  if c.removed_at is null and not c.paused then
    if c.folder is null then
      if (c.next_try <= now() or c.why = 'sign_in') and c.tries < 8 and (c.claimed_until is null or c.claimed_until < now()) then
        update class_copies set claimed_until = hold where id = c.id;
        jobs := jsonb_build_array(jsonb_build_object('do', 'folder', 'id', c.id));
      end if;
    else
      for i in select * from class_copy_items k where k.copy = c.id and k.state <> 'made' and k.tries < 8 and (k.next_try <= now() or k.why = 'sign_in') and (k.claimed_until is null or k.claimed_until < now())
                 and _copy_needed(k, a.id) order by k.number limit most loop
        st := null; if names and i.student is not null then select * into st from students where id = i.student; end if;
        jobs := jobs || jsonb_build_object('do', 'copy', 'id', i.id, 'number', i.number, 'again', i.begun, 'monitor_enc', i.monitor_enc, 'name', st.first_name || ' ' || st.last_name);
        update class_copy_items set claimed_until = hold, begun = true where id = i.id;
      end loop;
    end if;
  end if;
  -- Access goes on being set right while the making is paused: a turned in copy must close
  update class_copy_shares z set wake = false from class_copy_items k where k.id = z.item and k.copy = c.id and z.wake and z.access = _copy_want(k.id, z.student);
  for x in select z.*, k.file, w.want, nullif(trim(s.email), '') email from class_copy_items k join class_copy_shares z on z.item = k.id join students s on s.id = z.student cross join lateral (select _copy_want(k.id, z.student) want) w
            where k.copy = c.id and k.state = 'made' and z.access <> w.want and (z.next_try <= now() or z.why = 'sign_in') and z.tries < 40 and (z.claimed_until is null or z.claimed_until < now())
              -- Google takes one change at a time on one file
              and not exists (select 1 from class_copy_shares o where o.item = z.item and o.claimed_until > now())
            order by z.wake desc, (z.access = 'edit') desc, k.number limit greatest(most - jsonb_array_length(jobs), 1) loop
    if x.email is null and x.access = 'none' then
      update class_copy_shares set why = 'no_address', wake = false, next_try = now() + interval '6 hours' where id = x.id; continue;
    end if;
    continue when exists (select 1 from jsonb_array_elements(jobs) j where j ->> 'file' = x.file);
    jobs := jobs || jsonb_build_object('do', 'share', 'id', x.id, 'file', x.file, 'access', x.access, 'want', x.want, 'permission', x.permission, 'email', case when x.access = 'none' then x.email end);
    update class_copy_shares set claimed_until = hold where id = x.id;
  end loop;
  return jsonb_build_object('allowed', true, 'provider', c.provider, 'person', c.made_by, 'source', c.source_file, 'source_name', c.source_name, 'kind', c.kind, 'title', a.title, 'copy', c.id, 'drive', c.drive, 'folder', c.folder, 'jobs', jobs);
end $$;

-- What came of one of them. p_why: a short code (_copy_why); p_again false means trying by itself won't help.
create function class_copies_done(p_org uuid, p_do text, p_id uuid, p_result jsonb default '{}', p_why text default null, p_again boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare w interval;
begin
  perform set_config('k12.org', p_org::text, true);
  if p_do = 'folder' then
    if p_why is null then update class_copies set folder = coalesce(folder, p_result ->> 'folder'), drive = coalesce(drive, p_result ->> 'drive'), folder_url = coalesce(folder_url, p_result ->> 'url'), claimed_until = null, tries = 0, why = null where id = p_id and p_result ->> 'folder' is not null;
    else update class_copies set claimed_until = null, why = p_why, tries = case when p_why = 'sign_in' then tries when p_again then tries + 1 else 8 end, next_try = now() + make_interval(mins => least(power(2, tries)::int, 240)) where id = p_id; end if;
  elsif p_do = 'copy' then
    if p_why = 'gone' and exists (select 1 from class_copy_items where id = p_id and state <> 'made' and tries = 0) then
      -- Either the teacher's file or the folder was deleted. The folder is looked for, or made, once more; if it is the file, the next try says so.
      update class_copy_items set claimed_until = null, why = p_why, monitor_enc = null, state = 'waiting', tries = 1, next_try = now() where id = p_id;
      update class_copies set folder = null, folder_url = null, drive = null, claimed_until = null, tries = 0, next_try = now() where id = (select copy from class_copy_items where id = p_id);
    elsif p_why is not null then update class_copy_items set claimed_until = null, why = p_why, monitor_enc = null, state = case when state = 'made' then state else 'waiting' end, tries = case when p_why = 'sign_in' then tries when p_again then tries + 1 else 8 end, next_try = now() + make_interval(mins => least(power(2, tries)::int, 240)) where id = p_id;
    elsif p_result ->> 'monitor_enc' is not null then update class_copy_items set claimed_until = null, state = 'copying', monitor_enc = p_result ->> 'monitor_enc', next_try = now() + interval '5 seconds' where id = p_id and state <> 'made';
    elsif coalesce(p_result ->> 'url', '') ~* '^https://' and _cloud_host_ok((select provider from class_copies c join class_copy_items i on i.copy = c.id where i.id = p_id), p_result ->> 'url') and p_result ->> 'file' is not null then
      update class_copy_items set state = 'made', file = p_result ->> 'file', url = p_result ->> 'url', monitor_enc = null, claimed_until = null, tries = 0, why = null, made_at = now() where id = p_id and state <> 'made';
    else return jsonb_build_object('allowed', false); end if;
  elsif p_do = 'share' then
    if p_why is null then
      update class_copy_shares set access = p_result ->> 'access', permission = coalesce(p_result ->> 'permission', permission), claimed_until = null, tries = 0, why = null, changed_at = now(), next_try = now() where id = p_id and p_result ->> 'access' in ('none', 'view', 'edit');
      update class_copy_shares z set permission = null where z.id = p_id and z.access = 'none';
      update class_copy_shares z set wake = z.access <> _copy_want(z.item, z.student) where z.id = p_id;                                     -- it changed again meanwhile
    else update class_copy_shares set claimed_until = null, why = p_why, wake = false, tries = case when p_why = 'sign_in' then tries when p_again then tries + 1 else greatest(tries, 20) + 1 end,
           next_try = now() + case when p_why = 'sign_in' then interval '10 minutes' else make_interval(mins => least(power(2, least(tries, 8))::int, 240)) end where id = p_id; end if;
  end if;
  return jsonb_build_object('allowed', true);
end $$;

-- The sets of one district with something to look at: a student who just turned in, work left over, and every set once an hour, because a due date can pass by itself
create function class_copies_due(p_org uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare out_ jsonb;
begin
  perform set_config('k12.org', p_org::text, true);
  delete from copy_picks where created_at < now() - interval '15 minutes' and provider <> 'google_files';
  with old as (delete from copy_picks where created_at < now() - interval '15 minutes' returning provider, coalesce(refresh_enc, access_enc) t) insert into connection_revocations (provider, token_enc) select provider, t from old;
  delete from connection_revocations where tries >= 12;
  select coalesce(jsonb_agg(c.id), '[]') into out_ from (select c.id from class_copies c
    where (exists (select 1 from class_copy_items i join class_copy_shares x on x.item = i.id where i.copy = c.id and (x.wake or x.why is not null and x.tries < 40) and x.next_try <= now())
        or (c.removed_at is null and not c.paused and (c.folder is null and c.tries < 8 and c.next_try <= now() or exists (select 1 from class_copy_items i where i.copy = c.id and i.state <> 'made' and i.tries < 8 and i.next_try <= now())))
        or (c.checked_at < now() - interval '1 hour' and (c.removed_at is null or c.removed_at > now() - interval '30 days')))
    order by exists (select 1 from class_copy_items i join class_copy_shares x on x.item = i.id where i.copy = c.id and x.wake) desc, c.checked_at limit 40) c;
  return jsonb_build_object('allowed', true, 'copies', out_, 'revoke', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'provider', v.provider, 'token_enc', v.token_enc)), '[]') from (select * from connection_revocations where next_try <= now() order by created_at limit 20) v));
end $$;
create function connection_revoked(p_org uuid, p_id uuid, p_ok boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  if p_ok then delete from connection_revocations where id = p_id; else update connection_revocations set tries = tries + 1, next_try = now() + make_interval(mins => least(power(2, tries)::int * 5, 720)) where id = p_id; end if;
end $$;

-- ===========================================================================
-- 6. Ending a sign-in: by the teacher, by the System Architect, or because the person left (0350). All three delete the row, and this
--    ends it at Google too. Microsoft has no address that ends one app's sign-in, so there the token is only forgotten.
-- ===========================================================================
create function _token_ended() returns trigger language plpgsql security definer set search_path = public as $$
begin insert into connection_revocations (org_id, provider, token_enc) values (old.org_id, old.provider, coalesce(old.refresh_enc, old.access_enc)); return null; end $$;
create trigger connection_token_ended after delete on connection_tokens for each row when (old.provider = 'google_files') execute function _token_ended();
-- Whoever leaves takes a half finished sign-in with them
select pg_temp.swap('_finish_departure(uuid)', $x$    delete from connection_oauth_states where person = who;$x$, $x$    delete from connection_oauth_states where person = who; delete from copy_picks where person = who;$x$);

-- Each person sees where they are signed in, beside Disconnect
select pg_temp.swap('my_connections()', $x$'open', cardinality(_connection_reasons(k, '{}')) = 0, 'reasons'$x$, $x$'signed_in', exists (select 1 from connection_tokens t where t.person = current_person_id() and t.provider = k), 'open', cardinality(_connection_reasons(k, '{}')) = 0, 'reasons'$x$);

create function file_sign_ins() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) <> 6 then return jsonb_build_object('allowed', false, 'reason', 'Only the System Architect sees who is signed in to Google and Microsoft.'); end if;
  return jsonb_build_object('allowed', true, 'people', (select coalesce(jsonb_agg(jsonb_build_object('person', p.id, 'name', p.full_name, 'provider', t.provider, 'since', t.updated_at,
      'sets', (select count(*) from class_copies c where c.made_by = p.id and c.provider = t.provider and c.removed_at is null)) order by p.full_name, t.provider), '[]') from connection_tokens t join people p on p.id = t.person where t.provider in ('google_files', 'microsoft_files')));
end $$;
create function end_file_sign_in(p_person uuid, p_provider text) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if coalesce(current_level(), 0) <> 6 then return refuse('core.connection.sign_out', 'Only the System Architect ends someone else''s sign-in.', p_person::text); end if;
  if coalesce(p_provider, '') not in ('google_files', 'microsoft_files') then return jsonb_build_object('allowed', false, 'reason', 'Choose Google or Microsoft.'); end if;
  delete from connection_tokens where provider = p_provider and person = p_person; get diagnostics n = row_count;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'They aren''t signed in there.'); end if;
  perform write_audit('core.connection.sign_out', 'Allowed', format('%s %s', p_provider, p_person));
  return jsonb_build_object('allowed', true, 'ended', n);
end $$;

-- ===========================================================================
-- 7. Who may call what, and the run every five minutes
-- ===========================================================================
revoke all on function _copies_closed(text), _copies_can_be(assignments), _copy_item(uuid, uuid), _copy_want(uuid, uuid), _copies_fill(uuid), _copy_wake(), _copy_look(), _copy_why(text, text), _copies_left(uuid), _copy_needed(class_copy_items, uuid), _copies_stopped(class_copies), _copies_sent(text), _copy_json(assignments, uuid, text),
  _copy_links(jsonb, text, boolean), _with_copy(jsonb, uuid, uuid), _token_ended() from public, anon, authenticated;
revoke all on function class_copies_state(uuid), class_copies_may(uuid, text), class_copies_start(uuid, text, jsonb), class_copies_set(uuid, text), file_sign_ins(), end_file_sign_in(uuid, text) from public, anon;
grant execute on function class_copies_state(uuid), class_copies_may(uuid, text), class_copies_start(uuid, text, jsonb), class_copies_set(uuid, text), file_sign_ins(), end_file_sign_in(uuid, text) to authenticated;
revoke all on function class_copies_client(uuid, text), copy_pick_put(uuid, uuid, text, uuid, text, text, text, text, timestamptz), copy_pick_take(uuid, uuid, text), class_copies_claim(uuid, uuid, int), class_copies_done(uuid, text, uuid, jsonb, text, boolean),
  class_copies_due(uuid), connection_revoked(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function class_copies_client(uuid, text), copy_pick_put(uuid, uuid, text, uuid, text, text, text, text, timestamptz), copy_pick_take(uuid, uuid, text), class_copies_claim(uuid, uuid, int), class_copies_done(uuid, text, uuid, jsonb, text, boolean),
  class_copies_due(uuid), connection_revoked(uuid, uuid, boolean) to service_role;
grant select (id, status, kind) on organizations to service_role;     -- it lists the districts, then works inside one at a time (0331)
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    perform cron.schedule('class-copies', '*/5 * * * *', $c$
      select net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/class-copies/scheduled', body := '{}'::jsonb, headers := public._kick_headers(), timeout_milliseconds := 10000)
       where exists (select 1 from public.class_copies where removed_at is null or removed_at > now() - interval '30 days') or exists (select 1 from public.connection_revocations);
    $c$);
  end if;
end $$;

select _hand_functions_to_app();
