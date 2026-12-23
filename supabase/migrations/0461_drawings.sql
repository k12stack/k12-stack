-- 0461: Drawings, in Project Management (the gap plan of 2026-12-22, merge 3c).
--
-- One file for each sheet, by number. A newer issue of a sheet replaces the one before it on every list, and the old one
-- stays on file. Marks sit in a layer of their own, so the drawing itself never changes. A pin on a sheet can carry a
-- question or a site item, so both know where on the job they are. A mark's place is a share of the page (0 to 1 from the
-- top left), so the website and the phone put it in the same spot.

create table drawing_sheets (
  id uuid primary key default gen_random_uuid(), project text not null references capital_projects(id) deferrable, number text not null, title text not null, discipline text not null, issue text not null, issued_on date not null, document uuid not null references documents(id),
  current boolean not null default true, shared boolean not null default true, added_by uuid references people(id) deferrable, added_at timestamptz not null default now()
);
select _org_table('drawing_sheets');
alter table drawing_sheets add constraint drawing_sheets_one_issue unique (org_id, project, number, issue);
create table drawing_marks (
  id uuid primary key default gen_random_uuid(), sheet uuid not null references drawing_sheets(id) on delete cascade, page int not null default 1 check (page >= 1), kind text not null check (kind in ('pin', 'line', 'cloud')), points jsonb not null, note text,
  rfi text references rfis(id) deferrable, item text references field_items(id) deferrable, made_by uuid references people(id) deferrable, made_by_contact uuid, made_at timestamptz not null default now(), removed_at timestamptz, removed_by uuid references people(id) deferrable
);
select _org_table('drawing_marks');
create index on drawing_marks (sheet) where removed_at is null;
create table model_links (
  id uuid primary key default gen_random_uuid(), project text not null references capital_projects(id) deferrable, title text not null, link text not null check (link ~ '^https://[^[:space:]]+$'), added_by uuid references people(id) deferrable, added_at timestamptz not null default now()
);
select _org_table('model_links');
select _legal_hold_guard_on(t) from unnest(array['drawing_sheets', 'drawing_marks', 'model_links']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['drawing_sheets', 'drawing_marks', 'model_links'] loop
    execute format('create policy site_read on %I for select to authenticated using ((select current_level()) between 1 and 5 and (select app_staff(''projects'', ''business_office'')))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;

create function _disciplines() returns text[] language sql immutable set search_path = public as $$ select array['General', 'Civil', 'Landscape', 'Structural', 'Architectural', 'Interiors', 'Equipment', 'Fire protection', 'Plumbing', 'Mechanical', 'Electrical', 'Technology', 'Other'] $$;
create function add_drawing_sheet(p_project text, p_document uuid, p_number text, p_title text, p_discipline text, p_issue text, p_issued_on date, p_shared boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare n text := upper(regexp_replace(trim(coalesce(p_number, '')), '\s+', '', 'g')); v_id uuid; carried int;
begin
  if not capital_staff() then return refuse('capital.drawing.add', 'Only Construction staff add drawings.', p_number); end if;
  if n = '' or trim(coalesce(p_title, '')) = '' or trim(coalesce(p_issue, '')) = '' or p_issued_on is null then return jsonb_build_object('allowed', false, 'reason', 'A sheet needs its number, title, issue and the day it was issued.'); end if;
  if not p_discipline = any (_disciplines()) then return jsonb_build_object('allowed', false, 'reason', 'Choose the discipline from the list.'); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district.'); end if;
  if not exists (select 1 from documents where org_id = current_org() and id = p_document and storage_path ~* '\.pdf$') then return jsonb_build_object('allowed', false, 'reason', 'A drawing is a PDF, one sheet to a file.'); end if;
  if exists (select 1 from drawing_sheets where org_id = current_org() and project = p_project and number = n and issue = trim(p_issue)) then return jsonb_build_object('allowed', false, 'reason', format('Sheet %s already has an issue called %s.', n, trim(p_issue))); end if;
  insert into drawing_sheets (project, number, title, discipline, issue, issued_on, document, shared, added_by) values (p_project, n, trim(p_title), p_discipline, trim(p_issue), p_issued_on, p_document, coalesce(p_shared, true), current_person_id()) returning id into v_id;
  update drawing_sheets s set current = (s.id = (select z.id from drawing_sheets z where z.org_id = s.org_id and z.project = s.project and z.number = s.number order by z.issued_on desc, z.added_at desc limit 1)) where s.org_id = current_org() and s.project = p_project and s.number = n;
  -- open questions and items keep their pins on the newest issue
  if (select current from drawing_sheets where id = v_id) then
    insert into drawing_marks (sheet, page, kind, points, note, rfi, item, made_by, made_by_contact, made_at)
      select v_id, m.page, m.kind, m.points, m.note, m.rfi, m.item, m.made_by, m.made_by_contact, m.made_at from drawing_marks m join drawing_sheets s on s.id = m.sheet left join rfis r on r.id = m.rfi left join field_items i on i.id = m.item
       where s.org_id = current_org() and s.project = p_project and s.number = n and s.id = (select z.id from drawing_sheets z where z.org_id = s.org_id and z.project = p_project and z.number = n and z.id <> v_id order by z.issued_on desc, z.added_at desc limit 1) and m.removed_at is null and (r.status <> 'Closed' or i.status in ('Open', 'Fixed'));
    get diagnostics carried = row_count;
  end if;
  perform _publish('capital.drawing.added', jsonb_build_object('sheet', v_id, 'project', p_project, 'number', n, 'issue', trim(p_issue)), null);
  return jsonb_build_object('allowed', true, 'id', v_id, 'say', case when coalesce(carried, 0) > 0 then format('Added. %s came over from the last issue; check that each is still in the right place.', _n_words(carried, 'open pin', 'open pins')) else 'Added.' end);
end $$;
create function share_drawing_sheet(p_id uuid, p_shared boolean) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.drawing.share', 'Only Construction staff share drawings.', p_id::text); end if;
  update drawing_sheets set shared = p_shared where org_id = current_org() and id = p_id;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That sheet is no longer there.'); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function _points_ok(p jsonb, p_kind text) returns boolean language sql immutable set search_path = public as $$
  select jsonb_typeof(p) = 'array' and jsonb_array_length(p) between case p_kind when 'pin' then 1 else 2 end and case p_kind when 'pin' then 1 else 400 end
     and not exists (select 1 from jsonb_array_elements(p) x where jsonb_typeof(x) is distinct from 'array' or jsonb_array_length(x) <> 2 or jsonb_typeof(x -> 0) <> 'number' or jsonb_typeof(x -> 1) <> 'number' or (x ->> 0)::numeric not between 0 and 1 or (x ->> 1)::numeric not between 0 and 1) $$;
-- A mark on a sheet. A pin may open a question or a site item in the same step (p_opens), so neither is typed twice.
create function _add_drawing_mark(p_sheet uuid, p_page int, p_kind text, p_points jsonb, p_note text, p_opens text, p_cc text, p_person uuid, p_contact uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare s drawing_sheets; r jsonb; v_rfi text; v_item text; v_where text;
begin
  select * into s from drawing_sheets where org_id = current_org() and id = p_sheet;
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That sheet is no longer there.'); end if;
  if p_kind is null or p_kind not in ('pin', 'line', 'cloud') or not coalesce(_points_ok(p_points, p_kind), false) then return jsonb_build_object('allowed', false, 'reason', 'That mark did not come through. Draw it again.'); end if;
  if length(trim(coalesce(p_note, ''))) < 3 and p_kind = 'pin' then return jsonb_build_object('allowed', false, 'reason', 'Say what the pin is about.'); end if;
  v_where := format('Sheet %s, %s', s.number, s.issue);
  if p_opens = 'question' then
    insert into rfis (project, cc, subject, question, due_on, ball_in_court, created_by, asked_by_contact) values (s.project, p_cc, left(trim(p_note), 120), trim(p_note) || E'\n' || v_where, current_date + 7, case when p_contact is null then 'Architect' else 'District' end, p_person, p_contact) returning id into v_rfi;
  elsif p_opens = 'item' then
    r := _save_field_item(s.project, p_cc, 'Punch item', left(trim(p_note), 120), null, v_where, null, false, p_person, p_contact, null); if not (r ->> 'allowed')::boolean then return r; end if; v_item := r ->> 'id';
  end if;
  insert into drawing_marks (sheet, page, kind, points, note, rfi, item, made_by, made_by_contact) values (s.id, coalesce(p_page, 1), p_kind, p_points, nullif(trim(p_note), ''), v_rfi, v_item, p_person, p_contact);
  return jsonb_build_object('allowed', true, 'id', coalesce(v_rfi, v_item, s.id::text));
end $$;
alter table rfis add column asked_by_contact uuid;
alter table submittals add column sent_by_contact uuid;
create function add_drawing_mark(p_sheet uuid, p_points jsonb, p_kind text default 'pin', p_note text default null, p_opens text default null, p_page int default 1, p_cc text default null) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.drawing.mark', 'Only Construction staff mark drawings here.', p_sheet::text); end if;
  return _add_drawing_mark(p_sheet, p_page, p_kind, p_points, p_note, p_opens, p_cc, current_person_id(), null);
end $$;
create function remove_drawing_mark(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.drawing.mark', 'Only Construction staff take marks off here.', p_id::text); end if;
  update drawing_marks set removed_at = now(), removed_by = current_person_id() where org_id = current_org() and id = p_id and removed_at is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That mark is already off.'); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function save_model_link(p_project text, p_title text, p_link text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.drawing.add', 'Only Construction staff add model links.', p_title); end if;
  if length(trim(coalesce(p_title, ''))) < 2 or coalesce(p_link, '') !~ '^https://[^[:space:]]+$' then return jsonb_build_object('allowed', false, 'reason', 'Give the model a name and its web address, starting with https.'); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district.'); end if;
  insert into model_links (project, title, link, added_by) values (p_project, trim(p_title), p_link, current_person_id());
  return jsonb_build_object('allowed', true);
end $$;
create function remove_model_link(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.drawing.add', 'Only Construction staff change model links.', p_id::text); end if;
  delete from model_links where org_id = current_org() and id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

-- A sheet as both the website and the phone draw it: where the file is, its marks, and the steps for a new one. The person
-- presses a place or draws a shape; p_points, p_kind and p_page are added to the step by whatever is drawing it.
create function _drawing(p_sheet uuid, p_pin jsonb, p_draw jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', s.id, 'title', s.number || ' ' || s.title, 'path', d.storage_path, 'pin', p_pin, 'draw', p_draw,
    'marks', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', m.id, 'page', m.page, 'kind', m.kind, 'points', m.points, 'note', m.note, 'about', coalesce(m.rfi, m.item), 'status', coalesce(r.status, i.status),
        'tone', case when m.rfi is not null then case r.status when 'Open' then 'warn' else 'ok' end when m.item is not null then case i.status when 'Open' then 'bad' when 'Fixed' then 'warn' else 'ok' end else 'none' end, 'by', _site_name(m.made_by, m.made_by_contact))) order by m.made_at), '[]')
        from drawing_marks m left join rfis r on r.id = m.rfi left join field_items i on i.id = m.item where m.sheet = s.id and m.removed_at is null))
    from drawing_sheets s join documents d on d.id = s.document where s.org_id = current_org() and s.id = p_sheet $$;

create function capital_drawings_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare ref text := p_args ->> 'ref'; may boolean := capital_staff(); s drawing_sheets; pj text; q text := p_args ->> 'q'; dw jsonb; n int;
begin
  if not _site_reads() then return null; end if;
  if ref like 'sheet:%' then
    select * into s from drawing_sheets where org_id = current_org() and id::text = substr(ref, 7);
    if s.id is null then return null; end if;
    if may and s.current then
      dw := _drawing(s.id, _gc_a('pin', 'Pin something here', 'add_drawing_mark', jsonb_build_object('p_sheet', s.id), jsonb_build_array(_gc_f('p_note', 'What is it about?', 'long', true), _gc_f('p_opens', 'What should it be?', 'choice', false, null, jsonb_build_object('options', '[{"value":"question","label":"A question"},{"value":"item","label":"A punch item"}]'::jsonb, 'none', 'Just a note')),
          _gc_f('p_cc', 'Which firm is it for?', 'choice', false, null, jsonb_build_object('options', _site_firms(s.project), 'none', 'The district'))), '{"done":"Pinned."}'), _gc_a('draw', 'Keep this drawing', 'add_drawing_mark', jsonb_build_object('p_sheet', s.id), jsonb_build_array(_gc_f('p_note', 'A note about it', 'text')), '{"done":"Kept."}'));
    else dw := _drawing(s.id, null, null); end if;
    return jsonb_build_object('title', s.number || ' ' || s.title, 'intro', concat_ws(' · ', (select name from capital_projects where id = s.project), s.discipline, s.issue || ', ' || _gc_day(s.issued_on)), 'note', case when not s.current then 'This is an older issue. The newest one is in the list below.' end, 'ref', ref, 'drawing', dw,
      'tiles', '[]'::jsonb, 'actions', case when not may then '[]'::jsonb else jsonb_build_array(_gc_a('share', case when s.shared then 'Stop sharing with contractors' else 'Share with contractors' end, 'share_drawing_sheet', jsonb_build_object('p_id', s.id, 'p_shared', not s.shared), '[]', '{"done":"Saved."}')) end,
      'sections', jsonb_build_array(
        _gc_sec('Marks on this sheet', (select jsonb_agg(_gc_row(jsonb_build_object('id', m ->> 'id', 'title', coalesce(m ->> 'note', 'A drawn mark'), 'detail', concat_ws(' · ', m ->> 'about', m ->> 'by', case when (m ->> 'page')::int > 1 then 'Page ' || (m ->> 'page') end), 'status', m ->> 'status', 'tone', nullif(m ->> 'tone', 'none'),
              'actions', case when may then jsonb_build_array(_gc_a('off', 'Take the mark off', 'remove_drawing_mark', jsonb_build_object('p_id', m ->> 'id'), '[]', '{"confirm":"Take this mark off the sheet? A question or an item it opened stays.","done":"Taken off."}')) end))) from jsonb_array_elements(dw -> 'marks') m), 'No marks yet. Press the drawing to add one.'),
        _gc_sec('Issues of this sheet', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.issue, 'detail', _gc_day(z.issued_on), 'status', case when z.current then 'Newest' else 'Older' end, 'tone', case when z.current then 'ok' end, 'open', case when z.id <> s.id then jsonb_build_object('ref', 'sheet:' || z.id) end)) order by z.issued_on desc) from drawing_sheets z where z.org_id = s.org_id and z.project = s.project and z.number = s.number))));
  end if;
  pj := _site_project(ref);
  if pj is null then return case when ref is null then jsonb_build_object('empty', 'Add a project first.', 'sections', '[]'::jsonb) end; end if;
  select count(*) into n from drawing_sheets where org_id = current_org() and project = pj and current;
  return jsonb_build_object('intro', 'The newest issue of every sheet. Open one to read it, mark it, or pin a question or a punch item to a place on it.', 'pick', jsonb_build_object('label', 'Project', 'ref', pj, 'options', _site_projects()), 'search', jsonb_build_object('prompt', 'Find a sheet by number or title', 'q', q),
    'actions', case when may then jsonb_build_array(_gc_a('new', 'Add a sheet', 'add_drawing_sheet', jsonb_build_object('p_project', pj), jsonb_build_array(_gc_f('p_number', 'Sheet number', 'text', true, null, '{"help":"As printed on the sheet, like A-101."}'), _gc_f('p_title', 'Title', 'text', true), _gc_f('p_discipline', 'Discipline', 'choice', true, 'Architectural', jsonb_build_object('options', _gc_words(_disciplines()))),
        _gc_f('p_issue', 'Issue', 'text', true, null, '{"help":"Like Issued for construction, or Addendum 2."}'), _gc_f('p_issued_on', 'Issued on', 'date', true), _gc_f('p_shared', 'Let the project''s contractors see it?', 'yesno', false, 'Yes', '{"as":"bool"}')), '{"kind":"attach","document_kind":"drawing","done":"{say}","style":"primary","intro":"One PDF for each sheet, up to 10 MB."}'),
        _gc_a('model', 'Add a model link', 'save_model_link', jsonb_build_object('p_project', pj), jsonb_build_array(_gc_f('p_title', 'Name', 'text', true), _gc_f('p_link', 'Web address', 'url', true)), '{"done":"Added."}')) else '[]'::jsonb end,
    'tiles', jsonb_build_array(_gc_tile('Sheets', n::text), _gc_tile('Newest issue', coalesce((select _gc_day(max(issued_on)) from drawing_sheets where org_id = current_org() and project = pj), 'None yet')),
      _gc_tile('Open questions and items pinned', (select count(*) from drawing_marks m join drawing_sheets z on z.id = m.sheet left join rfis r on r.id = m.rfi left join field_items i on i.id = m.item where z.org_id = current_org() and z.project = pj and z.current and m.removed_at is null and (r.status = 'Open' or i.status in ('Open', 'Fixed')))::text)),
    'sections', coalesce((select jsonb_agg(_gc_sec(x.discipline, x.rows) order by x.o) from (select z.discipline, array_position(_disciplines(), z.discipline) o, jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.number || ' ' || z.title, 'detail', z.issue || ', ' || _gc_day(z.issued_on), 'status', case when k.n > 0 then _n_words(k.n, 'open pin', 'open pins') end, 'tone', case when k.n > 0 then 'warn' end, 'open', jsonb_build_object('ref', 'sheet:' || z.id))) order by z.number) as rows
          from drawing_sheets z cross join lateral (select count(*) n from drawing_marks m left join rfis r on r.id = m.rfi left join field_items i on i.id = m.item where m.sheet = z.id and m.removed_at is null and (r.status = 'Open' or i.status in ('Open', 'Fixed'))) k
         where z.org_id = current_org() and z.project = pj and z.current and (q is null or z.number || ' ' || z.title ilike '%' || q || '%') group by z.discipline) x), jsonb_build_array(_gc_sec('Sheets', '[]', 'No sheets yet.')))
      || case when exists (select 1 from model_links where org_id = current_org() and project = pj) then jsonb_build_array(_gc_sec('Models', (select jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', l.title, 'link', l.link, 'link_label', 'Open the model', 'actions', case when may then jsonb_build_array(_gc_a('drop', 'Take it out', 'remove_model_link', jsonb_build_object('p_id', l.id), '[]', '{"confirm":"Take this link out?","done":"Taken out."}')) end)) order by l.title) from model_links l where l.org_id = current_org() and l.project = pj))) else '[]'::jsonb end);
end $$;
select _register_provider('screen', 'capital.drawings', 'capital', 'capital_drawings_screen(jsonb)', 'projects/Drawings');

select _hand_functions_to_app();
