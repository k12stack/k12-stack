-- fixture: none
-- 0830: changing, deleting and stopping work, another day for one student, and copies whose dates come out right.
\i stacks/learning/tests/classroom_setup.sql
reset role;
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
create function pg_temp.mark(p_a uuid, p_s uuid) returns jsonb language sql security definer as $$ select jsonb_build_object('score', trim_scale(g.score), 'off', trim_scale(g.late_percent), 'missing', g.missing, 'late', (select late from submissions s where s.assignment = p_a and s.student = p_s)) from grades g where g.assignment = p_a and g.student = p_s $$;
select pg_temp.set_to('lms_late_percent_per_day', '10'), pg_temp.set_to('lms_default_due_time', '"23:59"') \g /dev/null
create function pg_temp.state(p_a uuid, p_s uuid) returns text language sql security definer as $$ select _work_state(p_a, p_s) $$;
create function pg_temp.today() returns date language sql security definer as $$ select (now() at time zone _tz())::date $$;
set role authenticated;

-- ===== Change it before anyone starts =====
select save_assignment(:'cls', 'Practise set 1', 'Do it', 'Daily work', 20, null, pg_temp.today() - 1, array[:'s1']::uuid[], true) ->> 'id' as w1 \gset
select t_ok(t_allowed(change_assignment(:'w1', 'Practice set 1', 'Do all six', 'Assessments', 25, pg_temp.today() - 1, array[:'s1', :'s2']::uuid[], 'online')), 'The teacher fixes a typo, the directions, the category, the points and the TEKS');
select t_ok((assignment_editor(:'w1') -> 'work') @> jsonb_build_object('title', 'Practice set 1', 'instructions', 'Do all six', 'category', 'Assessments', 'points', 25, 'due_on', pg_temp.today() - 1, 'submission_type', 'online')
   and jsonb_array_length(assignment_editor(:'w1') -> 'work' -> 'standards') = 2 and (assignment_editor(:'w1') ->> 'can_delete')::boolean, 'and the form opens with what is there now');
select t_ok(change_assignment(:'w1', ' ', null, null, 25, null, '{}', 'online') ->> 'reason' ~ 'title' and change_assignment(:'w1', 'x', null, 'Nope', 25, null, '{}', 'online') ->> 'reason' ~ 'no category' and not t_allowed(change_assignment(:'w1', 'x', null, null, -1, null, '{}', 'online')), 'A title is needed, the category is one of the class''s and points are not below zero');
select who(:'TCH2');
select t_ok(not t_allowed(change_assignment(:'w1', 'Mine', null, null, 1, null, '{}', 'online')) and not t_allowed(assignment_editor(:'w1')) and not t_allowed(delete_assignment(:'w1')) and not t_allowed(stop_assignment(:'w1')) and not t_allowed(give_student_date(:'w1', :'AVA', pg_temp.today() + 3)) and not t_allowed(copy_assignment(:'w1', :'cls')), 'Another teacher can do none of it');

-- ===== Work and grades exist =====
select who(:'SA');
select t_ok((submit_work(:'w1', 'My work') ->> 'late')::boolean, 'Ava turns it in a day late');
select who(:'TCH');
select t_ok((grade_work(:'w1', :'AVA', 20, null, jsonb_build_object(:'s1', 3)) ->> 'late_percent')::numeric = 10 and t_allowed(grade_work(:'w1', :'BO', p_missing => true)), 'She earns 20 of 25 less 10% for a day; Bo is marked missing');
select t_ok((assignment_editor(:'w1') -> 'so_far') @> '{"turned_in": 1, "graded": 1, "scored": 1, "started": 2}' and not (assignment_editor(:'w1') ->> 'can_delete')::boolean, 'The form says how far the class is');
select t_ok(change_assignment(:'w1', 'Practice set 1', null, 'Assessments', 25, pg_temp.today() - 1, array[:'s1']::uuid[], 'in_class') ->> 'reason' ~ 'already turned this in', 'How it is turned in stays once someone has');
select t_ok(change_assignment(:'w1', 'Practice set 1', null, 'Assessments', 25, pg_temp.today() - 1, array[:'s2']::uuid[], 'online') ->> 'reason' ~ 'T3.1', 'A TEKS with a level on it stays');
select t_ok(change_assignment(:'w1', 'Practice set 1', null, 'Assessments', null, pg_temp.today() - 1, array[:'s1']::uuid[], 'online') ->> 'reason' ~ 'needs points' and change_assignment(:'w1', 'Practice set 1', null, 'Assessments', 5, pg_temp.today() - 1, array[:'s1']::uuid[], 'online') ->> 'reason' ~ 'twice', 'Scores need points, and points that fit them');
select t_ok((change_assignment(:'w1', 'Practice set 1', null, 'Assessments', 50, pg_temp.today() - 1, array[:'s1']::uuid[], 'online', 'percent') ->> 'regraded')::int = 1 and pg_temp.mark(:'w1', :'AVA') @> '{"score": 40, "off": 10}', 'Keeping the percent, 20 of 25 becomes 40 of 50');
select t_ok(t_allowed(change_assignment(:'w1', 'Practice set 1', null, 'Assessments', 40, pg_temp.today() - 1, array[:'s1']::uuid[], 'online')) and pg_temp.mark(:'w1', :'AVA') @> '{"score": 40}'
   and (select (s ->> 'average')::numeric from jsonb_array_elements(class_gradebook(:'cls') -> 'students') s where s ->> 'id' = :'AVA') = 90, 'Keeping the points, 40 of 50 becomes 40 of 40, and the average follows (90 after the late rule)');
select t_ok(t_allowed(change_assignment(:'w1', 'Practice set 1', null, 'Assessments', 40, pg_temp.today() + 3, array[:'s1']::uuid[], 'online')) and pg_temp.mark(:'w1', :'AVA') @> '{"off": 0, "late": false}' and not (pg_temp.mark(:'w1', :'BO') ->> 'missing')::boolean and pg_temp.state(:'w1', :'BO') = 'not_started', 'A later due date: her work is no longer late and Bo''s isn''t missing yet');
select t_ok(t_allowed(change_assignment(:'w1', 'Practice set 1', null, 'Assessments', 40, pg_temp.today() - 2, array[:'s1']::uuid[], 'online')) and pg_temp.mark(:'w1', :'AVA') @> '{"off": 20, "late": true}' and pg_temp.state(:'w1', :'BO') = 'missing', 'and an earlier one makes it two days late');
select t_ok(t_allowed(waive_late(:'w1', :'AVA', true)) and t_allowed(change_assignment(:'w1', 'Practice set 1', null, 'Assessments', 40, pg_temp.today() - 1, array[:'s1']::uuid[], 'online')) and pg_temp.mark(:'w1', :'AVA') @> '{"off": 0}', 'What the teacher took off stays off');
select t_ok(t_allowed(waive_late(:'w1', :'AVA', false)), 'He puts the late rule back');

-- ===== Another day for one student =====
select t_ok(t_allowed(give_student_date(:'w1', :'BO', pg_temp.today() + 5)) and pg_temp.state(:'w1', :'BO') = 'not_started' and pg_temp.mark(:'w1', :'AVA') @> '{"late": true}', 'Bo gets five more days and nobody else does');
select t_ok((select s ->> 'due_on' from jsonb_array_elements(assignment_editor(:'w1') -> 'students') s where s ->> 'id' = :'BO')::date = pg_temp.today() + 5, 'The form shows his day');
select t_ok(t_allowed(give_student_date(:'w1', :'AVA', pg_temp.today())) and pg_temp.mark(:'w1', :'AVA') @> '{"late": false, "off": 0}', 'A day given after it came in late takes the lateness back');
select t_ok(t_allowed(give_student_date(:'w1', :'AVA')) and pg_temp.mark(:'w1', :'AVA') @> '{"late": true, "off": 10}', 'and taking the day back puts it on again');
select t_ok((select s ->> 'due_on' from jsonb_array_elements(assignment_editor(:'w1') -> 'students') s where s ->> 'id' = :'AVA') is null, 'She has the class''s day again');
select t_ok(not t_allowed(give_student_date(:'w1', :'BO', pg_temp.today() - 1)) and not t_allowed(give_student_date(:'w1', '00000000-0000-0000-0000-000000000099', pg_temp.today() + 1)), 'Not a day gone by, and only this class''s students');
reset role; update assignment_overrides set extra_attempts = 2 where assignment = :'w1' and student = :'BO'; set role authenticated;
select give_student_date(:'w1', :'BO') \g /dev/null
reset role; select t_ok((select extra_attempts = 2 and due_at is null from assignment_overrides where assignment = :'w1' and student = :'BO'), 'Extra quiz tries stay when the day goes'); set role authenticated;
select save_assignment(:'cls', 'Early day', 'Ahead of time', 'Daily work', 10, null, pg_temp.today() + 2, '{}', true) ->> 'id' as w3 \gset
select t_ok(t_allowed(give_student_date(:'w3', :'AVA', pg_temp.today() + 9)), 'A later day can be given before the work is due');
select who(:'SA');
select t_ok((select max((t ->> 'due_at')::timestamptz at time zone 'America/Chicago')::date from jsonb_path_query(my_todo(), '$.** ? (@.title == "Early day")') t) = pg_temp.today() + 9, 'and she sees her own day');
select who(:'TCH');

-- ===== Delete, or stop giving it =====
select t_ok(delete_assignment(:'w1') ->> 'stop' = 'true' and not t_allowed(delete_assignment(:'w1')), 'Work with grades on it is not deleted; stopping is offered');
select t_ok((stop_assignment(:'w1') ->> 'kept')::int = 1 and pg_temp.state(:'w1', :'BO') = 'not_assigned', 'Stopped, it is only Ava''s, who has a grade');
select t_ok((select (s ->> 'average')::numeric from jsonb_array_elements(class_gradebook(:'cls') -> 'students') s where s ->> 'id' = :'AVA') = 90 and (select (a ->> 'stopped')::boolean from jsonb_array_elements(class_gradebook(:'cls') -> 'assignments') a where a ->> 'id' = :'w1'), 'her grade still counts, and the gradebook says it is stopped');
select who(:'SB');
select t_ok(my_todo()::text !~ 'Practice set 1' and not t_allowed(submit_work(:'w1', 'Late work')), 'Bo isn''t asked for it any more');
select who(:'TCH');
select t_ok(not t_allowed(stop_assignment(:'w1')) and t_allowed(stop_assignment(:'w1', false)) and pg_temp.state(:'w1', :'BO') = 'missing' and not t_allowed(stop_assignment(:'w1', false)), 'He gives it again, to everyone as before');
select save_assignment(:'cls', 'Never mind', 'x', 'Daily work', 10, null, pg_temp.today() + 1, '{}', true) ->> 'id' as w2 \gset
select save_unit(:'cls', 'Fractions', null, true) ->> 'id' as u1 \gset
select save_class_item(:'cls', 'work', null, :'u1', p_assignment => :'w2') ->> 'id' as i2 \gset
select t_ok(t_allowed(delete_assignment(:'w2')), 'Work nobody started is deleted');
select t_ok(not exists (select 1 from assignments where id = :'w2') and class_page(:'cls')::text !~ 'Never mind', 'and leaves the class page');

-- ===== Copies =====
select who(:'PRIN');
select save_class('MATH3', 'RBE', '2027-28', '01', '1', 'terry@d.example') ->> 'id' as c2 \gset
select who(:'TCH');
reset role;
-- A Tuesday before the clocks go back, 11:59 PM, and one before they go forward
insert into assignments (class, title, points, status, created_by, due_at) values (:'cls', 'Fall work', 10, 'draft', :'TCH', '2026-10-20 23:59'::timestamp at time zone 'America/Chicago'),
  (:'cls', 'Spring work', 10, 'draft', :'TCH', '2027-03-09 23:59'::timestamp at time zone 'America/Chicago');
set role authenticated;
set timezone = 'UTC';   -- as the live server
select copy_class(:'cls', :'c2', 14) as c \gset
reset role;
select t_ok((select (due_at at time zone 'America/Chicago')::text from assignments where class = :'c2' and title = 'Fall work') = '2026-11-03 23:59:00' and (select (due_at at time zone 'America/Chicago')::text from assignments where class = :'c2' and title = 'Spring work') = '2027-03-23 23:59:00',
  'Fourteen days later is the same time of day on both sides of a time change (it was an hour off, and the spring one a day)');
select t_ok((select count(*) from assignments where class = :'c2') = 4 and (select count(*) from assignments where class = :'c2' and due_at is null) = 0 and jsonb_typeof(:'c'::jsonb -> 'off_days') = 'array', 'Every date moved');
set role authenticated;
select copy_assignment(:'w3', :'cls', 7) as one \gset
select t_ok(t_allowed(:'one') and (assignment_editor((:'one'::jsonb ->> 'id')::uuid) -> 'work') @> jsonb_build_object('title', 'Early day', 'status', 'draft', 'category', 'Daily work', 'due_on', pg_temp.today() + 9), 'One assignment is copied a week on, as a draft');
select t_ok((assignment_editor((copy_assignment(:'w3', :'c2') ->> 'id')::uuid) -> 'work' ->> 'due_on') is null, 'With no days given the copy has no date, for the teacher to set');
select t_ok((select count(*) from jsonb_array_elements(copy_assignment(:'w3', :'cls', ((6 - extract(isodow from pg_temp.today() + 2)::int + 7) % 7)::int) -> 'off_days')) = 1, 'A date that lands on a Saturday is pointed out');
select t_ok(not t_allowed(copy_assignment(:'w3', :'cls', 5000)), 'and the days have a limit');
select t_ok(t_error('select _lateness_again(null)') ~ 'permission' and t_error('select _work_so_far(null)') ~ 'permission', 'The workings are closed');
