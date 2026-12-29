# Teaching and Learning Stack

The LMS in Texas terms: courses and classes, assignments aligned to the TEKS, the gradebook with TEKS mastery, grading alerts, progress notices, eligibility, the curriculum library, LTI 1.3 tools, OneRoster, and the student, teacher and family portals. App id and module `learning`. Built in `0076`–`0081` and `0097`; design in `docs/design/lms.md` and `docs/design/lms-family-access.md`. Screens in `app/pages/learning.js` and `app/pages/connections.js`.

## Rules
- Work not yet graded never counts against a student; held grades reach families only when released.
- Rules cited in the migrations: TEC §28.022(a)(3) (progress notices), TEC §33.081(c) (eligibility), TEC §26.006 and §26.0061 (parent review of materials), TEC §31.1011 (annual TEKS certification), TEC §21.4045 (teacher materials only under a signed agreement).
- Work for chosen students is never shown, missing or counted for anyone else, and work that is not open yet is never missing (0590).
- `grades.score` is always the score the work earned. What lateness takes is beside it (`late_percent`), and `_counts` is what an average uses (0591).
- Work can change after it was saved (0830). Once students have started, points and the date may change (scores keep their points or their percent, lateness is worked out again); work with a hand-in or a grade is stopped, never deleted. A due date for one student is `give_student_date`; `set_override` is for quiz time.
- A copied date moves by days on the district's clock (`_days_later`), never by hours of the server's (0830).
- Every average reads `grading_categories`, and a class's percents add up to 100. A new class starts with the district's set (`lms_categories`), which a district may also hold for everyone (`lms_categories_locked`). Make a class's categories only with `_start_categories` (0831).
- The gradebook's file is written by the server (`gradebook_file`), for the class's own teachers and its campus leaders, and is written to the export log (0832).
- A student's file is never changed by grading: a recording is a comment, and a drawing is kept beside the page (0592).
- A class with status `district` has no campus, term, students or staff. Only `learning.content.manage` opens it. The office writes district tests and master courses in it with the screens teachers use (0680, 0681).
- A class's copy of a district test is an ordinary quiz whose questions, rules and days its teacher can't change until the office takes it back. Students see no result before the office releases it (0680).
- District results are counts, never student names, and a group with fewer than 5 marked papers is hidden on views wider than a teacher's own classes (0680).
- Sending a master course never changes work a student started or a thing the teacher changed (0681).
- Falling behind says facts in words. No score, color, rank or prediction, and the list is never kept. The last day class work was opened is one date, off until a district turns it on, never a time, a page or a device (0684).
- In group work every member holds a whole copy on their own rows, and `_group_share` changes the copies together. Read one student's own rows, as for any work. A file opens for whoever holds it in their copy (`_work_has`, 0685).
- A student's copy of a Google or Microsoft file (0688): `_copy_want` says what they should be able to do now, `class_copy_shares` says what the service last answered, and the work list is where the two differ. Never store what a student should have. Only `supabase/functions/class-copies` talks to Google or Microsoft.
- Picture sign-in for young children is off until a district's settings say who at counsel agreed. A badge or a picture opens one class's work for today through ten `public_picture_*` functions and signs nobody in, so `current_student_id()` stays empty. A child's recording opens for the class's teachers and the family, until its last day (0692, `docs/work-orders/2026-12-24-young-children.md`).
- An outside tool opens for students only while the curriculum office's approval and the contract's last day hold, checked at every step of a launch and at every call the tool makes (`_lti_closed`, 0694). The doors a page shows come from `_doors` alone, and an address only from a press.
- A meeting's address (`class_meetings.url`) never goes in an event, a notice, an email, the audit log or a family's answer (0695).
- A copying report is advice. It has no way to send a score, and no screen says that a student copied (0695).
- A connection works only when the System Architect turns it on and district policy lists it (`docs/security.md`, Connections).

## Data
`academic_sessions`, `courses`, `classes`, `class_staff`, `class_enrollments`, `standards`, `grading_categories`, `assignments`, `assignment_overrides`, `submissions`, `grades`, `grade_history`, `assignment_students`, `class_item_progress`, `work_marks`, `district_tests`, `district_test_courses`, `district_test_campuses`, `district_test_copies`, `quiz_remarks`, `master_courses`, `class_follows`, `lti_tool_campuses`, `lti_tool_requests`, `lti_picks`, `lti_assertions`, `lti_keys`, `class_meetings`, `followed_parts`, `assignment_groups`, `assignment_group_members`, `class_last_opened`, `grading_reminders`, `progress_notices`, `eligibility_reviews`, the library (`curriculum_items`, `curriculum_reviews`, `supplemental_agreements`, `development_requests`, `material_review_requests`, `materials_certifications`) and connections (`lms_connections`, `lti_*`, `connection_oauth_states`, `connection_tokens`). Students come from the Student Records Stack.

## Events
Publishes `learning.*` (assignment published, work submitted, grade entered, grades released, grading overdue, notices, eligibility, library and agreements) and `core.connection.changed`, `core.lti.deletion_requested`. The full list is in `docs/stack-map.md`.

## Settings
In Settings, under Teaching and Learning: passing average, missing work as zero, lateness, mastery levels and method, letters, grading window, notices, AI help and more. Each says who owns it.

## Tests
`tests/learning*.test.sql` (moved from `core/tests/`).
