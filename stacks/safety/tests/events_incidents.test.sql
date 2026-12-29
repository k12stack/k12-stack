-- fixture: none
-- Safety and Security Stack, phase 8 (0268): extracurricular event plans, the incident log with its reports and
-- notices, notice templates for counsel, and reunification by named grant.
-- Run: core/tests/run.sh stacks/safety/tests/events_incidents.test.sql
\i stacks/safety/tests/safety_fixture.sql

select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?ss_|safety_' and pg_get_functiondef(oid) ~* '\mcompliant\M|\mcompliance\M'),
            'No function says compliant');
select t_ok((select bool_and(not has_table_privilege('authenticated', c.oid, 'select')) from pg_class c
              where c.relkind = 'r' and c.relname in ('ss_event_plans', 'ss_incidents', 'ss_notice_templates', 'ss_notices', 'ss_reunifications', 'ss_reunification_rows')),
            'A screen never reads an event, incident, notice or reunification table');
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'ss_incidents' and column_name ~ 'student'),
            'An incident names no student');
select t_ok(not exists (select 1 from pg_proc where prokind = 'f' and pg_get_functiondef(oid) ~ '(^|[^a-z])(ss_notices|ss_incidents|ss_reunification)' and pg_get_functiondef(oid) ~* '\mnotify\('),
            'Nothing about an incident, a notice or a reunification sends anyone a message itself');
select t_ok((select not default_on and consumer = 'safety' and not ('address' = any (fields)) from sis_shares where key = 'safety.reunification'),
            'The reunification share is off until the district turns it on, and carries no address');
update student_guardians set pickup = true where student = :'AVA' and guardian = :'MOM';

set role authenticated;
-- ------------------------------------------------------------------ events
\set WHO :CLK
:as
select t_ok(not t_allowed(ss_save_event(null, :'RBE', '{"title": "Spring concert", "event_on": "2027-04-01", "expected": 300}')), 'A clerk does not keep event plans');
\set WHO :SPC
:as
select t_ok(not t_allowed(ss_save_event(null, :'RBE', '{"title": "Game", "expected": 300}'))
            and not t_allowed(ss_save_event(null, :'RBE', jsonb_build_object('title', 'Game', 'event_on', current_date + 10))),
            'An event needs its day and how many are expected');
select ss_save_event(null, :'RBE', jsonb_build_object('title', 'Homecoming football game', 'event_on', current_date + 10, 'venue', 'District stadium',
  'expected', 4200, 'officers', 2)) \gset ev_
select t_ok(t_allowed(:'ev_ss_save_event') and (:'ev_ss_save_event'::jsonb ->> 'officers_needed')::int = 5, 'An event of 4,200 needs five uniformed officers');
select (:'ev_ss_save_event'::jsonb ->> 'id') as ev \gset
select t_ok((select e ->> 'state' = 'Needs work' and jsonb_array_length(e -> 'problems') = 4 from jsonb_array_elements(ss_events() -> 'events') e where e ->> 'id' = :'ev'),
            'It needs a plan, a commander, equipment and three more officers');
select t_ok(t_allowed(ss_save_event(:'ev', null, jsonb_build_object('title', 'Homecoming football game', 'event_on', current_date + 10, 'venue', 'District stadium',
  'expected', 4200, 'officers', 5, 'plan_kept_at', 'Safety office binder, tab 7', 'equipment_ready', true, 'commander', :'MGR'))),
            'The specialist completes the plan');
select t_ok((select e ->> 'state' from jsonb_array_elements(ss_events() -> 'events') e where e ->> 'id' = :'ev') = 'Ready', 'and it shows ready');
select ss_save_event(null, :'RBE', jsonb_build_object('title', 'Book fair', 'event_on', current_date + 5, 'expected', 80)) \gset bf_
select t_ok((select e ->> 'state' from jsonb_array_elements(ss_events() -> 'events') e where e ->> 'id' = (:'bf_ss_save_event'::jsonb ->> 'id')) = 'No plan required',
            'An event of 250 or fewer needs no plan');
select t_ok(not t_allowed(ss_save_event(:'ev', null, jsonb_build_object('title', 'Homecoming football game', 'event_on', current_date + 10, 'expected', 4200, 'status', 'Held'))),
            'An event is not held before its day');
select t_ok((ss_today(:'RBE') #>> '{campuses,0,events,coming}')::int = 2, 'Today counts the coming events');
\set WHO :PRN2
:as
select t_ok(ss_events(:'RBE') is null and jsonb_array_length(ss_events() -> 'events') = 0, 'Another campus''s principal sees none of Riverbend''s events');

-- ------------------------------------------------------------------ incidents
\set WHO :TCH
:as
select t_ok(not t_allowed(ss_log_incident(:'RBE', now() - interval '1 hour', 'Bomb threat', 'Phoned threat to the front office')), 'A teacher does not log incidents');
\set WHO :CLK
:as
select t_ok(not t_allowed(ss_log_incident(:'RBE', now() - interval '1 hour', 'Prank', 'Phoned threat to the front office'))
            and not t_allowed(ss_log_incident(:'RBE', now() + interval '1 day', 'Bomb threat', 'Phoned threat to the front office'))
            and not t_allowed(ss_log_incident(:'RBE', now() - interval '1 hour', 'Bomb threat', 'x')),
            'An incident has a kind from the list, a time that has come, and a line');
select ss_log_incident(:'RBE', now() - interval '2 hours', 'Bomb threat', 'Phoned threat to the front office; building evacuated and searched') \gset in_
select t_ok(t_allowed(:'in_ss_log_incident') and jsonb_array_length(:'in_ss_log_incident'::jsonb -> 'required') = 2,
            'A bomb threat calls for the law enforcement report and the Sentinel event report');
select (:'in_ss_log_incident'::jsonb ->> 'id') as inc \gset
select t_ok((select i ->> 'state' = 'Reports due' and i #>> '{notices,0,rule,code}' is not null from jsonb_array_elements(ss_incidents() -> 'incidents') i where i ->> 'id' = :'inc'),
            'Its reports show due, each with its rule');
select ss_add_notice(:'inc', 'Parent notice') \gset pn_
select t_ok(t_allowed(:'pn_ss_add_notice') and (:'pn_ss_add_notice'::jsonb ->> 'drafted')::boolean, 'A parent notice is drafted from the template');
select (:'pn_ss_add_notice'::jsonb ->> 'id') as pn \gset
select t_ok((select n ->> 'body' like '%Riverbend%bomb threat%' and n ->> 'counsel' like '%C8%'
               from jsonb_array_elements(ss_incidents() #> '{incidents,0,notices}') n where n ->> 'id' = :'pn'),
            'The draft names the campus and kind, and says counsel has not approved the template');
reset role;
select t_ok((select payload ->> 'notice' = :'pn' and not (payload ? 'body') and not (payload ? 'what') from events where name = 'safety.incident.notice_due'),
            'The draft goes out as an event with ids only');
set role authenticated;
select t_ok(not t_allowed(ss_add_notice(:'inc', 'Parent notice')), 'The same notice is not drafted twice while open');
select t_ok(t_allowed(ss_edit_notice(:'pn', 'Safety update from Riverbend', 'Dear families, this morning Riverbend received a phoned threat and the building was searched. All are safe.')),
            'The clerk edits the draft');
select t_ok(not t_allowed(ss_mark_notice_done(:'pn', now(), 'District message system')), 'A clerk does not record a parent notice as sent');
select t_ok(not t_allowed(ss_update_incident(:'inc', jsonb_build_object('closed_on', current_date))), 'It cannot close with reports not made');
select t_ok(t_allowed(ss_mark_notice_done((select n ->> 'id' from jsonb_array_elements(ss_incidents() #> '{incidents,0,notices}') n where n ->> 'kind' = 'Law enforcement report')::uuid,
              now() - interval '1 hour', 'Called 911 and the district police'))
            and t_allowed(ss_mark_notice_done((select n ->> 'id' from jsonb_array_elements(ss_incidents() #> '{incidents,0,notices}') n where n ->> 'kind' = 'Sentinel event report')::uuid,
              now(), 'Entered in Sentinel')),
            'The clerk records the two reports made');
select t_ok(not t_allowed(ss_mark_notice_done(:'pn', now(), 'x')), 'and a parent notice still waits for a manager');
select t_ok(not t_allowed(ss_update_incident(:'inc', jsonb_build_object('closed_on', current_date))), 'It cannot close before the after-action review');
select t_ok(t_allowed(ss_update_incident(:'inc', jsonb_build_object('after_action_on', current_date, 'after_action_kept_at', 'Safety office, incident binder'))),
            'The after-action review is recorded');

-- ------------------------------------------------------------------ reunification
select ss_start_reunification(:'RBE', 'Riverbend church parking lot', :'inc') \gset ru_
select t_ok(t_allowed(:'ru_ss_start_reunification'), 'The clerk starts a reunification for the incident');
select (:'ru_ss_start_reunification'::jsonb ->> 'id') as ru \gset
select t_ok(ss_reunification(:'ru') -> 'roster' = 'null'::jsonb and ss_reunification(:'ru') ->> 'says' like '%grant%', 'The roster stays closed without the grant');
select t_ok(not t_allowed(ss_release_student(:'ru', :'AVA', 'Maria Sample', true)), 'and no one releases a student without it');
select t_ok(not t_allowed(ss_update_incident(:'inc', jsonb_build_object('closed_on', current_date))), 'The incident cannot close while reunification is open');
\set WHO :DIRS
:as
select t_ok(t_allowed(ss_grant(:'CLK', 'Reunification roster', :'RBE', 'Runs the release table at Riverbend reunifications', current_date + 30)), 'The director gives the clerk the roster');
\set WHO :CLK
:as
select t_ok(not (ss_reunification(:'ru') ->> 'share_on')::boolean and ss_reunification(:'ru') -> 'roster' = 'null'::jsonb,
            'With the share off, the roster says so and shows no one');
reset role;
insert into sis_share_settings (key, enabled) values ('safety.reunification', true);
set role authenticated;
select t_ok((select count(*) from jsonb_array_elements(ss_reunification(:'ru') -> 'roster') r) = 2
            and (select r -> 'pickup_adults' ? 'Maria Sample' from jsonb_array_elements(ss_reunification(:'ru') -> 'roster') r where r ->> 'student' = :'AVA'),
            'With the share on, the roster lists Riverbend''s students and who may pick each up');
select t_ok(not t_allowed(ss_release_student(:'ru', :'AVA', 'Maria Sample', false)), 'Identification is checked first');
select t_ok(not t_allowed(ss_release_student(:'ru', :'BEN', 'Maria Sample', true)), 'A student of another campus is not on the roster');
select t_ok(not t_allowed(ss_release_student(:'ru', :'CAL', 'A neighbor', true)), 'An adult not on the list needs a reason');
-- a court order on file (0780)
reset role;
insert into court_orders (id, order_no, student, document_sha256, uploaded_by, review_status, effective_date)
  values ('f9000000-0000-0000-0000-000000000780', 780, :'AVA', repeat('a', 64), :'CLK', 'reviewed', current_date - 5);
insert into court_order_effects (court_order, guardian, permission, effect)
  select 'f9000000-0000-0000-0000-000000000780', guardian, 'authorized_pickup', 'deny' from student_guardians sg join guardians g on g.id = sg.guardian where sg.student = :'AVA' and g.full_name = 'Maria Sample';
set role authenticated;
select t_ok((select r -> 'pickup_not_allowed' ? 'Maria Sample' and not (r -> 'pickup_adults' ? 'Maria Sample') from jsonb_array_elements(ss_reunification(:'ru') -> 'roster') r where r ->> 'student' = :'AVA')
            and not t_allowed(ss_release_student(:'ru', :'AVA', ' MARIA SAMPLE', true, 'She says the office told her it was fine')),
            'An adult a reviewed order bars is named as not allowed, and no reason typed at the table releases the child to them');
reset role;
update court_orders set review_status = 'uploaded' where id = 'f9000000-0000-0000-0000-000000000780';
set role authenticated;
select t_ok(not t_allowed(ss_release_student(:'ru', :'AVA', 'Maria Sample', true)), 'An order nobody has reviewed: the office is asked first');
reset role;
delete from court_order_effects where court_order = 'f9000000-0000-0000-0000-000000000780';
delete from court_orders where id = 'f9000000-0000-0000-0000-000000000780';
set role authenticated;
select t_ok(t_allowed(ss_release_student(:'ru', :'AVA', 'maria sample', true)), 'Ava is released to her mother');
select t_ok(not t_allowed(ss_release_student(:'ru', :'AVA', 'Maria Sample', true)), 'and not twice');
select t_ok(t_allowed(ss_release_student(:'ru', :'CAL', 'Pat Neighbor', true, 'Parent called the office and named this neighbor; called back to confirm')),
            'An adult off the list, with the reason, is recorded');
select t_ok(t_allowed(ss_end_reunification(:'ru')), 'The reunification ends');
select t_ok(t_allowed(ss_update_incident(:'inc', jsonb_build_object('closed_on', current_date))), 'and the incident closes');
reset role;
select t_ok((select count(*) >= 2 from ss_access_log where person = :'CLK' and what = 'Reunification roster'), 'Each roster read is logged');
select t_ok((select count(*) >= 1 from sensitive_access_log where field = 'safety.reunification'), 'and Student Records logs each share');
set role authenticated;

-- ------------------------------------------------------------------ templates and who sees what
\set WHO :SPC
:as
select t_ok(not t_allowed(ss_save_notice_template('Parent notice', 'Safety update', 'A short body that is long enough to count')), 'A specialist does not change a template');
\set WHO :MGR
:as
select t_ok(t_allowed(ss_save_notice_template('Parent notice', 'Safety update from {campus}', 'On {day}, {campus} responded to a {what}. Everyone is safe.'))
            and ss_notice_templates() #>> '{templates,0,title}' = 'Safety update from {campus}',
            'The manager rewrites the parent template');
reset role;
delete from ss_notice_templates where kind = 'Staff notice';
set role authenticated;
:as
select t_ok(jsonb_array_length(ss_notice_templates() -> 'templates') = 2
            and (select t ->> 'body' like '%{campus}%' and t ->> 'updated_at' is null from jsonb_array_elements(ss_notice_templates() -> 'templates') t where t ->> 'kind' = 'Staff notice'),
            'A district with no template of its own uses the starting one, so a new district has both');
\set WHO :SUPT
:as
select t_ok(jsonb_array_length(ss_incidents(null, 'All') -> 'incidents') = 1 and jsonb_array_length(ss_events(null, 'All') -> 'events') = 2,
            'The superintendent reads every incident and event');
reset role;
select t_ok((select count(*) >= 2 from ss_access_log where person = :'SUPT' and what in ('Incidents', 'Events')), 'and each read is logged');
set role authenticated;
\set WHO '00000000-0000-0000-0000-000000000009'
:as
select t_ok(ss_incidents() is null and ss_events() is null and ss_reunification(:'ru') is null, 'A trustee sees nothing');
reset role;
