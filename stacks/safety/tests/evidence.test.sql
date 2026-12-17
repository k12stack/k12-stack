-- fixture: none
-- Safety and Security Stack, phase 9 (0269): the evidence binder index, the nine reports and the public verification
-- sheet.
-- Run: core/tests/run.sh stacks/safety/tests/evidence.test.sql
\i stacks/safety/tests/safety_fixture.sql

select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?ss_|safety_' and pg_get_functiondef(oid) ~* '\mcompliant\M|\mcompliance\M'),
            'No function says compliant');
select t_ok(not has_table_privilege('authenticated', 'ss_evidence', 'select'), 'A screen never reads the binder table');
select t_ok(not exists (select 1 from pg_proc where (proname in ('ss_report', 'ss_report_list', 'ss_public_sheet', 'ss_evidence') or proname like '\_ss\_sec\_%')
                and pg_get_functiondef(oid) ~ 'ss_bta_log'),
            'No report reads the threat process log');
select t_ok(jsonb_array_length(_ss_reports()) = 9, 'The design''s nine reports are listed');

-- ------------------------------------------------------------------ what the reports draw on (written directly here; the phases' own tests cover their screens)
insert into ss_plans (kind, title, version, status, adopted_on, covers) values ('District plan', 'District emergency operations plan', '2026', 'Adopted', current_date - 200, '{"phases": true, "rail": true}')
  returning id as plan \gset
insert into ss_plan_reviews (plan, reviewed_on, reviewed_by, changes) values (:'plan', current_date - 20, :'DIRS', 'Updated the chain of command');
insert into ss_plan_requests (received_on, sent_on, findings_on, findings, fixed_on) values (current_date - 100, current_date - 90, current_date - 60, 2, current_date - 30);
insert into ss_drills (campus, kind, status, day, participants) values (:'RBE', 'Lockdown', 'Held', current_date - 10, 410), (:'OAK', 'Fire', 'Held', current_date - 12, 600);
insert into ss_audits (kind, campus, notice_on, report_on) values ('Intruder detection audit', :'RBE', current_date - 30, current_date - 20) returning id as ida \gset
insert into ss_doors (campus, number, kind) values (:'RBE', 'DOOR-Q9', 'Exterior') returning id as door \gset
insert into ss_findings (audit, campus, area, summary, found_on, due_on, state_finding, owner, door)
  values (:'ida', :'RBE', 'Doors', 'Exterior door by the gym did not latch on the second test', current_date - 20, current_date + 40, true, :'PRIN', :'door');
insert into ss_teams (campus) values (:'RBE') returning id as team \gset
insert into ss_team_members (team, person, role, trained_on, trained_by, joined_on) values (:'team', :'AP', 'Administrator', current_date - 50, 'Texas School Safety Center', current_date - 60);
insert into ss_bta_log (campus, opened_on, sentinel_ref) values (:'RBE', current_date - 5, 'SECRET-77');

set role authenticated;
\set WHO :SPC
:as
select ss_build_calendar() \gset cal_

-- ------------------------------------------------------------------ the binder index
\set WHO :TCH
:as
select t_ok(not t_allowed(ss_file_evidence(null, :'RBE', jsonb_build_object('topic', 'Drills, exercises and events', 'title', 'Drill sign-in sheet', 'dated_on', current_date - 10, 'held_at', 'Front office'))),
            'A teacher does not file evidence');
select t_ok(ss_evidence(:'RBE') is null and ss_report_list() is null, 'and sees no binder and no reports');
\set WHO :CLK
:as
select t_ok(not t_allowed(ss_file_evidence(null, null, jsonb_build_object('topic', 'Plans, committee and audit', 'title', 'Board minutes', 'dated_on', current_date - 3)))
            and not t_allowed(ss_file_evidence(null, null, jsonb_build_object('topic', 'Plans, committee and audit', 'title', 'Board minutes', 'dated_on', current_date + 3, 'held_at', 'Board office')))
            and not t_allowed(ss_file_evidence(null, null, jsonb_build_object('topic', 'Weather', 'title', 'Board minutes', 'dated_on', current_date - 3, 'held_at', 'Board office'))),
            'A line needs the paper or where it is kept, a day that has come, and a topic from the list');
select ss_file_evidence(null, null, jsonb_build_object('requirement', 'plan.review', 'title', 'Board minutes adopting the reviewed plan', 'dated_on', current_date - 18,
  'held_at', 'Board office, minutes book')) \gset ev_
select t_ok(t_allowed(:'ev_ss_file_evidence'), 'A safety clerk files a district line');
select t_ok((select e ->> 'topic' = 'Plans, committee and audit' and (e ->> 'confidential')::boolean from jsonb_array_elements(ss_evidence() -> 'lines') e
              where e ->> 'id' = (:'ev_ss_file_evidence'::jsonb ->> 'id')),
            'The duty sets the topic, and the line is confidential until someone says otherwise');
\set WHO :PRIN
:as
select ss_file_evidence(null, :'RBE', jsonb_build_object('topic', 'Drills, exercises and events', 'title', 'Lockdown drill sign-in sheet', 'dated_on', current_date - 10,
  'held_at', 'Front office, drill binder')) \gset pe_
select t_ok(t_allowed(:'pe_ss_file_evidence'), 'A principal files a line for their own campus');
select t_ok(not t_allowed(ss_file_evidence(null, :'OAK', jsonb_build_object('topic', 'Drills, exercises and events', 'title', 'Fire drill sheet', 'dated_on', current_date - 12, 'held_at', 'Office'))),
            'but not for another campus');
select t_ok(jsonb_array_length(ss_evidence(:'RBE') -> 'lines') = 2 and ss_evidence() is null, 'The principal''s binder holds their campus and the district''s lines, and not the district''s alone');
\set WHO :PRN2
:as
select t_ok(ss_evidence(:'RBE') is null, 'Another campus''s principal does not open Riverbend''s binder');
\set WHO :PRIN
:as
select t_ok(not t_allowed(ss_remove_evidence((:'pe_ss_file_evidence'::jsonb ->> 'id')::uuid, 'no')), 'A line comes out only with a reason');
select t_ok(t_allowed(ss_remove_evidence((:'pe_ss_file_evidence'::jsonb ->> 'id')::uuid, 'Filed under the wrong drill')), 'and then it comes out');
select t_ok(jsonb_array_length(ss_evidence(:'RBE') -> 'lines') = 1 and jsonb_array_length(ss_evidence(:'RBE', 'Removed') -> 'lines') = 1
            and (ss_evidence(:'RBE', 'Removed') #>> '{lines,0,removed_reason}') = 'Filed under the wrong drill',
            'and stays on record with who took it out and why');

-- ------------------------------------------------------------------ who may make which report
select t_ok((select array_agg(r ->> 'kind' order by r ->> 'kind') from jsonb_array_elements(ss_report_list() -> 'reports') r) = array['Drill log', 'Vulnerability assessment binder'],
            'A principal may make the binder and the drill log, and no other report');
select t_ok(ss_report('Vulnerability assessment binder', :'RBE') is not null and ss_report('Vulnerability assessment binder', :'OAK') is null
            and ss_report('Board safety report') is null and ss_report('Public verification sheet') is null,
            'for their own campus only');
select t_ok((select bool_and(d ->> 'campus_name' = 'Riverbend Elementary') from jsonb_array_elements(ss_report('Drill log', :'RBE') #> '{body,drills}') d)
            and jsonb_array_length(ss_report('Drill log', :'RBE') #> '{body,drills}') = 1,
            'The principal''s drill log holds their campus''s drills');
\set WHO :DIRS
:as
select t_ok(jsonb_array_length(ss_report_list() -> 'reports') = 9, 'The director may make all nine');
select t_ok(ss_report('Report of something') is null and ss_report('Drill log', null, 'last year') is null and ss_report('Board safety report', :'RBE') is null,
            'A report not on the list, a year not written as one, or a campus on a district report returns nothing');

-- ------------------------------------------------------------------ the binder
select ss_report('Vulnerability assessment binder', :'RBE') as vab \gset
select t_ok((:'vab'::jsonb #>> '{stamp,label}') = 'Security confidential' and (:'vab'::jsonb ->> 'watermark') like 'Security confidential. Vulnerability assessment binder, made for Dee Santos on %',
            'The binder is stamped and carries a watermark naming who made it');
select t_ok((select count(*) from jsonb_array_elements(:'vab'::jsonb #> '{body,duties}') t) >= 3
            and (select bool_and(t ? 'tally' and jsonb_array_length(t -> 'lines') > 0) from jsonb_array_elements(:'vab'::jsonb #> '{body,duties}') t),
            'It groups the year''s duties by topic, each with a count of what is on file, late and due');
select t_ok((select bool_and(l ? 'cite' and l ? 'read_on' and l ->> 'state' in ('On file', 'Late', 'Due', 'Not yet due', 'Not applicable'))
               from jsonb_array_elements(:'vab'::jsonb #> '{body,duties}') t, jsonb_array_elements(t -> 'lines') l),
            'Every line cites its source and the day it was read, and says on file, late or due');
select t_ok((:'vab'::jsonb #>> '{body,plans,district_plan,last_review}')::date = current_date - 20 and (:'vab'::jsonb #>> '{body,team,trained}')::int = 1
            and jsonb_array_length(:'vab'::jsonb #> '{body,findings}') = 1 and jsonb_array_length(:'vab'::jsonb #> '{body,evidence}') = 1,
            'It shows the plan''s last review, the team''s training count, the open finding and the filed paper');
select t_ok(:'vab' not like '%SECRET-77%' and :'vab'::jsonb #> '{body}' ? 'team' and not (:'vab'::jsonb #> '{body}' ? 'threat_log'),
            'It counts the threat team''s training and says nothing about any assessment');
select t_ok(:'vab' !~* '\mcompliant\M|\mcompliance\M' and :'vab'::jsonb ->> 'says' like 'This report shows what evidence is on file%', 'It gives no verdict');

-- ------------------------------------------------------------------ the other reports
select t_ok((select bool_and(ss_report(r ->> 'kind', case when (r ->> 'campus')::boolean and r ->> 'kind' = 'Vulnerability assessment binder' then :'RBE'::uuid end) is not null)
               from jsonb_array_elements(ss_report_list() -> 'reports') r),
            'Each report is made');
select t_ok((select bool_and(ss_report(r ->> 'kind', case when r ->> 'kind' = 'Vulnerability assessment binder' then :'RBE'::uuid end)::text not like '%SECRET-77%')
               from jsonb_array_elements(ss_report_list() -> 'reports') r),
            'and none holds threat content');
select ss_report('Intruder audit response packet') as iap \gset
select t_ok((:'iap'::jsonb #>> '{body,findings,0,owner_name}') = 'Pat Principal' and (:'iap'::jsonb #>> '{body,findings,0,state}') = 'Open'
            and jsonb_array_length(:'iap'::jsonb #> '{body,findings,0,open_steps}') > 0 and (:'iap'::jsonb #>> '{body,findings,0,door}') like '%DOOR-Q9%',
            'The packet shows each state finding with its owner, its open steps and its door');
select ss_report('Board safety report') as bsr \gset
select t_ok(jsonb_array_length(:'bsr'::jsonb #> '{body,campuses}') = 2
            and (select (c ->> 'findings_open')::int = 1 and (c ->> 'drills_held')::int = 1 from jsonb_array_elements(:'bsr'::jsonb #> '{body,campuses}') c where c ->> 'campus_name' = 'Riverbend Elementary')
            and :'bsr' not like '%did not latch%' and :'bsr' not like '%DOOR-Q9%',
            'The board report gives counts by campus, and no finding''s words or door');
select t_ok((ss_report('Safety allotment report') #> '{body,amounts}') = 'null'::jsonb and (ss_report('Safety allotment report') #>> '{body,amounts_note}') like '%Finance%',
            'The allotment report says the amounts come from Finance and shows none');
select t_ok(jsonb_array_length(ss_report('Drill log') #> '{body,drills}') = 2, 'The district''s drill log holds every campus''s drills');

-- ------------------------------------------------------------------ the public verification sheet
select ss_public_sheet() as ps \gset
select t_ok(jsonb_array_length(:'ps'::jsonb -> 'items') = 9 and not (:'ps'::jsonb ? 'stamp'), 'The public sheet has nine answers and no confidential stamp');
select t_ok((:'ps'::jsonb #>> '{items,1,answer}') = 'Yes.' and (:'ps'::jsonb #>> '{items,2,answer}') = 'Yes.' and (:'ps'::jsonb #>> '{items,7,answer}') like 'Yes. Corrected%',
            'It answers the review, the phases and the Center''s corrections from the records');
select t_ok(:'ps' not like '%DOOR-Q9%' and :'ps' not like '%did not latch%' and :'ps' not like '%SECRET-77%' and :'ps' not like '%Pat Principal%' and :'ps' not like '%Dee Santos%',
            'It holds no door, no finding, no threat entry and no name');
select t_ok((:'ps'::jsonb ->> 'counsel') like 'Counsel has not confirmed%' and (:'ps'::jsonb #>> '{rule,cite}') = '37.108(c-2)',
            'Until counsel answers C3 it says the list was not confirmed, and cites the subsection');
select t_ok(ss_report('Public verification sheet') -> 'stamp' = 'null'::jsonb and ss_report('Public verification sheet') -> 'watermark' = 'null'::jsonb,
            'The sheet as a report carries no stamp or watermark');

-- ------------------------------------------------------------------ the superintendent's reads are written down
\set WHO :SUPT
:as
select t_ok(ss_report('Board safety report') is not null, 'The superintendent makes the board report');
reset role;
select t_ok(exists (select 1 from ss_access_log where person = :'SUPT' and what = 'Report: Board safety report'), 'and the read is written down');
select t_ok(not exists (select 1 from ss_access_log where person = :'DIRS'), 'The department''s own reads are not');

-- ------------------------------------------------------------------ another district
insert into organizations (name, slug) values ('Second ISD', 'second') returning id as "B" \gset
select set_config('k12.org', :'B', false) \g /dev/null
set role k12_app;
select t_ok((select count(*) from ss_evidence) = 0, 'Another district sees none of these binder lines');
reset role;
