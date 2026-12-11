# Work order: the Planning and Funding Stack

Opened 2026-12-11 from the owner's directive (`docs/design/planning-funding-directive.md`) and one instruction: add
it as a stack next to Business and Finance. Decisions are in `docs/decisions/0009-planning-funding.md`.

**The directive arrived cut off** in section 5, A2. Phase 0 needs none of the missing text and is done. Phase 1 and
everything after it wait for the full directive (decision P1).

**This does not replace the current work order.** The App stays current (one work order at a time); this one waits
at phase 0 until the owner says to start (decision P0). Nothing merges or reaches a database without the owner's word.

The chain every phase has to keep whole: district priority, campus goal, performance objective, strategy, action
step, assigned employee, funding source, budget, supporting evidence, measured outcome.

| # | Phase | What ships | State |
|---|---|---|---|
| 0 | Register the stack | The manifest entry, the catalog row, two modules and their departments (0213); the stack's folder and README; the directive as received; the decisions | Built (0213), not yet applied. Coming soon: listed, cannot be turned on |
| 1 | Research and design | The full directive; the sources read and dated (state law on district and campus planning, the federal program requirements, TEA's guidance), with law and recommended practice kept apart; the design (`docs/design/planning-funding.md`); requirements traced to the directive | Waiting for the full directive |
| 2 | Plans | District, campus and department plans by year; goals, objectives, strategies and action steps; what a campus inherits, must keep or may edit; templates; draft, review, approval and publication, approved by a second person and sealed; the stack goes live | Not started |
| 3 | Needs assessment | Configurable categories; data loaded by spreadsheet; charts, year-on-year and disaggregated views; findings and problem statements that name their source data | Not started. Directive text for this section is incomplete |
| 4 | Funding links | A strategy names its funding source and budget through Business and Finance's events; plan against spending, with every number opening the records behind it | Not started |
| 5 | Grants and compliance | From Module B of the directive | Not received |
| 6 | Intelligence | From Module C of the directive; drafting only, behind Core's `ai_check`, naming its source data | Not received |
| 7 | Records, security review and release | Retention classes from the knowledge base, isolation and access tests | Not started |

Phases 2 to 4 are drawn from sections 4 and 5 as received and will be redrawn in phase 1 once the rest is read.

Owner steps for phase 0: merge the pull request, run **Apply migrations** (0213). The website and the demo read
`stacks/manifest.js` and list the stack as coming soon on their own.
