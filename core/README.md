# Core
Shared by every stack: identity, authority, events, records, documents, tasks, calendar, assistant, audit.

Build step 2 put the server side of Core in `supabase/migrations/0002_core_services.sql` and a thin browser client in `core/client.js`. The server does every check. The client only calls it.

## What's here
| Part | Server functions | Rule it enforces |
|---|---|---|
| Authority | `authorize`, `delegate_authority`, `set_board_threshold`, `set_role_limit`, `assign_role`, `add_authority_rule` | One check for every official action. No one approves their own work. Whoever creates a vendor or employee record can't pay it. No limit exceeds the board threshold (CH(LOCAL)). Delegations always end. The System Architect changes structure and approves nothing. Every refusal is logged. |
| Events | `publish`, `ack_event`, `event_trace` | Names are `stack.thing.happened`. Each event fans out to subscribing stacks' inboxes (`subscriptions`, `event_inbox`) and to `pg_notify('k12_events')`. A subscription may name a handler that runs at once (added in `0003`); a failed handler marks the inbox row Failed and the event stands. `caused_by` keeps the trace. |
| Records | `save_record` | One copy of each vendor, item, contract, account code, asset and location. Clerks enter records and fix their own. Specialists and up correct anyone's. Every change carries the event that caused it. |
| Documents | `file_document` | Filed once by SHA-256. Filing the same file again reuses it, counts the reuse and merges its links. |
| Tasks | `create_task`, `delegate_task`, `complete_assignment` | One engine. Assign to several people, delegate only down the org chart, record who completed what, and close the task when everyone is done. |
| Signatures (`0204`, docs/design/signatures.md) | `signature_envelope_save`, `signature_recipients_save`, `signature_fields_save`, `signature_send`, `signature_void`; signers `public_signature_*` | A signature, not an approval: a person puts their name to a document. Signers need no account; each proves who they are as the sender chose (sign-in, emailed code, access code, the link) and agrees to sign electronically first (Tex. Bus. & Com. Code 322.005). Every step is in a per-envelope hash chain. The sealed copy with its certificate is filed once in `documents` and checkable by anyone on the Verify page. Templates with roles, one document to many people, and a signer put right after sending (`0843`): `signature_template_save`, `signature_from_template`, `signature_batch_start`, `signature_fix_recipient`. |
| Audit | `verify_audit_chain` | The log is append-only and hash-chained (time-zone safe). Verification finds the exact row that was altered. |

Settings come from validated policy: `settings.board_threshold` (default $50,000) is the district's own limit under CH(LOCAL), and changes only by the CFO with a board action reference. `settings.competitive_threshold` ($100,000 over 12 months) is the State's, Tex. Educ. Code § 44.031(a), and nobody in the district changes it (0085).

Tables have no insert or update policies. All writes go through the functions above, and signed-out visitors can't call them.

## Using it from a page
```js
import { createClient } from '@supabase/supabase-js';
import { core } from './core/client.js';
const k12 = core(createClient(SUPABASE_URL, SUPABASE_ANON_KEY));
const { allowed, reason } = await k12.authorize('procurement.po.approve', { department: 'maintenance', amount: 18250 });
```

## Provider registry (`0144`, decision 0003)
Core sometimes needs rows a stack owns. It never reads the stack's tables: it calls a function the stack registered in
`core_providers` (global, written only by migrations through `_register_provider`, which refuses the wrong shape).
`call_provider(kind, key, args)` runs a registered function and nothing else; the browser cannot call it.

| Kind | Signature | Used by |
|---|---|---|
| `report_feed` | `f(p_args jsonb) returns table (record_type text, record_key text, source_ref text, data jsonb)` | State reporting (SR-02) |
| `audience` | `f(p_args jsonb) returns table (person uuid, channel_hints jsonb)` | Communications (CM-02) |
| `sync_import` | `f(p_args jsonb) returns jsonb` | System-of-record sync (ID-05) |
| `process` | `f(p_args jsonb) returns jsonb` | The assistant's walk-throughs (`0211`, the App): `describe`, `choices`, `preview`, `submit` |
| `todo` | `f(p_args jsonb) returns table (key text, title text, detail text, due date, link text)` | My work (`0208`, the App) |
| `measure` | `f(p_args jsonb) returns table (key text, label text, value text, tone text, link text, starter boolean)` | My measures (`0209`, the App) |
| `review` | `f(p_args jsonb) returns jsonb` (`{facts, rec: {verdict, tone, summary, reasons: [{name, ok, text, fix}]}}`) | The card behind a to-do (`0210`, the App) |

A provider is SECURITY DEFINER, applies the organization wall and its stack's own rules itself, and its key starts with
its module (`people.staff`, `student.guardians`). Core's own: `core.staff` (staff: all, a department, a campus).

**My work (`0208`).** `my_work()` answers "what is waiting on me?" for the signed-in person: their open task
assignments, then the rows of every `todo` provider whose stack the district has turned on, with the count the App's
badge shows. A `todo` provider answers for the signed-in person only, applies its stack's own rule for who the ask
waits on, and never writes: listing an ask is not a decision. Nothing closes an ask from the list; a row leaves when
its stack stops returning it. Registered so far: `facilities.assign` (open work orders nobody has),
`people.absences` (leave requests waiting on a supervisor), and from `0225` `finance.needs_me` (the approvals
Business and Finance's `needs_me()` lists), `technology.tickets` (tickets assigned to me), `elevate.appraisal`
(appraisal steps waiting on me) and `governance.owned` (directives and priorities I own). Public Information
assignments arrive as Core tasks and need no provider. A provider that fails is named in `unavailable` and the
rest of the list still shows.

**Processes (`0211`).** `my_processes()` lists what the signed-in person can ask the assistant to start, from the
`process` providers of the stacks that are turned on. `process_step(key, op, args)` runs one step: `choices` and
`preview` read; `submit` runs the stack's own function, so its authority checks and audit lines are the stack's. A
process is added by registering a provider; the App and Core do not change.

**My measures (`0209`).** `my_measures()` returns every measure the signed-in person may see, from the `measure`
providers of the stacks that are turned on, each marked shown or not; `save_my_measures(ids)` keeps the person's own
choice (at most twelve, only measures they can see). Before a person chooses, the first `app_measures_start` suggested
measures show. A provider formats its own value, gives its own tone and links to the records behind the number; Core
and the App compute nothing. Registered so far: `facilities.work` and `people.hr`.

## Tests
`npm test` runs everything. `bash core/tests/run.sh <file>` runs one SQL test file, e.g. only the stack you touched.
Each SQL test file gets its own throwaway Postgres database, a copy of one built once per run; several run at a time (`core/tests/run.mjs`). It holds a small stand-in for Supabase's `auth` schema (`core/tests/supabase_stub.sql`), every migration, a synthetic org (`core/tests/seed.sql`), and for stack tests the shared fixture (`stacks/tests/fixture.sql`). Tests on the demo district (`*demo.test.sql`) name the seed files they load at the top instead. Running them needs Node, and `psql`, `createdb` and `dropdb` pointed at a Postgres 16 server you can create databases on.

## Administration (`0008_core_admin.sql`)
The framework a district configures. Every screen in Core › Admin calls one of these, and so does bulk import.

| Part | Functions | Who |
|---|---|---|
| Accounts | `save_person` (by email; a first sign-in with that email links automatically) | System Architect |
| Org chart | `save_org_unit`, `assign_department_to_chief` (the only way a department changes chiefs) | System Architect |
| Job titles | `save_role` (each title works at one of the five base roles) | System Architect |
| Staffing | `staff_department` (never yourself; only roles below your own unless Architect or chief) | Architect, the chief over the department, its Director |
| Approval paths | `save_approval_rule`, `remove_approval_rule` (a person, a minimum role or a minimum level, optionally one department) | System Architect |
| Settings | `set_setting` with a registry: category, label, type, limits, allowed values and an owner (Architect, CFO, a department's Director or chief, or the board) | The setting's owner |
| Stacks | `set_stack_enabled` | System Architect |
| Bulk import | `import_rows(kind, rows, commit)` for 17 kinds; a check run saves nothing; a load is all-or-nothing; history in `import_batches` | Anyone, with their own authority |
| Demo logins | `start_demo`, `end_demo`, `whoami`; only with `settings.demo_mode` on, only for anonymous sessions, only onto people marked demo | Demo visitors |

### Taking data out (`0368_downloads_and_copies.sql`)
| Part | Functions | Who |
|---|---|---|
| Download a list | `log_list_download` answers yes or no and writes the audit line; the file is made on the screen or the phone. Only screens in `_list_download_offered` | Staff who may open that screen |
| A full copy | `request_district_copy`, `decide_district_copy`, `district_copy_download`; sealed by `district-backup` | The System Architect asks, a second person approves, a third receives |
| The reporting copy | Ten views in the `reporting` schema, off until turned on (`docs/reporting-copy.md`) | The System Architect turns it on; the Superintendent, the CTO and the Director of IT see it |

Templates for every import kind: `templates/` (CSV per kind and one Excel workbook).

## Not in this step
Calendar and the assistant come with the chief workspace (step 5). Students are added by the Student stack. Department heads assigning their own staff (today only the System Architect assigns roles) comes with the chief workspace.
