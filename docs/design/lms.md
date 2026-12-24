# Teaching and Learning (the LMS)

Status: **phases 1 and 2 built**: `0076_learning_foundation.sql` (database) and `0077_learning_classroom.sql` with `app/pages/learning.js` (screens, the student portal and grading alerts). The stack is live. Research: `K12 LMS market and design research` (Nov. 2026), with five lenses: student, teacher, principal, systems architect, IT security.

## Decisions

Decided by the owner:
- A full standalone LMS, with an SIS inside K12 Stack later.
- The parent portal first.
- Fees shown, with integrated payments.
- Hosting is the district's choice.
- At launch, AI is for teachers only; students use the AI tools the district licenses.

Defaults set here (changeable):

| Question (research §Open decisions) | Default | Why |
|---|---|---|
| 1. Posture | Standalone, modeled on OneRoster: sessions, courses, classes, enrollments, line items, results, each with a `source_id` | Classroom, Teams, Canvas and Clever sync can map in later without a rewrite |
| 3. Gradebook of record | K12 Stack is the working gradebook; final grades go to the SIS (K12 Stack's own, later) | The owner plans the SIS inside K12 Stack |
| 4. Standards-based grading | Every grade can carry evidence per standard from day one; the traditional and mastery views read the same evidence | SBG is the most persistent unresolved teacher complaint; adding it later would mean re-grading |
| Due time | District setting, default 4:00 pm (`lms_default_due_time`) | Students cite late-night deadlines |
| Grade release | Released when graded, or held until the teacher releases (`lms_grade_release`) | Feedback before score; grade-checking stress |
| Missing work | Shown as missing, separately from "submitted, not yet graded"; counted as zero only if the district chooses (`lms_missing_as_zero`, default no) | The top parent grade complaint |
| Mastery calculation | Most recent evidence (ordered by due date, then grading date), highest, mean, or decaying average (`lms_mastery_method`, default most recent) | Districts differ; the research found no single standard |
| 10. Staff–student messaging | No 1:1 staff–student messages; class-wide or parent-copied only, all retained | IT security lens; Public Information Act retention |
| 13. Student-facing AI | None in K12 Stack at launch (owner) | Claude for Teachers is educators only (18+) |

## Texas, in Texas terms

The screens say TEKS, student expectation, STAAR readiness and supporting, six weeks, and no pass, no play, not generic LMS words.

| Rule | Source | How the stack follows it |
|---|---|---|
| A grade reflects the student's relative mastery; no required minimum grade; a district may allow make-up or redo of failed work | TEC §28.0216 (verified) | Grades are whatever the teacher enters. Nothing imputes a floor or a zero. |
| Below the equivalent of 70 in an academic class at the end of a grade evaluation period suspends extracurricular participation for at least three school weeks | TEC §33.081(c) (verified) | Campus › Eligibility lists students below 70 in academic courses (courses marked under (d-1) are left out). A person records each decision, only after the period ends. Ungraded work never counts. UIL counts a school week as five class days. |
| TEKS are adopted in 19 TAC by subject chapter; each course is a section with numbered knowledge and skills statements and lettered student expectations; TEA publishes breakouts | 19 TAC Chs. 110–130; TEA breakout documents (verified) | Standards store the 19 TAC section, the knowledge and skills number, the student expectation letter, the breakout and the STAAR designation. They are loaded from TEA's files, never typed in by the platform: TEKS › Load from TEA reads TEA's machine-readable TEKS (CASE JSON package or CSV from teks.texasgateway.org, which needs a district account) with `app/teks.js`, flags TEKS adopted but not yet in effect or ended, and loads them through the standards import; `scripts/teks_to_csv.mjs` does the same from the command line. Elementary and middle school courses match TEKS by subject and grade; high school courses by TEKS course title (0081). |
| A conference, a notice of performance in each class at least once every 12 weeks, and a notice at least every three weeks (or in the fourth week of each nine-week period) in a foundation subject when performance is consistently unsatisfactory, **as determined by the district** | TEC §28.022(a)(1)–(3); foundation subjects at §28.002(a)(1) (verified) | Courses carry a foundation flag. The district sets the line (`lms_unsatisfactory_average`, default 70) and the schedule (`lms_notice_schedule`). Teachers draft, comment and send; nothing is sent without them. |
| The parent signs and returns the notice; an electronic signature with a verifying record counts, and a handwritten option must be offered | TEC §28.022(b), (e) (verified) | Parents sign in the family portal (typed name, time, browser, and a hash of the notice they saw) or print it. Staff record returned paper. Unsigned notices show as overdue after `lms_notice_return_days` (default 5, district practice). |
| No notice to a student who is 18 and lives apart from parents, is married, or has had the disabilities of minority removed; "parent" includes a guardian | TEC §28.022(c), (d) (verified) | The campus marks a notice exempt with the reason. Notices go to verified guardians with the right to receive information. |
| A district can't require a foundation curriculum teacher to use planning time to create or select materials that initially cover the TEKS without a signed supplemental agreement; teachers may still choose to; extra noninstructional duties are listed in the agreement | TEC §21.4045 (HB 1605; applies from 2024-25) (verified) | Asking a teacher for materials in a foundation course is refused on the server until the teacher has signed an agreement covering it. Agreements are offered by Curriculum and Instruction or a campus leader and signed by the teacher with a typed name. Refusals are logged. |
| Parents may review teaching materials in person and through a portal, from at least 30 days before to at least 30 days after the school year; tests not yet given and graded work are excluded; the district may set in-person hours | TEC §26.006(b), (b-1), (f) (verified) | Family portal › Teaching materials, by class in order of use, searchable. Assessments never appear. `lms_materials_days_before` / `_after` (default and minimum 30) and `lms_materials_review_hours`. |
| The board sets a process for one parent to request a review of materials for a subject and grade the student takes; a petition from parents of 25 percent of a campus's students requires one unless it is from fewer than half and a majority of the board denies it; no repeat for the same subject, grade and campus in a school year; reviews follow TEA standards and are done by an education service center or approved provider | TEC §26.0061; §31.0252 (verified) | Parents ask in the family portal. Material reviews records the board's decision, petitions (the 25 and 50 percent rules are enforced) and the reviewer's result, and flags a request for a subject already reviewed that year. |
| A teacher can't be required to submit materials the teacher developed to a parent portal | TEC §31.154(c) (verified) | Personal materials are private by default and only shown to parents if the teacher chooses. |
| The district certifies each year to the SBOE and the commissioner that students have materials covering all TEKS (except PE) | TEC §31.1011 (verified). Discussing it with the board in an open meeting, recommended by May 1, is **TEA guidance** | TEKS coverage counts District Approved materials tagged to each course's standards, opens the gaps, and records the certification with a snapshot. It does not file with TEA. |
| Which materials are on the SBOE's approved (IMRA) list | TEC §31.022; TEA's IMRA list | The district marks materials as SBOE approved from TEA's published list. The platform never asserts it. |
| How long library items, review requests and agreements are kept | UNVERIFIED — LEGAL REVIEW REQUIRED | Held under legal holds; no retention period is computed. |
| How long notices and signatures are kept | UNVERIFIED — LEGAL REVIEW REQUIRED | Held as district records under legal holds; no retention period is computed. |
| When grades must be entered | **District practice**: Texas sets no statewide deadline | `lms_grading_window_days` (default 7) |

## Work not graded yet never counts

The owner's rule. It came from a real case: a student's grades showed zeros the teacher hadn't entered yet, which pulled down her average.

- **Only a score the teacher enters counts.** Work that is turned in but not graded, work collected on paper and not graded yet, and excused work never enter an average and never show as a zero.
- **"Missing" is set automatically only for online work, where the system can know nothing was turned in.** Paper and in-class work shows "Not graded yet" until the teacher grades it or marks it missing. Missing counts as zero only if the district chooses (`lms_missing_as_zero`, default no).
- **Grading alerts.** Work waiting longer than the district's window (default 7 days past the due date, or after it was turned in if later) is a high alert:
  - the teacher sees a red banner and Grading alerts;
  - the principal sees Campus › grading timeliness by teacher, and every count opens the work behind it;
  - the family portal shows "waiting N days for the teacher" instead of a zero;
  - a daily email reminder goes to the teacher, at most once a day (`learning_sweep`, 7:05 am Central on school days).

## The stack

**Teaching and Learning Stack** (`learning`), owned by the Chief Academic Officer. Its department is Curriculum and Instruction. It uses the `learning` database module.

Teachers work at campuses, so campus roles count for this stack's permissions as they do for the Employee Stack:
- Teacher: teach their own classes.
- Principal and Assistant Principal: view their campus and manage its schedule.
- Administrative Assistant: manage the schedule.
- Counselor: view.
- Curriculum and Instruction: manage courses and standards.

## Records

| Record | Series | Status |
|---|---|---|
| A class's gradebook | SD3325-02 Grade books: 1 year after entry of grades in the academic achievement or cumulative record | VERIFIED (13 TAC §7.131). Compound trigger: no date is computed |
| Grade reports | SD3325-03 | VERIFIED; AV, so the district sets the length |
| Accommodation records (due-date and time overrides) | SD3200-12 Student testing and assessment accommodation records, 1 year | VERIFIED. Applies to testing; whether it covers classroom overrides is UNVERIFIED — LEGAL REVIEW REQUIRED |
| Student work (submissions) | No series found | UNVERIFIED — LEGAL REVIEW REQUIRED |
| The last day a student opened a class (`class_last_opened`) | No series found. Deleted when the term ends | UNVERIFIED — LEGAL REVIEW REQUIRED |

Every table is under the legal-hold guard.

## Phases

1. **Foundation (database):** sessions, courses, classes, staff and enrollments; standards; categories; assignments with per-student overrides; the submission state machine with receipts; grades with per-standard evidence; the gradebook, mastery, the student's to-do stream, and the parent view through the permission engine. Includes bulk import and the demo district.
2. **Screens (built):** teacher (My classes, Gradebook, Grading alerts); principal and CAO (Campus timeliness, read-only walkthroughs that are logged); TEKS and Courses; the student portal (`#/d/<slug>/student`: to-do list, turning in work with a receipt, grades); grades in the family portal. The stack is live.
3. **TEC 28.022 notices and eligibility (built, 0078):** teacher Progress notices (who needs one, draft, comment, send, record paper); Campus › Notice tracker by teacher with 12-week notices and exemptions; Campus › Eligibility (TEC §33.081); signing in the family portal, electronically or by hand. Attendance comes with the SIS.
4. **Curriculum library and HB 1605 (built, 0079):** Library (Personal, Campus Shared, District Approved; fork with lineage; no one approves their own; approval seals a content hash; use in class makes a linked draft assignment); supplemental agreements and requests for materials (TEC §21.4045); TEKS coverage and the annual certification (§31.1011); Material reviews (§26.0061, §31.0252); Teaching materials in the family portal (§26.006). Bulk import of adopted materials (`library_items`).
5. **Connections (built, 0080):** two keys open each one (the System Architect in Core › Connections, and district policy `ai.connectors`). Microsoft 365 and Google Drive pickers attach files as links; Canva designs from a library material; LTI 1.3 tools open from Class tools and the student portal, with scores held for the teacher (AGS) and rosters by pseudonym (NRPS); OneRoster 1.2 CSV import with a preview (Rosters); the Claude connector over MCP, which reads curriculum and saves drafts. Edge Functions: `lti`, `mcp`, `canva`.
6. **The classroom (built, 0400 to 0403):** turning in files, photos and links; rubrics and comments on the work; course pages with units, dates and updates; quizzes and question banks; copying a class and bringing in a Common Cartridge file. Staff screens on the website and the iPhone; student and family pages on the website. Work order: `docs/work-orders/2026-12-23-classroom.md`.
7. **Everyday grading (built, 0590 to 0593):** work for chosen students, pages that open after a step or a score, lowest scores left out, a district late rule, letters beside the number, voice comments and drawing on a page. See `docs/work-orders/2026-12-23-everyday-grading.md`.
8. **District tests and master courses (built, 0680 and 0681):** one test written once and given to every class of a course at the campuses chosen, with results by campus, class, TEKS and question; a course whose pages, units, assignments, quizzes and rubrics classes follow, sent as drafts and never over a teacher's own change or a student's work; something to read in front of several questions, on any quiz. See `docs/work-orders/2026-12-24-district-tests-and-master-courses.md`.
8. **Group work and Falling behind (built, 0684 and 0685):** groups that share one piece of work, one grade for the group or a different one for a student; and one screen of students who may need a hand, with reasons in words and no score. See `docs/work-orders/2026-12-24-groups-and-falling-behind.md`.
8. **Class work without a signal, class notices and AI drafts (built, 0686 and 0687):** work kept on the phone and turned in when the signal is back, grading that waits the same way, one quiet notice for students, families and teachers, and first drafts with AI for teachers only. See `docs/work-orders/2026-12-24-class-work-without-a-signal.md`.
8. **A copy of a Google or Microsoft file for each student (built and switched off, 0688):** a copy in the teacher's own drive for each student or group, shared with them alone, closed when the work is turned in and opened when it comes back. Each district uses its own registration, and policy must list `student_email`. See `docs/work-orders/2026-12-24-google-and-microsoft-copies.md`.
8. **Links to the district's student system (built, switched off, 0690):** class lists read each night with a first look and a stop, averages sent back by class and period over OneRoster or in a file, and the district's own ways for students to sign in. See `docs/work-orders/2026-12-24-student-system-links.md`.
9. **Outside tools, live class and checks (built, off; 0694, 0695):** approval by the curriculum office with a contract's last day, picking an item inside a tool, the same doors on the website and the iPhone, a video meeting on a class, a video on a page, and a place for a locked-down test and a check for copying. See docs/work-orders/2026-12-24-outside-tools.md.

## Connections: the rules

| Rule | Source | How the stack follows it |
|---|---|---|
| An operator may not use covered student information for targeted advertising, build a profile except for a school purpose, or sell it | TEC §32.152, as enacted by HB 2087 (85th Leg., 2017). Current codified text and any later amendments: UNVERIFIED — LEGAL REVIEW REQUIRED | Student information goes to an LTI tool only when district policy lists `student_pii` for LTI and the tool has the district's contract on file. Tools get a pseudonymous id per tool unless the Architect turns on names or email for that tool. |
| An operator may disclose covered information to a contracted third party for a school purpose if the contract bars other uses | TEC §32.153(d) (HB 2087, 2017; amendments UNVERIFIED) | Student launches require a recorded contract reference (`lti_tools.dpa_reference`), enforced by a database check. |
| An operator deletes a student's covered information within 60 days of the district's request, unless the contract says otherwise | TEC §32.156 (HB 2087, 2017; amendments UNVERIFIED) | Core › Connections records deletion requests with the due date and the maker's confirmation. |
| Which connectors may receive which data | District policy (`ai.connectors`, owner Chief of Staff, legal review recommended) | Unlisted connectors are blocked on the server for every call. |
| Student information and outside AI | District policy (`ai.student_data`, default district-hosted only, 0072) | The Claude connector returns class sizes, never names; every call goes through `ai_check` and the AI use log. |
| Scores from a tool | District practice: teachers decide what counts (TEC §28.0216: a grade reflects mastery) | Tool scores wait for the teacher to accept them, scaled to the gradebook column. |
| How long launch, score and token logs are kept | UNVERIFIED — LEGAL REVIEW REQUIRED | Scores and deletion requests are under legal holds; tokens expire in an hour and launches in five minutes. |
