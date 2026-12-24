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
   the financial rating worksheet (V-13), and lease amortization (V-10). Payroll waits for its own order.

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

## Where things stand (2026-12-12)
Everything through migration 0221 is applied to the demo database and the demo data is loaded; where an item above
still says "not yet applied", this section is the newer word. Sixteen stacks are live in the demo: Core, Work Order,
Facility Rental, Project Management, Energy Management, Business and Finance, Planning and Funding, Human Resource,
Employee, Teaching and Learning, Student Records, Elevate, Information Technology, Board and Governance, Public
Information, Communications and Transportation (riders, stops, runs and routes by hand, drawn on a map). The District AI
Assistant is coming soon. The demo runs on
synthetic data. Nothing here is ready for a district's real records: see "Before any pilot" below.

| Work order | State | What is left |
|---|---|---|
| The App (`2026-12-10-app.md`) | **Current.** Phases 1 to 5 and 7 live; phase 8 (phone notifications, 0222) applied and its sender deployed, waiting on the owner's keys; phase 9 closed; "how many" answers and the model on the device (6), the Orbit sign-in and sign-in landing on the App (10) built; four more to-do sources built (0225, not applied) | 6 the first run of the model on a phone and the model on a district server; 10 the website and the check of words and tokens; the push keys; applying 0225 and loading the demo district again |
| The iPhone app does the work itself (`2026-12-15-app-native.md`) | **Current.** Opened 2026-12-15 at the owner's direction; the voice release waits. Phase 1 built (0227, not applied): demo people by role, native work orders with directions, troubleshooting ideas and close-out, leave decisions, Apple Intelligence moving around the app | Merging, applying 0227, reloading the demo and a TestFlight build; then the other to-do kinds (2) and photos, tags and reminders (3) |
| Mileage the iPhone app tracks (`2026-12-15-app-mileage.md`) | Opened 2026-12-15 at the owner's direction. Part 1 live (0230): opt-in tracking with home and base on the phone, the end-of-day decision card, approved days on the person's monthly mileage report; the route never leaves the phone. Part 2 built (0232, not applied): the month's request goes for approval by itself on the 3rd, $0.75 a mile default, supervisor's to-do with checks, and an opt-in "Share my location with my supervisor" with a staff map for the reporting line, work hours only | Merging, applying 0232, reloading the demo and a TestFlight build; real driving to tune trip detection; HR and counsel on consent, hours, who sees, the taxable part of $0.75 and the auto-submit as signature |
| More Siri shortcuts (`2026-12-15-more-shortcuts.md`) | Opened 2026-12-15 at the owner's direction, beside the native app work. Built (0228, not applied): eleven answers (approvals, work orders, time to resolve, cleanliness, KPIs, contractor pay, old invoices, leave, my requests) and a technology request; Siri's "Ask a question" and "Submit a work order" | Merging, applying 0228, reloading the demo and a TestFlight build; then Apple's Siri preview when the build machines have Xcode 27.3 |
| Cleanliness inspections (`2026-12-16-cleanliness-inspections.md`) | Opened 2026-12-16 at the owner's direction. Built (0270, not applied): cleanliness inspections by campus and area on APPA's five levels, for Maintenance managers and above, with the Cleanliness screen, follow-up work, to-dos for campuses due, and sample data in the demo. | The owner's merge, the migration and a demo reload. The screen opened in a browser. The areas, targets and who may inspect are the owner's to confirm (listed in the work order). A walk screen in the iPhone app is its own work. |
| The voice release for iPhone and iPad (`2026-12-13-voice.md`) | Opened 2026-12-13 at the owner's direction; the App waits. Answers in Core built (0226, not applied); the native app and its Siri shortcuts built in `ios/` (no migration), not yet run on a real iPhone | The owner's Apple and Codemagic steps, a TestFlight build and the first run by voice; then Apple's Siri preview |
| Role home and need-to-know (`2026-12-10-role-home-and-need-to-know.md`) | Part A tasks 1 to 2b applied (0217, 0218, 0223); 3, 3a and 3b built (0224: menu rules for eight stacks, the superintendent reads everything, the notice before protected records), not applied | Applying 0224 and counsel's answers on the notice; ask anything (needs a design first). Sign-in lands on the App, more to-do providers, the employee file for everyone and the two small defects are built in the App's pull request (0225, not applied) |
| Planning and Funding (`2026-12-11-planning-funding.md`) | Phases 0 to 3, 4a and 5 applied (0213 to 0215, 0220, 0221) | 3b needs data and templates; 4b publishing; grants follow-ons; 6 actual spending (needs finance events); 7 drafting help |
| Elevate (`2026-12-09-elevate.md`) | Complete as specified | The owner's and counsel's review (P4, P7, P8, P10) |
| Public Information (`2026-12-06-public-information.md`) | Phases 1 to 6 | 7 redaction and legal approval; 8 public portal; 9 memory and analytics; 10 security review |
| Energy Management (`2026-12-05-energy.md`) | Built through its early phases | The later phases in its table |
| Business and Finance, Wave 1 | Applied | The source files listed in items 5 and 6 above (state files, TRS and federal tables, report layouts) |

## In order from here
One work order at a time. The order puts trust before breadth: a district believes a product whose access, records and
sign-in are right before it cares how many stacks there are.

1. **Finish the App** (current): phone notifications live with keys; sign-in lands on the App; Gemma (phase 6); the
   Orbit sign-in and alignment with the website (phase 10).
2. **Finish need-to-know**: the three access tasks and the notice before protected records. This is the largest
   open trust item and it gates every customer review.
3. **Customer reviews, one stack per work order**, in the order of who is looking: Business and Finance (TASBO),
   Human Resource (the CHRO's review), then Work Order, Project Management and Energy Management (the owner's own
   field). Each ends with the stack's decisions carrying a recommendation grounded in policy, procedure, standard or
   law.
4. **Close the open stacks**: Public Information phases 7 to 10; Planning and Funding 3b and 4b; Energy's later phases.
5. **Transportation**: opened 2026-12-12 (`docs/work-orders/2026-12-12-transportation.md`). Research, the game plan,
   phase 1 (the rules, read, 0237), phase 2 (the foundation, 0238), phase 3 (maps, 0239), phase 4 (distance and
   eligibility, 0240), phase 5 (scenarios, 0241; the routing worker, 0242), phase 6 (live buses, 0243) and phase 7
   (drivers and the fleet, 0244), phase 8 (trips, 0245), phase 9 (special transportation and incidents, 0246), phase 10 (State reports, 0247) and phase 11 (the assistant and records kept, 0248) are built and wait for the owner's merge (`docs/work-orders/2026-12-16-transportation-release.md`). Deploying the routing worker's door and `zonar-pull`, where a district runs the
   worker, and whether a district reads Zonar are the owner's and the district's decisions. All eleven phases are
   built; the director's review is next. Real roads, addresses and turn by turn (0760 to 0763, built 2026-12-24) wait for
   the owner's yes (`docs/work-orders/2026-12-24-transportation-real-roads.md`).
6. **New stacks**, each replacing a recurring subscription, in `docs/backlog.md` › Stack candidates. First two:
   Child Nutrition, then Safety and Emergency Management.
7. **The SIS's unbuilt parts** (fees, immunisations, state reporting) as their sources are supplied.

Owner steps that no work order can do: the source files above; counsel's review of Elevate and the records
questions marked UNVERIFIED; the push keys; "Allow GitHub Actions to create pull requests" in the WEB repository.

Before any pilot with real data: the entity that takes ownership, a second human reviewer for anything touching
money, production following `release` (decision 0002) and branch protection.
