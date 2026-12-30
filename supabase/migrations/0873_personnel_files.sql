-- 0873: a personnel file for each employee (rivals audit, December 2026).
-- What it is   documents by person, each of a kind. The district makes its own kinds and says for each: whether the person sees it, whether their
--              supervisors do, whether all of Human Resources does or only its managers, and how many years it is kept.
-- The person   sees their own on My papers, on the website and the phone, and may open what their district lets them see.
-- Openings     every one is written down before the file can be read: the storage rule asks for a line in hr_file_opens from the last ten minutes.
-- Kept apart   an I-9 or a medical paper can't be put in. A kind can't be named for one, a title that reads like one is turned away, and the person
--              filing it says it is neither. K12 Stack can't read what is inside a file, so that answer is the filer's.
-- Not deleted  a document put in by mistake is taken out with a reason: nobody opens it from then on, and it stays under any legal hold.
--              How long a kind is kept is the district's own number, shown as a date and never acted on. No legal period is suggested.
-- Already here contracts, certificates, service records, pay and discipline keep their own places and rules. This doesn't copy them.
--
-- Rules read Dec 29, 2026, not confirmed by counsel:
--   Medical information about an employee is kept on separate forms and in separate files. 29 CFR 1630.14(b)(1) and (c)(1),
--   law.cornell.edu/cfr/text/29/1630.14
--   What is on a Form I-9 is used only for the law it is for. 8 CFR 274a.2(b)(4), law.cornell.edu/cfr/text/8/274a.2 (0871)
--   What the Texas Education Code or the State's retention schedule asks of a personnel file was NOT read: ask counsel.
-- Space: files are in storage (bucket personnel-files, 10 MB each, photos made smaller first), not the database. A document's row is about half a
-- KB with its indexes. 1,000 employees with twelve documents each: about 6 MB in the database, and about 2.4 GB of storage at 200 KB a document,
-- which is more than the free plan's storage. No timed job.
-- Checks: stacks/people/tests/personnel_files.test.sql.
create table personnel_kinds (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) between 2 and 80), person_sees boolean not null default true, boss_sees boolean not null default false,
  managers_only boolean not null default false, keep_years int check (keep_years between 0 and 100), keep_from text not null default 'left' check (keep_from in ('added', 'left')),
  active boolean not null default true, set_by uuid references people(id) default current_person_id(), set_at timestamptz not null default now()
);
comment on column personnel_kinds.keep_years is 'The district''s own number. Null until it sets one: K12 Stack suggests none.';
select _org_table('personnel_kinds');
select _legal_hold_guard_on('personnel_kinds');
create unique index personnel_kinds_name on personnel_kinds (org_id, lower(trim(name)));
create table personnel_documents (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id), kind uuid not null references personnel_kinds(id), title text not null check (length(trim(title)) between 1 and 160), dated_on date,
  path text not null, sha256 text check (sha256 ~ '^[0-9a-f]{64}$'), bytes bigint, added_by uuid references people(id) default current_person_id(), added_at timestamptz not null default now(),
  out_at timestamptz, out_by uuid references people(id), out_why text, check (sha256 is not null or path like 'sample:%')
);
select _org_table('personnel_documents');
select _legal_hold_guard_on('personnel_documents');
create index personnel_documents_person on personnel_documents (person, added_at desc);
create index personnel_documents_kind on personnel_documents (kind);
create unique index personnel_documents_once on personnel_documents (org_id, person, path) where out_at is null and path not like 'sample:%';
revoke all on personnel_kinds, personnel_documents from anon, authenticated;
insert into authority_rules (action, role_min, level_min, note, org_id) select x.a, x.r, null, x.n, o.id from organizations o cross join (values
    ('people.file.add', 'Clerk', 'Human Resources: put a document in a personnel file'), ('people.file.take_out', 'Manager', 'Human Resources: take a document out of a personnel file'), ('people.file.kinds', 'Manager', 'Human Resources: the kinds of document and who sees each')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

-- An I-9 or a medical paper, by its name
create function _kept_apart(p text) returns text language sql immutable set search_path = public as $$
  select case when p ~* '(\mi[ -]?9\M|employment eligibility|green card|permanent resident|work permit|\mvisa\M|naturali[sz])' then 'An I-9, and the papers shown for it, are kept apart. They go on I-9 forms, never in a personnel file.'
    when p ~* '(medical|doctor|physician|diagnos|\mhealth\M|disabilit|\mfmla\M|drug test|vaccin|immuni[sz]|pregnan|therap|fitness for duty|sick note)' then 'Medical papers are kept apart from the personnel file. Keep this one in the confidential medical file.' end
$$;
-- May the person signed in see a document of this kind about this person?
create function _personnel_sees(p_person uuid, k personnel_kinds) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(case when current_person_id() is null then false
    when p_person = current_person_id() then k.person_sees
    when k.managers_only then _hr_at_least(3) or reads_all()
    else hr_staff() or reads_all() end, false)
    or (k.boss_sees and p_person <> current_person_id() and hr_reports_to(p_person, current_person_id()))
$$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('personnel-files', 'personnel-files', false, 10485760, array['application/pdf', 'image/png', 'image/jpeg', 'image/heic', 'image/webp', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'])
on conflict (id) do nothing;
-- Reading: a document still in the file, that this person may see, and an opening written down in the last ten minutes. Writing: whoever may file.
create function personnel_file_access(p_name text, p_write boolean) returns boolean language plpgsql stable security definer set search_path = public as $$
declare parts text[] := string_to_array(coalesce(p_name, ''), '/');
begin
  if cardinality(parts) <> 3 or parts[1] <> current_org()::text or parts[2] !~ '^[0-9a-f-]{36}$' or parts[3] !~ '^[0-9a-f]{64}\.(pdf|png|jpg|jpeg|heic|webp|docx)$' or current_person_id() is null then return false; end if;
  if p_write then return parts[2]::uuid <> current_person_id() and check_authority(current_person_id(), 'people.file.add', 'human_resources') is null; end if;
  -- whoever just put a file there may see that it arrived, until it is listed
  if not exists (select 1 from personnel_documents where path = p_name) then return parts[2]::uuid <> current_person_id() and check_authority(current_person_id(), 'people.file.add', 'human_resources') is null; end if;
  return exists (select 1 from personnel_documents d join personnel_kinds k on k.id = d.kind join hr_file_opens o on o.what = 'Personnel file' and o.ref = d.id and o.who = current_person_id() and o.at > now() - interval '10 minutes'
                  where d.path = p_name and d.out_at is null and _personnel_sees(d.person, k));
end $$;
drop policy if exists personnel_files_insert on storage.objects;
drop policy if exists personnel_files_read on storage.objects;
create policy personnel_files_insert on storage.objects for insert to authenticated with check (bucket_id = 'personnel-files' and (select public.personnel_file_access(name, true)));
create policy personnel_files_read on storage.objects for select to authenticated using (bucket_id = 'personnel-files' and (select public.personnel_file_access(name, false)));

create function personnel_file_path(p_person uuid, p_sha256 text, p_ext text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.file.add', 'human_resources', null, array[p_person]); x text := lower(coalesce(p_ext, ''));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from people where id = p_person and level between 1 and 5) then return refuse('people.file.add', 'Choose someone who works here.', p_person::text); end if;
  if lower(coalesce(p_sha256, '')) !~ '^[0-9a-f]{64}$' or x not in ('pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp', 'docx') then return refuse('people.file.add', 'Use a PDF, a photo or a Word file, up to 10 MB.', p_ext); end if;
  return a || jsonb_build_object('bucket', 'personnel-files', 'path', format('%s/%s/%s.%s', current_org(), p_person, lower(p_sha256), x), 'title', 'Document');
end $$;
create function personnel_file_add(p_person uuid, p_kind uuid, p_title text, p_sha256 text, p_path text, p_dated_on date default null, p_not_apart boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.file.add', 'human_resources', null, array[p_person]); k personnel_kinds; why text; there boolean := true; size_ bigint; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into k from personnel_kinds where id = p_kind and active;
  why := case when k.id is null then 'Choose the kind of document.' when k.managers_only and not _hr_at_least(3) then 'Only Human Resources managers file that kind.' when coalesce(trim(p_title), '') = '' then 'Give the document a title.'
    when _kept_apart(p_title) is not null then _kept_apart(p_title) when not coalesce(p_not_apart, false) then 'Say that it is not an I-9 or a medical paper. Those are kept apart.' when p_dated_on > current_date + 366 then 'Check the date on the document.'
    when p_path !~ ('^' || current_org() || '/' || p_person || '/' || lower(coalesce(p_sha256, 'none')) || '\.(pdf|png|jpg|jpeg|heic|webp|docx)$') then 'The file did not finish uploading. Try again.' end;
  if why is not null then return refuse('people.file.add', why, p_person::text); end if;
  -- a file that was listed once and taken out is still there, and nobody can look at it
  if to_regclass('storage.objects') is not null and not exists (select 1 from personnel_documents where path = p_path) then
    execute 'select public._file_there($1, $2)' into there using 'personnel-files', p_path;
    execute 'select (metadata ->> ''size'')::bigint from storage.objects where bucket_id = $1 and name = $2' into size_ using 'personnel-files', p_path;
  end if;
  if not coalesce(there, false) then return refuse('people.file.add', 'The file did not finish uploading. Try again.', p_person::text); end if;
  if exists (select 1 from personnel_documents where person = p_person and path = p_path and out_at is null) then return refuse('people.file.add', 'That same file is in there already.', p_person::text); end if;
  insert into personnel_documents (person, kind, title, dated_on, path, sha256, bytes) values (p_person, k.id, trim(p_title), p_dated_on, p_path, lower(p_sha256), size_) returning id into id_;
  perform _file_opened('Personnel file', id_, p_person, 'Added');
  return a || jsonb_build_object('id', id_);
end $$;
-- The one way to a file: the opening is written down, then the place is given
create function personnel_file_open(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare d personnel_documents; k personnel_kinds;
begin
  select * into d from personnel_documents where id = p_id; select * into k from personnel_kinds where id = d.kind;
  if d.id is null or d.out_at is not null or not _personnel_sees(d.person, k) then return refuse('people.file.open', 'That document is not yours to open, or it was taken out.', p_id::text); end if;
  perform _file_opened('Personnel file', d.id, d.person);
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'bucket', 'personnel-files', 'path', d.path, 'title', d.title, 'sha256', d.sha256));
end $$;
create function personnel_file_take_out(p_id uuid, p_why text) returns jsonb language plpgsql security definer set search_path = public as $$
declare d personnel_documents; a jsonb;
begin
  select * into d from personnel_documents where id = p_id for update;
  a := authorize('people.file.take_out', 'human_resources', null, array_remove(array[d.person], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if d.id is null or d.out_at is not null then return refuse('people.file.take_out', 'It was taken out already.', p_id::text); end if;
  if length(trim(coalesce(p_why, ''))) < 5 then return refuse('people.file.take_out', 'Say why. The reason is kept.', p_id::text); end if;
  update personnel_documents set out_at = now(), out_by = current_person_id(), out_why = left(trim(p_why), 500) where id = d.id;
  perform _file_opened('Personnel file', d.id, d.person, 'Taken out');
  return a;
end $$;
create function personnel_kind_save(p_id uuid, p_name text, p_person_sees boolean, p_boss_sees boolean, p_managers_only boolean, p_keep_years int default null, p_keep_from text default 'left', p_active boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.file.kinds', 'human_resources'); nm text := trim(coalesce(p_name, ''));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(nm) not between 2 and 80 then return refuse('people.file.kinds', 'Give the kind a name of 2 to 80 letters.', nm); end if;
  if _kept_apart(nm) is not null then return refuse('people.file.kinds', _kept_apart(nm), nm); end if;
  if p_keep_years not between 0 and 100 then return refuse('people.file.kinds', 'The years kept run from 0 to 100. Leave it empty until your district sets one.', nm); end if;
  if coalesce(p_keep_from, '') not in ('added', 'left') then return refuse('people.file.kinds', 'Count the years from the day it was added, or from the day they leave.', nm); end if;
  if exists (select 1 from personnel_kinds where lower(trim(name)) = lower(nm) and id is distinct from p_id) then return refuse('people.file.kinds', 'There is a kind by that name.', nm); end if;
  if p_id is null then
    insert into personnel_kinds (name, person_sees, boss_sees, managers_only, keep_years, keep_from) values (nm, coalesce(p_person_sees, true), coalesce(p_boss_sees, false), coalesce(p_managers_only, false), p_keep_years, p_keep_from) returning id into p_id;
  else
    update personnel_kinds set name = nm, person_sees = coalesce(p_person_sees, person_sees), boss_sees = coalesce(p_boss_sees, boss_sees), managers_only = coalesce(p_managers_only, managers_only), keep_years = p_keep_years, keep_from = p_keep_from, active = coalesce(p_active, true), set_by = current_person_id(), set_at = now() where id = p_id;
    if not found then return refuse('people.file.kinds', 'That kind is no longer here.', nm); end if;
  end if;
  return a || jsonb_build_object('id', p_id);
end $$;
create function personnel_kinds_start() returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.file.kinds', 'human_resources'); n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  insert into personnel_kinds (name, person_sees, boss_sees, managers_only) values ('Application and résumé', true, false, false), ('Transcript', true, false, false), ('License or certificate copy', true, false, false), ('Signed form or notice', true, false, false), ('Letter or award', true, true, false), ('Reference', false, false, true)
    on conflict do nothing;
  get diagnostics n = row_count;
  return a || jsonb_build_object('say', _n_words(n, 'kind', 'kinds') || ' added. Change who sees each one, and set how long each is kept.');
end $$;

create function _personnel_keep(d personnel_documents, k personnel_kinds) returns date language sql stable security definer set search_path = public as $$
  select case when k.keep_years is null then null when k.keep_from = 'added' then ((d.added_at at time zone _tz())::date + make_interval(years => k.keep_years))::date
    else (select (h.last_day + make_interval(years => k.keep_years))::date from hr_employees h where h.person = d.person and h.status = 'Terminated') end
$$;
create function _personnel_who(k personnel_kinds) returns text language sql immutable set search_path = public as $$
  select concat_ws(', ', case when k.person_sees then 'the person' end, case when k.boss_sees then 'their supervisors' end, case when k.managers_only then 'Human Resources managers' else 'Human Resources' end)
$$;
create function _personnel_open(p_id uuid) returns jsonb language sql immutable set search_path = public as $$ select _gc_a('open', 'Open it', 'personnel_file_open', jsonb_build_object('p_id', p_id), '[]', '{"kind":"paper","done":"Opened."}') $$;
create function _personnel_rows(p_person uuid, p_hr boolean, p_mine boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_agg(_gc_row(jsonb_build_object('id', d.id, 'title', d.title, 'detail', concat_ws(' · ', k.name, 'Dated ' || _gc_day(d.dated_on), case when p_hr then 'Added by ' || _hire_strip(ab.full_name) end), 'value', 'Added ' || _gc_day((d.added_at at time zone _tz())::date),
      'facts', case when p_hr then jsonb_build_array(jsonb_build_array('Who may see it', _personnel_who(k)), jsonb_build_array('Keep until', _gc_day(_personnel_keep(d, k))),
        jsonb_build_array('Last opened', (select string_agg(z.w, '; ') from (select _hire_strip(w.full_name) || ', ' || to_char(o.at at time zone _tz(), 'FMMon FMDD, YYYY, FMHH12:MI am') w from hr_file_opens o join people w on w.id = o.who where o.what = 'Personnel file' and o.ref = d.id and o.did = 'Opened' order by o.at desc limit 5) z))) end,
      'actions', jsonb_build_array(_personnel_open(d.id)) || case when p_hr and not p_mine and _hr_at_least(3) then jsonb_build_array(_gc_a('out', 'Take it out', 'personnel_file_take_out', jsonb_build_object('p_id', d.id), jsonb_build_array(_gc_f('p_why', 'Why', 'text', true)), '{"style":"destructive","intro":"Nobody opens it from then on. The reason is kept, and the file is not destroyed.","done":"Taken out."}')) else '[]'::jsonb end)) order by k.name, d.added_at desc)
    from personnel_documents d join personnel_kinds k on k.id = d.kind left join people ab on ab.id = d.added_by where d.person = p_person and d.out_at is null and _personnel_sees(d.person, k)
$$;

-- ---------------------------------------------------------------- the person's own, and a supervisor's team, on My papers
create or replace function _my_papers_more() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); out_ jsonb := '[]'; r jsonb; t jsonb;
begin
  if exists (select 1 from onboarding_items where person = me and paper = 'i9_2' and done_at is null) and _i9_stop() is null then out_ := jsonb_build_array(_i9_lists_to_read()); end if;
  r := _personnel_rows(me, false, true);
  if r is not null or exists (select 1 from personnel_kinds where active) then
    out_ := out_ || jsonb_build_array(_gc_sec('My personnel file', r, 'Nothing you can see here yet.', '{"footer":"Something missing or wrong? Tell Human Resources. Your I-9 and any medical papers are not kept here."}')); end if;
  if exists (select 1 from personnel_kinds where boss_sees) and coalesce(cardinality(_hr8_reports()), 0) > 0 then
    select jsonb_agg(_gc_row(jsonb_build_object('id', d.id, 'title', _hire_strip(p.full_name) || ': ' || d.title, 'detail', concat_ws(' · ', k.name, 'Dated ' || _gc_day(d.dated_on)), 'actions', jsonb_build_array(_personnel_open(d.id)))) order by p.full_name, d.added_at desc) into t
      from (select * from personnel_documents where person = any (_hr8_reports()) and out_at is null order by added_at desc limit 100) d join personnel_kinds k on k.id = d.kind and k.boss_sees join people p on p.id = d.person where _personnel_sees(d.person, k);
    if t is not null then out_ := out_ || jsonb_build_array(_gc_sec('My team''s files', t, null, '{"footer":"Only the kinds your district shows to supervisors."}')); end if;
  end if;
  return out_;
end $$;

-- ---------------------------------------------------------------- Personnel files: Human Resources
create function people_personnel_files_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare ref text := p_args ->> 'ref'; q text := nullif(lower(trim(coalesce(p_args ->> 'q', ''))), ''); adds boolean := check_authority(current_person_id(), 'people.file.add', 'human_resources') is null; sets boolean := check_authority(current_person_id(), 'people.file.kinds', 'human_resources') is null;
  p people; h hr_employees; kinds jsonb; rows_ jsonb; list_ jsonb; signed_ jsonb; c record; fields jsonb;
begin
  if not _hr_sees() then return null; end if;
  if ref is not null then
    if ref !~ '^[0-9a-f-]{36}$' then return null; end if;
    select * into p from people where id = ref::uuid and level between 1 and 5; if p.id is null then return null; end if;
    if p.id = current_person_id() then return jsonb_build_object('title', _hire_strip(p.full_name), 'private', true, 'back', '{"screen":"Personnel files","label":"All personnel files"}'::jsonb, 'empty', 'Your own file is on My papers. Someone else in Human Resources looks after it.', 'sections', '[]'::jsonb); end if;
    select * into h from hr_employees where person = p.id;
    select jsonb_agg(jsonb_build_object('value', k.id, 'label', k.name) order by k.name) into kinds from personnel_kinds k where k.active and (not k.managers_only or _hr_at_least(3));
    select jsonb_agg(_gc_row(jsonb_build_object('id', i.id, 'title', i.label, 'value', 'Signed ' || _gc_day((i.done_at at time zone _tz())::date), 'detail', 'The signed copy is with Signatures')) order by i.done_at desc) into signed_ from onboarding_items i where i.person = p.id and i.paper = 'notice' and i.done_at is not null;
    return _gc_strip(jsonb_build_object('title', _hire_strip(p.full_name), 'intro', concat_ws(' · ', p.title, 'Hired ' || _gc_day(h.hire_date), case when h.status = 'Terminated' then 'Left ' || _gc_day(h.last_day) end), 'private', true, 'back', '{"screen":"Personnel files","label":"All personnel files"}'::jsonb,
      'actions', case when adds and kinds is not null then jsonb_build_array(_gc_a('add', 'Add a document', 'personnel_file_add', jsonb_build_object('p_person', p.id), jsonb_build_array(_gc_f('p_kind', 'Kind', 'choice', true, null, jsonb_build_object('options', kinds)), _gc_f('p_title', 'Title', 'text', true), _gc_f('p_dated_on', 'Date on the document', 'date'),
          _gc_f('p_not_apart', 'This is not an I-9 or a medical paper', 'yesno', true, null, '{"as":"bool","help":"Those are kept apart, by federal rule."}')), jsonb_build_object('kind', 'upload', 'accept', '.pdf,.jpg,.jpeg,.png,.heic,.webp,.docx', 'file_label', 'The document', 'place', jsonb_build_object('kind', 'personnel', 'ref', p.id), 'submit', 'Add it', 'done', 'Added.', 'style', 'primary', 'intro', 'A PDF, a photo or a Word file, up to 10 MB.'))) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('Documents', _personnel_rows(p.id, true, false), case when kinds is null then 'Set up the kinds of document first.' else 'Nothing in this file yet.' end, '{"footer":"Contracts, certificates, service records, pay and discipline keep their own places in Human Resources. The I-9 and medical papers are kept apart."}'))
        || case when signed_ is not null then jsonb_build_array(_gc_sec('Signed when they were hired', signed_)) else '[]'::jsonb end));
  end if;
  select count(*) docs, count(distinct d.person) people_, coalesce(sum(d.bytes), 0) bytes into c from personnel_documents d where d.out_at is null;
  select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', _hire_strip(x.full_name), 'detail', x.title, 'value', _n_words(x.n, 'document', 'documents'), 'open', jsonb_build_object('screen', 'Personnel files', 'ref', x.id))) order by x.o) into list_
    from (select pp.id, pp.full_name, pp.title, count(k.id) n, row_number() over (order by case when q is null then max(d.added_at) end desc nulls last, pp.full_name) o from people pp left join personnel_documents d on d.person = pp.id and d.out_at is null left join personnel_kinds k on k.id = d.kind and _personnel_sees(d.person, k)
           where pp.level between 1 and 5 and case when q is null then d.id is not null else lower(pp.full_name) like '%' || replace(replace(q, '%', ''), '_', '') || '%' end group by pp.id order by o limit 60) x;
  fields := jsonb_build_array(_gc_f('p_name', 'Name', 'text', true), _gc_f('p_person_sees', 'May the person see it?', 'yesno', true, 'Yes', '{"as":"bool"}'), _gc_f('p_boss_sees', 'May their supervisors see it?', 'yesno', true, 'No', '{"as":"bool"}'), _gc_f('p_managers_only', 'In Human Resources, managers only?', 'yesno', true, 'No', '{"as":"bool"}'),
    _gc_f('p_keep_years', 'Years to keep it', 'number', false, null, '{"as":"int","help":"Your district''s own number. Leave it empty until you have set one."}'), _gc_f('p_keep_from', 'Counted from', 'choice', true, 'left', '{"options":[{"value":"left","label":"The day they leave"},{"value":"added","label":"The day it was added"}]}'));
  select jsonb_agg(_gc_row(jsonb_build_object('id', k.id, 'title', k.name, 'detail', 'Seen by ' || _personnel_who(k), 'value', case when k.keep_years is null then 'No time set' else format('Kept %s from %s', _n_words(k.keep_years, 'year', 'years'), case k.keep_from when 'left' then 'the day they leave' else 'the day it was added' end) end, 'status', case when not k.active then 'Not used now' end,
      'actions', case when sets then jsonb_build_array(_gc_a('edit', 'Change it', 'personnel_kind_save', jsonb_build_object('p_id', k.id), (select jsonb_agg(f || jsonb_strip_nulls(jsonb_build_object('value', case f ->> 'name' when 'p_name' then k.name when 'p_person_sees' then case when k.person_sees then 'Yes' else 'No' end when 'p_boss_sees' then case when k.boss_sees then 'Yes' else 'No' end
          when 'p_managers_only' then case when k.managers_only then 'Yes' else 'No' end when 'p_keep_years' then k.keep_years::text else k.keep_from end)) order by o) from jsonb_array_elements(fields) with ordinality z(f, o)) || jsonb_build_array(_gc_f('p_active', 'Use it now?', 'yesno', true, case when k.active then 'Yes' else 'No' end, '{"as":"bool"}')), '{"done":"Saved."}')) end)) order by k.active desc, k.name) into rows_ from personnel_kinds k;
  return _gc_strip(jsonb_build_object('intro', 'Documents by person: a transcript, a signed form, a letter. Every time someone opens one, it is written down.', 'private', true, 'search', jsonb_build_object('prompt', 'Find a person', 'q', p_args ->> 'q'),
    'tiles', jsonb_build_array(_gc_tile('Documents', _sc_int(c.docs)), _gc_tile('People with a file', _sc_int(c.people_)), _gc_tile('Space used', case when c.bytes < 1048576 then 'Under 1 MB' else _sc_int(c.bytes / 1048576.0) || ' MB' end)),
    'sections', jsonb_build_array(_gc_sec(case when q is null then 'Files added to lately' else 'People who match' end, list_, case when q is null then 'No documents yet. Find a person to add one.' else 'Nobody by that name works here.' end),
      _gc_sec('Kinds of document', rows_, 'None yet.', jsonb_strip_nulls(jsonb_build_object('footer', 'How long each kind is kept is your district''s to set, with its records officer. Nothing is destroyed here.',
        'actions', case when sets then jsonb_build_array(_gc_a('kind', 'Add a kind', 'personnel_kind_save', '{"p_id":null}', fields, '{"done":"Added."}')) || case when rows_ is null then jsonb_build_array(_gc_a('start', 'Start with the usual kinds', 'personnel_kinds_start', '{}', '[]', '{"done":"{say}"}')) else '[]'::jsonb end end))))));
end $$;
select _register_provider('screen', 'people.personnel_files', 'people', 'people_personnel_files_screen(jsonb)', 'hr/Personnel files');
insert into app_menu_screens (stack, screen, needs) values
  ('hr', 'Personnel files', array[]::text[]);
select _register_app_screen('hr', 'Personnel files', 'Human Resources', 'Personnel files', 'folder.badge.person.crop', '_app_menu_may(text,text)', 40);

revoke all on function _kept_apart(text), _personnel_sees(uuid, personnel_kinds), personnel_file_access(text, boolean), personnel_file_path(uuid, text, text), personnel_file_add(uuid, uuid, text, text, text, date, boolean), personnel_file_open(uuid), personnel_file_take_out(uuid, text),
  personnel_kind_save(uuid, text, boolean, boolean, boolean, int, text, boolean), personnel_kinds_start(), _personnel_keep(personnel_documents, personnel_kinds), _personnel_who(personnel_kinds), _personnel_open(uuid), _personnel_rows(uuid, boolean, boolean), people_personnel_files_screen(jsonb) from public, anon, authenticated;
grant execute on function personnel_file_access(text, boolean), personnel_file_path(uuid, text, text), personnel_file_add(uuid, uuid, text, text, text, date, boolean), personnel_file_open(uuid), personnel_file_take_out(uuid, text), personnel_kind_save(uuid, text, boolean, boolean, boolean, int, text, boolean), personnel_kinds_start() to authenticated;
-- The made-up papers this demo shows (app/samples, built by scripts/build-new-hire-samples.py)
insert into made_up_files (sha256, file) values
  ('883469722c83e6a4d29e63d904ee0cc92c95d228d2a6fd8e381daa745620f8ba', 'device-agreement.pdf'),
  ('9f844ca18539a81a28d93e707a81a2ba42ae3d1bdb19e061f22d4705069e0246', 'sample-transcript.pdf');

select _hand_functions_to_app();
