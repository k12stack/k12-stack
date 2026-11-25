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
stacks/      one folder per stack (see docs/stack-map.md)
supabase/    database migrations (Postgres with row-level security); writes go through server functions
app/         the web app (no build step): stack launcher, then app/pages/<stack>.js; app/tests/smoke.mjs drives it against app/tests/snapshot.json
             (when screens read new tables or columns, rebuild it with scripts/app-snapshot.sh against a local database built from the migrations and demo.sql)
templates/   bulk-import templates (CSV per kind + Excel workbook), generated from scripts/import_spec.py
supabase/seed/demo.sql   the demo district (synthetic; turns on demo logins; never run in a real district)
prototype/   the original single-file clickable demo (reference only; do not add features here)
docs/        stack-map.md, deploy.md, security.md
```
**Departments are not stacks.** A department is an org unit made up of people, roles and a reporting line, and it can move between chiefs. A stack is software, and it does not move. A chief's workspace is built from whatever departments report to them.

## Authority model (do not change without the owner's approval)
| Level | Who | Controls | Never |
|---|---|---|---|
| L6 System Architect | program owner | Structure, chiefs, role catalog, role assignments, integrations, security. Step-up sign-in; sessions time out after 20 minutes. | Approve anything, read records, or hold a department role |
| CFO (a chief) | finance | District policy and finance/legal settings: policy validation, purchasing threshold (by board action), approval limits, Social Security | Restructure the system |
| Chiefs | e.g. COO, CHRO, Chief of Staff | Their own departments: heads, staffing, limits within the board threshold, rules, delegation, access reviews | Move departments between chiefs |
| Dept roles | Clerk < Specialist < Manager < Assistant Director < Director | Clerk enters records. Specialist corrects anyone's entries. Manager+ approves within a limit. Director staffs the department. | Approve their own work |
| L5 Superintendent | need to know | Executive brief, approvals named in policy, change requests | Administer the system |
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
- Security rules are in docs/security.md: no keys in code (scripts/check-secrets.sh enforces it), every write is a server function, AI runs on the server and only drafts.

## Tests
Each stack has its own tests. Run only the touched stack's tests for small changes. Run all tests before a release.

## Build order
1. Brief and stack map (done)
2. Core: events, tasks, records, authority, audit chain (done: `0002_core_services.sql`, `core/client.js`, `core/tests/`)
3. Port the prototype modules into stacks (in progress: Procurement, Finance AP and Facilities in `0003`; Facilities operations from MWOS in `0004`; Facility Rentals from FacilityLink in `0006`; Capital Projects phase 1 in `0007`; see stacks/README.md)
4. Plumber-to-board chain: issuing a part → low stock → PO → contract at its limit → amendment → board → release
5. Chief workspace: dashboards, tasks, calendar, board prep
6. Fill the thin stacks: Transportation, Child Nutrition, Technology, Facilities, Capital Projects
