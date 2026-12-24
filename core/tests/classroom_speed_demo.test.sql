-- The faster ways of finding a class's and a student's work (0410) give the same answers as asking piece by piece.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_groups_and_behind.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
-- Shapes the demo doesn't have: excused, marked missing, sent back, graded then turned in again, a draft, more time
create temp table sq as select row_number() over (order by a.id, e.student) n, a.id a, e.student s from assignments a join class_enrollments e on e.class = a.class and (e.ends_on is null or e.ends_on >= current_date);
insert into submissions (assignment, student) select a, s from sq where n % 3 > 0 on conflict do nothing;
insert into grades (assignment, student) select a, s from sq where n % 2 = 0 on conflict do nothing;
update submissions x set state = (array['draft', 'submitted', 'returned'])[1 + (n % 3)::int], submitted_at = case when n % 3 = 1 then now() - make_interval(days => (n % 20)::int) end, late = n % 5 = 0, redo = n % 11 = 0 from sq where sq.a = x.assignment and sq.s = x.student and n % 4 < 3;
update grades x set score = case when n % 7 > 2 then 70 end, excused = n % 13 = 0, missing = n % 7 = 1, feedback = case when n % 7 = 2 then 'Look again' end, graded_at = now() - make_interval(days => (n % 9)::int), released_at = case when n % 4 = 0 then now() end from sq where sq.a = x.assignment and sq.s = x.student and n % 4 < 3;
insert into assignment_overrides (assignment, student, due_at, extra_minutes) select a, s, case when n % 2 = 0 then now() + interval '3 days' end, 30 from sq where n % 17 = 0 on conflict do nothing;

select t_ok((select count(distinct state) from _class_squares(array(select id from classes))) >= 8, 'Every state of a piece of work is here to compare');
select t_ok(not exists (select 1 from _class_squares(array(select id from classes)) q where q.state is distinct from _work_state(q.assignment, q.student) or q.grading_due is distinct from _grading_due(q.assignment, q.student)),
  'A whole class at once gives each square the state and the date that asking one by one gives');
select t_ok(not exists (select 1 from students st cross join lateral _student_work(st.id, true) w where w.state is distinct from _seen_state(w.assignment, st.id) or w.due_at is distinct from _due_for(w.assignment, st.id)
  or (w.score is not null and not _grade_released(w.assignment, st.id))), 'and a student sees the same state as before, and no score before it is out');
select t_ok(not exists (select 1 from class_staff s where (s.class in (select _classes_of(s.person))) is distinct from _teaches(s.class, s.person)), 'A person''s own classes are the ones they teach');
select t_ok((select count(*) from _grading_backlog(array(select id from classes)) where overdue) = (select count(*) from sq join assignments asn on asn.id = sq.a where _visible(asn) and asn.points is not null
  and _work_state(sq.a, sq.s) in ('submitted', 'submitted_late', 'not_graded') and now() > _grading_due(sq.a, sq.s) + make_interval(days => _grading_window())), 'and the work waiting to be graded is the same work');
