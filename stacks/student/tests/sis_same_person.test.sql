-- fixture: none
-- Is this student already here (0405): names and dates alike, a registration that waits for an answer, a student who comes back
-- under their own number, and pairs already in the records.
\i stacks/student/tests/sis_fixture.sql
create function go(p uuid) returns void language sql as $$ select set_config('request.jwt.claims', jsonb_build_object('sub', p)::text, false) $$;
create function alike(a text, b text, c date, d text, e text, f date) returns text language sql security definer as $$ select _same_person(a, b, c, d, e, f) $$;
grant execute on function go(uuid), alike(text, text, date, text, text, date) to authenticated;
select t_ok(alike('José', 'De La Cruz', '2015-04-05', 'JOSE', 'Delacruz', '2015-04-05') = 'Same name and birth date', 'Accents, capitals and spaces don''t hide a match');
select t_ok(alike('Ana', 'O''Neil', '2015-04-05', 'Anabel', 'ONeil', '2015-04-05') is not null and alike('Ana', 'Ruiz', '2015-04-05', 'Ruiz', 'Ana', '2015-04-05') is not null
  and alike('Ana', 'Ruiz-Lopez', '2015-04-05', 'Ana', 'Ruiz', '2015-04-05') is not null, 'nor a short first name, a swapped name or one of two last names');
select t_ok(alike('Ana', 'Ruiz', '2015-04-05', 'Ana', 'Ruiz', '2015-05-04') is not null and alike('Ana', 'Ruiz', '2015-04-05', 'Ana', 'Ruiz', '2016-04-05') is not null, 'nor a day and month swapped, or a year off by one');
select t_ok(alike('Ana', 'Ruiz', '2015-04-05', 'Ana', 'Ruiz', '2012-11-20') is null and alike('Ana', 'Ruiz', '2015-04-05', 'Ben', 'Ruiz', '2015-04-05') is null and alike('Ana', 'Ruiz', '2015-04-05', 'Ana', 'Cole', '2015-04-05') is null, 'Two people who share a name, and twins, are left alone');
update students set status = 'withdrawn', withdrawn_on = current_date - 10 where id = :'CAL';
update enrollments set exited_on = current_date - 10 where student = :'CAL';

set role authenticated;
-- Cal left, and the family registers again at the other campus
select go(:'STUD');
select start_registration(jsonb_build_object('first_name', 'CAL', 'last_name', 'Other', 'birth_date', '2016-07-01', 'grade', '4', 'campus', :'OAK', 'adult_name', 'Carl Other', 'adult_email', 'carl@example.org')) ->> 'id' as r1 \gset
select submit_registration(:'r1');
select go(:'PRN2');
select registration_matches(:'r1') as m \gset
select t_ok(jsonb_array_length(:'m'::jsonb -> 'matches') = 1 and :'m'::jsonb -> 'matches' -> 0 ->> 'why' = 'Same name and birth date' and not (:'m'::jsonb -> 'matches' -> 0 ->> 'mine')::boolean and not (:'m'::jsonb -> 'matches' -> 0 ?| array['name', 'number', 'grade']) and :'m'::jsonb -> 'matches' -> 0 ->> 'left_on' is null, 'Oak is told the student may already be in the district, at another campus');
select decide_registration(:'r1', true) as d \gset
select t_ok((:'d'::jsonb ->> 'look')::boolean and :'d'::jsonb ->> 'reason' like '1 student here could be%', 'and can''t approve without an answer');
select t_ok(not t_allowed(decide_registration(:'r1', true, null, :'AVA')), 'It can''t be tied to a student who doesn''t match');
select decide_registration(:'r1', true, null, :'CAL') as d \gset
select t_ok((:'d'::jsonb ->> 'came_back')::boolean and :'d'::jsonb ->> 'student' = :'CAL', 'Cal comes back as Cal');
reset role;
select t_ok((select count(*) from students where last_name = 'Other') = 1 and (select count(*) from enrollments where student = :'CAL') = 2 and (select local_id || status from students where id = :'CAL') = 'S-1002enrolled', 'with one record, one number and both enrollments');
select t_ok((select count(*) from student_guardians where student = :'CAL' and not is_primary and not identity_verified) = 1, 'The adult on the form joins the record unverified');
set role authenticated;

-- Someone who only looks alike
select go(:'STUD');
select start_registration(jsonb_build_object('first_name', 'Ben', 'last_name', 'Sample', 'birth_date', '2013-05-02', 'grade', '7', 'campus', :'OAK')) ->> 'id' as r2 \gset
select submit_registration(:'r2');
select go(:'PRN2');
select t_ok(not t_allowed(decide_registration(:'r2', true, null, :'BEN')), 'A student who is enrolled now is transferred, not enrolled twice');
select t_ok(t_allowed(decide_registration(:'r2', true, null, null, true)), 'Said to be someone new, the registration goes through');
select t_ok(same_students() -> 'pairs' = '[]', 'and the pair isn''t raised again');

-- Pairs already here
reset role;
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values ('f0000000-0000-0000-0000-0000000000a1', 'S-9001', 'Áva', 'Sample', '2016-03-09', '4', :'OAK');
set role authenticated;
select go(:'SEC');
select same_students() as p \gset
select t_ok(jsonb_array_length(:'p'::jsonb -> 'pairs') = 1 and :'p'::jsonb -> 'pairs' -> 0 -> 'b' ->> 'campus' is not null, 'Two records of one child show at either campus');
select t_ok(not t_allowed(mark_students_differ(:'BEN', 'f0000000-0000-0000-0000-0000000000a1')), 'A campus marks only pairs it covers');
select mark_students_differ('f0000000-0000-0000-0000-0000000000a1', :'AVA');
select t_ok(same_students() -> 'pairs' = '[]', 'Marked as two people, the pair leaves the list');
select go(:'TCH');
select t_ok(not t_allowed(same_students()), 'A teacher doesn''t see it');
