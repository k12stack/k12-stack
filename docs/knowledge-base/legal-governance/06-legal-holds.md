# 06. Legal holds and preservation

## One hold service for every module
A hold is stored once, in Core, and every module asks the same function (`hold_applies`) before deleting, purging, overwriting or archiving anything. Stacks don't keep their own hold flags.

## Triggers (`holds.triggers`)
Each trigger is set to **automatic**, **legal review** (a hold is proposed; counsel decides) or **none**, with its own responsible authority and scope template.

| Trigger | Default | Why |
|---|---|---|
| Filed litigation | automatic, can't be turned off | LGC §202.002(a) |
| Public Information Act request | automatic, can't be turned off | LGC §202.002(b) |
| Audit | automatic, can't be turned off | SD introduction; SD Retention Note b |
| Subpoena | automatic | Practice; counsel may change |
| Reasonably anticipated litigation, threatened claims, tort claims | legal review | When the duty begins is a legal judgment (UNVERIFIED for Texas) |
| Administrative, TEA and OCR investigations | legal review | "Administrative review or other action" (SD introduction) |
| Employee investigations, student discipline investigations | legal review | |
| Special education disputes | legal review | |
| Complaints and grievances | legal review | |
| Workplace incidents, transportation accidents | legal review | |
| Construction and contract disputes, insurance claims | legal review | "Claim, negotiation" (SD introduction) |
| Other district-defined events | district sets | |

The triggers are not treated as creating identical obligations. Each has its own scope template and authority.

## A hold record
Hold ID, matter name and type, responsible legal contact, initiating and affected departments, affected series, modules, custodians, students, date ranges, keywords or identifiers, systems and storage locations, date initiated, notices sent, acknowledgments, preservation verification, review interval, release authority, release date, supporting documents (`schemas/legal-hold.schema.json`).

**Scope is the intersection of its dimensions**, plus any records named one by one, which are always covered. A hold scoped to "transportation, 2029" doesn't touch a 2026 work order. Holds must not freeze unrelated records or unrelated user activity.

## What a hold reaches
Email, Teams messages, text messages, parent portal messages, student records, transportation video, security footage, work orders, construction documents, financial records, personnel records, AI-generated documents, uploaded files, and system logs where relevant. Each module registers its deletion paths with the hold service, including automatic ones (mailbox retention, video overwrite, search index purges, backup expiry for in-scope data).

## Release
- Only roles in `holds.release_authority` (default legal counsel) can release. AI and the System Architect never can.
- Release **recalculates eligibility**; it never destroys. Records covered by another hold stay held.
- Records whose periods expired during the hold go to the next eligibility list for normal approval.
- Template: [templates/hold-notice.md](templates/hold-notice.md).
