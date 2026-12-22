-- 0301: the Board and Governance Stack's and the Communications Stack's screens on the phone (batch 7 of the native
-- rebuild plan, 2026-12-22). Board and Governance: Command center, Workspace, Meeting briefing, Agendas, Meetings,
-- Directives, Policies, Recordings, Closed sessions, Packets, Trustee questions, Training, Public page, Law changes,
-- Policy audit and Calendar. Communications: Overview, Compose, Messages, Alerts and Audiences. Each is rebuilt for the
-- phone, shown to the same people as the website's menu (0281), with the same steps the website offers each person.
--
-- How a screen is read. governance_app_screen(screen, ref, q) and communications_app_screen(screen, ref, q) answer every
-- screen in one shape, so the phone draws each with one native view:
--   { allowed, reason, screen, title, intro, note, private, pick: {label, ref, options}, search: {prompt, q},
--     tiles: [{label, value, detail, tone, open}], actions: [action],
--     sections: [{title, footer, empty, text, actions, rows: [{id, title, detail, value, status, tone, facts, lines,
--                 body, link, link_label, open, actions}]}] }
-- ref opens one record (a meeting on Agendas, Meetings and the briefing; a policy, a recording, a packet, a change in
-- law), q is a search (Policies, Recordings, a recording's own transcript). open on a row or tile names the screen and
-- record it opens. Each Board screen reads the function the website's screen reads (governance_command_center,
-- governance_agendas and the rest), which checks again who may and returns only what that person may see; before that
-- the website's menu rule for the screen is applied (_app_menu_may) and a refusal says why in plain words.
-- Communications' website reads its tables straight, under row security; the phone reads the same rows here with the
-- same rule (the stack's staff; a delivery also to the person it went to), and nothing more.
--
-- How a step is taken. Every action names the function the website calls for that button (call), what it is given
-- (args) and the form the website asks (fields, each saying where its answer goes). The phone sends exactly that call,
-- as the signed-in person, and that function decides again whether this person may: nothing here grants anything.
-- Every website step is here, with three steps done on the phone in the phone's own way: attaching a document to an
-- agenda item (the phone's document upload, then file_document and attach_item_document, as the website does), loading
-- a caption file (read on the phone into captions, then load_transcript) and a closed-session record's fingerprint
-- (worked out on the phone from the chosen file; the file never leaves the phone, as on the website).
--
-- Sending to many people (Communications). A message or an alert reaches people and can't be taken back. Each send on
-- the phone ends in a confirmation that names the audience and counts the people first (preview_audience, the count
-- the website's Audiences screen gives), which the website does not ask; an approval names the audience and the count
-- already worked out. Emergency alerts keep the website's own rule: only the people the district names may send one.
-- No family member's email or phone number comes to the phone: a delivery to a family says "A family member".
--
-- Closed sessions (Tex. Gov't Code ch. 551, subch. E): the phone shows exactly what the website's screen shows each
-- role (governance_closed_records), opening a record is logged with its reason as on the website, and the screen is
-- marked private. Nothing from these screens goes to Siri, Spotlight, a widget or a notification: no answer provider
-- and no to-do is added here. Recordings: the website links to where a recording is kept and plays nothing itself, so
-- the phone links to the same place. Nothing here sends money.

-- ================================================================================================ shared pieces
-- Words for days, times and money as the phone shows them.
create or replace function _gc_day(d date) returns text
language sql immutable set search_path = public as $$
  select case when d is null then null else to_char(d, 'FMMon FMDD, YYYY') end
$$;

create or replace function _gc_when(t timestamptz) returns text
language sql stable security definer set search_path = public as $$
  select case when t is null then null else to_char(t at time zone _tz(), 'FMMon FMDD, YYYY, FMHH12:MI AM') end
$$;

create or replace function _gc_time(t time) returns text
language sql immutable set search_path = public as $$
  select case when t is null then 'Hour not set' else to_char(t, 'FMHH12:MI AM') end
$$;

create or replace function _gc_money(n numeric) returns text
language sql immutable set search_path = public as $$
  select case when n is null then null
              when n = trunc(n) then to_char(n, 'FM$999,999,999,990')
              else to_char(n, 'FM$999,999,999,990.00') end
$$;

-- "3 items", "1 item"
create or replace function _gc_n(n numeric, one text, many text) returns text
language sql immutable set search_path = public as $$
  select coalesce(n, 0)::bigint::text || ' ' || case when coalesce(n, 0) = 1 then one else many end
$$;

-- In 9 days, today, 3 days ago.
create or replace function _gc_in(n int) returns text
language sql immutable set search_path = public as $$
  select case when n is null then null when n < 0 then _gc_n(-n, 'day', 'days') || ' ago' when n = 0 then 'today'
              when n = 1 then 'tomorrow' else 'in ' || n || ' days' end
$$;

-- 3725 -> 1:02:05, 65 -> 1:05 (app/captions.js clock)
create or replace function _gc_clock(s numeric) returns text
language sql immutable set search_path = public as $$
  select case when s is null then null
              when floor(s) >= 3600 then (floor(s) / 3600)::int || ':' || lpad(((floor(s)::int % 3600) / 60)::text, 2, '0') || ':' || lpad((floor(s)::int % 60)::text, 2, '0')
              else (floor(s)::int / 60) || ':' || lpad((floor(s)::int % 60)::text, 2, '0') end
$$;

-- A list of {key: value, label: name} as choices {value, label}.
create or replace function _gc_opts(a jsonb, vk text default 'value', lk text default 'label') returns jsonb
language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', x ->> vk, 'label', x ->> lk) order by o), '[]')
    from jsonb_array_elements(coalesce(a, '[]')) with ordinality y(x, o)
$$;

-- Plain words as choices.
create or replace function _gc_words(a text[]) returns jsonb
language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', w, 'label', w) order by o), '[]') from unnest(a) with ordinality y(w, o)
$$;

-- Drops the keys whose value is null, at the top level only: an action's own arguments keep their nulls (p_id: null
-- is a new record).
create or replace function _gc_strip(j jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select coalesce((select jsonb_object_agg(k, v) from jsonb_each(j) e(k, v) where jsonb_typeof(v) <> 'null'), '{}')
$$;

-- One field of a form: what the person answers, and where the answer goes (arg, a dotted path into the call's
-- arguments; as, how it is sent; blank, what a blank answer sends: null, an empty word or nothing at all).
create or replace function _gc_f(p_name text, p_label text, p_kind text default 'text', p_required boolean default false,
                                 p_value text default null, p_extra jsonb default '{}') returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_strip_nulls(jsonb_build_object('name', p_name, 'label', p_label, 'kind', p_kind, 'required', p_required,
                                              'value', p_value, 'arg', p_name)) || coalesce(p_extra, '{}')
$$;

-- One step: its button, the website's function for it, what it is given, and its form.
create or replace function _gc_a(p_id text, p_label text, p_call text, p_args jsonb default '{}', p_fields jsonb default '[]',
                                 p_extra jsonb default '{}') returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('id', p_id, 'label', p_label, 'call', p_call, 'args', coalesce(p_args, '{}'),
                            'fields', coalesce(p_fields, '[]')) || _gc_strip(coalesce(p_extra, '{}'))
$$;

create or replace function _gc_tile(p_label text, p_value text, p_tone text default null, p_detail text default null,
                                    p_open jsonb default null) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_strip_nulls(jsonb_build_object('label', p_label, 'value', coalesce(p_value, '0'), 'tone', nullif(p_tone, ''),
                                              'detail', p_detail, 'open', p_open))
$$;

-- A section of rows.
create or replace function _gc_sec(p_title text, p_rows jsonb, p_empty text default 'Nothing here.', p_extra jsonb default '{}') returns jsonb
language sql immutable set search_path = public as $$
  select _gc_strip(jsonb_build_object('title', p_title, 'rows', coalesce(p_rows, '[]'), 'empty', p_empty) || coalesce(p_extra, '{}'))
$$;

-- A row: drops what is empty.
create or replace function _gc_row(p_row jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select _gc_strip(p_row
           || case when jsonb_typeof(p_row -> 'facts') = 'array'
                   then jsonb_build_object('facts', (select coalesce(jsonb_agg(f order by o), '[]') from jsonb_array_elements(p_row -> 'facts') with ordinality y(f, o)
                                                      where nullif(f ->> 1, '') is not null))
                   else '{}' end)
$$;

-- A website link inside the Board stack (closed-sessions, agendas?m=..., policies?p=...) as the phone screen it opens.
create or replace function _gc_link(p_link text) returns jsonb
language sql immutable set search_path = public as $$
  with s as (select split_part(coalesce(p_link, ''), '?', 1) v, split_part(coalesce(p_link, ''), '?', 2) q)
  select case when v = '' then null else jsonb_strip_nulls(jsonb_build_object(
      'screen', case v when 'command-center' then 'Command center' when 'workspace' then 'Workspace' when 'meeting-briefing' then 'Meeting briefing'
                       when 'agendas' then 'Agendas' when 'meetings' then 'Meetings' when 'directives' then 'Directives' when 'policies' then 'Policies'
                       when 'recordings' then 'Recordings' when 'closed-sessions' then 'Closed sessions' when 'packets' then 'Packets'
                       when 'trustee-questions' then 'Trustee questions' when 'training' then 'Training' when 'public-page' then 'Public page'
                       when 'law-changes' then 'Law changes' when 'policy-audit' then 'Policy audit' when 'calendar' then 'Calendar' else null end,
      'ref', nullif(substring(q from '^[a-z]=([0-9a-f-]{36})'), ''))) end
    from s
$$;

-- Who a message goes to, in the website's words (app/pages/comms.js).
create or replace function _gc_audience(p_kind text, p_ref text) returns text
language sql immutable set search_path = public as $$
  select case p_kind when 'staff_all' then 'All staff' when 'staff_department' then 'A department''s staff'
                     when 'staff_campus' then 'A campus''s staff' when 'guardians_campus' then 'A campus''s families'
                     when 'guardians_class' then 'A class''s families' when 'guardians_student' then 'One student''s family'
                     else coalesce(p_kind, '') end || coalesce(' (' || nullif(p_ref, '') || ')', '')
$$;

create or replace function _gc_kinds() returns jsonb
language sql immutable set search_path = public as $$
  select '[{"value": "staff_all", "label": "All staff"}, {"value": "staff_department", "label": "A department''s staff"},
           {"value": "staff_campus", "label": "A campus''s staff"}, {"value": "guardians_campus", "label": "A campus''s families"},
           {"value": "guardians_class", "label": "A class''s families"}, {"value": "guardians_student", "label": "One student''s family"}]'::jsonb
$$;

revoke all on function _gc_day(date), _gc_when(timestamptz), _gc_time(time), _gc_money(numeric), _gc_n(numeric, text, text), _gc_in(int),
  _gc_clock(numeric), _gc_opts(jsonb, text, text), _gc_words(text[]), _gc_f(text, text, text, boolean, text, jsonb),
  _gc_a(text, text, text, jsonb, jsonb, jsonb), _gc_tile(text, text, text, text, jsonb), _gc_sec(text, jsonb, text, jsonb), _gc_row(jsonb),
  _gc_link(text), _gc_audience(text, text), _gc_kinds(), _gc_strip(jsonb) from public, anon, authenticated;

-- ================================================================================================ Board: agenda items
-- What the Board is asked to do, in the website's words.
create or replace function _gc_item_type(t text) returns text
language sql immutable set search_path = public as $$
  select case t when 'approval' then 'Board approval' when 'consent' then 'Consent agenda' when 'discussion' then 'Discussion'
                when 'information' then 'Information' when 'acknowledgment' then 'Acknowledgment' when 'closed' then 'Closed session' else t end
$$;

-- The website's item form (app/pages/governance.js itemFields), each answer going into save_agenda_item's p_fields.
create or replace function _gc_item_fields(i jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_array(
    _gc_f('title', 'Title', 'text', true, i ->> 'title', '{"arg": "p_fields.title", "blank": "empty"}'),
    _gc_f('action_type', 'What the Board is asked to do', 'choice', true, coalesce(i ->> 'action_type', 'approval'),
          jsonb_build_object('arg', 'p_fields.action_type', 'options',
            _gc_opts('[{"value": "approval", "label": "Board approval"}, {"value": "consent", "label": "Consent agenda"},
                       {"value": "discussion", "label": "Discussion"}, {"value": "information", "label": "Information"},
                       {"value": "acknowledgment", "label": "Acknowledgment"}, {"value": "closed", "label": "Closed session"}]'))),
    _gc_f('department', 'Department', 'text', false, i ->> 'department', '{"arg": "p_fields.department", "blank": "empty"}'),
    _gc_f('summary', 'Summary', 'long', false, i ->> 'summary', '{"arg": "p_fields.summary", "blank": "empty"}'),
    _gc_f('recommendation', 'Recommended Board action', 'long', false, i ->> 'recommendation',
          '{"arg": "p_fields.recommendation", "blank": "empty", "help": "For an approval or consent item. Say exactly what the Board is asked to approve."}'),
    _gc_f('amount', 'Amount ($)', 'number', false, i ->> 'amount', '{"arg": "p_fields.amount", "as": "number"}'),
    _gc_f('funding_source', 'Funding source', 'text', false, i ->> 'funding_source', '{"arg": "p_fields.funding_source", "blank": "empty"}'),
    _gc_f('procurement_method', 'Procurement method', 'text', false, i ->> 'procurement_method', '{"arg": "p_fields.procurement_method", "blank": "empty"}'),
    _gc_f('policy_refs', 'Policy references', 'text', false, i ->> 'policy_refs', '{"arg": "p_fields.policy_refs", "blank": "empty", "help": "For example CH(LOCAL)."}'),
    _gc_f('needs_legal_review', 'Legal review', 'choice', true, case when (i ->> 'needs_legal_review')::boolean then 'true' else 'false' end,
          jsonb_build_object('arg', 'p_fields.needs_legal_review', 'as', 'bool', 'options',
            '[{"value": "false", "label": "Not needed"}, {"value": "true", "label": "Needs legal review before it is ready"}]'::jsonb)),
    _gc_f('background', 'Background', 'long', false, i ->> 'background', '{"arg": "p_fields.background", "blank": "empty"}'))
$$;

-- Where an item can be placed: each section of the meeting on screen, then the other planned meetings (their usual
-- section for the kind of item). A blank answer takes it off the agenda, as on the website.
create or replace function _gc_item_places(meetings jsonb, cur jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(o order by n), '[]') from (
    select 1 n, s.ord, jsonb_build_object('value', (cur ->> 'id') || '|' || (s.x ->> 'id'),
                                   'label', _gc_day((cur ->> 'date')::date) || ' · ' || (cur ->> 'kind') || ' · ' || (s.x ->> 'title')) o
      from jsonb_array_elements(case when cur ->> 'status' = 'Planned' then cur -> 'sections' else '[]' end) with ordinality s(x, ord)
    union all
    select 2, m.ord, jsonb_build_object('value', (m.x ->> 'id') || '|', 'label', _gc_day((m.x ->> 'date')::date) || ' · ' || (m.x ->> 'kind')
                                          || case when (m.x ->> 'id') = (cur ->> 'id') then ' · the usual section' else '' end)
      from jsonb_array_elements(coalesce(meetings, '[]')) with ordinality m(x, ord)
     where coalesce(m.x ->> 'status', 'Planned') = 'Planned'
    order by 1, 2) z
$$;

-- One agenda item as a row, with the website's buttons for it (itemCard and wireItems).
create or replace function _gc_item(i jsonb, o jsonb, locked boolean, meetings jsonb, cur jsonb default null) returns jsonb
language plpgsql immutable set search_path = public as $$
declare acts jsonb := '[]'; r jsonb := i -> 'readiness'; src text;
begin
  src := case i ->> 'source_kind' when 'change_order' then 'From Capital Projects' when 'solicitation' then 'From Purchasing'
                                  when 'requisition' then 'From Purchasing' when 'budget_amendment' then 'From Finance' end;
  if coalesce((o ->> 'can_prepare')::boolean, false) and not locked then
    acts := acts || _gc_a('edit', 'Edit', 'save_agenda_item', jsonb_build_object('p_id', i ->> 'id'), _gc_item_fields(i),
              jsonb_build_object('title', 'Edit the item', 'submit', 'Save', 'done', 'Saved.',
                'intro', case when coalesce((i ->> 'legal_reviewed')::boolean, false) or coalesce((i ->> 'exec_reviewed')::boolean, false)
                              then 'Changing the summary, the recommendation or the amount clears the reviews already recorded: they were of the item as it was.' end))
            || _gc_a('attach', 'Attach a document', 'attach_item_document', jsonb_build_object('p_item', i ->> 'id'), '[]',
                     '{"kind": "attach", "document_kind": "board_item", "done": "Attached."}');
  end if;
  if not locked and coalesce((o ->> 'can_legal')::boolean, false) and coalesce((i ->> 'needs_legal_review')::boolean, false)
     and not coalesce((i ->> 'legal_reviewed')::boolean, false) and not coalesce((i ->> 'mine')::boolean, false) then
    acts := acts || _gc_a('legal', 'Record legal review', 'record_item_review', jsonb_build_object('p_item', i ->> 'id', 'p_kind', 'legal'),
              jsonb_build_array(_gc_f('note', 'Who reviewed it and what they concluded', 'long', true, null, '{"arg": "p_note"}')),
              '{"submit": "Record", "done": "Recorded.", "intro": "K12 Stack records that a review happened. It does not perform one."}');
  end if;
  if not locked and coalesce((o ->> 'can_exec')::boolean, false) and not coalesce((i ->> 'exec_reviewed')::boolean, false)
     and not coalesce((i ->> 'mine')::boolean, false) and i ->> 'action_type' in ('approval', 'consent') then
    acts := acts || _gc_a('exec', 'Record executive review', 'record_item_review', jsonb_build_object('p_item', i ->> 'id', 'p_kind', 'executive'),
              '[]', '{"done": "Executive review recorded."}');
  end if;
  if not locked and coalesce((o ->> 'can_prepare')::boolean, false) and i ->> 'status' <> 'Ready' and (r ->> 'score')::numeric = 100 then
    acts := acts || _gc_a('ready', 'Mark ready', 'mark_item_ready', jsonb_build_object('p_item', i ->> 'id'), '[]', '{"done": "Ready.", "style": "primary"}');
  end if;
  if not locked and coalesce((o ->> 'can_build')::boolean, false) then
    acts := acts || _gc_a('move', case when i ->> 'meeting' is null then 'Place on a meeting' else 'Move' end, 'place_agenda_item',
              jsonb_build_object('p_item', i ->> 'id'),
              jsonb_build_array(_gc_f('where', 'Where it goes', 'choice', false,
                case when i ->> 'meeting' is not null then (i ->> 'meeting') || '|' || coalesce(i ->> 'section', '')
                     when cur is not null and cur ->> 'status' = 'Planned' then (cur ->> 'id') || '|' end,
                jsonb_build_object('arg', 'p_meeting,p_section', 'as', 'pair', 'none', 'Take it off the agenda',
                                   'options', _gc_item_places(meetings, cur)))),
              '{"submit": "Save", "done": "Saved."}');
    if i ->> 'meeting' is null then
      acts := acts || _gc_a('withdraw', 'Not for the Board', 'withdraw_agenda_item', jsonb_build_object('p_item', i ->> 'id'),
                jsonb_build_array(_gc_f('note', 'Why', 'long', true, null, '{"arg": "p_note"}')), '{"submit": "Withdraw", "done": "Withdrawn."}');
    end if;
  end if;
  return _gc_row(jsonb_build_object(
    'id', i ->> 'id', 'title', i ->> 'title',
    'detail', nullif(concat_ws(' · ', _gc_item_type(i ->> 'action_type'), i ->> 'department', _gc_money((i ->> 'amount')::numeric),
                               src || coalesce(' (' || (i ->> 'source_ref') || ')', '')), ''),
    'status', case when i ->> 'status' = 'Ready' then 'Ready' else format('%s of %s checks', r ->> 'passed', r ->> 'checks') end,
    'tone', case when i ->> 'status' = 'Ready' then 'ok' when (r ->> 'score')::numeric >= 70 then 'warn' else 'bad' end,
    'facts', jsonb_build_array(
       jsonb_build_array('Why it is here', i ->> 'basis'),
       jsonb_build_array('Missing', case when i ->> 'status' <> 'Ready' and jsonb_array_length(coalesce(r -> 'missing', '[]')) > 0
                                         then (select string_agg(x, '; ') from jsonb_array_elements_text(r -> 'missing') x) || '.' end),
       jsonb_build_array('Summary', i ->> 'summary'),
       jsonb_build_array('Recommended Board action', i ->> 'recommendation'),
       jsonb_build_array('Amount', _gc_money((i ->> 'amount')::numeric)),
       jsonb_build_array('Funding source', i ->> 'funding_source'),
       jsonb_build_array('Procurement method', i ->> 'procurement_method'),
       jsonb_build_array('Policy references', i ->> 'policy_refs'),
       jsonb_build_array('Legal review', case when coalesce((i ->> 'legal_reviewed')::boolean, false) then 'Recorded' || coalesce(': ' || (i ->> 'legal_note'), '')
                                              when coalesce((i ->> 'needs_legal_review')::boolean, false) then 'Waiting' end),
       jsonb_build_array('Executive review', case when coalesce((i ->> 'exec_reviewed')::boolean, false) then 'Recorded' end),
       jsonb_build_array('Background', i ->> 'background'),
       jsonb_build_array('Sample', case when coalesce((i ->> 'sample')::boolean, false) then 'Sample data' end)),
    'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', d ->> 'title', 'detail', 'Paper')), '[]') from jsonb_array_elements(coalesce(i -> 'documents', '[]')) d),
    'actions', acts));
end $$;

revoke all on function _gc_item_type(text), _gc_item_fields(jsonb), _gc_item_places(jsonb, jsonb), _gc_item(jsonb, jsonb, boolean, jsonb, jsonb)
  from public, anon, authenticated;

-- The website's obligation form (obligationForm): x is the obligation being changed, or null for a new one; adopt is
-- a requirement being put on the calendar.
create or replace function _gc_obligation_action(x jsonb, meetings jsonb, people jsonb, adopt jsonb default null) returns jsonb
language sql immutable set search_path = public as $$
  select _gc_a(case when x is null then 'obligation' else 'obligation-' || (x ->> 'id') end,
               case when adopt is not null then 'Put on the calendar' when x is null then 'Add an obligation' else 'Edit' end,
               'save_obligation',
               jsonb_build_object('p_id', x ->> 'id', 'p_fields', case when adopt is not null then jsonb_build_object('requirement', adopt ->> 'key') else '{}'::jsonb end),
               jsonb_build_array(
                 _gc_f('title', 'What must happen', 'text', true, coalesce(x ->> 'title', adopt ->> 'title'), '{"arg": "p_fields.title"}'),
                 _gc_f('category', 'Category', 'choice', true, coalesce(x ->> 'category', 'Other'),
                       jsonb_build_object('arg', 'p_fields.category', 'options', _gc_words(array['Budget and tax rate', 'Finance and audit', 'Investments',
                         'Purchasing and contracts', 'Bond and construction', 'Policy', 'Board training', 'Superintendent evaluation', 'Plans and reports',
                         'Elections', 'Other']))),
                 _gc_f('due_on', 'Due', 'date', false, x ->> 'due_on', '{"arg": "p_fields.due_on", "blank": "empty"}'))
               || case when jsonb_array_length(coalesce(people, '[]')) > 0 then jsonb_build_array(
                    _gc_f('responsible', 'Owner', 'choice', false, x ->> 'responsible_id',
                          jsonb_build_object('arg', 'p_fields.responsible', 'blank', 'empty', 'none', 'No one yet', 'list', 'people'))) else '[]'::jsonb end
               || jsonb_build_array(
                 _gc_f('department', 'Department', 'text', false, x ->> 'department', '{"arg": "p_fields.department", "blank": "empty"}'),
                 _gc_f('target_meeting', 'Board meeting', 'choice', false, x ->> 'target_meeting',
                       jsonb_build_object('arg', 'p_fields.target_meeting', 'blank', 'empty', 'none', 'Not decided', 'options',
                         (select coalesce(jsonb_agg(jsonb_build_object('value', m ->> 'id', 'label', _gc_day((m ->> 'date')::date) || ' · ' || (m ->> 'kind')) order by m ->> 'date'), '[]')
                            from jsonb_array_elements(coalesce(meetings, '[]')) m where coalesce(m ->> 'status', '') <> 'Held'))),
                 _gc_f('repeats_months', 'Repeats every (months)', 'number', false,
                       coalesce(x ->> 'repeats_months', case when adopt ->> 'recurrence' = 'yearly' then '12' end), '{"arg": "p_fields.repeats_months", "blank": "empty"}'),
                 _gc_f('note', 'Note', 'long', false, x ->> 'note', '{"arg": "p_fields.note", "blank": "empty"}')),
               jsonb_build_object('title', case when x is null then 'Add an obligation' else 'Edit the obligation' end, 'submit', 'Save', 'done', 'Saved.',
                 'intro', case when coalesce(x ->> 'requirement_status', adopt ->> 'status') is not null
                                    and coalesce(x ->> 'requirement_status', adopt ->> 'status') <> 'VERIFIED'
                               then 'The law behind this has not been read for K12 Stack. The date is the district''s own; confirm the requirement with counsel.' end))
$$;
revoke all on function _gc_obligation_action(jsonb, jsonb, jsonb, jsonb) from public, anon, authenticated;

-- ================================================================================================ Board: Command center
create or replace function _gc_g_command() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := governance_command_center(); n jsonb; w jsonb; tiles jsonb := '[]'; secs jsonb := '[]'; acts jsonb := '[]';
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  n := o -> 'next_meeting'; w := coalesce(o -> 'windows', '{}');
  if n is not null then
    tiles := tiles || jsonb_build_array(
      _gc_tile('Next meeting', (n ->> 'kind') || ', ' || _gc_day((n ->> 'date')::date), null,
               concat_ws(' · ', case when (n ->> 'days_away')::int = 0 then 'Today' else 'I' || substr(_gc_in((n ->> 'days_away')::int), 2) end,
                         _gc_time((n ->> 'starts_at')::time), coalesce(n ->> 'place', 'Place not set')),
               jsonb_build_object('screen', 'Agendas', 'ref', n ->> 'id')),
      _gc_tile('Items ready', format('%s of %s', n ->> 'ready', n ->> 'items'), case when n ->> 'ready' = n ->> 'items' then 'ok' else 'warn' end,
               concat_ws(' · ', (n ->> 'awaiting_documents') || ' awaiting documents', (n ->> 'awaiting_legal') || ' awaiting legal review',
                         (n ->> 'awaiting_finance') || ' awaiting financial detail', (n ->> 'awaiting_executive') || ' awaiting executive review'),
               jsonb_build_object('screen', 'Agendas', 'ref', n ->> 'id')),
      _gc_tile('Posting', case when n ->> 'status' = 'Posted' then 'Agenda published'
                               when (n ->> 'days_to_post')::int < 0 then 'Past the posting deadline'
                               else 'Post by ' || _gc_day((n ->> 'post_by')::date) end,
               case when n ->> 'status' = 'Posted' then case when (n ->> 'bulletin_posted')::boolean then 'ok' else 'warn' end
                    when (n ->> 'days_to_post')::int < 0 then 'bad' when (n ->> 'days_to_post')::int <= 3 then 'warn' end,
               case when n ->> 'status' = 'Posted' then case when (n ->> 'bulletin_posted')::boolean then 'On the bulletin board.' else 'Bulletin board not confirmed.' end
                    else 'Three business days before the meeting, Tex. Gov''t Code §551.043.' end));
  end if;
  tiles := tiles || jsonb_build_array(
    _gc_tile('Overdue', coalesce(w ->> 'overdue', '0'), case when coalesce((w ->> 'overdue')::int, 0) > 0 then 'bad' else 'ok' end, null, '{"screen": "Calendar"}'),
    _gc_tile('Next 30 days', coalesce(w ->> 'd30', '0'), null, null, '{"screen": "Calendar"}'),
    _gc_tile('31 to 60 days', coalesce(w ->> 'd60', '0'), null, null, '{"screen": "Calendar"}'),
    _gc_tile('61 to 90 days', coalesce(w ->> 'd90', '0'), null, null, '{"screen": "Calendar"}'),
    _gc_tile('91 to 180 days', coalesce(w ->> 'd180', '0'), null, null, '{"screen": "Calendar"}'),
    _gc_tile('In the pipeline', jsonb_array_length(coalesce(o -> 'pipeline', '[]'))::text,
             case when jsonb_array_length(coalesce(o -> 'pipeline', '[]')) > 0 then 'warn' else 'ok' end, 'proposed, on no agenda yet', '{"screen": "Agendas"}'))
    || case when o -> 'recordings' is not null then jsonb_build_array(
         _gc_tile('Closed meetings, no record', o -> 'recordings' ->> 'closed_missing', case when (o -> 'recordings' ->> 'closed_missing')::int > 0 then 'bad' else 'ok' end,
                  'a record is required by law', '{"screen": "Closed sessions"}')) else '[]' end
    || case when coalesce((o -> 'recordings' ->> 'archive_late')::int, 0) > 0 then jsonb_build_array(
         _gc_tile('Recordings late online', o -> 'recordings' ->> 'archive_late', 'bad', 'not within seven days', '{"screen": "Recordings"}')) else '[]' end
    || case when o -> 'directives' is not null then jsonb_build_array(
         _gc_tile('Open directives', o -> 'directives' ->> 'open', case when (o -> 'directives' ->> 'overdue')::int > 0 then 'bad' end,
                  format('%s overdue · %s with no owner', o -> 'directives' ->> 'overdue', o -> 'directives' ->> 'no_owner'), '{"screen": "Directives"}')) else '[]' end;
  if n is not null and n ->> 'status' <> 'Posted' and jsonb_array_length(coalesce(n -> 'blockers', '[]')) > 0 then
    secs := secs || _gc_sec('Before the next agenda can be published',
      (select jsonb_agg(_gc_row(jsonb_build_object('id', 'blocker-' || k, 'title', b, 'tone', 'warn', 'open', jsonb_build_object('screen', 'Agendas', 'ref', n ->> 'id'))) order by k)
         from jsonb_array_elements_text(n -> 'blockers') with ordinality y(b, k)));
  end if;
  secs := secs || _gc_sec('Needs attention',
    (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'attention-' || k, 'title', a ->> 'title', 'detail', a ->> 'why', 'status', a ->> 'kind',
              'tone', case when (a ->> 'rank')::int <= 2 then 'bad' when (a ->> 'rank')::int <= 4 then 'warn' end, 'open', _gc_link(a ->> 'link'))) order by k), '[]')
       from jsonb_array_elements(coalesce(o -> 'attention', '[]')) with ordinality y(a, k)),
    'Nothing needs attention.', '{"footer": "Each line is a rule that fired on a record. Open it to see the record."}');
  secs := secs || _gc_sec('Purchasing and operations to the Board',
    (select coalesce(jsonb_agg(_gc_item(i, o || '{"can_legal": false, "can_exec": false}', false, o -> 'meetings') order by k), '[]')
       from jsonb_array_elements(coalesce(o -> 'pipeline', '[]')) with ordinality y(i, k)),
    'Nothing is waiting. Items appear here when a purchase, award, change order or budget amendment may need the Board.',
    '{"footer": "Another stack announced each of these, and a rule decided the Board may be needed. None is on an agenda until a person places it."}');
  secs := secs || _gc_sec('The next 180 days',
    (select coalesce(jsonb_agg(r order by d, t), '[]') from (
       select (m ->> 'date')::date d, 0 t, _gc_row(jsonb_build_object('id', 'meeting-' || (m ->> 'id'), 'title', (m ->> 'kind') || ' meeting, ' || _gc_day((m ->> 'date')::date),
                'detail', _gc_n((m ->> 'items')::int, 'item', 'items'), 'status', m ->> 'status', 'tone', case when m ->> 'status' = 'Posted' then 'ok' end,
                'open', jsonb_build_object('screen', 'Agendas', 'ref', m ->> 'id'))) r
         from jsonb_array_elements(coalesce(o -> 'meetings', '[]')) m where (m ->> 'date')::date >= (now() at time zone _tz())::date
       union all
       select (x ->> 'due_on')::date, 1, _gc_row(jsonb_build_object('id', 'obligation-' || (x ->> 'id'), 'title', x ->> 'title',
                'detail', concat_ws(' · ', 'Due ' || _gc_day((x ->> 'due_on')::date), coalesce(x ->> 'responsible', 'No owner'), x ->> 'authority'),
                'status', case when (x ->> 'days')::int < 0 then 'Overdue' when x ->> 'responsible' is null then 'No owner' else x ->> 'status' end,
                'tone', case when (x ->> 'days')::int < 0 then 'bad' when x ->> 'responsible' is null then 'warn' end, 'open', '{"screen": "Calendar"}'::jsonb))
         from jsonb_array_elements(coalesce(o -> 'obligations', '[]')) x where x ->> 'due_on' is not null) z),
    'No meeting or obligation in the next 180 days.');
  secs := secs || _gc_sec('Requirements', '[]', null, jsonb_build_object('text',
    format('%s legal requirements are read from their source and enforced. %s more are listed for legal review; the district dates those itself. This is not legal advice. The system flags; counsel decides.',
           coalesce(o -> 'requirements' ->> 'verified', '0'), coalesce(o -> 'requirements' ->> 'for_review', '0'))));
  if coalesce((o ->> 'can_prepare')::boolean, false) then
    acts := jsonb_build_array(
      _gc_a('item', 'Draft an agenda item', 'save_agenda_item', '{"p_id": null}', _gc_item_fields('{}'),
            '{"title": "Draft an agenda item", "submit": "Save", "done": "Drafted. It is on no agenda yet.", "style": "primary"}'),
      _gc_obligation_action(null, o -> 'meetings', '[]'));
  end if;
  return jsonb_build_object('title', 'Governance command center',
    'intro', 'What needs attention before the next Board meeting and over the next 180 days.'
             || case when coalesce((o ->> 'sample')::boolean, false) then ' Sample data.' else '' end
             || case when n is null then ' No Board meeting is planned.' else '' end,
    'tiles', tiles, 'actions', acts, 'sections', secs);
end $$;

-- ================================================================================================ Board: Agendas
create or replace function _gc_g_agendas(p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; m jsonb; locked boolean; secs jsonb := '[]'; acts jsonb := '[]'; tiles jsonb := '[]'; planned jsonb; s jsonb; sacts jsonb;
begin
  o := governance_agendas(case when p_ref ~ '^[0-9a-f-]{36}$' then p_ref::uuid end);
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  m := o -> 'meeting'; locked := m is not null and m ->> 'status' <> 'Planned';
  planned := (select coalesce(jsonb_agg(x), '[]') from jsonb_array_elements(coalesce(o -> 'meetings', '[]')) x where x ->> 'status' = 'Planned');
  if coalesce((o ->> 'can_build')::boolean, false) then
    acts := acts || _gc_a('plan', 'Plan a meeting', 'save_board_meeting', '{"p_id": null}', jsonb_build_array(
      _gc_f('kind', 'Kind', 'choice', true, 'Regular', jsonb_build_object('arg', 'p_kind', 'options', _gc_words(array['Regular', 'Special', 'Workshop', 'Public hearing', 'Emergency']))),
      _gc_f('date', 'Date', 'date', true, null, '{"arg": "p_date"}'),
      _gc_f('time', 'Hour', 'time', false, null, '{"arg": "p_starts_at"}'),
      _gc_f('place', 'Place', 'text', false, null, '{"arg": "p_place"}'),
      _gc_f('why', 'For an emergency meeting: the emergency', 'long', false, null, '{"arg": "p_emergency_reason"}')),
      '{"submit": "Save", "done": "Saved.", "intro": "A notice states the date, hour, place and subject of the meeting (Tex. Gov''t Code §551.041)."}');
  end if;
  if m is not null then
    tiles := jsonb_build_array(
      _gc_tile('Meeting', (m ->> 'kind') || ', ' || _gc_day((m ->> 'date')::date), null, concat_ws(' · ', _gc_time((m ->> 'starts_at')::time), coalesce(m ->> 'place', 'Place not set'))),
      _gc_tile('Status', m ->> 'status' || case when coalesce((m ->> 'version')::int, 0) > 0 then ', version ' || (m ->> 'version') else '' end,
               case when m ->> 'status' = 'Posted' then 'ok' end),
      case when locked then _gc_tile('Posted', 'Published ' || coalesce(_gc_when((m ->> 'published_at')::timestamptz), ''),
                case when m ->> 'bulletin_posted_at' is null then 'warn' else 'ok' end,
                concat_ws(' ', coalesce(m ->> 'published_by', ''), 'Bulletin board: ' || coalesce('confirmed ' || _gc_when((m ->> 'bulletin_posted_at')::timestamptz), 'not confirmed') || '.',
                          'Website: ' || coalesce('confirmed ' || _gc_when((m ->> 'website_posted_at')::timestamptz), 'not confirmed') || '.'))
           else _gc_tile('Post by', case when (m ->> 'days_to_post')::int < 0 then 'Past the posting deadline' else _gc_day((m ->> 'post_by')::date) end,
                case when (m ->> 'days_to_post')::int < 0 then 'bad' end,
                'So the notice is up for three business days before the meeting (Tex. Gov''t Code §551.043). How those days are counted is for the district''s counsel.') end);
    if m ->> 'emergency_reason' is not null then tiles := tiles || _gc_tile('Emergency', m ->> 'emergency_reason', 'warn'); end if;
    if coalesce((o ->> 'can_build')::boolean, false) and not locked then
      acts := acts || _gc_a('change', 'Change date, hour or place', 'save_board_meeting', jsonb_build_object('p_id', m ->> 'id'), jsonb_build_array(
        _gc_f('kind', 'Kind', 'choice', true, m ->> 'kind', jsonb_build_object('arg', 'p_kind', 'options', _gc_words(array['Regular', 'Special', 'Workshop', 'Public hearing', 'Emergency']))),
        _gc_f('date', 'Date', 'date', true, m ->> 'date', '{"arg": "p_date"}'),
        _gc_f('time', 'Hour', 'time', false, left(m ->> 'starts_at', 5), '{"arg": "p_starts_at"}'),
        _gc_f('place', 'Place', 'text', false, m ->> 'place', '{"arg": "p_place"}'),
        _gc_f('why', 'For an emergency meeting: the emergency', 'long', false, m ->> 'emergency_reason', '{"arg": "p_emergency_reason"}')),
        '{"title": "Change the meeting", "submit": "Save", "done": "Saved.", "intro": "A notice states the date, hour, place and subject of the meeting (Tex. Gov''t Code §551.041)."}')
        || _gc_a('section', 'Add a section', 'save_agenda_section', jsonb_build_object('p_meeting', m ->> 'id'), jsonb_build_array(
        _gc_f('kind', 'Kind', 'choice', true, 'action', jsonb_build_object('arg', 'p_kind', 'options', '[{"value": "public hearing", "label": "Public hearing"},
               {"value": "closed", "label": "Closed session"}, {"value": "action", "label": "Action items"}, {"value": "discussion", "label": "Discussion"},
               {"value": "information", "label": "Information"}]'::jsonb)),
        _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'),
        _gc_f('under', 'For a closed session: the section of chapter 551 it is held under', 'text', false, null,
              '{"arg": "p_closed_under", "help": "A person names it. K12 Stack does not choose one; which section applies is a legal judgment."}')),
        '{"submit": "Add", "done": "Section added."}');
    end if;
    if coalesce((o ->> 'can_publish')::boolean, false) and not locked then
      acts := acts || _gc_a('publish', 'Publish the agenda', 'publish_agenda', jsonb_build_object('p_meeting', m ->> 'id'),
        jsonb_build_array(_gc_f('note', 'Note for the record', 'text', false, null, '{"arg": "p_note"}')),
        jsonb_build_object('submit', 'Publish', 'style', 'primary', 'done', 'Version {version} published. {next}',
          'confirm', format('You are publishing the agenda for %s in your name. It is then fixed; a change needs it reopened and a new notice. Posting on the bulletin board and the website is still yours to do and confirm.', _gc_day((m ->> 'date')::date)),
          'disabled', case when jsonb_array_length(coalesce(m -> 'blockers', '[]')) > 0 then 'See what stands in the way below.' end));
    end if;
    if coalesce((o ->> 'can_build')::boolean, false) and m ->> 'status' = 'Posted' then
      if m ->> 'bulletin_posted_at' is null then
        acts := acts || _gc_a('bulletin', 'Confirm it is on the bulletin board', 'confirm_posting', jsonb_build_object('p_meeting', m ->> 'id', 'p_where', 'bulletin'), '[]', '{"done": "Recorded."}');
      end if;
      if m ->> 'website_posted_at' is null then
        acts := acts || _gc_a('website', 'Confirm it is on the website', 'confirm_posting', jsonb_build_object('p_meeting', m ->> 'id', 'p_where', 'website'), '[]', '{"done": "Recorded."}');
      end if;
    end if;
    if coalesce((o ->> 'can_publish')::boolean, false) and m ->> 'status' = 'Posted' then
      acts := acts || _gc_a('reopen', 'Reopen to change it', 'reopen_agenda', jsonb_build_object('p_meeting', m ->> 'id'),
        jsonb_build_array(_gc_f('why', 'Why it is being changed', 'long', true, null, '{"arg": "p_reason"}')),
        '{"submit": "Reopen", "done": "{note}", "intro": "The published version stays on the record. A changed agenda needs a new notice."}');
    end if;
    if not locked and jsonb_array_length(coalesce(m -> 'blockers', '[]')) > 0 then
      secs := secs || _gc_sec('Before this can be published',
        (select jsonb_agg(_gc_row(jsonb_build_object('id', 'blocker-' || k, 'title', b, 'tone', 'warn')) order by k) from jsonb_array_elements_text(m -> 'blockers') with ordinality y(b, k)));
    end if;
    for s in select x from jsonb_array_elements(coalesce(m -> 'sections', '[]')) x loop
      sacts := '[]';
      if s ->> 'kind' = 'closed' and coalesce((o ->> 'can_build')::boolean, false) and not locked then
        sacts := jsonb_build_array(_gc_a('under-' || (s ->> 'id'), 'Name the section it is held under', 'save_agenda_section',
          jsonb_build_object('p_meeting', m ->> 'id', 'p_kind', 'closed', 'p_title', s ->> 'title', 'p_id', s ->> 'id'),
          jsonb_build_array(_gc_f('under', 'Section or sections of chapter 551', 'text', true, s ->> 'closed_under',
                                  '{"arg": "p_closed_under", "help": "For example 551.074. Confirm with counsel which section applies."}')),
          '{"submit": "Save", "done": "Saved.", "intro": "Before a closed meeting the presiding officer announces it and identifies the section it is held under (Tex. Gov''t Code §551.101)."}'));
      end if;
      secs := secs || _gc_sec(s ->> 'title' || case when s ->> 'kind' = 'closed' then coalesce(', closed under ' || (s ->> 'closed_under'), ', closed: section not named') else '' end,
        (select coalesce(jsonb_agg(_gc_item(i, o, locked, planned, m) order by k), '[]') from jsonb_array_elements(coalesce(s -> 'items', '[]')) with ordinality y(i, k)),
        case when s ->> 'kind' = 'public comment' then 'The public may address the Board on agenda items (Tex. Gov''t Code §551.007).' else 'No items.' end,
        jsonb_build_object('actions', case when jsonb_array_length(sacts) > 0 then sacts end));
    end loop;
    secs := secs || _gc_sec(case when locked then 'The agenda as it stands' else 'Preview: a draft, not published' end,
      jsonb_build_array(_gc_row(jsonb_build_object('id', 'preview', 'title', 'Agenda preview', 'body', m ->> 'preview'))))
      || case when jsonb_array_length(coalesce(m -> 'versions', '[]')) > 0 then jsonb_build_array(_gc_sec('Version history',
           (select jsonb_agg(_gc_row(jsonb_build_object('id', 'version-' || (v ->> 'version'), 'title', 'Version ' || (v ->> 'version'),
               'detail', concat_ws(' · ', 'Published ' || _gc_when((v ->> 'published_at')::timestamptz) || coalesce(' by ' || (v ->> 'by'), ''), v ->> 'note'),
               'body', v ->> 'body')) order by (v ->> 'version')::int desc) from jsonb_array_elements(m -> 'versions') v))) else '[]' end;
  end if;
  secs := secs || _gc_sec('Not on an agenda',
    (select coalesce(jsonb_agg(_gc_item(i, o, false, planned, m) order by k), '[]') from jsonb_array_elements(coalesce(o -> 'unplaced', '[]')) with ordinality y(i, k)),
    'Every item is placed.',
    jsonb_build_object('actions', case when coalesce((o ->> 'can_prepare')::boolean, false) then jsonb_build_array(
      _gc_a('item', 'Draft an agenda item', 'save_agenda_item', '{"p_id": null}', _gc_item_fields('{}'), '{"title": "Draft an agenda item", "submit": "Save", "done": "Drafted."}')) end));
  return jsonb_build_object('title', 'Agendas',
    'intro', 'Build the agenda for a meeting, see what each item still needs, and publish it when it is ready. Publishing is always done by a person.'
             || case when m is null then ' No meeting yet.' else '' end,
    'pick', case when jsonb_array_length(coalesce(o -> 'meetings', '[]')) > 0 then jsonb_build_object('label', 'Meeting', 'ref', m ->> 'id', 'options',
              (select jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', concat_ws(' · ', _gc_day((x ->> 'date')::date), x ->> 'kind', x ->> 'status'))) from jsonb_array_elements(o -> 'meetings') x)) end,
    'tiles', tiles, 'actions', acts, 'sections', secs);
end $$;

-- ================================================================================================ Board: Calendar
create or replace function _gc_g_calendar() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := governance_calendar(); secs jsonb := '[]'; acts jsonb := '[]'; prep boolean; mk record; people jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  prep := coalesce((o ->> 'can_prepare')::boolean, false);
  people := coalesce(o -> 'people', '[]');
  if prep then acts := acts || _gc_obligation_action(null, o -> 'meetings', people); end if;
  if coalesce((o ->> 'can_setup')::boolean, false) then
    acts := acts || _gc_a('nonbusiness', 'Non-business days', 'save_non_business_day', '{}', jsonb_build_array(
      _gc_f('day', 'Day', 'date', true, null, '{"arg": "p_day"}'),
      _gc_f('label', 'What it is', 'text', true, null, '{"arg": "p_label", "help": "For example: Winter break."}')),
      jsonb_build_object('submit', 'Add', 'done', 'Added.', 'intro',
        'Days the district is closed are not counted when the posting deadline is worked out. On file: '
        || coalesce((select string_agg(_gc_day((d ->> 'day')::date) || ' (' || (d ->> 'label') || ')', ', ' order by d ->> 'day') from jsonb_array_elements(coalesce(o -> 'non_business_days', '[]')) d), 'none')
        || '. Whether a given day counts as a business day is for the district''s counsel.'));
  end if;
  for mk in
    select k from (
      select coalesce(left(x ->> 'due_on', 7), 'No date') k from jsonb_array_elements(coalesce(o -> 'obligations', '[]')) x where x ->> 'status' <> 'Done'
      union select left(m ->> 'date', 7) from jsonb_array_elements(coalesce(o -> 'meetings', '[]')) m) z
    order by k = 'No date', k
  loop
    secs := secs || _gc_sec(case when mk.k = 'No date' then 'No date yet' else to_char((mk.k || '-01')::date, 'FMMonth YYYY') end,
      (select coalesce(jsonb_agg(r order by t, d), '[]') from (
         select 0 t, m ->> 'date' d, _gc_row(jsonb_build_object('id', 'meeting-' || (m ->> 'id'), 'title', _gc_day((m ->> 'date')::date) || ', ' || (m ->> 'kind') || ' meeting',
                  'detail', _gc_n((m ->> 'items')::int, 'item', 'items') || ' · post by ' || _gc_day((m ->> 'post_by')::date), 'status', m ->> 'status',
                  'open', jsonb_build_object('screen', 'Agendas', 'ref', m ->> 'id'))) r
           from jsonb_array_elements(coalesce(o -> 'meetings', '[]')) m where left(m ->> 'date', 7) = mk.k
         union all
         select 1, x ->> 'due_on', _gc_row(jsonb_build_object('id', x ->> 'id', 'title', x ->> 'title',
                  'detail', concat_ws(' · ', x ->> 'category', 'Due ' || _gc_day((x ->> 'due_on')::date), coalesce(x ->> 'responsible', 'No owner')),
                  'status', x ->> 'status', 'tone', case when x ->> 'responsible' is null then 'warn' end,
                  'facts', jsonb_build_array(jsonb_build_array('Owner', coalesce(x ->> 'responsible', 'No owner')), jsonb_build_array('Department', x ->> 'department'),
                             jsonb_build_array('Board meeting', _gc_day((x ->> 'target_date')::date)),
                             jsonb_build_array('Repeats', case when x ->> 'repeats_months' is not null then 'Every ' || (x ->> 'repeats_months') || ' months' end),
                             jsonb_build_array('Source', case when x ->> 'requirement_status' = 'VERIFIED' then x ->> 'authority' when x ->> 'requirement_status' is not null then 'Needs legal review' end),
                             jsonb_build_array('Note', x ->> 'note'), jsonb_build_array('Sample', case when (x ->> 'sample')::boolean then 'Sample data' end)),
                  'actions', case when prep then jsonb_build_array(_gc_obligation_action(x, o -> 'meetings', people),
                               _gc_a('done-' || (x ->> 'id'), 'Done', 'save_obligation', jsonb_build_object('p_id', x ->> 'id', 'p_fields', jsonb_build_object('status', 'Done')), '[]',
                                     '{"done": "Done. If it repeats, the next one is on the calendar."}')) end))
           from jsonb_array_elements(coalesce(o -> 'obligations', '[]')) x
          where x ->> 'status' <> 'Done' and coalesce(left(x ->> 'due_on', 7), 'No date') = mk.k) z),
      'No obligations this month.');
  end loop;
  secs := secs || _gc_sec('Requirements register',
    (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'req-' || (r ->> 'key'), 'title', r ->> 'title', 'detail', r ->> 'requires',
              'status', case when r ->> 'status' = 'VERIFIED' then 'Verified' else 'Needs legal review' end, 'tone', case when r ->> 'status' = 'VERIFIED' then 'ok' else 'warn' end,
              'facts', jsonb_build_array(jsonb_build_array('Authority', coalesce(r ->> 'authority', 'Not read')), jsonb_build_array('Read', _gc_day((r ->> 'last_reviewed')::date)),
                         jsonb_build_array('When', r ->> 'recurrence'), jsonb_build_array('On the calendar', case when (r ->> 'adopted')::boolean then 'Yes' end), jsonb_build_array('Note', r ->> 'note')),
              'link', case when r ->> 'source_url' ~ '^https://' then r ->> 'source_url' end, 'link_label', 'Read the law',
              'actions', case when prep and r ->> 'recurrence' in ('yearly', 'on an event', 'once per term') and not coalesce((r ->> 'adopted')::boolean, false)
                              then jsonb_build_array(_gc_obligation_action(null, o -> 'meetings', people, r)) end)) order by k), '[]')
       from jsonb_array_elements(coalesce(o -> 'requirements', '[]')) with ordinality y(r, k)),
    'No requirement is listed.', '{"footer": "What the law requires of a Texas school board, as far as it has been read for K12 Stack. A requirement is enforced only when it is verified. This is not legal advice."}');
  return jsonb_build_object('title', 'Governance calendar',
    'intro', 'What the district must bring to the Board and when, month by month. An obligation with a verified source shows its citation; one without says it needs legal review, and its date is the district''s own.',
    'actions', acts, 'sections', secs, 'lists', jsonb_build_object('people', people));
end $$;

-- ================================================================================================ Board: Meetings
create or replace function _gc_g_meetings(p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; m jsonb; mn jsonb; mem jsonb; present jsonb; here jsonb; closed_rec boolean; rec boolean; prep boolean; secs jsonb := '[]'; acts jsonb := '[]';
        s jsonb; i jsonb; iacts jsonb; rows jsonb; dir_fields jsonb; mins jsonb := '[]';
begin
  o := governance_meeting_record(case when p_ref ~ '^[0-9a-f-]{36}$' then p_ref::uuid end);
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  m := o -> 'meeting'; mn := m -> 'minutes'; mem := coalesce(o -> 'members', '[]'); present := coalesce(m -> 'present', '[]');
  closed_rec := coalesce(mn ->> 'status', '') = 'Approved';
  rec := coalesce((o ->> 'can_record')::boolean, false); prep := coalesce((o ->> 'can_prepare')::boolean, false);
  here := (select coalesce(jsonb_agg(jsonb_build_object('value', b ->> 'id', 'label', b ->> 'name') order by k), '[]')
             from jsonb_array_elements(mem) with ordinality y(b, k) where present ? (b ->> 'id'));
  if coalesce((o ->> 'can_setup')::boolean, false) then
    acts := acts || _gc_a('trustee', 'Add a trustee', 'save_board_member', '{}', jsonb_build_array(
      _gc_f('name', 'Name', 'text', true, null, '{"arg": "p_name"}'),
      _gc_f('office', 'Office', 'choice', true, 'Trustee', jsonb_build_object('arg', 'p_office', 'options', _gc_words(array['Trustee', 'President', 'Vice President', 'Secretary']))),
      _gc_f('seat', 'Seat or position', 'text', false, null, '{"arg": "p_seat"}'),
      _gc_f('term', 'Term ends', 'date', false, null, '{"arg": "p_term_ends"}')), '{"submit": "Save", "done": "Saved."}');
  end if;
  if m is not null then
    dir_fields := jsonb_build_array(
      _gc_f('d', 'What the Board asked for', 'long', true, null, '{"arg": "p_fields.description"}'),
      _gc_f('dept', 'Department', 'text', false, null, '{"arg": "p_fields.department", "blank": "empty"}'),
      _gc_f('who', 'Owner', 'choice', false, null, jsonb_build_object('arg', 'p_fields.responsible', 'blank', 'empty', 'none', 'No one yet', 'list', 'people')),
      _gc_f('due', 'Due', 'date', false, null, '{"arg": "p_fields.due_on", "blank": "empty"}'));
    secs := secs || _gc_sec('Who was present', jsonb_build_array(_gc_row(jsonb_build_object('id', 'attendance',
      'title', case when (m ->> 'attendance_recorded')::boolean
                    then 'Present: ' || coalesce((select string_agg(b ->> 'name', ', ' order by k) from jsonb_array_elements(mem) with ordinality y(b, k) where present ? (b ->> 'id')), 'no one')
                    else 'Present: not recorded yet' end,
      'detail', case when (m ->> 'attendance_recorded')::boolean
                     then 'Absent: ' || coalesce((select string_agg(b ->> 'name', ', ' order by k) from jsonb_array_elements(mem) with ordinality y(b, k) where not present ? (b ->> 'id')), 'none') end,
      'actions', case when rec and not closed_rec then jsonb_build_array(_gc_a('attendance',
        case when (m ->> 'attendance_recorded')::boolean then 'Correct who was present' else 'Record who was present' end, 'hold_meeting',
        jsonb_build_object('p_meeting', m ->> 'id', 'p_present', '[]'::jsonb),
        (select coalesce(jsonb_agg(_gc_f('p-' || (b ->> 'id'), (b ->> 'name') || case when b ->> 'office' <> 'Trustee' then ', ' || (b ->> 'office') else '' end,
                  'yesno', true, case when not coalesce((m ->> 'attendance_recorded')::boolean, false) or present ? (b ->> 'id') then 'Yes' else 'No' end,
                  jsonb_build_object('arg', 'p_present', 'as', 'flag', 'item', b ->> 'id')) order by k), '[]')
           from jsonb_array_elements(mem) with ordinality y(b, k)),
        '{"title": "Who was present", "submit": "Save", "done": "Recorded.", "intro": "Answer No for anyone who was absent."}')) end))));
    for s in select x from jsonb_array_elements(coalesce(m -> 'sections', '[]')) x
              where jsonb_array_length(coalesce(x -> 'items', '[]')) > 0 or x ->> 'kind' = 'closed' loop
      if s ->> 'kind' = 'closed' then
        secs := secs || _gc_sec(s ->> 'title', '[]', null, jsonb_build_object('text',
          'Held in closed session' || coalesce(' under Tex. Gov''t Code §' || (s ->> 'closed_under'), '') || '. No motion is recorded here: a final action, decision or vote is made in open meeting (Tex. Gov''t Code §551.102). Nothing discussed in closed session is kept on this screen.'));
        continue;
      end if;
      rows := '[]';
      for i in select x from jsonb_array_elements(s -> 'items') x loop
        iacts := '[]';
        if rec and not closed_rec and m ->> 'status' = 'Held' then
          iacts := iacts || _gc_a('motion', 'Record a motion', 'record_motion', jsonb_build_object('p_meeting', m ->> 'id', 'p_item', i ->> 'id', 'p_votes', '[]'::jsonb),
            jsonb_build_array(
              _gc_f('motion', 'The motion, as it was made', 'long', true, i ->> 'recommendation', '{"arg": "p_motion"}'),
              _gc_f('by', 'Moved by', 'choice', true, null, jsonb_build_object('arg', 'p_moved_by', 'options', here)),
              _gc_f('sec', 'Seconded by', 'choice', false, null, jsonb_build_object('arg', 'p_seconded_by', 'none', 'No second recorded', 'options', here)))
            || (select coalesce(jsonb_agg(_gc_f('v-' || (h ->> 'value'), 'How ' || (h ->> 'label') || ' voted', 'choice', true, null,
                  jsonb_build_object('arg', 'p_votes', 'as', 'push', 'item', jsonb_build_object('member', h ->> 'value'), 'key', 'vote',
                                     'options', _gc_words(array['Aye', 'No', 'Abstain', 'Recused']))) order by k), '[]')
                  from jsonb_array_elements(here) with ordinality y(h, k))
            || jsonb_build_array(_gc_f('out', 'Outcome the presiding officer declared', 'choice', true, null,
                  jsonb_build_object('arg', 'p_outcome', 'options', _gc_words(array['Carried', 'Failed', 'Tabled', 'Withdrawn'])))),
            jsonb_build_object('title', 'Record a motion: ' || (i ->> 'title'), 'submit', 'Record', 'style', 'primary', 'done', '{check}',
              'done_else', 'Recorded: {ayes} aye, {noes} no.',
              'intro', 'Enter what happened. Nothing is filled in for you: no vote, no second and no outcome.'))
            || _gc_a('outcome', 'No vote: record what happened', 'note_item_outcome', jsonb_build_object('p_item', i ->> 'id'), jsonb_build_array(
                 _gc_f('o', 'Outcome', 'choice', true, 'Presented', jsonb_build_object('arg', 'p_outcome', 'options', _gc_words(array['Presented', 'Discussed', 'Tabled', 'Not reached']))),
                 _gc_f('n', 'Note for the minutes', 'long', false, null, '{"arg": "p_note"}')), '{"title": "What happened to this item", "submit": "Record", "done": "Recorded."}');
          if prep then
            iacts := iacts || _gc_a('directive', 'Add a directive', 'save_directive',
              jsonb_build_object('p_id', null, 'p_fields', jsonb_build_object('meeting', m ->> 'id', 'item', i ->> 'id')), dir_fields,
              '{"submit": "Save", "done": "Directive added.", "intro": "Record what the Board actually asked for. A directive is not a vote."}');
          end if;
        end if;
        if rec and not closed_rec and jsonb_array_length(coalesce(i -> 'motions', '[]')) > 0 then
          iacts := iacts || _gc_a('strike', 'Strike an entry', 'strike_motion', '{}', jsonb_build_array(
            _gc_f('mo', 'The entry', 'choice', true, case when jsonb_array_length(i -> 'motions') = 1 then i -> 'motions' -> 0 ->> 'id' end,
                  jsonb_build_object('arg', 'p_motion', 'options', (select jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', left(x ->> 'motion', 80))) from jsonb_array_elements(i -> 'motions') x))),
            _gc_f('why', 'What was wrong with it', 'long', true, null, '{"arg": "p_reason"}')),
            '{"title": "Strike this entry", "submit": "Strike", "style": "destructive", "done": "Struck. It stays on the record, out of the minutes.", "intro": "For an entry made in error. It is not deleted."}');
        end if;
        rows := rows || _gc_row(jsonb_build_object('id', i ->> 'id', 'title', i ->> 'title', 'detail', _gc_item_type(i ->> 'action_type'),
          'status', case when jsonb_array_length(coalesce(i -> 'motions', '[]')) > 0 then null when i ->> 'outcome' is not null then i ->> 'outcome' else 'No outcome recorded' end,
          'tone', case when jsonb_array_length(coalesce(i -> 'motions', '[]')) = 0 and i ->> 'outcome' is null then 'warn' when i ->> 'outcome' is not null then 'ok' end,
          'facts', jsonb_build_array(jsonb_build_array('Asked', i ->> 'recommendation'), jsonb_build_array('Note', i ->> 'outcome_note')),
          'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', 'Motion: ' || (x ->> 'motion'),
                       'detail', 'Moved by ' || (x ->> 'moved_by') || coalesce(', seconded by ' || (x ->> 'seconded_by'), '') || '. ' || (x ->> 'outcome')
                                 || ', ' || (x ->> 'ayes') || ' aye, ' || (x ->> 'noes') || ' no.')), '[]') from jsonb_array_elements(coalesce(i -> 'motions', '[]')) x),
          'actions', iacts));
      end loop;
      secs := secs || _gc_sec(s ->> 'title', rows);
    end loop;
    if mn is null then
      if rec and m ->> 'status' = 'Held' then
        mins := jsonb_build_array(_gc_a('assemble', 'Assemble draft minutes', 'draft_minutes', jsonb_build_object('p_meeting', m ->> 'id'), '[]', '{"done": "{note}", "style": "primary"}'));
      end if;
      secs := secs || _gc_sec('Minutes', '[]', 'No minutes yet.', jsonb_build_object('actions', case when jsonb_array_length(mins) > 0 then mins end));
    else
      if rec and mn ->> 'status' = 'Draft' then
        mins := jsonb_build_array(
          _gc_a('rebuild', 'Rebuild from the record', 'draft_minutes', jsonb_build_object('p_meeting', m ->> 'id'), '[]',
                '{"done": "{note}", "confirm": "Rebuilding from the record replaces any edits made by hand."}'),
          _gc_a('edit', 'Edit', 'edit_minutes', jsonb_build_object('p_meeting', m ->> 'id'),
                jsonb_build_array(_gc_f('b', 'Minutes', 'long', true, mn ->> 'body', '{"arg": "p_body"}')),
                '{"title": "Edit the draft minutes", "submit": "Save", "done": "Saved.", "intro": "Rebuilding from the record replaces your edits. Do not add a motion, a second or a vote that is not on the record."}'),
          _gc_a('review', 'Send for review', 'set_minutes_status', jsonb_build_object('p_meeting', m ->> 'id', 'p_status', 'In review'), '[]', '{"done": "Sent for review.", "style": "primary"}'));
      end if;
      if coalesce((o ->> 'can_review')::boolean, false) and mn ->> 'status' = 'In review' then
        mins := mins || _gc_a('draft', 'Back to draft', 'set_minutes_status', jsonb_build_object('p_meeting', m ->> 'id', 'p_status', 'Draft'), '[]', '{"done": "Back to draft."}');
        if not coalesce((mn ->> 'mine')::boolean, false) then
          mins := mins || _gc_a('approve', 'Record the Board''s approval', 'record_minutes_approval', jsonb_build_object('p_meeting', m ->> 'id'),
            jsonb_build_array(_gc_f('mo', 'The motion that approved these minutes', 'choice', true, null, jsonb_build_object('arg', 'p_motion', 'options', coalesce(m -> 'later_motions', '[]')))),
            jsonb_build_object('submit', 'Record', 'style', 'primary', 'done', 'Approved.', 'intro',
              case when jsonb_array_length(coalesce(m -> 'later_motions', '[]')) > 0 then 'Minutes become official when the Board approves them at a later meeting.'
                   else 'No carried motion at a later meeting is on record yet. Record that meeting first.' end));
        end if;
      end if;
      secs := secs || _gc_sec('Minutes', jsonb_build_array(_gc_row(jsonb_build_object('id', 'minutes',
        'title', case when mn ->> 'status' = 'Approved' then 'Approved by the Board ' || coalesce(_gc_day((mn ->> 'approved_at')::date), '')
                      when mn ->> 'status' = 'Draft' then 'DRAFT' else 'In review, not yet approved' end,
        'detail', case when mn ->> 'status' <> 'Approved' then 'These are not official minutes until the Board approves them. ' else '' end
                  || case when (mn ->> 'edited')::boolean then 'Edited by hand after they were assembled.' else 'Assembled from the record. Nothing was added.' end,
        'tone', case when mn ->> 'status' = 'Approved' then 'ok' else 'warn' end, 'body', mn ->> 'body'))),
        null, jsonb_build_object('actions', case when jsonb_array_length(mins) > 0 then mins end,
          'footer', case when coalesce((o ->> 'can_review')::boolean, false) and mn ->> 'status' = 'In review' and coalesce((mn ->> 'mine')::boolean, false)
                         then 'You drafted these, so someone else records the approval.' end));
    end if;
    secs := secs || _gc_sec('Directives from this meeting',
      (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', d ->> 'id', 'title', d ->> 'description',
                 'detail', concat_ws(' · ', coalesce(d ->> 'responsible', 'No owner'), 'Due ' || _gc_day((d ->> 'due_on')::date)), 'status', d ->> 'status',
                 'tone', case when d ->> 'responsible' is null then 'warn' end, 'open', '{"screen": "Directives"}'::jsonb))), '[]')
         from jsonb_array_elements(coalesce(m -> 'directives', '[]')) d),
      'None recorded.', jsonb_build_object('actions', case when prep and m ->> 'status' = 'Held' then jsonb_build_array(
        _gc_a('directive', 'Add a directive', 'save_directive', jsonb_build_object('p_id', null, 'p_fields', jsonb_build_object('meeting', m ->> 'id', 'item', '')), dir_fields,
              '{"submit": "Save", "done": "Directive added.", "intro": "Record what the Board actually asked for. A directive is not a vote."}')) end));
  end if;
  return jsonb_build_object('title', 'Meetings',
    'intro', 'What the Board did. A person records who was present, each motion and how each trustee voted. Minutes are assembled from that record and stay a draft until the Board approves them.'
             || case when m is null then ' No meeting has been held yet. A meeting appears here on its date, once its agenda is published.' else '' end,
    'pick', case when jsonb_array_length(coalesce(o -> 'meetings', '[]')) > 0 then jsonb_build_object('label', 'Meeting', 'ref', m ->> 'id', 'options',
              (select jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', concat_ws(' · ', _gc_day((x ->> 'date')::date), x ->> 'kind', x ->> 'status'))) from jsonb_array_elements(o -> 'meetings') x)) end,
    'tiles', case when m is not null then jsonb_build_array(_gc_tile('Meeting', (m ->> 'kind') || ', ' || _gc_day((m ->> 'date')::date), null,
               m ->> 'status' || case when (m ->> 'sample')::boolean then ' · Sample data' else '' end)) end,
    'actions', acts, 'sections', secs, 'lists', jsonb_build_object('people', coalesce(o -> 'people', '[]')));
end $$;

-- ================================================================================================ Board: Directives
create or replace function _gc_g_directives() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := governance_directives(); ds jsonb; open jsonb; prep boolean;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  ds := coalesce(o -> 'directives', '[]'); prep := coalesce((o ->> 'can_prepare')::boolean, false);
  open := (select coalesce(jsonb_agg(d), '[]') from jsonb_array_elements(ds) d where d ->> 'status' in ('Open', 'In progress', 'Reported back'));
  return jsonb_build_object('title', 'Directives and decisions', 'lists', jsonb_build_object('people', coalesce(o -> 'people', '[]')),
    'intro', 'What the Board asked for and what it decided. A directive stays here until it is done.',
    'tiles', jsonb_build_array(
      _gc_tile('Open', jsonb_array_length(open)::text),
      _gc_tile('Overdue', (select count(*) from jsonb_array_elements(open) d where (d ->> 'days')::int < 0)::text,
               case when exists (select 1 from jsonb_array_elements(open) d where (d ->> 'days')::int < 0) then 'bad' else 'ok' end),
      _gc_tile('No owner', (select count(*) from jsonb_array_elements(open) d where d ->> 'responsible' is null)::text,
               case when exists (select 1 from jsonb_array_elements(open) d where d ->> 'responsible' is null) then 'warn' else 'ok' end),
      _gc_tile('Due in 14 days', (select count(*) from jsonb_array_elements(open) d where (d ->> 'days')::int between 0 and 14)::text),
      _gc_tile('Decisions on record', jsonb_array_length(coalesce(o -> 'decisions', '[]'))::text)),
    'sections', jsonb_build_array(
      _gc_sec('Directives', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', d ->> 'id', 'title', d ->> 'description',
          'detail', concat_ws(' · ', 'Meeting of ' || _gc_day((d ->> 'meeting_date')::date), d ->> 'item', d ->> 'note'),
          'status', d ->> 'status' || case when open @> jsonb_build_array(d) and (d ->> 'days')::int < 0 then ', ' || (-(d ->> 'days')::int) || ' days late' else '' end,
          'tone', case when open @> jsonb_build_array(d) and (d ->> 'days')::int < 0 then 'bad' when d ->> 'responsible' is null then 'warn' end,
          'facts', jsonb_build_array(jsonb_build_array('Owner', coalesce(d ->> 'responsible', 'No owner')), jsonb_build_array('Department', d ->> 'department'),
                     jsonb_build_array('Due', _gc_day((d ->> 'due_on')::date)), jsonb_build_array('Report back', _gc_day((d ->> 'report_date')::date)),
                     jsonb_build_array('Sample', case when (d ->> 'sample')::boolean then 'Sample data' end)),
          'open', jsonb_build_object('screen', 'Meetings', 'ref', d ->> 'meeting'),
          'actions', case when prep and open @> jsonb_build_array(d) then jsonb_build_array(_gc_a('update', 'Update', 'save_directive',
            jsonb_build_object('p_id', d ->> 'id', 'p_fields', '{}'::jsonb), jsonb_build_array(
              _gc_f('status', 'Status', 'choice', true, d ->> 'status', jsonb_build_object('arg', 'p_fields.status', 'options', _gc_words(array['Open', 'In progress', 'Reported back', 'Done', 'Dropped']))),
              _gc_f('who', 'Owner', 'choice', false, d ->> 'responsible_id', jsonb_build_object('arg', 'p_fields.responsible', 'blank', 'empty', 'none', 'No one yet', 'list', 'people')),
              _gc_f('dept', 'Department', 'text', false, d ->> 'department', '{"arg": "p_fields.department", "blank": "empty"}'),
              _gc_f('due', 'Due', 'date', false, d ->> 'due_on', '{"arg": "p_fields.due_on", "blank": "empty"}'),
              _gc_f('rep', 'Report back at', 'choice', false, d ->> 'report_meeting', jsonb_build_object('arg', 'p_fields.report_meeting', 'blank', 'empty', 'none', 'Not decided',
                    'options', (select coalesce(jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', _gc_day((x ->> 'date')::date) || ' · ' || (x ->> 'kind'))), '[]')
                                  from jsonb_array_elements(coalesce(o -> 'meetings', '[]')) x where x ->> 'status' <> 'Held'))),
              _gc_f('note', 'Note', 'long', false, d ->> 'note', '{"arg": "p_fields.note", "blank": "empty", "help": "Needed to mark it done or dropped: how it was completed, or why it was dropped."}')),
            '{"title": "Update the directive", "submit": "Save", "done": "Saved."}')) end)) order by (d ->> 'due_on') nulls last), '[]')
        from jsonb_array_elements(ds) d), 'No directives yet. Add one from the meeting it came from.'),
      _gc_sec('Decisions', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'decision-' || k, 'title', d ->> 'motion',
          'detail', concat_ws(' · ', _gc_day((d ->> 'date')::date), d ->> 'item'), 'value', (d ->> 'ayes') || ' aye, ' || (d ->> 'noes') || ' no',
          'status', d ->> 'outcome', 'tone', case when d ->> 'outcome' = 'Carried' then 'ok' else 'warn' end,
          'open', jsonb_build_object('screen', 'Meetings', 'ref', d ->> 'meeting'))) order by k), '[]')
        from jsonb_array_elements(coalesce(o -> 'decisions', '[]')) with ordinality y(d, k)), 'No motions recorded yet.')));
end $$;

-- ================================================================================================ Board: Policies
-- The policy library, or one policy (ref). An adopted text is never edited: a change is a revision the Board adopts.
create or replace function _gc_g_policies(p_ref text, p_q text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; p jsonb; vs jsonb; rs jsonb; cur jsonb; opn jsonb; r jsonb; racts jsonb; secs jsonb := '[]'; acts jsonb := '[]'; rows jsonb := '[]';
        prep boolean; ps jsonb; c jsonb;
begin
  if p_ref is null then
    o := governance_policies(nullif(trim(coalesce(p_q, '')), ''));
    if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
    ps := coalesce(o -> 'policies', '[]'); c := coalesce(o -> 'counts', '{}');
    if coalesce((o ->> 'can_manage')::boolean, false) then
      acts := jsonb_build_array(_gc_a('file', 'File an adopted policy', 'file_policy', '{"p_document": null}', jsonb_build_array(
        _gc_f('code', 'Code', 'text', true, null, '{"arg": "p_code"}'),
        _gc_f('kind', 'Type', 'choice', true, 'Local', jsonb_build_object('arg', 'p_kind', 'options', _gc_words(array['Local', 'Legal', 'Regulation', 'Exhibit']))),
        _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'),
        _gc_f('on', 'Date on the adopted policy', 'date', false, null, '{"arg": "p_adopted_on"}'),
        _gc_f('mo', 'Months between reviews', 'number', false, null, '{"arg": "p_review_months", "as": "int", "help": "Blank uses the district setting."}'),
        _gc_f('dept', 'Department that owns it', 'text', false, null, '{"arg": "p_department"}'),
        _gc_f('src', 'Where this copy came from', 'text', false, null, '{"arg": "p_source_note"}'),
        _gc_f('body', 'The adopted text', 'long', false, null, '{"arg": "p_body"}')),
        '{"submit": "File", "done": "Filed.", "style": "primary", "intro": "For a policy the Board has already adopted, as it reads today. A change that is not adopted yet is a revision."}'));
    end if;
    return jsonb_build_object('title', 'Policies',
      'intro', 'What the Board has adopted, when each policy is next reviewed, and what is proposed. An adopted text is never edited: a change is a revision the Board adopts.'
               || case when p_q is not null and trim(p_q) <> '' then format(' %s matching "%s". The search reads adopted text only, not proposed revisions.', _gc_n(jsonb_array_length(ps), 'policy', 'policies'), trim(p_q)) else '' end,
      'search', jsonb_build_object('prompt', 'Search codes, titles and adopted text', 'q', nullif(trim(coalesce(p_q, '')), '')),
      'tiles', jsonb_build_array(_gc_tile('In force', coalesce(c ->> 'in_force', '0')),
        _gc_tile('Review overdue', coalesce(c ->> 'review_due', '0'), case when coalesce((c ->> 'review_due')::int, 0) > 0 then 'bad' else 'ok' end),
        _gc_tile('Review in 90 days', coalesce(c ->> 'review_soon', '0'), case when coalesce((c ->> 'review_soon')::int, 0) > 0 then 'warn' else 'ok' end),
        _gc_tile('Revisions in progress', coalesce(c ->> 'revisions', '0')),
        _gc_tile('No text on file', coalesce(c ->> 'no_text', '0'), case when coalesce((c ->> 'no_text')::int, 0) > 0 then 'warn' else 'ok' end)),
      'actions', acts,
      'sections', (select coalesce(jsonb_agg(_gc_sec('Section ' || sec, rws) order by sec), '[]') from (
        select x ->> 'section' sec, jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id',
                 'title', (x ->> 'code') || ' (' || upper(x ->> 'kind') || ') ' || (x ->> 'title'),
                 'detail', concat_ws(' · ', x ->> 'department', coalesce('Adopted ' || _gc_day((x ->> 'adopted_on')::date), 'No adoption date on file'),
                                     'Version ' || (x ->> 'version'), case when not (x ->> 'has_text')::boolean then 'No text on file' end,
                                     case when x ->> 'found_in' = 'text' then 'Found in the adopted text' end),
                 'status', case when x ->> 'status' <> 'In force' then 'Retired'
                                when (x ->> 'review_days')::int < 0 then 'Review ' || (-(x ->> 'review_days')::int) || ' days late'
                                when (x ->> 'review_days')::int <= 90 then 'Review in ' || (x ->> 'review_days') || ' days'
                                else 'Next review ' || _gc_day((x ->> 'next_review_on')::date) end
                           || coalesce(' · Revision: ' || lower(x ->> 'revision'), ''),
                 'tone', case when (x ->> 'review_days')::int < 0 then 'bad' when (x ->> 'review_days')::int <= 90 or x ->> 'revision' is not null then 'warn' end,
                 'open', jsonb_build_object('screen', 'Policies', 'ref', x ->> 'id'))) order by x ->> 'code') rws
          from jsonb_array_elements(ps) x group by 1) z),
      'empty', case when jsonb_array_length(ps) = 0 then case when p_q is not null then 'No adopted policy matches.' else 'No policies on file yet. File the ones the Board has adopted, or bring them in under Import.' end end);
  end if;

  if p_ref !~ '^[0-9a-f-]{36}$' then return null; end if;
  o := governance_policy(p_ref::uuid);
  if o is null or o -> 'policy' is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  p := o -> 'policy'; vs := coalesce(o -> 'versions', '[]'); rs := coalesce(o -> 'revisions', '[]'); prep := coalesce((o ->> 'can_prepare')::boolean, false);
  cur := (select v from jsonb_array_elements(vs) v where v ->> 'status' = 'In force' limit 1);
  opn := (select x from jsonb_array_elements(rs) x where x ->> 'status' in ('Draft', 'Legal review', 'Ready for the Board', 'With the Board') limit 1);
  if prep and opn is null and p ->> 'status' = 'In force' and cur ->> 'body' is not null then
    acts := acts || _gc_a('propose', 'Propose a revision', 'save_policy_revision', jsonb_build_object('p_id', null, 'p_fields', jsonb_build_object('policy', p ->> 'id')), jsonb_build_array(
      _gc_f('why', 'Why the change is proposed', 'long', true, null, '{"arg": "p_fields.reason"}'),
      _gc_f('origin', 'Where it comes from', 'choice', true, 'District', jsonb_build_object('arg', 'p_fields.origin', 'options',
            _gc_words(array['District', 'Model policy update', 'Change in law', 'Audit or review', 'Board directive']))),
      _gc_f('note', 'Reference', 'text', false, null, '{"arg": "p_fields.origin_note", "blank": "empty", "help": "For example the update number, or the bill."}'),
      _gc_f('body', 'Proposed text', 'long', true, cur ->> 'body', '{"arg": "p_fields.proposed_body"}')),
      '{"title": "Propose a revision", "submit": "Save the draft", "style": "primary", "done": "Draft saved. The adopted policy is unchanged.", "intro": "Start from the adopted text and change it. The adopted policy stays as it is until the Board adopts the revision."}');
  end if;
  if coalesce((o ->> 'can_manage')::boolean, false) then
    acts := acts || _gc_a('review', 'Record a review', 'record_policy_review', jsonb_build_object('p_policy', p ->> 'id'),
        jsonb_build_array(_gc_f('n', 'Who reviewed it and what they found', 'long', true, null, '{"arg": "p_note"}')),
        '{"submit": "Record", "done": "Recorded. Next review {next_review_on}.", "intro": "For a review that found no change is needed. If a change is needed, propose a revision."}')
      || _gc_a('owner', 'Owner and review cycle', 'save_policy', jsonb_build_object('p_id', p ->> 'id', 'p_fields', '{}'::jsonb), jsonb_build_array(
        _gc_f('dept', 'Department', 'text', false, p ->> 'department', '{"arg": "p_fields.department", "blank": "empty"}'),
        _gc_f('who', 'Owner', 'choice', false, p ->> 'owner_id', '{"arg": "p_fields.owner", "blank": "empty", "none": "No one yet", "list": "people"}'),
        _gc_f('mo', 'Months between reviews', 'number', false, p ->> 'review_months', '{"arg": "p_fields.review_months", "blank": "empty", "help": "Blank uses the district setting."}'),
        _gc_f('next', 'Next review', 'date', false, p ->> 'next_review_on', '{"arg": "p_fields.next_review_on", "blank": "empty"}')),
        '{"submit": "Save", "done": "Saved.", "intro": "This does not change the text."}');
  end if;
  for r in select x from jsonb_array_elements(rs) x order by x = opn desc, x ->> 'created_at' desc loop
    racts := '[]';
    if r = opn then
      if r ->> 'status' = 'Draft' and prep then
        racts := racts || _gc_a('edit', 'Edit the proposed text', 'save_policy_revision', jsonb_build_object('p_id', r ->> 'id', 'p_fields', '{}'::jsonb), jsonb_build_array(
            _gc_f('why', 'Why the change is proposed', 'long', true, r ->> 'reason', '{"arg": "p_fields.reason"}'),
            _gc_f('body', 'Proposed text', 'long', true, r ->> 'proposed_body', '{"arg": "p_fields.proposed_body"}')), '{"submit": "Save", "done": "Saved."}')
          || _gc_a('forward', case when (o ->> 'legal_required')::boolean then 'Send to legal review' else 'Mark ready for the Board' end, 'move_policy_revision',
             jsonb_build_object('p_revision', r ->> 'id', 'p_to', case when (o ->> 'legal_required')::boolean then 'Legal review' else 'Ready for the Board' end, 'p_note', null), '[]',
             '{"done": "Moved.", "style": "primary"}');
      elsif r ->> 'status' = 'Legal review' then
        if coalesce((o ->> 'can_legal')::boolean, false) and not coalesce((r ->> 'mine')::boolean, false) then
          racts := racts || _gc_a('legal', 'Record the legal review', 'move_policy_revision', jsonb_build_object('p_revision', r ->> 'id', 'p_to', 'Ready for the Board'),
            jsonb_build_array(_gc_f('n', 'Who reviewed it and what they concluded', 'long', true, null, '{"arg": "p_note"}')),
            '{"submit": "Record", "style": "primary", "done": "Recorded. The revision is ready for the Board.", "intro": "K12 Stack records that a review happened. It does not review the policy."}');
        end if;
      elsif r ->> 'status' = 'Ready for the Board' then
        if coalesce((o ->> 'can_build')::boolean, false) then
          racts := racts || _gc_a('send', 'Send to the Board as an agenda item', 'send_revision_to_board', jsonb_build_object('p_revision', r ->> 'id'), '[]',
            '{"style": "primary", "done": "Proposed to the Board. Place it on a meeting under Agendas."}');
        end if;
      elsif coalesce((o ->> 'can_record')::boolean, false) and not coalesce((r ->> 'mine')::boolean, false) and jsonb_array_length(coalesce(r -> 'motions', '[]')) > 0 then
        racts := racts || _gc_a('act', 'Record the Board''s action', 'record_policy_action', jsonb_build_object('p_revision', r ->> 'id'),
          jsonb_build_array(_gc_f('mo', 'The motion recorded on this item', 'choice', true, null, jsonb_build_object('arg', 'p_motion', 'options', r -> 'motions'))),
          '{"submit": "Record", "style": "primary", "done": "Recorded.", "intro": "A carried motion files the proposed text as the next version. Any other outcome leaves the policy as it is."}');
      end if;
      if r ->> 'status' in ('Legal review', 'Ready for the Board') and prep then
        racts := racts || _gc_a('back', 'Back to draft', 'move_policy_revision', jsonb_build_object('p_revision', r ->> 'id', 'p_to', 'Draft', 'p_note', null), '[]',
          '{"done": "Back to draft. An earlier legal review no longer counts."}');
      end if;
      if prep and r ->> 'status' <> 'With the Board' then
        racts := racts || _gc_a('withdraw', 'Withdraw', 'move_policy_revision', jsonb_build_object('p_revision', r ->> 'id', 'p_to', 'Withdrawn'),
          jsonb_build_array(_gc_f('n', 'Why', 'long', true, null, '{"arg": "p_note"}')), '{"title": "Withdraw this revision", "submit": "Withdraw", "style": "destructive", "done": "Withdrawn. It stays on file."}');
      end if;
    end if;
    rows := rows || _gc_row(jsonb_build_object('id', r ->> 'id', 'title', case when r = opn then 'Proposed revision' else 'Revision' end || ' · ' || (r ->> 'status'),
      'detail', 'Not adopted. A proposal against version ' || (r ->> 'base_no') || '. '
                || case when r ->> 'status' = 'Adopted' then 'The Board adopted it; it is now a version below.' else 'The policy in force is the adopted text.' end,
      'tone', case when r = opn then 'warn' end,
      'facts', jsonb_build_array(jsonb_build_array('Why', r ->> 'reason'),
        jsonb_build_array('Origin', (r ->> 'origin') || coalesce(' · ' || (r ->> 'origin_note'), '')),
        jsonb_build_array('Drafted', coalesce(r ->> 'drafted_by', 'unknown') || ', ' || _gc_day((r ->> 'created_at')::date)),
        jsonb_build_array('Legal review', case when r ->> 'legal_at' is not null then (r ->> 'legal_by') || ', ' || _gc_day((r ->> 'legal_at')::date) || ': ' || (r ->> 'legal_note') end),
        jsonb_build_array('On the agenda', case when r ->> 'item_date' is not null then _gc_day((r ->> 'item_date')::date)
                                                when r ->> 'status' = 'With the Board' then 'Proposed to the Board; not on an agenda yet. Place it under Agendas.' end),
        jsonb_build_array('Closed', r ->> 'closed_note'),
        jsonb_build_array('Note', case when r ->> 'origin' <> 'District' then 'Where a revision comes from does not make it binding; the Board decides.' end),
        jsonb_build_array('Next step', case when r = opn and r ->> 'status' = 'Legal review' and (not coalesce((o ->> 'can_legal')::boolean, false) or coalesce((r ->> 'mine')::boolean, false))
                                            then case when (r ->> 'mine')::boolean then 'Someone other than the drafter records the legal review.' else 'Waiting for a person to record the legal review.' end
                                            when r = opn and r ->> 'status' = 'With the Board' and coalesce((r ->> 'mine')::boolean, false) and jsonb_array_length(coalesce(r -> 'motions', '[]')) > 0
                                            then 'Someone other than the drafter records the Board''s action.' end)),
      'lines', jsonb_build_array(jsonb_build_object('title', 'Proposed text', 'detail', r ->> 'proposed_body'), jsonb_build_object('title', 'Adopted text it changes', 'detail', r ->> 'base_body')),
      'actions', racts));
  end loop;
  if jsonb_array_length(rows) > 0 then secs := secs || _gc_sec('Revisions', rows); end if;
  secs := secs || _gc_sec('Adopted text', case when cur ->> 'body' is not null then jsonb_build_array(_gc_row(jsonb_build_object('id', 'adopted',
      'title', 'Version ' || (cur ->> 'no') || ' in force',
      'detail', case when cur ->> 'motion' is not null then 'Adopted by Board motion: "' || (cur ->> 'motion') || '"' else 'Filed as already adopted' || coalesce('. Source: ' || (cur ->> 'source_note'), '') end,
      'body', cur ->> 'body', 'open', case when cur ->> 'meeting' is not null then jsonb_build_object('screen', 'Meetings', 'ref', cur ->> 'meeting') end))) else '[]' end,
    case when coalesce((cur ->> 'has_document')::boolean, false) then 'No text on file for this policy. The adopted copy is filed as a document.'
         else 'No text on file for this policy. A revision can''t be drafted against a text that is not here.' end);
  secs := secs || _gc_sec('Versions', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', v ->> 'id', 'title', 'Version ' || (v ->> 'no'),
      'detail', coalesce('Adopted ' || _gc_day((v ->> 'adopted_on')::date), 'No date on file') || ' · '
                || case when v ->> 'motion' is not null then 'Adopted by Board motion' else 'Filed as already adopted' end,
      'status', v ->> 'status', 'tone', case when v ->> 'status' = 'In force' then 'ok' end,
      'body', case when v ->> 'status' = 'Superseded' then v ->> 'body' end)) order by (v ->> 'no')::int desc), '[]') from jsonb_array_elements(vs) v));
  return jsonb_build_object('title', (p ->> 'code') || ' (' || upper(p ->> 'kind') || ') ' || (p ->> 'title'),
    'intro', case when p ->> 'status' = 'Retired' then 'Retired.' else 'Version ' || coalesce(cur ->> 'no', '') || ' in force.' end
             || case when (p ->> 'sample')::boolean then ' Sample data.' else '' end,
    'tiles', jsonb_build_array(_gc_tile('Adopted', coalesce(_gc_day((cur ->> 'adopted_on')::date), 'No date on file')),
      _gc_tile('Last reviewed', coalesce(_gc_day((p ->> 'last_reviewed_on')::date), 'Never')),
      _gc_tile('Next review', coalesce(_gc_day((p ->> 'next_review_on')::date), 'Not set'),
               case when (p ->> 'review_days')::int < 0 then 'bad' when (p ->> 'review_days')::int <= 90 then 'warn' else 'ok' end),
      _gc_tile('Review cycle', (p ->> 'review_months_used') || ' months' || case when p ->> 'review_months' is null then ' (district setting)' else '' end),
      _gc_tile('Owner', coalesce(p ->> 'owner', p ->> 'department', 'No owner'))),
    'actions', acts, 'sections', secs, 'lists', jsonb_build_object('people', coalesce(o -> 'people', '[]')));
end $$;

-- ================================================================================================ Board: Workspace
create or replace function _gc_g_workspace() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := governance_workspace(); n jsonb; c jsonb; w jsonb; risks jsonb; acts jsonb := '[]'; secs jsonb := '[]'; kinds jsonb; mgr boolean;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  risks := coalesce(o -> 'risks', '[]'); n := o -> 'next_meeting'; c := coalesce(o -> 'commitments', '{}'); w := coalesce(o -> 'workload', '{}');
  mgr := coalesce((o ->> 'can_manage')::boolean, false);
  kinds := _gc_words(array['Superintendent priority', 'Board priority', 'District initiative', 'Strategic plan commitment', 'Major project', 'Upcoming decision']);
  secs := secs || _gc_sec('Risk radar', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'risk-' || k, 'title', r ->> 'title',
        'detail', r ->> 'area', 'status', r ->> 'severity', 'tone', case when r ->> 'severity' = 'High' then 'bad' else 'warn' end,
        'facts', jsonb_build_array(jsonb_build_array('Rule', r ->> 'rule')),
        'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', e ->> 'label', 'detail', e ->> 'detail')), '[]') from jsonb_array_elements(coalesce(r -> 'evidence', '[]')) e),
        'open', _gc_link(r ->> 'link'))) order by k), '[]') from jsonb_array_elements(risks) with ordinality y(r, k)),
    'Nothing on the radar. Every rule was checked against today''s records.');
  secs := secs || _gc_sec('The next meeting', case when n is null then '[]' else jsonb_build_array(_gc_row(jsonb_build_object('id', 'next',
        'title', _gc_day((n ->> 'date')::date) || ', ' || (n ->> 'kind') || ' meeting, ' || _gc_in((n ->> 'days')::int),
        'detail', (n ->> 'ready') || ' of ' || _gc_n((n ->> 'items')::int, 'item is', 'items are') || ' ready. Packet: '
                  || coalesce(lower(n -> 'packet' ->> 'status') || case when (n -> 'packet' ->> 'out_of_date')::boolean then ', out of date' else '' end, 'none built') || '.',
        'status', case when n ->> 'status' = 'Posted' then 'Agenda posted' else 'Agenda not posted. Last day to post, by this system''s count: ' || _gc_day((n ->> 'post_by')::date) end,
        'tone', case when n ->> 'status' = 'Posted' then 'ok' else 'warn' end,
        'open', jsonb_build_object('screen', 'Meeting briefing', 'ref', n ->> 'id'))))
      || (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'notready-' || (i ->> 'id'), 'title', 'Not ready: ' || (i ->> 'title'),
            'detail', coalesce(i ->> 'department', 'No department named'), 'status', (select string_agg(x, '; ') from jsonb_array_elements_text(coalesce(i -> 'missing', '[]')) x),
            'tone', 'warn', 'open', jsonb_build_object('screen', 'Agendas', 'ref', n ->> 'id')))), '[]') from jsonb_array_elements(coalesce(n -> 'not_ready', '[]')) i) end,
    'No meeting is planned.');
  secs := secs || _gc_sec('Dates in the next two weeks', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'date-' || k, 'title', d ->> 'title',
        'detail', (d ->> 'what') || ' · ' || _gc_day((d ->> 'due')::date) || ', ' || _gc_in((d ->> 'days')::int), 'open', _gc_link(d ->> 'link'))) order by k), '[]')
      from jsonb_array_elements(coalesce(o -> 'deadlines', '[]')) with ordinality y(d, k)), 'Nothing dated in the next 14 days.');
  secs := secs || _gc_sec('Since this time yesterday', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'changed-' || k, 'title', x ->> 'title',
        'detail', (x ->> 'what') || ' · ' || _gc_when((x ->> 'at')::timestamptz), 'open', _gc_link(x ->> 'link'))) order by k), '[]')
      from jsonb_array_elements(coalesce(o -> 'changed', '[]')) with ordinality y(x, k)), 'Nothing new in the last 24 hours.');
  secs := secs || _gc_sec('Departments that still owe something', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'dept-' || k, 'title', d ->> 'department',
        'detail', concat_ws(' · ', case when coalesce((d ->> 'items_not_ready')::int, 0) > 0 then _gc_n((d ->> 'items_not_ready')::int, 'item', 'items') || ' not ready on a coming agenda' end,
                            case when coalesce((d ->> 'directives_open')::int, 0) > 0 then _gc_n((d ->> 'directives_open')::int, 'directive', 'directives') || ' open' end),
        'status', case when coalesce((d ->> 'directives_overdue')::int, 0) > 0 then (d ->> 'directives_overdue') || ' past due' end,
        'tone', case when coalesce((d ->> 'directives_overdue')::int, 0) > 0 then 'bad' end)) order by k), '[]')
      from jsonb_array_elements(coalesce(o -> 'departments', '[]')) with ordinality y(d, k)), 'No department has an item waiting or a directive open.');
  secs := secs || _gc_sec('Priorities', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', p ->> 'id', 'title', p ->> 'title',
        'detail', concat_ws(' · ', p ->> 'kind', p ->> 'owner_name', p ->> 'department', p ->> 'note'),
        'status', p ->> 'status' || coalesce(' · ' || _gc_day((p ->> 'due_on')::date) || case when p ->> 'status' = 'Active' then ', ' || _gc_in((p ->> 'days')::int) else '' end, ''),
        'tone', case when p ->> 'status' = 'Done' then 'ok' when p ->> 'status' = 'Active' and (p ->> 'days')::int < 0 then 'bad' end,
        'facts', jsonb_build_array(jsonb_build_array('Board meeting', _gc_day((p ->> 'meeting_date')::date)), jsonb_build_array('Sample', case when (p ->> 'sample')::boolean then 'Sample data' end)),
        'actions', case when mgr then jsonb_build_array(_gc_a('change', 'Change', 'save_priority', jsonb_build_object('p_id', p ->> 'id', 'p_fields', '{}'::jsonb), jsonb_build_array(
          _gc_f('kind', 'Kind', 'choice', true, p ->> 'kind', jsonb_build_object('arg', 'p_fields.kind', 'options', kinds)),
          _gc_f('title', 'Title', 'text', true, p ->> 'title', '{"arg": "p_fields.title"}'),
          _gc_f('owner', 'Owner', 'choice', false, p ->> 'owner', '{"arg": "p_fields.owner", "blank": "empty", "none": "No one named", "list": "owners"}'),
          _gc_f('department', 'Department', 'text', false, p ->> 'department', '{"arg": "p_fields.department", "blank": "empty"}'),
          _gc_f('due_on', 'Date', 'date', false, p ->> 'due_on', '{"arg": "p_fields.due_on", "blank": "empty"}'),
          _gc_f('target_meeting', 'Board meeting it is headed for', 'choice', false, p ->> 'target_meeting', '{"arg": "p_fields.target_meeting", "blank": "empty", "none": "None", "list": "meetings"}'),
          _gc_f('status', 'Status', 'choice', true, p ->> 'status', jsonb_build_object('arg', 'p_fields.status', 'options', _gc_words(array['Active', 'Done', 'Dropped']))),
          _gc_f('note', 'Note', 'long', false, p ->> 'note', '{"arg": "p_fields.note", "blank": "empty"}')),
          '{"title": "Change the priority", "submit": "Save", "done": "Saved."}')) end)) order by p ->> 'due_on' nulls last), '[]')
      from jsonb_array_elements(coalesce(o -> 'priorities', '[]')) p),
    'No priorities listed. The superintendent''s and the Board''s priorities, initiatives and coming decisions go here.',
    jsonb_build_object('actions', case when mgr then jsonb_build_array(_gc_a('priority', 'Add a priority', 'save_priority', '{"p_id": null, "p_fields": {}}', jsonb_build_array(
          _gc_f('kind', 'Kind', 'choice', true, 'Superintendent priority', jsonb_build_object('arg', 'p_fields.kind', 'options', kinds)),
          _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_fields.title"}'),
          _gc_f('owner', 'Owner', 'choice', false, null, '{"arg": "p_fields.owner", "blank": "empty", "none": "No one named", "list": "owners"}'),
          _gc_f('department', 'Department', 'text', false, null, '{"arg": "p_fields.department", "blank": "empty"}'),
          _gc_f('due_on', 'Date', 'date', false, null, '{"arg": "p_fields.due_on", "blank": "empty"}'),
          _gc_f('target_meeting', 'Board meeting it is headed for', 'choice', false, null, '{"arg": "p_fields.target_meeting", "blank": "empty", "none": "None", "list": "meetings"}'),
          _gc_f('note', 'Note', 'long', false, null, '{"arg": "p_fields.note", "blank": "empty"}')),
          '{"submit": "Save", "done": "Saved."}')) end));
  secs := secs || _gc_sec('Work already scheduled',
      (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'load-' || (m ->> 'id'), 'title', _gc_day((m ->> 'date')::date) || ', ' || (m ->> 'kind'),
          'detail', _gc_n((m ->> 'items')::int, 'item', 'items') || ', ' || (m ->> 'approvals') || ' for approval' || coalesce(' · ' || _gc_money((m ->> 'amount')::numeric), ''),
          'status', case when (w ->> 'usual_items') is not null and (m ->> 'items')::numeric > (w ->> 'usual_items')::numeric * 1.5 then 'Heavier than usual' end, 'tone', 'warn')) order by m ->> 'date'), '[]')
         from jsonb_array_elements(coalesce(w -> 'meetings', '[]')) m)
      || (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'month-' || k, 'title', x ->> 'month',
          'detail', nullif(concat_ws(' · ', case when (x ->> 'meetings')::int > 0 then _gc_n((x ->> 'meetings')::int, 'meeting', 'meetings') end,
                              case when (x ->> 'calendar')::int > 0 then _gc_n((x ->> 'calendar')::int, 'calendar entry', 'calendar entries') || ' due' end,
                              case when (x ->> 'directives')::int > 0 then _gc_n((x ->> 'directives')::int, 'directive', 'directives') || ' due' end,
                              case when (x ->> 'policy_reviews')::int > 0 then _gc_n((x ->> 'policy_reviews')::int, 'policy review', 'policy reviews') || ' due' end), ''))) order by k), '[]')
         from jsonb_array_elements(coalesce(w -> 'months', '[]')) with ordinality y(x, k)),
    'No meeting is planned.', jsonb_build_object('footer', 'What is on the calendar now, beside what recent meetings carried. This is a count of scheduled work, not a prediction. The last '
      || _gc_n((w ->> 'meetings_counted')::int, 'meeting', 'meetings') || ' held carried ' || coalesce('about ' || _gc_n((w ->> 'usual_items')::int, 'item', 'items') || ' each', 'no items on record')
      || '. ' || _gc_n((w ->> 'unplaced')::int, 'proposed item is', 'proposed items are') || ' on no agenda yet.'));
  return jsonb_build_object('title', 'Workspace', 'intro', 'This morning, ' || _gc_day((o ->> 'today')::date) || '. ' || coalesce(o ->> 'assembled', ''),
    'tiles', jsonb_build_array(
      _gc_tile('Risks on the radar', jsonb_array_length(risks)::text,
               case when exists (select 1 from jsonb_array_elements(risks) r where r ->> 'severity' = 'High') then 'bad' when jsonb_array_length(risks) > 0 then 'warn' end,
               (select count(*) from jsonb_array_elements(risks) r where r ->> 'severity' = 'High')::text || ' high'),
      _gc_tile('Dates in the next two weeks', jsonb_array_length(coalesce(o -> 'deadlines', '[]'))::text),
      _gc_tile('Board directives open', coalesce(c ->> 'directives_open', '0'), case when coalesce((c ->> 'directives_overdue')::int, 0) > 0 then 'bad' end,
               coalesce(c ->> 'directives_overdue', '0') || ' past due', '{"screen": "Directives"}'),
      _gc_tile('Trustee questions waiting', coalesce(c ->> 'questions_waiting', '0'), case when coalesce((c ->> 'questions_waiting')::int, 0) > 0 then 'warn' end, null, '{"screen": "Trustee questions"}'),
      _gc_tile('With legal review', coalesce(c ->> 'legal_reviews', '0'), null, 'assessments and policy findings')),
    'actions', '[]'::jsonb, 'sections', secs,
    'lists', jsonb_build_object('owners', _gc_opts(o -> 'people', 'id', 'name'), 'meetings', _gc_opts(o -> 'meeting_choices', 'id', 'label')));
end $$;

-- ================================================================================================ Board: Meeting briefing
create or replace function _gc_g_briefing(p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; m jsonb; v jsonb; mo jsonb;
begin
  o := governance_meeting_briefing(case when p_ref ~ '^[0-9a-f-]{36}$' then p_ref::uuid end);
  if o is null then return null; end if;
  if not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('title', 'Meeting briefing', 'intro', coalesce(o ->> 'reason', 'No meeting is planned.'), 'sections', '[]'::jsonb);
  end if;
  m := o -> 'meeting'; v := coalesce(o -> 'overview', '{}'); mo := coalesce(o -> 'money', '{}');
  return jsonb_build_object('title', 'Briefing: ' || _gc_day((m ->> 'date')::date) || ' ' || (m ->> 'kind') || ' meeting',
    'intro', 'I' || substr(_gc_in((m ->> 'days')::int), 2) || coalesce(' · ' || (m ->> 'place'), '') || '. ' || coalesce(o ->> 'assembled', ''),
    'note', 'Agenda: ' || case when m ->> 'status' = 'Posted' then 'posted, version ' || (m ->> 'agenda_version') else 'not posted' end
            || '. Packet: ' || coalesce(lower(o -> 'packet' ->> 'status') || case when (o -> 'packet' ->> 'out_of_date')::boolean then ', out of date' else '' end, 'none built')
            || '. A closed-session item is counted below and appears nowhere else in this briefing.',
    'pick', case when jsonb_array_length(coalesce(o -> 'choices', '[]')) > 1 then jsonb_build_object('label', 'Meeting', 'ref', m ->> 'id', 'options', _gc_opts(o -> 'choices', 'id', 'label')) end,
    'tiles', jsonb_build_array(_gc_tile('Items', coalesce(v ->> 'items', '0'), null, coalesce(v ->> 'ready', '0') || ' ready'),
      _gc_tile('For approval', coalesce(v ->> 'approvals', '0'), null, coalesce(v ->> 'consent', '0') || ' on consent'),
      _gc_tile('Money on the agenda', coalesce(_gc_money((mo ->> 'total')::numeric), 'None'), null, _gc_n((mo ->> 'items')::int, 'item', 'items') || ' with an amount'),
      _gc_tile('Closed-session items', coalesce(v ->> 'closed', '0'), null, 'counted, never described here')),
    'sections', jsonb_build_array(
      _gc_sec('Decisions expected', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', coalesce(d ->> 'id', 'decision-' || k), 'title', d ->> 'title',
          'detail', concat_ws(' · ', d ->> 'section', d ->> 'department'), 'value', _gc_money((d ->> 'amount')::numeric),
          'facts', jsonb_build_array(jsonb_build_array('Staff recommendation', d ->> 'recommendation'), jsonb_build_array('From', d ->> 'funding_source'),
                     jsonb_build_array('Papers', d ->> 'papers')))) order by k), '[]') from jsonb_array_elements(coalesce(o -> 'decisions', '[]')) with ordinality y(d, k)),
        'No item asks the Board to act.', jsonb_build_object('footer', case when jsonb_array_length(coalesce(mo -> 'no_funding_source', '[]')) > 0
          then 'No funding source named: ' || (select string_agg(x, '; ') from jsonb_array_elements_text(mo -> 'no_funding_source') x) end)),
      _gc_sec('Items that deserve a second look', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'look-' || k, 'title', a ->> 'item', 'detail', a ->> 'fact',
          'status', a ->> 'why', 'tone', case when a ->> 'why' = 'Not ready' then 'bad' else 'warn' end)) order by k), '[]') from jsonb_array_elements(coalesce(o -> 'attention', '[]')) with ordinality y(a, k)),
        'No item was flagged by any rule.', '{"footer": "Each line is a fixed rule and a fact from the record. None is a judgment of the item."}'),
      _gc_sec('For the superintendent', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'supt-' || k, 'title', s ->> 'item', 'detail', s ->> 'department',
          'status', 'For approval, with no executive review recorded', 'tone', 'warn')) order by k), '[]') from jsonb_array_elements(coalesce(o -> 'superintendent', '[]')) with ordinality y(s, k)),
        'Every item for approval has a recorded executive review, or the district does not require one.'),
      _gc_sec('Policy on this agenda', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'policy-' || k, 'title', (p ->> 'code') || ' ' || (p ->> 'policy'),
          'detail', concat_ws(' · ', p ->> 'item', p ->> 'origin'), 'status', p ->> 'status')) order by k), '[]') from jsonb_array_elements(coalesce(o -> 'policy', '[]')) with ordinality y(p, k)),
        'No policy revision is on this agenda.'),
      _gc_sec('Questions trustees have asked', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'q-' || k, 'title', q ->> 'question',
          'detail', coalesce('About: ' || (q ->> 'item'), null), 'status', coalesce(q ->> 'answer', 'Waiting for an answer'), 'tone', case when q ->> 'answer' is null then 'warn' end)) order by k), '[]')
          from jsonb_array_elements(coalesce(o -> 'questions', '[]')) with ordinality y(q, k)),
        'No trustee has asked a question about this meeting.', '{"footer": "These are the questions actually asked in the trustee portal. Nothing here guesses what anyone will ask or how anyone will vote."}'),
      _gc_sec('Board directives still open', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'd-' || k, 'title', d ->> 'description',
          'detail', concat_ws(' · ', 'Given ' || _gc_day((d ->> 'from')::date), d ->> 'department'),
          'status', concat_ws(' · ', 'Due ' || _gc_day((d ->> 'due_on')::date), case when (d ->> 'overdue')::boolean then 'Past due' end,
                              case when (d ->> 'reports_here')::boolean then 'Reports at this meeting' end),
          'tone', case when (d ->> 'overdue')::boolean then 'bad' when (d ->> 'reports_here')::boolean then 'warn' end)) order by k), '[]')
          from jsonb_array_elements(coalesce(o -> 'directives', '[]')) with ordinality y(d, k)), 'No directive is open.'),
      _gc_sec('What the Board did before on these items', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'h-' || k, 'title', h ->> 'item',
          'detail', concat_ws(' · ', _gc_day((h ->> 'date')::date), h ->> 'motion'), 'status', h ->> 'outcome')) order by k), '[]')
          from jsonb_array_elements(coalesce(o -> 'history', '[]')) with ordinality y(h, k)), 'No earlier meeting took up an item with the same source or title.')));
end $$;

-- ================================================================================================ Board: Recordings
-- The meetings and their recordings with a search of what was said, or one recording (ref) with its timestamps and
-- transcript (q finds words in it). The website links to where a recording is kept; so does the phone.
create or replace function _gc_g_recordings(p_ref text, p_q text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; s jsonb; r jsonb; tr jsonb; mt jsonb; rc jsonb; applies text; mg boolean; acts jsonb := '[]'; secs jsonb := '[]'; q text := nullif(trim(coalesce(p_q, '')), '');
        needs_mark boolean; hms jsonb := '{"help": "For example 1:02:05."}';
begin
  if p_ref is null then
    o := governance_recordings();
    if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
    mt := coalesce(o -> 'meetings', '[]'); rc := coalesce(o -> 'recordings', '[]'); applies := o -> 'broadcast' ->> 'applies';
    mg := coalesce((o ->> 'can_manage')::boolean, false);
    if mg then
      acts := jsonb_build_array(_gc_a('file', 'File a recording', 'save_recording', '{"p_id": null}', jsonb_build_array(
        _gc_f('meeting', 'Meeting', 'choice', true, null, jsonb_build_object('arg', 'p_fields.meeting', 'options',
              (select coalesce(jsonb_agg(jsonb_build_object('value', m ->> 'id', 'label', _gc_day((m ->> 'date')::date) || ' · ' || (m ->> 'kind')
                        || case when (m ->> 'recordings')::int > 0 then ' · ' || (m ->> 'recordings') || ' filed' else '' end)), '[]') from jsonb_array_elements(mt) m))),
        _gc_f('kind', 'Audio or video', 'choice', true, 'Video', jsonb_build_object('arg', 'p_fields.kind', 'options', _gc_words(array['Video', 'Audio']))),
        _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_fields.title", "help": "For example: Regular meeting, full video."}'),
        _gc_f('source_url', 'Link to the recording', 'url', true, null, '{"arg": "p_fields.source_url", "help": "Where it is kept or streamed. Must start with https://."}'),
        _gc_f('duration', 'Length', 'text', false, null, '{"arg": "p_fields.duration_seconds", "as": "seconds", "help": "For example 2:05:30."}'),
        _gc_f('recorded_on', 'Recorded on', 'date', false, null, '{"arg": "p_fields.recorded_on", "help": "Blank means the meeting day."}'),
        _gc_f('online_on', 'Day it went online', 'date', false, null, '{"arg": "p_fields.online_on", "help": "Fill this in when the archive is posted."}'),
        _gc_f('note', 'Note', 'long', false, null, '{"arg": "p_fields.note"}')),
        '{"submit": "File", "style": "primary", "done": "Filed.", "intro": "File the link to a recording of a meeting that has been held. This screen does not store the recording itself."}'));
    end if;
    if q is not null then
      s := search_transcripts(q);
      secs := secs || _gc_sec('What was said: ' || q,
        case when coalesce((s ->> 'too_short')::boolean, false) then '[]' else
          (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'hit-' || (h ->> 'id'), 'title', h ->> 'body',
             'detail', concat_ws(' · ', _gc_day((h ->> 'date')::date), (h ->> 'kind') || ' meeting', h ->> 'title', _gc_clock((h ->> 'start')::numeric), h ->> 'speaker', 'Item: ' || (h ->> 'item')),
             'open', jsonb_build_object('screen', 'Recordings', 'ref', h ->> 'recording')))), '[]') from jsonb_array_elements(coalesce(s -> 'hits', '[]')) h) end,
        case when coalesce((s ->> 'too_short')::boolean, false) then 'Type at least two letters.'
             else 'No caption has those words. Closed sessions are not searched, and a meeting with no transcript has nothing to search.' end,
        jsonb_build_object('footer', case when coalesce((s ->> 'total')::int, 0) > jsonb_array_length(coalesce(s -> 'hits', '[]'))
          then format('Showing the latest %s of %s captions. Narrow the words to see the rest.', jsonb_array_length(s -> 'hits'), s ->> 'total')
          else 'This is not the official record.' end));
    end if;
    secs := secs || _gc_sec('Online archive rule', '[]', null, jsonb_build_object('text', case applies
        when 'yes' then 'Applies. The district has confirmed it. The archived recording goes online not later than seven days after it was made. The days are counted from the recording date, or the meeting date when none is filed. ' || coalesce(o -> 'broadcast' ->> 'authority', 'Tex. Gov''t Code §551.128') || '.'
        when 'no' then 'Marked as not applying. The district has said the archived-recording rule does not apply to it. ' || coalesce(o -> 'broadcast' ->> 'authority', 'Tex. Gov''t Code §551.128') || '.'
        else 'Not confirmed. An elected school board of a district with 10,000 or more students must post archived recordings online (' || coalesce(o -> 'broadcast' ->> 'authority', 'Tex. Gov''t Code §551.128')
             || '). The system does not decide whether this district is covered. Ask counsel, then set "The archived-recording rule applies to this district" in Core Settings to yes or no. Until then no deadline is counted.' end))
      || _gc_sec('Transcription', '[]', null, jsonb_build_object('text', coalesce('Provider: ' || (o -> 'provider' ->> 'provider') || '. ', 'No provider connected. ')
        || coalesce(o -> 'provider' ->> 'reason', '') || ' Sending audio to a provider is not part of this screen. A caption file works with any provider, or none. Closed-session material is never sent to a provider.'))
      || _gc_sec('Meetings', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'meeting-' || (m ->> 'id'), 'title', _gc_day((m ->> 'date')::date) || ', ' || (m ->> 'kind'),
          'detail', concat_ws(' · ', case when (m ->> 'recordings')::int > 0 then _gc_n((m ->> 'recordings')::int, 'recording', 'recordings') else 'No recording' end,
                              case when (m ->> 'has_closed')::boolean then 'Had a closed session' end),
          'status', case when m ->> 'online_on' is not null then 'Online ' || _gc_day((m ->> 'online_on')::date)
                         when applies <> 'yes' then case when (m ->> 'recordings')::int > 0 then 'Not online yet' end
                         when (m ->> 'days_to_due')::int < 0 then _gc_n(-(m ->> 'days_to_due')::int, 'day', 'days') || ' late'
                         else 'Due ' || _gc_day((m ->> 'due')::date) end,
          'tone', case when m ->> 'online_on' is not null then 'ok' when applies = 'yes' and (m ->> 'days_to_due')::int < 0 then 'bad'
                       when (m ->> 'recordings')::int = 0 then 'warn' when applies = 'yes' and (m ->> 'days_to_due')::int <= 3 then 'warn' end,
          'open', case when (m ->> 'recordings')::int > 0 then jsonb_build_object('screen', 'Recordings', 'ref', (select x ->> 'id' from jsonb_array_elements(rc) x where x ->> 'meeting' = m ->> 'id' limit 1))
                       else jsonb_build_object('screen', 'Meetings', 'ref', m ->> 'id') end)) order by m ->> 'date' desc), '[]') from jsonb_array_elements(mt) m),
        'No Board meeting has been held in the last 13 months.')
      || _gc_sec('Recordings', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', x ->> 'title',
          'detail', concat_ws(' · ', _gc_day((x ->> 'meeting_date')::date), x ->> 'kind', _gc_clock((x ->> 'duration')::numeric)),
          'status', concat_ws(' · ', coalesce('Online ' || _gc_day((x ->> 'online_on')::date), 'Not online yet'),
                              case when coalesce((x ->> 'cues')::int, 0) > 0 then _gc_n((x ->> 'cues')::int, 'caption', 'captions')
                                   || case when coalesce((x ->> 'left_out')::int, 0) > 0 then ' (' || (x ->> 'left_out') || ' left out)' else '' end else 'No captions' end),
          'open', jsonb_build_object('screen', 'Recordings', 'ref', x ->> 'id'))) order by x ->> 'meeting_date' desc), '[]') from jsonb_array_elements(rc) x),
        'No recording is filed yet.');
    return jsonb_build_object('title', 'Recordings and transcripts',
      'intro', 'Where each Board meeting''s recording is, what was said when, and whether the archive is online on time.',
      'note', 'A transcript is a convenience. It is not the official record: the minutes, approved by the Board, are. Captions inside a closed session are left out, and the text of a closed session is never kept here.',
      'search', jsonb_build_object('prompt', 'Search what was said', 'q', q),
      'tiles', jsonb_build_array(_gc_tile('Meetings held', jsonb_array_length(mt)::text, null, 'in the last 13 months'),
        _gc_tile('With a recording', (select count(*) from jsonb_array_elements(mt) m where (m ->> 'recordings')::int > 0)::text),
        _gc_tile('With no recording', (select count(*) from jsonb_array_elements(mt) m where coalesce((m ->> 'recordings')::int, 0) = 0)::text,
                 case when exists (select 1 from jsonb_array_elements(mt) m where coalesce((m ->> 'recordings')::int, 0) = 0) then 'warn' else 'ok' end),
        _gc_tile('With a transcript', (select count(distinct x ->> 'meeting') from jsonb_array_elements(rc) x where coalesce((x ->> 'cues')::int, 0) > 0)::text))
        || case when applies = 'yes' then jsonb_build_array(_gc_tile('Archive late',
             (select count(*) from jsonb_array_elements(mt) m where m ->> 'online_on' is null and (m ->> 'days_to_due')::int < 0)::text,
             case when exists (select 1 from jsonb_array_elements(mt) m where m ->> 'online_on' is null and (m ->> 'days_to_due')::int < 0) then 'bad' else 'ok' end,
             'not online within seven days')) else '[]' end,
      'actions', acts, 'sections', secs);
  end if;

  if p_ref !~ '^[0-9a-f-]{36}$' then return null; end if;
  o := governance_recording(p_ref::uuid);
  if o is null or o -> 'recording' is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  r := o -> 'recording'; tr := o -> 'transcript'; mg := coalesce((o ->> 'can_manage')::boolean, false);
  needs_mark := coalesce((r ->> 'has_closed')::boolean, false) and not coalesce((r ->> 'closed_marked')::boolean, false);
  if mg then
    acts := jsonb_build_array(
      _gc_a('details', 'Change details', 'save_recording', jsonb_build_object('p_id', r ->> 'id', 'p_fields', '{}'::jsonb), jsonb_build_array(
        _gc_f('title', 'Title', 'text', true, r ->> 'title', '{"arg": "p_fields.title"}'),
        _gc_f('source_url', 'Link to the recording', 'url', false, r ->> 'source_url', '{"arg": "p_fields.source_url", "blank": "empty", "help": "Must start with https://."}'),
        _gc_f('duration', 'Length', 'text', false, _gc_clock((r ->> 'duration')::numeric), '{"arg": "p_fields.duration_seconds", "as": "seconds", "help": "For example 1:02:05."}'),
        _gc_f('online_on', 'Day it went online', 'date', false, r ->> 'online_on', '{"arg": "p_fields.online_on"}'),
        _gc_f('note', 'Note', 'long', false, r ->> 'note', '{"arg": "p_fields.note", "blank": "empty"}')),
        '{"title": "Change the recording", "submit": "Save", "done": "Saved."}'),
      _gc_a('mark', 'Add a timestamp', 'save_mark', jsonb_build_object('p_recording', r ->> 'id'), jsonb_build_array(
        _gc_f('kind', 'What it marks', 'choice', true, 'Item', jsonb_build_object('arg', 'p_kind', 'options', _gc_words(array['Item', 'Motion', 'Closed session', 'Note']))),
        _gc_f('at', 'Starts at', 'text', true, null, '{"arg": "p_at", "as": "seconds"}' ::jsonb || hms),
        _gc_f('to', 'For a closed session: comes back to open session at', 'text', false, null,
              '{"arg": "p_to", "as": "seconds", "when": {"field": "kind", "is": "Closed session"}, "help": "The captions between the two times are left out."}'),
        _gc_f('item', 'Which item', 'choice', false, null, jsonb_build_object('arg', 'p_item', 'none', 'Not an item', 'options', coalesce(o -> 'items', '[]'), 'when', '{"field": "kind", "is": "Item"}'::jsonb)),
        _gc_f('motion', 'Which motion', 'choice', false, null, jsonb_build_object('arg', 'p_motion', 'none', 'Not a motion', 'options', coalesce(o -> 'motions', '[]'), 'when', '{"field": "kind", "is": "Motion"}'::jsonb)),
        _gc_f('label', 'Words for the note (optional for the others)', 'text', false, null, '{"arg": "p_label"}')),
        '{"submit": "Add", "done": "Added. Captions blanked inside a closed range: {blanked}.", "intro": "A closed session is marked here only as a time range. Nothing said in it is written down on this screen."}'),
      _gc_a('captions', 'Load a caption file', 'load_transcript', jsonb_build_object('p_recording', r ->> 'id', 'p_open_only', false),
        case when needs_mark then jsonb_build_array(_gc_f('oo', 'This meeting had a closed session', 'choice', true, null, jsonb_build_object('arg', 'p_open_only', 'as', 'bool',
            'options', '[{"value": "true", "label": "This recording stops when the Board goes into closed session"}]'::jsonb,
            'help', 'Otherwise cancel and mark where the closed session runs on the recording. K12 Stack will not load captions that may include it.'))) else '[]'::jsonb end
        || jsonb_build_array(_gc_f('note', 'Where the captions came from', 'text', false, null, '{"arg": "p_note", "help": "For example: exported from the meeting host."}')),
        '{"kind": "captions", "style": "primary", "submit": "Load the captions", "done": "Captions loaded: {cues}. Left out inside a closed session: {left_out}.", "intro": "Choose the caption file from the meeting host or the video service (WebVTT, SubRip or a list of timestamps and lines). It is read on the phone; only the captions are sent. A new file replaces the current transcript. The earlier one is kept but never shown or searched."}'));
  end if;
  secs := secs || _gc_sec('The recording', jsonb_build_array(_gc_row(jsonb_build_object('id', 'recording', 'title', r ->> 'title',
      'detail', concat_ws(' · ', (r ->> 'kind') || ' recording of the ' || _gc_day((r ->> 'meeting_date')::date) || ' ' || (r ->> 'meeting_kind') || ' meeting',
                          _gc_clock((r ->> 'duration')::numeric) || ' long', 'recorded ' || _gc_day((r ->> 'recorded_on')::date),
                          coalesce('online since ' || _gc_day((r ->> 'online_on')::date), 'not online yet')),
      'facts', jsonb_build_array(jsonb_build_array('Note', r ->> 'note'), jsonb_build_array('Sample', case when (r ->> 'sample')::boolean then 'Sample data' end)),
      'link', case when r ->> 'source_url' ~ '^https://' then r ->> 'source_url' end, 'link_label', 'Open the recording',
      'open', jsonb_build_object('screen', 'Meetings', 'ref', r ->> 'meeting')))),
      null, jsonb_build_object('footer', case when r ->> 'source_url' is null then 'Filed as a document.' end));
  secs := secs || _gc_sec('Timestamps', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', k ->> 'id',
      'title', _gc_clock((k ->> 'at')::numeric) || coalesce(' to ' || _gc_clock((k ->> 'to')::numeric), '') || ' · ' || (k ->> 'kind'),
      'detail', k ->> 'label', 'tone', case when k ->> 'kind' = 'Closed session' then 'warn' end,
      'actions', case when mg and (k ->> 'kind' <> 'Closed session' or coalesce((o ->> 'can_closed')::boolean, false)) then jsonb_build_array(
        _gc_a('strike', 'Strike', 'strike_mark', jsonb_build_object('p_mark', k ->> 'id'), jsonb_build_array(_gc_f('why', 'What was wrong with it', 'long', true, null, '{"arg": "p_reason"}')),
              '{"title": "Strike this mark", "submit": "Strike", "style": "destructive", "done": "Struck. It stays on file.", "intro": "The mark stays on file with your reason."}')) end))
      order by (k ->> 'at')::numeric), '[]') from jsonb_array_elements(coalesce(o -> 'marks', '[]')) k),
    'No timestamps yet. Mark where each agenda item and motion starts so the transcript can be read by item.',
    jsonb_build_object('footer', case when needs_mark then 'This meeting had a closed session, and no closed range is marked on this recording. Mark where the Board went into and came out of closed session before you load captions. ' else '' end
      || 'A closed range tells the system to leave out every caption inside it. A mark entered in error is struck, with the reason, and stays on file.'));
  secs := secs || _gc_sec('Transcript' || coalesce(': ' || q, ''), case when tr is null then '[]' else
      (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', g ->> 'id', 'title', g ->> 'body',
        'detail', concat_ws(' · ', _gc_clock((g ->> 'start')::numeric), g ->> 'speaker', 'Item: ' || (g ->> 'item'), case when (g ->> 'edited')::boolean then 'Corrected' end),
        'actions', case when mg then jsonb_build_array(_gc_a('fix', 'Correct', 'correct_segment', jsonb_build_object('p_segment', g ->> 'id'),
            jsonb_build_array(_gc_f('body', 'Caption at ' || _gc_clock((g ->> 'start')::numeric), 'long', true, g ->> 'body', '{"arg": "p_body"}')),
            '{"title": "Correct a caption", "submit": "Save", "done": "Corrected. The original wording is kept.", "intro": "The original wording is kept with the correction. The transcript still is not the official record."}')) end))
        order by (g ->> 'start')::numeric), '[]')
         from jsonb_array_elements(coalesce(o -> 'segments', '[]')) g
        where q is null or position(lower(q) in lower(coalesce(g ->> 'speaker', '') || ' ' || (g ->> 'body'))) > 0) end,
    case when tr is null then 'No captions are loaded. Export a caption file (WebVTT or SubRip) from the meeting host or the video service and load it here. It works with no transcription provider.'
         else 'No caption matches.' end,
    jsonb_build_object('footer', case when tr is not null then 'Not the official record. Loaded ' || coalesce(_gc_when((tr ->> 'loaded_at')::timestamptz), '') || coalesce(' by ' || (tr ->> 'loaded_by'), '')
      || coalesce(' from a ' || (tr ->> 'format') || ' file', '') || '. ' || _gc_n((tr ->> 'cues')::int, 'caption', 'captions')
      || case when coalesce((tr ->> 'left_out')::int, 0) > 0 then '; ' || _gc_n((tr ->> 'left_out')::int, 'caption', 'captions') || ' left out inside a closed session' else '' end
      || case when coalesce((tr ->> 'edited')::int, 0) > 0 then '; ' || _gc_n((tr ->> 'edited')::int, 'caption', 'captions') || ' corrected' else '' end
      || case when (tr ->> 'open_only')::boolean then '; open part only' else '' end || '.' || coalesce(' ' || (tr ->> 'note'), '') end));
  return jsonb_build_object('title', r ->> 'title',
    'intro', (r ->> 'kind') || ' recording of the ' || _gc_day((r ->> 'meeting_date')::date) || ' ' || (r ->> 'meeting_kind') || ' meeting.',
    'note', 'A transcript is a convenience. It is not the official record: the minutes, approved by the Board, are.',
    'search', case when tr is not null then jsonb_build_object('prompt', 'Find in this transcript', 'q', q) end,
    'actions', acts, 'sections', secs);
end $$;

-- ================================================================================================ Board: Closed sessions
-- Exactly what the website shows each role (governance_closed_records): the record the law requires for each closed
-- meeting, as a fingerprint and the place the original is kept. Opening a record is logged with its reason.
create or replace function _gc_g_closed() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := governance_closed_records(); al jsonb; mg boolean; rd boolean;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  al := coalesce(o -> 'sections', '[]'); mg := coalesce((o ->> 'can_manage')::boolean, false); rd := coalesce((o ->> 'can_read')::boolean, false);
  return jsonb_build_object('title', 'Closed sessions', 'private', true,
    'intro', 'The record the law requires for each closed meeting. Only a fingerprint of the file and the place the original is kept are filed here.',
    'note', 'K12 Stack never holds a closed-session recording or certified agenda, and nothing said in a closed session goes to an AI provider. Who else may see a closed-session record, and when, is a legal question this screen does not answer: ask counsel.',
    'tiles', jsonb_build_array(
      _gc_tile('Closed sections', jsonb_array_length(al)::text, null, 'meetings held, last 13 months'),
      _gc_tile('No record on file', (select count(*) from jsonb_array_elements(al) x where not (x ->> 'attorney_only')::boolean and jsonb_array_length(x -> 'records') = 0)::text,
               case when exists (select 1 from jsonb_array_elements(al) x where not (x ->> 'attorney_only')::boolean and jsonb_array_length(x -> 'records') = 0) then 'bad' else 'ok' end),
      _gc_tile('With a record', (select count(*) from jsonb_array_elements(al) x where jsonb_array_length(x -> 'records') > 0)::text),
      _gc_tile('Attorney consultation', (select count(*) from jsonb_array_elements(al) x where (x ->> 'attorney_only')::boolean)::text, null, 'no record required'),
      _gc_tile('Action pending', (select count(*) from jsonb_array_elements(al) x where exists (select 1 from jsonb_array_elements(x -> 'records') r where (r ->> 'action_pending')::boolean))::text,
               case when exists (select 1 from jsonb_array_elements(al) x, jsonb_array_elements(x -> 'records') r where (r ->> 'action_pending')::boolean) then 'warn' end)),
    'sections', jsonb_build_array(
      _gc_sec('What the law says', '[]', null, jsonb_build_object('text', 'A certified agenda or a recording is required for each closed meeting, except a private consultation with the attorney ('
        || coalesce(o ->> 'authority_record', 'Tex. Gov''t Code §551.103') || '). It is kept for at least two years after the meeting (' || coalesce(o ->> 'authority_keep', 'Tex. Gov''t Code §551.104')
        || '), and longer while an action about the session is pending. This is not legal advice. Which section a closed session was held under is named on the agenda by a person.')),
      _gc_sec('Closed sections', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'section', 'title', x ->> 'title',
          'detail', _gc_day((x ->> 'date')::date) || ' ' || (x ->> 'meeting_kind') || ' meeting · ' || coalesce('Held under ' || (x ->> 'closed_under'), 'Section not named on the agenda'),
          'status', case when jsonb_array_length(x -> 'records') > 0 then _gc_n(jsonb_array_length(x -> 'records'), 'record', 'records') || ' on file'
                         when (x ->> 'attorney_only')::boolean then 'No record required: a private consultation with the attorney, as named on the agenda'
                         else 'No record on file' end,
          'tone', case when jsonb_array_length(x -> 'records') > 0 then 'ok' when (x ->> 'attorney_only')::boolean then null else 'bad' end,
          'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', (r ->> 'kind') || ', kept until ' || _gc_day((r ->> 'kept_until')::date) || case when (r ->> 'action_pending')::boolean then ' · Action pending' else '' end,
                       'detail', 'Filed ' || _gc_when((r ->> 'filed_at')::timestamptz) || coalesce(' by ' || (r ->> 'filed_by'), '') || case when coalesce((r ->> 'opens')::int, 0) > 0 then ' · opened ' || _gc_n((r ->> 'opens')::int, 'time', 'times') else '' end)), '[]')
                     from jsonb_array_elements(x -> 'records') r),
          'actions', (case when mg then jsonb_build_array(_gc_a('file', 'File a record', 'file_closed_record', jsonb_build_object('p_section', x ->> 'section'), jsonb_build_array(
                         _gc_f('kind', 'Kind of record', 'choice', true, 'Certified agenda', jsonb_build_object('arg', 'p_kind', 'options', _gc_words(array['Certified agenda', 'Recording']))),
                         _gc_f('sha', 'Fingerprint (SHA-256)', 'sha256', true, null, '{"arg": "p_sha256", "help": "Choose the file and its fingerprint is worked out on the phone; the file is not sent. Or paste the 64 characters."}'),
                         _gc_f('kept_at', 'Where the original is kept', 'text', true, null, '{"arg": "p_kept_at", "help": "The place only, such as a locked cabinet or a vault shelf. Not the contents."}'),
                         _gc_f('kept_until', 'Keep until', 'date', false, null, jsonb_build_object('arg', 'p_kept_until', 'help', 'Blank means ' || _gc_day((x ->> 'least_until')::date) || ', two years after the meeting. That is the least the law allows.')),
                         _gc_f('note', 'Note', 'long', false, null, '{"arg": "p_note", "help": "Do not write anything that was said in the session."}')),
                         jsonb_build_object('submit', 'File', 'style', case when jsonb_array_length(x -> 'records') = 0 and not (x ->> 'attorney_only')::boolean then 'primary' end,
                           'done', 'Filed. Kept until {kept_until}.', 'intro', (x ->> 'title') || ', ' || _gc_day((x ->> 'date')::date) || '. Only the fingerprint and the place are kept. The file never leaves where it is.'))) else '[]'::jsonb end)
            || (select coalesce(jsonb_agg(a), '[]') from (
                 select _gc_a('change-' || (r ->> 'id'), 'Change the ' || lower(r ->> 'kind'), 'change_closed_record', jsonb_build_object('p_id', r ->> 'id', 'p_fields', '{}'::jsonb), jsonb_build_array(
                          _gc_f('kept_until', 'Keep until', 'date', false, null, jsonb_build_object('arg', 'p_fields.kept_until', 'blank', 'omit', 'help', 'Now ' || _gc_day((r ->> 'kept_until')::date) || '. It can only be moved later. Leave blank to keep it.')),
                          _gc_f('kept_at', 'New place the original is kept', 'text', false, null, '{"arg": "p_fields.kept_at", "blank": "omit", "help": "Leave blank to keep the place as it is."}'),
                          _gc_f('action', 'An action about this session', 'choice', false, null, '{"arg": "p_fields.action_pending", "as": "bool", "blank": "omit", "none": "No change",
                                "options": [{"value": "true", "label": "One is pending, so the record is kept until it ends"}, {"value": "false", "label": "It has ended"}]}'),
                          _gc_f('action_note', 'What the action is, or how it ended', 'long', false, null, '{"arg": "p_fields.action_note", "blank": "omit", "help": "Needed when you change the action."}'),
                          _gc_f('note', 'Note', 'long', false, null, '{"arg": "p_fields.note", "blank": "omit"}')),
                          jsonb_build_object('title', 'Change the record', 'submit', 'Save', 'done', 'Saved. The change is logged.', 'intro', (x ->> 'title') || ', ' || _gc_day((x ->> 'date')::date) || '.')) a
                   from jsonb_array_elements(x -> 'records') r where mg
                 union all
                 select _gc_a('open-' || (r ->> 'id'), 'Open the ' || lower(r ->> 'kind'), 'open_closed_record', jsonb_build_object('p_id', r ->> 'id'),
                          jsonb_build_array(_gc_f('why', 'Why you are opening it', 'long', true, null, '{"arg": "p_purpose", "help": "At least eight characters. The reason is logged with your name."}')),
                          '{"title": "Open the record", "submit": "Open", "kind": "reveal", "done": "Opened. The look is logged.",
                            "reveal": [["Kind", "kind"], ["Where the original is kept", "kept_at"], ["Fingerprint (SHA-256)", "sha256"], ["Kept until", "kept_until"], ["Action pending", "action_pending"], ["About the action", "action_note"], ["Note", "note"]],
                            "intro": "Opening a closed-session record is limited and logged. Who may see it is a question for counsel."}'::jsonb)
                   from jsonb_array_elements(x -> 'records') r where rd) z))) order by x ->> 'date' desc, x ->> 'title'), '[]')
        from jsonb_array_elements(al) x), 'No closed session has been held in the last 13 months.'))
      || case when rd then jsonb_build_array(_gc_sec('Who has looked', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'log-' || k,
            'title', (l ->> 'who') || ': ' || (l ->> 'action'), 'detail', concat_ws(' · ', _gc_when((l ->> 'at')::timestamptz), _gc_day((l ->> 'date')::date), l ->> 'section', l ->> 'kind'),
            'status', l ->> 'purpose', 'tone', case when l ->> 'action' = 'Opened' then 'warn' end)) order by k), '[]') from jsonb_array_elements(coalesce(o -> 'log', '[]')) with ordinality y(l, k)),
          'Nothing has been logged.', '{"footer": "Every filing, change and look is logged, and the log cannot be edited. The last 100 entries are shown."}')) else '[]' end);
end $$;

-- ================================================================================================ Board: Packets
-- The packets by meeting, or one packet (ref) with what is in it and its checks. A person builds and publishes each.
create or replace function _gc_g_packets(p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; ck jsonb; ms jsonb; al jsonb;
begin
  if p_ref is null then
    o := governance_packets();
    if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
    ms := coalesce(o -> 'meetings', '[]');
    al := (select coalesce(jsonb_agg(k), '[]') from jsonb_array_elements(ms) m, jsonb_array_elements(coalesce(m -> 'packets', '[]')) k);
    return jsonb_build_object('title', 'Board packets',
      'intro', 'The packet is what trustees read before a meeting: the published agenda and the papers for the open items. A person builds it and a person publishes it. Closed-session items are never in it.',
      'tiles', jsonb_build_array(_gc_tile('Meetings with an agenda', jsonb_array_length(ms)::text, null, 'published, last 120 days and ahead'),
        _gc_tile('Published packets', (select count(*) from jsonb_array_elements(al) k where k ->> 'status' = 'Published')::text, null, 'one per meeting at most'),
        _gc_tile('Meetings with no published packet', (select count(*) from jsonb_array_elements(ms) m where not exists (select 1 from jsonb_array_elements(coalesce(m -> 'packets', '[]')) k where k ->> 'status' = 'Published'))::text,
                 case when exists (select 1 from jsonb_array_elements(ms) m where not exists (select 1 from jsonb_array_elements(coalesce(m -> 'packets', '[]')) k where k ->> 'status' = 'Published')) then 'warn' end,
                 'trustees have nothing to open'),
        _gc_tile('Trustees', coalesce(o ->> 'trustees', '0'), null, 'on the Board now')),
      'sections', (select coalesce(jsonb_agg(_gc_sec(_gc_day((m ->> 'date')::date) || ' ' || (m ->> 'kind'),
          (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', k ->> 'id', 'title', 'Version ' || (k ->> 'version'),
              'detail', concat_ws(' · ', _gc_n((k ->> 'items')::int, 'item', 'items'), case when (k ->> 'closed_left_out')::int > 0 then (k ->> 'closed_left_out') || ' closed left out' end,
                                  'built ' || _gc_when((k ->> 'built_at')::timestamptz), 'published ' || _gc_when((k ->> 'published_at')::timestamptz),
                                  case when k ->> 'status' = 'Published' then 'opened by ' || (k ->> 'opened') || ' of ' || _gc_n((o ->> 'trustees')::int, 'trustee', 'trustees') end),
              'status', (k ->> 'status') || case when (k ->> 'agenda_changed')::boolean then ' · Agenda changed since' else '' end || coalesce(' · ' || (k ->> 'withdrawn_reason'), ''),
              'tone', case when (k ->> 'agenda_changed')::boolean then 'warn' when k ->> 'status' = 'Published' then 'ok' when k ->> 'status' = 'Withdrawn' then 'bad' end,
              'open', jsonb_build_object('screen', 'Packets', 'ref', k ->> 'id'),
              'actions', case when coalesce((o ->> 'can_publish')::boolean, false) then
                 (case when k ->> 'status' = 'Draft' then jsonb_build_array(_gc_a('publish', 'Publish', 'publish_board_packet', jsonb_build_object('p_packet', k ->> 'id'), '[]',
                    '{"title": "Publish this packet", "submit": "Publish", "style": "primary", "confirm": "Publishing makes it visible to every trustee with a sign-in. A person does this, not the system.", "done": "Published. Trustees who are signed in can open it. An earlier version is marked superseded."}')) else '[]'::jsonb end)
                 || case when k ->> 'status' in ('Draft', 'Published') then jsonb_build_array(_gc_a('withdraw', 'Withdraw', 'withdraw_board_packet', jsonb_build_object('p_packet', k ->> 'id'),
                    jsonb_build_array(_gc_f('why', 'Why it is withdrawn', 'long', true, null, '{"arg": "p_reason", "help": "The reason is kept."}')),
                    '{"title": "Withdraw this packet", "submit": "Withdraw", "style": "destructive", "done": "Withdrawn. Trustees can no longer open it."}')) else '[]'::jsonb end end))
            order by (k ->> 'version')::int desc), '[]') from jsonb_array_elements(coalesce(m -> 'packets', '[]')) k),
          'No packet has been built for this meeting.',
          jsonb_build_object('footer', 'Agenda version ' || coalesce(m ->> 'agenda_version', 'none') || case when (m ->> 'sample')::boolean then '. Sample data.' else '.' end,
            'actions', case when coalesce((o ->> 'can_build')::boolean, false) then jsonb_build_array(_gc_a('build-' || (m ->> 'id'), 'Build a packet', 'build_board_packet',
              jsonb_build_object('p_meeting', m ->> 'id'), jsonb_build_array(_gc_f('note', 'Note for the trustees', 'long', false, null,
                '{"arg": "p_note", "help": "It shows at the top of the packet. Do not write anything from a closed session."}')),
              '{"submit": "Build", "done": "Built version {version} with {items} items; {closed_left_out} closed items left out. It is a draft until a person publishes it.", "intro": "The packet is built from the agenda a person published, and only from its open items."}')) end))
        order by m ->> 'date' desc), '[]') from jsonb_array_elements(ms) m),
      'empty', case when jsonb_array_length(ms) = 0 then 'No meeting has a published agenda yet. Publish an agenda first; a packet is built from it.' end,
      'note', 'Opening a packet is counted, not named: staff see how many trustees have opened it, never which ones.');
  end if;
  if p_ref !~ '^[0-9a-f-]{36}$' then return null; end if;
  o := governance_packet(p_ref::uuid);
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  ck := governance_packet_checks(p_ref::uuid);
  return jsonb_build_object('title', 'Packet ' || (o ->> 'version') || ', ' || _gc_day((o -> 'meeting' ->> 'date')::date) || ' ' || (o -> 'meeting' ->> 'kind') || ' meeting',
    'intro', (o ->> 'status') || '. Built from agenda version ' || coalesce(o ->> 'agenda_version', '') || ' on ' || _gc_day((o ->> 'built_at')::date) || '.',
    'note', nullif(concat_ws(' ', case when (o ->> 'agenda_changed')::boolean then 'The agenda has been reopened or published again since this packet was built. Trustees are told it is out of date. Withdraw it, or build and publish a new one.' end,
                    case when coalesce((o ->> 'closed_left_out')::int, 0) > 0 then _gc_n((o ->> 'closed_left_out')::int, 'closed-session item is', 'closed-session items are') || ' left out. Its title and papers are not in this packet.' end), ''),
    'sections', jsonb_build_array(
      _gc_sec('What is in it', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'item-' || (i ->> 'position'), 'title', (i ->> 'position') || '. ' || (i ->> 'title'),
          'detail', concat_ws(' · ', i ->> 'section', _gc_item_type(i ->> 'action_type')), 'value', _gc_money((i ->> 'amount')::numeric),
          'facts', jsonb_build_array(jsonb_build_array('Summary', i ->> 'summary'), jsonb_build_array('Staff recommendation', i ->> 'recommendation')),
          'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', d ->> 'title', 'detail', left(d ->> 'sha256', 12))), '[]') from jsonb_array_elements(coalesce(i -> 'documents', '[]')) d)))
          order by (i ->> 'position')::int), '[]') from jsonb_array_elements(coalesce(o -> 'items', '[]')) i), 'This packet has no items.'))
      || case when ck is not null and coalesce((ck ->> 'allowed')::boolean, true) then jsonb_build_array(_gc_sec(format('Checks: %s of %s pass', ck ->> 'passed', ck ->> 'checks'),
          (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'check-' || k, 'title', c ->> 'name', 'detail', c ->> 'why',
             'status', case when (c ->> 'ok')::boolean then 'Pass' else 'Look again' end, 'tone', case when (c ->> 'ok')::boolean then 'ok' else 'warn' end,
             'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', f)), '[]') from jsonb_array_elements_text(coalesce(c -> 'failing', '[]')) f))) order by k), '[]')
             from jsonb_array_elements(coalesce(ck -> 'list', '[]')) with ordinality y(c, k)),
          'No checks.', jsonb_build_object('footer', ck ->> 'note'))) else '[]' end
      || jsonb_build_array(_gc_sec('Fingerprint', '[]', null, jsonb_build_object('text', 'A packet is sealed when it is built. Its fingerprint (SHA-256) is ' || coalesce(o ->> 'fingerprint', '') || '.'
           || coalesce(' Note: ' || (o ->> 'note'), '')))));
end $$;

-- ================================================================================================ Board: Trustee questions
create or replace function _gc_g_questions() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := governance_trustee_questions(); qs jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  qs := coalesce(o -> 'questions', '[]');
  return jsonb_build_object('title', 'Trustee questions',
    'intro', 'A trustee asks a question in the trustee portal. It becomes a task for Board Services. The answer goes to every trustee, so no trustee has information the others do not.',
    'tiles', jsonb_build_array(_gc_tile('Waiting for an answer', coalesce(o ->> 'waiting', '0'), case when coalesce((o ->> 'waiting')::int, 0) > 0 then 'warn' end),
      _gc_tile('Answered', (select count(*) from jsonb_array_elements(qs) q where q ->> 'status' = 'Answered')::text, null, 'last 400 days')),
    'sections', jsonb_build_array(_gc_sec('Questions', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', q ->> 'id', 'title', q ->> 'question',
        'detail', concat_ws(' · ', (q ->> 'asked_by') || ', ' || _gc_when((q ->> 'asked_at')::timestamptz), 'About: ' || (q ->> 'item'),
                            case when q ->> 'meeting_date' is not null then _gc_day((q ->> 'meeting_date')::date) || ' meeting' end),
        'status', case when q ->> 'status' = 'Asked' then 'Waiting ' || _gc_n((q ->> 'days')::int, 'day', 'days') else q ->> 'status' end,
        'tone', case when q ->> 'status' = 'Asked' and (q ->> 'days')::int > 7 then 'warn' when q ->> 'status' <> 'Asked' then 'ok' end,
        'facts', jsonb_build_array(jsonb_build_array('Answer', q ->> 'answer'),
                   jsonb_build_array('Answered by', case when q ->> 'answer' is not null then concat_ws(' · ', q ->> 'answered_by', _gc_when((q ->> 'answered_at')::timestamptz)) end)),
        'actions', case when coalesce((o ->> 'can_answer')::boolean, false) and q ->> 'status' = 'Asked' then jsonb_build_array(_gc_a('answer', 'Answer', 'answer_trustee_question',
          jsonb_build_object('p_question', q ->> 'id'), jsonb_build_array(_gc_f('answer', 'Your answer', 'long', true, null,
            '{"arg": "p_answer", "help": "Every trustee will see it. Do not write anything from a closed session."}')),
          jsonb_build_object('title', 'Answer the question', 'submit', 'Send the answer', 'style', 'primary', 'intro', (q ->> 'asked_by') || ' asked: ' || (q ->> 'question'),
            'confirm', 'Every trustee will see this answer, and it can''t be taken back.', 'done', 'Answered. Every trustee can see it now.'))) end))
        order by q ->> 'status' = 'Asked' desc, q ->> 'asked_at' desc), '[]') from jsonb_array_elements(qs) q), 'No trustee has asked a question yet.')));
end $$;

-- ================================================================================================ Board: Training
create or replace function _gc_g_training() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := governance_training(); ms jsonb; reqs jsonb; mg boolean; rc boolean; req_fields jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  ms := coalesce(o -> 'members', '[]'); reqs := coalesce(o -> 'requirements', '[]');
  mg := coalesce((o ->> 'can_manage')::boolean, false); rc := coalesce((o ->> 'can_record')::boolean, false);
  return jsonb_build_object('title', 'Trustee training',
    'intro', 'Each trustee''s oath date, the training the law and the district require, and what each has completed. A person records every completion; nothing is marked done from a sign-in alone.',
    'note', o ->> 'not_built',
    'tiles', jsonb_build_array(_gc_tile('Trustees', jsonb_array_length(ms)::text),
      _gc_tile('With a training item overdue', (select count(*) from jsonb_array_elements(ms) m where exists (select 1 from jsonb_array_elements(coalesce(m -> 'status', '[]')) s where s ->> 'status' = 'Overdue'))::text,
               case when exists (select 1 from jsonb_array_elements(ms) m, jsonb_array_elements(coalesce(m -> 'status', '[]')) s where s ->> 'status' = 'Overdue') then 'bad' end),
      _gc_tile('Without an oath date', (select count(*) from jsonb_array_elements(ms) m where m ->> 'oath_on' is null)::text,
               case when exists (select 1 from jsonb_array_elements(ms) m where m ->> 'oath_on' is null) then 'warn' end, 'no due date can be counted')),
    'sections', jsonb_build_array(
      _gc_sec('The law this tracker counts', case when o -> 'law' is null then '[]' else jsonb_build_array(_gc_row(jsonb_build_object('id', 'law',
          'title', o -> 'law' ->> 'title', 'detail', o -> 'law' ->> 'requires', 'status', o -> 'law' ->> 'authority',
          'facts', jsonb_build_array(jsonb_build_array('Read on', _gc_day((o -> 'law' ->> 'read_on')::date))),
          'link', case when o -> 'law' ->> 'source' ~ '^https://' then o -> 'law' ->> 'source' end, 'link_label', 'Read the law'))) end,
        'The open meetings course is not counted: its rule has not been verified. UNVERIFIED — LEGAL REVIEW REQUIRED.'),
      _gc_sec('Trustees', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', m ->> 'id', 'title', m ->> 'name',
          'detail', concat_ws(' · ', m ->> 'office', coalesce('Oath ' || _gc_day((m ->> 'oath_on')::date), 'Oath date not entered'),
                              case when (m ->> 'linked')::boolean then 'Portal: signed in once' when (m ->> 'email_set')::boolean then 'Portal: email on file' else 'Portal: no email' end),
          'status', case when exists (select 1 from jsonb_array_elements(coalesce(m -> 'status', '[]')) s where s ->> 'status' = 'Overdue') then 'Training overdue'
                         when exists (select 1 from jsonb_array_elements(coalesce(m -> 'status', '[]')) s where s ->> 'status' = 'Due soon') then 'Training due soon' end,
          'tone', case when exists (select 1 from jsonb_array_elements(coalesce(m -> 'status', '[]')) s where s ->> 'status' = 'Overdue') then 'bad'
                       when exists (select 1 from jsonb_array_elements(coalesce(m -> 'status', '[]')) s where s ->> 'status' = 'Due soon') then 'warn' end,
          'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', (s ->> 'name') || ': ' || (s ->> 'status'),
                       'detail', concat_ws(' · ', case when s ->> 'due_on' is not null and s ->> 'status' <> 'Complete' then 'due ' || _gc_day((s ->> 'due_on')::date) end, s ->> 'note'))), '[]')
                     from jsonb_array_elements(coalesce(m -> 'status', '[]')) s)
                   || (select coalesce(jsonb_agg(jsonb_build_object('title', 'Record: ' || coalesce((select s ->> 'name' from jsonb_array_elements(coalesce(m -> 'status', '[]')) s where s ->> 'key' = r ->> 'key'), r ->> 'key'),
                       'detail', concat_ws(' · ', _gc_day((r ->> 'completed_on')::date), (r ->> 'hours') || ' hours', r ->> 'provider',
                                           case when (r ->> 'struck')::boolean then 'Struck: ' || coalesce(r ->> 'struck_reason', '') end))), '[]')
                     from jsonb_array_elements(coalesce(m -> 'records', '[]')) r),
          'actions', (case when mg then jsonb_build_array(_gc_a('access', 'Oath date and email', 'set_trustee_access', jsonb_build_object('p_member', m ->> 'id'), jsonb_build_array(
                        _gc_f('email', 'Email the trustee signs in with', 'email', false, null, '{"arg": "p_email", "help": "The trustee portal opens only for this email, once the trustee has verified it. Leave it blank to close the portal for this trustee."}'),
                        _gc_f('oath', 'Date of the oath of office', 'date', false, m ->> 'oath_on', '{"arg": "p_oath_on", "help": "The 90 days for the open meetings course count from this date."}')),
                        jsonb_build_object('title', 'Oath date and sign-in email', 'submit', 'Save', 'done', 'Saved.', 'intro', (m ->> 'name') || coalesce(', ' || (m ->> 'office'), '')))) else '[]'::jsonb end)
            || (case when rc and jsonb_array_length(coalesce(m -> 'status', '[]')) > 0 then jsonb_build_array(_gc_a('record', 'Record training', 'record_trustee_training', jsonb_build_object('p_member', m ->> 'id', 'p_fields', '{}'::jsonb), jsonb_build_array(
                        _gc_f('key', 'Which requirement', 'choice', true, m -> 'status' -> 0 ->> 'key', jsonb_build_object('arg', 'p_key', 'options', _gc_opts(m -> 'status', 'key', 'name'))),
                        _gc_f('done', 'Date completed', 'date', true, null, '{"arg": "p_fields.completed_on"}'),
                        _gc_f('hours', 'Hours', 'number', true, null, '{"arg": "p_fields.hours", "as": "number"}'),
                        _gc_f('provider', 'Who gave the training', 'text', false, null, '{"arg": "p_fields.provider"}'),
                        _gc_f('note', 'Note', 'long', false, null, '{"arg": "p_fields.note"}')),
                        jsonb_build_object('submit', 'Record', 'style', 'primary', 'done', 'Recorded.', 'intro', (m ->> 'name') || coalesce(', ' || (m ->> 'office'), '')))) else '[]'::jsonb end)
            || (case when rc and exists (select 1 from jsonb_array_elements(coalesce(m -> 'records', '[]')) r where not coalesce((r ->> 'struck')::boolean, false)) then
                  jsonb_build_array(_gc_a('strike', 'Strike a record', 'strike_trustee_training', '{}', jsonb_build_array(
                    _gc_f('id', 'The record', 'choice', true, null, jsonb_build_object('arg', 'p_id', 'options',
                      (select jsonb_agg(jsonb_build_object('value', r ->> 'id', 'label', coalesce((select s ->> 'name' from jsonb_array_elements(coalesce(m -> 'status', '[]')) s where s ->> 'key' = r ->> 'key'), r ->> 'key')
                                                             || ', ' || _gc_day((r ->> 'completed_on')::date)))
                         from jsonb_array_elements(m -> 'records') r where not coalesce((r ->> 'struck')::boolean, false)))),
                    _gc_f('why', 'Why it is struck', 'long', true, null, '{"arg": "p_reason"}')),
                    '{"title": "Strike this record", "submit": "Strike", "style": "destructive", "done": "Struck. The reason is kept.", "intro": "A wrong record is struck with a reason, not deleted. The strike is kept."}')) else '[]'::jsonb end)))
          order by k), '[]') from jsonb_array_elements(ms) with ordinality y(m, k)),
        'No trustee is on the Board in the system yet. Import the board members or add them under Meetings.'),
      _gc_sec('District requirements', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', r ->> 'id', 'title', r ->> 'name',
          'detail', concat_ws(' · ', (r ->> 'hours') || ' hours', coalesce((r ->> 'due_days') || ' days after the oath', 'No due date'), r ->> 'basis'),
          'status', case when (r ->> 'active')::boolean then 'Counted' else 'Not counted' end, 'tone', case when (r ->> 'active')::boolean then 'ok' end,
          'actions', case when mg then jsonb_build_array(_gc_a('change', 'Change', 'save_training_requirement', jsonb_build_object('p_id', r ->> 'id', 'p_fields', '{}'::jsonb), jsonb_build_array(
            _gc_f('name', 'Name', 'text', true, r ->> 'name', '{"arg": "p_fields.name"}'),
            _gc_f('hours', 'Hours', 'number', true, r ->> 'hours', '{"arg": "p_fields.hours", "as": "number"}'),
            _gc_f('due', 'Days after the oath it is due', 'number', false, r ->> 'due_days', '{"arg": "p_fields.due_days_after_oath", "as": "int"}'),
            _gc_f('basis', 'Where it comes from', 'text', false, r ->> 'basis', '{"arg": "p_fields.basis", "help": "For example a board policy number. The system does not check it."}'),
            _gc_f('active', 'Counted', 'choice', true, case when (r ->> 'active')::boolean then 'true' else 'false' end,
                  '{"arg": "p_fields.active", "as": "bool", "options": [{"value": "true", "label": "Yes"}, {"value": "false", "label": "No"}]}')),
            '{"title": "Change the requirement", "submit": "Save", "done": "Saved."}')) end)) order by k), '[]') from jsonb_array_elements(reqs) with ordinality y(r, k)),
        'The district has not added a requirement.', jsonb_build_object('footer', 'Training the district asks of its trustees on top of the law, such as a board policy. The district sets the hours and the days after the oath.',
          'actions', case when mg then jsonb_build_array(_gc_a('requirement', 'Add a requirement', 'save_training_requirement', '{"p_id": null, "p_fields": {}}', jsonb_build_array(
            _gc_f('name', 'Name', 'text', true, null, '{"arg": "p_fields.name"}'),
            _gc_f('hours', 'Hours', 'number', true, null, '{"arg": "p_fields.hours", "as": "number"}'),
            _gc_f('due', 'Days after the oath it is due', 'number', false, null, '{"arg": "p_fields.due_days_after_oath", "as": "int"}'),
            _gc_f('basis', 'Where it comes from', 'text', false, null, '{"arg": "p_fields.basis", "help": "For example a board policy number. The system does not check it."}'),
            _gc_f('active', 'Counted', 'choice', true, 'true', '{"arg": "p_fields.active", "as": "bool", "options": [{"value": "true", "label": "Yes"}, {"value": "false", "label": "No"}]}')),
            '{"submit": "Save", "done": "Saved."}')) end))));
end $$;

-- ================================================================================================ Board: Public page
-- Where the public finds agendas and approved minutes. The website only shows this screen; the choice is in Settings.
create or replace function _gc_g_public() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := governance_public_preview(); pg jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  pg := coalesce(o -> 'page', '{}');
  return jsonb_build_object('title', 'Public page', 'intro', 'Where the public finds agendas, approved minutes and recordings. The district chooses; until it does, the page is closed.',
    'sections', jsonb_build_array(
      _gc_sec('Where it lives', jsonb_build_array(_gc_row(jsonb_build_object('id', 'mode',
        'title', case o ->> 'mode' when 'portal' then 'On the K12 Stack page' when 'link' then 'Linked to the district''s own page' else 'Not chosen yet' end,
        'tone', case when o ->> 'mode' in ('portal', 'link') then 'ok' else 'warn' end,
        'detail', case o ->> 'mode' when 'portal' then 'Visitors see the Board page on the district''s K12 Stack portal.'
                                    when 'link' then 'Visitors are sent to the district''s own page: ' || coalesce(o ->> 'url', 'no address set') || '.'
                                                     || case when not coalesce((pg ->> 'open')::boolean, false) then ' The address must start with https://, so the page stays closed.' else '' end
                                    else 'Choose in Settings: show agendas and minutes on the K12 Stack portal, or link to the district''s own website. Nothing is public until you choose.' end,
        'link', case when o ->> 'mode' = 'link' and o ->> 'url' ~ '^https://\S+$' then o ->> 'url' end, 'link_label', 'Open the district''s page',
        'open', case when o ->> 'mode' = 'unconfirmed' then '{"screen": "Settings"}'::jsonb end))), null,
        '{"footer": "Settings: Where the public finds agendas and minutes, and the address when you link out."}'),
      _gc_sec('What visitors never see', '[]', null, '{"text": "A closed-session item or its papers, draft minutes, a board packet, a trustee''s question or a staff answer, or a recording the district has not filed as online. The public page reads only what is published, approved or filed as online."}'),
      _gc_sec('The trustee portal', jsonb_build_array(_gc_row(jsonb_build_object('id', 'portal', 'title', case when (o ->> 'portal_open')::boolean then 'Open' else 'Closed' end,
        'tone', case when (o ->> 'portal_open')::boolean then 'ok' else 'warn' end,
        'detail', case when (o ->> 'portal_open')::boolean then 'Trustees sign in with the email Board Services has on file.' else 'It opens when at least one trustee has an email on file. Add it under Training.' end)))))
      || case when o ->> 'mode' = 'portal' then jsonb_build_array(_gc_sec('Preview of the public page', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', m ->> 'id',
          'title', _gc_day((m ->> 'date')::date) || ' ' || (m ->> 'kind'),
          'detail', concat_ws(' · ', 'Agenda version ' || (m -> 'agenda' ->> 'version'), case when m -> 'minutes' is not null and jsonb_typeof(m -> 'minutes') <> 'null' then 'Minutes approved' else 'Minutes not approved yet' end,
                              _gc_n(jsonb_array_length(coalesce(m -> 'recordings', '[]')), 'recording', 'recordings')),
          'body', m -> 'agenda' ->> 'body')) order by m ->> 'date' desc), '[]') from jsonb_array_elements(coalesce(pg -> 'meetings', '[]')) m),
        'No meeting has a published agenda yet.')) else '[]' end);
end $$;

-- ================================================================================================ Board: Law changes
-- The website's form for a change in law (changeFields), its answers going into save_law_change's p_fields.
create or replace function _gc_change_fields(c jsonb, sources jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_array(
    _gc_f('kind', 'What it is', 'choice', true, coalesce(c ->> 'kind', 'Enacted law'), jsonb_build_object('arg', 'p_fields.kind', 'options',
          _gc_words(array['Proposed legislation', 'Enacted law', 'Adopted rule', 'Agency guidance', 'Court decision', 'Model policy update']))),
    _gc_f('source', 'Where you read it', 'choice', false, c ->> 'source', jsonb_build_object('arg', 'p_fields.source', 'blank', 'empty', 'none', 'Another source (name it below)',
          'help', 'Only a change read at a listed official source can be verified.',
          'options', (select coalesce(jsonb_agg(jsonb_build_object('value', s ->> 'key', 'label', (s ->> 'name') || case when (s ->> 'official')::boolean then '' else ' (not official)' end)), '[]')
                        from jsonb_array_elements(coalesce(sources, '[]')) s))),
    _gc_f('other_source', 'Other source, if not listed', 'text', false, c ->> 'other_source', '{"arg": "p_fields.other_source", "blank": "empty"}'),
    _gc_f('reference', 'Reference', 'text', true, c ->> 'reference', '{"arg": "p_fields.reference", "help": "The bill number, code section or docket, as the source gives it."}'),
    _gc_f('title', 'Title', 'text', true, c ->> 'title', '{"arg": "p_fields.title"}'),
    _gc_f('source_url', 'Address where you read it (https)', 'url', true, c ->> 'source_url', '{"arg": "p_fields.source_url"}'),
    _gc_f('read_on', 'Day you read it', 'date', true, c ->> 'read_on', '{"arg": "p_fields.read_on"}'),
    _gc_f('effective_on', 'Effective date, from the source', 'date', false, c ->> 'effective_on',
          '{"arg": "p_fields.effective_on", "blank": "empty", "help": "Needed before an enacted law or adopted rule is verified."}'),
    _gc_f('summary', 'What it says, in your words', 'long', false, c ->> 'summary', '{"arg": "p_fields.summary", "blank": "empty"}'),
    _gc_f('terms', 'Words to look for in adopted policies', 'text', false, (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(c -> 'match_terms', '[]')) x),
          '{"arg": "p_fields.match_terms", "as": "list", "help": "Separate with commas, for example: 551.043, Education Code 44.031. The policy audit is a word search for these."}'),
    _gc_f('topics', 'Topics', 'text', false, (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(c -> 'topics', '[]')) x),
          '{"arg": "p_fields.topics", "as": "list", "help": "For example: Open meetings, Purchasing, Finance."}'))
$$;
revoke all on function _gc_change_fields(jsonb, jsonb) from public, anon, authenticated;

-- What a kind of change is, in the words a reader needs before acting on it.
create or replace function _gc_change_weight(k text) returns text
language sql immutable set search_path = public as $$
  select case k when 'Proposed legislation' then 'Not law. It may change or fail.' when 'Enacted law' then 'Law, from its effective date.'
                when 'Adopted rule' then 'An agency rule, from its effective date.' when 'Agency guidance' then 'Guidance. Ask counsel how much weight it carries.'
                when 'Court decision' then 'A court''s decision. Ask counsel whether and how it binds the district.'
                when 'Model policy update' then 'An association''s suggestion. Not law.' else '' end
$$;
revoke all on function _gc_change_weight(text) from public, anon, authenticated;

-- The changes in law and the named sources, or one change (ref) with its impact assessment and findings.
create or replace function _gc_g_law(p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; c jsonb; i jsonb; k jsonb; opn boolean; acts jsonb := '[]'; iacts jsonb := '[]'; src jsonb;
begin
  if p_ref is null then
    o := governance_law_changes();
    if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
    k := coalesce(o -> 'counts', '{}');
    return jsonb_build_object('title', 'Changes in law',
      'intro', 'A person records a change after reading it at its source. A second person verifies it there. Nothing here watches the internet, and nothing is acted on until it is verified.',
      'tiles', jsonb_build_array(_gc_tile('Waiting to be verified', coalesce(k ->> 'recorded', '0'), case when coalesce((k ->> 'recorded')::int, 0) > 0 then 'warn' end, 'read once, not yet checked by a second person'),
        _gc_tile('Verified', coalesce(k ->> 'verified', '0')),
        _gc_tile('Law or rule with no reviewed assessment', coalesce(k ->> 'to_assess', '0'), case when coalesce((k ->> 'to_assess')::int, 0) > 0 then 'warn' end, 'verified enacted laws and adopted rules'),
        _gc_tile('With legal review', coalesce(k ->> 'in_legal_review', '0'))),
      'actions', case when coalesce((o ->> 'can_record')::boolean, false) then jsonb_build_array(_gc_a('record', 'Record a change', 'save_law_change', '{"p_id": null}',
        _gc_change_fields(null, o -> 'sources'), '{"title": "Record a change in law", "submit": "Record", "style": "primary", "done": "Recorded. It waits for a second person to verify it at the source.", "intro": "Record what you read at the source itself, not what a newsletter or a website says about it."}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(
        _gc_sec('Changes', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', (x ->> 'reference') || ': ' || (x ->> 'title'),
            'detail', concat_ws(' · ', x ->> 'kind', _gc_change_weight(x ->> 'kind'), x ->> 'source', case when not (x ->> 'listed')::boolean then 'not a listed source' when not (x ->> 'official')::boolean then 'not an official source' end),
            'status', concat_ws(' · ', x ->> 'status', 'Assessment: ' || coalesce(case when x ->> 'impact' = 'Legal review' then 'with legal review' else lower(x ->> 'impact') end, 'not started'),
                                case when coalesce((x ->> 'findings')::int, 0) > 0 then _gc_n((x ->> 'findings')::int, 'policy', 'policies') || ' found' end),
            'tone', case when x ->> 'status' = 'Verified' then 'ok' when x ->> 'status' = 'Set aside' then null else 'warn' end,
            'facts', jsonb_build_array(jsonb_build_array('Effective', coalesce(_gc_day((x ->> 'effective_on')::date) || coalesce(', ' || _gc_in((x ->> 'days')::int), ''), 'Not on file'))),
            'open', jsonb_build_object('screen', 'Law changes', 'ref', x ->> 'id'))) order by x ->> 'read_on' desc), '[]') from jsonb_array_elements(coalesce(o -> 'changes', '[]')) x),
          'No change has been recorded. When you read of a new law, rule or ruling at one of the sources below, record it here.'),
        _gc_sec('Named sources', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'source-' || (s ->> 'key'), 'title', s ->> 'name', 'detail', s ->> 'publishes',
            'status', case when (s ->> 'official')::boolean then 'Official' else 'Not official: a suggestion, not law' end, 'tone', case when (s ->> 'official')::boolean then 'ok' else 'warn' end,
            'link', case when s ->> 'url' ~ '^https://' then s ->> 'url' end, 'link_label', 'Open the source'))), '[]') from jsonb_array_elements(coalesce(o -> 'sources', '[]')) s),
          'No source is listed.', '{"footer": "Where law, rules and guidance for a Texas district are published. A change read at an official source can be verified; one read anywhere else can be recorded and assessed, and stays unverified."}')));
  end if;

  if p_ref !~ '^[0-9a-f-]{36}$' then return null; end if;
  c := governance_law_change(p_ref::uuid);
  if c is null or not coalesce((c ->> 'allowed')::boolean, true) then return null; end if;
  i := c -> 'impact'; if jsonb_typeof(i) = 'null' then i := null; end if;
  opn := c ->> 'status' <> 'Set aside';
  src := coalesce(governance_law_changes() -> 'sources', '[]');
  if c ->> 'status' = 'Recorded' and coalesce((c ->> 'can_record')::boolean, false) then
    acts := acts || _gc_a('edit', 'Edit', 'save_law_change', jsonb_build_object('p_id', c ->> 'id'), _gc_change_fields(c, src), '{"title": "Edit the record", "submit": "Save", "done": "Saved."}');
  end if;
  if c ->> 'status' = 'Recorded' and coalesce((c ->> 'can_verify')::boolean, false) and not coalesce((c ->> 'mine')::boolean, false) then
    acts := acts || _gc_a('verify', 'I read the source: verify', 'verify_law_change', jsonb_build_object('p_id', c ->> 'id'), '[]',
      jsonb_build_object('style', 'primary', 'title', 'Verify this change', 'submit', 'I read it: verify', 'link', case when c ->> 'source_url' ~ '^https://' then c ->> 'source_url' end,
        'confirm', 'Open the source and check that the reference, what it is and the effective date here are what the source says. Verifying records that you did.',
        'done', 'Verified. The word search found {policies_found} adopted policies using the words given.'));
  end if;
  if opn and coalesce((c ->> 'can_verify')::boolean, false) then
    acts := acts || _gc_a('aside', 'Set aside', 'set_aside_law_change', jsonb_build_object('p_id', c ->> 'id'),
      jsonb_build_array(_gc_f('why', 'Why', 'long', true, null, '{"arg": "p_reason", "help": "For example: it did not pass, it was recorded wrongly, it does not apply to the district."}')),
      '{"title": "Set this change aside", "submit": "Set aside", "style": "destructive", "done": "Set aside. Its open findings and assessment are closed."}');
  end if;
  if opn and coalesce((c ->> 'can_record')::boolean, false) and (i is null or i ->> 'status' = 'Draft') then
    iacts := iacts || _gc_a('assess', case when i is null then 'Write the assessment' else 'Edit' end, 'save_impact', jsonb_build_object('p_change', c ->> 'id', 'p_fields', '{}'::jsonb), jsonb_build_array(
      _gc_f('assessment', 'What changes for the district, in your words', 'long', true, i ->> 'assessment', '{"arg": "p_fields.assessment"}'),
      _gc_f('recommended', 'What you recommend', 'long', false, i ->> 'recommended', '{"arg": "p_fields.recommended", "blank": "empty"}'),
      _gc_f('board_action', 'Does the Board need to act?', 'choice', true, coalesce(i ->> 'board_action', 'Not known'), jsonb_build_object('arg', 'p_fields.board_action', 'options', _gc_words(array['Yes', 'No', 'Not known']))),
      _gc_f('departments', 'Departments affected', 'text', false, (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(i -> 'departments', '[]')) x), '{"arg": "p_fields.departments", "as": "list", "help": "Separate with commas."}'),
      _gc_f('workflows', 'Work affected', 'text', false, i ->> 'workflows', '{"arg": "p_fields.workflows", "blank": "empty"}')),
      jsonb_build_object('title', 'Impact assessment', 'submit', 'Save', 'done', 'Saved.', 'style', case when i is null then 'primary' end,
        'intro', 'A person writes this. K12 Stack does not draft it and does not say what the law requires.'));
  end if;
  if opn and i is not null then
    if i ->> 'status' = 'Draft' and coalesce((c ->> 'can_record')::boolean, false) then
      iacts := iacts || _gc_a('addpolicy', 'Add a policy', 'set_impact_policy', jsonb_build_object('p_change', c ->> 'id', 'p_on', true),
          jsonb_build_array(_gc_f('p', 'Policy', 'choice', true, null, jsonb_build_object('arg', 'p_policy', 'options', _gc_opts(c -> 'policy_choices', 'id', 'label')))), '{"submit": "Add", "done": "Added."}')
        || case when jsonb_array_length(coalesce(i -> 'policies', '[]')) > 0 then jsonb_build_array(_gc_a('removepolicy', 'Remove a policy', 'set_impact_policy', jsonb_build_object('p_change', c ->> 'id', 'p_on', false),
          jsonb_build_array(_gc_f('p', 'Policy', 'choice', true, null, jsonb_build_object('arg', 'p_policy', 'options',
            (select jsonb_agg(jsonb_build_object('value', p ->> 'id', 'label', (p ->> 'code') || ' ' || (p ->> 'title'))) from jsonb_array_elements(i -> 'policies') p)))), '{"submit": "Remove", "done": "Removed."}')) else '[]' end
        || _gc_a('tolegal', 'Send to legal review', 'move_impact', jsonb_build_object('p_change', c ->> 'id', 'p_to', 'Legal review'), '[]',
          '{"style": "primary", "submit": "Send", "confirm": "The assessment cannot be changed while it is with legal review.", "done": "Sent. A legal review task went to the district''s counsel, or to the head of Board Services if no counsel is named."}');
    end if;
    if i ->> 'status' = 'Legal review' and coalesce((c ->> 'can_legal')::boolean, false) and not coalesce((i ->> 'mine')::boolean, false) then
      iacts := iacts || _gc_a('reviewed', 'Record the legal review', 'move_impact', jsonb_build_object('p_change', c ->> 'id', 'p_to', 'Reviewed'),
        jsonb_build_array(_gc_f('note', 'Who reviewed it and what they concluded', 'long', true, null, '{"arg": "p_note"}')),
        '{"style": "primary", "submit": "Record", "done": "Recorded.", "intro": "K12 Stack records the review; it does not perform one."}');
    end if;
    if i ->> 'status' not in ('Draft', 'Closed') and coalesce((c ->> 'can_record')::boolean, false) then
      iacts := iacts || _gc_a('todraft', 'Back to draft', 'move_impact', jsonb_build_object('p_change', c ->> 'id', 'p_to', 'Draft'), '[]', '{"done": "Back to draft. Any recorded legal review is cleared."}');
    end if;
    if i ->> 'status' = 'Reviewed' and i -> 'obligation' is null and coalesce((c ->> 'binding')::boolean, false) and c ->> 'status' = 'Verified' and coalesce((c ->> 'can_prepare')::boolean, false) then
      iacts := iacts || _gc_a('calendar', 'Add a calendar entry', 'add_impact_obligation', jsonb_build_object('p_change', c ->> 'id'), jsonb_build_array(
        _gc_f('title', 'What has to be done', 'text', true, null, '{"arg": "p_title"}'),
        _gc_f('due', 'By when', 'date', true, c ->> 'effective_on', '{"arg": "p_due"}')),
        '{"title": "Add a governance calendar entry", "submit": "Add", "done": "Added to the governance calendar.", "intro": "The entry names this change and its source."}');
    end if;
    if i ->> 'status' <> 'Closed' and coalesce((c ->> 'can_record')::boolean, false) then
      iacts := iacts || _gc_a('close', 'Close', 'move_impact', jsonb_build_object('p_change', c ->> 'id', 'p_to', 'Closed'),
        jsonb_build_array(_gc_f('note', 'Why', 'long', true, null, '{"arg": "p_note", "help": "Done, or no action needed."}')), '{"title": "Close the assessment", "submit": "Close", "done": "Closed."}');
    end if;
  end if;
  return jsonb_build_object('title', (c ->> 'reference') || ': ' || (c ->> 'title'),
    'intro', (c ->> 'kind') || '. ' || _gc_change_weight(c ->> 'kind') || ' ' || (c ->> 'status') || '.',
    'note', 'K12 Stack does not say what it requires of the district; a person writes that below and legal review is recorded.',
    'actions', acts,
    'sections', jsonb_build_array(
      _gc_sec('The record', jsonb_build_array(_gc_row(jsonb_build_object('id', 'record', 'title', coalesce(c ->> 'summary', 'No summary written.'),
        'detail', 'Source: ' || coalesce(c ->> 'source_name', '') || case when not coalesce((c ->> 'listed')::boolean, false) then ' (not a listed source)' when not coalesce((c ->> 'official')::boolean, false) then ' (not an official source)' else '' end
                  || ' · read on ' || _gc_day((c ->> 'read_on')::date) || ' by ' || coalesce(c ->> 'recorded_by', 'someone'),
        'facts', jsonb_build_array(jsonb_build_array('Effective', coalesce(_gc_day((c ->> 'effective_on')::date) || case when c ->> 'status' <> 'Set aside' then coalesce(', ' || _gc_in((c ->> 'days')::int), '') else '' end, 'Not on file')),
                   jsonb_build_array('Words searched in policies', coalesce((select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(c -> 'match_terms', '[]')) x), 'none given')),
                   jsonb_build_array('Topics', (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(c -> 'topics', '[]')) x)),
                   jsonb_build_array('Verified', case when c ->> 'status' = 'Verified' then 'At the source by ' || coalesce(c ->> 'verified_by', '') || ' on ' || _gc_day((c ->> 'verified_at')::date) || '. A verified change is not edited.' end),
                   jsonb_build_array('Set aside', c ->> 'set_aside_reason'),
                   jsonb_build_array('Next step', case when c ->> 'status' = 'Recorded' and coalesce((c ->> 'can_verify')::boolean, false) and coalesce((c ->> 'mine')::boolean, false)
                                                       then 'Someone other than the person who recorded a change verifies it.' end)),
        'link', case when c ->> 'source_url' ~ '^https://' then c ->> 'source_url' end, 'link_label', 'Read it at the source')))),
      _gc_sec('Impact assessment', case when i is null then '[]' else jsonb_build_array(_gc_row(jsonb_build_object('id', 'impact',
        'title', coalesce(i ->> 'assessment', 'Nothing written yet.'), 'status', case when i ->> 'status' = 'Legal review' then 'With legal review' else i ->> 'status' end,
        'tone', case when i ->> 'status' = 'Reviewed' then 'ok' when i ->> 'status' = 'Closed' then null else 'warn' end,
        'detail', 'Written by ' || coalesce(i ->> 'drafted_by', 'someone'),
        'facts', jsonb_build_array(jsonb_build_array('Recommended', i ->> 'recommended'), jsonb_build_array('Board action needed', i ->> 'board_action'),
                   jsonb_build_array('Departments', coalesce((select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(i -> 'departments', '[]')) x), 'none named')),
                   jsonb_build_array('Work affected', i ->> 'workflows'),
                   jsonb_build_array('Legal review', case when i ->> 'legal_note' is not null then 'Recorded by ' || coalesce(i ->> 'legal_reviewed_by', '') || ' on ' || _gc_day((i ->> 'legal_reviewed_at')::date) || '. ' || (i ->> 'legal_note') end),
                   jsonb_build_array('Closed', i ->> 'closed_note'),
                   jsonb_build_array('On the calendar', case when i -> 'obligation' is not null and jsonb_typeof(i -> 'obligation') <> 'null' then (i -> 'obligation' ->> 'title') || ', due ' || _gc_day((i -> 'obligation' ->> 'due_on')::date) end),
                   jsonb_build_array('Next step', case when i ->> 'status' = 'Legal review' and coalesce((c ->> 'can_legal')::boolean, false) and coalesce((i ->> 'mine')::boolean, false) then 'Someone other than the author records the legal review.'
                                                       when i ->> 'status' = 'Reviewed' and not coalesce((c ->> 'binding')::boolean, false) then (c ->> 'kind') || ' puts nothing on the governance calendar from here. Only a verified enacted law or adopted rule does.' end)),
        'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', (p ->> 'code') || ' ' || (p ->> 'title') || ' · ' || (p ->> 'how'),
                    'detail', case when p ->> 'passage' is not null then '"…' || (p ->> 'passage') || '…"' || coalesce(' Matched on the words "' || (p ->> 'matched') || '".', '') end)), '[]')
                  from jsonb_array_elements(coalesce(i -> 'policies', '[]')) p)))) end,
        'No one has written what this means for the district.', jsonb_build_object('actions', case when jsonb_array_length(iacts) > 0 then iacts end)),
      _gc_sec('Possible policy findings from this change', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', f ->> 'id', 'title', (f ->> 'code') || ' ' || (f ->> 'title'),
          'detail', case when f ->> 'passage' is not null then '"…' || (f ->> 'passage') || '…"' || coalesce(' Matched on the words "' || (f ->> 'matched') || '".', '') end,
          'status', f ->> 'status', 'tone', case when f ->> 'status' = 'Confirmed' then 'bad' when f ->> 'status' = 'Possible' then 'warn' end,
          'open', jsonb_build_object('screen', 'Policies', 'ref', f ->> 'policy')))), '[]') from jsonb_array_elements(coalesce(c -> 'findings', '[]')) f),
        case when c ->> 'status' = 'Verified' then case when c ->> 'kind' = 'Proposed legislation' then 'A proposed bill is not searched against adopted policies.' else 'The word search found no adopted policy using these words.' end
             else 'Policies are searched once the change is verified.' end)));
end $$;

-- ================================================================================================ Board: Policy audit
create or replace function _gc_g_audit() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := governance_policy_audit(); fs jsonb; k jsonb; acts jsonb := '[]'; prep boolean; lg boolean;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return null; end if;
  fs := coalesce(o -> 'findings', '[]'); k := coalesce(o -> 'counts', '{}');
  prep := coalesce((o ->> 'can_prepare')::boolean, false); lg := coalesce((o ->> 'can_legal')::boolean, false);
  if coalesce((o ->> 'can_run')::boolean, false) then
    acts := acts || _gc_a('run', 'Run the search', 'run_policy_audit', '{}', '[]', '{"style": "primary", "done": "The search found {new_findings} new possible findings. Each policy and change is raised once."}');
  end if;
  if prep then
    acts := acts || _gc_a('raise', 'Raise a concern', 'raise_policy_finding', '{}', jsonb_build_array(
      _gc_f('p', 'Policy', 'choice', true, null, jsonb_build_object('arg', 'p_policy', 'options', _gc_opts(o -> 'policy_choices', 'id', 'label'))),
      _gc_f('detail', 'What the concern is', 'long', true, null, '{"arg": "p_detail"}')),
      '{"title": "Raise a concern about a policy", "submit": "Raise", "done": "Raised. Someone else records the answer."}');
  end if;
  return jsonb_build_object('title', 'Policy audit',
    'intro', 'A word search of adopted policies for the words given with each verified change in law. Every result is "possible". Whether a policy must change is counsel''s answer, recorded here by a person.',
    'note', format('Searched: %s against %s that have search words. A policy with no text on file cannot be searched. A search that finds nothing does not mean a policy is lawful.',
                   _gc_n((o ->> 'policies_searched')::int, 'adopted policy with text', 'adopted policies with text'), _gc_n((o ->> 'changes_searched')::int, 'verified change', 'verified changes')),
    'tiles', jsonb_build_array(_gc_tile('Possible', coalesce(k ->> 'possible', '0'), case when coalesce((k ->> 'possible')::int, 0) > 0 then 'warn' end, 'found by the search, not yet looked at'),
      _gc_tile('With legal review', coalesce(k ->> 'legal_review', '0')),
      _gc_tile('Confirmed by counsel', coalesce(k ->> 'confirmed', '0'), case when coalesce((k ->> 'confirmed')::int, 0) > 0 then 'bad' end),
      _gc_tile('Dismissed', coalesce(k ->> 'dismissed', '0'), null, 'kept, and not raised again')),
    'actions', acts,
    'sections', jsonb_build_array(_gc_sec('Findings', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', f ->> 'id', 'title', (f ->> 'code') || ' ' || (f ->> 'title'),
        'detail', case when f ->> 'kind' = 'Raised by a person' then coalesce(f ->> 'detail', '') || ' (raised by a person)'
                       else '"…' || coalesce(f ->> 'passage', '') || '…"' || coalesce(' Matched on the words "' || (f ->> 'matched') || '".', '') end,
        'status', (f ->> 'status') || coalesce(' · ' || (f ->> 'risk') || ' risk', ''),
        'tone', case when f ->> 'status' = 'Confirmed' then 'bad' when f ->> 'status' in ('Possible', 'Legal review') then 'warn' end,
        'facts', jsonb_build_array(jsonb_build_array('Department', f ->> 'department'),
                   jsonb_build_array('Change', case when f -> 'change' is not null and jsonb_typeof(f -> 'change') <> 'null' then (f -> 'change' ->> 'reference') || ', ' || (f -> 'change' ->> 'kind') || coalesce(', effective ' || _gc_day((f -> 'change' ->> 'effective_on')::date), '') end),
                   jsonb_build_array('Note', f ->> 'note'), jsonb_build_array('Revision', f -> 'revision' ->> 'status'),
                   jsonb_build_array('Newer version', case when (f ->> 'stale')::boolean then 'The policy has a newer adopted version' end)),
        'open', jsonb_build_object('screen', 'Policies', 'ref', f ->> 'policy'),
        'actions', (case when f ->> 'status' = 'Possible' and prep then jsonb_build_array(_gc_a('legal', 'Send to legal review', 'decide_policy_finding',
                       jsonb_build_object('p_id', f ->> 'id', 'p_to', 'Legal review'), '[]', '{"done": "Sent to legal review."}')) else '[]'::jsonb end)
          || (case when f ->> 'status' in ('Possible', 'Legal review') and lg and not coalesce((f ->> 'mine')::boolean, false) then jsonb_build_array(_gc_a('answer', 'Record the answer', 'decide_policy_finding',
                jsonb_build_object('p_id', f ->> 'id'), jsonb_build_array(
                  _gc_f('to', 'The answer', 'choice', true, null, '{"arg": "p_to", "options": [{"value": "Confirmed", "label": "Confirmed: the policy needs to change"}, {"value": "Dismissed", "label": "Dismissed: no change needed"}]}'),
                  _gc_f('risk', 'Risk, as the reviewer sees it (if confirmed)', 'choice', false, null, jsonb_build_object('arg', 'p_risk', 'none', 'Not set', 'options', _gc_words(array['Low', 'Medium', 'High']),
                        'when', '{"field": "to", "is": "Confirmed"}'::jsonb)),
                  _gc_f('note', 'Who looked at it and what they concluded', 'long', true, null, '{"arg": "p_note"}')),
                '{"title": "Record counsel''s answer", "submit": "Record", "style": "primary", "done": "Recorded.", "intro": "K12 Stack records the answer; it does not give one. A dismissed finding is kept and is not raised again."}')) else '[]'::jsonb end)
          || (case when f ->> 'status' = 'Confirmed' and prep then
                (case when (f -> 'revision') is null or jsonb_typeof(f -> 'revision') = 'null' then
                   case when jsonb_array_length(coalesce(f -> 'revisions', '[]')) > 0 then jsonb_build_array(_gc_a('link', 'Tie to a revision', 'link_finding_revision', jsonb_build_object('p_id', f ->> 'id'),
                     jsonb_build_array(_gc_f('r', 'Revision of this policy', 'choice', true, null, jsonb_build_object('arg', 'p_revision', 'options', _gc_opts(f -> 'revisions', 'id', 'label')))),
                     '{"submit": "Tie", "done": "Tied.", "intro": "A person drafts the revision in the policy library. Nothing here writes policy text."}'))
                   else '[]'::jsonb end else '[]'::jsonb end)
                || jsonb_build_array(_gc_a('close', 'Close', 'decide_policy_finding', jsonb_build_object('p_id', f ->> 'id', 'p_to', 'Closed'),
                     jsonb_build_array(_gc_f('note', 'How it was resolved', 'long', true, null, '{"arg": "p_note"}')), '{"title": "Close the finding", "submit": "Close", "done": "Closed."}'))
              else '[]'::jsonb end)))), '[]') from jsonb_array_elements(fs) f),
        'No findings. Verify a change in law that has search words, or run the search.'))
      || case when jsonb_array_length(coalesce(o -> 'review_overdue', '[]')) > 0 then jsonb_build_array(_gc_sec('Review overdue', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'late-' || (p ->> 'id'),
           'title', (p ->> 'code') || ' ' || (p ->> 'title'), 'detail', 'Review was due ' || _gc_day((p ->> 'next_review_on')::date), 'status', (p ->> 'days_late') || ' days late', 'tone', 'bad',
           'open', jsonb_build_object('screen', 'Policies', 'ref', p ->> 'id')))) from jsonb_array_elements(o -> 'review_overdue') p), null,
           '{"footer": "The review cycle is the district''s own choice. No law is cited for it."}')) else '[]' end
      || case when jsonb_array_length(coalesce(o -> 'not_searchable', '[]')) > 0 then jsonb_build_array(_gc_sec('Policies the search cannot read', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'blind-' || (p ->> 'id'),
           'title', (p ->> 'code') || ' ' || (p ->> 'title'), 'detail', 'No adopted text on file', 'open', jsonb_build_object('screen', 'Policies', 'ref', p ->> 'id')))) from jsonb_array_elements(o -> 'not_searchable') p))) else '[]' end);
end $$;

-- ================================================================================================ Board: one reader
-- Every Board and Governance screen on the phone. The website's menu rule first, then the website's own reader, which
-- checks again and returns only what this person may see.
create or replace function governance_app_screen(p_screen text, p_ref text default null, p_q text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); out jsonb; ref text := nullif(trim(coalesce(p_ref, '')), ''); q text := nullif(trim(coalesce(p_q, '')), '');
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the Board and Governance screens.'); end if;
  if p_screen is null or p_screen not in ('Command center', 'Workspace', 'Meeting briefing', 'Agendas', 'Meetings', 'Directives', 'Policies', 'Recordings',
      'Closed sessions', 'Packets', 'Trustee questions', 'Training', 'Public page', 'Law changes', 'Policy audit', 'Calendar') then
    return jsonb_build_object('allowed', false, 'reason', 'There is no Board and Governance screen by that name.');
  end if;
  if not coalesce(_app_menu_may('governance', p_screen), false) then
    return refuse('governance.view', case p_screen
      when 'Closed sessions' then 'Closed-session records are for the head of Board Services. Who may see one is a question for counsel.'
      when 'Command center' then 'The command center is for Board Services and the cabinet. Ask the Board Secretary if your work needs it.'
      when 'Workspace' then 'The workspace is for Board Services and the cabinet. Ask the Board Secretary if your work needs it.'
      when 'Meeting briefing' then 'The meeting briefing is for Board Services and the cabinet. Ask the Board Secretary if your work needs it.'
      when 'Agendas' then 'Agendas are built by Board Services, with the cabinet. Ask the Board Secretary if your work needs them.'
      else 'This screen is for Board Services. Ask the Board Secretary if your work needs it.' end, 'phone ' || p_screen);
  end if;
  out := case p_screen
    when 'Command center' then _gc_g_command()
    when 'Workspace' then _gc_g_workspace()
    when 'Meeting briefing' then _gc_g_briefing(ref)
    when 'Agendas' then _gc_g_agendas(ref)
    when 'Meetings' then _gc_g_meetings(ref)
    when 'Directives' then _gc_g_directives()
    when 'Policies' then _gc_g_policies(ref, q)
    when 'Recordings' then _gc_g_recordings(ref, q)
    when 'Closed sessions' then _gc_g_closed()
    when 'Packets' then _gc_g_packets(ref)
    when 'Trustee questions' then _gc_g_questions()
    when 'Training' then _gc_g_training()
    when 'Public page' then _gc_g_public()
    when 'Law changes' then _gc_g_law(ref)
    when 'Policy audit' then _gc_g_audit()
    when 'Calendar' then _gc_g_calendar() end;
  if out is null then
    return jsonb_build_object('allowed', false, 'reason', case
      when ref is not null then 'That record is not available to you, or it is no longer there.'
      when p_screen = 'Closed sessions' then 'Your role does not include closed-session records.'
      else 'Your role does not include Board Services.' end);
  end if;
  return jsonb_build_object('allowed', true, 'screen', p_screen, 'stack', 'governance') || out || jsonb_build_object('ref', coalesce(ref, out -> 'pick' ->> 'ref'));
end $$;

-- ================================================================================================ Communications
-- The website reads Communications' tables straight, under their row security: the stack's staff (0217), and a
-- delivery also to the person it went to. These read the same rows with the same rule.
create or replace function _gc_comm_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(current_level(), 0) between 1 and 5 and coalesce(app_staff('communications'), false)
$$;
revoke all on function _gc_comm_staff() from public, anon, authenticated;

-- The website's New message form (comms.js compose): a saved audience, or a kind and which one.
create or replace function _gc_compose_action() returns jsonb
language sql stable security definer set search_path = public as $$
  select _gc_a('compose', 'New message', 'draft_message', '{}', jsonb_build_array(
    _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'),
    _gc_f('body', 'What it says', 'long', true, null, '{"arg": "p_body"}'),
    _gc_f('kind', 'Who it goes to', 'choice', true, 'staff_department', jsonb_build_object('arg', 'p_audience', 'options', _gc_kinds())),
    _gc_f('ref', 'Which department, campus, class or student', 'text', false, null, '{"arg": "p_ref", "help": "Blank for all staff. A campus is its key, e.g. RBE."}'),
    _gc_f('saved', 'Or a saved audience', 'choice', false, null, jsonb_build_object('arg', 'p_audience,p_ref', 'as', 'pair', 'blank', 'omit', 'none', 'Choose above instead',
          'help', 'A saved audience takes the place of the two answers above.',
          'options', (select coalesce(jsonb_agg(jsonb_build_object('value', a.kind || '|' || coalesce(a.ref, ''), 'label', a.name) order by a.name), '[]')
                        from comm_audiences a where _gc_comm_staff())))),
    '{"title": "New message", "submit": "Save the draft", "style": "primary", "done": "Draft saved. Send it from Messages.",
      "intro": "Messages go by email and in the app. Texts: Pause and confirm (the texting rules, C-01, are not supplied). Saving keeps it as a draft: nothing is sent until you send it from Messages."}'::jsonb)
$$;
revoke all on function _gc_compose_action() from public, anon, authenticated;

create or replace function _gc_c_overview() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := comm_overview();
begin
  if o is null then return null; end if;
  return jsonb_build_object('title', 'Communications',
    'intro', 'Messages to staff and families, with their approvals and what was delivered. Families are reached through Student Records, with parent rights applied; this stack never reads a student record.',
    'tiles', jsonb_build_array(
      _gc_tile('Waiting for approval', coalesce(o ->> 'awaiting', '0'), case when coalesce((o ->> 'awaiting')::int, 0) > 0 then 'warn' end, null, '{"screen": "Messages", "ref": "Awaiting approval"}'),
      _gc_tile('Scheduled', coalesce(o ->> 'scheduled', '0'), null, null, '{"screen": "Messages", "ref": "Scheduled"}'),
      _gc_tile('Sent in 30 days', coalesce(o ->> 'sent_30', '0'), null, null, '{"screen": "Messages", "ref": "Sent"}'),
      _gc_tile('Failed deliveries, 30 days', coalesce(o ->> 'failed_30', '0'), case when coalesce((o ->> 'failed_30')::int, 0) > 0 then 'bad' else 'ok' end, null, '{"screen": "Messages", "ref": "Failed"}'),
      _gc_tile('Alerts ready to send', coalesce(o ->> 'alerts_ready', '0'), null, null, '{"screen": "Alerts"}')),
    'actions', jsonb_build_array(_gc_compose_action()),
    'sections', jsonb_build_array(_gc_sec('How sending works', jsonb_build_array(
      _gc_row(jsonb_build_object('id', 'approval', 'title', 'A message to more than ' || coalesce(o ->> 'approval_over', '25') || ' people waits for a second person in Communications. The drafter never approves it.')),
      _gc_row(jsonb_build_object('id', 'choices', 'title', 'Each person''s own choices are honoured; an emergency alert always reaches the app.')),
      _gc_row(jsonb_build_object('id', 'languages', 'title', 'A family member gets the version in their language only once a person has approved it; until then, the original.')),
      _gc_row(jsonb_build_object('id', 'texts', 'title', coalesce(o ->> 'texts', 'Texts are off until the texting rules are supplied.'), 'status', 'Pause and confirm', 'tone', 'warn')),
      _gc_row(jsonb_build_object('id', 'phone', 'title', 'On the phone, every send names who it goes to and counts the people before it goes.'))))));
end $$;

create or replace function _gc_c_compose() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('title', 'Compose', 'intro', 'Write the message, pick who it goes to, then send it from Messages.',
    'actions', jsonb_build_array(_gc_compose_action()),
    'sections', jsonb_build_array(_gc_sec('Audiences', (select jsonb_agg(_gc_row(jsonb_build_object('id', k ->> 'value', 'title', k ->> 'label', 'detail', k ->> 'value',
        'status', case when k ->> 'value' like 'staff%' then 'Core (staff)' when k ->> 'value' = 'guardians_class' then 'Teaching and Learning, then Student Records' else 'Student Records' end)) order by n)
      from jsonb_array_elements(_gc_kinds()) with ordinality y(k, n)), 'No audience kinds.', '{"footer": "Where the people in each audience come from."}')))
$$;

-- Every message and what happened to it, as the website's Messages screen reads them. ref is a status to show, or
-- Failed for the messages with a failed delivery.
create or replace function _gc_c_messages(p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare staff boolean := _gc_comm_staff(); over int := coalesce((_setting('comm_approval_over') #>> '{}')::int, 25); rows jsonb;
begin
  select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', m.id, 'title', m.title,
      'detail', concat_ws(' · ', case when m.kind = 'alert' then case when m.practice then 'Practice alert' else 'Alert' end end, _gc_audience(m.audience, m.ref)),
      'value', case when m.recipients is not null then _gc_n(m.recipients, 'person', 'people') end,
      'status', m.status, 'tone', case m.status when 'Sent' then case when f.failed > 0 then 'bad' else 'ok' end when 'Awaiting approval' then 'warn' when 'Cancelled' then null end,
      'facts', jsonb_build_array(jsonb_build_array('What it says', m.body), jsonb_build_array('Drafted by', dp.full_name), jsonb_build_array('Approved by', ap.full_name),
                 jsonb_build_array('Sent', _gc_when(m.sent_at)), jsonb_build_array('Scheduled', case when m.sent_at is null then _gc_when(m.send_at) end),
                 jsonb_build_array('Languages', (select string_agg(v.language || case when v.approved_at is null then ' (not approved)' else '' end, ', ' order by v.language)
                                                   from comm_message_versions v where v.message = m.id)),
                 jsonb_build_array('Delivered', case when m.status = 'Sent' then (d.total - f.failed)::text || ' of ' || d.total || case when f.failed > 0 then ', ' || f.failed || ' failed' else '' end end)),
      'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', coalesce(case when x.kind = 'guardian' then 'A family member' else rp.full_name end, 'A family member') || ' · ' || x.channel,
                   'detail', concat_ws(' · ', x.language, x.status, x.reason)) order by x.status <> 'Failed', rp.full_name), '[]')
                  from (select * from comm_deliveries x where x.message = m.id and (staff or x.recipient = current_person_id()) order by x.status <> 'Failed', x.at limit 300) x
                  left join people rp on rp.id = x.recipient and x.kind = 'staff'),
      'actions', case
        when m.status = 'Draft' then jsonb_build_array(
          _gc_a('send', 'Send', 'submit_message', jsonb_build_object('p_message', m.id), jsonb_build_array(
            _gc_f('at', 'Send later', 'datetime', false, null, '{"arg": "p_send_at", "as": "iso", "help": "Blank sends it now, or as soon as it is approved."}')),
            jsonb_build_object('submit', 'Send', 'style', 'primary',
              'check', jsonb_build_object('call', 'preview_audience', 'args', jsonb_build_object('p_kind', m.audience, 'p_ref', m.ref)),
              'confirm', format('Send "%s" to %s: {count} people. A message to more than %s people waits for a second person in Communications to approve it; otherwise it goes now, or at the time you set, and can''t be taken back.',
                                m.title, _gc_audience(m.audience, m.ref), over),
              'done', '{status}: {recipients} people.')),
          _gc_a('language', 'Add a language', 'save_message_version', jsonb_build_object('p_message', m.id), jsonb_build_array(
            _gc_f('lang', 'Language', 'choice', true, 'es', jsonb_build_object('arg', 'p_language', 'options', '[{"value": "es", "label": "Spanish (es)"}]'::jsonb)),
            _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'),
            _gc_f('body', 'What it says', 'long', true, null, '{"arg": "p_body"}')),
            '{"submit": "Save", "done": "Saved. A second person approves it before it is sent."}'))
        when m.status = 'Awaiting approval' then jsonb_build_array(
          _gc_a('approve', 'Approve and send', 'approve_message', jsonb_build_object('p_message', m.id), '[]',
            jsonb_build_object('title', 'Approve: ' || m.title, 'submit', 'Approve and send', 'style', 'primary',
              'intro', 'It is over the approval size, so a second person checks it. Read it first: ' || m.body,
              'confirm', format('Approve and send "%s" to %s: %s. It goes now, or at its scheduled time, and can''t be taken back.', m.title, _gc_audience(m.audience, m.ref), _gc_n(m.recipients, 'person', 'people')),
              'done', 'Approved. {status}.')),
          _gc_a('cancel', 'Cancel it', 'cancel_message', jsonb_build_object('p_message', m.id), '[]',
            '{"style": "destructive", "submit": "Cancel the message", "confirm": "Nothing is sent. The message is kept, marked cancelled.", "done": "Cancelled."}'))
        end)) order by m.drafted_at desc), '[]')
    into rows
    from comm_messages m
    left join people dp on dp.id = m.drafted_by left join people ap on ap.id = m.approved_by
    left join lateral (select count(*) total from comm_deliveries x where x.message = m.id) d on true
    left join lateral (select count(*) failed from comm_deliveries x where x.message = m.id and x.status = 'Failed') f on true
   where staff and (p_ref is null or (p_ref = 'Failed' and f.failed > 0) or m.status = p_ref);
  return jsonb_build_object('title', 'Messages',
    'intro', case when p_ref is not null then 'Showing: ' || p_ref || '.' else 'Every message and what happened to it.' end,
    'actions', jsonb_build_array(_gc_compose_action()),
    'pick', jsonb_build_object('label', 'Show', 'ref', p_ref, 'none', 'All messages', 'options',
      _gc_words(array['Draft', 'Awaiting approval', 'Scheduled', 'Sent', 'Failed', 'Cancelled'])),
    'sections', jsonb_build_array(_gc_sec('Messages', rows, 'No messages yet.',
      '{"footer": "A delivery to a family says A family member: no family email or phone number is shown here."}')));
end $$;

create or replace function _gc_c_alerts() returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := comm_overview(); can_alert boolean;
begin
  if o is null then return null; end if;
  can_alert := coalesce((o ->> 'can_alert')::boolean, false);
  return jsonb_build_object('title', 'Emergency alerts',
    'intro', 'Alerts are written and approved ahead of time. In an emergency, the people named in Communications settings send one with no approval step and no quiet hours. Practice mode sends only to you.',
    'sections', jsonb_build_array(_gc_sec('Alert templates', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', t.id, 'title', t.id || ' · ' || t.title, 'detail', t.body,
        'status', case when t.approved_at is not null then 'Approved' || coalesce(' by ' || ap.full_name, '') || ', ' || _gc_day(t.approved_at::date) else 'Not approved yet' end,
        'tone', case when t.approved_at is null then 'warn' else 'ok' end,
        'facts', jsonb_build_array(jsonb_build_array('Written by', wp.full_name), jsonb_build_array('Who sends', case when t.approved_at is not null and not can_alert then 'Only the people the district names' end)),
        'actions', case when t.approved_at is null then jsonb_build_array(_gc_a('approve', 'Approve', 'approve_alert_template', jsonb_build_object('p_id', t.id), '[]',
                         '{"done": "Approved.", "confirm": "Approving lets the named senders send this alert with no approval step."}'))
                        when can_alert then jsonb_build_array(
                          _gc_a('practice', 'Practice', 'send_alert', jsonb_build_object('p_template', t.id, 'p_audience', 'staff_all', 'p_practice', true), '[]',
                            '{"confirm": "Practice mode: it goes only to you, marked PRACTICE.", "submit": "Send the practice", "done": "Practice sent to {recipients}."}'),
                          _gc_a('send', 'Send', 'send_alert', jsonb_build_object('p_template', t.id, 'p_practice', false), jsonb_build_array(
                            _gc_f('kind', 'To', 'choice', true, 'staff_all', jsonb_build_object('arg', 'p_audience', 'options', _gc_kinds())),
                            _gc_f('ref', 'Which department, campus or class', 'text', false, null, '{"arg": "p_ref", "help": "Blank for all staff."}')),
                            jsonb_build_object('title', 'Send ' || t.id, 'submit', 'Send the alert now', 'style', 'destructive',
                              'check', jsonb_build_object('call', 'preview_audience', 'args', '{}'::jsonb, 'from', jsonb_build_object('p_kind', 'kind', 'p_ref', 'ref')),
                              'confirm', format('Send the %s alert now to {=kind} {=ref}: {count} people. There is no approval step and no quiet hours, and it can''t be taken back.', t.id),
                              'intro', t.title || ': ' || t.body,
                              'done', 'Alert sent to {recipients} people.'))) end)) order by t.id), '[]')
      from alert_templates t left join people ap on ap.id = t.approved_by left join people wp on wp.id = t.written_by where _gc_comm_staff()),
      'No alert templates yet. Load them on Import.')));
end $$;

create or replace function _gc_c_audiences() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('title', 'Audiences', 'intro', 'Saved audiences. The people in each are worked out when a message is sent, from the stack that keeps them.',
    'sections', jsonb_build_array(_gc_sec('Saved audiences', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', a.id, 'title', a.name,
        'detail', _gc_audience(a.kind, a.ref),
        'actions', jsonb_build_array(_gc_a('count', 'Count the people', 'preview_audience', jsonb_build_object('p_kind', a.kind, 'p_ref', a.ref), '[]',
                     '{"done": "{count} people in this audience now."}')))) order by a.name), '[]')
      from comm_audiences a where _gc_comm_staff()), 'None saved yet. Load them on Import.')))
$$;

revoke all on function _gc_g_command(), _gc_g_agendas(text), _gc_g_calendar(), _gc_g_meetings(text), _gc_g_directives(), _gc_g_policies(text, text),
  _gc_g_workspace(), _gc_g_briefing(text), _gc_g_recordings(text, text), _gc_g_closed(), _gc_g_packets(text), _gc_g_questions(), _gc_g_training(),
  _gc_g_public(), _gc_g_law(text), _gc_g_audit(), _gc_c_overview(), _gc_c_compose(), _gc_c_messages(text), _gc_c_alerts(), _gc_c_audiences()
  from public, anon, authenticated;

-- Every Communications screen on the phone: the website's menu rule, then the screen.
create or replace function communications_app_screen(p_screen text, p_ref text default null, p_q text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); out jsonb; ref text := nullif(trim(coalesce(p_ref, '')), '');
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the Communications screens.'); end if;
  if p_screen is null or p_screen not in ('Overview', 'Compose', 'Messages', 'Alerts', 'Audiences') then
    return jsonb_build_object('allowed', false, 'reason', 'There is no Communications screen by that name.');
  end if;
  if not coalesce(_app_menu_may('communications', p_screen), false) then
    return refuse('communications.view', case when p_screen = 'Audiences'
      then 'Saved audiences are for the Communications department. Ask the Director of Communications if your work needs them.'
      else 'The Communications screens are for the Communications department and the cabinet. Ask the Director of Communications if your work needs one.' end,
      'phone ' || p_screen);
  end if;
  out := case p_screen when 'Overview' then _gc_c_overview() when 'Compose' then _gc_c_compose() when 'Messages' then _gc_c_messages(ref)
                       when 'Alerts' then _gc_c_alerts() when 'Audiences' then _gc_c_audiences() end;
  if out is null then return jsonb_build_object('allowed', false, 'reason', 'Your role does not include Communications.'); end if;
  return jsonb_build_object('allowed', true, 'screen', p_screen, 'stack', 'communications') || out || jsonb_build_object('ref', coalesce(ref, out -> 'pick' ->> 'ref'));
end $$;

grant execute on function governance_app_screen(text, text, text), communications_app_screen(text, text, text) to authenticated;
revoke execute on function governance_app_screen(text, text, text), communications_app_screen(text, text, text) from public, anon;

-- ================================================================================================ the screens
-- Shown to the same people as the website's menu (0281), in the website's menu order, beside Settings and Import.
select _register_app_screen('governance', 'Command center', 'Board and Governance', 'Governance command center', 'building.columns', '_app_menu_may(text,text)', 10);
select _register_app_screen('governance', 'Workspace', 'Board and Governance', 'Workspace', 'rectangle.stack.person.crop', '_app_menu_may(text,text)', 20);
select _register_app_screen('governance', 'Meeting briefing', 'Board and Governance', 'Meeting briefing', 'doc.text.magnifyingglass', '_app_menu_may(text,text)', 30);
select _register_app_screen('governance', 'Agendas', 'Board and Governance', 'Agendas', 'list.bullet.rectangle', '_app_menu_may(text,text)', 40);
select _register_app_screen('governance', 'Meetings', 'Board and Governance', 'Meetings', 'person.3.sequence', '_app_menu_may(text,text)', 50);
select _register_app_screen('governance', 'Directives', 'Board and Governance', 'Directives and decisions', 'arrow.turn.down.right', '_app_menu_may(text,text)', 60);
select _register_app_screen('governance', 'Policies', 'Board and Governance', 'Policies', 'books.vertical', '_app_menu_may(text,text)', 70);
select _register_app_screen('governance', 'Recordings', 'Board and Governance', 'Recordings and transcripts', 'video', '_app_menu_may(text,text)', 80);
select _register_app_screen('governance', 'Closed sessions', 'Board and Governance', 'Closed sessions', 'lock.doc', '_app_menu_may(text,text)', 90);
select _register_app_screen('governance', 'Packets', 'Board and Governance', 'Board packets', 'doc.on.doc', '_app_menu_may(text,text)', 100);
select _register_app_screen('governance', 'Trustee questions', 'Board and Governance', 'Trustee questions', 'questionmark.bubble', '_app_menu_may(text,text)', 110);
select _register_app_screen('governance', 'Training', 'Board and Governance', 'Trustee training', 'graduationcap', '_app_menu_may(text,text)', 120);
select _register_app_screen('governance', 'Public page', 'Board and Governance', 'Public page', 'globe', '_app_menu_may(text,text)', 130);
select _register_app_screen('governance', 'Law changes', 'Board and Governance', 'Changes in law', 'scroll', '_app_menu_may(text,text)', 140);
select _register_app_screen('governance', 'Policy audit', 'Board and Governance', 'Policy audit', 'checklist', '_app_menu_may(text,text)', 150);
select _register_app_screen('governance', 'Calendar', 'Board and Governance', 'Governance calendar', 'calendar', '_app_menu_may(text,text)', 160);
select _register_app_screen('communications', 'Overview', 'Communications', 'Communications', 'megaphone', '_app_menu_may(text,text)', 10);
select _register_app_screen('communications', 'Compose', 'Communications', 'Compose', 'square.and.pencil', '_app_menu_may(text,text)', 20);
select _register_app_screen('communications', 'Messages', 'Communications', 'Messages', 'envelope', '_app_menu_may(text,text)', 30);
select _register_app_screen('communications', 'Alerts', 'Communications', 'Emergency alerts', 'exclamationmark.triangle', '_app_menu_may(text,text)', 40);
select _register_app_screen('communications', 'Audiences', 'Communications', 'Audiences', 'person.2.circle', '_app_menu_may(text,text)', 50);

select _hand_functions_to_app();
