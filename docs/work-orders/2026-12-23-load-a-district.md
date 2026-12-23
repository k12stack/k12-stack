# Work order: load a real district's data

Opened 2026-12-23, the eighth of the nine repairs (see `2026-12-22-end-access.md`). Held for the merge after End access.

Done when employees, pay rates, contracts, devices, drivers and riders load from files, by night, in pieces.

## What was wrong
- A sheet over 5,000 rows was refused, and one that size ran past the hosted time limit, so nothing was saved.
- One bad row refused every other row.
- Nothing loaded who holds which position, what they are paid, their employment contracts, devices, bus drivers or riders.
- Pay rates had to be approved one at a time.

## Built (0356)
- **Large files.** The Import screen sends a file of over 5,000 rows in parts, and the database loads it in pieces of about two seconds,
  now or tonight. The page can be closed. Good rows are kept. Rows with a problem are listed with the reason, and download as a sheet that
  loads once fixed. The sender is told when it is done.
- **As the person who sent it.** Every row goes through the same function its screen uses, with that person's authority and limits. A file
  stops when their access ends, when they stop it, or when its first 200 rows all fail for one reason.
- **Six sheets.** Employees already on staff, pay rates, employment contracts (Human Resource), devices (Technology, which gets an Import
  screen), bus drivers and bus riders (Transportation).
- **A file of pay rates is approved as one**, by someone other than its sender. The approver's own rate waits for someone else.
- **Kept briefly.** A row is erased as it loads. A row with a problem is erased after `load_keep_days` (14). Only its sender can read it.
- iPhone: the same on Bulk import. Approving pay stays on the website, as before.

## Defaults a district may change, for the owner to confirm
- Tonight starts at 8 PM (`load_night_hour`).
- An employee with no cleared fingerprint check on file loads, with a note saying so. Hiring a new person still refuses.
- Sheets that must balance as a whole (opening balances, open invoices and orders, budgets, payroll history) stay one file of up to 5,000 rows.
- The demo and private copies take at most 5,000 rows, so nobody can fill them.

## Measured on a copy of the demo, on this computer
Devices 2,700 a second, employees 1,300, pay rates 180, students 100, staff accounts 80. A district of 80,000 students and 11,000 staff would
take about 20 minutes for those two files. The hosted database is slower; that has not been measured.

## Order to load
Shared records (campuses), Org chart, Job titles, Staff and accounts, Positions, Clearances, Employees, Pay rates, Employment contracts;
then Students, Families, Courses, Classes, Enrollments; then Devices, Vehicles, Stops, Runs, Drivers, Riders.

## Still to do
- 80,000 students end to end on a hosted copy. No real district file has been tried, and none may be put in this repository.
- Bank and Social Security numbers are not loaded. That waits on the decision about storing them.
