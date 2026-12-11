# Planning and Funding

The Planning and Funding Stack (`planning_funding`; modules `planning` and `federal_programs`; departments Planning
and Accountability, and Federal Programs). Work order `docs/work-orders/2026-12-11-planning-funding.md`; design
`docs/design/planning-funding.md`; decisions `docs/decisions/0009-planning-funding.md`; sources
`docs/knowledge-base/planning-funding/`; the owner's directive `docs/design/planning-funding-directive.md`.
0213 registered the stack. Phase 2 (0214) is core planning and makes it live. `federal_programs` has no tables yet.

One record from a district priority to a measured outcome: priority, goal, performance objective, strategy, action
step, person, planned funding, measurement.

## Rules
- **A draft decides nothing.** A plan is submitted, then approved by someone other than the person who submitted it
  (`pf_decide_plan` passes the submitter to `authorize()` as the creator).
- **Approved means sealed.** Approval fingerprints the plan's content (`_pf_tree`, SHA-256). Triggers refuse any edit
  to an approved plan's needs, goals, objectives, strategies and planned funding, whoever asks. A change is a new
  version (not built yet).
- **Doing the work is not editing the plan.** Action steps, a strategy's status and measurements carry on after
  approval.
- **An objective is measurable or it says what is missing** (`_pf_objective_gaps`). A plan with an objective that is
  not measurable, a strategy with no responsible person, or no finding in its needs assessment is not submitted
  (`_pf_plan_gaps`; the screen and the server use the same list).
- **A finding names its data.** A need with no data source is not kept. A need is about groups, never a named student.
- **A campus carries the district's required goals.** A district goal can be marked required for every campus; a
  campus plan is not submitted without a goal that supports it, once the district plan is approved.
- **What the law asks is data.** `pf_sources` and `pf_requirements` are universal: the ten items of Educ. Code
  11.252(a) and the ten of 11.253(d), read on 2026-12-11. A person points a need, objective or strategy at an item.
  The system reports what was pointed at. **No screen says a plan is compliant.**
- **Read or not counted.** Nothing is counted from the TEA guide, ESEA or 2 CFR part 200; they were read only in
  paraphrase. No attorney has reviewed any reading.
- **Planned is not spent.** Planned funding is entered here by source, account code (a Core record) and the finance
  grant's id. Actual spending stays in Business and Finance and is not shown. Nothing here creates a purchase order,
  a journal entry or a payment.
- **The board's action is recorded, not required** (decision D9).
- **Who sees what.** The office and chiefs see every plan. A person sees the plan of the campus or department they
  lead, a plan they own, and any plan they have work in. Every staff member sees an approved plan. Screens read
  server functions; `authenticated` has no select on any `pf_` table.

## Data
District tables (behind the wall, legal-hold guarded): `pf_priorities`, `pf_plans`, `pf_needs`, `pf_goals`,
`pf_objectives`, `pf_strategies`, `pf_actions`, `pf_funding`, `pf_measurements`.
Universal tables (global, written only by migrations): `pf_sources`, `pf_requirements`.
A plan names its school year as text and its campus or department by org unit id, so the stack runs alone.
Retention: not classified. No series is verified for improvement plans. UNVERIFIED — LEGAL REVIEW REQUIRED.

## Events
Published: `planning.plan.submitted`, `planning.plan.returned`, `planning.plan.approved` (with the fingerprint),
`planning.strategy.assigned`, `planning.action.assigned`, `planning.objective.measured`. It listens to nothing yet.
Notices: `planning.assigned`, `planning.plan_decided`. The App: to-dos `planning.action` and `planning.approve`.

## Settings
`planning_progress_stale_days` (category Planning and Funding): days without a measurement before an objective is
listed as needing an update. A district choice; no law sets it.

## Tests
`stacks/planning/tests/core.test.sql`: who may start, edit, submit, approve and read; the gap lists; the seal at the
database; three funding sources on one strategy; measurements and standing; the campus rule; events, notices, refusals.

## Not built
See the work order. In short: new versions, bulk loading, review cycles, committees, publishing, grants and
compliance, actual spending, drafting help, retention.
