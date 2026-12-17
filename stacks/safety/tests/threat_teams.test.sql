-- fixture: none
-- Safety and Security Stack, phase 7 (0267): campus threat assessment teams and the process log. The log opens
-- only by a grant made by name; everyone else learns nothing, not even that an entry exists.
-- Run: core/tests/run.sh stacks/safety/tests/threat_teams.test.sql
\i stacks/safety/tests/safety_fixture.sql

select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?ss_|safety_' and pg_get_functiondef(oid) ~* '\mcompliant\M|\mcompliance\M'),
            'No function says compliant');
select t_ok((select bool_and(not has_table_privilege('authenticated', c.oid, 'select')) from pg_class c
              where c.relkind = 'r' and c.relname in ('ss_teams', 'ss_team_members', 'ss_bta_log')),
            'A screen never reads a team or log table');
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'ss_bta_log'
                         and column_name ~ 'student|name|narrative|detail|note|summary|threat_text|description'),
            'The process log has no column for a student, a name or a narrative');
select t_ok(not exists (select 1 from pg_proc where prokind = 'f' and pg_get_functiondef(oid) ~ 'ss_bta_log' and pg_get_functiondef(oid) ~* '\mnotify\(|_publish\('),
            'Nothing that touches the process log sends a notice or an event');

\set WHO :DIRS
:as
select t_ok(t_allowed(ss_grant(:'AP', 'Threat process log', :'RBE', 'Campus threat team chair at Riverbend', current_date + 200)),
            'The director gives the assistant principal a grant to the Riverbend log');

-- ------------------------------------------------------------------ the team
set role authenticated;
\set WHO :CLK
:as
select t_ok(not t_allowed(ss_save_team_member(null, :'RBE', jsonb_build_object('person', :'CNS', 'role', 'Counselor'))), 'A clerk does not keep the team');
\set WHO :PRIN
:as
select t_ok(t_allowed(ss_save_team_member(null, :'RBE', jsonb_build_object('person', :'AP', 'role', 'Chair', 'trained_on', current_date - 40, 'trained_by', 'Texas School Safety Center'))),
            'The principal adds the assistant principal as chair, trained');
select ss_save_team_member(null, :'RBE', jsonb_build_object('person', :'CNS', 'role', 'Counselor')) \gset cn_
select t_ok(t_allowed(:'cn_ss_save_team_member'), 'and the counselor, not yet trained');
select (:'cn_ss_save_team_member'::jsonb ->> 'id') as cnsm \gset
select t_ok(not t_allowed(ss_save_team_member(null, :'RBE', jsonb_build_object('person', :'CNS', 'role', 'Teacher'))), 'A person serves once');
select t_ok(not t_allowed(ss_save_team_member(null, :'RBE', jsonb_build_object('person', :'TCH', 'role', 'Teacher', 'trained_on', current_date - 1, 'trained_by', 'An online course')))
            and not t_allowed(ss_save_team_member(null, :'RBE', jsonb_build_object('person', :'TCH', 'role', 'Teacher', 'trained_on', current_date - 1)))
            and not t_allowed(ss_save_team_member(null, :'RBE', jsonb_build_object('person', :'TCH', 'role', 'Lunch monitor'))),
            'Training comes from the safety center or an education service center, with its day, and the part is one of the list');
select t_ok(not t_allowed(ss_save_team_member(null, :'OAK', jsonb_build_object('person', :'TCH', 'role', 'Teacher'))), 'Not another principal''s campus');
select t_ok((select (t ->> 'untrained')::int = 1 and (t ->> 'has_chair')::boolean and jsonb_array_length(t -> 'members') = 2
               and t #>> '{members,0,holds_grant}' is null
               from jsonb_array_elements(ss_teams(:'RBE') -> 'teams') t),
            'The principal sees the team, the untrained count, and nothing about grants');
select t_ok(not (ss_teams(:'RBE') #>> '{teams,0,can_open_log}')::boolean, 'and is told they cannot open the log');
select t_ok((ss_today(:'RBE') #>> '{campuses,0,team,untrained}')::int = 1, 'Today shows the untrained member');
select t_ok(t_allowed(ss_save_team_member(:'cnsm', null, jsonb_build_object('role', 'Counselor', 'trained_on', current_date - 2, 'trained_by', 'Education service center'))),
            'Training is recorded once finished');

-- ------------------------------------------------------------------ the log is closed
select t_ok(ss_threat_log(:'RBE') is null, 'The principal, without a grant, gets nothing from the log');
select t_ok(not (ss_today(:'RBE') -> 'campuses' -> 0 ? 'threat'), 'and Today has no threat key for them');
select ss_open_threat_entry(:'RBE', current_date - 3, 'BTA-2026-0141') \gset no_
\set WHO :DIRS
:as
select ss_open_threat_entry(:'RBE', current_date - 3) \gset no2_
select t_ok(not t_allowed(:'no_ss_open_threat_entry') and not t_allowed(:'no2_ss_open_threat_entry')
            and :'no_ss_open_threat_entry'::jsonb ->> 'reason' = :'no2_ss_open_threat_entry'::jsonb ->> 'reason',
            'Neither the principal nor the director can open an entry without the grant, and both get the same words');
select t_ok(ss_threat_log(:'RBE') is null, 'The director gets nothing from the log either');

-- ------------------------------------------------------------------ the grant holder
\set WHO :AP
:as
select t_ok(not t_allowed(ss_open_threat_entry(:'RBE', current_date - 3, 'Ava threatened a classmate')),
            'The Sentinel reference is a reference, not a sentence');
select ss_open_threat_entry(:'RBE', current_date - 10, 'BTA-2026-0141') \gset e_
select t_ok(t_allowed(:'e_ss_open_threat_entry'), 'The grant holder opens an entry');
select (:'e_ss_open_threat_entry'::jsonb ->> 'id') as e \gset
select t_ok(not t_allowed(ss_open_threat_entry(:'OAK', current_date, null)), 'but not at another campus');
select t_ok((ss_threat_log(:'RBE') #>> '{entries,0,late}')::int >= 1, 'Steps open past the district''s days show late');
select t_ok(t_allowed(ss_threat_step(:'e', 'parent_notified_on', (current_date - 9)::text))
            and t_allowed(ss_threat_step(:'e', 'parent_invited_on', (current_date - 9)::text))
            and t_allowed(ss_threat_step(:'e', 'assessed_on', (current_date - 8)::text))
            and t_allowed(ss_threat_step(:'e', 'special_education', 'yes'))
            and t_allowed(ss_threat_step(:'e', 'sped_member_on', (current_date - 7)::text)),
            'The holder records the steps');
select t_ok((select x ->> 'state' = 'Late' from jsonb_array_elements(ss_threat_log(:'RBE') #> '{entries,0,steps}') x where x ->> 'step' = 'sped_member_on'),
            'A special education member who joined after the assessment shows late');
select t_ok(not t_allowed(ss_threat_step(:'e', 'assessed_on', (current_date + 1)::text)) and not t_allowed(ss_threat_step(:'e', 'narrative', 'x'))
            and not t_allowed(ss_threat_step(:'e', 'outcome', 'Probably fine')),
            'No step ahead, no step outside the list, and the outcome is one of two');
select t_ok(t_allowed(ss_threat_step(:'e', 'outcome', 'Serious risk')), 'The outcome is recorded');
select t_ok(not t_allowed(ss_close_threat_entry(:'e', current_date)), 'It cannot close with required steps missing');
select t_ok((select x ->> 'state' = 'Late' from jsonb_array_elements(ss_threat_log(:'RBE') #> '{entries,0,steps}') x where x ->> 'step' = 'superintendent_told_on'),
            'A serious risk without the superintendent told shows late');
select t_ok(t_allowed(ss_threat_step(:'e', 'superintendent_told_on', current_date::text))
            and t_allowed(ss_threat_step(:'e', 'threat_to_campus', 'no'))
            and t_allowed(ss_threat_step(:'e', 'findings_shared_on', current_date::text))
            and t_allowed(ss_threat_step(:'e', 'sentinel_on', current_date::text)),
            'The rest of the steps are recorded');
select t_ok((ss_today(:'RBE') #>> '{campuses,0,threat,open}')::int = 1, 'The holder''s Today shows the open entry');
select t_ok(t_allowed(ss_close_threat_entry(:'e', current_date)), 'and it closes once every required step has a day');
select t_ok(not t_allowed(ss_threat_step(:'e', 'sentinel_on', current_date::text)), 'A closed entry does not change');
reset role;
select t_ok((select count(*) >= 3 from ss_access_log where person = :'AP' and what = 'Threat process log' and reason = 'Named grant'),
            'Each of the holder''s reads is logged');
select t_ok((select count(*) from audit_log where action = 'safety.threat.record' and outcome = 'Denied') >= 2, 'Refused tries are in the audit log');
set role authenticated;

-- ------------------------------------------------------------------ the superintendent and others
\set WHO :SUPT
:as
select t_ok(ss_threat_log(:'RBE') ->> 'needs_notice' = 'student', 'The superintendent acknowledges the student-record notice first');
select acknowledge_record_notice('student') \gset ack_
select t_ok(jsonb_array_length(ss_threat_log(:'RBE', 'All') -> 'entries') = 1, 'then reads the log');
select t_ok(not t_allowed(ss_threat_step(:'e', 'sentinel_ref', 'X-1')), 'but does not write to it');
reset role;
select t_ok(exists (select 1 from ss_access_log where person = :'SUPT' and what = 'Threat process log' and reason = 'Superintendent'),
            'and the read is logged');
set role authenticated;
\set WHO :CNS
:as
select t_ok(ss_threat_log(:'RBE') is null and ss_teams(:'RBE') is null, 'A team member without a grant sees neither the log nor, without a role, the team');
\set WHO '00000000-0000-0000-0000-000000000009'
:as
select t_ok(ss_threat_log(:'RBE') is null and ss_teams() is null, 'A trustee sees nothing');

-- ------------------------------------------------------------------ the district view
\set WHO :SPC
:as
select t_ok((ss_today() #>> '{district_more,teams,without_team}')::int = 1, 'Today counts the campus without a team');
select t_ok(jsonb_array_length(ss_teams() -> 'teams') = 2 and ss_teams() #>> '{teams,0,members,0,holds_grant}' is null,
            'The department sees every team, and only the director learns who holds a grant');
\set WHO :DIRS
:as
select t_ok((select bool_or((m ->> 'holds_grant')::boolean) from jsonb_array_elements(ss_teams(:'RBE') #> '{teams,0,members}') m), 'The director sees who holds a grant');
select t_ok(t_allowed(ss_end_team_member(:'cnsm', current_date)), 'A member leaves the team');
reset role;
