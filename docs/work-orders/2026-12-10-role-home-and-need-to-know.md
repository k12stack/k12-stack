# Work order: need-to-know reads and the role-based home screen

Opened 2026-12-10 by the owner, from the audit "K12 Stack demo audit: role-based home screens" of the same day. The
owner's requirement: you sign in and get your job screen and your personal employee data tab. The job screen has two
tabs, your to-do list and a dashboard with customizable KPIs. Everyone has access only to what they need to see.

The audit found the demo organized around stacks, not people, and 90 district tables readable by any employee. Access
comes first: a home screen built on the old read rules would look role-based while the data underneath stayed open.

One pull request per part. Nothing merges or reaches a database without the owner's word. Part A changes the
authority model (CLAUDE.md, "do not change without the owner's approval"); the owner asked for it on 2026-12-10.

## Part A: access

| # | Task | What ships | State |
|---|---|---|---|
| 1 | Close the open tables | 0207: 81 of the 90 tables read by the owning stack's staff, the departments and people named on the record, and the chief over them. Nine stay open to every employee, each with its reason in the migration. Eight helper functions: `app_staff`, `dept_staff`, `module_staff`, `office_staff`, `dept_head`, `core_admin`, `legal_staff`, `sis_reader`. | Built (0207), not applied |
| 2 | A per-role read test | `core/tests/need_to_know_demo.test.sql`: fails if any table is opened to "any staff" again, and signs in as fifteen demo people to check what each can and cannot read. | Built |
| 2a | Hide the employee ID | 0208 (owner, 2026-12-11): `people.employee_id` leaves the staff directory. Human Resources, Payroll, the superintendent and the person themself read it through `employee_id_of()` and `employee_ids()`; the seven Human Resource views ask the function. | Built (0208) |
| 3 | Menu rules for the eight unfiltered stacks | Work Order, Facility Rental, Project Management, Energy Management, Business and Finance, Board and Governance, Public Information and Communications show each role only the screens it uses. The superintendent has access to everything but "shouldn't be overwhelmed with menu options" (owner, 2026-12-11): a short menu by default, with every other screen one step away under "All screens". These stacks define no capabilities yet, so this needs a Core function that names the part a person plays in a stack (as `elevate_roles()` does) before the manifest can filter on it. | Not started |

| 3a | The superintendent reads everything | Owner, 2026-12-11. 0207 already lets the superintendent read the 81 tables it touched. This task sweeps every other read rule and server function (payroll, personnel files, student records, appraisal) so none refuses the superintendent, and puts the protected-record notice (task 3b) in front of the ones that need it. | Not started |
| 3b | A notice before protected records | Owner, 2026-12-11: "Anything like HIPAA and FERPA need to carry that warning prior to access." Before a person opens a student education record or a health record, the screen names what kind of record it is and the law the district has attached to that class, the person acknowledges it, and the acknowledgement is logged. It builds on what Student Records already has (`sis_fields` classes, reveal with a logged reason). Which statute covers which class is the district's setting, confirmed by counsel; where none is set the notice says "Pause and confirm". | Not started |

## Part B: the home screen

| # | Task | What ships | State |
|---|---|---|---|
| 4 | `my_home()` in Core | One server function: the parts a person plays across every stack, their to-dos and the count | Not started |
| 5 | The to-do contract | Each stack registers one provider (kind, title, why, due, link), already authority-checked. Start with the six that exist: `needs_me()`, `elevate_home()`, IT My work, Governance Workspace, Public Information Department work, Core tasks. An item leaves only when the record behind it changes; there is no checkbox. | Not started |
| 5a | Ask anything | Owner, 2026-12-11: the superintendent "should be able to ASK any question of the chat and no answer should be locked from him." The chat box answers from what the asker may read, through server functions, so for the superintendent that is every record. An answer that draws on a protected record shows the task 3b notice first. For everyone else the chat answers only from what their role reads, and says so when it holds something back. | Not started |
| 6 | The shell | After sign-in: My job and My employee info side by side. My job has two tabs, To-dos (red count) and Dashboard. AI chat box at the bottom. Headers near 20 percent of the screen. | Not started |
| 7 | Employee view for everyone | `my_day()` for every person with a staff record, not only Employee Stack roles | Not started |
| 8 | Customizable KPIs | Global `kpi_catalog` (each KPI tagged with the capability it needs) and per-person `my_kpi_layout` behind the wall. Every number clicks through to its records. | Not started |
| 9 | The demo's front door | "Sign in as" a person and land on their home; the stack launcher stays as "All stacks" | Not started |
| 10 | Small defects | Duplicate favorite subs on My day; Communications demo roles on the hosted demo; the website mirrors the new home | Not started |

## Decisions taken in task 1, for the owner to confirm or change
- **The staff directory stays open to employees** (`people`: name, title, work email). Every screen uses it to show who did what. The employee ID is hidden from it (0208, owner 2026-12-11).
- **The superintendent reads every stack's records** (confirmed by the owner, 2026-12-11: "the superintendent can have access to everything").
- **The System Architect and chiefs read structure** (role assignments, authority rules, access grants, sync and legal configuration), not operational records. The Architect read none before and reads none now.
- **Places, account codes and catalog items stay open to every employee**; a request form anywhere picks from them. Vendors and contracts are for department staff, bank accounts for Business and Finance, devices for Technology.
- **A person reads what names them**: their own work orders, tech ticket, requisition, booking request, role assignment and access grants.

## Done means
Every SQL test, `npm run test:js`, `npm run test:kb` and the smoke test pass. For task 1, each demo person's reads were
counted before and after against a database built from the migrations and the demo seed; the losses are listed in the
pull request.

## What changes on screen after task 1
- **IT Automations** counted every purchasing event in the district. It now counts the events Technology staff may read: its own, and those that name its requisitions and purchase orders. In the demo those counts drop to zero.
- **A campus requester in Business and Finance** (a maintenance clerk) reads their department's requisitions and purchase orders, vendors, account codes and items. Budget status, contract terms, vendor profiles, invoices and cash by bank account come back empty.
- **Five existing tests** read a table as a person who no longer may (to check an outcome). Those reads moved to the test's own role; nothing else in them changed.
