-- The demo's class that is easy for everyone, the page with things left to add (0596), and Spanish between a family and a
-- teacher (0597): demo_accessible_spanish.sql.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_accessible_spanish.sql
-- Loading it again changes nothing
\i supabase/seed/demo_accessible_spanish.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

select t_ok((select count(*) from class_items where org_id = current_org() and title like '%(made up)' or title like '%(inventado)') = 3, 'three pages, once however often it loads, and each says it is made up');
select t_ok((select count(*) from learning_files where name = 'Story mountain.jpg' and words like 'A line drawn like a mountain%') = 1, 'the drawing has its words');
select t_ok((select has_text = false and words is null from learning_files where name = 'Poem of the week.pdf'), 'the poem is only a picture of a page, and nobody has written what it says');
select t_ok((select to_fix from class_items where title = 'Poem of the week (made up)') = 3, 'its page has a link, a heading and capitals to look at');
select t_ok((select to_fix from class_items where title = 'La montaña del cuento (inventado)') = 0, 'and the page in Spanish has nothing');
select t_ok((select count(*) from quizzes where read_aloud_off) = 1 and (select count(*) from class_read_aloud) = 1, 'one quiz isn''t read aloud, and one student always has it');
select t_ok((select status from assignments where title like 'Reading check: The Lost Kite%') = 'draft', 'and that quiz is a draft, so no one''s average moves');
select t_ok((select every(m.sha256 is not null) from learning_files f left join made_up_files m on m.sha256 = f.sha256), 'every file is one of our made-up papers');
