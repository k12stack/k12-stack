-- 0302: who may change a message draft, and who sees the names in an audience (a security fix, 2026-12-22).
--
-- What was wrong. The Communications Stack's server (0147, 0148) checked only one rule for most of its steps: the
-- district's "draft a message" authority (communications.message.draft), which every active person at level 2 or above
-- holds, in any department. So any department director (or specialist) outside Communications could, by calling the
-- server directly:
--   - change someone else's message before it goes: save_message_version writes over a language version of any
--     message not yet sent, the original language included (0147);
--   - approve a language version of someone else's family message, so it is the one families get (0147);
--   - read the names of the parents and guardians of any campus, class or student: preview_audience returned up to 500
--     of them with the count (0147);
--   - write over an emergency alert template, which also takes away its approval, so the named senders can no longer
--     send it until a second person approves it again (save_alert_template, 0147);
--   - point a saved audience such as "Riverbend families" somewhere else (save_comm_audience, 0148).
-- The website's Communications pages and the phone's screens (0301) offer none of this to such a person (the stack's
-- records are read only by its own staff, 0217), but the server allowed it.
--
-- Who may now, in plain roles:
--   - Communications' own staff (anyone with a role in the Communications department, and the chief over it) who hold
--     the draft authority: draft to anyone, change any message not yet sent, approve a language version someone else
--     wrote, see the names in an audience, write alert templates and save audiences. As before.
--   - The person who drafted a message, and anyone the message's workflow already names (who wrote or approved one of
--     its language versions): change it and add a language. The drafter may also approve a version someone else wrote.
--   - Anyone else with the draft authority (a department director, a principal, a chief): draft their own message, but
--     only to people they may send to today (the same check submit_message makes when it is sent: their own
--     department's staff, a campus or its families for a Manager and above or a chief, a class they teach). They see
--     how many people an audience has, never who: the count is the same number as before, so the phone's send
--     confirmation is unchanged. (The staff provider gives no names, so no staff names were shown before either.)
--   - Sending, approving a message, cancelling and sending an alert keep their own rules (0147), unchanged.
-- Each refusal says why in two plain sentences. Each function below is its 0147 or 0148 definition with only the
-- access check added; the signatures, grants and owners are unchanged.

-- ------------------------------------------------------------------ who counts as Communications' own staff
-- A role in a Communications department, or the chief over it. (Not the Superintendent's read-everything access: that
-- is for reading, and drafting or approving needs a place in the department's work.)
create or replace function _comm_editor() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people p
                  where p.id = current_person_id() and p.active and p.level between 1 and 5
                    and exists (select 1 from unnest(app_departments('communications')) d(id)
                                 where person_rank(p.id, d.id) >= 1 or chief_over(p.id, d.id)))
$$;
revoke all on function _comm_editor() from public, anon, authenticated;

-- Whether the signed-in person may send to an audience: null if they may, or the reason they may not. The same check
-- submit_message makes (0147): a department's own Managers message its staff; Communications can message anyone's.
-- Nothing is written to the audit log here; the step that uses it logs its own refusal.
create or replace function _comm_reach(p_kind text, p_ref text) returns text
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); act text := _comm_scope_action(p_kind);
begin
  if me is null then return 'You are not signed in.'; end if;
  if p_kind is null or p_kind not in ('staff_all', 'staff_department', 'staff_campus', 'guardians_campus', 'guardians_class', 'guardians_student') then
    return 'Pick who it goes to.';
  end if;
  return check_authority(me, act,
    case when p_kind = 'staff_department' and check_authority(me, act, p_ref) is null then p_ref
         when p_kind in ('staff_all', 'staff_department') then 'communications' end);
end $$;
revoke all on function _comm_reach(text, text) from public, anon, authenticated;

-- Whether the signed-in person may change a message: its drafter, anyone its workflow names, or Communications' staff.
create or replace function _comm_may_edit(p_message text) returns boolean
language sql stable security definer set search_path = public as $$
  select _comm_editor() or exists (
    select 1 from comm_messages m
     where m.id = p_message and current_person_id() is not null
       and (m.drafted_by = current_person_id() or m.approved_by = current_person_id()
            or exists (select 1 from comm_message_versions v where v.message = m.id
                        and current_person_id() in (v.drafted_by, v.approved_by))))
$$;
revoke all on function _comm_may_edit(text) from public, anon, authenticated;

-- ------------------------------------------------------------------ preview_audience: names only for Communications
-- Who may preview an audience: the staff who could send to it. Everyone the draft authority allows gets the count, as
-- before; only Communications' own staff, who build and approve family messages, get the names.
create or replace function preview_audience(p_kind text, p_ref text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; r jsonb;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  begin r := _comm_recipients(p_kind, p_ref);
  exception when others then return jsonb_build_object('allowed', false, 'reason', sqlerrm); end;
  if not _comm_editor() then
    return jsonb_build_object('allowed', true, 'count', jsonb_array_length(r), 'names', false,
      'note', 'Only the number of people is shown. Who they are is for the Communications department.');
  end if;
  return jsonb_build_object('allowed', true, 'count', jsonb_array_length(r),
    'recipients', (select coalesce(jsonb_agg(jsonb_build_object('name', x ->> 'name', 'kind', x ->> 'kind', 'language', x ->> 'language')), '[]')
                     from (select x from jsonb_array_elements(r) x limit 500) y(x)));
end $$;

-- ------------------------------------------------------------------ draft_message: your own, to people you may reach
create or replace function draft_message(p_title text, p_body text, p_audience text, p_ref text default null,
                                         p_channels text[] default '{inapp,email}', p_language text default 'en')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ text; why text;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _comm_editor() then
    why := _comm_reach(p_audience, p_ref);
    if why is not null then
      return refuse('communications.message.draft', 'You can draft a message only to people you may send it to, and this audience is not one of them. Pick your own department''s staff, or ask the Communications department to write it.',
                    concat_ws('; ', p_audience, p_ref, why));
    end if;
  end if;
  if coalesce(trim(p_title), '') = '' or coalesce(trim(p_body), '') = '' then
    return refuse('communications.message.draft', 'A message needs a title and what it says.');
  end if;
  if 'sms' = any (p_channels) then
    return refuse('communications.message.draft', 'Texts: Pause and confirm. The law on school texts and the district''s directory information policy (C-01) have not been supplied, so messages go by email and in the app only. UNVERIFIED — LEGAL REVIEW REQUIRED.');
  end if;
  insert into comm_messages (title, body, language, audience, ref, channels, drafted_by)
    values (trim(p_title), _mask_numbers(trim(p_body)), coalesce(p_language, 'en'), p_audience, p_ref, coalesce(p_channels, '{inapp,email}'), current_person_id())
    returning id into id_;
  insert into comm_message_versions (message, language, title, body, drafted_by, approved_by, approved_at)
    values (id_, coalesce(p_language, 'en'), trim(p_title), _mask_numbers(trim(p_body)), current_person_id(), current_person_id(), now());
  perform write_audit('communications.message.draft', 'Allowed', id_);
  return a || jsonb_build_object('id', id_);
end $$;

-- ------------------------------------------------------------------ save_message_version: only who may change it
-- CM-05: another language. A machine draft is saved as such and never sent until a person approves it.
create or replace function save_message_version(p_message text, p_language text, p_title text, p_body text, p_machine boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; m comm_messages;
begin
  select * into m from comm_messages where id = p_message;
  if not found or m.status not in ('Draft', 'Awaiting approval') then
    return jsonb_build_object('allowed', false, 'reason', 'Only a message not yet sent can get another language.');
  end if;
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _comm_may_edit(p_message) then
    return refuse('communications.message.edit', 'Only whoever drafted this message, or the Communications department, can change it. Ask them to add the language.', p_message);
  end if;
  if not (_setting('comm_languages') ? p_language) then
    return refuse('communications.message.draft', format('%s is not one of the district''s message languages.', p_language));
  end if;
  insert into comm_message_versions (message, language, title, body, machine, drafted_by)
    values (p_message, p_language, trim(p_title), _mask_numbers(trim(p_body)), coalesce(p_machine, false), current_person_id())
    on conflict (message, language) do update set title = excluded.title, body = excluded.body, machine = excluded.machine,
      drafted_by = excluded.drafted_by, approved_by = null, approved_at = null;
  return a || jsonb_build_object('id', p_message, 'language', p_language, 'approved', false);
end $$;

-- ------------------------------------------------------------------ approve_message_version: the drafter or Communications
-- Never whoever wrote that version (as before). Otherwise the message's own drafter, or Communications' staff.
create or replace function approve_message_version(p_message text, p_language text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; v comm_message_versions;
begin
  select * into v from comm_message_versions where message = p_message and language = p_language;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such version.'); end if;
  a := authorize('communications.message.draft', null, null, array[v.drafted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not (_comm_editor() or exists (select 1 from comm_messages m where m.id = p_message and m.drafted_by = current_person_id())) then
    return refuse('communications.message.version', 'Only whoever drafted this message, or the Communications department, can approve a language version of it. Ask the Communications department to check it.', p_message);
  end if;
  update comm_message_versions set approved_by = current_person_id(), approved_at = now() where message = p_message and language = p_language;
  perform write_audit('communications.message.version', 'Allowed', format('%s %s approved', p_message, p_language));
  return a || jsonb_build_object('id', p_message, 'language', p_language, 'approved', true);
end $$;

-- ------------------------------------------------------------------ save_alert_template: Communications only
-- Writing an alert template, or changing one (which takes away its approval until a second person approves it again):
-- Communications' staff, or whoever wrote that template.
create or replace function save_alert_template(p_id text, p_title text, p_body text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not (_comm_editor() or exists (select 1 from alert_templates t where t.id = p_id and t.written_by = current_person_id())) then
    return refuse('communications.alert.write', 'Emergency alert templates are written by the Communications department. Ask the Director of Communications to write or change this one.', p_id);
  end if;
  insert into alert_templates (id, title, body, written_by) values (p_id, trim(p_title), _mask_numbers(trim(p_body)), current_person_id())
    on conflict (org_id, id) do update set title = excluded.title, body = excluded.body, written_by = excluded.written_by, approved_by = null, approved_at = null;
  return a || jsonb_build_object('id', p_id, 'approved', false);
end $$;

-- ------------------------------------------------------------------ save_comm_audience: Communications only
-- A saved audience: a name for one of the audience kinds, so a campus or a department is picked once. Saved audiences
-- are Communications' own list (only its staff read them, 0217), so only its staff save or change one.
create or replace function save_comm_audience(p_name text, p_kind text, p_ref text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ uuid;
begin
  a := authorize('communications.message.draft');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _comm_editor() then
    return refuse('communications.audience.save', 'Saved audiences belong to the Communications department. Ask them to save or change this one.', p_name);
  end if;
  if coalesce(trim(p_name), '') = '' or p_kind not in ('staff_all', 'staff_department', 'staff_campus', 'guardians_campus', 'guardians_class', 'guardians_student') then
    return refuse('communications.audience.save', 'An audience needs a name and a kind: staff_all, staff_department, staff_campus, guardians_campus, guardians_class or guardians_student.');
  end if;
  if p_kind <> 'staff_all' and coalesce(trim(p_ref), '') = '' then
    return refuse('communications.audience.save', 'Say which department, campus, class or student it is for.');
  end if;
  select id into id_ from comm_audiences where lower(name) = lower(trim(p_name));
  if id_ is null then
    insert into comm_audiences (name, kind, ref, saved_by) values (trim(p_name), p_kind, nullif(trim(p_ref), ''), current_person_id()) returning id into id_;
  else
    update comm_audiences set kind = p_kind, ref = nullif(trim(p_ref), ''), saved_by = current_person_id(), saved_at = now() where id = id_;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

select _hand_functions_to_app();
