-- 0551: a parent and their child's teacher can write to each other (docs/work-orders/2026-12-23-families-and-students.md).
-- Module `learning`. One conversation for each parent, child and teacher.
--
-- Who may write to whom is asked again at the database each time a message is sent or read, never remembered:
--   - the parent: a verified parent whose rights to consult the school and to be told things are both open (0073), so a court order
--     or the 18th birthday closes it at once; or family the parent invited with the Messages box ticked;
--   - the teacher: someone who teaches one of that child's classes today. Aides and substitutes are not included.
-- Students can't write to staff here, on purpose (docs/design/lms.md). Neither can staff write to a student.
-- Two parents never see each other's conversations, and nothing here shows a parent's address, phone or email.
-- Messages are encrypted at rest, are never edited or deleted, and are kept. How long: UNVERIFIED — LEGAL REVIEW REQUIRED.
-- A campus leader can open a conversation at their own campus. Each opening is logged, and both sides are told it can happen.
-- A notice, to a teacher or a parent, says only that something is waiting: no name, no grade, no words from the message.

insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('family_messages_open', 'true', 'District choice.', 'Parent portal', 'Parents and teachers may write to each other', 'boolean', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create table family_threads (
  id uuid primary key default gen_random_uuid(), student uuid not null references students(id), guardian uuid not null references guardians(id), person uuid not null references people(id),
  created_at timestamptz not null default now(), last_at timestamptz not null default now(), last_from text check (last_from in ('family', 'staff')),
  family_read_at timestamptz, staff_read_at timestamptz,
  paused_at timestamptz, paused_by uuid references people(id), paused_why_enc bytea
);
create table family_messages (
  id uuid primary key default gen_random_uuid(), thread uuid not null references family_threads(id), sent_from text not null check (sent_from in ('family', 'staff')),
  guardian uuid references guardians(id), person uuid references people(id), body_enc bytea not null, mark text not null, sent_at timestamptz not null default clock_timestamp(),
  check ((sent_from = 'family') = (guardian is not null)), check ((sent_from = 'staff') = (person is not null))
);
select _org_table('family_threads'); select _org_table('family_messages');
select _legal_hold_guard_on('family_threads'); select _legal_hold_guard_on('family_messages');
revoke all on family_threads, family_messages from public, anon, authenticated;
create unique index on family_threads (org_id, student, guardian, person);
create index on family_threads (org_id, person, last_at desc);
create index on family_messages (thread, sent_at);
create unique index on family_messages (org_id, mark);
comment on table family_messages is 'Never changed after it is sent (trigger). Read only through server functions; there is no read policy for staff or families.';

create function _family_message_keep() returns trigger language plpgsql set search_path to 'public' as $$
begin raise exception 'A message to or from a family is kept as it was sent.'; end $$;
create trigger family_message_keep before update on family_messages for each row execute function _family_message_keep();

create function _family_words(p_enc bytea) returns text language sql stable security definer set search_path to 'public' as $$
  select case when p_enc is null then null else extensions.pgp_sym_decrypt(p_enc, _sis_key()) end
$$;
create function _family_messages_open() returns boolean language sql stable security definer set search_path to 'public' as $$
  select coalesce((select (value #>> '{}')::boolean from settings where key = 'family_messages_open'), true)
$$;

-- May this parent, or family the parent invited, talk with the school about this child today?
create function _family_may_talk(p_student uuid, p_guardian uuid) returns boolean language plpgsql stable security definer set search_path to 'public' as $$
declare p jsonb; g family_access_grants; st students;
begin
  select * into st from students where id = p_student;
  if st.id is null or st.status <> 'enrolled' or p_guardian is null then return false; end if;
  if exists (select 1 from student_guardians where student = p_student and guardian = p_guardian and active) then
    p := _parent_permissions(p_student, p_guardian) -> 'permissions';
    return coalesce((p -> _area_category('messages') ->> 'access')::boolean, false) and coalesce((p -> 'receive_information' ->> 'access')::boolean, false);
  end if;
  select * into g from family_access_grants where student = p_student and guardian = p_guardian and active order by created_at desc limit 1;
  return g.id is not null and 'messages' = any (g.scopes) and not (_age_on(st.birth_date) >= 18 and g.student_confirmed_at is null)
     and not exists (select 1 from student_restricted_contacts c join guardians x on lower(x.email) = c.email where c.student = p_student and c.active and x.id = p_guardian);
end $$;

-- The people who teach this child today, with the classes
create function _teachers_of(p_student uuid) returns table (person uuid, name text, classes text) language sql stable security definer set search_path to 'public' as $$
  select p.id, p.full_name, string_agg(distinct c.name, ', ' order by c.name)
    from class_enrollments e join classes c on c.id = e.class and c.status = 'active'
    join class_staff s on s.class = c.id and s.role in ('teacher', 'co_teacher') and s.starts_on <= _access_today() and (s.ends_on is null or s.ends_on >= _access_today())
    join people p on p.id = s.person and p.active and _access_state(p.id) is null
   where e.student = p_student and (e.ends_on is null or e.ends_on >= _access_today())
   group by p.id, p.full_name
$$;

-- A parent's home address, phone or email that the campus keeps private must not reach the other parent through a message
create function _family_message_leaks(p_student uuid, p_guardian uuid, p_body text) returns boolean language sql stable security definer set search_path to 'public' as $$
  select exists (select 1 from student_guardians sg join guardians g on g.id = sg.guardian
    where sg.student = p_student and sg.address_confidential and g.id is distinct from p_guardian
      and ((length(trim(split_part(coalesce(g.address, ''), ',', 1))) >= 5 and position(lower(trim(split_part(g.address, ',', 1))) in lower(p_body)) > 0)
        or (coalesce(g.email, '') <> '' and position(lower(g.email) in lower(p_body)) > 0)
        or (length(regexp_replace(coalesce(g.phone, ''), '\D', '', 'g')) >= 7 and position(right(regexp_replace(g.phone, '\D', '', 'g'), 7) in regexp_replace(p_body, '\D', '', 'g')) > 0)))
$$;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link)
  values ('learning.family_message', 'learning', 'A family wrote to you', false, '{inapp,email}', 'A family wrote to you', 'Open Family messages to read it and write back.', '#/learning/family-messages')
on conflict (topic) do nothing;

-- One notice for a run of messages, not one for each
create function _family_message_notice(p_thread uuid, p_from text) returns void language plpgsql security definer set search_path to 'public' as $$
declare t family_threads; g guardians;
begin
  select * into t from family_threads where id = p_thread;
  if (select count(*) from family_messages m where m.thread = t.id and m.sent_from = p_from
       and m.sent_at > coalesce(case p_from when 'family' then t.staff_read_at else t.family_read_at end, '-infinity')) <> 1 then return; end if;
  if p_from = 'family' then perform notify(t.person, 'learning.family_message', '{}');
  else
    select * into g from guardians where id = t.guardian;
    perform _queue_email('family_message', null, g.email, g.full_name, 'You have a message from school', 'A teacher wrote to you. Sign in to read it and write back.', _portal_link('family'), 'Read it');
  end if;
end $$;

create function write_to_teacher(p_student uuid, p_person uuid, p_body text, p_mark text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_guardian_id(); t family_threads; b text := nullif(trim(coalesce(p_body, '')), ''); mk text := nullif(trim(coalesce(p_mark, '')), ''); m family_messages;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to the family portal.'); end if;
  if mk is null or length(mk) > 80 then return jsonb_build_object('allowed', false, 'reason', 'Open the screen again and send it from there.'); end if;
  if not _family_messages_open() then return jsonb_build_object('allowed', false, 'reason', 'Your district has turned messages off. Contact the campus office.'); end if;
  if not _family_may_talk(p_student, me) then
    return refuse('learning.family_message.send', 'Messages aren''t open to you for this student. Contact the campus office.', format('guardian %s, student %s', me, p_student)); end if;
  if not exists (select 1 from _teachers_of(p_student) x where x.person = p_person) then
    return refuse('learning.family_message.send', 'You can write to the people who teach your child now. This person doesn''t.', format('guardian %s, student %s', me, p_student)); end if;
  if b is null then return jsonb_build_object('allowed', false, 'reason', 'Write your message first.'); end if;
  if length(b) > 4000 then return jsonb_build_object('allowed', false, 'reason', 'That is too long for a message. Keep it under 4,000 letters, or ask for a call.'); end if;
  select * into m from family_messages where mark = 'f:' || me || ':' || mk;
  if m.id is not null then return jsonb_build_object('allowed', true, 'thread', m.thread, 'again', true); end if;
  if (select count(*) from family_messages where guardian = me and sent_at > now() - interval '1 day') >= 40 then
    return jsonb_build_object('allowed', false, 'reason', 'You have sent a lot of messages today. Call the campus office if it can''t wait.'); end if;
  insert into family_threads (student, guardian, person) values (p_student, me, p_person) on conflict (org_id, student, guardian, person) do nothing;
  select * into t from family_threads where student = p_student and guardian = me and person = p_person for update;
  if t.paused_at is not null then return jsonb_build_object('allowed', false, 'reason', 'The campus office paused this conversation. Please call the campus.'); end if;
  insert into family_messages (thread, sent_from, guardian, body_enc, mark) values (t.id, 'family', me, sis_encrypt(b), 'f:' || me || ':' || mk);
  perform _family_message_notice(t.id, 'family');
  update family_threads set last_at = clock_timestamp(), last_from = 'family', family_read_at = clock_timestamp() where id = t.id;
  perform write_audit('learning.family_message.send', 'Allowed', format('guardian %s to a teacher, conversation %s', me, t.id));
  return jsonb_build_object('allowed', true, 'thread', t.id);
end $$;

create function write_to_family(p_student uuid, p_guardian uuid, p_body text, p_mark text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); t family_threads; b text := nullif(trim(coalesce(p_body, '')), ''); mk text := nullif(trim(coalesce(p_mark, '')), ''); m family_messages;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if mk is null or length(mk) > 80 then return jsonb_build_object('allowed', false, 'reason', 'Open the screen again and send it from there.'); end if;
  if not _family_messages_open() then return jsonb_build_object('allowed', false, 'reason', 'Your district has turned family messages off.'); end if;
  if not exists (select 1 from _teachers_of(p_student) x where x.person = me) then
    return refuse('learning.family_message.send', 'You can write to the families of students you teach now.', format('student %s', p_student)); end if;
  if not _family_may_talk(p_student, p_guardian) then
    return refuse('learning.family_message.send', 'The campus office handles messages to this person. Ask the office before you write.', format('student %s', p_student)); end if;
  if b is null then return jsonb_build_object('allowed', false, 'reason', 'Write your message first.'); end if;
  if length(b) > 4000 then return jsonb_build_object('allowed', false, 'reason', 'That is too long for a message. Keep it under 4,000 letters, or offer a call.'); end if;
  if _family_message_leaks(p_student, p_guardian, b) then
    return refuse('learning.family_message.send', 'Your message has an address, a phone number or an email that the campus keeps private. Take it out and send it again.', format('student %s', p_student)); end if;
  select * into m from family_messages where mark = 's:' || me || ':' || mk;
  if m.id is not null then return jsonb_build_object('allowed', true, 'thread', m.thread, 'again', true); end if;
  insert into family_threads (student, guardian, person) values (p_student, p_guardian, me) on conflict (org_id, student, guardian, person) do nothing;
  select * into t from family_threads where student = p_student and guardian = p_guardian and person = me for update;
  if t.paused_at is not null then return jsonb_build_object('allowed', false, 'reason', 'A campus leader paused this conversation. Talk with them first.'); end if;
  insert into family_messages (thread, sent_from, person, body_enc, mark) values (t.id, 'staff', me, sis_encrypt(b), 's:' || me || ':' || mk);
  perform _family_message_notice(t.id, 'staff');
  update family_threads set last_at = clock_timestamp(), last_from = 'staff', staff_read_at = clock_timestamp() where id = t.id;
  perform write_audit('learning.family_message.send', 'Allowed', format('teacher to a family, conversation %s', t.id));
  return jsonb_build_object('allowed', true, 'thread', t.id);
end $$;

create function _family_thread_leader(p_student uuid) returns boolean language sql stable security definer set search_path to 'public' as $$
  select has_capability(current_person_id(), 'learning.campus.view') and exists (select 1 from students s, _campus_leaders(s.campus) l where s.id = p_student and l = current_person_id())
$$;

create function pause_family_thread(p_thread uuid, p_why text default null, p_pause boolean default true) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare t family_threads;
begin
  select * into t from family_threads where id = p_thread for update;
  if t.id is null or not _family_thread_leader(t.student) or t.person = current_person_id() then
    return refuse('learning.family_message.pause', 'A campus leader pauses a conversation at their own campus, and not one of their own.', p_thread::text); end if;
  if p_pause and nullif(trim(coalesce(p_why, '')), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say why. It is kept with the conversation.'); end if;
  update family_threads set paused_at = case when p_pause then now() end, paused_by = case when p_pause then current_person_id() end,
         paused_why_enc = case when p_pause then sis_encrypt(trim(p_why)) end where id = t.id;
  perform write_audit('learning.family_message.pause', 'Allowed', format('%s conversation %s', case when p_pause then 'paused' else 'opened again' end, t.id));
  return jsonb_build_object('allowed', true);
end $$;

-- The messages in one conversation, as rows. p_side is who is looking.
create function _family_thread_rows(p_thread uuid, p_side text) returns jsonb language sql stable security definer set search_path to 'public' as $$
  select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', m.id, 'title', case when m.sent_from = p_side then 'You' when m.sent_from = 'family' then g.full_name else p.full_name end,
           'detail', _gc_when(m.sent_at), 'body', _family_words(m.body_enc),
           'status', case when m.sent_from <> p_side and m.sent_at > coalesce(case p_side when 'family' then t.family_read_at when 'staff' then t.staff_read_at end, '-infinity') and p_side <> 'leader' then 'New' end)) order by m.sent_at desc), '[]')
    from (select * from family_messages where thread = p_thread order by sent_at desc limit 200) m join family_threads t on t.id = m.thread
    left join guardians g on g.id = m.guardian left join people p on p.id = m.person
$$;

-- ================================================================== the staff screen: Family messages
create function learning_family_messages_screen(p_args jsonb) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); teach boolean := has_capability(me, 'learning.class.teach'); t family_threads; r text := p_args ->> 'ref'; s students; g guardians; who jsonb; mine jsonb; camp jsonb; n int; rows jsonb; lead boolean; opts jsonb; tch text;
begin
  if me is null then return null; end if;
  if r is not null then
    select * into t from family_threads where id::text = r;
    if t.id is null then return null; end if;
    lead := t.person <> me and _family_thread_leader(t.student);
    if not lead and not (t.person = me and exists (select 1 from _teachers_of(t.student) x where x.person = me)) then return null; end if;
    select * into s from students where id = t.student; select * into g from guardians where id = t.guardian; select full_name into tch from people where id = t.person;
    rows := _family_thread_rows(t.id, case when lead then 'leader' else 'staff' end);
    if lead then perform write_audit('learning.family_message.review', 'Allowed', format('conversation %s', t.id));
    else update family_threads set staff_read_at = clock_timestamp() where id = t.id; end if;
    return jsonb_build_object('title', case when lead then format('%s and %s', tch, g.full_name) else g.full_name end,
      'intro', format('About %s %s, grade %s.', s.first_name, s.last_name, s.grade), 'private', true,
      'note', case when t.paused_at is not null then 'A campus leader paused this conversation' || case when lead then ': ' || _family_words(t.paused_why_enc) else '. Talk with them before you write.' end
                   when not lead and not _family_may_talk(t.student, t.guardian) then 'This person can''t get messages about this student now. The campus office can tell you what to do.'
                   when lead then 'Your opening of this conversation is logged.' end,
      'back', jsonb_build_object('label', 'All conversations'),
      'tiles', '[]'::jsonb,
      'actions', case when lead and t.paused_at is null then jsonb_build_array(_gc_a('pause', 'Pause this conversation', 'pause_family_thread', jsonb_build_object('p_thread', t.id), jsonb_build_array(_gc_f('p_why', 'Why', 'long', true)), '{"intro":"Neither side can write until you open it again. What was written stays.","done":"Paused.","style":"destructive"}'))
                      when lead then jsonb_build_array(_gc_a('open', 'Open it again', 'pause_family_thread', jsonb_build_object('p_thread', t.id, 'p_pause', false), '[]', '{"confirm":"Let both sides write again?","done":"Open again."}'))
                      when t.paused_at is null and _family_may_talk(t.student, t.guardian) and _family_messages_open() then jsonb_build_array(_gc_a('reply', 'Write back', 'write_to_family', jsonb_build_object('p_student', t.student, 'p_guardian', t.guardian, 'p_mark', '{new}'),
                             jsonb_build_array(_gc_f('p_body', 'Message', 'long', true, null, '{"help":"Leave out home addresses, phone numbers and anything another parent told you."}')), '{"submit":"Send","done":"Sent.","style":"primary"}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('Newest first', rows, 'Nothing written yet.', '{"read":true,"footer":"This stays with the school. Your campus leaders can read it."}')));
  end if;
  if teach then
    select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.gname, 'detail', format('About %s %s · %s', z.first_name, z.last_name, _gc_when(z.last_at)),
             'status', case when z.fresh > 0 then format('%s new', z.fresh) when z.last_from = 'family' then 'Not answered' end, 'tone', case when z.fresh > 0 then 'warn' end,
             'open', jsonb_build_object('screen', 'Family messages', 'ref', z.id))) order by (z.fresh > 0) desc, z.last_at desc), '[]'), count(*) filter (where z.fresh > 0)
      into mine, n
      from (select f.id, f.last_at, f.last_from, st.first_name, st.last_name, gu.full_name gname,
                   (select count(*) from family_messages m where m.thread = f.id and m.sent_from = 'family' and m.sent_at > coalesce(f.staff_read_at, '-infinity')) fresh
              from family_threads f join students st on st.id = f.student join guardians gu on gu.id = f.guardian
             where f.person = me and exists (select 1 from _teachers_of(f.student) x where x.person = me) order by f.last_at desc limit 200) z;
    select jsonb_agg(jsonb_build_object('value', z.sid || ':' || z.gid, 'label', format('%s, about %s %s', z.gname, z.first_name, z.last_name)) order by z.last_name, z.first_name, z.gname) into opts
      from (select distinct st.id sid, gu.id gid, gu.full_name gname, st.first_name, st.last_name
              from _classes_of(me) c join class_enrollments e on e.class = c and (e.ends_on is null or e.ends_on >= _access_today()) join students st on st.id = e.student and st.status = 'enrolled'
              join student_guardians sg on sg.student = st.id and sg.active and sg.identity_verified join guardians gu on gu.id = sg.guardian
             where _family_may_talk(st.id, gu.id) and exists (select 1 from _teachers_of(st.id) x where x.person = me)) z;
  end if;
  if has_capability(me, 'learning.campus.view') then
    select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', format('%s and %s', z.tname, z.gname), 'detail', format('About %s %s · %s', z.first_name, z.last_name, _gc_when(z.last_at)),
             'value', _n_words(z.n, 'message', 'messages'), 'status', case when z.paused_at is not null then 'Paused' end, 'open', jsonb_build_object('screen', 'Family messages', 'ref', z.id))) order by z.last_at desc) into camp
      from (select f.id, f.last_at, f.paused_at, st.first_name, st.last_name, gu.full_name gname, p.full_name tname, (select count(*) from family_messages m where m.thread = f.id) n
              from family_threads f join students st on st.id = f.student join guardians gu on gu.id = f.guardian join people p on p.id = f.person
             where f.person <> me and exists (select 1 from _campus_leaders(st.campus) l where l = me) order by f.last_at desc limit 200) z;
  end if;
  return jsonb_build_object('intro', case when teach then 'Write to the families of the students you teach, and read what they send you.' else 'What families and teachers at your campus have written to each other.' end,
    'note', case when not _family_messages_open() then 'Your district has turned family messages off. You can read what was written before.' end, 'private', true,
    'tiles', case when teach then jsonb_build_array(_gc_tile('Waiting for you', n::text, case when n > 0 then 'warn' else 'ok' end)) else '[]'::jsonb end,
    'actions', case when teach and opts is not null and _family_messages_open() then jsonb_build_array(_gc_a('write', 'Write to a family', 'write_to_a_family', '{"p_mark":"{new}"}',
        jsonb_build_array(_gc_f('p_who', 'Who', 'choice', true, null, jsonb_build_object('options', opts, 'help', 'Each parent has a conversation of their own. They can''t see each other''s.')),
          _gc_f('p_body', 'Message', 'long', true, null, '{"help":"Leave out home addresses, phone numbers and anything another parent told you."}')), '{"submit":"Send","done":"Sent.","style":"primary"}')) else '[]'::jsonb end,
    'sections', case when teach then jsonb_build_array(_gc_sec('Your conversations', mine, 'No family has written to you yet.')) else '[]'::jsonb end
      || case when has_capability(me, 'learning.campus.view') then jsonb_build_array(_gc_sec('At your campus', camp, 'No conversations at your campus.', '{"footer":"Open one only when your work needs it. Each opening is logged."}')) else '[]'::jsonb end);
end $$;

-- The same send, for a form that offers one list of people
create function write_to_a_family(p_who text, p_body text, p_mark text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if coalesce(p_who, '') !~ '^[0-9a-f-]{36}:[0-9a-f-]{36}$' then return jsonb_build_object('allowed', false, 'reason', 'Choose who it is for.'); end if;
  return write_to_family(split_part(p_who, ':', 1)::uuid, split_part(p_who, ':', 2)::uuid, p_body, p_mark);
end $$;

create function learning_family_message_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language plpgsql stable security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); n int; d date;
begin
  if me is null or not has_capability(me, 'learning.class.teach') then return; end if;
  select count(*), (min(z.since) at time zone _tz())::date into n, d from (select min(m.sent_at) since from family_threads f join family_messages m on m.thread = f.id and m.sent_from = 'family' and m.sent_at > coalesce(f.staff_read_at, '-infinity')
     where f.person = me and exists (select 1 from _teachers_of(f.student) x where x.person = me) group by f.id) z;
  if n > 0 then return query select 'family-messages', case when n = 1 then 'A family wrote to you' else format('%s families wrote to you', n) end, format('Waiting since %s. Open Family messages to read and write back.', to_char(d, 'FMMon FMDD')), null::date, '#/learning/family-messages'; end if;
end $$;

-- The re-encrypt (0212) knows the sealed columns, these and 0552's, beside every one it already has
do $$
declare was text := pg_get_functiondef('_sis_encrypted_columns()'::regprocedure); now text;
begin
  now := replace(was, $x$('ai_internal_servers', 'key_cipher')$x$, $x$('ai_internal_servers', 'key_cipher'), ('family_messages', 'body_enc'), ('family_threads', 'paused_why_enc'), ('student_charges', 'closed_why_enc')$x$);
  if now = was then raise exception 'the re-encrypt list was not found'; end if;
  execute now;
end $$;

select _register_provider('screen', 'learning.family_messages', 'learning', 'learning_family_messages_screen(jsonb)', 'learning/Family messages');
select _register_provider('todo', 'learning.family_messages', 'learning', 'learning_family_message_todo(jsonb)', 'Messages from families');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Family messages', array['cap:learning.class.teach', 'cap:learning.campus.view']::text[]);
select _register_app_screen('learning', 'Family messages', 'Teaching and Learning', 'Family messages', 'bubble.left.and.bubble.right', '_app_menu_may(text,text)', 18);
select _hand_functions_to_app();
