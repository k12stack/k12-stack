# Planning and Funding

The Planning and Funding Stack (`planning_funding`; modules `planning` and `federal_programs`; departments Planning
and Accountability, and Federal Programs). Work order `docs/work-orders/2026-12-11-planning-funding.md`; design
`docs/design/planning-funding.md`; decisions `docs/decisions/0009-planning-funding.md`; sources
`docs/knowledge-base/planning-funding/`; the owner's directive `docs/design/planning-funding-directive.md`.
0213 registered the stack. Phase 2 (0214) is core planning and makes it live. Phase 3 (0215) is versions, copy-forward,
review windows and reviews, overdue work and bulk loading. `federal_programs` holds grants and compliance (0221).

One record from a district priority to a measured outcome: priority, goal, performance objective, strategy, action
step, person, planned funding, measurement.

## Rules
- **A draft decides nothing.** A plan is submitted, then approved by someone other than the person who submitted it
  (`pf_decide_plan` passes the submitter to `authorize()` as the creator).
- **Approved means sealed.** Approval fingerprints the plan's content (`_pf_tree`, SHA-256). Triggers refuse any edit
  to an approved plan's needs, goals, objectives, strategies and planned funding, whoever asks.
- **A change is a new version** (`pf_revise_plan`). The approved plan stays in force and sealed while a draft copy is
  changed. When the copy is approved the old version is Superseded, and its action steps, measurements, reviews and
  strategy statuses move to the new one (`copied_from`). A superseded plan never changes and is never counted
  (`_pf_can_count`). A goal's `line` keeps a campus goal under its district goal across versions.
- **Next year starts from this year** (`pf_copy_plan_forward`): a draft with dates and fiscal years moved a year.
  This year's plan and its measurements are not touched.
- **A review is filed once.** The district sets the windows; no law sets the dates. A review's actual value is the
  latest measurement on file; a person writes the rest and names the evidence. A filed review is not edited.
  Up to ten files can go on it until it is filed (`pf_review_files`, 0842), on the website and the phone.
- **Spent beside planned (0842).** Planning keeps no books. `pf_plan_money` asks Finance (`planning.plan_spending.asked`, at most once an
  hour for each account or award) and Finance answers from the general ledger (`finance.plan_spending.sent`). An amount is shown as
  spent only where the account or award is named by one strategy and by no other plan in force; the rest say why they can't be tied, and
  nothing is split. For whoever leads the plan, Planning and Accountability, finance and the superintendent.
- **Committees** (0220). A roster by seat, meetings recorded once, and eight checks beside Educ. Code 11.251(b) to
  (e), 11.252(e) and 11.253(g) (`_pf_committee_checks`): true is what the record shows, false is what it shows
  otherwise, null is for a person to look at. They block nothing. A non-staff member is a name and a seat.
- **Grants and compliance** (0221). The requirement is the record: campus, responsible person, date, files, history.
  The library (`fp_library`) is the TEA Self-Check Guide's Title I, Part A items, stored as agency guidance beside
  the statute each cites. A file is a Core document linked to every requirement it answers. Review is by a second
  person; a return needs a reason. "Accepted" is administrative completion; nothing says compliant. The award's
  money stays in Business and Finance. Tests: `tests/federal.test.sql`.
- **One grant, two offices** (0357). `fp_awards` is what Business and Finance announced. A grant record is linked by
  choosing an award, never by typing an id; from then on its number, agency, period and amount come from there.
- **A plan on paper** (0365). `_pf_paper` writes one list of blocks that the website (`app/paper.js`), the phone and
  the public page draw. Only an approved plan prints.
- **A plan in public is a person's choice** (0365). `pf_publications` keeps the copy made when it was put there:
  sealed version only, staff by job title, no action steps. `_pf_private_words` refuses a name on file, an email
  address or a long number. A newer version takes the old one down.
- **An old plan comes in as a draft** (`_pf_import_line`), never into an approved plan, and nobody is told.
- **One reminder a morning** (`_fp_remind`) to whoever answers for what is due soon or late.
- **One download** (`fp_package`): the requirement list and its files, each checked against its fingerprint.
- **Overdue work is shown, never reassigned**, to whoever leads the plan, after `planning_escalate_days`.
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

Planned funding on a plan names its grant from the same list (0783): `pf_plan` gives the choices as `grants`, on the website and the phone.
A Planned funding file may still carry the id in `grant_ref`.

## Data
District tables (behind the wall, legal-hold guarded): `pf_priorities`, `pf_plans`, `pf_needs`, `pf_goals`,
`pf_objectives`, `pf_strategies`, `pf_actions`, `pf_funding`, `pf_measurements`, `pf_review_windows`, `pf_reviews`,
`pf_committees`, `pf_committee_members`, `pf_meetings`, `pf_meeting_attendance`, `pf_committee_actions`.
Universal tables (global, written only by migrations): `pf_sources`, `pf_requirements`.
A plan names its school year as text and its campus or department by org unit id, so the stack runs alone.
Retention: not classified. No series is verified for improvement plans. UNVERIFIED — LEGAL REVIEW REQUIRED.

## Events
Published: `planning.plan.submitted`, `planning.plan.returned`, `planning.plan.approved` (with the fingerprint),
`planning.plan.revision_started`, `planning.strategy.assigned`, `planning.action.assigned`,
`planning.objective.measured`, `planning.review.filed`, `planning.committee.met`, `planning.plan.published`,
`planning.plan.unpublished`, `federal_programs.grant.saved`. It listens to `finance.grant.saved`.
Notices: `planning.assigned`, `planning.plan_decided`, `federal_programs.due`, and since 0810 `planning.step_due` (an action step's owner, once before the date and once after)
and `planning.review_due` (whoever leads the plan, with how many objectives still have no review). `_daily_planning_notices` sends them; `pf_reminders` keeps what was said.
`planning_notices_on` turns both off and `planning_remind_days` says how early. The App: to-dos `planning.action`, `planning.approve`, `planning.review`.
Import kinds: `planning_priorities`, `planning_review_windows`, `planning_plans`.

## Settings
`planning_progress_stale_days` (category Planning and Funding): days without a measurement before an objective is
listed as needing an update. `planning_escalate_days`: days overdue before an action step is shown to the plan's lead.
`federal_reminders_on` and `federal_late_reminder_days`: the morning reminder. All are district choices; no law sets them.

## Tests
`stacks/planning/tests/core.test.sql`: who may start, edit, submit, approve and read; the gap lists; the seal at the
database; three funding sources on one strategy; measurements and standing; the campus rule; events, notices, refusals.
`stacks/planning/tests/versions_reviews.test.sql`: a new version and what moves on approval; superseded plans; the
campus rule across versions; copy-forward; review windows and reviews; overdue work; bulk loading.
`stacks/planning/tests/committees.test.sql`: who keeps and sees a committee; each check against its subsection; seats
ended, not deleted; meetings recorded once; the public meeting after the rating; the staff development approval.

`stacks/planning/tests/spent_and_files_demo.test.sql`: what can be tied to spending and what can't; files on a review.
`stacks/planning/tests/plan_notices.test.sql`: who hears before and after a step's date and a review date, once, and nobody when it is off.

`core/tests/grants_plans_demo.test.sql`: the award and its record, paper, the public page, the sheet, reminders, the download.

## Not built
See the work orders and `docs/backlog.md`. In short: needs-data import and charts, templates, state compensatory education, drafting help, retention.

## Used by itself (0523)
Sheets: Improvement plan, Needs behind a plan, Money planned in a plan, Results for the plan. Rows go through the plan's own functions, so a loaded
plan is a draft that a second person approves. With no chart of accounts here, an account code is kept in the note as typed and marked not checked.
Any plan prints and downloads (`app/plan-print.js`); a draft says it is not approved. `tests/planning_alone_demo.test.sql`.
