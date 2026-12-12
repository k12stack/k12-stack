# Build plan

The one plan. Work happens one work order at a time (CLAUDE.md, Conventions); anything else waits in
`docs/backlog.md` as one line. The stack list is `stacks/manifest.js`, and a stack is done when
`stacks/tests/contract.test.mjs` passes for it.

## Done
1. Brief and stack map.
2. Core: events, tasks, records, authority, the audit chain (`0002`).
3. The stacks ported and built: Work Order, Facility Rental, Project Management, Business and Finance, Human
   Resource, Employee, Teaching and Learning, Student Records, Information Technology.
4. Realign to Core (`docs/work-orders/2026-12-01-realign-to-core.md`): one stack manifest that the app, the database,
   the docs and the website all follow; a contract every live stack passes; each stack runs alone; screens load on
   demand; each stack shows its own settings; the callable API, the settings registry and the law the code cites are
   checked by tests; the demo uses the design system's tokens.
5. Business and Finance (`docs/work-orders/2026-12-01-business-and-finance.md`, migrations 0091–0141, applied and the
   demo reloaded 2026-12-03): purchasing, payables, the general ledger, budget, receipts, receivables, activity funds,
   investments, grants, capital assets, leases and debt, the board report and switching over. Not built until their
   sources are supplied (see `docs/backlog.md`): the state budget and actual files (V-01), the AFR data feed (V-02),
   the financial rating worksheet (V-13), lease amortization (V-10) and depreciation. Payroll waits for its own order.

6. Wave 1, close the money and people loop (`docs/work-orders/2026-12-03-money-and-people-loop.md`, migrations
   0142–0150, built 2026-12-03 on branch `w1/wave-1`, not yet applied; summary `docs/work-orders/2026-12-03-wave-1-summary.md`):
   Microsoft, ClassLink and Clever sign-in with district rules; Core notifications; the Communications Stack (live);
   the state reporting service; payroll on synthetic data; the sync engine with vendors as its first domain. Waiting
   for source files: federal and TRS tables (P-01, P-03), withholding-order limits (P-06), period report layouts
   (P-04, P-05), the first state collection (R-01), texting rules (C-01), the bank's deposit file (V-19).

7. Elevate, phases 1 to 3 (`docs/work-orders/2026-12-09-elevate.md`, migrations 0186–0187, built 2026-12-09, not yet
   applied): the instructional effectiveness backbone. The framework engine with T-TESS, the T-TESS 2 pilot rubric
   behind its gate and the T-PESS standards; governance and sealing; cycles and assignments; visits, evidence,
   feedback, goals, ratings and the employee's side; instructional priorities; group trends. Not read and so not
   counted: the Education Code sections and the text of 19 TAC chapter 150. This is the current work order; it
   pauses Public Information after its phase 6.
   Phase 5 (0188, built 2026-12-09, branch `elevate/phase-5`, not yet applied): growth plans fed by feedback and goals,
   the resource library, instructional coaches, learning recorded and never counted as evidence, four import kinds.
   Phases 4 and 6 to 12 (0189–0198, built 2026-12-09, branch `elevate/phases-4-12`, not yet applied; the owner asked
   for every remaining phase at once): standards and adopted materials from Teaching and Learning; the Texas rules in
   the legal baseline (TX-2026.12.1) and counted for T-TESS; student growth; principals under T-PESS; notices, the
   report and release under Educ. Code 21.355; calibration and trends; the Teacher Incentive Allotment workspace;
   drafting help behind `ai_check`; records under SD3575-05. The module is complete as specified; what remains is the
   owner's and counsel's review (decisions P4, P7, P8, P10).
8. Need-to-know reads and the role-based home screen (`docs/work-orders/2026-12-10-role-home-and-need-to-know.md`, opened
   2026-12-10 by the owner from the demo audit; it runs beside Elevate at the owner's direction). Part A tasks 1 and 2
   (0217 and 0218, built 2026-12-10 and 2026-12-11): 81 of the 90 tables that any employee
   could read are now read by the owning stack's staff, the departments and people named on the record and the chief
   over them; a per-role read test guards it, and the employee ID is out of the staff directory. Task 3 (menu rules for eight stacks), 3a (the superintendent reads everything) and 3b (a notice before protected
   records) are not started. The home screen itself is the App work order (`docs/work-orders/2026-12-10-app.md`).

8. The App (`docs/work-orders/2026-12-10-app.md`, opened 2026-12-10; phase 1, my work, built in 0208 on branch
   `app/phase-1`, not yet applied; phase 2, the shell at `/me`, built on branch `app/phase-2`; phase 3, the dashboard, built in 0209 on branch
   `app/phase-3`; phase 4, check cards, built in 0210 on branch `app/phase-4`; none applied yet): a phone-first screen for a
   person's work, with role to-dos, a dashboard, the employee file and an assistant bar. It is only an interface: every
   row and action is the demo's own (`docs/design/app.md`). Paused on 2026-12-11 for Planning and Funding; Elevate waits on review.

9. Planning and Funding (`docs/work-orders/2026-12-11-planning-funding.md`, opened 2026-12-11; phase 0 applied in 0213;
   phase 1, research and design, done; phase 2, core planning, applied in 0214; phase 3, versions and reviews, applied in
   0215; phase 4a, committees, built in 0220 on branch `planning-funding/4-committees`, not yet applied): district, campus and department improvement plans from priority to measured outcome, approved by a
   second person and sealed, with planned funding and what Educ. Code 11.252(a) and 11.253(d) ask as data. Live from
   phase 2. Grants and compliance, committees, publishing, actual spending and drafting help are later phases.
   This is the current work order; the App waits.

## In order from here
0. **Apply Wave 1** after the owner merges `w1/wave-1`: Apply migrations, Load demo, the owner steps in the summary.
1. **Finish the realign work order's owner decisions**: apply migrations, which cited laws become baseline rules
   (`docs/audits/rule-coverage.md`), which unused functions to close (`docs/audits/api-unused.md`), which Edge
   Functions to deploy, the branch and project cleanup (`docs/audits/2026-12-cleanup-list.md`), and the GoDaddy
   domain check.
2. **Review each live stack as its customer would**: screens, decisions and the recommendation behind each one
   (a recommendation grounded in local policy, procedure, industry standard or law, or a recommendation to pause and
   research). One stack per work order.
3. **Coming-soon stacks, one at a time**, each by "Adding a stack" in `stacks/README.md`: Transportation, Energy
   Management, Board and Governance, Communications, then the District AI Assistant.
4. **The SIS inside Student Records**: attendance, discipline, fees, scheduling, immunisations, special programs,
   PEIMS and transcripts.

Before any pilot with real data: the entity that takes ownership, a second human reviewer for anything touching
money, production following `release` (decision 0002) and branch protection.
