-- The demo's everyday grading (demo_everyday_grading.sql, 0590 to 0593): work for some students, pages that wait, the
-- lowest score left out, the late rule, letters, a voice comment, ink on a page, and no connection shown as on.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
-- Loading it again changes nothing
\i supabase/seed/demo_everyday_grading.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

select t_ok((select count(*) = 1 from assignments where org_id = current_org() and title = 'Extra practice: number lines' and only_some), 'one piece of work for chosen students, once however often it loads');
select t_ok((select count(*) between 2 and 6 from assignment_students x join assignments a on a.id = x.assignment where a.org_id = current_org()), 'with a few students in it');
select t_ok((select count(*) from class_items i join classes c on c.id = i.class where c.org_id = current_org() and i.after_item is not null) = 2, 'two pages wait for the step before them');
select t_ok(exists (select 1 from class_items where after_percent = 70), 'one of them for a score');
select t_ok(exists (select 1 from grading_categories g join classes c on c.id = g.class where c.org_id = current_org() and g.drop_lowest = 1), 'Daily work leaves out its lowest score');
select t_ok((select count(*) from work_comments where seconds is not null and audio is not null) = 1, 'one comment is said out loud, once');
select t_ok((select every(length(trim(body)) > 0) from work_comments where audio is not null), 'and it has its line of words');
select t_ok((select every(m.sha256 is not null) from learning_files f left join made_up_files m on m.sha256 = f.sha256 where f.voice), 'the recording is one of our made-up papers');
select t_ok((select count(*) from work_marks) >= 1, 'a page has the teacher''s pen on it');
select t_ok((select count(*) from grades where late_percent > 0) >= 1, 'a late score shows what lateness took');
select t_ok((select every(late_percent <= 30) from grades), 'and never more than the most the demo allows');
select t_ok(not exists (select 1 from lms_connections where org_id = current_org() and kind in ('google_files', 'canva', 'lti', 'claude_mcp') and status = 'on'), 'no connection to an outside product shows as on');
