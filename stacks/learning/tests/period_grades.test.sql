-- fixture: none
-- A grading period's grade is the average of that period's work (0781), not the class so far.
\i stacks/student/tests/sis_fixture.sql
\set P1 'f5000000-0000-0000-0000-000000000001'
\set P2 'f5000000-0000-0000-0000-000000000002'
insert into grading_periods (id, year, seq, name, starts_on, ends_on, status) values (:'P1', :'YEAR', 1, 'First nine weeks', current_date - 100, current_date - 40, 'Closed'),
  (:'P2', :'YEAR', 2, 'Second nine weeks', current_date - 39, current_date + 20, 'Open');
delete from grading_categories where class = :'CLS';
insert into grading_categories (id, class, name, weight) values ('f6000000-0000-0000-0000-000000000001', :'CLS', 'Tests', 60), ('f6000000-0000-0000-0000-000000000002', :'CLS', 'Daily', 40);
create function pg_temp.work(p_n int, p_cat int, p_due int, p_ava numeric, p_cal numeric) returns void language plpgsql as $$
declare id_ uuid := ('f7000000-0000-0000-0000-0000000000' || lpad(p_n::text, 2, '0'))::uuid;
begin
  insert into assignments (id, class, title, category, points, status, publish_at, due_at, created_by)
    values (id_, (select id from classes where section = '01' limit 1), 'Work ' || p_n, ('f6000000-0000-0000-0000-00000000000' || p_cat)::uuid, 100, 'published', now() - interval '99 days',
            case when p_due is not null then ((current_date - p_due) + time '12:00') at time zone _tz() end, (select person from class_staff limit 1));
  insert into grades (assignment, student, score, graded_by, graded_at) select id_, s.id, v.score, (select person from class_staff limit 1), now() from (values ('Ava', p_ava), ('Cal', p_cal)) v(n, score) join students s on s.first_name = v.n where v.score is not null;
end $$;
select pg_temp.work(1, 1, 70, 60, 100), pg_temp.work(2, 2, 60, 60, 100), pg_temp.work(3, 1, 20, 90, 50), pg_temp.work(4, 2, 10, 100, null), pg_temp.work(5, 2, null, 80, null) \g /dev/null
select t_ok(_period_average(:'CLS', :'AVA', null, null) = _class_average(:'CLS', :'AVA', false) and _period_average(:'CLS', :'CAL', null, null) = _class_average(:'CLS', :'CAL', false),
            'With no days it is the gradebook''s own average');
select t_ok(_period_average(:'CLS', :'AVA', current_date - 100, current_date - 40) = 60 and _period_average(:'CLS', :'AVA', current_date - 39, current_date + 20) = 90,
            'Each period has its own: 60 in the first, and 60% of 90 with 40% of 90 in the second');
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false) \g /dev/null
select t_ok(t_allowed(post_class_grades(:'CLS', :'P2')), 'The teacher posts the second nine weeks');
reset role;
select t_ok((select grade from posted_grades where student = :'AVA' and period = :'P2') = 90 and (select grade from posted_grades where student = :'CAL' and period = :'P2') = 50,
            'and Student Records gets that period''s grade, without the first nine weeks in it');
insert into assignment_overrides (assignment, student, due_at) values ('f7000000-0000-0000-0000-000000000003', :'AVA', ((current_date - 50) + time '12:00') at time zone _tz());
select t_ok(_period_average(:'CLS', :'AVA', current_date - 100, current_date - 40) = 69, 'Work with another day for one student counts in the period that day falls in');
delete from assignment_overrides;
update grading_categories set drop_lowest = 1 where name = 'Daily' and class = :'CLS';
select t_ok(_period_average(:'CLS', :'AVA', current_date - 39, current_date + 20) = 94, 'The lowest score left out is the lowest of the period');
insert into academic_sessions (id, name, kind, starts_on, ends_on) values ('a5000000-0000-0000-0000-000000000781', 'Six weeks A', 'grading_period', current_date - 100, current_date - 40), ('a5000000-0000-0000-0000-000000000782', 'Six weeks B', 'grading_period', current_date - 39, current_date - 1);
update courses set academic = true, uil_exempt = false;
set role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'PRIN')::text, false) \g /dev/null
select t_ok((select string_agg(x ->> 'name', ';') from jsonb_array_elements(eligibility_watch('a5000000-0000-0000-0000-000000000781') -> 'students') x) = 'Sample, Ava'
            and (select string_agg(x ->> 'name', ';') from jsonb_array_elements(eligibility_watch('a5000000-0000-0000-0000-000000000782') -> 'students') x) = 'Other, Cal',
            'The extracurricular watch reads the period it was asked about: Ava in the first, Cal in the second');
-- 0785: the gradebook says how the district counts missing work and how many mastery levels it uses
select set_config('request.jwt.claims', jsonb_build_object('sub', :'TCH')::text, false) \g /dev/null
select t_ok(class_gradebook(:'CLS') ->> 'missing_zero' = 'false' and class_gradebook(:'CLS') ->> 'levels' = '4', 'Missing work counts for nothing and there are four levels until the district says otherwise');
reset role; update settings set value = 'true' where key = 'lms_missing_as_zero'; update settings set value = '5' where key = 'lms_mastery_levels'; set role authenticated;
select t_ok(class_gradebook(:'CLS') ->> 'missing_zero' = 'true' and class_gradebook(:'CLS') ->> 'levels' = '5', 'then the gradebook says the district''s own');
