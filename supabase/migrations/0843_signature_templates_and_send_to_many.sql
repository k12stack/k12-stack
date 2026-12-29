-- 0843: signature templates with roles, one document to many people, and a signer's name or email put right after sending.
-- (Build 2, the closest areas: signatures)
--
-- Templates. A prepared envelope is saved as a template: its PDF, its words and its boxes, with each signer turned into a role
-- ("Employee", "Principal"). Whoever uses it fills in the roles and sends. The PDF is not copied: every envelope made from the
-- template points at the one stored file, which is kept by its fingerprint and never written over. A template is its maker's own
-- until they share it, and then any member of staff may use it, open its PDF included. Contract review (0311) still holds: it
-- goes by the file's fingerprint and by the kind of record, and a template keeps the kind it was made for.
--
-- One to many. One role goes to many people and each gets an envelope of their own; the other roles are the same person on each.
-- The list comes from the staff (everyone, a campus, a department, a job title) or from a sheet of names read in the browser.
-- The first few go at once. The rest go from the open page or the hourly signature timer (0204), never more in a day than the
-- district allows and never past half of its daily email limit, so the district's other emails are not lost (an email past that
-- limit is dropped, not kept for later). There is no new timer. A second press sends nothing twice: a send is known by its key,
-- and each person on it has one row that takes one envelope. The sender hears once, at the end, not once for each person.
--
-- A signer put right. While an envelope is out, its sender may change the name or email of someone who has not signed yet. The
-- old link stops, a new one goes to the right address, and what the person before had started (a code, their consent) is
-- cleared. The change is an entry in the envelope's signing history, which is printed on the certificate. No one who has
-- signed can be changed.
--
-- Law (not legal advice): nothing here changes what makes a signature count (0204). Each signer still agrees on the page first.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0843: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ who may, how many, and the one notice
insert into authority_rules (action, level_min, note, org_id)
select 'core.signatures.send_many', 2, 'A Manager or above, or a principal, sends one document to many people to sign', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'core.signatures.send_many');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, v.k, v.v, 'District practice.', 'Signatures', v.l, v.d, 'number', 'cfo', v.lo, v.hi from organizations o, (values
  ('signature_batch_limit', '200'::jsonb, 'Most people one send can go to', 'One document can go to this many people at once, each with an envelope of their own (10 to 2,000).', 10, 2000),
  ('signature_batch_daily', '75'::jsonb, 'Most of these envelopes in a day', 'The rest wait and go the next day. K12 Stack also stops for the day when half of the district''s daily email limit is used, so other emails still go out (5 to 1,000).', 5, 1000)) v(k, v, l, d, lo, hi)
on conflict do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.signature_batch_done', 'core', 'A document you sent to many people is finished', false, '{inapp}', 'Finished: {title}', '{signed} of {of} signed. Open the list to see who did not.', '#/signatures?b={batch}')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ tables
create table sig_templates (
  id            uuid primary key default gen_random_uuid(),
  name          text not null check (length(trim(name)) between 1 and 120),
  title         text not null check (length(trim(title)) between 1 and 200),
  message       text check (message is null or length(message) <= 2000),
  file_name     text, file_path text not null, file_sha256 text not null check (file_sha256 ~ '^[0-9a-f]{64}$'), file_bytes bigint,
  pages         jsonb not null,
  roles         jsonb not null,        -- [{key, name, role, step, verify, person}]; person is set when the same employee always fills it
  fields        jsonb not null,        -- [{role, kind, page, x, y, w, h, required, label}]
  link_days     int not null default 30, reminder_days int not null default 3,
  source_stack  text, source_kind text, -- the kind of record it was made for, so a contract stays a contract
  shared        boolean not null default false,
  sample        boolean not null default false,
  created_by    uuid not null default current_person_id(),
  created_at    timestamptz not null default now(), updated_at timestamptz not null default now(),
  taken_out_at  timestamptz, taken_out_by uuid
);
select _org_table('sig_templates');

create table sig_batches (
  id          uuid primary key default gen_random_uuid(),
  template    uuid not null references sig_templates(id),
  title       text not null, message text,
  role        text not null,           -- the template's role each person fills
  others      jsonb not null default '[]',
  for_whom    text not null,
  people      int not null,
  created_by  uuid not null default current_person_id(),
  created_at  timestamptz not null default now(),
  stopped_at  timestamptz, stopped_by uuid, stop_reason text,
  told_at     timestamptz
);
select _org_table('sig_batches');
create index on sig_batches (org_id, created_by, created_at desc);

create table sig_batch_people (
  id        bigint generated always as identity primary key,
  batch     uuid not null references sig_batches(id) on delete cascade,
  person    uuid, name text not null, email text,
  envelope  uuid references sig_envelopes(id) on delete set null,
  sent_at   timestamptz,
  problem   text                       -- why it did not go, in plain words
);
select _org_table('sig_batch_people');
create unique index on sig_batch_people (batch, lower(email));
create index sig_batch_people_waiting on sig_batch_people (org_id, batch) where envelope is null and problem is null;

alter table sig_envelopes add column template uuid references sig_templates(id) on delete set null, add column batch uuid references sig_batches(id) on delete set null;
create index sig_envelopes_batch on sig_envelopes (batch) where batch is not null;
create index sig_envelopes_template on sig_envelopes (template, file_path) where template is not null;

-- ------------------------------------------------------------------ helpers
create function _sig_staff() returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and coalesce(current_level(), -1) between 1 and 5
$$;
-- A template the person may use now: their own, or one that is shared
create function _sig_template(p_id uuid) returns sig_templates language sql stable security definer set search_path = public as $$
  select t from sig_templates t where t.id = p_id and t.taken_out_at is null and _sig_staff() and (t.shared or t.created_by = current_person_id())
$$;
create function _sig_num(p_key text, p_else int) returns int language sql stable security definer set search_path = public as $$
  select coalesce((_setting(p_key) #>> '{}')::int, p_else)
$$;

-- The PDF of a template, and of an envelope made from one, opens for those who may use it or see it
select pg_temp.swap('signature_file_access(text,boolean)', $x$  if e.id is null or current_person_id() is null then return false; end if;$x$,
$x$  if current_person_id() is null then return false; end if;
  if not p_write and (exists (select 1 from sig_templates t where t.file_path = p_name and t.taken_out_at is null and _sig_staff() and (t.shared or t.created_by = current_person_id()))
       or exists (select 1 from sig_envelopes x where x.template is not null and x.file_path = p_name and _sig_can_see(x.id) and (x.status <> 'Draft' or x.created_by = current_person_id()))) then return true; end if;
  if e.id is null then return false; end if;$x$);

-- What signature_send checks and does, for one draft; null when it went, or why it did not
create function _sig_send(e sig_envelopes) returns text language plpgsql security definer set search_path = public as $$
declare bad text; n int;
begin
  if e.file_path is null then return 'Add the PDF to be signed first.'; end if;
  bad := _contract_gate(e);
  if bad is not null then return bad; end if;
  if not exists (select 1 from sig_recipients where envelope = e.id and role = 'Signer') then return 'Name at least one signer.'; end if;
  select string_agg(r.name, ', ' order by r.step, r.name) into bad from sig_recipients r
   where r.envelope = e.id and r.role = 'Signer' and not exists (select 1 from sig_fields f where f.recipient = r.id and f.kind = 'Signature');
  if bad is not null then return 'Place a signature field for every signer. Missing: ' || bad || '.'; end if;
  update sig_envelopes set status = 'Sent', sent_at = now(), expires_at = now() + make_interval(days => link_days) where id = e.id and status = 'Draft' returning * into e;
  get diagnostics n = row_count;
  if n = 0 then return 'This envelope was sent already.'; end if;
  perform _sig_log(e.id, 'sent', format('%s signer(s), %s copy recipient(s); open until %s', (select count(*) from sig_recipients where envelope = e.id and role = 'Signer'),
    (select count(*) from sig_recipients where envelope = e.id and role = 'Copy'), to_char(e.expires_at at time zone _tz(), 'YYYY-MM-DD')), null, case when current_person_id() is null then 'K12 Stack' end);
  perform _publish('core.signature.sent', jsonb_build_object('envelope', e.id, 'title', e.title,
    'source', jsonb_build_object('stack', e.source_stack, 'kind', e.source_kind, 'id', e.source_id, 'ref', e.source_ref)), null);
  perform _sig_advance(e.id);
  return null;
end $$;
create or replace function signature_send(p_envelope uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); e sig_envelopes := _sig_mine_draft(p_envelope); bad text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null then return refuse('core.signatures.send', 'Only the sender sends an envelope, once, from a draft.'); end if;
  bad := _sig_send(e);
  if bad is not null then return refuse('core.signatures.send', bad); end if;
  return a || jsonb_build_object('id', e.id, 'expires_at', (select expires_at from sig_envelopes where id = e.id));
end $$;

-- Who fills each role, checked: {people: [...]} with a person, name, email, title and check for each, or {bad: why}
create function _sig_fill(t sig_templates, p_people jsonb, p_skip text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare ro jsonb; x jsonb; p people; nm text; em text; v text; code text; out_ jsonb := '[]';
begin
  if coalesce(jsonb_typeof(p_people), 'array') <> 'array' then return jsonb_build_object('bad', 'Say who fills each role.'); end if;
  for ro in select r from jsonb_array_elements(t.roles) r loop
    continue when ro ->> 'key' = p_skip;
    select y into x from jsonb_array_elements(coalesce(p_people, '[]')) y where y ->> 'role' = ro ->> 'key' limit 1;
    x := coalesce(x, '{}'); p := null;
    if coalesce(nullif(x ->> 'person', ''), case when nullif(trim(x ->> 'email'), '') is null then ro ->> 'person' end) is not null then
      select * into p from people where id::text = coalesce(nullif(x ->> 'person', ''), ro ->> 'person') and active;
      if p.id is null then return jsonb_build_object('bad', format('%s: choose an active member of staff. The one saved with the template may have left.', ro ->> 'name')); end if;
    end if;
    nm := coalesce(p.full_name, nullif(trim(x ->> 'name'), '')); em := lower(coalesce(p.email, nullif(trim(x ->> 'email'), '')));
    if nm is null and em is null and ro ->> 'role' = 'Copy' then continue; end if;   -- a copy is a courtesy: leave it empty and none goes
    if nm is null then return jsonb_build_object('bad', format('Name who fills the role %s.', ro ->> 'name')); end if;
    if em is null or em !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('bad', format('%s has no email address K12 Stack can send to.', nm)); end if;
    v := case when ro ->> 'role' = 'Copy' then 'Link' when ro ->> 'verify' = 'Sign-in' and p.id is null then 'Email code' else ro ->> 'verify' end;
    code := nullif(trim(x ->> 'access_code'), '');
    if v = 'Access code' and length(coalesce(code, '')) < 4 then return jsonb_build_object('bad', format('Give %s an access code of at least 4 characters. Tell it to them yourself, not by email.', nm)); end if;
    out_ := out_ || jsonb_build_object('key', ro ->> 'key', 'role', ro ->> 'role', 'step', (ro ->> 'step')::int, 'person', p.id, 'name', left(nm, 120), 'email', em,
      'title', left(coalesce(nullif(trim(p.title), ''), ro ->> 'name'), 120), 'verify', v, 'access_code', code);
  end loop;
  return jsonb_build_object('people', out_);
end $$;

-- A draft from a template, for a sender who may be the person asking or, from the timer, whoever started a send to many
create function _sig_make(t sig_templates, p_id uuid, p_title text, p_message text, p_people jsonb, p_by uuid, p_batch uuid) returns sig_envelopes language plpgsql security definer set search_path = public as $$
declare e sig_envelopes; x jsonb; rid uuid; ids jsonb := '{}'; who text := (select full_name from people where id = p_by);
begin
  insert into sig_envelopes (id, title, message, link_days, reminder_days, source_stack, source_kind, file_name, file_path, file_sha256, file_bytes, pages, created_by, template, batch, sample)
  values (coalesce(p_id, gen_random_uuid()), left(coalesce(nullif(trim(p_title), ''), t.title), 200), nullif(left(trim(coalesce(p_message, '')), 2000), ''), t.link_days, t.reminder_days,
          t.source_stack, t.source_kind, t.file_name, t.file_path, t.file_sha256, t.file_bytes, t.pages, p_by, t.id, p_batch, t.sample) returning * into e;
  for x in select y from jsonb_array_elements(p_people) y loop
    rid := gen_random_uuid();
    insert into sig_recipients (id, envelope, role, step, person, name, email, title, verify, access_code_hash)
    values (rid, e.id, x ->> 'role', (x ->> 'step')::int, (x ->> 'person')::uuid, x ->> 'name', x ->> 'email', x ->> 'title', x ->> 'verify',
            case when x ->> 'verify' = 'Access code' then _sig_hash(rid::text || (x ->> 'access_code')) end);
    ids := ids || jsonb_build_object(x ->> 'key', rid);
  end loop;
  insert into sig_fields (envelope, recipient, kind, page, x, y, w, h, required, label)
  select e.id, (ids ->> (f ->> 'role'))::uuid, f ->> 'kind', (f ->> 'page')::int, (f ->> 'x')::numeric, (f ->> 'y')::numeric, (f ->> 'w')::numeric, (f ->> 'h')::numeric,
         (f ->> 'required')::boolean, f ->> 'label' from jsonb_array_elements(t.fields) f where ids ? (f ->> 'role');
  perform _sig_log(e.id, 'created', format('%s, from the template "%s"', e.title, t.name), null, who);
  perform _sig_log(e.id, 'document', format('%s, %s pages, SHA-256 %s', coalesce(e.file_name, 'document.pdf'), jsonb_array_length(e.pages), e.file_sha256), null, who);
  return e;
end $$;

-- ------------------------------------------------------------------ templates
create function _sig_website_kind(p_stack text, p_kind text) returns boolean language sql stable security definer set search_path = public as $$
  select _sig_website_only(jsonb_populate_record(null::sig_envelopes, jsonb_build_object('source_stack', p_stack, 'source_kind', p_kind)))
$$;

-- {envelope, name, title, message, shared, roles: [{recipient, name, stays}]} saves one of your own envelopes as a template;
-- {id, name, title, message, link_days, reminder_days, shared} changes a template's words. Both together put a new document in it.
create function signature_template_save(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); id_ uuid := nullif(p_fields ->> 'id', '')::uuid; ev uuid := nullif(p_fields ->> 'envelope', '')::uuid;
        t sig_templates; e sig_envelopes; ro jsonb; fl jsonb; bad text; nm text := trim(coalesce(p_fields ->> 'name', '')); ld int; rd int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(nm) not between 1 and 120 then return refuse('core.signatures.send', 'Give the template a name (up to 120 characters).'); end if;
  if id_ is not null then
    select * into t from sig_templates where id = id_ and taken_out_at is null and created_by = current_person_id() for update;
    if t.id is null then return refuse('core.signatures.send', 'Only the person who made a template changes it. Start from it and save your own.'); end if;
  end if;
  if ev is not null then
    select * into e from sig_envelopes where id = ev and created_by = current_person_id();
    if e.id is null then return refuse('core.signatures.send', 'A template is made from an envelope of your own.'); end if;
    if e.file_path is null then return refuse('core.signatures.send', 'Add the PDF first. A template keeps the document and its boxes.'); end if;
    select string_agg(r.name, ', ' order by r.step, r.name) into bad from sig_recipients r
     where r.envelope = e.id and r.role = 'Signer' and not exists (select 1 from sig_fields f where f.recipient = r.id and f.kind = 'Signature');
    if bad is not null then return refuse('core.signatures.send', 'Place a signature field for every signer first. Missing: ' || bad || '.'); end if;
    select jsonb_agg(jsonb_build_object('key', 'r' || q.n, 'recipient', q.id, 'name', q.label, 'role', q.role, 'step', q.step, 'verify', q.verify, 'person', q.keep) order by q.n) into ro
      from (select r.id, r.role, r.step, r.verify, row_number() over (order by r.role desc, r.step, r.name, r.id) n, left(nullif(trim(g ->> 'name'), ''), 60) label,
                   case when (g ->> 'stays')::boolean then r.person end keep
              from sig_recipients r left join jsonb_array_elements(coalesce(p_fields -> 'roles', '[]')) g on g ->> 'recipient' = r.id::text where r.envelope = e.id) q;
    if ro is null or not exists (select 1 from jsonb_array_elements(ro) r where r ->> 'role' = 'Signer') then return refuse('core.signatures.send', 'Name at least one signer first. Each becomes a role in the template.'); end if;
    if exists (select 1 from jsonb_array_elements(ro) r where r ->> 'name' is null) then return refuse('core.signatures.send', 'Name every role, such as Employee or Principal.'); end if;
    if (select count(distinct lower(r ->> 'name')) from jsonb_array_elements(ro) r) < jsonb_array_length(ro) then return refuse('core.signatures.send', 'Give each role a different name.'); end if;
    select coalesce(jsonb_agg(jsonb_build_object('role', r ->> 'key', 'kind', f.kind, 'page', f.page, 'x', f.x, 'y', f.y, 'w', f.w, 'h', f.h, 'required', f.required, 'label', f.label) order by f.page, f.y, f.x), '[]')
      into fl from sig_fields f join jsonb_array_elements(ro) r on r ->> 'recipient' = f.recipient::text where f.envelope = e.id;
    ro := (select jsonb_agg(r - 'recipient' order by o) from jsonb_array_elements(ro) with ordinality x(r, o));
  elsif id_ is null then
    return refuse('core.signatures.send', 'A template is made from an envelope of your own.');
  end if;
  ld := coalesce(nullif(p_fields ->> 'link_days', '')::int, e.link_days, t.link_days); rd := coalesce(nullif(p_fields ->> 'reminder_days', '')::int, e.reminder_days, t.reminder_days);
  if ld not between 3 and 90 then return refuse('core.signatures.send', 'An envelope stays open 3 to 90 days.'); end if;
  if rd not between 0 and 14 then return refuse('core.signatures.send', 'Reminders go every 1 to 14 days, or 0 for none.'); end if;
  if id_ is null then
    insert into sig_templates (name, title, message, file_name, file_path, file_sha256, file_bytes, pages, roles, fields, link_days, reminder_days, source_stack, source_kind, shared, sample)
    values (nm, left(coalesce(nullif(trim(p_fields ->> 'title'), ''), e.title), 200), nullif(left(trim(coalesce(p_fields ->> 'message', e.message, '')), 2000), ''),
            e.file_name, e.file_path, e.file_sha256, e.file_bytes, e.pages, ro, fl, ld, rd, e.source_stack, e.source_kind, coalesce((p_fields ->> 'shared')::boolean, false), e.sample) returning * into t;
  else
    update sig_templates set name = nm, title = left(coalesce(nullif(trim(p_fields ->> 'title'), ''), t.title), 200),
      message = case when p_fields ? 'message' then nullif(left(trim(coalesce(p_fields ->> 'message', '')), 2000), '') else t.message end,
      shared = coalesce((p_fields ->> 'shared')::boolean, t.shared), link_days = ld, reminder_days = rd, updated_at = now(),
      file_name = coalesce(e.file_name, t.file_name), file_path = coalesce(e.file_path, t.file_path), file_sha256 = coalesce(e.file_sha256, t.file_sha256), file_bytes = coalesce(e.file_bytes, t.file_bytes),
      pages = coalesce(e.pages, t.pages), roles = coalesce(ro, t.roles), fields = coalesce(fl, t.fields),
      source_stack = case when e.id is null then t.source_stack else coalesce(e.source_stack, t.source_stack) end, source_kind = case when e.id is null then t.source_kind else coalesce(e.source_kind, t.source_kind) end
     where id = t.id returning * into t;
  end if;
  return a || jsonb_build_object('id', t.id);
end $$;

create function signature_template_take_out(p_template uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; t sig_templates;
begin
  select * into t from sig_templates where id = p_template and taken_out_at is null;
  a := authorize(case when t.created_by = current_person_id() then 'core.signatures.send' else 'core.signatures.oversee' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if t.id is null then return refuse('core.signatures.send', 'That template is not there. It may have been taken out already.'); end if;
  if exists (select 1 from sig_batch_people w join sig_batches b on b.id = w.batch where b.template = t.id and b.stopped_at is null and w.envelope is null and w.problem is null) then
    return refuse('core.signatures.send', 'A send from this template is still going out. Wait for it, or stop it first.'); end if;
  update sig_templates set taken_out_at = now(), taken_out_by = current_person_id() where id = t.id;
  return a || jsonb_build_object('id', t.id);
end $$;

-- How many more can go out today in a send to many: the district's own number, and half of its daily email limit
create function _sig_batch_room() returns int language sql stable security definer set search_path = public as $$
  select greatest(0, least(
    _sig_num('signature_batch_daily', 75) - (select count(*) from sig_envelopes where batch is not null and sent_at > now() - interval '1 day'),
    case when (select kind from organizations where id = current_org()) = 'district'
         then _sig_num('email_daily_limit', 300) / 2 - (select count(*) from email_outbox where created_at > now() - interval '1 day' and status <> 'Skipped') end))::int
$$;
create function _sig_batch_json(b sig_batches) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', b.id, 'title', b.title, 'template', (select name from sig_templates where id = b.template), 'for_whom', b.for_whom, 'from', (select full_name from people where id = b.created_by),
      'mine', b.created_by = current_person_id(), 'at', b.created_at, 'people', b.people, 'waiting', w.waiting, 'not_sent', w.not_sent, 'sent', w.sent, 'signed', e.signed, 'out', e.out_, 'closed', e.closed,
      'stop_reason', b.stop_reason, 'state', case when b.stopped_at is not null then 'Stopped' when w.waiting > 0 then 'Sending' when e.out_ > 0 then 'Out for signature' else 'Finished' end)
    from (select count(*) filter (where envelope is null and problem is null) waiting, count(*) filter (where problem is not null) not_sent, count(*) filter (where envelope is not null) sent
            from sig_batch_people where batch = b.id) w,
         (select count(*) filter (where status = 'Completed') signed, count(*) filter (where status = 'Sent') out_, count(*) filter (where status in ('Declined', 'Voided', 'Expired')) closed
            from sig_envelopes where batch = b.id) e
$$;

create function signature_templates() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); all_ boolean := coalesce(current_level(), -1) between 4 and 5;
begin
  if not _sig_staff() then return jsonb_build_object('allowed', false, 'reason', 'Signatures are for district staff.'); end if;
  return jsonb_build_object('allowed', true, 'may_many', check_authority(me, 'core.signatures.send_many') is null, 'limit', _sig_num('signature_batch_limit', 200), 'today', _sig_batch_room(),
    'templates', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'title', t.title, 'message', t.message, 'link_days', t.link_days, 'reminder_days', t.reminder_days,
        'file', jsonb_build_object('name', t.file_name, 'path', t.file_path, 'pages', jsonb_array_length(t.pages)), 'boxes', jsonb_array_length(t.fields),
        'roles', (select jsonb_agg(r || jsonb_build_object('person_name', (select full_name from people where id::text = r ->> 'person' and active)) order by o) from jsonb_array_elements(t.roles) with ordinality x(r, o)),
        'shared', t.shared, 'mine', t.created_by = me, 'may_take_out', t.created_by = me or all_, 'from', (select full_name from people where id = t.created_by),
        'website_only', _sig_website_kind(t.source_stack, t.source_kind), 'sample', t.sample, 'updated_at', t.updated_at) order by lower(t.name), t.id), '[]')
      from sig_templates t where t.taken_out_at is null and (t.shared or t.created_by = me)),
    'sends', (select coalesce(jsonb_agg(_sig_batch_json(b) order by b.created_at desc), '[]')
                from (select * from sig_batches where created_by = me or all_ order by created_at desc limit 50) b));
end $$;

-- {people: [{role, person | name, email, access_code}], title, message, send, key}: a draft to finish, or sent at once.
-- key is a new id the screen makes once: a second press with the same key returns the same envelope.
create function signature_from_template(p_template uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); t sig_templates := _sig_template(p_template); f jsonb; e sig_envelopes; bad text; key_ uuid := nullif(p_fields ->> 'key', '')::uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if key_ is not null then
    perform pg_advisory_xact_lock(hashtextextended('sig_key:' || key_::text, 0));
    select * into e from sig_envelopes where id = key_ and created_by = current_person_id();
    if e.id is not null then return a || jsonb_build_object('id', e.id, 'sent', e.status <> 'Draft', 'again', true); end if;
  end if;
  if t.id is null then return refuse('core.signatures.send', 'That template is not there, or its maker has not shared it.'); end if;
  f := _sig_fill(t, p_fields -> 'people');
  if f ? 'bad' then return refuse('core.signatures.send', f ->> 'bad'); end if;
  if not coalesce((p_fields ->> 'send')::boolean, false) then
    e := _sig_make(t, key_, p_fields ->> 'title', coalesce(p_fields ->> 'message', t.message), f -> 'people', current_person_id(), null);
    return a || jsonb_build_object('id', e.id, 'sent', false);
  end if;
  begin
    e := _sig_make(t, key_, p_fields ->> 'title', coalesce(p_fields ->> 'message', t.message), f -> 'people', current_person_id(), null);
    bad := _sig_send(e);
    if bad is not null then raise exception using errcode = 'K1243', message = bad; end if;   -- nothing half made is left behind
  exception when sqlstate 'K1243' then return refuse('core.signatures.send', bad); end;
  return a || jsonb_build_object('id', e.id, 'sent', true, 'signers', (select count(*) from sig_recipients where envelope = e.id and role = 'Signer'));
end $$;

-- ------------------------------------------------------------------ one document to many
-- Employees by where they work or what they do. Someone Human Resources keeps out of the directory is in it only for Human Resources.
create function _sig_group(p_scope text, p_id text) returns setof uuid language sql stable security definer set search_path = public as $$
  select p.id from people p
   where p.active and p.level between 1 and 5 and p.belongs_to is null
     and (not exists (select 1 from staff_directory_left_out x where x.person = p.id) or check_authority(current_person_id(), 'employee.directory.leave_out', 'human_resources') is null)
     and case p_scope when 'all' then true
           when 'title' then lower(trim(p.title)) = lower(trim(p_id))
           when 'unit' then exists (select 1 from role_assignments a where a.person_id = p.id and a.department_id = p_id and assignment_active(a))
             or exists (select 1 from position_assignments h join positions o on o.id = h.position left join org_units u on u.id = p_id where h.person = p.id and h.ends is null and (o.department_id = p_id or (u.kind = 'campus' and u.location = o.campus)))
           else false end
$$;
create function signature_groups() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a text := check_authority(current_person_id(), 'core.signatures.send_many');
begin
  if not _sig_staff() or a is not null then return jsonb_build_object('allowed', false, 'reason', coalesce(a, 'Signatures are for district staff.')); end if;
  return jsonb_build_object('allowed', true, 'limit', _sig_num('signature_batch_limit', 200), 'today', _sig_batch_room(), 'everyone', (select count(*) from _sig_group('all', null)),
    'units', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name, 'kind', u.kind) order by u.kind, u.name), '[]') from org_units u where u.kind in ('campus', 'department')),
    'titles', (select coalesce(jsonb_agg(jsonb_build_object('title', q.title, 'people', q.n) order by q.title), '[]')
                 from (select min(trim(p.title)) title, count(*) n from people p where p.id in (select _sig_group('all', null)) and coalesce(trim(p.title), '') <> '' group by lower(trim(p.title))) q));
end $$;

-- Sends the next few of one list. Two at once can't: one district sends one group at a time, and a row takes one envelope.
create function _sig_batch_push(p_batch uuid, p_most int) returns int language plpgsql security definer set search_path = public as $$
declare b sig_batches; t sig_templates; w record; e sig_envelopes; f jsonb; bad text; n int := 0; room int; first_ int;
begin
  if not pg_try_advisory_xact_lock(hashtextextended('sig_batch:' || current_org()::text, 0)) then return 0; end if;
  select * into b from sig_batches where id = p_batch and stopped_at is null;
  if b.id is null then return 0; end if;
  if not exists (select 1 from people where id = b.created_by and active and level between 1 and 5) then
    update sig_batches set stopped_at = now(), stop_reason = 'The person who sent it no longer works here.' where id = b.id; return 0; end if;
  select * into t from sig_templates where id = b.template;
  -- each envelope emails everyone who signs first
  select greatest(1, count(*)) into first_ from jsonb_array_elements(t.roles) r where r ->> 'role' = 'Signer' and (r ->> 'step')::int = (select min((q ->> 'step')::int) from jsonb_array_elements(t.roles) q where q ->> 'role' = 'Signer');
  room := least(p_most, (_sig_batch_room() + first_ - 1) / first_);
  for w in select * from sig_batch_people where batch = b.id and envelope is null and problem is null order by id limit greatest(room, 0) for update skip locked loop
    bad := null;
    begin
      f := _sig_fill(t, b.others || jsonb_build_array(jsonb_build_object('role', b.role, 'person', w.person, 'name', w.name, 'email', w.email)));
      bad := f ->> 'bad';
      if bad is null then
        e := _sig_make(t, null, b.title, b.message, f -> 'people', b.created_by, b.id);
        bad := _sig_send(e);
      end if;
      if bad is not null then raise exception using errcode = 'K1243', message = bad; end if;
      update sig_batch_people set envelope = e.id, sent_at = now() where id = w.id; n := n + 1;
    exception when sqlstate 'K1243' then update sig_batch_people set problem = left(bad, 300) where id = w.id; end;
  end loop;
  return n;
end $$;

-- p_fields: {role, group: {scope, id} | list: [{name, email}], sheet, others, title, message, leave_out_done, key, look}
-- look: true only counts, so the sender reads who it goes to before pressing Send.
create function signature_batch_start(p_template uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send_many'); t sig_templates := _sig_template(p_template); ro jsonb; f jsonb; g jsonb := p_fields -> 'group'; key_ uuid := nullif(p_fields ->> 'key', '')::uuid; b sig_batches;
        whom text; all_ int; ok int; none_ jsonb; twice int; done_ int; most int := _sig_num('signature_batch_limit', 200); n int; e sig_envelopes; bad text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if key_ is not null then
    perform pg_advisory_xact_lock(hashtextextended('sig_key:' || key_::text, 0));
    select * into b from sig_batches where id = key_ and created_by = current_person_id();
    if b.id is not null then return a || jsonb_build_object('id', b.id, 'again', true); end if;
  end if;
  if t.id is null then return refuse('core.signatures.send_many', 'That template is not there, or its maker has not shared it.'); end if;
  select r into ro from jsonb_array_elements(t.roles) r where r ->> 'key' = p_fields ->> 'role' and r ->> 'role' = 'Signer';
  if ro is null then return refuse('core.signatures.send_many', 'Choose which signer in the template is the one that goes to many people.'); end if;
  if ro ->> 'verify' = 'Access code' then return refuse('core.signatures.send_many', 'This template asks that signer for an access code, and one code for everyone would not be private. Use a template that checks them by their sign-in or an emailed code.'); end if;
  f := _sig_fill(t, p_fields -> 'others', ro ->> 'key');
  if f ? 'bad' then return refuse('core.signatures.send_many', f ->> 'bad'); end if;
  if exists (select 1 from jsonb_array_elements(coalesce(p_fields -> 'others', '[]')) o where nullif(trim(o ->> 'access_code'), '') is not null) or exists (select 1 from jsonb_array_elements(t.roles) r where r ->> 'verify' = 'Access code') then
    return refuse('core.signatures.send_many', 'A template with an access code goes to one person at a time.'); end if;
  -- contract review, once, before anyone is written down
  e := jsonb_populate_record(null::sig_envelopes, jsonb_build_object('org_id', current_org(), 'source_stack', t.source_stack, 'source_kind', t.source_kind, 'file_sha256', t.file_sha256, 'sample', t.sample));
  bad := _contract_gate(e);
  if bad is not null then return refuse('core.signatures.send_many', bad); end if;

  drop table if exists pg_temp.sig_to;
  if g ->> 'scope' is not null then
    whom := case g ->> 'scope' when 'all' then 'Everyone who works here' when 'title' then left(g ->> 'id', 120) when 'unit' then (select name from org_units where id = g ->> 'id' and kind in ('campus', 'department')) end;
    if whom is null then return refuse('core.signatures.send_many', 'Choose everyone, a campus, a department or a job title.'); end if;
    create temp table sig_to on commit drop as select p.id person, p.full_name::text as name, lower(trim(p.email)) email from people p where p.id in (select _sig_group(g ->> 'scope', g ->> 'id'));
  else
    if coalesce(jsonb_typeof(p_fields -> 'list'), '') <> 'array' or jsonb_array_length(p_fields -> 'list') = 0 then return refuse('core.signatures.send_many', 'Choose who it goes to: a group of staff, or a sheet of names and emails.'); end if;
    if jsonb_array_length(p_fields -> 'list') > 5000 then return refuse('core.signatures.send_many', 'A sheet can hold up to 5,000 names.'); end if;
    whom := left('A sheet of names' || coalesce(': ' || nullif(trim(p_fields ->> 'sheet'), ''), ''), 160);
    -- a name on the sheet that is one of our employees, by email, signs in like any other
    create temp table sig_to on commit drop as
      select p.id person, coalesce(p.full_name, nullif(left(trim(x ->> 'name'), 120), ''), '')::text as name, case when lower(trim(x ->> 'email')) ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then lower(trim(x ->> 'email')) end email
        from jsonb_array_elements(p_fields -> 'list') x left join lateral (select id, full_name from people where lower(email) = lower(trim(x ->> 'email')) and active and level between 1 and 5 limit 1) p on true;
  end if;
  select count(*), count(*) filter (where email is not null and name <> '') into all_, ok from sig_to;
  select coalesce(jsonb_agg(q.name order by q.name), '[]') into none_ from (select coalesce(nullif(name, ''), email, 'A row with no name') as name from sig_to where email is null or name = '' order by 1 limit 50) q;
  delete from sig_to where email is null or name = '';
  delete from sig_to x using sig_to y where x.email = y.email and x.ctid > y.ctid; get diagnostics twice = row_count;
  done_ := 0;
  if coalesce((p_fields ->> 'leave_out_done')::boolean, true) then
    delete from sig_to x where exists (select 1 from sig_envelopes v join sig_recipients r on r.envelope = v.id and r.role = 'Signer' where v.template = t.id and v.status in ('Sent', 'Completed') and v.sent_at > now() - interval '1 year' and lower(r.email) = x.email);
    get diagnostics done_ = row_count;
  end if;
  select count(*) into n from sig_to;
  a := a || jsonb_build_object('for_whom', whom, 'people', n, 'found', all_, 'no_email', none_, 'no_email_count', all_ - ok, 'twice', twice, 'done', done_, 'limit', most, 'today', least(n, _sig_batch_room()));
  if n > most then return refuse('core.signatures.send_many', format('That is %s people. The district allows %s in one send. Send it to a smaller group, or ask for a higher number in Settings.', n, most)); end if;
  if coalesce((p_fields ->> 'look')::boolean, false) then return a; end if;
  if n = 0 then return refuse('core.signatures.send_many', 'No one is left to send it to.'); end if;
  insert into sig_batches (id, template, title, message, role, others, for_whom, people)
  values (coalesce(key_, gen_random_uuid()), t.id, left(coalesce(nullif(trim(p_fields ->> 'title'), ''), t.title), 200), nullif(left(trim(coalesce(p_fields ->> 'message', t.message, '')), 2000), ''), ro ->> 'key', coalesce(p_fields -> 'others', '[]'), whom, n) returning * into b;
  insert into sig_batch_people (batch, person, name, email) select b.id, person, name, email from sig_to order by name, email;
  n := _sig_batch_push(b.id, 25);
  return a || jsonb_build_object('id', b.id, 'sent', n);
end $$;

-- The open page asks for the next few; a page left open sends no faster than the district's own number for the day
create function signature_batch_more(p_batch uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send_many'); b sig_batches; n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into b from sig_batches where id = p_batch and created_by = current_person_id();
  if b.id is null then return refuse('core.signatures.send_many', 'Only the person who started a send moves it along.'); end if;
  n := _sig_batch_push(b.id, 25);
  return a || jsonb_build_object('sent', n, 'today', _sig_batch_room());
end $$;

create function signature_batch(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare b sig_batches;
begin
  select * into b from sig_batches where id = p_id;
  if b.id is null or not _sig_staff() or not (b.created_by = current_person_id() or coalesce(current_level(), -1) between 4 and 5) then
    return jsonb_build_object('allowed', false, 'reason', 'You can see what you sent yourself. A chief can see any in the district.'); end if;
  return jsonb_build_object('allowed', true, 'today', _sig_batch_room(), 'daily', _sig_num('signature_batch_daily', 75)) || _sig_batch_json(b) || jsonb_build_object('list',
    (select coalesce(jsonb_agg(jsonb_build_object('name', w.name, 'email', w.email, 'envelope', w.envelope, 'sent_at', w.sent_at, 'signed_at', e.completed_at, 'waiting_on', q.names,
        'status', case when w.problem is not null then 'Not sent' when w.envelope is null then 'Waiting to go' when e.status = 'Completed' then 'Signed' when e.status = 'Sent' then 'Out for signature' else e.status end,
        'why', coalesce(w.problem, e.close_reason)) order by w.name, w.id), '[]')
       from sig_batch_people w left join sig_envelopes e on e.id = w.envelope
       left join lateral (select string_agg(r.name, ', ' order by r.name) names from sig_recipients r where r.envelope = e.id and e.status = 'Sent' and r.role = 'Signer' and r.status in ('Notified', 'Viewed')) q on true
      where w.batch = b.id));
end $$;

-- Stops what has not gone yet. What went out stays out: void an envelope to take it back.
create function signature_batch_stop(p_batch uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; b sig_batches; n int;
begin
  select * into b from sig_batches where id = p_batch;
  a := authorize(case when b.created_by = current_person_id() then 'core.signatures.send' else 'core.signatures.oversee' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if b.id is null or b.stopped_at is not null then return refuse('core.signatures.send', 'That send is not going out now.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then return refuse('core.signatures.send', 'Say why it is being stopped.'); end if;
  update sig_batch_people set problem = 'Stopped before it was sent.' where batch = b.id and envelope is null and problem is null; get diagnostics n = row_count;
  if n = 0 then return refuse('core.signatures.send', 'All of them have gone out already. Open one and choose Void to take it back.'); end if;
  update sig_batches set stopped_at = now(), stopped_by = current_person_id(), stop_reason = left(trim(p_reason), 300) where id = b.id;
  return a || jsonb_build_object('stopped', n);
end $$;

-- The hourly timer sends the next ones in each district that has some waiting. It runs as the timer's own user, which sees every district.
create function _sig_batch_sweep() returns int language plpgsql set search_path = public as $$
declare o record; b record; n int := 0;
begin
  for o in select distinct org_id from sig_batch_people where envelope is null and problem is null loop
    perform set_config('k12.org', o.org_id::text, true);
    for b in select id from sig_batches x where x.org_id = o.org_id and x.stopped_at is null
                and exists (select 1 from sig_batch_people w where w.batch = x.id and w.envelope is null and w.problem is null) order by created_at limit 5 loop
      n := n + _sig_batch_push(b.id, 50);
    end loop;
  end loop;
  return n;
end $$;
select pg_temp.swap('_sig_sweep()', $x$  perform set_config('k12.org', '', true);
  return n;$x$, $x$  n := n + _sig_batch_sweep();
  perform set_config('k12.org', '', true);
  return n;$x$);

-- A send to many tells its sender once, when no envelope of it is out and none waits; a decline is still told at once
select pg_temp.swap('_sig_tell_sender(uuid,text,jsonb)', $x$  perform notify(e.created_by$x$, $x$  if e.batch is not null and p_topic in ('core.signature_completed', 'core.signature_expired') then
    if exists (select 1 from sig_envelopes where batch = e.batch and status = 'Sent') or exists (select 1 from sig_batch_people where batch = e.batch and envelope is null and problem is null) then return; end if;
    update sig_batches set told_at = now() where id = e.batch and told_at is null;
    if found then perform notify(e.created_by, 'core.signature_batch_done', jsonb_build_object('title', e.title, 'batch', e.batch, 'of', (select count(*) from sig_envelopes where batch = e.batch),
      'signed', (select count(*) from sig_envelopes where batch = e.batch and status = 'Completed'))); end if;
    return;
  end if;
  perform notify(e.created_by$x$);
-- and gets no email for each one either: a mail with no address to go to is not queued
select pg_temp.swap('signature_seal_done(uuid,uuid,text,text,text,text)', $x$(select email from people where id = e.created_by), (select full_name$x$, $x$(select email from people where id = e.created_by and e.batch is null), (select full_name$x$);

-- The list of envelopes shows a send to many as one line (signature_templates, sends), not one line for each person
select pg_temp.swap('signature_envelopes()', $x$      where (e.created_by = me and true)
         or (e.status <> 'Draft' and (all_ or $x$, $x$      where (e.created_by = me and e.batch is null)
         or (e.status <> 'Draft' and ((all_ and e.batch is null) or $x$);
select pg_temp.swap('_sig_envelope_json(sig_envelopes,boolean)', $x$'title', e.title, 'message'$x$, $x$'batch', e.batch, 'template', e.template, 'title', e.title, 'message'$x$);

-- ------------------------------------------------------------------ a signer put right after sending
-- p_fields: {person} for a member of staff, or {name, email}, with {access_code} when that signer is checked by one
create function signature_fix_recipient(p_recipient uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('core.signatures.send'); r sig_recipients; e sig_envelopes; p people; nm text; em text; v text; code text := nullif(trim(p_fields ->> 'access_code'), ''); was text; now_ text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from sig_recipients where id = p_recipient;
  select * into e from sig_envelopes where id = r.envelope and created_by = current_person_id() for update;
  select * into r from sig_recipients where id = p_recipient for update;            -- read again: they may have signed while we waited
  if e.id is null then return refuse('core.signatures.send', 'Only the person who sent it changes who signs.'); end if;
  if e.status <> 'Sent' then return refuse('core.signatures.send', 'A signer can be put right only while the envelope is out for signature.'); end if;
  if r.status in ('Signed', 'Declined') then return refuse('core.signatures.send', format('%s has already %s, so that entry stays as it is.', r.name, lower(r.status))); end if;
  if nullif(p_fields ->> 'person', '') is not null then
    select * into p from people where id::text = p_fields ->> 'person' and active;
    if p.id is null then return refuse('core.signatures.send', 'Choose an active member of staff.'); end if;
  end if;
  nm := left(coalesce(p.full_name, nullif(trim(p_fields ->> 'name'), '')), 120); em := lower(coalesce(p.email, nullif(trim(p_fields ->> 'email'), '')));
  if nm is null or em is null or em !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return refuse('core.signatures.send', 'Give the right name and email address.'); end if;
  if p.id is null and r.person is not null and em = lower(r.email) then p.id := r.person; end if;   -- only the spelling of the same employee's name
  if nm = r.name and em = lower(r.email) and p.id is not distinct from r.person then return refuse('core.signatures.send', 'That is the name and email it has now. To send the link again, choose Send a reminder.'); end if;
  v := case when r.role = 'Copy' then 'Link' when r.verify = 'Sign-in' and p.id is null then 'Email code' when r.verify <> 'Access code' and p.id is not null and r.person is null then 'Sign-in' else r.verify end;
  if v = 'Access code' and em <> lower(r.email) and length(coalesce(code, '')) < 4 then
    return refuse('core.signatures.send', 'This signer is checked by an access code. Give the new person a new code of at least 4 characters, and tell it to them yourself.'); end if;
  was := format('%s (%s)', r.name, r.email); now_ := format('%s (%s)', nm, em);
  update sig_recipients set name = nm, email = em, person = p.id, title = case when p.id is distinct from r.person and p.title is not null then left(p.title, 120) else r.title end, verify = v,
         access_code_hash = case when v <> 'Access code' then null when code is not null then _sig_hash(r.id::text || code) else access_code_hash end,
         token_hash = null, token_expires_at = null, code_hash = null, code_expires_at = null, code_attempts = 0, verified_until = null, viewed_at = null, consent_at = null, consent_sha256 = null
   where id = r.id;
  perform _sig_log(e.id, 'corrected', format('%s is now %s.%s', was, now_, case when r.status in ('Notified', 'Viewed') then ' The link sent before stopped working.' else '' end), r.id);
  if r.status in ('Notified', 'Viewed') then update sig_recipients set status = 'Waiting' where id = r.id; perform _sig_notify(r.id, false); end if;
  if e.batch is not null then update sig_batch_people set name = nm, email = em, person = p.id where batch = e.batch and envelope = e.id and lower(email) = lower(r.email)
      and not exists (select 1 from sig_batch_people y where y.batch = e.batch and lower(y.email) = em); end if;
  return a || jsonb_build_object('id', e.id, 'sent_to', case when r.status in ('Notified', 'Viewed') then em end, 'verify', v);
end $$;

revoke all on function _sig_staff(), _sig_template(uuid), _sig_num(text, int), _sig_send(sig_envelopes), _sig_fill(sig_templates, jsonb, text), _sig_make(sig_templates, uuid, text, text, jsonb, uuid, uuid), _sig_website_kind(text, text),
  _sig_batch_room(), _sig_batch_json(sig_batches), _sig_group(text, text), _sig_batch_push(uuid, int), _sig_batch_sweep(),
  signature_template_save(jsonb), signature_template_take_out(uuid), signature_templates(), signature_from_template(uuid, jsonb), signature_groups(), signature_batch_start(uuid, jsonb), signature_batch_more(uuid),
  signature_batch(uuid), signature_batch_stop(uuid, text), signature_fix_recipient(uuid, jsonb) from public, anon, authenticated;
grant execute on function signature_template_save(jsonb), signature_template_take_out(uuid), signature_templates(), signature_from_template(uuid, jsonb), signature_groups(), signature_batch_start(uuid, jsonb), signature_batch_more(uuid),
  signature_batch(uuid), signature_batch_stop(uuid, text), signature_fix_recipient(uuid, jsonb) to authenticated;
select _hand_functions_to_app();
