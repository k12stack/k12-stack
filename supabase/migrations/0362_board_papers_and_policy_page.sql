-- 0362: trustees open the papers in their packet, and people read district policy (docs/work-orders/2026-12-23-board-papers-policy-grievances.md).
--
-- What was wrong, each seen on a copy of the demo before this file:
--   - a trustee's packet listed the titles of its papers, and no function and no file rule let a trustee open one: the
--     document bucket answers only to staff (storage policy district_documents_read);
--   - closed-session papers had nowhere to go. An item in closed session could only take a paper from the general document
--     store, which any staff member can read;
--   - governance_policies answers nothing to a teacher, a principal or a visitor. An adopted policy was readable in
--     Board Services and nowhere else;
--   - the demo listed a trustee portal that no visitor could open: it wants a confirmed email, and the demo has none.
--
-- What is built, and what holds:
--   - trustee_paper gives a trustee the place of one paper in a packet that is published now, and the file rule asks the
--     same question again when the file is read. Opening is counted for the packet and for the paper, never with a name;
--   - a closed-session paper is kept in a private bucket (board-files), apart from the document store. A Manager files it, a
--     different person (the Director) releases it to the trustees they name, and it closes when the meeting day is over.
--     The whole of it is off until the district turns on governance_closed_papers. Who may see such a paper, and when, is
--     UNVERIFIED — LEGAL REVIEW REQUIRED (Tex. Gov't Code ch. 551, subch. E was not read for this question);
--   - every adopted policy is open to every staff member. The public sees the ones a person in Board Services marks public.
--     None is marked by this file: policy text is often licensed, and the district decides what it may publish.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'board papers: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'governance_closed_papers', 'false'::jsonb,
  'UNVERIFIED — LEGAL REVIEW REQUIRED: who may see a closed-session paper, and when, is for the district''s counsel (Tex. Gov''t Code ch. 551).',
  'Governance', 'Give trustees closed-session papers in the portal',
  'Off until counsel agrees. When it is on, Board Services files a closed-session paper in a private place, the head of Board Services releases it to the trustees they name, and it closes when the meeting day is over.',
  'boolean', 'department:board_services'
  from organizations o on conflict do nothing;

-- ================================================================== Papers in a published packet
create table board_paper_opens (
  id uuid primary key default gen_random_uuid(),
  packet uuid not null references board_packets(id) on delete cascade, document uuid not null,
  opens int not null default 0
);
select _org_table('board_paper_opens');
create unique index board_paper_opens_one on board_paper_opens (org_id, packet, document);
comment on table board_paper_opens is 'How many times a paper in a packet was opened. No name is kept: staff see a count (0362).';

-- Each paper of an item with whether there is a file behind it. A packet is sealed with each paper's fingerprint, and a
-- fingerprint names one document in a district, so the paper is found by it: the file opened is the file that was sealed.
create function _gov_docs_with_files(p_docs jsonb) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x || jsonb_build_object('file', exists (select 1 from documents d where d.sha256 = x ->> 'sha256' and d.storage_path is not null)) order by o), '[]')
    from jsonb_array_elements(coalesce(p_docs, '[]')) with ordinality y(x, o)
$$;

-- What to save the file as: its title, and the kind of file it is
create function _gov_file_name(p_title text, p_path text) returns text
language sql immutable set search_path = public as $$
  select left(trim(both ' .' from regexp_replace(regexp_replace(p_title, '\.(pdf|docx?|xlsx?|pptx?|png|jpe?g)$', '', 'i'), '[^A-Za-z0-9 ,()_-]+', ' ', 'g')), 80)
         || coalesce('.' || substring(p_path from '\.([A-Za-z0-9]{2,5})$'), '')
$$;

create function _gov_packet_paper(p_packet uuid, p_document uuid) returns documents
language sql stable security definer set search_path = public as $$
  select d from board_packet_items i, jsonb_array_elements(i.documents) x, documents d
   where i.packet = p_packet and x ->> 'id' = p_document::text and d.sha256 = x ->> 'sha256' limit 1
$$;

-- The sample district's visitor sees the portal as its first trustee, in their own private copy and nowhere else
do $$ begin
  perform pg_temp.swap('_gov_trustee_for(text)', $x$  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then return null; end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return null; end if;$x$, $x$  if auth.uid() is null then return null; end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return null; end if;
  if coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    if o.kind <> 'sandbox' then return null; end if;
    perform set_config('k12.org', o.id::text, true);
    return (select id from board_members where active and email is not null order by coalesce(office, 'Trustee') = 'President' desc, name limit 1);
  end if;$x$);
  perform pg_temp.swap('trustee_packet(text,uuid)', $x$'documents', i.documents)$x$, $x$'documents', _gov_docs_with_files(i.documents))$x$);
  perform pg_temp.swap('governance_packet(uuid)', $x$'amount', i.amount, 'documents', i.documents)$x$,
    $x$'amount', i.amount, 'documents', (select coalesce(jsonb_agg(z || jsonb_build_object('opens', coalesce((select t.opens from board_paper_opens t where t.packet = p.id and t.document::text = z ->> 'id'), 0))), '[]') from jsonb_array_elements(_gov_docs_with_files(i.documents)) z))$x$);
end $$;

create function trustee_paper(p_district text, p_packet uuid, p_document uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := _gov_trustee_for(p_district); d documents;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in as a trustee.'); end if;
  if not exists (select 1 from board_packets where id = p_packet and status = 'Published') then
    return jsonb_build_object('allowed', false, 'reason', 'That packet is not available. Ask Board Services.');
  end if;
  d := _gov_packet_paper(p_packet, p_document);
  if d.id is null then return jsonb_build_object('allowed', false, 'reason', 'That paper is not in this packet.'); end if;
  if d.storage_path is null then return jsonb_build_object('allowed', false, 'reason', 'No file is stored for this paper. Ask Board Services for it.'); end if;
  insert into board_paper_opens (packet, document, opens) values (p_packet, p_document, 1)
    on conflict (org_id, packet, document) do update set opens = board_paper_opens.opens + 1;
  return jsonb_build_object('allowed', true, 'bucket', 'district-documents', 'path', d.storage_path, 'title', d.title, 'name', _gov_file_name(d.title, d.storage_path), 'sha256', d.sha256);
end $$;

-- Board Services reads the same paper from its own Packets screen
create function board_paper(p_packet uuid, p_document uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare d documents;
begin
  if not _gov_can('governance.view') then return jsonb_build_object('allowed', false, 'reason', 'Packets are for Board Services.'); end if;
  d := _gov_packet_paper(p_packet, p_document);
  if d.id is null then return jsonb_build_object('allowed', false, 'reason', 'That paper is not in this packet.'); end if;
  if d.storage_path is null then return jsonb_build_object('allowed', false, 'reason', 'No file is stored for this paper. Attach it to the item, then build the packet again.'); end if;
  return jsonb_build_object('allowed', true, 'bucket', 'district-documents', 'path', d.storage_path, 'title', d.title, 'name', _gov_file_name(d.title, d.storage_path), 'sha256', d.sha256);
end $$;

-- The file rule's own question: is the caller a trustee, and is this file a paper in a packet that is published now?
-- The district is the one the path names, so it is set for the question and put back after it.
create function trustee_file_access(p_name text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare was text := coalesce(current_setting('k12.org', true), ''); org text := split_part(coalesce(p_name, ''), '/', 1); ok boolean;
begin
  if auth.uid() is null or org !~ '^[0-9a-f-]{36}$' or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then return false; end if;
  perform set_config('k12.org', org, true);
  ok := exists (select 1 from board_members where auth_user_id = auth.uid() and active)
    and exists (select 1 from documents d join board_packet_items i on i.documents @> jsonb_build_array(jsonb_build_object('sha256', d.sha256))
                 join board_packets p on p.id = i.packet and p.status = 'Published' where d.storage_path = p_name);
  perform set_config('k12.org', was, true);
  return ok;
end $$;
drop policy if exists district_documents_trustee_read on storage.objects;
create policy district_documents_trustee_read on storage.objects for select to authenticated
  using (bucket_id = 'district-documents' and (select public.trustee_file_access(name)));

-- ================================================================== Private papers of the Board office
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('board-files', 'board-files', false, 26214400, array['application/pdf', 'image/png', 'image/jpeg',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation'])
on conflict (id) do nothing;

create table closed_papers (
  id uuid primary key default gen_random_uuid(),
  item uuid not null references agenda_items(id), title text not null, sha256 text not null check (sha256 ~ '^[0-9a-f]{64}$'), path text not null,
  filed_by uuid references people(id), filed_at timestamptz not null default now(),
  opens int not null default 0, sample boolean not null default false,
  removed_at timestamptz, removed_by uuid references people(id), removed_reason text
);
create table closed_paper_releases (
  id uuid primary key default gen_random_uuid(),
  paper uuid not null references closed_papers(id) on delete cascade, member uuid not null references board_members(id),
  released_by uuid references people(id), released_at timestamptz not null default now()
);
create table closed_paper_log (
  id uuid primary key default gen_random_uuid(),
  paper uuid not null references closed_papers(id) on delete cascade, person uuid references people(id), action text not null, purpose text, at timestamptz not null default now()
);
select _org_table('closed_papers'); select _org_table('closed_paper_releases'); select _org_table('closed_paper_log');
create unique index closed_papers_one on closed_papers (org_id, item, sha256) where removed_at is null;
create unique index closed_paper_releases_one on closed_paper_releases (org_id, paper, member);
create index closed_paper_log_paper on closed_paper_log (paper, at);
select _legal_hold_guard_on('closed_papers');
comment on table closed_paper_log is 'Who on staff filed, released, removed or looked at a closed-session paper. A trustee''s look is counted on closed_papers.opens, never named (0362).';

create function _gov_closed_on() returns boolean
language sql stable security definer set search_path = public as $$ select coalesce((_setting('governance_closed_papers') #>> '{}')::boolean, false) $$;
create function _gov_item_closed(i agenda_items) returns boolean
language sql stable security definer set search_path = public as $$
  select i.action_type = 'closed' or exists (select 1 from agenda_sections s where s.id = i.section and s.kind = 'closed') $$;
-- Released to this trustee, for an item still on a meeting that has not passed
create function _gov_closed_paper_open(p_paper uuid, p_member uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select _gov_closed_on() and exists (select 1 from closed_papers c join closed_paper_releases r on r.paper = c.id and r.member = p_member
    join board_members b on b.id = r.member and b.active join agenda_items i on i.id = c.item and i.status <> 'Withdrawn'
    join board_meetings m on m.id = i.meeting and m.status in ('Planned', 'Posted') and m.meeting_date >= _gov_today()
   where c.id = p_paper and c.removed_at is null)
$$;

-- Where a private file goes, and whether the caller may put one there. Later kinds are added by the migration that needs them.
create function _board_file_may_add(p_kind text, p_ref uuid) returns text
language plpgsql stable security definer set search_path = public as $$
begin
  if p_kind = 'closed' then
    if not _gov_closed_on() then return 'Closed-session papers are off. They stay off until counsel agrees and Settings turns them on.'; end if;
    if not _gov_can('governance.closed.manage') then return 'A Manager in Board Services files a closed-session paper.'; end if;
    if not exists (select 1 from agenda_items i where i.id = p_ref and i.status <> 'Withdrawn' and _gov_item_closed(i)) then return 'Choose an item in a closed section.'; end if;
    return null;
  end if;
  return 'There is no such place for a file.';
end $$;
create function board_file_path(p_kind text, p_ref uuid, p_sha256 text, p_ext text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare why text := _board_file_may_add(p_kind, p_ref); ext text := lower(trim(coalesce(p_ext, '')));
begin
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if lower(coalesce(p_sha256, '')) !~ '^[0-9a-f]{64}$' or ext not in ('pdf', 'png', 'jpg', 'jpeg', 'docx', 'xlsx', 'pptx') then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a PDF, a picture, or a Word, Excel or PowerPoint file.');
  end if;
  return jsonb_build_object('allowed', true, 'bucket', 'board-files', 'path', format('%s/%s/%s/%s.%s', current_org(), p_kind, p_ref, lower(p_sha256), ext));
end $$;

create function _board_file_may_read(p_kind text, p_ref uuid, p_name text) returns boolean
language plpgsql stable security definer set search_path = public as $$
begin
  if p_kind = 'closed' then   -- staff: only the head of Board Services, and only just after saying why
    return exists (select 1 from closed_papers c join closed_paper_log l on l.paper = c.id and l.person = current_person_id() and l.action = 'Opened' and l.at > now() - interval '5 minutes'
                    where c.item = p_ref and c.path = p_name and c.removed_at is null) and _gov_can('governance.closed.read');
  end if;
  return false;
end $$;
create function board_file_access(p_name text, p_write boolean) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare part text[] := string_to_array(coalesce(p_name, ''), '/'); was text := coalesce(current_setting('k12.org', true), ''); ok boolean;
begin
  if auth.uid() is null or array_length(part, 1) <> 4 or part[1] !~ '^[0-9a-f-]{36}$' or part[3] !~ '^[0-9a-f-]{36}$' or part[4] !~ '^[0-9a-f]{64}\.[a-z]{3,4}$' then return false; end if;
  if part[1] = current_org()::text and current_person_id() is not null then
    if p_write then return _board_file_may_add(part[2], part[3]::uuid) is null; end if;
    if _board_file_may_read(part[2], part[3]::uuid, p_name) then return true; end if;
  end if;
  if p_write or part[2] <> 'closed' or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then return false; end if;
  perform set_config('k12.org', part[1], true);   -- a trustee has no district of their own: the path names it
  ok := exists (select 1 from closed_papers c join board_members b on b.auth_user_id = auth.uid() and b.active where c.path = p_name and _gov_closed_paper_open(c.id, b.id));
  perform set_config('k12.org', was, true);
  return ok;
end $$;
drop policy if exists board_files_insert on storage.objects;
drop policy if exists board_files_read on storage.objects;
create policy board_files_insert on storage.objects for insert to authenticated with check (bucket_id = 'board-files' and (select public.board_file_access(name, true)));
create policy board_files_read on storage.objects for select to authenticated using (bucket_id = 'board-files' and (select public.board_file_access(name, false)));

create function file_closed_paper(p_item uuid, p_title text, p_sha256 text, p_path text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.closed.manage', 'board_services'); why text; pid uuid; m board_meetings; t text := left(trim(coalesce(p_title, '')), 200);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  why := _board_file_may_add('closed', p_item);
  if why is not null then return refuse('governance.closed.manage', why); end if;
  if t = '' then return refuse('governance.closed.manage', 'Give the paper a title.'); end if;
  if coalesce(p_path, '') !~ ('^' || current_org() || '/closed/' || p_item || '/' || lower(coalesce(p_sha256, 'x')) || '\.[a-z]{3,4}$') then return refuse('governance.closed.manage', 'That file is not where a closed-session paper is kept.'); end if;
  insert into closed_papers (item, title, sha256, path, filed_by) values (p_item, t, lower(p_sha256), p_path, current_person_id()) on conflict (org_id, item, sha256) where removed_at is null do nothing returning id into pid;
  if pid is null then return refuse('governance.closed.manage', 'That file is already filed for this item.'); end if;
  insert into closed_paper_log (paper, person, action) values (pid, current_person_id(), 'Filed');
  select b.* into m from agenda_items i join board_meetings b on b.id = i.meeting where i.id = p_item;
  perform write_audit('governance.closed.paper.file', 'Allowed', format('a closed-session paper for the %s meeting', coalesce(m.meeting_date::text, 'unplaced')));
  return a || jsonb_build_object('id', pid);
end $$;

create function release_closed_paper(p_paper uuid, p_members uuid[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.closed.read', 'board_services'); c closed_papers; n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _gov_closed_on() then return refuse('governance.closed.read', 'Closed-session papers are off. They stay off until counsel agrees and Settings turns them on.'); end if;
  select * into c from closed_papers where id = p_paper and removed_at is null for update;
  if not found then return refuse('governance.closed.read', 'No such paper.'); end if;
  if c.filed_by = current_person_id() then return refuse('governance.closed.read', 'Someone other than the person who filed it releases it.'); end if;
  if exists (select 1 from unnest(coalesce(p_members, '{}')) x where not exists (select 1 from board_members b where b.id = x and b.active)) then return refuse('governance.closed.read', 'Choose trustees who are on the Board now.'); end if;
  delete from closed_paper_releases where paper = c.id and not member = any (coalesce(p_members, '{}'));
  insert into closed_paper_releases (paper, member, released_by) select c.id, x, current_person_id() from (select distinct unnest(p_members) x) y on conflict (org_id, paper, member) do nothing;
  select count(*) into n from closed_paper_releases where paper = c.id;
  insert into closed_paper_log (paper, person, action, purpose) values (c.id, current_person_id(), 'Released',
    coalesce((select string_agg(b.name, ', ' order by b.name) from closed_paper_releases r join board_members b on b.id = r.member where r.paper = c.id), 'no one'));
  perform write_audit('governance.closed.paper.release', 'Allowed', format('a closed-session paper is open to %s trustee(s)', n));
  return a || jsonb_build_object('released', n);
end $$;

create function remove_closed_paper(p_paper uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.closed.manage', 'board_services');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_reason), '') = '' then return refuse('governance.closed.manage', 'Say why it is taken back.'); end if;
  update closed_papers set removed_at = now(), removed_by = current_person_id(), removed_reason = trim(p_reason) where id = p_paper and removed_at is null;
  if not found then return refuse('governance.closed.manage', 'No such paper.'); end if;
  insert into closed_paper_log (paper, person, action, purpose) values (p_paper, current_person_id(), 'Taken back', trim(p_reason));
  perform write_audit('governance.closed.paper.remove', 'Allowed', trim(p_reason));
  return a;
end $$;

create function open_closed_paper(p_paper uuid, p_purpose text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.closed.read', 'board_services'); c closed_papers;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_purpose, ''))) < 8 then return refuse('governance.closed.read', 'Say why you are opening it, in at least eight characters.'); end if;
  select * into c from closed_papers where id = p_paper and removed_at is null;
  if not found then return refuse('governance.closed.read', 'No such paper.'); end if;
  insert into closed_paper_log (paper, person, action, purpose) values (c.id, current_person_id(), 'Opened', trim(p_purpose));
  return a || jsonb_build_object('bucket', 'board-files', 'path', c.path, 'title', c.title, 'name', _gov_file_name(c.title, c.path), 'sha256', c.sha256);
end $$;

create function _gov_trustee_closed(p_member uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title, 'item', i.title, 'meeting', m.id, 'date', m.meeting_date, 'kind', m.kind) order by m.meeting_date, i.position, c.title), '[]')
    from closed_papers c join agenda_items i on i.id = c.item join board_meetings m on m.id = i.meeting where _gov_closed_paper_open(c.id, p_member)
$$;
create function trustee_closed_paper(p_district text, p_paper uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := _gov_trustee_for(p_district); c closed_papers;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in as a trustee.'); end if;
  if not _gov_closed_paper_open(p_paper, me) then return jsonb_build_object('allowed', false, 'reason', 'That paper is not open to you. Ask the head of Board Services.'); end if;
  update closed_papers set opens = opens + 1 where id = p_paper returning * into c;
  return jsonb_build_object('allowed', true, 'bucket', 'board-files', 'path', c.path, 'title', c.title, 'name', _gov_file_name(c.title, c.path), 'sha256', c.sha256);
end $$;
do $$ begin
  perform pg_temp.swap('trustee_home(text)', $x$    'training', _gov_training_status(me));$x$, $x$    'closed_papers', _gov_trustee_closed(me), 'training', _gov_training_status(me));$x$);
end $$;

-- ================================================================== Policy, for staff and the public
alter table board_policies add column public boolean not null default false, add column public_by uuid references people(id), add column public_at timestamptz;
comment on column board_policies.public is 'On the district''s public policy page. A person in Board Services decides it; policy text is often licensed (0362).';

create function set_policy_public(p_policies uuid[], p_public boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.policy.manage', 'board_services'); n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if cardinality(coalesce(p_policies, '{}')) = 0 or p_public is null then return refuse('governance.policy.manage', 'Choose at least one policy.'); end if;
  update board_policies p set public = p_public, public_by = current_person_id(), public_at = now()
   where p.id = any (p_policies) and p.public is distinct from p_public and (not p_public or p.status = 'In force');
  get diagnostics n = row_count;
  perform write_audit('governance.policy.public', 'Allowed', format('%s policies %s the public page', n, case when p_public then 'put on' else 'taken off' end));
  return a || jsonb_build_object('changed', n);
end $$;

create function _gov_policy_rows(p_q text, p_public boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  with q as (select nullif(lower(trim(p_q)), '') s)
  select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'code', p.code, 'kind', p.kind, 'title', _hire_strip(p.title), 'adopted_on', v.adopted_on, 'version', v.version_no, 'has_text', v.body is not null,
      'found_in', case when (select s from q) is null then null when position((select s from q) in lower(p.code || ' ' || p.title)) > 0 then 'title' else 'text' end) order by p.code, p.kind), '[]')
    from board_policies p join policy_versions v on v.policy = p.id and v.status = 'In force'
   where p.status = 'In force' and (not p_public or p.public)
     and ((select s from q) is null or position((select s from q) in lower(p.code || ' ' || p.title)) > 0 or position((select s from q) in lower(coalesce(v.body, ''))) > 0)
$$;
create function _gov_policy_text(p_id uuid, p_public boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'id', p.id, 'code', p.code, 'kind', p.kind, 'title', _hire_strip(p.title), 'adopted_on', v.adopted_on, 'version', v.version_no, 'body', v.body, 'sample', p.sample)
    from board_policies p join policy_versions v on v.policy = p.id and v.status = 'In force' where p.id = p_id and p.status = 'In force' and (not p_public or p.public)
$$;

-- Every staff member reads every adopted policy
create function district_policies(p_q text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'District policy is for the district''s staff here. The public reads it on the district''s own page.'); end if;
  return jsonb_build_object('allowed', true, 'q', nullif(trim(p_q), ''), 'policies', _gov_policy_rows(p_q, false));
end $$;
create function district_policy(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your staff account.'); end if;
  return coalesce(_gov_policy_text(p_id, false), jsonb_build_object('allowed', false, 'reason', 'That policy is not in force, or there is no such policy.'));
end $$;

-- The public reads the ones a person marked public, with no sign-in
create function public_policies(p_district text, p_q text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o record;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false, 'open', false); end if;
  perform set_config('k12.org', o.id::text, true);
  return jsonb_build_object('found', true, 'open', exists (select 1 from board_policies where public and status = 'In force'), 'q', nullif(trim(p_q), ''), 'policies', _gov_policy_rows(left(p_q, 100), true));
end $$;
create function public_policy(p_district text, p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o record;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such district.'); end if;
  perform set_config('k12.org', o.id::text, true);
  return coalesce(_gov_policy_text(p_id, true), jsonb_build_object('allowed', false, 'reason', 'That policy is not on the public page. Ask the district for it.'));
end $$;

do $$ begin
  perform pg_temp.swap('governance_policies(text)', $x$'status', p.status,$x$, $x$'status', p.status, 'public', p.public,$x$);
  perform pg_temp.swap('governance_policy(uuid)', $x$'status', p.status, 'sample', p.sample) from board_policies p$x$, $x$'status', p.status, 'public', p.public, 'sample', p.sample) from board_policies p$x$);
  perform pg_temp.swap('_gc_g_policies(text,text)', $x$                           || coalesce(' · Revision: ' || lower(x ->> 'revision'), ''),$x$,
    $x$                           || coalesce(' · Revision: ' || lower(x ->> 'revision'), '') || case when (x ->> 'public')::boolean then ' · Public' else '' end,$x$);
  perform pg_temp.swap('_gc_g_policies(text,text)', $x$        '{"submit": "Save", "done": "Saved.", "intro": "This does not change the text."}');$x$,
    $x$        '{"submit": "Save", "done": "Saved.", "intro": "This does not change the text."}');
    acts := acts || case when (p ->> 'public')::boolean
      then _gc_a('public', 'Take it off the public page', 'set_policy_public', jsonb_build_object('p_policies', jsonb_build_array(p ->> 'id'), 'p_public', false), '[]', '{"done": "Off the public page. Staff still read it."}')
      else _gc_a('public', 'Put it on the public page', 'set_policy_public', jsonb_build_object('p_policies', jsonb_build_array(p ->> 'id'), 'p_public', true), '[]',
        '{"submit": "Put it on the page", "confirm": "Anyone can read it, without a sign-in. Check first that the district may publish this text: policy text is often licensed.", "done": "On the public page."}') end;$x$);
  perform pg_temp.swap('_gc_g_packets(text)', $x$jsonb_build_object('title', d ->> 'title', 'detail', left(d ->> 'sha256', 12))$x$,
    $x$jsonb_build_object('title', d ->> 'title', 'detail', case when (d ->> 'file')::boolean then 'Opened ' || _gc_n((d ->> 'opens')::int, 'time', 'times') || ' by trustees' else 'No file is stored: trustees see the title only' end)$x$);
  perform pg_temp.swap('_gc_g_packets(text)', $x$from jsonb_array_elements(coalesce(i -> 'documents', '[]')) d)))
          order by (i ->> 'position')::int)$x$, $x$from jsonb_array_elements(coalesce(i -> 'documents', '[]')) d),
          'actions', (select coalesce(jsonb_agg(_gc_a('paper-' || (d ->> 'id'), 'Open ' || (d ->> 'title'), 'board_paper', jsonb_build_object('p_packet', p_ref, 'p_document', d ->> 'id'), '[]', '{"kind": "paper", "done": "Opened."}')), '[]')
                        from jsonb_array_elements(coalesce(i -> 'documents', '[]')) d where (d ->> 'file')::boolean)))
          order by (i ->> 'position')::int)$x$);
  perform pg_temp.swap('_district_portals()', $x$      jsonb_build_object('key', 'trustee', 'name', 'Trustee portal',$x$, $x$      jsonb_build_object('key', 'policies', 'name', 'Board policies',
        'open', exists (select 1 from org_stacks where stack_id = 'governance') and exists (select 1 from board_policies where public and status = 'In force'),
        'blurb', 'The policies the Board of Trustees has adopted, with a search and the date each was adopted.'),
      jsonb_build_object('key', 'trustee', 'name', 'Trustee portal',$x$);
  perform pg_temp.swap('_settings_start_unanswered()', $x$('governance_public_url', '""'),$x$, $x$('governance_public_url', '""'), ('governance_closed_papers', 'false'),$x$);
end $$;

-- ================================================================== The screens, one answer for the website and the phone
-- 'District policies' (every staff member, in the Employee Stack) and 'Closed papers' (Board Services Manager and above)
create function _gov_desk_policies(p_ref text, p_q text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o jsonb; ps jsonb;
begin
  if p_ref is not null then
    if p_ref !~ '^[0-9a-f-]{36}$' then return null; end if;
    o := district_policy(p_ref::uuid);
    if not (o ->> 'allowed')::boolean then return o; end if;
    return jsonb_build_object('title', (o ->> 'code') || ' (' || upper(o ->> 'kind') || ') ' || (o ->> 'title'),
      'intro', coalesce('Adopted ' || _gc_day((o ->> 'adopted_on')::date), 'No adoption date on file') || '. Version ' || (o ->> 'version') || ', in force.',
      'sections', jsonb_build_array(_gc_sec('The policy', '[]', 'The text is not on file here. Ask Board Services for the adopted copy.', jsonb_build_object('text', o ->> 'body'))));
  end if;
  o := district_policies(p_q);
  if not (o ->> 'allowed')::boolean then return o; end if;
  ps := o -> 'policies';
  return jsonb_build_object('title', 'District policies', 'intro', 'Every policy the Board has adopted and that is in force today, as it reads now.',
    'search', jsonb_build_object('prompt', 'Search codes, titles and text', 'q', o ->> 'q'),
    'sections', (select coalesce(jsonb_agg(_gc_sec('Section ' || sec, rws) order by sec), '[]') from (
      select left(x ->> 'code', 1) sec, jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', (x ->> 'code') || ' (' || upper(x ->> 'kind') || ') ' || (x ->> 'title'),
          'detail', concat_ws(' · ', coalesce('Adopted ' || _gc_day((x ->> 'adopted_on')::date), 'No adoption date on file'), case when not (x ->> 'has_text')::boolean then 'No text on file' end, case when x ->> 'found_in' = 'text' then 'Found in the text' end),
          'open', jsonb_build_object('screen', 'District policies', 'ref', x ->> 'id'))) order by x ->> 'code') rws from jsonb_array_elements(ps) x group by 1) z),
    'empty', case when jsonb_array_length(ps) = 0 then case when p_q is null then 'No adopted policy is on file yet.' else 'No adopted policy matches.' end end);
end $$;

create function _gov_desk_closed_papers() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare mg boolean := _gov_can('governance.closed.manage'); rd boolean := _gov_can('governance.closed.read'); live boolean := _gov_closed_on(); trustees jsonb;
begin
  if not (mg or rd) then return null; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', _hire_strip(name)) order by name), '[]') into trustees from board_members where active;
  return jsonb_build_object('title', 'Closed-session papers', 'private', true,
    'intro', 'Papers for items in a closed section. They are kept apart from the district''s documents. One person files a paper, a different person releases it to the trustees they name, and it closes when the meeting day is over.',
    'note', case when live then 'Who may see a closed-session paper is a question for counsel. Trustees'' looks are counted, never named.'
                 else 'This is off. Who may see a closed-session paper, and when, needs counsel first. A Manager turns it on under Settings.' end,
    'sections', (select coalesce(jsonb_agg(_gc_sec(_gc_day(z.meeting_date) || ' ' || z.kind || ' meeting', z.rws) order by z.meeting_date), '[]') from (
      select m.id, m.meeting_date, m.kind, jsonb_agg(_gc_row(jsonb_build_object('id', i.id, 'title', i.title, 'detail', coalesce(s.title, 'Closed session') || coalesce(' · Held under ' || s.closed_under, ''),
          'status', (select case when count(*) = 0 then 'No papers' else _gc_n(count(*), 'paper', 'papers') end from closed_papers c where c.item = i.id and c.removed_at is null),
          'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', c.title, 'detail', concat_ws(' · ', 'Filed ' || _gc_when(c.filed_at) || coalesce(' by ' || (select _hire_strip(full_name) from people where id = c.filed_by), ''),
                       coalesce('Open to ' || (select string_agg(_hire_strip(b.name), ', ' order by b.name) from closed_paper_releases r join board_members b on b.id = r.member where r.paper = c.id), 'Not released to any trustee'),
                       'opened ' || _gc_n(c.opens, 'time', 'times'))) order by c.filed_at), '[]') from closed_papers c where c.item = i.id and c.removed_at is null),
          'actions', case when mg and live then jsonb_build_array(_gc_a('file', 'File a paper', 'file_closed_paper', jsonb_build_object('p_item', i.id),
                jsonb_build_array(_gc_f('title', 'Title of the paper', 'text', true, null, '{"arg": "p_title"}')),
                jsonb_build_object('kind', 'upload', 'place', jsonb_build_object('kind', 'closed', 'ref', i.id), 'submit', 'File', 'done', 'Filed. No trustee sees it until someone else releases it.',
                  'intro', 'The file goes to a private place that only the head of Board Services and the trustees it is released to can read.'))) else '[]'::jsonb end
            || (select coalesce(jsonb_agg(x.a order by x.at), '[]') from (
                 select c.filed_at at, _gc_a('release-' || c.id, 'Release ' || c.title, 'release_closed_paper', jsonb_build_object('p_paper', c.id, 'p_members', '[]'::jsonb),
                     (select coalesce(jsonb_agg(_gc_f('t' || k, t ->> 'name', 'yesno', true, case when exists (select 1 from closed_paper_releases r where r.paper = c.id and r.member::text = t ->> 'id') then 'Yes' else 'No' end,
                         jsonb_build_object('arg', 'p_members', 'as', 'flag', 'item', t ->> 'id')) order by k), '[]') from jsonb_array_elements(trustees) with ordinality y(t, k)),
                     '{"title": "Release to trustees", "submit": "Release", "style": "primary", "confirm": "Each trustee marked Yes can open this paper until the meeting day is over. A trustee marked No cannot.", "done": "Open to {released} trustees."}') a
                   from closed_papers c where c.item = i.id and c.removed_at is null and rd and live and c.filed_by is distinct from current_person_id()
                 union all select c.filed_at, _gc_a('open-' || c.id, 'Open ' || c.title, 'open_closed_paper', jsonb_build_object('p_paper', c.id),
                     jsonb_build_array(_gc_f('why', 'Why you are opening it', 'long', true, null, '{"arg": "p_purpose", "help": "At least eight characters. It is logged with your name."}')),
                     '{"kind": "paper", "submit": "Open", "done": "Opened. The look is logged."}') from closed_papers c where c.item = i.id and c.removed_at is null and rd
                 union all select c.filed_at, _gc_a('back-' || c.id, 'Take back ' || c.title, 'remove_closed_paper', jsonb_build_object('p_paper', c.id),
                     jsonb_build_array(_gc_f('why', 'Why', 'long', true, null, '{"arg": "p_reason"}')), '{"submit": "Take it back", "style": "destructive", "done": "Taken back. No trustee can open it."}')
                   from closed_papers c where c.item = i.id and c.removed_at is null and mg) x))) order by i.position) rws
        from agenda_items i join board_meetings m on m.id = i.meeting left join agenda_sections s on s.id = i.section
       where i.status <> 'Withdrawn' and _gov_item_closed(i) and m.status in ('Planned', 'Posted') and m.meeting_date >= _gov_today() group by m.id, m.meeting_date, m.kind) z),
    'empty', case when not exists (select 1 from agenda_items i join board_meetings m on m.id = i.meeting where i.status <> 'Withdrawn' and _gov_item_closed(i) and m.status in ('Planned', 'Posted') and m.meeting_date >= _gov_today())
                  then 'No meeting ahead has an item in a closed section.' end);
end $$;

-- The reader these screens share. 0363 and 0364 add to it.
create function _gov_desk(p_screen text, p_ref text, p_q text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  r := case p_screen when 'District policies' then _gov_desk_policies(p_ref, p_q) when 'Closed papers' then _gov_desk_closed_papers() end;
  if r is null then return jsonb_build_object('allowed', false, 'reason', case when p_ref is not null then 'That record is not available to you, or it is no longer there.' else 'Your role does not include this screen.' end); end if;
  return jsonb_build_object('allowed', true, 'screen', p_screen, 'stack', 'governance', 'ref', p_ref) || r;
end $$;
do $$ begin
  perform pg_temp.swap('governance_app_screen(text,text,text)', $x$  if p_screen is null or p_screen not in ($x$,
    $x$  if p_screen in ('District policies', 'Closed papers') then return _gov_desk(p_screen, ref, q); end if;
  if p_screen is null or p_screen not in ($x$);
  perform pg_temp.swap('_campus_app_may(text,text)', $x$  if p_screen in ('My day', 'My HR', 'Absences') then return true; end if;$x$,
    $x$  if p_screen in ('My day', 'My HR', 'Absences', 'District policies') then return true; end if;$x$);
end $$;

insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'District policies', array[]::text[]),
  ('governance', 'Closed papers', array['part:manager']::text[]);
select _register_app_screen('campus', 'District policies', 'Employee', 'District policies', 'books.vertical', '_campus_app_may(text,text)', 62);
select _register_app_screen('governance', 'Closed papers', 'Board and Governance', 'Closed-session papers', 'lock.doc.fill', '_app_menu_may(text,text)', 95);

revoke all on function _gov_docs_with_files(jsonb), _gov_file_name(text, text), _gov_packet_paper(uuid, uuid), trustee_paper(text, uuid, uuid), board_paper(uuid, uuid), trustee_file_access(text),
  _gov_closed_on(), _gov_item_closed(agenda_items), _gov_closed_paper_open(uuid, uuid), _board_file_may_add(text, uuid), board_file_path(text, uuid, text, text), _board_file_may_read(text, uuid, text), board_file_access(text, boolean),
  file_closed_paper(uuid, text, text, text), release_closed_paper(uuid, uuid[]), remove_closed_paper(uuid, text), open_closed_paper(uuid, text), _gov_trustee_closed(uuid), trustee_closed_paper(text, uuid),
  set_policy_public(uuid[], boolean), _gov_policy_rows(text, boolean), _gov_policy_text(uuid, boolean), district_policies(text), district_policy(uuid), public_policies(text, text), public_policy(text, uuid),
  _gov_desk_policies(text, text), _gov_desk_closed_papers(), _gov_desk(text, text, text) from public, anon;
grant execute on function trustee_paper(text, uuid, uuid), board_paper(uuid, uuid), trustee_file_access(text), board_file_path(text, uuid, text, text), board_file_access(text, boolean), file_closed_paper(uuid, text, text, text),
  release_closed_paper(uuid, uuid[]), remove_closed_paper(uuid, text), open_closed_paper(uuid, text), trustee_closed_paper(text, uuid), set_policy_public(uuid[], boolean), district_policies(text), district_policy(uuid) to authenticated;
grant execute on function public_policies(text, text), public_policy(text, uuid) to anon, authenticated;

select _hand_functions_to_app();
