-- 0460: The job site, in Project Management (the gap plan of 2026-12-22, merge 3b).
--
-- What Kahua keeps for the field and K12 Stack did not: a daily report for each firm on each day, locked once it is signed;
-- what someone saw on a walk (an observation, an issue or a punch item), fixed by one side and closed by the other; site
-- meetings with action items; and materials with the day they have to be ordered. Photos and files are kept as documents
-- (0002, 0125). Every step checks the person again; the person who marked an item fixed is never the one who closes it.

create sequence fdr_seq start 100;
create sequence fit_seq start 100;
create sequence smt_seq start 100;

create table field_reports (
  id text primary key default 'DR-' || nextval('fdr_seq'), project text not null references capital_projects(id) deferrable, cc text references construction_contracts(id) deferrable,
  day date not null, status text not null default 'Draft' check (status in ('Draft', 'Signed')),
  weather text, high int check (high between -40 and 140), low int check (low between -60 and 130), work text, delays text, delay_hours numeric check (delay_hours between 0 and 24), safety text, visitors text,
  crews jsonb not null default '[]', equipment jsonb not null default '[]', deliveries jsonb not null default '[]', later_notes jsonb not null default '[]',
  written_by uuid references people(id) deferrable, written_by_contact uuid, signed_by uuid references people(id) deferrable, signed_by_contact uuid, signed_name text, signed_at timestamptz, client_ref uuid, created_at timestamptz not null default now()
);
select _org_table('field_reports');
create unique index field_reports_one_a_day on field_reports (org_id, project, coalesce(cc, ''), day);
create unique index field_reports_client on field_reports (org_id, client_ref) where client_ref is not null;

create table field_items (
  id text primary key default 'FI-' || nextval('fit_seq'), project text not null references capital_projects(id) deferrable, cc text references construction_contracts(id) deferrable,
  kind text not null check (kind in ('Observation', 'Issue', 'Punch item')), title text not null, detail text, place text, safety boolean not null default false,
  status text not null default 'Open' check (status in ('Open', 'Fixed', 'Closed', 'Taken back')), due_on date, sent_back int not null default 0, note text,
  raised_by uuid references people(id) deferrable, raised_by_contact uuid, fixed_by uuid references people(id) deferrable, fixed_by_contact uuid, fixed_at timestamptz, closed_by uuid references people(id) deferrable, closed_at timestamptz,
  client_ref uuid, created_at timestamptz not null default now()
);
select _org_table('field_items');
create index on field_items (project, status);
create unique index field_items_client on field_items (org_id, client_ref) where client_ref is not null;

create table project_files (
  id uuid primary key default gen_random_uuid(), project text not null references capital_projects(id) deferrable, cc text references construction_contracts(id) deferrable,
  about text not null check (about in ('report', 'item', 'question', 'submittal', 'meeting', 'material', 'pay_app', 'closeout', 'bid')), ref text not null, document uuid not null references documents(id), caption text,
  added_by uuid references people(id) deferrable, added_by_contact uuid, added_at timestamptz not null default now()
);
select _org_table('project_files');
create index on project_files (about, ref);
create unique index project_files_once on project_files (org_id, about, ref, document);

create table site_meetings (
  id text primary key default 'MT-' || nextval('smt_seq'), project text not null references capital_projects(id) deferrable, title text not null, held_on date not null, starts text, place text, people text, notes text, shared boolean not null default false,
  created_by uuid references people(id) deferrable, created_at timestamptz not null default now()
);
select _org_table('site_meetings');
create table site_actions (
  id uuid primary key default gen_random_uuid(), project text not null references capital_projects(id) deferrable, meeting text not null references site_meetings(id) on delete cascade, what text not null, owner uuid references people(id) deferrable, owner_name text, due_on date,
  done_at timestamptz, done_by uuid references people(id) deferrable, created_by uuid references people(id) deferrable, created_at timestamptz not null default now(), check (owner is not null or owner_name is not null)
);
select _org_table('site_actions');
create table site_materials (
  id uuid primary key default gen_random_uuid(), project text not null references capital_projects(id) deferrable, cc text references construction_contracts(id) deferrable, submittal text references submittals(id) deferrable, item text not null,
  lead_weeks numeric check (lead_weeks between 0 and 260), needed_on date, ordered_on date, expected_on date, delivered_on date, note text, created_by uuid references people(id) deferrable, created_at timestamptz not null default now()
);
select _org_table('site_materials');
select _legal_hold_guard_on(t) from unnest(array['field_reports', 'field_items', 'project_files', 'site_meetings', 'site_actions', 'site_materials']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['field_reports', 'field_items', 'project_files', 'site_meetings', 'site_actions', 'site_materials'] loop
    execute format('create policy site_read on %I for select to authenticated using ((select current_level()) between 1 and 5 and (select app_staff(''projects'', ''business_office'')))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'field_item_days', '7', 'How many days a new observation, issue or punch item gets when no day is chosen.', 'Capital Projects', 'Days to fix something found on a job site', 'number', 'department:capital' from organizations o on conflict do nothing;

-- ---------------------------------------------------------------- shared pieces
-- "Concrete, 12, 96" on a line: what it is, how many, and hours when there are any
-- The first number in what someone typed: "approx. 12" is 12, "95F" is 95, and words with no number are none
create function _site_num(p text) returns numeric language sql immutable set search_path = public as $$ select left(substring(replace(coalesce(p, ''), ',', '') from '-?\d+(?:\.\d+)?'), 12)::numeric $$;
create function _site_lines(p_text text) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('name', left(trim(split_part(l, ',', 1)), 120), 'count', abs(_site_num(split_part(l, ',', 2))), 'hours', abs(_site_num(split_part(l, ',', 3))))) order by n), '[]')
    from regexp_split_to_table(coalesce(p_text, ''), '\n') with ordinality x(l, n) where trim(split_part(l, ',', 1)) <> '' $$;
create function _site_text(p jsonb) returns text language sql immutable set search_path = public as $$
  select string_agg(concat_ws(', ', x ->> 'name', x ->> 'count', x ->> 'hours'), E'\n' order by n) from jsonb_array_elements(coalesce(p, '[]')) with ordinality y(x, n) $$;
create function _site_sum(p jsonb, k text) returns numeric language sql immutable set search_path = public as $$ select coalesce(sum((x ->> k)::numeric), 0) from jsonb_array_elements(coalesce(p, '[]')) x $$;
create function _site_reads() returns boolean language sql stable security definer set search_path = public as $$
  select reads_all() or (coalesce(current_level(), -1) between 1 and 5 and app_staff('projects', 'business_office')) $$;
-- The project a screen shows: the one asked for, or the first under construction
create function _site_project(p_ref text) returns text language sql stable security definer set search_path = public as $$
  select id from capital_projects where org_id = current_org() and (p_ref is null or id = p_ref)
   order by array_position(array['Construction', 'Closeout', 'Procurement', 'Design', 'Planning', 'Complete'], phase), substantial_completion, id limit 1 $$;
create function _site_projects() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', name) order by phase = 'Complete', name), '[]') from capital_projects where org_id = current_org() $$;
create function _site_firm(p_cc text) returns text language sql stable security definer set search_path = public as $$
  select coalesce((select r.name from construction_contracts c join records r on r.id = c.vendor where c.id = p_cc and c.org_id = current_org()), 'The district') $$;
create function _site_firms(p_project text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', c.id, 'label', r.name) order by r.name), '[]') from construction_contracts c join records r on r.id = c.vendor where c.org_id = current_org() and c.project = p_project $$;
create function _site_name(p_person uuid, p_contact uuid) returns text language plpgsql stable security definer set search_path = public as $$
declare n text;
begin
  if p_person is not null then return (select full_name from people where id = p_person); end if;
  if p_contact is not null and to_regclass('contractor_people') is not null then execute 'select name from contractor_people where id = $1' into n using p_contact; end if;
  return n;
end $$;
-- The files on one thing, for its row: title and where the file is
create function _site_files(p_about text, p_ref text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_agg(jsonb_build_object('title', coalesce(f.caption, d.title), 'path', d.storage_path) order by f.added_at) from project_files f join documents d on d.id = f.document where f.org_id = current_org() and f.about = p_about and f.ref = p_ref and d.storage_path is not null $$;
create function _site_said(p jsonb, p_why text) returns jsonb language sql immutable set search_path = public as $$ select jsonb_build_object('allowed', false, 'reason', p_why) $$;

-- ---------------------------------------------------------------- the steps, once for staff and once for a contractor (0462): the core never decides who may
create function _save_field_report(p_project text, p_cc text, p_day date, p jsonb, p_person uuid, p_contact uuid, p_client uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r field_reports; v_id text;
begin
  if p_client is not null then select * into r from field_reports where org_id = current_org() and client_ref = p_client; if r.id is not null then return jsonb_build_object('allowed', true, 'id', r.id); end if; end if;   -- sent twice: what is there may have been changed since
  if p_day is null or p_day > _gov_today() or p_day < _gov_today() - 60 then return jsonb_build_object('allowed', false, 'reason', 'A daily report is for today or one of the last 60 days.'); end if;
  if nullif(trim(coalesce(p ->> 'work', '')), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say what work was done, or that there was none.'); end if;
  if p_cc is not null and not exists (select 1 from construction_contracts where org_id = current_org() and id = p_cc and project = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That firm has no contract on this project.'); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district.'); end if;
  select * into r from field_reports where org_id = current_org() and project = p_project and cc is not distinct from p_cc and day = p_day;
  if r.status = 'Signed' then return jsonb_build_object('allowed', false, 'reason', format('The report for %s is signed. Add a note to it instead.', _gc_day(p_day))); end if;
  -- A new report never lands on one that is already started, and staff do not write in a firm's own report
  if r.id is not null and (p_client is not null or p ->> 'is_new' = 'true') then return jsonb_build_object('allowed', false, 'reason', format('There is already a report for %s. Open it to change it.', _gc_day(p_day))); end if;
  if r.id is not null and p_person is not null and r.written_by is null then return jsonb_build_object('allowed', false, 'reason', 'The firm is writing that report. Add a site item for what you saw.'); end if;
  if r.id is null then
    insert into field_reports (project, cc, day, written_by, written_by_contact, client_ref) values (p_project, p_cc, p_day, p_person, p_contact, p_client) returning id into v_id;
  else v_id := r.id; end if;
  update field_reports set weather = nullif(trim(p ->> 'weather'), ''), high = _site_num(p ->> 'high')::int, low = _site_num(p ->> 'low')::int, work = trim(p ->> 'work'), delays = nullif(trim(p ->> 'delays'), ''), delay_hours = abs(_site_num(p ->> 'delay_hours')),
    safety = nullif(trim(p ->> 'safety'), ''), visitors = nullif(trim(p ->> 'visitors'), ''), crews = _site_lines(p ->> 'crews'), equipment = _site_lines(p ->> 'equipment'), deliveries = _site_lines(p ->> 'deliveries') where id = v_id;
  return jsonb_build_object('allowed', true, 'id', v_id);
end $$;
create function _sign_field_report(p_id text, p_person uuid, p_contact uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r field_reports;
begin
  select * into r from field_reports where org_id = current_org() and id = p_id for update;
  if r.id is null then return jsonb_build_object('allowed', false, 'reason', 'That report is no longer there.'); end if;
  if r.status = 'Signed' then return jsonb_build_object('allowed', false, 'reason', 'That report is already signed.'); end if;
  update field_reports set status = 'Signed', signed_by = p_person, signed_by_contact = p_contact, signed_name = _site_name(p_person, p_contact), signed_at = now() where id = p_id;
  perform _publish('capital.field_report.signed', jsonb_build_object('report', p_id, 'project', r.project, 'cc', r.cc, 'day', r.day, 'delay_hours', r.delay_hours), null);
  perform write_audit('capital.field_report.sign', 'Allowed', format('%s %s %s', p_id, r.project, r.day));
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;
create function _save_field_item(p_project text, p_cc text, p_kind text, p_title text, p_detail text, p_place text, p_due date, p_safety boolean, p_person uuid, p_contact uuid, p_client uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare v_id text;
begin
  if p_client is not null then select id into v_id from field_items where org_id = current_org() and client_ref = p_client; if v_id is not null then return jsonb_build_object('allowed', true, 'id', v_id); end if; end if;
  if p_kind is null or p_kind not in ('Observation', 'Issue', 'Punch item') then return jsonb_build_object('allowed', false, 'reason', 'Choose what it is: an observation, an issue or a punch item.'); end if;
  if length(trim(coalesce(p_title, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say what it is in a few words.'); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district.'); end if;
  if p_cc is not null and not exists (select 1 from construction_contracts where org_id = current_org() and id = p_cc and project = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That firm has no contract on this project.'); end if;
  insert into field_items (project, cc, kind, title, detail, place, safety, due_on, raised_by, raised_by_contact, client_ref)
    values (p_project, p_cc, p_kind, trim(p_title), nullif(trim(p_detail), ''), nullif(trim(p_place), ''), coalesce(p_safety, false), coalesce(p_due, _gov_today() + case when p_safety then 0 else coalesce(setting_num('field_item_days'), 7)::int end), p_person, p_contact, p_client) returning id into v_id;
  perform _publish('capital.field_item.raised', jsonb_build_object('item', v_id, 'project', p_project, 'cc', p_cc, 'kind', p_kind, 'safety', coalesce(p_safety, false)), null);
  return jsonb_build_object('allowed', true, 'id', v_id);
end $$;
create function _fix_field_item(p_id text, p_note text, p_person uuid, p_contact uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  update field_items set status = 'Fixed', fixed_by = p_person, fixed_by_contact = p_contact, fixed_at = now(), note = coalesce(nullif(trim(p_note), ''), note) where org_id = current_org() and id = p_id and status = 'Open';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That item is not open.'); end if;
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;
create function _add_project_file(p_about text, p_ref text, p_document uuid, p_caption text, p_person uuid, p_contact uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare v_project text; v_cc text; locked boolean := false;
begin
  if not exists (select 1 from documents where id = p_document and org_id = current_org()) then return jsonb_build_object('allowed', false, 'reason', 'The file did not arrive. Try again.'); end if;
  case p_about when 'report' then select project, cc, status = 'Signed' into v_project, v_cc, locked from field_reports where org_id = current_org() and id = p_ref;
               when 'item' then select project, cc into v_project, v_cc from field_items where org_id = current_org() and id = p_ref;
               when 'question' then select project, cc into v_project, v_cc from rfis where org_id = current_org() and id = p_ref;
               when 'submittal' then select project, cc into v_project, v_cc from submittals where org_id = current_org() and id = p_ref;
               when 'meeting' then select project, null into v_project, v_cc from site_meetings where org_id = current_org() and id = p_ref;
               when 'material' then select project, cc into v_project, v_cc from site_materials where org_id = current_org() and id::text = p_ref;
               when 'pay_app' then select c.project, c.id into v_project, v_cc from pay_apps a join construction_contracts c on c.id = a.cc where a.org_id = current_org() and a.id = p_ref;
               else null; end case;
  if v_project is null then return jsonb_build_object('allowed', false, 'reason', 'That record is no longer there.'); end if;
  if locked then return jsonb_build_object('allowed', false, 'reason', 'That report is signed, so nothing more goes on it. Add the photo to a site item, or add a note.'); end if;
  insert into project_files (project, cc, about, ref, document, caption, added_by, added_by_contact) values (v_project, v_cc, p_about, p_ref, p_document, nullif(trim(p_caption), ''), p_person, p_contact) on conflict do nothing;
  return jsonb_build_object('allowed', true, 'id', p_ref);
end $$;

-- ---------------------------------------------------------------- what Construction staff press
create function save_field_report(p_project text, p_day date, p_fields jsonb, p_cc text default null, p_client uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.field_report.save', 'Only Construction staff write daily reports here.', p_project); end if;
  return _save_field_report(p_project, p_cc, p_day, coalesce(p_fields, '{}'), current_person_id(), null, p_client);
end $$;
create function sign_field_report(p_id text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.field_report.sign', 'Only Construction staff sign daily reports here.', p_id); end if;
  if exists (select 1 from field_reports where org_id = current_org() and id = p_id and cc is not null and written_by is null) then return refuse('capital.field_report.sign', 'The firm that wrote this report signs it.', p_id); end if;
  return _sign_field_report(p_id, current_person_id(), null);
end $$;
-- A signed report never changes. What someone learns later goes under it, with a name and a time.
create function add_field_report_note(p_id text, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.field_report.note', 'Only Construction staff add notes to a daily report.', p_id); end if;
  if length(trim(coalesce(p_note, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Write the note.'); end if;
  update field_reports set later_notes = later_notes || jsonb_build_object('note', trim(p_note), 'by', _site_name(current_person_id(), null), 'at', now()) where org_id = current_org() and id = p_id and status = 'Signed';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That report is not signed yet. Change the report itself.'); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function save_field_item(p_project text, p_kind text, p_title text, p_detail text default null, p_place text default null, p_cc text default null, p_due_on date default null, p_safety boolean default false, p_client uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.field_item.save', 'Only Construction staff add site items here.', p_title); end if;
  return _save_field_item(p_project, p_cc, p_kind, p_title, p_detail, p_place, p_due_on, p_safety, current_person_id(), null, p_client);
end $$;
create function fix_field_item(p_id text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.field_item.fix', 'Only Construction staff mark site items fixed here.', p_id); end if;
  return _fix_field_item(p_id, p_note, current_person_id(), null);
end $$;
create function close_field_item(p_id text, p_ok boolean, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare i field_items; me uuid := current_person_id();
begin
  if not capital_staff() then return refuse('capital.field_item.close', 'Only Construction staff check site items.', p_id); end if;
  select * into i from field_items where org_id = current_org() and id = p_id;
  if i.id is null or i.status <> 'Fixed' then return jsonb_build_object('allowed', false, 'reason', 'That item is not waiting for a check.'); end if;
  if i.fixed_by = me then return refuse('capital.field_item.close', 'You marked this one fixed, so someone else checks it.', p_id); end if;
  if p_ok then update field_items set status = 'Closed', closed_by = me, closed_at = now(), note = coalesce(nullif(trim(p_note), ''), note) where id = p_id;
  else
    if length(trim(coalesce(p_note, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say what is still wrong.'); end if;
    update field_items set status = 'Open', sent_back = sent_back + 1, note = trim(p_note), fixed_by = null, fixed_by_contact = null, fixed_at = null where id = p_id;
  end if;
  perform write_audit('capital.field_item.close', 'Allowed', format('%s %s', p_id, case when p_ok then 'closed' else 'sent back' end));
  return jsonb_build_object('allowed', true);
end $$;
create function withdraw_field_item(p_id text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.field_item.withdraw', 'Only Construction staff take back site items.', p_id); end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say why.'); end if;
  update field_items set status = 'Taken back', note = trim(p_reason), closed_by = current_person_id(), closed_at = now() where org_id = current_org() and id = p_id and status in ('Open', 'Fixed');
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That item is already closed.'); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function add_project_file(p_about text, p_ref text, p_document uuid, p_caption text default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.file.add', 'Only Construction staff add project files here.', p_ref); end if;
  return _add_project_file(p_about, p_ref, p_document, p_caption, current_person_id(), null);
end $$;
create function save_site_meeting(p_project text, p_title text, p_held_on date, p_starts text default null, p_place text default null, p_people text default null, p_notes text default null, p_id text default null, p_shared boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare v_id text := p_id;
begin
  if not capital_staff() then return refuse('capital.meeting.save', 'Only Construction staff keep site meetings.', p_title); end if;
  if length(trim(coalesce(p_title, ''))) < 3 or p_held_on is null then return jsonb_build_object('allowed', false, 'reason', 'Name the meeting and give its day.'); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district.'); end if;
  if v_id is null then insert into site_meetings (project, title, held_on, starts, place, people, notes, shared, created_by) values (p_project, trim(p_title), p_held_on, p_starts, p_place, p_people, p_notes, coalesce(p_shared, false), current_person_id()) returning id into v_id;
  else update site_meetings set title = trim(p_title), held_on = p_held_on, starts = p_starts, place = p_place, people = p_people, notes = p_notes, shared = coalesce(p_shared, false) where org_id = current_org() and id = v_id; end if;
  return jsonb_build_object('allowed', true, 'id', v_id);
end $$;
create function save_site_action(p_meeting text, p_what text, p_owner uuid default null, p_owner_name text default null, p_due_on date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare m site_meetings;
begin
  if not capital_staff() then return refuse('capital.meeting.action', 'Only Construction staff add action items.', p_what); end if;
  select * into m from site_meetings where org_id = current_org() and id = p_meeting;
  if m.id is null then return jsonb_build_object('allowed', false, 'reason', 'That meeting is no longer there.'); end if;
  if length(trim(coalesce(p_what, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Say what has to be done.'); end if;
  if p_owner is null and nullif(trim(coalesce(p_owner_name, '')), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say who does it: someone at the district, or a name.'); end if;
  if p_owner is not null and not exists (select 1 from people where id = p_owner and org_id = current_org() and active) then return jsonb_build_object('allowed', false, 'reason', 'That person is not here any more.'); end if;
  insert into site_actions (project, meeting, what, owner, owner_name, due_on, created_by) values (m.project, m.id, trim(p_what), p_owner, nullif(trim(p_owner_name), ''), p_due_on, current_person_id());
  return jsonb_build_object('allowed', true);
end $$;
create function finish_site_action(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not (capital_staff() or exists (select 1 from site_actions where org_id = current_org() and id = p_id and owner = current_person_id())) then return refuse('capital.meeting.action', 'Construction staff or the person it belongs to finish an action item.', p_id::text); end if;
  update site_actions set done_at = now(), done_by = current_person_id() where org_id = current_org() and id = p_id and done_at is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That one is already done.'); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function save_site_material(p_project text, p_item text, p_needed_on date default null, p_lead_weeks numeric default null, p_ordered_on date default null, p_expected_on date default null, p_delivered_on date default null, p_note text default null, p_submittal text default null, p_cc text default null, p_id uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.material.save', 'Only Construction staff track materials here.', p_item); end if;
  if length(trim(coalesce(p_item, ''))) < 2 then return jsonb_build_object('allowed', false, 'reason', 'Name the material.'); end if;
  if p_submittal is not null and not exists (select 1 from submittals where org_id = current_org() and id = p_submittal and project = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That submittal is on another project.'); end if;
  if p_delivered_on > _gov_today() then return jsonb_build_object('allowed', false, 'reason', 'The delivered day cannot be in the future. Use the expected day.'); end if;
  if p_id is null then insert into site_materials (project, cc, submittal, item, lead_weeks, needed_on, ordered_on, expected_on, delivered_on, note, created_by) select p.id, p_cc, p_submittal, trim(p_item), p_lead_weeks, p_needed_on, p_ordered_on, p_expected_on, p_delivered_on, nullif(trim(p_note), ''), current_person_id() from capital_projects p where p.org_id = current_org() and p.id = p_project;
  else update site_materials set item = trim(p_item), submittal = p_submittal, cc = p_cc, lead_weeks = p_lead_weeks, needed_on = p_needed_on, ordered_on = p_ordered_on, expected_on = p_expected_on, delivered_on = p_delivered_on, note = nullif(trim(p_note), '') where org_id = current_org() and id = p_id; end if;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That record is no longer there.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- Where a material stands, in words and a color
create function _material_state(m site_materials) returns table (words text, tone text, order_by date) language sql stable set search_path = public as $$
  select case when m.delivered_on is not null then 'Delivered' when m.ordered_on is not null and m.expected_on > m.needed_on then 'Comes after it is needed' when m.ordered_on is not null and m.expected_on < current_date then 'Past its expected day' when m.ordered_on is not null then 'Ordered'
              when m.needed_on - (m.lead_weeks * 7)::int < current_date then 'Should be ordered by now' when m.needed_on - (m.lead_weeks * 7)::int < current_date + 14 then 'Order within two weeks' else 'Not ordered yet' end,
         case when m.delivered_on is not null then 'ok' when m.ordered_on is not null and (m.expected_on > m.needed_on or m.expected_on < current_date) then 'bad' when m.ordered_on is not null then '' when m.needed_on - (m.lead_weeks * 7)::int < current_date then 'bad' when m.needed_on - (m.lead_weeks * 7)::int < current_date + 14 then 'warn' else '' end,
         case when m.ordered_on is null and m.delivered_on is null then m.needed_on - (m.lead_weeks * 7)::int end $$;

-- ---------------------------------------------------------------- screens
create function _report_fields(r field_reports) returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_array(_gc_f('weather', 'Weather', 'text', false, r.weather, '{"arg":"p_fields.weather"}'), _gc_f('high', 'High, degrees', 'number', false, r.high::text, '{"arg":"p_fields.high"}'), _gc_f('low', 'Low, degrees', 'number', false, r.low::text, '{"arg":"p_fields.low"}'),
    _gc_f('work', 'Work done', 'long', true, r.work, '{"arg":"p_fields.work"}'), _gc_f('crews', 'Crews', 'long', false, _site_text(r.crews), '{"arg":"p_fields.crews","help":"One a line: trade, people, hours. For example: Concrete, 12, 96"}'),
    _gc_f('equipment', 'Equipment', 'long', false, _site_text(r.equipment), '{"arg":"p_fields.equipment","help":"One a line: what, how many. For example: Crane, 1"}'), _gc_f('deliveries', 'Deliveries', 'long', false, _site_text(r.deliveries), '{"arg":"p_fields.deliveries","help":"One a line: what, how many."}'),
    _gc_f('delays', 'Delays', 'long', false, r.delays, '{"arg":"p_fields.delays"}'), _gc_f('delay_hours', 'Hours lost', 'number', false, trim_scale(r.delay_hours)::text, '{"arg":"p_fields.delay_hours"}'), _gc_f('safety', 'Safety', 'long', false, r.safety, '{"arg":"p_fields.safety","help":"Anything unsafe, or a near miss."}'), _gc_f('visitors', 'Visitors', 'text', false, r.visitors, '{"arg":"p_fields.visitors"}')) $$;
create function _report_row(r field_reports, p_actions jsonb default '[]') returns jsonb language sql stable security definer set search_path = public as $$
  select _gc_row(jsonb_build_object('id', r.id, 'title', _gc_day(r.day), 'detail', concat_ws(' · ', _site_firm(r.cc), _n_words(_site_sum(r.crews, 'count')::int, 'person', 'people'), nullif(r.weather, '')), 'status', case when r.status = 'Signed' then case when r.delay_hours > 0 then trim_scale(r.delay_hours) || ' hours lost' else 'Signed' end else 'Not signed yet' end,
    'tone', case when r.status <> 'Signed' then 'warn' when r.delay_hours > 0 then 'warn' else 'ok' end, 'body', r.work,
    'facts', jsonb_build_array(jsonb_build_array('High and low', case when r.high is not null then concat_ws(' and ', r.high, r.low) || ' degrees' end), jsonb_build_array('Delays', r.delays), jsonb_build_array('Hours lost', trim_scale(r.delay_hours)::text), jsonb_build_array('Safety', r.safety), jsonb_build_array('Visitors', r.visitors),
      jsonb_build_array('Written by', _site_name(r.written_by, r.written_by_contact)), jsonb_build_array('Signed', case when r.signed_at is not null then r.signed_name || ', ' || _gc_when(r.signed_at) end)),
    'lines', (select jsonb_agg(l) from (select jsonb_build_object('title', x ->> 'name', 'detail', 'Crew', 'value', concat_ws(', ', (x ->> 'count') || ' people', (x ->> 'hours') || ' hours')) l from jsonb_array_elements(r.crews) x
        union all select jsonb_build_object('title', x ->> 'name', 'detail', 'Equipment', 'value', x ->> 'count') from jsonb_array_elements(r.equipment) x union all select jsonb_build_object('title', x ->> 'name', 'detail', 'Delivery', 'value', x ->> 'count') from jsonb_array_elements(r.deliveries) x
        union all select jsonb_build_object('title', x ->> 'note', 'detail', format('Added after signing by %s, %s', x ->> 'by', _gc_when((x ->> 'at')::timestamptz))) from jsonb_array_elements(r.later_notes) x) z),
    'files', _site_files('report', r.id), 'actions', p_actions)) $$;
create function capital_daily_reports_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare pj text := _site_project(p_args ->> 'ref'); may boolean := capital_staff(); ours field_reports; t date := _gov_today(); firms jsonb; ws date := date_trunc('week', _gov_today())::date; acts jsonb := '[]';
begin
  if not _site_reads() then return null; end if;
  if pj is null then return case when p_args ->> 'ref' is null then jsonb_build_object('empty', 'Add a project first.', 'sections', '[]'::jsonb) end; end if;
  firms := _site_firms(pj);
  if may then
    acts := jsonb_build_array(_gc_a('new', 'Write today''s report', 'save_field_report', jsonb_build_object('p_project', pj, 'p_client', '{new}'), jsonb_build_array(_gc_f('p_day', 'Day', 'date', true, t::text), _gc_f('p_cc', 'Firm', 'choice', false, null, jsonb_build_object('options', firms, 'none', 'The district''s own report'))) || _report_fields(ours),
      '{"done":"Saved. Sign it when it is finished.","style":"primary","offline":true}'));
  end if;
  return jsonb_build_object('intro', 'One report a day for each firm. Once it is signed it never changes; what someone learns later goes under it as a note.', 'offline', true,
    'pick', jsonb_build_object('label', 'Project', 'ref', pj, 'options', _site_projects()), 'actions', acts,
    'tiles', (select jsonb_build_array(_gc_tile('People on site', _sc_int(coalesce(sum(_site_sum(crews, 'count')) filter (where day = (select max(day) from field_reports z where z.org_id = current_org() and z.project = pj)), 0)), null, 'On ' || coalesce(_gc_day((select max(day) from field_reports z where z.org_id = current_org() and z.project = pj)), 'no day yet')),
        _gc_tile('Hours worked, 30 days', _sc_int(coalesce(sum(_site_sum(crews, 'hours')) filter (where day > t - 30), 0))), _gc_tile('Hours lost, 30 days', trim_scale(coalesce(sum(delay_hours) filter (where day > t - 30), 0))::text, case when coalesce(sum(delay_hours) filter (where day > t - 30), 0) > 0 then 'warn' end),
        _gc_tile('Not signed yet', (count(*) filter (where status = 'Draft'))::text, case when count(*) filter (where status = 'Draft') > 0 then 'warn' end)) from field_reports where org_id = current_org() and project = pj),
    'sections', jsonb_build_array(
      _gc_sec('Reports', (select jsonb_agg(_report_row(r, case when not may then '[]'::jsonb when r.status = 'Signed' then jsonb_build_array(_gc_a('note', 'Add a note', 'add_field_report_note', jsonb_build_object('p_id', r.id), jsonb_build_array(_gc_f('p_note', 'Note', 'long', true)), '{"done":"Added."}'))
            when r.written_by is not null then jsonb_build_array(_gc_a('edit', 'Change it', 'save_field_report', jsonb_build_object('p_project', pj, 'p_day', r.day, 'p_cc', r.cc), _report_fields(r), '{"done":"Saved."}'),
              _gc_a('photo', 'Add a photo or file', 'add_project_file', jsonb_build_object('p_about', 'report', 'p_ref', r.id), jsonb_build_array(_gc_f('p_caption', 'What it shows', 'text')), '{"kind":"attach","document_kind":"site_photo","done":"Added."}'),
              _gc_a('sign', 'Sign it', 'sign_field_report', jsonb_build_object('p_id', r.id), '[]', '{"confirm":"Sign this report? After that it never changes.","done":"Signed.","style":"primary"}')) else '[]'::jsonb end) order by r.day desc, r.cc nulls first)
          from (select * from field_reports where org_id = current_org() and project = pj order by day desc limit 40) r), 'No reports yet.'),
      _gc_sec('Work days with no report', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'm' || d::date || (f ->> 'value'), 'title', _gc_day(d::date), 'detail', f ->> 'label')) order by d desc) from generate_series(t - 14, t - 1, interval '1 day') d cross join jsonb_array_elements(firms) f
          join construction_contracts c on c.id = f ->> 'value' and c.kind = 'Construction' and c.status = 'Active' where extract(isodow from d) < 6 and not exists (select 1 from field_reports r where r.org_id = current_org() and r.project = pj and r.cc = f ->> 'value' and r.day = d::date)
             and exists (select 1 from field_reports r where r.org_id = current_org() and r.project = pj and r.cc = f ->> 'value' and r.day < d::date)), 'Every work day of the last two weeks has a report.', '{"footer":"The last two weeks, Monday to Friday, after a firm''s first report."}')));
end $$;
select _register_provider('screen', 'capital.daily_reports', 'capital', 'capital_daily_reports_screen(jsonb)', 'projects/Daily reports');

create function _item_row(i field_items, p_actions jsonb default '[]') returns jsonb language sql stable security definer set search_path = public as $$
  select _gc_row(jsonb_build_object('id', i.id, 'title', i.title, 'detail', concat_ws(' · ', i.kind, i.place, _site_firm(i.cc)), 'status', case when i.status = 'Open' and i.due_on < _gov_today() then 'Late, due ' || _gc_day(i.due_on) when i.status = 'Open' then 'Due ' || _gc_day(i.due_on) when i.status = 'Fixed' then 'Fixed, needs a check' else i.status end,
    'tone', case when i.status = 'Open' and (i.due_on < _gov_today() or i.safety) then 'bad' when i.status = 'Fixed' then 'warn' when i.status = 'Closed' then 'ok' end, 'body', i.detail,
    'facts', jsonb_build_array(jsonb_build_array('Safety', case when i.safety then 'Yes' end), jsonb_build_array('Latest note', i.note), jsonb_build_array('Found by', concat_ws(', ', _site_name(i.raised_by, i.raised_by_contact), _gc_day((i.created_at at time zone _tz())::date))),
      jsonb_build_array('Fixed by', case when i.fixed_at is not null then concat_ws(', ', _site_name(i.fixed_by, i.fixed_by_contact), _gc_day((i.fixed_at at time zone _tz())::date)) end), jsonb_build_array('Closed by', case when i.closed_at is not null then concat_ws(', ', _site_name(i.closed_by, null), _gc_day((i.closed_at at time zone _tz())::date)) end), jsonb_build_array('Sent back', case when i.sent_back > 0 then _n_words(i.sent_back, 'time', 'times') end)),
    'files', _site_files('item', i.id), 'actions', p_actions)) $$;
create function _item_actions(i field_items) returns jsonb language sql stable security definer set search_path = public as $$
  select case i.status when 'Open' then jsonb_build_array(_gc_a('fix', 'Mark it fixed', 'fix_field_item', jsonb_build_object('p_id', i.id), jsonb_build_array(_gc_f('p_note', 'What was done', 'long')), '{"done":"Marked. Someone else checks it."}'))
                      when 'Fixed' then case when i.fixed_by is distinct from current_person_id() then jsonb_build_array(_gc_a('ok', 'It is fixed, close it', 'close_field_item', jsonb_build_object('p_id', i.id, 'p_ok', true), '[]', '{"confirm":"Close this item?","done":"Closed.","style":"primary"}'),
                        _gc_a('back', 'Send it back', 'close_field_item', jsonb_build_object('p_id', i.id, 'p_ok', false), jsonb_build_array(_gc_f('p_note', 'What is still wrong', 'long', true)), '{"done":"Sent back."}')) else '[]'::jsonb end else '[]'::jsonb end
      || case when i.status in ('Open', 'Fixed') then jsonb_build_array(_gc_a('photo', 'Add a photo or file', 'add_project_file', jsonb_build_object('p_about', 'item', 'p_ref', i.id), jsonb_build_array(_gc_f('p_caption', 'What it shows', 'text')), '{"kind":"attach","document_kind":"site_photo","done":"Added."}'),
           _gc_a('drop', 'Take it back', 'withdraw_field_item', jsonb_build_object('p_id', i.id), jsonb_build_array(_gc_f('p_reason', 'Why', 'text', true)), '{"done":"Taken back.","style":"destructive"}')) else '[]'::jsonb end $$;
create function capital_site_items_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare pj text := _site_project(p_args ->> 'ref'); may boolean := capital_staff(); q text := p_args ->> 'q'; t date := _gov_today();
begin
  if not _site_reads() then return null; end if;
  if pj is null then return case when p_args ->> 'ref' is null then jsonb_build_object('empty', 'Add a project first.', 'sections', '[]'::jsonb) end; end if;
  return jsonb_build_object('intro', 'What people found on the job: an observation, an issue or a punch item. One person marks it fixed and another closes it.', 'offline', true, 'pick', jsonb_build_object('label', 'Project', 'ref', pj, 'options', _site_projects()), 'search', jsonb_build_object('prompt', 'Find by words, room or firm', 'q', q),
    'actions', case when may then jsonb_build_array(_gc_a('new', 'Add an item', 'save_field_item', jsonb_build_object('p_project', pj, 'p_client', '{new}'), jsonb_build_array(_gc_f('p_kind', 'What is it?', 'choice', true, 'Punch item', jsonb_build_object('options', _gc_words(array['Observation', 'Issue', 'Punch item']))), _gc_f('p_title', 'In a few words', 'text', true), _gc_f('p_place', 'Where', 'text', false, null, '{"help":"Building, room or area."}'), _gc_f('p_detail', 'More about it', 'long'),
        _gc_f('p_cc', 'Who fixes it', 'choice', false, null, jsonb_build_object('options', _site_firms(pj), 'none', 'The district')), _gc_f('p_due_on', 'Due', 'date'), _gc_f('p_safety', 'Is it unsafe right now?', 'yesno', false, 'No', '{"as":"bool"}')), '{"done":"Added.","style":"primary","offline":true}')) else '[]'::jsonb end,
    'tiles', (select jsonb_build_array(_gc_tile('Open', (count(*) filter (where status = 'Open'))::text), _gc_tile('Late', (count(*) filter (where status = 'Open' and due_on < t))::text, case when count(*) filter (where status = 'Open' and due_on < t) > 0 then 'bad' end), _gc_tile('Waiting for a check', (count(*) filter (where status = 'Fixed'))::text, case when count(*) filter (where status = 'Fixed') > 0 then 'warn' end),
        _gc_tile('Days to close, on average', coalesce(round(avg(extract(epoch from closed_at - created_at) / 86400) filter (where status = 'Closed'))::text, 'None closed yet'))) from field_items where org_id = current_org() and project = pj),
    'sections', (select jsonb_agg(_gc_sec(s.title, (select jsonb_agg(_item_row(i, case when may then _item_actions(i) else '[]' end) order by i.safety desc, i.due_on, i.id) from (select * from field_items i where i.org_id = current_org() and i.project = pj and i.status = any (s.st) and (q is null or concat_ws(' ', i.id, i.title, i.detail, i.place, _site_firm(i.cc)) ilike '%' || q || '%') order by i.safety desc, i.due_on limit 60) i), s.empty) order by s.n)
       from (values (1, 'Waiting for a check', array['Fixed'], 'Nothing is waiting for a check.'), (2, 'Open', array['Open'], 'Nothing is open.'), (3, 'Closed', array['Closed', 'Taken back'], 'Nothing is closed yet.')) s(n, title, st, empty)));
end $$;
select _register_provider('screen', 'capital.site_items', 'capital', 'capital_site_items_screen(jsonb)', 'projects/Site items');

create function capital_meetings_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare pj text := _site_project(p_args ->> 'ref'); may boolean := capital_staff(); t date := _gov_today(); mt jsonb; who jsonb;
begin
  if not _site_reads() then return null; end if;
  if pj is null then return case when p_args ->> 'ref' is null then jsonb_build_object('empty', 'Add a project first.', 'sections', '[]'::jsonb) end; end if;
  select jsonb_agg(jsonb_build_object('value', p.id, 'label', p.full_name) order by p.full_name) into who from people p where p.org_id = current_org() and p.active and person_rank(p.id, dept_for('capital')) >= 1;
  mt := jsonb_build_array(_gc_f('p_title', 'Meeting', 'text', true, 'Weekly site meeting'), _gc_f('p_held_on', 'Day', 'date', true), _gc_f('p_starts', 'Time', 'text'), _gc_f('p_place', 'Where', 'text'), _gc_f('p_people', 'Who was there', 'long'), _gc_f('p_notes', 'Notes', 'long'), _gc_f('p_shared', 'Let the project''s contractors read it?', 'yesno', false, 'No', '{"as":"bool"}'));
  return jsonb_build_object('intro', 'Site meetings, what was said, and who does what next. An action item for someone at the district is on their own to-do list until it is done.', 'pick', jsonb_build_object('label', 'Project', 'ref', pj, 'options', _site_projects()),
    'actions', case when may then jsonb_build_array(_gc_a('new', 'New meeting', 'save_site_meeting', jsonb_build_object('p_project', pj), mt, '{"done":"Saved.","style":"primary"}')) else '[]'::jsonb end,
    'tiles', (select jsonb_build_array(_gc_tile('Open action items', (count(*) filter (where done_at is null))::text), _gc_tile('Late', (count(*) filter (where done_at is null and due_on < t))::text, case when count(*) filter (where done_at is null and due_on < t) > 0 then 'bad' end)) from site_actions where org_id = current_org() and project = pj),
    'sections', jsonb_build_array(
      _gc_sec('Open action items', (select jsonb_agg(_gc_row(jsonb_build_object('id', a.id, 'title', a.what, 'detail', concat_ws(' · ', coalesce(p.full_name, a.owner_name), m.title || ', ' || _gc_day(m.held_on)), 'status', case when a.due_on < t then 'Late, due ' || _gc_day(a.due_on) when a.due_on is not null then 'Due ' || _gc_day(a.due_on) end, 'tone', case when a.due_on < t then 'bad' end,
            'actions', case when may or a.owner = current_person_id() then jsonb_build_array(_gc_a('done', 'It is done', 'finish_site_action', jsonb_build_object('p_id', a.id), '[]', '{"done":"Done."}')) end)) order by a.due_on nulls last) from site_actions a join site_meetings m on m.id = a.meeting left join people p on p.id = a.owner where a.org_id = current_org() and a.project = pj and a.done_at is null), 'Nothing is open.'),
      _gc_sec('Meetings', (select jsonb_agg(_gc_row(jsonb_build_object('id', m.id, 'title', m.title, 'detail', concat_ws(' · ', _gc_day(m.held_on), m.starts, m.place), 'status', case when m.held_on > t then 'Coming up' end, 'body', m.notes, 'facts', jsonb_build_array(jsonb_build_array('Who was there', m.people), jsonb_build_array('Contractors can read it', case when m.shared then 'Yes' end)),
            'lines', (select jsonb_agg(jsonb_build_object('title', a.what, 'detail', coalesce(p.full_name, a.owner_name), 'value', case when a.done_at is not null then 'Done' else coalesce('Due ' || _gc_day(a.due_on), 'Open') end) order by a.created_at) from site_actions a left join people p on p.id = a.owner where a.meeting = m.id), 'files', _site_files('meeting', m.id),
            'actions', case when may then jsonb_build_array(_gc_a('act', 'Add an action item', 'save_site_action', jsonb_build_object('p_meeting', m.id), jsonb_build_array(_gc_f('p_what', 'What has to be done', 'text', true), _gc_f('p_owner', 'Someone at the district', 'choice', false, null, jsonb_build_object('options', who, 'none', 'Someone else')), _gc_f('p_owner_name', 'Or a name outside the district', 'text'), _gc_f('p_due_on', 'Due', 'date')), '{"done":"Added.","style":"primary"}'),
              _gc_a('edit', 'Change the notes', 'save_site_meeting', jsonb_build_object('p_project', pj, 'p_id', m.id), jsonb_build_array(_gc_f('p_title', 'Meeting', 'text', true, m.title), _gc_f('p_held_on', 'Day', 'date', true, m.held_on::text), _gc_f('p_starts', 'Time', 'text', false, m.starts), _gc_f('p_place', 'Where', 'text', false, m.place), _gc_f('p_people', 'Who was there', 'long', false, m.people), _gc_f('p_notes', 'Notes', 'long', false, m.notes), _gc_f('p_shared', 'Let the project''s contractors read it?', 'yesno', false, case when m.shared then 'Yes' else 'No' end, '{"as":"bool"}')), '{"done":"Saved."}'),
              _gc_a('file', 'Add a file', 'add_project_file', jsonb_build_object('p_about', 'meeting', 'p_ref', m.id), jsonb_build_array(_gc_f('p_caption', 'What it is', 'text')), '{"kind":"attach","document_kind":"site_meeting","done":"Added."}')) end)) order by m.held_on desc) from site_meetings m where m.org_id = current_org() and m.project = pj), 'No meetings yet.')));
end $$;
select _register_provider('screen', 'capital.site_meetings', 'capital', 'capital_meetings_screen(jsonb)', 'projects/Site meetings');

create function _material_fields(m site_materials, p_project text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(_gc_f('p_item', 'Material', 'text', true, m.item), _gc_f('p_submittal', 'Submittal', 'choice', false, m.submittal, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', id, 'label', id || ', ' || title) order by id) from submittals where org_id = current_org() and project = p_project), 'none', 'None')),
    _gc_f('p_cc', 'Firm', 'choice', false, m.cc, jsonb_build_object('options', _site_firms(p_project), 'none', 'The district buys it')), _gc_f('p_needed_on', 'Needed on site', 'date', false, m.needed_on::text), _gc_f('p_lead_weeks', 'Weeks from order to delivery', 'number', false, trim_scale(m.lead_weeks)::text, '{"as":"number"}'),
    _gc_f('p_ordered_on', 'Ordered', 'date', false, m.ordered_on::text), _gc_f('p_expected_on', 'Expected', 'date', false, m.expected_on::text), _gc_f('p_delivered_on', 'Delivered', 'date', false, m.delivered_on::text), _gc_f('p_note', 'Note', 'long', false, m.note)) $$;
create function capital_materials_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare pj text := _site_project(p_args ->> 'ref'); may boolean := capital_staff(); none_ site_materials;
begin
  if not _site_reads() then return null; end if;
  if pj is null then return case when p_args ->> 'ref' is null then jsonb_build_object('empty', 'Add a project first.', 'sections', '[]'::jsonb) end; end if;
  return jsonb_build_object('intro', 'Materials that take time to arrive, and the last day each can be ordered.', 'pick', jsonb_build_object('label', 'Project', 'ref', pj, 'options', _site_projects()),
    'actions', case when may then jsonb_build_array(_gc_a('new', 'Add a material', 'save_site_material', jsonb_build_object('p_project', pj), _material_fields(none_, pj), '{"done":"Added.","style":"primary"}')) else '[]'::jsonb end,
    'tiles', (select jsonb_build_array(_gc_tile('Being tracked', count(*)::text), _gc_tile('Need attention', (count(*) filter (where s.tone = 'bad'))::text, case when count(*) filter (where s.tone = 'bad') > 0 then 'bad' end), _gc_tile('Next to order', coalesce(_gc_day(min(s.order_by)), 'Nothing left to order'))) from site_materials m cross join lateral _material_state(m) s where m.org_id = current_org() and m.project = pj),
    'sections', jsonb_build_array(_gc_sec('Materials', (select jsonb_agg(_gc_row(jsonb_build_object('id', m.id, 'title', m.item, 'detail', concat_ws(' · ', _site_firm(m.cc), 'Needed ' || _gc_day(m.needed_on), m.submittal || coalesce(', ' || lower(b.status), '')), 'status', s.words, 'tone', s.tone,
          'facts', jsonb_build_array(jsonb_build_array('Order by', _gc_day(s.order_by)), jsonb_build_array('Weeks from order to delivery', trim_scale(m.lead_weeks)::text), jsonb_build_array('Ordered', _gc_day(m.ordered_on)), jsonb_build_array('Expected', _gc_day(m.expected_on)), jsonb_build_array('Delivered', _gc_day(m.delivered_on)), jsonb_build_array('Note', m.note)),
          'actions', case when may then jsonb_build_array(_gc_a('edit', 'Change it', 'save_site_material', jsonb_build_object('p_project', pj, 'p_id', m.id), _material_fields(m, pj), '{"done":"Saved."}')) end)) order by m.delivered_on is not null, s.tone = 'bad' desc, coalesce(s.order_by, m.expected_on, m.needed_on)) from site_materials m cross join lateral _material_state(m) s left join submittals b on b.id = m.submittal where m.org_id = current_org() and m.project = pj), 'No materials yet.')));
end $$;
select _register_provider('screen', 'capital.materials', 'capital', 'capital_materials_screen(jsonb)', 'projects/Materials');

-- ---------------------------------------------------------------- the to-do list: my action items, and what waits on Construction
create function capital_site_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select 'action:' || a.id, a.what, concat_ws(' · ', m.title, p.name), a.due_on, '#/projects/site-meetings?ref=' || a.project from site_actions a join site_meetings m on m.id = a.meeting join capital_projects p on p.id = a.project where a.org_id = current_org() and a.owner = current_person_id() and a.done_at is null
  union all
  select 'check:' || p.id, 'Check ' || _n_words(count(*)::int, 'site item', 'site items') || ' marked fixed', p.name, min(i.fixed_at)::date + 3, '#/projects/site-items?ref=' || p.id from field_items i join capital_projects p on p.id = i.project where i.org_id = current_org() and i.status = 'Fixed' and i.fixed_by is distinct from current_person_id() and p.manager = current_person_id() group by p.id, p.name
  union all
  select 'question:' || r.id, 'Answer a question: ' || r.subject, concat_ws(' · ', r.id, p.name), r.due_on, '#/projects/rfis-and-submittals' from rfis r join capital_projects p on p.id = r.project where r.org_id = current_org() and r.status = 'Open' and r.ball_in_court = 'District' and p.manager = current_person_id() $$;
select _register_provider('todo', 'capital.site', 'capital', 'capital_site_todo(jsonb)', 'Site action items, checks and questions waiting on you');
revoke execute on function capital_site_todo(jsonb) from public, anon, authenticated;
drop function _site_said(jsonb, text);

select _hand_functions_to_app();
