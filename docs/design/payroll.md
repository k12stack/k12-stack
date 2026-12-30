# Payroll (Wave 1, Phase D)

Migration 0149. Work order `docs/work-orders/2026-12-03-money-and-people-loop.md`, PY-01 to PY-11. Owner decisions
`docs/decisions/0003-wave-1.md` (G1 synthetic only, G4 last four only, until 0606: full numbers are kept sealed, docs/design/full-numbers.md).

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
| SUPPORT, BANKRUPT, LEVY, STULOAN, ORDER | `withholding_orders` in effect, ranked and capped by `payroll_order_limits`, figured last (0861) |
| FIT, SS, MED, TRS, TRS_CARE | Only from `tax_tables` and `trs_rates`, the official rates 0257 loads, each tied to a row of `payroll_rate_sources` |

Blocking exceptions (the run cannot be approved): federal tables not loaded, FICA tables not loaded or the district has
not said whether it takes part in Social Security, TRS rates not loaded, a code whose tax or TRS meaning is unset, an
order that lacks what its rule needs, no rate, no account, negative net. Review exceptions: new this run, final check, change over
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

## Official rates and their sources (0257)
There are no practice rates. Migration 0257 loads the official rates for every district alike, and each rate row's
`source_id` points to a row of `payroll_rate_sources`: publisher, document and edition, address, where in it, effective
dates, the second official page it was confirmed on, the day it was checked, the next check and who checks (the
Director of Payroll). A row marked `not_published` (TRS 2027-28 today) blocks a run in that period with a message that
says so. The Payroll screen shows the table under "Where the rates come from".

- **Federal income tax:** Publication 15-T (2026 and 2027), Worksheet 1A, the Annual Percentage Method tables
  (`calc_federal_withholding(wage, year, frequency, W-4)`). A 2020-or-later W-4 and a 2019-or-earlier one are both
  read; no W-4 is Single with no entries (a review line, not a block). An unreadable W-4 blocks.
- **Social Security and Medicare:** Publication 15 and SSA's wage base (`calc_fica`). Social Security only where the
  district takes part, capped at the year's base with year-to-date counted from released runs and opening balances.
  Medicare always (SSA: mandatory for anyone hired after March 1986), with Additional Medicare over $200,000.
- **TRS:** member 8.25% (pre-tax for income tax, not for Medicare), TRS-Care 0.65% (after tax), and the district's
  2% and 0.75%. Not figured, and listed on every run: the statutory minimum, a new member's first 90 days, federal and
  private grant pay, retiree surcharges.
- **Texas:** no state income tax (Texas.gov; Texas Legislative Council).
- **TEA** sets none of these.

How to update them each year: `docs/knowledge-base/business-finance-sources/payroll-rates-update.md`.

## Money and records
- Release issues numbered checks (`payment_numbers`), publishes `payroll.run.released`, and Finance posts one entry:
  debit each position's account for pay and the district's share; credit cash for net pay and payables for everything
  withheld or owed. It follows the closed-month rule of every automatic entry.
- `payroll.stub.issued` → the Employee Stack writes `pay_stubs` and sends the required `payroll.pay_stub` notice.
- A void reverses the paycheck's lines, marks the stub void, closes its liabilities, and puts its hours, docks and
  adjustments back to waiting. `reissue_paycheck` drafts an off-cycle run for that person alone. It pays the regular check
  the voided one held, at the amount of the contract it belonged to, and uses up none of a newer contract's checks.
- Nobody is paid twice (0612). A payday has one regular run. A run remembers when it was built (`built_at`), and isn't
  released if anyone on it was paid by another run, or had a check voided, since then. An off-cycle run for a group pays
  only what was approved and is waiting; it gives nobody a regular check and takes no set-amount deduction.
- What was already sent for a check that is then voided is a credit with that payee (`payroll_liabilities.credit_of`), and
  comes off the next payment recorded for them.
- Back pay keeps what it covers, check by check (`pay_adjustments.back_pay_covers`), so a second change to a rate adds only
  the rest. When a rate changes during the year, HR's checks pay the days from then on; what the earlier pay had earned and
  not paid is listed on Back pay, and a second person approves it. `payroll_past_pay` keeps the pay that was replaced.
- No full Social Security, bank or routing number is stored anywhere. A W-4 arriving by event is stripped of any
  identifier. Every W-4, by event, on paper or from an IRS letter, goes through `file_w4` (0860), which refuses any field that is not on the form.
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

## Wages, benefits and the 1095-C (0615 to 0618)
- `wage_report` reads released paychecks for a quarter; `make_wage_file` writes the State's file through `_file_stop` (0613).
- Accepted benefits arrive as the event `people.benefits.accepted`, with each person's whole timeline: what they have, from when, until when.
  Payroll keeps the newest one (`benefit_pay_plans`) and `_benefit_deductions` writes all of a person's benefit deductions again from it. So the
  order events arrive in, or running one twice, changes nothing. A new pay group writes them again from the day after the last released check.
- Someone who leaves is the same event with an earlier end, from a trigger on `hr_employees`. A run with no pay for someone takes no benefits.
- Checks already paid at another amount wait as one benefit deduction note for each person and code, less what Payroll settled before.
- `health_form_file` reads the forms HR finished; `make_1095c_file` makes one file for the district's filing service.
