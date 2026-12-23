-- 0371: Public Information: redact, approve, deliver, and the ledger (docs/work-orders/2026-12-23-redact-and-deliver.md).
--
-- What was wrong, each checked on a database built from the migrations before this file was written:
--   - a request could be reviewed item by item and then stopped: no table held a file to go out, so a district blacked
--     out private parts in another program and nothing here showed who did it or why;
--   - "Released in part" was a word typed at closing. No record said what was given, what was withheld or under what;
--   - nothing left the system: records were emailed by hand, and no one could say whether they were opened;
--   - no second person looked at a set before it went out.
--
-- What is built:
--   - A set of files for each request (pir_sets, pir_set_files). The original is sealed on arrival and never changed.
--     Each file goes out as it is, or as pictures of its pages with the marked parts blacked out, or not at all.
--   - Marks (pir_marks): a box on a page, a reason, who made it. A reason comes from the legal baseline, or is one the
--     district's own counsel entered with its authority. The software offers no other.
--   - The released copy is a new file built in the browser: each page is drawn as a picture, the marked boxes are
--     painted over in the picture itself, and a new PDF is written that holds only those pictures (app/pir-pdf.js). No
--     words, layers, comments or file details are carried over, because nothing of the original file is copied. The
--     same strict check runs on it when it is made and again on the server before every download (pir-release). Here
--     the database refuses a copy made from marks that have since changed.
--   - A second person approves the set, after opening every file that will go out. Never the person who prepared it.
--   - Delivery is a private link that asks for a code sent to the requestor's email, ends after days the district sets,
--     and writes each opening to a log that only grows. A set that is not approved, or was pulled back, opens to no one.
--   - A ledger of what was given, when, to whom and what was withheld under which reason.
-- Which law allows what to be withheld without asking the Attorney General: UNVERIFIED — LEGAL REVIEW REQUIRED. The
-- baseline holds §552.026 and §552.114 (education records); the other exceptions of chapter 552 were not read, so none
-- is offered. Retention of the released set follows the request file (GR1000-34a, -34b), as before.

-- ------------------------------------------------------------------ who may
insert into authority_rules (org_id, action, role_min, level_min, note)
select o.id, x.a, x.r, null, x.n from organizations o, (values
  ('pir.release', 'Manager', 'Public Information Office Manager and above approve a set of records another person prepared, or pull one back'),
  ('pir.deliver', 'Specialist', 'Public Information Office Specialist and above send an approved set to the requestor')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'public_information_office' where action in ('pir.release', 'pir.deliver') and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'public_information_office');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'pir_delivery_days', '14'::jsonb, 'A district choice. No law that was read sets how long a link to released records stays open.', 'Public Information',
       'Days a link to released records stays open', 'After this many days the link stops working. Staff can send a new one (1 to 90).', 'number', 'department:public_information_office', 1, 90
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'pir_delivery_days');

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('public_information.approve', 'public_information', 'Public information: a set of records waits for your approval', false, '{inapp,email}', 'Records for {tracking_no} wait for your approval',
   'A set of records for request {tracking_no} is ready. Open each file as it will go out, then approve it or send it back.', '#/public_information/release?r={request}')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t where t.topic = 'public_information.approve' on conflict do nothing;

-- ------------------------------------------------------------------ tables
-- Reasons the district's own legal counsel entered. The baseline's reasons are not copied here.
create table pir_withhold_reasons (
  id uuid primary key default gen_random_uuid(),
  label text not null check (length(trim(label)) between 5 and 200), citation text not null check (length(trim(citation)) between 5 and 300),
  authority text not null check (authority in ('Previous determination', 'Attorney General decision', 'Another law')), reference text not null check (length(trim(reference)) between 3 and 300),
  entered_by uuid references people(id), entered_at timestamptz not null default now(),
  retired_at timestamptz, retired_by uuid references people(id), sample boolean not null default false
);
create table pir_sets (
  id uuid primary key default gen_random_uuid(), request uuid not null references pir_requests(id), no int not null,
  status text not null default 'Draft' check (status in ('Draft', 'Waiting for approval', 'Approved', 'Pulled back')),
  prepared_by uuid references people(id), prepared_at timestamptz not null default now(),
  submitted_by uuid references people(id), submitted_at timestamptz, note text,
  approved_by uuid references people(id), approved_at timestamptz, back_reason text, back_by uuid references people(id), back_at timestamptz,
  sealed jsonb, seal text check (seal is null or seal ~ '^[0-9a-f]{64}$'),        -- what was approved, written once, and its fingerprint
  sample boolean not null default false,
  check ((status = 'Approved') <= (sealed is not null and seal is not null and approved_by is not null and approved_by is distinct from submitted_by))
);
create table pir_set_files (
  id uuid primary key default gen_random_uuid(), set_id uuid not null references pir_sets(id), request uuid not null references pir_requests(id), found uuid references pir_found(id),
  title text not null check (length(trim(title)) between 1 and 200),
  -- the original, sealed on arrival: never changed (trigger). 'sample:<file>' is a demo paper served with the app.
  original_path text not null, original_sha256 text not null check (original_sha256 ~ '^[0-9a-f]{64}$'), original_bytes bigint not null check (original_bytes between 1 and 52428800),
  pages jsonb not null check (jsonb_typeof(pages) = 'array' and jsonb_array_length(pages) between 1 and 500),
  treatment text not null default 'Undecided' check (treatment in ('Undecided', 'As it is', 'Pictures', 'Withheld')),
  reason text, reason_note text,                                                  -- why the whole file is withheld
  released_path text, released_sha256 text check (released_sha256 is null or released_sha256 ~ '^[0-9a-f]{64}$'), released_bytes bigint, released_at timestamptz, released_by uuid references people(id),
  released_marks text,                                                            -- the fingerprint of the marks the copy was made from
  added_by uuid references people(id), added_at timestamptz not null default now(), removed_at timestamptz, removed_by uuid references people(id), sample boolean not null default false,
  check ((treatment = 'Withheld') <= (reason is not null))
);
-- A box on a page, in fractions of the page. The words under it are never stored here.
create table pir_marks (
  id uuid primary key default gen_random_uuid(), file uuid not null references pir_set_files(id), request uuid not null references pir_requests(id),
  page int not null check (page >= 1), x numeric not null check (x between 0 and 1), y numeric not null check (y between 0 and 1),
  w numeric not null check (w > 0 and x + w <= 1.0001), h numeric not null check (h > 0 and y + h <= 1.0001),
  state text not null default 'Marked' check (state in ('Marked', 'Set aside', 'Removed')), reason text, note text check (note is null or length(note) <= 300),
  origin text not null check (origin in ('person', 'suggested')), kind text check (kind is null or length(kind) <= 40),   -- which local pattern suggested it
  by uuid references people(id), at timestamptz not null default clock_timestamp(), changed_by uuid references people(id), changed_at timestamptz,
  check ((state = 'Marked') <= (reason is not null))
);
create table pir_deliveries (
  id uuid primary key default gen_random_uuid(), set_id uuid not null references pir_sets(id), request uuid not null references pir_requests(id),
  to_email text not null check (to_email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'), to_note text,
  token_hash text not null, expires_at timestamptz not null, sent_by uuid references people(id), sent_at timestamptz not null default now(),
  ended_at timestamptz, ended_by uuid references people(id), end_reason text,
  code_hash text, code_expires_at timestamptz, code_sent_at timestamptz, codes_sent int not null default 0, code_attempts int not null default 0,
  pass_hash text, pass_expires_at timestamptz, sample boolean not null default false
);
create table pir_release_log (
  id bigserial primary key, request uuid not null references pir_requests(id), set_id uuid references pir_sets(id), file uuid references pir_set_files(id), delivery uuid references pir_deliveries(id),
  kind text not null check (kind in ('Original opened', 'Released copy opened', 'Sent', 'Code sent', 'Wrong code', 'Opened', 'Downloaded', 'Ended')),
  detail text, by uuid references people(id), at timestamptz not null default clock_timestamp()
);
select _org_table(t) from unnest(array['pir_withhold_reasons', 'pir_sets', 'pir_set_files', 'pir_marks', 'pir_deliveries', 'pir_release_log']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['pir_withhold_reasons', 'pir_sets', 'pir_set_files', 'pir_marks', 'pir_deliveries', 'pir_release_log']::regclass[]) t;
create unique index pir_sets_one_open on pir_sets (request) where status in ('Draft', 'Waiting for approval');
create unique index pir_sets_no on pir_sets (request, no);
create index on pir_set_files (set_id);
create index on pir_set_files (request, original_sha256);
create index on pir_marks (file, page);
create unique index pir_deliveries_token on pir_deliveries (org_id, token_hash);
create index on pir_deliveries (request);
create index on pir_release_log (request, at);
create index on pir_release_log (file, kind);
revoke select on pir_withhold_reasons, pir_sets, pir_set_files, pir_marks, pir_deliveries, pir_release_log from authenticated;
create trigger pir_release_log_only_grows before update or delete on pir_release_log for each row execute function _pir_history_only_grows();

create or replace function _pir_keep_released() returns trigger language plpgsql set search_path = public as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;   -- a visitor's copy of the demo is written row by row (0013)
  if tg_table_name = 'pir_set_files' then
    if row(new.original_path, new.original_sha256, new.original_bytes, new.pages, new.request, new.set_id) is distinct from row(old.original_path, old.original_sha256, old.original_bytes, old.pages, old.request, old.set_id) then
      raise exception 'The original of a released file is never changed.' using errcode = 'check_violation'; end if;
    if exists (select 1 from pir_sets s where s.id = old.set_id and s.status in ('Approved', 'Pulled back')) then
      raise exception 'An approved set is not changed. Pull it back and prepare another.' using errcode = 'check_violation'; end if;
  elsif tg_table_name = 'pir_marks' then
    if exists (select 1 from pir_set_files f join pir_sets s on s.id = f.set_id where f.id = new.file and s.status <> 'Draft') then
      raise exception 'Marks change only while a set is a draft.' using errcode = 'check_violation'; end if;
  elsif old.sealed is not null and (new.sealed is distinct from old.sealed or new.seal is distinct from old.seal or new.approved_by is distinct from old.approved_by) then
    raise exception 'What was approved is never changed.' using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger pir_set_files_keep before update on pir_set_files for each row execute function _pir_keep_released();
create trigger pir_marks_keep before insert or update on pir_marks for each row execute function _pir_keep_released();
create trigger pir_sets_keep before update on pir_sets for each row execute function _pir_keep_released();

do $$ declare d text; begin
  select pg_get_constraintdef(oid) into d from pg_constraint where conname = 'pir_events_kind_check';
  if position('''Items reviewed''::text' in d) = 0 then raise exception 'pir_events changed; update this migration'; end if;
  execute 'alter table pir_events drop constraint pir_events_kind_check';
  execute 'alter table pir_events add constraint pir_events_kind_check ' || replace(d, '''Items reviewed''::text', '''Items reviewed''::text, ''Set sent for approval''::text, ''Set sent back''::text, ''Set approved''::text, ''Set pulled back''::text, ''Records delivered''::text, ''Delivery ended''::text');
end $$;

-- ------------------------------------------------------------------ files in storage: <district>/<request>/<sha256>.pdf, private
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('public-records', 'public-records', false, 52428800, array['application/pdf']) on conflict (id) do nothing;
create or replace function pir_storage_access(p_name text, p_write boolean) returns boolean language plpgsql stable security definer set search_path = public as $$
declare parts text[] := string_to_array(coalesce(p_name, ''), '/');
begin
  if array_length(parts, 1) <> 3 or parts[1] <> current_org()::text or parts[2] !~ '^[0-9a-f-]{36}$' or parts[3] !~ '^[0-9a-f]{64}\.pdf$' then return false; end if;
  if not exists (select 1 from pir_requests where id = parts[2]::uuid) then return false; end if;
  return case when p_write then _pir_can('pir.manage') else _pir_can_view() end;
end $$;
drop policy if exists public_records_insert on storage.objects;
drop policy if exists public_records_read on storage.objects;
create policy public_records_insert on storage.objects for insert to authenticated with check (bucket_id = 'public-records' and (select public.pir_storage_access(name, true)));
create policy public_records_read on storage.objects for select to authenticated using (bucket_id = 'public-records' and (select public.pir_storage_access(name, false)));

-- ------------------------------------------------------------------ reasons
-- The baseline's rule on education records, and what counsel entered. The software adds none of its own.
create or replace function _pir_reasons() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x order by o, x ->> 'label'), '[]') from (
    select 1 o, jsonb_build_object('key', 'baseline:' || l.rule_id, 'label', 'Education record (student information)', 'citation', l.citation, 'url', l.source_url, 'from', 'Legal baseline, read from the statute',
        'says', 'Education records are released only as FERPA allows. Whether this information may be withheld without asking the Attorney General: UNVERIFIED — LEGAL REVIEW REQUIRED.') x
      from legal_rules l where l.baseline_version = current_legal_baseline() and l.rule_id = 'R-TX-PIA-005' and l.verification_status = 'VERIFIED'
    union all
    select 2, jsonb_build_object('key', 'district:' || r.id, 'id', r.id, 'label', r.label, 'citation', r.citation, 'authority', r.authority, 'reference', r.reference, 'sample', r.sample,
        'from', 'Entered by the district''s counsel', 'says', format('%s: %s. Entered by %s. K12 Stack has not read this law: UNVERIFIED — LEGAL REVIEW REQUIRED.', r.authority, r.reference, coalesce(p.full_name, 'counsel')))
      from pir_withhold_reasons r left join people p on p.id = r.entered_by where r.retired_at is null) y
$$;
create or replace function _pir_reason_ok(p_key text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from jsonb_array_elements(_pir_reasons()) r where r ->> 'key' = p_key)
$$;
create or replace function pir_save_withhold_reason(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); k text; id_ uuid;
begin
  if not _pir_is_legal_admin() then return refuse('pir.legal', 'Only the district''s legal counsel, named in Core under legal roles, adds a reason to withhold.'); end if;
  foreach k in array array['label', 'citation', 'reference'] loop
    if length(trim(coalesce(f ->> k, ''))) < 5 then return refuse('pir.legal', 'Give the reason in plain words, the law with its section, and the decision, determination or law that lets the district rely on it.'); end if;
  end loop;
  if coalesce(f ->> 'authority', '') not in ('Previous determination', 'Attorney General decision', 'Another law') then return refuse('pir.legal', 'Say what lets the district withhold it: a previous determination, an Attorney General decision, or another law.'); end if;
  insert into pir_withhold_reasons (label, citation, authority, reference, entered_by) values (left(trim(f ->> 'label'), 200), left(trim(f ->> 'citation'), 300), f ->> 'authority', left(trim(f ->> 'reference'), 300), current_person_id()) returning id into id_;
  perform write_audit('pir.legal', 'Allowed', format('Added a reason to withhold: %s', f ->> 'label'));
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create or replace function pir_retire_withhold_reason(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r pir_withhold_reasons;
begin
  if not _pir_is_legal_admin() then return refuse('pir.legal', 'Only the district''s legal counsel, named in Core under legal roles, retires a reason to withhold.'); end if;
  update pir_withhold_reasons set retired_at = now(), retired_by = current_person_id() where id = p_id and retired_at is null returning * into r;
  if r.id is null then return refuse('pir.legal', 'No such reason in use.'); end if;
  perform write_audit('pir.legal', 'Allowed', format('Retired a reason to withhold: %s', r.label));
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ preparing a set
create or replace function _pir_rlog(p_request uuid, p_set uuid, p_file uuid, p_delivery uuid, p_kind text, p_detail text default null) returns void language sql security definer set search_path = public as $$
  insert into pir_release_log (request, set_id, file, delivery, kind, detail, by) values (p_request, p_set, p_file, p_delivery, p_kind, p_detail, current_person_id())
$$;
-- The fingerprint of a file's standing marks: the released copy names the one it was made from.
create or replace function _pir_marks_hash(p_file uuid) returns text language sql stable security definer set search_path = public as $$
  select _sig_hash(coalesce(string_agg(concat_ws(':', id, page, round(x, 5), round(y, 5), round(w, 5), round(h, 5)), '|' order by id), 'none')) from pir_marks where file = p_file and state = 'Marked'
$$;
-- A draft's file, or why not.
create or replace function _pir_draft_file(p_file uuid, out f pir_set_files, out why text) language plpgsql stable security definer set search_path = public as $$
declare s pir_sets; o record;
begin
  select * into f from pir_set_files where id = p_file and removed_at is null;
  if f.id is null then why := 'No such file in a set.'; return; end if;
  select * into s from pir_sets where id = f.set_id;
  select * into o from _pir_open_request(f.request);
  why := case when o.why is not null then o.why when s.status = 'Waiting for approval' then 'This set is waiting for approval. Take it back before changing it.' when s.status <> 'Draft' then 'This set was approved. It is not changed; pull it back and prepare another.' end;
end $$;

-- Where the browser stores a file before it is recorded.
create or replace function pir_file_path(p_request uuid, p_sha256 text) returns text language sql stable security definer set search_path = public as $$
  select current_org()::text || '/' || p_request::text || '/' || lower(p_sha256) || '.pdf'
   where lower(coalesce(p_sha256, '')) ~ '^[0-9a-f]{64}$' and _pir_can('pir.manage') and exists (select 1 from pir_requests where id = p_request)
$$;
create or replace function _pir_stored(p_path text) returns boolean language plpgsql stable security definer set search_path = public as $$
declare there boolean := true;
begin
  if to_regclass('storage.objects') is not null then execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there using 'public-records', p_path; end if;
  return there;
end $$;

-- Adds the PDF of a record to the request's open set, and opens one if there is none. p: found, title, sha256, bytes, pages [{w,h}].
create or replace function pir_file_add(p_request uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); f jsonb := coalesce(p_fields, '{}'); o record; s pir_sets; fnd pir_found; sha text := lower(f ->> 'sha256'); id_ uuid; path text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from _pir_open_request(p_request);
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  if nullif(f ->> 'found', '') is not null then
    select * into fnd from pir_found where id = (f ->> 'found')::uuid and request = p_request;
    if fnd.id is null then return refuse('pir.manage', 'That item was not found on this request.'); end if;
    if (select v.responsive from pir_reviews v where v.found = fnd.id order by v.id desc limit 1) is distinct from 'Responsive' then return refuse('pir.manage', 'Decide on the Review screen that this item is responsive first.'); end if;
  end if;
  path := pir_file_path(p_request, sha);
  if path is null or coalesce((f ->> 'bytes')::bigint, 0) not between 1 and 52428800 or jsonb_typeof(f -> 'pages') is distinct from 'array' then return refuse('pir.manage', 'Add a PDF of no more than 50 MB. Save another kind of file as a PDF first.'); end if;
  if jsonb_array_length(f -> 'pages') not between 1 and 500 then return refuse('pir.manage', 'Add a PDF of no more than 500 pages. Split a longer one.'); end if;
  if not _pir_stored(path) then return refuse('pir.manage', 'The file did not finish uploading. Try again.'); end if;
  select * into s from pir_sets where request = p_request and status in ('Draft', 'Waiting for approval');
  if s.status = 'Waiting for approval' then return refuse('pir.manage', 'A set is waiting for approval. Take it back before adding to it.'); end if;
  if s.id is null then
    insert into pir_sets (request, no, prepared_by, sample) values (p_request, (select coalesce(max(no), 0) + 1 from pir_sets where request = p_request), current_person_id(), (o.r).sample) returning * into s;
  elsif exists (select 1 from pir_set_files x where x.set_id = s.id and x.original_sha256 = sha and x.removed_at is null) then return refuse('pir.manage', 'That file is already in this set.');
  end if;
  insert into pir_set_files (set_id, request, found, title, original_path, original_sha256, original_bytes, pages, added_by, sample)
    values (s.id, p_request, fnd.id, left(coalesce(nullif(trim(f ->> 'title'), ''), fnd.title, 'Record'), 200), path, sha, (f ->> 'bytes')::bigint, f -> 'pages', current_person_id(), (o.r).sample) returning id into id_;
  perform write_audit('pir.manage', 'Allowed', format('%s: added a file to set %s', (o.r).tracking_no, s.no));
  return a || jsonb_build_object('id', id_, 'set', s.id);
end $$;
create or replace function pir_file_remove(p_file uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from _pir_draft_file(p_file);
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  update pir_set_files set removed_at = now(), removed_by = current_person_id() where id = p_file;   -- taken off the set; the file and its marks are kept
  return a;
end $$;
-- How one file goes out: as it is, as pictures of its pages, or not at all (with the reason).
create or replace function pir_file_treat(p_file uuid, p_treatment text, p_reason text default null, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from _pir_draft_file(p_file);
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  if coalesce(p_treatment, '') not in ('As it is', 'Pictures', 'Withheld') then return refuse('pir.manage', 'Say how the file goes out: as it is, as pictures with marked parts blacked out, or not at all.'); end if;
  if p_treatment = 'Withheld' and not _pir_reason_ok(p_reason) then return refuse('pir.manage', 'Choose the reason the whole file is withheld.'); end if;
  if p_treatment = 'As it is' and exists (select 1 from pir_marks where file = p_file and state = 'Marked') then return refuse('pir.manage', 'Parts of this file are marked to take out. Remove the marks first, or send it as pictures.'); end if;
  update pir_set_files set treatment = p_treatment, reason = case when p_treatment = 'Withheld' then p_reason end, reason_note = left(nullif(trim(coalesce(p_note, '')), ''), 300) where id = p_file;
  return a;
end $$;

-- Marks on a file. p_marks: [{page, x, y, w, h, reason, note, kind}]; kind names the local pattern that suggested it. With
-- state 'Set aside' a person turned a suggestion down, and it is not offered again.
create or replace function pir_mark_add(p_file uuid, p_marks jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record; m jsonb; n int := 0; st text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from _pir_draft_file(p_file);
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  if jsonb_typeof(p_marks) is distinct from 'array' or jsonb_array_length(p_marks) not between 1 and 500 then return refuse('pir.manage', 'Mark at least one part of a page.'); end if;
  for m in select x from jsonb_array_elements(p_marks) x loop
    st := coalesce(m ->> 'state', 'Marked');
    if st not in ('Marked', 'Set aside') or (st = 'Set aside' and m ->> 'kind' is null) then return refuse('pir.manage', 'That is not a mark.'); end if;
    if st = 'Marked' and not _pir_reason_ok(m ->> 'reason') then return refuse('pir.manage', 'Choose the reason for each part you take out.'); end if;
    begin
      if (m ->> 'page')::int not between 1 and jsonb_array_length((o.f).pages) or least((m ->> 'x')::numeric, (m ->> 'y')::numeric) < 0 or least((m ->> 'w')::numeric, (m ->> 'h')::numeric) <= 0
         or (m ->> 'x')::numeric + (m ->> 'w')::numeric > 1.0001 or (m ->> 'y')::numeric + (m ->> 'h')::numeric > 1.0001 then return refuse('pir.manage', 'That mark is not on a page of this file.'); end if;
    exception when others then return refuse('pir.manage', 'That mark is not on a page of this file.'); end;
    insert into pir_marks (file, request, page, x, y, w, h, state, reason, note, origin, kind, by)
      values (p_file, (o.f).request, (m ->> 'page')::int, (m ->> 'x')::numeric, (m ->> 'y')::numeric, (m ->> 'w')::numeric, (m ->> 'h')::numeric, st, case when st = 'Marked' then m ->> 'reason' end,
              left(nullif(trim(coalesce(m ->> 'note', '')), ''), 300), case when m ->> 'kind' is null then 'person' else 'suggested' end, left(m ->> 'kind', 40), current_person_id());
    n := n + 1;
  end loop;
  if exists (select 1 from pir_marks where file = p_file and state = 'Marked') and (o.f).treatment in ('Undecided', 'As it is') then update pir_set_files set treatment = 'Pictures', reason = null where id = p_file; end if;
  return a || jsonb_build_object('added', n);
end $$;
create or replace function pir_mark_change(p_mark uuid, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record; m pir_marks;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from pir_marks where id = p_mark and state = 'Marked';
  if m.id is null then return refuse('pir.manage', 'No such mark.'); end if;
  select * into o from _pir_draft_file(m.file);
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  if p_reason is null then update pir_marks set state = 'Removed', changed_by = current_person_id(), changed_at = now() where id = p_mark;
  elsif not _pir_reason_ok(p_reason) then return refuse('pir.manage', 'Choose the reason for each part you take out.');
  else update pir_marks set reason = p_reason, changed_by = current_person_id(), changed_at = now() where id = p_mark; end if;
  return a;
end $$;

-- The released copy, once the browser has made, checked and stored it. p: sha256, bytes, marks (the fingerprint it was made from).
create or replace function pir_released_copy(p_file uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record; f jsonb := coalesce(p_fields, '{}'); path text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from _pir_draft_file(p_file);
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  if (o.f).treatment <> 'Pictures' then return refuse('pir.manage', 'A copy is made only of a file that goes out as pictures.'); end if;
  if f ->> 'marks' is distinct from _pir_marks_hash(p_file) then return refuse('pir.manage', 'The marks changed while the copy was being made. Make it again.'); end if;
  path := pir_file_path((o.f).request, f ->> 'sha256');
  if path is null or path = (o.f).original_path or coalesce((f ->> 'bytes')::bigint, 0) not between 1 and 52428800 then return refuse('pir.manage', 'The released copy is a new file of no more than 50 MB. Split a longer record.'); end if;
  if not _pir_stored(path) then return refuse('pir.manage', 'The copy did not finish uploading. Try again.'); end if;
  update pir_set_files set released_path = path, released_sha256 = lower(f ->> 'sha256'), released_bytes = (f ->> 'bytes')::bigint, released_marks = f ->> 'marks', released_at = now(), released_by = current_person_id() where id = p_file;
  return a;
end $$;

-- ------------------------------------------------------------------ reading a file (staff): which bytes, and that they were opened
create or replace function pir_file_open(p_file uuid, p_which text) returns jsonb language plpgsql security definer set search_path = public as $$
declare f pir_set_files; path text;
begin
  if not _pir_can_view() then return refuse('pir.view', 'Your role does not include the Public Information Office.'); end if;
  select * into f from pir_set_files where id = p_file;
  if f.id is null then return jsonb_build_object('allowed', false, 'reason', 'No such file in a set.'); end if;
  path := case p_which when 'original' then f.original_path when 'released' then case f.treatment when 'As it is' then f.original_path when 'Pictures' then f.released_path end end;
  if path is null then return jsonb_build_object('allowed', false, 'reason', case when f.treatment = 'Withheld' then 'This file is withheld. Nothing of it goes out.' else 'The copy that goes out has not been made yet.' end); end if;
  perform _pir_rlog(f.request, f.set_id, f.id, null, case p_which when 'original' then 'Original opened' else 'Released copy opened' end, case when path = f.original_path then f.original_sha256 else f.released_sha256 end);
  return jsonb_build_object('allowed', true, 'bucket', 'public-records', 'path', path, 'pictures', p_which = 'released' and f.treatment = 'Pictures', 'name', 'record.pdf', 'sample', case when path like 'sample:%' then substr(path, 8) end, 'sha256', case when path = f.original_path then f.original_sha256 else f.released_sha256 end, 'title', f.title);
end $$;

-- ------------------------------------------------------------------ approval
-- What stands in the way of a set going to a second person.
create or replace function _pir_set_gaps(p_set uuid) returns text[] language sql stable security definer set search_path = public as $$
  select array_remove(array[
    case when not exists (select 1 from pir_set_files where set_id = p_set and removed_at is null) then 'Add at least one file.' end,
    (select 'Say how each file goes out: ' || string_agg(title, ', ' order by added_at) || '.' from pir_set_files where set_id = p_set and removed_at is null and treatment = 'Undecided'),
    (select 'Make the released copy of: ' || string_agg(title, ', ' order by added_at) || '.' from pir_set_files where set_id = p_set and removed_at is null and treatment = 'Pictures'
        and (released_path is null or (released_marks is distinct from _pir_marks_hash(id) and released_path not like 'sample:%'))),
    (select 'A reason used here was retired by counsel. Choose another for: ' || string_agg(distinct f.title, ', ') || '.' from pir_set_files f left join pir_marks m on m.file = f.id and m.state = 'Marked'
      where f.set_id = p_set and f.removed_at is null and ((f.treatment = 'Withheld' and not _pir_reason_ok(f.reason)) or (m.id is not null and not _pir_reason_ok(m.reason))))], null)
$$;
create or replace function pir_set_submit(p_set uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); s pir_sets; gaps text[]; o record; who uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from pir_sets where id = p_set;
  if s.id is null or s.status <> 'Draft' then return refuse('pir.manage', 'Only a draft set is sent for approval.'); end if;
  select * into o from _pir_open_request(s.request);
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  gaps := _pir_set_gaps(p_set);
  if cardinality(gaps) > 0 then return refuse('pir.manage', array_to_string(gaps, ' ')); end if;
  update pir_sets set status = 'Waiting for approval', submitted_by = current_person_id(), submitted_at = now(), note = left(nullif(trim(coalesce(p_note, '')), ''), 1000), back_reason = null where id = p_set;
  perform _pir_log(s.request, 'Set sent for approval', format('Set %s was sent for a second person to approve.', s.no), jsonb_build_object('set', p_set));
  -- the office's head, or counsel when the head prepared it
  who := (select head_person from org_units where id = 'public_information_office');
  if who is null or who = current_person_id() then who := (select person_id from legal_role_holders where role = 'legal_counsel' and ended_at is null order by assigned_at limit 1); end if;
  if who is not null and who <> current_person_id() then perform notify(who, 'public_information.approve', jsonb_build_object('tracking_no', (o.r).tracking_no, 'request', s.request)); end if;
  return a;
end $$;
-- Before a decision, whoever may change the draft may take it back.
create or replace function pir_set_take_back(p_set uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); s pir_sets;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update pir_sets set status = 'Draft' where id = p_set and status = 'Waiting for approval' returning * into s;
  if s.id is null then return refuse('pir.manage', 'Only a set waiting for approval is taken back.'); end if;
  return a;
end $$;
-- What the approver would be putting their name to: every file, its fingerprints, what is withheld and why. No withheld words.
create or replace function _pir_set_contents(p_set uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with r as (select x ->> 'key' key, x ->> 'label' label, x ->> 'citation' citation, x ->> 'authority' authority, x ->> 'reference' reference from jsonb_array_elements(_pir_reasons()) x)
  select jsonb_build_object('files', coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', f.id, 'title', f.title, 'treatment', f.treatment, 'pages', jsonb_array_length(f.pages), 'original_sha256', f.original_sha256,
      'released_sha256', case f.treatment when 'As it is' then f.original_sha256 when 'Pictures' then f.released_sha256 end,
      'withheld', case when f.treatment = 'Withheld' then (select jsonb_build_object('label', label, 'citation', citation, 'authority', authority, 'reference', reference) from r where key = f.reason) end,
      'marks', (select jsonb_agg(jsonb_build_object('label', r.label, 'citation', r.citation, 'authority', r.authority, 'reference', r.reference, 'count', m.n, 'pages', m.pages) order by r.label)
                  from (select reason, count(*) n, jsonb_agg(distinct page) pages from pir_marks where file = f.id and state = 'Marked' group by 1) m join r on r.key = m.reason)))
      order by f.added_at, f.id), '[]'))
    from pir_set_files f where f.set_id = p_set and f.removed_at is null
$$;
create or replace function pir_set_decide(p_set uuid, p_approve boolean, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; s pir_sets; me uuid := current_person_id(); unread text; c jsonb; o record;
begin
  a := case when _pir_is_legal_admin() then jsonb_build_object('allowed', true) else authorize('pir.release', 'public_information_office') end;   -- counsel may approve too: a small office has no second Manager
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from pir_sets where id = p_set for update;
  if s.id is null or s.status <> 'Waiting for approval' then return refuse('pir.release', 'Only a set waiting for approval is decided.'); end if;
  select * into o from _pir_open_request(s.request);
  if o.why is not null then return refuse('pir.release', o.why); end if;
  if me is null or me = s.submitted_by or me is not distinct from s.prepared_by or exists (select 1 from pir_set_files f where f.set_id = p_set and f.removed_at is null and me in (f.added_by, f.released_by))
     or exists (select 1 from pir_marks m join pir_set_files f on f.id = m.file where f.set_id = p_set and f.removed_at is null and m.by = me) then return refuse('pir.release', 'You worked on this set. Another person approves it.'); end if;
  if not coalesce(p_approve, false) then
    if length(trim(coalesce(p_note, ''))) < 5 then return refuse('pir.release', 'Say what needs to change.'); end if;
    update pir_sets set status = 'Draft', back_reason = left(trim(p_note), 1000), back_by = me, back_at = now() where id = p_set;
    perform _pir_log(s.request, 'Set sent back', format('Set %s was sent back. %s', s.no, trim(p_note)), jsonb_build_object('set', p_set));
    return a;
  end if;
  if cardinality(_pir_set_gaps(p_set)) > 0 then return refuse('pir.release', array_to_string(_pir_set_gaps(p_set), ' ')); end if;
  -- the approver has opened each file that will go out, in the form it will go out, since the copy was made
  select string_agg(f.title, ', ' order by f.added_at) into unread from pir_set_files f where f.set_id = p_set and f.removed_at is null and f.treatment <> 'Withheld'
     and not exists (select 1 from pir_release_log l where l.file = f.id and l.kind = 'Released copy opened' and l.by = me and l.detail = case f.treatment when 'As it is' then f.original_sha256 else f.released_sha256 end);
  if unread is not null then return refuse('pir.release', format('Open each file as it will go out before you approve. Not opened yet: %s.', unread)); end if;
  c := _pir_set_contents(p_set) || jsonb_build_object('request', (o.r).tracking_no, 'set', s.no, 'prepared_by', (select full_name from people where id = s.submitted_by), 'approved_by', (select full_name from people where id = me), 'approved_at', now());
  update pir_sets set status = 'Approved', approved_by = me, approved_at = now(), sealed = c, seal = _sig_hash(c::text), back_reason = null where id = p_set;
  perform _pir_log(s.request, 'Set approved', format('Set %s was approved. It can be sent.', s.no), jsonb_build_object('set', p_set));
  perform write_audit('pir.release', 'Allowed', format('%s: approved set %s', (o.r).tracking_no, s.no));
  return a;
end $$;
-- A mistake found after approval: every link to the set stops at once. What was already downloaded cannot be recalled.
create or replace function pir_set_pull_back(p_set uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.release', 'public_information_office'); s pir_sets; d record; got int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from pir_sets where id = p_set;
  if s.id is null or s.status <> 'Approved' then return refuse('pir.release', 'Only an approved set is pulled back.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('pir.release', 'Say why it is pulled back.'); end if;
  update pir_sets set status = 'Pulled back', back_reason = left(trim(p_reason), 1000), back_by = current_person_id(), back_at = now() where id = p_set;
  for d in update pir_deliveries set ended_at = now(), ended_by = current_person_id(), end_reason = 'The set was pulled back', pass_hash = null, code_hash = null where set_id = p_set and ended_at is null returning id loop
    perform _pir_rlog(s.request, p_set, null, d.id, 'Ended', 'The set was pulled back'); end loop;
  select count(*) into got from pir_release_log where set_id = p_set and kind = 'Downloaded';
  perform _pir_log(s.request, 'Set pulled back', format('Set %s was pulled back and its links stopped. %s%s', s.no, trim(p_reason), case when got > 0 then format(' It had already been downloaded %s time(s); that cannot be undone.', got) else '' end), jsonb_build_object('set', p_set, 'downloads', got));
  perform write_audit('pir.release', 'Allowed', format('Pulled back set %s of %s', s.no, (select tracking_no from pir_requests where id = s.request)));
  return a || jsonb_build_object('downloads', got);
end $$;

-- ------------------------------------------------------------------ delivery
-- Whether an email will really go. A demo never sends one; past a district's daily limit it is kept as skipped (_queue_email).
create or replace function _pir_emailed(p_id uuid) returns boolean language sql volatile security definer set search_path = public as $$
  select coalesce((select status <> 'Skipped' or (select kind <> 'district' from organizations where id = current_org()) from email_outbox where id = p_id), false)
$$;
create or replace function pir_deliver(p_set uuid, p_email text default null, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.deliver', 'public_information_office'); s pir_sets; r pir_requests; mail text; tok text := _sig_new_token(); days int := coalesce((_setting('pir_delivery_days') #>> '{}')::int, 14); d pir_deliveries; url text; org organizations; old record; withheld boolean; went boolean;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from pir_sets where id = p_set;
  if s.id is null or s.status <> 'Approved' then return refuse('pir.deliver', 'Only a set a second person approved is sent.'); end if;
  select * into r from pir_requests where id = s.request;
  mail := lower(trim(coalesce(nullif(trim(coalesce(p_email, '')), ''), r.requestor_email, '')));
  if mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then return refuse('pir.deliver', 'Give the email address the requestor asked the records to be sent to. With no email, send paper copies or arrange an inspection, and record it on the request.'); end if;
  if mail is distinct from lower(trim(coalesce(r.requestor_email, ''))) and length(trim(coalesce(p_note, ''))) < 5 then return refuse('pir.deliver', 'That is not the address on the request. Say how the requestor gave it.'); end if;
  select * into org from organizations where id = current_org();
  -- one live link to a set: a new one ends the last
  for old in update pir_deliveries set ended_at = now(), ended_by = current_person_id(), end_reason = 'A new link was sent', pass_hash = null, code_hash = null where set_id = p_set and ended_at is null returning id loop
    perform _pir_rlog(r.id, p_set, null, old.id, 'Ended', 'A new link was sent'); end loop;
  insert into pir_deliveries (set_id, request, to_email, to_note, token_hash, expires_at, sent_by, sample)
    values (p_set, r.id, mail, left(nullif(trim(coalesce(p_note, '')), ''), 300), _sig_hash(tok), now() + make_interval(days => days), current_person_id(), r.sample) returning * into d;
  url := format('%s/#/d/%s/records/delivery/%s', _portal_base(), org.slug, tok);
  went := _pir_emailed(_queue_email('public_records_delivery', null, mail, r.requestor_name, format('Records for your request %s', r.tracking_no),
    format(E'Your public information request %s has records ready.\n\nOpen the link below. We will email you a code to open the records. The link works until %s.\n\nIf you did not ask for records, ignore this email.\n\n%s', r.tracking_no, to_char(d.expires_at at time zone _pir_tz(), 'FMMonth FMDD, YYYY'), _sig_district()), url, 'Open the records'));
  if not went then
    update pir_deliveries set ended_at = now(), end_reason = 'The email could not be sent' where id = d.id;
    perform _pir_rlog(r.id, p_set, null, d.id, 'Ended', 'The email could not be sent');
    return refuse('pir.deliver', 'The email could not be sent: the district has reached its daily email limit. Send it again tomorrow, or raise the limit in Settings.'); end if;
  perform _pir_rlog(r.id, p_set, null, d.id, 'Sent', format('A link was emailed. It works until %s.', to_char(d.expires_at at time zone _pir_tz(), 'FMMonth FMDD, YYYY')));
  perform _pir_log(r.id, 'Records delivered', format('Set %s was sent to the requestor by a private link that works until %s.', s.no, to_char(d.expires_at at time zone _pir_tz(), 'FMMonth FMDD, YYYY')), jsonb_build_object('set', p_set, 'delivery', d.id));
  -- the step the clock listens for (0175): the information was produced, or the requestor was told it is ready
  if not exists (select 1 from pir_events where request = r.id and kind = 'Made available') and exists (select 1 from pir_clock_kinds where kind = 'Made available') then
    perform _pir_log(r.id, 'Made available', format('The information was produced, or the requestor was told it is ready. On %s.', to_char(_pir_today(), 'FMMonth FMDD, YYYY')), jsonb_build_object('on', _pir_today(), 'rule', 'tx.pia.ten_day_certify')); end if;
  withheld := exists (select 1 from jsonb_array_elements(s.sealed -> 'files') f where f ? 'marks' or f ? 'withheld');
  perform _publish('public_information.request.released', jsonb_build_object('request', r.id, 'tracking_no', r.tracking_no, 'set', s.no, 'files', (select count(*) from jsonb_array_elements(s.sealed -> 'files') f where f ? 'released_sha256'), 'withheld', withheld), null);
  perform write_audit('pir.deliver', 'Allowed', format('%s: sent set %s', r.tracking_no, s.no));
  return a || jsonb_build_object('delivery', d.id, 'expires_at', d.expires_at) || case when org.kind <> 'district' then jsonb_build_object('demo_link', url) else '{}' end;   -- demo districts log emails and send none
end $$;
create or replace function pir_delivery_end(p_delivery uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.deliver', 'public_information_office'); d pir_deliveries;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('pir.deliver', 'Say why the link is ended.'); end if;
  update pir_deliveries set ended_at = now(), ended_by = current_person_id(), end_reason = left(trim(p_reason), 300), pass_hash = null, code_hash = null where id = p_delivery and ended_at is null returning * into d;
  if d.id is null then return refuse('pir.deliver', 'That link has already ended.'); end if;
  perform _pir_rlog(d.request, d.set_id, null, d.id, 'Ended', trim(p_reason));
  perform _pir_log(d.request, 'Delivery ended', 'The link to the released records was ended. ' || trim(p_reason), jsonb_build_object('delivery', d.id));
  return a;
end $$;

-- The delivery a link names. Sets the district for the rest of the call, from the link itself (as signature links do, 0204).
create or replace function _pir_by_token(p_token text) returns pir_deliveries language plpgsql security definer set search_path = public as $$
declare o uuid; d pir_deliveries;
begin
  begin o := split_part(coalesce(p_token, ''), '.', 1)::uuid; exception when others then return null; end;
  if length(split_part(p_token, '.', 2)) < 40 then return null; end if;
  perform set_config('k12.org', o::text, true);
  select * into d from pir_deliveries where token_hash = _sig_hash(p_token);
  return d;
end $$;
create or replace function _pir_link_state(d pir_deliveries) returns text language sql stable security definer set search_path = public as $$
  select case when d.id is null then 'invalid'
    when d.ended_at is not null or (select status from pir_sets where id = d.set_id) is distinct from 'Approved' then 'ended'
    when d.expires_at < now() then 'expired' when d.code_attempts >= 5 then 'locked' else 'ok' end
$$;
create or replace function _pir_link_why(p_state text) returns text language sql immutable set search_path = public as $$
  select case p_state when 'ended' then 'This link was ended by the district. Ask the district for a new one.' when 'expired' then 'This link has expired. Ask the district for a new one.'
    when 'locked' then 'Too many wrong codes. Ask the district for a new link.' else 'This link isn''t valid. It may be from an older email, or it was copied only in part.' end
$$;
create or replace function _pir_passed(d pir_deliveries, p_pass text) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(d.pass_hash = _sig_hash(d.id::text || coalesce(p_pass, '')) and d.pass_expires_at > now(), false)
$$;
create or replace function public_records_open(p_token text, p_pass text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare d pir_deliveries := _pir_by_token(p_token); st text := _pir_link_state(d); s pir_sets;
begin
  if st <> 'ok' then return jsonb_build_object('allowed', false, 'state', st, 'reason', _pir_link_why(st)); end if;
  if not _pir_passed(d, p_pass) then
    return jsonb_build_object('allowed', true, 'state', 'prove', 'district', _sig_district(), 'email_hint', regexp_replace(d.to_email, '^(.).*(@.*)$', '\1•••\2'), 'code_sent', coalesce(d.code_expires_at > now(), false)); end if;
  select * into s from pir_sets where id = d.set_id;
  perform _pir_rlog(d.request, d.set_id, null, d.id, 'Opened', 'The list of records was opened with the code.');
  return jsonb_build_object('allowed', true, 'state', 'open', 'district', _sig_district(), 'tracking_no', s.sealed ->> 'request', 'expires_at', d.expires_at,
    -- what was approved, in the approved words; each file is found by its fingerprint, which a copy of the demo keeps
    'files', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', x.id, 'title', f ->> 'title', 'pages', f -> 'pages', 'withheld', f -> 'withheld', 'marks', f -> 'marks', 'sha256', f ->> 'released_sha256',
          'paper', case when coalesce(x.released_path, x.original_path) like 'sample:%' then true end)) order by n), '[]')
                from jsonb_array_elements(s.sealed -> 'files') with ordinality z(f, n) left join pir_set_files x on x.set_id = s.id and x.removed_at is null and x.original_sha256 = f ->> 'original_sha256'));
end $$;
create or replace function public_records_send_code(p_token text) returns jsonb language plpgsql security definer set search_path = public as $$
declare d pir_deliveries := _pir_by_token(p_token); st text := _pir_link_state(d); code text;
begin
  if st <> 'ok' then return jsonb_build_object('allowed', false, 'state', st, 'reason', _pir_link_why(st)); end if;
  if d.code_sent_at > now() - interval '1 minute' then return jsonb_build_object('allowed', false, 'reason', 'A code was just sent. Wait a minute and try again.'); end if;
  if d.codes_sent >= 20 then return jsonb_build_object('allowed', false, 'reason', 'This link has sent too many codes. Ask the district for a new link.'); end if;
  code := lpad((('x' || left(replace(gen_random_uuid()::text, '-', ''), 8))::bit(32)::bigint % 1000000)::text, 6, '0');
  update pir_deliveries set code_hash = _sig_hash(d.id::text || code), code_expires_at = now() + interval '10 minutes', code_sent_at = now(), codes_sent = codes_sent + 1 where id = d.id;
  if not _pir_emailed(_queue_email('public_records_code', null, d.to_email, null, 'Your code to open the records', format(E'Your code is %s. It works for 10 minutes.\n\nIf you did not open a records link just now, ignore this email.\n\n%s', code, _sig_district()))) then return jsonb_build_object('allowed', false, 'reason', 'The code could not be sent just now. Try again later, or contact the district.'); end if;
  perform _pir_rlog(d.request, d.set_id, null, d.id, 'Code sent');
  return jsonb_build_object('allowed', true, 'sent_to', regexp_replace(d.to_email, '^(.).*(@.*)$', '\1•••\2'))
      || case when (select kind from organizations where id = current_org()) <> 'district' then jsonb_build_object('demo_code', code) else '{}' end;   -- a demo sends no email and holds only made-up records
end $$;
-- The right code gives this browser a pass for 30 minutes. Someone else holding the link alone still has to ask for a code.
create or replace function public_records_prove(p_token text, p_code text) returns jsonb language plpgsql security definer set search_path = public as $$
declare d pir_deliveries := _pir_by_token(p_token); st text := _pir_link_state(d); pass text;
begin
  if st <> 'ok' then return jsonb_build_object('allowed', false, 'state', st, 'reason', _pir_link_why(st)); end if;
  if not coalesce(d.code_expires_at > now() and d.code_hash = _sig_hash(d.id::text || trim(coalesce(p_code, ''))), false) then
    update pir_deliveries set code_attempts = code_attempts + 1 where id = d.id returning * into d;
    perform _pir_rlog(d.request, d.set_id, null, d.id, 'Wrong code', format('Attempt %s of 5', d.code_attempts));
    return jsonb_build_object('allowed', false, 'reason', case when d.code_attempts >= 5 then _pir_link_why('locked') else 'That code isn''t right, or it has expired.' end);
  end if;
  pass := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
  update pir_deliveries set pass_hash = _sig_hash(d.id::text || pass), pass_expires_at = now() + interval '30 minutes', code_hash = null, code_expires_at = null, code_attempts = 0 where id = d.id;
  return jsonb_build_object('allowed', true, 'pass', pass);
end $$;
-- Which bytes a link may fetch: only a file of the approved set, only its released copy. The pir-release service asks this
-- as the visitor, then fetches and checks the bytes.
create or replace function public_records_file(p_token text, p_pass text, p_file uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare d pir_deliveries := _pir_by_token(p_token); st text := _pir_link_state(d); f pir_set_files; path text;
begin
  if st <> 'ok' then return jsonb_build_object('allowed', false, 'state', st, 'reason', _pir_link_why(st)); end if;
  if not _pir_passed(d, p_pass) then return jsonb_build_object('allowed', false, 'state', 'prove', 'reason', 'Ask for a new code to open the records.'); end if;
  select * into f from pir_set_files where id = p_file and set_id = d.set_id and removed_at is null and treatment in ('As it is', 'Pictures');
  path := case f.treatment when 'As it is' then f.original_path when 'Pictures' then f.released_path end;
  if path is null then return jsonb_build_object('allowed', false, 'reason', 'That file is not part of these records.'); end if;
  perform _pir_rlog(d.request, d.set_id, f.id, d.id, 'Downloaded', f.title);
  return jsonb_build_object('allowed', true, 'path', path, 'sample', case when path like 'sample:%' then substr(path, 8) end, 'pictures', f.treatment = 'Pictures',
    'sha256', case f.treatment when 'As it is' then f.original_sha256 else f.released_sha256 end, 'name', regexp_replace(f.title, '[^A-Za-z0-9 ._()-]+', '_', 'g') || case when f.title ~* '\.pdf$' then '' else '.pdf' end);
end $$;

-- ------------------------------------------------------------------ reads
create or replace function _pir_delivery_json(d pir_deliveries) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', d.id, 'to', d.to_email, 'sent_at', d.sent_at, 'sent_by', (select full_name from people where id = d.sent_by), 'expires_at', d.expires_at, 'note', d.to_note,
    'state', case _pir_link_state(d) when 'ok' then 'Open' when 'expired' then 'Expired' when 'locked' then 'Locked after five wrong codes' else 'Ended' end, 'end_reason', d.end_reason,
    'opens', (select count(*) from pir_release_log where delivery = d.id and kind = 'Opened'), 'downloads', (select count(*) from pir_release_log where delivery = d.id and kind = 'Downloaded'),
    'last_opened', (select max(at) from pir_release_log where delivery = d.id and kind in ('Opened', 'Downloaded')))
$$;
-- Whether this person may decide this set, and if not, why.
create or replace function _pir_may_approve(p_set uuid) returns boolean language sql stable security definer set search_path = public as $$
  select (_pir_can('pir.release') or _pir_is_legal_admin()) and s.submitted_by is distinct from current_person_id() and s.prepared_by is distinct from current_person_id()
     and not exists (select 1 from pir_set_files f where f.set_id = s.id and f.removed_at is null and current_person_id() in (f.added_by, f.released_by))
     and not exists (select 1 from pir_marks m join pir_set_files f on f.id = m.file where f.set_id = s.id and f.removed_at is null and m.by = current_person_id())
    from pir_sets s where s.id = p_set and s.status = 'Waiting for approval'
$$;
create or replace function _pir_set_json(s pir_sets) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', s.id, 'no', s.no, 'status', s.status, 'note', s.note, 'prepared_by', (select full_name from people where id = s.prepared_by), 'submitted_by', (select full_name from people where id = s.submitted_by), 'submitted_at', s.submitted_at,
    'approved_by', (select full_name from people where id = s.approved_by), 'approved_at', s.approved_at, 'back_reason', s.back_reason, 'back_by', (select full_name from people where id = s.back_by), 'seal', s.seal, 'sample', s.sample,
    'gaps', case when s.status = 'Draft' then to_jsonb(_pir_set_gaps(s.id)) else '[]' end, 'may_approve', coalesce(_pir_may_approve(s.id), false),
    'files', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'found', f.found, 'pages', f.pages, 'treatment', f.treatment, 'reason', f.reason, 'reason_note', f.reason_note, 'original_sha256', f.original_sha256, 'released_sha256', f.released_sha256,
        'marks_hash', _pir_marks_hash(f.id), 'copy', case when f.released_path is null then 'none' when f.released_marks is distinct from _pir_marks_hash(f.id) and f.released_path not like 'sample:%' then 'old' else 'ready' end,
        'opened_by_me', exists (select 1 from pir_release_log l where l.file = f.id and l.kind = 'Released copy opened' and l.by = current_person_id() and l.detail = case f.treatment when 'As it is' then f.original_sha256 else f.released_sha256 end),
        'marks', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'page', m.page, 'x', m.x, 'y', m.y, 'w', m.w, 'h', m.h, 'state', m.state, 'reason', m.reason, 'note', m.note, 'origin', m.origin, 'kind', m.kind, 'by', (select full_name from people where id = m.by), 'at', m.at) order by m.page, m.y, m.x), '[]')
                    from pir_marks m where m.file = f.id and m.state <> 'Removed')) order by f.added_at, f.id), '[]')
      from pir_set_files f where f.set_id = s.id and f.removed_at is null),
    'deliveries', (select coalesce(jsonb_agg(_pir_delivery_json(d) order by d.sent_at desc), '[]') from pir_deliveries d where d.set_id = s.id))
$$;
create or replace function pir_release(p_request uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('allowed', true, 'can_manage', _pir_can('pir.manage') and r.status not in ('Closed', 'Withdrawn'), 'can_deliver', _pir_can('pir.deliver'), 'can_release', _pir_can('pir.release'), 'can_counsel', _pir_is_legal_admin(),
      'request', jsonb_build_object('id', r.id, 'tracking_no', r.tracking_no, 'status', r.status, 'summary', coalesce(r.summary, left(regexp_replace(r.request_text, '\s+', ' ', 'g'), 200)), 'sample', r.sample, 'delivery', r.delivery, 'has_email', r.requestor_email is not null, 'email', r.requestor_email),
      'says', 'Software takes out what a person marked, for the reason that person gave. It decides nothing. This is not legal advice.', 'ruling', (select jsonb_build_object('text', 'Where no previous determination applies, withholding under an exception means asking the Attorney General by the 10th business day.', 'citation', citation, 'url', source_url)
          from legal_rules where baseline_version = current_legal_baseline() and rule_id = 'R-TX-PIA-004'),
      'reasons', _pir_reasons(), 'days', coalesce((_setting('pir_delivery_days') #>> '{}')::int, 14),
      'sets', (select coalesce(jsonb_agg(_pir_set_json(s) order by s.no desc), '[]') from pir_sets s where s.request = r.id),
      'not_in_a_set', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'kind', f.kind, 'held_by', f.held_by) order by f.at, f.id), '[]') from pir_found f
         where f.request = r.id and f.duplicate_of is null and (select v.responsive from pir_reviews v where v.found = f.id order by v.id desc limit 1) = 'Responsive'
           and not exists (select 1 from pir_set_files x join pir_sets s on s.id = x.set_id where x.found = f.id and x.removed_at is null and s.status <> 'Pulled back')))
    from pir_requests r where r.id = p_request), jsonb_build_object('allowed', false, 'reason', 'No such request.'))
   where _pir_can_view()
$$;
-- The ledger: what was given, when, to whom, and what was withheld under what. One row for each approved set.
create or replace function pir_ledger(p_request uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'rows', coalesce(jsonb_agg(jsonb_build_object('set', s.id, 'no', s.no, 'request', r.id, 'tracking_no', r.tracking_no, 'status', s.status, 'approved_by', (select full_name from people where id = s.approved_by), 'approved_at', s.approved_at,
      'seal', s.seal, 'back_reason', case when s.status = 'Pulled back' then s.back_reason end, 'sample', s.sample, 'files', s.sealed -> 'files',
      'deliveries', (select coalesce(jsonb_agg(_pir_delivery_json(d) order by d.sent_at desc), '[]') from pir_deliveries d where d.set_id = s.id),
      'log', case when p_request is not null then (select coalesce(jsonb_agg(jsonb_build_object('at', l.at, 'kind', l.kind, 'detail', case when l.kind like '%copy opened' or l.kind = 'Original opened' then (select title from pir_set_files where id = l.file) else l.detail end,
          'by', coalesce((select full_name from people where id = l.by), 'The requestor''s link')) order by l.id desc), '[]') from pir_release_log l where l.set_id = s.id) end) order by s.approved_at desc), '[]'))
    from pir_sets s join pir_requests r on r.id = s.request where s.sealed is not null and (p_request is null or s.request = p_request) having _pir_can_view()
$$;
create or replace function pir_release_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with o as (select r.*, (select s from pir_sets s where s.request = r.id order by s.no desc limit 1) s, (_pir_review_counts(r.id) ->> 'responsive')::int responsive from pir_requests r)
  select jsonb_build_object('allowed', true, 'can_manage', _pir_can('pir.manage'), 'can_counsel', _pir_is_legal_admin(), 'reasons', _pir_reasons(), 'today', _pir_today(),
    'counts', jsonb_build_object('waiting', (select count(*) from pir_sets where status = 'Waiting for approval'), 'draft', (select count(*) from pir_sets where status = 'Draft'),
      'to_send', (select count(*) from pir_sets s where s.status = 'Approved' and not exists (select 1 from pir_deliveries d where d.set_id = s.id)), 'open_links', (select count(*) from pir_deliveries d where _pir_link_state(d) = 'ok')),
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'tracking_no', o.tracking_no, 'summary', coalesce(o.summary, left(regexp_replace(o.request_text, '\s+', ' ', 'g'), 110)), 'status', o.status, 'sample', o.sample, 'responsive', o.responsive,
        'set', case when (o.s).id is null then null else jsonb_build_object('no', (o.s).no, 'status', (o.s).status, 'files', (select count(*) from pir_set_files f where f.set_id = (o.s).id and f.removed_at is null), 'may_approve', coalesce(_pir_may_approve((o.s).id), false),
          'sent', exists (select 1 from pir_deliveries d where d.set_id = (o.s).id)) end) order by ((o.s).status is not distinct from 'Waiting for approval') desc, o.received_at, o.tracking_no), '[]')
      from o where (o.s).id is not null or (o.status not in ('Closed', 'Withdrawn') and o.responsive > 0)))
   where _pir_can_view()
$$;

-- ------------------------------------------------------------------ closing says what the set says
do $$ declare d text := pg_get_functiondef('pir_set_status(uuid, text, text, text)'::regprocedure); k text := $x$    update pir_requests set status = 'Closed', close_reason = p_reason$x$; begin
  if position(k in d) = 0 then raise exception 'pir_set_status changed; update this migration'; end if;
  execute replace(d, k, $x$    if exists (select 1 from pir_sets s join pir_set_files f on f.set_id = s.id and f.removed_at is null where s.request = p_id and s.status in ('Draft', 'Waiting for approval')) then return refuse(act, 'A set of records is still being prepared or waiting for approval on the Release screen. Finish it, or take its files off.'); end if;
    if p_reason = 'Released in full' and exists (select 1 from pir_sets s, jsonb_array_elements(s.sealed -> 'files') f where s.request = p_id and s.status = 'Approved' and (f ? 'marks' or f ? 'withheld')) then
      return refuse(act, 'Something was withheld from the records that were approved. Close it as released in part.'); end if;
$x$ || k);
end $$;

-- ------------------------------------------------------------------ grants
revoke all on function _pir_keep_released(), _pir_reasons(), _pir_reason_ok(text), _pir_rlog(uuid, uuid, uuid, uuid, text, text), _pir_marks_hash(uuid), _pir_draft_file(uuid), _pir_stored(text), _pir_set_gaps(uuid), _pir_set_contents(uuid),
  _pir_emailed(uuid), _pir_by_token(text), _pir_link_state(pir_deliveries), _pir_link_why(text), _pir_passed(pir_deliveries, text), _pir_delivery_json(pir_deliveries), _pir_may_approve(uuid), _pir_set_json(pir_sets) from public, anon, authenticated;
do $$ declare f text; begin
  foreach f in array array['pir_storage_access(text, boolean)', 'pir_save_withhold_reason(jsonb)', 'pir_retire_withhold_reason(uuid)', 'pir_file_path(uuid, text)', 'pir_file_add(uuid, jsonb)', 'pir_file_remove(uuid)', 'pir_file_treat(uuid, text, text, text)',
      'pir_mark_add(uuid, jsonb)', 'pir_mark_change(uuid, text)', 'pir_released_copy(uuid, jsonb)', 'pir_file_open(uuid, text)', 'pir_set_submit(uuid, text)', 'pir_set_take_back(uuid)', 'pir_set_decide(uuid, boolean, text)', 'pir_set_pull_back(uuid, text)',
      'pir_deliver(uuid, text, text)', 'pir_delivery_end(uuid, text)', 'pir_release(uuid)', 'pir_ledger(uuid)', 'pir_release_overview()'] loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f);
  end loop;
  foreach f in array array['public_records_open(text, text)', 'public_records_send_code(text)', 'public_records_prove(text, text)', 'public_records_file(text, text, uuid)'] loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f);
  end loop;
end $$;
select _hand_functions_to_app();
