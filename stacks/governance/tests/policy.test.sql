-- Board and Governance, phase 3 (0169): the policy library. Adopted text is never overwritten; a revision becomes a
-- version only by a recorded, carried Board motion; reviews and the legal review are recorded by a person.
-- Run: core/tests/run.sh stacks/governance/tests/policy.test.sql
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
insert into board_meetings (id, kind, meeting_date, starts_at, place, status, version) values ('aa000000-0000-0000-0000-000000000001', 'Regular', current_date - 3, '18:00', 'Board room', 'Posted', 1);
insert into agenda_sections (id, meeting, kind, title, position) values ('ab000000-0000-0000-0000-000000000001', 'aa000000-0000-0000-0000-000000000001', 'action', 'Action items', 4);
insert into board_members (name, office) values ('Ana Ruiz', 'President'), ('Ben Cole', 'Vice President'), ('Cy Dunn', 'Secretary');
select id as ana from board_members where name = 'Ana Ruiz' \gset
select id as ben from board_members where name = 'Ben Cole' \gset
select array_agg(id) as present, jsonb_agg(jsonb_build_object('member', id, 'vote', 'Aye')) as votes from board_members \gset

set role authenticated;
-- ===== filing what the Board already adopted =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(file_policy('CH', 'Local', 'Purchasing and acquisition', 'The Board delegates purchases under the threshold.', current_date - 400)), 'A Clerk cannot file a policy');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(file_policy('CH', 'Guideline', 'Purchasing and acquisition')), 'A policy is Legal, Local, Regulation or Exhibit');
select t_ok(not t_allowed(file_policy('CH', 'Local', 'Purchasing and acquisition', 'Text.', current_date + 5)), 'A filed policy is not dated in the future');
select file_policy('ch', 'local', 'Purchasing and acquisition', 'The Board delegates purchases under the threshold.' || E'\n' || 'Purchases above it come to the Board.', current_date - 400, 12) as r \gset
select t_ok(t_allowed(:'r'::jsonb), 'A Specialist files an adopted policy');
select (:'r'::jsonb ->> 'id') as pol \gset
select t_ok(file_policy('CH', 'Local', 'Purchasing, again', 'Different text.') ->> 'reason' like '%already on file%', 'Filing the same code again does not replace the adopted text');
select t_ok(t_allowed(file_policy('CH', 'Legal', 'Purchasing and acquisition')), 'The same code can exist as another type, and without text');
select t_ok(save_policy(:'pol', '{"body": "New text"}') ->> 'reason' like '%not edited%', 'The text cannot be changed through the policy record');
select t_ok(t_allowed(save_policy(:'pol', '{"department": "Purchasing"}')), 'The owner and the review cycle can');
reset role;
select t_ok((select next_review_on < current_date and code = 'CH' and kind = 'Local' from board_policies where id = :'pol'), 'The next review is the adoption date plus the policy''s cycle, so this one is overdue');
do $$ begin
  begin update policy_versions set body = 'Tampered'; exception when others then perform set_config('t.fixed', 'yes', false); end;
end $$;
select t_ok(current_setting('t.fixed', true) = 'yes' and not exists (select 1 from policy_versions where body = 'Tampered'), 'An adopted version cannot be rewritten, even by a direct write');
set role authenticated;

-- ===== a review that finds no change =====
select t_ok(not t_allowed(record_policy_review(:'pol', '')), 'A review needs who did it and what they found');
select t_ok(t_allowed(record_policy_review(:'pol', 'Purchasing director read it; no change needed.')), 'A review is recorded');
reset role;
select t_ok((select next_review_on > current_date + 300 and last_reviewed_on = current_date from board_policies where id = :'pol'), 'The next review moves out by the cycle');
set role authenticated;

-- ===== a revision =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(save_policy_revision(null, jsonb_build_object('policy', :'pol', 'proposed_body', 'New text for the policy.'))), 'A revision needs a reason');
select save_policy_revision(null, jsonb_build_object('policy', :'pol', 'proposed_body', 'The Board delegates purchases under the threshold.' || E'\n' || 'Purchases at or above it come to the Board.',
  'reason', 'Clarify what happens exactly at the threshold.', 'origin', 'Model policy update', 'origin_note', 'Update 99')) as r \gset
select t_ok(t_allowed(:'r'::jsonb), 'A Clerk drafts a revision');
select (:'r'::jsonb ->> 'id') as rev \gset
select t_ok(save_policy_revision(null, jsonb_build_object('policy', :'pol', 'proposed_body', 'Another proposal entirely.', 'reason', 'A second idea.')) ->> 'reason' like '%already has a revision%', 'One revision at a time per policy');
reset role;
select t_ok((select body like '%above it come%' from policy_versions where policy = :'pol' and status = 'In force'), 'Drafting a revision leaves the adopted text as it was');
set role authenticated;
select t_ok(move_policy_revision(:'rev', 'Ready for the Board') ->> 'reason' like '%legal review%', 'The district requires a recorded legal review first');
select t_ok(t_allowed(move_policy_revision(:'rev', 'Legal review')), 'It goes to legal review');
select t_ok(not t_allowed(save_policy_revision(:'rev', '{"proposed_body": "Changed after sending it."}')), 'Text under review is not edited');
select t_ok(not t_allowed(move_policy_revision(:'rev', 'Ready for the Board', 'Counsel reviewed; no concerns.')), 'A Clerk cannot record the legal review');
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok(not t_allowed(move_policy_revision(:'rev', 'Ready for the Board', '')), 'The legal review says who reviewed it and what they concluded');
select t_ok(t_allowed(move_policy_revision(:'rev', 'Ready for the Board', 'Counsel reviewed; no concerns.')), 'A Manager who did not draft it records the legal review');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(send_revision_to_board(:'rev')), 'A Clerk cannot send it to the Board');
select set_config('request.jwt.claim.sub', :'SAM', false);
select send_revision_to_board(:'rev') as r \gset
select t_ok(t_allowed(:'r'::jsonb), 'A Specialist sends it to the Board');
select (:'r'::jsonb ->> 'item') as item \gset
reset role;
select t_ok((select meeting is null and action_type = 'approval' and source_kind = 'policy_revision' and legal_reviewed_at is not null and title like 'Proposed revision to policy CH (LOCAL)%' from agenda_items where id = :'item'),
            'It is an item for approval, on no agenda, carrying the legal review');
select t_ok((select status = 'With the Board' from policy_revisions where id = :'rev'), 'The revision is with the Board');

-- a person places it; the meeting is held; the Board tables it, then adopts it
update agenda_items set meeting = 'aa000000-0000-0000-0000-000000000001', section = 'ab000000-0000-0000-0000-000000000001', position = 1, status = 'Ready' where id = :'item';
set role authenticated;
select t_ok(t_allowed(hold_meeting('aa000000-0000-0000-0000-000000000001', :'present')), 'The meeting is held');
select t_ok(move_policy_revision(:'rev', 'Withdrawn', 'Changed our minds.') ->> 'reason' like '%posted agenda%', 'A revision on a posted agenda is not withdrawn behind the Board');
select record_motion('aa000000-0000-0000-0000-000000000001', :'item', 'Table the revision.', :'ana', :'ben', :'votes', 'Tabled') ->> 'id' as tabled \gset
reset role;
select id as tabled from board_motions where motion = 'Table the revision.' \gset
set role authenticated;
select t_ok(record_policy_action(:'rev', :'tabled') ->> 'reason' like '%tabled%', 'A tabled motion adopts nothing');
select t_ok(t_allowed(record_motion('aa000000-0000-0000-0000-000000000001', :'item', 'Adopt the revision to policy CH (LOCAL).', :'ana', :'ben', :'votes', 'Carried')), 'The Board adopts it');
reset role;
select id as carried from board_motions where motion like 'Adopt the revision%' \gset
insert into agenda_items (id, title, action_type, meeting, section, position, status) values ('ac000000-0000-0000-0000-000000000009', 'Something else', 'approval', 'aa000000-0000-0000-0000-000000000001', 'ab000000-0000-0000-0000-000000000001', 2, 'Ready');
set role authenticated;
select t_ok(t_allowed(record_motion('aa000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000009', 'Approve something else.', :'ana', :'ben', :'votes', 'Carried')), 'Another motion carries on another item');
reset role;
select id as other from board_motions where motion = 'Approve something else.' \gset
set role authenticated;
select t_ok(record_policy_action(:'rev', :'other') ->> 'reason' like '%this revision''s agenda item%', 'A motion on some other item does not adopt a policy');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(record_policy_action(:'rev', :'carried')), 'The drafter does not record the Board''s action on their own revision');
select set_config('request.jwt.claim.sub', :'SAM', false);
select record_policy_action(:'rev', :'carried') as r \gset
select t_ok(t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'version')::int = 2, 'Recording the carried motion files version 2');
reset role;
select t_ok((select count(*) = 2 and count(*) filter (where status = 'In force') = 1 from policy_versions where policy = :'pol'), 'Both versions are on file; one is in force');
select t_ok((select body like '%above it come%' and status = 'Superseded' from policy_versions where policy = :'pol' and version_no = 1), 'Version 1 still reads as the Board adopted it');
select t_ok((select body like '%at or above it%' and adopted_on = current_date - 3 and adopted_motion = :'carried' and source_note = 'Model policy update: Update 99' from policy_versions where policy = :'pol' and version_no = 2),
            'Version 2 is the proposed text, dated the meeting, tied to the motion');
select t_ok((select status = 'Adopted' and resulting_version is not null from policy_revisions where id = :'rev'), 'The revision is closed as adopted');
select t_ok(exists (select 1 from events where name = 'governance.policy.adopted' and payload ->> 'code' = 'CH' and (payload ->> 'version')::int = 2), 'The adoption is announced');
set role authenticated;
select t_ok(not t_allowed(record_policy_action(:'rev', :'carried')), 'It cannot be adopted twice');

-- ===== a failed motion leaves the policy alone; search; the screens =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select save_policy_revision(null, jsonb_build_object('policy', :'pol', 'proposed_body', 'Everything comes to the Board, whatever the amount.', 'reason', 'A trustee asked for it.', 'origin', 'Board directive')) ->> 'id' as rev2 \gset
select t_ok(t_allowed(move_policy_revision(:'rev2', 'Legal review')), 'A second revision, after the first closed');
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok(t_allowed(move_policy_revision(:'rev2', 'Ready for the Board', 'Counsel reviewed.')) and t_allowed(move_policy_revision(:'rev2', 'Draft')), 'Reviewed, then returned to draft');
reset role;
select t_ok((select legal_reviewed_at is null and status = 'Draft' from policy_revisions where id = :'rev2'), 'Returning to draft clears the legal review');
set role authenticated;
select t_ok(t_allowed(move_policy_revision(:'rev2', 'Withdrawn', 'The trustee withdrew the request.')), 'A draft is withdrawn with a reason');
reset role;
select t_ok((select count(*) = 2 from policy_revisions where policy = :'pol'), 'A withdrawn revision stays on file');
set role authenticated;
select governance_policies(null) as l \gset
select t_ok((:'l'::jsonb #>> '{counts,in_force}')::int = 2 and (:'l'::jsonb #>> '{counts,no_text}')::int = 1 and (:'l'::jsonb #>> '{counts,revisions}')::int = 0, 'The list counts policies in force, those with no text, and open revisions');
select t_ok(jsonb_array_length(governance_policies('at or above') -> 'policies') = 1 and governance_policies('at or above') #>> '{policies,0,found_in}' = 'text', 'Search reads the adopted text');
select t_ok(jsonb_array_length(governance_policies('purchases above') -> 'policies') = 0, 'Search does not find superseded text');
select governance_policy(:'pol') as d \gset
select t_ok(jsonb_array_length(:'d'::jsonb -> 'versions') = 2 and jsonb_array_length(:'d'::jsonb -> 'revisions') = 2 and :'d'::jsonb #>> '{revisions,1,base_body}' like '%above it come%', 'The policy page has every version and each revision with the text it was drafted against');
select t_ok((governance_command_center() #>> '{policies,in_force}')::int = 2, 'The command center counts policies');
reset role;
update board_policies set next_review_on = current_date - 10 where id = :'pol';
set role authenticated;
select t_ok(exists (select 1 from jsonb_array_elements(governance_command_center() -> 'attention') x where x ->> 'kind' = 'Policy' and x ->> 'title' like 'Policy CH (LOCAL) was due for review%'), 'An overdue review is on the attention list');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000ff', false);
select t_ok(governance_policies(null) is null and governance_policy(:'pol') is null, 'Someone outside Board Services reads nothing');
reset role;
