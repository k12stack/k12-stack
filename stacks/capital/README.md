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
| Files (0783) | On a question, a submittal and a pay application, from the contractor and from staff (`project_files`; `project_paper_files()` for the website, `files` in each row for the phone). A submittal the contractor sends is a to-do for the project manager until it is reviewed |
| Board report | `board_report_items`: change orders and budget adjustments by month, for the monthly information report CV(LOCAL) requires |
| Public bond dashboard | `public_bond_dashboard(district)`: totals by proposition and project, no names; anyone can open it at `#/public/<district>` once that district's `public_bond_dashboard` setting is on (0352). A named district shows its own page or nothing |

A change order may add days and no money (0783): approving it moves no budget and adds no line to bill against. The 25 percent tag (`change_pct`,
`cap_applies`) counts as `co_cap_problem` does: from $1 million, approved changes less deducts; under it, only what came after the change order
that crossed $1 million.

## Notices between Construction and contractors (0806)
| When | Who is told |
|---|---|
| A question is answered (or its answer changes), or closed with none; a submittal is reviewed; a pay application is returned or approved | The person at the firm who sent it, by email. When their access has ended, or staff entered it, everyone at the firm who can sign in to that contract |
| A change order is approved or rejected | Everyone at the firm who can sign in to that contract |
| A contractor sends a question, a submittal or a pay application | The project's manager (`capital.contractor_sent`), by their own choices; with none named, whoever may certify |

Nothing goes where contractor sign-in is off. `contractor_notices` keeps one row a person, so nothing goes twice; staff read the newest on each
record, on the website and the phone (`_contractor_told`). `capital_notices_on` turns them all off. The answer to a question and staff's own
note on a rejected change order are not in the email. Tests: `stacks/capital/tests/contractor_notices.test.sql`.

## The job site, contractors and the capital plan (0460 to 0479)
These screens are described once by the server (`shared_screen`, 0450) and drawn by the website and the phone.
| Part | Rule |
|---|---|
| Daily reports, site items (0460) | One report a day for each firm; signing locks it. An item has a photo, an owner and a due date, and the person who fixed it never closes it. The phone keeps both without a signal; a photo waits for one |
| Meetings, materials, payments to subcontractors (0460) | An action item is a task for its owner. A delivery date is compared with the day the site needs it. Payments count toward the small-business goal only with a certificate |
| Drawings (0461) | One PDF a sheet, up to 10 MB. The newest issue is the current one. A mark sits on its own layer; the issued file never changes. A pin can open a question or an item |
| Contractor sign-in (0462) | Off until a district turns on `contractor_portal` with its own `contractor_terms`. A manager invites a person to one contract, with a last day. `#/d/<district>/contractor`, website only. A contractor sees that contract and no budget, other bid or other firm. `_submit_pay_app` holds their pay application to the same rules as one Construction enters |
| Capital plan, facility plan, project cash (0470) | Needs come from campus condition, equipment life and people, and a person confirms each one. `_cp_run` scores by safety 40, condition 30, room 15 and learning 15 unless the district changes it, grows costs to the year built, and funds needs whole against each year's money. Project cash is bond money by month and never mixes with the general fund. The facility plan says what is missing; it never says a plan complies |
| Schedules (0471) | Read from Microsoft Project XML or a Primavera P6 XER file. Nothing is edited here |
| Closeout and handover (0471) | A list of what a building still owes. Equipment is handed over as a group: `capital.equipment.handed_over` makes Maintenance's asset, with its preventive work |

## Not built
A 3D model viewer (a project keeps a link to the contractor's own), editing a schedule, a separate approval path for each district's own forms.

## Client and tests
`stacks/capital/index.js`. Tests: `stacks/capital/tests/capital.test.sql`, `capital2.test.sql`, and on the demo district `core/tests/projects_screens_demo.test.sql`, `field_contractors_demo.test.sql` and `capital_screens_demo.test.sql`.
