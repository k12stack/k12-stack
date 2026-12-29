-- 0818: Communications' screens, on the website and the phone (Build 1, notices that arrive).
--
--   * Who a message goes to is picked from a list: saved audiences, departments, campuses and the classes a person may write to.
--     The server gives the list and says who each one is in words ("Families of Riverbend Elementary"), so nobody types a key.
--     One student's family: a student is found by name only by someone who may see that campus's students (student_campus_scope);
--     anyone else who may write to families types the student's number and is shown no name.
--   * A language version is approved on screen, by a second person who sees both texts. The server always asked for that
--     (0147, 0302); no screen offered it, so no family ever got the Spanish.
--   * Whoever approves a message reads its title and its whole text first.
--   * Alert templates and saved audiences are written, changed and (audiences) removed on screen, not only by Import.
--   * A scheduled message shows its day and time and can be cancelled. One put back to Draft (0816) says why.
--   * The report: Sent, Waiting or Not sent, by person and by way (0817).
-- Space: none (three functions are new, no table).
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0818: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ who it goes to, in words and from lists
create or replace function _gc_audience(p_kind text, p_ref text) returns text language sql stable security definer set search_path = public as $$
  select case p_kind
    when 'staff_all' then 'All staff'
    when 'staff_department' then 'Staff of ' || coalesce((select name from org_units where id = p_ref and kind = 'department'), 'a department (' || coalesce(p_ref, '') || ')')
    when 'staff_campus' then 'Staff of ' || coalesce((select name from records where kind = 'location' and key = _comm_campus(p_ref)), 'a campus (' || coalesce(p_ref, '') || ')')
    when 'guardians_campus' then 'Families of ' || coalesce((select name from records where kind = 'location' and key = _comm_campus(p_ref)), 'a campus (' || coalesce(p_ref, '') || ')')
    when 'guardians_class' then 'Families of ' || coalesce((select name from classes where id::text = lower(p_ref)), 'a class')
    when 'guardians_student' then 'One student''s family' else coalesce(p_kind, '') end
$$;
revoke all on function _gc_audience(text, text) from public, anon, authenticated;

-- The audiences this person may write to now, each as {value: "kind|ref", label, group}. Someone named to send alerts may send
-- one to anyone, as before (send_alert).
create or replace function _comm_options(p_saved boolean default true) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); editor boolean := _comm_editor(); out jsonb;
        everyone boolean := editor or coalesce((comm_overview() ->> 'can_alert')::boolean, false);
begin
  if me is null then return '[]'; end if;
  with want as (
    select 1 as g, 'Saved audiences' as grp, a.name || ' (saved)' as label, a.kind, a.ref from comm_audiences a where p_saved and _gc_comm_staff()
    union all select 2, 'Staff', 'All staff', 'staff_all', null
    union all select 3, 'Staff of a department', 'Staff of ' || u.name, 'staff_department', u.id from org_units u where u.kind = 'department'
    union all select 4, 'Staff of a campus', 'Staff of ' || r.name, 'staff_campus', r.key from org_units u join records r on r.id = u.location and r.kind = 'location' where u.kind = 'campus'
    union all select 5, 'Families of a campus', 'Families of ' || r.name, 'guardians_campus', r.key from org_units u join records r on r.id = u.location and r.kind = 'location' where u.kind = 'campus'
    -- a class's families: only its own staff and the campus (0147)
    union all select 6, 'Families of a class', 'Families of ' || c.name, 'guardians_class', c.id::text from classes c
               where c.status = 'active' and (exists (select 1 from class_staff st where st.class = c.id and st.person = me and (st.ends_on is null or st.ends_on >= current_date))
                  or exists (select 1 from role_assignments a join org_units u on u.id = a.department_id where a.person_id = me and u.kind = 'campus' and u.location = c.campus and assignment_active(a))))
  select coalesce(jsonb_agg(jsonb_build_object('value', kind || '|' || coalesce(ref, ''), 'label', label, 'group', grp) order by g, label), '[]') into out
    from (select distinct on (kind, ref) * from want where everyone or _comm_reach(kind, ref) is null order by kind, ref, g, label limit 600) w;   -- a saved one stands in for the same people
  return out;
end $$;
revoke all on function _comm_options(boolean) from public, anon, authenticated;

-- One student's family. By name for someone who may see the campus's students; otherwise the exact student number, with no name back.
create or replace function _comm_students(p_q text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare q text := trim(coalesce(p_q, '')); mine uuid[] := coalesce(student_campus_scope(current_person_id()), '{}');
begin
  if length(q) < 2 or not (_comm_editor() or _comm_reach('guardians_student', q) is null) then return '[]'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('value', 'guardians_student|' || id, 'label', label) order by label), '[]') from (
    select s.id, case when s.campus = any (mine) then format('Family of %s %s%s, %s', s.first_name, s.last_name, coalesce(', grade ' || s.grade, ''), s.local_id)
                      else 'Family of student ' || s.local_id end as label
      from students s where s.status = 'enrolled'
       and (s.local_id = q or s.campus = any (mine) and s.first_name || ' ' || s.last_name ilike '%' || q || '%')
     order by 2 limit 25) x);
end $$;
revoke all on function _comm_students(text) from public, anon, authenticated;

create or replace function comm_choices(p_q text default null, p_saved boolean default true) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a jsonb;
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if check_authority(current_person_id(), 'communications.message.draft') is not null then
    return jsonb_build_object('allowed', false, 'reason', 'Writing a message is not part of your role. Ask the Communications department.');
  end if;
  return jsonb_build_object('allowed', true, 'options', case when p_q is null then _comm_options(coalesce(p_saved, true)) else '[]' end, 'students', _comm_students(p_q),
    'by_name', coalesce(cardinality(student_campus_scope(current_person_id())), 0) > 0);
end $$;
revoke all on function comm_choices(text, boolean) from public, anon, authenticated;
grant execute on function comm_choices(text, boolean) to authenticated;

-- The count before a send takes the list's own value ("guardians_campus|RBE") as well as the two parts of it
select pg_temp.swap('preview_audience(text, text)', '  a := authorize(''communications.message.draft'');', '  if position(''|'' in coalesce(p_kind, '''')) > 0 then p_ref := nullif(split_part(p_kind, ''|'', 2), ''''); p_kind := split_part(p_kind, ''|'', 1); end if;
  a := authorize(''communications.message.draft'');');

-- ------------------------------------------------------------------ alert templates and audiences, written on screen
drop function save_alert_template(text, text, text);
create function save_alert_template(p_id text, p_title text, p_body text, p_title_es text default null, p_body_es text default null, p_new boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ text := trim(coalesce(p_id, '')); es boolean := coalesce(trim(p_title_es), '') <> '' and coalesce(trim(p_body_es), '') <> '';
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not (_comm_editor() or exists (select 1 from alert_templates t where t.id = id_ and t.written_by = current_person_id())) then
    return refuse('communications.alert.write', 'Emergency alert templates are written by the Communications department. Ask the Director of Communications to write or change this one.', p_id);
  end if;
  if id_ = '' or length(id_) > 40 or coalesce(trim(p_title), '') = '' or coalesce(trim(p_body), '') = '' then
    return refuse('communications.alert.write', 'An alert needs a short name (40 letters at most), a title and what it says.', p_id);
  end if;
  if not es and (coalesce(trim(p_title_es), '') <> '' or coalesce(trim(p_body_es), '') <> '') then
    return refuse('communications.alert.write', 'The Spanish version needs both its title and what it says. Fill in both, or leave both blank.', p_id);
  end if;
  if coalesce(p_new, false) and exists (select 1 from alert_templates t where t.id = id_) then
    return refuse('communications.alert.write', format('There is already an alert called %s. Change that one, or use another name.', id_), p_id);
  end if;
  insert into alert_templates (id, title, body, title_es, body_es, written_by)
    values (id_, trim(p_title), _mask_message_numbers(trim(p_body)), case when es then trim(p_title_es) end, case when es then _mask_message_numbers(trim(p_body_es)) end, current_person_id())
    on conflict (org_id, id) do update set title = excluded.title, body = excluded.body, title_es = excluded.title_es, body_es = excluded.body_es, written_by = excluded.written_by, approved_by = null, approved_at = null;
  perform write_audit('communications.alert.write', 'Allowed', id_);
  return a || jsonb_build_object('id', id_, 'approved', false);
end $$;
revoke all on function save_alert_template(text, text, text, text, text, boolean) from public, anon, authenticated;
grant execute on function save_alert_template(text, text, text, text, text, boolean) to authenticated;

drop function save_comm_audience(text, text, text);
create function save_comm_audience(p_name text, p_kind text, p_ref text default null, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid := p_id; wrong text;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _comm_editor() then
    return refuse('communications.audience.save', 'Saved audiences belong to the Communications department. Ask them to save or change this one.', p_name);
  end if;
  if coalesce(trim(p_name), '') = '' or p_kind is null or p_kind not in ('staff_all', 'staff_department', 'staff_campus', 'guardians_campus', 'guardians_class', 'guardians_student') then
    return refuse('communications.audience.save', 'An audience needs a name and who is in it.');
  end if;
  if p_kind <> 'staff_all' and coalesce(trim(p_ref), '') = '' then
    return refuse('communications.audience.save', 'Say which department, campus, class or student it is for.');
  end if;
  wrong := _comm_ref_problem(p_kind, p_ref);
  if wrong is not null then return refuse('communications.audience.save', wrong, p_name); end if;
  if id_ is null then select id into id_ from comm_audiences where lower(name) = lower(trim(p_name));
  elsif exists (select 1 from comm_audiences where lower(name) = lower(trim(p_name)) and id <> p_id) then
    return refuse('communications.audience.save', 'Another saved audience has that name.', p_name);
  end if;
  if id_ is null then
    insert into comm_audiences (name, kind, ref, saved_by) values (trim(p_name), p_kind, nullif(trim(p_ref), ''), current_person_id()) returning id into id_;
  else
    update comm_audiences set name = trim(p_name), kind = p_kind, ref = nullif(trim(p_ref), ''), saved_by = current_person_id(), saved_at = now() where id = id_;
    if not found then return jsonb_build_object('allowed', false, 'reason', 'That audience is no longer saved.'); end if;
  end if;
  perform write_audit('communications.audience.save', 'Allowed', trim(p_name));
  return a || jsonb_build_object('id', id_);
end $$;
revoke all on function save_comm_audience(text, text, text, uuid) from public, anon, authenticated;
grant execute on function save_comm_audience(text, text, text, uuid) to authenticated;

-- A shortcut, not a record: a message keeps who it went to by itself. A legal hold still stops it.
select _legal_hold_guard_on('comm_audiences');
create or replace function remove_comm_audience(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; x comm_audiences;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _comm_editor() then
    return refuse('communications.audience.save', 'Saved audiences belong to the Communications department. Ask them to remove this one.', p_id::text);
  end if;
  select * into x from comm_audiences where id = p_id for update;
  if x.id is null then return jsonb_build_object('allowed', false, 'reason', 'That audience is no longer saved.'); end if;
  begin delete from comm_audiences where id = p_id;
  exception when others then
    if sqlerrm not ilike '%legal hold%' and sqlerrm not ilike '%legal_hold%' then raise; end if;
    return refuse('communications.audience.save', 'A legal hold covers this record, so it stays.', x.name);
  end;
  perform write_audit('communications.audience.save', 'Allowed', x.name || ' removed');
  return a || jsonb_build_object('id', p_id, 'removed', true);
end $$;
revoke all on function remove_comm_audience(uuid) from public, anon, authenticated;
grant execute on function remove_comm_audience(uuid) to authenticated;

-- A version of a message already gone is not approved after the fact
select pg_temp.swap('approve_message_version(text, text)', '  a := authorize(''communications.message.draft'', null, null, array[v.drafted_by]);',
  '  if not exists (select 1 from comm_messages m where m.id = p_message and m.status in (''Draft'', ''Awaiting approval'', ''Scheduled'')) then
    return jsonb_build_object(''allowed'', false, ''reason'', ''This message has gone, or was cancelled. A language is approved before it is sent.'');
  end if;
  a := authorize(''communications.message.draft'', null, null, array[v.drafted_by]);');

-- ------------------------------------------------------------------ every message, for both screens
create or replace function _comm_board(p_show text) returns jsonb language sql stable security definer set search_path = public as $$
  with m as (select * from comm_messages x where p_show is null or x.status = p_show or p_show in ('Failed', 'Not sent') and x.status = 'Sent' order by x.drafted_at desc limit 300),
       r as (select * from _comm_reached(array(select id from m)))
  select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'kind', m.kind, 'practice', m.practice, 'title', m.title, 'body', m.body, 'language', m.language, 'audience', m.audience, 'ref', m.ref,
      'to', case when m.practice then 'Only whoever sent it' else _gc_audience(m.audience, m.ref) end, 'status', m.status, 'recipients', m.recipients, 'held', m.held_reason,
      'drafted_by', d.full_name, 'mine', m.drafted_by = current_person_id(), 'approved_by', a.full_name, 'drafted_at', m.drafted_at, 'send_at', m.send_at, 'sent_at', m.sent_at,
      'reached', case when r.message is not null then jsonb_build_object('all', r.people, 'sent', r.sent, 'waiting', r.waiting, 'not_sent', r.not_sent) end,
      'versions', (select coalesce(jsonb_agg(jsonb_build_object('language', v.language, 'title', v.title, 'body', v.body, 'machine', v.machine, 'approved', v.approved_at is not null,
                            'mine', v.drafted_by = current_person_id(), 'by', p.full_name) order by v.language <> m.language, v.language), '[]') from comm_message_versions v left join people p on p.id = v.drafted_by where v.message = m.id)) order by m.drafted_at desc), '[]')
    from m left join r on r.message = m.id left join people d on d.id = m.drafted_by left join people a on a.id = m.approved_by
   where p_show is null or p_show not in ('Failed', 'Not sent') or r.not_sent > 0
$$;
revoke all on function _comm_board(text) from public, anon, authenticated;

create or replace function comm_messages_board(p_show text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not _gc_comm_staff() then return jsonb_build_object('allowed', false, 'reason', 'Messages are for the Communications department and the cabinet.'); end if;
  return jsonb_build_object('allowed', true, 'over', coalesce((_setting('comm_approval_over') #>> '{}')::int, 25), 'messages', _comm_board(nullif(p_show, '')));
end $$;
revoke all on function comm_messages_board(text) from public, anon, authenticated;
grant execute on function comm_messages_board(text) to authenticated;

-- ------------------------------------------------------------------ the phone's screens (0301), the same steps
-- Who it goes to is one list; its answer fills in the kind and which one.
create or replace function _comm_to_field(p_help text default null) returns jsonb language sql stable security definer set search_path = public as $$
  select _gc_f('to', 'Who it goes to', 'choice', true, null, jsonb_strip_nulls(jsonb_build_object('arg', 'p_audience,p_ref', 'as', 'pair', 'help', p_help, 'options', _comm_options())))
$$;
revoke all on function _comm_to_field(text) from public, anon, authenticated;

create or replace function _gc_compose_action() returns jsonb language sql stable security definer set search_path = public as $$
  select _gc_a('compose', 'New message', 'draft_message', '{}', jsonb_build_array(
    _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'),
    _gc_f('body', 'What it says', 'long', true, null, '{"arg": "p_body"}'),
    _comm_to_field('For one student''s family, open Compose and find the student.')),
    '{"title": "New message", "submit": "Save the draft", "style": "primary", "done": "Draft saved. Send it from Messages.",
      "intro": "Messages go by email, in the app, and to a phone or browser where the person turned notices on. Texts: Pause and confirm (the law on school texts has not been checked yet). Saving keeps it as a draft: nothing is sent until you send it from Messages."}'::jsonb)
$$;

drop function _gc_c_compose();
create function _gc_c_compose(p_q text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare names boolean := coalesce(cardinality(student_campus_scope(current_person_id())), 0) > 0;
begin
  return jsonb_build_object('title', 'Compose', 'intro', 'Write the message, pick who it goes to, then send it from Messages.' || _gc_families_say(),
    'actions', jsonb_build_array(_gc_compose_action()),
    'search', jsonb_build_object('prompt', case when names then 'Find a student by name or number' else 'Find a student by student number' end, 'q', nullif(trim(coalesce(p_q, '')), '')),
    'sections', jsonb_build_array(
      _gc_sec('One student''s family', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', s ->> 'value', 'title', s ->> 'label', 'actions', jsonb_build_array(
          _gc_a('family', 'Write to this family', 'draft_message', jsonb_build_object('p_audience', 'guardians_student', 'p_ref', split_part(s ->> 'value', '|', 2)), jsonb_build_array(
            _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'), _gc_f('body', 'What it says', 'long', true, null, '{"arg": "p_body"}')),
            jsonb_build_object('title', s ->> 'label', 'submit', 'Save the draft', 'style', 'primary', 'done', 'Draft saved. Send it from Messages.')))))), '[]')
        from jsonb_array_elements(_comm_students(p_q)) s), case when coalesce(trim(p_q), '') = '' then 'Search above to write to one student''s family.' else 'No enrolled student you may write about fits that.' end),
      _gc_sec('Where the people come from', (select jsonb_agg(_gc_row(jsonb_build_object('id', k ->> 'value', 'title', k ->> 'label',
        'status', case when k ->> 'value' like 'staff%' then 'Core (staff)' when k ->> 'value' = 'guardians_class' then 'Teaching and Learning, then Student Records' else 'Student Records' end)) order by n)
      from jsonb_array_elements(_gc_kinds_here()) with ordinality y(k, n)))));
end $$;
revoke all on function _gc_c_compose(text) from public, anon, authenticated;
select pg_temp.swap('communications_app_screen(text, text, text)', 'when ''Compose'' then _gc_c_compose()', 'when ''Compose'' then _gc_c_compose(p_q)');

select pg_temp.swap('_gc_c_overview()', '''Failed deliveries, 30 days''', '''Not sent, 30 days''');
select pg_temp.swap('_gc_c_overview()', '"ref": "Failed"', '"ref": "Not sent"');

create or replace function _gc_c_messages(p_ref text) returns jsonb language plpgsql security definer set search_path = public as $$
declare staff boolean := _gc_comm_staff(); over int := coalesce((_setting('comm_approval_over') #>> '{}')::int, 25); rows jsonb;
begin
  select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', m ->> 'id', 'title', m ->> 'title',
      'detail', concat_ws(' · ', case when m ->> 'kind' = 'alert' then case when (m ->> 'practice')::boolean then 'Practice alert' else 'Alert' end end, m ->> 'to', case when m ->> 'status' = 'Scheduled' then 'goes ' || _gc_when((m ->> 'send_at')::timestamptz) end),
      'value', case when m ->> 'recipients' is not null then _gc_n((m ->> 'recipients')::int, 'person', 'people') end,
      'status', case when m ->> 'held' is not null and m ->> 'status' = 'Draft' then 'Not sent, draft again' else m ->> 'status' end,
      'tone', case m ->> 'status' when 'Sent' then case when (m #>> '{reached,not_sent}')::int > 0 then 'bad' when (m #>> '{reached,waiting}')::int > 0 then 'warn' else 'ok' end when 'Awaiting approval' then 'warn' when 'Draft' then case when m ->> 'held' is not null then 'bad' end end,
      'facts', jsonb_build_array(jsonb_build_array('Why it did not go', m ->> 'held'), jsonb_build_array('What it says', m ->> 'body'), jsonb_build_array('Drafted by', m ->> 'drafted_by'), jsonb_build_array('Approved by', m ->> 'approved_by'),
                 jsonb_build_array('Sent', _gc_when((m ->> 'sent_at')::timestamptz)), jsonb_build_array('Goes on', case when m ->> 'sent_at' is null then _gc_when((m ->> 'send_at')::timestamptz) end),
                 jsonb_build_array('Reached', case when m ->> 'status' = 'Sent' and m -> 'reached' <> 'null' then concat_ws(', ', 'sent to ' || (m #>> '{reached,sent}') || ' of ' || (m #>> '{reached,all}'),
                    case when (m #>> '{reached,waiting}')::int > 0 then (m #>> '{reached,waiting}') || ' waiting' end, case when (m #>> '{reached,not_sent}')::int > 0 then (m #>> '{reached,not_sent}') || ' not sent' end) end))
        -- the text in each other language
        || (select coalesce(jsonb_agg(jsonb_build_array('In ' || case v ->> 'language' when 'en' then 'English' when 'es' then 'Spanish' else v ->> 'language' end || case when (v ->> 'approved')::boolean then '' else ' (not approved)' end, (v ->> 'title') || ': ' || (v ->> 'body'))), '[]')
              from jsonb_array_elements(m -> 'versions') v where v ->> 'language' <> m ->> 'language'),
      'lines', case when m ->> 'status' = 'Sent' then (select coalesce(jsonb_agg(jsonb_build_object('title', x ->> 'who', 'detail', concat_ws(' · ', case x ->> 'channel' when 'inapp' then 'in the app' when 'push' then 'phone' else x ->> 'channel' end, case x ->> 'language' when 'es' then 'Spanish' end, x ->> 'state', x ->> 'why')) order by n), '[]')
                                                       from jsonb_array_elements(case when o <= 60 then _comm_report_lines(m ->> 'id', 60) else '[]' end) with ordinality y(x, n))
                    end,
      'actions', case when m ->> 'status' in ('Sent', 'Cancelled') then '[]'::jsonb else
        case when m ->> 'status' = 'Draft' then jsonb_build_array(
          _gc_a('send', 'Send', 'submit_message', jsonb_build_object('p_message', m ->> 'id'), jsonb_build_array(
            _gc_f('at', 'Send later', 'datetime', false, null, '{"arg": "p_send_at", "as": "iso", "help": "Blank sends it now, or as soon as it is approved."}')),
            jsonb_build_object('submit', 'Send', 'style', 'primary',
              'check', jsonb_build_object('call', 'preview_audience', 'args', jsonb_build_object('p_kind', m ->> 'audience', 'p_ref', m ->> 'ref')),
              'confirm', format('Send "%s" to %s: {count} people. A message to more than %s people waits for a second person in Communications to approve it; otherwise it goes now, or at the time you set, and can''t be taken back.%s',
                                m ->> 'title', m ->> 'to', over, case when exists (select 1 from jsonb_array_elements(m -> 'versions') v where not (v ->> 'approved')::boolean) then ' A language here is not approved yet, so those families get the original.' else '' end),
              'done', '{status}: {recipients} people.')),
          _gc_a('language', 'Add a language', 'save_message_version', jsonb_build_object('p_message', m ->> 'id'), jsonb_build_array(
            _gc_f('lang', 'Language', 'choice', true, 'es', jsonb_build_object('arg', 'p_language', 'options', '[{"value": "es", "label": "Spanish"}]'::jsonb)),
            _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'),
            _gc_f('body', 'What it says', 'long', true, null, '{"arg": "p_body"}')),
            jsonb_build_object('submit', 'Save', 'intro', (m ->> 'title') || E'\n\n' || (m ->> 'body'), 'done', 'Saved. A second person approves it before it is sent.'))) else '[]'::jsonb end
        || case when m ->> 'status' = 'Awaiting approval' then jsonb_build_array(
          _gc_a('approve', 'Approve and send', 'approve_message', jsonb_build_object('p_message', m ->> 'id'), '[]',
            jsonb_build_object('title', 'Approve: ' || (m ->> 'title'), 'submit', 'Approve and send', 'style', 'primary',
              'intro', 'It is over the approval size, so a second person checks it. Read it first.' || E'\n\n' || (m ->> 'title') || E'\n' || (m ->> 'body')
                       || coalesce((select string_agg(E'\n\nSpanish' || case when (v ->> 'approved')::boolean then '' else ', not approved: Spanish-speaking families get the original' end || E'\n' || (v ->> 'title') || E'\n' || (v ->> 'body'), '') from jsonb_array_elements(m -> 'versions') v where v ->> 'language' = 'es' and m ->> 'language' <> 'es'), ''),
              'confirm', format('Approve and send "%s" to %s: %s. It goes %s, and can''t be taken back.', m ->> 'title', m ->> 'to', _gc_n((m ->> 'recipients')::int, 'person', 'people'),
                                case when (m ->> 'send_at')::timestamptz > now() then 'on ' || _gc_when((m ->> 'send_at')::timestamptz) else 'now' end),
              'done', 'Approved. {status}.'))) else '[]'::jsonb end
        -- a language someone else wrote: both texts, then approve
        || (select coalesce(jsonb_agg(_gc_a('approve_' || (v ->> 'language'), 'Approve the ' || case v ->> 'language' when 'es' then 'Spanish' else v ->> 'language' end, 'approve_message_version', jsonb_build_object('p_message', m ->> 'id', 'p_language', v ->> 'language'), '[]',
              jsonb_build_object('title', 'Does it say the same?', 'submit', 'Approve it', 'done', 'Approved. Families who read that language get it.',
                'intro', format(E'The original\n%s\n%s\n\nThe %s, written by %s\n%s\n%s', m ->> 'title', m ->> 'body', case v ->> 'language' when 'es' then 'Spanish' else v ->> 'language' end || case when (v ->> 'machine')::boolean then ' (a machine draft)' else '' end, coalesce(v ->> 'by', 'someone'), v ->> 'title', v ->> 'body'),
                'confirm', 'Approve it only if you read both and they say the same thing. Families whose language it is will get this text.'))), '[]')
              from jsonb_array_elements(m -> 'versions') v where not (v ->> 'approved')::boolean and not coalesce((v ->> 'mine')::boolean, false))
        || jsonb_build_array(_gc_a('cancel', 'Cancel it', 'cancel_message', jsonb_build_object('p_message', m ->> 'id'), '[]',
            '{"style": "destructive", "submit": "Cancel the message", "confirm": "Nothing is sent. The message is kept, marked cancelled.", "done": "Cancelled."}')) end)) order by o), '[]')
    into rows from jsonb_array_elements(case when staff then _comm_board(p_ref) else '[]' end) with ordinality b(m, o);
  return jsonb_build_object('title', 'Messages',
    'intro', case when p_ref is not null then 'Showing: ' || p_ref || '.' else 'Every message and what happened to it.' end,
    'actions', jsonb_build_array(_gc_compose_action()),
    'pick', jsonb_build_object('label', 'Show', 'ref', p_ref, 'none', 'All messages', 'options', _gc_words(array['Draft', 'Awaiting approval', 'Scheduled', 'Sent', 'Not sent', 'Cancelled'])),
    'sections', jsonb_build_array(_gc_sec('Messages', rows, 'No messages yet.',
      '{"footer": "Sent means it left for the person''s mail service or phone. It does not say they read it. Those not reached come first, 60 lines at most. A family is only A family member here."}')));
end $$;

create or replace function _gc_c_alerts() returns jsonb language plpgsql security definer set search_path = public as $$
declare o jsonb := comm_overview(); can_alert boolean; editor boolean := _comm_editor(); own jsonb; me uuid := current_person_id();
begin
  if o is null then return null; end if;
  can_alert := coalesce((o ->> 'can_alert')::boolean, false);
  own := case when editor then jsonb_build_array(_gc_a('new', 'New alert', 'save_alert_template', '{"p_new": true}', jsonb_build_array(
      _gc_f('id', 'Short name', 'text', true, null, '{"arg": "p_id", "help": "What you call it, such as SHELTER."}'), _gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'), _gc_f('body', 'What it says', 'long', true, null, '{"arg": "p_body"}'),
      _gc_f('title_es', 'Title in Spanish', 'text', false, null, '{"arg": "p_title_es"}'), _gc_f('body_es', 'What it says in Spanish', 'long', false, null, '{"arg": "p_body_es"}')),
      '{"submit": "Save", "style": "primary", "intro": "Say what is happening and what to do. A second person approves it, in both languages, before anyone can send it.", "done": "Saved. A second person approves it."}')) else '[]' end;
  return jsonb_build_object('title', 'Emergency alerts',
    'intro', 'Alerts are written and approved ahead of time. In an emergency, the people named in Communications settings send one with no approval step and no quiet hours. Practice mode sends only to you.',
    'actions', own,
    'sections', jsonb_build_array(_gc_sec('Alert templates', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', t.id, 'title', t.id || ' · ' || t.title, 'detail', t.body,
        'status', case when t.approved_at is not null then 'Approved' || coalesce(' by ' || ap.full_name, '') || ', ' || _gc_day(t.approved_at::date) else 'Not approved yet' end,
        'tone', case when t.approved_at is null then 'warn' else 'ok' end,
        'facts', jsonb_build_array(jsonb_build_array('In Spanish', coalesce(t.title_es || ': ' || t.body_es, 'Not written. Spanish-speaking families get the English.')), jsonb_build_array('Written by', wp.full_name), jsonb_build_array('Who sends', case when t.approved_at is not null and not can_alert then 'Only the people the district names' end)),
        'actions', case when t.approved_at is null then jsonb_build_array(_gc_a('approve', 'Approve', 'approve_alert_template', jsonb_build_object('p_id', t.id), '[]',
                         jsonb_build_object('title', 'Approve ' || t.id, 'intro', t.title || E'\n' || t.body || coalesce(E'\n\nSpanish\n' || t.title_es || E'\n' || t.body_es, E'\n\nThere is no Spanish version.'), 'submit', 'Approve',
                           'done', 'Approved.', 'confirm', 'Approving lets the named senders send this alert with no approval step.')))
                        when can_alert then jsonb_build_array(
                          _gc_a('practice', 'Practice', 'send_alert', jsonb_build_object('p_template', t.id, 'p_audience', 'staff_all', 'p_practice', true), '[]',
                            '{"confirm": "Practice mode: it goes only to you, marked PRACTICE.", "submit": "Send the practice", "done": "Practice sent to {recipients}."}'),
                          _gc_a('send', 'Send', 'send_alert', jsonb_build_object('p_template', t.id, 'p_practice', false), jsonb_build_array(_comm_to_field()),
                            jsonb_build_object('title', 'Send ' || t.id, 'submit', 'Send the alert now', 'style', 'destructive',
                              'check', jsonb_build_object('call', 'preview_audience', 'args', '{}'::jsonb, 'from', jsonb_build_object('p_kind', 'to')),
                              'confirm', format('Send the %s alert now to {=to}: {count} people. There is no approval step and no quiet hours, and it can''t be taken back.', t.id),
                              'intro', t.title || ': ' || t.body, 'done', 'Alert sent to {recipients} people.'))) else '[]'::jsonb end
          || case when editor or t.written_by = me then jsonb_build_array(_gc_a('change', 'Change', 'save_alert_template', jsonb_build_object('p_id', t.id), jsonb_build_array(
               _gc_f('title', 'Title', 'text', true, t.title, '{"arg": "p_title"}'), _gc_f('body', 'What it says', 'long', true, t.body, '{"arg": "p_body"}'),
               _gc_f('title_es', 'Title in Spanish', 'text', false, t.title_es, '{"arg": "p_title_es"}'), _gc_f('body_es', 'What it says in Spanish', 'long', false, t.body_es, '{"arg": "p_body_es"}')),
               jsonb_build_object('title', 'Change ' || t.id, 'submit', 'Save', 'done', 'Saved. A second person approves it.',
                 'confirm', 'A changed alert needs approval again. Until a second person approves it, nobody can send it.'))) else '[]'::jsonb end)) order by t.id), '[]')
      from alert_templates t left join people ap on ap.id = t.approved_by left join people wp on wp.id = t.written_by where _gc_comm_staff()),
      'No alert written yet.')));
end $$;

create or replace function _gc_c_audiences() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare editor boolean := _comm_editor(); field jsonb;
begin
  -- the saved ones themselves are no choice here
  field := _gc_f('to', 'Who is in it', 'choice', true, null, jsonb_build_object('arg', 'p_kind,p_ref', 'as', 'pair', 'options', _comm_options(false)));
  return jsonb_build_object('title', 'Audiences', 'intro', 'Saved audiences. The people in each are worked out when a message is sent, from the stack that keeps them.',
    'actions', case when editor then jsonb_build_array(_gc_a('new', 'Save an audience', 'save_comm_audience', '{}', jsonb_build_array(_gc_f('name', 'Name', 'text', true, null, '{"arg": "p_name"}'), field), '{"submit": "Save", "style": "primary", "done": "Saved."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('Saved audiences', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', a.id, 'title', a.name, 'detail', _gc_audience(a.kind, a.ref),
        'actions', jsonb_build_array(_gc_a('count', 'Count the people', 'preview_audience', jsonb_build_object('p_kind', a.kind, 'p_ref', a.ref), '[]', '{"done": "{count} people in this audience now."}'))
          || case when editor then jsonb_build_array(
            _gc_a('change', 'Change', 'save_comm_audience', jsonb_build_object('p_id', a.id), jsonb_build_array(_gc_f('name', 'Name', 'text', true, a.name, '{"arg": "p_name"}'), field || jsonb_build_object('value', a.kind || '|' || coalesce(a.ref, ''))), '{"submit": "Save", "done": "Saved."}'),
            _gc_a('remove', 'Remove', 'remove_comm_audience', jsonb_build_object('p_id', a.id), '[]', '{"style": "destructive", "submit": "Remove it", "confirm": "Only the shortcut goes. Messages already sent keep who they went to.", "done": "Removed."}')) else '[]'::jsonb end)) order by a.name), '[]')
      from comm_audiences a where _gc_comm_staff()), 'None saved yet.')));
end $$;

select _hand_functions_to_app();
