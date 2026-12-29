-- 0834: required training for a job title, a position or one person; who has not finished by campus; the list as a file. Everyone here is made up.
\i stacks/people/tests/hr_group_setup.sql
reset role;
select set_config('k12.org', :'A', false);
select (now() at time zone _tz())::date as today \gset
delete from training_records; delete from training_requirements;
update hr_employees set hire_date = :'today'::date - 400;
insert into records (kind, key, name) values ('location', 'SECOND', 'Second Sample School') returning id as other \gset
insert into positions (code, title, campus, status) values ('NUR-7', 'School nurse', :'other', 'Filled') returning id as nurse \gset
update positions set campus = null where code = 'X-1';   -- a district job, at no campus
create function pg_temp.scr(r text default null, q text default null) returns text language sql as $$ select shared_screen('hr', 'Required training', r, q)::text $$;
create function pg_temp.owes(p uuid, t text) returns jsonb language sql security definer as $$ select to_jsonb(x) from _training_rows(p) x where x.title = t $$;
grant execute on function pg_temp.owes(uuid, text) to authenticated;
set role authenticated;

-- ===== Only who is picked =====
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(save_training_requirement(null, 'Ladder safety', 'District policy', 'Only who you pick', extract(month from :'today'::date - 40)::int, 1, 'Yearly')), 'A training can be for only the people picked');
select look($$select id from training_requirements where title = 'Ladder safety'$$) as lad \gset
select t_ok(pg_temp.owes(:'OTTO', 'Ladder safety') is null and pg_temp.owes(:'TINA', 'Ladder safety') is null, 'and until somebody is, nobody owes it');
select t_ok(t_allowed(training_pick_add(:'lad', p_title => 'custodian')), 'A job title is picked');
select t_ok(pg_temp.owes(:'OTTO', 'Ladder safety') is not null and pg_temp.owes(:'TINA', 'Ladder safety') is null, 'and it is asked of everyone who has it, and nobody else');
select t_ok((pg_temp.owes(:'OTTO', 'Ladder safety') ->> 'due')::date >= :'today'::date + 30 and pg_temp.owes(:'OTTO', 'Ladder safety') ->> 'status' <> 'Overdue', 'Nobody is late on the day they are asked: they have the days a new hire has');
select t_ok(not t_allowed(training_pick_add(:'lad', p_title => 'Custodian')), 'The same title is not picked twice');
select t_ok(not t_allowed(training_pick_add(:'lad', p_title => 'Astronaut')) and not t_allowed(training_pick_add(:'lad', p_position => 'NOPE-1')) and not t_allowed(training_pick_add(:'lad')) and not t_allowed(training_pick_add('T-nothing', p_title => 'Custodian')), 'A title nobody has, a position that isn''t there, nothing at all, or no such training is refused');

-- ===== A position, whoever holds it =====
select t_ok(t_allowed(training_pick_add(:'lad', p_position => 'nur-7')), 'A position is picked by its number');
reset role;
insert into position_assignments (position, person, starts) values (:'nurse', :'NED', :'today'::date - 3);
set role authenticated;
select t_ok(pg_temp.owes(:'NED', 'Ladder safety') is not null, 'Whoever holds it is asked');
reset role;
update position_assignments set ends = :'today'::date - 1 where position = :'nurse';
set role authenticated;
select t_ok(pg_temp.owes(:'NED', 'Ladder safety') is null, 'and is not once they leave it');

-- ===== One person, beside a group =====
select t_ok(t_allowed(save_training_requirement(null, 'Reading help', null, 'Teachers', extract(month from :'today'::date - 40)::int, 1, 'Once')), 'Another training is for teachers');
select look($$select id from training_requirements where title = 'Reading help'$$) as rea \gset
select t_ok(training_pick_add(:'rea', p_person => :'OTTO') ->> 'say' = 'Otto Other added.' and pg_temp.owes(:'OTTO', 'Reading help') is not null, 'and one person who doesn''t teach is asked too');
select t_ok(t_allowed(training_pick_add(:'rea', p_person => :'TINA')) and (pg_temp.owes(:'TINA', 'Reading help') ->> 'due')::date < :'today'::date + 30, 'Picking someone who is in the group already leaves their date alone');
select t_ok((select count(*) = 1 from look(format($$select count(*) from _training_rows(%L) x where x.id = %L$$, :'TINA', :'rea')) z(n) where n = '1'), 'and asks them once');

-- ===== The screen =====
select t_ok(pg_temp.scr(:'rea') ~ 'Teachers, 2 people' and pg_temp.scr(:'rea') ~ 'Picked for it' and pg_temp.scr() ~ 'custodian, 1 position', 'The screen says who each training is for');
select t_ok(pg_temp.scr(:'lad') ~ 'Whoever holds position NUR-7' and pg_temp.scr(:'lad') ~ 'Ask a job title', 'and who was picked, with a button to pick more');
select t_ok(pg_temp.scr(null) ~ 'By campus' and pg_temp.scr('@none') ~ 'Otto Other' and pg_temp.scr('@none') !~ 'Tina Teacher', 'It stands by campus, and opens on one of them');
select t_ok(shared_screen('hr', 'Required training', :'rea' || '@none') ->> 'title' = 'Reading help, No campus', 'or on one training at one campus');
select t_ok(shared_screen('hr', 'Required training', '@not-a-campus') ->> 'note' is not null or not t_allowed(shared_screen('hr', 'Required training', '@not-a-campus')) or shared_screen('hr', 'Required training', '@not-a-campus') ->> 'ref' is null, 'A campus that isn''t there opens the whole list');
select t_ok(pg_temp.scr(:'lad', 'tina') ~ 'Not asked for this one' and pg_temp.scr(:'lad', 'tina') ~ 'Ask them for it', 'Anybody can be found by name, asked, or have a finish recorded');
select t_ok(t_allowed(record_training(:'TINA', :'lad', :'today'::date, 'Sample Valley fire station')), 'A finish nobody asked for is recorded too');

-- ===== The file =====
reset role; update settings set value = 'false' where org_id = :'A' and key = 'list_downloads_on'; set role authenticated;
select t_ok(not t_allowed(training_status_file()) and training_status_file() ->> 'reason' ~ 'turned off', 'With downloads off, no file is made');
reset role; update settings set value = 'true' where org_id = :'A' and key = 'list_downloads_on'; delete from export_log; set role authenticated;
create temp table f as select training_status_file(:'rea') r;
select t_ok((select r ->> 'text' ~ 'Name,Job title,Campus,Email,Training,Due,Status,Last finished,Where they took it' and r ->> 'text' ~ 'Otto Other' and (r ->> 'rows')::int = 3 and r ->> 'name' ~ '^reading-help-.*\.csv$' from f), 'The list comes down as a spreadsheet file, one line for each person and training');
select t_ok((select training_status_file(:'rea', 'none') ->> 'text' ~ 'Otto Other' and training_status_file(:'rea', 'none') ->> 'text' !~ 'Tina Teacher'), 'or for one campus');
select t_ok(look('select count(*) from export_log where title = ''Human Resources: Required training''')::int >= 1, 'and each file is logged');
select t_ok(pg_temp.scr() ~ 'Download this list', 'The button shows once downloads are on');

-- ===== Taken off, and who may =====
select look(format('select id from training_picks where requirement = %L and person = %L', :'rea', :'OTTO')) as k \gset
select pg_temp.as_(:'CLERK');
select t_ok(not t_allowed(training_pick_add(:'rea', p_title => 'Teacher')) and not t_allowed(training_pick_remove(:'k')) and pg_temp.scr(:'rea') !~ 'Ask a job title' and pg_temp.scr(:'rea') !~ 'Take off', 'A clerk doesn''t change who is asked');
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(training_pick_add(:'rea', p_title => 'Teacher')) and not t_allowed(training_status_file()), 'and a teacher neither changes it nor downloads the list');
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(training_pick_remove(:'k')) and pg_temp.owes(:'OTTO', 'Reading help') is null and not t_allowed(training_pick_remove(:'k')), 'Someone taken off is not asked any more');

-- ===== Someone picked hears of it =====
reset role;
delete from notifications; delete from training_notices; update training_requirements set asked_on = null;
select _daily_training_notices();
select t_ok(exists (select 1 from notifications where person = :'OTTO' and topic = 'people.training_assigned' and body ~ 'Ladder safety') and not exists (select 1 from notifications where person = :'TINA' and topic = 'people.training_assigned' and body ~ 'Ladder'), 'Someone picked is told that a training was given to them');
select t_ok(not has_table_privilege('authenticated', 'training_picks', 'select') and not has_function_privilege('authenticated', '_training_status(text,text)', 'execute'), 'The picks and the whole list are read only through the screen');
