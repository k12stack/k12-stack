-- fixture: none
-- 0785: fees and lunch: a student who left and owes is found, a long list goes on, and the lunch accounts below zero are a list and a file.
\i stacks/student/tests/sis_fixture.sql
insert into students (local_id, first_name, last_name, grade, campus, status) values ('S-GONE', 'Gil', 'Goneaway', '4', :'RBE', 'withdrawn'), ('S-CLEAR', 'Clea', 'Goneaway', '4', :'RBE', 'withdrawn');
insert into students (local_id, first_name, last_name, grade, campus, status) select 'S-M' || n, 'Kid', 'Many' || lpad(n::text, 3, '0'), '3', :'RBE', 'enrolled' from generate_series(1, 230) n;
insert into student_charges (student, campus, kind, what, amount) select id, campus, 'Fee', 'Yearbook', 20 from students where local_id = 'S-GONE' or local_id like 'S-M%';
insert into lunch_accounts (student, balance) select id, -2.25 from students where local_id in ('S-GONE', 'S-M1') union all select :'BEN', -9 union all select id, 4 from students where local_id = 'S-M2';
select id as gone from students where local_id = 'S-GONE' \gset
create function fee(p_q text default null, p_ref text default null) returns jsonb language sql security definer set search_path = public, extensions as $$ select student_fees_screen(jsonb_build_object('q', p_q, 'ref', p_ref)) $$;
create function names(p jsonb) returns text[] language sql as $$ select array(select r ->> 'title' from jsonb_array_elements(p #> '{sections,0,rows}') r) $$;

set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok(names(fee('goneaway')) = array['Goneaway, Gil'] and fee('goneaway')::text like '%No longer enrolled%', 'A student who left and owes is found by name; one who owes nothing is not');
select t_ok(cardinality(names(fee())) = 200 and fee() #>> '{sections,0,footer}' = 'Showing 1 to 200 of 231.' and fee() #>> '{sections,1,rows,0,title}' = 'Show the next 31'
  and fee() #>> '{sections,1,rows,0,open,ref}' = 'from/200', 'A long list says how much of it shows and offers the rest');
select t_ok(cardinality(names(fee(null, 'from/200'))) = 31 and fee(null, 'from/200') #>> '{sections,0,footer}' = 'Showing 201 to 231 of 231.' and jsonb_array_length(fee(null, 'from/200') -> 'sections') = 1, 'and the rest is there');
select t_ok(cardinality(names(fee('many', 'from/200'))) = 200 and fee('many') #>> '{sections,0,footer}' = 'Showing 1 to 200 of 230. Type more of the name to find the rest.', 'A search starts at the top and says to type more');
select t_ok(fee() #>> '{tiles,1,value}' = '2' and fee() #>> '{tiles,1,open,ref}' = 'below-zero', 'The number below zero opens its list');
select t_ok(names(fee(null, 'below-zero')) = array['Goneaway, Gil', 'Many001, Kid'] and fee(null, 'below-zero') #>> '{actions,0,call}' = 'lunch_below_zero_file', 'The office sees the accounts below zero at its own campus, and can download them');
select t_ok(lunch_below_zero_file() ->> 'text' like 'student_number,%S-GONE,Goneaway,Gil,4,Riverbend Elementary,No,-2.25,%' and lunch_below_zero_file() ->> 'text' not like '%Sample,Ben%' and lunch_below_zero_file() ->> 'text' not like '%4.00%', 'The file has those accounts and no other campus''s');
select t_ok(fee(null, :'gone') ->> 'intro' like '%No longer enrolled.', 'A student''s own page says they have left');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false);
select t_ok(fee(null, 'below-zero') is null and not t_allowed(lunch_below_zero_file()), 'A teacher gets neither');
reset role;
select t_ok((select count(*) from export_log where title = 'Student Records: Lunch accounts below zero' and by_ = :'SEC' and rows_ = 2) >= 1, 'Each download is written down');
