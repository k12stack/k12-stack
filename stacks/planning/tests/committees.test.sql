-- Planning and Funding Stack, phase 4a (0220): district-level and campus-level committees, their meetings, and what
-- the roster and meetings show beside Educ. Code 11.251(b) to (e), 11.252(e) and 11.253(e), (g).
-- Run: core/tests/run.sh stacks/planning/tests/committees.test.sql
\set DIR '00000000-0000-0000-0000-0000000000f1'
\set SPC '00000000-0000-0000-0000-0000000000f2'
\set PRN '00000000-0000-0000-0000-0000000000f3'
\set TCH '00000000-0000-0000-0000-0000000000f4'
\set TC2 '00000000-0000-0000-0000-0000000000f5'
\set TC3 '00000000-0000-0000-0000-0000000000f6'
\set CNS '00000000-0000-0000-0000-0000000000f7'
\set RAY '00000000-0000-0000-0000-000000000014'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'TC2'), (:'TC3'), (:'CNS');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dora Quill', 'Director of Planning and Accountability', 3, 'dora@district.example'),
  (:'SPC', :'SPC', 'Sol Pace', 'Planning Specialist', 2, 'sol@district.example'),
  (:'PRN', :'PRN', 'Pat Rivers', 'Principal', 2, 'pat@district.example'),
  (:'TCH', :'TCH', 'Tam Cho', 'Teacher', 1, 'tam@district.example'),
  (:'TC2', :'TC2', 'Uma Diaz', 'Teacher', 1, 'uma@district.example'),
  (:'TC3', :'TC3', 'Vic Stone', 'Special Education Teacher', 1, 'vic@district.example'),
  (:'CNS', :'CNS', 'Wes Hart', 'Counselor', 1, 'wes@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values
  ('improvement_planning', 'Planning and Accountability', 'department', 'cfo', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN'), ('campus_u', 'Other Elementary', 'campus', 'supt', null);
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'improvement_planning', 'Director'), (:'SPC', 'improvement_planning', 'Specialist');
update authority_rules set department = 'improvement_planning' where action like 'planning.%' and role_min is not null;
update settings set value = '"America/Chicago"' where key = 'district_timezone';
select (now() at time zone 'America/Chicago')::date as today \gset

set role authenticated;
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(not t_allowed(pf_save_committee(null, 'Campus', 'campus_t', '2026-27')), 'A teacher cannot set up a committee');
select set_config('request.jwt.claim.sub', :'PRN', false);
select t_ok(not t_allowed(pf_save_committee(null, 'District', null, '2026-27')) and not t_allowed(pf_save_committee(null, 'Campus', 'campus_u', '2026-27')),
            'A principal cannot set up the district-level committee or another campus''s');
select pf_save_committee(null, 'Campus', 'campus_t', '2026-27') ->> 'id' as c \gset
select t_ok(:'c' is not null and (pf_committee(:'c') ->> 'name') = 'Test Elementary campus-level committee', 'A principal sets up the committee for the campus they lead');
select t_ok(not t_allowed(pf_save_committee(null, 'Campus', 'campus_t', '2026-27')), 'One committee per campus per year');
select t_ok((select count(*) from jsonb_array_elements(pf_committee(:'c') -> 'checks') k where k ->> 'ok' = 'true') = 2
            and (pf_committee(:'c') -> 'checks' -> 0 ->> 'ok') = 'false', 'An empty roster shows what is missing and passes nothing it cannot see');

-- the roster
select t_ok(not t_allowed(pf_save_committee_member(:'c', null, '{"seat":"Classroom teacher","member_name":"Someone"}')), 'A professional staff seat is held by a staff member');
select t_ok(not t_allowed(pf_save_committee_member(:'c', null, '{"seat":"Chair","member_name":"Someone"}')), 'A seat comes from the list');
select t_ok(t_allowed(pf_save_committee_member(:'c', null, jsonb_build_object('seat', 'Classroom teacher', 'person', :'TCH', 'elected', true)))
        and t_allowed(pf_save_committee_member(:'c', null, jsonb_build_object('seat', 'Campus professional staff', 'person', :'CNS', 'elected', true))), 'A teacher and a counselor are seated as elected');
select t_ok((pf_committee(:'c') -> 'checks' -> 1 ->> 'ok') = 'false' and (pf_committee(:'c') -> 'checks' -> 1 ->> 'text') like '1 of the 2 elected%two-thirds%',
            'One teacher of two elected staff is under two-thirds, and the check says so with its subsection');
select t_ok(t_allowed(pf_save_committee_member(:'c', null, jsonb_build_object('seat', 'Classroom teacher', 'person', :'TC2', 'elected', true))), 'A second teacher is elected');
select t_ok((pf_committee(:'c') -> 'checks' -> 1 ->> 'ok') = 'true', 'Two teachers of three elected staff meets two-thirds');
select t_ok((pf_committee(:'c') -> 'checks' -> 2 ->> 'ok') = 'false' and (pf_committee(:'c') -> 'checks' -> 3 ->> 'ok') is null,
            'No district-level staff member shows as missing; special education shows as something a person has to look at');
select t_ok(t_allowed(pf_save_committee_member(:'c', null, jsonb_build_object('seat', 'District professional staff', 'person', :'SPC')))
        and t_allowed(pf_save_committee_member(:'c', null, jsonb_build_object('seat', 'Classroom teacher', 'person', :'TC3', 'elected', true, 'special_education', true))), 'District staff and a special education teacher are added');
select t_ok((pf_committee(:'c') -> 'checks' -> 2 ->> 'ok') = 'true' and (pf_committee(:'c') -> 'checks' -> 3 ->> 'ok') = 'true', 'Both now show');
select pf_save_committee_member(:'c', null, jsonb_build_object('seat', 'Parent', 'person', :'RAY')) ->> 'id' as pm \gset
select t_ok((pf_committee(:'c') -> 'checks' -> 4 ->> 'ok') = 'false' and (pf_committee(:'c') -> 'checks' -> 4 ->> 'text') like '%11.251(c)(2)%', 'A parent seat held by a district employee is flagged under 11.251(c)(2)');
select t_ok(t_allowed(pf_end_committee_member(:'pm', 'Is a district employee')) and not t_allowed(pf_end_committee_member(:'pm')), 'The seat is ended, once, and not deleted');
select t_ok(t_allowed(pf_save_committee_member(:'c', null, '{"seat":"Parent","member_name":"Ana Morales"}'))
        and t_allowed(pf_save_committee_member(:'c', null, '{"seat":"Business representative","member_name":"Ben Ortiz, Ortiz Hardware"}')), 'A parent and a business representative are named');
select pf_save_committee_member(:'c', null, '{"seat":"Community member","member_name":"Cy Reed"}') ->> 'id' as cm \gset
select t_ok((pf_committee(:'c') -> 'checks' -> 5 ->> 'ok') is null and (pf_committee(:'c') -> 'checks' -> 0 ->> 'ok') = 'true',
            'All four kinds of member are seated; a community member with residence and age not recorded is something to confirm');
select t_ok(t_allowed(pf_save_committee_member(null, :'cm', '{"seat":"Community member","member_name":"Cy Reed","lives_in_district":false,"adult":true}')), 'Residence is recorded');
select t_ok((pf_committee(:'c') -> 'checks' -> 5 ->> 'ok') = 'false' and (pf_committee(:'c') -> 'checks' -> 5 ->> 'text') like '%11.251(c)(4)%', 'A community member living outside the district is flagged under 11.251(c)(4)');
select t_ok(t_allowed(pf_save_committee_member(null, :'cm', '{"seat":"Community member","member_name":"Cy Reed","lives_in_district":true,"adult":true}')), 'and corrected');
select t_ok((pf_committee(:'c') -> 'checks' -> 5 ->> 'ok') = 'true' and jsonb_array_length(pf_committee(:'c') -> 'members') = 9, 'The roster keeps every seat, ended ones included');

-- meetings (the roster was seated two months ago)
reset role;
update pf_committee_members set starts_on = :'today'::date - 60;
set role authenticated;
select set_config('request.jwt.claim.sub', :'PRN', false);
select pf_save_meeting(:'c', null, jsonb_build_object('held_on', :'today'::date - 3, 'kind', 'Public meeting on performance', 'place', 'Library', 'agenda', 'Campus rating; performance objectives', 'public_notice', 'Posted on the campus website and sent home')) ->> 'id' as m1 \gset
select pf_save_meeting(:'c', null, jsonb_build_object('held_on', :'today'::date + 20, 'kind', 'Regular')) ->> 'id' as m2 \gset
select t_ok(not t_allowed(pf_record_meeting(:'m2', 'Minutes of a meeting that has not happened', '{}')), 'A meeting is not recorded before it is held');
select t_ok(not t_allowed(pf_record_meeting(:'m1', 'Short', '{}')), 'Recording a meeting needs its minutes');
select set_config('request.jwt.claim.sub', :'SPC', false);
select pf_create_plan('Campus', 'campus_t', '2026-27') ->> 'id' as plan \gset
select set_config('request.jwt.claim.sub', :'PRN', false);
select t_ok(t_allowed(pf_record_meeting(:'m1', 'Reviewed the campus rating and the three performance objectives. Staff development portions approved 6-0.',
    array(select (m ->> 'id')::uuid from jsonb_array_elements(pf_committee(:'c') -> 'members') m where m ->> 'ended_on' is null and m ->> 'seat' <> 'Business representative'),
    jsonb_build_array(jsonb_build_object('kind', 'Approved the staff development portions of the plan', 'plan', :'plan', 'detail', '6-0')))), 'The principal records the meeting: who came, the minutes and what the committee did');
select t_ok(not t_allowed(pf_record_meeting(:'m1', 'Changed minutes after the fact', '{}')) and not t_allowed(pf_save_meeting(null, :'m1', jsonb_build_object('held_on', :'today'::date))), 'A recorded meeting is not edited');
select t_ok((pf_committee(:'c') -> 'meetings' -> 1 ->> 'present')::int = 7 and (pf_committee(:'c') -> 'meetings' -> 1 ->> 'expected')::int = 9, 'Attendance is kept for everyone seated on the day, the seat that later ended included: seven of nine');
select t_ok((pf_committee(:'c') -> 'checks' -> 6 ->> 'ok') is null and (pf_committee(:'c') -> 'checks' -> 6 ->> 'text') like '%is not recorded%',
            'The public meeting was held, but without the day the rating arrived the check does not say it came after');
select t_ok(t_allowed(pf_save_committee(:'c', null, null, null, null, :'today'::date - 30)), 'The day the campus rating arrived is recorded');
select t_ok((pf_committee(:'c') -> 'checks' -> 6 ->> 'ok') = 'true' and (pf_committee(:'c') -> 'checks' -> 6 ->> 'text') like '%11.253(g)%' and (pf_committee(:'c') -> 'checks' -> 7 ->> 'ok') = 'true',
            'Now the record shows the public meeting came after the rating, under 11.253(g)');
select t_ok((pf_plan_committee(:'plan') -> 'actions' -> 0 ->> 'kind') like 'Approved the staff development%' and (pf_plan_committee(:'plan') -> 'committee' ->> 'id') = :'c',
            'The plan shows its committee and that the committee approved its staff development portions (11.253(e))');

-- the district-level committee, and who sees what
select set_config('request.jwt.claim.sub', :'SPC', false);
select pf_save_committee(null, 'District', null, '2026-27') ->> 'id' as d \gset
select pf_save_meeting(:'d', null, jsonb_build_object('held_on', :'today'::date - 1)) ->> 'id' as dm \gset
select t_ok(not t_allowed(pf_record_meeting(:'dm', 'Reviewed the district plan and its objectives.', '{}', jsonb_build_array(jsonb_build_object('kind', 'Approved the staff development portions of the plan')))),
            'Approving staff development portions belongs to the campus-level committee');
select t_ok((pf_committee(:'d') -> 'checks' -> 6 ->> 'text') like '%11.252(e)%' and jsonb_array_length(pf_committees_overview() -> 'committees') = 2, 'The district-level committee cites 11.252(e); the office sees both committees');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(jsonb_array_length(pf_committees_overview() -> 'committees') = 1 and (pf_committee(:'c') ->> 'can_keep') = 'false' and pf_committee(:'d') is null
            and not t_allowed(pf_save_committee_member(:'c', null, '{"seat":"Parent","member_name":"Not allowed"}')), 'A member sees their own committee and cannot change it; they do not see another');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(jsonb_array_length(pf_committees_overview() -> 'committees') = 0 and pf_committee(:'c') is null, 'Someone whose seat ended, and who leads nothing, sees no committee');
reset role;
select t_ok(exists (select 1 from events where name = 'planning.committee.met'), 'A recorded meeting is announced');
select t_ok(not has_table_privilege('authenticated', 'pf_committee_members', 'select') and not has_table_privilege('authenticated', 'pf_meetings', 'select'), 'Staff have no direct read on committee tables');
