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

## In order from here
0. **Current: Wave 1, close the money and people loop** (`docs/work-orders/2026-12-03-money-and-people-loop.md`,
   decisions in `docs/decisions/0003-wave-1.md`): Microsoft sign-in and district sign-in rules, the Core notification
   service and the Communications Stack, a state reporting service in Core, payroll, then ClassLink, Clever and
   ERP/SIS sync. It goes ahead of the items below (owner, 2026-12-03); the Project Management review waits.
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
