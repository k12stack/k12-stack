-- 0152 SIS wave, phase 0: safeguards (docs/work-orders/2026-12-04-sis.md, docs/design/sis-safeguards.md).
-- Owner decisions: docs/decisions/0004-sis.md.
--
-- Why this comes first. The two largest student-data breaches both used a valid login and a bulk export
-- (docs/design/sis-safeguards.md cites them). So before the SIS holds attendance, discipline or a special education
-- file, it has: a class on every student field, masking with a logged reveal, field encryption for the most
-- sensitive values, one export service with limits and a second approver, named shares for other stacks,
-- emergency access that tells someone, and access reviews that lapse.
--
-- RECOMMENDED PRACTICE, not a legal requirement, unless a line cites a law. FERPA's disclosure rules are the
-- knowledge base's (07-confidentiality-and-privacy.md), where 34 CFR 99.32 is marked LEGAL REVIEW REQUIRED.

-- ------------------------------------------------------------------ the class of every student field (global, code)
create table sis_fields (
  tbl    text not null,
  col    text not null,
  class  text not null check (class in ('directory', 'education', 'restricted', 'high')),
  label  text not null,
  mask   text not null default 'hidden' check (mask in ('none', 'year', 'last4', 'initial', 'hidden')),
  primary key (tbl, col)
);
alter table sis_fields enable row level security;
create policy sis_fields_read on sis_fields for select to authenticated using (true);
grant select on sis_fields to authenticated, k12_app;
insert into sis_fields (tbl, col, class, label, mask) values
  ('students', 'first_name', 'directory', 'First name', 'none'), ('students', 'last_name', 'directory', 'Last name', 'none'),
  ('students', 'grade', 'directory', 'Grade', 'none'), ('students', 'campus', 'directory', 'Campus', 'none'),
  ('students', 'local_id', 'education', 'Student number', 'none'), ('students', 'email', 'education', 'School email', 'none'),
  ('students', 'status', 'education', 'Enrollment status', 'none'), ('students', 'withdrawn_on', 'education', 'Withdrawal date', 'none'),
  ('guardians', 'language', 'education', 'Home language for messages', 'none'),
  ('students', 'birth_date', 'restricted', 'Date of birth', 'year'),
  ('guardians', 'full_name', 'education', 'Adult''s name', 'none'), ('guardians', 'email', 'restricted', 'Adult''s email', 'initial'),
  ('guardians', 'phone', 'restricted', 'Adult''s phone', 'last4'), ('guardians', 'address', 'restricted', 'Home address', 'hidden');

-- What the assistant may be given: nothing restricted or above. Enforced where data is fetched for it.
create or replace function sis_ai_allowed(p_tbl text, p_col text) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select class in ('directory', 'education') from sis_fields where tbl = p_tbl and col = p_col), false)
$$;

create or replace function sis_mask(p_value text, p_how text) returns text language sql immutable set search_path = public as $$
  select case when p_value is null or p_value = '' then null
              when p_how = 'none' then p_value
              when p_how = 'year' then left(p_value, 4)
              when p_how = 'last4' then '•••• ' || right(regexp_replace(p_value, '\D', '', 'g'), 4)
              when p_how = 'initial' then left(p_value, 1) || '•••' || coalesce(substring(p_value from '@.*$'), '')
              else '••••••' end
$$;

-- ------------------------------------------------------------------ capabilities, roles and settings (defaults, then per district)
insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('sis.reveal', 'student_records', 'Data protection', 'Reveal a masked field', 'See a masked value (date of birth, phone, address) for one student. Each reveal is logged with its reason.', true, 60),
  ('sis.export', 'student_records', 'Data protection', 'Export student data', 'Ask for an export of student data. Large or sensitive exports wait for a second person.', true, 61),
  ('sis.export.approve', 'student_records', 'Data protection', 'Approve an export', 'Approve an export someone else asked for. Never your own.', true, 62),
  ('sis.programs.view', 'student_records', 'Data protection', 'See special programs detail', 'Special education, Section 504 and other program records, encrypted at rest. Named roles only.', true, 63),
  ('sis.breakglass', 'student_records', 'Data protection', 'Emergency access', 'Open a highly restricted record outside your role for a limited time. The department head and superintendent are told at once.', true, 64),
  ('sis.protect.manage', 'student_records', 'Data protection', 'Manage data protection', 'See the access log, run access reviews and switch data shares to other stacks on or off.', true, 65)
on conflict (key) do nothing;

create table sis_role_defaults (base text not null, capability text not null, primary key (base, capability));
create table sis_setting_defaults (key text primary key, value jsonb not null, basis text not null, category text not null, label text not null, value_type text not null, owner text not null);
do $$ declare t text; begin
  foreach t in array array['sis_role_defaults', 'sis_setting_defaults'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (true)', t || '_read', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $$;
-- No new roles: the role catalog is the authority model's, and changing it needs the owner (docs/decisions/0004-sis.md).
-- A registrar, case manager, diagnostician or nurse is a title. The Director of Student Services or a principal's
-- chief gives that named person the capability (set_person_capability, 0025), and access reviews confirm it.
insert into sis_role_defaults (base, capability) values
  ('Principal', 'sis.reveal'), ('Principal', 'sis.export'), ('Principal', 'sis.export.approve'), ('Principal', 'sis.programs.view'), ('Principal', 'sis.breakglass'),
  ('Assistant Principal', 'sis.reveal'), ('Assistant Principal', 'sis.export'), ('Assistant Principal', 'sis.programs.view'), ('Assistant Principal', 'sis.breakglass'),
  ('Counselor', 'sis.reveal'), ('Counselor', 'sis.breakglass'),
  ('Attendance Clerk', 'sis.reveal'), ('Administrative Assistant', 'sis.reveal'),
  ('Director', 'sis.reveal'), ('Director', 'sis.export'), ('Director', 'sis.export.approve'), ('Director', 'sis.programs.view'),
  ('Director', 'sis.breakglass'), ('Director', 'sis.protect.manage'),
  ('Assistant Director', 'sis.reveal'), ('Assistant Director', 'sis.export'), ('Manager', 'sis.reveal'), ('Manager', 'sis.export');
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('sis_export_second_approver_rows', '50', 'A district choice. An export of more students than this waits for a second person. Bulk export is how the largest student-data breaches happened.', 'Student data protection', 'Exports over this many students need a second person', 'number', 'department:student_services'),
  ('sis_export_restricted_enabled', 'true', 'A district choice. Off: no export may include dates of birth, addresses or phone numbers.', 'Student data protection', 'Allow exports that include restricted fields', 'boolean', 'department:student_services'),
  ('sis_reveal_reason_required', 'true', 'A district choice. On: revealing a masked field needs a written reason.', 'Student data protection', 'Ask for a reason before revealing a masked field', 'boolean', 'department:student_services'),
  ('sis_break_glass_enabled', 'true', 'A district choice. Off: nobody outside the named roles can open a highly restricted record, even in an emergency.', 'Student data protection', 'Allow emergency access', 'boolean', 'department:student_services'),
  ('sis_break_glass_minutes', '60', 'A district choice. How long emergency access to one student''s record lasts.', 'Student data protection', 'Emergency access lasts this many minutes', 'number', 'department:student_services'),
  ('sis_access_review_days', '180', 'A district choice. How often each sensitive permission must be confirmed by a department head.', 'Student data protection', 'Days between access reviews', 'number', 'department:student_services');

-- Applies the defaults to one district. Later SIS phases add rows to the two tables and run it again.
create or replace function _sis_setup(p_org uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  insert into role_capabilities (org_id, base, capability) select p_org, base, capability from sis_role_defaults on conflict do nothing;
  insert into settings (org_id, key, value, basis, category, label, value_type, owner)
    select p_org, d.key, d.value, d.basis, d.category, d.label, d.value_type, d.owner from sis_setting_defaults d
     where not exists (select 1 from settings s where s.org_id = p_org and s.key = d.key);
end $$;
create or replace function _sis_on_stack() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.stack_id = 'student_records' then perform _sis_setup(new.org_id); end if;
  return new;
end $$;
create trigger sis_on_stack after insert on org_stacks for each row execute function _sis_on_stack();
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

-- ------------------------------------------------------------------ the log of every sensitive act
create table sensitive_access_log (
  id       uuid primary key default gen_random_uuid(),   -- uuid keys throughout: a visitor sandbox is a renumbered copy (0013)
  person   uuid references people(id),
  student  uuid references students(id),
  action   text not null check (action in ('reveal', 'decrypt', 'export', 'break_glass', 'share')),
  field    text,
  reason   text,
  detail   jsonb not null default '{}',
  at       timestamptz not null default now()
);
create table sis_break_glass (
  id      uuid primary key default gen_random_uuid(),
  person  uuid not null references people(id),
  student uuid not null references students(id),
  reason  text not null,
  starts  timestamptz not null default now(),
  ends    timestamptz not null
);
create table sis_exports (
  id          uuid primary key default gen_random_uuid(),
  kind        text not null,
  purpose     text not null,
  destination text not null,
  classes     text[] not null,
  campus      uuid,
  row_count   int not null default 0,
  status      text not null default 'Waiting' check (status in ('Ready', 'Waiting', 'Downloaded', 'Refused')),
  requested_by uuid references people(id),
  approved_by uuid references people(id),
  requested_at timestamptz not null default now(),
  decided_at  timestamptz,
  downloaded_at timestamptz
);
-- Who is in an export: rows, not an array, so the log and a sandbox copy can follow each student.
create table sis_export_students (export uuid not null references sis_exports(id) on delete cascade, student uuid not null references students(id), primary key (export, student));
create table sis_share_settings (key text not null, enabled boolean not null, set_by uuid references people(id), set_at timestamptz not null default now());
create table sis_access_reviews (id uuid primary key default gen_random_uuid(), opened_by uuid references people(id), opened_at timestamptz not null default now(), due date not null, closed_at timestamptz);
create table sis_access_review_items (
  review uuid not null references sis_access_reviews(id), person uuid not null references people(id), capability text not null,
  confirmed_by uuid references people(id), confirmed_at timestamptz, lapsed boolean not null default false
);
select _org_table(t) from unnest(array['sensitive_access_log', 'sis_break_glass', 'sis_exports', 'sis_export_students', 'sis_share_settings', 'sis_access_reviews', 'sis_access_review_items']::regclass[]) t;
alter table sis_share_settings add primary key (org_id, key);
alter table sis_access_review_items add primary key (org_id, review, person, capability);
create index on sensitive_access_log (student, at desc);
select _legal_hold_guard_on('sensitive_access_log');
select _legal_hold_guard_on('sis_exports');

create or replace function sis_protector() returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), 'sis.protect.manage')
$$;
create or replace function sis_can(p_capability text) returns boolean language sql stable security definer set search_path = public as $$
  select p_capability like 'sis.%' and has_capability(current_person_id(), p_capability)
$$;
create policy sal_read on sensitive_access_log for select to authenticated using ((select sis_protector()) or person = (select current_person_id()));
create policy sbg_read on sis_break_glass for select to authenticated using ((select sis_protector()) or person = (select current_person_id()));
create policy sex_read on sis_exports for select to authenticated using ((select sis_protector()) or requested_by = (select current_person_id())
  or (select sis_can('sis.export.approve')));
create policy sxs_read on sis_export_students for select to authenticated using ((select sis_protector()));
create policy sss_read on sis_share_settings for select to authenticated using ((select current_level()) between 1 and 6);
create policy sar_read on sis_access_reviews for select to authenticated using ((select sis_protector()));
create policy sari_read on sis_access_review_items for select to authenticated using ((select sis_protector()));

-- ------------------------------------------------------------------ masking: the browser never receives a restricted column
revoke select on students, guardians from authenticated;
grant select (id, local_id, first_name, last_name, grade, campus, status, withdrawn_on, created_at, org_id, email, auth_user_id) on students to authenticated;
grant select (id, auth_user_id, full_name, created_at, org_id, language) on guardians to authenticated;

-- A guardian still reads their own contact details; staff get the mask.
create or replace function my_guardian_profile() returns jsonb language sql stable security definer set search_path = public as $$
  select to_jsonb(g) - 'org_id' from guardians g where g.id = current_guardian_id()
$$;

create or replace function student_roster(p_campus uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'local_id', s.local_id, 'first_name', s.first_name, 'last_name', s.last_name,
           'grade', s.grade, 'campus', s.campus, 'status', s.status, 'born', sis_mask(s.birth_date::text, 'year'),
           'adults', (select coalesce(jsonb_agg(jsonb_build_object('guardian', g.id, 'name', g.full_name, 'is_primary', sg.is_primary,
                               'identity_verified', sg.identity_verified, 'pickup', sg.pickup,
                               'email', sis_mask(g.email, 'initial'), 'phone', sis_mask(g.phone, 'last4')) order by sg.is_primary desc, g.full_name), '[]')
                        from student_guardians sg join guardians g on g.id = sg.guardian where sg.student = s.id and sg.active))
           order by s.last_name, s.first_name), '[]')
    from students s
   where has_capability(current_person_id(), 'campus.students.view') and s.campus = any (student_campus_scope(current_person_id()))
     and (p_campus is null or s.campus = p_campus)
$$;

-- Highly restricted records: the named roles inside their campuses, or emergency access that has not run out.
create or replace function _sis_high_ok(p_student uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _student_staff(p_student, 'sis.programs.view')
      or exists (select 1 from sis_break_glass b where b.person = current_person_id() and b.student = p_student and now() between b.starts and b.ends)
$$;

-- One value, once, with a reason. p_row is the student for a students field and the adult for a guardians field.
create or replace function reveal_student_field(p_tbl text, p_col text, p_row uuid, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f sis_fields; sid uuid; v text; me uuid := current_person_id();
begin
  select * into f from sis_fields where tbl = p_tbl and col = p_col;
  if not found or p_tbl not in ('students', 'guardians') then return jsonb_build_object('allowed', false, 'reason', 'That is not a field that can be revealed here.'); end if;
  if p_tbl = 'students' then sid := p_row;
  else select sg.student into sid from student_guardians sg where sg.guardian = p_row and _student_staff(sg.student, 'sis.reveal') limit 1; end if;
  if sid is null or not _student_staff(sid, 'sis.reveal') or (f.class = 'high' and not _sis_high_ok(sid)) then
    perform write_audit('sis.reveal', 'Denied', format('%s.%s for %s', p_tbl, p_col, p_row));
    return jsonb_build_object('allowed', false, 'reason', 'You don''t have this student in your campuses, or revealing this field isn''t part of your role.');
  end if;
  if coalesce((_setting('sis_reveal_reason_required') #>> '{}')::boolean, true) and coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why you need it. The reason is kept with the log.');
  end if;
  execute format('select %I::text from %I where id = $1', p_col, p_tbl) into v using p_row;
  insert into sensitive_access_log (person, student, action, field, reason) values (me, sid, 'reveal', p_tbl || '.' || p_col, nullif(trim(p_reason), ''));
  return jsonb_build_object('allowed', true, 'value', v, 'label', f.label);
end $$;

-- ------------------------------------------------------------------ field encryption
-- The key never sits in a table. It comes from the database setting k12.sis_key (a district's own server) or from
-- the Supabase vault secret k12_sis_key (created on first use where the vault allows it), and each district's key is
-- derived from it with the district's id. With no key, highly restricted fields cannot be written or read:
-- "Encryption key not set". A backup or a direct table read shows ciphertext.
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'vault') then
    execute 'grant usage on schema vault to k12_app';
    execute 'grant select on vault.decrypted_secrets to k12_app';
    begin execute 'grant execute on function vault.create_secret(text, text, text) to k12_app'; exception when others then null; end;
  end if;
exception when others then raise notice 'vault grants skipped: %', sqlerrm;
end $$;

create or replace function _sis_key() returns text language plpgsql stable security definer set search_path = public as $$
declare k text := nullif(current_setting('k12.sis_key', true), '');
begin
  if current_org() is null then raise exception 'sis_key_missing' using hint = 'No district is selected.'; end if;
  if k is null then
    begin execute 'select decrypted_secret from vault.decrypted_secrets where name = ''k12_sis_key'' limit 1' into k;
    exception when others then k := null; end;
  end if;
  if k is null or length(k) < 32 then raise exception 'sis_key_missing' using hint = 'Encryption key not set. Set k12.sis_key or the vault secret k12_sis_key (32 characters or more).'; end if;
  -- A visitor sandbox is a copy of the demo district (synthetic data), so it reads with the demo district's key.
  return encode(extensions.hmac((select case when o.kind = 'sandbox' then coalesce((select d.id from organizations d where d.kind = 'demo' order by d.created_at limit 1), o.id)
                                             else o.id end::text from organizations o where o.id = current_org()), k, 'sha256'), 'hex');
end $$;
-- Creates the vault secret once, where there is a vault. Run by the owner after applying (docs/design/sis-safeguards.md).
create or replace function sis_key_ready() returns jsonb language plpgsql security definer set search_path = public as $$
declare ok boolean := true;
begin
  if coalesce(current_level(), 0) <> 6 then return jsonb_build_object('allowed', false, 'reason', 'The System Architect checks the encryption key.'); end if;
  begin perform _sis_key(); exception when others then ok := false; end;
  if not ok then
    begin execute 'select vault.create_secret(encode(extensions.gen_random_bytes(32), ''hex''), ''k12_sis_key'', ''K12 Stack: student field encryption'')';
          perform _sis_key(); ok := true;
    exception when others then ok := false; end;
  end if;
  return jsonb_build_object('allowed', true, 'ready', ok,
    'note', case when ok then 'The key is set. Highly restricted student fields are encrypted with it.' else 'Encryption key not set. Highly restricted fields cannot be saved until it is.' end);
end $$;
create or replace function sis_encrypt(p_text text) returns bytea language sql security definer set search_path = public as $$
  select case when p_text is null then null else extensions.pgp_sym_encrypt(p_text, _sis_key()) end
$$;
-- Decrypting is itself logged against the student.
create or replace function sis_decrypt(p_cipher bytea, p_student uuid, p_field text) returns text language plpgsql security definer set search_path = public as $$
begin
  if p_cipher is null then return null; end if;
  if not _sis_high_ok(p_student) then return null; end if;
  insert into sensitive_access_log (person, student, action, field) values (current_person_id(), p_student, 'decrypt', p_field);
  return extensions.pgp_sym_decrypt(p_cipher, _sis_key());
end $$;
revoke all on function _sis_key(), sis_encrypt(text), sis_decrypt(bytea, uuid, text) from public, anon, authenticated;

-- ------------------------------------------------------------------ emergency access
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('student.break_glass', 'student', 'Emergency access to a student record', true, '{inapp,email}', 'Emergency access used', '{who} opened a restricted record: {reason}', '#/student_records/data-protection'),
  ('student.export_waiting', 'student', 'A student data export needs approval', true, '{inapp}', 'An export is waiting', '{who} asked to export {count} students: {purpose}', '#/student_records/data-protection')
on conflict (topic) do nothing;

create or replace function break_glass(p_student uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); mins int := coalesce((_setting('sis_break_glass_minutes') #>> '{}')::int, 60); p uuid; who text;
begin
  if not coalesce((_setting('sis_break_glass_enabled') #>> '{}')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'Emergency access is turned off in this district.');
  end if;
  if not _student_staff(p_student, 'sis.breakglass') then
    perform write_audit('sis.break_glass', 'Denied', p_student::text);
    return jsonb_build_object('allowed', false, 'reason', 'Emergency access isn''t part of your role, or this student isn''t in your campuses.');
  end if;
  if length(coalesce(trim(p_reason), '')) < 10 then return jsonb_build_object('allowed', false, 'reason', 'Say what the emergency is. It goes to the department head and the superintendent.'); end if;
  insert into sis_break_glass (person, student, reason, ends) values (me, p_student, trim(p_reason), now() + make_interval(mins => mins));
  insert into sensitive_access_log (person, student, action, reason) values (me, p_student, 'break_glass', trim(p_reason));
  select full_name into who from people where id = me;
  for p in select distinct x from (select chief_head_over('student_services') x union select head_person from org_units where id = 'student_services'
                                   union select id from people where level = 5 and active) q where x is not null and x <> me loop
    perform notify(p, 'student.break_glass', jsonb_build_object('who', who, 'reason', trim(p_reason)), null);
  end loop;
  perform write_audit('sis.break_glass', 'Allowed', format('%s for %s minutes: %s', p_student, mins, trim(p_reason)));
  return jsonb_build_object('allowed', true, 'minutes', mins);
end $$;

-- ------------------------------------------------------------------ one export service
-- Each kind is a server function that returns rows for a set of students. Later phases register more kinds.
create table sis_export_kinds (
  kind    text primary key,
  label   text not null,
  classes text[] not null,
  fn      text not null            -- function(uuid[]) returns jsonb
);
alter table sis_export_kinds enable row level security;
create policy sis_export_kinds_read on sis_export_kinds for select to authenticated using (true);
grant select on sis_export_kinds to authenticated, k12_app;

create or replace function _export_roster(p_students uuid[]) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('student_number', s.local_id, 'last_name', s.last_name, 'first_name', s.first_name, 'grade', s.grade,
           'campus', (select name from records where id = s.campus)) order by s.last_name, s.first_name), '[]')
    from students s where s.id = any (p_students)
$$;
create or replace function _export_contacts(p_students uuid[]) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('student_number', s.local_id, 'student', s.last_name || ', ' || s.first_name, 'adult', g.full_name,
           'relationship', sg.relationship, 'phone', g.phone, 'email', g.email,
           'address', case when sg.address_confidential then 'Confidential' else g.address end) order by s.last_name, s.first_name), '[]')
    from students s join student_guardians sg on sg.student = s.id and sg.active join guardians g on g.id = sg.guardian
   where s.id = any (p_students)
$$;
revoke all on function _export_roster(uuid[]), _export_contacts(uuid[]) from public, anon, authenticated;
insert into sis_export_kinds (kind, label, classes, fn) values
  ('roster', 'Class or campus roster', '{directory,education}', '_export_roster'),
  ('contacts', 'Family contact list', '{directory,education,restricted}', '_export_contacts');

-- Asks for an export. It is Ready at once when it is small and holds nothing restricted; otherwise it waits.
create or replace function request_student_export(p_kind text, p_purpose text, p_destination text, p_campus uuid default null, p_students uuid[] default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare k sis_export_kinds; me uuid := current_person_id(); ids uuid[]; lim int := coalesce((_setting('sis_export_second_approver_rows') #>> '{}')::int, 50);
        waits boolean; id_ uuid; p uuid; who text;
begin
  select * into k from sis_export_kinds where kind = p_kind;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such export.'); end if;
  if not has_capability(me, 'sis.export') then
    perform write_audit('sis.export', 'Denied', p_kind);
    return jsonb_build_object('allowed', false, 'reason', 'Exporting student data isn''t part of your role.');
  end if;
  if length(coalesce(trim(p_purpose), '')) < 10 or coalesce(trim(p_destination), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say what the export is for and where it is going. Both are kept with the log.');
  end if;
  if 'high' = any (k.classes) then return jsonb_build_object('allowed', false, 'reason', 'Highly restricted records are never exported in bulk. Share one student''s record with a named recipient instead.'); end if;
  if 'restricted' = any (k.classes) and not coalesce((_setting('sis_export_restricted_enabled') #>> '{}')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'This district has turned off exports that include restricted fields.');
  end if;
  select coalesce(array_agg(s.id), '{}') into ids from students s
   where s.campus = any (student_campus_scope(me)) and (p_campus is null or s.campus = p_campus) and (p_students is null or s.id = any (p_students))
     and s.status = 'enrolled';
  if cardinality(ids) = 0 then return jsonb_build_object('allowed', false, 'reason', 'No students in your campuses match.'); end if;
  waits := cardinality(ids) > lim or 'restricted' = any (k.classes);
  insert into sis_exports (kind, purpose, destination, classes, campus, row_count, status, requested_by)
    values (p_kind, trim(p_purpose), trim(p_destination), k.classes, p_campus, cardinality(ids), case when waits then 'Waiting' else 'Ready' end, me) returning id into id_;
  insert into sis_export_students (export, student) select id_, unnest(ids);
  if waits then
    select full_name into who from people where id = me;
    for p in select distinct a.person_id from role_assignments a where assignment_active(a) and a.person_id <> me and has_capability(a.person_id, 'sis.export.approve')
               and not exists (select 1 from students s where s.id = any (ids) and not s.campus = any (student_campus_scope(a.person_id))) limit 10 loop
      perform notify(p, 'student.export_waiting', jsonb_build_object('who', who, 'count', cardinality(ids), 'purpose', trim(p_purpose)), null);
    end loop;
  end if;
  perform write_audit('sis.export.request', 'Allowed', format('%s: %s students to %s (%s)', p_kind, cardinality(ids), trim(p_destination), case when waits then 'waiting' else 'ready' end));
  return jsonb_build_object('allowed', true, 'id', id_, 'status', case when waits then 'Waiting' else 'Ready' end, 'count', cardinality(ids), 'classes', to_jsonb(k.classes),
    'warning', format('%s students. Includes: %s. Going to: %s.', cardinality(ids), array_to_string(k.classes, ', '), trim(p_destination)));
end $$;

create or replace function decide_student_export(p_id uuid, p_approve boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare x sis_exports; me uuid := current_person_id();
begin
  select * into x from sis_exports where id = p_id for update;
  if not found or x.status <> 'Waiting' then return jsonb_build_object('allowed', false, 'reason', 'That export isn''t waiting.'); end if;
  if x.requested_by = me then return jsonb_build_object('allowed', false, 'reason', 'A second person approves an export. You asked for this one.'); end if;
  if not has_capability(me, 'sis.export.approve')
     or exists (select 1 from sis_export_students e join students s on s.id = e.student where e.export = p_id and not s.campus = any (student_campus_scope(me))) then
    perform write_audit('sis.export.approve', 'Denied', p_id::text);
    return jsonb_build_object('allowed', false, 'reason', 'Approving this export isn''t part of your role.');
  end if;
  update sis_exports set status = case when p_approve then 'Ready' else 'Refused' end, approved_by = me, decided_at = now() where id = p_id;
  perform write_audit('sis.export.approve', 'Allowed', format('%s %s', p_id, case when p_approve then 'approved' else 'refused' end));
  return jsonb_build_object('allowed', true, 'status', case when p_approve then 'Ready' else 'Refused' end);
end $$;

-- The rows, once, to whoever asked. One log line per student, so "who exported this child's data" has an answer.
create or replace function download_student_export(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare x sis_exports; k sis_export_kinds; out jsonb; ids uuid[];
begin
  select * into x from sis_exports where id = p_id for update;
  if not found or x.requested_by is distinct from current_person_id() then return jsonb_build_object('allowed', false, 'reason', 'Only whoever asked for an export downloads it.'); end if;
  if x.status <> 'Ready' then return jsonb_build_object('allowed', false, 'reason', case x.status when 'Waiting' then 'It is waiting for a second person.' when 'Downloaded' then 'It was already downloaded. Ask again if you need it again.' else 'It was refused.' end); end if;
  select * into k from sis_export_kinds where kind = x.kind;
  select coalesce(array_agg(student), '{}') into ids from sis_export_students where export = p_id;
  execute format('select %I($1)', k.fn) into out using ids;
  insert into sensitive_access_log (person, student, action, field, reason, detail)
    select current_person_id(), s, 'export', x.kind, x.purpose, jsonb_build_object('export', x.id, 'destination', x.destination) from unnest(ids) s;
  update sis_exports set status = 'Downloaded', downloaded_at = now() where id = p_id;
  return jsonb_build_object('allowed', true, 'rows', out, 'kind', x.kind);
end $$;

-- ------------------------------------------------------------------ named shares for other stacks
-- A stack never reads student tables. It asks for a share by key; the share returns the least that stack needs.
create table sis_shares (
  key        text primary key,
  consumer   text not null,          -- the stack that may call it
  label      text not null,
  fields     text[] not null,
  classes    text[] not null,
  fn         text not null,          -- function(jsonb) returns jsonb
  default_on boolean not null default false
);
alter table sis_shares enable row level security;
create policy sis_shares_read on sis_shares for select to authenticated using (true);
grant select on sis_shares to authenticated, k12_app;

create or replace function _share_transport_riders(p_args jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('student', s.id, 'name', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'campus', s.campus,
           'pickup_adults', (select coalesce(jsonb_agg(g.full_name), '[]') from student_guardians sg join guardians g on g.id = sg.guardian
                              where sg.student = s.id and sg.active and sg.pickup),
           'address', (select case when sg.address_confidential then null else g.address end from student_guardians sg join guardians g on g.id = sg.guardian
                        where sg.student = s.id and sg.active and sg.is_primary limit 1))), '[]')
    from students s where s.status = 'enrolled' and (p_args ->> 'campus' is null or s.campus = (p_args ->> 'campus')::uuid)
$$;
revoke all on function _share_transport_riders(jsonb) from public, anon, authenticated;
insert into sis_shares (key, consumer, label, fields, classes, fn, default_on) values
  ('transportation.riders', 'transportation', 'Riders for routing', '{name,grade,campus,pickup adults,home address unless confidential}', '{directory,restricted}', '_share_transport_riders', false);

-- Server functions only. Logged as one line with the count; no program or disability detail is ever in a share.
create or replace function student_share(p_key text, p_args jsonb default '{}') returns jsonb language plpgsql security definer set search_path = public as $$
declare s sis_shares; out jsonb; on_ boolean;
begin
  select * into s from sis_shares where key = p_key;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such share.'); end if;
  select enabled into on_ from sis_share_settings where key = p_key;
  if not coalesce(on_, s.default_on) then return jsonb_build_object('allowed', false, 'reason', format('This district has not turned on "%s" for the %s stack.', s.label, s.consumer)); end if;
  execute format('select %I($1)', s.fn) into out using coalesce(p_args, '{}');
  insert into sensitive_access_log (person, action, field, detail) values (current_person_id(), 'share', p_key, jsonb_build_object('rows', jsonb_array_length(out), 'consumer', s.consumer));
  return jsonb_build_object('allowed', true, 'rows', out);
end $$;
revoke all on function student_share(text, jsonb) from public, anon, authenticated;

create or replace function set_student_share(p_key text, p_on boolean) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not sis_protector() then return jsonb_build_object('allowed', false, 'reason', 'Managing data shares isn''t part of your role.'); end if;
  if not exists (select 1 from sis_shares where key = p_key) then return jsonb_build_object('allowed', false, 'reason', 'There is no such share.'); end if;
  insert into sis_share_settings (key, enabled, set_by) values (p_key, coalesce(p_on, false), current_person_id())
    on conflict (org_id, key) do update set enabled = excluded.enabled, set_by = excluded.set_by, set_at = now();
  perform write_audit('sis.share.set', 'Allowed', format('%s %s', p_key, case when p_on then 'on' else 'off' end));
  return jsonb_build_object('allowed', true);
end $$;

-- ------------------------------------------------------------------ access reviews
create or replace function open_sis_access_review(p_due date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare id_ uuid; n int;
begin
  if not sis_protector() then return jsonb_build_object('allowed', false, 'reason', 'Running an access review isn''t part of your role.'); end if;
  if exists (select 1 from sis_access_reviews where closed_at is null) then return jsonb_build_object('allowed', false, 'reason', 'A review is already open. Finish it first.'); end if;
  insert into sis_access_reviews (opened_by, due) values (current_person_id(), coalesce(p_due, current_date + 14)) returning id into id_;
  insert into sis_access_review_items (review, person, capability)
    select distinct id_, a.person_id, c.key from role_assignments a join capabilities c on c.app_id = 'student_records' and c.sensitive and c.key like 'sis.%'
     where assignment_active(a) and has_capability(a.person_id, c.key);
  get diagnostics n = row_count;
  return jsonb_build_object('allowed', true, 'id', id_, 'items', n);
end $$;

create or replace function confirm_sis_access(p_review uuid, p_person uuid, p_capability text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not sis_protector() then return jsonb_build_object('allowed', false, 'reason', 'Confirming access isn''t part of your role.'); end if;
  if p_person = current_person_id() then return jsonb_build_object('allowed', false, 'reason', 'Someone else confirms your own access.'); end if;
  update sis_access_review_items set confirmed_by = current_person_id(), confirmed_at = now()
   where review = p_review and person = p_person and capability = p_capability and not lapsed;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That line isn''t in this review.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- Daily: a review past its due date closes, and what nobody confirmed lapses (a deny the Architect or a head can lift).
create or replace function close_sis_access_reviews() returns int language plpgsql security definer set search_path = public as $$
declare r record; n int := 0; k int;
begin
  for r in select * from sis_access_reviews where closed_at is null and due < current_date loop
    perform set_config('k12.org', r.org_id::text, true);
    insert into person_capabilities (person_id, capability, effect, reason)
      select i.person, i.capability, 'deny', 'Access review ' || r.due || ': not confirmed' from sis_access_review_items i
       where i.review = r.id and i.confirmed_at is null
         and not exists (select 1 from person_capabilities p where p.person_id = i.person and p.capability = i.capability);
    get diagnostics k = row_count; n := n + k;
    update sis_access_review_items set lapsed = true where review = r.id and confirmed_at is null;
    update sis_access_reviews set closed_at = now() where id = r.id;
  end loop;
  return n;
end $$;
revoke all on function close_sis_access_reviews() from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'sis-access-reviews';
    perform cron.schedule('sis-access-reviews', '20 11 * * *', 'select close_sis_access_reviews()');
  end if;
end $$;

-- What the Data protection screen reads on open.
create or replace function sis_protection_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'manager', sis_protector(),
    'can_export', has_capability(current_person_id(), 'sis.export'), 'can_approve', has_capability(current_person_id(), 'sis.export.approve'),
    'fields', (select jsonb_agg(to_jsonb(f) order by f.tbl, f.class, f.col) from sis_fields f),
    'kinds', (select jsonb_agg(jsonb_build_object('kind', kind, 'label', label, 'classes', classes) order by label) from sis_export_kinds),
    'shares', (select jsonb_agg(jsonb_build_object('key', s.key, 'consumer', s.consumer, 'label', s.label, 'fields', s.fields, 'classes', s.classes,
                 'enabled', coalesce((select enabled from sis_share_settings x where x.key = s.key), s.default_on)) order by s.key) from sis_shares s),
    'exports', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'kind', e.kind, 'purpose', e.purpose, 'destination', e.destination, 'count', e.row_count,
                  'classes', e.classes, 'status', e.status, 'mine', e.requested_by = current_person_id(),
                  'who', (select full_name from people where id = e.requested_by), 'at', e.requested_at) order by e.requested_at desc), '[]')
                  from (select * from sis_exports order by requested_at desc limit 50) e),
    'log', case when sis_protector() then (select coalesce(jsonb_agg(jsonb_build_object('at', l.at, 'who', (select full_name from people where id = l.person),
                  'student', (select first_name || ' ' || last_name from students where id = l.student), 'action', l.action, 'field', l.field, 'reason', l.reason) order by l.at desc), '[]')
                  from (select * from sensitive_access_log order by at desc limit 100) l) else '[]' end,
    'review', (select jsonb_build_object('id', r.id, 'due', r.due,
                 'items', (select coalesce(jsonb_agg(jsonb_build_object('person', i.person, 'name', (select full_name from people where id = i.person), 'capability', i.capability,
                            'label', (select label from capabilities where key = i.capability), 'confirmed', i.confirmed_at is not null) order by 2), '[]')
                            from sis_access_review_items i where i.review = r.id))
                 from sis_access_reviews r where r.closed_at is null and sis_protector() limit 1))
   where has_capability(current_person_id(), 'campus.students.view')
$$;

grant execute on function sis_ai_allowed(text, text), sis_mask(text, text), student_roster(uuid), reveal_student_field(text, text, uuid, text), break_glass(uuid, text),
  request_student_export(text, text, text, uuid, uuid[]), decide_student_export(uuid, boolean), download_student_export(uuid), set_student_share(text, boolean),
  open_sis_access_review(date), confirm_sis_access(uuid, uuid, text), sis_protection_overview(), sis_protector(), sis_can(text), my_guardian_profile(), sis_key_ready() to authenticated;

select _hand_functions_to_app();
