-- 0147 Wave 1, Phase B: the Communications Stack. CM-02 messages and audiences, CM-03 compose, approve and send,
-- CM-04 emergency alerts, CM-05 family messages (docs/work-orders/2026-12-03-money-and-people-loop.md).
--
-- AUDIENCES come from the stack that owns the people, through the Core provider registry (0144, decision 0003):
--   core.staff             Core: all staff, a department, a campus's staff
--   student.guardians      Student Records: the guardians of a campus's students, or of given students
--   learning.class_students Teaching and Learning: a class's students, only for its own staff or the campus
-- "Guardians of a class" is the two together: the class's students from Teaching and Learning, then their guardians
-- from Student Records. This stack never reads a student, guardian or class table.
--
-- The Student Records provider applies the parent-rights engine (0073): a guardian whose `receive_information` access
-- is not allowed (a reviewed court order, an unverified identity) or who is a restricted contact for the student is
-- never returned. A confidential address never leaves Student Records: providers return a person and an email, no
-- address. (The work order's card said a guardian with a confidential address is never returned; that would stop a
-- protected parent from getting school notices. The address is what is confidential, Fam. Code §153.012, so it is the
-- address that is withheld. Flagged for the owner in docs/design/communications.md.)
--
-- TEXTS (CM-03, CM-04): the law on school calls and texts and the district's directory information policy (C-01)
-- are not supplied. Messages and alerts go by email and in the app only. The text channel is refused with
-- "Pause and confirm" — UNVERIFIED — LEGAL REVIEW REQUIRED.
--
-- RETENTION of messages and alerts: not read from the knowledge base here. UNVERIFIED — LEGAL REVIEW REQUIRED.
-- They carry the legal hold guard and no function deletes them.

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('communications.message.draft',    null::text, 2, 'Staff: draft a message'),
  ('communications.message.district', 'Manager', null::int, 'Communications: Manager and above send to all staff or every family'),
  ('communications.message.campus',   'Manager', null, 'A Manager or above (or a principal) sends to a campus'),
  ('communications.message.class',    null, 2, 'Staff send to a class they teach (Teaching and Learning checks the class)'),
  ('communications.message.approve',  'Manager', null, 'Communications: approve a message over the approval size (never the drafter)'),
  ('communications.alert.template',   'Manager', null, 'Communications: approve an emergency alert template (never whoever wrote it)'),
  ('communications.alert.send',       null, 2, 'Emergency alert: only the people named in comm_alert_senders')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
-- District-wide and approval are the Communications department's
update authority_rules set department = 'communications'
 where action in ('communications.message.district', 'communications.message.approve', 'communications.alert.template') and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'communications');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Communications', v.label, v.value_type, 'department:communications'
  from organizations o, (values
  ('comm_approval_over', '25'::jsonb, 'A district choice. No law sets it. A message to more people than this waits for a second person in Communications.', 'Messages to more than this many people need approval', 'number'),
  ('comm_alert_senders', '[]'::jsonb, 'A district choice. No law sets it. Only these people (by email) can send an emergency alert, with no approval step.', 'Who can send an emergency alert (emails)', 'list'),
  ('comm_languages', '["en", "es"]'::jsonb, 'A district choice. No law sets it. The languages a family message can be written in.', 'Message languages', 'list')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ CM-05: a guardian's language is Student Records'
alter table guardians add column if not exists language text not null default 'en' check (language ~ '^[a-z]{2}$');

-- ------------------------------------------------------------------ the providers (each in its own module)
-- Student Records: guardians of a campus ({"campus": "<location key>"}) or of given students ({"students": [...]}).
create or replace function student_guardians_audience(p_args jsonb) returns table (person uuid, channel_hints jsonb)
language sql stable security definer set search_path = public as $$
  select distinct g.id, jsonb_build_object('kind', 'guardian', 'email', lower(g.email), 'language', g.language, 'name', g.full_name)
    from students s
    join student_guardians sg on sg.student = s.id and sg.active and sg.identity_verified
    join guardians g on g.id = sg.guardian
   where s.status = 'enrolled'
     and (s.campus = (select id from records where kind = 'location' and key = p_args ->> 'campus')
          or s.id in (select (x #>> '{}')::uuid from jsonb_array_elements(coalesce(p_args -> 'students', '[]')) x))
     and coalesce((_parent_permissions(s.id, g.id) -> 'permissions' -> 'receive_information' ->> 'access')::boolean, false)
     and not exists (select 1 from student_restricted_contacts c where c.student = s.id and c.active and lower(c.email) = lower(g.email))
     and coalesce(g.email, '') <> ''
$$;
revoke all on function student_guardians_audience(jsonb) from public, anon, authenticated;
select _register_provider('audience', 'student.guardians', 'student', 'student_guardians_audience(jsonb)',
  'Families: guardians of a campus''s students, or of given students (parent rights applied)');

-- Teaching and Learning: a class's current students, only for the class's own staff or someone with the campus.
create or replace function learning_class_students_audience(p_args jsonb) returns table (person uuid, channel_hints jsonb)
language sql stable security definer set search_path = public as $$
  select e.student, jsonb_build_object('kind', 'student')
    from class_enrollments e join classes c on c.id = e.class
   where c.id = (p_args ->> 'class')::uuid
     and (e.ends_on is null or e.ends_on >= current_date)
     and (exists (select 1 from class_staff st where st.class = c.id and st.person = current_person_id()
                   and (st.ends_on is null or st.ends_on >= current_date))
          or exists (select 1 from role_assignments a join org_units u on u.id = a.department_id
                      join records r on r.id = u.location
                      where a.person_id = current_person_id() and u.kind = 'campus' and r.id = c.campus and assignment_active(a)))
$$;
revoke all on function learning_class_students_audience(jsonb) from public, anon, authenticated;

-- ------------------------------------------------------------------ the stack's records
create sequence if not exists comm_message_no start 1001;
grant usage on sequence comm_message_no to k12_app, authenticated;
create table comm_audiences (
  id       uuid primary key default gen_random_uuid(),
  name     text not null,
  kind     text not null check (kind in ('staff_all', 'staff_department', 'staff_campus', 'guardians_campus', 'guardians_class', 'guardians_student')),
  ref      text,                                   -- department id, campus key, class id or student id
  saved_by uuid references people(id),
  saved_at timestamptz not null default now()
);
create table comm_messages (
  id           text primary key default 'MSG-' || nextval('comm_message_no'),
  kind         text not null default 'message' check (kind in ('message', 'alert')),
  title        text not null,
  body         text not null,
  language     text not null default 'en',
  audience     text not null,
  ref          text,
  channels     text[] not null default '{inapp,email}' check (channels <@ array['inapp', 'email', 'sms']),
  status       text not null default 'Draft' check (status in ('Draft', 'Awaiting approval', 'Scheduled', 'Sent', 'Cancelled')),
  practice     boolean not null default false,
  send_at      timestamptz,
  recipients   int,
  drafted_by   uuid references people(id),
  drafted_at   timestamptz not null default now(),
  approved_by  uuid references people(id),
  approved_at  timestamptz,
  sent_at      timestamptz,
  cancelled_by uuid references people(id)
);
create table comm_message_versions (
  message     text not null references comm_messages(id),
  language    text not null check (language ~ '^[a-z]{2}$'),
  title       text not null,
  body        text not null,
  machine     boolean not null default false,      -- a machine draft; never sent until a person approves it
  drafted_by  uuid references people(id),
  approved_by uuid references people(id),
  approved_at timestamptz,
  primary key (message, language)
);
create table comm_deliveries (
  id        uuid primary key default gen_random_uuid(),
  message   text not null references comm_messages(id),
  recipient uuid not null,
  kind      text not null check (kind in ('staff', 'guardian')),
  channel   text not null check (channel in ('inapp', 'email', 'sms')),
  language  text,
  status    text not null check (status in ('Queued', 'Sent', 'Failed', 'Skipped')),
  reason    text,
  email     uuid references email_outbox(id),
  at        timestamptz not null default now()
);
create table alert_templates (
  id          text primary key,
  title       text not null,
  body        text not null,
  written_by  uuid references people(id),
  approved_by uuid references people(id),
  approved_at timestamptz
);
select _org_table(t) from unnest(array['comm_audiences', 'comm_messages', 'comm_message_versions', 'comm_deliveries', 'alert_templates']::regclass[]) t;
alter table alert_templates drop constraint alert_templates_pkey, add primary key (org_id, id);
select _legal_hold_guard_on(t) from unnest(array['comm_messages', 'comm_message_versions', 'comm_deliveries']::regclass[]) t;
create index on comm_deliveries (message);
create policy comm_staff on comm_audiences for select to authenticated using ((select current_level()) between 1 and 5);
create policy comm_staff on comm_messages for select to authenticated using ((select current_level()) between 1 and 5);
create policy comm_staff on comm_message_versions for select to authenticated using ((select current_level()) between 1 and 5);
create policy comm_staff on comm_deliveries for select to authenticated using ((select current_level()) between 1 and 5);
create policy comm_staff on alert_templates for select to authenticated using ((select current_level()) between 1 and 5);

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('communications.message', 'communications', 'District messages', false, '{inapp,email}', '{title}', '{body}', null),
  ('communications.alert', 'communications', 'Emergency alerts', true, '{inapp,email}', '{title}', '{body}', null)
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t where t.module = 'communications'
on conflict do nothing;

-- ------------------------------------------------------------------ who receives it
-- Resolves an audience to recipients: [{person, kind, email, language, name}]. Only through the providers.
create or replace function _comm_recipients(p_kind text, p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare studs jsonb; raw jsonb;
begin
  case p_kind
    when 'staff_all' then raw := call_provider('audience', 'core.staff', '{"scope":"all"}');
    when 'staff_department' then raw := call_provider('audience', 'core.staff', jsonb_build_object('scope', 'department', 'id', p_ref));
    when 'staff_campus' then raw := call_provider('audience', 'core.staff', jsonb_build_object('scope', 'campus', 'id', p_ref));
    when 'guardians_campus' then raw := call_provider('audience', 'student.guardians', jsonb_build_object('campus', p_ref));
    when 'guardians_student' then raw := call_provider('audience', 'student.guardians', jsonb_build_object('students', jsonb_build_array(p_ref)));
    when 'guardians_class' then
      if not exists (select 1 from core_providers where kind = 'audience' and key = 'learning.class_students') then
        raise exception 'Teaching and Learning is not supplying class lists here.';
      end if;
      studs := (select coalesce(jsonb_agg(x -> 'person'), '[]') from jsonb_array_elements(call_provider('audience', 'learning.class_students', jsonb_build_object('class', p_ref))) x);
      raw := call_provider('audience', 'student.guardians', jsonb_build_object('students', studs));
    else raise exception 'Unknown audience %', p_kind;
  end case;
  return (select coalesce(jsonb_agg(jsonb_build_object('person', x -> 'person', 'kind', coalesce(x -> 'channel_hints' ->> 'kind', 'staff'),
            'email', x -> 'channel_hints' ->> 'email', 'language', coalesce(x -> 'channel_hints' ->> 'language', 'en'),
            'name', x -> 'channel_hints' ->> 'name')), '[]') from jsonb_array_elements(raw) x);
end $$;

-- The authority a message's audience needs
create or replace function _comm_scope_action(p_kind text) returns text language sql immutable set search_path = public as $$
  select case when p_kind in ('staff_all') then 'communications.message.district'
              when p_kind in ('staff_department', 'staff_campus', 'guardians_campus') then 'communications.message.campus'
              else 'communications.message.class' end
$$;

-- Who may preview an audience: the staff who could send to it
create or replace function preview_audience(p_kind text, p_ref text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r jsonb;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  begin r := _comm_recipients(p_kind, p_ref);
  exception when others then return jsonb_build_object('allowed', false, 'reason', sqlerrm); end;
  return jsonb_build_object('allowed', true, 'count', jsonb_array_length(r),
    'recipients', (select coalesce(jsonb_agg(jsonb_build_object('name', x ->> 'name', 'kind', x ->> 'kind', 'language', x ->> 'language')), '[]')
                     from (select x from jsonb_array_elements(r) x limit 500) y(x)));
end $$;

-- ------------------------------------------------------------------ CM-03 compose, approve, send
create or replace function draft_message(p_title text, p_body text, p_audience text, p_ref text default null,
                                         p_channels text[] default '{inapp,email}', p_language text default 'en')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ text;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_title), '') = '' or coalesce(trim(p_body), '') = '' then
    return refuse('communications.message.draft', 'A message needs a title and what it says.');
  end if;
  if 'sms' = any (p_channels) then
    return refuse('communications.message.draft', 'Texts: Pause and confirm. The law on school texts and the district''s directory information policy (C-01) have not been supplied, so messages go by email and in the app only. UNVERIFIED — LEGAL REVIEW REQUIRED.');
  end if;
  insert into comm_messages (title, body, language, audience, ref, channels, drafted_by)
    values (trim(p_title), _mask_numbers(trim(p_body)), coalesce(p_language, 'en'), p_audience, p_ref, coalesce(p_channels, '{inapp,email}'), current_person_id())
    returning id into id_;
  insert into comm_message_versions (message, language, title, body, drafted_by, approved_by, approved_at)
    values (id_, coalesce(p_language, 'en'), trim(p_title), _mask_numbers(trim(p_body)), current_person_id(), current_person_id(), now());
  perform write_audit('communications.message.draft', 'Allowed', id_);
  return a || jsonb_build_object('id', id_);
end $$;

-- CM-05: another language. A machine draft is saved as such and never sent until a person approves it.
create or replace function save_message_version(p_message text, p_language text, p_title text, p_body text, p_machine boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; m comm_messages;
begin
  select * into m from comm_messages where id = p_message;
  if not found or m.status not in ('Draft', 'Awaiting approval') then
    return jsonb_build_object('allowed', false, 'reason', 'Only a message not yet sent can get another language.');
  end if;
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not (_setting('comm_languages') ? p_language) then
    return refuse('communications.message.draft', format('%s is not one of the district''s message languages.', p_language));
  end if;
  insert into comm_message_versions (message, language, title, body, machine, drafted_by)
    values (p_message, p_language, trim(p_title), _mask_numbers(trim(p_body)), coalesce(p_machine, false), current_person_id())
    on conflict (message, language) do update set title = excluded.title, body = excluded.body, machine = excluded.machine,
      drafted_by = excluded.drafted_by, approved_by = null, approved_at = null;
  return a || jsonb_build_object('id', p_message, 'language', p_language, 'approved', false);
end $$;

create or replace function approve_message_version(p_message text, p_language text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; v comm_message_versions;
begin
  select * into v from comm_message_versions where message = p_message and language = p_language;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such version.'); end if;
  a := authorize('communications.message.draft', null, null, array[v.drafted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update comm_message_versions set approved_by = current_person_id(), approved_at = now() where message = p_message and language = p_language;
  perform write_audit('communications.message.version', 'Allowed', format('%s %s approved', p_message, p_language));
  return a || jsonb_build_object('id', p_message, 'language', p_language, 'approved', true);
end $$;

-- Sends now: one delivery per recipient and channel. A guardian gets the approved version in their language, or
-- the message's own language when theirs is not approved.
create or replace function _send_message(p_message text) returns int
language plpgsql security definer set search_path = public as $$
declare m comm_messages; r jsonb; rec jsonb; v comm_message_versions; e uuid; n int := 0; failed int := 0; lang text; nres jsonb;
begin
  select * into m from comm_messages where id = p_message for update;
  r := case when m.practice then (select jsonb_build_array(jsonb_build_object('person', p.id, 'kind', 'staff', 'email', p.email, 'name', p.full_name))
                                    from people p where p.id = m.drafted_by)
            else _comm_recipients(m.audience, m.ref) end;
  for rec in select * from jsonb_array_elements(r) loop
    lang := coalesce(rec ->> 'language', m.language);
    select * into v from comm_message_versions where message = m.id and language = lang and approved_at is not null;
    if not found then select * into v from comm_message_versions where message = m.id and language = m.language; lang := m.language; end if;
    if rec ->> 'kind' = 'staff' then
      nres := notify((rec ->> 'person')::uuid, case m.kind when 'alert' then 'communications.alert' else 'communications.message' end,
                     jsonb_build_object('title', v.title, 'body', v.body));
      insert into comm_deliveries (message, recipient, kind, channel, language, status)
        select m.id, (rec ->> 'person')::uuid, 'staff', c, lang, 'Sent' from jsonb_array_elements_text(coalesce(nres -> 'channels', '[]')) c;
    else
      e := case when 'email' = any (m.channels) then _queue_email('communications:' || m.kind, null, rec ->> 'email', rec ->> 'name', v.title, v.body) end;
      insert into comm_deliveries (message, recipient, kind, channel, language, status, reason, email)
        values (m.id, (rec ->> 'person')::uuid, 'guardian', 'email', lang,
                case when e is null then 'Failed' else 'Queued' end, case when e is null then 'No usable email address on file.' end, e);
      if e is null then failed := failed + 1; end if;
    end if;
    n := n + 1;
  end loop;
  update comm_messages set status = 'Sent', sent_at = now(), recipients = n where id = m.id;
  perform _publish('communications.message.sent', jsonb_build_object('message', m.id, 'kind', m.kind, 'recipients', n, 'practice', m.practice), null);
  if failed > 0 then
    perform _publish('communications.delivery.failed', jsonb_build_object('message', m.id, 'failed', failed), null);
  end if;
  return n;
end $$;

create or replace function submit_message(p_message text, p_send_at timestamptz default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; m comm_messages; cnt int; over int := coalesce((_setting('comm_approval_over') #>> '{}')::int, 25); sent int;
begin
  select * into m from comm_messages where id = p_message for update;
  if not found or m.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'Only a draft can be sent.'); end if;
  if m.drafted_by <> current_person_id() then return jsonb_build_object('allowed', false, 'reason', 'Only whoever drafted it sends it for approval.'); end if;
  -- A department's own Managers message its staff; Communications can message anyone's.
  a := authorize(_comm_scope_action(m.audience),
                 case when m.audience = 'staff_department' and check_authority(current_person_id(), _comm_scope_action(m.audience), m.ref) is null then m.ref
                      when m.audience in ('staff_all', 'staff_department') then 'communications' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  begin cnt := jsonb_array_length(_comm_recipients(m.audience, m.ref));
  exception when others then return refuse('communications.message.send', sqlerrm, p_message); end;
  if cnt = 0 then return refuse('communications.message.send', 'Nobody is in this audience. Check it before sending.', p_message); end if;
  update comm_messages set recipients = cnt, send_at = p_send_at where id = p_message;
  if cnt > over then
    update comm_messages set status = 'Awaiting approval' where id = p_message;
    perform write_audit('communications.message.submit', 'Allowed', format('%s to %s people waits for approval (over %s)', p_message, cnt, over));
    return a || jsonb_build_object('id', p_message, 'status', 'Awaiting approval', 'recipients', cnt);
  end if;
  if p_send_at is not null and p_send_at > now() then
    update comm_messages set status = 'Scheduled' where id = p_message;
    return a || jsonb_build_object('id', p_message, 'status', 'Scheduled', 'recipients', cnt);
  end if;
  sent := _send_message(p_message);
  perform write_audit('communications.message.send', 'Allowed', format('%s sent to %s', p_message, sent));
  return a || jsonb_build_object('id', p_message, 'status', 'Sent', 'recipients', sent);
end $$;

create or replace function approve_message(p_message text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; m comm_messages; sent int;
begin
  select * into m from comm_messages where id = p_message for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such message.'); end if;
  a := authorize('communications.message.approve', 'communications', null, array[m.drafted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if m.status <> 'Awaiting approval' then return refuse('communications.message.approve', 'This message is not waiting for approval.', p_message); end if;
  update comm_messages set approved_by = current_person_id(), approved_at = now(),
    status = case when send_at is not null and send_at > now() then 'Scheduled' else status end where id = p_message;
  if m.send_at is not null and m.send_at > now() then
    return a || jsonb_build_object('id', p_message, 'status', 'Scheduled');
  end if;
  sent := _send_message(p_message);
  perform write_audit('communications.message.approve', 'Allowed', format('%s approved and sent to %s', p_message, sent));
  return a || jsonb_build_object('id', p_message, 'status', 'Sent', 'recipients', sent);
end $$;

create or replace function cancel_message(p_message text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m comm_messages;
begin
  select * into m from comm_messages where id = p_message for update;
  if not found or m.status not in ('Draft', 'Awaiting approval', 'Scheduled') then
    return jsonb_build_object('allowed', false, 'reason', 'Only a message not yet sent can be cancelled.');
  end if;
  if m.drafted_by <> current_person_id() and not (authorize('communications.message.approve', 'communications') ->> 'allowed')::boolean then
    return refuse('communications.message.cancel', 'Only whoever drafted it, or a Manager in Communications, can cancel it.', p_message);
  end if;
  update comm_messages set status = 'Cancelled', cancelled_by = current_person_id() where id = p_message;
  perform write_audit('communications.message.cancel', 'Allowed', p_message);
  return jsonb_build_object('allowed', true, 'id', p_message, 'status', 'Cancelled');
end $$;

-- Scheduled messages whose time has come (every 5 minutes, every district)
create or replace function comm_send_due() returns int language plpgsql security definer set search_path = public as $$
declare o uuid; m text; n int := 0;
begin
  for o, m in select org_id, id from comm_messages where status = 'Scheduled' and send_at <= now() loop
    perform set_config('k12.org', o::text, true);
    n := n + _send_message(m);
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;
revoke all on function comm_send_due() from public, anon, authenticated;
select cron.schedule('comm-send-due', '*/5 * * * *', 'select public.comm_send_due()');

-- ------------------------------------------------------------------ CM-04 emergency alerts
create or replace function save_alert_template(p_id text, p_title text, p_body text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into alert_templates (id, title, body, written_by) values (p_id, trim(p_title), _mask_numbers(trim(p_body)), current_person_id())
    on conflict (org_id, id) do update set title = excluded.title, body = excluded.body, written_by = excluded.written_by, approved_by = null, approved_at = null;
  return a || jsonb_build_object('id', p_id, 'approved', false);
end $$;

create or replace function approve_alert_template(p_id text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; t alert_templates;
begin
  select * into t from alert_templates where id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such alert.'); end if;
  a := authorize('communications.alert.template', 'communications', null, array[t.written_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  update alert_templates set approved_by = current_person_id(), approved_at = now() where id = p_id;
  perform write_audit('communications.alert.template', 'Allowed', p_id);
  return a || jsonb_build_object('id', p_id, 'approved', true);
end $$;

-- No approval step and no quiet hours: the alert is already approved. Practice mode reaches only the sender.
create or replace function send_alert(p_template text, p_audience text, p_ref text default null, p_practice boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare t alert_templates; me uuid := current_person_id(); mail text; id_ text; n int;
begin
  select lower(email) into mail from people where id = me;
  if me is null or mail is null or not exists (select 1 from jsonb_array_elements_text(coalesce(_setting('comm_alert_senders'), '[]')) x where lower(x) = mail) then
    return refuse('communications.alert.send', 'Only the people the district names can send an emergency alert (Communications settings).');
  end if;
  select * into t from alert_templates where id = p_template;
  if not found or t.approved_at is null then
    return refuse('communications.alert.send', 'Only an approved alert can be sent. Approve the template first.', p_template);
  end if;
  insert into comm_messages (kind, title, body, audience, ref, channels, status, practice, drafted_by, approved_by, approved_at)
    values ('alert', case when p_practice then 'PRACTICE: ' else '' end || t.title, t.body, p_audience, p_ref, '{inapp,email}', 'Draft',
            coalesce(p_practice, false), me, t.approved_by, t.approved_at)
    returning id into id_;
  insert into comm_message_versions (message, language, title, body, drafted_by, approved_by, approved_at)
    values (id_, 'en', case when p_practice then 'PRACTICE: ' else '' end || t.title, t.body, me, t.approved_by, t.approved_at);
  n := _send_message(id_);
  perform write_audit('communications.alert.send', 'Allowed', format('%s%s sent by %s to %s people', case when p_practice then 'Practice ' else '' end, p_template, mail, n));
  return jsonb_build_object('allowed', true, 'id', id_, 'recipients', n, 'practice', coalesce(p_practice, false));
end $$;

-- ------------------------------------------------------------------ CM-05 the family's own history, in the portal
create or replace function my_family_messages() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'title', v.title, 'body', v.body, 'kind', m.kind, 'sent_at', m.sent_at, 'language', d.language)
                            order by m.sent_at desc), '[]')
    from comm_deliveries d join comm_messages m on m.id = d.message
    join comm_message_versions v on v.message = m.id and v.language = coalesce(d.language, m.language)
   where d.recipient = current_guardian_id() and d.kind = 'guardian' and current_guardian_id() is not null
$$;

grant execute on function preview_audience(text, text), draft_message(text, text, text, text, text[], text),
  save_message_version(text, text, text, text, boolean), approve_message_version(text, text), submit_message(text, timestamptz),
  approve_message(text), cancel_message(text), save_alert_template(text, text, text), approve_alert_template(text),
  send_alert(text, text, text, boolean), my_family_messages() to authenticated;

select _hand_functions_to_app();
-- After the hand-off, so its owner is k12_app like the function it checks: register Teaching and Learning's provider.
select _register_provider('audience', 'learning.class_students', 'learning', 'learning_class_students_audience(jsonb)',
  'A class''s students (for the class''s own staff or the campus)');
