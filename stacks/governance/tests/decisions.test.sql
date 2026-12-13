-- Board and Governance, phase 2 (0168): attendance, motions and votes recorded by a person, minutes assembled from the
-- record, the Board's approval of minutes, directives, and the decision event back to the owning stack.
-- Run: core/tests/run.sh stacks/governance/tests/decisions.test.sql
-- fixture: none
\set BEA '00000000-0000-0000-0000-0000000000b1'
\set SAM '00000000-0000-0000-0000-0000000000b2'
\set CLK '00000000-0000-0000-0000-0000000000b3'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'BEA'), (:'SAM'), (:'CLK');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'BEA', :'BEA', 'Bea Marsh', 'Board Secretary', 3, 'bea@district.example'), (:'SAM', :'SAM', 'Sam Poole', 'Board Services Specialist', 2, 'sam@district.example'), (:'CLK', :'CLK', 'Cleo Park', 'Board Services Clerk', 1, 'cleo@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('board_services', 'Board Services and Governance', 'department', 'supt', :'BEA');
insert into role_assignments (person_id, department_id, role) values (:'BEA', 'board_services', 'Manager'), (:'SAM', 'board_services', 'Specialist'), (:'CLK', 'board_services', 'Clerk');
update authority_rules set department = 'board_services' where action like 'governance.%' and action not like 'governance.hold%' and action not like 'governance.disposition%' and role_min is not null;

-- two meetings whose agendas were published: one a month ago, one two days ago
insert into board_meetings (id, kind, meeting_date, starts_at, place, status, version) values
  ('aa000000-0000-0000-0000-000000000001', 'Regular', current_date - 30, '18:00', 'Board room', 'Posted', 1), ('aa000000-0000-0000-0000-000000000002', 'Regular', current_date - 2, '18:00', 'Board room', 'Posted', 1),
  ('aa000000-0000-0000-0000-000000000003', 'Regular', current_date + 20, '18:00', 'Board room', 'Posted', 1);
insert into agenda_sections (id, meeting, kind, title, position, closed_under) values
  ('ab000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000001', 'action', 'Action items', 4, null), ('ab000000-0000-0000-0000-000000000002', 'aa000000-0000-0000-0000-000000000001', 'information', 'Information and reports', 6, null),
  ('ab000000-0000-0000-0000-000000000003', 'aa000000-0000-0000-0000-000000000001', 'closed', 'Closed session', 7, '551.074'), ('ab000000-0000-0000-0000-000000000004', 'aa000000-0000-0000-0000-000000000002', 'consent', 'Consent agenda', 3, null);
insert into agenda_items (id, title, action_type, meeting, section, position, status, source_kind, source_ref, amount) values
  ('ac000000-0000-0000-0000-000000000001', 'Contract award: solicitation SOL-3', 'approval', 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000001', 1, 'Ready', 'solicitation', 'SOL-3', 240000),
  ('ac000000-0000-0000-0000-000000000002', 'Boundary study update', 'information', 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000002', 1, 'Ready', null, null, null),
  ('ac000000-0000-0000-0000-000000000003', 'Superintendent contract', 'closed', 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000003', 1, 'Ready', null, null, null),
  ('ac000000-0000-0000-0000-000000000004', 'Minutes of the previous meeting', 'consent', 'aa000000-0000-0000-0000-000000000002', 'ab000000-0000-0000-0000-000000000004', 1, 'Ready', null, null, null);

set role authenticated;
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(save_board_member('Ana Ruiz', 'President')), 'A Specialist cannot change who is on the Board');
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok((select bool_and(t_allowed(save_board_member(n, o))) from (values ('Ana Ruiz', 'President'), ('Ben Cole', 'Vice President'), ('Cy Dunn', 'Secretary'), ('Di Evans', 'Trustee'), ('Eli Fox', 'Trustee'), ('Flo Grant', 'Trustee'), ('Gus Hale', 'Trustee')) v(n, o)), 'Seven trustees');
reset role;
select id as ana from board_members where name = 'Ana Ruiz' \gset
select id as ben from board_members where name = 'Ben Cole' \gset
select id as gus from board_members where name = 'Gus Hale' \gset
select array_agg(id) filter (where name <> 'Gus Hale') as present, jsonb_agg(jsonb_build_object('member', id, 'vote', case name when 'Flo Grant' then 'No' when 'Eli Fox' then 'Abstain' else 'Aye' end)) filter (where name <> 'Gus Hale') as votes,
       jsonb_agg(jsonb_build_object('member', id, 'vote', 'Aye')) filter (where name not in ('Gus Hale', 'Di Evans')) as short from board_members \gset
set role authenticated;

-- ===== the meeting is held =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(hold_meeting('aa000000-0000-0000-0000-000000000001', :'present')), 'A Clerk cannot record the meeting');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(hold_meeting('aa000000-0000-0000-0000-000000000003', :'present')), 'A meeting that has not happened cannot be recorded as held');
select t_ok(not t_allowed(record_motion('aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'Approve the award as recommended.', :'ana', :'ben', :'votes', 'Carried')), 'No motion before attendance is recorded');
select t_ok(t_allowed(hold_meeting('aa000000-0000-0000-0000-000000000001', :'present')), 'Six present, one absent');

-- ===== motions and votes =====
select t_ok(not t_allowed(record_motion('aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'Approve the award as recommended.', :'gus', :'ben', :'votes', 'Carried')), 'An absent trustee cannot move');
select t_ok(not t_allowed(record_motion('aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'Approve the award as recommended.', :'ana', :'ana', :'votes', 'Carried')), 'A trustee does not second their own motion');
select t_ok(record_motion('aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'Approve the award as recommended.', :'ana', :'ben', :'short', 'Carried') ->> 'reason' like 'Record how each trustee present voted%',
            'Every trustee present must have a vote entered; none is filled in');
select t_ok(record_motion('aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000003', 'Approve the contract as discussed.', :'ana', :'ben', :'votes', 'Carried') ->> 'reason' like '%551.102%',
            'No motion can be recorded on an item in a closed section');
select t_ok(not t_allowed(record_motion('aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'Approve the award as recommended.', :'ana', :'ben', :'votes', 'Passed unanimously')), 'The outcome is one a presiding officer declares');
select record_motion('aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000001', 'Approve the award as recommended.', :'ana', :'ben', :'votes', 'Carried') as r \gset
select t_ok(t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'ayes')::int = 4 and (:'r'::jsonb ->> 'noes')::int = 1 and :'r'::jsonb -> 'check' = 'null'::jsonb, 'The motion is recorded: four aye, one no, one abstention');
reset role;
select t_ok((select count(*) from board_votes where vote = 'Absent') = 1 and (select count(*) from board_votes) = 7, 'The absent trustee is recorded as absent, not as a vote');
select t_ok((select payload ->> 'ref' = 'SOL-3' and payload ->> 'source' = 'solicitation' and payload ->> 'board_action' like 'Board action of %' from events where name = 'governance.item.approved'),
            'Because the item came from Purchasing, the decision is announced with its source, for that stack to follow through');
set role authenticated;
select record_motion('aa000000-0000-0000-0000-000000000001', null, 'Adjourn the meeting now.', :'ben', null, :'votes', 'Failed') as r2 \gset
select t_ok(:'r2'::jsonb ->> 'check' like 'Recorded as failed with 4 aye and 1 no.%', 'An outcome that disagrees with the tally is recorded as entered, with a prompt to check it; the system does not decide what majority applies');
select t_ok(not t_allowed(strike_motion((:'r2'::jsonb ->> 'id')::uuid, '')) and t_allowed(strike_motion((:'r2'::jsonb ->> 'id')::uuid, 'Entered against the wrong meeting.')), 'An entry made in error is struck with the reason');
reset role;
select t_ok((select count(*) from board_motions) = 2 and (select struck_reason is not null from board_motions where id = (:'r2'::jsonb ->> 'id')::uuid), 'It stays on the record; nothing is deleted');
set role authenticated;

-- ===== minutes =====
select t_ok(t_allowed(draft_minutes('aa000000-0000-0000-0000-000000000001')), 'Draft minutes are assembled');
select governance_meeting_record('aa000000-0000-0000-0000-000000000001') -> 'meeting' -> 'minutes' ->> 'body' as body \gset
select t_ok(:'body' like '%Present: Ana Ruiz, Ben Cole, Cy Dunn, Di Evans, Eli Fox, Flo Grant%' and :'body' like '%Absent: Gus Hale%' and :'body' like '%Moved by Ana Ruiz; seconded by Ben Cole.%'
        and :'body' like '%The motion carried. Aye: Ana Ruiz, Ben Cole, Cy Dunn, Di Evans. No: Flo Grant. Abstained: Eli Fox.%', 'They state who was present, who moved and seconded, and how each trustee voted');
select t_ok(:'body' like '%convened in closed session under Tex. Gov''t Code §551.074%' and :'body' not like '%Superintendent contract%', 'The closed session appears as held, under its section, with nothing of what was discussed');
select t_ok(:'body' like '%Boundary study update%[No outcome recorded]%' and :'body' not like '%Adjourn the meeting now%', 'An item with no outcome says so; the struck motion is not in the minutes');
select t_ok(set_minutes_status('aa000000-0000-0000-0000-000000000001', 'In review') ->> 'reason' like '%551.021%Boundary study update%', 'Minutes cannot go to review while an open-session item has no outcome');
select t_ok(t_allowed(note_item_outcome('ac000000-0000-0000-0000-000000000002', 'Presented', 'The Board received the update.')) and t_allowed(draft_minutes('aa000000-0000-0000-0000-000000000001')), 'The outcome is recorded and the draft rebuilt');
select t_ok(t_allowed(set_minutes_status('aa000000-0000-0000-0000-000000000001', 'In review')), 'Now they go to review');
select t_ok(not t_allowed(edit_minutes('aa000000-0000-0000-0000-000000000001', 'Rewritten minutes with different votes.')), 'Minutes in review cannot be edited');

-- the Board approves them at the next meeting
select t_ok(t_allowed(hold_meeting('aa000000-0000-0000-0000-000000000002', :'present')), 'The next meeting is held');
select record_motion('aa000000-0000-0000-0000-000000000002', 'ac000000-0000-0000-0000-000000000004', 'Approve the minutes of the previous meeting.', :'ben', :'ana', :'votes', 'Carried') ->> 'id' as appr \gset
select t_ok(not t_allowed(record_minutes_approval('aa000000-0000-0000-0000-000000000001', :'appr')), 'The Specialist who drafted the minutes cannot record their approval');
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok(not t_allowed(record_minutes_approval('aa000000-0000-0000-0000-000000000001', (:'r'::jsonb ->> 'id')::uuid)), 'A motion from the same meeting cannot approve its own minutes');
select t_ok(t_allowed(record_minutes_approval('aa000000-0000-0000-0000-000000000001', :'appr')), 'The Manager records the Board''s approval: a carried motion at a later meeting');
select t_ok(governance_meeting_record('aa000000-0000-0000-0000-000000000001') -> 'meeting' -> 'minutes' ->> 'status' = 'Approved', 'Only now are the minutes approved');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(record_motion('aa000000-0000-0000-0000-000000000001', null, 'A late addition to the record.', :'ana', :'ben', :'votes', 'Carried')) and not t_allowed(draft_minutes('aa000000-0000-0000-0000-000000000001')),
            'An approved record is closed: no new motion, no rebuilt minutes');

-- ===== directives =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(save_directive(null, jsonb_build_object('description', 'Bring back a cost analysis', 'meeting', 'aa000000-0000-0000-0000-000000000003'))), 'A directive comes from a meeting that has been held');
select save_directive(null, jsonb_build_object('description', 'Administration to return with a cost analysis of the copier lease', 'meeting', 'aa000000-0000-0000-0000-000000000001', 'item', 'ac000000-0000-0000-0000-000000000001', 'due_on', current_date - 3)) ->> 'id' as dv \gset
select t_ok((governance_command_center() -> 'directives' ->> 'overdue')::int = 1 and (governance_command_center() -> 'directives' ->> 'no_owner')::int = 1
        and exists (select 1 from jsonb_array_elements(governance_command_center() -> 'attention') x where x ->> 'kind' = 'Directive' and x ->> 'title' like '%cost analysis%was due%'),
            'An overdue directive with no owner is counted and is on the command center''s attention list');
select t_ok(exists (select 1 from jsonb_array_elements(governance_command_center() -> 'attention') x where x ->> 'kind' = 'Minutes' and x ->> 'title' like '%not drafted'), 'So are minutes not yet drafted for the latest meeting');
select t_ok(not t_allowed(save_directive(:'dv', '{"status":"Done"}')), 'Closing a directive needs how it was completed');
-- An open directive is on the work of the person responsible for it (0225), and leaves when it is done
select save_directive(:'dv', jsonb_build_object('responsible', :'BEA')) \g /dev/null
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'governance.owned' and x ->> 'key' = 'directive:' || :'dv'
                      and x ->> 'title' like 'Board directive: Administration to return with a cost analysis%' and (x ->> 'due')::date = current_date - 3 and x ->> 'link' = '#/governance/directives'),
            'My work holds the directive for the person responsible, with its day and a link to Directives');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'directive:' || :'dv'), 'and for nobody else');
select save_directive(:'dv', jsonb_build_object('status', 'Done', 'note', 'Cost analysis presented at the next meeting.', 'responsible', :'BEA')) \g /dev/null
select t_ok((governance_command_center() -> 'directives' ->> 'open')::int = 0 and (select d ->> 'status' = 'Done' from jsonb_array_elements(governance_directives() -> 'directives') d), 'Done, it leaves the open count and stays in the history');
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'key' = 'directive:' || :'dv'), 'and it leaves the work of the person who was responsible');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(jsonb_array_length(governance_directives() -> 'decisions') = 2, 'The decisions list holds the two motions that stand');
do $$ begin
  begin perform 1 from board_votes; raise exception 'FAIL - the browser read board_votes'; exception when insufficient_privilege then null; end;
end $$;
reset role;
select t_ok(not exists (select 1 from subscriptions where handler in ('record_motion', 'record_minutes_approval', 'draft_minutes')) and not exists (select 1 from cron.job where command ~* 'record_motion|record_minutes_approval|draft_minutes'),
            'No event and no schedule records a motion or approves minutes');
