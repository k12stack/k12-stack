# SIS wave: what was built (work order 2026-12-04)

Seven stacked pull requests, 147 to 153, on top of Wave 1 (145). Nothing is merged and nothing was applied to the
dev project. Synthetic data only. Decisions: `docs/decisions/0004-sis.md`.

## What works

| Pull request | Migration | Screen | In one line |
|---|---|---|---|
| 147 | 0152 | Data protection | Field classes, masking and logged reveal, field encryption, exports with a second person, shares, emergency access, access reviews |
| 148 | 0153 | Enrollment | School year and calendar, enrollment history, registration (office and family portal), re-registration, records requests |
| 149 | 0154 | Attendance | Roll, the official daily record, corrections with a trail, absence notes from parents, a watch list |
| 150 | 0155 | Scheduling | Course requests, sections, the scheduler, the conflict report, changes; classes reach the classroom by event |
| 151 | 0156 | Report cards | Grading periods, grades posted from the gradebook by event, report cards, final grades, transcripts |
| 152 | 0157 | Discipline | Referrals, encrypted narratives, decisions by a second administrator, parent notice, removals, restraint log |
| 153 | 0158, 0159 | Special programs | One case file for four programs, named access, deadline clocks, the plan writer, accommodations for teachers; bulk loading |

The family portal gains registration, attendance and absence notes, report cards and discipline decisions, each
through the parent-rights engine, which logs the disclosure.

## What says "Pause and confirm"

No state code, deadline or rule was written from memory. Each of these is a district-entered list or setting today.

| Area | Waiting for |
|---|---|
| State entry, exit, attendance, discipline and course codes | R-01 (TEDS) |
| Official attendance snapshot, funding rules, ADA, compulsory-attendance notices | S-01 (attendance handbook) |
| TREx transfer file | S-02 |
| Academic Achievement Record transcript; state graduation programs; passing, GPA and rank rules | S-03 and local policy |
| Special education timelines, committee members, notices, state forms, SPEDS | S-04 |
| Code of Conduct, mandatory actions, hearings, removal limits, restraint deadlines | S-05 |
| Section 504, emergent bilingual, gifted procedures | S-06 to S-08 |
| Residency, age and document rules at registration | L-01 and counsel |

State reporting feeds are not registered with the Core reporting service yet (backlog).

## Owner steps

1. Review and merge in order: 145, then 147 to 153. Each is based on the one before.
2. After applying migrations: as System Architect run `select sis_key_ready();`, then back the key up outside the database.
3. Load the demo (`demo_sis.sql` is in `scripts/load-demo.sh`). It creates the demo key if there is none.
4. Answer the open questions in decision 0004 (S5 catalog roles, S6 who holds a pilot district's key) and supply the source files.
5. Before any real student data: the entity, the second reviewer, and counsel's read of the registration and discipline settings.

## Review before merging (pull request 154, migration 0160)

Two findings, both fixed:

1. Discipline fields classed "restricted" could be shown one at a time by anyone with the reveal permission over the
   student, such as the campus office. They are now highly restricted, and a highly restricted field is never
   revealed one at a time.
2. The Data protection screen listed every export in the district to any campus staff member. It now lists your own,
   the ones you could approve, and all of them only to Student Services.

The review was done by the same hand that wrote the code. It is not the independent second review the release gate
asks for (decision 0002).

## Citations

Section-level citations for the SIS rules are not in the legal baseline, so none appear on screen or in settings
(`scripts/rule-inventory.mjs --check`). Each is added by the knowledge base's GOVERNANCE.md procedure when its source
file is supplied. The same check still fails on Wave 1 for one Communications citation (47 U.S.C. § 227,
`app/pages/comms.js`); that is pull request 145's to settle, with your agreement or a baseline entry.

## Known limits

- The scheduler is greedy. It explains every unfilled request but does not search for a better whole schedule.
- A posted grade is the gradebook's cumulative average at posting, not an average limited to the period's dates.
- GPA is a credit-weighted average on the 100-point scale, with optional extra points per course. No 4.0 conversion.
- Teachers take roll and post grades on Student Records screens, not inside their class page.
- Records are guarded against deletion under a legal hold but are not yet classified by retention series.
