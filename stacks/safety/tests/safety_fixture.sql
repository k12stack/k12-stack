-- People and settings the Safety and Security tests share: the student fixture's campuses and staff, a Safety and
-- Security department with a director, a manager, a specialist and a clerk, and a school year that holds today.
-- The stack counts days on the district's own calendar day (_ss_today, Central time). Every test's current_date must be that
-- day too, or the tests are a day off every evening after 6 PM Central, when the UTC date has already turned.
set timezone = 'America/Chicago';
\i stacks/student/tests/sis_fixture.sql
\set DIRS '00000000-0000-0000-0000-0000000005d1'
\set MGR  '00000000-0000-0000-0000-0000000005d2'
\set SPC  '00000000-0000-0000-0000-0000000005d3'
\set CLK  '00000000-0000-0000-0000-0000000005d4'
insert into auth.users (id) values (:'DIRS'), (:'MGR'), (:'SPC'), (:'CLK');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'DIRS', :'DIRS', 'Dee Santos', 'Director of Safety and Security', 3), (:'MGR', :'MGR', 'Max Greer', 'Emergency Manager', 2),
  (:'SPC', :'SPC', 'Sky Pruitt', 'Safety Specialist', 2), (:'CLK', :'CLK', 'Cal Kim', 'Safety Clerk', 1);
insert into org_units (id, name, kind, reports_to, head_person) values ('safety', 'Safety and Security', 'department', 'coo', :'DIRS');
insert into department_stacks values ('safety', 'safety');
insert into role_assignments (person_id, department_id, role) values (:'DIRS', 'safety', 'Director'), (:'MGR', 'safety', 'Manager'), (:'SPC', 'safety', 'Specialist'), (:'CLK', 'safety', 'Clerk');
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null;
\set as 'select set_config(''request.jwt.claims'', jsonb_build_object(''sub'', :''WHO'')::text, false) \\g /dev/null'
-- a fixed school year, so the test reads the same on any day
update settings set value = to_jsonb(to_char(current_date - 40, 'MM-DD')) where key = 'safety_year_starts' and to_char(current_date - 40, 'DD')::int <= 28;
update settings set value = to_jsonb(to_char(current_date - 43, 'MM-DD')) where key = 'safety_year_starts' and to_char(current_date - 40, 'DD')::int > 28;
update settings set value = to_jsonb(to_char(current_date + 100, 'MM-') || '01') where key = 'safety_second_semester_starts';
update settings set value = to_jsonb(to_char(current_date + 250, 'MM-') || '01') where key = 'safety_summer_starts';
