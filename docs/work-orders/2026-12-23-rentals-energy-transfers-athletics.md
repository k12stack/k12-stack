# Work order: rentals, energy and athletics loose ends

Opened 2026-12-23, from the gap review. Held for the owner's merge. Migrations 0373 and 0374.

## What was wrong
- A rental could be booked and approved, and no screen closed it out. The function that did sent the refund straight to the ledger, with nobody
  in Finance looking. Extra hours could not be charged, and money still owed after the event was billed to nobody.
- Energy readings went in one meter at a time. A simulator could be connected in any district.
- A student could be moved, and nobody could ask for a move. Classes at the old campus stayed open after one.
- There was no team, no roster, and nowhere to say a physical is on file.

## Built

| Where | Now |
|---|---|
| Facility Rental, Requests | "To close out" lists events that are over. Staff say how the space was left, extra hours and damage. The screen says what goes back or is still owed, and the renter reads it on My bookings |
| Business and Finance, Receivables | "Rental deposits": a second person approves money back or a credit, or sends it back with a reason. Someone other than the approver records the check number. The refund is posted when it is approved, not before. K12 Stack sends no money |
| Energy, Import | A Meter readings sheet for many meters at once. Bills and meters already had one |
| Energy, Accounts and meters | Real meters, readings and bills are counted apart from simulated ones. Outside a demo, simulated rows can't be written and are hidden at the table, so no screen can show one |
| Family portal | A parent reads the district's own transfer rules, asks for a campus, and answers an offer. The parent sees only requests they sent |
| Student Records, Transfers | Requests, the seats each campus entered, and the decision, with a reason the family reads. What the family wrote is encrypted, opens for whoever decides, and each opening is logged. The student moves only after the family's yes, on the day offered |
| Teaching and Learning | Classes at the old campus close when a student moves, and all of them when a student leaves |
| Student Records, Athletics | Teams, coaches, rosters by school year, and a checklist: physical, the district's own forms, and whether the student is passing every class (yes, no or not known). A coach sees their own teams, with no dates and no grades |

A physical is a health record. K12 Stack keeps that it is on file and its date. There is no column for what it found.

## Defaults the owner may change

| Question | Built |
|---|---|
| What does an extra hour cost? | That booking's own hourly rate plus the venue's custodial rate |
| Who approves a deposit going back? | Manager and above in Accounts Payable, never the person who closed the event. A Clerk may record the payment, and not the approver |
| Can families ask for transfers online? | Off until the district writes its rules and turns it on (`transfer_rules_text`, `transfer_requests_open`) |
| Who decides a transfer? | Someone who covers both campuses, such as Student Services. Not whoever entered it, and not one of the student's adults |
| How long does a family have to answer? | No limit (`transfer_answer_days`, 0) |
| Can more places be offered than the seats entered? | Yes, and the screen says so |
| How long does a physical count for? | Not set (`athletics_physical_days`, 0). Until it is set, none shows as expired |
| Who runs teams? | Principals, assistant principals and the Director of Student Services. An athletic trainer or coordinator is given it by name |

## For counsel
UNVERIFIED — LEGAL REVIEW REQUIRED:
- Who may ask for and accept a transfer when parents share or dispute school decisions. Built: a verified adult the district may give information
  to, and never one whose court order denies school decisions. The other parent is not told of the request.
- Transfers a law requires, and transfers from other districts. Not built.
- How long a rental deposit may be held, and the wording of the facility use agreement.
- State athletic rules: grades, physicals, forms and a change of school. Not read. No screen says a student is eligible under them.

## Not tested
On a real phone; the iPhone code has not been compiled. A real email. A real meter or utility file.

## Still to do
In `docs/backlog.md` under Facility Rental, Energy Management and Student Records.

## Wiki and website lines
- Facility Rental: "After an event, staff close it out: how the space was left, extra hours and damage. Finance approves what goes back."
- Energy: "Load your meters, readings and bills from a sheet. Simulated numbers appear only in the demo."
- Student Records: "Families can ask for another campus in the family portal, once the district has written its rules. The student moves only after
  the family says yes." and "Teams and rosters, with a checklist of what is on file. K12 Stack never keeps what a physical found."
