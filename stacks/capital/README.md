# Capital Projects
Departments: Construction and Capital Projects, bond program accounting. Phase 1 of the Kahua replacement plan (see the "Capital Projects Stack: Kahua Review and Build Plan" doc).

## Phase 1: what's here
| Part | Rule |
|---|---|
| Programs | A bond election or capital fund, with the board action behind it (Director) |
| Funding sources | Each proposition or grant with its authorized amount and purpose. Bond sales are recorded per series and can't exceed the authorization |
| Projects | Campus, delivery method from Gov't Code 2269 (plus competitive bidding and cooperatives, TEC 44.031), phase, PM, target completion |
| Budgets | By cost code and funding source. A source can't be budgeted past its authorization; a line can't drop below its commitments; every change has a reason and an entry in `budget_changes` |
| Transfers | Between lines of one project and one funding source (proposition money stays with its purpose), only from uncommitted money; recorded as a pair that nets to zero |
| Commitments | A board-approved contract allocated to a line (Director; never past the contract's board amount or the line's budget), or a PO from a project requisition (`submit_capital_requisition` checks the line, then the normal requisition checks run) |
| Actuals | When Finance releases a payment run, paid invoices on project POs post to their line |

`project_cost_summary` (budget, committed, spent, uncommitted per line) and `program_summary` (authorized, sold, budgeted, committed, spent per source) roll it up. Every figure clicks through to its rows.

## Hand-offs
| Listens for | Handler |
|---|---|
| `procurement.po.released` | `capital_on_po_released`: a project PO becomes a commitment |
| `finance.payment.released` | `capital_on_payment_released`: paid project invoices become actuals |

Publishes `capital.project.created`, `capital.budget.set`, `capital.budget.transferred`, `capital.commitment.made`, `capital.bonds.sold`.

## Phase 2: construction cost control and field records (`0010_capital_phase2.sql`)
| Part | Rule |
|---|---|
| Construction contracts | A Purchasing contract set up on a project with its original price, retainage and SBE goal. Retainage is capped by Gov't Code 2252.032: 10% under $5 million, 5% at $5 million or more (contracts under $400,000 are exempt from the statute but still capped at 10%) |
| Schedule of values | Lines that must add up to the contract; fixed once billing starts (change orders add lines) |
| Change orders | Entered by Construction staff, approved by the director (Superintendent's designee) when the project stays within its Board-approved budget; approval moves money from contingency, then other lines, as recorded budget adjustments. A change order that raises the project budget needs the Board's action recorded first (the district's CV(LOCAL) policy). Tex. Educ. Code 44.0411(d): on a $1 million+ contract, change orders can't add more than 25% of the original price; a smaller contract pushed past $1 million can then add at most 25% of its original price. Deducts are credited on the next pay application |
| Pay applications | Entered from the contractor's application, certified by another Construction manager, approved by a director who did neither. No line bills past its scheduled value; retainage is held at the contract rate on work and stored materials. Approval creates an Accounts Payable invoice with its prompt-payment date (Gov't Code 2251.021, setting `prompt_pay_days`); AP approves and pays it like any invoice; paying it posts spending by cost code |
| Retainage and closeout | Released at substantial completion or after final acceptance; final acceptance by the Superintendent's designee before final payment (CV(LOCAL)); the screens flag retainage still held after acceptance (2252.032(e)-(f)) |
| RFIs and submittals | Ball in court, due dates, cost and schedule impact; submittal revisions |
| Board report | `board_report_items`: change orders and budget adjustments by month, for the monthly information report CV(LOCAL) requires |
| Public bond dashboard | `public_bond_dashboard(district)`: totals by proposition and project, no names; anyone can open it at `#/public/<district>` once that district's `public_bond_dashboard` setting is on (0352). A named district shows its own page or nothing |

## Next phases
3. Field and documents: daily reports, document versions and snapshots, punch list, contractor portal.
4. Reporting and closeout: cashflow forecast, HUB/SBE sub payments, capital planning from FCI, bid packages, asset handover to Facilities.
## Client and tests
`stacks/capital/index.js`. Tests: `stacks/capital/tests/capital.test.sql` and `capital2.test.sql`.
