# Work order: devices, books and materials checked out to students

Opened 2026-12-23, from the gap review. Held for the owner's merge. Migration 0378.

## What was wrong
Each point was reproduced on a copy of the demo without the new migration.
- A device's "assigned to" was typed text. Nothing said which student has which device.
- There was no book, no copy and no stock by campus, so nothing could be handed out or taken back.
- When a student was withdrawn, nobody was told what the student still had.
- Nothing counted what is really on the shelf.

## Built
One screen, **Check-out**, on two menus: Student Records for the campus office, and Information Technology for Technology.

| Where | Now |
|---|---|
| Check out | Choose a student and scan everything they take, or choose a class and scan one item for each student in turn. A title kept by count goes to everyone left in the class at once. Condition, accessories and an optional due date. A line that can't go says why, and the rest still go |
| Check in | Scan one item or a whole cart. It says who had it, what did not come back, and which campus it belongs to |
| Books and materials | Titles, either with a tag on every copy or as a count at each campus |
| A student's list | What they have now and what they had before. One of several can come back |
| A student leaves | The withdrawal makes a return list and a to-do for the campus. The to-do names nobody. The list closes itself when everything is back or recorded as lost, or when the student comes back |
| Lost or damaged | Recorded once, with an amount proposed from the district's own price list. A lost item is marked lost on its list. "It was found" puts it back. Nothing is charged |
| Count | Scan or paste what is there. It says what is here, missing, with a student, still checked out, from another campus, or on no list. Someone who did not count closes it, and it then keeps that day's result. It changes no record |
| Family portal | A parent sees what their own student has and when it is due, and what was recorded lost or damaged, with no amount. Each opening is in the disclosure log |
| Import | Four sheets: Books and materials, Copies at each campus, Prices for lost and damaged items, Items students already have |
| iPhone app | The same screens, with the scanner the app already had, or typing |

## Who can see a student's name here
The campus office: its own campuses. Technology: only the campuses someone else named for that person, and none until then. Nobody names their own.
The help desk clerk, a teacher and Human Resource have no way in. An item with a student at another campus shows as "A student at another campus".
The superintendent reads it after the student record notice.

## Defaults the owner may change

| Question | Built |
|---|---|
| Who hands items out at a campus? | Administrative assistant, attendance clerk, assistant principal, principal, and Specialist and above in Student Services |
| Who in Technology? | Specialist and above, for the campuses named for them. Not the help desk clerk |
| Who keeps titles, prices and Technology's campuses? | Technology's managers and above, or whoever covers every campus in Student Records |
| Accessories to tick | Charger and Case (`checkout_accessories`) |
| Do families see their student's items? | Yes (`checkout_family_view`) |
| Is a due date needed? | No |
| Who closes a count? | Anyone who covers the campus and neither started it nor scanned into it |
| What if a student changes campus inside the district? | The items stay on the student's list and show at the new campus. No return list is made |

## For counsel
UNVERIFIED — LEGAL REVIEW REQUIRED:
- What a district may charge a family for a lost or damaged device or book, when it must waive it, and what it may hold back. Not built. The amount
  is a proposal and no family sees it.
- An agreement for a student and a parent to sign before a device goes home. Not built.
- The State's rule on a yearly count of instructional materials. The agency's site could not be opened from here, so the rule was not read
  and no screen cites one. The count works for any day the district picks.
- State rules for school libraries: the Board's approval of titles and what a parent may see or limit. Check-out can lend a title. It is not a
  library catalog.

## Not tested
A real phone or a real scanner. The iPhone code has not been compiled. The website steps in the browser test have not run in a real browser.
A campus with 1,500 devices out and a district with 40,000 devices was timed on a copy: every screen
answered in under a fifth of a second, and taking back 200 items at once took under half a second.

## Still to do
In `docs/backlog.md`: agreements, family fees, loaners, a feed from the device management service, items lent to staff, the state allotment, a library.

## Wiki and website lines
- Information Technology: "Check a device or a book out to a student by scanning its tag, one at a time or a whole class at once. When a student
  leaves, the campus gets a list of what to collect."
- Information Technology: "Count a campus once a year by scanning what is there. K12 Stack says what is missing and what belongs somewhere else,
  and a second person closes the count."
- Student Records: "Parents can see the devices and books their student has, in the family portal."
- Say plainly: "Lost and damaged items are recorded with an amount from the district's price list. K12 Stack does not charge families."
