# Work order: the website and the iPhone in step, and a screen for counsel

Opened 2026-12-23 from the owner's rule: "I never want anything to be available on the web and not the app. I need them both to be in sync
always." It closes what the night's other work orders left on one side only. Migration 0375. Held for the owner's yes.

## What was wrong
Checked on a copy of the demo district, or by reading the code, before the work started.
- Sharing a list as a spreadsheet worked on the phone for about half the lists the website had cleared.
- The website's own download on Campus health was always refused. The server stops a column called Health, because it usually holds a person's.
- The server let the district's counsel confirm an attendance count or a discipline limit, and no menu took counsel to either. With one person in
  Student Services, a limit could be entered and never confirmed. Nobody was told one was waiting.
- The org chart, job titles, approval paths and the list of stacks were on the website only.
- An award on the phone showed what was spent, not the entries behind the number.
- In the web demo no login opened the Board stack as counsel, so Legal holds and grievances could not be tried as counsel either.

## Built

| Part | Now |
|---|---|
| Share a list, on the phone | Work orders (a page at a time), open work by category, the most urgent, inspections, cleanliness, campus health, renter organizations, revenue by venue, projects and propositions, funding, RFIs and submittals, the board report, energy meters, cost, budget and forecast, technology supplies, finished purchases, the replacement plan and its items, and the sources behind the transportation and safety rules. The server is asked first, as before, and logs each one |
| Campus health | The column is called Score, so the download works on both |
| Limits to confirm | Board and Governance, for the district's counsel. What Student Services entered, where it is written, a link to the official page, and Confirm. A note says where counsel's answer is kept; left blank, it records the name and the day. Counsel can also ask to take a limit out, agree to that, or keep it |
| Who can't | Whoever entered a limit never confirms it. The records officer has no such screen. The superintendent reads it and has no button |
| Counsel's to-do list | One line with how many limits wait. It names no student, and neither does the screen |
| Core's lists | Org chart, job titles, approval paths and stacks, to read and share on the phone, for the superintendent and the System Architects |
| An award's entries | The 50 newest, on the award, on the phone |
| The demo | `demo_counsel.sql` adds one login: District Counsel, in the Board stack |

## Still on one side only, and why

| What | Why |
|---|---|
| State reports, with their download | The owner kept them on the website on December 16. Most of their tables hold a riders column, which the server stops anyway |
| Changing the org chart, titles, approval paths or stacks | The System Architect's work, with a second sign-in step |
| Core's People, Security, Audit, Portals and Integrations | People carries email addresses. The rest set the system up, or need a fresh code |
| Payment runs, accounts payable, journal, asset classes, settling asset mismatches, old check notes, approving pay rates, drawing on a grant | Finance changes, by the owner's rule |
| Asking for, approving or opening a full copy; turning on the reporting copy | They need a fresh code, and the file is for a computer |
| The public pages: a family's transfer request, a records request, the job board | Public pages, and the app has no family sign-in |
| Marking a turned or cut-down page when redacting | The phone's marker can't place a box on one safely. It says so, and the website does it |
| Sharing the supplies recently used from the phone | It names the technician, and the phone treats it as private. The website still offers it |
| Energy buildings, download on the website | The button is taken off: the table has a Students column, so the server always refused it |

## Defaults the owner may change

| Question | Built |
|---|---|
| Who confirms a limit? | Student Services (someone other than whoever entered it), or the person named as the district's counsel |
| Who reads Core's lists on the phone? | The superintendent and the System Architects. Chiefs don't |

The screen for counsel is in Board and Governance, so a district that has that stack turned off has it on the phone and not on the website.

## For counsel
Nothing new. No number from the law is built in, and each limit still reads UNVERIFIED — LEGAL REVIEW REQUIRED until counsel's answer is recorded.

## Not tested
The iPhone code has not been compiled: there is no Swift compiler here. The new website steps have not run in a browser. Nothing was tried on a phone.

## Wiki and website lines
- Every list you can download on the website can be shared from the phone, if it is one your district has cleared.
- The district's counsel opens Limits to confirm, reads each attendance count and discipline limit at its source, and puts it in force. The person who entered it never can.
- The superintendent and System Architects can read the org chart, job titles, approval paths and stacks on the phone.
- An award on the phone shows the entries behind what was spent.
