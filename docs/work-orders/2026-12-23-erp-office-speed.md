# Work order: the business office at the size of a large district

Opened 2026-12-23. Migrations 0600 to 0610. Held for a merge with the owner's yes. Ask: "ensure our product is on par or better than these
options", against four finance and payroll systems districts use now.

## What was wrong
- A pay run for 8,000 people timed out: the draft built one person at a time. Above about 600 people the screens did too.
- Payroll had to be checked a person at a time. Nothing said who changed since the last run.
- A raise approved early was paid from the day it was approved, not from the day it starts.
- Lists were sent whole to the browser. The orders screen sent every order, and the phone's sent 8.5 MB for 20,000 orders.
- Ledger, bills and requests took a dialog for each one. A draft entry could not be changed or dropped.
- No bank file, W-2, 1099, Form 941 worksheet or TRS file, because no full number was kept.

## Built

| Part | Now |
|---|---|
| Pay run (0600, 0601) | Built for the whole group at once: 8,000 people drafted in 12 seconds |
| At a glance (0602) | Only the people who changed, with each line now and last time and why; back pay owed; one person rebuilt alone; what a run withheld and to whom it is owed |
| Year (0603) | Raises on their own date, summer pay, W-2 and 941 check figures, calendars |
| Lists and reports (0604) | One reader for every long list: search, filter, shape, add up, save and share. A Reports screen built on the same thing |
| In bulk (0605) | Drafts changed, dropped and posted in a stack; bills approved in a stack, split between accounts, repeated monthly; one check for each vendor in a run; an account's own page; next year's requests written now |
| Full numbers (0606) | Sealed Social Security, tax ID and bank numbers for staff and vendors. Off for every real district. docs/design/full-numbers.md |
| Files (0607) | Direct deposit and vendor ACH, W-2, 1099, the Form 941 lines. Made from released pay, downloaded, never sent by K12 Stack |
| TRS (0608) | New members, state minimum, grant pay and working retirees figured and checked against TRS's own published examples; the three monthly files |
| Payroll screens (0609) | Payroll setup a page at a time; Bank and tax files |
| Phone (0610) | Reports and Bank and tax files to read; long lists cut to 200 with a search; where my pay goes |

## Who may do what
- Whoever drafts a run does not approve it, and whoever approves it does not release it. Unchanged.
- Whoever enters a bank or tax number does not verify it. No one can look a whole number up, only check it by typing it again.
- A file takes a Payroll Manager (staff) or a Finance Manager (vendors) and a fresh authenticator code. A second file for the same thing needs a reason.
- Money steps stay on the website. The phone reads. The one thing typed on the phone is an employee's own account or number.

## Defaults built in, and the owner's to change
- One check for each vendor, fund and run (a setting, on). Voiding a bill on a check voids the whole check.
- Back pay is worked out only from HR's approved rate, and an overpayment is shown but never taken back by the system.
- Summer pay is at the rate of the last check. Pay reports can't be downloaded.
- Recording that withheld money was paid is a Payroll Manager's note. It sends nothing.
- Next year's requests go out from the first day of that year, not before.
- A vendor marked Report on a 1099 with nothing on the list of object codes has all it was paid reported.

## Measured on a made-up district of 8,000 staff, 6,000 accounts and 20,000 orders
Draft 11.8 s, submit 17.4 s, release 24.0 s, bank file 0.3 s, W-2 file 0.9 s, TRS file 0.7 s. Finance screens open in 0.2 to 2.3 s, Year end 4.2 s.

## Not built
See docs/backlog.md, "Office files" and "Office at size".
