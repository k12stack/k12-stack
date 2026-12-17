# Payroll (Wave 1, Phase D)

Migration 0149. Work order `docs/work-orders/2026-12-03-money-and-people-loop.md`, PY-01 to PY-11. Owner decisions
`docs/decisions/0003-wave-1.md` (G1 synthetic only, G4 last four only).

## The one rule
**HR sets pay and never pays; Payroll pays and never sets.** Payroll's only inputs about a person are HR's events
(hire, pay rate, timesheet approved or reopened, absence approved or cancelled, suspension docked or rescinded,
separation) and the Employee Stack's form events. Each fact keeps the `trace` of the event that set it. Payroll never
reads an HR table; the test checks the function bodies. A district that turns Payroll on later runs
`_payroll_catch_up()`, which replays HR's events in order.

## A run
`draft_pay_run(group, pay date)` builds lines and exceptions. Rebuilding gives the same answer from the same inputs.

| Line | From |
|---|---|
| REG (salaried) | HR's check amount; check *n* of the number HR approved; the last carries HR's last-check amount |
| REG, OT (hourly) | Approved weeks not yet paid, at HR's rates |
| DOCK | Approved unpaid absences and suspensions, at HR's daily rate |
| ADJ | One-time adjustments, entered by one person and approved by another |
| Deductions | `person_deductions`, stopped at the yearly limit (counting year-to-date brought over from the old system) |
| FIT, SS, MED, TRS | Only from `tax_tables` and `trs_rates`. **Both are empty.** |

Blocking exceptions (the run cannot be approved): federal tables not loaded, FICA tables not loaded or the district has
not said whether it takes part in Social Security, TRS rates not loaded, a code whose tax or TRS meaning is unset, an
order on file, no rate, no account, negative net. Review exceptions: new this run, final check, change over
`payroll_variance_percent`, held hours.

## Who does what
| Step | Who | Never |
|---|---|---|
| Draft, submit | Payroll Specialist+ | — |
| Approve | Payroll Manager+ | the drafter |
| Release (MONEY) | Payroll Manager+ | the drafter; whoever hired someone the run pays for the first time |
| Void | Payroll Manager+ | whoever released the run |
| Sign cut-over, turn releases on | the chief over Payroll (from the org chart) | anyone else |

Release outside a demo organization refuses until `payroll_release_enabled` is on, and that can only be turned on after
a parallel run with zero differences is signed (`compare_pay_run`, `sign_payroll_cutover`).

## Practice figures (0257)
`tax_tables` and `trs_rates` have a `sample` column. A real row has `verified` set and `sample` false; a practice row
is the reverse, and a check on each table allows nothing else. The read policy shows a practice row only where
`practice_district()` is true (the signed-in organization is a demo or a sandbox), and the build functions read the
tables as the app role, so a real district's run never sees one and still says Pause and confirm. The demo seed loads
the practice rows with source `DEMO` and the reference "made-up practice figures, not law"; that text is on every line
figured from them, and the screens add a Practice figures notice. No migration loads a rate.

## Money and records
- Release issues numbered checks (`payment_numbers`), publishes `payroll.run.released`, and Finance posts one entry:
  debit each position's account for pay and the district's share; credit cash for net pay and payables for everything
  withheld or owed. It follows the closed-month rule of every automatic entry.
- `payroll.stub.issued` → the Employee Stack writes `pay_stubs` and sends the required `payroll.pay_stub` notice.
- A void reverses the paycheck's lines, marks the stub void, closes its liabilities, and puts its hours, docks and
  adjustments back to waiting. `reissue_paycheck` drafts an off-cycle run for that person alone.
- No full Social Security, bank or routing number is stored anywhere. A W-4 arriving by event is stripped of any
  identifier; a paper W-4 is refused ("Pause and confirm") until P-01 is supplied.
- Pay runs, lines, paychecks, liabilities, elections and orders carry the legal hold guard. Their retention period is
  not set here. UNVERIFIED — LEGAL REVIEW REQUIRED.

## Deviations from the work order
- No Social Security participation setting existed to reuse; `payroll_social_security` (CFO office, default unknown)
  was added, and while it is unknown FICA is blocked.
- `employee.w4.submitted` is `employee.withholding.submitted`: event names allow no digits.
- Payroll records TRS membership itself (`set_trs_membership`) until HR sends it; backlogged on the HR side.
- Liabilities are tracked in `payroll_liabilities`, not opened as Accounts Payable invoices; backlogged.
- `compare_pay_run(p_run)` compares with the register loaded for the run's pay date (import kind `payroll_register`)
  rather than taking the register as an argument.

## Not built (waits for a source file)
P-01 federal tables and worked examples; P-03 TRS rates and layout; P-04, P-05 period report layouts; P-06 order
limits; P-07 another system's register layout; V-19 the bank's direct deposit file. See `docs/backlog.md`, Payroll.
