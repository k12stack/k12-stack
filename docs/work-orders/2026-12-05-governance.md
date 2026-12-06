# Work order: the Board and Governance Stack

Opened 2026-12-05 from the owner's Governance Intelligence and Board Operations directive. Research, the comparison with
commercial board products, the legal ground and the full architecture are in the owner's document "Governance Stack:
Research, Architecture and Work Order"; `docs/design/governance.md` is the part that binds the code.

**The Energy work order (`2026-12-05-energy.md`) is paused after its phase 4 while this one is open** (one work order at a
time). That is the owner's to reverse (decision G1).

One pull request per phase, stacked. Nothing merges or reaches a database without the owner's word.

| # | Phase | What ships | State |
|---|---|---|---|
| 1 | Foundation and command center | The requirements register with fourteen verified Open Meetings rules and twelve listed for legal review; governance calendar and obligations; meetings; agenda items with a readiness check; the pipeline from purchasing, finance and construction events; the agenda builder with versions; the posting deadline; publishing by a person; the command center. The stack goes live. | Built (0167) |
| 2 | Votes, minutes, directives | Trustees; attendance, motions and votes recorded by a person; draft minutes assembled from that record; review, and approval by a Board motion at a later meeting; decisions; directives with owners, due dates and report-back meetings; `governance.item.approved` back to the owning stack. Nothing is deleted: an entry made in error is struck. | Built (0168) |
| 3 | Policy library | Policies by code and type; every adopted version kept; review cycle and recorded reviews; revisions shown word by word against the adopted text; recorded legal review; adoption only by the carried Board motion on the revision's agenda item; search of adopted text. No text is written by software. | Built (0169) |
| 4 | Meeting intelligence | A recording filed for each held meeting (a link; the file is not stored here); timestamps by agenda item, motion and closed range; captions loaded from a caption file a person chooses, so it works with no provider; captions inside a closed range left out on the server; search of open-meeting captions; the archived-recording deadline (§551.128) once the district confirms it applies; the record of a closed meeting filed as a fingerprint and a place, kept two years, with an access log (§551.103, §551.104); a gate in front of any transcription provider that refuses closed-session material. No transcription is sent anywhere: decision G4 is open. | Built (0170) |
| 5 | Board portal and public pages | Packets built from the published agenda and published by a person, closed-session items left out; a trustee portal (a trustee is not a staff account) with packets, questions that become tasks and answers shared with every trustee, and the trustee's own training; the training tracker (the open meetings course counted only while its rule is verified, the district's own list, nothing from the Education Code); a public page of published agendas, approved minutes and online recordings that stays closed until the district chooses where it lives (decision G6). | Built (0171) |
| 6 | Legislative monitoring and policy audit | Nine named sources; a change in law recorded by a person from its source and verified by a second person; six kinds kept visible, with only a verified enacted law or adopted rule reaching the command center or the calendar; impact assessments written by a person and routed to counsel as a legal review task, the review recorded by someone else; a policy audit that is a word search of adopted policies, each result "possible" until a person records counsel's answer. Nothing watches the internet and no model is used. | Built (0172) |
| 7 | Agent and Chief of Staff workspace | The workspace: a risk radar of eleven fixed rules, each with its rule and the records behind it; a morning briefing; priorities; the work already scheduled beside the usual; a briefing before each meeting; seven checks on a packet before it is published; one notice a morning. Assembled from records, with no model and no prediction. The AI agent and its autonomy levels are not built (decision D17). | Built (0173) |

## Done means
Each phase: SQL tests in `stacks/governance/tests/`, the smoke test, `npm run test:js`, `npm run test:kb`, the isolation
test's read list, and the manifest and catalog in step.

## The directive's Monday-morning test, against phase 1
Covered: upcoming requirements on the calendar; purchasing items in the pipeline; an item missing documents; items
awaiting legal review; a report not submitted; agenda readiness; missing materials named per item. Not yet: policy
intelligence (3, 6), the Superintendent's briefing (7). Phase 2 adds the open directives, the department that has not
reported, and draft minutes from the record. Phase 4 adds the recorded meeting with timestamps and searchable captions, and
the closed-meeting record that is missing.
