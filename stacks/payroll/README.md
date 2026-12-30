# Payroll

Module `payroll` in the Business and Finance Stack, department **Payroll** (0142). Work order
`docs/work-orders/2026-12-03-money-and-people-loop.md`, Phase D. Owner decisions: `docs/decisions/0003-wave-1.md`.

## Rules
- **HR sets pay and never pays; payroll pays and never sets.** Payroll learns a person's pay only from HR's events
  (`people.employee.hired`, `people.pay_rate.approved`, `people.timesheet.approved`, `people.absence.approved`, ...)
  and never reads an HR table.
- **Synthetic data only.** Releasing a pay run refuses outside a demo organization until the CFO office turns on
  `payroll_release_enabled` (G1).
- **Full numbers are sealed.** A Social Security, bank account or routing number is kept only in `locked_numbers`, sealed, and leaves only in a file
  made for the bank or an agency (docs/design/full-numbers.md). Off for real districts. Screens, logs, seeds and tests show the last four or a made-up number.
- **A salary is paid as often as HR divided it.** HR's pay rate says how often its calendar pays (0324). A person is not
  put in a pay group on another schedule, and a run stops for anyone already in one.
- **The last check is what was earned less what was paid** (0324). HR counts the days worked through the last day; Payroll
  takes off the regular checks it released on that contract. Overpayment is shown, never taken back. If Payroll did not
  release the earlier checks, the run stops until what the old system paid is entered with the year-to-date balances,
  code `CONTRACT_PAID`. Unused leave is not paid out: that is the district's own policy.
- No one approves their own work; whoever created a person's record cannot release the first run that pays them.
- Tax and TRS rates are the official ones, loaded by migration (0257) from the IRS, SSA and TRS of Texas, each with its
  source in `payroll_rate_sources` and on the screen. A period with no published rate blocks the run and says so.
- **A W-4 is kept as written** (0860). `file_w4` is the only way in: the employee signs their own, Payroll or Human Resources types in a paper one, or an
  IRS letter sets it. The newest one in effect is used; the older ones stay. None on file means Single with no other entries.
- **Orders are taken within the law's limits** (0861): support, tax levy, bankruptcy, student loan, other. The check says how each amount was worked out.
  An order never stops a run by being there; one that lacks what its rule needs does. A person can end one, and one with a balance ends when it is paid.
- **Medicare has its own answer for every deduction code** (0863), so a 403(b) lowers income tax wages and not Medicare wages.
- Each rule, its source and what counsel has to settle: `docs/counsel/payroll-and-new-hires.md`. In a real district W-4s, orders and W-2 copies stay off until
  K12 Stack opens the lock on full numbers and the district turns on its own setting.

## Data (0149; design note `docs/design/payroll.md`)
`pay_groups`, `payroll_people` (pay facts from HR's events, each with its trace), `pay_hours`, `pay_docks`,
`earning_codes`, `deduction_codes`, `person_deductions`, `tax_elections`, `deposit_elections` (bank name and last four),
`withholding_orders`, `pay_runs`, `pay_run_lines`, `pay_run_exceptions`, `pay_adjustments`, `paychecks`,
`payroll_liabilities`, `payroll_register_lines`, `payroll_ytd_opening`, `payroll_cutover`, `payroll_remittances`, `w2_copies`. Global, loaded only by
migration: `tax_tables`, `trs_rates`, `payroll_order_limits` and `payroll_rate_sources` (each rate's publisher, document, dates and checks).

## Events
Listens for HR's hire, pay rate, timesheet, extra pay (which carries a substitute's confirmed days too), pay split, absence,
suspension, separation and final pay events, and the Employee Stack's
`employee.withholding.submitted` and `employee.deposit.submitted`, and Finance's `finance.payment.released` and `.voided` (what was withheld is paid when its bill is). Publishes `payroll.run.released` (finance posts it),
`payroll.check.voided` (finance reverses it), `payroll.stub.issued` (the Employee Stack files it),
`payroll.owed.sent` and `payroll.owed.taken_back` (Finance makes or holds the bill), and `payroll.cutover.signed`.

## Screens
Business and Finance › Payroll, Pay runs, Payroll setup (`app/pages/money-payroll.js`).
- Payroll: what must be true before money moves; one-time adjustments, entered and approved.
- Pay runs: draft, submit, approve, release; paychecks, with void and reissue; totals for a period. A run whose hours, rates or
  splits changed after it was built can't be approved or released: send it back to draft and build it again.
- Payroll setup: pay groups; what each code does to income tax, Social Security and Medicare, TRS, withholding orders and the W-2, with a starter list to accept;
  for one person, TRS membership, deductions, bank and tax numbers, the W-4 and withholding orders (`app/payroll-law.js`).
- What payroll owes to others, on Pay runs: each payee and due day. Send to Accounts Payable makes a bill someone there approves; nothing is paid by itself.
- Compare with the old system (`#/business_office/payroll?compare=1`): each person and line that differs from the register loaded on Import, the chief's
  signature, and the chief's button that turns real pay on. It stays off until a run matches with no difference and is signed.
- W-2 tab of Bank and tax files: give each employee their figures. My HR, on the website and the phone, shows and prints a person's own, last four digits only.
The phone views Payroll; every money step is on the website.

## Demo
`supabase/seed/demo_payroll.sql` adds three logins to the Business and Finance Stack, because no one approves their
own work: **Payroll Specialist** (drafts and submits), **Payroll Manager** (approves, releases, approves adjustments)
and **Director of Payroll** (the second approver: voids a paycheck the Manager released). It uses the same
official rates as any district, sets the demo district's own code flags and Social Security setting, leaves the hourly
group's TRS membership unknown on purpose, and leaves one run submitted and one adjustment pending. Two people have a made-up W-4 and one a made-up support order.

## Settings
Category `Payroll`: `payroll_release_enabled` (CFO office, off), `payroll_variance_percent` (Payroll), 
`payroll_social_security` (CFO office, unknown until set), `payroll_w4_rules` and `payroll_order_rules` (CFO office, off; they do nothing in a real district until the lock opens).

## Tests
`stacks/payroll/tests/`. Run: `core/tests/run.sh stacks/payroll/tests/*.sql`.

## Without Human Resource (0524)
People and pay load from a sheet and wait for a second person (`payroll_people_waiting`, `decide_payroll_people`; the rule is
`payroll.people.approve`, Manager and above). Whoever sent the file can't release the first check of anyone in it. Approved hours from another time
clock load one row a week. Both sheets close when Human Resource is turned on. No column holds a Social Security or bank account number.
`tests/payroll_alone_demo.test.sql`.
