# Planning and Funding Stack: assessment and design

2026-12-11. Phase 1 of the owner's directive (`docs/design/planning-funding-directive.md`). The work order is
`docs/work-orders/2026-12-11-planning-funding.md`; the decisions are in `docs/decisions/0009-planning-funding.md`; what
was read is in `docs/knowledge-base/planning-funding/`. Phase 2 is built (0214); the "As built" notes say how.

## What it is
One record that runs from a district priority to a measured outcome:

**priority → goal → performance objective → strategy → action step → person → funding → evidence → outcome.**

Improvement planning and grants compliance are two views of that record, not two products. A planning tool that stops
at the strategy and a compliance tool that starts at the folder cannot answer "is the money producing results?" This
one can, because the strategy that carries the budget is the same row the evidence and the measurements hang from.

## Assessment: what the platform already had
| Need | Already there, reused | Change needed |
|---|---|---|
| Sign-in, people, campuses, departments, who leads what | Core: `people`, `org_units` (kind `campus`, `department`), `role_assignments`, `chief_over` | None |
| Who may do what, refusals, the audit chain | `authorize()`, `authority_rules`, `refuse()`, `audit_log` | New rules for `planning.*` |
| One district's data kept from another's | `_org_table`, `org_wall`, k12_app-owned server functions | None |
| Files with a fingerprint, filed once and reused | Core documents: `file_document` (one file per SHA-256 per district, `links` to many records) | None. This is "one document satisfies many requirements" already |
| Real signatures | Core signatures (0204 to 0206) | None; used from phase 5 |
| Tasks, reminders, notices | `create_task`, notification topics, `notify()` | One topic |
| A person's to-dos on the phone | The App's providers (`_register_provider`, 0208) | Two to-do providers |
| Account codes | Core `records` of kind `account_code` with their FASRG parts | None |
| The award, its budget by object and its draws | Business and Finance `grants` (0137) | It announces nothing today. Phase 6 needs `finance.grant.saved` and spending events; they are finance's to add |
| Budget, encumbrances and actual spending | Business and Finance `budget_lines`, `ledger` | Read only through events or a finance server function, never its tables. Not connected until phase 6 |
| The school year | The shared instructional calendar (Student Records, Core `calendar_*`) | A plan names its year as text ("2026-27"), so the stack runs alone |
| Board action | Board and Governance | From phase 4, a plan's objectives go to the board as an agenda item by event |
| Drafting help | Core `ai_check`, personal keys, Elevate's redaction pattern | Phase 7 |
| District priorities | Two partial lists exist: `governance_priorities` (the board's workspace) and `elv_priorities` (context beside a rubric) | Neither is the plan. This stack owns the strategic priority and will announce it; the other two may listen |

What did not exist: any improvement plan, needs assessment, objective, strategy, compliance requirement or evidence
assignment.

**Security gaps found while assessing: none new.** The stack inherits the wall, server-side authority and the audit
chain. Its own risks are listed under "Security" below.

## Where it sits
Stack `planning_funding`, in the Business and finance group after Business and Finance. Two modules, two departments:
`planning` (Planning and Accountability) and `federal_programs` (Federal Programs). A principal is not a member of
either: what a principal may do comes from leading the campus the plan belongs to, checked on the server each time.

## How it is built
**Plans.** A plan (`pf_plans`) is a district, campus or department plan for one school year, with a version. It holds
needs (`pf_needs`), goals (`pf_goals`), objectives (`pf_objectives`), strategies (`pf_strategies`), action steps
(`pf_actions`) and planned funding (`pf_funding`). A campus goal may name the district goal it supports; a district
goal may be marked required for every campus, and a campus plan cannot be submitted without a goal under it.

**A draft decides nothing.** A plan is drafted, submitted, and approved by someone other than the person who
submitted it. Approval fingerprints the plan's content (SHA-256) and a trigger refuses later edits to its needs,
goals, objectives, strategies and funding. Doing the work carries on after approval: action steps are completed and
progress is measured. A change to an approved plan is a new version (phase 3).

**Objectives are measurable or they say what is missing.** `_pf_objective_gaps` lists what an objective lacks
(baseline, target, measure, population, dates, a responsible person). The list shows on the objective and blocks
submission. No model is involved.

**What the law asks is data, not code.** `pf_sources` and `pf_requirements` are universal data written only by
migrations: each thing Educ. Code 11.252(a) and 11.253(d) say a plan must provide for, with the subsection, the day
it was read and what was read. A need, objective or strategy can say which of them it addresses; the plan shows which
are addressed and which are not. **It never says a plan is compliant.** It says what a person pointed at.

**Funding is planned here and spent there.** A strategy carries planned amounts by source and, where known, by
account code (a Core record) and by the finance grant's id. Planned is labelled planned. Actual spending is not shown
until Business and Finance announces it (phase 6); the screen says so. Nothing here creates a purchase order, a
journal entry or a transaction.

**Progress.** A measurement is a dated value against an objective with who entered it. Measurements only grow.
Whether an objective is on track is arithmetic on baseline, target and the latest value, shown with its inputs.

## What was read, and what follows from it
Full notes: `docs/knowledge-base/planning-funding/README.md`. The points that shaped the build:
- **Educ. Code 11.251(a)**: the board ensures the plans are developed, reviewed and revised annually and annually
  approves district and campus performance objectives. The text does not say the board approves the plan document. So
  the board's action is recorded on the plan and is not a gate. Pause and confirm with board policy.
- **11.252(a)**: the superintendent develops the district plan with the district-level committee; (a)(1) to (a)(10)
  list what it must provide for. **11.253(c), (d)**: the principal develops the campus plan with the campus-level
  committee; (d)(1) to (d)(10) list what it must do. These twenty items are the first rows of `pf_requirements`.
- **No posting rule was found** in 11.251 to 11.253. 11.252(b) makes the district plan available to the agency on
  request. Public publishing (phase 4) is a district choice until another source is read.
- **Committees** (11.251(b) to (e), 11.252(e), 11.253(g)): composition rules and one public meeting a year after the
  performance report or rating arrives. Built in phase 4 from these subsections.
- **The TEA Self-Check Guide, V 8.2 (March 2026)** is guidance: it calls its items a selection, not an all-inclusive
  list, and says TEA or audit staff decide sufficiency. It becomes the first compliance template in phase 5, stored as
  guidance with its ESEA citations, never as law.
- **ESEA sections 1112, 1114, 1115, 1116, 1118 and 2 CFR part 200** were read only in paraphrase from stored copies.
  Nothing is counted from them yet.

**Versions (0215).** A change to an approved plan is a new version: a draft copy (`_pf_copy_tree`) that names the
plan it revises. The approved one stays in force. On approval of the new version the old one becomes Superseded and
the work moves across by each row's `copied_from`. `_pf_can_count` keeps a superseded version out of every total.
A goal's `line` is its identity across versions. `pf_copy_plan_forward` makes next year's draft, moving dates and
fiscal years a year and leaving this year's plan and measurements alone.

**Reviews (0215).** The district sets review windows (`pf_review_windows`). Each objective in an approved plan gets
one review per window (`pf_reviews`): the latest measurement on file, where a straight line would be, implementation,
evidence, obstacles, corrective actions and recommended changes. Draft, then filed once.

**Committees (0220).** `pf_committees` (one per district or campus per year), members by seat, meetings, attendance
and what the committee did about a plan. `_pf_committee_checks` returns the same reason shape the App's check cards
use, each with its subsection. Nothing is enforced: selection and election are board policy.

**Grants and compliance (0221, module `federal_programs`).** `fp_library` is universal: the compliance items of a
published template with source, standing and version. Behind the wall: `fp_grants` (the compliance record beside
finance's award), `fp_amendments`, `fp_allocations`, `fp_requirements` (one per district item and one per campus for
a campus item; or the district's own), `fp_evidence` (a link to a Core document) and `fp_history` (every change of
status). Statuses: Assigned, In progress, Submitted, Under review, Accepted, Returned, Resubmitted, Not applicable,
Archived. `fp_review` passes the submitter to `authorize()` as the creator, so no one accepts their own submission.
`fp_audit_package` returns one grant, or one campus of it, as a printable index.

## Screens
Overview, Plans (and one plan, opened from the list), Funding, Progress, Reviews, Committees, What the law asks,
Compliance, Grants (and one grant, by area or by campus), Evidence (a person's own list, and one requirement),
Requirement library, Priorities, Settings, Import. The grants screens are their own page file (`app/pages/grants.js`).

## Security
- Every write is a server function that calls `authorize()` and then checks the plan: the office, or the person who
  leads the campus or department the plan belongs to. Reads use the same check, so a principal sees their own campus.
- Screens read server functions and never a table; `authenticated` has no select on any `pf_` table.
- No student is named anywhere. A needs statement is about groups; the field help says so. Student-level data stays
  in Student Records.
- Drafting help (phase 7) withholds names and identifiers, as Elevate does (0203), and only drafts.
- Retention: no series has been verified for improvement plans. Records are not classified and no destruction date is
  computed. UNVERIFIED — LEGAL REVIEW REQUIRED.

## Sequence
The work order's table. Each phase ships its tests, its sample data (labelled) and a list of what is not built.
