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
- **B5. Plans are records, not text.** The stack keeps each plan's version, adoption, yearly review, where the signed
  copy is and which topics it covers. The plan itself stays in its signed copy, so no plan text sits in the stack.
- **B6. Training is a count.** Staff mental health training is entered as staff in scope and trained, as of a day,
  against the year's target (50, then 75, then 100 percent). No list of names is kept; reading the count from Human
  Resources is left for later.
- **B7. Equipment test cadence is the district's.** `safety_equipment_test_days` (90) is the district's practice, and
  each screen says so; no Texas source sets it.
- **B8. Board items are proposed, never placed.** A state finding and an unrenewed good cause exception propose an
  item to Governance; a person puts it on an agenda.
