# 10. AI records governance

Version 1.0.0 · Last verified 2026-11-29

No Texas statute or TSLAC series read for this knowledge base mentions artificial intelligence by name. The rules below **apply existing law** to AI. Where that application is our reading rather than settled guidance, it is marked REQUIRES REVIEW.

## Starting points (VERIFIED)
- A record is any recorded information, in any medium, created or received in the transaction of public business (LGC §201.003).
- Public information includes information created or maintained by an employee in an official capacity, and any electronic communication on any device about official business (Gov't Code §552.002(a), (a-1), (a-2)).
- Retention follows content and function, not format (Schedule SD introduction).

## How the rules apply to AI
| Item | Our reading | Status |
|---|---|---|
| **Prompts** typed by staff in the course of district business | Can be records. Retained by content; routine prompts likely fall under transitory information (GR1000-50, AV) or routine correspondence (GR1000-26c, AV). | REQUIRES REVIEW |
| **AI outputs** used in district business | A draft that is adopted becomes part of the record it was used in (a letter, report, minutes). An abandoned draft is likely transitory. | REQUIRES REVIEW |
| **AI-generated reports** | Retained under the series for the report's content (for example GR1000-41a non-fiscal reports; GR1025-07 financial reports). | REQUIRES REVIEW |
| **AI meeting summaries** of board meetings | Not a substitute for minutes. Written minutes are PERMANENT (GR1000-03a); notes used to prepare minutes are kept 90 days after approval (GR1000-03b). A summary used to prepare minutes is likely in GR1000-03b. | REQUIRES REVIEW |
| **AI meeting summaries** of staff meetings | Likely GR1000-32 (staff minutes, AV). | REQUIRES REVIEW |
| **AI-assisted decisions** (eligibility, discipline, personnel, purchasing) | The decision record must show what the AI suggested, what the person decided, who decided and why. Keep the AI suggestion with the decision record for that record's period. | REQUIRES REVIEW (recommended practice) |
| **Third-party AI platforms** | Content on a vendor platform used for official business is public information if the district owns it, has a right of access to it or paid for it (§552.002(a)(2)). Staff using personal AI accounts for district business fall under §552.004(b). | REQUIRES REVIEW (application) |
| **Student data in AI tools** | Student data stays subject to FERPA and Texas student privacy law regardless of the tool. | UNVERIFIED — LEGAL REVIEW REQUIRED (federal and state privacy law not read for this knowledge base) |

## AI retention classification
AI may **suggest** a series number for a record. The suggestion is stored as a suggestion with the model, date and confidence. A custodian confirms it. Unconfirmed suggestions never drive destruction.

## AI data preservation
- AI interactions within K12 Stack run on the server (docs/security.md) and are logged. Logs that document official actions follow the audit trail and system security series (GR5800-01; GR5825-01a/b). VERIFIED (series); application REQUIRES REVIEW.
- Holds apply to AI logs, prompts and outputs in scope like any other records ([05](05-legal-holds.md)).

## Human approval requirements (K12 Stack policy, binding on this codebase)
1. AI drafts; people decide (docs/security.md).
2. AI may list records that **appear** eligible for destruction. It must never approve or execute destruction, place or release a hold, release records under the PIA, or apply a redaction without a person's approval.
3. Every AI suggestion that a person acts on is logged with the person's decision.
4. AI must cite the series and source behind any retention guidance it gives, and say when a series is not VERIFIED.
5. AI must not invent retention periods, series numbers, statutes or citations. When it cannot find a source it says so.
