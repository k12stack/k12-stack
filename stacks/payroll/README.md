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

## Data
Not built yet: PY-01 onward add `pay_groups`, `payroll_people`, elections, codes, runs and lines.

## Events
Listens for HR's events (PY-01). Publishes `payroll.run.released`, `payroll.stub.issued`, `payroll.cutover.signed`.

## Settings
Category `Payroll` (PY-01): `payroll_release_enabled`, `payroll_variance_percent`.

## Tests
`stacks/payroll/tests/`. Run: `core/tests/run.sh stacks/payroll/tests/*.sql`.
