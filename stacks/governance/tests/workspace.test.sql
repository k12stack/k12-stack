-- Board and Governance, phase 7 (0173): the Chief of Staff workspace. Briefings, the risk radar, packet checks and the
-- scheduled workload, all assembled from records by fixed rules. No model, no prediction, no profile of a trustee.
-- Run: core/tests/run.sh stacks/governance/tests/workspace.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000c1'
\set SAM '00000000-0000-0000-0000-0000000000c2'
\set CLK '00000000-0000-0000-0000-0000000000c3'
\set OUT '00000000-0000-0000-0000-0000000000c5'
\set SUP '00000000-0000-0000-0000-0000000000c7'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select _gov_today() as today \gset
insert into auth.users (id) values (:'DIR'), (:'SAM'), (:'CLK'), (:'OUT'), (:'SUP');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Bea Marsh', 'Board Secretary', 3, 'bea@district.example'), (:'SAM', :'SAM', 'Sam Poole', 'Board Services Specialist', 2, 'sam@district.example'),
  (:'CLK', :'CLK', 'Cleo Park', 'Board Services Clerk', 1, 'cleo@district.example'), (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example'),
  (:'SUP', :'SUP', 'Uma Singh', 'Chief of Staff', 4, 'uma@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('board_services', 'Board Services and Governance', 'department', 'supt', :'DIR');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'board_services', 'Director'), (:'SAM', 'board_services', 'Specialist'), (:'CLK', 'board_services', 'Clerk');
update authority_rules set department = 'board_services' where action like 'governance.%' and action not like 'governance.hold%' and action not like 'governance.disposition%' and role_min is not null;

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;
create function pg_temp.risk(a text) returns jsonb language sql as $$
  select r from jsonb_array_elements(governance_workspace() -> 'risks') r where r ->> 'area' = a limit 1
$$;

-- With nothing on file there is nothing to say, and no notice goes out
select t_ok(_gov_morning() = 0 and not exists (select 1 from notifications where topic = 'governance.morning'), 'With nothing needing attention, no morning notice is sent');

-- ===== a district with work in flight =====
insert into board_members (id, name, office, oath_on) values ('bb000000-0000-0000-0000-000000000001', 'Ana Ruiz', 'President', :'today'::date - 100);
insert into board_meetings (id, kind, meeting_date, starts_at, place, status, version, published_at) values
  ('aa000000-0000-0000-0000-000000000001', 'Regular', :'today'::date + 2, '18:00', 'Board room', 'Planned', 0, null),          -- next: nothing posted
  ('aa000000-0000-0000-0000-000000000002', 'Regular', :'today'::date + 30, '18:00', 'Board room', 'Posted', 1, now() - interval '3 days'),
  ('aa000000-0000-0000-0000-000000000003', 'Regular', :'today'::date - 60, '18:00', 'Board room', 'Held', 1, now() - interval '70 days'),   -- minutes never approved
  ('aa000000-0000-0000-0000-000000000004', 'Regular', :'today'::date - 30, '18:00', 'Board room', 'Held', 1, now() - interval '40 days');
insert into agenda_versions (meeting, version, body, published_at) values ('aa000000-0000-0000-0000-000000000002', 1, 'AGENDA', now() - interval '3 days');
insert into agenda_sections (id, meeting, kind, title, position, closed_under) values
  ('ab000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000001', 'action', 'Action items', 4, null),
  ('ab000000-0000-0000-0000-000000000003', 'aa000000-0000-0000-0000-000000000001', 'closed', 'Closed session', 7, 'Tex. Gov''t Code §551.074');
insert into agenda_items (id, title, action_type, department, summary, recommendation, amount, funding_source, meeting, section, position, status, exec_reviewed_at) values
  ('ac000000-0000-0000-0000-000000000001', 'Contract award: routing software', 'approval', 'Purchasing', null, null, 48000, null, 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000001', 1, 'In preparation', null),
  ('ac000000-0000-0000-0000-000000000002', 'Roof repair change order', 'approval', 'Facilities', 'Change order two for the gym roof.', 'Approve the change order.', 12000, 'Bond 2023', 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000001', 2, 'Ready', now()),
  ('ac000000-0000-0000-0000-000000000003', 'Superintendent evaluation', 'closed', null, 'CLOSEDSECRET summary', null, null, null, 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000003', 1, 'Ready', null),
  ('ac000000-0000-0000-0000-000000000004', 'Contract award: routing software', 'discussion', 'Purchasing', 'First reading.', null, null, null, 'aa000000-0000-0000-0000-000000000004', null, 1, 'Ready', null),
  ('ac000000-0000-0000-0000-000000000005', 'Calendar adoption', 'approval', 'Academics', 'Next year''s calendar.', 'Adopt it.', null, null, 'aa000000-0000-0000-0000-000000000003', null, 1, 'Ready', null),
  ('ac000000-0000-0000-0000-000000000006', 'Bus purchase', 'approval', 'Transportation', 'TBD', null, 90000, null, 'aa000000-0000-0000-0000-000000000002', null, 1, 'Ready', null),
  ('ac000000-0000-0000-0000-000000000007', 'Unplaced idea', 'information', 'Technology', null, null, null, null, null, null, 0, 'Proposed', null);
insert into board_motions (meeting, item, motion, moved_by, outcome) values ('aa000000-0000-0000-0000-000000000004', 'ac000000-0000-0000-0000-000000000004', 'Move to bring the award back next month', 'bb000000-0000-0000-0000-000000000001', 'Carried');
insert into board_directives (meeting, description, department, due_on, status, report_meeting) values
  ('aa000000-0000-0000-0000-000000000003', 'Report on bus route times', 'Transportation', :'today'::date - 4, 'Open', 'aa000000-0000-0000-0000-000000000001'),
  ('aa000000-0000-0000-0000-000000000004', 'Bring a facilities plan', 'Facilities', :'today'::date + 6, 'In progress', null);
insert into governance_obligations (title, due_on, status) values ('Adopt the tax rate', :'today'::date + 5, 'Planned'), ('Old filing', :'today'::date - 2, 'Planned'), ('Far away', :'today'::date + 80, 'Planned');
insert into trustee_questions (meeting, item, asked_by, question, asked_at, status) values
  ('aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'bb000000-0000-0000-0000-000000000001', 'How many bids were received?', now() - interval '9 days', 'Asked');
insert into governance_changes (id, kind, source, reference, title, source_url, read_on, effective_on, status, verified_at) values
  ('ad000000-0000-0000-0000-000000000001', 'Enacted law', 'tx.legislature', 'SB 0000 (sample)', 'A sample act', 'https://capitol.texas.gov/sample', :'today'::date - 3, :'today'::date + 20, 'Verified', now() - interval '2 hours'),
  ('ad000000-0000-0000-0000-000000000002', 'Proposed legislation', 'tx.legislature', 'HB 0000 (sample)', 'A sample bill', 'https://capitol.texas.gov/bill', :'today'::date - 3, :'today'::date + 10, 'Verified', now() - interval '3 days');
insert into board_packets (id, meeting, version, agenda_version, status, closed_left_out, published_at) values ('ae000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000002', 1, 1, 'Draft', 0, null);
insert into board_packet_items (packet, position, item, title, action_type, summary, recommendation, amount, funding_source, documents) values
  ('ae000000-0000-0000-0000-000000000001', 1, 'ac000000-0000-0000-0000-000000000006', 'Bus purchase', 'approval', 'TBD', null, 90000, null, '[]'),
  ('ae000000-0000-0000-0000-000000000001', 2, null, 'Budget amendment', 'approval', 'Amend the budget for the new wing.', 'Approve the amendment.', 5000, 'General fund', '[{"title":"Amendment","sha256":"abc"}]');
set role authenticated;

-- ===== who can read, who keeps the priorities =====
select pg_temp.as_user(:'OUT');
select t_ok(current_org() is not null and governance_workspace() is null and governance_meeting_briefing() is null and governance_packet_checks('ae000000-0000-0000-0000-000000000001') is null, 'Staff outside Board Services read none of it');
select pg_temp.as_user(:'CLK');
select t_ok(governance_workspace() is not null and not (governance_workspace() ->> 'can_manage')::boolean and not t_allowed(save_priority(null, '{"kind":"Board priority","title":"Literacy"}')), 'A Clerk reads the workspace and does not keep the priorities');
select pg_temp.as_user(:'SUP');
select t_ok(not t_allowed(save_priority(null, '{"kind":"Wish","title":"Literacy"}')) and not t_allowed(save_priority(null, '{"kind":"Board priority","title":""}')), 'A priority needs one of the six kinds and a title');
select save_priority(null, jsonb_build_object('kind', 'Board priority', 'title', 'Third-grade literacy', 'department', 'Academics', 'due_on', :'today'::date - 1, 'owner', :'DIR')) ->> 'id' as pr1 \gset
select t_ok(:'pr1' is not null, 'The Chief of Staff adds a priority');
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(save_priority(null, jsonb_build_object('kind', 'Major project', 'title', 'New elementary school', 'due_on', :'today'::date + 9))), 'So does the head of Board Services');
select t_ok(jsonb_array_length(governance_workspace() -> 'priorities') = 2 and (governance_workspace() -> 'priorities' -> 0 ->> 'owner_name') = 'Bea Marsh', 'Both are listed, the one with the earlier date first, with its owner');
-- The priority she owns is on her work in the App (0225); the one with no owner is on nobody's
select t_ok((select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'governance.owned') = 1
        and exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'governance.owned' and x ->> 'key' = 'priority:' || :'pr1'
                      and x ->> 'title' = 'Board priority: Third-grade literacy' and (x ->> 'due')::date = :'today'::date - 1 and x ->> 'link' = '#/governance/workspace'),
            'My work holds the priority she owns, with its day and a link to the Workspace');
select pg_temp.as_user(:'SUP');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'governance.owned'), 'and it is on nobody else''s work');
-- Someone who cannot open the stack is shown nothing from it, even when a priority names them
reset role;
update governance_priorities set owner = :'OUT' where id = :'pr1';
set role authenticated;
select pg_temp.as_user(:'OUT');
select t_ok(t_allowed(my_work()) and not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'governance.owned'),
            'A priority that names someone outside Board Services is not put on their work: they could not open it');
reset role;
update governance_priorities set owner = :'DIR' where id = :'pr1';
set role authenticated;
select pg_temp.as_user(:'DIR');

-- ===== the risk radar: each risk names its rule and the records behind it =====
select t_ok((select bool_and(length(r ->> 'rule') > 20 and jsonb_array_length(r -> 'evidence') > 0 and r ->> 'severity' in ('High', 'Medium') and r ->> 'link' is not null) and count(*) = 9
               from jsonb_array_elements(governance_workspace() -> 'risks') r), 'Nine risks, each with a rule in words, a severity by that rule, and at least one record behind it');
select t_ok(pg_temp.risk('Meeting notice') ->> 'severity' = 'High' and pg_temp.risk('Meeting notice') ->> 'rule' like '%551.043%' and pg_temp.risk('Meeting notice') ->> 'rule' like '%counsel may read it otherwise%',
            'A meeting two days out with nothing posted is high, cites the register''s rule, and says the count is this system''s');
select t_ok(pg_temp.risk('Next meeting') ->> 'severity' = 'High' and pg_temp.risk('Next meeting') ->> 'title' like '3 items%'
        and pg_temp.risk('Next meeting') -> 'evidence' -> 0 ->> 'label' = 'Contract award: routing software' and pg_temp.risk('Next meeting') -> 'evidence' -> 0 ->> 'detail' like '%Name the funding source%'
        and pg_temp.risk('Next meeting') -> 'evidence' -> 2 ->> 'label' = 'A closed-session item' and governance_workspace()::text not like '%Superintendent evaluation%',
            'Each item that is not ready is named with what it is missing; the closed item is counted and not named anywhere in the workspace');
select t_ok(pg_temp.risk('Board directives') ->> 'title' like '1 Board directive is past due' and pg_temp.risk('Governance calendar') ->> 'severity' = 'High' and jsonb_array_length(pg_temp.risk('Governance calendar') -> 'evidence') = 2,
            'One directive is past due; the calendar risk holds the overdue entry and the one due in five days, not the one 80 days out');
select t_ok(pg_temp.risk('Minutes') -> 'evidence' -> 0 ->> 'detail' = 'No minutes drafted' and jsonb_array_length(pg_temp.risk('Minutes') -> 'evidence') = 1 and pg_temp.risk('Minutes') ->> 'rule' like '%No deadline in law is cited%',
            'The meeting 60 days ago has no approved minutes and the Board has met since; the rule says no law is cited for it');
select t_ok(pg_temp.risk('Trustee questions') is not null and pg_temp.risk('Change in law') ->> 'severity' = 'High' and pg_temp.risk('Change in law') ->> 'title' like 'SB 0000 (sample) takes effect%'
        and (select count(*) = 1 from jsonb_array_elements(governance_workspace() -> 'risks') r where r ->> 'area' = 'Change in law'),
            'A question nine days old and the enacted law 20 days out are risks; the proposed bill is not');
select t_ok(pg_temp.risk('Trustee training') ->> 'rule' like '%551.005%' and pg_temp.risk('Priorities') ->> 'title' like '1 priority is past%' and pg_temp.risk('Packets') is null and pg_temp.risk('Policy') is null,
            'Training past the 90th day cites the register; the overdue priority is listed; there is no packet or policy risk to report');
-- a citation appears only while the register holds the rule as verified
reset role;
update governance_requirements set status = 'LEGAL REVIEW REQUIRED' where key = 'tx.oma.notice_time';
set role authenticated;
select t_ok(pg_temp.risk('Meeting notice') ->> 'rule' not like '%551.043%', 'If the register no longer holds the notice rule as verified, the risk stops citing it');
reset role;
update governance_requirements set status = 'VERIFIED' where key = 'tx.oma.notice_time';
set role authenticated;

-- ===== the morning briefing =====
select t_ok((select count(*) >= 2 and bool_or(c ->> 'what' = 'Change in law verified') and bool_or(c ->> 'what' = 'New item proposed') from jsonb_array_elements(governance_workspace() -> 'changed') c)
        and not exists (select 1 from jsonb_array_elements(governance_workspace() -> 'changed') c where c ->> 'title' like '%HB 0000%'), 'What changed in the last day: the law verified two hours ago and the items proposed, not the bill verified three days ago');
select t_ok((select array_agg(x ->> 'what' order by (x ->> 'due')::date, x ->> 'what', x ->> 'title') from jsonb_array_elements(governance_workspace() -> 'deadlines') x)
            @> array['Board meeting', 'Calendar', 'Board directive', 'Major project'] and (select bool_and((x ->> 'days')::int between 0 and 14) from jsonb_array_elements(governance_workspace() -> 'deadlines') x),
            'Deadlines in the next two weeks: the meeting, the calendar entry, the directive and the dated priority, nothing past and nothing further out');
select t_ok((governance_workspace() -> 'next_meeting' ->> 'items')::int = 3 and (governance_workspace() -> 'next_meeting' ->> 'days')::int = 2 and jsonb_array_length(governance_workspace() -> 'next_meeting' -> 'not_ready') >= 1
        and governance_workspace() -> 'next_meeting' -> 'packet' = 'null', 'The next meeting: three items, what is not ready, and no packet yet');
select t_ok((governance_workspace() -> 'commitments' ->> 'directives_open')::int = 2 and (governance_workspace() -> 'commitments' ->> 'directives_overdue')::int = 1 and (governance_workspace() -> 'commitments' ->> 'questions_waiting')::int = 1,
            'Commitments outstanding: two directives, one overdue, one trustee question');
select t_ok((select (d ->> 'directives_overdue')::int = 1 from jsonb_array_elements(governance_workspace() -> 'departments') d where d ->> 'department' = 'Transportation')
        and (select (d ->> 'items_not_ready')::int >= 1 from jsonb_array_elements(governance_workspace() -> 'departments') d where d ->> 'department' = 'Purchasing'),
            'Departments that still owe something: Transportation has an overdue directive, Purchasing an item that is not ready');

-- ===== workload: what is scheduled, beside the usual =====
select t_ok((governance_workspace() -> 'workload' ->> 'usual_items')::int = 1 and (governance_workspace() -> 'workload' ->> 'meetings_counted')::int = 2
        and (governance_workspace() -> 'workload' -> 'meetings' -> 0 ->> 'items')::int = 3 and (governance_workspace() -> 'workload' -> 'meetings' -> 0 ->> 'amount')::numeric = 60000
        and (governance_workspace() -> 'workload' ->> 'unplaced')::int = 1 and jsonb_array_length(governance_workspace() -> 'workload' -> 'months') = 4,
            'Workload: the next meeting carries three items and 60,000 against a usual one item over the two meetings held; one item is unplaced; four months are shown');
select t_ok(governance_workspace() ->> 'assembled' like '%No model wrote any of it%' and not (governance_workspace() -> 'workload') ? 'forecast' and not (governance_workspace() -> 'workload') ? 'predicted', 'It says it is assembled from records and predicts nothing');

-- ===== the briefing before a meeting =====
select governance_meeting_briefing() as mb \gset
select t_ok((:'mb'::jsonb -> 'meeting' ->> 'id') = 'aa000000-0000-0000-0000-000000000001' and (:'mb'::jsonb -> 'overview' ->> 'items')::int = 3 and (:'mb'::jsonb -> 'overview' ->> 'closed')::int = 1
        and (:'mb'::jsonb -> 'overview' ->> 'approvals')::int = 2, 'With no meeting named it briefs the next one: three items, two for approval, one closed');
select t_ok(:'mb' not like '%CLOSEDSECRET%' and :'mb' not like '%Superintendent evaluation%' and :'mb' not like '%Ana Ruiz%', 'The closed item is counted and never described, and no trustee is named');
select t_ok(jsonb_array_length(:'mb'::jsonb -> 'decisions') = 2 and (:'mb'::jsonb -> 'money' ->> 'total')::numeric = 60000 and :'mb'::jsonb -> 'money' -> 'no_funding_source' = '["Contract award: routing software"]',
            'Decisions expected and the money: 60,000 in two items, one with no funding source named');
select t_ok((select bool_or(a ->> 'why' = 'Not ready') and bool_or(a ->> 'why' = 'No papers attached') and bool_or(a ->> 'why' = 'A trustee has asked about it') and bool_or(a ->> 'why' = 'The largest amount on the agenda')
                    and bool_and(length(a ->> 'fact') > 5) from jsonb_array_elements(:'mb'::jsonb -> 'attention') a), 'Each item that deserves a second look says why, with the fact behind it');
select t_ok(:'mb'::jsonb -> 'superintendent' -> 0 ->> 'item' = 'Contract award: routing software' and jsonb_array_length(:'mb'::jsonb -> 'superintendent') = 1, 'The item with no executive review recorded is listed for the superintendent');
select t_ok(:'mb'::jsonb -> 'questions' -> 0 ->> 'question' = 'How many bids were received?' and not (:'mb'::jsonb -> 'questions' -> 0) ? 'asked_by', 'Questions are the ones trustees asked, without who asked');
select t_ok((select bool_or((d ->> 'reports_here')::boolean and (d ->> 'overdue')::boolean) and count(*) = 2 from jsonb_array_elements(:'mb'::jsonb -> 'directives') d), 'Open directives, the one due to report at this meeting first');
select t_ok(:'mb'::jsonb -> 'history' -> 0 ->> 'motion' = 'Move to bring the award back next month' and :'mb'::jsonb -> 'history' -> 0 ->> 'outcome' = 'Carried' and jsonb_array_length(:'mb'::jsonb -> 'history') = 1,
            'History: the Board discussed the same award last month and carried a motion to bring it back');
select t_ok((governance_meeting_briefing('aa000000-0000-0000-0000-000000000002') -> 'meeting' ->> 'id') = 'aa000000-0000-0000-0000-000000000002'
        and governance_meeting_briefing('aa000000-0000-0000-0000-000000000002') -> 'packet' ->> 'status' = 'Draft', 'A named meeting is briefed, with the state of its packet');

-- ===== checks on a packet =====
select governance_packet_checks('ae000000-0000-0000-0000-000000000001') as pc \gset
select t_ok((:'pc'::jsonb ->> 'checks')::int = 7 and (:'pc'::jsonb ->> 'passed')::int = 2 and :'pc'::jsonb ->> 'note' like '%A person decides whether to publish%', 'Seven fixed checks; two pass; it says a person decides');
select t_ok((select c -> 'failing' = '["Bus purchase"]' from jsonb_array_elements(:'pc'::jsonb -> 'list') c where c ->> 'name' = 'No placeholder text')
        and (select c -> 'failing' = '["Bus purchase"]' from jsonb_array_elements(:'pc'::jsonb -> 'list') c where c ->> 'name' = 'Every amount names where the money comes from')
        and (select (c ->> 'ok')::boolean from jsonb_array_elements(:'pc'::jsonb -> 'list') c where c ->> 'name' = 'The packet matches the agenda as published'),
            'The item with "TBD" and no funding source fails those checks by name; the packet matches the agenda');
select t_ok(not (governance_packet_checks(gen_random_uuid()) ->> 'allowed')::boolean, 'No such packet, no checks');
select t_ok(t_allowed(publish_board_packet('ae000000-0000-0000-0000-000000000001')), 'The checks warn; a Manager and above still publishes');

-- ===== the morning notice =====
reset role;
select _gov_morning() as sent \gset
select t_ok(:sent >= 1 and (select count(*) = 1 and bool_and(title like 'Governance this morning: 9 things to look at' and body not like '%routing%' and link = '#/governance/workspace') from notifications where person = :'DIR' and topic = 'governance.morning'),
            'The head of Board Services gets one notice with counts and a link, and nothing from the records themselves');
select t_ok(not exists (select 1 from notifications where topic = 'governance.morning' and person in (:'SAM', :'CLK', :'OUT')), 'Nobody else is sent it');
select t_ok(not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'governance_priorities' and column_name ~ '(score|sentiment|rank)')
        and not exists (select 1 from information_schema.columns where table_schema = 'public' and (table_name like 'board_member%' or table_name like 'trustee%') and column_name ~ '(score|sentiment|profile|leaning|predict)'),
            'No table scores, ranks or profiles a trustee');
