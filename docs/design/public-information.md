# Public Information Stack: assessment and design

2026-12-06. Phase 1 of the owner's "PIR Intelligence System" directive: what the platform already has, what the stack
adds, and how it is built. The work order is `docs/work-orders/2026-12-06-public-information.md`; the decisions the build
rests on are in `docs/decisions/0007-public-information.md`. Nothing here is built yet.

## What it is
One place where a district receives a public information request, works out what was asked and who holds it, collects
and reviews the records, and releases them, with the Texas Public Information Act (Gov't Code ch. 552) as rules the
system counts by and never interprets. The district keeps every legal decision. Software finds, sorts, counts days and
drafts; a person decides what is responsive, what is withheld, and what goes out.

## What the platform already has (reuse, do not rebuild)
| Need | Already there | Where |
|---|---|---|
| A request that is assigned to several people, delegated down the org chart, and closed with "records submitted" or "nothing responsive" | The task engine. `tasks.kind = 'public_information'` is its first kind | 0001, `create_task`, `delegate_task` |
| A hold on records the moment a request arrives | `_pia_auto_hold` places a legal hold when a public information task is created; `hold_pia_records` adds records to it; holds block deletion at the database | 0070 |
| Legal rules with a source, a status and an effective date | The legal baseline: `legal_rules` (citation, source, `VERIFIED` to `UNVERIFIED`, enforcement behaviour, versioned by baseline), loaded from the knowledge base | 0068, `docs/knowledge-base/` |
| What chapter 552 says | Section 07 of the records knowledge base: the definition of public information, the 10th-business-day request for a ruling, preservation, FERPA. Most of the rest is marked not yet read | `texas-records-management/07-public-information.md` |
| Retention of the request file | GR1000-34a and -34b are in the knowledge base as verified | same |
| Sign-in, roles, authority, audit | Google and Microsoft sign-in, the role ladder, `authorize()` on every write, the hash-chained audit log, the district wall | core |
| Notifications | Topics, templates, per-person preferences, an email outbox sent by a scheduled job, text messages | 0053, 0146 |
| Background work | `pg_cron` sweeps, one per stack | several |
| AI | Models run in an Edge Function as the signed-in person; output is a draft a person confirms; `ai_check` decides whether a vendor may see a category of data; a local model is the default on a district server | `docs/security.md`, 0072 |
| Connections to outside systems | Core › Connections: on only when the Architect turns it on and policy lists it; no secret in the database; OAuth tokens encrypted in the Edge Function. An on-site gateway pattern exists (Energy) | 0080, 0165 |
| Files | The document store (SHA-256 on every file) over Supabase Storage | 0001, 0125 |
| Public pages | Each district's portals at `#/d/<slug>`: careers, families, spending, bond, and (0171) the Board's agendas and minutes | `app/portal.js` |
| Records a district holds in K12 Stack | Every stack's records, classified to a retention series through `classify_record` | 0070 |

What does not exist: a request record richer than a task, the PIA calendar, cost estimates, a ruling file, connectors
that search mail and files, a review and redaction workspace, a document worker, a release library, and payments of
any kind.

## Where it sits
A new stack, `public_information`, with one department, the Public Information Office (Clerk to Director). The stack
map filed these requests under Governance; the directive asks for a first-class module, and a district may run the
office under communications, legal or the superintendent, so it is its own stack and the district places it
(decision P1). It relates to other stacks only through events and the core.

Ten screens, as the directive names them: Overview, Requests, Discovery, Department work, Document review, Legal,
Release library, Analytics, Connectors, Administration. The public side is one more portal: `#/d/<slug>/records`.

## How it is built
**The request.** `pir_requests` holds the original submission exactly as received (text and files, sealed with a
hash), how and when it arrived, the requestor as they gave themselves (a name is not required), and a tracking number.
Each request owns one task in the core engine, so assignment, delegation and the automatic hold work as they do today.
Every change is an entry in `pir_events`; nothing is edited in place.

**The rules.** Chapter 552 rules go into the legal baseline through the knowledge base, not into code: each with its
subsection, source, effective date, the date it was read, and a status. A deadline is a rule with numbers in it (how
many days, business or calendar, counted from what). The stack reads them through one function. A rule that has not
been read from the statute is shown as "Pause and confirm" and counts nothing. Only a person with the legal
administrator role changes a district's reading; no model can add or change a rule. The 2025 changes (HB 4214,
HB 4219, HB 4310) are entered the same way, each from its enrolled text.

*As built (0175, 0176).* The rules are in the legal baseline: the owner chose on 2026-12-07 to publish them as a new
version, `TX-2026.12.0`, which supersedes `TX-2026.11.0` and carries every earlier rule forward. A rule that states a
procedure carries a `procedure` object with its count and unit, and the stack reads those rules through a view,
`pir_rules`; nothing is copied. Each rule carries the effective date of its section's last amendment rather than an
effective date per subsection, and the 2025 acts are recorded from the codified sections' history lines; the bills'
enrolled text was not read. A request older than a section's last amendment gets no date. The legal administrator
confirms or pauses a reading and cannot change what a rule says.

**The calendar.** A PIA business day is its own thing: weekends, the holidays the Act names, and the days a district
designates, are not counted. The holidays are a global list; the district's days are the district's. Deadline tests
cover every edge the statute gives.

**Clock events.** Clarification, a cost estimate, a deposit, a request for a ruling and a withdrawal each move or stop
a clock only as a verified rule says. Each is a recorded event with the rule beside it.

**Departments.** The request's task carries one assignment per department with what is asked of it, where to look, an
internal due date ahead of the statutory one, and a certification the department signs: what was searched, how, and
what was found. Reminders and escalation go to the person, then the department head, then the PIO, each as a
notification topic a person can tune. The PIO sees everything; a department sees its own assignments.

**Discovery.** Two kinds of source. Records inside K12 Stack are found through the core's record registry, under the
searcher's own permissions. Outside systems are connectors: read-only, turned on by the Architect and listed in
policy, each with a health state. The first is Microsoft 365 (mail and files through Graph), then Google Workspace;
both are built against a simulator and stay labelled unverified until a district connects one. A search produces a
coverage report: every source that should have been searched, whether it was, and by whom. A request cannot be marked
fully searched while a source is unsearched and unexplained.

*As built (0178).* A search records where a record is (title, date, holder, address) and collects nothing; collection
comes with review. Inside K12 Stack the core asks every stack that registered a `records_search` provider (0144's
registry, one new kind); only the core's own is registered, the titles of filed documents, so every other stack's
records are still a department's to search. Microsoft 365 is one connector with two parts, mail (one named mailbox at a
time) and files. Its service is the Edge Function `pir-discovery`; it sends only reads, and the simulator stands where
Graph stands. A simulator runs on sample requests only. A live connector is "not proven" until the Architect records
how it was proven after a passing check; none has been. Dates are applied to what comes back, because Microsoft's page
gives no date range for a mail search. Duplicates are marked by the message id or a content hash and kept. A request
is not closed as released, or as having nothing responsive, while a source is neither searched nor explained.

**Review and redaction.** Originals are never changed: a collected file is sealed on arrival; work happens on a copy;
the released copy is a third file. Redaction is real removal: the page is rebuilt without the removed content, hidden
text, metadata, attachments and layers are stripped, and a check re-reads the exported file for anything that should
be gone. This needs a document worker (decision P5). Every redaction names the exception it rests on and the person
who approved it.

*As built (0371).* The document worker was not needed for a PDF: the browser (or the phone) draws each page as a picture, paints the marks into the
picture, and writes a new file of only those pictures, which a strict check rebuilds and compares byte for byte when it is made and on the server before
each download. Marks, a second person's approval, delivery by a private link with a code, and the ledger are built; so is the public request page (0372). The
library, payment and other kinds of file are not.

**AI.** Drafts only, behind `ai_check`, through a provider-neutral interface: reading a request into a search plan,
suggesting departments, flagging possible confidential content, suggesting redactions, finding similar past requests.
Every suggestion says why, how sure, and what a person must approve. With no provider connected every screen still
works: keyword rules stand in and say they are rules. Student, personnel, litigation and security material go to a
model only where district policy allows that category.

*As built (0179).* Two kinds of suggestion: a reading of the request (words to search, dates the request states,
departments it names, questions for the requestor) and a first look at each found item (likely responsive or not, and
flags for student, personnel, legal or security material). Each is stored with who made it, its reason, how sure, and
what a person must still decide. Keyword rules make them in the database with no service at all. The service
`pir-assist` reaches a model through one interface (a local model, Anthropic, or any chat-completions server) only
after `pir_assist_input` passes `ai_check`; it runs as the signed-in person and holds no service key. A model is sent
the request's words and an item's title, kind, sender and date, never who asked. An item that raises a flag is held
back unless the district sets `pir_ai_flagged_items` to let its AI policy decide. The database keeps only listed fields
and values from an answer; a model can add a flag and never remove one. A person's decision is a separate signed entry,
and a request is not closed as released or as having nothing responsive while a found item is undecided. Suggested
redactions arrive with the document worker, and similar past requests with memory.

**Release.** A person with authority releases. The release is a sealed packet: what went out, what was withheld and
under what, the redaction log, the letter. Delivery is a link that expires. Released records can be added to the
public release library by a person; the library is what the public searches before filing, and it never stops anyone
from filing.

**Memory and analytics.** A closed request keeps its search terms, sources, outcome and time spent. A similar new
request shows the old one beside it; nothing is reused without a person looking again. Every number on the dashboard
clicks through to the requests behind it.

## What is hard, said plainly
1. **Reading the law.** The Attorney General's site and the statute site do not serve text to a plain fetch from the
   build environment. Phase 3 reads chapter 552 and the 2026 handbook through a browser, section by section, and
   records the date. Until a section is read it stays "Pause and confirm".
2. **Redaction that cannot be undone** needs a worker that can rebuild a PDF. It does not exist on the platform.
3. **Searching mail and files** needs a district's tenant and an administrator's consent. It can be built and
   simulated, not proven, before a pilot.
4. **Video and audio redaction, PST files and OCR at volume** are named in the directive and are not in the first ten
   phases as working features: they are logged, routed to a person, and listed in the backlog.
5. **Payments.** The platform takes no money anywhere. Cost estimates and deposits are tracked; paying online is not
   built (decision P6).
6. **Design.** The directive asks for motion; the product has a no-animation rule outside three places. The stack
   follows the rule until the owner changes it (decision P7).

## Events
Publishes `public_information.request.received`, `public_information.request.assigned`, `public_information.request.released`,
`public_information.request.closed`, `public_information.library.published`. Listens for `core.task.completed`, and for what other stacks
publish that belongs in the library (`governance.agenda.published`, approved minutes, awarded contracts).
