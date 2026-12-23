# Work order: work orders for a whole district

Opened 2026-12-23. Migrations 0360 and 0361. Held for a merge with the owner's yes.

## What was wrong
- The campus form and the iPhone offered "Critical". The database takes Low, Medium, High and Emergency, so an emergency request failed and
  no work order was made. No test compared the list on a form with the list the database keeps.
- The form promised updates by email. The person who asked was told only that a technician had arrived. They could not write back, and a
  finished job could not be reopened.
- A job's cost was its parts: no hours, no vendor work, and an approved vendor invoice never reached the work order.
- Parts came from one place on every screen. Nothing moved stock to a truck, and nobody could count it.
- Nothing held where asbestos is or which pest treatment was used where.
- The website read every work order in the district into the browser and showed the newest 500. The phone's list was 9 MB for a manager
  with 50,000 work orders.

## Built

| Part | Now |
|---|---|
| Emergency | The form sends Emergency, the server takes either word, and the Maintenance managers are told at once. `app/tests/work-orders-district.test.mjs` holds every "how urgent" list, the iPhone's too, to the database's own |
| The person who asked | Hears when it is assigned, scheduled, waiting and done. Can write back, and can reopen it within the district's number of days. Employee Stack, My requests. A notice never carries what someone typed |
| Hours | Who, which day, how long, and the rate of the person's trade or the district's. The rate is copied onto the line, so a later change does not rewrite an old job |
| Vendor work | Under one of Maintenance's purchase orders or a contract in force. A job sheet to hand over. Finance's approved invoice arrives by event |
| Places | A warehouse, a stockroom, a truck. Moves, counts, and parts used from any place, the person's own truck first |
| Registers | Asbestos places, plan, six-month checks and three-year reinspections; trained and licensed people; pest treatments; notices given. A work order and a vendor's job sheet say what is on record for that building |
| The list | A page at a time from the server, with filters a person can save |

### Hours are not a timesheet
The time clock and payroll (0320 to 0323) decide what a person is paid. Hours here say what a job cost. Nothing on a work order is sent to
the time clock, a timesheet or payroll, and nothing there is read here. The rate is for the trade, set by the district, and no screen here
shows a person's pay. The two totals can differ, and no report adds them together. Checking one against the other is not built.

### Who may do what
- The person who asked reads the updates and messages of their own request, and no cost, hours or vendor.
- A technician plans, logs their own hours and uses parts on work that is theirs, moves parts and counts a place.
- A Maintenance manager also logs hours for the team, sets a trade, sends work to a vendor, matches an invoice, keeps the places and the
  registers. Someone who counted a place can't approve that count.
- Purchasing may approve a count too, because Procurement owns the stock numbers. A move or a count is an event it handles.

## Defaults built in, and the owner's to change

| Question | Built |
|---|---|
| How long can a finished job be reopened? | 14 days (`wo_reopen_days`, 0 turns it off) |
| What is an hour worth? | Nothing until the district says (`wo_trade_rates`, `wo_labor_rate`). Hours are counted and shown as not costed |
| May a vendor work with no order or contract? | No |
| Is the vendor emailed? | No. It is recorded, and the person shares the job sheet |
| An invoice on an order with several jobs | A manager says which job. With exactly one job it attaches by itself |
| A count that differs | Waits for a second person. One that matches is closed |
| Reminder before an asbestos check | 30 days (`register_remind_days`) |
| Who hears of a planned pesticide treatment | The campus's principal |

## The rules, and what waits for counsel
`building_rules` holds each rule with its official page and the day it was read. The federal asbestos rules (40 CFR 763.84, .85, .92, .93 and
.95) were read at ecfr.gov. The pest rules (4 TAC 7.146, 7.201, 7.202 and 7.204) were read as the Texas Department of Agriculture states them on its own
pages, because the Texas Administrative Code's site could not be opened here. Its copy of 7.146 has no date on it.

UNVERIFIED — LEGAL REVIEW REQUIRED, with no number shown and no date counted:
- whether Texas asks more than the federal asbestos rule;
- how long people stay out after each class of product, and how far from an outdoor treatment;
- where a pest notice is posted and for how long;
- who approves a Red product.

Also for counsel: the four pest rules above against the Texas Administrative Code itself. No screen says a building complies.

The owner agreed on 2026-12-23 to list these nine citations as used and **not yet confirmed by counsel**
(`core/tests/rule_coverage.baseline.json`). None is in the legal baseline.

## The owner's decision before the merge
`npm run test:kb` fails on purpose. Nine sections are cited that are not in the legal baseline: 40 CFR 763.84, 763.85, 763.92, 763.93 and 763.95, and
4 TAC 7.146, 7.201, 7.202 and 7.204. The check asks for the owner's agreement to list them as known gaps, or for a reviewed change to the baseline.
With the owner's agreement: `node scripts/rule-inventory.mjs --write-known`, then commit `core/tests/rule_coverage.baseline.json`.

## Measured with 50,000 work orders
A page of the list 11 to 65 ms, the overview 186 ms, one work order 17 ms, My requests 15 ms. The phone's list went from 1,229 ms and 9.2 MB to
50 ms and 200 KB, by sending the 100 due first and the count of the rest. Measured on a local copy, not the hosted database.

## Not tested
In a browser. On an iPhone: the Swift was written without a compiler here, so the app build is its first check. On the hosted database. A real email.

## Still to do
- One invoice split over several jobs, and an invoice voided after it was attached.
- Documents filed with an asbestos check, an accreditation or a treatment. Retention for the new registers.
- Sending the yearly asbestos notice: today it is recorded, not sent.
- Requests for an internal event, recurring grounds and custodial routes, custodial staffing, vehicle service by miles.
- Bringing in old work orders, and joining two requests for the same problem.
- Other building certificates: boilers, elevators, water, backflow.
- The Android app.

## Wiki and website lines
- Wiki, "Ask for work": Open My requests to send a request, see where it stands, write to Maintenance, or reopen it if it isn't fixed. Choose
  Emergency for a safety problem.
- Wiki, "Maintenance": A work order shows its hours, parts and vendor invoices, and what the job cost. The hours don't pay anyone.
- Wiki, "Parts": Keep parts in a stockroom or on a truck, move them, and count them. A second person approves a count that differs.
- Wiki, "Asbestos and pests": Keep where it is, who checked it and when, and what was sprayed. K12 Stack reminds you; it doesn't say you comply.
- Website, Work Order Stack: Requests with updates, hours, vendor work, parts on every truck, and building registers.
