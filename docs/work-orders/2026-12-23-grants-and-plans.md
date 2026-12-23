# Work order: grants counted right and kept once; plans on paper, in public and from a sheet

Opened 2026-12-23. Migrations 0357 (grants) and 0365 (plans, reminders, one download).

## What was wrong
Each point was reproduced on a copy of the demo first.

- Reversing a posted $1,000 entry lowered the amount that could be drawn by $2,000, not $1,000.
- Closing a fiscal year took that whole year's spending off every award that runs past June.
- A second award in the same fund failed with a raw database error, so a carryover year could not be recorded.
- The award in Business and Finance and the grant in Planning and Funding shared only an id that a person typed.
- An approved plan could not be printed, shown to families or brought in from another program.
- A federal requirement came due without a word to its owner, and the audit package was a list with none of its files.

## Built

| Part | Now |
|---|---|
| Spending on an award | Entries in the books, a reversal once, never the year-end closing entry. A reversal counts on the day of the entry it reverses. The entries open from the number |
| Two award years in one fund | An account may keep its award year digit, and an award may say which digit is its own. A cost belongs to the award that covers its date; the digit decides when two do. A local code does the same for two programs in one year |
| A cost that could be either award's | Counted on neither. Both worksheets show the amount and the entries |
| One grant | Whichever office starts, the other is offered it filled in. Once linked, the number, agency, period and amount come from Business and Finance; a change of amount is listed as an amendment. The two stacks talk by `finance.grant.saved` and `federal_programs.grant.saved` |
| A plan on paper | An approved plan prints or saves as a PDF, with its fingerprint and what was pointed at each item of law. It never says the plan meets the law |
| A plan in public | `#/d/<district>/plans`. Only an approved, sealed plan, put there by a Manager or above in Planning and Accountability who says they read it for students. The page shows a copy made then. Staff are shown by job title. Action steps and measurements stay inside. A newer version takes the old one down and waits for a person |
| Last year's plan from a sheet | The sheet "Improvement plans", one row for each action step. It goes into a draft. An approved plan is never written to. Loading it again adds only what is new. An owner who has left is left blank, and the result says so |
| Reminders | One message on a weekday morning to whoever answers for what is due soon or late: the person assigned, or the campus's leader, or the grant's administrator |
| One download | The requirement list and every file on it, in one zip with a folder for each requirement. Each file is checked against its fingerprint. One that is missing or changed is named in the list |

iPhone: print or share a plan, put it on the public page and take it off, start or link a grant record, share the list with its files, load the
sheet, and open an award from its grant record and back. An award shows what was spent, what can be requested and what is counted on no award.

## Changed for districts already using it
- An id typed on a grant record before 0357 that is no award of Business and Finance is kept in the grant's restrictions as a note, and the
  record waits to be linked. If two records had typed the same award, the newest keeps it and the other says so in its note.
- A record that already named a real award takes that award's number, agency, period and amount; a difference is listed as an amendment.
- Nothing is deleted.

## Defaults built in, and the owner's to change

| Question | Built |
|---|---|
| Is an award year needed on accounts? | Only when two awards of one fund cover the same days |
| Who puts a plan in public? | Manager and above in Planning and Accountability |
| Are plans public? | None until a person puts one there |
| Reminders | On, weekdays about 7 AM (`federal_reminders_on`) |
| How often is a late requirement said again? | Every 7 days (`federal_late_reminder_days`, 0 to 60; 0 says it once) |

## For counsel or the grant office
UNVERIFIED, LEGAL REVIEW REQUIRED:
- whether the state means the fiscal year digit of the account code to hold a grant's award year. An account that keeps one prints it there;
- whether any section outside Educ. Code 11.251 to 11.253 asks for a plan to be posted. None was found in those three. The statutes site could
  not be reached again for this work, so the readings are those the knowledge base recorded on 2026-12-11;
- how long to keep the copies made for the public page and the reminder log.

## Known limits
- The check for names finds a student's, parent's or registrant's first and last name on file, an email address, and a number of six digits or
  more. It can't find a nickname, a first name alone or a group small enough to point at a child. That is why a person must read the plan.
- Because it answers with the words it found, someone who may edit a plan could learn that a name is on file. It never says whose or where.
- Giving an account its award year moves all its costs to that year. An account used across two award years needs a second account.
- The public address opens for anyone, and a copy someone saved can't be called back.

## Not tested
Printing from a real browser or a real iPhone. The website steps in Chromium and the iPhone code, which GitHub runs and compiles later. The
morning schedule itself (its function was tested). A download with real files from storage.

## Still to do
In `docs/backlog.md`.

## Wiki and website lines
- "Grants: enter an award once. Business and Finance and Federal Programs see the same grant, and a reversed entry comes off the draw once."
- "Two years of one grant can be open together. Give each year's accounts its award year digit."
- "Print an approved improvement plan or save it as a PDF, and choose whether families see it on the district's page. Staff names, action steps
  and measurements stay inside."
- "Bring in last year's plan from a sheet: Import, Improvement plans."
- "People are reminded before federal documentation is due, and one download gives a monitor the list with every file."
