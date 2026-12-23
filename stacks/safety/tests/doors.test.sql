-- fixture: none
-- Safety and Security Stack, phase 2 (0262): the door register, the weekly inspection counted from the walks
-- themselves, the twice-yearly maintenance check, and a failed door from report to repair to a re-check by a
-- second person. Work Order opens the repair from the event; its closing does not close the report.
-- Run: core/tests/run.sh stacks/safety/tests/doors.test.sql
\i stacks/safety/tests/safety_fixture.sql
\set TECH '00000000-0000-0000-0000-0000000005e1'
insert into auth.users (id) values (:'TECH');
insert into people (id, auth_user_id, full_name, title, level) values (:'TECH', :'TECH', 'Lee Tran', 'Maintenance Technician', 1);

select t_ok((select bool_and(not has_table_privilege('authenticated', c.oid, 'select')) and count(*) >= 11 from pg_class c
              where c.relkind = 'r' and c.relnamespace = 'public'::regnamespace and c.relname like 'ss\_%' and c.relname not in ('ss_sources', 'ss_requirements', 'ss_retention')),
            'A screen never reads a door, inspection or deficiency table');
select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?ss_|safety_' and pg_get_functiondef(oid) ~* '\mcompliant\M|\mcompliance\M'),
            'No function says compliant');
select t_ok((select count(*) from subscriptions where (stack, pattern) in (('facilities', 'safety.deficiency.reported'), ('safety', 'facilities.work_order.opened'), ('safety', 'facilities.work_order.completed'))) = 3,
            'Work Order listens for a reported deficiency, and Safety listens for the repair opening and finishing');
select t_ok(exists (select 1 from import_kinds where kind = 'safety_doors') and position('when ''safety_doors''' in pg_get_functiondef('_import_row'::regproc)) > 0,
            'A door register can be loaded from a file');

set role authenticated;
-- ------------------------------------------------------------------ the register
\set WHO :SPC
:as
select ss_build_calendar() \gset cal_
select ss_save_door(null, :'RBE', '{"number": "1", "kind": "Exterior", "location": "Main entrance", "numbered_outside": "true", "numbered_inside": "true", "primary_entrance": "true"}') \gset d1_
select ss_save_door(null, :'RBE', '{"number": "2", "kind": "Exterior", "location": "Gym, east side", "numbered_outside": "true", "numbered_inside": "false"}') \gset d2_
select ss_save_door(null, :'RBE', '{"number": "3", "kind": "Portable", "location": "Portable P1"}') \gset d3_
select ss_save_door(null, :'RBE', '{"number": "101", "kind": "Interior classroom", "location": "Room 101"}') \gset d4_
select ss_save_door(null, :'OAK', '{"number": "1", "kind": "Exterior", "location": "Front"}') \gset o1_
select t_ok(t_allowed(:'d1_ss_save_door') and t_allowed(:'d3_ss_save_door') and t_allowed(:'o1_ss_save_door'), 'A safety specialist adds doors to any campus''s register');
select (:'d1_ss_save_door'::jsonb ->> 'id') as d1, (:'d2_ss_save_door'::jsonb ->> 'id') as d2, (:'d3_ss_save_door'::jsonb ->> 'id') as d3, (:'d4_ss_save_door'::jsonb ->> 'id') as d4, (:'o1_ss_save_door'::jsonb ->> 'id') as o1 \gset
select t_ok(not t_allowed(ss_save_door(null, :'RBE', '{"number": "2"}')), 'Two doors at one campus cannot share a number');
select t_ok(not t_allowed(ss_save_door(null, :'RBE', '{"number": "9", "kind": "Window"}')) and not t_allowed(ss_save_door(null, :'RBE', '{"number": ""}')),
            'A door needs a number and a kind from the list');
\set WHO :PRIN
:as
select t_ok(jsonb_array_length(ss_doors(:'RBE') -> 'doors') = 4 and (ss_doors(:'RBE') #>> '{stamp,label}') = 'Security confidential'
            and (ss_doors(:'RBE') #>> '{stamp,counsel}') like '%C3%' and (ss_doors(:'RBE') #>> '{can,manage}')::boolean,
            'The principal sees their campus''s register, stamped security confidential with counsel''s question still open');
select t_ok(ss_doors(:'OAK') is null and ss_door_weeks(:'OAK') is null and ss_door_walk(:'OAK') is null and ss_deficiencies(:'OAK') is null,
            'and nothing of another campus''s doors, weeks, walk or reports');
select t_ok(not t_allowed(ss_save_door(null, :'OAK', '{"number": "7"}')) and not t_allowed(ss_save_door(:'o1', null, '{"number": "1", "kind": "Other"}')),
            'and cannot add or change a door there');
select t_ok(t_allowed(ss_save_door(:'d2', null, '{"number": "2", "kind": "Exterior", "location": "Gym, east side", "numbered_outside": "true", "numbered_inside": "false", "note": "Card reader"}'))
            and (select note from ss_doors((:'RBE')::uuid) x, jsonb_to_recordset(x -> 'doors') as d(id uuid, note text) where d.id = :'d2') = 'Card reader',
            'The principal keeps their own register');
select t_ok((ss_today() #>> '{campuses,0,doors,doors}')::int = 3 and (ss_today() #>> '{campuses,0,doors,not_numbered}')::int = 2
            and (ss_today() #>> '{campuses,0,doors,week,state}') = 'Due this week',
            'Today shows three exterior doors to walk, two not yet numbered on both sides, and this week''s inspection due');
\set WHO :TCH
:as
select t_ok(ss_doors(:'RBE') is null and ss_door_walk() is null and ss_door_walk(:'RBE') is null and ss_door_weeks(:'RBE') is null and ss_deficiencies() is null,
            'A teacher never sees the register, the walk or the reports');
select t_ok(not t_allowed(ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date, true, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true)))),
            'and cannot record an inspection');

-- ------------------------------------------------------------------ naming who walks
\set WHO :PRIN
:as
select t_ok(t_allowed(ss_set_inspectors(:'RBE', array[:'SEC']::uuid[])) and not t_allowed(ss_set_inspectors(:'OAK', array[:'SEC']::uuid[])),
            'A principal names who walks their own campus''s weekly inspection, and no other campus''s');
\set WHO :SEC
:as
select t_ok(jsonb_array_length(ss_door_walk()) = 1 and jsonb_array_length(ss_door_walk(:'RBE') -> 'doors') = 3 and ss_door_walk(:'OAK') is null,
            'The person named gets the walk for that campus: its exterior doors in use, and nothing else');
select t_ok(ss_doors(:'RBE') is null and ss_today() is null and ss_deficiencies() is null, 'Being named does not open the register, Today or the reports');

-- ------------------------------------------------------------------ the weekly inspection
select t_ok(not t_allowed(ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date, true, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true), jsonb_build_object('door', :'d2', 'ok', true)))),
            'A weekly inspection answers for every exterior door in use: one missing is refused');
select t_ok(not t_allowed(ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date, true, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true), jsonb_build_object('door', :'d2', 'ok', true),
              jsonb_build_object('door', :'d3', 'ok', true), jsonb_build_object('door', :'d4', 'ok', true)))),
            'and not for an interior door');
select t_ok(not t_allowed(ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date, true, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true), jsonb_build_object('door', :'d2', 'ok', false),
              jsonb_build_object('door', :'d3', 'ok', true)))),
            'A door that failed needs what was wrong');
select t_ok(not t_allowed(ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date - 30, true, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true), jsonb_build_object('door', :'d2', 'ok', true),
              jsonb_build_object('door', :'d3', 'ok', true))))
            and not t_allowed(ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date + 1, true, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true), jsonb_build_object('door', :'d2', 'ok', true),
              jsonb_build_object('door', :'d3', 'ok', true)))),
            'A week cannot be filled in a month later, or ahead of time');
select t_ok(not t_allowed(ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date, null, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true), jsonb_build_object('door', :'d2', 'ok', true),
              jsonb_build_object('door', :'d3', 'ok', true)))),
            'The walk says whether it was during school hours');
-- off hours: recorded, and the week still waits
select ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date, false, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true), jsonb_build_object('door', :'d2', 'ok', true),
              jsonb_build_object('door', :'d3', 'ok', true))) \gset off_
select t_ok(t_allowed(:'off_ss_record_inspection') and not (:'off_ss_record_inspection'::jsonb ->> 'counts_for_week')::boolean,
            'A walk outside school hours is recorded and does not count for the week');
\set WHO :PRIN
:as
select t_ok((ss_door_weeks(:'RBE') #>> '{weeks,0,state}') = 'Due this week', 'so the week still reads as due');
-- the real walk, by the person named: door 2 does not latch, door 3 is propped open
\set WHO :SEC
:as
select ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date, true, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true),
              jsonb_build_object('door', :'d2', 'ok', false, 'problem', 'Does not latch', 'note', 'Latch does not catch unless pulled hard'),
              jsonb_build_object('door', :'d3', 'ok', false, 'problem', 'Propped open', 'note', 'Wedge under the door'))) \gset wk_
select t_ok(t_allowed(:'wk_ss_record_inspection') and (:'wk_ss_record_inspection'::jsonb ->> 'failed')::int = 2 and (:'wk_ss_record_inspection'::jsonb ->> 'counts_for_week')::boolean
            and jsonb_array_length(:'wk_ss_record_inspection'::jsonb -> 'deficiencies') = 2,
            'The person named records the walk: three doors, two failed, two reports opened');
reset role;
select id as def2 from ss_deficiencies where door = :'d2' \gset
select id as def3 from ss_deficiencies where door = :'d3' \gset
select t_ok((select status = 'Repair opened' and work_order like 'WO-%' and priority = 'High' and needs_repair and event is not null from ss_deficiencies where id = :'def2'),
            'The door that does not latch became a repair in Work Order, opened from the event');
select t_ok((select w.kind = 'Inspection follow-up' and w.priority = 'High' and w.requested_by = 'Safety and Security' and w.location = :'RBE' and w.title ilike '%door 2%does not latch%'
                    and w.client_ref = 'ss-deficiency:' || :'def2' || ':1'
               from work_orders w where w.id = (select work_order from ss_deficiencies where id = :'def2')),
            'The work order says which door and what is wrong, for the person fixing it');
select t_ok((select e.payload ?& array['deficiency', 'campus', 'attempt'] and (select count(*) from jsonb_object_keys(e.payload)) = 3
               from events e where e.id = (select event from ss_deficiencies where id = :'def2')),
            'The event carries ids and nothing about the door');
select t_ok((select status = 'Reported' and work_order is null and not needs_repair from ss_deficiencies where id = :'def3')
            and not exists (select 1 from work_orders w where w.client_ref like 'ss-deficiency:' || :'def3' || '%'),
            'A propped door is a practice to correct: reported, with no work order');
select t_ok((select count(*) from notifications n where n.person = :'PRIN' and n.topic = 'safety.door_failed') = 1
            and not exists (select 1 from notifications n where n.topic = 'safety.door_failed' and (n.body ~* 'latch|door 2|wedge' or n.title ~* 'latch|door 2')),
            'The principal is told that problems were found, and the notice does not say which door or what');
set role authenticated;
\set WHO :PRIN
:as
select t_ok((ss_door_weeks(:'RBE') #>> '{weeks,0,state}') = 'Inspected' and (ss_door_weeks(:'RBE') #>> '{weeks,0,failed}')::int = 2 and (ss_door_weeks(:'RBE') #>> '{weeks,0,by}') is not null,
            'The week now reads as inspected, by whom, with two failures');
select t_ok(jsonb_array_length(ss_door_weeks(:'RBE') -> 'weeks') = 1, 'A campus that started here this week has no missed weeks from before (0514)');
reset role; update org_units set created_at = now() - interval '60 days' where kind = 'campus'; set role authenticated;
select t_ok((ss_door_weeks(:'RBE') #>> '{weeks,1,state}') = 'No inspection recorded', 'and last week, which had no walk, reads as having none');
select t_ok(t_allowed(ss_note_week(:'RBE', current_date - 7, 'Campus closed for the break')) and (ss_door_weeks(:'RBE') #>> '{weeks,1,state}') = 'No inspection recorded'
            and (ss_door_weeks(:'RBE') #>> '{weeks,1,reason}') = 'Campus closed for the break',
            'A reason can be written beside it. The week still reads as not inspected');
select t_ok(not t_allowed(ss_note_week(:'OAK', current_date - 7, 'Campus closed for the break')), 'A principal cannot write on another campus''s weeks');
select t_ok(jsonb_array_length(ss_inspection((:'wk_ss_record_inspection'::jsonb ->> 'id')::uuid) -> 'results') = 3, 'The inspection opens answer by answer');
-- the same door fails again next walk: one report, not two
\set WHO :SEC
:as
select ss_record_inspection(:'RBE', 'Weekly exterior doors', current_date, true, jsonb_build_array(jsonb_build_object('door', :'d1', 'ok', true),
              jsonb_build_object('door', :'d2', 'ok', false, 'problem', 'Does not latch'), jsonb_build_object('door', :'d3', 'ok', true))) \gset wk2_
reset role;
select t_ok((select count(*) from ss_deficiencies where door = :'d2') = 1 and (select count(*) from work_orders w where w.client_ref like 'ss-deficiency:' || :'def2' || '%') = 1
            and exists (select 1 from ss_deficiency_steps s where s.deficiency = :'def2' and s.step = 'Seen again'),
            'A door already reported is not reported twice: the second sighting is added to the first report');

-- ------------------------------------------------------------------ fix, then a second person's re-check
set role authenticated;
\set WHO :PRIN
:as
select t_ok(jsonb_array_length(ss_deficiencies(:'RBE') -> 'reports') = 2 and (ss_today() #>> '{campuses,0,doors,open_reports}')::int = 2,
            'The principal sees both open reports');
select t_ok(not t_allowed(ss_mark_fixed(:'def2', 'Pushed the door shut and it held')), 'A report with a work order open is not marked fixed by hand');
select t_ok(not t_allowed(ss_recheck_deficiency(:'def2', true, null)) and not t_allowed(ss_recheck_deficiency(:'def3', true, null)), 'A re-check comes after the fix, never before');
select t_ok(not t_allowed(ss_mark_fixed(:'def3', 'ok')) and t_allowed(ss_mark_fixed(:'def3', 'Wedge removed and staff reminded at the morning meeting')),
            'The principal marks the propped door fixed, saying what was done');
select t_ok(not t_allowed(ss_recheck_deficiency(:'def3', true, 'Looked again')) and (select status from ss_deficiencies((:'RBE')::uuid) x, jsonb_to_recordset(x -> 'reports') as r(id uuid, status text) where r.id = :'def3') = 'Fixed, awaiting re-check',
            'and cannot re-check their own fix: the report stays open');
\set WHO :AP
:as
select t_ok(t_allowed(ss_recheck_deficiency(:'def3', true, 'Door closed and latched at 10:15')), 'The assistant principal re-checks it and the report closes');
reset role;
select t_ok((select status = 'Closed' and rechecked_by = :'AP' and fixed_by = :'PRIN' and closed_reason = 'Re-checked' from ss_deficiencies where id = :'def3'), 'Closed, with who fixed it and who looked again');
-- Work Order finishes the repair
select work_order as wo from ss_deficiencies where id = :'def2' \gset
update work_orders set assigned_to = :'TECH' where id = :'wo';
set role authenticated;
\set WHO :TECH
:as
select t_ok(t_allowed(update_work_order(:'wo', 'Completed', null, 'Replaced the strike plate')), 'The technician completes the work order');
reset role;
select t_ok((select status = 'Fixed, awaiting re-check' and fixed_by = :'TECH' from ss_deficiencies where id = :'def2')
            and (select count(*) from notifications n where n.person = :'PRIN' and n.topic = 'safety.recheck_due') = 1,
            'The work order closing does not close the report: it waits for a re-check, and the principal is told');
set role authenticated;
\set WHO :PRIN
:as
select t_ok((ss_today() #>> '{campuses,0,doors,to_recheck}')::int = 1 and (ss_today() #>> '{campuses,0,doors,open_reports}')::int = 0, 'Today shows one repair to re-check');
select t_ok(not t_allowed(ss_recheck_deficiency(:'def2', false, null)), 'A failed re-check says what is still wrong');
select ss_recheck_deficiency(:'def2', false, 'Latch still does not catch on a slow close') \gset re_
reset role;
select t_ok(t_allowed(:'re_ss_recheck_deficiency') and (select status = 'Repair opened' and attempt = 2 and work_order <> :'wo' from ss_deficiencies where id = :'def2')
            and (select count(*) from work_orders w where w.client_ref like 'ss-deficiency:' || :'def2' || ':%') = 2,
            'The re-check fails: the repair is asked for again and a second work order opens');
select work_order as wo2 from ss_deficiencies where id = :'def2' \gset
update work_orders set assigned_to = :'TECH' where id = :'wo2';
set role authenticated;
\set WHO :TECH
:as
select update_work_order(:'wo2', 'Completed', null, 'Replaced the latch and adjusted the closer') \gset
\set WHO :PRIN
:as
select t_ok(t_allowed(ss_recheck_deficiency(:'def2', true, 'Latches on a slow close, three tries')), 'After the second repair the principal re-checks and it passes');
select t_ok(jsonb_array_length(ss_deficiencies(:'RBE') -> 'reports') = 0 and jsonb_array_length(ss_deficiencies(:'RBE', 'Closed') -> 'reports') = 2
            and (select jsonb_array_length(r.steps) >= 6 from ss_deficiencies((:'RBE')::uuid, 'Closed') x, jsonb_to_recordset(x -> 'reports') as r(id uuid, steps jsonb) where r.id = :'def2'),
            'Both reports are closed, each with every step it took');
select t_ok(not t_allowed(ss_recheck_deficiency(:'def2', true, 'Again')), 'A closed report is not re-checked again');

-- ------------------------------------------------------------------ any member of staff reports a door
\set WHO :TCH
:as
select t_ok(jsonb_array_length(ss_report_options() -> 'campuses') >= 2 and not (ss_report_options()::text ~* 'Gym, east side|Main entrance'),
            'A teacher gets the campuses and the list of faults, and nothing from the register');
select t_ok(not t_allowed(ss_report_deficiency(:'RBE', 'Lock or hardware broken', 'Broken')) and not t_allowed(ss_report_deficiency(:'RBE', 'Haunted', 'The door makes a noise at night', 'By the gym'))
            and not t_allowed(ss_report_deficiency(:'RBE', 'Lock or hardware broken', 'The crash bar is loose and hangs down', null, :'d1')),
            'A report says what is wrong and where, from the list, and a teacher cannot pick from the register');
select ss_report_deficiency(:'RBE', 'Lock or hardware broken', 'The crash bar is loose and hangs down', 'Cafeteria door to the playground') \gset rep_
select t_ok(t_allowed(:'rep_ss_report_deficiency') and ss_deficiencies() is null, 'A teacher reports a broken crash bar, and still sees no reports');
reset role;
select (:'rep_ss_report_deficiency'::jsonb ->> 'id') as def5 \gset
select t_ok((select status = 'Repair opened' and source = 'Staff report' and door is null and work_order like 'WO-%' from ss_deficiencies where id = :'def5'), 'It becomes a repair in Work Order');
set role authenticated;
\set WHO :SPC
:as
select t_ok(not t_allowed(ss_close_not_deficiency(:'def5', 'It was fine when I looked')), 'A report with a repair open is not waved away');
select t_ok(not t_allowed(ss_resend_deficiency(:'def5')) and t_allowed(ss_resend_deficiency(:'def5', 'Work order was closed as a duplicate without the work')),
            'When the work order will not do the repair, the specialist asks again, saying why');
reset role;
select t_ok((select attempt = 2 and status = 'Repair opened' from ss_deficiencies where id = :'def5'), 'and a new repair opens');
set role authenticated;
\set WHO :TCH2
:as
select ss_report_deficiency(:'OAK', 'Unlocked', 'The side door was unlocked at arrival', 'Side door by the bus loop') \gset rep2_
\set WHO :SPC
:as
select t_ok(t_allowed(ss_close_not_deficiency((:'rep2_ss_report_deficiency'::jsonb ->> 'id')::uuid, 'Door is staffed and monitored during arrival, as the rule allows')),
            'A report that turns out to be nothing is closed with the reason');

-- ------------------------------------------------------------------ the twice-yearly maintenance check
\set WHO :PRIN
:as
select t_ok(not t_allowed(ss_record_inspection(:'RBE', 'Twice-yearly maintenance check', current_date, null, '[{"item": "Exterior doors", "ok": true}]')),
            'A maintenance check answers for everything the rule lists');
select ss_record_inspection(:'RBE', 'Twice-yearly maintenance check', current_date, null, '[{"item": "Exterior doors", "ok": true}, {"item": "Window locks", "ok": false, "note": "Two windows in the library do not lock"},
   {"item": "Fences and gates", "ok": true}, {"item": "Panic alerts", "ok": true}, {"item": "9-1-1 location data", "ok": true}, {"item": "Key boxes", "ok": true}, {"item": "Radios", "ok": true}]') \gset mc_
select t_ok(t_allowed(:'mc_ss_record_inspection') and (:'mc_ss_record_inspection'::jsonb ->> 'failed')::int = 1, 'The principal records the check: seven answers, one not working');
reset role;
select t_ok((select count(*) from ss_calendar_items where requirement = 'door.maintenance' and campus = :'RBE' and status = 'Done' and source_kind = 'Inspection') = 1
            and (select count(*) from ss_calendar_items where requirement = 'door.maintenance' and campus = :'RBE' and status = 'Open') = 1,
            'It closes the first of the year''s two maintenance checks on the calendar, and the second stays open');
select t_ok(exists (select 1 from ss_deficiencies where campus = :'RBE' and item = 'Window locks' and source = 'Maintenance check' and status = 'Repair opened' and problem = 'Does not work'),
            'What did not work became a repair');

-- ------------------------------------------------------------------ the superintendent, and loading a register
set role authenticated;
\set WHO :SUPT
:as
select t_ok(jsonb_array_length(ss_doors(:'RBE') -> 'doors') = 4 and not (ss_doors(:'RBE') #>> '{can,manage}')::boolean and not t_allowed(ss_save_door(null, :'RBE', '{"number": "50"}'))
            and not t_allowed(ss_recheck_deficiency(:'def5', true, 'Fine')),
            'The superintendent reads the register and changes nothing');
reset role;
select t_ok((select count(*) from ss_access_log where person = :'SUPT' and what = 'Door register' and campus = :'RBE') >= 1, 'and the read is written down');
set role authenticated;
\set WHO :SPC
:as
select (import_rows('safety_doors', '[{"campus": "OAK", "number": "2", "kind": "Exterior classroom", "location": "Room 12, outside door", "numbered_outside": "yes", "numbered_inside": "no"}]', true) ->> 'errors')::int as e1 \gset
select (import_rows('safety_doors', '[{"campus": "OAK", "number": "2", "location": "Room 12, door to the courtyard", "numbered_outside": "yes", "numbered_inside": "yes"}]', true) ->> 'errors')::int as e2 \gset
select (import_rows('safety_doors', '[{"campus": "NOPE", "number": "3"}]', true) ->> 'errors')::int as e3 \gset
select t_ok(:e1 = 0 and :e2 = 0 and :e3 = 1
            and (select count(*) from jsonb_array_elements(ss_doors(:'OAK') -> 'doors') d where d ->> 'number' = '2' and d ->> 'location' like '%courtyard' and (d ->> 'numbered_inside')::boolean) = 1,
            'A register row loads a door, the same door again replaces it, and a campus not on file is refused');
\set WHO :TCH
:as
select t_ok((import_rows('safety_doors', '[{"campus": "OAK", "number": "9"}]', true) ->> 'errors')::int = 1, 'The import asks the same permission as the screen');

-- ------------------------------------------------------------------ another district
reset role;
insert into organizations (name, slug) values ('Second ISD', 'second') returning id as "B" \gset
select set_config('k12.org', :'B', false) \g /dev/null
set role k12_app;
select t_ok((select count(*) from ss_doors) = 0 and (select count(*) from ss_inspections) = 0 and (select count(*) from ss_deficiencies) = 0 and (select count(*) from ss_inspection_results) = 0
            and (select count(*) from ss_deficiency_steps) = 0 and (select count(*) from ss_week_notes) = 0 and (select count(*) from ss_campus_inspectors) = 0,
            'Another district sees none of these doors, inspections, reports, steps, notes or named inspectors');
reset role;
