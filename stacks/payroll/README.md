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
  Withholding-order limits still come only from a supplied source file (P-06).

## Data (0149; design note `docs/design/payroll.md`)
`pay_groups`, `payroll_people` (pay facts from HR's events, each with its trace), `pay_hours`, `pay_docks`,
`earning_codes`, `deduction_codes`, `person_deductions`, `tax_elections`, `deposit_elections` (bank name and last four),
`withholding_orders`, `pay_runs`, `pay_run_lines`, `pay_run_exceptions`, `pay_adjustments`, `paychecks`,
`payroll_liabilities`, `payroll_register_lines`, `payroll_ytd_opening`, `payroll_cutover`. Global, loaded only by
migration: `tax_tables`, `trs_rates` and `payroll_rate_sources` (each rate's publisher, document, dates and checks).

## Events
Listens for HR's hire, pay rate, timesheet, extra pay (which carries a substitute's confirmed days too), pay split, absence,
suspension, separation and final pay events, and the Employee Stack's
`employee.withholding.submitted` and `employee.deposit.submitted`. Publishes `payroll.run.released` (finance posts it),
`payroll.check.voided` (finance reverses it), `payroll.stub.issued` (the Employee Stack files it) and
`payroll.cutover.signed`.

## Screens
Business and Finance › Payroll, Pay runs, Payroll setup (`app/pages/money-payroll.js`).
- Payroll: what must be true before money moves; one-time adjustments, entered and approved.
- Pay runs: draft, submit, approve, release; paychecks, with void and reissue; totals for a period. A run whose hours, rates or
  splits changed after it was built can't be approved or released: send it back to draft and build it again.
- Payroll setup: pay groups and codes; for one person, TRS membership, deductions, the deposit election (bank name
  and last four) and a withholding order.
No screen yet for loading and comparing the old system's register, signing the cut-over or turning releases on
(`docs/backlog.md`, Payroll).

## Demo
`supabase/seed/demo_payroll.sql` adds three logins to the Business and Finance Stack, because no one approves their
own work: **Payroll Specialist** (drafts and submits), **Payroll Manager** (approves, releases, approves adjustments)
and **Director of Payroll** (the second approver: voids a paycheck the Manager released). It uses the same
official rates as any district, sets the demo district's own code flags and Social Security setting, leaves the hourly
group's TRS membership unknown on purpose, and leaves one run submitted and one adjustment pending.

## Settings
Category `Payroll`: `payroll_release_enabled` (CFO office, off), `payroll_variance_percent` (Payroll), 
`payroll_social_security` (CFO office, unknown until set).

## Tests
`stacks/payroll/tests/`. Run: `core/tests/run.sh stacks/payroll/tests/*.sql`.

## Without Human Resource (0524)
People and pay load from a sheet and wait for a second person (`payroll_people_waiting`, `decide_payroll_people`; the rule is
`payroll.people.approve`, Manager and above). Whoever sent the file can't release the first check of anyone in it. Approved hours from another time
clock load one row a week. Both sheets close when Human Resource is turned on. No column holds a Social Security or bank account number.
`tests/payroll_alone_demo.test.sql`.
