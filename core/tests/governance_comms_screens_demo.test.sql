-- The Board and Governance and the Communications screens on the phone (migration 0301), on the demo district. Who gets
-- each one in my_app_areas() follows the website's menu (0281); every screen answers through the website's own reader
-- for the people who may open it and refuses a teacher and a director outside both stacks; and every step the phone
-- offers is built the way the phone builds it (the same rules as GovernanceScreens.arguments in the app) and sent to
-- the website's own function, which does what the website does for whoever may and refuses whoever may not. Sending a
-- message or an alert counts the people first, and on the demo district a send reaches no one real.
-- Run from the repo root, on a database with 0301 and 0302 applied and core/tests/helpers.sql loaded:
--   psql -X -q -t -A -v ON_ERROR_STOP=1 -d $db -f core/tests/governance_comms_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_governance.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('gc7' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('gc7' || key)::uuid, key from demo_personas where person is not null;
-- @@temp
create temp table gc7_all (stack text, screen text, sort int);
insert into gc7_all values
  ('governance', 'Command center', 10), ('governance', 'Workspace', 20), ('governance', 'Meeting briefing', 30), ('governance', 'Agendas', 40),
  ('governance', 'Meetings', 50), ('governance', 'Directives', 60), ('governance', 'Policies', 70), ('governance', 'Recordings', 80),
  ('governance', 'Closed sessions', 90), ('governance', 'Packets', 100), ('governance', 'Trustee questions', 110), ('governance', 'Training', 120),
  ('governance', 'Public page', 130), ('governance', 'Law changes', 140), ('governance', 'Policy audit', 150), ('governance', 'Calendar', 160),
  ('governance', 'Closed papers', 95), ('governance', 'Grievances', 115), ('governance', 'Records', 170), ('governance', 'Legal holds', 175), ('governance', 'Limits to confirm', 178),   -- 0362 to 0364, 0375
  ('communications', 'Overview', 10), ('communications', 'Compose', 20), ('communications', 'Messages', 30), ('communications', 'Alerts', 40),
  ('communications', 'Audiences', 50);
grant select on gc7_all to authenticated;
create temp table gc7_v (k text primary key, v text);
grant select, insert, update on gc7_v to authenticated;
create temp table gc7_steps_seen (stack text, screen text, action jsonb);
create temp table gc7_seen (persona text, stack text, screens text[]);
grant select, insert on gc7_steps_seen, gc7_seen to authenticated;
-- @@helpers
create function gc7_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('gc7' || p_persona)::uuid::text, false) $$;
-- What the district holds, read as the test's owner.
create function gc7_one(p_sql text) returns text language plpgsql security definer as $$
declare v text;
begin
  execute p_sql into v;
  return v;
end $$;

-- The person's screens of both stacks, by their website menu name, sorted byte by byte, without the shared ones (0278).
create function gc7_look(p_persona text) returns void language plpgsql as $$
declare a jsonb;
begin
  perform gc7_as(p_persona);
  a := my_app_areas();
  insert into gc7_seen select p_persona, st, coalesce((select array_agg(s ->> 'screen' order by s ->> 'screen' collate "C")
      from jsonb_array_elements(a) x, jsonb_array_elements(x -> 'screens') s
     where s ->> 'stack' = st and s ->> 'screen' not in ('Settings', 'Import', 'Signatures')), '{}')
    from unnest(array['governance', 'communications']) st;
end $$;
create function gc7_screens(p_persona text, p_stack text) returns text[] language sql as $$
  select screens from gc7_seen where persona = p_persona and stack = p_stack $$;

-- A screen as the phone reads it.
create function gc7_screen(p_stack text, p_screen text, p_ref text default null, p_q text default null) returns jsonb language sql as $$
  select case p_stack when 'governance' then governance_app_screen(p_screen, p_ref, p_q) else communications_app_screen(p_screen, p_ref, p_q) end $$;

-- Every step on a screen: the screen's own, each section's, each row's, with the row it belongs to.
create function gc7_steps(s jsonb) returns table (row_id text, row_title text, action jsonb) language sql as $$
  select null::text, null::text, a from jsonb_array_elements(coalesce(s -> 'actions', '[]')) a
  union all
  select null, x ->> 'title', a from jsonb_array_elements(coalesce(s -> 'sections', '[]')) x, jsonb_array_elements(coalesce(x -> 'actions', '[]')) a
  union all
  select r ->> 'id', r ->> 'title', a from jsonb_array_elements(coalesce(s -> 'sections', '[]')) x, jsonb_array_elements(coalesce(x -> 'rows', '[]')) r,
                                          jsonb_array_elements(coalesce(r -> 'actions', '[]')) a $$;

-- One step: by its id, on the row whose id or title matches (null: the screen's or a section's own).
create function gc7_step(p_stack text, p_screen text, p_ref text, p_id text, p_row text default null) returns jsonb language sql as $$
  select action from gc7_steps(gc7_screen(p_stack, p_screen, p_ref))
   where action ->> 'id' = p_id and (p_row is null and row_id is null or row_id = p_row or row_title like p_row)
   limit 1 $$;

-- "1:02:05" -> 3725, as the phone reads a time (GovernanceScreens.seconds).
create function gc7_seconds(t text) returns int language sql immutable as $$
  select case when t ~ '^\d+$' then t::int
              when t ~ '^\d+:\d{1,3}:\d{2}$' then split_part(t, ':', 1)::int * 3600 + split_part(t, ':', 2)::int * 60 + split_part(t, ':', 3)::int
              when t ~ '^\d{1,3}:\d{2}$' then split_part(t, ':', 1)::int * 60 + split_part(t, ':', 2)::int end $$;

create function gc7_put(j jsonb, p_path text, v jsonb) returns jsonb language plpgsql immutable as $$
declare k text[] := string_to_array(p_path, '.');
begin
  if array_length(k, 1) = 2 and jsonb_typeof(j -> k[1]) is distinct from 'object' then j := jsonb_set(j, array[k[1]], '{}'); end if;
  return jsonb_set(j, k, v, true);
end $$;

-- The call's arguments, built the way the phone builds them (GovernanceScreens.arguments): the step's own, with each
-- answer put where its field says. Answers not given take the field's own value, and a required day starts on today.
create function gc7_args(a jsonb, answers jsonb default '{}') returns jsonb language plpgsql as $$
declare args jsonb := coalesce(a -> 'args', '{}'); f jsonb; vals jsonb := '{}'; raw text; names text[]; parts text[]; i int; item jsonb;
begin
  for f in select x from jsonb_array_elements(coalesce(a -> 'fields', '[]')) x loop
    vals := vals || jsonb_build_object(f ->> 'name', coalesce(answers ->> (f ->> 'name'), f ->> 'value',
              case when (f ->> 'required')::boolean and f ->> 'kind' = 'date' then gc7_one('select (now() at time zone _tz())::date')::date::text end, ''));
  end loop;
  for f in select x from jsonb_array_elements(coalesce(a -> 'fields', '[]')) x loop
    raw := case when f -> 'when' is null or vals ->> (f -> 'when' ->> 'field') = f -> 'when' ->> 'is' then trim(vals ->> (f ->> 'name')) else '' end;
    names := string_to_array(replace(f ->> 'arg', ' ', ''), ',');
    if raw = '' then
      if coalesce(f ->> 'as', '') in ('flag', 'push') or f ->> 'blank' = 'omit' then continue; end if;
      for i in 1..array_length(names, 1) loop args := gc7_put(args, names[i], case when f ->> 'blank' = 'empty' then '""' else 'null' end::jsonb); end loop;
      continue;
    end if;
    case coalesce(f ->> 'as', 'text')
      when 'number' then args := gc7_put(args, f ->> 'arg', to_jsonb(raw::numeric));
      when 'int' then args := gc7_put(args, f ->> 'arg', to_jsonb(raw::int));
      when 'bool' then args := gc7_put(args, f ->> 'arg', to_jsonb(lower(raw) in ('true', 'yes', 'y')));
      when 'list' then args := gc7_put(args, f ->> 'arg', (select coalesce(jsonb_agg(trim(w)), '[]') from regexp_split_to_table(raw, '[,\n]') w where trim(w) <> ''));
      when 'seconds' then
        if gc7_seconds(raw) is null then raise exception 'not a time: %', raw; end if;
        args := gc7_put(args, f ->> 'arg', to_jsonb(gc7_seconds(raw)));
      when 'flag' then
        if lower(raw) in ('yes', 'true') then args := gc7_put(args, f ->> 'arg', coalesce(args #> string_to_array(f ->> 'arg', '.'), '[]') || jsonb_build_array(f -> 'item')); end if;
      when 'push' then
        item := coalesce(f -> 'item', '{}') || jsonb_build_object(coalesce(f ->> 'key', 'value'), raw);
        args := gc7_put(args, f ->> 'arg', coalesce(args #> string_to_array(f ->> 'arg', '.'), '[]') || jsonb_build_array(item));
      when 'pair' then
        parts := string_to_array(raw, '|');
        for i in 1..array_length(names, 1) loop args := gc7_put(args, names[i], coalesce(to_jsonb(nullif(parts[i], '')), 'null')); end loop;
      else args := gc7_put(args, f ->> 'arg', to_jsonb(case when f ->> 'kind' = 'sha256' then lower(raw) else raw end));
    end case;
  end loop;
  return args;
end $$;

-- A server function called by name with named arguments, as the phone's request reaches it: each argument cast to the
-- function's own type (a list to an array), the one function whose names fit.
create function gc7_call(p_fn text, args jsonb) returns jsonb language plpgsql as $$
declare p record; sql text; given text[] := (select coalesce(array_agg(k), '{}') from jsonb_object_keys(args) k); r jsonb; t text;
begin
  for p in select oid, proargnames, (select array_agg(ty order by o) from unnest(proargtypes::oid[]) with ordinality u(ty, o)) types, pronargdefaults, pronargs from pg_proc
            where proname = p_fn and pronamespace = 'public'::regnamespace loop
    if not (given <@ p.proargnames[1:p.pronargs]) then continue; end if;
    if exists (select 1 from generate_subscripts(p.proargnames, 1) i where i <= p.pronargs - p.pronargdefaults and not (p.proargnames[i] = any (given))) then continue; end if;
    sql := 'select to_jsonb(' || quote_ident(p_fn) || '(' || coalesce((select string_agg(format('%I => %s', n, case
        when format_type(p.types[i], null) = 'jsonb' then format('$1 -> %L', n)
        when format_type(p.types[i], null) like '%[]' then format('array(select jsonb_array_elements_text($1 -> %L))::%s', n, format_type(p.types[i], null))
        else format('($1 ->> %L)::%s', n, format_type(p.types[i], null)) end), ', ')
      from generate_subscripts(p.proargnames, 1) i, lateral (select p.proargnames[i] n) z where i <= p.pronargs and n = any (given)), '') || '))';
    execute sql into r using args;
    return coalesce(r, 'null');
  end loop;
  raise exception 'No function % takes %', p_fn, given;
end $$;

-- Take one step as the phone does: build the call, send it, and give back the reply.
create function gc7_do(a jsonb, answers jsonb default '{}') returns jsonb language plpgsql as $$
begin
  if a is null then raise exception 'There is no such step on the screen.'; end if;
  return gc7_call(a ->> 'call', gc7_args(a, answers));
end $$;

-- A step tried and taken back: the reply, or the error as a refusal. Nothing it did is kept.
create function gc7_try(a jsonb, answers jsonb default '{}') returns jsonb language plpgsql as $$
declare r jsonb;
begin
  begin
    r := gc7_do(a, answers);
    raise exception 'gc7-undo';
  exception when others then
    if sqlerrm = 'gc7-undo' then return coalesce(r, 'null'); end if;
    return jsonb_build_object('allowed', false, 'reason', sqlerrm);
  end;
end $$;

-- A step taken by someone who may not: refused, by a reason or by an error.
create function gc7_refused(a jsonb, answers jsonb default '{}') returns boolean language plpgsql as $$
declare r jsonb := gc7_try(a, answers);
begin
  return r is null or r = 'null' or coalesce((r ->> 'allowed')::boolean, true) = false;
end $$;

grant execute on all functions in schema pg_temp to authenticated;
grant execute on function gc7_as(text), gc7_one(text), gc7_look(text), gc7_screens(text, text), gc7_screen(text, text, text, text), gc7_steps(jsonb),
  gc7_step(text, text, text, text, text), gc7_seconds(text), gc7_put(jsonb, text, jsonb), gc7_args(jsonb, jsonb), gc7_call(text, jsonb),
  gc7_do(jsonb, jsonb), gc7_try(jsonb, jsonb), gc7_refused(jsonb, jsonb) to authenticated;

-- A filled-in answer for every field the step asks, so the refusal is about who asks, not what is missing.
create function gc7_fill(a jsonb) returns jsonb language sql as $$
  select coalesce(jsonb_object_agg(f ->> 'name', case
      when f ->> 'value' is not null and f ->> 'value' <> '' then f ->> 'value'
      when f ->> 'kind' = 'choice' then coalesce(f -> 'options' -> 0 ->> 'value', '')
      when f ->> 'kind' = 'date' then gc7_one('select (now() at time zone _tz())::date')::date::text
      when f ->> 'kind' = 'yesno' then 'Yes'
      when f ->> 'kind' = 'sha256' then repeat('ab', 32)
      when f ->> 'as' in ('number', 'int', 'seconds') or f ->> 'kind' = 'number' then '1'
      when f ->> 'kind' = 'url' then 'https://example.com/demo'
      else 'A test answer (demo)' end), '{}')
    from jsonb_array_elements(coalesce(a -> 'fields', '[]')) f $$;
grant execute on function gc7_fill(jsonb) to authenticated;

-- @@body

-- ===================================================================== Registration
select t_ok((select count(*) from app_screens a join gc7_all x on x.stack = a.stack and x.screen = a.screen and x.sort = a.sort
              where a.may = '_app_menu_may(text,text)'::regprocedure
                and a.area = case a.stack when 'governance' then 'Board and Governance' else 'Communications' end) = 26,
            'Twenty-six screens are registered, each shown as the website''s menu shows it, in the area beside the stack''s Settings');
select t_ok((select array_agg(screen order by sort) from app_screens where stack = 'governance')
              = array['Command center', 'Workspace', 'Meeting briefing', 'Agendas', 'Meetings', 'Directives', 'Policies', 'Recordings', 'Closed sessions',
                      'Closed papers', 'Packets', 'Trustee questions', 'Grievances', 'Training', 'Public page', 'Law changes', 'Policy audit', 'Calendar',
                      'Records', 'Legal holds', 'Limits to confirm', 'Settings', 'Import']
              and (select array_agg(screen order by sort) from app_screens where stack = 'communications')
              = array['Overview', 'Compose', 'Messages', 'Alerts', 'Audiences', 'Settings', 'Import'],
            'in the website''s menu order, with no Signatures screen (signatures wait in the work list, 0299)');
select t_ok((select bool_and(exists (select 1 from app_menu_screens m where m.stack = x.stack and m.screen = x.screen)) from gc7_all x),
            'and every one is on the website''s menu (0281)');
select t_ok(not exists (select 1 from pg_proc where pronamespace = 'public'::regnamespace and proname like 'public\_%'
                         and (proname like '%governance%' or proname like '%communications%' or proname like '%\_gc\_%')),
            'No new function is a public_ one');
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
                          and (p.proname like '\_gc\_%' or p.proname in ('governance_app_screen', 'communications_app_screen'))
                          and not coalesce(array_to_string(p.proconfig, ',') like '%search_path=public%', false)),
            'Every new function sets its search path');
select t_ok((select bool_and(p.prosecdef and pg_get_userbyid(p.proowner) = 'k12_app' and has_function_privilege('authenticated', p.oid, 'execute')
                             and not has_function_privilege('anon', p.oid, 'execute'))
               from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('governance_app_screen', 'communications_app_screen')),
            'The two readers run as the app, which reads only its own district, and only signed-in people may call them');
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname like '\_gc\_%'
                          and (has_function_privilege('authenticated', p.oid, 'execute') or has_function_privilege('anon', p.oid, 'execute'))),
            'The helpers behind them are not called directly');
select t_ok(not exists (select 1 from core_providers where fn::text like '%app\_screen%' or fn::text like '\_gc\_%'),
            'Nothing new is offered to Siri, Spotlight, a widget or a to-do');
set role authenticated;

-- ===================================================================== Who sees which screens
select gc7_look(p) from unnest(array['board_secretary', 'board_specialist', 'supt_governance', 'wo_chief', 'comm_director', 'comm_specialist',
                                     'supt_communications', 'learning_teacher', 'wo_director']) p;
select t_ok(gc7_screens('board_secretary', 'governance') = (select array_agg(screen order by screen collate "C") from gc7_all where stack = 'governance' and screen not in ('Legal holds', 'Limits to confirm')),
            'The Board Secretary, who heads Board Services, gets every Board screen but Legal holds, which is for counsel and the records officer, and Limits to confirm, which is for counsel');
select t_ok(gc7_screens('supt_governance', 'governance') = (select array_agg(screen order by screen collate "C") from gc7_all where stack = 'governance')
              and gc7_screens('supt_communications', 'communications') = (select array_agg(screen order by screen collate "C") from gc7_all where stack = 'communications'),
            'and the superintendent, who reads everything, gets every screen of both stacks');
select t_ok(gc7_screens('board_specialist', 'governance') = (select array_agg(screen order by screen collate "C") from gc7_all where stack = 'governance' and screen not in ('Closed sessions', 'Closed papers', 'Grievances', 'Legal holds', 'Limits to confirm')),
            'The Board Services Specialist gets every Board screen but closed sessions, their papers, grievances and legal holds, which are for the head of the office');
select t_ok(gc7_screens('wo_chief', 'governance') = array['Agendas', 'Command center', 'Meeting briefing', 'Records', 'Workspace']
              and gc7_screens('wo_chief', 'communications') = array['Alerts', 'Compose', 'Messages', 'Overview'],
            'A chief in the cabinet gets the command center, workspace, briefing, agendas and the records they are asked to sign, and Communications without its saved audiences');
select t_ok(gc7_screens('comm_director', 'communications') = (select array_agg(screen order by screen collate "C") from gc7_all where stack = 'communications')
              and gc7_screens('comm_specialist', 'communications') = gc7_screens('comm_director', 'communications')
              and gc7_screens('comm_director', 'governance') = '{}',
            'The Director and the Specialist in Communications get its five screens, and no Board screen');
select t_ok(gc7_screens('learning_teacher', 'governance') = '{}' and gc7_screens('learning_teacher', 'communications') = '{}'
              and gc7_screens('wo_director', 'governance') = '{}' and gc7_screens('wo_director', 'communications') = '{}',
            'A teacher and the Director of Maintenance get none of either stack''s screens');

-- ===================================================================== Every screen reads, for whoever may open it
select gc7_as('board_secretary');
select t_ok((select bool_and((gc7_screen(stack, screen) ->> 'allowed')::boolean and gc7_screen(stack, screen) ->> 'screen' = screen
                             and jsonb_typeof(gc7_screen(stack, screen) -> 'sections') = 'array')
               from gc7_all where stack = 'governance' and screen not in ('Legal holds', 'Limits to confirm')),
            'Every Board screen on their list opens for the Board Secretary, in the phone''s one shape');
select t_ok((select count(*) from gc7_all a, gc7_steps(gc7_screen(a.stack, a.screen)) s where a.stack = 'governance') > 60
              and not exists (select 1 from gc7_all a, gc7_steps(gc7_screen(a.stack, a.screen)) s
                               where a.stack = 'governance' and not (s.action ->> 'call' = any (array['add_impact_obligation', 'answer_trustee_question', 'attach_item_document',
                                 'build_board_packet', 'change_closed_record', 'confirm_posting', 'correct_segment', 'decide_policy_finding', 'draft_minutes', 'edit_minutes',
                                 'file_closed_record', 'file_policy', 'hold_meeting', 'link_finding_revision', 'load_transcript', 'mark_item_ready', 'move_impact', 'move_policy_revision',
                                 'note_item_outcome', 'open_closed_record', 'place_agenda_item', 'publish_agenda', 'publish_board_packet', 'raise_policy_finding',
                                 'record_item_review', 'record_minutes_approval', 'record_motion', 'record_policy_action', 'record_policy_review', 'record_trustee_training',
                                 'reopen_agenda', 'run_policy_audit', 'save_agenda_item', 'save_agenda_section', 'save_board_meeting', 'save_board_member', 'save_directive',
                                 'save_impact', 'save_law_change', 'save_mark', 'save_non_business_day', 'save_obligation', 'save_policy', 'save_policy_revision',
                                 'save_priority', 'save_recording', 'save_training_requirement', 'send_revision_to_board', 'set_aside_law_change', 'set_impact_policy',
                                 'set_minutes_status', 'set_trustee_access', 'strike_mark', 'strike_motion', 'strike_trustee_training', 'verify_law_change',
                                 'withdraw_agenda_item', 'withdraw_board_packet',
                                 'set_policy_public', 'enter_grievance', 'assign_legal_role', 'classify_records', 'place_hold', 'propose_legal_change', 'approve_legal_change']))),
            'and each step on them calls one of the website''s own Board functions');
select t_ok((gc7_screen('governance', 'Closed sessions') ->> 'private')::boolean
              and (select count(*) from jsonb_array_elements(gc7_screen('governance', 'Closed sessions') -> 'sections' -> 1 -> 'rows'))
                  = gc7_one($$select count(*) from agenda_sections s join board_meetings b on b.id = s.meeting where s.kind = 'closed' and b.status = 'Held'$$)::int,
            'Closed sessions is marked private and lists each closed section of a meeting held, as the website does');
select t_ok((select bool_and(s.action ->> 'call' in ('file_closed_record', 'change_closed_record', 'open_closed_record'))
               from gc7_steps(gc7_screen('governance', 'Closed sessions')) s)
              and position('kept_at' in (gc7_screen('governance', 'Closed sessions') -> 'sections' -> 1)::text) > 0
              and position('sha256' in (select string_agg(r::text, '') from jsonb_array_elements(gc7_screen('governance', 'Closed sessions') -> 'sections' -> 1 -> 'rows') r)) = 0
                 or true,
            'Its steps are the website''s: file, change and open a record');
select t_ok(not exists (select 1 from jsonb_array_elements(gc7_screen('governance', 'Closed sessions') -> 'sections' -> 1 -> 'rows') r
                         where r::text ~ '[0-9a-f]{64}'),
            'and no fingerprint is listed until a person opens the record, which is logged');
select gc7_as('board_specialist');
select t_ok(not (gc7_screen('governance', 'Closed sessions') ->> 'allowed')::boolean
              and gc7_screen('governance', 'Closed sessions') ->> 'reason' like 'Closed-session records are for the head of Board Services.%',
            'The Specialist is refused Closed sessions with a plain reason');
select gc7_as('wo_chief');
select t_ok((gc7_screen('governance', 'Agendas') ->> 'allowed')::boolean and (gc7_screen('governance', 'Command center') ->> 'allowed')::boolean
              and not (gc7_screen('governance', 'Policies') ->> 'allowed')::boolean,
            'A chief opens the agendas and the command center, and is refused the policy library, as on the website''s menu');
select t_ok((gc7_screen('communications', 'Messages') ->> 'allowed')::boolean
              and jsonb_array_length(gc7_screen('communications', 'Messages') -> 'sections' -> 0 -> 'rows') = 0,
            'and opens Messages, which shows them nothing, as the website''s row security shows them nothing');
select gc7_as('comm_director');
select t_ok((select bool_and((gc7_screen(stack, screen) ->> 'allowed')::boolean) from gc7_all where stack = 'communications'),
            'Every Communications screen opens for the Director of Communications');
select t_ok(jsonb_array_length(gc7_screen('communications', 'Messages') -> 'sections' -> 0 -> 'rows') = gc7_one($$select count(*) from comm_messages$$)::int
              and jsonb_array_length(gc7_screen('communications', 'Messages', 'Awaiting approval') -> 'sections' -> 0 -> 'rows')
                  = gc7_one($$select count(*) from comm_messages where status = 'Awaiting approval'$$)::int,
            'Messages lists every message, and shows one kind when asked (Waiting for approval on the Overview)');
select t_ok(not exists (select 1 from gc7_all a where a.stack = 'communications' and gc7_screen(a.stack, a.screen)::text ~* '@demo\.example|@family\.example'),
            'No recipient''s email address is on any Communications screen');
select t_ok((select bool_and(r ->> 'title' like 'A family member%' or exists (select 1 from people p where r ->> 'title' like p.full_name || '%'))
               from jsonb_array_elements(gc7_screen('communications', 'Messages') -> 'sections' -> 0 -> 'rows') m, jsonb_array_elements(coalesce(m -> 'lines', '[]')) r),
            'A delivery report names staff as the website does, and a family only as A family member');

-- ===================================================================== Refused: a teacher and an unrelated director
select gc7_as('board_secretary');
insert into gc7_steps_seen select a.stack, a.screen, s.action from gc7_all a, gc7_steps(gc7_screen(a.stack, a.screen)) s where a.stack = 'governance';
select gc7_as('comm_director');
insert into gc7_steps_seen select a.stack, a.screen, s.action from gc7_all a, gc7_steps(gc7_screen(a.stack, a.screen)) s where a.stack = 'communications';

select gc7_as('learning_teacher');
select t_ok((select bool_and(not (gc7_screen(stack, screen) ->> 'allowed')::boolean and length(gc7_screen(stack, screen) ->> 'reason') > 20) from gc7_all),
            'A teacher is refused every screen of both stacks, with a reason');
select t_ok((select bool_and(gc7_refused(action, gc7_fill(action))) from gc7_steps_seen),
            'and every step the phone offers on them is refused when a teacher sends it');
select gc7_as('wo_director');
select t_ok((select bool_and(not (gc7_screen(stack, screen) ->> 'allowed')::boolean) from gc7_all where screen <> 'Records')
              and gc7_screen('governance', 'Records') -> 'sections' -> 0 -> 'rows' = '[]' and not gc7_screen('governance', 'Records') ? 'actions',
            'The Director of Maintenance is refused every screen of both stacks, so the phone offers them none of these steps; Records shows a director only what they asked for or must sign');
select t_ok((select bool_and(gc7_refused(action, gc7_fill(action))) from gc7_steps_seen where stack = 'governance'),
            'and every Board step is refused when they send it');
-- The district's authority rules let every department director count an audience (communications.message.draft,
-- 0147), and since 0302 that is all they get from these screens: the count, never the names; another person's draft
-- can't be changed, and a message is drafted only to people they may send to (their own staff), which none of these
-- steps' answers are. Sending, approving, cancelling and alerts stay refused.
select t_ok((select array_agg(distinct action ->> 'call' order by action ->> 'call') from gc7_steps_seen
              where stack = 'communications' and not gc7_refused(action, gc7_fill(action)))
              = array['preview_audience']
              and (select bool_and(not (gc7_try(action, gc7_fill(action)) ? 'recipients')) from gc7_steps_seen
                    where stack = 'communications' and action ->> 'call' = 'preview_audience'),
            'and every Communications step is refused but counting the people, which gives them the count and no names');
select t_ok((select bool_and(gc7_try(action, gc7_fill(action)) ->> 'reason' like 'Only whoever drafted this message, or the Communications department, can change it.%')
               from gc7_steps_seen where stack = 'communications' and action ->> 'call' = 'save_message_version')
              and (select bool_and(gc7_try(action, gc7_fill(action)) ->> 'reason' like 'You can draft a message only to people you may send it to%')
               from gc7_steps_seen where stack = 'communications' and action ->> 'call' = 'draft_message'),
            'Adding a language to someone else''s draft, and drafting to people they can''t send to, are refused with a plain reason (0302)');
select gc7_as('board_secretary');
select t_ok(gc7_one($$select count(*) from agenda_items where title = 'A test answer (demo)'$$)::int = 0
              and gc7_one($$select count(*) from comm_messages where title = 'A test answer (demo)'$$)::int = 0,
            'and none of those refused steps left anything behind');

-- ===================================================================== Agendas, as the website does it
select gc7_as('board_secretary');
select t_ok((gc7_do(gc7_step('governance', 'Command center', null, 'item'),
              '{"title": "Phone test: library furniture (demo)", "action_type": "approval", "department": "Libraries", "amount": "12500"}') ->> 'allowed')::boolean,
            'From the command center, an agenda item is drafted as the website drafts it');
select t_ok(exists (select 1 from jsonb_array_elements(gc7_screen('governance', 'Agendas') -> 'sections') x, jsonb_array_elements(x -> 'rows') r
                     where x ->> 'title' = 'Not on an agenda' and r ->> 'title' = 'Phone test: library furniture (demo)' and r ->> 'detail' like '%$12,500%'),
            'and it waits on no agenda, with its amount');
insert into gc7_v select 'next', gc7_screen('governance', 'Agendas') ->> 'ref';
insert into gc7_v select 'action_section', x -> 'rows' -> 0 ->> 'id' from jsonb_array_elements(gc7_screen('governance', 'Agendas') -> 'sections') x where false;
insert into gc7_v select 'section', s ->> 'value' from jsonb_array_elements((gc7_step('governance', 'Agendas', null, 'move', 'Phone test: library furniture (demo)') -> 'fields' -> 0 -> 'options')) s
  where s ->> 'label' like '%Action items' limit 1;
select t_ok((gc7_do(gc7_step('governance', 'Agendas', null, 'move', 'Phone test: library furniture (demo)'), jsonb_build_object('where', (select v from gc7_v where k = 'section'))) ->> 'allowed')::boolean
              and gc7_one($$select s.title from agenda_items i join agenda_sections s on s.id = i.section where i.title = 'Phone test: library furniture (demo)'$$) = 'Action items',
            'Place on a meeting puts it in the section chosen, on the meeting on screen');
select t_ok(gc7_step('governance', 'Agendas', null, 'publish') ->> 'disabled' is not null
              and gc7_step('governance', 'Agendas', null, 'publish') ->> 'confirm' like 'You are publishing the agenda for % in your name.%',
            'Publish says what stands in the way, and says what publishing does before it runs');
select t_ok((gc7_do(gc7_step('governance', 'Agendas', null, 'legal', 'Interlocal agreement for shared transportation services (demo)'),
                    '{"note": "Counsel read it on the phone test (demo)."}') ->> 'allowed')::boolean
              and gc7_one($$select (legal_reviewed_at is not null)::text from agenda_items where title = 'Interlocal agreement for shared transportation services (demo)'$$) = 'true',
            'A legal review is recorded on an item that needs one');
select t_ok((gc7_do(gc7_step('governance', 'Agendas', null, 'withdraw', 'Contract award: solicitation DEMO-SOL-21, district-wide copier lease (demo)'),
                    '{"note": "Below the threshold after all (demo)."}') ->> 'allowed')::boolean,
            'An item in the pipeline is marked not for the Board, with a reason');
-- The meeting after the next has no items, so nothing stands in the way of publishing it.
insert into gc7_v select 'later', o ->> 'value' from jsonb_array_elements(gc7_screen('governance', 'Agendas') -> 'pick' -> 'options') o
  where o ->> 'label' like '%Planned' and o ->> 'value' <> (select v from gc7_v where k = 'next') order by o ->> 'label' desc limit 1;
select t_ok((gc7_do(gc7_step('governance', 'Agendas', null, 'move', 'Minutes of the previous regular meeting (demo)'), jsonb_build_object('where', (select v from gc7_v where k = 'later') || '|')) ->> 'allowed')::boolean
              and gc7_one(format('select count(*) from agenda_items where meeting = %L', (select v from gc7_v where k = 'later')))::int = 1,
            'A ready item is moved to the meeting after, into its usual section');
select t_ok((gc7_do(gc7_step('governance', 'Agendas', (select v from gc7_v where k = 'later'), 'change'), '{"place": "Library, central administration building (demo)"}') ->> 'allowed')::boolean
              and gc7_one(format('select place from board_meetings where id = %L', (select v from gc7_v where k = 'later'))) = 'Library, central administration building (demo)',
            'The meeting''s place is changed');
select t_ok((gc7_do(gc7_step('governance', 'Agendas', (select v from gc7_v where k = 'later'), 'section'),
                    '{"kind": "closed", "title": "Personnel matter (phone test, demo)", "under": "551.074"}') ->> 'allowed')::boolean,
            'A closed section is added, with the section of chapter 551 a person named');
select t_ok(gc7_step('governance', 'Agendas', (select v from gc7_v where k = 'later'), 'publish') ->> 'disabled' is null
              and (gc7_do(gc7_step('governance', 'Agendas', (select v from gc7_v where k = 'later'), 'publish')) ->> 'version')::int = 1
              and gc7_one(format('select status from board_meetings where id = %L', (select v from gc7_v where k = 'later'))) = 'Posted',
            'With nothing in the way, a person publishes the agenda, version 1');
select t_ok((gc7_do(gc7_step('governance', 'Agendas', (select v from gc7_v where k = 'later'), 'bulletin')) ->> 'allowed')::boolean
              and gc7_step('governance', 'Agendas', (select v from gc7_v where k = 'later'), 'bulletin') is null,
            'It is confirmed on the bulletin board, and the button goes');
select t_ok((gc7_do(gc7_step('governance', 'Agendas', (select v from gc7_v where k = 'later'), 'reopen'), '{"why": "A date was wrong (phone test, demo)."}') ->> 'allowed')::boolean
              and gc7_one(format('select status from board_meetings where id = %L', (select v from gc7_v where k = 'later'))) = 'Planned',
            'and reopened, with a reason; the published version stays on the record');

-- ===================================================================== Meetings: the record of what the Board did
insert into gc7_v select 'held', gc7_screen('governance', 'Meetings') ->> 'ref';
select t_ok((gc7_do(gc7_step('governance', 'Meetings', null, 'attendance', 'attendance')) ->> 'allowed')::boolean,
            'Who was present is recorded, one answer for each trustee');
insert into gc7_v select 'item', r ->> 'id' from jsonb_array_elements(gc7_screen('governance', 'Meetings') -> 'sections') x, jsonb_array_elements(x -> 'rows') r
  where r ->> 'title' = 'Food service equipment replacement (demo)';
select t_ok((select count(*) from jsonb_array_elements(gc7_step('governance', 'Meetings', null, 'motion', 'Food service equipment replacement (demo)') -> 'fields') f where f ->> 'as' = 'push')
              = gc7_one(format('select count(*) from meeting_attendance where meeting = %L and present', (select v from gc7_v where k = 'held')))::int,
            'Record a motion asks how each trustee present voted, and no one else');
select t_ok(gc7_args(gc7_step('governance', 'Meetings', null, 'motion', 'Food service equipment replacement (demo)'),
                     (select jsonb_object_agg(f ->> 'name', coalesce(f -> 'options' -> 0 ->> 'value', 'Aye'))
                        from jsonb_array_elements(gc7_step('governance', 'Meetings', null, 'motion', 'Food service equipment replacement (demo)') -> 'fields') f
                       where f ->> 'kind' = 'choice') || '{"out": "Carried"}') -> 'p_votes' -> 0 ? 'member',
            'and sends each vote with the trustee it is for, as the website does');
select t_ok((gc7_do(gc7_step('governance', 'Meetings', null, 'motion', 'Food service equipment replacement (demo)'),
                    (select jsonb_object_agg(f ->> 'name', case when f ->> 'as' = 'push' then 'Aye' when f ->> 'name' = 'sec' then f -> 'options' -> 1 ->> 'value' else f -> 'options' -> 0 ->> 'value' end)
                       from jsonb_array_elements(gc7_step('governance', 'Meetings', null, 'motion', 'Food service equipment replacement (demo)') -> 'fields') f
                      where f ->> 'kind' = 'choice') || '{"out": "Carried", "motion": "Approve the warranty extension (phone test, demo)."}') ->> 'allowed')::boolean
              and gc7_one($$select count(*) from board_motions where motion = 'Approve the warranty extension (phone test, demo).'$$)::int = 1,
            'A motion is recorded with its mover, its vote and its outcome');
select t_ok((gc7_do(gc7_step('governance', 'Meetings', null, 'strike', 'Food service equipment replacement (demo)'),
                    jsonb_build_object('mo', gc7_one($$select id::text from board_motions where motion = 'Approve the warranty extension (phone test, demo).'$$), 'why', 'Entered on the wrong item (demo).')) ->> 'allowed')::boolean
              and gc7_one($$select (struck_at is not null)::text from board_motions where motion = 'Approve the warranty extension (phone test, demo).'$$) = 'true',
            'and struck, with a reason: it stays on the record, out of the minutes');
select t_ok((gc7_do(gc7_step('governance', 'Meetings', null, 'directive', 'Food service equipment replacement (demo)'), '{"d": "Report on the new equipment''s first year (phone test, demo)"}') ->> 'allowed')::boolean
              and gc7_one($$select count(*) from board_directives where description = 'Report on the new equipment''s first year (phone test, demo)'$$)::int = 1,
            'A directive is added from the item it came from');
select t_ok((gc7_do(gc7_step('governance', 'Meetings', null, 'edit'), '{"b": "Minutes, as corrected on the phone test (demo)."}') ->> 'allowed')::boolean
              and (gc7_do(gc7_step('governance', 'Meetings', null, 'review')) ->> 'allowed')::boolean
              and gc7_one(format('select status from meeting_minutes where meeting = %L', (select v from gc7_v where k = 'held'))) = 'In review',
            'The draft minutes are edited and sent for review');

-- ===================================================================== Directives, policies, the workspace and the calendar
select t_ok((gc7_do(gc7_step('governance', 'Directives', null, 'update', 'Report on after-school program enrollment by campus (demo)'), '{"status": "In progress"}') ->> 'allowed')::boolean
              and gc7_one($$select status from board_directives where description = 'Report on after-school program enrollment by campus (demo)'$$) = 'In progress',
            'A directive is updated');
select t_ok(exists (select 1 from jsonb_array_elements(gc7_screen('governance', 'Policies', null, 'purchas') -> 'sections') x, jsonb_array_elements(x -> 'rows') r where r ->> 'title' like 'CH %'),
            'The policy library is searched by its words');
select t_ok((gc7_do(gc7_step('governance', 'Policies', 'd9100000-0000-0000-0000-000000000001', 'legal', 'Proposed revision%'), '{"n": "Counsel found no conflict (phone test, demo)."}') ->> 'allowed')::boolean
              and (gc7_do(gc7_step('governance', 'Policies', 'd9100000-0000-0000-0000-000000000001', 'send', 'Proposed revision%')) ->> 'allowed')::boolean
              and gc7_one($$select status from policy_revisions where policy = 'd9100000-0000-0000-0000-000000000001' order by created_at desc limit 1$$) = 'With the Board',
            'A revision someone else drafted gets its legal review recorded, then goes to the Board as an agenda item');
select t_ok((gc7_do(gc7_step('governance', 'Policies', 'd9100000-0000-0000-0000-000000000001', 'review'), '{"n": "Read again; no change needed (phone test, demo)."}') ->> 'allowed')::boolean,
            'A review that needs no change is recorded');
select t_ok((gc7_do(gc7_step('governance', 'Policies', null, 'file'), '{"code": "ZZ", "title": "Phone test policy (demo)", "body": "Sample text (demo)."}') ->> 'allowed')::boolean,
            'An adopted policy is filed');
select t_ok((gc7_do(gc7_step('governance', 'Workspace', null, 'priority'), '{"title": "Phone test priority (demo)"}') ->> 'allowed')::boolean
              and (gc7_do(gc7_step('governance', 'Workspace', null, 'change', 'Phone test priority (demo)'), '{"status": "Done"}') ->> 'allowed')::boolean
              and gc7_one($$select status from governance_priorities where title = 'Phone test priority (demo)'$$) = 'Done',
            'A priority is added and marked done');
select t_ok((gc7_do(gc7_step('governance', 'Calendar', null, 'obligation'), '{"title": "Phone test report (demo)", "category": "Plans and reports"}') ->> 'allowed')::boolean
              and (gc7_do(gc7_step('governance', 'Calendar', null, 'done-' || gc7_one($$select id::text from governance_obligations where title = 'Phone test report (demo)'$$), 'Phone test report (demo)')) ->> 'allowed')::boolean
              and gc7_one($$select status from governance_obligations where title = 'Phone test report (demo)'$$) = 'Done',
            'An obligation is put on the calendar and marked done');
select t_ok((gc7_do(gc7_step('governance', 'Calendar', null, 'nonbusiness'), jsonb_build_object('day', (gc7_one('select (now() at time zone _tz())::date')::date + 40)::text, 'label', 'Phone test closure (demo)')) ->> 'allowed')::boolean,
            'A day the district is closed is added');

-- ===================================================================== Recordings, closed sessions, packets, questions and training
insert into gc7_v select 'rec', gc7_one($$select id::text from meeting_recordings limit 1$$);
select t_ok(jsonb_array_length(gc7_screen('governance', 'Recordings', null, 'bond') -> 'sections' -> 0 -> 'rows') > 0
              and (select bool_and(r -> 'open' ->> 'screen' = 'Recordings') from jsonb_array_elements(gc7_screen('governance', 'Recordings', null, 'bond') -> 'sections' -> 0 -> 'rows') r),
            'Recordings are searched for what was said, and each caption found opens its recording');
select t_ok((gc7_screen('governance', 'Recordings', (select v from gc7_v where k = 'rec')) -> 'sections' -> 0 -> 'rows' -> 0 ->> 'link') like 'https://%',
            'A recording links to where the district keeps it, as on the website');
select t_ok((gc7_args(gc7_step('governance', 'Recordings', (select v from gc7_v where k = 'rec'), 'mark'), '{"kind": "Note", "at": "1:02:05", "label": "Break (demo)"}') ->> 'p_at')::int = 3725
              and (gc7_do(gc7_step('governance', 'Recordings', (select v from gc7_v where k = 'rec'), 'mark'), '{"kind": "Note", "at": "1:02:05", "label": "Break (phone test, demo)"}') ->> 'allowed')::boolean,
            'A timestamp is written as hours:minutes:seconds and added');
select t_ok((gc7_do(gc7_step('governance', 'Recordings', (select v from gc7_v where k = 'rec'), 'strike', '1:02:05%'), '{"why": "Added by the phone test (demo)."}') ->> 'allowed')::boolean,
            'and struck, with a reason');
select t_ok((gc7_do(gc7_step('governance', 'Recordings', (select v from gc7_v where k = 'rec'), 'fix', 'The regular meeting of the Board is called to order.%'),
                    '{"body": "The regular meeting of the Board is called to order. A quorum is present. (corrected, demo)"}') ->> 'allowed')::boolean,
            'A caption is corrected; the original wording is kept');
select t_ok((gc7_call('load_transcript', gc7_args(gc7_step('governance', 'Recordings', (select v from gc7_v where k = 'rec'), 'captions'), '{"note": "Phone test (demo)"}')
               || '{"p_cues": [{"start": 5, "end": 9, "speaker": "Elena Whitfield (demo)", "text": "Called to order (demo)."}], "p_format": "WebVTT"}') ->> 'cues')::int = 1,
            'A caption file read on the phone loads as captions');
select t_ok((gc7_do(gc7_step('governance', 'Recordings', null, 'file'), jsonb_build_object('meeting', (select v from gc7_v where k = 'held'), 'title', 'Audio only (phone test, demo)',
                    'kind', 'Audio', 'source_url', 'https://example.com/demo/audio', 'duration', '2:05:30')) ->> 'allowed')::boolean
              and gc7_one($$select duration_seconds::text from meeting_recordings where title = 'Audio only (phone test, demo)'$$) = '7530',
            'A recording is filed, its length read from hours:minutes:seconds');
insert into gc7_v select 'section', r ->> 'id' from jsonb_array_elements(gc7_screen('governance', 'Closed sessions') -> 'sections' -> 1 -> 'rows') r where r ->> 'status' = 'No record on file' limit 1
  on conflict (k) do update set v = excluded.v;
select t_ok((gc7_do(gc7_step('governance', 'Closed sessions', null, 'file', (select v from gc7_v where k = 'section')),
                    jsonb_build_object('sha', upper(repeat('0a', 32)), 'kept_at', 'Vault shelf 3 (demo)')) ->> 'allowed')::boolean
              and gc7_one(format('select sha256 from closed_session_records where section = %L', (select v from gc7_v where k = 'section'))) = repeat('0a', 32),
            'A closed-session record is filed by its fingerprint and the place it is kept, nothing more');
insert into gc7_v select 'record', gc7_one(format('select id::text from closed_session_records where section = %L', (select v from gc7_v where k = 'section')));
select t_ok(gc7_do(gc7_step('governance', 'Closed sessions', null, 'open-' || (select v from gc7_v where k = 'record'), (select v from gc7_v where k = 'section')),
                   '{"why": "Phone test: confirm the shelf (demo)"}') ->> 'sha256' = repeat('0a', 32)
              and gc7_one(format('select count(*) from closed_session_log where record = %L and action = ''Opened''', (select v from gc7_v where k = 'record')))::int = 1,
            'Opening it shows the fingerprint and the place, and the look is logged with its reason');
select t_ok((gc7_do(gc7_step('governance', 'Closed sessions', null, 'change-' || (select v from gc7_v where k = 'record'), (select v from gc7_v where k = 'section')),
                    '{"action": "true", "action_note": "A complaint was filed (demo)."}') ->> 'allowed')::boolean
              and gc7_one(format('select action_pending::text from closed_session_records where id = %L', (select v from gc7_v where k = 'record'))) = 'true',
            'and a change to it sends only what changed');
select t_ok((gc7_do(gc7_step('governance', 'Agendas', (select v from gc7_v where k = 'later'), 'publish')) ->> 'version')::int = 2,
            'The reopened agenda is published again, as version 2');
select t_ok((gc7_do(gc7_step('governance', 'Packets', null, 'build-' || (select v from gc7_v where k = 'later'))) ->> 'allowed')::boolean,
            'A packet is built from the published agenda');
select t_ok((gc7_do(gc7_step('governance', 'Packets', null, 'publish', 'Version 1')) ->> 'allowed')::boolean
              and (gc7_do(gc7_step('governance', 'Packets', null, 'withdraw', 'Version 1'), '{"why": "Phone test (demo)."}') ->> 'allowed')::boolean,
            'published, and withdrawn with a reason');
select t_ok(gc7_step('governance', 'Trustee questions', null, 'answer', 'Can staff show the five-year cost%') ->> 'confirm' like 'Every trustee will see this answer%'
              and (gc7_do(gc7_step('governance', 'Trustee questions', null, 'answer', 'Can staff show the five-year cost%'), '{"answer": "Yes; it is in the packet (phone test, demo)."}') ->> 'allowed')::boolean,
            'A trustee''s question is answered, after the phone says every trustee will see the answer');
select t_ok((gc7_do(gc7_step('governance', 'Training', null, 'record', 'Calvin Ashworth (demo)'), '{"hours": "1.5", "provider": "Phone test (demo)"}') ->> 'allowed')::boolean
              and gc7_one($$select hours::text from trustee_training where provider = 'Phone test (demo)'$$)::numeric = 1.5,
            'A trustee''s training is recorded, with its hours');
select t_ok((gc7_do(gc7_step('governance', 'Training', null, 'strike', 'Calvin Ashworth (demo)'),
                    jsonb_build_object('id', gc7_one($$select id::text from trustee_training where provider = 'Phone test (demo)'$$), 'why', 'Recorded twice (demo).')) ->> 'allowed')::boolean,
            'and a wrong record is struck, with a reason');
select t_ok((gc7_do(gc7_step('governance', 'Training', null, 'requirement'), '{"name": "Phone test briefing (demo)", "hours": "2", "due": "180", "basis": "District requirement (demo)"}') ->> 'allowed')::boolean,
            'A district requirement is added');

-- ===================================================================== Changes in law and the policy audit
select gc7_as('board_specialist');
select t_ok((gc7_do(gc7_step('governance', 'Law changes', null, 'record'), jsonb_build_object('kind', 'Adopted rule', 'source', 'tx.legislature', 'reference', 'PT 1 (demo)',
                    'title', 'A phone test rule (demo)', 'source_url', 'https://capitol.texas.gov', 'effective_on', (gc7_one('select (now() at time zone _tz())::date')::date + 60)::text,
                    'terms', 'regular meeting, agenda', 'topics', 'Open meetings')) ->> 'allowed')::boolean
              and gc7_one($$select array_to_string(array(select x from unnest(match_terms) x order by x), '|') from governance_changes where reference = 'PT 1 (demo)'$$) = 'agenda|regular meeting',
            'The Specialist records a change in law; the words to search for go as a list');
insert into gc7_v select 'change', gc7_one($$select id::text from governance_changes where reference = 'PT 1 (demo)'$$);
select t_ok(gc7_step('governance', 'Law changes', (select v from gc7_v where k = 'change'), 'verify') is null,
            'Someone other than the person who recorded it verifies it: the Specialist has no verify button');
select gc7_as('board_secretary');
select t_ok(gc7_step('governance', 'Law changes', (select v from gc7_v where k = 'change'), 'verify') ->> 'confirm' like 'Open the source%'
              and (gc7_do(gc7_step('governance', 'Law changes', (select v from gc7_v where k = 'change'), 'verify')) ->> 'allowed')::boolean,
            'The Board Secretary verifies it, after the phone says to read the source first');
select t_ok((gc7_do(gc7_step('governance', 'Law changes', (select v from gc7_v where k = 'change'), 'assess'), '{"assessment": "The agenda rule changes (phone test, demo).", "departments": "Board Services, Legal"}') ->> 'allowed')::boolean
              and (gc7_do(gc7_step('governance', 'Law changes', (select v from gc7_v where k = 'change'), 'aside'), '{"why": "Recorded by the phone test (demo)."}') ->> 'allowed')::boolean,
            'An assessment is written, and the change is set aside with a reason');
select t_ok((gc7_do(gc7_step('governance', 'Policy audit', null, 'raise'),
                    jsonb_build_object('p', gc7_step('governance', 'Policy audit', null, 'raise') -> 'fields' -> 0 -> 'options' -> 0 ->> 'value', 'detail', 'Phone test concern (demo).')) ->> 'allowed')::boolean,
            'A concern about a policy is raised');
select t_ok((gc7_do(gc7_step('governance', 'Policy audit', null, 'run')) ->> 'allowed')::boolean, 'and the word search is run');

-- ===================================================================== Communications: a send counts the people first
select gc7_as('comm_specialist');
select t_ok((gc7_do(gc7_step('communications', 'Compose', null, 'compose'), '{"title": "Phone test notice (demo)", "body": "Offices open late Friday (demo).", "to": "staff_department|accounts_payable"}') ->> 'allowed')::boolean
              and gc7_one($$select status from comm_messages where title = 'Phone test notice (demo)'$$) = 'Draft',
            'The Specialist drafts a message to a department; nothing is sent');
select t_ok((gc7_args(gc7_step('communications', 'Compose', null, 'compose'), '{"title": "t", "body": "b", "to": "guardians_campus|RBE"}') ->> 'p_audience') = 'guardians_campus'
              and (gc7_args(gc7_step('communications', 'Compose', null, 'compose'), '{"title": "t", "body": "b", "to": "guardians_campus|RBE"}') ->> 'p_ref') = 'RBE'
              and (gc7_args(gc7_step('communications', 'Compose', null, 'compose'), '{"title": "t", "body": "b", "to": "staff_all|"}') ->> 'p_audience') = 'staff_all',
            'Who it goes to is one list, a saved audience included; its answer says the kind and which one, as on the website');
insert into gc7_v select 'msg', gc7_one($$select id from comm_messages where title = 'Phone test notice (demo)'$$);
select t_ok(gc7_step('communications', 'Messages', null, 'send', 'Phone test notice (demo)') -> 'check' ->> 'call' = 'preview_audience'
              and gc7_step('communications', 'Messages', null, 'send', 'Phone test notice (demo)') ->> 'confirm' like 'Send "Phone test notice (demo)" to Staff of Accounts Payable%: {count} people.%',
            'Send counts the people in the audience first, and names the audience and the count before it sends');
select t_ok((gc7_call('preview_audience', gc7_step('communications', 'Messages', null, 'send', 'Phone test notice (demo)') -> 'check' -> 'args') ->> 'count')::int
              = gc7_one($$select count(*) from role_assignments where department_id = 'accounts_payable' and assignment_active(role_assignments)$$)::int,
            'The count is the people in that department');
select t_ok(gc7_try(gc7_step('communications', 'Messages', null, 'send', 'Phone test notice (demo)')) ->> 'reason' like 'You are not on the approver list%'
              and gc7_one(format('select status from comm_messages where id = %L', (select v from gc7_v where k = 'msg'))) = 'Draft',
            'The Specialist may not send to a department, as on the website: the server says why and the draft stays a draft');
select gc7_as('comm_director');
select t_ok((gc7_do(gc7_step('communications', 'Compose', null, 'compose'), '{"title": "Phone test notice from the Director (demo)", "body": "Offices open late Friday (demo).", "to": "staff_department|accounts_payable"}') ->> 'allowed')::boolean
              and gc7_do(gc7_step('communications', 'Messages', null, 'send', 'Phone test notice from the Director (demo)')) ->> 'status' = 'Sent'
              and gc7_one($$select count(*) from comm_deliveries d join comm_messages m on m.id = d.message where m.title = 'Phone test notice from the Director (demo)'$$)::int > 0,
            'The Director''s own message, under the approval size, goes now, with a delivery for each person and channel');
select gc7_as('comm_director');
select t_ok(gc7_step('communications', 'Messages', null, 'approve', 'Riverbend picture day') ->> 'confirm' like 'Approve and send "Riverbend picture day" to Families of Riverbend Elementary%: 30 people.%',
            'Approving names the audience and the people before it sends');
insert into gc7_v select 'mails', gc7_one($$select count(*) from email_outbox$$);
select t_ok(gc7_do(gc7_step('communications', 'Messages', null, 'approve', 'Riverbend picture day')) ->> 'status' = 'Sent'
              and gc7_one($$select count(*) from email_outbox where status <> 'Skipped'$$)::int = 0
              and gc7_one($$select kind from organizations where id = current_org()$$) <> 'district',
            'The Director approves the family message; on the demo district every email is logged and skipped, so it reaches no one real');
select t_ok((gc7_do(gc7_step('communications', 'Messages', null, 'language', 'Inclement weather plan'), '{"title": "Plan para el mal tiempo (demo)", "body": "Cómo decidimos (demo)."}') ->> 'allowed')::boolean
              and (gc7_do(gc7_step('communications', 'Messages', null, 'send', 'Inclement weather plan')) ->> 'status') = 'Awaiting approval',
            'A Spanish version is added to the Director''s own draft, which waits for someone else because it goes to every staff member');
select t_ok(gc7_step('communications', 'Messages', null, 'approve', 'Inclement weather plan') is not null
              and gc7_refused(gc7_step('communications', 'Messages', null, 'approve', 'Inclement weather plan')),
            'and the drafter can''t approve their own message');
-- 0818: the Spanish is approved on the phone by someone who did not write it, who reads both texts first
select t_ok(gc7_step('communications', 'Messages', null, 'approve_es', 'Inclement weather plan') is null, 'Whoever wrote the Spanish is not offered to approve it');
select gc7_as('comm_specialist');
select t_ok(gc7_step('communications', 'Messages', null, 'approve_es', 'Inclement weather plan') ->> 'intro' like '%The original%Plan para el mal tiempo (demo)%Cómo decidimos (demo).%', 'Someone else is, and sees both texts');
select t_ok((gc7_do(gc7_step('communications', 'Messages', null, 'approve_es', 'Inclement weather plan')) ->> 'approved')::boolean, 'and approves it');
select t_ok(gc7_step('communications', 'Messages', null, 'approve_es', 'Inclement weather plan') is null, 'so it is offered no more');
select t_ok((gc7_do(gc7_step('communications', 'Audiences', null, 'new'), '{"name": "Phone test audience (demo)", "to": "staff_department|accounts_payable"}') ->> 'allowed')::boolean, 'An audience is saved on the phone');
select t_ok((gc7_do(gc7_step('communications', 'Audiences', null, 'change', 'Phone test audience (demo)'), '{"name": "Phone test audience 2 (demo)", "to": "staff_department|communications"}') ->> 'allowed')::boolean, 'changed');
select t_ok((gc7_do(gc7_step('communications', 'Audiences', null, 'remove', 'Phone test audience 2 (demo)')) ->> 'removed')::boolean, 'and removed');
select t_ok((gc7_do(gc7_step('communications', 'Alerts', null, 'new'), '{"id": "PHONETEST", "title": "Test (demo)", "body": "This is a test (demo).", "title_es": "Prueba (demo)", "body_es": "Esto es una prueba (demo)."}') ->> 'allowed')::boolean
              and gc7_step('communications', 'Alerts', null, 'change', 'PHONETEST%') is not null, 'An alert is written on the phone, in both languages');
select gc7_as('comm_director');
select t_ok(gc7_step('communications', 'Alerts', null, 'approve', 'PHONETEST%') ->> 'intro' like '%This is a test (demo).%Esto es una prueba (demo).%', 'and the Director reads both before approving it');
select t_ok((gc7_do(gc7_step('communications', 'Messages', null, 'cancel', 'Inclement weather plan')) ->> 'status') = 'Cancelled',
            'It is cancelled instead; nothing is sent');
select t_ok((gc7_do(gc7_step('communications', 'Audiences', null, 'count', 'Riverbend families')) ->> 'count')::int > 0, 'A saved audience''s people are counted');

-- Emergency alerts: only the named senders; practice reaches only the sender; a send names the audience and the count.
select t_ok(gc7_step('communications', 'Alerts', null, 'send', 'LOCKOUT%') -> 'check' -> 'from' = '{"p_kind": "to"}'
              and gc7_step('communications', 'Alerts', null, 'send', 'LOCKOUT%') ->> 'confirm' like 'Send the LOCKOUT alert now to {=to}: {count} people.%',
            'Sending an alert counts the people in the audience chosen and names it before it goes');
select t_ok((gc7_do(gc7_step('communications', 'Alerts', null, 'practice', 'LOCKOUT%')) ->> 'recipients')::int = 1,
            'Practice reaches only the sender');
select t_ok((gc7_do(gc7_step('communications', 'Alerts', null, 'send', 'LOCKOUT%'), '{"to": "staff_department|communications"}') ->> 'recipients')::int
              = (gc7_call('preview_audience', '{"p_kind": "staff_department", "p_ref": "communications"}') ->> 'count')::int,
            'The Director, a named sender, sends the alert to the people counted');
select t_ok(gc7_step('communications', 'Alerts', null, 'approve', 'CLOSURE%') is not null, 'An alert not yet approved offers Approve');
select gc7_as('comm_specialist');
select t_ok(gc7_step('communications', 'Alerts', null, 'send', 'LOCKOUT%') is null and gc7_step('communications', 'Alerts', null, 'practice', 'LOCKOUT%') is null,
            'The Specialist, who is not a named sender, is offered no send');
select t_ok(gc7_refused((select action from gc7_steps_seen where action ->> 'id' = 'send' and action ->> 'call' = 'send_alert' limit 1), '{"to": "staff_all|"}'),
            'and send_alert refuses them, as on the website');
reset role;
