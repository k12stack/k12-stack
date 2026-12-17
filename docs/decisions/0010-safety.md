# Decision 0010: the Safety and Security Stack

2026-12-17. The owner asked for the build at the design's defaults ("default for my decisions") and the design's
recommendations for the counsel questions. These are the defaults as built. Each is the owner's to change; the counsel
items stay open until counsel answers.

## The owner's decisions, at the design's defaults
- **S1. Office.** The catalog suggests the COO (`defaultChief` coo). Each district chooses its own office.
- **S2. Threat assessment.** The process only, from phase 7. No student link and no case content: the case stays in
  the State's Sentinel system.
- **S3. Visitor management.** Not in version 1.
- **S4. Panic alerts.** A register and a test log only. No alert is sent by the stack.
- **S5. Reunification roster.** Built in phase 8. The offline copy is off.
- **S6. Tip line.** Not in version 1.
- **S7. Name.** Safety and Security.
- **S8. Order.** Built before Child Nutrition.
- **S9. Merges.** Four merges for nine phases: 1 to 3, 4 to 6, 7 to 8, and 9.
- **S10. Charter schools.** School districts first.

## Counsel questions, built as settings with the recommended default
Each is a setting in the category "Safety and Security". A screen that rests on one says counsel has not confirmed it
until `safety_counsel_confirmed` records the day counsel answered.
- **C1.** The threat process log is treated as an education record and opens to the campus team only
  (`safety_threat_log_record_class`, `safety_threat_log_access`).
- **C2.** Nothing is deleted where the State's schedule names no series (`safety_retention_action`). Those records
  read UNVERIFIED — LEGAL REVIEW REQUIRED.
- **C3.** Audits, plans, site plans, door registers and findings are stamped security confidential, and every public
  request goes to the records officer (`safety_confidential_kinds`, `safety_public_request_route`).
- **C4.** Committee notice is posted as the board's is, each item marked open or closed (`safety_committee_notice`).
- **C5.** Police and school resource officer records stay out of the stack (`safety_police_records`).
- **C6.** Site plan storage can be turned off per district (`safety_site_plan_storage`).
- **C7.** A drill accommodation is a count, never a student (`safety_drill_accommodations`).
- **C8.** Notices come from counsel-approved templates; the stack drafts and a named person sends
  (`safety_notice_templates_approved`).

## Taken in the build
- **B1. "Follow through Texas requires."** Each duty is followed to its fix and its proof. What no Texas source asks
  for is left out: native phone screens, Siri and offline copies (design phase 9). Evidence reports and the public
  verification sheet stay.
- **B2. No outside model.** The stack calls none. Door registers, site plans and threat records never leave the server.
- **B3. Citations not yet in the legal baseline** are listed as known gaps in `core/tests/rule_coverage.baseline.json`
  for the owner to add by the knowledge base's GOVERNANCE.md procedure.
- **B4. First-load budget 155 KB** for the stack's entry in the manifest (owner to confirm), as each stack before it.
