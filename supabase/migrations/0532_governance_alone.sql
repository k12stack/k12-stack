-- 0532: Board and Governance used alone.
--   - the trustees sheet had no email and no oath date, so the trustee portal stayed shut and no training date was counted;
--   - an agenda item could only be typed, and could not keep the number another program knows it by;
--   - a vote on a typed item reached nobody: only an item another stack had sent was announced.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'stacks alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

alter table agenda_items add column source_program text;   -- the outside program an item came from; its number for it is source_ref

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('governance.item_decided', 'governance', 'The Board decided on something your department owns', false, '{inapp,email}', 'The Board decided: {title}', '{what}', '')
on conflict (topic) do nothing;

-- The people waiting on a vote: the head of the department the item names, and whoever asked for it
create function _gov_tell_decided(p_item agenda_items, p_meeting uuid, p_outcome text, p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare who uuid;
begin
  for who in select distinct x.id from (
      select u.head_person id from org_units u where p_item.department is not null and (u.id = lower(trim(p_item.department)) or lower(u.name) = lower(trim(p_item.department)))
      union all select p_item.requested_by) x where x.id is not null and x.id <> current_person_id() loop
    perform notify(who, 'governance.item_decided', jsonb_build_object('title', p_item.title, 'what',
      format('%s at the meeting of %s.%s', case p_outcome when 'Carried' then 'The motion carried' when 'Failed' then 'The motion failed' when 'Tabled' then 'The item was tabled' else 'The motion was withdrawn' end,
        to_char((select meeting_date from board_meetings where id = p_meeting), 'FMMonth FMDD, YYYY'),
        case when p_item.source_kind = 'outside' then format(' %s, number %s, is waiting for this answer.', coalesce(p_item.source_program, 'Another program'), p_item.source_ref) else '' end)), p_event);
  end loop;
end $$;

do $do$
begin
  -- An item may name the program it came from and that program's number. It can't claim to be another stack's own record: that
  -- would release a purchase or a change order nobody sent.
  perform pg_temp.swap('save_agenda_item(uuid,jsonb)', $x$    needs_legal_review = case when f ? 'needs_legal_review'$x$, $x$    source_kind = case when f ? 'their_reference' and source_event is null and coalesce(source_kind, 'outside') = 'outside' then case when nullif(trim(f ->> 'their_reference'), '') is not null then 'outside' end else source_kind end,
    source_ref = case when f ? 'their_reference' and source_event is null and coalesce(source_kind, 'outside') = 'outside' then nullif(trim(f ->> 'their_reference'), '') else source_ref end,
    source_program = case when f ? 'their_program' then nullif(trim(f ->> 'their_program'), '') else source_program end,
    needs_legal_review = case when f ? 'needs_legal_review'$x$);
  perform pg_temp.swap('save_agenda_item(uuid,jsonb)', $x$exception when invalid_text_representation then$x$, $x$exception when unique_violation then
  return jsonb_build_object('allowed', false, 'reason', format('Another item already has the reference %s.', f ->> 'their_reference'));
when invalid_text_representation then$x$);
  perform pg_temp.swap('record_motion(uuid,uuid,text,uuid,uuid,jsonb,text,text)', $x$i agenda_items; ayes int; noes int;$x$, $x$i agenda_items; ayes int; noes int; ev bigint;$x$);
  perform pg_temp.swap('record_motion(uuid,uuid,text,uuid,uuid,jsonb,text,text)', $x$  if p_outcome = 'Carried' and i.source_ref is not null then
    perform _publish('governance.item.approved', jsonb_build_object('item', i.id, 'source', i.source_kind, 'ref', i.source_ref,$x$, $x$  -- (a typed item says 'typed', which no stack acts on; where purchasing or construction is somewhere else, it is what they are handed)
  if p_outcome = 'Carried' and i.id is not null then
    ev := _publish('governance.item.approved', jsonb_build_object('item', i.id, 'title', i.title, 'department', i.department, 'program', i.source_program, 'outcome', p_outcome,
      'meeting_date', (select meeting_date from board_meetings where id = p_meeting), 'source', coalesce(i.source_kind, 'typed'), 'ref', coalesce(i.source_ref, i.id::text),$x$);
  perform pg_temp.swap('record_motion(uuid,uuid,text,uuid,uuid,jsonb,text,text)', $x$  perform _publish('governance.motion.recorded'$x$, $x$  if i.id is not null and i.source_event is null then perform _gov_tell_decided(i, p_meeting, p_outcome, ev); end if;
  perform _publish('governance.motion.recorded'$x$);
  perform pg_temp.swap('_gov_item_json(agenda_items)', $x$'source_ref', i.source_ref$x$, $x$'source_ref', i.source_ref, 'source_program', i.source_program$x$);
  -- Minutes drafted before the last vote was entered say so
  perform pg_temp.swap('governance_meeting_record(uuid)', $x$'drafted_at', x.drafted_at,$x$, $x$'drafted_at', x.drafted_at,
          'behind', x.status = 'Draft' and exists (select 1 from board_motions bm where bm.meeting = m.id and greatest(bm.recorded_at, coalesce(bm.struck_at, bm.recorded_at)) > x.drafted_at),$x$);
end $do$;

create function _load_board_member(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare res jsonb; b board_members; em text := _cell(r, 'email'); d date := _cell(r, 'oath_on')::date;
begin
  res := _ok(save_board_member(_cell(r, 'name'), coalesce(_cell(r, 'office'), 'Trustee'), _cell(r, 'seat'), _cell(r, 'term_ends')::date));
  if em is null and d is null then return 'Trustee ' || _cell(r, 'name'); end if;
  select * into b from board_members where id = (res ->> 'id')::uuid;
  perform _ok(set_trustee_access(b.id, coalesce(em, b.email), coalesce(d, b.oath_on)));
  return format('Trustee %s%s%s', b.name, case when em is not null then ', may sign in to the trustee portal' else '' end, case when d is not null then ', oath ' || d else '' end);
end $$;

create function _load_board_meeting(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare d date := _cell(r, 'date')::date; k text := coalesce(_cell(r, 'kind'), 'Regular'); post date;
begin
  perform _ok(save_board_meeting((select id from board_meetings where meeting_date = d and kind = k and status = 'Planned' and starts_at is not distinct from _cell(r, 'starts_at')::time limit 1), k, d, _cell(r, 'starts_at')::time, coalesce(_cell(r, 'place'), _setting('governance_default_place') #>> '{}')));
  post := _gov_post_by(d);
  return format('Meeting %s%s', d, case when d < _gov_today() then '. This day has passed, so its agenda can''t be published here.'
    when post < _gov_today() then format('. The last day to post its notice was %s, so its agenda can''t be published on time.', to_char(post, 'FMMonth FMDD')) else '' end);
end $$;

create function _load_agenda_item(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare d date := _cell(r, 'meeting_date')::date; m uuid; n int; i agenda_items; res jsonb; f jsonb; k text;
begin
  if d is not null then
    select count(*), min(id::text)::uuid into n, m from board_meetings where meeting_date = d and status not in ('Posted', 'Held');
    if n = 0 then raise exception 'There is no meeting being planned for %. Load Board meeting schedule first.', d; end if;
    if n > 1 then raise exception 'There is more than one meeting on %. Leave the date blank and place the item on the Agendas screen.', d; end if;
  end if;
  select * into i from agenda_items x where x.status <> 'Withdrawn' and case when _cell(r, 'their_reference') is not null then x.source_kind = 'outside' and x.source_ref = _cell(r, 'their_reference')
    else x.source_ref is null and lower(x.title) = lower(_cell(r, 'title')) and x.meeting is not distinct from m end order by x.created_at limit 1;
  f := '{}';
  -- a blank cell leaves what a person has since written
  foreach k in array array['title', 'action_type', 'department', 'summary', 'recommendation', 'amount', 'funding_source', 'procurement_method', 'their_program', 'their_reference'] loop
    if _cell(r, k) is not null then f := f || jsonb_build_object(k, _cell(r, k)); end if;
  end loop;
  res := _ok(save_agenda_item(i.id, f));
  if m is not null and i.meeting is distinct from m then perform _ok(place_agenda_item((res ->> 'id')::uuid, m)); end if;
  return format('%s%s', _cell(r, 'title'), case when m is not null then ', on the agenda of ' || d else ', on no agenda yet' end);
end $$;

do $do$
begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
  when 'elevate_appraisers' then$x$, $x$  case p_kind
  when 'agenda_items' then return _load_agenda_item(r);
  when 'elevate_appraisers' then$x$);
  perform pg_temp.swap('_import_row(text,jsonb)', $x$      perform _ok(save_board_member(_cell(r,'name'), coalesce(_cell(r,'office'), 'Trustee'), _cell(r,'seat'), _cell(r,'term_ends')::date));
      return 'Trustee ' || _cell(r,'name');$x$, $x$      return _load_board_member(r);$x$);
  perform pg_temp.swap('_import_row(text,jsonb)', $x$      perform _ok(save_board_meeting(null, coalesce(_cell(r,'kind'), 'Regular'), _cell(r,'date')::date, _cell(r,'starts_at')::time, _cell(r,'place')));
      return 'Meeting ' || _cell(r,'date');$x$, $x$      return _load_board_meeting(r);$x$);
end $do$;

revoke all on function _gov_tell_decided(agenda_items, uuid, text, bigint), _load_board_member(jsonb), _load_board_meeting(jsonb), _load_agenda_item(jsonb) from public, anon, authenticated;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('agenda_items', 'Board agenda items', 'Items for a coming meeting, from an old agenda program, a shared list, or purchasing and construction programs that need a vote. Load the meeting schedule first. An item with a reference keeps it, so the Board''s answer can go back to the right record. A row with the same reference updates its item.', 'Board Services (Specialist and above)', '[{"name": "meeting_date", "required": false, "type": "date YYYY-MM-DD", "help": "Blank leaves the item off any agenda for now.", "example": "2027-01-21"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Approve the roof replacement at Riverbend Elementary"}, {"name": "action_type", "required": false, "type": "approval | consent | discussion | information | acknowledgment", "help": "Default approval. It also picks the part of the agenda.", "example": "approval"}, {"name": "department", "required": false, "type": "text", "help": "The department that owns it. Its head hears what the Board decided.", "example": "Maintenance"}, {"name": "summary", "required": false, "type": "text", "help": "", "example": "Replaces the 2004 roof."}, {"name": "recommendation", "required": false, "type": "text", "help": "What the Board is asked to do.", "example": "Approve the contract as presented."}, {"name": "amount", "required": false, "type": "number", "help": "", "example": "412000"}, {"name": "funding_source", "required": false, "type": "text", "help": "", "example": "2023 bond"}, {"name": "procurement_method", "required": false, "type": "text", "help": "", "example": "Competitive sealed proposals"}, {"name": "their_program", "required": false, "type": "text", "help": "The program the item came from.", "example": "Old purchasing system"}, {"name": "their_reference", "required": false, "type": "text", "help": "That program''s number for it.", "example": "REQ-20418"}]'::jsonb, 104),
  ('board_members', 'Board of Trustees', 'The trustees, for recording attendance and votes. An email lets that trustee sign in to the trustee portal, and nowhere else. An oath date starts the clock on open meetings training. Both can be left blank and added later.', 'Board Services (Manager and above)', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "Ana Ruiz"}, {"name": "office", "required": false, "type": "President | Vice President | Secretary | Trustee", "help": "Default Trustee.", "example": "President"}, {"name": "seat", "required": false, "type": "text", "help": "Position or single-member district.", "example": "Position 3"}, {"name": "term_ends", "required": false, "type": "date", "help": "", "example": "2028-05-31"}, {"name": "email", "required": false, "type": "email", "help": "The address they sign in to the trustee portal with. Blank leaves what is on file.", "example": "ana.ruiz@board.example"}, {"name": "oath_on", "required": false, "type": "date", "help": "The day they took the oath. Blank leaves what is on file.", "example": "2025-05-20"}]'::jsonb, 76)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('governance', 'agenda_items') on conflict do nothing;

select _hand_functions_to_app();
