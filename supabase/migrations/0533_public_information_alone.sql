-- 0533: Public Information used alone. A district that starts on a Tuesday has requests already open, and could only type them.
--   Every row goes through the screen's own functions: the original is sealed, the history only grows, and the dates are counted
--   from the day each request really arrived.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'stacks alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

alter table pir_requests add column old_reference text;   -- the number the old log gave it
create unique index pir_requests_old_reference on pir_requests (org_id, lower(old_reference)) where old_reference is not null;

create function _load_records_request(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare q pir_requests; res jsonb; rid uuid; who uuid; want text := coalesce(_cell(r, 'status'), 'Received');
begin
  perform _ok(authorize('pir.manage', 'public_information_office'));
  select * into q from pir_requests where lower(old_reference) = lower(_cell(r, 'old_reference'));
  if q.id is not null then return format('Already on file as %s', q.tracking_no); end if;
  if want not in ('Received', 'In progress', 'Awaiting requestor') then raise exception 'This sheet is for open requests. Status is Received, In progress or Awaiting requestor.'; end if;
  if _cell(r, 'coordinator_email') is not null then
    select p.id into who from people p where lower(p.email) = lower(_cell(r, 'coordinator_email')) and p.active
       and exists (select 1 from role_assignments a where a.person_id = p.id and a.department_id = 'public_information_office' and assignment_active(a));
    if who is null then raise exception 'Nobody in the Public Information Office has the email %.', _cell(r, 'coordinator_email'); end if;
  end if;
  res := _ok(pir_intake(jsonb_strip_nulls(jsonb_build_object('request_text', _cell(r, 'request_text'), 'channel', _cell(r, 'channel'), 'received_at', _cell(r, 'received_at')::timestamp at time zone _pir_tz(),
    'requestor_name', _cell(r, 'requestor_name'), 'requestor_organization', _cell(r, 'requestor_organization'), 'requestor_email', _cell(r, 'requestor_email'), 'requestor_phone', _cell(r, 'requestor_phone'),
    'requestor_address', _cell(r, 'requestor_address'), 'delivery', _cell(r, 'delivery'), 'date_from', _cell(r, 'date_from'), 'date_to', _cell(r, 'date_to'),
    'late_entry_reason', coalesce(_cell(r, 'late_entry_reason'), 'Moved from the old log.')))));
  rid := (res ->> 'id')::uuid;
  update pir_requests set old_reference = _cell(r, 'old_reference') where id = rid;
  if who is not null then perform _ok(pir_update(rid, jsonb_build_object('coordinator', who))); end if;
  if want <> 'Received' then perform _ok(pir_set_status(rid, want, 'As it stood in the old log.')); end if;
  return format('%s is now %s', _cell(r, 'old_reference'), res ->> 'tracking_no');
end $$;

create function _load_request_step(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare q pir_requests; k pir_clock_kinds; f jsonb := '{}'; x jsonb; v text; d date := _cell(r, 'happened_on')::date;
begin
  perform _ok(authorize('pir.manage', 'public_information_office'));
  select * into q from pir_requests where lower(old_reference) = lower(_cell(r, 'old_reference'));
  if q.id is null then raise exception 'There is no request with the old number %. Load Open public information requests first.', _cell(r, 'old_reference'); end if;
  select * into k from pir_clock_kinds where lower(kind) = lower(_cell(r, 'step'));
  if k.kind is null then raise exception '"%" is not a step recorded on a request.', _cell(r, 'step'); end if;
  if exists (select 1 from _pir_clock(q.id) c where c.kind = k.kind and c.on_day = d) then return 'Already on file'; end if;
  for x in select * from jsonb_array_elements(k.fields) loop
    v := case x ->> 'name' when 'amount' then _cell(r, 'amount') when 'reference' then _cell(r, 'reference') when 'consequences_stated' then _cell(r, 'consequences_stated') when 'issued_on' then null else _cell(r, 'detail') end;
    if v is not null then f := f || jsonb_build_object(x ->> 'name', v); end if;
  end loop;
  perform _ok(pir_record_event(q.id, k.kind, d, f, _cell(r, 'note')));
  return format('%s: %s on %s', q.tracking_no, k.kind, d);
end $$;

create function _load_nonbusiness_day(r jsonb) returns text language plpgsql security definer set search_path = public as $$
begin
  perform _ok(authorize('pir.calendar', 'public_information_office'));
  if exists (select 1 from pir_nonbusiness_days where day = _cell(r, 'day')::date and removed_at is null) then return 'Already entered'; end if;
  perform _ok(pir_save_nonbusiness_day(_cell(r, 'day')::date, _cell(r, 'kind'), _cell(r, 'label'), _cell(r, 'board_reference')));
  return _cell(r, 'day') || ' is not counted';
end $$;

create function _load_records_place(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare u text;
begin
  if _cell(r, 'owner_department') is not null then
    select id into u from org_units where kind in ('department', 'campus') and (id = lower(_cell(r, 'owner_department')) or lower(name) = lower(_cell(r, 'owner_department'))) order by (id = lower(_cell(r, 'owner_department'))) desc limit 1;
    if u is null then raise exception 'There is no department or campus called %. Load the Org chart first, or leave it blank.', _cell(r, 'owner_department'); end if;
  end if;
  perform _ok(pir_save_source((select id from pir_sources where lower(name) = lower(_cell(r, 'name')) and retired_at is null limit 1), jsonb_build_object('name', _cell(r, 'name'), 'holds', _cell(r, 'what_it_holds'), 'unit', u)));
  return _cell(r, 'name');
end $$;

do $do$
begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
  when 'agenda_items' then$x$, $x$  case p_kind
  when 'records_requests' then return _load_records_request(r);
  when 'records_request_steps' then return _load_request_step(r);
  when 'nonbusiness_days' then return _load_nonbusiness_day(r);
  when 'records_places' then return _load_records_place(r);
  when 'agenda_items' then$x$);
  perform pg_temp.swap('pir_request(uuid)', $x$'id', r.id, 'tracking_no', r.tracking_no, 'status', r.status,$x$, $x$'id', r.id, 'tracking_no', r.tracking_no, 'old_reference', r.old_reference, 'status', r.status,
      'made_available', exists (select 1 from _pir_clock(r.id) c where c.kind = 'Made available'),$x$);
end $do$;

revoke all on function _load_records_request(jsonb), _load_request_step(jsonb), _load_nonbusiness_day(jsonb), _load_records_place(jsonb) from public, anon, authenticated;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('records_requests', 'Open public information requests', 'Requests that were already open in the old log. Give the day each one really arrived: every date the rules set is counted from it. Load Steps already taken on requests next. A request already loaded is left alone.', 'Public Information Office (Specialist and above)', '[{"name": "old_reference", "required": true, "type": "text", "help": "The old log''s number. It stays on the request.", "example": "2026-114"}, {"name": "request_text", "required": true, "type": "text", "help": "The request in the requestor''s own words.", "example": "Copies of all bus maintenance invoices for October 2026."}, {"name": "channel", "required": true, "type": "Email | Mail | In person | Fax | Other", "help": "How it arrived.", "example": "Email"}, {"name": "received_at", "required": true, "type": "date YYYY-MM-DD, or date and time", "help": "When the district received it. A date alone is read as the start of that day.", "example": "2026-12-14 09:30"}, {"name": "requestor_name", "required": false, "type": "text", "help": "", "example": "Jordan Vale"}, {"name": "requestor_organization", "required": false, "type": "text", "help": "", "example": ""}, {"name": "requestor_email", "required": false, "type": "email", "help": "", "example": "jordan.vale@example.org"}, {"name": "requestor_phone", "required": false, "type": "text", "help": "", "example": ""}, {"name": "requestor_address", "required": false, "type": "text", "help": "", "example": ""}, {"name": "delivery", "required": false, "type": "Electronic copies | Paper copies | Inspection in person", "help": "", "example": "Electronic copies"}, {"name": "date_from", "required": false, "type": "date YYYY-MM-DD", "help": "The first day of the records asked for.", "example": "2026-10-01"}, {"name": "date_to", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2026-10-31"}, {"name": "status", "required": false, "type": "Received | In progress | Awaiting requestor", "help": "Default Received.", "example": "In progress"}, {"name": "coordinator_email", "required": false, "type": "email", "help": "Blank gives it to the head of the office.", "example": ""}, {"name": "late_entry_reason", "required": false, "type": "text", "help": "Why it is entered now. Default: Moved from the old log.", "example": ""}]'::jsonb, 105),
  ('records_request_steps', 'Steps already taken on requests', 'What was already done on each open request, so the dates count right. Load Open public information requests first, and list each request''s steps in the order they happened.', 'Public Information Office (Specialist and above)', '[{"name": "old_reference", "required": true, "type": "text", "help": "As on Open public information requests.", "example": "2026-114"}, {"name": "step", "required": true, "type": "Clarification sent | Clarification answered | Cost estimate sent | Cost estimate answered | Deposit required | Deposit received | Certified a later date | Ruling requested | Requestor told of ruling request | Ruling submission sent | Comments copied to requestor | AG decision received | Made available", "help": "", "example": "Cost estimate sent"}, {"name": "happened_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-12-16"}, {"name": "amount", "required": false, "type": "number", "help": "For a cost estimate or a deposit.", "example": "86.50"}, {"name": "detail", "required": false, "type": "text", "help": "How a clarification was sent, the answer to an estimate, the day records will be available, or a decision''s number.", "example": ""}, {"name": "consequences_stated", "required": false, "type": "Yes | No", "help": "For Clarification sent: whether it said what happens if there is no answer.", "example": ""}, {"name": "reference", "required": false, "type": "text", "help": "The district''s own number for a letter.", "example": ""}, {"name": "note", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 106),
  ('nonbusiness_days', 'Days the office does not count', 'Nonbusiness days the Board has designated, optional holidays, and holidays observed on another day. National and state holidays are already in the count. A day already entered is left alone.', 'Public Information Office (Manager and above)', '[{"name": "day", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-11-25"}, {"name": "kind", "required": true, "type": "designated | optional holiday | observed holiday", "help": "", "example": "designated"}, {"name": "label", "required": true, "type": "text", "help": "", "example": "Fall break"}, {"name": "board_reference", "required": false, "type": "text", "help": "For a designated day: the Board meeting''s date and the item.", "example": "August 20, 2026, item 6"}]'::jsonb, 107),
  ('records_places', 'Places records are kept', 'The files, vaults and programs a person has to look in when a request comes. They make the search checklist on each request. A place already on the list is updated.', 'Public Information Office (Manager and above)', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "Bus maintenance files, north yard"}, {"name": "what_it_holds", "required": true, "type": "text", "help": "", "example": "Paper work orders and parts invoices since 2019"}, {"name": "owner_department", "required": false, "type": "org unit id or name", "help": "", "example": "transportation"}]'::jsonb, 108)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('public_information', 'records_requests'), ('public_information', 'records_request_steps'), ('public_information', 'nonbusiness_days'),
  ('public_information', 'records_places') on conflict do nothing;
update import_kinds set in_pieces = true where kind = 'records_requests';

insert into app_shared_screens (stack, screen, area, needs, sort) values
  ('public_information', 'Import', 'Public Information', array['part:staff']::text[], 910);
select _register_app_screen('public_information', 'Import', 'Public Information', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);

select _hand_functions_to_app();
