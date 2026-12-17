-- fixture: none
-- Safety and Security Stack, phase 1 (0261): the foundation. Who opens what, each campus's profile, the year's
-- dated duties built from what was read, marking a duty done with what proves it, the named grants, and counsel's
-- questions with the default in effect.
-- Run: core/tests/run.sh stacks/safety/tests/foundation.test.sql
\i stacks/safety/tests/safety_fixture.sql

select t_ok((select status from stack_catalog where app_id = 'safety') = 'live', 'The Safety and Security Stack is live in the catalog');
select t_ok((select bool_and(not has_table_privilege('authenticated', c.oid, 'select')) and count(*) >= 4 from pg_class c
              where c.relkind = 'r' and c.relnamespace = 'public'::regnamespace and c.relname like 'ss\_%' and c.relname not in ('ss_sources', 'ss_requirements', 'ss_retention')),
            'A screen never reads a safety table: every read is a server function');
select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?ss_' and pg_get_functiondef(oid) ~* '\mcompliant\M|\mcompliance\M'),
            'No function says compliant');
select t_ok((select count(*) from settings where category = 'Safety and Security' and owner = 'department:safety') >= 15
            and not exists (select 1 from settings where category = 'Safety and Security' and key ~ '^safety_(threat|retention|confidential|public|committee|police|site|drill_acc|notice)' and basis not like 'Counsel question C%not yet answered%'),
            'Every counsel default is a setting that says counsel has not answered');

-- the school year
select t_ok(_ss_year_start(current_date) <= current_date and _ss_year_start(current_date) > current_date - 50
            and _ss_term(current_date) = 'Fall' and _ss_term(current_date + 130) = 'Spring',
            'The school year and its semesters come from the district''s own settings');
select t_ok((select count(*) from _ss_periods(_ss_year_start(current_date))) = 6
            and (select bool_and(ends_on >= starts_on) from _ss_periods(_ss_year_start(current_date)))
            and (select max(ends_on) from _ss_periods(_ss_year_start(current_date))) = (_ss_year_start(current_date) + interval '1 year')::date - 1,
            'A year''s periods never run past the year');

set role authenticated;
-- ------------------------------------------------------------------ who opens what
\set WHO :TCH
:as
select t_ok(ss_today() is null and ss_calendar() is null and ss_campuses() is null and ss_rules() is null and ss_counsel() is null and ss_grants() is null,
            'A teacher opens nothing in Safety and Security');
select t_ok(not t_allowed(ss_build_calendar()), 'and cannot build the calendar');
\set WHO :SEC
:as
select t_ok(ss_today() is null and ss_calendar() is null, 'A campus secretary opens nothing either');
\set WHO :STUD
:as
select t_ok(ss_today() is null and ss_calendar() is null, 'A director of another department opens nothing: these records are need-to-know');
\set WHO '00000000-0000-0000-0000-000000000009'
:as
select t_ok(ss_today() is null and ss_calendar() is null and ss_campuses() is null and ss_rules() is null and ss_counsel() is null and ss_grants() is null,
            'A trustee opens nothing in Safety and Security');
\set WHO :PRIN
:as
select t_ok(jsonb_array_length(ss_today() -> 'campuses') = 1 and (ss_today() #>> '{campuses,0,name}') = 'Riverbend Elementary' and not (ss_today() ->> 'whole_district')::boolean,
            'A principal opens their own campus and no other');
select t_ok(ss_today(:'OAK') is null and ss_calendar(:'OAK') is null, 'A principal cannot read another campus');
select t_ok(ss_today() -> 'district' = 'null'::jsonb and ss_counsel() is null, 'and sees none of the district''s own duties or counsel''s questions');
select t_ok(ss_rules() is not null and not t_allowed(ss_build_calendar()) and not t_allowed(ss_save_campus_profile(:'RBE', '{"near_rail":"true"}')),
            'A principal reads what the rules ask, and builds or sets up nothing');
\set WHO :AP
:as
select t_ok(jsonb_array_length(ss_today() -> 'campuses') = 1, 'An assistant principal opens their own campus too');
\set WHO :SUPT
:as
select t_ok(ss_today() is not null and (ss_today() ->> 'whole_district')::boolean and not (ss_today() #>> '{can,calendar}')::boolean, 'The superintendent reads everything and changes nothing');
select t_ok(not t_allowed(ss_build_calendar()) and not t_allowed(ss_grant(:'AP', 'Threat process log', :'RBE', 'Campus threat team member', current_date + 30)),
            'The superintendent cannot build the calendar or give a grant');
reset role;
select t_ok((select count(*) from ss_access_log where person = :'SUPT' and what = 'Today') >= 2, 'Each of the superintendent''s reads is written down');
select t_ok((select count(*) from ss_access_log where person <> :'SUPT') = 0, 'A read by the department or a campus''s own principal is ordinary work and is not logged');
set role authenticated;

-- ------------------------------------------------------------------ campus profile
\set WHO :SPC
:as
select t_ok(not t_allowed(ss_save_campus_profile(:'OAK', '{"near_rail":"true"}')), 'A specialist cannot change a campus profile');
\set WHO :MGR
:as
select t_ok(not t_allowed(ss_save_campus_profile(:'OAK', '{"fire_drills_per_semester":"1"}')), 'A fire drill number needs the fire authority that set it');
select t_ok(not t_allowed(ss_save_campus_profile(:'OAK', '{"fire_drills_per_semester":"40","fire_authority":"City fire marshal"}')), 'and stays between 0 and 12');
select t_ok(not t_allowed(ss_save_campus_profile(gen_random_uuid(), '{}')), 'A profile is for a campus that exists');
select t_ok(t_allowed(ss_save_campus_profile(:'OAK', '{"near_rail":"true","polling_place":"false","fire_drills_per_semester":"1","fire_authority":"City fire marshal"}')),
            'The manager records that Oak is near a railroad and that the fire marshal asks one fire drill a semester');
select t_ok((select (c ->> 'near_rail')::boolean and (c ->> 'fire_drills_per_semester')::int = 1 and (c ->> 'profile_saved')::boolean
               from jsonb_array_elements(ss_campuses() -> 'campuses') c where c ->> 'name' = 'Oak Middle')
            and ss_campuses() #>> '{rules,rail,cite}' is not null, 'The profile reads back, with the rule it answers');

-- ------------------------------------------------------------------ the calendar
\set WHO :CLK
:as
select t_ok(not t_allowed(ss_build_calendar()), 'A clerk cannot build the calendar');
\set WHO :SPC
:as
select (ss_build_calendar() ->> 'added')::int as added \gset
select t_ok(:added > 20, 'The specialist builds the year''s duties from what was read');
select t_ok((ss_build_calendar() ->> 'added')::int = 0, 'Building again adds nothing and changes nothing');
reset role;
select t_ok((select count(*) from ss_calendar_items where campus = :'RBE' and requirement = 'drill.lockdown') = 2
            and (select count(*) from ss_calendar_items where campus = :'RBE' and requirement = 'drill.fire') = 4
            and (select count(*) from ss_calendar_items where campus = :'OAK' and requirement = 'drill.fire') = 2,
            'A lockdown drill each semester; two fire drills a semester by the rule, one at Oak by its fire authority');
select t_ok((select count(*) from ss_calendar_items where campus is null and requirement = 'committee.meets') = 3
            and (select count(*) from ss_calendar_items where campus = :'RBE' and requirement = 'door.maintenance') = 2
            and (select count(*) from ss_calendar_items where requirement = 'door.weekly') = 0,
            'The committee meets each semester and in the summer; door maintenance twice a year; the weekly inspection is not a calendar item');
select t_ok((select year = '2026-2029' and period = 'Cycle' and starts_on = date '2026-09-01' and due_on = date '2029-08-31' from ss_calendar_items where requirement = 'audit.cycle'),
            'The three-year audit is one item for the cycle that began September 1, 2026');
select t_ok((select bool_and(owner = :'PRIN') from ss_calendar_items where campus = :'RBE') and (select bool_and(owner = :'DIRS') from ss_calendar_items where campus is null),
            'A campus duty is the principal''s; a district duty is the department head''s');
select id as lock_item from ss_calendar_items where campus = :'RBE' and requirement = 'drill.lockdown' and period = 'Fall' \gset
select id as oak_item from ss_calendar_items where campus = :'OAK' and requirement = 'drill.lockdown' and period = 'Fall' \gset
select id as dist_item from ss_calendar_items where campus is null and requirement = 'plan.review' \gset
select id as rail_item from ss_calendar_items where campus = :'RBE' and requirement = 'drill.shelter' \gset
set role authenticated;
select t_ok(jsonb_array_length(ss_calendar() -> 'items') = :added and ss_calendar() #>> '{items,0,rule,citation}' is not null
            and ss_calendar() #>> '{items,0,rule,read_on}' is not null, 'Every duty shown cites its source and the day it was read');
select t_ok(jsonb_array_length(ss_calendar(:'RBE') -> 'items') = (select count(*) from jsonb_array_elements(ss_calendar() -> 'items') i where i ->> 'campus' = :'RBE'),
            'The calendar narrows to one campus');
select t_ok((ss_today() #>> '{district,open}')::int > 0 and (ss_today() ->> 'calendar_built')::boolean and (ss_today() ->> 'counsel_open')::int = 8,
            'Today shows the district''s open duties and that counsel has eight questions open');

-- marking a duty done
\set WHO :PRIN
:as
select t_ok(jsonb_array_length(ss_calendar() -> 'items') > 5 and not exists (select 1 from jsonb_array_elements(ss_calendar() -> 'items') i where i ->> 'campus' is distinct from :'RBE'),
            'A principal''s calendar holds their own campus''s duties and nothing else');
select t_ok(not t_allowed(ss_complete_item(:'lock_item', current_date, '')), 'Marking a duty done takes what proves it');
select t_ok(not t_allowed(ss_complete_item(:'lock_item', current_date + 1, 'Drill log, front office binder')), 'and a day that has come');
select t_ok(not t_allowed(ss_complete_item(:'lock_item', current_date - 300, 'Drill log, front office binder')), 'inside the item''s own period');
select t_ok(not t_allowed(ss_complete_item(:'oak_item', current_date, 'Drill log, front office binder')), 'A principal cannot mark another campus''s duty done');
select t_ok(not t_allowed(ss_complete_item(:'dist_item', current_date, 'Board minutes')), 'or one of the district''s');
select t_ok(t_allowed(ss_complete_item(:'lock_item', current_date - 1, 'Drill log, front office binder')), 'The principal marks their lockdown drill done, with where the proof is');
select t_ok(not t_allowed(ss_complete_item(:'lock_item', current_date, 'Drill log, front office binder')), 'A duty is done once');
select t_ok(not t_allowed(ss_set_item(:'rail_item', '{"status":"Not applicable","note":"No basement here at all"}')), 'A principal cannot set a duty aside');
select t_ok((ss_today() #>> '{campuses,0,calendar,done}')::int = 1, 'Today counts it');
\set WHO :CLK
:as
select t_ok(t_allowed(ss_complete_item(:'dist_item', current_date, 'Plan review memo, safety drive')), 'A safety clerk marks a district duty done');
\set WHO :SPC
:as
select t_ok(not t_allowed(ss_set_item(:'rail_item', '{"status":"Not applicable"}')), 'Setting a duty aside takes a reason');
select t_ok(t_allowed(ss_set_item(:'rail_item', '{"status":"Not applicable","note":"Covered by the district-wide shelter drill on the same day"}')), 'With one, the specialist sets it aside');
select t_ok(not t_allowed(ss_set_item(:'rail_item', '{"status":"Done"}')), 'Nothing is marked done without the day and the proof');
select t_ok(t_allowed(ss_set_item(:'lock_item', '{"status":"Open"}')), 'The specialist opens a duty again');
select t_ok(t_allowed(ss_set_item(:'oak_item', jsonb_build_object('due_on', current_date + 20, 'owner', :'AP'))), 'and moves a duty''s day and owner');
select t_ok(not t_allowed(ss_set_item(:'oak_item', '{"due_on":"soon"}')), 'A day is a date');
reset role;
select t_ok((select status = 'Open' and done_on is null and evidence is null from ss_calendar_items where id = :'lock_item')
            and (select status = 'Not applicable' from ss_calendar_items where id = :'rail_item')
            and (select due_on = current_date + 20 and owner = :'AP' from ss_calendar_items where id = :'oak_item'), 'Each change is what the record now shows');
-- a record made elsewhere closes the item it answers, and opens it again when it is taken back
\set WHO :SPC
:as
select _ss_tick('drill.lockdown', :'RBE', current_date, 'Drill', '00000000-0000-0000-0000-00000000aaaa', 'Lockdown drill recorded') as ticked \gset
select t_ok(:'ticked' = :'lock_item' and (select status = 'Done' and source_kind = 'Drill' from ss_calendar_items where id = :'lock_item'), 'A record in the stack closes the open duty it answers');
select _ss_untick('Drill', '00000000-0000-0000-0000-00000000aaaa');
select t_ok((select status = 'Open' from ss_calendar_items where id = :'lock_item'), 'and opens it again when the record is taken back');
set role authenticated;

-- ------------------------------------------------------------------ named grants
\set WHO :SPC
:as
select t_ok(not t_allowed(ss_grant(:'AP', 'Threat process log', :'RBE', 'Campus threat team member', current_date + 30)), 'A specialist cannot give a grant');
\set WHO :DIRS
:as
select t_ok(not t_allowed(ss_grant(:'DIRS', 'Threat process log', :'RBE', 'Campus threat team member', current_date + 30)), 'No one gives a grant to themselves');
select t_ok(not t_allowed(ss_grant(:'AP', 'Threat process log', null, 'Campus threat team member', current_date + 30)), 'A grant to the threat process log names one campus');
select t_ok(not t_allowed(ss_grant(:'AP', 'Threat process log', :'RBE', 'short', current_date + 30)), 'A grant takes a reason');
select t_ok(not t_allowed(ss_grant(:'AP', 'Threat process log', :'RBE', 'Campus threat team member', current_date + 900)), 'and an end day within 400 days');
select t_ok(not t_allowed(ss_grant(:'AP', 'Everything', :'RBE', 'Campus threat team member', current_date + 30)), 'and one of the three kinds');
select ss_grant(:'AP', 'Threat process log', :'RBE', 'Campus threat team member', current_date + 30) ->> 'id' as grant \gset
select t_ok(:'grant' is not null and (ss_grants() #>> '{grants,0,state}') = 'Ends soon' and ss_grants() -> 'reads' is not null, 'The director gives the grant and sees it, with the superintendent''s reads');
reset role;
\set WHO :AP
:as
select t_ok(_ss_has_grant('Threat process log', :'RBE') and not _ss_has_grant('Threat process log', :'OAK') and not _ss_has_grant('Reunification roster', :'RBE'),
            'The grant is for that kind at that campus, and no other');
\set WHO :DIRS
:as
select t_ok(not _ss_has_grant('Threat process log', :'RBE'), 'Holding the director''s role is not a grant');
set role authenticated;
\set WHO :AP
:as
select t_ok(jsonb_array_length(ss_grants() -> 'grants') = 1 and ss_grants() -> 'reads' = 'null'::jsonb and not (ss_grants() ->> 'can_manage')::boolean, 'A person sees their own grant and nothing else');
\set WHO :DIRS
:as
select t_ok(not t_allowed(ss_revoke_grant(:'grant', '')), 'Ending a grant takes a reason');
select t_ok(t_allowed(ss_revoke_grant(:'grant', 'Left the campus team')) and not t_allowed(ss_revoke_grant(:'grant', 'Left the campus team')), 'The director ends it, once');
reset role;
\set WHO :AP
:as
select t_ok(not _ss_has_grant('Threat process log', :'RBE'), 'An ended grant opens nothing');
set role authenticated;

-- ------------------------------------------------------------------ rules and counsel
\set WHO :CLK
:as
select t_ok(jsonb_array_length(ss_rules() -> 'topics') = 7 and jsonb_array_length(ss_rules() -> 'sources') >= 27 and ss_rules() ->> 'retention_action' = 'Keep everything'
            and ss_rules() ->> 'note' like '%unofficial copy%', 'What was read opens by topic, with the sources, the retention table and how the statutes were read');
select t_ok(jsonb_array_length(ss_counsel() -> 'questions') = 8 and not exists (select 1 from jsonb_array_elements(ss_counsel() -> 'questions') q where (q ->> 'confirmed')::boolean)
            and (select jsonb_array_length(q -> 'settings') from jsonb_array_elements(ss_counsel() -> 'questions') q where q ->> 'id' = 'C3') = 2,
            'Counsel''s eight questions each show the default in effect, and none is confirmed');
reset role;
update settings set value = '["C2"]' where key = 'safety_counsel_confirmed';
set role authenticated;
select t_ok((select (q ->> 'confirmed')::boolean from jsonb_array_elements(ss_counsel() -> 'questions') q where q ->> 'id' = 'C2') and (ss_today() ->> 'counsel_open')::int = 7,
            'When the district records counsel''s answer, that question shows as confirmed');
reset role;
select t_ok(_ss_stamp('Door registers') ->> 'label' = 'Security confidential' and _ss_stamp('Door registers') ->> 'counsel' like '%C3%' and _ss_stamp('Drills') is null,
            'Door registers are stamped security confidential, and the stamp says counsel has not confirmed it');

-- ------------------------------------------------------------------ a second district
\set B 'b0000000-0000-0000-0000-0000000005db'
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second-safety');
select set_config('k12.org', :'B', false);
set role k12_app;
select t_ok((select count(*) from ss_calendar_items) = 0 and (select count(*) from ss_grants) = 0 and (select count(*) from ss_campus_profile) = 0 and (select count(*) from ss_access_log) = 0,
            'Another district sees none of these duties, grants, profiles or reads');
select t_ok((select count(*) from ss_requirements) >= 45, 'and reads the same rules');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select count(*) from ss_calendar_items) > 20 and (select count(distinct org_id) from ss_calendar_items) = 1, 'Inside one district, the server functions'' own role sees only that district''s duties');
reset role;
