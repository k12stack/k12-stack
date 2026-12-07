-- 0171 Board and Governance Stack, phase 5: the trustee portal and the public pages
-- (docs/work-orders/2026-12-05-governance.md).
--
-- Trustees get a portal of their own. Board Services gets the screens behind it. The public gets one page.
--
--   * A trustee is NOT a staff account. A trustee signs in with the email Board Services has on file, and that account is linked
--     to the board member by a server function, only when the sign-in provider has confirmed the address (email_confirmed_at,
--     as staff accounts are linked since 0143; the token's own word for the address is not enough). The account has no staff
--     row and no district membership, so nothing in the district is readable to it except through the functions below, each of
--     which names the district and returns only what a trustee is meant to see.
--   * A packet is built from the agenda a person published. It holds the open-session items only; items in a closed section
--     are left out on the server and the packet says how many. A person publishes it. Software never does.
--   * A trustee's question goes to staff through the core task engine and its answer goes to every trustee, not to the one
--     who asked. Nothing here lets trustees write to one another.
--   * Training: the one rule read and verified is the open meetings course within 90 days of the oath (Tex. Gov't Code
--     §551.005). Other training is the district's own list, labelled as the district's own. The Education Code training was not
--     read: it is UNVERIFIED — LEGAL REVIEW REQUIRED and nothing here counts it.
--   * The public page lists only what a person already published (agendas), what the Board approved by motion (minutes) and
--     the recordings a person filed as online. Never a draft, a packet, a question, a closed record or a caption. Whether it is
--     shown here or the district links to its own site is the district's choice (governance_public_mode), and until the
--     district chooses, the page is closed.
--   * "Today" in this migration is the district's date, not the database's (UTC) date.

insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, null, x.n, o.id from organizations o, (values
  ('governance.packet.build',    'Specialist', 'Board Services: build a packet for a meeting from the agenda a person published'),
  ('governance.packet.publish',  'Manager',    'Board Services Manager and above publish a packet to the trustees, or withdraw it'),
  ('governance.question.answer', 'Specialist', 'Board Services: answer a trustee''s question. The answer goes to every trustee.'),
  ('governance.training.record', 'Specialist', 'Board Services: record a trustee''s completed training, and strike an entry made in error'),
  ('governance.trustee.manage',  'Manager',    'Board Services Manager and above enter a trustee''s sign-in email and oath date and the district''s own training list')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'board_services'
 where action in ('governance.packet.build', 'governance.packet.publish', 'governance.question.answer', 'governance.training.record', 'governance.trustee.manage') and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'board_services');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Governance', v.label, v.value_type, 'department:board_services'
  from organizations o, (values
  ('governance_public_mode', '"unconfirmed"'::jsonb, 'A district choice. portal shows published agendas, approved minutes and filed recordings on the district''s K12 Stack page. link sends visitors to the page set in governance_public_url. Until the district chooses, nothing is shown. Use portal, link or unconfirmed.', 'Where the public finds agendas and minutes (portal, link or unconfirmed)', 'text'),
  ('governance_public_url', '""'::jsonb, 'The district''s own page for board agendas and minutes, used when the public page is set to link. It must start with https://.', 'The district''s own board page (https://)', 'text')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ a trustee's sign-in and oath date
alter table board_members add column email text, add column auth_user_id uuid, add column oath_on date;
create unique index board_members_email on board_members (org_id, lower(email)) where email is not null;
create unique index board_members_auth on board_members (org_id, auth_user_id) where auth_user_id is not null;

-- ------------------------------------------------------------------ tables
create table board_packets (
  id uuid primary key default gen_random_uuid(),
  meeting uuid not null references board_meetings(id), version int not null, agenda_version int not null,
  status text not null default 'Draft' check (status in ('Draft', 'Published', 'Withdrawn', 'Superseded')),
  fingerprint text, closed_left_out int not null default 0, note text,
  built_by uuid references people(id), built_at timestamptz not null default now(),
  published_by uuid references people(id), published_at timestamptz,
  withdrawn_by uuid references people(id), withdrawn_at timestamptz, withdrawn_reason text,
  sample boolean not null default false
);
create table board_packet_items (
  id uuid primary key default gen_random_uuid(),
  packet uuid not null references board_packets(id) on delete cascade, position int not null,
  item uuid references agenda_items(id), section_title text, title text not null, action_type text,
  summary text, background text, recommendation text, amount numeric, funding_source text,
  documents jsonb not null default '[]'      -- title, kind and SHA-256 of each attachment; the files stay in the document store
);
create table board_packet_reads (
  id uuid primary key default gen_random_uuid(),
  packet uuid not null references board_packets(id) on delete cascade, member uuid not null references board_members(id),
  opened_at timestamptz not null default now()
);
create table trustee_questions (
  id uuid primary key default gen_random_uuid(),
  meeting uuid references board_meetings(id), item uuid references agenda_items(id),
  asked_by uuid not null references board_members(id), question text not null check (length(trim(question)) between 5 and 2000), asked_at timestamptz not null default now(),
  task uuid references tasks(id),
  status text not null default 'Asked' check (status in ('Asked', 'Answered', 'Withdrawn')),
  answer text, answered_by uuid references people(id), answered_at timestamptz,
  sample boolean not null default false
);
create table board_training_requirements (
  id uuid primary key default gen_random_uuid(),
  name text not null, hours numeric not null check (hours > 0 and hours <= 100),
  due_days_after_oath int check (due_days_after_oath is null or due_days_after_oath between 1 and 3650),
  basis text not null,                       -- the district's own words; not checked against any law
  active boolean not null default true, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table trustee_training (
  id uuid primary key default gen_random_uuid(),
  member uuid not null references board_members(id),
  requirement_key text not null,             -- a verified rule's key in the register (tx.oma.training) or district.<id> of a district requirement
  completed_on date not null, hours numeric not null check (hours > 0 and hours <= 100), provider text, certificate uuid references documents(id), note text,
  recorded_by uuid references people(id), recorded_at timestamptz not null default now(),
  struck_at timestamptz, struck_by uuid references people(id), struck_reason text,
  sample boolean not null default false
);
select _org_table(t) from unnest(array['board_packets', 'board_packet_items', 'board_packet_reads', 'trustee_questions', 'board_training_requirements', 'trustee_training']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['board_packets', 'board_packet_items', 'board_packet_reads', 'trustee_questions', 'board_training_requirements', 'trustee_training']::regclass[]) t;
create unique index board_packets_version on board_packets (org_id, meeting, version);
create unique index board_packets_published on board_packets (org_id, meeting) where status = 'Published';
create unique index board_packet_reads_one on board_packet_reads (org_id, packet, member);
create index on board_packet_items (packet, position);
create index on trustee_questions (asked_at desc);
create index on trustee_training (member, requirement_key);
revoke select on board_packets, board_packet_items, board_packet_reads, trustee_questions, board_training_requirements, trustee_training from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _gov_today() returns date language sql stable security definer set search_path = public as $$
  select (now() at time zone coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago'))::date
$$;
create or replace function _gov_public_mode() returns text language sql stable security definer set search_path = public as $$
  select case coalesce(_setting('governance_public_mode') #>> '{}', '') when 'portal' then 'portal' when 'link' then 'link' else 'unconfirmed' end
$$;
-- Is there a public page to send a visitor to? portal: yes. link: only when the district's address is https.
create or replace function _gov_public_open() returns boolean language sql stable security definer set search_path = public as $$
  select case _gov_public_mode() when 'portal' then true
    when 'link' then coalesce(_setting('governance_public_url') #>> '{}', '') ~ '^https://[^[:space:]]+$' else false end
$$;
-- The board member behind the signed-in account, in the named district, or null. It also puts the call inside that district.
-- It says nothing about why it returned null.
create or replace function _gov_trustee_for(p_district text) returns uuid language plpgsql security definer set search_path = public as $$
declare o record; m uuid;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then return null; end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return null; end if;
  perform set_config('k12.org', o.id::text, true);
  select id into m from board_members where auth_user_id = auth.uid() and active;
  return m;
end $$;
-- The open meetings course (Tex. Gov't Code §551.005): one to two hours, within 90 days after the oath. Counted only while the
-- register holds the rule as VERIFIED. At least one hour completes it.
create or replace function _gov_oma_due(p_member uuid) returns date language sql stable security definer set search_path = public as $$
  select m.oath_on + 90 from board_members m where m.id = p_member and m.oath_on is not null
   and exists (select 1 from governance_requirements r where r.key = 'tx.oma.training' and r.status = 'VERIFIED')
$$;
create or replace function _gov_oma_done(p_member uuid) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select sum(t.hours) from trustee_training t where t.member = p_member and t.requirement_key = 'tx.oma.training' and t.struck_at is null), 0) >= 1
$$;
-- One trustee's training, rule by rule. A due date is computed only from the verified rule or from a district requirement's own days.
create or replace function _gov_training_status(p_member uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with m as (select * from board_members where id = p_member),
  rows_ as (
    select 'tx.oma.training' as key, r.title as name, r.authority as basis, 'law' as kind, 1::numeric as need,
           (select m.oath_on + 90 from m where m.oath_on is not null) as due
      from governance_requirements r where r.key = 'tx.oma.training' and r.status = 'VERIFIED'
    union all
    select 'district.' || q.id, q.name, q.basis, 'district', q.hours,
           (select m.oath_on + q.due_days_after_oath from m where m.oath_on is not null and q.due_days_after_oath is not null)
      from board_training_requirements q where q.active),
  done as (select r.key, coalesce((select sum(t.hours) from trustee_training t where t.member = p_member and t.requirement_key = r.key and t.struck_at is null), 0) hrs from rows_ r)
  select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'name', r.name, 'basis', r.basis, 'kind', r.kind, 'hours_needed', r.need, 'hours_done', d.hrs, 'due_on', r.due,
      'status', case when d.hrs >= r.need then 'Complete' when r.due is null then 'No due date' when r.due < _gov_today() then 'Overdue' when r.due <= _gov_today() + 30 then 'Due soon' else 'Upcoming' end,
      'note', case when d.hrs >= r.need then null
                   when r.due is null and r.kind = 'law' then 'Enter the oath date to count the 90 days.'
                   when r.due is null then 'The district has not set a due date.' end)
      order by (r.kind = 'law') desc, r.name), '[]')
    from rows_ r join done d on d.key = r.key
$$;

-- ------------------------------------------------------------------ Board Services: who may sign in, and the training list
create or replace function set_trustee_access(p_member uuid, p_email text, p_oath_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.trustee.manage', 'board_services'); b board_members; em text := nullif(lower(trim(coalesce(p_email, ''))), '');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into b from board_members where id = p_member;
  if not found then return refuse('governance.trustee.manage', 'No such board member.'); end if;
  if em is not null and em !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then return refuse('governance.trustee.manage', 'That does not look like an email address.'); end if;
  if em is not null and exists (select 1 from board_members x where lower(x.email) = em and x.id <> b.id) then return refuse('governance.trustee.manage', 'Another board member already has that email.'); end if;
  if p_oath_on is not null and (p_oath_on > _gov_today() or p_oath_on < _gov_today() - 3650) then return refuse('governance.trustee.manage', 'The oath date cannot be in the future or more than ten years back.'); end if;
  update board_members set email = em, oath_on = p_oath_on,
         auth_user_id = case when em is distinct from lower(b.email) then null else b.auth_user_id end where id = b.id;
  perform write_audit('governance.trustee.access', 'Allowed', format('%s: %s, oath %s', b.name, case when em is null then 'no sign-in email' else 'sign-in email set' end, coalesce(p_oath_on::text, 'not entered')));
  return a;
end $$;

create or replace function save_training_requirement(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.trustee.manage', 'board_services'); f jsonb := coalesce(p_fields, '{}'); q board_training_requirements; id_ uuid; hrs numeric; dd int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  hrs := nullif(f ->> 'hours', '')::numeric; dd := nullif(f ->> 'due_days_after_oath', '')::int;
  if p_id is null then
    if coalesce(trim(f ->> 'name'), '') = '' then return refuse('governance.trustee.manage', 'Name the training.'); end if;
    if hrs is null or hrs <= 0 or hrs > 100 then return refuse('governance.trustee.manage', 'Give the hours, more than zero and at most 100.'); end if;
    if dd is not null and dd not between 1 and 3650 then return refuse('governance.trustee.manage', 'Days after the oath must be between 1 and 3,650.'); end if;
    if coalesce(trim(f ->> 'basis'), '') = '' then return refuse('governance.trustee.manage', 'Say where the requirement comes from. "District requirement" is fine; the law is cited only if someone has read it.'); end if;
    insert into board_training_requirements (name, hours, due_days_after_oath, basis, created_by) values (trim(f ->> 'name'), hrs, dd, trim(f ->> 'basis'), current_person_id()) returning id into id_;
    perform write_audit('governance.trustee.requirement', 'Allowed', format('added: %s', trim(f ->> 'name')));
    return a || jsonb_build_object('id', id_);
  end if;
  select * into q from board_training_requirements where id = p_id;
  if not found then return refuse('governance.trustee.manage', 'No such requirement.'); end if;
  if hrs is not null and (hrs <= 0 or hrs > 100) then return refuse('governance.trustee.manage', 'Give the hours, more than zero and at most 100.'); end if;
  if dd is not null and dd not between 1 and 3650 then return refuse('governance.trustee.manage', 'Days after the oath must be between 1 and 3,650.'); end if;
  update board_training_requirements set name = coalesce(nullif(trim(f ->> 'name'), ''), name), hours = coalesce(hrs, hours),
         due_days_after_oath = case when f ? 'due_days_after_oath' then dd else due_days_after_oath end,
         basis = coalesce(nullif(trim(f ->> 'basis'), ''), basis), active = coalesce((f ->> 'active')::boolean, active) where id = q.id;
  perform write_audit('governance.trustee.requirement', 'Allowed', format('changed: %s', q.name));
  return a || jsonb_build_object('id', q.id);
end $$;

create or replace function record_trustee_training(p_member uuid, p_key text, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.training.record', 'board_services'); f jsonb := coalesce(p_fields, '{}'); b board_members; done date; hrs numeric; doc uuid; id_ uuid; nm text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into b from board_members where id = p_member;
  if not found then return refuse('governance.training.record', 'No such board member.'); end if;
  if p_key = 'tx.oma.training' then
    if not exists (select 1 from governance_requirements where key = 'tx.oma.training' and status = 'VERIFIED') then return refuse('governance.training.record', 'That rule is not verified in the register.'); end if;
    select title into nm from governance_requirements where key = p_key;
  elsif p_key like 'district.%' then
    select name into nm from board_training_requirements where 'district.' || id = p_key and active;
    if nm is null then return refuse('governance.training.record', 'No such training requirement.'); end if;
  else return refuse('governance.training.record', 'Choose the training this completes.'); end if;
  done := nullif(f ->> 'completed_on', '')::date; hrs := nullif(f ->> 'hours', '')::numeric; doc := nullif(f ->> 'certificate', '')::uuid;
  if done is null or done > _gov_today() or done < _gov_today() - 3650 then return refuse('governance.training.record', 'Enter the day it was completed. It cannot be in the future.'); end if;
  if hrs is null or hrs <= 0 or hrs > 100 then return refuse('governance.training.record', 'Enter the hours completed, more than zero and at most 100.'); end if;
  if doc is not null and not exists (select 1 from documents where id = doc) then return refuse('governance.training.record', 'That certificate is not on file.'); end if;
  insert into trustee_training (member, requirement_key, completed_on, hours, provider, certificate, note, recorded_by)
    values (b.id, p_key, done, hrs, nullif(trim(f ->> 'provider'), ''), doc, nullif(trim(f ->> 'note'), ''), current_person_id()) returning id into id_;
  perform write_audit('governance.training.record', 'Allowed', format('%s: %s, %s hours on %s', b.name, nm, hrs, done));
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function strike_trustee_training(p_id uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.training.record', 'board_services'); t trustee_training;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('governance.training.record', 'Say why the entry is struck.'); end if;
  select * into t from trustee_training where id = p_id;
  if not found then return refuse('governance.training.record', 'No such entry.'); end if;
  if t.struck_at is not null then return refuse('governance.training.record', 'That entry is already struck.'); end if;
  update trustee_training set struck_at = now(), struck_by = current_person_id(), struck_reason = trim(p_reason) where id = t.id;
  perform write_audit('governance.training.record', 'Allowed', format('struck an entry: %s', trim(p_reason)));
  return a;
end $$;

-- ------------------------------------------------------------------ packets
-- A packet is a copy of the agenda as it stood. If the agenda is reopened or published again afterwards, the packet is out of
-- date: trustees and staff are told, and Board Services withdraws it or publishes a new one. Software does neither.
create or replace function _gov_packet_stale(p_packet uuid) returns boolean language sql stable security definer set search_path = public as $$
  select m.status not in ('Posted', 'Held') or p.agenda_version is distinct from (select max(v.version) from agenda_versions v where v.meeting = m.id)
    from board_packets p join board_meetings m on m.id = p.meeting where p.id = p_packet
$$;
create or replace function build_board_packet(p_meeting uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.packet.build', 'board_services'); m board_meetings; av agenda_versions; pk uuid; v int; closed_n int; open_n int; txt text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from board_meetings where id = p_meeting;
  if not found then return refuse('governance.packet.build', 'No such meeting.'); end if;
  select * into av from agenda_versions where meeting = m.id order by version desc limit 1;
  if av.id is null or m.status <> 'Posted' then return refuse('governance.packet.build', 'A packet is built from the agenda a person has published. Publish the agenda first.'); end if;
  select count(*) filter (where s.kind = 'closed' or i.action_type = 'closed'), count(*) filter (where coalesce(s.kind, '') <> 'closed' and i.action_type <> 'closed') into closed_n, open_n
    from agenda_items i left join agenda_sections s on s.id = i.section where i.meeting = m.id and i.status <> 'Withdrawn';
  if open_n = 0 then return refuse('governance.packet.build', 'The agenda has no open-session items to put in a packet.'); end if;
  select coalesce(max(version), 0) + 1 into v from board_packets where meeting = m.id;
  insert into board_packets (meeting, version, agenda_version, closed_left_out, note, built_by) values (m.id, v, av.version, closed_n, nullif(trim(p_note), ''), current_person_id()) returning id into pk;
  insert into board_packet_items (packet, position, item, section_title, title, action_type, summary, background, recommendation, amount, funding_source, documents)
  select pk, row_number() over (order by coalesce(s.position, 9999), i.position, i.created_at), i.id, s.title, i.title, i.action_type, i.summary, i.background, i.recommendation, i.amount, i.funding_source,
         (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'title', d.title, 'kind', d.kind, 'sha256', d.sha256) order by d.title), '[]')
            from agenda_item_documents x join documents d on d.id = x.document where x.item = i.id)
    from agenda_items i left join agenda_sections s on s.id = i.section
   where i.meeting = m.id and i.status <> 'Withdrawn' and coalesce(s.kind, '') <> 'closed' and i.action_type <> 'closed';
  select string_agg(concat_ws('|', position, title, coalesce(summary, ''), coalesce(background, ''), coalesce(recommendation, ''), coalesce(amount::text, ''), coalesce(funding_source, ''), documents::text), E'\n' order by position)
    into txt from board_packet_items where packet = pk;
  update board_packets set fingerprint = encode(sha256(convert_to(concat(m.id::text, ':', av.version, ':', coalesce(txt, '')), 'UTF8')), 'hex') where id = pk;
  update board_packets set status = 'Superseded' where meeting = m.id and status = 'Draft' and id <> pk;
  perform write_audit('governance.packet.build', 'Allowed', format('packet %s of the %s meeting: %s open-session items, %s closed left out', v, to_char(m.meeting_date, 'FMMonth FMDD, YYYY'), open_n, closed_n));
  return a || jsonb_build_object('id', pk, 'version', v, 'items', open_n, 'closed_left_out', closed_n);
end $$;

create or replace function publish_board_packet(p_packet uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.packet.publish', 'board_services'); p board_packets; m board_meetings;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from board_packets where id = p_packet;
  if not found then return refuse('governance.packet.publish', 'No such packet.'); end if;
  if p.status <> 'Draft' then return refuse('governance.packet.publish', format('This packet is %s. Only a draft can be published.', lower(p.status))); end if;
  select * into m from board_meetings where id = p.meeting;
  if m.status <> 'Posted' then return refuse('governance.packet.publish', 'The agenda this packet was built from is no longer posted. Publish the agenda again and build a new packet.'); end if;
  if not exists (select 1 from agenda_versions where meeting = m.id and version = p.agenda_version) or (select max(version) from agenda_versions where meeting = m.id) <> p.agenda_version then
    return refuse('governance.packet.publish', 'The agenda has been published again since this packet was built. Build a new packet.');
  end if;
  update board_packets set status = 'Superseded' where meeting = p.meeting and status = 'Published';
  update board_packets set status = 'Published', published_by = current_person_id(), published_at = now() where id = p.id;
  perform write_audit('governance.packet.publish', 'Allowed', format('packet %s of the %s meeting published to the trustees', p.version, to_char(m.meeting_date, 'FMMonth FMDD, YYYY')));
  perform _publish('governance.packet.published', jsonb_build_object('meeting', p.meeting, 'packet', p.id, 'version', p.version), null);
  return a;
end $$;

create or replace function withdraw_board_packet(p_packet uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.packet.publish', 'board_services'); p board_packets;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('governance.packet.publish', 'Say why the packet is withdrawn.'); end if;
  select * into p from board_packets where id = p_packet;
  if not found then return refuse('governance.packet.publish', 'No such packet.'); end if;
  if p.status not in ('Draft', 'Published') then return refuse('governance.packet.publish', format('This packet is already %s.', lower(p.status))); end if;
  update board_packets set status = 'Withdrawn', withdrawn_by = current_person_id(), withdrawn_at = now(), withdrawn_reason = trim(p_reason) where id = p.id;
  perform write_audit('governance.packet.publish', 'Allowed', format('packet %s withdrawn: %s', p.version, trim(p_reason)));
  return a;
end $$;

-- ------------------------------------------------------------------ questions
-- A trustee asks. The question becomes a task in the core engine for Board Services, and is shown to every trustee with its answer.
-- An account that is not a trustee of the named district is told so and nothing is written: anyone on the internet can call
-- these with a district's name, and a refusal logged for each call would let a stranger fill that district's audit log.
-- (The family and student portals answer the same way.) A trustee's own refusals are logged.
create or replace function ask_trustee_question(p_district text, p_meeting uuid, p_item uuid, p_question text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := _gov_trustee_for(p_district); b board_members; m board_meetings; it agenda_items; qid uuid; tid uuid; owner uuid; ctx text;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in as a trustee.'); end if;
  select * into b from board_members where id = me;
  if length(trim(coalesce(p_question, ''))) < 5 then return refuse('governance.trustee', 'Write your question.'); end if;
  if length(p_question) > 2000 then return refuse('governance.trustee', 'Keep the question under 2,000 characters.'); end if;
  if (select count(*) from trustee_questions where asked_by = me and status = 'Asked') >= 20 then return refuse('governance.trustee', 'You have twenty questions waiting. Staff will answer those first.'); end if;
  if p_meeting is not null then
    select * into m from board_meetings where id = p_meeting;
    if not found or m.status = 'Cancelled' then return refuse('governance.trustee', 'Choose a meeting from the list.'); end if;
  end if;
  if p_item is not null then
    select * into it from agenda_items where id = p_item;
    if not found or it.meeting is distinct from p_meeting or it.status = 'Withdrawn' then return refuse('governance.trustee', 'That item is not on this meeting''s agenda.'); end if;
    if it.action_type = 'closed' or exists (select 1 from agenda_sections s where s.id = it.section and s.kind = 'closed') then
      return refuse('governance.trustee', 'Questions about a closed-session item are not asked here. Ask the Board''s presiding officer or counsel.');
    end if;
  end if;
  ctx := concat_ws(' · ', case when m.id is not null then to_char(m.meeting_date, 'FMMonth FMDD, YYYY') || ' meeting' end, it.title);
  select a.person_id into owner from role_assignments a
   where a.department_id = 'board_services' and a.starts <= current_date and (a.ends is null or a.ends >= current_date)   -- a role's own dates are the core's (check_authority compares them with current_date)
   order by case a.role when 'Director' then 1 when 'Assistant Director' then 2 when 'Manager' then 3 when 'Specialist' then 4 else 5 end, a.starts limit 1;
  insert into tasks (kind, title, details, requestor, due) values ('board_question', 'Trustee question: ' || left(trim(p_question), 80), concat_ws(E'\n\n', nullif(ctx, ''), trim(p_question)), b.name, null) returning id into tid;
  if owner is not null then
    insert into task_assignments (task_id, assignee, assigned_by) values (tid, owner, null);
    perform _publish('core.task.assigned', jsonb_build_object('task', tid, 'assignee', owner), null);
  end if;
  insert into trustee_questions (meeting, item, asked_by, question, task) values (p_meeting, p_item, me, trim(p_question), tid) returning id into qid;
  perform write_audit('governance.question.ask', 'Allowed', format('%s asked a question%s', b.name, case when ctx <> '' then ' (' || ctx || ')' else '' end));
  perform _publish('governance.question.asked', jsonb_build_object('question', qid, 'meeting', p_meeting), null);
  return jsonb_build_object('allowed', true, 'id', qid);
end $$;

create or replace function withdraw_trustee_question(p_district text, p_question uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := _gov_trustee_for(p_district); q trustee_questions;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in as a trustee.'); end if;
  select * into q from trustee_questions where id = p_question and asked_by = me;
  if not found then return refuse('governance.trustee', 'You can withdraw only your own question.'); end if;
  if q.status <> 'Asked' then return refuse('governance.trustee', 'That question has been answered or withdrawn.'); end if;
  update trustee_questions set status = 'Withdrawn' where id = q.id;
  if q.task is not null then
    update task_assignments set status = 'Done', completed_at = now(), note = 'The trustee withdrew the question.' where task_id = q.task and completed_at is null;
    update tasks set status = 'Complete' where id = q.task;
  end if;
  perform write_audit('governance.question.withdraw', 'Allowed', 'a trustee withdrew a question');
  return jsonb_build_object('allowed', true);
end $$;

create or replace function answer_trustee_question(p_question uuid, p_answer text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.question.answer', 'board_services'); q trustee_questions; me uuid := current_person_id();
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_answer, ''))) < 2 then return refuse('governance.question.answer', 'Write the answer.'); end if;
  select * into q from trustee_questions where id = p_question;
  if not found then return refuse('governance.question.answer', 'No such question.'); end if;
  if q.status <> 'Asked' then return refuse('governance.question.answer', format('That question is %s.', lower(q.status))); end if;
  update trustee_questions set status = 'Answered', answer = trim(p_answer), answered_by = me, answered_at = now() where id = q.id;
  if q.task is not null then
    update task_assignments set status = 'Done', completed_at = now(), note = 'Answered in Board and Governance.' where task_id = q.task and completed_at is null;
    update tasks set status = 'Complete' where id = q.task;
    perform _publish('core.task.completed', jsonb_build_object('task', q.task), null);
  end if;
  perform write_audit('governance.question.answer', 'Allowed', 'a trustee question was answered; the answer goes to every trustee');
  perform _publish('governance.question.answered', jsonb_build_object('question', q.id), null);
  return a;
end $$;

-- ------------------------------------------------------------------ what a trustee sees
create or replace function trustee_home(p_district text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := _gov_trustee_for(p_district);
begin
  if me is null then return jsonb_build_object('found', true, 'trustee', false); end if;
  return jsonb_build_object('found', true, 'trustee', true, 'today', _gov_today(),
    'member', (select jsonb_build_object('id', id, 'name', name, 'office', office) from board_members where id = me),
    'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'kind', b.kind, 'date', b.meeting_date, 'time', b.starts_at, 'place', b.place, 'status', b.status,
        'agenda_published', exists (select 1 from agenda_versions v where v.meeting = b.id),
        'items', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'title', i.title) order by coalesce(s.position, 9999), i.position), '[]')
                    from agenda_items i left join agenda_sections s on s.id = i.section where i.meeting = b.id and i.status <> 'Withdrawn' and coalesce(s.kind, '') <> 'closed' and i.action_type <> 'closed'),
        'packet', (select jsonb_build_object('id', p.id, 'version', p.version, 'published_at', p.published_at, 'closed_left_out', p.closed_left_out,
                          'agenda_changed', _gov_packet_stale(p.id),
                          'items', (select count(*) from board_packet_items x where x.packet = p.id),
                          'opened', exists (select 1 from board_packet_reads r where r.packet = p.id and r.member = me))
                     from board_packets p where p.meeting = b.id and p.status = 'Published')) order by b.meeting_date, b.starts_at), '[]')
       from (select * from board_meetings where status in ('Planned', 'Posted') and meeting_date >= _gov_today() order by meeting_date, starts_at limit 4) b),
    'questions', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'asked_by', bm.name, 'mine', q.asked_by = me, 'question', q.question, 'status', q.status, 'asked_at', q.asked_at,
        'answer', q.answer, 'answered_at', q.answered_at, 'meeting_date', mt.meeting_date, 'item', it.title) order by q.asked_at desc), '[]')
       from trustee_questions q join board_members bm on bm.id = q.asked_by left join board_meetings mt on mt.id = q.meeting left join agenda_items it on it.id = q.item
      where q.status <> 'Withdrawn' and q.asked_at > now() - interval '120 days'),
    'training', _gov_training_status(me));
end $$;

-- The packet itself. Opening it is logged as a count only; staff never see who read what.
create or replace function trustee_packet(p_district text, p_packet uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := _gov_trustee_for(p_district); p board_packets; m board_meetings;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in as a trustee.'); end if;
  select * into p from board_packets where id = p_packet and status = 'Published';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That packet is not available. Ask Board Services.'); end if;
  select * into m from board_meetings where id = p.meeting;
  insert into board_packet_reads (packet, member) values (p.id, me) on conflict (org_id, packet, member) do nothing;
  return jsonb_build_object('allowed', true, 'id', p.id, 'version', p.version, 'published_at', p.published_at, 'fingerprint', p.fingerprint, 'closed_left_out', p.closed_left_out,
    'agenda_changed', _gov_packet_stale(p.id), 'note', p.note,
    'meeting', jsonb_build_object('id', m.id, 'kind', m.kind, 'date', m.meeting_date, 'time', m.starts_at, 'place', m.place),
    'items', (select coalesce(jsonb_agg(jsonb_build_object('item', i.item, 'position', i.position, 'section', i.section_title, 'title', i.title, 'action_type', i.action_type, 'summary', i.summary,
        'background', i.background, 'recommendation', i.recommendation, 'amount', i.amount, 'funding_source', i.funding_source, 'documents', i.documents) order by i.position), '[]')
       from board_packet_items i where i.packet = p.id));
end $$;

-- Links the signed-in account to the board member whose email Board Services entered, only when the sign-in provider has
-- confirmed that address for this very account (auth.users.email_confirmed_at, read through auth_user_for_email, 0054). The
-- email in the token alone is not proof: where a provider lets an account exist before its address is confirmed, it would let
-- anyone who typed a trustee's address read the Board's packets.
create or replace function link_trustee_account(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
declare o record; b board_members; em text := lower(coalesce(auth.jwt() ->> 'email', ''));
begin
  if auth.uid() is null or em = '' then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email.'); end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such district.'); end if;
  perform set_config('k12.org', o.id::text, true);
  select * into b from board_members where auth_user_id = auth.uid() and active;
  if b.id is not null then return jsonb_build_object('allowed', true, 'linked', true); end if;
  select * into b from board_members where lower(email) = em and auth_user_id is null and active;
  -- Never says whether the address is on file, or that it is on file but not confirmed
  if b.id is null or auth_user_for_email(em) is distinct from auth.uid() then return jsonb_build_object('allowed', true, 'linked', false); end if;
  update board_members set auth_user_id = auth.uid() where id = b.id;
  perform write_audit('governance.trustee.register', 'Allowed', format('%s signed in for the first time', b.name));
  return jsonb_build_object('allowed', true, 'linked', true);
end $$;

-- ------------------------------------------------------------------ the public page
-- Only what a person already published or the Board approved by motion. Nothing about a closed section but the agenda's own line.
create or replace function _gov_public_board() returns jsonb language sql stable security definer set search_path = public as $$
  select case _gov_public_mode()
    when 'portal' then jsonb_build_object('open', true, 'mode', 'portal', 'today', _gov_today(),
      'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'kind', b.kind, 'date', b.meeting_date, 'time', b.starts_at, 'place', b.place, 'status', b.status,
          'agenda', (select jsonb_build_object('version', v.version, 'published_at', v.published_at, 'body', v.body) from agenda_versions v where v.meeting = b.id order by v.version desc limit 1),
          'minutes', (select jsonb_build_object('approved_at', mm.approved_at, 'body', mm.body) from meeting_minutes mm where mm.meeting = b.id and mm.status = 'Approved' order by mm.approved_at desc limit 1),
          'recordings', (select coalesce(jsonb_agg(jsonb_build_object('title', r.title, 'kind', r.kind, 'url', r.source_url, 'online_on', r.online_on) order by r.recorded_on), '[]')
                           from meeting_recordings r where r.meeting = b.id and r.online_on is not null and r.source_url is not null)) order by b.meeting_date desc), '[]')
         from (select * from board_meetings where status in ('Posted', 'Held') and meeting_date between _gov_today() - 730 and _gov_today() + 90
                  and exists (select 1 from agenda_versions v where v.meeting = board_meetings.id) order by meeting_date desc limit 60) b))
    when 'link' then jsonb_build_object('open', _gov_public_open(), 'mode', 'link', 'url', case when _gov_public_open() then _setting('governance_public_url') #>> '{}' end)
    else jsonb_build_object('open', false, 'mode', 'unconfirmed') end
$$;
create or replace function public_board(p_district text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare o record;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false); end if;
  perform set_config('k12.org', o.id::text, true);
  return jsonb_build_object('found', true) || _gov_public_board();
end $$;

-- The district's portal directory lists the two pages. The public page opens only after the district has chosen where it lives.
do $$ declare d text; begin
  d := pg_get_functiondef('_district_portals'::regproc);
  if position('''trustee''' in d) = 0 then
    d := replace(d, $x$      jsonb_build_object('key', 'bond',$x$,
      $x$      jsonb_build_object('key', 'board', 'name', 'Board meetings',
        'open', _gov_public_open() and exists (select 1 from org_stacks where stack_id = 'governance'),
        'blurb', 'Agendas, approved minutes and recordings of the Board of Trustees.'),
      jsonb_build_object('key', 'trustee', 'name', 'Trustee portal',
        'open', exists (select 1 from org_stacks where stack_id = 'governance') and exists (select 1 from board_members where active and email is not null),
        'blurb', 'Trustees: packets, questions for staff and your training record. Sign in with the email Board Services has on file.'),
      jsonb_build_object('key', 'bond',$x$);
    if position('''trustee''' in d) = 0 then raise exception '_district_portals did not take the board pages'; end if;
    execute d;
  end if;
end $$;

-- ------------------------------------------------------------------ the staff screens
-- Each answers only to someone who may see Governance (governance.view: Board Services, chiefs and the superintendent), like every
-- other read in the stack. Without the gate a parent's, a student's or any other staff account in the district could read them.
create or replace function governance_packets() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_build', _gov_can('governance.packet.build'), 'can_publish', _gov_can('governance.packet.publish'),
    'trustees', (select count(*) from board_members where active),
    'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'kind', b.kind, 'date', b.meeting_date, 'status', b.status, 'sample', b.sample,
        'agenda_version', (select max(v.version) from agenda_versions v where v.meeting = b.id),
        'packets', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'version', p.version, 'status', p.status, 'built_at', p.built_at, 'published_at', p.published_at, 'fingerprint', p.fingerprint,
              'closed_left_out', p.closed_left_out, 'withdrawn_reason', p.withdrawn_reason, 'items', (select count(*) from board_packet_items i where i.packet = p.id),
              'agenda_changed', p.status in ('Draft', 'Published') and _gov_packet_stale(p.id),
              'opened', (select count(*) from board_packet_reads r where r.packet = p.id)) order by p.version desc), '[]') from board_packets p where p.meeting = b.id)) order by b.meeting_date desc), '[]')
      from board_meetings b where b.meeting_date >= _gov_today() - 120 and exists (select 1 from agenda_versions v where v.meeting = b.id)
       and (b.status in ('Posted', 'Held') or exists (select 1 from board_packets p where p.meeting = b.id and p.status in ('Draft', 'Published')))))
   where _gov_can('governance.view')
$$;
create or replace function governance_packet(p_packet uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('allowed', true, 'id', p.id, 'version', p.version, 'status', p.status, 'agenda_version', p.agenda_version, 'fingerprint', p.fingerprint,
      'agenda_changed', p.status in ('Draft', 'Published') and _gov_packet_stale(p.id),
      'closed_left_out', p.closed_left_out, 'note', p.note, 'built_at', p.built_at, 'published_at', p.published_at,
      'meeting', jsonb_build_object('id', m.id, 'kind', m.kind, 'date', m.meeting_date),
      'items', (select coalesce(jsonb_agg(jsonb_build_object('position', i.position, 'section', i.section_title, 'title', i.title, 'action_type', i.action_type, 'summary', i.summary,
          'recommendation', i.recommendation, 'amount', i.amount, 'documents', i.documents) order by i.position), '[]') from board_packet_items i where i.packet = p.id))
    from board_packets p join board_meetings m on m.id = p.meeting where p.id = p_packet), jsonb_build_object('allowed', false, 'reason', 'No such packet.'))
   where _gov_can('governance.view')
$$;
create or replace function governance_trustee_questions() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_answer', _gov_can('governance.question.answer'),
    'waiting', (select count(*) from trustee_questions where status = 'Asked'),
    'questions', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'asked_by', bm.name, 'question', q.question, 'status', q.status, 'asked_at', q.asked_at, 'days', floor(extract(epoch from now() - q.asked_at) / 86400)::int,
        'meeting_date', mt.meeting_date, 'item', it.title, 'answer', q.answer, 'answered_by', ap.full_name, 'answered_at', q.answered_at, 'task', q.task, 'sample', q.sample)
        order by (q.status = 'Asked') desc, q.asked_at desc), '[]')
      from trustee_questions q join board_members bm on bm.id = q.asked_by left join board_meetings mt on mt.id = q.meeting left join agenda_items it on it.id = q.item
      left join people ap on ap.id = q.answered_by where q.status <> 'Withdrawn' and q.asked_at > now() - interval '400 days'))
   where _gov_can('governance.view')
$$;
create or replace function governance_training() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_record', _gov_can('governance.training.record'), 'can_manage', _gov_can('governance.trustee.manage'),
    'law', (select jsonb_build_object('key', r.key, 'title', r.title, 'authority', r.authority, 'source', r.source_url, 'read_on', r.last_reviewed, 'requires', r.requires)
              from governance_requirements r where r.key = 'tx.oma.training' and r.status = 'VERIFIED'),
    'not_built', 'Trustee training required by the Education Code was not read. It is UNVERIFIED — LEGAL REVIEW REQUIRED, so it is not counted here. Add it below as a district requirement if the district wants it tracked.',
    'requirements', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'key', 'district.' || q.id, 'name', q.name, 'hours', q.hours, 'due_days', q.due_days_after_oath, 'basis', q.basis, 'active', q.active) order by q.name), '[]')
                       from board_training_requirements q),
    'members', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'name', m.name, 'office', m.office, 'oath_on', m.oath_on, 'email_set', m.email is not null, 'linked', m.auth_user_id is not null,
        'sample', m.sample, 'status', _gov_training_status(m.id),
        'records', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'key', t.requirement_key, 'completed_on', t.completed_on, 'hours', t.hours, 'provider', t.provider, 'struck', t.struck_at is not null,
              'struck_reason', t.struck_reason) order by t.completed_on desc), '[]') from trustee_training t where t.member = m.id)) order by m.active desc, m.name), '[]')
                  from board_members m where m.active))
   where _gov_can('governance.view')
$$;
create or replace function governance_public_preview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'mode', _gov_public_mode(), 'url', nullif(_setting('governance_public_url') #>> '{}', ''), 'portal_open', exists (select 1 from board_members where active and email is not null),
    'page', _gov_public_board(), 'slug', (select slug from organizations where id = current_org()))
   where _gov_can('governance.view')
$$;

-- ------------------------------------------------------------------ the command center: what is waiting, and a setup line
do $$
declare d text := pg_get_functiondef('governance_command_center()'::regprocedure); n int := length(d);
begin
  d := replace(d, $x$        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$,
    $x$        union all select jsonb_build_object('rank', 2, 'kind', 'Trustee question', 'title', format('%s trustee question%s waiting for an answer; the oldest was asked %s days ago', wq.n, case when wq.n = 1 then ' is' else 's are' end, wq.days),
                 'why', 'The answer goes to every trustee, not to the one who asked.', 'link', 'trustee-questions')
          from (select count(*) n, coalesce(floor(extract(epoch from now() - min(q.asked_at)) / 86400)::int, 0) days from trustee_questions q where q.status = 'Asked') wq where wq.n > 0
        union all select jsonb_build_object('rank', 3, 'kind', 'Trustee training', 'title', format('%s: the open meetings course %s', tb.name, case when _gov_oma_due(tb.id) < _gov_today() then 'was due ' else 'is due ' end || to_char(_gov_oma_due(tb.id), 'FMMonth FMDD')),
                 'why', 'Each member completes the course not later than the 90th day after taking the oath of office (Tex. Gov''t Code §551.005).', 'link', 'training')
          from board_members tb where tb.active and _gov_oma_due(tb.id) is not null and _gov_oma_due(tb.id) <= _gov_today() + 14 and not _gov_oma_done(tb.id)
        union all select jsonb_build_object('rank', 7, 'kind', 'Public page', 'title', 'Choose where the public finds agendas and minutes',
                 'why', 'Show them on the district''s K12 Stack page, or link to the district''s own site. Until you choose, the public page is closed. Set it in Settings.', 'link', 'public-page')
          where _gov_public_mode() = 'unconfirmed' and exists (select 1 from board_meetings where status in ('Posted', 'Held'))
        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$);
  d := replace(d, $x$    'requirements', (select jsonb_build_object('verified',$x$,
    $x$    'portal', jsonb_build_object(
        'questions_waiting', (select count(*) from trustee_questions where status = 'Asked'),
        'training_due', (select count(*) from board_members tb where tb.active and _gov_oma_due(tb.id) is not null and _gov_oma_due(tb.id) <= _gov_today() + 14 and not _gov_oma_done(tb.id))),
    'requirements', (select jsonb_build_object('verified',$x$);
  if length(d) < n + 800 then raise exception 'governance_command_center did not take the portal lines'; end if;
  execute d;
end $$;

grant execute on function set_trustee_access(uuid, text, date), save_training_requirement(uuid, jsonb), record_trustee_training(uuid, text, jsonb), strike_trustee_training(uuid, text),
  build_board_packet(uuid, text), publish_board_packet(uuid), withdraw_board_packet(uuid, text), ask_trustee_question(text, uuid, uuid, text), withdraw_trustee_question(text, uuid),
  answer_trustee_question(uuid, text), trustee_home(text), trustee_packet(text, uuid), link_trustee_account(text),
  governance_packets(), governance_packet(uuid), governance_trustee_questions(), governance_training(), governance_public_preview() to authenticated;
grant execute on function public_board(text) to anon, authenticated;
select _hand_functions_to_app();
