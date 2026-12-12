# Work order: the Public Information Stack

Opened 2026-12-06 from the owner's "PIR Intelligence System" directive. The design that binds the code is
`docs/design/public-information.md`; decisions are in `docs/decisions/0007-public-information.md`.

**Opening this pauses the Governance work order after its phase 5** (one work order at a time). That is the owner's
call (decision P0); until the owner says so, only phase 1 below is done.

One pull request per phase, stacked. Nothing merges or reaches a database without the owner's word. Each phase ships
its tests, its demo data (labelled sample) and a list of what is not built.

| # | Phase | What ships | State |
|---|---|---|---|
| 1 | Assessment and design | What the platform already has, the design, the decisions, this plan | Done |
| 2 | Requests and workflow | The stack and its department; the request record with the original sealed; intake by staff for mail, email and in person; tracking numbers; the event history; the request's task and hold; status; the Requests and Overview screens | Built (0174). The stack is live from this phase, as Governance was from its first |
| 3 | Texas rules and deadlines | Chapter 552 read section by section into the legal baseline, with the 2025 changes; the PIA business-day calendar; deadlines as rules; clarification, cost estimate, ruling, withdrawal and section 552.231 events; the Legal screen and the legal administrator's workspace; deadline tests | Built (0175, 0176). Subchapters D to K, §552.0031 and §662.003 were read on 2026-12-07; subchapters B and C, the cost rules and case law were not. The rules are in the legal baseline, published as `TX-2026.12.0`. The 2026 handbook was not read |
| 4 | Departments | Assignments with what is asked and where to look; internal due dates; search certification; reminders, escalation and overdue alerts as notification topics; the Department work screen | Built (0177). A department is shown what the office wrote for it, not the request or who asked |
| 5 | Discovery and connectors | Search of records inside K12 Stack; the connector framework with health; Microsoft 365 against a simulator; the coverage report; duplicates; the Discovery and Connectors screens | Built (0178). A search finds where records are and collects nothing. Inside K12 Stack only the titles of filed documents are searched: no other stack has registered a search yet. Microsoft 365 runs against a simulator, on sample requests only, and has not been run against a live tenant. The connector service (`pir-discovery`) is not deployed |
| 6 | AI drafting and review | The provider-neutral interface; request reading and search plans; responsiveness and sensitivity suggestions with reasons; the review queue; works with no provider | Built (0179). Suggestions are drafts from keyword rules or from a model the district has approved; a person decides each found item. A model sees only titles, kinds, senders and dates, never an item that raises a flag unless the district says its AI policy decides. No model has been run against it: the service (`pir-assist`) is tested with pretend models and is not deployed. Suggested redactions and similar past requests come with phases 7 and 9 |
| 7 | Redaction and legal approval | The document worker; side-by-side review; redaction with the exception named; the export check; the ruling file; approvals for student, personnel, litigation and security records | Not started |
| 8 | Public portal and library | Filing online with a tracking number; status and messages; expiring delivery links; the release library with search before filing; a trustee's special right of access as its own path | Not started |
| 9 | Memory and analytics | Similar past requests; the dashboard with every number clicking through; workload and deadline risk from the district's own history | Not started |
| 10 | Security review and release | Isolation, access and original-never-changed tests across the stack; retention classes | Not started |

Not in these ten phases: video and audio redaction, PST extraction, OCR at volume, online payment, and any connector
proven against a live tenant. Each is a line in `docs/backlog.md` when its phase is reached.
