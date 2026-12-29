# Finance
Departments: Accounting, Accounts Payable, Budget. Ported from the prototype's AP queue, payment runs and budget checks.

## Accounts payable
1. **Enter** (AP staff). The duplicate check flags the same vendor and amount, or an invoice number that differs only by letters, dashes or spaces.
2. **Match.** PO invoices need the order received, no sales tax (the district is exempt, Tax Code 151.309), and no more than $50 and 2% off the PO (`settings.ap_match_tolerance`). Non-PO invoices must be in an allowed category (`settings.ap_nonpo_categories`, CH(LOCAL)) and coded to an account.
3. **Resolve exceptions** (Manager+): pay at PO price, accept the variance, clear a suspected duplicate, or hold.
   An order with lines (0379) is matched by `_match_lines`: each line's count and price, or the total against what came in and is not billed yet. `invoice_accounts` holds how the bill divides, and approval, payment, void and year end post each account's part.
4. **Approve** (Manager+, not whoever entered it). At or above $25,000 (`settings.ap_second_approval`) a second, different approver at chief level or above signs.
5. **Payment run.** A Specialist+ builds it from everything ready to pay. Release (Manager+) is refused if the releaser built the run, entered or approved any invoice in it, or created any vendor in it.

Release closes the POs, liquidates their encumbrances and posts the expense.

## Chart of accounts
Accounts are shared `records` of kind `account_code`, and every one carries its state account code in `data.fasrg`
(fund, function, object, the optional sub-object, organization, program intent). A trigger on `records` refuses an
account code that arrives without its segments or with a segment the state does not define, so a seed, a migration
and the importer are all held to the same rule.

- `fasrg_check(data->'fasrg')` validates segment by segment and names the rule behind each refusal.
- `fasrg_class(...)` gives the class from the object code's first digit: asset, liability, fund balance, clearing,
  revenue, expenditure, other resource, other use. This is what the journal will post against.
- `fasrg_code(..., fiscal_year)` formats the full code the way people read it.
- `save_account_code(...)` is the official action: `finance.account.save`, Specialist and above.
- Reference tables `fasrg_funds`, `fasrg_functions`, `fasrg_object_classes`, `fasrg_program_intents` hold the
  state's lists, keyed to the edition in `fasrg_editions` (`settings.fasrg_edition`, currently Version 20).
- Import kind `account_codes` takes the whole code in one column or a column per segment.

Not checked, and the screen says so: the state-defined organization code list, and the Appendix B matrices that
say which segments may be used together. `fasrg_check` always answers `combination_checked: false`.

## General ledger
`journal_entries` and `journal_lines`: real debits and credits. A line carries its own fund, and an entry posts
only when **every fund in it balances on its own**.

- `create_journal_entry(date, description, lines)` writes a draft (`finance.journal.enter`, Specialist and above).
- `post_journal_entry(entry)` posts it (`finance.journal.post`, Manager and above, never the preparer).
- `reverse_journal_entry(entry, reason)` corrects one. A posted entry is never edited or deleted; the reversal
  points at the original and both stay in the ledger.
- `journal_balance(entry)` and `journal_unbalanced(entry)` say whether it balances and, if not, which fund is off.
- `trial_balance`, `trial_balance_check(period)` and `account_activity` are what it adds up to. `account_activity`
  shows the budget subledger beside the general ledger for one account.

Most entries are not keyed by anyone. `posting_rules` holds one row per line a rule posts, so a posting can be
switched off as a data change:

| When this happens | Debit | Credit |
|---|---|---|
| `finance.invoice.approved` | the account the invoice is coded to | that fund's accounts payable |
| `finance.payment.released` | that fund's accounts payable | that fund's cash |
| `finance.goods.accrued` (off until BF-20) | the account the receipt is coded to | that fund's accrued expenditures |

`control_account(kind, fund)` returns a fund's cash, payables or accrual account and opens it if it is missing —
audited, and validated like any other account. The control objects are settings: cash 1110, payables 2110,
accrued expenditures 2210 (TEA FASRG Version 20, Module 1 FAR Appendices, A.4.1 and A.4.2).

Readable by `finance_staff()` only.

### Before a month closes (BF-08, 0111)
- `period_checklist(month)` also counts `bank_accounts_unreconciled`, and gives `payables_out_of_tie` and
  `encumbrance_out_of_tie` as dollar differences.
- `bank_accounts_unreconciled(month)`: accounts cash moved through that month with no signed reconciliation
  covering the month end.
- `period_blockers(month)`: one sentence per thing in the way, from the district's list `settings.month_close_blockers`.
- `close_period` refuses while `period_blockers` returns anything, with the first sentence as the reason.

### Payments (BF-09, 0116)
- `payments`: one per invoice in a released run; method, bank account, number, journal entry, status.
- `payment_numbers`: the next number per bank account. `set_vendor_payment_method(vendor_key, method, remittance_email)`.
- `remittance_for(payment)`; setting `remittance_email` (off by default).
- `void_payment(payment, reason)`: `finance.payment.void`, Manager and above, never whoever released it. Refused
  once the payment has cleared on a signed reconciliation. `reissue_payment(payment)`.
- Event `finance.payment.voided`.

### Year end (BF-20, 0113)
- `year_end_checklist(fiscal_year)`: ended, months still open, drafts, the year before, the closing account.
- `close_fiscal_year(fiscal_year, dry_run default true, note)`: a preview unless `dry_run` is false. Posts one
  entry per fund (source `year_end_close:<fy>`) to `control_account('fund_balance', fund)`. `finance.year.close`,
  Director and above.
- `reopen_fiscal_year(fiscal_year, reason)`: reverses the closing entries; refused while the next year is closed.
- `fiscal_years`: the record of each close. `journal_is_closing(source)`: what activity statements leave out.
- Events: `finance.year.closed`, `finance.year.reopened`. Setting: `fund_balance_control_object` (default 3600).
- Before the close (0114): `open_adjusting_period(fy)`, `create_adjusting_entry(fy, description, lines)`,
  `accrue_received_not_invoiced(fy, dry_run)`, `roll_open_purchase_orders(fy, dry_run)`. Setting
  `year_end_open_po` (`reencumber` or `lapse`). All `finance.year.close` except writing an adjusting entry, which
  is `finance.journal.enter`. Whoever prepared an adjusting entry cannot close that year.

### Recurring entries (BF-08, 0112)
- `journal_templates`: an entry that repeats every month (name, day of month, lines, on or off).
- `save_journal_template(...)`, `set_journal_template_active(id, on)`, `add_journal_template_line(...)` for the
  importer: `finance.journal.enter`, Specialist and above.
- `draft_recurring_entries(month)` drafts each active template that has no entry for the month. It never posts.
- `recurring_not_posted(month)` and the checklist key of the same name: templates with nothing in the books yet.
- Import kind `journal_templates`, one row per line.

### Statements (BF-07, 0110)
- `trial_balance_as_of(date, fund)`: posted debits and credits by account, by each entry's own date.
- `fund_balance_sheet(fund, as_of)`, `fund_operating_statement(fund, from, to)`, `budget_to_actual(fiscal_year, through)`.
- `statement_lines(fund, account_key or 'fn:<function>', from, to)`: the journal lines behind any number.
- `journal_in_books(status)`: what counts. Posted and Reversed do; Draft does not. A reversed entry and its mirror
  both count, which is what leaves nothing. Anything that sums journal lines uses this, never `status = 'Posted'`.
- `fiscal_year_start(fiscal_year)`: the first day of a fiscal year, from the district's start month.

All run as the person asking; finance staff only, through the journal's own row-level security. Screen: Financial
statements. Exhibit names are not claimed (UNVERIFIED — LEGAL REVIEW REQUIRED).

### A closed month (BF-03, 0092)
`period_is_closed(date)`, `period_status(date)` and `period_closed_reason(date)` are the one check and the one
sentence. A **person** posting or reversing into a closed month is refused with "Reopen the month first" and who
closed it. The budget subledger is guarded by a trigger on `ledger`, so one check covers purchasing, accounts
payable and facility rentals.

An **event** is never refused — the invoice was approved, the payment went out, and refusing the posting would
leave the books short a transaction with nobody told. `_post_from_rules` lands it in `first_open_month()` and
writes the reason into the entry's description. If every month from the source date onward is closed, the entry
is written, held as a **Draft**, and the audit log says why.

Year-end adjusting periods (period 13) are BF-20.

## Bank accounts and cash (BF-05, 0093)
A bank account is a shared `record` of kind `bank_account`; `bank_cash_accounts` says which fund cash accounts it
holds. A district pools cash, so the mapping is **many funds to one bank account**, and a cash account belongs to
exactly one bank account (a unique index enforces it).

- `save_bank_account(...)` records one — `finance.bank_account.save`, Director and above, because the board
  selects the depository (Tex. Educ. Code ch. 45, subch. G). An account key that is not a cash account is
  reported back rather than silently linked.
- `cash_by_fund` and `cash_by_bank_account` read the same journal lines two ways. Neither keeps a balance.
- `cash_not_in_a_bank_account()` names cash no bank account claims, which cannot be reconciled.
- Import kind `bank_accounts`.

**The full account and routing numbers are stored nowhere** — no column, no encrypted copy. Only the last four
digits. A trigger refuses anything longer, and refuses an `account_number` or `routing_number` key outright. BF-10
is where bank files would decide a real need.

Depository fields (term, selection method, board date, collateral method, surety bond) **record what the district
did and cite the law behind each**; nothing is enforced and no date is computed from them. Two points are
unverified and say "Pause and confirm": the list of collateral methods, and what is filed with TEA today.


## Bank reconciliation (BF-06, 0094)

Reconciliation by exception: the lines that match themselves collapse to a count, and only what did not match asks for a person.

- `import_bank_statement()` loads the statement the bank already provides (import kind `bank_statement_lines`), then `match_bank_lines()` settles every line it can be sure of.
- `bank_lines.amount` is signed **from the bank's side**: positive is money arriving, negative is money leaving. The ledger's cash line is the mirror, so a bank line of -12,480.00 matches an entry crediting cash 12,480.00.
- `bank_line_candidates()` ranks the likeliest ledger entries for an unmatched line and says in words why each is a candidate. It never chooses between two candidates at the same amount.
- `outstanding_checks()` and `deposits_in_transit()` are derived from posted journal lines, so the adjusted bank balance is arithmetic, not data entry.
- `sign_reconciliation()` refuses while the difference is not nothing or any line is unaccounted for, and refuses whoever released the payments (0094), **banked the money** (0104) **or wrote any receipt in a deposit** the statement covers (0105) unless `bank_rec_small_office` is on — which it then records on the reconciliation, in `released_by`, `deposited_by` and `received_by`. The receipt writer matters most: they are the only person who knows what was actually collected, and `finance.receipt.save` is Clerk-and-above while `finance.bank.reconcile` is Manager, so one manager could otherwise do both legs. The refusal names every hand the person had in it.
- Settings: `bank_match_date_window`, `bank_match_amount_tolerance`, `bank_rec_small_office`.
- Retention is UNVERIFIED — LEGAL REVIEW REQUIRED (V-20).

## Receipts and deposits (BF-21, 0104)

Money coming in. A receipt is one payment arriving; a deposit is the trip to the bank carrying many of them, and
the bank shows it as one credit — so the **deposit** is what posts, as one entry with two lines per receipt, each
fund balancing on its own. Posting each receipt separately would mean nothing in the books ever equalled the bank
line.

- `save_receipt()` writes one (`finance.receipt.save`, Clerk and above in Accounts Payable). `void_receipt()`
  cancels one that has not been banked, with a reason, and the row stays — a voided receipt number is evidence a
  number was issued and cancelled. `finance.receipt.void`, Specialist and above.
- `receipt_account_check()` is the one place that decides what a receipt may be coded to and names what the ledger
  will call it: revenue, an other resource, a refund of an expenditure, money held for someone else, an amount
  already owed, or an unsorted clearing account. It refuses a cash control account (a receipt already debits cash)
  and 3xxx fund balance (that is closing the year, BF-20).
- `open_deposit()` / `add_to_deposit()` / `remove_from_deposit()` build it; `deposit_state()` is what the screen
  reads. `record_deposit()` is the official action (`finance.deposit.record`, Manager and above) and publishes
  `finance.deposit.recorded`, which `finance_on_deposit_recorded` posts from `posting_rules` — so turning receipt
  posting off is a data change.
- It refuses a deposit into a fund this bank account does not hold (BF-05's `bank_cash_accounts`), because that
  cash could never be reconciled against it, and a deposit dated into a closed month, with BF-03's sentence. That
  refusal is deliberately the inverse of BF-03's automatic case: a person is standing here and can be told.
- `undeposited_receipts()` lists money collected and not banked, with how long it has been held against
  `deposit_within_days`. Listed, never refused — the money is already in a drawer.
- A receipt in a recorded deposit cannot be changed, enforced at the table. A correction is a reversing entry.
- **A refund of an expenditure restores the budget** (0105). `refund_effect()` is the arithmetic: a receipt coded
  to a 6xxx account writes a negative `expense` row to `ledger` for the current fiscal year when the deposit
  posts, so `budget_available()` gives the money back and the campus can spend it again. Without that, coding a
  refund there credited the journal and moved no budget, which accomplished nothing. It is **refused** if it would
  drive that account's current-year expense below zero — re-checked at the moment the deposit posts, not only when
  the receipt was written — and **flagged, not refused**, when the receipt falls in a different fiscal year from
  the spending: restoring a closed year's budget is wrong, and the usual treatment of a prior-year refund as
  revenue is **UNVERIFIED — LEGAL REVIEW REQUIRED**, so the district and its auditor decide. Only `expense` rows
  count as spending; a liquidation is the release of an encumbrance, not a reduction of it.
- `stranded_deposits()` totals the cash a closed month is holding out of the ledger, because "reopen the month
  first" one deposit at a time never adds up to a number. `clearing_receipts()` ages money parked in a 4xxx
  account, which is where audit findings come from.
- Settings: `deposit_within_days` (district procedure; **no state rule verified** — Tex. Educ. Code ch. 45 subch. G
  governs the depository contract and bond, not deposit timing).
- Retention: the receipt journal is **GR1025-30c**, FE + 5 years, VERIFIED (13 TAC §7.126). The individual
  cash-receipt document and the deposit slip are **UNVERIFIED — LEGAL REVIEW REQUIRED**.

## Capital assets: depreciation and one asset list (0369)
- `asset_classes` is the district's own list: code, useful life, salvage percent, two accounts in one fund, and where the life comes from. It ships **empty**; K12 Stack supplies no lives (V-10 is
  not supplied). The finance chief saves a class; a class or an asset already in an entry keeps its life.
- `depreciation_schedule(year)` is straight line by month, or half a year in the first (`depreciation_first_year`), and adds up to the cent. `propose_depreciation(year)` drafts one entry for a
  finished year; someone else posts it. A reversed entry frees the year.
- `asset_find(words)` searches Finance's register, Technology's devices and network gear, and Maintenance's equipment. It never says who a device is assigned to, which can be a student.
  `asset_mismatches()` lists what doesn't agree; `link_asset_record` and `settle_asset_mismatch` record a person's answer. No other stack's record is changed.

## Old checks (0370)
- `old_checks()` lists vendor and payroll checks older than `old_check_days` and not seen on a bank statement. `note_old_check` keeps what was done. Accounts Payable sees vendor checks and Payroll
  sees paychecks; whoever released a check doesn't say it was cashed. Voiding and reissuing stay on Payment runs and Pay runs.
- `unclaimed_property_draft()` is empty until the district enters months its counsel confirmed. **UNVERIFIED — LEGAL REVIEW REQUIRED**: no period of the Texas Property Code was read.

## Budget
`budget_lines` per account and fiscal year (July 1 start, `settings.fiscal_year_start_month`). `ledger` holds encumbrances, liquidations and expenses. `budget_available(account)` = budget − expenses − open encumbrances.

### Next year's budget (0127 to 0129, 0840)
- A version (`budget_versions`) has one line for each account. The line keeps where it started, the ask (`save_budget_request`), finance's
  recommendation (`recommend_budget_line`) and the decision (`decide_budget_lines`, `finance.budget.decide`, Director and above), each with
  who and when. `amount` is the figure the budget adds up. Only a decision, a raise or the positions move it, and nobody decides a line they
  asked for or recommended.
- **Positions.** `look_at_positions_in_budget` shows every line before and after; `put_positions_in_budget` accepts exactly that (it carries
  the mark of what was shown). Filled and vacant positions come from Human Resources, and a position finance proposed counts once
  someone else approves it. Pay takes the place of what a line carried over from this year unless Finance says to add beside it or leave the
  line alone; a line whose pay is not all known is left alone. `budget_position_lines` keeps what went in, so pressing it again moves only the
  difference. `take_positions_out_of_budget` puts the lines back.
- **Benefits.** The look asks Human Resources (`finance.position_costs.asked`) and the answer (`people.position_costs.sent`) carries totals by
  account, the average for one full-time person and the plans' names. No one's name and no one's choice. With Human Resources off, the
  district's own percent is used. Benefits and retirement go on the 6141 to 6149 account beside the pay (same fund, function and
  organization), or the one Finance names.

### The budget book, the public page and the Board's page (0841)
- **Budget book** (website and phone, view only on the phone): written from the live version by fund, function, kind of cost, campus or
  department and positions, beside the year before. It prints (`app/budget-book.js`) and downloads as an .xlsx with a sheet for each
  part (`saveBook` in `app/sheet.js`). The adopted budget downloads the same way; the sealed text copy is still there for its fingerprint.
- **Public page** (`#/d/<district>/budget`, `public_budget`; the phone's District pages through `public_board_screen`): off until the finance
  chief publishes (`publish_budget_book`) a proposed or adopted budget. It shows a sealed copy, never the live figures.
- The book is not the summary Tex. Educ. Code § 44.0041 asks for. Its categories and wording are for counsel: UNVERIFIED — LEGAL REVIEW REQUIRED.
- **Monthly picture**: one page for the Board, on the screen and to print: spent and on order against the budget, by month, function and
  fund, the same time last year, money in, and cash.

## Events
| Publishes | When |
|---|---|
| `finance.invoice.received` | An invoice is entered (traces to its PO) |
| `finance.invoice.matched` | It passed the match or an exception was resolved |
| `finance.payment.released` | A payment run was released |
| `finance.invoice.approved` | An invoice reached Ready to pay (the general ledger posts from it) |
| `finance.deposit.recorded` | Money reached the bank (the general ledger posts the deposit from it) |
| `finance.grant.saved` | An award was saved. Planning and Funding keeps its grant record in step (0357) |

| Listens for | Handler |
|---|---|
| `procurement.po.released` | `finance_on_po_released`: encumbers the PO |
| `procurement.goods.received` | `finance_on_goods_received`: re-runs the match for invoices waiting on that PO |
| `federal_programs.grant.saved` | `finance_on_program_grant`: keeps the grant record in `grant_program_records`, so the award is set up from it |

## Grants (0137, 0357)
What an award has spent is the entries in the books in its fund (`_grant_costs`): a reversal takes its entry off once, on that entry's day, and
the year-end closing entry is left out. When two awards of one fund cover the same day, the award year digit on the account (or local option
code 1) says whose the cost is (`_award_for`). When nothing does, the cost is counted on neither and both worksheets show it. UNVERIFIED: that
the state means the digit for a grant's award year. Tests: `stacks/finance/tests/grants.test.sql`, `core/tests/grants_plans_demo.test.sql`.

## Switching over (UX-09, MG-01 to MG-03, 0141)
- **Guided setup.** `finance_setup_checklist()` reads what is already loaded and shows eight steps on the Overview until all are done: accounts, vendors, this year's budget, bank accounts linked to cash, the board threshold with its board action, approvers, **the district's own investment policy**, and the opening balances. Each says what it unlocks. It adds no settings.
- **Import from the current system** with this stack's templates only (no other system's export has been supplied). Open purchase orders are issued and encumbered this year. Open invoices arrive on hold and post nothing (their liability is in the opening balance); a second person confirms each before it can be paid. Opening balances build one draft entry per fund (source `opening_balance`); a second person posts it, and a fund that does not balance is refused. Opening cash is the bank reconciliation's starting book balance, never a deposit in transit. History summaries keep earlier years' budget and actual and never post.
- **Parallel run.** The old system's trial balance for a month (and budget, if given); `parallel_run_diff(month)` lists each account that differs, with the month's entries behind it.
- **Cut-over checklist.** Freeze, final import, tie-out (no differences for the last month), sign-off by the chief over finance. Signing files the checklist as a sealed document.

## Forecast, cash flow and similar districts (0452 to 0455)
Described once by the server (`shared_screen`, 0450). Accounting drafts on the website, the finance chief shares, and the copy the Board
sees needs a second person. The phone shows all three to read.
- **Forecast:** up to five years from a budget version and closed years. Every assumption has a value, a source and who entered it; one left
  out is held flat, and the screen says so. K12 Stack supplies no rate and does not work out state aid: the district enters the totals.
- **The first year with a gap** leaves out one-time money. Students by year come from Student Records by event, as district totals.
- **Cash flow:** each month from past years' shape, payroll dates, debt dates and entered state payments. Actuals replace the plan as they come.
- **Similar districts:** the district loads the State's published files itself (`peer_districts`, `peer_money`). Budget and actual are never
  mixed; the middle district is the median.

Tests: `core/tests/forecast_screens_demo.test.sql`.

## Settling a bill that didn't match (0783)
Accepting a price difference (`accept_variance`) and releasing a possible duplicate (`not_duplicate`) are refused without the person's
own reason, on the website and the phone. The reason stays on the bill after the match runs again, and in the audit log.
Tests: `stacks/finance/tests/plain_reasons.test.sql`.

## Not yet ported
Payroll (its own work order), the state budget and actual files (BF-29, BF-30, needing V-01), the AFR data feed (V-02) and the financial rating worksheet (BF-32, V-13). Lease amortization waits for V-10. Depreciation is built (0369), but the accountant confirms its lives and accounts, because the FASRG capital asset section isn't supplied. See `docs/backlog.md`.

## Client
`stacks/finance/index.js`. Tests: `stacks/finance/tests/finance.test.sql`, `stacks/finance/tests/chart-of-accounts.test.sql`, `stacks/finance/tests/journal.test.sql`, `stacks/finance/tests/closed-period.test.sql`, `stacks/finance/tests/bank-accounts.test.sql`, `stacks/finance/tests/bank-reconciliation.test.sql`, `stacks/finance/tests/receipts-deposits.test.sql`, `stacks/finance/tests/switching-over.test.sql`, `stacks/finance/tests/assets_and_old_checks_demo.test.sql`.
