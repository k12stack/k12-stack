# Teaching and Learning (the LMS)

Status: **phase 1 (database) built** in `0076_learning_foundation.sql`. Screens come in phase 2. Research: `K12 LMS market and design research` (Nov. 2026), with five lenses: student, teacher, principal, systems architect, IT security.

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

## The stack

**Teaching and Learning Stack** (`learning`), owned by the Chief Academic Officer. Its department is Curriculum and Instruction. It uses the `learning` database module.

Teachers work at campuses, so campus roles count for this stack's permissions as they do for Campus and Student Services:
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

Every table is under the legal-hold guard.

## Phases

1. **Foundation (database):** sessions, courses, classes, staff and enrollments; standards; categories; assignments with per-student overrides; the submission state machine with receipts; grades with per-standard evidence; the gradebook, mastery, the student's to-do stream, and the parent view through the permission engine. Includes bulk import and the demo district.
2. **Screens:** teacher (My classes, the gradebook, assign, grade); student (To-do and classes); principal (campus view); and grades and attendance in the family portal. The stack goes live.
3. **TEC 28.022 notices:** three-week and progress notices with parent e-acknowledgment, plus the principal's tracker.
4. **Curriculum library:** District Approved, Campus Shared and Personal tiers, with forks, lineage and the HB 1605 approval workflow.
5. **Connections:** Microsoft 365 and Google file pickers; LTI 1.3; OneRoster import; the Claude MCP connector (read and draft only); Canva.
