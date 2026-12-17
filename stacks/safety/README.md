# Safety and Security

The Safety and Security Stack (`safety`; module `safety`; department Safety and Security). Work order
`docs/work-orders/2026-12-17-safety.md`; design `docs/design/safety.md`; sources `docs/knowledge-base/safety/`.

It keeps the dated school-safety duties Texas puts on a district and its campuses on one calendar, and follows each
one to what proves it was done. Merge 1 is phases 1 to 3:

- **Phase 1, the rules (0260).** What Texas law, the commissioner's rules and agency guidance ask, read, with the day
  and the way each source was read. Universal data: `ss_sources`, `ss_requirements`, `ss_retention`.
- **Phase 1, the foundation (0261).** Each campus's profile, the year's calendar of duties built from the rules, the
  named-access grants and the read log, and the eight counsel questions as settings. The stack goes live here.
- **Phase 2, doors (0262).** The register of numbered doors, the weekly walk of every exterior door, the
  twice-yearly check, and each problem followed to its repair in Work Order and a re-check by a second person.
- **Phase 3, drills (0263).** Drills against what the rule asks each semester, a day proposed for each, a one-minute
  log in counts and times, follow-ups, and the facts of an active threat exercise where a district holds one.

Phases 4 to 9 (plans and audits, threat assessment process log, reunification and the panic alert register, state
findings, evidence reports and the public verification sheet) come in later merges.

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

## Events

| Event | Published by | Handled by |
|---|---|---|
| `safety.deficiency.reported` | `_ss_open_deficiency` (ids only) | `facilities_on_safety_deficiency` opens a work order |
| Work order opened | Facilities | `safety_on_work_order_opened` marks the deficiency "Repair opened" |
| Work order completed | Facilities | `safety_on_work_order_completed` marks it waiting for re-check |

## Settings

Category "Safety and Security": the school year and semester days, `safety_inspection_entry_days` (7),
`safety_recheck_days` (5), and the eight counsel questions with the design's recommendation as each default
(`safety_threat_log_access`, `safety_threat_log_record_class`, `safety_site_plan_storage`, `safety_police_records`,
`safety_public_request_route`, `safety_drill_accommodations`, `safety_notice_templates_approved`,
`safety_retention_action`), with `safety_counsel_confirmed` recording when counsel has answered. Until then each
screen that rests on one says it is not confirmed.

## Tests

`bash core/tests/run.sh stacks/safety/tests/*.test.sql`

- `rules.test.sql`: every requirement cites a read source with a day; nothing says compliant; no invented retention.
- `foundation.test.sql`: one district cannot read another's rows; a principal cannot read another campus; a
  restricted record is closed without a named grant; the superintendent's reads are logged; a trustee sees nothing.
- `doors.test.sql`: a failed door becomes a deficiency and a work order, and closes only after a re-check by a
  second person; a missed week cannot be back-filled.
- `drills.test.sql`: logging a drill closes its calendar item; a drill names no student; follow-ups.

`app/tests/safety-screens.test.mjs` renders every screen from answers recorded as demo logins
(`node scripts/safety-fixtures.mjs k12_demo`).

## Not built

Visitor management, a tip line and alerting are left out of v1 (owner's defaults). Phone screens, Siri and offline
copies are left out: no Texas source asks for them.
