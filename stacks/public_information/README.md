# Public Information

The Public Information Stack (`public_information`, module `public_information`, department Public Information
Office). Work order `docs/work-orders/2026-12-06-public-information.md`; design `docs/design/public-information.md`;
decisions `docs/decisions/0007-public-information.md`. Phase 2 (0174) is the request record and its workflow.

## Rules
- **The original is never changed.** A request's words, when it was received, how it arrived and its fingerprint
  (SHA-256) are fixed when it is saved. A trigger refuses any change, whoever asks. Staff keep a working summary and
  category beside it. A file of the original (the letter, the email, the counter form) is attached once and not replaced.
- **The history only grows.** Every action on a request writes one entry to `pir_events`. No entry is edited or removed.
- **Nobody is asked why.** There is no field for the purpose of a request, and the intake form says not to ask.
  A name and contact details are optional.
- **No statutory date is counted yet.** Phase 2 holds no rule from Government Code chapter 552. The screens count
  calendar days since a request was received, as a fact, and say "Pause and confirm" for every date. Deadlines arrive in
  phase 3 as effective-dated rules with their source, not as code.
- **A status is bookkeeping.** Received, In progress, Awaiting requestor, Closed and Withdrawn start and stop no clock.
- **A legal hold is placed with the request** by Core's existing rule for public information tasks (0070; Local
  Government Code §202.002(b)). Closing a request does not release the hold; a person does.
- **Each action has its role.** Intake is a Clerk's action, working details a
  Specialist's, closing and reopening a Manager's. Each is checked on the server and a refusal is logged.
- **Sample data says so.** A request loaded for the demo carries `sample`, and every screen that shows it says "Sample data".
- No model is used in this phase. The browser reads server functions, never a request table.

## Data (0174)
`pir_requests` (the request, its sealed original, the optional requestor, the working file, status, coordinator and
task), `pir_events` (the append-only history), `pir_counters` (the next tracking number for each year).

Tracking numbers are `PREFIX-YEAR-0001`, with the year in district time.

## Functions
Clerk and above: `pir_intake`, `pir_attach_original`, `pir_note`. Specialist and above: `pir_update`,
`pir_set_status` (In progress, Awaiting requestor). Manager and above: `pir_set_status` (Closed, Withdrawn, reopen).
Reads, for the office and level 4 and above: `pir_overview`, `pir_request_list`, `pir_request`.

## Events
| Event | When |
|---|---|
| `public_information.request.received` | A request is saved. Carries the tracking number, never the requestor or the words |
| `public_information.request.closed` | A request is closed or withdrawn, with the outcome |

## Settings
| Key | What it sets |
|---|---|
| `pir_tracking_prefix` | The letters at the front of each tracking number |

## Tests
`stacks/public_information/tests/requests.test.sql` (38): intake and the tracking number, the sealed original, the
append-only history, the task and the hold, each role's limits and logged refusals, status moves, the reads and their
gate, and the wall between districts. The screens are checked in `app/tests/smoke.mjs`.
