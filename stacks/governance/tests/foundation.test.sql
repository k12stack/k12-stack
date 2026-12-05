-- Board and Governance, phase 1 (0167): requirements, meetings, agenda items and readiness, the pipeline from other
-- stacks' events, publishing by a person, the posting deadline, obligations.
-- Run: core/tests/run.sh stacks/governance/tests/foundation.test.sql
-- fixture: none
\set BEA '00000000-0000-0000-0000-0000000000b1'
\set SAM '00000000-0000-0000-0000-0000000000b2'
\set CLK '00000000-0000-0000-0000-0000000000b3'
\set SUP '00000000-0000-0000-0000-0000000000b5'
\set RAY '00000000-0000-0000-0000-000000000014'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'BEA'), (:'SAM'), (:'CLK'), (:'SUP');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'BEA', :'BEA', 'Bea Marsh', 'Board Secretary', 3, 'bea@district.example'), (:'SAM', :'SAM', 'Sam Poole', 'Board Services Specialist', 2, 'sam@district.example'),
  (:'CLK', :'CLK', 'Cleo Park', 'Board Services Clerk', 1, 'cleo@district.example'), (:'SUP', :'SUP', 'Dr. Lena Ortiz', 'Superintendent', 5, 'lena@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('board_services', 'Board Services and Governance', 'department', 'supt', :'BEA');
insert into role_assignments (person_id, department_id, role) values (:'BEA', 'board_services', 'Manager'), (:'SAM', 'board_services', 'Specialist'), (:'CLK', 'board_services', 'Clerk');
update authority_rules set department = 'board_services' where action like 'governance.%' and action not like 'governance.hold%' and action not like 'governance.disposition%' and role_min is not null;
update settings set value = '50000' where key = 'board_threshold';
-- a Thursday at least two weeks out, so the posting arithmetic does not depend on today
select (current_date + 14 + ((4 - extract(isodow from current_date + 14)::int + 7) % 7))::date as thu \gset

select t_ok((select status from stack_catalog where app_id = 'governance') = 'live', 'The Board and Governance Stack is live in the catalog');
select t_ok((select count(*) from governance_requirements where status = 'VERIFIED') = 14 and not exists (select 1 from governance_requirements where status = 'VERIFIED' and (authority is null or source_url is null or last_reviewed is null)),
            'Fourteen requirements are verified, each with its citation, its source and the date it was read');
select t_ok((select count(*) from governance_requirements where status <> 'VERIFIED') = 12 and not exists (select 1 from governance_requirements where status <> 'VERIFIED' and (authority is not null or note not like 'UNVERIFIED%')),
            'Twelve more are listed for legal review, with no citation and no period');
do $$ begin
  begin insert into governance_requirements (key, title, kind, status, requires, recurrence) values ('x', 'x', 'legal requirement', 'VERIFIED', 'x', 'yearly'); raise exception 'FAIL - a verified rule without a source was accepted';
  exception when check_violation then null; end;
end $$;

-- ===== the posting deadline (551.043(a)) =====
select t_ok(_gov_post_by(:'thu') = :'thu'::date - 6, 'For a Thursday meeting the three business days are Monday to Wednesday, so the notice goes up by the Friday before');
insert into governance_non_business_days (day, label) values (:'thu'::date - 3, 'District holiday');
select t_ok(_gov_post_by(:'thu') = :'thu'::date - 7, 'A day the district enters as not a business day pushes the deadline a day earlier');
delete from governance_non_business_days;

set role authenticated;
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(governance_command_center() is null and not t_allowed(save_agenda_item(null, '{"title":"Sneaky item"}')), 'Someone outside Board Services cannot see or draft');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(save_board_meeting(null, 'Regular', :'thu')), 'A Clerk cannot plan a meeting');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(save_board_meeting(null, 'Emergency', :'thu')), 'An emergency meeting needs the emergency stated');
select save_board_meeting(null, 'Regular', :'thu', '18:00', 'Board room') ->> 'id' as mtg \gset
select t_ok(:'mtg' is not null and jsonb_array_length(governance_agendas(:'mtg') -> 'meeting' -> 'sections') = 7, 'The Specialist plans a regular meeting; it opens with the usual sections, public comment among them');

-- ===== an item, and what makes it ready =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select save_agenda_item(null, '{"title":"Custodial supplies contract renewal","action_type":"approval","amount":"182000"}') as r \gset
select (:'r'::jsonb ->> 'id') as it \gset
select t_ok((:'r'::jsonb -> 'readiness' ->> 'score')::int < 50 and :'r'::jsonb -> 'readiness' -> 'missing' ?& array['Add a short summary', 'Name the funding source', 'Document the procurement method', 'Attach the supporting documents', 'Awaiting executive review', 'Assign it to a meeting'],
            'A bare item is not ready, and the check names each thing that is missing');
select t_ok(not t_allowed(mark_item_ready(:'it')) and mark_item_ready(:'it') ->> 'reason' like 'Not ready yet:%', 'It cannot be marked ready');
select t_ok(not t_allowed(save_agenda_item(:'it', '{"amount":"lots"}')), 'An amount must be a number');
select t_ok(t_allowed(save_agenda_item(:'it', '{"summary":"Renew the custodial supplies contract for one year.","recommendation":"Approve the renewal as presented.","funding_source":"General fund, maintenance","procurement_method":"Cooperative contract","department":"Maintenance","needs_legal_review":true}')), 'The Clerk fills it in and flags it for legal review');
reset role;
insert into documents (id, title, kind, sha256, storage_path) values ('d0000000-0000-0000-0000-00000000a001', 'Renewal quote', 'board_item', repeat('ab', 32), 'x/q.pdf');
set role authenticated;
select t_ok(t_allowed(attach_item_document(:'it', 'd0000000-0000-0000-0000-00000000a001')), 'A document is attached');
select t_ok(not t_allowed(place_agenda_item(:'it', :'mtg')), 'A Clerk cannot place it on an agenda');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(place_agenda_item(:'it', :'mtg') ->> 'section' = 'Action items', 'The Specialist places it; an approval item goes to Action items');
select t_ok((select i -> 'readiness' -> 'missing' = '["Awaiting legal review", "Awaiting executive review"]'::jsonb from jsonb_array_elements(governance_agendas(:'mtg') -> 'meeting' -> 'sections') s, jsonb_array_elements(s -> 'items') i),
            'Two things remain: legal review and executive review');
select t_ok(not t_allowed(record_item_review(:'it', 'legal', 'Looks fine')), 'A Specialist cannot record a legal review');
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok(not t_allowed(record_item_review(:'it', 'legal', '')) and t_allowed(record_item_review(:'it', 'legal', 'Reviewed by district counsel on file; no changes.')), 'The Manager records the legal review, with who reviewed it and what they concluded');
select t_ok(not t_allowed(record_item_review(:'it', 'executive')), 'The Manager cannot record executive review');
select set_config('request.jwt.claim.sub', :'SUP', false);
select t_ok(t_allowed(record_item_review(:'it', 'executive')), 'The Superintendent records executive review');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(t_allowed(mark_item_ready(:'it')), 'Now it is ready');
select save_agenda_item(:'it', '{"amount":"196000"}') \g /dev/null
select t_ok((select i ->> 'status' = 'In preparation' and not (i ->> 'exec_reviewed')::boolean and not (i ->> 'legal_reviewed')::boolean from jsonb_array_elements(governance_agendas(:'mtg') -> 'meeting' -> 'sections') s, jsonb_array_elements(s -> 'items') i),
            'Changing the amount after review clears both reviews: they were of a different item');
select set_config('request.jwt.claim.sub', :'BEA', false); select record_item_review(:'it', 'legal', 'Reviewed again at the new amount.') \g /dev/null
select set_config('request.jwt.claim.sub', :'SUP', false); select record_item_review(:'it', 'executive') \g /dev/null
select set_config('request.jwt.claim.sub', :'CLK', false); select mark_item_ready(:'it') \g /dev/null

-- ===== the pipeline: other stacks' events =====
reset role;
select _publish('capital.change_order.submitted', '{"change_order":"CO-7","project":"P-12","amount":88000,"status":"Needs board approval"}', null) \g /dev/null
select _publish('capital.change_order.submitted', '{"change_order":"CO-8","project":"P-12","amount":4000,"status":"Pending approval"}', null) \g /dev/null
select _publish('procurement.solicitation.awarded', '{"solicitation":"SOL-3","vendor":"V-ACME","amount":240000}', null) \g /dev/null
select _publish('procurement.solicitation.awarded', '{"solicitation":"SOL-4","vendor":"V-ACME","amount":12000}', null) \g /dev/null
select _publish('procurement.requisition.submitted', '{"requisition":"REQ-900","status":"Pending approval","amount":61000}', null) \g /dev/null
select _publish('procurement.requisition.submitted', '{"requisition":"REQ-901","status":"Pending approval","amount":900}', null) \g /dev/null
select _publish('procurement.requisition.submitted', '{"requisition":"REQ-900","status":"Pending approval","amount":61000}', null) \g /dev/null
select t_ok((select count(*) from agenda_items where status = 'Proposed') = 3 and (select array_agg(source_ref order by source_ref) from agenda_items where status = 'Proposed') = '{CO-7,REQ-900,SOL-3}',
            'Three of seven events propose a Board item: the change order Capital marked for the Board, and the award and the purchase at or above the threshold. The same event twice proposes once.');
select t_ok((select bool_and(meeting is null and basis is not null and source_event is not null) from agenda_items where status = 'Proposed'), 'Each is on no agenda, says why it was proposed, and links to the event that caused it');
select t_ok((select count(*) from event_inbox where stack = 'governance' and status = 'Failed') = 0 and exists (select 1 from events where name = 'governance.item.proposed'), 'The handlers ran cleanly and announced each proposal');
set role authenticated;
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(jsonb_array_length(governance_command_center() -> 'pipeline') = 3 and (governance_command_center() -> 'next_meeting' ->> 'items')::int = 1 and (governance_command_center() -> 'next_meeting' ->> 'ready')::int = 1,
            'The command center shows three items in the pipeline and one ready item on the next meeting');
select t_ok(not t_allowed(withdraw_agenda_item((select (p ->> 'id')::uuid from jsonb_array_elements(governance_command_center() -> 'pipeline') p where p ->> 'source_ref' = 'REQ-900'), ''))
        and t_allowed(withdraw_agenda_item((select (p ->> 'id')::uuid from jsonb_array_elements(governance_command_center() -> 'pipeline') p where p ->> 'source_ref' = 'REQ-900'), 'Covered by the award under SOL-3.')),
            'A person decides a proposed item does not need the Board, and says why');
select place_agenda_item((select (p ->> 'id')::uuid from jsonb_array_elements(governance_command_center() -> 'pipeline') p where p ->> 'source_ref' = 'CO-7'), :'mtg') \g /dev/null

-- ===== closed sections =====
select save_agenda_section(:'mtg', 'closed', 'Closed session') ->> 'id' as closed \gset
select set_config('request.jwt.claim.sub', :'CLK', false);
select save_agenda_item(null, '{"title":"Superintendent contract discussion","action_type":"closed","summary":"Discussion.","department":"Board Services"}') ->> 'id' as cit \gset
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(t_allowed(place_agenda_item(:'cit', :'mtg', :'closed')), 'A discussion can be placed in a closed section');
select t_ok(not t_allowed(place_agenda_item(:'it', :'mtg', :'closed')) and place_agenda_item(:'it', :'mtg', :'closed') ->> 'reason' like '%551.102%', 'An item asking for a vote cannot: final action is taken in open meeting');

-- ===== publishing =====
select t_ok(not t_allowed(publish_agenda(:'mtg')), 'A Specialist cannot publish');
select set_config('request.jwt.claim.sub', :'BEA', false);
select publish_agenda(:'mtg') as p \gset
select t_ok(not t_allowed(:'p'::jsonb) and jsonb_array_length(:'p'::jsonb -> 'blockers') = 2
        and :'p'::jsonb -> 'blockers' ->> 0 like '"Change order CO-7 on project P-12" is not ready:%' and :'p'::jsonb -> 'blockers' ->> 1 like 'Closed section "Closed session" does not name%551.101%',
            'Publishing is refused with what stands in the way: an item that is not ready, and a closed section that names no section');
select set_config('request.jwt.claim.sub', :'SAM', false);
select place_agenda_item((select (i ->> 'id')::uuid from jsonb_array_elements(governance_agendas(:'mtg') -> 'meeting' -> 'sections') s, jsonb_array_elements(s -> 'items') i where i ->> 'source_ref' = 'CO-7'), null) \g /dev/null
select t_ok(t_allowed(save_agenda_section(:'mtg', 'closed', 'Closed session', '551.074', :'closed')), 'A person names the section the closed session is held under; K12 Stack does not choose it');
select set_config('request.jwt.claim.sub', :'BEA', false);
select publish_agenda(:'mtg', 'Regular meeting agenda') as p \gset
select t_ok(t_allowed(:'p'::jsonb) and (:'p'::jsonb ->> 'version')::int = 1, 'The Manager publishes version 1');
select t_ok((select v ->> 'body' like '%Custodial supplies contract renewal%' and v ->> 'body' like '%closed under 551.074%' and v ->> 'body' like '%Approve the renewal as presented.%' and v ->> 'by' = 'Bea Marsh'
               from jsonb_array_elements(governance_agendas(:'mtg') -> 'meeting' -> 'versions') v), 'The version is kept as it read, with who published it');
select set_config('request.jwt.claim.sub', :'CLK', false);
select t_ok(not t_allowed(save_agenda_item(:'it', '{"title":"A different title entirely"}')), 'A posted agenda''s items cannot be edited');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(place_agenda_item(:'it', null)) and not t_allowed(save_board_meeting(:'mtg', 'Regular', :'thu'::date + 1, '18:00', 'Board room')), 'Nor moved, nor the meeting''s date changed');
select confirm_posting(:'mtg', 'bulletin') \g /dev/null
select t_ok((governance_agendas(:'mtg') -> 'meeting' ->> 'bulletin_posted_at') is not null and (governance_agendas(:'mtg') -> 'meeting' ->> 'website_posted_at') is null,
            'A person confirms the notice is on the bulletin board; the website is still to do');
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok(not t_allowed(reopen_agenda(:'mtg', '')) and t_allowed(reopen_agenda(:'mtg', 'Adding a late item before the deadline.')), 'Reopening needs a reason');
select t_ok((governance_agendas(:'mtg') -> 'meeting' ->> 'bulletin_posted_at') is null and jsonb_array_length(governance_agendas(:'mtg') -> 'meeting' -> 'versions') = 1,
            'It keeps version 1 on the record and clears the posting confirmations');
select publish_agenda(:'mtg') \g /dev/null
select t_ok((governance_agendas(:'mtg') -> 'meeting' ->> 'version')::int = 2 and governance_agendas(:'mtg') -> 'meeting' ->> 'status' = 'Posted', 'Published again as version 2');

-- past the deadline
select set_config('request.jwt.claim.sub', :'SAM', false);
select save_board_meeting(null, 'Special', current_date + 1, '17:00', 'Board room') ->> 'id' as late \gset
select set_config('request.jwt.claim.sub', :'CLK', false);
select save_agenda_item(null, '{"title":"Budget workshop update","action_type":"information","summary":"Update.","department":"Finance"}') ->> 'id' as inf \gset
select set_config('request.jwt.claim.sub', :'SAM', false); select place_agenda_item(:'inf', :'late') \g /dev/null
select set_config('request.jwt.claim.sub', :'BEA', false);
select t_ok(not t_allowed(publish_agenda(:'late')) and publish_agenda(:'late') -> 'blockers' ->> 0 like 'It is past %three business days%551.043%', 'A meeting tomorrow cannot be published: the three business days have passed');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'governance.agenda.publish' and outcome = 'Denied'), 'The refusal is logged');
set role authenticated;

-- ===== obligations =====
select set_config('request.jwt.claim.sub', :'CLK', false);
select save_obligation(null, jsonb_build_object('title', 'Investment policy review', 'category', 'Finance', 'requirement', 'tx.unread.investment_policy', 'due_on', current_date + 20, 'repeats_months', 12)) ->> 'id' as ob \gset
select t_ok(:'ob' is not null and (select o ->> 'requirement_status' = 'LEGAL REVIEW REQUIRED' and o -> 'authority' = 'null'::jsonb from jsonb_array_elements(governance_calendar() -> 'obligations') o),
            'An obligation from an unread requirement carries the district''s own date, no citation, and says it needs legal review');
select t_ok(exists (select 1 from jsonb_array_elements(governance_command_center() -> 'attention') a where a ->> 'kind' = 'No owner' and a ->> 'title' = 'Investment policy review has no owner'), 'With no owner it is on the attention list');
select save_obligation(:'ob', jsonb_build_object('responsible', :'BEA', 'status', 'Done')) \g /dev/null
select t_ok((select count(*) from jsonb_array_elements(governance_calendar() -> 'obligations') o where o ->> 'title' = 'Investment policy review') = 2
        and exists (select 1 from jsonb_array_elements(governance_calendar() -> 'obligations') o where o ->> 'status' = 'Planned' and (o ->> 'due_on')::date = (current_date + 20 + interval '12 months')::date),
            'Done, it plans itself again a year on, with the same owner');
select t_ok(not t_allowed(save_obligation(null, '{"title":"x","requirement":"no.such.rule"}')), 'An obligation cannot cite a requirement that is not in the register');
do $$ begin
  begin perform 1 from agenda_items; raise exception 'FAIL - the browser read agenda_items'; exception when insufficient_privilege then null; end;
  begin perform _gov_propose(null, 'x', 'y', 't', 'approval', 'd', 1, 'b', 'r'); raise exception 'FAIL - the browser proposed an item directly'; exception when insufficient_privilege then null; end;
  begin insert into governance_requirements (key, title, kind, status, requires, recurrence) values ('y', 'y', 'legal requirement', 'UNVERIFIED', 'y', 'yearly'); raise exception 'FAIL - the browser wrote a requirement'; exception when insufficient_privilege then null; end;
end $$;
reset role;
select t_ok(not exists (select 1 from pg_proc p join pg_depend d on d.objid = p.oid where p.proname = 'publish_agenda' and false) and not exists (select 1 from subscriptions where handler = 'publish_agenda')
        and not exists (select 1 from cron.job where command ilike '%publish_agenda%'), 'Nothing but a person calls publish: no event handler and no scheduled job');
