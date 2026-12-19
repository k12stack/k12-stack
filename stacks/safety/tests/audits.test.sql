-- fixture: none
-- Safety and Security Stack, phase 5 (0265): audits and assessments, findings with their owner, deadline and proof,
-- corrective actions, the board item a state finding asks for, and the yearly certification.
-- Run: core/tests/run.sh stacks/safety/tests/audits.test.sql
-- The stack counts days on the district's own calendar day (_ss_today, Central time); the test's current_date must be that day
-- too, or it is a day off every evening after 6 PM Central, when the UTC date has already turned.
set timezone = 'America/Chicago';
\i stacks/safety/tests/safety_fixture.sql

select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?ss_|safety_' and pg_get_functiondef(oid) ~* '\mcompliant\M|\mcompliance\M'),
            'No function says compliant');
select t_ok((select bool_and(not has_table_privilege('authenticated', c.oid, 'select')) from pg_class c
              where c.relkind = 'r' and c.relname in ('ss_audits', 'ss_findings', 'ss_actions', 'ss_certifications')),
            'A screen never reads an audit, finding, action or certification table');
select t_ok(not has_function_privilege('authenticated', 'governance_on_safety_finding(bigint)', 'execute')
            and not has_function_privilege('authenticated', '_ss_send_finding(uuid)', 'execute'),
            'Only the event bus runs the board handler');

set role authenticated;
\set WHO :SPC
:as
select ss_build_calendar() \gset cal_
select ss_save_door(null, :'RBE', '{"number": "4", "kind": "Exterior", "location": "Cafeteria"}') \gset d_
select (:'d_ss_save_door'::jsonb ->> 'id') as door \gset

-- ------------------------------------------------------------------ the district audit
select ss_save_audit(null, jsonb_build_object('kind', 'District safety and security audit', 'started_on', current_date - 90, 'finished_on', current_date - 30,
  'report_on', current_date - 30, 'kept_at', 'Safety office, audit binder')) \gset da_
select (:'da_ss_save_audit'::jsonb ->> 'id') as da \gset
select t_ok(t_allowed(:'da_ss_save_audit') and not (:'da_ss_save_audit'::jsonb ->> 'counted')::boolean,
            'A safety specialist records the district audit; it does not count until it is reported');
select t_ok(not t_allowed(ss_save_audit(null, jsonb_build_object('kind', 'Audit of something')))
            and not t_allowed(ss_save_audit(null, jsonb_build_object('kind', 'Other review', 'report_on', current_date + 3))),
            'An audit needs a kind, and no day ahead');
select ss_save_audit(:'da', jsonb_build_object('started_on', current_date - 90, 'finished_on', current_date - 30, 'report_on', current_date - 30,
  'board_reported_on', current_date - 20, 'center_reported_on', current_date - 15, 'kept_at', 'Safety office, audit binder')) \gset da2_
select t_ok((:'da2_ss_save_audit'::jsonb ->> 'counted')::boolean, 'Reported to the board and to the Center, it answers the three-year audit');
reset role;
select t_ok(exists (select 1 from ss_calendar_items i where i.requirement = 'audit.cycle' and i.status = 'Done' and i.source_id = :'da'),
            'and the calendar shows it done, with the audit as the evidence');
set role authenticated;

\set WHO :CLK
:as
select t_ok(not t_allowed(ss_save_audit(null, jsonb_build_object('kind', 'Other review'))), 'A safety clerk does not record audits');

-- ------------------------------------------------------------------ a state finding
\set WHO :SPC
:as
select ss_save_audit(null, jsonb_build_object('kind', 'Intruder detection audit', 'campus', :'RBE', 'notice_on', current_date - 12, 'report_on', current_date - 10)) \gset ida_
select (:'ida_ss_save_audit'::jsonb ->> 'id') as ida \gset
select ss_add_finding(:'ida', jsonb_build_object('area', 'Doors', 'summary', 'Cafeteria exterior door found propped open during lunch', 'found_on', current_date - 10,
  'door', :'door', 'problem', 'Propped open')) \gset f1_
select (:'f1_ss_add_finding'::jsonb ->> 'id') as f1, (:'f1_ss_add_finding'::jsonb ->> 'deficiency') as f1def \gset
select t_ok(t_allowed(:'f1_ss_add_finding') and (:'f1_ss_add_finding'::jsonb ->> 'due_on')::date = current_date + 50,
            'A finding from an intruder detection audit is due 60 days after it was found');
select t_ok(:'f1def' <> '' , 'A finding about a door opens a deficiency on that door');
reset role;
select t_ok((select source = 'Audit finding' and status = 'Reported' and door = :'door' from ss_deficiencies where id = :'f1def'),
            'recorded as an audit finding, to be fixed and re-checked like any other');
select t_ok((select owner = :'PRIN' and state_finding and event is not null from ss_findings where id = :'f1'), 'The principal owns it, and it went to the board');
select t_ok((select status = 'Proposed' and action_type = 'information' and title like '%Riverbend%' and title not like '%propped%' and title not like '%Cafeteria%'
               from agenda_items where source_kind = 'safety_finding' and source_ref = :'f1'),
            'Board and Governance proposes an agenda item that names the campus and nothing found there');
select t_ok(exists (select 1 from notifications n where n.person = :'PRIN' and n.topic = 'safety.finding_opened'), 'The principal is told a finding came in');
set role authenticated;
select t_ok(not t_allowed(ss_add_finding(:'ida', jsonb_build_object('area', 'Doors', 'summary', 'short', 'found_on', current_date)))
            and not t_allowed(ss_add_finding(:'ida', jsonb_build_object('area', 'Doors', 'summary', 'A door at another campus', 'found_on', current_date, 'door', :'door', 'campus', :'OAK'))),
            'A finding says what was found, and names a door on its own campus');

\set WHO :PRIN
:as
select t_ok(ss_audits() is null and jsonb_array_length(ss_findings() -> 'findings') = 1 and ss_findings(:'OAK') is null,
            'A principal sees their campus''s finding, not the audit report or another campus');
select t_ok((select jsonb_array_length(f -> 'open_steps') = 6 and (f ->> 'late')::boolean = false and (f ->> 'days_left')::int = 50
               from jsonb_array_elements(ss_findings() -> 'findings') f),
            'It lists its open steps: board agenda, door defects, training, improvement plan, committee review, and the re-check');
select t_ok(not t_allowed(ss_close_finding(:'f1', 'The door is shut and staff were trained')),
            'It does not close while steps are open');
select t_ok((select r ->> 'reason' like '%board agenda%' from (select ss_close_finding(:'f1', 'The door is shut and staff were trained') r) x),
            'and it says what is still to do');
select t_ok(t_allowed(ss_finding_step(:'f1', 'staff_trained', current_date - 2)) and t_allowed(ss_finding_step(:'f1', 'doors_fixed', current_date - 5)),
            'The principal records training and the door fix');
select t_ok(not t_allowed(ss_finding_step(:'f1', 'staff_trained', current_date + 1)) and not t_allowed(ss_finding_step(:'f1', 'staff_trained', current_date - 40))
            and not t_allowed(ss_finding_step(:'f1', 'paid_someone', current_date)),
            'A step''s day is not ahead, not before the finding, and the step is one of the five');
select ss_save_action(null, :'f1', 'Add a door alarm to the cafeteria door', :'PRIN', current_date + 20) \gset act_
select (:'act_ss_save_action'::jsonb ->> 'id') as act \gset
select t_ok(t_allowed(:'act_ss_save_action'), 'and adds a corrective action');
select t_ok(t_allowed(ss_mark_fixed(:'f1def', 'Removed the wedge and reminded cafeteria staff')), 'The principal fixes the door');

\set WHO :AP
:as
select t_ok(t_allowed(ss_recheck_deficiency(:'f1def', true, 'Door shut and latched at lunch')), 'The assistant principal re-checks it');
select t_ok(t_allowed(ss_finish_action(:'act', current_date, 'Door alarm installed and tested')), 'and finishes the corrective action');

\set WHO :SPC
:as
select t_ok(t_allowed(ss_finding_step(:'f1', 'board_item', current_date - 1)) and t_allowed(ss_finding_step(:'f1', 'plan_sent', current_date - 1))
            and t_allowed(ss_finding_step(:'f1', 'committee_reviewed', current_date)),
            'The specialist records the board item, the improvement plan sent, and the committee review');
select t_ok(not t_allowed(ss_close_finding(:'f1', 'ok')), 'Closing needs the proof written down');
select t_ok(t_allowed(ss_close_finding(:'f1', 'Board minutes item 7; plan sent to TEA; training sign-in sheets in the safety office')),
            'With every step done and the proof written down, it closes');
select t_ok(not t_allowed(ss_finding_step(:'f1', 'board_item', null)) and not t_allowed(ss_save_action(null, :'f1', 'Another action')),
            'A closed finding is not changed');
select t_ok((select f ->> 'status' = 'Closed' and jsonb_array_length(f -> 'open_steps') = 0 and f #>> '{actions,0,done_by}' is not null
               from jsonb_array_elements(ss_findings(null, 'All') -> 'findings') f where f ->> 'id' = :'f1'),
            'It shows closed, with the action done and who did it');

-- A district finding: no board item, 90 days by default.
select ss_add_finding(:'da', jsonb_build_object('area', 'Training', 'summary', 'Substitute training sign-ins were incomplete', 'found_on', current_date - 30)) \gset f2_
select (:'f2_ss_add_finding'::jsonb ->> 'id') as f2 \gset
select t_ok((:'f2_ss_add_finding'::jsonb ->> 'due_on')::date = current_date + 60, 'A finding from the district''s own audit is due in 90 days unless given a day');
reset role;
select t_ok((select not state_finding and event is null and campus is null from ss_findings where id = :'f2')
            and not exists (select 1 from agenda_items where source_ref = :'f2'),
            'It asks for no board item');
set role authenticated;
select t_ok((ss_audits() ->> 'stamp') is not null and (select jsonb_array_length(a -> 'findings') = 1 from jsonb_array_elements(ss_audits() -> 'audits') a where a ->> 'id' = :'da'),
            'The department sees each audit with its findings, under the confidential stamp');

\set WHO :PRIN
:as
select t_ok(not t_allowed(ss_finding_step(:'f2', 'board_item', current_date)), 'A principal cannot work a district finding');

-- ------------------------------------------------------------------ the yearly certification
\set WHO :SPC
:as
select ss_certify(current_date - 1, 'Superintendent', true, 'Safety office, certification folder') \gset c_
select t_ok(t_allowed(:'c_ss_certify') and (:'c_ss_certify'::jsonb ->> 'counted')::boolean, 'The yearly certification is recorded and counts');
select t_ok(not t_allowed(ss_certify(current_date, 'Superintendent', true, 'Folder')), 'once a year');
select t_ok(not t_allowed(ss_certify(current_date + 1, 'Superintendent', true, 'Folder')) and not t_allowed(ss_certify(current_date, 'x', true, 'Folder'))
            and not t_allowed(ss_certify(current_date, 'Superintendent', true, '')),
            'It needs a day that has come, who signed it, and where it is kept');
select t_ok((ss_audits() ->> 'certified_this_year')::boolean, 'and the audits page shows the year certified');

-- ------------------------------------------------------------------ Today, the superintendent, the trustee, a teacher
select t_ok((select (ss_today() #>> '{district_more,findings,open}')::int = 1 and (ss_today() #>> '{district_more,certified_this_year}')::boolean), 'Today shows the district''s open finding and the certification');

\set WHO :TCH
:as
select t_ok(ss_audits() is null and ss_findings() is null, 'A teacher sees no audit or finding');

\set WHO :SUPT
:as
select t_ok(ss_audits() is not null and jsonb_array_length(ss_findings(null, 'All') -> 'findings') = 2, 'The superintendent reads every audit and finding');
reset role;
select t_ok((select count(*) >= 2 from ss_access_log where person = :'SUPT' and what in ('Audits and findings', 'Findings')), 'and each read is logged');
set role authenticated;

\set WHO '00000000-0000-0000-0000-000000000009'
:as
select t_ok(ss_audits() is null and ss_findings() is null, 'A trustee sees nothing');
