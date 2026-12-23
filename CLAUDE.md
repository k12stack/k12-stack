# K12 Stack: project brief

Read this file first in every session. It replaces the conversation history. Read only the files your task touches.

## What this is
K12 Stack is an open-source operating system for a Texas school district. It is one sign-in and one set of shared records, and every module talks to every other. It runs on a server inside the district. Cloud hosting (Vercel and Supabase) is for development, demos and pilots that use synthetic data.

## Principles
1. **No silos.** Modules share records and announce events. A module never keeps its own copy of a part, vendor, contract, person or student.
2. **Lines are blurred for the work and sharp for authority.** Anyone's work can flow anywhere. Every official action passes one authority check.
3. **People only touch decisions.** The system drafts everything else and hands it forward.
4. **Paper is filed once.** Approved actions archive their documents (sealed with a hash), and those documents are reused to speed up later work. An example is a PO under a board-approved contract.
5. **District rules come from validated policy.** A rule that varies by district is enforced only after a copy of the adopted policy is uploaded and attested.

## Structure
```
core/        identity, roles and authority, events, records, documents, tasks, calendar, assistant, audit
stacks/      stacks/manifest.js describes every stack (the app, docs, catalog test and website read it); one folder per stack with its README and tests/
supabase/    database migrations (Postgres with row-level security); writes go through server functions
app/         the web app (no build step): the demo opens on its people (app/front.js, roles in app/roles.js; the list of stacks is at #/all), then each stack's page files, loaded when the stack is opened (pagesFor, from the manifest); app/vendor/ holds the libraries it serves itself; app/portal.js is each district's public portals (#/d/<slug>, see docs/design/district-portals.md); app/tests/smoke.mjs drives it against app/tests/snapshot.json
             (when screens read new tables or columns, rebuild it with scripts/app-snapshot.sh against a local database built from the migrations and scripts/load-demo.sh, with PGTZ=America/Chicago so "last week" lands where the screens expect; server-function answers for newer screens live in app/tests/rpc-fixtures.js)
             app/me/ is the App (docs/design/app.md): a phone-first screen of a person's to-dos and employee file, served at /me. It is only an interface: it calls the server functions the demo already answers (the list is in app/tests/me.test.mjs) and opens the stacks' own screens
templates/   bulk-import templates (CSV per kind + Excel workbook), generated from scripts/import_spec.py
supabase/seed/          the demo district: demo.sql, then demo_it, demo_it_network, demo_it_cyber, demo_hiring, demo_campus, demo_students, demo_learning, demo_sis and the rest, ending with demo_goals, demo_forecast, demo_sites, demo_capital, demo_areas and demo_bids (scripts/load-demo.sh loads them in order; synthetic; turns on demo logins; never run in a real district)
prototype/   the original single-file clickable demo (reference only; do not add features here)
docs/        stack-map.md, deploy.md, security.md; knowledge-base/ (reference material, e.g. texas-records-management/); design/ (approved designs not yet built)
```
**Student records are not employee records.** The `student` module holds students, guardians, custody and court orders, consent and the disclosure log, and belongs to the Student Records Stack (0099) — separate from the classroom, because transportation, nutrition, safety and child find all need a student without reaching into the LMS. The `employee` module holds employee self-service and belongs to the Employee Stack. The Employee Stack cannot reach a student record: both student capabilities are registered under app `student_records`, and the student side asks `student_campus_scope` (campus assignment, chief over the campus, or Director of Student Services) rather than `campus_scope`, which stays the employee-side answer (0103). Their keys still read `campus.students.view` and `campus.family.manage` — 0103 moved the capabilities, not their spelling. The SIS is inside Student Records (0152–0159, docs/design/sis-safeguards.md): enrollment and registration, attendance, scheduling, report cards and transcripts, discipline and special programs. Every student field has a class in `sis_fields`; restricted fields are masked and revealed one at a time with a logged reason; highly restricted text is stored with `sis_encrypt`; data leaves only through `sis_export_kinds` or a named `sis_shares` row. Screens read server functions, never student tables. Devices and books checked out to students are the Information Technology Stack's (0378), read by both stacks through `_checkout_ok(campus)`; nothing there charges a family. Fees, immunisations, state reporting (PEIMS, TREx, the AAR) and every state code list are **not built**: a state code, deadline or rule is district-entered or says "Pause and confirm".

**Appraisal is not a personnel file.** The `elevate` module holds educator appraisal and professional growth and belongs to the Elevate Stack, under the CAO by default: it is the record of instructional practice, not an HR application. A rubric is data with a version (the State's in the global `elv_library`, a district's copy behind the wall), approved by a second person and sealed; an appraisal keeps its framework version. A proposed rule is shown as proposed and enforces nothing; every number Elevate counts comes from the legal baseline (the R-TX-APR rules of TX-2026.12.1, read through `elv_rules`), never from code (docs/knowledge-base/educator-appraisal/). No score, total or ranking is computed, no event carries a rating, and no student is named in an evaluation (0207). Human Resource hears only that an appraisal closed.

**A plan is not a budget, and a checklist is not compliance.** The `planning` module holds improvement plans and belongs to the Planning and Funding Stack: priority, goal, measurable objective, strategy, action step, person, planned funding, measurement. A plan is approved by a second person and sealed (SHA-256; triggers refuse edits); a change is a new version. Planned money is entered there and labelled planned; actual spending stays in Business and Finance and reaches the stack only by events. What Educ. Code 11.252(a) and 11.253(d) ask is universal data (`pf_sources`, `pf_requirements`) with the day it was read; a person points a need, objective or strategy at an item and the system reports what was pointed at — no screen says compliant. Guidance (the TEA Self-Check Guide) is stored as guidance, never as law. No student is named in a plan. The `federal_programs` module holds grants and compliance (0221): the requirement is the record, the library (`fp_library`) is universal and marked as agency guidance, a file is a Core document linked to every requirement it answers, a second person reviews, and "accepted" is administrative completion, never "compliant". The award's money stays in Business and Finance.

**The instructional calendar is shared.** One calendar for every module: Student Records keeps the school years and days (`school_years`, `school_days`, 0153; `sis.calendar.manage`), and any module's server functions count with Core's `calendar_day_kind`, `calendar_add_working_days` and `calendar_year_for` (0191). A working day is an instruction or staff day; no module keeps a calendar of its own, and where no school year covers a date nothing is counted.

**Departments are not stacks.** A department is an org unit made up of people, roles and a reporting line, and it can move between chiefs. A stack is software, and it does not move. A chief's workspace is built from whatever departments report to them.

## Chiefs and stacks (approved by the owner, Nov 2026; migrations 0015, 0098)
**A district's chief tier is the district's own.** Only two offices are fixed. The **System Architect** is not a chief at all (L6, never approves, holds no department role). The **CFO** is required, because finance and legal settings bind to one accountable office: the board sets the purchasing threshold, and approval limits and policy validation hang off it. Required means the office exists, not that it is a separate person — `account_hats` lets one person hold it in a small district. Every other office is the district's to create, rename, remove and assign, with `save_org_unit` and `assign_department_to_chief`.

**The source of truth is the district's own org chart**: `org_units` (a unit of kind `chief`, each department's `reports_to`). `chief_defaults` is only the suggested office list to start from, and `stack_catalog.default_chief` only what the setup wizard proposes. `stack_chiefs()` answers "who has this stack?" from the chart; Core › Stacks shows that, and falls back to the suggestion for a stack the district has not placed yet. Never assert in code or a test which office owns a stack, and never resolve a chief by a hardcoded id — use `chief_head_over(department)`.

In a given district every stack sits under exactly one chief, every department belongs to exactly one stack, and every database module (`stacks.id`) belongs to exactly one stack, so no two stacks share a screen, a department or a table. The table below is the **default** assignment, not the structure.

| Chief | Stacks (app id) | Departments |
|---|---|---|
| COO, Chief Operations Officer | Work Order (`work_orders`), Facility Rental (`facility_rentals`), Project Management (`projects`), Energy Management (`energy`) (0163, docs/design/energy.md), Transportation (`transportation`) (0237, 0238, 0239, 0240, 0241, 0242, 0243, docs/design/transportation.md) | Maintenance, Facility Rentals, Construction and Capital Projects, Energy Management, Transportation |
| CFO, Chief Financial Officer | Business and Finance (`business_office`), Planning and Funding (`planning_funding`) (0213, 0214, 0221, docs/design/planning-funding.md; sources in docs/knowledge-base/planning-funding/) | Purchasing, Accounts Payable, Planning and Accountability, Federal Programs |
| CHRO, Chief Human Resources Officer | Human Resource (`hr`), Employee (`campus`) (renamed and moved from the CAO in 0096; app id and module keep their old names) | Human Resources, Campus Services |
| CTO, Chief Technology Officer | Information Technology (`technology`) | Information Technology |
| Chief of Staff (`cos`) | Board and Governance (`governance`) (0167, docs/design/governance.md), Public Information (`public_information`) (0174–0179, 0371, 0372, its rules in baseline TX-2026.12.0, 0176; docs/design/public-information.md) | Board Services and Governance, Public Information Office |
| CCO, Chief Communications Officer | Communications (`communications`)* | Communications |
| CAO, Chief Academic Officer (0061) | Teaching and Learning (`learning`) (0076–0081, docs/design/lms.md), Student Records (`student_records`) (0099), Elevate (`elevate`) (0186–0203, 0207, docs/design/elevate.md; sources in docs/knowledge-base/educator-appraisal/) | Curriculum and Instruction, Student Services, Educator Effectiveness, plus every campus (org units of kind `campus`, not catalog departments) |

\* coming soon: `status = 'coming_soon'` lists it in the wizard but it can't be turned on. Building one means setting it to `live` in its migration. Inside every department the roles are Clerk < Specialist < Manager < Assistant Director < Director. A new stack adds its row and departments to the catalog; it never reuses another stack's department or module. Stacks relate only through events (`stack_relationships` lists them).

## Authority model (do not change without the owner's approval)
| Level | Who | Controls | Never |
|---|---|---|---|
| L6 System Architect | program owner | Structure, chiefs, role catalog, role assignments, integrations, security. At least two at all times, and the superintendent as the backup from Settings (owner, 2026-12-22; 0354). Step-up sign-in; sessions time out after 20 minutes. | Approve anything, read records, or hold a department role |
| CFO (a chief) | finance | District policy and finance/legal settings: policy validation, purchasing threshold (by board action), approval limits, Social Security | Restructure the system |
| Chiefs | COO, CFO, CHRO, CTO, Chief of Staff, CCO | Their own departments: heads, staffing, limits within the board threshold, rules, delegation, access reviews | Move departments between chiefs |
| Dept roles | Clerk < Specialist < Manager < Assistant Director < Director | Clerk enters records. Specialist corrects anyone's entries. Manager+ approves within a limit. Director staffs the department. | Approve their own work |
| L5 Superintendent | reads everything (owner, 2026-12-11) | Executive brief, approvals named in policy, change requests. Reads every record and may ask the assistant anything; a student or health record opens after a notice that is logged. Menus stay short. | Administer the system |
| L0 Trustee | Trustee Portal | Forum (Gov't Code 551.006), board questions, packets, training, conflict affidavits | Read district records |

Self-service sign-up (approved by the owner, Nov 2026): whoever creates an organization wears two hats, each its own staff record: System Architect (Core only, never approves) and Director of each stack they turn on. "Acting as" switches hats (`account_hats`, `switch_hat`). Each hat is checked separately.

Rules everywhere: no one approves their own work. Whoever creates a vendor or employee record can't pay it. No limit can exceed the board threshold. Every official action is checked against an approver list on the server, not only by hiding buttons. Refusals are logged.

## Events (how stacks connect)
Stacks publish and subscribe; they never call each other directly. The event name format is `stack.thing.happened`. See docs/stack-map.md for the catalog. Each record carries a `trace` linking it to the events that created it, so anyone can see why a record exists.

## Conventions
- Plain-language UI copy, short sentences, sentence case. Cite the law or policy behind any rule (e.g. "TEC 44.031").
- Any number on screen must click through to the records behind it.
- Tasks (public information requests, board questions, trustee requests) use one engine: assign to several people, delegate down the org chart, record who completed what, show everyone on the task.
- Synthetic data only outside a district's own server.
- Anything a district sets up must be bulk-loadable: add a kind to scripts/import_spec.py and `_import_row` when a stack adds something districts configure.
- District choices go in the settings registry (with an owner, type and limits), not in code.
- Organizations (docs/organizations.md): one database, many districts. Every district table has org_id and the restrictive `org_wall` policy; every SECURITY DEFINER function is owned by k12_app, which can't bypass row-level security. In a migration, call `select _org_table('new_table');` for each new district table and end with `select _hand_functions_to_app();`. Never add to the cross-district allowlist without the owner's approval. core/tests/orgs.test.sql fails if any of this is missed.
- **Global or per-district (owner decision, 2026-11-30).** Whose data the table holds decides, and nothing else. **Universal data is global**: one table outside the wall, read-only to staff and server functions, written only by migrations — state and federal law, an agency's published code lists, a standards catalogue, anything the same for every district that no district may change. **District-specific data is per-district**: behind the wall with org_id and `org_wall`. The test is "would two districts ever hold different values here?", not "is it reference data" — if they would, it is per-district however static it looks. A district's own choices *about* universal data are district data. A new global table is added to the list in core/tests/orgs.test.sql in the same pull request, saying which of the two cases it falls under; that needs no separate approval.
- Every change to the database is a numbered file in supabase/migrations, committed before or with the change to the dev project. Demo data goes in supabase/seed, never in a migration.
- Legal holds block deletion at the database. A new table that holds district records and can ever be deleted calls `select _legal_hold_guard_on('table');` in its migration, and gets classified through `classify_record` (0070). A server function that deletes catches the `legal_hold` error and refuses with the reason.
- **One work order at a time.** Work not in the current work order goes in docs/backlog.md as one line, and is not built.
- Security rules are in docs/security.md: no keys in code (scripts/check-secrets.sh enforces it), every write is a server function, AI runs on the server and only drafts. A person may save their own AI key (Core `ai_personal_keys`, 0201): stored encrypted, never shown again, used only for their own drafting help; a district can turn it off with `ai_personal_keys`.
- Post-quantum rules are in docs/security.md › Post-quantum readiness: hybrid ML-KEM TLS on every address, verify-full database connections, AES-256 for stored secrets (`sis_encrypt`, never bare `pgp_sym_encrypt`), SHA-256 or stronger hashes, and no algorithm hard-coded at call sites.

## TEXAS RECORDS MANAGEMENT KNOWLEDGE BASE
`docs/knowledge-base/texas-records-management/` is the reference for retention, legal holds, disposition and public information. Structured series are in its `data/` folder. Before you build or change anything that keeps, deletes, holds or discloses records:
1. Read the knowledge base README and the sections your change touches.
2. Take legal and retention requirements only from authoritative sources (statutes, TSLAC schedules and rules, agency guidance), as listed in its SOURCES.md.
3. Keep legal requirements and recommended practices apart, and label which is which.
4. Never invent a retention period, series number, statute or citation. If you can't find one, write "UNVERIFIED — LEGAL REVIEW REQUIRED".
5. Keep source citations in any documentation or UI copy you generate.
6. Name legal uncertainties. Don't compute dates from periods that aren't VERIFIED, are compound, are AV without a district-set length, or are PERMANENT.
7. Never authorize destruction because an AI recommended it. Destruction needs an authorized person's approval, checked on the server.
8. Respect active legal holds; a hold blocks destruction at the database.
9. Account for district extensions: a district may keep records longer than the TSLAC minimum, never shorter (LGC §203.042).
10. When a legal or schedule change is verified, update the knowledge base by its GOVERNANCE.md procedure (no silent overwrites; log it in CHANGELOG.md) and rebuild the data with `data/build_data.py`.

Legal and governance configuration (authority hierarchy, settings with dependencies and impact previews, holds, destruction gates, parent permissions, AI restrictions) is specified in `docs/knowledge-base/legal-governance/`. Build to its implementation plan (section 15) and port its reference-model scenario tests to SQL tests; never hard-code an interpretation it marks LEGAL REVIEW REQUIRED or UNVERIFIED.

## Tests
Each stack has its own tests. Run only the touched stack's tests for small changes. Run all tests before a release.

## Build order
The build plan is `docs/build-plan.md`. The stack list is `stacks/manifest.js`. A stack is done when
`stacks/tests/contract.test.mjs` passes for it. To add one, follow "Adding a stack" in `stacks/README.md`.
A new stack starts with research and a game plan before any code: `docs/stack-playbook.md` (owner's rule, 2026-12-12).
