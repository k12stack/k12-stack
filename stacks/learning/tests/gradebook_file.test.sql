-- fixture: none
-- 0832: the gradebook as a spreadsheet file: who may have it, what it says, and that it is written down.
\i stacks/learning/tests/classroom_setup.sql
reset role;
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
select pg_temp.set_to('list_downloads_on', 'true'), pg_temp.set_to('lms_letter_scale', '"A 90, B 80, C 75, D 70, F 0"') \g /dev/null
update students set last_name = '=Sample' where id = :'BO';
set role authenticated;
select save_assignment(:'cls', 'Essay, part 1', null, 'Assessments', 50, null, current_date - 2, '{}', true) ->> 'id' as w1 \gset
select save_assignment(:'cls', 'Set 1', null, 'Daily work', 10, null, current_date - 1, '{}', true) ->> 'id' as w2 \gset
select save_assignment(:'cls', 'Hidden draft', null, 'Daily work', 10, null, current_date + 1, '{}', false) ->> 'id' as w3 \gset
select grade_work(:'w1', :'AVA', 45), grade_work(:'w2', :'AVA', p_excused => true) \g /dev/null
select gradebook_file(:'cls') as f \gset
select t_ok(:'f'::jsonb ->> 'name' ~ '^gradebook-math-grade-3.*\.csv$' and (:'f'::jsonb ->> 'rows')::int = 2 and ascii(:'f'::jsonb ->> 'text') = 65279, 'A teacher gets a file named for the class, that a spreadsheet reads with its accents');
select t_ok(:'f'::jsonb ->> 'text' ~ '"Sample, Ava",S-1001,90.0,A,0,45,Excused' and :'f'::jsonb ->> 'text' ~ '"Essay, part 1 \(Assessments, 50 points, due ' and :'f'::jsonb ->> 'text' !~ 'Hidden draft', 'with each student, the average, the letter and every posted piece');
select t_ok(:'f'::jsonb ->> 'text' ~ '''=Sample, Bo",S-1002,,,2,Missing,Missing', 'Work not turned in says Missing and is never a zero, and a name can''t run as a formula');
select who(:'TCH2');
select t_ok(not t_allowed(gradebook_file(:'cls')), 'Another teacher has no file');
select who(:'PRIN');
select t_ok(t_allowed(gradebook_file(:'cls')), 'The principal, who may read the gradebook, does');
reset role;
insert into class_staff (class, person, role) values (:'cls', :'TCH2', 'substitute');
select t_ok((select count(*) from export_log where title = 'Teaching and Learning: Gradebook') = 2, 'Each file is written down');
set role authenticated; select who(:'TCH2');
select t_ok(gradebook_file(:'cls') ->> 'reason' ~ 'substitute' and t_allowed(class_gradebook(:'cls')), 'A substitute reads it on the screen only');
select who(:'TCH');
select pg_temp.set_to('list_downloads_on', 'false') \g /dev/null
select t_ok(gradebook_file(:'cls') ->> 'reason' ~ 'turned off', 'The district''s switch for downloads turns it off');
