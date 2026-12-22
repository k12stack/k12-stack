-- 0294: the Student Records stack's screens on the phone (batch 5 of the native rebuild plan, 2026-12-21).
-- The website's Student Records screens (app/pages/student-records.js, app/pages/sis.js) already read server functions
-- and never a student table (0152-0158): student_roster, family_registration_status, enrollment_overview,
-- attendance_overview and attendance_roll, schedule_overview, grades_overview and student_transcript,
-- discipline_overview with incident_detail and restraint_detail, programs_overview with program_case_detail and
-- my_accommodations, and sis_protection_overview. The phone calls those same functions, so each person sees exactly
-- what the website shows them: restricted fields arrive masked, a reveal asks why and is logged
-- (reveal_student_field), highly restricted text is decrypted only for the people named on it and each opening is
-- logged, and a case in a special program opens only to its team and the administrators over the campus. No new
-- reader is needed, so none is added here.
--
-- Who sees each screen follows the website's menu (0281): every Student Records screen has its row there, with the
-- capability its menu shows it under (Students, Enrollment and Data protection campus.students.view, Families
-- campus.family.manage, Attendance sis.attendance.take, Scheduling sis.schedule.manage, Report cards sis.grades.post,
-- Discipline sis.discipline.report, Special programs sis.programs.refer), so _app_menu_may answers for the phone too.
-- The website shows the district's record notice before each of these screens (app/menu-rules.js, 0224); the phone
-- shows the same notice first. Menus are focus only: every read and every change is checked again by its function.
--
-- Every change on the phone goes through the function the website calls for that screen. These stay on the website:
-- anything that releases records outside the district (an export, its approval or download, an official transcript,
-- marking an outgoing records request done), anything that reaches families outside K12 Stack (welcome emails and
-- their mode, sending a plan for signature), turning a named share to another stack on or off, and deciding a
-- discipline action, which can remove a student from class. Nothing here goes to the state (PEIMS, TSDS) or to Siri,
-- Spotlight, a widget or a notification.

-- ------------------------------------------------------------------------------------------------ the phone's screens
-- In the website's menu order. Signatures, Settings and Import (0278) stay at 900 and after; Parent portal is shared.
select _register_app_screen('student_records', 'Students', 'Student Records', 'Students', 'person.3', '_app_menu_may(text,text)', 10);
select _register_app_screen('student_records', 'Families', 'Student Records', 'Families', 'figure.2.and.child.holdinghands', '_app_menu_may(text,text)', 20);
select _register_app_screen('student_records', 'Enrollment', 'Student Records', 'Enrollment', 'person.crop.circle.badge.plus', '_app_menu_may(text,text)', 30);
select _register_app_screen('student_records', 'Attendance', 'Student Records', 'Attendance', 'checklist', '_app_menu_may(text,text)', 40);
select _register_app_screen('student_records', 'Scheduling', 'Student Records', 'Scheduling', 'calendar.day.timeline.left', '_app_menu_may(text,text)', 50);
select _register_app_screen('student_records', 'Report cards', 'Student Records', 'Report cards and transcripts', 'graduationcap', '_app_menu_may(text,text)', 60);
select _register_app_screen('student_records', 'Discipline', 'Student Records', 'Discipline', 'exclamationmark.bubble', '_app_menu_may(text,text)', 70);
select _register_app_screen('student_records', 'Special programs', 'Student Records', 'Special programs', 'heart.text.square', '_app_menu_may(text,text)', 80);
select _register_app_screen('student_records', 'Data protection', 'Student Records', 'Data protection', 'lock.shield', '_app_menu_may(text,text)', 90);

select _hand_functions_to_app();
