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
| 2 | Core planning (1) | Priorities; district, campus and department plans by year; needs; goals a campus inherits; measurable objectives with a gap check; strategies with a responsible person; action steps; planned funding by source and account; progress measurements; submit, approve by a second person, seal; what Educ. Code 11.252(a) and 11.253(d) ask, as data; the overview; two to-do providers; the stack goes live | Built (0214), not yet applied |
| 3 | Core planning, finished (1) | A new version of an approved plan; plan templates and copy-forward from last year; formative and summative review cycles with configurable dates; milestones, reminders and escalation; spreadsheet import of needs data with column mapping, charts and year-on-year views; import kinds for priorities and plans | Not started |
| 4 | Committees and publishing (1, 3) | District and campus committees with the composition rules of 11.251(b) to (e); meetings, agendas, attendance, minutes; the yearly public meeting of 11.252(e) and 11.253(g); the board's action through Board and Governance; public plan pages and PDF with chosen public fields | Not started |
| 5 | Grants and compliance (2) | The grant's compliance record beside finance's award; the requirement library with versions and sources; templates, the TEA guide first, stored as guidance; evidence assignments created from a template; evidence filed once and linked to many requirements; the review workflow with a reason on every return; dashboards that say "administratively complete", never "compliant"; the audit package | Not started. Needs the verbatim federal read (P8) |
| 6 | Integration and money (3, 5) | Plan against actual spending through Business and Finance's events; unified dashboards by role; cross-module reports with exports; the ERP import frame | Not started. Needs finance to announce grant and spending events |
| 7 | Intelligence (4) | Drafting help for needs, objectives, reviews and document reading, behind `ai_check`, naming the records it used, never deciding | Not started |
| 8 | Records, security review and release (6) | Retention classes once verified; isolation and access tests across the stack; other states' frameworks | Not started |

## Phase 2: not built
- A new version of an approved plan. An approved plan is sealed; until phase 3 a change means a new plan.
- Bulk loading. Nothing in this phase has an import kind yet (CLAUDE.md asks for one for anything a district sets up).
- Review cycles, committees, publishing, evidence, AI.
- Actual spending. The Funding screen shows planned amounts and says actuals are not connected.
- Retention classes: UNVERIFIED — LEGAL REVIEW REQUIRED (decision P7).

Owner steps for phase 2: merge the pull request, run **Apply migrations** (0214), run **Load demo**. The website and the
demo read `stacks/manifest.js` and follow on their own; the website's sync pull request then needs merging.
