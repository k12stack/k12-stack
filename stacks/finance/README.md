# Finance
Departments: Accounting, Accounts Payable, Budget. Ported from the prototype's AP queue, payment runs and budget checks.

## Accounts payable
1. **Enter** (AP staff). The duplicate check flags the same vendor and amount, or an invoice number that differs only by letters, dashes or spaces.
2. **Match.** PO invoices need the order received, no sales tax (the district is exempt, Tax Code 151.309), and no more than $50 and 2% off the PO (`settings.ap_match_tolerance`). Non-PO invoices must be in an allowed category (`settings.ap_nonpo_categories`, CH(LOCAL)) and coded to an account.
3. **Resolve exceptions** (Manager+): pay at PO price, accept the variance, clear a suspected duplicate, or hold.
4. **Approve** (Manager+, not whoever entered it). At or above $25,000 (`settings.ap_second_approval`) a second, different approver at chief level or above signs.
5. **Payment run.** A Specialist+ builds it from everything ready to pay. Release (Manager+) is refused if the releaser built the run, entered or approved any invoice in it, or created any vendor in it.

Release closes the POs, liquidates their encumbrances and posts the expense.

## Budget
`budget_lines` per account and fiscal year (July 1 start, `settings.fiscal_year_start_month`). `ledger` holds encumbrances, liquidations and expenses. `budget_available(account)` = budget − expenses − open encumbrances.

## Events
| Publishes | When |
|---|---|
| `finance.invoice.received` | An invoice is entered (traces to its PO) |
| `finance.invoice.matched` | It passed the match or an exception was resolved |
| `finance.payment.released` | A payment run was released |

| Listens for | Handler |
|---|---|
| `procurement.po.released` | `finance_on_po_released`: encumbers the PO |
| `procurement.goods.received` | `finance_on_goods_received`: re-runs the match for invoices waiting on that PO |

## Not yet ported
Payroll, TRS, benefits, cash and investments, debt, forecast, GASB, FIRST, and the energy utility-bill audit come in later step 3 pull requests.

## Client
`stacks/finance/index.js`. Tests: `stacks/finance/tests/finance.test.sql`.
