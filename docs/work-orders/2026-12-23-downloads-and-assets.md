# Work order: taking data out safely, what assets lose in value, one asset list, old checks

Opened 2026-12-23 at the owner's direction, from the gap review (exports, reports, a reporting copy; fixed assets; old checks). The
owner's rule for all of it: "PII must be seriously protected." It is held with the others, and nothing merges, reaches a database or
reloads the demo without the owner's word. Database: 0368, 0369 and 0370.

## What was wrong
Each was checked on a copy of the demo district before the work started.

| Fault | What it meant |
|---|---|
| No list could be downloaded | People copied rows by hand, and nothing said who took what |
| A district that leaves had only the sealed backup | One file only our restore script reads. One person could start it, with no reason given |
| A reporting tool had nothing to read but the records themselves | Names and all |
| The asset register kept cost only | The auditor's depreciation schedule was made by hand |
| Finance, Technology and Maintenance each kept a list of the same things | A unit disposed of on one stayed in service on another |
| A check nobody cashed had no age and no history | It could sit for years. Payroll checks were on no list at all |

## What is built

**Downloading a list.** A Download button under a list on the website, and "Get this list as a spreadsheet" on the phone, which opens
the share sheet. The file is made from the rows already on the screen, so nothing new is read. The server is asked first. It writes who,
which list, how many rows and the column names to the audit log. No yes, no file. A cell that a spreadsheet would run as a formula is
made plain text.

- Only screens someone has read and cleared have the button (`_list_download_offered`). A screen added later has none until it is
  cleared on purpose. The website, the phone and the server hold the same list, and a test compares the three.
- Never cleared: Student Records, Teaching and Learning, Elevate, Communications, Public Information, the Employee Stack; bus riders,
  drivers and stops; leave, pay, clearances, the staff list, credentials (they carry employee IDs) and positions (they say who is
  leaving); technology tickets, network and cybersecurity; safety plans, drills, doors and equipment; building controls; closed sessions
  and trustee questions; receipts, receivables, activity funds and bank lines, which can name a parent or an employee; the audit log.
- On a cleared screen, a column about students or families, or a restricted one (birth date, tax id, phone, medical and the like),
  still stops the file. So does a list of old checks that holds paychecks.
- Student lists keep their own way out: Student Records, under Data protection, with a reason and a second person (0152).

**A full copy.** On Core, under Backups. The System Architect asks, with a reason, where it will be kept and who receives it. The
receiver is the Superintendent, the CTO or the Director of IT. Another of those three approves, and the Superintendent is always one
of the two. So three different people take part, and the System Architect never holds the file. Everyone sees what would be in it:
each table, its rows, and whether it points at a student. The copy is one sealed file for each table, with a manifest of names,
counts and fingerprints. It opens only with a backup key file the district keeps offline (`scripts/copy-open.mjs`, which writes a
spreadsheet for each table). It is deleted from the server after 7 days. It reuses the backup engine (0289) and doesn't repeat the
nightly whole-database backup.

**A reporting copy.** Ten read-only views of counts and amounts, off until the System Architect turns them on: `docs/reporting-copy.md`.

**Depreciation.** Straight line, from cost, the date in service, and the useful life and salvage value the district sets for each class.
K12 Stack ships no classes and no lives. The schedule for a year adds up to the cent. A finished year is proposed as one draft journal
entry, and someone else posts it on the Journal. The register loads from a file, and so do the classes.

**One asset list.** One search over Finance's tags, Technology's devices and Maintenance's equipment, from any of the three. Mismatches
are listed for a person to settle with a note: the same serial number on two lists, disposed of but still in service, retired but still
on the register, in two places, missing from the register, only on Finance's. Nobody's record is changed. When Finance disposes of a
device, Technology now gets a ticket to wipe and retire it.

**Old checks.** Vendor and payroll checks older than the days the district sets and not seen on a bank statement, with what was done
about each. Accounts Payable sees vendor checks and Payroll sees paychecks. Whoever released a check can't be the one who says it was
cashed. A draft list for unclaimed property stays empty until the district enters periods its counsel confirmed. Voiding and paying
again stay where they were; no step here moves money.

## What the security review changed
The first version was read again as someone trying to get personal details out. Each of these was a real hole, and each has a test.

| Hole | Now |
|---|---|
| Downloads named the screens that were *not* allowed, so a new screen, or one spelled another way, was let through. My bus, Drivers, Messages, credentials with employee IDs, who is leaving, and the staff list were open | The list names the screens that are allowed, and nothing else |
| Payroll could download its old checks from the server, though the website hid the button | Refused on the server |
| Spending by fund and function showed one person's pay where only one person is paid there | Pay and benefits are one line a month for the whole district |
| A small grade was hidden, but the campus's total less the other grades gave it away | The next smallest grades are hidden too, until the hidden ones reach the least |
| A ticket's kind and a project's name carried words a person typed | Only kinds on the district's own list, or Other; a project goes by its number |
| A full copy past its days was deleted only when another backup ran | The hourly run deletes it, in every district |
| A new district copied the demo's settings, so it could start with the reporting copy on | It starts off, and the days and months for old checks start empty |

## Defaults built in, and the owner's to change

| Question | Built | Where to change it |
|---|---|---|
| Are downloads on? | Yes, for cleared screens | Setting `list_downloads_on` (System Architect) |
| How long does a full copy stay on the server? | 7 days | `district_copy_days`, 1 to 30 |
| Is the reporting copy on? | No | `reporting_copy_on` (System Architect) |
| What is a small group? | Under 10 students or staff. Never under 5 | `reporting_small_group` |
| How does the first year of depreciation count? | By month, from the month in service | `depreciation_first_year`, or half a year |
| When is a check old? | Not set: nothing is listed until the finance chief sets it. The demo uses 90 days | `old_check_days` |
| Months before a check goes on the unclaimed property draft | Not set. Counsel first | `unclaimed_vendor_months`, `unclaimed_payroll_months` |

## For counsel and the accountant
All UNVERIFIED — LEGAL REVIEW REQUIRED.

- Texas Property Code chapters 72 to 76: how long before a vendor check or wages count as abandoned, whether a district reports to the
  State or keeps small amounts, the letters to owners and the dates. The State's site could not be reached when this was built, so no
  period, date or section is used anywhere.
- Useful lives, the first-year rule and which statements the entry belongs in. The State's accounting guide on capital assets and the
  GASB statements have not been supplied (V-10).
- How small a group must be before a count is hidden. No figure in law was read; 10 is a cautious start.

## The four places that move together

| Place | What it needs |
|---|---|
| The app | In this branch, on the website and the iPhone. On the phone, to read only: full copies, depreciation, mismatches and old checks |
| The demo | `demo_assets_checks.sql`. It adds rows and fills two settings the demo has left empty |
| The wiki and k12stack.org | The lines at the end of this page |

## Not on the phone, and why
- Asking for, approving and downloading a full copy, and turning on the reporting copy: they take a fresh code, and the file is for a computer.
- Setting classes, proposing the entry, settling a mismatch, and recording a call about a check: finance changes stay on the website.
- A share button on every list. It is on Business and Finance, Board and Governance, Planning and Funding, Technology equipment,
  Maintenance (assets, parts), Projects (projects, change orders, pay applications), Energy (accounts, bills), Rentals (venues,
  blackouts), Human Resource (jobs, calendars) and Transportation (fleet). The other cleared lists have it on the website only: work
  orders, inspections, cleanliness and campus health; rental organizations; project funding, RFIs and the board report; energy forecast;
  Technology's replacement plan, supplies and purchasing; state reports; and Core's, which the phone doesn't have.

## Not tested
In a browser or on a phone: the website steps and the Swift code run on GitHub. A full copy on the hosted project: `district-backup` is not
deployed there. With real records: only the synthetic demo.

## Still to do
- A way for a reporting tool to read the views (another work order builds the API). `docs/reporting-copy.md` says what it must do.
- Uploaded files (documents and photos) are not in a full copy.
- Letters to check owners, and the State's report file, once counsel confirms the rules.
- Loss on disposal, and entries that bring in depreciation from earlier years, are the accountant's to enter on the Journal.

## Wiki and website lines
- Lists have a Download button. The file holds what is on your screen, and the district can see who downloaded what. Lists of students
  and private facts about employees never have one.
- A district can take a full copy of its records with it. One person asks, a second approves and a third receives it, and only the
  district's own key opens it.
- The reporting copy gives a reporting tool counts and amounts, never names. It is off until your district turns it on.
- Capital assets now show what each has lost in value, using the useful lives your district sets. K12 Stack doesn't supply them.
- One search finds an asset on Finance's, Technology's or Maintenance's list, and shows where the three don't agree.
- Old checks lists the checks nobody has cashed, and keeps what was done about each.
