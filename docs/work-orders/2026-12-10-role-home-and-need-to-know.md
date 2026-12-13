# Work order: need-to-know reads (access for the role-based home screen)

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
| 1 | Close the open tables | 0217: 81 of the 90 tables read by the owning stack's staff, the departments and people named on the record, and the chief over them. Nine stay open to every employee, each with its reason in the migration. Eight helper functions: `app_staff`, `dept_staff`, `module_staff`, `office_staff`, `dept_head`, `core_admin`, `legal_staff`, `sis_reader`. | Applied (0217) |
| 2 | A per-role read test | `core/tests/need_to_know_demo.test.sql`: fails if any table is opened to "any staff" again, and signs in as fifteen demo people to check what each can and cannot read. | Built |
| 2a | Hide the employee ID | 0218 (owner, 2026-12-11): `people.employee_id` leaves the staff directory. Human Resources, Payroll, the superintendent and the person themself read it through `employee_id_of()` and `employee_ids()`; the seven Human Resource views ask the function. | Built (0218) |
| 2b | Close what the guard missed | 0223 (owner, 2026-12-12: "Limit until award"): sixteen finance and purchasing tables wrote their rule as `coalesce(current_level(), 0)`, which task 2's guard did not recognise. The guard now knows every spelling. Bid responses and scores are read by Purchasing and a new evaluation committee (`solicitation_evaluators`) until award, then by the requesting department and Business and Finance; before award each evaluator reads only their own scores. The other thirteen tables follow the 0217 pattern. `org_sign_in` joins the open list (the sign-in screen reads it). Pause and confirm: counsel on the confidentiality citation. | Applied (0223) |
| 3 | Menu rules for the eight unfiltered stacks | Work Order, Facility Rental, Project Management, Energy Management, Business and Finance, Board and Governance, Public Information and Communications show each role only the screens it uses. The superintendent has access to everything but "shouldn't be overwhelmed with menu options" (owner, 2026-12-11): a short menu by default, with every other screen one step away under "All screens". These stacks define no capabilities yet, so this needs a Core function that names the part a person plays in a stack (as `elevate_roles()` does) before the manifest can filter on it. | Built (0224), not applied. `stack_parts(stack)` names the parts (staff, manager, head, chief, cabinet, counsel, `work:<department>`, and `reader` for the superintendent). The rules are in `app/menu-rules.js` and the logic in `app/menu.js` (`app/tests/menu.test.mjs`); both load when a stack is opened, so the first page is no heavier. Until 0224 is applied the app cannot ask, and no part hides a screen. |

| 3a | The superintendent reads everything | Owner, 2026-12-11. 0217 already lets the superintendent read the 81 tables it touched. This task sweeps every other read rule and server function (payroll, personnel files, student records, appraisal) so none refuses the superintendent, and puts the protected-record notice (task 3b) in front of the ones that need it. | Built (0224), not applied. The wider reach is for reading only: it exists where the database refuses a write (a read-only transaction, which the API opens for table reads and for functions declared stable), so no approval, payment, grade or setting opens with it. `core/tests/superintendent_reads_demo.test.sql` signs in as the new demo superintendent in every stack. Left as it was, for counsel: closed-session records. Left out on purpose: each person's own inbox, drafts and live location. |
| 3b | A notice before protected records | Owner, 2026-12-11: "Anything like HIPAA and FERPA need to carry that warning prior to access." Before a person opens a student education record or a health record, the screen names what kind of record it is and the law the district has attached to that class, the person acknowledges it, and the acknowledgement is logged. It builds on what Student Records already has (`sis_fields` classes, reveal with a logged reason). Which statute covers which class is the district's setting, confirmed by counsel; where none is set the notice says "Pause and confirm". | Built (0224), not applied. Two classes, `student` and `health`; the law for each is the district's setting and ships blank (UNVERIFIED — LEGAL REVIEW REQUIRED: K12 Stack names no statute). The acknowledgement is logged (`record_notice_acks` and the audit log) and asked again after `record_notice_hours`. The database holds the superintendent's wider reach to it; for other staff the Student Records and classroom screens show it (`notice` in `app/menu-rules.js`). No table holds a health record yet: the nurse's screen registers its tables with `_record_notice_on` when it is built. Pause and confirm: counsel on which special-program records also need the health notice. |

## Part B: the home screen is the App work order

The home screen itself is being built under `docs/work-orders/2026-12-10-app.md` (pull requests #195 to #198, drafts on
2026-12-11): `my_work()` for to-dos, the shell at `/me` with the My role / My employee file switch, and the Dashboard
tab with `my_measures()`. This work order does not build it twice. What the audit and the owner's decisions of
2026-12-11 add to that work order:

| # | For the App work order | State |
|---|---|---|
| 4 | **Sign-in lands on the App.** The demo still opens on the stack launcher; "Sign in as" a person should land on `/me`, with the launcher kept as "All stacks". | Built (no migration). Arriving signed in opens the App; the wordmark and "All stacks" open the launcher. Not seen in a browser from the build environment |
| 5 | **Ask anything.** Owner, 2026-12-11: the superintendent "should be able to ASK any question of the chat and no answer should be locked from him." The assistant bar answers from what the asker may read, through server functions, so for the superintendent that is every record. An answer that draws on a protected record shows the task 3b notice first. For everyone else it answers only from what their role reads, and says so when it holds something back. | Not started. The bar today walks through three requests and answers "how many" from a person's published measures; it reads no record to answer a free question. This needs a design the owner approves first: which server functions the bar may answer from, and how the task 3b notice sits in a spoken answer |
| 6 | **More to-do providers.** Business and Finance `needs_me()`, `elevate_home()`, IT My work, Governance Workspace and Public Information Department work are not providers yet. | Built (0225), not applied. Four providers: `finance.needs_me`, `technology.tickets`, `elevate.appraisal`, `governance.owned`. Public Information needs none: each department assignment already opens a Core task, which `my_work()` lists, so a provider would show it twice. Notes below |
| 7 | **The employee file for everyone.** `my_day()` for every person with a staff record, not only Employee Stack roles. | Already so, now tested: `my_day()` answers for every staff level (0063), and the Employee demo test proves it for a director with no campus role. In the demo 49 of 76 staff have no employee record, so their file opens with empty sections; filling that in is demo data, in `docs/backlog.md` |
| 8 | **Small defects.** Duplicate favorite subs on My day; Communications demo roles on the hosted demo. | Built (0225 and two seeds), not applied. Favorite subs: duplicates removed and a substitute can be a person's or a campus's favorite once. Communications: the two demo logins were added only on the first demo load and cleared by every later one; the seed now adds them each time. The hosted demo gets them back when "Load demo district" next runs |

## Task 6 notes (0225)
- **Business and Finance** lists what `needs_me()` (0124) already answers: requisitions, invoices, payment runs, budget
  changes, journal entries and vendor changes waiting on the person. `needs_me()` asks `check_authority`, which reads
  and writes nothing, so the list leaves no audit row (the Finance demo test counts the audit log before and after).
  The authority model is unchanged and decision D7 of the App work order is not needed for these.
- **Technology** lists the tickets assigned to the person that are not resolved or closed, the same rule as My work
  in the stack.
- **Elevate** lists a person's own open appraisal steps and a summative waiting for their acknowledgement, and for an
  appraiser the steps due soon or overdue, drafts to finish or share, and conferences in the next 14 days: the
  `elevate_home()` queue, row for row. Answering shared feedback is not listed; it is a reply, not a deadline.
- **Board and Governance** lists open directives a person is responsible for and active priorities they own.
- Each row is a link to its stack's screen. No check card (`review` provider) was added for these four; that is in
  `docs/backlog.md`.
- The Elevate source runs the stack's deadline rules once for each appraisal the person appraises. Its speed on the
  hosted database has not been measured.

## Decisions taken in task 1, for the owner to confirm or change
- **The staff directory stays open to employees** (`people`: name, title, work email). Every screen uses it to show who did what. The employee ID is hidden from it (0218, owner 2026-12-11).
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
