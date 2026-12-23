# Purchasing with line items (0379)

A request and an order can now be made of lines: what each thing is, how many, the price of one, where it goes, and which account or
accounts pay for it. Goods are received line by line, in parts, and sent back. An invoice is matched to the lines it bills and to what
came in. This is the first part of the gap "Purchasing with line items". Paying vendors is unchanged.

## What was wrong
Each was reproduced on a copy of the demo before anything was written.

- A request held one amount and one account. Nothing said what was ordered.
- An order was received whole, unless every line was a stocked supply.
- A bill for half an order stopped as an exception. The bill for the other half stopped as a duplicate. Paying the first one closed the order.
- The approver was not shown other recent orders to the same vendor.
- An open order from the old system came over as one amount.

## What is built

| Part | How it works |
|---|---|
| Lines | `requisition_lines` already held the stocked items of a restock order. It now holds any line. `requisition_line_accounts` says which accounts pay for a line and how much. The order's amount is always the lines' total |
| Asking | **New request with lines** on Requisitions. A line can be split between accounts by amount. A line with no account takes the district's coding rule, or waits for Accounts Payable, who codes each line |
| Checks | The contract, the Board's threshold, twelve months with the vendor and approval limits read the total. The budget is checked in each account for its own share, and the note names the account that is short |
| Receiving | Any count of any line, by someone in the department who did not approve the order. The order says who counted what and when, and what is still to come. It is received when every line is in |
| More than was ordered | Refused, or saved and marked, by the district's setting. Either way a bill for the extra waits for a person |
| Sending back | The line is short again and the order opens. A bill nobody approved yet is matched again. If the goods were billed, Accounts Payable is told what credit to ask for |
| Matching | An invoice is entered by line or as one total. By line: how many (counting earlier bills), the price, and what came in. A difference past the district's tolerance waits for a person, with the reason for each line. A bill for goods that have not come waits, and is matched by itself when they do |
| Changing | An order with lines is changed by its lines. Each account sets aside its own part of the difference. Taking off what will never come can finish the order |
| Orders close together | When a request is under a limit, but would pass it with the orders and requests of the last days to the same vendor, the approver sees the list. It is on the website's review and on the phone's approval card. It never stops a request, and it changes nothing about what is recommended |
| Loading | **Open orders, line by line** on Import. Rows with one order number make one order |

An order with one amount goes through the same code as before. Nothing already on file is rewritten.

## Who reads the order's amount
Every server function that reads it was read first. "Total" means it reads the header, which is the lines' total. "By account" means it was
changed to read each account's own amount.

| Reads | Functions |
|---|---|
| Total, unchanged | `contract_left`, `vendor_12mo`, `_staff_part`, `_board_said_yes`, `_board_waiting_words`, `_requisition_pending`, `_contract_limit_reached`, `governance_on_requisition`, `decide_requisition`, `_requisition_sent`, `needs_me`, `procurement_approvals_answer`, `capital_on_po_released`, `start_solicitation`, `record_solicitation_contract`, `finance_search`, `blanket_left`, `release_against_blanket`, `technology_*` screens |
| By account | `requisition_checks` (now through `_purchase_checks`), `approve_requisition`, `approve_department_requisition`, `recommend_requisition`, `code_requisition`, `resubmit_requisition`, `finance_on_po_released`, `match_invoice`, `resolve_invoice`, `invoice_exception_card`, `release_payment_run`, `finance_on_invoice_approved`, `finance_on_payment_released`, `void_payment`, `_open_orders_at_year_end`, `roll_open_purchase_orders`, `_received_not_invoiced`, `accrue_received_not_invoiced`, `year_end_checklist`, `finance_on_goods_received_assets` |
| Read from the ledger, so right by themselves | `budget_available`, `budget_to_actual`, `explain_number`, `board_financial_report` |
| Refuse an order with lines, and say what to use | `change_po_amount` (change the lines), `make_blanket_po` (ask for one amount) |

`stacks/procurement/tests/order-lines.test.sql` reads the ledger, both budgets and the journal before and after every step: order, part
delivery, payment, void, second payment, return, change order and load. `stacks/finance/tests/year-end-order-lines.test.sql` runs the year-end
accrual and carry-over on an order in two accounts.

## Defaults built in, and the owner's to change

| Question | Built | Where to change it |
|---|---|---|
| More arrives than was ordered | The count stops at what was ordered | `po_over_receipt`: refuse or flag (finance chief) |
| How many days of orders does the approver see? | 90. It is a starting figure, not a rule from anywhere | `purchase_split_days`, 1 to 730; empty turns it off |
| Which limits count for that list? | The district's approval limits, its Board threshold, and the State's competitive amount already in settings (Tex. Educ. Code § 44.031(a)) | Those settings |
| How far may an invoice differ? | The tolerance the district already set, for each line and for the whole bill | `ap_match_tolerance` |
| May one order use two funds? | No. An invoice is one payment from one bank account. Make an order for each fund | Not a setting |
| When is an asset proposed? | Only for units that each cost the capital asset threshold or more. Forty chairs that add up to it are not one asset | `capital_asset_threshold` |

## For counsel
Nothing new. No new law is cited. The list of close orders names no rule about splitting purchases. If counsel wants one there, it is
Tex. Educ. Code § 44.032, which is not in the legal baseline and has not been read for this: UNVERIFIED — LEGAL REVIEW REQUIRED.

## The four places that move together

| Place | What it needs |
|---|---|
| The app | Website: all of it. iPhone: receiving by line, sending back, and reading lines and accounts |
| The demo | `demo_order_lines.sql`: two orders, two requests, a part delivery, a return and two invoices. It only adds rows |
| The wiki and k12stack.org | The lines at the end of this page |

## Not on the phone, and why
Asking with lines, coding by line, changing an order, entering an invoice and settling a difference: the owner keeps finance changes on the
website. A requisition with lines can still be approved on the phone, as before, and the card now lists its lines.

## Not tested
In a browser or on a phone: the website steps and the Swift code run on GitHub. With real orders: only the synthetic demo.

## Still to do
- An order across two funds.
- Orders with lines for a construction project (`submit_capital_requisition`) and for a scanned quote: both still ask for one amount.
- Picking a stocked item for a line on the website. The server takes one, and its stock goes up when it is received.
- Restock orders from Technology and Maintenance keep one price for the whole order, so their invoices still wait for all of it.
- Discounts and freight shared over the lines. Freight can be a line of its own.
- Cancelling a whole order. There was no way before, and there is none now; lines that have not come can be taken off, down to one.
- Printing an order, or sending it to the vendor.
- An order with one amount leaves what was not billed set aside when its invoice is paid for less. That is how it worked before this file.
  Orders with lines let it go.

## Wiki and website lines
- A purchase can list what you are buying, line by line, and each line can be charged to its own account or split between several.
- Receive part of an order on your phone, count by count. The order shows who received what and what is still to come.
- An invoice is matched to what was ordered and what came in. If a price or a count is off, a person decides, with the reason in front of them.
- Approvers can see other recent orders to the same vendor when, together, they pass a limit. It is information, and it never stops a request.
- Moving from another system? Load your open orders with their lines from a spreadsheet.
