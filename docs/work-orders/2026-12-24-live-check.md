# After the live check: five smaller faults

All 28 repairs of 0720 were checked on the live site on Dec 24. The check turned up five smaller faults, and opening all 48 Business and Finance screens turned up the figures below. Migration 0732 changes functions only: no table, column, setting or timed job.

- **Sample times six hours early.** The demo was loaded on a server set to Greenwich time, so "8:00" in a seed file was stored as 2:00 or 3:00 in the morning in Texas. Rentals showed it first; class work, bus inspections, tickets, work orders, safety records and board packets had it too, and a date with no time was the evening before. `scripts/load-demo.sh` now loads in district time, and `demo_day_times.sql`, the last seed file, puts rows loaded before at the hour their own file gives them. It changes nothing on a district loaded since. Existing demo rows change only when Load demo district runs.
- **Buttons under a table were cut off.** A table in a card reached over what followed it. It now leaves room.
- **No loading sign on leaving a front page.** The old page stayed until the new one was ready, however long. It now gives way after half a second.
- **The sample invoice named an order that a visitor's copy doesn't have.** Each copy renumbers its orders. The sample is now read with the number this copy gave the order. The packing slip is the same.
- The website's theme button is in the WEB repository.

## Every Business and Finance screen, opened live

- **Last month's bank statement could not be signed once this month had begun.** The bank on the statement's last day was compared with the books as they stand today, so a check written since counted as a difference. The books are now taken on the statement's last day. The board report's cash by bank account had the same fault and now stops at the end of its month.
- **The payments total counted voided checks.** They are listed and left out of the total. The budget ledger added encumbrances, spending and revenue together, which means nothing; it has a total once the list is narrowed to one kind.
- **In a copy of the demo, payments had no invoice number, a check could not be voided, and no order was open at year end.** A copy renumbers its bills, orders and runs, and 14 columns that name one with no foreign key kept the original's number. The copy now follows them (`_clone_links()`), and a test reads every text column for any other.
- **A month was marked as over when it wasn't.** Three weeks after loading, a month's figures moved to the next month. They now move only by months that have fully passed.
- A sample payment run showed $0.00 for $2,328.85 of checks. "1 days", "Prepared by client" twice, a stray dot after a vendor with no account, and the last heading of a table without its grey.

Not a fault in the code: a bid opened before it was due, and entries dated in January. Those samples were loaded weeks after the first ones, and the copy moves every date by the same weeks. Loading the demo from empty (0730) puts them right.

For the business office to decide: the month-end check compares accounts payable with approved bills only, so what payroll owes to TRS and the IRS, and entries written by hand, show as a difference.

**What it adds on the server:** no table, no row, no timed job, nothing on disk beyond the text of five changed functions and two new ones (the database reuses about 3 MB it needs while they change). Copying the demo is no slower (a little quicker in a trial: 2.9 seconds against 3.2). `demo_day_times.sql` corrects rows that exist, once, when the demo is loaded.

Checks: `stacks/finance/tests/books_as_of.test.sql`; `core/tests/live_check_demo.test.sql`; `core/tests/demo_day_times_demo.test.sql`; in `app/tests/journeys.mjs`, no button is covered on any screen, "Scan a document in a visitor's copy" and "Slow to leave a front page".

Left as they are: histories that only grow (an appraisal's, a records request's, the audit log).
