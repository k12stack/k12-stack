# Public Information

The Public Information Stack (`public_information`, module `public_information`, department Public Information
Office). Work order `docs/work-orders/2026-12-06-public-information.md`; design `docs/design/public-information.md`;
decisions `docs/decisions/0007-public-information.md`. Phase 2 (0174) is the request record and its workflow.
Phase 3 (0175) is the Texas rules, the business-day calendar and the dates counted from them.
Phase 4 (0177) is what the office asks of each department and what each department certifies it searched.

## Rules
- **The original is never changed.** A request's words, when it was received, how it arrived and its fingerprint
  (SHA-256) are fixed when it is saved. A trigger refuses any change, whoever asks. Staff keep a working summary and
  category beside it. A file of the original (the letter, the email, the counter form) is attached once and not replaced.
- **The history only grows.** Every action on a request writes one entry to `pir_events`. No entry is edited or removed.
- **Nobody is asked why.** There is no field for the purpose of a request, and the intake form says not to ask.
  A name and contact details are optional.
- **Verified or not counted.** A date is counted only from a baseline rule that was read from the statute, with its
  subsection, the day it was read and the day its section last changed. A rule that was not read, a rule the district's
  counsel has paused, and a request older than the section's last amendment all show "Pause and confirm" and no date.
- **Code holds no day count.** Every count and unit is in the baseline rule's `procedure`. A test fails if a counting function
  contains one.
- **A business day is what §552.0031 says:** not a weekend, not a holiday in §662.003(a) or (b), and not a day the
  district has entered: a day the board designated (not more than the register's cap in a calendar year, with the board
  action), an optional holiday the officer observes, or a weekend holiday observed on the Friday or Monday.
- **A person records each step.** Asking for a decision, a clarification, a cost estimate, a deposit and the rest are
  entries in the history with the day they happened. Dates are counted from those entries. A mistaken entry is corrected
  by a second entry; it is never removed.
- **Nothing withdraws a request on its own.** When a requestor's period has passed, a Manager may record the request as
  withdrawn under that rule. The server checks the date and every condition the rule sets (for a clarification: that
  the consequences were stated and how it was sent, §552.222(e)–(g)) and refuses otherwise.
- **Only the district's legal counsel confirms or pauses a reading** (the `legal_counsel` role in Core). Neither changes
  what a rule says or its numbers; those change only by a new baseline version after the statute is read again. Counsel reads the
  stack's screens without a role in the office.
- **It is not legal advice**, and every screen that shows a date says so. No attorney has reviewed the readings.
- **A status is bookkeeping.** Received, In progress, Awaiting requestor, Closed and Withdrawn start and stop no clock.
- **An incomplete search is never shown as complete.** The office asks a department or campus to search: what is asked,
  where to look, an internal due date. The department certifies where it searched, how, what it found, and anything it
  did not search and why, under a sentence it agrees to. A request shows the search as not complete while any
  department has still to certify, and cannot be closed as released or as "no responsive information" until each has,
  or its assignment is cancelled with a reason. A complete search is each department's own account, not a finding that
  nothing else exists, and the screen says so.
- **A certification is kept as written.** It is never edited. The office can send it back; the next one is a new row
  and both stay.
- **A department sees what was written for it.** What is asked, where to look, the dates, the tracking number. Not who
  asked and not the request as it arrived (§552.223: requests are treated alike). Any staff member can open Department
  work; it lists what is asked of them, of a unit they head, or what was handed to them in the task engine.
- **Internal due dates, reminders and escalation are the district's practice, not law.** Their numbers are settings.
  A notice carries a tracking number and a date, never what was asked.
- **A legal hold is placed with the request** by Core's existing rule for public information tasks (0070; Local
  Government Code §202.002(b)). Closing a request does not release the hold; a person does.
- **Each action has its role.** Intake is a Clerk's action, working details a
  Specialist's, closing and reopening a Manager's. Each is checked on the server and a refusal is logged.
- **Sample data says so.** A request loaded for the demo carries `sample`, and every screen that shows it says "Sample data".
- **Nothing goes out that one person decided.** Someone prepares a set of files and marks what to take out; a second person opens every file as it will
  go out and approves it. What was approved is sealed and never changed. A mistake is answered by pulling the set back, which stops every link.
- **A redacted copy is a new file.** It holds pictures of the pages with the marks painted into them, and nothing of the original. The copy is checked when it is made and
  on the server before each download.
- **A reason is the baseline's or counsel's.** The software offers education records (§552.026, §552.114) and what the district's counsel entered with
  its law. It never makes one up.
- **A visitor sees one request.** The public page shows where a request stands only to whoever holds its number and its follow code. A link to records opens only
  with a code sent to the requestor's email.
- **The iPhone app** has the request page too (District pages, Public information requests, 0787): file a request, keep its number and follow code, and look up where it
  stands. The records themselves open on the website, from the emailed link.
- No model is used in this phase. The browser reads server functions, never a request table.

## Data (0174)
`pir_requests` (the request, its sealed original, the optional requestor, the working file, status, coordinator and
task), `pir_events` (the append-only history), `pir_counters` (the next tracking number for each year).

Tracking numbers are `PREFIX-YEAR-0001`, with the year in district time.

## Data (0179)
Global, written only by migrations: `pir_review_categories` (four flags: student, personnel, legal, security) and
`pir_review_cues` (the starter words that raise each). Behind the wall: `pir_suggestions` (a reading of a request, or a
first look at a found item; made by `rules` or `model`, with reason, confidence and what a person must decide) and
`pir_reviews` (a person's decision on a found item; append-only, the newest stands). Setting `pir_ai_flagged_items`
(`never` by default). The drafting service is `supabase/functions/pir-assist` (`providers.js` is the one interface to a
model; `prompts.js`; `assist.js`; `assist.test.mjs`).

Specialist and above: `pir_suggest` (keyword rules), `pir_assist_input` and `pir_save_suggestions` (for the service, as
the person), `pir_decide_suggestion`, `pir_review_items`. Reads: `pir_reading`, `pir_review`, `pir_review_overview`.
Closing as released or as "no responsive information" is refused while a found item is undecided or "not yet sure".

Not built: similar past requests, a district's own flag words, and any run against a real model.

## Data (0371, 0372)
Behind the wall: `pir_sets` (one open at a time for a request; Draft, Waiting for approval, Approved, Pulled back; what was approved is `sealed` with its fingerprint),
`pir_set_files` (the original's fingerprint, how it goes out, the released copy's fingerprint), `pir_marks` (a box on a page and its reason; never the words under it),
`pir_withhold_reasons` (counsel's own), `pir_deliveries` (a link and its code, as hashes), `pir_release_log` (append-only: every opening, sending and download),
`pir_online` (the follow code of a request filed online, as a hash), `pir_public_hits` (counting only, one day). Files are in the private bucket `public-records`, at
`<district>/<request>/<sha256>.pdf`. The service is `supabase/functions/pir-release`; the browser's parts are `app/pir-kit.js`, `app/picture-pdf.js` and `app/pii-find.js`; the phone's
are `PicturePdf`, `PersonalDetails` and `ReleaseMarking` in K12StackCore.

Specialist and above: `pir_file_path`, `pir_file_add`, `pir_file_treat`, `pir_file_remove`, `pir_mark_add`, `pir_mark_change`, `pir_released_copy`, `pir_set_submit`, `pir_set_take_back`,
`pir_deliver`, `pir_delivery_end`. Manager and above `pir_set_decide` (counsel too) and `pir_set_pull_back`. Counsel only: `pir_save_withhold_reason`, `pir_retire_withhold_reason`.
Reads: `pir_release`, `pir_release_overview`, `pir_ledger`, `pir_file_open` (logs the opening). For the public, with no sign-in: `public_request_page`, `public_request_submit`, `public_request_status`,
`public_records_open`, `public_records_send_code`, `public_records_prove`, `public_records_file`.

Not built: a letter to the requestor, paper copies, payment, a public library, files that are not PDFs. Work order `docs/work-orders/2026-12-23-redact-and-deliver.md`.

## Data (0178)
Global, written only by migrations: `pir_connector_kinds` (the connectors the software knows). Behind the wall:
`pir_connectors` (one per kind: on or off, simulator or live, health, whether a person recorded it as proven),
`pir_connector_checks`, `pir_sources` (places a person searches; retired, never deleted), `pir_searches`, `pir_found`
(a pointer to each item a source returned: title, date, holder, address, a duplicate key) and `pir_coverage_notes`.
Found items, notes and checks are append-only. The core gains one provider kind, `records_search`, and one provider,
`core.documents`. The connector service is `supabase/functions/pir-discovery` (`graph.js` holds every request it can
send; `simulator.js` is the stand-in tenant; `graph.test.mjs` runs one against the other).

A source is open until it is searched (by the software), a person records that they searched it or why it was not
searched, or, for a department, it certifies. Closing as released or as "no responsive information" is refused while a
source other than a department is open (and, from phase 4, while a department has still to certify).

Not built: collecting a found item, searching inside a file, any other stack's records, Google Workspace, scheduled
health checks, and anything proven against a live Microsoft 365 tenant.

## Data (0177)
`pir_assignments` (one per department or campus on a request; also an assignment on the request's task in the core
engine) and `pir_certifications` (append-only). Closing or withdrawing a request ends what is still asked.
Notification topics: `public_information.asked`, `.reminder`, `.overdue`, `.escalated`, `.certified`, `.sent_back`.
`pir_sweep_all` runs each weekday morning: a reminder before the due date, a notice to the person and the unit's head
when it passes, then the request's coordinator and the office's Director.

## Data (0175)
The rules are rules of the legal baseline (`legal_rules`, baseline `TX-2026.12.0`, migration 0176; source
`docs/knowledge-base/legal-governance/data/pia_procedures.py`). `pir_rules` is a view of the ones that carry a
`procedure`, in the district's current baseline; nothing is copied. Global, written only by migrations: `pir_holidays`
(§662.003(a)–(b), each as the section names it), `pir_clock_kinds` (the steps a person can record and the rule each
belongs to). Behind the wall:
`pir_nonbusiness_days` (the district's own days; a removed day keeps its row) and `pir_readings` (counsel's readings,
append-only). `docs/knowledge-base/texas-records-management/07-public-information.md` is generated from the baseline.

What is counted: the 10th business day and the five ways to meet it (§552.221(d), (f), (g); §552.301(b)); telling the
requestor and the 15th-day submission and copy (§552.301(d), (e), (e-1)); a third party's notice (§552.305(d)); the
Attorney General's request for more and decision (§552.303(d), §552.306(a)); acting on a decision and the two suit dates
(§552.306(d), §552.324(b), §552.353(b)(3)); the programming statement and its answer (§552.231); and the requestor's
periods for a clarification, a cost estimate, a deposit and collection (§552.222(d), §552.2615(b), §552.263(f),
§552.221(e)). A required deposit resets the day of receipt (§552.263(e)).

What is not: what a clarification does to the district's own periods (not in the text read), the exceptions, charges,
contracting information held by a contractor (§552.371), a catastrophe suspension (§552.2325), personnel-time limits
(§552.275), and anything from case law.

## Functions
Clerk and above: `pir_intake`, `pir_attach_original`, `pir_note`. Specialist and above: `pir_update`,
`pir_set_status` (In progress, Awaiting requestor). Manager and above: `pir_set_status` (Closed, Withdrawn, reopen).
Reads, for the office, level 4 and above, and the district's counsel: `pir_overview`, `pir_request_list`, `pir_request`,
`pir_legal`. Phase 3: Clerk and above `pir_postmark_received` (§552.301(a-1)); Specialist and above `pir_record_event`;
Manager and above `pir_correct_event`, `pir_withdraw_by_rule`, `pir_save_nonbusiness_day`,
`pir_remove_nonbusiness_day`; legal counsel only `pir_set_reading`. Phase 4: Specialist and above `pir_assign`,
`pir_update_assignment`, `pir_cancel_assignment`, `pir_send_back`; the person asked, the head of the unit or someone it
was handed to `pir_certify`; any staff member `pir_department_work`, and `pir_assignment` for their own.
Phase 5: Specialist and above `pir_search_records`, `pir_queue_search`, `pir_search_claim` (for the connector service,
as the person), `pir_cancel_search`, `pir_explain_sources`; Manager and above `pir_save_source`, `pir_retire_source`;
the System Architect only `pir_save_connector`, `pir_verify_connector`; reads `pir_discovery_overview`,
`pir_discovery`, `pir_connectors_state` (the Architect too), `pir_connector_ask`. Service role only:
`pir_search_finish`, `pir_connector_checked`.

## Events
| Event | When |
|---|---|
| `public_information.request.received` | A request is saved. Carries the tracking number, never the requestor or the words |
| `public_information.request.closed` | A request is closed or withdrawn, with the outcome |
| `public_information.request.released` | An approved set is sent. Carries the tracking number, how many files, and whether anything was withheld |

## Notices (0812)
The person who asked, when the request has an email address, gets one short email when staff enter the request (its number; a
request filed online already gets its own), when a question or a cost estimate was sent, when records are ready, and when it closes
(the reason on file). It points to the district's own message and is not that message: the written notices chapter 552 asks for are
still the office's to send. A date is given only where the register counts one and the record shows the rule was met. Each is a line
in the request's history. The coordinator (or the head of the office) hears once of a date of the district's own that is within
`pir_due_soon_days`, and once if it then goes by (`_daily_public_information_notices`, called each weekday morning by the district
timer). Requests loaded from an old log and sample requests tell nobody. `pir_told` keeps what was said.

## Settings
| Key | What it sets |
|---|---|
| `pir_tracking_prefix` | The letters at the front of each tracking number |
| `pir_due_soon_days` | How many business days ahead a date is listed as coming up. No law sets it |
| `pir_internal_due_days` | Business days a department is given to search. A district practice |
| `pir_remind_days_before` | Business days before its due date that a department is reminded. A district practice |
| `pir_delivery_days` | Days a link to released records stays open |
| `pir_public_page` | Opens the public request page. Off until the district has approved that way of asking (§552.234) |
| `pir_public_ways` | The other ways to ask, shown on that page |
| `pir_public_daily_limit` | The most requests the page takes in a day |
| `pir_escalate_after_days` | Business days past due before the office is told. A district practice |
| `pir_notices_on` | Emails to the person who asked, and reminders of dates to the coordinator (0812). On to start |

## Tests
`stacks/public_information/tests/release.test.sql` (reasons, marks, the copy, a second person, the link and its code, the ledger, the public page), `core/tests/records_release_demo.test.sql`
(the demo and the phone), `app/tests/picture-pdf.test.mjs` (the file a redacted copy is, and what the server checks).
`stacks/public_information/tests/requests.test.sql` (38): intake and the tracking number, the sealed original, the
append-only history, the task and the hold, each role's limits and logged refusals, status moves, the reads and their
gate. `stacks/public_information/tests/deadlines.test.sql` (69): the register's own rules, the calendar at every edge the
section gives (each holiday class, a weekend holiday, the cap on designated days), each counted date against a date
worked out by hand, each step and its refusals, corrections, withdrawal by rule and its conditions, a request older
than a section, paused and confirmed readings, who may do what, and the wall between districts.
`stacks/public_information/tests/departments.test.sql` (36): asking, the default person and due date, what a department
can and cannot see, each field of a certification, handing down in the task engine, sending back, the guard on closing,
reminders and escalation each sent once, cancelling, and the wall. The screens are checked in `app/tests/smoke.mjs`.
