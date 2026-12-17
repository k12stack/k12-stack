-- fixture: none
-- Safety and Security Stack, phase 4 (0264): emergency operations plans and their annexes, the yearly review that
-- closes its duty, a request from the Texas School Safety Center counted to 30 days, site plans and who received
-- them, security reviews of new space, and the committee's seats, meetings and agenda.
-- Run: core/tests/run.sh stacks/safety/tests/plans.test.sql
\i stacks/safety/tests/safety_fixture.sql

select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?ss_|safety_' and pg_get_functiondef(oid) ~* '\mcompliant\M|\mcompliance\M'),
            'No function says compliant');
select t_ok((select bool_and(not has_table_privilege('authenticated', c.oid, 'select')) from pg_class c
              where c.relkind = 'r' and c.relname in ('ss_plans', 'ss_plan_reviews', 'ss_plan_requests', 'ss_site_plans', 'ss_plan_shares', 'ss_space_reviews',
                                                       'ss_committee_seats', 'ss_meetings', 'ss_meeting_items')),
            'A screen never reads a plan, site plan or committee table');

set role authenticated;
\set WHO :SPC
:as
select ss_build_calendar() \gset cal_
-- ------------------------------------------------------------------ plans
select ss_save_plan(null, null, jsonb_build_object('kind', 'District plan', 'title', 'District multihazard emergency operations plan', 'version', '2026.1',
  'status', 'Adopted', 'adopted_on', current_date - 20, 'adopted_by', 'Board, regular meeting', 'held_at', 'Safety office, binder 1',
  'covers', jsonb_build_object('chain_of_command', true, 'portables', true, 'disabilities', true, 'parent_notification', true, 'psychological_safety', true,
    'substitutes', true, 'srp_terms', true, 'phases', false, 'extracurricular', true))) \gset dp_
select (:'dp_ss_save_plan'::jsonb ->> 'id') as dp \gset
select t_ok(t_allowed(:'dp_ss_save_plan'), 'A safety specialist records the district''s adopted plan');
select t_ok(t_allowed(ss_save_plan(null, null, jsonb_build_object('kind', 'Annex', 'parent', :'dp', 'title', 'Annex R: radio channels', 'restricted', true))),
            'and a restricted annex to it');
select t_ok(t_allowed(ss_save_plan(null, null, jsonb_build_object('kind', 'Annex', 'parent', :'dp', 'title', 'Annex F: severe weather'))),
            'and an open annex');
select t_ok(not t_allowed(ss_save_plan(null, null, jsonb_build_object('kind', 'District plan', 'title', 'X', 'status', 'Adopted')))
            and not t_allowed(ss_save_plan(null, null, jsonb_build_object('kind', 'District plan', 'title', 'A plan with no day', 'status', 'Adopted')))
            and not t_allowed(ss_save_plan(null, null, jsonb_build_object('kind', 'District plan', 'title', 'A restricted plan', 'restricted', true))),
            'A plan needs a title and an adoption day, and only an annex is restricted');
select t_ok((select (p ->> 'missing')::int = 1 and jsonb_array_length(p -> 'annexes') = 2 and (ss_plans() #>> '{stamp,label}') = 'Security confidential'
             from jsonb_array_elements(ss_plans() -> 'plans') p where p ->> 'kind' = 'District plan'),
            'The district''s plan shows the one thing the rules ask for that is not marked covered, its two annexes, and the confidential stamp');

\set WHO :PRIN
:as
select ss_save_plan(null, :'RBE', jsonb_build_object('kind', 'Campus plan', 'title', 'Riverbend campus plan', 'status', 'Adopted', 'adopted_on', current_date - 10)) \gset cp_
select (:'cp_ss_save_plan'::jsonb ->> 'id') as cp \gset
select t_ok(t_allowed(:'cp_ss_save_plan'), 'A principal keeps their own campus''s plan');
select t_ok(not t_allowed(ss_save_plan(null, :'OAK', jsonb_build_object('kind', 'Campus plan', 'title', 'Oak campus plan')))
            and not t_allowed(ss_save_plan(null, null, jsonb_build_object('kind', 'Annex', 'parent', :'dp', 'title', 'A principal''s annex'))),
            'and not another campus''s, nor the district''s');
select t_ok(jsonb_array_length(ss_plans() -> 'plans') = 1 and (ss_plans() #>> '{plans,0,kind}') = 'Campus plan' and ss_plans(:'OAK') is null,
            'A principal sees their own campus''s plan and not the district''s or its restricted annex');
select t_ok(not t_allowed(ss_review_plan(:'dp', current_date, 'No changes')), 'and cannot review the district''s plan');

\set WHO :CLK
:as
select t_ok((select (p ->> 'restricted_hidden')::int = 1 and jsonb_array_length(p -> 'annexes') = 1 from jsonb_array_elements(ss_plans() -> 'plans') p where p ->> 'kind' = 'District plan'),
            'A safety clerk sees the district''s plan with one restricted annex held back, by count');
\set WHO :DIRS
:as
select t_ok(t_allowed(ss_grant(:'CLK', 'Restricted plan annexes', null, 'Keeps the radio annex current for the district', current_date + 200)),
            'The director names the clerk for restricted annexes');
\set WHO :CLK
:as
select t_ok((select jsonb_array_length(p -> 'annexes') = 2 from jsonb_array_elements(ss_plans() -> 'plans') p where p ->> 'kind' = 'District plan'),
            'and the clerk then sees it');

\set WHO :SPC
:as
reset role;
select ss_review_plan(:'dp', current_date - 2, 'Updated the reunification sites') \gset rv_
select t_ok(t_allowed(:'rv_ss_review_plan') and (:'rv_ss_review_plan'::jsonb ->> 'counted')::boolean
            and exists (select 1 from ss_calendar_items where requirement = 'plan.review' and status = 'Done' and source_kind = 'Plan review'),
            'A review of the district''s adopted plan closes this year''s review duty');
set role authenticated;
select t_ok(not t_allowed(ss_review_plan(:'dp', current_date + 3, 'No changes')) and not t_allowed(ss_review_plan(:'dp', current_date, 'x')),
            'A review has a day that has come and says what changed');

-- Adopting a new district plan replaces the last one.
reset role;
select t_allowed(ss_save_plan(null, null, jsonb_build_object('kind', 'District plan', 'title', 'District plan, revised', 'status', 'Adopted', 'adopted_on', current_date))) as np \gset
select t_ok(:'np' and (select status from ss_plans where id = :'dp') = 'Replaced', 'Adopting a new plan marks the last one replaced');
set role authenticated;

-- ------------------------------------------------------------------ the Center's request
select ss_save_plan_request(null, jsonb_build_object('received_on', current_date - 35)) \gset rq_
select (:'rq_ss_save_plan_request'::jsonb ->> 'id') as rq \gset
select t_ok((ss_plans() #>> '{requests,0,state}') = 'Late' and (ss_plans() #>> '{requests,0,escalation}') like '%one month%'
            and (ss_plans() #>> '{requests,0,due_on}')::date = current_date - 5,
            'A request not answered in 30 days shows late, with the Center''s escalation at one month');
select t_ok(not t_allowed(ss_save_plan_request(:'rq', jsonb_build_object('received_on', current_date - 35, 'findings_on', current_date)))
            and not t_allowed(ss_save_plan_request(:'rq', jsonb_build_object('received_on', current_date - 35, 'sent_on', current_date - 40))),
            'What the Center found comes after the plan is sent, and the plan is sent after the request');
select t_ok(t_allowed(ss_save_plan_request(:'rq', jsonb_build_object('received_on', current_date - 35, 'sent_on', current_date - 3, 'findings_on', current_date, 'findings', 2)))
            and (ss_plans() #>> '{requests,0,state}') = 'Corrections due', 'Two findings leave corrections due');
\set WHO :PRIN
:as
select t_ok(ss_plans() -> 'requests' = 'null'::jsonb and not t_allowed(ss_save_plan_request(null, jsonb_build_object('received_on', current_date))),
            'A principal neither sees nor records the Center''s requests');

-- ------------------------------------------------------------------ site plans
select ss_save_site_plan(null, :'RBE', jsonb_build_object('drawn_on', current_date - 30, 'true_north', 'yes', 'door_numbers', 'yes', 'in_main_office', 'yes', 'file_ref', 'Drive: Safety/RBE floor plan')) \gset sp_
select (:'sp_ss_save_site_plan'::jsonb ->> 'id') as sp \gset
select t_ok(t_allowed(:'sp_ss_save_site_plan'), 'A principal records their campus''s site plan');
select t_ok(t_allowed(ss_share_site_plan(:'sp', jsonb_build_object('agency', 'Fire department', 'agency_name', 'County Fire', 'sent_on', current_date - 20, 'walkthrough_on', current_date - 5)))
            and not t_allowed(ss_share_site_plan(:'sp', jsonb_build_object('agency', 'A friend', 'sent_on', current_date)))
            and not t_allowed(ss_share_site_plan(:'sp', jsonb_build_object('agency', 'Law enforcement', 'sent_on', current_date - 40))),
            'Each agency sent the plan is recorded, from the list and not before the plan was drawn');
select t_ok((ss_site_plans(:'RBE') #>> '{plans,0,not_sent}')::jsonb = '["9-1-1 district", "Department of Public Safety", "Law enforcement"]'::jsonb
            and (ss_site_plans(:'RBE') #>> '{stamp,label}') = 'Security confidential' and ss_site_plans(:'OAK') is null,
            'The site plan shows the three main agencies not yet sent it; another campus''s is closed to the principal');
\set WHO :SPC
:as
reset role;
update settings set value = 'false' where key = 'safety_site_plan_storage';
set role authenticated;
reset role;
select t_allowed(ss_save_site_plan(null, :'RBE', jsonb_build_object('drawn_on', current_date, 'note', 'Kept in the main office safe'))) as sp2 \gset
select t_ok(not t_allowed(ss_save_site_plan(null, :'RBE', jsonb_build_object('drawn_on', current_date, 'file_ref', 'Drive: a file')))
            and :'sp2' and (select replaced_on from ss_site_plans where id = :'sp') = current_date,
            'With storage off a file cannot be kept here;
set role authenticated; a new plan replaces the last one');
reset role;
update settings set value = 'true' where key = 'safety_site_plan_storage';
set role authenticated;

-- ------------------------------------------------------------------ space reviews
select t_ok((ss_save_space_review(null, :'RBE', jsonb_build_object('space', 'New wing, rooms 300 to 320', 'kind', 'New', 'occupancy_on', current_date - 3)) ->> 'state') = 'In use without a review'
            and (ss_save_space_review(null, :'OAK', jsonb_build_object('space', 'Renovated gym', 'kind', 'Substantially renovated', 'occupancy_on', current_date + 60,
                  'reviewed_on', current_date - 1, 'reviewed_by', 'District police')) ->> 'state') = 'Certification in Sentinel due',
            'A space students use before its review shows it; a reviewed space after August 1, 2026 waits for its certification');
select t_ok(not t_allowed(ss_save_space_review(null, :'RBE', jsonb_build_object('space', 'A room', 'kind', 'New', 'occupancy_on', current_date, 'certified_on', current_date))),
            'A space is certified after its review');

-- ------------------------------------------------------------------ the committee
select t_ok(not t_allowed(ss_set_committee('[{"seat": "Parent", "holder": "A parent"}]')), 'A specialist does not keep the committee');
\set WHO :MGR
:as
select t_ok(t_allowed(ss_set_committee('[{"seat": "Board president", "holder": "Pat Board"}, {"seat": "Superintendent", "holder": "Sam Super"},
   {"seat": "Parent", "holder": "Alex Parent"}, {"seat": "Law enforcement", "holder": "Chief Ray"}]')), 'The manager names the committee');
select t_ok((ss_committee() -> 'vacant') = '["Second trustee", "Classroom teacher", "Emergency management", "Parent", "Special education administrator"]'::jsonb,
            'and sees the seats the rule asks for that nobody holds, one parent seat still open');
reset role;
select starts_on as bp_start from ss_committee_seats where seat = 'Board president' and ends_on is null \gset
set role authenticated;
reset role;
select t_allowed(ss_set_committee('[{"seat": "Board president", "holder": "Pat Board"}, {"seat": "Superintendent", "holder": "Sam Super"}]')) as sc \gset
select t_ok(:'sc' and (select count(*) from ss_committee_seats where ends_on is null) = 2 and (select count(*) from ss_committee_seats where ends_on is not null) = 2,
            'Naming the committee again ends the seats no longer named and keeps the rest');
set role authenticated;
select t_ok(not t_allowed(ss_save_meeting(null, jsonb_build_object('meets_on', current_date + 10, 'items', '[{"title": "Threat team update", "session": "Closed"}]'::jsonb))),
            'A closed agenda item says on what ground');
select ss_save_meeting(null, jsonb_build_object('meets_on', current_date - 1, 'notice_posted_on', current_date - 5,
  'items', '[{"title": "Audit schedule"}, {"title": "Door access review", "session": "Closed", "closed_basis": "Security devices, as counsel advises"}]'::jsonb)) \gset mt_
select (:'mt_ss_save_meeting'::jsonb ->> 'id') as mt \gset
select t_ok(t_allowed(:'mt_ss_save_meeting') and exists (select 1 from events where name = 'safety.meeting.scheduled' and (payload ->> 'meeting') = :'mt'),
            'Scheduling a meeting publishes that it is scheduled, with its id only');
reset role;
select (ss_close_meeting(:'mt', true, current_date - 1) ->> 'counted')::boolean as held \gset
select t_ok(:'held' and exists (select 1 from ss_calendar_items where requirement = 'committee.meets' and status = 'Done' and source_id = :'mt'),
            'Holding the meeting closes the term''s meeting duty');
set role authenticated;
select t_ok(not t_allowed(ss_close_meeting(:'mt', true, current_date)) and t_allowed(ss_approve_minutes(:'mt', current_date)),
            'A meeting is held once; its minutes are approved after');
\set WHO :TCH
:as
select t_ok(ss_committee() is null and ss_plans() is null and ss_site_plans(:'RBE') is null, 'A teacher sees no plan, site plan or committee');

-- ------------------------------------------------------------------ Today and the superintendent
\set WHO :DIRS
:as
select t_ok((ss_today() #>> '{district_more,plans,requests_open}')::int = 1 and (ss_today() #>> '{district_more,plans,vacant_seats}')::int = 7,
            'The district''s Today shows the open request and the empty seats');
select t_ok((select c #>> '{plans,spaces_open}' from jsonb_array_elements(ss_today() -> 'campuses') c where c ->> 'campus' = :'RBE') = '1',
            'and Riverbend''s space in use without a review');
\set WHO :SUPT
:as
select t_ok(ss_plans() is not null and ss_committee() is not null and ss_site_plans(:'OAK') is not null, 'The superintendent reads every plan, site plan and the committee');
reset role;
select t_ok((select count(*) from ss_access_log where person = :'SUPT' and what in ('Emergency operations plans', 'Safety and security committee', 'Site plans')) = 3,
            'and each read is written down');
set role authenticated;
\set WHO '00000000-0000-0000-0000-000000000009'
:as
select t_ok(ss_plans() is null and ss_committee() is null and ss_site_plans(:'RBE') is null, 'A trustee opens none of it');
