-- 0293: the Teaching and Learning stack's screens on the phone (batch 5 of the native rebuild plan, 2026-12-21).
-- My classes, Gradebook, Grading alerts, Progress notices, Library, Campus, Notice tracker, Eligibility, TEKS coverage,
-- Material reviews, Class tools, Rosters, Connections, TEKS and Courses, each rebuilt for the phone.
--
-- Thirteen of the fifteen already read server functions on the website (app/pages/learning.js and connections.js), and
-- the phone calls those same functions: my_classes, my_grading_alerts, class_gradebook, campus_grading_timeliness,
-- my_progress_notices, notice_tracker, eligibility_watch, curriculum_library, curriculum_item, materials_coverage,
-- material_reviews, class_tools and my_connections. Each already returns only what the person sees on the website: a
-- teacher their own classes and students, a campus leader their campus, Curriculum and Instruction the district. The
-- superintendent's reads of a student record still stop at the district's record notice (0224) until it is given.
--
-- The website reads two things straight from tables, which the phone can't: the TEKS (standards) and the course
-- catalog (courses). Both tables are readable by everyone signed in (standards_read, courses_read), so each reader
-- here returns the same rows to anyone signed in, and nothing to a session with no one in it.
--
-- Every change goes through the function the website calls for that screen, which checks again who may: grading and
-- posting work, releasing grades to the family portal, drafting and commenting on progress notices, recording a paper
-- notice or an exemption, eligibility decisions, the library's materials, approvals and agreements, the certification
-- record, material review decisions, class tools and the OneRoster import. Kept on the website on purpose: sending
-- progress notices, because send_progress_notices emails each parent outside K12 Stack; loading the TEKS from TEA's
-- CASE files; and attaching Microsoft, Google or Canva files to a material, which need those companies' own pickers.
--
-- No student name or student-level data goes to Siri, Spotlight, a widget or a notification from these screens.

-- ------------------------------------------------------------------------------------------------ TEKS
-- The standards the website's TEKS screen and New assignment form read (standards_read: everyone signed in).
create or replace function learning_app_teks() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the TEKS.'); end if;
  return jsonb_build_object(
    'allowed', true,
    'standards', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', s.id, 'framework', s.framework, 'code', s.code, 'statement', s.statement, 'subject', s.subject, 'grade', s.grade,
        'tac_section', s.tac_section, 'knowledge_skill', s.knowledge_skill, 'student_expectation', s.student_expectation,
        'breakout', s.breakout, 'standard_type', s.standard_type, 'staar_designation', s.staar_designation,
        'course_title', s.course_title, 'source_url', s.source_url, 'active', s.active)
        order by s.code), '[]')
      from standards s));
end $$;

-- ------------------------------------------------------------------------------------------------ Courses
-- The district's course catalog, as the website's Courses screen reads it (courses_read: everyone signed in).
create or replace function learning_app_courses() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see the course catalog.'); end if;
  return jsonb_build_object(
    'allowed', true,
    'courses', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', c.id, 'code', c.code, 'title', c.title, 'subject', c.subject, 'grade_levels', to_jsonb(c.grade_levels),
        'credit', c.credit, 'active', c.active)
        order by c.code), '[]')
      from courses c));
end $$;

grant execute on function learning_app_teks(), learning_app_courses() to authenticated;
revoke execute on function learning_app_teks(), learning_app_courses() from public, anon;

-- ------------------------------------------------------------------------------------------------ the phone's screens
-- In the website's menu order, shown to the same people as the website's menu (0281's needs, through _app_menu_may):
-- the stack's staff (every teacher) for My classes, Gradebook, Grading alerts, Progress notices, Library, Connections
-- and TEKS, and the capability the menu asks for on the rest. Signatures, Settings and Import (0278) stay at 900 and
-- after, in the same area.
select _register_app_screen('learning', 'My classes', 'Teaching and Learning', 'My classes', 'studentdesk', '_app_menu_may(text,text)', 10);
select _register_app_screen('learning', 'Gradebook', 'Teaching and Learning', 'Gradebook', 'tablecells', '_app_menu_may(text,text)', 20);
select _register_app_screen('learning', 'Grading alerts', 'Teaching and Learning', 'Grading alerts', 'exclamationmark.bubble', '_app_menu_may(text,text)', 30);
select _register_app_screen('learning', 'Progress notices', 'Teaching and Learning', 'Progress notices', 'envelope.badge', '_app_menu_may(text,text)', 40);
select _register_app_screen('learning', 'Library', 'Teaching and Learning', 'Curriculum library', 'books.vertical', '_app_menu_may(text,text)', 50);
select _register_app_screen('learning', 'Campus', 'Teaching and Learning', 'Campus grading', 'building.2', '_app_menu_may(text,text)', 60);
select _register_app_screen('learning', 'Notice tracker', 'Teaching and Learning', 'Notice tracker', 'checklist', '_app_menu_may(text,text)', 70);
select _register_app_screen('learning', 'Eligibility', 'Teaching and Learning', 'Eligibility', 'figure.run', '_app_menu_may(text,text)', 80);
select _register_app_screen('learning', 'TEKS coverage', 'Teaching and Learning', 'TEKS coverage', 'chart.bar.doc.horizontal', '_app_menu_may(text,text)', 90);
select _register_app_screen('learning', 'Material reviews', 'Teaching and Learning', 'Material reviews', 'doc.text.magnifyingglass', '_app_menu_may(text,text)', 100);
select _register_app_screen('learning', 'Class tools', 'Teaching and Learning', 'Class tools', 'puzzlepiece.extension', '_app_menu_may(text,text)', 110);
select _register_app_screen('learning', 'Rosters', 'Teaching and Learning', 'Rosters', 'person.crop.rectangle.stack', '_app_menu_may(text,text)', 120);
select _register_app_screen('learning', 'Connections', 'Teaching and Learning', 'Connections', 'link', '_app_menu_may(text,text)', 130);
select _register_app_screen('learning', 'TEKS', 'Teaching and Learning', 'TEKS', 'text.book.closed', '_app_menu_may(text,text)', 140);
select _register_app_screen('learning', 'Courses', 'Teaching and Learning', 'Course catalog', 'list.bullet.rectangle', '_app_menu_may(text,text)', 150);

select _hand_functions_to_app();
