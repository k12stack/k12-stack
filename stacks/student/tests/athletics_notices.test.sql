-- 0813: a family hears once about a form a school team needs. Run: core/tests/run.sh stacks/student/tests/athletics_notices.test.sql
-- fixture: none
\i stacks/student/tests/sis_fixture.sql
create function pg_temp.run_(out n int) language sql as $$ select _daily_athletics_notices() $$;
\set DAD 'f1000000-0000-0000-0000-0000000000d1'
\set BEV 'f1000000-0000-0000-0000-0000000000d2'
insert into guardians (id, full_name, email, language) values (:'DAD', 'Marco Sample', 'marco@example.org', 'es'), (:'BEV', 'Bev Other', 'bev@example.org', 'en');
insert into student_guardians (student, guardian, relationship, identity_verified) values (:'AVA', :'DAD', 'parent', true), (:'CAL', :'BEV', 'parent', true);
insert into athletic_forms (key, label, days) values ('parent_permission', 'Parent permission', 0);
update settings set value = '365' where key = 'athletics_physical_days';
select t_ok((select count(*) = 2 and bool_and(category = 'Athletics' and owner = 'department:student_services') from settings where key in ('athletics_notices_on', 'athletics_remind_days')), 'A switch and a number of days, both the district''s');

set role authenticated;
\set WHO :STUD
:as_person
select save_athletic_team(null, :'RBE', :'YEAR', 'Running', 'Running club') ->> 'id' as team \gset
select t_ok(t_allowed(set_team_player(:'team', :'AVA', true)) and t_allowed(set_team_player(:'team', :'CAL', true)) and t_allowed(record_athletic_item(:'AVA', 'parent_permission', current_date)) and t_allowed(record_athletic_item(:'AVA', 'physical', current_date - 365 + 60))
  and t_allowed(record_athletic_item(:'CAL', 'parent_permission', current_date)) and t_allowed(record_athletic_item(:'CAL', 'physical', current_date - 400)), 'Set up: one student is complete with 60 days left; the other''s ran out a month ago');
reset role;
select _daily_athletics_notices() as n \gset
select t_ok(:n = 0 and not exists (select 1 from email_outbox where kind = 'athletics:form'), 'Nothing is close, and a form that ran out before this began is not brought up');
update athletic_on_file set dated = current_date - 365 + 14 where student = :'AVA' and item = 'physical';
select _daily_athletics_notices() as n \gset
select t_ok(:n = 2 and (select string_agg(to_email, ',' order by to_email) from email_outbox where kind = 'athletics:form') = 'marco@example.org,maria@example.org', 'Fourteen days before it runs out, both parents of that student hear, and nobody else');
select t_ok((select subject = 'A form is needed for a school team' and body ~ ('runs out on ' || to_char(current_date + 14, 'FMMonth FMDD, YYYY')) and body !~* 'physical|permission|ava|health|running' from email_outbox where kind = 'athletics:form' and to_email = 'maria@example.org'), 'It says a form, and the day: never which form, a name or a team');
select t_ok((select subject = 'Hace falta un formulario para un equipo escolar' and body ~ 'vence el \d+ de [a-z]+ de \d{4}' and body !~ 'The |form a' from email_outbox where kind = 'athletics:form' and to_email = 'marco@example.org'), 'The parent whose language is Spanish reads it in Spanish');
select _daily_athletics_notices() as n \gset
select t_ok(:n = 0 and (select count(*) from email_outbox where kind = 'athletics:form') = 2, 'The next morning says nothing more');

-- the season
set role authenticated;
:as_person
select t_ok(not t_allowed(save_athletic_team(:'team', :'RBE', :'YEAR', 'Running', 'Running club', 'Active', 'soon')), 'A day that is not a day is refused');
select save_athletic_team(:'team', :'RBE', :'YEAR', 'Running', 'Running club', 'Active', (current_date + 10)::text) as s1 \gset
select t_ok(t_allowed(:'s1'::jsonb) and athletics_overview() -> 'teams' -> 0 ->> 'season_on' = (current_date + 10)::text, 'The first day of the season is kept with the team');
select save_athletic_team(:'team', :'RBE', :'YEAR', 'Running', 'Running club', 'Active') as s2 \gset
select t_ok(t_allowed(:'s2'::jsonb) and athletics_overview() -> 'teams' -> 0 ->> 'season_on' = (current_date + 10)::text, 'An older app that does not send it leaves it alone');
reset role;
update settings set value = 'false' where key = 'athletics_notices_on';
select _daily_athletics_notices() as n \gset
select t_ok(:n = 0, 'Switched off, nothing goes');
update settings set value = 'true' where key = 'athletics_notices_on';
delete from email_outbox where kind = 'athletics:form';
select _daily_athletics_notices() as n \gset
select t_ok(:n = 1 and (select to_email = 'bev@example.org' and body ~ ('before the season starts on ' || to_char(current_date + 10, 'FMMonth FMDD, YYYY')) from email_outbox where kind = 'athletics:form'), 'Ten days before the season the family of the student whose form ran out hears; the one whose form lasts past that day does not hear again');
select _daily_athletics_notices() as n \gset
select t_ok(:n = 0, 'and once');

-- who may not hear
delete from athletic_told; delete from email_outbox where kind = 'athletics:form';
insert into student_restricted_contacts (student, email, reason, set_by) values (:'CAL', 'bev@example.org', 'On file at the campus', :'PRIN');
update athletic_teams set status = 'Closed';
select _daily_athletics_notices() as n \gset
select t_ok(:n = 0, 'A closed team asks for nothing');
update athletic_teams set status = 'Active';
select _daily_athletics_notices() as n \gset
select t_ok(:n = 2 and not exists (select 1 from email_outbox where kind = 'athletics:form' and to_email = 'bev@example.org') and not exists (select 1 from athletic_told where student = :'CAL'), 'An adult the campus keeps away hears nothing, and the notice waits for an adult who may');
select t_ok(not has_function_privilege('authenticated', '_daily_athletics_notices()', 'execute') and not has_table_privilege('authenticated', 'athletic_told', 'select'), 'Nobody signed in calls it or reads the marks');
