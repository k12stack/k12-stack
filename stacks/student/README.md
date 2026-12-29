# Student Records Stack

The records a student keeps across every class and year: the student, the adults recorded against them, identity verification, who may collect them, court orders read by counsel before anything changes, confidential addresses, family invitations and what each family member may see, and a disclosure log of every read. App id `student_records`, database module `student`. Built in `0073`–`0075`, split out in `0099`, access split in `0103`. Screens in `app/pages/student-records.js`. It is also the student information system (below): enrollment, attendance, scheduling, report cards and transcripts, discipline, special programs, transfers, athletics, and fees and lunch are built. Immunisations and state reporting (PEIMS) are not.

## Rules
- Only Student Records capabilities read or change a student (`campus.students.view`, `campus.family.manage`, registered under `student_records` since `0103`), scoped by `student_campus_scope`.
- A court order changes nothing until counsel has reviewed it; affected permissions show LEGAL REVIEW REQUIRED meanwhile.
- Rules cited in the migrations: 34 CFR §99.3 and §99.4 (FERPA definitions and parent rights); Tex. Fam. Code §153.012, §153.073 and §153.132 (parents' rights and conservatorship); Tex. Educ. Code §26.002.

## Data
`students`, `guardians`, `student_guardians`, `student_restricted_contacts`, `court_orders`, `court_order_effects`, `family_invitations`, `family_access_grants`, `family_welcomes`, `disclosure_log`, `student_rights_reviews`, `legal_review_items`, `district_jurisdictions`.

## Events
Publishes `student.guardian.verified`, `student.court_order.uploaded` and `.reviewed`, `student.family.welcomed`, `.registered` and `.restricted_invite`, and `student.rights.transferred`. Descriptions are in `docs/stack-map.md`.

## Settings
In Settings, under Enrollment, Attendance, Scheduling, Grades and transcripts, Discipline, Athletics, Parent portal and Student data protection; the owner is Student Services. A number that comes from law or policy is entered by the district.

## Tests
`tests/student_records.test.sql` (moved from `core/tests/`).

## The SIS (work order 2026-12-04, migrations 0152–0159)

| Screen | Migration | What it does |
|---|---|---|
| Enrollment | 0153 | School years and calendar, enrollment history, registration (office or family portal), re-registration, records requests |
| Attendance | 0154 | Roll by the teacher, the official daily record, corrections with a trail, absence notes, a watch list |
| Attendance: follow-up | 0366 | The district's counts, who reached one, what was done and what is next, letters a second person approves, the referral file nobody files for them |
| Scheduling | 0155 | Course requests, sections, the scheduler, the conflict report, schedule changes; publishes to Teaching and Learning by event |
| Report cards | 0156, 0781, 0784 | Grading periods, grades posted from the classroom by event with a comment for each student, report cards, final grades, the transcript, extra points for a course in the weighted average |
| Discipline | 0157 | Referrals, encrypted narratives, decisions, parent notice, removals, the restraint log |
| Discipline: limits | 0367, 0375 | The longest removal, limited grades, what must exist first, the office that decides, reminders. No number is built in: `student_limits` holds what a district entered and a second person confirmed. Counsel confirms on Board and Governance › Limits to confirm |
| Special programs | 0158, 0784 | One case file for four programs, named access, deadline clocks (one step can start the next clock), the plan writer, accommodations for teachers. A plan is in force while its case is Active; a reevaluation leaves it in force |
| Transfers | 0374 | A family asks for another campus and answers the offer; seats each campus enters; a decision with a reason. Off until the district writes its rules |
| Athletics | 0374 | Teams (renamed or closed from the screen), coaches, rosters by year, and a checklist whose forms can be changed or retired. A physical is on file or not, with its date and nothing it found. A family gets one email when a form is about to run out, or when the team's season is near and one is missing: it says "a form" and nothing more (0813, `athletics_notices_on`, `athletics_remind_days`) |
| Fees and lunch | 0552, 0785 | What families owe and lunch balances loaded from the lunch system; a student who left and still owes is found by name; the lunch accounts below zero are a list to open and download |
| Check-out | 0378 | Devices, books and materials students have, at the campus office's own campus. The screen, tables and rules are in the Information Technology Stack |
| Data protection | 0152 | Field classes, masking and reveal, exports with a second person, shares to other stacks, the access log, access reviews |

| Enrollment outlook | 0451 | Counts by campus and grade, carried forward by each grade's own past; three falls at least; a changed figure needs a reason |
| Attendance areas | 0480 | Which campus serves which streets, and a what-if beside it. Counts come from blocks about half a mile wide that no browser reads; counts are said to the nearest ten and a group under ten is never a number; recording an adopted map moves no student |

Rules for anyone adding to it:

1. A new student column gets a row in `sis_fields`. Highly restricted text is `bytea` written with `sis_encrypt` and read with `sis_open` or inside a function that checks access and writes one line to `sensitive_access_log`.
2. No table here is selectable by the browser role. A screen reads one overview function.
3. Keys are uuids and a reference to a campus, student, person or course is a real foreign key, so a visitor sandbox copy follows it. No uuid arrays, no ids inside jsonb.
4. A state code, deadline or rule is never written from memory. It is a district-entered list or setting, or the screen says "Pause and confirm" and names the source file.
5. Tests share `tests/sis_fixture.sql`. After changing a screen's function, run `node scripts/sis-fixtures.mjs <demo database>`.
