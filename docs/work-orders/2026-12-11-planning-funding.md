# Work order: the Planning and Funding Stack

Opened 2026-12-11 from the owner's directive (`docs/design/planning-funding-directive.md`). The design that binds the
code is `docs/design/planning-funding.md`; decisions are in `docs/decisions/0009-planning-funding.md`; what was read is
in `docs/knowledge-base/planning-funding/`.

**This is the current work order. Opening it pauses the App** (one work order at a time; decision D8).

The chain every phase keeps whole: district priority, campus goal, performance objective, strategy, action step,
assigned employee, funding source, budget, supporting evidence, measured outcome.

One pull request per phase. Nothing merges or reaches a database without the owner's word. Each phase ships its tests,
its demo data (labelled sample) and a list of what is not built. The directive's six phases are kept in its order;
they are split where a phase would be too large to review.

| # | Phase (directive) | What ships | State |
|---|---|---|---|
| 0 | Register the stack | The manifest entry, the catalog row, two modules and their departments | Applied (0213) |
| 1 | Research, assessment and design | The sources read and dated, law and guidance kept apart; the architecture assessment; the design; the decisions | Done. Educ. Code 11.251 to 11.255 read in full at the source. The TEA guide, ESEA and 2 CFR part 200 read in paraphrase from stored copies (decision P8) |
| 2 | Core planning (1) | Priorities; district, campus and department plans by year; needs; goals a campus inherits; measurable objectives with a gap check; strategies with a responsible person; action steps; planned funding by source and account; progress measurements; submit, approve by a second person, seal; what Educ. Code 11.252(a) and 11.253(d) ask, as data; the overview; two to-do providers; the stack goes live | Applied (0214) |
| 3 | Versions and reviews (1) | A new version of an approved plan, with the work moving to it on approval; copy-forward to next year; district-set review windows; formative and summative reviews of each objective, filed once; overdue action steps shown to the plan's lead; import kinds for priorities and review windows; a to-do for reviews | Applied (0215) |
| 3b | Needs data (1) | Spreadsheet import of needs data with column mapping; charts, year-on-year and disaggregated views; plan templates; milestones; reminder notices before a due date | Not started |
| 4a | Committees (1) | The district-level committee and each campus-level committee: a roster by seat; eight checks set beside 11.251(b) to (e), 11.252(e) and 11.253(g), as a reading aid that blocks nothing; meetings with agenda, attendance and minutes, recorded once; the public meeting on performance and the day the report or rating arrived; what the committee did about its plan, including the staff development approval of 11.253(e) | Built (0220), not yet applied |
| 4b | Publishing (3) | The board's action through Board and Governance; public plan pages and PDF with chosen public fields | Not started |
| 5 | Grants and compliance (2) | The grant's compliance record beside finance's award; the requirement library with versions and sources; templates, the TEA guide first, stored as guidance; evidence assignments created from a template; evidence filed once and linked to many requirements; the review workflow with a reason on every return; dashboards that say what accepted means, never "compliant"; the audit package as a printable index. Not in this phase: bulk loading of grants, one download of every file, evidence on a plan review, reminders, Title II onward | Built (0221), not yet applied |
| 6 | Integration and money (3, 5) | Plan against actual spending through Business and Finance's events; unified dashboards by role; cross-module reports with exports; the ERP import frame | Not started. Needs finance to announce grant and spending events |
| 7 | Intelligence (4) | Drafting help for needs, objectives, reviews and document reading, behind `ai_check`, naming the records it used, never deciding | Not started |
| 8 | Records, security review and release (6) | Retention classes once verified; isolation and access tests across the stack; other states' frameworks | Not started |

## Phases 2 and 3: not built
- Spreadsheet import of needs data, charts and year-on-year views; plan templates; milestones (phase 3b).
- Reminder notices before a due date. Overdue work is shown on the Reviews screen and in the App's to-dos; nothing is sent on a schedule.
- Evidence files on a review: a review names its evidence in words until evidence is built with grants and compliance.
- Committee rosters are not bulk-loadable yet, and committee surveys are not built.
- Publishing, AI.
- Grants: bulk loading; one download of every file in an audit package (it prints as an index); reminder notices; the guide's Title II to Title IV items; maintenance of effort, comparability and equitable services, whose law was not read.
- Actual spending. The Funding screen shows planned amounts and says actuals are not connected.
- Retention classes: UNVERIFIED — LEGAL REVIEW REQUIRED (decision P7).

Owner steps for phases 4a and 5: merge the pull requests (committees first), run **Apply migrations** (0220, 0221), run **Load demo**. The website and the
demo read `stacks/manifest.js` and follow on their own; the website's sync pull request then needs merging.
