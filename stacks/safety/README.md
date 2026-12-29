# Safety and Security

The Safety and Security Stack (`safety`; module `safety`; department Safety and Security). Work order
`docs/work-orders/2026-12-17-safety.md`; design `docs/design/safety.md`; sources `docs/knowledge-base/safety/`.

It keeps the dated school-safety duties Texas puts on a district and its campuses on one calendar, and follows each
one to what proves it was done. Merge 1 is phases 1 to 3; merge 2 is phases 4 to 6; merge 3 is phases 7 and 8.

- **Phase 1, the rules (0260).** What Texas law, the commissioner's rules and agency guidance ask, read, with the day
  and the way each source was read. Universal data: `ss_sources`, `ss_requirements`, `ss_retention`.
- **Phase 1, the foundation (0261).** Each campus's profile, the year's calendar of duties built from the rules, the
  named-access grants and the read log, and the eight counsel questions as settings. The stack goes live here.
- **Phase 2, doors (0262).** The register of numbered doors, the weekly walk of every exterior door, the
  twice-yearly check, and each problem followed to its repair in Work Order and a re-check by a second person.
- **Phase 3, drills (0263).** Drills against what the rule asks each semester, a day proposed for each, a one-minute
  log in counts and times, follow-ups, and the facts of an active threat exercise where a district holds one.

- **Phase 4, plans and the committee (0264).** The district's emergency operations plan, each campus's plan and its
  annexes, with version, adoption, yearly review and each topic the rules name recorded as covered or not; the
  Texas School Safety Center's request clock; site plans with the agencies each was sent to; new or renovated space
  reviewed before students use it; the committee's seats against the rule's list, its meetings, notice and agenda.
- **Phase 5, audits and findings (0265).** The three-year audit, the state's intruder detection audits and
  vulnerability assessments, each finding with its clock (60 days for a state finding), its steps, corrective
  actions and the proof that closes it; a state finding goes on a board agenda; the yearly certification.
- **Phase 6, people and equipment (0266).** An armed officer at each campus or the board's good cause exception (a
  kind and a count, never who), staff mental health training as a count against the year's target, the public
  information officer, marshal regulations and sheriff meetings; the equipment register with silent panic alerts
  against classrooms, each item's test, and a failed test opened as a report and a repair.

- **Phase 7, threat assessment teams (0267).** Each campus's team, its members, their part and their training from
  the Texas School Safety Center or an education service center, and the board's action. The process log holds days
  and outcome categories only: no student, no narrative, no case content (the case is in Sentinel, S2). It opens to a
  person named by grant for the campus and to the superintendent, who reads; to anyone else it says only that it opens
  by name, not whether an entry exists. A step still open `safety_bta_step_days` after the entry opened shows late.
- **Phase 8, events, incidents and reunification (0268).** Extracurricular events with the security and medical plan
  above 250 expected, the incident commander, equipment, and one uniformed officer for each 1,000 expected; an
  incident log in one line, with the reports each kind calls for (a firearm, bomb or terroristic threat: law
  enforcement and the Sentinel event report), parent and staff notices drafted from templates counsel reviews (C8),
  and the after-action review; reunification with a roster from Student Records' share, which is off until the district
  turns it on, opens only to the person named for the campus, logs each read, and has no offline copy (S5). Nothing
  here sends an alert or a message: a notice goes out by the district's own means and is recorded here.

- **Phase 9, evidence (0269).** The binder index: each line says what a paper is, the day on it and where it is kept
  (or the paper itself, filed once in Documents), against the duty it answers, by the seven topics. It never copies a
  paper's text. Nine reports are built from the records when opened: the vulnerability assessment binder for a
  campus, the intruder audit response packet, the three-year audit workbook, the annual requirements certification,
  the board safety report (counts by campus only), the committee packet, the public verification sheet, the safety
  allotment report (uses and the certification; the amounts stay in Finance) and the drill log. Each says what is on
  file, what is missing and what is due, never that the district meets the law. A confidential report carries the
  district's stamp (C3) and a watermark naming who made it and when. No report reads the threat process log. The
  public verification sheet answers the nine items of TEC 37.108(c-2) from the records and holds no door, finding or
  name. A principal makes the binder and the drill log for their own campus; the superintendent's reads are logged.

The iPhone app has its own screens for this stack (0275, 0287). Still on the website only: the door register and who may walk
the doors, past weeks and the reason for a missed one, the twice-yearly maintenance check, sending a problem to
Maintenance again or marking it not a deficiency, and recording the yearly certification.
Not built, from the design's phase 9: offline door inspection and Siri.

## Rules

- Nothing says a district is compliant. A screen says what the record shows, the source behind each duty and the
  day it was read. An item whose source must be confirmed says "Pause and confirm".
- Statutes were read from an unofficial copy dated before the 2025 changes took effect. Those changes are recorded
  from the Texas Education Agency's letters, as guidance, and say what to confirm.
- No retention period is invented. `ss_retention` holds what the State's schedule names; anything else reads
  "UNVERIFIED — LEGAL REVIEW REQUIRED".
- Safety and Security staff see every campus. A principal or assistant principal sees their own campus only. The
  superintendent reads everything and each read is logged in `ss_access_log`. Other chiefs and trustees see nothing.
- The threat process log, restricted plan annexes and the reunification roster open only by a grant to a named
  person, with a written reason and an end date. Holding a role is not a grant.
- The weekly door inspection is counted from the inspections themselves. A missed week reads "No inspection
  recorded" and cannot be ticked afterwards. An inspection is entered within `safety_inspection_entry_days`.
- A deficiency closes only after a re-check by someone other than the person who fixed it, within
  `safety_recheck_days` of the repair. The work order closing does not close it.
- No student is named anywhere. A drill accommodation is a count. No outside model is called anywhere in the stack;
  door registers, site plans and threat records never leave for one.
- Screens read server functions, never an `ss_` table. Every write is a server function that calls `authorize()`.

## Data

| Table | What it holds |
|---|---|
| `ss_sources` | Each source read, how and on what day (universal) |
| `ss_requirements` | Each duty, its standing (law, rule, guidance), cadence, owner and proof (universal) |
| `ss_retention` | What the State's schedule names for these records, and what it does not (universal) |
| `ss_campus_profile` | Each campus's safety profile |
| `ss_calendar_items` | The year's duties as tasks with an owner, due day, source and proof |
| `ss_grants` | Named access to restricted records |
| `ss_access_log` | Each read of a restricted record |
| `ss_doors` | The numbered door register (security confidential) |
| `ss_campus_inspectors` | The people named to walk a campus's doors |
| `ss_inspections`, `ss_inspection_results` | Weekly and twice-yearly inspections and each door's result |
| `ss_deficiencies`, `ss_deficiency_steps` | A problem found or reported, and each step to its re-check |
| `ss_week_notes` | A reason written beside a week with no inspection |
| `ss_drills`, `ss_drill_reviews` | Drills planned and logged, and their follow-ups |
| `ss_exercises` | Active threat exercises |
| `ss_plans`, `ss_plan_reviews` | Plans and annexes (record only, never the plan's text), and each yearly review |
| `ss_plan_requests` | Requests from the Texas School Safety Center and what came of them |
| `ss_site_plans`, `ss_plan_shares` | Site plan versions and each agency a copy was sent to (security confidential) |
| `ss_space_reviews` | New, acquired or renovated space and its security review |
| `ss_committee_seats`, `ss_meetings`, `ss_meeting_items` | The committee's seats, meetings and agenda items, open or closed |
| `ss_audits`, `ss_findings`, `ss_actions` | Audits and assessments, their findings, and corrective actions |
| `ss_certifications` | The yearly certification, as signed |
| `ss_coverage` | Each campus's officer coverage or good cause exception for a year (a kind and a count) |
| `ss_training_counts` | Staff in scope and trained, as of a day (counts only) |
| `ss_people_log` | Public information officer, marshal regulations, sheriff meetings |
| `ss_equipment`, `ss_equipment_tests` | The equipment register and each test |
| `ss_teams`, `ss_team_members` | Each campus's threat assessment team, its members and their training |
| `ss_bta_log` | The process log: days and outcome categories, no student and no narrative (restricted) |
| `ss_event_plans` | Extracurricular events, their plan, commander, equipment and officers |
| `ss_incidents`, `ss_notices` | An incident in one line, and each report or notice it calls for, with drafts |
| `ss_notice_templates` | The district's parent and staff notice templates (the starting ones are in `_ss_default_template`) |
| `ss_reunifications`, `ss_reunification_rows` | Reunifications and who each student was released to (restricted) |

## Events

| Event | Published by | Handled by |
|---|---|---|
| `safety.deficiency.reported` | `_ss_open_deficiency` (ids only) | `facilities_on_safety_deficiency` opens a work order |
| Work order opened | Facilities | `safety_on_work_order_opened` marks the deficiency "Repair opened" |
| Work order completed | Facilities | `safety_on_work_order_completed` marks it waiting for re-check |
| `safety.meeting.scheduled` | `ss_save_meeting` (ids and the day) | No handler yet |
| `safety.finding.board_item_due` | A state finding (ids and the due day) | `governance_on_safety_finding` proposes a board information item |
| `safety.exception.renewal_due` | A good cause exception with no board renewal | `governance_on_safety_exception` proposes a board approval item |
| `safety.incident.notice_due` | `ss_add_notice` for a parent or staff notice (ids and the audience) | Campus leaders and Safety are told that it waits (0355) |

## Settings

Category "Safety and Security": the school year and semester days, `safety_inspection_entry_days` (7),
`safety_recheck_days` (5), and the eight counsel questions with the design's recommendation as each default
(`safety_threat_log_access`, `safety_threat_log_record_class`, `safety_site_plan_storage`, `safety_police_records`,
`safety_public_request_route`, `safety_drill_accommodations`, `safety_notice_templates_approved`,
`safety_retention_action`), `safety_committee_notice`, `safety_finding_days` (60) and `safety_equipment_test_days`
(90, the district's practice, not a number in the rules), `safety_bta_step_days` (5, the district's practice), with `safety_counsel_confirmed` recording when counsel has answered. Until then each
screen that rests on one says it is not confirmed.

## Tests

`bash core/tests/run.sh stacks/safety/tests/*.test.sql`

- `rules.test.sql`: every requirement cites a read source with a day; nothing says compliant; no invented retention.
- `foundation.test.sql`: one district cannot read another's rows; a principal cannot read another campus; a
  restricted record is closed without a named grant; the superintendent's reads are logged; a trustee sees nothing.
- `doors.test.sql`: a failed door becomes a deficiency and a work order, and closes only after a re-check by a
  second person; a missed week cannot be back-filled.
- `drills.test.sql`: logging a drill closes its calendar item; a drill names no student; follow-ups.
- `plans.test.sql`: plans, restricted annexes closed without a grant, the Center's clock, site plans and shares,
  space reviews, committee seats and meetings with closed items.
- `audits.test.sql`: a state finding gets its 60 days and a board item; a door finding opens a repair; a finding
  closes only with proof and every step recorded; a principal sees only their campus.
- `people_equipment.test.sql`: coverage and the exception's board item; training as a count; a failed equipment
  test opens a report and a repair.
- `threat_teams.test.sql`: the log holds no student or narrative column; without a grant the log is closed and says
  nothing of what it holds; the superintendent reads it after the student-record notice and each read is logged; late
  steps; a trustee sees nothing.
- `events_incidents.test.sql`: officers for each 1,000; a bomb threat's two reports; notices drafted from templates
  with counsel's line and published as ids only; reunification closed until the share is on and the person is named;
  release to someone off the pickup list needs a reason; every read logged.

`app/tests/safety-screens.test.mjs` renders every screen from answers recorded as demo logins
(`node scripts/safety-fixtures.mjs k12_demo`).

## Not built

Visitor management, a tip line and alerting are left out of v1 (owner's defaults). Training counts are entered by
staff; reading them from Human Resources is left for later. Siri and offline copies are left out: no Texas
source asks for them.
