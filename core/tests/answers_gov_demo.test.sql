-- Siri answers for Planning and Funding, Board and Governance, Public Information and Communications, on the demo
-- district: the people each stack's screens are for are offered the answer and hear a sensible sentence; everyone else
-- is not offered it and gets no answer. Each answer also runs in a read-only transaction, as the API runs it.
-- Run: core/tests/run.sh <this file> (after gov.sql is loaded)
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
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('gv' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('gv' || key)::uuid, key from demo_personas where person is not null;
create function gv_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('gv' || p_persona)::uuid::text, false) $$;
-- Offered: the key is in my_answers(), as the app reads it.
create function gv_offered(p_key text) returns boolean language sql as $$
  select coalesce((my_answers() ->> 'allowed')::boolean, false)
     and exists (select 1 from jsonb_array_elements(my_answers() -> 'items') i where i ->> 'key' = p_key) $$;
create function gv_say(p_key text) returns text language sql as $$
  select answer_step(p_key, 'answer', '{"facts":{}}') -> 'answer' ->> 'say' $$;
create function gv_answer(p_key text) returns jsonb language sql as $$
  select answer_step(p_key, 'answer', '{"facts":{}}') $$;
create function gv_refused(p_key text) returns boolean language sql as $$
  select not coalesce((gv_answer(p_key) ->> 'allowed')::boolean, false) and gv_answer(p_key) -> 'answer' is null $$;
grant execute on function gv_offered(text), gv_say(text), gv_answer(text), gv_refused(text) to authenticated;
set role authenticated;

-- ===== Planning and Funding: where our objectives stand =====
select gv_as('planning_director');
select t_ok(gv_offered('planning.objectives'), 'The Director of Planning is offered "Where our objectives stand"');
select t_ok(gv_say('planning.objectives') ~ '^(None of the|[0-9]+ of [0-9]+ objectives? (is|are) behind)', 'and hears how many objectives are behind: ' || coalesce(gv_say('planning.objectives'), 'nothing'));
select t_ok(gv_answer('planning.objectives') -> 'answer' ->> 'link' = '#/planning_funding/progress', 'and gets the Progress screen');
select t_ok(jsonb_array_length(gv_answer('planning.objectives') -> 'answer' -> 'rows') between 1 and 8, 'with at most 8 rows');
select t_ok((gv_answer('planning.objectives') -> 'answer' -> 'rows' -> 0 ->> 'value') in ('Behind', 'Not measured', 'Not measurable yet', 'On track', 'Met'),
            'and the first row is an objective''s standing');
select gv_as('planning_principal');
select t_ok(gv_offered('planning.objectives'), 'A principal is offered it for the plans they can read');
select t_ok((gv_answer('planning.objectives') -> 'answer' ->> 'count')::int
            = (select jsonb_array_length(pf_progress_overview() -> 'objectives')), 'and it counts exactly the objectives on their Progress screen');
select gv_as('hr_employee');
select t_ok((gv_answer('planning.objectives') -> 'answer' ->> 'count')::int
            = (select jsonb_array_length(pf_progress_overview() -> 'objectives')), 'A teacher hears only the objectives on their own Progress screen');

-- ===== Planning and Funding: what reviews are due =====
select gv_as('planning_director');
select t_ok(gv_offered('planning.reviews_due'), 'The Director of Planning is offered "What reviews are due"');
select t_ok(gv_say('planning.reviews_due') ~ '(owe|review)', 'and hears what is owed: ' || coalesce(gv_say('planning.reviews_due'), 'nothing'));
select t_ok(gv_answer('planning.reviews_due') -> 'answer' ->> 'link' = '#/planning_funding/reviews', 'and gets the Reviews screen');
select gv_as('planning_specialist');
select t_ok(gv_offered('planning.reviews_due') and gv_say('planning.reviews_due') is not null, 'The Planning Specialist hears it too: ' || coalesce(gv_say('planning.reviews_due'), 'nothing'));

-- ===== Board and Governance: the next board agenda =====
select gv_as('board_secretary');
select t_ok(gv_offered('governance.next_meeting'), 'The Board Secretary is offered "What''s on the next board agenda"');
select t_ok(gv_say('governance.next_meeting') like 'The next board meeting is the regular meeting on %', 'and hears when it is: ' || coalesce(gv_say('governance.next_meeting'), 'nothing'));
select t_ok(gv_say('governance.next_meeting') like '%11 items%', 'and how many items are on it');
select t_ok(gv_say('governance.next_meeting') !~ '\$', 'and no amount');
select t_ok(gv_answer('governance.next_meeting') -> 'answer' ->> 'link' like '#/governance/agendas?m=%', 'and gets that meeting''s agenda');
select t_ok(jsonb_array_length(gv_answer('governance.next_meeting') -> 'answer' -> 'rows') = 8, 'with the meeting and its first 7 items');
-- A closed-session item is never named. The secretary puts one on the next meeting, with the stack's own functions.
reset role;
select gv_as('board_secretary');
select set_config('gv.meeting', (select id::text from board_meetings where status in ('Planned', 'Posted') and meeting_date >= current_date order by meeting_date limit 1), false);
insert into agenda_sections (meeting, kind, title, position, closed_under)
  values (current_setting('gv.meeting')::uuid, 'closed', 'Closed session', 7, '551.074');
insert into agenda_items (title, action_type, department, summary, meeting, section, position, status, sample)
  select 'Personnel matter: GV-SECRET-ITEM (demo)', 'closed', 'Human Resources', 'Sample.', current_setting('gv.meeting')::uuid, s.id, 1, 'In preparation', true
    from agenda_sections s where s.meeting = current_setting('gv.meeting')::uuid and s.kind = 'closed';
set role authenticated;
select t_ok(gv_answer('governance.next_meeting')::text not like '%GV-SECRET-ITEM%', 'A closed-session item is never named');
select t_ok(gv_say('governance.next_meeting') like '%closed session%', 'only that the agenda includes a closed session');
select t_ok(gv_say('governance.next_meeting') like '%11 items%', 'and it is not counted with the open items');
select gv_as('hr_employee');
select t_ok(not gv_offered('governance.next_meeting'), 'A teacher is not offered the board agenda');
select t_ok(gv_refused('governance.next_meeting'), 'and gets no answer');
select gv_as('planning_principal');
select t_ok(not gv_offered('governance.next_meeting') and gv_refused('governance.next_meeting'), 'Nor is a principal, who cannot open Governance');

-- ===== Board and Governance: my directives =====
select gv_as('board_secretary');
select t_ok(gv_offered('governance.my_directives'), 'The Board Secretary is offered "Which board directives are mine"');
select t_ok(gv_say('governance.my_directives') like 'You have % open board directive%', 'and hears their directives: ' || coalesce(gv_say('governance.my_directives'), 'nothing'));
select t_ok(gv_say('governance.my_directives') like '%overdue%', 'with the overdue one first');
select t_ok(gv_answer('governance.my_directives') -> 'answer' -> 'rows' -> 0 ->> 'tone' = 'bad', 'and the overdue one is the first row');
select t_ok(gv_answer('governance.my_directives')::text not like '%five-year cost comparison%', 'and not a directive that is someone else''s');
select gv_as('board_specialist');
select t_ok(gv_say('governance.my_directives') like '%You have 1 open board directive%', 'The specialist hears their one directive: ' || coalesce(gv_say('governance.my_directives'), 'nothing'));
select gv_as('hr_employee');
select t_ok(not gv_offered('governance.my_directives') and gv_refused('governance.my_directives'), 'A teacher is not offered directives and gets no answer');

-- ===== Public Information: records requests due =====
select gv_as('pio');
select t_ok(gv_offered('public_information.requests_due'), 'The Public Information Officer is offered "Which records requests are due soon"');
select t_ok(gv_say('public_information.requests_due') like 'There are % open records requests.%', 'and hears the open requests: ' || coalesce(gv_say('public_information.requests_due'), 'nothing'));
select t_ok(gv_answer('public_information.requests_due') -> 'answer' ->> 'link' = '#/public_information/requests', 'and gets the Requests screen');
reset role;
select set_config('gv.names', (select coalesce(string_agg(requestor_name, '|'), '') from pir_requests where requestor_name is not null), false);
set role authenticated;
select t_ok(current_setting('gv.names') <> '' and not exists (select 1 from unnest(string_to_array(current_setting('gv.names'), '|')) n
                         where position(n in gv_answer('public_information.requests_due')::text) > 0), 'and no requestor is named');
select gv_as('pir_department');
select t_ok(gv_offered('public_information.requests_due'), 'A department head with a records search waiting is offered it');
select t_ok(gv_say('public_information.requests_due') like 'The Public Information Office is waiting on your department for 1 records search%',
            'and hears what waits on their department: ' || coalesce(gv_say('public_information.requests_due'), 'nothing'));
select t_ok(gv_answer('public_information.requests_due') -> 'answer' ->> 'link' = '#/public_information/department-work', 'and gets Department work');
select t_ok(gv_say('public_information.requests_due') not like '%open records request%', 'and nothing of the requests they cannot open');
select t_ok(gv_answer('public_information.requests_due')::text not like '%salary schedule%', 'nor what was asked');
select gv_as('hr_employee');
select t_ok(not gv_offered('public_information.requests_due') and gv_refused('public_information.requests_due'), 'A teacher is not offered records requests and gets no answer');

-- ===== Communications: today =====
select gv_as('comm_director');
select t_ok(gv_offered('communications.today'), 'The Director of Communications is offered "What went out today"');
select t_ok(gv_say('communications.today') like 'No emergency alert has gone out today. No other message went out today.%',
            'and hears that nothing went out today: ' || coalesce(gv_say('communications.today'), 'nothing'));
select t_ok(gv_say('communications.today') like '%1 message waits for approval.%', 'and that one waits for approval');
-- The director sends the approved lockout alert, with the stack's own function: now one is active.
select t_ok((send_alert('LOCKOUT', 'staff_department', 'communications') ->> 'allowed')::boolean, 'The director sends the approved lockout alert');
select t_ok(gv_say('communications.today') like '1 emergency alert went out today: Lockout in effect at %', 'and it is the active alert: ' || coalesce(gv_say('communications.today'), 'nothing'));
select t_ok(gv_answer('communications.today') -> 'answer' -> 'rows' -> 0 ->> 'label' = 'Lockout in effect', 'and the first row');
select gv_as('comm_specialist');
select t_ok(gv_offered('communications.today'), 'The Communications Specialist is offered it too');
select gv_as('hr_employee');
select t_ok(not gv_offered('communications.today') and gv_refused('communications.today'), 'A teacher is not offered Communications and gets no answer');

-- ===== Nobody signed in =====
select set_config('request.jwt.claim.sub', gen_random_uuid()::text, false);
select t_ok(not coalesce((my_answers() ->> 'allowed')::boolean, false), 'Someone not signed in as staff is offered nothing');
select t_ok(gv_refused('planning.objectives') and gv_refused('planning.reviews_due') and gv_refused('communications.today'), 'and gets no answer');

-- ===== Describe says can=false, and the answer is null, for the person who may not ask =====
reset role;
select gv_as('hr_employee');
select t_ok(not (governance_next_meeting_answer('{"op":"describe"}') ->> 'can')::boolean and governance_next_meeting_answer('{"op":"answer"}') is null
            and not (governance_my_directives_answer('{"op":"describe"}') ->> 'can')::boolean and governance_my_directives_answer('{"op":"answer"}') is null
            and not (pir_requests_due_answer('{"op":"describe"}') ->> 'can')::boolean and pir_requests_due_answer('{"op":"answer"}') is null
            and not (communications_today_answer('{"op":"describe"}') ->> 'can')::boolean and communications_today_answer('{"op":"answer"}') is null,
            'describe says can=false to a teacher, and answer is null');
select gv_as('planning_director');
select t_ok((planning_objectives_answer('{"op":"describe"}') ->> 'can')::boolean and (planning_reviews_due_answer('{"op":"describe"}') ->> 'can')::boolean
            and planning_objectives_answer('{"op":"describe"}') ->> 'app' = 'planning_funding', 'describe says can=true to the Director of Planning');
select t_ok(jsonb_array_length(planning_objectives_answer('{"op":"describe"}') -> 'say') between 8 and 12
            and jsonb_array_length(planning_reviews_due_answer('{"op":"describe"}') -> 'say') between 8 and 12
            and jsonb_array_length(governance_next_meeting_answer('{"op":"describe"}') -> 'say') between 8 and 12
            and jsonb_array_length(governance_my_directives_answer('{"op":"describe"}') -> 'say') between 8 and 12
            and jsonb_array_length(pir_requests_due_answer('{"op":"describe"}') -> 'say') between 8 and 12
            and jsonb_array_length(communications_today_answer('{"op":"describe"}') -> 'say') between 8 and 12, 'each answer has 8 to 12 phrases');

-- ===== Read only, as the API runs them =====
set role authenticated;
begin read only;
select gv_as('planning_director');
select t_ok(gv_say('planning.objectives') is not null and gv_say('planning.reviews_due') is not null, 'Planning answers run read-only');
select gv_as('board_secretary');
select t_ok(gv_say('governance.next_meeting') is not null and gv_say('governance.my_directives') is not null, 'Governance answers run read-only');
select gv_as('pio');
select t_ok(gv_say('public_information.requests_due') is not null, 'The records request answer runs read-only');
select gv_as('pir_department');
select t_ok(gv_say('public_information.requests_due') is not null, 'and for a department head');
select gv_as('comm_director');
select t_ok(gv_say('communications.today') is not null, 'The Communications answer runs read-only');
commit;
