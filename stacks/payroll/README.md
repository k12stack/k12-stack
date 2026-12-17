# Payroll

Module `payroll` in the Business and Finance Stack, department **Payroll** (0142). Work order
`docs/work-orders/2026-12-03-money-and-people-loop.md`, Phase D. Owner decisions: `docs/decisions/0003-wave-1.md`.

## Rules
- **HR sets pay and never pays; payroll pays and never sets.** Payroll learns a person's pay only from HR's events
  (`people.employee.hired`, `people.pay_rate.approved`, `people.timesheet.approved`, `people.absence.approved`, ...)
  and never reads an HR table.
- **Synthetic data only.** Releasing a pay run refuses outside a demo organization until the CFO office turns on
  `payroll_release_enabled` (G1).
- **Last four only.** No full Social Security, bank account or routing number in any table, seed, test, log, file or
  screen (G4).
- No one approves their own work; whoever created a person's record cannot release the first run that pays them.
- Tax tables, TRS rates and withholding-order limits come only from supplied source files (P-01 to P-07). Without
  them the screen says "Pause and confirm" and the run cannot be approved.
- **Practice figures are not law.** A demo or sandbox district carries made-up tax and TRS rows marked `sample`
  (0254), so a run can be walked from draft to release. A real district never reads them, and every screen that shows
  a number figured from them says so.

## Data (0149; design note `docs/design/payroll.md`)
`pay_groups`, `payroll_people` (pay facts from HR's events, each with its trace), `pay_hours`, `pay_docks`,
`earning_codes`, `deduction_codes`, `person_deductions`, `tax_elections`, `deposit_elections` (bank name and last four),
`withholding_orders`, `pay_runs`, `pay_run_lines`, `pay_run_exceptions`, `pay_adjustments`, `paychecks`,
`payroll_liabilities`, `payroll_register_lines`, `payroll_ytd_opening`, `payroll_cutover`. Global, and holding no real
row until P-01 and P-03 are supplied: `tax_tables`, `trs_rates`. A row is either real (`verified` set) or a practice
row (`sample`, read only where `practice_district()` is true: an organization of kind demo or sandbox).

## Events
Listens for HR's hire, pay rate, timesheet, absence, suspension and separation events, and the Employee Stack's
`employee.withholding.submitted` and `employee.deposit.submitted`. Publishes `payroll.run.released` (finance posts it),
`payroll.check.voided` (finance reverses it), `payroll.stub.issued` (the Employee Stack files it) and
`payroll.cutover.signed`.

## Screens
Business and Finance › Payroll, Pay runs, Payroll setup (`app/pages/money-payroll.js`).
- Payroll: what must be true before money moves; one-time adjustments, entered and approved.
- Pay runs: draft, submit, approve, release; paychecks, with void and reissue; totals for a period.
- Payroll setup: pay groups and codes; for one person, TRS membership, deductions, the deposit election (bank name
  and last four) and a withholding order.
No screen yet for loading and comparing the old system's register, signing the cut-over or turning releases on
(`docs/backlog.md`, Payroll).

## Demo
`supabase/seed/demo_payroll.sql` adds three logins to the Business and Finance Stack, because no one approves their
own work: **Payroll Specialist** (drafts and submits), **Payroll Manager** (approves, releases, approves adjustments)
and **Director of Payroll** (the second approver: voids a paycheck the Manager released). It loads the made-up
practice rows, sets the demo district's code flags and Social Security setting so nothing waits on P-01 or P-03,
leaves the hourly group's TRS membership unknown on purpose, and leaves one run submitted and one adjustment pending.
Delete the practice rows for a year in the migration that loads that year's real rows.

## Settings
Category `Payroll`: `payroll_release_enabled` (CFO office, off), `payroll_variance_percent` (Payroll), 
`payroll_social_security` (CFO office, unknown until set).

## Tests
`stacks/payroll/tests/`. Run: `core/tests/run.sh stacks/payroll/tests/*.sql`.
