-- fixture: none
-- Group work (0685): who is with whom, one piece of work the whole group holds, files that open for them and nobody else, one grade and a
-- different one for one student, moving, joining late and being absent, and what families see.
\i stacks/learning/tests/classroom_setup.sql
reset role;
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
create function pg_temp.path_of(p_file uuid) returns text language sql security definer as $$ select path from learning_files where id = p_file $$;
create function pg_temp.reads(p_file uuid) returns boolean language sql as $$ select learning_file_access(pg_temp.path_of(p_file), false) $$;
create function pg_temp.rows_(p_what text, p_assignment uuid) returns bigint language plpgsql security definer as $$ declare n bigint; begin execute format('select count(*) from %s where assignment = %L', p_what, p_assignment) into n; return n; end $$;
create function pg_temp.grps(p_assignment uuid) returns jsonb language sql as $$ select assignment_groups_of(p_assignment) -> 'groups' $$;
\set SC '50000000-0000-0000-0000-00000000000c'
\set SD '50000000-0000-0000-0000-00000000000d'
\set GC 'e0000000-0000-0000-0000-000000000003'
\set GX 'e0000000-0000-0000-0000-000000000004'
\set CY 'f0000000-0000-0000-0000-000000000003'
\set DEE 'f0000000-0000-0000-0000-000000000004'
insert into auth.users (id) values (:'SC'), (:'SD'), (:'GC'), (:'GX');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, auth_user_id) values
  (:'CY', 'S-1003', 'Cy', 'Quill', current_date - interval '14 years', '3', 'c0000000-0000-0000-0000-000000000001', :'SC'),
  (:'DEE', 'S-1004', 'Dee', 'Marsh', current_date - interval '14 years', '3', 'c0000000-0000-0000-0000-000000000001', :'SD');
insert into guardians (id, auth_user_id, full_name, email) values (:'GC', :'GC', 'Parent C', 'c@example.org'), (:'GX', :'GX', 'Grandparent X', 'x@example.org');
insert into student_guardians (student, guardian, relationship, identity_verified, is_primary) values (:'CY', :'GC', 'parent', true, true);
set role authenticated;
select who(:'PRIN'); select enroll_student(:'cls', 'S-1003'), enroll_student(:'cls', 'S-1004');
select who(:'TCH');
select save_assignment(:'cls', 'Build a bridge', 'Together', 'Daily work', 20, null, current_date + 5, '{}', true) ->> 'id' as w1 \gset

-- ===== Putting students in groups =====
select who(:'TCH2');
select t_ok(not t_allowed(set_assignment_groups(:'w1', jsonb_build_array(jsonb_build_object('students', ids(:'AVA'))))) and not t_allowed(assignment_groups_of(:'w1')) and not t_allowed(suggest_groups(:'w1', 2)), 'Another teacher can''t make, read or shuffle the groups');
select who(:'SA');
select t_ok(not t_allowed(set_assignment_groups(:'w1', '[]')) and not t_allowed(assignment_groups_of(:'w1')), 'nor can a student');
select who(:'TCH');
select t_ok((select count(*) = 2 and min(jsonb_array_length(g -> 'students')) = 2 from jsonb_array_elements(suggest_groups(:'w1', 2) -> 'groups') g), 'Four students shuffled into twos are two groups of two');
select t_ok((select count(*) = 1 and min(jsonb_array_length(g -> 'students')) = 4 from jsonb_array_elements(suggest_groups(:'w1', 3) -> 'groups') g), 'and into threes one group of four, so nobody is left on their own');
select t_ok(not t_allowed(suggest_groups(:'w1', 1)) and pg_temp.grps(:'w1') = '[]', 'A shuffle is only a suggestion: nothing is saved');
select t_ok(set_assignment_groups(:'w1', jsonb_build_array(jsonb_build_object('students', jsonb_build_array(:'AVA', :'BO')), jsonb_build_object('students', jsonb_build_array(:'BO')))) ->> 'reason' ~ 'Bo Sample is in two groups', 'One student is in one group');
select t_ok(not t_allowed(set_assignment_groups(:'w1', jsonb_build_array(jsonb_build_object('students', jsonb_build_array('00000000-0000-0000-0000-000000000099'))))) and not t_allowed(set_assignment_groups(:'w1', '[]')), 'and only the class''s own students');
select who(:'SA'); select t_ok(t_allowed(save_draft(:'w1', 'Ava had started alone')), 'Ava starts before there are groups');
select who(:'TCH');
select set_assignment_groups(:'w1', jsonb_build_array(jsonb_build_object('name', 'Bridge crew', 'students', jsonb_build_array(:'AVA', :'BO')), jsonb_build_object('name', '', 'students', jsonb_build_array(:'CY')))) as r \gset
select t_ok((:'r'::jsonb ->> 'groups')::int = 2 and (:'r'::jsonb ->> 'alone')::int = 1, 'Two groups, and Dee is in none yet');
select g ->> 'id' as g1 from jsonb_array_elements(pg_temp.grps(:'w1')) g where g ->> 'name' = 'Bridge crew' \gset
select g ->> 'id' as g2 from jsonb_array_elements(pg_temp.grps(:'w1')) g where g ->> 'name' = 'Group 2' \gset
select t_ok((select s ->> 'group' from jsonb_array_elements(assignment_groups_of(:'w1') -> 'students') s where s ->> 'name' = 'Marsh, Dee') is null and grading_desk(:'w1')::text ~ 'Bridge crew', 'The editor and the grading desk show who is where');

-- ===== What members see of each other =====
select who(:'SA');
select my_work_detail(:'w1') as m \gset
select t_ok(:'m'::jsonb -> 'group' ->> 'name' = 'Bridge crew' and :'m'::jsonb -> 'group' -> 'members' = '["Bo S."]', 'Ava sees Bo S., a first name and an initial');
select t_ok((:'m'::jsonb -> 'group')::text !~ 'Sample|S-1002|Cy' and :'m'::jsonb::text !~ :'BO', 'and nothing more about him, and nothing of the other group');
select t_ok(:'m'::jsonb -> 'put_aside' ->> 'body' = 'Ava had started alone' and :'m'::jsonb -> 'work' ->> 'body' is null, 'What she started alone is set aside for her, and is not the group''s');
select who(:'SB');
select t_ok(my_work_detail(:'w1')::text !~ 'started alone', 'Bo never sees it');

-- ===== One piece of work =====
select save_group_work(:'w1', 0, 'Bo writes the plan') as r \gset
select t_ok((:'r'::jsonb ->> 'saved')::boolean and (:'r'::jsonb ->> 'edits')::int = 1, 'Bo writes something');
select who(:'SA');
select put_file('plan.pdf', 'ava plan', 100, :'w1', null) as fa \gset
select save_group_work(:'w1', 0, 'Ava did not see that') as r \gset
select t_ok((:'r'::jsonb ->> 'changed')::boolean and not (:'r'::jsonb ->> 'saved')::boolean and :'r'::jsonb ->> 'by' = 'Bo S.' and :'r'::jsonb -> 'work' ->> 'body' = 'Bo writes the plan', 'Ava has an old copy: nothing is written over, and she is told who changed it');
select t_ok((save_group_work(:'w1', 1, 'Bo writes the plan. Ava draws it.', ids(:'fa')) ->> 'saved')::boolean, 'With the new one in front of her she adds a file and a line');
select who(:'SB');
select my_work_detail(:'w1') as m \gset
select t_ok(:'m'::jsonb -> 'work' ->> 'body' ~ 'Ava draws it' and :'m'::jsonb -> 'work' -> 'files' -> 0 ->> 'id' = :'fa' and :'m'::jsonb -> 'group' ->> 'changed_by' = 'Ava S.' and :'m'::jsonb -> 'group' -> 'added' ->> :'fa' = 'Ava S.', 'Bo has it, and who added what');
select t_ok(pg_temp.reads(:'fa'), 'Ava''s file opens for Bo');
select t_ok((save_group_work(:'w1', 2, null, ids(:'fa')) ->> 'saved')::boolean, 'and stays when he saves');
-- Everyone outside the group
select who(:'SC');
select t_ok(not pg_temp.reads(:'fa') and my_work_detail(:'w1')::text !~ 'plan', 'Cy, in another group, can''t open the file or read a word');
select t_ok(not t_allowed(save_draft(:'w1', null, ids(:'fa'))) and not t_allowed(submit_work(:'w1', 'x', ids(:'fa'))), 'or put it on his own work by its number');
select t_ok(not t_allowed(save_draft(:'w1', null, jsonb_build_array(jsonb_build_object('sha256', encode(sha256('ava plan'), 'hex'))))), 'or by its fingerprint');
select who(:'SD');
select t_ok(not pg_temp.reads(:'fa') and (my_work_detail(:'w1') -> 'group' ->> 'alone')::boolean, 'Nor can Dee, who is in no group');
select who(:'TCH2'); select t_ok(not pg_temp.reads(:'fa'), 'nor another teacher');
select who(:'GB'); select t_ok(pg_temp.reads(:'fa'), 'Bo''s parent opens it: it is on Bo''s work');
select who(:'GC'); select t_ok(not pg_temp.reads(:'fa'), 'and Cy''s parent doesn''t');
select who(:'SB'); select t_ok(learning_file_access(replace(pg_temp.path_of(:'fa'), encode(sha256('ava plan'), 'hex'), encode(sha256('other'), 'hex')), true) is not true, 'Bo can''t store a file in Ava''s name');
reset role; select t_ok((select count(*) from submissions where assignment = :'w1' and body like 'Bo writes%') = 2, 'Two copies, one for each member'); set role authenticated;

-- ===== Turned in by one, for all =====
select who(:'SB');
select submit_work_later(:'w1', 'mark-group-kept-0001', now(), 'phone', 'Bo wrote over everybody') as r \gset
select t_ok(not (:'r'::jsonb ->> 'allowed')::boolean and :'r'::jsonb ->> 'why' = 'group' and my_work_detail(:'w1') -> 'work' ->> 'body' not like '%over everybody%', 'Work a phone kept without a signal is not sent for a group, and nothing is written over');
select t_ok(t_allowed(save_group_work(:'w1', 3, p_turn_in => true)), 'Bo turns it in');
select who(:'SA');
select my_work_detail(:'w1') as m \gset
select t_ok(:'m'::jsonb ->> 'state' = 'submitted' and :'m'::jsonb -> 'group' ->> 'turned_in_by' = 'Bo S.' and :'m'::jsonb -> 'work' ->> 'receipt' is not null and (:'m'::jsonb ->> 'can_take_back')::boolean, 'It is turned in for Ava too, and says by whom');
select t_ok(not t_allowed(submit_work(:'w1', 'again')) and not t_allowed(save_draft(:'w1', 'again')), 'She can''t turn it in twice or change it now');
select t_ok((student_home() -> 'todo')::text !~ 'Build a bridge', 'and it is off her list');
select t_ok(t_allowed(unsubmit_work(:'w1')), 'She takes it back'); select who(:'SB');
select t_ok(my_work_detail(:'w1') ->> 'state' = 'draft', 'for Bo as well');
select t_ok(t_allowed(submit_work(:'w1')), 'An older app turns it in the old way'); select who(:'SA');
select t_ok(my_work_detail(:'w1') ->> 'state' = 'submitted' and jsonb_array_length(my_work_detail(:'w1') -> 'history') = 2, 'and it reaches the group all the same, every try kept');

-- ===== Comments, the pen and a recording reach every member =====
select who(:'TCH');
select t_ok((student_work(:'w1', :'BO') -> 'group' -> 'added' ->> :'fa') = 'Ava Sample' and jsonb_array_length(student_work(:'w1', :'BO') -> 'group' -> 'members') = 2, 'The teacher sees who added what');
select add_work_comment(:'w1', :'BO', 'Strong plan', :'fa', 1, 0.5, 0.5) ->> 'id' as c1 \gset
select t_ok(jsonb_array_length(student_work(:'w1', :'AVA') -> 'comments') = 1 and jsonb_array_length(student_work(:'w1', :'BO') -> 'comments') = 1 and jsonb_array_length(student_work(:'w1', :'CY') -> 'comments') = 0, 'A comment on Bo''s copy, about Ava''s file, is on both and on nobody else''s');
select t_ok(t_allowed(save_work_marks(:'w1', :'BO', :'fa', 1, '[{"t":"pen","c":"red","w":0.005,"p":[0.1,0.1,0.2,0.2]}]')) and jsonb_array_length(student_work(:'w1', :'AVA') -> 'marks') = 1 and jsonb_array_length(student_work(:'w1', :'BO') -> 'marks') = 1, 'So is a line drawn on it');
select t_ok(not t_allowed(save_work_marks(:'w1', :'CY', :'fa', 1, '[]')) and not t_allowed(add_work_comment(:'w1', :'CY', 'x', :'fa')), 'not on Cy''s work, where that file isn''t');
select voice_comment_path(:'w1', :'BO', 'wav', encode(sha256('voice'), 'hex'), 500) ->> 'path' as vp \gset
insert into storage.objects (bucket_id, name) values ('learning-files', :'vp');
select t_ok(t_allowed(add_voice_comment(:'w1', :'BO', :'vp', 500, 5, 'Nice joints')), 'He says one out loud');
select who(:'SA');
select t_ok(jsonb_array_length(my_work_detail(:'w1') -> 'comments') = 0 and jsonb_array_length(my_work_detail(:'w1') -> 'marks') = 0 and not learning_file_access(:'vp', false), 'None of it shows until there is a grade');

-- ===== One grade, and a different one for one student =====
select who(:'TCH2'); select t_ok(not t_allowed(grade_group(:'w1', :'AVA', 1)), 'Another teacher can''t grade the group');
select who(:'TCH');
select t_ok(not t_allowed(grade_group(:'w1', :'DEE', 10)) and grade_group(:'w1', :'AVA', 99) ->> 'reason' ~ 'from 0 to' and pg_temp.rows_('grades', :'w1') = 0, 'Someone in no group has no group grade, and a bad score is given to nobody');
select grade_group(:'w1', :'AVA', 18, 'Good work, both of you') as r \gset
select t_ok((:'r'::jsonb ->> 'students')::int = 2 and :'r'::jsonb -> 'kept' = '[]', 'Graded once, for two');
select g as gb from class_gradebook(:'cls') g \gset
select t_ok((select count(*) from jsonb_array_elements(:'gb'::jsonb -> 'students') s where (s -> 'work' -> :'w1' ->> 'score')::numeric = 18) = 2 and (select s -> 'work' -> :'w1' ->> 'score' from jsonb_array_elements(:'gb'::jsonb -> 'students') s where s ->> 'id' = :'CY') is null, 'The gradebook has it for each of them, and not for Cy');
select t_ok(t_allowed(grade_work(:'w1', :'BO', 12, 'Your part was late')) and (student_work(:'w1', :'BO') -> 'group' ->> 'own')::boolean, 'Bo gets a different score');
select grade_group(:'w1', :'AVA', 19, 'Better than I said') as r \gset
select t_ok(:'r'::jsonb -> 'kept' = '["Bo Sample"]' and (student_work(:'w1', :'BO') -> 'grade' ->> 'score')::numeric = 12 and (student_work(:'w1', :'AVA') -> 'grade' ->> 'score')::numeric = 19, 'A new grade for the group leaves his alone, and says so');
select t_ok((grade_group(:'w1', :'AVA', 17, 'All of you', p_everyone => true) ->> 'students')::int = 2 and not (student_work(:'w1', :'BO') -> 'group' ->> 'own')::boolean, 'unless the teacher asks for everyone');
select grade_work(:'w1', :'BO', 12, 'Your part was late');
-- Each sees their own
select who(:'SA');
select my_work_detail(:'w1') as m \gset
select t_ok((:'m'::jsonb -> 'grade' ->> 'score')::numeric = 17 and :'m'::jsonb::text !~ 'Your part was late' and :'m'::jsonb -> 'group' ->> 'members' !~ '12', 'Ava sees her own grade, and nothing of Bo''s');
select t_ok(jsonb_array_length(:'m'::jsonb -> 'comments') = 2 and jsonb_array_length(:'m'::jsonb -> 'marks') = 1 and learning_file_access(:'vp', false), 'with the comments, the pen and the recording');
select t_ok(unsubmit_work(:'w1') ->> 'reason' ~ 'Nothing to take back|already graded', 'Graded work isn''t taken back');
select who(:'SC'); select t_ok(not learning_file_access(:'vp', false), 'Cy can''t hear it');
select who(:'GB');
select family_work_detail(:'BO', :'w1') as m \gset
select t_ok((:'m'::jsonb -> 'grade' ->> 'score')::numeric = 12 and :'m'::jsonb -> 'group' ->> 'others' = '1' and :'m'::jsonb::text !~ 'Ava S|Sample|All of you' and learning_file_access(:'vp', false), 'Bo''s parent sees Bo''s grade with the group''s work, and no other child''s name or grade');
select t_ok(family_screen(:'BO', 'Work', :'w1')::text ~ 'Done in a group with 1 other student' and family_screen(:'BO', 'Work', :'w1')::text ~ 'Turned in by' and family_screen(:'BO', 'Work', :'w1')::text !~ 'Ava S', 'The same on the phone');
select t_ok(not t_allowed(family_work_detail(:'AVA', :'w1')), 'and can''t open Ava''s');
reset role;
-- A court order closes one parent's reach: it closes the group's file with it
update student_guardians set active = false where student = :'BO' and guardian = :'GB'; set role authenticated;
select t_ok(not pg_temp.reads(:'fa') and not learning_file_access(:'vp', false), 'A parent who may no longer see Bo''s work can''t open the group''s file or recording');
reset role; update student_guardians set active = true where student = :'BO' and guardian = :'GB'; set role authenticated;
select who(:'TCH');
select t_ok(t_allowed(remove_work_comment(:'c1')) and jsonb_array_length(student_work(:'w1', :'AVA') -> 'comments') = 1 and jsonb_array_length(student_work(:'w1', :'BO') -> 'comments') = 1, 'A comment taken down is down for both');

-- ===== Sent back, and fixed =====
select t_ok(t_allowed(return_work(:'w1', :'AVA', 'Label the parts', current_date + 9)) and student_work(:'w1', :'BO') ->> 'state' = 'returned' and student_work(:'w1', :'BO') -> 'work' ->> 'returned_note' = 'Label the parts', 'Sent back once, to both');
select t_ok((student_work(:'w1', :'AVA') -> 'assignment' ->> 'due_at') = (student_work(:'w1', :'BO') -> 'assignment' ->> 'due_at'), 'with the same new date');
select who(:'SB');
select t_ok(t_allowed(save_group_work(:'w1', (my_work_detail(:'w1') -> 'group' ->> 'edits')::int, 'Now labeled', p_turn_in => true)), 'Bo fixes it');
select who(:'SA'); select t_ok(my_work_detail(:'w1') ->> 'state' = 'submitted' and my_work_detail(:'w1') -> 'work' ->> 'body' = 'Now labeled' and not (my_work_detail(:'w1') -> 'work' ->> 'late')::boolean, 'and it is fixed for Ava');

-- ===== Moving, joining late, absent =====
select who(:'TCH');
select t_ok(set_assignment_groups(:'w1', jsonb_build_array(jsonb_build_object('id', :'g1', 'students', jsonb_build_array(:'AVA')), jsonb_build_object('id', :'g2', 'students', jsonb_build_array(:'BO', :'CY')))) ->> 'reason' ~ 'Bo Sample already has a grade on this', 'Someone with a grade stays in their group');
select t_ok(jsonb_array_length((select g -> 'students' from jsonb_array_elements(pg_temp.grps(:'w1')) g where g ->> 'id' = :'g1')) = 2, 'and nothing moved');
select t_ok(set_assignment_groups(:'w1') ->> 'reason' ~ 'groups stay', 'Groups that have turned in work can''t be undone');
select t_ok(t_allowed(set_assignment_groups(:'w1', jsonb_build_array(jsonb_build_object('id', :'g1', 'students', jsonb_build_array(:'AVA', :'BO', :'DEE')), jsonb_build_object('id', :'g2', 'students', jsonb_build_array(:'CY'))))), 'Dee was added late, and joins a group that has turned its work in');
select student_work(:'w1', :'DEE') as m \gset
select t_ok(:'m'::jsonb ->> 'state' = 'submitted' and :'m'::jsonb -> 'work' ->> 'body' = 'Now labeled' and coalesce(:'m'::jsonb -> 'grade' ->> 'score', '') = '' and jsonb_array_length(:'m'::jsonb -> 'comments') = 1, 'She has the work and what was said on it, and waits for a grade of her own');
select who(:'SD'); select t_ok(pg_temp.reads(:'fa') and my_work_detail(:'w1') -> 'group' -> 'members' = '["Ava S.", "Bo S."]', 'The group''s file opens for her now');
select who(:'TCH');
select save_assignment(:'cls', 'Write a play', 'Together', 'Daily work', 10, null, current_date + 3, '{}', true) ->> 'id' as w2 \gset
select t_ok((select count(*) from jsonb_array_elements(assignment_groups_of(:'w2') -> 'earlier')) = 1 and (select string_agg(jsonb_array_length(g -> 'students')::text, ',' order by g ->> 'name') from jsonb_array_elements(suggest_groups(:'w2', null, :'w1') -> 'groups') g) = '3,1', 'The same groups can be used again');
select t_ok(t_allowed(set_assignment_groups(:'w2', jsonb_build_array(jsonb_build_object('name', 'One', 'students', jsonb_build_array(:'AVA', :'BO')), jsonb_build_object('name', 'Two', 'students', jsonb_build_array(:'CY', :'DEE'))))), 'New work, new groups');
select pg_temp.grps(:'w2') -> 0 ->> 'id' as p1, pg_temp.grps(:'w2') -> 1 ->> 'id' as p2 \gset
select who(:'SA'); select put_file('act.pdf', 'act one', 100, :'w2', null) as fb \gset
select save_group_work(:'w2', 0, 'Act one', ids(:'fb'));
select who(:'SC'); select save_group_work(:'w2', 0, 'A tragedy');
select who(:'TCH');
select t_ok(t_allowed(set_assignment_groups(:'w2', jsonb_build_array(jsonb_build_object('id', :'p1', 'students', jsonb_build_array(:'AVA')), jsonb_build_object('id', :'p2', 'students', jsonb_build_array(:'CY', :'DEE', :'BO'))))), 'Bo changes groups before anything is turned in');
select who(:'SB');
select my_work_detail(:'w2') as m \gset
select t_ok(:'m'::jsonb -> 'work' ->> 'body' = 'A tragedy' and :'m'::jsonb -> 'put_aside' = 'null' and not pg_temp.reads(:'fb'), 'He has the new group''s work, and can''t read or open the old one''s any more');
select who(:'SA'); select t_ok(my_work_detail(:'w2') -> 'work' ->> 'body' = 'Act one' and pg_temp.reads(:'fb'), 'which Ava still has');
select who(:'TCH');
select t_ok(t_allowed(set_assignment_groups(:'w2', jsonb_build_array(jsonb_build_object('id', :'p2', 'students', jsonb_build_array(:'CY', :'DEE', :'BO', :'AVA'))))), 'Then her group ends and she joins them');
select who(:'SA'); select t_ok(my_work_detail(:'w2') -> 'work' ->> 'body' = 'A tragedy' and my_work_detail(:'w2') -> 'put_aside' ->> 'body' = 'Act one' and pg_temp.reads(:'fb'), 'What only she had is set aside for her');
select t_ok((save_group_work(:'w2', (my_work_detail(:'w2') -> 'group' ->> 'edits')::int, 'A tragedy, with act one', ids(:'fb')) ->> 'saved')::boolean, 'and she can add it to the group''s work herself');
-- Absent: excused, and the group's grade doesn't touch that
select who(:'TCH'); select grade_work(:'w2', :'DEE', null, null, '{}', true);
select who(:'SC'); select save_group_work(:'w2', (my_work_detail(:'w2') -> 'group' ->> 'edits')::int, p_turn_in => true);
select who(:'SA'); select t_ok(t_allowed(unsubmit_work(:'w2')), 'One excused student doesn''t stop the rest from taking it back'); select submit_work(:'w2');
select who(:'TCH');
select t_ok(grade_group(:'w2', :'CY', 9) -> 'kept' = '["Dee Marsh"]' and student_work(:'w2', :'DEE') ->> 'state' = 'excused', 'Dee was away and stays excused');
reset role; update class_enrollments set ends_on = current_date - 1 where class = :'cls' and student = :'DEE'; set role authenticated;
select who(:'TCH');
select t_ok((select g -> 'students' from jsonb_array_elements(pg_temp.grps(:'w2')) g)::text !~ :'DEE' and (grade_group(:'w2', :'CY', 8) ->> 'students')::int = 3, 'Someone who left the class is out of the group, and the rest go on');

-- ===== Late by your own date =====
reset role; select pg_temp.set_to('lms_late_percent_per_day', '10'), pg_temp.set_to('lms_late_percent_most', '30'); set role authenticated;
select who(:'TCH');
select save_assignment(:'cls', 'Map', 'Together', 'Daily work', 10, null, current_date - 2, '{}', true) ->> 'id' as w3 \gset
select set_assignment_groups(:'w3', jsonb_build_array(jsonb_build_object('students', jsonb_build_array(:'AVA', :'BO', :'CY')))), set_override(:'w3', :'BO', now() + interval '2 days');
select who(:'SA'); select t_ok((submit_work(:'w3', 'A map') ->> 'late')::boolean, 'Ava turns the map in two days late');
select who(:'SB'); select t_ok(not (my_work_detail(:'w3') -> 'work' ->> 'late')::boolean, 'Bo has more time, so he isn''t late');
select t_ok((my_work_detail(:'w3') -> 'group')::text !~ 'late', 'and nobody is told about anyone else''s date');
select who(:'TCH'); select grade_group(:'w3', :'AVA', 10);
select t_ok((student_work(:'w3', :'AVA') -> 'grade' ->> 'counts')::numeric < 10 and (student_work(:'w3', :'BO') -> 'grade' ->> 'counts')::numeric = 10, 'The late rule follows each student''s own date');

-- ===== Kept out =====
select t_ok(set_assignment_groups((save_assignment(:'cls', 'Quiet', 'x', 'Daily work', 10, null, current_date + 1, '{}', true) ->> 'id')::uuid, jsonb_build_array(jsonb_build_object('students', jsonb_build_array(:'AVA'))))->> 'allowed' = 'true', 'A group of one is allowed');
select save_quiz(:'cls', 'Quiz', '[{"kind":"true_false","prompt":"Yes?","answer":true,"points":1}]') ->> 'id' as z1 \gset
select t_ok(set_assignment_groups(:'z1', jsonb_build_array(jsonb_build_object('students', jsonb_build_array(:'AVA')))) ->> 'reason' ~ 'quiz is each student', 'A quiz is each student''s own');
select save_assignment(:'cls', 'Alone first', 'x', 'Daily work', 10, null, current_date + 1, '{}', true) ->> 'id' as w4 \gset
select who(:'SA'); select submit_work(:'w4', 'mine'); select who(:'TCH');
select t_ok(set_assignment_groups(:'w4', jsonb_build_array(jsonb_build_object('students', jsonb_build_array(:'AVA', :'BO')))) ->> 'reason' ~ 'Ava Sample already turned this in alone', 'Work already turned in alone isn''t made the group''s');
select t_ok(set_assignment_students(:'w3', array[:'AVA', :'BO', :'CY']::uuid[]) ->> 'allowed' = 'true' and not exists (select 1 from information_schema.role_table_grants where table_name in ('assignment_groups', 'assignment_group_members') and grantee in ('anon', 'authenticated')), 'Who gets it still works, and nobody reads the tables themselves');

-- ===== Out of a group that turned it in, and no groups at all =====
select save_assignment(:'cls', 'Two of us', 'x', 'Daily work', 10, null, current_date + 3, '{}', true) ->> 'id' as w5 \gset
select set_assignment_groups(:'w5', jsonb_build_array(jsonb_build_object('students', jsonb_build_array(:'AVA', :'BO')), jsonb_build_object('students', jsonb_build_array(:'CY'))));
select who(:'SA'); select put_file('plan.pdf', 'plan five', 100, :'w5', null) as p5 \gset
select submit_work(:'w5', 'Our words', ids(:'p5'));
select who(:'TCH');
select g ->> 'id' as g5 from jsonb_array_elements(pg_temp.grps(:'w5')) g where jsonb_array_length(g -> 'students') = 2 \gset
select g ->> 'id' as g6 from jsonb_array_elements(pg_temp.grps(:'w5')) g where jsonb_array_length(g -> 'students') = 1 \gset
select t_ok(t_allowed(set_assignment_groups(:'w5', jsonb_build_array(jsonb_build_object('id', :'g5', 'students', jsonb_build_array(:'AVA')), jsonb_build_object('id', :'g6', 'students', jsonb_build_array(:'CY'))))), 'Bo leaves a group that turned it in');
select t_ok(student_work(:'w5', :'BO')::text ~ 'Our words', 'and keeps what he turned in');
select who(:'SB'); select t_ok(pg_temp.reads(:'p5'), 'with the file in it');
select who(:'TCH');
select save_assignment(:'cls', 'Not started', 'x', 'Daily work', 10, null, current_date + 3, '{}', true) ->> 'id' as w6 \gset
select set_assignment_groups(:'w6', jsonb_build_array(jsonb_build_object('students', jsonb_build_array(:'AVA', :'BO'))));
select who(:'SA'); select put_file('plan.pdf', 'plan six', 100, :'w6', null) as p6 \gset
select save_draft(:'w6', 'Ours', ids(:'p6'));
select who(:'TCH'); select t_ok(t_allowed(set_assignment_groups(:'w6', null)), 'No groups after all');
select who(:'SB'); select t_ok(pg_temp.reads(:'p6'), 'Bo still opens the file in the copy he keeps');
select who(:'GB'); select t_ok(pg_temp.reads(:'p6'), 'and so does his family');
select who(:'SC'); select t_ok(not pg_temp.reads(:'p6'), 'Nobody else does');
